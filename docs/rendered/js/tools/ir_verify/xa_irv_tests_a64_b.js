// [Alien pure view (js) | 76 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Negative W7-4 fixtures (W6-A open R3): the sandbox fuel word [x28 + 328] takes only the compiler fuel tick (the
 * current fuel minus a positive immediate, stored right after its subs-i and right before its b.lt trap), so guest
 * code can neither reset nor raise its own budget nor run it past zero into a signed wraparound.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW7FuelCases() {
  return [
    [
      "a64-neg-w7-fuel-const-reset",
      null,
      xavA64Dump(
        "xfn_w7a1",
        [
          [sym("lbl"), "xfn_w7a1"],
          [sym("movz"), 16n, 1000n, 0n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-increment",
      null,
      xavA64Dump(
        "xfn_w7a2",
        [
          [sym("lbl"), "xfn_w7a2"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("add-i"), 16n, 16n, 1000n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-noop-store",
      null,
      xavA64Dump(
        "xfn_w7a3",
        [
          [sym("lbl"), "xfn_w7a3"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-fp-store",
      null,
      xavA64Dump("xfn_w7a4", [[sym("lbl"), "xfn_w7a4"], [sym("str-d"), 0n, 28n, 328n], [sym("ret")]]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-two-copies",
      null,
      xavA64Dump(
        "xfn_w7a5",
        [
          [sym("lbl"), "xfn_w7a5"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("ldr-x"), 17n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 100n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("subs-i"), 17n, 17n, 1n],
          [sym("str-x"), 17n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-tc-alias-store",
      null,
      xavA64Dump(
        "xfn_w7a6",
        [
          [sym("lbl"), "xfn_w7a6"],
          [sym("add-i"), 1n, 28n, 328n],
          [sym("movz"), 16n, 1000n, 0n],
          [sym("str-x"), 16n, 1n, 0n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-sub-zero",
      null,
      xavA64Dump(
        "xfn_w7a7",
        [
          [sym("lbl"), "xfn_w7a7"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 0n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-stale-across-bl",
      null,
      xavA64Dump(
        "xfn_w7a8",
        [
          [sym("lbl"), "xfn_w7a8"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 32n],
          [sym("stur-x"), 19n, 29n, -16n],
          [sym("ldr-x"), 19n, 28n, 328n],
          [sym("subs-i"), 19n, 19n, 1n],
          [sym("bl"), "rt_b_cons"],
          [sym("str-x"), 19n, 28n, 328n],
          [sym("ldur-x"), 19n, 29n, -16n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-pair-store",
      null,
      xavA64Dump("xfn_w7a9", [[sym("lbl"), "xfn_w7a9"], [sym("stp-off"), 0n, 1n, 28n, 41n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-merge-forged",
      null,
      xavA64Dump(
        "xfn_w7a10",
        [
          [sym("lbl"), "xfn_w7a10"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("cbz"), 0n, ".Lw7f"],
          [sym("movz"), 16n, 9n, 0n],
          [sym("lbl"), ".Lw7f"],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-sub-reg",
      null,
      xavA64Dump(
        "xfn_w7a11",
        [
          [sym("lbl"), "xfn_w7a11"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("sub-r"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-fd-loop-wrap",
      null,
      xavA64Dump(
        "xfn_w7a12",
        [
          [sym("lbl"), "xfn_w7a12"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("lbl"), ".Lw7l"],
          [sym("subs-i"), 16n, 16n, 4095n],
          [sym("cbnz"), 0n, ".Lw7l"],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328] written"
    ],
    [
      "a64-neg-w7-fuel-store-no-trap",
      null,
      xavA64Dump(
        "xfn_w7a13",
        [
          [sym("lbl"), "xfn_w7a13"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 4095n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("ret")]
        ]
      ),
      "not directly followed by the b.lt"
    ],
    [
      "a64-neg-w7-fuel-trap-bogus-label",
      null,
      xavA64Dump(
        "xfn_w7a14",
        [
          [sym("lbl"), "xfn_w7a14"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", ".Lw7n"],
          [sym("ret")],
          [sym("lbl"), ".Lw7n"],
          [sym("ret")]
        ]
      ),
      "not directly followed by the b.lt"
    ],
    [
      "a64-neg-w7-fuel-sub-not-adjacent",
      null,
      xavA64Dump(
        "xfn_w7a15",
        [
          [sym("lbl"), "xfn_w7a15"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("movz"), 0n, 0n, 0n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      ),
      "not directly after the subs-i"
    ],
    [
      "a64-neg-w7-fuel-sub-no-flags",
      null,
      xavA64Dump(
        "xfn_w7a16",
        [
          [sym("lbl"), "xfn_w7a16"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("sub-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      ),
      "sandbox fuel [x28 + 328] written"
    ],
    [
      "a64-neg-w7-fuel-trap-not-lt",
      null,
      xavA64Dump(
        "xfn_w7a17",
        [
          [sym("lbl"), "xfn_w7a17"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "le", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      ),
      "not directly followed by the b.lt"
    ]
  ];
}

/**
 * Negative W7-4 fixtures (closure environments, the AArch64 X8 port): a function that reads x9 on entry (its closure
 * environment, an inter-procedural summary) is never entered by a direct, conditional or rt_tail_guard transfer with a
 * forged x9 (since W9-3 such a transfer is refused unless it is the reader's own, keeping its entry x9).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW7EnvCases() {
  return [
    [
      "a64-neg-w7-env-direct-tail",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e20",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7e20"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_lam_w7e20"]]
          ],
          [
            "xfn_lam_w7e20",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e20"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-direct-call",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e21",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w7e21"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("add-i"), 9n, 0n, 64n],
              [sym("bl"), "xfn_lam_w7e21"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_lam_w7e21",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e21"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-cond-tail",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e22",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w7e22"],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("cbz"), 0n, "xfn_lam_w7e22"],
              [sym("ret")]
            ]
          ],
          [
            "xfn_lam_w7e22",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e22"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-tailguard-entry",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e23",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w7e23"],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("adr-lbl"), 10n, "xfn_lam_w7e23"],
              [sym("movz"), 11n, 1n, 0n],
              [sym("b"), "rt_tail_guard"]
            ]
          ],
          [
            "xfn_lam_w7e23",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e23"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "rt_tail_guard target x10"
    ],
    [
      "a64-neg-w7-env-forward",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e24",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7e24"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_w7e24f"]]
          ],
          ["xfn_w7e24f", 0n, 32n, true, [[sym("lbl"), "xfn_w7e24f"], [sym("b"), "xfn_lam_w7e24"]]],
          [
            "xfn_lam_w7e24",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e24"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-spill-reload-read",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e25",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7e25"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_lam_w7e25"]]
          ],
          [
            "xfn_lam_w7e25",
            0n,
            48n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e25"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-spill-w-read",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e26",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7e26"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_lam_w7e26"]]
          ],
          [
            "xfn_lam_w7e26",
            0n,
            48n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e26"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldur-w"), 0n, 29n, -16n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-spill-alias-read",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e27",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7e27"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_lam_w7e27"]]
          ],
          [
            "xfn_lam_w7e27",
            0n,
            48n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7e27"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("sub-i"), 1n, 29n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldr-x"), 0n, 1n, 0n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-w7-env-spill-tailguard",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7e28",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7e28"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_w7e28_fwd"]]
          ],
          [
            "xfn_w7e28_fwd",
            0n,
            48n,
            true,
            [
              [sym("lbl"), "xfn_w7e28_fwd"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("adr-lbl"), 10n, "xfn_lam_w7e28"],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("movz"), 11n, 1n, 0n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("b"), "rt_tail_guard"]
            ]
          ],
          [
            "xfn_lam_w7e28",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_lam_w7e28"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ]
  ];
}

/**
 * Positive W7-4 fixtures: the compiler fuel tick at an entry, at a loop header, through a copy and through an exact
 * TC pointer copy, and closure bodies re-entering themselves with their unmodified entry x9 (Tier A and Tier B).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64W7FuelPosCases() {
  return [
    [
      "a64-pos-w7-fuel-entry-tick",
      true,
      xavA64Dump(
        "xfn_w7ap1",
        [
          [sym("lbl"), "xfn_w7ap1"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w7-fuel-loop-tick",
      true,
      xavA64Dump(
        "xfn_w7ap2",
        [
          [sym("lbl"), "xfn_w7ap2"],
          [sym("movz"), 0n, 0n, 0n],
          [sym("lbl"), ".Lw7h"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("add-i"), 0n, 0n, 8n],
          [sym("cmp-i"), 0n, 80n],
          [sym("bcond"), "lt", ".Lw7h"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w7-fuel-copy-tick",
      true,
      xavA64Dump(
        "xfn_w7ap3",
        [
          [sym("lbl"), "xfn_w7ap3"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("mov-rr"), 17n, 16n],
          [sym("subs-i"), 17n, 17n, 4n],
          [sym("str-x"), 17n, 28n, 328n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w7-fuel-tc-alias-tick",
      true,
      xavA64Dump(
        "xfn_w7ap4",
        [
          [sym("lbl"), "xfn_w7ap4"],
          [sym("add-i"), 1n, 28n, 320n],
          [sym("ldr-x"), 16n, 1n, 8n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 1n, 8n],
          [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w7-env-self-tail",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_lam_w7ap5",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_w7ap5"],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("cbz"), 0n, ".Lq"],
              [sym("b"), "xfn_lam_w7ap5"],
              [sym("lbl"), ".Lq"],
              [sym("ret")]
            ]
          ]
        ]
      ]
    ],
    [
      "a64-pos-w9-env-self-call",
      true,
      xavA64W87Call("xfn_w7ap6", [
        [sym("adr-lbl"), 0n, "xfn_lam_w7ap6"],
        [sym("movz"), 1n, 8n, 0n],
        [sym("movz"), 2n, 1n, 0n],
        [sym("movz"), 3n, 7n, 0n],
        [sym("bl"), "rt_alloc_clo"]
      ], [
        [
          "xfn_lam_w7ap6",
          0n,
          32n,
          true,
          [
            [sym("lbl"), "xfn_lam_w7ap6"],
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("ldur-x"), 0n, 9n, 36n],
            [sym("cbz"), 0n, ".Lq"],
            [sym("bl"), "xfn_lam_w7ap6"],
            [sym("lbl"), ".Lq"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]
        ]
      ])
    ],
    [
      "a64-pos-w7-env-spill-slowpath",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w7ap7",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w7ap7"], [sym("movz"), 9n, 4096n, 0n], [sym("b"), "xfn_w7ap7_callee"]]
          ],
          [
            "xfn_w7ap7_callee",
            0n,
            48n,
            true,
            [
              [sym("lbl"), "xfn_w7ap7_callee"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("movz"), 0n, 24n, 0n],
              [sym("bl"), "rt_alloc"],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("movz"), 0n, 0n, 0n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Negative W8-1 fixtures: a blr / br / rt_tail_guard closure transfer passes the very closure its code word came from
 * as the environment x9 (two guarded closures, a swapped or stale environment), a root entrypoint never reads x9, and
 * a cold fuel trap stub only calls or branches to rt_sandbox_fuel_err.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW8Cases() {
  return [
    [
      "a64-neg-w8-mixed-blr",
      null,
      xavA64Dump(
        "xfn_w8a1",
        [
          [sym("lbl"), "xfn_w8a1"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("ldur-x"), 16n, 0n, 4n],
          [sym("mov-rr"), 9n, 1n],
          [sym("blr"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-mixed-br",
      null,
      xavA64Dump(
        "xfn_w8a2",
        [
          [sym("lbl"), "xfn_w8a2"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("ldur-x"), 16n, 0n, 4n],
          [sym("mov-rr"), 9n, 1n],
          [sym("br"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-mixed-tailguard",
      null,
      xavA64Dump(
        "xfn_w8a3",
        [
          [sym("lbl"), "xfn_w8a3"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("ldur-x"), 10n, 0n, 4n],
          [sym("mov-rr"), 9n, 1n],
          [sym("movz"), 11n, 1n, 0n],
          [sym("b"), "rt_tail_guard"],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "rt_tail_guard through x10 with the code word of a guarded closure other than the closure environment x9"
    ],
    [
      "a64-neg-w8-env-swap-after-load",
      null,
      xavA64Dump(
        "xfn_w8a4",
        [
          [sym("lbl"), "xfn_w8a4"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 0n],
          [sym("ldur-x"), 16n, 9n, 4n],
          [sym("mov-rr"), 9n, 1n],
          [sym("br"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-stale-env-copy",
      null,
      xavA64Dump(
        "xfn_w8a5",
        [
          [sym("lbl"), "xfn_w8a5"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 0n],
          [sym("mov-rr"), 2n, 9n],
          [sym("mov-rr"), 9n, 1n],
          [sym("ldur-x"), 16n, 2n, 4n],
          [sym("br"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-root-reads-x9",
      null,
      xavA64Dump("xfn_w8a6", [[sym("lbl"), "xfn_w8a6"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]),
      "root entrypoint reads x9 as its closure environment"
    ],
    [
      "a64-neg-w8-root-forward",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          ["xfn_w8a7", 0n, 32n, true, [[sym("lbl"), "xfn_w8a7"], [sym("b"), "xfn_lam_w8a7"]]],
          [
            "xfn_lam_w8a7",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_lam_w8a7"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]
          ]
        ]
      ],
      "xfn_w8a7@1: function xfn_lam_w8a7 reads x9 as its closure environment but is entered directly"
    ],
    [
      "a64-neg-w8-root-top-init",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn___air_top_init",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn___air_top_init"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]
          ],
          [
            "xfn_w8a8",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w8a8"],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("b"), "xfn___air_top_init"],
              [sym("lbl"), ".Lx"],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "root entrypoint reads x9 as its closure environment"
    ],
    [
      "a64-neg-w8-fuel-stub-branch-back",
      null,
      xavA64Dump(
        "xfn_w8a9",
        [
          [sym("lbl"), "xfn_w8a9"],
          [sym("movz"), 0n, 0n, 0n],
          [sym("lbl"), ".Lw8h"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", ".Lsbf_w8"],
          [sym("add-i"), 0n, 0n, 8n],
          [sym("cmp-i"), 0n, 80n],
          [sym("bcond"), "lt", ".Lw8h"],
          [sym("ret")],
          [sym("lbl"), ".Lsbf_w8"],
          [sym("b"), ".Lw8h"]
        ]
      ),
      "not directly followed by the b.lt"
    ],
    [
      "a64-neg-w8-fuel-stub-cond-back",
      null,
      xavA64Dump(
        "xfn_w8a10",
        [
          [sym("lbl"), "xfn_w8a10"],
          [sym("movz"), 0n, 0n, 0n],
          [sym("lbl"), ".Lw8h"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", ".Lsbf_w8"],
          [sym("add-i"), 0n, 0n, 8n],
          [sym("cmp-i"), 0n, 80n],
          [sym("bcond"), "lt", ".Lw8h"],
          [sym("ret")],
          [sym("lbl"), ".Lsbf_w8"],
          [sym("cbz"), 0n, ".Lw8h"],
          [sym("bl"), "rt_sandbox_fuel_err"],
          [sym("brk"), 0n]
        ]
      ),
      "not directly followed by the b.lt"
    ]
  ];
}

/**
 * Negative W8-1 review R2 fixtures: a closure body that branches back to its entry with a forged x9, environment
 * readers without a verified producer (a dead lambda stub, a reader-only cycle), csel or a CFG join putting another
 * guarded closure in x9, and a cold fuel trap stub behind two labels.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW8r2Cases() {
  return [
    [
      "a64-neg-w8-self-branch-env",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w8a11",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w8a11"],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("br"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("ret")]
            ]
          ],
          [
            "xfn_w8a11f",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w8a11f"],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("cbz"), 0n, ".Lq"],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("b"), "xfn_w8a11f"],
              [sym("lbl"), ".Lq"],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "branch back to the entry of a function that reads x9"
    ],
    [
      "a64-neg-w8-dead-lambda-stub",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w8a12",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_w8a12"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]
          ],
          ["xfn_lam_w8a12", 0n, 32n, true, [[sym("lbl"), "xfn_lam_w8a12"], [sym("b"), "xfn_w8a12"]]]
        ]
      ],
      "root entrypoint reads x9 as its closure environment"
    ],
    [
      "a64-neg-w8-mutual-recursion",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w8a13a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w8a13a"],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("adr-lbl"), 1n, "xfn_w8a13b"],
              [sym("ret")]
            ]
          ],
          [
            "xfn_w8a13b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w8a13b"],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("adr-lbl"), 1n, "xfn_w8a13a"],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "root entrypoint reads x9 as its closure environment"
    ],
    [
      "a64-neg-w8-csel-env",
      null,
      xavA64Dump(
        "xfn_w8a14",
        [
          [sym("lbl"), "xfn_w8a14"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 0n],
          [sym("ldur-x"), 16n, 9n, 4n],
          [sym("cmp-i"), 2n, 0n],
          [sym("csel"), 9n, 0n, 1n, "eq"],
          [sym("br"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "closure environment"
    ],
    [
      "a64-neg-w8-merge-env",
      null,
      xavA64Dump(
        "xfn_w8a15",
        [
          [sym("lbl"), "xfn_w8a15"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("cbz"), 2n, ".La"],
          [sym("mov-rr"), 9n, 0n],
          [sym("b"), ".Lb"],
          [sym("lbl"), ".La"],
          [sym("mov-rr"), 9n, 1n],
          [sym("lbl"), ".Lb"],
          [sym("ldur-x"), 16n, 0n, 4n],
          [sym("br"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-fuel-stub-label-chain",
      null,
      xavA64Dump(
        "xfn_w8a16",
        [
          [sym("lbl"), "xfn_w8a16"],
          [sym("movz"), 0n, 0n, 0n],
          [sym("lbl"), ".Lw8h"],
          [sym("ldr-x"), 16n, 28n, 328n],
          [sym("subs-i"), 16n, 16n, 1n],
          [sym("str-x"), 16n, 28n, 328n],
          [sym("bcond"), "lt", ".Lsbf_w8"],
          [sym("add-i"), 0n, 0n, 8n],
          [sym("cmp-i"), 0n, 80n],
          [sym("bcond"), "lt", ".Lw8h"],
          [sym("ret")],
          [sym("lbl"), ".Lsbf_w8"],
          [sym("lbl"), ".Lsbf2_w8"],
          [sym("b"), ".Lw8h"]
        ]
      ),
      "not directly followed by the b.lt"
    ]
  ];
}

/**
 * Positive W8-1 fixtures: closure transfers whose environment x9 is the closure the code word came from (copied
 * before the load, loaded through x9 itself, one of two guarded closures, through rt_tail_guard), and a dead closure
 * body that reads x9 (no root entrypoint).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64W8PosCases() {
  return [
    [
      "a64-pos-w8-copy-then-load",
      true,
      xavA64Dump(
        "xfn_w8ap1",
        [
          [sym("lbl"), "xfn_w8ap1"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 1n],
          [sym("ldur-x"), 16n, 1n, 4n],
          [sym("blr"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w8-load-via-x9",
      true,
      xavA64Dump(
        "xfn_w8ap2",
        [
          [sym("lbl"), "xfn_w8ap2"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 0n],
          [sym("ldur-x"), 16n, 9n, 4n],
          [sym("br"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w8-tailguard-env",
      true,
      xavA64Dump(
        "xfn_w8ap3",
        [
          [sym("lbl"), "xfn_w8ap3"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 1n],
          [sym("ldur-x"), 10n, 1n, 4n],
          [sym("movz"), 11n, 1n, 0n],
          [sym("b"), "rt_tail_guard"],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w8-dead-lambda-reader",
      true,
      xavA64Dump(
        "xfn_lam_w8ap4",
        [[sym("lbl"), "xfn_lam_w8ap4"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]
      )
    ]
  ];
}

/**
 * Build a W8-7 AArch64 fixture: function `fname` running `pre` (which leaves a closure in x0), then the guarded closure
 * call through x0's code word with x0 as the environment x9, plus the extra function entries `more`.
 */
// local
/** @param {string} fname @param {readonly unknown[]} pre @param {readonly unknown[]} more @returns {readonly unknown[]} */
function xavA64W87Call(fname, pre, more) {
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-test",
    null,
    null,
    cons(
      [
        fname,
        0n,
        32n,
        true,
        append(
          [[sym("lbl"), fname], [sym("stp-pre"), 29n, 30n, 31n, -2n], [sym("mov-rr"), 29n, 31n]],
          append(
            pre,
            [
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("ldur-x"), 17n, 0n, 12n],
              [sym("cmp-i"), 17n, 1n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          )
        )
      ],
      more
    )
  ];
}

/** A one-instruction-body AArch64 closure body `fname` reading its first captured slot `[x9 + 36]`. */
// local
/** @param {string} fname @returns {readonly unknown[]} */
function xavA64W87Reader(fname) {
  return [fname, 0n, 32n, true, [[sym("lbl"), fname], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]]];
}

/**
 * Negative W8-7 fixtures: a static closure record (40 bytes, no captured slot) never reaches a closure body that reads
 * its captured values from x9 (its own code word, rt_call_clo, another function, a direct, rt_tail_guard or back-edge
 * transfer, a frame spill), and a same-unit record (or, in Tier B, any record) names a function of the dump.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW87Cases() {
  return [
    [
      "a64-neg-w87-sclo-codeword-call",
      null,
      xavA64W87Call("xfn_w87a1", [[sym("adr-lbl-add"), 0n, "xclo_lam_t_8751", 4n]], [xavA64W87Reader("xfn_lam_8751")]),
      "xfn_w87a1: static closure record xclo_lam_t_8751 materialized for xfn_lam_8751, which reads x9"
    ],
    [
      "a64-neg-w87-sclo-callclo",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w87a2",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87a2"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("adr-lbl-add"), 0n, "xclo_lam_f4_8752", 4n],
              [sym("movz"), 1n, 0n, 0n],
              [sym("bl"), "rt_call_clo"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("xfn_lam_8752")
        ]
      ],
      "xfn_w87a2: static closure record xclo_lam_f4_8752 materialized for xfn_lam_8752, which reads x9"
    ],
    [
      "a64-neg-w87-sclo-pass-value",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w87a3",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87a3"],
              [sym("adr-lbl-add"), 0n, "xclo_lam_t_8753", 4n],
              [sym("b"), "xfn_w87a3b"]
            ]
          ],
          nth(0n, nth(4n, xavA64W87Call("xfn_w87a3b", null, null))),
          xavA64W87Reader("xfn_lam_8753")
        ]
      ],
      "xfn_w87a3: static closure record xclo_lam_t_8753 materialized for xfn_lam_8753, which reads x9"
    ],
    [
      "a64-neg-w87-sclo-direct-env",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w87a4",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87a4"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("adr-lbl-add"), 0n, "xclo_w87a4", 4n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("bl"), "xfn_lam_8754"],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("xfn_lam_8754")
        ]
      ],
      "xfn_w87a4@8: function xfn_lam_8754 reads x9 as its closure environment but is entered with a static closure record in x9"
    ],
    [
      "a64-neg-w87-sclo-tailguard-entry",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w87a5",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87a5"],
              [sym("adr-lbl-add"), 0n, "xclo_w87a5", 4n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("adr-lbl"), 10n, "xfn_lam_8755"],
              [sym("movz"), 11n, 1n, 0n],
              [sym("b"), "rt_tail_guard"],
              [sym("lbl"), ".Lx"],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("xfn_lam_8755")
        ]
      ],
      "xfn_w87a5@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w87-sclo-back-edge",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          nth(0n, nth(4n, xavA64W87Call("xfn_w87a6", null, null))),
          [
            "xfn_w87a6p",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87a6p"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Ly"],
              [sym("mov-rr"), 9n, 0n],
              [sym("ldur-x"), 16n, 0n, 4n],
              [sym("blr"), 16n],
              [sym("lbl"), ".Ly"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_lam_8756",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_lam_8756"],
              [sym("ldur-x"), 0n, 9n, 36n],
              [sym("cbz"), 0n, ".Lq"],
              [sym("adr-lbl-add"), 9n, "xclo_w87a6", 4n],
              [sym("and-bm"), 17n, 9n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lq"],
              [sym("b"), "xfn_lam_8756"],
              [sym("lbl"), ".Lq"],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "xfn_lam_8756@7: branch back to the entry of a function that reads x9 as its closure environment with an x9 that is not a guarded closure (or is a static closure record)"
    ],
    [
      "a64-neg-w87-sclo-spill-env",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w87a7",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87a7"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("adr-lbl-add"), 0n, "xclo_w87a7", 4n],
              [sym("stur-x"), 0n, 29n, -16n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("and-bm"), 17n, 9n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("bl"), "xfn_lam_8757"],
              [sym("lbl"), ".Lx"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("xfn_lam_8757")
        ]
      ],
      "xfn_w87a7@10: function xfn_lam_8757 reads x9 as its closure environment but is entered with a static closure record in x9"
    ],
    [
      "a64-neg-w87-sclo-undefined",
      null,
      xavA64W87Call("xfn_w87a8", [[sym("adr-lbl-add"), 0n, "xclo_lam_t_8758", 4n]], null),
      "xfn_w87a8: static closure record xclo_lam_t_8758 of a function this dump does not define"
    ],
    [
      "a64-neg-w87-sclo-objpfx-lambda",
      null,
      xavA64Dump(
        "xfn_w87a9",
        [[sym("lbl"), "xfn_w87a9"], [sym("adr-lbl-add"), 0n, "o5a1_xclo_lam_f2_8759", 4n], [sym("ret")]]
      ),
      "xfn_w87a9: static closure record o5a1_xclo_lam_f2_8759 of a function this dump does not define"
    ],
    [
      "a64-neg-w87-sclo-toplevel-reader",
      null,
      xavA64W87Call("xfn_w87a10", [[sym("adr-lbl-add"), 0n, "xclo_w87a10r", 4n]], [
        xavA64W87Reader("xfn_w87a10r"),
        [
          "xfn_w87a10p",
          0n,
          32n,
          true,
          [
            [sym("lbl"), "xfn_w87a10p"],
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("and-bm"), 17n, 0n, 0n, 2n],
            [sym("cmp-i"), 17n, 4n],
            [sym("bcond"), "ne", ".Ly"],
            [sym("mov-rr"), 9n, 0n],
            [sym("bl"), "xfn_w87a10r"],
            [sym("lbl"), ".Ly"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]
        ]
      ]),
      "xfn_w87a10: static closure record xclo_w87a10r materialized for xfn_w87a10r, which reads x9"
    ],
    [
      "a64-neg-w87-sclo-forwarding-reader",
      null,
      xavA64W87Call("xfn_w87a11", [[sym("adr-lbl-add"), 0n, "xclo_lam_t_8760", 4n]], [
        ["xfn_lam_8760", 0n, 32n, true, [[sym("lbl"), "xfn_lam_8760"], [sym("b"), "xfn_lam_8761"]]],
        xavA64W87Reader("xfn_lam_8761")
      ]),
      "xfn_w87a11: static closure record xclo_lam_t_8760 materialized for xfn_lam_8760, which reads x9"
    ],
    [
      "a64-neg-w87-sclo-cross-unit-tier-b",
      true,
      xavA64Dump(
        "xfn_w87a12",
        [[sym("lbl"), "xfn_w87a12"], [sym("adr-lbl-add"), 0n, "xclo:w87ext", 4n], [sym("ret")]]
      ),
      "xfn_w87a12: static closure record xclo:w87ext of a function this dump does not define"
    ],
    [
      "a64-neg-r85-ext-xfn-colon-reader",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn:r85g1",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn:r85g1"], [sym("adr-lbl"), 11n, "xfn:r85e1"], [sym("ret")]]
          ],
          xavA64W87Reader("xfn:r85e1")
        ]
      ],
      "xfn:r85e1: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
    ],
    [
      "a64-neg-r85-ext-objpfx-reader",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "o5a1_xfn_r85g2",
            0n,
            32n,
            true,
            [[sym("lbl"), "o5a1_xfn_r85g2"], [sym("adr-lbl"), 11n, "o5a1_xfn_r85e2"], [sym("ret")]]
          ],
          xavA64W87Reader("o5a1_xfn_r85e2")
        ]
      ],
      "o5a1_xfn_r85e2: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
    ],
    [
      "a64-neg-r85-ext-alien-reader",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_r85g3",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_r85g3"],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("b"), "alien_r85e3"],
              [sym("lbl"), ".Lx"],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("alien_r85e3")
        ]
      ],
      "forbidden AArch64 MIR function label outside the user code namespaces: alien_r85e3"
    ],
    [
      "a64-neg-r85-cross-unit-xfn-colon-tier-b",
      true,
      xavA64Dump(
        "xfn_r85a4",
        [[sym("lbl"), "xfn_r85a4"], [sym("adr-lbl"), 0n, "xfn:r85ext"], [sym("ret")]]
      ),
      "xfn_r85a4@1: forbidden cross-unit code address under --strict-unpriv: xfn:r85ext"
    ]
  ];
}

/**
 * Negative R85b fixtures (HIGH-1, MED-1, LOW-1): caller-side cross-unit non-exported targets (`b`/`adr-lbl`/
 * `rt_tail_guard`), AArch64 function-label namespace checks, non-canonical `<pfx>xclo_lam_*` unit-private records,
 * and `adr-ldr-x` namespace-aware rejections.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegR85bCases() {
  return [
    [
      "a64-neg-r85b-b-plain-evil",
      null,
      xavA64Dump("xfn_r85b1", [[sym("lbl"), "xfn_r85b1"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "evil"]]),
      "xfn_r85b1@2: forbidden cross-unit call/jump to non-exported label: evil"
    ],
    [
      "a64-neg-r85b-b-pfxlam",
      null,
      xavA64Dump(
        "xfn_r85b2",
        [[sym("lbl"), "xfn_r85b2"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "o5a1_xfn_lam_0"]]
      ),
      "xfn_r85b2@2: forbidden cross-unit call/jump to non-exported label: o5a1_xfn_lam_0"
    ],
    [
      "a64-neg-r85b-b-bare-xfn",
      null,
      xavA64Dump(
        "xfn_r85b3",
        [[sym("lbl"), "xfn_r85b3"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "xfn_evil"]]
      ),
      "xfn_r85b3@2: forbidden cross-unit call/jump to non-exported label: xfn_evil"
    ],
    [
      "a64-neg-r85b-b-deadlam",
      null,
      xavA64Dump(
        "xfn_r85b4",
        [[sym("lbl"), "xfn_r85b4"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "xfn_lam_78"]]
      ),
      "xfn_r85b4@2: forbidden cross-unit call/jump to non-exported label: xfn_lam_78"
    ],
    [
      "a64-neg-r85b-tg-plain-evil",
      null,
      xavA64Dump(
        "xfn_r85b5",
        [
          [sym("lbl"), "xfn_r85b5"],
          [sym("adr-lbl"), 10n, "evil"],
          [sym("movz"), 9n, 42n, 0n],
          [sym("b"), "rt_tail_guard"]
        ]
      ),
      "xfn_r85b5@3: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-r85b-adr-pfxlam",
      null,
      xavA64Dump(
        "xfn_r85b6",
        [
          [sym("lbl"), "xfn_r85b6"],
          [sym("adr-lbl"), 10n, "o5a1_xfn_lam_0"],
          [sym("movz"), 9n, 42n, 0n],
          [sym("b"), "rt_tail_guard"]
        ]
      ),
      "xfn_r85b6@1: forbidden cross-unit adr-lbl of non-exported code label: o5a1_xfn_lam_0"
    ],
    [
      "a64-neg-r85b-fn-lbl-plain",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "ground",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "ground"],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("b"), "evil"],
              [sym("lbl"), ".Lx"],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("evil")
        ]
      ],
      "forbidden AArch64 MIR function label outside the user code namespaces: ground"
    ],
    [
      "a64-neg-r85b-fn-lbl-dash",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "o-5_xfn:g",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "o-5_xfn:g"],
              [sym("and-bm"), 17n, 0n, 0n, 2n],
              [sym("cmp-i"), 17n, 4n],
              [sym("bcond"), "ne", ".Lx"],
              [sym("mov-rr"), 9n, 0n],
              [sym("b"), "o-5_xfn:evil"],
              [sym("lbl"), ".Lx"],
              [sym("ret")]
            ]
          ],
          xavA64W87Reader("o-5_xfn:evil")
        ]
      ],
      "forbidden AArch64 MIR function label outside the user code namespaces: o-5_xfn:g"
    ],
    [
      "a64-neg-r85b-ext-pfx-colon-reader",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "o5a1_xfn:r85g3",
            0n,
            32n,
            true,
            [[sym("lbl"), "o5a1_xfn:r85g3"], [sym("adr-lbl"), 11n, "o5a1_xfn:r85e3"], [sym("ret")]]
          ],
          xavA64W87Reader("o5a1_xfn:r85e3")
        ]
      ],
      "o5a1_xfn:r85e3: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
    ],
    [
      "a64-neg-r85b-sclo-pfxlam-noncanon",
      null,
      xavA64Dump(
        "xfn_r85b10",
        [
          [sym("lbl"), "xfn_r85b10"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("adr-lbl-add"), 0n, "o5a1_xclo_lam_foo", 4n],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 0n],
          [sym("ldur-x"), 16n, 0n, 4n],
          [sym("blr"), 16n],
          [sym("lbl"), ".Lx"],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "xfn_r85b10: static closure record o5a1_xclo_lam_foo of a function this dump does not define"
    ],
    [
      "a64-neg-r85b-adr-ldr-xfn-colon",
      null,
      xavA64Dump(
        "xfn_r85b11",
        [[sym("lbl"), "xfn_r85b11"], [sym("adr-ldr-x"), 0n, "xfn:foo"], [sym("ret")]]
      ),
      "xfn_r85b11@1: forbidden adr-ldr-x of code or jump-table label: xfn:foo"
    ],
    [
      "a64-neg-r85b-adr-ldr-pfx-xfn",
      null,
      xavA64Dump(
        "xfn_r85b12",
        [[sym("lbl"), "xfn_r85b12"], [sym("adr-ldr-x"), 0n, "o5a1_xfn_foo"], [sym("ret")]]
      ),
      "xfn_r85b12@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xfn_foo"
    ],
    [
      "a64-neg-r85b-adr-ldr-pfx-jtbl",
      null,
      xavA64Dump(
        "xfn_r85b13",
        [[sym("lbl"), "xfn_r85b13"], [sym("adr-ldr-x"), 0n, "o5a1_xjtbl_3"], [sym("ret")]]
      ),
      "xfn_r85b13@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xjtbl_3"
    ],
    [
      "a64-neg-r85b-adr-ldr-alien",
      null,
      xavA64Dump(
        "xfn_r85b14",
        [[sym("lbl"), "xfn_r85b14"], [sym("adr-ldr-x"), 0n, "alien_foo"], [sym("ret")]]
      ),
      "xfn_r85b14@1: forbidden adr-ldr-x of code or jump-table label: alien_foo"
    ],
    [
      "a64-neg-r85c-xaotop-reader",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_r85c1",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_r85c1"], [sym("adr-lbl"), 11n, "xfn_xa_top_o9c3_"], [sym("ret")]]
          ],
          xavA64W87Reader("xfn_xa_top_o9c3_")
        ]
      ],
      "xfn_xa_top_o9c3_: root entrypoint reads x9 as its closure environment on entry, but no verified caller in this dump passes it one"
    ],
    [
      "a64-neg-r85c-mid-xfn-colon-lbl",
      null,
      xavA64Dump(
        "xfn:r85cg",
        [
          [sym("lbl"), "xfn:r85cg"],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lx"],
          [sym("mov-rr"), 9n, 0n],
          [sym("lbl"), "xfn:mid"],
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("lbl"), ".Lx"],
          [sym("ret")]
        ]
      ),
      "xfn:r85cg@5: forbidden AArch64 label definition outside local code namespaces: xfn:mid"
    ],
    [
      "a64-neg-r85d-wp-top-reader",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_r85d1",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_r85d1"], [sym("adr-lbl"), 11n, "xfn_r85d1e"], [sym("ret")]]
          ],
          xavA64W87Reader("xfn_r85d1e")
        ]
      ],
      "xfn_r85d1e: top-level function reads x9 as its closure environment on entry; the host enters it through its static closure record"
    ],
    [
      "a64-neg-r85d-wp-top-fwd",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_r85d2",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_r85d2"], [sym("adr-lbl"), 11n, "xfn_r85d2e"], [sym("ret")]]
          ],
          ["xfn_r85d2e", 0n, 32n, true, [[sym("lbl"), "xfn_r85d2e"], [sym("b"), "xfn_lam_85d2"]]],
          xavA64W87Reader("xfn_lam_85d2")
        ]
      ],
      "xfn_r85d2e@1: function xfn_lam_85d2 reads x9 as its closure environment but is entered directly, not through the code word of its own closure (another closure may hold fewer captured slots)"
    ]
  ];
}

/**
 * Positive W8-7 fixtures: static closure records of functions that never read x9 (called through their code word,
 * handed to rt_call_clo), a capturing lambda reached only through its heap closure, and (Tier A only) the exported
 * record of another unit.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64W87PosCases() {
  return [
    [
      "a64-pos-w87-sclo-codeword-call",
      true,
      xavA64W87Call("xfn_w87ap1", [[sym("adr-lbl-add"), 0n, "xclo_lam_t_8771", 4n]], [
        [
          "xfn_lam_8771",
          0n,
          32n,
          true,
          [[sym("lbl"), "xfn_lam_8771"], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]
        ]
      ])
    ],
    [
      "a64-pos-w87-sclo-callclo",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_w87ap2",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_w87ap2"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("adr-lbl-add"), 0n, "xclo_lam_f4_8772", 4n],
              [sym("movz"), 1n, 0n, 0n],
              [sym("bl"), "rt_call_clo"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_lam_8772",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_lam_8772"], [sym("movz"), 0n, 8n, 0n], [sym("ret")]]
          ]
        ]
      ]
    ],
    [
      "a64-pos-w87-sclo-heap-capturing-sibling",
      true,
      xavA64W87Call("xfn_w87ap3", [
        [sym("adr-lbl"), 0n, "xfn_lam_8773"],
        [sym("movz"), 1n, 8n, 0n],
        [sym("movz"), 2n, 8n, 0n],
        [sym("movz"), 3n, 7n, 0n],
        [sym("bl"), "rt_alloc_clo"],
        [sym("adr-lbl-add"), 1n, "xclo_lam_t_8774", 4n]
      ], [
        xavA64W87Reader("xfn_lam_8773"),
        [
          "xfn_lam_8774",
          0n,
          32n,
          true,
          [[sym("lbl"), "xfn_lam_8774"], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]
        ]
      ])
    ],
    [
      "a64-pos-w87-sclo-cross-unit-export",
      null,
      xavA64Dump(
        "xfn_w87ap4",
        [[sym("lbl"), "xfn_w87ap4"], [sym("adr-lbl-add"), 0n, "xclo:w87ext", 4n], [sym("ret")]]
      )
    ],
    [
      "a64-pos-r85-sclo-xclo-colon-call",
      true,
      xavA64W87Call("xfn:r85ap5", [[sym("adr-lbl-add"), 0n, "xclo:r85h5", 4n]], [["xfn:r85h5", 0n, 32n, true, [[sym("lbl"), "xfn:r85h5"], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]]])
    ]
  ];
}

/**
 * W9-3 AArch64 dump: function `fname` allocating a heap closure for `code` with `nenv` captured slots (rt_alloc_clo),
 * guarding it into x9 and then running `tail` (the transfer under test, from instruction 12) inside its frame, plus
 * the extra function entries `more`.
 */
// local
/** @param {string} fname @param {string} code @param {bigint} nenv @param {readonly unknown[]} tail_2 @param {readonly unknown[]} more @returns {readonly unknown[]} */
function xavA64W93Heap(fname, code, nenv, tail_2, more) {
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-test",
    null,
    null,
    cons(
      [
        fname,
        0n,
        32n,
        true,
        append(
          [
            [sym("lbl"), fname],
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, code],
            [sym("movz"), 1n, 8n, 0n],
            [sym("movz"), 2n, nenv, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("and-bm"), 17n, 0n, 0n, 2n],
            [sym("cmp-i"), 17n, 4n],
            [sym("bcond"), "ne", ".Lw93x"],
            [sym("mov-rr"), 9n, 0n]
          ],
          append(
            tail_2,
            [
              [sym("lbl"), ".Lw93x"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          )
        )
      ],
      more
    )
  ];
}

/** W9-3 AArch64 function entry `fname` whose body is `insts` after its entry label. */
// local
/** @param {string} fname @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavA64W93Fn(fname, insts) {
  return [fname, 0n, 32n, true, cons([sym("lbl"), fname], insts)];
}

/**
 * W9-3 AArch64 closure body `fname` that copies x9 into x4 (as compiled lambdas do), calls its first captured slot as a
 * closure after an arity-`k` guard and dereferences the result: x4 is an argument of that call only when `k` is at
 * least 5 (xav-env-a-clo-use).
 */
// local
/** @param {string} fname @param {bigint} k @returns {readonly unknown[]} */
function xavA64W93CloReader(fname, k) {
  return xavA64W93Fn(fname, [
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("mov-rr"), 4n, 9n],
    [sym("ldur-x"), 1n, 9n, 36n],
    [sym("and-bm"), 17n, 1n, 0n, 2n],
    [sym("cmp-i"), 17n, 4n],
    [sym("bcond"), "ne", ".Lq"],
    [sym("ldur-x"), 17n, 1n, 12n],
    [sym("cmp-i"), 17n, k],
    [sym("bcond"), "ne", ".Lq"],
    [sym("mov-rr"), 9n, 1n],
    [sym("ldur-x"), 16n, 1n, 4n],
    [sym("blr"), 16n],
    [sym("ldur-x"), 2n, 0n, 7n],
    [sym("lbl"), ".Lq"],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ]);
}

/** The closure call through x0's own code word (x9 its closure) that ends most W9-3 capture-count fixtures. */
// local
/** @returns {readonly unknown[]} */
function xavA64W93OwnCall() {
  return [
    [sym("ldur-x"), 17n, 0n, 12n],
    [sym("cmp-i"), 17n, 1n],
    [sym("bcond"), "ne", ".Lw93x"],
    [sym("ldur-x"), 16n, 0n, 4n],
    [sym("blr"), 16n]
  ];
}

/**
 * Negative W9-3 fixtures (direct entry): a function that reads x9 on entry is entered only through the code word of
 * its own closure or by itself with its unmodified entry x9, so another function's guarded heap closure (a direct,
 * conditional or rt_tail_guard transfer), a guarded parameter, a static record laundered through a call return or
 * the heap, and a branch or call back to its own entry with another closure are refused.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW93EntryCases() {
  const rd = "reads x9 as its closure environment but is entered directly, not through the code word of its own closure";
  const other = ((nm) => {
    return xavA64W93Fn(nm, [[sym("movz"), 0n, 7n, 0n], [sym("ret")]]);
  });
  return [
    [
      "a64-neg-w93-heap-other-direct-b",
      null,
      xavA64W93Heap("xfn_w93a1", "xfn_lam_9381o", 0n, [[sym("mov-rr"), 31n, 29n], [sym("ldp-post"), 29n, 30n, 31n, 2n], [sym("b"), "xfn_lam_9381"]], [other("xfn_lam_9381o"), xavA64W87Reader("xfn_lam_9381")]),
      ("xfn_w93a1@14: function xfn_lam_9381 " + rd)
    ],
    [
      "a64-neg-w93-heap-other-direct-bl",
      null,
      xavA64W93Heap("xfn_w93a2", "xfn_lam_9382o", 0n, [[sym("bl"), "xfn_lam_9382"]], [other("xfn_lam_9382o"), xavA64W87Reader("xfn_lam_9382")]),
      ("xfn_w93a2@12: function xfn_lam_9382 " + rd)
    ],
    [
      "a64-neg-w93-heap-other-tailguard-entry",
      null,
      xavA64W93Heap("xfn_w93a3", "xfn_lam_9383o", 0n, [
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("adr-lbl"), 10n, "xfn_lam_9383"],
        [sym("movz"), 11n, 1n, 0n],
        [sym("b"), "rt_tail_guard"]
      ], [other("xfn_lam_9383o"), xavA64W87Reader("xfn_lam_9383")]),
      "xfn_w93a3@16: rt_tail_guard target x10 is the entry of another function that reads x9 as its closure environment"
    ],
    [
      "a64-neg-w93-heap-other-cond-branch",
      null,
      xavA64W93Heap("xfn_w93a4", "xfn_lam_9384o", 0n, [
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("cbz"), 1n, "xfn_lam_9384"],
        [sym("ret")]
      ], [other("xfn_lam_9384o"), xavA64W87Reader("xfn_lam_9384")]),
      ("xfn_w93a4@14: function xfn_lam_9384 " + rd)
    ],
    [
      "a64-neg-w93-param-direct-b",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93a5", [
            [sym("and-bm"), 17n, 0n, 0n, 2n],
            [sym("cmp-i"), 17n, 4n],
            [sym("bcond"), "ne", ".Lq"],
            [sym("mov-rr"), 9n, 0n],
            [sym("b"), "xfn_lam_9385"],
            [sym("lbl"), ".Lq"],
            [sym("ret")]
          ]),
          xavA64W87Reader("xfn_lam_9385")
        ]
      ],
      ("xfn_w93a5@5: function xfn_lam_9385 " + rd)
    ],
    [
      "a64-neg-w93-launder-call-return",
      null,
      xavA64W87Call("xfn_w93a6", [
        [sym("bl"), "xfn_w93a6r"],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("mov-rr"), 9n, 0n],
        [sym("bl"), "xfn_lam_9386"]
      ], [
        xavA64W93Fn("xfn_w93a6r", [[sym("adr-lbl-add"), 0n, "xclo_w93a6r", 4n], [sym("ret")]]),
        xavA64W87Reader("xfn_lam_9386")
      ]),
      "xfn_w93a6@8: function xfn_lam_9386 reads x9 as its closure environment but is entered with a static closure record in x9 (no captured slots)"
    ],
    [
      "a64-neg-w93-launder-heap-store",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93a7", [
            [sym("adr-lbl-add"), 0n, "xclo_w93a7", 4n],
            [sym("stur-x"), 0n, 1n, 7n],
            [sym("ldur-x"), 2n, 1n, 7n],
            [sym("and-bm"), 17n, 2n, 0n, 2n],
            [sym("cmp-i"), 17n, 4n],
            [sym("bcond"), "ne", ".Lq"],
            [sym("mov-rr"), 9n, 2n],
            [sym("b"), "xfn_lam_9387"],
            [sym("lbl"), ".Lq"],
            [sym("ret")]
          ]),
          xavA64W87Reader("xfn_lam_9387")
        ]
      ],
      ("xfn_w93a7@8: function xfn_lam_9387 " + rd)
    ],
    [
      "a64-neg-w93-back-edge-other-closure",
      null,
      xavA64Dump(
        "xfn_lam_9388",
        [
          [sym("lbl"), "xfn_lam_9388"],
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lq"],
          [sym("mov-rr"), 9n, 1n],
          [sym("b"), "xfn_lam_9388"],
          [sym("lbl"), ".Lq"],
          [sym("ret")]
        ]
      ),
      "xfn_lam_9388@6: branch back to the entry of a function that reads x9 as its closure environment with an x9 other than its unmodified entry closure"
    ],
    [
      "a64-neg-w93-self-call-other-closure",
      null,
      xavA64Dump(
        "xfn_lam_9389",
        [
          [sym("lbl"), "xfn_lam_9389"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lq"],
          [sym("mov-rr"), 9n, 1n],
          [sym("bl"), "xfn_lam_9389"],
          [sym("lbl"), ".Lq"],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "xfn_lam_9389@8: function xfn_lam_9389 reads x9 as its closure environment but is entered again with an x9 other than its unmodified entry closure"
    ],
    [
      "a64-neg-w93-self-tailguard-other-closure",
      null,
      xavA64Dump(
        "xfn_lam_9390",
        [
          [sym("lbl"), "xfn_lam_9390"],
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("and-bm"), 17n, 1n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lq"],
          [sym("mov-rr"), 9n, 1n],
          [sym("adr-lbl"), 10n, "xfn_lam_9390"],
          [sym("movz"), 11n, 1n, 0n],
          [sym("b"), "rt_tail_guard"],
          [sym("lbl"), ".Lq"],
          [sym("ret")]
        ]
      ),
      "xfn_lam_9390@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ]
  ];
}

/**
 * Negative W9-3 fixtures (capture count, and the fxxor / movk audit of xa_irv_a64.aln): rt_alloc_clo must allocate
 * at least the captured slots its closure body reads (a short or zero count, a count that is no constant, an
 * unbounded extent, an undefined body, a tail transfer); a movk on a code-address marker is no exact constant (it made
 * an `sub-ext sp` move sp by a whole code address while the verifier counted 16 bytes); a register in both unk-m and
 * ctop-m stays in the pointer mask (`fxor` is bitwise OR there).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW93AllocCases() {
  const wd = ", whose closure environment escapes or is read at an unknown offset";
  return [
    [
      "a64-neg-w93-alloc-short",
      null,
      xavA64W93Heap("xfn_w93a11", "xfn_lam_9391", 1n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9391", [[sym("ldur-x"), 0n, 9n, 44n], [sym("ret")]])]),
      "xfn_w93a11@7: rt_alloc_clo of xfn_lam_9391 allocates 1 captured slots, but its body reads 2"
    ],
    [
      "a64-neg-w93-alloc-zero",
      null,
      xavA64W93Heap("xfn_w93a12", "xfn_lam_9392", 0n, xavA64W93OwnCall(), [xavA64W87Reader("xfn_lam_9392")]),
      "xfn_w93a12@7: rt_alloc_clo of xfn_lam_9392 allocates 0 captured slots, but its body reads 1"
    ],
    [
      "a64-neg-w93-alloc-nonconst-nenv",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93a13", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, "xfn_lam_9393"],
            [sym("movz"), 1n, 8n, 0n],
            [sym("mov-rr"), 2n, 5n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]),
          xavA64W87Reader("xfn_lam_9393")
        ]
      ],
      "xfn_w93a13@7: rt_alloc_clo of xfn_lam_9393 (its body reads 1 captured slots) with no same-block constant nenv in x2"
    ],
    [
      "a64-neg-w93-alloc-indexed-env",
      null,
      xavA64W93Heap("xfn_w93a14", "xfn_lam_9394", 8n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9394", [[sym("movz"), 1n, 0n, 0n], [sym("ldr-rx"), 0n, 9n, 1n, 1n], [sym("ret")]])]),
      ("xfn_w93a14@7: rt_alloc_clo of xfn_lam_9394" + wd)
    ],
    [
      "a64-neg-w93-alloc-env-escape",
      null,
      xavA64W93Heap("xfn_w93a15", "xfn_lam_9395", 8n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9395", [[sym("stur-x"), 9n, 1n, 7n], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]])]),
      ("xfn_w93a15@7: rt_alloc_clo of xfn_lam_9395" + wd)
    ],
    [
      "a64-neg-w93-alloc-env-launder-call",
      null,
      xavA64W93Heap("xfn_w93a16", "xfn_lam_9396", 8n, xavA64W93OwnCall(), [
        xavA64W93Fn("xfn_lam_9396", [
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("mov-rr"), 0n, 9n],
          [sym("bl"), "xfn_w93a16i"],
          [sym("ldur-x"), 1n, 0n, 44n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        xavA64W93Fn("xfn_w93a16i", [[sym("ret")]])
      ]),
      ("xfn_w93a16@7: rt_alloc_clo of xfn_lam_9396" + wd)
    ],
    [
      "a64-neg-w93-alloc-derived-offset",
      null,
      xavA64W93Heap("xfn_w93a17", "xfn_lam_9397", 1n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9397", [[sym("add-i"), 1n, 9n, 8n], [sym("ldur-x"), 0n, 1n, 36n], [sym("ret")]])]),
      "xfn_w93a17@7: rt_alloc_clo of xfn_lam_9397 allocates 1 captured slots, but its body reads 2"
    ],
    [
      "a64-neg-w93-alloc-copy-read",
      null,
      xavA64W93Heap("xfn_w93a18", "xfn_lam_9398", 2n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9398", [[sym("mov-rr"), 1n, 9n], [sym("ldur-x"), 0n, 1n, 52n], [sym("ret")]])]),
      "xfn_w93a18@7: rt_alloc_clo of xfn_lam_9398 allocates 2 captured slots, but its body reads 3"
    ],
    [
      "a64-neg-w93-alloc-loop-pointer",
      null,
      xavA64W93Heap("xfn_w93a19", "xfn_lam_9399", 8n, xavA64W93OwnCall(), [
        xavA64W93Fn("xfn_lam_9399", [
          [sym("add-i"), 1n, 9n, 36n],
          [sym("lbl"), ".Lw93l"],
          [sym("ldur-x"), 0n, 1n, 0n],
          [sym("add-i"), 1n, 1n, 8n],
          [sym("cbnz"), 0n, ".Lw93l"],
          [sym("ret")]
        ])
      ]),
      ("xfn_w93a19@7: rt_alloc_clo of xfn_lam_9399" + wd)
    ],
    [
      "a64-neg-w93-alloc-env-closure-arg",
      null,
      xavA64W93Heap("xfn_w93a25", "xfn_lam_9402", 8n, xavA64W93OwnCall(), [xavA64W93CloReader("xfn_lam_9402", 5n)]),
      ("xfn_w93a25@7: rt_alloc_clo of xfn_lam_9402" + wd)
    ],
    [
      "a64-neg-w93-alloc-env-self-store",
      null,
      xavA64W93Heap("xfn_w93a26", "xfn_lam_9403", 1n, xavA64W93OwnCall(), [
        xavA64W93Fn("xfn_lam_9403", [
          [sym("stur-x"), 9n, 9n, 36n],
          [sym("ldur-x"), 1n, 9n, 36n],
          [sym("ldur-x"), 0n, 1n, 44n],
          [sym("ret")]
        ])
      ]),
      ("xfn_w93a26@7: rt_alloc_clo of xfn_lam_9403" + wd)
    ],
    [
      "a64-neg-w93-alloc-arity-short",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93a27", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, "xfn_lam_9404"],
            [sym("movz"), 1n, 1n, 0n],
            [sym("movz"), 2n, 0n, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]),
          xavA64W93Fn("xfn_lam_9404", [[sym("mov-rr"), 0n, 4n], [sym("ret")]])
        ]
      ],
      "xfn_w93a27@7: rt_alloc_clo of xfn_lam_9404 declares arity 1 in x1, but its body reads 5 argument registers"
    ],
    [
      "a64-neg-w93-alloc-arity-nonconst",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93a28", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, "xfn_lam_9405"],
            [sym("mov-rr"), 1n, 5n],
            [sym("movz"), 2n, 0n, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]),
          xavA64W93Fn("xfn_lam_9405", [[sym("add-i"), 0n, 0n, 8n], [sym("ret")]])
        ]
      ],
      "xfn_w93a28@7: rt_alloc_clo of xfn_lam_9405 declares arity <no same-block constant> in x1, but its body reads 1 argument registers"
    ],
    [
      "a64-neg-w93-alloc-undefined",
      null,
      xavA64W93Heap("xfn_w93a20", "xfn_lam_9400", 8n, xavA64W93OwnCall(), null),
      "xfn_w93a20@3: forbidden cross-unit adr-lbl of non-exported code label: xfn_lam_9400"
    ],
    [
      "a64-neg-w93-alloc-tail-short",
      null,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93a21", [
            [sym("adr-lbl"), 0n, "xfn_lam_9401"],
            [sym("movz"), 1n, 8n, 0n],
            [sym("movz"), 2n, 0n, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("b"), "rt_alloc_clo"]
          ]),
          xavA64W87Reader("xfn_lam_9401")
        ]
      ],
      "xfn_w93a21@5: rt_alloc_clo of xfn_lam_9401 allocates 0 captured slots, but its body reads 1"
    ],
    [
      "a64-neg-w93-movk-mark-sp",
      null,
      xavA64Dump(
        "xfn_w93a22",
        [
          [sym("lbl"), "xfn_w93a22"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("adr-lbl"), 1n, "xfn_w93a22"],
          [sym("movk"), 1n, 16n, 0n],
          [sym("sub-ext"), 31n, 31n, 1n],
          [sym("movz"), 2n, 7n, 0n],
          [sym("stur-x"), 2n, 31n, 0n],
          [sym("add-ext"), 31n, 31n, 1n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "xfn_w93a22@5: unknown dynamic sp adjustment"
    ],
    [
      "a64-neg-w93-ptrmask-overlap-adr-str",
      null,
      xavA64Dump(
        "xfn_w93a23",
        [
          [sym("lbl"), "xfn_w93a23"],
          [sym("ldr-x"), 1n, 28n, 208n],
          [sym("adr-str-x"), 1n, 16n, "xglb_w93a23"],
          [sym("ret")]
        ]
      ),
      "xfn_w93a23@2: forbidden adr-str-x escaping TC/frame/stack pointer to global"
    ],
    [
      "a64-neg-w93-ptrmask-overlap-fmov",
      null,
      xavA64Dump(
        "xfn_w93a24",
        [[sym("lbl"), "xfn_w93a24"], [sym("ldr-x"), 1n, 28n, 208n], [sym("fmov-dx"), 0n, 1n], [sym("ret")]]
      ),
      "xfn_w93a24@2: forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ]
  ];
}

/**
 * Positive W9-3 fixtures: rt_alloc_clo covering every captured slot the body reads (exactly, through a derived pointer,
 * or none beyond the closure head), a body re-entering itself with its unmodified entry x9 (rt_tail_guard, a branch
 * after a copy round trip), and a movk on a tracked constant that stays exact.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64W93PosCases() {
  return [
    [
      "a64-pos-w93-alloc-exact",
      true,
      xavA64W93Heap("xfn_w93ap1", "xfn_lam_9411", 3n, xavA64W93OwnCall(), [
        xavA64W93Fn("xfn_lam_9411", [
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("ldur-x"), 1n, 9n, 44n],
          [sym("ldur-x"), 2n, 9n, 52n],
          [sym("ret")]
        ])
      ])
    ],
    [
      "a64-pos-w93-alloc-head-only",
      true,
      xavA64W93Heap("xfn_w93ap2", "xfn_lam_9412", 0n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9412", [[sym("ldur-x"), 0n, 9n, 4n], [sym("ldur-x"), 1n, 9n, 28n], [sym("ret")]])])
    ],
    [
      "a64-pos-w93-alloc-derived",
      true,
      xavA64W93Heap("xfn_w93ap3", "xfn_lam_9413", 2n, xavA64W93OwnCall(), [xavA64W93Fn("xfn_lam_9413", [[sym("add-i"), 1n, 9n, 8n], [sym("ldur-x"), 0n, 1n, 36n], [sym("ret")]])])
    ],
    [
      "a64-pos-w93-self-tailguard",
      true,
      xavA64Dump(
        "xfn_lam_9414",
        [
          [sym("lbl"), "xfn_lam_9414"],
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("cbz"), 0n, ".Lq"],
          [sym("adr-lbl"), 10n, "xfn_lam_9414"],
          [sym("movz"), 11n, 1n, 0n],
          [sym("b"), "rt_tail_guard"],
          [sym("lbl"), ".Lq"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w93-copy-round-trip-back-edge",
      true,
      xavA64Dump(
        "xfn_lam_9415",
        [
          [sym("lbl"), "xfn_lam_9415"],
          [sym("mov-rr"), 1n, 9n],
          [sym("ldur-x"), 0n, 9n, 36n],
          [sym("mov-rr"), 9n, 1n],
          [sym("cbz"), 0n, ".Lq"],
          [sym("b"), "xfn_lam_9415"],
          [sym("lbl"), ".Lq"],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-w93-stale-env-copy-closure-call",
      true,
      xavA64W93Heap("xfn_w93ap7", "xfn_lam_9416", 1n, xavA64W93OwnCall(), [xavA64W93CloReader("xfn_lam_9416", 1n)])
    ],
    [
      "a64-pos-w93-alloc-arity-exact",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93ap8", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, "xfn_lam_9417"],
            [sym("movz"), 1n, 2n, 0n],
            [sym("movz"), 2n, 0n, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]),
          xavA64W93Fn("xfn_lam_9417", [[sym("add-r"), 0n, 0n, 1n], [sym("ret")]])
        ]
      ]
    ],
    [
      "a64-pos-w93-arity0-funcall-tail",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93ap9", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, "xfn_lam_9418"],
            [sym("movz"), 1n, 0n, 0n],
            [sym("movz"), 2n, 1n, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]),
          xavA64W93Fn("xfn_lam_9418", [[sym("ldur-x"), 0n, 9n, 36n], [sym("b"), "xfn_w93ap9f"]]),
          xavA64W93Fn("xfn_w93ap9f", [
            [sym("and-bm"), 1n, 0n, 0n, 2n],
            [sym("cmp-i"), 1n, 4n],
            [sym("bcond"), "ne", ".Lq"],
            [sym("ldur-x"), 17n, 0n, 12n],
            [sym("cbnz"), 17n, ".Lq"],
            [sym("mov-rr"), 9n, 0n],
            [sym("ldur-x"), 16n, 9n, 4n],
            [sym("br"), 16n],
            [sym("lbl"), ".Lq"],
            [sym("ret")]
          ])
        ]
      ]
    ],
    [
      "a64-pos-w93-mv2-return-arity0",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          xavA64W93Fn("xfn_w93ap10", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("adr-lbl"), 0n, "xfn_lam_9419"],
            [sym("movz"), 1n, 0n, 0n],
            [sym("movz"), 2n, 1n, 0n],
            [sym("movz"), 3n, 7n, 0n],
            [sym("bl"), "rt_alloc_clo"],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ]),
          xavA64W93Fn("xfn_lam_9419", [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("ldur-x"), 0n, 9n, 36n],
            [sym("mov-rr"), 1n, 0n],
            [sym("movz"), 16n, 2n, 0n],
            [sym("str-x"), 16n, 28n, 216n],
            [sym("ldr-x"), 16n, 29n, 0n],
            [sym("str-x"), 16n, 28n, 224n],
            [sym("mov-rr"), 31n, 29n],
            [sym("ldp-post"), 29n, 30n, 31n, 2n],
            [sym("ret")]
          ])
        ]
      ]
    ],
    [
      "a64-pos-w93-movk-const-sp",
      true,
      xavA64Dump(
        "xfn_w93ap6",
        [
          [sym("lbl"), "xfn_w93ap6"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("movz"), 1n, 16n, 0n],
          [sym("movk"), 1n, 0n, 1n],
          [sym("sub-ext"), 31n, 31n, 1n],
          [sym("movz"), 2n, 7n, 0n],
          [sym("stur-x"), 2n, 31n, 0n],
          [sym("add-ext"), 31n, 31n, 1n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      )
    ]
  ];
}

/**
 * Positive AArch64 ISR x9 save/reload regressions: single-exit, multi-exit, and tail-merged epilogues restoring
 * an entry-block x9 save only at epilogue tails are not x9 closure-environment reads.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64IsrX9PosCases() {
  return [
    [
      "a64-pos-isr-x9-save-reload",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64p1a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64p1a"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("bl"), "xfn_isr_a64p1b"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_isr_a64p1b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64p1b"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("movz"), 9n, 0n, 0n],
              [sym("movz"), 0n, 7n, 0n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ]
    ],
    [
      "a64-pos-isr-x9-multi-exit",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64p2",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64p2"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stp-off"), 9n, 10n, 29n, -2n],
              [sym("cmp-i"), 1n, 8n],
              [sym("bcond"), "lt", 29n],
              [sym("movz"), 0n, 29n, 0n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")],
              [sym("lbl"), 29n],
              [sym("movn"), 0n, 0n, 0n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ]
    ],
    [
      "a64-pos-isr-x9-tail-merged-epi",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64p3",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64p3"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stp-off"), 9n, 10n, 29n, -2n],
              [sym("cmp-i"), 1n, 8n],
              [sym("bcond"), "ge", ".Lge"],
              [sym("movn"), 0n, 0n, 0n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("b"), ".Ltm_0"],
              [sym("lbl"), ".Lge"],
              [sym("movz"), 0n, 0n, 0n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("lbl"), ".Ltm_0"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ]
    ],
    [
      "a64-pos-isr-arg-save-loop",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-alien-s",
        null,
        null,
        [
          [
            "isr_loop_p",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "isr_loop_p"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stp-off"), 19n, 20n, 29n, -2n],
              [sym("mov-rr"), 19n, 0n],
              [sym("movz"), 20n, 0n, 0n],
              [sym("lbl"), 1n],
              [sym("cmp-r"), 20n, 19n],
              [sym("bcond"), "ge", 2n],
              [sym("mov-rr"), 0n, 20n],
              [sym("movz"), 1n, 1n, 0n],
              [sym("bl"), "isr_hlp_p"],
              [sym("add-i"), 20n, 20n, 1n],
              [sym("b"), 1n],
              [sym("lbl"), 2n],
              [sym("mov-rr"), 0n, 20n],
              [sym("ldp-off"), 19n, 20n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "isr_hlp_p",
            0n,
            48n,
            true,
            [
              [sym("lbl"), "isr_hlp_p"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 48n],
              [sym("stp-off"), 3n, 2n, 29n, -2n],
              [sym("stp-off"), 5n, 4n, 29n, -4n],
              [sym("stp-off"), 7n, 6n, 29n, -6n],
              [sym("add-r"), 0n, 0n, 1n],
              [sym("ldp-off"), 3n, 2n, 29n, -2n],
              [sym("ldp-off"), 5n, 4n, 29n, -4n],
              [sym("ldp-off"), 7n, 6n, 29n, -6n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Negative AArch64 ISR x9 save/reload regressions: mid-body reload, sp-based ldp-off/ldr-w/ldp-post laundering,
 * add-ext sp aliasing, and multi-exit closure-env reads must still mark the callee as an x9 closure-environment reader.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64IsrX9NegCases() {
  return [
    [
      "a64-neg-isr-x9-mid-reload",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n1a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n1a"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("bl"), "xfn_isr_a64n1b"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_isr_a64n1b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n1b"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldur-x"), 0n, 29n, -16n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-isr-arg-mid-reload",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-alien-s",
        null,
        null,
        [
          [
            "isr_loop_n1",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "isr_loop_n1"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stp-off"), 19n, 20n, 29n, -2n],
              [sym("mov-rr"), 19n, 0n],
              [sym("movz"), 20n, 0n, 0n],
              [sym("lbl"), 1n],
              [sym("cmp-r"), 20n, 19n],
              [sym("bcond"), "ge", 2n],
              [sym("mov-rr"), 0n, 20n],
              [sym("movz"), 1n, 1n, 0n],
              [sym("bl"), "isr_hlp_n1"],
              [sym("add-i"), 20n, 20n, 1n],
              [sym("b"), 1n],
              [sym("lbl"), 2n],
              [sym("mov-rr"), 0n, 20n],
              [sym("ldp-off"), 19n, 20n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "isr_hlp_n1",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "isr_hlp_n1"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stp-off"), 3n, 2n, 29n, -2n],
              [sym("ldur-x"), 0n, 29n, -16n],
              [sym("ldp-off"), 3n, 2n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "call-clobbered dead register passed in x3 to isr_hlp_n1"
    ],
    [
      "a64-neg-isr-arg-mv-store",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-alien-s",
        null,
        null,
        [
          [
            "isr_loop_n2",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "isr_loop_n2"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stp-off"), 19n, 20n, 29n, -2n],
              [sym("mov-rr"), 19n, 0n],
              [sym("movz"), 20n, 0n, 0n],
              [sym("lbl"), 1n],
              [sym("cmp-r"), 20n, 19n],
              [sym("bcond"), "ge", 2n],
              [sym("mov-rr"), 0n, 20n],
              [sym("movz"), 1n, 1n, 0n],
              [sym("bl"), "isr_hlp_n2"],
              [sym("add-i"), 20n, 20n, 1n],
              [sym("b"), 1n],
              [sym("lbl"), 2n],
              [sym("mov-rr"), 0n, 20n],
              [sym("ldp-off"), 19n, 20n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "isr_hlp_n2",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "isr_hlp_n2"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 32n],
              [sym("stp-off"), 3n, 2n, 29n, -2n],
              [sym("movz"), 16n, 4n, 0n],
              [sym("stur-x"), 16n, 28n, 216n],
              [sym("add-r"), 0n, 0n, 1n],
              [sym("ldp-off"), 3n, 2n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "call-clobbered dead register passed in x2 to isr_hlp_n2"
    ],
    [
      "a64-neg-isr-x9-sp-ldpoff",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n2a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n2a"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("bl"), "xfn_isr_a64n2b"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_isr_a64n2b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n2b"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldp-off"), 0n, 1n, 31n, 0n],
              [sym("ldur-x"), 2n, 0n, 36n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-isr-x9-sp-ldrw",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n3a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n3a"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("bl"), "xfn_isr_a64n3b"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_isr_a64n3b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n3b"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldr-w"), 0n, 31n, 0n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-isr-x9-add-ext-sp",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n4a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n4a"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("bl"), "xfn_isr_a64n4b"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_isr_a64n4b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n4b"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("movz"), 1n, 0n, 0n],
              [sym("add-ext"), 0n, 31n, 1n],
              [sym("ldur-x"), 2n, 0n, 0n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-isr-x9-ldp-post-sp",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n5a",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n5a"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 9n, 4096n, 0n],
              [sym("bl"), "xfn_isr_a64n5b"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          [
            "xfn_isr_a64n5b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n5b"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stur-x"), 9n, 29n, -16n],
              [sym("ldp-post"), 0n, 1n, 31n, 2n],
              [sym("ldur-x"), 9n, 29n, -16n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-isr-x9-multi-exit-env-read",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n6",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n6"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stp-off"), 9n, 10n, 29n, -2n],
              [sym("cmp-i"), 1n, 8n],
              [sym("bcond"), "ge", ".Lge"],
              [sym("ldr-x"), 0n, 9n, 8n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")],
              [sym("lbl"), ".Lge"],
              [sym("movz"), 0n, 0n, 0n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ],
    [
      "a64-neg-isr-x9-tail-merge-bad-jump",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_isr_a64n7",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_isr_a64n7"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("sub-i"), 31n, 31n, 16n],
              [sym("stp-off"), 9n, 10n, 29n, -2n],
              [sym("cmp-i"), 1n, 8n],
              [sym("bcond"), "ge", ".Lge"],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("b"), ".Lbad"],
              [sym("lbl"), ".Lbad"],
              [sym("mov-rr"), 0n, 9n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")],
              [sym("lbl"), ".Lge"],
              [sym("movz"), 0n, 0n, 0n],
              [sym("ldp-off"), 9n, 10n, 29n, -2n],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      "reads x9 as its closure environment"
    ]
  ];
}

/**
 * Frame-link negatives (R141): a load that may read a saved frame link (the own saved x29 through x29, its sp alias, a
 * pair, a partial or misaligned word, a caller-frame word, a stale word below sp, the caller's frame record through x29
 * of an unframed function or a catch record, a register-offset frame load) is an unknown-offset frame pointer, so the
 * store through it into the caller's frame record (its saved x30 included), its escape and its return are refused, an
 * FP/SIMD load of it is refused outright, and `ret` may not return a frame, stack or TC pointer in x0.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegFrameLinkCases() {
  const un = "store through unknown-offset frame/TC pointer x";
  const rx = "ret returns a frame/stack/TC pointer in x0";
  const fp = "saved frame link escapes into an FP/SIMD register";
  return [
    [
      "a64-neg-link-saved-x29-store-x30",
      true,
      xavA64W6Framed(
        "xfn_lnka01",
        [[sym("ldr-x"), 9n, 29n, 0n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_lnka01@6: " + un + "9")
    ],
    [
      "a64-neg-link-saved-x29-sp-alias",
      true,
      xavA64W6Framed(
        "xfn_lnka02",
        [[sym("ldr-x"), 9n, 31n, 32n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_lnka02@6: " + un + "9")
    ],
    [
      "a64-neg-link-below-sp-return",
      true,
      xavA64W6Framed("xfn_lnka03", [[sym("ldur-x"), 0n, 31n, -16n]]),
      ("xfn_lnka03@7: " + rx)
    ],
    [
      "a64-neg-link-caller-frame-word",
      true,
      xavA64W6Framed(
        "xfn_lnka04",
        [[sym("ldr-x"), 9n, 29n, 16n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_lnka04@6: " + un + "9")
    ],
    [
      "a64-neg-link-unframed-caller-record",
      true,
      xavA64Dump(
        "xfn_lnka05",
        [
          [sym("lbl"), "xfn_lnka05"],
          [sym("ldr-x"), 9n, 29n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n],
          [sym("ret")]
        ]
      ),
      ("xfn_lnka05@3: " + un + "9")
    ],
    [
      "a64-neg-link-ldp-pair",
      true,
      xavA64W6Framed(
        "xfn_lnka06",
        [[sym("ldp-off"), 9n, 10n, 29n, 0n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_lnka06@6: " + un + "9")
    ],
    [
      "a64-neg-link-fp-load-d",
      true,
      xavA64W6Framed(
        "xfn_lnka07",
        [
          [sym("ldr-d"), 0n, 29n, 0n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      ),
      ("xfn_lnka07@4: " + fp)
    ],
    [
      "a64-neg-link-fp-load-q",
      true,
      xavA64W6Framed(
        "xfn_lnka08",
        [
          [sym("ldr-q"), 0n, 29n, 0n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      ),
      ("xfn_lnka08@4: " + fp)
    ],
    [
      "a64-neg-link-partial-w",
      true,
      xavA64W6Framed(
        "xfn_lnka09",
        [[sym("ldr-w"), 9n, 29n, 0n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_lnka09@6: " + un + "9")
    ],
    [
      "a64-neg-link-two-hop",
      true,
      xavA64W6Framed(
        "xfn_lnka10",
        [
          [sym("ldr-x"), 9n, 29n, 0n],
          [sym("ldr-x"), 10n, 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 10n, 8n]
        ]
      ),
      ("xfn_lnka10@7: " + un + "10")
    ],
    [
      "a64-neg-link-copy",
      true,
      xavA64W6Framed(
        "xfn_lnka11",
        [
          [sym("ldr-x"), 9n, 29n, 0n],
          [sym("mov-rr"), 10n, 9n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 10n, 8n]
        ]
      ),
      ("xfn_lnka11@7: " + un + "10")
    ],
    [
      "a64-neg-link-add",
      true,
      xavA64W6Framed(
        "xfn_lnka12",
        [
          [sym("ldr-x"), 9n, 29n, 0n],
          [sym("add-i"), 10n, 9n, 8n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 10n, 0n]
        ]
      ),
      ("xfn_lnka12@7: " + un + "10")
    ],
    [
      "a64-neg-link-escape-store",
      true,
      xavA64W6Framed("xfn_lnka13", [[sym("ldr-x"), 9n, 29n, 0n], [sym("str-x"), 9n, 31n, 0n]]),
      "xfn_lnka13@5: forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-link-misaligned",
      true,
      xavA64W6Framed(
        "xfn_lnka14",
        [[sym("ldur-x"), 9n, 29n, 4n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_lnka14@6: " + un + "9")
    ],
    [
      "a64-neg-link-unframed-sp-caller-word",
      true,
      xavA64Dump(
        "xfn_lnka15",
        [
          [sym("lbl"), "xfn_lnka15"],
          [sym("ldr-x"), 9n, 31n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n],
          [sym("ret")]
        ]
      ),
      ("xfn_lnka15@3: " + un + "9")
    ],
    [
      "a64-neg-link-catch-record-x29",
      true,
      xavA64W6Framed(
        "xfn_lnka16",
        [
          [sym("ldr-x"), 9n, 28n, 208n],
          [sym("ldr-x"), 10n, 9n, 8n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 10n, 8n]
        ]
      ),
      ("xfn_lnka16@7: " + un + "10")
    ],
    [
      "a64-neg-link-reg-offset-return",
      true,
      xavA64W6Framed("xfn_lnka17", [[sym("movz"), 10n, 0n, 0n], [sym("ldr-rx"), 0n, 29n, 10n, 0n]]),
      ("xfn_lnka17@8: " + rx)
    ],
    [
      "a64-neg-ret-saved-x29",
      true,
      xavA64Dump(
        "xfn_lnka18",
        [
          [sym("lbl"), "xfn_lnka18"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("ldr-x"), 0n, 29n, 0n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      ("xfn_lnka18@6: " + rx)
    ],
    [
      "a64-neg-ret-x29",
      true,
      xavA64Dump("xfn_lnka19", [[sym("lbl"), "xfn_lnka19"], [sym("mov-rr"), 0n, 29n], [sym("ret")]]),
      ("xfn_lnka19@2: " + rx)
    ],
    [
      "a64-neg-ret-sp",
      true,
      xavA64Dump("xfn_lnka20", [[sym("lbl"), "xfn_lnka20"], [sym("mov-rr"), 0n, 31n], [sym("ret")]]),
      ("xfn_lnka20@2: " + rx)
    ],
    [
      "a64-neg-ret-tc",
      true,
      xavA64Dump("xfn_lnka21", [[sym("lbl"), "xfn_lnka21"], [sym("mov-rr"), 0n, 28n], [sym("ret")]]),
      ("xfn_lnka21@2: " + rx)
    ]
  ];
}

/**
 * Frame-link positives (R141): the saved x30 and own stack words still load, a heap word still spills, a saved x29 only
 * compared with x29 stays harmless, and the compiled multi-value publication of the caller's frame pointer (a load of
 * the saved x29 stored as the multi-value marker [x28 + 224]) still verifies.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64FrameLinkPosCases() {
  return [
    [
      "a64-pos-link-saved-x30-compare",
      true,
      xavA64W6Framed("xfn_lnkb01", [[sym("ldr-x"), 9n, 29n, 8n], [sym("cmp-i"), 9n, 0n]])
    ],
    [
      "a64-pos-link-own-slot-reload",
      true,
      xavA64W6Framed(
        "xfn_lnkb02",
        [
          [sym("movz"), 9n, 7n, 0n],
          [sym("str-x"), 9n, 31n, 0n],
          [sym("ldr-x"), 10n, 31n, 0n],
          [sym("mov-rr"), 0n, 10n]
        ]
      )
    ],
    [
      "a64-pos-link-heap-load-spill",
      true,
      xavA64W6Framed("xfn_lnkb03", [[sym("ldr-x"), 9n, 0n, 0n], [sym("str-x"), 9n, 31n, 0n]])
    ],
    [
      "a64-pos-link-saved-x29-compare",
      true,
      xavA64W6Framed("xfn_lnkb04", [[sym("ldr-x"), 9n, 29n, 0n], [sym("cmp-r"), 9n, 29n]])
    ],
    [
      "a64-pos-link-mv-marker-caller-fp",
      true,
      xavA64W6Framed(
        "xfn_lnkb05",
        [
          [sym("movz"), 16n, 2n, 0n],
          [sym("str-x"), 16n, 28n, 216n],
          [sym("ldr-x"), 16n, 29n, 0n],
          [sym("str-x"), 16n, 28n, 224n]
        ]
      )
    ]
  ];
}

/**
 * TC-link negatives (R141b): the multi-value marker [x28 + 224] holds the caller's frame pointer (any function may
 * publish its saved x29 there), so every reload of it, and of any other private TC word, is an unknown-offset pointer
 * or refused: an FP/SIMD load whose span leaves the plain-data TC ranges (single, pair, partial, through x28, a TC
 * pointer or a register offset, own x29, the TC base, the unwind record), an acquire or exclusive load through a TC
 * pointer, a register-offset load with x28, a TC pointer or an unknown-offset pointer as base or index, and GPR loads of
 * the xa-try / sandbox unwind record [344, 400) or of spans crossing a plain range's end.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegTcLinkCases() {
  const un = "store through unknown-offset frame/TC pointer x";
  const rx = "ret returns a frame/stack/TC pointer in x0";
  const es = "forbidden store escaping TC/frame/stack pointer to memory";
  const fp = "private thread-context word escapes into an FP/SIMD register";
  const pub = [[sym("ldr-x"), 16n, 29n, 0n], [sym("str-x"), 16n, 28n, 224n]];
  return [
    [
      "a64-neg-tcl-fp-ldr-d-marker",
      true,
      xavA64W6Framed(
        "xfn_tcla01",
        append(
          pub,
          [
            [sym("ldr-d"), 0n, 28n, 224n],
            [sym("fmov-xd"), 9n, 0n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tcla01@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldr-d-marker-ret",
      true,
      xavA64W6Framed("xfn_tcla02", append(pub, [[sym("ldr-d"), 0n, 28n, 224n], [sym("fmov-xd"), 0n, 0n]])),
      ("xfn_tcla02@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldp-d-span",
      true,
      xavA64W6Framed(
        "xfn_tcla03",
        append(
          pub,
          [
            [sym("ldp-d-off"), 0n, 1n, 28n, 27n],
            [sym("fmov-xd"), 9n, 1n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tcla03@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldur-q-span",
      true,
      xavA64W6Framed(
        "xfn_tcla04",
        append(
          pub,
          [
            [sym("ldur-q"), 0n, 28n, 216n],
            [sym("v-umov-d"), 9n, 0n, 1n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tcla04@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldur-s-halves",
      true,
      xavA64W6Framed(
        "xfn_tcla05",
        append(
          pub,
          [
            [sym("ldur-s"), 0n, 28n, 224n],
            [sym("ldur-s"), 1n, 28n, 228n],
            [sym("fmov-xs"), 9n, 0n],
            [sym("fmov-xs"), 10n, 1n],
            [sym("orr-r-lsl"), 0n, 9n, 10n, 32n]
          ]
        )
      ),
      ("xfn_tcla05@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-tc-alias",
      true,
      xavA64W6Framed(
        "xfn_tcla06",
        [
          [sym("ldr-x"), 16n, 29n, 0n],
          [sym("add-i"), 11n, 28n, 224n],
          [sym("str-x"), 16n, 11n, 0n],
          [sym("ldr-d"), 0n, 11n, 0n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      ),
      "xfn_tcla06@6: forbidden MV count/marker store through non-x28 TC copy [x28 + 224]"
    ],
    [
      "a64-neg-tcl-fp-tc-alias-load",
      true,
      xavA64W6Framed(
        "xfn_tcla06b",
        [
          [sym("ldr-x"), 16n, 29n, 0n],
          [sym("str-x"), 16n, 28n, 224n],
          [sym("add-i"), 11n, 28n, 224n],
          [sym("ldr-d"), 0n, 11n, 0n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      ),
      ("xfn_tcla06b@7: " + fp)
    ],
    [
      "a64-neg-tcl-fp-own-x29",
      true,
      xavA64W6Framed(
        "xfn_tcla07",
        [
          [sym("str-x"), 29n, 28n, 224n],
          [sym("ldr-d"), 0n, 28n, 224n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      ),
      ("xfn_tcla07@5: " + fp)
    ],
    [
      "a64-neg-tcl-fp-tc-base",
      true,
      xavA64W6Framed(
        "xfn_tcla08",
        [
          [sym("ldr-d"), 0n, 28n, 0n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 0n, 0n],
          [sym("str-x"), 0n, 9n, 208n]
        ]
      ),
      ("xfn_tcla08@4: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldp-q-span",
      true,
      xavA64W6Framed(
        "xfn_tcla09",
        append(
          pub,
          [
            [sym("ldp-q-off"), 0n, 1n, 28n, 13n],
            [sym("fmov-xd"), 9n, 1n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tcla09@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-unwind-record",
      true,
      xavA64W6Framed(
        "xfn_tcla10",
        [
          [sym("ldr-d"), 0n, 28n, 344n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      ),
      ("xfn_tcla10@4: " + fp)
    ],
    [
      "a64-neg-tcl-ldar-marker",
      true,
      xavA64W6Framed(
        "xfn_tclb01",
        append(
          pub,
          [
            [sym("add-i"), 10n, 28n, 224n],
            [sym("ldar-x"), 9n, 10n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tclb01@9: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldaxr-marker",
      true,
      xavA64W6Framed(
        "xfn_tclb02",
        append(
          pub,
          [
            [sym("add-i"), 10n, 28n, 224n],
            [sym("ldaxr-x"), 9n, 10n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tclb02@9: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldar-w-halves",
      true,
      xavA64W6Framed(
        "xfn_tclb03",
        append(
          pub,
          [
            [sym("add-i"), 10n, 28n, 224n],
            [sym("ldar-w"), 9n, 10n],
            [sym("add-i"), 11n, 28n, 228n],
            [sym("ldar-w"), 12n, 11n],
            [sym("orr-r-lsl"), 9n, 9n, 12n, 32n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 9n, 8n]
          ]
        )
      ),
      ("xfn_tclb03@12: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldar-ret",
      true,
      xavA64W6Framed(
        "xfn_tclb04",
        append(pub, [[sym("add-i"), 10n, 28n, 224n], [sym("ldar-x"), 0n, 10n]])
      ),
      ("xfn_tclb04@10: " + rx)
    ],
    [
      "a64-neg-tcl-ldar-tc-base",
      true,
      xavA64W6Framed(
        "xfn_tclb05",
        [[sym("ldar-x"), 9n, 28n], [sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 9n, 208n]]
      ),
      ("xfn_tclb05@6: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldr-rx-base-ret",
      true,
      xavA64W6Framed(
        "xfn_tclc01",
        append(pub, [[sym("movz"), 10n, 224n, 0n], [sym("ldr-rx"), 0n, 28n, 10n, 0n]])
      ),
      ("xfn_tclc01@10: " + rx)
    ],
    [
      "a64-neg-tcl-ldr-rx-index-ret",
      true,
      xavA64W6Framed(
        "xfn_tclc02",
        append(pub, [[sym("movz"), 10n, 224n, 0n], [sym("ldr-rx"), 0n, 10n, 28n, 0n]])
      ),
      ("xfn_tclc02@10: " + rx)
    ],
    [
      "a64-neg-tcl-ldr-rx-heap-launder",
      true,
      xavA64W6Framed(
        "xfn_tclc03",
        append(
          pub,
          [
            [sym("movz"), 10n, 224n, 0n],
            [sym("ldr-rx"), 9n, 28n, 10n, 0n],
            [sym("str-x"), 9n, 0n, 0n],
            [sym("ldr-x"), 11n, 0n, 0n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 11n, 8n]
          ]
        )
      ),
      ("xfn_tclc03@8: " + es)
    ],
    [
      "a64-neg-tcl-ldr-rd-heap-launder",
      true,
      xavA64W6Framed(
        "xfn_tclc04",
        append(
          pub,
          [
            [sym("movz"), 10n, 224n, 0n],
            [sym("ldr-rd"), 0n, 28n, 10n, 0n],
            [sym("fmov-xd"), 9n, 0n],
            [sym("str-x"), 9n, 0n, 0n],
            [sym("ldr-x"), 11n, 0n, 0n],
            [sym("movz"), 0n, 4096n, 0n],
            [sym("str-x"), 0n, 11n, 8n]
          ]
        )
      ),
      ("xfn_tclc04@7: " + fp)
    ],
    [
      "a64-neg-tcl-ldr-rx-tc-alias-ret",
      true,
      xavA64W6Framed(
        "xfn_tclc05",
        append(
          pub,
          [[sym("add-i"), 11n, 28n, 200n], [sym("movz"), 10n, 24n, 0n], [sym("ldr-rx"), 0n, 11n, 10n, 0n]]
        )
      ),
      ("xfn_tclc05@11: " + rx)
    ],
    [
      "a64-neg-tcl-ldr-rx-unk-index-ret",
      true,
      xavA64W6Framed(
        "xfn_tclc06",
        append(
          pub,
          [[sym("ldr-x"), 12n, 28n, 224n], [sym("movz"), 10n, 0n, 0n], [sym("ldr-rx"), 0n, 10n, 12n, 0n]]
        )
      ),
      ("xfn_tclc06@11: " + rx)
    ],
    [
      "a64-neg-tcl-unwind-host-x29",
      true,
      xavA64W6Framed(
        "xfn_tcld01",
        [[sym("ldr-x"), 9n, 28n, 344n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]
      ),
      ("xfn_tcld01@6: " + un + "9")
    ],
    [
      "a64-neg-tcl-unwind-host-sp-ret",
      true,
      xavA64W6Framed("xfn_tcld02", [[sym("ldr-x"), 0n, 28n, 352n]]),
      ("xfn_tcld02@7: " + rx)
    ],
    [
      "a64-neg-tcl-span-crosses-344",
      true,
      xavA64W6Framed(
        "xfn_tcld03",
        [[sym("add-i"), 11n, 28n, 320n], [sym("ldur-x"), 9n, 11n, 20n], [sym("str-x"), 9n, 0n, 0n]]
      ),
      ("xfn_tcld03@6: " + es)
    ],
    [
      "a64-neg-tcl-span-crosses-8704",
      true,
      xavA64W6Framed(
        "xfn_tcld04",
        [
          [sym("add-i"), 11n, 28n, 4095n],
          [sym("add-i"), 11n, 11n, 4095n],
          [sym("add-i"), 11n, 11n, 510n],
          [sym("ldur-x"), 9n, 11n, 0n],
          [sym("str-x"), 9n, 0n, 0n]
        ]
      ),
      ("xfn_tcld04@8: " + es)
    ]
  ];
}

/**
 * TC-link positives (R141b): plain-data TC words still load into GPR and FP/SIMD registers (single, pair, partial and
 * acquire loads, spans ending exactly at a range's end) and spill to the heap, and a GPR reload of the multi-value
 * marker may still be compared.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64TcLinkPosCases() {
  return [
    [
      "a64-pos-tcl-fp-plain",
      true,
      xavA64W6Framed(
        "xfn_tclp01",
        [
          [sym("ldr-d"), 0n, 28n, 232n],
          [sym("ldr-q"), 1n, 28n, 512n],
          [sym("ldp-d-off"), 2n, 3n, 28n, 29n],
          [sym("ldur-s"), 4n, 28n, 216n],
          [sym("ldr-d"), 5n, 28n, 328n],
          [sym("ldp-q-off"), 6n, 7n, 28n, 33n]
        ]
      )
    ],
    [
      "a64-pos-tcl-acquire-plain",
      true,
      xavA64W6Framed(
        "xfn_tclp02",
        [
          [sym("add-i"), 10n, 28n, 232n],
          [sym("ldar-x"), 9n, 10n],
          [sym("str-x"), 9n, 0n, 0n],
          [sym("add-i"), 11n, 28n, 512n],
          [sym("ldaxr-w"), 12n, 11n],
          [sym("str-x"), 12n, 0n, 8n]
        ]
      )
    ],
    [
      "a64-pos-tcl-gpr-plain",
      true,
      xavA64W6Framed(
        "xfn_tclp03",
        [
          [sym("ldr-x"), 9n, 28n, 216n],
          [sym("str-x"), 9n, 0n, 0n],
          [sym("ldr-x"), 10n, 28n, 336n],
          [sym("str-x"), 10n, 0n, 8n],
          [sym("ldr-x"), 11n, 28n, 320n],
          [sym("str-x"), 11n, 0n, 16n],
          [sym("add-i12"), 13n, 28n, 15n],
          [sym("ldr-x"), 12n, 13n, 4056n],
          [sym("str-x"), 12n, 0n, 24n]
        ]
      )
    ],
    [
      "a64-pos-tcl-span-edges",
      true,
      xavA64W6Framed(
        "xfn_tclp04",
        [
          [sym("ldr-x"), 9n, 28n, 256n],
          [sym("str-x"), 9n, 0n, 0n],
          [sym("ldr-x"), 10n, 28n, 8696n],
          [sym("str-x"), 10n, 0n, 8n],
          [sym("ldr-x"), 11n, 28n, 496n],
          [sym("str-x"), 11n, 0n, 16n],
          [sym("ldr-x"), 12n, 28n, 168n],
          [sym("str-x"), 12n, 0n, 24n]
        ]
      )
    ],
    [
      "a64-pos-tcl-marker-compare",
      true,
      xavA64W6Framed("xfn_tclp05", [[sym("ldr-x"), 16n, 28n, 224n], [sym("cmp-r"), 16n, 29n]])
    ]
  ];
}

/**
 * Negatives (R141c): an `adr-lbl` result holds a symbolic code-address marker, never a byte offset, so adding one
 * label address to x28, x29, sp or an exact stack pointer and subtracting another (both markers cancel in the verifier,
 * not at run time) yields an unknown-offset pointer; and a catch handler starts with x9 (the popped record), x19..x25
 * and every x8..x27 that held a frame, TC or catch pointer before the throw as unknown-offset pointers, and x16 (the
 * handler address) static-address tainted.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegR141cCases() {
  const un = "store through unknown-offset frame/TC pointer x";
  const rx = "ret returns a frame/stack/TC pointer in x0";
  const es = "forbidden store escaping TC/frame/stack pointer to memory";
  const pub = [[sym("ldr-x"), 16n, 29n, 0n], [sym("str-x"), 16n, 28n, 224n]];
  const lb = [
    [sym("lbl"), ".L1"],
    [sym("nop")],
    [sym("nop")],
    [sym("lbl"), ".L2"],
    [sym("adr-lbl"), 11n, ".L1"],
    [sym("adr-lbl"), 12n, ".L2"]
  ];
  const ld = [
    [sym("str-x"), 9n, 0n, 0n],
    [sym("ldr-x"), 11n, 0n, 0n],
    [sym("movz"), 0n, 4096n, 0n],
    [sym("str-x"), 0n, 11n, 8n]
  ];
  return [
    [
      "a64-neg-r141c-lbl-tc-marker-ret",
      true,
      xavA64W6Framed(
        "xfn_r141c01",
        append(
          pub,
          append(
            lb,
            [[sym("add-r"), 10n, 28n, 11n], [sym("sub-r"), 10n, 10n, 12n], [sym("ldr-x"), 0n, 10n, 232n]]
          )
        )
      ),
      ("xfn_r141c01@17: " + rx)
    ],
    [
      "a64-neg-r141c-lbl-tc-marker-launder",
      true,
      xavA64W6Framed(
        "xfn_r141c02",
        append(
          pub,
          append(
            lb,
            append(
              [[sym("add-r"), 10n, 28n, 11n], [sym("sub-r"), 10n, 10n, 12n], [sym("ldr-x"), 9n, 10n, 232n]],
              ld
            )
          )
        )
      ),
      ("xfn_r141c02@15: " + es)
    ],
    [
      "a64-neg-r141c-lbl-tc-marker-fp",
      true,
      xavA64W6Framed(
        "xfn_r141c03",
        append(
          pub,
          append(
            lb,
            [
              [sym("add-r"), 10n, 28n, 11n],
              [sym("sub-r"), 10n, 10n, 12n],
              [sym("ldr-d"), 0n, 10n, 232n],
              [sym("fmov-xd"), 0n, 0n]
            ]
          )
        )
      ),
      "xfn_r141c03@14: saved frame link escapes into an FP/SIMD register"
    ],
    [
      "a64-neg-r141c-lbl-x29-link",
      true,
      xavA64W6Framed(
        "xfn_r141c04",
        append(
          lb,
          append(
            [[sym("add-r"), 10n, 29n, 12n], [sym("sub-r"), 10n, 10n, 11n], [sym("ldur-x"), 9n, 10n, -8n]],
            ld
          )
        )
      ),
      ("xfn_r141c04@13: " + es)
    ],
    [
      "a64-neg-r141c-lbl-unwind-record",
      true,
      xavA64W6Framed(
        "xfn_r141c05",
        append(
          lb,
          append(
            [[sym("add-r"), 10n, 28n, 12n], [sym("sub-r"), 10n, 10n, 11n], [sym("ldr-x"), 9n, 10n, 336n]],
            ld
          )
        )
      ),
      ("xfn_r141c05@13: " + es)
    ],
    [
      "a64-neg-r141c-lbl-fn-entry",
      true,
      xavA64Dump2(
        "xfn_r141c06",
        [
          [sym("lbl"), "xfn_r141c06"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("ldr-x"), 16n, 29n, 0n],
          [sym("str-x"), 16n, 28n, 224n],
          [sym("adr-lbl"), 11n, "xfn_w6sib"],
          [sym("adr-lbl"), 12n, "xfn_r141c06"],
          [sym("add-r"), 10n, 28n, 11n],
          [sym("sub-r"), 10n, 10n, 12n],
          [sym("ldr-x"), 0n, 10n, 232n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      ("xfn_r141c06@11: " + rx)
    ],
    [
      "a64-neg-r141c-lbl-sp-ext",
      true,
      xavA64Dump(
        "xfn_r141c07",
        cons(
          [sym("lbl"), "xfn_r141c07"],
          cons(
            [sym("sub-i"), 31n, 31n, 16n],
            append(
              lb,
              [
                [sym("add-ext"), 10n, 31n, 12n],
                [sym("sub-ext"), 10n, 10n, 11n],
                [sym("ldr-x"), 0n, 10n, 8n],
                [sym("add-i"), 31n, 31n, 16n],
                [sym("ret")]
              ]
            )
          )
        )
      ),
      ("xfn_r141c07@12: " + rx)
    ],
    [
      "a64-neg-r141c-catch-x19-link",
      true,
      xavA64W6CatchFn(
        "xfn_r141c08",
        [[sym("ldr-x"), 19n, 29n, 0n], [sym("b"), "rt_prim_oob"]],
        [[sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 19n, 8n]]
      ),
      ("xfn_r141c08@38: " + un + "19")
    ],
    [
      "a64-neg-r141c-catch-x20-tc",
      true,
      xavA64W6CatchFn(
        "xfn_r141c09",
        [[sym("mov-rr"), 20n, 28n], [sym("b"), "rt_prim_oob"]],
        [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 20n, 496n]]
      ),
      ("xfn_r141c09@38: " + un + "20")
    ],
    [
      "a64-neg-r141c-catch-x19-ret",
      true,
      xavA64W6CatchFn(
        "xfn_r141c10",
        [[sym("ldr-x"), 19n, 29n, 0n], [sym("bl"), "rt_b_car"], [sym("ldur-x"), 19n, 29n, -16n]],
        [[sym("mov-rr"), 0n, 19n]]
      ),
      ("xfn_r141c10@50: " + rx)
    ],
    [
      "a64-neg-r141c-catch-x9-record",
      true,
      xavA64R141cX9Catch("xfn_r141c11", [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 9n, 24n]]),
      ("xfn_r141c11@38: " + un + "9")
    ],
    [
      "a64-neg-r141c-catch-x22-thrower",
      true,
      xavA64W6CatchFn(
        "xfn_r141c16",
        [[sym("bl"), "rt_b_car"]],
        [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 22n, 0n]]
      ),
      ("xfn_r141c16@37: " + un + "22")
    ],
    [
      "a64-neg-r141c-catch-x10-scratch",
      true,
      xavA64W6CatchFn(
        "xfn_r141c12",
        [[sym("ldr-x"), 10n, 29n, 0n], [sym("bl"), "rt_b_car"]],
        [[sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 10n, 8n]]
      ),
      ("xfn_r141c12@38: " + un + "10")
    ],
    [
      "a64-neg-r141c-catch-x11-trap",
      true,
      xavA64W6CatchFn(
        "xfn_r141c13",
        [[sym("add-i"), 11n, 29n, 0n], [sym("cbz"), 4n, "rt_prim_oob"]],
        [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 11n, 8n]]
      ),
      ("xfn_r141c13@38: " + un + "11")
    ],
    [
      "a64-neg-r141c-catch-x21-stack",
      true,
      xavA64W6CatchFn(
        "xfn_r141c14",
        [[sym("add-i"), 21n, 31n, 0n], [sym("bl"), "rt_b_car"], [sym("ldur-x"), 21n, 29n, -32n]],
        [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 21n, 0n]]
      ),
      ("xfn_r141c14@39: " + un + "21")
    ],
    [
      "a64-neg-r141c-catch-x16-label",
      true,
      xavA64W6CatchFn(
        "xfn_r141c15",
        [[sym("bl"), "rt_b_car"]],
        [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 16n, 0n]]
      ),
      "xfn_r141c15@37: forbidden store through static code/data label address x16"
    ]
  ];
}

/**
 * Build `xav-a64-w6-catch-fn` around the protected call `bl rt_b_car` with an x9 write ahead of the prologue, so a
 * handler that reads x9 does not make the function an entry reader of a closure environment.
 */
// local
/** @param {string} fname @param {readonly unknown[]} hnd @returns {readonly unknown[]} */
function xavA64R141cX9Catch(fname, hnd) {
  const is = nth(4n, head(nth(4n, xavA64W6CatchFn(fname, [[sym("bl"), "rt_b_car"]], hnd))));
  return xavA64Dump(fname, cons(head(is), cons([sym("movz"), 9n, 0n, 0n], tail(is))));
}

/**
 * Positives (R141c): non-negative constants still give exact TC and frame offsets, and a handler may use the delivered
 * x0 and rewrite x9 and the callee-saved registers while pre-throw pointers it never reads stay unused.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64R141cPosCases() {
  return [
    [
      "a64-pos-r141c-const-offsets",
      true,
      xavA64W6Framed(
        "xfn_r141cp1",
        [
          [sym("movz"), 11n, 232n, 0n],
          [sym("add-r"), 10n, 28n, 11n],
          [sym("ldr-x"), 0n, 10n, 0n],
          [sym("movz"), 11n, 16n, 0n],
          [sym("add-r"), 10n, 31n, 11n],
          [sym("str-x"), 0n, 10n, 0n],
          [sym("movz"), 11n, 8n, 0n],
          [sym("sub-r"), 10n, 29n, 11n],
          [sym("str-x"), 0n, 10n, 0n]
        ]
      )
    ],
    [
      "a64-pos-r141c-catch-handler",
      true,
      xavA64R141cX9Catch("xfn_r141cp2", [
        [sym("mov-rr"), 3n, 0n],
        [sym("movz"), 9n, 1n, 0n],
        [sym("movz"), 19n, 0n, 0n],
        [sym("orr-r"), 0n, 19n, 9n],
        [sym("str-x"), 3n, 31n, 0n]
      ])
    ],
    [
      "a64-pos-r141c-catch-unused-ptrs",
      true,
      xavA64W6CatchFn(
        "xfn_r141cp3",
        [
          [sym("ldr-x"), 1n, 29n, 0n],
          [sym("add-i"), 11n, 29n, 0n],
          [sym("mov-rr"), 12n, 28n],
          [sym("bl"), "rt_b_car"]
        ],
        [[sym("mov-rr"), 3n, 0n]]
      )
    ],
    [
      "a64-pos-r141c-catch-mv-receive",
      true,
      xavA64W6CatchFn(
        "xfn_r141cp4",
        [[sym("bl"), "rt_b_car"]],
        [
          [sym("ldp-off"), 17n, 16n, 28n, 27n],
          [sym("cmp-r"), 16n, 29n],
          [sym("movz"), 16n, 7n, 0n],
          [sym("ccmp-i"), 17n, 1n, 4n, "eq"],
          [sym("csel"), 1n, 1n, 16n, "gt"],
          [sym("ccmp-i"), 17n, 2n, 4n, "gt"],
          [sym("csel"), 2n, 2n, 16n, "gt"],
          [sym("str-x"), 31n, 28n, 224n],
          [sym("stp-off"), 1n, 2n, 0n, 0n]
        ]
      )
    ]
  ];
}

/** Run all synthetic positive AArch64 fixtures under Tier A (and Tier B where marked). */
// local
/** @param {readonly unknown[]} cases @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @param {bigint} cnt @returns {[boolean, bigint, (string | null)]} */
function xavA64RunPosLoop(cases, rtA, rtB, cnt) {
  if ((cases === null)) {
    return [true, cnt, null];
  } else {
    const c = head(cases);
    const nm = nth(0n, c);
    const alsoB = nth(1n, c);
    const dump = nth(2n, c);
    const [ok1, m1, _a1, _f1, _i1] = xavA64VerifyFormRt(dump, rtA);
    if ((ok1 === null)) {
      return [null, cnt, ("A64 positive failed (Tier A): " + nm + " -> " + m1)];
    } else if (al_truthy(alsoB)) {
      const [ok2, m2, _a2, _f2, _i2] = xavA64VerifyFormRt(dump, rtB);
      if ((ok2 === null)) {
        return [null, cnt, ("A64 positive failed (Tier B): " + nm + " -> " + m2)];
      } else {
        return xavA64RunPosLoop(tail(cases), rtA, rtB, al_wrap((cnt + 1n)));
      }
    } else {
      return xavA64RunPosLoop(tail(cases), rtA, rtB, al_wrap((cnt + 1n)));
    }
  }
}

/** Run all synthetic negative AArch64 fixtures and verify every case fails with its expected substring. */
// local
/** @param {readonly unknown[]} cases @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @param {bigint} cnt @returns {[boolean, bigint, (string | null)]} */
function xavA64RunNegLoop(cases, rtA, rtB, cnt) {
  if ((cases === null)) {
    return [true, cnt, null];
  } else {
    const c = head(cases);
    const nm = nth(0n, c);
    const strictOnly = nth(1n, c);
    const dump = nth(2n, c);
    const want = nth(3n, c);
    const tbls = (al_truthy(strictOnly) ? rtB : rtA);
    const [ok, msg, _a, _f, _i] = xavA64VerifyFormRt(dump, tbls);
    if (al_truthy(ok)) {
      return [null, cnt, ("A64 negative unexpectedly passed: " + nm)];
    } else if ((!(al_truthy(xavStrContainsP(msg, want))))) {
      return [null, cnt, ("A64 negative wrong reason: " + nm + " (want \"" + want + "\", got \"" + msg + "\")")];
    } else {
      return xavA64RunNegLoop(tail(cases), rtA, rtB, al_wrap((cnt + 1n)));
    }
  }
}

/** Extract the quoted Typed Alien-S module list from `(def xa-os-s-kernel-mod-src () '(...))` in `forms`. */
// local
function xavA64FindOsSMod(forms) {
  if ((!pairp(forms))) {
    return null;
  } else if (al_truthy((() => {
    const f = head(forms);
    return (
      pairp(f) &&
      (
        al_bool((xavListLen(f) >= 4n)) &&
        (
          al_equal(xavAirId(nth(0n, f)), "def") &&
          (
            al_equal(xavAirId(nth(1n, f)), "xa-os-s-kernel-mod-src") &&
            (pairp(nth(3n, f)) && al_equal(xavAirId(head(nth(3n, f))), "quote"))
          )
        )
      )
    );
  })())) {
    return nth(1n, nth(3n, head(forms)));
  } else {
    return xavA64FindOsSMod(tail(forms));
  }
}

/** Serialize a list of top-level forms into newline-separated S-expression source text. */
// local
/** @param {readonly unknown[]} xs @param {readonly unknown[]} acc @returns {string} */
function xavA64FormsToSrcLoop(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xavA64FormsToSrcLoop(tail(xs), cons("\n", cons(formatSexp(head(xs)), acc)));
  }
}

/**
 * Verify real compiled AArch64 MIR dumps of `examples/hello_pure.aln`, `examples/alien_os/os_kernel.aln`
 * (Tier B --strict-unpriv), and `tests/alien_s_os_selftest.aln` Layer-0 kernel module (Tier B --strict-unpriv).
 */
// local
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @caps (!fs !exec !try) @returns {[boolean, bigint, bigint, readonly unknown[], (string | null)]} */
function xavA64RunRealDumps(comp, td, rtA, rtB, verbose) {
  const osPath = "examples/alien_os/os_kernel.aln";
  const sPath = "tests/alien_s_os_selftest.aln";
  const hpPath = "examples/hello_pure.aln";
  const osBundle = xavPathJoin(td, "a64_os_kernel_bundle.aln");
  const sModFile = xavPathJoin(td, "a64_alien_s_os_mod.aln");
  if ((!(al_truthy(xavFileExistsP(hpPath)) &&
    al_truthy(xavFileExistsP(osPath)) &&
    al_truthy(xavFileExistsP(sPath)) &&
    al_truthy(xavFileExistsP("lib/json_scan.aln")) &&
    al_truthy(xavFileExistsP("lib/json.aln")) &&
    al_truthy(xavFileExistsP("lib/str.aln")) &&
    al_truthy(xavFileExistsP("lib/os_sys.aln")) &&
    al_truthy(xavFileExistsP("lib/os_vfs.aln"))))) {
    return [null, 0n, 0n, null, "missing real AArch64 self-test source file"];
  } else {
    const osSrc = bytesConcat(
      [
        readFile("lib/json_scan.aln"),
        "\n",
        readFile("lib/json.aln"),
        "\n",
        readFile("lib/str.aln"),
        "\n",
        readFile("lib/os_sys.aln"),
        "\n",
        readFile("lib/os_vfs.aln"),
        "\n",
        readFile(osPath)
      ]
    );
    const _w1 = writeFile(osBundle, osSrc);
    const sParsed = parseLisp(readFile(sPath));
    const sMod = xavA64FindOsSMod(sParsed);
    if ((!pairp(sMod))) {
      return [null, 0n, 0n, null, "could not extract xa-os-s-kernel-mod-src from tests/alien_s_os_selftest.aln"];
    } else {
      const _w2 = writeFile(sModFile, xavA64FormsToSrcLoop(sMod, null));
      const [ok1, m1, _a1, mf1, mi1] = xavA64VerifyLispRt(comp, hpPath, td, "st_a64_hp", null, rtA);
      if ((ok1 === null)) {
        return [null, 0n, 0n, null, ("A64 real dump hello_pure -O1 failed: " + m1)];
      } else {
        const [ok2, m2, _a2, mf2, mi2] = xavA64VerifyLispRt(comp, osBundle, td, "st_a64_os_o1", null, rtB);
        if ((ok2 === null)) {
          return [null, 0n, 0n, null, ("A64 real dump os_kernel -O1 (--strict-unpriv) failed: " + m2)];
        } else {
          const [ok3, m3, _a3, mf3, mi3] = xavA64VerifyLispRt(comp, osBundle, td, "st_a64_os_o2", true, rtB);
          if ((ok3 === null)) {
            return [null, 0n, 0n, null, ("A64 real dump os_kernel -O2 (--strict-unpriv) failed: " + m3)];
          } else {
            const [ok4, m4, _a4, mf4, mi4] = xavA64VerifySLispRt(comp, sModFile, td, "st_a64_s_os", rtB);
            if ((ok4 === null)) {
              return [null, 0n, 0n, null, ("A64 real dump alien_s_os_selftest (--strict-unpriv) failed: " + m4)];
            } else {
              const totF = al_wrap((mf1 + al_wrap((mf2 + al_wrap((mf3 + mf4))))));
              const totI = al_wrap((mi1 + al_wrap((mi2 + al_wrap((mi3 + mi4))))));
              const logs = (
                al_truthy(verbose)
                  ? [
                    ("  [OK] A64 hello_pure -O1: fns=" + al_str(mf1) + " insts=" + al_str(mi1)),
                    ("  [OK] A64 os_kernel -O1 (--strict-unpriv): fns=" + al_str(mf2) + " insts=" + al_str(mi2)),
                    ("  [OK] A64 os_kernel -O2 (--strict-unpriv): fns=" + al_str(mf3) + " insts=" + al_str(mi3)),
                    ("  [OK] A64 alien_s_os_selftest (--strict-unpriv): fns=" + al_str(mf4) + " insts=" + al_str(mi4))
                  ]
                  : null
              );
              return [true, totF, totI, logs, null];
            }
          }
        }
      }
    }
  }
}

/** AArch64 negative cases refusing the x86-64-only raw-pointer vector scratch helpers (direct `bl` and `adr-lbl`). */
// local
/** @returns {readonly unknown[]} */
function xavA64NegVscrCases() {
  return [
    [
      "a64-neg-vscr-fma-v2f64",
      true,
      xavA64W6Framed(
        "xfn_a64vscr1",
        [[sym("add-i"), 0n, 29n, 0n], [sym("bl"), "rt_fma_soft_v2f64"], [sym("movz"), 0n, 7n, 0n]]
      ),
      "x86-64-only scratch helper on AArch64: rt_fma_soft_v2f64"
    ],
    [
      "a64-neg-vscr-fma-v4f32",
      true,
      xavA64W6Framed(
        "xfn_a64vscr2",
        [[sym("add-i"), 0n, 29n, 0n], [sym("bl"), "rt_fma_soft_v4f32"], [sym("movz"), 0n, 7n, 0n]]
      ),
      "x86-64-only scratch helper on AArch64: rt_fma_soft_v4f32"
    ],
    [
      "a64-neg-vscr-f16-narrow",
      true,
      xavA64W6Framed(
        "xfn_a64vscr3",
        [[sym("mov-rr"), 0n, 28n], [sym("bl"), "rt_f16_narrow_v"], [sym("movz"), 0n, 7n, 0n]]
      ),
      "x86-64-only scratch helper on AArch64: rt_f16_narrow_v"
    ],
    [
      "a64-neg-vscr-f16-widen",
      true,
      xavA64W6Framed(
        "xfn_a64vscr4",
        [
          [sym("add-i"), 0n, 29n, 0n],
          [sym("movz"), 1n, 999n, 0n],
          [sym("bl"), "rt_f16_widen_v"],
          [sym("movz"), 0n, 7n, 0n]
        ]
      ),
      "x86-64-only scratch helper on AArch64: rt_f16_widen_v"
    ],
    [
      "a64-neg-vscr-adr-lbl",
      true,
      xavA64W6Framed(
        "xfn_a64vscr5",
        [[sym("adr-lbl"), 10n, "rt_fma_soft_v2f64"], [sym("movz"), 0n, 7n, 0n]]
      ),
      "forbidden adr-lbl of runtime data or internal label: rt_fma_soft_v2f64"
    ],
    [
      "a64-neg-x64-wr-slow",
      true,
      xavA64W6Framed("xfn_a64wrs1", [[sym("bl"), "rt_x64_wr_slow"], [sym("movz"), 0n, 7n, 0n]]),
      "x86-64-only helper on AArch64: rt_x64_wr_slow"
    ],
    [
      "a64-neg-x64-wr-slow-adr-lbl",
      true,
      xavA64W6Framed("xfn_a64wrs2", [[sym("adr-lbl"), 10n, "rt_x64_wr_slow"], [sym("movz"), 0n, 7n, 0n]]),
      "forbidden adr-lbl of runtime data or internal label: rt_x64_wr_slow"
    ]
  ];
}

/**
 * Synthetic AArch64 CT-verifier SIMD taint cases: secret in vn (pos 3) or vm (pos 4) must taint public vd (pos 2)
 * through v-smin/v-smax/v-sub/v-and and trip the cbz sink, and v-fsub must reject a secret operand as an FP sink.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64CtSimdCases() {
  return [
    [
      "a64-ct-v-smin-vn",
      "xfn_ct_smin1",
      "secret",
      [
        [sym("lbl"), "xfn_ct_smin1"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-smin"), sym("s4"), 3n, 1n, 2n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-smin-vm",
      "xfn_ct_smin2",
      "secret",
      [
        [sym("lbl"), "xfn_ct_smin2"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-smin"), sym("s4"), 3n, 2n, 1n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-smax-vn",
      "xfn_ct_smax1",
      "secret",
      [
        [sym("lbl"), "xfn_ct_smax1"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-smax"), sym("s4"), 3n, 1n, 2n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-smax-vm",
      "xfn_ct_smax2",
      "secret",
      [
        [sym("lbl"), "xfn_ct_smax2"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-smax"), sym("s4"), 3n, 2n, 1n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-sub-vn",
      "xfn_ct_sub1",
      "secret",
      [
        [sym("lbl"), "xfn_ct_sub1"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-sub"), sym("s4"), 3n, 1n, 2n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-sub-vm",
      "xfn_ct_sub2",
      "secret",
      [
        [sym("lbl"), "xfn_ct_sub2"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-sub"), sym("s4"), 3n, 2n, 1n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-and-vn",
      "xfn_ct_and1",
      "secret",
      [
        [sym("lbl"), "xfn_ct_and1"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-and"), sym("b16"), 3n, 1n, 2n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-and-vm",
      "xfn_ct_and2",
      "secret",
      [
        [sym("lbl"), "xfn_ct_and2"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-and"), sym("b16"), 3n, 2n, 1n],
        [sym("fmov-xd"), 2n, 3n],
        [sym("cbz"), 2n, ".L1"],
        [sym("lbl"), ".L1"],
        [sym("ret")]
      ]
    ],
    [
      "a64-ct-v-fsub-fp-sink",
      "xfn_ct_fsub1",
      "floating-point MIR opcode v-fsub",
      [
        [sym("lbl"), "xfn_ct_fsub1"],
        [sym("fmov-dx"), 1n, 0n],
        [sym("v-movi0"), 2n],
        [sym("v-movi0"), 3n],
        [sym("v-fsub"), sym("s4"), 3n, 1n, 2n],
        [sym("ret")]
      ]
    ]
  ];
}

/** Run every AArch64 CT SIMD taint case via `xcb-check-mir`, asserting each rejects with its expected violation substring. */
// local
/** @param {readonly unknown[]} cases @param {readonly unknown[]} rtA @param {bigint} cnt @returns {[boolean, bigint, (string | null)]} */
function xavA64RunCtSimdLoop(cases, rtA, cnt) {
  if ((cases === null)) {
    return [true, cnt, null];
  } else {
    const c = head(cases);
    const nm = nth(0n, c);
    const lbl = nth(1n, c);
    const want = nth(2n, c);
    const insts = nth(3n, c);
    const mir = [[lbl, 0n, 0n, true, insts]];
    const [ok, msg, viols] = xcbCheckMir(null, mir, lbl, [0n], new Map(), null, rtA, "a64");
    const joined = bytesConcat(
      xavListFold(
        ((acc, v) => {
          return cons(al_str(v), cons(" ", acc));
        }),
        null,
        viols
      )
    );
    if (al_truthy(ok)) {
      return [null, cnt, ("A64 CT SIMD negative unexpectedly passed: " + nm)];
    } else if ((!(al_truthy(xavStrContainsP(joined, want))))) {
      return [null, cnt, ("A64 CT SIMD wrong reason: " + nm + " (want \"" + want + "\", got \"" + joined + "\" / " + msg + ")")];
    } else {
      return xavA64RunCtSimdLoop(tail(cases), rtA, al_wrap((cnt + 1n)));
    }
  }
}

/** Positive A64-W2 D4a fixtures: fixed-op TTBR0_EL1, TLBI ASIDE1IS/VAE1IS, DAIFSet/Clr #2, SGI, CNTVCT in non-strict mode. */
// local
/** @returns {readonly unknown[]} */
function xavA64W2D4aPosCases() {
  return [
    [
      "a64-pos-d4a-ttbr0",
      null,
      xavA64Dump(
        "xfn_a64w2p1",
        [
          [sym("lbl"), "xfn_a64w2p1"],
          [sym("mrs-sysreg"), 1n, 16640n],
          [sym("msr-sysreg"), 0n, 16640n],
          [sym("isb")],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-d4a-tlbi-asid",
      null,
      xavA64Dump(
        "xfn_a64w2p2",
        [
          [sym("lbl"), "xfn_a64w2p2"],
          [sym("dsb-ishst")],
          [sym("tlbi-aside1is"), 0n],
          [sym("dsb-ish")],
          [sym("isb")],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-d4a-tlbi-va",
      null,
      xavA64Dump(
        "xfn_a64w2p3",
        [
          [sym("lbl"), "xfn_a64w2p3"],
          [sym("dsb-ishst")],
          [sym("tlbi-vae1is"), 0n],
          [sym("dsb-ish")],
          [sym("isb")],
          [sym("ret")]
        ]
      )
    ],
    [
      "a64-pos-d4a-daif-irq",
      null,
      xavA64Dump(
        "xfn_a64w2p4",
        [[sym("lbl"), "xfn_a64w2p4"], [sym("msr-daifset"), 2n], [sym("msr-daifclr"), 2n], [sym("ret")]]
      )
    ],
    [
      "a64-pos-d4a-sgi-cntvct",
      null,
      xavA64Dump(
        "xfn_a64w2p5",
        [
          [sym("lbl"), "xfn_a64w2p5"],
          [sym("mrs-sysreg"), 0n, 24322n],
          [sym("dsb-ishst")],
          [sym("msr-sysreg"), 1n, 18013n],
          [sym("isb")],
          [sym("ret")]
        ]
      )
    ]
  ];
}

/** Negative A64-W2 D4a fixtures: operand/allowlist checks in non-strict mode and strict rejection (reachable + dead). */
// local
/** @returns {readonly unknown[]} */
function xavA64W2D4aNegCases() {
  const sp = "forbidden privileged/system instruction under --strict-unpriv: ";
  return [
    [
      "a64-neg-d4a-strict-tlbi-asid",
      true,
      xavA64Dump("xfn_a64w2n1", [[sym("lbl"), "xfn_a64w2n1"], [sym("tlbi-aside1is"), 0n], [sym("ret")]]),
      ("xfn_a64w2n1@1: " + sp + "tlbi-aside1is")
    ],
    [
      "a64-neg-d4a-strict-tlbi-va",
      true,
      xavA64Dump("xfn_a64w2n2", [[sym("lbl"), "xfn_a64w2n2"], [sym("tlbi-vae1is"), 0n], [sym("ret")]]),
      ("xfn_a64w2n2@1: " + sp + "tlbi-vae1is")
    ],
    [
      "a64-neg-d4a-strict-daifset",
      true,
      xavA64Dump("xfn_a64w2n3", [[sym("lbl"), "xfn_a64w2n3"], [sym("msr-daifset"), 2n], [sym("ret")]]),
      ("xfn_a64w2n3@1: " + sp + "msr-daifset")
    ],
    [
      "a64-neg-d4a-strict-daifclr",
      true,
      xavA64Dump("xfn_a64w2n4", [[sym("lbl"), "xfn_a64w2n4"], [sym("msr-daifclr"), 2n], [sym("ret")]]),
      ("xfn_a64w2n4@1: " + sp + "msr-daifclr")
    ],
    [
      "a64-neg-d4a-strict-dead-tlbi",
      true,
      xavA64Dump(
        "xfn_a64w2n5",
        [[sym("lbl"), "xfn_a64w2n5"], [sym("movz"), 0n, 1n, 0n], [sym("ret")], [sym("tlbi-aside1is"), 0n]]
      ),
      ("xfn_a64w2n5@3: " + sp + "tlbi-aside1is")
    ],
    [
      "a64-neg-d4a-strict-dead-daif",
      true,
      xavA64Dump(
        "xfn_a64w2n6",
        [[sym("lbl"), "xfn_a64w2n6"], [sym("movz"), 0n, 1n, 0n], [sym("ret")], [sym("msr-daifclr"), 2n]]
      ),
      ("xfn_a64w2n6@3: " + sp + "msr-daifclr")
    ],
    [
      "a64-neg-d4a-strict-ttbr0",
      true,
      xavA64Dump(
        "xfn_a64w2n7",
        [[sym("lbl"), "xfn_a64w2n7"], [sym("msr-sysreg"), 0n, 16640n], [sym("ret")]]
      ),
      ("xfn_a64w2n7@1: " + sp + "msr-sysreg")
    ],
    [
      "a64-neg-d4a-tlbi-asid-x28",
      null,
      xavA64Dump("xfn_a64w2n8", [[sym("lbl"), "xfn_a64w2n8"], [sym("tlbi-aside1is"), 28n], [sym("ret")]]),
      "forbidden tlbi-aside1is from x28"
    ],
    [
      "a64-neg-d4a-tlbi-asid-badreg",
      null,
      xavA64Dump("xfn_a64w2n9", [[sym("lbl"), "xfn_a64w2n9"], [sym("tlbi-aside1is"), 31n], [sym("ret")]]),
      "invalid tlbi-aside1is register operand"
    ],
    [
      "a64-neg-d4a-tlbi-va-x28",
      null,
      xavA64Dump("xfn_a64w2n10", [[sym("lbl"), "xfn_a64w2n10"], [sym("tlbi-vae1is"), 28n], [sym("ret")]]),
      "forbidden tlbi-vae1is from x28"
    ],
    [
      "a64-neg-d4a-daifset-imm15",
      null,
      xavA64Dump("xfn_a64w2n11", [[sym("lbl"), "xfn_a64w2n11"], [sym("msr-daifset"), 15n], [sym("ret")]]),
      "disallowed msr-daifset immediate (only #2 IRQ mask allowed): 15"
    ],
    [
      "a64-neg-d4a-daifclr-imm0",
      null,
      xavA64Dump("xfn_a64w2n12", [[sym("lbl"), "xfn_a64w2n12"], [sym("msr-daifclr"), 0n], [sym("ret")]]),
      "disallowed msr-daifclr immediate (only #2 IRQ mask allowed): 0"
    ],
    [
      "a64-neg-d4a-daifset-oob",
      null,
      xavA64Dump("xfn_a64w2n13", [[sym("lbl"), "xfn_a64w2n13"], [sym("msr-daifset"), 16n], [sym("ret")]]),
      "invalid msr-daifset immediate"
    ],
    [
      "a64-neg-d4a-ttbr0-x28",
      null,
      xavA64Dump(
        "xfn_a64w2n14",
        [[sym("lbl"), "xfn_a64w2n14"], [sym("msr-sysreg"), 28n, 16640n], [sym("ret")]]
      ),
      "forbidden msr-sysreg from x28"
    ],
    [
      "a64-neg-d4a-tlbi-asid-tc-derived",
      null,
      xavA64Dump(
        "xfn_a64w2n15",
        [[sym("lbl"), "xfn_a64w2n15"], [sym("mov-rr"), 0n, 28n], [sym("tlbi-aside1is"), 0n], [sym("ret")]]
      ),
      "forbidden tlbi-aside1is from TC/unknown pointer x0"
    ],
    [
      "a64-neg-d4a-tlbi-va-tc-derived",
      null,
      xavA64Dump(
        "xfn_a64w2n16",
        [[sym("lbl"), "xfn_a64w2n16"], [sym("add-i"), 0n, 28n, 16n], [sym("tlbi-vae1is"), 0n], [sym("ret")]]
      ),
      "forbidden tlbi-vae1is from TC/unknown pointer x0"
    ],
    [
      "a64-neg-d4a-ttbr0-tc-derived",
      null,
      xavA64Dump(
        "xfn_a64w2n17",
        [
          [sym("lbl"), "xfn_a64w2n17"],
          [sym("mov-rr"), 0n, 28n],
          [sym("msr-sysreg"), 0n, 16640n],
          [sym("ret")]
        ]
      ),
      "forbidden msr-sysreg from TC/unknown pointer x0"
    ],
    [
      "a64-neg-d4a-ttbr0-unk-derived",
      null,
      xavA64Dump(
        "xfn_a64w2n18",
        [
          [sym("lbl"), "xfn_a64w2n18"],
          [sym("add-r"), 0n, 28n, 1n],
          [sym("msr-sysreg"), 0n, 16640n],
          [sym("ret")]
        ]
      ),
      "forbidden msr-sysreg from TC/unknown pointer x0"
    ]
  ];
}

/** Positive R181b fixtures: valid 32-bit unsigned division `udiv32` accepted under both Tier A and `--strict-unpriv`. */
// local
/** @returns {readonly unknown[]} */
function xavA64R181bPosCases() {
  return [
    [
      "a64-pos-r181b-udiv32",
      true,
      xavA64Dump(
        "xfn_r181bp1",
        [[sym("lbl"), "xfn_r181bp1"], [sym("movz"), 1n, 7n, 0n], [sym("udiv32"), 0n, 0n, 1n], [sym("ret")]]
      )
    ]
  ];
}

/**
 * Negative R181b fixtures: unreachable dead-block D4a privileged ops rejected under `--strict-unpriv` (single and
 * multi-function dumps) and `udiv32` operand, reserved-reg, pointer-taint, static-label-taint, and closure-eligibility checks.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegR181bCases() {
  const sp = "forbidden privileged/system instruction under --strict-unpriv: ";
  return [
    [
      "a64-neg-r181b-dead-hvc",
      true,
      xavA64Dump(
        "xfn_r181b01",
        [[sym("lbl"), "xfn_r181b01"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("hvc"), 0n]]
      ),
      ("xfn_r181b01@3: " + sp + "hvc")
    ],
    [
      "a64-neg-r181b-dead-smc",
      true,
      xavA64Dump(
        "xfn_r181b02",
        [[sym("lbl"), "xfn_r181b02"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("smc"), 0n]]
      ),
      ("xfn_r181b02@3: " + sp + "smc")
    ],
    [
      "a64-neg-r181b-dead-wfi",
      true,
      xavA64Dump(
        "xfn_r181b03",
        [[sym("lbl"), "xfn_r181b03"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("wfi")]]
      ),
      ("xfn_r181b03@3: " + sp + "wfi")
    ],
    [
      "a64-neg-r181b-dead-mrs",
      true,
      xavA64Dump(
        "xfn_r181b04",
        [
          [sym("lbl"), "xfn_r181b04"],
          [sym("movz"), 0n, 7n, 0n],
          [sym("ret")],
          [sym("mrs-sysreg"), 0n, 24322n]
        ]
      ),
      ("xfn_r181b04@3: " + sp + "mrs-sysreg")
    ],
    [
      "a64-neg-r181b-dead-msr",
      true,
      xavA64Dump(
        "xfn_r181b05",
        [
          [sym("lbl"), "xfn_r181b05"],
          [sym("movz"), 0n, 7n, 0n],
          [sym("ret")],
          [sym("msr-sysreg"), 0n, 24345n]
        ]
      ),
      ("xfn_r181b05@3: " + sp + "msr-sysreg")
    ],
    [
      "a64-neg-r181b-dead-dc-cvac",
      true,
      xavA64Dump(
        "xfn_r181b06",
        [[sym("lbl"), "xfn_r181b06"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("dc-cvac"), 0n]]
      ),
      ("xfn_r181b06@3: " + sp + "dc-cvac")
    ],
    [
      "a64-neg-r181b-dead-dc-civac",
      true,
      xavA64Dump(
        "xfn_r181b07",
        [[sym("lbl"), "xfn_r181b07"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("dc-civac"), 0n]]
      ),
      ("xfn_r181b07@3: " + sp + "dc-civac")
    ],
    [
      "a64-neg-r181b-dead-dc-ivac",
      true,
      xavA64Dump(
        "xfn_r181b08",
        [[sym("lbl"), "xfn_r181b08"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("dc-ivac"), 0n]]
      ),
      ("xfn_r181b08@3: " + sp + "dc-ivac")
    ],
    [
      "a64-neg-r181b-dead-ic-ivau",
      true,
      xavA64Dump(
        "xfn_r181b09",
        [[sym("lbl"), "xfn_r181b09"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("ic-ivau"), 0n]]
      ),
      ("xfn_r181b09@3: " + sp + "ic-ivau")
    ],
    [
      "a64-neg-r181b-dead-multifn-hvc",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_r181b10a",
            0n,
            32n,
            true,
            [[sym("lbl"), "xfn_r181b10a"], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]
          ],
          [
            "xfn_r181b10b",
            0n,
            32n,
            true,
            [
              [sym("lbl"), "xfn_r181b10b"],
              [sym("movz"), 0n, 7n, 0n],
              [sym("ret")],
              [sym("hvc"), 0n],
              [sym("smc"), 0n],
              [sym("wfi")]
            ]
          ]
        ]
      ],
      ("xfn_r181b10b@3: " + sp + "hvc")
    ],
    [
      "a64-neg-r181b-udiv32-ptr-taint",
      true,
      xavA64Dump(
        "xfn_r181b11",
        [[sym("lbl"), "xfn_r181b11"], [sym("movz"), 1n, 2n, 0n], [sym("udiv32"), 0n, 28n, 1n], [sym("ret")]]
      ),
      "xfn_r181b11@3: ret returns a frame/stack/TC pointer in x0"
    ],
    [
      "a64-neg-r181b-udiv32-rm-ptr-taint",
      true,
      xavA64Dump(
        "xfn_r181b16",
        [[sym("lbl"), "xfn_r181b16"], [sym("movz"), 1n, 2n, 0n], [sym("udiv32"), 0n, 1n, 28n], [sym("ret")]]
      ),
      "xfn_r181b16@3: ret returns a frame/stack/TC pointer in x0"
    ],
    [
      "a64-neg-r181b-udiv32-sa-taint",
      true,
      xavA64Dump(
        "xfn_r181b12",
        [
          [sym("lbl"), "xfn_r181b12"],
          [sym("adr-lbl"), 2n, "xglb_u32"],
          [sym("movz"), 1n, 2n, 0n],
          [sym("udiv32"), 2n, 2n, 1n],
          [sym("str-x"), 0n, 2n, 0n],
          [sym("ret")]
        ]
      ),
      "xfn_r181b12@4: forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-r181b-udiv32-forged-clo",
      true,
      xavA64W6CloCall("xfn_r181b13", [[sym("movz"), 1n, 2n, 0n], [sym("udiv32"), 0n, 0n, 1n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-r181b-udiv32-bad-reg",
      true,
      xavA64Dump("xfn_r181b14", [[sym("lbl"), "xfn_r181b14"], [sym("udiv32"), 0n, 32n, 1n], [sym("ret")]]),
      "xfn_r181b14@1: invalid 3-reg operand"
    ],
    [
      "a64-neg-r181b-udiv32-x18",
      true,
      xavA64Dump("xfn_r181b15", [[sym("lbl"), "xfn_r181b15"], [sym("udiv32"), 18n, 0n, 1n], [sym("ret")]]),
      "xfn_r181b15@1: forbidden write to platform register x18"
    ]
  ];
}

/**
 * Negative AArch64 fixtures: inter-procedural live-in argument-mask leaks across `bl` and tail `b`,
 * call-clobbered dead argument leaks into user callees, and `raw-mv` `ret` returning a call-clobbered dead `x1`.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegM8InterprocCases() {
  const calleeX1 = ["xfn_m8_c1", 0n, 0n, null, [[sym("lbl"), "xfn_m8_c1"], [sym("mov-rr"), 0n, 1n], [sym("ret")]]];
  const calleeX2 = ["xfn_m8_c2", 0n, 0n, null, [[sym("lbl"), "xfn_m8_c2"], [sym("mov-rr"), 0n, 2n], [sym("ret")]]];
  const clob = ["xfn_m8_w", 0n, 0n, null, [[sym("lbl"), "xfn_m8_w"], [sym("movz"), 0n, 8n, 0n], [sym("ret")]]];
  return [
    [
      "a64-neg-m8-interproc-bl-ptr",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_m8_01",
            0n,
            16n,
            null,
            [
              [sym("lbl"), "xfn_m8_01"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 0n, 8n, 0n],
              [sym("mov-rr"), 1n, 29n],
              [sym("bl"), "xfn_m8_c1"],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          calleeX1
        ]
      ],
      "frame/stack/TC pointer passed in x1 to xfn_m8_c1"
    ],
    [
      "a64-neg-m8-interproc-tail-b-ptr",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_m8_02",
            0n,
            0n,
            null,
            [
              [sym("lbl"), "xfn_m8_02"],
              [sym("movz"), 0n, 8n, 0n],
              [sym("mov-rr"), 2n, 28n],
              [sym("b"), "xfn_m8_c2"]
            ]
          ],
          calleeX2
        ]
      ],
      "frame/stack/TC pointer passed in x2 to xfn_m8_c2"
    ],
    [
      "a64-neg-m8-interproc-bl-cd",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        null,
        null,
        [
          [
            "xfn_m8_03",
            0n,
            16n,
            null,
            [
              [sym("lbl"), "xfn_m8_03"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("movz"), 0n, 8n, 0n],
              [sym("bl"), "xfn_m8_w"],
              [sym("mov-rr"), 1n, 3n],
              [sym("bl"), "xfn_m8_c1"],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ]
          ],
          clob,
          calleeX1
        ]
      ],
      "call-clobbered dead register passed in x1 to xfn_m8_c1"
    ],
    [
      "a64-neg-m8-raw-mv-ret-cd",
      true,
      [
        sym("xa-air-a64-mir-dump"),
        "a64-o2",
        null,
        [
          sym("air-module"),
          sym("module"),
          [sym("attrs"), sym("target-independent")],
          [
            sym("func"),
            sym("rmv_leak"),
            null,
            sym("->"),
            [sym("val"), sym("val")],
            [sym("attrs"), sym("raw-mv"), sym("closed-world")],
            [
              sym("block"),
              sym("entry"),
              null,
              [sym("="), [sym("v0"), sym("val")], [sym("h.const"), [sym("i"), 1n]]],
              [sym("="), [sym("v1"), sym("val")], [sym("h.const"), [sym("i"), 2n]]],
              [sym("ret"), sym("v0"), sym("v1")]
            ]
          ],
          [
            sym("func"),
            sym("helper"),
            null,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("loop-opt")],
            [
              sym("block"),
              sym("entry"),
              null,
              [sym("="), [sym("v0"), sym("val")], [sym("h.const"), [sym("i"), 1n]]],
              [sym("ret"), sym("v0")]
            ]
          ]
        ],
        [
          [
            "xfn_m8_04",
            0n,
            16n,
            null,
            [
              [sym("lbl"), "xfn_m8_04"],
              [sym("stp-pre"), 29n, 30n, 31n, -2n],
              [sym("mov-rr"), 29n, 31n],
              [sym("bl"), "xfn_m8_w"],
              [sym("movz"), 0n, 8n, 0n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")]
            ],
            null,
            [
              sym("ev"),
              1n,
              [sym("air-fn"), "rmv_leak"],
              [
                sym("tier2-v1"),
                [sym("sig"), [sym("params")], [sym("rets"), sym("val"), sym("val")], [sym("raw-mv")]],
                [sym("layout")],
                0n,
                0n,
                [sym("entry-copy"), 0n, 0n],
                [sym("calls")]
              ]
            ]
          ],
          clob
        ]
      ],
      "ret returns a call-clobbered dead register in x1"
    ],
    [
      "a64-neg-rt-clo-name-adr",
      true,
      xavA64Dump(
        "xfn_a64_rtclonm1",
        [
          [sym("lbl"), "xfn_a64_rtclonm1"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("adr-lbl-add"), 0n, "rt_clo_name", 4n],
          [sym("movz"), 1n, 0n, 0n],
          [sym("bl"), "rt_call_clo"],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "forbidden adr-lbl of runtime data or internal label: rt_clo_name"
    ],
    [
      "a64-neg-rt-clo-name-table-blr",
      true,
      xavA64Dump(
        "xfn_a64_rtclonm2",
        [
          [sym("lbl"), "xfn_a64_rtclonm2"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("adr-lbl-add"), 0n, "rt_clo_name_in_table", 4n],
          [sym("and-bm"), 17n, 0n, 0n, 2n],
          [sym("cmp-i"), 17n, 4n],
          [sym("bcond"), "ne", ".Lerr"],
          [sym("mov-rr"), 9n, 0n],
          [sym("ldur-x"), 16n, 0n, 4n],
          [sym("blr"), 16n],
          [sym("lbl"), ".Lerr"],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]
      ),
      "forbidden adr-lbl of runtime data or internal label: rt_clo_name_in_table"
    ]
  ];
}

/** Build a minimal x86-64 MIR dump wrapping `insts` under `xfn_fsp`. */
// local
/** @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavFsX64Dump(insts) {
  return [
    sym("xa-air-mir-dump"),
    "fs-x64",
    null,
    null,
    [["xfn_fsp", 0n, 0n, true, cons([0n, "xfn_fsp"], insts)]]
  ];
}

/** Build a minimal versioned AArch64 `-v2` MIR dump wrapping `insts` under `leaf_fsa`. */
// local
/** @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavFsA64V2Dump(insts) {
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-alien-s",
    null,
    null,
    [
      [
        "leaf_fsa",
        0n,
        32n,
        true,
        cons([sym("lbl"), "leaf_fsa"], insts),
        null,
        [sym("ev"), 1n, [sym("csp-v1"), 0n, -1n, [sym("imap")], [sym("def")], [sym("use")], [sym("calls")]]]
      ]
    ]
  ];
}

/** Verify every `(label dump want-ok substr)` row in `rows` using `xav-verify-dump-form-bound-rt` with `rt-tbls`, `req-arch`, and `fs-p`. */
// local
/** @param {readonly unknown[]} rows @param {readonly unknown[]} rtTbls @param {boolean} fsP @returns {(string | null)} */
function xavFsRunRows(rows, rtTbls, reqArch, fsP) {
  if ((rows === null)) {
    return null;
  } else {
    const r = head(rows);
    const lbl = nth(0n, r);
    const dump = nth(1n, r);
    const wantOk = nth(2n, r);
    const subS = nth(3n, r);
    const [ok, msg, _af, _mf, _mi] = xavVerifyDumpFormBoundRt(dump, rtTbls, reqArch, fsP);
    if ((al_truthy(wantOk) && (!al_truthy(ok)))) {
      return ("fs-irv positive failed [" + lbl + "]: " + msg);
    } else if (((!al_truthy(wantOk)) && al_truthy(ok))) {
      return ("fs-irv negative unexpectedly passed [" + lbl + "]");
    } else if (((!al_truthy(wantOk)) && stringp(subS) && (!(al_truthy(xavStrContainsP(msg, subS)))))) {
      return ("fs-irv negative wrong msg [" + lbl + "]: got '" + msg + "' expected '" + subS + "'");
    } else {
      return xavFsRunRows(tail(rows), rtTbls, reqArch, fsP);
    }
  }
}

/** Check every x86-64 0-arg privileged opcode in `ops` fails under `rt-b` and passes under `rt-bp`. */
// local
/** @param {readonly unknown[]} ops @param {readonly unknown[]} rtB @param {readonly unknown[]} rtBp @returns {(string | null)} */
function xavFsCheckX64Ops(ops, rtB, rtBp) {
  if ((ops === null)) {
    return null;
  } else {
    const op = head(ops);
    const d = xavFsX64Dump([[op], [4n, 0n, 7n], [21n]]);
    const [ok1, _m1, _a1, _f1, _i1] = xavVerifyAirFormRt(d, rtB);
    const [ok2, m2, _a2, _f2, _i2] = xavVerifyAirFormRt(d, rtBp);
    if (al_truthy(ok1)) {
      return ("fs-irv x64 op " + al_str(op) + " unexpectedly passed --strict-unpriv");
    } else if ((!al_truthy(ok2))) {
      return ("fs-irv x64 op " + al_str(op) + " failed --strict-unpriv --allow-priv-isa: " + m2);
    } else {
      return xavFsCheckX64Ops(tail(ops), rtB, rtBp);
    }
  }
}

/** Test x86-64 `--strict-unpriv` vs `--strict-unpriv --allow-priv-isa` allowlist and negative security boundaries. */
// local
/** @param {readonly unknown[]} rtB @param {readonly unknown[]} rtBp @returns {(string | null)} */
function xavFsTestX64PrivIsa(rtB, rtBp) {
  const e0 = xavFsCheckX64Ops([227n, 228n, 229n, 230n, 231n, 232n, 233n, 234n, 237n], rtB, rtBp);
  if ((!(e0 === null))) {
    return e0;
  } else {
    return xavFsRunRows([
      ["x64-pos-rdtsc", xavFsX64Dump([[68n], [4n, 0n, 7n], [21n]]), true, null],
      [
        "x64-pos-cpuid",
        xavFsX64Dump([[18n, 3n], [4n, 0n, 0n], [4n, 1n, 0n], [103n], [19n, 3n], [4n, 0n, 7n], [21n]]),
        true,
        null
      ],
      [
        "x64-pos-cpuid-slot-reuse",
        xavFsX64Dump([
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 48n],
          [3n, 5n, -32n, 3n],
          [4n, 0n, 0n],
          [4n, 1n, 0n],
          [103n],
          [2n, 3n, 5n, -32n],
          [3n, 5n, -32n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]),
        true,
        null
      ],
      [
        "x64-neg-cpuid-clobber-after-restore",
        xavFsX64Dump([
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 48n],
          [3n, 5n, -32n, 3n],
          [4n, 0n, 0n],
          [4n, 1n, 0n],
          [103n],
          [2n, 3n, 5n, -32n],
          [4n, 3n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]),
        null,
        "unsaved callee-saved reg rbx"
      ],
      ["x64-pos-rdrand", xavFsX64Dump([[235n, 0n], [4n, 0n, 7n], [21n]]), true, null],
      ["x64-pos-rdseed", xavFsX64Dump([[236n, 0n], [4n, 0n, 7n], [21n]]), true, null],
      ["x64-neg-syscall", xavFsX64Dump([[53n], [4n, 0n, 7n], [21n]]), null, "forbidden raw syscall"],
      ["x64-neg-rdgsbase", xavFsX64Dump([[177n, 0n], [4n, 0n, 7n], [21n]]), null, "forbidden rdgsbase"],
      ["x64-neg-wrgsbase", xavFsX64Dump([[178n, 0n], [4n, 0n, 7n], [21n]]), null, "forbidden wrgsbase"],
      [
        "x64-neg-ind-call",
        xavFsX64Dump([[18n, 5n], [1n, 5n, 4n], [20n, 0n], [59n, 0n], [1n, 4n, 5n], [19n, 5n], [21n]]),
        null,
        "call"
      ],
      ["x64-neg-ind-jmp", xavFsX64Dump([[60n, 0n]]), null, "jmp"],
      ["x64-neg-gs-write", xavFsX64Dump([[71n, 0n, 0n], [4n, 0n, 7n], [21n]]), null, "gs:"],
      [
        "x64-neg-rt-ffi",
        xavFsX64Dump([
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 8n],
          [9n, "rt_b_ffi_call"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]),
        null,
        "rt_b_ffi_call"
      ],
      [
        "x64-neg-rt-io",
        xavFsX64Dump([
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 8n],
          [9n, "rt_b_read_file"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]),
        null,
        "rt_b_read_file"
      ],
      [
        "x64-neg-rt-fd-open",
        xavFsX64Dump([
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 8n],
          [9n, "rt_b_fd_open"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]),
        null,
        "rt_b_fd_open"
      ],
      [
        "x64-neg-cross-unit",
        xavFsX64Dump([
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 8n],
          [9n, "xfn_ext_other"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]),
        null,
        "cross-unit"
      ],
      ["x64-neg-cpuid-rbx", xavFsX64Dump([[4n, 0n, 0n], [103n], [4n, 0n, 7n], [21n]]), null, "rbx"]
    ], rtBp, "x86-64", true);
  }
}

/** Check every sysreg encoding in `encs` with `op` (`mrs-sysreg` or `msr-sysreg`) fails under `rt-b` and passes under `rt-bp`. */
// local
/** @param {readonly unknown[]} encs @param {readonly unknown[]} rtB @param {readonly unknown[]} rtBp @returns {(string | null)} */
function xavFsCheckA64Sysregs(op, encs, rtB, rtBp) {
  if ((encs === null)) {
    return null;
  } else {
    const enc = head(encs);
    const d = xavFsA64V2Dump([[op, 0n, enc], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]);
    const [ok1, _m1, _a1, _f1, _i1] = xavA64VerifyFormRt(d, rtB);
    const [ok2, m2, _a2, _f2, _i2] = xavA64VerifyFormRt(d, rtBp);
    if (al_truthy(ok1)) {
      return ("fs-irv a64 " + al_str(op) + " " + al_str(enc) + " unexpectedly passed --strict-unpriv");
    } else if ((!al_truthy(ok2))) {
      return ("fs-irv a64 " + al_str(op) + " " + al_str(enc) + " failed --strict-unpriv --allow-priv-isa: " + m2);
    } else {
      return xavFsCheckA64Sysregs(op, tail(encs), rtB, rtBp);
    }
  }
}

/** Check every AArch64 instruction in `ins-list` fails under plain `--strict-unpriv` (`rt-b`) and passes under `rt-bp`. */
// local
/** @param {readonly unknown[]} insList @param {readonly unknown[]} rtB @param {readonly unknown[]} rtBp @returns {(string | null)} */
function xavFsCheckA64PrivOps(insList, rtB, rtBp) {
  if ((insList === null)) {
    return null;
  } else {
    const ins = head(insList);
    const d = xavFsA64V2Dump([ins, [sym("movz"), 0n, 7n, 0n], [sym("ret")]]);
    const [ok1, _m1, _a1, _f1, _i1] = xavA64VerifyFormRt(d, rtB);
    const [ok2, m2, _a2, _f2, _i2] = xavA64VerifyFormRt(d, rtBp);
    if (al_truthy(ok1)) {
      return ("fs-irv a64 " + al_str(head(ins)) + " unexpectedly passed --strict-unpriv");
    } else if ((!al_truthy(ok2))) {
      return ("fs-irv a64 " + al_str(head(ins)) + " failed --strict-unpriv --allow-priv-isa: " + m2);
    } else {
      return xavFsCheckA64PrivOps(tail(insList), rtB, rtBp);
    }
  }
}

/** Test AArch64 `--strict-unpriv` vs `--strict-unpriv --allow-priv-isa` (all 27 sysregs, `hvc/smc #0`, barriers, and negatives). */
// local
/** @param {readonly unknown[]} rtB @param {readonly unknown[]} rtBp @returns {(string | null)} */
function xavFsTestA64PrivIsa(rtB, rtBp) {
  const roRw = [
    16389n,
    16432n,
    16944n,
    17984n,
    17986n,
    17987n,
    18011n,
    18016n,
    18018n,
    18019n,
    18020n,
    18021n,
    18022n,
    18023n,
    22816n,
    22817n,
    24320n,
    24322n,
    24344n,
    24345n,
    24346n
  ];
  const woRw = [
    16944n,
    17985n,
    17987n,
    18009n,
    18013n,
    18014n,
    18015n,
    18017n,
    18019n,
    18020n,
    18021n,
    18022n,
    18023n,
    24344n,
    24345n,
    24346n
  ];
  const e1 = xavFsCheckA64Sysregs(sym("mrs-sysreg"), roRw, rtB, rtBp);
  const e2 = ((e1 === null) ? xavFsCheckA64Sysregs(sym("msr-sysreg"), woRw, rtB, rtBp) : e1);
  const e3 = (
    (e2 === null)
      ? xavFsCheckA64PrivOps([
        [sym("hvc"), 0n],
        [sym("smc"), 0n],
        [sym("wfi")],
        [sym("dc-cvac"), 0n],
        [sym("dc-civac"), 0n],
        [sym("dc-ivac"), 0n],
        [sym("ic-ivau"), 0n]
      ], rtB, rtBp)
      : e2
  );
  if ((!(e3 === null))) {
    return e3;
  } else {
    return xavFsRunRows([
      [
        "a64-pos-fences",
        xavFsA64V2Dump([
          [sym("dmb-oshld")],
          [sym("dmb-osh")],
          [sym("dsb-sy")],
          [sym("dsb-ish")],
          [sym("dsb-ishst")],
          [sym("isb")],
          [sym("movz"), 0n, 7n, 0n],
          [sym("ret")]
        ]),
        true,
        null
      ],
      [
        "a64-pos-llsc-stp-pre-x13x14",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 32n],
          [sym("stp-pre"), 13n, 14n, 31n, -2n],
          [sym("movz"), 13n, 1n, 0n],
          [sym("movz"), 14n, 2n, 0n],
          [sym("ldp-post"), 13n, 14n, 31n, 2n],
          [sym("movz"), 0n, 7n, 0n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        true,
        null
      ],
      [
        "a64-neg-llsc-stp-pre-x13-ret",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 32n],
          [sym("stp-pre"), 13n, 14n, 31n, -2n],
          [sym("movz"), 13n, 1n, 0n],
          [sym("movz"), 14n, 2n, 0n],
          [sym("ldp-post"), 13n, 14n, 31n, 2n],
          [sym("mov-rr"), 0n, 13n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        null,
        "call-clobbered dead register"
      ],
      [
        "a64-neg-mrs-16640",
        xavFsA64V2Dump([[sym("mrs-sysreg"), 0n, 16640n], [sym("ret")]]),
        null,
        "disallowed mrs-sysreg encoding: 16640"
      ],
      [
        "a64-neg-msr-16640",
        xavFsA64V2Dump([[sym("msr-sysreg"), 0n, 16640n], [sym("ret")]]),
        null,
        "disallowed msr-sysreg encoding: 16640"
      ],
      [
        "a64-neg-mrs-unlisted",
        xavFsA64V2Dump([[sym("mrs-sysreg"), 0n, 16512n], [sym("ret")]]),
        null,
        "disallowed mrs-sysreg encoding: 16512"
      ],
      [
        "a64-neg-mrs-wo",
        xavFsA64V2Dump([[sym("mrs-sysreg"), 0n, 18013n], [sym("ret")]]),
        null,
        "disallowed mrs-sysreg encoding: 18013"
      ],
      [
        "a64-neg-msr-ro",
        xavFsA64V2Dump([[sym("msr-sysreg"), 0n, 24322n], [sym("ret")]]),
        null,
        "disallowed msr-sysreg encoding: 24322"
      ],
      [
        "a64-neg-msr-x28",
        xavFsA64V2Dump([[sym("msr-sysreg"), 28n, 24345n], [sym("ret")]]),
        null,
        "forbidden msr-sysreg from x28"
      ],
      [
        "a64-neg-msr-tc-copy",
        xavFsA64V2Dump([[sym("mov-rr"), 0n, 28n], [sym("msr-sysreg"), 0n, 24345n], [sym("ret")]]),
        null,
        "TC/unknown pointer"
      ],
      [
        "a64-neg-dc-cvac-x28",
        xavFsA64V2Dump([[sym("dc-cvac"), 28n], [sym("ret")]]),
        null,
        "forbidden dc-cvac from x28"
      ],
      [
        "a64-neg-dc-civac-x28",
        xavFsA64V2Dump([[sym("dc-civac"), 28n], [sym("ret")]]),
        null,
        "forbidden dc-civac from x28"
      ],
      [
        "a64-neg-dc-ivac-x28",
        xavFsA64V2Dump([[sym("dc-ivac"), 28n], [sym("ret")]]),
        null,
        "forbidden dc-ivac from x28"
      ],
      [
        "a64-neg-ic-ivau-x28",
        xavFsA64V2Dump([[sym("ic-ivau"), 28n], [sym("ret")]]),
        null,
        "forbidden ic-ivau from x28"
      ],
      [
        "a64-neg-dc-cvac-tc",
        xavFsA64V2Dump([[sym("mov-rr"), 0n, 28n], [sym("dc-cvac"), 0n], [sym("ret")]]),
        null,
        "TC/unknown pointer"
      ],
      [
        "a64-neg-dc-civac-tc",
        xavFsA64V2Dump([[sym("add-i"), 0n, 28n, 16n], [sym("dc-civac"), 0n], [sym("ret")]]),
        null,
        "TC/unknown pointer"
      ],
      [
        "a64-pos-dc-cvac-sp-derived",
        xavFsA64V2Dump([[sym("add-i"), 0n, 31n, 0n], [sym("dc-cvac"), 0n], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]),
        true,
        null
      ],
      [
        "a64-neg-dc-ivac-x29-frame",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("dc-ivac"), 29n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        null,
        "frame pointer x29"
      ],
      [
        "a64-neg-dc-ivac-sp-derived",
        xavFsA64V2Dump([[sym("add-i"), 0n, 31n, 0n], [sym("dc-ivac"), 0n], [sym("ret")]]),
        null,
        "frame/stack/TC/unknown pointer"
      ],
      [
        "a64-neg-dc-ivac-unk",
        xavFsA64V2Dump([[sym("add-r"), 0n, 28n, 1n], [sym("dc-ivac"), 0n], [sym("ret")]]),
        null,
        "TC/unknown pointer"
      ],
      [
        "a64-neg-ic-ivau-unk",
        xavFsA64V2Dump([[sym("add-r"), 0n, 28n, 1n], [sym("ic-ivau"), 0n], [sym("ret")]]),
        null,
        "TC/unknown pointer"
      ],
      ["a64-neg-hvc-1", xavFsA64V2Dump([[sym("hvc"), 1n], [sym("ret")]]), null, "only #0 allowed"],
      ["a64-neg-smc-1", xavFsA64V2Dump([[sym("smc"), 1n], [sym("ret")]]), null, "only #0 allowed"],
      [
        "a64-neg-dead-hvc-1",
        xavFsA64V2Dump([[sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("hvc"), 1n]]),
        null,
        "only #0 allowed"
      ],
      [
        "a64-neg-tlbi-asid",
        xavFsA64V2Dump([[sym("tlbi-aside1is"), 0n], [sym("ret")]]),
        null,
        "tlbi-aside1is"
      ],
      ["a64-neg-tlbi-va", xavFsA64V2Dump([[sym("tlbi-vae1is"), 0n], [sym("ret")]]), null, "tlbi-vae1is"],
      ["a64-neg-daifset", xavFsA64V2Dump([[sym("msr-daifset"), 2n], [sym("ret")]]), null, "msr-daifset"],
      ["a64-neg-daifclr", xavFsA64V2Dump([[sym("msr-daifclr"), 2n], [sym("ret")]]), null, "msr-daifclr"],
      [
        "a64-neg-dead-tlbi",
        xavFsA64V2Dump([[sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("tlbi-aside1is"), 0n]]),
        null,
        "tlbi-aside1is"
      ],
      [
        "a64-neg-svc",
        xavFsA64V2Dump([[sym("svc"), 0n], [sym("ret")]]),
        null,
        "forbidden privileged/system instruction: svc"
      ],
      [
        "a64-neg-blr",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("blr"), 0n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        null,
        "unvalidated indirect call blr"
      ],
      [
        "a64-neg-rt-io",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("bl"), "rt_b_read_file"],
          [sym("movz"), 0n, 7n, 0n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        null,
        "rt_b_read_file"
      ],
      [
        "a64-neg-rt-fd-open",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("bl"), "rt_b_fd_open"],
          [sym("movz"), 0n, 7n, 0n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        null,
        "rt_b_fd_open"
      ],
      [
        "a64-neg-rt-ffi",
        xavFsA64V2Dump([
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("bl"), "rt_b_ffi_call"],
          [sym("movz"), 0n, 7n, 0n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ]),
        null,
        "rt_b_ffi_call"
      ]
    ], rtBp, "aarch64", true);
  }
}

/** Verify all hosted and freestanding `--target` aliases parse to the expected `(arch arch-explicit fs-target)` triple. */
// local
/** @param {readonly unknown[]} cases @returns {(string | null)} */
function xavFsCheckTargetAliases(cases) {
  if ((cases === null)) {
    return null;
  } else {
    const c = head(cases);
    const tr = nth(0n, c);
    const wa = nth(1n, c);
    const wfs = nth(2n, c);
    const argv = (
      al_truthy(wfs)
        ? ["--target", tr, "--strict-unpriv", "--allow-priv-isa"]
        : ["--target", tr, "--strict-unpriv"]
    );
    const pr = xavParseArgsLoop(argv, xavDefaultCfg());
    if ((head(pr) === null)) {
      return ("fs-irv target parse failed for " + tr + ": " + al_str(tail(pr)));
    } else if ((!(al_equal((tail(pr).get("arch") ?? null), wa)))) {
      return ("fs-irv wrong arch for " + tr);
    } else if ((!(al_truthy((tail(pr).get("arch-explicit") ?? null))))) {
      return ("fs-irv missing arch-explicit for " + tr);
    } else if ((!(al_eq(al_bool((!((tail(pr).get("fs-target") ?? null) === null))), wfs)))) {
      return ("fs-irv wrong fs-target for " + tr);
    } else if ((!(al_truthy((tail(pr).get("strict-unpriv") ?? null))))) {
      return ("fs-irv missing strict-unpriv for " + tr);
    } else if ((!(al_eq(al_bool((!((tail(pr).get("allow-priv-isa") ?? null) === null))), wfs)))) {
      return ("fs-irv wrong allow-priv-isa for " + tr);
    } else {
      return xavFsCheckTargetAliases(tail(cases));
    }
  }
}

/** Test CLI `--target` aliases and format-preserving `(isa, kind)` dump-root ISA binding (matching, cross-ISA, standalone AIR, auto-detect). */
// local
/** @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @returns {(string | null)} */
function xavFsTestTargetAndRootBinding(rtA, rtB) {
  const e0 = xavFsCheckTargetAliases([
    ["x86-64-none", "x86-64", true],
    ["x86_64-none", "x86-64", true],
    ["x86_64-unknown-none", "x86-64", true],
    ["x86-64-unknown-none", "x86-64", true],
    ["x86_64-none-elf", "x86-64", true],
    ["aarch64-none", "aarch64", true],
    ["arm64-none", "aarch64", true],
    ["aarch64-unknown-none", "aarch64", true],
    ["aarch64-none-elf", "aarch64", true],
    ["x86_64-linux", "x86-64", null],
    ["x86-64-linux", "x86-64", null],
    ["aarch64-linux", "aarch64", null]
  ]);
  const badT = xavParseArgsLoop(["--target", "riscv64-none"], xavDefaultCfg());
  const x64V1 = xavFsX64Dump([[4n, 0n, 7n], [21n]]);
  const x64V2 = [
    sym("xa-air-mir-dump-v2"),
    "fs-v2",
    null,
    null,
    [
      [
        "xfn_fsv2",
        0n,
        0n,
        true,
        [[0n, "xfn_fsv2"], [4n, 0n, 7n], [21n]],
        null,
        [sym("ev"), 1n, sym("sec")]
      ]
    ]
  ];
  const a64V2 = xavFsA64V2Dump([[sym("movz"), 0n, 7n, 0n], [sym("ret")]]);
  const a64V1 = [
    sym("xa-air-a64-mir-dump"),
    "a64-alien-s",
    null,
    null,
    [["leaf_v1", 0n, 32n, true, [[sym("lbl"), "leaf_v1"], [sym("movz"), 0n, 7n, 0n], [sym("ret")]]]]
  ];
  const airOk = [
    sym("air-module"),
    sym("m"),
    [
      sym("func"),
      sym("f"),
      null,
      sym("->"),
      [sym("val")],
      [sym("block"), sym("entry"), null, [sym("ret"), null]]
    ]
  ];
  const rtLeg = xavA64CspLegacyTbls(rtB);
  if ((!(e0 === null))) {
    return e0;
  } else if (al_truthy(head(badT))) {
    return "fs-irv invalid --target riscv64-none unexpectedly parsed";
  } else {
    return al_or(
      xavFsRunRows([
        ["bind-fs-x64-v1", x64V1, true, null],
        ["bind-fs-x64-v2", x64V2, true, null],
        ["bind-fs-x64-rej-a64v2", a64V2, null, "does not match"],
        ["bind-fs-x64-rej-a64v1", a64V1, null, "does not match"],
        ["bind-fs-x64-rej-air", airOk, null, "requires a MIR dump"]
      ], rtB, "x86-64", true),
      () => al_or(
        xavFsRunRows([
          ["bind-fs-a64-v2", a64V2, true, null],
          ["bind-fs-a64-v1-noleg", a64V1, null, "requires --legacy-dump"],
          ["bind-fs-a64-rej-x64v1", x64V1, null, "does not match"],
          ["bind-fs-a64-rej-x64v2", x64V2, null, "does not match"],
          ["bind-fs-a64-rej-air", airOk, null, "requires a MIR dump"]
        ], rtB, "aarch64", true),
        () => al_or(
          xavFsRunRows([["bind-fs-a64-v1-leg", a64V1, true, null]], rtLeg, "aarch64", true),
          () => al_or(
            xavFsRunRows([
              ["bind-hosted-x64-v2", x64V2, true, null],
              ["bind-hosted-x64-air", airOk, true, null],
              ["bind-hosted-x64-rej-a64", a64V2, null, "does not match"]
            ], rtA, "x86-64", null),
            () => al_or(
              xavFsRunRows([
                ["bind-hosted-a64-v2", a64V2, true, null],
                ["bind-hosted-a64-rej-x64", x64V2, null, "does not match"]
              ], rtA, "aarch64", null),
              () => xavFsRunRows([
                ["bind-auto-x64-v1", x64V1, true, null],
                ["bind-auto-x64-v2", x64V2, true, null],
                ["bind-auto-a64-v2", a64V2, true, null],
                ["bind-auto-air", airOk, true, null]
              ], rtA, null, null)
            )
          )
        )
      )
    );
  }
}

/**
 * Test CLI flag guards: --target/--arch disagreement or freestanding override (L1), --allow-priv-isa / *-none --target
 * requiring --strict-unpriv (L2/L-b), and duplicate --target / --arch rejection (L-c).
 */
// local
/** @returns {(string | null)} */
function xavFsTestCliGuards() {
  const c1 = xavParseArgsLoop(
    ["--target", "x86-64-none", "--arch", "aarch64", "--strict-unpriv"],
    xavDefaultCfg()
  );
  const c2 = xavParseArgsLoop(
    ["--arch", "aarch64", "--target", "x86-64-none", "--strict-unpriv"],
    xavDefaultCfg()
  );
  const c3 = xavParseArgsLoop(
    ["--target", "x86-64-none", "--arch", "x86-64", "--strict-unpriv"],
    xavDefaultCfg()
  );
  const c4 = xavParseArgsLoop(
    ["--arch", "x86-64", "--target", "x86-64-none", "--strict-unpriv"],
    xavDefaultCfg()
  );
  const c5 = xavParseArgsLoop(["--target", "x86_64-linux", "--arch", "aarch64"], xavDefaultCfg());
  const c6 = xavParseArgsLoop(["--target", "x86_64-linux", "--arch", "x86-64"], xavDefaultCfg());
  const c7 = xavParseArgsLoop(["--allow-priv-isa"], xavDefaultCfg());
  const c8 = xavParseArgsLoop(["--target", "aarch64-none", "--allow-priv-isa"], xavDefaultCfg());
  const c9 = xavParseArgsLoop(
    ["--target", "aarch64-none", "--strict-unpriv", "--allow-priv-isa"],
    xavDefaultCfg()
  );
  const c10 = xavParseArgsLoop(["--target", "x86-64-none"], xavDefaultCfg());
  const c11 = xavParseArgsLoop(["--target", "aarch64-none"], xavDefaultCfg());
  const c12 = xavParseArgsLoop(
    ["--target", "x86-64-none", "--target", "aarch64-none", "--strict-unpriv"],
    xavDefaultCfg()
  );
  const c13 = xavParseArgsLoop(["--arch", "x86-64", "--arch", "aarch64"], xavDefaultCfg());
  const c14 = xavParseArgsLoop(
    ["--target", "x86-64-linux", "--strict-unpriv", "--allow-priv-isa"],
    xavDefaultCfg()
  );
  const c15 = xavParseArgsLoop(
    ["--target", "aarch64-linux", "--strict-unpriv", "--allow-priv-isa"],
    xavDefaultCfg()
  );
  const c16 = xavParseArgsLoop(["--strict-unpriv", "--allow-priv-isa"], xavDefaultCfg());
  const c17 = xavParseArgsLoop(["--jobs", "2305843009213693953"], xavDefaultCfg());
  const c18 = xavParseArgsLoop(["--jobs", "99999999999999999999999"], xavDefaultCfg());
  const c19 = xavParseArgsLoop(["--jobs", "8"], xavDefaultCfg());
  if (al_truthy(head(c1))) {
    return "fs-irv L1 failed: --target x86-64-none --arch aarch64 unexpectedly parsed";
  } else if (al_truthy(head(c2))) {
    return "fs-irv L1 failed: --arch aarch64 --target x86-64-none unexpectedly parsed";
  } else if (al_truthy(head(c3))) {
    return "fs-irv L1 failed: --target x86-64-none --arch x86-64 unexpectedly parsed";
  } else if (al_truthy(head(c4))) {
    return "fs-irv L1 failed: --arch x86-64 --target x86-64-none unexpectedly parsed";
  } else if (al_truthy(head(c5))) {
    return "fs-irv L1 failed: --target x86_64-linux --arch aarch64 unexpectedly parsed";
  } else if (((head(c6) === null) ||
    (!(al_equal((tail(c6).get("arch") ?? null), "x86-64"))) ||
    al_truthy((tail(c6).get("fs-target") ?? null)))) {
    return "fs-irv L1 failed: agreeing hosted --target/--arch rejected";
  } else if (al_truthy(head(c7))) {
    return "fs-irv L2 failed: bare --allow-priv-isa unexpectedly parsed";
  } else if (al_truthy(head(c8))) {
    return "fs-irv L2 failed: --allow-priv-isa without --strict-unpriv unexpectedly parsed";
  } else if ((head(c9) === null)) {
    return "fs-irv L2 failed: --strict-unpriv --allow-priv-isa rejected";
  } else if (al_truthy(head(c10))) {
    return "fs-irv L-b failed: --target x86-64-none without --strict-unpriv unexpectedly parsed";
  } else if (al_truthy(head(c11))) {
    return "fs-irv L-b failed: --target aarch64-none without --strict-unpriv unexpectedly parsed";
  } else if (al_truthy(head(c12))) {
    return "fs-irv L-c failed: duplicate --target unexpectedly parsed";
  } else if (al_truthy(head(c13))) {
    return "fs-irv L-c failed: duplicate --arch unexpectedly parsed";
  } else if (al_truthy(head(c14))) {
    return "fs-irv L4 failed: hosted --target x86-64-linux --strict-unpriv --allow-priv-isa unexpectedly parsed";
  } else if (al_truthy(head(c15))) {
    return "fs-irv L4 failed: hosted --target aarch64-linux --strict-unpriv --allow-priv-isa unexpectedly parsed";
  } else if (al_truthy(head(c16))) {
    return "fs-irv L4 failed: --strict-unpriv --allow-priv-isa without *-none --target unexpectedly parsed";
  } else if (al_truthy(head(c17))) {
    return "cli-jobs failed: 61-bit wraparound --jobs 2305843009213693953 unexpectedly parsed";
  } else if (al_truthy(head(c18))) {
    return "cli-jobs failed: huge --jobs unexpectedly parsed";
  } else if (((head(c19) === null) || (!((tail(c19).get("jobs") ?? null) === 8n)))) {
    return "cli-jobs failed: valid --jobs 8 rejected";
  } else {
    return null;
  }
}

/** Run all Wave-2a freestanding target, dump-root ISA binding, and `--strict-unpriv --allow-priv-isa` regression tests. */
/** @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @returns {(string | null)} */
function xavRunFsIrvTests(rtA, rtB) {
  const rtBp = xavRtWithAllowPrivIsa(rtB);
  return al_or(
    xavFsTestX64PrivIsa(rtB, rtBp),
    () => al_or(
      xavFsTestA64PrivIsa(rtB, rtBp),
      () => al_or(xavFsTestTargetAndRootBinding(rtA, rtB), () => xavFsTestCliGuards())
    )
  );
}

/** Build a 2-fn AIR+MIR dump testing `l.select` GFP fixnum-return propagation in A64-MIR-GC (`mode`: `'pos`, `'neg-param`, `'neg-nil`). */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64GfpGcLselDump(fname, mode) {
  const cnm = (fname + "_cal");
  const cins = [
    [sym("lbl"), cnm],
    [sym("movz"), 2n, 8n, 0n],
    (al_eq(mode, sym("neg-nil")) ? [sym("movz"), 3n, 7n, 0n] : [sym("movz"), 3n, 16n, 0n]),
    [sym("cmp-i"), 1n, 0n],
    (
      al_eq(mode, sym("neg-param"))
        ? [sym("csel"), 0n, 2n, 0n, "ne"]
        : [sym("csel"), 0n, 2n, 3n, "ne"]
    ),
    [sym("ret")]
  ];
  const minss = [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("bl"), cnm],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const selIns = (al_eq(mode, sym("neg-param")) ? [sym("="), [sym("r"), sym("val")], [sym("l.select"), sym("c"), sym("a"), sym("p")]] : (al_eq(mode, sym("neg-nil")) ? [sym("="), [sym("r"), sym("val")], [sym("l.select"), sym("c"), sym("nv"), sym("a")]] : [sym("="), [sym("r"), sym("val")], [sym("l.select"), sym("c"), sym("a"), sym("b")]]));
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-gfp-lsel",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(cnm),
        [[sym("p"), sym("val")], [sym("c"), sym("b1")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("p"), sym("val")], [sym("c"), sym("b1")]],
          [sym("="), [sym("a"), sym("val")], [sym("h.const"), [sym("i"), 1n]], [sym("facts"), sym("fix")]],
          [sym("="), [sym("b"), sym("val")], [sym("h.const"), [sym("i"), 2n]], [sym("facts"), sym("fix")]],
          [sym("="), [sym("nv"), sym("val")], [sym("h.const"), null], [sym("facts"), [sym("tag"), 7n]]],
          selIns,
          [sym("ret"), sym("r")]
        ]
      ],
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("x"), sym("val")], [sym("c"), sym("b1")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("x"), sym("val")], [sym("c"), sym("b1")]],
          [
            sym("="),
            [sym("r0"), sym("val")],
            [sym("call"), [sym("sym"), stringToSymbol(cnm)], sym("x"), sym("c")]
          ],
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("r0")]
          ],
          [sym("ret"), sym("k")]
        ]
      ]
    ],
    [[cnm, 0n, 16n, true, cins], [fname, 3n, 48n, true, minss]]
  ];
}

/** Build a 2-fn AIR+MIR dump testing entry-dominator fixnum trap-guard GFP propagation in A64-MIR-GC (`mode`: `'pos`, `'neg-notrap`, `'neg-hdl`, `'neg-pol`, `'neg-k2`, `'neg-m3`). */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64GfpGcGuardDump(fname, mode) {
  const cnm = (fname + "_cal");
  const cins = (al_eq(mode, sym("neg-notrap")) ? [
    [sym("lbl"), cnm],
    [sym("and-bm"), 2n, 0n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt1"],
    [sym("and-bm"), 2n, 1n, 0n, 2n],
    [sym("cbnz"), 2n, ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lt1"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n],
    [sym("lbl"), ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")]
  ] : (al_eq(mode, sym("neg-hdl")) ? [
    [sym("lbl"), cnm],
    [sym("and-bm"), 2n, 0n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt1"],
    [sym("cbnz"), 0n, ".Lhdl"],
    [sym("and-bm"), 2n, 1n, 0n, 2n],
    [sym("cbnz"), 2n, ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lhdl"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lt1"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n],
    [sym("lbl"), ".Lt2"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ] : (al_eq(mode, sym("neg-pol")) ? [
    [sym("lbl"), cnm],
    [sym("and-bm"), 2n, 0n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt1"],
    [sym("and-bm"), 2n, 1n, 0n, 2n],
    [sym("cbz"), 2n, ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lt1"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n],
    [sym("lbl"), ".Lt2"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ] : (al_eq(mode, sym("neg-k2")) ? [
    [sym("lbl"), cnm],
    [sym("and-bm"), 2n, 0n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt1"],
    [sym("and-bm"), 2n, 1n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lt1"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n],
    [sym("lbl"), ".Lt2"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ] : (al_eq(mode, sym("neg-m3")) ? [
    [sym("lbl"), cnm],
    [sym("and-bm"), 2n, 0n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt1"],
    [sym("and-bm"), 2n, 1n, 0n, 1n],
    [sym("cbnz"), 2n, ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lt1"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n],
    [sym("lbl"), ".Lt2"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ] : [
    [sym("lbl"), cnm],
    [sym("and-bm"), 2n, 0n, 0n, 2n],
    [sym("cmp-i"), 2n, 2n],
    [sym("bcond"), "ne", ".Lt1"],
    [sym("and-bm"), 2n, 1n, 0n, 2n],
    [sym("cbnz"), 2n, ".Lt2"],
    [sym("mov-rr"), 0n, 1n],
    [sym("ret")],
    [sym("lbl"), ".Lt1"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n],
    [sym("lbl"), ".Lt2"],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ])))));
  const minss = [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("bl"), cnm],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const cmpOp = (al_eq(mode, sym("neg-pol")) ? sym("l.ne") : sym("l.eq"));
  const maskK = (al_eq(mode, sym("neg-m3")) ? [sym("i"), 3n] : [sym("i"), 7n]);
  const cmpK = (al_eq(mode, sym("neg-k2")) ? [sym("i"), 2n] : [sym("i"), 0n]);
  const t2Blk = (
    al_eq(mode, sym("neg-notrap"))
      ? [sym("block"), sym("t2"), null, [sym("ret"), sym("p")]]
      : [
        sym("block"),
        sym("t2"),
        null,
        [sym("attrs"), sym("cold")],
        [sym("trap"), [sym("sym"), sym("i64")], sym("p")]
      ]
  );
  const hdlBlks = (
    al_eq(mode, sym("neg-hdl"))
      ? [
        [
          sym("block"),
          sym("hdl"),
          [[sym("ev"), sym("val")]],
          [sym("attrs"), sym("handler")],
          [sym("ret"), sym("ev")]
        ]
      ]
      : null
  );
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-gfp-grd",
    null,
    [
      sym("air-module"),
      sym("m"),
      append(
        [
          sym("func"),
          stringToSymbol(cnm),
          [[sym("s"), sym("val")], [sym("p"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs")],
          [
            sym("block"),
            sym("entry"),
            [[sym("s"), sym("val")], [sym("p"), sym("val")]],
            [sym("="), [sym("b0"), sym("i64")], [sym("l.val.bits"), sym("s")]],
            [sym("="), [sym("t0"), sym("i64")], [sym("l.and"), sym("b0"), [sym("i"), 7n]]],
            [sym("="), [sym("c0"), sym("b1")], [sym("l.eq"), sym("t0"), [sym("i"), 2n]]],
            [sym("br"), sym("c0"), sym("lb0"), sym("t1")]
          ],
          [
            sym("block"),
            sym("t1"),
            null,
            [sym("attrs"), sym("cold")],
            [sym("trap"), [sym("sym"), sym("type")]]
          ],
          [
            sym("block"),
            sym("lb0"),
            null,
            [sym("="), [sym("b1"), sym("i64")], [sym("l.val.bits"), sym("p")]],
            [sym("="), [sym("m1"), sym("i64")], [sym("l.and"), sym("b1"), maskK]],
            [sym("="), [sym("c1"), sym("b1")], [cmpOp, sym("m1"), cmpK]],
            [sym("br"), sym("c1"), sym("ok"), sym("t2")]
          ],
          t2Blk,
          [sym("block"), sym("ok"), null, [sym("ret"), sym("p")]]
        ],
        hdlBlks
      ),
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("s"), sym("val")], [sym("p"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("s"), sym("val")], [sym("p"), sym("val")]],
          [
            sym("="),
            [sym("r0"), sym("val")],
            [sym("call"), [sym("sym"), stringToSymbol(cnm)], sym("s"), sym("p")]
          ],
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("s"), sym("r0")]
          ],
          [sym("ret"), sym("k")]
        ]
      ]
    ],
    [[cnm, 0n, 16n, true, cins], [fname, 3n, 48n, true, minss]]
  ];
}

/**
 * Build an AIR-bound `-v2` dump testing PWF tailcall wrapper chain fixnum guard propagation into A-CSP (non-vacuous:
 * `.Lent` checks `p` via in-place `and-bm` on a raw-slot reload, so only PTW proves `x23` is `tag0`).
 */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64GfpCspPtwDump(fname, mode) {
  const wnm = (fname + "_pwf");
  const wins = [[sym("lbl"), wnm], [sym("mov-rr"), 0n, 1n], [sym("ret")]];
  const gcWrap = al_eq(mode, sym("neg-gc-wrap"));
  const spAttr = al_eq(mode, sym("neg-nogc-sp-attr"));
  const spPre = al_eq(mode, sym("neg-sp-before-guard"));
  const sd = (al_truthy(spPre) ? 3n : 0n);
  const minss = append(
    [
      [sym("lbl"), fname],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 48n],
      [sym("movz"), 16n, 2n, 0n],
      [sym("stp-off"), 19n, 16n, 29n, -2n],
      [sym("movz"), 16n, 7n, 0n],
      [sym("stur-x"), 16n, 29n, -24n],
      [sym("stur-x"), 23n, 29n, -40n],
      [sym("mov-rr"), 19n, 0n],
      [sym("mov-rr"), 23n, 1n],
      [sym("stur-x"), 1n, 29n, -32n],
      [sym("ldr-x"), 2n, 28n, 320n],
      [sym("cmp-i"), 2n, 2n],
      [sym("bcond"), "eq", ".Lent"],
      [sym("mov-rr"), 0n, 19n],
      (al_truthy(gcWrap) ? [sym("bl"), "rt_b_cons"] : [sym("bl"), "rt_w1d_vec_writable"]),
      [sym("cbz"), 0n, ".Lent"],
      [sym("mov-rr"), 0n, 19n],
      [sym("mov-rr"), 1n, 23n],
      [sym("ldur-x"), 19n, 29n, -16n],
      [sym("ldur-x"), 23n, 29n, -40n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("b"), wnm],
      [sym("lbl"), ".Lent"]
    ],
    (
      al_truthy(spPre)
        ? [[sym("mov-rr"), 0n, 19n], [sym("mov-rr"), 1n, 19n], [sym("bl"), "rt_b_cons"]]
        : null
    ),
    [
      [sym("ldur-x"), 2n, 29n, -32n],
      (al_eq(mode, sym("neg-m3")) ? [sym("and-bm"), 2n, 2n, 0n, 1n] : (al_eq(mode, sym("neg-k2")) ? [sym("cmp-i"), 2n, 2n] : [sym("and-bm"), 2n, 2n, 0n, 2n])),
      (al_eq(mode, sym("neg-pol")) ? [sym("cbz"), 2n, ".Ltr"] : (al_eq(mode, sym("neg-k2")) ? [sym("bcond"), "ne", ".Ltr"] : [sym("cbnz"), 2n, ".Ltr"])),
      [sym("mov-rr"), 0n, 19n],
      [sym("mov-rr"), 1n, 19n],
      [sym("bl"), "rt_b_cons"],
      [sym("add-i"), 0n, 23n, 8n],
      [sym("ldur-x"), 19n, 29n, -16n],
      [sym("ldur-x"), 23n, 29n, -40n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("ret")],
      [sym("lbl"), ".Ltr"],
      [sym("bl"), "rt_err_type"],
      [sym("brk"), 0n]
    ]
  );
  const owBlk = (al_truthy(gcWrap) ? [
    sym("block"),
    sym("ptw_ow"),
    null,
    [
      sym("="),
      [sym("w"), sym("val")],
      [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
    ],
    [sym("="), [sym("wb"), sym("i64")], [sym("l.val.bits"), sym("w")]],
    [sym("="), [sym("c1"), sym("b1")], [sym("l.ne"), sym("wb"), [sym("i"), 0n]]],
    [sym("br"), sym("c1"), sym("ptw_go"), sym("entry")]
  ] : (al_truthy(spAttr) ? [
    sym("block"),
    sym("ptw_ow"),
    null,
    [
      sym("="),
      [sym("w"), sym("i64")],
      [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("a")],
      [sym("attrs"), sym("safepoint")]
    ],
    [sym("="), [sym("c1"), sym("b1")], [sym("l.ne"), sym("w"), [sym("i"), 0n]]],
    [sym("br"), sym("c1"), sym("ptw_go"), sym("entry")]
  ] : [
    sym("block"),
    sym("ptw_ow"),
    null,
    [
      sym("="),
      [sym("w"), sym("i64")],
      [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("a")]
    ],
    [sym("="), [sym("c1"), sym("b1")], [sym("l.ne"), sym("w"), [sym("i"), 0n]]],
    [sym("br"), sym("c1"), sym("ptw_go"), sym("entry")]
  ]));
  const entBody = append(
    (
      al_truthy(spPre)
        ? [
          [
            sym("="),
            [sym("k0"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
          ]
        ]
        : null
    ),
    [
      [sym("="), [sym("pb"), sym("i64")], [sym("l.val.bits"), sym("p")]],
      [
        sym("="),
        [sym("pt"), sym("i64")],
        [sym("l.and"), sym("pb"), (al_eq(mode, sym("neg-m3")) ? [sym("i"), 3n] : [sym("i"), 7n])]
      ],
      [
        sym("="),
        [sym("c2"), sym("b1")],
        [
          (al_eq(mode, sym("neg-pol")) ? sym("l.ne") : sym("l.eq")),
          sym("pt"),
          (al_eq(mode, sym("neg-k2")) ? [sym("i"), 2n] : [sym("i"), 0n])
        ]
      ],
      [sym("br"), sym("c2"), sym("ok"), sym("tr")]
    ]
  );
  const entImap = (
    al_truthy(spPre)
      ? [
        [3n, 0n, sym("main"), 25n, 29n],
        [3n, 1n, sym("main"), 29n, 29n],
        [3n, 2n, sym("main"), 29n, 31n],
        [3n, 3n, sym("main"), 31n, 31n],
        [3n, 4n, sym("main"), 31n, 32n]
      ]
      : [
        [3n, 0n, sym("main"), 25n, 26n],
        [3n, 1n, sym("main"), 26n, 28n],
        [3n, 2n, sym("main"), 28n, 28n],
        [3n, 3n, sym("main"), 28n, 29n]
      ]
  );
  const callsLs = append(
    [
      sym("calls"),
      [16n, [sym("air"), 1n, 0n, sym("main")], ((al_truthy(gcWrap) || al_truthy(spAttr)) ? 1n : 0n)]
    ],
    (al_truthy(spPre) ? [[28n, [sym("air"), 3n, 0n, sym("main")], 1n]] : null),
    [
      [al_wrap((31n + sd)), [sym("air"), 4n, 0n, sym("main")], 1n],
      [al_wrap((39n + sd)), [sym("rt"), sym("trap")], 0n]
    ]
  );
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-gfp-ptw",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(wnm),
        [[sym("a"), sym("val")], [sym("p"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")], [sym("p"), sym("val")]],
          [sym("ret"), sym("p")]
        ]
      ],
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("a"), sym("val")], [sym("p"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("ptw_sb"),
          [[sym("a"), sym("val")], [sym("p"), sym("val")]],
          [
            sym("="),
            [sym("sb"), sym("i64")],
            [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
          ],
          [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("sb"), [sym("i"), 2n]]],
          [sym("br"), sym("c0"), sym("ptw_ow"), sym("entry")]
        ],
        owBlk,
        [
          sym("block"),
          sym("ptw_go"),
          null,
          [sym("tailcall"), [sym("sym"), stringToSymbol(wnm)], sym("a"), sym("p")]
        ],
        cons(sym("block"), cons(sym("entry"), cons(null, entBody))),
        [
          sym("block"),
          sym("ok"),
          null,
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
          ],
          [sym("="), [sym("pb2"), sym("i64")], [sym("l.val.bits"), sym("p")]],
          [sym("="), [sym("b2"), sym("i64")], [sym("l.add"), sym("pb2"), [sym("i"), 8n]]],
          [sym("="), [sym("v"), sym("val")], [sym("l.fix.word"), sym("b2")], [sym("attr"), sym("tag0"), true]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("block"),
          sym("tr"),
          null,
          [sym("attrs"), sym("cold")],
          [sym("trap"), [sym("sym"), sym("i64")], sym("p")]
        ]
      ]
    ],
    [
      [
        wnm,
        0n,
        16n,
        true,
        wins,
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            0n,
            -1n,
            [sym("imap"), [sym("fn"), wnm], [0n, 0n, sym("main"), 1n, 3n]],
            [sym("def"), ["a", [[sym("main"), -2n, 0n]], "x0"], ["p", [[sym("main"), -2n, 0n]], "x1"]],
            [sym("use")],
            [sym("calls")]
          ],
          [sym("air-fn"), wnm],
          [
            sym("tier2-v1"),
            [sym("sig"), [sym("params"), sym("val"), sym("val")], [sym("rets"), sym("val")], sym("legacy")],
            [sym("layout"), [0n, sym("val"), sym("gpr"), 0n], [1n, sym("val"), sym("gpr"), 1n]],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ],
      [
        fname,
        2n,
        64n,
        true,
        minss,
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            2n,
            7n,
            append(
              [
                sym("imap"),
                [sym("fn"), fname],
                [0n, 0n, sym("main"), 12n, 13n],
                [0n, 1n, sym("main"), 13n, 13n],
                [0n, 2n, sym("main"), 13n, 15n]
              ],
              append(
                (
                  al_truthy(gcWrap)
                    ? [
                      [1n, 0n, sym("main"), 15n, 17n],
                      [1n, 1n, sym("main"), 17n, 17n],
                      [1n, 2n, sym("main"), 17n, 17n],
                      [1n, 3n, sym("main"), 17n, 18n]
                    ]
                    : [[1n, 0n, sym("main"), 15n, 17n], [1n, 1n, sym("main"), 17n, 17n], [1n, 2n, sym("main"), 17n, 18n]]
                ),
                append(
                  [[2n, 0n, sym("main"), 18n, 25n]],
                  append(
                    entImap,
                    [
                      [4n, 0n, sym("main"), al_wrap((29n + sd)), al_wrap((32n + sd))],
                      [4n, 1n, sym("main"), al_wrap((32n + sd)), al_wrap((32n + sd))],
                      [4n, 2n, sym("main"), al_wrap((32n + sd)), al_wrap((33n + sd))],
                      [4n, 3n, sym("main"), al_wrap((33n + sd)), al_wrap((33n + sd))],
                      [4n, 4n, sym("main"), al_wrap((33n + sd)), al_wrap((38n + sd))],
                      [5n, 0n, sym("main"), al_wrap((38n + sd)), al_wrap((41n + sd))]
                    ]
                  )
                )
              )
            ),
            append(
              [
                sym("def"),
                ["a", [[sym("main"), -2n, 0n]], "x19"],
                ["p", [[sym("main"), -2n, 0n]], "x23"],
                ["pb", [[sym("main"), -1n, 0n]], "=p"],
                ["pb2", [[sym("main"), -1n, 0n]], "=p"]
              ],
              (al_truthy(spAttr) ? [["w", [[sym("main"), 16n, 0n]], "x0"]] : null)
            ),
            [sym("use")],
            callsLs
          ],
          [sym("air-fn"), fname],
          [
            sym("tier2-v1"),
            [sym("sig"), [sym("params"), sym("val"), sym("val")], [sym("rets"), sym("val")], sym("legacy")],
            [sym("layout"), [0n, sym("val"), sym("gpr"), 0n], [1n, sym("val"), sym("gpr"), 1n]],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ]
    ]
  ];
}

/** Build an AIR-bound `-v2` dump testing in-place `(and-bm 0 0 0 2)` copy refinement in A-CSP (`mode`: `'pos`, `'neg-clob`, `'neg-pol`, `'neg-ldur-lie`, `'neg-cmp0-m3`, `'neg-tst-m3`). */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64GfpCspInplaceDump(fname, mode) {
  const clobP = al_eq(mode, sym("neg-clob"));
  const polP = al_eq(mode, sym("neg-pol"));
  const ldurP = al_eq(mode, sym("neg-ldur-lie"));
  const cmp0P = al_eq(mode, sym("neg-cmp0-m3"));
  const tstP = al_eq(mode, sym("neg-tst-m3"));
  const d = (al_truthy(clobP) ? 1n : (al_truthy(cmp0P) ? 1n : 0n));
  const guardIns = (al_truthy(cmp0P) ? [[sym("and-bm"), 0n, 0n, 0n, 1n], [sym("cmp-i"), 0n, 0n], [sym("bcond"), "ne", ".Lno"]] : (al_truthy(tstP) ? [[sym("tst-bm"), 0n, 0n, 1n], [sym("bcond"), "ne", ".Lno"]] : [
    [sym("and-bm"), 0n, 0n, 0n, 2n],
    (al_truthy(polP) ? [sym("cbz"), 0n, ".Lno"] : [sym("cbnz"), 0n, ".Lno"])
  ]));
  const minss = append(
    [
      [sym("lbl"), fname],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 48n],
      [sym("movz"), 16n, 2n, 0n],
      [sym("stp-off"), 19n, 16n, 29n, -2n],
      [sym("stp-off"), 23n, 20n, 29n, -4n],
      [sym("mov-rr"), 19n, 0n],
      [sym("mov-rr"), 20n, 1n],
      (al_truthy(ldurP) ? [sym("ldur-x"), 23n, 2n, 7n] : [sym("mov-rr"), 23n, 0n])
    ],
    (al_truthy(clobP) ? [[sym("mov-rr"), 23n, 1n]] : null),
    guardIns,
    [
      [sym("mov-rr"), 0n, 20n],
      [sym("mov-rr"), 1n, 20n],
      [sym("bl"), "rt_b_cons"],
      [sym("add-i"), 0n, 23n, 8n],
      [sym("ldp-off"), 20n, 19n, 29n, -3n],
      [sym("ldur-x"), 23n, 29n, -32n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("ret")],
      [sym("lbl"), ".Lno"],
      [sym("movz"), 0n, 7n, 0n],
      [sym("ldp-off"), 20n, 19n, 29n, -3n],
      [sym("ldur-x"), 23n, 29n, -32n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("ret")]
    ]
  );
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-gfp-inpl",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(fname),
        (
          al_truthy(ldurP)
            ? [[sym("n"), sym("val")], [sym("a"), sym("val")], [sym("b"), sym("val")]]
            : [[sym("n"), sym("val")], [sym("a"), sym("val")]]
        ),
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          (
            al_truthy(ldurP)
              ? [[sym("n"), sym("val")], [sym("a"), sym("val")], [sym("b"), sym("val")]]
              : [[sym("n"), sym("val")], [sym("a"), sym("val")]]
          ),
          [sym("="), [sym("b0"), sym("i64")], [sym("l.val.bits"), sym("n")]],
          [sym("="), [sym("t0"), sym("i64")], [sym("l.and"), sym("b0"), [sym("i"), 7n]]],
          [
            sym("="),
            [sym("c0"), sym("b1")],
            [(al_truthy(polP) ? sym("l.ne") : sym("l.eq")), sym("t0"), [sym("i"), 0n]]
          ],
          [sym("br"), sym("c0"), sym("ok"), sym("no")]
        ],
        [
          sym("block"),
          sym("ok"),
          null,
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
          ],
          [sym("="), [sym("b1"), sym("i64")], [sym("l.val.bits"), sym("n")]],
          [sym("="), [sym("b2"), sym("i64")], [sym("l.add"), sym("b1"), [sym("i"), 8n]]],
          [sym("="), [sym("v"), sym("val")], [sym("l.fix.word"), sym("b2")], [sym("attr"), sym("tag0"), true]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("block"),
          sym("no"),
          null,
          [sym("="), [sym("z"), sym("val")], [sym("h.const"), null]],
          [sym("ret"), sym("z")]
        ]
      ]
    ],
    [
      [
        fname,
        2n,
        64n,
        true,
        minss,
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            2n,
            6n,
            [
              sym("imap"),
              [sym("fn"), fname],
              [0n, 0n, sym("main"), 9n, al_wrap((10n + d))],
              [0n, 1n, sym("main"), al_wrap((10n + d)), al_wrap((11n + d))],
              [0n, 2n, sym("main"), al_wrap((11n + d)), al_wrap((11n + d))],
              [0n, 3n, sym("main"), al_wrap((11n + d)), al_wrap((12n + d))],
              [1n, 0n, sym("main"), al_wrap((12n + d)), al_wrap((15n + d))],
              [1n, 1n, sym("main"), al_wrap((15n + d)), al_wrap((15n + d))],
              [1n, 2n, sym("main"), al_wrap((15n + d)), al_wrap((16n + d))],
              [1n, 3n, sym("main"), al_wrap((16n + d)), al_wrap((16n + d))],
              [1n, 4n, sym("main"), al_wrap((16n + d)), al_wrap((21n + d))],
              [2n, 0n, sym("main"), al_wrap((21n + d)), al_wrap((23n + d))],
              [2n, 1n, sym("main"), al_wrap((23n + d)), al_wrap((28n + d))]
            ],
            [
              sym("def"),
              ["n", [[sym("main"), -2n, 0n]], "x19"],
              ["a", [[sym("main"), -2n, 0n]], "x20"],
              ["b0", [[sym("main"), 9n, 0n]], "x23"],
              ["b1", [[sym("main"), -1n, 0n]], "=n"]
            ],
            [sym("use")],
            [sym("calls"), [al_wrap((14n + d)), [sym("air"), 1n, 0n, sym("main")], 1n]]
          ],
          [sym("air-fn"), fname],
          (
            al_truthy(ldurP)
              ? [
                sym("tier2-v1"),
                [
                  sym("sig"),
                  [sym("params"), sym("val"), sym("val"), sym("val")],
                  [sym("rets"), sym("val")],
                  sym("legacy")
                ],
                [
                  sym("layout"),
                  [0n, sym("val"), sym("gpr"), 0n],
                  [1n, sym("val"), sym("gpr"), 1n],
                  [2n, sym("val"), sym("gpr"), 2n]
                ],
                0n,
                0n,
                [sym("entry-copy"), 0n, 0n],
                [sym("calls")]
              ]
              : [
                sym("tier2-v1"),
                [sym("sig"), [sym("params"), sym("val"), sym("val")], [sym("rets"), sym("val")], sym("legacy")],
                [sym("layout"), [0n, sym("val"), sym("gpr"), 0n], [1n, sym("val"), sym("gpr"), 1n]],
                0n,
                0n,
                [sym("entry-copy"), 0n, 0n],
                [sym("calls")]
              ]
          )
        ]
      ]
    ]
  ];
}

/** Build an AIR-bound `-v2` dump testing `orr-r 0 23 24` before in-place `(and-bm 0 0 0 2)` refines both `x23` and `x24`. */
// local
/** @param {string} fname @returns {readonly unknown[]} */
function xavA64GfpCspInplaceOrrDump(fname) {
  const minss = [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 64n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("stp-off"), 24n, 23n, 29n, -6n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 20n, 1n],
    [sym("mov-rr"), 21n, 2n],
    [sym("mov-rr"), 23n, 0n],
    [sym("mov-rr"), 24n, 1n],
    [sym("orr-r"), 0n, 23n, 24n],
    [sym("and-bm"), 0n, 0n, 0n, 2n],
    [sym("cbnz"), 0n, ".Lno"],
    [sym("mov-rr"), 0n, 21n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("add-r"), 0n, 23n, 24n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldp-off"), 24n, 23n, 29n, -6n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), ".Lno"],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldp-off"), 24n, 23n, 29n, -6n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-gfp-iorr",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("n"), sym("val")], [sym("m"), sym("val")], [sym("a"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("n"), sym("val")], [sym("m"), sym("val")], [sym("a"), sym("val")]],
          [sym("="), [sym("b0"), sym("i64")], [sym("l.val.bits"), sym("n")]],
          [sym("="), [sym("b1"), sym("i64")], [sym("l.val.bits"), sym("m")]],
          [sym("="), [sym("o0"), sym("i64")], [sym("l.or"), sym("b0"), sym("b1")]],
          [sym("="), [sym("t0"), sym("i64")], [sym("l.and"), sym("o0"), [sym("i"), 7n]]],
          [sym("="), [sym("c0"), sym("b1")], [sym("l.eq"), sym("t0"), [sym("i"), 0n]]],
          [sym("br"), sym("c0"), sym("ok"), sym("no")]
        ],
        [
          sym("block"),
          sym("ok"),
          null,
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
          ],
          [sym("="), [sym("nb"), sym("i64")], [sym("l.val.bits"), sym("n")]],
          [sym("="), [sym("mb"), sym("i64")], [sym("l.val.bits"), sym("m")]],
          [sym("="), [sym("s0"), sym("i64")], [sym("l.add"), sym("nb"), sym("mb")]],
          [sym("="), [sym("v"), sym("val")], [sym("l.fix.word"), sym("s0")], [sym("attr"), sym("tag0"), true]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("block"),
          sym("no"),
          null,
          [sym("="), [sym("z"), sym("val")], [sym("h.const"), null]],
          [sym("ret"), sym("z")]
        ]
      ]
    ],
    [
      [
        fname,
        3n,
        80n,
        true,
        minss,
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            3n,
            6n,
            [
              sym("imap"),
              [sym("fn"), fname],
              [0n, 0n, sym("main"), 11n, 12n],
              [0n, 1n, sym("main"), 12n, 13n],
              [0n, 2n, sym("main"), 13n, 14n],
              [0n, 3n, sym("main"), 14n, 15n],
              [0n, 4n, sym("main"), 15n, 15n],
              [0n, 5n, sym("main"), 15n, 16n],
              [1n, 0n, sym("main"), 16n, 19n],
              [1n, 1n, sym("main"), 19n, 19n],
              [1n, 2n, sym("main"), 19n, 19n],
              [1n, 3n, sym("main"), 19n, 20n],
              [1n, 4n, sym("main"), 20n, 20n],
              [1n, 5n, sym("main"), 20n, 26n],
              [2n, 0n, sym("main"), 26n, 28n],
              [2n, 1n, sym("main"), 28n, 34n]
            ],
            [
              sym("def"),
              ["n", [[sym("main"), -2n, 0n]], "x19"],
              ["m", [[sym("main"), -2n, 0n]], "x20"],
              ["a", [[sym("main"), -2n, 0n]], "x21"],
              ["b0", [[sym("main"), 11n, 0n]], "x23"],
              ["b1", [[sym("main"), 12n, 0n]], "x24"],
              ["nb", [[sym("main"), -1n, 0n]], "=n"],
              ["mb", [[sym("main"), -1n, 0n]], "=m"]
            ],
            [sym("use")],
            [sym("calls"), [18n, [sym("air"), 1n, 0n, sym("main")], 1n]]
          ],
          [sym("air-fn"), fname],
          [
            sym("tier2-v1"),
            [
              sym("sig"),
              [sym("params"), sym("val"), sym("val"), sym("val")],
              [sym("rets"), sym("val")],
              sym("legacy")
            ],
            [
              sym("layout"),
              [0n, sym("val"), sym("gpr"), 0n],
              [1n, sym("val"), sym("gpr"), 1n],
              [2n, sym("val"), sym("gpr"), 2n]
            ],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Build a 2-fn MIR+AIR dump pinning MIR return-mask soundness (`mode`: `'ext-b`, `'nonjt-br`, `'tc-and`, `'csel-pos`,
 * `'csel-neg`, `'cal-lie-hconst`, `'cal-lie-lfw`, `'nilfix-pos`, `'nilfix-neg`, `'pred0-pos`, `'pred0-neg`).
 */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64MirRetmaskDump(fname, mode) {
  const cnm = (fname + "_cal");
  const snm = (fname + "_sib");
  const hasSib = al_eq(mode, sym("tc-and"));
  const cins = (al_eq(mode, sym("ext-b")) ? [[sym("lbl"), cnm], [sym("mov-rr"), 1n, 0n], [sym("b"), "rt_b_cons"]] : (al_eq(mode, sym("nonjt-br")) ? [
    [sym("lbl"), cnm],
    [sym("cbz"), 0n, ".L0"],
    [sym("br"), 10n],
    [sym("lbl"), ".L0"],
    [sym("movz"), 0n, 8n, 0n],
    [sym("ret")]
  ] : (al_eq(mode, sym("tc-and")) ? [
    [sym("lbl"), cnm],
    [sym("cbz"), 0n, ".L0"],
    [sym("b"), snm],
    [sym("lbl"), ".L0"],
    [sym("movz"), 0n, 8n, 0n],
    [sym("ret")]
  ] : (al_eq(mode, sym("csel-pos")) ? [
    [sym("lbl"), cnm],
    [sym("movz"), 1n, 8n, 0n],
    [sym("tst-bm"), 0n, 0n, 2n],
    [sym("csel"), 0n, 0n, 1n, "eq"],
    [sym("ret")]
  ] : (al_eq(mode, sym("csel-neg")) ? [
    [sym("lbl"), cnm],
    [sym("movz"), 1n, 8n, 0n],
    [sym("tst-bm"), 0n, 0n, 2n],
    [sym("csel"), 0n, 1n, 0n, "eq"],
    [sym("ret")]
  ] : ((al_eq(mode, sym("cal-lie-hconst")) || al_eq(mode, sym("cal-lie-lfw"))) ? [[sym("lbl"), cnm], [sym("ret")]] : ((al_eq(mode, sym("nilfix-pos")) || al_eq(mode, sym("nilfix-neg"))) ? [
    [sym("lbl"), cnm],
    [sym("cbz"), 0n, ".L0"],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ret")],
    [sym("lbl"), ".L0"],
    [sym("movz"), 0n, 8n, 0n],
    [sym("ret")]
  ] : (al_eq(mode, sym("pred0-pos")) ? [
    [sym("lbl"), cnm],
    [sym("tst-bm"), 0n, 0n, 2n],
    [sym("bcond"), "ne", ".Lno"],
    [sym("movz"), 0n, 16n, 0n],
    [sym("ret")],
    [sym("lbl"), ".Lno"],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ret")]
  ] : (al_eq(mode, sym("pred0-kill-135")) ? [
    [sym("lbl"), cnm],
    [sym("movz"), 0n, 8n, 0n],
    [sym("tst-bm"), 0n, 0n, 2n],
    [sym("bcond"), "ne", ".Lno"],
    [sym("movz"), 0n, 16n, 0n],
    [sym("ret")],
    [sym("lbl"), ".Lno"],
    [sym("movz"), 0n, 7n, 0n],
    [sym("ret")]
  ] : (al_eq(mode, sym("pred0-kill-139")) ? [
    [sym("lbl"), cnm],
    [sym("and-bm"), 1n, 0n, 0n, 2n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("cmp-i"), 1n, 0n],
    [sym("movz"), 2n, 7n, 0n],
    [sym("movz"), 3n, 15n, 0n],
    [sym("csel"), 0n, 3n, 2n, "eq"],
    [sym("ret")]
  ] : [
    [sym("lbl"), cnm],
    [sym("tst-bm"), 0n, 0n, 2n],
    [sym("bcond"), "ne", ".Lno"],
    [sym("movz"), 0n, 16n, 0n],
    [sym("ret")],
    [sym("lbl"), ".Lno"],
    [sym("movz"), 0n, 16n, 0n],
    [sym("ret")]
  ]))))))))));
  const cair = (al_eq(mode, sym("cal-lie-hconst")) ? [
    sym("func"),
    stringToSymbol(cnm),
    [[sym("a"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs")],
    [
      sym("block"),
      sym("entry"),
      [[sym("a"), sym("val")]],
      [sym("="), [sym("k"), sym("val")], [sym("h.const"), [sym("i"), 5n]]],
      [sym("ret"), sym("k")]
    ]
  ] : (al_eq(mode, sym("cal-lie-lfw")) ? [
    sym("func"),
    stringToSymbol(cnm),
    [[sym("a"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs")],
    [
      sym("block"),
      sym("entry"),
      [[sym("a"), sym("val")]],
      [sym("="), [sym("b"), sym("i64")], [sym("l.val.bits"), sym("a")]],
      [sym("="), [sym("v"), sym("val")], [sym("l.fix.word"), sym("b")], [sym("attr"), sym("tag0"), true]],
      [sym("ret"), sym("v")]
    ]
  ] : [
    sym("func"),
    stringToSymbol(cnm),
    [[sym("a"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs")],
    [sym("block"), sym("entry"), [[sym("a"), sym("val")]], [sym("ret"), sym("a")]]
  ]));
  const sair = (
    al_truthy(hasSib)
      ? [
        [
          sym("func"),
          stringToSymbol(snm),
          [[sym("a"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs")],
          [sym("block"), sym("entry"), [[sym("a"), sym("val")]], [sym("ret"), sym("a")]]
        ]
      ]
      : null
  );
  const smir = (al_truthy(hasSib) ? [[snm, 0n, 16n, true, [[sym("lbl"), snm], [sym("ret")]]]] : null);
  const minss = (al_eq(mode, sym("nilfix-pos")) ? [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("bl"), cnm],
    [sym("cmp-i"), 0n, 7n],
    [sym("bcond"), "eq", ".Lskip"],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("lbl"), ".Lskip"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : (al_truthy(member(mode, [sym("pred0-pos"), sym("pred0-neg"), sym("pred0-kill-135"), sym("pred0-kill-139")])) ? [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 21n, 0n],
    [sym("bl"), cnm],
    [sym("cmp-i"), 0n, 7n],
    [sym("bcond"), "eq", ".Lskip"],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("lbl"), ".Lskip"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("bl"), cnm],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ]));
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-mir-rm",
    null,
    append(
      [sym("air-module"), sym("m"), cair],
      sair,
      [
        [
          sym("func"),
          stringToSymbol(fname),
          [[sym("a"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs")],
          [
            sym("block"),
            sym("entry"),
            [[sym("a"), sym("val")]],
            [sym("="), [sym("r0"), sym("val")], [sym("call"), [sym("sym"), stringToSymbol(cnm)], sym("a")]],
            [
              sym("="),
              [sym("k"), sym("val")],
              [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("r0")]
            ],
            [sym("ret"), sym("k")]
          ]
        ]
      ]
    ),
    append([[cnm, 0n, 16n, true, cins]], smir, [[fname, 3n, 48n, true, minss]])
  ];
}

/**
 * Build a MIR+AIR dump pinning MIR-verified formal `(fix)` parameter & TCB extra-arg GFP soundness (`mode`: `'pos`,
 * `'heap-caller`, `'exported`, `'ataken`, `'entry-backedge`, `'unrooted-cycle`, `'tc-call-kill`, `'tc-store-kill`, `'clofix-kill`).
 */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64MirApfixDump(fname, mode) {
  const cloMode = (al_eq(mode, sym("clofix-kill")) || al_eq(mode, sym("clofix-pos")));
  const cnm = (al_truthy(cloMode) ? ("xfn_lam_" + fname) : (fname + "_cal"));
  const bnm = (fname + "_b");
  const tcMode = (al_eq(mode, sym("tc-call-kill")) || al_eq(mode, sym("tc-store-kill")));
  const cycMode = al_eq(mode, sym("unrooted-cycle"));
  const cattrs = (al_eq(mode, sym("exported")) ? [sym("attrs"), sym("export")] : [sym("attrs")]);
  const cparams = (
    al_truthy(tcMode)
      ? [
        [sym("a0"), sym("val")],
        [sym("a1"), sym("val")],
        [sym("a2"), sym("val")],
        [sym("a3"), sym("val")],
        [sym("a4"), sym("val")],
        [sym("a5"), sym("val")],
        [sym("a6"), sym("val")],
        [sym("a7"), sym("val")],
        [sym("ex0"), sym("val"), [sym("fix")]]
      ]
      : [[sym("p"), sym("val"), [sym("fix")]]]
  );
  const cins = (al_truthy(tcMode) ? [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("ldr-x"), 21n, 28n, 512n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : (al_truthy(cloMode) ? [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("ldur-x"), 21n, 9n, 36n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : (al_eq(mode, sym("entry-backedge")) ? [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("cbz"), 0n, ".Ldone"],
    [sym("b"), cnm],
    [sym("lbl"), ".Ldone"],
    [sym("ret")]
  ] : (al_truthy(cycMode) ? [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("mov-rr"), 0n, 19n],
    [sym("bl"), bnm],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 21n, 0n],
    [sym("add-i"), 21n, 21n, 8n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 21n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ]))));
  const minss = (al_eq(mode, sym("tc-call-kill")) ? [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("movz"), 16n, 8n, 0n],
    [sym("str-x"), 16n, 28n, 512n],
    [sym("mov-rr"), 0n, 19n],
    [sym("mov-rr"), 1n, 19n],
    [sym("bl"), "rt_b_cons"],
    [sym("mov-rr"), 0n, 19n],
    [sym("bl"), cnm],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : (al_eq(mode, sym("tc-store-kill")) ? [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("movz"), 16n, 8n, 0n],
    [sym("str-x"), 16n, 28n, 512n],
    [sym("str-x"), 19n, 28n, 512n],
    [sym("mov-rr"), 0n, 19n],
    [sym("bl"), cnm],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : (al_truthy(cloMode) ? [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stp-off"), 16n, 16n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    [sym("adr-lbl"), 0n, cnm],
    [sym("movz"), 1n, 1n, 0n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("movz"), 3n, 0n, 0n],
    [sym("bl"), "rt_alloc_clo"],
    [sym("stur-x"), 0n, 29n, -24n],
    [sym("add-i"), 0n, 0n, 36n],
    [sym("movz"), 1n, 8n, 0n],
    [sym("bl"), "rt_rem_slot"],
    [sym("ldur-x"), 0n, 29n, -24n],
    (al_eq(mode, sym("clofix-kill")) ? [sym("stur-x"), 19n, 0n, 36n] : [sym("nop")]),
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : (al_truthy(cycMode) ? [
    [sym("lbl"), bnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 1n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("mov-rr"), 19n, 0n],
    [sym("bl"), cnm],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ] : [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("stp-off"), 21n, 20n, 29n, -4n],
    [sym("mov-rr"), 19n, 0n],
    (al_eq(mode, sym("heap-caller")) ? [sym("mov-rr"), 0n, 19n] : [sym("movz"), 0n, 40n, 0n]),
    (al_eq(mode, sym("ataken")) ? [sym("adr-lbl"), 10n, cnm] : [sym("nop")]),
    [sym("bl"), cnm],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ]))));
  const mnm = (al_truthy(cycMode) ? bnm : fname);
  const mparams = (al_truthy(cycMode) ? [[sym("p"), sym("val"), [sym("fix")]]] : [[sym("a"), sym("val")]]);
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-mir-ap",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(cnm),
        cparams,
        sym("->"),
        [sym("val")],
        cattrs,
        [
          sym("block"),
          sym("entry"),
          null,
          [sym("="), [sym("z"), sym("val")], [sym("h.const"), [sym("i"), 0n]]],
          [sym("ret"), sym("z")]
        ]
      ],
      [
        sym("func"),
        stringToSymbol(mnm),
        mparams,
        sym("->"),
        [sym("val")],
        (al_truthy(cycMode) ? [sym("attrs")] : [sym("attrs"), sym("export")]),
        [
          sym("block"),
          sym("entry"),
          null,
          [sym("="), [sym("z"), sym("val")], [sym("h.const"), [sym("i"), 0n]]],
          [sym("ret"), sym("z")]
        ]
      ]
    ],
    [
      [cnm, 3n, 48n, true, cins],
      [mnm, (al_truthy(cycMode) ? 1n : 3n), (al_truthy(cycMode) ? 32n : 48n), true, minss]
    ]
  ];
}

/**
 * Direct unit checks on `xav-a64-gc-mir-fix-mod` (non-JT `br` fail-closed `rpfix == 0`) and fail-closed
 * `xav-a64-csp-clob-flags-p` / `tmap[200]` kill across `adcs`, `cmn-r`, and unknown opcodes.
 */
// local
/** @returns {(string | null)} */
function xavA64MirFixUnitErr() {
  const d = xavA64MirRetmaskDump("xfn_mrm_u1", sym("nonjt-br"));
  const lmod = nth(3n, d);
  const mfns = nth(4n, d);
  const [_ap, rp, _cf] = xavA64GcMirFixMod(mfns, lmod, new Map(), xavRtStrictNoallocSet());
  const v0 = new Array(al_idx(68n)).fill(sym("unk"));
  const st0 = mapPut(mapPut(mapPut(v0, 1n, sym("gcok")), 3n, cons(sym("k"), 8n)), 67n, xavA64CspTmapEntry(0n, new Map()));
  const tm1 = xavA64CspStepTmap(st0, [sym("tst-bm"), 1n, 0n, 2n], 1n, null, new Map(), new Map());
  const st1 = mapPut(st0, 67n, tm1);
  const tmAdcs = xavA64CspStepTmap(st1, [sym("adcs"), 5n, 6n, 7n], 2n, null, new Map(), new Map());
  const tmCmnr = xavA64CspStepTmap(st1, [sym("cmn-r"), 5n, 6n], 2n, null, new Map(), new Map());
  const cx = [null, null, new Map(), null, null, null, new Map()];
  const rAdcs = al_at(xavA64CspStepCsel(mapPut(st1, 67n, tmAdcs), [sym("csel"), 2n, 1n, 3n, "eq"], 2n, cx), 2n);
  const rCmnr = al_at(xavA64CspStepCsel(mapPut(st1, 67n, tmCmnr), [sym("csel"), 2n, 1n, 3n, "eq"], 2n, cx), 2n);
  const omF = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), 131n, 1n), 138n, 1n), 140n, 1n), 147n, 1n), 148n, 1n), 640n, 1n), 850n, -16n), 863n, -16n);
  const gst0 = xavA64GcMk(0n, true, 0n, -1n, 0n, 0n, 0n, 0n, new Map(), new Map(), 0n, new Map(), 1n, -1n, 0n, omF);
  const om29 = mapPut(mapPut(mapPut(new Map(), 129n, 6n), 131n, 1n), 134n, (xavBit(29n) | xavBit(30n)));
  const b19 = xavBit(19n);
  const b29 = xavBit(29n);
  const b30 = xavBit(30n);
  const m3 = (b19 | (b29 | b30));
  const cs29 = mapPut(mapPut(mapPut(new Map(), 19n, 7n), 29n, 7n), 30n, 7n);
  const gst29 = xavA64GcMk(0n, true, 0n, -1n, b19, m3, m3, 0n, new Map(), cs29, 0n, new Map(), 0n, -2n, m3, om29);
  const [_o1, gstAdcs, _e1] = xavA64GcStepInst([sym("adcs"), 10n, 1n, 2n], gst0, 0n, new Map(), new Map(), new Map(), "u", 0n);
  const [_o2, gstCmnr, _e2] = xavA64GcStepInst([sym("cmn-r"), 10n, 1n], gst0, 0n, new Map(), new Map(), new Map(), "u", 0n);
  const [_o3, gstM29, _e3] = xavA64GcStepInst([sym("mov-rr"), 29n, 31n], gst29, 0n, new Map(), new Map(), new Map(), "u", 0n);
  const [_o4, gstLdp, _e4] = xavA64GcStepInst(
  [sym("ldp-post"), 29n, 30n, 31n, 2n],
  gst29,
  0n,
  new Map(),
  new Map(),
  new Map(),
  "u",
  0n
);
  if ((!(al_map_get_or(rp, "xfn_mrm_u1_cal", 0n) === 0n))) {
    return "mir-fix unit: non-JT br callee unexpectedly kept non-zero rpfix";
  } else if ((!(al_truthy(xavA64CspClobFlagsP(sym("adcs"))) &&
    al_truthy(xavA64CspClobFlagsP(sym("cmn-r"))) &&
    al_truthy(xavA64CspClobFlagsP(sym("unknown-future-op")))))) {
    return "csp flag-clobber unit: adcs/cmn-r/unknown op failed to clobber NZCV";
  } else if (((al_map_get_or(tm1, 200n, 0n) === 0n) ||
    (!(al_map_get_or(tmAdcs, 200n, 0n) === 0n)) ||
    (!(al_map_get_or(tmCmnr, 200n, 0n) === 0n)))) {
    return "csp flag-clobber unit: adcs or cmn-r failed to clear tmap[200]";
  } else if ((al_eq(rAdcs, sym("tag0")) || al_eq(rCmnr, sym("tag0")))) {
    return "csp flag-clobber unit: csel after adcs/cmn-r unexpectedly yielded tag0";
  } else if (((!(al_len(al_at(gstAdcs, 15n)) === 0n)) || (!(al_len(al_at(gstCmnr, 15n)) === 0n)))) {
    return "gc flag-clobber unit: adcs or cmn-r failed to kill all NZCV om keys";
  } else if (((!(al_len(al_at(gstM29, 9n)) === 2n)) ||
    (!(al_map_get_or(al_at(gstM29, 9n), 19n, 0n) === 7n)) ||
    (!(al_map_get_or(al_at(gstM29, 9n), 30n, 0n) === 7n)) ||
    (!(al_at(gstM29, 4n) === (b19 | b29))) ||
    (!(al_at(gstM29, 5n) === (b19 | b30))) ||
    (!(al_at(gstM29, 6n) === (b19 | b30))) ||
    (!(al_at(gstM29, 14n) === (b19 | b30))) ||
    (!(al_len(al_at(gstM29, 15n)) === 1n)) ||
    (!(al_map_get_or(al_at(gstM29, 15n), 134n, 0n) === b30)))) {
    return "gc mov-rr 29 31 unit: failed to update rr/nfx/am/pf/cs/om for x29 while preserving x19/x30";
  } else if (((!(al_len(al_at(gstLdp, 9n)) === 1n)) ||
    (!(al_map_get_or(al_at(gstLdp, 9n), 19n, 0n) === 7n)) ||
    (!(al_at(gstLdp, 4n) === m3)) ||
    (!(al_at(gstLdp, 5n) === b19)) ||
    (!(al_at(gstLdp, 6n) === b19)) ||
    (!(al_at(gstLdp, 14n) === b19)) ||
    (!(al_len(al_at(gstLdp, 15n)) === 0n)))) {
    return "gc ldp-post 29 30 31 unit: failed to update rr/nfx/am/pf/cs/om for x29/x30 while preserving x19";
  } else {
    return null;
  }
}

/**
 * Build an AIR-bound `-v2` A-CSP dump with `ngc = 2`, saving `x19` and `x23..x25`, running `body` (on `val` args
 * `x0..x4`) before `rt_b_cons` and a read of `x23` (pins copy-ID collision, `subs-i`/`subs-r`, `csel` `"ne"`, and `csel` `r2` copy-ID).
 */
/** @param {string} fname @param {readonly unknown[]} body @returns {readonly unknown[]} */
function xavA64CspR1574Dump(fname, body) {
  const l = xavListLen(body);
  const ci = al_wrap((12n + l));
  const ins = append(
    [
      [sym("lbl"), fname],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 48n],
      [sym("movz"), 16n, 2n, 0n],
      [sym("stp-off"), 19n, 16n, 29n, -2n],
      [sym("movz"), 16n, 7n, 0n],
      [sym("stur-x"), 16n, 29n, -24n],
      [sym("stp-off"), 24n, 23n, 29n, -5n],
      [sym("stur-x"), 25n, 29n, -48n]
    ],
    append(
      body,
      [
        [sym("movz"), 0n, 7n, 0n],
        [sym("movz"), 1n, 7n, 0n],
        [sym("bl"), "rt_b_cons"],
        [sym("mov-rr"), 0n, 23n],
        [sym("lbl"), ".Ldone"],
        [sym("ldur-x"), 25n, 29n, -48n],
        [sym("ldp-off"), 24n, 23n, 29n, -5n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]
    )
  );
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-csp-r1574",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(fname),
        [
          [sym("a"), sym("val")],
          [sym("b"), sym("val")],
          [sym("c"), sym("val")],
          [sym("d"), sym("val")],
          [sym("e"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [
            [sym("a"), sym("val")],
            [sym("b"), sym("val")],
            [sym("c"), sym("val")],
            [sym("d"), sym("val")],
            [sym("e"), sym("val")]
          ],
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
          ],
          [sym("ret"), sym("k")]
        ]
      ]
    ],
    [
      [
        fname,
        2n,
        80n,
        true,
        ins,
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            2n,
            7n,
            [
              sym("imap"),
              [sym("fn"), fname],
              [-1n, -1n, [sym("pro")], 1n, 10n],
              [0n, 0n, sym("main"), 10n, al_wrap((ci + 1n))],
              [0n, 1n, sym("main"), al_wrap((ci + 1n)), al_wrap((ci + 9n))]
            ],
            [
              sym("def"),
              ["a", [[sym("main"), -2n, 0n]], "x0"],
              ["b", [[sym("main"), -2n, 0n]], "x1"],
              ["c", [[sym("main"), -2n, 0n]], "x2"],
              ["d", [[sym("main"), -2n, 0n]], "x3"],
              ["e", [[sym("main"), -2n, 0n]], "x4"],
              ["k", [[sym("main"), ci, 0n]], "x0"]
            ],
            [sym("use")],
            [sym("calls"), [ci, [sym("air"), 0n, 0n, sym("main")], 1n]]
          ],
          [sym("air-fn"), fname],
          [
            sym("tier2-v1"),
            [
              sym("sig"),
              [sym("params"), sym("val"), sym("val"), sym("val"), sym("val"), sym("val")],
              [sym("rets"), sym("val")],
              sym("legacy")
            ],
            [
              sym("layout"),
              [0n, sym("val"), sym("gpr"), 0n],
              [1n, sym("val"), sym("gpr"), 1n],
              [2n, sym("val"), sym("gpr"), 2n],
              [3n, sym("val"), sym("gpr"), 3n],
              [4n, sym("val"), sym("gpr"), 4n]
            ],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Build a 2-fn `-v2` dump where `cnm` is MIR-verified to return fixnums in `(x0, x1)` (`rpfix = 3`), and `fname` runs
 * Build a 2-fn `-v2` MV-receive negative dump (`mode`: `'heap-csp`, `'heap-gc`, `'low-cnt-gc`, or `'nil-ubfm-csp`).
 */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64CspMvR2Dump(fname, mode) {
  const cnm = (fname + "_cal");
  const mvc = (al_eq(mode, sym("low-cnt-gc")) ? 1n : 2n);
  const cins = [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 1n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("movz"), 16n, mvc, 0n],
    [sym("str-x"), 16n, 28n, 216n],
    [sym("ldr-x"), 16n, 29n, 0n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const useNil = (al_eq(mode, sym("low-cnt-gc")) || al_eq(mode, sym("nil-ubfm-csp")));
  const minss = append(
    [
      [sym("lbl"), fname],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 48n],
      [sym("movz"), 16n, 2n, 0n],
      [sym("stp-off"), 19n, 16n, 29n, -2n],
      [sym("movz"), 16n, 7n, 0n],
      [sym("stur-x"), 16n, 29n, -24n],
      [sym("stur-x"), 23n, 29n, -32n],
      [sym("mov-rr"), 19n, 0n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("bl"), cnm],
      [sym("ldp-off"), 17n, 16n, 28n, 27n],
      [sym("cmp-r"), 16n, 29n],
      [sym("movz"), 16n, 7n, 0n],
      [sym("ccmp-i"), 17n, 1n, 4n, "eq"],
      (al_truthy(useNil) ? [sym("csel"), 1n, 1n, 16n, "gt"] : [sym("csel"), 1n, 1n, 19n, "gt"]),
      [sym("str-x"), 31n, 28n, 224n]
    ],
    ((al_eq(mode, sym("heap-gc")) || al_eq(mode, sym("low-cnt-gc"))) ? [[sym("add-i"), 19n, 1n, 8n]] : (al_eq(mode, sym("nil-ubfm-csp")) ? [[sym("ubfm"), 23n, 1n, 63n, 62n]] : [[sym("mov-rr"), 23n, 1n]])),
    [
      [sym("movz"), 0n, 7n, 0n],
      [sym("movz"), 1n, 7n, 0n],
      [sym("bl"), "rt_b_cons"],
      [sym("mov-rr"), 0n, 23n],
      [sym("ldur-x"), 23n, 29n, -32n],
      [sym("ldur-x"), 19n, 29n, -16n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("ret")]
    ]
  );
  const gcOnly = (al_eq(mode, sym("heap-gc")) || al_eq(mode, sym("low-cnt-gc")));
  return [
    (al_truthy(gcOnly) ? sym("xa-air-a64-mir-dump") : sym("xa-air-a64-mir-dump-v2")),
    "a64-csp-mv-r2",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(cnm),
        [[sym("a"), sym("val")]],
        sym("->"),
        [sym("val"), sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")]],
          [sym("="), [sym("z"), sym("val")], [sym("h.const"), [sym("i"), 0n]]],
          [sym("ret"), sym("z"), sym("z")]
        ]
      ],
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("a"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")]],
          [
            sym("="),
            [[sym("r0"), sym("val")], [sym("r1"), sym("val")]],
            [sym("call"), [sym("sym"), stringToSymbol(cnm)], sym("a")]
          ],
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("r0"), sym("r0")]
          ],
          [sym("ret"), sym("r1")]
        ]
      ]
    ],
    (
      al_truthy(gcOnly)
        ? [[cnm, 1n, 32n, true, cins], [fname, 2n, 80n, true, minss]]
        : [
          [
            cnm,
            1n,
            32n,
            true,
            cins,
            null,
            [
              sym("ev"),
              1n,
              [
                sym("csp-v1"),
                1n,
                5n,
                [
                  sym("imap"),
                  [sym("fn"), cnm],
                  [-1n, -1n, [sym("pro")], 1n, 6n],
                  [0n, 0n, sym("main"), 6n, 7n],
                  [0n, 1n, sym("main"), 7n, 16n]
                ],
                [sym("def")],
                [sym("use")],
                [sym("calls")]
              ],
              [sym("air-fn"), cnm],
              [
                sym("tier2-v1"),
                [sym("sig"), [sym("params"), sym("val")], [sym("rets"), sym("val"), sym("val")], sym("legacy")],
                [sym("layout"), [0n, sym("val"), sym("gpr"), 0n]],
                0n,
                0n,
                [sym("entry-copy"), 0n, 0n],
                [sym("calls")]
              ]
            ]
          ],
          [
            fname,
            2n,
            80n,
            true,
            minss,
            null,
            [
              sym("ev"),
              1n,
              [
                sym("csp-v1"),
                2n,
                7n,
                [
                  sym("imap"),
                  [sym("fn"), fname],
                  [-1n, -1n, [sym("pro")], 1n, 9n],
                  [0n, 0n, sym("main"), 9n, 18n],
                  [0n, 1n, sym("main"), 18n, 22n],
                  [0n, 2n, sym("main"), 22n, 28n]
                ],
                [
                  sym("def"),
                  ["a", [[sym("main"), -2n, 0n]], "x0"],
                  ["r0", [[sym("main"), 11n, 0n]], "x0"],
                  ["r1", [[sym("main"), 16n, 1n]], "x1"],
                  ["k", [[sym("main"), 21n, 0n]], "x0"]
                ],
                [sym("use")],
                [
                  sym("calls"),
                  [11n, [sym("air"), 0n, 0n, sym("main")], 0n],
                  [21n, [sym("air"), 0n, 1n, sym("main")], 1n]
                ]
              ],
              [sym("air-fn"), fname],
              [
                sym("tier2-v1"),
                [sym("sig"), [sym("params"), sym("val")], [sym("rets"), sym("val")], sym("legacy")],
                [sym("layout"), [0n, sym("val"), sym("gpr"), 0n]],
                0n,
                0n,
                [sym("entry-copy"), 0n, 0n],
                [sym("calls")]
              ]
            ]
          ]
        ]
    )
  ];
}

/** Build a framed AArch64 GC-R14 dump proving `om[138]` (`cmp-i 0 7`) is killed by `mid` (`mov-rr 0 1`, `adds-i`, `adcs`, etc.) before `bcond eq`. */
// local
/** @param {string} fname @param {readonly unknown[]} mid @returns {readonly unknown[]} */
function xavA64GcOm138Dump(fname, mid) {
  const ins = [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 2n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -24n],
    [sym("cmp-i"), 0n, 7n],
    mid,
    [sym("bcond"), "eq", ".Leq"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("b"), ".Lend"],
    [sym("lbl"), ".Leq"],
    [sym("cmp-i"), 0n, 7n],
    [sym("bcond"), "eq", ".Lend"],
    [sym("add-i"), 19n, 0n, 8n],
    [sym("movz"), 0n, 7n, 0n],
    [sym("movz"), 1n, 7n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("lbl"), ".Lend"],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-test",
    null,
    null,
    [[fname, 2n, 80n, true, ins, null, xavA64CspTEv(ins)]]
  ];
}

/** Build a framed AArch64 GC-R14 MV-receive dump testing `ldp-post 29 30 31 2` killing `om[129]`/`om[131]` before `cmp-r 16 29; ccmp-i; csel`. */
// local
/** @param {string} fname @returns {readonly unknown[]} */
function xavA64GcMvX29Dump(fname) {
  const cnm = (fname + "_cal");
  const cins = [
    [sym("lbl"), cnm],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 1n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("movz"), 16n, 2n, 0n],
    [sym("str-x"), 16n, 28n, 216n],
    [sym("ldr-x"), 16n, 29n, 0n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const minss = [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 2n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -24n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("bl"), cnm],
    [sym("ldp-off"), 17n, 16n, 28n, 27n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("cmp-r"), 16n, 29n],
    [sym("movz"), 15n, 7n, 0n],
    [sym("ccmp-i"), 17n, 1n, 4n, "eq"],
    [sym("csel"), 1n, 1n, 15n, "gt"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 2n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -24n],
    [sym("add-i"), 19n, 1n, 8n],
    [sym("movz"), 0n, 7n, 0n],
    [sym("movz"), 1n, 7n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-gc-mv-x29",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(cnm),
        [[sym("a"), sym("val")]],
        sym("->"),
        [sym("val"), sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")]],
          [sym("="), [sym("z"), sym("val")], [sym("h.const"), [sym("i"), 0n]]],
          [sym("ret"), sym("z"), sym("z")]
        ]
      ],
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("a"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")]],
          [
            sym("="),
            [[sym("r0"), sym("val")], [sym("r1"), sym("val")]],
            [sym("call"), [sym("sym"), stringToSymbol(cnm)], sym("a")]
          ],
          [
            sym("="),
            [sym("k"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("r0"), sym("r0")]
          ],
          [sym("ret"), sym("r1")]
        ]
      ]
    ],
    [[cnm, 1n, 32n, true, cins], [fname, 2n, 80n, true, minss]]
  ];
}

/** Build a framed AArch64 GC-R14 dump calling `rt_w1d_u64_to_val` with `x0` loaded via `(movz 0 imm sh)`, then adding 8 into GC slot `[x29-24]`. */
// local
/** @param {string} fname @param {bigint} imm @param {bigint} sh @returns {readonly unknown[]} */
function xavA64GcU60Dump(fname, imm, sh) {
  const ins = [
    [sym("lbl"), fname],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 2n, 0n],
    [sym("stp-off"), 19n, 16n, 29n, -2n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -24n],
    [sym("movz"), 0n, imm, sh],
    [sym("bl"), "rt_w1d_u64_to_val"],
    [sym("add-i"), 0n, 0n, 8n],
    [sym("stur-x"), 0n, 29n, -24n],
    [sym("movz"), 0n, 7n, 0n],
    [sym("movz"), 1n, 7n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-test",
    null,
    null,
    [[fname, 2n, 80n, true, ins, null, xavA64CspTEv(ins)]]
  ];
}

/**
 * Positive AArch64 fixtures for `l.select` + entry-guard GFP fixnum returns, PWF wrapper, in-place `and-bm` A-CSP,
 * and pure-MIR verified return-mask / formal-param / `csel` / `nil|fix` / `pred0-fix` / `u60` controls.
 */
/** @returns {readonly unknown[]} */
function xavA64PosGfpGuardCases() {
  return [
    ["a64-pos-gc-lsel-fixret", null, xavA64GfpGcLselDump("xfn_gfp_ls_p", sym("pos"))],
    ["a64-pos-gc-entry-guard-fixret", null, xavA64GfpGcGuardDump("xfn_gfp_gr_p", sym("pos"))],
    ["a64-pos-csp-ptw-guard", null, xavA64GfpCspPtwDump("xfn_gfp_ptw_p", sym("pos"))],
    ["a64-pos-csp-inplace-andbm", null, xavA64GfpCspInplaceDump("xfn_gfp_in_p", sym("pos"))],
    ["a64-pos-csp-inplace-orr", null, xavA64GfpCspInplaceOrrDump("xfn_gfp_io_p")],
    ["a64-pos-mir-csel-eq-pol", null, xavA64MirRetmaskDump("xfn_mrm_p1", sym("csel-pos"))],
    ["a64-pos-mir-nilfix-guarded", null, xavA64MirRetmaskDump("xfn_mrm_p2", sym("nilfix-pos"))],
    ["a64-pos-mir-pred0-guarded", null, xavA64MirRetmaskDump("xfn_mrm_p3", sym("pred0-pos"))],
    ["a64-pos-mir-apfix-verified", null, xavA64MirApfixDump("xfn_map_p1", sym("pos"))],
    ["a64-pos-mir-clofix-verified", null, xavA64MirApfixDump("xfn_map_p2", sym("clofix-pos"))],
    ["a64-pos-gc-u60-rt-u64-to-val", null, xavA64GcU60Dump("xfn_u60_p1", 4095n, 3n)]
  ];
}

/**
 * Negative AArch64 fixtures for non-fixnum `l.select` arms, non-trap/handler/wrong-polarity/mask/const guards,
 * GC/safepoint-attr in PWF wrapper, safepoint before PTW guard, clobbered/inverted/ldur-lie/wrong-mask in-place `tmap`,
 * return-mask fail-closed paths (external `b`, non-JT `br`, tail-call AND, `csel` polarity, AIR lies, `nil|fix`/`pred0`),
 * formal-param GFP roots/back-edges/cycles/TC-slot kills/closure store kills, and `x16` live across `.Ltm_*`.
 */
/** @returns {readonly unknown[]} */
function xavA64NegGfpGuardCases() {
  return [
    [
      "a64-neg-gc-lsel-param-arm",
      null,
      xavA64GfpGcLselDump("xfn_gfp_ls_n1", sym("neg-param")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-lsel-nil-arm",
      null,
      xavA64GfpGcLselDump("xfn_gfp_ls_n2", sym("neg-nil")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-guard-notrap",
      null,
      xavA64GfpGcGuardDump("xfn_gfp_gr_n1", sym("neg-notrap")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-guard-handler",
      null,
      xavA64GfpGcGuardDump("xfn_gfp_gr_n2", sym("neg-hdl")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-guard-polarity",
      null,
      xavA64GfpGcGuardDump("xfn_gfp_gr_n3", sym("neg-pol")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-guard-const2",
      null,
      xavA64GfpGcGuardDump("xfn_gfp_gr_n4", sym("neg-k2")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-guard-mask3",
      null,
      xavA64GfpGcGuardDump("xfn_gfp_gr_n5", sym("neg-m3")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-csp-ptw-gc-wrap",
      null,
      xavA64GfpCspPtwDump("xfn_gfp_ptw_n1", sym("neg-gc-wrap")),
      "val p live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-csp-ptw-nogc-sp-attr",
      null,
      xavA64GfpCspPtwDump("xfn_gfp_ptw_n2", sym("neg-nogc-sp-attr")),
      "val p live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-csp-ptw-sp-before-guard",
      null,
      xavA64GfpCspPtwDump("xfn_gfp_ptw_n3", sym("neg-sp-before-guard")),
      "val p live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-csp-ptw-const2",
      null,
      xavA64GfpCspPtwDump("xfn_gfp_ptw_n4", sym("neg-k2")),
      "val p live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-csp-ptw-mask3",
      null,
      xavA64GfpCspPtwDump("xfn_gfp_ptw_n5", sym("neg-m3")),
      "val p live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-csp-ptw-polarity",
      null,
      xavA64GfpCspPtwDump("xfn_gfp_ptw_n6", sym("neg-pol")),
      "val p live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-csp-inplace-clob",
      null,
      xavA64GfpCspInplaceDump("xfn_gfp_in_n1", sym("neg-clob")),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-csp-inplace-pol",
      null,
      xavA64GfpCspInplaceDump("xfn_gfp_in_n2", sym("neg-pol")),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-csp-inplace-ldur-lie",
      null,
      xavA64GfpCspInplaceDump("xfn_gfp_in_n3", sym("neg-ldur-lie")),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-csp-tmap-cmp0-mask3",
      null,
      xavA64GfpCspInplaceDump("xfn_gfp_in_n4", sym("neg-cmp0-m3")),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-csp-tmap-tst-mask3",
      null,
      xavA64GfpCspInplaceDump("xfn_gfp_in_n5", sym("neg-tst-m3")),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-mir-retmask-ext-b",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n1", sym("ext-b")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-retmask-nonjt-br",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n2", sym("nonjt-br")),
      "unvalidated indirect branch br x10"
    ],
    [
      "a64-neg-mir-retmask-tc-and",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n3", sym("tc-and")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-csel-polarity",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n4", sym("csel-neg")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-cal-lie-hconst",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n5", sym("cal-lie-hconst")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-cal-lie-lfixword",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n6", sym("cal-lie-lfw")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-nilfix-untested",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n7", sym("nilfix-neg")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-pred0-false-arm",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n8", sym("pred0-neg")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-apfix-heap-caller",
      null,
      xavA64MirApfixDump("xfn_map_n1", sym("heap-caller")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-apfix-exported-root",
      null,
      xavA64MirApfixDump("xfn_map_n2", sym("exported")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-apfix-ataken",
      null,
      xavA64MirApfixDump("xfn_map_n3", sym("ataken")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-apfix-entry-backedge",
      null,
      xavA64MirApfixDump("xfn_map_n4", sym("entry-backedge")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-apfix-unrooted-cycle",
      null,
      xavA64MirApfixDump("xfn_map_n5", sym("unrooted-cycle")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-tcslot-call-kill",
      null,
      xavA64MirApfixDump("xfn_map_n6", sym("tc-call-kill")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-tcslot-store-kill",
      null,
      xavA64MirApfixDump("xfn_map_n7", sym("tc-store-kill")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mir-clofix-store-kill",
      null,
      xavA64MirApfixDump("xfn_map_n8", sym("clofix-kill")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-mv-epi-x16-lbl",
      null,
      (() => {
        const ins = [
          [sym("lbl"), "xfn_gfp_mv16"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 16n],
          [sym("movz"), 16n, 1n, 0n],
          [sym("stp-off"), 19n, 16n, 29n, -2n],
          [sym("movz"), 16n, 2n, 0n],
          [sym("cbz"), 0n, ".Ltm_bad"],
          [sym("movz"), 0n, 8n, 0n],
          [sym("lbl"), ".Ltm_bad"],
          [sym("str-x"), 16n, 28n, 216n],
          [sym("ldr-x"), 16n, 29n, 0n],
          [sym("str-x"), 16n, 28n, 224n],
          [sym("ldur-x"), 19n, 29n, -16n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ];
        return [
          sym("xa-air-a64-mir-dump-v2"),
          "a64-gfp-mv16",
          null,
          [
            sym("air-module"),
            sym("m"),
            [
              sym("func"),
              sym("xfn_gfp_mv16"),
              [[sym("x"), sym("val")], [sym("y"), sym("val")]],
              sym("->"),
              [sym("val"), sym("val")],
              [sym("attrs")],
              [
                sym("block"),
                sym("entry"),
                [[sym("x"), sym("val")], [sym("y"), sym("val")]],
                [sym("="), [sym("b0"), sym("i64")], [sym("l.val.bits"), sym("x")]],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.eq"), sym("b0"), [sym("i"), 0n]]],
                [sym("br"), sym("c0"), sym("b1"), sym("b2")]
              ],
              [
                sym("block"),
                sym("b2"),
                null,
                [sym("="), [sym("k"), sym("val")], [sym("h.const"), [sym("i"), 1n]], [sym("facts"), sym("fix")]],
                [sym("ret"), sym("k"), sym("y")]
              ],
              [sym("block"), sym("b1"), null, [sym("ret"), sym("x"), sym("y")]]
            ]
          ],
          [
            [
              "xfn_gfp_mv16",
              1n,
              32n,
              true,
              ins,
              null,
              [
                sym("ev"),
                1n,
                [
                  sym("csp-v1"),
                  1n,
                  5n,
                  [
                    sym("imap"),
                    [sym("fn"), "xfn_gfp_mv16"],
                    [0n, 0n, sym("main"), 6n, 7n],
                    [0n, 1n, sym("main"), 7n, 7n],
                    [0n, 2n, sym("main"), 7n, 8n],
                    [1n, 0n, sym("main"), 8n, 9n],
                    [1n, 1n, sym("main"), 9n, 9n],
                    [2n, 0n, sym("main"), 9n, 17n]
                  ],
                  [sym("def"), ["x", [[sym("main"), -2n, 0n]], "x0"], ["y", [[sym("main"), -2n, 0n]], "x1"]],
                  [sym("use")],
                  [sym("calls")]
                ],
                [sym("air-fn"), "xfn_gfp_mv16"],
                [
                  sym("tier2-v1"),
                  [
                    sym("sig"),
                    [sym("params"), sym("val"), sym("val")],
                    [sym("rets"), sym("val"), sym("val")],
                    sym("legacy")
                  ],
                  [sym("layout"), [0n, sym("val"), sym("gpr"), 0n], [1n, sym("val"), sym("gpr"), 1n]],
                  0n,
                  0n,
                  [sym("entry-copy"), 0n, 0n],
                  [sym("calls")]
                ]
              ]
            ]
          ]
        ];
      })(),
      "x16 read after a call clobbered it"
    ],
    [
      "a64-csp-neg-mv-csel-heap-r2",
      null,
      xavA64CspMvR2Dump("xfn_mvr2_n1", sym("heap-csp")),
      "val r1 live across a cold safepoint is in no root register or GC slot"
    ],
    [
      "a64-neg-gc-mv-csel-heap-r2",
      null,
      xavA64CspMvR2Dump("xfn_mvr2_n2", sym("heap-gc")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ],
    [
      "a64-neg-gc-mv-csel-unproven-count",
      null,
      xavA64CspMvR2Dump("xfn_mvr2_n3", sym("low-cnt-gc")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ],
    [
      "a64-csp-neg-mv-csel-nil-ubfm",
      null,
      xavA64CspMvR2Dump("xfn_mvr2_n4", sym("nil-ubfm-csp")),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-andbm-ptr-src",
      null,
      xavA64CspR1574Dump("xfn_abptr_n1", [[sym("mov-rr"), 19n, 0n], [sym("and-bm"), 23n, 19n, 61n, 60n]]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-andrlsl-ptr-src",
      null,
      xavA64CspR1574Dump("xfn_arlptr_n1", [[sym("mov-rr"), 19n, 0n], [sym("and-r-lsl"), 23n, 19n, 1n, 3n]]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-ubfm-ptr-src",
      null,
      xavA64CspR1574Dump("xfn_ubptr_n1", [[sym("mov-rr"), 19n, 0n], [sym("ubfm"), 23n, 19n, 61n, 60n]]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-addsr-clobs-flags",
      null,
      xavA64CspR1574Dump("xfn_addsr_n1", [
        [sym("mov-rr"), 23n, 0n],
        [sym("tst-bm"), 23n, 0n, 2n],
        [sym("adds-r"), 10n, 1n, 2n],
        [sym("movz"), 11n, 8n, 0n],
        [sym("csel"), 23n, 23n, 11n, "eq"]
      ]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-gc-om138-x0-overwrite",
      null,
      xavA64GcOm138Dump("xfn_om138_n1", [sym("mov-rr"), 0n, 1n]),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ],
    [
      "a64-neg-gc-addsi-clobs-om138",
      null,
      xavA64GcOm138Dump("xfn_om138_n2", [sym("adds-i"), 10n, 1n, 0n]),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ],
    [
      "a64-neg-gc-addsr-clobs-om138",
      null,
      xavA64GcOm138Dump("xfn_om138_n3", [sym("adds-r"), 10n, 1n, 2n]),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ],
    [
      "a64-neg-gc-mv-csel-x29-epilogue",
      null,
      xavA64GcMvX29Dump("xfn_mvx29_n1"),
      "R1 violation: raw unboxed value in callee-saved GC root reg x19"
    ],
    [
      "a64-neg-gc-pred0-kill-om135",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n9", sym("pred0-kill-135")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-neg-gc-pred0-kill-om139",
      null,
      xavA64MirRetmaskDump("xfn_mrm_n10", sym("pred0-kill-139")),
      "R1 violation: raw unboxed value in callee-saved GC root reg x21"
    ],
    [
      "a64-csp-neg-subsi-clobs-flags",
      null,
      xavA64CspR1574Dump("xfn_subsi_n1", [
        [sym("mov-rr"), 23n, 0n],
        [sym("tst-bm"), 23n, 0n, 2n],
        [sym("subs-i"), 10n, 1n, 8n],
        [sym("movz"), 11n, 8n, 0n],
        [sym("csel"), 23n, 23n, 11n, "eq"]
      ]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-subsr-clobs-flags",
      null,
      xavA64CspR1574Dump("xfn_subsr_n1", [
        [sym("mov-rr"), 23n, 0n],
        [sym("tst-bm"), 23n, 0n, 2n],
        [sym("subs-r"), 10n, 1n, 2n],
        [sym("movz"), 11n, 8n, 0n],
        [sym("csel"), 23n, 23n, 11n, "eq"]
      ]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-csel-ne-polarity",
      null,
      xavA64CspR1574Dump("xfn_csne_n1", [
        [sym("mov-rr"), 23n, 0n],
        [sym("tst-bm"), 23n, 0n, 2n],
        [sym("movz"), 11n, 8n, 0n],
        [sym("csel"), 23n, 11n, 23n, "eq"]
      ]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-csp-neg-csel-copyid-r2-mismatch",
      null,
      xavA64CspR1574Dump("xfn_cscid_n1", [
        [sym("mov-rr"), 23n, 0n],
        [sym("mov-rr"), 24n, 0n],
        [sym("mov-rr"), 25n, 1n],
        [sym("cmp-i"), 2n, 0n],
        [sym("csel"), 23n, 24n, 25n, "eq"],
        [sym("and-bm"), 11n, 24n, 0n, 2n],
        [sym("cbnz"), 11n, ".Ldone"]
      ]),
      "x23 read after a safepoint left it stale"
    ],
    [
      "a64-neg-gc-u60-boundary-2p60",
      null,
      xavA64GcU60Dump("xfn_u60_n1", 4096n, 3n),
      "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons"
    ]
  ];
}

/**
 * Real-compile AArch64 `-v2` backend regression kernels: 7-value MV tail-merge `x16` discipline (`src/xa_be_a64_asm_a.aln`),
 * `mat-mul-t-loop` same-imm `own-source`, and `os-ui-derive-shape-ok-p` `csel` cascade monotonicity (`src/xa_be_a64_peep.aln`).
 */
// local
/** @returns {string} */
function xavA64GfpRealSrc() {
  return ("(def mv7-cal ((x i64)) -> (values i64 i64 i64 i64 i64 i64 i64)\n" + "  (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6)))\n" + "(def mv7-wrap ((f i64) (x i64)) -> (values i64 i64 i64 i64 i64 i64 i64)\n" + "  (if (fx= f 0)\n" + "    (bind (a b c d e g h) (mv7-cal x)\n" + "      (if (fx= a 0) (values -1 b c d e g h) (values a b c d e g h)))\n" + "    (bind (a b c d e g h) (mv7-cal (fx+ x 1))\n" + "      (if (fx= a 0) (values -1 b c d e g h) (values a b c d e g h)))))\n" + "(def- tile4 ((a f64-vec) (b f64-vec) (out !f64-vec) (ia i64) (ib i64) (st i64) (idx i64) (rem i64) (s0 f64) (s1 f64) (s2 f64) (s3 f64)) -> !f64-vec\n" + "  (if (fx<= rem 0)\n" + "    (f64-vec-set (f64-vec-set (f64-vec-set (f64-vec-set out idx s0) (fx+ idx 1) s1) (fx+ idx 2) s2) (fx+ idx 3) s3)\n" + "    (tile4 a b out (fx+ ia 1) (fx+ ib 1) st idx (fx- rem 1) (f64+ s0 (f64-vec-ref a ia)) (f64+ s1 (f64-vec-ref b ib)) s2 s3)))\n" + "(def- dot1 ((a f64-vec) (b f64-vec) (ia i64) (ib i64) (rem i64) (s f64)) -> f64\n" + "  (if (fx<= rem 0) s (dot1 a b (fx+ ia 1) (fx+ ib 1) (fx- rem 1) (f64+ s (f64* (f64-vec-ref a ia) (f64-vec-ref b ib))))))\n" + "(def- mul-t-lp ((a f64-vec) (b f64-vec) (out !f64-vec) (rows i64) (inner i64) (cols i64) (r i64) (roff i64) (c i64) (coff i64) (idx i64)) -> f64-vec\n" + "  (cond\n" + "    ((fx>= r rows) out)\n" + "    ((fx>= c cols) (mul-t-lp a b out rows inner cols (fx+ r 1) (fx+ roff inner) 0 0 idx))\n" + "    ((fx<= (fx+ c 4) cols)\n" + "     (mul-t-lp a b (tile4 a b out roff coff inner idx inner 0.0 0.0 0.0 0.0) rows inner cols r roff (fx+ c 4) (fx+ coff (fxshl inner 2)) (fx+ idx 4)))\n" + "    (t (let ((d (dot1 a b roff coff inner 0.0)))\n" + "         (mul-t-lp a b (f64-vec-set out idx d) rows inner cols r roff (fx+ c 1) (fx+ coff inner) (fx+ idx 1))))))\n" + "(def- flg-p ((x i64)) -> bool (or (fx= x 0) (fx= x 1)))\n" + "(def- in-p ((x i64) (lo i64) (hi i64)) -> bool (and (fx>= x lo) (fx<= x hi)))\n" + "(def- ts-p ((ts i64)) -> bool (and (fx>= ts 0) (fx<= ts 4503599627370495)))\n" + "(def- derive-shape-ok ((p-cap-kind i64) (p-kind i64) (p-rights i64) (p-in-mask i64) (p-depth i64) (p-flags i64) (p-lease i64)\n" + "                       (c-rights i64) (c-in-mask i64) (c-depth i64) (c-flags i64) (c-lease i64) (tgt-holder i64)\n" + "                       (tgt-untrusted i64) (tgt-live i64) (tgt-allowed i64) (dom-slots i64) (quarantined i64)) -> bool\n" + "  (and (in-p p-cap-kind 0 5) (in-p p-kind 0 5) (in-p p-rights 0 15) (in-p c-rights 0 15)\n" + "       (in-p p-in-mask 0 31) (in-p c-in-mask 0 31) (in-p p-depth 0 2) (in-p c-depth 0 2)\n" + "       (in-p p-flags 0 7) (in-p c-flags 0 7) (ts-p p-lease) (ts-p c-lease)\n" + "       (in-p tgt-holder 0 4) (flg-p tgt-untrusted) (flg-p tgt-live) (flg-p tgt-allowed) (ts-p dom-slots) (flg-p quarantined)\n" + "       (fx= p-cap-kind 1) (or (fx= p-kind 0) (fx= p-kind 1)) (fx= (fxand p-rights 2) 2) (fx= p-flags 0)\n" + "       (fx= (fxand c-rights p-rights) c-rights) (fx= (fxand c-in-mask p-in-mask) c-in-mask)\n" + "       (fx<= p-depth 1) (fx= c-depth (fx+ p-depth 1))\n" + "       (or (fx= p-lease 0) (and (fx>= c-lease 1) (fx<= c-lease p-lease)))\n" + "       (or (fx= tgt-holder 3) (fx= tgt-holder 4))\n" + "       (if (fx= tgt-untrusted 1) (fx= tgt-holder 4) (not (fx= tgt-holder 4)))\n" + "       (fx= tgt-live 1) (fx= tgt-allowed 1) (fx< dom-slots 128) (fx= quarantined 0) (fx= (fxand c-flags 3) 0)\n" + "       (if (fx= tgt-untrusted 1) (and (fx= (fxand c-rights 14) 0) (fx= c-in-mask 0) (fx= (fxand c-flags 4) 4)) (fx= c-flags 0))))\n" + "(def derive-wrap ((f i64) (p-cap-kind i64) (p-kind i64) (p-rights i64) (p-in-mask i64) (p-depth i64) (p-flags i64) (p-lease i64)\n" + "                  (c-rights i64) (c-in-mask i64) (c-depth i64) (c-flags i64) (c-lease i64) (tgt-holder i64)\n" + "                  (tgt-untrusted i64) (tgt-live i64) (tgt-allowed i64) (dom-slots i64) (quarantined i64)) -> bool\n" + "  (if (fx= f 0)\n" + "    (derive-shape-ok p-cap-kind p-kind p-rights p-in-mask p-depth p-flags p-lease c-rights c-in-mask c-depth c-flags c-lease tgt-holder tgt-untrusted tgt-live tgt-allowed dom-slots quarantined)\n" + "    (derive-shape-ok p-cap-kind p-kind p-rights p-in-mask p-depth p-flags p-lease c-rights c-in-mask c-depth c-flags c-lease tgt-holder tgt-untrusted tgt-live tgt-allowed dom-slots 0)))\n" + "(def main ((r i64) (k i64) (c i64)) -> i64\n" + "  (bind (a _b _c _d _e _g _h) (mv7-wrap 0 5)\n" + "    (let* ((ma (f64-vec-make 16 1.0)) (mb (f64-vec-make 16 1.0))\n" + "           (v (mul-t-lp ma mb (f64-vec-make 16 0.0) r k c 0 0 0 0 0))\n" + "           (ok (if (derive-wrap 0 1 0 3 1 0 0 0 1 1 1 0 0 3 0 1 1 0 0) 1 0)))\n" + "      (fx+ a (fx+ ok (f64-vec-len v))))))\n" + "(main 4 4 4)\n");
}

/** Real-compile AArch64 `-v2` A-CSP regression kernels reduced from `regex_test` `xfn_923` (PTW guard) and `control_test` `xfn_273` (in-place `and-bm`). */
// local
/** @returns {string} */
function xavA64GfpRealSrcB() {
  return ("(def- copy-leaves ((mem !i32-vec) (i i64) (end i64) (st2 i64) (g2 i64) (nw i64) (nn i64)) -> !i32-vec\n" + "  (if (fx>= i end) (put mem 31 nn)\n" + "    (let* ((q (at mem i)) (si (fx+ st2 q)))\n" + "      (if (fx= (at mem si) g2)\n" + "        (copy-leaves mem (fx+ i 1) end st2 g2 nw nn)\n" + "        (copy-leaves (put (put mem si g2) (fx+ nw nn) q) (fx+ i 1) end st2 g2 nw (fx+ nn 1))))))\n" + "(def run-leaves ((v !i32-vec) (st2 i64) (f i64)) -> i64\n" + "  (let* ((nw (at v 25)) (nn (at v 31))\n" + "         (ko0 (fx+ (i32-vec-ref v 28) (i32-vec-ref v 27)))\n" + "         (kn0 (i32-vec-ref v 29)) (g2 (i32-vec-ref v 30))\n" + "         ((v2 !i32-vec) (if (fx= f 0)\n" + "                          (copy-leaves v (fx+ ko0 1) (fx- (fx+ ko0 kn0) 1) st2 g2 nw nn)\n" + "                          (copy-leaves v (fx+ ko0 2) (fx+ ko0 kn0) st2 g2 nw nn))))\n" + "    (i32-vec-ref v2 31)))\n" + "(def bounded-int? ((x int) (lo int) (hi int)) -> bool (and (fixnump x) (>= x lo) (<= x hi)))\n" + "(def lane-i ((x int)) -> i64 (if (fixnump x) x -1))\n" + "(def- eye-lp ((out !f64-vec) (i i64) (n i64) (step i64)) -> f64-vec\n" + "  (if (fx>= i n) out (eye-lp (f64-vec-set out (fx* i step) 1.0) (fx+ i 1) n step)))\n" + "(def mat-eye-k ((n int)) -> f64-vec\n" + "  (if (not (bounded-int? n 1 5792)) (f64-vec-make 0 0.0)\n" + "    (let ((ni (lane-i n))) (eye-lp (f64-vec-make (fx* ni ni) 0.0) 0 ni (fx+ ni 1)))))\n" + "(def main () -> i64 (fx+ (run-leaves (i32-vec-make 64 0) 8 0) (f64-vec-len (mat-eye-k 4))))\n" + "(main)\n");
}

/** Compile and verify the MV-epilogue, `own-source`, `os_*` `csel`, PTW, and in-place `and-bm` real-dump kernels at `-O1` and `-O2` under `--strict-binding`. */
// local
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtA @caps (!fs !exec !try) @returns {unknown} */
function xavA64GfpRunReal(comp, td, rtA) {
  const d1 = xavA64CspRealDump(comp, td, "a64_gfp_real_o1", xavA64GfpRealSrc(), null);
  const d2 = xavA64CspRealDump(comp, td, "a64_gfp_real_o2", xavA64GfpRealSrc(), true);
  const d3 = xavA64CspRealDump(comp, td, "a64_gfp_realb_o1", xavA64GfpRealSrcB(), null);
  const d4 = xavA64CspRealDump(comp, td, "a64_gfp_realb_o2", xavA64GfpRealSrcB(), true);
  if (stringp(d1)) {
    return d1;
  } else if (stringp(d2)) {
    return d2;
  } else if (stringp(d3)) {
    return d3;
  } else if (stringp(d4)) {
    return d4;
  } else {
    const [okp, np, errp] = xavA64RunPosLoop([
  ["a64-gfp-real-o1", null, d1],
  ["a64-gfp-real-o2", null, d2],
  ["a64-gfp-realb-o1", null, d3],
  ["a64-gfp-realb-o2", null, d4]
], xavA64CspStrictTbls(rtA), rtA, 0n);
    if ((okp === null)) {
      return errp;
    } else {
      return np;
    }
  }
}

/**
 * Build an A-CSP dump exercising chained `l.select` with CSE-shared `h.const t`/`h.const nil` registers (`mode`: `'ok`,
 * `'wrong-const`, or `'wrong-outer`).
 */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64CspLselCseDump(fname, mode) {
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-lsel-cse",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("a"), sym("val")], [sym("x"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")], [sym("x"), sym("i64")]],
          [sym("="), [sym("vt1"), sym("val")], [sym("h.const"), true]],
          [sym("="), [sym("vn1"), sym("val")], [sym("h.const"), null]],
          [sym("="), [sym("vz"), sym("val")], [sym("h.const"), [sym("i"), 0n]]],
          [sym("="), [sym("vt2"), sym("val")], [sym("h.const"), true]],
          [sym("="), [sym("vn2"), sym("val")], [sym("h.const"), null]],
          [sym("="), [sym("c1"), sym("b1")], [sym("l.eq"), sym("x"), [sym("i"), 8n]]],
          [sym("="), [sym("s1"), sym("val")], [sym("l.select"), sym("c1"), sym("vt1"), sym("vn2")]],
          [sym("="), [sym("c2"), sym("b1")], [sym("l.eq"), sym("x"), [sym("i"), 16n]]],
          [sym("="), [sym("s2"), sym("val")], [sym("l.select"), sym("c2"), sym("vt2"), sym("vn2")]],
          [sym("="), [sym("c3"), sym("b1")], [sym("l.eq"), sym("x"), [sym("i"), 24n]]],
          [sym("="), [sym("s3"), sym("val")], [sym("l.select"), sym("c3"), sym("s1"), sym("s2")]],
          [sym("ret"), sym("s3")]
        ]
      ]
    ],
    [
      [
        fname,
        0n,
        0n,
        null,
        [
          [sym("lbl"), fname],
          [sym("adr-ldr-x"), 2n, "rt_val_t"],
          [sym("movz"), 4n, 7n, 0n],
          [sym("movz"), 5n, 0n, 0n],
          [sym("cmp-i"), 1n, 8n],
          (
            al_eq(mode, sym("wrong-const"))
              ? [sym("csel"), 0n, 2n, 5n, "eq"]
              : [sym("csel"), 0n, 2n, 4n, "eq"]
          ),
          [sym("cmp-i"), 1n, 16n],
          (
            al_eq(mode, sym("wrong-const"))
              ? [sym("csel"), 3n, 2n, 5n, "eq"]
              : [sym("csel"), 3n, 2n, 4n, "eq"]
          ),
          [sym("cmp-i"), 1n, 24n],
          (
            al_eq(mode, sym("wrong-outer"))
              ? [sym("csel"), 0n, 0n, 2n, "eq"]
              : [sym("csel"), 0n, 0n, 3n, "eq"]
          ),
          [sym("cmp-i"), 0n, 7n],
          [sym("ret")]
        ],
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            0n,
            -1n,
            [
              sym("imap"),
              [sym("fn"), fname],
              [0n, 0n, sym("main"), 1n, 2n],
              [0n, 1n, sym("main"), 2n, 3n],
              [0n, 2n, sym("main"), 3n, 4n],
              [0n, 3n, sym("main"), 4n, 4n],
              [0n, 4n, sym("main"), 4n, 4n],
              [0n, 5n, sym("main"), 4n, 5n],
              [0n, 6n, sym("main"), 5n, 6n],
              [0n, 7n, sym("main"), 6n, 7n],
              [0n, 8n, sym("main"), 7n, 8n],
              [0n, 9n, sym("main"), 8n, 9n],
              [0n, 10n, sym("main"), 9n, 10n],
              [0n, 11n, sym("main"), 10n, 12n]
            ],
            [
              sym("def"),
              ["vt1", [[sym("main"), 1n, 0n]], "x2"],
              ["vn1", [[sym("main"), 2n, 0n]], "x4"],
              ["vz", [[sym("main"), 3n, 0n]], "x5"],
              ["s1", [[sym("main"), 5n, 0n]], "x0"],
              ["s2", [[sym("main"), 7n, 0n]], "x3"],
              ["s3", [[sym("main"), 9n, 0n]], "x0"]
            ],
            [sym("use")],
            [sym("calls")]
          ],
          [sym("air-fn"), fname],
          [
            sym("tier2-v1"),
            [sym("sig"), [sym("params"), sym("val"), sym("i64")], [sym("rets"), sym("val")], sym("legacy")],
            [sym("layout"), [0n, sym("val"), sym("gpr"), 0n], [1n, sym("i64"), sym("gpr"), 1n]],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Build an A-CSP dump exercising a `dup` anchor on a fused `l.mul.ovf`+`br` terminator (`mode`: `'ok`, `'non-ovf`,
 * or `'unfused`).
 */
// local
/** @param {string} fname @param {string} mode @returns {readonly unknown[]} */
function xavA64CspOvfDupDump(fname, mode) {
  const airOp = (al_eq(mode, sym("non-ovf")) ? sym("l.add") : sym("l.mul.ovf"));
  const unf = al_eq(mode, sym("unfused"));
  const s0 = (al_eq(mode, sym("unfused")) ? 15n : 12n);
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-ovf-dup",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("a"), sym("val")], [sym("x"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("a"), sym("val")], [sym("x"), sym("i64")]],
          (
            al_eq(mode, sym("non-ovf"))
              ? [sym("="), [sym("m"), sym("i64")], [sym("l.add"), sym("x"), [sym("i"), 8n]]]
              : [sym("="), [[sym("m"), sym("i64")], [sym("ov"), sym("b1")]], [airOp, sym("x"), [sym("i"), 8n]]]
          ),
          (
            al_eq(mode, sym("non-ovf"))
              ? [sym("jump"), sym("b2")]
              : [sym("br"), sym("ov"), sym("b1"), sym("b2")]
          )
        ],
        [sym("block"), sym("b1"), null, [sym("attrs"), sym("cold")], [sym("ret"), sym("a")]],
        [
          sym("block"),
          sym("b2"),
          null,
          [sym("attrs"), sym("cold")],
          [
            sym("="),
            [sym("r"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
          ],
          [sym("="), [sym("sh"), sym("i64")], [sym("l.sub"), sym("m"), [sym("i"), 8n]]],
          [
            sym("="),
            [sym("fv"), sym("val")],
            [sym("l.fix.word"), sym("sh")],
            [sym("attr"), sym("tag0"), true]
          ],
          [sym("ret"), sym("fv")]
        ]
      ]
    ],
    [
      [
        fname,
        2n,
        48n,
        true,
        [
          [sym("lbl"), fname],
          [sym("ubfm"), 16n, 1n, 61n, 60n],
          [sym("cmp-r-asr"), 1n, 16n, 3n],
          [sym("mov-rr"), 8n, 16n],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 48n],
          [sym("movz"), 16n, 2n, 0n],
          [sym("stp-off"), 19n, 16n, 29n, -2n],
          [sym("movz"), 16n, 7n, 0n],
          [sym("stur-x"), 16n, 29n, -24n],
          [sym("b"), ".Lb2"],
          [sym("lbl"), ".Lm"],
          [sym("ubfm"), 16n, 1n, 61n, 60n],
          [sym("cmp-r-asr"), 1n, 16n, 3n],
          [sym("mov-rr"), 8n, 16n],
          [sym("bcond"), "ne", ".Lb1"],
          [sym("lbl"), ".Lb2"],
          [sym("stur-x"), 8n, 29n, -32n],
          [sym("stur-x"), 0n, 29n, -24n],
          [sym("mov-rr"), 1n, 0n],
          [sym("bl"), "rt_b_cons"],
          [sym("ldur-x"), 8n, 29n, -32n],
          [sym("ldur-x"), 0n, 29n, -24n],
          [sym("movz"), 16n, 7n, 0n],
          [sym("stur-x"), 16n, 29n, -24n],
          [sym("sub-i"), 0n, 8n, 8n],
          [sym("ldur-x"), 19n, 29n, -16n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")],
          [sym("lbl"), ".Lb1"],
          [sym("ldur-x"), 19n, 29n, -16n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ],
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            2n,
            10n,
            append(
              [sym("imap"), [sym("fn"), fname]],
              (
                al_truthy(unf)
                  ? [[0n, 0n, [sym("dup"), 1n], 1n, 3n], [0n, 1n, [sym("dup"), 1n], 3n, 4n]]
                  : [[0n, 1n, [sym("dup"), 1n], 1n, 4n]]
              ),
              [
                [-1n, -1n, [sym("pro")], 4n, 12n],
                [0n, 0n, sym("main"), 12n, s0],
                [0n, 1n, sym("main"), s0, 17n],
                [2n, 0n, sym("main"), 17n, 26n],
                [2n, 1n, sym("main"), 26n, 27n],
                [2n, 2n, sym("main"), 27n, 27n],
                [2n, 3n, sym("main"), 27n, 31n],
                [1n, 0n, sym("main"), 31n, 36n]
              ]
            ),
            [
              sym("def"),
              [
                "m",
                [[sym("dup"), 3n, 0n, "x8"], [sym("main"), (al_truthy(unf) ? 13n : 15n), 0n]],
                (al_truthy(unf) ? "x16" : "x8")
              ],
              ["r", [[sym("main"), 21n, 0n]], "x0"],
              ["sh", [[sym("main"), 26n, 0n]], "x0"],
              ["fv", [[sym("main"), -1n, 0n]], "=sh"]
            ],
            [sym("use")],
            [sym("calls"), [21n, [sym("air"), 2n, 0n, sym("main")], 1n]],
            [sym("site"), 21n, [sym("plan"), ["x0", sym("val"), -24n], ["x8", sym("raw"), -32n]]]
          ],
          [sym("air-fn"), fname],
          [
            sym("tier2-v1"),
            [sym("sig"), [sym("params"), sym("val"), sym("i64")], [sym("rets"), sym("val")], sym("legacy")],
            [sym("layout"), [0n, sym("val"), sym("gpr"), 0n], [1n, sym("i64"), sym("gpr"), 1n]],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Build an A-CSP dump for fused `l.shl`+`l.add` spilling its result to a raw slot before `l.fix.word (attr tag0 t)`
 * spills it into a GC slot across a cold call (`good-p` anchors `sum`; `nil` mis-anchors the fused shift `sh`).
 */
// local
/** @param {string} fname @param {boolean} goodP @returns {readonly unknown[]} */
function xavA64CspFusedSpillDump(fname, goodP) {
  return [
    sym("xa-air-a64-mir-dump-v2"),
    "a64-fused-spill",
    null,
    [
      sym("air-module"),
      sym("m"),
      [
        sym("func"),
        stringToSymbol(fname),
        [[sym("x"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs")],
        [
          sym("block"),
          sym("entry"),
          [[sym("x"), sym("i64")]],
          [sym("="), [sym("bv"), sym("val")], [sym("h.const"), [sym("i"), 2n]]],
          [sym("="), [sym("b"), sym("i64")], [sym("l.val.bits"), sym("bv")]],
          (
            al_truthy(goodP)
              ? [sym("jump"), sym("b0"), [sym("i"), 0n]]
              : [sym("jump"), sym("b0"), [sym("i"), 1n]]
          )
        ],
        [
          sym("block"),
          sym("b0"),
          [[sym("k"), sym("i64")]],
          [sym("="), [sym("sh"), sym("i64")], [sym("l.shl"), sym("k"), [sym("i"), 2n]]],
          [sym("="), [sym("sum"), sym("i64")], [sym("l.add"), sym("b"), sym("sh")]],
          [sym("="), [sym("k2"), sym("i64")], [sym("l.add"), sym("k"), [sym("i"), 8n]]],
          [sym("="), [sym("done"), sym("b1")], [sym("l.eq"), sym("x"), [sym("i"), 0n]]],
          [sym("br"), sym("done"), sym("b1"), [sym("b0"), sym("k2")]]
        ],
        [
          sym("block"),
          sym("b1"),
          null,
          [sym("attrs"), sym("cold")],
          [
            sym("="),
            [sym("fv"), sym("val")],
            [sym("l.fix.word"), sym("sum")],
            [sym("attr"), sym("tag0"), true]
          ],
          [
            sym("="),
            [sym("r"), sym("val")],
            [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("fv"), sym("fv")]
          ],
          [sym("ret"), sym("fv")]
        ]
      ]
    ],
    [
      [
        fname,
        2n,
        48n,
        true,
        [
          [sym("lbl"), fname],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 48n],
          [sym("movz"), 16n, 2n, 0n],
          [sym("stp-off"), 19n, 16n, 29n, -2n],
          [sym("movz"), 16n, 7n, 0n],
          [sym("stur-x"), 16n, 29n, -24n],
          [sym("movz"), 2n, 16n, 0n],
          (al_truthy(goodP) ? [sym("movz"), 3n, 0n, 0n] : [sym("movz"), 3n, 1n, 0n]),
          [sym("lbl"), ".Lb0"],
          [sym("add-r-lsl"), 16n, 2n, 3n, 2n],
          [sym("stur-x"), 16n, 29n, -32n],
          [sym("add-i"), 3n, 3n, 8n],
          [sym("cbnz"), 0n, ".Lb0"],
          [sym("lbl"), ".Lb1"],
          [sym("ldur-x"), 1n, 29n, -32n],
          [sym("stur-x"), 1n, 29n, -24n],
          [sym("mov-rr"), 0n, 1n],
          [sym("bl"), "rt_b_cons"],
          [sym("ldur-x"), 1n, 29n, -24n],
          [sym("movz"), 16n, 7n, 0n],
          [sym("stur-x"), 16n, 29n, -24n],
          [sym("mov-rr"), 0n, 1n],
          [sym("ldur-x"), 19n, 29n, -16n],
          [sym("mov-rr"), 31n, 29n],
          [sym("ldp-post"), 29n, 30n, 31n, 2n],
          [sym("ret")]
        ],
        null,
        [
          sym("ev"),
          1n,
          [
            sym("csp-v1"),
            2n,
            7n,
            [
              sym("imap"),
              [sym("fn"), fname],
              [-1n, -1n, [sym("pro")], 1n, 8n],
              [0n, 0n, sym("main"), 8n, 9n],
              [0n, 1n, sym("main"), 9n, 9n],
              [0n, 2n, sym("main"), 9n, 10n],
              [1n, 0n, sym("main"), 10n, 13n],
              [1n, 1n, sym("main"), 13n, 13n],
              [1n, 2n, sym("main"), 13n, 14n],
              [1n, 3n, sym("main"), 14n, 14n],
              [1n, 4n, sym("main"), 14n, 15n],
              [2n, 0n, sym("main"), 15n, 17n],
              [2n, 1n, sym("main"), 17n, 23n],
              [2n, 2n, sym("main"), 23n, 28n]
            ],
            [
              sym("def"),
              ["k", [[sym("main"), -2n, 0n]], "x3"],
              ["bv", [[sym("main"), 8n, 0n]], "x2"],
              ["b", [[sym("main"), -1n, 0n]], "=bv"],
              [(al_truthy(goodP) ? "sum" : "sh"), [[sym("main"), 11n, 0n]], "x16"],
              ["k2", [[sym("main"), 13n, 0n]], "x3"],
              ["fv", [[sym("main"), 16n, 0n]], "x1"],
              ["r", [[sym("main"), 19n, 0n]], "x0"]
            ],
            [sym("use")],
            [sym("calls"), [19n, [sym("air"), 2n, 1n, sym("main")], 1n]],
            [sym("site"), 19n, [sym("plan"), ["x1", sym("val"), -24n]]]
          ],
          [sym("air-fn"), fname],
          [
            sym("tier2-v1"),
            [sym("sig"), [sym("params"), sym("i64")], [sym("rets"), sym("val")], sym("legacy")],
            [sym("layout"), [0n, sym("i64"), sym("gpr"), 0n]],
            0n,
            0n,
            [sym("entry-copy"), 0n, 0n],
            [sym("calls")]
          ]
        ]
      ]
    ]
  ];
}

/** Positive fixtures for CSE-shared `l.select` constant chains, fused `l.*.ovf`+`br` dup anchors, and spilled 2-op fusion. */
// local
/** @returns {readonly unknown[]} */
function xavA64CspPosLselOvfCases() {
  return [
    ["a64-csp-pos-lsel-cse-const-chain", null, xavA64CspLselCseDump("xfn_lcse_p1", sym("ok"))],
    ["a64-csp-pos-ovf-br-dup-anchor", null, xavA64CspOvfDupDump("xfn_ovfd_p1", sym("ok"))],
    ["a64-csp-pos-fused-spill-tag0-gc-slot", null, xavA64CspFusedSpillDump("xfn_fsp_p1", true)]
  ];
}

/** Negative fixtures sealing CSE-shared `l.select` constants, fused `l.*.ovf`+`br` dup anchors, and spilled 2-op fusion. */
// local
/** @returns {readonly unknown[]} */
function xavA64CspNegLselOvfCases() {
  return [
    [
      "a64-csp-neg-lsel-cse-wrong-const",
      null,
      xavA64CspLselCseDump("xfn_lcse_n1", sym("wrong-const")),
      "x0 read after a call clobbered it"
    ],
    [
      "a64-csp-neg-lsel-cse-wrong-outer-op",
      null,
      xavA64CspLselCseDump("xfn_lcse_n2", sym("wrong-outer")),
      "x0 read after a call clobbered it"
    ],
    [
      "a64-csp-neg-non-ovf-term-dup-anchor",
      null,
      xavA64CspOvfDupDump("xfn_ovfd_n1", sym("non-ovf")),
      "duplicate def anchor of m lies outside the duplicates of its AIR instruction"
    ],
    [
      "a64-csp-neg-unfused-ovf-term-dup-anchor",
      null,
      xavA64CspOvfDupDump("xfn_ovfd_n2", sym("unfused")),
      "duplicate def anchor of m lies outside the duplicates of its AIR instruction"
    ],
    [
      "a64-csp-neg-fused-spill-wrong-anchor",
      null,
      xavA64CspFusedSpillDump("xfn_fsp_n1", null),
      "stur-x stores the raw i64 value sh into a GC slot"
    ]
  ];
}

/**
 * Run the complete AArch64 MIR verifier self-test suite (positives + negatives + CT SIMD taint + real compiled dumps).
 * Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
 */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtA @caps (!fs !exec !try) @returns {readonly unknown[]} */
function xavRunA64Selftest(comp, td, rtA, verbose) {
  const rtB = xavMakeRtTablesOpts(true);
  const negs = xavA64AcrNeg(xavPolAcrInternal(), append(xavA64NegPrivCases(), append(xavA64NegFrameCases(), append(xavA64NegPolicyCases(), append(xavA64NegHardeningCases(), append(xavA64NegRound2Cases(), append(xavA64NegB4CasesA(), append(xavA64NegB4CasesB(), append(
    xavA64NegW6A7CasesA(),
    append(
      xavA64NegW6A7CasesB(),
      append(
        xavA64NegW6A6Cases(),
        append(
          xavA64NegW6BCases(),
          append(
            xavA64NegW6CatchCases(),
            append(
              xavA64NegW6ReviewCases(),
              append(
                xavA64NegVecCases(),
                append(
                  xavA64NegW7FuelCases(),
                  append(
                    xavA64NegW7EnvCases(),
                    append(
                      xavA64NegW8Cases(),
                      append(
                        xavA64NegW8r2Cases(),
                        append(
                          xavA64NegW87Cases(),
                          append(
                            xavA64NegR85bCases(),
                            append(
                              xavA64NegW93EntryCases(),
                              append(
                                xavA64NegW93AllocCases(),
                                append(
                                  xavA64IsrX9NegCases(),
                                  append(
                                    xavA64NegFrameLinkCases(),
                                    append(
                                      xavA64NegTcLinkCases(),
                                      append(
                                        xavA64NegR141cCases(),
                                        append(
                                          xavA64NegVscrCases(),
                                          append(
                                            xavA64NegR159Cases(),
                                            append(
                                              xavA64NegR159CasesB(),
                                              append(
                                                xavA64NegR159bCases(),
                                                append(
                                                  xavA64NegR159bCasesB(),
                                                  append(
                                                    xavA64NegR159cCases(),
                                                    append(
                                                      xavA64NegR159cCasesB(),
                                                      append(
                                                        xavA64NegR181bCases(),
                                                        append(
                                                          xavA64W2D4aNegCases(),
                                                          append(
                                                            xavA64NegR191StagedCases(),
                                                            append(
                                                              xavA64NegR191UnwrittenCases(),
                                                              append(
                                                                xavA64NegR191bCdCases(),
                                                                append(
                                                                  xavA64NegR191cCasesA(),
                                                                  append(
                                                                    xavA64NegR191cCasesB(),
                                                                    append(
                                                                      xavA64NegR191dCasesA(),
                                                                      append(
                                                                        xavA64NegR191dCasesB(),
                                                                        append(
                                                                          xavA64NegR191eCasesA(),
                                                                          append(
                                                                            xavA64NegR191eCasesB(),
                                                                            append(
                                                                              xavA64NegR191fCasesA(),
                                                                              append(
                                                                                xavA64NegR191fCasesB(),
                                                                                append(
                                                                                  xavA64NegR191gCasesA(),
                                                                                  append(
                                                                                    xavA64NegR191gCasesB(),
                                                                                    append(
                                                                                      xavA64NegR191hCasesA(),
                                                                                      append(
                                                                                        xavA64NegR191hCasesB(),
                                                                                        append(
                                                                                          xavA64NegR191hCasesC(),
                                                                                          append(
                                                                                            xavA64NegR191iCases(),
                                                                                            append(
                                                                                              xavA64NegM8InterprocCases(),
                                                                                              append(
                                                                                                xavA64NegR1074Cases(),
                                                                                                append(xavA64NegGfpGuardCases(), append(xavA64CspNegLselOvfCases(), xavA64NegCspCases()))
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
  )))))))));
  const poss = xavA64AcrPos(
    xavPolAcrPublic(),
    append(
      xavA64PosCases(),
      append(
        xavA64B4PosCases(),
        append(
          xavA64W6PosCases(),
          append(
            xavA64W7FuelPosCases(),
            append(
              xavA64W8PosCases(),
              append(
                xavA64W87PosCases(),
                append(
                  xavA64W93PosCases(),
                  append(
                    xavA64IsrX9PosCases(),
                    append(
                      xavA64FrameLinkPosCases(),
                      append(
                        xavA64TcLinkPosCases(),
                        append(
                          xavA64R141cPosCases(),
                          append(
                            xavA64R159PosCases(),
                            append(
                              xavA64R159bPosCases(),
                              append(
                                xavA64R159cPosCases(),
                                append(
                                  xavA64R181bPosCases(),
                                  append(
                                    xavA64W2D4aPosCases(),
                                    append(
                                      xavA64R191PosCases(),
                                      append(
                                        xavA64R191dPosCases(),
                                        append(
                                          xavA64R191ePosCases(),
                                          append(
                                            xavA64R191fPosCases(),
                                            append(
                                              xavA64R191gPosCases(),
                                              append(
                                                xavA64R191hPosCases(),
                                                append(
                                                  xavA64PosR1074Cases(),
                                                  append(xavA64PosGfpGuardCases(), append(xavA64CspPosLselOvfCases(), xavA64CspPosCases()))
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
  const [okp, np, errp] = xavA64RunPosLoop(poss, xavA64CspLegacyTbls(rtA), xavA64CspLegacyTbls(rtB), 0n);
  if ((okp === null)) {
    return [null, 0n, np, null, errp];
  } else {
    const [okn, nn, errn] = xavA64RunNegLoop(negs, xavA64CspLegacyTbls(rtA), xavA64CspLegacyTbls(rtB), 0n);
    if ((okn === null)) {
      return [null, nn, np, null, errn];
    } else {
      const fse = al_or(xavA64MirFixUnitErr(), () => xavRunFsIrvTests(rtA, rtB));
      if ((!(fse === null))) {
        return [null, nn, np, null, fse];
      } else {
        const rc = xavA64CspRunReal(comp, td, rtA);
        if (stringp(rc)) {
          return [null, nn, np, null, rc];
        } else {
          const rc2 = xavA64GfpRunReal(comp, td, rtA);
          if (stringp(rc2)) {
            return [null, nn, np, null, rc2];
          } else {
            const [okct, nct, errct] = xavA64RunCtSimdLoop(xavA64CtSimdCases(), rtA, 0n);
            if ((okct === null)) {
              return [null, nn, np, null, errct];
            } else {
              const [okr, rf, ri, logs, errr] = xavA64RunRealDumps(comp, td, rtA, rtB, verbose);
              if ((okr === null)) {
                return [null, nn, np, logs, errr];
              } else {
                return [
                  true,
                  al_wrap((al_wrap((nn + nct)) + al_wrap((rc + rc2)))),
                  np,
                  logs,
                  ("a64_fns=" + al_str(rf) + " a64_insts=" + al_str(ri))
                ];
              }
            }
          }
        }
      }
    }
  }
}

