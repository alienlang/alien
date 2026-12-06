// [Alien pure view (rust) | 17 fns, 0 structs | 2 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Build a 5-element AArch64 MIR dump fixture (no jump-table metadata).
// local
fn xav_a64_dump(fname: String, insts: Vec<Val>) -> Vec<Val> {
    vec![sym("xa-air-a64-mir-dump"), "a64-test", None, None, vec![vec![fname, 0, 32, true, insts]]]
}

/// Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata.
// local
fn xav_a64_jtbl_dump(fname: String, insts: Vec<Val>, jtbls: Vec<Val>) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        None,
        None,
        vec![vec![fname, 0, 32, true, insts, jtbls]]
    ]
}

/// Positive AArch64 MIR fixtures `(name strict-also-p dump)`.
// local
fn xav_a64_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-frameless-leaf",
            true,
            xav_a64_dump("xfn_a64p1", vec![
                vec![sym("lbl"), "xfn_a64p1"],
                vec![sym("add-i"), 0, 0, 8],
                vec![sym("dmb-ish")],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-pos-framed-cs-call",
            true,
            xav_a64_dump("xfn_a64p2", vec![
                vec![sym("lbl"), "xfn_a64p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("stp-off"), 20, 19, 29, -3],
                vec![sym("mov-rr"), 19, 0],
                vec![sym("mov-rr"), 20, 1],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldp-off"), 20, 19, 29, -3],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-pos-jtbl-cmp-cs",
            true,
            xav_a64_jtbl_dump("xfn_a64p3", vec![
                vec![sym("lbl"), "xfn_a64p3"],
                vec![sym("cmp-i"), 0, 2],
                vec![sym("bcond"), "cs", "xjtd_p3"],
                vec![sym("adr-lbl"), 16, "xjtbl_p3"],
                vec![sym("ldr-rx"), 16, 16, 0, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_p3"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "xjtd_p3"],
                vec![sym("movz"), 0, 15, 0],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_p3", "xjta_p3", "xjtd_p3"]])
        ],
        vec![
            "a64-pos-jtbl-and-bm",
            true,
            xav_a64_jtbl_dump("xfn_a64p4", vec![
                vec![sym("lbl"), "xfn_a64p4"],
                vec![sym("and-bm"), 1, 0, 0, 1],
                vec![sym("adr-lbl"), 16, "xjtbl_p4"],
                vec![sym("ldr-rx"), 16, 16, 1, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_p4"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "xjtd_p4"],
                vec![sym("movz"), 0, 15, 0],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_p4", "xjta_p4", "xjtd_p4", "xjtd_p4", "xjtd_p4"]])
        ],
        vec![
            "a64-pos-heap-bump-alloc",
            true,
            xav_a64_dump("xfn_a64p5", vec![
                vec![sym("lbl"), "xfn_a64p5"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("add-i"), 16, 27, 24],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 0, 27],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("b"), ".Ldone"],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 24, 0],
                vec![sym("bl"), "rt_alloc"],
                vec![sym("lbl"), ".Ldone"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-pos-verified-clo-blr",
            true,
            xav_a64_dump("xfn_a64p6", vec![
                vec![sym("lbl"), "xfn_a64p6"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("and-bm"), 17, 0, 0, 2],
                vec![sym("cmp-i"), 17, 4],
                vec![sym("bcond"), "ne", ".Lslow"],
                vec![sym("mov-rr"), 9, 0],
                vec![sym("ldur-x"), 16, 9, 4],
                vec![sym("blr"), 16],
                vec![sym("b"), ".Ldone"],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("lbl"), ".Ldone"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-pos-strict-pure-clo",
            true,
            xav_a64_dump("xfn_a64p7", vec![vec![sym("lbl"), "xfn_a64p7"], vec![sym("adr-lbl-add"), 0, "rt_clo_car", 4], vec![sym("ret")]])
        ],
        vec![
            "a64-pos-tierA-ffi",
            None,
            xav_a64_dump("xfn_a64p8", vec![
                vec![sym("lbl"), "xfn_a64p8"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "rt_ffi_read_u8"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 1: privileged/system ops, standalone brk, x18, and unvalidated br/blr.
// local
fn xav_a64_neg_priv_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-priv-svc",
            None,
            xav_a64_dump("xfn_a64n1", vec![
                vec![sym("lbl"), "xfn_a64n1"],
                vec![sym("movz"), 8, 93, 0],
                vec![sym("svc"), 0],
                vec![sym("ret")]
            ]),
            "forbidden privileged/system instruction: svc"
        ],
        vec![
            "a64-neg-priv-hvc",
            None,
            xav_a64_dump("xfn_a64n2", vec![vec![sym("lbl"), "xfn_a64n2"], vec![sym("hvc"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: hvc"
        ],
        vec![
            "a64-neg-priv-smc",
            None,
            xav_a64_dump("xfn_a64n3", vec![vec![sym("lbl"), "xfn_a64n3"], vec![sym("smc"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: smc"
        ],
        vec![
            "a64-neg-priv-msr-tpidr",
            None,
            xav_a64_dump("xfn_a64n4", vec![vec![sym("lbl"), "xfn_a64n4"], vec![sym("msr-tpidr"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: msr-tpidr"
        ],
        vec![
            "a64-neg-priv-mrs-tpidr",
            None,
            xav_a64_dump("xfn_a64n5", vec![vec![sym("lbl"), "xfn_a64n5"], vec![sym("mrs-tpidr"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: mrs-tpidr"
        ],
        vec![
            "a64-neg-priv-dc-cvau",
            None,
            xav_a64_dump("xfn_a64n6", vec![vec![sym("lbl"), "xfn_a64n6"], vec![sym("dc-cvau"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: dc-cvau"
        ],
        vec![
            "a64-neg-standalone-brk",
            None,
            xav_a64_dump("xfn_a64n7", vec![vec![sym("lbl"), "xfn_a64n7"], vec![sym("brk"), 0], vec![sym("ret")]]),
            "forbidden standalone brk"
        ],
        vec![
            "a64-neg-write-x18",
            None,
            xav_a64_dump("xfn_a64n8", vec![vec![sym("lbl"), "xfn_a64n8"], vec![sym("movz"), 18, 1, 0], vec![sym("ret")]]),
            "forbidden write to platform register x18"
        ],
        vec![
            "a64-neg-unvalidated-br",
            None,
            xav_a64_dump("xfn_a64n9", vec![vec![sym("lbl"), "xfn_a64n9"], vec![sym("br"), 0]]),
            "unvalidated indirect branch br x0"
        ],
        vec![
            "a64-neg-unvalidated-blr",
            None,
            xav_a64_dump("xfn_a64n10", vec![
                vec![sym("lbl"), "xfn_a64n10"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("blr"), 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unvalidated indirect call blr x0"
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 2: stack alignment, frame pairing, below-SP writes, x29/x30 & callee-saved.
// local
fn xav_a64_neg_frame_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-unaligned-sp",
            None,
            xav_a64_dump("xfn_a64n11", vec![
                vec![sym("lbl"), "xfn_a64n11"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 8],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unaligned stack pointer sp"
        ],
        vec![
            "a64-neg-write-below-sp",
            None,
            xav_a64_dump("xfn_a64n12", vec![vec![sym("lbl"), "xfn_a64n12"], vec![sym("stur-x"), 0, 31, -8], vec![sym("ret")]]),
            "write below stack pointer sp"
        ],
        vec![
            "a64-neg-x29-clobber-saved-lr",
            None,
            xav_a64_dump("xfn_a64n13", vec![
                vec![sym("lbl"), "xfn_a64n13"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("stur-x"), 0, 29, 8],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "overwrites saved x29/x30"
        ],
        vec![
            "a64-neg-x29-below-sp",
            None,
            xav_a64_dump("xfn_a64n14", vec![
                vec![sym("lbl"), "xfn_a64n14"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("stur-x"), 0, 29, -32],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "write below stack pointer sp"
        ],
        vec![
            "a64-neg-corrupt-x29",
            None,
            xav_a64_dump("xfn_a64n15", vec![vec![sym("lbl"), "xfn_a64n15"], vec![sym("movz"), 29, 0, 0], vec![sym("ret")]]),
            "corrupted frame pointer x29"
        ],
        vec![
            "a64-neg-corrupt-x30",
            None,
            xav_a64_dump("xfn_a64n16", vec![vec![sym("lbl"), "xfn_a64n16"], vec![sym("movz"), 30, 0, 0], vec![sym("ret")]]),
            "corrupted link register x30"
        ],
        vec![
            "a64-neg-unbalanced-ret",
            None,
            xav_a64_dump("xfn_a64n17", vec![
                vec![sym("lbl"), "xfn_a64n17"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("ret")]
            ]),
            "unbalanced x29/x30 frame"
        ],
        vec![
            "a64-neg-call-unsaved-x30",
            None,
            xav_a64_dump("xfn_a64n18", vec![vec![sym("lbl"), "xfn_a64n18"], vec![sym("bl"), "rt_b_cons"], vec![sym("ret")]]),
            "clobbers unsaved link register x30"
        ],
        vec![
            "a64-neg-unrestored-x19",
            None,
            xav_a64_dump("xfn_a64n19", vec![
                vec![sym("lbl"), "xfn_a64n19"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("movz"), 19, 42, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unrestored callee-saved register"
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 3: heap/TC integrity (x26/x27/x28), Tier A/B call policy, and branches/jtbls.
// local
fn xav_a64_neg_policy_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-clobber-x28",
            None,
            xav_a64_dump("xfn_a64n20", vec![vec![sym("lbl"), "xfn_a64n20"], vec![sym("movz"), 28, 0, 0], vec![sym("ret")]]),
            "forbidden modification of TC register x28"
        ],
        vec![
            "a64-neg-private-tc-store",
            None,
            xav_a64_dump("xfn_a64n21", vec![vec![sym("lbl"), "xfn_a64n21"], vec![sym("str-x"), 0, 28, 504], vec![sym("ret")]]),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        vec![
            "a64-neg-clobber-x26",
            None,
            xav_a64_dump("xfn_a64n22", vec![vec![sym("lbl"), "xfn_a64n22"], vec![sym("movz"), 26, 0, 0], vec![sym("ret")]]),
            "forbidden modification of heap-limit register x26"
        ],
        vec![
            "a64-neg-corrupt-x27",
            None,
            xav_a64_dump("xfn_a64n23", vec![vec![sym("lbl"), "xfn_a64n23"], vec![sym("movz"), 27, 0, 0], vec![sym("ret")]]),
            "corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-unaligned-x27",
            None,
            xav_a64_dump("xfn_a64n24", vec![vec![sym("lbl"), "xfn_a64n24"], vec![sym("add-i"), 27, 27, 3], vec![sym("ret")]]),
            "unaligned or non-positive heap pointer bump on x27"
        ],
        vec![
            "a64-neg-unguarded-x27-mov",
            None,
            xav_a64_dump("xfn_a64n25", vec![
                vec![sym("lbl"), "xfn_a64n25"],
                vec![sym("add-i"), 16, 27, 24],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("ret")]
            ]),
            "corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-call-rt-pal",
            None,
            xav_a64_dump("xfn_a64n26", vec![
                vec![sym("lbl"), "xfn_a64n26"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "rt_pal_mprotect"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "non-user-callable runtime routine: rt_pal_mprotect"
        ],
        vec![
            "a64-neg-call-rt-gc-run",
            None,
            xav_a64_dump("xfn_a64n27", vec![
                vec![sym("lbl"), "xfn_a64n27"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "rt_gc_run"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        vec![
            "a64-neg-strict-write-file",
            true,
            xav_a64_dump("xfn_a64n28", vec![
                vec![sym("lbl"), "xfn_a64n28"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "rt_b_write_file"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
        ],
        vec![
            "a64-neg-strict-ffi",
            true,
            xav_a64_dump("xfn_a64n29", vec![
                vec![sym("lbl"), "xfn_a64n29"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "rt_ffi_read_u8"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
        ],
        vec![
            "a64-neg-strict-clo-write",
            true,
            xav_a64_dump("xfn_a64n30", vec![
                vec![sym("lbl"), "xfn_a64n30"],
                vec![sym("adr-lbl-add"), 0, "rt_clo_write_file", 4],
                vec![sym("ret")]
            ]),
            "forbidden adr-lbl of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
        ],
        vec![
            "a64-neg-strict-cross-unit",
            true,
            xav_a64_dump("xfn_a64n31", vec![
                vec![sym("lbl"), "xfn_a64n31"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "xfn_external_unverified"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden cross-unit call/jump under --strict-unpriv: xfn_external_unverified"
        ],
        vec![
            "a64-neg-undef-local-br",
            None,
            xav_a64_dump("xfn_a64n32", vec![vec![sym("lbl"), "xfn_a64n32"], vec![sym("b"), ".Lmissing_target"]]),
            "branch to undefined local label: .Lmissing_target"
        ],
        vec![
            "a64-neg-jtbl-oob",
            None,
            xav_a64_jtbl_dump("xfn_a64n33", vec![
                vec![sym("lbl"), "xfn_a64n33"],
                vec![sym("cmp-i"), 0, 3],
                vec![sym("bcond"), "cs", "xjtd_n33"],
                vec![sym("adr-lbl"), 16, "xjtbl_n33"],
                vec![sym("ldr-rx"), 16, 16, 0, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_n33"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "xjtd_n33"],
                vec![sym("movz"), 0, 15, 0],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_n33", "xjta_n33", "xjtd_n33"]]),
            "exceeds table span 2"
        ],
        vec![
            "a64-neg-jtbl-signed-ge",
            None,
            xav_a64_jtbl_dump("xfn_a64n34", vec![
                vec![sym("lbl"), "xfn_a64n34"],
                vec![sym("cmp-i"), 0, 2],
                vec![sym("bcond"), "ge", "xjtd_n34"],
                vec![sym("adr-lbl"), 16, "xjtbl_n34"],
                vec![sym("ldr-rx"), 16, 16, 0, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_n34"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "xjtd_n34"],
                vec![sym("movz"), 0, 15, 0],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_n34", "xjta_n34", "xjtd_n34"]]),
            "not proven in [0, 2)"
        ],
        vec![
            "a64-neg-jtbl-nometa",
            None,
            xav_a64_dump("xfn_a64n35", vec![
                vec![sym("lbl"), "xfn_a64n35"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("adr-lbl"), 16, "xjtbl_n35"],
                vec![sym("ldr-rx"), 16, 16, 0, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_n35"],
                vec![sym("ret")]
            ]),
            "missing jump-table metadata for xjtbl_n35"
        ],
        vec![
            "a64-neg-fp-copy-clobber-lr",
            None,
            xav_a64_dump("xfn_a64n36", vec![
                vec![sym("lbl"), "xfn_a64n36"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("add-i"), 17, 29, 8],
                vec![sym("str-x"), 0, 17, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "overwrites saved x29/x30"
        ],
        vec![
            "a64-neg-fp-copy-below-sp",
            None,
            xav_a64_dump("xfn_a64n37", vec![
                vec![sym("lbl"), "xfn_a64n37"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("sub-i"), 17, 29, 512],
                vec![sym("str-x"), 0, 17, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "write below stack pointer sp"
        ],
        vec![
            "a64-neg-tc-copy-private-store",
            None,
            xav_a64_dump("xfn_a64n38", vec![
                vec![sym("lbl"), "xfn_a64n38"],
                vec![sym("add-i"), 17, 28, 504],
                vec![sym("str-x"), 0, 17, 0],
                vec![sym("ret")]
            ]),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        vec![
            "a64-neg-adr-str-rt-global",
            None,
            xav_a64_dump("xfn_a64n39", vec![
                vec![sym("lbl"), "xfn_a64n39"],
                vec![sym("adr-str-x"), 0, 17, "rt_sa_main_tc"],
                vec![sym("ret")]
            ]),
            "forbidden adr-str-x to non-global/counter label: rt_sa_main_tc"
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 4: adversarial red-team hardening (C1-C4, H1-H3, M1-M4).
// local
fn xav_a64_neg_hardening_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-c1-stp-pre-x28",
            None,
            xav_a64_dump("xfn_a64c1a", vec![vec![sym("lbl"), "xfn_a64c1a"], vec![sym("stp-pre"), 0, 1, 28, 8], vec![sym("ret")]]),
            "forbidden stp-pre writeback on non-sp base x28"
        ],
        vec![
            "a64-neg-c1-ldp-post-x28",
            None,
            xav_a64_dump("xfn_a64c1b", vec![vec![sym("lbl"), "xfn_a64c1b"], vec![sym("ldp-post"), 0, 1, 28, 2], vec![sym("ret")]]),
            "forbidden ldp-post writeback on non-sp base x28"
        ],
        vec![
            "a64-neg-c2-launder-orr-x28",
            None,
            xav_a64_dump("xfn_a64c2a", vec![
                vec![sym("lbl"), "xfn_a64c2a"],
                vec![sym("orr-r"), 0, 31, 28],
                vec![sym("str-x"), 1, 0, 504],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-c2-launder-add-lsl-x28",
            None,
            xav_a64_dump("xfn_a64c2b", vec![
                vec![sym("lbl"), "xfn_a64c2b"],
                vec![sym("movz"), 1, 0, 0],
                vec![sym("add-r-lsl"), 0, 28, 1, 0],
                vec![sym("str-x"), 1, 0, 504],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-c2-launder-csel-x29",
            None,
            xav_a64_dump("xfn_a64c2c", vec![
                vec![sym("lbl"), "xfn_a64c2c"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("csel"), 0, 29, 1, "eq"],
                vec![sym("str-x"), 2, 0, 8],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-c2-launder-fmov-x28",
            None,
            xav_a64_dump("xfn_a64c2d", vec![
                vec![sym("lbl"), "xfn_a64c2d"],
                vec![sym("fmov-dx"), 0, 28],
                vec![sym("fmov-xd"), 1, 0],
                vec![sym("str-x"), 2, 1, 504],
                vec![sym("ret")]
            ]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD"
        ],
        vec![
            "a64-neg-c2-escape-x28-mem",
            None,
            xav_a64_dump("xfn_a64c2e", vec![vec![sym("lbl"), "xfn_a64c2e"], vec![sym("str-x"), 28, 0, 0], vec![sym("ret")]]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        vec![
            "a64-neg-c2-tc-base-reload",
            None,
            xav_a64_dump("xfn_a64c2f", vec![
                vec![sym("lbl"), "xfn_a64c2f"],
                vec![sym("ldr-x"), 0, 28, 0],
                vec![sym("str-x"), 1, 0, 504],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-c3-unframed-sp-alias",
            None,
            xav_a64_dump("xfn_a64c3", vec![
                vec![sym("lbl"), "xfn_a64c3"],
                vec![sym("mov-rr"), 0, 31],
                vec![sym("stur-x"), 1, 0, -16],
                vec![sym("ret")]
            ]),
            "write below stack pointer sp"
        ],
        vec![
            "a64-neg-c4-onesided-ptr-merge",
            None,
            xav_a64_dump("xfn_a64c4", vec![
                vec![sym("lbl"), "xfn_a64c4"],
                vec![sym("cbz"), 1, ".Lc4_b"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("b"), ".Lc4_m"],
                vec![sym("lbl"), ".Lc4_b"],
                vec![sym("mov-rr"), 0, 28],
                vec![sym("lbl"), ".Lc4_m"],
                vec![sym("str-x"), 2, 0, 504],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-h1-sp-clobber-saved-fp",
            None,
            xav_a64_dump("xfn_a64h1a", vec![
                vec![sym("lbl"), "xfn_a64h1a"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("str-x"), 0, 31, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "overwrites saved x29/x30 or caller frame"
        ],
        vec![
            "a64-neg-h1-sp-clobber-cs-save",
            None,
            xav_a64_dump("xfn_a64h1b", vec![
                vec![sym("lbl"), "xfn_a64h1b"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("stur-x"), 19, 29, -16],
                vec![sym("movz"), 19, 99, 0],
                vec![sym("str-x"), 0, 31, 0],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unrestored callee-saved register"
        ],
        vec![
            "a64-neg-h2-unk-x2-store",
            None,
            xav_a64_dump("xfn_a64h2", vec![
                vec![sym("lbl"), "xfn_a64h2"],
                vec![sym("orr-r"), 2, 31, 28],
                vec![sym("str-x"), 0, 2, 0],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x2"
        ],
        vec![
            "a64-neg-h3-flag-sp-escape",
            None,
            xav_a64_dump("xfn_a64h3a", vec![
                vec![sym("lbl"), "xfn_a64h3a"],
                vec![sym("ldr-x"), 9, 28, 208],
                vec![sym("cbz"), 9, ".Lh3a"],
                vec![sym("ldr-x"), 29, 9, 8],
                vec![sym("mov-rr"), 31, 16],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lh3a"],
                vec![sym("ret")]
            ]),
            "corrupted frame pointer x29"
        ],
        vec![
            "a64-neg-h3-fake-unwind-tail",
            None,
            xav_a64_dump("xfn_a64h3b", vec![
                vec![sym("lbl"), "xfn_a64h3b"],
                vec![sym("ldr-x"), 29, 9, 8],
                vec![sym("ldr-x"), 16, 9, 16],
                vec![sym("mov-rr"), 31, 16],
                vec![sym("ldr-x"), 16, 9, 24],
                vec![sym("br"), 16]
            ]),
            "catch unwind tail without verified non-null catch-top in x9"
        ],
        vec![
            "a64-neg-m1-unchecked-x27-bump",
            None,
            xav_a64_dump("xfn_a64m1", vec![vec![sym("lbl"), "xfn_a64m1"], vec![sym("add-i"), 27, 27, 16], vec![sym("ret")]]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        vec![
            "a64-neg-m3-paciasp",
            None,
            xav_a64_dump("xfn_a64m3a", vec![vec![sym("lbl"), "xfn_a64m3a"], vec![sym("paciasp")], vec![sym("ret")]]),
            "forbidden privileged/system instruction: paciasp"
        ],
        vec![
            "a64-neg-m3-autiasp",
            None,
            xav_a64_dump("xfn_a64m3b", vec![vec![sym("lbl"), "xfn_a64m3b"], vec![sym("autiasp")], vec![sym("ret")]]),
            "forbidden privileged/system instruction: autiasp"
        ],
        vec![
            "a64-neg-m3-bti",
            None,
            xav_a64_dump("xfn_a64m3c", vec![vec![sym("lbl"), "xfn_a64m3c"], vec![sym("bti")], vec![sym("ret")]]),
            "forbidden privileged/system instruction: bti"
        ],
        vec![
            "a64-neg-m3-retaa",
            None,
            xav_a64_dump("xfn_a64m3d", vec![vec![sym("lbl"), "xfn_a64m3d"], vec![sym("retaa")]]),
            "forbidden privileged/system instruction: retaa"
        ],
        vec![
            "a64-neg-m3-braa",
            None,
            xav_a64_dump("xfn_a64m3e", vec![vec![sym("lbl"), "xfn_a64m3e"], vec![sym("braa"), 0, 1]]),
            "forbidden privileged/system instruction: braa"
        ],
        vec![
            "a64-neg-m3-dc-zva",
            None,
            xav_a64_dump("xfn_a64m3f", vec![vec![sym("lbl"), "xfn_a64m3f"], vec![sym("dc-zva"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: dc-zva"
        ],
        vec![
            "a64-neg-m3-dc-civac",
            None,
            xav_a64_dump("xfn_a64m3g", vec![vec![sym("lbl"), "xfn_a64m3g"], vec![sym("dc-civac"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: dc-civac"
        ],
        vec![
            "a64-neg-m3-mrs-cntvct",
            None,
            xav_a64_dump("xfn_a64m3h", vec![vec![sym("lbl"), "xfn_a64m3h"], vec![sym("mrs-cntvct"), 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: mrs-cntvct"
        ],
        vec![
            "a64-neg-m3-sys",
            None,
            xav_a64_dump("xfn_a64m3i", vec![vec![sym("lbl"), "xfn_a64m3i"], vec![sym("sys"), 0, 0, 0, 0], vec![sym("ret")]]),
            "forbidden privileged/system instruction: sys"
        ],
        vec![
            "a64-neg-m4-and-bm-sp",
            None,
            xav_a64_dump("xfn_a64m4", vec![vec![sym("lbl"), "xfn_a64m4"], vec![sym("and-bm"), 31, 0, 0, 3], vec![sym("ret")]]),
            "invalid logical bitmask operand (rd=31 writes sp)"
        ],
        vec![
            "a64-neg-tc-wide-stp-spill",
            None,
            xav_a64_dump("xfn_a64tw", vec![vec![sym("lbl"), "xfn_a64tw"], vec![sym("stp-q-off"), 0, 1, 28, 16], vec![sym("ret")]]),
            "forbidden write to private TC slot [x28 + 256]"
        ],
        vec![
            "a64-neg-clo-self-clobber-and",
            None,
            xav_a64_dump("xfn_a64csc", vec![
                vec![sym("lbl"), "xfn_a64csc"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("and-bm"), 0, 0, 0, 2],
                vec![sym("cmp-i"), 0, 4],
                vec![sym("bcond"), "ne", ".Lbad"],
                vec![sym("ldur-x"), 16, 0, 4],
                vec![sym("blr"), 16],
                vec![sym("lbl"), ".Lbad"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unvalidated indirect call blr x16"
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 5: Round-2 adversarial fixes (A-1..A-3, B-H1, B-H2).
// local
fn xav_a64_neg_round2_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-a1-crec-merge-launder",
            None,
            xav_a64_dump("xfn_a64a1", vec![
                vec![sym("lbl"), "xfn_a64a1"],
                vec![sym("cbz"), 1, ".La1_b"],
                vec![sym("movz"), 17, 8704, 0],
                vec![sym("add-r"), 2, 28, 17],
                vec![sym("b"), ".La1_m"],
                vec![sym("lbl"), ".La1_b"],
                vec![sym("movz"), 2, 0, 0],
                vec![sym("lbl"), ".La1_m"],
                vec![sym("str-x"), 0, 2, 0],
                vec![sym("ret")]
            ]),
            "unverified catch record field store at [x28 + 8704]"
        ],
        vec![
            "a64-neg-a2-adr-str-escape-x28",
            None,
            xav_a64_dump("xfn_a64a2", vec![vec![sym("lbl"), "xfn_a64a2"], vec![sym("adr-str-x"), 28, 17, "xglb_leak"], vec![sym("ret")]]),
            "forbidden adr-str-x escaping TC/frame/stack pointer"
        ],
        vec![
            "a64-neg-a3-casal-clobber-x28",
            None,
            xav_a64_dump("xfn_a64a3a", vec![vec![sym("lbl"), "xfn_a64a3a"], vec![sym("casal-x"), 28, 0, 1], vec![sym("ret")]]),
            "forbidden modification of TC register x28"
        ],
        vec![
            "a64-neg-a3-casal-clobber-x19",
            None,
            xav_a64_dump("xfn_a64a3c", vec![vec![sym("lbl"), "xfn_a64a3c"], vec![sym("casal-x"), 19, 0, 1], vec![sym("ret")]]),
            "unrestored callee-saved register"
        ],
        vec![
            "a64-neg-a3-casal-escape-x28",
            None,
            xav_a64_dump("xfn_a64a3b", vec![vec![sym("lbl"), "xfn_a64a3b"], vec![sym("casal-x"), 0, 28, 1], vec![sym("ret")]]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        vec![
            "a64-neg-bh1-stale-hp-pre",
            None,
            xav_a64_dump("xfn_a64bh1", vec![
                vec![sym("lbl"), "xfn_a64bh1"],
                vec![sym("add-i"), 16, 27, 2048],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lbh1_s"],
                vec![sym("add-i"), 27, 27, 2048],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lbh1_s"],
                vec![sym("add-i"), 27, 27, 2048],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lbh1_s"],
                vec![sym("ret")]
            ]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        vec![
            "a64-neg-bh2-clobber-saved-x9",
            None,
            xav_a64_dump("xfn_a64bh2", vec![
                vec![sym("lbl"), "xfn_a64bh2"],
                vec![sym("ldr-x"), 9, 28, 208],
                vec![sym("cbz"), 9, ".Lbh2_z"],
                vec![sym("stp-pre"), 9, 30, 31, -2],
                vec![sym("str-x"), 0, 31, 0],
                vec![sym("ldp-post"), 9, 30, 31, 2],
                vec![sym("ldr-x"), 29, 9, 8],
                vec![sym("ldr-x"), 16, 9, 16],
                vec![sym("mov-rr"), 31, 16],
                vec![sym("ldr-x"), 16, 9, 24],
                vec![sym("br"), 16],
                vec![sym("lbl"), ".Lbh2_z"],
                vec![sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 6 (B4 red-team, part 1): the B4-1 ldp-post x29/x30 reload and B4-3 catch
/// record head fixes, then LSE/exclusive/indexed stores, TC span edges, sp arithmetic and frame pairing shapes.
// local
fn xav_a64_neg_b4_cases_a() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-b4-ldp-post-x30",
            None,
            xav_a64_dump("xfn_b4n1", vec![
                vec![sym("lbl"), "xfn_b4n1"],
                vec![sym("stp-pre"), 0, 1, 31, -2],
                vec![sym("ldp-post"), 1, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        vec![
            "a64-neg-b4-ldp-post-x29",
            None,
            xav_a64_dump("xfn_b4n2", vec![
                vec![sym("lbl"), "xfn_b4n2"],
                vec![sym("stp-pre"), 0, 1, 31, -2],
                vec![sym("ldp-post"), 29, 2, 31, 2],
                vec![sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        vec![
            "a64-neg-b4-ldp-post-9-30-unverified",
            None,
            xav_a64_dump("xfn_b4n3", vec![
                vec![sym("lbl"), "xfn_b4n3"],
                vec![sym("stp-pre"), 9, 0, 31, -2],
                vec![sym("ldp-post"), 9, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        vec![
            "a64-neg-b4-fps-unframed-clobber-lr",
            true,
            xav_a64_dump("xfn_b4r1", vec![
                vec![sym("lbl"), "xfn_b4r1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("str-x"), 0, 31, 8],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "store overwrites saved x29/x30 or caller frame"
        ],
        vec![
            "a64-neg-b4-forge-initial-frame-handler",
            true,
            xav_a64_dump("xfn_b4r2", vec![
                vec![sym("lbl"), "xfn_b4r2"],
                vec![sym("add-i12"), 1, 28, 2],
                vec![sym("add-i"), 1, 1, 512],
                vec![sym("str-x"), 0, 1, 24],
                vec![sym("str-x"), 1, 28, 208],
                vec![sym("ldr-x"), 9, 28, 208],
                vec![sym("cbz"), 9, ".Lb4r2"],
                vec![sym("ldr-x"), 29, 9, 8],
                vec![sym("ldr-x"), 16, 9, 16],
                vec![sym("mov-rr"), 31, 16],
                vec![sym("ldr-x"), 16, 9, 24],
                vec![sym("br"), 16],
                vec![sym("lbl"), ".Lb4r2"],
                vec![sym("ret")]
            ]),
            "unverified catch record field store at [x28 + 8728]"
        ],
        vec![
            "a64-neg-b4-catch-top-integer",
            true,
            xav_a64_dump("xfn_b4r3", vec![
                vec![sym("lbl"), "xfn_b4r3"],
                vec![sym("movz"), 0, 4660, 0],
                vec![sym("str-x"), 0, 28, 208],
                vec![sym("ret")]
            ]),
            "catch top [x28 + 208] set to an unverified catch record"
        ],
        vec![
            "a64-neg-b4-catch-top-str-w-212",
            true,
            xav_a64_dump("xfn_b4r6", vec![
                vec![sym("lbl"), "xfn_b4r6"],
                vec![sym("movz"), 0, 4660, 0],
                vec![sym("str-w"), 0, 28, 212],
                vec![sym("ret")]
            ]),
            "forbidden write to private TC slot [x28 + 212]"
        ],
        vec![
            "a64-neg-b4-catch-top-str-b-209",
            true,
            xav_a64_dump("xfn_b4r7", vec![
                vec![sym("lbl"), "xfn_b4r7"],
                vec![sym("movz"), 0, 52, 0],
                vec![sym("str-b"), 0, 28, 209],
                vec![sym("ret")]
            ]),
            "forbidden write to private TC slot [x28 + 209]"
        ],
        vec![
            "a64-neg-b4-catch-top-stur-204",
            true,
            xav_a64_dump("xfn_b4r8", vec![
                vec![sym("lbl"), "xfn_b4r8"],
                vec![sym("movz"), 0, 52, 0],
                vec![sym("stur-x"), 0, 28, 204],
                vec![sym("ret")]
            ]),
            "forbidden write to private TC slot [x28 + 204]"
        ],
        vec![
            "a64-neg-b4-crec-handler-integer",
            true,
            xav_a64_dump("xfn_b4r4", vec![
                vec![sym("lbl"), "xfn_b4r4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("ldr-x"), 9, 28, 208],
                vec![sym("add-i"), 10, 9, 32],
                vec![sym("movz"), 12, 63392, 0],
                vec![sym("add-r"), 11, 28, 12],
                vec![sym("cmp-r"), 10, 11],
                vec![sym("bcond"), "cs", ".Lb4r4"],
                vec![sym("movz"), 0, 4660, 0],
                vec![sym("str-x"), 9, 10, 0],
                vec![sym("str-x"), 29, 10, 8],
                vec![sym("mov-rr"), 12, 31],
                vec![sym("str-x"), 12, 10, 16],
                vec![sym("str-x"), 0, 10, 24],
                vec![sym("str-x"), 10, 28, 208],
                vec![sym("lbl"), ".Lb4r4"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unverified catch record field store at offset 24"
        ],
        vec![
            "a64-neg-b4-stp-head-wrong-field",
            true,
            xav_a64_dump("xfn_b4r5", vec![
                vec![sym("lbl"), "xfn_b4r5"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("ldr-x"), 1, 28, 208],
                vec![sym("add-i12"), 2, 28, 2],
                vec![sym("add-i"), 2, 2, 528],
                vec![sym("stp-off"), 1, 29, 2, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unverified catch record field store at [x28 + 8720]"
        ],
        vec![
            "a64-neg-b4-crec-stp-head-plain",
            true,
            xav_a64_dump("xfn_b4n4", vec![
                vec![sym("lbl"), "xfn_b4n4"],
                vec![sym("ldr-x"), 1, 28, 208],
                vec![sym("add-i"), 2, 1, 32],
                vec![sym("movz"), 12, 63392, 0],
                vec![sym("add-r"), 11, 28, 12],
                vec![sym("cmp-r"), 2, 11],
                vec![sym("bcond"), "cs", ".Lf"],
                vec![sym("movz"), 0, 5, 0],
                vec![sym("stp-off"), 0, 29, 2, 0],
                vec![sym("lbl"), ".Lf"],
                vec![sym("ret")]
            ]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        vec![
            "a64-neg-b4-crec-stp-head-not-fp",
            true,
            xav_a64_dump("xfn_b4n5", vec![
                vec![sym("lbl"), "xfn_b4n5"],
                vec![sym("ldr-x"), 1, 28, 208],
                vec![sym("add-i"), 2, 1, 32],
                vec![sym("movz"), 12, 63392, 0],
                vec![sym("add-r"), 11, 28, 12],
                vec![sym("cmp-r"), 2, 11],
                vec![sym("bcond"), "cs", ".Lf"],
                vec![sym("stp-off"), 1, 29, 2, 1],
                vec![sym("lbl"), ".Lf"],
                vec![sym("ret")]
            ]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        vec![
            "a64-neg-b4-stlxr-x28",
            None,
            xav_a64_dump("xfn_b4n6", vec![vec![sym("lbl"), "xfn_b4n6"], vec![sym("stlxr-x"), 1, 0, 28], vec![sym("ret")]]),
            "forbidden indexed/atomic store through frame/stack/TC base x28"
        ],
        vec![
            "a64-neg-b4-ldaddal-sp",
            None,
            xav_a64_dump("xfn_b4n7", vec![vec![sym("lbl"), "xfn_b4n7"], vec![sym("ldaddal-x"), 0, 1, 31], vec![sym("ret")]]),
            "forbidden indexed/atomic store through frame/stack/TC base x31"
        ],
        vec![
            "a64-neg-b4-swpal-x29",
            None,
            xav_a64_dump("xfn_b4n8", vec![
                vec![sym("lbl"), "xfn_b4n8"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("swpal-x"), 0, 1, 29],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden indexed/atomic store through frame/stack/TC base x29"
        ],
        vec![
            "a64-neg-b4-str-rx-sp",
            None,
            xav_a64_dump("xfn_b4n9", vec![vec![sym("lbl"), "xfn_b4n9"], vec![sym("str-rx"), 0, 31, 1, 0], vec![sym("ret")]]),
            "forbidden indexed/atomic store through frame/stack/TC base x31"
        ],
        vec![
            "a64-neg-b4-stur-neg-tc",
            None,
            xav_a64_dump("xfn_b4n10", vec![vec![sym("lbl"), "xfn_b4n10"], vec![sym("stur-x"), 0, 28, -8], vec![sym("ret")]]),
            "forbidden write to private TC slot [x28 + -8]"
        ],
        vec![
            "a64-neg-b4-tc-pair-span",
            None,
            xav_a64_dump("xfn_b4n11", vec![vec![sym("lbl"), "xfn_b4n11"], vec![sym("stp-off"), 0, 1, 28, 32], vec![sym("ret")]]),
            "forbidden write to private TC slot [x28 + 256]"
        ],
        vec![
            "a64-neg-b4-sp-add-ext-dyn",
            None,
            xav_a64_dump("xfn_b4n12", vec![vec![sym("lbl"), "xfn_b4n12"], vec![sym("add-ext"), 31, 31, 0], vec![sym("ret")]]),
            "unknown dynamic sp adjustment"
        ],
        vec![
            "a64-neg-b4-sp-mov-rr",
            None,
            xav_a64_dump("xfn_b4n13", vec![vec![sym("lbl"), "xfn_b4n13"], vec![sym("mov-rr"), 31, 0], vec![sym("ret")]]),
            "untracked modification of sp"
        ],
        vec![
            "a64-neg-b4-sp-from-gpr",
            None,
            xav_a64_dump("xfn_b4n14", vec![vec![sym("lbl"), "xfn_b4n14"], vec![sym("add-i"), 31, 0, 16], vec![sym("ret")]]),
            "sp set from non-sp base register"
        ],
        vec![
            "a64-neg-b4-sp-unaligned-sub12",
            None,
            xav_a64_dump("xfn_b4n15", vec![vec![sym("lbl"), "xfn_b4n15"], vec![sym("sub-i"), 31, 31, 24], vec![sym("ret")]]),
            "unaligned stack pointer sp (-24)"
        ],
        vec![
            "a64-neg-b4-sp-raise-unframed",
            None,
            xav_a64_dump("xfn_b4n16", vec![vec![sym("lbl"), "xfn_b4n16"], vec![sym("add-i"), 31, 31, 16], vec![sym("ret")]]),
            "stack pointer sp raised above frame base"
        ],
        vec![
            "a64-neg-b4-stp-pre-positive",
            None,
            xav_a64_dump("xfn_b4n17", vec![vec![sym("lbl"), "xfn_b4n17"], vec![sym("stp-pre"), 0, 1, 31, 2], vec![sym("ret")]]),
            "unbalanced or out-of-frame stp-pre on sp"
        ],
        vec![
            "a64-neg-b4-ldp-post-above-entry",
            None,
            xav_a64_dump("xfn_b4n18", vec![vec![sym("lbl"), "xfn_b4n18"], vec![sym("ldp-post"), 0, 1, 31, 2], vec![sym("ret")]]),
            "unbalanced ldp-post on sp"
        ],
        vec![
            "a64-neg-b4-x30-adr",
            None,
            xav_a64_dump("xfn_b4n19", vec![
                vec![sym("lbl"), "xfn_b4n19"],
                vec![sym("adr-lbl"), 30, ".Lx"],
                vec![sym("lbl"), ".Lx"],
                vec![sym("ret")]
            ]),
            "corrupted link register x30"
        ],
        vec![
            "a64-neg-b4-x29-ldp-off",
            None,
            xav_a64_dump("xfn_b4n20", vec![
                vec![sym("lbl"), "xfn_b4n20"],
                vec![sym("stp-pre"), 0, 1, 31, -2],
                vec![sym("ldp-off"), 29, 0, 31, 0],
                vec![sym("ldp-post"), 2, 3, 31, 2],
                vec![sym("ret")]
            ]),
            "corrupted frame pointer x29"
        ],
        vec![
            "a64-neg-b4-x25-ldp-post",
            None,
            xav_a64_dump("xfn_b4n21", vec![
                vec![sym("lbl"), "xfn_b4n21"],
                vec![sym("stp-pre"), 0, 1, 31, -2],
                vec![sym("ldp-post"), 25, 0, 31, 2],
                vec![sym("ret")]
            ]),
            "unrestored callee-saved register"
        ],
        vec![
            "a64-neg-b4-cs-wrong-slot",
            None,
            xav_a64_dump("xfn_b4n22", vec![
                vec![sym("lbl"), "xfn_b4n22"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("stur-x"), 19, 29, -16],
                vec![sym("movz"), 19, 1, 0],
                vec![sym("ldur-x"), 19, 29, -8],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unrestored callee-saved register"
        ],
        vec![
            "a64-neg-b4-blr-frameless",
            None,
            xav_a64_dump("xfn_b4n23", vec![
                vec![sym("lbl"), "xfn_b4n23"],
                vec![sym("and-bm"), 17, 0, 0, 2],
                vec![sym("cmp-i"), 17, 4],
                vec![sym("bcond"), "ne", ".Lx"],
                vec![sym("ldur-x"), 16, 0, 4],
                vec![sym("blr"), 16],
                vec![sym("lbl"), ".Lx"],
                vec![sym("ret")]
            ]),
            "call clobbers unsaved link register x30"
        ],
        vec![
            "a64-neg-b4-x18-ldp-off",
            None,
            xav_a64_dump("xfn_b4n24", vec![
                vec![sym("lbl"), "xfn_b4n24"],
                vec![sym("stp-pre"), 0, 1, 31, -2],
                vec![sym("ldp-off"), 18, 0, 31, 0],
                vec![sym("ldp-post"), 2, 3, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden write to platform register x18"
        ]
    ]
}

/// Negative AArch64 MIR fixtures group 7 (B4 red-team, part 2): reserved registers, provenance laundering into FP and
/// global stores, call/branch policy, operand shapes, and the B4-2 and-bm0 jump-table bound fix with table edges.
// local
fn xav_a64_neg_b4_cases_b() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-b4-x28-ldaddal-rt",
            None,
            xav_a64_dump("xfn_b4n25", vec![vec![sym("lbl"), "xfn_b4n25"], vec![sym("ldaddal-x"), 0, 28, 1], vec![sym("ret")]]),
            "forbidden modification of TC register x28"
        ],
        vec![
            "a64-neg-b4-x26-csel",
            None,
            xav_a64_dump("xfn_b4n26", vec![vec![sym("lbl"), "xfn_b4n26"], vec![sym("csel"), 26, 0, 1, "eq"], vec![sym("ret")]]),
            "forbidden modification of heap-limit register x26"
        ],
        vec![
            "a64-neg-b4-x27-bump-12",
            None,
            xav_a64_dump("xfn_b4n27", vec![
                vec![sym("lbl"), "xfn_b4n27"],
                vec![sym("movz"), 1, 12, 0],
                vec![sym("add-r"), 27, 27, 1],
                vec![sym("ret")]
            ]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        vec![
            "a64-neg-b4-x27-ld-wrong-tc",
            None,
            xav_a64_dump("xfn_b4n28", vec![vec![sym("lbl"), "xfn_b4n28"], vec![sym("ldr-x"), 27, 28, 8], vec![sym("ret")]]),
            "corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-b4-adr-str-code",
            None,
            xav_a64_dump("xfn_b4n29", vec![vec![sym("lbl"), "xfn_b4n29"], vec![sym("adr-str-x"), 0, 17, "xfn_b4n29"], vec![sym("ret")]]),
            "forbidden adr-str-x to non-global/counter label: xfn_b4n"
        ],
        vec![
            "a64-neg-b4-tc-add-r-unk",
            None,
            xav_a64_dump("xfn_b4n30", vec![
                vec![sym("lbl"), "xfn_b4n30"],
                vec![sym("add-r"), 0, 28, 1],
                vec![sym("str-x"), 2, 0, 504],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-b4-fmov-sx-x28",
            None,
            xav_a64_dump("xfn_b4n31", vec![vec![sym("lbl"), "xfn_b4n31"], vec![sym("fmov-sx"), 0, 28], vec![sym("ret")]]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        vec![
            "a64-neg-b4-scvtf-x29",
            None,
            xav_a64_dump("xfn_b4n32", vec![
                vec![sym("lbl"), "xfn_b4n32"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("scvtf-dx"), 0, 29],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        vec![
            "a64-neg-b4-vdup-x28",
            None,
            xav_a64_dump("xfn_b4n33", vec![vec![sym("lbl"), "xfn_b4n33"], vec![sym("v-dup-gpr"), sym("d2"), 0, 28], vec![sym("ret")]]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        vec![
            "a64-neg-b4-bl-data",
            None,
            xav_a64_dump("xfn_b4n34", vec![
                vec![sym("lbl"), "xfn_b4n34"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("bl"), "xstr_1"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden transfer to data/closure label: xstr_1"
        ],
        vec![
            "a64-neg-b4-b-rt-gc",
            None,
            xav_a64_dump("xfn_b4n35", vec![vec![sym("lbl"), "xfn_b4n35"], vec![sym("b"), "rt_gc_run"]]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        vec![
            "a64-neg-b4-tail-framed",
            None,
            xav_a64_dump("xfn_b4n36", vec![
                vec![sym("lbl"), "xfn_b4n36"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("b"), "xfn_other"]
            ]),
            "tail branch to xfn_other with unbalanced x29/x30 frame still active"
        ],
        vec![
            "a64-neg-b4-nested-frame",
            None,
            xav_a64_dump("xfn_b4n37", vec![
                vec![sym("lbl"), "xfn_b4n37"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("ret")]
            ]),
            "nested stp-pre x29/x30 while frame is active"
        ],
        vec![
            "a64-neg-b4-cond-fall-off",
            None,
            xav_a64_dump("xfn_b4n38", vec![
                vec![sym("lbl"), "xfn_b4n38"],
                vec![sym("cbz"), 0, ".Lx"],
                vec![sym("lbl"), ".Lx"],
                vec![sym("cbz"), 1, ".Lx"]
            ]),
            "conditional branch falls off end of function"
        ],
        vec![
            "a64-neg-b4-unknown-op",
            None,
            xav_a64_dump("xfn_b4n39", vec![vec![sym("lbl"), "xfn_b4n39"], vec![sym("frobnicate"), 1, 2], vec![sym("ret")]]),
            "unknown or disallowed AArch64 opcode: frobnicate"
        ],
        vec![
            "a64-neg-b4-ldp-post-same-reg",
            None,
            xav_a64_dump("xfn_b4n40", vec![
                vec![sym("lbl"), "xfn_b4n40"],
                vec![sym("stp-pre"), 0, 1, 31, -2],
                vec![sym("ldp-post"), 0, 0, 31, 2],
                vec![sym("ret")]
            ]),
            "invalid ldp-post operand"
        ],
        vec![
            "a64-neg-b4-stlxr-status-alias",
            None,
            xav_a64_dump("xfn_b4n41", vec![vec![sym("lbl"), "xfn_b4n41"], vec![sym("stlxr-x"), 1, 1, 0], vec![sym("ret")]]),
            "invalid stlxr operand"
        ],
        vec![
            "a64-neg-b4-orr-bm0-sp",
            None,
            xav_a64_dump("xfn_b4n42", vec![vec![sym("lbl"), "xfn_b4n42"], vec![sym("orr-bm0"), 31, 0, 0, 3], vec![sym("ret")]]),
            "invalid logical bitmask operand (rd=31 writes sp)"
        ],
        vec![
            "a64-neg-b4-cbz-xzr",
            None,
            xav_a64_dump("xfn_b4n43", vec![
                vec![sym("lbl"), "xfn_b4n43"],
                vec![sym("cbz"), 31, ".Lx"],
                vec![sym("lbl"), ".Lx"],
                vec![sym("ret")]
            ]),
            "invalid cbz/cbnz operand"
        ],
        vec![
            "a64-neg-b4-no-entry-label",
            None,
            xav_a64_dump("xfn_b4n44", vec![vec![sym("lbl"), "xfn_other"], vec![sym("ret")]]),
            "AArch64 function must start with (lbl"
        ],
        vec![
            "a64-neg-b4-add-ext-sp-unaligned",
            None,
            xav_a64_dump("xfn_b4n45", vec![
                vec![sym("lbl"), "xfn_b4n45"],
                vec![sym("movz"), 1, 24, 0],
                vec![sym("sub-ext"), 31, 31, 1],
                vec![sym("ret")]
            ]),
            "unaligned or out-of-range sp ext adjustment"
        ],
        vec![
            "a64-neg-b4-stp-pre-out-of-frame",
            None,
            xav_a64_dump("xfn_b4n46", vec![
                vec![sym("lbl"), "xfn_b4n46"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("stp-pre"), 0, 1, 31, 0],
                vec![sym("ret")]
            ]),
            "unbalanced or out-of-frame stp-pre on sp"
        ],
        vec![
            "a64-neg-b4-tc-ffi-slot-strict",
            true,
            xav_a64_dump("xfn_b4n47", vec![
                vec![sym("lbl"), "xfn_b4n47"],
                vec![sym("add-i12"), 17, 28, 17],
                vec![sym("str-x"), 0, 17, 384],
                vec![sym("ret")]
            ]),
            "forbidden write to private TC slot [x28 + 70016]"
        ],
        vec![
            "a64-neg-b4-x27-ld-ffi-strict",
            true,
            xav_a64_dump("xfn_b4n48", vec![
                vec![sym("lbl"), "xfn_b4n48"],
                vec![sym("add-i12"), 17, 28, 17],
                vec![sym("ldr-x"), 27, 17, 384],
                vec![sym("ret")]
            ]),
            "corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-b4-jtbl-and-bm0",
            None,
            xav_a64_jtbl_dump("xfn_b4j1", vec![
                vec![sym("lbl"), "xfn_b4j1"],
                vec![sym("and-bm0"), 1, 0, 0, 1],
                vec![sym("adr-lbl"), 16, "xjtbl_b4j1"],
                vec![sym("ldr-rx"), 16, 16, 1, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_b4j1"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "xjtd_b4j1"],
                vec![sym("movz"), 0, 15, 0],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_b4j1", "xjta_b4j1", "xjtd_b4j1", "xjtd_b4j1", "xjtd_b4j1"]]),
            "index x1 not proven in [0, 4)"
        ],
        vec![
            "a64-neg-b4-jtbl-hi-span",
            None,
            xav_a64_jtbl_dump("xfn_b4j2", vec![
                vec![sym("lbl"), "xfn_b4j2"],
                vec![sym("cmp-i"), 0, 3],
                vec![sym("bcond"), "hi", "xjtd_b4j2"],
                vec![sym("adr-lbl"), 16, "xjtbl_b4j2"],
                vec![sym("ldr-rx"), 16, 16, 0, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_b4j2"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("lbl"), "xjtd_b4j2"],
                vec![sym("movz"), 0, 15, 0],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_b4j2", "xjta_b4j2", "xjtd_b4j2", "xjtd_b4j2"]]),
            "bound 4 exceeds table span 3"
        ],
        vec![
            "a64-neg-b4-jtbl-idx-is-base",
            None,
            xav_a64_jtbl_dump("xfn_b4j3", vec![
                vec![sym("lbl"), "xfn_b4j3"],
                vec![sym("and-bm"), 16, 0, 0, 1],
                vec![sym("adr-lbl"), 16, "xjtbl_b4j3"],
                vec![sym("ldr-rx"), 16, 16, 16, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_b4j3"],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3"]]),
            "unvalidated indirect branch br x16"
        ],
        vec![
            "a64-neg-b4-jtbl-unscaled",
            None,
            xav_a64_jtbl_dump("xfn_b4j4", vec![
                vec![sym("lbl"), "xfn_b4j4"],
                vec![sym("and-bm"), 1, 0, 0, 1],
                vec![sym("adr-lbl"), 16, "xjtbl_b4j4"],
                vec![sym("ldr-rx"), 16, 16, 1, 0],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_b4j4"],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4"]]),
            "unvalidated indirect branch br x16"
        ],
        vec![
            "a64-neg-b4-jtbl-nonlocal-slot",
            None,
            xav_a64_jtbl_dump("xfn_b4j5", vec![
                vec![sym("lbl"), "xfn_b4j5"],
                vec![sym("and-bm"), 1, 0, 0, 0],
                vec![sym("adr-lbl"), 16, "xjtbl_b4j5"],
                vec![sym("ldr-rx"), 16, 16, 1, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_b4j5"],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_b4j5", "xjta_b4j5", "xfn_other"]]),
            "target xfn_other is not a local label"
        ],
        vec![
            "a64-neg-b4-jtbl-cbz-other-reg",
            None,
            xav_a64_jtbl_dump("xfn_b4j6", vec![
                vec![sym("lbl"), "xfn_b4j6"],
                vec![sym("cbz"), 1, ".Lb4j6"],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lb4j6"],
                vec![sym("adr-lbl"), 16, "xjtbl_b4j6"],
                vec![sym("ldr-rx"), 16, 16, 0, 1],
                vec![sym("br"), 16],
                vec![sym("lbl"), "xjta_b4j6"],
                vec![sym("ret")]
            ], vec![vec!["xjtbl_b4j6", "xjta_b4j6"]]),
            "index x0 not proven in [0, 1)"
        ]
    ]
}

/// B4 positive fixtures: the real h.catch.enter record head written as one {previous top, x29} pair (rejected as a
/// pointer escape before B4-3) and the verified catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
// local
fn xav_a64_b4_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-b4-catch-enter-pair",
            true,
            xav_a64_dump("xfn_b4p1", vec![
                vec![sym("lbl"), "xfn_b4p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("ldr-x"), 1, 28, 208],
                vec![sym("cbz"), 1, ".Lb4p1i"],
                vec![sym("add-i"), 2, 1, 32],
                vec![sym("add-i12"), 0, 28, 15],
                vec![sym("add-i"), 0, 0, 1952],
                vec![sym("cmp-r"), 2, 0],
                vec![sym("bcond"), "cs", ".Lb4p1f"],
                vec![sym("b"), ".Lb4p1g"],
                vec![sym("lbl"), ".Lb4p1i"],
                vec![sym("add-i12"), 2, 28, 2],
                vec![sym("add-i"), 2, 2, 512],
                vec![sym("lbl"), ".Lb4p1g"],
                vec![sym("stp-off"), 1, 29, 2, 0],
                vec![sym("mov-rr"), 0, 31],
                vec![sym("str-x"), 0, 2, 16],
                vec![sym("adr-lbl"), 0, ".Lb4p1h"],
                vec![sym("str-x"), 0, 2, 24],
                vec![sym("str-x"), 2, 28, 208],
                vec![sym("ldr-x"), 16, 28, 208],
                vec![sym("ldr-x"), 16, 16, 0],
                vec![sym("str-x"), 16, 28, 208],
                vec![sym("lbl"), ".Lb4p1h"],
                vec![sym("lbl"), ".Lb4p1f"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-pos-b4-catch-top-spill",
            true,
            xav_a64_dump("xfn_b4p2", vec![
                vec![sym("lbl"), "xfn_b4p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("ldr-x"), 9, 28, 208],
                vec![sym("cbz"), 9, "rt_unwind_return"],
                vec![sym("stp-pre"), 9, 30, 31, -2],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldp-post"), 9, 30, 31, 2],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ]
    ]
}

/// Run all synthetic positive AArch64 fixtures under Tier A (and Tier B where marked).
// local
fn xav_a64_run_pos_loop(cases: Vec<Val>, rt_a: Vec<Val>, rt_b: Vec<Val>, cnt: i64) -> (bool, i64, Option<String>) {
    if cases.is_none() {
        (true, cnt, None)
    } else {
        let c = head(cases);
        let nm = nth(0, c);
        let also_b = nth(1, c);
        let dump = nth(2, c);
        let (ok1, m1, _a1, _f1, _i1) = xav_a64_verify_form_rt(dump, rt_a);
        if ok1.is_none() {
            (None, cnt, concat("A64 positive failed (Tier A): ", nm, " -> ", m1))
        } else if al_truthy(&(also_b)) {
            let (ok2, m2, _a2, _f2, _i2) = xav_a64_verify_form_rt(dump, rt_b);
            if ok2.is_none() {
                (None, cnt, concat("A64 positive failed (Tier B): ", nm, " -> ", m2))
            } else {
                xav_a64_run_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
            }
        } else {
            xav_a64_run_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
        }
    }
}

/// Run all synthetic negative AArch64 fixtures and verify every case fails with its expected substring.
// local
fn xav_a64_run_neg_loop(cases: Vec<Val>, rt_a: Vec<Val>, rt_b: Vec<Val>, cnt: i64) -> (bool, i64, Option<String>) {
    if cases.is_none() {
        (true, cnt, None)
    } else {
        let c = head(cases);
        let nm = nth(0, c);
        let strict_only = nth(1, c);
        let dump = nth(2, c);
        let want = nth(3, c);
        let tbls = (if al_truthy(&(strict_only)) { rt_b } else { rt_a });
        let (ok, msg, _a, _f, _i) = xav_a64_verify_form_rt(dump, tbls);
        if al_truthy(&(ok)) {
            (None, cnt, concat("A64 negative unexpectedly passed: ", nm))
        } else if (!(al_truthy(&(xav_str_contains_p(msg, want))))) {
            (None, cnt, concat("A64 negative wrong reason: ", nm, " (want \"", want, "\", got \"", msg, "\")"))
        } else {
            xav_a64_run_neg_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
        }
    }
}

/// Extract the quoted Typed Alien-S module list from `(def xa-os-s-kernel-mod-src () '(...))` in `forms`.
// local
fn xav_a64_find_os_s_mod(forms: Val) -> Val {
    if (!pairp(forms)) {
        None
    } else if al_truthy(&({
        let f = head(forms);
        (
            pairp(f) &&
            (
                (xav_list_len(f) >= 4) &&
                (
                    (xav_air_id(nth(0, f)) == "def") &&
                    (
                        (xav_air_id(nth(1, f)) == "xa-os-s-kernel-mod-src") &&
                        (pairp(nth(3, f)) && (xav_air_id(head(nth(3, f))) == "quote"))
                    )
                )
            )
        )
    })) {
        nth(1, nth(3, head(forms)))
    } else {
        xav_a64_find_os_s_mod(tail(forms))
    }
}

/// Serialize a list of top-level forms into newline-separated S-expression source text.
// local
fn xav_a64_forms_to_src_loop(xs: Vec<Val>, acc: Vec<Val>) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xav_a64_forms_to_src_loop(tail(xs), cons("\n", cons(format_sexp(head(xs)), acc)))
    }
}

/// Verify real compiled AArch64 MIR dumps of `examples/hello_pure.aln`, `examples/alien_os/os_kernel.aln`
/// (Tier B --strict-unpriv), and `tests/alien_s_os_selftest.aln` Layer-0 kernel module (Tier B --strict-unpriv).
// local
// !caps: (!fs !exec !try)
fn xav_a64_run_real_dumps(comp: String, td: String, rt_a: Vec<Val>, rt_b: Vec<Val>, verbose: Val) -> (bool, i64, i64, Vec<Val>, Option<String>) {
    let os_path = "examples/alien_os/os_kernel.aln";
    let s_path = "tests/alien_s_os_selftest.aln";
    let hp_path = "examples/hello_pure.aln";
    let os_bundle = xav_path_join(td, "a64_os_kernel_bundle.aln");
    let s_mod_file = xav_path_join(td, "a64_alien_s_os_mod.aln");
    if (!(al_truthy(&(xav_file_exists_p(hp_path))) &&
        al_truthy(&(xav_file_exists_p(os_path))) &&
        al_truthy(&(xav_file_exists_p(s_path))) &&
        al_truthy(&(xav_file_exists_p("lib/exp/json_scan.aln"))) &&
        al_truthy(&(xav_file_exists_p("lib/exp/json.aln"))))) {
        (None, 0, 0, None, "missing real AArch64 self-test source file")
    } else {
        let os_src = bytes_concat(
            vec![
                read_file("lib/exp/json_scan.aln"),
                "\n",
                read_file("lib/exp/json.aln"),
                "\n",
                read_file(os_path)
            ]
        );
        let _w1 = write_file(os_bundle, os_src);
        let s_parsed = parse_lisp(read_file(s_path));
        let s_mod = xav_a64_find_os_s_mod(s_parsed);
        if (!pairp(s_mod)) {
            (None, 0, 0, None, "could not extract xa-os-s-kernel-mod-src from tests/alien_s_os_selftest.aln")
        } else {
            let _w2 = write_file(s_mod_file, xav_a64_forms_to_src_loop(s_mod, None));
            let (ok1, m1, _a1, mf1, mi1) = xav_a64_verify_lisp_rt(comp, hp_path, td, "st_a64_hp", None, rt_a);
            if ok1.is_none() {
                (None, 0, 0, None, concat("A64 real dump hello_pure -O1 failed: ", m1))
            } else {
                let (ok2, m2, _a2, mf2, mi2) = xav_a64_verify_lisp_rt(comp, os_bundle, td, "st_a64_os_o1", None, rt_b);
                if ok2.is_none() {
                    (None, 0, 0, None, concat("A64 real dump os_kernel -O1 (--strict-unpriv) failed: ", m2))
                } else {
                    let (ok3, m3, _a3, mf3, mi3) = xav_a64_verify_lisp_rt(comp, os_bundle, td, "st_a64_os_o2", true, rt_b);
                    if ok3.is_none() {
                        (None, 0, 0, None, concat("A64 real dump os_kernel -O2 (--strict-unpriv) failed: ", m3))
                    } else {
                        let (ok4, m4, _a4, mf4, mi4) = xav_a64_verify_s_lisp_rt(comp, s_mod_file, td, "st_a64_s_os", rt_b);
                        if ok4.is_none() {
                            (None, 0, 0, None, concat("A64 real dump alien_s_os_selftest (--strict-unpriv) failed: ", m4))
                        } else {
                            let tot_f = al_wrap((mf1 + al_wrap((mf2 + al_wrap((mf3 + mf4))))));
                            let tot_i = al_wrap((mi1 + al_wrap((mi2 + al_wrap((mi3 + mi4))))));
                            let logs = if al_truthy(&(verbose)) {
                                vec![
                                    concat("  [OK] A64 hello_pure -O1: fns=", mf1.to_string(), " insts=", mi1.to_string()),
                                    concat("  [OK] A64 os_kernel -O1 (--strict-unpriv): fns=", mf2.to_string(), " insts=", mi2.to_string()),
                                    concat("  [OK] A64 os_kernel -O2 (--strict-unpriv): fns=", mf3.to_string(), " insts=", mi3.to_string()),
                                    concat("  [OK] A64 alien_s_os_selftest (--strict-unpriv): fns=", mf4.to_string(), " insts=", mi4.to_string())
                                ]
                            } else {
                                None
                            };
                            (true, tot_f, tot_i, logs, None)
                        }
                    }
                }
            }
        }
    }
}

/// Run the complete AArch64 MIR verifier self-test suite (positives + 136 negatives + real compiled dumps).
/// Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
// !caps: (!fs !exec !try)
pub fn xav_run_a64_selftest(comp: String, td: String, rt_a: Vec<Val>, verbose: Val) -> Vec<Val> {
    let rt_b = xav_make_rt_tables_opts(true);
    let negs = append(
        xav_a64_neg_priv_cases(),
        append(
            xav_a64_neg_frame_cases(),
            append(
                xav_a64_neg_policy_cases(),
                append(
                    xav_a64_neg_hardening_cases(),
                    append(xav_a64_neg_round2_cases(), append(xav_a64_neg_b4_cases_a(), xav_a64_neg_b4_cases_b()))
                )
            )
        )
    );
    let (okp, np, errp) = xav_a64_run_pos_loop(append(xav_a64_pos_cases(), xav_a64_b4_pos_cases()), rt_a, rt_b, 0);
    if okp.is_none() {
        vec![None, 0, np, None, errp]
    } else {
        let (okn, nn, errn) = xav_a64_run_neg_loop(negs, rt_a, rt_b, 0);
        if okn.is_none() {
            vec![None, nn, np, None, errn]
        } else {
            let (okr, rf, ri, logs, errr) = xav_a64_run_real_dumps(comp, td, rt_a, rt_b, verbose);
            if okr.is_none() {
                vec![None, nn, np, logs, errr]
            } else {
                vec![true, nn, np, logs, concat("a64_fns=", rf.to_string(), " a64_insts=", ri.to_string())]
            }
        }
    }
}

