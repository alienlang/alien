// [Alien pure view (rust) | 76 fns, 0 structs | 3 effectful]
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
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Negative W7-4 fixtures (W6-A open R3): the sandbox fuel word [x28 + 328] takes only the compiler fuel tick (the
/// current fuel minus a positive immediate, stored right after its subs-i and right before its b.lt trap), so guest
/// code can neither reset nor raise its own budget nor run it past zero into a signed wraparound.
// local
fn xav_a64_neg_w7_fuel_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-w7-fuel-const-reset",
            None,
            xav_a64_dump(
                "xfn_w7a1",
                vec![
                    vec![sym("lbl"), "xfn_w7a1"],
                    vec![sym("movz"), 16, 1000, 0],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-increment",
            None,
            xav_a64_dump(
                "xfn_w7a2",
                vec![
                    vec![sym("lbl"), "xfn_w7a2"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("add-i"), 16, 16, 1000],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-noop-store",
            None,
            xav_a64_dump(
                "xfn_w7a3",
                vec![
                    vec![sym("lbl"), "xfn_w7a3"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-fp-store",
            None,
            xav_a64_dump(
                "xfn_w7a4",
                vec![vec![sym("lbl"), "xfn_w7a4"], vec![sym("str-d"), 0, 28, 328], vec![sym("ret")]]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-two-copies",
            None,
            xav_a64_dump(
                "xfn_w7a5",
                vec![
                    vec![sym("lbl"), "xfn_w7a5"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("ldr-x"), 17, 28, 328],
                    vec![sym("subs-i"), 16, 16, 100],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("subs-i"), 17, 17, 1],
                    vec![sym("str-x"), 17, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-tc-alias-store",
            None,
            xav_a64_dump(
                "xfn_w7a6",
                vec![
                    vec![sym("lbl"), "xfn_w7a6"],
                    vec![sym("add-i"), 1, 28, 328],
                    vec![sym("movz"), 16, 1000, 0],
                    vec![sym("str-x"), 16, 1, 0],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-sub-zero",
            None,
            xav_a64_dump(
                "xfn_w7a7",
                vec![
                    vec![sym("lbl"), "xfn_w7a7"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 0],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-stale-across-bl",
            None,
            xav_a64_dump(
                "xfn_w7a8",
                vec![
                    vec![sym("lbl"), "xfn_w7a8"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("stur-x"), 19, 29, -16],
                    vec![sym("ldr-x"), 19, 28, 328],
                    vec![sym("subs-i"), 19, 19, 1],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("str-x"), 19, 28, 328],
                    vec![sym("ldur-x"), 19, 29, -16],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-pair-store",
            None,
            xav_a64_dump(
                "xfn_w7a9",
                vec![vec![sym("lbl"), "xfn_w7a9"], vec![sym("stp-off"), 0, 1, 28, 41], vec![sym("ret")]]
            ),
            "forbidden write to private TC slot [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-merge-forged",
            None,
            xav_a64_dump(
                "xfn_w7a10",
                vec![
                    vec![sym("lbl"), "xfn_w7a10"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("cbz"), 0, ".Lw7f"],
                    vec![sym("movz"), 16, 9, 0],
                    vec![sym("lbl"), ".Lw7f"],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-sub-reg",
            None,
            xav_a64_dump(
                "xfn_w7a11",
                vec![
                    vec![sym("lbl"), "xfn_w7a11"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("sub-r"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        vec![
            "a64-neg-w7-fuel-fd-loop-wrap",
            None,
            xav_a64_dump(
                "xfn_w7a12",
                vec![
                    vec![sym("lbl"), "xfn_w7a12"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("lbl"), ".Lw7l"],
                    vec![sym("subs-i"), 16, 16, 4095],
                    vec![sym("cbnz"), 0, ".Lw7l"],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328] written"
        ],
        vec![
            "a64-neg-w7-fuel-store-no-trap",
            None,
            xav_a64_dump(
                "xfn_w7a13",
                vec![
                    vec![sym("lbl"), "xfn_w7a13"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 4095],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("ret")]
                ]
            ),
            "not directly followed by the b.lt"
        ],
        vec![
            "a64-neg-w7-fuel-trap-bogus-label",
            None,
            xav_a64_dump(
                "xfn_w7a14",
                vec![
                    vec![sym("lbl"), "xfn_w7a14"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", ".Lw7n"],
                    vec![sym("ret")],
                    vec![sym("lbl"), ".Lw7n"],
                    vec![sym("ret")]
                ]
            ),
            "not directly followed by the b.lt"
        ],
        vec![
            "a64-neg-w7-fuel-sub-not-adjacent",
            None,
            xav_a64_dump(
                "xfn_w7a15",
                vec![
                    vec![sym("lbl"), "xfn_w7a15"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("movz"), 0, 0, 0],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            ),
            "not directly after the subs-i"
        ],
        vec![
            "a64-neg-w7-fuel-sub-no-flags",
            None,
            xav_a64_dump(
                "xfn_w7a16",
                vec![
                    vec![sym("lbl"), "xfn_w7a16"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("sub-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            ),
            "sandbox fuel [x28 + 328] written"
        ],
        vec![
            "a64-neg-w7-fuel-trap-not-lt",
            None,
            xav_a64_dump(
                "xfn_w7a17",
                vec![
                    vec![sym("lbl"), "xfn_w7a17"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "le", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            ),
            "not directly followed by the b.lt"
        ]
    ]
}

/// Negative W7-4 fixtures (closure environments, the AArch64 X8 port): a function that reads x9 on entry (its closure
/// environment, an inter-procedural summary) is never entered by a direct, conditional or rt_tail_guard transfer with a
/// forged x9 (since W9-3 such a transfer is refused unless it is the reader's own, keeping its entry x9).
// local
fn xav_a64_neg_w7_env_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-w7-env-direct-tail",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e20",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e20"], vec![sym("movz"), 9, 4096, 0], vec![sym("b"), "xfn_lam_w7e20"]]
                    ],
                    vec![
                        "xfn_lam_w7e20",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e20"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-direct-call",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e21",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w7e21"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("add-i"), 9, 0, 64],
                            vec![sym("bl"), "xfn_lam_w7e21"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_lam_w7e21",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e21"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-cond-tail",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e22",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w7e22"],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("cbz"), 0, "xfn_lam_w7e22"],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_lam_w7e22",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e22"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-tailguard-entry",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e23",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w7e23"],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("adr-lbl"), 10, "xfn_lam_w7e23"],
                            vec![sym("movz"), 11, 1, 0],
                            vec![sym("b"), "rt_tail_guard"]
                        ]
                    ],
                    vec![
                        "xfn_lam_w7e23",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e23"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "rt_tail_guard target x10"
        ],
        vec![
            "a64-neg-w7-env-forward",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e24",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e24"], vec![sym("movz"), 9, 4096, 0], vec![sym("b"), "xfn_w7e24f"]]
                    ],
                    vec![
                        "xfn_w7e24f",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e24f"], vec![sym("b"), "xfn_lam_w7e24"]]
                    ],
                    vec![
                        "xfn_lam_w7e24",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e24"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-spill-reload-read",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e25",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e25"], vec![sym("movz"), 9, 4096, 0], vec![sym("b"), "xfn_lam_w7e25"]]
                    ],
                    vec![
                        "xfn_lam_w7e25",
                        0,
                        48,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e25"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-spill-w-read",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e26",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e26"], vec![sym("movz"), 9, 4096, 0], vec![sym("b"), "xfn_lam_w7e26"]]
                    ],
                    vec![
                        "xfn_lam_w7e26",
                        0,
                        48,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e26"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldur-w"), 0, 29, -16],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-spill-alias-read",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e27",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e27"], vec![sym("movz"), 9, 4096, 0], vec![sym("b"), "xfn_lam_w7e27"]]
                    ],
                    vec![
                        "xfn_lam_w7e27",
                        0,
                        48,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7e27"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("sub-i"), 1, 29, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldr-x"), 0, 1, 0],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w7-env-spill-tailguard",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7e28",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w7e28"], vec![sym("movz"), 9, 4096, 0], vec![sym("b"), "xfn_w7e28_fwd"]]
                    ],
                    vec![
                        "xfn_w7e28_fwd",
                        0,
                        48,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w7e28_fwd"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("adr-lbl"), 10, "xfn_lam_w7e28"],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("movz"), 11, 1, 0],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("b"), "rt_tail_guard"]
                        ]
                    ],
                    vec![
                        "xfn_lam_w7e28",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_lam_w7e28"], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ]
    ]
}

/// Positive W7-4 fixtures: the compiler fuel tick at an entry, at a loop header, through a copy and through an exact
/// TC pointer copy, and closure bodies re-entering themselves with their unmodified entry x9 (Tier A and Tier B).
// local
fn xav_a64_w7_fuel_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-w7-fuel-entry-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap1",
                vec![
                    vec![sym("lbl"), "xfn_w7ap1"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w7-fuel-loop-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap2",
                vec![
                    vec![sym("lbl"), "xfn_w7ap2"],
                    vec![sym("movz"), 0, 0, 0],
                    vec![sym("lbl"), ".Lw7h"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("add-i"), 0, 0, 8],
                    vec![sym("cmp-i"), 0, 80],
                    vec![sym("bcond"), "lt", ".Lw7h"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w7-fuel-copy-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap3",
                vec![
                    vec![sym("lbl"), "xfn_w7ap3"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("mov-rr"), 17, 16],
                    vec![sym("subs-i"), 17, 17, 4],
                    vec![sym("str-x"), 17, 28, 328],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w7-fuel-tc-alias-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap4",
                vec![
                    vec![sym("lbl"), "xfn_w7ap4"],
                    vec![sym("add-i"), 1, 28, 320],
                    vec![sym("ldr-x"), 16, 1, 8],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 1, 8],
                    vec![sym("bcond"), "lt", "rt_sandbox_fuel_err"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w7-env-self-tail",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_lam_w7ap5",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_w7ap5"],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("cbz"), 0, ".Lq"],
                            vec![sym("b"), "xfn_lam_w7ap5"],
                            vec![sym("lbl"), ".Lq"],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            "a64-pos-w9-env-self-call",
            true,
            xav_a64_w87_call("xfn_w7ap6", vec![
                vec![sym("adr-lbl"), 0, "xfn_lam_w7ap6"],
                vec![sym("movz"), 1, 8, 0],
                vec![sym("movz"), 2, 1, 0],
                vec![sym("movz"), 3, 7, 0],
                vec![sym("bl"), "rt_alloc_clo"]
            ], vec![
                vec![
                    "xfn_lam_w7ap6",
                    0,
                    32,
                    true,
                    vec![
                        vec![sym("lbl"), "xfn_lam_w7ap6"],
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("ldur-x"), 0, 9, 36],
                        vec![sym("cbz"), 0, ".Lq"],
                        vec![sym("bl"), "xfn_lam_w7ap6"],
                        vec![sym("lbl"), ".Lq"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]
                ]
            ])
        ],
        vec![
            "a64-pos-w7-env-spill-slowpath",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w7ap7",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w7ap7"],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("b"), "xfn_w7ap7_callee"]
                        ]
                    ],
                    vec![
                        "xfn_w7ap7_callee",
                        0,
                        48,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w7ap7_callee"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("movz"), 0, 24, 0],
                            vec![sym("bl"), "rt_alloc"],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("movz"), 0, 0, 0],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Negative W8-1 fixtures: a blr / br / rt_tail_guard closure transfer passes the very closure its code word came from
/// as the environment x9 (two guarded closures, a swapped or stale environment), a root entrypoint never reads x9, and
/// a cold fuel trap stub only calls or branches to rt_sandbox_fuel_err.
// local
fn xav_a64_neg_w8_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-w8-mixed-blr",
            None,
            xav_a64_dump(
                "xfn_w8a1",
                vec![
                    vec![sym("lbl"), "xfn_w8a1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("ldur-x"), 16, 0, 4],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("blr"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "mixed closure code word and environment"
        ],
        vec![
            "a64-neg-w8-mixed-br",
            None,
            xav_a64_dump(
                "xfn_w8a2",
                vec![
                    vec![sym("lbl"), "xfn_w8a2"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("ldur-x"), 16, 0, 4],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("br"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "mixed closure code word and environment"
        ],
        vec![
            "a64-neg-w8-mixed-tailguard",
            None,
            xav_a64_dump(
                "xfn_w8a3",
                vec![
                    vec![sym("lbl"), "xfn_w8a3"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("ldur-x"), 10, 0, 4],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("movz"), 11, 1, 0],
                    vec![sym("b"), "rt_tail_guard"],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "rt_tail_guard through x10 with the code word of a guarded closure other than the closure environment x9"
        ],
        vec![
            "a64-neg-w8-env-swap-after-load",
            None,
            xav_a64_dump(
                "xfn_w8a4",
                vec![
                    vec![sym("lbl"), "xfn_w8a4"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("ldur-x"), 16, 9, 4],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("br"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "mixed closure code word and environment"
        ],
        vec![
            "a64-neg-w8-stale-env-copy",
            None,
            xav_a64_dump(
                "xfn_w8a5",
                vec![
                    vec![sym("lbl"), "xfn_w8a5"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("mov-rr"), 2, 9],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("ldur-x"), 16, 2, 4],
                    vec![sym("br"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "mixed closure code word and environment"
        ],
        vec![
            "a64-neg-w8-root-reads-x9",
            None,
            xav_a64_dump(
                "xfn_w8a6",
                vec![vec![sym("lbl"), "xfn_w8a6"], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
            ),
            "root entrypoint reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w8-root-forward",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec!["xfn_w8a7", 0, 32, true, vec![vec![sym("lbl"), "xfn_w8a7"], vec![sym("b"), "xfn_lam_w8a7"]]],
                    vec![
                        "xfn_lam_w8a7",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_lam_w8a7"], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
                    ]
                ]
            ],
            "xfn_w8a7@1: function xfn_lam_w8a7 reads x9 as its closure environment but is entered directly"
        ],
        vec![
            "a64-neg-w8-root-top-init",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn___air_top_init",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn___air_top_init"], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
                    ],
                    vec![
                        "xfn_w8a8",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w8a8"],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("b"), "xfn___air_top_init"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "root entrypoint reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w8-fuel-stub-branch-back",
            None,
            xav_a64_dump(
                "xfn_w8a9",
                vec![
                    vec![sym("lbl"), "xfn_w8a9"],
                    vec![sym("movz"), 0, 0, 0],
                    vec![sym("lbl"), ".Lw8h"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", ".Lsbf_w8"],
                    vec![sym("add-i"), 0, 0, 8],
                    vec![sym("cmp-i"), 0, 80],
                    vec![sym("bcond"), "lt", ".Lw8h"],
                    vec![sym("ret")],
                    vec![sym("lbl"), ".Lsbf_w8"],
                    vec![sym("b"), ".Lw8h"]
                ]
            ),
            "not directly followed by the b.lt"
        ],
        vec![
            "a64-neg-w8-fuel-stub-cond-back",
            None,
            xav_a64_dump(
                "xfn_w8a10",
                vec![
                    vec![sym("lbl"), "xfn_w8a10"],
                    vec![sym("movz"), 0, 0, 0],
                    vec![sym("lbl"), ".Lw8h"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", ".Lsbf_w8"],
                    vec![sym("add-i"), 0, 0, 8],
                    vec![sym("cmp-i"), 0, 80],
                    vec![sym("bcond"), "lt", ".Lw8h"],
                    vec![sym("ret")],
                    vec![sym("lbl"), ".Lsbf_w8"],
                    vec![sym("cbz"), 0, ".Lw8h"],
                    vec![sym("bl"), "rt_sandbox_fuel_err"],
                    vec![sym("brk"), 0]
                ]
            ),
            "not directly followed by the b.lt"
        ]
    ]
}

/// Negative W8-1 review R2 fixtures: a closure body that branches back to its entry with a forged x9, environment
/// readers without a verified producer (a dead lambda stub, a reader-only cycle), csel or a CFG join putting another
/// guarded closure in x9, and a cold fuel trap stub behind two labels.
// local
fn xav_a64_neg_w8r2_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-w8-self-branch-env",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w8a11",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w8a11"],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("br"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_w8a11f",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w8a11f"],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("cbz"), 0, ".Lq"],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("b"), "xfn_w8a11f"],
                            vec![sym("lbl"), ".Lq"],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "branch back to the entry of a function that reads x9"
        ],
        vec![
            "a64-neg-w8-dead-lambda-stub",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w8a12",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_w8a12"], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
                    ],
                    vec![
                        "xfn_lam_w8a12",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_lam_w8a12"], vec![sym("b"), "xfn_w8a12"]]
                    ]
                ]
            ],
            "root entrypoint reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w8-mutual-recursion",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w8a13a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w8a13a"],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("adr-lbl"), 1, "xfn_w8a13b"],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_w8a13b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w8a13b"],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("adr-lbl"), 1, "xfn_w8a13a"],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "root entrypoint reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w8-csel-env",
            None,
            xav_a64_dump(
                "xfn_w8a14",
                vec![
                    vec![sym("lbl"), "xfn_w8a14"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("ldur-x"), 16, 9, 4],
                    vec![sym("cmp-i"), 2, 0],
                    vec![sym("csel"), 9, 0, 1, "eq"],
                    vec![sym("br"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "closure environment"
        ],
        vec![
            "a64-neg-w8-merge-env",
            None,
            xav_a64_dump(
                "xfn_w8a15",
                vec![
                    vec![sym("lbl"), "xfn_w8a15"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("cbz"), 2, ".La"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("b"), ".Lb"],
                    vec![sym("lbl"), ".La"],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("lbl"), ".Lb"],
                    vec![sym("ldur-x"), 16, 0, 4],
                    vec![sym("br"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "mixed closure code word and environment"
        ],
        vec![
            "a64-neg-w8-fuel-stub-label-chain",
            None,
            xav_a64_dump(
                "xfn_w8a16",
                vec![
                    vec![sym("lbl"), "xfn_w8a16"],
                    vec![sym("movz"), 0, 0, 0],
                    vec![sym("lbl"), ".Lw8h"],
                    vec![sym("ldr-x"), 16, 28, 328],
                    vec![sym("subs-i"), 16, 16, 1],
                    vec![sym("str-x"), 16, 28, 328],
                    vec![sym("bcond"), "lt", ".Lsbf_w8"],
                    vec![sym("add-i"), 0, 0, 8],
                    vec![sym("cmp-i"), 0, 80],
                    vec![sym("bcond"), "lt", ".Lw8h"],
                    vec![sym("ret")],
                    vec![sym("lbl"), ".Lsbf_w8"],
                    vec![sym("lbl"), ".Lsbf2_w8"],
                    vec![sym("b"), ".Lw8h"]
                ]
            ),
            "not directly followed by the b.lt"
        ]
    ]
}

/// Positive W8-1 fixtures: closure transfers whose environment x9 is the closure the code word came from (copied
/// before the load, loaded through x9 itself, one of two guarded closures, through rt_tail_guard), and a dead closure
/// body that reads x9 (no root entrypoint).
// local
fn xav_a64_w8_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-w8-copy-then-load",
            true,
            xav_a64_dump(
                "xfn_w8ap1",
                vec![
                    vec![sym("lbl"), "xfn_w8ap1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("ldur-x"), 16, 1, 4],
                    vec![sym("blr"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w8-load-via-x9",
            true,
            xav_a64_dump(
                "xfn_w8ap2",
                vec![
                    vec![sym("lbl"), "xfn_w8ap2"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("ldur-x"), 16, 9, 4],
                    vec![sym("br"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w8-tailguard-env",
            true,
            xav_a64_dump(
                "xfn_w8ap3",
                vec![
                    vec![sym("lbl"), "xfn_w8ap3"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("ldur-x"), 10, 1, 4],
                    vec![sym("movz"), 11, 1, 0],
                    vec![sym("b"), "rt_tail_guard"],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w8-dead-lambda-reader",
            true,
            xav_a64_dump(
                "xfn_lam_w8ap4",
                vec![vec![sym("lbl"), "xfn_lam_w8ap4"], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
            )
        ]
    ]
}

/// Build a W8-7 AArch64 fixture: function `fname` running `pre` (which leaves a closure in x0), then the guarded closure
/// call through x0's code word with x0 as the environment x9, plus the extra function entries `more`.
// local
fn xav_a64_w87_call(fname: String, pre: Vec<Val>, more: Vec<Val>) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        None,
        None,
        cons(
            vec![
                fname,
                0,
                32,
                true,
                append(
                    vec![vec![sym("lbl"), fname], vec![sym("stp-pre"), 29, 30, 31, -2], vec![sym("mov-rr"), 29, 31]],
                    append(
                        pre,
                        vec![
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("ldur-x"), 17, 0, 12],
                            vec![sym("cmp-i"), 17, 1],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    )
                )
            ],
            more
        )
    ]
}

/// A one-instruction-body AArch64 closure body `fname` reading its first captured slot `[x9 + 36]`.
// local
fn xav_a64_w87_reader(fname: String) -> Vec<Val> {
    vec![
        fname,
        0,
        32,
        true,
        vec![vec![sym("lbl"), fname], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]]
    ]
}

/// Negative W8-7 fixtures: a static closure record (40 bytes, no captured slot) never reaches a closure body that reads
/// its captured values from x9 (its own code word, rt_call_clo, another function, a direct, rt_tail_guard or back-edge
/// transfer, a frame spill), and a same-unit record (or, in Tier B, any record) names a function of the dump.
// local
fn xav_a64_neg_w87_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-w87-sclo-codeword-call",
            None,
            xav_a64_w87_call("xfn_w87a1", vec![vec![sym("adr-lbl-add"), 0, "xclo_lam_t_8751", 4]], vec![xav_a64_w87_reader("xfn_lam_8751")]),
            "xfn_w87a1: static closure record xclo_lam_t_8751 materialized for xfn_lam_8751, which reads x9"
        ],
        vec![
            "a64-neg-w87-sclo-callclo",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w87a2",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87a2"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("adr-lbl-add"), 0, "xclo_lam_f4_8752", 4],
                            vec![sym("movz"), 1, 0, 0],
                            vec![sym("bl"), "rt_call_clo"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8752")
                ]
            ],
            "xfn_w87a2: static closure record xclo_lam_f4_8752 materialized for xfn_lam_8752, which reads x9"
        ],
        vec![
            "a64-neg-w87-sclo-pass-value",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w87a3",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87a3"],
                            vec![sym("adr-lbl-add"), 0, "xclo_lam_t_8753", 4],
                            vec![sym("b"), "xfn_w87a3b"]
                        ]
                    ],
                    nth(0, nth(4, xav_a64_w87_call("xfn_w87a3b", None, None))),
                    xav_a64_w87_reader("xfn_lam_8753")
                ]
            ],
            "xfn_w87a3: static closure record xclo_lam_t_8753 materialized for xfn_lam_8753, which reads x9"
        ],
        vec![
            "a64-neg-w87-sclo-direct-env",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w87a4",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87a4"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("adr-lbl-add"), 0, "xclo_w87a4", 4],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("bl"), "xfn_lam_8754"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8754")
                ]
            ],
            "xfn_w87a4@8: function xfn_lam_8754 reads x9 as its closure environment but is entered with a static closure record in x9"
        ],
        vec![
            "a64-neg-w87-sclo-tailguard-entry",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w87a5",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87a5"],
                            vec![sym("adr-lbl-add"), 0, "xclo_w87a5", 4],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("adr-lbl"), 10, "xfn_lam_8755"],
                            vec![sym("movz"), 11, 1, 0],
                            vec![sym("b"), "rt_tail_guard"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8755")
                ]
            ],
            "xfn_w87a5@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        vec![
            "a64-neg-w87-sclo-back-edge",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    nth(0, nth(4, xav_a64_w87_call("xfn_w87a6", None, None))),
                    vec![
                        "xfn_w87a6p",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87a6p"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Ly"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("ldur-x"), 16, 0, 4],
                            vec![sym("blr"), 16],
                            vec![sym("lbl"), ".Ly"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_lam_8756",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_lam_8756"],
                            vec![sym("ldur-x"), 0, 9, 36],
                            vec![sym("cbz"), 0, ".Lq"],
                            vec![sym("adr-lbl-add"), 9, "xclo_w87a6", 4],
                            vec![sym("and-bm"), 17, 9, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lq"],
                            vec![sym("b"), "xfn_lam_8756"],
                            vec![sym("lbl"), ".Lq"],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "xfn_lam_8756@7: branch back to the entry of a function that reads x9 as its closure environment with an x9 that is not a guarded closure (or is a static closure record)"
        ],
        vec![
            "a64-neg-w87-sclo-spill-env",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w87a7",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87a7"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("adr-lbl-add"), 0, "xclo_w87a7", 4],
                            vec![sym("stur-x"), 0, 29, -16],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("and-bm"), 17, 9, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("bl"), "xfn_lam_8757"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8757")
                ]
            ],
            "xfn_w87a7@10: function xfn_lam_8757 reads x9 as its closure environment but is entered with a static closure record in x9"
        ],
        vec![
            "a64-neg-w87-sclo-undefined",
            None,
            xav_a64_w87_call("xfn_w87a8", vec![vec![sym("adr-lbl-add"), 0, "xclo_lam_t_8758", 4]], None),
            "xfn_w87a8: static closure record xclo_lam_t_8758 of a function this dump does not define"
        ],
        vec![
            "a64-neg-w87-sclo-objpfx-lambda",
            None,
            xav_a64_dump(
                "xfn_w87a9",
                vec![
                    vec![sym("lbl"), "xfn_w87a9"],
                    vec![sym("adr-lbl-add"), 0, "o5a1_xclo_lam_f2_8759", 4],
                    vec![sym("ret")]
                ]
            ),
            "xfn_w87a9: static closure record o5a1_xclo_lam_f2_8759 of a function this dump does not define"
        ],
        vec![
            "a64-neg-w87-sclo-toplevel-reader",
            None,
            xav_a64_w87_call("xfn_w87a10", vec![vec![sym("adr-lbl-add"), 0, "xclo_w87a10r", 4]], vec![
                xav_a64_w87_reader("xfn_w87a10r"),
                vec![
                    "xfn_w87a10p",
                    0,
                    32,
                    true,
                    vec![
                        vec![sym("lbl"), "xfn_w87a10p"],
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("and-bm"), 17, 0, 0, 2],
                        vec![sym("cmp-i"), 17, 4],
                        vec![sym("bcond"), "ne", ".Ly"],
                        vec![sym("mov-rr"), 9, 0],
                        vec![sym("bl"), "xfn_w87a10r"],
                        vec![sym("lbl"), ".Ly"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]
                ]
            ]),
            "xfn_w87a10: static closure record xclo_w87a10r materialized for xfn_w87a10r, which reads x9"
        ],
        vec![
            "a64-neg-w87-sclo-forwarding-reader",
            None,
            xav_a64_w87_call("xfn_w87a11", vec![vec![sym("adr-lbl-add"), 0, "xclo_lam_t_8760", 4]], vec![
                vec![
                    "xfn_lam_8760",
                    0,
                    32,
                    true,
                    vec![vec![sym("lbl"), "xfn_lam_8760"], vec![sym("b"), "xfn_lam_8761"]]
                ],
                xav_a64_w87_reader("xfn_lam_8761")
            ]),
            "xfn_w87a11: static closure record xclo_lam_t_8760 materialized for xfn_lam_8760, which reads x9"
        ],
        vec![
            "a64-neg-w87-sclo-cross-unit-tier-b",
            true,
            xav_a64_dump(
                "xfn_w87a12",
                vec![
                    vec![sym("lbl"), "xfn_w87a12"],
                    vec![sym("adr-lbl-add"), 0, "xclo:w87ext", 4],
                    vec![sym("ret")]
                ]
            ),
            "xfn_w87a12: static closure record xclo:w87ext of a function this dump does not define"
        ],
        vec![
            "a64-neg-r85-ext-xfn-colon-reader",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn:r85g1",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn:r85g1"], vec![sym("adr-lbl"), 11, "xfn:r85e1"], vec![sym("ret")]]
                    ],
                    xav_a64_w87_reader("xfn:r85e1")
                ]
            ],
            "xfn:r85e1: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
        ],
        vec![
            "a64-neg-r85-ext-objpfx-reader",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "o5a1_xfn_r85g2",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "o5a1_xfn_r85g2"],
                            vec![sym("adr-lbl"), 11, "o5a1_xfn_r85e2"],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("o5a1_xfn_r85e2")
                ]
            ],
            "o5a1_xfn_r85e2: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
        ],
        vec![
            "a64-neg-r85-ext-alien-reader",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_r85g3",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_r85g3"],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("b"), "alien_r85e3"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("alien_r85e3")
                ]
            ],
            "forbidden AArch64 MIR function label outside the user code namespaces: alien_r85e3"
        ],
        vec![
            "a64-neg-r85-cross-unit-xfn-colon-tier-b",
            true,
            xav_a64_dump(
                "xfn_r85a4",
                vec![vec![sym("lbl"), "xfn_r85a4"], vec![sym("adr-lbl"), 0, "xfn:r85ext"], vec![sym("ret")]]
            ),
            "xfn_r85a4@1: forbidden cross-unit code address under --strict-unpriv: xfn:r85ext"
        ]
    ]
}

/// Negative R85b fixtures (HIGH-1, MED-1, LOW-1): caller-side cross-unit non-exported targets (`b`/`adr-lbl`/
/// `rt_tail_guard`), AArch64 function-label namespace checks, non-canonical `<pfx>xclo_lam_*` unit-private records,
/// and `adr-ldr-x` namespace-aware rejections.
// local
fn xav_a64_neg_r85b_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-r85b-b-plain-evil",
            None,
            xav_a64_dump(
                "xfn_r85b1",
                vec![vec![sym("lbl"), "xfn_r85b1"], vec![sym("movz"), 9, 42, 0], vec![sym("b"), "evil"]]
            ),
            "xfn_r85b1@2: forbidden cross-unit call/jump to non-exported label: evil"
        ],
        vec![
            "a64-neg-r85b-b-pfxlam",
            None,
            xav_a64_dump(
                "xfn_r85b2",
                vec![vec![sym("lbl"), "xfn_r85b2"], vec![sym("movz"), 9, 42, 0], vec![sym("b"), "o5a1_xfn_lam_0"]]
            ),
            "xfn_r85b2@2: forbidden cross-unit call/jump to non-exported label: o5a1_xfn_lam_0"
        ],
        vec![
            "a64-neg-r85b-b-bare-xfn",
            None,
            xav_a64_dump(
                "xfn_r85b3",
                vec![vec![sym("lbl"), "xfn_r85b3"], vec![sym("movz"), 9, 42, 0], vec![sym("b"), "xfn_evil"]]
            ),
            "xfn_r85b3@2: forbidden cross-unit call/jump to non-exported label: xfn_evil"
        ],
        vec![
            "a64-neg-r85b-b-deadlam",
            None,
            xav_a64_dump(
                "xfn_r85b4",
                vec![vec![sym("lbl"), "xfn_r85b4"], vec![sym("movz"), 9, 42, 0], vec![sym("b"), "xfn_lam_78"]]
            ),
            "xfn_r85b4@2: forbidden cross-unit call/jump to non-exported label: xfn_lam_78"
        ],
        vec![
            "a64-neg-r85b-tg-plain-evil",
            None,
            xav_a64_dump(
                "xfn_r85b5",
                vec![
                    vec![sym("lbl"), "xfn_r85b5"],
                    vec![sym("adr-lbl"), 10, "evil"],
                    vec![sym("movz"), 9, 42, 0],
                    vec![sym("b"), "rt_tail_guard"]
                ]
            ),
            "xfn_r85b5@3: rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        vec![
            "a64-neg-r85b-adr-pfxlam",
            None,
            xav_a64_dump(
                "xfn_r85b6",
                vec![
                    vec![sym("lbl"), "xfn_r85b6"],
                    vec![sym("adr-lbl"), 10, "o5a1_xfn_lam_0"],
                    vec![sym("movz"), 9, 42, 0],
                    vec![sym("b"), "rt_tail_guard"]
                ]
            ),
            "xfn_r85b6@1: forbidden cross-unit adr-lbl of non-exported code label: o5a1_xfn_lam_0"
        ],
        vec![
            "a64-neg-r85b-fn-lbl-plain",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "ground",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "ground"],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("b"), "evil"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("evil")
                ]
            ],
            "forbidden AArch64 MIR function label outside the user code namespaces: ground"
        ],
        vec![
            "a64-neg-r85b-fn-lbl-dash",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "o-5_xfn:g",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "o-5_xfn:g"],
                            vec![sym("and-bm"), 17, 0, 0, 2],
                            vec![sym("cmp-i"), 17, 4],
                            vec![sym("bcond"), "ne", ".Lx"],
                            vec![sym("mov-rr"), 9, 0],
                            vec![sym("b"), "o-5_xfn:evil"],
                            vec![sym("lbl"), ".Lx"],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("o-5_xfn:evil")
                ]
            ],
            "forbidden AArch64 MIR function label outside the user code namespaces: o-5_xfn:g"
        ],
        vec![
            "a64-neg-r85b-ext-pfx-colon-reader",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "o5a1_xfn:r85g3",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "o5a1_xfn:r85g3"],
                            vec![sym("adr-lbl"), 11, "o5a1_xfn:r85e3"],
                            vec![sym("ret")]
                        ]
                    ],
                    xav_a64_w87_reader("o5a1_xfn:r85e3")
                ]
            ],
            "o5a1_xfn:r85e3: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
        ],
        vec![
            "a64-neg-r85b-sclo-pfxlam-noncanon",
            None,
            xav_a64_dump(
                "xfn_r85b10",
                vec![
                    vec![sym("lbl"), "xfn_r85b10"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-lbl-add"), 0, "o5a1_xclo_lam_foo", 4],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("ldur-x"), 16, 0, 4],
                    vec![sym("blr"), 16],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "xfn_r85b10: static closure record o5a1_xclo_lam_foo of a function this dump does not define"
        ],
        vec![
            "a64-neg-r85b-adr-ldr-xfn-colon",
            None,
            xav_a64_dump(
                "xfn_r85b11",
                vec![vec![sym("lbl"), "xfn_r85b11"], vec![sym("adr-ldr-x"), 0, "xfn:foo"], vec![sym("ret")]]
            ),
            "xfn_r85b11@1: forbidden adr-ldr-x of code or jump-table label: xfn:foo"
        ],
        vec![
            "a64-neg-r85b-adr-ldr-pfx-xfn",
            None,
            xav_a64_dump(
                "xfn_r85b12",
                vec![vec![sym("lbl"), "xfn_r85b12"], vec![sym("adr-ldr-x"), 0, "o5a1_xfn_foo"], vec![sym("ret")]]
            ),
            "xfn_r85b12@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xfn_foo"
        ],
        vec![
            "a64-neg-r85b-adr-ldr-pfx-jtbl",
            None,
            xav_a64_dump(
                "xfn_r85b13",
                vec![vec![sym("lbl"), "xfn_r85b13"], vec![sym("adr-ldr-x"), 0, "o5a1_xjtbl_3"], vec![sym("ret")]]
            ),
            "xfn_r85b13@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xjtbl_3"
        ],
        vec![
            "a64-neg-r85b-adr-ldr-alien",
            None,
            xav_a64_dump(
                "xfn_r85b14",
                vec![vec![sym("lbl"), "xfn_r85b14"], vec![sym("adr-ldr-x"), 0, "alien_foo"], vec![sym("ret")]]
            ),
            "xfn_r85b14@1: forbidden adr-ldr-x of code or jump-table label: alien_foo"
        ],
        vec![
            "a64-neg-r85c-xaotop-reader",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_r85c1",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_r85c1"], vec![sym("adr-lbl"), 11, "xfn_xa_top_o9c3_"], vec![sym("ret")]]
                    ],
                    xav_a64_w87_reader("xfn_xa_top_o9c3_")
                ]
            ],
            "xfn_xa_top_o9c3_: root entrypoint reads x9 as its closure environment on entry, but no verified caller in this dump passes it one"
        ],
        vec![
            "a64-neg-r85c-mid-xfn-colon-lbl",
            None,
            xav_a64_dump(
                "xfn:r85cg",
                vec![
                    vec![sym("lbl"), "xfn:r85cg"],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lx"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("lbl"), "xfn:mid"],
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("lbl"), ".Lx"],
                    vec![sym("ret")]
                ]
            ),
            "xfn:r85cg@5: forbidden AArch64 label definition outside local code namespaces: xfn:mid"
        ],
        vec![
            "a64-neg-r85d-wp-top-reader",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_r85d1",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_r85d1"], vec![sym("adr-lbl"), 11, "xfn_r85d1e"], vec![sym("ret")]]
                    ],
                    xav_a64_w87_reader("xfn_r85d1e")
                ]
            ],
            "xfn_r85d1e: top-level function reads x9 as its closure environment on entry; the host enters it through its static closure record"
        ],
        vec![
            "a64-neg-r85d-wp-top-fwd",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_r85d2",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_r85d2"], vec![sym("adr-lbl"), 11, "xfn_r85d2e"], vec![sym("ret")]]
                    ],
                    vec![
                        "xfn_r85d2e",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_r85d2e"], vec![sym("b"), "xfn_lam_85d2"]]
                    ],
                    xav_a64_w87_reader("xfn_lam_85d2")
                ]
            ],
            "xfn_r85d2e@1: function xfn_lam_85d2 reads x9 as its closure environment but is entered directly, not through the code word of its own closure (another closure may hold fewer captured slots)"
        ]
    ]
}

