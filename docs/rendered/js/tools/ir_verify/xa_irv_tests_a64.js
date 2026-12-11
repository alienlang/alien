// [Alien pure view (js) | 68 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Build a 5-element AArch64 MIR dump fixture (no jump-table metadata). */
// local
/** @param {string} fname @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavA64Dump(fname, insts) {
  return [sym("xa-air-a64-mir-dump"), "a64-test", null, null, [[fname, 0n, 32n, true, insts]]];
}

/** Build a two-function AArch64 MIR dump fixture (a verified sibling entry `xfn_w6sib` for tail-guard / closure targets). */
// local
/** @param {string} fname @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavA64Dump2(fname, insts) {
  return [
    sym("xa-air-a64-mir-dump"),
    "a64-test",
    null,
    null,
    [
      [fname, 0n, 32n, true, insts],
      ["xfn_w6sib", 0n, 32n, true, [[sym("lbl"), "xfn_w6sib"], [sym("ret")]]]
    ]
  ];
}

/** Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata. */
// local
/** @param {string} fname @param {readonly unknown[]} insts @param {readonly unknown[]} jtbls @returns {readonly unknown[]} */
function xavA64JtblDump(fname, insts, jtbls) {
  return [sym("xa-air-a64-mir-dump"), "a64-test", null, null, [[fname, 0n, 32n, true, insts, jtbls]]];
}

/** Drive the shared ACR policy through the AArch64 verifier's direct call path. */
// local
/** @param {string} tgt @returns {readonly unknown[]} */
function xavA64AcrCall(tgt) {
  return xavA64Dump("xfn_a64_acr_policy", append(
    [
      [sym("lbl"), "xfn_a64_acr_policy"],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n]
    ],
    cons(
      [sym("bl"), tgt],
      [[sym("mov-rr"), 31n, 29n], [sym("ldp-post"), 29n, 30n, 31n, 2n], [sym("ret")]]
    )
  ));
}

/** Check AArch64 label admission only. The shared policy test asserts the arity table separately. */
// local
/** @param {readonly [string, bigint][]} specs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavA64AcrPos(specs, acc) {
  if ((specs === null)) {
    return acc;
  } else {
    const tgt = head(head(specs));
    return xavA64AcrPos(tail(specs), cons([("a64-acr-public-" + tgt), null, xavA64AcrCall(tgt)], acc));
  }
}

/** Check that AArch64 cannot call the same internal labels rejected on x86-64. */
// local
/** @param {readonly string[]} targets @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavA64AcrNeg(targets, acc) {
  if ((targets === null)) {
    return acc;
  } else {
    const tgt = head(targets);
    return xavA64AcrNeg(tail(targets), cons(
      [
        ("a64-acr-internal-" + tgt),
        null,
        xavA64AcrCall(tgt),
        ("non-user-callable runtime routine: " + tgt)
      ],
      acc
    ));
  }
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
    ],
    [
      "a64-pos-strict-u64-helpers",
      true,
      xavA64Dump("xfn_a64p9", [
        [sym("lbl"), "xfn_a64p9"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "rt_w1d_val_to_low_u64"],
        [sym("bl"), "rt_w1d_u64_to_val"],
        [sym("adr-lbl-add"), 0n, "rt_clo_u64_add", 4n],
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
      true,
      xavA64Dump("xfn_a64n2", [[sym("lbl"), "xfn_a64n2"], [sym("hvc"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction under --strict-unpriv: hvc"
    ],
    [
      "a64-neg-priv-smc",
      true,
      xavA64Dump("xfn_a64n3", [[sym("lbl"), "xfn_a64n3"], [sym("smc"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction under --strict-unpriv: smc"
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
    ],
    [
      "a64-neg-d4a-mrs-disallowed-sysreg",
      null,
      xavA64Dump("xfn_a64n11", [[sym("lbl"), "xfn_a64n11"], [sym("mrs-sysreg"), 0n, 16512n], [sym("ret")]]),
      "disallowed mrs-sysreg encoding: 16512"
    ],
    [
      "a64-neg-d4a-msr-readonly-sysreg",
      null,
      xavA64Dump("xfn_a64n12", [[sym("lbl"), "xfn_a64n12"], [sym("msr-sysreg"), 0n, 22816n], [sym("ret")]]),
      "disallowed msr-sysreg encoding: 22816"
    ],
    [
      "a64-neg-d4a-msr-from-x28",
      null,
      xavA64Dump("xfn_a64n13", [[sym("lbl"), "xfn_a64n13"], [sym("msr-sysreg"), 28n, 24345n], [sym("ret")]]),
      "forbidden msr-sysreg from x28"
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
      true,
      xavA64Dump("xfn_a64m3g", [[sym("lbl"), "xfn_a64m3g"], [sym("dc-civac"), 0n], [sym("ret")]]),
      "forbidden privileged/system instruction under --strict-unpriv: dc-civac"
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
      "unverified catch record field store at [x28 + 8704]"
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
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ]
  ];
}

/**
 * Negative AArch64 MIR fixtures group 6 (B4 red-team, part 1): the B4-1 ldp-post x29/x30 reload and B4-3 catch
 * record head fixes, then LSE/exclusive/indexed stores, TC span edges, sp arithmetic and frame pairing shapes.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegB4CasesA() {
  return [
    [
      "a64-neg-b4-ldp-post-x30",
      null,
      xavA64Dump("xfn_b4n1", [
        [sym("lbl"), "xfn_b4n1"],
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-post"), 1n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ],
    [
      "a64-neg-b4-ldp-post-x29",
      null,
      xavA64Dump("xfn_b4n2", [
        [sym("lbl"), "xfn_b4n2"],
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-post"), 29n, 2n, 31n, 2n],
        [sym("ret")]
      ]),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ],
    [
      "a64-neg-b4-ldp-post-9-30-unverified",
      null,
      xavA64Dump("xfn_b4n3", [
        [sym("lbl"), "xfn_b4n3"],
        [sym("stp-pre"), 9n, 0n, 31n, -2n],
        [sym("ldp-post"), 9n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "ldp-post reloads x29/x30 from an unverified stack slot"
    ],
    [
      "a64-neg-b4-fps-unframed-clobber-lr",
      true,
      xavA64Dump("xfn_b4r1", [
        [sym("lbl"), "xfn_b4r1"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("str-x"), 0n, 31n, 8n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "store overwrites saved x29/x30 or caller frame"
    ],
    [
      "a64-neg-b4-forge-initial-frame-handler",
      true,
      xavA64Dump("xfn_b4r2", [
        [sym("lbl"), "xfn_b4r2"],
        [sym("add-i12"), 1n, 28n, 2n],
        [sym("add-i"), 1n, 1n, 512n],
        [sym("str-x"), 0n, 1n, 24n],
        [sym("str-x"), 1n, 28n, 208n],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, ".Lb4r2"],
        [sym("ldr-x"), 29n, 9n, 8n],
        [sym("ldr-x"), 16n, 9n, 16n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ldr-x"), 16n, 9n, 24n],
        [sym("br"), 16n],
        [sym("lbl"), ".Lb4r2"],
        [sym("ret")]
      ]),
      "unverified catch record field store at [x28 + 8728]"
    ],
    [
      "a64-neg-b4-catch-top-integer",
      true,
      xavA64Dump("xfn_b4r3", [
        [sym("lbl"), "xfn_b4r3"],
        [sym("movz"), 0n, 4660n, 0n],
        [sym("str-x"), 0n, 28n, 208n],
        [sym("ret")]
      ]),
      "catch top [x28 + 208] set to an unverified catch record"
    ],
    [
      "a64-neg-b4-catch-top-str-w-212",
      true,
      xavA64Dump("xfn_b4r6", [
        [sym("lbl"), "xfn_b4r6"],
        [sym("movz"), 0n, 4660n, 0n],
        [sym("str-w"), 0n, 28n, 212n],
        [sym("ret")]
      ]),
      "forbidden write to private TC slot [x28 + 212]"
    ],
    [
      "a64-neg-b4-catch-top-str-b-209",
      true,
      xavA64Dump("xfn_b4r7", [[sym("lbl"), "xfn_b4r7"], [sym("movz"), 0n, 52n, 0n], [sym("str-b"), 0n, 28n, 209n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + 209]"
    ],
    [
      "a64-neg-b4-catch-top-stur-204",
      true,
      xavA64Dump("xfn_b4r8", [[sym("lbl"), "xfn_b4r8"], [sym("movz"), 0n, 52n, 0n], [sym("stur-x"), 0n, 28n, 204n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + 204]"
    ],
    [
      "a64-neg-b4-crec-handler-integer",
      true,
      xavA64Dump("xfn_b4r4", [
        [sym("lbl"), "xfn_b4r4"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("add-i"), 10n, 9n, 32n],
        [sym("movz"), 12n, 63392n, 0n],
        [sym("add-r"), 11n, 28n, 12n],
        [sym("cmp-r"), 10n, 11n],
        [sym("bcond"), "cs", ".Lb4r4"],
        [sym("movz"), 0n, 4660n, 0n],
        [sym("str-x"), 9n, 10n, 0n],
        [sym("str-x"), 29n, 10n, 8n],
        [sym("mov-rr"), 12n, 31n],
        [sym("str-x"), 12n, 10n, 16n],
        [sym("str-x"), 0n, 10n, 24n],
        [sym("str-x"), 10n, 28n, 208n],
        [sym("lbl"), ".Lb4r4"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "catch record field store outside the verified catch-enter sequence"
    ],
    [
      "a64-neg-b4-stp-head-wrong-field",
      true,
      xavA64Dump("xfn_b4r5", [
        [sym("lbl"), "xfn_b4r5"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i12"), 2n, 28n, 2n],
        [sym("add-i"), 2n, 2n, 528n],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unverified catch record field store at [x28 + 8720]"
    ],
    [
      "a64-neg-b4-crec-stp-head-plain",
      true,
      xavA64Dump("xfn_b4n4", [
        [sym("lbl"), "xfn_b4n4"],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("movz"), 12n, 63392n, 0n],
        [sym("add-r"), 11n, 28n, 12n],
        [sym("cmp-r"), 2n, 11n],
        [sym("bcond"), "cs", ".Lf"],
        [sym("movz"), 0n, 5n, 0n],
        [sym("stp-off"), 0n, 29n, 2n, 0n],
        [sym("lbl"), ".Lf"],
        [sym("ret")]
      ]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-b4-crec-stp-head-not-fp",
      true,
      xavA64Dump("xfn_b4n5", [
        [sym("lbl"), "xfn_b4n5"],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("movz"), 12n, 63392n, 0n],
        [sym("add-r"), 11n, 28n, 12n],
        [sym("cmp-r"), 2n, 11n],
        [sym("bcond"), "cs", ".Lf"],
        [sym("stp-off"), 1n, 29n, 2n, 1n],
        [sym("lbl"), ".Lf"],
        [sym("ret")]
      ]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-b4-stlxr-x28",
      null,
      xavA64Dump("xfn_b4n6", [[sym("lbl"), "xfn_b4n6"], [sym("stlxr-x"), 1n, 0n, 28n], [sym("ret")]]),
      "forbidden indexed/atomic store through frame/stack/TC base x28"
    ],
    [
      "a64-neg-b4-ldaddal-sp",
      null,
      xavA64Dump("xfn_b4n7", [[sym("lbl"), "xfn_b4n7"], [sym("ldaddal-x"), 0n, 1n, 31n], [sym("ret")]]),
      "forbidden indexed/atomic store through frame/stack/TC base x31"
    ],
    [
      "a64-neg-b4-swpal-x29",
      null,
      xavA64Dump("xfn_b4n8", [
        [sym("lbl"), "xfn_b4n8"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("swpal-x"), 0n, 1n, 29n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden indexed/atomic store through frame/stack/TC base x29"
    ],
    [
      "a64-neg-b4-str-rx-sp",
      null,
      xavA64Dump("xfn_b4n9", [[sym("lbl"), "xfn_b4n9"], [sym("str-rx"), 0n, 31n, 1n, 0n], [sym("ret")]]),
      "forbidden indexed/atomic store through frame/stack/TC base x31"
    ],
    [
      "a64-neg-b4-stur-neg-tc",
      null,
      xavA64Dump("xfn_b4n10", [[sym("lbl"), "xfn_b4n10"], [sym("stur-x"), 0n, 28n, -8n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + -8]"
    ],
    [
      "a64-neg-b4-tc-pair-span",
      null,
      xavA64Dump("xfn_b4n11", [[sym("lbl"), "xfn_b4n11"], [sym("stp-off"), 0n, 1n, 28n, 32n], [sym("ret")]]),
      "forbidden write to private TC slot [x28 + 256]"
    ],
    [
      "a64-neg-b4-sp-add-ext-dyn",
      null,
      xavA64Dump("xfn_b4n12", [[sym("lbl"), "xfn_b4n12"], [sym("add-ext"), 31n, 31n, 0n], [sym("ret")]]),
      "unknown dynamic sp adjustment"
    ],
    [
      "a64-neg-b4-sp-mov-rr",
      null,
      xavA64Dump("xfn_b4n13", [[sym("lbl"), "xfn_b4n13"], [sym("mov-rr"), 31n, 0n], [sym("ret")]]),
      "untracked modification of sp"
    ],
    [
      "a64-neg-b4-sp-from-gpr",
      null,
      xavA64Dump("xfn_b4n14", [[sym("lbl"), "xfn_b4n14"], [sym("add-i"), 31n, 0n, 16n], [sym("ret")]]),
      "sp set from non-sp base register"
    ],
    [
      "a64-neg-b4-sp-unaligned-sub12",
      null,
      xavA64Dump("xfn_b4n15", [[sym("lbl"), "xfn_b4n15"], [sym("sub-i"), 31n, 31n, 24n], [sym("ret")]]),
      "unaligned stack pointer sp (-24)"
    ],
    [
      "a64-neg-b4-sp-raise-unframed",
      null,
      xavA64Dump("xfn_b4n16", [[sym("lbl"), "xfn_b4n16"], [sym("add-i"), 31n, 31n, 16n], [sym("ret")]]),
      "stack pointer sp raised above frame base"
    ],
    [
      "a64-neg-b4-stp-pre-positive",
      null,
      xavA64Dump("xfn_b4n17", [[sym("lbl"), "xfn_b4n17"], [sym("stp-pre"), 0n, 1n, 31n, 2n], [sym("ret")]]),
      "unbalanced or out-of-frame stp-pre on sp"
    ],
    [
      "a64-neg-b4-ldp-post-above-entry",
      null,
      xavA64Dump("xfn_b4n18", [[sym("lbl"), "xfn_b4n18"], [sym("ldp-post"), 0n, 1n, 31n, 2n], [sym("ret")]]),
      "unbalanced ldp-post on sp"
    ],
    [
      "a64-neg-b4-x30-adr",
      null,
      xavA64Dump("xfn_b4n19", [[sym("lbl"), "xfn_b4n19"], [sym("adr-lbl"), 30n, ".Lx"], [sym("lbl"), ".Lx"], [sym("ret")]]),
      "corrupted link register x30"
    ],
    [
      "a64-neg-b4-x29-ldp-off",
      null,
      xavA64Dump("xfn_b4n20", [
        [sym("lbl"), "xfn_b4n20"],
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-off"), 29n, 0n, 31n, 0n],
        [sym("ldp-post"), 2n, 3n, 31n, 2n],
        [sym("ret")]
      ]),
      "corrupted frame pointer x29"
    ],
    [
      "a64-neg-b4-x25-ldp-post",
      null,
      xavA64Dump("xfn_b4n21", [
        [sym("lbl"), "xfn_b4n21"],
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-post"), 25n, 0n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register"
    ],
    [
      "a64-neg-b4-cs-wrong-slot",
      null,
      xavA64Dump("xfn_b4n22", [
        [sym("lbl"), "xfn_b4n22"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-x"), 19n, 29n, -16n],
        [sym("stur-x"), 0n, 29n, -8n],
        [sym("movz"), 19n, 1n, 0n],
        [sym("ldur-x"), 19n, 29n, -8n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register"
    ],
    [
      "a64-neg-b4-blr-frameless",
      null,
      xavA64Dump("xfn_b4n23", [
        [sym("lbl"), "xfn_b4n23"],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("mov-rr"), 9n, 0n],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("blr"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("ret")]
      ]),
      "call clobbers unsaved link register x30"
    ],
    [
      "a64-neg-b4-x18-ldp-off",
      null,
      xavA64Dump("xfn_b4n24", [
        [sym("lbl"), "xfn_b4n24"],
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-off"), 18n, 0n, 31n, 0n],
        [sym("ldp-post"), 2n, 3n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden write to platform register x18"
    ]
  ];
}

/**
 * Negative AArch64 MIR fixtures group 7 (B4 red-team, part 2): reserved registers, provenance laundering into FP and
 * global stores, call/branch policy, operand shapes, and the B4-2 and-bm0 jump-table bound fix with table edges.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegB4CasesB() {
  return [
    [
      "a64-neg-b4-x28-ldaddal-rt",
      null,
      xavA64Dump("xfn_b4n25", [[sym("lbl"), "xfn_b4n25"], [sym("ldaddal-x"), 0n, 28n, 1n], [sym("ret")]]),
      "forbidden modification of TC register x28"
    ],
    [
      "a64-neg-b4-x26-csel",
      null,
      xavA64Dump("xfn_b4n26", [[sym("lbl"), "xfn_b4n26"], [sym("csel"), 26n, 0n, 1n, "eq"], [sym("ret")]]),
      "forbidden modification of heap-limit register x26"
    ],
    [
      "a64-neg-b4-x27-bump-12",
      null,
      xavA64Dump("xfn_b4n27", [[sym("lbl"), "xfn_b4n27"], [sym("movz"), 1n, 12n, 0n], [sym("add-r"), 27n, 27n, 1n], [sym("ret")]]),
      "unchecked heap pointer bump on x27 without x26 limit proof"
    ],
    [
      "a64-neg-b4-x27-ld-wrong-tc",
      null,
      xavA64Dump("xfn_b4n28", [[sym("lbl"), "xfn_b4n28"], [sym("ldr-x"), 27n, 28n, 8n], [sym("ret")]]),
      "corrupted heap pointer x27"
    ],
    [
      "a64-neg-b4-adr-str-code",
      null,
      xavA64Dump("xfn_b4n29", [[sym("lbl"), "xfn_b4n29"], [sym("adr-str-x"), 0n, 17n, "xfn_b4n29"], [sym("ret")]]),
      "forbidden adr-str-x to non-global/counter label: xfn_b4n"
    ],
    [
      "a64-neg-b4-tc-add-r-unk",
      null,
      xavA64Dump("xfn_b4n30", [[sym("lbl"), "xfn_b4n30"], [sym("add-r"), 0n, 28n, 1n], [sym("str-x"), 2n, 0n, 504n], [sym("ret")]]),
      "store through unknown-offset frame/TC pointer x0"
    ],
    [
      "a64-neg-b4-fmov-sx-x28",
      null,
      xavA64Dump("xfn_b4n31", [[sym("lbl"), "xfn_b4n31"], [sym("fmov-sx"), 0n, 28n], [sym("ret")]]),
      "forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ],
    [
      "a64-neg-b4-scvtf-x29",
      null,
      xavA64Dump("xfn_b4n32", [
        [sym("lbl"), "xfn_b4n32"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("scvtf-dx"), 0n, 29n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ],
    [
      "a64-neg-b4-vdup-x28",
      null,
      xavA64Dump("xfn_b4n33", [[sym("lbl"), "xfn_b4n33"], [sym("v-dup-gpr"), sym("d2"), 0n, 28n], [sym("ret")]]),
      "forbidden move of TC/frame/stack pointer into FP/SIMD register"
    ],
    [
      "a64-neg-b4-bl-data",
      null,
      xavA64Dump("xfn_b4n34", [
        [sym("lbl"), "xfn_b4n34"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("bl"), "xstr_1"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "forbidden transfer to data/closure label: xstr_1"
    ],
    [
      "a64-neg-b4-b-rt-gc",
      null,
      xavA64Dump("xfn_b4n35", [[sym("lbl"), "xfn_b4n35"], [sym("b"), "rt_gc_run"]]),
      "non-user-callable runtime routine: rt_gc_run"
    ],
    [
      "a64-neg-b4-tail-framed",
      null,
      xavA64Dump("xfn_b4n36", [
        [sym("lbl"), "xfn_b4n36"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("b"), "xfn:other"]
      ]),
      "tail branch to xfn:other with unbalanced x29/x30 frame still active"
    ],
    [
      "a64-neg-b4-nested-frame",
      null,
      xavA64Dump("xfn_b4n37", [
        [sym("lbl"), "xfn_b4n37"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("ret")]
      ]),
      "nested stp-pre x29/x30 while frame is active"
    ],
    [
      "a64-neg-b4-cond-fall-off",
      null,
      xavA64Dump("xfn_b4n38", [[sym("lbl"), "xfn_b4n38"], [sym("cbz"), 0n, ".Lx"], [sym("lbl"), ".Lx"], [sym("cbz"), 1n, ".Lx"]]),
      "conditional branch falls off end of function"
    ],
    [
      "a64-neg-b4-unknown-op",
      null,
      xavA64Dump("xfn_b4n39", [[sym("lbl"), "xfn_b4n39"], [sym("frobnicate"), 1n, 2n], [sym("ret")]]),
      "unknown or disallowed AArch64 opcode: frobnicate"
    ],
    [
      "a64-neg-b4-ldp-post-same-reg",
      null,
      xavA64Dump("xfn_b4n40", [
        [sym("lbl"), "xfn_b4n40"],
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-post"), 0n, 0n, 31n, 2n],
        [sym("ret")]
      ]),
      "invalid ldp-post operand"
    ],
    [
      "a64-neg-b4-stlxr-status-alias",
      null,
      xavA64Dump("xfn_b4n41", [[sym("lbl"), "xfn_b4n41"], [sym("stlxr-x"), 1n, 1n, 0n], [sym("ret")]]),
      "invalid stlxr operand"
    ],
    [
      "a64-neg-b4-orr-bm0-sp",
      null,
      xavA64Dump("xfn_b4n42", [[sym("lbl"), "xfn_b4n42"], [sym("orr-bm0"), 31n, 0n, 0n, 3n], [sym("ret")]]),
      "invalid logical bitmask operand (rd=31 writes sp)"
    ],
    [
      "a64-neg-b4-cbz-xzr",
      null,
      xavA64Dump("xfn_b4n43", [[sym("lbl"), "xfn_b4n43"], [sym("cbz"), 31n, ".Lx"], [sym("lbl"), ".Lx"], [sym("ret")]]),
      "invalid cbz/cbnz operand"
    ],
    [
      "a64-neg-b4-no-entry-label",
      null,
      xavA64Dump("xfn_b4n44", [[sym("lbl"), "xfn_other"], [sym("ret")]]),
      "AArch64 function must start with (lbl"
    ],
    [
      "a64-neg-b4-add-ext-sp-unaligned",
      null,
      xavA64Dump("xfn_b4n45", [
        [sym("lbl"), "xfn_b4n45"],
        [sym("movz"), 1n, 24n, 0n],
        [sym("sub-ext"), 31n, 31n, 1n],
        [sym("ret")]
      ]),
      "unaligned or out-of-range sp ext adjustment"
    ],
    [
      "a64-neg-b4-stp-pre-out-of-frame",
      null,
      xavA64Dump("xfn_b4n46", [
        [sym("lbl"), "xfn_b4n46"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("stp-pre"), 0n, 1n, 31n, 0n],
        [sym("ret")]
      ]),
      "unbalanced or out-of-frame stp-pre on sp"
    ],
    [
      "a64-neg-b4-tc-ffi-slot-strict",
      true,
      xavA64Dump("xfn_b4n47", [
        [sym("lbl"), "xfn_b4n47"],
        [sym("add-i12"), 17n, 28n, 17n],
        [sym("str-x"), 0n, 17n, 384n],
        [sym("ret")]
      ]),
      "forbidden write to private TC slot [x28 + 70016]"
    ],
    [
      "a64-neg-b4-x27-ld-ffi-strict",
      true,
      xavA64Dump("xfn_b4n48", [
        [sym("lbl"), "xfn_b4n48"],
        [sym("add-i12"), 17n, 28n, 17n],
        [sym("ldr-x"), 27n, 17n, 384n],
        [sym("ret")]
      ]),
      "corrupted heap pointer x27"
    ],
    [
      "a64-neg-b4-jtbl-and-bm0",
      null,
      xavA64JtblDump("xfn_b4j1", [
        [sym("lbl"), "xfn_b4j1"],
        [sym("and-bm0"), 1n, 0n, 0n, 1n],
        [sym("adr-lbl"), 16n, "xjtbl_b4j1"],
        [sym("ldr-rx"), 16n, 16n, 1n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_b4j1"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("lbl"), "xjtd_b4j1"],
        [sym("movz"), 0n, 15n, 0n],
        [sym("ret")]
      ], [["xjtbl_b4j1", "xjta_b4j1", "xjtd_b4j1", "xjtd_b4j1", "xjtd_b4j1"]]),
      "index x1 not proven in [0, 4)"
    ],
    [
      "a64-neg-b4-jtbl-hi-span",
      null,
      xavA64JtblDump("xfn_b4j2", [
        [sym("lbl"), "xfn_b4j2"],
        [sym("cmp-i"), 0n, 3n],
        [sym("bcond"), "hi", "xjtd_b4j2"],
        [sym("adr-lbl"), 16n, "xjtbl_b4j2"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_b4j2"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("lbl"), "xjtd_b4j2"],
        [sym("movz"), 0n, 15n, 0n],
        [sym("ret")]
      ], [["xjtbl_b4j2", "xjta_b4j2", "xjtd_b4j2", "xjtd_b4j2"]]),
      "bound 4 exceeds table span 3"
    ],
    [
      "a64-neg-b4-jtbl-idx-is-base",
      null,
      xavA64JtblDump("xfn_b4j3", [
        [sym("lbl"), "xfn_b4j3"],
        [sym("and-bm"), 16n, 0n, 0n, 1n],
        [sym("adr-lbl"), 16n, "xjtbl_b4j3"],
        [sym("ldr-rx"), 16n, 16n, 16n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_b4j3"],
        [sym("ret")]
      ], [["xjtbl_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3"]]),
      "unvalidated indirect branch br x16"
    ],
    [
      "a64-neg-b4-jtbl-unscaled",
      null,
      xavA64JtblDump("xfn_b4j4", [
        [sym("lbl"), "xfn_b4j4"],
        [sym("and-bm"), 1n, 0n, 0n, 1n],
        [sym("adr-lbl"), 16n, "xjtbl_b4j4"],
        [sym("ldr-rx"), 16n, 16n, 1n, 0n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_b4j4"],
        [sym("ret")]
      ], [["xjtbl_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4"]]),
      "unvalidated indirect branch br x16"
    ],
    [
      "a64-neg-b4-jtbl-nonlocal-slot",
      null,
      xavA64JtblDump("xfn_b4j5", [
        [sym("lbl"), "xfn_b4j5"],
        [sym("and-bm"), 1n, 0n, 0n, 0n],
        [sym("adr-lbl"), 16n, "xjtbl_b4j5"],
        [sym("ldr-rx"), 16n, 16n, 1n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_b4j5"],
        [sym("ret")]
      ], [["xjtbl_b4j5", "xjta_b4j5", "xfn_other"]]),
      "target xfn_other is not a local label"
    ],
    [
      "a64-neg-b4-jtbl-cbz-other-reg",
      null,
      xavA64JtblDump("xfn_b4j6", [
        [sym("lbl"), "xfn_b4j6"],
        [sym("cbz"), 1n, ".Lb4j6"],
        [sym("ret")],
        [sym("lbl"), ".Lb4j6"],
        [sym("adr-lbl"), 16n, "xjtbl_b4j6"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_b4j6"],
        [sym("ret")]
      ], [["xjtbl_b4j6", "xjta_b4j6"]]),
      "index x0 not proven in [0, 1)"
    ]
  ];
}

/**
 * B4 positive fixtures: the real h.catch.enter record head written as one {previous top, x29} pair (rejected as a
 * pointer escape before B4-3; it returns nil, as a TC address left in x0 is a refused result) and the verified
 * catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64B4PosCases() {
  return [
    [
      "a64-pos-b4-catch-enter-pair",
      true,
      xavA64Dump("xfn_b4p1", [
        [sym("lbl"), "xfn_b4p1"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("cbz"), 1n, ".Lb4p1i"],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", ".Lb4p1f"],
        [sym("b"), ".Lb4p1g"],
        [sym("lbl"), ".Lb4p1i"],
        [sym("add-i12"), 2n, 28n, 2n],
        [sym("add-i"), 2n, 2n, 512n],
        [sym("lbl"), ".Lb4p1g"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lb4p1h"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("ldr-x"), 16n, 28n, 208n],
        [sym("ldr-x"), 16n, 16n, 0n],
        [sym("str-x"), 16n, 28n, 208n],
        [sym("lbl"), ".Lb4p1h"],
        [sym("lbl"), ".Lb4p1f"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-b4-catch-top-spill",
      true,
      xavA64Dump("xfn_b4p2", [
        [sym("lbl"), "xfn_b4p2"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, "rt_unwind_return"],
        [sym("stp-pre"), 9n, 30n, 31n, -2n],
        [sym("bl"), "rt_b_cons"],
        [sym("ldp-post"), 9n, 30n, 31n, 2n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ]
  ];
}

/**
 * Build a framed function that runs `pre`, tag-4 guards x0, copies it into x9 and calls its code word with `blr`
 * (the W6 closure-provenance fixtures vary only how x0 is produced).
 */
