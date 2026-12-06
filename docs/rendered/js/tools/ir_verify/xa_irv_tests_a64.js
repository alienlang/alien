// [Alien pure view (js) | 14 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Build a 5-element AArch64 MIR dump fixture (no jump-table metadata). */
// local
/** @param {string} fname @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavA64Dump(fname, insts) {
  return [sym("xa-air-a64-mir-dump"), "a64-test", null, null, [[fname, 0n, 32n, true, insts]]];
}

/** Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata. */
// local
/** @param {string} fname @param {readonly unknown[]} insts @param {readonly unknown[]} jtbls @returns {readonly unknown[]} */
function xavA64JtblDump(fname, insts, jtbls) {
  return [sym("xa-air-a64-mir-dump"), "a64-test", null, null, [[fname, 0n, 32n, true, insts, jtbls]]];
}

/** Positive AArch64 MIR fixtures `(name strict-also-p dump)`. */
// local
/** @returns {readonly unknown[]} */
function xavA64PosCases() {
  return [
    [
      "a64-pos-frameless-leaf",
      true,
      xavA64Dump("xfn_a64p1", [[sym("lbl"), "xfn_a64p1"], [sym("add-i"), 0n, 0n, 8n], [sym("dmb-ish")], [sym("ret")]])
    ],
    [
      "a64-pos-framed-cs-call",
      true,
      xavA64Dump("xfn_a64p2", [
        [sym("lbl"), "xfn_a64p2"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 32n],
        [sym("stp-off"), 20n, 19n, 29n, -3n],
        [sym("mov-rr"), 19n, 0n],
        [sym("mov-rr"), 20n, 1n],
        [sym("bl"), "rt_b_cons"],
        [sym("ldp-off"), 20n, 19n, 29n, -3n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-jtbl-cmp-cs",
      true,
      xavA64JtblDump("xfn_a64p3", [
        [sym("lbl"), "xfn_a64p3"],
        [sym("cmp-i"), 0n, 2n],
        [sym("bcond"), "cs", "xjtd_p3"],
        [sym("adr-lbl"), 16n, "xjtbl_p3"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_p3"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("lbl"), "xjtd_p3"],
        [sym("movz"), 0n, 15n, 0n],
        [sym("ret")]
      ], [["xjtbl_p3", "xjta_p3", "xjtd_p3"]])
    ],
    [
      "a64-pos-jtbl-and-bm",
      true,
      xavA64JtblDump("xfn_a64p4", [
        [sym("lbl"), "xfn_a64p4"],
        [sym("and-bm"), 1n, 0n, 0n, 1n],
        [sym("adr-lbl"), 16n, "xjtbl_p4"],
        [sym("ldr-rx"), 16n, 16n, 1n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_p4"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("lbl"), "xjtd_p4"],
        [sym("movz"), 0n, 15n, 0n],
        [sym("ret")]
      ], [["xjtbl_p4", "xjta_p4", "xjtd_p4", "xjtd_p4", "xjtd_p4"]])
    ],
    [
      "a64-pos-heap-bump-alloc",
      true,
      xavA64Dump("xfn_a64p5", [
        [sym("lbl"), "xfn_a64p5"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("add-i"), 16n, 27n, 24n],
        [sym("cmp-r"), 16n, 26n],
        [sym("bcond"), "hi", ".Lslow"],
        [sym("mov-rr"), 0n, 27n],
        [sym("mov-rr"), 27n, 16n],
        [sym("b"), ".Ldone"],
        [sym("lbl"), ".Lslow"],
        [sym("movz"), 0n, 24n, 0n],
        [sym("bl"), "rt_alloc"],
        [sym("lbl"), ".Ldone"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-verified-clo-blr",
      true,
      xavA64Dump("xfn_a64p6", [
        [sym("lbl"), "xfn_a64p6"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lslow"],
        [sym("mov-rr"), 9n, 0n],
        [sym("ldur-x"), 16n, 9n, 4n],
        [sym("blr"), 16n],
        [sym("b"), ".Ldone"],
        [sym("lbl"), ".Lslow"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("lbl"), ".Ldone"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-strict-pure-clo",
      true,
      xavA64Dump("xfn_a64p7", [[sym("lbl"), "xfn_a64p7"], [sym("adr-lbl-add"), 0n, "rt_clo_car", 4n], [sym("ret")]])
    ],
    [
      "a64-pos-tierA-ffi",
      null,
      xavA64Dump("xfn_a64p8", [
        [sym("lbl"), "xfn_a64p8"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "rt_ffi_read_u8"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ]
  ];
}

/** Negative AArch64 MIR fixtures group 1: privileged/system ops, standalone brk, x18, and unvalidated br/blr. */
// local
/** @returns {readonly unknown[]} */
function xavA64NegPrivCases() {
  return [
    [
      "a64-neg-priv-svc",
      null,
      xavA64Dump("xfn_a64n1", [[sym("lbl"), "xfn_a64n1"], [sym("movz"), 8n, 93n, 0n], [sym("svc"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: svc"
    ],
    [
      "a64-neg-priv-hvc",
      null,
      xavA64Dump("xfn_a64n2", [[sym("lbl"), "xfn_a64n2"], [sym("hvc"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: hvc"
    ],
    [
      "a64-neg-priv-smc",
      null,
      xavA64Dump("xfn_a64n3", [[sym("lbl"), "xfn_a64n3"], [sym("smc"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: smc"
    ],
    [
      "a64-neg-priv-msr-tpidr",
      null,
      xavA64Dump("xfn_a64n4", [[sym("lbl"), "xfn_a64n4"], [sym("msr-tpidr"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: msr-tpidr"
    ],
    [
      "a64-neg-priv-mrs-tpidr",
      null,
      xavA64Dump("xfn_a64n5", [[sym("lbl"), "xfn_a64n5"], [sym("mrs-tpidr"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: mrs-tpidr"
    ],
    [
      "a64-neg-priv-dc-cvau",
      null,
      xavA64Dump("xfn_a64n6", [[sym("lbl"), "xfn_a64n6"], [sym("dc-cvau"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: dc-cvau"
    ],
    [
      "a64-neg-standalone-brk",
      null,
      xavA64Dump("xfn_a64n7", [[sym("lbl"), "xfn_a64n7"], [sym("brk"), 0n], [sym("ret")]]),
      "forbidden standalone brk"
    ],
    [
      "a64-neg-write-x18",
      null,
      xavA64Dump("xfn_a64n8", [[sym("lbl"), "xfn_a64n8"], [sym("movz"), 18n, 1n, 0n], [sym("ret")]]),
      "forbidden write to platform register x18"
    ],
    [
      "a64-neg-unvalidated-br",
      null,
      xavA64Dump("xfn_a64n9", [[sym("lbl"), "xfn_a64n9"], [sym("br"), 0n]]),
      "unvalidated indirect branch br x0"
    ],
    [
      "a64-neg-unvalidated-blr",
      null,
      xavA64Dump("xfn_a64n10", [
        [sym("lbl"), "xfn_a64n10"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("blr"), 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unvalidated indirect call blr x0"
    ]
  ];
}

/** Negative AArch64 MIR fixtures group 2: stack alignment, frame pairing, below-SP writes, x29/x30 & callee-saved. */
// local
/** @returns {readonly unknown[]} */
function xavA64NegFrameCases() {
  return [
    [
      "a64-neg-unaligned-sp",
      null,
      xavA64Dump("xfn_a64n11", [
        [sym("lbl"), "xfn_a64n11"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 8n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unaligned stack pointer sp"
    ],
    [
      "a64-neg-write-below-sp",
      null,
      xavA64Dump("xfn_a64n12", [[sym("lbl"), "xfn_a64n12"], [sym("stur-x"), 0n, 31n, -8n], [sym("ret")]]),
      "write below stack pointer sp"
    ],
    [
      "a64-neg-x29-clobber-saved-lr",
      null,
      xavA64Dump("xfn_a64n13", [
        [sym("lbl"), "xfn_a64n13"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-x"), 0n, 29n, 8n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "overwrites saved x29/x30"
    ],
    [
      "a64-neg-x29-below-sp",
      null,
      xavA64Dump("xfn_a64n14", [
        [sym("lbl"), "xfn_a64n14"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-x"), 0n, 29n, -32n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "write below stack pointer sp"
    ],
    [
      "a64-neg-corrupt-x29",
      null,
      xavA64Dump("xfn_a64n15", [[sym("lbl"), "xfn_a64n15"], [sym("movz"), 29n, 0n, 0n], [sym("ret")]]),
      "corrupted frame pointer x29"
    ],
    [
      "a64-neg-corrupt-x30",
      null,
      xavA64Dump("xfn_a64n16", [[sym("lbl"), "xfn_a64n16"], [sym("movz"), 30n, 0n, 0n], [sym("ret")]]),
      "corrupted link register x30"
    ],
    [
      "a64-neg-unbalanced-ret",
      null,
      xavA64Dump("xfn_a64n17", [
        [sym("lbl"), "xfn_a64n17"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ret")]
      ]),
      "unbalanced x29/x30 frame"
    ],
    [
      "a64-neg-call-unsaved-x30",
      null,
      xavA64Dump("xfn_a64n18", [[sym("lbl"), "xfn_a64n18"], [sym("bl"), "rt_b_cons"], [sym("ret")]]),
      "clobbers unsaved link register x30"
    ],
    [
      "a64-neg-unrestored-x19",
      null,
      xavA64Dump("xfn_a64n19", [
        [sym("lbl"), "xfn_a64n19"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("movz"), 19n, 42n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register"
    ]
  ];
}

/** Negative AArch64 MIR fixtures group 3: heap/TC integrity (x26/x27/x28), Tier A/B call policy, and branches/jtbls. */
// local
/** @returns {readonly unknown[]} */
function xavA64NegPolicyCases() {
  return [
    [
      "a64-neg-clobber-x28",
      null,
      xavA64Dump("xfn_a64n20", [[sym("lbl"), "xfn_a64n20"], [sym("movz"), 28n, 0n, 0n], [sym("ret")]]),
      "forbidden modification of TC register x28"
    ],
    [
      "a64-neg-private-tc-store",
      null,
      xavA64Dump("xfn_a64n21", [[sym("lbl"), "xfn_a64n21"], [sym("str-x"), 0n, 28n, 504n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + 504]"
    ],
    [
      "a64-neg-clobber-x26",
      null,
      xavA64Dump("xfn_a64n22", [[sym("lbl"), "xfn_a64n22"], [sym("movz"), 26n, 0n, 0n], [sym("ret")]]),
      "forbidden modification of heap-limit register x26"
    ],
    [
      "a64-neg-corrupt-x27",
      null,
      xavA64Dump("xfn_a64n23", [[sym("lbl"), "xfn_a64n23"], [sym("movz"), 27n, 0n, 0n], [sym("ret")]]),
      "corrupted heap pointer x27"
    ],
    [
      "a64-neg-unaligned-x27",
      null,
      xavA64Dump("xfn_a64n24", [[sym("lbl"), "xfn_a64n24"], [sym("add-i"), 27n, 27n, 3n], [sym("ret")]]),
      "unaligned or non-positive heap pointer bump on x27"
    ],
    [
      "a64-neg-unguarded-x27-mov",
      null,
      xavA64Dump("xfn_a64n25", [[sym("lbl"), "xfn_a64n25"], [sym("add-i"), 16n, 27n, 24n], [sym("mov-rr"), 27n, 16n], [sym("ret")]]),
      "corrupted heap pointer x27"
    ],
    [
      "a64-neg-call-rt-pal",
      null,
      xavA64Dump("xfn_a64n26", [
        [sym("lbl"), "xfn_a64n26"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "rt_pal_mprotect"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "non-user-callable runtime routine: rt_pal_mprotect"
    ],
    [
      "a64-neg-call-rt-gc-run",
      null,
      xavA64Dump("xfn_a64n27", [
        [sym("lbl"), "xfn_a64n27"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "rt_gc_run"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "non-user-callable runtime routine: rt_gc_run"
    ],
    [
      "a64-neg-strict-write-file",
      true,
      xavA64Dump("xfn_a64n28", [
        [sym("lbl"), "xfn_a64n28"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "rt_b_write_file"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
    ],
    [
      "a64-neg-strict-ffi",
      true,
      xavA64Dump("xfn_a64n29", [
        [sym("lbl"), "xfn_a64n29"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "rt_ffi_read_u8"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
    ],
    [
      "a64-neg-strict-clo-write",
      true,
      xavA64Dump("xfn_a64n30", [[sym("lbl"), "xfn_a64n30"], [sym("adr-lbl-add"), 0n, "rt_clo_write_file", 4n], [sym("ret")]]),
      "forbidden adr-lbl of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
    ],
    [
      "a64-neg-strict-cross-unit",
      true,
      xavA64Dump("xfn_a64n31", [
        [sym("lbl"), "xfn_a64n31"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "xfn_external_unverified"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden cross-unit call/jump under --strict-unpriv: xfn_external_unverified"
    ],
    [
      "a64-neg-undef-local-br",
      null,
      xavA64Dump("xfn_a64n32", [[sym("lbl"), "xfn_a64n32"], [sym("b"), ".Lmissing_target"]]),
      "branch to undefined local label: .Lmissing_target"
    ],
    [
      "a64-neg-jtbl-oob",
      null,
      xavA64JtblDump("xfn_a64n33", [
        [sym("lbl"), "xfn_a64n33"],
        [sym("cmp-i"), 0n, 3n],
        [sym("bcond"), "cs", "xjtd_n33"],
        [sym("adr-lbl"), 16n, "xjtbl_n33"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_n33"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("lbl"), "xjtd_n33"],
        [sym("movz"), 0n, 15n, 0n],
        [sym("ret")]
      ], [["xjtbl_n33", "xjta_n33", "xjtd_n33"]]),
      "exceeds table span 2"
    ],
    [
      "a64-neg-jtbl-signed-ge",
      null,
      xavA64JtblDump("xfn_a64n34", [
        [sym("lbl"), "xfn_a64n34"],
        [sym("cmp-i"), 0n, 2n],
        [sym("bcond"), "ge", "xjtd_n34"],
        [sym("adr-lbl"), 16n, "xjtbl_n34"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_n34"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("lbl"), "xjtd_n34"],
        [sym("movz"), 0n, 15n, 0n],
        [sym("ret")]
      ], [["xjtbl_n34", "xjta_n34", "xjtd_n34"]]),
      "not proven in [0, 2)"
    ],
    [
      "a64-neg-jtbl-nometa",
      null,
      xavA64Dump("xfn_a64n35", [
        [sym("lbl"), "xfn_a64n35"],
        [sym("movz"), 0n, 0n, 0n],
        [sym("adr-lbl"), 16n, "xjtbl_n35"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_n35"],
        [sym("ret")]
      ]),
      "missing jump-table metadata for xjtbl_n35"
    ],
    [
      "a64-neg-fp-copy-clobber-lr",
      null,
      xavA64Dump("xfn_a64n36", [
        [sym("lbl"), "xfn_a64n36"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("add-i"), 17n, 29n, 8n],
        [sym("str-x"), 0n, 17n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "overwrites saved x29/x30"
    ],
    [
      "a64-neg-fp-copy-below-sp",
      null,
      xavA64Dump("xfn_a64n37", [
        [sym("lbl"), "xfn_a64n37"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("sub-i"), 17n, 29n, 512n],
        [sym("str-x"), 0n, 17n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "write below stack pointer sp"
    ],
    [
      "a64-neg-tc-copy-private-store",
      null,
      xavA64Dump("xfn_a64n38", [
        [sym("lbl"), "xfn_a64n38"],
        [sym("add-i"), 17n, 28n, 504n],
        [sym("str-x"), 0n, 17n, 0n],
        [sym("ret")]
      ]),
      "forbidden write to private TC slot [x28 + 504]"
    ],
    [
      "a64-neg-adr-str-rt-global",
      null,
      xavA64Dump("xfn_a64n39", [[sym("lbl"), "xfn_a64n39"], [sym("adr-str-x"), 0n, 17n, "rt_sa_main_tc"], [sym("ret")]]),
      "forbidden adr-str-x to non-global/counter label: rt_sa_main_tc"
    ]
  ];
}

/** Negative AArch64 MIR fixtures group 4: adversarial red-team hardening (C1-C4, H1-H3, M1-M4). */
// local
/** @returns {readonly unknown[]} */
function xavA64NegHardeningCases() {
  return [
    [
      "a64-neg-c1-stp-pre-x28",
      null,
      xavA64Dump("xfn_a64c1a", [[sym("lbl"), "xfn_a64c1a"], [sym("stp-pre"), 0n, 1n, 28n, 8n], [sym("ret")]]),
      "forbidden stp-pre writeback on non-sp base x28"
    ],
    [
      "a64-neg-c1-ldp-post-x28",
      null,
      xavA64Dump("xfn_a64c1b", [[sym("lbl"), "xfn_a64c1b"], [sym("ldp-post"), 0n, 1n, 28n, 2n], [sym("ret")]]),
      "forbidden ldp-post writeback on non-sp base x28"
    ],
    [
      "a64-neg-c2-launder-orr-x28",
      null,
      xavA64Dump("xfn_a64c2a", [
        [sym("lbl"), "xfn_a64c2a"],
        [sym("orr-r"), 0n, 31n, 28n],
        [sym("str-x"), 1n, 0n, 504n],
        [sym("ret")]
      ]),
      "store through unknown-offset frame/TC pointer x0"
    ],
    [
      "a64-neg-c2-launder-add-lsl-x28",
      null,
      xavA64Dump("xfn_a64c2b", [
        [sym("lbl"), "xfn_a64c2b"],
        [sym("movz"), 1n, 0n, 0n],
        [sym("add-r-lsl"), 0n, 28n, 1n, 0n],
        [sym("str-x"), 1n, 0n, 504n],
        [sym("ret")]
      ]),
      "store through unknown-offset frame/TC pointer x0"
    ],
    [
      "a64-neg-c2-launder-csel-x29",
      null,
      xavA64Dump("xfn_a64c2c", [
        [sym("lbl"), "xfn_a64c2c"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("csel"), 0n, 29n, 1n, "eq"],
        [sym("str-x"), 2n, 0n, 8n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "store through unknown-offset frame/TC pointer x0"
    ],
    [
      "a64-neg-c2-launder-fmov-x28",
      null,
      xavA64Dump("xfn_a64c2d", [
        [sym("lbl"), "xfn_a64c2d"],
        [sym("fmov-dx"), 0n, 28n],
        [sym("fmov-xd"), 1n, 0n],
        [sym("str-x"), 2n, 1n, 504n],
        [sym("ret")]
      ]),
      "forbidden move of TC/frame/stack pointer into FP/SIMD"
    ],
    [
      "a64-neg-c2-escape-x28-mem",
      null,
      xavA64Dump("xfn_a64c2e", [[sym("lbl"), "xfn_a64c2e"], [sym("str-x"), 28n, 0n, 0n], [sym("ret")]]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-c2-tc-base-reload",
      null,
      xavA64Dump("xfn_a64c2f", [
        [sym("lbl"), "xfn_a64c2f"],
        [sym("ldr-x"), 0n, 28n, 0n],
        [sym("str-x"), 1n, 0n, 504n],
        [sym("ret")]
      ]),
      "store through unknown-offset frame/TC pointer x0"
    ],
    [
      "a64-neg-c3-unframed-sp-alias",
      null,
      xavA64Dump("xfn_a64c3", [[sym("lbl"), "xfn_a64c3"], [sym("mov-rr"), 0n, 31n], [sym("stur-x"), 1n, 0n, -16n], [sym("ret")]]),
      "write below stack pointer sp"
    ],
    [
      "a64-neg-c4-onesided-ptr-merge",
      null,
      xavA64Dump("xfn_a64c4", [
        [sym("lbl"), "xfn_a64c4"],
        [sym("cbz"), 1n, ".Lc4_b"],
        [sym("movz"), 0n, 0n, 0n],
        [sym("b"), ".Lc4_m"],
        [sym("lbl"), ".Lc4_b"],
        [sym("mov-rr"), 0n, 28n],
        [sym("lbl"), ".Lc4_m"],
        [sym("str-x"), 2n, 0n, 504n],
        [sym("ret")]
      ]),
      "store through unknown-offset frame/TC pointer x0"
    ],
    [
      "a64-neg-h1-sp-clobber-saved-fp",
      null,
      xavA64Dump("xfn_a64h1a", [
        [sym("lbl"), "xfn_a64h1a"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("str-x"), 0n, 31n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "overwrites saved x29/x30 or caller frame"
    ],
    [
      "a64-neg-h1-sp-clobber-cs-save",
      null,
      xavA64Dump("xfn_a64h1b", [
        [sym("lbl"), "xfn_a64h1b"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-x"), 19n, 29n, -16n],
        [sym("movz"), 19n, 99n, 0n],
        [sym("str-x"), 0n, 31n, 0n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register"
    ],
    [
      "a64-neg-h2-unk-x2-store",
      null,
      xavA64Dump("xfn_a64h2", [[sym("lbl"), "xfn_a64h2"], [sym("orr-r"), 2n, 31n, 28n], [sym("str-x"), 0n, 2n, 0n], [sym("ret")]]),
      "store through unknown-offset frame/TC pointer x2"
    ],
    [
      "a64-neg-h3-flag-sp-escape",
      null,
      xavA64Dump("xfn_a64h3a", [
        [sym("lbl"), "xfn_a64h3a"],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, ".Lh3a"],
        [sym("ldr-x"), 29n, 9n, 8n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ret")],
        [sym("lbl"), ".Lh3a"],
        [sym("ret")]
      ]),
      "corrupted frame pointer x29"
    ],
    [
      "a64-neg-h3-fake-unwind-tail",
      null,
      xavA64Dump("xfn_a64h3b", [
        [sym("lbl"), "xfn_a64h3b"],
        [sym("ldr-x"), 29n, 9n, 8n],
        [sym("ldr-x"), 16n, 9n, 16n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ldr-x"), 16n, 9n, 24n],
        [sym("br"), 16n]
      ]),
      "catch unwind tail without verified non-null catch-top in x9"
    ],
    [
      "a64-neg-m1-unchecked-x27-bump",
      null,
      xavA64Dump("xfn_a64m1", [[sym("lbl"), "xfn_a64m1"], [sym("add-i"), 27n, 27n, 16n], [sym("ret")]]),
      "unchecked heap pointer bump on x27 without x26 limit proof"
    ],
    [
      "a64-neg-m3-paciasp",
      null,
      xavA64Dump("xfn_a64m3a", [[sym("lbl"), "xfn_a64m3a"], [sym("paciasp")], [sym("ret")]]),
      "forbidden privileged/system instruction: paciasp"
    ],
    [
      "a64-neg-m3-autiasp",
      null,
      xavA64Dump("xfn_a64m3b", [[sym("lbl"), "xfn_a64m3b"], [sym("autiasp")], [sym("ret")]]),
      "forbidden privileged/system instruction: autiasp"
    ],
    [
      "a64-neg-m3-bti",
      null,
      xavA64Dump("xfn_a64m3c", [[sym("lbl"), "xfn_a64m3c"], [sym("bti")], [sym("ret")]]),
      "forbidden privileged/system instruction: bti"
    ],
    [
      "a64-neg-m3-retaa",
      null,
      xavA64Dump("xfn_a64m3d", [[sym("lbl"), "xfn_a64m3d"], [sym("retaa")]]),
      "forbidden privileged/system instruction: retaa"
    ],
    [
      "a64-neg-m3-braa",
      null,
      xavA64Dump("xfn_a64m3e", [[sym("lbl"), "xfn_a64m3e"], [sym("braa"), 0n, 1n]]),
      "forbidden privileged/system instruction: braa"
    ],
    [
      "a64-neg-m3-dc-zva",
      null,
      xavA64Dump("xfn_a64m3f", [[sym("lbl"), "xfn_a64m3f"], [sym("dc-zva"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: dc-zva"
    ],
    [
      "a64-neg-m3-dc-civac",
      null,
      xavA64Dump("xfn_a64m3g", [[sym("lbl"), "xfn_a64m3g"], [sym("dc-civac"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: dc-civac"
    ],
    [
      "a64-neg-m3-mrs-cntvct",
      null,
      xavA64Dump("xfn_a64m3h", [[sym("lbl"), "xfn_a64m3h"], [sym("mrs-cntvct"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: mrs-cntvct"
    ],
    [
      "a64-neg-m3-sys",
      null,
      xavA64Dump("xfn_a64m3i", [[sym("lbl"), "xfn_a64m3i"], [sym("sys"), 0n, 0n, 0n, 0n], [sym("ret")]]),
      "forbidden privileged/system instruction: sys"
    ],
    [
      "a64-neg-m4-and-bm-sp",
      null,
      xavA64Dump("xfn_a64m4", [[sym("lbl"), "xfn_a64m4"], [sym("and-bm"), 31n, 0n, 0n, 3n], [sym("ret")]]),
      "invalid logical bitmask operand (rd=31 writes sp)"
    ],
    [
      "a64-neg-tc-wide-stp-spill",
      null,
      xavA64Dump("xfn_a64tw", [[sym("lbl"), "xfn_a64tw"], [sym("stp-q-off"), 0n, 1n, 28n, 16n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + 256]"
    ],
    [
      "a64-neg-clo-self-clobber-and",
      null,
      xavA64Dump("xfn_a64csc", [
        [sym("lbl"), "xfn_a64csc"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("and-bm"), 0n, 0n, 0n, 2n],
        [sym("cmp-i"), 0n, 4n],
        [sym("bcond"), "ne", ".Lbad"],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("blr"), 16n],
        [sym("lbl"), ".Lbad"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unvalidated indirect call blr x16"
    ]
  ];
}

/** Negative AArch64 MIR fixtures group 5: Round-2 adversarial fixes (A-1..A-3, B-H1, B-H2). */
// local
/** @returns {readonly unknown[]} */
function xavA64NegRound2Cases() {
  return [
    [
      "a64-neg-a1-crec-merge-launder",
      null,
      xavA64Dump("xfn_a64a1", [
        [sym("lbl"), "xfn_a64a1"],
        [sym("cbz"), 1n, ".La1_b"],
        [sym("movz"), 17n, 8704n, 0n],
        [sym("add-r"), 2n, 28n, 17n],
        [sym("b"), ".La1_m"],
        [sym("lbl"), ".La1_b"],
        [sym("movz"), 2n, 0n, 0n],
        [sym("lbl"), ".La1_m"],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
      "store through unknown-offset frame/TC pointer x2"
    ],
    [
      "a64-neg-a2-adr-str-escape-x28",
      null,
      xavA64Dump("xfn_a64a2", [[sym("lbl"), "xfn_a64a2"], [sym("adr-str-x"), 28n, 17n, "xglb_leak"], [sym("ret")]]),
      "forbidden adr-str-x escaping TC/frame/stack pointer"
    ],
    [
      "a64-neg-a3-casal-clobber-x28",
      null,
      xavA64Dump("xfn_a64a3a", [[sym("lbl"), "xfn_a64a3a"], [sym("casal-x"), 28n, 0n, 1n], [sym("ret")]]),
      "forbidden modification of TC register x28"
    ],
    [
      "a64-neg-a3-casal-clobber-x19",
      null,
      xavA64Dump("xfn_a64a3c", [[sym("lbl"), "xfn_a64a3c"], [sym("casal-x"), 19n, 0n, 1n], [sym("ret")]]),
      "unrestored callee-saved register"
    ],
    [
      "a64-neg-a3-casal-escape-x28",
      null,
      xavA64Dump("xfn_a64a3b", [[sym("lbl"), "xfn_a64a3b"], [sym("casal-x"), 0n, 28n, 1n], [sym("ret")]]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-bh1-stale-hp-pre",
      null,
      xavA64Dump("xfn_a64bh1", [
        [sym("lbl"), "xfn_a64bh1"],
        [sym("add-i"), 16n, 27n, 2048n],
        [sym("cmp-r"), 16n, 26n],
        [sym("bcond"), "hi", ".Lbh1_s"],
        [sym("add-i"), 27n, 27n, 2048n],
        [sym("cmp-r"), 16n, 26n],
        [sym("bcond"), "hi", ".Lbh1_s"],
        [sym("add-i"), 27n, 27n, 2048n],
        [sym("ret")],
        [sym("lbl"), ".Lbh1_s"],
        [sym("ret")]
      ]),
      "unchecked heap pointer bump on x27 without x26 limit proof"
    ],
    [
      "a64-neg-bh2-clobber-saved-x9",
      null,
      xavA64Dump("xfn_a64bh2", [
        [sym("lbl"), "xfn_a64bh2"],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, ".Lbh2_z"],
        [sym("stp-pre"), 9n, 30n, 31n, -2n],
        [sym("str-x"), 0n, 31n, 0n],
        [sym("ldp-post"), 9n, 30n, 31n, 2n],
        [sym("ldr-x"), 29n, 9n, 8n],
        [sym("ldr-x"), 16n, 9n, 16n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ldr-x"), 16n, 9n, 24n],
        [sym("br"), 16n],
        [sym("lbl"), ".Lbh2_z"],
        [sym("ret")]
      ]),
      "catch unwind tail without verified non-null catch-top in x9"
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
    al_truthy(xavFileExistsP("lib/exp/json_scan.aln")) &&
    al_truthy(xavFileExistsP("lib/exp/json.aln"))))) {
    return [null, 0n, 0n, null, "missing real AArch64 self-test source file"];
  } else {
    const osSrc = bytesConcat([readFile("lib/exp/json_scan.aln"), "\n", readFile("lib/exp/json.aln"), "\n", readFile(osPath)]);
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

/**
 * Run the complete AArch64 MIR verifier self-test suite (positives + 73 negatives + real compiled dumps).
 * Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
 */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtA @caps (!fs !exec !try) @returns {readonly unknown[]} */
function xavRunA64Selftest(comp, td, rtA, verbose) {
  const rtB = xavMakeRtTablesOpts(true);
  const negs = append(
    xavA64NegPrivCases(),
    append(
      xavA64NegFrameCases(),
      append(xavA64NegPolicyCases(), append(xavA64NegHardeningCases(), xavA64NegRound2Cases()))
    )
  );
  const [okp, np, errp] = xavA64RunPosLoop(xavA64PosCases(), rtA, rtB, 0n);
  if ((okp === null)) {
    return [null, 0n, np, null, errp];
  } else {
    const [okn, nn, errn] = xavA64RunNegLoop(negs, rtA, rtB, 0n);
    if ((okn === null)) {
      return [null, nn, np, null, errn];
    } else {
      const [okr, rf, ri, logs, errr] = xavA64RunRealDumps(comp, td, rtA, rtB, verbose);
      if ((okr === null)) {
        return [null, nn, np, logs, errr];
      } else {
        return [true, nn, np, logs, ("a64_fns=" + al_str(rf) + " a64_insts=" + al_str(ri))];
      }
    }
  }
}