/// Positive W8-7 fixtures: static closure records of functions that never read x9 (called through their code word,
/// handed to rt_call_clo), a capturing lambda reached only through its heap closure, and (Tier A only) the exported
/// record of another unit.
// local
fn xav_a64_w87_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-w87-sclo-codeword-call",
            true,
            xav_a64_w87_call("xfn_w87ap1", vec![vec![sym("adr-lbl-add"), 0, "xclo_lam_t_8771", 4]], vec![
                vec![
                    "xfn_lam_8771",
                    0,
                    32,
                    true,
                    vec![vec![sym("lbl"), "xfn_lam_8771"], vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]
                ]
            ])
        ],
        vec![
            "a64-pos-w87-sclo-callclo",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_w87ap2",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_w87ap2"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("adr-lbl-add"), 0, "xclo_lam_f4_8772", 4],
                            vec![sym("movz"), 1, 0, 0],
                            vec![sym("bl"), "rt_call_clo"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_lam_8772",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_lam_8772"], vec![sym("movz"), 0, 8, 0], vec![sym("ret")]]
                    ]
                ]
            ]
        ],
        vec![
            "a64-pos-w87-sclo-heap-capturing-sibling",
            true,
            xav_a64_w87_call("xfn_w87ap3", vec![
                vec![sym("adr-lbl"), 0, "xfn_lam_8773"],
                vec![sym("movz"), 1, 8, 0],
                vec![sym("movz"), 2, 8, 0],
                vec![sym("movz"), 3, 7, 0],
                vec![sym("bl"), "rt_alloc_clo"],
                vec![sym("adr-lbl-add"), 1, "xclo_lam_t_8774", 4]
            ], vec![
                xav_a64_w87_reader("xfn_lam_8773"),
                vec![
                    "xfn_lam_8774",
                    0,
                    32,
                    true,
                    vec![vec![sym("lbl"), "xfn_lam_8774"], vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]
                ]
            ])
        ],
        vec![
            "a64-pos-w87-sclo-cross-unit-export",
            None,
            xav_a64_dump(
                "xfn_w87ap4",
                vec![
                    vec![sym("lbl"), "xfn_w87ap4"],
                    vec![sym("adr-lbl-add"), 0, "xclo:w87ext", 4],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-r85-sclo-xclo-colon-call",
            true,
            xav_a64_w87_call("xfn:r85ap5", vec![vec![sym("adr-lbl-add"), 0, "xclo:r85h5", 4]], vec![
                vec![
                    "xfn:r85h5",
                    0,
                    32,
                    true,
                    vec![vec![sym("lbl"), "xfn:r85h5"], vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]
                ]
            ])
        ]
    ]
}

/// W9-3 AArch64 dump: function `fname` allocating a heap closure for `code` with `nenv` captured slots (rt_alloc_clo),
/// guarding it into x9 and then running `tail` (the transfer under test, from instruction 12) inside its frame, plus
/// the extra function entries `more`.
// local
fn xav_a64_w93_heap(fname: String, code: String, nenv: i64, tail_2: Vec<Val>, more: Vec<Val>) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-test",
        None,
        None,
        cons(
            vec![
                fname,
                0,
                32,
                true,
                append(
                    vec![
                        vec![sym("lbl"), fname],
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, code],
                        vec![sym("movz"), 1, 8, 0],
                        vec![sym("movz"), 2, nenv, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("and-bm"), 17, 0, 0, 2],
                        vec![sym("cmp-i"), 17, 4],
                        vec![sym("bcond"), "ne", ".Lw93x"],
                        vec![sym("mov-rr"), 9, 0]
                    ],
                    append(
                        tail_2,
                        vec![
                            vec![sym("lbl"), ".Lw93x"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    )
                )
            ],
            more
        )
    ]
}

/// W9-3 AArch64 function entry `fname` whose body is `insts` after its entry label.
// local
fn xav_a64_w93_fn(fname: String, insts: Vec<Val>) -> Vec<Val> {
    vec![fname, 0, 32, true, cons(vec![sym("lbl"), fname], insts)]
}

/// W9-3 AArch64 closure body `fname` that copies x9 into x4 (as compiled lambdas do), calls its first captured slot as a
/// closure after an arity-`k` guard and dereferences the result: x4 is an argument of that call only when `k` is at
/// least 5 (xav-env-a-clo-use).
// local
fn xav_a64_w93_clo_reader(fname: String, k: i64) -> Vec<Val> {
    xav_a64_w93_fn(fname, vec![
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("mov-rr"), 4, 9],
        vec![sym("ldur-x"), 1, 9, 36],
        vec![sym("and-bm"), 17, 1, 0, 2],
        vec![sym("cmp-i"), 17, 4],
        vec![sym("bcond"), "ne", ".Lq"],
        vec![sym("ldur-x"), 17, 1, 12],
        vec![sym("cmp-i"), 17, k],
        vec![sym("bcond"), "ne", ".Lq"],
        vec![sym("mov-rr"), 9, 1],
        vec![sym("ldur-x"), 16, 1, 4],
        vec![sym("blr"), 16],
        vec![sym("ldur-x"), 2, 0, 7],
        vec![sym("lbl"), ".Lq"],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ])
}

/// The closure call through x0's own code word (x9 its closure) that ends most W9-3 capture-count fixtures.
// local
fn xav_a64_w93_own_call() -> Vec<Val> {
    vec![
        vec![sym("ldur-x"), 17, 0, 12],
        vec![sym("cmp-i"), 17, 1],
        vec![sym("bcond"), "ne", ".Lw93x"],
        vec![sym("ldur-x"), 16, 0, 4],
        vec![sym("blr"), 16]
    ]
}

/// Negative W9-3 fixtures (direct entry): a function that reads x9 on entry is entered only through the code word of
/// its own closure or by itself with its unmodified entry x9, so another function's guarded heap closure (a direct,
/// conditional or rt_tail_guard transfer), a guarded parameter, a static record laundered through a call return or
/// the heap, and a branch or call back to its own entry with another closure are refused.
// local
fn xav_a64_neg_w93_entry_cases() -> Vec<Val> {
    let rd = "reads x9 as its closure environment but is entered directly, not through the code word of its own closure";
    let other = (|nm: String| -> Vec<Val> {
        xav_a64_w93_fn(nm, vec![vec![sym("movz"), 0, 7, 0], vec![sym("ret")]])
    });
    vec![
        vec![
            "a64-neg-w93-heap-other-direct-b",
            None,
            xav_a64_w93_heap("xfn_w93a1", "xfn_lam_9381o", 0, vec![
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("b"), "xfn_lam_9381"]
            ], vec![other("xfn_lam_9381o"), xav_a64_w87_reader("xfn_lam_9381")]),
            concat("xfn_w93a1@14: function xfn_lam_9381 ", rd)
        ],
        vec![
            "a64-neg-w93-heap-other-direct-bl",
            None,
            xav_a64_w93_heap("xfn_w93a2", "xfn_lam_9382o", 0, vec![vec![sym("bl"), "xfn_lam_9382"]], vec![other("xfn_lam_9382o"), xav_a64_w87_reader("xfn_lam_9382")]),
            concat("xfn_w93a2@12: function xfn_lam_9382 ", rd)
        ],
        vec![
            "a64-neg-w93-heap-other-tailguard-entry",
            None,
            xav_a64_w93_heap("xfn_w93a3", "xfn_lam_9383o", 0, vec![
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("adr-lbl"), 10, "xfn_lam_9383"],
                vec![sym("movz"), 11, 1, 0],
                vec![sym("b"), "rt_tail_guard"]
            ], vec![other("xfn_lam_9383o"), xav_a64_w87_reader("xfn_lam_9383")]),
            "xfn_w93a3@16: rt_tail_guard target x10 is the entry of another function that reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-w93-heap-other-cond-branch",
            None,
            xav_a64_w93_heap("xfn_w93a4", "xfn_lam_9384o", 0, vec![
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("cbz"), 1, "xfn_lam_9384"],
                vec![sym("ret")]
            ], vec![other("xfn_lam_9384o"), xav_a64_w87_reader("xfn_lam_9384")]),
            concat("xfn_w93a4@14: function xfn_lam_9384 ", rd)
        ],
        vec![
            "a64-neg-w93-param-direct-b",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93a5", vec![
                        vec![sym("and-bm"), 17, 0, 0, 2],
                        vec![sym("cmp-i"), 17, 4],
                        vec![sym("bcond"), "ne", ".Lq"],
                        vec![sym("mov-rr"), 9, 0],
                        vec![sym("b"), "xfn_lam_9385"],
                        vec![sym("lbl"), ".Lq"],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w87_reader("xfn_lam_9385")
                ]
            ],
            concat("xfn_w93a5@5: function xfn_lam_9385 ", rd)
        ],
        vec![
            "a64-neg-w93-launder-call-return",
            None,
            xav_a64_w87_call("xfn_w93a6", vec![
                vec![sym("bl"), "xfn_w93a6r"],
                vec![sym("and-bm"), 17, 0, 0, 2],
                vec![sym("cmp-i"), 17, 4],
                vec![sym("bcond"), "ne", ".Lx"],
                vec![sym("mov-rr"), 9, 0],
                vec![sym("bl"), "xfn_lam_9386"]
            ], vec![
                xav_a64_w93_fn("xfn_w93a6r", vec![vec![sym("adr-lbl-add"), 0, "xclo_w93a6r", 4], vec![sym("ret")]]),
                xav_a64_w87_reader("xfn_lam_9386")
            ]),
            "xfn_w93a6@8: function xfn_lam_9386 reads x9 as its closure environment but is entered with a static closure record in x9 (no captured slots)"
        ],
        vec![
            "a64-neg-w93-launder-heap-store",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93a7", vec![
                        vec![sym("adr-lbl-add"), 0, "xclo_w93a7", 4],
                        vec![sym("stur-x"), 0, 1, 7],
                        vec![sym("ldur-x"), 2, 1, 7],
                        vec![sym("and-bm"), 17, 2, 0, 2],
                        vec![sym("cmp-i"), 17, 4],
                        vec![sym("bcond"), "ne", ".Lq"],
                        vec![sym("mov-rr"), 9, 2],
                        vec![sym("b"), "xfn_lam_9387"],
                        vec![sym("lbl"), ".Lq"],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w87_reader("xfn_lam_9387")
                ]
            ],
            concat("xfn_w93a7@8: function xfn_lam_9387 ", rd)
        ],
        vec![
            "a64-neg-w93-back-edge-other-closure",
            None,
            xav_a64_dump(
                "xfn_lam_9388",
                vec![
                    vec![sym("lbl"), "xfn_lam_9388"],
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lq"],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("b"), "xfn_lam_9388"],
                    vec![sym("lbl"), ".Lq"],
                    vec![sym("ret")]
                ]
            ),
            "xfn_lam_9388@6: branch back to the entry of a function that reads x9 as its closure environment with an x9 other than its unmodified entry closure"
        ],
        vec![
            "a64-neg-w93-self-call-other-closure",
            None,
            xav_a64_dump(
                "xfn_lam_9389",
                vec![
                    vec![sym("lbl"), "xfn_lam_9389"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lq"],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("bl"), "xfn_lam_9389"],
                    vec![sym("lbl"), ".Lq"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "xfn_lam_9389@8: function xfn_lam_9389 reads x9 as its closure environment but is entered again with an x9 other than its unmodified entry closure"
        ],
        vec![
            "a64-neg-w93-self-tailguard-other-closure",
            None,
            xav_a64_dump(
                "xfn_lam_9390",
                vec![
                    vec![sym("lbl"), "xfn_lam_9390"],
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("and-bm"), 17, 1, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lq"],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("adr-lbl"), 10, "xfn_lam_9390"],
                    vec![sym("movz"), 11, 1, 0],
                    vec![sym("b"), "rt_tail_guard"],
                    vec![sym("lbl"), ".Lq"],
                    vec![sym("ret")]
                ]
            ),
            "xfn_lam_9390@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
        ]
    ]
}

/// Negative W9-3 fixtures (capture count, and the fxxor / movk audit of xa_irv_a64.aln): rt_alloc_clo must allocate
/// at least the captured slots its closure body reads (a short or zero count, a count that is no constant, an
/// unbounded extent, an undefined body, a tail transfer); a movk on a code-address marker is no exact constant (it made
/// an `sub-ext sp` move sp by a whole code address while the verifier counted 16 bytes); a register in both unk-m and
/// ctop-m stays in the pointer mask (`fxor` is bitwise OR there).
// local
fn xav_a64_neg_w93_alloc_cases() -> Vec<Val> {
    let wd = ", whose closure environment escapes or is read at an unknown offset";
    vec![
        vec![
            "a64-neg-w93-alloc-short",
            None,
            xav_a64_w93_heap("xfn_w93a11", "xfn_lam_9391", 1, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9391", vec![vec![sym("ldur-x"), 0, 9, 44], vec![sym("ret")]])]),
            "xfn_w93a11@7: rt_alloc_clo of xfn_lam_9391 allocates 1 captured slots, but its body reads 2"
        ],
        vec![
            "a64-neg-w93-alloc-zero",
            None,
            xav_a64_w93_heap("xfn_w93a12", "xfn_lam_9392", 0, xav_a64_w93_own_call(), vec![xav_a64_w87_reader("xfn_lam_9392")]),
            "xfn_w93a12@7: rt_alloc_clo of xfn_lam_9392 allocates 0 captured slots, but its body reads 1"
        ],
        vec![
            "a64-neg-w93-alloc-nonconst-nenv",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93a13", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, "xfn_lam_9393"],
                        vec![sym("movz"), 1, 8, 0],
                        vec![sym("mov-rr"), 2, 5],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w87_reader("xfn_lam_9393")
                ]
            ],
            "xfn_w93a13@7: rt_alloc_clo of xfn_lam_9393 (its body reads 1 captured slots) with no same-block constant nenv in x2"
        ],
        vec![
            "a64-neg-w93-alloc-indexed-env",
            None,
            xav_a64_w93_heap("xfn_w93a14", "xfn_lam_9394", 8, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9394", vec![vec![sym("movz"), 1, 0, 0], vec![sym("ldr-rx"), 0, 9, 1, 1], vec![sym("ret")]])]),
            concat("xfn_w93a14@7: rt_alloc_clo of xfn_lam_9394", wd)
        ],
        vec![
            "a64-neg-w93-alloc-env-escape",
            None,
            xav_a64_w93_heap("xfn_w93a15", "xfn_lam_9395", 8, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9395", vec![vec![sym("stur-x"), 9, 1, 7], vec![sym("ldur-x"), 0, 9, 36], vec![sym("ret")]])]),
            concat("xfn_w93a15@7: rt_alloc_clo of xfn_lam_9395", wd)
        ],
        vec![
            "a64-neg-w93-alloc-env-launder-call",
            None,
            xav_a64_w93_heap("xfn_w93a16", "xfn_lam_9396", 8, xav_a64_w93_own_call(), vec![
                xav_a64_w93_fn("xfn_lam_9396", vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("mov-rr"), 0, 9],
                    vec![sym("bl"), "xfn_w93a16i"],
                    vec![sym("ldur-x"), 1, 0, 44],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                xav_a64_w93_fn("xfn_w93a16i", vec![vec![sym("ret")]])
            ]),
            concat("xfn_w93a16@7: rt_alloc_clo of xfn_lam_9396", wd)
        ],
        vec![
            "a64-neg-w93-alloc-derived-offset",
            None,
            xav_a64_w93_heap("xfn_w93a17", "xfn_lam_9397", 1, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9397", vec![vec![sym("add-i"), 1, 9, 8], vec![sym("ldur-x"), 0, 1, 36], vec![sym("ret")]])]),
            "xfn_w93a17@7: rt_alloc_clo of xfn_lam_9397 allocates 1 captured slots, but its body reads 2"
        ],
        vec![
            "a64-neg-w93-alloc-copy-read",
            None,
            xav_a64_w93_heap("xfn_w93a18", "xfn_lam_9398", 2, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9398", vec![vec![sym("mov-rr"), 1, 9], vec![sym("ldur-x"), 0, 1, 52], vec![sym("ret")]])]),
            "xfn_w93a18@7: rt_alloc_clo of xfn_lam_9398 allocates 2 captured slots, but its body reads 3"
        ],
        vec![
            "a64-neg-w93-alloc-loop-pointer",
            None,
            xav_a64_w93_heap("xfn_w93a19", "xfn_lam_9399", 8, xav_a64_w93_own_call(), vec![
                xav_a64_w93_fn("xfn_lam_9399", vec![
                    vec![sym("add-i"), 1, 9, 36],
                    vec![sym("lbl"), ".Lw93l"],
                    vec![sym("ldur-x"), 0, 1, 0],
                    vec![sym("add-i"), 1, 1, 8],
                    vec![sym("cbnz"), 0, ".Lw93l"],
                    vec![sym("ret")]
                ])
            ]),
            concat("xfn_w93a19@7: rt_alloc_clo of xfn_lam_9399", wd)
        ],
        vec![
            "a64-neg-w93-alloc-env-closure-arg",
            None,
            xav_a64_w93_heap("xfn_w93a25", "xfn_lam_9402", 8, xav_a64_w93_own_call(), vec![xav_a64_w93_clo_reader("xfn_lam_9402", 5)]),
            concat("xfn_w93a25@7: rt_alloc_clo of xfn_lam_9402", wd)
        ],
        vec![
            "a64-neg-w93-alloc-env-self-store",
            None,
            xav_a64_w93_heap("xfn_w93a26", "xfn_lam_9403", 1, xav_a64_w93_own_call(), vec![
                xav_a64_w93_fn("xfn_lam_9403", vec![
                    vec![sym("stur-x"), 9, 9, 36],
                    vec![sym("ldur-x"), 1, 9, 36],
                    vec![sym("ldur-x"), 0, 1, 44],
                    vec![sym("ret")]
                ])
            ]),
            concat("xfn_w93a26@7: rt_alloc_clo of xfn_lam_9403", wd)
        ],
        vec![
            "a64-neg-w93-alloc-arity-short",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93a27", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, "xfn_lam_9404"],
                        vec![sym("movz"), 1, 1, 0],
                        vec![sym("movz"), 2, 0, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w93_fn("xfn_lam_9404", vec![vec![sym("mov-rr"), 0, 4], vec![sym("ret")]])
                ]
            ],
            "xfn_w93a27@7: rt_alloc_clo of xfn_lam_9404 declares arity 1 in x1, but its body reads 5 argument registers"
        ],
        vec![
            "a64-neg-w93-alloc-arity-nonconst",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93a28", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, "xfn_lam_9405"],
                        vec![sym("mov-rr"), 1, 5],
                        vec![sym("movz"), 2, 0, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w93_fn("xfn_lam_9405", vec![vec![sym("add-i"), 0, 0, 8], vec![sym("ret")]])
                ]
            ],
            "xfn_w93a28@7: rt_alloc_clo of xfn_lam_9405 declares arity <no same-block constant> in x1, but its body reads 1 argument registers"
        ],
        vec![
            "a64-neg-w93-alloc-undefined",
            None,
            xav_a64_w93_heap("xfn_w93a20", "xfn_lam_9400", 8, xav_a64_w93_own_call(), None),
            "xfn_w93a20@3: forbidden cross-unit adr-lbl of non-exported code label: xfn_lam_9400"
        ],
        vec![
            "a64-neg-w93-alloc-tail-short",
            None,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93a21", vec![
                        vec![sym("adr-lbl"), 0, "xfn_lam_9401"],
                        vec![sym("movz"), 1, 8, 0],
                        vec![sym("movz"), 2, 0, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("b"), "rt_alloc_clo"]
                    ]),
                    xav_a64_w87_reader("xfn_lam_9401")
                ]
            ],
            "xfn_w93a21@5: rt_alloc_clo of xfn_lam_9401 allocates 0 captured slots, but its body reads 1"
        ],
        vec![
            "a64-neg-w93-movk-mark-sp",
            None,
            xav_a64_dump(
                "xfn_w93a22",
                vec![
                    vec![sym("lbl"), "xfn_w93a22"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-lbl"), 1, "xfn_w93a22"],
                    vec![sym("movk"), 1, 16, 0],
                    vec![sym("sub-ext"), 31, 31, 1],
                    vec![sym("movz"), 2, 7, 0],
                    vec![sym("stur-x"), 2, 31, 0],
                    vec![sym("add-ext"), 31, 31, 1],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "xfn_w93a22@5: unknown dynamic sp adjustment"
        ],
        vec![
            "a64-neg-w93-ptrmask-overlap-adr-str",
            None,
            xav_a64_dump(
                "xfn_w93a23",
                vec![
                    vec![sym("lbl"), "xfn_w93a23"],
                    vec![sym("ldr-x"), 1, 28, 208],
                    vec![sym("adr-str-x"), 1, 16, "xglb_w93a23"],
                    vec![sym("ret")]
                ]
            ),
            "xfn_w93a23@2: forbidden adr-str-x escaping TC/frame/stack pointer to global"
        ],
        vec![
            "a64-neg-w93-ptrmask-overlap-fmov",
            None,
            xav_a64_dump(
                "xfn_w93a24",
                vec![
                    vec![sym("lbl"), "xfn_w93a24"],
                    vec![sym("ldr-x"), 1, 28, 208],
                    vec![sym("fmov-dx"), 0, 1],
                    vec![sym("ret")]
                ]
            ),
            "xfn_w93a24@2: forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ]
    ]
}

/// Positive W9-3 fixtures: rt_alloc_clo covering every captured slot the body reads (exactly, through a derived pointer,
/// or none beyond the closure head), a body re-entering itself with its unmodified entry x9 (rt_tail_guard, a branch
/// after a copy round trip), and a movk on a tracked constant that stays exact.
// local
fn xav_a64_w93_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-w93-alloc-exact",
            true,
            xav_a64_w93_heap("xfn_w93ap1", "xfn_lam_9411", 3, xav_a64_w93_own_call(), vec![
                xav_a64_w93_fn("xfn_lam_9411", vec![
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("ldur-x"), 1, 9, 44],
                    vec![sym("ldur-x"), 2, 9, 52],
                    vec![sym("ret")]
                ])
            ])
        ],
        vec![
            "a64-pos-w93-alloc-head-only",
            true,
            xav_a64_w93_heap("xfn_w93ap2", "xfn_lam_9412", 0, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9412", vec![vec![sym("ldur-x"), 0, 9, 4], vec![sym("ldur-x"), 1, 9, 28], vec![sym("ret")]])])
        ],
        vec![
            "a64-pos-w93-alloc-derived",
            true,
            xav_a64_w93_heap("xfn_w93ap3", "xfn_lam_9413", 2, xav_a64_w93_own_call(), vec![xav_a64_w93_fn("xfn_lam_9413", vec![vec![sym("add-i"), 1, 9, 8], vec![sym("ldur-x"), 0, 1, 36], vec![sym("ret")]])])
        ],
        vec![
            "a64-pos-w93-self-tailguard",
            true,
            xav_a64_dump(
                "xfn_lam_9414",
                vec![
                    vec![sym("lbl"), "xfn_lam_9414"],
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("cbz"), 0, ".Lq"],
                    vec![sym("adr-lbl"), 10, "xfn_lam_9414"],
                    vec![sym("movz"), 11, 1, 0],
                    vec![sym("b"), "rt_tail_guard"],
                    vec![sym("lbl"), ".Lq"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w93-copy-round-trip-back-edge",
            true,
            xav_a64_dump(
                "xfn_lam_9415",
                vec![
                    vec![sym("lbl"), "xfn_lam_9415"],
                    vec![sym("mov-rr"), 1, 9],
                    vec![sym("ldur-x"), 0, 9, 36],
                    vec![sym("mov-rr"), 9, 1],
                    vec![sym("cbz"), 0, ".Lq"],
                    vec![sym("b"), "xfn_lam_9415"],
                    vec![sym("lbl"), ".Lq"],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-w93-stale-env-copy-closure-call",
            true,
            xav_a64_w93_heap("xfn_w93ap7", "xfn_lam_9416", 1, xav_a64_w93_own_call(), vec![xav_a64_w93_clo_reader("xfn_lam_9416", 1)])
        ],
        vec![
            "a64-pos-w93-alloc-arity-exact",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93ap8", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, "xfn_lam_9417"],
                        vec![sym("movz"), 1, 2, 0],
                        vec![sym("movz"), 2, 0, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w93_fn("xfn_lam_9417", vec![vec![sym("add-r"), 0, 0, 1], vec![sym("ret")]])
                ]
            ]
        ],
        vec![
            "a64-pos-w93-arity0-funcall-tail",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93ap9", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, "xfn_lam_9418"],
                        vec![sym("movz"), 1, 0, 0],
                        vec![sym("movz"), 2, 1, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w93_fn("xfn_lam_9418", vec![vec![sym("ldur-x"), 0, 9, 36], vec![sym("b"), "xfn_w93ap9f"]]),
                    xav_a64_w93_fn("xfn_w93ap9f", vec![
                        vec![sym("and-bm"), 1, 0, 0, 2],
                        vec![sym("cmp-i"), 1, 4],
                        vec![sym("bcond"), "ne", ".Lq"],
                        vec![sym("ldur-x"), 17, 0, 12],
                        vec![sym("cbnz"), 17, ".Lq"],
                        vec![sym("mov-rr"), 9, 0],
                        vec![sym("ldur-x"), 16, 9, 4],
                        vec![sym("br"), 16],
                        vec![sym("lbl"), ".Lq"],
                        vec![sym("ret")]
                    ])
                ]
            ]
        ],
        vec![
            "a64-pos-w93-mv2-return-arity0",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    xav_a64_w93_fn("xfn_w93ap10", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("adr-lbl"), 0, "xfn_lam_9419"],
                        vec![sym("movz"), 1, 0, 0],
                        vec![sym("movz"), 2, 1, 0],
                        vec![sym("movz"), 3, 7, 0],
                        vec![sym("bl"), "rt_alloc_clo"],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]),
                    xav_a64_w93_fn("xfn_lam_9419", vec![
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("ldur-x"), 0, 9, 36],
                        vec![sym("mov-rr"), 1, 0],
                        vec![sym("movz"), 16, 2, 0],
                        vec![sym("str-x"), 16, 28, 216],
                        vec![sym("ldr-x"), 16, 29, 0],
                        vec![sym("str-x"), 16, 28, 224],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ])
                ]
            ]
        ],
        vec![
            "a64-pos-w93-movk-const-sp",
            true,
            xav_a64_dump(
                "xfn_w93ap6",
                vec![
                    vec![sym("lbl"), "xfn_w93ap6"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("movz"), 1, 16, 0],
                    vec![sym("movk"), 1, 0, 1],
                    vec![sym("sub-ext"), 31, 31, 1],
                    vec![sym("movz"), 2, 7, 0],
                    vec![sym("stur-x"), 2, 31, 0],
                    vec![sym("add-ext"), 31, 31, 1],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            )
        ]
    ]
}