// local
/** @param {string} fname @param {readonly unknown[]} pre @returns {readonly unknown[]} */
function xavA64W6CloCall(fname, pre) {
  return xavA64Dump(fname, append(
    [
      [sym("lbl"), fname],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 32n]
    ],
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
  ));
}

/** Build a frameless function that runs `pre`, then tail-calls rt_tail_guard (guard code 1 in x11). */
// local
/** @param {string} fname @param {readonly unknown[]} pre @returns {readonly unknown[]} */
function xavA64W6TailGuard(fname, pre) {
  return xavA64Dump2(fname, append(
    [[sym("lbl"), fname]],
    append(pre, [[sym("movz"), 11n, 1n, 0n], [sym("b"), "rt_tail_guard"]])
  ));
}

/**
 * Negative W6 fixtures (A7 closure provenance, part 1): forged values reaching the tag-4 guard through constants,
 * label addresses, ALU results, merges, FP moves, own stack slots, thread-context words and static data loads.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW6A7CasesA() {
  return [
    [
      "a64-neg-w6-a7-data-label-blr",
      true,
      xavA64Dump("xfn_t", [
        [sym("lbl"), "xfn_t"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("adr-lbl-add"), 0n, "xstr_7", 4n],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("blr"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-movz-movk-blr",
      true,
      xavA64W6CloCall("xfn_w6a2", [[sym("movz"), 0n, 4n, 0n], [sym("movk"), 0n, 4096n, 1n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-data-label-br",
      true,
      xavA64Dump("xfn_w6a3", [
        [sym("lbl"), "xfn_w6a3"],
        [sym("adr-lbl-add"), 0n, "xstr_7", 4n],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("mov-rr"), 9n, 0n],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("br"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("ret")]
      ]),
      "unvalidated indirect branch br x16"
    ],
    [
      "a64-neg-w6-a7-movz-movk-br",
      true,
      xavA64Dump("xfn_w6a4", [
        [sym("lbl"), "xfn_w6a4"],
        [sym("movz"), 0n, 4n, 0n],
        [sym("movk"), 0n, 4096n, 1n],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("mov-rr"), 9n, 0n],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("br"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("ret")]
      ]),
      "unvalidated indirect branch br x16"
    ],
    [
      "a64-neg-w6-a7-alu-param",
      true,
      xavA64W6CloCall("xfn_w6a5", [[sym("add-i"), 0n, 0n, 4n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-local-label",
      null,
      xavA64W6CloCall("xfn_w6a6", [[sym("adr-lbl-add"), 0n, ".Lx", 4n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-fn-entry",
      true,
      xavA64W6CloCall("xfn_w6a7", [[sym("adr-lbl-add"), 0n, "xfn_w6a7", 4n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-stack-launder",
      true,
      xavA64W6CloCall("xfn_w6a8", [
        [sym("movz"), 0n, 4n, 0n],
        [sym("movk"), 0n, 4096n, 1n],
        [sym("stur-x"), 0n, 29n, -16n],
        [sym("ldur-x"), 0n, 29n, -16n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-stack-uninit",
      true,
      xavA64W6CloCall("xfn_w6a9", [[sym("ldur-x"), 0n, 29n, -16n]]),
      "read of unwritten stack bytes"
    ],
    [
      "a64-neg-w6-a7-stack-partial",
      true,
      xavA64W6CloCall("xfn_w6a10", [[sym("stur-x"), 0n, 29n, -16n], [sym("stur-w"), 1n, 29n, -12n], [sym("ldur-x"), 0n, 29n, -16n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-stack-released",
      true,
      xavA64W6CloCall("xfn_w6a11", [
        [sym("stp-pre"), 0n, 1n, 31n, -2n],
        [sym("ldp-post"), 2n, 3n, 31n, 2n],
        [sym("ldur-x"), 0n, 31n, -16n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-tc-extra-arg",
      true,
      xavA64W6CloCall("xfn_w6a12", [
        [sym("movz"), 1n, 4n, 0n],
        [sym("movk"), 1n, 4096n, 1n],
        [sym("str-x"), 1n, 28n, 512n],
        [sym("ldr-x"), 0n, 28n, 512n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-tc-mv-root",
      true,
      xavA64W6CloCall("xfn_w6a13", [
        [sym("movz"), 1n, 4n, 0n],
        [sym("movk"), 1n, 4096n, 1n],
        [sym("str-x"), 1n, 28n, 240n],
        [sym("ldr-x"), 0n, 28n, 240n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-tc-partial",
      true,
      xavA64W6CloCall("xfn_w6a14", [[sym("str-w"), 1n, 28n, 512n], [sym("ldr-x"), 0n, 28n, 512n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-merge",
      true,
      xavA64W6CloCall("xfn_w6a15", [
        [sym("cbz"), 1n, ".La"],
        [sym("movz"), 0n, 4n, 0n],
        [sym("movk"), 0n, 4096n, 1n],
        [sym("lbl"), ".La"]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-csel",
      true,
      xavA64W6CloCall("xfn_w6a16", [[sym("movz"), 2n, 4n, 0n], [sym("movk"), 2n, 4096n, 1n], [sym("csel"), 0n, 0n, 2n, "eq"]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-fmov-launder",
      true,
      xavA64W6CloCall("xfn_w6a17", [
        [sym("movz"), 1n, 4n, 0n],
        [sym("movk"), 1n, 4096n, 1n],
        [sym("fmov-dx"), 0n, 1n],
        [sym("fmov-xd"), 0n, 0n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-static-str-load",
      true,
      xavA64W6CloCall("xfn_w6a18", [[sym("adr-lbl-add"), 1n, "xstr_7", 2n], [sym("ldur-x"), 0n, 1n, 6n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-static-pool-load",
      true,
      xavA64W6CloCall("xfn_w6a19", [[sym("adr-lbl"), 1n, "xba_dfk_1"], [sym("add-i"), 1n, 1n, 0n], [sym("ldr-x"), 0n, 1n, 0n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-partial-load",
      true,
      xavA64W6CloCall("xfn_w6a20", [[sym("ldr-w"), 0n, 1n, 0n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-x27-launder",
      true,
      xavA64W6CloCall("xfn_w6a21", [
        [sym("movz"), 1n, 4n, 0n],
        [sym("movk"), 1n, 4096n, 1n],
        [sym("str-x"), 1n, 27n, 0n],
        [sym("ldr-x"), 0n, 27n, 0n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-unk-ptr-load",
      true,
      xavA64W6CloCall("xfn_w6a22", [[sym("orr-r"), 2n, 31n, 28n], [sym("ldr-x"), 0n, 2n, 512n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-a7-movz-tag4",
      true,
      xavA64W6CloCall("xfn_w6a23", [[sym("movz"), 0n, 4100n, 0n]]),
      "unvalidated indirect call blr x16"
    ]
  ];
}

/**
 * Negative W6 fixtures (A7 closure provenance, part 2): the closure environment x9 and the runtime sinks that call a
 * register-supplied closure or code address (rt_call_clo*, rt_b_funcall / rt_b_apply argv[0], rt_tail_guard x10,
 * rt_alloc_clo code pointer).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW6A7CasesB() {
  return [
    [
      "a64-neg-w6-a7-x9-env-blr",
      true,
      xavA64Dump("xfn_w6b1", [
        [sym("lbl"), "xfn_w6b1"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("adr-lbl-add"), 9n, "xstr_7", 4n],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("blr"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "closure call blr x16 without a guarded closure environment in x9"
    ],
    [
      "a64-neg-w6-a7-x9-env-br",
      true,
      xavA64Dump("xfn_w6b2", [
        [sym("lbl"), "xfn_w6b2"],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("movz"), 9n, 4n, 0n],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("br"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("ret")]
      ]),
      "closure tail br x16 without a guarded closure environment in x9"
    ],
    [
      "a64-neg-w6-a7-x9-env-clobbered",
      true,
      xavA64Dump("xfn_w6b3", [
        [sym("lbl"), "xfn_w6b3"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("mov-rr"), 9n, 0n],
        [sym("add-i"), 9n, 9n, 0n],
        [sym("ldur-x"), 16n, 0n, 4n],
        [sym("blr"), 16n],
        [sym("lbl"), ".Lx"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "closure call blr x16 without a guarded closure environment in x9"
    ],
    [
      "a64-neg-w6-a7-call-clo-forged",
      true,
      xavA64Dump("xfn_w6b4", [
        [sym("lbl"), "xfn_w6b4"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("movz"), 0n, 4n, 0n],
        [sym("movk"), 0n, 4096n, 1n],
        [sym("movz"), 1n, 0n, 0n],
        [sym("bl"), "rt_call_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "closure dispatcher rt_call_clo called with an unverified closure value in x0"
    ],
    [
      "a64-neg-w6-a7-call-clo-data-label",
      null,
      xavA64Dump("xfn_w6b5", [
        [sym("lbl"), "xfn_w6b5"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("adr-lbl-add"), 0n, "xstr_7", 4n],
        [sym("bl"), "rt_call_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "closure dispatcher rt_call_clo called with an unverified closure value in x0"
    ],
    [
      "a64-neg-w6-a7-funcall-argv-forged",
      true,
      xavA64Dump("xfn_w6b6", [
        [sym("lbl"), "xfn_w6b6"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("movz"), 2n, 4n, 0n],
        [sym("movk"), 2n, 4096n, 1n],
        [sym("stur-x"), 2n, 29n, -16n],
        [sym("movz"), 0n, 1n, 0n],
        [sym("sub-i"), 1n, 29n, 16n],
        [sym("bl"), "rt_b_funcall"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "closure dispatcher rt_b_funcall called with an unverified closure value in argv[0]"
    ],
    [
      "a64-neg-w6-a7-apply-argv-unknown",
      true,
      xavA64Dump("xfn_w6b7", [
        [sym("lbl"), "xfn_w6b7"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("movz"), 0n, 2n, 0n],
        [sym("bl"), "rt_b_apply"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "closure dispatcher rt_b_apply called with an unverified closure value in argv[0]"
    ],
    [
      "a64-neg-w6-a7-tail-guard-int",
      true,
      xavA64W6TailGuard("xfn_w6b8", [[sym("movz"), 10n, 4096n, 0n]]),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w6-a7-tail-guard-cond",
      true,
      xavA64Dump("xfn_w6b9", [
        [sym("lbl"), "xfn_w6b9"],
        [sym("movz"), 10n, 4096n, 0n],
        [sym("movz"), 11n, 1n, 0n],
        [sym("cbz"), 0n, "rt_tail_guard"],
        [sym("ret")]
      ]),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w6-a7-tail-guard-disp",
      true,
      xavA64W6TailGuard("xfn_w6b10", [[sym("adr-lbl"), 10n, "rt_call_clo"], [sym("movz"), 0n, 4n, 0n], [sym("movk"), 0n, 4096n, 1n]]),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w6-a7-tail-guard-trap",
      null,
      xavA64W6TailGuard("xfn_w6b11", [[sym("adr-lbl"), 10n, "rt_unwind_return"]]),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w6-a7-tail-guard-self",
      null,
      xavA64W6TailGuard("xfn_w6b12", [[sym("adr-lbl"), 10n, "rt_tail_guard"]]),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w6-a7-tail-guard-no-env",
      true,
      xavA64W6TailGuard("xfn_w6b13", [
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", "rt_err_notfn"],
        [sym("ldur-x"), 10n, 0n, 4n]
      ]),
      "rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-w6-a7-alloc-clo-int",
      true,
      xavA64Dump("xfn_w6b14", [
        [sym("lbl"), "xfn_w6b14"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("movz"), 1n, 1n, 0n],
        [sym("movz"), 2n, 1n, 0n],
        [sym("movz"), 3n, 7n, 0n],
        [sym("bl"), "rt_alloc_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ],
    [
      "a64-neg-w6-a7-alloc-clo-disp",
      true,
      xavA64Dump("xfn_w6b15", [
        [sym("lbl"), "xfn_w6b15"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("adr-lbl"), 0n, "rt_b_funcall"],
        [sym("bl"), "rt_alloc_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ],
    [
      "a64-neg-w6-a7-alloc-clo-data",
      true,
      xavA64Dump("xfn_w6b16", [
        [sym("lbl"), "xfn_w6b16"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("adr-lbl"), 0n, "xstr_7"],
        [sym("bl"), "rt_alloc_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ],
    [
      "a64-neg-w6-a7-alloc-clo-entry-plus",
      true,
      xavA64Dump2("xfn_w6b17", [
        [sym("lbl"), "xfn_w6b17"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("adr-lbl"), 0n, "xfn_w6sib"],
        [sym("add-i"), 0n, 0n, 4n],
        [sym("bl"), "rt_alloc_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "rt_alloc_clo code pointer x0 is not a verified function entry"
    ]
  ];
}

/**
 * Negative W6 fixtures (A6): unsaved writes of the callee-saved FP/SIMD registers d8..d15 (scalar, load, NEON lane and
 * vector destinations), wrong-slot / partial / overwritten restores, and tail exits with a dirty register.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW6A6Cases() {
  return [
    [
      "a64-neg-w6-a6-fmov-dx-d8",
      true,
      xavA64Dump("xfn_t", [[sym("lbl"), "xfn_t"], [sym("fmov-dx"), 8n, 0n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-fadd-d8",
      true,
      xavA64Dump("xfn_t", [[sym("lbl"), "xfn_t"], [sym("fadd-d"), 8n, 0n, 1n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-ldr-q8",
      true,
      xavA64Dump("xfn_t", [[sym("lbl"), "xfn_t"], [sym("ldr-q"), 8n, 0n, 0n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-movi0-d8",
      true,
      xavA64Dump("xfn_t", [[sym("lbl"), "xfn_t"], [sym("v-movi0"), 8n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-dup-elt-d15",
      true,
      xavA64Dump("xfn_w6c5", [[sym("lbl"), "xfn_w6c5"], [sym("v-dup-elt"), sym("s4"), 15n, 0n, 1n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=16384"
    ],
    [
      "a64-neg-w6-a6-v-add-d9",
      true,
      xavA64Dump("xfn_w6c6", [[sym("lbl"), "xfn_w6c6"], [sym("v-add"), sym("s4"), 9n, 0n, 1n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=256"
    ],
    [
      "a64-neg-w6-a6-scvtf-d12",
      true,
      xavA64Dump("xfn_w6c7", [[sym("lbl"), "xfn_w6c7"], [sym("scvtf-dx"), 12n, 0n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=2048"
    ],
    [
      "a64-neg-w6-a6-fmadd-d13",
      true,
      xavA64Dump("xfn_w6c8", [[sym("lbl"), "xfn_w6c8"], [sym("fmadd-d"), 13n, 0n, 1n, 2n], [sym("ret")]]),
      "unrestored callee-saved register(s) mask=4096"
    ],
    [
      "a64-neg-w6-a6-ldp-d-unsaved",
      true,
      xavA64Dump("xfn_w6c9", [
        [sym("lbl"), "xfn_w6c9"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stp-off"), 0n, 1n, 29n, -2n],
        [sym("ldp-d-off"), 10n, 11n, 29n, -2n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=1536"
    ],
    [
      "a64-neg-w6-a6-wrong-slot",
      true,
      xavA64Dump("xfn_w6c10", [
        [sym("lbl"), "xfn_w6c10"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-d"), 8n, 29n, -16n],
        [sym("stur-x"), 0n, 29n, -8n],
        [sym("fmov-dx"), 8n, 0n],
        [sym("ldur-d"), 8n, 29n, -8n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-partial-restore",
      true,
      xavA64Dump("xfn_w6c11", [
        [sym("lbl"), "xfn_w6c11"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-d"), 8n, 29n, -16n],
        [sym("fmov-dx"), 8n, 0n],
        [sym("ldur-s"), 8n, 29n, -16n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-save-overwritten",
      true,
      xavA64Dump("xfn_w6c12", [
        [sym("lbl"), "xfn_w6c12"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-d"), 8n, 29n, -16n],
        [sym("fmov-dx"), 8n, 0n],
        [sym("stur-x"), 0n, 29n, -16n],
        [sym("ldur-d"), 8n, 29n, -16n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-dirty-save",
      true,
      xavA64Dump("xfn_w6c13", [
        [sym("lbl"), "xfn_w6c13"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("fmov-dx"), 8n, 0n],
        [sym("stur-d"), 8n, 29n, -16n],
        [sym("ldur-d"), 8n, 29n, -16n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-gpr-restore-keeps-fp",
      true,
      xavA64Dump("xfn_w6c14", [
        [sym("lbl"), "xfn_w6c14"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-x"), 19n, 29n, -16n],
        [sym("movz"), 19n, 1n, 0n],
        [sym("fmov-dx"), 8n, 0n],
        [sym("ldur-x"), 19n, 29n, -16n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-q-save-clobbered",
      true,
      xavA64Dump("xfn_w6c15", [
        [sym("lbl"), "xfn_w6c15"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 32n],
        [sym("stur-q"), 8n, 29n, -32n],
        [sym("v-add"), sym("s4"), 8n, 0n, 1n],
        [sym("stur-x"), 0n, 29n, -32n],
        [sym("ldur-q"), 8n, 29n, -32n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-tail-dirty",
      null,
      xavA64Dump("xfn_w6c16", [[sym("lbl"), "xfn_w6c16"], [sym("fmov-dd"), 8n, 0n], [sym("b"), "xfn:other"]]),
      "tail branch to xfn:other with unrestored callee-saved register(s) mask=128"
    ],
    [
      "a64-neg-w6-a6-cond-tail-dirty",
      null,
      xavA64Dump("xfn_w6c17", [
        [sym("lbl"), "xfn_w6c17"],
        [sym("fsqrt-d"), 14n, 0n],
        [sym("cbz"), 0n, "xfn:other"],
        [sym("fmov-dd"), 14n, 0n],
        [sym("ret")]
      ]),
      "conditional tail branch to xfn:other with unrestored callee-saved register(s) mask=8192"
    ]
  ];
}

/**
 * Negative W6 fixtures (A8 fused unwind tail, bonus red team): the fused `ldp-off 29 16 9 1` tail needs a verified
 * catch top, runtime cells and code labels are not loadable by `adr-ldr-x`, and nothing may be stored through a static
 * label address (jump tables, static closures, code and literals live in the writable image).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW6BCases() {
  return [
    [
      "a64-neg-w6-a8-fused-tail-unverified",
      true,
      xavA64Dump("xfn_w6d1", [
        [sym("lbl"), "xfn_w6d1"],
        [sym("ldp-off"), 29n, 16n, 9n, 1n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ldr-x"), 16n, 9n, 24n],
        [sym("br"), 16n]
      ]),
      "catch unwind tail without verified non-null catch-top in x9"
    ],
    [
      "a64-neg-w6-a8-fused-not-tail",
      true,
      xavA64Dump("xfn_w6d2", [
        [sym("lbl"), "xfn_w6d2"],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, "rt_unwind_return"],
        [sym("ldp-off"), 29n, 16n, 9n, 1n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ret")]
      ]),
      "corrupted frame pointer x29"
    ],
    [
      "a64-neg-w6-adr-ldr-main-tc",
      true,
      xavA64Dump("xfn_w6d3", [
        [sym("lbl"), "xfn_w6d3"],
        [sym("adr-ldr-x"), 0n, "rt_sa_main_tc"],
        [sym("str-x"), 1n, 0n, 504n],
        [sym("ret")]
      ]),
      "forbidden adr-ldr-x of runtime cell: rt_sa_main_tc"
    ],
    [
      "a64-neg-w6-adr-lbl-main-tc",
      null,
      xavA64Dump("xfn_w6d4", [
        [sym("lbl"), "xfn_w6d4"],
        [sym("adr-lbl"), 0n, "rt_sa_main_tc"],
        [sym("ldr-x"), 0n, 0n, 0n],
        [sym("str-x"), 1n, 0n, 504n],
        [sym("ret")]
      ]),
      "forbidden adr-lbl of runtime data or internal label: rt_sa_main_tc"
    ],
    [
      "a64-neg-w6-adr-lbl-rt-internal",
      null,
      xavA64Dump("xfn_w6d5", [[sym("lbl"), "xfn_w6d5"], [sym("adr-lbl"), 0n, "rt_gc_run"], [sym("ret")]]),
      "forbidden adr-lbl of runtime data or internal label: rt_gc_run"
    ],
    [
      "a64-neg-w6-adr-ldr-jtbl",
      null,
      xavA64Dump("xfn_w6d6", [[sym("lbl"), "xfn_w6d6"], [sym("adr-ldr-x"), 0n, "xjtbl_w6"], [sym("ret")]]),
      "forbidden adr-ldr-x of code or jump-table label: xjtbl_w6"
    ],
    [
      "a64-neg-w6-adr-ldr-fn-entry",
      null,
      xavA64Dump("xfn_w6d7", [[sym("lbl"), "xfn_w6d7"], [sym("adr-ldr-x"), 0n, "xfn_w6d7"], [sym("ret")]]),
      "forbidden adr-ldr-x of code or jump-table label: xfn_w6d7"
    ],
    [
      "a64-neg-w6-adr-ldr-local",
      null,
      xavA64Dump("xfn_w6d8", [[sym("lbl"), "xfn_w6d8"], [sym("adr-ldr-x"), 0n, ".Lx"], [sym("lbl"), ".Lx"], [sym("ret")]]),
      "forbidden adr-ldr-x of code or jump-table label: .Lx"
    ],
    [
      "a64-neg-w6-jtbl-overwrite",
      true,
      xavA64JtblDump("xfn_w6d9", [
        [sym("lbl"), "xfn_w6d9"],
        [sym("adr-lbl"), 1n, "xjtbl_w6d9"],
        [sym("movz"), 2n, 4096n, 0n],
        [sym("str-x"), 2n, 1n, 0n],
        [sym("movz"), 0n, 0n, 0n],
        [sym("adr-lbl"), 16n, "xjtbl_w6d9"],
        [sym("ldr-rx"), 16n, 16n, 0n, 1n],
        [sym("br"), 16n],
        [sym("lbl"), "xjta_w6d9"],
        [sym("ret")]
      ], [["xjtbl_w6d9", "xjta_w6d9"]]),
      "forbidden store through static code/data label address x1"
    ],
    [
      "a64-neg-w6-static-clo-overwrite",
      true,
      xavA64W6CloCall("xfn_w6d10", [
        [sym("adr-lbl"), 1n, "xclo_w6"],
        [sym("movz"), 2n, 4096n, 0n],
        [sym("str-x"), 2n, 1n, 8n],
        [sym("adr-lbl-add"), 0n, "xclo_w6", 4n]
      ]),
      "forbidden store through static code/data label address x1"
    ],
    [
      "a64-neg-w6-code-overwrite",
      true,
      xavA64Dump("xfn_w6d11", [
        [sym("lbl"), "xfn_w6d11"],
        [sym("adr-lbl"), 0n, "xfn_w6d11"],
        [sym("str-x"), 1n, 0n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x0"
    ],
    [
      "a64-neg-w6-static-derived-store",
      true,
      xavA64Dump("xfn_w6d12", [
        [sym("lbl"), "xfn_w6d12"],
        [sym("adr-lbl-add"), 1n, "xclo_w6", 4n],
        [sym("add-i"), 2n, 1n, 4n],
        [sym("stp-off"), 3n, 4n, 2n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-literal-store",
      true,
      xavA64Dump("xfn_w6d13", [
        [sym("lbl"), "xfn_w6d13"],
        [sym("adr-lbl-add"), 1n, "xstr_7", 2n],
        [sym("str-b"), 0n, 1n, 14n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x1"
    ],
    [
      "a64-neg-w6-static-atomic",
      true,
      xavA64Dump("xfn_w6d14", [
        [sym("lbl"), "xfn_w6d14"],
        [sym("adr-lbl"), 2n, "xjtbl_w6"],
        [sym("ldaddal-x"), 0n, 1n, 2n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-static-loaded-base",
      true,
      xavA64Dump("xfn_w6d15", [
        [sym("lbl"), "xfn_w6d15"],
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("ldr-x"), 2n, 1n, 0n],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ]
  ];
}

/**
 * Build a real-shaped catch function: a 144-byte frame saving x19..x25 and d8..d15, the compiler catch-enter sequence
 * installing handler `.Lh`, the protected code `mid`, the record pop, and a handler running `hnd` before restoring every
 * callee-saved register and joining the epilogue.
 */
