# [Alien pure view (python) | 52 fns, 0 structs | 48 effectful]
# effects: sys-exec=9
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
# !caps: !io
def xao_st_report(name, ok, detail):
    print((("[PASS] " if al_truthy(ok) else "[FAIL] ") + name + ("" if al_num_eq(al_len(detail), 0) else (" -- " + detail))))
    return ok

# Self-test assertion verifying an expression optimizes to expected output with a verified proof.
# !caps: !io
def xao_st_check_opt(name, expr, expected, laws):
    opt, steps, ok = xao_optimize_expr(expr, laws, 4, 250)
    pass_ = (al_equal(opt, expected) if al_truthy(ok) else None)
    return xao_st_report(name, pass_, (format_sexp(expr) + " => " + format_sexp(opt) + " (expected " + format_sexp(expected) + ", steps=" + str(xao_proper_list_len(steps)) + ", verified=" + ("t" if al_truthy(ok) else "nil") + ")"))

# Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
# !caps: (!io !fs !try)
def xao_st_test_custom_laws(base_laws, tmp_dir):
    lpath = xao_path_join(tmp_dir, "custom-laws.aln")
    lsrc = ("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n" + "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n" + "(law comb-zero (x) (comb x zero) x)\n")
    write_file(lpath, lsrc)
    lres = xao_load_laws_file(lpath)
    if (head(lres) is None):
        return xao_st_report("custom-laws-load", None, tail(lres))
    else:
        merged = xao_append_fast(base_laws, tail(lres))
        ok1 = xao_st_check_opt("custom-law-dir", [sym("let"), [[sym("n"), 5]], [sym("+"), [sym("sq"), sym("n")], [sym("sq"), sym("n")]]], [sym("let"), [[sym("n"), 5]], [sym("fxshl"), [sym("sq"), sym("n")], 1]], merged)
        ok2 = xao_st_check_opt("custom-law-bidi", [sym("comb"), [sym("comb"), sym("a"), sym("zero")], sym("b")], [sym("comb"), sym("a"), sym("b")], merged)
        sh_res = xao_parse_law_forms([[sym("law"), sym("add-zero-r"), [sym("x")], [sym("+"), sym("x"), 0], 999]])
        cf_res = xao_parse_law_forms([[sym("law"), sym("const-fold"), [sym("x")], [sym("+"), sym("x"), 0], 999]])
        ok3 = xao_st_report("custom-law-builtin-collision-rejected", (al_bool((head(sh_res) is None)) and al_bool((head(cf_res) is None))), "rejected custom laws colliding with add-zero-r / const-fold")
        return ((ok3 if al_truthy(ok2) else None) if al_truthy(ok1) else None)

# Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
# !caps: !io
def xao_st_test_tampered(laws):
    r1 = xao_verify_rewrite(
        [sym("+"), sym("a"), 0],
        sym("b"),
        [[[sym("+"), sym("a"), 0], sym("b"), sym("add-zero-r"), sym("fwd")]],
        laws
    )
    r2 = xao_verify_rewrite(
        sym("a"),
        [sym("+"), sym("a"), 0],
        [[sym("a"), [sym("+"), sym("a"), 0], sym("add-zero-r"), sym("bwd")]],
        laws
    )
    r3 = xao_verify_rewrite(
        [sym("*"), [sym("print"), 1], 0],
        0,
        [[[sym("*"), [sym("print"), 1], 0], 0, sym("mul-zero-r"), sym("fwd")]],
        laws
    )
    r4 = xao_verify_rewrite(
        [sym("+"), 2, 3],
        6,
        [[[sym("+"), 2, 3], 6, sym("const-fold"), sym("fwd")]],
        laws
    )
    r5 = xao_verify_rewrite(
        [sym("+"), [sym("+"), sym("a"), 0], 0],
        sym("a"),
        [[[sym("+"), sym("a"), 0], sym("a"), sym("add-zero-r"), sym("fwd")]],
        laws
    )
    pass_ = (
        al_bool((r1 is None)) and
        (
            al_bool((r2 is None)) and
            (al_bool((r3 is None)) and (al_bool((r4 is None)) and al_bool((r5 is None))))
        )
    )
    return xao_st_report("tampered-proof-rejection", pass_, (
        "all 5 tampered proofs rejected"
        if al_truthy(pass_)
        else "FAILURE: a tampered proof was accepted!"
    ))

# Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
# !caps: (!fs-ro !exec)
def xao_resolve_compiler():
    ex = sys_exec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "")
    path = nth(1, ex)
    sib = (
        xao_path_join(xao_dirname(path), "alien-compiler")
        if (al_num_eq(head(ex), 0) and (al_len(path) > 0) and al_num_eq(al_at(path, 0), 47))
        else None
    )
    if ((not (sib is None)) and al_truthy(xao_executable_p(sib))):
        return sib
    elif al_truthy(xao_executable_p("build/alien-compiler")):
        return "build/alien-compiler"
    else:
        return None

# Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
# !caps: (!io !fs !exec)
def xao_st_e2e_parity(laws, tmp_dir):
    comp = xao_resolve_compiler()
    if (comp is None):
        return xao_st_report("e2e-compile-parity", None, "alien-compiler binary not found")
    else:
        orig_src_p = xao_path_join(tmp_dir, "original.aln")
        opt_src_p = xao_path_join(tmp_dir, "optimized.aln")
        orig_bin_p = xao_path_join(tmp_dir, "original.elf")
        opt_bin_p = xao_path_join(tmp_dir, "optimized.elf")
        prog_txt = ("(defun calc (a b c)\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n\n" + "(defun list-id (x y z)\n" + "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n" + "(defun keep-effect (x) !io\n" + "  (progn (* (print x) 0) (fx* x 4)))\n\n" + "(defun bigint-id-run ()\n" + "  (let ((x 1152921504606846976))\n" + "    (eq x (+ x 0))))\n\n" + "(defun main () !io\n" + "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n")
        pres = xao_parse_lisp(prog_txt)
        if (head(pres) is None):
            return xao_st_report("e2e-compile-parity", None, tail(pres))
        else:
            oforms, dcnt, rcnt, vcnt, onodes, nnodes = xao_optimize_program(tail(pres), laws, 4, 250)
            opt_txt = format_program(oforms)
            write_file(orig_src_p, prog_txt)
            write_file(opt_src_p, opt_txt)
            c1 = sys_exec(
                [
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    orig_src_p,
                    "--out-elf",
                    orig_bin_p
                ],
                ""
            )
            c2 = sys_exec(
                [
                    comp,
                    "--call",
                    "xa-compile-air-m4b-elf-packed",
                    "--aln-file-arg",
                    opt_src_p,
                    "--out-elf",
                    opt_bin_p
                ],
                ""
            )
            rc1 = nth(0, c1)
            rc2 = nth(0, c2)
            if ((not al_num_eq(rc1, 0)) or (not al_num_eq(rc2, 0))):
                return xao_st_report("e2e-compile-parity", None, ("compile failed rc1=" + str(rc1) + " rc2=" + str(rc2)))
            else:
                r1 = sys_exec([orig_bin_p, "--call", "main"], "")
                r2 = sys_exec([opt_bin_p, "--call", "main"], "")
                big1 = sys_exec([orig_bin_p, "--call", "bigint-id-run"], "")
                big2 = sys_exec([opt_bin_p, "--call", "bigint-id-run"], "")
                rrc1 = nth(0, r1)
                rrc2 = nth(0, r2)
                out1 = nth(1, r1)
                out2 = nth(1, r2)
                pass_ = (
                    al_bool(al_num_eq(rrc1, 0)) and
                    (
                        al_bool(al_num_eq(rrc2, 0)) and
                        (
                            al_equal(out1, out2) and
                            (
                                al_bool(al_num_eq(head(big1), 0)) and
                                (
                                    al_bool(al_num_eq(head(big2), 0)) and
                                    (
                                        al_equal(nth(1, big1), "nil\n") and
                                        (
                                            al_equal(big1, big2) and
                                            (al_bool(al_num_eq(rcnt, 2)) and (al_bool(al_num_eq(vcnt, 2)) and al_bool((nnodes < onodes))))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
                return xao_st_report("e2e-compile-parity", pass_, ("defuns=" + str(dcnt) + " rewritten=" + str(rcnt) + " verified=" + str(vcnt) + " nodes=" + str(onodes) + "->" + str(nnodes) + " parity=" + ("EXACT" if al_equal(out1, out2) else "MISMATCH")))

# Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
# !caps: !io
def xao_st_check_prog(name, src, expected_forms, laws):
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, dcnt, rcnt, vcnt, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        pass_ = (al_equal(oforms, expected_forms) and al_bool(al_num_eq(rcnt, vcnt)))
        return xao_st_report(name, pass_, (format_program(oforms) + " (expected " + format_program(expected_forms) + ")"))

# Self-test assertion checking whole-program optimization and print-back text formatting.
# !caps: !io
def xao_st_check_text(name, src, expected_text, laws):
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, dcnt, rcnt, vcnt, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        out = xao_format_out(oforms)
        pass_ = (al_equal(out, expected_text) and al_bool(al_num_eq(rcnt, vcnt)))
        return xao_st_report(name, pass_, (out + " (expected " + expected_text + ")"))

# Run a table of kept-expression checks in order, printing every result even after a failure.
# local
# !caps: !io
def xao_st_kept_list(cases: list[tuple[str, Any]], laws: list[list[Any]]) -> bool:
    if (cases is None):
        return True
    else:
        ok = xao_st_check_opt(head(head(cases)), tail(head(cases)), tail(head(cases)), laws)
        rest = xao_st_kept_list(tail(cases), laws)
        return (rest if al_truthy(ok) else None)

# Run a table of (name expr expected) expression checks in order, printing every result even after a failure.
# local
# !caps: !io
def xao_st_opt_list(cases: list[list[Any]], laws: list[list[Any]]) -> bool:
    if (cases is None):
        return True
    else:
        ok = xao_st_check_opt(nth(0, head(cases)), nth(1, head(cases)), nth(2, head(cases)), laws)
        rest = xao_st_opt_list(tail(cases), laws)
        return (rest if al_truthy(ok) else None)

# Run a table of (name src expected-text) whole-program text checks in order.
# local
# !caps: !io
def xao_st_text_list(cases: list[list[str]], laws: list[list[Any]]) -> bool:
    if (cases is None):
        return True
    else:
        ok = xao_st_check_text(nth(0, head(cases)), nth(1, head(cases)), nth(2, head(cases)), laws)
        rest = xao_st_text_list(tail(cases), laws)
        return (rest if al_truthy(ok) else None)

# Run a table of (name . src) guarded kept-program checks in order.
# local
# !caps: (!io !fs-ro !try)
def xao_st_kept_guarded_list(cases: list[tuple[str, str]], dir: str, laws: list[list[Any]]) -> bool:
    if (cases is None):
        return True
    else:
        ok = xao_st_kept_guarded(head(head(cases)), tail(head(cases)), dir, laws)
        rest = xao_st_kept_guarded_list(tail(cases), dir, laws)
        return (rest if al_truthy(ok) else None)

# Type expressions that are not refinements must come back intact, with an empty predicate slot.
# local
def xao_st_unsplit_type_p(ty) -> bool:
    return al_equal(xao_split_ret_refinement_with(ty, None), cons(ty, None))

# f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
# 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
# !caps: !io
def xao_st_test_float_literals(laws):
    return xao_st_text_list([
        ["float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n"],
        ["float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n"],
        ["float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n"],
        ["float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n"],
        [
            "float-var-laws-kept",
            "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
            "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n"
        ],
        [
            "float-signed-zero-distinct",
            "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
            "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n"
        ],
        [
            "float-quoted-signed-zero",
            "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
            "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n"
        ],
        [
            "float-if-same-and-int-fold",
            "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
            "(def f (c) (list 1.5 5))\n"
        ]
    ], laws)

# Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
# !caps: !io
def xao_st_test_soundness(laws):
    return xao_all_pass(
        xao_st_kept_list([
            cons("unsound-not-not-kept", [sym("not"), [sym("not"), sym("x")]]),
            cons("unsound-and-x-t-kept", [sym("and"), sym("x"), True]),
            cons("unsound-or-x-nil-kept", [sym("or"), sym("x"), None]),
            cons("untyped-mul-zero-kept", [sym("*"), sym("x"), 0]),
            cons("untyped-sub-self-kept", [sym("-"), sym("x"), sym("x")]),
            cons("untyped-add-zero-kept", [sym("+"), sym("x"), 0]),
            cons("untyped-mul-one-kept", [sym("*"), sym("x"), 1]),
            cons("untyped-cancel-kept", [sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")]),
            cons(
                "partial-vec-ref-if-same",
                [sym("if"), sym("c"), [sym("vec-ref"), sym("v"), 0], [sym("vec-ref"), sym("v"), 0]]
            ),
            cons(
                "shadow-op-let",
                [
                    sym("let"),
                    [[sym("fx*"), [sym("lambda"), [sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]]]],
                    [sym("fx*"), sym("x"), 8]
                ]
            ),
            cons(
                "shadow-rhs-op-let",
                [sym("let"), [[sym("fxshl"), [sym("lambda"), [sym("a"), sym("b")], 0]]], [sym("fx*"), sym("x"), 8]]
            )
        ], laws),
        xao_st_check_prog("def-typed-int-laws", "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))", [
            [
                sym("def"),
                sym("f1"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                [sym("requires"), [sym(">="), sym("x"), 0]],
                0
            ],
            [sym("def-"), sym("f2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ], laws),
        (
            lambda opt, _st, ok:
                xao_st_report("zero-cap-cutoff-safe", (al_equal(opt, [sym("fx*"), sym("x"), 8]) if al_truthy(ok) else None), "cutoff preserved expr")
        )(*(xao_optimize_expr([sym("fx*"), sym("x"), 8], laws, 0, 0))),
        xao_st_kept_list([
            cons("untyped-rev-rev-kept", [sym("reverse"), [sym("reverse"), sym("x")]]),
            cons("untyped-append-nil-r-kept", [sym("append"), sym("x"), None])
        ], laws),
        xao_st_kept(
            "improper-list-rev-rev-kept",
            [sym("reverse"), [sym("reverse"), [sym("quote"), cons(1, 2)]]],
            laws
        ),
        xao_st_kept(
            "improper-list-append-nil-r-kept",
            [sym("append"), [sym("quote"), cons(1, 2)], None],
            laws
        ),
        xao_st_kept_list([
            cons(
                "proper-list-rev-rev-keeps-copy",
                [sym("reverse"), [sym("reverse"), [sym("list"), sym("a"), sym("b")]]]
            ),
            cons("proper-list-append-keeps-copy", [sym("append"), [sym("cons"), sym("a"), None], None])
        ], laws),
        xao_st_check_prog("list-copy-identity", "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))", [
            [
                sym("def"),
                sym("f"),
                [sym("a"), sym("b")],
                [
                    sym("let"),
                    [[sym("xs"), [sym("list"), sym("a"), sym("b")]]],
                    [
                        sym("list"),
                        [sym("eq"), sym("xs"), [sym("append"), sym("xs"), None]],
                        [sym("eq"), sym("xs"), [sym("reverse"), [sym("reverse"), sym("xs")]]]
                    ]
                ]
            ]
        ], laws),
        xao_st_kept_list([
            cons("trapping-cond-if-same-kept", [sym("if"), [sym("car"), 42], 1, 1]),
            cons("trapping-cdr-car-cons-kept", [sym("car"), [sym("cons"), 1, [sym("car"), 42]]]),
            cons("trapping-car-cdr-cons-kept", [sym("cdr"), [sym("cons"), [sym("car"), 42], 1]]),
            cons("impure-fxadd-assoc-kept", [sym("fx+"), [sym("fx+"), sym("a"), sym("b")], [sym("print"), 1]])
        ], laws),
        xao_st_check_prog("bignum-fxmul-zero-kept", "(def f ((x i64) (y i64)) (fx* (+ x y) 0))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
                [sym("fx*"), [sym("+"), sym("x"), sym("y")], 0]
            ]
        ], laws),
        xao_st_check_prog("typed-fxmul-distrib-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("c"), sym("i64")]],
                sym("->"),
                sym("i64"),
                [sym("fx*"), sym("a"), [sym("fx+"), sym("b"), sym("c")]]
            ]
        ], laws),
        xao_st_check_prog("bind-shadows-intvar", "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                [sym("bind"), [sym("x"), sym("y")], [sym("values"), "a", 1], [sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("bind-preserves-outer-intvar", "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                [sym("bind"), [sym("a"), sym("b")], [sym("values"), 1, 2], sym("x")]
            ]
        ], laws),
        xao_st_check_prog("match-pat-shadows-intvar", "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")], [sym("p"), sym("any")]],
                [
                    sym("match"),
                    sym("p"),
                    [[sym("cons"), sym("x"), sym("y")], [sym("fx+"), sym("x"), 0]],
                    [sym("_"), 0]
                ]
            ]
        ], laws),
        xao_st_check_prog("let-shadow-kills-intvar", "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                [sym("let"), [[sym("x"), "str"]], [sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("recv-match-pat-kills-intvar", "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                sym("!actors"),
                [sym("recv-match"), [sym("x"), [sym("fx+"), sym("x"), 0]]]
            ]
        ], laws),
        xao_all_pass(
            xao_st_check_prog("fix-result-exact-arity-3arg-kept", "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))", [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), sym("i64")]],
                    [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1, 2]]], [sym("fx*"), sym("y"), 0]]
                ]
            ], laws),
            xao_st_check_prog("fix-result-exact-arity-2arg-opt", "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))", [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), sym("i64")]],
                    [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1]]], 0]
                ]
            ], laws)
        ),
        xao_st_check_prog("data-variant-top-shadow", "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))", [
            [sym("data"), sym("foo"), [sym("car"), [sym("x"), sym("i64")]]],
            [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1]]]
        ], laws),
        xao_st_check_prog("letstar-bind-verify-int", "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                [sym("let*"), [[sym("a"), sym("x")], [sym("b"), sym("a")]], sym("b")]
            ]
        ], laws),
        xao_st_check_prog("list-param-rev-rev-kept", "(def f ((xs list)) (reverse (reverse xs)))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("reverse"), [sym("reverse"), sym("xs")]]]], laws),
        xao_st_check_prog("list-param-append-nil-kept", "(def f ((xs list)) (append xs nil))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("append"), sym("xs"), None]]], laws),
        xao_st_check_prog("unchecked-let-ann-kept", "(def f () (let (((x i64) \"boom\")) (fx* x 0)))", [
            [
                sym("def"),
                sym("f"),
                None,
                [sym("let"), [[[sym("x"), sym("i64")], "boom"]], [sym("fx*"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("unchecked-letstar-ann-kept", "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))", [
            [
                sym("def"),
                sym("f"),
                None,
                [sym("let*"), [[[sym("x"), sym("i64")], "boom"]], [sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        xao_st_check_prog("unchecked-lambda-ann-kept", "(def f () (lambda ((x i64)) (fx* x 0)))", [[sym("def"), sym("f"), None, [sym("lambda"), [[sym("x"), sym("i64")]], [sym("fx*"), sym("x"), 0]]]], laws),
        xao_st_check_prog("lambda-param-kills-intvar", "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                [sym("funcall"), [sym("lambda"), [sym("x")], [sym("fx+"), sym("x"), 0]], "s"]
            ]
        ], laws),
        xao_st_check_prog("letstar-shadow-kills-outer-intvar", "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))", [
            [
                sym("def"),
                sym("f"),
                None,
                [sym("let*"), [[sym("x"), 1], [sym("x"), "s"]], [sym("fx+"), sym("x"), 0]]
            ]
        ], laws),
        (
            lambda t1:
                (
                    lambda t2:
                        (
                            lambda ok:
                                xao_st_report("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands")
                        )((al_bool((t1 is None)) and al_bool((t2 is None))))
                )(xao_verify_rewrite(
                        [sym("+"), [sym("len"), 5], [sym("car"), 5]],
                        [sym("+"), [sym("car"), 5], [sym("len"), 5]],
                        [
                            [
                                [sym("+"), [sym("len"), 5], [sym("car"), 5]],
                                [sym("+"), [sym("car"), 5], [sym("len"), 5]],
                                sym("add-comm"),
                                sym("fwd")
                            ]
                        ],
                        laws
                    ))
        )(xao_verify_rewrite(
                [sym("fx+"), [sym("fx/"), 1, 0], [sym("car"), 5]],
                [sym("fx+"), [sym("car"), 5], [sym("fx/"), 1, 0]],
                [
                    [
                        [sym("fx+"), [sym("fx/"), 1, 0], [sym("car"), 5]],
                        [sym("fx+"), [sym("car"), 5], [sym("fx/"), 1, 0]],
                        sym("fxadd-comm"),
                        sym("fwd")
                    ]
                ],
                laws
            )),
        xao_st_check_prog("allowbig-struct-ret-int-not-fix", "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))", [
            [sym("defstruct"), sym("pair2"), [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            [
                sym("def"),
                sym("mk"),
                [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
                sym("->"),
                sym("pair2"),
                [sym("make-pair2"), [sym("fx+"), sym("x"), 0], [sym("fx*"), sym("y"), 0]]
            ]
        ], laws),
        xao_st_check_prog("int-result-exact-arity-len-kept", "(def f (x) (let ((y (len x 1))) (fx+ y 0)))", [
            [
                sym("def"),
                sym("f"),
                [sym("x")],
                [sym("let"), [[sym("y"), [sym("len"), sym("x"), 1]]], [sym("fx+"), sym("y"), 0]]
            ]
        ], laws),
        (
            lambda imp_let:
                xao_st_report("improper-let-impure", al_bool((xao_pure_expr_p(imp_let) is None)), "improper let rejected as impure")
        )(cons(sym("let"), cons(cons([sym("x"), [sym("print"), 1]], sym("bad")), [1]))),
        xao_st_check_prog("match-pattern-preserved", "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))", [
            [
                sym("def"),
                sym("f"),
                [sym("p")],
                [sym("match"), sym("p"), [[sym("cons"), [sym("fx+"), 1, 0], sym("y")], 5], [sym("_"), 0]]
            ]
        ], laws),
        (
            lambda sh:
                (
                    lambda ok:
                        xao_st_report("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed")
                )((
                        al_bool((sym("mybox") in sh)) and
                        (
                            al_bool((sym("make-mybox") in sh)) and
                            (
                                al_bool((sym("mybox-p") in sh)) and
                                (al_bool((sym("mybox-val") in sh)) and al_bool((sym("mybox-with-val") in sh)))
                            )
                        )
                    ))
        )(xao_collect_top_shadow([[sym("defstruct"), sym("mybox"), [sym("val"), sym("i64")]]], {})),
        xao_st_check_prog("shadow-t-if-true-kept", "(def f (t) (if t 1 2))", [[sym("def"), sym("f"), [True], [sym("if"), True, 1, 2]]], laws),
        xao_st_check_prog("shadow-nil-append-kept", "(def f (nil) (append nil (list 1)))", [[sym("def"), sym("f"), [None], [sym("append"), None, [sym("list"), 1]]]], laws)
    )

# t1: macro-call guard, custom-law honesty
# !caps: (!io !fs-ro !try)
def xao_st_test_macro_guard_and_laws(laws):
    src1 = ("(defmacro nm (x) (if (pairp x) (len x) -1))" + "(defmacro qq (x) (quasiquote (quote (unquote x))))" + "(def f ((x i64)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))" + "(def g ((x i64)) (fx+ x 0))")
    exp1 = [
        [
            sym("defmacro"),
            sym("nm"),
            [sym("x")],
            [sym("if"), [sym("pairp"), sym("x")], [sym("len"), sym("x")], -1]
        ],
        [
            sym("defmacro"),
            sym("qq"),
            [sym("x")],
            [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
        ],
        [
            sym("def"),
            sym("f"),
            [[sym("x"), sym("i64")]],
            [
                sym("list"),
                [sym("nm"), [sym("fx+"), 1, 2]],
                [sym("qq"), [sym("fx+"), sym("x"), 0]],
                [sym("fx+"), sym("x"), 0]
            ]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("x")]
    ]
    p1 = xao_parse_lisp(src1)
    r1 = (
        None
        if (head(p1) is None)
        else (
            lambda of, sv, cr:
                al_equal(of, exp1)
        )(*(xao_optimize_program_guarded(tail(p1), laws, 4, 250, None, ".")))
    )
    a1 = xao_st_report("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim")
    src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))"
    exp2 = [
        [sym("import"), sym("nosuchmod")],
        [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("mystery"), [sym("fx+"), 1, 2]]],
        [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("fx+"), sym("x"), 0]]
    ]
    p2 = xao_parse_lisp(src2)
    r2 = (
        None
        if (head(p2) is None)
        else (
            lambda of, sv, cr:
                (
                    al_equal(of, exp2) and
                    (
                        al_bool(al_num_eq(al_at(sv, 1), 0)) and
                        (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool((cr is None)))
                    )
                )
        )(*(xao_optimize_program_guarded(tail(p2), laws, 4, 250, None, ".")))
    )
    a2 = xao_st_report("unresolved-import-unknown-head-kept", r2, "unresolved import fails closed (unknown heads and builtins kept verbatim)")
    bad = xao_parse_law_forms([[sym("law"), sym("bad-inc"), [sym("x")], [sym("+"), sym("x"), 1], sym("x")]])
    a3 = xao_st_report("custom-law-differential-reject", al_bool((head(bad) is None)), "(law bad (x) (+ x 1) x) rejected")
    good = xao_parse_law_forms(
        [
            [
                sym("law"),
                sym("dsq-t1"),
                [sym("x")],
                [sym("+"), [sym("*"), sym("x"), 2], [sym("*"), sym("x"), 2]],
                [sym("*"), sym("x"), 4]
            ]
        ]
    )
    r4 = (
        None
        if (head(good) is None)
        else (
            lambda p4:
                (
                    lambda of, sv, cr:
                        (
                            al_bool(al_num_eq(al_at(sv, 1), 1)) and
                            (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool(al_num_eq(al_at(sv, 5), 1)))
                        )
                )(*(xao_optimize_program_guarded(tail(p4), xao_append_fast(laws, tail(good)), 4, 250, None, ".")))
        )(xao_parse_lisp("(def f ((x i64)) -> i64 (+ (* x 2) (* x 2)))"))
    )
    a4 = xao_st_report("custom-law-rewrite-not-counted-verified", r4, "rewritten=1 verified=0 unverified_custom=1")
    src5 = ("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))" + "(gen dm)" + "(def f ((x int)) (dm (+ x 0)))" + "(def g ((x int)) (+ x 0))")
    exp5 = [
        [
            sym("defmacro"),
            sym("gen"),
            [sym("name")],
            [
                sym("quasiquote"),
                [
                    sym("defmacro"),
                    [sym("unquote"), sym("name")],
                    [sym("x")],
                    [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
                ]
            ]
        ],
        [sym("gen"), sym("dm")],
        [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("dm"), [sym("+"), sym("x"), 0]]],
        [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("+"), sym("x"), 0]]
    ]
    p5 = xao_parse_lisp(src5)
    r5 = (
        None
        if (head(p5) is None)
        else (
            lambda of, sv, cr:
                (
                    al_equal(of, exp5) and
                    (
                        al_bool(al_num_eq(al_at(sv, 0), 2)) and
                        (
                            al_bool(al_num_eq(al_at(sv, 1), 0)) and
                            (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool((cr is None)))
                        )
                    )
                )
        )(*(xao_optimize_program_guarded(tail(p5), laws, 4, 250, True, ".")))
    )
    a5 = xao_st_report("macro-generated-macro-args-not-rewritten", r5, "a top-level macro call fails closed: every def kept, no Lean records")
    bigl = xao_parse_law_forms([[sym("law"), sym("bigonly"), [sym("x")], [sym("fxand"), [sym("*"), sym("x"), sym("x")], 1024], 0]])
    a6 = xao_st_report("custom-law-big-values-rejected", al_bool((head(bigl) is None)), "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)")
    fxw = xao_parse_law_forms(
        [
            [
                sym("law"),
                sym("fxwrap"),
                [sym("x")],
                [sym("fx*"), sym("x"), sym("x")],
                [sym("*"), sym("x"), sym("x")]
            ]
        ]
    )
    a7 = xao_st_report("custom-law-fx-wrap-semantics", al_bool((head(fxw) is None)), "fx* wraps at 61 bits, * does not")
    okl = xao_parse_law_forms(
        [
            [
                sym("law"),
                sym("fxcomm2"),
                [sym("x"), sym("y")],
                [sym("fx*"), sym("x"), sym("y")],
                [sym("fx*"), sym("y"), sym("x")]
            ],
            [
                sym("law"),
                sym("adist"),
                [sym("x"), sym("y"), sym("z")],
                [sym("*"), sym("x"), [sym("+"), sym("y"), sym("z")]],
                [sym("+"), [sym("*"), sym("x"), sym("y")], [sym("*"), sym("x"), sym("z")]]
            ]
        ]
    )
    a8 = xao_st_report("custom-law-valid-accepted", al_bool((not (head(okl) is None))), "valid fx/generic laws accepted")
    lenl = xao_parse_law_forms([[sym("law"), sym("lenlaw"), [sym("x")], [sym("len"), sym("x")], [sym("len"), sym("x")]]])
    a9 = xao_st_report("custom-law-unsupported-op-noted", (
        al_bool((not (head(lenl) is None))) and
        al_equal(xao_ls_unsupported(xao_law_lhs(head(tail(lenl)))), "len")
    ), "laws with unevaluable operators are reported as unchecked")
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xao_st_check_prog("quasiquote-template-kept", "(def f ((x i64)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))", [
                                            [
                                                sym("def"),
                                                sym("f"),
                                                [[sym("x"), sym("i64")]],
                                                [
                                                    sym("list"),
                                                    [sym("quasiquote"), [sym("a"), [sym("unquote"), [sym("fx+"), sym("x"), 0]], [sym("fx+"), 1, 2]]],
                                                    sym("x")
                                                ]
                                            ]
                                        ], laws)
                                        if al_truthy(a9)
                                        else None
                                    )
                                    if al_truthy(a8)
                                    else None
                                )
                                if al_truthy(a7)
                                else None
                            )
                            if al_truthy(a6)
                            else None
                        )
                        if al_truthy(a5)
                        else None
                    )
                    if al_truthy(a4)
                    else None
                )
                if al_truthy(a3)
                else None
            )
            if al_truthy(a2)
            else None
        )
        if al_truthy(a1)
        else None
    )

# Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
# local
def xao_st_extraction_cost_overflow() -> bool:
    max_cost = 1152921504606846975
    args = [0, 0]
    slots: list[int] = ([-1] * 4)  # !unique
    slots_2: list[int] = map_put(slots, 0, max_cost)  # !unique
    sparse: XaoUniqSparseCosts = map_put({}, 0, cons(max_cost, 0))
    d = xao_cost_relax_all(None, None, None, 1, 1, args, 10, {}, slots_2, {}, {}, {}, None, 1)
    s = xao_cost_relax_sparse(None, None, None, 1, 1, args, 10, {}, sparse, {}, {}, {}, None, 1)
    return (al_bool(al_num_eq(xao_cost_best_nid(d, 1), -1)) and al_bool((not (1 in s))))

# Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
# !caps: !io
def xao_st_test_emit_lean_proof(laws):
    src = ("(def calc ((a i64) (b i64) (c i64)) -> i64\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n" + "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" + "(def app-id ((x i64)) -> i64 (fx- x x))\n" + "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n" + "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n")
    pres = xao_parse_lisp(src)
    cond_src = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n"
    pres_cond = xao_parse_lisp(cond_src)
    if ((head(pres) is None) or (head(pres_cond) is None)):
        return xao_st_report("emit-lean-proof-cert", None, "parse failed")
    else:
        _oforms, sv, crecs = xao_optimize_program_cert(tail(pres), laws, 4, 250)
        oforms_c, sv_c, _crecs_c = xao_optimize_program_cert(tail(pres_cond), laws, 4, 250)
        _oforms_nc, _dc_nc, rcnt_nc, _vc_nc, _on_nc, _nn_nc = xao_optimize_program(tail(pres_cond), laws, 4, 250)
        rcnt = al_at(sv, 1)
        vcnt = al_at(sv, 2)
        lean_txt = xao_emit_lean_proof_text(crecs, laws)
        has_imp = xao_str_contains_p(lean_txt, "import alien_opt_rules")
        has_ns = xao_str_contains_p(lean_txt, "namespace AlienOptCert")
        has_man = xao_str_contains_p(lean_txt, "theorem opt_cert_laws_certified")
        has_calc = xao_str_contains_p(lean_txt, "theorem opt_calc_v_sound")
        has_dead = xao_str_contains_p(lean_txt, "theorem opt_dead_br_sound")
        has_app = xao_str_contains_p(lean_txt, "theorem opt_app_id_sound")
        has_slet = (
            (
                xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
                if al_truthy(xao_str_contains_p(lean_txt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"))
                else None
            )
            if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_strict_let_sound (p_x : OptVal)"))
            else None
        )
        has_hy = xao_str_contains_p(
            lean_txt,
            "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)"
        )
        has_ax = xao_str_contains_p(lean_txt, "#print axioms opt_calc_v_sound")
        no_sorry = (
            al_bool((not al_truthy(xao_str_contains_p(lean_txt, "sorry")))) and
            (
                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "admit")))) and
                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "axiom "))))
            )
        )
        cond_reverted = (
            al_equal(oforms_c, tail(pres_cond)) and
            (
                al_bool(al_num_eq(al_at(sv_c, 1), 0)) and
                (al_bool(al_num_eq(al_at(sv_c, 2), 0)) and al_bool(al_num_eq(rcnt_nc, 1)))
            )
        )
        pass_ = (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (xao_st_extraction_cost_overflow() if al_truthy(cond_reverted) else None)
                                                        if al_truthy(no_sorry)
                                                        else None
                                                    )
                                                    if al_truthy(has_ax)
                                                    else None
                                                )
                                                if al_truthy(has_hy)
                                                else None
                                            )
                                            if al_truthy(has_slet)
                                            else None
                                        )
                                        if al_truthy(has_app)
                                        else None
                                    )
                                    if al_truthy(has_dead)
                                    else None
                                )
                                if al_truthy(has_calc)
                                else None
                            )
                            if al_truthy(has_man)
                            else None
                        )
                        if al_truthy(has_ns)
                        else None
                    )
                    if al_truthy(has_imp)
                    else None
                )
                if al_num_eq(vcnt, 5)
                else None
            )
            if al_num_eq(rcnt, 5)
            else None
        )
        return xao_st_report("emit-lean-proof-cert", pass_, (
            ("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, " + str(al_len(lean_txt)) + " B)")
            if al_truthy(pass_)
            else "FAILED Lean 4 certificate generation checks"
        ))

# Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
# !caps: !io
def xao_st_test_sprint234(laws):
    vec_ops_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                al_bool((xao_valid_cap_spec_p(sym("!pure")) is None)) and
                                                                al_bool((xao_valid_cap_spec_p([sym("!pure"), sym("!io")]) is None))
                                                            )
                                                            if al_truthy(xao_valid_cap_spec_p([sym("!io"), sym("!dyn")]))
                                                            else None
                                                        )
                                                        if al_truthy(xao_valid_cap_spec_p(sym("!dyn")))
                                                        else None
                                                    )
                                                    if (xao_pure_expr_p([sym("while"), None, 1]) is None)
                                                    else None
                                                )
                                                if (xao_pure_expr_p([sym("setq"), sym("x"), 1]) is None)
                                                else None
                                            )
                                            if (xao_pure_expr_p([sym("defvar"), sym("g"), 1]) is None)
                                            else None
                                        )
                                        if (xao_pure_expr_p([sym("import"), sym("m")]) is None)
                                        else None
                                    )
                                    if (xao_pure_expr_p([sym("module"), sym("m")]) is None)
                                    else None
                                )
                                if (xao_pure_expr_p([sym("recv-match"), [sym("_"), 1]]) is None)
                                else None
                            )
                            if (xao_pure_expr_p([sym("with-arena"), [sym("print"), 1]]) is None)
                            else None
                        )
                        if al_truthy(xao_pure_expr_p([sym("with-arena"), [sym("+"), sym("x"), 0]]))
                        else None
                    )
                    if al_truthy(xao_pure_expr_p([sym("u8-vec-find"), sym("buf"), 65, 0]))
                    else None
                )
                if al_truthy(xao_pure_expr_p([sym("i32-vec-sum"), sym("v")]))
                else None
            )
            if al_truthy(xao_pure_expr_p([sym("f32-vec-dot"), sym("a"), sym("b")]))
            else None
        )
        if al_truthy(xao_proper_list_all_p(
            [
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
            (lambda op: xao_pure_op_p(op))
        ))
        else None
    )
    t1 = xao_st_report("sp234-27vecs-and-purity", vec_ops_ok, "27 packed vecs + with-arena/recv-match/module/cap purity checks ok")
    t2 = xao_st_check_opt("sp234-pred-if-same", [
        sym("let"),
        [[sym("c"), 1]],
        [sym("if"), sym("c"), [sym("f32-vecp"), sym("x")], [sym("f32-vecp"), sym("x")]]
    ], [sym("let"), [[sym("c"), 1]], [sym("f32-vecp"), sym("x")]], laws)
    t3 = (
        (
            xao_st_check_opt("sp234-partial-vec-ifsame-opt", [
                sym("let"),
                [[sym("c"), 1]],
                [sym("if"), sym("c"), [sym("f32-vec-ref"), sym("v"), 0], [sym("f32-vec-ref"), sym("v"), 0]]
            ], [sym("let"), [[sym("c"), 1]], [sym("f32-vec-ref"), sym("v"), 0]], laws)
            if al_truthy(xao_st_check_opt("sp234-partial-vec-carcons-guarded", [sym("car"), [sym("cons"), 1, [sym("f32-vec-ref"), sym("v"), 0]]], [sym("car"), [sym("cons"), 1, [sym("f32-vec-ref"), sym("v"), 0]]], laws))
            else None
        )
        if al_truthy(xao_st_check_opt("sp234-partial-vec-cond-guarded", [sym("if"), [sym("f32-vec-ref"), sym("v"), 0], 1, 1], [sym("if"), [sym("f32-vec-ref"), sym("v"), 0], 1, 1], laws))
        else None
    )
    t4 = xao_st_check_opt("sp234-arena-recv-zero-guarded", [
        sym("list"),
        [sym("*"), [sym("with-arena"), [sym("print"), 1]], 0],
        [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0]
    ], [
        sym("list"),
        [sym("*"), [sym("with-arena"), [sym("print"), 1]], 0],
        [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0]
    ], laws)
    prog_src = ("(data (Option a) (None) (Some (val a)))\n" + "(struct (Box a) (val a))\n" + "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (with-arena\n" + "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n" + "      (fx+ x 0))))\n" + "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n" + "  (match o\n" + "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" + "    ((Some v) (fx+ v 0))\n" + "    (None 0)))\n" + "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n" + "  (funcall f (fx+ x 0)))\n" + "(def recv-opt ((k i64)) -> i64 !actors\n" + "  (recv-match\n" + "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" + "    ((:after (fx+ 10 5)) (fx+ k 0))))\n" + "(module Geo\n" + "  (export norm2 Box make-box)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (struct (Box a) (val a))\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (fx+ x 0)))\n")
    exp_forms = [
        [sym("data"), [sym("option"), sym("a")], [sym("none")], [sym("some"), [sym("val"), sym("a")]]],
        [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
        [
            sym("def"),
            sym("ref-caps"),
            [[sym("x"), sym("i64"), [sym(">"), sym("x"), 0]], [sym("v"), sym("!f32-vec")]],
            sym("->"),
            [sym("i64"), [sym(">="), sym("result"), 0]],
            [sym("!io"), sym("!fs-ro")],
            [
                sym("with-arena"),
                [sym("let"), [[[sym("tmp"), sym("!i32-vec")], [sym("i32-vec-make"), 2, 0]]], sym("x")]
            ]
        ],
        [
            sym("def"),
            sym("match-when-opt"),
            [[sym("o"), [sym("option"), sym("i64")]], [sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("match"),
                sym("o"),
                [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0], sym("k")],
                [[sym("some"), sym("v")], [sym("fx+"), sym("v"), 0]],
                [sym("none"), 0]
            ]
        ],
        [
            sym("def"),
            sym("dyn-call"),
            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64")]], [sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("!io"), sym("!dyn")],
            [sym("funcall"), sym("f"), sym("x")]
        ],
        [
            sym("def"),
            sym("recv-opt"),
            [[sym("k"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!actors"),
            [
                sym("recv-match"),
                [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0], sym("k")],
                [[sym(":after"), 15], sym("k")]
            ]
        ],
        [
            sym("module"),
            sym("geo"),
            [sym("export"), sym("norm2"), sym("box"), sym("make-box")],
            [sym("import"), sym("extra"), sym(":only"), [sym("helper")], sym(":as"), sym("ex")],
            [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
            [sym("def"), sym("norm2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ]
    ]
    t5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", prog_src, exp_forms, laws)
    mod_sh_src = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))"
    mod_sh_exp = [
        [
            sym("module"),
            sym("m"),
            [sym("export"), sym("f"), sym("car")],
            [sym("def"), sym("car"), [sym("p")], sym("p")],
            [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1]]]
        ]
    ]
    t6 = xao_st_check_prog("sp234-module-local-shadow", mod_sh_src, mod_sh_exp, laws)
    imp_sh_src = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))"
    imp_sh_exp = [
        [
            sym("module"),
            sym("m"),
            [sym("export"), sym("car")],
            [sym("def"), sym("car"), [sym("p")], sym("p")]
        ],
        [sym("import"), sym("m")],
        [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1]]]
    ]
    t6b = xao_st_check_prog("sp234-import-shadow", imp_sh_src, imp_sh_exp, laws)
    sh_gen = xao_collect_top_shadow(
        [
            [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
            [sym("data"), [sym("opt"), sym("a")], [sym("n")], [sym("s"), [sym("v"), sym("a")]]],
            [sym("module"), sym("q"), [sym("def"), sym("h"), [sym("x")], sym("x")]]
        ],
        {}
    )
    sh_ok = (
        al_bool((sym("box") in sh_gen)) and
        (
            al_bool((sym("make-box") in sh_gen)) and
            (
                al_bool((sym("box-val") in sh_gen)) and
                (
                    al_bool((sym("opt") in sh_gen)) and
                    (
                        al_bool((sym("opt-p") in sh_gen)) and
                        (al_bool((sym("s-v") in sh_gen)) and al_bool((sym("q/h") in sh_gen)))
                    )
                )
            )
        )
    )
    t7 = xao_st_report("sp234-generic-and-mod-shadow", sh_ok, "generic Box/Opt and module shadows collected")
    else_src = ("(data Wrapper (WrapElse (item any)))\n" + "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n")
    else_exp = [
        [sym("data"), sym("wrapper"), [sym("wrapelse"), [sym("item"), sym("any")]]],
        [
            sym("def"),
            sym("f"),
            [[sym("else"), sym("i64")]],
            [
                sym("match"),
                [sym("wrapelse"), "s"],
                [[sym("wrapelse"), sym("else")], [sym("fx*"), sym("else"), 0]],
                [sym("else"), sym("else")]
            ]
        ]
    ]
    t8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", else_src, else_exp, laws)
    return (
        (
            (
                (
                    (
                        (((t8 if al_truthy(t7) else None) if al_truthy(t6b) else None) if al_truthy(t6) else None)
                        if al_truthy(t5)
                        else None
                    )
                    if al_truthy(t4)
                    else None
                )
                if al_truthy(t3)
                else None
            )
            if al_truthy(t2)
            else None
        )
        if al_truthy(t1)
        else None
    )

# Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
# !caps: !io
def xao_st_test_parallel_parity(laws):
    top_src = ("(struct (Pair2 a) (fst a) (snd a))\n" + "(def p0 ((x i64)) -> i64 (fx+ x 0))\n" + "(def- p1 ((x i64)) -> i64 (fx* x 1))\n" + "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" + "(def p3 ((x i64)) -> i64 (fx* x 8))\n" + "(def p4 ((x i64)) -> i64 (fx- x x))\n" + "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n" + "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n" + "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n" + "(module SubMod\n" + "  (export m0 m1)\n" + "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n" + "  (def m1 ((x i64)) -> i64 (fx* x 4))\n" + "  (def m2 ((x i64)) -> i64 (fx- x x))\n" + "  (def m3 ((x i64)) -> i64 (fx* x 0))\n" + "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n" + "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n" + "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n" + "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n" + "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n")
    mod_src = ("(module BigMod\n" + "  (export b0 b1)\n" + "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n" + "  (def b1 ((x i64)) -> i64 (fx* x 1))\n" + "  (def b2 ((x i64)) -> i64 (fx* x 8))\n" + "  (def b3 ((x i64)) -> i64 (fx- x x))\n" + "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n" + "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n" + "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n" + "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n")
    pres1 = xao_parse_lisp(top_src)
    pres2 = xao_parse_lisp(mod_src)
    if ((head(pres1) is None) or (head(pres2) is None)):
        return xao_st_report("parallel-pmap-vec-parity", None, "parse failed")
    else:
        f1 = tail(pres1)
        f2 = tail(pres2)
        imp1 = xao_find_impure_defuns(f1)
        sh1 = xao_collect_top_shadow(f1, {})
        imp2 = xao_find_impure_defuns(f2)
        sh2 = xao_collect_top_shadow(f2, {})
        bmap = xao_builtin_law_names_map()
        par_of1, par_sv1, par_cr1 = xao_optimize_program_cert(f1, laws, 4, 250)
        seq_of1, seq_cnt1, seq_cr1 = xao_opt_program_seq_loop(f1, laws, 4, 250, imp1, sh1, True, bmap, None, None, None, 0, 0, 0)
        par_of2, par_sv2, par_cr2 = xao_optimize_program_cert(f2, laws, 4, 250)
        seq_of2, seq_cnt2, seq_cr2 = xao_opt_program_seq_loop(f2, laws, 4, 250, imp2, sh2, True, bmap, None, None, None, 0, 0, 0)
        par_of3, _dc3, rc3, vc3, on3, nn3 = xao_optimize_program(f1, laws, 4, 250)
        lean_p1 = xao_emit_lean_proof_text(par_cr1, laws)
        lean_s1 = xao_emit_lean_proof_text(seq_cr1, laws)
        lean_p2 = xao_emit_lean_proof_text(par_cr2, laws)
        lean_s2 = xao_emit_lean_proof_text(seq_cr2, laws)
        task0 = xao_opt_one_form_task(
            [sym("def"), sym("t0"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0]],
            laws,
            4,
            250,
            None,
            {},
            True,
            bmap
        )
        pass_ = (
            al_equal(par_of1, seq_of1) and
            (
                al_bool(al_num_eq(al_at(par_sv1, 0), al_at(seq_cnt1, 0))) and
                (
                    al_bool(al_num_eq(al_at(par_sv1, 1), al_at(seq_cnt1, 1))) and
                    (
                        al_bool(al_num_eq(al_at(par_sv1, 2), al_at(seq_cnt1, 2))) and
                        (
                            al_equal(lean_p1, lean_s1) and
                            (
                                al_equal(par_of2, seq_of2) and
                                (
                                    al_bool(al_num_eq(al_at(par_sv2, 0), al_at(seq_cnt2, 0))) and
                                    (
                                        al_bool(al_num_eq(al_at(par_sv2, 1), al_at(seq_cnt2, 1))) and
                                        (
                                            al_bool(al_num_eq(al_at(par_sv2, 2), al_at(seq_cnt2, 2))) and
                                            (
                                                al_equal(lean_p2, lean_s2) and
                                                (
                                                    al_bool(al_num_eq(al_at(par_sv1, 0), 17)) and
                                                    (
                                                        al_bool(al_num_eq(al_at(par_sv1, 1), 15)) and
                                                        (
                                                            al_bool(al_num_eq(rc3, 16)) and
                                                            (
                                                                al_bool(al_num_eq(vc3, 16)) and
                                                                (
                                                                    al_bool((nn3 < on3)) and
                                                                    (
                                                                        al_bool((not al_equal(par_of3, par_of1))) and
                                                                        (al_bool(al_num_eq(al_at(task0, 1), 1)) and al_bool(al_num_eq(al_at(task0, 2), 1)))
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
        return xao_st_report("parallel-pmap-vec-parity", pass_, (
            "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity"
            if al_truthy(pass_)
            else "FAILED parallel pmap-vec parity"
        ))

# Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
# vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
# !caps: (!io !fs !exec)
def xao_st_test_encoding(laws):
    e1 = xao_st_check_text("enc-user-f64-form-quoted", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n", laws)
    e2 = xao_st_check_text("enc-dotted-float-tail", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n", laws)
    e3 = xao_st_check_text("enc-vector-and-escapes", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n", laws)
    e4 = xao_st_check_text("enc-string-mentions-sentinel", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n", laws)
    e5 = xao_st_check_text("inf-literals-print-back", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n", laws)
    e6 = xao_st_check_text("bar-escaped-bar-sentinel-text", "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)", "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n", laws)
    e7 = xao_st_check_text("bar-escaped-bar-tilde-text", "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)", "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n", laws)
    e8 = xao_st_check_text("bar-backslash-and-string-escapes", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n", laws)
    q1 = xao_parse_program("(def f (x) (quote . b))")
    q2 = xao_parse_program("(def f (x) '(quote . b))")
    q3 = xao_st_report("quote-improper-clean-error", (
        (head(q2) if al_equal(tail(q1), "malformed quote: improper argument list") else None)
        if (head(q1) is None)
        else None
    ), (tail(q1) if (head(q1) is None) else "malformed quote accepted"))
    g1 = xao_st_report("self-test-in-dir-guard", (
        al_bool((xao_self_test_dir_ok_p("/tmp") is None)) and
        (
            al_bool((xao_self_test_dir_ok_p("/nonexistent-xyz-dir") is None)) and
            al_bool((xao_self_test_dir_ok_p("") is None))
        )
    ), "world-writable, missing and empty dirs refused")
    r1 = xao_parse_program("(def f (x) (a . b))")
    r2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))")
    r3 = xao_parse_program("(def f (x) (a . 1.5))")
    p1 = ((al_bool((head(r3) is None)) if al_truthy(head(r2)) else None) if (head(r1) is None) else None)
    u1 = xao_st_report("dotted-code-clean-error", p1, (tail(r1) if (head(r1) is None) else "dotted code accepted"))
    return (
        (
            (
                (
                    (
                        (
                            (
                                (((u1 if al_truthy(g1) else None) if al_truthy(q3) else None) if al_truthy(e8) else None)
                                if al_truthy(e7)
                                else None
                            )
                            if al_truthy(e6)
                            else None
                        )
                        if al_truthy(e5)
                        else None
                    )
                    if al_truthy(e4)
                    else None
                )
                if al_truthy(e3)
                else None
            )
            if al_truthy(e2)
            else None
        )
        if al_truthy(e1)
        else None
    )

# Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
# print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
def xao_rc_snippets():
    return [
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

# Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
def xao_rc_same(a, b):
    return (al_equal(a, b) and al_equal(format_program(a), format_program(b)))

# Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
# !caps: !try
def xao_rc_check(txt):
    b = xa_try((lambda : parse_lisp(txt)))
    m = xao_parse_lisp(txt)
    if al_eq(al_at(b, 0), sym("ok")):
        if (head(m) is None):
            return "tool rejects input the compiler accepts"
        elif al_truthy(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m)))):
            return None
        elif (not al_truthy(xao_rc_same(al_at(b, 1), xao_fl_dec(tail(m))))):
            return "AST differs from the compiler's reader"
        else:
            return None
    elif al_truthy(head(m)):
        return "tool accepts input the compiler rejects"
    else:
        return None

# Run reader-parity checks across every snippet in the built-in edge-case corpus.
# !caps: !try
def xao_rc_check_all(items, i):
    if (items is None):
        return None
    else:
        e = xao_rc_check(head(items))
        if (e is None):
            return xao_rc_check_all(tail(items), al_wrap((i + 1)))
        else:
            return ("snippet " + str(i) + ": " + e)

# Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
# !caps: !fs-ro
def xao_rc_corpus_path():
    if (not (sys_stat("tests/reader_corpus.aln") is None)):
        return "tests/reader_corpus.aln"
    elif (not (sys_stat("../tests/reader_corpus.aln") is None)):
        return "../tests/reader_corpus.aln"
    else:
        return None

# Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
# !caps: (!io !fs-ro !try)
def xao_st_test_reader_parity(laws):
    e1 = xao_rc_check_all(xao_rc_snippets(), 0)
    cp = xao_rc_corpus_path()
    e2 = (None if (cp is None) else xao_rc_check(read_file(cp)))
    r1 = xao_st_check_text("bar-symbols-kept-in-print-back", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n", laws)
    r2 = xao_st_check_text("bar-symbols-and-floats-with-opt", "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))", "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n", laws)
    ok = (al_bool((e1 is None)) and al_bool((e2 is None)))
    if (cp is None):
        print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
    else:
        print((("[PASS] " if (e2 is None) else "[FAIL] ") + "reader-corpus " + cp + ("" if (e2 is None) else (": " + e2))))
    print((("[PASS] " if (e1 is None) else "[FAIL] ") + "reader-snippets" + ("" if (e1 is None) else (": " + e1))))
    return ((r2 if al_truthy(r1) else None) if al_truthy(ok) else None)

# Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
# !caps: (!io !fs !try)
def xao_st_test_r5_r4_soundness(laws, tmp_dir):
    mv_src = ("(def ret2 () (values 10 20))\n" + "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n" + "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n" + "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n" + "(def f-tail () (append nil (ret2)))\n" + "(def mv-vals () (append nil (values 1 2)))\n" + "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n")
    mv_exp = [
        [sym("def"), sym("ret2"), None, [sym("values"), 10, 20]],
        [
            sym("def"),
            sym("mv-append"),
            None,
            [
                sym("bind"),
                [sym("a"), sym("b")],
                [sym("append"), None, [sym("ret2")]],
                [sym("list"), sym("a"), sym("b")]
            ]
        ],
        [
            sym("def"),
            sym("mv-car-cons"),
            None,
            [
                sym("bind"),
                [sym("a"), sym("b")],
                [sym("car"), [sym("cons"), [sym("ret2")], 1]],
                [sym("list"), sym("a"), sym("b")]
            ]
        ],
        [
            sym("def"),
            sym("mv-cdr-cons"),
            None,
            [
                sym("bind"),
                [sym("a"), sym("b")],
                [sym("cdr"), [sym("cons"), 1, [sym("ret2")]]],
                [sym("list"), sym("a"), sym("b")]
            ]
        ],
        [sym("def"), sym("f-tail"), None, [sym("append"), None, [sym("ret2")]]],
        [sym("def"), sym("mv-vals"), None, [sym("append"), None, [sym("values"), 1, 2]]],
        [
            sym("def"),
            sym("sv-ok"),
            [sym("xs")],
            [sym("car"), [sym("cons"), [sym("append"), None, sym("xs")], 1]]
        ]
    ]
    r5_5 = xao_st_check_prog("r5-5-mv-truncation-safe", mv_src, mv_exp, laws)
    mac_src = ("(module mymac\n" + "  (export quote-it)\n" + "  (defmacro quote-it (e) (list 'quote e)))\n" + "(import mymac :as m)\n" + "(def f () (m/quote-it (fx+ 1 2)))\n" + "(def g () (mymac/quote-it (fx+ 1 2)))\n" + "(def h ((x i64)) -> i64 (fx+ x 0))\n")
    pmac = xao_parse_program(mac_src)
    r5_6_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, [
                    [
                        sym("module"),
                        sym("mymac"),
                        [sym("export"), sym("quote-it")],
                        [
                            sym("defmacro"),
                            sym("quote-it"),
                            [sym("e")],
                            [sym("list"), [sym("quote"), sym("quote")], sym("e")]
                        ]
                    ],
                    [sym("import"), sym("mymac"), sym(":as"), sym("m")],
                    [sym("def"), sym("f"), None, [sym("m/quote-it"), [sym("fx+"), 1, 2]]],
                    [sym("def"), sym("g"), None, [sym("mymac/quote-it"), [sym("fx+"), 1, 2]]],
                    [sym("def"), sym("h"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
                ])
        )(*(xao_optimize_program_guarded(tail(pmac), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(pmac))
        else None
    )
    r5_6 = xao_st_report("r5-6-inline-mod-macro-guard", r5_6_ok, (
        "inline module defmacro via m/quote-it and mymac/quote-it protected"
        if al_truthy(r5_6_ok)
        else "inline module macro call was rewritten"
    ))
    _w1 = write_file(
        xao_path_join(tmp_dir, "r5extmod.aln"),
        "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
    )
    _w2 = write_file(
        xao_path_join(tmp_dir, "r5midmod.aln"),
        "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
    )
    _w3 = write_file(xao_path_join(tmp_dir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n")
    _w4 = write_file(xao_path_join(tmp_dir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n")
    ext_src = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
    mid_src = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
    cyc_src = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n"
    pext = xao_parse_program(ext_src)
    pmid = xao_parse_program(mid_src)
    pcyc = xao_parse_program(cyc_src)
    r5_7_ok = (
        (
            (
                (
                    lambda of1, _sv1, _cr1:
                        (
                            lambda of2, _sv2, _cr2:
                                (
                                    lambda of3, _sv3, _cr3:
                                        (
                                            al_equal(of1, [
                                                [sym("import"), sym("r5extmod")],
                                                [
                                                    sym("def"),
                                                    sym("f"),
                                                    None,
                                                    [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0]]
                                                ]
                                            ]) and
                                            (
                                                al_equal(of2, [
                                                    [sym("import"), sym("r5midmod")],
                                                    [
                                                        sym("def"),
                                                        sym("g"),
                                                        None,
                                                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0]]
                                                    ]
                                                ]) and
                                                al_equal(of3, [
                                                    [sym("import"), sym("r5cyca")],
                                                    [
                                                        sym("def"),
                                                        sym("h"),
                                                        None,
                                                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("fx*"), sym("x"), 0]]
                                                    ]
                                                ])
                                            )
                                        )
                                )(*(xao_optimize_program_guarded(tail(pcyc), laws, 4, 250, None, tmp_dir)))
                        )(*(xao_optimize_program_guarded(tail(pmid), laws, 4, 250, None, tmp_dir)))
                )(*(xao_optimize_program_guarded(tail(pext), laws, 4, 250, None, tmp_dir)))
                if al_truthy(head(pcyc))
                else None
            )
            if al_truthy(head(pmid))
            else None
        )
        if al_truthy(head(pext))
        else None
    )
    r5_7 = xao_st_report("r5-7-external-import-shadow", r5_7_ok, (
        "direct, transitive, and cyclic bare external import exports shadow builtin tables"
        if al_truthy(r5_7_ok)
        else "external import export failed to shadow char-code"
    ))
    c1 = ("(def main () !io (print (str '|a" + bytes_byte(1) + "%f64pinf|)) (print (str '|a" + bytes_byte(12) + "%f64~x|)) (print (str '|" + bytes_byte(31) + "%f64ninf|)))")
    pc1 = xao_parse_program(c1)
    r4_5_ok = (
        (
            lambda of, _sv, _cr:
                (
                    lambda out:
                        (
                            lambda re:
                                (
                                    (al_equal(tail(re), tail(pc1)) and al_bool((not al_truthy(xao_str_contains_p(out, "1e999")))))
                                    if al_truthy(head(re))
                                    else None
                                )
                        )(xao_parse_program(out))
                )(xao_format_out(of))
        )(*(xao_optimize_program_guarded(tail(pc1), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(pc1))
        else None
    )
    r4_5 = xao_st_report("r4-5-ctrl-byte-f64-symbol", r4_5_ok, (
        "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact"
        if al_truthy(r4_5_ok)
        else "control byte symbol was corrupted"
    ))
    t_bad = (
        al_bool((head(xao_parse_program("(def f () (->>))")) is None)) and
        (
            al_bool((head(xao_parse_program("(def f (x) (->> x (and t)))")) is None)) and
            (
                al_bool((head(xao_parse_program("(def f (x) (->> x nil))")) is None)) and
                (
                    al_bool((head(xao_parse_program("(def f (x) (->> x 1.5))")) is None)) and
                    (
                        al_bool((head(xao_parse_program("(def f (x) (->> x 42))")) is None)) and
                        (
                            al_bool((head(xao_parse_program("(def f (x) (->> x (nil 1)))")) is None)) and
                            (
                                al_bool((head(xao_parse_program("(def f () (|-\\>\\>|))")) is None)) and
                                (
                                    al_bool((head(xao_parse_program("(def f (x) (|-\\>\\>| x if))")) is None)) and
                                    (
                                        al_bool((head(xao_parse_program("(def f () `#(,(->>)))")) is None)) and
                                        (
                                            al_bool((head(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))")) is None)) and
                                            (
                                                al_bool((head(xao_parse_program("(def f () ``(a ,,(->>)))")) is None)) and
                                                al_bool((head(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))")) is None))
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
    t_good = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        head(xao_parse_program("(def f () ``#(,(->>)))"))
                                        if al_truthy(head(xao_parse_program("(def f () `#((->>)))")))
                                        else None
                                    )
                                    if al_truthy(head(xao_parse_program("(def f () ``(a ,(->>)))")))
                                    else None
                                )
                                if al_truthy(head(xao_parse_program("(def f () #((->>)))")))
                                else None
                            )
                            if al_truthy(head(xao_parse_program("(def f () '(->> x t))")))
                            else None
                        )
                        if al_truthy(head(xao_parse_program("(def f () '(->>))")))
                        else None
                    )
                    if al_truthy(head(xao_parse_program("(def g (t) (->> 1 (t 2)))")))
                    else None
                )
                if al_truthy(head(xao_parse_program("(def f (t) (->> 1 t))")))
                else None
            )
            if al_truthy(head(xao_parse_program("(def f (x) (->> x))")))
            else None
        )
        if al_truthy(head(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))")))
        else None
    )
    r4_13 = xao_st_report("r4-13-thread-shape-parity", (t_good if al_truthy(t_bad) else None), (
        "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)"
        if (al_truthy(t_bad) and al_truthy(t_good))
        else ("t-bad=" + ("ok" if al_truthy(t_bad) else "FAIL") + " t-good=" + ("ok" if al_truthy(t_good) else "FAIL"))
    ))
    return (
        (
            ((r4_13 if al_truthy(r4_5) else None) if al_truthy(r5_7) else None)
            if al_truthy(r5_6)
            else None
        )
        if al_truthy(r5_5)
        else None
    )

# Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
# !caps: (!io !fs !try)
def xao_st_test_w2c(laws, tmp_dir):
    r1 = xao_st_w2c_type_decls(laws, tmp_dir)
    r2 = xao_st_w2c_gen_headers(laws, tmp_dir)
    r3 = xao_st_w2c_containers(laws, tmp_dir)
    r4 = xao_st_w2c_stdlib_helpers(laws, tmp_dir)
    return (((r4 if al_truthy(r3) else None) if al_truthy(r2) else None) if al_truthy(r1) else None)

# w2c part 1: top-level and module (type ...) declarations pass through without strict-mode fallback.
# !caps: (!io !fs !try)
def xao_st_w2c_type_decls(laws, tmp_dir):
    type_src = ("(type IntVec (vec i64))\n" + "(type (PairOf a b) (pair a b))\n" + "(def use-type ((x i64)) -> i64 (fx+ x 0))\n" + "(module TM\n" + "  (type LocalPV (pvec i64))\n" + "  (type (Res ok err) (pair ok err))\n" + "  (def inner ((n i64)) -> i64 (fx* n 1)))\n")
    type_exp = [
        [sym("type"), sym("intvec"), [sym("vec"), sym("i64")]],
        [sym("type"), [sym("pairof"), sym("a"), sym("b")], [sym("pair"), sym("a"), sym("b")]],
        [sym("def"), sym("use-type"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [
            sym("module"),
            sym("tm"),
            [sym("type"), sym("localpv"), [sym("pvec"), sym("i64")]],
            [sym("type"), [sym("res"), sym("ok"), sym("err")], [sym("pair"), sym("ok"), sym("err")]],
            [sym("def"), sym("inner"), [[sym("n"), sym("i64")]], sym("->"), sym("i64"), sym("n")]
        ]
    ]
    pt = xao_parse_program(type_src)
    t_type_ok = (
        (
            al_bool((not (head(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n")) is None)))
            if al_truthy((
                lambda of, _sv, _cr:
                    al_equal(of, type_exp)
            )(*(xao_optimize_program_guarded(tail(pt), laws, 4, 250, None, tmp_dir))))
            else None
        )
        if al_truthy(head(pt))
        else None
    )
    r1 = xao_st_report("w2c-type-decls-passthrough", t_type_ok, (
        "top-level and module (type ...) passed through without strict-mode fallback"
        if al_truthy(t_type_ok)
        else "type decl passthrough or strict-mode check failed"
    ))
    return r1

# w2c part 2: generic fn headers are preserved, optimized, shadowed and impurity/macro/cert/refinement checked.
# !caps: (!io !fs !try)
def xao_st_w2c_gen_headers(laws, tmp_dir):
    gen_src = ("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n" + "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n" + "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n" + "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n" + "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n" + "(module GM\n" + "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n")
    gen_exp = [
        [
            sym("def"),
            [sym("swap"), sym("a"), sym("b")],
            [[sym("x"), sym("a")], [sym("y"), sym("b")]],
            sym("->"),
            [sym("pair"), sym("b"), sym("a")],
            [sym("cons"), sym("y"), [sym("if"), True, sym("x"), sym("y")]]
        ],
        [
            sym("def-"),
            [sym("id"), sym("a")],
            [[sym("x"), sym("a")]],
            sym("->"),
            [sym("a"), [sym("not"), [sym("null"), sym("result")]]],
            sym("x")
        ],
        [
            sym("def"),
            [sym("keep-big"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("a"),
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            [sym("opt-i64"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        [
            sym("defun-local"),
            [sym("loc-id"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            sym("n")
        ],
        [
            sym("module"),
            sym("gm"),
            [
                sym("def"),
                [sym("m-opt"), sym("a")],
                [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
                sym("->"),
                sym("i64"),
                sym("n")
            ]
        ]
    ]
    pg = xao_parse_program(gen_src)
    gen_opt_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, gen_exp)
        )(*(xao_optimize_program_guarded(tail(pg), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(pg))
        else None
    )
    gen_sh_src = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n"
    gen_sh_ok = xao_st_check_prog("w2c-gen-fn-shadow", gen_sh_src, [
        [sym("def"), [sym("car"), sym("a")], [[sym("x"), sym("a")]], sym("->"), sym("a"), sym("x")],
        [sym("def"), sym("f"), [sym("x")], [sym("car"), [sym("cons"), sym("x"), 1]]]
    ], laws)
    gen_imp_forms = tail(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"))
    gen_imp_map = xao_find_impure_defuns(gen_imp_forms)
    gen_imp_ok = (al_bool((sym("imp") in gen_imp_map)) and al_bool((not (sym("ok") in gen_imp_map))))
    gen_mac_src = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n"
    gen_mac_p = xao_parse_program(gen_mac_src)
    gen_mac_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, [
                    [sym("defmacro"), sym("mym"), [sym("x")], sym("x")],
                    [
                        sym("def"),
                        [sym("use-m"), sym("a")],
                        [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
                        sym("->"),
                        sym("i64"),
                        [sym("mym"), [sym("fx+"), sym("n"), 0]]
                    ]
                ])
        )(*(xao_optimize_program_guarded(tail(gen_mac_p), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(gen_mac_p))
        else None
    )
    gen_cert_p = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))")
    gen_cert_ok = (
        (
            lambda of, _sv, cr:
                (
                    xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_id_lean_sound")
                    if al_equal(of, [
                        [
                            sym("def"),
                            [sym("id-lean"), sym("a")],
                            [[sym("x"), sym("i64")], [sym("y"), sym("a")]],
                            sym("->"),
                            sym("i64"),
                            sym("x")
                        ]
                    ])
                    else None
                )
        )(*(xao_optimize_program_cert_ex(tail(gen_cert_p), laws, 4, 250, True)))
        if al_truthy(head(gen_cert_p))
        else None
    )
    gen_bad_p = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n")
    gen_bad_ok = (
        (
            lambda of, _sv, _cr:
                al_equal(of, [
                    [sym("def"), [sym("bad")], [sym("x")], [sym("+"), sym("x"), 0]],
                    [sym("def"), [sym("bad2"), 1], [sym("x")], [sym("+"), sym("x"), 0]]
                ])
        )(*(xao_optimize_program_guarded(tail(gen_bad_p), laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(gen_bad_p))
        else None
    )
    gen_thr_ok = (
        al_bool((head(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)")) is None)) and
        al_bool((not (head(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)")) is None)))
    )
    r2 = xao_st_report("w2c-gen-fn-headers", (
        (
            (
                (
                    ((gen_thr_ok if al_truthy(gen_bad_ok) else None) if al_truthy(gen_cert_ok) else None)
                    if al_truthy(gen_mac_ok)
                    else None
                )
                if al_truthy(gen_imp_ok)
                else None
            )
            if al_truthy(gen_sh_ok)
            else None
        )
        if al_truthy(gen_opt_ok)
        else None
    ), "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked")
    return r2

# w2c part 3: parameterized and unique containers, nested types and refined returns.
# !caps: (!io !fs !try)
def xao_st_w2c_containers(laws, tmp_dir):
    tp_a = map_put({}, "a", True)
    ctors_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_bool((head(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)")) is None)) and
                                                                                                                                                                                                    al_bool((not (head(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")) is None)))
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(xao_user_struct_ret_p([sym("struct"), sym("foo")]))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xao_user_struct_ret_p([sym("option"), sym("i64")]))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xao_user_struct_ret_p_with(sym("a"), tp_a))
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if (xao_user_struct_ret_p([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) is None)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if (xao_user_struct_ret_p([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0]]) is None)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if (xao_user_struct_ret_p([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0]]) is None)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if (xao_user_struct_ret_p([sym("!vec"), [sym("list"), sym("i64")]]) is None)
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if (xao_user_struct_ret_p([sym("pvec"), [sym("vec"), sym("i64")]]) is None)
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if (xao_user_struct_ret_p([sym("fn"), [sym("i64")], sym("i64")]) is None)
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if (xao_user_struct_ret_p([sym("!map"), sym("str"), sym("i64")]) is None)
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if (xao_user_struct_ret_p([sym("!vec"), sym("i64")]) is None)
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if (xao_user_struct_ret_p([sym("pvec"), sym("i64")]) is None)
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if (xao_type_expr_p_with(sym("!"), None, True) is None)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if (xao_type_expr_loop([cons([sym("!vec"), sym("i64")], True)], None, True) is None)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_equal(xao_split_ret_refinement_with([sym("mybox"), [sym("!vec"), sym("i64")]], None), cons(sym("mybox"), [sym("!vec"), sym("i64")]))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_equal(xao_split_ret_refinement_with([sym("option"), [sym(">"), sym("result"), 0]], None), cons(sym("option"), [sym(">"), sym("result"), 0]))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_equal(xao_split_ret_refinement_with([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], None), cons([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], None))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_equal(xao_split_ret_refinement_with([sym("option"), [sym("box"), sym("i64")]], None), cons([sym("option"), [sym("box"), sym("i64")]], None))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_equal(xao_split_ret_base_type_with([sym("a"), [sym(">"), sym("result"), 0]], tp_a), sym("a"))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_equal(xao_split_ret_base_type([sym("!vec"), [sym(">"), [sym("vec-len"), sym("result")], 0]]), sym("!vec"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(xao_split_ret_base_type([sym("pvec"), [sym(">"), [sym("pvec-len"), sym("result")], 0]]), sym("pvec"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_equal(xao_split_ret_base_type([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]), [sym("fn"), [sym("i64")], sym("i64")])
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(xao_split_ret_base_type([[sym("!map"), sym("str"), sym("i64")], [sym(">"), [sym("map-len"), sym("result")], 0]]), [sym("!map"), sym("str"), sym("i64")])
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_equal(xao_split_ret_base_type([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0]]), [sym("pvec"), sym("i64")])
                                                                                                    else None
                                                                                                )
                                                                                                if al_equal(xao_split_ret_base_type([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0]]), [sym("!vec"), sym("i64")])
                                                                                                else None
                                                                                            )
                                                                                            if al_equal(xao_split_ret_base_type([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]), [sym("!map"), sym("str"), [sym("pvec"), sym("i64")]])
                                                                                            else None
                                                                                        )
                                                                                        if al_equal(xao_split_ret_base_type([sym("!vec"), [sym("list"), sym("i64")]]), [sym("!vec"), [sym("list"), sym("i64")]])
                                                                                        else None
                                                                                    )
                                                                                    if al_equal(xao_split_ret_base_type([sym("pvec"), [sym("vec"), sym("i64")]]), [sym("pvec"), [sym("vec"), sym("i64")]])
                                                                                    else None
                                                                                )
                                                                                if (xao_type_expr_p_with([sym("!vec"), sym("i64"), sym("str")], None, None) is None)
                                                                                else None
                                                                            )
                                                                            if (xao_type_expr_p_with([sym("vec"), [sym("!vec"), sym("i64")]], None, None) is None)
                                                                            else None
                                                                        )
                                                                        if al_truthy(xao_type_expr_p_with(
                                                                            [sym("fn"), [[sym("pvec"), sym("a")], sym("i64")], [sym("pair"), sym("a"), sym("bool")]],
                                                                            tp_a,
                                                                            None
                                                                        ))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xao_type_expr_p_with([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]], None, None))
                                                                    else None
                                                                )
                                                                if al_truthy(xao_type_expr_p_with([sym("!vec"), [sym("list"), sym("i64")]], None, None))
                                                                else None
                                                            )
                                                            if al_truthy(xao_type_expr_p_with([sym("pvec"), [sym("vec"), sym("i64")]], None, None))
                                                            else None
                                                        )
                                                        if al_truthy(xao_type_expr_p_with([sym("!map"), sym("str"), sym("i64")], None, None))
                                                        else None
                                                    )
                                                    if al_truthy(xao_type_expr_p_with([sym("!vec"), sym("i64")], None, None))
                                                    else None
                                                )
                                                if al_truthy(xao_type_expr_p_with([sym("pvec"), sym("i64")], None, None))
                                                else None
                                            )
                                            if al_truthy(xao_known_field_type_p([sym("fn"), [sym("i64")], sym("i64")]))
                                            else None
                                        )
                                        if al_truthy(xao_known_field_type_p([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]))
                                        else None
                                    )
                                    if al_truthy(xao_known_field_type_p([sym("pvec"), [sym("vec"), sym("i64")]]))
                                    else None
                                )
                                if al_truthy(xao_known_field_type_p([sym("!vec"), sym("i64")]))
                                else None
                            )
                            if al_truthy(xao_known_field_type_p(sym("fn")))
                            else None
                        )
                        if al_truthy(xao_known_field_type_p(sym("pvec")))
                        else None
                    )
                    if al_truthy(xao_builtin_type_ctor_p("fn"))
                    else None
                )
                if al_truthy(xao_builtin_type_ctor_p("!map"))
                else None
            )
            if al_truthy(xao_builtin_type_ctor_p("!vec"))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("pvec"))
        else None
    )
    cont_src = ("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n" + "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n" + "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n" + "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n" + "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n" + "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n")
    cont_exp = [
        [
            sym("def"),
            sym("c1"),
            [[sym("v"), [sym("!vec"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0]],
            [sym("vec-set"), sym("v"), 0, sym("n")]
        ],
        [
            sym("def"),
            sym("c2"),
            [[sym("pv"), [sym("pvec"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0]],
            [sym("pvec-push"), sym("pv"), sym("n")]
        ],
        [
            sym("def"),
            sym("c3"),
            [[sym("m"), [sym("!map"), sym("str"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("!map"), sym("str"), sym("i64")],
            [sym("map-put"), sym("m"), "k", sym("n")]
        ],
        [
            sym("def"),
            sym("c4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
            [sym("lambda"), [[sym("y"), sym("i64")]], [sym("+"), sym("y"), sym("n")]]
        ],
        [
            sym("def"),
            sym("c5"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("pvec"), [sym("vec"), sym("i64")]],
            [sym("pvec-push"), [sym("pvec-empty")], [sym("vec"), sym("n")]]
        ],
        [
            sym("def"),
            sym("c6"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("!vec"), [sym("list"), sym("i64")]],
            [sym("vec"), [sym("list"), sym("n")]]
        ]
    ]
    cont_prog_ok = xao_st_check_prog("w2c-containers-prog", cont_src, cont_exp, laws)
    r3 = xao_st_report("w2c-param-unique-containers", (cont_prog_ok if al_truthy(ctors_ok) else None), "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled")
    return r3

# w2c part 4: the six pure stdlib helpers are pure but not total, so trapping guards stay sound.
# !caps: (!io !fs !try)
def xao_st_w2c_stdlib_helpers(laws, tmp_dir):
    helpers_pure_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        al_bool((xao_total_expr_p([sym("map-get-or"), sym("m"), sym("k"), 0], {}, {}) is None)) and
                                                        (
                                                            al_bool((xao_total_expr_p([sym("get-or"), sym("m"), sym("k"), 0], {}, {}) is None)) and
                                                            (
                                                                al_bool((xao_total_expr_p([sym("vec-get-or"), sym("v"), 0, 0], {}, {}) is None)) and
                                                                (
                                                                    al_bool((xao_total_expr_p([sym("pvec-get-or"), sym("pv"), 0, 0], {}, {}) is None)) and
                                                                    (
                                                                        al_bool((xao_total_expr_p([sym("list-head-or"), sym("xs"), 0], {}, {}) is None)) and
                                                                        al_bool((xao_total_expr_p([sym("try-parse-lisp"), sym("s")], {}, {}) is None))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                    if al_truthy(xao_pure_expr_p([sym("try-parse-lisp"), sym("s")]))
                                                    else None
                                                )
                                                if al_truthy(xao_pure_expr_p([sym("list-head-or"), sym("xs"), 0]))
                                                else None
                                            )
                                            if al_truthy(xao_pure_expr_p([sym("pvec-get-or"), sym("pv"), 0, 0]))
                                            else None
                                        )
                                        if al_truthy(xao_pure_expr_p([sym("vec-get-or"), sym("v"), 0, 0]))
                                        else None
                                    )
                                    if al_truthy(xao_pure_expr_p([sym("get-or"), sym("m"), sym("k"), 0]))
                                    else None
                                )
                                if al_truthy(xao_pure_expr_p([sym("map-get-or"), sym("m"), sym("k"), 0]))
                                else None
                            )
                            if al_truthy(xao_pure_op_p(sym("try-parse-lisp")))
                            else None
                        )
                        if al_truthy(xao_pure_op_p(sym("list-head-or")))
                        else None
                    )
                    if al_truthy(xao_pure_op_p(sym("pvec-get-or")))
                    else None
                )
                if al_truthy(xao_pure_op_p(sym("vec-get-or")))
                else None
            )
            if al_truthy(xao_pure_op_p(sym("get-or")))
            else None
        )
        if al_truthy(xao_pure_op_p(sym("map-get-or")))
        else None
    )
    helpers_sound_ok = (
        (
            (
                xao_st_check_prog("w2c-shadow-map-get-or", "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))", [
                    [
                        sym("def"),
                        sym("map-get-or"),
                        [sym("m"), sym("k"), sym("d")],
                        sym("!io"),
                        [sym("print"), sym("k")],
                        sym("d")
                    ],
                    [
                        sym("def"),
                        sym("f"),
                        [sym("c"), sym("m"), sym("k")],
                        [
                            sym("if"),
                            sym("c"),
                            [sym("map-get-or"), sym("m"), sym("k"), 0],
                            [sym("map-get-or"), sym("m"), sym("k"), 0]
                        ]
                    ]
                ], laws)
                if al_truthy(xao_st_kept(
                    "w2c-map-get-or-impure-arg",
                    [
                        sym("if"),
                        sym("c"),
                        [sym("map-get-or"), [sym("print"), 1], sym("k"), 0],
                        [sym("map-get-or"), [sym("print"), 1], sym("k"), 0]
                    ],
                    laws
                ))
                else None
            )
            if al_truthy(xao_st_opt_list([
                [
                    "w2c-map-get-or-ifsame",
                    [
                        sym("let"),
                        [[sym("c"), 1]],
                        [
                            sym("if"),
                            sym("c"),
                            [sym("map-get-or"), sym("m"), sym("k"), 0],
                            [sym("map-get-or"), sym("m"), sym("k"), 0]
                        ]
                    ],
                    [sym("let"), [[sym("c"), 1]], [sym("map-get-or"), sym("m"), sym("k"), 0]]
                ],
                [
                    "w2c-get-or-ifsame",
                    [
                        sym("let"),
                        [[sym("c"), 1]],
                        [
                            sym("if"),
                            sym("c"),
                            [sym("get-or"), sym("m"), sym("k"), 0],
                            [sym("get-or"), sym("m"), sym("k"), 0]
                        ]
                    ],
                    [sym("let"), [[sym("c"), 1]], [sym("get-or"), sym("m"), sym("k"), 0]]
                ],
                [
                    "w2c-vec-get-or-ifsame",
                    [
                        sym("let"),
                        [[sym("c"), 1]],
                        [
                            sym("if"),
                            sym("c"),
                            [sym("vec-get-or"), sym("v"), sym("i"), 0],
                            [sym("vec-get-or"), sym("v"), sym("i"), 0]
                        ]
                    ],
                    [sym("let"), [[sym("c"), 1]], [sym("vec-get-or"), sym("v"), sym("i"), 0]]
                ],
                [
                    "w2c-pvec-get-or-ifsame",
                    [
                        sym("let"),
                        [[sym("c"), 1]],
                        [
                            sym("if"),
                            sym("c"),
                            [sym("pvec-get-or"), sym("pv"), sym("i"), 0],
                            [sym("pvec-get-or"), sym("pv"), sym("i"), 0]
                        ]
                    ],
                    [sym("let"), [[sym("c"), 1]], [sym("pvec-get-or"), sym("pv"), sym("i"), 0]]
                ],
                [
                    "w2c-list-head-or-ifsame",
                    [
                        sym("let"),
                        [[sym("c"), 1]],
                        [sym("if"), sym("c"), [sym("list-head-or"), sym("xs"), 0], [sym("list-head-or"), sym("xs"), 0]]
                    ],
                    [sym("let"), [[sym("c"), 1]], [sym("list-head-or"), sym("xs"), 0]]
                ],
                [
                    "w2c-try-parse-lisp-ifsame",
                    [
                        sym("let"),
                        [[sym("c"), 1]],
                        [sym("if"), sym("c"), [sym("try-parse-lisp"), sym("s")], [sym("try-parse-lisp"), sym("s")]]
                    ],
                    [sym("let"), [[sym("c"), 1]], [sym("try-parse-lisp"), sym("s")]]
                ]
            ], laws))
            else None
        )
        if al_truthy(xao_st_kept_list([
            cons("w2c-map-get-or-cond-kept", [sym("if"), [sym("map-get-or"), sym("m"), sym("k"), 0], 1, 1]),
            cons(
                "w2c-get-or-carcons-kept",
                [sym("car"), [sym("cons"), 1, [sym("get-or"), sym("m"), sym("k"), 0]]]
            ),
            cons(
                "w2c-vec-get-or-cdrcons-kept",
                [sym("cdr"), [sym("cons"), [sym("vec-get-or"), sym("v"), 0, 0], 1]]
            ),
            cons("w2c-pvec-get-or-mul0-kept", [sym("*"), [sym("pvec-get-or"), sym("pv"), 0, 0], 0]),
            cons("w2c-list-head-or-cond-kept", [sym("if"), [sym("list-head-or"), sym("xs"), 0], 1, 1]),
            cons("w2c-try-parse-lisp-cond-kept", [sym("if"), [sym("try-parse-lisp"), sym("s")], 1, 1]),
            cons(
                "w2c-try-parse-lisp-carcons-kept",
                [sym("car"), [sym("cons"), 1, [sym("try-parse-lisp"), sym("s")]]]
            )
        ], laws))
        else None
    )
    helpers_imp_forms = tail(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"))
    helpers_imp_map = xao_find_impure_defuns(helpers_imp_forms)
    helpers_imp_ok = (
        al_bool((not (sym("lk") in helpers_imp_map))) and
        al_bool((not (sym("tp") in helpers_imp_map)))
    )
    drop_lres = xao_parse_law_forms(
        [
            [
                sym("law"),
                sym("drop-snd"),
                [sym("x"), sym("y")],
                [sym("keep-first"), sym("x"), sym("y")],
                sym("x")
            ]
        ]
    )
    drop_laws = (xao_append_fast(laws, tail(drop_lres)) if al_truthy(head(drop_lres)) else laws)
    m1_add_p = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))")
    m1_add_ok = (
        (
            lambda of, sv, _cr:
                (
                    al_equal(of, [[sym("def"), sym("f"), [[sym("a"), sym("i64")], [sym("x"), sym("any")]], sym("x")]]) and
                    (
                        al_bool(al_num_eq(al_at(sv, 1), 1)) and
                        (al_bool(al_num_eq(al_at(sv, 2), 0)) and al_bool(al_num_eq(al_at(sv, 5), 1)))
                    )
                )
        )(*(xao_optimize_program_guarded(tail(m1_add_p), drop_laws, 4, 250, None, tmp_dir)))
        if al_truthy(head(m1_add_p))
        else None
    )
    m1_custom_ok = (
        (
            (
                (
                    xao_st_report("w2c-m1-custom-drop-total-add-ok", m1_add_ok, "custom dropping law drops provably total (+ a 1) on i64 param")
                    if al_truthy(xao_st_check_opt("w2c-m1-custom-drop-lit-ok", [sym("let"), [[sym("x"), 1]], [sym("keep-first"), sym("x"), 42]], [sym("let"), [[sym("x"), 1]], sym("x")], drop_laws))
                    else None
                )
                if al_truthy(xao_st_kept(
                    "w2c-m1-custom-drop-try-parse-kept",
                    [sym("keep-first"), sym("x"), [sym("try-parse-lisp"), sym("s")]],
                    drop_laws
                ))
                else None
            )
            if al_truthy(xao_st_kept(
                "w2c-m1-custom-drop-map-get-or-kept",
                [sym("keep-first"), sym("x"), [sym("map-get-or"), sym("m"), "k", 0]],
                drop_laws
            ))
            else None
        )
        if al_truthy(head(drop_lres))
        else None
    )
    r4 = xao_st_report("w2c-pure-stdlib-helpers", (
        ((m1_custom_ok if al_truthy(helpers_imp_ok) else None) if al_truthy(helpers_sound_ok) else None)
        if al_truthy(helpers_pure_ok)
        else None
    ), "6 pure stdlib helpers pure/non-total classification and soundness guards verified")
    return r4

# Diamond imports (B and C both import D; the entry imports B, C and D again under alias d2): one resolution parses
# each module file once (3 cached paths for 4 imports of 3 files), stays resolved, and sees D's macro under every name.
# !caps: (!io !fs !try)
def xao_st_test_r16_import_cache(tmp_dir: str) -> bool:
    root = xao_path_join(tmp_dir, "r16dia")
    _m = sys_mkdir(root)
    _d = write_file(
        xao_path_join(root, "dmod.aln"),
        "(module dmod (export dval) (defmacro dmac (x) x) (def dval () 7))\n"
    )
    _b = write_file(
        xao_path_join(root, "bmod.aln"),
        "(module bmod (import dmod) (export bval) (def bval () 1))\n"
    )
    _c = write_file(
        xao_path_join(root, "cmod.aln"),
        "(module cmod (import dmod :as dd) (export cval) (def cval () 2))\n"
    )
    pp = xao_parse_program("(import bmod) (import cmod) (import dmod :as d2) (def f ((x i64)) -> i64 (fx+ x 0))")
    forms = (tail(pp) if al_truthy(head(pp)) else None)
    m, unres, _me, _et, _es, vis, _mt, pc = xao_mg_import_loop_t(xao_mg_imports(forms, None), forms, [root], {}, None, {}, {}, None, {}, {}, {})
    return xao_st_report("r16-import-diamond-parse-once", (
        (
            al_bool((not al_truthy(unres))) and
            (
                al_bool(al_num_eq(al_len(pc), 3)) and
                (
                    al_bool(al_num_eq(al_len(vis), 3)) and
                    (
                        al_bool((sym("dmac") in m)) and
                        (
                            al_bool((sym("dmod/dmac") in m)) and
                            (al_bool((sym("dd/dmac") in m)) and al_bool((sym("d2/dmac") in m)))
                        )
                    )
                )
            )
        )
        if al_truthy(head(pp))
        else None
    ), "diamond imports parse each of the 3 module files once; resolution complete; macro seen under every alias")

# Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
# !caps: (!io !fs !try)
def xao_st_test_n07_import_soundness(laws, tmp_dir):
    rel_root = xao_path_join(tmp_dir, "n07rel")
    rel_sub = xao_path_join(rel_root, "sub")
    lib1 = xao_path_join(tmp_dir, "n07lib1")
    lib1_sub = xao_path_join(lib1, "sub")
    lib2 = xao_path_join(tmp_dir, "n07lib2")
    lib2_sub = xao_path_join(lib2, "sub")
    empty_dir = xao_path_join(tmp_dir, "n07empty")
    _m1 = sys_mkdir(rel_root)
    _m2 = sys_mkdir(rel_sub)
    _m3 = sys_mkdir(lib1)
    _m4 = sys_mkdir(lib1_sub)
    _m5 = sys_mkdir(lib2)
    _m6 = sys_mkdir(lib2_sub)
    _m7 = sys_mkdir(empty_dir)
    evil_src = ("(module sub.evil\n" + "  (export fx+ fx-)\n" + "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" + "  (def fx- (a b) 777))\n")
    sneaky_src = ("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" + "(module sub.sneaky\n" + "  (export foo)\n" + "  (def foo () 42))\n")
    badmid_src = ("(module sub.badmid\n" + "  (import sub.doesnotexist)\n" + "  (export ok)\n" + "  (def ok () 1))\n")
    _w1 = write_file(xao_path_join(rel_sub, "evil.aln"), evil_src)
    _w2 = write_file(xao_path_join(rel_sub, "sneaky.aln"), sneaky_src)
    _w3 = write_file(xao_path_join(rel_sub, "badmid.aln"), badmid_src)
    _w4 = write_file(xao_path_join(lib1_sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n")
    _w5 = write_file(xao_path_join(lib2_sub, "evil.aln"), evil_src)
    body_src = ("(def f ((x i64)) -> i64 (fx+ x 0))\n" + "(def g () -> i64 (fx+ 10 3))\n" + "(def h () -> i64 (fx- 5 5))\n" + "(def k ((y i64)) -> i64 (fx* y 1))\n")
    r1 = xao_st_n07_unresolved(laws, tmp_dir, rel_root, empty_dir, body_src)
    r2 = xao_st_n07_dotted(laws, tmp_dir, rel_root, lib1, lib2, empty_dir, body_src)
    r3 = xao_st_n07_as_only(laws, tmp_dir, rel_root, empty_dir, body_src)
    r4 = xao_st_n07_cli_lib_dir(laws, tmp_dir, lib1, lib2)
    return (((r4 if al_truthy(r3) else None) if al_truthy(r2) else None) if al_truthy(r1) else None)

# n07 part 1: unresolved, malformed and traversal imports fail closed with rewritten=0.
# !caps: (!io !fs !try)
def xao_st_n07_unresolved(laws, tmp_dir, rel_root, empty_dir, body_src):
    p_bare = xao_parse_program(("(import nonexistent)\n" + body_src))
    p_dot = xao_parse_program(("(import sub.nonexistent)\n" + body_src))
    p_trav = xao_parse_program(("(import |../evil|)\n" + body_src))
    p_badopt = xao_parse_program(("(import sub.evil :hiding (+))\n" + body_src))
    p_trans = xao_parse_program(("(import sub.badmid)\n" + body_src))
    unres_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            lambda of5, sv5, cr5:
                                                (
                                                    al_equal(of5, tail(p_trans)) and
                                                    (al_bool(al_num_eq(al_at(sv5, 1), 0)) and al_bool((cr5 is None)))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_trans), laws, 4, 250, True, rel_root, None)))
                                        if al_truthy((
                                            lambda of4, sv4, cr4:
                                                (
                                                    al_equal(of4, tail(p_badopt)) and
                                                    (al_bool(al_num_eq(al_at(sv4, 1), 0)) and al_bool((cr4 is None)))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_badopt), laws, 4, 250, True, rel_root, None))))
                                        else None
                                    )
                                    if al_truthy((
                                        lambda of3, sv3, cr3:
                                            (
                                                al_equal(of3, tail(p_trav)) and
                                                (al_bool(al_num_eq(al_at(sv3, 1), 0)) and al_bool((cr3 is None)))
                                            )
                                    )(*(xao_optimize_program_guarded_ex(tail(p_trav), laws, 4, 250, True, rel_root, None))))
                                    else None
                                )
                                if al_truthy((
                                    lambda of2, sv2, cr2:
                                        (
                                            al_equal(of2, tail(p_dot)) and
                                            (
                                                al_bool(al_num_eq(al_at(sv2, 1), 0)) and
                                                (al_bool(al_num_eq(al_at(sv2, 2), 0)) and al_bool((cr2 is None)))
                                            )
                                        )
                                )(*(xao_optimize_program_guarded_ex(tail(p_dot), laws, 4, 250, True, empty_dir, None))))
                                else None
                            )
                            if al_truthy((
                                lambda of1, sv1, cr1:
                                    (
                                        lambda lean1:
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_f_sound")))) and
                                                                        (
                                                                            al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_g_sound")))) and
                                                                            (
                                                                                al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_h_sound")))) and
                                                                                al_bool((not al_truthy(xao_str_contains_p(lean1, "theorem opt_k_sound"))))
                                                                            )
                                                                        )
                                                                    )
                                                                    if al_truthy(xao_str_contains_p(lean1, "def usedLaws : List String :=\n  []"))
                                                                    else None
                                                                )
                                                                if (cr1 is None)
                                                                else None
                                                            )
                                                            if al_num_eq(al_at(sv1, 2), 0)
                                                            else None
                                                        )
                                                        if al_num_eq(al_at(sv1, 1), 0)
                                                        else None
                                                    )
                                                    if al_num_eq(al_at(sv1, 0), 4)
                                                    else None
                                                )
                                                if al_equal(of1, tail(p_bare))
                                                else None
                                            )
                                    )(xao_emit_lean_proof_text(cr1, laws))
                            )(*(xao_optimize_program_guarded_ex(tail(p_bare), laws, 4, 250, True, empty_dir, None))))
                            else None
                        )
                        if al_truthy(head(p_trans))
                        else None
                    )
                    if al_truthy(head(p_badopt))
                    else None
                )
                if al_truthy(head(p_trav))
                else None
            )
            if al_truthy(head(p_dot))
            else None
        )
        if al_truthy(head(p_bare))
        else None
    )
    r1 = xao_st_report("n07-unresolved-imports-fail-closed", unres_ok, "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0")
    return r1

# n07 part 2: a dotted import resolves via the relative path and via repeatable --lib-dir.
# !caps: (!io !fs !try)
def xao_st_n07_dotted(laws, tmp_dir, rel_root, lib1, lib2, empty_dir, body_src):
    p_evil = xao_parse_program(("(import sub.evil)\n" + body_src))
    exp_evil = [
        [sym("import"), sym("sub.evil")],
        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0]],
        [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("fx+"), 10, 3]],
        [sym("def"), sym("h"), None, sym("->"), sym("i64"), [sym("fx-"), 5, 5]],
        [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
    ]
    res_rel_ok = (
        (
            lambda of, sv, cr:
                (
                    lambda lean_txt:
                        (
                            (
                                (
                                    (
                                        (
                                            al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_f_sound")))) and
                                            (
                                                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_g_sound")))) and
                                                al_bool((not al_truthy(xao_str_contains_p(lean_txt, "theorem opt_h_sound"))))
                                            )
                                        )
                                        if al_truthy(xao_str_contains_p(lean_txt, "theorem opt_k_sound"))
                                        else None
                                    )
                                    if al_num_eq(al_at(sv, 2), 1)
                                    else None
                                )
                                if al_num_eq(al_at(sv, 1), 1)
                                else None
                            )
                            if al_equal(of, exp_evil)
                            else None
                        )
                )(xao_emit_lean_proof_text(cr, laws))
        )(*(xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, True, rel_root, None)))
        if al_truthy(head(p_evil))
        else None
    )
    res_libdir_ok = (
        (
            (
                lambda of1, sv1, cr1:
                    (
                        al_equal(of1, exp_evil) and
                        (
                            al_bool(al_num_eq(al_at(sv1, 1), 1)) and
                            (al_bool(al_num_eq(al_at(sv1, 2), 1)) and al_bool((not (cr1 is None))))
                        )
                    )
            )(*(xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, True, empty_dir, [lib1, lib2])))
            if al_truthy((
                lambda of0, sv0, cr0:
                    (
                        al_equal(of0, tail(p_evil)) and
                        (
                            al_bool(al_num_eq(al_at(sv0, 1), 0)) and
                            (al_bool(al_num_eq(al_at(sv0, 2), 0)) and al_bool((cr0 is None)))
                        )
                    )
            )(*(xao_optimize_program_guarded_ex(tail(p_evil), laws, 4, 250, True, empty_dir, None))))
            else None
        )
        if al_truthy(head(p_evil))
        else None
    )
    r2 = xao_st_report("n07-dotted-import-rel-and-libdir", (res_libdir_ok if al_truthy(res_rel_ok) else None), "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)")
    return r2

# n07 part 3: qualified :as and selective :only import shadowing semantics.
# !caps: (!io !fs !try)
def xao_st_n07_as_only(laws, tmp_dir, rel_root, empty_dir, body_src):
    p_as_miss = xao_parse_program(("(import sub.missing :as m)\n" + body_src))
    p_as_res = xao_parse_program(("(import sub.evil :as e)\n" + "(def f ((x i64)) -> i64 (fx+ x 0))\n" + "(def g () -> i64 (e/fx+ 10 3))\n" + "(def h () -> i64 (fx- 5 5))\n"))
    p_as_sneak = xao_parse_program(("(import sub.sneaky :as s)\n" + "(def g () -> i64 (fx+ 10 3))\n" + "(def k ((y i64)) -> i64 (fx* y 1))\n"))
    p_only_plus = xao_parse_program(("(import sub.evil :only (fx+))\n" + body_src))
    p_only_empty = xao_parse_program(("(import sub.evil :only ())\n" + body_src))
    as_only_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            lambda ofe, sve, _cre:
                                                (
                                                    al_equal(ofe, [
                                                        [sym("import"), sym("sub.evil"), sym(":only"), None],
                                                        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                                        [sym("def"), sym("g"), None, sym("->"), sym("i64"), 13],
                                                        [sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                        [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                    ]) and
                                                    al_bool(al_num_eq(al_at(sve, 1), 4))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_only_empty), laws, 4, 250, None, rel_root, None)))
                                        if al_truthy((
                                            lambda ofo, svo, _cro:
                                                (
                                                    al_equal(ofo, [
                                                        [sym("import"), sym("sub.evil"), sym(":only"), [sym("fx+")]],
                                                        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 0]],
                                                        [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("fx+"), 10, 3]],
                                                        [sym("def"), sym("h"), None, sym("->"), sym("i64"), 0],
                                                        [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                    ]) and
                                                    al_bool(al_num_eq(al_at(svo, 1), 2))
                                                )
                                        )(*(xao_optimize_program_guarded_ex(tail(p_only_plus), laws, 4, 250, None, rel_root, None))))
                                        else None
                                    )
                                    if al_truthy((
                                        lambda ofs, svs, _crs:
                                            (
                                                al_equal(ofs, [
                                                    [sym("import"), sym("sub.sneaky"), sym(":as"), sym("s")],
                                                    [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("fx+"), 10, 3]],
                                                    [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                                ]) and
                                                al_bool(al_num_eq(al_at(svs, 1), 1))
                                            )
                                    )(*(xao_optimize_program_guarded_ex(tail(p_as_sneak), laws, 4, 250, None, rel_root, None))))
                                    else None
                                )
                                if al_truthy((
                                    lambda ofr, svr, _crr:
                                        (
                                            al_equal(ofr, [
                                                [sym("import"), sym("sub.evil"), sym(":as"), sym("e")],
                                                [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                                [sym("def"), sym("g"), None, sym("->"), sym("i64"), [sym("e/fx+"), 10, 3]],
                                                [sym("def"), sym("h"), None, sym("->"), sym("i64"), 0]
                                            ]) and
                                            al_bool(al_num_eq(al_at(svr, 1), 2))
                                        )
                                )(*(xao_optimize_program_guarded_ex(tail(p_as_res), laws, 4, 250, None, rel_root, None))))
                                else None
                            )
                            if al_truthy((
                                lambda ofm, svm, crm:
                                    (
                                        al_equal(ofm, tail(p_as_miss)) and
                                        (
                                            al_bool(al_num_eq(al_at(svm, 1), 0)) and
                                            (al_bool(al_num_eq(al_at(svm, 2), 0)) and al_bool((crm is None)))
                                        )
                                    )
                            )(*(xao_optimize_program_guarded_ex(tail(p_as_miss), laws, 4, 250, True, empty_dir, None))))
                            else None
                        )
                        if al_truthy(head(p_only_empty))
                        else None
                    )
                    if al_truthy(head(p_only_plus))
                    else None
                )
                if al_truthy(head(p_as_sneak))
                else None
            )
            if al_truthy(head(p_as_res))
            else None
        )
        if al_truthy(head(p_as_miss))
        else None
    )
    r3 = xao_st_report("n07-import-as-and-only-semantics", as_only_ok, "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics")
    return r3

