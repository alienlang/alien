// [Alien pure view (rust) | 99 fns, 0 structs | 3 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Build a `-v2` AArch64 MIR dump of one entry `(fname ngc 80 t insts nil ev)` without AIR-L.
// local
fn xav_a64_csp_v2(fname: String, ngc: i64, insts: Vec<Val>, ev: Val) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-test",
        None,
        None,
        vec![vec![fname, ngc, 80, true, insts, None, ev]]
    ]
}

/// `(IDX ORIGIN SP)` records of every call of `v` from `i`, re-derived by xav-a64-csp-origin.
// local
fn xav_a64_csp_t_calls(v: Vec<Val>, i: i64, acc: Vec<Val>) -> Vec<Val> {
    if (i >= v.len()) {
        reverse(acc)
    } else if al_truthy(&(member(head(al_at(v, i)), vec![sym("bl"), sym("blr")]))) {
        let o = xav_a64_csp_origin(v, i, v.len());
        xav_a64_csp_t_calls(v, al_wrap((i + 1)), cons(vec![i, head(parse_lisp(head(o))), tail(o)], acc))
    } else {
        xav_a64_csp_t_calls(v, al_wrap((i + 1)), acc)
    }
}

/// Evidence element of machine-only `insts` re-derived with the verifier's own rules (empty binding, no site).
pub fn xav_a64_csp_t_ev(insts: Vec<Val>) -> Vec<Val> {
    let v = apply(vec, insts);
    let fr = xav_a64_csp_frame(v);
    vec![
        sym("ev"),
        1,
        vec![
            sym("csp-v1"),
            head(fr),
            tail(fr),
            vec![sym("imap")],
            vec![sym("def")],
            vec![sym("use")],
            cons(sym("calls"), xav_a64_csp_t_calls(v, 0, None))
        ]
    ]
}

/// `-v2` dump of `insts` with its derived evidence.
// local
fn xav_a64_csp_t_dump(fname: String, ngc: i64, insts: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_v2(fname, ngc, insts, xav_a64_csp_t_ev(insts))
}

/// `xs` with the first element equal to `old` replaced by the elements of `new` (none: deleted).
// local
fn xav_a64_csp_subst(xs: Vec<Val>, old: Val, new: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_subst_acc(xs, old, new, None)
}

/// Tail loop of xav-a64-csp-subst with the passed prefix reversed on `acc`.
// local
fn xav_a64_csp_subst_acc(xs: Vec<Val>, old: Val, new: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == old) {
        append(reverse(acc), append(new, tail(xs)))
    } else {
        xav_a64_csp_subst_acc(tail(xs), old, new, cons(head(xs), acc))
    }
}

/// `ev` (an `(ev 1 (csp-v1 ...))` element) with its csp-v1 section transformed by `f`.
// local
fn xav_a64_csp_map_sec(ev: Vec<Val>, f: impl Fn(Vec<Val>) -> Vec<Val>) -> Vec<Val> {
    vec![sym("ev"), 1, f(nth(2, ev))]
}

/// `trap user` fixture: two staged arguments, `bl rt_b_error`, the stage scrub and the forwarding epilogue.
// local
fn xav_a64_csp_f_trapu(fname: String) -> Vec<Val> {
    append(
        vec![vec![sym("lbl"), fname]],
        vec![
            vec![sym("ldr-x"), 16, 28, 504],
            vec![sym("cmp-sp"), 31, 16],
            vec![sym("bcond"), "ls", "rt_sb_stack_err"],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 48],
            vec![sym("movz"), 16, 5, 0],
            vec![sym("movz"), 17, 7, 0],
            vec![sym("stp-off"), 17, 16, 29, -2],
            vec![sym("stp-off"), 17, 17, 29, -4],
            vec![sym("stp-off"), 17, 17, 29, -6],
            vec![sym("cmp-i"), 0, 0],
            vec![sym("bcond"), "le", 7],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")],
            vec![sym("lbl"), 7],
            vec![sym("adr-lbl-add"), 2, "xstr_9", 2],
            vec![sym("stp-off"), 2, 0, 29, -5],
            vec![sym("stur-x"), 1, 29, -24],
            vec![sym("movz"), 0, 3, 0],
            vec![sym("sub-i"), 1, 29, 40],
            vec![sym("bl"), "rt_b_error"],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stp-off"), 16, 16, 29, -4],
            vec![sym("stur-x"), 16, 29, -40],
            vec![sym("ldr-x"), 16, 28, 224],
            vec![sym("cmp-r"), 16, 29],
            vec![sym("bcond"), "ne", 10],
            vec![sym("ldr-x"), 16, 29, 0],
            vec![sym("str-x"), 16, 28, 224],
            vec![sym("lbl"), 10],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    )
}

/// Divide fixture: the hot `sdiv` / `msub` remainder with frameless `rt_div_zero` noreturn trap pads.
// local
fn xav_a64_csp_f_div(fname: String) -> Vec<Val> {
    append(
        vec![vec![sym("lbl"), fname]],
        vec![
            vec![sym("ldr-x"), 16, 28, 504],
            vec![sym("cmp-sp"), 31, 16],
            vec![sym("bcond"), "ls", "rt_sb_stack_err"],
            vec![sym("cbz"), 1, 13],
            vec![sym("sbfm"), 0, 0, 3, 63],
            vec![sym("sbfm"), 2, 1, 3, 63],
            vec![sym("cbz"), 2, 16],
            vec![sym("sdiv"), 3, 0, 2],
            vec![sym("msub"), 0, 3, 2, 0],
            vec![sym("ubfm"), 0, 0, 61, 60],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("ret")],
            vec![sym("lbl"), 13],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("bl"), "rt_div_zero"],
            vec![sym("brk"), 0],
            vec![sym("lbl"), 16],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("bl"), "rt_div_zero"],
            vec![sym("brk"), 0]
        ]
    )
}

/// The trap-user fixture with `ins` inserted after its counted prologue (before `(cmp-i 0 0)`).
// local
fn xav_a64_csp_f_body(fname: String, ins: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_subst(xav_a64_csp_f_trapu(fname), vec![sym("cmp-i"), 0, 0], append(ins, vec![vec![sym("cmp-i"), 0, 0]]))
}

/// The trap-user fixture with an explicit, continuing `rt_b_error` call followed by `ins`.
// local
fn xav_a64_csp_f_call(fname: String, ins: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_subst(xav_a64_csp_f_trapu(fname), vec![sym("movz"), 16, 7, 0], append(ins, vec![vec![sym("movz"), 0, 7, 0], vec![sym("movz"), 16, 7, 0]]))
}