/// Positive AArch64 ISR x9 save/reload regressions: single-exit, multi-exit, and tail-merged epilogues restoring
/// an entry-block x9 save only at epilogue tails are not x9 closure-environment reads.
// local
fn xav_a64_isr_x9_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-isr-x9-save-reload",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64p1a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64p1a"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("bl"), "xfn_isr_a64p1b"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_isr_a64p1b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64p1b"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("movz"), 9, 0, 0],
                            vec![sym("movz"), 0, 7, 0],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            "a64-pos-isr-x9-multi-exit",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64p2",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64p2"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stp-off"), 9, 10, 29, -2],
                            vec![sym("cmp-i"), 1, 8],
                            vec![sym("bcond"), "lt", 29],
                            vec![sym("movz"), 0, 29, 0],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")],
                            vec![sym("lbl"), 29],
                            vec![sym("movn"), 0, 0, 0],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            "a64-pos-isr-x9-tail-merged-epi",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64p3",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64p3"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stp-off"), 9, 10, 29, -2],
                            vec![sym("cmp-i"), 1, 8],
                            vec![sym("bcond"), "ge", ".Lge"],
                            vec![sym("movn"), 0, 0, 0],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("b"), ".Ltm_0"],
                            vec![sym("lbl"), ".Lge"],
                            vec![sym("movz"), 0, 0, 0],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("lbl"), ".Ltm_0"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            "a64-pos-isr-arg-save-loop",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-alien-s",
                None,
                None,
                vec![
                    vec![
                        "isr_loop_p",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "isr_loop_p"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stp-off"), 19, 20, 29, -2],
                            vec![sym("mov-rr"), 19, 0],
                            vec![sym("movz"), 20, 0, 0],
                            vec![sym("lbl"), 1],
                            vec![sym("cmp-r"), 20, 19],
                            vec![sym("bcond"), "ge", 2],
                            vec![sym("mov-rr"), 0, 20],
                            vec![sym("movz"), 1, 1, 0],
                            vec![sym("bl"), "isr_hlp_p"],
                            vec![sym("add-i"), 20, 20, 1],
                            vec![sym("b"), 1],
                            vec![sym("lbl"), 2],
                            vec![sym("mov-rr"), 0, 20],
                            vec![sym("ldp-off"), 19, 20, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "isr_hlp_p",
                        0,
                        48,
                        true,
                        vec![
                            vec![sym("lbl"), "isr_hlp_p"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 48],
                            vec![sym("stp-off"), 3, 2, 29, -2],
                            vec![sym("stp-off"), 5, 4, 29, -4],
                            vec![sym("stp-off"), 7, 6, 29, -6],
                            vec![sym("add-r"), 0, 0, 1],
                            vec![sym("ldp-off"), 3, 2, 29, -2],
                            vec![sym("ldp-off"), 5, 4, 29, -4],
                            vec![sym("ldp-off"), 7, 6, 29, -6],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Negative AArch64 ISR x9 save/reload regressions: mid-body reload, sp-based ldp-off/ldr-w/ldp-post laundering,
/// add-ext sp aliasing, and multi-exit closure-env reads must still mark the callee as an x9 closure-environment reader.
// local
fn xav_a64_isr_x9_neg_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-isr-x9-mid-reload",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n1a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n1a"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("bl"), "xfn_isr_a64n1b"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_isr_a64n1b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n1b"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldur-x"), 0, 29, -16],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-isr-arg-mid-reload",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-alien-s",
                None,
                None,
                vec![
                    vec![
                        "isr_loop_n1",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "isr_loop_n1"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stp-off"), 19, 20, 29, -2],
                            vec![sym("mov-rr"), 19, 0],
                            vec![sym("movz"), 20, 0, 0],
                            vec![sym("lbl"), 1],
                            vec![sym("cmp-r"), 20, 19],
                            vec![sym("bcond"), "ge", 2],
                            vec![sym("mov-rr"), 0, 20],
                            vec![sym("movz"), 1, 1, 0],
                            vec![sym("bl"), "isr_hlp_n1"],
                            vec![sym("add-i"), 20, 20, 1],
                            vec![sym("b"), 1],
                            vec![sym("lbl"), 2],
                            vec![sym("mov-rr"), 0, 20],
                            vec![sym("ldp-off"), 19, 20, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "isr_hlp_n1",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "isr_hlp_n1"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stp-off"), 3, 2, 29, -2],
                            vec![sym("ldur-x"), 0, 29, -16],
                            vec![sym("ldp-off"), 3, 2, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "call-clobbered dead register passed in x3 to isr_hlp_n1"
        ],
        vec![
            "a64-neg-isr-arg-mv-store",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-alien-s",
                None,
                None,
                vec![
                    vec![
                        "isr_loop_n2",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "isr_loop_n2"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stp-off"), 19, 20, 29, -2],
                            vec![sym("mov-rr"), 19, 0],
                            vec![sym("movz"), 20, 0, 0],
                            vec![sym("lbl"), 1],
                            vec![sym("cmp-r"), 20, 19],
                            vec![sym("bcond"), "ge", 2],
                            vec![sym("mov-rr"), 0, 20],
                            vec![sym("movz"), 1, 1, 0],
                            vec![sym("bl"), "isr_hlp_n2"],
                            vec![sym("add-i"), 20, 20, 1],
                            vec![sym("b"), 1],
                            vec![sym("lbl"), 2],
                            vec![sym("mov-rr"), 0, 20],
                            vec![sym("ldp-off"), 19, 20, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "isr_hlp_n2",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "isr_hlp_n2"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("stp-off"), 3, 2, 29, -2],
                            vec![sym("movz"), 16, 4, 0],
                            vec![sym("stur-x"), 16, 28, 216],
                            vec![sym("add-r"), 0, 0, 1],
                            vec![sym("ldp-off"), 3, 2, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "call-clobbered dead register passed in x2 to isr_hlp_n2"
        ],
        vec![
            "a64-neg-isr-x9-sp-ldpoff",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n2a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n2a"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("bl"), "xfn_isr_a64n2b"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_isr_a64n2b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n2b"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldp-off"), 0, 1, 31, 0],
                            vec![sym("ldur-x"), 2, 0, 36],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-isr-x9-sp-ldrw",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n3a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n3a"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("bl"), "xfn_isr_a64n3b"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_isr_a64n3b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n3b"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldr-w"), 0, 31, 0],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-isr-x9-add-ext-sp",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n4a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n4a"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("bl"), "xfn_isr_a64n4b"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_isr_a64n4b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n4b"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("movz"), 1, 0, 0],
                            vec![sym("add-ext"), 0, 31, 1],
                            vec![sym("ldur-x"), 2, 0, 0],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-isr-x9-ldp-post-sp",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n5a",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n5a"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 9, 4096, 0],
                            vec![sym("bl"), "xfn_isr_a64n5b"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_isr_a64n5b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n5b"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 9, 29, -16],
                            vec![sym("ldp-post"), 0, 1, 31, 2],
                            vec![sym("ldur-x"), 9, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-isr-x9-multi-exit-env-read",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n6",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n6"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stp-off"), 9, 10, 29, -2],
                            vec![sym("cmp-i"), 1, 8],
                            vec![sym("bcond"), "ge", ".Lge"],
                            vec![sym("ldr-x"), 0, 9, 8],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")],
                            vec![sym("lbl"), ".Lge"],
                            vec![sym("movz"), 0, 0, 0],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        vec![
            "a64-neg-isr-x9-tail-merge-bad-jump",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_isr_a64n7",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_isr_a64n7"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stp-off"), 9, 10, 29, -2],
                            vec![sym("cmp-i"), 1, 8],
                            vec![sym("bcond"), "ge", ".Lge"],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("b"), ".Lbad"],
                            vec![sym("lbl"), ".Lbad"],
                            vec![sym("mov-rr"), 0, 9],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")],
                            vec![sym("lbl"), ".Lge"],
                            vec![sym("movz"), 0, 0, 0],
                            vec![sym("ldp-off"), 9, 10, 29, -2],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ]
    ]
}

/// Frame-link negatives (R141): a load that may read a saved frame link (the own saved x29 through x29, its sp alias, a
/// pair, a partial or misaligned word, a caller-frame word, a stale word below sp, the caller's frame record through x29
/// of an unframed function or a catch record, a register-offset frame load) is an unknown-offset frame pointer, so the
/// store through it into the caller's frame record (its saved x30 included), its escape and its return are refused, an
/// FP/SIMD load of it is refused outright, and `ret` may not return a frame, stack or TC pointer in x0.
// local
fn xav_a64_neg_frame_link_cases() -> Vec<Val> {
    let un = "store through unknown-offset frame/TC pointer x";
    let rx = "ret returns a frame/stack/TC pointer in x0";
    let fp = "saved frame link escapes into an FP/SIMD register";
    vec![
        vec![
            "a64-neg-link-saved-x29-store-x30",
            true,
            xav_a64_w6_framed(
                "xfn_lnka01",
                vec![vec![sym("ldr-x"), 9, 29, 0], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_lnka01@6: ", un, "9")
        ],
        vec![
            "a64-neg-link-saved-x29-sp-alias",
            true,
            xav_a64_w6_framed(
                "xfn_lnka02",
                vec![vec![sym("ldr-x"), 9, 31, 32], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_lnka02@6: ", un, "9")
        ],
        vec![
            "a64-neg-link-below-sp-return",
            true,
            xav_a64_w6_framed("xfn_lnka03", vec![vec![sym("ldur-x"), 0, 31, -16]]),
            concat("xfn_lnka03@7: ", rx)
        ],
        vec![
            "a64-neg-link-caller-frame-word",
            true,
            xav_a64_w6_framed(
                "xfn_lnka04",
                vec![vec![sym("ldr-x"), 9, 29, 16], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_lnka04@6: ", un, "9")
        ],
        vec![
            "a64-neg-link-unframed-caller-record",
            true,
            xav_a64_dump(
                "xfn_lnka05",
                vec![
                    vec![sym("lbl"), "xfn_lnka05"],
                    vec![sym("ldr-x"), 9, 29, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8],
                    vec![sym("ret")]
                ]
            ),
            concat("xfn_lnka05@3: ", un, "9")
        ],
        vec![
            "a64-neg-link-ldp-pair",
            true,
            xav_a64_w6_framed(
                "xfn_lnka06",
                vec![vec![sym("ldp-off"), 9, 10, 29, 0], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_lnka06@6: ", un, "9")
        ],
        vec![
            "a64-neg-link-fp-load-d",
            true,
            xav_a64_w6_framed(
                "xfn_lnka07",
                vec![
                    vec![sym("ldr-d"), 0, 29, 0],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8]
                ]
            ),
            concat("xfn_lnka07@4: ", fp)
        ],
        vec![
            "a64-neg-link-fp-load-q",
            true,
            xav_a64_w6_framed(
                "xfn_lnka08",
                vec![
                    vec![sym("ldr-q"), 0, 29, 0],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8]
                ]
            ),
            concat("xfn_lnka08@4: ", fp)
        ],
        vec![
            "a64-neg-link-partial-w",
            true,
            xav_a64_w6_framed(
                "xfn_lnka09",
                vec![vec![sym("ldr-w"), 9, 29, 0], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_lnka09@6: ", un, "9")
        ],
        vec![
            "a64-neg-link-two-hop",
            true,
            xav_a64_w6_framed(
                "xfn_lnka10",
                vec![
                    vec![sym("ldr-x"), 9, 29, 0],
                    vec![sym("ldr-x"), 10, 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 10, 8]
                ]
            ),
            concat("xfn_lnka10@7: ", un, "10")
        ],
        vec![
            "a64-neg-link-copy",
            true,
            xav_a64_w6_framed(
                "xfn_lnka11",
                vec![
                    vec![sym("ldr-x"), 9, 29, 0],
                    vec![sym("mov-rr"), 10, 9],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 10, 8]
                ]
            ),
            concat("xfn_lnka11@7: ", un, "10")
        ],
        vec![
            "a64-neg-link-add",
            true,
            xav_a64_w6_framed(
                "xfn_lnka12",
                vec![
                    vec![sym("ldr-x"), 9, 29, 0],
                    vec![sym("add-i"), 10, 9, 8],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 10, 0]
                ]
            ),
            concat("xfn_lnka12@7: ", un, "10")
        ],
        vec![
            "a64-neg-link-escape-store",
            true,
            xav_a64_w6_framed("xfn_lnka13", vec![vec![sym("ldr-x"), 9, 29, 0], vec![sym("str-x"), 9, 31, 0]]),
            "xfn_lnka13@5: forbidden store escaping TC/frame/stack pointer to memory"
        ],
        vec![
            "a64-neg-link-misaligned",
            true,
            xav_a64_w6_framed(
                "xfn_lnka14",
                vec![vec![sym("ldur-x"), 9, 29, 4], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_lnka14@6: ", un, "9")
        ],
        vec![
            "a64-neg-link-unframed-sp-caller-word",
            true,
            xav_a64_dump(
                "xfn_lnka15",
                vec![
                    vec![sym("lbl"), "xfn_lnka15"],
                    vec![sym("ldr-x"), 9, 31, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8],
                    vec![sym("ret")]
                ]
            ),
            concat("xfn_lnka15@3: ", un, "9")
        ],
        vec![
            "a64-neg-link-catch-record-x29",
            true,
            xav_a64_w6_framed(
                "xfn_lnka16",
                vec![
                    vec![sym("ldr-x"), 9, 28, 208],
                    vec![sym("ldr-x"), 10, 9, 8],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 10, 8]
                ]
            ),
            concat("xfn_lnka16@7: ", un, "10")
        ],
        vec![
            "a64-neg-link-reg-offset-return",
            true,
            xav_a64_w6_framed(
                "xfn_lnka17",
                vec![vec![sym("movz"), 10, 0, 0], vec![sym("ldr-rx"), 0, 29, 10, 0]]
            ),
            concat("xfn_lnka17@8: ", rx)
        ],
        vec![
            "a64-neg-ret-saved-x29",
            true,
            xav_a64_dump(
                "xfn_lnka18",
                vec![
                    vec![sym("lbl"), "xfn_lnka18"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("ldr-x"), 0, 29, 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            concat("xfn_lnka18@6: ", rx)
        ],
        vec![
            "a64-neg-ret-x29",
            true,
            xav_a64_dump(
                "xfn_lnka19",
                vec![vec![sym("lbl"), "xfn_lnka19"], vec![sym("mov-rr"), 0, 29], vec![sym("ret")]]
            ),
            concat("xfn_lnka19@2: ", rx)
        ],
        vec![
            "a64-neg-ret-sp",
            true,
            xav_a64_dump(
                "xfn_lnka20",
                vec![vec![sym("lbl"), "xfn_lnka20"], vec![sym("mov-rr"), 0, 31], vec![sym("ret")]]
            ),
            concat("xfn_lnka20@2: ", rx)
        ],
        vec![
            "a64-neg-ret-tc",
            true,
            xav_a64_dump(
                "xfn_lnka21",
                vec![vec![sym("lbl"), "xfn_lnka21"], vec![sym("mov-rr"), 0, 28], vec![sym("ret")]]
            ),
            concat("xfn_lnka21@2: ", rx)
        ]
    ]
}

/// Frame-link positives (R141): the saved x30 and own stack words still load, a heap word still spills, a saved x29 only
/// compared with x29 stays harmless, and the compiled multi-value publication of the caller's frame pointer (a load of
/// the saved x29 stored as the multi-value marker [x28 + 224]) still verifies.
// local
fn xav_a64_frame_link_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-link-saved-x30-compare",
            true,
            xav_a64_w6_framed("xfn_lnkb01", vec![vec![sym("ldr-x"), 9, 29, 8], vec![sym("cmp-i"), 9, 0]])
        ],
        vec![
            "a64-pos-link-own-slot-reload",
            true,
            xav_a64_w6_framed(
                "xfn_lnkb02",
                vec![
                    vec![sym("movz"), 9, 7, 0],
                    vec![sym("str-x"), 9, 31, 0],
                    vec![sym("ldr-x"), 10, 31, 0],
                    vec![sym("mov-rr"), 0, 10]
                ]
            )
        ],
        vec![
            "a64-pos-link-heap-load-spill",
            true,
            xav_a64_w6_framed("xfn_lnkb03", vec![vec![sym("ldr-x"), 9, 0, 0], vec![sym("str-x"), 9, 31, 0]])
        ],
        vec![
            "a64-pos-link-saved-x29-compare",
            true,
            xav_a64_w6_framed("xfn_lnkb04", vec![vec![sym("ldr-x"), 9, 29, 0], vec![sym("cmp-r"), 9, 29]])
        ],
        vec![
            "a64-pos-link-mv-marker-caller-fp",
            true,
            xav_a64_w6_framed(
                "xfn_lnkb05",
                vec![
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("str-x"), 16, 28, 216],
                    vec![sym("ldr-x"), 16, 29, 0],
                    vec![sym("str-x"), 16, 28, 224]
                ]
            )
        ]
    ]
}

/// TC-link negatives (R141b): the multi-value marker [x28 + 224] holds the caller's frame pointer (any function may
/// publish its saved x29 there), so every reload of it, and of any other private TC word, is an unknown-offset pointer
/// or refused: an FP/SIMD load whose span leaves the plain-data TC ranges (single, pair, partial, through x28, a TC
/// pointer or a register offset, own x29, the TC base, the unwind record), an acquire or exclusive load through a TC
/// pointer, a register-offset load with x28, a TC pointer or an unknown-offset pointer as base or index, and GPR loads of
/// the xa-try / sandbox unwind record [344, 400) or of spans crossing a plain range's end.
// local
fn xav_a64_neg_tc_link_cases() -> Vec<Val> {
    let un = "store through unknown-offset frame/TC pointer x";
    let rx = "ret returns a frame/stack/TC pointer in x0";
    let es = "forbidden store escaping TC/frame/stack pointer to memory";
    let fp = "private thread-context word escapes into an FP/SIMD register";
    let pub_ = vec![vec![sym("ldr-x"), 16, 29, 0], vec![sym("str-x"), 16, 28, 224]];
    vec![
        vec![
            "a64-neg-tcl-fp-ldr-d-marker",
            true,
            xav_a64_w6_framed(
                "xfn_tcla01",
                append(
                    pub_,
                    vec![
                        vec![sym("ldr-d"), 0, 28, 224],
                        vec![sym("fmov-xd"), 9, 0],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tcla01@6: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-ldr-d-marker-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tcla02",
                append(pub_, vec![vec![sym("ldr-d"), 0, 28, 224], vec![sym("fmov-xd"), 0, 0]])
            ),
            concat("xfn_tcla02@6: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-ldp-d-span",
            true,
            xav_a64_w6_framed(
                "xfn_tcla03",
                append(
                    pub_,
                    vec![
                        vec![sym("ldp-d-off"), 0, 1, 28, 27],
                        vec![sym("fmov-xd"), 9, 1],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tcla03@6: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-ldur-q-span",
            true,
            xav_a64_w6_framed(
                "xfn_tcla04",
                append(
                    pub_,
                    vec![
                        vec![sym("ldur-q"), 0, 28, 216],
                        vec![sym("v-umov-d"), 9, 0, 1],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tcla04@6: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-ldur-s-halves",
            true,
            xav_a64_w6_framed(
                "xfn_tcla05",
                append(
                    pub_,
                    vec![
                        vec![sym("ldur-s"), 0, 28, 224],
                        vec![sym("ldur-s"), 1, 28, 228],
                        vec![sym("fmov-xs"), 9, 0],
                        vec![sym("fmov-xs"), 10, 1],
                        vec![sym("orr-r-lsl"), 0, 9, 10, 32]
                    ]
                )
            ),
            concat("xfn_tcla05@6: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-tc-alias",
            true,
            xav_a64_w6_framed(
                "xfn_tcla06",
                vec![
                    vec![sym("ldr-x"), 16, 29, 0],
                    vec![sym("add-i"), 11, 28, 224],
                    vec![sym("str-x"), 16, 11, 0],
                    vec![sym("ldr-d"), 0, 11, 0],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8]
                ]
            ),
            "xfn_tcla06@6: forbidden MV count/marker store through non-x28 TC copy [x28 + 224]"
        ],
        vec![
            "a64-neg-tcl-fp-tc-alias-load",
            true,
            xav_a64_w6_framed(
                "xfn_tcla06b",
                vec![
                    vec![sym("ldr-x"), 16, 29, 0],
                    vec![sym("str-x"), 16, 28, 224],
                    vec![sym("add-i"), 11, 28, 224],
                    vec![sym("ldr-d"), 0, 11, 0],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8]
                ]
            ),
            concat("xfn_tcla06b@7: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-own-x29",
            true,
            xav_a64_w6_framed(
                "xfn_tcla07",
                vec![
                    vec![sym("str-x"), 29, 28, 224],
                    vec![sym("ldr-d"), 0, 28, 224],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8]
                ]
            ),
            concat("xfn_tcla07@5: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-tc-base",
            true,
            xav_a64_w6_framed(
                "xfn_tcla08",
                vec![
                    vec![sym("ldr-d"), 0, 28, 0],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 0, 0],
                    vec![sym("str-x"), 0, 9, 208]
                ]
            ),
            concat("xfn_tcla08@4: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-ldp-q-span",
            true,
            xav_a64_w6_framed(
                "xfn_tcla09",
                append(
                    pub_,
                    vec![
                        vec![sym("ldp-q-off"), 0, 1, 28, 13],
                        vec![sym("fmov-xd"), 9, 1],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tcla09@6: ", fp)
        ],
        vec![
            "a64-neg-tcl-fp-unwind-record",
            true,
            xav_a64_w6_framed(
                "xfn_tcla10",
                vec![
                    vec![sym("ldr-d"), 0, 28, 344],
                    vec![sym("fmov-xd"), 9, 0],
                    vec![sym("movz"), 0, 4096, 0],
                    vec![sym("str-x"), 0, 9, 8]
                ]
            ),
            concat("xfn_tcla10@4: ", fp)
        ],
        vec![
            "a64-neg-tcl-ldar-marker",
            true,
            xav_a64_w6_framed(
                "xfn_tclb01",
                append(
                    pub_,
                    vec![
                        vec![sym("add-i"), 10, 28, 224],
                        vec![sym("ldar-x"), 9, 10],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tclb01@9: ", un, "9")
        ],
        vec![
            "a64-neg-tcl-ldaxr-marker",
            true,
            xav_a64_w6_framed(
                "xfn_tclb02",
                append(
                    pub_,
                    vec![
                        vec![sym("add-i"), 10, 28, 224],
                        vec![sym("ldaxr-x"), 9, 10],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tclb02@9: ", un, "9")
        ],
        vec![
            "a64-neg-tcl-ldar-w-halves",
            true,
            xav_a64_w6_framed(
                "xfn_tclb03",
                append(
                    pub_,
                    vec![
                        vec![sym("add-i"), 10, 28, 224],
                        vec![sym("ldar-w"), 9, 10],
                        vec![sym("add-i"), 11, 28, 228],
                        vec![sym("ldar-w"), 12, 11],
                        vec![sym("orr-r-lsl"), 9, 9, 12, 32],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 9, 8]
                    ]
                )
            ),
            concat("xfn_tclb03@12: ", un, "9")
        ],
        vec![
            "a64-neg-tcl-ldar-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclb04",
                append(pub_, vec![vec![sym("add-i"), 10, 28, 224], vec![sym("ldar-x"), 0, 10]])
            ),
            concat("xfn_tclb04@10: ", rx)
        ],
        vec![
            "a64-neg-tcl-ldar-tc-base",
            true,
            xav_a64_w6_framed(
                "xfn_tclb05",
                vec![vec![sym("ldar-x"), 9, 28], vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 9, 208]]
            ),
            concat("xfn_tclb05@6: ", un, "9")
        ],
        vec![
            "a64-neg-tcl-ldr-rx-base-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclc01",
                append(pub_, vec![vec![sym("movz"), 10, 224, 0], vec![sym("ldr-rx"), 0, 28, 10, 0]])
            ),
            concat("xfn_tclc01@10: ", rx)
        ],
        vec![
            "a64-neg-tcl-ldr-rx-index-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclc02",
                append(pub_, vec![vec![sym("movz"), 10, 224, 0], vec![sym("ldr-rx"), 0, 10, 28, 0]])
            ),
            concat("xfn_tclc02@10: ", rx)
        ],
        vec![
            "a64-neg-tcl-ldr-rx-heap-launder",
            true,
            xav_a64_w6_framed(
                "xfn_tclc03",
                append(
                    pub_,
                    vec![
                        vec![sym("movz"), 10, 224, 0],
                        vec![sym("ldr-rx"), 9, 28, 10, 0],
                        vec![sym("str-x"), 9, 0, 0],
                        vec![sym("ldr-x"), 11, 0, 0],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 11, 8]
                    ]
                )
            ),
            concat("xfn_tclc03@8: ", es)
        ],
        vec![
            "a64-neg-tcl-ldr-rd-heap-launder",
            true,
            xav_a64_w6_framed(
                "xfn_tclc04",
                append(
                    pub_,
                    vec![
                        vec![sym("movz"), 10, 224, 0],
                        vec![sym("ldr-rd"), 0, 28, 10, 0],
                        vec![sym("fmov-xd"), 9, 0],
                        vec![sym("str-x"), 9, 0, 0],
                        vec![sym("ldr-x"), 11, 0, 0],
                        vec![sym("movz"), 0, 4096, 0],
                        vec![sym("str-x"), 0, 11, 8]
                    ]
                )
            ),
            concat("xfn_tclc04@7: ", fp)
        ],
        vec![
            "a64-neg-tcl-ldr-rx-tc-alias-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclc05",
                append(
                    pub_,
                    vec![
                        vec![sym("add-i"), 11, 28, 200],
                        vec![sym("movz"), 10, 24, 0],
                        vec![sym("ldr-rx"), 0, 11, 10, 0]
                    ]
                )
            ),
            concat("xfn_tclc05@11: ", rx)
        ],
        vec![
            "a64-neg-tcl-ldr-rx-unk-index-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclc06",
                append(
                    pub_,
                    vec![
                        vec![sym("ldr-x"), 12, 28, 224],
                        vec![sym("movz"), 10, 0, 0],
                        vec![sym("ldr-rx"), 0, 10, 12, 0]
                    ]
                )
            ),
            concat("xfn_tclc06@11: ", rx)
        ],
        vec![
            "a64-neg-tcl-unwind-host-x29",
            true,
            xav_a64_w6_framed(
                "xfn_tcld01",
                vec![vec![sym("ldr-x"), 9, 28, 344], vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 9, 8]]
            ),
            concat("xfn_tcld01@6: ", un, "9")
        ],
        vec![
            "a64-neg-tcl-unwind-host-sp-ret",
            true,
            xav_a64_w6_framed("xfn_tcld02", vec![vec![sym("ldr-x"), 0, 28, 352]]),
            concat("xfn_tcld02@7: ", rx)
        ],
        vec![
            "a64-neg-tcl-span-crosses-344",
            true,
            xav_a64_w6_framed(
                "xfn_tcld03",
                vec![vec![sym("add-i"), 11, 28, 320], vec![sym("ldur-x"), 9, 11, 20], vec![sym("str-x"), 9, 0, 0]]
            ),
            concat("xfn_tcld03@6: ", es)
        ],
        vec![
            "a64-neg-tcl-span-crosses-8704",
            true,
            xav_a64_w6_framed(
                "xfn_tcld04",
                vec![
                    vec![sym("add-i"), 11, 28, 4095],
                    vec![sym("add-i"), 11, 11, 4095],
                    vec![sym("add-i"), 11, 11, 510],
                    vec![sym("ldur-x"), 9, 11, 0],
                    vec![sym("str-x"), 9, 0, 0]
                ]
            ),
            concat("xfn_tcld04@8: ", es)
        ]
    ]
}

/// TC-link positives (R141b): plain-data TC words still load into GPR and FP/SIMD registers (single, pair, partial and
/// acquire loads, spans ending exactly at a range's end) and spill to the heap, and a GPR reload of the multi-value
/// marker may still be compared.
// local
fn xav_a64_tc_link_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-tcl-fp-plain",
            true,
            xav_a64_w6_framed(
                "xfn_tclp01",
                vec![
                    vec![sym("ldr-d"), 0, 28, 232],
                    vec![sym("ldr-q"), 1, 28, 512],
                    vec![sym("ldp-d-off"), 2, 3, 28, 29],
                    vec![sym("ldur-s"), 4, 28, 216],
                    vec![sym("ldr-d"), 5, 28, 328],
                    vec![sym("ldp-q-off"), 6, 7, 28, 33]
                ]
            )
        ],
        vec![
            "a64-pos-tcl-acquire-plain",
            true,
            xav_a64_w6_framed(
                "xfn_tclp02",
                vec![
                    vec![sym("add-i"), 10, 28, 232],
                    vec![sym("ldar-x"), 9, 10],
                    vec![sym("str-x"), 9, 0, 0],
                    vec![sym("add-i"), 11, 28, 512],
                    vec![sym("ldaxr-w"), 12, 11],
                    vec![sym("str-x"), 12, 0, 8]
                ]
            )
        ],
        vec![
            "a64-pos-tcl-gpr-plain",
            true,
            xav_a64_w6_framed(
                "xfn_tclp03",
                vec![
                    vec![sym("ldr-x"), 9, 28, 216],
                    vec![sym("str-x"), 9, 0, 0],
                    vec![sym("ldr-x"), 10, 28, 336],
                    vec![sym("str-x"), 10, 0, 8],
                    vec![sym("ldr-x"), 11, 28, 320],
                    vec![sym("str-x"), 11, 0, 16],
                    vec![sym("add-i12"), 13, 28, 15],
                    vec![sym("ldr-x"), 12, 13, 4056],
                    vec![sym("str-x"), 12, 0, 24]
                ]
            )
        ],
        vec![
            "a64-pos-tcl-span-edges",
            true,
            xav_a64_w6_framed(
                "xfn_tclp04",
                vec![
                    vec![sym("ldr-x"), 9, 28, 256],
                    vec![sym("str-x"), 9, 0, 0],
                    vec![sym("ldr-x"), 10, 28, 8696],
                    vec![sym("str-x"), 10, 0, 8],
                    vec![sym("ldr-x"), 11, 28, 496],
                    vec![sym("str-x"), 11, 0, 16],
                    vec![sym("ldr-x"), 12, 28, 168],
                    vec![sym("str-x"), 12, 0, 24]
                ]
            )
        ],
        vec![
            "a64-pos-tcl-marker-compare",
            true,
            xav_a64_w6_framed("xfn_tclp05", vec![vec![sym("ldr-x"), 16, 28, 224], vec![sym("cmp-r"), 16, 29]])
        ]
    ]
}

/// Negatives (R141c): an `adr-lbl` result holds a symbolic code-address marker, never a byte offset, so adding one
/// label address to x28, x29, sp or an exact stack pointer and subtracting another (both markers cancel in the verifier,
/// not at run time) yields an unknown-offset pointer; and a catch handler starts with x9 (the popped record), x19..x25
/// and every x8..x27 that held a frame, TC or catch pointer before the throw as unknown-offset pointers, and x16 (the
/// handler address) static-address tainted.
// local
fn xav_a64_neg_r141c_cases() -> Vec<Val> {
    let un = "store through unknown-offset frame/TC pointer x";
    let rx = "ret returns a frame/stack/TC pointer in x0";
    let es = "forbidden store escaping TC/frame/stack pointer to memory";
    let pub_ = vec![vec![sym("ldr-x"), 16, 29, 0], vec![sym("str-x"), 16, 28, 224]];
    let lb = vec![
        vec![sym("lbl"), ".L1"],
        vec![sym("nop")],
        vec![sym("nop")],
        vec![sym("lbl"), ".L2"],
        vec![sym("adr-lbl"), 11, ".L1"],
        vec![sym("adr-lbl"), 12, ".L2"]
    ];
    let ld = vec![
        vec![sym("str-x"), 9, 0, 0],
        vec![sym("ldr-x"), 11, 0, 0],
        vec![sym("movz"), 0, 4096, 0],
        vec![sym("str-x"), 0, 11, 8]
    ];
    vec![
        vec![
            "a64-neg-r141c-lbl-tc-marker-ret",
            true,
            xav_a64_w6_framed(
                "xfn_r141c01",
                append(
                    pub_,
                    append(
                        lb,
                        vec![vec![sym("add-r"), 10, 28, 11], vec![sym("sub-r"), 10, 10, 12], vec![sym("ldr-x"), 0, 10, 232]]
                    )
                )
            ),
            concat("xfn_r141c01@17: ", rx)
        ],
        vec![
            "a64-neg-r141c-lbl-tc-marker-launder",
            true,
            xav_a64_w6_framed(
                "xfn_r141c02",
                append(
                    pub_,
                    append(
                        lb,
                        append(
                            vec![vec![sym("add-r"), 10, 28, 11], vec![sym("sub-r"), 10, 10, 12], vec![sym("ldr-x"), 9, 10, 232]],
                            ld
                        )
                    )
                )
            ),
            concat("xfn_r141c02@15: ", es)
        ],
        vec![
            "a64-neg-r141c-lbl-tc-marker-fp",
            true,
            xav_a64_w6_framed(
                "xfn_r141c03",
                append(
                    pub_,
                    append(
                        lb,
                        vec![
                            vec![sym("add-r"), 10, 28, 11],
                            vec![sym("sub-r"), 10, 10, 12],
                            vec![sym("ldr-d"), 0, 10, 232],
                            vec![sym("fmov-xd"), 0, 0]
                        ]
                    )
                )
            ),
            "xfn_r141c03@14: saved frame link escapes into an FP/SIMD register"
        ],
        vec![
            "a64-neg-r141c-lbl-x29-link",
            true,
            xav_a64_w6_framed(
                "xfn_r141c04",
                append(
                    lb,
                    append(
                        vec![vec![sym("add-r"), 10, 29, 12], vec![sym("sub-r"), 10, 10, 11], vec![sym("ldur-x"), 9, 10, -8]],
                        ld
                    )
                )
            ),
            concat("xfn_r141c04@13: ", es)
        ],
        vec![
            "a64-neg-r141c-lbl-unwind-record",
            true,
            xav_a64_w6_framed(
                "xfn_r141c05",
                append(
                    lb,
                    append(
                        vec![vec![sym("add-r"), 10, 28, 12], vec![sym("sub-r"), 10, 10, 11], vec![sym("ldr-x"), 9, 10, 336]],
                        ld
                    )
                )
            ),
            concat("xfn_r141c05@13: ", es)
        ],
        vec![
            "a64-neg-r141c-lbl-fn-entry",
            true,
            xav_a64_dump2(
                "xfn_r141c06",
                vec![
                    vec![sym("lbl"), "xfn_r141c06"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("ldr-x"), 16, 29, 0],
                    vec![sym("str-x"), 16, 28, 224],
                    vec![sym("adr-lbl"), 11, "xfn_w6sib"],
                    vec![sym("adr-lbl"), 12, "xfn_r141c06"],
                    vec![sym("add-r"), 10, 28, 11],
                    vec![sym("sub-r"), 10, 10, 12],
                    vec![sym("ldr-x"), 0, 10, 232],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            concat("xfn_r141c06@11: ", rx)
        ],
        vec![
            "a64-neg-r141c-lbl-sp-ext",
            true,
            xav_a64_dump(
                "xfn_r141c07",
                cons(
                    vec![sym("lbl"), "xfn_r141c07"],
                    cons(
                        vec![sym("sub-i"), 31, 31, 16],
                        append(
                            lb,
                            vec![
                                vec![sym("add-ext"), 10, 31, 12],
                                vec![sym("sub-ext"), 10, 10, 11],
                                vec![sym("ldr-x"), 0, 10, 8],
                                vec![sym("add-i"), 31, 31, 16],
                                vec![sym("ret")]
                            ]
                        )
                    )
                )
            ),
            concat("xfn_r141c07@12: ", rx)
        ],
        vec![
            "a64-neg-r141c-catch-x19-link",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c08",
                vec![vec![sym("ldr-x"), 19, 29, 0], vec![sym("b"), "rt_prim_oob"]],
                vec![vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 19, 8]]
            ),
            concat("xfn_r141c08@38: ", un, "19")
        ],
        vec![
            "a64-neg-r141c-catch-x20-tc",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c09",
                vec![vec![sym("mov-rr"), 20, 28], vec![sym("b"), "rt_prim_oob"]],
                vec![vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 20, 496]]
            ),
            concat("xfn_r141c09@38: ", un, "20")
        ],
        vec![
            "a64-neg-r141c-catch-x19-ret",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c10",
                vec![vec![sym("ldr-x"), 19, 29, 0], vec![sym("bl"), "rt_b_car"], vec![sym("ldur-x"), 19, 29, -16]],
                vec![vec![sym("mov-rr"), 0, 19]]
            ),
            concat("xfn_r141c10@50: ", rx)
        ],
        vec![
            "a64-neg-r141c-catch-x9-record",
            true,
            xav_a64_r141c_x9_catch("xfn_r141c11", vec![vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 9, 24]]),
            concat("xfn_r141c11@38: ", un, "9")
        ],
        vec![
            "a64-neg-r141c-catch-x22-thrower",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c16",
                vec![vec![sym("bl"), "rt_b_car"]],
                vec![vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 22, 0]]
            ),
            concat("xfn_r141c16@37: ", un, "22")
        ],
        vec![
            "a64-neg-r141c-catch-x10-scratch",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c12",
                vec![vec![sym("ldr-x"), 10, 29, 0], vec![sym("bl"), "rt_b_car"]],
                vec![vec![sym("movz"), 0, 4096, 0], vec![sym("str-x"), 0, 10, 8]]
            ),
            concat("xfn_r141c12@38: ", un, "10")
        ],
        vec![
            "a64-neg-r141c-catch-x11-trap",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c13",
                vec![vec![sym("add-i"), 11, 29, 0], vec![sym("cbz"), 4, "rt_prim_oob"]],
                vec![vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 11, 8]]
            ),
            concat("xfn_r141c13@38: ", un, "11")
        ],
        vec![
            "a64-neg-r141c-catch-x21-stack",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c14",
                vec![vec![sym("add-i"), 21, 31, 0], vec![sym("bl"), "rt_b_car"], vec![sym("ldur-x"), 21, 29, -32]],
                vec![vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 21, 0]]
            ),
            concat("xfn_r141c14@39: ", un, "21")
        ],
        vec![
            "a64-neg-r141c-catch-x16-label",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c15",
                vec![vec![sym("bl"), "rt_b_car"]],
                vec![vec![sym("movz"), 0, 0, 0], vec![sym("str-x"), 0, 16, 0]]
            ),
            "xfn_r141c15@37: forbidden store through static code/data label address x16"
        ]
    ]
}

/// Build `xav-a64-w6-catch-fn` around the protected call `bl rt_b_car` with an x9 write ahead of the prologue, so a
/// handler that reads x9 does not make the function an entry reader of a closure environment.
// local
fn xav_a64_r141c_x9_catch(fname: String, hnd: Vec<Val>) -> Vec<Val> {
    let is = nth(4, head(nth(4, xav_a64_w6_catch_fn(fname, vec![vec![sym("bl"), "rt_b_car"]], hnd))));
    xav_a64_dump(fname, cons(head(is), cons(vec![sym("movz"), 9, 0, 0], tail(is))))
}

/// Positives (R141c): non-negative constants still give exact TC and frame offsets, and a handler may use the delivered
/// x0 and rewrite x9 and the callee-saved registers while pre-throw pointers it never reads stay unused.
// local
fn xav_a64_r141c_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-r141c-const-offsets",
            true,
            xav_a64_w6_framed(
                "xfn_r141cp1",
                vec![
                    vec![sym("movz"), 11, 232, 0],
                    vec![sym("add-r"), 10, 28, 11],
                    vec![sym("ldr-x"), 0, 10, 0],
                    vec![sym("movz"), 11, 16, 0],
                    vec![sym("add-r"), 10, 31, 11],
                    vec![sym("str-x"), 0, 10, 0],
                    vec![sym("movz"), 11, 8, 0],
                    vec![sym("sub-r"), 10, 29, 11],
                    vec![sym("str-x"), 0, 10, 0]
                ]
            )
        ],
        vec![
            "a64-pos-r141c-catch-handler",
            true,
            xav_a64_r141c_x9_catch("xfn_r141cp2", vec![
                vec![sym("mov-rr"), 3, 0],
                vec![sym("movz"), 9, 1, 0],
                vec![sym("movz"), 19, 0, 0],
                vec![sym("orr-r"), 0, 19, 9],
                vec![sym("str-x"), 3, 31, 0]
            ])
        ],
        vec![
            "a64-pos-r141c-catch-unused-ptrs",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141cp3",
                vec![
                    vec![sym("ldr-x"), 1, 29, 0],
                    vec![sym("add-i"), 11, 29, 0],
                    vec![sym("mov-rr"), 12, 28],
                    vec![sym("bl"), "rt_b_car"]
                ],
                vec![vec![sym("mov-rr"), 3, 0]]
            )
        ],
        vec![
            "a64-pos-r141c-catch-mv-receive",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141cp4",
                vec![vec![sym("bl"), "rt_b_car"]],
                vec![
                    vec![sym("ldp-off"), 17, 16, 28, 27],
                    vec![sym("cmp-r"), 16, 29],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("ccmp-i"), 17, 1, 4, "eq"],
                    vec![sym("csel"), 1, 1, 16, "gt"],
                    vec![sym("ccmp-i"), 17, 2, 4, "gt"],
                    vec![sym("csel"), 2, 2, 16, "gt"],
                    vec![sym("str-x"), 31, 28, 224],
                    vec![sym("stp-off"), 1, 2, 0, 0]
                ]
            )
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
        al_truthy(&(xav_file_exists_p("lib/json_scan.aln"))) &&
        al_truthy(&(xav_file_exists_p("lib/json.aln"))) &&
        al_truthy(&(xav_file_exists_p("lib/str.aln"))) &&
        al_truthy(&(xav_file_exists_p("lib/os_sys.aln"))) &&
        al_truthy(&(xav_file_exists_p("lib/os_vfs.aln"))))) {
        (None, 0, 0, None, "missing real AArch64 self-test source file")
    } else {
        let os_src = bytes_concat(
            vec![
                read_file("lib/json_scan.aln"),
                "\n",
                read_file("lib/json.aln"),
                "\n",
                read_file("lib/str.aln"),
                "\n",
                read_file("lib/os_sys.aln"),
                "\n",
                read_file("lib/os_vfs.aln"),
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

/// AArch64 negative cases refusing the x86-64-only raw-pointer vector scratch helpers (direct `bl` and `adr-lbl`).
// local
fn xav_a64_neg_vscr_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-vscr-fma-v2f64",
            true,
            xav_a64_w6_framed(
                "xfn_a64vscr1",
                vec![vec![sym("add-i"), 0, 29, 0], vec![sym("bl"), "rt_fma_soft_v2f64"], vec![sym("movz"), 0, 7, 0]]
            ),
            "x86-64-only scratch helper on AArch64: rt_fma_soft_v2f64"
        ],
        vec![
            "a64-neg-vscr-fma-v4f32",
            true,
            xav_a64_w6_framed(
                "xfn_a64vscr2",
                vec![vec![sym("add-i"), 0, 29, 0], vec![sym("bl"), "rt_fma_soft_v4f32"], vec![sym("movz"), 0, 7, 0]]
            ),
            "x86-64-only scratch helper on AArch64: rt_fma_soft_v4f32"
        ],
        vec![
            "a64-neg-vscr-f16-narrow",
            true,
            xav_a64_w6_framed(
                "xfn_a64vscr3",
                vec![vec![sym("mov-rr"), 0, 28], vec![sym("bl"), "rt_f16_narrow_v"], vec![sym("movz"), 0, 7, 0]]
            ),
            "x86-64-only scratch helper on AArch64: rt_f16_narrow_v"
        ],
        vec![
            "a64-neg-vscr-f16-widen",
            true,
            xav_a64_w6_framed(
                "xfn_a64vscr4",
                vec![
                    vec![sym("add-i"), 0, 29, 0],
                    vec![sym("movz"), 1, 999, 0],
                    vec![sym("bl"), "rt_f16_widen_v"],
                    vec![sym("movz"), 0, 7, 0]
                ]
            ),
            "x86-64-only scratch helper on AArch64: rt_f16_widen_v"
        ],
        vec![
            "a64-neg-vscr-adr-lbl",
            true,
            xav_a64_w6_framed(
                "xfn_a64vscr5",
                vec![vec![sym("adr-lbl"), 10, "rt_fma_soft_v2f64"], vec![sym("movz"), 0, 7, 0]]
            ),
            "forbidden adr-lbl of runtime data or internal label: rt_fma_soft_v2f64"
        ],
        vec![
            "a64-neg-x64-wr-slow",
            true,
            xav_a64_w6_framed(
                "xfn_a64wrs1",
                vec![vec![sym("bl"), "rt_x64_wr_slow"], vec![sym("movz"), 0, 7, 0]]
            ),
            "x86-64-only helper on AArch64: rt_x64_wr_slow"
        ],
        vec![
            "a64-neg-x64-wr-slow-adr-lbl",
            true,
            xav_a64_w6_framed(
                "xfn_a64wrs2",
                vec![vec![sym("adr-lbl"), 10, "rt_x64_wr_slow"], vec![sym("movz"), 0, 7, 0]]
            ),
            "forbidden adr-lbl of runtime data or internal label: rt_x64_wr_slow"
        ]
    ]
}

