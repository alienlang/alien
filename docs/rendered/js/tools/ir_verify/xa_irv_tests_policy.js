// [Alien pure view (js) | 8 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Build a 6-element MIR dump fixture with explicit jump-table metadata `jtbls`. */
// local
/** @param {string} fname @param {bigint} ngc @param {readonly unknown[]} insts @param {readonly unknown[]} jtbls @returns {readonly unknown[]} */
function xavPolJtblDump(fname, ngc, insts, jtbls) {
  return [sym("xa-air-mir-dump"), "v1pol", null, null, [[fname, ngc, 80n, true, insts, jtbls]]];
}

/** Build a 5-element MIR dump fixture (no jump-table metadata). */
// local
/** @param {string} fname @param {bigint} ngc @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavPolDump(fname, ngc, insts) {
  return [sym("xa-air-mir-dump"), "v1pol", null, null, [[fname, ngc, 80n, true, insts]]];
}

/** Positive Phase V1 policy fixtures: every case MUST pass Tier A (and those marked strict MUST pass Tier B too). */
// local
/** @returns {readonly unknown[]} */
function xavPolPosCases() {
  return [
    [
      "v1-pos-jtbl-cmp-jae",
      true,
      xavPolJtblDump("xfn_v1p1", 0n, [
        [0n, "xfn_v1p1"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [10n, 0n, 2n],
        [5n, "ae", "xjtd_v1p1"],
        [15n, 11n, "xjtbl_v1p1"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1p1"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1p1"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1p1", "xjta_v1p1", "xjtd_v1p1"]])
    ],
    [
      "v1-pos-jtbl-and-mask",
      true,
      xavPolJtblDump("xfn_v1p2", 0n, [
        [0n, "xfn_v1p2"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [31n, 0n, 3n],
        [15n, 11n, "xjtbl_v1p2"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1p2"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1p2"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1p2", "xjta_v1p2", "xjtd_v1p2", "xjtd_v1p2", "xjtd_v1p2"]])
    ],
    [
      "v1-pos-jtbl-shr-63",
      true,
      xavPolJtblDump("xfn_v1p3", 0n, [
        [0n, "xfn_v1p3"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [35n, 0n, 63n],
        [15n, 11n, "xjtbl_v1p3"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1p3"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1p3"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1p3", "xjta_v1p3", "xjtd_v1p3"]])
    ],
    [
      "v1-pos-staged-vec-window",
      true,
      xavPolDump("xfn_v1p4", 2n, [
        [0n, "xfn_v1p4"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 2n],
        [12n, 4n, 16n],
        [142n, 5n, -16n, 7n],
        [142n, 5n, -24n, 7n],
        [4n, 7n, 2n],
        [14n, 6n, 5n, -24n],
        [9n, "rt_b_vec"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ])
    ],
    [
      "v1-pos-strict-pure-clo",
      true,
      xavPolDump("xfn_v1p5", 0n, [
        [0n, "xfn_v1p5"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [15n, 0n, "rt_clo_car"],
        [11n, 0n, 4n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ])
    ],
    [
      "v1-pos-tierA-ffi",
      null,
      xavPolDump("xfn_v1p6", 0n, [
        [0n, "xfn_v1p6"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 7n, 0n],
        [4n, 6n, 0n],
        [9n, "rt_ffi_read_u8"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ])
    ]
  ];
}

/** Negative Phase V1.1 jump-table bounds fixtures: `(name strict-only-p dump expected-substr)`. */
// local
/** @returns {readonly unknown[]} */
function xavPolNegJtblCases() {
  return [
    [
      "v1-neg-jtbl-test-ri",
      null,
      xavPolJtblDump("xfn_v1n1", 0n, [
        [0n, "xfn_v1n1"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [13n, 0n, 1n],
        [15n, 11n, "xjtbl_v1n1"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n1"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1n1"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1n1", "xjta_v1n1", "xjtd_v1n1"]]),
      "not proven in [0, 2)"
    ],
    [
      "v1-neg-jtbl-sar-ri",
      null,
      xavPolJtblDump("xfn_v1n2", 0n, [
        [0n, "xfn_v1n2"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [36n, 0n, 63n],
        [15n, 11n, "xjtbl_v1n2"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n2"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1n2"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1n2", "xjta_v1n2", "xjtd_v1n2"]]),
      "not proven in [0, 2)"
    ],
    [
      "v1-neg-jtbl-signed-jge",
      null,
      xavPolJtblDump("xfn_v1n3", 0n, [
        [0n, "xfn_v1n3"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [10n, 0n, 2n],
        [5n, "ge", "xjtd_v1n3"],
        [15n, 11n, "xjtbl_v1n3"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n3"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1n3"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1n3", "xjta_v1n3", "xjtd_v1n3"]]),
      "not proven in [0, 2)"
    ],
    [
      "v1-neg-jtbl-oob-span",
      null,
      xavPolJtblDump("xfn_v1n4", 0n, [
        [0n, "xfn_v1n4"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [10n, 0n, 3n],
        [5n, "ae", "xjtd_v1n4"],
        [15n, 11n, "xjtbl_v1n4"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n4"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1n4"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1n4", "xjta_v1n4", "xjtd_v1n4"]]),
      "exceeds table span 2"
    ],
    [
      "v1-neg-jtbl-nonadj-cmp",
      null,
      xavPolJtblDump("xfn_v1n5", 0n, [
        [0n, "xfn_v1n5"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [10n, 0n, 2n],
        [1n, 0n, 3n],
        [5n, "ae", "xjtd_v1n5"],
        [15n, 11n, "xjtbl_v1n5"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n5"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1n5"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1n5", "xjta_v1n5", "xjtd_v1n5"]]),
      "not proven in [0, 2)"
    ],
    [
      "v1-neg-jtbl-and-too-wide",
      null,
      xavPolJtblDump("xfn_v1n6", 0n, [
        [0n, "xfn_v1n6"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [31n, 0n, 3n],
        [15n, 11n, "xjtbl_v1n6"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n6"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, "xjtd_v1n6"],
        [4n, 0n, 15n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ], [["xjtbl_v1n6", "xjta_v1n6", "xjtd_v1n6"]]),
      "exceeds table span 2"
    ],
    [
      "v1-neg-jtbl-nometa-failclosed",
      null,
      xavPolDump("xfn_v1n7", 0n, [
        [0n, "xfn_v1n7"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 0n, 0n],
        [15n, 11n, "xjtbl_v1n7"],
        [44n, 11n, 11n, 0n],
        [60n, 11n],
        [0n, "xjta_v1n7"],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "missing jump-table metadata"
    ]
  ];
}

/** Negative Phase V1.2 call.rt allowlist, --strict-unpriv, and argument provenance fixtures. */
// local
/** @returns {readonly unknown[]} */
function xavPolNegCallCases() {
  return [
    [
      "v1-neg-call-rt-pal-mprotect",
      null,
      xavPolDump("xfn_v1n8", 0n, [
        [0n, "xfn_v1n8"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 7n, 0n],
        [4n, 6n, 4096n],
        [4n, 2n, 7n],
        [9n, "rt_pal_mprotect"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "non-user-callable runtime routine: rt_pal_mprotect"
    ],
    [
      "v1-neg-call-rt-gc-run",
      null,
      xavPolDump("xfn_v1n9", 0n, [
        [0n, "xfn_v1n9"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [9n, "rt_gc_run"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "non-user-callable runtime routine: rt_gc_run"
    ],
    [
      "v1-neg-call-rt-acr-reactor",
      null,
      xavPolDump("xfn_v1n10", 0n, [
        [0n, "xfn_v1n10"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [9n, "rt_acr_reactor_poll"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "non-user-callable runtime routine: rt_acr_reactor_poll"
    ],
    [
      "v1-neg-strict-ffi",
      true,
      xavPolDump("xfn_v1n11", 0n, [
        [0n, "xfn_v1n11"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 7n, 0n],
        [4n, 6n, 0n],
        [9n, "rt_ffi_read_u8"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
    ],
    [
      "v1-neg-strict-write-file",
      true,
      xavPolDump("xfn_v1n12", 0n, [
        [0n, "xfn_v1n12"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 7n, 7n],
        [4n, 6n, 7n],
        [9n, "rt_b_write_file"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
    ],
    [
      "v1-neg-strict-clo-write-file",
      true,
      xavPolDump("xfn_v1n13", 0n, [
        [0n, "xfn_v1n13"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [15n, 0n, "rt_clo_write_file"],
        [11n, 0n, 4n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden lea-rip of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
    ],
    [
      "v1-neg-prov-tc-to-cons",
      null,
      xavPolDump("xfn_v1n14", 0n, [
        [0n, "xfn_v1n14"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [70n, 7n, 0n],
        [4n, 6n, 7n],
        [9n, "rt_b_cons"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "thread-context pointer passed in rdi to rt_b_cons"
    ],
    [
      "v1-neg-prov-frame-to-cons",
      null,
      xavPolDump("xfn_v1n15", 1n, [
        [0n, "xfn_v1n15"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 1n],
        [12n, 4n, 8n],
        [142n, 5n, -16n, 7n],
        [14n, 7n, 5n, -16n],
        [4n, 6n, 7n],
        [9n, "rt_b_cons"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "frame pointer passed in rdi to rt_b_cons"
    ],
    [
      "v1-neg-prov-staged-overrun",
      null,
      xavPolDump("xfn_v1n16", 1n, [
        [0n, "xfn_v1n16"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 1n],
        [12n, 4n, 8n],
        [142n, 5n, -16n, 7n],
        [4n, 7n, 2n],
        [14n, 6n, 5n, -16n],
        [9n, "rt_b_vec"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "overlaps protected frame header for rt_b_vec"
    ],
    [
      "v1-neg-prov-tc-callr",
      null,
      xavPolDump("xfn_v1n17", 0n, [
        [0n, "xfn_v1n17"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [70n, 11n, 0n],
        [59n, 11n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden indirect transfer to thread-context pointer in r11"
    ],
    [
      "v1-neg-prov-frame-callr",
      null,
      xavPolDump("xfn_v1n17b", 0n, [
        [0n, "xfn_v1n17b"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [14n, 11n, 5n, -16n],
        [59n, 11n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden indirect transfer to frame pointer in r11"
    ],
    [
      "v1-neg-prov-llbl-r10-callclo",
      null,
      xavPolDump("xfn_v1n18", 0n, [
        [0n, "xfn_v1n18"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 7n, 7n],
        [4n, 6n, 0n],
        [4n, 2n, 0n],
        [15n, 10n, 12n],
        [9n, "rt_call_clo"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [0n, 12n],
        [4n, 0n, 7n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "local code label passed in r10 to rt_call_clo"
    ],
    [
      "v1-neg-prov-staged-unbounded-cnt",
      null,
      xavPolDump("xfn_v1n19", 1n, [
        [0n, "xfn_v1n19"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 1n],
        [12n, 4n, 8n],
        [142n, 5n, -16n, 7n],
        [4n, 7n, 2147483647n],
        [14n, 6n, 5n, -16n],
        [9n, "rt_b_vec"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "has no proven upper bound for rt_b_vec"
    ],
    [
      "v1-neg-prov-staged-forged-base",
      null,
      xavPolDump("xfn_v1n20", 1n, [
        [0n, "xfn_v1n20"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 1n],
        [12n, 4n, 8n],
        [142n, 5n, -16n, 7n],
        [4n, 7n, 4n],
        [4n, 6n, 4096n],
        [9n, "rt_b_vec"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "is not a counted frame pointer for rt_b_vec"
    ],
    [
      "v1-neg-call-rt-arena-unwind",
      null,
      xavPolDump("xfn_v1n21", 0n, [
        [0n, "xfn_v1n21"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [1n, 7n, 5n],
        [70n, 6n, 0n],
        [9n, "rt_arena_unwind_to"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden standalone call to rt_arena_unwind_to"
    ],
    [
      "v1-neg-strict-par-run",
      true,
      xavPolDump("xfn_v1n22", 0n, [
        [0n, "xfn_v1n22"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [4n, 7n, 7n],
        [9n, "rt_b_par_run"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden effectful runtime routine under --strict-unpriv: rt_b_par_run"
    ],
    [
      "v1-neg-strict-cross-unit",
      true,
      xavPolDump("xfn_v1n23", 0n, [
        [0n, "xfn_v1n23"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [9n, "std_xfn:print_line"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      "forbidden cross-unit call/jump under --strict-unpriv: std_xfn:print_line"
    ],
    [
      "v1-neg-strict-cross-unit-quad",
      true,
      xavPolDump("xfn_v1n24", 0n, [
        [0n, "xfn_v1n24"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 0n],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n],
        [47n, "xfn_other_unit"]
      ]),
      "quad-label data word names a non-entry code label or forbidden runtime label: xfn_other_unit"
    ]
  ];
}

/** Run all positive Phase V1 policy checks against Tier A and (where marked) Tier B tables. */
// local
/** @param {readonly unknown[]} cases @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @param {bigint} cnt */
function xavRunPolPosLoop(cases, rtA, rtB, cnt) {
  if ((cases === null)) {
    return [true, cnt, null];
  } else {
    const c = head(cases);
    const nm = nth(0n, c);
    const alsoB = nth(1n, c);
    const dump = nth(2n, c);
    const [ok1, m1, _a1, _f1, _i1] = xavVerifyAirFormRt(dump, rtA);
    if ((ok1 === null)) {
      return [null, cnt, ("V1 policy positive failed (Tier A): " + nm + " -> " + m1)];
    } else if (al_truthy(alsoB)) {
      const [ok2, m2, _a2, _f2, _i2] = xavVerifyAirFormRt(dump, rtB);
      if ((ok2 === null)) {
        return [null, cnt, ("V1 policy positive failed (Tier B): " + nm + " -> " + m2)];
      } else {
        return xavRunPolPosLoop(tail(cases), rtA, rtB, al_wrap((cnt + 1n)));
      }
    } else {
      return xavRunPolPosLoop(tail(cases), rtA, rtB, al_wrap((cnt + 1n)));
    }
  }
}

/** Run all negative Phase V1 policy checks, verifying every PoC fails with its pinned diagnostic substring. */
// local
/** @param {readonly unknown[]} cases @param {readonly unknown[]} rtA @param {readonly unknown[]} rtB @param {bigint} cnt */
function xavRunPolNegLoop(cases, rtA, rtB, cnt) {
  if ((cases === null)) {
    return [true, cnt, null];
  } else {
    const c = head(cases);
    const nm = nth(0n, c);
    const strictOnly = nth(1n, c);
    const dump = nth(2n, c);
    const want = nth(3n, c);
    const tbls = (al_truthy(strictOnly) ? rtB : rtA);
    const [ok, msg, _a, _f, _i] = xavVerifyAirFormRt(dump, tbls);
    if (al_truthy(ok)) {
      return [null, cnt, ("V1 policy negative unexpectedly passed: " + nm)];
    } else if ((!(al_truthy(xavStrContainsP(msg, want))))) {
      return [null, cnt, ("V1 policy negative wrong reason: " + nm + " (want \"" + want + "\", got \"" + msg + "\")")];
    } else {
      return xavRunPolNegLoop(tail(cases), rtA, rtB, al_wrap((cnt + 1n)));
    }
  }
}

/** Execute the complete Phase V1 MIR soundness policy self-test suite (positives + negatives). */
/** @param {readonly unknown[]} rtA */
function xavRunV1PolicyTests(rtA) {
  const rtB = xavMakeRtTablesOpts(true);
  const negs = append(xavPolNegJtblCases(), xavPolNegCallCases());
  const [okp, np, errp] = xavRunPolPosLoop(xavPolPosCases(), rtA, rtB, 0n);
  if ((okp === null)) {
    return [null, 0n, 0n, errp];
  } else {
    const [okn, nn, errn] = xavRunPolNegLoop(negs, rtA, rtB, 0n);
    if ((okn === null)) {
      return [null, np, nn, errn];
    } else {
      return [true, np, nn, null];
    }
  }
}