/// Positive machine-only csp-v1 fixtures.
// local
fn xav_a64_csp_pos_cases() -> Vec<Val> {
    append(xav_a64_csp_pos_r1074_cases(), append(xav_a64_csp_pos_tag0_cases(), append(xav_a64_csp_pos_movw_cases(), append(xav_a64_csp_pos_tstbm_slot_cases(), append(vec![
        vec![
            "a64-csp-pos-trap-user",
            None,
            xav_a64_csp_t_dump("xfn_csp3", 5, xav_a64_csp_f_trapu("xfn_csp3"))
        ],
        vec![
            "a64-csp-pos-trap-user-far-scrub",
            None,
            xav_a64_csp_t_dump("xfn_csp3f", 5, xav_a64_csp_subst(xav_a64_csp_f_trapu("xfn_csp3f"), vec![sym("stur-x"), 16, 29, -40], vec![vec![sym("sub-i"), 17, 29, 40], vec![sym("str-x"), 16, 17, 0]]))
        ],
        vec![
            "a64-pos-x27-dyn-bounded-aligned",
            None,
            xav_a64_csp_t_dump("xfn_x27_dyn_ok", 0, vec![
                vec![sym("lbl"), "xfn_x27_dyn_ok"],
                vec![sym("movz"), 16, 8192, 1],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("cmp-i"), 0, 0],
                vec![sym("bcond"), "gt", ".Lnz"],
                vec![sym("movz"), 0, 8, 0],
                vec![sym("lbl"), ".Lnz"],
                vec![sym("add-i"), 0, 0, 7],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ])
        ],
        vec!["a64-csp-pos-div-trap", None, xav_a64_csp_t_dump("xfn_csp4", 0, xav_a64_csp_f_div("xfn_csp4"))],
        vec![
            "a64-csp-pos-x16-across-lbl",
            None,
            xav_a64_csp_t_dump("xfn_csp7", 5, xav_a64_csp_f_body("xfn_csp7", vec![vec![sym("movz"), 16, 9, 0], vec![sym("lbl"), 98], vec![sym("mov-rr"), 3, 16]]))
        ],
        vec![
            "a64-csp-pos-frame-store",
            None,
            xav_a64_csp_t_dump("xfn_csp6", 5, xav_a64_csp_f_body("xfn_csp6", vec![vec![sym("sub-i"), 8, 29, 24], vec![sym("stur-x"), 0, 8, 0]]))
        ],
        vec![
            "a64-csp-pos-air-rt-b-error",
            None,
            xav_a64_csp_t_dump("xfn_csp5", 5, xav_a64_csp_f_call("xfn_csp5", None))
        ],
        vec![
            "a64-r14-pos-counted-nil-root",
            None,
            xav_a64_csp_t_dump("xfn_r14p1", 3, vec![
                vec![sym("lbl"), "xfn_r14p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("stur-x"), 19, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-fixnum-guard-mul",
            None,
            xav_a64_csp_t_dump("xfn_r14p2", 2, vec![
                vec![sym("lbl"), "xfn_r14p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("movz"), 11, 3, 0],
                vec![sym("mul"), 19, 0, 11],
                vec![sym("stur-x"), 19, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-neon-nil-fill",
            None,
            xav_a64_csp_t_dump("xfn_r14p3", 5, vec![
                vec![sym("lbl"), "xfn_r14p3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 64],
                vec![sym("movz"), 16, 5, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 31, 16],
                vec![sym("stp-q-off"), 31, 31, 29, -3],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-csp-pos-rt-b-str-eq",
            true,
            xav_a64_csp_t_dump("xfn_streq_a64", 3, vec![
                vec![sym("lbl"), "xfn_streq_a64"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("bl"), "rt_b_str"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_str_eq"],
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec!["a64-csp-pos-lit-i64", None, xav_a64_csp_lit_i64_dump("xfn_liti64_ok", 40, true)],
        vec!["a64-r14-pos-air-phi-fixret", None, xav_a64_r14_phi_dump("xfn_phip", sym("ok"))],
        vec![
            "a64-r14-pos-ubfiz-shift3",
            None,
            xav_a64_csp_t_dump("xfn_r525p1", 6, vec![
                vec![sym("lbl"), "xfn_r525p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 64],
                vec![sym("movz"), 16, 6, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("stp-off"), 16, 16, 29, -6],
                vec![sym("stur-x"), 16, 29, -56],
                vec![sym("movz"), 1, 5, 0],
                vec![sym("ubfm"), 1, 1, 61, 0],
                vec![sym("stur-x"), 1, 29, -56],
                vec![sym("bl"), "rt_fbip_i64_vec_ecc"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-sbfm-keeps-gpr-tag",
            None,
            xav_a64_csp_t_dump("xfn_r525p2", 2, vec![
                vec![sym("lbl"), "xfn_r525p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm"), 10, 2, 0, 2],
                vec![sym("sbfm"), 11, 3, 3, 63],
                vec![sym("cbnz"), 10, ".Lskip"],
                vec![sym("add-i"), 19, 2, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-popcnt-fixret",
            None,
            xav_a64_csp_t_dump("xfn_r525p3", 2, vec![
                vec![sym("lbl"), "xfn_r525p3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_i64_popcnt"],
                vec![sym("add-r"), 19, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-ccmp-fixnum-guard",
            None,
            xav_a64_csp_t_dump("xfn_r581p1", 3, vec![
                vec![sym("lbl"), "xfn_r581p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("stp-off"), 21, 20, 29, -4],
                vec![sym("mov-rr"), 19, 0],
                vec![sym("tst-bm"), 19, 0, 2],
                vec![sym("ccmp-i"), 19, 0, 4, "eq"],
                vec![sym("bcond"), "le", ".Lskip"],
                vec![sym("sbfm"), 1, 19, 3, 63],
                vec![sym("mul"), 1, 1, 19],
                vec![sym("add-r-lsl"), 21, 1, 1, 1],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldp-off"), 20, 19, 29, -3],
                vec![sym("ldur-x"), 21, 29, -32],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-x25-copy-fixnum-guard",
            None,
            xav_a64_csp_t_dump("xfn_r581p2", 2, vec![
                vec![sym("lbl"), "xfn_r581p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("stur-x"), 25, 29, -32],
                vec![sym("mov-rr"), 25, 2],
                vec![sym("tst-bm"), 2, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("add-i"), 19, 25, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("ldur-x"), 25, 29, -32],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r672-pos-tcb-store-keeps-slot-alias",
            None,
            xav_a64_csp_t_dump("xfn_r672p1", 2, vec![
                vec![sym("lbl"), "xfn_r672p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("ldur-x"), 1, 29, -24],
                vec![sym("str-x"), 31, 28, 200],
                vec![sym("tst-bm"), 1, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("ldur-x"), 2, 29, -24],
                vec![sym("add-i"), 19, 2, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r672-pos-movz-csel-pfix",
            None,
            xav_a64_csp_t_dump("xfn_r672p2", 2, vec![
                vec![sym("lbl"), "xfn_r672p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("movz"), 2, 0, 0],
                vec![sym("csel"), 0, 0, 2, "eq"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r672-pos-orrbm-tag0-gcslot",
            None,
            xav_a64_csp_t_dump("xfn_r672p3", 2, vec![
                vec![sym("lbl"), "xfn_r672p3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm"), 16, 31, 61, 51],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-csp-pos-vdup-d2-vmov-sturq-nil",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_p1", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("v-mov"), 1, 0],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56]
            ])
        ],
        vec![
            "a64-csp-pos-call-v8-qk-lo-nil",
            None,
            xav_a64_csp_neon_q2_dump("xfn_vq_p2", vec![
                vec![sym("stur-d"), 8, 29, -32],
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 8, 5]
            ], vec![vec![sym("fmov-xd"), 4, 8]], vec![vec![sym("ldur-d"), 8, 29, -32]])
        ]
    ], xav_a64_pos_r703_cases())))))
}

/// Build an AIR-bound `-v2` dump with a verified all-fixnum quote vector `xq_r703` for R703 bounds-checked load fixtures.
// local
fn xav_a64_r703_fxv_dump(fname: String, tail_2: Vec<Val>) -> Vec<Val> {
    let ins = append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 32],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("adr-ldr-x"), 0, "xq_r703"]
        ],
        tail_2,
        vec![
            vec![sym("lbl"), ".Lskip"],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    );
    let ni = xav_list_len(ins);
    let ci = xav_list_len(append(vec![0, 0, 0, 0, 0, 0, 0, 0, 0], tail_2));
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-r703fxv",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![sym("data"), sym("v_r703"), sym("vec"), vec![8, 16, 24]],
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                    vec![sym("="), vec![sym("q"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("v_r703")]]],
                    vec![
                        sym("="),
                        vec![sym("e"), sym("val")],
                        vec![sym("l.load"), vec![sym("type"), sym("val")], sym("q"), vec![sym("i"), 11]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("e"), sym("b")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                48,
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
                            vec![0, 0, sym("main"), 8, 9],
                            vec![0, 1, sym("main"), 9, al_wrap((ci - 1))],
                            vec![0, 2, sym("main"), al_wrap((ci - 1)), ci],
                            vec![0, 3, sym("main"), ci, ni]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["b", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["q", vec![vec![sym("main"), 8, 0]], "x0"],
                            vec!["r", vec![vec![sym("main"), al_wrap((ci - 1)), 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![al_wrap((ci - 1)), vec![sym("air"), 0, 2, sym("main")], 1]]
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

/// Build a GC-path twin of `xav-a64-r703-fxv-dump` adding a 1-arg companion function that returns `v_r703`,
/// pinning `strict-esc = t` in `xav-a64-csp-fix-vecs-gc`.
// local
fn xav_a64_r703_fxv_gc_esc_dump(fname: String) -> Vec<Val> {
    let base = xav_a64_r703_fxv_dump(fname, vec![
        vec![sym("ldur-x"), 2, 0, 3],
        vec![sym("movz"), 16, 0, 0],
        vec![sym("cmp-r-lsl"), 16, 2, 3],
        vec![sym("bcond"), "cs", ".Lskip"],
        vec![sym("add-r"), 16, 0, 16],
        vec![sym("ldur-x"), 0, 16, 11],
        vec![sym("add-i"), 19, 0, 8],
        vec![sym("bl"), "rt_b_cons"]
    ]);
    let lmod = nth(3, base);
    let mirs = nth(4, base);
    let esc_air = vec![
        sym("func"),
        sym("fv_gc_esc"),
        vec![vec![sym("x"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![vec![sym("x"), sym("val")]],
            vec![sym("="), vec![sym("v0"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("v_r703")]]],
            vec![sym("ret"), sym("v0")]
        ]
    ];
    let esc_mir = vec![
        "xfn_r703_esc",
        0,
        0,
        None,
        vec![vec![sym("lbl"), "xfn_r703_esc"], vec![sym("adr-ldr-x"), 0, "xq_r703"], vec![sym("ret")]],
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
                    vec![sym("fn"), "fv_gc_esc"],
                    vec![0, 0, sym("main"), 1, 2],
                    vec![0, 1, sym("main"), 2, 3]
                ],
                vec![
                    sym("def"),
                    vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                    vec!["v0", vec![vec![sym("main"), 1, 0]], "x0"]
                ],
                vec![sym("use")],
                vec![sym("calls")]
            ],
            vec![sym("air-fn"), "fv_gc_esc"],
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
    ];
    vec![
        nth(0, base),
        nth(1, base),
        nth(2, base),
        append(lmod, vec![esc_air]),
        append(mirs, vec![esc_mir])
    ]
}

/// Build an AIR-bound 2-fn `-v2` dump testing GFP `raw-mv` fixnum return propagation into A-CSP (`x23` across safepoint).
// local
fn xav_a64_r703_rawmv_dump(fname: String, nonfix_p: bool) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let cins = if al_truthy(&(nonfix_p)) {
        vec![
            vec![sym("lbl"), cnm],
            vec![sym("cbnz"), 1, ".Lb1"],
            vec![sym("movz"), 0, 8, 0],
            vec![sym("movz"), 1, 16, 0],
            vec![sym("ret")],
            vec![sym("lbl"), ".Lb1"],
            vec![sym("mov-rr"), 1, 0],
            vec![sym("movz"), 0, 8, 0],
            vec![sym("ret")]
        ]
    } else {
        vec![
            vec![sym("lbl"), cnm],
            vec![sym("cbnz"), 1, ".Lb1"],
            vec![sym("movz"), 0, 8, 0],
            vec![sym("movz"), 1, 16, 0],
            vec![sym("ret")],
            vec![sym("lbl"), ".Lb1"],
            vec![sym("movz"), 0, 8, 0],
            vec![sym("movz"), 1, 24, 0],
            vec![sym("ret")]
        ]
    };
    let minss = vec![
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
        vec![sym("bl"), cnm],
        vec![sym("stur-x"), 1, 29, -24],
        vec![sym("mov-rr"), 23, 1],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 19],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldur-x"), 1, 29, -24],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("add-i"), 0, 23, 8],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("ldur-x"), 23, 29, -40],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-r703mv",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(cnm),
                vec![vec![sym("p"), sym("val")], vec![sym("c"), sym("b1")]],
                sym("->"),
                vec![sym("val"), sym("val")],
                vec![sym("attrs"), sym("raw-mv")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("p"), sym("val")], vec![sym("c"), sym("b1")]],
                    vec![sym("br"), sym("c"), sym("b1"), sym("b0")]
                ],
                vec![
                    sym("block"),
                    sym("b0"),
                    None,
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
                    vec![sym("ret"), sym("a"), sym("b")]
                ],
                if al_truthy(&(nonfix_p)) {
                    vec![
                        sym("block"),
                        sym("b1"),
                        None,
                        vec![
                            sym("="),
                            vec![sym("a2"), sym("val")],
                            vec![sym("h.const"), vec![sym("i"), 1]],
                            vec![sym("facts"), sym("fix")]
                        ],
                        vec![sym("ret"), sym("a2"), sym("p")]
                    ]
                } else {
                    vec![
                        sym("block"),
                        sym("b1"),
                        None,
                        vec![
                            sym("="),
                            vec![sym("a2"), sym("val")],
                            vec![sym("h.const"), vec![sym("i"), 1]],
                            vec![sym("facts"), sym("fix")]
                        ],
                        vec![
                            sym("="),
                            vec![sym("b2"), sym("val")],
                            vec![sym("h.const"), vec![sym("i"), 3]],
                            vec![sym("facts"), sym("fix")]
                        ],
                        vec![sym("ret"), sym("a2"), sym("b2")]
                    ]
                }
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
                        vec![vec![sym("r0"), sym("val")], vec![sym("r1"), sym("val")]],
                        vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("x"), sym("c")],
                        vec![sym("attr"), sym("mv-exact"), true],
                        vec![
                            sym("attr"),
                            sym("abi"),
                            vec![vec![sym("raw-mv")], vec![sym("params"), "val", "b1"], vec![sym("rets"), "val", "val"]]
                        ]
                    ],
                    vec![sym("="), vec![sym("b1"), sym("i64")], vec![sym("l.val.bits"), sym("r1")]],
                    vec![
                        sym("="),
                        vec![sym("k"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("k2"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("r1")]
                    ],
                    vec![sym("="), vec![sym("b2"), sym("i64")], vec![sym("l.add"), sym("b1"), vec![sym("i"), 8]]],
                    vec![
                        sym("="),
                        vec![sym("v"), sym("val")],
                        vec![sym("l.fix.word"), sym("b2")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            vec![
                cnm,
                0,
                16,
                true,
                cins,
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        0,
                        -1,
                        append(
                            vec![
                                sym("imap"),
                                vec![sym("fn"), cnm],
                                vec![0, 0, sym("main"), 1, 2],
                                vec![1, 0, sym("main"), 2, 3],
                                vec![1, 1, sym("main"), 3, 4],
                                vec![1, 2, sym("main"), 4, 5]
                            ],
                            if al_truthy(&(nonfix_p)) {
                                vec![vec![2, 0, sym("main"), 5, 8], vec![2, 1, sym("main"), 8, 9]]
                            } else {
                                vec![vec![2, 0, sym("main"), 5, 7], vec![2, 1, sym("main"), 7, 8], vec![2, 2, sym("main"), 8, 9]]
                            }
                        ),
                        if al_truthy(&(nonfix_p)) {
                            vec![
                                sym("def"),
                                vec!["p", vec![vec![sym("main"), -2, 0]], "x0"],
                                vec!["c", vec![vec![sym("main"), -2, 0]], "x1"],
                                vec!["a", vec![vec![sym("main"), 2, 0]], "x0"],
                                vec!["b", vec![vec![sym("main"), 3, 0]], "x1"],
                                vec!["a2", vec![vec![sym("main"), 7, 0]], "x0"]
                            ]
                        } else {
                            vec![
                                sym("def"),
                                vec!["p", vec![vec![sym("main"), -2, 0]], "x0"],
                                vec!["c", vec![vec![sym("main"), -2, 0]], "x1"],
                                vec!["a", vec![vec![sym("main"), 2, 0]], "x0"],
                                vec!["b", vec![vec![sym("main"), 3, 0]], "x1"],
                                vec!["a2", vec![vec![sym("main"), 6, 0]], "x0"],
                                vec!["b2", vec![vec![sym("main"), 7, 0]], "x1"]
                            ]
                        },
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), cnm],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("b1")],
                            vec![sym("rets"), sym("val"), sym("val")],
                            vec![sym("raw-mv")]
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("b1"), sym("gpr"), 1]],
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
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![0, 0, sym("main"), 9, 12],
                            vec![0, 1, sym("main"), 12, 13],
                            vec![0, 2, sym("main"), 13, 16],
                            vec![0, 3, sym("main"), 16, 19],
                            vec![0, 4, sym("main"), 19, 20],
                            vec![0, 5, sym("main"), 20, 20],
                            vec![0, 6, sym("main"), 20, 25]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["c", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["r0", vec![vec![sym("main"), 10, 0]], "x0"],
                            vec!["r1", vec![vec![sym("main"), 10, 1]], "x1"],
                            vec!["b1", vec![vec![sym("main"), 12, 0]], "x23"],
                            vec!["k", vec![vec![sym("main"), 15, 0]], "x0"],
                            vec!["k2", vec![vec![sym("main"), 18, 0]], "x0"],
                            vec!["b2", vec![vec![sym("main"), 19, 0]], "x0"],
                            vec!["v", vec![vec![sym("main"), -1, 0]], "=b2"]
                        ],
                        vec![sym("use")],
                        vec![
                            sym("calls"),
                            vec![10, vec![sym("air"), 0, 0, sym("main")], 0],
                            vec![15, vec![sym("air"), 0, 2, sym("main")], 1],
                            vec![18, vec![sym("air"), 0, 3, sym("main")], 1]
                        ]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("b1")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("b1"), sym("gpr"), 1]],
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

/// R703 positive fixtures for `N=0` bitmask `orr-bm0`/`and-bm0`, `SP`-adj preserving tag-tests, store between `orr-r`
/// and `tst-bm`, bounds-checked quote-fixvec indexed load, and GFP `raw-mv` fixnum return across safepoint.
// local
fn xav_a64_pos_r703_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-r703-pos-orrbm0-es32-gcslot",
            None,
            xav_a64_csp_t_dump("xfn_r703p1", 2, vec![
                vec![sym("lbl"), "xfn_r703p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 16, 31, 29, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r703-pos-orrbm0-es4-gcslot",
            None,
            xav_a64_csp_t_dump("xfn_r703p2", 2, vec![
                vec![sym("lbl"), "xfn_r703p2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 16, 31, 1, 56],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r703-pos-andbm0-es32-gcslot",
            None,
            xav_a64_csp_t_dump("xfn_r703p3", 2, vec![
                vec![sym("lbl"), "xfn_r703p3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm0"), 16, 0, 29, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r703-pos-sp-adj-keeps-tagtest",
            None,
            xav_a64_csp_t_dump("xfn_r703p4", 2, vec![
                vec![sym("lbl"), "xfn_r703p4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm"), 12, 0, 0, 2],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("str-x"), 16, 31, 0],
                vec![sym("ldr-x"), 16, 31, 0],
                vec![sym("add-i"), 31, 31, 16],
                vec![sym("cbnz"), 12, ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r703-pos-orr-store-tstbm-mul",
            None,
            xav_a64_csp_t_dump("xfn_r703p5", 2, vec![
                vec![sym("lbl"), "xfn_r703p5"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-r"), 16, 0, 1],
                vec![sym("stur-x"), 16, 29, -40],
                vec![sym("tst-bm"), 16, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("mul"), 16, 0, 1],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r703-pos-fxv-bchk-ldur11",
            None,
            xav_a64_r703_fxv_dump("xfn_r703p6", vec![
                vec![sym("ldur-x"), 2, 0, 3],
                vec![sym("movz"), 16, 0, 0],
                vec![sym("cmp-r-lsl"), 16, 2, 3],
                vec![sym("bcond"), "cs", ".Lskip"],
                vec![sym("add-r"), 16, 0, 16],
                vec![sym("ldur-x"), 0, 16, 11],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"]
            ])
        ],
        vec!["a64-r703-pos-rawmv-gfp-x23", None, xav_a64_r703_rawmv_dump("xfn_r703p7", None)],
        vec!["a64-csp-pos-r5ub-fix-step8", None, xav_a64_csp_r5ub_dump("xfn_r5ub_p1", true, 8, None)],
        vec!["a64-csp-pos-r5ub-fix-step1", None, xav_a64_csp_r5ub_dump("xfn_r5ub_p2", true, 1, None)],
        vec![
            "a64-r14-pos-andbm-merge-intp",
            None,
            xav_a64_csp_t_dump("xfn_intp_p1", 2, vec![
                vec![sym("lbl"), "xfn_intp_p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm"), 10, 0, 0, 2],
                vec![sym("cbz"), 10, ".Ljoin"],
                vec![sym("cmp-i"), 10, 6],
                vec![sym("bcond"), "eq", ".Ljoin"],
                vec![sym("b"), ".Lskip"],
                vec![sym("lbl"), ".Ljoin"],
                vec![sym("cbnz"), 10, ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec![
            "a64-r14-pos-cmpi-cmni-fixconst",
            None,
            xav_a64_csp_t_dump("xfn_fxc_p1", 2, vec![
                vec![sym("lbl"), "xfn_fxc_p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("cmp-i"), 0, 64],
                vec![sym("bcond"), "eq", ".Lfx"],
                vec![sym("cmn-i"), 0, 32],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("lbl"), ".Lfx"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ],
        vec!["a64-csp-pos-andbm-gap-raw-spill", None, xav_a64_csp_andbm_gap_dump("xfn_abgap_p1", None)],
        vec![
            "a64-csp-pos-nhr-char-code-at",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_ok", "rt_b_char_code_at")
        ]
    ]
}

/// Build a `csp-v1` dump testing `and-bm r src 0 2` separated from `cbnz r` by unrelated instructions (`clob-src-p` nil)
/// vs a clobber of `src` (`clob-src-p` t), followed by a raw-slot spill of `src` across a safepoint and reload into `x17`.
// local
fn xav_a64_csp_andbm_gap_dump(fname: String, clob_src_p: bool) -> Vec<Val> {
    let mid = if al_truthy(&(clob_src_p)) {
        vec![sym("mov-rr"), 1, 0]
    } else {
        vec![sym("sub-i"), 16, 16, 8]
    };
    let insts = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 48],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("and-bm"), 10, 1, 0, 2],
        mid,
        vec![sym("stur-x"), 16, 29, -40],
        vec![sym("cbnz"), 10, ".Ltrap"],
        vec![sym("stur-x"), 1, 29, -48],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 19],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldur-x"), 17, 29, -48],
        vec![sym("add-i"), 0, 17, 8],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), ".Ltrap"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("bl"), "rt_err_i64_val"],
        vec![sym("brk"), 0]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-abgap",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("p"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("p"), sym("val")]],
                    vec![sym("="), vec![sym("b0"), sym("i64")], vec![sym("l.val.bits"), sym("p")]],
                    vec![sym("="), vec![sym("t0"), sym("i64")], vec![sym("l.and"), sym("b0"), vec![sym("i"), 7]]],
                    vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.eq"), sym("t0"), vec![sym("i"), 0]]],
                    vec![sym("br"), sym("c0"), sym("ok"), sym("bad")]
                ],
                vec![
                    sym("block"),
                    sym("ok"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("s0"), sym("i64")], vec![sym("l.add"), sym("b0"), vec![sym("i"), 8]]],
                    vec![
                        sym("="),
                        vec![sym("rv"), sym("val")],
                        vec![sym("l.fix.word"), sym("s0")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![sym("ret"), sym("rv")]
                ],
                vec![
                    sym("block"),
                    sym("bad"),
                    None,
                    vec![sym("attrs"), sym("cold")],
                    vec![sym("trap"), vec![sym("sym"), sym("i64")], sym("p")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                64,
                true,
                insts,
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
                            vec![0, 0, sym("main"), 9, 9],
                            vec![0, 1, sym("main"), 9, 12],
                            vec![0, 2, sym("main"), 12, 12],
                            vec![0, 3, sym("main"), 12, 13],
                            vec![1, 0, sym("main"), 13, 17],
                            vec![1, 1, sym("main"), 17, 19],
                            vec![1, 2, sym("main"), 19, 19],
                            vec![1, 3, sym("main"), 19, 23],
                            vec![2, 0, sym("main"), 23, 27]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["p", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["b0", vec![vec![sym("main"), -1, 0]], "=p"],
                            vec!["t0", vec![vec![sym("main"), 9, 0]], "x10"],
                            vec!["r", vec![vec![sym("main"), 16, 0]], "x0"],
                            vec!["s0", vec![vec![sym("main"), 18, 0]], "x0"],
                            vec!["rv", vec![vec![sym("main"), -1, 0]], "=s0"]
                        ],
                        vec![sym("use")],
                        vec![
                            sym("calls"),
                            vec![16, vec![sym("air"), 1, 0, sym("main")], 1],
                            vec![25, vec![sym("rt"), sym("trap")], 0]
                        ]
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

/// Build an AIR-bound `-v2` bottom-test loop dump exercising an R5-unboxed `l.val.bits` param (`fix-p`) carried in `x24`
/// across a safepoint call with step `step` and optional GC-slot store (`spill-gc-p`).
// local
fn xav_a64_csp_r5ub_dump(fname: String, fix_p: bool, step: i64, spill_gc_p: bool) -> Vec<Val> {
    let pp = if al_truthy(&(fix_p)) {
        vec![sym("p"), sym("val"), vec![vec![sym("range"), 0, 1000], sym("fix")]]
    } else {
        vec![sym("p"), sym("val")]
    };
    let sp_ins = (if al_truthy(&(spill_gc_p)) { vec![vec![sym("stur-x"), 24, 29, -24]] } else { None });
    let ci = (if al_truthy(&(spill_gc_p)) { 16 } else { 15 });
    let sub_i = al_wrap((ci + 2));
    let hdr_i = al_wrap((sub_i + 1));
    let done_i = al_wrap((hdr_i + 2));
    let end_i = al_wrap((done_i + 7));
    let insts = append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 48],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("stur-x"), 24, 29, -40],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("mov-rr"), 24, 1],
            vec![sym("b"), ".Lhdr"],
            vec![sym("lbl"), ".Lbody"],
            vec![sym("mov-rr"), 0, 19],
            vec![sym("mov-rr"), 1, 19]
        ],
        sp_ins,
        vec![
            vec![sym("bl"), "rt_b_cons"],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("sub-i"), 24, 24, step],
            vec![sym("lbl"), ".Lhdr"],
            vec![sym("tbz"), 24, 63, ".Lbody"],
            vec![sym("lbl"), ".Ldone"],
            vec![sym("mov-rr"), 0, 19],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("ldur-x"), 24, 29, -40],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    );
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-r5ub",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], pp],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("pre"),
                    vec![vec![sym("a"), sym("val")], pp],
                    vec![sym("="), vec![sym("_r5ub_0"), sym("i64")], vec![sym("l.val.bits"), sym("p")]],
                    vec![sym("jump"), sym("entry"), sym("a"), sym("_r5ub_0")]
                ],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a1"), sym("val")], vec![sym("l_0"), sym("i64")]],
                    vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ge"), sym("l_0"), vec![sym("i"), 0]]],
                    vec![sym("br"), sym("c"), sym("body"), sym("done")]
                ],
                vec![
                    sym("block"),
                    sym("body"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a1"), sym("a1")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("l_next"), sym("i64")],
                        vec![sym("l.sub"), sym("l_0"), vec![sym("i"), step]]
                    ],
                    vec![sym("jump"), sym("entry"), sym("r"), sym("l_next")]
                ],
                vec![sym("block"), sym("done"), None, vec![sym("ret"), sym("a1")]]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                64,
                true,
                insts,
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
                            vec![0, 0, sym("main"), 10, 11],
                            vec![0, 1, sym("main"), 11, 11],
                            vec![1, 0, sym("main"), 11, 11],
                            vec![1, 1, sym("main"), 11, 12],
                            vec![2, 0, sym("main"), 12, al_wrap((ci + 2))],
                            vec![2, 1, sym("main"), al_wrap((ci + 2)), done_i],
                            vec![2, 2, sym("main"), done_i, done_i],
                            vec![3, 0, sym("main"), done_i, end_i]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["p", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["a1", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["l_0", vec![vec![sym("main"), -2, 0]], "x24"],
                            vec!["_r5ub_0", vec![vec![sym("main"), 10, 0]], "x24"],
                            vec!["r", vec![vec![sym("main"), ci, 0]], "x0"],
                            vec!["l_next", vec![vec![sym("main"), sub_i, 0]], "x24"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![ci, vec![sym("air"), 2, 0, sym("main")], 1]]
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

/// Build an AIR-bound `-v2` dump passing a `gcok`-joined heap pointer in `x24` into a `(fix)` block parameter `tp` across
/// a safepoint call, verifying `c0` never upgrades `gcok` to `tag0`.
// local
fn xav_a64_csp_c0_gcok_dump(fname: String) -> Vec<Val> {
    let insts = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 48],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("stur-x"), 24, 29, -40],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("cbnz"), 2, ".Lb1"],
        vec![sym("mov-rr"), 24, 1],
        vec![sym("b"), ".Lj1"],
        vec![sym("lbl"), ".Lb1"],
        vec![sym("mov-rr"), 24, 0],
        vec![sym("lbl"), ".Lj1"],
        vec![sym("b"), ".Lj2"],
        vec![sym("lbl"), ".Lj2"],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 19],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("mov-rr"), 0, 24],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("ldur-x"), 24, 29, -40],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-c0neg",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("c"), sym("b1")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("c"), sym("b1")]],
                    vec![sym("br"), sym("c"), sym("b1"), sym("b2")]
                ],
                vec![sym("block"), sym("b1"), None, vec![sym("jump"), sym("j1"), sym("a")]],
                vec![sym("block"), sym("b2"), None, vec![sym("jump"), sym("j1"), sym("b")]],
                vec![
                    sym("block"),
                    sym("j1"),
                    vec![vec![sym("m"), sym("val")]],
                    vec![sym("jump"), sym("j2"), sym("m")]
                ],
                vec![
                    sym("block"),
                    sym("j2"),
                    vec![vec![sym("tp"), sym("val"), vec![sym("fix")]]],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("tp")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                64,
                true,
                insts,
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
                            vec![0, 0, sym("main"), 10, 11],
                            vec![2, 0, sym("main"), 11, 13],
                            vec![1, 0, sym("main"), 13, 15],
                            vec![3, 0, sym("main"), 15, 17],
                            vec![4, 0, sym("main"), 17, 21],
                            vec![4, 1, sym("main"), 21, 27]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["b", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["c", vec![vec![sym("main"), -2, 0]], "x2"],
                            vec!["m", vec![vec![sym("main"), -2, 0]], "x24"],
                            vec!["tp", vec![vec![sym("main"), -2, 0]], "x24"],
                            vec!["r", vec![vec![sym("main"), 20, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![20, vec![sym("air"), 4, 0, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("val"), sym("b1")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![
                            sym("layout"),
                            vec![0, sym("val"), sym("gpr"), 0],
                            vec![1, sym("val"), sym("gpr"), 1],
                            vec![2, sym("b1"), sym("gpr"), 2]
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

/// Build an AIR-bound AArch64 MIR dump testing two-predecessor `(jump join b)` vs `(jump join (i 40))` with optional reload.
// local
fn xav_a64_csp_lit_i64_dump(fname: String, w: i64, reload_p: bool) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-liti64",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("i64")], vec![sym("c"), sym("b1")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("i64")], vec![sym("c"), sym("b1")]],
                    vec![sym("br"), sym("c"), sym("b1"), sym("b2")]
                ],
                vec![sym("block"), sym("b1"), None, vec![sym("jump"), sym("join"), sym("b")]],
                vec![sym("block"), sym("b2"), None, vec![sym("jump"), sym("join"), vec![sym("i"), 40]]],
                vec![
                    sym("block"),
                    sym("join"),
                    vec![vec![sym("p"), sym("i64")]],
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("v"), sym("val")],
                        vec![sym("l.fix.word"), sym("p")],
                        vec![sym("attr"), sym("tag0"), true]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                32,
                true,
                vec![
                    vec![sym("lbl"), fname],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("cbnz"), 2, ".Lb1"],
                    vec![sym("lbl"), ".Lb2"],
                    vec![sym("movz"), 3, w, 0],
                    vec![sym("b"), ".Ljoin"],
                    vec![sym("lbl"), ".Lb1"],
                    vec![sym("mov-rr"), 3, 1],
                    vec![sym("lbl"), ".Ljoin"],
                    vec![sym("stur-x"), 3, 29, -24],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
                    if al_truthy(&(reload_p)) {
                        vec![sym("ldur-x"), 3, 29, -24]
                    } else {
                        vec![sym("movz"), 3, 0, 0]
                    },
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("mov-rr"), 0, 3],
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
                            vec![0, 0, sym("main"), 8, 9],
                            vec![2, 0, sym("main"), 9, 12],
                            vec![1, 0, sym("main"), 12, 14],
                            vec![3, 0, sym("main"), 14, 14],
                            vec![3, 1, sym("main"), 14, 21],
                            vec![3, 2, sym("main"), 21, 26]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["b", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["c", vec![vec![sym("main"), -2, 0]], "x2"],
                            vec!["p", vec![vec![sym("main"), -2, 0]], "x3"],
                            vec!["v", vec![vec![sym("main"), -1, 0]], "=p"],
                            vec!["r", vec![vec![sym("main"), 17, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![17, vec![sym("air"), 3, 1, sym("main")], 1]],
                        vec![sym("site"), 17, vec![sym("plan"), vec!["x3", sym("val"), -24]]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("i64"), sym("b1")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![
                            sym("layout"),
                            vec![0, sym("val"), sym("gpr"), 0],
                            vec![1, sym("i64"), sym("gpr"), 1],
                            vec![2, sym("b1"), sym("gpr"), 2]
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

/// Build a 2-function AArch64 R1-R4 dump where caller adds 8 to `h`'s return and stores into a GC slot.
/// `mode`: `'ok` (fixnum join), `'nonfix` (mixed edge), `'handler` (`(attrs handler)`), `'entry` (entry backedge), `'switch`.
// local
fn xav_a64_r14_phi_dump(prefix: String, mode: Symbol) -> Vec<Val> {
    let hnm = concat(prefix, "_h");
    let cnm = concat(prefix, "_c");
    let hsym = string_to_symbol(hnm);
    let h_air = (if al_eq(mode, sym("entry")) { vec![
        sym("func"),
        hsym,
        vec![vec![sym("x"), sym("val")], vec![sym("c"), sym("b1")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![vec![sym("x"), sym("val")], vec![sym("c"), sym("b1")]],
            vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), vec![sym("i"), 0]]],
            vec![sym("br"), sym("c"), vec![sym("done")], vec![sym("entry"), sym("z"), sym("c")]]
        ],
        vec![sym("block"), sym("done"), None, vec![sym("ret"), sym("x")]]
    ] } else { (if al_eq(mode, sym("switch")) { vec![
        sym("func"),
        hsym,
        vec![
            vec![sym("x"), sym("val"), vec![sym("fix")]],
            vec![sym("y"), sym("val")],
            vec![sym("k"), sym("i64")],
            vec![sym("c"), sym("b1")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![
                vec![sym("x"), sym("val"), vec![sym("fix")]],
                vec![sym("y"), sym("val")],
                vec![sym("k"), sym("i64")],
                vec![sym("c"), sym("b1")]
            ],
            vec![sym("br"), sym("c"), vec![sym("join"), sym("x")], sym("swb")]
        ],
        vec![
            sym("block"),
            sym("swb"),
            None,
            vec![
                sym("switch"),
                sym("k"),
                vec![vec![vec![sym("i"), 1], vec![sym("join"), sym("y")]]],
                vec![sym("default"), vec![sym("join"), sym("x")]]
            ]
        ],
        vec![sym("block"), sym("join"), vec![vec![sym("p"), sym("val")]], vec![sym("ret"), sym("p")]]
    ] } else { vec![
        sym("func"),
        hsym,
        if al_eq(mode, sym("nonfix")) {
            vec![
                vec![sym("x"), sym("val"), vec![sym("fix")]],
                vec![sym("y"), sym("val")],
                vec![sym("c"), sym("b1")]
            ]
        } else {
            vec![
                vec![sym("x"), sym("val"), vec![sym("fix")]],
                vec![sym("y"), sym("val"), vec![sym("fix")]],
                vec![sym("c"), sym("b1")]
            ]
        },
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")], vec![sym("c"), sym("b1")]],
            vec![sym("br"), sym("c"), vec![sym("join"), sym("x")], vec![sym("join"), sym("y")]]
        ],
        if al_eq(mode, sym("handler")) {
            vec![
                sym("block"),
                sym("join"),
                vec![vec![sym("p"), sym("val")]],
                vec![sym("attrs"), sym("handler")],
                vec![sym("ret"), sym("p")]
            ]
        } else {
            vec![sym("block"), sym("join"), vec![vec![sym("p"), sym("val")]], vec![sym("ret"), sym("p")]]
        }
    ] }) });
    let c_air = (if al_eq(mode, sym("entry")) { vec![
        sym("func"),
        string_to_symbol(cnm),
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
                vec![sym("r"), sym("val")],
                vec![sym("call"), vec![sym("sym"), hsym], sym("x"), sym("c")]
            ],
            vec![sym("ret"), sym("r")]
        ]
    ] } else { (if al_eq(mode, sym("switch")) { vec![
        sym("func"),
        string_to_symbol(cnm),
        vec![
            vec![sym("x"), sym("val"), vec![sym("fix")]],
            vec![sym("y"), sym("val")],
            vec![sym("k"), sym("i64")],
            vec![sym("c"), sym("b1")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![
                vec![sym("x"), sym("val"), vec![sym("fix")]],
                vec![sym("y"), sym("val")],
                vec![sym("k"), sym("i64")],
                vec![sym("c"), sym("b1")]
            ],
            vec![
                sym("="),
                vec![sym("r"), sym("val")],
                vec![sym("call"), vec![sym("sym"), hsym], sym("x"), sym("y"), sym("k"), sym("c")]
            ],
            vec![sym("ret"), sym("r")]
        ]
    ] } else { vec![
        sym("func"),
        string_to_symbol(cnm),
        vec![
            vec![sym("x"), sym("val"), vec![sym("fix")]],
            vec![sym("y"), sym("val")],
            vec![sym("c"), sym("b1")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs")],
        vec![
            sym("block"),
            sym("entry"),
            vec![
                vec![sym("x"), sym("val"), vec![sym("fix")]],
                vec![sym("y"), sym("val")],
                vec![sym("c"), sym("b1")]
            ],
            vec![
                sym("="),
                vec![sym("r"), sym("val")],
                vec![sym("call"), vec![sym("sym"), hsym], sym("x"), sym("y"), sym("c")]
            ],
            vec![sym("ret"), sym("r")]
        ]
    ] }) });
    let h_ins = (if al_eq(mode, sym("entry")) { vec![
        vec![sym("lbl"), hnm],
        vec![sym("cbnz"), 1, ".L1"],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("b"), hnm],
        vec![sym("lbl"), ".L1"],
        vec![sym("ret")]
    ] } else { (if al_eq(mode, sym("ok")) { vec![
        vec![sym("lbl"), hnm],
        vec![sym("cbnz"), 2, ".L1"],
        vec![sym("movz"), 0, 16, 0],
        vec![sym("lbl"), ".L1"],
        vec![sym("ret")]
    ] } else { vec![
        vec![sym("lbl"), hnm],
        vec![sym("cbnz"), 2, ".L1"],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("lbl"), ".L1"],
        vec![sym("ret")]
    ] }) });
    let c_pre = if al_eq(mode, sym("ok")) {
        vec![vec![sym("movz"), 0, 8, 0], vec![sym("movz"), 1, 16, 0]]
    } else {
        None
    };
    vec![
        sym("xa-air-a64-mir-dump"),
        "a64-r14-phi",
        None,
        vec![sym("air-module"), sym("m"), h_air, c_air],
        vec![
            vec![hnm, 0, 16, true, h_ins, None],
            vec![
                cnm,
                2,
                32,
                true,
                append(
                    vec![
                        vec![sym("lbl"), cnm],
                        vec![sym("stp-pre"), 29, 30, 31, -2],
                        vec![sym("mov-rr"), 29, 31],
                        vec![sym("sub-i"), 31, 31, 32],
                        vec![sym("movz"), 16, 2, 0],
                        vec![sym("stp-off"), 19, 16, 29, -2],
                        vec![sym("movz"), 16, 7, 0],
                        vec![sym("stur-x"), 16, 29, -24]
                    ],
                    c_pre,
                    vec![
                        vec![sym("bl"), hnm],
                        vec![sym("add-i"), 1, 0, 8],
                        vec![sym("stur-x"), 1, 29, -24],
                        vec![sym("bl"), "rt_b_cons"],
                        vec![sym("ldur-x"), 19, 29, -16],
                        vec![sym("mov-rr"), 31, 29],
                        vec![sym("ldp-post"), 29, 30, 31, 2],
                        vec![sym("ret")]
                    ]
                ),
                None
            ]
        ]
    ]
}

/// Machine-fault negative with re-derived evidence (`want` the rejecting rule's message).
// local
fn xav_a64_csp_mfault(nm: String, ngc: i64, insts: Vec<Val>, want: String) -> Vec<Val> {
    vec![nm, None, xav_a64_csp_t_dump("xfn_cspm", ngc, insts), want]
}

/// Negative machine-only fixtures: evidence shape, frame and prologue footprint stores (A-CSP-4).
// local
fn xav_a64_neg_csp_cases_a() -> Vec<Val> {
    let f = xav_a64_csp_f_trapu("xfn_cspn");
    let ev = xav_a64_csp_t_ev(f);
    let fm = xav_a64_csp_f_trapu("xfn_cspm");
    let pro = (|ins: Vec<Val>| -> Vec<Val> {
        xav_a64_csp_subst(fm, vec![sym("stp-off"), 17, 17, 29, -6], cons(vec![sym("stp-off"), 17, 17, 29, -6], ins))
    });
    vec![
        vec![
            "a64-csp-neg-no-ev",
            None,
            vec![
                sym("xa-air-a64-mir-dump-v2"),
                "a64-test",
                None,
                None,
                vec![vec!["xfn_cspn", 5, 80, true, f, None]]
            ],
            "lacks its (ev 1"
        ],
        vec![
            "a64-csp-neg-no-csp-sec",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, vec![sym("ev"), 1, vec![sym("tier2-v1")]]),
            "lacks its (csp-v1"
        ],
        vec![
            "a64-csp-neg-unknown-sec",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, append(ev, vec![vec![sym("bogus-v9")]])),
            "unknown evidence section"
        ],
        vec![
            "a64-csp-neg-imap-claim",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, xav_a64_csp_map_sec(ev, (|s: Vec<Val>| -> Vec<Val> {
                xav_a64_csp_subst(s, vec![sym("imap")], vec![vec![sym("imap"), vec![sym("fn"), "f"], vec![0, 0, sym("main"), 0, 1]]])
            }))),
            "bindings in a dump without AIR-L"
        ],
        vec![
            "a64-csp-neg-site-no-air",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, xav_a64_csp_map_sec(ev, (|s: Vec<Val>| -> Vec<Val> {
                append(s, vec![vec![sym("site"), 24, vec![sym("plan")]]])
            }))),
            "site record on a noreturn trap call"
        ],
        vec![
            "a64-csp-neg-use-claim",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, xav_a64_csp_map_sec(ev, (|s: Vec<Val>| -> Vec<Val> {
                xav_a64_csp_subst(s, vec![sym("use")], vec![vec![sym("use"), vec![sym("x")]]])
            }))),
            "malformed (csp-v1"
        ],
        vec![
            "a64-csp-neg-delete-call",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, xav_a64_csp_map_sec(ev, (|s: Vec<Val>| -> Vec<Val> {
                xav_a64_csp_subst(s, nth(6, s), vec![vec![sym("calls")]])
            }))),
            "has no call record"
        ],
        vec![
            "a64-csp-neg-pend",
            None,
            xav_a64_csp_v2("xfn_cspn", 5, f, xav_a64_csp_map_sec(ev, (|s: Vec<Val>| -> Vec<Val> {
                cons(nth(0, s), cons(nth(1, s), cons(3, xav_a64_csp_drop_n(s, 3))))
            }))),
            "differs from the prologue"
        ],
        vec![
            "a64-csp-neg-ngc",
            None,
            xav_a64_csp_v2("xfn_cspn", 4, f, ev),
            "differs from the entry's counted slots"
        ],
        xav_a64_csp_mfault("a64-csp-neg-pro-stur-d", 5, pro(vec![vec![sym("stur-d"), 8, 29, -24]]), "raw, FP or non-root word"),
        xav_a64_csp_mfault("a64-csp-neg-pro-stp-d", 5, pro(vec![vec![sym("stp-d-off"), 8, 9, 29, -4]]), "raw, FP or non-root word"),
        xav_a64_csp_mfault("a64-csp-neg-pro-x23", 5, pro(vec![vec![sym("stur-x"), 23, 29, -24]]), "raw, FP or non-root word"),
        xav_a64_csp_mfault("a64-csp-neg-pro-xzr", 5, pro(vec![vec![sym("stur-x"), 31, 29, -48]]), "raw, FP or non-root word"),
        xav_a64_csp_mfault("a64-csp-neg-prologue-count", 5, xav_a64_csp_subst(fm, vec![sym("movz"), 16, 5, 0], vec![vec![sym("movz"), 16, 2, 0]]), "differs from the entry's counted slots")
    ]
}

/// Negative machine-only fixtures: body stores through x29-derived registers, the count header, raw words in GC slots
/// and clobbered scratch reads (A-CSP-4/6).
// local
fn xav_a64_neg_csp_cases_b() -> Vec<Val> {
    let bd = (|ins: Vec<Val>| -> Vec<Val> {
        xav_a64_csp_f_body("xfn_cspm", ins)
    });
    vec![
        xav_a64_csp_mfault("a64-csp-neg-str-d-top", 5, bd(vec![vec![sym("stur-d"), 0, 29, -16]]), "into the GC slot footprint"),
        xav_a64_csp_mfault("a64-csp-neg-str-d-bottom", 5, bd(vec![vec![sym("stur-d"), 0, 29, -48]]), "into the GC slot footprint"),
        xav_a64_csp_mfault("a64-csp-neg-str-w-slot", 5, bd(vec![vec![sym("stur-w"), 3, 29, -40]]), "into the GC slot footprint"),
        xav_a64_csp_mfault("a64-csp-neg-hdr-store", 5, bd(vec![vec![sym("stur-x"), 2, 29, -8]]), "store to the count header"),
        xav_a64_csp_mfault("a64-csp-neg-mov-x29-d", 5, bd(vec![vec![sym("mov-rr"), 8, 29], vec![sym("stur-d"), 0, 8, -16]]), "into the GC slot footprint"),
        xav_a64_csp_mfault("a64-csp-neg-sub-i-x29-d", 5, bd(vec![vec![sym("sub-i"), 8, 29, 16], vec![sym("stur-d"), 0, 8, 0]]), "into the GC slot footprint"),
        xav_a64_csp_mfault("a64-csp-neg-sub-r-hdr", 5, bd(vec![vec![sym("movz"), 17, 8, 0], vec![sym("sub-r"), 17, 29, 17], vec![sym("stur-x"), 0, 17, 0]]), "store to the count header"),
        xav_a64_csp_mfault("a64-csp-neg-sub-i12-slot", 5, bd(vec![
            vec![sym("sub-i12"), 17, 29, 1],
            vec![sym("add-i"), 17, 17, 4080],
            vec![sym("stur-d"), 0, 17, 0]
        ]), "into the GC slot footprint"),
        xav_a64_csp_mfault("a64-csp-neg-sub-r-unknown", 5, bd(vec![vec![sym("sub-r"), 17, 29, 9], vec![sym("stur-x"), 0, 17, 0]]), "unknown-offset"),
        xav_a64_csp_mfault("a64-csp-neg-clob-into-slot", 5, xav_a64_csp_f_call("xfn_cspm", vec![vec![sym("stur-x"), 9, 29, -24]]), "a clobbered register"),
        xav_a64_csp_mfault("a64-csp-neg-x16-after-call", 5, xav_a64_csp_f_call("xfn_cspm", vec![vec![sym("mov-rr"), 3, 16]]), "x16 read after a call"),
        xav_a64_csp_mfault("a64-csp-neg-x16-fallthrough-lbl", 5, xav_a64_csp_f_call("xfn_cspm", vec![vec![sym("lbl"), 99], vec![sym("mov-rr"), 3, 16]]), "x16 read after a call"),
        xav_a64_csp_mfault("a64-csp-neg-x9-after-call", 5, xav_a64_csp_f_call("xfn_cspm", vec![vec![sym("mov-rr"), 3, 9]]), "x9 read after a call")
    ]
}

/// Negatives over the trap fixtures: forwarding-trap and noreturn-trap origins must match their machine shapes.
// local
fn xav_a64_neg_csp_cases_c() -> Vec<Val> {
    let tu = xav_a64_csp_f_trapu("xfn_cspt");
    let dv = xav_a64_csp_f_div("xfn_cspt");
    let ev_tu = xav_a64_csp_t_ev(tu);
    let ev_dv = xav_a64_csp_t_ev(dv);
    let ab = xav_a64_csp_f_call("xfn_cspt", None);
    let cs = (|ev: Vec<Val>, c: Vec<Val>| -> Vec<Val> {
        xav_a64_csp_map_sec(ev, (|s: Vec<Val>| -> Vec<Val> {
            xav_a64_csp_subst(s, nth(6, s), c)
        }))
    });
    vec![
        vec![
            "a64-csp-neg-trap-user-as-trap",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, tu, cs(ev_tu, vec![vec![sym("calls"), vec![24, vec![sym("rt"), sym("trap")], 0]]])),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-trap-user-brk",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, xav_a64_csp_subst(tu, vec![sym("movz"), 16, 7, 0], vec![vec![sym("brk"), 0], vec![sym("movz"), 16, 7, 0]]), ev_tu),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-trap-user-no-ret",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, xav_a64_csp_subst(tu, vec![sym("lbl"), 10], vec![vec![sym("lbl"), 10], vec![sym("b"), 10]]), ev_tu),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-trap-user-bne-target",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, xav_a64_csp_subst(xav_a64_csp_subst(tu, vec![sym("bcond"), "ne", 10], vec![vec![sym("bcond"), "ne", 11]]), vec![sym("lbl"), 10], vec![vec![sym("lbl"), 10], vec![sym("lbl"), 11]]), ev_tu),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-trap-user-no-forward",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, xav_a64_csp_subst(tu, vec![sym("str-x"), 16, 28, 224], vec![vec![sym("nop")]]), ev_tu),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-air-rt-b-error-as-trap-user",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, ab, cs(xav_a64_csp_t_ev(ab), vec![vec![sym("calls"), vec![24, vec![sym("rt"), sym("trap-user")], 0]]])),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-div-trap-as-call",
            None,
            xav_a64_csp_v2("xfn_cspt", 0, dv, cs(ev_dv, vec![
                vec![
                    sym("calls"),
                    vec![16, vec![sym("call"), "rt_div_zero"], 1],
                    vec![21, vec![sym("rt"), sym("trap")], 0]
                ]
            ])),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-div-trap-as-trap-user",
            None,
            xav_a64_csp_v2("xfn_cspt", 0, dv, cs(ev_dv, vec![
                vec![
                    sym("calls"),
                    vec![16, vec![sym("rt"), sym("trap-user")], 0],
                    vec![21, vec![sym("rt"), sym("trap")], 0]
                ]
            ])),
            "does not match its machine shape"
        ],
        vec![
            "a64-csp-neg-sp-bit",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, ab, cs(xav_a64_csp_t_ev(ab), vec![vec![sym("calls"), vec![24, vec![sym("call"), "rt_b_error"], 0]]])),
            "recorded safepoint bit"
        ],
        vec![
            "a64-csp-neg-dup-call",
            None,
            xav_a64_csp_v2("xfn_cspt", 5, ab, cs(xav_a64_csp_t_ev(ab), vec![
                vec![
                    sym("calls"),
                    vec![24, vec![sym("call"), "rt_b_error"], 1],
                    vec![24, vec![sym("call"), "rt_b_error"], 1]
                ]
            ])),
            "duplicate call record"
        ]
    ]
}

/// Build an unprivileged AIR-bound AArch64 MIR dump with one function `fname` and instruction list `insts`.
// local
fn xav_a64_l2_air_dump(fname: String, insts: Vec<Val>) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "l2-neg",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("b0"), vec![vec![sym("a"), sym("val")]], vec![sym("ret"), sym("a")]]
            ]
        ],
        vec![vec![fname, 0, 16, true, insts, None, vec![sym("ev"), 1]]]
    ]
}

/// L2-Opus (privileged D4a/system opcodes in unprivileged AArch64 AIR-bound MIR) and L1-Opus (large rt_alloc > 32768 B).
// local
fn xav_a64_neg_l2_cases() -> Vec<Val> {
    vec![
        vec![
            "l2-neg-a64-unpriv-air-msr",
            None,
            xav_a64_l2_air_dump("xfn_a64l2_1", vec![
                vec![sym("lbl"), "xfn_a64l2_1"],
                vec![sym("msr-sysreg"), 0, 24345],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")]
            ]),
            "xfn_a64l2_1@1: forbidden privileged/system instruction in unprivileged AIR-bound MIR: msr-sysreg"
        ],
        vec![
            "l2-neg-a64-unpriv-air-dc-ivac",
            None,
            xav_a64_l2_air_dump("xfn_a64l2_2", vec![
                vec![sym("lbl"), "xfn_a64l2_2"],
                vec![sym("dc-ivac"), 0],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")]
            ]),
            "xfn_a64l2_2@1: forbidden privileged/system instruction in unprivileged AIR-bound MIR: dc-ivac"
        ],
        vec![
            "l2-neg-a64-unpriv-air-wfi-dead",
            None,
            xav_a64_l2_air_dump("xfn_a64l2_3", vec![
                vec![sym("lbl"), "xfn_a64l2_3"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")],
                vec![sym("wfi")]
            ]),
            "xfn_a64l2_3@3: forbidden privileged/system instruction in unprivileged AIR-bound MIR: wfi"
        ],
        vec![
            "l1-neg-a64-x27-large-rt-alloc",
            None,
            xav_a64_csp_t_dump("xfn_a64l1_1", 0, vec![
                vec![sym("lbl"), "xfn_a64l1_1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("movz"), 0, 16, 1],
                vec![sym("bl"), "rt_alloc"],
                vec![sym("add-i"), 27, 0, 8],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "xfn_a64l1_1@6: unaligned or unchecked batch bump on x27 after rt_alloc"
        ],
        vec![
            "a64-neg-x27-unbounded-add-r",
            None,
            xav_a64_csp_t_dump("xfn_x27_n1", 0, vec![
                vec![sym("lbl"), "xfn_x27_n1"],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n1@4: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-neg-const-add-r",
            None,
            xav_a64_csp_t_dump("xfn_x27_n2", 0, vec![
                vec![sym("lbl"), "xfn_x27_n2"],
                vec![sym("movn"), 1, 7, 0],
                vec![sym("add-r"), 16, 27, 1],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n2@5: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-unaligned-add-i",
            None,
            xav_a64_csp_t_dump("xfn_x27_n3", 0, vec![
                vec![sym("lbl"), "xfn_x27_n3"],
                vec![sym("add-i"), 16, 27, 3],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n3@4: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-bounded-unaligned-add-r",
            None,
            xav_a64_csp_t_dump("xfn_x27_n4", 0, vec![
                vec![sym("lbl"), "xfn_x27_n4"],
                vec![sym("movz"), 16, 8192, 1],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n4@7: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-stale-hp-pre-across-call",
            None,
            xav_a64_csp_t_dump("xfn_x27_n6", 0, vec![
                vec![sym("lbl"), "xfn_x27_n6"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("stp-off"), 19, 20, 31, 0],
                vec![sym("add-i"), 19, 27, 16],
                vec![sym("movz"), 0, 16, 0],
                vec![sym("bl"), "rt_alloc"],
                vec![sym("cmp-r"), 19, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 19],
                vec![sym("lbl"), ".Ls"],
                vec![sym("ldp-off"), 19, 20, 31, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n6@10: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-stale-dyn-hp-pre-across-call",
            None,
            xav_a64_csp_t_dump("xfn_x27_n7", 0, vec![
                vec![sym("lbl"), "xfn_x27_n7"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("stp-off"), 19, 20, 31, 0],
                vec![sym("movz"), 16, 64, 0],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-r"), 19, 27, 0],
                vec![sym("movz"), 0, 16, 0],
                vec![sym("bl"), "rt_alloc"],
                vec![sym("cmp-r"), 19, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 19],
                vec![sym("lbl"), ".Ls"],
                vec![sym("ldp-off"), 19, 20, 31, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n7@14: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-stale-hp-cand-across-call",
            None,
            xav_a64_csp_t_dump("xfn_x27_n8", 0, vec![
                vec![sym("lbl"), "xfn_x27_n8"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("stp-off"), 19, 20, 31, 0],
                vec![sym("add-i"), 19, 27, 16],
                vec![sym("cmp-r"), 19, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("movz"), 0, 16, 0],
                vec![sym("bl"), "rt_alloc"],
                vec![sym("mov-rr"), 27, 19],
                vec![sym("lbl"), ".Ls"],
                vec![sym("ldp-off"), 19, 20, 31, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n8@10: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-aligned-unbounded-add-r",
            None,
            xav_a64_csp_t_dump("xfn_x27_n5", 0, vec![
                vec![sym("lbl"), "xfn_x27_n5"],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Lslow"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Lslow"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_n5@5: corrupted heap pointer x27"
        ],
        vec![
            "t2-neg-a64-raw-mv-stur-tc216",
            None,
            vec![
                sym("xa-air-a64-mir-dump-v2"),
                "a64-t2",
                None,
                vec![
                    sym("air-module"),
                    "m",
                    vec![
                        sym("func"),
                        "f_rmv",
                        vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                        sym("->"),
                        vec![sym("val"), sym("val")],
                        vec![sym("attrs"), vec![sym("conv"), sym("raw-mv")]],
                        vec![
                            sym("block"),
                            sym("entry"),
                            vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                            vec![sym("ret"), sym("x"), sym("y")]
                        ]
                    ]
                ],
                vec![
                    vec![
                        "xfn_f_rmv",
                        0,
                        16,
                        None,
                        vec![vec![sym("lbl"), "xfn_f_rmv"], vec![sym("stur-x"), 31, 28, 216], vec![sym("ret")]],
                        None,
                        vec![
                            sym("ev"),
                            1,
                            vec![
                                sym("csp-v1"),
                                0,
                                -1,
                                vec![sym("imap"), vec![sym("fn"), "f_rmv"], vec![0, 0, sym("main"), 1, 3]],
                                vec![
                                    sym("def"),
                                    vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                                    vec!["y", vec![vec![sym("main"), -2, 0]], "x1"]
                                ],
                                vec![sym("use")],
                                vec![sym("calls")]
                            ],
                            vec![sym("air-fn"), "f_rmv"],
                            vec![
                                sym("tier2-v1"),
                                vec![
                                    sym("sig"),
                                    vec![sym("params"), sym("val"), sym("val")],
                                    vec![sym("rets"), sym("val"), sym("val")],
                                    vec![sym("raw-mv")]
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
            ],
            "xfn_f_rmv@1: raw-mv function must not write TC mv-count/mv-marker/mv-roots (216..263)"
        ]
    ]
}

/// Pin fixtures for AArch64 x27 bump bounds/alignment/merge, raw-mv TC with call, and non-x28 TC copy stores.
// local
fn xav_a64_neg_x27_pin_cases() -> Vec<Val> {
    append(xav_a64_neg_nhr_excl_cases(), vec![
        vec![
            "a64-neg-x27-cmp-r-signed-gt",
            None,
            xav_a64_csp_t_dump("xfn_x27_c04", 0, vec![
                vec![sym("lbl"), "xfn_x27_c04"],
                vec![sym("movz"), 16, 64, 0],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "gt", ".Ls"],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_c04@8: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-cmp-r-1g-hi",
            None,
            xav_a64_csp_t_dump("xfn_x27_h02", 0, vec![
                vec![sym("lbl"), "xfn_x27_h02"],
                vec![sym("movz"), 16, 16384, 1],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h02@8: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-cmp-r-flag-collision",
            None,
            xav_a64_csp_t_dump("xfn_x27_c02", 0, vec![
                vec![sym("lbl"), "xfn_x27_c02"],
                vec![sym("movz"), 16, 4, 0],
                vec![sym("movk"), 16, 32768, 1],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_c02@9: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-const-unaligned-add-r",
            None,
            xav_a64_csp_t_dump("xfn_x27_h04", 0, vec![
                vec![sym("lbl"), "xfn_x27_h04"],
                vec![sym("movz"), 1, 12, 0],
                vec![sym("add-r"), 16, 27, 1],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h04@5: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-chain-unaligned-step",
            None,
            xav_a64_csp_t_dump("xfn_x27_h10", 0, vec![
                vec![sym("lbl"), "xfn_x27_h10"],
                vec![sym("add-i"), 16, 27, 8],
                vec![sym("add-i"), 17, 16, 7],
                vec![sym("cmp-r"), 17, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 17],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h10@5: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-aligned-plus-add-i4",
            None,
            xav_a64_csp_t_dump("xfn_x27_h12", 0, vec![
                vec![sym("lbl"), "xfn_x27_h12"],
                vec![sym("movz"), 16, 64, 0],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("add-i"), 0, 0, 4],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h12@9: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-ubfm-lsl2",
            None,
            xav_a64_csp_t_dump("xfn_x27_h14", 0, vec![
                vec![sym("lbl"), "xfn_x27_h14"],
                vec![sym("movz"), 16, 64, 0],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("ubfm"), 0, 0, 62, 61],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h14@8: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-movrr-unaligned",
            None,
            xav_a64_csp_t_dump("xfn_x27_h15", 0, vec![
                vec![sym("lbl"), "xfn_x27_h15"],
                vec![sym("add-i"), 17, 27, 8],
                vec![sym("mov-rr"), 1, 0],
                vec![sym("movz"), 16, 64, 0],
                vec![sym("cmp-r"), 1, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("add-r"), 16, 27, 1],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h15@9: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-andbm-lowmask",
            None,
            xav_a64_csp_t_dump("xfn_x27_h16", 0, vec![
                vec![sym("lbl"), "xfn_x27_h16"],
                vec![sym("add-i"), 17, 27, 8],
                vec![sym("and-bm"), 0, 0, 0, 5],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h16@6: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-aligned-then-ldrb",
            None,
            xav_a64_csp_t_dump("xfn_x27_h17", 0, vec![
                vec![sym("lbl"), "xfn_x27_h17"],
                vec![sym("add-i"), 17, 27, 8],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("ldr-b"), 0, 1, 0],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h17@7: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-merge-nonempty-align",
            None,
            xav_a64_csp_t_dump("xfn_x27_h18", 0, vec![
                vec![sym("lbl"), "xfn_x27_h18"],
                vec![sym("add-i"), 17, 27, 8],
                vec![sym("and-bm"), 1, 1, 61, 60],
                vec![sym("movz"), 16, 64, 0],
                vec![sym("cmp-r"), 0, 16],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("cbz"), 2, ".Lj"],
                vec![sym("and-bm"), 0, 0, 61, 60],
                vec![sym("lbl"), ".Lj"],
                vec![sym("add-r"), 16, 27, 0],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h18@12: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-merge-left-delta",
            None,
            xav_a64_csp_t_dump("xfn_x27_h19", 0, vec![
                vec![sym("lbl"), "xfn_x27_h19"],
                vec![sym("cbz"), 2, ".La"],
                vec![sym("add-i"), 16, 27, 8],
                vec![sym("b"), ".Lj"],
                vec![sym("lbl"), ".La"],
                vec![sym("add-i"), 17, 27, 8],
                vec![sym("sub-i"), 16, 27, 64],
                vec![sym("lbl"), ".Lj"],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h19@10: corrupted heap pointer x27"
        ],
        vec![
            "a64-neg-x27-merge-right-delta",
            None,
            xav_a64_csp_t_dump("xfn_x27_h19b", 0, vec![
                vec![sym("lbl"), "xfn_x27_h19b"],
                vec![sym("cbz"), 2, ".La"],
                vec![sym("add-i"), 17, 27, 8],
                vec![sym("sub-i"), 16, 27, 64],
                vec![sym("b"), ".Lj"],
                vec![sym("lbl"), ".La"],
                vec![sym("add-i"), 16, 27, 8],
                vec![sym("lbl"), ".Lj"],
                vec![sym("cmp-r"), 16, 26],
                vec![sym("bcond"), "hi", ".Ls"],
                vec![sym("mov-rr"), 27, 16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ls"],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("ret")]
            ]),
            "xfn_x27_h19b@10: corrupted heap pointer x27"
        ],
        vec![
            "t2-neg-a64-raw-mv-xzr216-with-call",
            None,
            vec![
                sym("xa-air-a64-mir-dump-v2"),
                "a64-t2",
                None,
                vec![
                    sym("air-module"),
                    "m",
                    vec![
                        sym("func"),
                        "f_rmv2",
                        vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                        sym("->"),
                        vec![sym("val"), sym("val")],
                        vec![sym("attrs"), vec![sym("conv"), sym("raw-mv")]],
                        vec![
                            sym("block"),
                            sym("entry"),
                            vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                            vec![sym("ret"), sym("x"), sym("y")]
                        ]
                    ]
                ],
                vec![
                    vec![
                        "xfn_f_rmv2",
                        0,
                        16,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_f_rmv2"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 16],
                            vec![sym("stur-x"), 31, 28, 216],
                            vec![sym("movz"), 0, 16, 0],
                            vec![sym("bl"), "rt_alloc"],
                            vec![sym("movz"), 0, 7, 0],
                            vec![sym("movz"), 1, 7, 0],
                            vec![sym("add-i"), 31, 31, 16],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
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
                                vec![sym("imap"), vec![sym("fn"), "f_rmv2"], vec![0, 0, sym("main"), 1, 12]],
                                vec![
                                    sym("def"),
                                    vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                                    vec!["y", vec![vec![sym("main"), -2, 0]], "x1"]
                                ],
                                vec![sym("use")],
                                vec![sym("calls"), vec![6, vec![sym("rt"), sym("alloc")], 1]]
                            ],
                            vec![sym("air-fn"), "f_rmv2"],
                            vec![
                                sym("tier2-v1"),
                                vec![
                                    sym("sig"),
                                    vec![sym("params"), sym("val"), sym("val")],
                                    vec![sym("rets"), sym("val"), sym("val")],
                                    vec![sym("raw-mv")]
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
            ],
            "xfn_f_rmv2@4: raw-mv function must not write TC mv-count/mv-marker/mv-roots (216..263)"
        ],
        vec![
            "t2-neg-a64-raw-mv-tc232-copy",
            None,
            vec![
                sym("xa-air-a64-mir-dump-v2"),
                "a64-t2",
                None,
                vec![
                    sym("air-module"),
                    "m",
                    vec![
                        sym("func"),
                        "f_rmv3",
                        vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                        sym("->"),
                        vec![sym("val"), sym("val")],
                        vec![sym("attrs"), vec![sym("conv"), sym("raw-mv")]],
                        vec![
                            sym("block"),
                            sym("entry"),
                            vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                            vec![sym("ret"), sym("x"), sym("y")]
                        ]
                    ]
                ],
                vec![
                    vec![
                        "xfn_f_rmv3",
                        0,
                        16,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_f_rmv3"],
                            vec![sym("add-i"), 5, 28, 232],
                            vec![sym("stur-x"), 31, 5, 0],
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
                                vec![sym("imap"), vec![sym("fn"), "f_rmv3"], vec![0, 0, sym("main"), 1, 4]],
                                vec![
                                    sym("def"),
                                    vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                                    vec!["y", vec![vec![sym("main"), -2, 0]], "x1"]
                                ],
                                vec![sym("use")],
                                vec![sym("calls")]
                            ],
                            vec![sym("air-fn"), "f_rmv3"],
                            vec![
                                sym("tier2-v1"),
                                vec![
                                    sym("sig"),
                                    vec![sym("params"), sym("val"), sym("val")],
                                    vec![sym("rets"), sym("val"), sym("val")],
                                    vec![sym("raw-mv")]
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
            ],
            "xfn_f_rmv3@2: raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + 232]"
        ],
        vec![
            "t2-neg-a64-raw-mv-tc240-strx-copy",
            None,
            vec![
                sym("xa-air-a64-mir-dump-v2"),
                "a64-t2",
                None,
                vec![
                    sym("air-module"),
                    "m",
                    vec![
                        sym("func"),
                        "f_rmv4",
                        vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                        sym("->"),
                        vec![sym("val"), sym("val")],
                        vec![sym("attrs"), vec![sym("conv"), sym("raw-mv")]],
                        vec![
                            sym("block"),
                            sym("entry"),
                            vec![vec![sym("x"), sym("val")], vec![sym("y"), sym("val")]],
                            vec![sym("ret"), sym("x"), sym("y")]
                        ]
                    ]
                ],
                vec![
                    vec![
                        "xfn_f_rmv4",
                        0,
                        16,
                        None,
                        vec![
                            vec![sym("lbl"), "xfn_f_rmv4"],
                            vec![sym("add-i"), 5, 28, 8],
                            vec![sym("str-x"), 0, 5, 240],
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
                                vec![sym("imap"), vec![sym("fn"), "f_rmv4"], vec![0, 0, sym("main"), 1, 4]],
                                vec![
                                    sym("def"),
                                    vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                                    vec!["y", vec![vec![sym("main"), -2, 0]], "x1"]
                                ],
                                vec![sym("use")],
                                vec![sym("calls")]
                            ],
                            vec![sym("air-fn"), "f_rmv4"],
                            vec![
                                sym("tier2-v1"),
                                vec![
                                    sym("sig"),
                                    vec![sym("params"), sym("val"), sym("val")],
                                    vec![sym("rets"), sym("val"), sym("val")],
                                    vec![sym("raw-mv")]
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
            ],
            "xfn_f_rmv4@2: raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + 248]"
        ]
    ])
}

/// Build a 2-fn AIR-bound `-v2` dump where callee invokes `(call.rt (sym RT) a b)` and caller claims `sp=0` (NHR demotion).
// local
fn xav_a64_csp_nhr_call_dump(fname: String, rt_nm: String) -> Vec<Val> {
    let cnm = concat(fname, "_cal");
    let cins = vec![
        vec![sym("lbl"), cnm],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("stur-x"), 31, 29, -8],
        vec![sym("bl"), rt_nm],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let mins = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("stur-x"), 31, 29, -8],
        vec![sym("bl"), cnm],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-nhr",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(cnm),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), string_to_symbol(rt_nm)], sym("a"), sym("b")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ],
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), string_to_symbol(cnm)], sym("a"), sym("b")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ],
        vec![
            vec![
                cnm,
                0,
                48,
                None,
                cins,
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
                            vec![sym("fn"), cnm],
                            vec![0, 0, sym("main"), 5, 6],
                            vec![0, 1, sym("main"), 6, 9]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["b", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["r", vec![vec![sym("main"), 5, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![5, vec![sym("air"), 0, 0, sym("main")], 0]]
                    ],
                    vec![sym("air-fn"), cnm],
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
                0,
                48,
                None,
                mins,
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
                            vec![0, 0, sym("main"), 5, 6],
                            vec![0, 1, sym("main"), 6, 9]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["b", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["r", vec![vec![sym("main"), 5, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![5, vec![sym("air"), 0, 0, sym("main")], 0]]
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

/// Negative AArch64 NHR exclusion fixtures (`rt_w1d_has_nan_mmap`-reaching helpers reading `x27`) and `rt_b_bytes_byte` non-fixnum.
// local
fn xav_a64_neg_nhr_excl_cases() -> Vec<Val> {
    let sp_msg = "recorded safepoint bit 0 differs from the recomputed 1";
    vec![
        vec![
            "a64-csp-neg-nhr-rt-b-equal",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n1", "rt_b_equal"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-equal-bool",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n2", "rt_equal_bool"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-b-map-get",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n3", "rt_b_map_get"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-b-map-has",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n4", "rt_b_map_has"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-b-map-get-raw",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n5", "rt_b_map_get_raw"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-b-map-has-raw",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n6", "rt_b_map_has_raw"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-b-map-get-sym-raw",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n7", "rt_b_map_get_sym_raw"),
            sp_msg
        ],
        vec![
            "a64-csp-neg-nhr-rt-b-map-has-sym-raw",
            None,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n8", "rt_b_map_has_sym_raw"),
            sp_msg
        ],
        vec![
            "a64-r14-neg-bytes-byte-not-fixnum",
            None,
            xav_a64_csp_t_dump("xfn_bbyte_n1", 2, vec![
                vec![sym("lbl"), "xfn_bbyte_n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 0, 400, 0],
                vec![sym("bl"), "rt_b_bytes_byte"],
                vec![sym("add-i"), 0, 0, 8],
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons"
        ]
    ]
}

/// Helper building a `-v1` AArch64 MIR dump with explicit `ngc` so `xav-a64-gc-r14-verify-mod` is exercised directly.
// local
fn xav_a64_r14_v1(fname: String, ngc: i64, insts: Vec<Val>) -> Vec<Val> {
    vec![sym("xa-air-a64-mir-dump"), "a64-test", None, None, vec![vec![fname, ngc, 64, true, insts]]]
}

/// P9-2 AArch64 GC-root value-kind R1-R4 negative fault-injection fixtures (13 cases covering R1, R2, R3, R4).
// local
fn xav_a64_neg_gc_r14_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-r14-neg-r1-uninit-slot",
            None,
            xav_a64_csp_t_dump("xfn_r14n1", 2, vec![
                vec![sym("lbl"), "xfn_r14n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-raw-alu-slot",
            None,
            xav_a64_csp_t_dump("xfn_r14n2", 2, vec![
                vec![sym("lbl"), "xfn_r14n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("add-i"), 1, 0, 1],
                vec![sym("stur-x"), 1, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-raw-x19",
            None,
            xav_a64_csp_t_dump("xfn_r14n3", 2, vec![
                vec![sym("lbl"), "xfn_r14n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("sbfm"), 19, 0, 3, 63],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-fmov-x20",
            None,
            xav_a64_csp_t_dump("xfn_r14n4", 2, vec![
                vec![sym("lbl"), "xfn_r14n4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 20, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("fmov-xd"), 20, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 20, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x20"
        ],
        vec![
            "a64-r14-neg-r1-raw-stack-smuggle",
            None,
            xav_a64_csp_t_dump("xfn_r14n5", 2, vec![
                vec![sym("lbl"), "xfn_r14n5"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("add-i"), 1, 0, 1],
                vec![sym("stur-x"), 1, 29, -32],
                vec![sym("ldur-x"), 2, 29, -32],
                vec![sym("stur-x"), 2, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r3-post-call-scratch",
            None,
            xav_a64_csp_t_dump("xfn_r14n6", 2, vec![
                vec![sym("lbl"), "xfn_r14n6"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("stur-x"), 1, 29, -24],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r2-fp-in-gc-slot",
            None,
            xav_a64_r14_v1("xfn_r14n7", 2, vec![
                vec![sym("lbl"), "xfn_r14n7"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("str-d"), 0, 31, 8],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R2 violation: unboxed float/narrow write"
        ],
        vec![
            "a64-r14-neg-r2-simd-in-gc-slot",
            None,
            xav_a64_r14_v1("xfn_r14n8", 3, vec![
                vec![sym("lbl"), "xfn_r14n8"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("str-q"), 0, 31, 16],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R2 violation: unboxed SIMD write"
        ],
        vec![
            "a64-r14-neg-r2-narrow-in-gc-slot",
            None,
            xav_a64_r14_v1("xfn_r14n9", 2, vec![
                vec![sym("lbl"), "xfn_r14n9"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("str-w"), 0, 31, 8],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R2 violation: unboxed float/narrow write"
        ],
        vec![
            "a64-r14-neg-r3-corrupt-hdr",
            None,
            xav_a64_r14_v1("xfn_r14n10", 2, vec![
                vec![sym("lbl"), "xfn_r14n10"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("str-x"), 0, 31, 24],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R3/R4 violation: non-constant or invalid GC frame header"
        ],
        vec![
            "a64-r14-neg-r4-missing-hdr",
            None,
            xav_a64_r14_v1("xfn_r14n11", 2, vec![
                vec![sym("lbl"), "xfn_r14n11"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R4 violation: GC-capable call rt_b_cons without counted frame header"
        ],
        vec![
            "a64-r14-neg-r4-hdr-too-small",
            None,
            xav_a64_r14_v1("xfn_r14n12", 3, vec![
                vec![sym("lbl"), "xfn_r14n12"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R4 violation: GC frame header count N=1 < required 3"
        ],
        vec![
            "a64-r14-neg-r4-csroot-in-raw",
            None,
            xav_a64_r14_v1("xfn_r14n13", 2, vec![
                vec![sym("lbl"), "xfn_r14n13"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -3],
                vec![sym("stur-x"), 19, 29, -32],
                vec![sym("mov-rr"), 19, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -32],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R4 violation: modified callee-saved GC root reg x19 not saved in counted GC slot"
        ],
        vec![
            "a64-r14-neg-r1-unguarded-param-add",
            None,
            xav_a64_r14_v1("xfn_r14n14", 2, vec![
                vec![sym("lbl"), "xfn_r14n14"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("add-r"), 1, 0, 0],
                vec![sym("stur-x"), 1, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-unrelated-cbz-tst",
            None,
            xav_a64_r14_v1("xfn_r14n15", 2, vec![
                vec![sym("lbl"), "xfn_r14n15"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("movz"), 1, 0, 0],
                vec![sym("tst-bm"), 8, 0, 2],
                vec![sym("cbz"), 1, ".Ltaken"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")],
                vec![sym("lbl"), ".Ltaken"],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r2-unaligned-stur-gc",
            None,
            xav_a64_r14_v1("xfn_r14n16", 3, vec![
                vec![sym("lbl"), "xfn_r14n16"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("stur-x"), 8, 29, -31],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R2/R3 violation: unaligned store (stur-x) overlaps GC-root or header slots"
        ],
        vec![
            "a64-r14-neg-r4-uncounted-csroot",
            None,
            xav_a64_r14_v1("xfn_r14n17", 0, vec![
                vec![sym("lbl"), "xfn_r14n17"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("stur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 19, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R4 violation: modified callee-saved GC root reg x19 not saved in counted GC slot"
        ],
        vec![
            "a64-r14-neg-r2-movrr-fp-alias",
            None,
            xav_a64_r14_v1("xfn_r14n18", 2, vec![
                vec![sym("lbl"), "xfn_r14n18"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("mov-rr"), 8, 29],
                vec![sym("stur-d"), 0, 8, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R2 violation: unboxed float/narrow write"
        ]
    ]
}

/// Extra P9-2 R1-R4 negative fixtures pinning strict pfix closure on ubfm/lslv/madd/and-r-lsl & killed mod-8 aliases.
// local
fn xav_a64_neg_gc_r14_cases_b() -> Vec<Val> {
    vec![
        vec![
            "a64-r14-neg-r1-copied-fp-alias-kill",
            None,
            xav_a64_csp_t_dump("xfn_r14n5b", 2, vec![
                vec![sym("lbl"), "xfn_r14n5b"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("ldur-x"), 10, 29, -24],
                vec![sym("mov-rr"), 11, 29],
                vec![sym("movz"), 12, 7, 0],
                vec![sym("stur-x"), 12, 11, -24],
                vec![sym("tst-bm"), 10, 0, 2],
                vec![sym("bcond"), "ne", 1],
                vec![sym("ldur-x"), 13, 29, -24],
                vec![sym("ubfm"), 13, 13, 63, 62],
                vec![sym("stur-x"), 13, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), 1],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-cmprlsl-clobbers-tst",
            None,
            xav_a64_csp_t_dump("xfn_r14n5c", 2, vec![
                vec![sym("lbl"), "xfn_r14n5c"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("ldur-x"), 10, 29, -24],
                vec![sym("tst-bm"), 10, 0, 2],
                vec![sym("movz"), 11, 0, 0],
                vec![sym("cmp-r-lsl"), 11, 11, 1],
                vec![sym("bcond"), "ne", 1],
                vec![sym("ldur-x"), 13, 29, -24],
                vec![sym("ubfm"), 13, 13, 63, 62],
                vec![sym("stur-x"), 13, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), 1],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-ubfm-lsl1-raw",
            None,
            xav_a64_r14_v1("xfn_r14n17", 2, vec![
                vec![sym("lbl"), "xfn_r14n17"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("ubfm"), 8, 8, 63, 62],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-lslv-raw",
            None,
            xav_a64_r14_v1("xfn_r14n18", 2, vec![
                vec![sym("lbl"), "xfn_r14n18"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("movz"), 1, 3, 0],
                vec![sym("lslv"), 8, 8, 1],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-madd-raw-acc",
            None,
            xav_a64_r14_v1("xfn_r14n19", 2, vec![
                vec![sym("lbl"), "xfn_r14n19"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 1, 8, 0],
                vec![sym("movz"), 2, 3, 0],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("madd"), 8, 1, 2, 8],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-and-r-lsl-raw",
            None,
            xav_a64_r14_v1("xfn_r14n20", 2, vec![
                vec![sym("lbl"), "xfn_r14n20"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 8, 5, 0],
                vec![sym("movz"), 1, 1, 0],
                vec![sym("and-r-lsl"), 8, 8, 1, 2],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-mod8-alias-killed",
            None,
            xav_a64_r14_v1("xfn_r14n21", 2, vec![
                vec![sym("lbl"), "xfn_r14n21"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("add-i"), 3, 0, 32],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("bcond"), "ne", ".Ltrap"],
                vec![sym("stur-x"), 3, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Ltrap"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-csp-neg-lit-i64-drop-reload",
            None,
            xav_a64_csp_lit_i64_dump("xfn_liti64_bad", 40, None),
            "differs from the machine saves"
        ],
        vec![
            "a64-r14-neg-air-phi-nonfix",
            None,
            xav_a64_r14_phi_dump("xfn_phin1", sym("nonfix")),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-air-phi-handler",
            None,
            xav_a64_r14_phi_dump("xfn_phin2", sym("handler")),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-air-entry-backedge",
            None,
            xav_a64_r14_phi_dump("xfn_phin3", sym("entry")),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-air-switch-nonfix",
            None,
            xav_a64_r14_phi_dump("xfn_phin4", sym("switch")),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-ubfiz-shift2-raw",
            None,
            xav_a64_r14_v1("xfn_r525n1", 2, vec![
                vec![sym("lbl"), "xfn_r525n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("ubfm"), 8, 8, 62, 0],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-ubfx-61-61-raw",
            None,
            xav_a64_r14_v1("xfn_r525n2", 2, vec![
                vec![sym("lbl"), "xfn_r525n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 8, 1, 0],
                vec![sym("ubfm"), 8, 8, 61, 61],
                vec![sym("stur-x"), 8, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r14-neg-r1-sbfm-clobbers-tag",
            None,
            xav_a64_r14_v1("xfn_r525n3", 2, vec![
                vec![sym("lbl"), "xfn_r525n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm"), 10, 2, 0, 2],
                vec![sym("sbfm"), 10, 3, 3, 63],
                vec![sym("cbnz"), 10, ".Lskip"],
                vec![sym("add-i"), 19, 2, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-csel-unverified-mv",
            None,
            xav_a64_r14_v1("xfn_r525n4", 2, vec![
                vec![sym("lbl"), "xfn_r525n4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 5, 8, 0],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("csel"), 5, 5, 16, "gt"],
                vec![sym("add-i"), 19, 5, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-ccmp-wrong-nzcv",
            None,
            xav_a64_r14_v1("xfn_r581n1", 2, vec![
                vec![sym("lbl"), "xfn_r581n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("mov-rr"), 19, 0],
                vec![sym("tst-bm"), 19, 0, 2],
                vec![sym("ccmp-i"), 19, 0, 0, "eq"],
                vec![sym("bcond"), "le", ".Lskip"],
                vec![sym("add-i"), 19, 19, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-ccmp-wrong-cond",
            None,
            xav_a64_r14_v1("xfn_r581n2", 2, vec![
                vec![sym("lbl"), "xfn_r581n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("mov-rr"), 19, 0],
                vec![sym("tst-bm"), 19, 0, 2],
                vec![sym("ccmp-i"), 19, 0, 4, "ne"],
                vec![sym("bcond"), "le", ".Lskip"],
                vec![sym("add-i"), 19, 19, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-x30-lr-fixnum-guard",
            None,
            xav_a64_r14_v1("xfn_r581n3", 2, vec![
                vec![sym("lbl"), "xfn_r581n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("tst-bm"), 30, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("add-i"), 19, 30, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ]
    ]
}

/// Negative R1-R4 GC-root fixtures for `csinc`/`csinv`: reject invalid-tag constants (8+1=9, ~8=-9), non-constant r2,
/// and treating a `nil|1` `csinc` result as a fixnum (`pfix`).
// local
fn xav_a64_neg_gc_csop_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-r14-neg-r1-csinc-bad-tag",
            None,
            xav_a64_r14_v1("xfn_csopn1", 2, vec![
                vec![sym("lbl"), "xfn_csopn1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 5, 8, 0],
                vec![sym("csinc"), 19, 5, 5, "eq"],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-csinv-bad-tag",
            None,
            xav_a64_r14_v1("xfn_csopn2", 2, vec![
                vec![sym("lbl"), "xfn_csopn2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 5, 8, 0],
                vec![sym("csinv"), 19, 5, 5, "eq"],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-csinc-nonconst",
            None,
            xav_a64_r14_v1("xfn_csopn3", 2, vec![
                vec![sym("lbl"), "xfn_csopn3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("csinc"), 19, 0, 0, "eq"],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-csinc-nil-not-pfix",
            None,
            xav_a64_r14_v1("xfn_csopn4", 2, vec![
                vec![sym("lbl"), "xfn_csopn4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 5, 7, 0],
                vec![sym("csinc"), 5, 5, 5, "eq"],
                vec![sym("add-i"), 19, 5, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ]
    ]
}

/// R672 negative soundness pins for stack-alias kill, wrong `csel` cc after `tst-bm`, and non-tag0 `orr-bm` in GC slot.
// local
fn xav_a64_neg_r672_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-r672-neg-stk-store-kills-slot-alias",
            None,
            xav_a64_r14_v1("xfn_r672n1", 2, vec![
                vec![sym("lbl"), "xfn_r672n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("ldur-x"), 1, 29, -24],
                vec![sym("movz"), 5, 5, 0],
                vec![sym("stur-x"), 5, 29, -24],
                vec![sym("tst-bm"), 1, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r672-neg-csel-wrong-cc-raw",
            None,
            xav_a64_r14_v1("xfn_r672n2", 2, vec![
                vec![sym("lbl"), "xfn_r672n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("movz"), 2, 0, 0],
                vec![sym("csel"), 0, 0, 2, "ne"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r672-neg-orrbm-tag7-gcslot",
            None,
            xav_a64_csp_t_dump("xfn_r672n3", 2, vec![
                vec![sym("lbl"), "xfn_r672n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm"), 16, 31, 0, 51],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "stur-x stores the raw constant 4503599627370495 into a GC slot"
        ],
        vec![
            "a64-r14-neg-andbm-src-clobber",
            None,
            xav_a64_r14_v1("xfn_intp_n1", 2, vec![
                vec![sym("lbl"), "xfn_intp_n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm"), 10, 0, 0, 2],
                vec![sym("mov-rr"), 0, 1],
                vec![sym("cbnz"), 10, ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-cmpi-nonfixconst",
            None,
            xav_a64_r14_v1("xfn_fxc_n1", 2, vec![
                vec![sym("lbl"), "xfn_fxc_n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("cmp-i"), 0, 7],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-cmpi-fixconst-wrong-pol",
            None,
            xav_a64_r14_v1("xfn_fxc_n2", 2, vec![
                vec![sym("lbl"), "xfn_fxc_n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("cmp-i"), 0, 64],
                vec![sym("bcond"), "eq", ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ]
    ]
}

/// Negative AArch64 GC-root & indirect-call fixtures for `orr-bm0`, fixnum-guarded `csel`, and static-closure `adr-lbl-add`.
// local
fn xav_a64_neg_gc_bm0_csel_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-r14-neg-r1-orrbm0-bad-tag",
            None,
            xav_a64_r14_v1("xfn_bm0n1", 2, vec![
                vec![sym("lbl"), "xfn_bm0n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 19, 31, 0, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-csel-wrong-cc",
            None,
            xav_a64_r14_v1("xfn_csfxn1", 2, vec![
                vec![sym("lbl"), "xfn_csfxn1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("csel"), 1, 31, 0, "eq"],
                vec![sym("add-i"), 19, 1, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-r1-csel-untested-reg",
            None,
            xav_a64_r14_v1("xfn_csfxn2", 2, vec![
                vec![sym("lbl"), "xfn_csfxn2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("tst-bm"), 0, 0, 2],
                vec![sym("csel"), 1, 31, 2, "ne"],
                vec![sym("add-i"), 19, 1, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-neg-adr-lbl-add-nonclo-blr",
            None,
            xav_a64_r14_v1("xfn_adrcn1", 0, vec![
                vec![sym("lbl"), "xfn_adrcn1"],
                vec![sym("adr-lbl-add"), 9, "xstr_1", 4],
                vec![sym("ldur-x"), 16, 9, 4],
                vec![sym("blr"), 16],
                vec![sym("ret")]
            ]),
            "unvalidated indirect call blr x16"
        ],
        vec![
            "a64-neg-adr-lbl-add-wrong-tag-blr",
            None,
            xav_a64_r14_v1("xfn_adrcn2", 0, vec![
                vec![sym("lbl"), "xfn_adrcn2"],
                vec![sym("adr-lbl-add"), 9, "xclo_lam_1", 2],
                vec![sym("ldur-x"), 16, 9, 4],
                vec![sym("blr"), 16],
                vec![sym("ret")]
            ]),
            "unvalidated indirect call blr x16"
        ]
    ]
}

/// R703 hostile negative soundness pins for N=0 bitmask masks, SP-adj tag-test clobber, store-skipping clobber,
/// quote-fixvec bounds/offset/cc/clobber attacks, and non-fixnum `raw-mv` lane across safepoint.
// local
fn xav_a64_neg_r703_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-r703-neg-orrbm0-tag4-gcslot",
            None,
            xav_a64_r14_v1("xfn_r703n1", 2, vec![
                vec![sym("lbl"), "xfn_r703n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 16, 31, 30, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r703-neg-orrbm0-es4-s1-gcslot",
            None,
            xav_a64_r14_v1("xfn_r703n2", 2, vec![
                vec![sym("lbl"), "xfn_r703n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 16, 31, 1, 57],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r703-neg-orrbm0-es2-gcslot",
            None,
            xav_a64_r14_v1("xfn_r703n3", 2, vec![
                vec![sym("lbl"), "xfn_r703n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 16, 31, 1, 60],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r703-neg-orrbm0-nonfix-src",
            None,
            xav_a64_r14_v1("xfn_r703n4", 2, vec![
                vec![sym("lbl"), "xfn_r703n4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-bm0"), 16, 0, 29, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r703-neg-sp-adj-clob-src",
            None,
            xav_a64_r14_v1("xfn_r703n5", 2, vec![
                vec![sym("lbl"), "xfn_r703n5"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("and-bm"), 12, 0, 0, 2],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("movz"), 0, 5, 0],
                vec![sym("add-i"), 31, 31, 16],
                vec![sym("cbnz"), 12, ".Lskip"],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r703-neg-orr-movz-tstbm-mul",
            None,
            xav_a64_csp_t_dump("xfn_r703n6", 2, vec![
                vec![sym("lbl"), "xfn_r703n6"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("orr-r"), 16, 0, 1],
                vec![sym("movz"), 1, 5, 0],
                vec![sym("tst-bm"), 16, 0, 2],
                vec![sym("bcond"), "ne", ".Lskip"],
                vec![sym("mul"), 16, 0, 1],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        vec![
            "a64-r703-neg-fxv-unchecked-add",
            None,
            xav_a64_r703_fxv_dump("xfn_r703n7", vec![
                vec![sym("movn"), 16, 7, 0],
                vec![sym("add-r"), 16, 0, 16],
                vec![sym("ldur-x"), 0, 16, 11],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r703-neg-fxv-wrong-cc",
            None,
            xav_a64_r703_fxv_dump("xfn_r703n8", vec![
                vec![sym("ldur-x"), 2, 0, 3],
                vec![sym("movn"), 16, 7, 0],
                vec![sym("cmp-r-lsl"), 16, 2, 3],
                vec![sym("bcond"), "cc", ".Lskip"],
                vec![sym("add-r"), 16, 0, 16],
                vec![sym("ldur-x"), 0, 16, 11],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r703-neg-fxv-wrong-off19",
            None,
            xav_a64_r703_fxv_dump("xfn_r703n9", vec![
                vec![sym("ldur-x"), 2, 0, 3],
                vec![sym("movz"), 16, 0, 0],
                vec![sym("cmp-r-lsl"), 16, 2, 3],
                vec![sym("bcond"), "cs", ".Lskip"],
                vec![sym("add-r"), 16, 0, 16],
                vec![sym("ldur-x"), 0, 16, 19],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r703-neg-fxv-movrr-kills-rv",
            None,
            xav_a64_r703_fxv_dump("xfn_r703n10", vec![
                vec![sym("ldur-x"), 2, 0, 3],
                vec![sym("mov-rr"), 0, 2],
                vec![sym("movz"), 16, 0, 0],
                vec![sym("cmp-r-lsl"), 16, 0, 3],
                vec![sym("bcond"), "cs", ".Lskip"],
                vec![sym("add-r"), 16, 0, 16],
                vec![sym("ldur-x"), 0, 16, 11],
                vec![sym("add-i"), 19, 0, 8],
                vec![sym("bl"), "rt_b_cons"]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r703-neg-rawmv-nonfix-x23",
            None,
            xav_a64_r703_rawmv_dump("xfn_r703n11", true),
            "x23 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-r5ub-nonfix-stale",
            None,
            xav_a64_csp_r5ub_dump("xfn_r5ub_n1", None, 8, None),
            "x24 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-r5ub-step1-gcslot",
            None,
            xav_a64_csp_r5ub_dump("xfn_r5ub_n2", true, 1, true),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-c0-gcok-tag0-param",
            None,
            xav_a64_csp_c0_gcok_dump("xfn_r5ub_n3"),
            "val tp live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-csp-neg-andbm-gap-src-clob",
            None,
            xav_a64_csp_andbm_gap_dump("xfn_abgap_n1", true),
            "x17 read after a safepoint left it stale"
        ]
    ]
}

/// Build an A-CSP dump testing slot-scoped constant edge-rename: `x1` holds raw `i64` `l_1` refined to `(k . 7)` while
/// `x5` carries `h.const 7` for `val` param `mr`; when `bad-p`, `x5` omits `7` and only `x1` holds `7`.
// local
fn xav_a64_csp_r1074_const_ren_dump(fname: String, bad_p: bool) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-r1074-cren",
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
                    vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.eq"), sym("x"), vec![sym("i"), 7]]],
                    vec![sym("br"), sym("c"), sym("b1"), sym("b2")]
                ],
                vec![
                    sym("block"),
                    sym("b1"),
                    None,
                    vec![sym("="), vec![sym("k"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                    vec![sym("jump"), sym("j1"), sym("k")]
                ],
                vec![sym("block"), sym("b2"), None, vec![sym("jump"), sym("j1"), sym("a")]],
                vec![
                    sym("block"),
                    sym("j1"),
                    vec![vec![sym("mr"), sym("val")]],
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("sh"), sym("i64")], vec![sym("l.shl"), sym("x"), vec![sym("i"), 3]]],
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
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 48],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("cmp-i"), 1, 7],
                    vec![sym("bcond"), "eq", ".Lb1"],
                    vec![sym("mov-rr"), 5, 0],
                    vec![sym("b"), ".Lj1"],
                    vec![sym("lbl"), ".Lb1"],
                    (if al_truthy(&(bad_p)) { vec![sym("movz"), 5, 0, 0] } else { vec![sym("movz"), 5, 7, 0] }),
                    vec![sym("lbl"), ".Lj1"],
                    vec![sym("stur-x"), 1, 29, -32],
                    vec![sym("stur-x"), 5, 29, -24],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("ldur-x"), 1, 29, -32],
                    vec![sym("ldur-x"), 5, 29, -24],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("ubfm"), 0, 1, 61, 60],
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
                            vec![0, 0, sym("main"), 8, 8],
                            vec![0, 1, sym("main"), 8, 10],
                            vec![2, 0, sym("main"), 10, 12],
                            vec![1, 0, sym("main"), 12, 14],
                            vec![1, 1, sym("main"), 14, 14],
                            vec![3, 0, sym("main"), 14, 23],
                            vec![3, 1, sym("main"), 23, 24],
                            vec![3, 2, sym("main"), 24, 24],
                            vec![3, 3, sym("main"), 24, 28]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["mr", vec![vec![sym("main"), -2, 0]], "x5"],
                            vec!["k", vec![vec![sym("main"), 13, 0]], "x5"],
                            vec!["r", vec![vec![sym("main"), 18, 0]], "x0"],
                            vec!["sh", vec![vec![sym("main"), 23, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), -1, 0]], "=sh"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![18, vec![sym("air"), 3, 0, sym("main")], 1]],
                        vec![sym("site"), 18, vec![sym("plan"), vec!["x1", sym("raw"), -32], vec!["x5", sym("val"), -24]]]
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

/// Build an A-CSP dump testing empty-range `tj`-clamped watch: `bl rt_b_cons` followed by fused `cbnz 0 ".Lret"` inside
/// block 1's call range before merge label `.Lm` (also reached from block 0 skipping the call); `clob-p` clobbers `x0`.
// local
fn xav_a64_csp_r1074_tj_clamp_dump(fname: String, clob_p: bool) -> Vec<Val> {
    let body = if al_truthy(&(clob_p)) {
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 32],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("cbnz"), 1, ".Lm"],
            vec![sym("mov-rr"), 1, 0],
            vec![sym("bl"), "rt_b_cons"],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("cbnz"), 0, ".Lret"],
            vec![sym("lbl"), ".Lm"],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("lbl"), ".Lret"],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    } else {
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 32],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2],
            vec![sym("movz"), 16, 7, 0],
            vec![sym("stur-x"), 16, 29, -24],
            vec![sym("cbnz"), 1, ".Lm"],
            vec![sym("mov-rr"), 1, 0],
            vec![sym("bl"), "rt_b_cons"],
            vec![sym("cbnz"), 0, ".Lret"],
            vec![sym("lbl"), ".Lm"],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("lbl"), ".Lret"],
            vec![sym("ldur-x"), 19, 29, -16],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ]
    };
    let me = (if al_truthy(&(clob_p)) { 13 } else { 12 });
    let ee = (if al_truthy(&(clob_p)) { 20 } else { 19 });
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-r1074-tj",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("c"), sym("b1")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("c"), sym("b1")]],
                    vec![sym("br"), sym("c"), sym("bm"), sym("b1")]
                ],
                vec![
                    sym("block"),
                    sym("b1"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("="), vec![sym("rb"), sym("i64")], vec![sym("l.val.bits"), sym("r")]],
                    vec![sym("="), vec![sym("rz"), sym("b1")], vec![sym("l.eq"), sym("rb"), vec![sym("i"), 0]]],
                    vec![sym("br"), sym("rz"), sym("bm"), sym("bret")]
                ],
                vec![sym("block"), sym("bret"), None, vec![sym("ret"), sym("r")]],
                vec![
                    sym("block"),
                    sym("bm"),
                    None,
                    vec![sym("="), vec![sym("z"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                    vec![sym("ret"), sym("z")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                32,
                true,
                body,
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
                            vec![0, 0, sym("main"), 8, 9],
                            vec![1, 0, sym("main"), 9, me],
                            vec![1, 1, sym("main"), me, me],
                            vec![1, 2, sym("main"), me, me],
                            vec![1, 3, sym("main"), me, me],
                            vec![3, 0, sym("main"), me, al_wrap((me + 2))],
                            vec![3, 1, sym("main"), al_wrap((me + 2)), ee],
                            vec![2, 0, sym("main"), ee, ee]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["c", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["r", vec![vec![sym("main"), 10, 0]], "x0"],
                            vec!["rb", vec![vec![sym("main"), -1, 0]], "=r"],
                            vec!["z", vec![vec![sym("main"), al_wrap((me + 1)), 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![10, vec![sym("air"), 1, 0, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("b1")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![sym("layout"), vec![0, sym("val"), sym("gpr"), 0], vec![1, sym("b1"), sym("gpr"), 1]],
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

/// Build an A-CSP negative twin of `xav-a64-csp-r1074-const-ren-dump`: when `x` is a `val` (not `i64`) saved in raw
/// slot `[x29-32]` across `bl rt_b_cons`, reading `x1` after the safepoint MUST still be rejected as stale.
// local
fn xav_a64_csp_r1074_const_val_neg(fname: String) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-r1074-cvaln",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("a"), sym("val")], vec![sym("x"), sym("val")]],
                    vec![sym("="), vec![sym("xb"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                    vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.eq"), sym("xb"), vec![sym("i"), 7]]],
                    vec![sym("br"), sym("c"), sym("b1"), sym("b2")]
                ],
                vec![
                    sym("block"),
                    sym("b1"),
                    None,
                    vec![sym("="), vec![sym("k"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                    vec![sym("jump"), sym("j1"), sym("k")]
                ],
                vec![sym("block"), sym("b2"), None, vec![sym("jump"), sym("j1"), sym("a")]],
                vec![
                    sym("block"),
                    sym("j1"),
                    vec![vec![sym("mr"), sym("val")]],
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("x")]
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
                    vec![sym("cmp-i"), 1, 7],
                    vec![sym("bcond"), "eq", ".Lb1"],
                    vec![sym("mov-rr"), 5, 0],
                    vec![sym("b"), ".Lj1"],
                    vec![sym("lbl"), ".Lb1"],
                    vec![sym("movz"), 5, 7, 0],
                    vec![sym("lbl"), ".Lj1"],
                    vec![sym("stur-x"), 1, 29, -32],
                    vec![sym("stur-x"), 5, 29, -24],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("ldur-x"), 1, 29, -32],
                    vec![sym("ldur-x"), 5, 29, -24],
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
                            vec![0, 0, sym("main"), 8, 8],
                            vec![0, 1, sym("main"), 8, 8],
                            vec![0, 2, sym("main"), 8, 10],
                            vec![2, 0, sym("main"), 10, 12],
                            vec![1, 0, sym("main"), 12, 14],
                            vec![1, 1, sym("main"), 14, 14],
                            vec![3, 0, sym("main"), 14, 23],
                            vec![3, 1, sym("main"), 23, 28]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["xb", vec![vec![sym("main"), -1, 0]], "=x"],
                            vec!["mr", vec![vec![sym("main"), -2, 0]], "x5"],
                            vec!["k", vec![vec![sym("main"), 13, 0]], "x5"],
                            vec!["r", vec![vec![sym("main"), 18, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![18, vec![sym("air"), 3, 0, sym("main")], 1]],
                        vec![sym("site"), 18, vec![sym("plan"), vec!["x1", sym("raw"), -32], vec!["x5", sym("val"), -24]]]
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

/// Build an A-CSP dump exercising direct constant `(l.load (type val) fv (i off))` on a 4-element all-fixnum vector,
/// keeping `ev` live as a `val` in raw slot `-32` across a cold safepoint (legal only when `l.load` proves `ev` is `tag0`).
// local
fn xav_a64_csp_fixvec_ld_dump(fname: String, off: i64) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-fixvec-ld",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![sym("data"), sym("vec_fv"), sym("vec"), vec![1, 2, 3, 4]],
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
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("ev"), sym("val")],
                        vec![sym("l.load"), vec![sym("type"), sym("val")], sym("fv"), vec![sym("i"), off]]
                    ],
                    vec![sym("jump"), sym("bcold")]
                ],
                vec![
                    sym("block"),
                    sym("bcold"),
                    None,
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("ev")]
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
                    vec![sym("mov-rr"), 19, 0],
                    vec![sym("adr-ldr-x"), 2, "xq_fv"],
                    vec![sym("ldur-x"), 0, 2, off],
                    vec![sym("stur-x"), 0, 29, -32],
                    vec![sym("mov-rr"), 0, 19],
                    vec![sym("mov-rr"), 1, 19],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("ldur-x"), 0, 29, -32],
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
                            vec![0, 0, sym("main"), 8, 10],
                            vec![0, 1, sym("main"), 10, 11],
                            vec![0, 2, sym("main"), 11, 11],
                            vec![1, 0, sym("main"), 11, 15],
                            vec![1, 1, sym("main"), 15, 20]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["fv", vec![vec![sym("main"), 9, 0]], "x2"],
                            vec!["ev", vec![vec![sym("main"), 10, 0]], "x0"],
                            vec!["r", vec![vec![sym("main"), 14, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![14, vec![sym("air"), 1, 0, sym("main")], 1]],
                        vec![sym("site"), 14, vec![sym("plan"), vec!["x0", sym("raw"), -32]]]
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
    ]
}

/// Build a 20-block backward AIR chain (`entry -> c19 -> ... -> c0` ending in `l.store`) exhausting the 16-sweep fixvec budget.
// local
fn xav_a64_csp_fv_chain20_blks(k: i64, acc: Vec<Val>) -> Vec<Val> {
    if (k < 0) {
        acc
    } else {
        let nm = string_to_symbol(concat("c", k.to_string()));
        let pn = string_to_symbol(concat("p", k.to_string()));
        xav_a64_csp_fv_chain20_blks(al_wrap((k - 1)), cons(
            if (k == 0) {
                vec![
                    sym("block"),
                    nm,
                    vec![vec![pn, sym("val")]],
                    vec![sym("l.store"), vec![sym("type"), sym("val")], pn, vec![sym("i"), 11], sym("a")],
                    vec![sym("ret"), sym("a")]
                ]
            } else {
                vec![
                    sym("block"),
                    nm,
                    vec![vec![pn, sym("val")]],
                    vec![sym("jump"), string_to_symbol(concat("c", (al_wrap((k - 1))).to_string())), pn]
                ]
            },
            acc
        ))
    }
}

/// Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` (FPR v16..v31, sp-reload, ret-escape pins).
// local
fn xav_a64_csp_fv_extras_c(mode: Symbol) -> (Vec<Val>, Vec<Val>) {
    if al_eq(mode, sym("mir-v16-bl-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_v16_1"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), sym("fv_v16_2")], sym("x")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ],
            vec![
                sym("func"),
                sym("fv_v16_2"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("entry"), vec![vec![sym("x"), sym("val")]], vec![sym("ret"), sym("x")]]
            ]
        ], vec![
            vec![
                "xfn_fv_v16_1",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_v16_1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-ldr-x"), 16, "xq_fv"],
                    vec![sym("fmov-dx"), 16, 16],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("bl"), "xfn_fv_v16_2"],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_v16_1"],
                            vec![0, 0, sym("main"), 3, 4],
                            vec![0, 1, sym("main"), 4, 7],
                            vec![0, 2, sym("main"), 7, 10]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 3, 0]], "x16"],
                            vec!["r", vec![vec![sym("main"), 6, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![6, vec![sym("air"), 0, 1, sym("main")], 0]]
                    ],
                    vec![sym("air-fn"), "fv_v16_1"],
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
            ],
            vec![
                "xfn_fv_v16_2",
                0,
                0,
                None,
                vec![
                    vec![sym("lbl"), "xfn_fv_v16_2"],
                    vec![sym("fmov-xd"), 16, 16],
                    vec![sym("stur-x"), 0, 16, 11],
                    vec![sym("movz"), 0, 7, 0],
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
                        vec![sym("imap"), vec![sym("fn"), "fv_v16_2"], vec![0, 0, sym("main"), 1, 5]],
                        vec![sym("def"), vec!["x", vec![vec![sym("main"), -2, 0]], "x0"]],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_v16_2"],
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
        ])
    } else if al_eq(mode, sym("mir-v20-tailb-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_v20_1"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("tailcall"), vec![sym("sym"), sym("fv_v20_2")], sym("x")]
                ]
            ],
            vec![
                sym("func"),
                sym("fv_v20_2"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("entry"), vec![vec![sym("x"), sym("val")]], vec![sym("ret"), sym("x")]]
            ]
        ], vec![
            vec![
                "xfn_fv_v20_1",
                0,
                0,
                None,
                vec![
                    vec![sym("lbl"), "xfn_fv_v20_1"],
                    vec![sym("adr-ldr-x"), 16, "xq_fv"],
                    vec![sym("fmov-dx"), 20, 16],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("b"), "xfn_fv_v20_2"]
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
                            vec![sym("fn"), "fv_v20_1"],
                            vec![0, 0, sym("main"), 1, 2],
                            vec![0, 1, sym("main"), 2, 5]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 1, 0]], "x16"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_v20_1"],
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
            ],
            vec![
                "xfn_fv_v20_2",
                0,
                0,
                None,
                vec![
                    vec![sym("lbl"), "xfn_fv_v20_2"],
                    vec![sym("fmov-xd"), 16, 20],
                    vec![sym("stur-x"), 0, 16, 11],
                    vec![sym("movz"), 0, 7, 0],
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
                        vec![sym("imap"), vec![sym("fn"), "fv_v20_2"], vec![0, 0, sym("main"), 1, 5]],
                        vec![sym("def"), vec!["x", vec![vec![sym("main"), -2, 0]], "x0"]],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_v20_2"],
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
        ])
    } else if al_eq(mode, sym("mir-postcall-sp-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_sp_post1"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r0"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), sym("fv_sp_nop")], sym("x")]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("r0"), sym("r0")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ],
            vec![
                sym("func"),
                sym("fv_sp_nop"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("entry"), vec![vec![sym("x"), sym("val")]], vec![sym("ret"), sym("x")]]
            ]
        ], vec![
            vec![
                "xfn_fv_sp_post1",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_sp_post1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("adr-ldr-x"), 16, "xq_fv"],
                    vec![sym("stur-x"), 16, 29, -32],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("bl"), "xfn_fv_sp_nop"],
                    vec![sym("ldur-x"), 0, 31, 0],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_sp_post1"],
                            vec![0, 0, sym("main"), 4, 5],
                            vec![0, 1, sym("main"), 5, 8],
                            vec![0, 2, sym("main"), 8, 11],
                            vec![0, 3, sym("main"), 11, 14]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 4, 0]], "x16"],
                            vec!["r0", vec![vec![sym("main"), 7, 0]], "x0"],
                            vec!["r", vec![vec![sym("main"), 10, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![
                            sym("calls"),
                            vec![7, vec![sym("air"), 0, 1, sym("main")], 0],
                            vec![10, vec![sym("air"), 0, 2, sym("main")], 1]
                        ]
                    ],
                    vec![sym("air-fn"), "fv_sp_post1"],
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
            ],
            vec![
                "xfn_fv_sp_nop",
                0,
                0,
                None,
                vec![vec![sym("lbl"), "xfn_fv_sp_nop"], vec![sym("ret")]],
                None,
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        0,
                        -1,
                        vec![sym("imap"), vec![sym("fn"), "fv_sp_nop"], vec![0, 0, sym("main"), 1, 2]],
                        vec![sym("def"), vec!["x", vec![vec![sym("main"), -2, 0]], "x0"]],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_sp_nop"],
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
        ])
    } else if al_eq(mode, sym("mir-ret-escape")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_ret_g"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("ret"), sym("x")]
                ]
            ],
            vec![
                sym("func"),
                sym("fv_ret_c"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), sym("fv_ret_g")], sym("x")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_ret_g",
                0,
                0,
                None,
                vec![vec![sym("lbl"), "xfn_fv_ret_g"], vec![sym("adr-ldr-x"), 0, "xq_fv"], vec![sym("ret")]],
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
                            vec![sym("fn"), "fv_ret_g"],
                            vec![0, 0, sym("main"), 1, 2],
                            vec![0, 1, sym("main"), 2, 3]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 1, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_ret_g"],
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
            ],
            vec![
                "xfn_fv_ret_c",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_ret_c"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("bl"), "xfn_fv_ret_g"],
                    vec![sym("stur-x"), 0, 0, 11],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_ret_c"],
                            vec![0, 0, sym("main"), 3, 4],
                            vec![0, 1, sym("main"), 4, 8]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["r", vec![vec![sym("main"), 3, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![3, vec![sym("air"), 0, 0, sym("main")], 0]]
                    ],
                    vec![sym("air-fn"), "fv_ret_c"],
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
        ])
    } else {
        (None, None)
    }
}

/// Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` (HIGH-1 & MED-1 pins).
// local
fn xav_a64_csp_fv_extras_b(mode: Symbol) -> (Vec<Val>, Vec<Val>) {
    if al_eq(mode, sym("mir-nonx29-store")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_nonx29"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("ret"), sym("x")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_nonx29",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_nonx29"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-ldr-x"), 16, "xq_fv"],
                    vec![sym("stur-x"), 16, 0, 11],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_nonx29"],
                            vec![0, 0, sym("main"), 3, 4],
                            vec![0, 1, sym("main"), 4, 8]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 3, 0]], "x16"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_nonx29"],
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
        ])
    } else if al_eq(mode, sym("mir-cs-x19-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_cs1"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), sym("fv_cs2")], sym("x")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ],
            vec![
                sym("func"),
                sym("fv_cs2"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("entry"), vec![vec![sym("x"), sym("val")]], vec![sym("ret"), sym("x")]]
            ]
        ], vec![
            vec![
                "xfn_fv_cs1",
                2,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_cs1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    vec![sym("adr-ldr-x"), 19, "xq_fv"],
                    vec![sym("bl"), "xfn_fv_cs2"],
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
                            vec![sym("fn"), "fv_cs1"],
                            vec![0, 0, sym("main"), 8, 9],
                            vec![0, 1, sym("main"), 9, 10],
                            vec![0, 2, sym("main"), 10, 14]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 8, 0]], "x19"],
                            vec!["r", vec![vec![sym("main"), 9, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![9, vec![sym("air"), 0, 1, sym("main")], 0]]
                    ],
                    vec![sym("air-fn"), "fv_cs1"],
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
            ],
            vec![
                "xfn_fv_cs2",
                0,
                0,
                None,
                vec![
                    vec![sym("lbl"), "xfn_fv_cs2"],
                    vec![sym("stur-x"), 0, 19, 11],
                    vec![sym("movz"), 0, 7, 0],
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
                        vec![sym("imap"), vec![sym("fn"), "fv_cs2"], vec![0, 0, sym("main"), 1, 4]],
                        vec![sym("def"), vec!["x", vec![vec![sym("main"), -2, 0]], "x0"]],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_cs2"],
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
        ])
    } else if al_eq(mode, sym("mir-cs-v8-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_v8_1"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call"), vec![sym("sym"), sym("fv_v8_2")], sym("x")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ],
            vec![
                sym("func"),
                sym("fv_v8_2"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![sym("block"), sym("entry"), vec![vec![sym("x"), sym("val")]], vec![sym("ret"), sym("x")]]
            ]
        ], vec![
            vec![
                "xfn_fv_v8_1",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_v8_1"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("stur-d"), 8, 29, -16],
                    vec![sym("adr-ldr-x"), 16, "xq_fv"],
                    vec![sym("fmov-dx"), 8, 16],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("bl"), "xfn_fv_v8_2"],
                    vec![sym("ldur-d"), 8, 29, -16],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_v8_1"],
                            vec![0, 0, sym("main"), 5, 6],
                            vec![0, 1, sym("main"), 6, 9],
                            vec![0, 2, sym("main"), 9, 13]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 5, 0]], "x16"],
                            vec!["r", vec![vec![sym("main"), 8, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![8, vec![sym("air"), 0, 1, sym("main")], 0]]
                    ],
                    vec![sym("air-fn"), "fv_v8_1"],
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
            ],
            vec![
                "xfn_fv_v8_2",
                0,
                0,
                None,
                vec![
                    vec![sym("lbl"), "xfn_fv_v8_2"],
                    vec![sym("fmov-xd"), 16, 8],
                    vec![sym("stur-x"), 0, 16, 11],
                    vec![sym("movz"), 0, 7, 0],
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
                        vec![sym("imap"), vec![sym("fn"), "fv_v8_2"], vec![0, 0, sym("main"), 1, 5]],
                        vec![sym("def"), vec!["x", vec![vec![sym("main"), -2, 0]], "x0"]],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_v8_2"],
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
        ])
    } else if al_eq(mode, sym("mir-fp-src-taint")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_fpsrc"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("ret"), sym("x")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_fpsrc",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_fpsrc"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-ldr-x"), 2, "xq_fv"],
                    vec![sym("fmov-dx"), 0, 2],
                    vec![sym("movz"), 2, 7, 0],
                    vec![sym("fmov-xd"), 6, 0],
                    vec![sym("fmov-dx"), 0, 2],
                    vec![sym("stur-x"), 6, 0, 11],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_fpsrc"],
                            vec![0, 0, sym("main"), 3, 4],
                            vec![0, 1, sym("main"), 4, 12]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 3, 0]], "x2"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_fpsrc"],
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
        ])
    } else if al_eq(mode, sym("mir-x29-hi-pos")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_x29hi"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("ret"), sym("x")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_x29hi",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_x29hi"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("adr-ldr-x"), 16, "xq_fv"],
                    vec![sym("stp-off"), 16, 16, 29, -1],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_x29hi"],
                            vec![0, 0, sym("main"), 4, 5],
                            vec![0, 1, sym("main"), 5, 9]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 4, 0]], "x16"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_x29hi"],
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
        ])
    } else if al_eq(mode, sym("air-chain20")) {
        (vec![
            append(
                vec![
                    sym("func"),
                    sym("fv_chain20"),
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
                            vec![sym("fv"), sym("val")],
                            vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                            vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                        ],
                        vec![sym("jump"), sym("c19"), sym("fv")]
                    ]
                ],
                xav_a64_csp_fv_chain20_blks(19, None)
            )
        ], None)
    } else {
        xav_a64_csp_fv_extras_c(mode)
    }
}

/// Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` under `mode`.
// local
fn xav_a64_csp_fv_extras(mode: Symbol) -> (Vec<Val>, Vec<Val>) {
    if al_eq(mode, sym("ok-dead-get")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_dead_get"),
                None,
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    None,
                    vec![
                        sym("="),
                        vec![sym("v0"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("ret"), sym("v0")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_dget",
                0,
                0,
                None,
                vec![vec![sym("lbl"), "xfn_fv_dget"], vec![sym("adr-ldr-x"), 0, "xq_fv"], vec![sym("ret")]],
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
                            vec![sym("fn"), "fv_dead_get"],
                            vec![0, 0, sym("main"), 1, 2],
                            vec![0, 1, sym("main"), 2, 3]
                        ],
                        vec![sym("def"), vec!["v0", vec![vec![sym("main"), 1, 0]], "x0"]],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_dead_get"],
                    vec![
                        sym("tier2-v1"),
                        vec![sym("sig"), vec![sym("params")], vec![sym("rets"), sym("val")], sym("legacy")],
                        vec![sym("layout")],
                        0,
                        0,
                        vec![sym("entry-copy"), 0, 0],
                        vec![sym("calls")]
                    ]
                ]
            ]
        ])
    } else if al_eq(mode, sym("mir-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_leaker"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_leak",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_leak"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-ldr-x"), 0, "xq_fv"],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_leaker"],
                            vec![0, 0, sym("main"), 3, 4],
                            vec![0, 1, sym("main"), 4, 6],
                            vec![0, 2, sym("main"), 6, 9]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 3, 0]], "x0"],
                            vec!["r", vec![vec![sym("main"), 5, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![5, vec![sym("air"), 0, 1, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), "fv_leaker"],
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
        ])
    } else if al_eq(mode, sym("mir-sturd-sp-leak")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_spleak"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![sym("ret"), sym("x")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_spleak",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_spleak"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 16],
                    vec![sym("adr-ldr-x"), 2, "xq_fv"],
                    vec![sym("fmov-dx"), 0, 2],
                    vec![sym("stur-d"), 0, 31, 0],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("fmov-dx"), 0, 0],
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
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_spleak"],
                            vec![0, 0, sym("main"), 4, 5],
                            vec![0, 1, sym("main"), 5, 12]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 4, 0]], "x2"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls")]
                    ],
                    vec![sym("air-fn"), "fv_spleak"],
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
        ])
    } else if al_eq(mode, sym("mir-jtbl-leak2")) {
        (vec![
            vec![
                sym("func"),
                sym("fv_jtleak"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![vec![sym("x"), sym("val")]],
                    vec![
                        sym("="),
                        vec![sym("fv"), sym("val")],
                        vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                        vec![sym("facts"), vec![sym("kind"), sym("vec")]]
                    ],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ], vec![
            vec![
                "xfn_fv_jtleak",
                0,
                32,
                true,
                vec![
                    vec![sym("lbl"), "xfn_fv_jtleak"],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("adr-ldr-x"), 2, "xq_fv"],
                    vec![sym("and-bm"), 6, 0, 0, 0],
                    vec![sym("adr-lbl"), 7, "xjtbl_fvl"],
                    vec![sym("ldr-rx"), 7, 7, 6, 1],
                    vec![sym("br"), 7],
                    vec![sym("lbl"), ".Ljl0"],
                    vec![sym("movz"), 0, 7, 0],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")],
                    vec![sym("lbl"), ".Ljl1"],
                    vec![sym("mov-rr"), 0, 2],
                    vec![sym("mov-rr"), 1, 2],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("mov-rr"), 31, 29],
                    vec![sym("ldp-post"), 29, 30, 31, 2],
                    vec![sym("ret")]
                ],
                vec![vec!["xjtbl_fvl", ".Ljl0", ".Ljl1"]],
                vec![
                    sym("ev"),
                    1,
                    vec![
                        sym("csp-v1"),
                        0,
                        -1,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), "fv_jtleak"],
                            vec![0, 0, sym("main"), 3, 4],
                            vec![0, 1, sym("main"), 4, 17],
                            vec![0, 2, sym("main"), 17, 20]
                        ],
                        vec![
                            sym("def"),
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["fv", vec![vec![sym("main"), 3, 0]], "x2"],
                            vec!["r", vec![vec![sym("main"), 16, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![16, vec![sym("air"), 0, 1, sym("main")], 1]]
                    ],
                    vec![sym("air-fn"), "fv_jtleak"],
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
        ])
    } else {
        xav_a64_csp_fv_extras_b(mode)
    }
}

/// Return the entry-block AIR body of `xav-a64-csp-fixvec-dump` for `mode`.
// local
fn xav_a64_csp_fv_entry_body(mode: Symbol) -> Vec<Val> {
    if al_eq(mode, sym("ok-sc8")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.add"), sym("k"), vec![sym("i"), 0]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i0"), sym("ln")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    } else if al_eq(mode, sym("air-lstore")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("l.store"), vec![sym("type"), sym("val")], sym("fv"), vec![sym("i"), 11], sym("a")],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 8]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    } else if al_eq(mode, sym("air-escape")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![
                sym("="),
                vec![sym("esc"), sym("val")],
                vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("fv"), sym("a")]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 8]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    } else if al_eq(mode, sym("diff-vec")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![
                sym("="),
                vec![sym("fv2"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv2")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 8]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv2"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    } else if al_eq(mode, sym("nonfix-idx")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.add"), sym("k"), vec![sym("i"), 1]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 8]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    } else if al_eq(mode, sym("unalign-x")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 4]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    } else if al_eq(mode, sym("two-pred")) {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 8]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("b2")]
        ]
    } else {
        vec![
            vec![
                sym("="),
                vec![sym("fv"), sym("val")],
                vec![sym("h.const"), vec![sym("data"), sym("vec_fv")]],
                vec![sym("facts"), vec![sym("kind"), sym("vec")]]
            ],
            vec![sym("="), vec![sym("i0"), sym("i64")], vec![sym("l.shl"), sym("k"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("i1"), sym("i64")], vec![sym("l.add"), sym("i0"), vec![sym("i"), 8]]],
            vec![
                sym("="),
                vec![sym("ln"), sym("i64")],
                vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("fv"), vec![sym("i"), 3]]
            ],
            vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.shl"), sym("ln"), vec![sym("i"), 3]]],
            vec![sym("="), vec![sym("c"), sym("b1")], vec![sym("l.ult"), sym("i1"), sym("lb")]],
            vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]
        ]
    }
}

/// Build an A-CSP dump exercising an immutable `(data fv vec ...)` diamond (`l.ult`-guarded `l.loadx` + cold
/// `rt_b_vec_ref` joined into `(v val (fix))`, unboxed via `l.val.bits` and spilled raw across a cold safepoint).
// local
fn xav_a64_csp_fixvec_dump(fname: String, mode: Symbol) -> Vec<Val> {
    let (extra_air, extra_mir) = xav_a64_csp_fv_extras(mode);
    let dv = (if al_eq(mode, sym("mix")) { vec![1, "heap", 3, 4] } else { vec![1, 2, 3, 4] });
    let lo = (if al_eq(mode, sym("bad-off")) { 27 } else { (if al_eq(mode, sym("ok-sc8")) { 11 } else { (if al_eq(mode, sym("unalign-x")) { 15 } else { 19 }) }) });
    let sc = (if al_eq(mode, sym("ok-sc8")) { 8 } else { 1 });
    let datas = (if al_eq(mode, sym("dup-data")) { vec![
        vec![sym("data"), sym("vec_fv"), sym("string"), "evil"],
        vec![sym("data"), sym("vec_fv"), sym("vec"), dv]
    ] } else { (if al_eq(mode, sym("diff-vec")) { vec![
        vec![sym("data"), sym("vec_fv"), sym("vec"), dv],
        vec![sym("data"), sym("vec_fv2"), sym("vec"), vec![1, 2, 3, 4, 5, 6]]
    ] } else { vec![vec![sym("data"), sym("vec_fv"), sym("vec"), dv]] }) });
    let mid_blks = if al_eq(mode, sym("two-pred")) {
        vec![vec![sym("block"), sym("b2"), None, vec![sym("br"), sym("c"), sym("bfast"), sym("bcold")]]]
    } else {
        None
    };
    let air_fn = append(
        vec![
            sym("func"),
            string_to_symbol(fname),
            vec![vec![sym("a"), sym("val")], vec![sym("k"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs")],
            append(
                vec![sym("block"), sym("entry"), vec![vec![sym("a"), sym("val")], vec![sym("k"), sym("i64")]]],
                xav_a64_csp_fv_entry_body(mode)
            )
        ],
        mid_blks,
        vec![
            vec![
                sym("block"),
                sym("bfast"),
                None,
                vec![
                    sym("="),
                    vec![sym("e0"), sym("val")],
                    vec![
                        sym("l.loadx"),
                        vec![sym("type"), sym("val")],
                        sym("fv"),
                        sym("i0"),
                        vec![sym("i"), sc],
                        vec![sym("i"), lo]
                    ]
                ],
                vec![sym("jump"), sym("mrg"), sym("e0")]
            ],
            vec![
                sym("block"),
                sym("bcold"),
                None,
                vec![sym("attrs"), sym("cold")],
                vec![
                    sym("="),
                    vec![sym("kf"), sym("val")],
                    vec![sym("l.fix.word"), sym("i1")],
                    vec![sym("attr"), sym("tag0"), true]
                ],
                vec![
                    sym("="),
                    vec![sym("e1"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_vec_ref")], sym("fv"), sym("kf")]
                ],
                vec![sym("jump"), sym("mrg"), sym("e1")]
            ],
            vec![
                sym("block"),
                sym("mrg"),
                vec![vec![sym("ev"), sym("val"), vec![sym("fix")]]],
                vec![sym("attrs"), sym("cold")],
                vec![sym("="), vec![sym("eb"), sym("i64")], vec![sym("l.val.bits"), sym("ev")]],
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                ],
                vec![sym("="), vec![sym("sh"), sym("i64")], vec![sym("l.shl"), sym("eb"), vec![sym("i"), 3]]],
                vec![
                    sym("="),
                    vec![sym("res"), sym("val")],
                    vec![sym("l.fix.word"), sym("sh")],
                    vec![sym("attr"), sym("tag0"), true]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ]
    );
    let mir_pre = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 48],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("adr-ldr-x"), 2, "xq_fv"]
    ];
    let mir_mid = (if al_eq(mode, sym("mir-sturx")) { vec![
        vec![sym("stur-x"), 19, 2, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-fmov-sturx")) { vec![
        vec![sym("fmov-dx"), 0, 2],
        vec![sym("fmov-xd"), 6, 0],
        vec![sym("stur-x"), 19, 6, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-ubfm")) { vec![
        vec![sym("ubfm"), 6, 2, 0, 63],
        vec![sym("stur-x"), 19, 6, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-eorbm")) { vec![
        vec![sym("eor-bm"), 6, 2, 0, 0],
        vec![sym("eor-bm"), 6, 6, 0, 0],
        vec![sym("stur-x"), 19, 6, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-mul")) { vec![
        vec![sym("movz"), 7, 1, 0],
        vec![sym("mul"), 6, 2, 7],
        vec![sym("stur-x"), 19, 6, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-vumovs")) { vec![
        vec![sym("fmov-dx"), 0, 2],
        vec![sym("v-umov-s"), 6, 0, 0],
        vec![sym("stur-x"), 19, 6, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-sturd-sp")) { vec![
        vec![sym("fmov-dx"), 0, 2],
        vec![sym("stur-d"), 0, 31, 0],
        vec![sym("ldur-x"), 6, 31, 0],
        vec![sym("stur-x"), 19, 6, 11],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("mir-jtbl-slot2")) { vec![
        vec![sym("and-bm"), 6, 1, 0, 0],
        vec![sym("adr-lbl"), 7, "xjtbl_fv"],
        vec![sym("ldr-rx"), 7, 7, 6, 1],
        vec![sym("br"), 7],
        vec![sym("lbl"), ".Ljt0"],
        vec![sym("b"), ".Ljt_ok"],
        vec![sym("lbl"), ".Ljt1"],
        vec![sym("stur-x"), 19, 2, 11],
        vec![sym("lbl"), ".Ljt_ok"],
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { (if al_eq(mode, sym("ok-sc8")) { vec![
        vec![sym("mov-rr"), 4, 1],
        vec![sym("ubfm"), 3, 1, 61, 60],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r"), 4, 5],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] } else { vec![
        vec![sym("ubfm"), 4, 1, 61, 60],
        vec![sym("add-i"), 3, 4, 8],
        vec![sym("ldur-x"), 5, 2, 3],
        vec![sym("cmp-r-lsl"), 3, 5, 3],
        vec![sym("bcond"), "cs", ".Lcold"]
    ] }) }) }) }) }) }) }) }) });
    let jtbls = if al_eq(mode, sym("mir-jtbl-slot2")) {
        vec![vec!["xjtbl_fv", ".Ljt0", ".Ljt1"]]
    } else {
        None
    };
    let mir_post = vec![
        vec![sym("add-i"), 16, 2, lo],
        vec![sym("ldr-rx"), 0, 16, 4, (if al_eq(mode, sym("ok-sc8")) { 1 } else { 0 })],
        vec![sym("b"), ".Lmrg"],
        vec![sym("lbl"), ".Lcold"],
        vec![sym("mov-rr"), 0, 2],
        vec![sym("mov-rr"), 1, 3],
        vec![sym("bl"), "rt_b_vec_ref"],
        vec![sym("lbl"), ".Lmrg"],
        vec![sym("stur-x"), 0, 29, -32],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("mov-rr"), 1, 19],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldur-x"), 0, 29, -32],
        vec![sym("ubfm"), 0, 0, 61, 60],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let insts = append(mir_pre, append(mir_mid, mir_post));
    let d = al_wrap((xav_list_len(mir_mid) - 5));
    let c1 = al_wrap((21 + d));
    let c2 = al_wrap((26 + d));
    let eb_i = (if (al_eq(mode, sym("air-lstore")) ||
        al_eq(mode, sym("air-escape")) ||
        al_eq(mode, sym("diff-vec"))) { 1 } else { 0 });
    let b0 = (if al_eq(mode, sym("two-pred")) { 2 } else { 1 });
    let im = if al_eq(mode, sym("ok-sc8")) {
        vec![
            sym("imap"),
            vec![sym("fn"), fname],
            vec![0, 0, sym("main"), 8, 10],
            vec![0, 1, sym("main"), 10, 11],
            vec![0, 2, sym("main"), 11, 12],
            vec![0, 3, sym("main"), 12, 13],
            vec![0, 4, sym("main"), 13, 14],
            vec![0, 5, sym("main"), 14, 15],
            vec![1, 0, sym("main"), 15, 17],
            vec![1, 1, sym("main"), 17, 18],
            vec![2, 0, sym("main"), 18, 19],
            vec![2, 1, sym("main"), 19, 22],
            vec![2, 2, sym("main"), 22, 22],
            vec![3, 0, sym("main"), 22, 23],
            vec![3, 1, sym("main"), 23, 28],
            vec![3, 2, sym("main"), 28, 29],
            vec![3, 3, sym("main"), 29, 29],
            vec![3, 4, sym("main"), 29, 33]
        ]
    } else {
        append(
            vec![sym("imap"), vec![sym("fn"), fname], vec![0, 0, sym("main"), 8, al_wrap((10 + d))]],
            if (eb_i == 1) {
                vec![vec![0, 1, sym("main"), al_wrap((10 + d)), al_wrap((10 + d))]]
            } else {
                None
            },
            vec![
                vec![0, al_wrap((1 + eb_i)), sym("main"), al_wrap((10 + d)), al_wrap((11 + d))],
                vec![0, al_wrap((2 + eb_i)), sym("main"), al_wrap((11 + d)), al_wrap((12 + d))],
                vec![0, al_wrap((3 + eb_i)), sym("main"), al_wrap((12 + d)), al_wrap((13 + d))],
                vec![0, al_wrap((4 + eb_i)), sym("main"), al_wrap((13 + d)), al_wrap((13 + d))],
                vec![0, al_wrap((5 + eb_i)), sym("main"), al_wrap((13 + d)), al_wrap((14 + d))],
                vec![0, al_wrap((6 + eb_i)), sym("main"), al_wrap((14 + d)), al_wrap((15 + d))]
            ],
            if al_eq(mode, sym("two-pred")) {
                vec![vec![1, 0, sym("main"), al_wrap((15 + d)), al_wrap((15 + d))]]
            } else {
                None
            },
            vec![
                vec![b0, 0, sym("main"), al_wrap((15 + d)), al_wrap((17 + d))],
                vec![b0, 1, sym("main"), al_wrap((17 + d)), al_wrap((18 + d))],
                vec![al_wrap((b0 + 1)), 0, sym("main"), al_wrap((18 + d)), al_wrap((19 + d))],
                vec![al_wrap((b0 + 1)), 1, sym("main"), al_wrap((19 + d)), al_wrap((22 + d))],
                vec![al_wrap((b0 + 1)), 2, sym("main"), al_wrap((22 + d)), al_wrap((22 + d))],
                vec![al_wrap((b0 + 2)), 0, sym("main"), al_wrap((22 + d)), al_wrap((23 + d))],
                vec![al_wrap((b0 + 2)), 1, sym("main"), al_wrap((23 + d)), al_wrap((28 + d))],
                vec![al_wrap((b0 + 2)), 2, sym("main"), al_wrap((28 + d)), al_wrap((29 + d))],
                vec![al_wrap((b0 + 2)), 3, sym("main"), al_wrap((29 + d)), al_wrap((29 + d))],
                vec![al_wrap((b0 + 2)), 4, sym("main"), al_wrap((29 + d)), al_wrap((33 + d))]
            ]
        )
    };
    let main_mir = vec![
        fname,
        2,
        48,
        true,
        insts,
        jtbls,
        vec![
            sym("ev"),
            1,
            vec![
                sym("csp-v1"),
                2,
                7,
                im,
                vec![
                    sym("def"),
                    vec!["a", vec![vec![sym("main"), -2, 0]], "x19"],
                    vec!["k", vec![vec![sym("main"), -2, 0]], "x1"],
                    vec!["fv", vec![vec![sym("main"), 9, 0]], "x2"],
                    vec!["i0", vec![vec![sym("main"), al_wrap((10 + d)), 0]], "x4"],
                    vec!["i1", vec![vec![sym("main"), al_wrap((11 + d)), 0]], "x3"],
                    vec!["ln", vec![vec![sym("main"), al_wrap((12 + d)), 0]], "x5"],
                    vec!["e0", vec![vec![sym("main"), al_wrap((16 + d)), 0]], "x0"],
                    vec!["kf", vec![vec![sym("main"), -1, 0]], "=i1"],
                    vec!["e1", vec![vec![sym("main"), c1, 0]], "x0"],
                    vec!["ev", vec![vec![sym("main"), -2, 0]], "x0"],
                    vec!["eb", vec![vec![sym("main"), -1, 0]], "=ev"],
                    vec!["r", vec![vec![sym("main"), c2, 0]], "x0"],
                    vec!["sh", vec![vec![sym("main"), al_wrap((28 + d)), 0]], "x0"],
                    vec!["res", vec![vec![sym("main"), -1, 0]], "=sh"]
                ],
                vec![sym("use")],
                vec![
                    sym("calls"),
                    vec![c1, vec![sym("air"), al_wrap((b0 + 1)), 1, sym("main")], 1],
                    vec![c2, vec![sym("air"), al_wrap((b0 + 2)), 1, sym("main")], 1]
                ],
                vec![sym("site"), c1, vec![sym("plan")]],
                vec![sym("site"), c2, vec![sym("plan"), vec!["x0", sym("raw"), -32]]]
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
    ];
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-fixvec",
        None,
        append(vec![sym("air-module"), sym("m")], append(datas, append(extra_air, vec![air_fn]))),
        if al_eq(mode, sym("mir-x29-hi-pos")) {
            cons(main_mir, extra_mir)
        } else {
            append(extra_mir, vec![main_mir])
        }
    ]
}

/// Positive A-CSP fixtures (slot-scoped constant edge-rename, empty-range `tj`-clamped watches, and immutable fixvec loads).
// local
fn xav_a64_csp_pos_r1074_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-pos-r1074-const-ren-scoped",
            None,
            xav_a64_csp_r1074_const_ren_dump("xfn_r1074crp", None)
        ],
        vec![
            "a64-csp-pos-r1074-empty-use-tj-clamp",
            None,
            xav_a64_csp_r1074_tj_clamp_dump("xfn_r1074tjp", None)
        ],
        vec!["a64-csp-pos-fixvec-diamond", None, xav_a64_csp_fixvec_dump("xfn_fvp1", sym("ok"))],
        vec!["a64-csp-pos-fixvec-loadx-sc8", None, xav_a64_csp_fixvec_dump("xfn_fvp2", sym("ok-sc8"))],
        vec![
            "a64-csp-pos-fixvec-dead-getter",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvp3", sym("ok-dead-get"))
        ],
        vec!["a64-csp-pos-fixvec-load-elem0", None, xav_a64_csp_fixvec_ld_dump("xfn_fvp4", 11)],
        vec!["a64-csp-pos-fixvec-load-elem3", None, xav_a64_csp_fixvec_ld_dump("xfn_fvp5", 35)]
    ]
}

/// Negative A-CSP fixtures (val-in-raw-slot, clobbered `tj`-clamped watch, and fixvec mutability/guard/alignment pins).
// local
fn xav_a64_csp_neg_r1074_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-r1074-const-ren-val-stale",
            None,
            xav_a64_csp_r1074_const_val_neg("xfn_r1074crn"),
            "val x live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-csp-neg-r1074-empty-use-clob-tj",
            None,
            xav_a64_csp_r1074_tj_clamp_dump("xfn_r1074tjn", true),
            "no longer held anywhere"
        ],
        vec![
            "a64-csp-neg-fixvec-mixed-data",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn1", sym("mix")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-unguarded-loadx",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn2", sym("bad-off")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-air-lstore",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn3", sym("air-lstore")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-air-escape",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn4", sym("air-escape")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-sturx",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn5", sym("mir-sturx")),
            "forbidden store through immutable static quote pointer x2"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-fmov-sturx",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn6", sym("mir-fmov-sturx")),
            "forbidden store through immutable static quote pointer x6"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-ubfm",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn16", sym("mir-ubfm")),
            "forbidden store through immutable static quote pointer x6"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-eorbm",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn17", sym("mir-eorbm")),
            "forbidden store through immutable static quote pointer x6"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-mul",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn18", sym("mir-mul")),
            "forbidden store through immutable static quote pointer x6"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-vumovs",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn19", sym("mir-vumovs")),
            "forbidden store through immutable static quote pointer x6"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-sturd-sp",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn20", sym("mir-sturd-sp")),
            "forbidden store through immutable static quote pointer x6"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-sturd-sp-leak",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn21", sym("mir-sturd-sp-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-jtbl-slot2",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn22", sym("mir-jtbl-slot2")),
            "forbidden store through immutable static quote pointer x2"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-jtbl-leak-slot2",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn23", sym("mir-jtbl-leak2")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-leak-call",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn7", sym("mir-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-dup-data",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn8", sym("dup-data")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-diff-vec-guard",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn9", sym("diff-vec")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-two-pred-guard",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn10", sym("two-pred")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-loadx-unaligned",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn11", sym("unalign-x")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-loadx-nonfix-idx",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn12", sym("nonfix-idx")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-load-oob",
            None,
            xav_a64_csp_fixvec_ld_dump("xfn_fvn13", 43),
            "val ev live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-csp-neg-fixvec-load-unaligned",
            None,
            xav_a64_csp_fixvec_ld_dump("xfn_fvn14", 15),
            "val ev live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-nonx29-store",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn24", sym("mir-nonx29-store")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-cs-x19-leak",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn25", sym("mir-cs-x19-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-cs-v8-leak",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn26", sym("mir-cs-v8-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-fp-src-taint",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn27", sym("mir-fp-src-taint")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-x29-hi-pos",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn28", sym("mir-x29-hi-pos")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-air-chain20-exhaust",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn29", sym("air-chain20")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-gc-strict-esc",
            None,
            xav_a64_r703_fxv_gc_esc_dump("xfn_fvn30"),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-v16-bl-leak",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn31", sym("mir-v16-bl-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-v20-tailb-leak",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn32", sym("mir-v20-tailb-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-postcall-sp-leak",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn33", sym("mir-postcall-sp-leak")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-fixvec-mir-ret-escape",
            None,
            xav_a64_csp_fixvec_dump("xfn_fvn34", sym("mir-ret-escape")),
            "x0 read after a safepoint left it stale"
        ],
        vec![
            "a64-csp-neg-xq-x29-sp-reload",
            None,
            xav_a64_csp_t_dump("xfn_xq_29sp", 0, vec![
                vec![sym("lbl"), "xfn_xq_29sp"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("adr-ldr-x"), 16, "xq_s"],
                vec![sym("stur-x"), 16, 29, -32],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("ldur-x"), 10, 31, 0],
                vec![sym("stur-x"), 0, 10, 11],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden store through immutable static quote pointer x10"
        ],
        vec![
            "a64-csp-neg-xq-postcall-sp-reload",
            None,
            xav_a64_csp_t_dump("xfn_xq_pcsp", 0, vec![
                vec![sym("lbl"), "xfn_xq_pcsp"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("adr-ldr-x"), 16, "xq_s"],
                vec![sym("stur-x"), 16, 29, -32],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 10, 31, 0],
                vec![sym("stur-x"), 0, 10, 11],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden store through immutable static quote pointer x10"
        ],
        vec![
            "a64-csp-neg-xq-sp-store-x29-reload",
            None,
            xav_a64_csp_t_dump("xfn_xq_sp29", 0, vec![
                vec![sym("lbl"), "xfn_xq_sp29"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("adr-ldr-x"), 16, "xq_s"],
                vec![sym("stur-x"), 16, 31, 0],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("ldur-x"), 10, 29, -32],
                vec![sym("stur-x"), 0, 10, 11],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "forbidden store through immutable static quote pointer x10"
        ],
        vec![
            "a64-csp-neg-fixvec-load-hdr",
            None,
            xav_a64_csp_fixvec_ld_dump("xfn_fvn15", 3),
            "val ev live across a cold safepoint is in no root register or GC slot"
        ]
    ]
}

/// Build an A-CSP dump testing `l.select` tag0 propagation and `f0` preservation across a loop phi merge: `w0`/`w1`/`w2`
/// are `(fix)` params (`w0` in `x19`), `brc` selects `w1`/`w2` (or an unproven heap `val` when `bad-p`), and a loop
/// back-edge passes `w0` into `mr` via `mov-rr 1 19` before a cold `rt_b_cons` safepoint.
// local
fn xav_a64_csp_tag0_sel_dump(fname: String, bad_p: bool) -> Vec<Val> {
    let w2p = if al_truthy(&(bad_p)) {
        vec![sym("w2"), sym("val")]
    } else {
        vec![sym("w2"), sym("val"), vec![sym("fix")]]
    };
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-tag0-sel",
        None,
        vec![
            sym("air-module"),
            sym("m"),
            vec![
                sym("func"),
                string_to_symbol(fname),
                vec![
                    vec![sym("w0"), sym("val"), vec![sym("fix")]],
                    vec![sym("w1"), sym("val"), vec![sym("fix")]],
                    w2p,
                    vec![sym("c"), sym("b1")]
                ],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs")],
                vec![
                    sym("block"),
                    sym("entry"),
                    vec![
                        vec![sym("w0"), sym("val"), vec![sym("fix")]],
                        vec![sym("w1"), sym("val"), vec![sym("fix")]],
                        w2p,
                        vec![sym("c"), sym("b1")]
                    ],
                    vec![sym("attrs"), sym("loop-header")],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("w0"), sym("w1")]
                    ],
                    vec![sym("br"), sym("c"), sym("b1"), sym("b2")]
                ],
                vec![sym("block"), sym("b1"), None, vec![sym("jump"), sym("mrg"), sym("w0")]],
                vec![
                    sym("block"),
                    sym("b2"),
                    None,
                    vec![sym("="), vec![sym("brc"), sym("val")], vec![sym("l.select"), sym("c"), sym("w1"), sym("w2")]],
                    vec![sym("jump"), sym("mrg"), sym("brc")]
                ],
                vec![
                    sym("block"),
                    sym("mrg"),
                    vec![vec![sym("mr"), sym("val")]],
                    vec![sym("attrs"), sym("cold")],
                    vec![
                        sym("="),
                        vec![sym("r2"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("r"), sym("mr")]
                    ],
                    vec![
                        sym("br"),
                        sym("c"),
                        sym("done"),
                        vec![sym("entry"), sym("w0"), sym("w1"), sym("w2"), sym("c")]
                    ]
                ],
                vec![sym("block"), sym("done"), None, vec![sym("ret"), sym("mr")]]
            ]
        ],
        vec![
            vec![
                fname,
                4,
                64,
                true,
                vec![
                    vec![sym("lbl"), fname],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 64],
                    vec![sym("movz"), 16, 4, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("stp-off"), 21, 20, 29, -4],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -40],
                    vec![sym("stur-x"), 23, 29, -48],
                    vec![sym("mov-rr"), 19, 0],
                    vec![sym("mov-rr"), 20, 1],
                    vec![sym("mov-rr"), 21, 2],
                    vec![sym("mov-rr"), 23, 3],
                    vec![sym("lbl"), ".Lent"],
                    vec![sym("mov-rr"), 0, 19],
                    vec![sym("mov-rr"), 1, 20],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("stur-x"), 0, 29, -40],
                    vec![sym("cbnz"), 23, ".Lb1"],
                    vec![sym("cmp-i"), 23, 0],
                    vec![sym("csel"), 1, 20, 21, "eq"],
                    vec![sym("b"), ".Lmrg"],
                    vec![sym("lbl"), ".Lb1"],
                    vec![sym("mov-rr"), 1, 19],
                    vec![sym("lbl"), ".Lmrg"],
                    vec![sym("ldur-x"), 0, 29, -40],
                    vec![sym("stur-x"), 1, 29, -56],
                    vec![sym("bl"), "rt_b_cons"],
                    vec![sym("ldur-x"), 1, 29, -56],
                    vec![sym("cbnz"), 23, ".Ldone"],
                    vec![sym("b"), ".Lent"],
                    vec![sym("lbl"), ".Ldone"],
                    vec![sym("mov-rr"), 0, 1],
                    vec![sym("ldur-x"), 23, 29, -48],
                    vec![sym("ldp-off"), 21, 20, 29, -4],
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
                        4,
                        8,
                        vec![
                            sym("imap"),
                            vec![sym("fn"), fname],
                            vec![0, 0, sym("main"), 14, 19],
                            vec![0, 1, sym("main"), 19, 20],
                            vec![2, 0, sym("main"), 20, 22],
                            vec![2, 1, sym("main"), 22, 23],
                            vec![1, 0, sym("main"), 23, 25],
                            vec![3, 0, sym("main"), 25, 30],
                            vec![3, 1, sym("main"), 30, 32],
                            vec![4, 0, sym("main"), 32, 40]
                        ],
                        vec![
                            sym("def"),
                            vec!["w0", vec![vec![sym("main"), -2, 0]], "x19"],
                            vec!["w1", vec![vec![sym("main"), -2, 0]], "x20"],
                            vec!["w2", vec![vec![sym("main"), -2, 0]], "x21"],
                            vec!["c", vec![vec![sym("main"), -2, 0]], "x23"],
                            vec!["mr", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["r", vec![vec![sym("main"), 17, 0]], "x0"],
                            vec!["brc", vec![vec![sym("main"), 21, 0]], "x1"],
                            vec!["r2", vec![vec![sym("main"), 28, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![
                            sym("calls"),
                            vec![17, vec![sym("air"), 0, 0, sym("main")], 1],
                            vec![28, vec![sym("air"), 3, 0, sym("main")], 1]
                        ],
                        vec![sym("site"), 28, vec![sym("plan"), vec!["x1", sym("raw"), -56]]]
                    ],
                    vec![sym("air-fn"), fname],
                    vec![
                        sym("tier2-v1"),
                        vec![
                            sym("sig"),
                            vec![sym("params"), sym("val"), sym("val"), sym("val"), sym("b1")],
                            vec![sym("rets"), sym("val")],
                            sym("legacy")
                        ],
                        vec![
                            sym("layout"),
                            vec![0, sym("val"), sym("gpr"), 0],
                            vec![1, sym("val"), sym("gpr"), 1],
                            vec![2, sym("val"), sym("gpr"), 2],
                            vec![3, sym("b1"), sym("gpr"), 3]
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

/// Build an A-CSP dump testing `l.shl` of a `tag0` masked `i64` by 1 stored into a GC slot (positive), vs shifting an
/// unproven raw `i64` by 1 into a GC slot (negative when `bad-p`).
// local
fn xav_a64_csp_tag0_shl_dump(fname: String, bad_p: bool) -> Vec<Val> {
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-tag0-shl",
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
                    if al_truthy(&(bad_p)) {
                        vec![sym("="), vec![sym("m"), sym("i64")], vec![sym("l.and"), sym("x"), vec![sym("i"), 2097145]]]
                    } else {
                        vec![sym("="), vec![sym("m"), sym("i64")], vec![sym("l.and"), sym("x"), vec![sym("i"), 2097144]]]
                    },
                    vec![sym("="), vec![sym("s"), sym("i64")], vec![sym("l.shl"), sym("m"), vec![sym("i"), 1]]],
                    vec![
                        sym("="),
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                32,
                true,
                vec![
                    vec![sym("lbl"), fname],
                    vec![sym("stp-pre"), 29, 30, 31, -2],
                    vec![sym("mov-rr"), 29, 31],
                    vec![sym("sub-i"), 31, 31, 32],
                    vec![sym("movz"), 16, 2, 0],
                    vec![sym("stp-off"), 19, 16, 29, -2],
                    vec![sym("movz"), 16, 7, 0],
                    vec![sym("stur-x"), 16, 29, -24],
                    if al_truthy(&(bad_p)) {
                        vec![sym("and-bm"), 2, 1, 0, 10]
                    } else {
                        vec![sym("and-bm"), 2, 1, 61, 17]
                    },
                    vec![sym("ubfm"), 2, 2, 63, 62],
                    vec![sym("stur-x"), 2, 29, -24],
                    vec![sym("mov-rr"), 1, 0],
                    vec![sym("bl"), "rt_b_cons"],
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
                            vec![0, 0, sym("main"), 8, 9],
                            vec![0, 1, sym("main"), 9, 11],
                            vec![0, 2, sym("main"), 11, 13],
                            vec![0, 3, sym("main"), 13, 17]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["x", vec![vec![sym("main"), -2, 0]], "x1"],
                            vec!["m", vec![vec![sym("main"), 8, 0]], "x2"],
                            vec!["s", vec![vec![sym("main"), 9, 0]], "x2"],
                            vec!["r", vec![vec![sym("main"), 12, 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![12, vec![sym("air"), 0, 2, sym("main")], 1]]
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

/// Positive A-CSP fixtures for `l.select`/`l.shl` tag0 propagation and `f0` preservation on loop-phi edge renames.
// local
fn xav_a64_csp_pos_tag0_cases() -> Vec<Val> {
    vec![
        vec!["a64-csp-pos-tag0-lselect-phi", None, xav_a64_csp_tag0_sel_dump("xfn_t0sel_p", None)],
        vec!["a64-csp-pos-tag0-lshl-masked", None, xav_a64_csp_tag0_shl_dump("xfn_t0shl_p", None)]
    ]
}

/// Negative A-CSP fixtures proving unproven `l.select` heap-val arms and unmasked `l.shl` raw i64s are still rejected.
// local
fn xav_a64_csp_neg_tag0_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-tag0-lselect-heap-arm",
            None,
            xav_a64_csp_tag0_sel_dump("xfn_t0sel_n", true),
            "val mr live across a cold safepoint is in no root register or GC slot"
        ],
        vec![
            "a64-csp-neg-tag0-lshl-raw-gcslot",
            None,
            xav_a64_csp_tag0_shl_dump("xfn_t0shl_n", true),
            "stores the raw i64 value s into a GC slot"
        ]
    ]
}

/// Positive A-CSP/GC fixture for legitimate 64-bit `hw = 3` tagged fixnum constants (`movz`/`movk`) in GC slots and roots.
// local
fn xav_a64_csp_pos_movw_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-pos-movw-hw3-64bit-fixnum",
            true,
            xav_a64_csp_t_dump("xfn_movw_p1", 2, vec![
                vec![sym("lbl"), "xfn_movw_p1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -24],
                vec![sym("movz"), 1, 57080, 0],
                vec![sym("movk"), 1, 39612, 1],
                vec![sym("movk"), 1, 22136, 2],
                vec![sym("movk"), 1, 4660, 3],
                vec![sym("stur-x"), 1, 29, -24],
                vec![sym("movz"), 19, 32768, 3],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ])
        ]
    ]
}

/// Negative A-CSP/GC fixtures for Wave S1 `rt_b_str_eq`: enforces arity 2 (rejects dead `x1` and frame-pointer `x0`)
/// and treats `rt_b_str_eq` fail-closed as a GC safepoint (rejects an uninitialized GC-root slot).
// local
fn xav_a64_csp_neg_str_eq_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-rt-b-str-eq-clob-x1",
            true,
            xav_a64_csp_t_dump("xfn_streq_a64n1", 3, vec![
                vec![sym("lbl"), "xfn_streq_a64n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("bl"), "rt_b_str"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("bl"), "rt_b_str_eq"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "call-clobbered dead register passed in x1 to rt_b_str_eq"
        ],
        vec![
            "a64-csp-neg-rt-b-str-eq-fp-x0",
            true,
            xav_a64_csp_t_dump("xfn_streq_a64n2", 3, vec![
                vec![sym("lbl"), "xfn_streq_a64n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stp-off"), 16, 16, 29, -4],
                vec![sym("mov-rr"), 0, 29],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_str_eq"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "frame/stack/TC pointer passed in x0 to rt_b_str_eq"
        ],
        vec![
            "a64-csp-neg-rt-b-str-eq-uninit-gc-root",
            true,
            xav_a64_csp_t_dump("xfn_streq_a64n3", 3, vec![
                vec![sym("lbl"), "xfn_streq_a64n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 48],
                vec![sym("movz"), 16, 3, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("stur-x"), 16, 29, -32],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_str_eq"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-24]"
        ]
    ]
}

/// Negative A-CSP/GC fixtures proving `hw = 3` `movz`/`movn`/`movk` never wrap at 61 bits to forge GC headers or tag-3/7 roots.
// local
fn xav_a64_csp_neg_movw_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-movz-hw3-hdr-wrap",
            true,
            xav_a64_csp_v2("xfn_movw_n1", 0, vec![
                vec![sym("lbl"), "xfn_movw_n1"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 8192, 3],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ], vec![
                sym("ev"),
                1,
                vec![
                    sym("csp-v1"),
                    0,
                    -1,
                    vec![sym("imap")],
                    vec![sym("def")],
                    vec![sym("use")],
                    vec![sym("calls"), vec![8, vec![sym("call"), "rt_b_cons"], 1]]
                ]
            ]),
            "store to the count header [x29 - 8] outside the prologue"
        ],
        vec![
            "a64-csp-neg-movk-hw3-hdr-nil-wrap",
            true,
            xav_a64_csp_v2("xfn_movw_n2", 1, vec![
                vec![sym("lbl"), "xfn_movw_n2"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("movk"), 16, 8192, 3],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("movk"), 17, 8192, 3],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ], vec![
                sym("ev"),
                1,
                vec![
                    sym("csp-v1"),
                    1,
                    9,
                    vec![sym("imap")],
                    vec![sym("def")],
                    vec![sym("use")],
                    vec![sym("calls"), vec![12, vec![sym("call"), "rt_b_cons"], 1]]
                ]
            ]),
            "differs from the prologue"
        ],
        vec![
            "a64-csp-neg-movk-hw3-neon-nil-wrap",
            true,
            xav_a64_csp_v2("xfn_movw_n3", 5, vec![
                vec![sym("lbl"), "xfn_movw_n3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 64],
                vec![sym("movz"), 16, 5, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("movk"), 16, 8192, 3],
                vec![sym("v-dup-gpr"), sym("d2"), 31, 16],
                vec![sym("stp-q-off"), 31, 31, 29, -3],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ], vec![
                sym("ev"),
                1,
                vec![
                    sym("csp-v1"),
                    5,
                    9,
                    vec![sym("imap")],
                    vec![sym("def")],
                    vec![sym("use")],
                    vec![sym("calls"), vec![10, vec![sym("call"), "rt_b_cons"], 1]]
                ]
            ]),
            "differs from the prologue"
        ],
        vec![
            "a64-r14-neg-movk-hw3-postpro-tag7",
            true,
            xav_a64_csp_t_dump("xfn_movw_n4", 1, vec![
                vec![sym("lbl"), "xfn_movw_n4"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("movk"), 1, 8192, 3],
                vec![sym("stur-x"), 1, 29, -16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-r14-neg-movk-hw3-x19-tag3",
            true,
            xav_a64_csp_t_dump("xfn_movw_n5", 1, vec![
                vec![sym("lbl"), "xfn_movw_n5"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 19, 3, 0],
                vec![sym("movk"), 19, 32768, 3],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        vec![
            "a64-r14-neg-movn-movk-hw3-tag3",
            true,
            xav_a64_csp_t_dump("xfn_movw_n6", 1, vec![
                vec![sym("lbl"), "xfn_movw_n6"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movn"), 1, 0, 0],
                vec![sym("movk"), 1, 3, 0],
                vec![sym("movk"), 1, 0, 1],
                vec![sym("movk"), 1, 0, 2],
                vec![sym("movk"), 1, 8192, 3],
                vec![sym("stur-x"), 1, 29, -16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-r14-neg-movk-hw3-csinc-nil",
            true,
            xav_a64_csp_t_dump("xfn_movw_n7", 1, vec![
                vec![sym("lbl"), "xfn_movw_n7"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 16, 6, 0],
                vec![sym("movk"), 16, 8192, 3],
                vec![sym("cmp-i"), 0, 0],
                vec![sym("csinc"), 17, 31, 16, "eq"],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-r14-neg-movk-hw3-hdr-neg-2p63",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_movw_n8",
                        1,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_movw_n8"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("sub-i"), 31, 31, 32],
                            vec![sym("movz"), 16, 1, 0],
                            vec![sym("movk"), 16, 32768, 3],
                            vec![sym("stur-x"), 16, 29, -8],
                            vec![sym("stur-x"), 31, 29, -16],
                            vec![sym("movz"), 0, 0, 0],
                            vec![sym("movz"), 1, 7, 0],
                            vec![sym("bl"), "rt_b_cons"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ],
            "R4 violation: GC-capable call rt_b_cons without counted frame header [x29-8]"
        ],
        vec![
            "a64-r14-neg-movk-hw3-postpro-tag15",
            true,
            xav_a64_csp_t_dump("xfn_movw_n9", 1, vec![
                vec![sym("lbl"), "xfn_movw_n9"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 1, 15, 0],
                vec![sym("movk"), 1, 8192, 3],
                vec![sym("stur-x"), 1, 29, -16],
                vec![sym("movz"), 0, 0, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-neg-movz-hw3-alloc-clo-arity",
            true,
            vec![
                sym("xa-air-a64-mir-dump"),
                "a64-test",
                None,
                None,
                vec![
                    vec![
                        "xfn_movw_n10",
                        0,
                        32,
                        true,
                        vec![
                            vec![sym("lbl"), "xfn_movw_n10"],
                            vec![sym("stp-pre"), 29, 30, 31, -2],
                            vec![sym("mov-rr"), 29, 31],
                            vec![sym("adr-lbl"), 0, "xfn_lam_movw10"],
                            vec![sym("movz"), 1, 1, 3],
                            vec![sym("movz"), 2, 0, 0],
                            vec![sym("movz"), 3, 7, 0],
                            vec![sym("bl"), "rt_alloc_clo"],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        "xfn_lam_movw10",
                        0,
                        32,
                        true,
                        vec![vec![sym("lbl"), "xfn_lam_movw10"], vec![sym("add-r"), 0, 0, 1], vec![sym("ret")]]
                    ]
                ]
            ],
            "declares arity <no same-block constant> in x1, but its body reads 2"
        ]
    ]
}

/// Negative AArch64 MIR and A-CSP fixtures sealing 61-bit fixnum wraparound in `tc`/`stk` pointer offsets,
/// `sub-ext` stack-frame sizing, and A-CSP `add-r-lsl`/`add-r`/`and-bm` constant folding.
// local
fn xav_a64_neg_wrap_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-neg-subext-sp-140tb",
            true,
            xav_a64_csp_t_dump("xfn_wrap_sp", 0, vec![
                vec![sym("lbl"), "xfn_wrap_sp"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("movz"), 1, 32768, 2],
                vec![sym("sub-ext"), 31, 31, 1],
                vec![sym("add-ext"), 31, 31, 1],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "unaligned or out-of-range sp ext adjustment"
        ],
        vec![
            "a64-neg-tc-add-k48-overflow",
            true,
            xav_a64_csp_t_dump("xfn_wrap_tc", 0, vec![
                vec![sym("lbl"), "xfn_wrap_tc"],
                vec![sym("mov-rr"), 0, 28],
                vec![sym("movz"), 1, 65535, 2],
                vec![sym("add-r"), 0, 0, 1],
                vec![sym("movz"), 3, 0, 0],
                vec![sym("str-x"), 3, 0, 232],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-neg-stk-sub-k48-overflow",
            true,
            xav_a64_csp_t_dump("xfn_wrap_stk", 0, vec![
                vec![sym("lbl"), "xfn_wrap_stk"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 16],
                vec![sym("mov-rr"), 0, 29],
                vec![sym("movz"), 1, 65535, 2],
                vec![sym("sub-r"), 0, 0, 1],
                vec![sym("movz"), 3, 7, 0],
                vec![sym("stur-x"), 3, 0, -16],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        vec![
            "a64-csp-neg-addrlsl-61bit-wrap-tag3",
            true,
            xav_a64_csp_t_dump("xfn_wrap_lsl3", 1, vec![
                vec![sym("lbl"), "xfn_wrap_lsl3"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 0, 3, 0],
                vec![sym("movz"), 1, 1, 2],
                vec![sym("add-r-lsl"), 16, 0, 1, 29],
                vec![sym("stur-x"), 16, 29, -16],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-csp-neg-addrlsl-61bit-wrap-nil",
            true,
            xav_a64_csp_t_dump("xfn_wrap_lsl7", 1, vec![
                vec![sym("lbl"), "xfn_wrap_lsl7"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 1, 2],
                vec![sym("add-r-lsl"), 16, 0, 1, 29],
                vec![sym("stur-x"), 16, 29, -16],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-csp-neg-addr-dbl-61bit-wrap-nil",
            true,
            xav_a64_csp_t_dump("xfn_wrap_dbl7", 1, vec![
                vec![sym("lbl"), "xfn_wrap_dbl7"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 1, 32768, 2],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-i"), 1, 1, 7],
                vec![sym("stur-x"), 1, 29, -16],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        vec![
            "a64-csp-neg-andbm-imms59-wrap-nil",
            true,
            xav_a64_csp_t_dump("xfn_wrap_bm7", 1, vec![
                vec![sym("lbl"), "xfn_wrap_bm7"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 1, 0],
                vec![sym("stur-x"), 16, 29, -8],
                vec![sym("movz"), 17, 7, 0],
                vec![sym("stur-x"), 17, 29, -16],
                vec![sym("movz"), 1, 0, 0],
                vec![sym("orr-bm"), 1, 1, 0, 59],
                vec![sym("add-i"), 1, 1, 1],
                vec![sym("add-r"), 1, 1, 1],
                vec![sym("add-i"), 1, 1, 7],
                vec![sym("stur-x"), 1, 29, -16],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ]
    ]
}

/// Build an AIR-bound `-v2` dump running `pre` before `bl rt_b_cons`, `mid` before storing `x4` into `[x29-24]`, and `post` before epilogue.
// local
fn xav_a64_csp_neon_q2_dump(fname: String, pre: Vec<Val>, mid: Vec<Val>, post: Vec<Val>) -> Vec<Val> {
    let p = xav_list_len(pre);
    let pro = vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 64],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24]
    ];
    let call_seq = vec![vec![sym("mov-rr"), 1, 0], vec![sym("bl"), "rt_b_cons"]];
    let ep = vec![
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let insts = append(
        pro,
        append(pre, append(call_seq, append(mid, cons(vec![sym("stur-x"), 4, 29, -24], append(post, ep)))))
    );
    let n = xav_list_len(insts);
    vec![
        sym("xa-air-a64-mir-dump-v2"),
        "a64-neon-q",
        None,
        vec![
            sym("air-module"),
            sym("m"),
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
                        vec![sym("r"), sym("val")],
                        vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_cons")], sym("a"), sym("a")]
                    ],
                    vec![sym("ret"), sym("r")]
                ]
            ]
        ],
        vec![
            vec![
                fname,
                2,
                64,
                true,
                insts,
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
                            vec![0, 0, sym("main"), 8, al_wrap((10 + p))],
                            vec![0, 1, sym("main"), al_wrap((10 + p)), n]
                        ],
                        vec![
                            sym("def"),
                            vec!["a", vec![vec![sym("main"), -2, 0]], "x0"],
                            vec!["r", vec![vec![sym("main"), al_wrap((9 + p)), 0]], "x0"]
                        ],
                        vec![sym("use")],
                        vec![sym("calls"), vec![al_wrap((9 + p)), vec![sym("air"), 0, 0, sym("main")], 1]]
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
    ]
}

/// Build an AIR-bound `-v2` dump executing `mid` after `bl rt_b_cons` and storing `x4` into GC slot `[x29-24]`.
// local
fn xav_a64_csp_neon_q_dump(fname: String, mid: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_neon_q2_dump(fname, None, mid, None)
}

/// Negative A-CSP fixtures: sub-64-bit `v-dup-gpr` forgery, scalar FP to 128-bit `stur-q` forgery, and `v8..v15` call-clobber.
// local
fn xav_a64_csp_neg_vdup_q_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-vdup-b16-nil-fmovxd",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n1", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("b16"), 0, 5],
                vec![sym("fmov-xd"), 4, 0]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-b8-nil-fmovxd",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n2", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("b8"), 0, 5],
                vec![sym("fmov-xd"), 4, 0]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-h8-nil-fmovxd",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n3", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("h8"), 0, 5],
                vec![sym("fmov-xd"), 4, 0]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-s4-nil-fmovxd",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n4", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("s4"), 0, 5],
                vec![sym("fmov-xd"), 4, 0]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-fmovdx-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n5", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("fmov-dx"), 0, 5],
                vec![sym("stur-q"), 0, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-fmovdd-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n6", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("fmov-dd"), 1, 0],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-ldurd-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n7", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("stur-x"), 5, 29, -48],
                vec![sym("ldur-d"), 0, 29, -48],
                vec![sym("stur-q"), 0, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-pro-vdup-b16-nil",
            true,
            xav_a64_csp_v2("xfn_vq_n8", 5, vec![
                vec![sym("lbl"), "xfn_vq_n8"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 64],
                vec![sym("movz"), 16, 5, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("movz"), 16, 7, 0],
                vec![sym("v-dup-gpr"), sym("b16"), 31, 16],
                vec![sym("stp-q-off"), 31, 31, 29, -3],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ], vec![
                sym("ev"),
                1,
                vec![
                    sym("csp-v1"),
                    5,
                    8,
                    vec![sym("imap")],
                    vec![sym("def")],
                    vec![sym("use")],
                    vec![sym("calls"), vec![9, vec![sym("call"), "rt_b_cons"], 1]]
                ]
            ]),
            "differs from the prologue"
        ],
        vec![
            "a64-csp-neg-vdup-s4-256-fmovxd",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n9", vec![
                vec![sym("movz"), 5, 256, 0],
                vec![sym("v-dup-gpr"), sym("s4"), 0, 5],
                vec![sym("fmov-xd"), 4, 0]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-call-v8-qk-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q2_dump("xfn_vq_nc8", vec![
                vec![sym("stur-d"), 8, 29, -32],
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 8, 5]
            ], vec![vec![sym("stur-q"), 8, 29, -64], vec![sym("ldur-x"), 4, 29, -56], vec![sym("add-i"), 4, 4, 1]], vec![vec![sym("ldur-d"), 8, 29, -32]]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-call-v15-qk-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q2_dump("xfn_vq_nc15", vec![
                vec![sym("stur-d"), 15, 29, -32],
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 15, 5]
            ], vec![vec![sym("stur-q"), 15, 29, -64], vec![sym("ldur-x"), 4, 29, -56], vec![sym("add-i"), 4, 4, 1]], vec![vec![sym("ldur-d"), 15, 29, -32]]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-fmovxd-fmovdx-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n10", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("fmov-xd"), 6, 0],
                vec![sym("fmov-dx"), 1, 6],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-sturd-ldurd-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n11", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("stur-d"), 0, 29, -40],
                vec![sym("ldur-d"), 1, 29, -40],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-stpd-lane2-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n12", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("stp-d-off"), 0, 0, 29, -6],
                vec![sym("ldp-d-off"), 1, 2, 29, -6],
                vec![sym("stur-q"), 2, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-stpd-lane1-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n13", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("stp-d-off"), 0, 0, 29, -6],
                vec![sym("ldp-d-off"), 1, 2, 29, -6],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-tc-strd-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n14", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("str-d"), 0, 28, 520],
                vec![sym("ldr-d"), 1, 28, 520],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-tc-stpd-lane1-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n15", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("add-i"), 9, 28, 512],
                vec![sym("stp-d-off"), 0, 0, 9, 1],
                vec![sym("ldp-d-off"), 1, 2, 9, 1],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ],
        vec![
            "a64-csp-neg-vdup-d2-tc-stpd-lane2-sturq-hi64-tag1",
            None,
            xav_a64_csp_neon_q_dump("xfn_vq_n16", vec![
                vec![sym("movz"), 5, 7, 0],
                vec![sym("v-dup-gpr"), sym("d2"), 0, 5],
                vec![sym("add-i"), 9, 28, 512],
                vec![sym("stp-d-off"), 0, 0, 9, 1],
                vec![sym("ldp-d-off"), 2, 1, 9, 1],
                vec![sym("stur-q"), 1, 29, -64],
                vec![sym("ldur-x"), 4, 29, -56],
                vec![sym("add-i"), 4, 4, 1]
            ]),
            "stores a word of unproven type"
        ]
    ]
}

/// Build an AArch64 framed fixture that calls `rt-nm`, adds 8 to `x0`, and stores `x0` in GC slot `[x29-24]` across `rt_b_cons`.
// local
fn xav_a64_csp_fx_cmp_dump(fname: String, rt_nm: String) -> Vec<Val> {
    xav_a64_csp_t_dump(fname, 2, vec![
        vec![sym("lbl"), fname],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 2, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -24],
        vec![sym("bl"), rt_nm],
        vec![sym("add-i"), 0, 0, 8],
        vec![sym("stur-x"), 0, 29, -24],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ])
}

/// Negative AArch64 GC-R14 fixtures: boolean `rt_b_fx_{eq,lt,gt,le,ge}` (nil/t) and `rt_b_bytes_byte` (cached 1-byte string) never return fixnums, so `add-i 0 0 8` is raw.
// local
fn xav_a64_csp_neg_fx_cmp_cases() -> Vec<Val> {
    let msg = "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons";
    vec![
        vec!["a64-r14-neg-fx-eq-not-fixnum", None, xav_a64_csp_fx_cmp_dump("xfn_fxc_n1", "rt_b_fx_eq"), msg],
        vec!["a64-r14-neg-fx-lt-not-fixnum", None, xav_a64_csp_fx_cmp_dump("xfn_fxc_n2", "rt_b_fx_lt"), msg],
        vec!["a64-r14-neg-fx-gt-not-fixnum", None, xav_a64_csp_fx_cmp_dump("xfn_fxc_n3", "rt_b_fx_gt"), msg],
        vec!["a64-r14-neg-fx-le-not-fixnum", None, xav_a64_csp_fx_cmp_dump("xfn_fxc_n4", "rt_b_fx_le"), msg],
        vec!["a64-r14-neg-fx-ge-not-fixnum", None, xav_a64_csp_fx_cmp_dump("xfn_fxc_n5", "rt_b_fx_ge"), msg],
        vec![
            "a64-r14-neg-bytes-byte-not-fixnum",
            None,
            xav_a64_csp_fx_cmp_dump("xfn_fxc_n6", "rt_b_bytes_byte"),
            msg
        ]
    ]
}

/// Build a counted-frame AArch64 GC-R14 dump exercising `(tst-bm 3 ...)` on stack slot `[x29-24]` followed by `mid`,
/// `br`, and a reload-plus-`add-i 8` store back into `[x29-24]` before `(bl "rt_b_cons")`.
// local
fn xav_a64_gc_tstbm_slot_dump(fname: String, pre: Vec<Val>, mid: Vec<Val>, br: Vec<Val>, post: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_t_dump(fname, 2, append(
        vec![
            vec![sym("lbl"), fname],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 32],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stp-off"), 19, 16, 29, -2]
        ],
        append(
            pre,
            append(
                mid,
                append(
                    br,
                    append(
                        post,
                        vec![
                            vec![sym("lbl"), ".Lskip"],
                            vec![sym("ldur-x"), 19, 29, -16],
                            vec![sym("mov-rr"), 31, 29],
                            vec![sym("ldp-post"), 29, 30, 31, 2],
                            vec![sym("ret")]
                        ]
                    )
                )
            )
        )
    ))
}

/// Positive AArch64 GC-R14 fixtures for `tst-bm rn 0 2` stack-slot `om[850]` and `cset eq/ne` `om[900+rd]`/`om[800+rd]`.
// local
fn xav_a64_csp_pos_tstbm_slot_cases() -> Vec<Val> {
    let pre = vec![vec![sym("stur-x"), 0, 29, -24], vec![sym("ldur-x"), 3, 29, -24], vec![sym("tst-bm"), 3, 0, 2]];
    let use_ = vec![
        vec![sym("ldur-x"), 17, 29, -24],
        vec![sym("add-i"), 17, 17, 8],
        vec![sym("stur-x"), 17, 29, -24],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("bl"), "rt_b_cons"]
    ];
    vec![
        vec![
            "a64-r14-pos-tstbm-cset-eq-slot-cbz",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_p1", pre, vec![vec![sym("cset"), 3, "eq"], vec![sym("movz"), 4, 7, 0]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_)
        ],
        vec![
            "a64-r14-pos-tstbm-cset-ne-slot-cbnz",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_p2", pre, vec![vec![sym("cset"), 3, "ne"]], vec![vec![sym("cbnz"), 3, ".Lskip"]], use_)
        ],
        vec![
            "a64-r14-pos-tstbm-cset-eq-slot-cbnz-taken",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_p3", pre, vec![vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbnz"), 3, ".Lfx"], vec![sym("b"), ".Lskip"], vec![sym("lbl"), ".Lfx"]], use_)
        ],
        vec![
            "a64-r14-pos-tstbm-clob-reg-bcond-slot",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_p4", pre, vec![vec![sym("movz"), 3, 7, 0]], vec![vec![sym("bcond"), "ne", ".Lskip"]], use_)
        ]
    ]
}

/// Negative AArch64 GC-R14 fixtures pinning soundness of `tst-bm` `om[850]` and `cset` `om[900+rd]`/`om[800+rd]`.
// local
fn xav_a64_csp_neg_tstbm_slot_cases() -> Vec<Val> {
    let pre = vec![vec![sym("stur-x"), 0, 29, -24], vec![sym("ldur-x"), 3, 29, -24], vec![sym("tst-bm"), 3, 0, 2]];
    let use_ = vec![
        vec![sym("ldur-x"), 17, 29, -24],
        vec![sym("add-i"), 17, 17, 8],
        vec![sym("stur-x"), 17, 29, -24],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("movz"), 1, 7, 0],
        vec![sym("bl"), "rt_b_cons"]
    ];
    let msg = "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons";
    vec![
        vec![
            "a64-r14-neg-tstbm-wrong-mask",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n1", vec![vec![sym("stur-x"), 0, 29, -24], vec![sym("ldur-x"), 3, 29, -24], vec![sym("tst-bm"), 3, 0, 1]], vec![vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-non-alias-reg",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n2", vec![
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("ldur-x"), 3, 29, -24],
                vec![sym("mov-rr"), 3, 1],
                vec![sym("tst-bm"), 3, 0, 2]
            ], vec![vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-store-before-cset",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n3", pre, vec![vec![sym("stur-x"), 1, 29, -24], vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-store-after-cset",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n4", pre, vec![vec![sym("cset"), 3, "eq"], vec![sym("stur-x"), 1, 29, -24]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-heap-store-after-cset",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n5", pre, vec![vec![sym("cset"), 3, "eq"], vec![sym("stur-x"), 1, 2, 0]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-reg-clob-after-cset",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n6", pre, vec![vec![sym("cset"), 3, "eq"], vec![sym("movz"), 3, 1, 0]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-flags-clob-before-cset",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n7", pre, vec![vec![sym("cmp-i"), 1, 0], vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-adds-xzr-clob-before-cset",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n8", pre, vec![vec![sym("adds-i"), 31, 1, 0], vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-second-tstbm-clears-850",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n15", pre, vec![vec![sym("tst-bm"), 1, 0, 2], vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-cset-wrong-cc",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n9", pre, vec![vec![sym("cset"), 3, "gt"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-cset-eq-wrong-pol",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n10", pre, vec![vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbnz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-cset-ne-wrong-pol",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n11", pre, vec![vec![sym("cset"), 3, "ne"]], vec![vec![sym("cbz"), 3, ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-cset-eq-cmp0-inv",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n12", pre, vec![vec![sym("cset"), 3, "eq"], vec![sym("cmp-i"), 3, 0]], vec![vec![sym("bcond"), "ne", ".Lskip"]], use_),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-call-kills-cset",
            None,
            xav_a64_csp_t_dump("xfn_tbm_n13", 2, vec![
                vec![sym("lbl"), "xfn_tbm_n13"],
                vec![sym("stp-pre"), 29, 30, 31, -2],
                vec![sym("mov-rr"), 29, 31],
                vec![sym("sub-i"), 31, 31, 32],
                vec![sym("movz"), 16, 2, 0],
                vec![sym("stp-off"), 19, 16, 29, -2],
                vec![sym("stur-x"), 23, 29, -32],
                vec![sym("stur-x"), 0, 29, -24],
                vec![sym("ldur-x"), 3, 29, -24],
                vec![sym("tst-bm"), 3, 0, 2],
                vec![sym("cset"), 23, "eq"],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("cbz"), 23, ".Lskip"],
                vec![sym("ldur-x"), 17, 29, -24],
                vec![sym("add-i"), 17, 17, 8],
                vec![sym("stur-x"), 17, 29, -24],
                vec![sym("movz"), 0, 7, 0],
                vec![sym("movz"), 1, 7, 0],
                vec![sym("bl"), "rt_b_cons"],
                vec![sym("lbl"), ".Lskip"],
                vec![sym("ldur-x"), 23, 29, -32],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]),
            msg
        ],
        vec![
            "a64-r14-neg-tstbm-raw-slot-not-upgraded",
            None,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n14", vec![vec![sym("add-i"), 3, 0, 1], vec![sym("stur-x"), 3, 29, -24], vec![sym("tst-bm"), 3, 0, 2]], vec![vec![sym("cset"), 3, "eq"]], vec![vec![sym("cbz"), 3, ".Lskip"]], vec![vec![sym("movz"), 0, 7, 0], vec![sym("movz"), 1, 7, 0], vec![sym("bl"), "rt_b_cons"]]),
            msg
        ]
    ]
}

/// Negative A-CSP fixture pinning `xav-a64-csp-tmap-join` against cross-join copy-ID collision (double-diamond):
/// Diamond 1 links `x23 == x24` under canonical id `cid = 201000323`; Diamond 2 keeps `x24 = cid` while merging
/// `(x23, x25)` from `(cid, x2)` (`min_k = 323` -> same `cid`). Guarding `x24` must never mark `x23` as `tag0`.
// local
fn xav_a64_csp_neg_tmap_cid_cases() -> Vec<Val> {
    vec![
        vec![
            "a64-csp-neg-tmap-join-cid-collision",
            None,
            xav_a64_csp_r1574_dump(
                "xfn_tmcol_n1",
                vec![
                    vec![sym("cbnz"), 3, ".Ld1b"],
                    vec![sym("mov-rr"), 23, 0],
                    vec![sym("mov-rr"), 24, 0],
                    vec![sym("b"), ".Lj1"],
                    vec![sym("lbl"), ".Ld1b"],
                    vec![sym("mov-rr"), 23, 1],
                    vec![sym("mov-rr"), 24, 1],
                    vec![sym("lbl"), ".Lj1"],
                    vec![sym("cbnz"), 4, ".Ld2b"],
                    vec![sym("mov-rr"), 25, 23],
                    vec![sym("b"), ".Lj2"],
                    vec![sym("lbl"), ".Ld2b"],
                    vec![sym("mov-rr"), 23, 2],
                    vec![sym("mov-rr"), 25, 2],
                    vec![sym("lbl"), ".Lj2"],
                    vec![sym("and-bm"), 11, 24, 0, 2],
                    vec![sym("cbnz"), 11, ".Ldone"]
                ]
            ),
            "x23 read after a safepoint left it stale"
        ]
    ]
}

/// All machine-only csp-v1, P9-2 R1-R4 GC-root, and L2-Opus AIR-bound negative fixtures.
// local
fn xav_a64_neg_csp_cases() -> Vec<Val> {
    append(
        xav_a64_neg_csp_cases_a(),
        append(
            xav_a64_neg_csp_cases_b(),
            append(
                xav_a64_neg_csp_cases_c(),
                append(
                    xav_a64_neg_gc_r14_cases(),
                    append(
                        xav_a64_neg_gc_r14_cases_b(),
                        append(
                            xav_a64_neg_gc_csop_cases(),
                            append(
                                xav_a64_neg_r672_cases(),
                                append(
                                    xav_a64_neg_gc_bm0_csel_cases(),
                                    append(
                                        xav_a64_neg_r703_cases(),
                                        append(
                                            xav_a64_neg_l2_cases(),
                                            append(
                                                xav_a64_csp_neg_r1074_cases(),
                                                append(
                                                    xav_a64_csp_neg_tag0_cases(),
                                                    append(
                                                        xav_a64_csp_neg_movw_cases(),
                                                        append(
                                                            xav_a64_csp_neg_str_eq_cases(),
                                                            append(
                                                                xav_a64_csp_neg_vdup_q_cases(),
                                                                append(
                                                                    xav_a64_csp_neg_fx_cmp_cases(),
                                                                    append(
                                                                        xav_a64_csp_neg_tstbm_slot_cases(),
                                                                        append(
                                                                            xav_a64_csp_neg_tmap_cid_cases(),
                                                                            append(xav_a64_neg_wrap_cases(), xav_a64_neg_x27_pin_cases())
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
}

/// `xs` without its first `k` elements.
// local
fn xav_a64_csp_drop_n(xs: Vec<Val>, k: i64) -> Vec<Val> {
    if ((k <= 0) || xs.is_none()) {
        xs
    } else {
        xav_a64_csp_drop_n(tail(xs), al_wrap((k - 1)))
    }
}

/// Cold-call kernel compiled for the real-dump csp fixtures: `val` values live across cold `call.rt` slow paths.
// local
fn xav_a64_csp_real_src() -> String {
    concat("(def walk (xs k acc big)\n", "  (if (null xs) (list acc big k)\n", "    (let* ((s (car xs)) (b2 (+ big (* big 3))) (k2 (+ k (len s))))\n", "      (walk (cdr xs) k2 (+ acc (len s)) (if (> b2 100000000000000000000000000000) 7 b2)))))\n", "(def main () !io (print (walk (list \"a\" \"bb\") 0 0 4611686018427387000)) 0)\n(main)\n")
}

/// Far-offset kernel: 48 `val` values live across a cold `rt_mul2` call, so its save slots lie below `x29 - 256`; `usemv`
/// keeps two `val`s across the cold slow path of an argument and receives eight results of a branching `values` call.
// local
fn xav_a64_csp_far_src() -> String {
    concat("(def big (a b) (let* (", xav_a64_csp_far_binds(0, None), " (s (+ b (* b 3)))) (list ", xav_a64_csp_far_uses(0, None), " s)))\n", "(def mv8 (a) (if (> a 5) (values a 1 2 3 4 5 6 7) (values 7 6 5 4 3 2 1 a)))\n", "(def usemv (a b) (let* ((x (cons a b)) (y (cons b a)))\n", "  (bind (p0 p1 p2 p3 p4 p5 p6 p7) (mv8 (+ a (* b 4611686018427387000))) (list x y p0 p7))))\n", "(def main () !io (print (len (big 1 4611686018427387000))) (print (usemv 3 4)) 0)\n(main)\n")
}

/// Binding text `(v0 (cons a 0)) ...` of the far-offset kernel from `i` to 47.
// local
fn xav_a64_csp_far_binds(i: i64, acc: Vec<Val>) -> String {
    if (i >= 48) {
        bytes_concat(reverse(acc))
    } else {
        xav_a64_csp_far_binds(al_wrap((i + 1)), cons(concat(" (v", i.to_string(), " (cons a ", i.to_string(), "))"), acc))
    }
}

/// Use text `v0 v1 ...` of the far-offset kernel from `i` to 47.
// local
fn xav_a64_csp_far_uses(i: i64, acc: Vec<Val>) -> String {
    if (i >= 48) {
        bytes_concat(reverse(acc))
    } else {
        xav_a64_csp_far_uses(al_wrap((i + 1)), cons(concat(" v", i.to_string()), acc))
    }
}

/// `(e k (REG CLASS OFF))` of the first site of `fents` with a plan entry below `x29 - 256`, or nil.
// local
fn xav_a64_csp_pick_far(fents: Vec<Val>, e: i64) -> Val {
    if fents.is_none() {
        None
    } else {
        let hit = xav_list_fold(
            (|acc, st| -> Val {
                if (!acc.is_none()) {
                    acc
                } else {
                    let p = xav_list_fold(
                        (|a, q| -> Val {
                            if (a.is_none() && (nth(2, q) < -256)) {
                                q
                            } else {
                                a
                            }
                        }),
                        None,
                        tail(nth(2, st))
                    );
                    if p.is_none() {
                        None
                    } else {
                        vec![e, nth(1, st), p]
                    }
                }
            }),
            None,
            xav_a64_csp_drop_n(nth(2, nth(6, head(fents))), 7)
        );
        if hit.is_none() {
            xav_a64_csp_pick_far(tail(fents), al_wrap((e + 1)))
        } else {
            hit
        }
    }
}

/// Far-offset real-dump cases of dump `form`: `(pos negs)`; the negatives drop the far nil scrub of one save slot and
/// reload one saved register from the neighbouring slot.
// local
fn xav_a64_csp_far_muts(form: Vec<Val>, pick: Vec<Val>) -> Vec<Val> {
    let e = nth(0, pick);
    let k = nth(1, pick);
    let ent = nth(2, pick);
    let v = apply(vec, nth(4, nth(e, nth(4, form))));
    let r = xav_a64_csp_rnum(nth(0, ent));
    let no = al_wrap((0 - nth(2, ent)));
    let ri = xav_a64_csp_find(v, al_wrap((k + 1)), 1, (|x: Vec<Val>| -> bool {
        (x == vec![sym("sub-i"), r, 29, no])
    }));
    let sc = xav_a64_csp_find(v, al_wrap((k + 1)), 1, (|x: Vec<Val>| -> bool {
        (x == vec![sym("sub-i"), 17, 29, no])
    }));
    let ins_f = (|g: Box<dyn Fn(Vec<Val>) -> Vec<Val>>| -> Vec<Val> {
        xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
            xav_a64_csp_set_nth(x, 4, g(nth(4, x)))
        }))
    });
    vec![
        vec![vec!["a64-csp-real-pos-far", None, form]],
        if ((ri < 0) || (sc < 0)) {
            vec![vec!["a64-csp-real-far-shape", None, "far-offset kernel lacks its reload or scrub"]]
        } else {
            vec![
                vec![
                    "a64-csp-real-neg-far-drop-scrub",
                    ins_f((|xs: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_set_nth(xav_a64_csp_set_nth(xs, sc, vec![sym("nop")]), al_wrap((sc + 1)), vec![sym("nop")])
                    })),
                    "without a nil scrub"
                ],
                vec![
                    "a64-csp-real-neg-far-wrong-reload",
                    ins_f((|xs: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_set_nth(xs, ri, vec![sym("sub-i"), r, 29, al_wrap((no + 8))])
                    })),
                    "differs from the machine saves"
                ]
            ]
        }
    ]
}

/// `xs` with element `i` replaced by `x`.
// local
fn xav_a64_csp_set_nth(xs: Vec<Val>, i: i64, x: Val) -> Vec<Val> {
    xav_a64_csp_set_nth_acc(xs, i, x, None)
}

/// Tail loop of xav-a64-csp-set-nth.
// local
fn xav_a64_csp_set_nth_acc(xs: Vec<Val>, i: i64, x: Val, acc: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        reverse(acc)
    } else if (i == 0) {
        append(reverse(acc), cons(x, tail(xs)))
    } else {
        xav_a64_csp_set_nth_acc(tail(xs), al_wrap((i - 1)), x, cons(head(xs), acc))
    }
}

/// `xs` with `x` inserted before element `i`.
// local
fn xav_a64_csp_ins_nth(xs: Vec<Val>, i: i64, x: Val) -> Vec<Val> {
    append(xav_a64_csp_take_n(xs, i), cons(x, xav_a64_csp_drop_n(xs, i)))
}

/// The first `k` elements of `xs`.
// local
fn xav_a64_csp_take_n(xs: Vec<Val>, k: i64) -> Vec<Val> {
    if ((k <= 0) || xs.is_none()) {
        None
    } else {
        cons(head(xs), xav_a64_csp_take_n(tail(xs), al_wrap((k - 1))))
    }
}

/// Dump `form` with entry `e` transformed by `f`.
// local
fn xav_a64_csp_upd_ent(form: Vec<Val>, e: i64, f: impl Fn(Vec<Val>) -> Vec<Val>) -> Vec<Val> {
    xav_a64_csp_set_nth(form, 4, xav_a64_csp_set_nth(nth(4, form), e, f(nth(e, nth(4, form)))))
}

/// Entry `fe` with its csp-v1 section transformed by `f`.
// local
fn xav_a64_csp_upd_sec(fe: Vec<Val>, f: impl Fn(Vec<Val>) -> Vec<Val>) -> Vec<Val> {
    let ev = nth(6, fe);
    xav_a64_csp_set_nth(fe, 6, xav_a64_csp_set_nth(ev, 2, f(nth(2, ev))))
}

/// Index `x` shifted for an instruction inserted before index `j`.
// local
fn xav_a64_csp_sh(x: Val, j: i64) -> Val {
    if (al_truthy(&(fixnump(x))) && (x >= j)) {
        al_wrap((x + 1))
    } else {
        x
    }
}

/// csp-v1 section `s` with every machine index shifted for an instruction inserted before `j`.
// local
fn xav_a64_csp_shift_sec(s: Vec<Val>, j: i64) -> Vec<Val> {
    let im = nth(3, s);
    append(
        vec![
            nth(0, s),
            nth(1, s),
            nth(2, s),
            cons(
                sym("imap"),
                cons(
                    nth(1, im),
                    xav_a64_csp_lmap((|r| {
                        vec![
                            nth(0, r),
                            nth(1, r),
                            nth(2, r),
                            (if (nth(3, r) > j) { al_wrap((nth(3, r) + 1)) } else { nth(3, r) }),
                            (if (nth(4, r) > j) { al_wrap((nth(4, r) + 1)) } else { nth(4, r) })
                        ]
                    }), tail(tail(im)))
                )
            ),
            cons(
                sym("def"),
                xav_a64_csp_lmap((|d| {
                    vec![
                        nth(0, d),
                        xav_a64_csp_lmap((|a| {
                            vec![nth(0, a), xav_a64_csp_sh(nth(1, a), j), nth(2, a)]
                        }), nth(1, d)),
                        nth(2, d)
                    ]
                }), tail(nth(4, s)))
            ),
            nth(5, s),
            cons(
                sym("calls"),
                xav_a64_csp_lmap((|r| {
                    cons(xav_a64_csp_sh(nth(0, r), j), tail(r))
                }), tail(nth(6, s)))
            )
        ],
        xav_a64_csp_lmap((|x| {
            vec![sym("site"), xav_a64_csp_sh(nth(1, x), j), nth(2, x)]
        }), xav_a64_csp_drop_n(s, 7))
    )
}

/// Entry `fe` with `ins` inserted before instruction `j` and its evidence shifted.
// local
fn xav_a64_csp_insert(fe: Vec<Val>, j: i64, ins: Vec<Val>) -> Vec<Val> {
    xav_a64_csp_upd_sec(xav_a64_csp_set_nth(fe, 4, xav_a64_csp_ins_nth(nth(4, fe), j, ins)), (|s: Vec<Val>| -> Vec<Val> {
        xav_a64_csp_shift_sec(s, j)
    }))
}

/// `(e k ent)` of the first entry with a site on an AIR-origin call whose plan holds the one `val` entry `ent` (a
/// single-register save, reload and scrub), or nil.
// local
fn xav_a64_csp_pick_site(fents: Vec<Val>, e: i64) -> Val {
    if fents.is_none() {
        None
    } else {
        let s = nth(2, nth(6, head(fents)));
        let calls = tail(nth(6, s));
        let hit = xav_list_fold(
            (|acc, st| -> Val {
                if ((!acc.is_none()) || (tail(nth(2, st))).is_none() || pairp(tail(tail(nth(2, st))))) {
                    acc
                } else {
                    let rec = xav_list_fold(
                        (|a, r| -> Val {
                            if (nth(0, r) == nth(1, st)) {
                                r
                            } else {
                                a
                            }
                        }),
                        None,
                        calls
                    );
                    if (pairp(rec) && (xav_a64_csp_head(nth(1, rec)) == "air")) {
                        vec![e, nth(1, st), head(tail(nth(2, st)))]
                    } else {
                        None
                    }
                }
            }),
            None,
            xav_a64_csp_drop_n(s, 7)
        );
        if hit.is_none() {
            xav_a64_csp_pick_site(tail(fents), al_wrap((e + 1)))
        } else {
            hit
        }
    }
}

/// Index of the first instruction of `insts` from `i` satisfying `p`, or -1 (scanning toward `step`).
// local
fn xav_a64_csp_find(v: Vec<Val>, i: i64, step: i64, p: impl Fn(Vec<Val>) -> bool) -> i64 {
    if ((i < 0) || (i >= v.len())) {
        -1
    } else if al_truthy(&(p(al_at(v, i)))) {
        i
    } else {
        xav_a64_csp_find(v, al_wrap((i + step)), step, p)
    }
}

/// `f` applied to every element of `xs`, in order.
// local
fn xav_a64_csp_lmap(f: impl Fn(Val) -> Val, xs: Val) -> Vec<Val> {
    reverse(
        xav_list_fold(
            (|acc: Vec<Val>, x| -> Vec<Val> {
                cons(f(x), acc)
            }),
            None,
            (if pairp(xs) { xs } else { None })
        )
    )
}

/// Register number of a plan register name ("x3" -> 3).
// local
fn xav_a64_csp_rnum(s: String) -> i64 {
    ((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64)
}

/// Real-dump mutations around the site `(e k (REG CLASS OFF))` of dump `form`: `(name dump want)` cases (nil when the
/// machine shape a mutation needs is absent).
// local
fn xav_a64_csp_site_muts(form: Vec<Val>, pick: Vec<Val>) -> Vec<Val> {
    let e = nth(0, pick);
    let k = nth(1, pick);
    let ent = nth(2, pick);
    let fe = nth(e, nth(4, form));
    let v = apply(vec, nth(4, fe));
    let r = xav_a64_csp_rnum(nth(0, ent));
    let off = nth(2, ent);
    let si = xav_a64_csp_find(v, al_wrap((k - 1)), -1, (|x: Vec<Val>| -> bool {
        (tail(x) == vec![r, 29, off])
    }));
    let ri = xav_a64_csp_find(v, al_wrap((k + 1)), 1, (|x: Vec<Val>| -> bool {
        if al_truthy(&(member(head(x), vec![sym("ldur-x"), sym("ldr-x")]))) {
            (tail(x) == vec![r, 29, off])
        } else {
            None
        }
    }));
    let sc = if (ri < 0) {
        -1
    } else {
        xav_a64_csp_find(v, al_wrap((ri + 1)), 1, (|x: Vec<Val>| -> bool {
            (tail(x) == vec![16, 29, off])
        }))
    };
    let sec_f = (|f: Box<dyn Fn(Vec<Val>) -> Vec<Val>>| -> Vec<Val> {
        xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
            xav_a64_csp_upd_sec(x, f)
        }))
    });
    let ins_f = (|g: Box<dyn Fn(Vec<Val>) -> Vec<Val>>| -> Vec<Val> {
        xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
            xav_a64_csp_set_nth(x, 4, g(nth(4, x)))
        }))
    });
    let nop3 = (|xs: Vec<Val>| -> Vec<Val> {
        xav_a64_csp_set_nth(xav_a64_csp_set_nth(xav_a64_csp_set_nth(xs, si, vec![sym("nop")]), ri, vec![sym("nop")]), sc, vec![sym("nop")])
    });
    let no_site = (|s: Vec<Val>| -> Vec<Val> {
        xav_list_fold(
            (|a: Vec<Val>, x| -> Vec<Val> {
                if (pairp(x) && (xav_a64_csp_head(x) == "site") && (nth(1, x) == k)) {
                    a
                } else {
                    append(a, vec![x])
                }
            }),
            None,
            s
        )
    });
    append(
        vec![
            vec!["a64-csp-real-neg-delete-site", sec_f(no_site), "has no site record"],
            vec![
                "a64-csp-real-neg-sp-bit",
                sec_f((|s: Vec<Val>| -> Vec<Val> {
                    xav_a64_csp_set_nth(s, 6, cons(
                        sym("calls"),
                        xav_a64_csp_lmap((|c| {
                            if (nth(0, c) == k) {
                                vec![k, nth(1, c), 0]
                            } else {
                                c
                            }
                        }), tail(nth(6, s)))
                    ))
                })),
                "recorded safepoint bit"
            ],
            vec![
                "a64-csp-real-neg-relabel",
                sec_f((|s: Vec<Val>| -> Vec<Val> {
                    xav_a64_csp_set_nth(s, 6, cons(
                        sym("calls"),
                        xav_a64_csp_lmap((|c| {
                            if (nth(0, c) == k) {
                                vec![k, vec![sym("call"), nth(1, al_at(v, k))], 1]
                            } else {
                                c
                            }
                        }), tail(nth(6, s)))
                    ))
                })),
                "carries the backend origin"
            ],
            vec![
                "a64-csp-real-neg-plan-class",
                sec_f((|s: Vec<Val>| -> Vec<Val> {
                    xav_a64_csp_lmap((|x| {
                        if (pairp(x) && (xav_a64_csp_head(x) == "site") && (nth(1, x) == k)) {
                            vec![
                                sym("site"),
                                k,
                                cons(
                                    sym("plan"),
                                    xav_a64_csp_lmap((|p| {
                                        if (p == ent) {
                                            vec![nth(0, p), sym("raw"), nth(2, p)]
                                        } else {
                                            p
                                        }
                                    }), tail(nth(2, x)))
                                )
                            ]
                        } else {
                            x
                        }
                    }), s)
                })),
                "differs from the machine saves"
            ],
            vec![
                "a64-csp-real-neg-plan-delete",
                sec_f((|s: Vec<Val>| -> Vec<Val> {
                    xav_a64_csp_lmap((|x| {
                        if (pairp(x) && (xav_a64_csp_head(x) == "site") && (nth(1, x) == k)) {
                            vec![
                                sym("site"),
                                k,
                                cons(
                                    sym("plan"),
                                    xav_list_fold(
                                        (|a: Vec<Val>, p| -> Vec<Val> {
                                            if (p == ent) {
                                                a
                                            } else {
                                                append(a, vec![p])
                                            }
                                        }),
                                        None,
                                        tail(nth(2, x))
                                    )
                                )
                            ]
                        } else {
                            x
                        }
                    }), s)
                })),
                "differs from the machine saves"
            ]
        ],
        if ((si < 0) || (ri < 0) || (sc < 0)) {
            None
        } else {
            vec![
                vec![
                    "a64-csp-real-neg-clob-into-slot",
                    xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_insert(x, al_wrap((sc + 1)), vec![sym("stur-x"), 9, 29, off])
                    })),
                    "a clobbered register"
                ],
                vec![
                    "a64-csp-real-neg-x16-across-lbl",
                    xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
                        let li = xav_a64_csp_find(v, al_wrap((sc + 1)), 1, (|y: Vec<Val>| -> bool {
                            al_eq(head(y), sym("lbl"))
                        }));
                        xav_a64_csp_insert(xav_a64_csp_insert(x, al_wrap((li + 1)), vec![sym("mov-rr"), 16, 16]), li, vec![sym("movz"), 16, 9, 0])
                    })),
                    "x16 read after a call clobbered it (live across the call or a label)"
                ],
                vec![
                    "a64-csp-real-neg-drop-scrub",
                    ins_f((|xs: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_set_nth(xs, sc, vec![sym("nop")])
                    })),
                    "without a nil scrub"
                ],
                vec![
                    "a64-csp-real-neg-delete-site-and-saves",
                    xav_a64_csp_upd_ent(sec_f(no_site), e, (|x: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_set_nth(x, 4, nop3(nth(4, x)))
                    })),
                    "has no site record"
                ],
                vec![
                    "a64-csp-real-neg-wrong-reload-slot",
                    ins_f((|xs: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_set_nth(xs, ri, vec![head(al_at(v, ri)), r, 29, al_wrap((off - 8))])
                    })),
                    "differs from the machine saves"
                ],
                vec![
                    "a64-csp-real-neg-saved-reg-clobbered",
                    xav_a64_csp_upd_ent(sec_f((|s: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_lmap((|x| {
                            if (pairp(x) && (xav_a64_csp_head(x) == "site") && (nth(1, x) == k)) {
                                vec![
                                    sym("site"),
                                    k,
                                    cons(
                                        sym("plan"),
                                        xav_a64_csp_lmap((|p| {
                                            if (p == ent) {
                                                vec!["x9", nth(1, p), nth(2, p)]
                                            } else {
                                                p
                                            }
                                        }), tail(nth(2, x)))
                                    )
                                ]
                            } else {
                                x
                            }
                        }), s)
                    })), e, (|x: Vec<Val>| -> Vec<Val> {
                        xav_a64_csp_insert(xav_a64_csp_set_nth(x, 4, xav_a64_csp_set_nth(xav_a64_csp_set_nth(nth(4, x), si, vec![head(al_at(v, si)), 9, 29, off]), ri, vec![head(al_at(v, ri)), 9, 29, off])), al_wrap((k + 1)), vec![sym("movz"), 9, 0, 0])
                    })),
                    "written between the call and its reload"
                ]
            ]
        }
    )
}

/// The reload-before-capture mutation of the site `(e k ...)`: when `x0` is saved and the call's result is captured by
/// `mov Xd, x0` before the `x0` reload, the reload and the capture swap places (the result token is lost).
// local
fn xav_a64_csp_capture_mut(form: Vec<Val>, pick: Vec<Val>) -> Vec<Val> {
    let e = nth(0, pick);
    let k = nth(1, pick);
    let fe = nth(e, nth(4, form));
    let v = apply(vec, nth(4, fe));
    let site = xav_list_fold(
        (|a, x| -> Val {
            if (pairp(x) && (xav_a64_csp_head(x) == "site") && (nth(1, x) == k)) {
                x
            } else {
                a
            }
        }),
        None,
        xav_a64_csp_drop_n(nth(2, nth(6, fe)), 7)
    );
    let x0 = xav_list_fold(
        (|a, p| -> Val {
            if (nth(0, p) == "x0") {
                p
            } else {
                a
            }
        }),
        None,
        tail(nth(2, site))
    );
    let ri = if x0.is_none() {
        -1
    } else {
        xav_a64_csp_find(v, al_wrap((k + 1)), 1, (|x: Vec<Val>| -> bool {
            if al_truthy(&(member(head(x), vec![sym("ldur-x"), sym("ldr-x")]))) {
                (tail(x) == vec![0, 29, nth(2, x0)])
            } else {
                None
            }
        }))
    };
    let ci = if (ri < 0) {
        -1
    } else {
        xav_a64_csp_find(v, al_wrap((k + 1)), 1, (|x: Vec<Val>| -> bool {
            (al_eq(head(x), sym("mov-rr")) && (nth(2, x) == 0))
        }))
    };
    if ((ci < 0) || (ci > ri)) {
        None
    } else {
        vec![
            vec![
                "a64-csp-real-neg-reload-before-capture",
                xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
                    xav_a64_csp_set_nth(x, 4, xav_a64_csp_set_nth(xav_a64_csp_set_nth(nth(4, x), ci, al_at(v, ri)), ri, al_at(v, ci)))
                })),
                "no longer held anywhere"
            ]
        ]
    }
}

/// Binding mutations of entry `e` of dump `form`: a deleted or shifted imap range, a def bound outside its range, an
/// unknown AIR function, a moved call origin.
// local
fn xav_a64_csp_bind_muts(form: Vec<Val>, e: i64) -> Vec<Val> {
    let fe = nth(e, nth(4, form));
    let s = nth(2, nth(6, fe));
    let rs = tail(tail(nth(3, s)));
    let sec_f = (|f: Box<dyn Fn(Vec<Val>) -> Vec<Val>>| -> Vec<Val> {
        xav_a64_csp_upd_ent(form, e, (|x: Vec<Val>| -> Vec<Val> {
            xav_a64_csp_upd_sec(x, f)
        }))
    });
    let ds = tail(nth(4, s));
    let d0 = xav_list_fold(
        (|a, d| -> Val {
            if (a.is_none() && (!(al_truthy(&(xav_str_starts_with_p(nth(2, d), "=")))))) {
                d
            } else {
                a
            }
        }),
        None,
        ds
    );
    let ds_2 = xav_list_fold(
        (|a: Vec<Val>, d| -> Vec<Val> {
            if (d == d0) {
                a
            } else {
                append(a, vec![d])
            }
        }),
        None,
        ds
    );
    let far = xav_list_fold(
        (|a, r| -> Val {
            if (a.is_none() && (nth(4, r) < nth(3, head(rs)))) {
                r
            } else {
                a
            }
        }),
        None,
        reverse(rs)
    );
    vec![
        vec![
            "a64-csp-real-neg-imap-delete",
            sec_f((|x: Vec<Val>| -> Vec<Val> {
                xav_a64_csp_set_nth(x, 3, cons(sym("imap"), cons(nth(1, nth(3, x)), tail(rs))))
            })),
            "imap"
        ],
        vec![
            "a64-csp-real-neg-imap-shift",
            sec_f((|x: Vec<Val>| -> Vec<Val> {
                let r0 = head(rs);
                xav_a64_csp_set_nth(x, 3, cons(
                    sym("imap"),
                    cons(
                        nth(1, nth(3, x)),
                        cons(vec![nth(0, r0), nth(1, r0), nth(2, r0), nth(3, r0), al_wrap((nth(4, r0) + 1))], tail(rs))
                    )
                ))
            })),
            "imap"
        ],
        vec![
            "a64-csp-real-neg-imap-fn",
            sec_f((|x: Vec<Val>| -> Vec<Val> {
                xav_a64_csp_set_nth(x, 3, cons(sym("imap"), cons(vec![sym("fn"), "no_such_fn"], rs)))
            })),
            "names no AIR-L function"
        ],
        vec![
            "a64-csp-real-neg-def-anchor",
            sec_f((|x: Vec<Val>| -> Vec<Val> {
                xav_a64_csp_set_nth(x, 4, cons(
                    sym("def"),
                    cons(
                        vec![nth(0, d0), vec![vec![sym("main"), al_wrap((nth(1, head(nth(1, d0))) + 1)), 0]], nth(2, d0)],
                        tail(ds_2)
                    )
                ))
            })),
            "def"
        ]
    ]
}

/// Kernel exercising -O2 PTW cold range traps (`rt_err_i32_rng`, `rt_err_u8_rng`) and nogc `u8-vec-u16-at` under [A-CSP].
// local
fn xav_a64_csp_ptw_rng_src() -> String {
    concat("(def noinl-id ((x i64)) -> i64 (if (fx= x 999999999) (fx+ x 1) x))\n", "(def i32-fill ((v !i32-vec) (i i64) (n i64) (b i64)) -> !i32-vec\n", "  (if (fx>= i n) v (i32-fill (i32-vec-set v i (fx- b (fx* i 17))) (fx+ i 1) n b)))\n", "(def u8-fill ((v !u8-vec) (i i64) (n i64) (b i64)) -> !u8-vec\n", "  (if (fx>= i n) v (u8-fill (u8-vec-set v i (fx+ b i)) (fx+ i 1) n b)))\n", "(def main () -> i64\n", "  (let ((a (i32-fill (i32-vec-make 8 0) 0 8 (noinl-id 77)))\n", "        (u (u8-fill (u8-vec-make 8 0) 0 8 (noinl-id 7))))\n", "    (fx+ (i32-vec-ref a 0) (u8-vec-u16-at u 0))))\n", "(main)\n")
}

/// Kernel exercising -O2 R5-unboxed `(fix)` loop IV (`_r5ub_0` in `x24`) across a cold `rt_fbip_i32_vec_set` safepoint.
// local
fn xav_a64_csp_r5ub_shift_src() -> String {
    concat("(def- shift-loop ((a !i32-vec) (ub i64) (j i64) (key i64) (ks i64)) -> !i32-vec\n", "  (if (and (fx>= j 0) (fx> (i32-vec-ref a (fx+ ub j)) ks))\n", "    (let ((uj (i32-vec-ref a (fx+ ub j))))\n", "      (shift-loop (i32-vec-set a (fx+ ub (fx+ j 1)) uj) ub (fx- j 1) key ks))\n", "    (i32-vec-set a (fx+ ub (fx+ j 1)) key)))\n", "(def main () -> i64\n", "  (let* (((a !i32-vec) (i32-vec-make 16 5))\n", "         ((b !i32-vec) (shift-loop a 0 10 1 2)))\n", "    (i32-vec-ref b 0)))\n", "(main)\n")
}

/// Kernel exercising back-to-back fused `l.<cmp>` + `l.select` chains reusing `x0` under [A-CSP] (`xa-be-a64-ev-anchor`).
// local
fn xav_a64_csp_fused_sel_chain_src() -> String {
    concat("(def sink (ok a b) (if ok (len a) (len b)))\n", "(def probe ((s str) (n i64)) -> i64 (if (fx= n 999999999) 0 (fx+ (len s) n)))\n", "(def check-chain ((s str) b0 b1 b2)\n", "  (let* ((m (if (fx>= (len s) 4) (probe s (fx- (len s) 4)) -1))\n", "         (a8 (and (fx>= m 0) (fx= (fxand m 7) 0))))\n", "    (sink (and b0 b1 b2 a8) (cat \"x=\" (str m)) (cat (str b0) (str b1) (str b2) (str m)))))\n", "(def main () (check-chain \"0123456789\" t t t))\n", "(main)\n")
}

/// Kernel exercising an SLP-vectorized function (`has-simd = t`, `ldur-q` + `v-dup-d`) whose `f64` call result is saved
/// into a callee-saved FPR via `v-mov` across a second call and used afterwards under [A-CSP].
// local
fn xav_a64_csp_simd_vmov_src() -> String {
    concat("(struct Pose (x f64) (y f64) (th f64))\n", "(def fcos-w (x)\n", "  (if (f64> x 100.0) (fcos-w (f64- x 1.0)) (f64- 1.0 (f64* 0.5 (f64* x x)))))\n", "(def fsin-w (x)\n", "  (if (f64> x 100.0) (fsin-w (f64- x 1.0)) (f64- x (f64* 0.16666666666666666 (f64* x (f64* x x))))))\n", "(def- wrap ((x f64)) -> f64 (if (f64> x 3.14) (wrap (f64- x 6.28)) x))\n", "(def- compose ((a Pose) (b Pose)) -> Pose\n", "  (let* ((u (wrap (Pose-th a))) (v (wrap (Pose-th b)))\n", "         (c (fcos-w u)) (s (fsin-w u)) (x (Pose-x b)) (y (Pose-y b)))\n", "    (make-Pose (f64+ (Pose-x a) (f64- (f64* c x) (f64* s y)))\n", "               (f64+ (Pose-y a) (f64+ (f64* s x) (f64* c y))) (wrap (f64+ u v)))))\n", "(def se2-compose ((a Pose) (b Pose)) -> Pose (compose a b))\n", "(def main () -> i64\n", "  (let* ((r1 (se2-compose (make-Pose 1.5 -2.0 0.25) (make-Pose 3.0 4.0 0.5)))\n", "         (r2 (se2-compose r1 (make-Pose -1.0 2.5 -0.3))))\n", "    (if (f64> (Pose-x r2) 0.0) 1 0)))\n", "(main)\n")
}

/// Kernel exercising -O2 multi-bridge shrink-wrapping (`(pro)` prologue bridges + leaf exit stub + cold
/// `rt_b_i64_vec_ref` safepoints in a 4-wide OR-accumulation loop) under [A-CSP] `--strict-binding`.
// local
fn xav_a64_csp_sw_lanes_src() -> String {
    concat("(def- lanes-ok? ((v i64-vec) (i i64) (n i64) (acc i64)) -> bool\n", "  (if (fx>= i n)\n", "    (fx= (fxand acc -4294967296) 0)\n", "    (let ((x0 (i64-vec-ref v i)) (x1 (i64-vec-ref v (fx+ i 1)))\n", "          (x2 (i64-vec-ref v (fx+ i 2))) (x3 (i64-vec-ref v (fx+ i 3))))\n", "      (if (and (fixnump x0) (fixnump x1) (fixnump x2) (fixnump x3))\n", "        (lanes-ok? v (fx+ i 4) n (fxor acc (fxor (fxor x0 x1) (fxor x2 x3))))\n", "        nil))))\n", "(def check-lanes-a ((v i64-vec) (dim i64)) -> i64 (if (lanes-ok? v 0 (fx* dim 32) 0) 1 0))\n", "(def check-lanes-b ((v i64-vec) (dim i64)) -> i64 (if (lanes-ok? v 0 (fx* dim 32) 0) 2 0))\n", "(def main () -> i64 (let ((v (i64-vec-make 64 7))) (fx+ (check-lanes-a v 2) (check-lanes-b v 2))))\n", "(main)\n")
}

/// Kernel exercising a real `case` jump table (`xjtbl_*`) combined with a quoted `#(...)` fixnum vector under [A-CSP].
// local
fn xav_a64_csp_jtbl_fixvec_src() -> String {
    concat("(def- lut () '#(11 23 37 53 71 89 101 127))\n", "(def dispatch ((k i64) (i i64)) -> i64\n", "  (let ((v (lut)))\n", "    (case k\n", "      (0 (fx+ (vec-ref v i) 1))\n", "      (1 (fx+ (vec-ref v (fxand (fx+ i 1) 7)) 2))\n", "      (2 (fx+ (vec-ref v (fxand (fx+ i 2) 7)) 3))\n", "      (3 (fx+ (vec-ref v (fxand (fx+ i 3) 7)) 5))\n", "      (4 (fx+ (vec-ref v (fxand (fx+ i 4) 7)) 7))\n", "      (5 (fx+ (vec-ref v (fxand (fx+ i 5) 7)) 11))\n", "      (else (vec-ref v (fxand i 7))))))\n", "(def main () -> i64 (fx+ (dispatch 0 1) (dispatch 4 2)))\n", "(main)\n")
}

/// Real-dump csp fixtures: `(pos negs strict-negs)` built from compiled `-v2` dumps, or a diagnostic string.
// !caps: (!fs !exec !try)
pub fn xav_a64_csp_real_cases(comp: String, td: String) -> Val {
    let fa = xav_a64_csp_real_dump(comp, td, "a64_csp_real", xav_a64_csp_real_src(), None);
    let fb = xav_a64_csp_real_dump(comp, td, "a64_csp_far", xav_a64_csp_far_src(), None);
    let fc = xav_a64_csp_real_dump(comp, td, "a64_csp_ptw_rng", xav_a64_csp_ptw_rng_src(), true);
    let fd = xav_a64_csp_real_dump(comp, td, "a64_csp_r5ub_shift", xav_a64_csp_r5ub_shift_src(), true);
    let fe = xav_a64_csp_real_dump(comp, td, "a64_csp_fused_sel", xav_a64_csp_fused_sel_chain_src(), true);
    let ff = xav_a64_csp_real_dump(comp, td, "a64_csp_simd_vmov", xav_a64_csp_simd_vmov_src(), true);
    let fg = xav_a64_csp_real_dump(comp, td, "a64_csp_sw_lanes", xav_a64_csp_sw_lanes_src(), true);
    let fh = xav_a64_csp_real_dump(comp, td, "a64_csp_jtbl_fv", xav_a64_csp_jtbl_fixvec_src(), true);
    if stringp(fa) {
        fa
    } else if stringp(fb) {
        fb
    } else if stringp(fc) {
        fc
    } else if stringp(fd) {
        fd
    } else if stringp(fe) {
        fe
    } else if stringp(ff) {
        ff
    } else if stringp(fg) {
        fg
    } else if stringp(fh) {
        fh
    } else {
        let pick = xav_a64_csp_pick_site(nth(4, fa), 0);
        let pfar = xav_a64_csp_pick_far(nth(4, fb), 0);
        if pick.is_none() {
            "real csp dump has no val cold-safepoint site"
        } else if pfar.is_none() {
            "far-offset csp dump has no save slot below x29 - 256"
        } else {
            let far = xav_a64_csp_far_muts(fb, pfar);
            vec![
                cons(
                    vec!["a64-csp-real-pos", None, fa],
                    cons(
                        vec!["a64-csp-real-ptw-rng-o2", None, fc],
                        cons(
                            vec!["a64-csp-real-r5ub-shift-o2", None, fd],
                            cons(
                                vec!["a64-csp-real-fused-sel-chain-o2", None, fe],
                                cons(
                                    vec!["a64-csp-real-simd-vmov-o2", None, ff],
                                    cons(
                                        vec!["a64-csp-real-sw-lanes-o2", None, fg],
                                        cons(vec!["a64-csp-real-jtbl-fixvec-o2", None, fh], nth(0, far))
                                    )
                                )
                            )
                        )
                    )
                ),
                append(
                    xav_a64_csp_site_muts(fa, pick),
                    append(
                        xav_a64_csp_capture_mut(fa, pick),
                        append(xav_a64_csp_bind_muts(fa, nth(0, pick)), nth(1, far))
                    )
                ),
                vec![
                    vec![
                        "a64-csp-real-neg-v1-root",
                        cons(sym("xa-air-a64-mir-dump"), tail(xav_a64_csp_take_n(fa, 5))),
                        "requires --legacy-dump"
                    ]
                ]
            ]
        }
    }
}

/// Parsed `-v2` dump form of the kernel `src` compiled under the name `nm` in `td` (`o2` selects `-O2`), or a diagnostic.
// local
// !caps: (!fs !exec !try)
fn xav_a64_csp_real_dump(comp: String, td: String, nm: String, src: String, o2: bool) -> Val {
    let sp = xav_path_join(td, concat(nm, ".aln"));
    let dp = xav_path_join(td, concat(nm, ".a64dump"));
    let _w = write_file(sp, src);
    let fn_ = (if al_truthy(&(o2)) { "xa-dump-air-a64-mir-o2-to" } else { "xa-dump-air-a64-mir-to" });
    let (ok, msg) = xav_run_cmd(vec![comp, "--call", fn_, "--aln-file-arg", sp, "--arg", dp], concat("dump-a64 ", nm));
    if (!al_truthy(&(ok))) {
        msg
    } else {
        head(parse_lisp(read_file(dp)))
    }
}

/// Run the real-dump csp fixtures (xav-a64-csp-real-cases) under Tier A with `--strict-binding` and without
/// `--legacy-dump` (the -v1 root case): the number of cases, or the first failure.
// local
// !caps: (!fs !exec !try)
fn xav_a64_csp_run_real(comp: String, td: String, rt_a: Vec<Val>) -> Val {
    let rc = xav_a64_csp_real_cases(comp, td);
    if stringp(rc) {
        concat("A64 csp real-dump fixtures: ", rc)
    } else {
        let (okp, np, errp) = xav_a64_run_pos_loop(nth(0, rc), xav_a64_csp_strict_tbls(rt_a), rt_a, 0);
        if okp.is_none() {
            errp
        } else {
            let (okn, nn, errn) = xav_a64_run_neg_loop(
    xav_a64_csp_lmap((|c| {
        vec![nth(0, c), None, nth(1, c), nth(2, c)]
    }), append(nth(1, rc), nth(2, rc))),
    xav_a64_csp_strict_tbls(rt_a),
    rt_a,
    0
);
            if okn.is_none() {
                errn
            } else {
                al_wrap((np + nn))
            }
        }
    }
}