/// Synthetic AArch64 CT-verifier SIMD taint cases: secret in vn (pos 3) or vm (pos 4) must taint public vd (pos 2)
/// through v-smin/v-smax/v-sub/v-and and trip the cbz sink, and v-fsub must reject a secret operand as an FP sink.
// local
fn xav_a64_ct_simd_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-ct-v-smin-vn",
            "xfn_ct_smin1",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_smin1"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-smin"), sym("s4"), 3, 1, 2],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-smin-vm",
            "xfn_ct_smin2",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_smin2"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-smin"), sym("s4"), 3, 2, 1],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-smax-vn",
            "xfn_ct_smax1",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_smax1"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-smax"), sym("s4"), 3, 1, 2],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-smax-vm",
            "xfn_ct_smax2",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_smax2"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-smax"), sym("s4"), 3, 2, 1],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-sub-vn",
            "xfn_ct_sub1",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_sub1"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-sub"), sym("s4"), 3, 1, 2],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-sub-vm",
            "xfn_ct_sub2",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_sub2"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-sub"), sym("s4"), 3, 2, 1],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-and-vn",
            "xfn_ct_and1",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_and1"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-and"), sym("b16"), 3, 1, 2],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-and-vm",
            "xfn_ct_and2",
            "secret",
            vec![
                vec![sym("lbl"), "xfn_ct_and2"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-and"), sym("b16"), 3, 2, 1],
                vec![sym("fmov-xd"), 2, 3],
                vec![sym("cbz"), 2, ".L1"],
                vec![sym("lbl"), ".L1"],
                vec![sym("ret")]
            ]
        ],
        vec![
            "a64-ct-v-fsub-fp-sink",
            "xfn_ct_fsub1",
            "floating-point MIR opcode v-fsub",
            vec![
                vec![sym("lbl"), "xfn_ct_fsub1"],
                vec![sym("fmov-dx"), 1, 0],
                vec![sym("v-movi0"), 2],
                vec![sym("v-movi0"), 3],
                vec![sym("v-fsub"), sym("s4"), 3, 1, 2],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Run every AArch64 CT SIMD taint case via `xcb-check-mir`, asserting each rejects with its expected violation substring.
// local
fn xav_a64_run_ct_simd_loop(cases: Vec<Val>, rt_a: Vec<Val>, cnt: i64) -> (bool, i64, Option<String>) {
    if cases.is_none() {
        (true, cnt, None)
    } else {
        let c = head(cases);
        let nm = nth(0, c);
        let lbl = nth(1, c);
        let want = nth(2, c);
        let insts = nth(3, c);
        let mir = vec![vec![lbl, 0, 0, true, insts]];
        let (ok, msg, viols) = xcb_check_mir(None, mir, lbl, vec![0], HashMap::new(), None, rt_a, "a64");
        let joined = bytes_concat(
            xav_list_fold(
                (|acc: Vec<Val>, v| -> Vec<Val> {
                    cons(v.to_string(), cons(" ", acc))
                }),
                None,
                viols
            )
        );
        if al_truthy(&(ok)) {
            (None, cnt, concat("A64 CT SIMD negative unexpectedly passed: ", nm))
        } else if (!(al_truthy(&(xav_str_contains_p(joined, want))))) {
            (None, cnt, concat("A64 CT SIMD wrong reason: ", nm, " (want \"", want, "\", got \"", joined, "\" / ", msg, ")"))
        } else {
            xav_a64_run_ct_simd_loop(tail(cases), rt_a, al_wrap((cnt + 1)))
        }
    }
}

/// Positive A64-W2 D4a fixtures: fixed-op TTBR0_EL1, TLBI ASIDE1IS/VAE1IS, DAIFSet/Clr #2, SGI, CNTVCT in non-strict mode.
// local
fn xav_a64_w2_d4a_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-d4a-ttbr0",
            None,
            xav_a64_dump(
                "xfn_a64w2p1",
                vec![
                    vec![sym("lbl"), "xfn_a64w2p1"],
                    vec![sym("mrs-sysreg"), 1, 16640],
                    vec![sym("msr-sysreg"), 0, 16640],
                    vec![sym("isb")],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-d4a-tlbi-asid",
            None,
            xav_a64_dump(
                "xfn_a64w2p2",
                vec![
                    vec![sym("lbl"), "xfn_a64w2p2"],
                    vec![sym("dsb-ishst")],
                    vec![sym("tlbi-aside1is"), 0],
                    vec![sym("dsb-ish")],
                    vec![sym("isb")],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-d4a-tlbi-va",
            None,
            xav_a64_dump(
                "xfn_a64w2p3",
                vec![
                    vec![sym("lbl"), "xfn_a64w2p3"],
                    vec![sym("dsb-ishst")],
                    vec![sym("tlbi-vae1is"), 0],
                    vec![sym("dsb-ish")],
                    vec![sym("isb")],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-d4a-daif-irq",
            None,
            xav_a64_dump(
                "xfn_a64w2p4",
                vec![
                    vec![sym("lbl"), "xfn_a64w2p4"],
                    vec![sym("msr-daifset"), 2],
                    vec![sym("msr-daifclr"), 2],
                    vec![sym("ret")]
                ]
            )
        ],
        vec![
            "a64-pos-d4a-sgi-cntvct",
            None,
            xav_a64_dump(
                "xfn_a64w2p5",
                vec![
                    vec![sym("lbl"), "xfn_a64w2p5"],
                    vec![sym("mrs-sysreg"), 0, 24322],
                    vec![sym("dsb-ishst")],
                    vec![sym("msr-sysreg"), 1, 18013],
                    vec![sym("isb")],
                    vec![sym("ret")]
                ]
            )
        ]
    ]
}

/// Negative A64-W2 D4a fixtures: operand/allowlist checks in non-strict mode and strict rejection (reachable + dead).
// local
fn xav_a64_w2_d4a_neg_cases() -> Vec<Val> {
    let sp = "forbidden privileged/system instruction under --strict-unpriv: ";
    vec![
        vec![
            "a64-neg-d4a-strict-tlbi-asid",
            true,
            xav_a64_dump(
                "xfn_a64w2n1",
                vec![vec![sym("lbl"), "xfn_a64w2n1"], vec![sym("tlbi-aside1is"), 0], vec![sym("ret")]]
            ),
            concat("xfn_a64w2n1@1: ", sp, "tlbi-aside1is")
        ],
        vec![
            "a64-neg-d4a-strict-tlbi-va",
            true,
            xav_a64_dump(
                "xfn_a64w2n2",
                vec![vec![sym("lbl"), "xfn_a64w2n2"], vec![sym("tlbi-vae1is"), 0], vec![sym("ret")]]
            ),
            concat("xfn_a64w2n2@1: ", sp, "tlbi-vae1is")
        ],
        vec![
            "a64-neg-d4a-strict-daifset",
            true,
            xav_a64_dump(
                "xfn_a64w2n3",
                vec![vec![sym("lbl"), "xfn_a64w2n3"], vec![sym("msr-daifset"), 2], vec![sym("ret")]]
            ),
            concat("xfn_a64w2n3@1: ", sp, "msr-daifset")
        ],
        vec![
            "a64-neg-d4a-strict-daifclr",
            true,
            xav_a64_dump(
                "xfn_a64w2n4",
                vec![vec![sym("lbl"), "xfn_a64w2n4"], vec![sym("msr-daifclr"), 2], vec![sym("ret")]]
            ),
            concat("xfn_a64w2n4@1: ", sp, "msr-daifclr")
        ],
        vec![
            "a64-neg-d4a-strict-dead-tlbi",
            true,
            xav_a64_dump(
                "xfn_a64w2n5",
                vec![
                    vec![sym("lbl"), "xfn_a64w2n5"],
                    vec![sym("movz"), 0, 1, 0],
                    vec![sym("ret")],
                    vec![sym("tlbi-aside1is"), 0]
                ]
            ),
            concat("xfn_a64w2n5@3: ", sp, "tlbi-aside1is")
        ],
        vec![
            "a64-neg-d4a-strict-dead-daif",
            true,
            xav_a64_dump(
                "xfn_a64w2n6",
                vec![
                    vec![sym("lbl"), "xfn_a64w2n6"],
                    vec![sym("movz"), 0, 1, 0],
                    vec![sym("ret")],
                    vec![sym("msr-daifclr"), 2]
                ]
            ),
            concat("xfn_a64w2n6@3: ", sp, "msr-daifclr")
        ],
        vec![
            "a64-neg-d4a-strict-ttbr0",
            true,
            xav_a64_dump(
                "xfn_a64w2n7",
                vec![vec![sym("lbl"), "xfn_a64w2n7"], vec![sym("msr-sysreg"), 0, 16640], vec![sym("ret")]]
            ),
            concat("xfn_a64w2n7@1: ", sp, "msr-sysreg")
        ],
        vec![
            "a64-neg-d4a-tlbi-asid-x28",
            None,
            xav_a64_dump(
                "xfn_a64w2n8",
                vec![vec![sym("lbl"), "xfn_a64w2n8"], vec![sym("tlbi-aside1is"), 28], vec![sym("ret")]]
            ),
            "forbidden tlbi-aside1is from x28"
        ],
        vec![
            "a64-neg-d4a-tlbi-asid-badreg",
            None,
            xav_a64_dump(
                "xfn_a64w2n9",
                vec![vec![sym("lbl"), "xfn_a64w2n9"], vec![sym("tlbi-aside1is"), 31], vec![sym("ret")]]
            ),
            "invalid tlbi-aside1is register operand"
        ],
        vec![
            "a64-neg-d4a-tlbi-va-x28",
            None,
            xav_a64_dump(
                "xfn_a64w2n10",
                vec![vec![sym("lbl"), "xfn_a64w2n10"], vec![sym("tlbi-vae1is"), 28], vec![sym("ret")]]
            ),
            "forbidden tlbi-vae1is from x28"
        ],
        vec![
            "a64-neg-d4a-daifset-imm15",
            None,
            xav_a64_dump(
                "xfn_a64w2n11",
                vec![vec![sym("lbl"), "xfn_a64w2n11"], vec![sym("msr-daifset"), 15], vec![sym("ret")]]
            ),
            "disallowed msr-daifset immediate (only #2 IRQ mask allowed): 15"
        ],
        vec![
            "a64-neg-d4a-daifclr-imm0",
            None,
            xav_a64_dump(
                "xfn_a64w2n12",
                vec![vec![sym("lbl"), "xfn_a64w2n12"], vec![sym("msr-daifclr"), 0], vec![sym("ret")]]
            ),
            "disallowed msr-daifclr immediate (only #2 IRQ mask allowed): 0"
        ],
        vec![
            "a64-neg-d4a-daifset-oob",
            None,
            xav_a64_dump(
                "xfn_a64w2n13",
                vec![vec![sym("lbl"), "xfn_a64w2n13"], vec![sym("msr-daifset"), 16], vec![sym("ret")]]
            ),
            "invalid msr-daifset immediate"
        ],
        vec![
            "a64-neg-d4a-ttbr0-x28",
            None,
            xav_a64_dump(
                "xfn_a64w2n14",
                vec![vec![sym("lbl"), "xfn_a64w2n14"], vec![sym("msr-sysreg"), 28, 16640], vec![sym("ret")]]
            ),
            "forbidden msr-sysreg from x28"
        ],
        vec![
            "a64-neg-d4a-tlbi-asid-tc-derived",
            None,
            xav_a64_dump(
                "xfn_a64w2n15",
                vec![
                    vec![sym("lbl"), "xfn_a64w2n15"],
                    vec![sym("mov-rr"), 0, 28],
                    vec![sym("tlbi-aside1is"), 0],
                    vec![sym("ret")]
                ]
            ),
            "forbidden tlbi-aside1is from TC/unknown pointer x0"
        ],
        vec![
            "a64-neg-d4a-tlbi-va-tc-derived",
            None,
            xav_a64_dump(
                "xfn_a64w2n16",
                vec![
                    vec![sym("lbl"), "xfn_a64w2n16"],
                    vec![sym("add-i"), 0, 28, 16],
                    vec![sym("tlbi-vae1is"), 0],
                    vec![sym("ret")]
                ]
            ),
            "forbidden tlbi-vae1is from TC/unknown pointer x0"
        ],
        vec![
            "a64-neg-d4a-ttbr0-tc-derived",
            None,
            xav_a64_dump(
                "xfn_a64w2n17",
                vec![
                    vec![sym("lbl"), "xfn_a64w2n17"],
                    vec![sym("mov-rr"), 0, 28],
                    vec![sym("msr-sysreg"), 0, 16640],
                    vec![sym("ret")]
                ]
            ),
            "forbidden msr-sysreg from TC/unknown pointer x0"
        ],
        vec![
            "a64-neg-d4a-ttbr0-unk-derived",
            None,
            xav_a64_dump(
                "xfn_a64w2n18",
                vec![
                    vec![sym("lbl"), "xfn_a64w2n18"],
                    vec![sym("add-r"), 0, 28, 1],
                    vec![sym("msr-sysreg"), 0, 16640],
                    vec![sym("ret")]
                ]
            ),
            "forbidden msr-sysreg from TC/unknown pointer x0"
        ]
    ]
}

/// Positive R181b fixtures: valid 32-bit unsigned division `udiv32` accepted under both Tier A and `--strict-unpriv`.
// local
fn xav_a64_r181b_pos_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-pos-r181b-udiv32",
            true,
            xav_a64_dump(
                "xfn_r181bp1",
                vec![
                    vec![sym("lbl"), "xfn_r181bp1"],
                    vec![sym("movz"), 1, 7, 0],
                    vec![sym("udiv32"), 0, 0, 1],
                    vec![sym("ret")]
                ]
            )
        ]
    ]
}

/// Negative R181b fixtures: unreachable dead-block D4a privileged ops rejected under `--strict-unpriv` (single and
/// multi-function dumps) and `udiv32` operand, reserved-reg, pointer-taint, static-label-taint, and closure-eligibility checks.
// local
fn xav_a64_neg_r181b_cases() -> Vec<Val> {
    let sp = "forbidden privileged/system instruction under --strict-unpriv: ";
    vec![
        vec![
            "a64-neg-r181b-dead-hvc",
            true,
            xav_a64_dump(
                "xfn_r181b01",
                vec![
                    vec![sym("lbl"), "xfn_r181b01"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("hvc"), 0]
                ]
            ),
            concat("xfn_r181b01@3: ", sp, "hvc")
        ],
        vec![
            "a64-neg-r181b-dead-smc",
            true,
            xav_a64_dump(
                "xfn_r181b02",
                vec![
                    vec![sym("lbl"), "xfn_r181b02"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("smc"), 0]
                ]
            ),
            concat("xfn_r181b02@3: ", sp, "smc")
        ],
        vec![
            "a64-neg-r181b-dead-wfi",
            true,
            xav_a64_dump(
                "xfn_r181b03",
                vec![
                    vec![sym("lbl"), "xfn_r181b03"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("wfi")]
                ]
            ),
            concat("xfn_r181b03@3: ", sp, "wfi")
        ],
        vec![
            "a64-neg-r181b-dead-mrs",
            true,
            xav_a64_dump(
                "xfn_r181b04",
                vec![
                    vec![sym("lbl"), "xfn_r181b04"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("mrs-sysreg"), 0, 24322]
                ]
            ),
            concat("xfn_r181b04@3: ", sp, "mrs-sysreg")
        ],
        vec![
            "a64-neg-r181b-dead-msr",
            true,
            xav_a64_dump(
                "xfn_r181b05",
                vec![
                    vec![sym("lbl"), "xfn_r181b05"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("msr-sysreg"), 0, 24345]
                ]
            ),
            concat("xfn_r181b05@3: ", sp, "msr-sysreg")
        ],
        vec![
            "a64-neg-r181b-dead-dc-cvac",
            true,
            xav_a64_dump(
                "xfn_r181b06",
                vec![
                    vec![sym("lbl"), "xfn_r181b06"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("dc-cvac"), 0]
                ]
            ),
            concat("xfn_r181b06@3: ", sp, "dc-cvac")
        ],
        vec![
            "a64-neg-r181b-dead-dc-civac",
            true,
            xav_a64_dump(
                "xfn_r181b07",
                vec![
                    vec![sym("lbl"), "xfn_r181b07"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("dc-civac"), 0]
                ]
            ),
            concat("xfn_r181b07@3: ", sp, "dc-civac")
        ],
        vec![
            "a64-neg-r181b-dead-dc-ivac",
            true,
            xav_a64_dump(
                "xfn_r181b08",
                vec![
                    vec![sym("lbl"), "xfn_r181b08"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("dc-ivac"), 0]
                ]
            ),
            concat("xfn_r181b08@3: ", sp, "dc-ivac")
        ],
        vec![
            "a64-neg-r181b-dead-ic-ivau",
            true,
            xav_a64_dump(
                "xfn_r181b09",
                vec![
                    vec![sym("lbl"), "xfn_r181b09"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")],
                    vec![sym("ic-ivau"), 0]
                ]
            ),
            concat("xfn_r181b09@3: ", sp, "ic-ivau")
        ],
        vec![
            "a64-neg-r181b-dead-multifn-hvc",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_r181b10a",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_r181b10a"], vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]
                    ],
                    vec![
                        "xfn_r181b10b",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_r181b10b"],
                            vec![sym("movz"), 0, 7, 0],
                            vec![sym("ret")],
                            vec![sym("hvc"), 0],
                            vec![sym("smc"), 0],
                            vec![sym("wfi")]
                        ]
                    ]
                ]
            ],
            concat("xfn_r181b10b@3: ", sp, "hvc")
        ],
        vec![
            "a64-neg-r181b-udiv32-ptr-taint",
            true,
            xav_a64_dump(
                "xfn_r181b11",
                vec![
                    vec![sym("lbl"), "xfn_r181b11"],
                    vec![sym("movz"), 1, 2, 0],
                    vec![sym("udiv32"), 0, 28, 1],
                    vec![sym("ret")]
                ]
            ),
            "xfn_r181b11@3: ret returns a frame/stack/TC pointer in x0"
        ],
        vec![
            "a64-neg-r181b-udiv32-rm-ptr-taint",
            true,
            xav_a64_dump(
                "xfn_r181b16",
                vec![
                    vec![sym("lbl"), "xfn_r181b16"],
                    vec![sym("movz"), 1, 2, 0],
                    vec![sym("udiv32"), 0, 1, 28],
                    vec![sym("ret")]
                ]
            ),
            "xfn_r181b16@3: ret returns a frame/stack/TC pointer in x0"
        ],
        vec![
            "a64-neg-r181b-udiv32-sa-taint",
            true,
            xav_a64_dump(
                "xfn_r181b12",
                vec![
                    vec![sym("lbl"), "xfn_r181b12"],
                    vec![sym("adr-lbl"), 2, "xglb_u32"],
                    vec![sym("movz"), 1, 2, 0],
                    vec![sym("udiv32"), 2, 2, 1],
                    vec![sym("str-x"), 0, 2, 0],
                    vec![sym("ret")]
                ]
            ),
            "xfn_r181b12@4: forbidden store through static code/data label address x2"
        ],
        vec![
            "a64-neg-r181b-udiv32-forged-clo",
            true,
            xav_a64_w6_clo_call("xfn_r181b13", vec![vec![sym("movz"), 1, 2, 0], vec![sym("udiv32"), 0, 0, 1]]),
            "unvalidated indirect call blr x16"
        ],
        vec![
            "a64-neg-r181b-udiv32-bad-reg",
            true,
            xav_a64_dump(
                "xfn_r181b14",
                vec![vec![sym("lbl"), "xfn_r181b14"], vec![sym("udiv32"), 0, 32, 1], vec![sym("ret")]]
            ),
            "xfn_r181b14@1: invalid 3-reg operand"
        ],
        vec![
            "a64-neg-r181b-udiv32-x18",
            true,
            xav_a64_dump(
                "xfn_r181b15",
                vec![vec![sym("lbl"), "xfn_r181b15"], vec![sym("udiv32"), 18, 0, 1], vec![sym("ret")]]
            ),
            "xfn_r181b15@1: forbidden write to platform register x18"
        ]
    ]
}

