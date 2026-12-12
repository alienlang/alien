// [Alien pure view (rust) | 52 fns, 0 structs | 48 effectful]
// effects: sys-exec=9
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

/// Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
// !caps: !io
pub fn xao_st_report(name: Val, ok: Val, detail: Val) -> Val {
    print(concat((if al_truthy(&(ok)) { "[PASS] " } else { "[FAIL] " }), name, (if (detail.len() == 0) { "" } else { concat(" -- ", detail) })));
    ok
}

/// Self-test assertion verifying an expression optimizes to expected output with a verified proof.
// !caps: !io
pub fn xao_st_check_opt(name: Val, expr: Val, expected: Val, laws: Val) -> Val {
    let (opt, steps, ok) = xao_optimize_expr(expr, laws, 4, 250);
    let pass = (if al_truthy(&(ok)) { (opt == expected) } else { None });
    xao_st_report(name, pass, concat(format_sexp(expr), " => ", format_sexp(opt), " (expected ", format_sexp(expected), ", steps=", xao_proper_list_len(steps).to_string(), ", verified=", (if al_truthy(&(ok)) { "t" } else { "nil" }), ")"))
}

/// Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
// !caps: (!io !fs !try)
pub fn xao_st_test_custom_laws(base_laws: Val, tmp_dir: Val) -> Val {
    let lpath = xao_path_join(tmp_dir, "custom-laws.aln");
    let lsrc = concat("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n", "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n", "(law comb-zero (x) (comb x zero) x)\n");
    write_file(lpath, lsrc);
    let lres = xao_load_laws_file(lpath);
    if head(lres).is_none() {
        xao_st_report("custom-laws-load", None, tail(lres))
    } else {
        let merged = xao_append_fast(base_laws, tail(lres));
        let ok1 = xao_st_check_opt("custom-law-dir", vec![
            sym("let"),
            vec![vec![sym("n"), 5]],
            vec![sym("+"), vec![sym("sq"), sym("n")], vec![sym("sq"), sym("n")]]
        ], vec![sym("let"), vec![vec![sym("n"), 5]], vec![sym("fxshl"), vec![sym("sq"), sym("n")], 1]], merged);
        let ok2 = xao_st_check_opt("custom-law-bidi", vec![sym("comb"), vec![sym("comb"), sym("a"), sym("zero")], sym("b")], vec![sym("comb"), sym("a"), sym("b")], merged);
        let sh_res = xao_parse_law_forms(vec![vec![sym("law"), sym("add-zero-r"), vec![sym("x")], vec![sym("+"), sym("x"), 0], 999]]);
        let cf_res = xao_parse_law_forms(vec![vec![sym("law"), sym("const-fold"), vec![sym("x")], vec![sym("+"), sym("x"), 0], 999]]);
        let ok3 = xao_st_report("custom-law-builtin-collision-rejected", (head(sh_res).is_none() && head(cf_res).is_none()), "rejected custom laws colliding with add-zero-r / const-fold");
        (if al_truthy(&(ok1)) { (if al_truthy(&(ok2)) { ok3 } else { None }) } else { None })
    }
}

/// Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
// !caps: !io
pub fn xao_st_test_tampered(laws: Val) -> Val {
    let r1 = xao_verify_rewrite(
        vec![sym("+"), sym("a"), 0],
        sym("b"),
        vec![vec![vec![sym("+"), sym("a"), 0], sym("b"), sym("add-zero-r"), sym("fwd")]],
        laws
    );
    let r2 = xao_verify_rewrite(
        sym("a"),
        vec![sym("+"), sym("a"), 0],
        vec![vec![sym("a"), vec![sym("+"), sym("a"), 0], sym("add-zero-r"), sym("bwd")]],
        laws
    );
    let r3 = xao_verify_rewrite(
        vec![sym("*"), vec![sym("print"), 1], 0],
        0,
        vec![vec![vec![sym("*"), vec![sym("print"), 1], 0], 0, sym("mul-zero-r"), sym("fwd")]],
        laws
    );
    let r4 = xao_verify_rewrite(
        vec![sym("+"), 2, 3],
        6,
        vec![vec![vec![sym("+"), 2, 3], 6, sym("const-fold"), sym("fwd")]],
        laws
    );
    let r5 = xao_verify_rewrite(
        vec![sym("+"), vec![sym("+"), sym("a"), 0], 0],
        sym("a"),
        vec![vec![vec![sym("+"), sym("a"), 0], sym("a"), sym("add-zero-r"), sym("fwd")]],
        laws
    );
    let pass = (r1.is_none() && (r2.is_none() && (r3.is_none() && (r4.is_none() && r5.is_none()))));
    xao_st_report("tampered-proof-rejection", pass, if al_truthy(&(pass)) {
        "all 5 tampered proofs rejected"
    } else {
        "FAILURE: a tampered proof was accepted!"
    })
}

/// Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
// !caps: (!fs-ro !exec)
pub fn xao_resolve_compiler() -> Val {
    let ex = sys_exec(vec!["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "");
    let path = nth(1, ex);
    let sib = if ((head(ex) == 0) && (path.len() > 0) && (al_at(path, 0) == 47)) {
        xao_path_join(xao_dirname(path), "alien-compiler")
    } else {
        None
    };
    if ((!sib.is_none()) && al_truthy(&(xao_executable_p(sib)))) {
        sib
    } else if al_truthy(&(xao_executable_p("build/alien-compiler"))) {
        "build/alien-compiler"
    } else {
        None
    }
}

/// Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
// !caps: (!io !fs !exec)
pub fn xao_st_e2e_parity(laws: Val, tmp_dir: Val) -> Val {
    let comp = xao_resolve_compiler();
    if comp.is_none() {
        xao_st_report("e2e-compile-parity", None, "alien-compiler binary not found")
    } else {
        let orig_src_p = xao_path_join(tmp_dir, "original.aln");
        let opt_src_p = xao_path_join(tmp_dir, "optimized.aln");
        let orig_bin_p = xao_path_join(tmp_dir, "original.elf");
        let opt_bin_p = xao_path_join(tmp_dir, "optimized.elf");
        let prog_txt = concat("(defun calc (a b c)\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n\n", "(defun list-id (x y z)\n", "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n", "(defun keep-effect (x) !io\n", "  (progn (* (print x) 0) (fx* x 4)))\n\n", "(defun bigint-id-run ()\n", "  (let ((x 1152921504606846976))\n", "    (eq x (+ x 0))))\n\n", "(defun main () !io\n", "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n");
        let pres = xao_parse_lisp(prog_txt);
        if head(pres).is_none() {
            xao_st_report("e2e-compile-parity", None, tail(pres))
        } else {
            let (oforms, dcnt, rcnt, vcnt, onodes, nnodes) = xao_optimize_program(tail(pres), laws, 4, 250);
            let opt_txt = format_program(oforms);
            write_file(orig_src_p, prog_txt);
            write_file(opt_src_p, opt_txt);
            let c1 = sys_exec(
                vec![
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    orig_src_p,
                    "--out-elf",
                    orig_bin_p
                ],
                ""
            );
            let c2 = sys_exec(
                vec![
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    opt_src_p,
                    "--out-elf",
                    opt_bin_p
                ],
                ""
            );
            let rc1 = nth(0, c1);
            let rc2 = nth(0, c2);
            if ((!(rc1 == 0)) || (!(rc2 == 0))) {
                xao_st_report("e2e-compile-parity", None, concat("compile failed rc1=", rc1.to_string(), " rc2=", rc2.to_string()))
            } else {
                let r1 = sys_exec(vec![orig_bin_p, "--call", "main"], "");
                let r2 = sys_exec(vec![opt_bin_p, "--call", "main"], "");
                let big1 = sys_exec(vec![orig_bin_p, "--call", "bigint-id-run"], "");
                let big2 = sys_exec(vec![opt_bin_p, "--call", "bigint-id-run"], "");
                let rrc1 = nth(0, r1);
                let rrc2 = nth(0, r2);
                let out1 = nth(1, r1);
                let out2 = nth(1, r2);
                let pass = (
                    (rrc1 == 0) &&
                    (
                        (rrc2 == 0) &&
                        (
                            (out1 == out2) &&
                            (
                                (head(big1) == 0) &&
                                (
                                    (head(big2) == 0) &&
                                    (
                                        (nth(1, big1) == "nil\n") &&
                                        ((big1 == big2) && ((rcnt == 2) && ((vcnt == 2) && (nnodes < onodes))))
                                    )
                                )
                            )
                        )
                    )
                );
                xao_st_report("e2e-compile-parity", pass, concat("defuns=", dcnt.to_string(), " rewritten=", rcnt.to_string(), " verified=", vcnt.to_string(), " nodes=", onodes.to_string(), "->", nnodes.to_string(), " parity=", (if (out1 == out2) { "EXACT" } else { "MISMATCH" })))
            }
        }
    }
}

/// Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
// !caps: !io
pub fn xao_st_check_prog(name: Val, src: Val, expected_forms: Val, laws: Val) -> Val {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, dcnt, rcnt, vcnt, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let pass = ((oforms == expected_forms) && (rcnt == vcnt));
        xao_st_report(name, pass, concat(format_program(oforms), " (expected ", format_program(expected_forms), ")"))
    }
}

/// Self-test assertion checking whole-program optimization and print-back text formatting.
// !caps: !io
pub fn xao_st_check_text(name: Val, src: Val, expected_text: Val, laws: Val) -> Val {
    let pres = xao_parse_lisp(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, dcnt, rcnt, vcnt, _on, _nn) = xao_optimize_program(tail(pres), laws, 4, 250);
        let out = xao_format_out(oforms);
        let pass = ((out == expected_text) && (rcnt == vcnt));
        xao_st_report(name, pass, concat(out, " (expected ", expected_text, ")"))
    }
}

/// Run a table of kept-expression checks in order, printing every result even after a failure.
// local
// !caps: !io
fn xao_st_kept_list(cases: Vec<(String, Val)>, laws: Vec<Vec<Val>>) -> bool {
    if cases.is_none() {
        true
    } else {
        let ok = xao_st_check_opt(head(head(cases)), tail(head(cases)), tail(head(cases)), laws);
        let rest = xao_st_kept_list(tail(cases), laws);
        (if al_truthy(&(ok)) { rest } else { None })
    }
}

/// Run a table of (name expr expected) expression checks in order, printing every result even after a failure.
// local
// !caps: !io
fn xao_st_opt_list(cases: Vec<Vec<Val>>, laws: Vec<Vec<Val>>) -> bool {
    if cases.is_none() {
        true
    } else {
        let ok = xao_st_check_opt(nth(0, head(cases)), nth(1, head(cases)), nth(2, head(cases)), laws);
        let rest = xao_st_opt_list(tail(cases), laws);
        (if al_truthy(&(ok)) { rest } else { None })
    }
}

/// Run a table of (name src expected-text) whole-program text checks in order.
// local
// !caps: !io
fn xao_st_text_list(cases: Vec<Vec<String>>, laws: Vec<Vec<Val>>) -> bool {
    if cases.is_none() {
        true
    } else {
        let ok = xao_st_check_text(nth(0, head(cases)), nth(1, head(cases)), nth(2, head(cases)), laws);
        let rest = xao_st_text_list(tail(cases), laws);
        (if al_truthy(&(ok)) { rest } else { None })
    }
}

/// Run a table of (name . src) guarded kept-program checks in order.
// local
// !caps: (!io !fs-ro !try)
fn xao_st_kept_guarded_list(cases: Vec<(String, String)>, dir: String, laws: Vec<Vec<Val>>) -> bool {
    if cases.is_none() {
        true
    } else {
        let ok = xao_st_kept_guarded(head(head(cases)), tail(head(cases)), dir, laws);
        let rest = xao_st_kept_guarded_list(tail(cases), dir, laws);
        (if al_truthy(&(ok)) { rest } else { None })
    }
}

/// Type expressions that are not refinements must come back intact, with an empty predicate slot.
// local
fn xao_st_unsplit_type_p(ty: Val) -> bool {
    (xao_split_ret_refinement_with(ty, None) == cons(ty, None))
}

/// f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
/// 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
// !caps: !io
pub fn xao_st_test_float_literals(laws: Val) -> Val {
    xao_st_text_list(vec![
        vec!["float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n"],
        vec!["float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n"],
        vec!["float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n"],
        vec!["float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n"],
        vec![
            "float-var-laws-kept",
            "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
            "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n"
        ],
        vec![
            "float-signed-zero-distinct",
            "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
            "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n"
        ],
        vec![
            "float-quoted-signed-zero",
            "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
            "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n"
        ],
        vec![
            "float-if-same-and-int-fold",
            "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
            "(def f (c) (list 1.5 5))\n"
        ]
    ], laws)
}

/// Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
// !caps: !io
pub fn xao_st_test_soundness(laws: Val) -> Val {
    xao_all_pass(
        xao_st_kept_list(vec![
            cons("unsound-not-not-kept", vec![sym("not"), vec![sym("not"), sym("x")]]),
            cons("unsound-and-x-t-kept", vec![sym("and"), sym("x"), true]),
            cons("unsound-or-x-nil-kept", vec![sym("or"), sym("x"), None]),
            cons("untyped-mul-zero-kept", vec![sym("*"), sym("x"), 0]),
            cons("untyped-sub-self-kept", vec![sym("-"), sym("x"), sym("x")]),
            cons("untyped-add-zero-kept", vec![sym("+"), sym("x"), 0]),
            cons("untyped-mul-one-kept", vec![sym("*"), sym("x"), 1]),
            cons("untyped-cancel-kept", vec![sym("-"), vec![sym("+"), sym("x"), sym("y")], sym("y")]),
            cons(
                "partial-vec-ref-if-same",
                vec![sym("if"), sym("c"), vec![sym("vec-ref"), sym("v"), 0], vec![sym("vec-ref"), sym("v"), 0]]
            ),
            cons(
                "shadow-op-let",
                vec![
                    sym("let"),
                    vec![vec![sym("fx*"), vec![sym("lambda"), vec![sym("a"), sym("b")], vec![sym("+"), sym("a"), sym("b")]]]],
                    vec![sym("fx*"), sym("x"), 8]
                ]
            ),
            cons(
                "shadow-rhs-op-let",
                vec![
                    sym("let"),
                    vec![vec![sym("fxshl"), vec![sym("lambda"), vec![sym("a"), sym("b")], 0]]],
                    vec![sym("fx*"), sym("x"), 8]
                ]
            )
        ], laws),
        xao_st_check_prog("def-typed-int-laws", "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))", vec![
            vec![
                sym("def"),
                sym("f1"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("requires"), vec![sym(">="), sym("x"), 0]],
                0
            ],
            vec![sym("def-"), sym("f2"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ], laws),
        {
            let (opt, _st, ok) = xao_optimize_expr(vec![sym("fx*"), sym("x"), 8], laws, 0, 0);
            xao_st_report("zero-cap-cutoff-safe", (if al_truthy(&(ok)) { (opt == vec![sym("fx*"), sym("x"), 8]) } else { None }), "cutoff preserved expr")
        },
        xao_st_kept_list(vec![
            cons("untyped-rev-rev-kept", vec![sym("reverse"), vec![sym("reverse"), sym("x")]]),
            cons("untyped-append-nil-r-kept", vec![sym("append"), sym("x"), None])
        ], laws),
        xao_st_kept(
            "improper-list-rev-rev-kept",
            vec![sym("reverse"), vec![sym("reverse"), vec![sym("quote"), cons(1, 2)]]],
            laws
        ),
        xao_st_kept(
            "improper-list-append-nil-r-kept",
            vec![sym("append"), vec![sym("quote"), cons(1, 2)], None],
            laws
        ),
        xao_st_kept_list(vec![
            cons(
                "proper-list-rev-rev-keeps-copy",
                vec![sym("reverse"), vec![sym("reverse"), vec![sym("list"), sym("a"), sym("b")]]]
            ),
            cons("proper-list-append-keeps-copy", vec![sym("append"), vec![sym("cons"), sym("a"), None], None])
        ], laws),
        xao_st_check_prog("list-copy-identity", "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym("a"), sym("b")],
                vec![
                    sym("let"),
                    vec![vec![sym("xs"), vec![sym("list"), sym("a"), sym("b")]]],
                    vec![
                        sym("list"),
                        vec![sym("eq"), sym("xs"), vec![sym("append"), sym("xs"), None]],
                        vec![sym("eq"), sym("xs"), vec![sym("reverse"), vec![sym("reverse"), sym("xs")]]]
                    ]
                ]
            ]
        ], laws),
        xao_st_kept_list(vec![
            cons("trapping-cond-if-same-kept", vec![sym("if"), vec![sym("car"), 42], 1, 1]),
            cons("trapping-cdr-car-cons-kept", vec![sym("car"), vec![sym("cons"), 1, vec![sym("car"), 42]]]),
            cons("trapping-car-cdr-cons-kept", vec![sym("cdr"), vec![sym("cons"), vec![sym("car"), 42], 1]]),
            cons(
                "impure-fxadd-assoc-kept",
                vec![sym("fx+"), vec![sym("fx+"), sym("a"), sym("b")], vec![sym("print"), 1]]
            )
        ], laws),
        xao_st_check_prog("bignum-fxmul-zero-kept", "(def f ((x i64) (y i64)) (fx* (+ x y) 0))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
                vec![sym("fx*"), vec![sym("+"), sym("x"), sym("y")], 0]
            ]
        ], laws),
        xao_st_check_prog("typed-fxmul-distrib-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")], vec![sym("c"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("fx*"), sym("a"), vec![sym("fx+"), sym("b"), sym("c")]]
            ]
        ], laws),
        xao_st_check_prog("bind-shadows-intvar", "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                vec![
                    sym("bind"),
                    vec![sym("x"), sym("y")],
                    vec![sym("values"), "a", 1],
                    vec![sym("fx+"), sym("x"), 0]
                ]
            ]
        ], laws),
        xao_st_check_prog("bind-preserves-outer-intvar", "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("bind"), vec![sym("a"), sym("b")], vec![sym("values"), 1, 2], sym("x")]
            ]
        ], laws),
        xao_st_check_prog("match-pat-shadows-intvar", "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")], vec![sym("p"), sym("any")]],
                vec![
                    sym("match"),
                    sym("p"),
                    vec![vec![sym("cons"), sym("x"), sym("y")], vec![sym("fx+"), sym("x"), 0]],
                    vec![sym("_"), 0]
                ]
            ]
        ], laws),
        xao_st_check_prog("let-shadow-kills-intvar", "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                vec![sym("let"), vec![vec![sym("x"), "str"]], vec![sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("recv-match-pat-kills-intvar", "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                sym("!actors"),
                vec![sym("recv-match"), vec![sym("x"), vec![sym("fx+"), sym("x"), 0]]]
            ]
        ], laws),
        xao_all_pass(
            xao_st_check_prog("fix-result-exact-arity-3arg-kept", "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))", vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), sym("i64")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("y"), vec![sym("fx+"), sym("a"), 1, 2]]],
                        vec![sym("fx*"), sym("y"), 0]
                    ]
                ]
            ], laws),
            xao_st_check_prog("fix-result-exact-arity-2arg-opt", "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))", vec![
                vec![
                    sym("def"),
                    sym("f"),
                    vec![vec![sym("a"), sym("i64")]],
                    vec![sym("let"), vec![vec![sym("y"), vec![sym("fx+"), sym("a"), 1]]], 0]
                ]
            ], laws)
        ),
        xao_st_check_prog("data-variant-top-shadow", "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))", vec![
            vec![sym("data"), sym("foo"), vec![sym("car"), vec![sym("x"), sym("i64")]]],
            vec![sym("def"), sym("f"), vec![sym("a")], vec![sym("car"), vec![sym("cons"), sym("a"), 1]]]
        ], laws),
        xao_st_check_prog("letstar-bind-verify-int", "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("let*"), vec![vec![sym("a"), sym("x")], vec![sym("b"), sym("a")]], sym("b")]
            ]
        ], laws),
        xao_st_check_prog("list-param-rev-rev-kept", "(def f ((xs list)) (reverse (reverse xs)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("xs"), sym("list")]],
                vec![sym("reverse"), vec![sym("reverse"), sym("xs")]]
            ]
        ], laws),
        xao_st_check_prog("list-param-append-nil-kept", "(def f ((xs list)) (append xs nil))", vec![vec![sym("def"), sym("f"), vec![vec![sym("xs"), sym("list")]], vec![sym("append"), sym("xs"), None]]], laws),
        xao_st_check_prog("unchecked-let-ann-kept", "(def f () (let (((x i64) \"boom\")) (fx* x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                None,
                vec![sym("let"), vec![vec![vec![sym("x"), sym("i64")], "boom"]], vec![sym("fx*"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("unchecked-letstar-ann-kept", "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                None,
                vec![sym("let*"), vec![vec![vec![sym("x"), sym("i64")], "boom"]], vec![sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("unchecked-lambda-ann-kept", "(def f () (lambda ((x i64)) (fx* x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                None,
                vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], vec![sym("fx*"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("lambda-param-kills-intvar", "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                vec![sym("funcall"), vec![sym("lambda"), vec![sym("x")], vec![sym("fx+"), sym("x"), 0]], "s"]
            ]
        ], laws),
        xao_st_check_prog("letstar-shadow-kills-outer-intvar", "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                None,
                vec![sym("let*"), vec![vec![sym("x"), 1], vec![sym("x"), "s"]], vec![sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        {
            let t1 = xao_verify_rewrite(
                vec![sym("fx+"), vec![sym("fx/"), 1, 0], vec![sym("car"), 5]],
                vec![sym("fx+"), vec![sym("car"), 5], vec![sym("fx/"), 1, 0]],
                vec![
                    vec![
                        vec![sym("fx+"), vec![sym("fx/"), 1, 0], vec![sym("car"), 5]],
                        vec![sym("fx+"), vec![sym("car"), 5], vec![sym("fx/"), 1, 0]],
                        sym("fxadd-comm"),
                        sym("fwd")
                    ]
                ],
                laws
            );
            let t2 = xao_verify_rewrite(
                vec![sym("+"), vec![sym("len"), 5], vec![sym("car"), 5]],
                vec![sym("+"), vec![sym("car"), 5], vec![sym("len"), 5]],
                vec![
                    vec![
                        vec![sym("+"), vec![sym("len"), 5], vec![sym("car"), 5]],
                        vec![sym("+"), vec![sym("car"), 5], vec![sym("len"), 5]],
                        sym("add-comm"),
                        sym("fwd")
                    ]
                ],
                laws
            );
            let ok = (t1.is_none() && t2.is_none());
            xao_st_report("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands")
        },
        xao_st_check_prog("allowbig-struct-ret-int-not-fix", "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))", vec![
            vec![sym("defstruct"), sym("pair2"), vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            vec![
                sym("def"),
                sym("mk"),
                vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
                sym("->"),
                sym("pair2"),
                vec![sym("make-pair2"), vec![sym("fx+"), sym("x"), 0], vec![sym("fx*"), sym("y"), 0]]
            ]
        ], laws),
        xao_st_check_prog("int-result-exact-arity-len-kept", "(def f (x) (let ((y (len x 1))) (fx+ y 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym("x")],
                vec![sym("let"), vec![vec![sym("y"), vec![sym("len"), sym("x"), 1]]], vec![sym("fx+"), sym("y"), 0]]
            ]
        ], laws),
        {
            let imp_let = cons(sym("let"), cons(cons(vec![sym("x"), vec![sym("print"), 1]], sym("bad")), vec![1]));
            xao_st_report("improper-let-impure", xao_pure_expr_p(imp_let).is_none(), "improper let rejected as impure")
        },
        xao_st_check_prog("match-pattern-preserved", "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym("p")],
                vec![
                    sym("match"),
                    sym("p"),
                    vec![vec![sym("cons"), vec![sym("fx+"), 1, 0], sym("y")], 5],
                    vec![sym("_"), 0]
                ]
            ]
        ], laws),
        {
            let sh = xao_collect_top_shadow(
                vec![vec![sym("defstruct"), sym("mybox"), vec![sym("val"), sym("i64")]]],
                HashMap::new()
            );
            let ok = (
                sh.contains_key(sym("mybox")) &&
                (
                    sh.contains_key(sym("make-mybox")) &&
                    (
                        sh.contains_key(sym("mybox-p")) &&
                        (sh.contains_key(sym("mybox-val")) && sh.contains_key(sym("mybox-with-val")))
                    )
                )
            );
            xao_st_report("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed")
        },
        xao_st_check_prog("shadow-t-if-true-kept", "(def f (t) (if t 1 2))", vec![vec![sym("def"), sym("f"), vec![true], vec![sym("if"), true, 1, 2]]], laws),
        xao_st_check_prog("shadow-nil-append-kept", "(def f (nil) (append nil (list 1)))", vec![vec![sym("def"), sym("f"), vec![None], vec![sym("append"), None, vec![sym("list"), 1]]]], laws)
    )
}

/// t1: macro-call guard, custom-law honesty
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_macro_guard_and_laws(laws: Val) -> Val {
    let src1 = concat("(defmacro nm (x) (if (pairp x) (len x) -1))", "(defmacro qq (x) (quasiquote (quote (unquote x))))", "(def f ((x i64)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))", "(def g ((x i64)) (fx+ x 0))");
    let exp1 = vec![
        vec![
            sym("defmacro"),
            sym("nm"),
            vec![sym("x")],
            vec![sym("if"), vec![sym("pairp"), sym("x")], vec![sym("len"), sym("x")], -1]
        ],
        vec![
            sym("defmacro"),
            sym("qq"),
            vec![sym("x")],
            vec![sym("quasiquote"), vec![sym("quote"), vec![sym("unquote"), sym("x")]]]
        ],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            vec![
                sym("list"),
                vec![sym("nm"), vec![sym("fx+"), 1, 2]],
                vec![sym("qq"), vec![sym("fx+"), sym("x"), 0]],
                vec![sym("fx+"), sym("x"), 0]
            ]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("i64")]], sym("x")]
    ];
    let p1 = xao_parse_lisp(src1);
    let r1 = if head(p1).is_none() {
        None
    } else {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p1), laws, 4, 250, None, ".");
            (of == exp1)
        }
    };
    let a1 = xao_st_report("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim");
    let src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))";
    let exp2 = vec![
        vec![sym("import"), sym("nosuchmod")],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("int")]],
            vec![sym("mystery"), vec![sym("fx+"), 1, 2]]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("int")]], vec![sym("fx+"), sym("x"), 0]]
    ];
    let p2 = xao_parse_lisp(src2);
    let r2 = if head(p2).is_none() {
        None
    } else {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p2), laws, 4, 250, None, ".");
            ((of == exp2) && ((al_at(sv, 1) == 0) && ((al_at(sv, 2) == 0) && cr.is_none())))
        }
    };
    let a2 = xao_st_report("unresolved-import-unknown-head-kept", r2, "unresolved import fails closed (unknown heads and builtins kept verbatim)");
    let bad = xao_parse_law_forms(vec![vec![sym("law"), sym("bad-inc"), vec![sym("x")], vec![sym("+"), sym("x"), 1], sym("x")]]);
    let a3 = xao_st_report("custom-law-differential-reject", head(bad).is_none(), "(law bad (x) (+ x 1) x) rejected");
    let good = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("dsq-t1"),
                vec![sym("x")],
                vec![sym("+"), vec![sym("*"), sym("x"), 2], vec![sym("*"), sym("x"), 2]],
                vec![sym("*"), sym("x"), 4]
            ]
        ]
    );
    let r4 = if head(good).is_none() {
        None
    } else {
        {
            let p4 = xao_parse_lisp("(def f ((x i64)) -> i64 (+ (* x 2) (* x 2)))");
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p4), xao_append_fast(laws, tail(good)), 4, 250, None, ".");
            ((al_at(sv, 1) == 1) && ((al_at(sv, 2) == 0) && (al_at(sv, 5) == 1)))
        }
    };
    let a4 = xao_st_report("custom-law-rewrite-not-counted-verified", r4, "rewritten=1 verified=0 unverified_custom=1");
    let src5 = concat("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))", "(gen dm)", "(def f ((x int)) (dm (+ x 0)))", "(def g ((x int)) (+ x 0))");
    let exp5 = vec![
        vec![
            sym("defmacro"),
            sym("gen"),
            vec![sym("name")],
            vec![
                sym("quasiquote"),
                vec![
                    sym("defmacro"),
                    vec![sym("unquote"), sym("name")],
                    vec![sym("x")],
                    vec![sym("quasiquote"), vec![sym("quote"), vec![sym("unquote"), sym("x")]]]
                ]
            ]
        ],
        vec![sym("gen"), sym("dm")],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("int")]],
            vec![sym("dm"), vec![sym("+"), sym("x"), 0]]
        ],
        vec![sym("def"), sym("g"), vec![vec![sym("x"), sym("int")]], vec![sym("+"), sym("x"), 0]]
    ];
    let p5 = xao_parse_lisp(src5);
    let r5 = if head(p5).is_none() {
        None
    } else {
        {
            let (of, sv, cr) = xao_optimize_program_guarded(tail(p5), laws, 4, 250, true, ".");
            (
                (of == exp5) &&
                ((al_at(sv, 0) == 2) && ((al_at(sv, 1) == 0) && ((al_at(sv, 2) == 0) && cr.is_none())))
            )
        }
    };
    let a5 = xao_st_report("macro-generated-macro-args-not-rewritten", r5, "a top-level macro call fails closed: every def kept, no Lean records");
    let bigl = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("bigonly"),
                vec![sym("x")],
                vec![sym("fxand"), vec![sym("*"), sym("x"), sym("x")], 1024],
                0
            ]
        ]
    );
    let a6 = xao_st_report("custom-law-big-values-rejected", head(bigl).is_none(), "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)");
    let fxw = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("fxwrap"),
                vec![sym("x")],
                vec![sym("fx*"), sym("x"), sym("x")],
                vec![sym("*"), sym("x"), sym("x")]
            ]
        ]
    );
    let a7 = xao_st_report("custom-law-fx-wrap-semantics", head(fxw).is_none(), "fx* wraps at 61 bits, * does not");
    let okl = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("fxcomm2"),
                vec![sym("x"), sym("y")],
                vec![sym("fx*"), sym("x"), sym("y")],
                vec![sym("fx*"), sym("y"), sym("x")]
            ],
            vec![
                sym("law"),
                sym("adist"),
                vec![sym("x"), sym("y"), sym("z")],
                vec![sym("*"), sym("x"), vec![sym("+"), sym("y"), sym("z")]],
                vec![sym("+"), vec![sym("*"), sym("x"), sym("y")], vec![sym("*"), sym("x"), sym("z")]]
            ]
        ]
    );
    let a8 = xao_st_report("custom-law-valid-accepted", (!head(okl).is_none()), "valid fx/generic laws accepted");
    let lenl = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("lenlaw"),
                vec![sym("x")],
                vec![sym("len"), sym("x")],
                vec![sym("len"), sym("x")]
            ]
        ]
    );
    let a9 = xao_st_report("custom-law-unsupported-op-noted", ((!head(lenl).is_none()) && (xao_ls_unsupported(xao_law_lhs(head(tail(lenl)))) == "len")), "laws with unevaluable operators are reported as unchecked");
    if al_truthy(&(a1)) {
        if al_truthy(&(a2)) {
            if al_truthy(&(a3)) {
                if al_truthy(&(a4)) {
                    if al_truthy(&(a5)) {
                        if al_truthy(&(a6)) {
                            if al_truthy(&(a7)) {
                                if al_truthy(&(a8)) {
                                    if al_truthy(&(a9)) {
                                        xao_st_check_prog("quasiquote-template-kept", "(def f ((x i64)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))", vec![
                                            vec![
                                                sym("def"),
                                                sym("f"),
                                                vec![vec![sym("x"), sym("i64")]],
                                                vec![
                                                    sym("list"),
                                                    vec![
                                                        sym("quasiquote"),
                                                        vec![sym("a"), vec![sym("unquote"), vec![sym("fx+"), sym("x"), 0]], vec![sym("fx+"), 1, 2]]
                                                    ],
                                                    sym("x")
                                                ]
                                            ]
                                        ], laws)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
// local
fn xao_st_extraction_cost_overflow() -> bool {
    let max_cost = 1152921504606846975;
    let args = vec![0, 0];
    let slots: Vec<i64> = vec![-1; (4) as usize]; // !unique
    let slots_2: Vec<i64> = map_put(slots, 0, max_cost); // !unique
    let sparse: XaoUniqSparseCosts = map_put(HashMap::new(), 0, cons(max_cost, 0));
    let d = xao_cost_relax_all(
        None,
        None,
        None,
        1,
        1,
        args,
        10,
        HashMap::new(),
        slots_2,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None,
        1
    );
    let s = xao_cost_relax_sparse(
        None,
        None,
        None,
        1,
        1,
        args,
        10,
        HashMap::new(),
        sparse,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None,
        1
    );
    ((xao_cost_best_nid(d, 1) == -1) && (!s.contains_key(1)))
}

/// Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
// !caps: !io
pub fn xao_st_test_emit_lean_proof(laws: Val) -> Val {
    let src = concat("(def calc ((a i64) (b i64) (c i64)) -> i64\n", "  (let* ((p (+ (* a b) (* a c)))\n", "         (q (- (+ p b) p))\n", "         (s (fx* a 8))\n", "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n", "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n", "    (+ p (+ q d))))\n", "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n", "(def app-id ((x i64)) -> i64 (fx- x x))\n", "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n", "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n");
    let pres = xao_parse_lisp(src);
    let cond_src = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n";
    let pres_cond = xao_parse_lisp(cond_src);
    if (head(pres).is_none() || head(pres_cond).is_none()) {
        xao_st_report("emit-lean-proof-cert", None, "parse failed")
    } else {
        let (_oforms, sv, crecs) = xao_optimize_program_cert(tail(pres), laws, 4, 250);
        let (oforms_c, sv_c, _crecs_c) = xao_optimize_program_cert(tail(pres_cond), laws, 4, 250);
        let (_oforms_nc, _dc_nc, rcnt_nc, _vc_nc, _on_nc, _nn_nc) = xao_optimize_program(tail(pres_cond), laws, 4, 250);
        let rcnt = al_at(sv, 1);
        let vcnt = al_at(sv, 2);
        let lean_txt = xao_emit_lean_proof_text(crecs, laws);
        let has_imp = xao_str_contains_p(lean_txt, "import alien_opt_rules");
        let has_ns = xao_str_contains_p(lean_txt, "namespace AlienOptCert");
        let has_man = xao_str_contains_p(lean_txt, "theorem opt_cert_laws_certified");
        let has_calc = xao_str_contains_p(lean_txt, "theorem opt_calc_v_sound");
        let has_dead = xao_str_contains_p(lean_txt, "theorem opt_dead_br_sound");
        let has_app = xao_str_contains_p(lean_txt, "theorem opt_app_id_sound");
        let has_slet = if al_truthy(&(xao_str_contains_p(lean_txt, "theorem opt_strict_let_sound (p_x : OptVal)"))) {
            if al_truthy(&(xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"))) {
                xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
            } else {
                None
            }
        } else {
            None
        };
        let has_hy = xao_str_contains_p(
            lean_txt,
            "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)"
        );
        let has_ax = xao_str_contains_p(lean_txt, "#print axioms opt_calc_v_sound");
        let no_sorry = (
            (!(al_truthy(&(xao_str_contains_p(lean_txt, "sorry"))))) &&
            (
                (!(al_truthy(&(xao_str_contains_p(lean_txt, "admit"))))) &&
                (!(al_truthy(&(xao_str_contains_p(lean_txt, "axiom ")))))
            )
        );
        let cond_reverted = (
            (oforms_c == tail(pres_cond)) &&
            ((al_at(sv_c, 1) == 0) && ((al_at(sv_c, 2) == 0) && (rcnt_nc == 1)))
        );
        let pass = if (rcnt == 5) {
            if (vcnt == 5) {
                if al_truthy(&(has_imp)) {
                    if al_truthy(&(has_ns)) {
                        if al_truthy(&(has_man)) {
                            if al_truthy(&(has_calc)) {
                                if al_truthy(&(has_dead)) {
                                    if al_truthy(&(has_app)) {
                                        if al_truthy(&(has_slet)) {
                                            if al_truthy(&(has_hy)) {
                                                if al_truthy(&(has_ax)) {
                                                    if al_truthy(&(no_sorry)) {
                                                        (if al_truthy(&(cond_reverted)) { xao_st_extraction_cost_overflow() } else { None })
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xao_st_report("emit-lean-proof-cert", pass, if al_truthy(&(pass)) {
            concat("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, ", lean_txt.len().to_string(), " B)")
        } else {
            "FAILED Lean 4 certificate generation checks"
        })
    }
}

/// Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
// !caps: !io
pub fn xao_st_test_sprint234(laws: Val) -> Val {
    let vec_ops_ok = if al_truthy(&(xao_proper_list_all_p(
            vec![
                sym("f32-vec-make"),
                sym("f32-vec-from-list"),
                sym("f32-vecp"),
                sym("f32-vec-len"),
                sym("f32-vec-ref"),
                sym("f32-vec-set"),
                sym("f32-vec-dot"),
                sym("f32-vec-add"),
                sym("f32-vec-scale"),
                sym("f32-vec-sum"),
                sym("i32-vec-make"),
                sym("i32-vec-from-list"),
                sym("i32-vecp"),
                sym("i32-vec-len"),
                sym("i32-vec-ref"),
                sym("i32-vec-set"),
                sym("i32-vec-add"),
                sym("i32-vec-dot"),
                sym("i32-vec-sum"),
                sym("u8-vec-make"),
                sym("u8-vec-from-list"),
                sym("u8-vecp"),
                sym("u8-vec-len"),
                sym("u8-vec-ref"),
                sym("u8-vec-set"),
                sym("u8-vec-find"),
                sym("u8-vec-sum")
            ],
            (|op| {
                xao_pure_op_p(op)
            })
        ))) {
        if al_truthy(&(xao_pure_expr_p(vec![sym("f32-vec-dot"), sym("a"), sym("b")]))) {
            if al_truthy(&(xao_pure_expr_p(vec![sym("i32-vec-sum"), sym("v")]))) {
                if al_truthy(&(xao_pure_expr_p(vec![sym("u8-vec-find"), sym("buf"), 65, 0]))) {
                    if al_truthy(&(xao_pure_expr_p(vec![sym("with-arena"), vec![sym("+"), sym("x"), 0]]))) {
                        if (xao_pure_expr_p(vec![sym("with-arena"), vec![sym("print"), 1]])).is_none() {
                            if (xao_pure_expr_p(vec![sym("recv-match"), vec![sym("_"), 1]])).is_none() {
                                if (xao_pure_expr_p(vec![sym("module"), sym("m")])).is_none() {
                                    if (xao_pure_expr_p(vec![sym("import"), sym("m")])).is_none() {
                                        if (xao_pure_expr_p(vec![sym("defvar"), sym("g"), 1])).is_none() {
                                            if (xao_pure_expr_p(vec![sym("setq"), sym("x"), 1])).is_none() {
                                                if (xao_pure_expr_p(vec![sym("while"), None, 1])).is_none() {
                                                    if al_truthy(&(xao_valid_cap_spec_p(sym("!dyn")))) {
                                                        if al_truthy(&(xao_valid_cap_spec_p(vec![sym("!io"), sym("!dyn")]))) {
                                                            (
                                                                xao_valid_cap_spec_p(sym("!pure")).is_none() &&
                                                                (xao_valid_cap_spec_p(vec![sym("!pure"), sym("!io")])).is_none()
                                                            )
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let t1 = xao_st_report("sp234-27vecs-and-purity", vec_ops_ok, "27 packed vecs + with-arena/recv-match/module/cap purity checks ok");
    let t2 = xao_st_check_opt("sp234-pred-if-same", vec![
        sym("let"),
        vec![vec![sym("c"), 1]],
        vec![sym("if"), sym("c"), vec![sym("f32-vecp"), sym("x")], vec![sym("f32-vecp"), sym("x")]]
    ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("f32-vecp"), sym("x")]], laws);
    let t3 = if al_truthy(&(xao_st_check_opt("sp234-partial-vec-cond-guarded", vec![sym("if"), vec![sym("f32-vec-ref"), sym("v"), 0], 1, 1], vec![sym("if"), vec![sym("f32-vec-ref"), sym("v"), 0], 1, 1], laws))) {
        if al_truthy(&(xao_st_check_opt("sp234-partial-vec-carcons-guarded", vec![sym("car"), vec![sym("cons"), 1, vec![sym("f32-vec-ref"), sym("v"), 0]]], vec![sym("car"), vec![sym("cons"), 1, vec![sym("f32-vec-ref"), sym("v"), 0]]], laws))) {
            xao_st_check_opt("sp234-partial-vec-ifsame-opt", vec![
                sym("let"),
                vec![vec![sym("c"), 1]],
                vec![
                    sym("if"),
                    sym("c"),
                    vec![sym("f32-vec-ref"), sym("v"), 0],
                    vec![sym("f32-vec-ref"), sym("v"), 0]
                ]
            ], vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("f32-vec-ref"), sym("v"), 0]], laws)
        } else {
            None
        }
    } else {
        None
    };
    let t4 = xao_st_check_opt("sp234-arena-recv-zero-guarded", vec![
        sym("list"),
        vec![sym("*"), vec![sym("with-arena"), vec![sym("print"), 1]], 0],
        vec![sym("*"), vec![sym("recv-match"), vec![sym("x"), sym("x")]], 0]
    ], vec![
        sym("list"),
        vec![sym("*"), vec![sym("with-arena"), vec![sym("print"), 1]], 0],
        vec![sym("*"), vec![sym("recv-match"), vec![sym("x"), sym("x")]], 0]
    ], laws);
    let prog_src = concat("(data (Option a) (None) (Some (val a)))\n", "(struct (Box a) (val a))\n", "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (with-arena\n", "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n", "      (fx+ x 0))))\n", "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n", "  (match o\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((Some v) (fx+ v 0))\n", "    (None 0)))\n", "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n", "  (funcall f (fx+ x 0)))\n", "(def recv-opt ((k i64)) -> i64 !actors\n", "  (recv-match\n", "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n", "    ((:after (fx+ 10 5)) (fx+ k 0))))\n", "(module Geo\n", "  (export norm2 Box make-box)\n", "  (import Extra :only (helper) :as ex)\n", "  (struct (Box a) (val a))\n", "  (def norm2 ((x i64)) -> i64\n", "    (fx+ x 0)))\n");
    let exp_forms = vec![
        vec![
            sym("data"),
            vec![sym("option"), sym("a")],
            vec![sym("none")],
            vec![sym("some"), vec![sym("val"), sym("a")]]
        ],
        vec![sym("struct"), vec![sym("box"), sym("a")], vec![sym("val"), sym("a")]],
        vec![
            sym("def"),
            sym("ref-caps"),
            vec![vec![sym("x"), sym("i64"), vec![sym(">"), sym("x"), 0]], vec![sym("v"), sym("!f32-vec")]],
            sym("->"),
            vec![sym("i64"), vec![sym(">="), sym("result"), 0]],
            vec![sym("!io"), sym("!fs-ro")],
            vec![
                sym("with-arena"),
                vec![
                    sym("let"),
                    vec![vec![vec![sym("tmp"), sym("!i32-vec")], vec![sym("i32-vec-make"), 2, 0]]],
                    sym("x")
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("match-when-opt"),
            vec![vec![sym("o"), vec![sym("option"), sym("i64")]], vec![sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("match"),
                sym("o"),
                vec![vec![sym("some"), sym("v")], sym(":when"), vec![sym(">"), sym("k"), 0], sym("k")],
                vec![vec![sym("some"), sym("v")], vec![sym("fx+"), sym("v"), 0]],
                vec![sym("none"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("dyn-call"),
            vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64")]], vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("!io"), sym("!dyn")],
            vec![sym("funcall"), sym("f"), sym("x")]
        ],
        vec![
            sym("def"),
            sym("recv-opt"),
            vec![vec![sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!actors"),
            vec![
                sym("recv-match"),
                vec![vec![sym("some"), sym("v")], sym(":when"), vec![sym(">"), sym("k"), 0], sym("k")],
                vec![vec![sym(":after"), 15], sym("k")]
            ]
        ],
        vec![
            sym("module"),
            sym("geo"),
            vec![sym("export"), sym("norm2"), sym("box"), sym("make-box")],
            vec![sym("import"), sym("extra"), sym(":only"), vec![sym("helper")], sym(":as"), sym("ex")],
            vec![sym("struct"), vec![sym("box"), sym("a")], vec![sym("val"), sym("a")]],
            vec![sym("def"), sym("norm2"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ]
    ];
    let t5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", prog_src, exp_forms, laws);
    let mod_sh_src = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))";
    let mod_sh_exp = vec![
        vec![
            sym("module"),
            sym("m"),
            vec![sym("export"), sym("f"), sym("car")],
            vec![sym("def"), sym("car"), vec![sym("p")], sym("p")],
            vec![sym("def"), sym("f"), vec![sym("a")], vec![sym("car"), vec![sym("cons"), sym("a"), 1]]]
        ]
    ];
    let t6 = xao_st_check_prog("sp234-module-local-shadow", mod_sh_src, mod_sh_exp, laws);
    let imp_sh_src = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))";
    let imp_sh_exp = vec![
        vec![
            sym("module"),
            sym("m"),
            vec![sym("export"), sym("car")],
            vec![sym("def"), sym("car"), vec![sym("p")], sym("p")]
        ],
        vec![sym("import"), sym("m")],
        vec![sym("def"), sym("f"), vec![sym("a")], vec![sym("car"), vec![sym("cons"), sym("a"), 1]]]
    ];
    let t6b = xao_st_check_prog("sp234-import-shadow", imp_sh_src, imp_sh_exp, laws);
    let sh_gen = xao_collect_top_shadow(
        vec![
            vec![sym("struct"), vec![sym("box"), sym("a")], vec![sym("val"), sym("a")]],
            vec![
                sym("data"),
                vec![sym("opt"), sym("a")],
                vec![sym("n")],
                vec![sym("s"), vec![sym("v"), sym("a")]]
            ],
            vec![sym("module"), sym("q"), vec![sym("def"), sym("h"), vec![sym("x")], sym("x")]]
        ],
        HashMap::new()
    );
    let sh_ok = (
        sh_gen.contains_key(sym("box")) &&
        (
            sh_gen.contains_key(sym("make-box")) &&
            (
                sh_gen.contains_key(sym("box-val")) &&
                (
                    sh_gen.contains_key(sym("opt")) &&
                    (
                        sh_gen.contains_key(sym("opt-p")) &&
                        (sh_gen.contains_key(sym("s-v")) && sh_gen.contains_key(sym("q/h")))
                    )
                )
            )
        )
    );
    let t7 = xao_st_report("sp234-generic-and-mod-shadow", sh_ok, "generic Box/Opt and module shadows collected");
    let else_src = concat("(data Wrapper (WrapElse (item any)))\n", "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n");
    let else_exp = vec![
        vec![sym("data"), sym("wrapper"), vec![sym("wrapelse"), vec![sym("item"), sym("any")]]],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("else"), sym("i64")]],
            vec![
                sym("match"),
                vec![sym("wrapelse"), "s"],
                vec![vec![sym("wrapelse"), sym("else")], vec![sym("fx*"), sym("else"), 0]],
                vec![sym("else"), sym("else")]
            ]
        ]
    ];
    let t8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", else_src, else_exp, laws);
    if al_truthy(&(t1)) {
        if al_truthy(&(t2)) {
            if al_truthy(&(t3)) {
                if al_truthy(&(t4)) {
                    if al_truthy(&(t5)) {
                        if al_truthy(&(t6)) {
                            (if al_truthy(&(t6b)) { (if al_truthy(&(t7)) { t8 } else { None }) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
// !caps: !io
pub fn xao_st_test_parallel_parity(laws: Val) -> Val {
    let top_src = concat("(struct (Pair2 a) (fst a) (snd a))\n", "(def p0 ((x i64)) -> i64 (fx+ x 0))\n", "(def- p1 ((x i64)) -> i64 (fx* x 1))\n", "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n", "(def p3 ((x i64)) -> i64 (fx* x 8))\n", "(def p4 ((x i64)) -> i64 (fx- x x))\n", "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n", "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n", "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n", "(module SubMod\n", "  (export m0 m1)\n", "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def m1 ((x i64)) -> i64 (fx* x 4))\n", "  (def m2 ((x i64)) -> i64 (fx- x x))\n", "  (def m3 ((x i64)) -> i64 (fx* x 0))\n", "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n", "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n", "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n", "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n", "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n");
    let mod_src = concat("(module BigMod\n", "  (export b0 b1)\n", "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n", "  (def b1 ((x i64)) -> i64 (fx* x 1))\n", "  (def b2 ((x i64)) -> i64 (fx* x 8))\n", "  (def b3 ((x i64)) -> i64 (fx- x x))\n", "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n", "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n", "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n", "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n");
    let pres1 = xao_parse_lisp(top_src);
    let pres2 = xao_parse_lisp(mod_src);
    if (head(pres1).is_none() || head(pres2).is_none()) {
        xao_st_report("parallel-pmap-vec-parity", None, "parse failed")
    } else {
        let f1 = tail(pres1);
        let f2 = tail(pres2);
        let imp1 = xao_find_impure_defuns(f1);
        let sh1 = xao_collect_top_shadow(f1, HashMap::new());
        let imp2 = xao_find_impure_defuns(f2);
        let sh2 = xao_collect_top_shadow(f2, HashMap::new());
        let bmap = xao_builtin_law_names_map();
        let (par_of1, par_sv1, par_cr1) = xao_optimize_program_cert(f1, laws, 4, 250);
        let (seq_of1, seq_cnt1, seq_cr1) = xao_opt_program_seq_loop(f1, laws, 4, 250, imp1, sh1, true, bmap, None, None, None, 0, 0, 0);
        let (par_of2, par_sv2, par_cr2) = xao_optimize_program_cert(f2, laws, 4, 250);
        let (seq_of2, seq_cnt2, seq_cr2) = xao_opt_program_seq_loop(f2, laws, 4, 250, imp2, sh2, true, bmap, None, None, None, 0, 0, 0);
        let (par_of3, _dc3, rc3, vc3, on3, nn3) = xao_optimize_program(f1, laws, 4, 250);
        let lean_p1 = xao_emit_lean_proof_text(par_cr1, laws);
        let lean_s1 = xao_emit_lean_proof_text(seq_cr1, laws);
        let lean_p2 = xao_emit_lean_proof_text(par_cr2, laws);
        let lean_s2 = xao_emit_lean_proof_text(seq_cr2, laws);
        let task0 = xao_opt_one_form_task(
            vec![
                sym("def"),
                sym("t0"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), sym("x"), 0]
            ],
            laws,
            4,
            250,
            None,
            HashMap::new(),
            true,
            bmap
        );
        let pass = (
            (par_of1 == seq_of1) &&
            (
                (al_at(par_sv1, 0) == al_at(seq_cnt1, 0)) &&
                (
                    (al_at(par_sv1, 1) == al_at(seq_cnt1, 1)) &&
                    (
                        (al_at(par_sv1, 2) == al_at(seq_cnt1, 2)) &&
                        (
                            (lean_p1 == lean_s1) &&
                            (
                                (par_of2 == seq_of2) &&
                                (
                                    (al_at(par_sv2, 0) == al_at(seq_cnt2, 0)) &&
                                    (
                                        (al_at(par_sv2, 1) == al_at(seq_cnt2, 1)) &&
                                        (
                                            (al_at(par_sv2, 2) == al_at(seq_cnt2, 2)) &&
                                            (
                                                (lean_p2 == lean_s2) &&
                                                (
                                                    (al_at(par_sv1, 0) == 17) &&
                                                    (
                                                        (al_at(par_sv1, 1) == 15) &&
                                                        (
                                                            (rc3 == 16) &&
                                                            (
                                                                (vc3 == 16) &&
                                                                ((nn3 < on3) && ((!(par_of3 == par_of1)) && ((al_at(task0, 1) == 1) && (al_at(task0, 2) == 1))))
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
        xao_st_report("parallel-pmap-vec-parity", pass, if al_truthy(&(pass)) {
            "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity"
        } else {
            "FAILED parallel pmap-vec parity"
        })
    }
}

/// Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
/// vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
// !caps: (!io !fs !exec)
pub fn xao_st_test_encoding(laws: Val) -> Val {
    let e1 = xao_st_check_text("enc-user-f64-form-quoted", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n", laws);
    let e2 = xao_st_check_text("enc-dotted-float-tail", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n", laws);
    let e3 = xao_st_check_text("enc-vector-and-escapes", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n", laws);
    let e4 = xao_st_check_text("enc-string-mentions-sentinel", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n", laws);
    let e5 = xao_st_check_text("inf-literals-print-back", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n", laws);
    let e6 = xao_st_check_text("bar-escaped-bar-sentinel-text", "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)", "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n", laws);
    let e7 = xao_st_check_text("bar-escaped-bar-tilde-text", "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)", "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n", laws);
    let e8 = xao_st_check_text("bar-backslash-and-string-escapes", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n", laws);
    let q1 = xao_parse_program("(def f (x) (quote . b))");
    let q2 = xao_parse_program("(def f (x) '(quote . b))");
    let q3 = xao_st_report("quote-improper-clean-error", if head(q1).is_none() {
        (if (tail(q1) == "malformed quote: improper argument list") { head(q2) } else { None })
    } else {
        None
    }, (if head(q1).is_none() { tail(q1) } else { "malformed quote accepted" }));
    let g1 = xao_st_report("self-test-in-dir-guard", (
        xao_self_test_dir_ok_p("/tmp").is_none() &&
        (
            xao_self_test_dir_ok_p("/nonexistent-xyz-dir").is_none() &&
            xao_self_test_dir_ok_p("").is_none()
        )
    ), "world-writable, missing and empty dirs refused");
    let r1 = xao_parse_program("(def f (x) (a . b))");
    let r2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))");
    let r3 = xao_parse_program("(def f (x) (a . 1.5))");
    let p1 = if head(r1).is_none() {
        (if al_truthy(&(head(r2))) { head(r3).is_none() } else { None })
    } else {
        None
    };
    let u1 = xao_st_report("dotted-code-clean-error", p1, (if head(r1).is_none() { tail(r1) } else { "dotted code accepted" }));
    if al_truthy(&(e1)) {
        if al_truthy(&(e2)) {
            if al_truthy(&(e3)) {
                if al_truthy(&(e4)) {
                    if al_truthy(&(e5)) {
                        if al_truthy(&(e6)) {
                            if al_truthy(&(e7)) {
                                if al_truthy(&(e8)) {
                                    (if al_truthy(&(q3)) { (if al_truthy(&(g1)) { u1 } else { None }) } else { None })
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
/// print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
pub fn xao_rc_snippets() -> Val {
    vec![
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ]
}

/// Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
pub fn xao_rc_same(a: Val, b: Val) -> Val {
    ((a == b) && (format_program(a) == format_program(b)))
}

/// Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
// !caps: !try
pub fn xao_rc_check(txt: Val) -> Val {
    let b = xa_try(
        (|| {
            parse_lisp(txt)
        })
    );
    let m = xao_parse_lisp(txt);
    if al_eq(al_at(b, 0), sym("ok")) {
        if head(m).is_none() {
            "tool rejects input the compiler accepts"
        } else if al_truthy(&(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m))))) {
            None
        } else if (!(al_truthy(&(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m))))))) {
            "AST differs from the compiler's reader"
        } else {
            None
        }
    } else if al_truthy(&(head(m))) {
        "tool accepts input the compiler rejects"
    } else {
        None
    }
}

/// Run reader-parity checks across every snippet in the built-in edge-case corpus.
// !caps: !try
pub fn xao_rc_check_all(items: Val, i: Val) -> Val {
    if items.is_none() {
        None
    } else {
        let e = xao_rc_check(head(items));
        if e.is_none() {
            xao_rc_check_all(tail(items), al_wrap((i + 1)))
        } else {
            concat("snippet ", i.to_string(), ": ", e)
        }
    }
}

/// Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
// !caps: !fs-ro
pub fn xao_rc_corpus_path() -> Val {
    if (!sys_stat("tests/reader_corpus.aln").is_none()) {
        "tests/reader_corpus.aln"
    } else if (!sys_stat("../tests/reader_corpus.aln").is_none()) {
        "../tests/reader_corpus.aln"
    } else {
        None
    }
}

/// Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_reader_parity(laws: Val) -> Val {
    let e1 = xao_rc_check_all(xao_rc_snippets(), 0);
    let cp = xao_rc_corpus_path();
    let e2 = (if cp.is_none() { None } else { xao_rc_check(read_file(cp)) });
    let r1 = xao_st_check_text("bar-symbols-kept-in-print-back", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n", laws);
    let r2 = xao_st_check_text("bar-symbols-and-floats-with-opt", "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))", "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n", laws);
    let ok = (e1.is_none() && e2.is_none());
    if cp.is_none() {
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
    } else {
        print(concat((if e2.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-corpus ", cp, (if e2.is_none() { "" } else { concat(": ", e2) })));
    }
    print(concat((if e1.is_none() { "[PASS] " } else { "[FAIL] " }), "reader-snippets", (if e1.is_none() { "" } else { concat(": ", e1) })));
    (if al_truthy(&(ok)) { (if al_truthy(&(r1)) { r2 } else { None }) } else { None })
}

/// Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
// !caps: (!io !fs !try)
pub fn xao_st_test_r5_r4_soundness(laws: Val, tmp_dir: Val) -> Val {
    let mv_src = concat("(def ret2 () (values 10 20))\n", "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n", "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n", "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n", "(def f-tail () (append nil (ret2)))\n", "(def mv-vals () (append nil (values 1 2)))\n", "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n");
    let mv_exp = vec![
        vec![sym("def"), sym("ret2"), None, vec![sym("values"), 10, 20]],
        vec![
            sym("def"),
            sym("mv-append"),
            None,
            vec![
                sym("bind"),
                vec![sym("a"), sym("b")],
                vec![sym("append"), None, vec![sym("ret2")]],
                vec![sym("list"), sym("a"), sym("b")]
            ]
        ],
        vec![
            sym("def"),
            sym("mv-car-cons"),
            None,
            vec![
                sym("bind"),
                vec![sym("a"), sym("b")],
                vec![sym("car"), vec![sym("cons"), vec![sym("ret2")], 1]],
                vec![sym("list"), sym("a"), sym("b")]
            ]
        ],
        vec![
            sym("def"),
            sym("mv-cdr-cons"),
            None,
            vec![
                sym("bind"),
                vec![sym("a"), sym("b")],
                vec![sym("cdr"), vec![sym("cons"), 1, vec![sym("ret2")]]],
                vec![sym("list"), sym("a"), sym("b")]
            ]
        ],
        vec![sym("def"), sym("f-tail"), None, vec![sym("append"), None, vec![sym("ret2")]]],
        vec![sym("def"), sym("mv-vals"), None, vec![sym("append"), None, vec![sym("values"), 1, 2]]],
        vec![
            sym("def"),
            sym("sv-ok"),
            vec![sym("xs")],
            vec![sym("car"), vec![sym("cons"), vec![sym("append"), None, sym("xs")], 1]]
        ]
    ];
    let r5_5 = xao_st_check_prog("r5-5-mv-truncation-safe", mv_src, mv_exp, laws);
    let mac_src = concat("(module mymac\n", "  (export quote-it)\n", "  (defmacro quote-it (e) (list 'quote e)))\n", "(import mymac :as m)\n", "(def f () (m/quote-it (fx+ 1 2)))\n", "(def g () (mymac/quote-it (fx+ 1 2)))\n", "(def h ((x i64)) -> i64 (fx+ x 0))\n");
    let pmac = xao_parse_program(mac_src);
    let r5_6_ok = if al_truthy(&(head(pmac))) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pmac), laws, 4, 250, None, tmp_dir);
            (of == vec![
                vec![
                    sym("module"),
                    sym("mymac"),
                    vec![sym("export"), sym("quote-it")],
                    vec![
                        sym("defmacro"),
                        sym("quote-it"),
                        vec![sym("e")],
                        vec![sym("list"), vec![sym("quote"), sym("quote")], sym("e")]
                    ]
                ],
                vec![sym("import"), sym("mymac"), sym(":as"), sym("m")],
                vec![sym("def"), sym("f"), None, vec![sym("m/quote-it"), vec![sym("fx+"), 1, 2]]],
                vec![sym("def"), sym("g"), None, vec![sym("mymac/quote-it"), vec![sym("fx+"), 1, 2]]],
                vec![sym("def"), sym("h"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
            ])
        }
    } else {
        None
    };
    let r5_6 = xao_st_report("r5-6-inline-mod-macro-guard", r5_6_ok, if al_truthy(&(r5_6_ok)) {
        "inline module defmacro via m/quote-it and mymac/quote-it protected"
    } else {
        "inline module macro call was rewritten"
    });
    let _w1 = write_file(
        xao_path_join(tmp_dir, "r5extmod.aln"),
        "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
    );
    let _w2 = write_file(
        xao_path_join(tmp_dir, "r5midmod.aln"),
        "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
    );
    let _w3 = write_file(xao_path_join(tmp_dir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n");
    let _w4 = write_file(xao_path_join(tmp_dir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n");
    let ext_src = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
    let mid_src = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
    let cyc_src = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n";
    let pext = xao_parse_program(ext_src);
    let pmid = xao_parse_program(mid_src);
    let pcyc = xao_parse_program(cyc_src);
    let r5_7_ok = if al_truthy(&(head(pext))) {
        if al_truthy(&(head(pmid))) {
            if al_truthy(&(head(pcyc))) {
                {
                    let (of1, _sv1, _cr1) = xao_optimize_program_guarded(tail(pext), laws, 4, 250, None, tmp_dir);
                    let (of2, _sv2, _cr2) = xao_optimize_program_guarded(tail(pmid), laws, 4, 250, None, tmp_dir);
                    let (of3, _sv3, _cr3) = xao_optimize_program_guarded(tail(pcyc), laws, 4, 250, None, tmp_dir);
                    (
                        (of1 == vec![
                            vec![sym("import"), sym("r5extmod")],
                            vec![
                                sym("def"),
                                sym("f"),
                                None,
                                vec![sym("let"), vec![vec![sym("x"), vec![sym("char-code"), "a"]]], vec![sym("fx*"), sym("x"), 0]]
                            ]
                        ]) &&
                        (
                            (of2 == vec![
                                vec![sym("import"), sym("r5midmod")],
                                vec![
                                    sym("def"),
                                    sym("g"),
                                    None,
                                    vec![sym("let"), vec![vec![sym("x"), vec![sym("char-code"), "a"]]], vec![sym("fx*"), sym("x"), 0]]
                                ]
                            ]) &&
                            (of3 == vec![
                                vec![sym("import"), sym("r5cyca")],
                                vec![
                                    sym("def"),
                                    sym("h"),
                                    None,
                                    vec![sym("let"), vec![vec![sym("x"), vec![sym("char-code"), "a"]]], vec![sym("fx*"), sym("x"), 0]]
                                ]
                            ])
                        )
                    )
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r5_7 = xao_st_report("r5-7-external-import-shadow", r5_7_ok, if al_truthy(&(r5_7_ok)) {
        "direct, transitive, and cyclic bare external import exports shadow builtin tables"
    } else {
        "external import export failed to shadow char-code"
    });
    let c1 = concat("(def main () !io (print (str '|a", bytes_byte(1), "%f64pinf|)) (print (str '|a", bytes_byte(12), "%f64~x|)) (print (str '|", bytes_byte(31), "%f64ninf|)))");
    let pc1 = xao_parse_program(c1);
    let r4_5_ok = if al_truthy(&(head(pc1))) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pc1), laws, 4, 250, None, tmp_dir);
            let out = xao_format_out(of);
            let re = xao_parse_program(out);
            if al_truthy(&(head(re))) {
                ((tail(re) == tail(pc1)) && (!(al_truthy(&(xao_str_contains_p(out, "1e999"))))))
            } else {
                None
            }
        }
    } else {
        None
    };
    let r4_5 = xao_st_report("r4-5-ctrl-byte-f64-symbol", r4_5_ok, if al_truthy(&(r4_5_ok)) {
        "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact"
    } else {
        "control byte symbol was corrupted"
    });
    let t_bad = (
        (head(xao_parse_program("(def f () (->>))"))).is_none() &&
        (
            (head(xao_parse_program("(def f (x) (->> x (and t)))"))).is_none() &&
            (
                (head(xao_parse_program("(def f (x) (->> x nil))"))).is_none() &&
                (
                    (head(xao_parse_program("(def f (x) (->> x 1.5))"))).is_none() &&
                    (
                        (head(xao_parse_program("(def f (x) (->> x 42))"))).is_none() &&
                        (
                            (head(xao_parse_program("(def f (x) (->> x (nil 1)))"))).is_none() &&
                            (
                                (head(xao_parse_program("(def f () (|-\\>\\>|))"))).is_none() &&
                                (
                                    (head(xao_parse_program("(def f (x) (|-\\>\\>| x if))"))).is_none() &&
                                    (
                                        (head(xao_parse_program("(def f () `#(,(->>)))"))).is_none() &&
                                        (
                                            (head(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))"))).is_none() &&
                                            (
                                                (head(xao_parse_program("(def f () ``(a ,,(->>)))"))).is_none() &&
                                                (head(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))"))).is_none()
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
    let t_good = if al_truthy(&(head(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))")))) {
        if al_truthy(&(head(xao_parse_program("(def f (x) (->> x))")))) {
            if al_truthy(&(head(xao_parse_program("(def f (t) (->> 1 t))")))) {
                if al_truthy(&(head(xao_parse_program("(def g (t) (->> 1 (t 2)))")))) {
                    if al_truthy(&(head(xao_parse_program("(def f () '(->>))")))) {
                        if al_truthy(&(head(xao_parse_program("(def f () '(->> x t))")))) {
                            if al_truthy(&(head(xao_parse_program("(def f () #((->>)))")))) {
                                if al_truthy(&(head(xao_parse_program("(def f () ``(a ,(->>)))")))) {
                                    if al_truthy(&(head(xao_parse_program("(def f () `#((->>)))")))) {
                                        head(xao_parse_program("(def f () ``#(,(->>)))"))
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r4_13 = xao_st_report("r4-13-thread-shape-parity", (if al_truthy(&(t_bad)) { t_good } else { None }), if (al_truthy(&(t_bad)) && al_truthy(&(t_good))) {
        "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)"
    } else {
        concat("t-bad=", (if al_truthy(&(t_bad)) { "ok" } else { "FAIL" }), " t-good=", (if al_truthy(&(t_good)) { "ok" } else { "FAIL" }))
    });
    if al_truthy(&(r5_5)) {
        if al_truthy(&(r5_6)) {
            (if al_truthy(&(r5_7)) { (if al_truthy(&(r4_5)) { r4_13 } else { None }) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
// !caps: (!io !fs !try)
pub fn xao_st_test_w2c(laws: Val, tmp_dir: Val) -> Val {
    let r1 = xao_st_w2c_type_decls(laws, tmp_dir);
    let r2 = xao_st_w2c_gen_headers(laws, tmp_dir);
    let r3 = xao_st_w2c_containers(laws, tmp_dir);
    let r4 = xao_st_w2c_stdlib_helpers(laws, tmp_dir);
    if al_truthy(&(r1)) {
        (if al_truthy(&(r2)) { (if al_truthy(&(r3)) { r4 } else { None }) } else { None })
    } else {
        None
    }
}

/// w2c part 1: top-level and module (type ...) declarations pass through without strict-mode fallback.
// !caps: (!io !fs !try)
pub fn xao_st_w2c_type_decls(laws: Val, tmp_dir: Val) -> Val {
    let type_src = concat("(type IntVec (vec i64))\n", "(type (PairOf a b) (pair a b))\n", "(def use-type ((x i64)) -> i64 (fx+ x 0))\n", "(module TM\n", "  (type LocalPV (pvec i64))\n", "  (type (Res ok err) (pair ok err))\n", "  (def inner ((n i64)) -> i64 (fx* n 1)))\n");
    let type_exp = vec![
        vec![sym("type"), sym("intvec"), vec![sym("vec"), sym("i64")]],
        vec![sym("type"), vec![sym("pairof"), sym("a"), sym("b")], vec![sym("pair"), sym("a"), sym("b")]],
        vec![sym("def"), sym("use-type"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![
            sym("module"),
            sym("tm"),
            vec![sym("type"), sym("localpv"), vec![sym("pvec"), sym("i64")]],
            vec![sym("type"), vec![sym("res"), sym("ok"), sym("err")], vec![sym("pair"), sym("ok"), sym("err")]],
            vec![sym("def"), sym("inner"), vec![vec![sym("n"), sym("i64")]], sym("->"), sym("i64"), sym("n")]
        ]
    ];
    let pt = xao_parse_program(type_src);
    let t_type_ok = if al_truthy(&(head(pt))) {
        if al_truthy(&({
                let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pt), laws, 4, 250, None, tmp_dir);
                (of == type_exp)
            })) {
            (!((head(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n"))).is_none()))
        } else {
            None
        }
    } else {
        None
    };
    let r1 = xao_st_report("w2c-type-decls-passthrough", t_type_ok, if al_truthy(&(t_type_ok)) {
        "top-level and module (type ...) passed through without strict-mode fallback"
    } else {
        "type decl passthrough or strict-mode check failed"
    });
    r1
}

/// w2c part 2: generic fn headers are preserved, optimized, shadowed and impurity/macro/cert/refinement checked.
// !caps: (!io !fs !try)
pub fn xao_st_w2c_gen_headers(laws: Val, tmp_dir: Val) -> Val {
    let gen_src = concat("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n", "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n", "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n", "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n", "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n", "(module GM\n", "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n");
    let gen_exp = vec![
        vec![
            sym("def"),
            vec![sym("swap"), sym("a"), sym("b")],
            vec![vec![sym("x"), sym("a")], vec![sym("y"), sym("b")]],
            sym("->"),
            vec![sym("pair"), sym("b"), sym("a")],
            vec![sym("cons"), sym("y"), vec![sym("if"), true, sym("x"), sym("y")]]
        ],
        vec![
            sym("def-"),
            vec![sym("id"), sym("a")],
            vec![vec![sym("x"), sym("a")]],
            sym("->"),
            vec![sym("a"), vec![sym("not"), vec![sym("null"), sym("result")]]],
            sym("x")
        ],
        vec![
            sym("def"),
            vec![sym("keep-big"), sym("a")],
            vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
            sym("->"),
            sym("a"),
            vec![sym("fx+"), sym("n"), 0]
        ],
        vec![
            sym("def"),
            vec![sym("opt-i64"), sym("a")],
            vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        vec![
            sym("defun-local"),
            vec![sym("loc-id"), sym("a")],
            vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        vec![
            sym("module"),
            sym("gm"),
            vec![
                sym("def"),
                vec![sym("m-opt"), sym("a")],
                vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
                sym("->"),
                sym("i64"),
                sym("n")
            ]
        ]
    ];
    let pg = xao_parse_program(gen_src);
    let gen_opt_ok = if al_truthy(&(head(pg))) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(pg), laws, 4, 250, None, tmp_dir);
            (of == gen_exp)
        }
    } else {
        None
    };
    let gen_sh_src = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n";
    let gen_sh_ok = xao_st_check_prog("w2c-gen-fn-shadow", gen_sh_src, vec![
        vec![
            sym("def"),
            vec![sym("car"), sym("a")],
            vec![vec![sym("x"), sym("a")]],
            sym("->"),
            sym("a"),
            sym("x")
        ],
        vec![sym("def"), sym("f"), vec![sym("x")], vec![sym("car"), vec![sym("cons"), sym("x"), 1]]]
    ], laws);
    let gen_imp_forms = tail(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"));
    let gen_imp_map = xao_find_impure_defuns(gen_imp_forms);
    let gen_imp_ok = (gen_imp_map.contains_key(sym("imp")) && (!gen_imp_map.contains_key(sym("ok"))));
    let gen_mac_src = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n";
    let gen_mac_p = xao_parse_program(gen_mac_src);
    let gen_mac_ok = if al_truthy(&(head(gen_mac_p))) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(gen_mac_p), laws, 4, 250, None, tmp_dir);
            (of == vec![
                vec![sym("defmacro"), sym("mym"), vec![sym("x")], sym("x")],
                vec![
                    sym("def"),
                    vec![sym("use-m"), sym("a")],
                    vec![vec![sym("n"), sym("i64")], vec![sym("x"), sym("a")]],
                    sym("->"),
                    sym("i64"),
                    vec![sym("mym"), vec![sym("fx+"), sym("n"), 0]]
                ]
            ])
        }
    } else {
        None
    };
    let gen_cert_p = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))");
    let gen_cert_ok = if al_truthy(&(head(gen_cert_p))) {
        {
            let (of, _sv, cr) = xao_optimize_program_cert_ex(tail(gen_cert_p), laws, 4, 250, true);
            if (of == vec![
                    vec![
                        sym("def"),
                        vec![sym("id-lean"), sym("a")],
                        vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("a")]],
                        sym("->"),
                        sym("i64"),
                        sym("x")
                    ]
                ]) {
                xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_id_lean_sound")
            } else {
                None
            }
        }
    } else {
        None
    };
    let gen_bad_p = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n");
    let gen_bad_ok = if al_truthy(&(head(gen_bad_p))) {
        {
            let (of, _sv, _cr) = xao_optimize_program_guarded(tail(gen_bad_p), laws, 4, 250, None, tmp_dir);
            (of == vec![
                vec![sym("def"), vec![sym("bad")], vec![sym("x")], vec![sym("+"), sym("x"), 0]],
                vec![sym("def"), vec![sym("bad2"), 1], vec![sym("x")], vec![sym("+"), sym("x"), 0]]
            ])
        }
    } else {
        None
    };
    let gen_thr_ok = (
        (head(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)"))).is_none() &&
        (!((head(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)"))).is_none()))
    );
    let r2 = xao_st_report("w2c-gen-fn-headers", if al_truthy(&(gen_opt_ok)) {
        if al_truthy(&(gen_sh_ok)) {
            if al_truthy(&(gen_imp_ok)) {
                if al_truthy(&(gen_mac_ok)) {
                    if al_truthy(&(gen_cert_ok)) {
                        (if al_truthy(&(gen_bad_ok)) { gen_thr_ok } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }, "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked");
    r2
}

/// w2c part 3: parameterized and unique containers, nested types and refined returns.
// !caps: (!io !fs !try)
pub fn xao_st_w2c_containers(laws: Val, tmp_dir: Val) -> Val {
    let tp_a = map_put(HashMap::new(), "a", true);
    let ctors_ok = if al_truthy(&(xao_builtin_type_ctor_p("pvec"))) {
        if al_truthy(&(xao_builtin_type_ctor_p("!vec"))) {
            if al_truthy(&(xao_builtin_type_ctor_p("!map"))) {
                if al_truthy(&(xao_builtin_type_ctor_p("fn"))) {
                    if al_truthy(&(xao_known_field_type_p(sym("pvec")))) {
                        if al_truthy(&(xao_known_field_type_p(sym("fn")))) {
                            if al_truthy(&(xao_known_field_type_p(vec![sym("!vec"), sym("i64")]))) {
                                if al_truthy(&(xao_known_field_type_p(vec![sym("pvec"), vec![sym("vec"), sym("i64")]]))) {
                                    if al_truthy(&(xao_known_field_type_p(vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]]))) {
                                        if al_truthy(&(xao_known_field_type_p(vec![sym("fn"), vec![sym("i64")], sym("i64")]))) {
                                            if al_truthy(&(xao_type_expr_p_with(vec![sym("pvec"), sym("i64")], None, None))) {
                                                if al_truthy(&(xao_type_expr_p_with(vec![sym("!vec"), sym("i64")], None, None))) {
                                                    if al_truthy(&(xao_type_expr_p_with(vec![sym("!map"), sym("str"), sym("i64")], None, None))) {
                                                        if al_truthy(&(xao_type_expr_p_with(vec![sym("pvec"), vec![sym("vec"), sym("i64")]], None, None))) {
                                                            if al_truthy(&(xao_type_expr_p_with(vec![sym("!vec"), vec![sym("list"), sym("i64")]], None, None))) {
                                                                if al_truthy(&(xao_type_expr_p_with(vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]], None, None))) {
                                                                    if al_truthy(&(xao_type_expr_p_with(
                                                                            vec![
                                                                                sym("fn"),
                                                                                vec![vec![sym("pvec"), sym("a")], sym("i64")],
                                                                                vec![sym("pair"), sym("a"), sym("bool")]
                                                                            ],
                                                                            tp_a,
                                                                            None
                                                                        ))) {
                                                                        if (xao_type_expr_p_with(vec![sym("vec"), vec![sym("!vec"), sym("i64")]], None, None)).is_none() {
                                                                            if (xao_type_expr_p_with(vec![sym("!vec"), sym("i64"), sym("str")], None, None)).is_none() {
                                                                                if (xao_split_ret_base_type(vec![sym("pvec"), vec![sym("vec"), sym("i64")]]) == vec![sym("pvec"), vec![sym("vec"), sym("i64")]]) {
                                                                                    if (xao_split_ret_base_type(vec![sym("!vec"), vec![sym("list"), sym("i64")]]) == vec![sym("!vec"), vec![sym("list"), sym("i64")]]) {
                                                                                        if (xao_split_ret_base_type(vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]]) == vec![sym("!map"), sym("str"), vec![sym("pvec"), sym("i64")]]) {
                                                                                            if (xao_split_ret_base_type(vec![vec![sym("!vec"), sym("i64")], vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]]) == vec![sym("!vec"), sym("i64")]) {
                                                                                                if (xao_split_ret_base_type(vec![vec![sym("pvec"), sym("i64")], vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]]) == vec![sym("pvec"), sym("i64")]) {
                                                                                                    if (xao_split_ret_base_type(
                                                                                                            vec![
                                                                                                                vec![sym("!map"), sym("str"), sym("i64")],
                                                                                                                vec![sym(">"), vec![sym("map-len"), sym("result")], 0]
                                                                                                            ]
                                                                                                        ) == vec![sym("!map"), sym("str"), sym("i64")]) {
                                                                                                        if (xao_split_ret_base_type(
                                                                                                                vec![
                                                                                                                    vec![sym("fn"), vec![sym("i64")], sym("i64")],
                                                                                                                    vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                ]
                                                                                                            ) == vec![sym("fn"), vec![sym("i64")], sym("i64")]) {
                                                                                                            if (xao_split_ret_base_type(vec![sym("pvec"), vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]]) == sym("pvec")) {
                                                                                                                if (xao_split_ret_base_type(vec![sym("!vec"), vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]]) == sym("!vec")) {
                                                                                                                    if (xao_split_ret_base_type_with(vec![sym("a"), vec![sym(">"), sym("result"), 0]], tp_a) == sym("a")) {
                                                                                                                        if (xao_split_ret_refinement_with(vec![sym("option"), vec![sym("box"), sym("i64")]], None) == cons(vec![sym("option"), vec![sym("box"), sym("i64")]], None)) {
                                                                                                                            if (xao_split_ret_refinement_with(
                                                                                                                                    vec![sym("option"), vec![sym("pairof"), sym("i64"), sym("str")]],
                                                                                                                                    None
                                                                                                                                ) == cons(vec![sym("option"), vec![sym("pairof"), sym("i64"), sym("str")]], None)) {
                                                                                                                                if (xao_split_ret_refinement_with(vec![sym("option"), vec![sym(">"), sym("result"), 0]], None) == cons(sym("option"), vec![sym(">"), sym("result"), 0])) {
                                                                                                                                    if (xao_split_ret_refinement_with(vec![sym("mybox"), vec![sym("!vec"), sym("i64")]], None) == cons(sym("mybox"), vec![sym("!vec"), sym("i64")])) {
                                                                                                                                        if (xao_type_expr_loop(vec![cons(vec![sym("!vec"), sym("i64")], true)], None, true)).is_none() {
                                                                                                                                            if (xao_type_expr_p_with(sym("!"), None, true)).is_none() {
                                                                                                                                                if (xao_user_struct_ret_p(vec![sym("pvec"), sym("i64")])).is_none() {
                                                                                                                                                    if (xao_user_struct_ret_p(vec![sym("!vec"), sym("i64")])).is_none() {
                                                                                                                                                        if (xao_user_struct_ret_p(vec![sym("!map"), sym("str"), sym("i64")])).is_none() {
                                                                                                                                                            if (xao_user_struct_ret_p(vec![sym("fn"), vec![sym("i64")], sym("i64")])).is_none() {
                                                                                                                                                                if (xao_user_struct_ret_p(vec![sym("pvec"), vec![sym("vec"), sym("i64")]])).is_none() {
                                                                                                                                                                    if (xao_user_struct_ret_p(vec![sym("!vec"), vec![sym("list"), sym("i64")]])).is_none() {
                                                                                                                                                                        if (xao_user_struct_ret_p(vec![vec![sym("!vec"), sym("i64")], vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]])).is_none() {
                                                                                                                                                                            if (xao_user_struct_ret_p(vec![vec![sym("pvec"), sym("i64")], vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]])).is_none() {
                                                                                                                                                                                if (xao_user_struct_ret_p(
                                                                                                                                                                                        vec![
                                                                                                                                                                                            vec![sym("fn"), vec![sym("i64")], sym("i64")],
                                                                                                                                                                                            vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                                                                                        ]
                                                                                                                                                                                    )).is_none() {
                                                                                                                                                                                    if al_truthy(&(xao_user_struct_ret_p_with(sym("a"), tp_a))) {
                                                                                                                                                                                        if al_truthy(&(xao_user_struct_ret_p(vec![sym("option"), sym("i64")]))) {
                                                                                                                                                                                            if al_truthy(&(xao_user_struct_ret_p(vec![sym("struct"), sym("foo")]))) {
                                                                                                                                                                                                (
                                                                                                                                                                                                    (head(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)"))).is_none() &&
                                                                                                                                                                                                    (!((head(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))"))).is_none()))
                                                                                                                                                                                                )
                                                                                                                                                                                            } else {
                                                                                                                                                                                                None
                                                                                                                                                                                            }
                                                                                                                                                                                        } else {
                                                                                                                                                                                            None
                                                                                                                                                                                        }
                                                                                                                                                                                    } else {
                                                                                                                                                                                        None
                                                                                                                                                                                    }
                                                                                                                                                                                } else {
                                                                                                                                                                                    None
                                                                                                                                                                                }
                                                                                                                                                                            } else {
                                                                                                                                                                                None
                                                                                                                                                                            }
                                                                                                                                                                        } else {
                                                                                                                                                                            None
                                                                                                                                                                        }
                                                                                                                                                                    } else {
                                                                                                                                                                        None
                                                                                                                                                                    }
                                                                                                                                                                } else {
                                                                                                                                                                    None
                                                                                                                                                                }
                                                                                                                                                            } else {
                                                                                                                                                                None
                                                                                                                                                            }
                                                                                                                                                        } else {
                                                                                                                                                            None
                                                                                                                                                        }
                                                                                                                                                    } else {
                                                                                                                                                        None
                                                                                                                                                    }
                                                                                                                                                } else {
                                                                                                                                                    None
                                                                                                                                                }
                                                                                                                                            } else {
                                                                                                                                                None
                                                                                                                                            }
                                                                                                                                        } else {
                                                                                                                                            None
                                                                                                                                        }
                                                                                                                                    } else {
                                                                                                                                        None
                                                                                                                                    }
                                                                                                                                } else {
                                                                                                                                    None
                                                                                                                                }
                                                                                                                            } else {
                                                                                                                                None
                                                                                                                            }
                                                                                                                        } else {
                                                                                                                            None
                                                                                                                        }
                                                                                                                    } else {
                                                                                                                        None
                                                                                                                    }
                                                                                                                } else {
                                                                                                                    None
                                                                                                                }
                                                                                                            } else {
                                                                                                                None
                                                                                                            }
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let cont_src = concat("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n", "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n", "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n", "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n", "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n", "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n");
    let cont_exp = vec![
        vec![
            sym("def"),
            sym("c1"),
            vec![vec![sym("v"), vec![sym("!vec"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("!vec"), sym("i64")], vec![sym(">"), vec![sym("vec-len"), sym("result")], 0]],
            vec![sym("vec-set"), sym("v"), 0, sym("n")]
        ],
        vec![
            sym("def"),
            sym("c2"),
            vec![vec![sym("pv"), vec![sym("pvec"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("pvec"), sym("i64")], vec![sym(">"), vec![sym("pvec-len"), sym("result")], 0]],
            vec![sym("pvec-push"), sym("pv"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("c3"),
            vec![vec![sym("m"), vec![sym("!map"), sym("str"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("!map"), sym("str"), sym("i64")],
            vec![sym("map-put"), sym("m"), "k", sym("n")]
        ],
        vec![
            sym("def"),
            sym("c4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![
                vec![sym("fn"), vec![sym("i64")], sym("i64")],
                vec![sym("not"), vec![sym("null"), sym("result")]]
            ],
            vec![sym("lambda"), vec![vec![sym("y"), sym("i64")]], vec![sym("+"), sym("y"), sym("n")]]
        ],
        vec![
            sym("def"),
            sym("c5"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("pvec"), vec![sym("vec"), sym("i64")]],
            vec![sym("pvec-push"), vec![sym("pvec-empty")], vec![sym("vec"), sym("n")]]
        ],
        vec![
            sym("def"),
            sym("c6"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("!vec"), vec![sym("list"), sym("i64")]],
            vec![sym("vec"), vec![sym("list"), sym("n")]]
        ]
    ];
    let cont_prog_ok = xao_st_check_prog("w2c-containers-prog", cont_src, cont_exp, laws);
    let r3 = xao_st_report("w2c-param-unique-containers", (if al_truthy(&(ctors_ok)) { cont_prog_ok } else { None }), "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled");
    r3
}

/// w2c part 4: the six pure stdlib helpers are pure but not total, so trapping guards stay sound.
// !caps: (!io !fs !try)
pub fn xao_st_w2c_stdlib_helpers(laws: Val, tmp_dir: Val) -> Val {
    let helpers_pure_ok = if al_truthy(&(xao_pure_op_p(sym("map-get-or")))) {
        if al_truthy(&(xao_pure_op_p(sym("get-or")))) {
            if al_truthy(&(xao_pure_op_p(sym("vec-get-or")))) {
                if al_truthy(&(xao_pure_op_p(sym("pvec-get-or")))) {
                    if al_truthy(&(xao_pure_op_p(sym("list-head-or")))) {
                        if al_truthy(&(xao_pure_op_p(sym("try-parse-lisp")))) {
                            if al_truthy(&(xao_pure_expr_p(vec![sym("map-get-or"), sym("m"), sym("k"), 0]))) {
                                if al_truthy(&(xao_pure_expr_p(vec![sym("get-or"), sym("m"), sym("k"), 0]))) {
                                    if al_truthy(&(xao_pure_expr_p(vec![sym("vec-get-or"), sym("v"), 0, 0]))) {
                                        if al_truthy(&(xao_pure_expr_p(vec![sym("pvec-get-or"), sym("pv"), 0, 0]))) {
                                            if al_truthy(&(xao_pure_expr_p(vec![sym("list-head-or"), sym("xs"), 0]))) {
                                                if al_truthy(&(xao_pure_expr_p(vec![sym("try-parse-lisp"), sym("s")]))) {
                                                    (
                                                        (xao_total_expr_p(vec![sym("map-get-or"), sym("m"), sym("k"), 0], HashMap::new(), HashMap::new())).is_none() &&
                                                        (
                                                            (xao_total_expr_p(vec![sym("get-or"), sym("m"), sym("k"), 0], HashMap::new(), HashMap::new())).is_none() &&
                                                            (
                                                                (xao_total_expr_p(vec![sym("vec-get-or"), sym("v"), 0, 0], HashMap::new(), HashMap::new())).is_none() &&
                                                                (
                                                                    (xao_total_expr_p(vec![sym("pvec-get-or"), sym("pv"), 0, 0], HashMap::new(), HashMap::new())).is_none() &&
                                                                    (
                                                                        (xao_total_expr_p(vec![sym("list-head-or"), sym("xs"), 0], HashMap::new(), HashMap::new())).is_none() &&
                                                                        (xao_total_expr_p(vec![sym("try-parse-lisp"), sym("s")], HashMap::new(), HashMap::new())).is_none()
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let helpers_sound_ok = if al_truthy(&(xao_st_kept_list(vec![
            cons(
                "w2c-map-get-or-cond-kept",
                vec![sym("if"), vec![sym("map-get-or"), sym("m"), sym("k"), 0], 1, 1]
            ),
            cons(
                "w2c-get-or-carcons-kept",
                vec![sym("car"), vec![sym("cons"), 1, vec![sym("get-or"), sym("m"), sym("k"), 0]]]
            ),
            cons(
                "w2c-vec-get-or-cdrcons-kept",
                vec![sym("cdr"), vec![sym("cons"), vec![sym("vec-get-or"), sym("v"), 0, 0], 1]]
            ),
            cons("w2c-pvec-get-or-mul0-kept", vec![sym("*"), vec![sym("pvec-get-or"), sym("pv"), 0, 0], 0]),
            cons("w2c-list-head-or-cond-kept", vec![sym("if"), vec![sym("list-head-or"), sym("xs"), 0], 1, 1]),
            cons("w2c-try-parse-lisp-cond-kept", vec![sym("if"), vec![sym("try-parse-lisp"), sym("s")], 1, 1]),
            cons(
                "w2c-try-parse-lisp-carcons-kept",
                vec![sym("car"), vec![sym("cons"), 1, vec![sym("try-parse-lisp"), sym("s")]]]
            )
        ], laws))) {
        if al_truthy(&(xao_st_opt_list(vec![
                vec![
                    "w2c-map-get-or-ifsame",
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), 1]],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("map-get-or"), sym("m"), sym("k"), 0],
                            vec![sym("map-get-or"), sym("m"), sym("k"), 0]
                        ]
                    ],
                    vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("map-get-or"), sym("m"), sym("k"), 0]]
                ],
                vec![
                    "w2c-get-or-ifsame",
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), 1]],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("get-or"), sym("m"), sym("k"), 0],
                            vec![sym("get-or"), sym("m"), sym("k"), 0]
                        ]
                    ],
                    vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("get-or"), sym("m"), sym("k"), 0]]
                ],
                vec![
                    "w2c-vec-get-or-ifsame",
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), 1]],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("vec-get-or"), sym("v"), sym("i"), 0],
                            vec![sym("vec-get-or"), sym("v"), sym("i"), 0]
                        ]
                    ],
                    vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("vec-get-or"), sym("v"), sym("i"), 0]]
                ],
                vec![
                    "w2c-pvec-get-or-ifsame",
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), 1]],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("pvec-get-or"), sym("pv"), sym("i"), 0],
                            vec![sym("pvec-get-or"), sym("pv"), sym("i"), 0]
                        ]
                    ],
                    vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("pvec-get-or"), sym("pv"), sym("i"), 0]]
                ],
                vec![
                    "w2c-list-head-or-ifsame",
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), 1]],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("list-head-or"), sym("xs"), 0],
                            vec![sym("list-head-or"), sym("xs"), 0]
                        ]
                    ],
                    vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("list-head-or"), sym("xs"), 0]]
                ],
                vec![
                    "w2c-try-parse-lisp-ifsame",
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), 1]],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("try-parse-lisp"), sym("s")],
                            vec![sym("try-parse-lisp"), sym("s")]
                        ]
                    ],
                    vec![sym("let"), vec![vec![sym("c"), 1]], vec![sym("try-parse-lisp"), sym("s")]]
                ]
            ], laws))) {
            if al_truthy(&(xao_st_kept(
                    "w2c-map-get-or-impure-arg",
                    vec![
                        sym("if"),
                        sym("c"),
                        vec![sym("map-get-or"), vec![sym("print"), 1], sym("k"), 0],
                        vec![sym("map-get-or"), vec![sym("print"), 1], sym("k"), 0]
                    ],
                    laws
                ))) {
                xao_st_check_prog("w2c-shadow-map-get-or", "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))", vec![
                    vec![
                        sym("def"),
                        sym("map-get-or"),
                        vec![sym("m"), sym("k"), sym("d")],
                        sym("!io"),
                        vec![sym("print"), sym("k")],
                        sym("d")
                    ],
                    vec![
                        sym("def"),
                        sym("f"),
                        vec![sym("c"), sym("m"), sym("k")],
                        vec![
                            sym("if"),
                            sym("c"),
                            vec![sym("map-get-or"), sym("m"), sym("k"), 0],
                            vec![sym("map-get-or"), sym("m"), sym("k"), 0]
                        ]
                    ]
                ], laws)
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let helpers_imp_forms = tail(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"));
    let helpers_imp_map = xao_find_impure_defuns(helpers_imp_forms);
    let helpers_imp_ok = ((!helpers_imp_map.contains_key(sym("lk"))) && (!helpers_imp_map.contains_key(sym("tp"))));
    let drop_lres = xao_parse_law_forms(
        vec![
            vec![
                sym("law"),
                sym("drop-snd"),
                vec![sym("x"), sym("y")],
                vec![sym("keep-first"), sym("x"), sym("y")],
                sym("x")
            ]
        ]
    );
    let drop_laws = (if al_truthy(&(head(drop_lres))) { xao_append_fast(laws, tail(drop_lres)) } else { laws });
    let m1_add_p = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))");
    let m1_add_ok = if al_truthy(&(head(m1_add_p))) {
        {
            let (of, sv, _cr) = xao_optimize_program_guarded(tail(m1_add_p), drop_laws, 4, 250, None, tmp_dir);
            (
                (of == vec![vec![sym("def"), sym("f"), vec![vec![sym("a"), sym("i64")], vec![sym("x"), sym("any")]], sym("x")]]) &&
                ((al_at(sv, 1) == 1) && ((al_at(sv, 2) == 0) && (al_at(sv, 5) == 1)))
            )
        }
    } else {
        None
    };
    let m1_custom_ok = if al_truthy(&(head(drop_lres))) {
        if al_truthy(&(xao_st_kept(
                "w2c-m1-custom-drop-map-get-or-kept",
                vec![sym("keep-first"), sym("x"), vec![sym("map-get-or"), sym("m"), "k", 0]],
                drop_laws
            ))) {
            if al_truthy(&(xao_st_kept(
                    "w2c-m1-custom-drop-try-parse-kept",
                    vec![sym("keep-first"), sym("x"), vec![sym("try-parse-lisp"), sym("s")]],
                    drop_laws
                ))) {
                if al_truthy(&(xao_st_check_opt("w2c-m1-custom-drop-lit-ok", vec![sym("let"), vec![vec![sym("x"), 1]], vec![sym("keep-first"), sym("x"), 42]], vec![sym("let"), vec![vec![sym("x"), 1]], sym("x")], drop_laws))) {
                    xao_st_report("w2c-m1-custom-drop-total-add-ok", m1_add_ok, "custom dropping law drops provably total (+ a 1) on i64 param")
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r4 = xao_st_report("w2c-pure-stdlib-helpers", if al_truthy(&(helpers_pure_ok)) {
        if al_truthy(&(helpers_sound_ok)) {
            (if al_truthy(&(helpers_imp_ok)) { m1_custom_ok } else { None })
        } else {
            None
        }
    } else {
        None
    }, "6 pure stdlib helpers pure/non-total classification and soundness guards verified");
    r4
}

/// Diamond imports (B and C both import D; the entry imports B, C and D again under alias d2): one resolution parses
/// each module file once (3 cached paths for 4 imports of 3 files), stays resolved, and sees D's macro under every name.
// !caps: (!io !fs !try)
pub fn xao_st_test_r16_import_cache(tmp_dir: String) -> bool {
    let root = xao_path_join(tmp_dir, "r16dia");
    let _m = sys_mkdir(root);
    let _d = write_file(
        xao_path_join(root, "dmod.aln"),
        "(module dmod (export dval) (defmacro dmac (x) x) (def dval () 7))\n"
    );
    let _b = write_file(
        xao_path_join(root, "bmod.aln"),
        "(module bmod (import dmod) (export bval) (def bval () 1))\n"
    );
    let _c = write_file(
        xao_path_join(root, "cmod.aln"),
        "(module cmod (import dmod :as dd) (export cval) (def cval () 2))\n"
    );
    let pp = xao_parse_program("(import bmod) (import cmod) (import dmod :as d2) (def f ((x i64)) -> i64 (fx+ x 0))");
    let forms = (if al_truthy(&(head(pp))) { tail(pp) } else { None });
    let (m, unres, _me, _et, _es, vis, _mt, pc) = xao_mg_import_loop_t(
    xao_mg_imports(forms, None),
    forms,
    vec![root],
    HashMap::new(),
    None,
    HashMap::new(),
    HashMap::new(),
    None,
    HashMap::new(),
    HashMap::new(),
    HashMap::new()
);
    xao_st_report("r16-import-diamond-parse-once", if al_truthy(&(head(pp))) {
        (
            (!al_truthy(&(unres))) &&
            (
                (pc.len() == 3) &&
                (
                    (vis.len() == 3) &&
                    (
                        m.contains_key(sym("dmac")) &&
                        (
                            m.contains_key(sym("dmod/dmac")) &&
                            (m.contains_key(sym("dd/dmac")) && m.contains_key(sym("d2/dmac")))
                        )
                    )
                )
            )
        )
    } else {
        None
    }, "diamond imports parse each of the 3 module files once; resolution complete; macro seen under every alias")
}

/// Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
// !caps: (!io !fs !try)
pub fn xao_st_test_n07_import_soundness(laws: Val, tmp_dir: Val) -> Val {
    let rel_root = xao_path_join(tmp_dir, "n07rel");
    let rel_sub = xao_path_join(rel_root, "sub");
    let lib1 = xao_path_join(tmp_dir, "n07lib1");
    let lib1_sub = xao_path_join(lib1, "sub");
    let lib2 = xao_path_join(tmp_dir, "n07lib2");
    let lib2_sub = xao_path_join(lib2, "sub");
    let empty_dir = xao_path_join(tmp_dir, "n07empty");
    let _m1 = sys_mkdir(rel_root);
    let _m2 = sys_mkdir(rel_sub);
    let _m3 = sys_mkdir(lib1);
    let _m4 = sys_mkdir(lib1_sub);
    let _m5 = sys_mkdir(lib2);
    let _m6 = sys_mkdir(lib2_sub);
    let _m7 = sys_mkdir(empty_dir);
    let evil_src = concat("(module sub.evil\n", "  (export fx+ fx-)\n", "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "  (def fx- (a b) 777))\n");
    let sneaky_src = concat("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n", "(module sub.sneaky\n", "  (export foo)\n", "  (def foo () 42))\n");
    let badmid_src = concat("(module sub.badmid\n", "  (import sub.doesnotexist)\n", "  (export ok)\n", "  (def ok () 1))\n");
    let _w1 = write_file(xao_path_join(rel_sub, "evil.aln"), evil_src);
    let _w2 = write_file(xao_path_join(rel_sub, "sneaky.aln"), sneaky_src);
    let _w3 = write_file(xao_path_join(rel_sub, "badmid.aln"), badmid_src);
    let _w4 = write_file(xao_path_join(lib1_sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n");
    let _w5 = write_file(xao_path_join(lib2_sub, "evil.aln"), evil_src);
    let body_src = concat("(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n");
    let r1 = xao_st_n07_unresolved(laws, tmp_dir, rel_root, empty_dir, body_src);
    let r2 = xao_st_n07_dotted(laws, tmp_dir, rel_root, lib1, lib2, empty_dir, body_src);
    let r3 = xao_st_n07_as_only(laws, tmp_dir, rel_root, empty_dir, body_src);
    let r4 = xao_st_n07_cli_lib_dir(laws, tmp_dir, lib1, lib2);
    if al_truthy(&(r1)) {
        (if al_truthy(&(r2)) { (if al_truthy(&(r3)) { r4 } else { None }) } else { None })
    } else {
        None
    }
}

/// n07 part 1: unresolved, malformed and traversal imports fail closed with rewritten=0.
// !caps: (!io !fs !try)
pub fn xao_st_n07_unresolved(laws: Val, tmp_dir: Val, rel_root: Val, empty_dir: Val, body_src: Val) -> Val {
    let p_bare = xao_parse_program(concat("(import nonexistent)\n", body_src));
    let p_dot = xao_parse_program(concat("(import sub.nonexistent)\n", body_src));
    let p_trav = xao_parse_program(concat("(import |../evil|)\n", body_src));
    let p_badopt = xao_parse_program(concat("(import sub.evil :hiding (+))\n", body_src));
    let p_trans = xao_parse_program(concat("(import sub.badmid)\n", body_src));
    let unres_ok = if al_truthy(&(head(p_bare))) {
        if al_truthy(&(head(p_dot))) {
            if al_truthy(&(head(p_trav))) {
                if al_truthy(&(head(p_badopt))) {
                    if al_truthy(&(head(p_trans))) {
                        if al_truthy(&({
                                let (of1, sv1, cr1) = xao_optimize_program_guarded_ex(tail(p_bare), laws, 4, 250, true, empty_dir, None);
                                let lean1 = xao_emit_lean_proof_text(cr1, laws);
                                if (of1 == tail(p_bare)) {
                                    if (al_at(sv1, 0) == 4) {
                                        if (al_at(sv1, 1) == 0) {
                                            if (al_at(sv1, 2) == 0) {
                                                if cr1.is_none() {
                                                    if al_truthy(&(xao_str_contains_p(lean1, "def usedLaws : List String :=\n  []"))) {
                                                        (
                                                            (!(al_truthy(&(xao_str_contains_p(lean1, "theorem opt_f_sound"))))) &&
                                                            (
                                                                (!(al_truthy(&(xao_str_contains_p(lean1, "theorem opt_g_sound"))))) &&
                                                                (
                                                                    (!(al_truthy(&(xao_str_contains_p(lean1, "theorem opt_h_sound"))))) &&
                                                                    (!(al_truthy(&(xao_str_contains_p(lean1, "theorem opt_k_sound")))))
                                                                )
                                                            )
                                                        )
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            })) {
                            if al_truthy(&({
                                    let (of2, sv2, cr2) = xao_optimize_program_guarded_ex(tail(p_dot), laws, 4, 250, true, empty_dir, None);
                                    ((of2 == tail(p_dot)) && ((al_at(sv2, 1) == 0) && ((al_at(sv2, 2) == 0) && cr2.is_none())))
                                })) {
                                if al_truthy(&({
                                        let (of3, sv3, cr3) = xao_optimize_program_guarded_ex(tail(p_trav), laws, 4, 250, true, rel_root, None);
                                        ((of3 == tail(p_trav)) && ((al_at(sv3, 1) == 0) && cr3.is_none()))
                                    })) {
                                    if al_truthy(&({
                                            let (of4, sv4, cr4) = xao_optimize_program_guarded_ex(tail(p_badopt), laws, 4, 250, true, rel_root, None);
                                            ((of4 == tail(p_badopt)) && ((al_at(sv4, 1) == 0) && cr4.is_none()))
                                        })) {
                                        {
                                            let (of5, sv5, cr5) = xao_optimize_program_guarded_ex(tail(p_trans), laws, 4, 250, true, rel_root, None);
                                            ((of5 == tail(p_trans)) && ((al_at(sv5, 1) == 0) && cr5.is_none()))
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r1 = xao_st_report("n07-unresolved-imports-fail-closed", unres_ok, "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0");
    r1
}

/// n07 part 2: a dotted import resolves via the relative path and via repeatable --lib-dir.
// !caps: (!io !fs !try)
pub fn xao_st_n07_dotted(laws: Val, tmp_dir: Val, rel_root: Val, lib1: Val, lib2: Val, empty_dir: Val, body_src: Val) -> Val {
    let p_evil = xao_parse_program(concat("(import sub.evil)\n", body_src));
    let exp_evil = vec![
        vec![sym("import"), sym("sub.evil")],
        vec![
            sym("def"),
            sym("f"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("x"), 0]
        ],
        vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("fx+"), 10, 3]],
        vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), vec![sym("fx-"), 5, 5]],
        vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ];
    let res_rel_ok = if al_truthy(&(head(p_evil))) {
        {
            let (of, sv, cr) = xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, true, rel_root, None);
            let lean_txt = xao_emit_lean_proof_text(cr, laws);
            if (of == exp_evil) {
                if (al_at(sv, 1) == 1) {
                    if (al_at(sv, 2) == 1) {
                        if al_truthy(&(xao_str_contains_p(lean_txt, "theorem opt_k_sound"))) {
                            (
                                (!(al_truthy(&(xao_str_contains_p(lean_txt, "theorem opt_f_sound"))))) &&
                                (
                                    (!(al_truthy(&(xao_str_contains_p(lean_txt, "theorem opt_g_sound"))))) &&
                                    (!(al_truthy(&(xao_str_contains_p(lean_txt, "theorem opt_h_sound")))))
                                )
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }
    } else {
        None
    };
    let res_libdir_ok = if al_truthy(&(head(p_evil))) {
        if al_truthy(&({
                let (of0, sv0, cr0) = xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, true, empty_dir, None);
                ((of0 == tail(p_evil)) && ((al_at(sv0, 1) == 0) && ((al_at(sv0, 2) == 0) && cr0.is_none())))
            })) {
            {
                let (of1, sv1, cr1) = xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, true, empty_dir, vec![lib1, lib2]);
                ((of1 == exp_evil) && ((al_at(sv1, 1) == 1) && ((al_at(sv1, 2) == 1) && (!cr1.is_none()))))
            }
        } else {
            None
        }
    } else {
        None
    };
    let r2 = xao_st_report("n07-dotted-import-rel-and-libdir", (if al_truthy(&(res_rel_ok)) { res_libdir_ok } else { None }), "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)");
    r2
}

/// n07 part 3: qualified :as and selective :only import shadowing semantics.
// !caps: (!io !fs !try)
pub fn xao_st_n07_as_only(laws: Val, tmp_dir: Val, rel_root: Val, empty_dir: Val, body_src: Val) -> Val {
    let p_as_miss = xao_parse_program(concat("(import sub.missing :as m)\n", body_src));
    let p_as_res = xao_parse_program(concat("(import sub.evil :as e)\n", "(def f ((x i64)) -> i64 (fx+ x 0))\n", "(def g () -> i64 (e/fx+ 10 3))\n", "(def h () -> i64 (fx- 5 5))\n"));
    let p_as_sneak = xao_parse_program(concat("(import sub.sneaky :as s)\n", "(def g () -> i64 (fx+ 10 3))\n", "(def k ((y i64)) -> i64 (fx* y 1))\n"));
    let p_only_plus = xao_parse_program(concat("(import sub.evil :only (fx+))\n", body_src));
    let p_only_empty = xao_parse_program(concat("(import sub.evil :only ())\n", body_src));
    let as_only_ok = if al_truthy(&(head(p_as_miss))) {
        if al_truthy(&(head(p_as_res))) {
            if al_truthy(&(head(p_as_sneak))) {
                if al_truthy(&(head(p_only_plus))) {
                    if al_truthy(&(head(p_only_empty))) {
                        if al_truthy(&({
                                let (ofm, svm, crm) = xao_optimize_program_guarded_ex(tail(p_as_miss), laws, 4, 250, true, empty_dir, None);
                                ((ofm == tail(p_as_miss)) && ((al_at(svm, 1) == 0) && ((al_at(svm, 2) == 0) && crm.is_none())))
                            })) {
                            if al_truthy(&({
                                    let (ofr, svr, _crr) = xao_optimize_program_guarded_ex(tail(p_as_res), laws, 4, 250, None, rel_root, None);
                                    (
                                        (ofr == vec![
                                            vec![sym("import"), sym("sub.evil"), sym(":as"), sym("e")],
                                            vec![sym("def"), sym("f"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                            vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("e/fx+"), 10, 3]],
                                            vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), 0]
                                        ]) &&
                                        (al_at(svr, 1) == 2)
                                    )
                                })) {
                                if al_truthy(&({
                                        let (ofs, svs, _crs) = xao_optimize_program_guarded_ex(tail(p_as_sneak), laws, 4, 250, None, rel_root, None);
                                        (
                                            (ofs == vec![
                                                vec![sym("import"), sym("sub.sneaky"), sym(":as"), sym("s")],
                                                vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("fx+"), 10, 3]],
                                                vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                            ]) &&
                                            (al_at(svs, 1) == 1)
                                        )
                                    })) {
                                    if al_truthy(&({
                                            let (ofo, svo, _cro) = xao_optimize_program_guarded_ex(tail(p_only_plus), laws, 4, 250, None, rel_root, None);
                                            (
                                                (ofo == vec![
                                                    vec![sym("import"), sym("sub.evil"), sym(":only"), vec![sym("fx+")]],
                                                    vec![
                                                        sym("def"),
                                                        sym("f"),
                                                        vec![vec![sym("x"), sym("i64")]],
                                                        sym("->"),
                                                        sym("i64"),
                                                        vec![sym("fx+"), sym("x"), 0]
                                                    ],
                                                    vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), vec![sym("fx+"), 10, 3]],
                                                    vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                    vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                ]) &&
                                                (al_at(svo, 1) == 2)
                                            )
                                        })) {
                                        {
                                            let (ofe, sve, _cre) = xao_optimize_program_guarded_ex(tail(p_only_empty), laws, 4, 250, None, rel_root, None);
                                            (
                                                (ofe == vec![
                                                    vec![sym("import"), sym("sub.evil"), sym(":only"), None],
                                                    vec![sym("def"), sym("f"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                                    vec![sym("def"), sym("g"), None, sym("->"), sym("i64"), 13],
                                                    vec![sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                    vec![sym("def"), sym("k"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                ]) &&
                                                (al_at(sve, 1) == 4)
                                            )
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r3 = xao_st_report("n07-import-as-and-only-semantics", as_only_ok, "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics");
    r3
}

/// n07 part 4: CLI --lib-dir parsing keeps order and validates existing directories.
// !caps: (!io !fs !try)
pub fn xao_st_n07_cli_lib_dir(laws: Val, tmp_dir: Val, lib1: Val, lib2: Val) -> Val {
    let cli_res = xao_parse_args_loop(
        vec!["--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"],
        xao_default_opts()
    );
    let cli_miss = xao_parse_args_loop(vec!["--lib-dir"], xao_default_opts());
    let cli_ovf = xao_parse_args_loop(vec!["--iters", "2305843009213693954"], xao_default_opts());
    let cli_ok = if al_truthy(&(head(cli_res))) {
        (
            (reverse(tail(cli_res).get("lib-dirs")) == vec![lib1, lib2]) &&
            (
                (xao_validate_lib_dirs(vec![lib1, lib2])).is_none() &&
                (
                    (!((xao_validate_lib_dirs(vec![xao_path_join(tmp_dir, "no-such-dir")])).is_none())) &&
                    (
                        head(cli_miss).is_none() &&
                        (
                            head(cli_ovf).is_none() &&
                            (
                                (xao_parse_uint("000100") == 100) &&
                                (
                                    (xao_parse_uint("1152921504606846975") == 1152921504606846975) &&
                                    xao_parse_uint("1152921504606846976").is_none()
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    };
    let r4 = xao_st_report("n07-cli-lib-dir-flag", cli_ok, "repeatable --lib-dir preserves order and validates existing directories");
    r4
}

/// Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
// !caps: (!io !fs !try)
pub fn xao_st_test_t7(laws: Val, tmp_dir: Val) -> Val {
    let tp_a = map_put(HashMap::new(), "a", true);
    let ep_e = map_put(HashMap::new(), "!e", true);
    let lmap = xao_build_law_map(laws);
    let iv_n = map_put(HashMap::new(), sym("n"), sym("fix"));
    let r1 = xao_st_t7_values_bind(laws, tmp_dir, lmap, iv_n);
    let r2 = xao_st_t7_nullable(laws, tmp_dir, tp_a);
    let r3 = xao_st_t7_typed_lambda(laws, tmp_dir, ep_e, lmap, iv_n);
    let r4 = xao_st_t7_effect_headers(laws, tmp_dir, tp_a, ep_e);
    let r5 = xao_st_t7_future_tuple(laws, tmp_dir);
    let r6 = xao_st_t7_audit_regressions(laws, tmp_dir, ep_e);
    if al_truthy(&(r1)) {
        if al_truthy(&(r2)) {
            if al_truthy(&(r3)) {
                (if al_truthy(&(r4)) { (if al_truthy(&(r5)) { r6 } else { None }) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// t7 part 1: (values T1 ...) types and typed bind/mv-let binders.
// !caps: (!io !fs !try)
pub fn xao_st_t7_values_bind(laws: Val, tmp_dir: Val, lmap: Val, iv_n: Val) -> Val {
    let val_types_ok = if al_truthy(&(xao_type_expr_p_with(vec![sym("values"), sym("i64")], None, None))) {
        if al_truthy(&(xao_type_expr_p_with(vec![sym("values"), sym("i64"), sym("str")], None, None))) {
            if al_truthy(&(xao_type_expr_p_with(
                    vec![sym("values"), vec![sym("?"), sym("i64")], vec![sym("tuple"), sym("i64"), sym("str")]],
                    None,
                    None
                ))) {
                if (xao_type_expr_p_with(sym("values"), None, true)).is_none() {
                    if (xao_type_expr_p_with(vec![sym("values")], None, true)).is_none() {
                        if (xao_type_expr_p_with(vec![sym("values"), sym("!vec")], None, true)).is_none() {
                            if (xao_type_expr_p_with(vec![sym("values"), sym("i64"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() {
                                if (xao_split_ret_refinement_with(vec![sym("values"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("values"), vec![sym("list"), sym("i64")]], None)) {
                                    if (xao_user_struct_ret_p(vec![sym("values"), sym("i64"), sym("str")])).is_none() {
                                        if al_truthy(&(xao_valid_typed_binders_p(vec![sym("a"), vec![sym("b"), sym("i64")], vec![sym("c"), vec![sym("?"), sym("str")]]]))) {
                                            (
                                                (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("!vec")], sym("b")])).is_none() &&
                                                (
                                                    (xao_valid_typed_binders_p(vec![vec![sym("a"), vec![sym("!vec"), sym("i64")]], sym("b")])).is_none() &&
                                                    (
                                                        (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("!map")]])).is_none() &&
                                                        (
                                                            (xao_valid_typed_binders_p(vec![vec![sym("a"), vec![sym("!map"), sym("str"), sym("i64")]]])).is_none() &&
                                                            (
                                                                (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("!i64-vec")]])).is_none() &&
                                                                (
                                                                    (xao_valid_typed_binders_p(vec![vec![sym("a"), vec![sym("?"), sym("!vec")]]])).is_none() &&
                                                                    (xao_valid_typed_binders_p(vec![vec![sym("a"), sym("i64"), vec![sym(">"), sym("a"), 0]]])).is_none()
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let bind_src = concat("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n", "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n", "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n", "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n", "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n", "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n");
    let bind_exp = vec![
        vec![
            sym("def"),
            sym("b1"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("values"), sym("i64"), sym("str")],
            vec![sym("values"), sym("n"), "ok"]
        ],
        vec![
            sym("def"),
            sym("b2"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("a"), sym("i64")], sym("b"), vec![sym("c"), vec![sym("?"), sym("str")]]],
                vec![sym("values"), sym("n"), 2, None],
                sym("n")
            ]
        ],
        vec![
            sym("def"),
            sym("b3"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("mv-let"),
                vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("str")]],
                vec![sym("values"), sym("n"), "s"],
                sym("n")
            ]
        ],
        vec![
            sym("def"),
            sym("b4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("n"), sym("i64")], vec![sym("b"), sym("str")]],
                vec![sym("values"), "bad", "s"],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("b5"),
            None,
            vec![
                sym("bind"),
                vec![vec![sym("fx+"), sym("i64")], sym("b")],
                vec![sym("values"), 1, 2],
                vec![sym("fx+"), 1, 2]
            ]
        ],
        vec![
            sym("def"),
            sym("b6"),
            vec![vec![sym("n"), sym("i64")], vec![sym("v"), sym("vec")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("a"), sym("!vec")], vec![sym("b"), sym("i64")]],
                vec![sym("values"), sym("v"), vec![sym("fx+"), sym("n"), 0]],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ]
    ];
    let bind_prog_ok = xao_st_check_prog("t7-typed-bind-prog", bind_src, bind_exp, laws);
    let bind_ver_ok = if al_truthy(&(xao_verify_one_step_ctx(
            vec![
                sym("bind"),
                vec![vec![sym("a"), sym("i64")], sym("b")],
                vec![sym("values"), vec![sym("fx+"), sym("n"), 0], 1],
                vec![sym("fx+"), sym("n"), 0]
            ],
            vec![
                sym("bind"),
                vec![vec![sym("a"), sym("i64")], sym("b")],
                vec![sym("values"), sym("n"), 1],
                vec![sym("fx+"), sym("n"), 0]
            ],
            sym("fxadd-zero-r"),
            sym("fwd"),
            lmap,
            None,
            HashMap::new(),
            iv_n
        ))) {
        if al_truthy(&(xao_verify_one_step_ctx(
                vec![
                    sym("mv-let"),
                    vec![vec![sym("a"), sym("i64")], sym("b")],
                    vec![sym("values"), 1, 2],
                    vec![sym("fx+"), sym("n"), 0]
                ],
                vec![sym("mv-let"), vec![vec![sym("a"), sym("i64")], sym("b")], vec![sym("values"), 1, 2], sym("n")],
                sym("fxadd-zero-r"),
                sym("fwd"),
                lmap,
                None,
                HashMap::new(),
                iv_n
            ))) {
            (
                (xao_verify_one_step_ctx(
                    vec![
                        sym("bind"),
                        vec![vec![sym("a"), sym("!vec")], sym("b")],
                        vec![sym("values"), sym("v"), 1],
                        vec![sym("fx+"), sym("n"), 0]
                    ],
                    vec![
                        sym("bind"),
                        vec![vec![sym("a"), sym("!vec")], sym("b")],
                        vec![sym("values"), sym("v"), 1],
                        sym("n")
                    ],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    HashMap::new(),
                    iv_n
                )).is_none() &&
                (xao_verify_one_step_ctx(
                    vec![
                        sym("bind"),
                        vec![vec![sym("a"), vec![sym("fx+"), sym("n"), 0]], sym("b")],
                        vec![sym("values"), 1, 2],
                        sym("a")
                    ],
                    vec![sym("bind"), vec![vec![sym("a"), sym("n")], sym("b")], vec![sym("values"), 1, 2], sym("a")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    HashMap::new(),
                    iv_n
                )).is_none()
            )
        } else {
            None
        }
    } else {
        None
    };
    let r1 = xao_st_report("t7-values-and-typed-bind", if al_truthy(&(val_types_ok)) {
        (if al_truthy(&(bind_prog_ok)) { bind_ver_ok } else { None })
    } else {
        None
    }, if (al_truthy(&(val_types_ok)) && al_truthy(&(bind_prog_ok)) && al_truthy(&(bind_ver_ok))) {
        "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected"
    } else {
        concat("val=", val_types_ok.to_string(), " prog=", bind_prog_ok.to_string(), " ver=", bind_ver_ok.to_string())
    });
    r1
}

/// t7 part 2: (? T) nullable types.
// !caps: (!io !fs !try)
pub fn xao_st_t7_nullable(laws: Val, tmp_dir: Val, tp_a: Val) -> Val {
    let opt_types_ok = if al_truthy(&(xao_builtin_type_ctor_p("?"))) {
        if al_truthy(&(xao_type_expr_p_with(vec![sym("?"), sym("i64")], None, None))) {
            if al_truthy(&(xao_type_expr_p_with(vec![sym("?"), vec![sym("list"), sym("i64")]], None, None))) {
                if al_truthy(&(xao_type_expr_p_with(vec![sym("?"), vec![sym("?"), sym("i64")]], None, None))) {
                    if al_truthy(&(xao_type_expr_p_with(vec![sym("?"), sym("a")], tp_a, None))) {
                        (
                            (xao_type_expr_p_with(sym("?"), None, true)).is_none() &&
                            (
                                (xao_type_expr_p_with(vec![sym("?")], None, true)).is_none() &&
                                (
                                    (xao_type_expr_p_with(vec![sym("?"), sym("i64"), sym("str")], None, true)).is_none() &&
                                    (
                                        (xao_type_expr_p_with(vec![sym("?"), sym("!vec")], None, true)).is_none() &&
                                        (
                                            (xao_type_expr_p_with(vec![sym("?"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() &&
                                            (
                                                (xao_type_expr_p_with(vec![sym("?"), vec![sym("?"), sym("!vec")]], None, true)).is_none() &&
                                                (
                                                    (xao_split_ret_refinement_with(vec![sym("?"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("?"), vec![sym("list"), sym("i64")]], None)) &&
                                                    (
                                                        (xao_split_ret_refinement_with(vec![sym("?"), vec![sym("?"), sym("i64")]], None) == cons(vec![sym("?"), vec![sym("?"), sym("i64")]], None)) &&
                                                        (
                                                            (xao_split_ret_refinement_with(
                                                                vec![vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]],
                                                                None
                                                            ) == cons(vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                            (
                                                                (xao_split_ret_refinement_with(vec![sym("option"), vec![sym("?"), sym("i64")]], None) == cons(vec![sym("option"), vec![sym("?"), sym("i64")]], None)) &&
                                                                (
                                                                    (xao_user_struct_ret_p(vec![sym("?"), sym("i64")])).is_none() &&
                                                                    (xao_user_struct_ret_p(vec![vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]])).is_none()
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
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let opt_src = concat("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n", "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n", "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n", "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n");
    let opt_exp = vec![
        vec![
            sym("def"),
            sym("q1"),
            vec![vec![sym("x"), vec![sym("?"), sym("i64")]], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("?"), sym("i64")],
            vec![sym("if"), vec![sym("null"), sym("x")], None, sym("n")]
        ],
        vec![
            sym("def"),
            sym("q2"),
            vec![vec![sym("x"), vec![sym("?"), sym("i64")]]],
            sym("->"),
            vec![sym("?"), sym("i64")],
            vec![sym("fx+"), sym("x"), 0]
        ],
        vec![
            sym("def"),
            sym("q3"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("?"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]],
            sym("n")
        ],
        vec![
            sym("def"),
            sym("q4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("?"), vec![sym("?"), sym("i64")]],
            sym("n")
        ]
    ];
    let opt_prog_ok = xao_st_check_prog("t7-nullable-prog", opt_src, opt_exp, laws);
    let r2 = xao_st_report("t7-nullable-type", (if al_truthy(&(opt_types_ok)) { opt_prog_ok } else { None }), "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected");
    r2
}

/// t7 part 3: optionally typed lambda params and return annotations.
// !caps: (!io !fs !try)
pub fn xao_st_t7_typed_lambda(laws: Val, tmp_dir: Val, ep_e: Val, lmap: Val, iv_n: Val) -> Val {
    let lam_val_ok = if al_truthy(&(xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")], sym("y")], vec![sym("+"), sym("x"), sym("y")]]))) {
        if al_truthy(&(xao_valid_lambda_form_p(
                vec![
                    sym("lambda"),
                    vec![vec![sym("x"), sym("i64")], sym("y")],
                    sym("->"),
                    sym("i64"),
                    vec![sym("+"), sym("x"), sym("y")]
                ]
            ))) {
            if al_truthy(&(xao_valid_lambda_form_p(vec![sym("lambda"), None, sym("->"), vec![sym("?"), sym("i64")], None]))) {
                if (xao_valid_lambda_form_p(
                        vec![
                            sym("lambda"),
                            vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                            sym("->"),
                            sym("i64"),
                            vec![sym("funcall"), sym("f"), 1]
                        ]
                    )).is_none() {
                    if al_truthy(&(xao_valid_lambda_form_with_p(
                            vec![
                                sym("lambda"),
                                vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                                sym("->"),
                                sym("i64"),
                                vec![sym("funcall"), sym("f"), 1]
                            ],
                            ep_e
                        ))) {
                        if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("x")])).is_none() {
                            if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), vec![sym("!vec"), sym("i64")]]], sym("x")])).is_none() {
                                if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!i64-vec")]], sym("x")])).is_none() {
                                    if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("x")])).is_none() {
                                        if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![sym("x")], sym("->"), vec![sym("!vec"), sym("i64")], sym("x")])).is_none() {
                                            if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!i64-vec"), sym("x")])).is_none() {
                                                if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64")])).is_none() {
                                                    if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("?"), sym("x")])).is_none() {
                                                        if (xao_valid_lambda_form_p(vec![sym("lambda"), vec![vec![sym("x"), sym("i64")]], sym("->"), vec![sym("tuple")], sym("x")])).is_none() {
                                                            if al_truthy(&(xao_pure_expr_p(
                                                                    vec![
                                                                        sym("lambda"),
                                                                        vec![vec![sym("x"), sym("i64")], sym("y")],
                                                                        sym("->"),
                                                                        sym("i64"),
                                                                        vec![sym("+"), sym("x"), sym("y")]
                                                                    ]
                                                                ))) {
                                                                (
                                                                    (xao_pure_expr_p(vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("x")])).is_none() &&
                                                                    (
                                                                        (xao_pure_expr_p(vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("x")])).is_none() &&
                                                                        (
                                                                            (xao_total_expr_p(
                                                                                vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("x")],
                                                                                HashMap::new(),
                                                                                HashMap::new()
                                                                            )).is_none() &&
                                                                            (xao_total_expr_p(
                                                                                vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("x")],
                                                                                HashMap::new(),
                                                                                HashMap::new()
                                                                            )).is_none()
                                                                        )
                                                                    )
                                                                )
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let lam_src = concat("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n", "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n", "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n", "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n", "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n", "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n");
    let lam_exp = vec![
        vec![
            sym("def"),
            sym("l1"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("fn"), vec![sym("i64"), sym("any")], sym("i64")],
            vec![sym("lambda"), vec![vec![sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("l2"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("fn"), vec![sym("i64")], vec![sym("tuple"), sym("i64"), sym("str")]],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                vec![sym("tuple"), sym("i64"), sym("str")],
                vec![sym("vec"), sym("n"), "a"]
            ]
        ],
        vec![
            sym("def"),
            sym("l3"),
            vec![vec![sym("x"), sym("i64")]],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), sym("x"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("l4"),
            None,
            vec![
                sym("lambda"),
                vec![vec![sym("fx+"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), 1, 2]
            ]
        ],
        vec![
            sym("def"),
            sym("l5"),
            vec![vec![sym("n"), sym("i64")]],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("!vec")]],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            sym("l6"),
            vec![vec![sym("n"), sym("i64")]],
            vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), vec![sym("fx+"), sym("n"), 0]]
        ]
    ];
    let lam_prog_ok = xao_st_check_prog("t7-typed-lambda-prog", lam_src, lam_exp, laws);
    let lam_ver_ok = if al_truthy(&(xao_verify_one_step_ctx(
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                vec![sym("fx+"), sym("n"), 0]
            ],
            vec![sym("lambda"), vec![vec![sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")],
            sym("fxadd-zero-r"),
            sym("fwd"),
            lmap,
            None,
            HashMap::new(),
            iv_n
        ))) {
        (
            (xao_verify_one_step_ctx(
                vec![
                    sym("lambda"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("tuple"), vec![sym("fx+"), sym("n"), 0], sym("str")],
                    sym("x")
                ],
                vec![
                    sym("lambda"),
                    vec![vec![sym("x"), sym("i64")]],
                    sym("->"),
                    vec![sym("tuple"), sym("n"), sym("str")],
                    sym("x")
                ],
                sym("fxadd-zero-r"),
                sym("fwd"),
                lmap,
                None,
                HashMap::new(),
                iv_n
            )).is_none() &&
            (
                (xao_verify_one_step_ctx(
                    vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("!vec")]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("fx+"), sym("n"), 0]
                    ],
                    vec![sym("lambda"), vec![vec![sym("x"), sym("!vec")]], sym("->"), sym("i64"), sym("n")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    HashMap::new(),
                    iv_n
                )).is_none() &&
                (
                    (xao_verify_one_step_ctx(
                        vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), vec![sym("fx+"), sym("n"), 0]],
                        vec![sym("lambda"), vec![sym("x")], sym("->"), sym("!vec"), sym("n")],
                        sym("fxadd-zero-r"),
                        sym("fwd"),
                        lmap,
                        None,
                        HashMap::new(),
                        iv_n
                    )).is_none() &&
                    (
                        (!((head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))"))).is_none())) &&
                        (head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->>)))"))).is_none()
                    )
                )
            )
        )
    } else {
        None
    };
    let r3 = xao_st_report("t7-typed-lambda", if al_truthy(&(lam_val_ok)) {
        (if al_truthy(&(lam_prog_ok)) { lam_ver_ok } else { None })
    } else {
        None
    }, "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected");
    r3
}

/// t7 part 4: 3-arg (fn (A ...) R eff) types and effect-polymorphic (def (name a !e) ...) headers.
// !caps: (!io !fs !try)
pub fn xao_st_t7_effect_headers(laws: Val, tmp_dir: Val, tp_a: Val, ep_e: Val) -> Val {
    let eff_hdr_ok = if al_truthy(&(xao_eparam_sym_p(sym("!e")))) {
        if al_truthy(&(xao_eparam_sym_p(sym("!eff1")))) {
            if xao_eparam_sym_p(sym("!")).is_none() {
                if xao_eparam_sym_p(sym("!io")).is_none() {
                    if xao_eparam_sym_p(sym("!fs-ro")).is_none() {
                        if xao_eparam_sym_p(sym("!pure")).is_none() {
                            if xao_eparam_sym_p(sym("!dyn")).is_none() {
                                if xao_eparam_sym_p(sym("!vec")).is_none() {
                                    if xao_eparam_sym_p(sym("!map")).is_none() {
                                        if xao_eparam_sym_p(sym("!i64-vec")).is_none() {
                                            if xao_eparam_sym_p(sym("!u8-vec")).is_none() {
                                                if xao_eparam_sym_p(sym("e")).is_none() {
                                                    if al_truthy(&(xao_fn_hdr_valid_p(vec![sym("f"), sym("!e")]))) {
                                                        if (xao_fn_hdr_name(vec![sym("f"), sym("!e")]) == sym("f")) {
                                                            if (xao_fn_hdr_tparams(vec![sym("f"), sym("!e")])).is_none() {
                                                                if (xao_fn_hdr_eparams(vec![sym("f"), sym("!e")]) == vec![sym("!e")]) {
                                                                    if al_truthy(&(xao_fn_hdr_valid_p(vec![sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]))) {
                                                                        if (xao_fn_hdr_tparams(vec![sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]) == vec![sym("a"), sym("b")]) {
                                                                            if (xao_fn_hdr_eparams(vec![sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]) == vec![sym("!e1"), sym("!e2")]) {
                                                                                if (xao_fn_hdr_valid_p(vec![sym("f"), sym("a"), sym("a")])).is_none() {
                                                                                    if (xao_fn_hdr_valid_p(vec![sym("f"), sym("a"), sym("a")])).is_none() {
                                                                                        if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!e"), sym("!e")])).is_none() {
                                                                                            if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!e"), sym("!e")])).is_none() {
                                                                                                if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!io")])).is_none() {
                                                                                                    if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!pure")])).is_none() {
                                                                                                        if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!vec")])).is_none() {
                                                                                                            if (xao_fn_hdr_valid_p(vec![sym("f"), sym("!")])).is_none() {
                                                                                                                if al_truthy(&(xao_type_hdr_valid_p(sym("box")))) {
                                                                                                                    if al_truthy(&(xao_type_hdr_valid_p(vec![sym("box"), sym("a")]))) {
                                                                                                                        if al_truthy(&(xao_type_hdr_valid_p(vec![sym("box"), sym("!e")]))) {
                                                                                                                            if al_truthy(&(xao_type_hdr_valid_p(vec![sym("box"), sym("a"), sym("!e")]))) {
                                                                                                                                if (xao_type_hdr_valid_p(vec![sym("box"), sym("!io")])).is_none() {
                                                                                                                                    if (xao_type_hdr_valid_p(vec![sym("box"), sym("!vec")])).is_none() {
                                                                                                                                        if (xao_type_hdr_valid_p(vec![sym("box"), sym("a"), sym("a")])).is_none() {
                                                                                                                                            if xao_type_hdr_valid_p(vec![sym("box")]).is_none() {
                                                                                                                                                if al_truthy(&(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), None], None, None, None))) {
                                                                                                                                                    if al_truthy(&(xao_type_expr_p_with_eff(
                                                                                                                                                            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!pure")],
                                                                                                                                                            None,
                                                                                                                                                            None,
                                                                                                                                                            None
                                                                                                                                                        ))) {
                                                                                                                                                        if al_truthy(&(xao_type_expr_p_with_eff(
                                                                                                                                                                vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!io")],
                                                                                                                                                                None,
                                                                                                                                                                None,
                                                                                                                                                                None
                                                                                                                                                            ))) {
                                                                                                                                                            if al_truthy(&(xao_type_expr_p_with_eff(
                                                                                                                                                                    vec![sym("fn"), vec![sym("i64")], sym("i64"), vec![sym("!io"), sym("!fs-ro")]],
                                                                                                                                                                    None,
                                                                                                                                                                    None,
                                                                                                                                                                    None
                                                                                                                                                                ))) {
                                                                                                                                                                if al_truthy(&(xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("a")], sym("a"), sym("!e")], tp_a, ep_e, None))) {
                                                                                                                                                                    if al_truthy(&(xao_type_expr_p_with_eff(
                                                                                                                                                                            vec![sym("fn"), vec![sym("a")], sym("a"), vec![sym("!io"), sym("!e")]],
                                                                                                                                                                            tp_a,
                                                                                                                                                                            ep_e,
                                                                                                                                                                            None
                                                                                                                                                                        ))) {
                                                                                                                                                                        if (xao_type_expr_p_with_eff(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")], None, None, true)).is_none() {
                                                                                                                                                                            if (xao_type_expr_p_with_eff(
                                                                                                                                                                                    vec![sym("fn"), vec![sym("i64")], sym("i64"), vec![sym("!io"), sym("!e")]],
                                                                                                                                                                                    None,
                                                                                                                                                                                    None,
                                                                                                                                                                                    true
                                                                                                                                                                                )).is_none() {
                                                                                                                                                                                if (xao_type_expr_p_with_eff(
                                                                                                                                                                                        vec![sym("fn"), vec![sym("i64")], sym("i64"), vec![sym("!pure"), sym("!io")]],
                                                                                                                                                                                        None,
                                                                                                                                                                                        ep_e,
                                                                                                                                                                                        true
                                                                                                                                                                                    )).is_none() {
                                                                                                                                                                                    if (xao_type_expr_p_with_eff(
                                                                                                                                                                                            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!vec")],
                                                                                                                                                                                            None,
                                                                                                                                                                                            ep_e,
                                                                                                                                                                                            true
                                                                                                                                                                                        )).is_none() {
                                                                                                                                                                                        if (xao_type_expr_p_with_eff(
                                                                                                                                                                                                vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("foo")],
                                                                                                                                                                                                None,
                                                                                                                                                                                                ep_e,
                                                                                                                                                                                                true
                                                                                                                                                                                            )).is_none() {
                                                                                                                                                                                            if al_truthy(&(xao_valid_cap_spec_with_p(sym("!e"), ep_e))) {
                                                                                                                                                                                                if al_truthy(&(xao_valid_cap_spec_with_p(vec![sym("!io"), sym("!e")], ep_e))) {
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (xao_valid_cap_spec_with_p(sym("!e"), None)).is_none() &&
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                                vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                                                                                                                                                                                                                None,
                                                                                                                                                                                                                ep_e
                                                                                                                                                                                                            ) == cons(vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")], None)) &&
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                                    vec![
                                                                                                                                                                                                                        vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                                                                                                                                                                                                                        vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                                                                                                                    ],
                                                                                                                                                                                                                    None,
                                                                                                                                                                                                                    ep_e
                                                                                                                                                                                                                ) == cons(
                                                                                                                                                                                                                    vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                                                                                                                                                                                                                    vec![sym("not"), vec![sym("null"), sym("result")]]
                                                                                                                                                                                                                )) &&
                                                                                                                                                                                                                (xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                                    vec![sym("option"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                                                                                                                                                                                                                    None,
                                                                                                                                                                                                                    ep_e
                                                                                                                                                                                                                ) == cons(vec![sym("option"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]], None))
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                } else {
                                                                                                                                                                                                    None
                                                                                                                                                                                                }
                                                                                                                                                                                            } else {
                                                                                                                                                                                                None
                                                                                                                                                                                            }
                                                                                                                                                                                        } else {
                                                                                                                                                                                            None
                                                                                                                                                                                        }
                                                                                                                                                                                    } else {
                                                                                                                                                                                        None
                                                                                                                                                                                    }
                                                                                                                                                                                } else {
                                                                                                                                                                                    None
                                                                                                                                                                                }
                                                                                                                                                                            } else {
                                                                                                                                                                                None
                                                                                                                                                                            }
                                                                                                                                                                        } else {
                                                                                                                                                                            None
                                                                                                                                                                        }
                                                                                                                                                                    } else {
                                                                                                                                                                        None
                                                                                                                                                                    }
                                                                                                                                                                } else {
                                                                                                                                                                    None
                                                                                                                                                                }
                                                                                                                                                            } else {
                                                                                                                                                                None
                                                                                                                                                            }
                                                                                                                                                        } else {
                                                                                                                                                            None
                                                                                                                                                        }
                                                                                                                                                    } else {
                                                                                                                                                        None
                                                                                                                                                    }
                                                                                                                                                } else {
                                                                                                                                                    None
                                                                                                                                                }
                                                                                                                                            } else {
                                                                                                                                                None
                                                                                                                                            }
                                                                                                                                        } else {
                                                                                                                                            None
                                                                                                                                        }
                                                                                                                                    } else {
                                                                                                                                        None
                                                                                                                                    }
                                                                                                                                } else {
                                                                                                                                    None
                                                                                                                                }
                                                                                                                            } else {
                                                                                                                                None
                                                                                                                            }
                                                                                                                        } else {
                                                                                                                            None
                                                                                                                        }
                                                                                                                    } else {
                                                                                                                        None
                                                                                                                    }
                                                                                                                } else {
                                                                                                                    None
                                                                                                                }
                                                                                                            } else {
                                                                                                                None
                                                                                                            }
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let eff_src = concat("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n", "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n", "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n", "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n", "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n");
    let eff_exp = vec![
        vec![
            sym("def"),
            vec![sym("apply1"), sym("!e")],
            vec![
                vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            sym("i64"),
            sym("!e"),
            vec![sym("funcall"), sym("f"), sym("n")]
        ],
        vec![
            sym("def-"),
            vec![sym("apply2"), sym("a"), sym("!e")],
            vec![
                vec![sym("f"), vec![sym("fn"), vec![sym("a")], sym("a"), sym("!e")]],
                vec![sym("x"), sym("a")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            sym("a"),
            vec![sym("!io"), sym("!e")],
            vec![sym("print"), vec![sym("fx+"), sym("n"), 0]],
            vec![sym("funcall"), sym("f"), sym("x")]
        ],
        vec![
            sym("defun"),
            vec![sym("make-fn"), sym("!e")],
            vec![
                vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
            vec![
                sym("lambda"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("funcall"), sym("f"), sym("n")]
            ]
        ],
        vec![
            sym("def"),
            vec![sym("bad-cap"), sym("!io")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("n"), 0]
        ],
        vec![
            sym("def"),
            vec![sym("bad-dup"), sym("!e"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("n"), 0]
        ]
    ];
    let eff_prog_ok = xao_st_check_prog("t7-effect-poly-prog", eff_src, eff_exp, laws);
    let eff_imp_forms = tail(xao_parse_program("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"));
    let eff_imp_map = xao_find_impure_defuns(eff_imp_forms);
    let eff_cert_p = xao_parse_program("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))");
    let eff_extra_ok = if eff_imp_map.contains_key(sym("poly-e")) {
        if (!eff_imp_map.contains_key(sym("pure-a"))) {
            if al_truthy(&(head(eff_cert_p))) {
                if al_truthy(&({
                        let (of, _sv, cr) = xao_optimize_program_cert_ex(tail(eff_cert_p), laws, 4, 250, true);
                        if (of == vec![
                                vec![
                                    sym("def"),
                                    vec![sym("poly-lean"), sym("!e")],
                                    vec![vec![sym("n"), sym("i64")]],
                                    sym("->"),
                                    sym("i64"),
                                    sym("!e"),
                                    sym("n")
                                ]
                            ]) {
                            xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_poly_lean_sound")
                        } else {
                            None
                        }
                    })) {
                    (
                        (!((head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))"))).is_none())) &&
                        (head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->>))"))).is_none()
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r4 = xao_st_report("t7-effect-fn-and-poly-headers", if al_truthy(&(eff_hdr_ok)) {
        (if al_truthy(&(eff_prog_ok)) { eff_extra_ok } else { None })
    } else {
        None
    }, "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and type-header !e validation verified");
    r4
}

/// t7 part 5: future / (future T) and (tuple T1 ...) types.
// !caps: (!io !fs !try)
pub fn xao_st_t7_future_tuple(laws: Val, tmp_dir: Val) -> Val {
    let ft_types_ok = if al_truthy(&(xao_builtin_type_ctor_p("future"))) {
        if al_truthy(&(xao_builtin_type_ctor_p("tuple"))) {
            if al_truthy(&(xao_known_field_type_p(sym("future")))) {
                if al_truthy(&(xao_type_expr_p_with(sym("future"), None, None))) {
                    if al_truthy(&(xao_type_expr_p_with(vec![sym("future"), sym("i64")], None, None))) {
                        if al_truthy(&(xao_type_expr_p_with(vec![sym("future"), vec![sym("list"), sym("i64")]], None, None))) {
                            if (xao_type_expr_p_with(vec![sym("future")], None, true)).is_none() {
                                if (xao_type_expr_p_with(vec![sym("future"), sym("i64"), sym("str")], None, true)).is_none() {
                                    if (xao_type_expr_p_with(vec![sym("future"), sym("!vec")], None, true)).is_none() {
                                        if (xao_type_expr_p_with(vec![sym("future"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() {
                                            if al_truthy(&(xao_type_expr_p_with(vec![sym("tuple"), sym("i64")], None, None))) {
                                                if al_truthy(&(xao_type_expr_p_with(vec![sym("tuple"), sym("i64"), sym("str"), sym("bool")], None, None))) {
                                                    if al_truthy(&(xao_type_expr_p_with(
                                                            vec![sym("tuple"), vec![sym("?"), sym("i64")], vec![sym("future"), sym("str")]],
                                                            None,
                                                            None
                                                        ))) {
                                                        (
                                                            (xao_type_expr_p_with(sym("tuple"), None, true)).is_none() &&
                                                            (
                                                                (xao_type_expr_p_with(vec![sym("tuple")], None, true)).is_none() &&
                                                                (
                                                                    (xao_type_expr_p_with(vec![sym("tuple"), sym("!vec")], None, true)).is_none() &&
                                                                    (
                                                                        (xao_type_expr_p_with(vec![sym("tuple"), sym("i64"), vec![sym("!vec"), sym("i64")]], None, true)).is_none() &&
                                                                        (
                                                                            (xao_split_ret_refinement_with(vec![sym("future"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("future"), vec![sym("list"), sym("i64")]], None)) &&
                                                                            (
                                                                                (xao_split_ret_refinement_with(
                                                                                    vec![sym("future"), vec![sym("not"), vec![sym("null"), sym("result")]]],
                                                                                    None
                                                                                ) == cons(sym("future"), vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                                                (
                                                                                    (xao_split_ret_refinement_with(
                                                                                        vec![vec![sym("future"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]],
                                                                                        None
                                                                                    ) == cons(vec![sym("future"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                                                    (
                                                                                        (xao_split_ret_refinement_with(vec![sym("tuple"), vec![sym("list"), sym("i64")]], None) == cons(vec![sym("tuple"), vec![sym("list"), sym("i64")]], None)) &&
                                                                                        (
                                                                                            (xao_split_ret_refinement_with(
                                                                                                vec![vec![sym("tuple"), sym("i64"), sym("str")], vec![sym("not"), vec![sym("null"), sym("result")]]],
                                                                                                None
                                                                                            ) == cons(vec![sym("tuple"), sym("i64"), sym("str")], vec![sym("not"), vec![sym("null"), sym("result")]])) &&
                                                                                            (
                                                                                                xao_user_struct_ret_p(sym("future")).is_none() &&
                                                                                                (
                                                                                                    (xao_user_struct_ret_p(vec![sym("future"), sym("i64")])).is_none() &&
                                                                                                    (
                                                                                                        (xao_user_struct_ret_p(vec![sym("tuple"), sym("i64"), sym("str")])).is_none() &&
                                                                                                        (
                                                                                                            (xao_pure_expr_p(vec![sym("future"), vec![sym("+"), 1, 2]])).is_none() &&
                                                                                                            (
                                                                                                                (xao_pure_expr_p(vec![sym("spawn-future"), vec![sym("+"), 1, 2]])).is_none() &&
                                                                                                                (xao_pure_expr_p(vec![sym("force"), sym("f")])).is_none()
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
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let ft_src = concat("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n", "(def f2 ((n i64)) -> future (future (fx* n 1)))\n", "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n", "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n");
    let ft_exp = vec![
        vec![
            sym("def"),
            sym("f1"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("future"), sym("i64")],
            vec![sym("future"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("f2"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("future"),
            vec![sym("future"), sym("n")]
        ],
        vec![
            sym("def"),
            sym("f3"),
            vec![vec![sym("n"), sym("i64")], vec![sym("t1"), vec![sym("tuple"), sym("i64"), sym("str")]]],
            sym("->"),
            vec![sym("tuple"), sym("i64"), sym("str")],
            vec![sym("vec"), sym("n"), "x"]
        ],
        vec![
            sym("def"),
            sym("f4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![vec![sym("tuple"), sym("i64"), sym("i64")], vec![sym("not"), vec![sym("null"), sym("result")]]],
            vec![sym("vec"), sym("n"), sym("n")]
        ]
    ];
    let ft_prog_ok = xao_st_check_prog("t7-future-tuple-prog", ft_src, ft_exp, laws);
    let r5 = xao_st_report("t7-future-and-tuple-types", (if al_truthy(&(ft_types_ok)) { ft_prog_ok } else { None }), "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized");
    r5
}

/// t7 part 6: audit regressions H-1 (empty symbol headers), M-1 (undeclared !e fails closed) and L-1
/// ((struct !vec/!e/||)).
// !caps: (!io !fs !try)
pub fn xao_st_t7_audit_regressions(laws: Val, tmp_dir: Val, ep_e: Val) -> Val {
    let empty_sym = string_to_symbol("");
    let h1_ok = if (xao_fn_hdr_valid_p(vec![sym("f"), empty_sym])).is_none() {
        if xao_fn_hdr_valid_p(empty_sym).is_none() {
            if (xao_fn_hdr_valid_p(vec![empty_sym, sym("a")])).is_none() {
                if xao_type_hdr_valid_p(empty_sym).is_none() {
                    if (xao_type_hdr_valid_p(vec![sym("box"), empty_sym])).is_none() {
                        if (xao_type_hdr_valid_p(vec![empty_sym, sym("a")])).is_none() {
                            {
                                let p_emp = xao_parse_program("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n");
                                if al_truthy(&(head(p_emp))) {
                                    {
                                        let (of, _sv, _cr) = xao_optimize_program_guarded(tail(p_emp), laws, 4, 250, None, tmp_dir);
                                        (of == tail(p_emp))
                                    }
                                } else {
                                    None
                                }
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let m1_src = concat("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n", "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n", "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n", "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n", "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n", "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n");
    let m1_exp = vec![
        vec![
            sym("def"),
            sym("f1"),
            None,
            vec![
                sym("car"),
                vec![
                    sym("cons"),
                    42,
                    vec![
                        sym("lambda"),
                        vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                        sym("->"),
                        sym("i64"),
                        1
                    ]
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("f2"),
            None,
            vec![
                sym("car"),
                vec![
                    sym("cons"),
                    42,
                    vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")],
                        sym("x")
                    ]
                ]
            ]
        ],
        vec![
            sym("def"),
            sym("f3"),
            None,
            vec![
                sym("if"),
                vec![
                    sym("lambda"),
                    vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                    sym("->"),
                    sym("i64"),
                    1
                ],
                42,
                42
            ]
        ],
        vec![
            sym("def"),
            sym("f4"),
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![
                sym("bind"),
                vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                vec![sym("values"), 1],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            vec![sym("f5"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            vec![
                sym("bind"),
                vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]],
                vec![sym("values"), 1],
                vec![sym("fx+"), sym("n"), 0]
            ]
        ],
        vec![
            sym("def"),
            vec![sym("g-poly"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            vec![
                sym("bind"),
                vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                vec![
                    sym("values"),
                    vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("+"), sym("x"), 1]
                    ]
                ],
                sym("n")
            ]
        ],
        vec![
            sym("def"),
            vec![sym("h-poly"), sym("!e")],
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![
                sym("fn"),
                vec![vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]],
                sym("i64"),
                sym("!e")
            ],
            vec![
                sym("lambda"),
                vec![vec![sym("f"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                sym("->"),
                sym("i64"),
                vec![sym("funcall"), sym("f"), sym("n")]
            ]
        ]
    ];
    let m1_ok = if (xao_valid_typed_binders_p(vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")]]])).is_none() {
        if al_truthy(&(xao_valid_typed_binders_with_p(
                vec![vec![sym("g"), vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")]]],
                ep_e
            ))) {
            if (xao_valid_lambda_form_p(
                    vec![
                        sym("lambda"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!undeclared")],
                        sym("x")
                    ]
                )).is_none() {
                if al_truthy(&(xao_valid_lambda_form_with_p(
                        vec![
                            sym("lambda"),
                            vec![vec![sym("x"), sym("i64")]],
                            sym("->"),
                            vec![sym("fn"), vec![sym("i64")], sym("i64"), sym("!e")],
                            sym("x")
                        ],
                        ep_e
                    ))) {
                    xao_st_check_prog("t7-m1-undeclared-eff-prog", m1_src, m1_exp, laws)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let l1_ok = if al_truthy(&(xao_type_expr_p_with(vec![sym("struct"), sym("foo")], None, None))) {
        (
            (xao_type_expr_p_with(vec![sym("struct"), sym("!vec")], None, true)).is_none() &&
            (
                (xao_type_expr_p_with(vec![sym("struct"), sym("!e")], None, true)).is_none() &&
                (
                    (xao_type_expr_p_with_eff(vec![sym("struct"), sym("!e")], None, ep_e, true)).is_none() &&
                    (xao_type_expr_p_with(vec![sym("struct"), empty_sym], None, true)).is_none()
                )
            )
        )
    } else {
        None
    };
    let r6 = xao_st_report("t7-audit-regressions-h1-m1-l1", (if al_truthy(&(h1_ok)) { (if al_truthy(&(m1_ok)) { l1_ok } else { None }) } else { None }), if (al_truthy(&(h1_ok)) && al_truthy(&(m1_ok)) && al_truthy(&(l1_ok))) {
        "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified"
    } else {
        concat("h1=", h1_ok.to_string(), " m1=", m1_ok.to_string(), " l1=", l1_ok.to_string())
    });
    r6
}

/// Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
/// rewritten == verified == rcnt.
// !caps: (!io !fs-ro !try)
pub fn xao_st_check_guarded(name: Val, src: Val, expected_forms: Val, rcnt: i64, dir: Val, laws: Val) -> Val {
    let pres = xao_parse_program(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (oforms, sv, _cr) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir);
        xao_st_report(name, ((oforms == expected_forms) && ((al_at(sv, 1) == rcnt) && (al_at(sv, 2) == rcnt))), concat(format_program(xao_fl_dec(oforms)), " rewritten=", (al_at(sv, 1)).to_string(), " verified=", (al_at(sv, 2)).to_string()))
    }
}

/// Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
/// rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
// !caps: (!io !fs-ro !try)
pub fn xao_st_kept_guarded(name: Val, src: Val, dir: Val, laws: Val) -> Val {
    let pres = xao_parse_program(src);
    if head(pres).is_none() {
        xao_st_report(name, None, tail(pres))
    } else {
        let (of1, sv1, _c1) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir);
        let (of2, sv2, cr2) = xao_optimize_program_guarded(tail(pres), laws, 4, 250, true, dir);
        xao_st_report(name, (
            (of1 == tail(pres)) &&
            (
                (of2 == tail(pres)) &&
                ((al_at(sv1, 1) == 0) && ((al_at(sv1, 2) == 0) && ((al_at(sv2, 1) == 0) && cr2.is_none())))
            )
        ), concat(format_program(xao_fl_dec(of1)), " rewritten=", (al_at(sv1, 1)).to_string()))
    }
}

/// Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
/// def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_syntax_slots(laws: Val, tmp_dir: Val) -> Val {
    xao_all_pass(
        xao_st_kept_guarded_list(vec![
            cons("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))"),
            cons("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))"),
            cons("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))"),
            cons("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))"),
            cons("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))"),
            cons("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))"),
            cons("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))"),
            cons("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))"),
            cons("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))"),
            cons(
                "opt1-dyn-head-literals",
                "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))"
            ),
            cons("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))"),
            cons("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))"),
            cons(
                "opt1-dyn-head-verbatim",
                "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))"
            ),
            cons("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))")
        ], tmp_dir, laws),
        xao_st_check_guarded("opt1-dyn-head-args-opt", "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym("and"), vec![sym("y"), sym("i64")]],
                vec![vec![sym("if"), true, sym("and"), sym("and")], sym("y"), 20]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons(
                "opt2-hdr-requires",
                "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)"
            ),
            cons("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)"),
            cons("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)"),
            cons("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)"),
            cons("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)"),
            cons("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)"),
            cons(
                "opt2-hdr-after-ret-and-cap",
                "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)"
            ),
            cons(
                "opt2-hdr-after-contract",
                "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)"
            )
        ], tmp_dir, laws),
        xao_st_check_guarded("opt2-hdr-rest-still-opt", "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))", vec![
            vec![sym("def"), sym("requires"), vec![sym("s")], sym("!io"), vec![sym("print"), sym("s")], None],
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                sym("!io"),
                vec![sym("if"), true, vec![sym("requires"), "S"], vec![sym("requires"), "S"]],
                sym("x")
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))"),
            cons("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))"),
            cons("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))"),
            cons(
                "opt3-recv-match-when",
                "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))"
            )
        ], tmp_dir, laws),
        xao_st_check_guarded("opt3-match-rest-still-opt", "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym(":when"), vec![sym("x"), sym("i64")]],
                vec![
                    sym("match"),
                    1,
                    vec![sym("_"), vec![sym("if"), true, sym(":when"), sym(":when")], sym("x"), 42]
                ]
            ]
        ], 1, tmp_dir, laws),
        xao_st_check_guarded("opt3-guarded-body-free", "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym(":when"), vec![sym("x"), sym("i64")]],
                vec![sym("match"), 1, vec![sym("_"), sym(":when"), true, sym(":when"), sym("x")]]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))"),
            cons("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))")
        ], tmp_dir, laws),
        xao_st_check_guarded("opt3-cond-test-still-opt", "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")]],
                vec![sym("cond"), vec![vec![sym(">"), sym("x"), 0], 1], vec![true, 2]]
            ]
        ], 1, tmp_dir, laws)
    )
}

/// Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
/// clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
// !caps: (!io !fs !try)
pub fn xao_st_test_macro_guard_2(laws: Val, tmp_dir: Val) -> Val {
    let libd = xao_path_join(tmp_dir, "o4lib");
    let _m1 = sys_mkdir(libd);
    let _w1 = write_file(xao_path_join(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n");
    let _w2 = write_file(
        xao_path_join(tmp_dir, "genmod.aln"),
        "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    );
    let _w3 = write_file(
        xao_path_join(tmp_dir, "o5gen.aln"),
        "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    );
    let _w4 = write_file(xao_path_join(tmp_dir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n");
    let _w5 = write_file(
        xao_path_join(tmp_dir, "o5mm.aln"),
        "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
    );
    let _w6 = write_file(
        xao_path_join(tmp_dir, "o9mq.aln"),
        "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
    );
    let o9_path = xao_path_join(tmp_dir, "o9main.aln");
    let _w7 = write_file(o9_path, "(import o9mq)\n(def main () (qi (->>)))\n");
    let o9b_path = xao_path_join(tmp_dir, "o9miss.aln");
    let _w8 = write_file(o9b_path, "(import o9nosuch)\n(def main () (foo (->>)))\n");
    let o4_src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))";
    let o4_p = xao_parse_program(o4_src);
    let o4_lean_ok = if al_truthy(&(head(o4_p))) {
        {
            let (_of, sv, cr) = xao_optimize_program_guarded(tail(o4_p), laws, 4, 250, true, tmp_dir);
            let lean = xao_emit_lean_proof_text(cr, laws);
            (
                (al_at(sv, 0) == 2) &&
                (
                    (al_at(sv, 1) == 0) &&
                    (
                        (al_at(sv, 2) == 0) &&
                        (cr.is_none() && (!(al_truthy(&(xao_str_contains_p(lean, "theorem opt_f_sound"))))))
                    )
                )
            )
        }
    } else {
        None
    };
    let o4_lib_p = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))");
    let o4_lib_ok = if al_truthy(&(head(o4_lib_p))) {
        {
            let (of, sv, _cr) = xao_optimize_program_guarded_ex(tail(o4_lib_p), laws, 4, 250, None, tmp_dir, vec![libd]);
            (
                (of == vec![
                    vec![sym("import"), sym("o4ext")],
                    vec![
                        sym("def"),
                        sym("f"),
                        vec![vec![sym("x"), sym("i64")]],
                        sym("->"),
                        sym("i64"),
                        vec![sym("fx*"), sym("x"), 8]
                    ],
                    vec![sym("def"), sym("g"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                ]) &&
                (al_at(sv, 1) == 1)
            )
        }
    } else {
        None
    };
    let o9_file = xao_parse_program_file(o9_path, None);
    let o9_miss = xao_parse_program_file(o9b_path, None);
    let big_src = concat("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))", " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))");
    xao_all_pass(
        xao_st_report("opt4-strict-lean-honest", o4_lean_ok, "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"),
        xao_st_kept_guarded("opt4-strict-car", o4_src, tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons(
                "opt4-strict-plus",
                "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))"
            ),
            cons(
                "opt4-strict-fxmul",
                "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))"
            ),
            cons(
                "opt4-strict-in-module",
                "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))"
            ),
            cons("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))"),
            cons(
                "opt4-unresolved-import",
                "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))"
            )
        ], tmp_dir, laws),
        xao_st_report("opt4-lib-dir-import-shadows", o4_lib_ok, "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"),
        xao_st_kept_guarded_list(vec![
            cons(
                "opt5-ext-module-macro-call",
                "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
            ),
            cons("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))"),
            cons("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))"),
            cons(
                "opt6-case-quote-clause",
                "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))"
            ),
            cons(
                "opt6-cond-quote-clause",
                "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))"
            ),
            cons(
                "opt6-let-quote-binding",
                "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))"
            )
        ], tmp_dir, laws),
        xao_st_check_guarded("opt6-other-defs-still-opt", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))", vec![
            vec![
                sym("defmacro"),
                sym("mym"),
                vec![sym("x")],
                vec![sym("list"), vec![sym("quote"), sym("quote")], sym("x")]
            ],
            vec![
                sym("def"),
                sym("f"),
                vec![sym("k")],
                vec![
                    sym("case"),
                    sym("k"),
                    vec![sym("quote"), vec![sym("mym"), vec![sym("fx+"), 1, 2]]],
                    vec![sym("else"), 0]
                ]
            ],
            vec![sym("def"), sym("g"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded("opt7-kept-sentinel-swap", "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))", tmp_dir, laws),
        xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", big_src, tmp_dir, laws),
        xao_st_check_guarded("opt7-positional-restore", "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))", vec![
            vec![sym("defmacro"), sym("idm"), vec![sym("x")], sym("x")],
            vec![
                sym("module"),
                sym("a"),
                vec![sym("export"), sym("f"), sym("g")],
                vec![sym("def"), sym("f"), vec![sym("x")], vec![sym("idm"), vec![sym("+"), sym("x"), 1]]],
                vec![sym("def"), sym("g"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
            ],
            vec![
                sym("module"),
                sym("b"),
                vec![sym("export"), sym("f")],
                vec![sym("def"), sym("f"), vec![sym("x")], vec![sym("idm"), sym("x")]],
                vec![sym("def"), sym("h"), vec![vec![sym("z"), sym("i64")]], sym("->"), sym("i64"), sym("z")]
            ]
        ], 2, tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons(
                "opt8-dotted-qq",
                "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))"
            ),
            cons(
                "opt8-nested-dotted-qq",
                "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))"
            ),
            cons(
                "opt8-defmacro-dotted-rest",
                "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))"
            )
        ], tmp_dir, laws),
        xao_st_report("opt8-improper-still-rejected", (
            (head(xao_parse_program("(def f (x) `(a ,(b . c)))"))).is_none() &&
            (
                (head(xao_parse_program("(def f () (quote a . 1.5))"))).is_none() &&
                (
                    (head(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))).is_none() &&
                    (
                        (head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))).is_none() &&
                        (
                            (head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))).is_none() &&
                            (
                                (head(xao_parse_program("(def f (x) `(a ,@(list . x)))"))).is_none() &&
                                (
                                    (head(xao_parse_program("(defmacro m (a . 5) a)"))).is_none() &&
                                    (
                                        (head(xao_parse_program("(def f (a . rest) a)"))).is_none() &&
                                        (
                                            (head(xao_parse_program("(def f (x) `(a (unquote . x)))"))).is_none() &&
                                            (
                                                (head(xao_parse_program("(def f (x) (quasiquote . x))"))).is_none() &&
                                                (
                                                    (head(xao_parse_program("quote (a . b)"))).is_none() &&
                                                    (head(xao_parse_program("quasiquote (def f (x) (a . b))"))).is_none()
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
        ), "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"),
        xao_st_kept_guarded("opt9-thread-in-macro-arg", "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))", tmp_dir, laws),
        xao_st_kept_guarded("opt9-thread-macro-in-step-args", "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))", tmp_dir, laws),
        xao_st_report("opt9-thread-macro-step-head-is-code", (head(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))"))).is_none(), "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"),
        xao_st_kept_guarded("opt9-thread-in-module-macro", "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))", tmp_dir, laws),
        xao_st_report("opt9-thread-outside-macro-rejected", (
            (head(xao_parse_program("(def g (x) x) (def f () (g (->>)))"))).is_none() &&
            (head(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))"))).is_none()
        ), "malformed ->> in ordinary code still rejected"),
        xao_st_report("opt9-cli-imported-macro-and-fail-closed", if al_truthy(&(head(o9_file))) {
            if al_truthy(&(head(o9_miss))) {
                {
                    let (of, _sv, _cr) = xao_optimize_program_guarded_res(
                    al_at(tail(o9_miss), 0),
                    laws,
                    4,
                    250,
                    None,
                    al_at(tail(o9_miss), 1)
                );
                    (of == al_at(tail(o9_miss), 0))
                }
            } else {
                None
            }
        } else {
            None
        }, "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"),
        xao_st_report("opt9-fail-closed-still-checks-code", if (head(xao_parse_program("(import o9nosuch) (def f () (->>))"))).is_none() {
            if (head(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))"))).is_none() {
                head(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"))
            } else {
                None
            }
        } else {
            None
        }, "under fail-closed guards ->> is still validated outside possible macro calls")
    )
}

/// Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
/// contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
/// reverted custom-law rewrites keep honest stats.
// !caps: (!io !fs !try)
pub fn xao_st_test_redteam_fixes(laws: Val, tmp_dir: Val) -> Val {
    let _w1 = write_file(
        xao_path_join(tmp_dir, "o10typ.aln"),
        concat("(module o10typ (export helper) (def helper () 1))\n", "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
    );
    let _w2 = write_file(
        xao_path_join(tmp_dir, "o11mq.aln"),
        "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
    );
    let o11_path = xao_path_join(tmp_dir, "o11main.aln");
    let _w3 = write_file(o11_path, "(import o11mq)\n(def main () (cp (1 . 2)))\n");
    let o11 = xao_parse_program_file(o11_path, None);
    let cl = xao_parse_law_forms(
        vec![
            vec![sym("law"), sym("to-else"), vec![sym("x")], vec![sym("cons"), sym("x"), 1], sym("else")],
            vec![sym("law"), sym("to-when"), vec![sym("x")], vec![sym("cons"), sym("x"), 2], sym(":when")]
        ]
    );
    let claws = (if al_truthy(&(head(cl))) { xao_append_fast(laws, tail(cl)) } else { laws });
    let cs_p = xao_parse_program(concat("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n", "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"));
    let cs_ok = if al_truthy(&(head(cl))) {
        if al_truthy(&(head(cs_p))) {
            {
                let (of, sv, _cr) = xao_optimize_program_guarded(tail(cs_p), claws, 4, 250, None, tmp_dir);
                (
                    (of == vec![
                        vec![
                            sym("def"),
                            sym("f"),
                            vec![vec![sym("x"), sym("i64")]],
                            sym("->"),
                            sym("i64"),
                            vec![sym("cond"), vec![vec![sym("cons"), 0, 1], sym("x")], vec![true, 2]]
                        ],
                        vec![
                            sym("def"),
                            sym("g"),
                            vec![vec![sym("x"), sym("i64")]],
                            sym("->"),
                            sym("i64"),
                            vec![sym("match"), 1, vec![sym("_"), vec![sym("cons"), 0, 2], sym("x"), 42], vec![sym("_"), 99]]
                        ]
                    ]) &&
                    ((al_at(sv, 1) == 2) && ((al_at(sv, 2) == 2) && (al_at(sv, 5) == 0)))
                )
            }
        } else {
            None
        }
    } else {
        None
    };
    xao_all_pass(
        xao_st_kept_guarded_list(vec![
            cons(
                "rev1-type-macro-local",
                "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
            ),
            cons(
                "rev1-type-macro-imported",
                "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
            )
        ], tmp_dir, laws),
        xao_st_kept_guarded("rev1-type-macro-generates-macro", "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))", tmp_dir, laws),
        xao_st_kept_guarded("rev2-single-form-contract-in-module", "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))", tmp_dir, laws),
        xao_st_kept_guarded("rev2-single-form-requires-decreases", "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))", tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons(
                "rev3-lambda-typed-let",
                "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))"
            ),
            cons(
                "rev3-lambda-ho-arg",
                "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))"
            )
        ], tmp_dir, laws),
        xao_st_kept_guarded("rev3-lambda-pmap-xa-try", "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))", tmp_dir, laws),
        xao_st_check_guarded("rev3-lambda-unmoved-still-opt", "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("y"), sym("i64")]],
                vec![sym("list"), vec![sym("lambda"), vec![sym("x")], sym("x")], sym("y")]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons(
                "rev4-dotted-macro-arg",
                "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))"
            ),
            cons(
                "rev4-dotted-toplevel-macro-arg",
                "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))"
            )
        ], tmp_dir, laws),
        xao_st_kept_guarded("rev4-dotted-case-key-and-pattern", "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))", tmp_dir, laws),
        xao_st_report("rev4-dotted-code-still-rejected", (
            (head(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))"))).is_none() &&
            (
                (head(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))"))).is_none() &&
                (
                    (head(xao_parse_program("(def f (x) (match x (_ (a . b))))"))).is_none() &&
                    (
                        (head(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))"))).is_none() &&
                        (
                            (head(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))"))).is_none() &&
                            (head(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))"))).is_none()
                        )
                    )
                )
            )
        ), "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"),
        xao_st_report("rev4-cli-imported-macro-dotted-arg", head(o11), "a resolved imported macro may take dotted data"),
        xao_st_report("rev6-reverted-custom-law-stats", cs_ok, "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0")
    )
}

/// Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
/// macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
// !caps: (!io !fs !exec !try)
pub fn xao_st_test_r2_fixes(laws: Val, tmp_dir: Val) -> Val {
    let _w1 = write_file(
        xao_path_join(tmp_dir, "o12vmm.aln"),
        "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
    );
    let secret = xao_path_join(tmp_dir, "o12secret.aln");
    let _w2 = write_file(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n");
    let _c1 = sys_exec(vec!["/bin/chmod", "000", secret], "");
    let rd_ok = al_eq(al_at(xa_try(
        (|| {
            read_file(secret)
        })
    ), 0), sym("ok"));
    let pf = xao_parse_program_file(secret, None);
    let lf = xao_load_laws_file(secret);
    let f7_ok = if al_truthy(&(rd_ok)) {
        rd_ok
    } else {
        (
            head(pf).is_none() &&
            (
                (tail(pf) == concat("cannot read file: ", secret)) &&
                (head(lf).is_none() && (tail(lf) == concat("cannot read file: ", secret)))
            )
        )
    };
    let _c2 = sys_exec(vec!["/bin/chmod", "600", secret], "");
    let par_src = concat("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n", "(def a2 ((x i64)) -> i64 (fx* x 8))\n", "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n", "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n", "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n");
    let par_exp = vec![
        vec![sym("defmacro"), sym("idm"), vec![sym("x")], sym("x")],
        vec![sym("def"), sym("a1"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![sym("def"), sym("p1"), vec![sym("x")], vec![sym("idm"), vec![sym("fx+"), 1, 2]]],
        vec![
            sym("def"),
            sym("a2"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fxshl"), sym("x"), 3]
        ],
        vec![
            sym("module"),
            sym("m"),
            vec![sym("export"), sym("p2"), sym("a3")],
            vec![sym("def"), sym("p2"), vec![sym("x")], vec![sym("idm"), sym("x")]],
            vec![sym("def"), sym("a3"), vec![vec![sym("y"), sym("i64")]], sym("->"), sym("i64"), 0]
        ],
        vec![sym("def"), sym("a4"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![sym("def"), sym("p3"), None, vec![sym("idm"), 7]],
        vec![
            sym("def"),
            sym("a5"),
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            vec![sym("fx+"), sym("x"), 1]
        ],
        vec![sym("def"), sym("a6"), vec![vec![sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        vec![sym("def"), sym("p4"), vec![sym("x")], vec![sym("idm"), vec![sym("fx*"), sym("x"), 4]]]
    ];
    let par_p = xao_parse_program(par_src);
    let par_ok = if al_truthy(&(head(par_p))) {
        if (tail(par_p).len() >= 8) {
            {
                let (of, sv, _cr) = xao_optimize_program_guarded(tail(par_p), laws, 4, 250, None, tmp_dir);
                ((of == par_exp) && ((al_at(sv, 1) == 6) && (al_at(sv, 2) == 6)))
            }
        } else {
            None
        }
    } else {
        None
    };
    let mm_forms = vec![
        vec![sym("defmacro"), sym("m"), vec![sym("x")], sym("x")],
        vec![sym("def"), sym("f"), None, vec![sym("m"), 1]],
        vec![
            sym("module"),
            sym("m"),
            vec![sym("def"), sym("g"), None, vec![sym("m"), 2]],
            vec![sym("def"), sym("h"), None, 3]
        ]
    ];
    let mm_macros = map_put(HashMap::new(), sym("m"), true);
    let mm_ok = {
        let (pforms, _n) = xao_mg_protect_loop(mm_forms, mm_macros, None, 0);
        if al_truthy(&(head(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)))) {
            if (tail(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)) == mm_forms) {
                if (head(xao_mg_restore_loop(mm_forms, tail(pforms), mm_macros, None))).is_none() {
                    if (head(xao_mg_restore_loop(
                            mm_forms,
                            vec![
                                head(pforms),
                                nth(1, pforms),
                                vec![sym("module"), sym("m"), vec![sym("def"), sym("g"), None, 1]]
                            ],
                            mm_macros,
                            None
                        ))).is_none() {
                        if (head(xao_mg_restore_loop(
                                mm_forms,
                                vec![
                                    head(pforms),
                                    nth(1, pforms),
                                    vec![
                                        sym("module"),
                                        sym("n"),
                                        vec![sym("def"), sym("g"), None, 1],
                                        vec![sym("def"), sym("h"), None, 3]
                                    ]
                                ],
                                mm_macros,
                                None
                            ))).is_none() {
                            if (head(xao_mg_restore_loop(
                                    mm_forms,
                                    xao_append_fast(pforms, vec![vec![sym("def"), sym("extra"), None, 1]]),
                                    mm_macros,
                                    None
                                ))).is_none() {
                                {
                                    let (kf, ksv, kcr) = xao_guard_keep_all(mm_forms);
                                    ((kf == mm_forms) && ((al_at(ksv, 1) == 0) && ((al_at(ksv, 2) == 0) && kcr.is_none())))
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    };
    xao_all_pass(
        xao_st_kept_guarded("r2-f1-vec-pvec-tag", "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))", tmp_dir, laws),
        xao_st_kept_guarded("r2-f1-vec-struct-tag", "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))", tmp_dir, laws),
        xao_st_kept_guarded("r2-f1-vec-adt-tag-const-fold", "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))", tmp_dir, laws),
        xao_st_kept_guarded_list(vec![
            cons("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))"),
            cons("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))"),
            cons("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))")
        ], tmp_dir, laws),
        xao_st_check_guarded("r2-f1-vec-other-slots-still-opt", "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("y"), sym("i64")]],
                vec![
                    sym("list"),
                    vec![sym("vec"), vec![sym("quote"), sym("__pvec")], sym("y"), 2, 3, 4],
                    vec![sym("vec"), sym("y"), vec![sym("fxshl"), sym("y"), 1]]
                ]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_list(vec![
            cons("r2-f2-and-true-kept", vec![sym("and"), true, sym("x")]),
            cons("r2-f2-or-false-kept", vec![sym("or"), None, sym("x")]),
            cons("r2-f2-and-false-kept", vec![sym("and"), None, sym("x")]),
            cons("r2-f2-or-true-kept", vec![sym("or"), true, sym("x")]),
            cons("r2-f2-car-cons-kept", vec![sym("car"), vec![sym("cons"), "bad", 0]]),
            cons("r2-f2-cdr-cons-kept", vec![sym("cdr"), vec![sym("cons"), 0, "bad"]]),
            cons("r2-f2-append-nil-kept", vec![sym("append"), None, vec![sym("list"), 1]]),
            cons(
                "r2-f2-generic-fold-kept",
                vec![sym("list"), vec![sym("+"), 1, 2], vec![sym("-"), 0, 5], vec![sym("*"), 62, 65536]]
            ),
            cons(
                "r2-f2-if-mixed-kept",
                vec![
                    sym("list"),
                    vec![sym("if"), true, "s", 0],
                    vec![sym("if"), true, true, 0],
                    vec![sym("if"), None, 0, sym("two")],
                    vec![sym("if"), true, 99999999999999999999i128, 1]
                ]
            )
        ], laws),
        xao_st_check_opt("r2-f2-if-same-class-int", vec![sym("if"), true, 1, 2], 1, laws),
        xao_st_check_opt("r2-f2-if-same-class-str", vec![sym("if"), None, "a", "b"], "b", laws),
        xao_st_check_prog("r2-f2-typed-arith-kept", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![sym("c"), vec![sym("y"), sym("i64")]],
                vec![
                    sym("if"),
                    sym("c"),
                    vec![
                        sym("list"),
                        vec![sym("string-length"), vec![sym("+"), sym("y"), 0]],
                        vec![sym("string-length"), vec![sym("*"), sym("y"), 1]],
                        vec![sym("string-length"), vec![sym("-"), sym("y"), sym("y")]],
                        vec![sym("string-length"), vec![sym("-"), vec![sym("+"), sym("y"), 1], 1]]
                    ],
                    7
                ]
            ]
        ], laws),
        xao_st_check_prog("r2-f2-if-fix-vars", "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))", vec![
            vec![
                sym("def"),
                sym("f"),
                vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
                sym("->"),
                sym("i64"),
                sym("x")
            ],
            vec![
                sym("def"),
                sym("g"),
                vec![vec![sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                vec![sym("len"), "ab"]
            ],
            vec![
                sym("def"),
                sym("h"),
                vec![vec![sym("x"), sym("i64")], sym("z")],
                vec![sym("if"), true, sym("x"), sym("z")]
            ]
        ], laws),
        xao_st_report("r2-f2-verifier-rejects-narrowing", if (xao_verify_rewrite(
                vec![sym("car"), vec![sym("cons"), 1, 2]],
                1,
                vec![vec![vec![sym("car"), vec![sym("cons"), 1, 2]], 1, sym("car-cons"), sym("fwd")]],
                laws
            )).is_none() {
            if (xao_verify_rewrite(
                    vec![sym("+"), 1, 2],
                    3,
                    vec![vec![vec![sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]],
                    laws
                )).is_none() {
                if (xao_verify_rewrite(
                        vec![sym("if"), true, "s", 0],
                        "s",
                        vec![vec![vec![sym("if"), true, "s", 0], "s", sym("if-true"), sym("fwd")]],
                        laws
                    )).is_none() {
                    if al_truthy(&(xao_verify_rewrite(
                            vec![sym("if"), true, 1, 2],
                            1,
                            vec![vec![vec![sym("if"), true, 1, 2], 1, sym("if-true"), sym("fwd")]],
                            laws
                        ))) {
                        xao_verify_rewrite(
                            vec![sym("fx+"), 1, 2],
                            3,
                            vec![vec![vec![sym("fx+"), 1, 2], 3, sym("const-fold"), sym("fwd")]],
                            laws
                        )
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }, "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"),
        xao_st_report("r2-f3-vector-macro-args", if al_truthy(&(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))")))) {
            if al_truthy(&(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))")))) {
                if al_truthy(&(head(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))")))) {
                    (head(xao_parse_program("(def f () `#(,(foo (->>))))"))).is_none()
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }, "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"),
        xao_st_report("r2-f4-dotted-float-tails", if (head(xao_parse_program("(def f () (quote a . 1.5))"))).is_none() {
            if (head(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))).is_none() {
                if (head(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))"))).is_none() {
                    if (head(xao_parse_program("(def f () (quasiquote a . 1.5))"))).is_none() {
                        if (head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))).is_none() {
                            if (head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))).is_none() {
                                if al_truthy(&(head(xao_parse_program("(def f () (quote (a . 1.5)))")))) {
                                    head(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }, "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"),
        xao_st_kept_guarded("r2-f5-ext-vector-macro-generator", "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws),
        xao_st_kept_guarded("r2-f5-local-vector-macro-generator", "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws),
        xao_st_report("r2-f6-single-cap-slot", if (head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)"))).is_none() {
            if (head(xao_parse_program("(def f () -> i64 !io (->>) 42)"))).is_none() {
                if al_truthy(&(head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)")))) {
                    if al_truthy(&(head(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))")))) {
                        head(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }, "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"),
        xao_st_report("r2-f7-unreadable-inputs", f7_ok, if al_truthy(&(rd_ok)) {
            "running as a user who can read mode-000 files; clean-error path not exercised"
        } else {
            "unreadable --file and --laws inputs give a clean cannot-read error"
        }),
        xao_st_report("r2-f8-parallel-lockstep-restore", par_ok, "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"),
        xao_st_report("r2-f8-restore-mismatch-fails-closed", mm_ok, "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms")
    )
}

