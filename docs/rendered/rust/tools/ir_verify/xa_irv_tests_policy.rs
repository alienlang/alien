// [Alien pure view (rust) | 9 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Build a 6-element MIR dump fixture with explicit jump-table metadata `jtbls`.
// local
fn xav_pol_jtbl_dump(fname: String, ngc: i64, insts: Vec<Val>, jtbls: Vec<Val>) -> Vec<Val> {
    vec![sym("xa-air-mir-dump"), "v1pol", None, None, vec![vec![fname, ngc, 80, true, insts, jtbls]]]
}

/// Build a 5-element MIR dump fixture (no jump-table metadata).
// local
fn xav_pol_dump(fname: String, ngc: i64, insts: Vec<Val>) -> Vec<Val> {
    vec![sym("xa-air-mir-dump"), "v1pol", None, None, vec![vec![fname, ngc, 80, true, insts]]]
}

/// Positive Phase V1 policy fixtures: every case MUST pass Tier A (and those marked strict MUST pass Tier B too).
// local
fn xav_pol_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "v1-pos-jtbl-cmp-jae",
            true,
            xav_pol_jtbl_dump("xfn_v1p1", 0, vec![
                vec![0, "xfn_v1p1"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![10, 0, 2],
                vec![5, "ae", "xjtd_v1p1"],
                vec![15, 11, "xjtbl_v1p1"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1p1"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1p1"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1p1", "xjta_v1p1", "xjtd_v1p1"]])
        ],
        vec![
            "v1-pos-jtbl-and-mask",
            true,
            xav_pol_jtbl_dump("xfn_v1p2", 0, vec![
                vec![0, "xfn_v1p2"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![31, 0, 3],
                vec![15, 11, "xjtbl_v1p2"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1p2"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1p2"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1p2", "xjta_v1p2", "xjtd_v1p2", "xjtd_v1p2", "xjtd_v1p2"]])
        ],
        vec![
            "v1-pos-jtbl-shr-63",
            true,
            xav_pol_jtbl_dump("xfn_v1p3", 0, vec![
                vec![0, "xfn_v1p3"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![35, 0, 63],
                vec![15, 11, "xjtbl_v1p3"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1p3"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1p3"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1p3", "xjta_v1p3", "xjtd_v1p3"]])
        ],
        vec![
            "v1-pos-staged-vec-window",
            true,
            xav_pol_dump("xfn_v1p4", 2, vec![
                vec![0, "xfn_v1p4"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 2],
                vec![12, 4, 16],
                vec![142, 5, -16, 7],
                vec![142, 5, -24, 7],
                vec![4, 7, 2],
                vec![14, 6, 5, -24],
                vec![9, "rt_b_vec"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ])
        ],
        vec![
            "v1-pos-strict-pure-clo",
            true,
            xav_pol_dump("xfn_v1p5", 0, vec![
                vec![0, "xfn_v1p5"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![15, 0, "rt_clo_car"],
                vec![11, 0, 4],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ])
        ],
        vec![
            "v1-pos-tierA-ffi",
            None,
            xav_pol_dump("xfn_v1p6", 0, vec![
                vec![0, "xfn_v1p6"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 7, 0],
                vec![4, 6, 0],
                vec![9, "rt_ffi_read_u8"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ])
        ]
    ]
}

/// Negative Phase V1.1 jump-table bounds fixtures: `(name strict-only-p dump expected-substr)`.
// local
fn xav_pol_neg_jtbl_cases() -> Vec<Val> {
    vec![
        vec![
            "v1-neg-jtbl-test-ri",
            None,
            xav_pol_jtbl_dump("xfn_v1n1", 0, vec![
                vec![0, "xfn_v1n1"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![13, 0, 1],
                vec![15, 11, "xjtbl_v1n1"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n1"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n1"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n1", "xjta_v1n1", "xjtd_v1n1"]]),
            "not proven in [0, 2)"
        ],
        vec![
            "v1-neg-jtbl-sar-ri",
            None,
            xav_pol_jtbl_dump("xfn_v1n2", 0, vec![
                vec![0, "xfn_v1n2"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![36, 0, 63],
                vec![15, 11, "xjtbl_v1n2"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n2"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n2"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n2", "xjta_v1n2", "xjtd_v1n2"]]),
            "not proven in [0, 2)"
        ],
        vec![
            "v1-neg-jtbl-signed-jge",
            None,
            xav_pol_jtbl_dump("xfn_v1n3", 0, vec![
                vec![0, "xfn_v1n3"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![10, 0, 2],
                vec![5, "ge", "xjtd_v1n3"],
                vec![15, 11, "xjtbl_v1n3"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n3"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n3"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n3", "xjta_v1n3", "xjtd_v1n3"]]),
            "not proven in [0, 2)"
        ],
        vec![
            "v1-neg-jtbl-oob-span",
            None,
            xav_pol_jtbl_dump("xfn_v1n4", 0, vec![
                vec![0, "xfn_v1n4"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![10, 0, 3],
                vec![5, "ae", "xjtd_v1n4"],
                vec![15, 11, "xjtbl_v1n4"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n4"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n4"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n4", "xjta_v1n4", "xjtd_v1n4"]]),
            "exceeds table span 2"
        ],
        vec![
            "v1-neg-jtbl-nonadj-cmp",
            None,
            xav_pol_jtbl_dump("xfn_v1n5", 0, vec![
                vec![0, "xfn_v1n5"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![10, 0, 2],
                vec![1, 0, 3],
                vec![5, "ae", "xjtd_v1n5"],
                vec![15, 11, "xjtbl_v1n5"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n5"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n5"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n5", "xjta_v1n5", "xjtd_v1n5"]]),
            "not proven in [0, 2)"
        ],
        vec![
            "v1-neg-jtbl-and-too-wide",
            None,
            xav_pol_jtbl_dump("xfn_v1n6", 0, vec![
                vec![0, "xfn_v1n6"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![31, 0, 3],
                vec![15, 11, "xjtbl_v1n6"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n6"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n6"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n6", "xjta_v1n6", "xjtd_v1n6"]]),
            "exceeds table span 2"
        ],
        vec![
            "v1-neg-jtbl-nometa-failclosed",
            None,
            xav_pol_dump("xfn_v1n7", 0, vec![
                vec![0, "xfn_v1n7"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 0, 0],
                vec![15, 11, "xjtbl_v1n7"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n7"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "missing jump-table metadata"
        ]
    ]
}

/// Negative Phase V1.2 call.rt allowlist, --strict-unpriv, and argument provenance fixtures.
// local
fn xav_pol_neg_call_cases() -> Vec<Val> {
    vec![
        vec![
            "v1-neg-call-rt-pal-mprotect",
            None,
            xav_pol_dump("xfn_v1n8", 0, vec![
                vec![0, "xfn_v1n8"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 7, 0],
                vec![4, 6, 4096],
                vec![4, 2, 7],
                vec![9, "rt_pal_mprotect"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "non-user-callable runtime routine: rt_pal_mprotect"
        ],
        vec![
            "v1-neg-call-rt-gc-run",
            None,
            xav_pol_dump("xfn_v1n9", 0, vec![
                vec![0, "xfn_v1n9"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![9, "rt_gc_run"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        vec![
            "v1-neg-call-rt-acr-reactor",
            None,
            xav_pol_dump("xfn_v1n10", 0, vec![
                vec![0, "xfn_v1n10"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![9, "rt_acr_reactor_poll"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "non-user-callable runtime routine: rt_acr_reactor_poll"
        ],
        vec![
            "v1-neg-strict-ffi",
            true,
            xav_pol_dump("xfn_v1n11", 0, vec![
                vec![0, "xfn_v1n11"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 7, 0],
                vec![4, 6, 0],
                vec![9, "rt_ffi_read_u8"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
        ],
        vec![
            "v1-neg-strict-write-file",
            true,
            xav_pol_dump("xfn_v1n12", 0, vec![
                vec![0, "xfn_v1n12"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 7, 7],
                vec![4, 6, 7],
                vec![9, "rt_b_write_file"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
        ],
        vec![
            "v1-neg-strict-clo-write-file",
            true,
            xav_pol_dump("xfn_v1n13", 0, vec![
                vec![0, "xfn_v1n13"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![15, 0, "rt_clo_write_file"],
                vec![11, 0, 4],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden lea-rip of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
        ],
        vec![
            "v1-neg-prov-tc-to-cons",
            None,
            xav_pol_dump("xfn_v1n14", 0, vec![
                vec![0, "xfn_v1n14"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![70, 7, 0],
                vec![4, 6, 7],
                vec![9, "rt_b_cons"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "thread-context pointer passed in rdi to rt_b_cons"
        ],
        vec![
            "v1-neg-prov-frame-to-cons",
            None,
            xav_pol_dump("xfn_v1n15", 1, vec![
                vec![0, "xfn_v1n15"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 1],
                vec![12, 4, 8],
                vec![142, 5, -16, 7],
                vec![14, 7, 5, -16],
                vec![4, 6, 7],
                vec![9, "rt_b_cons"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "frame pointer passed in rdi to rt_b_cons"
        ],
        vec![
            "v1-neg-prov-staged-overrun",
            None,
            xav_pol_dump("xfn_v1n16", 1, vec![
                vec![0, "xfn_v1n16"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 1],
                vec![12, 4, 8],
                vec![142, 5, -16, 7],
                vec![4, 7, 2],
                vec![14, 6, 5, -16],
                vec![9, "rt_b_vec"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "overlaps protected frame header for rt_b_vec"
        ],
        vec![
            "v1-neg-prov-tc-callr",
            None,
            xav_pol_dump("xfn_v1n17", 0, vec![
                vec![0, "xfn_v1n17"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![70, 11, 0],
                vec![59, 11],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden indirect transfer to thread-context pointer in r11"
        ],
        vec![
            "v1-neg-prov-frame-callr",
            None,
            xav_pol_dump("xfn_v1n17b", 0, vec![
                vec![0, "xfn_v1n17b"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![14, 11, 5, -16],
                vec![59, 11],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden indirect transfer to frame pointer in r11"
        ],
        vec![
            "v1-neg-prov-llbl-r10-callclo",
            None,
            xav_pol_dump("xfn_v1n18", 0, vec![
                vec![0, "xfn_v1n18"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 7, 7],
                vec![4, 6, 0],
                vec![4, 2, 0],
                vec![15, 10, 12],
                vec![9, "rt_call_clo"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, 12],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "local code label passed in r10 to rt_call_clo"
        ],
        vec![
            "v1-neg-prov-staged-unbounded-cnt",
            None,
            xav_pol_dump("xfn_v1n19", 1, vec![
                vec![0, "xfn_v1n19"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 1],
                vec![12, 4, 8],
                vec![142, 5, -16, 7],
                vec![4, 7, 2147483647],
                vec![14, 6, 5, -16],
                vec![9, "rt_b_vec"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "has no proven upper bound for rt_b_vec"
        ],
        vec![
            "v1-neg-prov-staged-forged-base",
            None,
            xav_pol_dump("xfn_v1n20", 1, vec![
                vec![0, "xfn_v1n20"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 1],
                vec![12, 4, 8],
                vec![142, 5, -16, 7],
                vec![4, 7, 4],
                vec![4, 6, 4096],
                vec![9, "rt_b_vec"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "is not a counted frame pointer for rt_b_vec"
        ],
        vec![
            "v1-neg-call-rt-arena-unwind",
            None,
            xav_pol_dump("xfn_v1n21", 0, vec![
                vec![0, "xfn_v1n21"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![1, 7, 5],
                vec![70, 6, 0],
                vec![9, "rt_arena_unwind_to"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden standalone call to rt_arena_unwind_to"
        ],
        vec![
            "v1-neg-strict-par-run",
            true,
            xav_pol_dump("xfn_v1n22", 0, vec![
                vec![0, "xfn_v1n22"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 7, 7],
                vec![9, "rt_b_par_run"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_par_run"
        ],
        vec![
            "v1-neg-strict-cross-unit",
            true,
            xav_pol_dump("xfn_v1n23", 0, vec![
                vec![0, "xfn_v1n23"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![9, "std_xfn:print_line"],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "forbidden cross-unit call/jump under --strict-unpriv: std_xfn:print_line"
        ],
        vec![
            "v1-neg-strict-cross-unit-quad",
            true,
            xav_pol_dump("xfn_v1n24", 0, vec![
                vec![0, "xfn_v1n24"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![47, "xfn_other_unit"]
            ]),
            "quad-label data word names a non-entry code label or forbidden runtime label: xfn_other_unit"
        ],
        vec![
            "v1-neg-ubnd-post-call",
            None,
            xav_pol_jtbl_dump("xfn_v1n25", 0, vec![
                vec![0, "xfn_v1n25"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![4, 0, 0],
                vec![4, 7, 7],
                vec![9, "rt_b_car"],
                vec![15, 11, "xjtbl_v1n25"],
                vec![44, 11, 11, 0],
                vec![60, 11],
                vec![0, "xjta_v1n25"],
                vec![4, 0, 7],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21],
                vec![0, "xjtd_v1n25"],
                vec![4, 0, 15],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ], vec![vec!["xjtbl_v1n25", "xjta_v1n25", "xjtd_v1n25"]]),
            "not proven in [0, 2)"
        ],
        vec![
            "v1-neg-escape-xchg-rbp",
            None,
            xav_pol_dump("xfn_v1n26", 0, vec![
                vec![0, "xfn_v1n26"],
                vec![18, 5],
                vec![1, 5, 4],
                vec![20, 0],
                vec![73, 7, 0, 5],
                vec![1, 4, 5],
                vec![19, 5],
                vec![21]
            ]),
            "frame-derived address escapes through a memory store"
        ]
    ]
}

/// Unit checks for 19-lane bit-packed rslots (slots 18, 19, 37, 38, 39, unknown tag overflow, ov-merge)
/// and standalone `xav-amir-step-inst` call ubnd clearing.
// local
fn xav_run_rslots_ubnd_unit_tests(rt_a: Vec<Val>) -> Val {
    let a18 = xav_rs_put(0, -160, sym("alloc"));
    let a19 = xav_rs_put(0, -168, sym("alloc"));
    let f19 = xav_rs_put(0, -168, sym("fx"));
    let a37 = xav_rs_put(0, -312, sym("alloc"));
    let a38 = xav_rs_put(0, -320, sym("alloc"));
    let a39 = xav_rs_put(0, -328, sym("alloc"));
    let f39 = xav_rs_put(0, -328, sym("fx"));
    let c0 = xav_rs_put(0, -16, sym("custom"));
    let c39 = xav_rs_put(0, -328, sym("custom"));
    let st_pre = xav_amir_mk_st(
        -16,
        0,
        3,
        4096,
        0,
        1515543125,
        0,
        None,
        0,
        0,
        HashMap::new(),
        map_put(HashMap::new(), 0, 2),
        1
    );
    let (okc, st_post, _errc) = xav_amir_step_inst(
    vec![9, "rt_b_car"],
    None,
    1515543125,
    0,
    0,
    st_pre,
    "u_call",
    0,
    0,
    None,
    HashMap::new(),
    rt_a,
    HashMap::new()
);
    if (!(al_eq(xav_rs_get(xav_rslots_merge(a18, 0), -160), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a19, 0), -168), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a19, f19), -168), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a19, a19), -168), sym("alloc")) &&
        al_eq(xav_rs_get(xav_rslots_merge(a37, 0), -312), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a38, 0), -320), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a39, 0), -328), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a39, f39), -328), true) &&
        al_eq(xav_rs_get(xav_rslots_merge(a39, a39), -328), sym("alloc")))) {
        (None, "rslots unit failed: slot 18/19/39 'alloc merge mismatch")
    } else if (!(al_eq(xav_rs_get(c0, -16), sym("custom")) &&
        al_truthy(&(xav_amir_rslots_has_gc_p(c0, true, true, 1))) &&
        (xav_rs_get(xav_rslots_merge(f39, c39), -328)).is_none() &&
        (xav_rs_get(xav_rslots_drop_fx(f19), -168)).is_none())) {
        (None, "rslots unit failed: unknown tag overflow or drop-fx mismatch")
    } else if (!(al_truthy(&(okc)) && (al_at(st_post, 12) == 0) && ((al_at(st_post, 11)).len() == 0))) {
        (None, "ubnd unit failed: standalone xav-amir-step-inst did not clear rax ubnd on call")
    } else {
        (true, None)
    }
}

/// Run all positive Phase V1 policy checks against Tier A and (where marked) Tier B tables.
// local
fn xav_run_pol_pos_loop(cases: Vec<Val>, rt_a: Vec<Val>, rt_b: Vec<Val>, cnt: i64) -> Val {
    if cases.is_none() {
        (true, cnt, None)
    } else {
        let c = head(cases);
        let nm = nth(0, c);
        let also_b = nth(1, c);
        let dump = nth(2, c);
        let (ok1, m1, _a1, _f1, _i1) = xav_verify_air_form_rt(dump, rt_a);
        if ok1.is_none() {
            (None, cnt, concat("V1 policy positive failed (Tier A): ", nm, " -> ", m1))
        } else if al_truthy(&(also_b)) {
            let (ok2, m2, _a2, _f2, _i2) = xav_verify_air_form_rt(dump, rt_b);
            if ok2.is_none() {
                (None, cnt, concat("V1 policy positive failed (Tier B): ", nm, " -> ", m2))
            } else {
                xav_run_pol_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
            }
        } else {
            xav_run_pol_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
        }
    }
}

/// Run all negative Phase V1 policy checks, verifying every PoC fails with its pinned diagnostic substring.
// local
fn xav_run_pol_neg_loop(cases: Vec<Val>, rt_a: Vec<Val>, rt_b: Vec<Val>, cnt: i64) -> Val {
    if cases.is_none() {
        (true, cnt, None)
    } else {
        let c = head(cases);
        let nm = nth(0, c);
        let strict_only = nth(1, c);
        let dump = nth(2, c);
        let want = nth(3, c);
        let tbls = (if al_truthy(&(strict_only)) { rt_b } else { rt_a });
        let (ok, msg, _a, _f, _i) = xav_verify_air_form_rt(dump, tbls);
        if al_truthy(&(ok)) {
            (None, cnt, concat("V1 policy negative unexpectedly passed: ", nm))
        } else if (!(al_truthy(&(xav_str_contains_p(msg, want))))) {
            (None, cnt, concat("V1 policy negative wrong reason: ", nm, " (want \"", want, "\", got \"", msg, "\")"))
        } else {
            xav_run_pol_neg_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
        }
    }
}

/// Execute the complete Phase V1 MIR soundness policy self-test suite (positives + negatives + rslots/ubnd units).
pub fn xav_run_v1_policy_tests(rt_a: Vec<Val>) -> Val {
    let rt_b = xav_make_rt_tables_opts(true);
    let negs = append(xav_pol_neg_jtbl_cases(), xav_pol_neg_call_cases());
    let (oku, erru) = xav_run_rslots_ubnd_unit_tests(rt_a);
    if oku.is_none() {
        (None, 0, 0, erru)
    } else {
        let (okp, np, errp) = xav_run_pol_pos_loop(xav_pol_pos_cases(), rt_a, rt_b, 0);
        if okp.is_none() {
            (None, 0, 0, errp)
        } else {
            let (okn, nn, errn) = xav_run_pol_neg_loop(negs, rt_a, rt_b, 0);
            if okn.is_none() {
                (None, np, nn, errn)
            } else {
                (true, np, nn, None)
            }
        }
    }
}