/// Negative AArch64 fixtures: inter-procedural live-in argument-mask leaks across `bl` and tail `b`,
/// call-clobbered dead argument leaks into user callees, and `raw-mv` `ret` returning a call-clobbered dead `x1`.
// local
fn xav_a64_neg_m8_interproc_cases() -> Vec<Val> {
    let callee_x1 = vec![
        "xfn_m8_c1",
        0,
        0,
        None,
        vec![vec![sym("lbl"), "xfn_m8_c1"], vec![sym("mov-rr"), 0, 1], vec![sym("ret")]]
    ];
    let callee_x2 = vec![
        "xfn_m8_c2",
        0,
        0,
        None,
        vec![vec![sym("lbl"), "xfn_m8_c2"], vec![sym("mov-rr"), 0, 2], vec![sym("ret")]]
    ];
    let clob = vec![
        "xfn_m8_w",
        0,
        0,
        None,
        vec![vec![sym("lbl"), "xfn_m8_w"], vec![sym("movz"), 0, 8, 0], vec![sym("ret")]]
    ];
    vec![
        vec![
            "a64-neg-m8-interproc-bl-ptr",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_m8_01",
                        0,
                        16,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_m8_01"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 0, 8, 0],
                            vec![sym("mov-rr"), 1, 29],
                            vec![sym("bl"), "xfn_m8_c1"],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    callee_x1
                ]
            ],
            "frame/stack/TC pointer passed in x1 to xfn_m8_c1"
        ],
        vec![
            "a64-neg-m8-interproc-tail-b-ptr",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_m8_02",
                        0,
                        0,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_m8_02"],
                            vec![sym("movz"), 0, 8, 0],
                            vec![sym("mov-rr"), 2, 28],
                            vec![sym("b"), "xfn_m8_c2"]
                        ]
                    ],
                    callee_x2
                ]
            ],
            "frame/stack/TC pointer passed in x2 to xfn_m8_c2"
        ],
        vec![
            "a64-neg-m8-interproc-bl-cd",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_m8_03",
                        0,
                        16,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_m8_03"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("movz"), 0, 8, 0],
                            vec![sym("bl"), "xfn_m8_w"],
                            vec![sym("mov-rr"), 1, 3],
                            vec![sym("bl"), "xfn_m8_c1"],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    clob,
                    callee_x1
                ]
            ],
            "call-clobbered dead register passed in x1 to xfn_m8_c1"
        ],
        vec![
            "a64-neg-m8-raw-mv-ret-cd",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-o2",
                None,
                vec![
                    sym("air-module"),
                    sym("module"),
                    vec![sym("attrs"), sym("target-independent")],
                    vec![
                        sym("func"),
                        sym("rmv_leak"),
                        None,
                        sym("->"),
                        vec![sym("val"), sym("val")],
                        vec![sym("attrs"), sym("raw-mv"), sym("closed-world")],
                        vec![
                            sym("block"),
                            sym("entry"),
                            None,
                            vec![sym("="), vec![sym("v0"), sym("val")], vec![sym("h.const"), vec![sym("i"), 1]]],
                            vec![sym("="), vec![sym("v1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 2]]],
                            vec![sym("ret"), sym("v0"), sym("v1")]
                        ]
                    ],
                    vec![
                        sym("func"),
                        sym("helper"),
                        None,
                        sym("->"),
                        vec![sym("val")],
                        vec![sym("attrs"), sym("loop-opt")],
                        vec![
                            sym("block"),
                            sym("entry"),
                            None,
                            vec![sym("="), vec![sym("v0"), sym("val")], vec![sym("h.const"), vec![sym("i"), 1]]],
                            vec![sym("ret"), sym("v0")]
                        ]
                    ]
                ],
                vec![
                    vec![
                        "xfn_m8_04",
                        0,
                        16,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_m8_04"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("bl"), "xfn_m8_w"],
                            vec![sym("movz"), 0, 8, 0],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ],
                        None,
                        vec![
                            sym("ev"),
                            1,
                            vec![sym("air-fn"), "rmv_leak"],
                            vec![
                                sym("tier2-v1"),
                                vec![
                                    sym("sig"),
                                    vec![sym("params")],
                                    vec![sym("rets"), sym("val"), sym("val")],
                                    vec![sym("raw-mv")]
                                ],
                                vec![sym("layout")],
                                0,
                                0,
                                vec![sym("entry-copy"), 0, 0],
                                vec![sym("calls")]
                            ]
                        ]
                    ],
                    clob
                ]
            ],
            "ret returns a call-clobbered dead register in x1"
        ],
        vec![
            "a64-neg-rt-clo-name-adr",
            true,
            xav_a64_dump(
                "xfn_a64_rtclonm1",
                vec![
                    vec![sym("lbl"), "xfn_a64_rtclonm1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-lbl-add"), 0, "rt_clo_name", 4],
                    vec![sym("movz"), 1, 0, 0],
                    vec![sym("bl"), "rt_call_clo"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "forbidden adr-lbl of runtime data or internal label: rt_clo_name"
        ],
        vec![
            "a64-neg-rt-clo-name-table-blr",
            true,
            xav_a64_dump(
                "xfn_a64_rtclonm2",
                vec![
                    vec![sym("lbl"), "xfn_a64_rtclonm2"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-lbl-add"), 0, "rt_clo_name_in_table", 4],
                    vec![sym("and-bm"), 17, 0, 0, 2],
                    vec![sym("cmp-i"), 17, 4],
                    vec![sym("bcond"), "ne", ".Lerr"],
                    vec![sym("mov-rr"), 9, 0],
                    vec![sym("ldur-x"), 16, 0, 4],
                    vec![sym("blr"), 16],
                    vec![sym("lbl"), ".Lerr"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]
            ),
            "forbidden adr-lbl of runtime data or internal label: rt_clo_name_in_table"
        ]
    ]
}

/// Build a minimal x86-64 MIR dump wrapping `insts` under `xfn_fsp`.
// local
fn xav_fs_x64_dump(insts: Vec<Val>) -> Vec<Val> {
    vec![
        sym("xa-air-mir-dump"),
        "fs-x64",
        None,
        None,
        vec![vec!["xfn_fsp", 0, 0, true, cons(vec![0, "xfn_fsp"], insts)]]
    ]
}

/// Build a minimal versioned AArch64 `-v2` MIR dump wrapping `insts` under `leaf_fsa`.
// local
fn xav_fs_a64_v2_dump(insts: Vec<Val>) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-alien-s",
        None,
        None,
        vec![
            vec![
                "leaf_fsa",
                0,
                32,
                true,
                cons(vec![sym("lbl"), "leaf_fsa"], insts),
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        0,
                        -1,
                        vec![sym("imap")],
                        vec![sym("def")],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Verify every `(label dump want-ok substr)` row in `rows` using `xav-verify-dump-form-bound-rt` with `rt-tbls`, `req-arch`, and `fs-p`.
// local
fn xav_fs_run_rows(rows: Vec<Val>, rt_tbls: Vec<Val>, req_arch: Val, fs_p: bool) -> Option<String> {
    if rows.is_none() {
        None
    } else {
        let r = head(rows);
        let lbl = nth(0, r);
        let dump = nth(1, r);
        let want_ok = nth(2, r);
        let sub_s = nth(3, r);
        let (ok, msg, _af, _mf, _mi) = xav_verify_dump_form_bound_rt(dump, rt_tbls, req_arch, fs_p);
        if (al_truthy(&(want_ok)) && (!al_truthy(&(ok)))) {
            concat("fs-irv positive failed [", lbl, "]: ", msg)
        } else if ((!al_truthy(&(want_ok))) && al_truthy(&(ok))) {
            concat("fs-irv negative unexpectedly passed [", lbl, "]")
        } else if ((!al_truthy(&(want_ok))) &&
            stringp(sub_s) &&
            (!(al_truthy(&(xav_str_contains_p(msg, sub_s)))))) {
            concat("fs-irv negative wrong msg [", lbl, "]: got '", msg, "' expected '", sub_s, "'")
        } else {
            xav_fs_run_rows(tail(rows), rt_tbls, req_arch, fs_p)
        }
    }
}

/// Check every x86-64 0-arg privileged opcode in `ops` fails under `rt-b` and passes under `rt-bp`.
// local
fn xav_fs_check_x64_ops(ops: Vec<Val>, rt_b: Vec<Val>, rt_bp: Vec<Val>) -> Option<String> {
    if ops.is_none() {
        None
    } else {
        let op = head(ops);
        let d = xav_fs_x64_dump(vec![vec![op], vec![4, 0, 7], vec![21]]);
        let (ok1, _m1, _a1, _f1, _i1) = xav_verify_air_form_rt(d, rt_b);
        let (ok2, m2, _a2, _f2, _i2) = xav_verify_air_form_rt(d, rt_bp);
        if al_truthy(&(ok1)) {
            concat("fs-irv x64 op ", op.to_string(), " unexpectedly passed --strict-unpriv")
        } else if (!al_truthy(&(ok2))) {
            concat("fs-irv x64 op ", op.to_string(), " failed --strict-unpriv --allow-priv-isa: ", m2)
        } else {
            xav_fs_check_x64_ops(tail(ops), rt_b, rt_bp)
        }
    }
}

/// Test x86-64 `--strict-unpriv` vs `--strict-unpriv --allow-priv-isa` allowlist and negative security boundaries.
// local
fn xav_fs_test_x64_priv_isa(rt_b: Vec<Val>, rt_bp: Vec<Val>) -> Option<String> {
    let e0 = xav_fs_check_x64_ops(vec![227, 228, 229, 230, 231, 232, 233, 234, 237], rt_b, rt_bp);
    if (!e0.is_none()) {
        e0
    } else {
        xav_fs_run_rows(vec![
            vec!["x64-pos-rdtsc", xav_fs_x64_dump(vec![vec![68], vec![4, 0, 7], vec![21]]), true, None],
            vec![
                "x64-pos-cpuid",
                xav_fs_x64_dump(vec![vec![18, 3], vec![4, 0, 0], vec![4, 1, 0], vec![103], vec![19, 3], vec![4, 0, 7], vec![21]]),
                true,
                None
            ],
            vec![
                "x64-pos-cpuid-slot-reuse",
                xav_fs_x64_dump(vec![
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 48],
                    vec![3, 5, -32, 3],
                    vec![4, 0, 0],
                    vec![4, 1, 0],
                    vec![103],
                    vec![2, 3, 5, -32],
                    vec![3, 5, -32, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]),
                true,
                None
            ],
            vec![
                "x64-neg-cpuid-clobber-after-restore",
                xav_fs_x64_dump(vec![
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 48],
                    vec![3, 5, -32, 3],
                    vec![4, 0, 0],
                    vec![4, 1, 0],
                    vec![103],
                    vec![2, 3, 5, -32],
                    vec![4, 3, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]),
                None,
                "unsaved callee-saved reg rbx"
            ],
            vec!["x64-pos-rdrand", xav_fs_x64_dump(vec![vec![235, 0], vec![4, 0, 7], vec![21]]), true, None],
            vec!["x64-pos-rdseed", xav_fs_x64_dump(vec![vec![236, 0], vec![4, 0, 7], vec![21]]), true, None],
            vec![
                "x64-neg-syscall",
                xav_fs_x64_dump(vec![vec![53], vec![4, 0, 7], vec![21]]),
                None,
                "forbidden raw syscall"
            ],
            vec![
                "x64-neg-rdgsbase",
                xav_fs_x64_dump(vec![vec![177, 0], vec![4, 0, 7], vec![21]]),
                None,
                "forbidden rdgsbase"
            ],
            vec![
                "x64-neg-wrgsbase",
                xav_fs_x64_dump(vec![vec![178, 0], vec![4, 0, 7], vec![21]]),
                None,
                "forbidden wrgsbase"
            ],
            vec![
                "x64-neg-ind-call",
                xav_fs_x64_dump(vec![vec![18, 5], vec![1, 5, 4], vec![20, 0], vec![59, 0], vec![1, 4, 5], vec![19, 5], vec![21]]),
                None,
                "call"
            ],
            vec!["x64-neg-ind-jmp", xav_fs_x64_dump(vec![vec![60, 0]]), None, "jmp"],
            vec![
                "x64-neg-gs-write",
                xav_fs_x64_dump(vec![vec![71, 0, 0], vec![4, 0, 7], vec![21]]),
                None,
                "gs:"
            ],
            vec![
                "x64-neg-rt-ffi",
                xav_fs_x64_dump(vec![
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 8],
                    vec![9, "rt_b_ffi_call"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]),
                None,
                "rt_b_ffi_call"
            ],
            vec![
                "x64-neg-rt-io",
                xav_fs_x64_dump(vec![
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 8],
                    vec![9, "rt_b_read_file"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]),
                None,
                "rt_b_read_file"
            ],
            vec![
                "x64-neg-rt-fd-open",
                xav_fs_x64_dump(vec![
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 8],
                    vec![9, "rt_b_fd_open"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]),
                None,
                "rt_b_fd_open"
            ],
            vec![
                "x64-neg-cross-unit",
                xav_fs_x64_dump(vec![
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 8],
                    vec![9, "xfn_ext_other"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]),
                None,
                "cross-unit"
            ],
            vec![
                "x64-neg-cpuid-rbx",
                xav_fs_x64_dump(vec![vec![4, 0, 0], vec![103], vec![4, 0, 7], vec![21]]),
                None,
                "rbx"
            ]
        ], rt_bp, "x86-64", true)
    }
}

/// Check every sysreg encoding in `encs` with `op` (`mrs-sysreg` or `msr-sysreg`) fails under `rt-b` and passes under `rt-bp`.
// local
fn xav_fs_check_a64_sysregs(op: Val, encs: Vec<Val>, rt_b: Vec<Val>, rt_bp: Vec<Val>) -> Option<String> {
    if encs.is_none() {
        None
    } else {
        let enc = head(encs);
        let d = xav_fs_a64_v2_dump(vec![vec![op, 0, enc], vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]);
        let (ok1, _m1, _a1, _f1, _i1) = xav_a64_verify_form_rt(d, rt_b);
        let (ok2, m2, _a2, _f2, _i2) = xav_a64_verify_form_rt(d, rt_bp);
        if al_truthy(&(ok1)) {
            concat("fs-irv a64 ", op.to_string(), " ", enc.to_string(), " unexpectedly passed --strict-unpriv")
        } else if (!al_truthy(&(ok2))) {
            concat("fs-irv a64 ", op.to_string(), " ", enc.to_string(), " failed --strict-unpriv --allow-priv-isa: ", m2)
        } else {
            xav_fs_check_a64_sysregs(op, tail(encs), rt_b, rt_bp)
        }
    }
}

/// Check every AArch64 instruction in `ins-list` fails under plain `--strict-unpriv` (`rt-b`) and passes under `rt-bp`.
// local
fn xav_fs_check_a64_priv_ops(ins_list: Vec<Val>, rt_b: Vec<Val>, rt_bp: Vec<Val>) -> Option<String> {
    if ins_list.is_none() {
        None
    } else {
        let ins = head(ins_list);
        let d = xav_fs_a64_v2_dump(vec![ins, vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]);
        let (ok1, _m1, _a1, _f1, _i1) = xav_a64_verify_form_rt(d, rt_b);
        let (ok2, m2, _a2, _f2, _i2) = xav_a64_verify_form_rt(d, rt_bp);
        if al_truthy(&(ok1)) {
            concat("fs-irv a64 ", head(ins).to_string(), " unexpectedly passed --strict-unpriv")
        } else if (!al_truthy(&(ok2))) {
            concat("fs-irv a64 ", head(ins).to_string(), " failed --strict-unpriv --allow-priv-isa: ", m2)
        } else {
            xav_fs_check_a64_priv_ops(tail(ins_list), rt_b, rt_bp)
        }
    }
}

/// Test AArch64 `--strict-unpriv` vs `--strict-unpriv --allow-priv-isa` (all 27 sysregs, `hvc/smc #0`, barriers, and negatives).
// local
fn xav_fs_test_a64_priv_isa(rt_b: Vec<Val>, rt_bp: Vec<Val>) -> Option<String> {
    let ro_rw = vec![
        16389,
        16432,
        16944,
        17984,
        17986,
        17987,
        18011,
        18016,
        18018,
        18019,
        18020,
        18021,
        18022,
        18023,
        22816,
        22817,
        24320,
        24322,
        24344,
        24345,
        24346
    ];
    let wo_rw = vec![
        16944,
        17985,
        17987,
        18009,
        18013,
        18014,
        18015,
        18017,
        18019,
        18020,
        18021,
        18022,
        18023,
        24344,
        24345,
        24346
    ];
    let e1 = xav_fs_check_a64_sysregs(sym("mrs-sysreg"), ro_rw, rt_b, rt_bp);
    let e2 = if e1.is_none() {
        xav_fs_check_a64_sysregs(sym("msr-sysreg"), wo_rw, rt_b, rt_bp)
    } else {
        e1
    };
    let e3 = if e2.is_none() {
        xav_fs_check_a64_priv_ops(vec![
            vec![sym("hvc"), 0],
            vec![sym("smc"), 0],
            vec![sym("wfi")],
            vec![sym("dc-cvac"), 0],
            vec![sym("dc-civac"), 0],
            vec![sym("dc-ivac"), 0],
            vec![sym("ic-ivau"), 0]
        ], rt_b, rt_bp)
    } else {
        e2
    };
    if (!e3.is_none()) {
        e3
    } else {
        xav_fs_run_rows(vec![
            vec![
                "a64-pos-fences",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("dmb-oshld")],
                    vec![sym("dmb-osh")],
                    vec![sym("dsb-sy")],
                    vec![sym("dsb-ish")],
                    vec![sym("dsb-ishst")],
                    vec![sym("isb")],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")]
                ]),
                true,
                None
            ],
            vec![
                "a64-pos-llsc-stp-pre-x13x14",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("stp-pre"), 13, 14, 31, -2],
                    vec![sym("movz"), 13, 1, 0],
                    vec![sym("movz"), 14, 2, 0],
                    vec![sym("ldp-post"), 13, 14, 31, 2],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                true,
                None
            ],
            vec![
                "a64-neg-llsc-stp-pre-x13-ret",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("stp-pre"), 13, 14, 31, -2],
                    vec![sym("movz"), 13, 1, 0],
                    vec![sym("movz"), 14, 2, 0],
                    vec![sym("ldp-post"), 13, 14, 31, 2],
                    vec![sym("mov-rr"), 0, 13],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                None,
                "call-clobbered dead register"
            ],
            vec![
                "a64-neg-mrs-16640",
                xav_fs_a64_v2_dump(vec![vec![sym("mrs-sysreg"), 0, 16640], vec![sym("ret")]]),
                None,
                "disallowed mrs-sysreg encoding: 16640"
            ],
            vec![
                "a64-neg-msr-16640",
                xav_fs_a64_v2_dump(vec![vec![sym("msr-sysreg"), 0, 16640], vec![sym("ret")]]),
                None,
                "disallowed msr-sysreg encoding: 16640"
            ],
            vec![
                "a64-neg-mrs-unlisted",
                xav_fs_a64_v2_dump(vec![vec![sym("mrs-sysreg"), 0, 16512], vec![sym("ret")]]),
                None,
                "disallowed mrs-sysreg encoding: 16512"
            ],
            vec![
                "a64-neg-mrs-wo",
                xav_fs_a64_v2_dump(vec![vec![sym("mrs-sysreg"), 0, 18013], vec![sym("ret")]]),
                None,
                "disallowed mrs-sysreg encoding: 18013"
            ],
            vec![
                "a64-neg-msr-ro",
                xav_fs_a64_v2_dump(vec![vec![sym("msr-sysreg"), 0, 24322], vec![sym("ret")]]),
                None,
                "disallowed msr-sysreg encoding: 24322"
            ],
            vec![
                "a64-neg-msr-x28",
                xav_fs_a64_v2_dump(vec![vec![sym("msr-sysreg"), 28, 24345], vec![sym("ret")]]),
                None,
                "forbidden msr-sysreg from x28"
            ],
            vec![
                "a64-neg-msr-tc-copy",
                xav_fs_a64_v2_dump(vec![vec![sym("mov-rr"), 0, 28], vec![sym("msr-sysreg"), 0, 24345], vec![sym("ret")]]),
                None,
                "TC/unknown pointer"
            ],
            vec![
                "a64-neg-dc-cvac-x28",
                xav_fs_a64_v2_dump(vec![vec![sym("dc-cvac"), 28], vec![sym("ret")]]),
                None,
                "forbidden dc-cvac from x28"
            ],
            vec![
                "a64-neg-dc-civac-x28",
                xav_fs_a64_v2_dump(vec![vec![sym("dc-civac"), 28], vec![sym("ret")]]),
                None,
                "forbidden dc-civac from x28"
            ],
            vec![
                "a64-neg-dc-ivac-x28",
                xav_fs_a64_v2_dump(vec![vec![sym("dc-ivac"), 28], vec![sym("ret")]]),
                None,
                "forbidden dc-ivac from x28"
            ],
            vec![
                "a64-neg-ic-ivau-x28",
                xav_fs_a64_v2_dump(vec![vec![sym("ic-ivau"), 28], vec![sym("ret")]]),
                None,
                "forbidden ic-ivau from x28"
            ],
            vec![
                "a64-neg-dc-cvac-tc",
                xav_fs_a64_v2_dump(vec![vec![sym("mov-rr"), 0, 28], vec![sym("dc-cvac"), 0], vec![sym("ret")]]),
                None,
                "TC/unknown pointer"
            ],
            vec![
                "a64-neg-dc-civac-tc",
                xav_fs_a64_v2_dump(vec![vec![sym("add-i"), 0, 28, 16], vec![sym("dc-civac"), 0], vec![sym("ret")]]),
                None,
                "TC/unknown pointer"
            ],
            vec![
                "a64-pos-dc-cvac-sp-derived",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("add-i"), 0, 31, 0],
                    vec![sym("dc-cvac"), 0],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("ret")]
                ]),
                true,
                None
            ],
            vec![
                "a64-neg-dc-ivac-x29-frame",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("dc-ivac"), 29],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                None,
                "frame pointer x29"
            ],
            vec![
                "a64-neg-dc-ivac-sp-derived",
                xav_fs_a64_v2_dump(vec![vec![sym("add-i"), 0, 31, 0], vec![sym("dc-ivac"), 0], vec![sym("ret")]]),
                None,
                "frame/stack/TC/unknown pointer"
            ],
            vec![
                "a64-neg-dc-ivac-unk",
                xav_fs_a64_v2_dump(vec![vec![sym("add-r"), 0, 28, 1], vec![sym("dc-ivac"), 0], vec![sym("ret")]]),
                None,
                "TC/unknown pointer"
            ],
            vec![
                "a64-neg-ic-ivau-unk",
                xav_fs_a64_v2_dump(vec![vec![sym("add-r"), 0, 28, 1], vec![sym("ic-ivau"), 0], vec![sym("ret")]]),
                None,
                "TC/unknown pointer"
            ],
            vec![
                "a64-neg-hvc-1",
                xav_fs_a64_v2_dump(vec![vec![sym("hvc"), 1], vec![sym("ret")]]),
                None,
                "only #0 allowed"
            ],
            vec![
                "a64-neg-smc-1",
                xav_fs_a64_v2_dump(vec![vec![sym("smc"), 1], vec![sym("ret")]]),
                None,
                "only #0 allowed"
            ],
            vec![
                "a64-neg-dead-hvc-1",
                xav_fs_a64_v2_dump(vec![vec![sym("movz"), 0, 7, 0], vec![sym("ret")], vec![sym("hvc"), 1]]),
                None,
                "only #0 allowed"
            ],
            vec![
                "a64-neg-tlbi-asid",
                xav_fs_a64_v2_dump(vec![vec![sym("tlbi-aside1is"), 0], vec![sym("ret")]]),
                None,
                "tlbi-aside1is"
            ],
            vec![
                "a64-neg-tlbi-va",
                xav_fs_a64_v2_dump(vec![vec![sym("tlbi-vae1is"), 0], vec![sym("ret")]]),
                None,
                "tlbi-vae1is"
            ],
            vec![
                "a64-neg-daifset",
                xav_fs_a64_v2_dump(vec![vec![sym("msr-daifset"), 2], vec![sym("ret")]]),
                None,
                "msr-daifset"
            ],
            vec![
                "a64-neg-daifclr",
                xav_fs_a64_v2_dump(vec![vec![sym("msr-daifclr"), 2], vec![sym("ret")]]),
                None,
                "msr-daifclr"
            ],
            vec![
                "a64-neg-dead-tlbi",
                xav_fs_a64_v2_dump(vec![vec![sym("movz"), 0, 7, 0], vec![sym("ret")], vec![sym("tlbi-aside1is"), 0]]),
                None,
                "tlbi-aside1is"
            ],
            vec![
                "a64-neg-svc",
                xav_fs_a64_v2_dump(vec![vec![sym("svc"), 0], vec![sym("ret")]]),
                None,
                "forbidden privileged/system instruction: svc"
            ],
            vec![
                "a64-neg-blr",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("blr"), 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                None,
                "unvalidated indirect call blr"
            ],
            vec![
                "a64-neg-rt-io",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("bl"), "rt_b_read_file"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                None,
                "rt_b_read_file"
            ],
            vec![
                "a64-neg-rt-fd-open",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("bl"), "rt_b_fd_open"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                None,
                "rt_b_fd_open"
            ],
            vec![
                "a64-neg-rt-ffi",
                xav_fs_a64_v2_dump(vec![
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("bl"), "rt_b_ffi_call"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ]),
                None,
                "rt_b_ffi_call"
            ]
        ], rt_bp, "aarch64", true)
    }
}

/// Verify all hosted and freestanding `--target` aliases parse to the expected `(arch arch-explicit fs-target)` triple.
// local
fn xav_fs_check_target_aliases(cases: Vec<Val>) -> Option<String> {
    if cases.is_none() {
        None
    } else {
        let c = head(cases);
        let tr = nth(0, c);
        let wa = nth(1, c);
        let wfs = nth(2, c);
        let argv = if al_truthy(&(wfs)) {
            vec!["--target", tr, "--strict-unpriv", "--allow-priv-isa"]
        } else {
            vec!["--target", tr, "--strict-unpriv"]
        };
        let pr = xav_parse_args_loop(argv, xav_default_cfg());
        if head(pr).is_none() {
            concat("fs-irv target parse failed for ", tr, ": ", tail(pr).to_string())
        } else if (!(tail(pr).get("arch") == wa)) {
            concat("fs-irv wrong arch for ", tr)
        } else if (!al_truthy(&(tail(pr).get("arch-explicit")))) {
            concat("fs-irv missing arch-explicit for ", tr)
        } else if (!(al_eq((!tail(pr).get("fs-target").is_none()), wfs))) {
            concat("fs-irv wrong fs-target for ", tr)
        } else if (!al_truthy(&(tail(pr).get("strict-unpriv")))) {
            concat("fs-irv missing strict-unpriv for ", tr)
        } else if (!(al_eq((!tail(pr).get("allow-priv-isa").is_none()), wfs))) {
            concat("fs-irv wrong allow-priv-isa for ", tr)
        } else {
            xav_fs_check_target_aliases(tail(cases))
        }
    }
}

/// Test CLI `--target` aliases and format-preserving `(isa, kind)` dump-root ISA binding (matching, cross-ISA, standalone AIR, auto-detect).
// local
fn xav_fs_test_target_and_root_binding(rt_a: Vec<Val>, rt_b: Vec<Val>) -> Option<String> {
    let e0 = xav_fs_check_target_aliases(vec![
        vec!["x86-64-none", "x86-64", true],
        vec!["x86_64-none", "x86-64", true],
        vec!["x86_64-unknown-none", "x86-64", true],
        vec!["x86-64-unknown-none", "x86-64", true],
        vec!["x86_64-none-elf", "x86-64", true],
        vec!["aarch64-none", "aarch64", true],
        vec!["arm64-none", "aarch64", true],
        vec!["aarch64-unknown-none", "aarch64", true],
        vec!["aarch64-none-elf", "aarch64", true],
        vec!["x86_64-linux", "x86-64", None],
        vec!["x86-64-linux", "x86-64", None],
        vec!["aarch64-linux", "aarch64", None]
    ]);
    let bad_t = xav_parse_args_loop(vec!["--target", "riscv64-none"], xav_default_cfg());
    let x64_v1 = xav_fs_x64_dump(vec![vec![4, 0, 7], vec![21]]);
    let x64_v2 = vec![
        sym("xa-air-mir-dump-v2"),
        "fs-v2",
        None,
        None,
        vec![
            vec![
                "xfn_fsv2",
                0,
                0,
                true,
                vec![vec![0, "xfn_fsv2"], vec![4, 0, 7], vec![21]],
                None,
                vec![sym("ev"), 1, sym("sec")]
            ]
        ]
    ];
    let a64_v2 = xav_fs_a64_v2_dump(vec![vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]);
    let a64_v1 = vec![
        sym("xa-air-a64-mir-dump"),
        "a64-alien-s",
        None,
        None,
        vec![
            vec![
                "leaf_v1",
                0,
                32,
                true,
                vec![vec![sym("lbl"), "leaf_v1"], vec![sym("movz"), 0, 7, 0], vec![sym("ret")]]
            ]
        ]
    ];
    let air_ok = vec![
        sym("air-module"),
        sym("m"),
        vec![
            sym("func"),
            sym("f"),
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("block"), sym("entry"), None, vec![sym("ret"), None]]
        ]
    ];
    let rt_leg = xav_a64_csp_legacy_tbls(rt_b);
    if (!e0.is_none()) {
        e0
    } else if al_truthy(&(head(bad_t))) {
        "fs-irv invalid --target riscv64-none unexpectedly parsed"
    } else {
        al_or(
            xav_fs_run_rows(vec![
                vec!["bind-fs-x64-v1", x64_v1, true, None],
                vec!["bind-fs-x64-v2", x64_v2, true, None],
                vec!["bind-fs-x64-rej-a64v2", a64_v2, None, "does not match"],
                vec!["bind-fs-x64-rej-a64v1", a64_v1, None, "does not match"],
                vec!["bind-fs-x64-rej-air", air_ok, None, "requires a MIR dump"]
            ], rt_b, "x86-64", true),
            || al_or(
                xav_fs_run_rows(vec![
                    vec!["bind-fs-a64-v2", a64_v2, true, None],
                    vec!["bind-fs-a64-v1-noleg", a64_v1, None, "requires --legacy-dump"],
                    vec!["bind-fs-a64-rej-x64v1", x64_v1, None, "does not match"],
                    vec!["bind-fs-a64-rej-x64v2", x64_v2, None, "does not match"],
                    vec!["bind-fs-a64-rej-air", air_ok, None, "requires a MIR dump"]
                ], rt_b, "aarch64", true),
                || al_or(
                    xav_fs_run_rows(vec![vec!["bind-fs-a64-v1-leg", a64_v1, true, None]], rt_leg, "aarch64", true),
                    || al_or(
                        xav_fs_run_rows(vec![
                            vec!["bind-hosted-x64-v2", x64_v2, true, None],
                            vec!["bind-hosted-x64-air", air_ok, true, None],
                            vec!["bind-hosted-x64-rej-a64", a64_v2, None, "does not match"]
                        ], rt_a, "x86-64", None),
                        || al_or(
                            xav_fs_run_rows(vec![
                                vec!["bind-hosted-a64-v2", a64_v2, true, None],
                                vec!["bind-hosted-a64-rej-x64", x64_v2, None, "does not match"]
                            ], rt_a, "aarch64", None),
                            || xav_fs_run_rows(vec![
                                vec!["bind-auto-x64-v1", x64_v1, true, None],
                                vec!["bind-auto-x64-v2", x64_v2, true, None],
                                vec!["bind-auto-a64-v2", a64_v2, true, None],
                                vec!["bind-auto-air", air_ok, true, None]
                            ], rt_a, None, None)
                        )
                    )
                )
            )
        )
    }
}

/// Test CLI flag guards: --target/--arch disagreement or freestanding override (L1), --allow-priv-isa / *-none --target
/// requiring --strict-unpriv (L2/L-b), and duplicate --target / --arch rejection (L-c).
// local
fn xav_fs_test_cli_guards() -> Option<String> {
    let c1 = xav_parse_args_loop(
        vec!["--target", "x86-64-none", "--arch", "aarch64", "--strict-unpriv"],
        xav_default_cfg()
    );
    let c2 = xav_parse_args_loop(
        vec!["--arch", "aarch64", "--target", "x86-64-none", "--strict-unpriv"],
        xav_default_cfg()
    );
    let c3 = xav_parse_args_loop(
        vec!["--target", "x86-64-none", "--arch", "x86-64", "--strict-unpriv"],
        xav_default_cfg()
    );
    let c4 = xav_parse_args_loop(
        vec!["--arch", "x86-64", "--target", "x86-64-none", "--strict-unpriv"],
        xav_default_cfg()
    );
    let c5 = xav_parse_args_loop(vec!["--target", "x86_64-linux", "--arch", "aarch64"], xav_default_cfg());
    let c6 = xav_parse_args_loop(vec!["--target", "x86_64-linux", "--arch", "x86-64"], xav_default_cfg());
    let c7 = xav_parse_args_loop(vec!["--allow-priv-isa"], xav_default_cfg());
    let c8 = xav_parse_args_loop(vec!["--target", "aarch64-none", "--allow-priv-isa"], xav_default_cfg());
    let c9 = xav_parse_args_loop(
        vec!["--target", "aarch64-none", "--strict-unpriv", "--allow-priv-isa"],
        xav_default_cfg()
    );
    let c10 = xav_parse_args_loop(vec!["--target", "x86-64-none"], xav_default_cfg());
    let c11 = xav_parse_args_loop(vec!["--target", "aarch64-none"], xav_default_cfg());
    let c12 = xav_parse_args_loop(
        vec!["--target", "x86-64-none", "--target", "aarch64-none", "--strict-unpriv"],
        xav_default_cfg()
    );
    let c13 = xav_parse_args_loop(vec!["--arch", "x86-64", "--arch", "aarch64"], xav_default_cfg());
    let c14 = xav_parse_args_loop(
        vec!["--target", "x86-64-linux", "--strict-unpriv", "--allow-priv-isa"],
        xav_default_cfg()
    );
    let c15 = xav_parse_args_loop(
        vec!["--target", "aarch64-linux", "--strict-unpriv", "--allow-priv-isa"],
        xav_default_cfg()
    );
    let c16 = xav_parse_args_loop(vec!["--strict-unpriv", "--allow-priv-isa"], xav_default_cfg());
    let c17 = xav_parse_args_loop(vec!["--jobs", "2305843009213693953"], xav_default_cfg());
    let c18 = xav_parse_args_loop(vec!["--jobs", "99999999999999999999999"], xav_default_cfg());
    let c19 = xav_parse_args_loop(vec!["--jobs", "8"], xav_default_cfg());
    if al_truthy(&(head(c1))) {
        "fs-irv L1 failed: --target x86-64-none --arch aarch64 unexpectedly parsed"
    } else if al_truthy(&(head(c2))) {
        "fs-irv L1 failed: --arch aarch64 --target x86-64-none unexpectedly parsed"
    } else if al_truthy(&(head(c3))) {
        "fs-irv L1 failed: --target x86-64-none --arch x86-64 unexpectedly parsed"
    } else if al_truthy(&(head(c4))) {
        "fs-irv L1 failed: --arch x86-64 --target x86-64-none unexpectedly parsed"
    } else if al_truthy(&(head(c5))) {
        "fs-irv L1 failed: --target x86_64-linux --arch aarch64 unexpectedly parsed"
    } else if (head(c6).is_none() ||
        (!(tail(c6).get("arch") == "x86-64")) ||
        al_truthy(&(tail(c6).get("fs-target")))) {
        "fs-irv L1 failed: agreeing hosted --target/--arch rejected"
    } else if al_truthy(&(head(c7))) {
        "fs-irv L2 failed: bare --allow-priv-isa unexpectedly parsed"
    } else if al_truthy(&(head(c8))) {
        "fs-irv L2 failed: --allow-priv-isa without --strict-unpriv unexpectedly parsed"
    } else if head(c9).is_none() {
        "fs-irv L2 failed: --strict-unpriv --allow-priv-isa rejected"
    } else if al_truthy(&(head(c10))) {
        "fs-irv L-b failed: --target x86-64-none without --strict-unpriv unexpectedly parsed"
    } else if al_truthy(&(head(c11))) {
        "fs-irv L-b failed: --target aarch64-none without --strict-unpriv unexpectedly parsed"
    } else if al_truthy(&(head(c12))) {
        "fs-irv L-c failed: duplicate --target unexpectedly parsed"
    } else if al_truthy(&(head(c13))) {
        "fs-irv L-c failed: duplicate --arch unexpectedly parsed"
    } else if al_truthy(&(head(c14))) {
        "fs-irv L4 failed: hosted --target x86-64-linux --strict-unpriv --allow-priv-isa unexpectedly parsed"
    } else if al_truthy(&(head(c15))) {
        "fs-irv L4 failed: hosted --target aarch64-linux --strict-unpriv --allow-priv-isa unexpectedly parsed"
    } else if al_truthy(&(head(c16))) {
        "fs-irv L4 failed: --strict-unpriv --allow-priv-isa without *-none --target unexpectedly parsed"
    } else if al_truthy(&(head(c17))) {
        "cli-jobs failed: 61-bit wraparound --jobs 2305843009213693953 unexpectedly parsed"
    } else if al_truthy(&(head(c18))) {
        "cli-jobs failed: huge --jobs unexpectedly parsed"
    } else if (head(c19).is_none() || (!(tail(c19).get("jobs") == 8))) {
        "cli-jobs failed: valid --jobs 8 rejected"
    } else {
        None
    }
}

/// Run all Wave-2a freestanding target, dump-root ISA binding, and `--strict-unpriv --allow-priv-isa` regression tests.
pub fn xav_run_fs_irv_tests(rt_a: Vec<Val>, rt_b: Vec<Val>) -> Option<String> {
    let rt_bp = xav_rt_with_allow_priv_isa(rt_b);
    al_or(
        xav_fs_test_x64_priv_isa(rt_b, rt_bp),
        || al_or(
            xav_fs_test_a64_priv_isa(rt_b, rt_bp),
            || al_or(xav_fs_test_target_and_root_binding(rt_a, rt_b), || xav_fs_test_cli_guards())
        )
    )
}

/// Build a 2-fn AIR+MIR dump testing `l.select` GFP fixnum-return propagation in A64-MIR-GC (`mode`: `'pos`, `'neg-param`, `'neg-nil`).
// local
fn xav_a64_gfp_gc_lsel_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let cins = vec![
        vec![sym("lbl"), cnm],
        vec![sym("movz"), 2, 8, 0],
        if al_eq(mode, sym("neg-nil")) {
            vec![sym("movz"), 3, 7, 0]
        } else {
            vec![sym("movz"), 3, 16, 0]
        },
        vec![sym("cmp-i"), 1, 0],
        if al_eq(mode, sym("neg-param")) {
            vec![sym("csel"), 0, 2, 0, "ne"]
        } else {
            vec![sym("csel"), 0, 2, 3, "ne"]
        },
        vec![sym("ret")]
    ];
    let minss = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("bl"), cnm],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let sel_ins = (if al_eq(mode, sym("neg-param")) { vec![sym("="), vec![sym("r"), sym("val")], vec![sym("l.select"), sym("c"), sym("a"), sym("p")]] } else { (if al_eq(mode, sym("neg-nil")) { vec![sym("="), vec![sym("r"), sym("val")], vec![sym("l.select"), sym("c"), sym("nv"), sym("a")]] } else { vec![sym("="), vec![sym("r"), sym("val")], vec![sym("l.select"), sym("c"), sym("a"), sym("b")]] }) });
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-gfp-lsel",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(cnm),
                vec![vec![sym("p"), sym("val")], vec![sym("c"), sym("b1")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("p"), sym("val")], vec![sym("c"), sym("b1")]],
                    vec![
                        sym("="),
                        vec![sym("a"), sym("val")],
                        vec![sym("h.const"), vec![sym("i"), 1]],
                        vec![sym("facts"), sym("fix")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("b"), sym("val")],
                        vec![sym("h.const"), vec![sym("i"), 2]],
                        vec![sym("facts"), sym("fix")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("nv"), sym("val")],
                        vec![sym("h.const"), None],
                        vec![sym("facts"), vec![sym("tag"), 7]]
                    ],
                    sel_ins,
                    vec![sym("ret"), sym("r")]
                ]
            ],
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("x"), sym("val")], vec![sym("c"), sym("b1")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")], vec![sym("c"), sym("b1")]],
                    vec![
                        sym("="),
                        vec![sym("r0"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("x"), sym("c")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("r0")]
                    ],
                    vec![sym("ret"), sym("k")]
                ]
            ]
        ],
        vec![vec![cnm, 0, 16, true, cins], vec![fname, 3, 48, true, minss]]
    ]
}

