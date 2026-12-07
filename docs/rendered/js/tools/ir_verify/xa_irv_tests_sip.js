// [Alien pure view (js) | 8 fns, 0 structs | 2 effectful]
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
  if ((!(al_equal(errRet, "")))) {
    return errRet;
  } else if ((!(al_equal(errCount, "")))) {
    return errCount;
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