# n07 part 4: CLI --lib-dir parsing keeps order and validates existing directories.
# !caps: (!io !fs !try)
def xao_st_n07_cli_lib_dir(laws, tmp_dir, lib1, lib2):
    cli_res = xao_parse_args_loop(["--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"], xao_default_opts())
    cli_miss = xao_parse_args_loop(["--lib-dir"], xao_default_opts())
    cli_ovf = xao_parse_args_loop(["--iters", "2305843009213693954"], xao_default_opts())
    cli_ok = (
        (
            al_equal(reverse(tail(cli_res).get("lib-dirs")), [lib1, lib2]) and
            (
                al_bool((xao_validate_lib_dirs([lib1, lib2]) is None)) and
                (
                    al_bool((not (xao_validate_lib_dirs([xao_path_join(tmp_dir, "no-such-dir")]) is None))) and
                    (
                        al_bool((head(cli_miss) is None)) and
                        (
                            al_bool((head(cli_ovf) is None)) and
                            (
                                al_equal(xao_parse_uint("000100"), 100) and
                                (
                                    al_equal(xao_parse_uint("1152921504606846975"), 1152921504606846975) and
                                    al_bool((xao_parse_uint("1152921504606846976") is None))
                                )
                            )
                        )
                    )
                )
            )
        )
        if al_truthy(head(cli_res))
        else None
    )
    r4 = xao_st_report("n07-cli-lib-dir-flag", cli_ok, "repeatable --lib-dir preserves order and validates existing directories")
    return r4

# Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
# !caps: (!io !fs !try)
def xao_st_test_t7(laws, tmp_dir):
    tp_a = map_put({}, "a", True)
    ep_e = map_put({}, "!e", True)
    lmap = xao_build_law_map(laws)
    iv_n = map_put({}, sym("n"), sym("fix"))
    r1 = xao_st_t7_values_bind(laws, tmp_dir, lmap, iv_n)
    r2 = xao_st_t7_nullable(laws, tmp_dir, tp_a)
    r3 = xao_st_t7_typed_lambda(laws, tmp_dir, ep_e, lmap, iv_n)
    r4 = xao_st_t7_effect_headers(laws, tmp_dir, tp_a, ep_e)
    r5 = xao_st_t7_future_tuple(laws, tmp_dir)
    r6 = xao_st_t7_audit_regressions(laws, tmp_dir, ep_e)
    return (
        (
            (((r6 if al_truthy(r5) else None) if al_truthy(r4) else None) if al_truthy(r3) else None)
            if al_truthy(r2)
            else None
        )
        if al_truthy(r1)
        else None
    )

# t7 part 1: (values T1 ...) types and typed bind/mv-let binders.
# !caps: (!io !fs !try)
def xao_st_t7_values_bind(laws, tmp_dir, lmap, iv_n):
    val_types_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                al_bool((xao_valid_typed_binders_p([[sym("a"), sym("!vec")], sym("b")]) is None)) and
                                                (
                                                    al_bool((xao_valid_typed_binders_p([[sym("a"), [sym("!vec"), sym("i64")]], sym("b")]) is None)) and
                                                    (
                                                        al_bool((xao_valid_typed_binders_p([[sym("a"), sym("!map")]]) is None)) and
                                                        (
                                                            al_bool((xao_valid_typed_binders_p([[sym("a"), [sym("!map"), sym("str"), sym("i64")]]]) is None)) and
                                                            (
                                                                al_bool((xao_valid_typed_binders_p([[sym("a"), sym("!i64-vec")]]) is None)) and
                                                                (
                                                                    al_bool((xao_valid_typed_binders_p([[sym("a"), [sym("?"), sym("!vec")]]]) is None)) and
                                                                    al_bool((xao_valid_typed_binders_p([[sym("a"), sym("i64"), [sym(">"), sym("a"), 0]]]) is None))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                            if al_truthy(xao_valid_typed_binders_p([sym("a"), [sym("b"), sym("i64")], [sym("c"), [sym("?"), sym("str")]]]))
                                            else None
                                        )
                                        if (xao_user_struct_ret_p([sym("values"), sym("i64"), sym("str")]) is None)
                                        else None
                                    )
                                    if al_equal(xao_split_ret_refinement_with([sym("values"), [sym("list"), sym("i64")]], None), cons([sym("values"), [sym("list"), sym("i64")]], None))
                                    else None
                                )
                                if (xao_type_expr_p_with([sym("values"), sym("i64"), [sym("!vec"), sym("i64")]], None, True) is None)
                                else None
                            )
                            if (xao_type_expr_p_with([sym("values"), sym("!vec")], None, True) is None)
                            else None
                        )
                        if (xao_type_expr_p_with([sym("values")], None, True) is None)
                        else None
                    )
                    if (xao_type_expr_p_with(sym("values"), None, True) is None)
                    else None
                )
                if al_truthy(xao_type_expr_p_with(
                    [sym("values"), [sym("?"), sym("i64")], [sym("tuple"), sym("i64"), sym("str")]],
                    None,
                    None
                ))
                else None
            )
            if al_truthy(xao_type_expr_p_with([sym("values"), sym("i64"), sym("str")], None, None))
            else None
        )
        if al_truthy(xao_type_expr_p_with([sym("values"), sym("i64")], None, None))
        else None
    )
    bind_src = ("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n" + "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n" + "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n" + "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n" + "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n" + "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n")
    bind_exp = [
        [
            sym("def"),
            sym("b1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("values"), sym("i64"), sym("str")],
            [sym("values"), sym("n"), "ok"]
        ],
        [
            sym("def"),
            sym("b2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("a"), sym("i64")], sym("b"), [sym("c"), [sym("?"), sym("str")]]],
                [sym("values"), sym("n"), 2, None],
                sym("n")
            ]
        ],
        [
            sym("def"),
            sym("b3"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("mv-let"),
                [[sym("a"), sym("i64")], [sym("b"), sym("str")]],
                [sym("values"), sym("n"), "s"],
                sym("n")
            ]
        ],
        [
            sym("def"),
            sym("b4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("n"), sym("i64")], [sym("b"), sym("str")]],
                [sym("values"), "bad", "s"],
                [sym("fx+"), sym("n"), 0]
            ]
        ],
        [
            sym("def"),
            sym("b5"),
            None,
            [sym("bind"), [[sym("fx+"), sym("i64")], sym("b")], [sym("values"), 1, 2], [sym("fx+"), 1, 2]]
        ],
        [
            sym("def"),
            sym("b6"),
            [[sym("n"), sym("i64")], [sym("v"), sym("vec")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("a"), sym("!vec")], [sym("b"), sym("i64")]],
                [sym("values"), sym("v"), [sym("fx+"), sym("n"), 0]],
                [sym("fx+"), sym("n"), 0]
            ]
        ]
    ]
    bind_prog_ok = xao_st_check_prog("t7-typed-bind-prog", bind_src, bind_exp, laws)
    bind_ver_ok = (
        (
            (
                al_bool((xao_verify_one_step_ctx(
                    [
                        sym("bind"),
                        [[sym("a"), sym("!vec")], sym("b")],
                        [sym("values"), sym("v"), 1],
                        [sym("fx+"), sym("n"), 0]
                    ],
                    [sym("bind"), [[sym("a"), sym("!vec")], sym("b")], [sym("values"), sym("v"), 1], sym("n")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    {},
                    iv_n
                ) is None)) and
                al_bool((xao_verify_one_step_ctx(
                    [sym("bind"), [[sym("a"), [sym("fx+"), sym("n"), 0]], sym("b")], [sym("values"), 1, 2], sym("a")],
                    [sym("bind"), [[sym("a"), sym("n")], sym("b")], [sym("values"), 1, 2], sym("a")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    {},
                    iv_n
                ) is None))
            )
            if al_truthy(xao_verify_one_step_ctx(
                [
                    sym("mv-let"),
                    [[sym("a"), sym("i64")], sym("b")],
                    [sym("values"), 1, 2],
                    [sym("fx+"), sym("n"), 0]
                ],
                [sym("mv-let"), [[sym("a"), sym("i64")], sym("b")], [sym("values"), 1, 2], sym("n")],
                sym("fxadd-zero-r"),
                sym("fwd"),
                lmap,
                None,
                {},
                iv_n
            ))
            else None
        )
        if al_truthy(xao_verify_one_step_ctx(
            [
                sym("bind"),
                [[sym("a"), sym("i64")], sym("b")],
                [sym("values"), [sym("fx+"), sym("n"), 0], 1],
                [sym("fx+"), sym("n"), 0]
            ],
            [
                sym("bind"),
                [[sym("a"), sym("i64")], sym("b")],
                [sym("values"), sym("n"), 1],
                [sym("fx+"), sym("n"), 0]
            ],
            sym("fxadd-zero-r"),
            sym("fwd"),
            lmap,
            None,
            {},
            iv_n
        ))
        else None
    )
    r1 = xao_st_report("t7-values-and-typed-bind", ((bind_ver_ok if al_truthy(bind_prog_ok) else None) if al_truthy(val_types_ok) else None), (
        "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected"
        if (al_truthy(val_types_ok) and al_truthy(bind_prog_ok) and al_truthy(bind_ver_ok))
        else ("val=" + str(val_types_ok) + " prog=" + str(bind_prog_ok) + " ver=" + str(bind_ver_ok))
    ))
    return r1

# t7 part 2: (? T) nullable types.
# !caps: (!io !fs !try)
def xao_st_t7_nullable(laws, tmp_dir, tp_a):
    opt_types_ok = (
        (
            (
                (
                    (
                        (
                            al_bool((xao_type_expr_p_with(sym("?"), None, True) is None)) and
                            (
                                al_bool((xao_type_expr_p_with([sym("?")], None, True) is None)) and
                                (
                                    al_bool((xao_type_expr_p_with([sym("?"), sym("i64"), sym("str")], None, True) is None)) and
                                    (
                                        al_bool((xao_type_expr_p_with([sym("?"), sym("!vec")], None, True) is None)) and
                                        (
                                            al_bool((xao_type_expr_p_with([sym("?"), [sym("!vec"), sym("i64")]], None, True) is None)) and
                                            (
                                                al_bool((xao_type_expr_p_with([sym("?"), [sym("?"), sym("!vec")]], None, True) is None)) and
                                                (
                                                    al_equal(xao_split_ret_refinement_with([sym("?"), [sym("list"), sym("i64")]], None), cons([sym("?"), [sym("list"), sym("i64")]], None)) and
                                                    (
                                                        al_equal(xao_split_ret_refinement_with([sym("?"), [sym("?"), sym("i64")]], None), cons([sym("?"), [sym("?"), sym("i64")]], None)) and
                                                        (
                                                            al_equal(xao_split_ret_refinement_with(
                                                                [[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
                                                                None
                                                            ), cons([sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) and
                                                            (
                                                                al_equal(xao_split_ret_refinement_with([sym("option"), [sym("?"), sym("i64")]], None), cons([sym("option"), [sym("?"), sym("i64")]], None)) and
                                                                (
                                                                    al_bool((xao_user_struct_ret_p([sym("?"), sym("i64")]) is None)) and
                                                                    al_bool((xao_user_struct_ret_p([[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) is None))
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
                        if al_truthy(xao_type_expr_p_with([sym("?"), sym("a")], tp_a, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with([sym("?"), [sym("?"), sym("i64")]], None, None))
                    else None
                )
                if al_truthy(xao_type_expr_p_with([sym("?"), [sym("list"), sym("i64")]], None, None))
                else None
            )
            if al_truthy(xao_type_expr_p_with([sym("?"), sym("i64")], None, None))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("?"))
        else None
    )
    opt_src = ("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n" + "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n" + "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n" + "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n")
    opt_exp = [
        [
            sym("def"),
            sym("q1"),
            [[sym("x"), [sym("?"), sym("i64")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("?"), sym("i64")],
            [sym("if"), [sym("null"), sym("x")], None, sym("n")]
        ],
        [
            sym("def"),
            sym("q2"),
            [[sym("x"), [sym("?"), sym("i64")]]],
            sym("->"),
            [sym("?"), sym("i64")],
            [sym("fx+"), sym("x"), 0]
        ],
        [
            sym("def"),
            sym("q3"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [[sym("?"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
            sym("n")
        ],
        [
            sym("def"),
            sym("q4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("?"), [sym("?"), sym("i64")]],
            sym("n")
        ]
    ]
    opt_prog_ok = xao_st_check_prog("t7-nullable-prog", opt_src, opt_exp, laws)
    r2 = xao_st_report("t7-nullable-type", (opt_prog_ok if al_truthy(opt_types_ok) else None), "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected")
    return r2

# t7 part 3: optionally typed lambda params and return annotations.
# !caps: (!io !fs !try)
def xao_st_t7_typed_lambda(laws, tmp_dir, ep_e, lmap, iv_n):
    lam_val_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    al_bool((xao_pure_expr_p([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")]) is None)) and
                                                                    (
                                                                        al_bool((xao_pure_expr_p([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")]) is None)) and
                                                                        (
                                                                            al_bool((xao_total_expr_p([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")], {}, {}) is None)) and
                                                                            al_bool((xao_total_expr_p([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")], {}, {}) is None))
                                                                        )
                                                                    )
                                                                )
                                                                if al_truthy(xao_pure_expr_p(
                                                                    [
                                                                        sym("lambda"),
                                                                        [[sym("x"), sym("i64")], sym("y")],
                                                                        sym("->"),
                                                                        sym("i64"),
                                                                        [sym("+"), sym("x"), sym("y")]
                                                                    ]
                                                                ))
                                                                else None
                                                            )
                                                            if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("tuple")], sym("x")]) is None)
                                                            else None
                                                        )
                                                        if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("?"), sym("x")]) is None)
                                                        else None
                                                    )
                                                    if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("i64")]) is None)
                                                    else None
                                                )
                                                if (xao_valid_lambda_form_p([sym("lambda"), [sym("x")], sym("->"), sym("!i64-vec"), sym("x")]) is None)
                                                else None
                                            )
                                            if (xao_valid_lambda_form_p([sym("lambda"), [sym("x")], sym("->"), [sym("!vec"), sym("i64")], sym("x")]) is None)
                                            else None
                                        )
                                        if (xao_valid_lambda_form_p([sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("x")]) is None)
                                        else None
                                    )
                                    if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("!i64-vec")]], sym("x")]) is None)
                                    else None
                                )
                                if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), [sym("!vec"), sym("i64")]]], sym("x")]) is None)
                                else None
                            )
                            if (xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("!vec")]], sym("x")]) is None)
                            else None
                        )
                        if al_truthy(xao_valid_lambda_form_with_p(
                            [
                                sym("lambda"),
                                [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                                sym("->"),
                                sym("i64"),
                                [sym("funcall"), sym("f"), 1]
                            ],
                            ep_e
                        ))
                        else None
                    )
                    if (xao_valid_lambda_form_p(
                        [
                            sym("lambda"),
                            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                            sym("->"),
                            sym("i64"),
                            [sym("funcall"), sym("f"), 1]
                        ]
                    ) is None)
                    else None
                )
                if al_truthy(xao_valid_lambda_form_p([sym("lambda"), None, sym("->"), [sym("?"), sym("i64")], None]))
                else None
            )
            if al_truthy(xao_valid_lambda_form_p(
                [
                    sym("lambda"),
                    [[sym("x"), sym("i64")], sym("y")],
                    sym("->"),
                    sym("i64"),
                    [sym("+"), sym("x"), sym("y")]
                ]
            ))
            else None
        )
        if al_truthy(xao_valid_lambda_form_p([sym("lambda"), [[sym("x"), sym("i64")], sym("y")], [sym("+"), sym("x"), sym("y")]]))
        else None
    )
    lam_src = ("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n" + "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n" + "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n" + "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n" + "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n" + "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n")
    lam_exp = [
        [
            sym("def"),
            sym("l1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64"), sym("any")], sym("i64")],
            [sym("lambda"), [[sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")]
        ],
        [
            sym("def"),
            sym("l2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64")], [sym("tuple"), sym("i64"), sym("str")]],
            [
                sym("lambda"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                [sym("tuple"), sym("i64"), sym("str")],
                [sym("vec"), sym("n"), "a"]
            ]
        ],
        [
            sym("def"),
            sym("l3"),
            [[sym("x"), sym("i64")]],
            [
                sym("lambda"),
                [[sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                [sym("fx+"), sym("x"), 0]
            ]
        ],
        [
            sym("def"),
            sym("l4"),
            None,
            [sym("lambda"), [[sym("fx+"), sym("i64")], sym("y")], sym("->"), sym("i64"), [sym("fx+"), 1, 2]]
        ],
        [
            sym("def"),
            sym("l5"),
            [[sym("n"), sym("i64")]],
            [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0]]
        ],
        [
            sym("def"),
            sym("l6"),
            [[sym("n"), sym("i64")]],
            [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), [sym("fx+"), sym("n"), 0]]
        ]
    ]
    lam_prog_ok = xao_st_check_prog("t7-typed-lambda-prog", lam_src, lam_exp, laws)
    lam_ver_ok = (
        (
            al_bool((xao_verify_one_step_ctx(
                [
                    sym("lambda"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("tuple"), [sym("fx+"), sym("n"), 0], sym("str")],
                    sym("x")
                ],
                [sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), [sym("tuple"), sym("n"), sym("str")], sym("x")],
                sym("fxadd-zero-r"),
                sym("fwd"),
                lmap,
                None,
                {},
                iv_n
            ) is None)) and
            (
                al_bool((xao_verify_one_step_ctx(
                    [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), [sym("fx+"), sym("n"), 0]],
                    [sym("lambda"), [[sym("x"), sym("!vec")]], sym("->"), sym("i64"), sym("n")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    {},
                    iv_n
                ) is None)) and
                (
                    al_bool((xao_verify_one_step_ctx(
                        [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), [sym("fx+"), sym("n"), 0]],
                        [sym("lambda"), [sym("x")], sym("->"), sym("!vec"), sym("n")],
                        sym("fxadd-zero-r"),
                        sym("fwd"),
                        lmap,
                        None,
                        {},
                        iv_n
                    ) is None)) and
                    (
                        al_bool((not (head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))")) is None))) and
                        al_bool((head(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->>)))")) is None))
                    )
                )
            )
        )
        if al_truthy(xao_verify_one_step_ctx(
            [
                sym("lambda"),
                [[sym("x"), sym("i64")], sym("y")],
                sym("->"),
                sym("i64"),
                [sym("fx+"), sym("n"), 0]
            ],
            [sym("lambda"), [[sym("x"), sym("i64")], sym("y")], sym("->"), sym("i64"), sym("n")],
            sym("fxadd-zero-r"),
            sym("fwd"),
            lmap,
            None,
            {},
            iv_n
        ))
        else None
    )
    r3 = xao_st_report("t7-typed-lambda", ((lam_ver_ok if al_truthy(lam_prog_ok) else None) if al_truthy(lam_val_ok) else None), "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected")
    return r3

# t7 part 4: 3-arg (fn (A ...) R eff) types and effect-polymorphic (def (name a !e) ...) headers.
# !caps: (!io !fs !try)
def xao_st_t7_effect_headers(laws, tmp_dir, tp_a, ep_e):
    eff_hdr_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    (
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                (
                                                                                                                                                                    (
                                                                                                                                                                        (
                                                                                                                                                                            (
                                                                                                                                                                                (
                                                                                                                                                                                    (
                                                                                                                                                                                        (
                                                                                                                                                                                            (
                                                                                                                                                                                                (
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_bool((xao_valid_cap_spec_with_p(sym("!e"), None) is None)) and
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(xao_split_ret_refinement_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], None, ep_e), cons([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], None)) and
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                                    [[sym("fn"), [sym("i64")], sym("i64"), sym("!e")], [sym("not"), [sym("null"), sym("result")]]],
                                                                                                                                                                                                                    None,
                                                                                                                                                                                                                    ep_e
                                                                                                                                                                                                                ), cons([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], [sym("not"), [sym("null"), sym("result")]])) and
                                                                                                                                                                                                                al_equal(xao_split_ret_refinement_with_eff(
                                                                                                                                                                                                                    [sym("option"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]],
                                                                                                                                                                                                                    None,
                                                                                                                                                                                                                    ep_e
                                                                                                                                                                                                                ), cons([sym("option"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], None))
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(xao_valid_cap_spec_with_p([sym("!io"), sym("!e")], ep_e))
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(xao_valid_cap_spec_with_p(sym("!e"), ep_e))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("foo")], None, ep_e, True) is None)
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!vec")], None, ep_e, True) is None)
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if (xao_type_expr_p_with_eff(
                                                                                                                                                                                        [sym("fn"), [sym("i64")], sym("i64"), [sym("!pure"), sym("!io")]],
                                                                                                                                                                                        None,
                                                                                                                                                                                        ep_e,
                                                                                                                                                                                        True
                                                                                                                                                                                    ) is None)
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if (xao_type_expr_p_with_eff(
                                                                                                                                                                                    [sym("fn"), [sym("i64")], sym("i64"), [sym("!io"), sym("!e")]],
                                                                                                                                                                                    None,
                                                                                                                                                                                    None,
                                                                                                                                                                                    True
                                                                                                                                                                                ) is None)
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if (xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!e")], None, None, True) is None)
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xao_type_expr_p_with_eff(
                                                                                                                                                                            [sym("fn"), [sym("a")], sym("a"), [sym("!io"), sym("!e")]],
                                                                                                                                                                            tp_a,
                                                                                                                                                                            ep_e,
                                                                                                                                                                            None
                                                                                                                                                                        ))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("a")], sym("a"), sym("!e")], tp_a, ep_e, None))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xao_type_expr_p_with_eff(
                                                                                                                                                                    [sym("fn"), [sym("i64")], sym("i64"), [sym("!io"), sym("!fs-ro")]],
                                                                                                                                                                    None,
                                                                                                                                                                    None,
                                                                                                                                                                    None
                                                                                                                                                                ))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!io")], None, None, None))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), sym("!pure")], None, None, None))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xao_type_expr_p_with_eff([sym("fn"), [sym("i64")], sym("i64"), None], None, None, None))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if (xao_type_hdr_valid_p([sym("box")]) is None)
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if (xao_type_hdr_valid_p([sym("box"), sym("a"), sym("a")]) is None)
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (xao_type_hdr_valid_p([sym("box"), sym("!vec")]) is None)
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if (xao_type_hdr_valid_p([sym("box"), sym("!io")]) is None)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xao_type_hdr_valid_p([sym("box"), sym("a"), sym("!e")]))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xao_type_hdr_valid_p([sym("box"), sym("!e")]))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xao_type_hdr_valid_p([sym("box"), sym("a")]))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xao_type_hdr_valid_p(sym("box")))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if (xao_fn_hdr_valid_p([sym("f"), sym("!")]) is None)
                                                                                                                else None
                                                                                                            )
                                                                                                            if (xao_fn_hdr_valid_p([sym("f"), sym("!vec")]) is None)
                                                                                                            else None
                                                                                                        )
                                                                                                        if (xao_fn_hdr_valid_p([sym("f"), sym("!pure")]) is None)
                                                                                                        else None
                                                                                                    )
                                                                                                    if (xao_fn_hdr_valid_p([sym("f"), sym("!io")]) is None)
                                                                                                    else None
                                                                                                )
                                                                                                if (xao_fn_hdr_valid_p([sym("f"), sym("!e"), sym("!e")]) is None)
                                                                                                else None
                                                                                            )
                                                                                            if (xao_fn_hdr_valid_p([sym("f"), sym("!e"), sym("!e")]) is None)
                                                                                            else None
                                                                                        )
                                                                                        if (xao_fn_hdr_valid_p([sym("f"), sym("a"), sym("a")]) is None)
                                                                                        else None
                                                                                    )
                                                                                    if (xao_fn_hdr_valid_p([sym("f"), sym("a"), sym("a")]) is None)
                                                                                    else None
                                                                                )
                                                                                if al_equal(xao_fn_hdr_eparams([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]), [sym("!e1"), sym("!e2")])
                                                                                else None
                                                                            )
                                                                            if al_equal(xao_fn_hdr_tparams([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]), [sym("a"), sym("b")])
                                                                            else None
                                                                        )
                                                                        if al_truthy(xao_fn_hdr_valid_p([sym("f"), sym("a"), sym("b"), sym("!e1"), sym("!e2")]))
                                                                        else None
                                                                    )
                                                                    if al_equal(xao_fn_hdr_eparams([sym("f"), sym("!e")]), [sym("!e")])
                                                                    else None
                                                                )
                                                                if (xao_fn_hdr_tparams([sym("f"), sym("!e")]) is None)
                                                                else None
                                                            )
                                                            if al_equal(xao_fn_hdr_name([sym("f"), sym("!e")]), sym("f"))
                                                            else None
                                                        )
                                                        if al_truthy(xao_fn_hdr_valid_p([sym("f"), sym("!e")]))
                                                        else None
                                                    )
                                                    if (xao_eparam_sym_p(sym("e")) is None)
                                                    else None
                                                )
                                                if (xao_eparam_sym_p(sym("!u8-vec")) is None)
                                                else None
                                            )
                                            if (xao_eparam_sym_p(sym("!i64-vec")) is None)
                                            else None
                                        )
                                        if (xao_eparam_sym_p(sym("!map")) is None)
                                        else None
                                    )
                                    if (xao_eparam_sym_p(sym("!vec")) is None)
                                    else None
                                )
                                if (xao_eparam_sym_p(sym("!dyn")) is None)
                                else None
                            )
                            if (xao_eparam_sym_p(sym("!pure")) is None)
                            else None
                        )
                        if (xao_eparam_sym_p(sym("!fs-ro")) is None)
                        else None
                    )
                    if (xao_eparam_sym_p(sym("!io")) is None)
                    else None
                )
                if (xao_eparam_sym_p(sym("!")) is None)
                else None
            )
            if al_truthy(xao_eparam_sym_p(sym("!eff1")))
            else None
        )
        if al_truthy(xao_eparam_sym_p(sym("!e")))
        else None
    )
    eff_src = ("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n" + "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n" + "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n" + "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n" + "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n")
    eff_exp = [
        [
            sym("def"),
            [sym("apply1"), sym("!e")],
            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            [sym("funcall"), sym("f"), sym("n")]
        ],
        [
            sym("def-"),
            [sym("apply2"), sym("a"), sym("!e")],
            [
                [sym("f"), [sym("fn"), [sym("a")], sym("a"), sym("!e")]],
                [sym("x"), sym("a")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            sym("a"),
            [sym("!io"), sym("!e")],
            [sym("print"), [sym("fx+"), sym("n"), 0]],
            [sym("funcall"), sym("f"), sym("x")]
        ],
        [
            sym("defun"),
            [sym("make-fn"), sym("!e")],
            [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [sym("i64")], sym("i64"), sym("!e")],
            [
                sym("lambda"),
                [[sym("x"), sym("i64")]],
                sym("->"),
                sym("i64"),
                [sym("funcall"), sym("f"), sym("n")]
            ]
        ],
        [
            sym("def"),
            [sym("bad-cap"), sym("!io")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ],
        [
            sym("def"),
            [sym("bad-dup"), sym("!e"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fx+"), sym("n"), 0]
        ]
    ]
    eff_prog_ok = xao_st_check_prog("t7-effect-poly-prog", eff_src, eff_exp, laws)
    eff_imp_forms = tail(xao_parse_program("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n"))
    eff_imp_map = xao_find_impure_defuns(eff_imp_forms)
    eff_cert_p = xao_parse_program("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))")
    eff_extra_ok = (
        (
            (
                (
                    (
                        al_bool((not (head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))")) is None))) and
                        al_bool((head(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->>))")) is None))
                    )
                    if al_truthy((
                        lambda of, _sv, cr:
                            (
                                xao_str_contains_p(xao_emit_lean_proof_text(cr, laws), "theorem opt_poly_lean_sound")
                                if al_equal(of, [
                                    [
                                        sym("def"),
                                        [sym("poly-lean"), sym("!e")],
                                        [[sym("n"), sym("i64")]],
                                        sym("->"),
                                        sym("i64"),
                                        sym("!e"),
                                        sym("n")
                                    ]
                                ])
                                else None
                            )
                    )(*(xao_optimize_program_cert_ex(tail(eff_cert_p), laws, 4, 250, True))))
                    else None
                )
                if al_truthy(head(eff_cert_p))
                else None
            )
            if (not (sym("pure-a") in eff_imp_map))
            else None
        )
        if (sym("poly-e") in eff_imp_map)
        else None
    )
    r4 = xao_st_report("t7-effect-fn-and-poly-headers", ((eff_extra_ok if al_truthy(eff_prog_ok) else None) if al_truthy(eff_hdr_ok) else None), "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and type-header !e validation verified")
    return r4

# t7 part 5: future / (future T) and (tuple T1 ...) types.
# !caps: (!io !fs !try)
def xao_st_t7_future_tuple(laws, tmp_dir):
    ft_types_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            al_bool((xao_type_expr_p_with(sym("tuple"), None, True) is None)) and
                                                            (
                                                                al_bool((xao_type_expr_p_with([sym("tuple")], None, True) is None)) and
                                                                (
                                                                    al_bool((xao_type_expr_p_with([sym("tuple"), sym("!vec")], None, True) is None)) and
                                                                    (
                                                                        al_bool((xao_type_expr_p_with([sym("tuple"), sym("i64"), [sym("!vec"), sym("i64")]], None, True) is None)) and
                                                                        (
                                                                            al_equal(xao_split_ret_refinement_with([sym("future"), [sym("list"), sym("i64")]], None), cons([sym("future"), [sym("list"), sym("i64")]], None)) and
                                                                            (
                                                                                al_equal(xao_split_ret_refinement_with([sym("future"), [sym("not"), [sym("null"), sym("result")]]], None), cons(sym("future"), [sym("not"), [sym("null"), sym("result")]])) and
                                                                                (
                                                                                    al_equal(xao_split_ret_refinement_with(
                                                                                        [[sym("future"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
                                                                                        None
                                                                                    ), cons([sym("future"), sym("i64")], [sym("not"), [sym("null"), sym("result")]])) and
                                                                                    (
                                                                                        al_equal(xao_split_ret_refinement_with([sym("tuple"), [sym("list"), sym("i64")]], None), cons([sym("tuple"), [sym("list"), sym("i64")]], None)) and
                                                                                        (
                                                                                            al_equal(xao_split_ret_refinement_with(
                                                                                                [[sym("tuple"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]]],
                                                                                                None
                                                                                            ), cons([sym("tuple"), sym("i64"), sym("str")], [sym("not"), [sym("null"), sym("result")]])) and
                                                                                            (
                                                                                                al_bool((xao_user_struct_ret_p(sym("future")) is None)) and
                                                                                                (
                                                                                                    al_bool((xao_user_struct_ret_p([sym("future"), sym("i64")]) is None)) and
                                                                                                    (
                                                                                                        al_bool((xao_user_struct_ret_p([sym("tuple"), sym("i64"), sym("str")]) is None)) and
                                                                                                        (
                                                                                                            al_bool((xao_pure_expr_p([sym("future"), [sym("+"), 1, 2]]) is None)) and
                                                                                                            (
                                                                                                                al_bool((xao_pure_expr_p([sym("spawn-future"), [sym("+"), 1, 2]]) is None)) and
                                                                                                                al_bool((xao_pure_expr_p([sym("force"), sym("f")]) is None))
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
                                                        if al_truthy(xao_type_expr_p_with(
                                                            [sym("tuple"), [sym("?"), sym("i64")], [sym("future"), sym("str")]],
                                                            None,
                                                            None
                                                        ))
                                                        else None
                                                    )
                                                    if al_truthy(xao_type_expr_p_with([sym("tuple"), sym("i64"), sym("str"), sym("bool")], None, None))
                                                    else None
                                                )
                                                if al_truthy(xao_type_expr_p_with([sym("tuple"), sym("i64")], None, None))
                                                else None
                                            )
                                            if (xao_type_expr_p_with([sym("future"), [sym("!vec"), sym("i64")]], None, True) is None)
                                            else None
                                        )
                                        if (xao_type_expr_p_with([sym("future"), sym("!vec")], None, True) is None)
                                        else None
                                    )
                                    if (xao_type_expr_p_with([sym("future"), sym("i64"), sym("str")], None, True) is None)
                                    else None
                                )
                                if (xao_type_expr_p_with([sym("future")], None, True) is None)
                                else None
                            )
                            if al_truthy(xao_type_expr_p_with([sym("future"), [sym("list"), sym("i64")]], None, None))
                            else None
                        )
                        if al_truthy(xao_type_expr_p_with([sym("future"), sym("i64")], None, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with(sym("future"), None, None))
                    else None
                )
                if al_truthy(xao_known_field_type_p(sym("future")))
                else None
            )
            if al_truthy(xao_builtin_type_ctor_p("tuple"))
            else None
        )
        if al_truthy(xao_builtin_type_ctor_p("future"))
        else None
    )
    ft_src = ("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n" + "(def f2 ((n i64)) -> future (future (fx* n 1)))\n" + "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n" + "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n")
    ft_exp = [
        [
            sym("def"),
            sym("f1"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("future"), sym("i64")],
            [sym("future"), sym("n")]
        ],
        [
            sym("def"),
            sym("f2"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("future"),
            [sym("future"), sym("n")]
        ],
        [
            sym("def"),
            sym("f3"),
            [[sym("n"), sym("i64")], [sym("t1"), [sym("tuple"), sym("i64"), sym("str")]]],
            sym("->"),
            [sym("tuple"), sym("i64"), sym("str")],
            [sym("vec"), sym("n"), "x"]
        ],
        [
            sym("def"),
            sym("f4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            [[sym("tuple"), sym("i64"), sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
            [sym("vec"), sym("n"), sym("n")]
        ]
    ]
    ft_prog_ok = xao_st_check_prog("t7-future-tuple-prog", ft_src, ft_exp, laws)
    r5 = xao_st_report("t7-future-and-tuple-types", (ft_prog_ok if al_truthy(ft_types_ok) else None), "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized")
    return r5

# t7 part 6: audit regressions H-1 (empty symbol headers), M-1 (undeclared !e fails closed) and L-1
# ((struct !vec/!e/||)).
# !caps: (!io !fs !try)
def xao_st_t7_audit_regressions(laws, tmp_dir, ep_e):
    empty_sym = string_to_symbol("")
    h1_ok = (
        (
            (
                (
                    (
                        (
                            (
                                lambda p_emp:
                                    (
                                        (
                                            lambda of, _sv, _cr:
                                                al_equal(of, tail(p_emp))
                                        )(*(xao_optimize_program_guarded(tail(p_emp), laws, 4, 250, None, tmp_dir)))
                                        if al_truthy(head(p_emp))
                                        else None
                                    )
                            )(xao_parse_program("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n"))
                            if (xao_type_hdr_valid_p([empty_sym, sym("a")]) is None)
                            else None
                        )
                        if (xao_type_hdr_valid_p([sym("box"), empty_sym]) is None)
                        else None
                    )
                    if (xao_type_hdr_valid_p(empty_sym) is None)
                    else None
                )
                if (xao_fn_hdr_valid_p([empty_sym, sym("a")]) is None)
                else None
            )
            if (xao_fn_hdr_valid_p(empty_sym) is None)
            else None
        )
        if (xao_fn_hdr_valid_p([sym("f"), empty_sym]) is None)
        else None
    )
    m1_src = ("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n" + "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n" + "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n" + "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" + "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" + "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n" + "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n")
    m1_exp = [
        [
            sym("def"),
            sym("f1"),
            None,
            [
                sym("car"),
                [
                    sym("cons"),
                    42,
                    [
                        sym("lambda"),
                        [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                        sym("->"),
                        sym("i64"),
                        1
                    ]
                ]
            ]
        ],
        [
            sym("def"),
            sym("f2"),
            None,
            [
                sym("car"),
                [
                    sym("cons"),
                    42,
                    [
                        sym("lambda"),
                        [[sym("x"), sym("i64")]],
                        sym("->"),
                        [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")],
                        sym("x")
                    ]
                ]
            ]
        ],
        [
            sym("def"),
            sym("f3"),
            None,
            [
                sym("if"),
                [
                    sym("lambda"),
                    [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                    sym("->"),
                    sym("i64"),
                    1
                ],
                42,
                42
            ]
        ],
        [
            sym("def"),
            sym("f4"),
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [
                sym("bind"),
                [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                [sym("values"), 1],
                [sym("fx+"), sym("n"), 0]
            ]
        ],
        [
            sym("def"),
            [sym("f5"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            [
                sym("bind"),
                [[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]],
                [sym("values"), 1],
                [sym("fx+"), sym("n"), 0]
            ]
        ],
        [
            sym("def"),
            [sym("g-poly"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            sym("i64"),
            sym("!e"),
            [
                sym("bind"),
                [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                [
                    sym("values"),
                    [sym("lambda"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("+"), sym("x"), 1]]
                ],
                sym("n")
            ]
        ],
        [
            sym("def"),
            [sym("h-poly"), sym("!e")],
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("fn"), [[sym("fn"), [sym("i64")], sym("i64"), sym("!e")]], sym("i64"), sym("!e")],
            [
                sym("lambda"),
                [[sym("f"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]],
                sym("->"),
                sym("i64"),
                [sym("funcall"), sym("f"), sym("n")]
            ]
        ]
    ]
    m1_ok = (
        (
            (
                (
                    xao_st_check_prog("t7-m1-undeclared-eff-prog", m1_src, m1_exp, laws)
                    if al_truthy(xao_valid_lambda_form_with_p(
                        [
                            sym("lambda"),
                            [[sym("x"), sym("i64")]],
                            sym("->"),
                            [sym("fn"), [sym("i64")], sym("i64"), sym("!e")],
                            sym("x")
                        ],
                        ep_e
                    ))
                    else None
                )
                if (xao_valid_lambda_form_p(
                    [
                        sym("lambda"),
                        [[sym("x"), sym("i64")]],
                        sym("->"),
                        [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")],
                        sym("x")
                    ]
                ) is None)
                else None
            )
            if al_truthy(xao_valid_typed_binders_with_p([[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!e")]]], ep_e))
            else None
        )
        if (xao_valid_typed_binders_p([[sym("g"), [sym("fn"), [sym("i64")], sym("i64"), sym("!undeclared")]]]) is None)
        else None
    )
    l1_ok = (
        (
            al_bool((xao_type_expr_p_with([sym("struct"), sym("!vec")], None, True) is None)) and
            (
                al_bool((xao_type_expr_p_with([sym("struct"), sym("!e")], None, True) is None)) and
                (
                    al_bool((xao_type_expr_p_with_eff([sym("struct"), sym("!e")], None, ep_e, True) is None)) and
                    al_bool((xao_type_expr_p_with([sym("struct"), empty_sym], None, True) is None))
                )
            )
        )
        if al_truthy(xao_type_expr_p_with([sym("struct"), sym("foo")], None, None))
        else None
    )
    r6 = xao_st_report("t7-audit-regressions-h1-m1-l1", ((l1_ok if al_truthy(m1_ok) else None) if al_truthy(h1_ok) else None), (
        "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified"
        if (al_truthy(h1_ok) and al_truthy(m1_ok) and al_truthy(l1_ok))
        else ("h1=" + str(h1_ok) + " m1=" + str(m1_ok) + " l1=" + str(l1_ok))
    ))
    return r6

# Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
# rewritten == verified == rcnt.
# !caps: (!io !fs-ro !try)
def xao_st_check_guarded(name, src, expected_forms, rcnt: int, dir, laws):
    pres = xao_parse_program(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, sv, _cr = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir)
        return xao_st_report(name, (
            al_equal(oforms, expected_forms) and
            (al_bool(al_num_eq(al_at(sv, 1), rcnt)) and al_bool(al_num_eq(al_at(sv, 2), rcnt)))
        ), (format_program(xao_fl_dec(oforms)) + " rewritten=" + str(al_at(sv, 1)) + " verified=" + str(al_at(sv, 2))))

# Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
# rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
# !caps: (!io !fs-ro !try)
def xao_st_kept_guarded(name, src, dir, laws):
    pres = xao_parse_program(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        of1, sv1, _c1 = xao_optimize_program_guarded(tail(pres), laws, 4, 250, None, dir)
        of2, sv2, cr2 = xao_optimize_program_guarded(tail(pres), laws, 4, 250, True, dir)
        return xao_st_report(name, (
            al_equal(of1, tail(pres)) and
            (
                al_equal(of2, tail(pres)) and
                (
                    al_bool(al_num_eq(al_at(sv1, 1), 0)) and
                    (
                        al_bool(al_num_eq(al_at(sv1, 2), 0)) and
                        (al_bool(al_num_eq(al_at(sv2, 1), 0)) and al_bool((cr2 is None)))
                    )
                )
            )
        ), (format_program(xao_fl_dec(of1)) + " rewritten=" + str(al_at(sv1, 1))))

# Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
# def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
# !caps: (!io !fs-ro !try)
def xao_st_test_syntax_slots(laws, tmp_dir):
    return xao_all_pass(
        xao_st_kept_guarded_list([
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
        xao_st_check_guarded("opt1-dyn-head-args-opt", "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))", [
            [
                sym("def"),
                sym("f"),
                [sym("and"), [sym("y"), sym("i64")]],
                [[sym("if"), True, sym("and"), sym("and")], sym("y"), 20]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list([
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
        xao_st_check_guarded("opt2-hdr-rest-still-opt", "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))", [
            [sym("def"), sym("requires"), [sym("s")], sym("!io"), [sym("print"), sym("s")], None],
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                sym("!io"),
                [sym("if"), True, [sym("requires"), "S"], [sym("requires"), "S"]],
                sym("x")
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list([
            cons("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))"),
            cons("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))"),
            cons("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))"),
            cons(
                "opt3-recv-match-when",
                "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))"
            )
        ], tmp_dir, laws),
        xao_st_check_guarded("opt3-match-rest-still-opt", "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))", [
            [
                sym("def"),
                sym("f"),
                [sym(":when"), [sym("x"), sym("i64")]],
                [sym("match"), 1, [sym("_"), [sym("if"), True, sym(":when"), sym(":when")], sym("x"), 42]]
            ]
        ], 1, tmp_dir, laws),
        xao_st_check_guarded("opt3-guarded-body-free", "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))", [
            [
                sym("def"),
                sym("f"),
                [sym(":when"), [sym("x"), sym("i64")]],
                [sym("match"), 1, [sym("_"), sym(":when"), True, sym(":when"), sym("x")]]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list([
            cons("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))"),
            cons("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))")
        ], tmp_dir, laws),
        xao_st_check_guarded("opt3-cond-test-still-opt", "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")]],
                [sym("cond"), [[sym(">"), sym("x"), 0], 1], [True, 2]]
            ]
        ], 1, tmp_dir, laws)
    )

# Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
# clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
# !caps: (!io !fs !try)
def xao_st_test_macro_guard_2(laws, tmp_dir):
    libd = xao_path_join(tmp_dir, "o4lib")
    _m1 = sys_mkdir(libd)
    _w1 = write_file(xao_path_join(libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n")
    _w2 = write_file(
        xao_path_join(tmp_dir, "genmod.aln"),
        "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    )
    _w3 = write_file(
        xao_path_join(tmp_dir, "o5gen.aln"),
        "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    )
    _w4 = write_file(xao_path_join(tmp_dir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n")
    _w5 = write_file(
        xao_path_join(tmp_dir, "o5mm.aln"),
        "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
    )
    _w6 = write_file(
        xao_path_join(tmp_dir, "o9mq.aln"),
        "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
    )
    o9_path = xao_path_join(tmp_dir, "o9main.aln")
    _w7 = write_file(o9_path, "(import o9mq)\n(def main () (qi (->>)))\n")
    o9b_path = xao_path_join(tmp_dir, "o9miss.aln")
    _w8 = write_file(o9b_path, "(import o9nosuch)\n(def main () (foo (->>)))\n")
    o4_src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"
    o4_p = xao_parse_program(o4_src)
    o4_lean_ok = (
        (
            lambda _of, sv, cr:
                (
                    lambda lean:
                        (
                            al_bool(al_num_eq(al_at(sv, 0), 2)) and
                            (
                                al_bool(al_num_eq(al_at(sv, 1), 0)) and
                                (
                                    al_bool(al_num_eq(al_at(sv, 2), 0)) and
                                    (
                                        al_bool((cr is None)) and
                                        al_bool((not al_truthy(xao_str_contains_p(lean, "theorem opt_f_sound"))))
                                    )
                                )
                            )
                        )
                )(xao_emit_lean_proof_text(cr, laws))
        )(*(xao_optimize_program_guarded(tail(o4_p), laws, 4, 250, True, tmp_dir)))
        if al_truthy(head(o4_p))
        else None
    )
    o4_lib_p = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))")
    o4_lib_ok = (
        (
            lambda of, sv, _cr:
                (
                    al_equal(of, [
                        [sym("import"), sym("o4ext")],
                        [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx*"), sym("x"), 8]],
                        [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                    ]) and
                    al_bool(al_num_eq(al_at(sv, 1), 1))
                )
        )(*(xao_optimize_program_guarded_ex(tail(o4_lib_p), laws, 4, 250, None, tmp_dir, [libd])))
        if al_truthy(head(o4_lib_p))
        else None
    )
    o9_file = xao_parse_program_file(o9_path, None)
    o9_miss = xao_parse_program_file(o9b_path, None)
    big_src = ("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))" + " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))")
    return xao_all_pass(
        xao_st_report("opt4-strict-lean-honest", o4_lean_ok, "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"),
        xao_st_kept_guarded("opt4-strict-car", o4_src, tmp_dir, laws),
        xao_st_kept_guarded_list([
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
        xao_st_kept_guarded_list([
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
        xao_st_check_guarded("opt6-other-defs-still-opt", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))", [
            [sym("defmacro"), sym("mym"), [sym("x")], [sym("list"), [sym("quote"), sym("quote")], sym("x")]],
            [
                sym("def"),
                sym("f"),
                [sym("k")],
                [sym("case"), sym("k"), [sym("quote"), [sym("mym"), [sym("fx+"), 1, 2]]], [sym("else"), 0]]
            ],
            [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded("opt7-kept-sentinel-swap", "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))", tmp_dir, laws),
        xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", big_src, tmp_dir, laws),
        xao_st_check_guarded("opt7-positional-restore", "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))", [
            [sym("defmacro"), sym("idm"), [sym("x")], sym("x")],
            [
                sym("module"),
                sym("a"),
                [sym("export"), sym("f"), sym("g")],
                [sym("def"), sym("f"), [sym("x")], [sym("idm"), [sym("+"), sym("x"), 1]]],
                [sym("def"), sym("g"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
            ],
            [
                sym("module"),
                sym("b"),
                [sym("export"), sym("f")],
                [sym("def"), sym("f"), [sym("x")], [sym("idm"), sym("x")]],
                [sym("def"), sym("h"), [[sym("z"), sym("i64")]], sym("->"), sym("i64"), sym("z")]
            ]
        ], 2, tmp_dir, laws),
        xao_st_kept_guarded_list([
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
            al_bool((head(xao_parse_program("(def f (x) `(a ,(b . c)))")) is None)) and
            (
                al_bool((head(xao_parse_program("(def f () (quote a . 1.5))")) is None)) and
                (
                    al_bool((head(xao_parse_program("(def f () `(a (unquote b . 1.5)))")) is None)) and
                    (
                        al_bool((head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)")) is None)) and
                        (
                            al_bool((head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)")) is None)) and
                            (
                                al_bool((head(xao_parse_program("(def f (x) `(a ,@(list . x)))")) is None)) and
                                (
                                    al_bool((head(xao_parse_program("(defmacro m (a . 5) a)")) is None)) and
                                    (
                                        al_bool((head(xao_parse_program("(def f (a . rest) a)")) is None)) and
                                        (
                                            al_bool((head(xao_parse_program("(def f (x) `(a (unquote . x)))")) is None)) and
                                            (
                                                al_bool((head(xao_parse_program("(def f (x) (quasiquote . x))")) is None)) and
                                                (
                                                    al_bool((head(xao_parse_program("quote (a . b)")) is None)) and
                                                    al_bool((head(xao_parse_program("quasiquote (def f (x) (a . b))")) is None))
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
        xao_st_report("opt9-thread-macro-step-head-is-code", al_bool((head(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))")) is None)), "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"),
        xao_st_kept_guarded("opt9-thread-in-module-macro", "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))", tmp_dir, laws),
        xao_st_report("opt9-thread-outside-macro-rejected", (
            al_bool((head(xao_parse_program("(def g (x) x) (def f () (g (->>)))")) is None)) and
            al_bool((head(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")) is None))
        ), "malformed ->> in ordinary code still rejected"),
        xao_st_report("opt9-cli-imported-macro-and-fail-closed", (
            (
                (
                    lambda of, _sv, _cr:
                        al_equal(of, al_at(tail(o9_miss), 0))
                )(*(xao_optimize_program_guarded_res(
                        al_at(tail(o9_miss), 0),
                        laws,
                        4,
                        250,
                        None,
                        al_at(tail(o9_miss), 1)
                    )))
                if al_truthy(head(o9_miss))
                else None
            )
            if al_truthy(head(o9_file))
            else None
        ), "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"),
        xao_st_report("opt9-fail-closed-still-checks-code", (
            (
                head(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"))
                if (head(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))")) is None)
                else None
            )
            if (head(xao_parse_program("(import o9nosuch) (def f () (->>))")) is None)
            else None
        ), "under fail-closed guards ->> is still validated outside possible macro calls")
    )

# Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
# contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
# reverted custom-law rewrites keep honest stats.
# !caps: (!io !fs !try)
def xao_st_test_redteam_fixes(laws, tmp_dir):
    _w1 = write_file(
        xao_path_join(tmp_dir, "o10typ.aln"),
        ("(module o10typ (export helper) (def helper () 1))\n" + "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
    )
    _w2 = write_file(
        xao_path_join(tmp_dir, "o11mq.aln"),
        "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
    )
    o11_path = xao_path_join(tmp_dir, "o11main.aln")
    _w3 = write_file(o11_path, "(import o11mq)\n(def main () (cp (1 . 2)))\n")
    o11 = xao_parse_program_file(o11_path, None)
    cl = xao_parse_law_forms(
        [
            [sym("law"), sym("to-else"), [sym("x")], [sym("cons"), sym("x"), 1], sym("else")],
            [sym("law"), sym("to-when"), [sym("x")], [sym("cons"), sym("x"), 2], sym(":when")]
        ]
    )
    claws = (xao_append_fast(laws, tail(cl)) if al_truthy(head(cl)) else laws)
    cs_p = xao_parse_program(("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n" + "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n"))
    cs_ok = (
        (
            (
                lambda of, sv, _cr:
                    (
                        al_equal(of, [
                            [
                                sym("def"),
                                sym("f"),
                                [[sym("x"), sym("i64")]],
                                sym("->"),
                                sym("i64"),
                                [sym("cond"), [[sym("cons"), 0, 1], sym("x")], [True, 2]]
                            ],
                            [
                                sym("def"),
                                sym("g"),
                                [[sym("x"), sym("i64")]],
                                sym("->"),
                                sym("i64"),
                                [sym("match"), 1, [sym("_"), [sym("cons"), 0, 2], sym("x"), 42], [sym("_"), 99]]
                            ]
                        ]) and
                        (
                            al_bool(al_num_eq(al_at(sv, 1), 2)) and
                            (al_bool(al_num_eq(al_at(sv, 2), 2)) and al_bool(al_num_eq(al_at(sv, 5), 0)))
                        )
                    )
            )(*(xao_optimize_program_guarded(tail(cs_p), claws, 4, 250, None, tmp_dir)))
            if al_truthy(head(cs_p))
            else None
        )
        if al_truthy(head(cl))
        else None
    )
    return xao_all_pass(
        xao_st_kept_guarded_list([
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
        xao_st_kept_guarded_list([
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
        xao_st_check_guarded("rev3-lambda-unmoved-still-opt", "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))", [
            [
                sym("def"),
                sym("f"),
                [[sym("y"), sym("i64")]],
                [sym("list"), [sym("lambda"), [sym("x")], sym("x")], sym("y")]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_guarded_list([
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
            al_bool((head(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))")) is None)) and
            (
                al_bool((head(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))")) is None)) and
                (
                    al_bool((head(xao_parse_program("(def f (x) (match x (_ (a . b))))")) is None)) and
                    (
                        al_bool((head(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))")) is None)) and
                        (
                            al_bool((head(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))")) is None)) and
                            al_bool((head(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))")) is None))
                        )
                    )
                )
            )
        ), "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"),
        xao_st_report("rev4-cli-imported-macro-dotted-arg", head(o11), "a resolved imported macro may take dotted data"),
        xao_st_report("rev6-reverted-custom-law-stats", cs_ok, "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0")
    )

# Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
# macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
# !caps: (!io !fs !exec !try)
def xao_st_test_r2_fixes(laws, tmp_dir):
    _w1 = write_file(
        xao_path_join(tmp_dir, "o12vmm.aln"),
        "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
    )
    secret = xao_path_join(tmp_dir, "o12secret.aln")
    _w2 = write_file(secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n")
    _c1 = sys_exec(["/bin/chmod", "000", secret], "")
    rd_ok = al_eq(al_at(xa_try((lambda : read_file(secret))), 0), sym("ok"))
    pf = xao_parse_program_file(secret, None)
    lf = xao_load_laws_file(secret)
    f7_ok = (
        rd_ok
        if al_truthy(rd_ok)
        else (
            al_bool((head(pf) is None)) and
            (
                al_equal(tail(pf), ("cannot read file: " + secret)) and
                (al_bool((head(lf) is None)) and al_equal(tail(lf), ("cannot read file: " + secret)))
            )
        )
    )
    _c2 = sys_exec(["/bin/chmod", "600", secret], "")
    par_src = ("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n" + "(def a2 ((x i64)) -> i64 (fx* x 8))\n" + "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n" + "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n" + "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n")
    par_exp = [
        [sym("defmacro"), sym("idm"), [sym("x")], sym("x")],
        [sym("def"), sym("a1"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [sym("def"), sym("p1"), [sym("x")], [sym("idm"), [sym("fx+"), 1, 2]]],
        [
            sym("def"),
            sym("a2"),
            [[sym("x"), sym("i64")]],
            sym("->"),
            sym("i64"),
            [sym("fxshl"), sym("x"), 3]
        ],
        [
            sym("module"),
            sym("m"),
            [sym("export"), sym("p2"), sym("a3")],
            [sym("def"), sym("p2"), [sym("x")], [sym("idm"), sym("x")]],
            [sym("def"), sym("a3"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), 0]
        ],
        [sym("def"), sym("a4"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [sym("def"), sym("p3"), None, [sym("idm"), 7]],
        [sym("def"), sym("a5"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), sym("x"), 1]],
        [sym("def"), sym("a6"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
        [sym("def"), sym("p4"), [sym("x")], [sym("idm"), [sym("fx*"), sym("x"), 4]]]
    ]
    par_p = xao_parse_program(par_src)
    par_ok = (
        (
            (
                lambda of, sv, _cr:
                    (
                        al_equal(of, par_exp) and
                        (al_bool(al_num_eq(al_at(sv, 1), 6)) and al_bool(al_num_eq(al_at(sv, 2), 6)))
                    )
            )(*(xao_optimize_program_guarded(tail(par_p), laws, 4, 250, None, tmp_dir)))
            if (al_len(tail(par_p)) >= 8)
            else None
        )
        if al_truthy(head(par_p))
        else None
    )
    mm_forms = [
        [sym("defmacro"), sym("m"), [sym("x")], sym("x")],
        [sym("def"), sym("f"), None, [sym("m"), 1]],
        [
            sym("module"),
            sym("m"),
            [sym("def"), sym("g"), None, [sym("m"), 2]],
            [sym("def"), sym("h"), None, 3]
        ]
    ]
    mm_macros = map_put({}, sym("m"), True)
    mm_ok = (
        lambda pforms, _n:
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda kf, ksv, kcr:
                                            (
                                                al_equal(kf, mm_forms) and
                                                (
                                                    al_bool(al_num_eq(al_at(ksv, 1), 0)) and
                                                    (al_bool(al_num_eq(al_at(ksv, 2), 0)) and al_bool((kcr is None)))
                                                )
                                            )
                                    )(*(xao_guard_keep_all(mm_forms)))
                                    if (head(xao_mg_restore_loop(
                                        mm_forms,
                                        xao_append_fast(pforms, [[sym("def"), sym("extra"), None, 1]]),
                                        mm_macros,
                                        None
                                    )) is None)
                                    else None
                                )
                                if (head(xao_mg_restore_loop(
                                    mm_forms,
                                    [
                                        head(pforms),
                                        nth(1, pforms),
                                        [sym("module"), sym("n"), [sym("def"), sym("g"), None, 1], [sym("def"), sym("h"), None, 3]]
                                    ],
                                    mm_macros,
                                    None
                                )) is None)
                                else None
                            )
                            if (head(xao_mg_restore_loop(
                                mm_forms,
                                [head(pforms), nth(1, pforms), [sym("module"), sym("m"), [sym("def"), sym("g"), None, 1]]],
                                mm_macros,
                                None
                            )) is None)
                            else None
                        )
                        if (head(xao_mg_restore_loop(mm_forms, tail(pforms), mm_macros, None)) is None)
                        else None
                    )
                    if al_equal(tail(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)), mm_forms)
                    else None
                )
                if al_truthy(head(xao_mg_restore_loop(mm_forms, pforms, mm_macros, None)))
                else None
            )
    )(*(xao_mg_protect_loop(mm_forms, mm_macros, None, 0)))
    return xao_all_pass(
        xao_st_kept_guarded("r2-f1-vec-pvec-tag", "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))", tmp_dir, laws),
        xao_st_kept_guarded("r2-f1-vec-struct-tag", "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))", tmp_dir, laws),
        xao_st_kept_guarded("r2-f1-vec-adt-tag-const-fold", "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))", tmp_dir, laws),
        xao_st_kept_guarded_list([
            cons("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))"),
            cons("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))"),
            cons("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))")
        ], tmp_dir, laws),
        xao_st_check_guarded("r2-f1-vec-other-slots-still-opt", "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))", [
            [
                sym("def"),
                sym("f"),
                [[sym("y"), sym("i64")]],
                [
                    sym("list"),
                    [sym("vec"), [sym("quote"), sym("__pvec")], sym("y"), 2, 3, 4],
                    [sym("vec"), sym("y"), [sym("fxshl"), sym("y"), 1]]
                ]
            ]
        ], 1, tmp_dir, laws),
        xao_st_kept_list([
            cons("r2-f2-and-true-kept", [sym("and"), True, sym("x")]),
            cons("r2-f2-or-false-kept", [sym("or"), None, sym("x")]),
            cons("r2-f2-and-false-kept", [sym("and"), None, sym("x")]),
            cons("r2-f2-or-true-kept", [sym("or"), True, sym("x")]),
            cons("r2-f2-car-cons-kept", [sym("car"), [sym("cons"), "bad", 0]]),
            cons("r2-f2-cdr-cons-kept", [sym("cdr"), [sym("cons"), 0, "bad"]]),
            cons("r2-f2-append-nil-kept", [sym("append"), None, [sym("list"), 1]]),
            cons(
                "r2-f2-generic-fold-kept",
                [sym("list"), [sym("+"), 1, 2], [sym("-"), 0, 5], [sym("*"), 62, 65536]]
            ),
            cons(
                "r2-f2-if-mixed-kept",
                [
                    sym("list"),
                    [sym("if"), True, "s", 0],
                    [sym("if"), True, True, 0],
                    [sym("if"), None, 0, sym("two")],
                    [sym("if"), True, 99999999999999999999, 1]
                ]
            )
        ], laws),
        xao_st_check_opt("r2-f2-if-same-class-int", [sym("if"), True, 1, 2], 1, laws),
        xao_st_check_opt("r2-f2-if-same-class-str", [sym("if"), None, "a", "b"], "b", laws),
        xao_st_check_prog("r2-f2-typed-arith-kept", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))", [
            [
                sym("def"),
                sym("f"),
                [sym("c"), [sym("y"), sym("i64")]],
                [
                    sym("if"),
                    sym("c"),
                    [
                        sym("list"),
                        [sym("string-length"), [sym("+"), sym("y"), 0]],
                        [sym("string-length"), [sym("*"), sym("y"), 1]],
                        [sym("string-length"), [sym("-"), sym("y"), sym("y")]],
                        [sym("string-length"), [sym("-"), [sym("+"), sym("y"), 1], 1]]
                    ],
                    7
                ]
            ]
        ], laws),
        xao_st_check_prog("r2-f2-if-fix-vars", "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))", [
            [
                sym("def"),
                sym("f"),
                [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
                sym("->"),
                sym("i64"),
                sym("x")
            ],
            [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("len"), "ab"]],
            [sym("def"), sym("h"), [[sym("x"), sym("i64")], sym("z")], [sym("if"), True, sym("x"), sym("z")]]
        ], laws),
        xao_st_report("r2-f2-verifier-rejects-narrowing", (
            (
                (
                    (
                        xao_verify_rewrite(
                            [sym("fx+"), 1, 2],
                            3,
                            [[[sym("fx+"), 1, 2], 3, sym("const-fold"), sym("fwd")]],
                            laws
                        )
                        if al_truthy(xao_verify_rewrite(
                            [sym("if"), True, 1, 2],
                            1,
                            [[[sym("if"), True, 1, 2], 1, sym("if-true"), sym("fwd")]],
                            laws
                        ))
                        else None
                    )
                    if (xao_verify_rewrite(
                        [sym("if"), True, "s", 0],
                        "s",
                        [[[sym("if"), True, "s", 0], "s", sym("if-true"), sym("fwd")]],
                        laws
                    ) is None)
                    else None
                )
                if (xao_verify_rewrite(
                    [sym("+"), 1, 2],
                    3,
                    [[[sym("+"), 1, 2], 3, sym("const-fold"), sym("fwd")]],
                    laws
                ) is None)
                else None
            )
            if (xao_verify_rewrite(
                [sym("car"), [sym("cons"), 1, 2]],
                1,
                [[[sym("car"), [sym("cons"), 1, 2]], 1, sym("car-cons"), sym("fwd")]],
                laws
            ) is None)
            else None
        ), "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"),
        xao_st_report("r2-f3-vector-macro-args", (
            (
                (
                    al_bool((head(xao_parse_program("(def f () `#(,(foo (->>))))")) is None))
                    if al_truthy(head(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))")))
                    else None
                )
                if al_truthy(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))")))
                else None
            )
            if al_truthy(head(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))")))
            else None
        ), "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"),
        xao_st_report("r2-f4-dotted-float-tails", (
            (
                (
                    (
                        (
                            (
                                (
                                    head(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"))
                                    if al_truthy(head(xao_parse_program("(def f () (quote (a . 1.5)))")))
                                    else None
                                )
                                if (head(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)")) is None)
                                else None
                            )
                            if (head(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)")) is None)
                            else None
                        )
                        if (head(xao_parse_program("(def f () (quasiquote a . 1.5))")) is None)
                        else None
                    )
                    if (head(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))")) is None)
                    else None
                )
                if (head(xao_parse_program("(def f () `(a (unquote b . 1.5)))")) is None)
                else None
            )
            if (head(xao_parse_program("(def f () (quote a . 1.5))")) is None)
            else None
        ), "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"),
        xao_st_kept_guarded("r2-f5-ext-vector-macro-generator", "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws),
        xao_st_kept_guarded("r2-f5-local-vector-macro-generator", "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))", tmp_dir, laws),
        xao_st_report("r2-f6-single-cap-slot", (
            (
                (
                    (
                        head(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"))
                        if al_truthy(head(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))")))
                        else None
                    )
                    if al_truthy(head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)")))
                    else None
                )
                if (head(xao_parse_program("(def f () -> i64 !io (->>) 42)")) is None)
                else None
            )
            if (head(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)")) is None)
            else None
        ), "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"),
        xao_st_report("r2-f7-unreadable-inputs", f7_ok, (
            "running as a user who can read mode-000 files; clean-error path not exercised"
            if al_truthy(rd_ok)
            else "unreadable --file and --laws inputs give a clean cannot-read error"
        )),
        xao_st_report("r2-f8-parallel-lockstep-restore", par_ok, "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"),
        xao_st_report("r2-f8-restore-mismatch-fails-closed", mm_ok, "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms")
    )