/// Build a 2-fn AIR+MIR dump testing entry-dominator fixnum trap-guard GFP propagation in A64-MIR-GC (`mode`: `'pos`, `'neg-notrap`, `'neg-hdl`, `'neg-pol`, `'neg-k2`, `'neg-m3`).
// local
fn xav_a64_gfp_gc_guard_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let cins = (if al_eq(mode, sym("neg-notrap")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 2, 0, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt1"],
        vec![sym("and-bm"), 2, 1, 0, 2],
        vec![sym("cbnz"), 2, ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lt1"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0],
        vec![sym("lbl"), ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("neg-hdl")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 2, 0, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt1"],
        vec![sym("cbnz"), 0, ".Lhdl"],
        vec![sym("and-bm"), 2, 1, 0, 2],
        vec![sym("cbnz"), 2, ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lhdl"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lt1"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0],
        vec![sym("lbl"), ".Lt2"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0]
    ] } else { (if al_eq(mode, sym("neg-pol")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 2, 0, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt1"],
        vec![sym("and-bm"), 2, 1, 0, 2],
        vec![sym("cbz"), 2, ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lt1"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0],
        vec![sym("lbl"), ".Lt2"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0]
    ] } else { (if al_eq(mode, sym("neg-k2")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 2, 0, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt1"],
        vec![sym("and-bm"), 2, 1, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lt1"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0],
        vec![sym("lbl"), ".Lt2"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0]
    ] } else { (if al_eq(mode, sym("neg-m3")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 2, 0, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt1"],
        vec![sym("and-bm"), 2, 1, 0, 1],
        vec![sym("cbnz"), 2, ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lt1"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0],
        vec![sym("lbl"), ".Lt2"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0]
    ] } else { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 2, 0, 0, 2],
        vec![sym("cmp-i"), 2, 2],
        vec![sym("bcond"), "ne", ".Lt1"],
        vec![sym("and-bm"), 2, 1, 0, 2],
        vec![sym("cbnz"), 2, ".Lt2"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lt1"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0],
        vec![sym("lbl"), ".Lt2"],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0]
    ] }) }) }) }) });
    let minss = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("bl"), cnm],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let cmp_op = (if al_eq(mode, sym("neg-pol")) { sym("l.ne") } else { sym("l.eq") });
    let mask_k = (if al_eq(mode, sym("neg-m3")) { vec![sym("i"), 3] } else { vec![sym("i"), 7] });
    let cmp_k = (if al_eq(mode, sym("neg-k2")) { vec![sym("i"), 2] } else { vec![sym("i"), 0] });
    let t2_blk = if al_eq(mode, sym("neg-notrap")) {
        vec![sym("block"), sym("t2"), None, vec![sym("ret"), sym("p")]]
    } else {
        vec![
            sym("block"),
            sym("t2"),
            None,
            vec![sym("attrs"), sym("cold")],
            vec![sym("trap"), vec![sym("sym"), sym("i64")], sym("p")]
        ]
    };
    let hdl_blks = if al_eq(mode, sym("neg-hdl")) {
        vec![
            vec![
                sym("block"),
                sym("hdl"),
                vec![vec![sym("ev"), sym("val")]],
                vec![sym("attrs"), sym("handler")],
                vec![sym("ret"), sym("ev")]
            ]
        ]
    } else {
        None
    };
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-gfp-grd",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            append(
                vec![
                    sym("func"),
                    string_to_symbol(cnm),
                    vec![vec![sym("s"), sym("val")], vec![sym("p"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![sym("attrs")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("s"), sym("val")], vec![sym("p"), sym("val")]],
                        vec![sym("="), vec![sym("b0"), sym("i64")], vec![sym("l.val.bits"), sym("s")]],
                        vec![sym("="), vec![sym("t0"), sym("i64")], vec![sym("l.and"), sym("b0"), vec![sym("i"), 7]]],
                        vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.eq"), sym("t0"), vec![sym("i"), 2]]],
                        vec![sym("br"), sym("c0"), sym("lb0"), sym("t1")]
                    ],
                    vec![
                        sym("block"),
                        sym("t1"),
                        None,
                        vec![sym("attrs"), sym("cold")],
                        vec![sym("trap"), vec![sym("sym"), sym("type")]]
                    ],
                    vec![
                        sym("block"),
                        sym("lb0"),
                        None,
                        vec![sym("="), vec![sym("b1"), sym("i64")], vec![sym("l.val.bits"), sym("p")]],
                        vec![sym("="), vec![sym("m1"), sym("i64")], vec![sym("l.and"), sym("b1"), mask_k]],
                        vec![sym("="), vec![sym("c1"), sym("b1")], vec![cmp_op, sym("m1"), cmp_k]],
                        vec![sym("br"), sym("c1"), sym("ok"), sym("t2")]
                    ],
                    t2_blk,
                    vec![sym("block"), sym("ok"), None, vec![sym("ret"), sym("p")]]
                ],
                hdl_blks
            ),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("s"), sym("val")], vec![sym("p"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("s"), sym("val")], vec![sym("p"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("r0"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("s"), sym("p")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("s"), sym("r0")]
                    ],
                    vec![sym("ret"), sym("k")]
                ]
            ]
        ],
        vec![vec![cnm, 0, 16, true, cins], vec![fname, 3, 48, true, minss]]
    ]
}

/// Build an AIR-bound `-v2` dump testing PWF tailcall wrapper chain fixnum guard propagation into A-CSP (non-vacuous:
/// `.Lent` checks `p` via in-place `and-bm` on a raw-slot reload, so only PTW proves `x23` is `tag0`).
// local
fn xav_a64_gfp_csp_ptw_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let wnm = concat(fname, "_pwf");
    let wins = vec![vec![sym("lbl"), wnm], vec![sym("mov-rr"), 0, 1], vec![sym("ret")]];
    let gc_wrap = al_eq(mode, sym("neg-gc-wrap"));
    let sp_attr = al_eq(mode, sym("neg-nogc-sp-attr"));
    let sp_pre = al_eq(mode, sym("neg-sp-before-guard"));
    let sd = (if al_truthy(&(sp_pre)) { 3 } else { 0 });
    let minss = append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 48],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("stur-x"), 23, 29, -40],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("mov-rr"), 23, 1],
            vec![sym("stur-x"), 1, 29, -32],
            vec![sym("ldr-x"), 2, 28, 320],
            vec![sym("cmp-i"), 2, 2],
            vec![sym("bcond"), "eq", ".Lent"],
            vec![sym("mov-rr"), 0, 19],
            if al_truthy(&(gc_wrap)) {
                vec![sym("bl"), "rt_b_cons"]
            } else {
                vec![sym("bl"), "rt_w1d_vec_writable"]
            },
            vec![sym("cbz"), 0, ".Lent"],
            vec![sym("mov-rr"), 0, 19],
            vec![sym("mov-rr"), 1, 23],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("ldur-x"), 23, 29, -40],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("b"), wnm],
            vec![sym("lbl"), ".Lent"]
        ],
        if al_truthy(&(sp_pre)) {
            vec![vec![sym("mov-rr"), 0, 19], vec![sym("mov-rr"), 1, 19], vec![sym("bl"), "rt_b_cons"]]
        } else {
            None
        },
        vec![
            vec![sym("ldur-x"), 2, 29, -32],
            (if al_eq(mode, sym("neg-m3")) { vec![sym("and-bm"), 2, 2, 0, 1] } else { (if al_eq(mode, sym("neg-k2")) { vec![sym("cmp-i"), 2, 2] } else { vec![sym("and-bm"), 2, 2, 0, 2] }) }),
            (if al_eq(mode, sym("neg-pol")) { vec![sym("cbz"), 2, ".Ltr"] } else { (if al_eq(mode, sym("neg-k2")) { vec![sym("bcond"), "ne", ".Ltr"] } else { vec![sym("cbnz"), 2, ".Ltr"] }) }),
            vec![sym("mov-rr"), 0, 19],
            vec![sym("mov-rr"), 1, 19],
            vec![sym("bl"), "rt_b_cons"],
            vec![sym("add-i"), 0, 23, 8],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("ldur-x"), 23, 29, -40],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")],
            vec![sym("lbl"), ".Ltr"],
            vec![sym("bl"), "rt_err_type"],
            vec![sym("brk"), 0]
        ]
    );
    let ow_blk = (if al_truthy(&(gc_wrap)) { vec![
        sym("block"),
        sym("ptw_ow"),
        None,
        vec![
            sym("="),
            vec![sym("w"), sym("val")],
            vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
        ],
        vec![sym("="), vec![sym("wb"), sym("i64")], vec![sym("l.val.bits"), sym("w")]],
        vec![sym("="), vec![sym("c1"), sym("b1")], vec![sym("l.ne"), sym("wb"), vec![sym("i"), 0]]],
        vec![sym("br"), sym("c1"), sym("ptw_go"), sym("entry")]
    ] } else { (if al_truthy(&(sp_attr)) { vec![
        sym("block"),
        sym("ptw_ow"),
        None,
        vec![
            sym("="),
            vec![sym("w"), sym("i64")],
            vec![sym("call.rt"), vec![sym("sym"), sym("rt_w1d_vec_writable")], sym("a")],
            vec![sym("attrs"), sym("safepoint")]
        ],
        vec![sym("="), vec![sym("c1"), sym("b1")], vec![sym("l.ne"), sym("w"), vec![sym("i"), 0]]],
        vec![sym("br"), sym("c1"), sym("ptw_go"), sym("entry")]
    ] } else { vec![
        sym("block"),
        sym("ptw_ow"),
        None,
        vec![
            sym("="),
            vec![sym("w"), sym("i64")],
            vec![sym("call.rt"), vec![sym("sym"), sym("rt_w1d_vec_writable")], sym("a")]
        ],
        vec![sym("="), vec![sym("c1"), sym("b1")], vec![sym("l.ne"), sym("w"), vec![sym("i"), 0]]],
        vec![sym("br"), sym("c1"), sym("ptw_go"), sym("entry")]
    ] }) });
    let ent_body = append(
        if al_truthy(&(sp_pre)) {
            vec![
                vec![
                    sym("="),
                    vec![sym("k0"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                ]
            ]
        } else {
            None
        },
        vec![
            vec![sym("="), vec![sym("pb"), sym("i64")], vec![sym("l.val.bits"), sym("p")]],
            vec![
                sym("="),
                vec![sym("pt"), sym("i64")],
                vec![
                    sym("l.and"),
                    sym("pb"),
                    (if al_eq(mode, sym("neg-m3")) { vec![sym("i"), 3] } else { vec![sym("i"), 7] })
                ]
            ],
            vec![
                sym("="),
                vec![sym("c2"), sym("b1")],
                vec![
                    (if al_eq(mode, sym("neg-pol")) { sym("l.ne") } else { sym("l.eq") }),
                    sym("pt"),
                    (if al_eq(mode, sym("neg-k2")) { vec![sym("i"), 2] } else { vec![sym("i"), 0] })
                ]
            ],
            vec![sym("br"), sym("c2"), sym("ok"), sym("tr")]
        ]
    );
    let ent_imap = if al_truthy(&(sp_pre)) {
        vec![
            vec![3, 0, sym("main"), 25, 29],
            vec![3, 1, sym("main"), 29, 29],
            vec![3, 2, sym("main"), 29, 31],
            vec![3, 3, sym("main"), 31, 31],
            vec![3, 4, sym("main"), 31, 32]
        ]
    } else {
        vec![
            vec![3, 0, sym("main"), 25, 26],
            vec![3, 1, sym("main"), 26, 28],
            vec![3, 2, sym("main"), 28, 28],
            vec![3, 3, sym("main"), 28, 29]
        ]
    };
    let calls_ls = append(
        vec![
            sym("calls"),
            vec![
                16,
                vec![sym("air"), 1, 0, sym("main")],
                (if (al_truthy(&(gc_wrap)) || al_truthy(&(sp_attr))) { 1 } else { 0 })
            ]
        ],
        if al_truthy(&(sp_pre)) {
            vec![vec![28, vec![sym("air"), 3, 0, sym("main")], 1]]
        } else {
            None
        },
        vec![
            vec![al_wrap((31 + sd)), vec![sym("air"), 4, 0, sym("main")], 1],
            vec![al_wrap((39 + sd)), vec![sym("rt"), sym("trap")], 0]
        ]
    );
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-gfp-ptw",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(wnm),
                vec![vec![sym("a"), sym("val")], vec![sym("p"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("p"), sym("val")]],
                    vec![sym("ret"), sym("p")]
                ]
            ],
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("p"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("ptw_sb"),
                    vec![vec![sym("a"), sym("val")], vec![sym("p"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("sb"), sym("i64")],
                        vec![sym("l.tc.load"), vec![sym("type"), sym("i64")], vec![sym("sym"), sym("sandbox")]]
                    ],
                    vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ne"), sym("sb"), vec![sym("i"), 2]]],
                    vec![sym("br"), sym("c0"), sym("ptw_ow"), sym("entry")]
                ],
                ow_blk,
                vec![
                    sym("block"),
                    sym("ptw_go"),
                    None,
                    vec![sym("tailcall"), vec![sym("sym"), string_to_symbol(wnm)], sym("a"), sym("p")]
                ],
                cons(sym("block"), cons(sym("entry"), cons(None, ent_body))),
                vec![
                    sym("block"),
                    sym("ok"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("pb2"), sym("i64")], vec![sym("l.val.bits"), sym("p")]],
                    vec![sym("="), vec![sym("b2"), sym("i64")], vec![sym("l.add"), sym("pb2"), vec![sym("i"), 8]]],
                    vec![
                        sym("="),
                        vec![sym("v"), sym("val")],
                        vec![sym("l.fix.word"), sym("b2")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("block"),
                    sym("tr"),
                    None,
                    vec![sym("attrs"), sym("cold")],
                    vec![sym("trap"), vec![sym("sym"), sym("i64")], sym("p")]
                ]
            ]
        ],
        vec![
            vec![
                wnm,
                0,
                16,
                true,
                wins,
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        0,
                        -1,
                        vec![sym("imap"), vec![sym("fn"), wnm], vec![0, 0, sym("main"), 1, 3]],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["p", vec![vec![sym("main"), -2, 0]], "x1"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), wnm],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("val")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("val"), sym("gpr"), 1]],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ],
            vec![
                fname,
                2,
                64,
                true,
                minss,
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        2,
                        7,
                        append(
                            vec![
                                sym("imap"),
                                vec![sym("fn"), fname],
                                vec![0, 0, sym("main"), 12, 13],
                                vec![0, 1, sym("main"), 13, 13],
                                vec![0, 2, sym("main"), 13, 15]
                            ],
                            append(
                                if al_truthy(&(gc_wrap)) {
                                    vec![
                                        vec![1, 0, sym("main"), 15, 17],
                                        vec![1, 1, sym("main"), 17, 17],
                                        vec![1, 2, sym("main"), 17, 17],
                                        vec![1, 3, sym("main"), 17, 18]
                                    ]
                                } else {
                                    vec![
                                        vec![1, 0, sym("main"), 15, 17],
                                        vec![1, 1, sym("main"), 17, 17],
                                        vec![1, 2, sym("main"), 17, 18]
                                    ]
                                },
                                append(
                                    vec![vec![2, 0, sym("main"), 18, 25]],
                                    append(
                                        ent_imap,
                                        vec![
                                            vec![4, 0, sym("main"), al_wrap((29 + sd)), al_wrap((32 + sd))],
                                            vec![4, 1, sym("main"), al_wrap((32 + sd)), al_wrap((32 + sd))],
                                            vec![4, 2, sym("main"), al_wrap((32 + sd)), al_wrap((33 + sd))],
                                            vec![4, 3, sym("main"), al_wrap((33 + sd)), al_wrap((33 + sd))],
                                            vec![4, 4, sym("main"), al_wrap((33 + sd)), al_wrap((38 + sd))],
                                            vec![5, 0, sym("main"), al_wrap((38 + sd)), al_wrap((41 + sd))]
                                        ]
                                    )
                                )
                            )
                        ),
                        append(
                            vec![
                                sym("def"),
                                vec!["a", vec![vec![sym("main"), -2, 0]], "x19"],
                                vec!["p", vec![vec![sym("main"), -2, 0]], "x23"],
                                vec!["pb", vec![vec![sym("main"), -1, 0]], "=p"],
                                vec!["pb2", vec![vec![sym("main"), -1, 0]], "=p"]
                            ],
                            if al_truthy(&(sp_attr)) {
                                vec![vec!["w", vec![vec![sym("main"), 16, 0]], "x0"]]
                            } else {
                                None
                            }
                        ),
                        vec![sym("use")],
                        calls_ls
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("val")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("val"), sym("gpr"), 1]],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Build an AIR-bound `-v2` dump testing in-place `(and-bm 0 0 0 2)` copy refinement in A-CSP (`mode`: `'pos`, `'neg-clob`, `'neg-pol`, `'neg-ldur-lie`, `'neg-cmp0-m3`, `'neg-tst-m3`).
// local
fn xav_a64_gfp_csp_inplace_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let clob_p = al_eq(mode, sym("neg-clob"));
    let pol_p = al_eq(mode, sym("neg-pol"));
    let ldur_p = al_eq(mode, sym("neg-ldur-lie"));
    let cmp0_p = al_eq(mode, sym("neg-cmp0-m3"));
    let tst_p = al_eq(mode, sym("neg-tst-m3"));
    let d = (if al_truthy(&(clob_p)) { 1 } else { (if al_truthy(&(cmp0_p)) { 1 } else { 0 }) });
    let guard_ins = (if al_truthy(&(cmp0_p)) { vec![vec![sym("and-bm"), 0, 0, 0, 1], vec![sym("cmp-i"), 0, 0], vec![sym("bcond"), "ne", ".Lno"]] } else { (if al_truthy(&(tst_p)) { vec![vec![sym("tst-bm"), 0, 0, 1], vec![sym("bcond"), "ne", ".Lno"]] } else { vec![
        vec![sym("and-bm"), 0, 0, 0, 2],
        (if al_truthy(&(pol_p)) { vec![sym("cbz"), 0, ".Lno"] } else { vec![sym("cbnz"), 0, ".Lno"] })
    ] }) });
    let minss = append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 48],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("stp-off"), 23, 20, 29, -4],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("mov-rr"), 20, 1],
            (if al_truthy(&(ldur_p)) { vec![sym("ldur-x"), 23, 2, 7] } else { vec![sym("mov-rr"), 23, 0] })
        ],
        (if al_truthy(&(clob_p)) { vec![vec![sym("mov-rr"), 23, 1]] } else { None }),
        guard_ins,
        vec![
            vec![sym("mov-rr"), 0, 20],
            vec![sym("mov-rr"), 1, 20],
            vec![sym("bl"), "rt_b_cons"],
            vec![sym("add-i"), 0, 23, 8],
            vec![sym("ldp-off"), 20, 19, 29, -3],
            vec![sym("ldur-x"), 23, 29, -32],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")],
            vec![sym("lbl"), ".Lno"],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("ldp-off"), 20, 19, 29, -3],
            vec![sym("ldur-x"), 23, 29, -32],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    );
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-gfp-inpl",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                if al_truthy(&(ldur_p)) {
                    vec![vec![sym("n"), sym("val")], vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]]
                } else {
                    vec![vec![sym("n"), sym("val")], vec![sym("a"), sym("val")]]
                },
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    if al_truthy(&(ldur_p)) {
                        vec![vec![sym("n"), sym("val")], vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]]
                    } else {
                        vec![vec![sym("n"), sym("val")], vec![sym("a"), sym("val")]]
                    },
                    vec![sym("="), vec![sym("b0"), sym("i64")], vec![sym("l.val.bits"), sym("n")]],
                    vec![sym("="), vec![sym("t0"), sym("i64")], vec![sym("l.and"), sym("b0"), vec![sym("i"), 7]]],
                    vec![
                        sym("="),
                        vec![sym("c0"), sym("b1")],
                        vec![(if al_truthy(&(pol_p)) { sym("l.ne") } else { sym("l.eq") }), sym("t0"), vec![sym("i"), 0]]
                    ],
                    vec![sym("br"), sym("c0"), sym("ok"), sym("no")]
                ],
                vec![
                    sym("block"),
                    sym("ok"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("b1"), sym("i64")], vec![sym("l.val.bits"), sym("n")]],
                    vec![sym("="), vec![sym("b2"), sym("i64")], vec![sym("l.add"), sym("b1"), vec![sym("i"), 8]]],
                    vec![
                        sym("="),
                        vec![sym("v"), sym("val")],
                        vec![sym("l.fix.word"), sym("b2")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("block"),
                    sym("no"),
                    None,
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), None]],
                    vec![sym("ret"), sym("z")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                64,
                true,
                minss,
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        2,
                        6,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![0, 0, sym("main"), 9, al_wrap((10 + d))],
                            vec![0, 1, sym("main"), al_wrap((10 + d)), al_wrap((11 + d))],
                            vec![0, 2, sym("main"), al_wrap((11 + d)), al_wrap((11 + d))],
                            vec![0, 3, sym("main"), al_wrap((11 + d)), al_wrap((12 + d))],
                            vec![1, 0, sym("main"), al_wrap((12 + d)), al_wrap((15 + d))],
                            vec![1, 1, sym("main"), al_wrap((15 + d)), al_wrap((15 + d))],
                            vec![1, 2, sym("main"), al_wrap((15 + d)), al_wrap((16 + d))],
                            vec![1, 3, sym("main"), al_wrap((16 + d)), al_wrap((16 + d))],
                            vec![1, 4, sym("main"), al_wrap((16 + d)), al_wrap((21 + d))],
                            vec![2, 0, sym("main"), al_wrap((21 + d)), al_wrap((23 + d))],
                            vec![2, 1, sym("main"), al_wrap((23 + d)), al_wrap((28 + d))]
                        ],
                        vec![
                            sym("def"),
                            vec!["n", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x20"],
                            vec!["b0", vec![vec![sym("main"), 9, 0]], "x23"],
                            vec!["b1", vec![vec![sym("main"), -1, 0]], "=n"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![al_wrap((14 + d)), vec![sym("air"), 1, 0, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), fname],
                    if al_truthy(&(ldur_p)) {
                        vec![
                            sym("tier2-v1"),
                            vec![
                                sym("sig"),
                                vec![sym("params"), sym("val"), sym("val"), sym("val")],
                                vec![sym("rets"), sym("val")],
                                sym("legacy")
                            ],
                            vec![
                                sym("layout"),
                                vec![0, sym("val"), sym("gpr"), 0],
                                vec![1, sym("val"), sym("gpr"), 1],
                                vec![2, sym("val"), sym("gpr"), 2]
                            ],
                            0,
                            0,
                            vec![sym("entry-copy"), 0, 0],
                            vec![sym("calls")]
                        ]
                    } else {
                        vec![
                            sym("tier2-v1"),
                            vec![
                                sym("sig"),
                                vec![sym("params"), sym("val"), sym("val")],
                                vec![sym("rets"), sym("val")],
                                sym("legacy")
                            ],
                            vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("val"), sym("gpr"), 1]],
                            0,
                            0,
                            vec![sym("entry-copy"), 0, 0],
                            vec![sym("calls")]
                        ]
                    }
                ]
            ]
        ]
    ]
}

/// Build an AIR-bound `-v2` dump testing `orr-r 0 23 24` before in-place `(and-bm 0 0 0 2)` refines both `x23` and `x24`.
// local
fn xav_a64_gfp_csp_inplace_orr_dump(fname: String) -> Vec<Val> {
    let minss = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 64],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("stp-off"), 24, 23, 29, -6],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("mov-rr"), 20, 1],
        vec![sym("mov-rr"), 21, 2],
        vec![sym("mov-rr"), 23, 0],
        vec![sym("mov-rr"), 24, 1],
        vec![sym("orr-r"), 0, 23, 24],
        vec![sym("and-bm"), 0, 0, 0, 2],
        vec![sym("cbnz"), 0, ".Lno"],
        vec![sym("mov-rr"), 0, 21],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("add-r"), 0, 23, 24],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("ldp-off"), 24, 23, 29, -6],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lno"],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("ldp-off"), 24, 23, 29, -6],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-gfp-iorr",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("n"), sym("val")], vec![sym("m"), sym("val")], vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("n"), sym("val")], vec![sym("m"), sym("val")], vec![sym("a"), sym("val")]],
                    vec![sym("="), vec![sym("b0"), sym("i64")], vec![sym("l.val.bits"), sym("n")]],
                    vec![sym("="), vec![sym("b1"), sym("i64")], vec![sym("l.val.bits"), sym("m")]],
                    vec![sym("="), vec![sym("o0"), sym("i64")], vec![sym("l.or"), sym("b0"), sym("b1")]],
                    vec![sym("="), vec![sym("t0"), sym("i64")], vec![sym("l.and"), sym("o0"), vec![sym("i"), 7]]],
                    vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.eq"), sym("t0"), vec![sym("i"), 0]]],
                    vec![sym("br"), sym("c0"), sym("ok"), sym("no")]
                ],
                vec![
                    sym("block"),
                    sym("ok"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("nb"), sym("i64")], vec![sym("l.val.bits"), sym("n")]],
                    vec![sym("="), vec![sym("mb"), sym("i64")], vec![sym("l.val.bits"), sym("m")]],
                    vec![sym("="), vec![sym("s0"), sym("i64")], vec![sym("l.add"), sym("nb"), sym("mb")]],
                    vec![
                        sym("="),
                        vec![sym("v"), sym("val")],
                        vec![sym("l.fix.word"), sym("s0")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("block"),
                    sym("no"),
                    None,
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), None]],
                    vec![sym("ret"), sym("z")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                3,
                80,
                true,
                minss,
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        3,
                        6,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![0, 0, sym("main"), 11, 12],
                            vec![0, 1, sym("main"), 12, 13],
                            vec![0, 2, sym("main"), 13, 14],
                            vec![0, 3, sym("main"), 14, 15],
                            vec![0, 4, sym("main"), 15, 15],
                            vec![0, 5, sym("main"), 15, 16],
                            vec![1, 0, sym("main"), 16, 19],
                            vec![1, 1, sym("main"), 19, 19],
                            vec![1, 2, sym("main"), 19, 19],
                            vec![1, 3, sym("main"), 19, 20],
                            vec![1, 4, sym("main"), 20, 20],
                            vec![1, 5, sym("main"), 20, 26],
                            vec![2, 0, sym("main"), 26, 28],
                            vec![2, 1, sym("main"), 28, 34]
                        ],
                        vec![
                            sym("def"),
                            vec!["n", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["m", vec![vec![sym("main"), -2, 0]], "x20"],
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x21"],
                            vec!["b0", vec![vec![sym("main"), 11, 0]], "x23"],
                            vec!["b1", vec![vec![sym("main"), 12, 0]], "x24"],
                            vec!["nb", vec![vec![sym("main"), -1, 0]], "=n"],
                            vec!["mb", vec![vec![sym("main"), -1, 0]], "=m"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![18, vec![sym("air"), 1, 0, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("val"), sym("val")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![
                            sym("layout"),
                            vec![0, sym("val"), sym("gpr"), 0],
                            vec![1, sym("val"), sym("gpr"), 1],
                            vec![2, sym("val"), sym("gpr"), 2]
                        ],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Build a 2-fn MIR+AIR dump pinning MIR return-mask soundness (`mode`: `'ext-b`, `'nonjt-br`, `'tc-and`, `'csel-pos`,
/// `'csel-neg`, `'cal-lie-hconst`, `'cal-lie-lfw`, `'nilfix-pos`, `'nilfix-neg`, `'pred0-pos`, `'pred0-neg`).
// local
fn xav_a64_mir_retmask_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let snm = concat(fname, "_sib");
    let has_sib = al_eq(mode, sym("tc-and"));
    let cins = (if al_eq(mode, sym("ext-b")) { vec![vec![sym("lbl"), cnm], vec![sym("mov-rr"), 1, 0], vec![sym("b"), "rt_b_cons"]] } else { (if al_eq(mode, sym("nonjt-br")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("cbz"), 0, ".L0"],
        vec![sym("br"), 10],
        vec![sym("lbl"), ".L0"],
        vec![sym("movz"), 0, 8, 0],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("tc-and")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("cbz"), 0, ".L0"],
        vec![sym("b"), snm],
        vec![sym("lbl"), ".L0"],
        vec![sym("movz"), 0, 8, 0],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("csel-pos")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("movz"), 1, 8, 0],
        vec![sym("tst-bm"), 0, 0, 2],
        vec![sym("csel"), 0, 0, 1, "eq"],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("csel-neg")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("movz"), 1, 8, 0],
        vec![sym("tst-bm"), 0, 0, 2],
        vec![sym("csel"), 0, 1, 0, "eq"],
        vec![sym("ret")]
    ] } else { (if (al_eq(mode, sym("cal-lie-hconst")) || al_eq(mode, sym("cal-lie-lfw"))) { vec![vec![sym("lbl"), cnm], vec![sym("ret")]] } else { (if (al_eq(mode, sym("nilfix-pos")) || al_eq(mode, sym("nilfix-neg"))) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("cbz"), 0, ".L0"],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ret")],
        vec![sym("lbl"), ".L0"],
        vec![sym("movz"), 0, 8, 0],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("pred0-pos")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("tst-bm"), 0, 0, 2],
        vec![sym("bcond"), "ne", ".Lno"],
        vec![sym("movz"), 0, 16, 0],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lno"],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("pred0-kill-135")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("movz"), 0, 8, 0],
        vec![sym("tst-bm"), 0, 0, 2],
        vec![sym("bcond"), "ne", ".Lno"],
        vec![sym("movz"), 0, 16, 0],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lno"],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("pred0-kill-139")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("and-bm"), 1, 0, 0, 2],
        vec![sym("movz"), 1, 0, 0],
        vec![sym("cmp-i"), 1, 0],
        vec![sym("movz"), 2, 7, 0],
        vec![sym("movz"), 3, 15, 0],
        vec![sym("csel"), 0, 3, 2, "eq"],
        vec![sym("ret")]
    ] } else { vec![
        vec![sym("lbl"), cnm],
        vec![sym("tst-bm"), 0, 0, 2],
        vec![sym("bcond"), "ne", ".Lno"],
        vec![sym("movz"), 0, 16, 0],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lno"],
        vec![sym("movz"), 0, 16, 0],
        vec![sym("ret")]
    ] }) }) }) }) }) }) }) }) }) });
    let cair = (if al_eq(mode, sym("cal-lie-hconst")) { vec![
        sym("func"),
        string_to_symbol(cnm),
        vec![vec![sym("a"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![vec![sym("a"), sym("val")]],
            vec![sym("="), vec![sym("k"), sym("val")], vec![sym("h.const"), vec![sym("i"), 5]]],
            vec![sym("ret"), sym("k")]
        ]
    ] } else { (if al_eq(mode, sym("cal-lie-lfw")) { vec![
        sym("func"),
        string_to_symbol(cnm),
        vec![vec![sym("a"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![vec![sym("a"), sym("val")]],
            vec![sym("="), vec![sym("b"), sym("i64")], vec![sym("l.val.bits"), sym("a")]],
            vec![
                sym("="),
                vec![sym("v"), sym("val")],
                vec![sym("l.fix.word"), sym("b")],
                vec![sym("attr"), sym("tag0"), true]
            ],
            vec![sym("ret"), sym("v")]
        ]
    ] } else { vec![
        sym("func"),
        string_to_symbol(cnm),
        vec![vec![sym("a"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![sym("block"), sym("entry"), vec![vec![sym("a"), sym("val")]], vec![sym("ret"), sym("a")]]
    ] }) });
    let sair = if al_truthy(&(has_sib)) {
        vec![
            vec![
                sym("func"),
                string_to_symbol(snm),
                vec![vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("entry"), vec![vec![sym("a"), sym("val")]], vec![sym("ret"), sym("a")]]
            ]
        ]
    } else {
        None
    };
    let smir = if al_truthy(&(has_sib)) {
        vec![vec![snm, 0, 16, true, vec![vec![sym("lbl"), snm], vec![sym("ret")]]]]
    } else {
        None
    };
    let minss = (if al_eq(mode, sym("nilfix-pos")) { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("bl"), cnm],
        vec![sym("cmp-i"), 0, 7],
        vec![sym("bcond"), "eq", ".Lskip"],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("lbl"), ".Lskip"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { (if al_truthy(&(member(mode, vec![sym("pred0-pos"), sym("pred0-neg"), sym("pred0-kill-135"), sym("pred0-kill-139")]))) { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("bl"), cnm],
        vec![sym("cmp-i"), 0, 7],
        vec![sym("bcond"), "eq", ".Lskip"],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("lbl"), ".Lskip"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("bl"), cnm],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] }) });
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-mir-rm",
        None,
        append(
            vec![sym("air-module"), sym("m"), cair],
            sair,
            vec![
                vec![
                    sym("func"),
                    string_to_symbol(fname),
                    vec![vec![sym("a"), sym("val")]],
                    sym("->"),
                    vec![sym("val")],
                    vec![sym("attrs")],
                    vec![
                        sym("block"),
                        sym("entry"),
                        vec![vec![sym("a"), sym("val")]],
                        vec![
                            sym("="),
                            vec![sym("r0"), sym("val")],
                            vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("a")]
                        ],
                        vec![
                            sym("="),
                            vec![sym("k"), sym("val")],
                            vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("r0")]
                        ],
                        vec![sym("ret"), sym("k")]
                    ]
                ]
            ]
        ),
        append(vec![vec![cnm, 0, 16, true, cins]], smir, vec![vec![fname, 3, 48, true, minss]])
    ]
}

/// Build a MIR+AIR dump pinning MIR-verified formal `(fix)` parameter & TCB extra-arg GFP soundness (`mode`: `'pos`,
/// `'heap-caller`, `'exported`, `'ataken`, `'entry-backedge`, `'unrooted-cycle`, `'tc-call-kill`, `'tc-store-kill`, `'clofix-kill`).
// local
fn xav_a64_mir_apfix_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let clo_mode = (al_eq(mode, sym("clofix-kill")) || al_eq(mode, sym("clofix-pos")));
    let cnm = (if al_truthy(&(clo_mode)) { concat("xfn_lam_", fname) } else { concat(fname, "_cal") });
    let bnm = concat(fname, "_b");
    let tc_mode = (al_eq(mode, sym("tc-call-kill")) || al_eq(mode, sym("tc-store-kill")));
    let cyc_mode = al_eq(mode, sym("unrooted-cycle"));
    let cattrs = if al_eq(mode, sym("exported")) {
        vec![sym("attrs"), sym("export")]
    } else {
        vec![sym("attrs")]
    };
    let cparams = if al_truthy(&(tc_mode)) {
        vec![
            vec![sym("a0"), sym("val")],
            vec![sym("a1"), sym("val")],
            vec![sym("a2"), sym("val")],
            vec![sym("a3"), sym("val")],
            vec![sym("a4"), sym("val")],
            vec![sym("a5"), sym("val")],
            vec![sym("a6"), sym("val")],
            vec![sym("a7"), sym("val")],
            vec![sym("ex0"), sym("val"), vec![sym("fix")]]
        ]
    } else {
        vec![vec![sym("p"), sym("val"), vec![sym("fix")]]]
    };
    let cins = (if al_truthy(&(tc_mode)) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("ldr-x"), 21, 28, 512],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { (if al_truthy(&(clo_mode)) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("ldur-x"), 21, 9, 36],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("entry-backedge")) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("cbz"), 0, ".Ldone"],
        vec![sym("b"), cnm],
        vec![sym("lbl"), ".Ldone"],
        vec![sym("ret")]
    ] } else { (if al_truthy(&(cyc_mode)) { vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), bnm],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("mov-rr"), 21, 0],
        vec![sym("add-i"), 21, 21, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 21],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] }) }) }) });
    let minss = (if al_eq(mode, sym("tc-call-kill")) { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("movz"), 16, 8, 0],
        vec![sym("str-x"), 16, 28, 512],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 19],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), cnm],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("tc-store-kill")) { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("movz"), 16, 8, 0],
        vec![sym("str-x"), 16, 28, 512],
        vec![sym("str-x"), 19, 28, 512],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), cnm],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { (if al_truthy(&(clo_mode)) { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stp-off"), 16, 16, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("adr-lbl"), 0, cnm],
        vec![sym("movz"), 1, 1, 0],
        vec![sym("movz"), 2, 1, 0],
        vec![sym("movz"), 3, 0, 0],
        vec![sym("bl"), "rt_alloc_clo"],
        vec![sym("stur-x"), 0, 29, -24],
        vec![sym("add-i"), 0, 0, 36],
        vec![sym("movz"), 1, 8, 0],
        vec![sym("bl"), "rt_rem_slot"],
        vec![sym("ldur-x"), 0, 29, -24],
        if al_eq(mode, sym("clofix-kill")) {
            vec![sym("stur-x"), 19, 0, 36]
        } else {
            vec![sym("nop")]
        },
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { (if al_truthy(&(cyc_mode)) { vec![
        vec![sym("lbl"), bnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("movz"), 16, 1, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("bl"), cnm],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] } else { vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("stp-off"), 21, 20, 29, -4],
        vec![sym("mov-rr"), 19, 0],
        if al_eq(mode, sym("heap-caller")) {
            vec![sym("mov-rr"), 0, 19]
        } else {
            vec![sym("movz"), 0, 40, 0]
        },
        (if al_eq(mode, sym("ataken")) { vec![sym("adr-lbl"), 10, cnm] } else { vec![sym("nop")] }),
        vec![sym("bl"), cnm],
        vec![sym("ldp-off"), 20, 19, 29, -3],
        vec![sym("ldur-x"), 21, 29, -32],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ] }) }) }) });
    let mnm = (if al_truthy(&(cyc_mode)) { bnm } else { fname });
    let mparams = if al_truthy(&(cyc_mode)) {
        vec![vec![sym("p"), sym("val"), vec![sym("fix")]]]
    } else {
        vec![vec![sym("a"), sym("val")]]
    };
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-mir-ap",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(cnm),
                cparams,
                sym("->"),
                vec![sym("val")],
                cattrs,
                vec![
                    sym("block"),
                    sym("entry"),
                    None,
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), vec![sym("i"), 0]]],
                    vec![sym("ret"), sym("z")]
                ]
            ],
            vec![
                sym("func"),
                string_to_symbol(mnm),
                mparams,
                sym("->"),
                vec![sym("val")],
                (if al_truthy(&(cyc_mode)) { vec![sym("attrs")] } else { vec![sym("attrs"), sym("export")] }),
                vec![
                    sym("block"),
                    sym("entry"),
                    None,
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), vec![sym("i"), 0]]],
                    vec![sym("ret"), sym("z")]
                ]
            ]
        ],
        vec![
            vec![cnm, 3, 48, true, cins],
            vec![
                mnm,
                (if al_truthy(&(cyc_mode)) { 1 } else { 3 }),
                (if al_truthy(&(cyc_mode)) { 32 } else { 48 }),
                true,
                minss
            ]
        ]
    ]
}