// local
/** @param {string} fname @param {readonly unknown[]} mid @param {readonly unknown[]} hnd @returns {readonly unknown[]} */
function xavA64W6CatchFn(fname, mid, hnd) {
  return xavA64Dump(fname, append(
    [[sym("lbl"), fname]],
    append(
      [
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 144n],
        [sym("stp-off"), 20n, 19n, 29n, -3n],
        [sym("stp-off"), 22n, 21n, 29n, -5n],
        [sym("stp-off"), 24n, 23n, 29n, -7n],
        [sym("stur-x"), 25n, 29n, -72n],
        [sym("stp-d-off"), 9n, 8n, 29n, -11n],
        [sym("stp-d-off"), 11n, 10n, 29n, -13n],
        [sym("stp-d-off"), 13n, 12n, 29n, -15n],
        [sym("stp-d-off"), 15n, 14n, 29n, -17n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("cbz"), 1n, ".Li"],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", ".Lf"],
        [sym("b"), ".Lg"],
        [sym("lbl"), ".Li"],
        [sym("add-i12"), 2n, 28n, 2n],
        [sym("add-i"), 2n, 2n, 512n],
        [sym("lbl"), ".Lg"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lh"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n]
      ],
      append(
        mid,
        append(
          [
            [sym("ldr-x"), 16n, 28n, 208n],
            [sym("ldr-x"), 16n, 16n, 0n],
            [sym("str-x"), 16n, 28n, 208n],
            [sym("b"), ".Lj"],
            [sym("lbl"), ".Lh"]
          ],
          append(
            hnd,
            [
              [sym("ldp-off"), 20n, 19n, 29n, -3n],
              [sym("ldp-off"), 22n, 21n, 29n, -5n],
              [sym("ldp-off"), 24n, 23n, 29n, -7n],
              [sym("ldur-x"), 25n, 29n, -72n],
              [sym("ldp-d-off"), 9n, 8n, 29n, -11n],
              [sym("ldp-d-off"), 11n, 10n, 29n, -13n],
              [sym("ldp-d-off"), 13n, 12n, 29n, -15n],
              [sym("ldp-d-off"), 15n, 14n, 29n, -17n],
              [sym("lbl"), ".Lj"],
              [sym("mov-rr"), 31n, 29n],
              [sym("ldp-post"), 29n, 30n, 31n, 2n],
              [sym("ret")],
              [sym("lbl"), ".Lf"],
              [sym("bl"), "rt_err_catch_depth"],
              [sym("brk"), 0n]
            ]
          )
        )
      )
    )
  ));
}

