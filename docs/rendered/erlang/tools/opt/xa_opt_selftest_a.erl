% [Alien pure view (erlang) | 52 fns, 0 structs | 48 effectful]
% effects: sys-exec=9
-module(alien_mod).
-export([xao_st_report/3, xao_st_check_opt/4, xao_st_test_custom_laws/2, xao_st_test_tampered/1, xao_resolve_compiler/0, xao_st_e2e_parity/2, xao_st_check_prog/4, xao_st_check_text/4, xao_st_test_float_literals/1, xao_st_test_soundness/1, xao_st_test_macro_guard_and_laws/1, xao_st_test_emit_lean_proof/1, xao_st_test_sprint234/1, xao_st_test_parallel_parity/1, xao_st_test_encoding/1, xao_rc_snippets/0, xao_rc_same/2, xao_rc_check/1, xao_rc_check_all/2, xao_rc_corpus_path/0, xao_st_test_reader_parity/1, xao_st_test_r5_r4_soundness/2, xao_st_test_w2c/2, xao_st_w2c_type_decls/2, xao_st_w2c_gen_headers/2, xao_st_w2c_containers/2, xao_st_w2c_stdlib_helpers/2, xao_st_test_r16_import_cache/1, xao_st_test_n07_import_soundness/2, xao_st_n07_unresolved/5, xao_st_n07_dotted/7, xao_st_n07_as_only/5, xao_st_n07_cli_lib_dir/4, xao_st_test_t7/2, xao_st_t7_values_bind/4, xao_st_t7_nullable/3, xao_st_t7_typed_lambda/5, xao_st_t7_effect_headers/4, xao_st_t7_future_tuple/2, xao_st_t7_audit_regressions/3, xao_st_check_guarded/6, xao_st_kept_guarded/4, xao_st_test_syntax_slots/2, xao_st_test_macro_guard_2/2, xao_st_test_redteam_fixes/2, xao_st_test_r2_fixes/2]).

%% Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
% !caps: !io
xao_st_report(Name, Ok, Detail) ->
    print(
        (case al_truthy(Ok) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ Name ++ case (al_len(Detail) =:= 0) of
            true -> "";
            false -> (" -- " ++ Detail)
        end)
    ),
    Ok.

%% Self-test assertion verifying an expression optimizes to expected output with a verified proof.
% !caps: !io
xao_st_check_opt(Name, Expr, Expected, Laws) ->
    {values, Opt, Steps, Ok} = xao_optimize_expr(Expr, Laws, 4, 250),
    Pass = case al_truthy(Ok) of true -> (Opt =:= Expected); false -> nil end,
    xao_st_report(
        Name,
        Pass,
        (format_sexp(Expr) ++ " => " ++ format_sexp(Opt) ++ " (expected " ++ format_sexp(Expected) ++ ", steps=" ++ al_str(xao_proper_list_len(Steps)) ++ ", verified=" ++ case al_truthy(Ok) of
            true -> "t";
            false -> "nil"
        end ++ ")")
    ).

%% Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
% !caps: (!io !fs !try)
xao_st_test_custom_laws(BaseLaws, TmpDir) ->
    Lpath = xao_path_join(TmpDir, "custom-laws.aln"),
    Lsrc = ("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n" ++ "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n" ++ "(law comb-zero (x) (comb x zero) x)\n"),
    write_file(Lpath, Lsrc),
    Lres = xao_load_laws_file(Lpath),
    case al_null(al_car(Lres)) of
        true -> xao_st_report("custom-laws-load", nil, al_cdr(Lres));
        false ->
            Merged = xao_append_fast(BaseLaws, al_cdr(Lres)),
            Ok1 = xao_st_check_opt(
                "custom-law-dir",
                ['let', [[n, 5]], ['+', [sq, n], [sq, n]]],
                ['let', [[n, 5]], [fxshl, [sq, n], 1]],
                Merged
            ),
            Ok2 = xao_st_check_opt("custom-law-bidi", [comb, [comb, a, zero], b], [comb, a, b], Merged),
            ShRes = xao_parse_law_forms([[law, 'add-zero-r', [x], ['+', x, 0], 999]]),
            CfRes = xao_parse_law_forms([[law, 'const-fold', [x], ['+', x, 0], 999]]),
            Ok3 = xao_st_report(
                "custom-law-builtin-collision-rejected",
                (al_null(al_car(ShRes)) andalso al_null(al_car(CfRes))),
                "rejected custom laws colliding with add-zero-r / const-fold"
            ),
            case al_truthy(Ok1) of
                true ->
                    case al_truthy(Ok2) of true -> Ok3; false -> nil end;
                false -> nil
            end
    end.

%% Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
% !caps: !io
xao_st_test_tampered(Laws) ->
    R1 = xao_verify_rewrite(['+', a, 0], b, [[['+', a, 0], b, 'add-zero-r', fwd]], Laws),
    R2 = xao_verify_rewrite(a, ['+', a, 0], [[a, ['+', a, 0], 'add-zero-r', bwd]], Laws),
    R3 = xao_verify_rewrite(['*', [print, 1], 0], 0, [[['*', [print, 1], 0], 0, 'mul-zero-r', fwd]], Laws),
    R4 = xao_verify_rewrite(['+', 2, 3], 6, [[['+', 2, 3], 6, 'const-fold', fwd]], Laws),
    R5 = xao_verify_rewrite(['+', ['+', a, 0], 0], a, [[['+', a, 0], a, 'add-zero-r', fwd]], Laws),
    Pass = ((R1 =:= nil orelse R1 =:= []) andalso
        (R2 =:= nil orelse R2 =:= []) andalso
        (R3 =:= nil orelse R3 =:= []) andalso
        (R4 =:= nil orelse R4 =:= []) andalso
        (R5 =:= nil orelse R5 =:= [])),
    xao_st_report(
        "tampered-proof-rejection",
        Pass,
        case al_truthy(Pass) of
            true -> "all 5 tampered proofs rejected";
            false -> "FAILURE: a tampered proof was accepted!"
        end
    ).

%% Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
% !caps: (!fs-ro !exec)
xao_resolve_compiler() ->
    Ex = sys_exec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], ""),
    Path = al_nth(1, Ex),
    Sib = case ((al_car(Ex) =:= 0) andalso (al_len(Path) > 0) andalso (al_at(Path, 0) =:= 47)) of
        true -> xao_path_join(xao_dirname(Path), "alien-compiler");
        false -> nil
    end,
    case ((not (Sib =:= nil orelse Sib =:= [])) andalso al_truthy(xao_executable_p(Sib))) of
        true -> Sib;
        false -> case al_truthy(xao_executable_p("build/alien-compiler")) of
            true -> "build/alien-compiler";
            false -> nil
        end
    end.

%% Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
% !caps: (!io !fs !exec)
xao_st_e2e_parity(Laws, TmpDir) ->
    Comp = xao_resolve_compiler(),
    case (Comp =:= nil orelse Comp =:= []) of
        true -> xao_st_report("e2e-compile-parity", nil, "alien-compiler binary not found");
        false ->
            OrigSrcP = xao_path_join(TmpDir, "original.aln"),
            OptSrcP = xao_path_join(TmpDir, "optimized.aln"),
            OrigBinP = xao_path_join(TmpDir, "original.elf"),
            OptBinP = xao_path_join(TmpDir, "optimized.elf"),
            ProgTxt = ("(defun calc (a b c)\n" ++ "  (let* ((p (+ (* a b) (* a c)))\n" ++ "         (q (- (+ p b) p))\n" ++ "         (s (fx* a 8))\n" ++ "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" ++ "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" ++ "    (+ p (+ q d))))\n\n" ++ "(defun list-id (x y z)\n" ++ "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n" ++ "(defun keep-effect (x) !io\n" ++ "  (progn (* (print x) 0) (fx* x 4)))\n\n" ++ "(defun bigint-id-run ()\n" ++ "  (let ((x 1152921504606846976))\n" ++ "    (eq x (+ x 0))))\n\n" ++ "(defun main () !io\n" ++ "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n"),
            Pres = xao_parse_lisp(ProgTxt),
            case al_null(al_car(Pres)) of
                true -> xao_st_report("e2e-compile-parity", nil, al_cdr(Pres));
                false ->
                    {values, Oforms, Dcnt, Rcnt, Vcnt, Onodes, Nnodes} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
                    OptTxt = format_program(Oforms),
                    write_file(OrigSrcP, ProgTxt),
                    write_file(OptSrcP, OptTxt),
                    C1 = sys_exec(
                        [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", OrigSrcP, "--out-elf", OrigBinP],
                        ""
                    ),
                    C2 = sys_exec(
                        [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", OptSrcP, "--out-elf", OptBinP],
                        ""
                    ),
                    Rc1 = al_nth(0, C1),
                    Rc2 = al_nth(0, C2),
                    case ((not (Rc1 =:= 0)) orelse (not (Rc2 =:= 0))) of
                        true ->
                            xao_st_report(
                                "e2e-compile-parity",
                                nil,
                                ("compile failed rc1=" ++ al_str(Rc1) ++ " rc2=" ++ al_str(Rc2))
                            );
                        false ->
                            R1 = sys_exec([OrigBinP, "--call", "main"], ""),
                            R2 = sys_exec([OptBinP, "--call", "main"], ""),
                            Big1 = sys_exec([OrigBinP, "--call", "bigint-id-run"], ""),
                            Big2 = sys_exec([OptBinP, "--call", "bigint-id-run"], ""),
                            Rrc1 = al_nth(0, R1),
                            Rrc2 = al_nth(0, R2),
                            Out1 = al_nth(1, R1),
                            Out2 = al_nth(1, R2),
                            Pass = ((Rrc1 =:= 0) andalso
                                (Rrc2 =:= 0) andalso
                                (Out1 =:= Out2) andalso
                                (al_car(Big1) =:= 0) andalso
                                (al_car(Big2) =:= 0) andalso
                                (al_nth(1, Big1) =:= "nil\n") andalso
                                (Big1 =:= Big2) andalso
                                (Rcnt =:= 2) andalso
                                (Vcnt =:= 2) andalso
                                (Nnodes < Onodes)),
                            xao_st_report(
                                "e2e-compile-parity",
                                Pass,
                                ("defuns=" ++ al_str(Dcnt) ++ " rewritten=" ++ al_str(Rcnt) ++ " verified=" ++ al_str(Vcnt) ++ " nodes=" ++ al_str(Onodes) ++ "->" ++ al_str(Nnodes) ++ " parity=" ++ case (Out1 =:= Out2) of
                                    true -> "EXACT";
                                    false -> "MISMATCH"
                                end)
                            )
                    end
            end
    end.

%% Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
% !caps: !io
xao_st_check_prog(Name, Src, ExpectedForms, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, Dcnt, Rcnt, Vcnt, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Pass = ((Oforms =:= ExpectedForms) andalso (Rcnt =:= Vcnt)),
            xao_st_report(
                Name,
                Pass,
                (format_program(Oforms) ++ " (expected " ++ format_program(ExpectedForms) ++ ")")
            )
    end.

%% Self-test assertion checking whole-program optimization and print-back text formatting.
% !caps: !io
xao_st_check_text(Name, Src, ExpectedText, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, Dcnt, Rcnt, Vcnt, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Out = xao_format_out(Oforms),
            Pass = ((Out =:= ExpectedText) andalso (Rcnt =:= Vcnt)),
            xao_st_report(Name, Pass, (Out ++ " (expected " ++ ExpectedText ++ ")"))
    end.

%% Run a table of kept-expression checks in order, printing every result even after a failure.
% local
% !caps: !io
% -spec xao_st_kept_list(list({string(), any()}), list(list())) -> boolean().
xao_st_kept_list(Cases, Laws) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> true;
        false ->
            Ok = xao_st_check_opt(al_car(al_car(Cases)), al_cdr(al_car(Cases)), al_cdr(al_car(Cases)), Laws),
            Rest = xao_st_kept_list(al_cdr(Cases), Laws),
            case al_truthy(Ok) of true -> Rest; false -> nil end
    end.

%% Run a table of (name expr expected) expression checks in order, printing every result even after a failure.
% local
% !caps: !io
% -spec xao_st_opt_list(list(list(any())), list(list())) -> boolean().
xao_st_opt_list(Cases, Laws) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> true;
        false ->
            Ok = xao_st_check_opt(al_nth(0, al_car(Cases)), al_nth(1, al_car(Cases)), al_nth(2, al_car(Cases)), Laws),
            Rest = xao_st_opt_list(al_cdr(Cases), Laws),
            case al_truthy(Ok) of true -> Rest; false -> nil end
    end.

%% Run a table of (name src expected-text) whole-program text checks in order.
% local
% !caps: !io
% -spec xao_st_text_list(list(list(string())), list(list())) -> boolean().
xao_st_text_list(Cases, Laws) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> true;
        false ->
            Ok = xao_st_check_text(
                al_nth(0, al_car(Cases)),
                al_nth(1, al_car(Cases)),
                al_nth(2, al_car(Cases)),
                Laws
            ),
            Rest = xao_st_text_list(al_cdr(Cases), Laws),
            case al_truthy(Ok) of true -> Rest; false -> nil end
    end.

%% Run a table of (name . src) guarded kept-program checks in order.
% local
% !caps: (!io !fs-ro !try)
% -spec xao_st_kept_guarded_list(list({string(), string()}), string(), list(list())) -> boolean().
xao_st_kept_guarded_list(Cases, Dir, Laws) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> true;
        false ->
            Ok = xao_st_kept_guarded(al_car(al_car(Cases)), al_cdr(al_car(Cases)), Dir, Laws),
            Rest = xao_st_kept_guarded_list(al_cdr(Cases), Dir, Laws),
            case al_truthy(Ok) of true -> Rest; false -> nil end
    end.

%% Type expressions that are not refinements must come back intact, with an empty predicate slot.
% local
% -spec xao_st_unsplit_type_p(any()) -> boolean().
xao_st_unsplit_type_p(Ty) ->
    (xao_split_ret_refinement_with(Ty, nil) =:= [Ty]).

%% f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
%% 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
% !caps: !io
xao_st_test_float_literals(Laws) ->
    xao_st_text_list(
        [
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
        ],
        Laws
    ).

%% Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
% !caps: !io
xao_st_test_soundness(Laws) ->
    xao_all_pass(
        xao_st_kept_list(
            [
                al_cons("unsound-not-not-kept", ['not', ['not', x]]),
                al_cons("unsound-and-x-t-kept", ['and', x, true]),
                al_cons("unsound-or-x-nil-kept", ['or', x, nil]),
                al_cons("untyped-mul-zero-kept", ['*', x, 0]),
                al_cons("untyped-sub-self-kept", ['-', x, x]),
                al_cons("untyped-add-zero-kept", ['+', x, 0]),
                al_cons("untyped-mul-one-kept", ['*', x, 1]),
                al_cons("untyped-cancel-kept", ['-', ['+', x, y], y]),
                al_cons("partial-vec-ref-if-same", ['if', c, ['vec-ref', v, 0], ['vec-ref', v, 0]]),
                al_cons("shadow-op-let", ['let', [['fx*', [lambda, [a, b], ['+', a, b]]]], ['fx*', x, 8]]),
                al_cons("shadow-rhs-op-let", ['let', [[fxshl, [lambda, [a, b], 0]]], ['fx*', x, 8]])
            ],
            Laws
        ),
        xao_st_check_prog(
            "def-typed-int-laws",
            "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))",
            [
                [def, f1, [[x, i64]], '->', i64, [requires, ['>=', x, 0]], 0],
                ['def-', f2, [[x, i64]], '->', i64, x]
            ],
            Laws
        ),
        begin
            {values, Opt, _St, Ok} = xao_optimize_expr(['fx*', x, 8], Laws, 0, 0),
            xao_st_report(
                "zero-cap-cutoff-safe",
                case al_truthy(Ok) of true -> (Opt =:= ['fx*', x, 8]); false -> nil end,
                "cutoff preserved expr"
            )
        end,
        xao_st_kept_list(
            [
                al_cons("untyped-rev-rev-kept", [reverse, [reverse, x]]),
                al_cons("untyped-append-nil-r-kept", [append, x, nil])
            ],
            Laws
        ),
        xao_st_kept("improper-list-rev-rev-kept", [reverse, [reverse, [quote, al_cons(1, 2)]]], Laws),
        xao_st_kept("improper-list-append-nil-r-kept", [append, [quote, al_cons(1, 2)], nil], Laws),
        xao_st_kept_list(
            [
                al_cons("proper-list-rev-rev-keeps-copy", [reverse, [reverse, [list, a, b]]]),
                al_cons("proper-list-append-keeps-copy", [append, [cons, a, nil], nil])
            ],
            Laws
        ),
        xao_st_check_prog(
            "list-copy-identity",
            "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))",
            [
                [
                    def,
                    f,
                    [a, b],
                    [
                        'let',
                        [[xs, [list, a, b]]],
                        [list, [eq, xs, [append, xs, nil]], [eq, xs, [reverse, [reverse, xs]]]]
                    ]
                ]
            ],
            Laws
        ),
        xao_st_kept_list(
            [
                al_cons("trapping-cond-if-same-kept", ['if', [car, 42], 1, 1]),
                al_cons("trapping-cdr-car-cons-kept", [car, [cons, 1, [car, 42]]]),
                al_cons("trapping-car-cdr-cons-kept", [cdr, [cons, [car, 42], 1]]),
                al_cons("impure-fxadd-assoc-kept", ['fx+', ['fx+', a, b], [print, 1]])
            ],
            Laws
        ),
        xao_st_check_prog(
            "bignum-fxmul-zero-kept",
            "(def f ((x i64) (y i64)) (fx* (+ x y) 0))",
            [[def, f, [[x, i64], [y, i64]], ['fx*', ['+', x, y], 0]]],
            Laws
        ),
        xao_st_check_prog(
            "typed-fxmul-distrib-factor",
            "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))",
            [[def, f, [[a, i64], [b, i64], [c, i64]], '->', i64, ['fx*', a, ['fx+', b, c]]]],
            Laws
        ),
        xao_st_check_prog(
            "bind-shadows-intvar",
            "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))",
            [[def, f, [[x, i64]], [bind, [x, y], [values, "a", 1], ['fx+', x, 0]]]],
            Laws
        ),
        xao_st_check_prog(
            "bind-preserves-outer-intvar",
            "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))",
            [[def, f, [[x, i64]], '->', i64, [bind, [a, b], [values, 1, 2], x]]],
            Laws
        ),
        xao_st_check_prog(
            "match-pat-shadows-intvar",
            "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))",
            [[def, f, [[x, i64], [p, any]], [match, p, [[cons, x, y], ['fx+', x, 0]], ['_', 0]]]],
            Laws
        ),
        xao_st_check_prog(
            "let-shadow-kills-intvar",
            "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))",
            [[def, f, [[x, i64]], ['let', [[x, "str"]], ['fx+', x, 0]]]],
            Laws
        ),
        xao_st_check_prog(
            "recv-match-pat-kills-intvar",
            "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))",
            [[def, f, [[x, i64]], '!actors', ['recv-match', [x, ['fx+', x, 0]]]]],
            Laws
        ),
        xao_all_pass(
            xao_st_check_prog(
                "fix-result-exact-arity-3arg-kept",
                "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))",
                [[def, f, [[a, i64]], ['let', [[y, ['fx+', a, 1, 2]]], ['fx*', y, 0]]]],
                Laws
            ),
            xao_st_check_prog(
                "fix-result-exact-arity-2arg-opt",
                "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))",
                [[def, f, [[a, i64]], ['let', [[y, ['fx+', a, 1]]], 0]]],
                Laws
            )
        ),
        xao_st_check_prog(
            "data-variant-top-shadow",
            "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))",
            [[data, foo, [car, [x, i64]]], [def, f, [a], [car, [cons, a, 1]]]],
            Laws
        ),
        xao_st_check_prog(
            "letstar-bind-verify-int",
            "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))",
            [[def, f, [[x, i64]], '->', i64, ['let*', [[a, x], [b, a]], b]]],
            Laws
        ),
        xao_st_check_prog(
            "list-param-rev-rev-kept",
            "(def f ((xs list)) (reverse (reverse xs)))",
            [[def, f, [[xs, list]], [reverse, [reverse, xs]]]],
            Laws
        ),
        xao_st_check_prog(
            "list-param-append-nil-kept",
            "(def f ((xs list)) (append xs nil))",
            [[def, f, [[xs, list]], [append, xs, nil]]],
            Laws
        ),
        xao_st_check_prog(
            "unchecked-let-ann-kept",
            "(def f () (let (((x i64) \"boom\")) (fx* x 0)))",
            [[def, f, nil, ['let', [[[x, i64], "boom"]], ['fx*', x, 0]]]],
            Laws
        ),
        xao_st_check_prog(
            "unchecked-letstar-ann-kept",
            "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))",
            [[def, f, nil, ['let*', [[[x, i64], "boom"]], ['fx+', x, 0]]]],
            Laws
        ),
        xao_st_check_prog(
            "unchecked-lambda-ann-kept",
            "(def f () (lambda ((x i64)) (fx* x 0)))",
            [[def, f, nil, [lambda, [[x, i64]], ['fx*', x, 0]]]],
            Laws
        ),
        xao_st_check_prog(
            "lambda-param-kills-intvar",
            "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))",
            [[def, f, [[x, i64]], [funcall, [lambda, [x], ['fx+', x, 0]], "s"]]],
            Laws
        ),
        xao_st_check_prog(
            "letstar-shadow-kills-outer-intvar",
            "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))",
            [[def, f, nil, ['let*', [[x, 1], [x, "s"]], ['fx+', x, 0]]]],
            Laws
        ),
        begin
            T1 = xao_verify_rewrite(
                ['fx+', ['fx/', 1, 0], [car, 5]],
                ['fx+', [car, 5], ['fx/', 1, 0]],
                [[['fx+', ['fx/', 1, 0], [car, 5]], ['fx+', [car, 5], ['fx/', 1, 0]], 'fxadd-comm', fwd]],
                Laws
            ),
            T2 = xao_verify_rewrite(
                ['+', [len, 5], [car, 5]],
                ['+', [car, 5], [len, 5]],
                [[['+', [len, 5], [car, 5]], ['+', [car, 5], [len, 5]], 'add-comm', fwd]],
                Laws
            ),
            Ok_1 = ((T1 =:= nil orelse T1 =:= []) andalso (T2 =:= nil orelse T2 =:= [])),
            xao_st_report("comm-trap-order-guarded", Ok_1, "fxadd-comm and add-comm reject trapping operands")
        end,
        xao_st_check_prog(
            "allowbig-struct-ret-int-not-fix",
            "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))",
            [
                [defstruct, pair2, [a, i64], [b, i64]],
                [def, mk, [[x, i64], [y, i64]], '->', pair2, ['make-pair2', ['fx+', x, 0], ['fx*', y, 0]]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "int-result-exact-arity-len-kept",
            "(def f (x) (let ((y (len x 1))) (fx+ y 0)))",
            [[def, f, [x], ['let', [[y, [len, x, 1]]], ['fx+', y, 0]]]],
            Laws
        ),
        begin
            ImpLet = ['let' | [al_cons([x, [print, 1]], bad) | [1]]],
            xao_st_report(
                "improper-let-impure",
                al_null(xao_pure_expr_p(ImpLet)),
                "improper let rejected as impure"
            )
        end,
        xao_st_check_prog(
            "match-pattern-preserved",
            "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))",
            [[def, f, [p], [match, p, [[cons, ['fx+', 1, 0], y], 5], ['_', 0]]]],
            Laws
        ),
        begin
            Sh = xao_collect_top_shadow([[defstruct, mybox, [val, i64]]], #{}),
            Ok_2 = (maps:is_key(mybox, Sh) andalso
                maps:is_key('make-mybox', Sh) andalso
                maps:is_key('mybox-p', Sh) andalso
                maps:is_key('mybox-val', Sh) andalso
                maps:is_key('mybox-with-val', Sh)),
            xao_st_report("struct-top-shadow-complete", Ok_2, "struct ctor/pred/accessor/updater shadowed")
        end,
        xao_st_check_prog(
            "shadow-t-if-true-kept",
            "(def f (t) (if t 1 2))",
            [[def, f, [true], ['if', true, 1, 2]]],
            Laws
        ),
        xao_st_check_prog(
            "shadow-nil-append-kept",
            "(def f (nil) (append nil (list 1)))",
            [[def, f, [nil], [append, nil, [list, 1]]]],
            Laws
        )
    ).

%% t1: macro-call guard, custom-law honesty
% !caps: (!io !fs-ro !try)
xao_st_test_macro_guard_and_laws(Laws) ->
    Src1 = ("(defmacro nm (x) (if (pairp x) (len x) -1))" ++ "(defmacro qq (x) (quasiquote (quote (unquote x))))" ++ "(def f ((x i64)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))" ++ "(def g ((x i64)) (fx+ x 0))"),
    Exp1 = [
        [defmacro, nm, [x], ['if', [pairp, x], [len, x], -1]],
        [defmacro, qq, [x], [quasiquote, [quote, [unquote, x]]]],
        [def, f, [[x, i64]], [list, [nm, ['fx+', 1, 2]], [qq, ['fx+', x, 0]], ['fx+', x, 0]]],
        [def, g, [[x, i64]], x]
    ],
    P1 = xao_parse_lisp(Src1),
    R1 = case al_null(al_car(P1)) of
        true -> nil;
        false ->
            {values, Of, Sv, Cr} = xao_optimize_program_guarded(al_cdr(P1), Laws, 4, 250, nil, "."),
            (Of =:= Exp1)
    end,
    A1 = xao_st_report("macro-call-args-not-rewritten", R1, "defs calling macros are kept verbatim"),
    Src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))",
    Exp2 = [
        [import, nosuchmod],
        [def, f, [[x, int]], [mystery, ['fx+', 1, 2]]],
        [def, g, [[x, int]], ['fx+', x, 0]]
    ],
    P2 = xao_parse_lisp(Src2),
    R2 = case al_null(al_car(P2)) of
        true -> nil;
        false ->
            {values, Of_1, Sv_1, Cr_1} = xao_optimize_program_guarded(al_cdr(P2), Laws, 4, 250, nil, "."),
            ((Of_1 =:= Exp2) andalso
                (al_at(Sv_1, 1) =:= 0) andalso
                (al_at(Sv_1, 2) =:= 0) andalso
                (Cr_1 =:= nil orelse Cr_1 =:= []))
    end,
    A2 = xao_st_report(
        "unresolved-import-unknown-head-kept",
        R2,
        "unresolved import fails closed (unknown heads and builtins kept verbatim)"
    ),
    Bad = xao_parse_law_forms([[law, 'bad-inc', [x], ['+', x, 1], x]]),
    A3 = xao_st_report(
        "custom-law-differential-reject",
        al_null(al_car(Bad)),
        "(law bad (x) (+ x 1) x) rejected"
    ),
    Good = xao_parse_law_forms([[law, 'dsq-t1', [x], ['+', ['*', x, 2], ['*', x, 2]], ['*', x, 4]]]),
    R4 = case al_null(al_car(Good)) of
        true -> nil;
        false ->
            P4 = xao_parse_lisp("(def f ((x i64)) -> i64 (+ (* x 2) (* x 2)))"),
            {values, Of_2, Sv_2, Cr_2} = xao_optimize_program_guarded(al_cdr(P4), xao_append_fast(Laws, al_cdr(Good)), 4, 250, nil, "."),
            ((al_at(Sv_2, 1) =:= 1) andalso (al_at(Sv_2, 2) =:= 0) andalso (al_at(Sv_2, 5) =:= 1))
    end,
    A4 = xao_st_report(
        "custom-law-rewrite-not-counted-verified",
        R4,
        "rewritten=1 verified=0 unverified_custom=1"
    ),
    Src5 = ("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))" ++ "(gen dm)" ++ "(def f ((x int)) (dm (+ x 0)))" ++ "(def g ((x int)) (+ x 0))"),
    Exp5 = [
        [
            defmacro,
            gen,
            [name],
            [quasiquote, [defmacro, [unquote, name], [x], [quasiquote, [quote, [unquote, x]]]]]
        ],
        [gen, dm],
        [def, f, [[x, int]], [dm, ['+', x, 0]]],
        [def, g, [[x, int]], ['+', x, 0]]
    ],
    P5 = xao_parse_lisp(Src5),
    R5 = case al_null(al_car(P5)) of
        true -> nil;
        false ->
            {values, Of_3, Sv_3, Cr_3} = xao_optimize_program_guarded(al_cdr(P5), Laws, 4, 250, true, "."),
            ((Of_3 =:= Exp5) andalso
                (al_at(Sv_3, 0) =:= 2) andalso
                (al_at(Sv_3, 1) =:= 0) andalso
                (al_at(Sv_3, 2) =:= 0) andalso
                (Cr_3 =:= nil orelse Cr_3 =:= []))
    end,
    A5 = xao_st_report(
        "macro-generated-macro-args-not-rewritten",
        R5,
        "a top-level macro call fails closed: every def kept, no Lean records"
    ),
    Bigl = xao_parse_law_forms([[law, bigonly, [x], [fxand, ['*', x, x], 1024], 0]]),
    A6 = xao_st_report(
        "custom-law-big-values-rejected",
        al_null(al_car(Bigl)),
        "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)"
    ),
    Fxw = xao_parse_law_forms([[law, fxwrap, [x], ['fx*', x, x], ['*', x, x]]]),
    A7 = xao_st_report(
        "custom-law-fx-wrap-semantics",
        al_null(al_car(Fxw)),
        "fx* wraps at 61 bits, * does not"
    ),
    Okl = xao_parse_law_forms(
        [
            [law, fxcomm2, [x, y], ['fx*', x, y], ['fx*', y, x]],
            [law, adist, [x, y, z], ['*', x, ['+', y, z]], ['+', ['*', x, y], ['*', x, z]]]
        ]
    ),
    A8 = xao_st_report(
        "custom-law-valid-accepted",
        (not al_null(al_car(Okl))),
        "valid fx/generic laws accepted"
    ),
    Lenl = xao_parse_law_forms([[law, lenlaw, [x], [len, x], [len, x]]]),
    A9 = xao_st_report(
        "custom-law-unsupported-op-noted",
        ((not al_null(al_car(Lenl))) andalso
            (xao_ls_unsupported(xao_law_lhs(al_car(al_cdr(Lenl)))) =:= "len")),
        "laws with unevaluable operators are reported as unchecked"
    ),
    case al_truthy(A1) of
        true ->
            case al_truthy(A2) of
                true ->
                    case al_truthy(A3) of
                        true ->
                            case al_truthy(A4) of
                                true ->
                                    case al_truthy(A5) of
                                        true ->
                                            case al_truthy(A6) of
                                                true ->
                                                    case al_truthy(A7) of
                                                        true ->
                                                            case al_truthy(A8) of
                                                                true ->
                                                                    case al_truthy(A9) of
                                                                        true ->
                                                                            xao_st_check_prog(
                                                                                "quasiquote-template-kept",
                                                                                "(def f ((x i64)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))",
                                                                                [[def, f, [[x, i64]], [list, [quasiquote, [a, [unquote, ['fx+', x, 0]], ['fx+', 1, 2]]], x]]],
                                                                                Laws
                                                                            );
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Reject overflowing aggregate costs in both extraction tables, even if a later addition would wrap back positive.
% local
% -spec xao_st_extraction_cost_overflow() -> boolean().
xao_st_extraction_cost_overflow() ->
    MaxCost = 1152921504606846975,
    Args = [0, 0],
    Slots = al_vec(lists:duplicate(4, -1)),
    Slots_1 = al_put(Slots, 0, MaxCost),
    Sparse = al_put(#{}, 0, al_cons(MaxCost, 0)),
    D = xao_cost_relax_all(nil, nil, nil, 1, 1, Args, 10, #{}, Slots_1, #{}, #{}, #{}, nil, 1),
    S = xao_cost_relax_sparse(nil, nil, nil, 1, 1, Args, 10, #{}, Sparse, #{}, #{}, #{}, nil, 1),
    ((xao_cost_best_nid(D, 1) =:= -1) andalso (not maps:is_key(1, S))).

%% Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
% !caps: !io
xao_st_test_emit_lean_proof(Laws) ->
    Src = ("(def calc ((a i64) (b i64) (c i64)) -> i64\n" ++ "  (let* ((p (+ (* a b) (* a c)))\n" ++ "         (q (- (+ p b) p))\n" ++ "         (s (fx* a 8))\n" ++ "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" ++ "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" ++ "    (+ p (+ q d))))\n" ++ "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" ++ "(def app-id ((x i64)) -> i64 (fx- x x))\n" ++ "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n" ++ "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n"),
    Pres = xao_parse_lisp(Src),
    CondSrc = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n",
    PresCond = xao_parse_lisp(CondSrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(PresCond))) of
        true -> xao_st_report("emit-lean-proof-cert", nil, "parse failed");
        false ->
            {values, _Oforms, Sv, Crecs} = xao_optimize_program_cert(al_cdr(Pres), Laws, 4, 250),
            {values, OformsC, SvC, _CrecsC} = xao_optimize_program_cert(al_cdr(PresCond), Laws, 4, 250),
            {values, _OformsNc, _DcNc, RcntNc, _VcNc, _OnNc, _NnNc} = xao_optimize_program(al_cdr(PresCond), Laws, 4, 250),
            Rcnt = al_at(Sv, 1),
            Vcnt = al_at(Sv, 2),
            LeanTxt = xao_emit_lean_proof_text(Crecs, Laws),
            HasImp = xao_str_contains_p(LeanTxt, "import alien_opt_rules"),
            HasNs = xao_str_contains_p(LeanTxt, "namespace AlienOptCert"),
            HasMan = xao_str_contains_p(LeanTxt, "theorem opt_cert_laws_certified"),
            HasCalc = xao_str_contains_p(LeanTxt, "theorem opt_calc_v_sound"),
            HasDead = xao_str_contains_p(LeanTxt, "theorem opt_dead_br_sound"),
            HasApp = xao_str_contains_p(LeanTxt, "theorem opt_app_id_sound"),
            HasSlet = case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_strict_let_sound (p_x : OptVal)")) of
                true ->
                    case al_truthy(xao_str_contains_p(LeanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)")) of
                        true ->
                            xao_str_contains_p(LeanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))");
                        false -> nil
                    end;
                false -> nil
            end,
            HasHy = xao_str_contains_p(
                LeanTxt,
                "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)"
            ),
            HasAx = xao_str_contains_p(LeanTxt, "#print axioms opt_calc_v_sound"),
            NoSorry = ((not al_truthy(xao_str_contains_p(LeanTxt, "sorry"))) andalso
                (not al_truthy(xao_str_contains_p(LeanTxt, "admit"))) andalso
                (not al_truthy(xao_str_contains_p(LeanTxt, "axiom ")))),
            CondReverted = ((OformsC =:= al_cdr(PresCond)) andalso
                (al_at(SvC, 1) =:= 0) andalso
                (al_at(SvC, 2) =:= 0) andalso
                (RcntNc =:= 1)),
            Pass = case (Rcnt =:= 5) of
                true ->
                    case (Vcnt =:= 5) of
                        true ->
                            case al_truthy(HasImp) of
                                true ->
                                    case al_truthy(HasNs) of
                                        true ->
                                            case al_truthy(HasMan) of
                                                true ->
                                                    case al_truthy(HasCalc) of
                                                        true ->
                                                            case al_truthy(HasDead) of
                                                                true ->
                                                                    case al_truthy(HasApp) of
                                                                        true ->
                                                                            case al_truthy(HasSlet) of
                                                                                true ->
                                                                                    case al_truthy(HasHy) of
                                                                                        true ->
                                                                                            case al_truthy(HasAx) of
                                                                                                true ->
                                                                                                    case al_truthy(NoSorry) of
                                                                                                        true ->
                                                                                                            case al_truthy(CondReverted) of true -> xao_st_extraction_cost_overflow(); false -> nil end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xao_st_report(
                "emit-lean-proof-cert",
                Pass,
                case al_truthy(Pass) of
                    true -> ("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, " ++ al_str(al_len(LeanTxt)) ++ " B)");
                    false -> "FAILED Lean 4 certificate generation checks"
                end
            )
    end.

%% Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
% !caps: !io
xao_st_test_sprint234(Laws) ->
    VecOpsOk = case al_truthy(xao_proper_list_all_p(
        [
            'f32-vec-make',
            'f32-vec-from-list',
            'f32-vecp',
            'f32-vec-len',
            'f32-vec-ref',
            'f32-vec-set',
            'f32-vec-dot',
            'f32-vec-add',
            'f32-vec-scale',
            'f32-vec-sum',
            'i32-vec-make',
            'i32-vec-from-list',
            'i32-vecp',
            'i32-vec-len',
            'i32-vec-ref',
            'i32-vec-set',
            'i32-vec-add',
            'i32-vec-dot',
            'i32-vec-sum',
            'u8-vec-make',
            'u8-vec-from-list',
            'u8-vecp',
            'u8-vec-len',
            'u8-vec-ref',
            'u8-vec-set',
            'u8-vec-find',
            'u8-vec-sum'
        ],
        fun(Op) -> xao_pure_op_p(Op) end
    )) of
        true ->
            case al_truthy(xao_pure_expr_p(['f32-vec-dot', a, b])) of
                true ->
                    case al_truthy(xao_pure_expr_p(['i32-vec-sum', v])) of
                        true ->
                            case al_truthy(xao_pure_expr_p(['u8-vec-find', buf, 65, 0])) of
                                true ->
                                    case al_truthy(xao_pure_expr_p(['with-arena', ['+', x, 0]])) of
                                        true ->
                                            case al_null(xao_pure_expr_p(['with-arena', [print, 1]])) of
                                                true ->
                                                    case al_null(xao_pure_expr_p(['recv-match', ['_', 1]])) of
                                                        true ->
                                                            case al_null(xao_pure_expr_p([module, m])) of
                                                                true ->
                                                                    case al_null(xao_pure_expr_p([import, m])) of
                                                                        true ->
                                                                            case al_null(xao_pure_expr_p([defvar, g, 1])) of
                                                                                true ->
                                                                                    case al_null(xao_pure_expr_p([setq, x, 1])) of
                                                                                        true ->
                                                                                            case al_null(xao_pure_expr_p([while, nil, 1])) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_valid_cap_spec_p('!dyn')) of
                                                                                                        true ->
                                                                                                            case al_truthy(xao_valid_cap_spec_p(['!io', '!dyn'])) of
                                                                                                                true ->
                                                                                                                    (al_null(xao_valid_cap_spec_p('!pure')) andalso al_null(xao_valid_cap_spec_p(['!pure', '!io'])));
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    T1 = xao_st_report(
        "sp234-27vecs-and-purity",
        VecOpsOk,
        "27 packed vecs + with-arena/recv-match/module/cap purity checks ok"
    ),
    T2 = xao_st_check_opt(
        "sp234-pred-if-same",
        ['let', [[c, 1]], ['if', c, ['f32-vecp', x], ['f32-vecp', x]]],
        ['let', [[c, 1]], ['f32-vecp', x]],
        Laws
    ),
    T3 = case al_truthy(xao_st_check_opt(
        "sp234-partial-vec-cond-guarded",
        ['if', ['f32-vec-ref', v, 0], 1, 1],
        ['if', ['f32-vec-ref', v, 0], 1, 1],
        Laws
    )) of
        true ->
            case al_truthy(xao_st_check_opt(
                "sp234-partial-vec-carcons-guarded",
                [car, [cons, 1, ['f32-vec-ref', v, 0]]],
                [car, [cons, 1, ['f32-vec-ref', v, 0]]],
                Laws
            )) of
                true ->
                    xao_st_check_opt(
                        "sp234-partial-vec-ifsame-opt",
                        ['let', [[c, 1]], ['if', c, ['f32-vec-ref', v, 0], ['f32-vec-ref', v, 0]]],
                        ['let', [[c, 1]], ['f32-vec-ref', v, 0]],
                        Laws
                    );
                false -> nil
            end;
        false -> nil
    end,
    T4 = xao_st_check_opt(
        "sp234-arena-recv-zero-guarded",
        [list, ['*', ['with-arena', [print, 1]], 0], ['*', ['recv-match', [x, x]], 0]],
        [list, ['*', ['with-arena', [print, 1]], 0], ['*', ['recv-match', [x, x]], 0]],
        Laws
    ),
    ProgSrc = ("(data (Option a) (None) (Some (val a)))\n" ++ "(struct (Box a) (val a))\n" ++ "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n" ++ "  (with-arena\n" ++ "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n" ++ "      (fx+ x 0))))\n" ++ "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n" ++ "  (match o\n" ++ "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" ++ "    ((Some v) (fx+ v 0))\n" ++ "    (None 0)))\n" ++ "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n" ++ "  (funcall f (fx+ x 0)))\n" ++ "(def recv-opt ((k i64)) -> i64 !actors\n" ++ "  (recv-match\n" ++ "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" ++ "    ((:after (fx+ 10 5)) (fx+ k 0))))\n" ++ "(module Geo\n" ++ "  (export norm2 Box make-box)\n" ++ "  (import Extra :only (helper) :as ex)\n" ++ "  (struct (Box a) (val a))\n" ++ "  (def norm2 ((x i64)) -> i64\n" ++ "    (fx+ x 0)))\n"),
    ExpForms = [
        [data, [option, a], [none], [some, [val, a]]],
        [struct, [box, a], [val, a]],
        [
            def,
            'ref-caps',
            [[x, i64, ['>', x, 0]], [v, '!f32-vec']],
            '->',
            [i64, ['>=', result, 0]],
            ['!io', '!fs-ro'],
            ['with-arena', ['let', [[[tmp, '!i32-vec'], ['i32-vec-make', 2, 0]]], x]]
        ],
        [
            def,
            'match-when-opt',
            [[o, [option, i64]], [k, i64]],
            '->',
            i64,
            [match, o, [[some, v], ':when', ['>', k, 0], k], [[some, v], ['fx+', v, 0]], [none, 0]]
        ],
        [def, 'dyn-call', [[f, [fn, [i64], i64]], [x, i64]], '->', i64, ['!io', '!dyn'], [funcall, f, x]],
        [
            def,
            'recv-opt',
            [[k, i64]],
            '->',
            i64,
            '!actors',
            ['recv-match', [[some, v], ':when', ['>', k, 0], k], [[':after', 15], k]]
        ],
        [
            module,
            geo,
            [export, norm2, box, 'make-box'],
            [import, extra, ':only', [helper], ':as', ex],
            [struct, [box, a], [val, a]],
            [def, norm2, [[x, i64]], '->', i64, x]
        ]
    ],
    T5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", ProgSrc, ExpForms, Laws),
    ModShSrc = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))",
    ModShExp = [[module, m, [export, f, car], [def, car, [p], p], [def, f, [a], [car, [cons, a, 1]]]]],
    T6 = xao_st_check_prog("sp234-module-local-shadow", ModShSrc, ModShExp, Laws),
    ImpShSrc = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))",
    ImpShExp = [[module, m, [export, car], [def, car, [p], p]], [import, m], [def, f, [a], [car, [cons, a, 1]]]],
    T6b = xao_st_check_prog("sp234-import-shadow", ImpShSrc, ImpShExp, Laws),
    ShGen = xao_collect_top_shadow(
        [[struct, [box, a], [val, a]], [data, [opt, a], [n], [s, [v, a]]], [module, q, [def, h, [x], x]]],
        #{}
    ),
    ShOk = (maps:is_key(box, ShGen) andalso
        maps:is_key('make-box', ShGen) andalso
        maps:is_key('box-val', ShGen) andalso
        maps:is_key(opt, ShGen) andalso
        maps:is_key('opt-p', ShGen) andalso
        maps:is_key('s-v', ShGen) andalso
        maps:is_key('q/h', ShGen)),
    T7 = xao_st_report("sp234-generic-and-mod-shadow", ShOk, "generic Box/Opt and module shadows collected"),
    ElseSrc = ("(data Wrapper (WrapElse (item any)))\n" ++ "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n"),
    ElseExp = [
        [data, wrapper, [wrapelse, [item, any]]],
        [
            def,
            f,
            [['else', i64]],
            [match, [wrapelse, "s"], [[wrapelse, 'else'], ['fx*', 'else', 0]], ['else', 'else']]
        ]
    ],
    T8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", ElseSrc, ElseExp, Laws),
    case al_truthy(T1) of
        true ->
            case al_truthy(T2) of
                true ->
                    case al_truthy(T3) of
                        true ->
                            case al_truthy(T4) of
                                true ->
                                    case al_truthy(T5) of
                                        true ->
                                            case al_truthy(T6) of
                                                true ->
                                                    case al_truthy(T6b) of
                                                        true ->
                                                            case al_truthy(T7) of true -> T8; false -> nil end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
% !caps: !io
xao_st_test_parallel_parity(Laws) ->
    TopSrc = ("(struct (Pair2 a) (fst a) (snd a))\n" ++ "(def p0 ((x i64)) -> i64 (fx+ x 0))\n" ++ "(def- p1 ((x i64)) -> i64 (fx* x 1))\n" ++ "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" ++ "(def p3 ((x i64)) -> i64 (fx* x 8))\n" ++ "(def p4 ((x i64)) -> i64 (fx- x x))\n" ++ "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n" ++ "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n" ++ "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n" ++ "(module SubMod\n" ++ "  (export m0 m1)\n" ++ "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n" ++ "  (def m1 ((x i64)) -> i64 (fx* x 4))\n" ++ "  (def m2 ((x i64)) -> i64 (fx- x x))\n" ++ "  (def m3 ((x i64)) -> i64 (fx* x 0))\n" ++ "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n" ++ "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n" ++ "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n" ++ "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n" ++ "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n"),
    ModSrc = ("(module BigMod\n" ++ "  (export b0 b1)\n" ++ "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n" ++ "  (def b1 ((x i64)) -> i64 (fx* x 1))\n" ++ "  (def b2 ((x i64)) -> i64 (fx* x 8))\n" ++ "  (def b3 ((x i64)) -> i64 (fx- x x))\n" ++ "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n" ++ "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n" ++ "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n" ++ "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n"),
    Pres1 = xao_parse_lisp(TopSrc),
    Pres2 = xao_parse_lisp(ModSrc),
    case (al_null(al_car(Pres1)) orelse al_null(al_car(Pres2))) of
        true -> xao_st_report("parallel-pmap-vec-parity", nil, "parse failed");
        false ->
            F1 = al_cdr(Pres1),
            F2 = al_cdr(Pres2),
            Imp1 = xao_find_impure_defuns(F1),
            Sh1 = xao_collect_top_shadow(F1, #{}),
            Imp2 = xao_find_impure_defuns(F2),
            Sh2 = xao_collect_top_shadow(F2, #{}),
            Bmap = xao_builtin_law_names_map(),
            {values, ParOf1, ParSv1, ParCr1} = xao_optimize_program_cert(F1, Laws, 4, 250),
            {values, SeqOf1, SeqCnt1, SeqCr1} = xao_opt_program_seq_loop(F1, Laws, 4, 250, Imp1, Sh1, true, Bmap, nil, nil, nil, 0, 0, 0),
            {values, ParOf2, ParSv2, ParCr2} = xao_optimize_program_cert(F2, Laws, 4, 250),
            {values, SeqOf2, SeqCnt2, SeqCr2} = xao_opt_program_seq_loop(F2, Laws, 4, 250, Imp2, Sh2, true, Bmap, nil, nil, nil, 0, 0, 0),
            {values, ParOf3, _Dc3, Rc3, Vc3, On3, Nn3} = xao_optimize_program(F1, Laws, 4, 250),
            LeanP1 = xao_emit_lean_proof_text(ParCr1, Laws),
            LeanS1 = xao_emit_lean_proof_text(SeqCr1, Laws),
            LeanP2 = xao_emit_lean_proof_text(ParCr2, Laws),
            LeanS2 = xao_emit_lean_proof_text(SeqCr2, Laws),
            Task0 = xao_opt_one_form_task(
                [def, t0, [[x, i64]], '->', i64, ['fx+', x, 0]],
                Laws,
                4,
                250,
                nil,
                #{},
                true,
                Bmap
            ),
            Pass = ((ParOf1 =:= SeqOf1) andalso
                (al_at(ParSv1, 0) =:= al_at(SeqCnt1, 0)) andalso
                (al_at(ParSv1, 1) =:= al_at(SeqCnt1, 1)) andalso
                (al_at(ParSv1, 2) =:= al_at(SeqCnt1, 2)) andalso
                (LeanP1 =:= LeanS1) andalso
                (ParOf2 =:= SeqOf2) andalso
                (al_at(ParSv2, 0) =:= al_at(SeqCnt2, 0)) andalso
                (al_at(ParSv2, 1) =:= al_at(SeqCnt2, 1)) andalso
                (al_at(ParSv2, 2) =:= al_at(SeqCnt2, 2)) andalso
                (LeanP2 =:= LeanS2) andalso
                (al_at(ParSv1, 0) =:= 17) andalso
                (al_at(ParSv1, 1) =:= 15) andalso
                (Rc3 =:= 16) andalso
                (Vc3 =:= 16) andalso
                (Nn3 < On3) andalso
                (not (ParOf3 =:= ParOf1)) andalso
                (al_at(Task0, 1) =:= 1) andalso
                (al_at(Task0, 2) =:= 1)),
            xao_st_report(
                "parallel-pmap-vec-parity",
                Pass,
                case al_truthy(Pass) of
                    true -> "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity";
                    false -> "FAILED parallel pmap-vec parity"
                end
            )
    end.

%% Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
%% vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
% !caps: (!io !fs !exec)
xao_st_test_encoding(Laws) ->
    E1 = xao_st_check_text(
        "enc-user-f64-form-quoted",
        "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)",
        "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n",
        Laws
    ),
    E2 = xao_st_check_text(
        "enc-dotted-float-tail",
        "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)",
        "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n",
        Laws
    ),
    E3 = xao_st_check_text(
        "enc-vector-and-escapes",
        "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)",
        "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n",
        Laws
    ),
    E4 = xao_st_check_text(
        "enc-string-mentions-sentinel",
        "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)",
        "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n",
        Laws
    ),
    E5 = xao_st_check_text(
        "inf-literals-print-back",
        "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))",
        "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n",
        Laws
    ),
    E6 = xao_st_check_text(
        "bar-escaped-bar-sentinel-text",
        "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)",
        "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n",
        Laws
    ),
    E7 = xao_st_check_text(
        "bar-escaped-bar-tilde-text",
        "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)",
        "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n",
        Laws
    ),
    E8 = xao_st_check_text(
        "bar-backslash-and-string-escapes",
        "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)",
        "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n",
        Laws
    ),
    Q1 = xao_parse_program("(def f (x) (quote . b))"),
    Q2 = xao_parse_program("(def f (x) '(quote . b))"),
    Q3 = xao_st_report(
        "quote-improper-clean-error",
        case al_null(al_car(Q1)) of
            true ->
                case (al_cdr(Q1) =:= "malformed quote: improper argument list") of
                    true ->
                        al_car(Q2);
                    false -> nil
                end;
            false -> nil
        end,
        case al_null(al_car(Q1)) of
            true -> al_cdr(Q1);
            false -> "malformed quote accepted"
        end
    ),
    G1 = xao_st_report(
        "self-test-in-dir-guard",
        (al_null(xao_self_test_dir_ok_p("/tmp")) andalso
            al_null(xao_self_test_dir_ok_p("/nonexistent-xyz-dir")) andalso
            al_null(xao_self_test_dir_ok_p(""))),
        "world-writable, missing and empty dirs refused"
    ),
    R1 = xao_parse_program("(def f (x) (a . b))"),
    R2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))"),
    R3 = xao_parse_program("(def f (x) (a . 1.5))"),
    P1 = case al_null(al_car(R1)) of
        true ->
            case al_truthy(al_car(R2)) of true -> al_null(al_car(R3)); false -> nil end;
        false -> nil
    end,
    U1 = xao_st_report(
        "dotted-code-clean-error",
        P1,
        case al_null(al_car(R1)) of
            true -> al_cdr(R1);
            false -> "dotted code accepted"
        end
    ),
    case al_truthy(E1) of
        true ->
            case al_truthy(E2) of
                true ->
                    case al_truthy(E3) of
                        true ->
                            case al_truthy(E4) of
                                true ->
                                    case al_truthy(E5) of
                                        true ->
                                            case al_truthy(E6) of
                                                true ->
                                                    case al_truthy(E7) of
                                                        true ->
                                                            case al_truthy(E8) of
                                                                true ->
                                                                    case al_truthy(Q3) of
                                                                        true ->
                                                                            case al_truthy(G1) of true -> U1; false -> nil end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
%% print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
xao_rc_snippets() ->
    [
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
    ].

%% Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
xao_rc_same(A, B) ->
    ((A =:= B) andalso (format_program(A) =:= format_program(B))).

%% Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
% !caps: !try
xao_rc_check(Txt) ->
    B = al_try(fun() -> parse_lisp(Txt) end),
    M = xao_parse_lisp(Txt),
    case (al_at(B, 0) =:= ok) of
        true -> case al_null(al_car(M)) of
            true -> "tool rejects input the compiler accepts";
            false -> case al_truthy(xao_rc_same(al_at(B, 1), xao_fl_dec(al_cdr(M)))) of
                true -> nil;
                false -> case (not al_truthy(xao_rc_same(al_at(B, 1), xao_fl_dec(al_cdr(M))))) of
                    true -> "AST differs from the compiler's reader";
                    false -> nil
                end
            end
        end;
        false -> case al_truthy(al_car(M)) of
            true -> "tool accepts input the compiler rejects";
            false -> nil
        end
    end.

%% Run reader-parity checks across every snippet in the built-in edge-case corpus.
% !caps: !try
xao_rc_check_all(Items, I) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            E = xao_rc_check(al_car(Items)),
            case (E =:= nil orelse E =:= []) of
                true -> xao_rc_check_all(al_cdr(Items), al_wrap((I + 1)));
                false -> ("snippet " ++ al_str(I) ++ ": " ++ E)
            end
    end.

%% Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
% !caps: !fs-ro
xao_rc_corpus_path() ->
    case (not al_null(sys_stat("tests/reader_corpus.aln"))) of
        true -> "tests/reader_corpus.aln";
        false -> case (not al_null(sys_stat("../tests/reader_corpus.aln"))) of
            true -> "../tests/reader_corpus.aln";
            false -> nil
        end
    end.

%% Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
% !caps: (!io !fs-ro !try)
xao_st_test_reader_parity(Laws) ->
    E1 = xao_rc_check_all(xao_rc_snippets(), 0),
    Cp = xao_rc_corpus_path(),
    E2 = case (Cp =:= nil orelse Cp =:= []) of
        true -> nil;
        false -> xao_rc_check(read_file(Cp))
    end,
    R1 = xao_st_check_text(
        "bar-symbols-kept-in-print-back",
        "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))",
        "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n",
        Laws
    ),
    R2 = xao_st_check_text(
        "bar-symbols-and-floats-with-opt",
        "(def f (u c) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))",
        "(def f (u c) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n",
        Laws
    ),
    Ok = ((E1 =:= nil orelse E1 =:= []) andalso (E2 =:= nil orelse E2 =:= [])),
    case (Cp =:= nil orelse Cp =:= []) of
        true -> print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
        false ->
            print(
                (case (E2 =:= nil orelse E2 =:= []) of
                    true -> "[PASS] ";
                    false -> "[FAIL] "
                end ++ "reader-corpus " ++ Cp ++ case (E2 =:= nil orelse E2 =:= []) of
                    true -> "";
                    false -> (": " ++ E2)
                end)
            )
    end,
    print(
        (case (E1 =:= nil orelse E1 =:= []) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "reader-snippets" ++ case (E1 =:= nil orelse E1 =:= []) of
            true -> "";
            false -> (": " ++ E1)
        end)
    ),
    case al_truthy(Ok) of
        true ->
            case al_truthy(R1) of true -> R2; false -> nil end;
        false -> nil
    end.

%% Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
% !caps: (!io !fs !try)
xao_st_test_r5_r4_soundness(Laws, TmpDir) ->
    MvSrc = ("(def ret2 () (values 10 20))\n" ++ "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n" ++ "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n" ++ "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n" ++ "(def f-tail () (append nil (ret2)))\n" ++ "(def mv-vals () (append nil (values 1 2)))\n" ++ "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n"),
    MvExp = [
        [def, ret2, nil, [values, 10, 20]],
        [def, 'mv-append', nil, [bind, [a, b], [append, nil, [ret2]], [list, a, b]]],
        [def, 'mv-car-cons', nil, [bind, [a, b], [car, [cons, [ret2], 1]], [list, a, b]]],
        [def, 'mv-cdr-cons', nil, [bind, [a, b], [cdr, [cons, 1, [ret2]]], [list, a, b]]],
        [def, 'f-tail', nil, [append, nil, [ret2]]],
        [def, 'mv-vals', nil, [append, nil, [values, 1, 2]]],
        [def, 'sv-ok', [xs], [car, [cons, [append, nil, xs], 1]]]
    ],
    R55 = xao_st_check_prog("r5-5-mv-truncation-safe", MvSrc, MvExp, Laws),
    MacSrc = ("(module mymac\n" ++ "  (export quote-it)\n" ++ "  (defmacro quote-it (e) (list 'quote e)))\n" ++ "(import mymac :as m)\n" ++ "(def f () (m/quote-it (fx+ 1 2)))\n" ++ "(def g () (mymac/quote-it (fx+ 1 2)))\n" ++ "(def h ((x i64)) -> i64 (fx+ x 0))\n"),
    Pmac = xao_parse_program(MacSrc),
    R56Ok = case al_truthy(al_car(Pmac)) of
        true ->
            {values, Of, _Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pmac), Laws, 4, 250, nil, TmpDir),
            (Of =:= [
    [module, mymac, [export, 'quote-it'], [defmacro, 'quote-it', [e], [list, [quote, quote], e]]],
    [import, mymac, ':as', m],
    [def, f, nil, ['m/quote-it', ['fx+', 1, 2]]],
    [def, g, nil, ['mymac/quote-it', ['fx+', 1, 2]]],
    [def, h, [[x, i64]], '->', i64, x]
]);
        false -> nil
    end,
    R56 = xao_st_report(
        "r5-6-inline-mod-macro-guard",
        R56Ok,
        case al_truthy(R56Ok) of
            true -> "inline module defmacro via m/quote-it and mymac/quote-it protected";
            false -> "inline module macro call was rewritten"
        end
    ),
    _W1 = write_file(
        xao_path_join(TmpDir, "r5extmod.aln"),
        "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
    ),
    _W2 = write_file(
        xao_path_join(TmpDir, "r5midmod.aln"),
        "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
    ),
    _W3 = write_file(xao_path_join(TmpDir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n"),
    _W4 = write_file(xao_path_join(TmpDir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n"),
    ExtSrc = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n",
    MidSrc = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n",
    CycSrc = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n",
    Pext = xao_parse_program(ExtSrc),
    Pmid = xao_parse_program(MidSrc),
    Pcyc = xao_parse_program(CycSrc),
    R57Ok = case al_truthy(al_car(Pext)) of
        true ->
            case al_truthy(al_car(Pmid)) of
                true ->
                    case al_truthy(al_car(Pcyc)) of
                        true ->
                            begin
                                {values, Of1, _Sv1, _Cr1} = xao_optimize_program_guarded(al_cdr(Pext), Laws, 4, 250, nil, TmpDir),
                                {values, Of2, _Sv2, _Cr2} = xao_optimize_program_guarded(al_cdr(Pmid), Laws, 4, 250, nil, TmpDir),
                                {values, Of3, _Sv3, _Cr3} = xao_optimize_program_guarded(al_cdr(Pcyc), Laws, 4, 250, nil, TmpDir),
                                ((Of1 =:= [[import, r5extmod], [def, f, nil, ['let', [[x, ['char-code', "a"]]], ['fx*', x, 0]]]]) andalso
                                    (Of2 =:= [[import, r5midmod], [def, g, nil, ['let', [[x, ['char-code', "a"]]], ['fx*', x, 0]]]]) andalso
                                    (Of3 =:= [[import, r5cyca], [def, h, nil, ['let', [[x, ['char-code', "a"]]], ['fx*', x, 0]]]]))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R57 = xao_st_report(
        "r5-7-external-import-shadow",
        R57Ok,
        case al_truthy(R57Ok) of
            true -> "direct, transitive, and cyclic bare external import exports shadow builtin tables";
            false -> "external import export failed to shadow char-code"
        end
    ),
    C1 = ("(def main () !io (print (str '|a" ++ bytes_byte(1) ++ "%f64pinf|)) (print (str '|a" ++ bytes_byte(12) ++ "%f64~x|)) (print (str '|" ++ bytes_byte(31) ++ "%f64ninf|)))"),
    Pc1 = xao_parse_program(C1),
    R45Ok = case al_truthy(al_car(Pc1)) of
        true ->
            {values, Of_1, _Sv_1, _Cr_1} = xao_optimize_program_guarded(al_cdr(Pc1), Laws, 4, 250, nil, TmpDir),
            Out = xao_format_out(Of_1),
            Re = xao_parse_program(Out),
            case al_truthy(al_car(Re)) of
                true ->
                    ((al_cdr(Re) =:= al_cdr(Pc1)) andalso (not al_truthy(xao_str_contains_p(Out, "1e999"))));
                false -> nil
            end;
        false -> nil
    end,
    R45 = xao_st_report(
        "r4-5-ctrl-byte-f64-symbol",
        R45Ok,
        case al_truthy(R45Ok) of
            true -> "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact";
            false -> "control byte symbol was corrupted"
        end
    ),
    TBad = (al_null(al_car(xao_parse_program("(def f () (->>))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x (and t)))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x nil))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x 1.5))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x 42))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x (nil 1)))"))) andalso
        al_null(al_car(xao_parse_program("(def f () (|-\\>\\>|))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (|-\\>\\>| x if))"))) andalso
        al_null(al_car(xao_parse_program("(def f () `#(,(->>)))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))"))) andalso
        al_null(al_car(xao_parse_program("(def f () ``(a ,,(->>)))"))) andalso
        al_null(al_car(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))")))),
    TGood = case al_truthy(al_car(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))"))) of
        true ->
            case al_truthy(al_car(xao_parse_program("(def f (x) (->> x))"))) of
                true ->
                    case al_truthy(al_car(xao_parse_program("(def f (t) (->> 1 t))"))) of
                        true ->
                            case al_truthy(al_car(xao_parse_program("(def g (t) (->> 1 (t 2)))"))) of
                                true ->
                                    case al_truthy(al_car(xao_parse_program("(def f () '(->>))"))) of
                                        true ->
                                            case al_truthy(al_car(xao_parse_program("(def f () '(->> x t))"))) of
                                                true ->
                                                    case al_truthy(al_car(xao_parse_program("(def f () #((->>)))"))) of
                                                        true ->
                                                            case al_truthy(al_car(xao_parse_program("(def f () ``(a ,(->>)))"))) of
                                                                true ->
                                                                    case al_truthy(al_car(xao_parse_program("(def f () `#((->>)))"))) of
                                                                        true ->
                                                                            al_car(xao_parse_program("(def f () ``#(,(->>)))"));
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R413 = xao_st_report(
        "r4-13-thread-shape-parity",
        case al_truthy(TBad) of true -> TGood; false -> nil end,
        case (al_truthy(TBad) andalso al_truthy(TGood)) of
            true -> "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)";
            false ->
                ("t-bad=" ++ case al_truthy(TBad) of
            true -> "ok";
            false -> "FAIL"
        end ++ " t-good=" ++ case al_truthy(TGood) of
            true -> "ok";
            false -> "FAIL"
        end)
        end
    ),
    case al_truthy(R55) of
        true ->
            case al_truthy(R56) of
                true ->
                    case al_truthy(R57) of
                        true ->
                            case al_truthy(R45) of true -> R413; false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
% !caps: (!io !fs !try)
xao_st_test_w2c(Laws, TmpDir) ->
    R1 = xao_st_w2c_type_decls(Laws, TmpDir),
    R2 = xao_st_w2c_gen_headers(Laws, TmpDir),
    R3 = xao_st_w2c_containers(Laws, TmpDir),
    R4 = xao_st_w2c_stdlib_helpers(Laws, TmpDir),
    case al_truthy(R1) of
        true ->
            case al_truthy(R2) of
                true ->
                    case al_truthy(R3) of true -> R4; false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% w2c part 1: top-level and module (type ...) declarations pass through without strict-mode fallback.
% !caps: (!io !fs !try)
xao_st_w2c_type_decls(Laws, TmpDir) ->
    TypeSrc = ("(type IntVec (vec i64))\n" ++ "(type (PairOf a b) (pair a b))\n" ++ "(def use-type ((x i64)) -> i64 (fx+ x 0))\n" ++ "(module TM\n" ++ "  (type LocalPV (pvec i64))\n" ++ "  (type (Res ok err) (pair ok err))\n" ++ "  (def inner ((n i64)) -> i64 (fx* n 1)))\n"),
    TypeExp = [
        [type, intvec, [vec, i64]],
        [type, [pairof, a, b], [pair, a, b]],
        [def, 'use-type', [[x, i64]], '->', i64, x],
        [
            module,
            tm,
            [type, localpv, [pvec, i64]],
            [type, [res, ok, err], [pair, ok, err]],
            [def, inner, [[n, i64]], '->', i64, n]
        ]
    ],
    Pt = xao_parse_program(TypeSrc),
    TTypeOk = case al_truthy(al_car(Pt)) of
        true ->
            case al_truthy(begin
                {values, Of, _Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pt), Laws, 4, 250, nil, TmpDir),
                (Of =:= TypeExp)
            end) of
                true ->
                    (not al_null(al_car(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n"))));
                false -> nil
            end;
        false -> nil
    end,
    R1 = xao_st_report(
        "w2c-type-decls-passthrough",
        TTypeOk,
        case al_truthy(TTypeOk) of
            true -> "top-level and module (type ...) passed through without strict-mode fallback";
            false -> "type decl passthrough or strict-mode check failed"
        end
    ),
    R1.

%% w2c part 2: generic fn headers are preserved, optimized, shadowed and impurity/macro/cert/refinement checked.
% !caps: (!io !fs !try)
xao_st_w2c_gen_headers(Laws, TmpDir) ->
    GenSrc = ("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n" ++ "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n" ++ "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n" ++ "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n" ++ "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n" ++ "(module GM\n" ++ "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n"),
    GenExp = [
        [def, [swap, a, b], [[x, a], [y, b]], '->', [pair, b, a], [cons, y, ['if', true, x, y]]],
        ['def-', [id, a], [[x, a]], '->', [a, ['not', [null, result]]], x],
        [def, ['keep-big', a], [[n, i64], [x, a]], '->', a, ['fx+', n, 0]],
        [def, ['opt-i64', a], [[n, i64], [x, a]], '->', i64, n],
        ['defun-local', ['loc-id', a], [[n, i64], [x, a]], '->', i64, n],
        [module, gm, [def, ['m-opt', a], [[n, i64], [x, a]], '->', i64, n]]
    ],
    Pg = xao_parse_program(GenSrc),
    GenOptOk = case al_truthy(al_car(Pg)) of
        true ->
            begin
                {values, Of, _Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pg), Laws, 4, 250, nil, TmpDir),
                (Of =:= GenExp)
            end;
        false -> nil
    end,
    GenShSrc = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n",
    GenShOk = xao_st_check_prog(
        "w2c-gen-fn-shadow",
        GenShSrc,
        [[def, [car, a], [[x, a]], '->', a, x], [def, f, [x], [car, [cons, x, 1]]]],
        Laws
    ),
    GenImpForms = al_cdr(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n")),
    GenImpMap = xao_find_impure_defuns(GenImpForms),
    GenImpOk = (maps:is_key(imp, GenImpMap) andalso (not maps:is_key(ok, GenImpMap))),
    GenMacSrc = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n",
    GenMacP = xao_parse_program(GenMacSrc),
    GenMacOk = case al_truthy(al_car(GenMacP)) of
        true ->
            begin
                {values, Of_1, _Sv_1, _Cr_1} = xao_optimize_program_guarded(al_cdr(GenMacP), Laws, 4, 250, nil, TmpDir),
                (Of_1 =:= [[defmacro, mym, [x], x], [def, ['use-m', a], [[n, i64], [x, a]], '->', i64, [mym, ['fx+', n, 0]]]])
            end;
        false -> nil
    end,
    GenCertP = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))"),
    GenCertOk = case al_truthy(al_car(GenCertP)) of
        true ->
            begin
                {values, Of_2, _Sv_2, Cr} = xao_optimize_program_cert_ex(al_cdr(GenCertP), Laws, 4, 250, true),
                case (Of_2 =:= [[def, ['id-lean', a], [[x, i64], [y, a]], '->', i64, x]]) of
                    true ->
                        xao_str_contains_p(xao_emit_lean_proof_text(Cr, Laws), "theorem opt_id_lean_sound");
                    false -> nil
                end
            end;
        false -> nil
    end,
    GenBadP = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n"),
    GenBadOk = case al_truthy(al_car(GenBadP)) of
        true ->
            begin
                {values, Of_3, _Sv_3, _Cr_2} = xao_optimize_program_guarded(al_cdr(GenBadP), Laws, 4, 250, nil, TmpDir),
                (Of_3 =:= [[def, [bad], [x], ['+', x, 0]], [def, [bad2, 1], [x], ['+', x, 0]]])
            end;
        false -> nil
    end,
    GenThrOk = (al_null(al_car(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)"))) andalso
        (not al_null(al_car(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)"))))),
    R2 = xao_st_report(
        "w2c-gen-fn-headers",
        case al_truthy(GenOptOk) of
            true ->
                case al_truthy(GenShOk) of
                    true ->
                        case al_truthy(GenImpOk) of
                            true ->
                                case al_truthy(GenMacOk) of
                                    true ->
                                        case al_truthy(GenCertOk) of
                                            true ->
                                                case al_truthy(GenBadOk) of true -> GenThrOk; false -> nil end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked"
    ),
    R2.

%% w2c part 3: parameterized and unique containers, nested types and refined returns.
% !caps: (!io !fs !try)
xao_st_w2c_containers(Laws, TmpDir) ->
    TpA = al_put(#{}, "a", true),
    CtorsOk = case al_truthy(xao_builtin_type_ctor_p("pvec")) of
        true ->
            case al_truthy(xao_builtin_type_ctor_p("!vec")) of
                true ->
                    case al_truthy(xao_builtin_type_ctor_p("!map")) of
                        true ->
                            case al_truthy(xao_builtin_type_ctor_p("fn")) of
                                true ->
                                    case al_truthy(xao_known_field_type_p(pvec)) of
                                        true ->
                                            case al_truthy(xao_known_field_type_p(fn)) of
                                                true ->
                                                    case al_truthy(xao_known_field_type_p(['!vec', i64])) of
                                                        true ->
                                                            case al_truthy(xao_known_field_type_p([pvec, [vec, i64]])) of
                                                                true ->
                                                                    case al_truthy(xao_known_field_type_p(['!map', str, [pvec, i64]])) of
                                                                        true ->
                                                                            case al_truthy(xao_known_field_type_p([fn, [i64], i64])) of
                                                                                true ->
                                                                                    case al_truthy(xao_type_expr_p_with([pvec, i64], nil, nil)) of
                                                                                        true ->
                                                                                            case al_truthy(xao_type_expr_p_with(['!vec', i64], nil, nil)) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_type_expr_p_with(['!map', str, i64], nil, nil)) of
                                                                                                        true ->
                                                                                                            case al_truthy(xao_type_expr_p_with([pvec, [vec, i64]], nil, nil)) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xao_type_expr_p_with(['!vec', [list, i64]], nil, nil)) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xao_type_expr_p_with(['!map', str, [pvec, i64]], nil, nil)) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xao_type_expr_p_with([fn, [[pvec, a], i64], [pair, a, bool]], TpA, nil)) of
                                                                                                                                        true ->
                                                                                                                                            case al_null(xao_type_expr_p_with([vec, ['!vec', i64]], nil, nil)) of
                                                                                                                                                true ->
                                                                                                                                                    case al_null(xao_type_expr_p_with(['!vec', i64, str], nil, nil)) of
                                                                                                                                                        true ->
                                                                                                                                                            case (xao_split_ret_base_type([pvec, [vec, i64]]) =:= [pvec, [vec, i64]]) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (xao_split_ret_base_type(['!vec', [list, i64]]) =:= ['!vec', [list, i64]]) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (xao_split_ret_base_type(['!map', str, [pvec, i64]]) =:= ['!map', str, [pvec, i64]]) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (xao_split_ret_base_type([['!vec', i64], ['>', ['vec-len', result], 0]]) =:= ['!vec', i64]) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (xao_split_ret_base_type([[pvec, i64], ['>', ['pvec-len', result], 0]]) =:= [pvec, i64]) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (xao_split_ret_base_type([['!map', str, i64], ['>', ['map-len', result], 0]]) =:= ['!map', str, i64]) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (xao_split_ret_base_type([[fn, [i64], i64], ['not', [null, result]]]) =:= [fn, [i64], i64]) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (xao_split_ret_base_type([pvec, ['>', ['pvec-len', result], 0]]) =:= pvec) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case (xao_split_ret_base_type(['!vec', ['>', ['vec-len', result], 0]]) =:= '!vec') of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (xao_split_ret_base_type_with([a, ['>', result, 0]], TpA) =:= a) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case (xao_split_ret_refinement_with([option, [box, i64]], nil) =:= [[option, [box, i64]]]) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case (xao_split_ret_refinement_with([option, [pairof, i64, str]], nil) =:= [[option, [pairof, i64, str]]]) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case (xao_split_ret_refinement_with([option, ['>', result, 0]], nil) =:= al_cons(option, ['>', result, 0])) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case (xao_split_ret_refinement_with([mybox, ['!vec', i64]], nil) =:= al_cons(mybox, ['!vec', i64])) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_null(xao_type_expr_loop([al_cons(['!vec', i64], true)], nil, true)) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_null(xao_type_expr_p_with('!', nil, true)) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([pvec, i64])) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p(['!vec', i64])) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p(['!map', str, i64])) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p([fn, [i64], i64])) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([pvec, [vec, i64]])) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p(['!vec', [list, i64]])) of
                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([['!vec', i64], ['>', ['vec-len', result], 0]])) of
                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p([[pvec, i64], ['>', ['pvec-len', result], 0]])) of
                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([[fn, [i64], i64], ['not', [null, result]]])) of
                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_user_struct_ret_p_with(a, TpA)) of
                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                            case al_truthy(xao_user_struct_ret_p([option, i64])) of
                                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_user_struct_ret_p([struct, foo])) of
                                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                                            (al_null(al_car(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)"))) andalso
                                                                                                                                                                                                                                                                                                                                                                                                (not al_null(al_car(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")))));
                                                                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                            end;
                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                    end;
                                                                                                                                                                                                false -> nil
                                                                                                                                                                                            end;
                                                                                                                                                                                        false -> nil
                                                                                                                                                                                    end;
                                                                                                                                                                                false -> nil
                                                                                                                                                                            end;
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end;
                                                                                                                                                                false -> nil
                                                                                                                                                            end;
                                                                                                                                                        false -> nil
                                                                                                                                                    end;
                                                                                                                                                false -> nil
                                                                                                                                            end;
                                                                                                                                        false -> nil
                                                                                                                                    end;
                                                                                                                                false -> nil
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    ContSrc = ("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n" ++ "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n" ++ "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n" ++ "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n" ++ "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n" ++ "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n"),
    ContExp = [
        [
            def,
            c1,
            [[v, ['!vec', i64]], [n, i64]],
            '->',
            [['!vec', i64], ['>', ['vec-len', result], 0]],
            ['vec-set', v, 0, n]
        ],
        [
            def,
            c2,
            [[pv, [pvec, i64]], [n, i64]],
            '->',
            [[pvec, i64], ['>', ['pvec-len', result], 0]],
            ['pvec-push', pv, n]
        ],
        [def, c3, [[m, ['!map', str, i64]], [n, i64]], '->', ['!map', str, i64], ['map-put', m, "k", n]],
        [
            def,
            c4,
            [[n, i64]],
            '->',
            [[fn, [i64], i64], ['not', [null, result]]],
            [lambda, [[y, i64]], ['+', y, n]]
        ],
        [def, c5, [[n, i64]], '->', [pvec, [vec, i64]], ['pvec-push', ['pvec-empty'], [vec, n]]],
        [def, c6, [[n, i64]], '->', ['!vec', [list, i64]], [vec, [list, n]]]
    ],
    ContProgOk = xao_st_check_prog("w2c-containers-prog", ContSrc, ContExp, Laws),
    R3 = xao_st_report(
        "w2c-param-unique-containers",
        case al_truthy(CtorsOk) of true -> ContProgOk; false -> nil end,
        "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled"
    ),
    R3.

%% w2c part 4: the six pure stdlib helpers are pure but not total, so trapping guards stay sound.
% !caps: (!io !fs !try)
xao_st_w2c_stdlib_helpers(Laws, TmpDir) ->
    HelpersPureOk = case al_truthy(xao_pure_op_p('map-get-or')) of
        true ->
            case al_truthy(xao_pure_op_p('get-or')) of
                true ->
                    case al_truthy(xao_pure_op_p('vec-get-or')) of
                        true ->
                            case al_truthy(xao_pure_op_p('pvec-get-or')) of
                                true ->
                                    case al_truthy(xao_pure_op_p('list-head-or')) of
                                        true ->
                                            case al_truthy(xao_pure_op_p('try-parse-lisp')) of
                                                true ->
                                                    case al_truthy(xao_pure_expr_p(['map-get-or', m, k, 0])) of
                                                        true ->
                                                            case al_truthy(xao_pure_expr_p(['get-or', m, k, 0])) of
                                                                true ->
                                                                    case al_truthy(xao_pure_expr_p(['vec-get-or', v, 0, 0])) of
                                                                        true ->
                                                                            case al_truthy(xao_pure_expr_p(['pvec-get-or', pv, 0, 0])) of
                                                                                true ->
                                                                                    case al_truthy(xao_pure_expr_p(['list-head-or', xs, 0])) of
                                                                                        true ->
                                                                                            case al_truthy(xao_pure_expr_p(['try-parse-lisp', s])) of
                                                                                                true ->
                                                                                                    (al_null(xao_total_expr_p(['map-get-or', m, k, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['get-or', m, k, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['vec-get-or', v, 0, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['pvec-get-or', pv, 0, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['list-head-or', xs, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['try-parse-lisp', s], #{}, #{})));
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    HelpersSoundOk = case al_truthy(xao_st_kept_list(
        [
            al_cons("w2c-map-get-or-cond-kept", ['if', ['map-get-or', m, k, 0], 1, 1]),
            al_cons("w2c-get-or-carcons-kept", [car, [cons, 1, ['get-or', m, k, 0]]]),
            al_cons("w2c-vec-get-or-cdrcons-kept", [cdr, [cons, ['vec-get-or', v, 0, 0], 1]]),
            al_cons("w2c-pvec-get-or-mul0-kept", ['*', ['pvec-get-or', pv, 0, 0], 0]),
            al_cons("w2c-list-head-or-cond-kept", ['if', ['list-head-or', xs, 0], 1, 1]),
            al_cons("w2c-try-parse-lisp-cond-kept", ['if', ['try-parse-lisp', s], 1, 1]),
            al_cons("w2c-try-parse-lisp-carcons-kept", [car, [cons, 1, ['try-parse-lisp', s]]])
        ],
        Laws
    )) of
        true ->
            case al_truthy(xao_st_opt_list(
                [
                    [
                        "w2c-map-get-or-ifsame",
                        ['let', [[c, 1]], ['if', c, ['map-get-or', m, k, 0], ['map-get-or', m, k, 0]]],
                        ['let', [[c, 1]], ['map-get-or', m, k, 0]]
                    ],
                    [
                        "w2c-get-or-ifsame",
                        ['let', [[c, 1]], ['if', c, ['get-or', m, k, 0], ['get-or', m, k, 0]]],
                        ['let', [[c, 1]], ['get-or', m, k, 0]]
                    ],
                    [
                        "w2c-vec-get-or-ifsame",
                        ['let', [[c, 1]], ['if', c, ['vec-get-or', v, i, 0], ['vec-get-or', v, i, 0]]],
                        ['let', [[c, 1]], ['vec-get-or', v, i, 0]]
                    ],
                    [
                        "w2c-pvec-get-or-ifsame",
                        ['let', [[c, 1]], ['if', c, ['pvec-get-or', pv, i, 0], ['pvec-get-or', pv, i, 0]]],
                        ['let', [[c, 1]], ['pvec-get-or', pv, i, 0]]
                    ],
                    [
                        "w2c-list-head-or-ifsame",
                        ['let', [[c, 1]], ['if', c, ['list-head-or', xs, 0], ['list-head-or', xs, 0]]],
                        ['let', [[c, 1]], ['list-head-or', xs, 0]]
                    ],
                    [
                        "w2c-try-parse-lisp-ifsame",
                        ['let', [[c, 1]], ['if', c, ['try-parse-lisp', s], ['try-parse-lisp', s]]],
                        ['let', [[c, 1]], ['try-parse-lisp', s]]
                    ]
                ],
                Laws
            )) of
                true ->
                    case al_truthy(xao_st_kept(
                        "w2c-map-get-or-impure-arg",
                        ['if', c, ['map-get-or', [print, 1], k, 0], ['map-get-or', [print, 1], k, 0]],
                        Laws
                    )) of
                        true ->
                            xao_st_check_prog(
                                "w2c-shadow-map-get-or",
                                "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))",
                                [
                                    [def, 'map-get-or', [m, k, d], '!io', [print, k], d],
                                    [def, f, [c, m, k], ['if', c, ['map-get-or', m, k, 0], ['map-get-or', m, k, 0]]]
                                ],
                                Laws
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    HelpersImpForms = al_cdr(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n")),
    HelpersImpMap = xao_find_impure_defuns(HelpersImpForms),
    HelpersImpOk = ((not maps:is_key(lk, HelpersImpMap)) andalso (not maps:is_key(tp, HelpersImpMap))),
    DropLres = xao_parse_law_forms([[law, 'drop-snd', [x, y], ['keep-first', x, y], x]]),
    DropLaws = case al_truthy(al_car(DropLres)) of
        true -> xao_append_fast(Laws, al_cdr(DropLres));
        false -> Laws
    end,
    M1AddP = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))"),
    M1AddOk = case al_truthy(al_car(M1AddP)) of
        true ->
            begin
                {values, Of, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(M1AddP), DropLaws, 4, 250, nil, TmpDir),
                ((Of =:= [[def, f, [[a, i64], [x, any]], x]]) andalso
                    (al_at(Sv, 1) =:= 1) andalso
                    (al_at(Sv, 2) =:= 0) andalso
                    (al_at(Sv, 5) =:= 1))
            end;
        false -> nil
    end,
    M1CustomOk = case al_truthy(al_car(DropLres)) of
        true ->
            case al_truthy(xao_st_kept(
                "w2c-m1-custom-drop-map-get-or-kept",
                ['keep-first', x, ['map-get-or', m, "k", 0]],
                DropLaws
            )) of
                true ->
                    case al_truthy(xao_st_kept("w2c-m1-custom-drop-try-parse-kept", ['keep-first', x, ['try-parse-lisp', s]], DropLaws)) of
                        true ->
                            case al_truthy(xao_st_check_opt(
                                "w2c-m1-custom-drop-lit-ok",
                                ['let', [[x, 1]], ['keep-first', x, 42]],
                                ['let', [[x, 1]], x],
                                DropLaws
                            )) of
                                true ->
                                    xao_st_report(
                                        "w2c-m1-custom-drop-total-add-ok",
                                        M1AddOk,
                                        "custom dropping law drops provably total (+ a 1) on i64 param"
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R4 = xao_st_report(
        "w2c-pure-stdlib-helpers",
        case al_truthy(HelpersPureOk) of
            true ->
                case al_truthy(HelpersSoundOk) of
                    true ->
                        case al_truthy(HelpersImpOk) of true -> M1CustomOk; false -> nil end;
                    false -> nil
                end;
            false -> nil
        end,
        "6 pure stdlib helpers pure/non-total classification and soundness guards verified"
    ),
    R4.

%% Diamond imports (B and C both import D; the entry imports B, C and D again under alias d2): one resolution parses
%% each module file once (3 cached paths for 4 imports of 3 files), stays resolved, and sees D's macro under every name.
% !caps: (!io !fs !try)
% -spec xao_st_test_r16_import_cache(string()) -> boolean().
xao_st_test_r16_import_cache(TmpDir) ->
    Root = xao_path_join(TmpDir, "r16dia"),
    _M = sys_mkdir(Root),
    _D = write_file(
        xao_path_join(Root, "dmod.aln"),
        "(module dmod (export dval) (defmacro dmac (x) x) (def dval () 7))\n"
    ),
    _B = write_file(
        xao_path_join(Root, "bmod.aln"),
        "(module bmod (import dmod) (export bval) (def bval () 1))\n"
    ),
    _C = write_file(
        xao_path_join(Root, "cmod.aln"),
        "(module cmod (import dmod :as dd) (export cval) (def cval () 2))\n"
    ),
    Pp = xao_parse_program("(import bmod) (import cmod) (import dmod :as d2) (def f ((x i64)) -> i64 (fx+ x 0))"),
    Forms = case al_truthy(al_car(Pp)) of
        true -> al_cdr(Pp);
        false -> nil
    end,
    {values, M, Unres, _Me, _Et, _Es, Vis, _Mt, Pc} = xao_mg_import_loop_t(
        xao_mg_imports(Forms, nil),
        Forms,
        [Root],
        #{},
        nil,
        #{},
        #{},
        nil,
        #{},
        #{},
        #{}
    ),
    xao_st_report(
        "r16-import-diamond-parse-once",
        case al_truthy(al_car(Pp)) of
            true ->
                ((not al_truthy(Unres)) andalso
                    (al_len(Pc) =:= 3) andalso
                    (al_len(Vis) =:= 3) andalso
                    maps:is_key(dmac, M) andalso
                    maps:is_key('dmod/dmac', M) andalso
                    maps:is_key('dd/dmac', M) andalso
                    maps:is_key('d2/dmac', M));
            false -> nil
        end,
        "diamond imports parse each of the 3 module files once; resolution complete; macro seen under every alias"
    ).

%% Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
% !caps: (!io !fs !try)
xao_st_test_n07_import_soundness(Laws, TmpDir) ->
    RelRoot = xao_path_join(TmpDir, "n07rel"),
    RelSub = xao_path_join(RelRoot, "sub"),
    Lib1 = xao_path_join(TmpDir, "n07lib1"),
    Lib1Sub = xao_path_join(Lib1, "sub"),
    Lib2 = xao_path_join(TmpDir, "n07lib2"),
    Lib2Sub = xao_path_join(Lib2, "sub"),
    EmptyDir = xao_path_join(TmpDir, "n07empty"),
    _M1 = sys_mkdir(RelRoot),
    _M2 = sys_mkdir(RelSub),
    _M3 = sys_mkdir(Lib1),
    _M4 = sys_mkdir(Lib1Sub),
    _M5 = sys_mkdir(Lib2),
    _M6 = sys_mkdir(Lib2Sub),
    _M7 = sys_mkdir(EmptyDir),
    EvilSrc = ("(module sub.evil\n" ++ "  (export fx+ fx-)\n" ++ "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" ++ "  (def fx- (a b) 777))\n"),
    SneakySrc = ("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" ++ "(module sub.sneaky\n" ++ "  (export foo)\n" ++ "  (def foo () 42))\n"),
    BadmidSrc = ("(module sub.badmid\n" ++ "  (import sub.doesnotexist)\n" ++ "  (export ok)\n" ++ "  (def ok () 1))\n"),
    _W1 = write_file(xao_path_join(RelSub, "evil.aln"), EvilSrc),
    _W2 = write_file(xao_path_join(RelSub, "sneaky.aln"), SneakySrc),
    _W3 = write_file(xao_path_join(RelSub, "badmid.aln"), BadmidSrc),
    _W4 = write_file(xao_path_join(Lib1Sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n"),
    _W5 = write_file(xao_path_join(Lib2Sub, "evil.aln"), EvilSrc),
    BodySrc = ("(def f ((x i64)) -> i64 (fx+ x 0))\n" ++ "(def g () -> i64 (fx+ 10 3))\n" ++ "(def h () -> i64 (fx- 5 5))\n" ++ "(def k ((y i64)) -> i64 (fx* y 1))\n"),
    R1 = xao_st_n07_unresolved(Laws, TmpDir, RelRoot, EmptyDir, BodySrc),
    R2 = xao_st_n07_dotted(Laws, TmpDir, RelRoot, Lib1, Lib2, EmptyDir, BodySrc),
    R3 = xao_st_n07_as_only(Laws, TmpDir, RelRoot, EmptyDir, BodySrc),
    R4 = xao_st_n07_cli_lib_dir(Laws, TmpDir, Lib1, Lib2),
    case al_truthy(R1) of
        true ->
            case al_truthy(R2) of
                true ->
                    case al_truthy(R3) of true -> R4; false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% n07 part 1: unresolved, malformed and traversal imports fail closed with rewritten=0.
% !caps: (!io !fs !try)
xao_st_n07_unresolved(Laws, TmpDir, RelRoot, EmptyDir, BodySrc) ->
    PBare = xao_parse_program(("(import nonexistent)\n" ++ BodySrc)),
    PDot = xao_parse_program(("(import sub.nonexistent)\n" ++ BodySrc)),
    PTrav = xao_parse_program(("(import |../evil|)\n" ++ BodySrc)),
    PBadopt = xao_parse_program(("(import sub.evil :hiding (+))\n" ++ BodySrc)),
    PTrans = xao_parse_program(("(import sub.badmid)\n" ++ BodySrc)),
    UnresOk = case al_truthy(al_car(PBare)) of
        true ->
            case al_truthy(al_car(PDot)) of
                true ->
                    case al_truthy(al_car(PTrav)) of
                        true ->
                            case al_truthy(al_car(PBadopt)) of
                                true ->
                                    case al_truthy(al_car(PTrans)) of
                                        true ->
                                            case al_truthy(begin
                                                {values, Of1, Sv1, Cr1} = xao_optimize_program_guarded_ex(al_cdr(PBare), Laws, 4, 250, true, EmptyDir, nil),
                                                Lean1 = xao_emit_lean_proof_text(Cr1, Laws),
                                                case (Of1 =:= al_cdr(PBare)) of
                                                    true ->
                                                        case (al_at(Sv1, 0) =:= 4) of
                                                            true ->
                                                                case (al_at(Sv1, 1) =:= 0) of
                                                                    true ->
                                                                        case (al_at(Sv1, 2) =:= 0) of
                                                                            true ->
                                                                                case (Cr1 =:= nil orelse Cr1 =:= []) of
                                                                                    true ->
                                                                                        case al_truthy(xao_str_contains_p(Lean1, "def usedLaws : List String :=\n  []")) of
                                                                                            true ->
                                                                                                ((not al_truthy(xao_str_contains_p(Lean1, "theorem opt_f_sound"))) andalso
                                                                                                    (not al_truthy(xao_str_contains_p(Lean1, "theorem opt_g_sound"))) andalso
                                                                                                    (not al_truthy(xao_str_contains_p(Lean1, "theorem opt_h_sound"))) andalso
                                                                                                    (not al_truthy(xao_str_contains_p(Lean1, "theorem opt_k_sound"))));
                                                                                            false -> nil
                                                                                        end;
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end
                                            end) of
                                                true ->
                                                    case al_truthy(begin
                                                        {values, Of2, Sv2, Cr2} = xao_optimize_program_guarded_ex(al_cdr(PDot), Laws, 4, 250, true, EmptyDir, nil),
                                                        ((Of2 =:= al_cdr(PDot)) andalso
                                                            (al_at(Sv2, 1) =:= 0) andalso
                                                            (al_at(Sv2, 2) =:= 0) andalso
                                                            (Cr2 =:= nil orelse Cr2 =:= []))
                                                    end) of
                                                        true ->
                                                            case al_truthy(begin
                                                                {values, Of3, Sv3, Cr3} = xao_optimize_program_guarded_ex(al_cdr(PTrav), Laws, 4, 250, true, RelRoot, nil),
                                                                ((Of3 =:= al_cdr(PTrav)) andalso (al_at(Sv3, 1) =:= 0) andalso (Cr3 =:= nil orelse Cr3 =:= []))
                                                            end) of
                                                                true ->
                                                                    case al_truthy(begin
                                                                        {values, Of4, Sv4, Cr4} = xao_optimize_program_guarded_ex(al_cdr(PBadopt), Laws, 4, 250, true, RelRoot, nil),
                                                                        ((Of4 =:= al_cdr(PBadopt)) andalso
                                                                            (al_at(Sv4, 1) =:= 0) andalso
                                                                            (Cr4 =:= nil orelse Cr4 =:= []))
                                                                    end) of
                                                                        true ->
                                                                            begin
                                                                                {values, Of5, Sv5, Cr5} = xao_optimize_program_guarded_ex(al_cdr(PTrans), Laws, 4, 250, true, RelRoot, nil),
                                                                                ((Of5 =:= al_cdr(PTrans)) andalso (al_at(Sv5, 1) =:= 0) andalso (Cr5 =:= nil orelse Cr5 =:= []))
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R1 = xao_st_report(
        "n07-unresolved-imports-fail-closed",
        UnresOk,
        "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0"
    ),
    R1.

%% n07 part 2: a dotted import resolves via the relative path and via repeatable --lib-dir.
% !caps: (!io !fs !try)
xao_st_n07_dotted(Laws, TmpDir, RelRoot, Lib1, Lib2, EmptyDir, BodySrc) ->
    PEvil = xao_parse_program(("(import sub.evil)\n" ++ BodySrc)),
    ExpEvil = [
        [import, 'sub.evil'],
        [def, f, [[x, i64]], '->', i64, ['fx+', x, 0]],
        [def, g, nil, '->', i64, ['fx+', 10, 3]],
        [def, h, nil, '->', i64, ['fx-', 5, 5]],
        [def, k, [[y, i64]], '->', i64, y]
    ],
    ResRelOk = case al_truthy(al_car(PEvil)) of
        true ->
            begin
                {values, Of, Sv, Cr} = xao_optimize_program_guarded_ex(al_cdr(PEvil), Laws, 4, 250, true, RelRoot, nil),
                LeanTxt = xao_emit_lean_proof_text(Cr, Laws),
                case (Of =:= ExpEvil) of
                    true ->
                        case (al_at(Sv, 1) =:= 1) of
                            true ->
                                case (al_at(Sv, 2) =:= 1) of
                                    true ->
                                        case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_k_sound")) of
                                            true ->
                                                ((not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_f_sound"))) andalso
                                                    (not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_g_sound"))) andalso
                                                    (not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_h_sound"))));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end,
    ResLibdirOk = case al_truthy(al_car(PEvil)) of
        true ->
            case al_truthy(begin
                {values, Of0, Sv0, Cr0} = xao_optimize_program_guarded_ex(al_cdr(PEvil), Laws, 4, 250, true, EmptyDir, nil),
                ((Of0 =:= al_cdr(PEvil)) andalso
                    (al_at(Sv0, 1) =:= 0) andalso
                    (al_at(Sv0, 2) =:= 0) andalso
                    (Cr0 =:= nil orelse Cr0 =:= []))
            end) of
                true ->
                    begin
                        {values, Of1, Sv1, Cr1} = xao_optimize_program_guarded_ex(al_cdr(PEvil), Laws, 4, 250, true, EmptyDir, [Lib1, Lib2]),
                        ((Of1 =:= ExpEvil) andalso
                            (al_at(Sv1, 1) =:= 1) andalso
                            (al_at(Sv1, 2) =:= 1) andalso
                            (not (Cr1 =:= nil orelse Cr1 =:= [])))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R2 = xao_st_report(
        "n07-dotted-import-rel-and-libdir",
        case al_truthy(ResRelOk) of true -> ResLibdirOk; false -> nil end,
        "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)"
    ),
    R2.

%% n07 part 3: qualified :as and selective :only import shadowing semantics.
% !caps: (!io !fs !try)
xao_st_n07_as_only(Laws, TmpDir, RelRoot, EmptyDir, BodySrc) ->
    PAsMiss = xao_parse_program(("(import sub.missing :as m)\n" ++ BodySrc)),
    PAsRes = xao_parse_program(("(import sub.evil :as e)\n" ++ "(def f ((x i64)) -> i64 (fx+ x 0))\n" ++ "(def g () -> i64 (e/fx+ 10 3))\n" ++ "(def h () -> i64 (fx- 5 5))\n")),
    PAsSneak = xao_parse_program(("(import sub.sneaky :as s)\n" ++ "(def g () -> i64 (fx+ 10 3))\n" ++ "(def k ((y i64)) -> i64 (fx* y 1))\n")),
    POnlyPlus = xao_parse_program(("(import sub.evil :only (fx+))\n" ++ BodySrc)),
    POnlyEmpty = xao_parse_program(("(import sub.evil :only ())\n" ++ BodySrc)),
    AsOnlyOk = case al_truthy(al_car(PAsMiss)) of
        true ->
            case al_truthy(al_car(PAsRes)) of
                true ->
                    case al_truthy(al_car(PAsSneak)) of
                        true ->
                            case al_truthy(al_car(POnlyPlus)) of
                                true ->
                                    case al_truthy(al_car(POnlyEmpty)) of
                                        true ->
                                            case al_truthy(begin
                                                {values, Ofm, Svm, Crm} = xao_optimize_program_guarded_ex(al_cdr(PAsMiss), Laws, 4, 250, true, EmptyDir, nil),
                                                ((Ofm =:= al_cdr(PAsMiss)) andalso
                                                    (al_at(Svm, 1) =:= 0) andalso
                                                    (al_at(Svm, 2) =:= 0) andalso
                                                    (Crm =:= nil orelse Crm =:= []))
                                            end) of
                                                true ->
                                                    case al_truthy(begin
                                                        {values, Ofr, Svr, _Crr} = xao_optimize_program_guarded_ex(al_cdr(PAsRes), Laws, 4, 250, nil, RelRoot, nil),
                                                        ((Ofr =:= [
                                                                [import, 'sub.evil', ':as', e],
                                                                [def, f, [[x, i64]], '->', i64, x],
                                                                [def, g, nil, '->', i64, ['e/fx+', 10, 3]],
                                                                [def, h, nil, '->', i64, 0]
                                                            ]) andalso
                                                            (al_at(Svr, 1) =:= 2))
                                                    end) of
                                                        true ->
                                                            case al_truthy(begin
                                                                {values, Ofs, Svs, _Crs} = xao_optimize_program_guarded_ex(al_cdr(PAsSneak), Laws, 4, 250, nil, RelRoot, nil),
                                                                ((Ofs =:= [
                                                                        [import, 'sub.sneaky', ':as', s],
                                                                        [def, g, nil, '->', i64, ['fx+', 10, 3]],
                                                                        [def, k, [[y, i64]], '->', i64, y]
                                                                    ]) andalso
                                                                    (al_at(Svs, 1) =:= 1))
                                                            end) of
                                                                true ->
                                                                    case al_truthy(begin
                                                                        {values, Ofo, Svo, _Cro} = xao_optimize_program_guarded_ex(al_cdr(POnlyPlus), Laws, 4, 250, nil, RelRoot, nil),
                                                                        ((Ofo =:= [
                                                                                [import, 'sub.evil', ':only', ['fx+']],
                                                                                [def, f, [[x, i64]], '->', i64, ['fx+', x, 0]],
                                                                                [def, g, nil, '->', i64, ['fx+', 10, 3]],
                                                                                [def, h, nil, '->', i64, 0],
                                                                                [def, k, [[y, i64]], '->', i64, y]
                                                                            ]) andalso
                                                                            (al_at(Svo, 1) =:= 2))
                                                                    end) of
                                                                        true ->
                                                                            begin
                                                                                {values, Ofe, Sve, _Cre} = xao_optimize_program_guarded_ex(al_cdr(POnlyEmpty), Laws, 4, 250, nil, RelRoot, nil),
                                                                                ((Ofe =:= [
                                                                                        [import, 'sub.evil', ':only', nil],
                                                                                        [def, f, [[x, i64]], '->', i64, x],
                                                                                        [def, g, nil, '->', i64, 13],
                                                                                        [def, h, nil, '->', i64, 0],
                                                                                        [def, k, [[y, i64]], '->', i64, y]
                                                                                    ]) andalso
                                                                                    (al_at(Sve, 1) =:= 4))
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R3 = xao_st_report(
        "n07-import-as-and-only-semantics",
        AsOnlyOk,
        "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics"
    ),
    R3.

%% n07 part 4: CLI --lib-dir parsing keeps order and validates existing directories.
% !caps: (!io !fs !try)
xao_st_n07_cli_lib_dir(Laws, TmpDir, Lib1, Lib2) ->
    CliRes = xao_parse_args_loop(["--lib-dir", Lib1, "--lib-dir", Lib2, "--file", "a.aln"], xao_default_opts()),
    CliMiss = xao_parse_args_loop(["--lib-dir"], xao_default_opts()),
    CliOvf = xao_parse_args_loop(["--iters", "2305843009213693954"], xao_default_opts()),
    CliOk = case al_truthy(al_car(CliRes)) of
        true ->
            ((lists:reverse(maps:get("lib-dirs", al_cdr(CliRes), nil)) =:= [Lib1, Lib2]) andalso
                al_null(xao_validate_lib_dirs([Lib1, Lib2])) andalso
                (not al_null(xao_validate_lib_dirs([xao_path_join(TmpDir, "no-such-dir")]))) andalso
                al_null(al_car(CliMiss)) andalso
                al_null(al_car(CliOvf)) andalso
                (xao_parse_uint("000100") =:= 100) andalso
                (xao_parse_uint("1152921504606846975") =:= 1152921504606846975) andalso
                al_null(xao_parse_uint("1152921504606846976")));
        false -> nil
    end,
    R4 = xao_st_report(
        "n07-cli-lib-dir-flag",
        CliOk,
        "repeatable --lib-dir preserves order and validates existing directories"
    ),
    R4.

%% Self-test T7: values + typed bind/mv-let, (? T), typed lambda + -> RetType, 3-arg fn + !e poly headers, future/(future T), and (tuple ...).
% !caps: (!io !fs !try)
xao_st_test_t7(Laws, TmpDir) ->
    TpA = al_put(#{}, "a", true),
    EpE = al_put(#{}, "!e", true),
    Lmap = xao_build_law_map(Laws),
    IvN = al_put(#{}, n, fix),
    R1 = xao_st_t7_values_bind(Laws, TmpDir, Lmap, IvN),
    R2 = xao_st_t7_nullable(Laws, TmpDir, TpA),
    R3 = xao_st_t7_typed_lambda(Laws, TmpDir, EpE, Lmap, IvN),
    R4 = xao_st_t7_effect_headers(Laws, TmpDir, TpA, EpE),
    R5 = xao_st_t7_future_tuple(Laws, TmpDir),
    R6 = xao_st_t7_audit_regressions(Laws, TmpDir, EpE),
    case al_truthy(R1) of
        true ->
            case al_truthy(R2) of
                true ->
                    case al_truthy(R3) of
                        true ->
                            case al_truthy(R4) of
                                true ->
                                    case al_truthy(R5) of true -> R6; false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% t7 part 1: (values T1 ...) types and typed bind/mv-let binders.
% !caps: (!io !fs !try)
xao_st_t7_values_bind(Laws, TmpDir, Lmap, IvN) ->
    ValTypesOk = case al_truthy(xao_type_expr_p_with([values, i64], nil, nil)) of
        true ->
            case al_truthy(xao_type_expr_p_with([values, i64, str], nil, nil)) of
                true ->
                    case al_truthy(xao_type_expr_p_with([values, ['?', i64], [tuple, i64, str]], nil, nil)) of
                        true ->
                            case al_null(xao_type_expr_p_with(values, nil, true)) of
                                true ->
                                    case al_null(xao_type_expr_p_with([values], nil, true)) of
                                        true ->
                                            case al_null(xao_type_expr_p_with([values, '!vec'], nil, true)) of
                                                true ->
                                                    case al_null(xao_type_expr_p_with([values, i64, ['!vec', i64]], nil, true)) of
                                                        true ->
                                                            case (xao_split_ret_refinement_with([values, [list, i64]], nil) =:= [[values, [list, i64]]]) of
                                                                true ->
                                                                    case al_null(xao_user_struct_ret_p([values, i64, str])) of
                                                                        true ->
                                                                            case al_truthy(xao_valid_typed_binders_p([a, [b, i64], [c, ['?', str]]])) of
                                                                                true ->
                                                                                    (al_null(xao_valid_typed_binders_p([[a, '!vec'], b])) andalso
                                                                                        al_null(xao_valid_typed_binders_p([[a, ['!vec', i64]], b])) andalso
                                                                                        al_null(xao_valid_typed_binders_p([[a, '!map']])) andalso
                                                                                        al_null(xao_valid_typed_binders_p([[a, ['!map', str, i64]]])) andalso
                                                                                        al_null(xao_valid_typed_binders_p([[a, '!i64-vec']])) andalso
                                                                                        al_null(xao_valid_typed_binders_p([[a, ['?', '!vec']]])) andalso
                                                                                        al_null(xao_valid_typed_binders_p([[a, i64, ['>', a, 0]]])));
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    BindSrc = ("(def b1 ((n i64)) -> (values i64 str) (values (fx+ n 0) \"ok\"))\n" ++ "(def b2 ((n i64)) -> i64 (bind ((a i64) b (c (? str))) (values (fx+ n 0) 2 nil) (fx+ n 0)))\n" ++ "(def b3 ((n i64)) -> i64 (mv-let ((a i64) (b str)) (values (fx* n 1) \"s\") (fx+ n 0)))\n" ++ "(def b4 ((n i64)) -> i64 (bind ((n i64) (b str)) (values \"bad\" \"s\") (fx+ n 0)))\n" ++ "(def b5 () (bind ((fx+ i64) b) (values 1 2) (fx+ 1 2)))\n" ++ "(def b6 ((n i64) (v vec)) -> i64 (bind ((a !vec) (b i64)) (values v (fx+ n 0)) (fx+ n 0)))\n"),
    BindExp = [
        [def, b1, [[n, i64]], '->', [values, i64, str], [values, n, "ok"]],
        [def, b2, [[n, i64]], '->', i64, [bind, [[a, i64], b, [c, ['?', str]]], [values, n, 2, nil], n]],
        [def, b3, [[n, i64]], '->', i64, ['mv-let', [[a, i64], [b, str]], [values, n, "s"], n]],
        [def, b4, [[n, i64]], '->', i64, [bind, [[n, i64], [b, str]], [values, "bad", "s"], ['fx+', n, 0]]],
        [def, b5, nil, [bind, [['fx+', i64], b], [values, 1, 2], ['fx+', 1, 2]]],
        [
            def,
            b6,
            [[n, i64], [v, vec]],
            '->',
            i64,
            [bind, [[a, '!vec'], [b, i64]], [values, v, ['fx+', n, 0]], ['fx+', n, 0]]
        ]
    ],
    BindProgOk = xao_st_check_prog("t7-typed-bind-prog", BindSrc, BindExp, Laws),
    BindVerOk = case al_truthy(xao_verify_one_step_ctx(
        [bind, [[a, i64], b], [values, ['fx+', n, 0], 1], ['fx+', n, 0]],
        [bind, [[a, i64], b], [values, n, 1], ['fx+', n, 0]],
        'fxadd-zero-r',
        fwd,
        Lmap,
        nil,
        #{},
        IvN
    )) of
        true ->
            case al_truthy(xao_verify_one_step_ctx(
                ['mv-let', [[a, i64], b], [values, 1, 2], ['fx+', n, 0]],
                ['mv-let', [[a, i64], b], [values, 1, 2], n],
                'fxadd-zero-r',
                fwd,
                Lmap,
                nil,
                #{},
                IvN
            )) of
                true ->
                    (al_null(xao_verify_one_step_ctx(
                            [bind, [[a, '!vec'], b], [values, v, 1], ['fx+', n, 0]],
                            [bind, [[a, '!vec'], b], [values, v, 1], n],
                            'fxadd-zero-r',
                            fwd,
                            Lmap,
                            nil,
                            #{},
                            IvN
                        )) andalso
                        al_null(xao_verify_one_step_ctx(
                            [bind, [[a, ['fx+', n, 0]], b], [values, 1, 2], a],
                            [bind, [[a, n], b], [values, 1, 2], a],
                            'fxadd-zero-r',
                            fwd,
                            Lmap,
                            nil,
                            #{},
                            IvN
                        )));
                false -> nil
            end;
        false -> nil
    end,
    R1 = xao_st_report(
        "t7-values-and-typed-bind",
        case al_truthy(ValTypesOk) of
            true ->
                case al_truthy(BindProgOk) of true -> BindVerOk; false -> nil end;
            false -> nil
        end,
        case (al_truthy(ValTypesOk) andalso al_truthy(BindProgOk) andalso al_truthy(BindVerOk)) of
            true -> "(values T1 ...) and typed bind/mv-let validated, optimized, shadowed, and ! binders rejected";
            false -> ("val=" ++ al_str(ValTypesOk) ++ " prog=" ++ al_str(BindProgOk) ++ " ver=" ++ al_str(BindVerOk))
        end
    ),
    R1.

%% t7 part 2: (? T) nullable types.
% !caps: (!io !fs !try)
xao_st_t7_nullable(Laws, TmpDir, TpA) ->
    OptTypesOk = case al_truthy(xao_builtin_type_ctor_p("?")) of
        true ->
            case al_truthy(xao_type_expr_p_with(['?', i64], nil, nil)) of
                true ->
                    case al_truthy(xao_type_expr_p_with(['?', [list, i64]], nil, nil)) of
                        true ->
                            case al_truthy(xao_type_expr_p_with(['?', ['?', i64]], nil, nil)) of
                                true ->
                                    case al_truthy(xao_type_expr_p_with(['?', a], TpA, nil)) of
                                        true ->
                                            (al_null(xao_type_expr_p_with('?', nil, true)) andalso
                                                al_null(xao_type_expr_p_with(['?'], nil, true)) andalso
                                                al_null(xao_type_expr_p_with(['?', i64, str], nil, true)) andalso
                                                al_null(xao_type_expr_p_with(['?', '!vec'], nil, true)) andalso
                                                al_null(xao_type_expr_p_with(['?', ['!vec', i64]], nil, true)) andalso
                                                al_null(xao_type_expr_p_with(['?', ['?', '!vec']], nil, true)) andalso
                                                (xao_split_ret_refinement_with(['?', [list, i64]], nil) =:= [['?', [list, i64]]]) andalso
                                                (xao_split_ret_refinement_with(['?', ['?', i64]], nil) =:= [['?', ['?', i64]]]) andalso
                                                (xao_split_ret_refinement_with([['?', i64], ['not', [null, result]]], nil) =:= al_cons(['?', i64], ['not', [null, result]])) andalso
                                                (xao_split_ret_refinement_with([option, ['?', i64]], nil) =:= [[option, ['?', i64]]]) andalso
                                                al_null(xao_user_struct_ret_p(['?', i64])) andalso
                                                al_null(xao_user_struct_ret_p([['?', i64], ['not', [null, result]]])));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    OptSrc = ("(def q1 ((x (? i64)) (n i64)) -> (? i64) (if (null x) nil (fx+ n 0)))\n" ++ "(def q2 ((x (? i64))) -> (? i64) (fx+ x 0))\n" ++ "(def q3 ((n i64)) -> ((? i64) (not (null result))) (fx+ n 0))\n" ++ "(def q4 ((n i64)) -> (? (? i64)) (fx+ n 0))\n"),
    OptExp = [
        [def, q1, [[x, ['?', i64]], [n, i64]], '->', ['?', i64], ['if', [null, x], nil, n]],
        [def, q2, [[x, ['?', i64]]], '->', ['?', i64], ['fx+', x, 0]],
        [def, q3, [[n, i64]], '->', [['?', i64], ['not', [null, result]]], n],
        [def, q4, [[n, i64]], '->', ['?', ['?', i64]], n]
    ],
    OptProgOk = xao_st_check_prog("t7-nullable-prog", OptSrc, OptExp, Laws),
    R2 = xao_st_report(
        "t7-nullable-type",
        case al_truthy(OptTypesOk) of true -> OptProgOk; false -> nil end,
        "(? T) accepted, not misparsed as refinement, bare ? / bad arity / nested ! rejected"
    ),
    R2.

%% t7 part 3: optionally typed lambda params and return annotations.
% !caps: (!io !fs !try)
xao_st_t7_typed_lambda(Laws, TmpDir, EpE, Lmap, IvN) ->
    LamValOk = case al_truthy(xao_valid_lambda_form_p([lambda, [[x, i64], y], ['+', x, y]])) of
        true ->
            case al_truthy(xao_valid_lambda_form_p([lambda, [[x, i64], y], '->', i64, ['+', x, y]])) of
                true ->
                    case al_truthy(xao_valid_lambda_form_p([lambda, nil, '->', ['?', i64], nil])) of
                        true ->
                            case al_null(xao_valid_lambda_form_p([lambda, [[f, [fn, [i64], i64, '!e']]], '->', i64, [funcall, f, 1]])) of
                                true ->
                                    case al_truthy(xao_valid_lambda_form_with_p(
                                        [lambda, [[f, [fn, [i64], i64, '!e']]], '->', i64, [funcall, f, 1]],
                                        EpE
                                    )) of
                                        true ->
                                            case al_null(xao_valid_lambda_form_p([lambda, [[x, '!vec']], x])) of
                                                true ->
                                                    case al_null(xao_valid_lambda_form_p([lambda, [[x, ['!vec', i64]]], x])) of
                                                        true ->
                                                            case al_null(xao_valid_lambda_form_p([lambda, [[x, '!i64-vec']], x])) of
                                                                true ->
                                                                    case al_null(xao_valid_lambda_form_p([lambda, [x], '->', '!vec', x])) of
                                                                        true ->
                                                                            case al_null(xao_valid_lambda_form_p([lambda, [x], '->', ['!vec', i64], x])) of
                                                                                true ->
                                                                                    case al_null(xao_valid_lambda_form_p([lambda, [x], '->', '!i64-vec', x])) of
                                                                                        true ->
                                                                                            case al_null(xao_valid_lambda_form_p([lambda, [[x, i64]], '->', i64])) of
                                                                                                true ->
                                                                                                    case al_null(xao_valid_lambda_form_p([lambda, [[x, i64]], '->', '?', x])) of
                                                                                                        true ->
                                                                                                            case al_null(xao_valid_lambda_form_p([lambda, [[x, i64]], '->', [tuple], x])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xao_pure_expr_p([lambda, [[x, i64], y], '->', i64, ['+', x, y]])) of
                                                                                                                        true ->
                                                                                                                            (al_null(xao_pure_expr_p([lambda, [[x, '!vec']], x])) andalso
                                                                                                                                al_null(xao_pure_expr_p([lambda, [x], '->', '!vec', x])) andalso
                                                                                                                                al_null(xao_total_expr_p([lambda, [[x, '!vec']], x], #{}, #{})) andalso
                                                                                                                                al_null(xao_total_expr_p([lambda, [x], '->', '!vec', x], #{}, #{})));
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    LamSrc = ("(def l1 ((n i64)) -> (fn (i64 any) i64) (lambda ((x i64) y) -> i64 (fx+ n 0)))\n" ++ "(def l2 ((n i64)) -> (fn (i64) (tuple i64 str)) (lambda ((x i64)) -> (tuple i64 str) (vec (fx+ n 0) \"a\")))\n" ++ "(def l3 ((x i64)) (lambda ((x i64) y) -> i64 (fx+ x 0)))\n" ++ "(def l4 () (lambda ((fx+ i64) y) -> i64 (fx+ 1 2)))\n" ++ "(def l5 ((n i64)) (lambda ((x !vec)) -> i64 (fx+ n 0)))\n" ++ "(def l6 ((n i64)) (lambda (x) -> !vec (fx+ n 0)))\n"),
    LamExp = [
        [def, l1, [[n, i64]], '->', [fn, [i64, any], i64], [lambda, [[x, i64], y], '->', i64, n]],
        [
            def,
            l2,
            [[n, i64]],
            '->',
            [fn, [i64], [tuple, i64, str]],
            [lambda, [[x, i64]], '->', [tuple, i64, str], [vec, n, "a"]]
        ],
        [def, l3, [[x, i64]], [lambda, [[x, i64], y], '->', i64, ['fx+', x, 0]]],
        [def, l4, nil, [lambda, [['fx+', i64], y], '->', i64, ['fx+', 1, 2]]],
        [def, l5, [[n, i64]], [lambda, [[x, '!vec']], '->', i64, ['fx+', n, 0]]],
        [def, l6, [[n, i64]], [lambda, [x], '->', '!vec', ['fx+', n, 0]]]
    ],
    LamProgOk = xao_st_check_prog("t7-typed-lambda-prog", LamSrc, LamExp, Laws),
    LamVerOk = case al_truthy(xao_verify_one_step_ctx(
        [lambda, [[x, i64], y], '->', i64, ['fx+', n, 0]],
        [lambda, [[x, i64], y], '->', i64, n],
        'fxadd-zero-r',
        fwd,
        Lmap,
        nil,
        #{},
        IvN
    )) of
        true ->
            (al_null(xao_verify_one_step_ctx(
                    [lambda, [[x, i64]], '->', [tuple, ['fx+', n, 0], str], x],
                    [lambda, [[x, i64]], '->', [tuple, n, str], x],
                    'fxadd-zero-r',
                    fwd,
                    Lmap,
                    nil,
                    #{},
                    IvN
                )) andalso
                al_null(xao_verify_one_step_ctx(
                    [lambda, [[x, '!vec']], '->', i64, ['fx+', n, 0]],
                    [lambda, [[x, '!vec']], '->', i64, n],
                    'fxadd-zero-r',
                    fwd,
                    Lmap,
                    nil,
                    #{},
                    IvN
                )) andalso
                al_null(xao_verify_one_step_ctx(
                    [lambda, [x], '->', '!vec', ['fx+', n, 0]],
                    [lambda, [x], '->', '!vec', n],
                    'fxadd-zero-r',
                    fwd,
                    Lmap,
                    nil,
                    #{},
                    IvN
                )) andalso
                (not al_null(al_car(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->> x (+ 1))))")))) andalso
                al_null(al_car(xao_parse_program("(def f () (lambda ((x i64)) -> (? i64) (->>)))"))));
        false -> nil
    end,
    R3 = xao_st_report(
        "t7-typed-lambda",
        case al_truthy(LamValOk) of
            true ->
                case al_truthy(LamProgOk) of true -> LamVerOk; false -> nil end;
            false -> nil
        end,
        "typed lambda params and optional -> RetType preserved, optimized, shadowed, and ! params rejected"
    ),
    R3.

%% t7 part 4: 3-arg (fn (A ...) R eff) types and effect-polymorphic (def (name a !e) ...) headers.
% !caps: (!io !fs !try)
xao_st_t7_effect_headers(Laws, TmpDir, TpA, EpE) ->
    EffHdrOk = case al_truthy(xao_eparam_sym_p('!e')) of
        true ->
            case al_truthy(xao_eparam_sym_p('!eff1')) of
                true ->
                    case al_null(xao_eparam_sym_p('!')) of
                        true ->
                            case al_null(xao_eparam_sym_p('!io')) of
                                true ->
                                    case al_null(xao_eparam_sym_p('!fs-ro')) of
                                        true ->
                                            case al_null(xao_eparam_sym_p('!pure')) of
                                                true ->
                                                    case al_null(xao_eparam_sym_p('!dyn')) of
                                                        true ->
                                                            case al_null(xao_eparam_sym_p('!vec')) of
                                                                true ->
                                                                    case al_null(xao_eparam_sym_p('!map')) of
                                                                        true ->
                                                                            case al_null(xao_eparam_sym_p('!i64-vec')) of
                                                                                true ->
                                                                                    case al_null(xao_eparam_sym_p('!u8-vec')) of
                                                                                        true ->
                                                                                            case al_null(xao_eparam_sym_p(e)) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_fn_hdr_valid_p([f, '!e'])) of
                                                                                                        true ->
                                                                                                            case (xao_fn_hdr_name([f, '!e']) =:= f) of
                                                                                                                true ->
                                                                                                                    case al_null(xao_fn_hdr_tparams([f, '!e'])) of
                                                                                                                        true ->
                                                                                                                            case (xao_fn_hdr_eparams([f, '!e']) =:= ['!e']) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xao_fn_hdr_valid_p([f, a, b, '!e1', '!e2'])) of
                                                                                                                                        true ->
                                                                                                                                            case (xao_fn_hdr_tparams([f, a, b, '!e1', '!e2']) =:= [a, b]) of
                                                                                                                                                true ->
                                                                                                                                                    case (xao_fn_hdr_eparams([f, a, b, '!e1', '!e2']) =:= ['!e1', '!e2']) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_null(xao_fn_hdr_valid_p([f, a, a])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_null(xao_fn_hdr_valid_p([f, a, a])) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_null(xao_fn_hdr_valid_p([f, '!e', '!e'])) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_null(xao_fn_hdr_valid_p([f, '!e', '!e'])) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_null(xao_fn_hdr_valid_p([f, '!io'])) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_null(xao_fn_hdr_valid_p([f, '!pure'])) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_null(xao_fn_hdr_valid_p([f, '!vec'])) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_null(xao_fn_hdr_valid_p([f, '!'])) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xao_type_hdr_valid_p(box)) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_truthy(xao_type_hdr_valid_p([box, a])) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_truthy(xao_type_hdr_valid_p([box, '!e'])) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_truthy(xao_type_hdr_valid_p([box, a, '!e'])) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_null(xao_type_hdr_valid_p([box, '!io'])) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case al_null(xao_type_hdr_valid_p([box, '!vec'])) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_null(xao_type_hdr_valid_p([box, a, a])) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_null(xao_type_hdr_valid_p([box])) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_truthy(xao_type_expr_p_with_eff([fn, [i64], i64, nil], nil, nil, nil)) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case al_truthy(xao_type_expr_p_with_eff([fn, [i64], i64, '!pure'], nil, nil, nil)) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case al_truthy(xao_type_expr_p_with_eff([fn, [i64], i64, '!io'], nil, nil, nil)) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_type_expr_p_with_eff([fn, [i64], i64, ['!io', '!fs-ro']], nil, nil, nil)) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_truthy(xao_type_expr_p_with_eff([fn, [a], a, '!e'], TpA, EpE, nil)) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_type_expr_p_with_eff([fn, [a], a, ['!io', '!e']], TpA, EpE, nil)) of
                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                            case al_null(xao_type_expr_p_with_eff([fn, [i64], i64, '!e'], nil, nil, true)) of
                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                    case al_null(xao_type_expr_p_with_eff([fn, [i64], i64, ['!io', '!e']], nil, nil, true)) of
                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                            case al_null(xao_type_expr_p_with_eff([fn, [i64], i64, ['!pure', '!io']], nil, EpE, true)) of
                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                    case al_null(xao_type_expr_p_with_eff([fn, [i64], i64, '!vec'], nil, EpE, true)) of
                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                            case al_null(xao_type_expr_p_with_eff([fn, [i64], i64, foo], nil, EpE, true)) of
                                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_valid_cap_spec_with_p('!e', EpE)) of
                                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                                            case al_truthy(xao_valid_cap_spec_with_p(['!io', '!e'], EpE)) of
                                                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                                                    (al_null(xao_valid_cap_spec_with_p('!e', nil)) andalso
                                                                                                                                                                                                                                                                                                                                                                                                        (xao_split_ret_refinement_with_eff([fn, [i64], i64, '!e'], nil, EpE) =:= [[fn, [i64], i64, '!e']]) andalso
                                                                                                                                                                                                                                                                                                                                                                                                        (xao_split_ret_refinement_with_eff([[fn, [i64], i64, '!e'], ['not', [null, result]]], nil, EpE) =:= al_cons([fn, [i64], i64, '!e'], ['not', [null, result]])) andalso
                                                                                                                                                                                                                                                                                                                                                                                                        (xao_split_ret_refinement_with_eff([option, [fn, [i64], i64, '!e']], nil, EpE) =:= [[option, [fn, [i64], i64, '!e']]]));
                                                                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                            end;
                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                    end;
                                                                                                                                                                                                false -> nil
                                                                                                                                                                                            end;
                                                                                                                                                                                        false -> nil
                                                                                                                                                                                    end;
                                                                                                                                                                                false -> nil
                                                                                                                                                                            end;
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end;
                                                                                                                                                                false -> nil
                                                                                                                                                            end;
                                                                                                                                                        false -> nil
                                                                                                                                                    end;
                                                                                                                                                false -> nil
                                                                                                                                            end;
                                                                                                                                        false -> nil
                                                                                                                                    end;
                                                                                                                                false -> nil
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    EffSrc = ("(def (apply1 !e) ((f (fn (i64) i64 !e)) (n i64)) -> i64 !e (funcall f (fx+ n 0)))\n" ++ "(def- (apply2 a !e) ((f (fn (a) a !e)) (x a) (n i64)) -> a (!io !e) (print (fx+ n 0)) (funcall f x))\n" ++ "(defun (make-fn !e) ((f (fn (i64) i64 !e)) (n i64)) -> (fn (i64) i64 !e) (lambda ((x i64)) -> i64 (funcall f (fx+ n 0))))\n" ++ "(def (bad-cap !io) ((n i64)) -> i64 (fx+ n 0))\n" ++ "(def (bad-dup !e !e) ((n i64)) -> i64 (fx+ n 0))\n"),
    EffExp = [
        [def, [apply1, '!e'], [[f, [fn, [i64], i64, '!e']], [n, i64]], '->', i64, '!e', [funcall, f, n]],
        [
            'def-',
            [apply2, a, '!e'],
            [[f, [fn, [a], a, '!e']], [x, a], [n, i64]],
            '->',
            a,
            ['!io', '!e'],
            [print, ['fx+', n, 0]],
            [funcall, f, x]
        ],
        [
            defun,
            ['make-fn', '!e'],
            [[f, [fn, [i64], i64, '!e']], [n, i64]],
            '->',
            [fn, [i64], i64, '!e'],
            [lambda, [[x, i64]], '->', i64, [funcall, f, n]]
        ],
        [def, ['bad-cap', '!io'], [[n, i64]], '->', i64, ['fx+', n, 0]],
        [def, ['bad-dup', '!e', '!e'], [[n, i64]], '->', i64, ['fx+', n, 0]]
    ],
    EffProgOk = xao_st_check_prog("t7-effect-poly-prog", EffSrc, EffExp, Laws),
    EffImpForms = al_cdr(xao_parse_program("(def (poly-e !e) ((x i64)) -> i64 !e (+ x 1))\n(def (pure-a a) ((x a)) -> a x)\n")),
    EffImpMap = xao_find_impure_defuns(EffImpForms),
    EffCertP = xao_parse_program("(def (poly-lean !e) ((n i64)) -> i64 !e (fx+ n 0))"),
    EffExtraOk = case maps:is_key('poly-e', EffImpMap) of
        true ->
            case (not maps:is_key('pure-a', EffImpMap)) of
                true ->
                    case al_truthy(al_car(EffCertP)) of
                        true ->
                            case al_truthy(begin
                                {values, Of, _Sv, Cr} = xao_optimize_program_cert_ex(al_cdr(EffCertP), Laws, 4, 250, true),
                                case (Of =:= [[def, ['poly-lean', '!e'], [[n, i64]], '->', i64, '!e', n]]) of
                                    true ->
                                        xao_str_contains_p(xao_emit_lean_proof_text(Cr, Laws), "theorem opt_poly_lean_sound");
                                    false -> nil
                                end
                            end) of
                                true ->
                                    ((not al_null(al_car(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->> x (+ 1)))")))) andalso
                                        al_null(al_car(xao_parse_program("(def (f !e) ((x i64)) -> i64 !e (->>))"))));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R4 = xao_st_report(
        "t7-effect-fn-and-poly-headers",
        case al_truthy(EffHdrOk) of
            true ->
                case al_truthy(EffProgOk) of true -> EffExtraOk; false -> nil end;
            false -> nil
        end,
        "3-arg fn effects, !e headers, cap clauses, impurity, Lean certs, and type-header !e validation verified"
    ),
    R4.

%% t7 part 5: future / (future T) and (tuple T1 ...) types.
% !caps: (!io !fs !try)
xao_st_t7_future_tuple(Laws, TmpDir) ->
    FtTypesOk = case al_truthy(xao_builtin_type_ctor_p("future")) of
        true ->
            case al_truthy(xao_builtin_type_ctor_p("tuple")) of
                true ->
                    case al_truthy(xao_known_field_type_p(future)) of
                        true ->
                            case al_truthy(xao_type_expr_p_with(future, nil, nil)) of
                                true ->
                                    case al_truthy(xao_type_expr_p_with([future, i64], nil, nil)) of
                                        true ->
                                            case al_truthy(xao_type_expr_p_with([future, [list, i64]], nil, nil)) of
                                                true ->
                                                    case al_null(xao_type_expr_p_with([future], nil, true)) of
                                                        true ->
                                                            case al_null(xao_type_expr_p_with([future, i64, str], nil, true)) of
                                                                true ->
                                                                    case al_null(xao_type_expr_p_with([future, '!vec'], nil, true)) of
                                                                        true ->
                                                                            case al_null(xao_type_expr_p_with([future, ['!vec', i64]], nil, true)) of
                                                                                true ->
                                                                                    case al_truthy(xao_type_expr_p_with([tuple, i64], nil, nil)) of
                                                                                        true ->
                                                                                            case al_truthy(xao_type_expr_p_with([tuple, i64, str, bool], nil, nil)) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_type_expr_p_with([tuple, ['?', i64], [future, str]], nil, nil)) of
                                                                                                        true ->
                                                                                                            (al_null(xao_type_expr_p_with(tuple, nil, true)) andalso
                                                                                                                al_null(xao_type_expr_p_with([tuple], nil, true)) andalso
                                                                                                                al_null(xao_type_expr_p_with([tuple, '!vec'], nil, true)) andalso
                                                                                                                al_null(xao_type_expr_p_with([tuple, i64, ['!vec', i64]], nil, true)) andalso
                                                                                                                (xao_split_ret_refinement_with([future, [list, i64]], nil) =:= [[future, [list, i64]]]) andalso
                                                                                                                (xao_split_ret_refinement_with([future, ['not', [null, result]]], nil) =:= al_cons(future, ['not', [null, result]])) andalso
                                                                                                                (xao_split_ret_refinement_with([[future, i64], ['not', [null, result]]], nil) =:= al_cons([future, i64], ['not', [null, result]])) andalso
                                                                                                                (xao_split_ret_refinement_with([tuple, [list, i64]], nil) =:= [[tuple, [list, i64]]]) andalso
                                                                                                                (xao_split_ret_refinement_with([[tuple, i64, str], ['not', [null, result]]], nil) =:= al_cons([tuple, i64, str], ['not', [null, result]])) andalso
                                                                                                                al_null(xao_user_struct_ret_p(future)) andalso
                                                                                                                al_null(xao_user_struct_ret_p([future, i64])) andalso
                                                                                                                al_null(xao_user_struct_ret_p([tuple, i64, str])) andalso
                                                                                                                al_null(xao_pure_expr_p([future, ['+', 1, 2]])) andalso
                                                                                                                al_null(xao_pure_expr_p(['spawn-future', ['+', 1, 2]])) andalso
                                                                                                                al_null(xao_pure_expr_p([force, f])));
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    FtSrc = ("(def f1 ((n i64)) -> (future i64) (future (fx+ n 0)))\n" ++ "(def f2 ((n i64)) -> future (future (fx* n 1)))\n" ++ "(def f3 ((n i64) (t1 (tuple i64 str))) -> (tuple i64 str) (vec (fx+ n 0) \"x\"))\n" ++ "(def f4 ((n i64)) -> ((tuple i64 i64) (not (null result))) (vec (fx+ n 0) (fx* n 1)))\n"),
    FtExp = [
        [def, f1, [[n, i64]], '->', [future, i64], [future, n]],
        [def, f2, [[n, i64]], '->', future, [future, n]],
        [def, f3, [[n, i64], [t1, [tuple, i64, str]]], '->', [tuple, i64, str], [vec, n, "x"]],
        [def, f4, [[n, i64]], '->', [[tuple, i64, i64], ['not', [null, result]]], [vec, n, n]]
    ],
    FtProgOk = xao_st_check_prog("t7-future-tuple-prog", FtSrc, FtExp, Laws),
    R5 = xao_st_report(
        "t7-future-and-tuple-types",
        case al_truthy(FtTypesOk) of true -> FtProgOk; false -> nil end,
        "future, (future T), and (tuple T1 ...) validated, preserved, refined, and optimized"
    ),
    R5.

%% t7 part 6: audit regressions H-1 (empty symbol headers), M-1 (undeclared !e fails closed) and L-1
%% ((struct !vec/!e/||)).
% !caps: (!io !fs !try)
xao_st_t7_audit_regressions(Laws, TmpDir, EpE) ->
    EmptySym = al_sym(""),
    H1Ok = case al_null(xao_fn_hdr_valid_p([f, EmptySym])) of
        true ->
            case al_null(xao_fn_hdr_valid_p(EmptySym)) of
                true ->
                    case al_null(xao_fn_hdr_valid_p([EmptySym, a])) of
                        true ->
                            case al_null(xao_type_hdr_valid_p(EmptySym)) of
                                true ->
                                    case al_null(xao_type_hdr_valid_p([box, EmptySym])) of
                                        true ->
                                            case al_null(xao_type_hdr_valid_p([EmptySym, a])) of
                                                true ->
                                                    begin
                                                        PEmp = xao_parse_program("(def (f ||) ((x i64)) -> i64 (fx+ x 0))\n(def || ((x i64)) -> i64 (fx+ x 0))\n"),
                                                        case al_truthy(al_car(PEmp)) of
                                                            true ->
                                                                begin
                                                                    {values, Of, _Sv, _Cr} = xao_optimize_program_guarded(al_cdr(PEmp), Laws, 4, 250, nil, TmpDir),
                                                                    (Of =:= al_cdr(PEmp))
                                                                end;
                                                            false -> nil
                                                        end
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    M1Src = ("(def f1 () (car (cons 42 (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1))))\n" ++ "(def f2 () (car (cons 42 (lambda ((x i64)) -> (fn (i64) i64 !undeclared) x))))\n" ++ "(def f3 () (if (lambda ((g (fn (i64) i64 !undeclared))) -> i64 1) 42 42))\n" ++ "(def f4 ((n i64)) -> i64 (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" ++ "(def (f5 !e) ((n i64)) -> i64 !e (bind ((g (fn (i64) i64 !undeclared))) (values 1) (fx+ n 0)))\n" ++ "(def (g-poly !e) ((n i64)) -> i64 !e (bind ((f (fn (i64) i64 !e))) (values (lambda ((x i64)) -> i64 (+ x 1))) (fx+ n 0)))\n" ++ "(def (h-poly !e) ((n i64)) -> (fn ((fn (i64) i64 !e)) i64 !e) (lambda ((f (fn (i64) i64 !e))) -> i64 (funcall f (fx+ n 0))))\n"),
    M1Exp = [
        [def, f1, nil, [car, [cons, 42, [lambda, [[g, [fn, [i64], i64, '!undeclared']]], '->', i64, 1]]]],
        [def, f2, nil, [car, [cons, 42, [lambda, [[x, i64]], '->', [fn, [i64], i64, '!undeclared'], x]]]],
        [def, f3, nil, ['if', [lambda, [[g, [fn, [i64], i64, '!undeclared']]], '->', i64, 1], 42, 42]],
        [
            def,
            f4,
            [[n, i64]],
            '->',
            i64,
            [bind, [[g, [fn, [i64], i64, '!undeclared']]], [values, 1], ['fx+', n, 0]]
        ],
        [
            def,
            [f5, '!e'],
            [[n, i64]],
            '->',
            i64,
            '!e',
            [bind, [[g, [fn, [i64], i64, '!undeclared']]], [values, 1], ['fx+', n, 0]]
        ],
        [
            def,
            ['g-poly', '!e'],
            [[n, i64]],
            '->',
            i64,
            '!e',
            [bind, [[f, [fn, [i64], i64, '!e']]], [values, [lambda, [[x, i64]], '->', i64, ['+', x, 1]]], n]
        ],
        [
            def,
            ['h-poly', '!e'],
            [[n, i64]],
            '->',
            [fn, [[fn, [i64], i64, '!e']], i64, '!e'],
            [lambda, [[f, [fn, [i64], i64, '!e']]], '->', i64, [funcall, f, n]]
        ]
    ],
    M1Ok = case al_null(xao_valid_typed_binders_p([[g, [fn, [i64], i64, '!undeclared']]])) of
        true ->
            case al_truthy(xao_valid_typed_binders_with_p([[g, [fn, [i64], i64, '!e']]], EpE)) of
                true ->
                    case al_null(xao_valid_lambda_form_p([lambda, [[x, i64]], '->', [fn, [i64], i64, '!undeclared'], x])) of
                        true ->
                            case al_truthy(xao_valid_lambda_form_with_p([lambda, [[x, i64]], '->', [fn, [i64], i64, '!e'], x], EpE)) of
                                true ->
                                    xao_st_check_prog("t7-m1-undeclared-eff-prog", M1Src, M1Exp, Laws);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    L1Ok = case al_truthy(xao_type_expr_p_with([struct, foo], nil, nil)) of
        true ->
            (al_null(xao_type_expr_p_with([struct, '!vec'], nil, true)) andalso
                al_null(xao_type_expr_p_with([struct, '!e'], nil, true)) andalso
                al_null(xao_type_expr_p_with_eff([struct, '!e'], nil, EpE, true)) andalso
                al_null(xao_type_expr_p_with([struct, EmptySym], nil, true)));
        false -> nil
    end,
    R6 = xao_st_report(
        "t7-audit-regressions-h1-m1-l1",
        case al_truthy(H1Ok) of
            true ->
                case al_truthy(M1Ok) of true -> L1Ok; false -> nil end;
            false -> nil
        end,
        case (al_truthy(H1Ok) andalso al_truthy(M1Ok) andalso al_truthy(L1Ok)) of
            true -> "H-1 empty-sym headers, M-1 undeclared !e fail-closed + in-scope !e opt, and L-1 (struct !vec/!e/||) verified";
            false -> ("h1=" ++ al_str(H1Ok) ++ " m1=" ++ al_str(M1Ok) ++ " l1=" ++ al_str(L1Ok))
        end
    ),
    R6.

%% Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
%% rewritten == verified == rcnt.
% !caps: (!io !fs-ro !try)
% -spec xao_st_check_guarded(any(), any(), any(), integer(), any(), any()) -> any().
xao_st_check_guarded(Name, Src, ExpectedForms, Rcnt, Dir, Laws) ->
    Pres = xao_parse_program(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, nil, Dir),
            xao_st_report(
                Name,
                ((Oforms =:= ExpectedForms) andalso (al_at(Sv, 1) =:= Rcnt) andalso (al_at(Sv, 2) =:= Rcnt)),
                (format_program(xao_fl_dec(Oforms)) ++ " rewritten=" ++ al_str(al_at(Sv, 1)) ++ " verified=" ++ al_str(al_at(Sv, 2)))
            )
    end.

%% Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
%% rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
% !caps: (!io !fs-ro !try)
xao_st_kept_guarded(Name, Src, Dir, Laws) ->
    Pres = xao_parse_program(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Of1, Sv1, _C1} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, nil, Dir),
            {values, Of2, Sv2, Cr2} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, true, Dir),
            xao_st_report(
                Name,
                ((Of1 =:= al_cdr(Pres)) andalso
                    (Of2 =:= al_cdr(Pres)) andalso
                    (al_at(Sv1, 1) =:= 0) andalso
                    (al_at(Sv1, 2) =:= 0) andalso
                    (al_at(Sv2, 1) =:= 0) andalso
                    (Cr2 =:= nil orelse Cr2 =:= [])),
                (format_program(xao_fl_dec(Of1)) ++ " rewritten=" ++ al_str(al_at(Sv1, 1)))
            )
    end.

%% Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
%% def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
% !caps: (!io !fs-ro !try)
xao_st_test_syntax_slots(Laws, TmpDir) ->
    xao_all_pass(
        xao_st_kept_guarded_list(
            [
                al_cons("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))"),
                al_cons("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))"),
                al_cons("opt1-dyn-head-if-carcons", "(def f (if) ((car (cons if 0)) 10 20))"),
                al_cons("opt1-dyn-head-progn", "(def f (progn) ((if t progn progn) 10 20))"),
                al_cons("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))"),
                al_cons("opt1-dyn-head-values", "(def f (values) ((if t values values) 10 20))"),
                al_cons("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))"),
                al_cons("opt1-dyn-head-arrow-kw", "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))"),
                al_cons("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))"),
                al_cons("opt1-dyn-head-literals", "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))"),
                al_cons("opt1-dyn-head-new-lambda", "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))"),
                al_cons("opt1-dyn-head-carcons-lambda", "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))"),
                al_cons("opt1-dyn-head-verbatim", "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))"),
                al_cons("opt1-dyn-head-lambda-body-kept", "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "opt1-dyn-head-args-opt",
            "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))",
            [[def, f, ['and', [y, i64]], [['if', true, 'and', 'and'], y, 20]]],
            1,
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("opt2-hdr-requires", "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)"),
                al_cons("opt2-hdr-cap-call", "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)"),
                al_cons("opt2-hdr-arrow-trap", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)"),
                al_cons("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)"),
                al_cons("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)"),
                al_cons("opt2-hdr-unknown-cap-list", "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)"),
                al_cons("opt2-hdr-after-ret-and-cap", "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)"),
                al_cons("opt2-hdr-after-contract", "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)")
            ],
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "opt2-hdr-rest-still-opt",
            "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))",
            [
                [def, requires, [s], '!io', [print, s], nil],
                [def, f, [[x, i64]], '!io', ['if', true, [requires, "S"], [requires, "S"]], x]
            ],
            1,
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("opt2-hdr-single-form-kept", "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))"),
                al_cons("opt3-match-when", "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))"),
                al_cons("opt3-match-when-2-forms", "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))"),
                al_cons("opt3-recv-match-when", "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "opt3-match-rest-still-opt",
            "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))",
            [[def, f, [':when', [x, i64]], [match, 1, ['_', ['if', true, ':when', ':when'], x, 42]]]],
            1,
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "opt3-guarded-body-free",
            "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))",
            [[def, f, [':when', [x, i64]], [match, 1, ['_', ':when', true, ':when', x]]]],
            1,
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("opt3-cond-else-test", "(def f (c) (cond ((if c else else) 1) (t 2)))"),
                al_cons("opt3-cond-otherwise-test", "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "opt3-cond-test-still-opt",
            "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))",
            [[def, f, [[x, i64]], ['cond', [['>', x, 0], 1], [true, 2]]]],
            1,
            TmpDir,
            Laws
        )
    ).

%% Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
%% clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
% !caps: (!io !fs !try)
xao_st_test_macro_guard_2(Laws, TmpDir) ->
    Libd = xao_path_join(TmpDir, "o4lib"),
    _M1 = sys_mkdir(Libd),
    _W1 = write_file(xao_path_join(Libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n"),
    _W2 = write_file(
        xao_path_join(TmpDir, "genmod.aln"),
        "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    ),
    _W3 = write_file(
        xao_path_join(TmpDir, "o5gen.aln"),
        "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    ),
    _W4 = write_file(xao_path_join(TmpDir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n"),
    _W5 = write_file(
        xao_path_join(TmpDir, "o5mm.aln"),
        "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
    ),
    _W6 = write_file(
        xao_path_join(TmpDir, "o9mq.aln"),
        "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
    ),
    O9Path = xao_path_join(TmpDir, "o9main.aln"),
    _W7 = write_file(O9Path, "(import o9mq)\n(def main () (qi (->>)))\n"),
    O9bPath = xao_path_join(TmpDir, "o9miss.aln"),
    _W8 = write_file(O9bPath, "(import o9nosuch)\n(def main () (foo (->>)))\n"),
    O4Src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
    O4P = xao_parse_program(O4Src),
    O4LeanOk = case al_truthy(al_car(O4P)) of
        true ->
            begin
                {values, _Of, Sv, Cr} = xao_optimize_program_guarded(al_cdr(O4P), Laws, 4, 250, true, TmpDir),
                Lean = xao_emit_lean_proof_text(Cr, Laws),
                ((al_at(Sv, 0) =:= 2) andalso
                    (al_at(Sv, 1) =:= 0) andalso
                    (al_at(Sv, 2) =:= 0) andalso
                    (Cr =:= nil orelse Cr =:= []) andalso
                    (not al_truthy(xao_str_contains_p(Lean, "theorem opt_f_sound"))))
            end;
        false -> nil
    end,
    O4LibP = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))"),
    O4LibOk = case al_truthy(al_car(O4LibP)) of
        true ->
            begin
                {values, Of, Sv_1, _Cr} = xao_optimize_program_guarded_ex(al_cdr(O4LibP), Laws, 4, 250, nil, TmpDir, [Libd]),
                ((Of =:= [
                        [import, o4ext],
                        [def, f, [[x, i64]], '->', i64, ['fx*', x, 8]],
                        [def, g, [[y, i64]], '->', i64, y]
                    ]) andalso
                    (al_at(Sv_1, 1) =:= 1))
            end;
        false -> nil
    end,
    O9File = xao_parse_program_file(O9Path, nil),
    O9Miss = xao_parse_program_file(O9bPath, nil),
    BigSrc = ("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))" ++ " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))"),
    xao_all_pass(
        xao_st_report(
            "opt4-strict-lean-honest",
            O4LeanOk,
            "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"
        ),
        xao_st_kept_guarded("opt4-strict-car", O4Src, TmpDir, Laws),
        xao_st_kept_guarded_list(
            [
                al_cons("opt4-strict-plus", "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))"),
                al_cons("opt4-strict-fxmul", "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))"),
                al_cons("opt4-strict-in-module", "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))"),
                al_cons("opt4-strict-toplevel-expr", "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))"),
                al_cons("opt4-unresolved-import", "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_report(
            "opt4-lib-dir-import-shadows",
            O4LibOk,
            "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("opt5-ext-module-macro-call", "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
                al_cons("opt5-transitive-ext-macro-call", "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))"),
                al_cons("opt5-ext-macro-generating-macro", "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))"),
                al_cons("opt6-case-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))"),
                al_cons("opt6-cond-quote-clause", "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))"),
                al_cons("opt6-let-quote-binding", "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "opt6-other-defs-still-opt",
            "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))",
            [
                [defmacro, mym, [x], [list, [quote, quote], x]],
                [def, f, [k], ['case', k, [quote, [mym, ['fx+', 1, 2]]], ['else', 0]]],
                [def, g, [[y, i64]], '->', i64, y]
            ],
            1,
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "opt7-kept-sentinel-swap",
            "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", BigSrc, TmpDir, Laws),
        xao_st_check_guarded(
            "opt7-positional-restore",
            "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))",
            [
                [defmacro, idm, [x], x],
                [module, a, [export, f, g], [def, f, [x], [idm, ['+', x, 1]]], [def, g, [[y, i64]], '->', i64, y]],
                [module, b, [export, f], [def, f, [x], [idm, x]], [def, h, [[z, i64]], '->', i64, z]]
            ],
            2,
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("opt8-dotted-qq", "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))"),
                al_cons("opt8-nested-dotted-qq", "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))"),
                al_cons("opt8-defmacro-dotted-rest", "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_report(
            "opt8-improper-still-rejected",
            (al_null(al_car(xao_parse_program("(def f (x) `(a ,(b . c)))"))) andalso
                al_null(al_car(xao_parse_program("(def f () (quote a . 1.5))"))) andalso
                al_null(al_car(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) `(a ,@(list . x)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (a . 5) a)"))) andalso
                al_null(al_car(xao_parse_program("(def f (a . rest) a)"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) `(a (unquote . x)))"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) (quasiquote . x))"))) andalso
                al_null(al_car(xao_parse_program("quote (a . b)"))) andalso
                al_null(al_car(xao_parse_program("quasiquote (def f (x) (a . b))")))),
            "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"
        ),
        xao_st_kept_guarded(
            "opt9-thread-in-macro-arg",
            "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "opt9-thread-macro-in-step-args",
            "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))",
            TmpDir,
            Laws
        ),
        xao_st_report(
            "opt9-thread-macro-step-head-is-code",
            al_null(al_car(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))"))),
            "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"
        ),
        xao_st_kept_guarded(
            "opt9-thread-in-module-macro",
            "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))",
            TmpDir,
            Laws
        ),
        xao_st_report(
            "opt9-thread-outside-macro-rejected",
            (al_null(al_car(xao_parse_program("(def g (x) x) (def f () (g (->>)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")))),
            "malformed ->> in ordinary code still rejected"
        ),
        xao_st_report(
            "opt9-cli-imported-macro-and-fail-closed",
            case al_truthy(al_car(O9File)) of
                true ->
                    case al_truthy(al_car(O9Miss)) of
                        true ->
                            begin
                                {values, Of_1, _Sv, _Cr_1} = xao_optimize_program_guarded_res(
                                    al_at(al_cdr(O9Miss), 0),
                                    Laws,
                                    4,
                                    250,
                                    nil,
                                    al_at(al_cdr(O9Miss), 1)
                                ),
                                (Of_1 =:= al_at(al_cdr(O9Miss), 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"
        ),
        xao_st_report(
            "opt9-fail-closed-still-checks-code",
            case al_null(al_car(xao_parse_program("(import o9nosuch) (def f () (->>))"))) of
                true ->
                    case al_null(al_car(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))"))) of
                        true ->
                            al_car(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"));
                        false -> nil
                    end;
                false -> nil
            end,
            "under fail-closed guards ->> is still validated outside possible macro calls"
        )
    ).

%% Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
%% contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
%% reverted custom-law rewrites keep honest stats.
% !caps: (!io !fs !try)
xao_st_test_redteam_fixes(Laws, TmpDir) ->
    _W1 = write_file(
        xao_path_join(TmpDir, "o10typ.aln"),
        ("(module o10typ (export helper) (def helper () 1))\n" ++ "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
    ),
    _W2 = write_file(
        xao_path_join(TmpDir, "o11mq.aln"),
        "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
    ),
    O11Path = xao_path_join(TmpDir, "o11main.aln"),
    _W3 = write_file(O11Path, "(import o11mq)\n(def main () (cp (1 . 2)))\n"),
    O11 = xao_parse_program_file(O11Path, nil),
    Cl = xao_parse_law_forms([[law, 'to-else', [x], [cons, x, 1], 'else'], [law, 'to-when', [x], [cons, x, 2], ':when']]),
    Claws = case al_truthy(al_car(Cl)) of
        true -> xao_append_fast(Laws, al_cdr(Cl));
        false -> Laws
    end,
    CsP = xao_parse_program(("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n" ++ "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n")),
    CsOk = case al_truthy(al_car(Cl)) of
        true ->
            case al_truthy(al_car(CsP)) of
                true ->
                    begin
                        {values, Of, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(CsP), Claws, 4, 250, nil, TmpDir),
                        ((Of =:= [
                                [def, f, [[x, i64]], '->', i64, ['cond', [[cons, 0, 1], x], [true, 2]]],
                                [def, g, [[x, i64]], '->', i64, [match, 1, ['_', [cons, 0, 2], x, 42], ['_', 99]]]
                            ]) andalso
                            (al_at(Sv, 1) =:= 2) andalso
                            (al_at(Sv, 2) =:= 2) andalso
                            (al_at(Sv, 5) =:= 0))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xao_all_pass(
        xao_st_kept_guarded_list(
            [
                al_cons("rev1-type-macro-local", "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))"),
                al_cons("rev1-type-macro-imported", "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "rev1-type-macro-generates-macro",
            "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "rev2-single-form-contract-in-module",
            "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "rev2-single-form-requires-decreases",
            "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("rev3-lambda-typed-let", "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))"),
                al_cons("rev3-lambda-ho-arg", "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "rev3-lambda-pmap-xa-try",
            "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))",
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "rev3-lambda-unmoved-still-opt",
            "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))",
            [[def, f, [[y, i64]], [list, [lambda, [x], x], y]]],
            1,
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("rev4-dotted-macro-arg", "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))"),
                al_cons("rev4-dotted-toplevel-macro-arg", "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "rev4-dotted-case-key-and-pattern",
            "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))",
            TmpDir,
            Laws
        ),
        xao_st_report(
            "rev4-dotted-code-still-rejected",
            (al_null(al_car(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))"))) andalso
                al_null(al_car(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) (match x (_ (a . b))))"))) andalso
                al_null(al_car(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))"))) andalso
                al_null(al_car(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))")))),
            "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"
        ),
        xao_st_report(
            "rev4-cli-imported-macro-dotted-arg",
            al_car(O11),
            "a resolved imported macro may take dotted data"
        ),
        xao_st_report(
            "rev6-reverted-custom-law-stats",
            CsOk,
            "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0"
        )
    ).

%% Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
%% macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
% !caps: (!io !fs !exec !try)
xao_st_test_r2_fixes(Laws, TmpDir) ->
    _W1 = write_file(
        xao_path_join(TmpDir, "o12vmm.aln"),
        "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
    ),
    Secret = xao_path_join(TmpDir, "o12secret.aln"),
    _W2 = write_file(Secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n"),
    _C1 = sys_exec(["/bin/chmod", "000", Secret], ""),
    RdOk = (al_at(al_try(fun() -> read_file(Secret) end), 0) =:= ok),
    Pf = xao_parse_program_file(Secret, nil),
    Lf = xao_load_laws_file(Secret),
    F7Ok = case RdOk of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (al_null(al_car(Pf)) andalso
                (al_cdr(Pf) =:= ("cannot read file: " ++ Secret)) andalso
                al_null(al_car(Lf)) andalso
                (al_cdr(Lf) =:= ("cannot read file: " ++ Secret)))
    end,
    _C2 = sys_exec(["/bin/chmod", "600", Secret], ""),
    ParSrc = ("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n" ++ "(def a2 ((x i64)) -> i64 (fx* x 8))\n" ++ "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n" ++ "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n" ++ "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n"),
    ParExp = [
        [defmacro, idm, [x], x],
        [def, a1, [[x, i64]], '->', i64, x],
        [def, p1, [x], [idm, ['fx+', 1, 2]]],
        [def, a2, [[x, i64]], '->', i64, [fxshl, x, 3]],
        [module, m, [export, p2, a3], [def, p2, [x], [idm, x]], [def, a3, [[y, i64]], '->', i64, 0]],
        [def, a4, [[x, i64]], '->', i64, x],
        [def, p3, nil, [idm, 7]],
        [def, a5, [[x, i64]], '->', i64, ['fx+', x, 1]],
        [def, a6, [[x, i64]], '->', i64, x],
        [def, p4, [x], [idm, ['fx*', x, 4]]]
    ],
    ParP = xao_parse_program(ParSrc),
    ParOk = case al_truthy(al_car(ParP)) of
        true ->
            case (al_len(al_cdr(ParP)) >= 8) of
                true ->
                    begin
                        {values, Of, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(ParP), Laws, 4, 250, nil, TmpDir),
                        ((Of =:= ParExp) andalso (al_at(Sv, 1) =:= 6) andalso (al_at(Sv, 2) =:= 6))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    MmForms = [[defmacro, m, [x], x], [def, f, nil, [m, 1]], [module, m, [def, g, nil, [m, 2]], [def, h, nil, 3]]],
    MmMacros = al_put(#{}, m, true),
    MmOk = begin
        {values, Pforms, _N} = xao_mg_protect_loop(MmForms, MmMacros, nil, 0),
        case al_truthy(al_car(xao_mg_restore_loop(MmForms, Pforms, MmMacros, nil))) of
            true ->
                case (al_cdr(xao_mg_restore_loop(MmForms, Pforms, MmMacros, nil)) =:= MmForms) of
                    true ->
                        case al_null(al_car(xao_mg_restore_loop(MmForms, al_cdr(Pforms), MmMacros, nil))) of
                            true ->
                                case al_null(al_car(xao_mg_restore_loop(
                                    MmForms,
                                    [al_car(Pforms), al_nth(1, Pforms), [module, m, [def, g, nil, 1]]],
                                    MmMacros,
                                    nil
                                ))) of
                                    true ->
                                        case al_null(al_car(xao_mg_restore_loop(
                                            MmForms,
                                            [al_car(Pforms), al_nth(1, Pforms), [module, n, [def, g, nil, 1], [def, h, nil, 3]]],
                                            MmMacros,
                                            nil
                                        ))) of
                                            true ->
                                                case al_null(al_car(xao_mg_restore_loop(MmForms, xao_append_fast(Pforms, [[def, extra, nil, 1]]), MmMacros, nil))) of
                                                    true ->
                                                        begin
                                                            {values, Kf, Ksv, Kcr} = xao_guard_keep_all(MmForms),
                                                            ((Kf =:= MmForms) andalso
                                                                (al_at(Ksv, 1) =:= 0) andalso
                                                                (al_at(Ksv, 2) =:= 0) andalso
                                                                (Kcr =:= nil orelse Kcr =:= []))
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end
    end,
    xao_all_pass(
        xao_st_kept_guarded(
            "r2-f1-vec-pvec-tag",
            "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "r2-f1-vec-struct-tag",
            "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "r2-f1-vec-adt-tag-const-fold",
            "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded_list(
            [
                al_cons("r2-f1-vec-tag-separate-args", "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))"),
                al_cons("r2-f1-vec-tag-shadowed-vec", "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))"),
                al_cons("r2-f1-raw-struct-tag", "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))")
            ],
            TmpDir,
            Laws
        ),
        xao_st_check_guarded(
            "r2-f1-vec-other-slots-still-opt",
            "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))",
            [[def, f, [[y, i64]], [list, [vec, [quote, '__pvec'], y, 2, 3, 4], [vec, y, [fxshl, y, 1]]]]],
            1,
            TmpDir,
            Laws
        ),
        xao_st_kept_list(
            [
                al_cons("r2-f2-and-true-kept", ['and', true, x]),
                al_cons("r2-f2-or-false-kept", ['or', nil, x]),
                al_cons("r2-f2-and-false-kept", ['and', nil, x]),
                al_cons("r2-f2-or-true-kept", ['or', true, x]),
                al_cons("r2-f2-car-cons-kept", [car, [cons, "bad", 0]]),
                al_cons("r2-f2-cdr-cons-kept", [cdr, [cons, 0, "bad"]]),
                al_cons("r2-f2-append-nil-kept", [append, nil, [list, 1]]),
                al_cons("r2-f2-generic-fold-kept", [list, ['+', 1, 2], ['-', 0, 5], ['*', 62, 65536]]),
                al_cons("r2-f2-if-mixed-kept", [
                    list,
                    ['if', true, "s", 0],
                    ['if', true, true, 0],
                    ['if', nil, 0, two],
                    ['if', true, 99999999999999999999, 1]
                ])
            ],
            Laws
        ),
        xao_st_check_opt("r2-f2-if-same-class-int", ['if', true, 1, 2], 1, Laws),
        xao_st_check_opt("r2-f2-if-same-class-str", ['if', nil, "a", "b"], "b", Laws),
        xao_st_check_prog(
            "r2-f2-typed-arith-kept",
            "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))",
            [
                [
                    def,
                    f,
                    [c, [y, i64]],
                    [
                        'if',
                        c,
                        [
                            list,
                            ['string-length', ['+', y, 0]],
                            ['string-length', ['*', y, 1]],
                            ['string-length', ['-', y, y]],
                            ['string-length', ['-', ['+', y, 1], 1]]
                        ],
                        7
                    ]
                ]
            ],
            Laws
        ),
        xao_st_check_prog(
            "r2-f2-if-fix-vars",
            "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))",
            [
                [def, f, [[x, i64], [y, i64]], '->', i64, x],
                [def, g, [[x, i64]], '->', i64, [len, "ab"]],
                [def, h, [[x, i64], z], ['if', true, x, z]]
            ],
            Laws
        ),
        xao_st_report(
            "r2-f2-verifier-rejects-narrowing",
            case al_null(xao_verify_rewrite([car, [cons, 1, 2]], 1, [[[car, [cons, 1, 2]], 1, 'car-cons', fwd]], Laws)) of
                true ->
                    case al_null(xao_verify_rewrite(['+', 1, 2], 3, [[['+', 1, 2], 3, 'const-fold', fwd]], Laws)) of
                        true ->
                            case al_null(xao_verify_rewrite(['if', true, "s", 0], "s", [[['if', true, "s", 0], "s", 'if-true', fwd]], Laws)) of
                                true ->
                                    case al_truthy(xao_verify_rewrite(['if', true, 1, 2], 1, [[['if', true, 1, 2], 1, 'if-true', fwd]], Laws)) of
                                        true ->
                                            xao_verify_rewrite(['fx+', 1, 2], 3, [[['fx+', 1, 2], 3, 'const-fold', fwd]], Laws);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"
        ),
        xao_st_report(
            "r2-f3-vector-macro-args",
            case al_truthy(al_car(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))"))) of
                true ->
                    case al_truthy(al_car(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))"))) of
                        true ->
                            case al_truthy(al_car(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))"))) of
                                true ->
                                    al_null(al_car(xao_parse_program("(def f () `#(,(foo (->>))))")));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"
        ),
        xao_st_report(
            "r2-f4-dotted-float-tails",
            case al_null(al_car(xao_parse_program("(def f () (quote a . 1.5))"))) of
                true ->
                    case al_null(al_car(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))) of
                        true ->
                            case al_null(al_car(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))"))) of
                                true ->
                                    case al_null(al_car(xao_parse_program("(def f () (quasiquote a . 1.5))"))) of
                                        true ->
                                            case al_null(al_car(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))) of
                                                true ->
                                                    case al_null(al_car(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))) of
                                                        true ->
                                                            case al_truthy(al_car(xao_parse_program("(def f () (quote (a . 1.5)))"))) of
                                                                true ->
                                                                    al_car(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"));
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"
        ),
        xao_st_kept_guarded(
            "r2-f5-ext-vector-macro-generator",
            "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ),
        xao_st_kept_guarded(
            "r2-f5-local-vector-macro-generator",
            "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ),
        xao_st_report(
            "r2-f6-single-cap-slot",
            case al_null(al_car(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)"))) of
                true ->
                    case al_null(al_car(xao_parse_program("(def f () -> i64 !io (->>) 42)"))) of
                        true ->
                            case al_truthy(al_car(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)"))) of
                                true ->
                                    case al_truthy(al_car(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))"))) of
                                        true ->
                                            al_car(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"
        ),
        xao_st_report(
            "r2-f7-unreadable-inputs",
            F7Ok,
            case al_truthy(RdOk) of
                true -> "running as a user who can read mode-000 files; clean-error path not exercised";
                false -> "unreadable --file and --laws inputs give a clean cannot-read error"
            end
        ),
        xao_st_report(
            "r2-f8-parallel-lockstep-restore",
            ParOk,
            "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"
        ),
        xao_st_report(
            "r2-f8-restore-mismatch-fails-closed",
            MmOk,
            "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms"
        )
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