/// Direct unit checks on `xav-a64-gc-mir-fix-mod` (non-JT `br` fail-closed `rpfix == 0`) and fail-closed
/// `xav-a64-csp-clob-flags-p` / `tmap[200]` kill across `adcs`, `cmn-r`, and unknown opcodes.
// local
fn xav_a64_mir_fix_unit_err() -> Option<String> {
    let d = xav_a64_mir_retmask_dump("xfn_mrm_u1", sym("nonjt-br"));
    let lmod = nth(3, d);
    let mfns = nth(4, d);
    let (_ap, rp, _cf) = xav_a64_gc_mir_fix_mod(mfns, lmod, HashMap::new(), xav_rt_strict_noalloc_set());
    let v0: Vec<Val> = vec![sym("unk"); (68) as usize];
    let st0 = map_put(map_put(map_put(v0, 1, sym("gcok")), 3, cons(sym("k"), 8)), 67, xav_a64_csp_tmap_entry(0, HashMap::new()));
    let tm1 = xav_a64_csp_step_tmap(st0, vec![sym("tst-bm"), 1, 0, 2], 1, None, HashMap::new(), HashMap::new());
    let st1 = map_put(st0, 67, tm1);
    let tm_adcs = xav_a64_csp_step_tmap(st1, vec![sym("adcs"), 5, 6, 7], 2, None, HashMap::new(), HashMap::new());
    let tm_cmnr = xav_a64_csp_step_tmap(st1, vec![sym("cmn-r"), 5, 6], 2, None, HashMap::new(), HashMap::new());
    let cx = vec![None, None, HashMap::new(), None, None, None, HashMap::new()];
    let r_adcs = al_at(xav_a64_csp_step_csel(map_put(st1, 67, tm_adcs), vec![sym("csel"), 2, 1, 3, "eq"], 2, cx), 2);
    let r_cmnr = al_at(xav_a64_csp_step_csel(map_put(st1, 67, tm_cmnr), vec![sym("csel"), 2, 1, 3, "eq"], 2, cx), 2);
    let om_f = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), 131, 1), 138, 1), 140, 1), 147, 1), 148, 1), 640, 1), 850, -16), 863, -16);
    let gst0 = xav_a64_gc_mk(
        0,
        true,
        0,
        -1,
        0,
        0,
        0,
        0,
        HashMap::new(),
        HashMap::new(),
        0,
        HashMap::new(),
        1,
        -1,
        0,
        om_f
    );
    let om_29 = map_put(map_put(map_put(HashMap::new(), 129, 6), 131, 1), 134, (xav_bit(29) | xav_bit(30)));
    let b19 = xav_bit(19);
    let b29 = xav_bit(29);
    let b30 = xav_bit(30);
    let m3 = (b19 | (b29 | b30));
    let cs_29 = map_put(map_put(map_put(HashMap::new(), 19, 7), 29, 7), 30, 7);
    let gst29 = xav_a64_gc_mk(
        0,
        true,
        0,
        -1,
        b19,
        m3,
        m3,
        0,
        HashMap::new(),
        cs_29,
        0,
        HashMap::new(),
        0,
        -2,
        m3,
        om_29
    );
    let (_o1, gst_adcs, _e1) = xav_a64_gc_step_inst(
    vec![sym("adcs"), 10, 1, 2],
    gst0,
    0,
    HashMap::new(),
    HashMap::new(),
    HashMap::new(),
    "u",
    0
);
    let (_o2, gst_cmnr, _e2) = xav_a64_gc_step_inst(
    vec![sym("cmn-r"), 10, 1],
    gst0,
    0,
    HashMap::new(),
    HashMap::new(),
    HashMap::new(),
    "u",
    0
);
    let (_o3, gst_m29, _e3) = xav_a64_gc_step_inst(
    vec![sym("mov-rr"), 29, 31],
    gst29,
    0,
    HashMap::new(),
    HashMap::new(),
    HashMap::new(),
    "u",
    0
);
    let (_o4, gst_ldp, _e4) = xav_a64_gc_step_inst(
    vec![sym("ldp-post"), 29, 30, 31, 2],
    gst29,
    0,
    HashMap::new(),
    HashMap::new(),
    HashMap::new(),
    "u",
    0
);
    if (!(al_map_get_or(rp, "xfn_mrm_u1_cal", 0) == 0)) {
        "mir-fix unit: non-JT br callee unexpectedly kept non-zero rpfix"
    } else if (!(al_truthy(&(xav_a64_csp_clob_flags_p(sym("adcs")))) &&
        al_truthy(&(xav_a64_csp_clob_flags_p(sym("cmn-r")))) &&
        al_truthy(&(xav_a64_csp_clob_flags_p(sym("unknown-future-op")))))) {
        "csp flag-clobber unit: adcs/cmn-r/unknown op failed to clobber NZCV"
    } else if ((al_map_get_or(tm1, 200, 0) == 0) ||
        (!(al_map_get_or(tm_adcs, 200, 0) == 0)) ||
        (!(al_map_get_or(tm_cmnr, 200, 0) == 0))) {
        "csp flag-clobber unit: adcs or cmn-r failed to clear tmap[200]"
    } else if (al_eq(r_adcs, sym("tag0")) || al_eq(r_cmnr, sym("tag0"))) {
        "csp flag-clobber unit: csel after adcs/cmn-r unexpectedly yielded tag0"
    } else if ((!((al_at(gst_adcs, 15)).len() == 0)) || (!((al_at(gst_cmnr, 15)).len() == 0))) {
        "gc flag-clobber unit: adcs or cmn-r failed to kill all NZCV om keys"
    } else if ((!((al_at(gst_m29, 9)).len() == 2)) ||
        (!(al_map_get_or(al_at(gst_m29, 9), 19, 0) == 7)) ||
        (!(al_map_get_or(al_at(gst_m29, 9), 30, 0) == 7)) ||
        (!(al_at(gst_m29, 4) == (b19 | b29))) ||
        (!(al_at(gst_m29, 5) == (b19 | b30))) ||
        (!(al_at(gst_m29, 6) == (b19 | b30))) ||
        (!(al_at(gst_m29, 14) == (b19 | b30))) ||
        (!((al_at(gst_m29, 15)).len() == 1)) ||
        (!(al_map_get_or(al_at(gst_m29, 15), 134, 0) == b30))) {
        "gc mov-rr 29 31 unit: failed to update rr/nfx/am/pf/cs/om for x29 while preserving x19/x30"
    } else if ((!((al_at(gst_ldp, 9)).len() == 1)) ||
        (!(al_map_get_or(al_at(gst_ldp, 9), 19, 0) == 7)) ||
        (!(al_at(gst_ldp, 4) == m3)) ||
        (!(al_at(gst_ldp, 5) == b19)) ||
        (!(al_at(gst_ldp, 6) == b19)) ||
        (!(al_at(gst_ldp, 14) == b19)) ||
        (!((al_at(gst_ldp, 15)).len() == 0))) {
        "gc ldp-post 29 30 31 unit: failed to update rr/nfx/am/pf/cs/om for x29/x30 while preserving x19"
    } else {
        None
    }
}

/// Build an AIR-bound `-v2` A-CSP dump with `ngc = 2`, saving `x19` and `x23..x25`, running `body` (on `val` args
/// `x0..x4`) before `rt_b_cons` and a read of `x23` (pins copy-ID collision, `subs-i`/`subs-r`, `csel` `"ne"`, and `csel` `r2` copy-ID).
pub fn xav_a64_csp_r1574_dump(fname: String, body: Vec<Val>) -> Vec<Val> {
    let l = xav_list_len(body);
    let ci = al_wrap((12 + l));
    let ins = append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 48],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("stp-off"), 24, 23, 29, -5],
            vec![sym("stur-x"), 25, 29, -48]
        ],
        append(
            body,
            vec![
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 0, 23],
                vec![sym("lbl"), ".Ldone"],
                vec![sym("ldur-x"), 25, 29, -48],
                vec![sym("ldp-off"), 24, 23, 29, -5],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]
        )
    );
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-csp-r1574",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![
                    vec![sym("a"), sym("val")],
                    vec![sym("b"), sym("val")],
                    vec![sym("c"), sym("val")],
                    vec![sym("d"), sym("val")],
                    vec![sym("e"), sym("val")]
                ],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![
                        vec![sym("a"), sym("val")],
                        vec![sym("b"), sym("val")],
                        vec![sym("c"), sym("val")],
                        vec![sym("d"), sym("val")],
                        vec![sym("e"), sym("val")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("k")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                80,
                true,
                ins,
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        2,
                        7,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![-1, -1, vec![sym("pro")], 1, 10],
                            vec![0, 0, sym("main"), 10, al_wrap((ci + 1))],
                            vec![0, 1, sym("main"), al_wrap((ci + 1)), al_wrap((ci + 9))]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["b", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["c", vec![vec![sym("main"), -2, 0]], "x2"],
                            vec!["d", vec![vec![sym("main"), -2, 0]], "x3"],
                            vec!["e", vec![vec![sym("main"), -2, 0]], "x4"],
                            vec!["k", vec![vec![sym("main"), ci, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![ci, vec![sym("air"), 0, 0, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("val"), sym("val"), sym("val"), sym("val")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![
                            sym("layout"),
                            vec![0, sym("val"), sym("gpr"), 0],
                            vec![1, sym("val"), sym("gpr"), 1],
                            vec![2, sym("val"), sym("gpr"), 2],
                            vec![3, sym("val"), sym("gpr"), 3],
                            vec![4, sym("val"), sym("gpr"), 4]
                        ],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Build a 2-fn `-v2` dump where `cnm` is MIR-verified to return fixnums in `(x0, x1)` (`rpfix = 3`), and `fname` runs
/// Build a 2-fn `-v2` MV-receive negative dump (`mode`: `'heap-csp`, `'heap-gc`, `'low-cnt-gc`, or `'nil-ubfm-csp`).
// local
fn xav_a64_csp_mv_r2_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let mvc = (if al_eq(mode, sym("low-cnt-gc")) { 1 } else { 2 });
    let cins = vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("movz"), 16, 1, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("movz"), 1, 0, 0],
        vec![sym("movz"), 16, mvc, 0],
        vec![sym("str-x"), 16, 28, 216],
        vec![sym("ldr-x"), 16, 29, 0],
        vec![sym("str-x"), 16, 28, 224],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let use_nil = (al_eq(mode, sym("low-cnt-gc")) || al_eq(mode, sym("nil-ubfm-csp")));
    let minss = append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 48],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("stur-x"), 23, 29, -32],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("bl"), cnm],
            vec![sym("ldp-off"), 17, 16, 28, 27],
            vec![sym("cmp-r"), 16, 29],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("ccmp-i"), 17, 1, 4, "eq"],
            if al_truthy(&(use_nil)) {
                vec![sym("csel"), 1, 1, 16, "gt"]
            } else {
                vec![sym("csel"), 1, 1, 19, "gt"]
            },
            vec![sym("str-x"), 31, 28, 224]
        ],
        (if (al_eq(mode, sym("heap-gc")) || al_eq(mode, sym("low-cnt-gc"))) { vec![vec![sym("add-i"), 19, 1, 8]] } else { (if al_eq(mode, sym("nil-ubfm-csp")) { vec![vec![sym("ubfm"), 23, 1, 63, 62]] } else { vec![vec![sym("mov-rr"), 23, 1]] }) }),
        vec![
            vec![sym("movz"), 0, 7, 0],
            vec![sym("movz"), 1, 7, 0],
            vec![sym("bl"), "rt_b_cons"],
            vec![sym("mov-rr"), 0, 23],
            vec![sym("ldur-x"), 23, 29, -32],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    );
    let gc_only = (al_eq(mode, sym("heap-gc")) || al_eq(mode, sym("low-cnt-gc")));
    vec![
        (if al_truthy(&(gc_only)) { sym("xa-air-a64-mir-dump") } else { sym("xa-air-a64-mir-dump-v2") }),
        "a64-csp-mv-r2",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(cnm),
                vec![vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val"), sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")]],
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), vec![sym("i"), 0]]],
                    vec![sym("ret"), sym("z"), sym("z")]
                ]
            ],
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")]],
                    vec![
                        sym("="),
                        vec![vec![sym("r0"), sym("val")], vec![sym("r1"), sym("val")]],
                        vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("a")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("r0"), sym("r0")]
                    ],
                    vec![sym("ret"), sym("r1")]
                ]
            ]
        ],
        if al_truthy(&(gc_only)) {
            vec![vec![cnm, 1, 32, true, cins], vec![fname, 2, 80, true, minss]]
        } else {
            vec![
                vec![
                    cnm,
                    1,
                    32,
                    true,
                    cins,
                    None,
                    vec![
                        sym("ev"),
                        1,
                        vec![
                            sym("csp-v1"),
                            1,
                            5,
                            vec![
                                sym("imap"),
                                vec![sym("fn"), cnm],
                                vec![-1, -1, vec![sym("pro")], 1, 6],
                                vec![0, 0, sym("main"), 6, 7],
                                vec![0, 1, sym("main"), 7, 16]
                            ],
                            vec![sym("def")],
                            vec![sym("use")],
                            vec![sym("calls")]
                        ],
                        vec![sym("air-fn"), cnm],
                        vec![
                            sym("tier2-v1"),
                            vec![
                                sym("sig"),
                                vec![sym("params"), sym("val")],
                                vec![sym("rets"), sym("val"), sym("val")],
                                sym("legacy")
                            ],
                            vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0]],
                            0,
                            0,
                            vec![sym("entry-copy"), 0, 0],
                            vec![sym("calls")]
                        ]
                    ]
                ],
                vec![
                    fname,
                    2,
                    80,
                    true,
                    minss,
                    None,
                    vec![
                        sym("ev"),
                        1,
                        vec![
                            sym("csp-v1"),
                            2,
                            7,
                            vec![
                                sym("imap"),
                                vec![sym("fn"), fname],
                                vec![-1, -1, vec![sym("pro")], 1, 9],
                                vec![0, 0, sym("main"), 9, 18],
                                vec![0, 1, sym("main"), 18, 22],
                                vec![0, 2, sym("main"), 22, 28]
                            ],
                            vec![
                                sym("def"),
                                vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                                vec!["r0", vec![vec![sym("main"), 11, 0]], "x0"],
                                vec!["r1", vec![vec![sym("main"), 16, 1]], "x1"],
                                vec!["k", vec![vec![sym("main"), 21, 0]], "x0"]
                            ],
                            vec![sym("use")],
                            vec![
                                sym("calls"),
                                vec![11, vec![sym("air"), 0, 0, sym("main")], 0],
                                vec![21, vec![sym("air"), 0, 1, sym("main")], 1]
                            ]
                        ],
                        vec![sym("air-fn"), fname],
                        vec![
                            sym("tier2-v1"),
                            vec![sym("sig"), vec![sym("params"), sym("val")], vec![sym("rets"), sym("val")], sym("legacy")],
                            vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0]],
                            0,
                            0,
                            vec![sym("entry-copy"), 0, 0],
                            vec![sym("calls")]
                        ]
                    ]
                ]
            ]
        }
    ]
}

/// Build a framed AArch64 GC-R14 dump proving `om[138]` (`cmp-i 0 7`) is killed by `mid` (`mov-rr 0 1`, `adds-i`, `adcs`, etc.) before `bcond eq`.
// local
fn xav_a64_gc_om138_dump(fname: String, mid: Vec<Val>) -> Vec<Val> {
    let ins = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("cmp-i"), 0, 7],
        mid,
        vec![sym("bcond"), "eq", ".Leq"],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("b"), ".Lend"],
        vec![sym("lbl"), ".Leq"],
        vec![sym("cmp-i"), 0, 7],
        vec![sym("bcond"), "eq", ".Lend"],
        vec![sym("add-i"), 19, 0, 8],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("lbl"), ".Lend"],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-test",
        None,
        None,
        vec![vec![fname, 2, 80, true, ins, None, xav_a64_csp_t_ev(ins)]]
    ]
}

/// Build a framed AArch64 GC-R14 MV-receive dump testing `ldp-post 29 30 31 2` killing `om[129]`/`om[131]` before `cmp-r 16 29; ccmp-i; csel`.
// local
fn xav_a64_gc_mv_x29_dump(fname: String) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let cins = vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("movz"), 16, 1, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("movz"), 1, 0, 0],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("str-x"), 16, 28, 216],
        vec![sym("ldr-x"), 16, 29, 0],
        vec![sym("str-x"), 16, 28, 224],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let minss = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("bl"), cnm],
        vec![sym("ldp-off"), 17, 16, 28, 27],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("cmp-r"), 16, 29],
        vec![sym("movz"), 15, 7, 0],
        vec![sym("ccmp-i"), 17, 1, 4, "eq"],
        vec![sym("csel"), 1, 1, 15, "gt"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("add-i"), 19, 1, 8],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-gc-mv-x29",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(cnm),
                vec![vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val"), sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")]],
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), vec![sym("i"), 0]]],
                    vec![sym("ret"), sym("z"), sym("z")]
                ]
            ],
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")]],
                    vec![
                        sym("="),
                        vec![vec![sym("r0"), sym("val")], vec![sym("r1"), sym("val")]],
                        vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("a")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("r0"), sym("r0")]
                    ],
                    vec![sym("ret"), sym("r1")]
                ]
            ]
        ],
        vec![vec![cnm, 1, 32, true, cins], vec![fname, 2, 80, true, minss]]
    ]
}

/// Build a framed AArch64 GC-R14 dump calling `rt_w1d_u64_to_val` with `x0` loaded via `(movz 0 imm sh)`, then adding 8 into GC slot `[x29-24]`.
// local
fn xav_a64_gc_u60_dump(fname: String, imm: i64, sh: i64) -> Vec<Val> {
    let ins = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("movz"), 0, imm, sh],
        vec![sym("bl"), "rt_w1d_u64_to_val"],
        vec![sym("add-i"), 0, 0, 8],
        vec![sym("stur-x"), 0, 29, -24],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-test",
        None,
        None,
        vec![vec![fname, 2, 80, true, ins, None, xav_a64_csp_t_ev(ins)]]
    ]
}