/** Build a small framed function that installs a catch record with handler `.Lh` and then runs `tail-insts`. */
// local
/** @param {string} fname @param {readonly unknown[]} tailInsts @returns {readonly unknown[]} */
function xavA64W6InstallThen(fname, tailInsts) {
  return xavA64Dump(fname, append(
    [[sym("lbl"), fname]],
    append(
      [
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", ".Lh"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lh"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n]
      ],
      append(
        tailInsts,
        [[sym("lbl"), ".Lh"], [sym("mov-rr"), 31n, 29n], [sym("ldp-post"), 29n, 30n, 31n, 2n], [sym("ret")]]
      )
    )
  ));
}

/**
 * Negative W6 fixtures (catch handlers, bonus red team): a handler block entered only by the unwinder is verified with
 * the unwind-entry state, record fields change only through the exact catch-enter sequence, an installed record pins
 * the frame (no ret, tail exit or inline unwind tail), and every potential throw needs a known handler stack.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW6CatchCases() {
  return [
    [
      "a64-neg-w6-handler-x18",
      true,
      xavA64W6CatchFn("xfn_w6e1", [[sym("bl"), "rt_b_car"]], [[sym("movz"), 18n, 0n, 0n]]),
      "forbidden write to platform register x18"
    ],
    [
      "a64-neg-w6-handler-private-tc",
      true,
      xavA64W6CatchFn("xfn_w6e2", [[sym("bl"), "rt_b_car"]], [[sym("str-x"), 0n, 28n, 504n]]),
      "forbidden write to private TC slot [x28 + 504]"
    ],
    [
      "a64-neg-w6-handler-below-sp",
      true,
      xavA64W6CatchFn("xfn_w6e3", [[sym("bl"), "rt_b_car"]], [[sym("stur-x"), 0n, 31n, -16n]]),
      "write below stack pointer sp"
    ],
    [
      "a64-neg-w6-handler-save-overwritten",
      true,
      xavA64W6CatchFn("xfn_w6e4", [[sym("stur-x"), 0n, 29n, -16n], [sym("bl"), "rt_b_car"]], null),
      "ret with unrestored callee-saved register(s) mask=1"
    ],
    [
      "a64-neg-w6-handler-rewritten",
      true,
      xavA64W6CatchFn("xfn_w6e5", [
        [sym("add-i12"), 3n, 28n, 2n],
        [sym("add-i"), 3n, 3n, 512n],
        [sym("adr-lbl"), 0n, ".Lj"],
        [sym("str-x"), 0n, 3n, 24n],
        [sym("bl"), "rt_b_car"]
      ], null),
      "catch record field store outside the verified catch-enter sequence"
    ],
    [
      "a64-neg-w6-record-sp-rewritten",
      true,
      xavA64W6CatchFn("xfn_w6e6", [[sym("sub-i"), 0n, 31n, 16n], [sym("str-x"), 0n, 2n, 16n], [sym("bl"), "rt_b_car"]], null),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-w6-throw-above-record-sp",
      true,
      xavA64W6CatchFn("xfn_w6e7", [[sym("add-i"), 31n, 31n, 16n], [sym("bl"), "rt_b_car"], [sym("sub-i"), 31n, 31n, 16n]], null),
      "potential throw outside the frame of its installed catch record"
    ],
    [
      "a64-neg-w6-handler-stack-unknown",
      true,
      xavA64W6CatchFn("xfn_w6e8", [[sym("ldr-x"), 5n, 28n, 208n], [sym("str-x"), 5n, 28n, 208n], [sym("bl"), "rt_b_car"]], null),
      "potential throw with an unknown catch handler stack"
    ],
    [
      "a64-neg-w6-ret-record-installed",
      true,
      xavA64W6InstallThen("xfn_w6e9", [[sym("mov-rr"), 31n, 29n], [sym("ldp-post"), 29n, 30n, 31n, 2n], [sym("ret")]]),
      "ret with own catch record still installed"
    ],
    [
      "a64-neg-w6-tail-record-installed",
      null,
      xavA64W6InstallThen("xfn_w6e10", [[sym("mov-rr"), 31n, 29n], [sym("ldp-post"), 29n, 30n, 31n, 2n], [sym("b"), "xfn:other"]]),
      "tail branch to xfn:other with own catch record still installed"
    ],
    [
      "a64-neg-w6-unwind-tail-record-installed",
      true,
      xavA64W6InstallThen("xfn_w6e11", [
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, "rt_unwind_return"],
        [sym("ldr-x"), 29n, 9n, 8n],
        [sym("ldr-x"), 16n, 9n, 16n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ldr-x"), 16n, 9n, 24n],
        [sym("br"), 16n]
      ]),
      "catch unwind tail with own catch record still installed"
    ],
    [
      "a64-neg-w6-handler-stack-merge",
      true,
      xavA64W6InstallThen("xfn_w6e12", [
        [sym("cbz"), 3n, ".Lm"],
        [sym("ldr-x"), 16n, 28n, 208n],
        [sym("ldr-x"), 16n, 16n, 0n],
        [sym("str-x"), 16n, 28n, 208n],
        [sym("lbl"), ".Lm"],
        [sym("nop")]
      ]),
      "catch handler stack mismatch at CFG merge"
    ],
    [
      "a64-neg-w6-catch-enter-reordered",
      true,
      xavA64Dump("xfn_w6e13", [
        [sym("lbl"), "xfn_w6e13"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", ".Lh"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("adr-lbl"), 3n, ".Lh"],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("str-x"), 3n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("lbl"), ".Lh"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "catch record field store outside the verified catch-enter sequence"
    ],
    [
      "a64-neg-w6-catch-enter-frameless",
      true,
      xavA64Dump("xfn_w6e14", [
        [sym("lbl"), "xfn_w6e14"],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", ".Lh"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lh"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("ldr-x"), 16n, 28n, 208n],
        [sym("ldr-x"), 16n, 16n, 0n],
        [sym("str-x"), 16n, 28n, 208n],
        [sym("lbl"), ".Lh"],
        [sym("ret")]
      ]),
      "catch record installed outside an active x29 frame"
    ],
    [
      "a64-neg-w6-paired-catch-enter-alias",
      true,
      xavA64Dump("xfn_w6e15", [
        [sym("lbl"), "xfn_w6e15"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", ".Lh"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("adr-lbl"), 0n, ".Lh"],
        [sym("stp-off"), 0n, 0n, 2n, 2n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("lbl"), ".Lh"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
      "catch record field store outside the verified catch-enter sequence"
    ]
  ];
}

/** Build a framed function (32-byte locals) running `body`; used by the review fixtures. */
// local
/** @param {string} fname @param {readonly unknown[]} body @returns {readonly unknown[]} */
function xavA64W6Framed(fname, body) {
  return xavA64Dump(fname, append(
    [
      [sym("lbl"), fname],
      [sym("stp-pre"), 29n, 30n, 31n, -2n],
      [sym("mov-rr"), 29n, 31n],
      [sym("sub-i"), 31n, 31n, 32n]
    ],
    append(body, [[sym("mov-rr"), 31n, 29n], [sym("ldp-post"), 29n, 30n, 31n, 2n], [sym("ret")]])
  ));
}

/**
 * Negative W6 fixtures (independent review of the W6 hardening): register-offset index operands, static-address taint
 * laundered through stack/TC words or FP registers, and catch records re-installed while live or built from a stale top.
 */
