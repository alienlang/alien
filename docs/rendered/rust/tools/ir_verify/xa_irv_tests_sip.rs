// [Alien pure view (rust) | 14 fns, 0 structs | 4 effectful]
// effects: sys-exec=3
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Two verified user functions with distinct tables, including a two-slot table with distinct local targets.
// local
fn xav_sip_test_dump() -> Vec<Val> {
    vec![
        sym("xa-air-mir-dump"),
        "binding-test",
        None,
        None,
        vec![
            vec![
                "xfn_sip_entry",
                0,
                0,
                true,
                vec![
                    vec![0, "xfn_sip_entry"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![9, "xfn_sip_leaf"],
                    vec![4, 1, 0],
                    vec![15, 10, "xjtbl_sip"],
                    vec![44, 11, 10, 1],
                    vec![60, 11],
                    vec![0, "xjta_sip"],
                    vec![4, 0, 7],
                    vec![7, 50],
                    vec![0, "xjtd_sip"],
                    vec![4, 0, 15],
                    vec![0, 50],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ],
                vec![vec!["xjtbl_sip", "xjta_sip", "xjtd_sip"]]
            ],
            vec![
                "xfn_sip_leaf",
                0,
                0,
                true,
                vec![
                    vec![0, "xfn_sip_leaf"],
                    vec![4, 1, 0],
                    vec![15, 10, "xjtbl_sip_leaf"],
                    vec![44, 11, 10, 1],
                    vec![60, 11],
                    vec![0, "xjta_sip_leaf"],
                    vec![4, 0, 7],
                    vec![21]
                ],
                vec![vec!["xjtbl_sip_leaf", "xjta_sip_leaf"]]
            ]
        ]
    ]
}

/// Change one byte without changing layout, to distinguish content failures from parse failures.
// local
fn xav_sip_test_flip(s: String, i: i64) -> String {
    concat((&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(s, i) ^ 1)), (&s[al_wrap((i + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
}

/// Exercise exact binding even when all files still have valid PT_LOAD headers.
// local
// !caps: (!fs !exec)
fn xav_sip_test_binding(elf: String, dump: Val, comp: String, td: String) -> String {
    let text = xav_elf_bind_form(xav_sip_test_flip(elf, 192), dump, comp, td);
    let data = xav_elf_bind_form(xav_sip_test_flip(elf, al_wrap((elf.len() - 8))), dump, comp, td);
    let dead = xav_elf_bind_form(elf, xav_sip_test_dead_dump(), comp, td);
    let first_table = xav_elf_bind_form(xav_sip_test_flip(elf, al_wrap((elf.len() - 24))), dump, comp, td);
    if (!(text == "ELF text differs from re-encoded MIR")) {
        concat("text mutation: ", text)
    } else if (!(data == "ELF jump-table data differs from the MIR manifest")) {
        concat("second table mutation: ", data)
    } else if (!(first_table == "ELF jump-table data differs from the MIR manifest")) {
        concat("first table mutation: ", first_table)
    } else if (string_find(dead, "unreachable instruction", 0) < 0) {
        concat("unreachable gadget block: ", dead)
    } else if (xav_elf_bind_bytes(xav_sip_test_flip(elf, 128), elf) == "") {
        "accepted a modified PT_LOAD offset"
    } else if (xav_elf_bind_bytes(concat(elf, "extra"), elf) == "") {
        "accepted trailing file bytes"
    } else if (xav_elf_bind_bytes(xav_sip_test_flip(elf, 176), elf) == "") {
        "accepted modified padding"
    } else {
        xav_elf_bind_form(elf, dump, comp, td)
    }
}

/// The caller relies on the callee's checked return ABI. A local frame address must not reach its rax.
// local
fn xav_sip_test_return_dump() -> Vec<Val> {
    vec![
        sym("xa-air-mir-dump"),
        "return-test",
        None,
        None,
        vec![
            vec![
                "xfn_sip_caller",
                0,
                0,
                true,
                vec![
                    vec![0, "xfn_sip_caller"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![9, "xfn_sip_bad_result"],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ],
                None
            ],
            vec![
                "xfn_sip_bad_result",
                0,
                0,
                true,
                vec![
                    vec![0, "xfn_sip_bad_result"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![14, 0, 5, -8],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ],
                None
            ]
        ]
    ]
}

/// An unrestricted user argument cannot serve as the count of a staged runtime frame window.
// local
fn xav_sip_test_count_dump(bounded: bool) -> Vec<Val> {
    let body = append(
        vec![
            vec![0, "xfn_sip_count"],
            vec![18, 5],
            vec![1, 5, 4],
            vec![20, 1],
            vec![12, 4, 8],
            vec![142, 5, -16, 7]
        ],
        (if al_truthy(&(bounded)) { vec![vec![31, 7, 1]] } else { None }),
        vec![vec![14, 6, 5, -16], vec![9, "rt_b_vec"], vec![1, 4, 5], vec![19, 5], vec![21]]
    );
    vec![
        sym("xa-air-mir-dump"),
        "count-test",
        None,
        None,
        vec![
            vec![
                "xfn_sip_forward_count",
                0,
                0,
                true,
                vec![
                    vec![0, "xfn_sip_forward_count"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![9, "xfn_sip_count"],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ],
                None
            ],
            vec!["xfn_sip_count", 1, 0, true, body, None]
        ]
    ]
}

/// A block no control path reaches is checked for opcode and label bounds only, so its bytes must never be bound.
// local
fn xav_sip_test_dead_dump() -> Vec<Val> {
    vec![
        sym("xa-air-mir-dump"),
        "dead-test",
        None,
        None,
        vec![
            vec![
                "xfn_sip_dead",
                0,
                0,
                true,
                vec![
                    vec![0, "xfn_sip_dead"],
                    vec![4, 0, 7],
                    vec![21],
                    vec![0, ".Lsip_dead"],
                    vec![4, 0, 4198408],
                    vec![3, 0, 0, 1],
                    vec![4, 11, 4194496],
                    vec![60, 11],
                    vec![71, 208, 0],
                    vec![21]
                ],
                None
            ]
        ]
    ]
}

/// Require a negative to fail at the intended verifier check, not an unrelated shape or encoder error.
// local
fn xav_sip_test_mir_err(dump: Val, diagnostic: String) -> String {
    let (ok, msg, _af, _mf, _mi) = xav_verify_air_form_rt(dump, xav_make_rt_tables_opts(true));
    if ((!al_truthy(&(ok))) && (string_find(msg, diagnostic, 0) >= 0)) {
        ""
    } else {
        concat("expected ", diagnostic, ": ", msg)
    }
}

/// A checked build must compile the stock code: `-O2 --verify-ir` takes the stock `-O2` inline plan, so a module whose
/// private helpers that plan inlines yields the stock ELF byte for byte.
// local
// !caps: (!fs !exec)
fn xav_sip_verify_ir_parity(comp: String, td: String) -> String {
    let src = xav_path_join(td, "vir-parity.aln");
    let stock = xav_path_join(td, "vir-parity-o2");
    let checked = xav_path_join(td, "vir-parity-checked");
    let _w = write_file(
        src,
        concat("(def- sq ((x i64)) -> i64 (* x x))\n", "(def- add3 ((a i64) (b i64) (c i64)) -> i64 (+ a (+ b c)))\n", "(def main () -> i64 (add3 (sq 3) (sq 4) 5))\n")
    );
    let r1 = sys_exec(
        vec![comp, "--call", "xa-compile-air-m4b-elf-o2", "--aln-file-arg", src, "--out-elf", stock],
        ""
    );
    let r2 = sys_exec(
        vec![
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
    if (!(head(r1) == 0)) {
        concat("stock -O2 build: ", nth(2, r1))
    } else if (!(head(r2) == 0)) {
        concat("--verify-ir -O2 build: ", nth(2, r2))
    } else if (!(read_file(stock) == read_file(checked))) {
        "the --verify-ir -O2 ELF differs from the stock -O2 ELF"
    } else {
        ""
    }
}

/// Each final x86-64 IR case is `(args-tail expected-output-prefix)`: a guarded function passes, while a lost entry
/// stack guard, a dangling local label and a compile result without frame facts are rejected.
// local
fn xav_sip_final_ir_cases() -> Vec<Val> {
    let g = "(70 11 504) (22 4 11) (5 \"be\" \"rt_sb_stack_err\")";
    let facts = " (0 0 0 full (nil 0 nil 0))";
    let fail = "\"Post-peephole IR check failed in f: ";
    vec![
        vec![concat("((0 \"xfn_f\") ", g, " (4 0 7) (21))", facts), "nil"],
        vec![concat("((0 \"xfn_f\") (4 0 7) (21))", facts), concat(fail, "missing entry stack guard")],
        vec![
            concat("((0 \"xfn_f\") ", g, " (7 77) (21))", facts),
            concat(fail, "undefined local numeric label: 77")
        ],
        vec![
            concat("((0 \"xfn_f\") ", g, " (4 0 7) (21)) (0 0 0 full)"),
            concat(fail, "no post-emission frame facts")
        ]
    ]
}

/// Run the final (post-peephole) x86-64 IR check that checked builds apply to every user function; "" when each case
/// prints its expected result.
// local
// !caps: !exec
fn xav_sip_final_ir_loop(comp: String, cases: Vec<Val>) -> String {
    if cases.is_none() {
        ""
    } else {
        let c = head(cases);
        let r = sys_exec(
            vec![comp, "--call", "xa-be-x64-final-ir-err", "--args", concat("(\"f\" ", head(c), ")")],
            ""
        );
        let out = nth(1, r);
        if ((head(r) == 0) && al_truthy(&(string_eq_at(out, 0, nth(1, c))))) {
            xav_sip_final_ir_loop(comp, tail(cases))
        } else {
            concat("final x86-64 IR check, expected ", nth(1, c), ": ", out, nth(2, r))
        }
    }
}

/// Generate the candidate with independent ordered relocations, then test strict MIR and full-image binding.
// !caps: (!fs !exec)
pub fn xav_sip_selftest(comp: String, td: String) -> String {
    let dump = xav_sip_test_dump();
    let fns = nth(4, dump);
    let code = cons(vec![0, "_start"], append(nth(4, head(fns)), nth(4, head(tail(fns)))));
    let data = vec![
        vec![0, "xjtbl_sip"],
        vec![47, "xjta_sip"],
        vec![47, "xjtd_sip"],
        vec![0, "xjtbl_sip_leaf"],
        vec![47, "xjta_sip_leaf"]
    ];
    let out = xav_path_join(td, "elf-bind-fixture");
    let err_ret = xav_sip_test_mir_err(xav_sip_test_return_dump(), "frame pointer passed in rax to <return>");
    let err_count = xav_sip_test_mir_err(xav_sip_test_count_dump(None), "staged-array count in rdi");
    let err_final = xav_sip_final_ir_loop(comp, xav_sip_final_ir_cases());
    let err_parity = xav_sip_verify_ir_parity(comp, td);
    if (!(err_ret == "")) {
        err_ret
    } else if (!(err_count == "")) {
        err_count
    } else if (!(err_final == "")) {
        err_final
    } else if (!(err_parity == "")) {
        err_parity
    } else {
        let (ok_count, msg_count, _af, _mf, _mi) = xav_verify_air_form_rt(xav_sip_test_count_dump(true), xav_make_rt_tables_opts(true));
        if (!al_truthy(&(ok_count))) {
            concat("bounded dynamic staged count: ", msg_count)
        } else {
            let (ok, msg) = xav_elf_encode(comp, td, code, data, out);
            if al_truthy(&(ok)) {
                xav_sip_test_binding(read_file(out), dump, comp, td)
            } else {
                msg
            }
        }
    }
}

/// Additional positive vector-scratch cases: compiled Wave 311 `rax` buffer reload shape and `ubnd <= 2` half proof.
pub fn xav_pol_pos_vscr_ext_cases() -> Vec<Val> {
    vec![
        vec![
            "vscr-pos-fma-ret-reload",
            true,
            xav_pol_dump(
                "xfn_vscrep1",
                0,
                vec![
                    vec![0, "xfn_vscrep1"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 64],
                    vec![14, 7, 5, -64],
                    vec![98, 7, 0, 0],
                    vec![98, 7, 16, 0],
                    vec![98, 7, 32, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![1, 6, 0],
                    vec![97, 0, 6, 0],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            )
        ],
        vec![
            "vscr-pos-f16w-ubnd2",
            true,
            xav_pol_dump(
                "xfn_vscrep2",
                0,
                vec![
                    vec![0, "xfn_vscrep2"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 32],
                    vec![14, 7, 5, -32],
                    vec![98, 7, 0, 0],
                    vec![10, 6, 2],
                    vec![5, "ae", 1],
                    vec![9, "rt_f16_widen_v"],
                    vec![0, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            )
        ]
    ]
}

/// Additional negative vector-scratch cases: returned `rax` frame provenance (retaddr/saved-rbp/escape), full 48/32B
/// input-lane raw & R2-03 `'adr` checks, `'clob` spill overlap, `ubnd <= 3` half bound, and TC `rsi` under `ubnd <= 2`.
pub fn xav_pol_neg_vscr_ext_cases() -> Vec<Val> {
    vec![
        vec![
            "vscr-neg-fma-ret-rax-retaddr",
            true,
            xav_pol_dump(
                "xfn_vscren1",
                0,
                vec![
                    vec![0, "xfn_vscren1"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 64],
                    vec![14, 7, 5, -64],
                    vec![98, 7, 0, 0],
                    vec![98, 7, 16, 0],
                    vec![98, 7, 32, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![4, 1, 4702111234474983745],
                    vec![3, 0, 72, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "overlaps protected frame header/retaddr"
        ],
        vec![
            "vscr-neg-fma-ret-rax-savedrbp",
            true,
            xav_pol_dump(
                "xfn_vscren2",
                0,
                vec![
                    vec![0, "xfn_vscren2"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 64],
                    vec![14, 7, 5, -64],
                    vec![98, 7, 0, 0],
                    vec![98, 7, 16, 0],
                    vec![98, 7, 32, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![4, 1, 4702111234474983745],
                    vec![3, 0, 64, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "overlaps protected frame header/retaddr"
        ],
        vec![
            "vscr-neg-fma-ret-rax-escape",
            true,
            xav_pol_dump(
                "xfn_vscren3",
                0,
                vec![
                    vec![0, "xfn_vscren3"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 64],
                    vec![14, 7, 5, -64],
                    vec![98, 7, 0, 0],
                    vec![98, 7, 16, 0],
                    vec![98, 7, 32, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![3, 5, -24, 0],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "frame-derived address"
        ],
        vec![
            "vscr-neg-f16w-ret-rax-retaddr",
            true,
            xav_pol_dump(
                "xfn_vscren4",
                0,
                vec![
                    vec![0, "xfn_vscren4"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 64],
                    vec![14, 7, 5, -32],
                    vec![98, 7, 0, 0],
                    vec![163, 6, 6],
                    vec![9, "rt_f16_widen_v"],
                    vec![4, 1, 4702111234474983745],
                    vec![3, 0, 40, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "overlaps protected frame header/retaddr"
        ],
        vec![
            "vscr-neg-fma-uninit-input",
            true,
            xav_pol_dump(
                "xfn_vscren5",
                0,
                vec![
                    vec![0, "xfn_vscren5"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 64],
                    vec![14, 7, 5, -64],
                    vec![98, 7, 0, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "vector scratch footprint [rbp-64..-16) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
        ],
        vec![
            "vscr-neg-narrow-uninit-input",
            true,
            xav_pol_dump(
                "xfn_vscren6",
                0,
                vec![
                    vec![0, "xfn_vscren6"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 48],
                    vec![14, 7, 5, -48],
                    vec![98, 7, 0, 0],
                    vec![9, "rt_f16_narrow_v"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "vector scratch footprint [rbp-48..-16) is not pre-initialized raw scratch for rt_f16_narrow_v"
        ],
        vec![
            "vscr-neg-fma-heap-ptr-input",
            true,
            xav_pol_dump(
                "xfn_vscren7h",
                1,
                vec![
                    vec![0, "xfn_vscren7h"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 1],
                    vec![20, 7],
                    vec![12, 4, 96],
                    vec![4, 7, 7],
                    vec![4, 6, 7],
                    vec![9, "rt_b_cons"],
                    vec![14, 7, 5, -80],
                    vec![98, 7, 0, 0],
                    vec![98, 7, 16, 0],
                    vec![98, 7, 32, 0],
                    vec![3, 5, -48, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "vector scratch footprint [rbp-80..-32) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
        ],
        vec![
            "vscr-neg-fma-adr-input",
            true,
            xav_pol_dump(
                "xfn_vscren7",
                1,
                vec![
                    vec![0, "xfn_vscren7"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 1],
                    vec![20, 7],
                    vec![12, 4, 96],
                    vec![4, 7, 7],
                    vec![4, 6, 7],
                    vec![9, "rt_b_cons"],
                    vec![31, 0, -8],
                    vec![14, 7, 5, -80],
                    vec![98, 7, 0, 0],
                    vec![98, 7, 16, 0],
                    vec![98, 7, 32, 0],
                    vec![3, 5, -48, 0],
                    vec![9, "rt_fma_soft_v2f64"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "reads an address spill into unmarked raw output for rt_fma_soft_v2f64"
        ],
        vec![
            "vscr-neg-f16w-adr-input",
            true,
            xav_pol_dump(
                "xfn_vscren8",
                1,
                vec![
                    vec![0, "xfn_vscren8"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 1],
                    vec![20, 7],
                    vec![12, 4, 64],
                    vec![4, 7, 7],
                    vec![4, 6, 7],
                    vec![9, "rt_b_cons"],
                    vec![31, 0, -8],
                    vec![14, 7, 5, -48],
                    vec![98, 7, 0, 0],
                    vec![3, 5, -40, 0],
                    vec![4, 6, 1],
                    vec![9, "rt_f16_widen_v"],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "reads an address spill into unmarked raw output for rt_f16_widen_v"
        ],
        vec![
            "vscr-neg-fma-clob-overlap",
            true,
            xav_pol_fns_dump(
                vec![
                    vec![
                        "xfn_vscren9a",
                        0,
                        80,
                        true,
                        vec![
                            vec![0, "xfn_vscren9a"],
                            vec![18, 5],
                            vec![1, 5, 4],
                            vec![20, 0],
                            vec![12, 4, 64],
                            vec![9, "xfn_vscren9b"],
                            vec![14, 7, 5, -64],
                            vec![98, 7, 0, 0],
                            vec![98, 7, 16, 0],
                            vec![98, 7, 32, 0],
                            vec![3, 5, -24, 6],
                            vec![9, "rt_fma_soft_v2f64"],
                            vec![4, 0, 7],
                            vec![1, 4, 5],
                            vec![19, 5],
                            vec![21]
                        ]
                    ],
                    vec![
                        "xfn_vscren9b",
                        0,
                        80,
                        true,
                        vec![vec![0, "xfn_vscren9b"], vec![70, 6, 0], vec![4, 0, 7], vec![21]]
                    ]
                ]
            ),
            "overlaps call-clobbered spill slot for rt_fma_soft_v2f64"
        ],
        vec![
            "vscr-neg-f16w-half-ubnd3",
            true,
            xav_pol_dump(
                "xfn_vscren10",
                0,
                vec![
                    vec![0, "xfn_vscren10"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 32],
                    vec![14, 7, 5, -32],
                    vec![98, 7, 0, 0],
                    vec![10, 6, 3],
                    vec![5, "ae", 1],
                    vec![9, "rt_f16_widen_v"],
                    vec![0, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "rt_f16_widen_v half selector in rsi is not proven in {0, 1}"
        ],
        vec![
            "vscr-neg-f16w-half-tc-ubnd2",
            true,
            xav_pol_dump(
                "xfn_vscren11",
                0,
                vec![
                    vec![0, "xfn_vscren11"],
                    vec![18, 5],
                    vec![1, 5, 4],
                    vec![20, 0],
                    vec![12, 4, 32],
                    vec![14, 7, 5, -32],
                    vec![98, 7, 0, 0],
                    vec![70, 6, 0],
                    vec![10, 6, 2],
                    vec![5, "ae", 1],
                    vec![9, "rt_f16_widen_v"],
                    vec![0, 1],
                    vec![4, 0, 7],
                    vec![1, 4, 5],
                    vec![19, 5],
                    vec![21]
                ]
            ),
            "thread-context pointer passed in rsi to rt_f16_widen_v"
        ]
    ]
}

/// Direct unit checks for vector-scratch CFI memory taint (`cfm`), helper arity/use-mask, and unframed end overlap.
pub fn xav_run_vscr_unit_tests() -> Val {
    let st_cfi = xav_amir_st_cfi(
        xav_amir_mk_st(
            -72,
            0,
            3,
            4096,
            0,
            1515543125,
            0,
            None,
            0,
            0,
            map_put(HashMap::new(), 7, -72),
            HashMap::new(),
            0,
            0
        ),
        0,
        0,
        None
    );
    let st_unf = xav_amir_mk_st(
        -64,
        0,
        0,
        4096,
        0,
        1515543125,
        0,
        None,
        0,
        0,
        map_put(HashMap::new(), 7, -16),
        HashMap::new(),
        0,
        0
    );
    let unf_err = xav_amir_vec_scratch_err(st_unf, 48, "rt_fma_soft_v2f64", "u_vscr", 0);
    let (_a, _b, m1, _e) = xav_amir_cfi_words(
    vec![9, "rt_fma_soft_v2f64"],
    None,
    st_cfi,
    0,
    0,
    1515543125,
    HashMap::new(),
    HashMap::new()
);
    if (((xav_cfm_get(m1, -72) & 1) == 0) || ((xav_cfm_get(m1, -64) & 1) == 0)) {
        (None, "vscr unit failed: xav-amir-cfi-words did not taint [buf, buf+16) in cfm")
    } else if (!((xav_amir_rt_arity("rt_fma_soft_v2f64") == 1) &&
        (xav_amir_rt_arity("rt_fma_soft_v4f32") == 1) &&
        (xav_amir_rt_arity("rt_f16_narrow_v") == 1) &&
        (xav_amir_rt_arity("rt_f16_widen_v") == 2) &&
        (xav_amir_rt_use_mask("rt_fma_soft_v2f64") == 128) &&
        (xav_amir_rt_use_mask("rt_f16_widen_v") == 192))) {
        (None, "vscr unit failed: vector scratch helper arity/use-mask mismatch")
    } else if (!(al_truthy(&(xav_str_contains_p(unf_err, "unframed vector scratch buffer overlaps saved rbp/caller frame"))))) {
        (None, concat("vscr unit failed: unframed end overlap check missed: ", unf_err))
    } else {
        (true, None)
    }
}