/// Positive AArch64 fixtures for `l.select` + entry-guard GFP fixnum returns, PWF wrapper, in-place `and-bm` A-CSP,
/// and pure-MIR verified return-mask / formal-param / `csel` / `nil|fix` / `pred0-fix` / `u60` controls.
pub fn xav_a64_pos_gfp_guard_cases() -> Vec<Val> {
    vec![
        vec!["a64-pos-gc-lsel-fixret", None, xav_a64_gfp_gc_lsel_dump("xfn_gfp_ls_p", sym("pos"))],
        vec!["a64-pos-gc-entry-guard-fixret", None, xav_a64_gfp_gc_guard_dump("xfn_gfp_gr_p", sym("pos"))],
        vec!["a64-pos-csp-ptw-guard", None, xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_p", sym("pos"))],
        vec!["a64-pos-csp-inplace-andbm", None, xav_a64_gfp_csp_inplace_dump("xfn_gfp_in_p", sym("pos"))],
        vec!["a64-pos-csp-inplace-orr", None, xav_a64_gfp_csp_inplace_orr_dump("xfn_gfp_io_p")],
        vec!["a64-pos-mir-csel-eq-pol", None, xav_a64_mir_retmask_dump("xfn_mrm_p1", sym("csel-pos"))],
        vec!["a64-pos-mir-nilfix-guarded", None, xav_a64_mir_retmask_dump("xfn_mrm_p2", sym("nilfix-pos"))],
        vec!["a64-pos-mir-pred0-guarded", None, xav_a64_mir_retmask_dump("xfn_mrm_p3", sym("pred0-pos"))],
        vec!["a64-pos-mir-apfix-verified", None, xav_a64_mir_apfix_dump("xfn_map_p1", sym("pos"))],
        vec!["a64-pos-mir-clofix-verified", None, xav_a64_mir_apfix_dump("xfn_map_p2", sym("clofix-pos"))],
        vec!["a64-pos-gc-u60-rt-u64-to-val", None, xav_a64_gc_u60_dump("xfn_u60_p1", 4095, 3)]
    ]
}

/// Negative AArch64 fixtures for non-fixnum `l.select` arms, non-trap/handler/wrong-polarity/mask/const guards,
/// GC/safepoint-attr in PWF wrapper, safepoint before PTW guard, clobbered/inverted/ldur-lie/wrong-mask in-place `tmap`,
/// return-mask fail-closed paths (external `b`, non-JT `br`, tail-call AND, `csel` polarity, AIR lies, `nil|fix`/`pred0`),
/// formal-param GFP roots/back-edges/cycles/TC-slot kills/closure store kills, and `x16` live across `.Ltm_*`.
pub fn xav_a64_neg_gfp_guard_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-gc-lsel-param-arm",
            None,
            xav_a64_gfp_gc_lsel_dump("xfn_gfp_ls_n1", sym("neg-param")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-lsel-nil-arm",
            None,
            xav_a64_gfp_gc_lsel_dump("xfn_gfp_ls_n2", sym("neg-nil")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-guard-notrap",
            None,
            xav_a64_gfp_gc_guard_dump("xfn_gfp_gr_n1", sym("neg-notrap")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-guard-handler",
            None,
            xav_a64_gfp_gc_guard_dump("xfn_gfp_gr_n2", sym("neg-hdl")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-guard-polarity",
            None,
            xav_a64_gfp_gc_guard_dump("xfn_gfp_gr_n3", sym("neg-pol")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-guard-const2",
            None,
            xav_a64_gfp_gc_guard_dump("xfn_gfp_gr_n4", sym("neg-k2")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-guard-mask3",
            None,
            xav_a64_gfp_gc_guard_dump("xfn_gfp_gr_n5", sym("neg-m3")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-csp-ptw-gc-wrap",
            None,
            xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_n1", sym("neg-gc-wrap")),
            "val p live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-csp-ptw-nogc-sp-attr",
            None,
            xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_n2", sym("neg-nogc-sp-attr")),
            "val p live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-csp-ptw-sp-before-guard",
            None,
            xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_n3", sym("neg-sp-before-guard")),
            "val p live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-csp-ptw-const2",
            None,
            xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_n4", sym("neg-k2")),
            "val p live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-csp-ptw-mask3",
            None,
            xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_n5", sym("neg-m3")),
            "val p live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-csp-ptw-polarity",
            None,
            xav_a64_gfp_csp_ptw_dump("xfn_gfp_ptw_n6", sym("neg-pol")),
            "val p live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-csp-inplace-clob",
            None,
            xav_a64_gfp_csp_inplace_dump("xfn_gfp_in_n1", sym("neg-clob")),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-csp-inplace-pol",
            None,
            xav_a64_gfp_csp_inplace_dump("xfn_gfp_in_n2", sym("neg-pol")),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-csp-inplace-ldur-lie",
            None,
            xav_a64_gfp_csp_inplace_dump("xfn_gfp_in_n3", sym("neg-ldur-lie")),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-csp-tmap-cmp0-mask3",
            None,
            xav_a64_gfp_csp_inplace_dump("xfn_gfp_in_n4", sym("neg-cmp0-m3")),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-csp-tmap-tst-mask3",
            None,
            xav_a64_gfp_csp_inplace_dump("xfn_gfp_in_n5", sym("neg-tst-m3")),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-mir-retmask-ext-b",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n1", sym("ext-b")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-retmask-nonjt-br",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n2", sym("nonjt-br")),
            "unvalidated indirect branch br x10"
        ],
        vec![
            "a64-neg-mir-retmask-tc-and",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n3", sym("tc-and")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-csel-polarity",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n4", sym("csel-neg")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-cal-lie-hconst",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n5", sym("cal-lie-hconst")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-cal-lie-lfixword",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n6", sym("cal-lie-lfw")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-nilfix-untested",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n7", sym("nilfix-neg")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-pred0-false-arm",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n8", sym("pred0-neg")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-apfix-heap-caller",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n1", sym("heap-caller")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-apfix-exported-root",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n2", sym("exported")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-apfix-ataken",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n3", sym("ataken")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-apfix-entry-backedge",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n4", sym("entry-backedge")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-apfix-unrooted-cycle",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n5", sym("unrooted-cycle")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-tcslot-call-kill",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n6", sym("tc-call-kill")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-tcslot-store-kill",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n7", sym("tc-store-kill")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mir-clofix-store-kill",
            None,
            xav_a64_mir_apfix_dump("xfn_map_n8", sym("clofix-kill")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-mv-epi-x16-lbl",
            None,
            {
                let ins = vec![
                    vec![sym("lbl"), "xfn_gfp_mv16"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 16],
                    vec![sym("movz"), 16, 1, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("cbz"), 0, ".Ltm_bad"],
                    vec![sym("movz"), 0, 8, 0],
                    vec![sym("lbl"), ".Ltm_bad"],
                    vec![sym("str-x"), 16, 28, 216],
                    vec![sym("ldr-x"), 16, 29, 0],
                    vec![sym("str-x"), 16, 28, 224],
                    vec![sym("ldur-x"), 19, 29, -16],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ];
                vec![
                    sym("xa-air-a64-mir-dump-v2"),
                    "a64-gfp-mv16",
                    None,
                    vec![
                        sym("air-module"),
                        sym("m"),
                        vec![
                            sym("func"),
                            sym("xfn_gfp_mv16"),
                            vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                            sym("->"),
                            vec![sym("val"), sym("val")],
                            vec![sym("attrs")],
                            vec![
                                sym("block"),
                                sym("entry"),
                                vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                                vec![sym("="), vec![sym("b0"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.eq"), sym("b0"), vec![sym("i"), 0]]],
                                vec![sym("br"), sym("c0"), sym("b1"), sym("b2")]
                            ],
                            vec![
                                sym("block"),
                                sym("b2"),
                                None,
                                vec![
                                    sym("="),
                                    vec![sym("k"), sym("val")],
                                    vec![sym("h.const"), vec![sym("i"), 1]],
                                    vec![sym("facts"), sym("fix")]
                                ],
                                vec![sym("ret"), sym("k"), sym("y")]
                            ],
                            vec![sym("block"), sym("b1"), None, vec![sym("ret"), sym("x"), sym("y")]]
                        ]
                    ],
                    vec![
                        vec![
                            "xfn_gfp_mv16",
                            1,
                            32,
                            true,
                            ins,
                            None,
                            vec![
                                sym("ev"),
                                1,
                                vec![
                                    sym("csp-v1"),
                                    1,
                                    5,
                                    vec![
                                        sym("imap"),
                                        vec![sym("fn"), "xfn_gfp_mv16"],
                                        vec![0, 0, sym("main"), 6, 7],
                                        vec![0, 1, sym("main"), 7, 7],
                                        vec![0, 2, sym("main"), 7, 8],
                                        vec![1, 0, sym("main"), 8, 9],
                                        vec![1, 1, sym("main"), 9, 9],
                                        vec![2, 0, sym("main"), 9, 17]
                                    ],
                                    vec![
                                        sym("def"),
                                        vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                                        vec!["y", vec![vec![sym("main"), -2, 0]], "x1"]
                                    ],
                                    vec![sym("use")],
                                    vec![sym("calls")]
                                ],
                                vec![sym("air-fn"), "xfn_gfp_mv16"],
                                vec![
                                    sym("tier2-v1"),
                                    vec![
                                        sym("sig"),
                                        vec![sym("params"), sym("val"), sym("val")],
                                        vec![sym("rets"), sym("val"), sym("val")],
                                        sym("legacy")
                                    ],
                                    vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("val"), sym("gpr"), 1]],
                                    0,
                                    0,
                                    vec![sym("entry-copy"), 0, 0],
                                    vec![sym("calls")]
                                ]
                            ]
                        ]
                    ]
                ]
            },
            "x16 read after a call clobbered it"
        ],
        vec![
            "a64-csp-neg-mv-csel-heap-r2",
            None,
            xav_a64_csp_mv_r2_dump("xfn_mvr2_n1", sym("heap-csp")),
            "val r1 live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-neg-gc-mv-csel-heap-r2",
            None,
            xav_a64_csp_mv_r2_dump("xfn_mvr2_n2", sym("heap-gc")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-neg-gc-mv-csel-unproven-count",
            None,
            xav_a64_csp_mv_r2_dump("xfn_mvr2_n3", sym("low-cnt-gc")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-csp-neg-mv-csel-nil-ubfm",
            None,
            xav_a64_csp_mv_r2_dump("xfn_mvr2_n4", sym("nil-ubfm-csp")),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-andbm-ptr-src",
            None,
            xav_a64_csp_r1574_dump("xfn_abptr_n1", vec![vec![sym("mov-rr"), 19, 0], vec![sym("and-bm"), 23, 19, 61, 60]]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-andrlsl-ptr-src",
            None,
            xav_a64_csp_r1574_dump("xfn_arlptr_n1", vec![vec![sym("mov-rr"), 19, 0], vec![sym("and-r-lsl"), 23, 19, 1, 3]]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-ubfm-ptr-src",
            None,
            xav_a64_csp_r1574_dump("xfn_ubptr_n1", vec![vec![sym("mov-rr"), 19, 0], vec![sym("ubfm"), 23, 19, 61, 60]]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-addsr-clobs-flags",
            None,
            xav_a64_csp_r1574_dump("xfn_addsr_n1", vec![
                vec![sym("mov-rr"), 23, 0],
                vec![sym("tst-bm"), 23, 0, 2],
                vec![sym("adds-r"), 10, 1, 2],
                vec![sym("movz"), 11, 8, 0],
                vec![sym("csel"), 23, 23, 11, "eq"]
            ]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-gc-om138-x0-overwrite",
            None,
            xav_a64_gc_om138_dump("xfn_om138_n1", vec![sym("mov-rr"), 0, 1]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-neg-gc-addsi-clobs-om138",
            None,
            xav_a64_gc_om138_dump("xfn_om138_n2", vec![sym("adds-i"), 10, 1, 0]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-neg-gc-addsr-clobs-om138",
            None,
            xav_a64_gc_om138_dump("xfn_om138_n3", vec![sym("adds-r"), 10, 1, 2]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-neg-gc-mv-csel-x29-epilogue",
            None,
            xav_a64_gc_mv_x29_dump("xfn_mvx29_n1"),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-neg-gc-pred0-kill-om135",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n9", sym("pred0-kill-135")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-neg-gc-pred0-kill-om139",
            None,
            xav_a64_mir_retmask_dump("xfn_mrm_n10", sym("pred0-kill-139")),
            "R1 violation: raw unboxed value in callee-saved GC root reg x21"
        ],
        vec![
            "a64-csp-neg-subsi-clobs-flags",
            None,
            xav_a64_csp_r1574_dump("xfn_subsi_n1", vec![
                vec![sym("mov-rr"), 23, 0],
                vec![sym("tst-bm"), 23, 0, 2],
                vec![sym("subs-i"), 10, 1, 8],
                vec![sym("movz"), 11, 8, 0],
                vec![sym("csel"), 23, 23, 11, "eq"]
            ]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-subsr-clobs-flags",
            None,
            xav_a64_csp_r1574_dump("xfn_subsr_n1", vec![
                vec![sym("mov-rr"), 23, 0],
                vec![sym("tst-bm"), 23, 0, 2],
                vec![sym("subs-r"), 10, 1, 2],
                vec![sym("movz"), 11, 8, 0],
                vec![sym("csel"), 23, 23, 11, "eq"]
            ]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-csel-ne-polarity",
            None,
            xav_a64_csp_r1574_dump("xfn_csne_n1", vec![
                vec![sym("mov-rr"), 23, 0],
                vec![sym("tst-bm"), 23, 0, 2],
                vec![sym("movz"), 11, 8, 0],
                vec![sym("csel"), 23, 11, 23, "eq"]
            ]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-csel-copyid-r2-mismatch",
            None,
            xav_a64_csp_r1574_dump("xfn_cscid_n1", vec![
                vec![sym("mov-rr"), 23, 0],
                vec![sym("mov-rr"), 24, 0],
                vec![sym("mov-rr"), 25, 1],
                vec![sym("cmp-i"), 2, 0],
                vec![sym("csel"), 23, 24, 25, "eq"],
                vec![sym("and-bm"), 11, 24, 0, 2],
                vec![sym("cbnz"), 11, ".Ldone"]
            ]),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-neg-gc-u60-boundary-2p60",
            None,
            xav_a64_gc_u60_dump("xfn_u60_n1", 4096, 3),
            "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons"
        ]
    ]
}

/// Real-compile AArch64 `-v2` backend regression kernels: 7-value MV tail-merge `x16` discipline (`src/xa_be_a64_asm_a.aln`),
/// `mat-mul-t-loop` same-imm `own-source`, and `os-ui-derive-shape-ok-p` `csel` cascade monotonicity (`src/xa_be_a64_peep.aln`).
// local
fn xav_a64_gfp_real_src() -> String {
    concat("(def mv7-cal ((x i64)) -> (values i64 i64 i64 i64 i64 i64 i64)\n", "  (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6)))\n", "(def mv7-wrap ((f i64) (x i64)) -> (values i64 i64 i64 i64 i64 i64 i64)\n", "  (if (fx= f 0)\n", "    (bind (a b c d e g h) (mv7-cal x)\n", "      (if (fx= a 0) (values -1 b c d e g h) (values a b c d e g h)))\n", "    (bind (a b c d e g h) (mv7-cal (fx+ x 1))\n", "      (if (fx= a 0) (values -1 b c d e g h) (values a b c d e g h)))))\n", "(def- tile4 ((a f64-vec) (b f64-vec) (out !f64-vec) (ia i64) (ib i64) (st i64) (idx i64) (rem i64) (s0 f64) (s1 f64) (s2 f64) (s3 f64)) -> !f64-vec\n", "  (if (fx<= rem 0)\n", "    (f64-vec-set (f64-vec-set (f64-vec-set (f64-vec-set out idx s0) (fx+ idx 1) s1) (fx+ idx 2) s2) (fx+ idx 3) s3)\n", "    (tile4 a b out (fx+ ia 1) (fx+ ib 1) st idx (fx- rem 1) (f64+ s0 (f64-vec-ref a ia)) (f64+ s1 (f64-vec-ref b ib)) s2 s3)))\n", "(def- dot1 ((a f64-vec) (b f64-vec) (ia i64) (ib i64) (rem i64) (s f64)) -> f64\n", "  (if (fx<= rem 0) s (dot1 a b (fx+ ia 1) (fx+ ib 1) (fx- rem 1) (f64+ s (f64* (f64-vec-ref a ia) (f64-vec-ref b ib))))))\n", "(def- mul-t-lp ((a f64-vec) (b f64-vec) (out !f64-vec) (rows i64) (inner i64) (cols i64) (r i64) (roff i64) (c i64) (coff i64) (idx i64)) -> f64-vec\n", "  (cond\n", "    ((fx>= r rows) out)\n", "    ((fx>= c cols) (mul-t-lp a b out rows inner cols (fx+ r 1) (fx+ roff inner) 0 0 idx))\n", "    ((fx<= (fx+ c 4) cols)\n", "     (mul-t-lp a b (tile4 a b out roff coff inner idx inner 0.0 0.0 0.0 0.0) rows inner cols r roff (fx+ c 4) (fx+ coff (fxshl inner 2)) (fx+ idx 4)))\n", "    (t (let ((d (dot1 a b roff coff inner 0.0)))\n", "         (mul-t-lp a b (f64-vec-set out idx d) rows inner cols r roff (fx+ c 1) (fx+ coff inner) (fx+ idx 1))))))\n", "(def- flg-p ((x i64)) -> bool (or (fx= x 0) (fx= x 1)))\n", "(def- in-p ((x i64) (lo i64) (hi i64)) -> bool (and (fx>= x lo) (fx<= x hi)))\n", "(def- ts-p ((ts i64)) -> bool (and (fx>= ts 0) (fx<= ts 4503599627370495)))\n", "(def- derive-shape-ok ((p-cap-kind i64) (p-kind i64) (p-rights i64) (p-in-mask i64) (p-depth i64) (p-flags i64) (p-lease i64)\n", "                       (c-rights i64) (c-in-mask i64) (c-depth i64) (c-flags i64) (c-lease i64) (tgt-holder i64)\n", "                       (tgt-untrusted i64) (tgt-live i64) (tgt-allowed i64) (dom-slots i64) (quarantined i64)) -> bool\n", "  (and (in-p p-cap-kind 0 5) (in-p p-kind 0 5) (in-p p-rights 0 15) (in-p c-rights 0 15)\n", "       (in-p p-in-mask 0 31) (in-p c-in-mask 0 31) (in-p p-depth 0 2) (in-p c-depth 0 2)\n", "       (in-p p-flags 0 7) (in-p c-flags 0 7) (ts-p p-lease) (ts-p c-lease)\n", "       (in-p tgt-holder 0 4) (flg-p tgt-untrusted) (flg-p tgt-live) (flg-p tgt-allowed) (ts-p dom-slots) (flg-p quarantined)\n", "       (fx= p-cap-kind 1) (or (fx= p-kind 0) (fx= p-kind 1)) (fx= (fxand p-rights 2) 2) (fx= p-flags 0)\n", "       (fx= (fxand c-rights p-rights) c-rights) (fx= (fxand c-in-mask p-in-mask) c-in-mask)\n", "       (fx<= p-depth 1) (fx= c-depth (fx+ p-depth 1))\n", "       (or (fx= p-lease 0) (and (fx>= c-lease 1) (fx<= c-lease p-lease)))\n", "       (or (fx= tgt-holder 3) (fx= tgt-holder 4))\n", "       (if (fx= tgt-untrusted 1) (fx= tgt-holder 4) (not (fx= tgt-holder 4)))\n", "       (fx= tgt-live 1) (fx= tgt-allowed 1) (fx< dom-slots 128) (fx= quarantined 0) (fx= (fxand c-flags 3) 0)\n", "       (if (fx= tgt-untrusted 1) (and (fx= (fxand c-rights 14) 0) (fx= c-in-mask 0) (fx= (fxand c-flags 4) 4)) (fx= c-flags 0))))\n", "(def derive-wrap ((f i64) (p-cap-kind i64) (p-kind i64) (p-rights i64) (p-in-mask i64) (p-depth i64) (p-flags i64) (p-lease i64)\n", "                  (c-rights i64) (c-in-mask i64) (c-depth i64) (c-flags i64) (c-lease i64) (tgt-holder i64)\n", "                  (tgt-untrusted i64) (tgt-live i64) (tgt-allowed i64) (dom-slots i64) (quarantined i64)) -> bool\n", "  (if (fx= f 0)\n", "    (derive-shape-ok p-cap-kind p-kind p-rights p-in-mask p-depth p-flags p-lease c-rights c-in-mask c-depth c-flags c-lease tgt-holder tgt-untrusted tgt-live tgt-allowed dom-slots quarantined)\n", "    (derive-shape-ok p-cap-kind p-kind p-rights p-in-mask p-depth p-flags p-lease c-rights c-in-mask c-depth c-flags c-lease tgt-holder tgt-untrusted tgt-live tgt-allowed dom-slots 0)))\n", "(def main ((r i64) (k i64) (c i64)) -> i64\n", "  (bind (a _b _c _d _e _g _h) (mv7-wrap 0 5)\n", "    (let* ((ma (f64-vec-make 16 1.0)) (mb (f64-vec-make 16 1.0))\n", "           (v (mul-t-lp ma mb (f64-vec-make 16 0.0) r k c 0 0 0 0 0))\n", "           (ok (if (derive-wrap 0 1 0 3 1 0 0 0 1 1 1 0 0 3 0 1 1 0 0) 1 0)))\n", "      (fx+ a (fx+ ok (f64-vec-len v))))))\n", "(main 4 4 4)\n")
}

/// Real-compile AArch64 `-v2` A-CSP regression kernels reduced from `regex_test` `xfn_923` (PTW guard) and `control_test` `xfn_273` (in-place `and-bm`).
// local
fn xav_a64_gfp_real_src_b() -> String {
    concat("(def- copy-leaves ((mem !i32-vec) (i i64) (end i64) (st2 i64) (g2 i64) (nw i64) (nn i64)) -> !i32-vec\n", "  (if (fx>= i end) (put mem 31 nn)\n", "    (let* ((q (at mem i)) (si (fx+ st2 q)))\n", "      (if (fx= (at mem si) g2)\n", "        (copy-leaves mem (fx+ i 1) end st2 g2 nw nn)\n", "        (copy-leaves (put (put mem si g2) (fx+ nw nn) q) (fx+ i 1) end st2 g2 nw (fx+ nn 1))))))\n", "(def run-leaves ((v !i32-vec) (st2 i64) (f i64)) -> i64\n", "  (let* ((nw (at v 25)) (nn (at v 31))\n", "         (ko0 (fx+ (i32-vec-ref v 28) (i32-vec-ref v 27)))\n", "         (kn0 (i32-vec-ref v 29)) (g2 (i32-vec-ref v 30))\n", "         ((v2 !i32-vec) (if (fx= f 0)\n", "                          (copy-leaves v (fx+ ko0 1) (fx- (fx+ ko0 kn0) 1) st2 g2 nw nn)\n", "                          (copy-leaves v (fx+ ko0 2) (fx+ ko0 kn0) st2 g2 nw nn))))\n", "    (i32-vec-ref v2 31)))\n", "(def bounded-int? ((x int) (lo int) (hi int)) -> bool (and (fixnump x) (>= x lo) (<= x hi)))\n", "(def lane-i ((x int)) -> i64 (if (fixnump x) x -1))\n", "(def- eye-lp ((out !f64-vec) (i i64) (n i64) (step i64)) -> f64-vec\n", "  (if (fx>= i n) out (eye-lp (f64-vec-set out (fx* i step) 1.0) (fx+ i 1) n step)))\n", "(def mat-eye-k ((n int)) -> f64-vec\n", "  (if (not (bounded-int? n 1 5792)) (f64-vec-make 0 0.0)\n", "    (let ((ni (lane-i n))) (eye-lp (f64-vec-make (fx* ni ni) 0.0) 0 ni (fx+ ni 1)))))\n", "(def main () -> i64 (fx+ (run-leaves (i32-vec-make 64 0) 8 0) (f64-vec-len (mat-eye-k 4))))\n", "(main)\n")
}

/// Compile and verify the MV-epilogue, `own-source`, `os_*` `csel`, PTW, and in-place `and-bm` real-dump kernels at `-O1` and `-O2` under `--strict-binding`.
// local
// !caps: (!fs !exec !try)
fn xav_a64_gfp_run_real(comp: String, td: String, rt_a: Vec<Val>) -> Val {
    let d1 = xav_a64_csp_real_dump(comp, td, "a64_gfp_real_o1", xav_a64_gfp_real_src(), None);
    let d2 = xav_a64_csp_real_dump(comp, td, "a64_gfp_real_o2", xav_a64_gfp_real_src(), true);
    let d3 = xav_a64_csp_real_dump(comp, td, "a64_gfp_realb_o1", xav_a64_gfp_real_src_b(), None);
    let d4 = xav_a64_csp_real_dump(comp, td, "a64_gfp_realb_o2", xav_a64_gfp_real_src_b(), true);
    if stringp(d1) {
        d1
    } else if stringp(d2) {
        d2
    } else if stringp(d3) {
        d3
    } else if stringp(d4) {
        d4
    } else {
        let (okp, np, errp) = xav_a64_run_pos_loop(vec![
    vec!["a64-gfp-real-o1", None, d1],
    vec!["a64-gfp-real-o2", None, d2],
    vec!["a64-gfp-realb-o1", None, d3],
    vec!["a64-gfp-realb-o2", None, d4]
], xav_a64_csp_strict_tbls(rt_a), rt_a, 0);
        if okp.is_none() {
            errp
        } else {
            np
        }
    }
}

/// Build an A-CSP dump exercising chained `l.select` with CSE-shared `h.const t`/`h.const nil` registers (`mode`: `'ok`,
/// `'wrong-const`, or `'wrong-outer`).
// local
fn xav_a64_csp_lsel_cse_dump(fname: String, mode: Symbol) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-lsel-cse",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("i64")]],
                    vec![sym("="), vec![sym("vt1"), sym("val")], vec![sym("h.const"), true]],
                    vec![sym("="), vec![sym("vn1"), sym("val")], vec![sym("h.const"), None]],
                    vec![sym("="), vec![sym("vz"), sym("val")], vec![sym("h.const"), vec![sym("i"), 0]]],
                    vec![sym("="), vec![sym("vt2"), sym("val")], vec![sym("h.const"), true]],
                    vec![sym("="), vec![sym("vn2"), sym("val")], vec![sym("h.const"), None]],
                    vec![sym("="), vec![sym("c1"), sym("b1")], vec![sym("l.eq"), sym("x"), vec![sym("i"), 8]]],
                    vec![
                        sym("="),
                        vec![sym("s1"), sym("val")],
                        vec![sym("l.select"), sym("c1"), sym("vt1"), sym("vn2")]
                    ],
                    vec![sym("="), vec![sym("c2"), sym("b1")], vec![sym("l.eq"), sym("x"), vec![sym("i"), 16]]],
                    vec![
                        sym("="),
                        vec![sym("s2"), sym("val")],
                        vec![sym("l.select"), sym("c2"), sym("vt2"), sym("vn2")]
                    ],
                    vec![sym("="), vec![sym("c3"), sym("b1")], vec![sym("l.eq"), sym("x"), vec![sym("i"), 24]]],
                    vec![sym("="), vec![sym("s3"), sym("val")], vec![sym("l.select"), sym("c3"), sym("s1"), sym("s2")]],
                    vec![sym("ret"), sym("s3")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                0,
                0,
                None,
                vec![
                    vec![sym("lbl"), fname],
                    vec![sym("adr-ldr-x"), 2, "rt_val_t"],
                    vec![sym("movz"), 4, 7, 0],
                    vec![sym("movz"), 5, 0, 0],
                    vec![sym("cmp-i"), 1, 8],
                    if al_eq(mode, sym("wrong-const")) {
                        vec![sym("csel"), 0, 2, 5, "eq"]
                    } else {
                        vec![sym("csel"), 0, 2, 4, "eq"]
                    },
                    vec![sym("cmp-i"), 1, 16],
                    if al_eq(mode, sym("wrong-const")) {
                        vec![sym("csel"), 3, 2, 5, "eq"]
                    } else {
                        vec![sym("csel"), 3, 2, 4, "eq"]
                    },
                    vec![sym("cmp-i"), 1, 24],
                    if al_eq(mode, sym("wrong-outer")) {
                        vec![sym("csel"), 0, 0, 2, "eq"]
                    } else {
                        vec![sym("csel"), 0, 0, 3, "eq"]
                    },
                    vec![sym("cmp-i"), 0, 7],
                    vec![sym("ret")]
                ],
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![0, 0, sym("main"), 1, 2],
                            vec![0, 1, sym("main"), 2, 3],
                            vec![0, 2, sym("main"), 3, 4],
                            vec![0, 3, sym("main"), 4, 4],
                            vec![0, 4, sym("main"), 4, 4],
                            vec![0, 5, sym("main"), 4, 5],
                            vec![0, 6, sym("main"), 5, 6],
                            vec![0, 7, sym("main"), 6, 7],
                            vec![0, 8, sym("main"), 7, 8],
                            vec![0, 9, sym("main"), 8, 9],
                            vec![0, 10, sym("main"), 9, 10],
                            vec![0, 11, sym("main"), 10, 12]
                        ],
                        vec![
                            sym("def"),
                            vec!["vt1", vec![vec![sym("main"), 1, 0]], "x2"],
                            vec!["vn1", vec![vec![sym("main"), 2, 0]], "x4"],
                            vec!["vz", vec![vec![sym("main"), 3, 0]], "x5"],
                            vec!["s1", vec![vec![sym("main"), 5, 0]], "x0"],
                            vec!["s2", vec![vec![sym("main"), 7, 0]], "x3"],
                            vec!["s3", vec![vec![sym("main"), 9, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("i64")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("i64"), sym("gpr"), 1]],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Build an A-CSP dump exercising a `dup` anchor on a fused `l.mul.ovf`+`br` terminator (`mode`: `'ok`, `'non-ovf`,
/// or `'unfused`).
// local
fn xav_a64_csp_ovf_dup_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let air_op = (if al_eq(mode, sym("non-ovf")) { sym("l.add") } else { sym("l.mul.ovf") });
    let unf = al_eq(mode, sym("unfused"));
    let s0 = (if al_eq(mode, sym("unfused")) { 15 } else { 12 });
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-ovf-dup",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("i64")]],
                    if al_eq(mode, sym("non-ovf")) {
                        vec![sym("="), vec![sym("m"), sym("i64")], vec![sym("l.add"), sym("x"), vec![sym("i"), 8]]]
                    } else {
                        vec![
                            sym("="),
                            vec![vec![sym("m"), sym("i64")], vec![sym("ov"), sym("b1")]],
                            vec![air_op, sym("x"), vec![sym("i"), 8]]
                        ]
                    },
                    if al_eq(mode, sym("non-ovf")) {
                        vec![sym("jump"), sym("b2")]
                    } else {
                        vec![sym("br"), sym("ov"), sym("b1"), sym("b2")]
                    }
                ],
                vec![sym("block"), sym("b1"), None, vec![sym("attrs"), sym("cold")], vec![sym("ret"), sym("a")]],
                vec![
                    sym("block"),
                    sym("b2"),
                    None,
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("sh"), sym("i64")], vec![sym("l.sub"), sym("m"), vec![sym("i"), 8]]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("l.fix.word"), sym("sh")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![sym("ret"), sym("fv")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                48,
                true,
                vec![
                    vec![sym("lbl"), fname],
                    vec![sym("ubfm"), 16, 1, 61, 60],
                    vec![sym("cmp-r-asr"), 1, 16, 3],
                    vec![sym("mov-rr"), 8, 16],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 48],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("b"), ".Lb2"],
                    vec![sym("lbl"), ".Lm"],
                    vec![sym("ubfm"), 16, 1, 61, 60],
                    vec![sym("cmp-r-asr"), 1, 16, 3],
                    vec![sym("mov-rr"), 8, 16],
                    vec![sym("bcond"), "ne", ".Lb1"],
                    vec![sym("lbl"), ".Lb2"],
                    vec![sym("stur-x"), 8, 29, -32],
                    vec![sym("stur-x"), 0, 29, -24],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("ldur-x"), 8, 29, -32],
                    vec![sym("ldur-x"), 0, 29, -24],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("sub-i"), 0, 8, 8],
                    vec![sym("ldur-x"), 19, 29, -16],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")],
                    vec![sym("lbl"), ".Lb1"],
                    vec![sym("ldur-x"), 19, 29, -16],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ],
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        2,
                        10,
                        append(
                            vec![sym("imap"), vec![sym("fn"), fname]],
                            if al_truthy(&(unf)) {
                                vec![vec![0, 0, vec![sym("dup"), 1], 1, 3], vec![0, 1, vec![sym("dup"), 1], 3, 4]]
                            } else {
                                vec![vec![0, 1, vec![sym("dup"), 1], 1, 4]]
                            },
                            vec![
                                vec![-1, -1, vec![sym("pro")], 4, 12],
                                vec![0, 0, sym("main"), 12, s0],
                                vec![0, 1, sym("main"), s0, 17],
                                vec![2, 0, sym("main"), 17, 26],
                                vec![2, 1, sym("main"), 26, 27],
                                vec![2, 2, sym("main"), 27, 27],
                                vec![2, 3, sym("main"), 27, 31],
                                vec![1, 0, sym("main"), 31, 36]
                            ]
                        ),
                        vec![
                            sym("def"),
                            vec![
                                "m",
                                vec![vec![sym("dup"), 3, 0, "x8"], vec![sym("main"), (if al_truthy(&(unf)) { 13 } else { 15 }), 0]],
                                (if al_truthy(&(unf)) { "x16" } else { "x8" })
                            ],
                            vec!["r", vec![vec![sym("main"), 21, 0]], "x0"],
                            vec!["sh", vec![vec![sym("main"), 26, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), -1, 0]], "=sh"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![21, vec![sym("air"), 2, 0, sym("main")], 1]],
                        vec![sym("site"), 21, vec![sym("plan"), vec!["x0", sym("val"), -24], vec!["x8", sym("raw"), -32]]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("i64")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("i64"), sym("gpr"), 1]],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Build an A-CSP dump for fused `l.shl`+`l.add` spilling its result to a raw slot before `l.fix.word (attr tag0 t)`
/// spills it into a GC slot across a cold call (`good-p` anchors `sum`; `nil` mis-anchors the fused shift `sh`).
// local
fn xav_a64_csp_fused_spill_dump(fname: String, good_p: bool) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-fused-spill",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("i64")]],
                    vec![sym("="), vec![sym("bv"), sym("val")], vec![sym("h.const"), vec![sym("i"), 2]]],
                    vec![sym("="), vec![sym("b"), sym("i64")], vec![sym("l.val.bits"), sym("bv")]],
                    if al_truthy(&(good_p)) {
                        vec![sym("jump"), sym("b0"), vec![sym("i"), 0]]
                    } else {
                        vec![sym("jump"), sym("b0"), vec![sym("i"), 1]]
                    }
                ],
                vec![
                    sym("block"),
                    sym("b0"),
                    vec![vec![sym("k"), sym("i64")]],
                    vec![sym("="), vec![sym("sh"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 2]]],
                    vec![sym("="), vec![sym("sum"), sym("i64")], vec![sym("l.add"), sym("b"), sym("sh")]],
                    vec![sym("="), vec![sym("k2"), sym("i64")], vec![sym("l.add"), sym("k"), vec![sym("i"), 8]]],
                    vec![sym("="), vec![sym("done"), sym("b1")], vec![sym("l.eq"), sym("x"), vec![sym("i"), 0]]],
                    vec![sym("br"), sym("done"), sym("b1"), vec![sym("b0"), sym("k2")]]
                ],
                vec![
                    sym("block"),
                    sym("b1"),
                    None,
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("l.fix.word"), sym("sum")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("fv"), sym("fv")]
                    ],
                    vec![sym("ret"), sym("fv")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                48,
                true,
                vec![
                    vec![sym("lbl"), fname],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 48],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("movz"), 2, 16, 0],
                    (if al_truthy(&(good_p)) { vec![sym("movz"), 3, 0, 0] } else { vec![sym("movz"), 3, 1, 0] }),
                    vec![sym("lbl"), ".Lb0"],
                    vec![sym("add-r-lsl"), 16, 2, 3, 2],
                    vec![sym("stur-x"), 16, 29, -32],
                    vec![sym("add-i"), 3, 3, 8],
                    vec![sym("cbnz"), 0, ".Lb0"],
                    vec![sym("lbl"), ".Lb1"],
                    vec![sym("ldur-x"), 1, 29, -32],
                    vec![sym("stur-x"), 1, 29, -24],
                    vec![sym("mov-rr"), 0, 1],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("ldur-x"), 1, 29, -24],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("mov-rr"), 0, 1],
                    vec![sym("ldur-x"), 19, 29, -16],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ],
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        2,
                        7,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![-1, -1, vec![sym("pro")], 1, 8],
                            vec![0, 0, sym("main"), 8, 9],
                            vec![0, 1, sym("main"), 9, 9],
                            vec![0, 2, sym("main"), 9, 10],
                            vec![1, 0, sym("main"), 10, 13],
                            vec![1, 1, sym("main"), 13, 13],
                            vec![1, 2, sym("main"), 13, 14],
                            vec![1, 3, sym("main"), 14, 14],
                            vec![1, 4, sym("main"), 14, 15],
                            vec![2, 0, sym("main"), 15, 17],
                            vec![2, 1, sym("main"), 17, 23],
                            vec![2, 2, sym("main"), 23, 28]
                        ],
                        vec![
                            sym("def"),
                            vec!["k", vec![vec![sym("main"), -2, 0]], "x3"],
                            vec!["bv", vec![vec![sym("main"), 8, 0]], "x2"],
                            vec!["b", vec![vec![sym("main"), -1, 0]], "=bv"],
                            vec![(if al_truthy(&(good_p)) { "sum" } else { "sh" }), vec![vec![sym("main"), 11, 0]], "x16"],
                            vec!["k2", vec![vec![sym("main"), 13, 0]], "x3"],
                            vec!["fv", vec![vec![sym("main"), 16, 0]], "x1"],
                            vec!["r", vec![vec![sym("main"), 19, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![19, vec![sym("air"), 2, 1, sym("main")], 1]],
                        vec![sym("site"), 19, vec![sym("plan"), vec!["x1", sym("val"), -24]]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![sym("sig"), vec![sym("params"), sym("i64")], vec![sym("rets"), sym("val")], sym("legacy")],
                        vec![sym("layout"), vec![0, sym("i64"), sym("gpr"), 0]],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ]
    ]
}

/// Positive fixtures for CSE-shared `l.select` constant chains, fused `l.*.ovf`+`br` dup anchors, and spilled 2-op fusion.
// local
fn xav_a64_csp_pos_lsel_ovf_cases() -> Vec<Val> {
    vec![
        vec!["a64-csp-pos-lsel-cse-const-chain", None, xav_a64_csp_lsel_cse_dump("xfn_lcse_p1", sym("ok"))],
        vec!["a64-csp-pos-ovf-br-dup-anchor", None, xav_a64_csp_ovf_dup_dump("xfn_ovfd_p1", sym("ok"))],
        vec!["a64-csp-pos-fused-spill-tag0-gc-slot", None, xav_a64_csp_fused_spill_dump("xfn_fsp_p1", true)]
    ]
}

/// Negative fixtures sealing CSE-shared `l.select` constants, fused `l.*.ovf`+`br` dup anchors, and spilled 2-op fusion.
// local
fn xav_a64_csp_neg_lsel_ovf_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-lsel-cse-wrong-const",
            None,
            xav_a64_csp_lsel_cse_dump("xfn_lcse_n1", sym("wrong-const")),
            "x0 read after a call clobbered it"
        ],
        vec![
            "a64-csp-neg-lsel-cse-wrong-outer-op",
            None,
            xav_a64_csp_lsel_cse_dump("xfn_lcse_n2", sym("wrong-outer")),
            "x0 read after a call clobbered it"
        ],
        vec![
            "a64-csp-neg-non-ovf-term-dup-anchor",
            None,
            xav_a64_csp_ovf_dup_dump("xfn_ovfd_n1", sym("non-ovf")),
            "duplicate def anchor of m lies outside the duplicates of its AIR instruction"
        ],
        vec![
            "a64-csp-neg-unfused-ovf-term-dup-anchor",
            None,
            xav_a64_csp_ovf_dup_dump("xfn_ovfd_n2", sym("unfused")),
            "duplicate def anchor of m lies outside the duplicates of its AIR instruction"
        ],
        vec![
            "a64-csp-neg-fused-spill-wrong-anchor",
            None,
            xav_a64_csp_fused_spill_dump("xfn_fsp_n1", None),
            "stur-x stores the raw i64 value sh into a GC slot"
        ]
    ]
}

/// Run the complete AArch64 MIR verifier self-test suite (positives + negatives + CT SIMD taint + real compiled dumps).
/// Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
// !caps: (!fs !exec !try)
pub fn xav_run_a64_selftest(comp: String, td: String, rt_a: Vec<Val>, verbose: Val) -> Vec<Val> {
    let rt_b = xav_make_rt_tables_opts(true);
    let negs = xav_a64_acr_neg(xav_pol_acr_internal(), append(xav_a64_neg_priv_cases(), append(xav_a64_neg_frame_cases(), append(xav_a64_neg_policy_cases(), append(xav_a64_neg_hardening_cases(), append(xav_a64_neg_round2_cases(), append(xav_a64_neg_b4_cases_a(), append(xav_a64_neg_b4_cases_b(), append(xav_a64_neg_w6_a7_cases_a(), append(xav_a64_neg_w6_a7_cases_b(), append(xav_a64_neg_w6_a6_cases(), append(xav_a64_neg_w6_b_cases(), append(xav_a64_neg_w6_catch_cases(), append(xav_a64_neg_w6_review_cases(), append(xav_a64_neg_vec_cases(), append(xav_a64_neg_w7_fuel_cases(), append(xav_a64_neg_w7_env_cases(), append(xav_a64_neg_w8_cases(), append(xav_a64_neg_w8r2_cases(), append(xav_a64_neg_w87_cases(), append(xav_a64_neg_r85b_cases(), append(xav_a64_neg_w93_entry_cases(), append(
        xav_a64_neg_w93_alloc_cases(),
        append(
            xav_a64_isr_x9_neg_cases(),
            append(
                xav_a64_neg_frame_link_cases(),
                append(
                    xav_a64_neg_tc_link_cases(),
                    append(
                        xav_a64_neg_r141c_cases(),
                        append(
                            xav_a64_neg_vscr_cases(),
                            append(
                                xav_a64_neg_r159_cases(),
                                append(
                                    xav_a64_neg_r159_cases_b(),
                                    append(
                                        xav_a64_neg_r159b_cases(),
                                        append(
                                            xav_a64_neg_r159b_cases_b(),
                                            append(
                                                xav_a64_neg_r159c_cases(),
                                                append(
                                                    xav_a64_neg_r159c_cases_b(),
                                                    append(
                                                        xav_a64_neg_r181b_cases(),
                                                        append(
                                                            xav_a64_w2_d4a_neg_cases(),
                                                            append(
                                                                xav_a64_neg_r191_staged_cases(),
                                                                append(
                                                                    xav_a64_neg_r191_unwritten_cases(),
                                                                    append(
                                                                        xav_a64_neg_r191b_cd_cases(),
                                                                        append(
                                                                            xav_a64_neg_r191c_cases_a(),
                                                                            append(
                                                                                xav_a64_neg_r191c_cases_b(),
                                                                                append(
                                                                                    xav_a64_neg_r191d_cases_a(),
                                                                                    append(
                                                                                        xav_a64_neg_r191d_cases_b(),
                                                                                        append(
                                                                                            xav_a64_neg_r191e_cases_a(),
                                                                                            append(
                                                                                                xav_a64_neg_r191e_cases_b(),
                                                                                                append(
                                                                                                    xav_a64_neg_r191f_cases_a(),
                                                                                                    append(
                                                                                                        xav_a64_neg_r191f_cases_b(),
                                                                                                        append(
                                                                                                            xav_a64_neg_r191g_cases_a(),
                                                                                                            append(
                                                                                                                xav_a64_neg_r191g_cases_b(),
                                                                                                                append(
                                                                                                                    xav_a64_neg_r191h_cases_a(),
                                                                                                                    append(
                                                                                                                        xav_a64_neg_r191h_cases_b(),
                                                                                                                        append(
                                                                                                                            xav_a64_neg_r191h_cases_c(),
                                                                                                                            append(
                                                                                                                                xav_a64_neg_r191i_cases(),
                                                                                                                                append(
                                                                                                                                    xav_a64_neg_m8_interproc_cases(),
                                                                                                                                    append(
                                                                                                                                        xav_a64_neg_r1074_cases(),
                                                                                                                                        append(
                                                                                                                                            xav_a64_neg_gfp_guard_cases(),
                                                                                                                                            append(xav_a64_csp_neg_lsel_ovf_cases(), xav_a64_neg_csp_cases())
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
    )))))))))))))))))))))));
    let poss = xav_a64_acr_pos(
        xav_pol_acr_public(),
        append(
            xav_a64_pos_cases(),
            append(
                xav_a64_b4_pos_cases(),
                append(
                    xav_a64_w6_pos_cases(),
                    append(
                        xav_a64_w7_fuel_pos_cases(),
                        append(
                            xav_a64_w8_pos_cases(),
                            append(
                                xav_a64_w87_pos_cases(),
                                append(
                                    xav_a64_w93_pos_cases(),
                                    append(
                                        xav_a64_isr_x9_pos_cases(),
                                        append(
                                            xav_a64_frame_link_pos_cases(),
                                            append(
                                                xav_a64_tc_link_pos_cases(),
                                                append(
                                                    xav_a64_r141c_pos_cases(),
                                                    append(
                                                        xav_a64_r159_pos_cases(),
                                                        append(
                                                            xav_a64_r159b_pos_cases(),
                                                            append(
                                                                xav_a64_r159c_pos_cases(),
                                                                append(
                                                                    xav_a64_r181b_pos_cases(),
                                                                    append(
                                                                        xav_a64_w2_d4a_pos_cases(),
                                                                        append(
                                                                            xav_a64_r191_pos_cases(),
                                                                            append(
                                                                                xav_a64_r191d_pos_cases(),
                                                                                append(
                                                                                    xav_a64_r191e_pos_cases(),
                                                                                    append(
                                                                                        xav_a64_r191f_pos_cases(),
                                                                                        append(
                                                                                            xav_a64_r191g_pos_cases(),
                                                                                            append(
                                                                                                xav_a64_r191h_pos_cases(),
                                                                                                append(
                                                                                                    xav_a64_pos_r1074_cases(),
                                                                                                    append(
                                                                                                        xav_a64_pos_gfp_guard_cases(),
                                                                                                        append(xav_a64_csp_pos_lsel_ovf_cases(), xav_a64_csp_pos_cases())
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
    let (okp, np, errp) = xav_a64_run_pos_loop(poss, xav_a64_csp_legacy_tbls(rt_a), xav_a64_csp_legacy_tbls(rt_b), 0);
    if okp.is_none() {
        vec![None, 0, np, None, errp]
    } else {
        let (okn, nn, errn) = xav_a64_run_neg_loop(negs, xav_a64_csp_legacy_tbls(rt_a), xav_a64_csp_legacy_tbls(rt_b), 0);
        if okn.is_none() {
            vec![None, nn, np, None, errn]
        } else {
            let fse = al_or(xav_a64_mir_fix_unit_err(), || xav_run_fs_irv_tests(rt_a, rt_b));
            if (!fse.is_none()) {
                vec![None, nn, np, None, fse]
            } else {
                let rc = xav_a64_csp_run_real(comp, td, rt_a);
                if stringp(rc) {
                    vec![None, nn, np, None, rc]
                } else {
                    let rc2 = xav_a64_gfp_run_real(comp, td, rt_a);
                    if stringp(rc2) {
                        vec![None, nn, np, None, rc2]
                    } else {
                        let (okct, nct, errct) = xav_a64_run_ct_simd_loop(xav_a64_ct_simd_cases(), rt_a, 0);
                        if okct.is_none() {
                            vec![None, nn, np, None, errct]
                        } else {
                            let (okr, rf, ri, logs, errr) = xav_a64_run_real_dumps(comp, td, rt_a, rt_b, verbose);
                            if okr.is_none() {
                                vec![None, nn, np, logs, errr]
                            } else {
                                vec![
                                    true,
                                    al_wrap((al_wrap((nn + nct)) + al_wrap((rc + rc2)))),
                                    np,
                                    logs,
                                    concat("a64_fns=", rf.to_string(), " a64_insts=", ri.to_string())
                                ]
                            }
                        }
                    }
                }
            }
        }
    }
}