// local
/** @returns {readonly unknown[]} */
function xavA64NegW6ReviewCases() {
  return [
    [
      "a64-neg-w6-rv-ldr-rx-frame-index",
      true,
      xavA64W6CloCall("xfn_w6f1", [
        [sym("movz"), 2n, 4n, 0n],
        [sym("movk"), 2n, 4096n, 1n],
        [sym("stur-x"), 2n, 29n, -16n],
        [sym("movz"), 1n, 65520n, 0n],
        [sym("movk"), 1n, 65535n, 1n],
        [sym("movk"), 1n, 65535n, 2n],
        [sym("movk"), 1n, 65535n, 3n],
        [sym("ldr-rx"), 0n, 1n, 29n, 0n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-rv-ldr-rx-tc-index",
      true,
      xavA64W6CloCall("xfn_w6f2", [
        [sym("movz"), 2n, 4n, 0n],
        [sym("movk"), 2n, 4096n, 1n],
        [sym("str-x"), 2n, 28n, 512n],
        [sym("movz"), 1n, 512n, 0n],
        [sym("ldr-rx"), 0n, 1n, 28n, 0n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-rv-ldr-rx-static-index",
      true,
      xavA64W6CloCall("xfn_w6f3", [[sym("adr-lbl-add"), 1n, "xstr_7", 2n], [sym("movz"), 2n, 6n, 0n], [sym("ldr-rx"), 0n, 2n, 1n, 0n]]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-rv-str-rx-frame-index",
      true,
      xavA64W6Framed("xfn_w6f4", [[sym("movz"), 1n, 40n, 0n], [sym("str-rx"), 0n, 1n, 29n, 0n]]),
      "forbidden indexed store with frame/stack/TC index x29"
    ],
    [
      "a64-neg-w6-rv-str-rx-tc-index",
      true,
      xavA64Dump("xfn_w6f5", [
        [sym("lbl"), "xfn_w6f5"],
        [sym("movz"), 1n, 504n, 0n],
        [sym("str-rx"), 0n, 1n, 28n, 0n],
        [sym("ret")]
      ]),
      "forbidden indexed store with frame/stack/TC index x28"
    ],
    [
      "a64-neg-w6-rv-str-rx-stack-index",
      true,
      xavA64W6Framed("xfn_w6f6", [[sym("mov-rr"), 2n, 31n], [sym("movz"), 1n, 48n, 0n], [sym("str-rw"), 0n, 1n, 2n, 0n]]),
      "forbidden indexed store with frame/stack/TC index x2"
    ],
    [
      "a64-neg-w6-rv-str-rx-static-index",
      true,
      xavA64Dump("xfn_w6f7", [
        [sym("lbl"), "xfn_w6f7"],
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("movz"), 2n, 0n, 0n],
        [sym("str-rx"), 0n, 2n, 1n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x1"
    ],
    [
      "a64-neg-w6-rv-sa-stack-spill",
      true,
      xavA64W6Framed("xfn_w6f8", [
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("stur-x"), 1n, 29n, -16n],
        [sym("ldur-x"), 2n, 29n, -16n],
        [sym("str-x"), 0n, 2n, 0n]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-tc-spill",
      true,
      xavA64Dump("xfn_w6f9", [
        [sym("lbl"), "xfn_w6f9"],
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("str-x"), 1n, 28n, 512n],
        [sym("ldr-x"), 2n, 28n, 512n],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-partial-spill",
      true,
      xavA64W6Framed("xfn_w6f10", [
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("stur-x"), 1n, 29n, -16n],
        [sym("stur-w"), 3n, 29n, -16n],
        [sym("ldur-x"), 2n, 29n, -16n],
        [sym("str-x"), 0n, 2n, 0n]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-below-sp",
      true,
      xavA64W6Framed("xfn_w6f11", [
        [sym("stp-pre"), 3n, 4n, 31n, -2n],
        [sym("ldp-post"), 3n, 4n, 31n, 2n],
        [sym("ldur-x"), 2n, 31n, -16n],
        [sym("str-x"), 0n, 2n, 0n]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-fmov",
      true,
      xavA64Dump("xfn_w6f12", [
        [sym("lbl"), "xfn_w6f12"],
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("fmov-dx"), 0n, 1n],
        [sym("fmov-xd"), 2n, 0n],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-scvtf",
      true,
      xavA64Dump("xfn_w6f13", [
        [sym("lbl"), "xfn_w6f13"],
        [sym("adr-lbl"), 1n, "xclo_w6"],
        [sym("scvtf-dx"), 0n, 1n],
        [sym("fadd-d"), 3n, 0n, 4n],
        [sym("fcvtzs-xd"), 2n, 3n],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-fp-reload",
      true,
      xavA64W6Framed("xfn_w6f14", [
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("stur-x"), 1n, 29n, -16n],
        [sym("ldur-d"), 0n, 29n, -16n],
        [sym("fmov-xd"), 2n, 0n],
        [sym("str-x"), 0n, 2n, 0n]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-fp-spill",
      true,
      xavA64W6Framed("xfn_w6f21", [
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("fmov-dx"), 0n, 1n],
        [sym("stur-d"), 0n, 29n, -16n],
        [sym("ldur-x"), 2n, 29n, -16n],
        [sym("str-x"), 0n, 2n, 0n]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-neon-lane",
      true,
      xavA64Dump("xfn_w6f22", [
        [sym("lbl"), "xfn_w6f22"],
        [sym("adr-lbl"), 1n, "xjtbl_w6"],
        [sym("v-dup-gpr"), sym("d2"), 0n, 1n],
        [sym("v-umov-d"), 2n, 0n, 1n],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
      "forbidden store through static code/data label address x2"
    ],
    [
      "a64-neg-w6-rv-sa-spill-static-load",
      true,
      xavA64W6CloCall("xfn_w6f15", [
        [sym("adr-lbl-add"), 1n, "xstr_7", 2n],
        [sym("stur-x"), 1n, 29n, -16n],
        [sym("ldur-x"), 2n, 29n, -16n],
        [sym("ldur-x"), 0n, 2n, 6n]
      ]),
      "unvalidated indirect call blr x16"
    ],
    [
      "a64-neg-w6-rv-reinstall-initial-frame",
      true,
      xavA64W6Framed("xfn_w6f16", [
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("cbz"), 1n, ".Li"],
        [sym("b"), ".Lo"],
        [sym("lbl"), ".Li"],
        [sym("add-i12"), 2n, 28n, 2n],
        [sym("add-i"), 2n, 2n, 512n],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lo"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("ldr-x"), 5n, 28n, 208n],
        [sym("add-i12"), 3n, 28n, 2n],
        [sym("add-i"), 3n, 3n, 512n],
        [sym("stp-off"), 5n, 29n, 3n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 3n, 16n],
        [sym("adr-lbl"), 0n, ".Lo"],
        [sym("str-x"), 0n, 3n, 24n],
        [sym("str-x"), 3n, 28n, 208n],
        [sym("lbl"), ".Lo"]
      ]),
      "TC initial catch frame installed while the catch top may be non-null"
    ],
    [
      "a64-neg-w6-rv-reinstall-record",
      true,
      xavA64W6InstallThen("xfn_w6f17", [
        [sym("ldr-x"), 5n, 28n, 208n],
        [sym("stp-off"), 5n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lh"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n]
      ]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-w6-rv-record-stale-top",
      true,
      xavA64W6InstallThen("xfn_w6f18", [
        [sym("add-i"), 3n, 1n, 32n],
        [sym("movz"), 12n, 63392n, 0n],
        [sym("add-r"), 11n, 28n, 12n],
        [sym("cmp-r"), 3n, 11n],
        [sym("bcond"), "cs", "rt_err_catch_depth"],
        [sym("stp-off"), 1n, 29n, 3n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 3n, 16n],
        [sym("adr-lbl"), 0n, ".Lh"],
        [sym("str-x"), 0n, 3n, 24n],
        [sym("str-x"), 3n, 28n, 208n]
      ]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-w6-rv-record-from-link",
      true,
      xavA64W6Framed("xfn_w6f19", [
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("ldr-x"), 4n, 1n, 0n],
        [sym("add-i"), 2n, 4n, 32n],
        [sym("movz"), 12n, 63392n, 0n],
        [sym("add-r"), 11n, 28n, 12n],
        [sym("cmp-r"), 2n, 11n],
        [sym("bcond"), "cs", ".Lo"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lo"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("lbl"), ".Lo"]
      ]),
      "forbidden store escaping TC/frame/stack pointer to memory"
    ],
    [
      "a64-neg-w6-rv-initial-frame-after-call",
      true,
      xavA64W6Framed("xfn_w6f20", [
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("cbz"), 1n, ".Li"],
        [sym("b"), ".Lo"],
        [sym("lbl"), ".Li"],
        [sym("bl"), "rt_b_car"],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("add-i12"), 2n, 28n, 2n],
        [sym("add-i"), 2n, 2n, 512n],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("str-x"), 0n, 2n, 16n],
        [sym("adr-lbl"), 0n, ".Lo"],
        [sym("str-x"), 0n, 2n, 24n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("lbl"), ".Lo"]
      ]),
      "TC initial catch frame installed while the catch top may be non-null"
    ],
    [
      "a64-neg-w6-rv-unwind-sa-gpr",
      true,
      xavA64W6CatchFn("xfn_w6f21", [
        [sym("adr-lbl"), 19n, "xjtbl_w6"],
        [sym("movz"), 0n, 0n, 0n],
        [sym("mov-rr"), 1n, 31n],
        [sym("bl"), "rt_b_error"]
      ], [[sym("str-x"), 0n, 19n, 0n]]),
      "forbidden store through static code/data label address x19"
    ],
    [
      "a64-neg-w6-rv-unwind-sa-fp",
      true,
      xavA64W6CatchFn("xfn_w6f22", [
        [sym("adr-lbl"), 0n, "xjtbl_w6"],
        [sym("fmov-dx"), 8n, 0n],
        [sym("movz"), 0n, 0n, 0n],
        [sym("mov-rr"), 1n, 31n],
        [sym("bl"), "rt_b_error"]
      ], [[sym("fmov-xd"), 1n, 8n], [sym("str-x"), 0n, 1n, 0n]]),
      "forbidden store through static code/data label address x1"
    ]
  ];
}

/**
 * Positive W6 fixtures: real closure provenance shapes (spill/reload across a call, static closure, csel with nil,
 * TC extra argument, verified rt_tail_guard / rt_alloc_clo / rt_b_funcall uses), d8..d15 save/restore, and the
 * fused multi-value catch-return unwind tail (A8).
 */
// local
/** @returns {readonly unknown[]} */
function xavA64W6PosCases() {
  return [
    [
      "a64-pos-w6-a7-spill-reload",
      true,
      xavA64W6CloCall("xfn_w6p1", [[sym("stur-x"), 0n, 29n, -16n], [sym("bl"), "rt_b_cons"], [sym("ldur-x"), 0n, 29n, -16n]])
    ],
    [
      "a64-pos-w6-a7-static-clo",
      true,
      xavA64W6CloCall("xfn_w6p2", [[sym("adr-lbl-add"), 0n, "xclo_w6p2", 4n]])
    ],
    [
      "a64-pos-w6-a7-csel-nil",
      true,
      xavA64W6CloCall("xfn_w6p3", [[sym("movz"), 16n, 7n, 0n], [sym("csel"), 0n, 0n, 16n, "gt"]])
    ],
    ["a64-pos-w6-a7-tc-extra-arg", true, xavA64W6CloCall("xfn_w6p4", [[sym("ldr-x"), 0n, 28n, 512n]])],
    ["a64-pos-w6-a7-call-result", true, xavA64W6CloCall("xfn_w6p5", [[sym("bl"), "rt_b_car"]])],
    [
      "a64-pos-w6-a7-tail-guard-entry",
      true,
      xavA64W6TailGuard("xfn_w6p6", [[sym("adr-lbl"), 10n, "xfn_w6sib"]])
    ],
    [
      "a64-pos-w6-a7-tail-guard-clo",
      true,
      xavA64W6TailGuard("xfn_w6p7", [
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", "rt_err_notfn"],
        [sym("mov-rr"), 9n, 0n],
        [sym("ldur-x"), 10n, 9n, 4n]
      ])
    ],
    [
      "a64-pos-w6-a7-alloc-clo",
      true,
      xavA64Dump2("xfn_w6p8", [
        [sym("lbl"), "xfn_w6p8"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("adr-lbl"), 0n, "xfn_w6sib"],
        [sym("movz"), 1n, 1n, 0n],
        [sym("movz"), 2n, 1n, 0n],
        [sym("movz"), 3n, 7n, 0n],
        [sym("bl"), "rt_alloc_clo"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w6-a7-funcall-argv",
      true,
      xavA64Dump("xfn_w6p9", [
        [sym("lbl"), "xfn_w6p9"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stur-x"), 0n, 29n, -16n],
        [sym("movz"), 0n, 1n, 0n],
        [sym("sub-i"), 1n, 29n, 16n],
        [sym("bl"), "rt_b_funcall"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w6-a6-pair-save-restore",
      true,
      xavA64Dump("xfn_w6p10", [
        [sym("lbl"), "xfn_w6p10"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("stp-d-off"), 9n, 8n, 29n, -2n],
        [sym("fmov-dx"), 8n, 0n],
        [sym("fadd-d"), 9n, 8n, 8n],
        [sym("bl"), "rt_b_cons"],
        [sym("ldp-d-off"), 9n, 8n, 29n, -2n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w6-a6-q-save-restore",
      true,
      xavA64Dump("xfn_w6p11", [
        [sym("lbl"), "xfn_w6p11"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("str-q"), 8n, 31n, 0n],
        [sym("v-add"), sym("s4"), 8n, 0n, 1n],
        [sym("v-dup-elt"), sym("s4"), 8n, 8n, 0n],
        [sym("ldr-q"), 8n, 31n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w6-rv-literal-spill-across-call",
      true,
      xavA64W6Framed("xfn_w6p15", [
        [sym("adr-lbl-add"), 0n, "xstr_7", 2n],
        [sym("stur-x"), 0n, 29n, -16n],
        [sym("bl"), "rt_b_car"],
        [sym("ldur-x"), 0n, 29n, -16n],
        [sym("movz"), 1n, 7n, 0n],
        [sym("bl"), "rt_b_cons"]
      ])
    ],
    ["a64-pos-w6-rv-ldr-rx-heap", true, xavA64W6CloCall("xfn_w6p16", [[sym("ldr-rx"), 0n, 1n, 2n, 1n]])],
    [
      "a64-pos-w6-rv-static-f64-scvtf",
      true,
      xavA64W6Framed("xfn_w6p18", [
        [sym("adr-lbl-add"), 0n, "xba_df64_1", 5n],
        [sym("tst-bm"), 0n, 0n, 2n],
        [sym("bcond"), "ne", ".Lz"],
        [sym("sbfm"), 0n, 0n, 3n, 63n],
        [sym("scvtf-dx"), 0n, 0n],
        [sym("fmov-dd"), 1n, 0n],
        [sym("lbl"), ".Lz"]
      ])
    ],
    [
      "a64-pos-w6-rv-str-rx-heap",
      true,
      xavA64Dump("xfn_w6p17", [[sym("lbl"), "xfn_w6p17"], [sym("str-rx"), 3n, 1n, 2n, 1n], [sym("ret")]])
    ],
    ["a64-pos-w6-catch-fn-call", true, xavA64W6CatchFn("xfn_w6p13", [[sym("bl"), "rt_b_car"]], null)],
    [
      "a64-pos-w6-catch-fn-throw",
      true,
      xavA64W6CatchFn("xfn_w6p14", [[sym("movz"), 0n, 0n, 0n], [sym("mov-rr"), 1n, 31n], [sym("bl"), "rt_b_error"]], null)
    ],
    [
      "a64-pos-w6-a8-fused-mv-catch-ret",
      true,
      xavA64Dump("xfn_w6p12", [
        [sym("lbl"), "xfn_w6p12"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("cbz"), 9n, "rt_unwind_return"],
        [sym("movz"), 16n, 2n, 0n],
        [sym("str-x"), 16n, 28n, 216n],
        [sym("ldr-x"), 16n, 9n, 8n],
        [sym("str-x"), 16n, 28n, 224n],
        [sym("ldr-x"), 16n, 9n, 0n],
        [sym("str-x"), 16n, 28n, 208n],
        [sym("ldp-off"), 29n, 16n, 9n, 1n],
        [sym("mov-rr"), 31n, 16n],
        [sym("ldr-x"), 16n, 9n, 24n],
        [sym("br"), 16n]
      ])
    ],
    [
      "a64-pos-w6-catch-enter-paired-5",
      true,
      xavA64Dump("xfn_w6p19", [
        [sym("lbl"), "xfn_w6p19"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 144n],
        [sym("stp-off"), 20n, 19n, 29n, -3n],
        [sym("stp-off"), 22n, 21n, 29n, -5n],
        [sym("stp-off"), 24n, 23n, 29n, -7n],
        [sym("stur-x"), 25n, 29n, -72n],
        [sym("stp-d-off"), 9n, 8n, 29n, -11n],
        [sym("stp-d-off"), 11n, 10n, 29n, -13n],
        [sym("stp-d-off"), 13n, 12n, 29n, -15n],
        [sym("stp-d-off"), 15n, 14n, 29n, -17n],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("cbz"), 1n, ".Lz"],
        [sym("add-i"), 2n, 1n, 32n],
        [sym("add-i12"), 0n, 28n, 15n],
        [sym("add-i"), 0n, 0n, 1952n],
        [sym("cmp-r"), 2n, 0n],
        [sym("bcond"), "cs", "rt_err_catch_depth"],
        [sym("b"), ".Lg"],
        [sym("lbl"), ".Lz"],
        [sym("add-i12"), 2n, 28n, 2n],
        [sym("add-i"), 2n, 2n, 512n],
        [sym("lbl"), ".Lg"],
        [sym("stp-off"), 1n, 29n, 2n, 0n],
        [sym("mov-rr"), 0n, 31n],
        [sym("adr-lbl"), 16n, ".Lh"],
        [sym("stp-off"), 0n, 16n, 2n, 2n],
        [sym("str-x"), 2n, 28n, 208n],
        [sym("movz"), 0n, 7n, 0n],
        [sym("bl"), "rt_b_car"],
        [sym("ldr-x"), 16n, 28n, 208n],
        [sym("ldr-x"), 16n, 16n, 0n],
        [sym("str-x"), 16n, 28n, 208n],
        [sym("b"), ".Ld"],
        [sym("lbl"), ".Lh"],
        [sym("ldp-off"), 20n, 19n, 29n, -3n],
        [sym("ldp-off"), 22n, 21n, 29n, -5n],
        [sym("ldp-off"), 24n, 23n, 29n, -7n],
        [sym("ldur-x"), 25n, 29n, -72n],
        [sym("ldp-d-off"), 9n, 8n, 29n, -11n],
        [sym("ldp-d-off"), 11n, 10n, 29n, -13n],
        [sym("ldp-d-off"), 13n, 12n, 29n, -15n],
        [sym("ldp-d-off"), 15n, 14n, 29n, -17n],
        [sym("lbl"), ".Ld"],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-vec-sub-bitwise-ishld",
      true,
      xavA64Dump("xfn_w7p1", [
        [sym("lbl"), "xfn_w7p1"],
        [sym("v-sub"), sym("d2"), 0n, 1n, 2n],
        [sym("v-fsub"), sym("d2"), 3n, 0n, 1n],
        [sym("v-fsub"), sym("s4"), 4n, 2n, 3n],
        [sym("v-and"), sym("b16"), 5n, 0n, 1n],
        [sym("v-eor"), sym("b16"), 6n, 5n, 2n],
        [sym("v-eor"), 7n, 6n, 3n],
        [sym("dmb-ishld")],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-vec-sub-d8-save-restore",
      true,
      xavA64Dump("xfn_w7p2", [
        [sym("lbl"), "xfn_w7p2"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("sub-i"), 31n, 31n, 16n],
        [sym("str-q"), 8n, 31n, 0n],
        [sym("v-fsub"), sym("d2"), 8n, 0n, 1n],
        [sym("v-eor"), 8n, 8n, 2n],
        [sym("ldr-q"), 8n, 31n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ])
    ]
  ];
}

/** Negative AArch64 MIR fixtures for v-sub/v-fsub/v-and/v-eor operand validation, d8..d15 saves, and fsa-m taint. */
// local
/** @returns {readonly unknown[]} */
function xavA64NegVecCases() {
  return [
    [
      "a64-neg-v-fsub-bad-arr",
      null,
      xavA64Dump("xfn_w7n1", [[sym("lbl"), "xfn_w7n1"], [sym("v-fsub"), sym("b16"), 0n, 1n, 2n], [sym("ret")]]),
      "invalid NEON 3-reg"
    ],
    [
      "a64-neg-v-and-bad-arr",
      null,
      xavA64Dump("xfn_w7n2", [[sym("lbl"), "xfn_w7n2"], [sym("v-and"), sym("s4"), 0n, 1n, 2n], [sym("ret")]]),
      "invalid NEON 3-reg"
    ],
    [
      "a64-neg-v-eor-bad-arr",
      null,
      xavA64Dump("xfn_w7n3", [[sym("lbl"), "xfn_w7n3"], [sym("v-eor"), sym("d2"), 0n, 1n, 2n], [sym("ret")]]),
      "invalid NEON v-eor"
    ],
    [
      "a64-neg-v-eor-4arg-bad-reg",
      null,
      xavA64Dump("xfn_w7n4", [[sym("lbl"), "xfn_w7n4"], [sym("v-eor"), 32n, 0n, 1n], [sym("ret")]]),
      "invalid NEON v-eor"
    ],
    [
      "a64-neg-v-sub-bad-reg",
      null,
      xavA64Dump("xfn_w7n5", [[sym("lbl"), "xfn_w7n5"], [sym("v-sub"), sym("d2"), 32n, 0n, 1n], [sym("ret")]]),
      "invalid NEON 3-reg"
    ],
    [
      "a64-neg-v-fsub-d8-clobber",
      null,
      xavA64Dump("xfn_w7n6", [[sym("lbl"), "xfn_w7n6"], [sym("v-fsub"), sym("d2"), 8n, 0n, 1n], [sym("ret")]]),
      "callee-saved"
    ],
    [
      "a64-neg-v-sub-d9-clobber",
      null,
      xavA64Dump("xfn_w7n7", [[sym("lbl"), "xfn_w7n7"], [sym("v-sub"), sym("s4"), 9n, 0n, 1n], [sym("ret")]]),
      "callee-saved"
    ],
    [
      "a64-neg-v-and-d10-clobber",
      null,
      xavA64Dump("xfn_w7n8", [[sym("lbl"), "xfn_w7n8"], [sym("v-and"), sym("b16"), 10n, 0n, 1n], [sym("ret")]]),
      "callee-saved"
    ],
    [
      "a64-neg-v-eor-5arg-d11-clobber",
      null,
      xavA64Dump("xfn_w7n9", [[sym("lbl"), "xfn_w7n9"], [sym("v-eor"), sym("b16"), 11n, 0n, 1n], [sym("ret")]]),
      "callee-saved"
    ],
    [
      "a64-neg-v-eor-4arg-d12-clobber",
      null,
      xavA64Dump("xfn_w7n10", [[sym("lbl"), "xfn_w7n10"], [sym("v-eor"), 12n, 0n, 1n], [sym("ret")]]),
      "callee-saved"
    ],
    [
      "a64-neg-v-eor-4arg-fsa-launder",
      null,
      xavA64Dump("xfn_w7n11", [
        [sym("lbl"), "xfn_w7n11"],
        [sym("adr-lbl"), 0n, "xglb_secret"],
        [sym("fmov-dx"), 0n, 0n],
        [sym("v-eor"), 1n, 0n, 2n],
        [sym("fmov-xd"), 3n, 1n],
        [sym("str-x"), 4n, 3n, 0n],
        [sym("ret")]
      ]),
      "static code/data label"
    ]
  ];
}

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
      xavA64Dump("xfn_w7a1", [
        [sym("lbl"), "xfn_w7a1"],
        [sym("movz"), 16n, 1000n, 0n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-increment",
      null,
      xavA64Dump("xfn_w7a2", [
        [sym("lbl"), "xfn_w7a2"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("add-i"), 16n, 16n, 1000n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-noop-store",
      null,
      xavA64Dump("xfn_w7a3", [
        [sym("lbl"), "xfn_w7a3"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("ret")]
      ]),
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
      xavA64Dump("xfn_w7a5", [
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
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-tc-alias-store",
      null,
      xavA64Dump("xfn_w7a6", [
        [sym("lbl"), "xfn_w7a6"],
        [sym("add-i"), 1n, 28n, 328n],
        [sym("movz"), 16n, 1000n, 0n],
        [sym("str-x"), 16n, 1n, 0n],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-sub-zero",
      null,
      xavA64Dump("xfn_w7a7", [
        [sym("lbl"), "xfn_w7a7"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("subs-i"), 16n, 16n, 0n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-stale-across-bl",
      null,
      xavA64Dump("xfn_w7a8", [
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
      ]),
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
      xavA64Dump("xfn_w7a10", [
        [sym("lbl"), "xfn_w7a10"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("cbz"), 0n, ".Lw7f"],
        [sym("movz"), 16n, 9n, 0n],
        [sym("lbl"), ".Lw7f"],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-sub-reg",
      null,
      xavA64Dump("xfn_w7a11", [
        [sym("lbl"), "xfn_w7a11"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("sub-r"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328]"
    ],
    [
      "a64-neg-w7-fuel-fd-loop-wrap",
      null,
      xavA64Dump("xfn_w7a12", [
        [sym("lbl"), "xfn_w7a12"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("lbl"), ".Lw7l"],
        [sym("subs-i"), 16n, 16n, 4095n],
        [sym("cbnz"), 0n, ".Lw7l"],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328] written"
    ],
    [
      "a64-neg-w7-fuel-store-no-trap",
      null,
      xavA64Dump("xfn_w7a13", [
        [sym("lbl"), "xfn_w7a13"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("subs-i"), 16n, 16n, 4095n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("ret")]
      ]),
      "not directly followed by the b.lt"
    ],
    [
      "a64-neg-w7-fuel-trap-bogus-label",
      null,
      xavA64Dump("xfn_w7a14", [
        [sym("lbl"), "xfn_w7a14"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "lt", ".Lw7n"],
        [sym("ret")],
        [sym("lbl"), ".Lw7n"],
        [sym("ret")]
      ]),
      "not directly followed by the b.lt"
    ],
    [
      "a64-neg-w7-fuel-sub-not-adjacent",
      null,
      xavA64Dump("xfn_w7a15", [
        [sym("lbl"), "xfn_w7a15"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("movz"), 0n, 0n, 0n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ]),
      "not directly after the subs-i"
    ],
    [
      "a64-neg-w7-fuel-sub-no-flags",
      null,
      xavA64Dump("xfn_w7a16", [
        [sym("lbl"), "xfn_w7a16"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("sub-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ]),
      "sandbox fuel [x28 + 328] written"
    ],
    [
      "a64-neg-w7-fuel-trap-not-lt",
      null,
      xavA64Dump("xfn_w7a17", [
        [sym("lbl"), "xfn_w7a17"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "le", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ]),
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
      xavA64Dump("xfn_w7ap1", [
        [sym("lbl"), "xfn_w7ap1"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 28n, 328n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w7-fuel-loop-tick",
      true,
      xavA64Dump("xfn_w7ap2", [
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
      ])
    ],
    [
      "a64-pos-w7-fuel-copy-tick",
      true,
      xavA64Dump("xfn_w7ap3", [
        [sym("lbl"), "xfn_w7ap3"],
        [sym("ldr-x"), 16n, 28n, 328n],
        [sym("mov-rr"), 17n, 16n],
        [sym("subs-i"), 17n, 17n, 4n],
        [sym("str-x"), 17n, 28n, 328n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w7-fuel-tc-alias-tick",
      true,
      xavA64Dump("xfn_w7ap4", [
        [sym("lbl"), "xfn_w7ap4"],
        [sym("add-i"), 1n, 28n, 320n],
        [sym("ldr-x"), 16n, 1n, 8n],
        [sym("subs-i"), 16n, 16n, 1n],
        [sym("str-x"), 16n, 1n, 8n],
        [sym("bcond"), "lt", "rt_sandbox_fuel_err"],
        [sym("ret")]
      ])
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
      xavA64Dump("xfn_w8a1", [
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
      ]),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-mixed-br",
      null,
      xavA64Dump("xfn_w8a2", [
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
      ]),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-mixed-tailguard",
      null,
      xavA64Dump("xfn_w8a3", [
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
      ]),
      "rt_tail_guard through x10 with the code word of a guarded closure other than the closure environment x9"
    ],
    [
      "a64-neg-w8-env-swap-after-load",
      null,
      xavA64Dump("xfn_w8a4", [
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
      ]),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-stale-env-copy",
      null,
      xavA64Dump("xfn_w8a5", [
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
      ]),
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
      xavA64Dump("xfn_w8a9", [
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
      ]),
      "not directly followed by the b.lt"
    ],
    [
      "a64-neg-w8-fuel-stub-cond-back",
      null,
      xavA64Dump("xfn_w8a10", [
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
      ]),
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
      xavA64Dump("xfn_w8a14", [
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
      ]),
      "closure environment"
    ],
    [
      "a64-neg-w8-merge-env",
      null,
      xavA64Dump("xfn_w8a15", [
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
      ]),
      "mixed closure code word and environment"
    ],
    [
      "a64-neg-w8-fuel-stub-label-chain",
      null,
      xavA64Dump("xfn_w8a16", [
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
      ]),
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
      xavA64Dump("xfn_w8ap1", [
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
      ])
    ],
    [
      "a64-pos-w8-load-via-x9",
      true,
      xavA64Dump("xfn_w8ap2", [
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
      ])
    ],
    [
      "a64-pos-w8-tailguard-env",
      true,
      xavA64Dump("xfn_w8ap3", [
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
      ])
    ],
    [
      "a64-pos-w8-dead-lambda-reader",
      true,
      xavA64Dump("xfn_lam_w8ap4", [[sym("lbl"), "xfn_lam_w8ap4"], [sym("ldur-x"), 0n, 9n, 36n], [sym("ret")]])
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
      xavA64Dump("xfn_w87a9", [[sym("lbl"), "xfn_w87a9"], [sym("adr-lbl-add"), 0n, "o5a1_xclo_lam_f2_8759", 4n], [sym("ret")]]),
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
      xavA64Dump("xfn_w87a12", [[sym("lbl"), "xfn_w87a12"], [sym("adr-lbl-add"), 0n, "xclo:w87ext", 4n], [sym("ret")]]),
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
      xavA64Dump("xfn_r85a4", [[sym("lbl"), "xfn_r85a4"], [sym("adr-lbl"), 0n, "xfn:r85ext"], [sym("ret")]]),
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
      xavA64Dump("xfn_r85b2", [[sym("lbl"), "xfn_r85b2"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "o5a1_xfn_lam_0"]]),
      "xfn_r85b2@2: forbidden cross-unit call/jump to non-exported label: o5a1_xfn_lam_0"
    ],
    [
      "a64-neg-r85b-b-bare-xfn",
      null,
      xavA64Dump("xfn_r85b3", [[sym("lbl"), "xfn_r85b3"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "xfn_evil"]]),
      "xfn_r85b3@2: forbidden cross-unit call/jump to non-exported label: xfn_evil"
    ],
    [
      "a64-neg-r85b-b-deadlam",
      null,
      xavA64Dump("xfn_r85b4", [[sym("lbl"), "xfn_r85b4"], [sym("movz"), 9n, 42n, 0n], [sym("b"), "xfn_lam_78"]]),
      "xfn_r85b4@2: forbidden cross-unit call/jump to non-exported label: xfn_lam_78"
    ],
    [
      "a64-neg-r85b-tg-plain-evil",
      null,
      xavA64Dump("xfn_r85b5", [
        [sym("lbl"), "xfn_r85b5"],
        [sym("adr-lbl"), 10n, "evil"],
        [sym("movz"), 9n, 42n, 0n],
        [sym("b"), "rt_tail_guard"]
      ]),
      "xfn_r85b5@3: rt_tail_guard target x10 is not a verified closure code word or function entry"
    ],
    [
      "a64-neg-r85b-adr-pfxlam",
      null,
      xavA64Dump("xfn_r85b6", [
        [sym("lbl"), "xfn_r85b6"],
        [sym("adr-lbl"), 10n, "o5a1_xfn_lam_0"],
        [sym("movz"), 9n, 42n, 0n],
        [sym("b"), "rt_tail_guard"]
      ]),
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
      xavA64Dump("xfn_r85b10", [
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
      ]),
      "xfn_r85b10: static closure record o5a1_xclo_lam_foo of a function this dump does not define"
    ],
    [
      "a64-neg-r85b-adr-ldr-xfn-colon",
      null,
      xavA64Dump("xfn_r85b11", [[sym("lbl"), "xfn_r85b11"], [sym("adr-ldr-x"), 0n, "xfn:foo"], [sym("ret")]]),
      "xfn_r85b11@1: forbidden adr-ldr-x of code or jump-table label: xfn:foo"
    ],
    [
      "a64-neg-r85b-adr-ldr-pfx-xfn",
      null,
      xavA64Dump("xfn_r85b12", [[sym("lbl"), "xfn_r85b12"], [sym("adr-ldr-x"), 0n, "o5a1_xfn_foo"], [sym("ret")]]),
      "xfn_r85b12@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xfn_foo"
    ],
    [
      "a64-neg-r85b-adr-ldr-pfx-jtbl",
      null,
      xavA64Dump("xfn_r85b13", [[sym("lbl"), "xfn_r85b13"], [sym("adr-ldr-x"), 0n, "o5a1_xjtbl_3"], [sym("ret")]]),
      "xfn_r85b13@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xjtbl_3"
    ],
    [
      "a64-neg-r85b-adr-ldr-alien",
      null,
      xavA64Dump("xfn_r85b14", [[sym("lbl"), "xfn_r85b14"], [sym("adr-ldr-x"), 0n, "alien_foo"], [sym("ret")]]),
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
      xavA64Dump("xfn:r85cg", [
        [sym("lbl"), "xfn:r85cg"],
        [sym("and-bm"), 17n, 0n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lx"],
        [sym("mov-rr"), 9n, 0n],
        [sym("lbl"), "xfn:mid"],
        [sym("ldur-x"), 0n, 9n, 36n],
        [sym("lbl"), ".Lx"],
        [sym("ret")]
      ]),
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
      xavA64Dump("xfn_w87ap4", [[sym("lbl"), "xfn_w87ap4"], [sym("adr-lbl-add"), 0n, "xclo:w87ext", 4n], [sym("ret")]])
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
      xavA64Dump("xfn_lam_9388", [
        [sym("lbl"), "xfn_lam_9388"],
        [sym("ldur-x"), 0n, 9n, 36n],
        [sym("and-bm"), 17n, 1n, 0n, 2n],
        [sym("cmp-i"), 17n, 4n],
        [sym("bcond"), "ne", ".Lq"],
        [sym("mov-rr"), 9n, 1n],
        [sym("b"), "xfn_lam_9388"],
        [sym("lbl"), ".Lq"],
        [sym("ret")]
      ]),
      "xfn_lam_9388@6: branch back to the entry of a function that reads x9 as its closure environment with an x9 other than its unmodified entry closure"
    ],
    [
      "a64-neg-w93-self-call-other-closure",
      null,
      xavA64Dump("xfn_lam_9389", [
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
      ]),
      "xfn_lam_9389@8: function xfn_lam_9389 reads x9 as its closure environment but is entered again with an x9 other than its unmodified entry closure"
    ],
    [
      "a64-neg-w93-self-tailguard-other-closure",
      null,
      xavA64Dump("xfn_lam_9390", [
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
      ]),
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
      xavA64Dump("xfn_w93a22", [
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
      ]),
      "xfn_w93a22@5: unknown dynamic sp adjustment"
    ],
    [
      "a64-neg-w93-ptrmask-overlap-adr-str",
      null,
      xavA64Dump("xfn_w93a23", [
        [sym("lbl"), "xfn_w93a23"],
        [sym("ldr-x"), 1n, 28n, 208n],
        [sym("adr-str-x"), 1n, 16n, "xglb_w93a23"],
        [sym("ret")]
      ]),
      "xfn_w93a23@2: forbidden adr-str-x escaping TC/frame/stack pointer to global"
    ],
    [
      "a64-neg-w93-ptrmask-overlap-fmov",
      null,
      xavA64Dump("xfn_w93a24", [[sym("lbl"), "xfn_w93a24"], [sym("ldr-x"), 1n, 28n, 208n], [sym("fmov-dx"), 0n, 1n], [sym("ret")]]),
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
      xavA64Dump("xfn_lam_9414", [
        [sym("lbl"), "xfn_lam_9414"],
        [sym("ldur-x"), 0n, 9n, 36n],
        [sym("cbz"), 0n, ".Lq"],
        [sym("adr-lbl"), 10n, "xfn_lam_9414"],
        [sym("movz"), 11n, 1n, 0n],
        [sym("b"), "rt_tail_guard"],
        [sym("lbl"), ".Lq"],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-w93-copy-round-trip-back-edge",
      true,
      xavA64Dump("xfn_lam_9415", [
        [sym("lbl"), "xfn_lam_9415"],
        [sym("mov-rr"), 1n, 9n],
        [sym("ldur-x"), 0n, 9n, 36n],
        [sym("mov-rr"), 9n, 1n],
        [sym("cbz"), 0n, ".Lq"],
        [sym("b"), "xfn_lam_9415"],
        [sym("lbl"), ".Lq"],
        [sym("ret")]
      ])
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
      xavA64Dump("xfn_w93ap6", [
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
      ])
    ]
  ];
}

/**
 * Positive AArch64 ISR x9 save/reload regression: entry-block save of x9 restored only in epilogue tail is not an
 * x9 closure-environment read.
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
    ]
  ];
}

/**
 * Negative AArch64 ISR x9 save/reload regressions: mid-body reload, sp-based ldp-off/ldr-w/ldp-post laundering,
 * and add-ext sp aliasing must still mark the callee as an x9 closure-environment reader.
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
      xavA64W6Framed("xfn_lnka01", [[sym("ldr-x"), 9n, 29n, 0n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
      ("xfn_lnka01@6: " + un + "9")
    ],
    [
      "a64-neg-link-saved-x29-sp-alias",
      true,
      xavA64W6Framed("xfn_lnka02", [[sym("ldr-x"), 9n, 31n, 32n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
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
      xavA64W6Framed("xfn_lnka04", [[sym("ldr-x"), 9n, 29n, 16n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
      ("xfn_lnka04@6: " + un + "9")
    ],
    [
      "a64-neg-link-unframed-caller-record",
      true,
      xavA64Dump("xfn_lnka05", [
        [sym("lbl"), "xfn_lnka05"],
        [sym("ldr-x"), 9n, 29n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n],
        [sym("ret")]
      ]),
      ("xfn_lnka05@3: " + un + "9")
    ],
    [
      "a64-neg-link-ldp-pair",
      true,
      xavA64W6Framed("xfn_lnka06", [[sym("ldp-off"), 9n, 10n, 29n, 0n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
      ("xfn_lnka06@6: " + un + "9")
    ],
    [
      "a64-neg-link-fp-load-d",
      true,
      xavA64W6Framed("xfn_lnka07", [
        [sym("ldr-d"), 0n, 29n, 0n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n]
      ]),
      ("xfn_lnka07@4: " + fp)
    ],
    [
      "a64-neg-link-fp-load-q",
      true,
      xavA64W6Framed("xfn_lnka08", [
        [sym("ldr-q"), 0n, 29n, 0n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n]
      ]),
      ("xfn_lnka08@4: " + fp)
    ],
    [
      "a64-neg-link-partial-w",
      true,
      xavA64W6Framed("xfn_lnka09", [[sym("ldr-w"), 9n, 29n, 0n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
      ("xfn_lnka09@6: " + un + "9")
    ],
    [
      "a64-neg-link-two-hop",
      true,
      xavA64W6Framed("xfn_lnka10", [
        [sym("ldr-x"), 9n, 29n, 0n],
        [sym("ldr-x"), 10n, 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 10n, 8n]
      ]),
      ("xfn_lnka10@7: " + un + "10")
    ],
    [
      "a64-neg-link-copy",
      true,
      xavA64W6Framed("xfn_lnka11", [
        [sym("ldr-x"), 9n, 29n, 0n],
        [sym("mov-rr"), 10n, 9n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 10n, 8n]
      ]),
      ("xfn_lnka11@7: " + un + "10")
    ],
    [
      "a64-neg-link-add",
      true,
      xavA64W6Framed("xfn_lnka12", [
        [sym("ldr-x"), 9n, 29n, 0n],
        [sym("add-i"), 10n, 9n, 8n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 10n, 0n]
      ]),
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
      xavA64W6Framed("xfn_lnka14", [[sym("ldur-x"), 9n, 29n, 4n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
      ("xfn_lnka14@6: " + un + "9")
    ],
    [
      "a64-neg-link-unframed-sp-caller-word",
      true,
      xavA64Dump("xfn_lnka15", [
        [sym("lbl"), "xfn_lnka15"],
        [sym("ldr-x"), 9n, 31n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n],
        [sym("ret")]
      ]),
      ("xfn_lnka15@3: " + un + "9")
    ],
    [
      "a64-neg-link-catch-record-x29",
      true,
      xavA64W6Framed("xfn_lnka16", [
        [sym("ldr-x"), 9n, 28n, 208n],
        [sym("ldr-x"), 10n, 9n, 8n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 10n, 8n]
      ]),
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
      xavA64Dump("xfn_lnka18", [
        [sym("lbl"), "xfn_lnka18"],
        [sym("stp-pre"), 29n, 30n, 31n, -2n],
        [sym("mov-rr"), 29n, 31n],
        [sym("ldr-x"), 0n, 29n, 0n],
        [sym("mov-rr"), 31n, 29n],
        [sym("ldp-post"), 29n, 30n, 31n, 2n],
        [sym("ret")]
      ]),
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
      xavA64W6Framed("xfn_lnkb02", [
        [sym("movz"), 9n, 7n, 0n],
        [sym("str-x"), 9n, 31n, 0n],
        [sym("ldr-x"), 10n, 31n, 0n],
        [sym("mov-rr"), 0n, 10n]
      ])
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
      xavA64W6Framed("xfn_lnkb05", [
        [sym("movz"), 16n, 2n, 0n],
        [sym("str-x"), 16n, 28n, 216n],
        [sym("ldr-x"), 16n, 29n, 0n],
        [sym("str-x"), 16n, 28n, 224n]
      ])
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
      xavA64W6Framed("xfn_tcla01", append(
        pub,
        [
          [sym("ldr-d"), 0n, 28n, 224n],
          [sym("fmov-xd"), 9n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      )),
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
      xavA64W6Framed("xfn_tcla03", append(
        pub,
        [
          [sym("ldp-d-off"), 0n, 1n, 28n, 27n],
          [sym("fmov-xd"), 9n, 1n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      )),
      ("xfn_tcla03@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldur-q-span",
      true,
      xavA64W6Framed("xfn_tcla04", append(
        pub,
        [
          [sym("ldur-q"), 0n, 28n, 216n],
          [sym("v-umov-d"), 9n, 0n, 1n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      )),
      ("xfn_tcla04@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldur-s-halves",
      true,
      xavA64W6Framed("xfn_tcla05", append(
        pub,
        [
          [sym("ldur-s"), 0n, 28n, 224n],
          [sym("ldur-s"), 1n, 28n, 228n],
          [sym("fmov-xs"), 9n, 0n],
          [sym("fmov-xs"), 10n, 1n],
          [sym("orr-r-lsl"), 0n, 9n, 10n, 32n]
        ]
      )),
      ("xfn_tcla05@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-tc-alias",
      true,
      xavA64W6Framed("xfn_tcla06", [
        [sym("ldr-x"), 16n, 29n, 0n],
        [sym("add-i"), 11n, 28n, 224n],
        [sym("str-x"), 16n, 11n, 0n],
        [sym("ldr-d"), 0n, 11n, 0n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n]
      ]),
      "xfn_tcla06@6: forbidden MV count/marker store through non-x28 TC copy [x28 + 224]"
    ],
    [
      "a64-neg-tcl-fp-tc-alias-load",
      true,
      xavA64W6Framed("xfn_tcla06b", [
        [sym("ldr-x"), 16n, 29n, 0n],
        [sym("str-x"), 16n, 28n, 224n],
        [sym("add-i"), 11n, 28n, 224n],
        [sym("ldr-d"), 0n, 11n, 0n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n]
      ]),
      ("xfn_tcla06b@7: " + fp)
    ],
    [
      "a64-neg-tcl-fp-own-x29",
      true,
      xavA64W6Framed("xfn_tcla07", [
        [sym("str-x"), 29n, 28n, 224n],
        [sym("ldr-d"), 0n, 28n, 224n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n]
      ]),
      ("xfn_tcla07@5: " + fp)
    ],
    [
      "a64-neg-tcl-fp-tc-base",
      true,
      xavA64W6Framed("xfn_tcla08", [
        [sym("ldr-d"), 0n, 28n, 0n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 0n, 0n],
        [sym("str-x"), 0n, 9n, 208n]
      ]),
      ("xfn_tcla08@4: " + fp)
    ],
    [
      "a64-neg-tcl-fp-ldp-q-span",
      true,
      xavA64W6Framed("xfn_tcla09", append(
        pub,
        [
          [sym("ldp-q-off"), 0n, 1n, 28n, 13n],
          [sym("fmov-xd"), 9n, 1n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      )),
      ("xfn_tcla09@6: " + fp)
    ],
    [
      "a64-neg-tcl-fp-unwind-record",
      true,
      xavA64W6Framed("xfn_tcla10", [
        [sym("ldr-d"), 0n, 28n, 344n],
        [sym("fmov-xd"), 9n, 0n],
        [sym("movz"), 0n, 4096n, 0n],
        [sym("str-x"), 0n, 9n, 8n]
      ]),
      ("xfn_tcla10@4: " + fp)
    ],
    [
      "a64-neg-tcl-ldar-marker",
      true,
      xavA64W6Framed("xfn_tclb01", append(
        pub,
        [
          [sym("add-i"), 10n, 28n, 224n],
          [sym("ldar-x"), 9n, 10n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      )),
      ("xfn_tclb01@9: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldaxr-marker",
      true,
      xavA64W6Framed("xfn_tclb02", append(
        pub,
        [
          [sym("add-i"), 10n, 28n, 224n],
          [sym("ldaxr-x"), 9n, 10n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 9n, 8n]
        ]
      )),
      ("xfn_tclb02@9: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldar-w-halves",
      true,
      xavA64W6Framed("xfn_tclb03", append(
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
      )),
      ("xfn_tclb03@12: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldar-ret",
      true,
      xavA64W6Framed("xfn_tclb04", append(pub, [[sym("add-i"), 10n, 28n, 224n], [sym("ldar-x"), 0n, 10n]])),
      ("xfn_tclb04@10: " + rx)
    ],
    [
      "a64-neg-tcl-ldar-tc-base",
      true,
      xavA64W6Framed("xfn_tclb05", [[sym("ldar-x"), 9n, 28n], [sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 9n, 208n]]),
      ("xfn_tclb05@6: " + un + "9")
    ],
    [
      "a64-neg-tcl-ldr-rx-base-ret",
      true,
      xavA64W6Framed("xfn_tclc01", append(pub, [[sym("movz"), 10n, 224n, 0n], [sym("ldr-rx"), 0n, 28n, 10n, 0n]])),
      ("xfn_tclc01@10: " + rx)
    ],
    [
      "a64-neg-tcl-ldr-rx-index-ret",
      true,
      xavA64W6Framed("xfn_tclc02", append(pub, [[sym("movz"), 10n, 224n, 0n], [sym("ldr-rx"), 0n, 10n, 28n, 0n]])),
      ("xfn_tclc02@10: " + rx)
    ],
    [
      "a64-neg-tcl-ldr-rx-heap-launder",
      true,
      xavA64W6Framed("xfn_tclc03", append(
        pub,
        [
          [sym("movz"), 10n, 224n, 0n],
          [sym("ldr-rx"), 9n, 28n, 10n, 0n],
          [sym("str-x"), 9n, 0n, 0n],
          [sym("ldr-x"), 11n, 0n, 0n],
          [sym("movz"), 0n, 4096n, 0n],
          [sym("str-x"), 0n, 11n, 8n]
        ]
      )),
      ("xfn_tclc03@8: " + es)
    ],
    [
      "a64-neg-tcl-ldr-rd-heap-launder",
      true,
      xavA64W6Framed("xfn_tclc04", append(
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
      )),
      ("xfn_tclc04@7: " + fp)
    ],
    [
      "a64-neg-tcl-ldr-rx-tc-alias-ret",
      true,
      xavA64W6Framed("xfn_tclc05", append(
        pub,
        [[sym("add-i"), 11n, 28n, 200n], [sym("movz"), 10n, 24n, 0n], [sym("ldr-rx"), 0n, 11n, 10n, 0n]]
      )),
      ("xfn_tclc05@11: " + rx)
    ],
    [
      "a64-neg-tcl-ldr-rx-unk-index-ret",
      true,
      xavA64W6Framed("xfn_tclc06", append(
        pub,
        [[sym("ldr-x"), 12n, 28n, 224n], [sym("movz"), 10n, 0n, 0n], [sym("ldr-rx"), 0n, 10n, 12n, 0n]]
      )),
      ("xfn_tclc06@11: " + rx)
    ],
    [
      "a64-neg-tcl-unwind-host-x29",
      true,
      xavA64W6Framed("xfn_tcld01", [[sym("ldr-x"), 9n, 28n, 344n], [sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 9n, 8n]]),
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
      xavA64W6Framed("xfn_tcld03", [[sym("add-i"), 11n, 28n, 320n], [sym("ldur-x"), 9n, 11n, 20n], [sym("str-x"), 9n, 0n, 0n]]),
      ("xfn_tcld03@6: " + es)
    ],
    [
      "a64-neg-tcl-span-crosses-8704",
      true,
      xavA64W6Framed("xfn_tcld04", [
        [sym("add-i"), 11n, 28n, 4095n],
        [sym("add-i"), 11n, 11n, 4095n],
        [sym("add-i"), 11n, 11n, 510n],
        [sym("ldur-x"), 9n, 11n, 0n],
        [sym("str-x"), 9n, 0n, 0n]
      ]),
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
      xavA64W6Framed("xfn_tclp01", [
        [sym("ldr-d"), 0n, 28n, 232n],
        [sym("ldr-q"), 1n, 28n, 512n],
        [sym("ldp-d-off"), 2n, 3n, 28n, 29n],
        [sym("ldur-s"), 4n, 28n, 216n],
        [sym("ldr-d"), 5n, 28n, 328n],
        [sym("ldp-q-off"), 6n, 7n, 28n, 33n]
      ])
    ],
    [
      "a64-pos-tcl-acquire-plain",
      true,
      xavA64W6Framed("xfn_tclp02", [
        [sym("add-i"), 10n, 28n, 232n],
        [sym("ldar-x"), 9n, 10n],
        [sym("str-x"), 9n, 0n, 0n],
        [sym("add-i"), 11n, 28n, 512n],
        [sym("ldaxr-w"), 12n, 11n],
        [sym("str-x"), 12n, 0n, 8n]
      ])
    ],
    [
      "a64-pos-tcl-gpr-plain",
      true,
      xavA64W6Framed("xfn_tclp03", [
        [sym("ldr-x"), 9n, 28n, 216n],
        [sym("str-x"), 9n, 0n, 0n],
        [sym("ldr-x"), 10n, 28n, 336n],
        [sym("str-x"), 10n, 0n, 8n],
        [sym("ldr-x"), 11n, 28n, 320n],
        [sym("str-x"), 11n, 0n, 16n],
        [sym("add-i12"), 13n, 28n, 15n],
        [sym("ldr-x"), 12n, 13n, 4056n],
        [sym("str-x"), 12n, 0n, 24n]
      ])
    ],
    [
      "a64-pos-tcl-span-edges",
      true,
      xavA64W6Framed("xfn_tclp04", [
        [sym("ldr-x"), 9n, 28n, 256n],
        [sym("str-x"), 9n, 0n, 0n],
        [sym("ldr-x"), 10n, 28n, 8696n],
        [sym("str-x"), 10n, 0n, 8n],
        [sym("ldr-x"), 11n, 28n, 496n],
        [sym("str-x"), 11n, 0n, 16n],
        [sym("ldr-x"), 12n, 28n, 168n],
        [sym("str-x"), 12n, 0n, 24n]
      ])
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
      xavA64W6Framed("xfn_r141c01", append(
        pub,
        append(
          lb,
          [[sym("add-r"), 10n, 28n, 11n], [sym("sub-r"), 10n, 10n, 12n], [sym("ldr-x"), 0n, 10n, 232n]]
        )
      )),
      ("xfn_r141c01@17: " + rx)
    ],
    [
      "a64-neg-r141c-lbl-tc-marker-launder",
      true,
      xavA64W6Framed("xfn_r141c02", append(
        pub,
        append(
          lb,
          append(
            [[sym("add-r"), 10n, 28n, 11n], [sym("sub-r"), 10n, 10n, 12n], [sym("ldr-x"), 9n, 10n, 232n]],
            ld
          )
        )
      )),
      ("xfn_r141c02@15: " + es)
    ],
    [
      "a64-neg-r141c-lbl-tc-marker-fp",
      true,
      xavA64W6Framed("xfn_r141c03", append(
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
      )),
      "xfn_r141c03@14: saved frame link escapes into an FP/SIMD register"
    ],
    [
      "a64-neg-r141c-lbl-x29-link",
      true,
      xavA64W6Framed("xfn_r141c04", append(
        lb,
        append(
          [[sym("add-r"), 10n, 29n, 12n], [sym("sub-r"), 10n, 10n, 11n], [sym("ldur-x"), 9n, 10n, -8n]],
          ld
        )
      )),
      ("xfn_r141c04@13: " + es)
    ],
    [
      "a64-neg-r141c-lbl-unwind-record",
      true,
      xavA64W6Framed("xfn_r141c05", append(
        lb,
        append(
          [[sym("add-r"), 10n, 28n, 12n], [sym("sub-r"), 10n, 10n, 11n], [sym("ldr-x"), 9n, 10n, 336n]],
          ld
        )
      )),
      ("xfn_r141c05@13: " + es)
    ],
    [
      "a64-neg-r141c-lbl-fn-entry",
      true,
      xavA64Dump2("xfn_r141c06", [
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
      ]),
      ("xfn_r141c06@11: " + rx)
    ],
    [
      "a64-neg-r141c-lbl-sp-ext",
      true,
      xavA64Dump("xfn_r141c07", cons(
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
      )),
      ("xfn_r141c07@12: " + rx)
    ],
    [
      "a64-neg-r141c-catch-x19-link",
      true,
      xavA64W6CatchFn("xfn_r141c08", [[sym("ldr-x"), 19n, 29n, 0n], [sym("b"), "rt_prim_oob"]], [[sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 19n, 8n]]),
      ("xfn_r141c08@38: " + un + "19")
    ],
    [
      "a64-neg-r141c-catch-x20-tc",
      true,
      xavA64W6CatchFn("xfn_r141c09", [[sym("mov-rr"), 20n, 28n], [sym("b"), "rt_prim_oob"]], [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 20n, 496n]]),
      ("xfn_r141c09@38: " + un + "20")
    ],
    [
      "a64-neg-r141c-catch-x19-ret",
      true,
      xavA64W6CatchFn("xfn_r141c10", [[sym("ldr-x"), 19n, 29n, 0n], [sym("bl"), "rt_b_car"], [sym("ldur-x"), 19n, 29n, -16n]], [[sym("mov-rr"), 0n, 19n]]),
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
      xavA64W6CatchFn("xfn_r141c16", [[sym("bl"), "rt_b_car"]], [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 22n, 0n]]),
      ("xfn_r141c16@37: " + un + "22")
    ],
    [
      "a64-neg-r141c-catch-x10-scratch",
      true,
      xavA64W6CatchFn("xfn_r141c12", [[sym("ldr-x"), 10n, 29n, 0n], [sym("bl"), "rt_b_car"]], [[sym("movz"), 0n, 4096n, 0n], [sym("str-x"), 0n, 10n, 8n]]),
      ("xfn_r141c12@38: " + un + "10")
    ],
    [
      "a64-neg-r141c-catch-x11-trap",
      true,
      xavA64W6CatchFn("xfn_r141c13", [[sym("add-i"), 11n, 29n, 0n], [sym("cbz"), 4n, "rt_prim_oob"]], [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 11n, 8n]]),
      ("xfn_r141c13@38: " + un + "11")
    ],
    [
      "a64-neg-r141c-catch-x21-stack",
      true,
      xavA64W6CatchFn("xfn_r141c14", [[sym("add-i"), 21n, 31n, 0n], [sym("bl"), "rt_b_car"], [sym("ldur-x"), 21n, 29n, -32n]], [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 21n, 0n]]),
      ("xfn_r141c14@39: " + un + "21")
    ],
    [
      "a64-neg-r141c-catch-x16-label",
      true,
      xavA64W6CatchFn("xfn_r141c15", [[sym("bl"), "rt_b_car"]], [[sym("movz"), 0n, 0n, 0n], [sym("str-x"), 0n, 16n, 0n]]),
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
      xavA64W6Framed("xfn_r141cp1", [
        [sym("movz"), 11n, 232n, 0n],
        [sym("add-r"), 10n, 28n, 11n],
        [sym("ldr-x"), 0n, 10n, 0n],
        [sym("movz"), 11n, 16n, 0n],
        [sym("add-r"), 10n, 31n, 11n],
        [sym("str-x"), 0n, 10n, 0n],
        [sym("movz"), 11n, 8n, 0n],
        [sym("sub-r"), 10n, 29n, 11n],
        [sym("str-x"), 0n, 10n, 0n]
      ])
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
      xavA64W6CatchFn("xfn_r141cp3", [
        [sym("ldr-x"), 1n, 29n, 0n],
        [sym("add-i"), 11n, 29n, 0n],
        [sym("mov-rr"), 12n, 28n],
        [sym("bl"), "rt_b_car"]
      ], [[sym("mov-rr"), 3n, 0n]])
    ],
    [
      "a64-pos-r141c-catch-mv-receive",
      true,
      xavA64W6CatchFn("xfn_r141cp4", [[sym("bl"), "rt_b_car"]], [
        [sym("ldp-off"), 17n, 16n, 28n, 27n],
        [sym("cmp-r"), 16n, 29n],
        [sym("movz"), 16n, 7n, 0n],
        [sym("ccmp-i"), 17n, 1n, 4n, "eq"],
        [sym("csel"), 1n, 1n, 16n, "gt"],
        [sym("ccmp-i"), 17n, 2n, 4n, "gt"],
        [sym("csel"), 2n, 2n, 16n, "gt"],
        [sym("str-x"), 31n, 28n, 224n],
        [sym("stp-off"), 1n, 2n, 0n, 0n]
      ])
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
      xavA64W6Framed("xfn_a64vscr1", [[sym("add-i"), 0n, 29n, 0n], [sym("bl"), "rt_fma_soft_v2f64"], [sym("movz"), 0n, 7n, 0n]]),
      "x86-64-only scratch helper on AArch64: rt_fma_soft_v2f64"
    ],
    [
      "a64-neg-vscr-fma-v4f32",
      true,
      xavA64W6Framed("xfn_a64vscr2", [[sym("add-i"), 0n, 29n, 0n], [sym("bl"), "rt_fma_soft_v4f32"], [sym("movz"), 0n, 7n, 0n]]),
      "x86-64-only scratch helper on AArch64: rt_fma_soft_v4f32"
    ],
    [
      "a64-neg-vscr-f16-narrow",
      true,
      xavA64W6Framed("xfn_a64vscr3", [[sym("mov-rr"), 0n, 28n], [sym("bl"), "rt_f16_narrow_v"], [sym("movz"), 0n, 7n, 0n]]),
      "x86-64-only scratch helper on AArch64: rt_f16_narrow_v"
    ],
    [
      "a64-neg-vscr-f16-widen",
      true,
      xavA64W6Framed("xfn_a64vscr4", [
        [sym("add-i"), 0n, 29n, 0n],
        [sym("movz"), 1n, 999n, 0n],
        [sym("bl"), "rt_f16_widen_v"],
        [sym("movz"), 0n, 7n, 0n]
      ]),
      "x86-64-only scratch helper on AArch64: rt_f16_widen_v"
    ],
    [
      "a64-neg-vscr-adr-lbl",
      true,
      xavA64W6Framed("xfn_a64vscr5", [[sym("adr-lbl"), 10n, "rt_fma_soft_v2f64"], [sym("movz"), 0n, 7n, 0n]]),
      "forbidden adr-lbl of runtime data or internal label: rt_fma_soft_v2f64"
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
        [sym("cbz"), 2n, "L1"],
        [sym("lbl"), "L1"],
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
      xavA64Dump("xfn_a64w2p1", [
        [sym("lbl"), "xfn_a64w2p1"],
        [sym("mrs-sysreg"), 1n, 16640n],
        [sym("msr-sysreg"), 0n, 16640n],
        [sym("isb")],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-d4a-tlbi-asid",
      null,
      xavA64Dump("xfn_a64w2p2", [
        [sym("lbl"), "xfn_a64w2p2"],
        [sym("dsb-ishst")],
        [sym("tlbi-aside1is"), 0n],
        [sym("dsb-ish")],
        [sym("isb")],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-d4a-tlbi-va",
      null,
      xavA64Dump("xfn_a64w2p3", [
        [sym("lbl"), "xfn_a64w2p3"],
        [sym("dsb-ishst")],
        [sym("tlbi-vae1is"), 0n],
        [sym("dsb-ish")],
        [sym("isb")],
        [sym("ret")]
      ])
    ],
    [
      "a64-pos-d4a-daif-irq",
      null,
      xavA64Dump("xfn_a64w2p4", [[sym("lbl"), "xfn_a64w2p4"], [sym("msr-daifset"), 2n], [sym("msr-daifclr"), 2n], [sym("ret")]])
    ],
    [
      "a64-pos-d4a-sgi-cntvct",
      null,
      xavA64Dump("xfn_a64w2p5", [
        [sym("lbl"), "xfn_a64w2p5"],
        [sym("mrs-sysreg"), 0n, 24322n],
        [sym("dsb-ishst")],
        [sym("msr-sysreg"), 1n, 18013n],
        [sym("isb")],
        [sym("ret")]
      ])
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
      xavA64Dump("xfn_a64w2n5", [[sym("lbl"), "xfn_a64w2n5"], [sym("movz"), 0n, 1n, 0n], [sym("ret")], [sym("tlbi-aside1is"), 0n]]),
      ("xfn_a64w2n5@3: " + sp + "tlbi-aside1is")
    ],
    [
      "a64-neg-d4a-strict-dead-daif",
      true,
      xavA64Dump("xfn_a64w2n6", [[sym("lbl"), "xfn_a64w2n6"], [sym("movz"), 0n, 1n, 0n], [sym("ret")], [sym("msr-daifclr"), 2n]]),
      ("xfn_a64w2n6@3: " + sp + "msr-daifclr")
    ],
    [
      "a64-neg-d4a-strict-ttbr0",
      true,
      xavA64Dump("xfn_a64w2n7", [[sym("lbl"), "xfn_a64w2n7"], [sym("msr-sysreg"), 0n, 16640n], [sym("ret")]]),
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
      xavA64Dump("xfn_a64w2n14", [[sym("lbl"), "xfn_a64w2n14"], [sym("msr-sysreg"), 28n, 16640n], [sym("ret")]]),
      "forbidden msr-sysreg from x28"
    ],
    [
      "a64-neg-d4a-tlbi-asid-tc-derived",
      null,
      xavA64Dump("xfn_a64w2n15", [[sym("lbl"), "xfn_a64w2n15"], [sym("mov-rr"), 0n, 28n], [sym("tlbi-aside1is"), 0n], [sym("ret")]]),
      "forbidden tlbi-aside1is from TC/unknown pointer x0"
    ],
    [
      "a64-neg-d4a-tlbi-va-tc-derived",
      null,
      xavA64Dump("xfn_a64w2n16", [[sym("lbl"), "xfn_a64w2n16"], [sym("add-i"), 0n, 28n, 16n], [sym("tlbi-vae1is"), 0n], [sym("ret")]]),
      "forbidden tlbi-vae1is from TC/unknown pointer x0"
    ],
    [
      "a64-neg-d4a-ttbr0-tc-derived",
      null,
      xavA64Dump("xfn_a64w2n17", [
        [sym("lbl"), "xfn_a64w2n17"],
        [sym("mov-rr"), 0n, 28n],
        [sym("msr-sysreg"), 0n, 16640n],
        [sym("ret")]
      ]),
      "forbidden msr-sysreg from TC/unknown pointer x0"
    ],
    [
      "a64-neg-d4a-ttbr0-unk-derived",
      null,
      xavA64Dump("xfn_a64w2n18", [
        [sym("lbl"), "xfn_a64w2n18"],
        [sym("add-r"), 0n, 28n, 1n],
        [sym("msr-sysreg"), 0n, 16640n],
        [sym("ret")]
      ]),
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
      xavA64Dump("xfn_r181bp1", [[sym("lbl"), "xfn_r181bp1"], [sym("movz"), 1n, 7n, 0n], [sym("udiv32"), 0n, 0n, 1n], [sym("ret")]])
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
      xavA64Dump("xfn_r181b01", [[sym("lbl"), "xfn_r181b01"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("hvc"), 0n]]),
      ("xfn_r181b01@3: " + sp + "hvc")
    ],
    [
      "a64-neg-r181b-dead-smc",
      true,
      xavA64Dump("xfn_r181b02", [[sym("lbl"), "xfn_r181b02"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("smc"), 0n]]),
      ("xfn_r181b02@3: " + sp + "smc")
    ],
    [
      "a64-neg-r181b-dead-wfi",
      true,
      xavA64Dump("xfn_r181b03", [[sym("lbl"), "xfn_r181b03"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("wfi")]]),
      ("xfn_r181b03@3: " + sp + "wfi")
    ],
    [
      "a64-neg-r181b-dead-mrs",
      true,
      xavA64Dump("xfn_r181b04", [
        [sym("lbl"), "xfn_r181b04"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("mrs-sysreg"), 0n, 24322n]
      ]),
      ("xfn_r181b04@3: " + sp + "mrs-sysreg")
    ],
    [
      "a64-neg-r181b-dead-msr",
      true,
      xavA64Dump("xfn_r181b05", [
        [sym("lbl"), "xfn_r181b05"],
        [sym("movz"), 0n, 7n, 0n],
        [sym("ret")],
        [sym("msr-sysreg"), 0n, 24345n]
      ]),
      ("xfn_r181b05@3: " + sp + "msr-sysreg")
    ],
    [
      "a64-neg-r181b-dead-dc-cvac",
      true,
      xavA64Dump("xfn_r181b06", [[sym("lbl"), "xfn_r181b06"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("dc-cvac"), 0n]]),
      ("xfn_r181b06@3: " + sp + "dc-cvac")
    ],
    [
      "a64-neg-r181b-dead-dc-civac",
      true,
      xavA64Dump("xfn_r181b07", [[sym("lbl"), "xfn_r181b07"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("dc-civac"), 0n]]),
      ("xfn_r181b07@3: " + sp + "dc-civac")
    ],
    [
      "a64-neg-r181b-dead-dc-ivac",
      true,
      xavA64Dump("xfn_r181b08", [[sym("lbl"), "xfn_r181b08"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("dc-ivac"), 0n]]),
      ("xfn_r181b08@3: " + sp + "dc-ivac")
    ],
    [
      "a64-neg-r181b-dead-ic-ivau",
      true,
      xavA64Dump("xfn_r181b09", [[sym("lbl"), "xfn_r181b09"], [sym("movz"), 0n, 7n, 0n], [sym("ret")], [sym("ic-ivau"), 0n]]),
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
      xavA64Dump("xfn_r181b11", [[sym("lbl"), "xfn_r181b11"], [sym("movz"), 1n, 2n, 0n], [sym("udiv32"), 0n, 28n, 1n], [sym("ret")]]),
      "xfn_r181b11@3: ret returns a frame/stack/TC pointer in x0"
    ],
    [
      "a64-neg-r181b-udiv32-rm-ptr-taint",
      true,
      xavA64Dump("xfn_r181b16", [[sym("lbl"), "xfn_r181b16"], [sym("movz"), 1n, 2n, 0n], [sym("udiv32"), 0n, 1n, 28n], [sym("ret")]]),
      "xfn_r181b16@3: ret returns a frame/stack/TC pointer in x0"
    ],
    [
      "a64-neg-r181b-udiv32-sa-taint",
      true,
      xavA64Dump("xfn_r181b12", [
        [sym("lbl"), "xfn_r181b12"],
        [sym("adr-lbl"), 2n, "xglb_u32"],
        [sym("movz"), 1n, 2n, 0n],
        [sym("udiv32"), 2n, 2n, 1n],
        [sym("str-x"), 0n, 2n, 0n],
        [sym("ret")]
      ]),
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
 * Run the complete AArch64 MIR verifier self-test suite (positives + negatives + CT SIMD taint + real compiled dumps).
 * Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
 */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtA @caps (!fs !exec !try) @returns {readonly unknown[]} */
function xavRunA64Selftest(comp, td, rtA, verbose) {
  const rtB = xavMakeRtTablesOpts(true);
  const negs = xavA64AcrNeg(xavPolAcrInternal(), append(
    xavA64NegPrivCases(),
    append(
      xavA64NegFrameCases(),
      append(
        xavA64NegPolicyCases(),
        append(
          xavA64NegHardeningCases(),
          append(
            xavA64NegRound2Cases(),
            append(
              xavA64NegB4CasesA(),
              append(
                xavA64NegB4CasesB(),
                append(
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
                                                                                                      append(xavA64NegR191hCasesC(), append(xavA64NegR191iCases(), xavA64NegCspCases()))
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
        )
      )
    )
  ));
  const poss = xavA64AcrPos(xavPolAcrPublic(), append(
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
                                          append(xavA64R191gPosCases(), append(xavA64R191hPosCases(), xavA64CspPosCases()))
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
  ));
  const [okp, np, errp] = xavA64RunPosLoop(poss, xavA64CspLegacyTbls(rtA), xavA64CspLegacyTbls(rtB), 0n);
  if ((okp === null)) {
    return [null, 0n, np, null, errp];
  } else {
    const [okn, nn, errn] = xavA64RunNegLoop(negs, xavA64CspLegacyTbls(rtA), xavA64CspLegacyTbls(rtB), 0n);
    if ((okn === null)) {
      return [null, nn, np, null, errn];
    } else {
      const rc = xavA64CspRunReal(comp, td, rtA);
      if (stringp(rc)) {
        return [null, nn, np, null, rc];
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
              al_wrap((al_wrap((nn + nct)) + rc)),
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

