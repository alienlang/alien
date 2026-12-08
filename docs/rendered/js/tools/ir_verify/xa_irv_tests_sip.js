// [Alien pure view (js) | 14 fns, 0 structs | 4 effectful]
// effects: sys-exec=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Two verified user functions with distinct tables, including a two-slot table with distinct local targets. */
// local
/** @returns {readonly unknown[]} */
function xavSipTestDump() {
  return [
    sym("xa-air-mir-dump"),
    "binding-test",
    null,
    null,
    [
      [
        "xfn_sip_entry",
        0n,
        0n,
        true,
        [
          [0n, "xfn_sip_entry"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [9n, "xfn_sip_leaf"],
          [4n, 1n, 0n],
          [15n, 10n, "xjtbl_sip"],
          [44n, 11n, 10n, 1n],
          [60n, 11n],
          [0n, "xjta_sip"],
          [4n, 0n, 7n],
          [7n, 50n],
          [0n, "xjtd_sip"],
          [4n, 0n, 15n],
          [0n, 50n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ],
        [["xjtbl_sip", "xjta_sip", "xjtd_sip"]]
      ],
      [
        "xfn_sip_leaf",
        0n,
        0n,
        true,
        [
          [0n, "xfn_sip_leaf"],
          [4n, 1n, 0n],
          [15n, 10n, "xjtbl_sip_leaf"],
          [44n, 11n, 10n, 1n],
          [60n, 11n],
          [0n, "xjta_sip_leaf"],
          [4n, 0n, 7n],
          [21n]
        ],
        [["xjtbl_sip_leaf", "xjta_sip_leaf"]]
      ]
    ]
  ];
}

/** Change one byte without changing layout, to distinguish content failures from parse failures. */
// local
/** @param {string} s @param {bigint} i @returns {string} */
function xavSipTestFlip(s, i) {
  return (al_sub(s, 0n, i) + bytesByte((al_at(s, i) ^ 1n)) + al_sub(s, al_wrap((i + 1n)), al_len(s)));
}

/** Exercise exact binding even when all files still have valid PT_LOAD headers. */
// local
/** @param {string} elf @param {string} comp @param {string} td @caps (!fs !exec) @returns {string} */
function xavSipTestBinding(elf, dump, comp, td) {
  const text = xavElfBindForm(xavSipTestFlip(elf, 192n), dump, comp, td);
  const data = xavElfBindForm(xavSipTestFlip(elf, al_wrap((al_len(elf) - 8n))), dump, comp, td);
  const dead = xavElfBindForm(elf, xavSipTestDeadDump(), comp, td);
  const firstTable = xavElfBindForm(xavSipTestFlip(elf, al_wrap((al_len(elf) - 24n))), dump, comp, td);
  if ((!(al_equal(text, "ELF text differs from re-encoded MIR")))) {
    return ("text mutation: " + text);
  } else if ((!(al_equal(data, "ELF jump-table data differs from the MIR manifest")))) {
    return ("second table mutation: " + data);
  } else if ((!(al_equal(firstTable, "ELF jump-table data differs from the MIR manifest")))) {
    return ("first table mutation: " + firstTable);
  } else if ((stringFind(dead, "unreachable instruction", 0n) < 0n)) {
    return ("unreachable gadget block: " + dead);
  } else if (al_equal(xavElfBindBytes(xavSipTestFlip(elf, 128n), elf), "")) {
    return "accepted a modified PT_LOAD offset";
  } else if (al_equal(xavElfBindBytes((elf + "extra"), elf), "")) {
    return "accepted trailing file bytes";
  } else if (al_equal(xavElfBindBytes(xavSipTestFlip(elf, 176n), elf), "")) {
    return "accepted modified padding";
  } else {
    return xavElfBindForm(elf, dump, comp, td);
  }
}

/** The caller relies on the callee's checked return ABI. A local frame address must not reach its rax. */
// local
/** @returns {readonly unknown[]} */
function xavSipTestReturnDump() {
  return [
    sym("xa-air-mir-dump"),
    "return-test",
    null,
    null,
    [
      [
        "xfn_sip_caller",
        0n,
        0n,
        true,
        [
          [0n, "xfn_sip_caller"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [9n, "xfn_sip_bad_result"],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ],
        null
      ],
      [
        "xfn_sip_bad_result",
        0n,
        0n,
        true,
        [
          [0n, "xfn_sip_bad_result"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [14n, 0n, 5n, -8n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ],
        null
      ]
    ]
  ];
}

/** An unrestricted user argument cannot serve as the count of a staged runtime frame window. */
// local
/** @param {boolean} bounded @returns {readonly unknown[]} */
function xavSipTestCountDump(bounded) {
  const body = append(
    [[0n, "xfn_sip_count"], [18n, 5n], [1n, 5n, 4n], [20n, 1n], [12n, 4n, 8n], [142n, 5n, -16n, 7n]],
    (al_truthy(bounded) ? [[31n, 7n, 1n]] : null),
    [[14n, 6n, 5n, -16n], [9n, "rt_b_vec"], [1n, 4n, 5n], [19n, 5n], [21n]]
  );
  return [
    sym("xa-air-mir-dump"),
    "count-test",
    null,
    null,
    [
      [
        "xfn_sip_forward_count",
        0n,
        0n,
        true,
        [
          [0n, "xfn_sip_forward_count"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [9n, "xfn_sip_count"],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ],
        null
      ],
      ["xfn_sip_count", 1n, 0n, true, body, null]
    ]
  ];
}

/** A block no control path reaches is checked for opcode and label bounds only, so its bytes must never be bound. */
// local
/** @returns {readonly unknown[]} */
function xavSipTestDeadDump() {
  return [
    sym("xa-air-mir-dump"),
    "dead-test",
    null,
    null,
    [
      [
        "xfn_sip_dead",
        0n,
        0n,
        true,
        [
          [0n, "xfn_sip_dead"],
          [4n, 0n, 7n],
          [21n],
          [0n, ".Lsip_dead"],
          [4n, 0n, 4198408n],
          [3n, 0n, 0n, 1n],
          [4n, 11n, 4194496n],
          [60n, 11n],
          [71n, 208n, 0n],
          [21n]
        ],
        null
      ]
    ]
  ];
}

/** Require a negative to fail at the intended verifier check, not an unrelated shape or encoder error. */
// local
/** @param {string} diagnostic @returns {string} */
function xavSipTestMirErr(dump, diagnostic) {
  const [ok, msg, _af, _mf, _mi] = xavVerifyAirFormRt(dump, xavMakeRtTablesOpts(true));
  if (((!al_truthy(ok)) && (stringFind(msg, diagnostic, 0n) >= 0n))) {
    return "";
  } else {
    return ("expected " + diagnostic + ": " + msg);
  }
}

/**
 * A checked build must compile the stock code: `-O2 --verify-ir` takes the stock `-O2` inline plan, so a module whose
 * private helpers that plan inlines yields the stock ELF byte for byte.
 */
// local
/** @param {string} comp @param {string} td @caps (!fs !exec) @returns {string} */
function xavSipVerifyIrParity(comp, td) {
  const src = xavPathJoin(td, "vir-parity.aln");
  const stock = xavPathJoin(td, "vir-parity-o2");
  const checked = xavPathJoin(td, "vir-parity-checked");
  const _w = writeFile(
    src,
    ("(def- sq ((x i64)) -> i64 (* x x))\n" + "(def- add3 ((a i64) (b i64) (c i64)) -> i64 (+ a (+ b c)))\n" + "(def main () -> i64 (add3 (sq 3) (sq 4) 5))\n")
  );
  const r1 = sysExec(
    [comp, "--call", "xa-compile-air-m4b-elf-o2", "--aln-file-arg", src, "--out-elf", stock],
    ""
  );
  const r2 = sysExec(
    [
      comp,
      "--call",
      "xa-compile-air-elf-verified",
      "--aln-file-arg",
      src,
      "--args",
      "(\"all\" t nil t t nil nil nil nil)",
      "--out-elf",
      checked,
      "--",
      "--verify-ir"
    ],
    ""
  );
  if ((!(head(r1) === 0n))) {
    return ("stock -O2 build: " + nth(2n, r1));
  } else if ((!(head(r2) === 0n))) {
    return ("--verify-ir -O2 build: " + nth(2n, r2));
  } else if ((!(al_equal(readFile(stock), readFile(checked))))) {
    return "the --verify-ir -O2 ELF differs from the stock -O2 ELF";
  } else {
    return "";
  }
}

/**
 * Each final x86-64 IR case is `(args-tail expected-output-prefix)`: a guarded function passes, while a lost entry
 * stack guard, a dangling local label and a compile result without frame facts are rejected.
 */
// local
/** @returns {readonly unknown[]} */
function xavSipFinalIrCases() {
  const g = "(70 11 504) (22 4 11) (5 \"be\" \"rt_sb_stack_err\")";
  const facts = " (0 0 0 full (nil 0 nil 0))";
  const fail = "\"Post-peephole IR check failed in f: ";
  return [
    [("((0 \"xfn_f\") " + g + " (4 0 7) (21))" + facts), "nil"],
    [("((0 \"xfn_f\") (4 0 7) (21))" + facts), (fail + "missing entry stack guard")],
    [("((0 \"xfn_f\") " + g + " (7 77) (21))" + facts), (fail + "undefined local numeric label: 77")],
    [("((0 \"xfn_f\") " + g + " (4 0 7) (21)) (0 0 0 full)"), (fail + "no post-emission frame facts")]
  ];
}

/**
 * Run the final (post-peephole) x86-64 IR check that checked builds apply to every user function; "" when each case
 * prints its expected result.
 */
// local
/** @param {string} comp @param {readonly unknown[]} cases @caps !exec @returns {string} */
function xavSipFinalIrLoop(comp, cases) {
  if ((cases === null)) {
    return "";
  } else {
    const c = head(cases);
    const r = sysExec([comp, "--call", "xa-be-x64-final-ir-err", "--args", ("(\"f\" " + head(c) + ")")], "");
    const out = nth(1n, r);
    if (((head(r) === 0n) && al_truthy(stringEqAt(out, 0n, nth(1n, c))))) {
      return xavSipFinalIrLoop(comp, tail(cases));
    } else {
      return ("final x86-64 IR check, expected " + nth(1n, c) + ": " + out + nth(2n, r));
    }
  }
}

/** Generate the candidate with independent ordered relocations, then test strict MIR and full-image binding. */
/** @param {string} comp @param {string} td @caps (!fs !exec) @returns {string} */
function xavSipSelftest(comp, td) {
  const dump = xavSipTestDump();
  const fns = nth(4n, dump);
  const code = cons([0n, "_start"], append(nth(4n, head(fns)), nth(4n, head(tail(fns)))));
  const data = [
    [0n, "xjtbl_sip"],
    [47n, "xjta_sip"],
    [47n, "xjtd_sip"],
    [0n, "xjtbl_sip_leaf"],
    [47n, "xjta_sip_leaf"]
  ];
  const out = xavPathJoin(td, "elf-bind-fixture");
  const errRet = xavSipTestMirErr(xavSipTestReturnDump(), "frame pointer passed in rax to <return>");
  const errCount = xavSipTestMirErr(xavSipTestCountDump(null), "staged-array count in rdi");
  const errFinal = xavSipFinalIrLoop(comp, xavSipFinalIrCases());
  const errParity = xavSipVerifyIrParity(comp, td);
  if ((!(al_equal(errRet, "")))) {
    return errRet;
  } else if ((!(al_equal(errCount, "")))) {
    return errCount;
  } else if ((!(al_equal(errFinal, "")))) {
    return errFinal;
  } else if ((!(al_equal(errParity, "")))) {
    return errParity;
  } else {
    const [okCount, msgCount, _af, _mf, _mi] = xavVerifyAirFormRt(xavSipTestCountDump(true), xavMakeRtTablesOpts(true));
    if ((!al_truthy(okCount))) {
      return ("bounded dynamic staged count: " + msgCount);
    } else {
      const [ok, msg] = xavElfEncode(comp, td, code, data, out);
      if (al_truthy(ok)) {
        return xavSipTestBinding(readFile(out), dump, comp, td);
      } else {
        return msg;
      }
    }
  }
}

/** Additional positive vector-scratch cases: compiled Wave 311 `rax` buffer reload shape and `ubnd <= 2` half proof. */
/** @returns {readonly unknown[]} */
function xavPolPosVscrExtCases() {
  return [
    [
      "vscr-pos-fma-ret-reload",
      true,
      xavPolDump(
        "xfn_vscrep1",
        0n,
        [
          [0n, "xfn_vscrep1"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 64n],
          [14n, 7n, 5n, -64n],
          [98n, 7n, 0n, 0n],
          [98n, 7n, 16n, 0n],
          [98n, 7n, 32n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [1n, 6n, 0n],
          [97n, 0n, 6n, 0n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      )
    ],
    [
      "vscr-pos-f16w-ubnd2",
      true,
      xavPolDump(
        "xfn_vscrep2",
        0n,
        [
          [0n, "xfn_vscrep2"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 32n],
          [14n, 7n, 5n, -32n],
          [98n, 7n, 0n, 0n],
          [10n, 6n, 2n],
          [5n, "ae", 1n],
          [9n, "rt_f16_widen_v"],
          [0n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      )
    ]
  ];
}

/**
 * Additional negative vector-scratch cases: returned `rax` frame provenance (retaddr/saved-rbp/escape), full 48/32B
 * input-lane raw & R2-03 `'adr` checks, `'clob` spill overlap, `ubnd <= 3` half bound, and TC `rsi` under `ubnd <= 2`.
 */
/** @returns {readonly unknown[]} */
function xavPolNegVscrExtCases() {
  return [
    [
      "vscr-neg-fma-ret-rax-retaddr",
      true,
      xavPolDump(
        "xfn_vscren1",
        0n,
        [
          [0n, "xfn_vscren1"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 64n],
          [14n, 7n, 5n, -64n],
          [98n, 7n, 0n, 0n],
          [98n, 7n, 16n, 0n],
          [98n, 7n, 32n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [4n, 1n, 4702111234474983745n],
          [3n, 0n, 72n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "overlaps protected frame header/retaddr"
    ],
    [
      "vscr-neg-fma-ret-rax-savedrbp",
      true,
      xavPolDump(
        "xfn_vscren2",
        0n,
        [
          [0n, "xfn_vscren2"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 64n],
          [14n, 7n, 5n, -64n],
          [98n, 7n, 0n, 0n],
          [98n, 7n, 16n, 0n],
          [98n, 7n, 32n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [4n, 1n, 4702111234474983745n],
          [3n, 0n, 64n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "overlaps protected frame header/retaddr"
    ],
    [
      "vscr-neg-fma-ret-rax-escape",
      true,
      xavPolDump(
        "xfn_vscren3",
        0n,
        [
          [0n, "xfn_vscren3"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 64n],
          [14n, 7n, 5n, -64n],
          [98n, 7n, 0n, 0n],
          [98n, 7n, 16n, 0n],
          [98n, 7n, 32n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [3n, 5n, -24n, 0n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "frame-derived address"
    ],
    [
      "vscr-neg-f16w-ret-rax-retaddr",
      true,
      xavPolDump(
        "xfn_vscren4",
        0n,
        [
          [0n, "xfn_vscren4"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 64n],
          [14n, 7n, 5n, -32n],
          [98n, 7n, 0n, 0n],
          [163n, 6n, 6n],
          [9n, "rt_f16_widen_v"],
          [4n, 1n, 4702111234474983745n],
          [3n, 0n, 40n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "overlaps protected frame header/retaddr"
    ],
    [
      "vscr-neg-fma-uninit-input",
      true,
      xavPolDump(
        "xfn_vscren5",
        0n,
        [
          [0n, "xfn_vscren5"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 64n],
          [14n, 7n, 5n, -64n],
          [98n, 7n, 0n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "vector scratch footprint [rbp-64..-16) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
    ],
    [
      "vscr-neg-narrow-uninit-input",
      true,
      xavPolDump(
        "xfn_vscren6",
        0n,
        [
          [0n, "xfn_vscren6"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 48n],
          [14n, 7n, 5n, -48n],
          [98n, 7n, 0n, 0n],
          [9n, "rt_f16_narrow_v"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "vector scratch footprint [rbp-48..-16) is not pre-initialized raw scratch for rt_f16_narrow_v"
    ],
    [
      "vscr-neg-fma-heap-ptr-input",
      true,
      xavPolDump(
        "xfn_vscren7h",
        1n,
        [
          [0n, "xfn_vscren7h"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 1n],
          [20n, 7n],
          [12n, 4n, 96n],
          [4n, 7n, 7n],
          [4n, 6n, 7n],
          [9n, "rt_b_cons"],
          [14n, 7n, 5n, -80n],
          [98n, 7n, 0n, 0n],
          [98n, 7n, 16n, 0n],
          [98n, 7n, 32n, 0n],
          [3n, 5n, -48n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "vector scratch footprint [rbp-80..-32) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
    ],
    [
      "vscr-neg-fma-adr-input",
      true,
      xavPolDump(
        "xfn_vscren7",
        1n,
        [
          [0n, "xfn_vscren7"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 1n],
          [20n, 7n],
          [12n, 4n, 96n],
          [4n, 7n, 7n],
          [4n, 6n, 7n],
          [9n, "rt_b_cons"],
          [31n, 0n, -8n],
          [14n, 7n, 5n, -80n],
          [98n, 7n, 0n, 0n],
          [98n, 7n, 16n, 0n],
          [98n, 7n, 32n, 0n],
          [3n, 5n, -48n, 0n],
          [9n, "rt_fma_soft_v2f64"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "reads an address spill into unmarked raw output for rt_fma_soft_v2f64"
    ],
    [
      "vscr-neg-f16w-adr-input",
      true,
      xavPolDump(
        "xfn_vscren8",
        1n,
        [
          [0n, "xfn_vscren8"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 1n],
          [20n, 7n],
          [12n, 4n, 64n],
          [4n, 7n, 7n],
          [4n, 6n, 7n],
          [9n, "rt_b_cons"],
          [31n, 0n, -8n],
          [14n, 7n, 5n, -48n],
          [98n, 7n, 0n, 0n],
          [3n, 5n, -40n, 0n],
          [4n, 6n, 1n],
          [9n, "rt_f16_widen_v"],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "reads an address spill into unmarked raw output for rt_f16_widen_v"
    ],
    [
      "vscr-neg-fma-clob-overlap",
      true,
      xavPolFnsDump(
        [
          [
            "xfn_vscren9a",
            0n,
            80n,
            true,
            [
              [0n, "xfn_vscren9a"],
              [18n, 5n],
              [1n, 5n, 4n],
              [20n, 0n],
              [12n, 4n, 64n],
              [9n, "xfn_vscren9b"],
              [14n, 7n, 5n, -64n],
              [98n, 7n, 0n, 0n],
              [98n, 7n, 16n, 0n],
              [98n, 7n, 32n, 0n],
              [3n, 5n, -24n, 6n],
              [9n, "rt_fma_soft_v2f64"],
              [4n, 0n, 7n],
              [1n, 4n, 5n],
              [19n, 5n],
              [21n]
            ]
          ],
          ["xfn_vscren9b", 0n, 80n, true, [[0n, "xfn_vscren9b"], [70n, 6n, 0n], [4n, 0n, 7n], [21n]]]
        ]
      ),
      "overlaps call-clobbered spill slot for rt_fma_soft_v2f64"
    ],
    [
      "vscr-neg-f16w-half-ubnd3",
      true,
      xavPolDump(
        "xfn_vscren10",
        0n,
        [
          [0n, "xfn_vscren10"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 32n],
          [14n, 7n, 5n, -32n],
          [98n, 7n, 0n, 0n],
          [10n, 6n, 3n],
          [5n, "ae", 1n],
          [9n, "rt_f16_widen_v"],
          [0n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "rt_f16_widen_v half selector in rsi is not proven in {0, 1}"
    ],
    [
      "vscr-neg-f16w-half-tc-ubnd2",
      true,
      xavPolDump(
        "xfn_vscren11",
        0n,
        [
          [0n, "xfn_vscren11"],
          [18n, 5n],
          [1n, 5n, 4n],
          [20n, 0n],
          [12n, 4n, 32n],
          [14n, 7n, 5n, -32n],
          [98n, 7n, 0n, 0n],
          [70n, 6n, 0n],
          [10n, 6n, 2n],
          [5n, "ae", 1n],
          [9n, "rt_f16_widen_v"],
          [0n, 1n],
          [4n, 0n, 7n],
          [1n, 4n, 5n],
          [19n, 5n],
          [21n]
        ]
      ),
      "thread-context pointer passed in rsi to rt_f16_widen_v"
    ]
  ];
}

/** Direct unit checks for vector-scratch CFI memory taint (`cfm`), helper arity/use-mask, and unframed end overlap. */
function xavRunVscrUnitTests() {
  const stCfi = xavAmirStCfi(
    xavAmirMkSt(
      -72n,
      0n,
      3n,
      4096n,
      0n,
      1515543125n,
      0n,
      null,
      0n,
      0n,
      mapPut(new Map(), 7n, -72n),
      new Map(),
      0n,
      0n
    ),
    0n,
    0n,
    null
  );
  const stUnf = xavAmirMkSt(
    -64n,
    0n,
    0n,
    4096n,
    0n,
    1515543125n,
    0n,
    null,
    0n,
    0n,
    mapPut(new Map(), 7n, -16n),
    new Map(),
    0n,
    0n
  );
  const unfErr = xavAmirVecScratchErr(stUnf, 48n, "rt_fma_soft_v2f64", "u_vscr", 0n);
  const [_a, _b, m1, _e] = xavAmirCfiWords([9n, "rt_fma_soft_v2f64"], null, stCfi, 0n, 0n, 1515543125n, new Map(), new Map());
  if ((((xavCfmGet(m1, -72n) & 1n) === 0n) || ((xavCfmGet(m1, -64n) & 1n) === 0n))) {
    return [null, "vscr unit failed: xav-amir-cfi-words did not taint [buf, buf+16) in cfm"];
  } else if ((!((xavAmirRtArity("rt_fma_soft_v2f64") === 1n) &&
    (xavAmirRtArity("rt_fma_soft_v4f32") === 1n) &&
    (xavAmirRtArity("rt_f16_narrow_v") === 1n) &&
    (xavAmirRtArity("rt_f16_widen_v") === 2n) &&
    (xavAmirRtUseMask("rt_fma_soft_v2f64") === 128n) &&
    (xavAmirRtUseMask("rt_f16_widen_v") === 192n)))) {
    return [null, "vscr unit failed: vector scratch helper arity/use-mask mismatch"];
  } else if ((!(al_truthy(xavStrContainsP(unfErr, "unframed vector scratch buffer overlaps saved rbp/caller frame"))))) {
    return [null, ("vscr unit failed: unframed end overlap check missed: " + unfErr)];
  } else {
    return [true, null];
  }
}

