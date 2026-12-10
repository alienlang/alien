% [Alien pure view (erlang) | 95 fns, 0 structs | 61 effectful]
% effects: sys-exec=23, spawn=11
-module(alien_mod).
-export([xat_run_ir_gas/5, xat_run_ir_opcodes/2, xat_parity_lisp_src/0, xat_verify_parity_bin/3, xat_phase1_finish/4, xat_run_phase1/2, xat_run_phase2/2, xat_json_unesc_loop/4, xat_extract_h2_prose/1, xat_run_phase3/3, xat_p3_codegen_src/0, xat_p3_gc_src/0, xat_p3_bt_src/0, xat_run_phase4_part1/3, xat_run_phase4_part2/2, xat_run_phase4_part3/2, xat_run_phase4_part4/2, xat_p4g_src/0, xat_p4g_run/5, xat_p4g_stack/4, xat_p4g_flags/1, xat_p4g_files/2, xat_p4g_trace/4, xat_run_phase4_part5/3, xat_run_phase4/2, xat_p5_dialect_src/1, xat_check_p5_calls/5, xat_run_phase5_dialect/3, xat_check_pure_rejects/3, xat_run_phase5_tools/2, xat_p5_actors_src/0, xat_tcp_n1_worker/3, xat_tcp_pair_run/5, xat_check_p5_actor_captures/1, xat_run_phase5_actors_tcp/3, xat_sec_net_hexd/1, xat_sec_net_hex4/1, xat_sec_net_src/0, xat_sec_net_argv/4, xat_sec_net_srv_worker/3, xat_sec_net_idle_worker/2, xat_sec_net_inject/1, xat_sec_net_client/4, xat_sec_net_eval_client/5, xat_sec_net_battery/3, xat_sec_net_all_in/2, xat_sec_net_wait_listen/2, xat_sec_net_have_all/2, xat_sec_net_collect/2, xat_sec_net_srv_ok/2, xat_sec_net_neg/3, xat_sec_net_pos/3, xat_sec_net_run/3, xat_sec_kat_src/0, xat_sec_kat_expect_lens_loop/2, xat_sec_kat_rep/2, xat_sec_kat_all/4, xat_sec_kat_run/3, xat_sec_net_be16/1, xat_sec_net_fake_head/1, xat_sec_net_fake_tail0/0, xat_sec_net_fake_tail1/0, xat_sec_net_mk_fake/5, xat_sec_net_esc_loop/4, xat_sec_net_chat/2, xat_sec_net_frame/0, xat_sec_net_timed_client/6, xat_sec_net_hs_checks/11, xat_sec_net_hs/3, xat_p5_find_def/2, xat_check_p5_jit_callback/1, xat_run_phase5/2, xat_verify_os_builtins/1, xat_forward_child_skips/2, xat_verify_eval_bin/2, xat_verify_linker_bin/3, xat_replace_first/3, xat_xm_link_argv/5, xat_xm_link/7, xat_xm_run/4, xat_xm_reject/7, xat_xm_a0/0, xat_xm_b/0, xat_verify_linker_xmod/3, xat_verify_cli_bin/3, xat_run_phase6/2, xat_p7_v2_src/0, xat_check_p7_calls/2, xat_run_phase7/2, xat_p8_o2_src/0, xat_verify_cli_o2/5, xat_run_phase8/2, xat_p9_types_src/0]).

%% Emit GAS assembly for the direct IR opcode test, assemble/link with `as`/`ld`, run it, and check `ldd`/`objdump`.
% !caps: (!io !fs !exec)
xat_run_ir_gas(Comp, ArgsS, SP, OP, GasBin) ->
    xat_bind_ok(
        ok1(out1, err1),
        xat_exec_check(
            [Comp, "--call", "xa-emit-gas", "--args", ArgsS, "--raw", "--out", SP],
            "",
            "Phase1 IR xa-emit-gas"
        ),
        xat_bind_ok(
            ok2(out2, err2),
            xat_exec_check([xat_which("as"), "--64", SP, "-o", OP], "", "Phase1 IR as"),
            xat_bind_ok(
                ok3(out3, err3),
                xat_exec_check([xat_which("ld"), OP, "-o", GasBin], "", "Phase1 IR ld"),
                begin
                    Rg = sys_exec([GasBin], ""),
                    case (not ((al_car(Rg) =:= 42) andalso (al_car(al_cdr(Rg)) =:= "OK:385\n"))) of
                        true -> ("Phase1 IR GAS bad result rc=" ++ al_str(al_car(Rg)) ++ " out=" ++ al_car(al_cdr(Rg)));
                        false -> xat_first_err([xat_check_ldd_static(GasBin, "IR GAS"), xat_check_objdump_gas(GasBin, "IR GAS")])
                    end
                end
            )
        )
    ).

%% Run the direct IR opcode suite on both GAS (when available) and direct ELF64 backends, asserting rc=42 and `OK:385`.
% !caps: (!io !fs !exec)
xat_run_ir_opcodes(Comp, Td) ->
    ArgsS = xat_ir_test_args_str(),
    SP = xat_path_join(Td, "ir_op.s"),
    OP = xat_path_join(Td, "ir_op.o"),
    GasBin = xat_path_join(Td, "ir_op_gas"),
    ElfBin = xat_path_join(Td, "ir_op_elf"),
    case case al_truthy(xat_gas_available()) of
        true -> xat_run_ir_gas(Comp, ArgsS, SP, OP, GasBin);
        false ->
            xat_skip(
                case (xat_which("as") =:= "") of
                    true -> "as";
                    false -> "ld"
                end,
                "Phase1 IR GAS backend (as/ld)",
                Td
            )
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xat_bind_ok(
                ok4(out4, err4),
                xat_exec_check(
                    [Comp, "--call", "xa-emit-elf-packed", "--args", ArgsS, "--out-elf", ElfBin],
                    "",
                    "Phase1 IR xa-emit-elf-packed"
                ),
                begin
                    Re = sys_exec([ElfBin], ""),
                    case (not ((al_car(Re) =:= 42) andalso (al_car(al_cdr(Re)) =:= "OK:385\n"))) of
                        true -> ("Phase1 IR ELF64 bad result rc=" ++ al_str(al_car(Re)) ++ " out=" ++ al_car(al_cdr(Re)));
                        false -> xat_first_err([xat_check_ldd_static(ElfBin, "IR ELF64"), xat_check_objdump_elf(ElfBin, "IR ELF64")])
                    end
                end
            )
    end.

%% Return the Phase 1 Lisp workload covering mutual/8-arg/higher-order TCO, closures, BigInt divmod, inlining, builtins, and Cheney GC.
xat_parity_lisp_src() ->
    string_join(
        [
            "(defun g-pairs () '((alpha . 1) (beta . \"two\") (gamma 3 4)))",
            "(defun sum-to (n acc) (if (<= n 0) acc (sum-to (- n 1) (+ acc n))))",
            "(defun even-p (n) (if (= n 0) t (odd-p (- n 1))))",
            "(defun odd-p (n) (if (= n 0) nil (even-p (- n 1))))",
            "(defun mut-a (n acc) (if (<= n 0) acc (mut-b (- n 1) acc 1)))",
            "(defun mut-b (n acc step) (if (<= n 0) acc (mut-c (- n 1) (+ acc step) step 2)))",
            "(defun mut-c (n acc s1 s2) (if (<= n 0) acc (mut-a (- n 1) (+ acc s2))))",
            "(defun sum8 (a b c d e f g h) (if (<= a 0) (+ b c d e f g h) (sum8 (- a 1) (+ b 1) c d e f g (+ h 2))))",
            "(defun make-acc (start) (let ((x start)) (list (lambda (d) (+ x d)) (lambda () (let ((inner (lambda (k) (+ x k)))) (funcall inner 10))))))",
            "(defun test-closures () (let* ((pair (make-acc 5)) (inc (car pair)) (bump (cadr pair)) (a (funcall inc 3)) (b (funcall bump)) (c (apply inc (list 2)))) (list a b c)))",
            "(defun test-forms () (let ((x 10) (y 20)) (let ((x y) (y x)) (let* ((z (+ x y)) (w (* z 2))) (let ((t 42)) (list x y z w t (cond ((= 1 2) 'no) ((= 2 2) 'yes) (t 'other)) (and 1 2 3) (and 1 nil 3) (or nil nil 99 100) (or nil nil) (progn (+ 100 7) (+ 100 7))))))))",
            "(defun test-rec-catch-loop (i n acc) (if (< i n) (let ((acc1 (cons i acc)) (i1 (+ i 1))) (if (= i1 15) (return-val (list 'early i1 (length acc1))) (test-rec-catch-loop i1 n acc1))) (list 'done i (length acc))))",
            "(defun test-rec-catch (n) (catch-return (test-rec-catch-loop 0 n nil)))",
            "(defun test-divmod () (let ((big1 (+ (* 100000000000000000000 100000000000000000000) 7)) (big2 (+ 100000000000000000000 3)) (m17 -17) (m16 -16) (m1 -1) (p4294 4294967297)) (list (/ m17 5) (mod m17 5) (/ -15 5) (mod -15 5) (/ 17 -5) (mod 17 -5) (/ -17 -5) (mod -17 -5) (/ m17 8) (mod m17 8) (/ m16 8) (mod m16 8) (/ m1 16) (mod m1 16) (/ m1 4294967296) (mod m1 4294967296) (/ p4294 4294967296) (mod p4294 4294967296) (/ m1 1) (mod m1 1) (* 1000000000000000000 1000) (/ big1 16) (mod big1 16) (/ (- big1) 4294967296) (mod (- big1) 4294967296) (/ (- big1) 997) (mod (- big1) 997) (/ big1 big2) (mod big1 big2) (/ (- big1) big2) (mod (- big1) big2) (/ big1 (- big2)) (mod big1 (- big2)) (/ (- big1) (- big2)) (mod (- big1) (- big2)))))",
            "(defun leaf-get3 (r) (nth 3 r))",
            "(defun leaf-cmp3 (a b c) (if (and (< a b) (<= b c)) 'sorted 'unsorted))",
            "(defun leaf-ch (s i) (char-code (string-ref s i)))",
            "(defun test-opt-edges () (let ((xs '(10 20 30 40 50 60 70 80)) (s1 (string-append \"ab\" \"c\")) (s2 (string-append \"ab\" \"d\")) (e0 (substring \"hi\" 1 1))) (list (leaf-get3 xs) (leaf-get3 '(1 2)) (leaf-get3 nil) (leaf-get3 99) (nth 0 xs) (nth 7 xs) (nth 7 '(1 2)) (nth 0 nil) (leaf-cmp3 1 2 3) (leaf-cmp3 3 2 1) (leaf-ch \"Hello\" 0) (leaf-ch \"Hello\" -1) (char-code (string-ref \"XYZ\" 2)) (string-ref \"XYZ\" 0) (string-ref \"XYZ\" -1) (if (equal s1 \"abc\") 1 0) (if (equal s2 \"abc\") 1 0) (if (equal 42 \"abc\") 1 0) (if (equal e0 \"\") 1 0) (if (equal \"x\" \"\") 1 0) (if (equal (string-ref \"abc\" 1) \"b\") 1 0) (if (equal (string-ref \"abc\" 1) \"c\") 1 0) (if (not (null (pairp xs))) 'yes 'no) (list 1 2 3 4 5 6))))",
            "(defun fact-tail (n acc) (if (<= n 1) acc (fact-tail (- n 1) (* acc n))))",
            "(defun test-builtins () (let* ((xs (list 1 2 3 4 5)) (rev (reverse xs)) (app (append '(a b) '(c) '(d e))) (al '((k1 . 10) (\"k2\" . 20) ((1 2) . 30))) (big-ov (+ 1152921504606846975 1)) (demoted (- big-ov 1))) (list (car '(9 8)) (cdr '(9 8)) (cadr '(9 8 7)) (cddr '(9 8 7)) (caar '((5) 6)) (cdar '((5 . 6) 7)) (null nil) (null 0) (not nil) (not t) (pairp '(1)) (symbolp 'foo) (symbolp t) (symbolp nil) (stringp \"hi\") (numberp 42) (numberp (fact-tail 50 1)) (functionp sum-to) (functionp +) (eq 'foo (string-to-symbol \"FOO\")) (eq t (string-to-symbol \"T\")) (equal '((1 \"a\") . 2) (cons (list 1 (string-append \"a\" \"\")) 2)) (length xs) (length \"hello\") (nth 2 xs) (elt xs 3) (elt \"abcd\" 2) rev app (assoc \"k2\" al) (assoc '(1 2) al) (member 3 xs) (string-length \"hello\") (string-ref \"hello\" 1) (substring \"hello world\" 2 7) (string-append \"a\" \"b\" \"c\" \"d\") (string-downcase \"HeLLo!\") (char-code \"A\") (symbol-to-string 'hello) (symbol-to-string nil) (symbol-to-string t) (string-to-number \"-123456789012345678901234567890\") (number-to-string -98765432109876543210987654321) (apply + '(10 20 30 40)) (apply string-append \"x\" '(\"y\" \"z\")) (format-sexp '(a (quote b) \"hi\\n\" (1 . 2))) (= demoted 1152921504606846975) (g-pairs))))",
            "(defun ho-loop (fn n acc) (if (<= n 0) acc (funcall fn fn (- n 1) (+ acc 1))))",
            "(defun test-ho-tco (n) (let ((step (lambda (self k a) (if (<= k 0) a (funcall self self (- k 1) (+ a 2)))))) (ho-loop step n 0)))",
            "(defun inl-val () 100)",
            "(defun inl-add-g (a) (+ a (inl-val)))",
            "(defun inl-in-range (n lo hi) (and (>= n lo) (<= n hi)))",
            "(defun inl-nested (x) (let ((y (* x 3))) (+ (inl-add-g y) 1)))",
            "(defun inl-hygiene (x) (let ((a 999)) (list a (inl-add-g x))))",
            "(defun check-dm-one (n) (list (/ n 1) (mod n 1) (/ n 2) (mod n 2) (/ n 3) (mod n 3) (/ n 5) (mod n 5) (/ n 6) (mod n 6) (/ n 7) (mod n 7) (/ n 10) (mod n 10) (/ n 26) (mod n 26) (/ n 997) (mod n 997) (/ n 1000000007) (mod n 1000000007)))",
            "(defun check-dm-loop (ns acc) (if (null ns) (reverse acc) (check-dm-loop (cdr ns) (cons (check-dm-one (car ns)) acc))))",
            "(defun test-pass2-opt () (let ((a (list 1 2 3)) (b (string-append \"hi\" \"jit\")) (dm (check-dm-loop (list 0 1 -1 3 -3 5 -5 6 -6 7 -7 10 -10 26 -26 997 -997 1000000007 -1000000007 1152921504606846975 -1152921504606846976 1152921504606846976 -1152921504606846977) nil))) (list (if (inl-in-range 20 5 50) (list b a (inl-nested 20) (inl-hygiene 20)) 'oob) (if (inl-in-range 2 5 50) 'in 'out) dm)))",
            "(defun gc-build (n acc) (if (<= n 0) acc (gc-build (- n 1) (cons n acc))))",
            "(defun gc-churn (n) (if (<= n 0) 0 (progn (cons n nil) (gc-churn (- n 1)))))",
            "(defun gc-sum (xs acc) (if (null xs) acc (gc-sum (cdr xs) (+ acc (car xs)))))",
            "(defun gc-torture (live-n junk-n) (let ((live (gc-build live-n nil))) (gc-churn junk-n) (gc-sum live 0)))",
            "(defun run-all-parity () (list (sum-to 10000 0) (even-p 10000) (odd-p 10001) (mut-a 9000 0) (sum8 500 1 2 3 4 5 6 7) (test-closures) (test-forms) (test-rec-catch 50) (test-divmod) (test-opt-edges) (fact-tail 100 1) (test-builtins) (test-ho-tco 5000) (test-pass2-opt)))"
        ],
        "\n"
    ).

%% Validate a compiled Phase 1 parity binary: static/objdump checks, 64KB GC stats, 1M/300k/200k TCO runs, and GC torture.
% !caps: (!io !fs-ro !fs-rw !exec)
xat_verify_parity_bin(Bin, Label, IsGas) ->
    EStatic = xat_check_ldd_static(Bin, Label),
    EDis = case al_truthy(IsGas) of
        true -> xat_check_objdump_gas(Bin, Label);
        false -> xat_check_objdump_elf(Bin, Label)
    end,
    case (not (EStatic =:= nil orelse EStatic =:= [])) of
        true -> {values, nil, EStatic};
        false -> case (not (EDis =:= nil orelse EDis =:= [])) of
            true -> {values, nil, EDis};
            false -> {values, Ok1, Out1, Err1} = xat_exec_check(
                [Bin, "--gc-size", "65536", "--gc-stats", "--call", "run-all-parity"],
                "",
                (Label ++ " run-all-parity")
            ),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, Out1};
                false ->
                    ParS = xat_rstrip_nl(Out1),
                    F100 = "93326215443944152681699238856266700490715968264381621468592963895217599993229915608941463976156518286253697920827223758251185210916864000000000000000000000000",
                    TokErr = xat_check_all_tokens(
                        ParS,
                        [
                            "50005000 t t 9000 1528 (8 15 7)",
                            "(20 10 30 60 42 yes 3 nil 99 nil 107)",
                            "(early 15 15)",
                            "99999999999999999997 16 -99999999999999999998 99999999999999999987 -99999999999999999998 -99999999999999999987 99999999999999999997 -16",
                            F100,
                            "9999",
                            "(\"hijit\" (1 2 3) 161 (999 120)) out"
                        ]
                    ),
                    case (not (TokErr =:= nil orelse TokErr =:= [])) of
                        true -> {values, nil, (Label ++ " parity check: " ++ TokErr)};
                        false -> case (not al_truthy(xat_contains(Err1, "GC_COLLECTIONS="))) of
                            true -> {values, nil, (Label ++ " missing GC_COLLECTIONS")};
                            false -> {values, Ok2, Out2, Err2} = xat_exec_check([Bin, "--call", "sum-to", "--args", "(1000000 0)"], "", (Label ++ " sum-to 1M")),
                            case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= "500000500000"))) of
                                true -> {values, nil, (Label ++ " sum-to(1M) mismatch: " ++ Out2)};
                                false ->
                                    {values, Ok3, Out3, Err3} = xat_exec_check([Bin, "--call", "even-p", "--args", "(1000000)"], "", (Label ++ " even-p 1M")),
                                    case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= "t"))) of
                                        true -> {values, nil, (Label ++ " even-p(1M) mismatch: " ++ Out3)};
                                        false ->
                                            {values, Ok4, Out4, Err4} = xat_exec_check([Bin, "--call", "mut-a", "--args", "(300000 0)"], "", (Label ++ " mut-a 300k")),
                                            case ((Ok4 =:= nil orelse Ok4 =:= []) orelse (not (xat_trim(Out4) =:= "300000"))) of
                                                true -> {values, nil, (Label ++ " mut-a(300k) mismatch: " ++ Out4)};
                                                false ->
                                                    {values, Ok5, Out5, Err5} = xat_exec_check([Bin, "--call", "test-ho-tco", "--args", "(200000)"], "", (Label ++ " ho-tco 200k")),
                                                    case ((Ok5 =:= nil orelse Ok5 =:= []) orelse (not (xat_trim(Out5) =:= "399999"))) of
                                                        true -> {values, nil, (Label ++ " ho-tco(200k) mismatch: " ++ Out5)};
                                                        false ->
                                                            {values, Ok6, Out6, Err6} = xat_exec_check(
                                                                [Bin, "--gc-size", "65536", "--gc-stats", "--call", "gc-torture", "--args", "(1000 100000)"],
                                                                "",
                                                                (Label ++ " gc-torture")
                                                            ),
                                                            case ((Ok6 =:= nil orelse Ok6 =:= []) orelse (not (xat_trim(Out6) =:= "500500"))) of
                                                                true -> {values, nil, (Label ++ " gc-torture mismatch: " ++ Out6)};
                                                                false ->
                                                                    GcN = xat_extract_int_after(Err6, "GC_COLLECTIONS="),
                                                                    case (GcN < 10) of
                                                                        true -> {values, nil, (Label ++ " expected >=10 GCs, got " ++ al_str(GcN))};
                                                                        false -> {values, true, ParS}
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                        end
                    end
            end
        end
    end.

%% Run the optional reference-evaluator oracle on Phase 1 parity output and print the Phase 1 PASS line.
% !caps: (!io !fs !exec)
xat_phase1_finish(T0, EvalBin, ParLp, Oute) ->
    OErr = xat_oracle_check(EvalBin, ParLp, "run-all-parity", "()", Oute, "Phase1"),
    case (not (OErr =:= nil orelse OErr =:= [])) of
        true -> {values, OErr, ""};
        false ->
            print(("  [PASS] Phase 1 (" ++ al_str(xat_ms_since(T0)) ++ " ms): " ++ "IR 0..75 (popcnt/lock/pause) ELF64 rc=42 OK:385" ++ (", ldd=static, " ++ xat_objdump_note() ++ ", ") ++ "1M self/mut & 300k/200k TCO, 100!+BigInt divmod, 64KB Cheney GC OK")),
            {values, nil, Oute}
    end.

%% Phase 1: run IR opcode tests, then compile the parity workload and check its TCO/GC/BigInt output and the oracle.
% !caps: (!io !fs !exec)
xat_run_phase1(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    IrErr = xat_run_ir_opcodes(Comp, Td),
    case (not (IrErr =:= nil orelse IrErr =:= [])) of
        true -> {values, IrErr, ""};
        false ->
            ParLp = xat_put_file(Td, "parity.aln", xat_parity_lisp_src()),
            ParElf = xat_path_join(Td, "parity_elf"),
            Ce = xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", ParLp, ParElf, "Phase1 parity ELF64"),
            case (not (Ce =:= nil orelse Ce =:= [])) of
                true -> {values, Ce, ""};
                false ->
                    {values, Oke, Oute} = xat_verify_parity_bin(ParElf, "Phase1 ELF64", nil),
                    case (Oke =:= nil orelse Oke =:= []) of
                        true -> {values, Oute, ""};
                        false -> xat_phase1_finish(T0, EvalBin, ParLp, Oute)
                    end
            end
    end.

%% Phase 2: self-compile the compiler in RAW and HEX modes to certify exact Stage-2 == Stage-3 fixed point and optional bijection round-trip.
% !caps: (!io !fs-ro !fs-rw !exec)
xat_run_phase2(Cfg, Td) ->
    T0 = sys_time_ns(),
    Dir = maps:get("dir", Cfg, nil),
    ParentDir = xat_dirname(Dir),
    Comp = maps:get("compiler", Cfg, nil),
    AllPath = xat_path_join(Dir, "xa_compiler_all.aln"),
    S3Raw = xat_path_join(Td, "xa_s3_raw"),
    S3Hex = xat_path_join(Td, "xa_s3_hex"),
    xat_bind_ok(
        ok1(out1, err1),
        xat_exec_check(
            [
                Comp,
                "--gc-stats",
                "--call",
                "xa-compile-air-m4b-elf-packed",
                "--aln-file-arg",
                AllPath,
                "--out-elf",
                S3Raw
            ],
            "",
            "Phase2 Stage3 RAW"
        ),
        xat_bind_ok(
            ok2(out2, err2),
            xat_exec_check(
                [Comp, "--call", "xa-compile-air-m4b-elf", "--aln-file-arg", AllPath, "--out-elf-hex", S3Hex],
                "",
                "Phase2 Stage3 HEX"
            ),
            begin
                BS2 = read_file(Comp),
                BRaw = read_file(S3Raw),
                BHex = read_file(S3Hex),
                case (not (BS2 =:= BRaw)) of
                    true -> ("Phase 2 FIXED POINT MISMATCH: Stage-2 (" ++ al_str(al_len(BS2)) ++ " B) != Stage-3 RAW (" ++ al_str(al_len(BRaw)) ++ " B)");
                    false -> case (not (BRaw =:= BHex)) of
                        true -> ("Phase 2 HEX MISMATCH: Stage-3 RAW (" ++ al_str(al_len(BRaw)) ++ " B) != Stage-3 HEX (" ++ al_str(al_len(BHex)) ++ " B)");
                        false -> case xat_first_err([xat_check_ldd_static(S3Raw, "Stage3 RAW"), xat_check_objdump_elf(S3Raw, "Stage3 RAW")]) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                begin
                                    BijLp = xat_path_join(ParentDir, "en_lisp_bijection.aln"),
                                    BijBin = xat_path_join(Td, "el_bij_elf"),
                                    case (not al_truthy(xat_stat_exists(BijLp))) of
                                        true ->
                                            xat_pass(
                                                T0,
                                                "Phase 2",
                                                ("Stage-2 == Stage-3 RAW == Stage-3 HEX (" ++ al_str(al_len(BRaw)) ++ " B, exact byte-for-byte!), ldd=static, " ++ xat_objdump_note())
                                            );
                                        false ->
                                            case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", BijLp, BijBin, "Phase2 bijection compile") of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    xat_bind_ok(
                                                        okb(outb, errb),
                                                        xat_exec_check(
                                                            [BijBin, "--call", "el-roundtrip-file", "--arg", AllPath, "--raw"],
                                                            "",
                                                            "Phase2 el-roundtrip-file"
                                                        ),
                                                        begin
                                                            Bt = xat_trim(outb),
                                                            case (not (al_truthy(xat_startswith(Bt, "OK ")) andalso
                                                                al_truthy(xat_contains(Bt, "parens=0")) andalso
                                                                al_truthy(xat_contains(Bt, "exact=true")))) of
                                                                true -> ("Phase 2 bijection failed: " ++ Bt);
                                                                false ->
                                                                    xat_pass(
                                                                        T0,
                                                                        "Phase 2",
                                                                        ("Stage-2 == Stage-3 RAW == Stage-3 HEX (" ++ al_str(al_len(BRaw)) ++ " B, exact byte-for-byte!), ldd=static, " ++ xat_objdump_note() ++ ", " ++ "bijection=" ++ Bt)
                                                                    )
                                                            end
                                                        end
                                                    )
                                            end
                                    end
                                end
                        end
                    end
                end
            end
        )
    ).

%% Unescape a JSON string literal (`\n`, `\t`, `\r`, `\"`, `\\`) up to its closing quote.
xat_json_unesc_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            Cc = al_at(S, Idx),
            case (Cc =:= 34) of
                true -> string_join(lists:reverse(Acc), "");
                false -> case ((Cc =:= 92) andalso (al_wrap((Idx + 1)) < N)) of
                    true -> Nc = al_at(S, al_wrap((Idx + 1))),
                    Rep = case (Nc =:= 110) of
                        true -> "\n";
                        false -> case (Nc =:= 116) of
                            true -> "\t";
                            false -> case (Nc =:= 114) of
                                true -> "\r";
                                false -> case (Nc =:= 34) of
                                    true -> "\"";
                                    false -> case (Nc =:= 92) of
                                        true -> "\\";
                                        false -> al_sub(S, al_wrap((Idx + 1)), al_wrap((Idx + 2)))
                                    end
                                end
                            end
                        end
                    end,
                    xat_json_unesc_loop(S, al_wrap((Idx + 2)), N, al_cons(Rep, Acc));
                    false -> xat_json_unesc_loop(S, al_wrap((Idx + 1)), N, al_cons(al_sub(S, Idx, al_wrap((Idx + 1))), Acc))
                end
            end
    end.

%% Extract the `H2_stroop_rpn_cipher` prose payload from `hard_cases.json` for the cipher_lang workload.
% !caps: !fs-ro
xat_extract_h2_prose(JsonPath) ->
    Raw = read_file(JsonPath),
    PId = string_find(Raw, "H2_stroop_rpn_cipher", 0),
    case (PId < 0) of
        true -> nil;
        false ->
            PPr = string_find(Raw, "\"prose\"", PId),
            case (PPr < 0) of
                true -> nil;
                false ->
                    PCol = string_find(Raw, ":", al_wrap((PPr + 7))),
                    case (PCol < 0) of
                        true -> nil;
                        false ->
                            PQ = string_find(Raw, "\"", al_wrap((PCol + 1))),
                            case (PQ < 0) of
                                true -> nil;
                                false -> xat_json_unesc_loop(Raw, al_wrap((PQ + 1)), al_len(Raw), nil)
                            end
                    end
            end
    end.

%% Phase 3: verify W^X `--jit-aln` parity under 64KB GC (plus `self_hosted_v2` and `cipher_lang` AOT==JIT when present).
% !caps: (!io !fs !exec)
xat_run_phase3(Cfg, Td, ParityExp) ->
    T0 = sys_time_ns(),
    Dir = maps:get("dir", Cfg, nil),
    ParentDir = xat_dirname(Dir),
    Comp = maps:get("compiler", Cfg, nil),
    V2Lp = xat_path_join(ParentDir, "self_hosted_v2.aln"),
    CompEn = xat_path_join(ParentDir, "composer.en"),
    case (not (al_truthy(xat_stat_exists(V2Lp)) andalso al_truthy(xat_stat_exists(CompEn)))) of
        true ->
            ParLp = xat_path_join(Td, "parity.aln"),
            xat_bind_ok(
                ok_pj('out-pj', 'err-pj'),
                xat_exec_check(
                    [Comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", ParLp, "--call", "run-all-parity"],
                    "",
                    "Phase3 JIT parity 64KB"
                ),
                case (not (xat_rstrip_nl('out-pj') =:= ParityExp)) of
                    true -> "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!";
                    false -> case (not al_truthy(xat_contains('err-pj', "GC_COLLECTIONS="))) of
                        true -> "Phase 3 W^X JIT parity missing GC_COLLECTIONS";
                        false -> xat_pass(T0, "Phase 3", "W^X JIT parity(64KB GC)==EXACT (standalone Alien mode)")
                    end
                end
            );
        false ->
            V2Bin = xat_path_join(Td, "v2_elf"),
            case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", V2Lp, V2Bin, "Phase3 v2 compile") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xat_bind_ok(
                        ok_va('out-va', 'err-va'),
                        xat_exec_check(
                            [V2Bin, "--call", "parse-english", "--file-arg", CompEn, "--format-program"],
                            "",
                            "Phase3 v2 AOT"
                        ),
                        xat_bind_ok(
                            ok_vj('out-vj', 'err-vj'),
                            xat_exec_check(
                                [Comp, "--jit-aln", V2Lp, "--call", "parse-english", "--file-arg", CompEn, "--format-program"],
                                "",
                                "Phase3 v2 JIT"
                            ),
                            case ((al_len('out-va') < 1000) orelse (not ('out-va' =:= 'out-vj'))) of
                                true -> ("Phase 3 self_hosted_v2 AOT!=JIT (" ++ al_str(al_len('out-va')) ++ " vs " ++ al_str(al_len('out-vj')) ++ ")");
                                false -> ClLp = xat_path_join(ParentDir, "cipher_lang.aln"),
                                ClBin = xat_path_join(Td, "cipher_elf"),
                                HcJson = xat_path_join(
                                    xat_path_join(xat_path_join(ParentDir, "llm_mysteries"), "hard_tier"),
                                    "hard_cases.json"
                                ),
                                H2Prose = case al_truthy(xat_stat_exists(HcJson)) of
                                    true -> xat_extract_h2_prose(HcJson);
                                    false -> nil
                                end,
                                H2File = xat_path_join(Td, "h2_story.en"),
                                case (H2Prose =:= nil orelse H2Prose =:= []) of
                                    true -> "Phase 3 failed to extract H2_stroop_rpn_cipher prose from hard_cases.json";
                                    false ->
                                        write_file(H2File, H2Prose),
                                        case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", ClLp, ClBin, "Phase3 cipher_lang compile") of
                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                            _ ->
                                                xat_bind_ok(
                                                    ok_ca('out-ca', 'err-ca'),
                                                    xat_exec_check(
                                                        [ClBin, "--call", "cl-solve-story", "--file-arg", H2File],
                                                        "",
                                                        "Phase3 cipher_lang AOT"
                                                    ),
                                                    xat_bind_ok(
                                                        ok_cj('out-cj', 'err-cj'),
                                                        xat_exec_check(
                                                            [Comp, "--jit-aln", ClLp, "--call", "cl-solve-story", "--file-arg", H2File],
                                                            "",
                                                            "Phase3 cipher_lang JIT"
                                                        ),
                                                        case (not ('out-ca' =:= 'out-cj')) of
                                                            true -> "Phase 3 cipher_lang AOT != W^X JIT!";
                                                            false -> case ((not al_truthy(xat_contains('out-ca', "760"))) orelse
                                                                (not al_truthy(xat_contains('out-ca', "1350")))) of
                                                                true -> ("Phase 3 cipher_lang H2 missing 760/1350: " ++ xat_trunc('out-ca', 200));
                                                                false -> ParLp_1 = xat_path_join(Td, "parity.aln"),
                                                                xat_bind_ok(
                                                                    ok_pj('out-pj', 'err-pj'),
                                                                    xat_exec_check(
                                                                        [Comp, "--gc-size", "65536", "--gc-stats", "--jit-aln", ParLp_1, "--call", "run-all-parity"],
                                                                        "",
                                                                        "Phase3 JIT parity 64KB"
                                                                    ),
                                                                    case (not (xat_rstrip_nl('out-pj') =:= ParityExp)) of
                                                                        true -> "Phase 3 W^X JIT parity 64KB != Phase 1 AOT!";
                                                                        false -> case (not al_truthy(xat_contains('err-pj', "GC_COLLECTIONS="))) of
                                                                            true -> "Phase 3 W^X JIT parity missing GC_COLLECTIONS";
                                                                            false -> xat_pass(
                                                                                T0,
                                                                                "Phase 3",
                                                                                ("self_hosted_v2(composer.en) AOT==JIT (" ++ al_str(al_len('out-va')) ++ " B), " ++ "cipher_lang(H2) AOT==JIT (760/1350), " ++ "W^X JIT parity(64KB GC)==EXACT")
                                                                            )
                                                                        end
                                                                    end
                                                                )
                                                            end
                                                        end
                                                    )
                                                )
                                        end
                                end
                            end
                        )
                    )
            end
    end.

%% Return the Phase 4 codegen workload testing 130-arg calls, 61-bit fixnum overflow, shadowed inlining, and 65-byte qword string equality.
xat_p3_codegen_src() ->
    Args130 = xat_gen_prefixed_loop("a", 0, 130, nil),
    Vals130 = xat_gen_range_loop(1, 130, nil),
    string_join(
        [
            "(defun inl-cmp (x) (and (>= x 10) (<= x 20)))",
            "(defun inl-add1 (x) (+ x 1))",
            ("(defun sum130 (" ++ Args130 ++ ") (+ a0 a69 a70 a110 a129))"),
            "(defun test-p3-codegen ()",
            "  (let* ((a 1152921504606846975)",
            "         (b (- 0 1152921504606846976))",
            "         (ov1 (+ a 1)) (ov2 (- b 1)) (ov3 (* a 2)) (ov4 (* a a))",
            "         (c (char-code \"A\")) (l (string-length \"hello world 1234567890\"))",
            "         (sh1 (let ((x 15)) (let ((x ov1)) (list (> x 10) (< x 20) (inl-cmp x) (+ x 1) (* x 2) (/ x 3) (mod x 3)))))",
            "         (sh2 (let* ((x 15) (x ov1)) (list (> x 10) (= x ov1) (+ x 0) (* x 1))))",
            "         (sh3 (list (inl-cmp 15) (inl-cmp 5) (inl-cmp ov1) (inl-add1 a) (inl-add1 41)))",
            "         (s65 \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdefX\")",
            "         (s65b (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"X\"))",
            "         (s65d (string-append \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\" \"Y\"))",
            ("         (r130 (sum130 " ++ Vals130 ++ ")))"),
            "    (list ov1 ov2 ov3 ov4 (/ l 3) (mod l 3) (/ c 4) (mod c 4) sh1 sh2 sh3 (equal s65 s65b) (equal s65 s65d) r130)))"
        ],
        "\n"
    ).

%% Return the Phase 4 GC workload testing 2-generation write barriers, >6MB direct-tenured strings, and 30k weak-symbol sweeping.
xat_p3_gc_src() ->
    string_join(
        [
            "(defun make-junk (n acc) (if (<= n 0) acc (make-junk (- n 1) (cons n acc))))",
            "(defun test-wb-loop (i n prev getter ok)",
            "  (if (>= i n)",
            "    (list ok (car prev) (cadr prev))",
            "    (let* ((fresh (list i (string-append \"v-\" (number-to-string i))))",
            "           (chk (funcall getter)))",
            "      (make-junk 60 nil)",
            "      (let ((ok1 (and ok (and (= (car chk) 0) (equal (cadr chk) \"init\")))))",
            "        (test-wb-loop (+ i 1) n fresh getter ok1)))))",
            "(defun test-wb ()",
            "  (let* ((box (list 0 \"init\"))",
            "         (getter (lambda () box)))",
            "    (make-junk 4000 nil)",
            "    (test-wb-loop 0 1500 box getter t)))",
            "(defun test-large-loop (i s)",
            "  (if (< i 20) (test-large-loop (+ i 1) (string-append s s)) s))",
            "(defun test-large ()",
            "  (let ((s (test-large-loop 0 \"abcdef\")))",
            "    (list (string-length s) (substring s 0 6) (substring s 6291450 6291456))))",
            "(defun test-weak-live (i n acc)",
            "  (if (< i n)",
            "    (test-weak-live (+ i 1) n (cons (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string i))) acc))",
            "    acc))",
            "(defun test-weak-churn (j n)",
            "  (if (< j n)",
            "    (progn (string-to-symbol (string-append \"ephemeral-sym-\" (number-to-string j))) (test-weak-churn (+ j 1) n))",
            "    nil))",
            "(defun test-weak-chk (cur k ok)",
            "  (if (pairp cur)",
            "    (let* ((sym (car cur))",
            "           (again (string-to-symbol (string-append \"LIVE-SYM-\" (number-to-string k))))",
            "           (ok1 (and ok (and (symbolp sym) (and (eq sym again) (equal (symbol-to-string sym) (string-append \"live-sym-\" (number-to-string k))))))))",
            "      (test-weak-chk (cdr cur) (- k 1) ok1))",
            "    ok))",
            "(defun test-weak ()",
            "  (let ((live (test-weak-live 0 10 nil)))",
            "    (test-weak-churn 0 30000)",
            "    (let ((ok (test-weak-chk live 9 t)))",
            "      (list ok (eq (string-to-symbol \"ephemeral-sym-7\") (string-to-symbol \"EPHEMERAL-SYM-7\")) (eq 'imm (string-to-symbol \"IMM\"))))))"
        ],
        "\n"
    ).

%% Return the Phase 4 backtrace fixture producing multi-frame `error` and runtime `car` fatal traps.
xat_p3_bt_src() ->
    string_join(
        [
            "(defun bt-boom (x) (let ((y (+ x 1))) (error \"kaboom\" y)))",
            "(defun bt-inner (a b c d) (cons a (bt-boom (+ b c d))))",
            "(defun bt-middle (a b c d) (cons a (bt-inner a b c d)))",
            "(defun bt-outer (x) (car (bt-middle 0 x 0 0)))",
            "(defun bt-badcar (x) (cons 1 (car x)))"
        ],
        "\n"
    ).

%% Phase 4 part 1: compile and verify the 130-arg / 61-bit overflow / qword-eq codegen fixture against expected output and oracle.
% !caps: (!fs !exec)
xat_run_phase4_part1(Comp, EvalBin, Td) ->
    CgLp = xat_put_file(Td, "p3_codegen.aln", xat_p3_codegen_src()),
    CgBin = xat_path_join(Td, "p3_codegen_elf"),
    ExpCg = "(1152921504606846976 -1152921504606846977 2305843009213693950 1329227995784915870597964051066650625 7 1 16 1 (t nil nil 1152921504606846977 2305843009213693952 384307168202282325 1) (t t 1152921504606846976 1152921504606846976) (t nil nil 1152921504606846976 42) t nil 383)",
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", CgLp, CgBin, "Phase4 p3_codegen") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xat_bind_ok(
                ok(out, err),
                xat_exec_check([CgBin, "--call", "test-p3-codegen"], "", "Phase4 test-p3-codegen"),
                begin
                    Got = xat_trim(out),
                    case (not (Got =:= ExpCg)) of
                        true -> ("Phase4 p3_codegen mismatch:\n  GOT=" ++ Got ++ "\n  EXP=" ++ ExpCg);
                        false -> xat_oracle_check(EvalBin, CgLp, "test-p3-codegen", "()", Got, "Phase4 p3_codegen")
                    end
                end
            )
    end.

%% Phase 4 part 2: verify 2-gen write barriers, 6MB tenured strings, and >=25k swept weak symbols under 64KB GC.
% !caps: (!fs !exec)
xat_run_phase4_part2(Comp, Td) ->
    GcLp = xat_put_file(Td, "p3_gc.aln", xat_p3_gc_src()),
    GcBin = xat_path_join(Td, "p3_gc_elf"),
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", GcLp, GcBin, "Phase4 p3_gc") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                {values, Ok1, Out1, Err1} = xat_exec_check(
                    [GcBin, "--call", "test-wb", "--gc-size", "65536", "--gc-stats"],
                    "",
                    "Phase4 test-wb"
                ),
                case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= "(t 1499 \"v-1499\")"))) of
                    true -> ("Phase4 test-wb failed: " ++ Out1);
                    false ->
                        {values, Ok2, Out2, Err2} = xat_exec_check([GcBin, "--call", "test-large", "--gc-size", "65536"], "", "Phase4 test-large"),
                        case ((Ok2 =:= nil orelse Ok2 =:= []) orelse
                            (not (xat_trim(Out2) =:= "(6291456 \"abcdef\" \"abcdef\")"))) of
                            true -> ("Phase4 test-large failed: " ++ Out2);
                            false ->
                                {values, Ok3, Out3, Err3} = xat_exec_check(
                                    [GcBin, "--call", "test-weak", "--gc-size", "65536", "--gc-stats"],
                                    "",
                                    "Phase4 test-weak"
                                ),
                                case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= "(t t t)"))) of
                                    true -> ("Phase4 test-weak failed: " ++ Out3);
                                    false ->
                                        Swept = xat_extract_int_after(Err3, "WEAK_SWEPT="),
                                        case (Swept < 25000) of
                                            true -> ("Phase4 WEAK_SWEPT too small: " ++ al_str(Swept));
                                            false -> nil
                                        end
                                end
                        end
                end
            end
    end.

%% Phase 4 part 3: verify full symbolic stack backtraces on both AOT, W^X JIT, and `rt_fatal` bad-car errors.
% !caps: (!fs !exec)
xat_run_phase4_part3(Comp, Td) ->
    BtLp = xat_put_file(Td, "p3_bt.aln", xat_p3_bt_src()),
    BtBin = xat_path_join(Td, "p3_bt_elf"),
    Req = [
        "LispError: kaboom 42",
        "Backtrace:",
        "  at bt-boom",
        "  at bt-inner",
        "  at bt-middle",
        "  at bt-outer"
    ],
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", BtLp, BtBin, "Phase4 p3_bt") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                RAot = sys_exec([BtBin, "--call", "bt-outer", "--int-arg", "41"], ""),
                RJit = sys_exec([Comp, "--jit-aln", BtLp, "--call", "bt-outer", "--int-arg", "41"], ""),
                RBad = sys_exec([BtBin, "--call", "bt-badcar", "--int-arg", "42"], ""),
                case (not (al_car(RAot) =:= 1)) of
                    true -> ("Phase4 AOT bt expected rc=1 got " ++ al_str(al_car(RAot)));
                    false ->
                        Ea = xat_check_all_tokens(al_nth(2, RAot), Req),
                        case (not (Ea =:= nil orelse Ea =:= [])) of
                            true -> ("Phase4 AOT bt: " ++ Ea);
                            false -> case (not (al_car(RJit) =:= 1)) of
                                true -> ("Phase4 JIT bt expected rc=1 got " ++ al_str(al_car(RJit)));
                                false -> Ej = xat_check_all_tokens(al_nth(2, RJit), Req),
                                case (not (Ej =:= nil orelse Ej =:= [])) of
                                    true -> ("Phase4 JIT bt: " ++ Ej);
                                    false -> case (not ((al_car(RBad) =:= 1) andalso
                                        al_truthy(xat_contains(al_nth(2, RBad), "Expected pair")) andalso
                                        al_truthy(xat_contains(al_nth(2, RBad), "  at bt-badcar")))) of
                                        true -> ("Phase4 rt_fatal badcar mismatch: " ++ al_nth(2, RBad));
                                        false -> nil
                                    end
                                end
                            end
                        end
                end
            end
    end.

%% Phase 4 part 4: verify multi-file `--aln-manifest` compilation, wire-compatible `--repl-*` turns, and `--script-file` mode.
% !caps: (!fs !exec)
xat_run_phase4_part4(Comp, Td) ->
    M1 = xat_put_file(
        Td,
        "m1.aln",
        "(defun d-init () (cons 0 \"boot\"))\n(defun d-step (cmd st) (let ((n (+ (car st) 1))) (cons n (string-append \"t\" (number-to-string n) \":\" cmd))))\n"
    ),
    M2 = xat_put_file(Td, "m2.aln", "(defun d-reply (st) (cdr st))\n"),
    Man = xat_put_file(Td, "manifest.txt", ("# manifest\n" ++ M1 ++ "\n\n" ++ M2 ++ "\n")),
    ReplBin = xat_path_join(Td, "p3_repl_elf"),
    Sf = xat_path_join(Td, "script.txt"),
    xat_bind_ok(
        okc(outc, errc),
        xat_exec_check(
            [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-manifest", Man, "--out-elf", ReplBin],
            "",
            "Phase4 manifest compile"
        ),
        begin
            ReplIn = "hello\n===ENDTURN===\nline1\nline2\n===ENDTURN===\ndone\n===ENDTURN===\nQUIT\n===ENDTURN===\n",
            ReplExp = "===TURN 1===\nt1:hello\n===END_TURN 1===\n===TURN 2===\nt2:line1\nline2\n===END_TURN 2===\n===TURN 3===\nt3:done\n===END_TURN 3===\n",
            xat_bind_ok(
                okr(outr, errr),
                xat_exec_check(
                    [
                        ReplBin,
                        "--repl-init",
                        "d-init",
                        "--repl-step",
                        "d-step",
                        "--repl-reply",
                        "d-reply",
                        "--turn-sep",
                        "===ENDTURN===",
                        "--gc-size",
                        "65536",
                        "--gc-stats"
                    ],
                    ReplIn,
                    "Phase4 --repl-*"
                ),
                case (not (outr =:= ReplExp)) of
                    true -> ("Phase4 --repl-* output mismatch:\nGOT=" ++ outr ++ "\nEXP=" ++ ReplExp);
                    false -> write_file(Sf, "# skip\nalpha\nexit\nbeta\n"),
                    xat_bind_ok(
                        oks(outs, errs),
                        xat_exec_check(
                            [
                                ReplBin,
                                "--repl-init",
                                "d-init",
                                "--repl-step",
                                "d-step",
                                "--repl-reply",
                                "d-reply",
                                "--script-file",
                                Sf,
                                "--raw"
                            ],
                            "",
                            "Phase4 --script-file"
                        ),
                        case (not (outs =:= "t1:alpha\n")) of
                            true -> ("Phase4 --script-file mismatch: " ++ outs);
                            false -> nil
                        end
                    )
                end
            )
        end
    ).

%% Phase 4 part 5 -- runtime guards: stack overflow -> LispError, CLI flag validation,
%% read-file/mmap-file on non-regular files, valid-UTF-8 --trace JSON.
%% Return the Phase 4 part 5 fixture covering stack overflows (main/actor/pool/codec), non-regular file I/O, and UTF-8 `--trace` bytes.
xat_p4g_src() ->
    string_join(
        [
            "(def so-deep (n) (if (= n 0) 0 (+ 1 (so-deep (- n 1)))))",
            "(def so-ok () (so-deep 1000))",
            "(def so-run () (so-deep 100000000))",
            "(def so-worker (parent) !actors (send parent (so-deep 100000000)))",
            "(def so-actor () !actors (let ((p (spawn so-worker (list (self))))) (progn (monitor p) (recv-timeout 30000))))",
            "(def so-mk (n acc) (if (= n 0) acc (so-mk (- n 1) (list acc))))",
            "(def so-send () !actors (progn (send (self) (so-mk 3000000 nil)) 1))",
            "(def so-pool () !actors (pmap (lambda (i) (so-deep 100000000)) (list 1 2)))",
            "(def rf-len (p) !fs-ro (len (read-file p)))",
            "(def mm-len (p) !fs-ro (len (mmap-file p)))",
            "(def rf-proc (p) !fs-ro (if (> (len (read-file p)) 100) \"proc-ok\" \"proc-bad\"))",
            "(def mm-proc (p) !fs-ro (if (> (len (mmap-file p)) 100) \"proc-ok\" \"proc-bad\"))",
            "(def tr-id (s) s)",
            "(def tr-cases ()",
            "  (list (tr-id (bytes-u32 1118421825)) (tr-id (bytes-u32 1111589602)) (tr-id (bytes-u32 1111589056))",
            "        (tr-id (bytes-u32 1098948845)) (tr-id (bytes-u32 1128415733)) (tr-id (bytes-u32 1128415743))",
            "        (tr-id (bytes-u32 1101824738)) (tr-id (bytes-u32 1128415489)) (tr-id (bytes-u32 2157486064))))"
        ],
        "\n"
    ).

%% Execute a Phase 4 guard command under a 300s timeout and assert exact exit code plus required output tokens.
% !caps: !exec
xat_p4g_run(Argv, StdinStr, WantRc, Toks, Label) ->
    Res = sys_exec(
        ([
            "/bin/sh",
            "-c",
            "if [ -x /usr/bin/timeout ]; then exec /usr/bin/timeout 300 \"$@\"; else exec \"$@\"; fi",
            "sh"
        ] ++ Argv),
        StdinStr
    ),
    Rc = al_car(Res),
    Out = al_car(al_cdr(Res)),
    Err = al_nth(2, Res),
    case (not (Rc =:= WantRc)) of
        true -> (Label ++ " expected rc=" ++ al_str(WantRc) ++ " got " ++ al_str(Rc) ++ " stdout=" ++ xat_trunc(Out, 120) ++ " stderr=" ++ xat_trunc(Err, 200));
        false ->
            Miss = xat_check_all_tokens((Out ++ Err), Toks),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> (Label ++ " " ++ Miss ++ " in: " ++ xat_trunc((Out ++ Err), 240))
            end
    end.

%% Verify stack overflow cleanly raises `LispError: Stack overflow` across -O1, -O2, GC64K, JIT, actors and pool workers, and
%% that the message codec rejects a 3M-deep message cleanly (rc 1, `Unserializable message value`: 256-level depth cap).
% !caps: !exec
xat_p4g_stack(Comp, Bin1, Bin2, Lp) ->
    xat_first_err(
        [
            xat_p4g_run([Bin1, "--call", "so-ok"], "", 0, ["1000"], "Phase4 stack ok"),
            xat_p4g_run(
                [Bin1, "--call", "so-run"],
                "",
                1,
                ["LispError: Stack overflow", "Backtrace:", "  at so-deep"],
                "Phase4 stack overflow -O1"
            ),
            xat_p4g_run(
                [Bin2, "--call", "so-run"],
                "",
                1,
                ["LispError: Stack overflow", "  at so-deep"],
                "Phase4 stack overflow -O2"
            ),
            xat_p4g_run(
                [Bin1, "--gc-size", "65536", "--call", "so-run"],
                "",
                1,
                ["LispError: Stack overflow"],
                "Phase4 stack overflow GC64K"
            ),
            xat_p4g_run(
                [Comp, "--jit-aln", Lp, "--call", "so-run"],
                "",
                1,
                ["LispError: Stack overflow", "  at so-deep"],
                "Phase4 stack overflow JIT"
            ),
            xat_p4g_run(
                [Bin1, "--call", "so-actor"],
                "",
                0,
                ["down"],
                "Phase4 stack overflow actor thread (actor dies alone, monitor gets down)"
            ),
            xat_p4g_run(
                [Bin1, "--call", "so-pool"],
                "",
                1,
                ["LispError: Stack overflow"],
                "Phase4 stack overflow pool thread"
            ),
            xat_p4g_run(
                [Bin1, "--call", "so-send"],
                "",
                1,
                ["LispError: Unserializable message value"],
                "Phase4 deep message codec"
            ),
            xat_p4g_run(
                [Comp, "--jit-aln", Lp, "--call", "so-send"],
                "",
                1,
                ["LispError: Unserializable message value"],
                "Phase4 deep message codec JIT"
            )
        ]
    ).

%% Verify runtime CLI flag validation (`--gc-size`, `--bench`, `--call`, `--args`, `--`, unknown/overflow values).
% !caps: !exec
xat_p4g_flags(Bin) ->
    xat_first_err(
        [
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size", "65536"],
                "",
                0,
                ["1000"],
                "Phase4 flags --gc-size 65536"
            ),
            xat_p4g_run([Bin, "--gc-size", "0", "--call", "so-ok"], "", 0, ["1000"], "Phase4 flags --gc-size 0"),
            xat_p4g_run([Bin, "--call", "so-ok", "--bench", "2"], "", 0, ["BENCH_MS"], "Phase4 flags --bench 2"),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--", "--bogus", "x"],
                "",
                0,
                ["1000"],
                "Phase4 flags user args after --"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size", "abc"],
                "",
                2,
                ["invalid value 'abc' for '--gc-size'"],
                "Phase4 flags --gc-size abc"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size", "-1"],
                "",
                2,
                ["invalid value '-1'"],
                "Phase4 flags --gc-size -1"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size", "1e9"],
                "",
                2,
                ["invalid value '1e9'"],
                "Phase4 flags --gc-size 1e9"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size", ""],
                "",
                2,
                ["invalid value ''"],
                "Phase4 flags --gc-size empty"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size", "99999999999999999999"],
                "",
                2,
                ["invalid value"],
                "Phase4 flags --gc-size overflow"
            ),
            xat_p4g_run(
                [Bin, "--gc-size", "18446744073709551615", "--call", "so-ok", "--", "x"],
                "",
                2,
                ["invalid value"],
                "Phase4 flags --gc-size u64max no wrap"
            ),
            xat_p4g_run(
                [Bin, "--gc-size", "9999999999999999999", "--call", "so-ok"],
                "",
                2,
                ["invalid value"],
                "Phase4 flags --gc-size 19-digit no mmap crash"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--gc-size"],
                "",
                2,
                ["missing value for '--gc-size'"],
                "Phase4 flags --gc-size missing"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--bench", "x"],
                "",
                2,
                ["invalid value 'x' for '--bench'"],
                "Phase4 flags --bench bad"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--bench"],
                "",
                2,
                ["missing value for '--bench'"],
                "Phase4 flags --bench missing"
            ),
            xat_p4g_run([Bin, "--call"], "", 2, ["missing value for '--call'"], "Phase4 flags --call missing"),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--args"],
                "",
                2,
                ["missing value for '--args'"],
                "Phase4 flags --args missing"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "--bogus"],
                "",
                2,
                ["unknown option '--bogus'", "usage:"],
                "Phase4 flags unknown option"
            ),
            xat_p4g_run(
                [Bin, "--call", "so-ok", "stray"],
                "",
                2,
                ["unknown option 'stray'"],
                "Phase4 flags stray argument"
            )
        ]
    ).

%% Verify `read-file` and `mmap-file` behavior on regular files, pipes, `/proc/self/status`, `/dev/zero`, and directories.
% !caps: (!fs !exec)
xat_p4g_files(Bin, Td) ->
    Reg = xat_put_file(Td, "p4g_reg.txt", "hello"),
    Emp = xat_put_file(Td, "p4g_empty.txt", ""),
    xat_first_err(
        [
            xat_p4g_run(
                [Bin, "--call", "rf-len", "--args", ("(\"" ++ Reg ++ "\")")],
                "",
                0,
                ["5"],
                "Phase4 read-file regular"
            ),
            xat_p4g_run(
                [Bin, "--call", "rf-len", "--args", ("(\"" ++ Emp ++ "\")")],
                "",
                0,
                ["0"],
                "Phase4 read-file empty regular"
            ),
            xat_p4g_run(
                [Bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"],
                "hello\nworld",
                0,
                ["11"],
                "Phase4 read-file pipe /dev/stdin"
            ),
            xat_p4g_run(
                [Bin, "--call", "rf-len", "--args", "(\"/dev/stdin\")"],
                "",
                0,
                ["0"],
                "Phase4 read-file empty pipe"
            ),
            xat_p4g_run(
                [Bin, "--call", "rf-proc", "--args", "(\"/proc/self/status\")"],
                "",
                0,
                ["proc-ok"],
                "Phase4 read-file /proc size 0"
            ),
            xat_p4g_run(
                [Bin, "--call", "rf-len", "--args", "(\"/dev/zero\")"],
                "",
                1,
                ["67108864-byte limit"],
                "Phase4 read-file /dev/zero capped"
            ),
            xat_p4g_run(
                [Bin, "--call", "rf-len", "--args", ("(\"" ++ Td ++ "\")")],
                "",
                1,
                ["File I/O error"],
                "Phase4 read-file directory"
            ),
            xat_p4g_run(
                [Bin, "--call", "mm-len", "--args", ("(\"" ++ Reg ++ "\")")],
                "",
                0,
                ["5"],
                "Phase4 mmap-file regular"
            ),
            xat_p4g_run(
                [Bin, "--call", "mm-len", "--args", ("(\"" ++ Emp ++ "\")")],
                "",
                0,
                ["0"],
                "Phase4 mmap-file empty regular"
            ),
            xat_p4g_run(
                [Bin, "--call", "mm-proc", "--args", "(\"/proc/self/status\")"],
                "",
                0,
                ["proc-ok"],
                "Phase4 mmap-file /proc falls back to read"
            ),
            xat_p4g_run(
                [Bin, "--call", "mm-len", "--args", "(\"/dev/zero\")"],
                "",
                1,
                ["mmap-file: not a regular file"],
                "Phase4 mmap-file /dev/zero rejected"
            ),
            xat_p4g_run(
                [Bin, "--call", "mm-len", "--args", "(\"/dev/stdin\")"],
                "abc",
                1,
                ["mmap-file: not a regular file"],
                "Phase4 mmap-file pipe rejected"
            ),
            xat_p4g_run(
                [Bin, "--call", "mm-len", "--args", ("(\"" ++ Td ++ "\")")],
                "",
                1,
                ["mmap-file: not a regular file"],
                "Phase4 mmap-file directory rejected"
            )
        ]
    ).

%% Verify `--trace` JSON escapes invalid UTF-8 bytes in values and function names and composes with `(export)` and `--shake`.
% !caps: (!fs !exec)
xat_p4g_trace(CliBin, Comp, Lp, Td) ->
    ExpP = xat_put_file(Td, "p4g_tr_exp.aln", "(export tr-exp)\n(def tr-exp (x) (+ x 1))\n"),
    FnP = xat_path_join(Td, "p4g_tr_fn.aln"),
    BadFn = ("f" ++ al_sub(bytes_u32(255), 0, 1)),
    _W2 = write_file(FnP, ("(def " ++ BadFn ++ " () 7)\n(def tr-run () (" ++ BadFn ++ "))\n")),
    Res = sys_exec([CliBin, "--compiler", Comp, "--file", Lp, "--trace", "tr-id", "--run", "tr-cases"], ""),
    Err = al_nth(2, Res),
    case (not (al_car(Res) =:= 0)) of
        true -> ("Phase4 --trace JSON run failed rc=" ++ al_str(al_car(Res)) ++ " " ++ xat_trunc(Err, 200));
        false ->
            Miss = xat_check_all_tokens(
                Err,
                [
                    "TRACE {\"fn\":\"tr-id\"",
                    "\\u00e2\\u0082AB",
                    "\\u00c0\\u0080AB",
                    "\\u00ed\\u00a0\\u0080A",
                    "\\u00f5ABC",
                    "\\u00ffABC",
                    "\\u0001ABC",
                    bytes_u32(1118421825),
                    bytes_u32(1101824738),
                    bytes_u32(2157486064)
                ]
            ),
            case (not (Miss =:= nil orelse Miss =:= [])) of
                true -> ("Phase4 --trace JSON " ++ Miss ++ " in: " ++ xat_trunc(Err, 300));
                false -> case (al_truthy(xat_contains(Err, bytes_u32(1128415743))) orelse
                    al_truthy(xat_contains(Err, bytes_u32(1111589602))) orelse
                    al_truthy(xat_contains(Err, bytes_u32(1111589056))) orelse
                    al_truthy(xat_contains(Err, bytes_u32(1098948845))) orelse
                    al_truthy(xat_contains(Err, bytes_u32(1128415733)))) of
                    true -> "Phase4 --trace JSON leaked raw invalid UTF-8 bytes";
                    false -> xat_first_err(
                        [
                            xat_p4g_run(
                                [
                                    CliBin,
                                    "--compiler",
                                    Comp,
                                    "--file",
                                    ExpP,
                                    "--trace",
                                    "tr-exp",
                                    "--run",
                                    "tr-exp",
                                    "--args",
                                    "(41)"
                                ],
                                "",
                                0,
                                ["42", "TRACE {\"fn\":\"tr-exp\""],
                                "Phase4 --trace + (export)"
                            ),
                            xat_p4g_run(
                                [
                                    CliBin,
                                    "--compiler",
                                    Comp,
                                    "--file",
                                    ExpP,
                                    "--shake",
                                    "--trace",
                                    "tr-exp",
                                    "--run",
                                    "tr-exp",
                                    "--args",
                                    "(41)"
                                ],
                                "",
                                0,
                                ["42", "TRACE {\"fn\":\"tr-exp\""],
                                "Phase4 --trace + --shake"
                            ),
                            begin
                                Rfn = sys_exec([CliBin, "--compiler", Comp, "--file", FnP, "--trace", "*", "--run", "tr-run"], ""),
                                case (not (al_car(Rfn) =:= 0)) of
                                    true -> ("Phase4 --trace invalid-UTF8 fn name failed rc=" ++ al_str(al_car(Rfn)) ++ " " ++ xat_trunc(al_nth(2, Rfn), 200));
                                    false -> case ((not al_truthy(xat_contains(al_nth(2, Rfn), "TRACE {\"fn\":\"f\\u00ff\""))) orelse
                                        al_truthy(xat_contains(al_nth(2, Rfn), BadFn))) of
                                        true -> ("Phase4 --trace invalid-UTF8 fn name leaked raw bytes: " ++ xat_trunc(al_nth(2, Rfn), 200));
                                        false -> nil
                                    end
                                end
                            end
                        ]
                    )
                end
            end
    end.

%% Phase 4 part 5: compile the runtime-guards fixture at -O1/-O2 and run stack, flag, file-I/O, and trace-JSON checks.
% !caps: (!fs !exec)
xat_run_phase4_part5(CliBin, Comp, Td) ->
    Lp = xat_put_file(Td, "p4g_guards.aln", xat_p4g_src()),
    B1 = xat_path_join(Td, "p4g_o1"),
    B2 = xat_path_join(Td, "p4g_o2"),
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", Lp, B1, "Phase4 guards -O1") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-o2", Lp, B2, "Phase4 guards -O2") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xat_first_err(
                        [
                            xat_p4g_stack(Comp, B1, B2, Lp),
                            xat_p4g_flags(B1),
                            xat_p4g_files(B1, Td),
                            xat_p4g_trace(CliBin, Comp, Lp, Td)
                        ]
                    )
            end
    end.

%% Phase 4: run all 5 Pass-3 runtime, GC, backtrace, manifest/REPL, and runtime-guard verification parts.
% !caps: (!io !fs !exec)
xat_run_phase4(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    case xat_first_err(
        [
            xat_run_phase4_part1(Comp, EvalBin, Td),
            xat_run_phase4_part2(Comp, Td),
            xat_run_phase4_part3(Comp, Td),
            xat_run_phase4_part4(Comp, Td),
            xat_run_phase4_part5(maps:get("cli", Cfg, nil), Comp, Td)
        ]
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xat_pass(
                T0,
                "Phase 4",
                ("Pass-3 130-arg+61b overflow+qword eq, 2-Gen WB+>6MB tenured+30k weak-sym, " ++ "real backtraces AOT+JIT+fatal, --aln-manifest & --repl-*, stack-overflow LispError, runtime flag validation, non-regular read-file/mmap-file, UTF-8-safe --trace OK")
            )
    end.

%% Return the Phase 5 pure-by-default dialect fixture exercising vectors, `values`/`mv-let`, `fx*`, `case`, HAMT maps, and byte ops.
xat_p5_dialect_src(BytesOut) ->
    string_join(
        [
            "(defun p5-vec (v)",
            "  (let* ((a #(10 20 30)) (b (vec 1 2 3 4)) (c (vec-set b 2 99)) (d (vec-set c -1 77))",
            "         (e '#(foo #(1 \"bar\") (x y))))",
            "    (list (vecp a) (vecp #()) (vecp '(1)) (vec-len a) (length b) (elt b 2)",
            "          (vec-ref a -1) (vec-ref b 2) (vec-ref c 2) (vec-ref d 3)",
            "          (equal a v) (equal b c) (format-sexp e) (format-sexp (list a #())))))",
            "(defun p5-ret2 (a b) (values (fx+ a b) (fx- a b)))",
            "(defun p5-ret8 (x) (values x (fx+ x 1) (fx+ x 2) (fx+ x 3) (fx+ x 4) (fx+ x 5) (fx+ x 6) (fx+ x 7)))",
            "(defun p5-mv-tco (n a b) (if (fx= n 0) (values a b (fx+ a b)) (p5-mv-tco (fx- n 1) b (fx+ a b))))",
            "(defun p5-mv-catch (k) (catch-return (progn (if (fx= k 1) (return-val (values 11 22 33)) nil) (values 44 55 66))))",
            "(defun p5-prod6-mv (a b c d e f) (values (fx+ a b) (fx+ c d) (fx+ e f) f))",
            "(defun p5-prod6-one (a b c d e f) (fx+ (fx+ a b) (fx+ (fx+ c d) (fx+ e (fx* f 100)))))",
            "(defun p5-prod8-mv (a b c d e f g h) (values (fx+ a f) (fx+ g h) f h))",
            "(defun p5-mv ()",
            "  (list",
            "    (mv-let (a b c) (p5-ret2 10 3) (list a b c))",
            "    (mv-let (a b) (values) (list a b))",
            "    (mv-let (a b) (let ((x (p5-ret2 10 3))) 99) (list a b))",
            "    (mv-let (v0 v1 v2 v3 v4 v5 v6 v7 v8) (p5-ret8 10) (list v0 v1 v2 v3 v4 v5 v6 v7 v8))",
            "    (mv-let (x y z) (p5-mv-tco 8 1 2) (list x y z))",
            "    (mv-let (x y z) (p5-mv-catch 1) (list x y z))",
            "    (mv-let (x y z) (p5-mv-catch 0) (list x y z))",
            "    (let ((f (lambda (u) (values (fx* u 2) (fx* u 3)))))",
            "      (mv-let (p q) (funcall f 7) (mv-let (r s) (apply f '(9)) (list p q r s))))",
            "    (mv-let (x y z w) (p5-prod6-mv 1 2 3 4 5 99) (list x y z w))",
            "    (mv-let (x y) (p5-prod6-one 1 2 3 4 5 7) (list x y))",
            "    (mv-let (p q r s) (p5-prod8-mv 10 20 30 40 50 60 70 80) (list p q r s))))",
            "(defun p5-fx (a b)",
            "  (list (fx+ a b) (fx- a b) (fx- a) (fx* a b) (fx/ a b) (fxmod a b)",
            "        (fxand a b) (fxor a b) (fxxor a b) (fxshl a 3) (fxshr a 2)",
            "        (fxshl a (fxand b 7)) (fxshr a (fxand b 7))",
            "        (if (fx< a b) 1 0) (if (fx<= a b) 1 0) (if (fx= a b) 1 0)",
            "        (funcall fx- a) (funcall fx- a b) (funcall fx/ a b) (funcall fxmod a b)))",
            "(defun p5-case-i (k) (case k ((-2 -1) \"neg\") (0 \"z\") (1 \"one\") (3 \"three\") (5 \"five\") (else \"other\")))",
            "(defun p5-case-s (s) (case s ((a b) 1) (\"hi\" 2) (t 9)))",
            "(defun p5-case () (list (p5-case-i -2) (p5-case-i 0) (p5-case-i 2) (p5-case-i 5) (p5-case-i \"x\") (p5-case-s 'b) (p5-case-s \"hi\") (p5-case-s 'z)))",
            "(defun p5-map-build (i n m) (if (fx>= i n) m (p5-map-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
            "(defun p5-map-build-rev (i m) (if (fx< i 0) m (p5-map-build-rev (fx- i 1) (map-put m (string-append \"k\" (number-to-string i)) (list i (fx* i i))))))",
            "(defun p5-map (n)",
            "  (let* ((m0 (make-map)) (m1 (p5-map-build 0 n m0)) (m1r (p5-map-build-rev (fx- n 1) m0))",
            "         (m2 (map-put (map-put (map-put (map-del m1 \"k0\") \"nil-v\" nil) #(1 2) 888) '(p q) 999))",
            "         (m3 (map-put m0 m1 \"nested-ok\")))",
            "    (list (mapp m0) (mapp '(1)) (map-len m0) (map-len m1) (map-len m2)",
            "          (equal m1 m1r) (equal m1 m2)",
            "          (map-has m1 \"k0\") (map-has m2 \"k0\") (map-has m2 \"nil-v\") (map-get m2 \"nil-v\")",
            "          (map-get m2 \"k1\") (map-get m2 #(1 2)) (map-get m2 '(p q)) (map-get m3 m1r)",
            "          (length (map-keys m2)) (format-sexp m0) (format-sexp m1))))",
            "(defun p5-bytes-str () !fs",
            "  (let* ((raw (bytes-concat (list (bytes-byte 65) \"bc\" (bytes-u32 0) (bytes-u64 287454020))))",
            "         (s (bytes-patch-u32 raw 3 1145258561)))",
            "    (list (string-length raw) (string-length s) (char-code-at raw 3) (char-code-at s 3)",
            "          (substring s 0 7) (char-code-at s 0) (char-code-at s -1)",
            "          (string-eq-at \"abcdefghijklmnop\" 0 \"abcdefghijkl\")",
            "          (string-find \"hello world\" \"world\" 0)",
            "          (string-find \"hello world\" \"zzz\" 0)",
            "          (string-join '(\"x\" \"yy\" \"z\") \"-\")",
            ("          (bytes-write-file s \"" ++ BytesOut ++ "\" 493))))")
        ],
        "\n"
    ).

%% Verify every Phase 5 dialect call produces identical expected output across AOT, GC64K, W^X JIT, and reference evaluator.
% !caps: (!fs-ro !exec)
xat_check_p5_calls(Comp, EvalBin, Lp, Bp, Calls) ->
    case (Calls =:= nil orelse Calls =:= []) of
        true -> nil;
        false ->
            C = al_car(Calls),
            Fn = al_car(C),
            Astr = al_car(al_cdr(C)),
            Exp = al_nth(2, C),
            {values, Ok1, Out1, Err1} = xat_exec_check([Bp, "--call", Fn, "--args", Astr], "", ("P5 AOT " ++ Fn)),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= Exp))) of
                true -> ("Phase5 AOT " ++ Fn ++ Astr ++ " mismatch:\n  GOT=" ++ xat_trim(Out1) ++ "\n  EXP=" ++ Exp);
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([Bp, "--gc-size", "65536", "--call", Fn, "--args", Astr], "", ("P5 GC64K " ++ Fn)),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= Exp))) of
                        true -> ("Phase5 GC64K " ++ Fn ++ Astr ++ " mismatch:\n  GOT=" ++ xat_trim(Out2) ++ "\n  EXP=" ++ Exp);
                        false ->
                            {values, Ok3, Out3, Err3} = xat_exec_check([Comp, "--jit-aln", Lp, "--call", Fn, "--args", Astr], "", ("P5 JIT " ++ Fn)),
                            case ((Ok3 =:= nil orelse Ok3 =:= []) orelse (not (xat_trim(Out3) =:= Exp))) of
                                true -> ("Phase5 JIT " ++ Fn ++ Astr ++ " mismatch:\n  GOT=" ++ xat_trim(Out3) ++ "\n  EXP=" ++ Exp);
                                false ->
                                    case xat_oracle_check(EvalBin, Lp, Fn, Astr, Exp, ("Phase5 " ++ Fn)) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            xat_check_p5_calls(Comp, EvalBin, Lp, Bp, al_cdr(Calls))
                                    end
                            end
                    end
            end
    end.

%% Phase 5 dialect check: compile and cross-verify pure dialect builtins and `bytes-write-file` mode 0755.
% !caps: (!fs !exec)
xat_run_phase5_dialect(Comp, EvalBin, Td) ->
    BytesOut = xat_path_join(Td, "p5_bytes_out.bin"),
    Lp = xat_put_file(Td, "p5_dialect.aln", xat_p5_dialect_src(BytesOut)),
    Bp = xat_path_join(Td, "p5_dialect_elf"),
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", Lp, Bp, "Phase5 dialect") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat_check_p5_calls(
                Comp,
                EvalBin,
                Lp,
                Bp,
                [
                    [
                        "p5-vec",
                        "(#(10 20 30))",
                        "(t t nil 3 4 3 30 3 99 77 t nil \"#(foo #(1 \\\"bar\\\") (x y))\" \"(#(10 20 30) #())\")"
                    ],
                    [
                        "p5-mv",
                        "()",
                        "((13 7 nil) (nil nil) (99 nil) (10 11 12 13 14 15 16 17 nil) (55 89 144) (11 22 33) (44 55 66) (14 21 18 27) (3 7 104 99) (715 nil) (70 150 60 80))"
                    ],
                    ["p5-fx", "(-17 5)", "(-12 -22 17 -85 -4 3 5 -17 -22 -136 -5 -544 -1 1 1 0 17 -22 -4 3)"],
                    ["p5-fx", "(17 -5)", "(12 22 -17 -85 -4 -3 17 -5 -22 136 4 136 2 0 0 0 -17 22 -4 -3)"],
                    ["p5-case", "()", "(\"neg\" \"z\" \"other\" \"five\" \"other\" 1 2 9)"],
                    [
                        "p5-map",
                        "(150)",
                        "(t nil 0 150 152 t nil t nil t nil (1 1) 888 999 \"nested-ok\" 152 \"#<map:0>\" \"#<map:150>\")"
                    ],
                    ["p5-bytes-str", "()", "(15 15 0 65 \"AbcABCD\" 65 0 t 6 -1 \"x-yy-z\" t)"]
                ]
            ) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    begin
                        St = sys_stat(BytesOut),
                        case ((St =:= nil orelse St =:= []) orelse (not ((al_nth(2, St) band 511) =:= 493))) of
                            true -> "Phase5 bytes-write-file mode != 0o755 (493)";
                            false -> nil
                        end
                    end
            end
    end.

%% Verify pure-by-default compilation rejects legacy imperative constructs (`defvar`, `setq`, `while`, `!pure`) with expected errors.
% !caps: (!fs !exec)
xat_check_pure_rejects(Comp, Td, Cases) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> nil;
        false ->
            C = al_car(Cases),
            Lbl = al_car(C),
            Src = al_car(al_cdr(C)),
            Tok = al_nth(2, C),
            Lp = xat_put_file(Td, ("p5_bad_" ++ Lbl ++ ".aln"), Src),
            Bp = xat_path_join(Td, ("p5_bad_" ++ Lbl ++ "_elf")),
            Res = sys_exec(
                [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp],
                ""
            ),
            Rc = al_car(Res),
            Err = al_nth(2, Res),
            case ((Rc =:= 0) orelse (not al_truthy(xat_contains(Err, Tok)))) of
                true -> ("Phase5 pure-by-default did not reject " ++ Lbl ++ " (want " ++ Tok ++ "): rc=" ++ al_str(Rc) ++ " err=" ++ Err);
                false -> xat_check_pure_rejects(Comp, Td, al_cdr(Cases))
            end
    end.

%% Phase 5 tooling check: verify `--shake`, `--profile`, `xa-jit-call` GC evacuation, and `--compile-daemon`.
% !caps: (!fs !exec)
xat_run_phase5_tools(Comp, Td) ->
    ShLp = xat_put_file(
        Td,
        "p5_shake.aln",
        "(export entry)\n(defun-local loop-sum (n acc) (if (<= n 0) acc (loop-sum (- n 1) (+ acc n))))\n(defun dead-fn (x) \"DEAD_SHAKEN_MARKER\")\n(defun entry (n) (loop-sum (+ n 0) 0))\n"
    ),
    ShBp = xat_path_join(Td, "p5_shake_elf"),
    PrBp = xat_path_join(Td, "p5_prof_elf"),
    JcLp = xat_path_join(Td, "p5_jitcall.aln"),
    DmLp = xat_path_join(Td, "p5_dm.aln"),
    DmBp = xat_path_join(Td, "p5_dm_elf"),
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", ShLp, ShBp, "Phase5 --shake") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                {values, Ok1, Out1, Err1} = xat_exec_check([ShBp, "--call", "entry", "--args", "(100)"], "", "Phase5 shaken entry"),
                case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= "5050"))) of
                    true -> ("Phase5 shaken entry mismatch: " ++ Out1);
                    false ->
                        RDead = sys_exec([ShBp, "--call", "dead-fn", "--args", "(1)"], ""),
                        case (al_car(RDead) =:= 0) of
                            true -> "Phase5 shaken dead-fn should fail!";
                            false -> case al_truthy(xat_contains(read_file(ShBp), "DEAD_SHAKEN_MARKER")) of
                                true -> "Phase5 DEAD_SHAKEN_MARKER still in shaken binary!";
                                false -> xat_bind_ok(
                                    okp(outp, errp),
                                    xat_exec_check(
                                        [
                                            Comp,
                                            "--call",
                                            "xa-compile-air-m4b-elf-full-prof",
                                            "--aln-file-arg",
                                            ShLp,
                                            "--args",
                                            "(\"all\" t t t nil nil nil)",
                                            "--out-elf",
                                            PrBp
                                        ],
                                        "",
                                        "Phase5 --profile"
                                    ),
                                    begin
                                        {values, Ok2, Out2, Err2} = xat_exec_check([PrBp, "--profile", "--call", "entry", "--args", "(200)"], "", "Phase5 profile run"),
                                        case ((Ok2 =:= nil orelse Ok2 =:= []) orelse
                                            (not (xat_trim(Out2) =:= "20100")) orelse
                                            (not al_truthy(xat_contains(Err2, "PROFILE_TOP:"))) orelse
                                            (not al_truthy(xat_contains(Err2, "loop-sum calls=1 ")))) of
                                            true -> ("Phase5 --profile mismatch out=" ++ Out2 ++ " err=" ++ Err2);
                                            false ->
                                                write_file(
                                                    JcLp,
                                                    ("(defun churn-jc (i g) (if (fx< i 3000) (churn-jc (fx+ i 1) (cons i g)) g))\n" ++ "(defun run-jc () !jit (let ((r (xa-jit-call '((defun mk (n) (list (fx+ n 1) \"jit-evac-ok\" (vec \"vstr\" n) (map-put (make-map) 'k n)))) \"mk\" '(41))) (_c (churn-jc 0 nil))) (list (nth 0 r) (nth 1 r) (nth 2 r) (map-get (nth 3 r) 'k))))\n")
                                                ),
                                                {values, Ok3, Out3, Err3} = xat_exec_check(
                                                    [Comp, "--gc-size", "65536", "--jit-aln", JcLp, "--call", "run-jc"],
                                                    "",
                                                    "Phase5 xa-jit-call"
                                                ),
                                                case ((Ok3 =:= nil orelse Ok3 =:= []) orelse
                                                    (not (xat_trim(Out3) =:= "(42 \"jit-evac-ok\" #(\"vstr\" 41) 41)"))) of
                                                    true -> ("Phase5 xa-jit-call evac mismatch: " ++ Out3);
                                                    false ->
                                                        write_file(DmLp, "(defun sq (x) (fx* x x))\n"),
                                                        {values, Ok4, Out4, Err4} = xat_exec_check(
                                                            [Comp, "--compile-daemon"],
                                                            ("file\t" ++ DmLp ++ "\t" ++ DmBp ++ "\nquit\n"),
                                                            "Phase5 --compile-daemon"
                                                        ),
                                                        case ((Ok4 =:= nil orelse Ok4 =:= []) orelse (not al_truthy(xat_contains(Out4, ("OK " ++ DmBp))))) of
                                                            true -> ("Phase5 --compile-daemon failed: " ++ Out4);
                                                            false ->
                                                                {values, Ok5, Out5, Err5} = xat_exec_check([DmBp, "--call", "sq", "--args", "(11)"], "", "Phase5 daemon binary"),
                                                                case ((Ok5 =:= nil orelse Ok5 =:= []) orelse (not (xat_trim(Out5) =:= "121"))) of
                                                                    true -> ("Phase5 daemon sq(11) mismatch: " ++ Out5);
                                                                    false -> nil
                                                                end
                                                        end
                                                end
                                        end
                                    end
                                )
                            end
                        end
                end
            end
    end.

%% Return the Phase 5 actor fixture covering spawn/send/recv/monitor, 2500-hop ring, nested closure capture safety, and 1MiB zero-copy.
xat_p5_actors_src() ->
    string_join(
        [
            "(defun p5-worker-sq (parent id n) !actors (send parent (vec id (self) (map-put (map-put (make-map) 'id id) 'val (* n n)))))",
            "(defun p5-collect (k acc) !actors (if (fx<= k 0) acc (p5-collect (fx- k 1) (cons (recv) acc))))",
            "(defun p5-sum-vals (xs acc) (if (null xs) acc (p5-sum-vals (cdr xs) (+ acc (map-get (vec-ref (car xs) 2) 'val)))))",
            "(defun p5-actors () (!net !actors)",
            "  (let* ((me (self))",
            "         (p1 (spawn p5-worker-sq (list me 1 11)))",
            "         (p2 (spawn p5-worker-sq (list me 2 12)))",
            "         (p3 (spawn p5-worker-sq (list me 3 13)))",
            "         (p4 (spawn p5-worker-sq (list me 4 14)))",
            "         (res (p5-collect 4 nil))",
            "         (to0 (recv-timeout 10))",
            "         (mon-dead (progn (monitor (make-pid 0 99999)) (recv)))",
            "         (p5 (spawn (lambda (par) (progn (recv) (send par 'hi-mon))) (list me)))",
            "         (_m (monitor p5)) (_go (send p5 'go))",
            "         (mA (recv)) (mB (recv))",
            "         (got-hi (or (equal mA 'hi-mon) (equal mB 'hi-mon)))",
            "         (got-down (or (and (pairp mA) (eq (car mA) 'down) (eq (nth 2 mA) 'normal))",
            "                       (and (pairp mB) (eq (car mB) 'down) (eq (nth 2 mB) 'normal))))",
            "         (_s (send me 'queued))",
            "         (to1 (recv-timeout 50)))",
            "    (list (pidp me) (pidp p1) (pidp 42) (p5-sum-vals res 0) to0",
            "          (list (car mon-dead) (nth 2 mon-dead)) got-hi got-down to1)))",
            "(defun p5-ring-hop (next rem) !actors (if (fx<= rem 0) nil (let ((x (recv))) (send next (fx+ x 1)) (p5-ring-hop next (fx- rem 1)))))",
            "(defun p5-ring-drv (t0 k acc) !actors (if (fx<= k 0) acc (progn (send t0 acc) (p5-ring-drv t0 (fx- k 1) (recv)))))",
            "(defun p5-ring () !actors (let* ((me (self)) (p (spawn p5-ring-hop (list me 2500)))) (p5-ring-drv p 2500 0)))",
            "(defun p5-capture-list (n acc)",
            "  (if (fx<= n 0) acc (p5-capture-list (fx- n 1) (cons n acc))))",
            "(defun p5-capture-grandchild (me a holder) !actors",
            "  (recv)",
            "  (send me (list (eq a (at holder 0)) (car a) (len (p5-capture-list 12000 nil)))))",
            "(defun p5-capture-nested () !actors",
            "  (let* ((me (self)) (a (p5-capture-list 6000 nil)) (holder (vec a))",
            "         (p (spawn (lambda ()",
            "              (recv)",
            "              (send me (spawn (lambda () (p5-capture-grandchild me a holder)) nil))) nil)))",
            "    (monitor p) (send p 'go)",
            "    (let ((child (recv-timeout 2000)) (down (recv-timeout 2000)))",
            "      (if (and (eq (car child) 'ok) (pidp (cdr child)) (eq (nth 3 down) 'normal))",
            "        (progn (send (cdr child) 'go) (recv-timeout 2000))",
            "        (list child down)))))",
            "(defun p5-capture-repeat (n a holder) !actors",
            "  (if (fx<= n 0) 'capture-ok",
            "    (let* ((me (self)) (p (spawn (lambda ()",
            "              (recv) (send me (eq a (at holder 0)))) nil)))",
            "      (monitor p) (send p 'go)",
            "      (let ((same (recv-timeout 2000)) (down (recv-timeout 2000)))",
            "        (if (and (equal same '(ok . t)) (eq (nth 3 down) 'normal))",
            "          (p5-capture-repeat (fx- n 1) a holder)",
            "          (list same down))))))",
            "(defun p5-capture-decode () !actors",
            "  (let* ((me (self)) (a (p5-capture-list 1000 nil)) (holder (vec a))",
            "         (args (p5-capture-list 14000 nil)))",
            "    (spawn (lambda (xs)",
            "      (send me (list (eq a (at holder 0)) (car a) (len xs) (at xs 13999))))",
            "      (list args))",
            "    (recv-timeout 2000)))",
            "(defun p5-statm-space (s i)",
            "  (if (fx= (at s i) 32) i (p5-statm-space s (fx+ i 1))))",
            "(defun p5-vm-pages () !fs-ro",
            "  (let ((s (read-file \"/proc/self/statm\"))) (int (sub s 0 (p5-statm-space s 0)))))",
            "(defun p5-captures () (!actors !fs-ro)",
            "  (let* ((nested (p5-capture-nested)) (decoded (p5-capture-decode))",
            "         (a (p5-capture-list 4500 nil)) (holder (vec a))",
            "         (warm (p5-capture-repeat 5 a holder)) (_ (recv-timeout 20)) (before (p5-vm-pages))",
            "         (repeat (p5-capture-repeat 180 a holder)) (_ (recv-timeout 20))",
            "         (growth (fx- (p5-vm-pages) before)))",
            "    (list nested decoded warm repeat (fx< growth 4096))))",
            "(defun p5-dbl (s k) (if (fx<= k 0) s (p5-dbl (string-append s s) (fx- k 1))))",
            "(defun p5-echo-bin (par) !actors (let ((b (recv))) (send par (list (string-length b) (char-code-at b 0) (char-code-at b -1) b))))",
            "(defun p5-zerocopy () !actors",
            "  (let* ((me (self)) (big (p5-dbl \"ABCDEFGH\" 17)) (_ (send me big)) (sb (recv))",
            "         (w1 (spawn p5-echo-bin (list me))) (w2 (spawn p5-echo-bin (list me))))",
            "    (send w1 sb) (send w2 sb)",
            "    (let* ((r1 (recv)) (r2 (recv)) (b1 (nth 3 r1)) (b2 (nth 3 r2)))",
            "      (list (car r1) (cadr r1) (nth 2 r1) (eq sb b1) (eq b1 b2) (equal b1 big)))))"
        ],
        "\n"
    ).

%% Background actor spawning a JIT Node-1 TCP server process and forwarding its exit result to the test coordinator.
% !caps: (!actors !exec)
xat_tcp_n1_worker(Parent, Comp, N1Lp) ->
    (Parent ! sys_exec([Comp, "--jit-aln", N1Lp, "--call", "run-n1"], "")).

%% Run a two-process TCP exchange: spawn the JIT node 1 from `n1-lp`, run the node 2 binary `n2-bp`, and require
%% both to exit 0 with node 2 printing `exp-n2` and node 1 printing `bye`; returns nil or a labeled error.
% !caps: (!actors !exec)
xat_tcp_pair_run(Comp, N1Lp, N2Bp, ExpN2, Label) ->
    Me = self(),
    _W = spawn(fun() -> xat_tcp_n1_worker(Me, Comp, N1Lp) end),
    Early = receive AlMsg_1 -> AlMsg_1 after 750 -> nil end,
    case (not (Early =:= nil orelse Early =:= [])) of
        true -> (Label ++ " TCP Node1 exited prematurely: " ++ format_sexp(Early));
        false ->
            RN2 = sys_exec([N2Bp, "--call", "run-n2"], ""),
            MN1 = receive AlMsg_2 -> AlMsg_2 after 15000 -> nil end,
            case (MN1 =:= nil orelse MN1 =:= []) of
                true -> (Label ++ " TCP Node1 timed out!");
                false ->
                    RN1 = al_cdr(MN1),
                    case (not (al_car(RN1) =:= 0)) of
                        true -> (Label ++ " TCP Node1 rc=" ++ al_str(al_car(RN1)) ++ " err=" ++ al_nth(2, RN1));
                        false -> case (not (al_car(RN2) =:= 0)) of
                            true -> (Label ++ " TCP Node2 rc=" ++ al_str(al_car(RN2)) ++ " err=" ++ al_nth(2, RN2));
                            false -> case (not (xat_trim(al_car(al_cdr(RN2))) =:= ExpN2)) of
                                true -> (Label ++ " TCP Node2 mismatch: " ++ al_car(al_cdr(RN2)));
                                false -> case (not (xat_trim(al_car(al_cdr(RN1))) =:= "bye")) of
                                    true -> (Label ++ " TCP Node1 stdout mismatch: " ++ al_car(al_cdr(RN1)));
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% Run the closure-capture GC/VM-growth actor check under 64KB GC to verify captures survive parent exit without leaking memory.
% !caps: !exec
xat_check_p5_actor_captures(Bin) ->
    xat_bind_ok(
        ok(out, err),
        xat_exec_check([Bin, "--gc-size", "65536", "--call", "p5-captures"], "", "Phase5 closure captures"),
        case (xat_trim(out) =:= "((ok t 1 12000) (ok t 1 14000 14000) capture-ok capture-ok t)") of
            true -> nil;
            false -> ("Phase5 closure captures mismatch: " ++ out)
        end
    ).

%% Phase 5 actors & distributed TCP check: verify local actors, ring, zero-copy binaries, and 2-process TCP remote JIT.
% !caps: (!io !fs !exec !actors)
xat_run_phase5_actors_tcp(Comp, EvalBin, Td) ->
    ActLp = xat_put_file(Td, "p5_actors.aln", xat_p5_actors_src()),
    ActBp = xat_path_join(Td, "p5_actors_elf"),
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", ActLp, ActBp, "Phase5 actors") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat_check_p5_calls(
                Comp,
                EvalBin,
                ActLp,
                ActBp,
                [["p5-actors", "()", "(t t nil 630 nil (down noproc) t t (ok . queued))"]]
            ) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xat_check_p5_actor_captures(ActBp) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            begin
                                {values, OkR, OutR, ErrR} = xat_exec_check([ActBp, "--gc-size", "65536", "--call", "p5-ring"], "", "Phase5 p5-ring"),
                                case ((OkR =:= nil orelse OkR =:= []) orelse (not (xat_trim(OutR) =:= "2500"))) of
                                    true -> ("Phase5 p5-ring mismatch: " ++ OutR);
                                    false ->
                                        {values, OkZ, OutZ, ErrZ} = xat_exec_check([ActBp, "--gc-size", "65536", "--call", "p5-zerocopy"], "", "Phase5 p5-zerocopy"),
                                        case ((OkZ =:= nil orelse OkZ =:= []) orelse (not (xat_trim(OutZ) =:= "(1048576 65 72 t t t)"))) of
                                            true -> ("Phase5 p5-zerocopy mismatch: " ++ OutZ);
                                            false ->
                                                Base = (29500 + al_mod(sys_time_ns(), 3000)),
                                                P1S = al_str(Base),
                                                P2S = al_str((Base + 1)),
                                                N1Lp = xat_put_file(
                                                    Td,
                                                    "p5_n1.aln",
                                                    ("(defun run-n1 () (!net !actors !jit) (progn (node-listen 1 " ++ P1S ++ ") " ++ "(let* ((msg (recv)) (rpid (nth 0 msg)) (rport (nth 1 msg)) " ++ "(code (nth 2 msg)) (fn (nth 3 msg)) (pay (nth 4 msg)) " ++ "(ans (xa-jit-call code fn (list pay)))) " ++ "(node-connect 2 \"127.0.0.1\" rport) " ++ "(send rpid (list 'dist-ok (self) ans)) (recv))))\n")
                                                ),
                                                N2Lp = xat_put_file(
                                                    Td,
                                                    "p5_n2.aln",
                                                    ("(defun run-n2 () (!net !actors) (progn (node-listen 2 " ++ P2S ++ ") " ++ "(node-connect 1 \"127.0.0.1\" " ++ P1S ++ ") " ++ "(node-connect 1 \"127.0.0.1\" " ++ P1S ++ ") " ++ "(let* ((rm (make-pid 1 1)) " ++ "(code '((defun rev (m) (list (map-get m 'k) (* (map-get m 'n) 2) (f64-vecp (map-get m 'fv)) (len (map-get m 'fv)) (f64->int (f64-vec-sum (map-get m 'fv))) (f64-vecp (map-get m 'fv0)) (len (map-get m 'fv0)) (len (map-get m 'big)))))) " ++ "(m (map-put (map-put (map-put (map-put (map-put (make-map) 'k 'tcp) 'n 1000000000000000000000000000000) 'fv (f64-vec-from-list (list (f64/ (f64 3) (f64 2)) (f64/ (f64 5) (f64 2))))) 'fv0 (f64-vec-from-list nil)) 'big (u8-vec-make 4194304 65)))) " ++ "(send rm (list (self) " ++ P2S ++ " code \"rev\" m)) " ++ "(let ((ans (recv))) (send rm 'bye) ans))))\n")
                                                ),
                                                N2Bp = xat_path_join(Td, "p5_n2_elf"),
                                                case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", N2Lp, N2Bp, "Phase5 n2") of
                                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                    _ ->
                                                        xat_tcp_pair_run(
                                                            Comp,
                                                            N1Lp,
                                                            N2Bp,
                                                            "(dist-ok #<pid:1.1> (tcp 2000000000000000000000000000000 t 2 4 t 0 4194304))",
                                                            "Phase5"
                                                        )
                                                end
                                        end
                                end
                            end
                    end
            end
    end.

%% Convert a 0..15 nibble to an uppercase hex digit for `/proc/net/tcp` port matching.
xat_sec_net_hexd(N) ->
    al_sub("0123456789ABCDEF", N, al_wrap((N + 1))).

%% Format a 16-bit TCP port as 4 uppercase hex digits matching `/proc/net/tcp`.
xat_sec_net_hex4(N) ->
    (xat_sec_net_hexd(((N bsr 12) band 15)) ++ xat_sec_net_hexd(((N bsr 8) band 15)) ++ xat_sec_net_hexd(((N bsr 4) band 15)) ++ xat_sec_net_hexd((N band 15))).

%% Return the SecNet TCP actor listener/client fixture collecting all received messages up to `"good"`.
xat_sec_net_src() ->
    string_join(
        [
            "(def sec-net-drain (acc) !actors",
            "  (let ((m (recv-timeout 400)))",
            "    (if (null m) (reverse acc) (sec-net-drain (cons (cdr m) acc)))))",
            "(def sec-net-loop (acc ms) !actors",
            "  (let ((m (recv-timeout ms)))",
            "    (if (null m)",
            "      (reverse acc)",
            "      (if (equal (cdr m) \"good\")",
            "        (sec-net-drain (cons (cdr m) acc))",
            "        (sec-net-loop (cons (cdr m) acc) ms)))))",
            "(def sec-net-srv (port ms) (!net !actors) (progn (node-listen 7 port) (sec-net-loop nil ms)))",
            "(def sec-net-cli (tag port) (!net !actors)",
            "  (progn (node-connect 7 \"127.0.0.1\" port) (send (make-pid 7 1) tag) (recv-timeout 300) 1))"
        ],
        "\n"
    ).

%% Build an `env` command invoking a binary with controlled `ALIEN_NODE_COOKIE` and cleared/overridden `ALIEN_NODE_BIND`.
xat_sec_net_argv(Cookie, Extra, Bin, Args) ->
    ["/usr/bin/env" | ["-u" | ["ALIEN_NODE_BIND" | al_cons(("ALIEN_NODE_COOKIE=" ++ Cookie), (Extra ++ al_cons(Bin, Args)))]]].

%% Actor wrapper executing a SecNet server or fake peer subprocess and sending its tagged result back.
% !caps: (!actors !exec)
xat_sec_net_srv_worker(Parent, Tag, Argv) ->
    (Parent ! [Tag, sys_exec(Argv, "")]).

%% Actor opening a raw TCP connection that reads the challenge and stays idle to verify the ~5s handshake timeout.
% !caps: (!io !exec !actors)
xat_sec_net_idle_worker(Parent, Port) ->
    T0 = sys_time_ns(),
    Res = sys_exec(
        [
            "/bin/bash",
            "-c",
            ("exec 3<>/dev/tcp/127.0.0.1/" ++ al_str(Port) ++ "; head -c 40 <&3 >/dev/null; read -t 12 -n 1 -u 3 x; exit $?")
        ],
        ""
    ),
    (Parent ! [idle, [al_car(Res), xat_ms_since(T0)]]).

%% Inject an unauthenticated raw actor frame over `/dev/tcp` to verify listeners drop unauthenticated payloads.
% !caps: !exec
xat_sec_net_inject(Port) ->
    sys_exec(
        [
            "/bin/bash",
            "-c",
            ("exec 3<>/dev/tcp/127.0.0.1/" ++ al_str(Port) ++ "; " ++ "printf '\\x45\\x00\\x00\\x00\\x01\\x00\\x00\\x00\\x07\\x00\\x00\\x00\\x03\\x40\\x00\\x00\\x00INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF' >&3; sleep 0.3")
        ],
        ""
    ).

%% Invoke the compiled SecNet client with a given cookie, tag, and port.
% !caps: !exec
xat_sec_net_client(Bin, Cookie, Tag, Port) ->
    sys_exec(
        xat_sec_net_argv(
            Cookie,
            nil,
            Bin,
            ["--call", "sec-net-cli", "--args", ("(\"" ++ Tag ++ "\" " ++ al_str(Port) ++ ")")]
        ),
        ""
    ).

%% Invoke the reference evaluator's SecNet client with a given cookie, tag, and port.
% !caps: !exec
xat_sec_net_eval_client(EvalBin, Lp, Cookie, Tag, Port) ->
    sys_exec(
        xat_sec_net_argv(
            Cookie,
            nil,
            EvalBin,
            [
                "--eval-file",
                Lp,
                "--call",
                "sec-net-cli",
                "--args",
                ("(\"" ++ Tag ++ "\" " ++ al_str(Port) ++ ")")
            ]
        ),
        ""
    ).

%% Fire raw-frame injection, wrong-cookie, and wrong-length-cookie attack attempts at a SecNet listener.
% !caps: !exec
xat_sec_net_battery(Bin, Port, Ck) ->
    _A = xat_sec_net_inject(Port),
    _B = xat_sec_net_client(Bin, (Ck ++ "B"), "bad-cookie", Port),
    _C = xat_sec_net_client(Bin, (Ck ++ "AA"), "bad-length", Port),
    true.

%% Check whether `/proc/net/tcp` text contains every expected listening socket entry.
xat_sec_net_all_in(Txt, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false -> case al_truthy(xat_contains(Txt, al_car(Keys))) of
            true -> xat_sec_net_all_in(Txt, al_cdr(Keys));
            false -> nil
        end
    end.

%% Poll `/proc/net/tcp` until all expected test listeners enter LISTEN state (or retries expire).
% !caps: !exec
xat_sec_net_wait_listen(Keys, N) ->
    case (N =< 0) of
        true -> nil;
        false ->
            Txt = al_car(al_cdr(sys_exec(["/bin/cat", "/proc/net/tcp"], ""))),
            case al_truthy(xat_sec_net_all_in(Txt, Keys)) of
                true -> Txt;
                false ->
                    sys_exec(["sleep", "0.1"], ""),
                    xat_sec_net_wait_listen(Keys, al_wrap((N - 1)))
            end
    end.

%% Check whether all required worker tags have reported back into the accumulator alist.
xat_sec_net_have_all(Needs, Acc) ->
    case (Needs =:= nil orelse Needs =:= []) of
        true -> true;
        false -> case al_null(assoc(al_car(Needs), Acc)) of
            true -> nil;
            false -> xat_sec_net_have_all(al_cdr(Needs), Acc)
        end
    end.

%% Receive tagged worker results until every expected tag arrives or the 30s timeout expires.
% !caps: !actors
xat_sec_net_collect(Needs, Acc) ->
    case al_truthy(xat_sec_net_have_all(Needs, Acc)) of
        true -> Acc;
        false ->
            M = receive AlMsg_1 -> AlMsg_1 after 30000 -> nil end,
            case (M =:= nil orelse M =:= []) of
                true -> Acc;
                false -> xat_sec_net_collect(Needs, al_cons(al_cdr(M), Acc))
            end
    end.

%% Verify a SecNet listener exited cleanly and delivered solely the single authenticated `"good"` message.
xat_sec_net_srv_ok(Acc, Tag) ->
    E = assoc(Tag, Acc),
    case (E =:= nil orelse E =:= []) of
        true -> ("SecNet " ++ al_str(Tag) ++ " server never finished");
        false ->
            Res = al_car(al_cdr(E)),
            case (not (al_car(Res) =:= 0)) of
                true -> ("SecNet " ++ al_str(Tag) ++ " server rc=" ++ al_str(al_car(Res)) ++ " err=" ++ xat_trunc(al_nth(2, Res), 200));
                false -> case (xat_trim(al_car(al_cdr(Res))) =:= "(\"good\")") of
                    true -> nil;
                    false -> ("SecNet " ++ al_str(Tag) ++ " delivered " ++ xat_trunc(al_car(al_cdr(Res)), 200) ++ " (expected only the authenticated message)")
                end
            end
    end.

%% Verify `node-listen` and `node-connect` reject missing/short cookies and invalid `ALIEN_NODE_BIND` addresses.
% !caps: (!fs-ro !exec)
xat_sec_net_neg(Bin, EvalBin, Lp) ->
    Arg = ["--call", "sec-net-srv", "--args", "(29990 100)"],
    Carg = ["--call", "sec-net-cli", "--args", "(\"x\" 29990)"],
    xat_first_err(
        [
            xat_expect_fail_tokens(
                ["/usr/bin/env" | ["-u" | ["ALIEN_NODE_COOKIE" | al_cons(Bin, Arg)]]],
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-listen without cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("", nil, Bin, Arg),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-listen empty cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("0123456789abcde", nil, Bin, Arg),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-listen 15-byte cookie"
            ),
            xat_expect_fail_tokens(
                ["/usr/bin/env" | ["-u" | ["ALIEN_NODE_COOKIE" | al_cons(Bin, Carg)]]],
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-connect without cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("short", nil, Bin, Carg),
                ["ALIEN_NODE_COOKIE"],
                "SecNet node-connect short cookie"
            ),
            xat_expect_fail_tokens(
                xat_sec_net_argv("0123456789abcdef", ["ALIEN_NODE_BIND=not-an-ip"], Bin, Arg),
                ["ALIEN_NODE_BIND"],
                "SecNet node-listen invalid ALIEN_NODE_BIND"
            ),
            case ((not (EvalBin =:= "")) andalso al_truthy(xat_stat_exists(EvalBin))) of
                true ->
                    xat_expect_fail_tokens(
                        ["/usr/bin/env" | ["-u" | ["ALIEN_NODE_COOKIE" | [EvalBin | ["--eval-file", Lp, "--call", "sec-net-srv", "--args", "(29990 100)"]]]]],
                        ["ALIEN_NODE_COOKIE"],
                        "SecNet evaluator node-listen without cookie"
                    );
                false -> nil
            end
        ]
    ).

%% TCP port bands are disjoint and below the kernel ephemeral range (32768+) so phases can run
%% in parallel: 5/hs 12000-18902, 6/eval 19000-19990, 5/pos 20000-24903, 16 25000-28499,
%% 23 regress 28902-28903, 5/actors 29500-32500.
%% Verify default loopback binding, explicit `ALIEN_NODE_BIND=0.0.0.0`, attack rejection, 5s idle timeout, and authenticated delivery.
% !caps: (!io !fs-ro !exec !actors)
xat_sec_net_pos(Bin, EvalBin, Lp) ->
    HaveEval = case (not (EvalBin =:= "")) of true -> xat_stat_exists(EvalBin); false -> nil end,
    Base = al_wrap((20000 + al_mod((sys_time_ns() bsr 7), 4901))),
    P1 = Base,
    P2 = al_wrap((Base + 1)),
    P3 = al_wrap((Base + 2)),
    P4 = al_wrap((Base + 3)),
    Ckb = ("sec-net-cookie-" ++ al_str(sys_time_ns()) ++ "-"),
    Ck = (Ckb ++ "A"),
    Me = self(),
    K1 = ("0100007F:" ++ xat_sec_net_hex4(P1) ++ " 00000000:0000 0A"),
    K1Any = ("00000000:" ++ xat_sec_net_hex4(P1) ++ " 00000000:0000 0A"),
    K2Any = ("00000000:" ++ xat_sec_net_hex4(P2) ++ " 00000000:0000 0A"),
    K3 = ("0100007F:" ++ xat_sec_net_hex4(P3) ++ " 00000000:0000 0A"),
    K4 = ("0100007F:" ++ xat_sec_net_hex4(P4) ++ " 00000000:0000 0A"),
    _W1 = spawn(fun() -> xat_sec_net_srv_worker(Me, w1, xat_sec_net_argv(
    Ck,
    nil,
    Bin,
    ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P1) ++ " 20000)")]
)) end),
    _W2 = spawn(fun() -> xat_sec_net_srv_worker(Me, w2, xat_sec_net_argv(
    Ck,
    ["ALIEN_NODE_BIND=0.0.0.0"],
    Bin,
    ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P2) ++ " 20000)")]
)) end),
    _W3 = spawn(fun() -> xat_sec_net_srv_worker(Me, w3, xat_sec_net_argv(
    Ck,
    nil,
    Bin,
    ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P3) ++ " 20000)")]
)) end),
    _W4 = case al_truthy(HaveEval) of
        true ->
            spawn(fun() -> xat_sec_net_srv_worker(Me, w4, xat_sec_net_argv(
    Ck,
    nil,
    EvalBin,
    ["--eval-file", Lp, "--call", "sec-net-srv", "--args", ("(" ++ al_str(P4) ++ " 20000)")]
)) end);
        false -> nil
    end,
    Tcp = xat_sec_net_wait_listen(
        case al_truthy(HaveEval) of
            true -> [K1, K2Any, K3, K4];
            false -> [K1, K2Any, K3]
        end,
        80
    ),
    case (Tcp =:= nil orelse Tcp =:= []) of
        true -> ("SecNet listeners (127.0.0.1:" ++ al_str(P1) ++ ", ALIEN_NODE_BIND 0.0.0.0:" ++ al_str(P2) ++ ", 127.0.0.1:" ++ al_str(P3) ++ ") not found in /proc/net/tcp");
        false -> case al_truthy(xat_contains(Tcp, K1Any)) of
            true -> ("SecNet node-listen bound 0.0.0.0:" ++ al_str(P1) ++ " by default (must be loopback only)");
            false -> _Idle = spawn(fun() -> xat_sec_net_idle_worker(Me, P3) end),
            _A = xat_sec_net_battery(Bin, P1, Ckb),
            _D = xat_sec_net_client(Bin, Ck, "good", P1),
            _E = xat_sec_net_client(Bin, Ck, "good", P2),
            _G = case al_truthy(HaveEval) of
                true ->
                    xat_sec_net_battery(Bin, P4, Ckb),
                    xat_sec_net_eval_client(EvalBin, Lp, (Ckb ++ "B"), "bad-cookie", P4),
                    xat_sec_net_client(Bin, Ck, "good", P4);
                false -> nil
            end,
            Acc1 = xat_sec_net_collect([idle], nil),
            _F = case al_truthy(HaveEval) of
                true -> xat_sec_net_eval_client(EvalBin, Lp, Ck, "good", P3);
                false -> xat_sec_net_client(Bin, Ck, "good", P3)
            end,
            Acc = xat_sec_net_collect(
                case al_truthy(HaveEval) of
                    true -> [w1, w2, w3, w4, idle];
                    false -> [w1, w2, w3, idle]
                end,
                Acc1
            ),
            Idle = assoc(idle, Acc),
            xat_first_err(
                [
                    xat_sec_net_srv_ok(Acc, w1),
                    xat_sec_net_srv_ok(Acc, w2),
                    xat_sec_net_srv_ok(Acc, w3),
                    case al_truthy(HaveEval) of
                        true -> xat_sec_net_srv_ok(Acc, w4);
                        false -> nil
                    end,
                    case (Idle =:= nil orelse Idle =:= []) of
                        true -> "SecNet idle unauthenticated connection result missing";
                        false ->
                            Rc = al_car(al_car(al_cdr(Idle))),
                            Ms = al_car(al_cdr(al_car(al_cdr(Idle)))),
                            case (not (Rc =:= 1)) of
                                true -> ("SecNet idle unauthenticated socket was not closed by the listener (rc=" ++ al_str(Rc) ++ ")");
                                false -> case ((Ms < 3500) orelse (Ms > 7500)) of
                                    true -> ("SecNet handshake timeout not ~5 s: closed after " ++ al_str(Ms) ++ " ms");
                                    false -> nil
                                end
                            end
                    end
                ]
            )
        end
    end.

%% Compile the SecNet fixture and run negative, positive, mutual-handshake, and SHA-256/HMAC KAT security suites.
% !caps: (!io !fs !exec !actors)
xat_sec_net_run(Comp, EvalBin, Td) ->
    Lp = xat_path_join(Td, "sec_net.aln"),
    Bp = xat_path_join(Td, "sec_net_elf"),
    case (not al_truthy(xat_stat_exists("/bin/bash"))) of
        true -> "SecNet needs /bin/bash (/dev/tcp raw client)";
        false ->
            write_file(Lp, xat_sec_net_src()),
            case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", Lp, Bp, "SecNet compile") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xat_first_err(
                        [
                            xat_sec_net_neg(Bp, EvalBin, Lp),
                            xat_sec_net_pos(Bp, EvalBin, Lp),
                            xat_sec_net_hs(Comp, Bp, Td),
                            xat_sec_kat_run(Comp, EvalBin, Td)
                        ]
                    )
            end
    end.

%% Return the FIPS 180-4 SHA-256 and RFC 4231 HMAC-SHA256 known-answer, reference-parity, type-error, and sandbox fuel fixture.
xat_sec_kat_src() ->
    string_join(
        [
            "(def hx-d (n) (substring \"0123456789abcdef\" n (+ n 1)))",
            "(def hx-loop (s i n acc)",
            "  (if (>= i n)",
            "    (bytes-concat (reverse acc))",
            "    (let ((c (char-code-at s i)))",
            "      (hx-loop s (+ i 1) n (cons (hx-d (fxand c 15)) (cons (hx-d (fxshr c 4)) acc))))))",
            "(def hx (s) (hx-loop s 0 (string-length s) nil))",
            "(def rep-n (s n)",
            "  (if (<= n 0)",
            "    \"\"",
            "    (if (= n 1)",
            "      s",
            "      (let ((h (rep-n s (fxshr n 1))))",
            "        (if (= (fxand n 1) 1) (cat h h s) (cat h h))))))",
            "(def ramp-loop (i n acc)",
            "  (if (> i n) (bytes-concat (reverse acc)) (ramp-loop (+ i 1) n (cons (bytes-byte i) acc))))",
            "(def sec-kat ()",
            "  (list",
            "    (equal (hx (sha256 \"\")) \"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\")",
            "    (equal (hx (sha256 \"abc\")) \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
            "    (equal (hx (sha256 \"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq\")) \"248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1\")",
            "    (equal (hx (sha256 \"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu\")) \"cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1\")",
            "    (equal (hx (sha256 (rep-n \"a\" 1000000))) \"cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 11) 20) \"Hi There\")) \"b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7\")",
            "    (equal (hx (hmac-sha256 \"Jefe\" \"what do ya want for nothing?\")) \"5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 20) (rep-n (bytes-byte 221) 50))) \"773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe\")",
            "    (equal (hx (hmac-sha256 (ramp-loop 1 25 nil) (rep-n (bytes-byte 205) 50))) \"82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"Test Using Larger Than Block-Size Key - Hash Key First\")) \"60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54\")",
            "    (equal (hx (hmac-sha256 (rep-n (bytes-byte 170) 131) \"This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.\")) \"9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2\")))",
            "(def lens-loop (ns acc)",
            "  (if (null ns) (reverse acc) (lens-loop (cdr ns) (cons (hx (sha256 (rep-n \"a\" (car ns)))) acc))))",
            "(def sec-kat-lens () (lens-loop '(0 1 54 55 56 57 63 64 65 119 120 127 128 129 1000 4097) nil))",
            "(def kb (k)",
            "  (let ((k2 (if (> (string-length k) 64) (sha256 k) k)))",
            "    (cat k2 (rep-n (bytes-byte 0) (- 64 (string-length k2))))))",
            "(def xorpad (kk c i acc)",
            "  (if (>= i 64)",
            "    (bytes-concat (reverse acc))",
            "    (xorpad kk c (+ i 1) (cons (bytes-byte (fxxor (char-code-at kk i) c)) acc))))",
            "(def hmac-ref (k m)",
            "  (let ((kk (kb k)))",
            "    (sha256 (cat (xorpad kk 92 0 nil) (sha256 (cat (xorpad kk 54 0 nil) m))))))",
            "(def ref-one (kl ml)",
            "  (let ((k (rep-n (bytes-byte 7) kl)) (m (rep-n \"xy\" ml)))",
            "    (equal (hmac-ref k m) (hmac-sha256 k m))))",
            "(def ref-row (kl mls acc)",
            "  (if (null mls) acc (ref-row kl (cdr mls) (cons (ref-one kl (car mls)) acc))))",
            "(def ref-all (kls mls acc)",
            "  (if (null kls) acc (ref-all (cdr kls) mls (ref-row (car kls) mls acc))))",
            "(def all-t (xs) (if (null xs) t (if (equal (car xs) t) (all-t (cdr xs)) nil)))",
            "(def sec-kat-ref-ok ()",
            "  (all-t (ref-all '(0 1 31 32 33 63 64 65 100 128 255 256) '(0 1 27 28 55 56 64 65 200) nil)))",
            "(def sec-kat-sb () !jit",
            "  (let ((r (xa-jit-sandbox '((def mk () (sha256 \"abc\"))) \"mk\" nil \"none\" 1048576 100000)))",
            "    (list (at r 0) (hx (at r 1)))))",
            "(def sec-kat-sb-fuel () !jit",
            "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
            "                             (def mk () (let ((big (dbl \"abcdefgh\" 16))) (list (len (sha256 big)) (len (sha256 big)) (len (sha256 big)) (len (sha256 big)))))",
            "                             ) \"mk\" nil \"none\" 4194304 20000)))",
            "    (list (at r 0) (at r 1))))",
            "(def sec-kat-sb-fuel-ok () !jit",
            "  (let ((r (xa-jit-sandbox '((def dbl (s k) (if (<= k 0) s (dbl (string-append s s) (- k 1))))",
            "                             (def mk () (let ((big (dbl \"abcdefgh\" 4))) (list (len (sha256 big)) (len (hmac-sha256 big big)))))",
            "                             ) \"mk\" nil \"none\" 4194304 20000)))",
            "    (list (at r 0) (at r 1))))",
            "(def sec-kat-types () !try",
            "  (list (at (xa-try (lambda () (sha256 42))) 0)",
            "        (at (xa-try (lambda () (hmac-sha256 \"k\" 42))) 0)",
            "        (at (xa-try (lambda () (hmac-sha256 7 \"k\"))) 0)))"
        ],
        "\n"
    ).

%% Compute expected SHA-256 hex digests across padding boundary lengths using host `sha256sum`.
% !caps: !exec
xat_sec_kat_expect_lens_loop(Ns, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> ("(" ++ string_join(lists:reverse(Acc), " ") ++ ")");
        false ->
            Res = sys_exec(["sha256sum"], xat_sec_kat_rep("a", al_car(Ns))),
            Hex = al_sub(al_car(al_cdr(Res)), 0, 64),
            xat_sec_kat_expect_lens_loop(al_cdr(Ns), al_cons(("\"" ++ Hex ++ "\""), Acc))
    end.

%% Repeat a string `n` times via doubling for SHA-256 boundary-length test inputs.
xat_sec_kat_rep(S, N) ->
    case (N =< 0) of
        true -> "";
        false -> case (N =:= 1) of
            true -> S;
            false -> H = xat_sec_kat_rep(S, (N bsr 1)),
            case ((N band 1) =:= 1) of
                true -> (H ++ H ++ S);
                false -> (H ++ H)
            end
        end
    end.

%% Verify SHA-256/HMAC-SHA256 KATs, Lisp reference parity, GC64K, type checks, sandbox fuel metering, `sha256sum`, and evaluator parity.
% !caps: (!fs-ro !exec)
xat_sec_kat_all(Bin, EvalBin, Lp, Comp) ->
    AllT = "(t t t t t t t t t t t)",
    xat_first_err(
        [
            xat_call_ok(Bin, "sec-kat", AllT, "SecKat sha256/hmac-sha256 FIPS 180-4 + RFC 4231 (-O1)"),
            xat_cmd_call_ok(
                Bin,
                "--gc-size",
                "65536",
                "sec-kat-ref-ok",
                "t",
                "SecKat hmac vs Lisp reference GC64K"
            ),
            xat_call_ok(Bin, "sec-kat-ref-ok", "t", "SecKat hmac vs Lisp reference (key/msg lengths 0..256)"),
            xat_call_ok(Bin, "sec-kat-types", "(err err err)", "SecKat non-string args are type errors"),
            xat_cmd_call_ok(
                Comp,
                "--jit-aln",
                Lp,
                "sec-kat-sb",
                "(ok \"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\")",
                "SecKat sha256 inside xa-jit-sandbox caps none"
            ),
            xat_cmd_call_ok(
                Comp,
                "--jit-aln",
                Lp,
                "sec-kat-sb-fuel",
                "(err \"Sandbox fuel limit exceeded\")",
                "SecKat sandbox charges fuel per hashed 64-byte block"
            ),
            xat_cmd_call_ok(
                Comp,
                "--jit-aln",
                Lp,
                "sec-kat-sb-fuel-ok",
                "(ok (32 32))",
                "SecKat sandbox small hash within fuel"
            ),
            xat_call_ok(
                Bin,
                "sec-kat-lens",
                xat_sec_kat_expect_lens_loop(
                    [0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 1000, 4097],
                    nil
                ),
                "SecKat padding boundaries vs sha256sum"
            ),
            case ((not (EvalBin =:= "")) andalso al_truthy(xat_stat_exists(EvalBin))) of
                true ->
                    xat_first_err(
                        [
                            xat_cmd_call_ok(EvalBin, "--eval-file", Lp, "sec-kat", AllT, "SecKat reference interpreter"),
                            xat_cmd_call_ok(
                                EvalBin,
                                "--eval-file",
                                Lp,
                                "sec-kat-ref-ok",
                                "t",
                                "SecKat reference interpreter hmac"
                            )
                        ]
                    );
                false -> nil
            end
        ]
    ).

%% Compile the SHA-256/HMAC fixture at -O1/-O2 and run the full cryptographic KAT verification suite.
% !caps: (!fs !exec)
xat_sec_kat_run(Comp, EvalBin, Td) ->
    Lp = xat_put_file(Td, "sec_kat.aln", xat_sec_kat_src()),
    B1 = xat_path_join(Td, "sec_kat_o1"),
    B2 = xat_path_join(Td, "sec_kat_o2"),
    C1 = xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", Lp, B1, "SecKat compile -O1"),
    C2 = xat_compile_elf(Comp, "xa-compile-air-m4b-elf-o2", Lp, B2, "SecKat compile -O2"),
    xat_first_err(
        [
            C1,
            C2,
            xat_sec_kat_all(B1, EvalBin, Lp, Comp),
            xat_call_ok(B2, "sec-kat", "(t t t t t t t t t t t)", "SecKat -O2"),
            xat_cmd_call_ok(B2, "--gc-size", "65536", "sec-kat-ref-ok", "t", "SecKat -O2 GC64K")
        ]
    ).

%% Fake peers are tiny raw-IR ELFs (no libc, no Python): fake0 listens, sends "ALNODE02"|Ns(fixed), reads 64 bytes,
%% answers with 32 zero bytes (a forged server MAC), then dumps every byte it received to stdout; fake1 accepts and
%% stays silent for 8 s, then dumps whatever arrived.
%% Byte-swap a 16-bit TCP port to network (big-endian) order for raw-IR `sockaddr_in` structs.
xat_sec_net_be16(P) ->
    (al_wrap(((P band 255) bsl 8)) bor (P bsr 8)).

%% Emit raw x86-64 IR prologue for a minimal fake TCP peer that binds, listens, and accepts one loopback connection.
xat_sec_net_fake_head(Port) ->
    [
        ["label", "_start"],
        ["lea-rip", 15, "xa_bss_base"],
        ["mov-ri", 0, 41],
        ["mov-ri", 7, 2],
        ["mov-ri", 6, 1],
        ["mov-ri", 2, 0],
        ["syscall"],
        ["mov-rr", 14, 0],
        ["mov-ri", 0, 1],
        ["mov-mr", 15, 0, 0],
        ["mov-rr", 7, 14],
        ["mov-ri", 6, 1],
        ["mov-ri", 2, 2],
        ["mov-rr", 10, 15],
        ["mov-ri", 8, 4],
        ["mov-ri", 0, 54],
        ["syscall"],
        [
            "mov-ri",
            0,
            al_wrap((2 + al_wrap((al_wrap((xat_sec_net_be16(Port) bsl 16)) + al_wrap((16777343 bsl 32))))))
        ],
        ["mov-mr", 15, 16, 0],
        ["mov-ri", 0, 0],
        ["mov-mr", 15, 24, 0],
        ["mov-rr", 7, 14],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 16],
        ["mov-ri", 2, 16],
        ["mov-ri", 0, 49],
        ["syscall"],
        ["mov-rr", 7, 14],
        ["mov-ri", 6, 4],
        ["mov-ri", 0, 50],
        ["syscall"],
        ["mov-rr", 7, 14],
        ["mov-ri", 6, 0],
        ["mov-ri", 2, 0],
        ["mov-ri", 0, 43],
        ["syscall"],
        ["mov-rr", 13, 0]
    ].

%% Emit raw IR for fake peer 0: send a fixed challenge, capture 64 client bytes, send a forged zero MAC, and dump received bytes.
xat_sec_net_fake_tail0() ->
    [
        ["mov-ri", 0, 842024260],
        ["shl-ri", 0, 32],
        ["mov-ri", 1, 1330531393],
        ["or-rr", 0, 1],
        ["mov-mr", 15, 64, 0],
        ["mov-ri", 0, 1229782938247303441],
        ["mov-mr", 15, 72, 0],
        ["mov-mr", 15, 80, 0],
        ["mov-mr", 15, 88, 0],
        ["mov-mr", 15, 96, 0],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 64],
        ["mov-ri", 2, 40],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["mov-ri", 8, 0],
        ["label", "rd"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["add-rr", 6, 8],
        ["mov-ri", 2, 64],
        ["sub-rr", 2, 8],
        ["mov-ri", 0, 0],
        ["syscall"],
        ["cmp-ri", 0, 0],
        ["jcc", "le", "dump"],
        ["add-rr", 8, 0],
        ["cmp-ri", 8, 64],
        ["jcc", "l", "rd"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 512],
        ["mov-ri", 2, 32],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["label", "dump"],
        ["mov-ri", 7, 1],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["mov-rr", 2, 8],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["label", "more"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 1024],
        ["mov-ri", 2, 1024],
        ["mov-ri", 0, 0],
        ["syscall"],
        ["cmp-ri", 0, 0],
        ["jcc", "le", "fin"],
        ["mov-rr", 2, 0],
        ["mov-ri", 7, 1],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 1024],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["jmp", "more"],
        ["label", "fin"],
        ["mov-ri", 0, 231],
        ["mov-ri", 7, 0],
        ["syscall"]
    ].

%% Emit raw IR for fake peer 1: accept, sleep 8s silently, then dump any bytes sent by the connector.
xat_sec_net_fake_tail1() ->
    [
        ["mov-ri", 0, 8],
        ["mov-mr", 15, 0, 0],
        ["mov-ri", 0, 0],
        ["mov-mr", 15, 8, 0],
        ["mov-rr", 7, 15],
        ["mov-ri", 6, 0],
        ["mov-ri", 0, 35],
        ["syscall"],
        ["mov-rr", 7, 13],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["mov-ri", 2, 512],
        ["mov-ri", 10, 64],
        ["mov-ri", 8, 0],
        ["mov-ri", 9, 0],
        ["mov-ri", 0, 45],
        ["syscall"],
        ["cmp-ri", 0, 0],
        ["jcc", "le", "fin"],
        ["mov-rr", 2, 0],
        ["mov-ri", 7, 1],
        ["mov-rr", 6, 15],
        ["add-ri", 6, 256],
        ["mov-ri", 0, 1],
        ["syscall"],
        ["label", "fin"],
        ["mov-ri", 0, 231],
        ["mov-ri", 7, 0],
        ["syscall"]
    ].

%% Emit a standalone raw-IR ELF binary for fake peer 0 (forged MAC) or fake peer 1 (silent listener).
% !caps: !exec
xat_sec_net_mk_fake(Comp, Td, Name, Port, Mode) ->
    Args = format_sexp(
        [
            (xat_sec_net_fake_head(Port) ++ case (Mode =:= 0) of
                true -> xat_sec_net_fake_tail0();
                false -> xat_sec_net_fake_tail1()
            end),
            [["label", "d0"], ["quad-data", 0]],
            8192
        ]
    ),
    {values, Ok, Out, Err} = xat_exec_check(
        [Comp, "--call", "xa-emit-elf-packed", "--args", Args, "--out-elf", xat_path_join(Td, Name)],
        "",
        ("SecNet fake peer " ++ Name)
    ),
    case al_truthy(Ok) of
        true -> nil;
        false -> Out
    end.

%% Hex-escape raw bytes as `\xHH` for bash `printf` in `/dev/tcp` handshake tests.
xat_sec_net_esc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            C = al_at(S, I),
            xat_sec_net_esc_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_cons(("\\x" ++ xat_sec_net_hexd((C bsr 4)) ++ xat_sec_net_hexd((C band 15))), Acc)
            )
    end.

%% Raw (bash /dev/tcp) peer: read the 40-byte challenge, send `payload`, count what the listener sends back afterwards.
%% stdout = "<80 hex chars of the challenge>\n<bytes received after payload>\n".
% !caps: !exec
xat_sec_net_chat(Port, Payload) ->
    al_car(al_cdr(sys_exec(
    [
        "/bin/bash",
        "-c",
        ("exec 3<>/dev/tcp/127.0.0.1/" ++ al_str(Port) ++ "; head -c 40 <&3 | od -An -tx1 | tr -d ' \\n'; echo; " ++ "printf '" ++ xat_sec_net_esc_loop(Payload, 0, al_len(Payload), nil) ++ "' >&3; " ++ "timeout 4 cat <&3 | wc -c")
    ],
    ""
))).

%% Build a forged raw actor wire frame used in handshake replay and garbage-MAC probing.
xat_sec_net_frame() ->
    Payload = (bytes_byte(3) ++ bytes_u32(64) ++ "INJECTED-FROM-NETWORK-0123456789abcdefghijklmnopqrstuvwxyzABCDEF"),
    (bytes_u32(al_len(Payload)) ++ bytes_u64(al_wrap((al_wrap((7 bsl 32)) + 1))) ++ Payload).

%% Run a SecNet client in an actor and report its exit code, stderr, and elapsed ms for timeout assertions.
% !caps: (!io !exec !actors)
xat_sec_net_timed_client(Bin, Cookie, Tag, Port, Parent, Msgtag) ->
    T0 = sys_time_ns(),
    Res = xat_sec_net_client(Bin, Cookie, Tag, Port),
    (Parent ! [Msgtag, [al_car(Res), al_nth(2, Res), xat_ms_since(T0)]]).

%% Assert mutual HMAC authentication: fake MAC rejected, cookie never on wire, replay/garbage MAC dropped, unique nonces, 5s timeout.
xat_sec_net_hs_checks(Acc, Ck, Chal1, Chal2, Cap, R0, Rpl, Dial, Rwrong, Rwrong2, W5Ok) ->
    W6 = assoc(w6, Acc),
    F1 = assoc(f1, Acc),
    C1 = assoc(c1, Acc),
    xat_first_err(
        [
            case (al_car(R0) =:= 0) of
                true -> "SecNet handshake: node-connect to a fake listener (forged server MAC) was accepted";
                false -> case al_truthy(xat_contains(al_nth(2, R0), "authentication")) of
                    true -> nil;
                    false -> ("SecNet fake-listener error text: " ++ xat_trunc(al_nth(2, R0), 160))
                end
            end,
            case (al_len(Cap) =:= 64) of
                true -> nil;
                false -> ("SecNet fake listener should receive exactly Nc|MAC (64 bytes), got " ++ al_str(al_len(Cap)))
            end,
            case al_truthy(xat_contains(Cap, Ck)) of
                true -> "SecNet COOKIE LEAKED to a fake listener";
                false -> nil
            end,
            case ((al_len(Rpl) =:= 83) andalso al_truthy(xat_endswith(Rpl, "\n0\n"))) of
                true -> nil;
                false -> ("SecNet replayed handshake got a reply / was accepted: " ++ xat_trunc(Rpl, 120))
            end,
            case (Chal1 =:= Chal2) of
                true -> "SecNet listener reused its challenge nonce";
                false -> nil
            end,
            case ((al_len(Dial) =:= 83) andalso al_truthy(xat_endswith(Dial, "\n0\n"))) of
                true -> nil;
                false -> ("SecNet garbage-MAC dialer got more than the challenge: " ++ xat_trunc(Dial, 120))
            end,
            case (al_car(Rwrong) =:= 0) of
                true -> "SecNet node-connect with the wrong cookie succeeded";
                false -> nil
            end,
            case (al_car(Rwrong2) =:= 0) of
                true -> "SecNet node-connect to a listener holding another cookie succeeded";
                false -> nil
            end,
            case al_truthy(xat_contains(al_nth(2, Rwrong2), "authentication")) of
                true -> nil;
                false -> ("SecNet wrong-listener-cookie error text: " ++ xat_trunc(al_nth(2, Rwrong2), 160))
            end,
            W5Ok,
            case (W6 =:= nil orelse W6 =:= []) of
                true -> "SecNet wrong-cookie listener never finished";
                false ->
                    Res = al_car(al_cdr(W6)),
                    case ((al_car(Res) =:= 0) andalso (xat_trim(al_car(al_cdr(Res))) =:= "nil")) of
                        true -> nil;
                        false -> ("SecNet listener with a different cookie delivered/failed: " ++ xat_trunc(al_car(al_cdr(Res)), 160) ++ xat_trunc(al_nth(2, Res), 160))
                    end
            end,
            case (C1 =:= nil orelse C1 =:= []) of
                true -> "SecNet silent-listener connector result missing";
                false ->
                    Rc = al_car(al_car(al_cdr(C1))),
                    Ms = al_nth(2, al_car(al_cdr(C1))),
                    case (Rc =:= 0) of
                        true -> "SecNet node-connect to a silent listener did not fail";
                        false -> case ((Ms < 3500) orelse (Ms > 7800)) of
                            true -> ("SecNet connector handshake timeout not ~5 s: " ++ al_str(Ms) ++ " ms");
                            false -> nil
                        end
                    end
            end,
            case (F1 =:= nil orelse F1 =:= []) of
                true -> "SecNet silent fake listener result missing";
                false -> case (al_car(al_cdr(al_car(al_cdr(F1)))) =:= "") of
                    true -> nil;
                    false -> "SecNet connector sent bytes to a listener that never spoke (cookie/data leak)"
                end
            end
        ]
    ).

%% Orchestrate fake peers and real listeners to verify the mutual HMAC-SHA256 TCP handshake end to end.
% !caps: (!io !exec !actors)
xat_sec_net_hs(Comp, Bin, Td) ->
    Base = al_wrap((12000 + al_mod((sys_time_ns() bsr 7), 6900))),
    Pf0 = Base,
    Pf1 = al_wrap((Base + 1)),
    P5 = al_wrap((Base + 2)),
    P6 = al_wrap((Base + 3)),
    Ckb = ("sec-hs-cookie-" ++ al_str(sys_time_ns()) ++ "-"),
    Ck = (Ckb ++ "A"),
    Ckw = (Ckb ++ "W"),
    Me = self(),
    E0 = xat_sec_net_mk_fake(Comp, Td, "sec_fake0", Pf0, 0),
    E1 = xat_sec_net_mk_fake(Comp, Td, "sec_fake1", Pf1, 1),
    case (not (E0 =:= nil orelse E0 =:= [])) of
        true -> E0;
        false -> case (not (E1 =:= nil orelse E1 =:= [])) of
            true -> E1;
            false -> _F0 = spawn(fun() -> xat_sec_net_srv_worker(Me, f0, [xat_path_join(Td, "sec_fake0")]) end),
            _F1 = spawn(fun() -> xat_sec_net_srv_worker(Me, f1, [xat_path_join(Td, "sec_fake1")]) end),
            _W5 = spawn(fun() -> xat_sec_net_srv_worker(Me, w5, xat_sec_net_argv(
    Ck,
    nil,
    Bin,
    ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P5) ++ " 20000)")]
)) end),
            _W6 = spawn(fun() -> xat_sec_net_srv_worker(Me, w6, xat_sec_net_argv(
    Ckw,
    nil,
    Bin,
    ["--call", "sec-net-srv", "--args", ("(" ++ al_str(P6) ++ " 6000)")]
)) end),
            Keys = [
                ("0100007F:" ++ xat_sec_net_hex4(Pf0) ++ " 00000000:0000 0A"),
                ("0100007F:" ++ xat_sec_net_hex4(Pf1) ++ " 00000000:0000 0A"),
                ("0100007F:" ++ xat_sec_net_hex4(P5) ++ " 00000000:0000 0A"),
                ("0100007F:" ++ xat_sec_net_hex4(P6) ++ " 00000000:0000 0A")
            ],
            Tcp = xat_sec_net_wait_listen(Keys, 80),
            case (Tcp =:= nil orelse Tcp =:= []) of
                true -> "SecNet handshake test listeners did not come up";
                false ->
                    _C1 = spawn(fun() -> xat_sec_net_timed_client(Bin, Ck, "silent", Pf1, Me, c1) end),
                    R0 = xat_sec_net_client(Bin, Ck, "to-fake", Pf0),
                    Accf = xat_sec_net_collect([f0], nil),
                    Cap = begin
                        E = assoc(f0, Accf),
                        case (E =:= nil orelse E =:= []) of
                            true -> "";
                            false -> al_car(al_cdr(al_car(al_cdr(E))))
                        end
                    end,
                    Rpl = xat_sec_net_chat(P5, (Cap ++ xat_sec_net_frame())),
                    Dial = xat_sec_net_chat(P5, (xat_sec_kat_rep("Z", 64) ++ xat_sec_net_frame())),
                    Chal1 = al_sub(Rpl, 0, case (al_len(Rpl) < 80) of
    true -> al_len(Rpl);
    false -> 80
end),
                    Chal2 = al_sub(Dial, 0, case (al_len(Dial) < 80) of
    true -> al_len(Dial);
    false -> 80
end),
                    Rwrong = xat_sec_net_client(Bin, (Ckb ++ "B"), "bad-cookie", P5),
                    Rwrong2 = xat_sec_net_client(Bin, Ck, "to-wrong-listener", P6),
                    _G = xat_sec_net_client(Bin, Ck, "good", P5),
                    Acc = xat_sec_net_collect([w5, w6, f1, c1], Accf),
                    xat_sec_net_hs_checks(
                        Acc,
                        Ck,
                        Chal1,
                        Chal2,
                        Cap,
                        R0,
                        Rpl,
                        Dial,
                        Rwrong,
                        Rwrong2,
                        xat_sec_net_srv_ok(Acc, w5)
                    )
            end
        end
    end.

%% Find a top-level `(def name ...)` form by symbol in a parsed example file.
xat_p5_find_def(Forms, Name) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            Form = al_car(Forms),
            case ((is_list(Form) andalso Form =/= []) andalso
                (al_car(Form) =:= def) andalso
                (al_car(al_cdr(Form)) =:= Name)) of
                true -> Form;
                false -> xat_p5_find_def(al_cdr(Forms), Name)
            end
    end.

%% The callback's connection and send must both be inside xa-try, with the
%% continuation outside it so service resumes after either operation fails.
% !caps: !fs-ro
xat_check_p5_jit_callback(Dir) ->
    Example = xat_path_join(Dir, "../examples/remote_jit_tcp.aln"),
    Server = xat_p5_find_def(parse_lisp(read_file(Example)), 'srv-loop'),
    Dispatch = al_nth(4, Server),
    Request = al_nth(2, Dispatch),
    Body = al_nth(3, Request),
    case ((al_car(Dispatch) =:= 'recv-match') andalso
        (al_car(al_car(Request)) =:= jitreq) andalso
        (al_car(Body) =:= 'let*') andalso
        (al_nth(2, Body) =:= [
            'xa-try',
            [
                lambda,
                nil,
                ['node-connect', 2, "127.0.0.1", 'reply-port'],
                [send, 'reply-pid', [jitresp, [quote, 'remote-jit-ok'], [self], 'jit-ans']]
            ]
        ]) andalso
        (al_nth(3, Body) =:= ['srv-loop'])) of
        true -> nil;
        false -> "Phase5 remote JIT must catch callback failures and resume receiving"
    end.

%% Phase 5: run dialect, pure rejects, tooling, actors/TCP, remote-JIT callback check, and SecNet/KAT suites.
% !caps: (!io !fs !exec !actors)
xat_run_phase5(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    case xat_first_err(
        [
            xat_run_phase5_dialect(Comp, EvalBin, Td),
            xat_check_pure_rejects(
                Comp,
                Td,
                [
                    ["defvar", "(defvar *g* 1)\n(defun f () *g*)\n", "Pure error"],
                    ["global-setq", "(defun f () (setq *x* 2))\n", "Pure error"],
                    ["captured-setq", "(defun f (n) (let ((x n)) (lambda (d) (setq x (+ x d)) x)))\n", "Pure error"],
                    ["while", "(defun f () (while t 1))\n", "Pure error"],
                    ["bang-pure", "(defun f (x) !pure x)\n", "Capability error"]
                ]
            ),
            xat_run_phase5_tools(Comp, Td),
            xat_run_phase5_actors_tcp(Comp, EvalBin, Td),
            xat_check_p5_jit_callback(maps:get("dir", Cfg, nil)),
            xat_sec_net_run(Comp, EvalBin, Td)
        ]
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xat_pass(
                T0,
                "Phase 5",
                ("Pass-5 pure-by-default dialect (vec/values/fx/case/HAMT/bytes), 5 legacy rejects, " ++ "--shake/--profile/xa-jit-call/--compile-daemon, " ++ "actors+5k ring+1MiB zero-copy eq=(t t t), 2-proc TCP remote JIT OK, " ++ "TCP transport loopback + mutual HMAC-SHA256 handshake (no cookie on the wire, replay/fake-peer rejected) + SHA-256/HMAC KATs OK")
            )
    end.

%% Verify Pass-6 OS and binary builtins (`sys-argv`, `sys-mkdir/stat/readdir/rename/unlink`, `sys-time-ns`, `sys-wall-seconds`, `sys-exec`, `bytes-u32/u64-at`).
% !caps: (!io !fs !exec)
xat_verify_os_builtins(Td) ->
    Av = sys_argv(),
    T1 = sys_time_ns(),
    W1 = sys_wall_seconds(),
    Sub = xat_path_join(Td, "os_sub"),
    F1 = xat_path_join(Sub, "f1.txt"),
    F2 = xat_path_join(Sub, "f2.txt"),
    case (al_null((is_list(Av) andalso Av =/= [])) orelse al_null(is_list(al_car(Av)))) of
        true -> "Phase6 sys-argv invalid";
        false -> case al_null(sys_mkdir(Sub)) of
            true -> "Phase6 sys-mkdir failed";
            false -> StD = sys_stat(Sub),
            case ((StD =:= nil orelse StD =:= []) orelse al_null(al_nth(3, StD))) of
                true -> "Phase6 sys-stat dir failed";
                false ->
                    write_file(F1, "hello-p6!"),
                    StF = sys_stat(F1),
                    Rd = sys_readdir(Sub),
                    case ((StF =:= nil orelse StF =:= []) orelse
                        (not (al_car(StF) == 9)) orelse
                        (al_car(al_cdr(StF)) =< 0) orelse
                        (not al_null(al_nth(3, StF)))) of
                        true -> "Phase6 sys-stat file failed";
                        false -> case ((not (xat_list_len(Rd) =:= 1)) orelse (not (al_car(Rd) =:= "f1.txt"))) of
                            true -> ("Phase6 sys-readdir mismatch: " ++ format_sexp(Rd));
                            false -> case al_null(sys_rename(F1, F2)) of
                                true -> "Phase6 sys-rename failed";
                                false -> case ((not al_null(sys_stat(F1))) orelse al_null(sys_stat(F2))) of
                                    true -> "Phase6 sys-rename post-stat failed";
                                    false -> case al_null(sys_unlink(F2)) of
                                        true -> "Phase6 sys-unlink failed";
                                        false -> case (not al_null(sys_stat(F2))) of
                                            true -> "Phase6 sys-unlink post-stat failed";
                                            false -> T2 = sys_time_ns(),
                                            W2 = sys_wall_seconds(),
                                            ExOk = sys_exec(["cat"], "pipe-ok-42"),
                                            ExFl = sys_exec(["false"], ""),
                                            Raw = bytes_concat([bytes_u32(305419896), bytes_u64(1147797409030816545), bytes_u64(18446744073709551615)]),
                                            U32v = bytes_u32_at(Raw, 0),
                                            U64a = bytes_u64_at(Raw, 4),
                                            U64b = bytes_u64_at(Raw, 12),
                                            case (not (is_number(T1) andalso (T1 > 0) andalso (T2 >= T1))) of
                                                true -> "Phase6 sys-time-ns non-monotonic";
                                                false -> case (not (is_number(W1) andalso (W1 > 1700000000) andalso (W2 >= W1) andalso ((W2 - W1) =< 60))) of
                                                    true -> "Phase6 sys-wall-seconds invalid";
                                                    false -> case (not ((al_car(ExOk) =:= 0) andalso
                                                        (al_car(al_cdr(ExOk)) =:= "pipe-ok-42") andalso
                                                        (al_nth(2, ExOk) =:= ""))) of
                                                        true -> "Phase6 sys-exec cat mismatch";
                                                        false -> case (not (al_car(ExFl) =:= 1)) of
                                                            true -> "Phase6 sys-exec false expected rc=1";
                                                            false -> case (not ((U32v == 305419896) andalso
                                                                (U64a == 1147797409030816545) andalso
                                                                (U64b == 18446744073709551615))) of
                                                                true -> "Phase6 bytes-u32-at / bytes-u64-at mismatch";
                                                                false -> nil
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Forward each `[SKIP]` line a child self-test printed to the phase's skips.log under tool tag "=" (printed verbatim),
%% so a skipped child check makes the phase PASS-WITH-SKIPS instead of vanishing behind its PASS.
% !caps: (!io !fs)
xat_forward_child_skips(Lines, Td) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false ->
            Ln = xat_trim(al_car(Lines)),
            Sk = xat_td_of(Td),
            case (al_truthy(xat_startswith(Ln, "[SKIP] ")) andalso (not (Sk =:= ""))) of
                true ->
                    print(("  " ++ Ln)),
                    append_file((Sk ++ "/skips.log"), ("=|" ++ al_sub(Ln, 7, al_len(Ln)) ++ "\n"));
                false -> nil
            end,
            xat_forward_child_skips(al_cdr(Lines), Td)
    end.

%% Run `alien-eval --self-test` when the evaluator binary is present; a missing binary is logged as a skip.
% !caps: (!io !fs !fs-ro !exec)
xat_verify_eval_bin(EvalBin, Td) ->
    case ((EvalBin =:= "") orelse al_null(xat_stat_exists(EvalBin))) of
        true ->
            xat_skip("alien-eval", "Phase 6 alien-eval --self-test", Td),
            {values, nil, "eval:skip"};
        false ->
            {values, Ok, Out, Err} = xat_exec_check([EvalBin, "--self-test"], "", "Phase6 eval --self-test"),
            case al_truthy(Ok) of
                true -> {values, nil, "eval:PASS"};
                false -> {values, Out, "eval:FAIL"}
            end
    end.

%% Run `alien-link --self-test` (with this phase's compiler, its [SKIP] lines forwarded) plus cold, warm, and 1-file-edit
%% incremental XAO link verification; a missing linker binary is logged as a skip.
% !caps: (!io !fs !exec)
xat_verify_linker_bin(LinkerBin, Comp, Td) ->
    case ((LinkerBin =:= "") orelse al_null(xat_stat_exists(LinkerBin))) of
        true ->
            xat_skip("alien-link", "Phase 6 alien-link --self-test and XAO links", Td),
            {values, nil, "linker:skip"};
        false ->
            {values, Ok0, Out0, Err0} = xat_exec_check([LinkerBin, "--self-test", "--compiler", Comp], "", "Phase6 linker --self-test"),
            case (Ok0 =:= nil orelse Ok0 =:= []) of
                true -> {values, Out0, "linker:FAIL"};
                false ->
                    _Sk = xat_forward_child_skips(xat_split_lines_loop(Out0, 0, al_len(Out0), nil), Td),
                    Xa = xat_put_file(
                        Td,
                        "xao_a.aln",
                        "(defun bias () 10)\n(defun-local h (x) (fx+ x 1))\n(defun fa (x) (fx+ (h x) (bias)))\n"
                    ),
                    Xb = xat_put_file(Td, "xao_b.aln", "(defun-local h (x) (fx* x 2))\n(defun fb (x) (fx+ (fa x) (h x)))\n"),
                    Xm = xat_put_file(Td, "xao.manifest", (Xa ++ "\n" ++ Xb ++ "\n")),
                    Xc = xat_path_join(Td, "xao_cache"),
                    Xe = xat_path_join(Td, "xao_linked_elf"),
                    {values, Ok1, Out1, Err1} = xat_exec_check(
                        [
                            LinkerBin,
                            "--manifest",
                            Xm,
                            "--out-elf",
                            Xe,
                            "--compiler",
                            Comp,
                            "--cache-dir",
                            Xc,
                            "--workers",
                            "2"
                        ],
                        "",
                        "Phase6 linker cold"
                    ),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, Out1, "linker:FAIL"};
                        false ->
                            {values, Okr1, Outr1, Errr1} = xat_exec_check([Xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run1"),
                            case ((Okr1 =:= nil orelse Okr1 =:= []) orelse (not (xat_trim(Outr1) =:= "26"))) of
                                true -> {values, ("Phase6 linker run1 expected 26 got " ++ Outr1), "linker:FAIL"};
                                false ->
                                    {values, Ok2, Out2, Err2} = xat_exec_check(
                                        [
                                            LinkerBin,
                                            "--manifest",
                                            Xm,
                                            "--out-elf",
                                            Xe,
                                            "--compiler",
                                            Comp,
                                            "--cache-dir",
                                            Xc,
                                            "--workers",
                                            "2"
                                        ],
                                        "",
                                        "Phase6 linker warm"
                                    ),
                                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                                        true -> {values, Out2, "linker:FAIL"};
                                        false ->
                                            write_file(Xb, "(defun-local h (x) (fx* x 3))\n(defun fb (x) (fx+ (fa x) (h x)))\n"),
                                            {values, Ok3, Out3, Err3} = xat_exec_check(
                                                [
                                                    LinkerBin,
                                                    "--manifest",
                                                    Xm,
                                                    "--out-elf",
                                                    Xe,
                                                    "--compiler",
                                                    Comp,
                                                    "--cache-dir",
                                                    Xc,
                                                    "--workers",
                                                    "2"
                                                ],
                                                "",
                                                "Phase6 linker 1-edit"
                                            ),
                                            case (Ok3 =:= nil orelse Ok3 =:= []) of
                                                true -> {values, Out3, "linker:FAIL"};
                                                false ->
                                                    {values, Okr2, Outr2, Errr2} = xat_exec_check([Xe, "--call", "fb", "--args", "(5)"], "", "Phase6 linker run2"),
                                                    case ((Okr2 =:= nil orelse Okr2 =:= []) orelse (not (xat_trim(Outr2) =:= "31"))) of
                                                        true -> {values, ("Phase6 linker run2 expected 31 got " ++ Outr2), "linker:FAIL"};
                                                        false -> {values, nil, "linker:PASS"}
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Cross-module interface regression (structs, ADTs + match, uniqueness, static types, cache exactness)
%% Replace the first occurrence of a substring in a string to synthesize incremental source edits.
xat_replace_first(S, Old, New) ->
    I = string_find(S, Old, 0),
    case (I < 0) of
        true -> S;
        false -> (al_sub(S, 0, I) ++ New ++ al_sub(S, al_wrap((I + al_len(Old))), al_len(S)))
    end.

%% Construct the `alien-link --json` argument vector for cross-module XAO regression tests.
xat_xm_link_argv(Linker, Comp, Man, Elf, Cache) ->
    [
        Linker,
        "--manifest",
        Man,
        "--out-elf",
        Elf,
        "--compiler",
        Comp,
        "--cache-dir",
        Cache,
        "--workers",
        "2",
        "--json"
    ].

%% Link must succeed and report exactly `want-umiss` user-object recompiles; returns nil or an error string
% !caps: !exec
xat_xm_link(Linker, Comp, Man, Elf, Cache, WantUmiss, Label) ->
    xat_bind_ok(
        ok(out, err),
        xat_exec_check(xat_xm_link_argv(Linker, Comp, Man, Elf, Cache), "", Label),
        case (al_truthy(WantUmiss) andalso
            (not al_truthy(xat_contains(out, ("\"user_misses\": " ++ al_str(WantUmiss) ++ ","))))) of
            true -> (Label ++ " expected user_misses=" ++ al_str(WantUmiss) ++ " got: " ++ xat_trunc(out, 400));
            false -> nil
        end
    ).

%% Execute a cross-module linked binary's 0-arg entry function and assert exact trimmed output.
% !caps: !exec
xat_xm_run(Elf, Fn, Want, Label) ->
    {values, Ok, Out, Err} = xat_exec_check([Elf, "--call", Fn, "--args", "()"], "", Label),
    case ((Ok =:= nil orelse Ok =:= []) orelse (not (xat_trim(Out) =:= Want))) of
        true -> (Label ++ " expected " ++ Want ++ " got " ++ xat_trunc(Out, 160));
        false -> nil
    end.

%% Assert that `alien-link` fails with expected error tokens on an invalid cross-module build.
% !caps: !exec
xat_xm_reject(Linker, Comp, Man, Elf, Cache, Toks, Label) ->
    xat_expect_fail_tokens(xat_xm_link_argv(Linker, Comp, Man, Elf, Cache), Toks, Label).

%% Return cross-module base unit A defining structs, generic `Box`/`Opt`, ADT `E`, unique `mut`, and typed `fa`.
xat_xm_a0() ->
    string_join(
        [
            "(struct P (x any) (y any))",
            "(struct Q (a i64) (b i64))",
            "(struct V (x f64) (y f64))",
            "(struct (Box a) (v a))",
            "(data E (Lit (n i64)) (Neg (e E)) Zero)",
            "(data (Opt a) (Some (v a)) None)",
            "(def mut ((v !vec)) -> !vec (vec-set v 0 99))",
            "(def fa ((x i64)) -> i64 (+ x 1))",
            ""
        ],
        "\n"
    ).

%% Return cross-module consumer unit B exercising A's structs, ADTs, match, predicates, uniqueness, and generics.
xat_xm_b() ->
    string_join(
        [
            "(def tb ()",
            "  (let ((p (make-P 1 2)) (q (make-Q 3 4)) (v (make-V (f64 3) (f64 5))) (e (Neg (Lit 5))))",
            "    (+ (+ (P-x p) (Q-b q)) (+ (match e ((Neg (Lit n)) n) (_ 0)) (if (f64> (V-y v) (f64 2)) 100 0)))))",
            "(def tp () (if (and (P-p (make-P 1 2)) (and (E-p (Zero)) (Lit-p (Lit 1)))) 1 0))",
            "(def t2 () (vec-ref (mut (vec 1 2 3)) 0))",
            "(def tg () (let ((b (make-Box 7)) (o (Some 8))) (+ (Box-v b) (match o ((Some z) z) (None 0)))))",
            "(def tq ((q Q)) -> i64 (Q-a q))",
            "(def tqq () (tq (make-Q 9 1)))",
            ""
        ],
        "\n"
    ).

%% Verify cross-module XAO linking: structs/ADTs/generics/uniqueness, body-edit caching, interface invalidation, and cross-module type/uniqueness rejects.
% !caps: (!fs !exec)
xat_verify_linker_xmod(LinkerBin, Comp, Td) ->
    case ((LinkerBin =:= "") orelse al_null(xat_stat_exists(LinkerBin))) of
        true -> nil;
        false ->
            Xa = xat_path_join(Td, "xm_a.aln"),
            Xn = xat_path_join(Td, "xm_n.aln"),
            Xm = xat_path_join(Td, "xm.manifest"),
            Xc = xat_path_join(Td, "xao_cache"),
            Xe = xat_path_join(Td, "xm_elf"),
            A0 = xat_xm_a0(),
            Xb = xat_put_file(Td, "xm_b.aln", xat_xm_b()),
            Xd = xat_put_file(Td, "xm_d.aln", "(def dd () 5)\n"),
            Xmn = xat_put_file(Td, "xm_n.manifest", (Xa ++ "\n" ++ Xn ++ "\n")),
            write_file(Xa, A0),
            write_file(Xm, (Xa ++ "\n" ++ Xb ++ "\n" ++ Xd ++ "\n")),
            case xat_xm_link(LinkerBin, Comp, Xm, Xe, Xc, nil, "Phase6 xmod cold") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xat_xm_run(Xe, "tb", "110", "Phase6 xmod struct/ADT/match") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xat_xm_run(Xe, "tp", "1", "Phase6 xmod predicates") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xat_xm_run(Xe, "t2", "99", "Phase6 xmod unique call") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xat_xm_run(Xe, "tg", "15", "Phase6 xmod generic struct/data") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xat_xm_run(Xe, "tqq", "9", "Phase6 xmod typed struct param") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            begin
                                                                write_file(Xa, (A0 ++ ";; body-only edit\n(def fz () 3)\n")),
                                                                case xat_xm_link(LinkerBin, Comp, Xm, Xe, Xc, 1, "Phase6 xmod 1-edit (body)") of
                                                                    AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                    _ ->
                                                                        case xat_xm_run(Xe, "tb", "110", "Phase6 xmod after body edit") of
                                                                            AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                            _ ->
                                                                                begin
                                                                                    write_file(
                                                                                        Xa,
                                                                                        xat_replace_first(A0, "(struct P (x any) (y any))", "(struct P (x any) (y any) (z any))")
                                                                                    ),
                                                                                    case xat_xm_reject(LinkerBin, Comp, Xm, Xe, Xc, ["make-p"], "Phase6 xmod interface edit reaches B") of
                                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                        _ ->
                                                                                            begin
                                                                                                write_file(Xa, A0),
                                                                                                case xat_xm_link(LinkerBin, Comp, Xm, Xe, Xc, 0, "Phase6 xmod revert reuses objects") of
                                                                                                    AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                                    _ ->
                                                                                                        case xat_xm_run(Xe, "tb", "110", "Phase6 xmod after revert") of
                                                                                                            AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                            _ ->
                                                                                                                begin
                                                                                                                    write_file(Xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"),
                                                                                                                    case xat_xm_reject(
                                                                                                                        LinkerBin,
                                                                                                                        Comp,
                                                                                                                        Xmn,
                                                                                                                        Xe,
                                                                                                                        Xc,
                                                                                                                        ["Uniqueness error"],
                                                                                                                        "Phase6 xmod uniqueness (shared vec)"
                                                                                                                    ) of
                                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                                        _ ->
                                                                                                                            begin
                                                                                                                                write_file(Xn, "(def t5 () (let ((f mut)) 1))\n"),
                                                                                                                                case xat_xm_reject(LinkerBin, Comp, Xmn, Xe, Xc, ["first-class"], "Phase6 xmod uniqueness (first-class)") of
                                                                                                                                    AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                                    _ ->
                                                                                                                                        begin
                                                                                                                                            write_file(Xn, "(def t6 () (fa \"str\"))\n"),
                                                                                                                                            case xat_xm_reject(LinkerBin, Comp, Xmn, Xe, Xc, ["Type error"], "Phase6 xmod static type error") of
                                                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                                                _ ->
                                                                                                                                                    begin
                                                                                                                                                        write_file(Xa, xat_replace_first(A0, "(def mut ((v !vec)) -> !vec", "(def mut ((v vec)) -> vec")),
                                                                                                                                                        write_file(Xn, "(def t1 () (let ((s (vec 1 2 3))) (list (mut s) s)))\n"),
                                                                                                                                                        xat_xm_link(LinkerBin, Comp, Xmn, Xe, Xc, nil, "Phase6 xmod unique->plain signature change")
                                                                                                                                                    end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                end
                                                                                                                            end
                                                                                                                    end
                                                                                                                end
                                                                                                        end
                                                                                                end
                                                                                            end
                                                                                    end
                                                                                end
                                                                        end
                                                                end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Verify the standalone `alien` CLI compiles and runs a program; a missing CLI binary is logged as a skip.
% !caps: (!io !fs !exec)
xat_verify_cli_bin(CliBin, Comp, Td) ->
    case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
        true ->
            xat_skip("alien", "Phase 6 alien CLI ELF run", Td),
            {values, nil, "cli:skip"};
        false ->
            Src = xat_put_file(
                Td,
                "cli_demo.aln",
                ("(defun sq-sum (n acc) (if (<= n 0) acc (sq-sum (- n 1) (+ acc (* n n)))))\n" ++ "(def wall-clo () -> i64 (!io !dyn) (let* ((f sys-wall-seconds) (w (funcall f))) (if (fx> w 1700000000) 1 0)))\n")
            ),
            {values, Ok1, Out1, Err1} = xat_exec_check(
                [CliBin, "--native-compiler", Comp, "--file", Src, "--run", "sq-sum", "--args", "(100 0)"],
                "",
                "Phase6 cli ELF"
            ),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_last_nonempty_line(Out1) =:= "338350"))) of
                true -> {values, ("Phase6 cli ELF mismatch: " ++ Out1), "cli:FAIL"};
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check(
                        [CliBin, "--native-compiler", Comp, "--file", Src, "--run", "wall-clo"],
                        "",
                        "Phase6 cli wall-clo ELF"
                    ),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_last_nonempty_line(Out2) =:= "1"))) of
                        true -> {values, ("Phase6 cli wall-clo mismatch: " ++ Out2), "cli:FAIL"};
                        false -> {values, nil, "cli:PASS"}
                    end
            end
    end.

%% Phase 6: verify Pass-6 OS/binary builtins, `alien-eval`, `alien-link` (+ cross-module), and `alien` CLI integration.
% !caps: (!io !fs !exec)
xat_run_phase6(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    case xat_verify_os_builtins(Td) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xat_bind_err(
                e_ev('s-ev'),
                xat_verify_eval_bin(maps:get("eval", Cfg, nil), Td),
                xat_bind_err(
                    e_lk('s-lk'),
                    xat_verify_linker_bin(maps:get("linker", Cfg, nil), Comp, Td),
                    xat_bind_err(
                        e_cl('s-cl'),
                        xat_verify_cli_bin(maps:get("cli", Cfg, nil), Comp, Td),
                        case xat_verify_linker_xmod(maps:get("linker", Cfg, nil), Comp, Td) of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                xat_pass(
                                    T0,
                                    "Phase 6",
                                    ("10/10 Pass-6 OS/binary builtins OK, " ++ 's-ev' ++ ", " ++ 's-lk' ++ "+xmod, " ++ 's-cl')
                                )
                        end
                    )
                )
            )
    end.

%% First half of the Phase 7 fixture string list: structs, repeat helpers, SSE2 scanners, slice+GC and HAMT.
% local
xat_p7_v2_src_a() ->
    [
        "(defstruct p7-pt x y)",
        "(defstruct p7-box tag val)",
        "(defun p7-rep-loop (s k acc) (if (fx<= k 0) (bytes-concat acc) (p7-rep-loop s (fx- k 1) (cons s acc))))",
        "(defun p7-rep (s k) (p7-rep-loop s k nil))",
        "(defun p7-churn (n acc) (if (fx<= n 0) (car acc) (p7-churn (fx- n 1) (cons (list n (string-append \"g\" (number-to-string n))) nil))))",
        "(defun p7-sse ()",
        "  (let* ((ws70 (p7-rep \" \" 70))",
        "         (ws-long (string-append ws70 \"atom;end\"))",
        "         (a72 (p7-rep \"x\" 72))",
        "         (sa-long (string-append a72 \";comment\"))",
        "         (fb-long (string-append (p7-rep \"a\" 65) \"Z\" (p7-rep \"b\" 10)))",
        "         (b (bytes-concat (list (bytes-u64 123456789012345) (bytes-u64 -42) (bytes-u64 18446744073709551615) (bytes-u64 9223372036854775808)))))",
        "    (list",
        "      (bytes-skip-ws \"  \\t\\nhello\" 0)",
        "      (bytes-skip-ws \"  \\t\\nhello\" 4)",
        "      (bytes-skip-ws \"   \\t\\r\\n\" 0)",
        "      (bytes-skip-ws ws-long 0)",
        "      (bytes-skip-ws ws-long 15)",
        "      (bytes-skip-ws ws70 0)",
        "      (bytes-scan-atom \"hello-world(1)\" 0)",
        "      (bytes-scan-atom \"  foo)bar\" 2)",
        "      (bytes-scan-atom \"(abc)\" 0)",
        "      (bytes-scan-atom \"plain\" 0)",
        "      (bytes-scan-atom sa-long 0)",
        "      (bytes-scan-atom sa-long 50)",
        "      (bytes-scan-atom a72 0)",
        "      (bytes-find-byte \"hello!\" 0 111)",
        "      (bytes-find-byte \"hello!\" 5 111)",
        "      (bytes-find-byte \"hello!\" 0 122)",
        "      (bytes-find-byte fb-long 0 90)",
        "      (bytes-find-byte fb-long 65 90)",
        "      (bytes-find-byte fb-long 66 90)",
        "      (bytes-find-byte fb-long 0 113)",
        "      (bytes-i64-at b 0)",
        "      (bytes-i64-at b 8)",
        "      (bytes-i64-at b 16)",
        "      (bytes-i64-at b 24))))",
        "(defun p7-slice ()",
        "  (let* ((dyn (string-append (p7-rep \"X\" 40) \"FooBarBaz\" (p7-rep \"Y\" 40)))",
        "         (s1 (slice dyn 38 52))",
        "         (s2 (slice s1 2 11))",
        "         (s3 (slice s2 3 6))",
        "         (s0 (slice s2 0 0))",
        "         (sch (slice s2 0 1))",
        "         (_gc (p7-churn 12000 nil)))",
        "    (list",
        "      (slicep s2) (slicep dyn) (slicep nil)",
        "      (slice-len s0) (slice-len s1) (slice-len s2) (slice-len s3)",
        "      (slice-ref s2 0) (slice-ref s2 8) (slice-ref s2 -1) (slice-ref s2 -9)",
        "      (slice-to-string s0) (slice-to-string sch) (slice-to-string s3)",
        "      (eq (slice-to-symbol s3) 'bar)",
        "      (eq (slice-to-symbol (slice s2 0 3)) 'foo)",
        "      (slice-eq s3 \"Bar\")",
        "      (slice-eq \"Bar\" s3)",
        "      (slice-eq s3 (slice \"zzBarww\" 2 5))",
        "      (slice-eq s3 \"Baz\")",
        "      (slice-eq s2 s3)",
        "      (equal s3 (slice \"zzBarww\" 2 5)))))",
        "(defun p7-hamt-build (i n m) (if (fx>= i n) m (p7-hamt-build (fx+ i 1) n (map-put m (string-append \"k\" (number-to-string i)) (fx* i i)))))",
        "(defun p7-hamt-sum (i n m acc) (if (fx>= i n) acc (p7-hamt-sum (fx+ i 1) n m (fx+ acc (map-get m (string-append \"k\" (number-to-string i)))))))",
        "(defun p7-hamt-del-evens (i n m) (if (fx>= i n) m (p7-hamt-del-evens (fx+ i 2) n (map-del m (string-append \"k\" (number-to-string i))))))",
        "(defun p7-hamt ()",
        "  (let* ((m500 (p7-hamt-build 0 500 (make-map)))",
        "         (tot (p7-hamt-sum 0 500 m500 0))",
        "         (m250 (p7-hamt-del-evens 0 500 m500))",
        "         (m-noop (map-put m500 \"k42\" 1764))",
        "         (ma (map-put (make-map) 'alpha 123))",
        "         (ma-noop (map-put ma 'alpha 123))",
        "         (ma-diff (map-put ma 'alpha 124))",
        "         (mp (map-from-pairs (list (cons 'x 10) (cons \"y\" 20) (cons 'x 77))))",
        "         (me (map-from-pairs nil))",
        "         (mm (map-merge (map-from-pairs '((a . 1) (b . 2))) (map-from-pairs '((b . 99) (c . 3))))))",
        "    (list",
        "      (map-len m500) tot (map-len m250)",
        "      (map-has m250 \"k0\") (map-has m250 \"k498\") (map-get m250 \"k499\")",
        "      (map-len m500) (map-get m500 \"k100\")",
        "      (eq m500 m-noop) (eq ma ma-noop) (eq ma ma-diff)",
        "      (map-len mp) (map-get mp 'x) (map-get mp \"y\") (map-len me)",
        "      (map-len mm) (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)",
        "      (equal (map-merge mm (make-map)) mm))))"
    ].

%% Second half of the Phase 7 fixture string list: f64, match, pvec, pmap and 8-actor sys-exec probes.
% local
xat_p7_v2_src_b() ->
    [
        "(defun p7-f64 ()",
        "  (let* ((v0 (f64-vec-from-list nil))",
        "         (va (f64-vec-from-list (list (f64 \"1.5\") 2 (f64 \"-3.0\"))))",
        "         (vb (f64-vec-from-list (list 4 (f64 \"5.0\") 6))))",
        "    (list",
        "      (f64p (f64 5)) (f64p 5) (f64p \"5.0\")",
        "      (f64->str (f64 42)) (f64->str (f64 \"-3.25\"))",
        "      (f64->int (f64 \"3.75\")) (f64->int (f64 \"-3.75\"))",
        "      (f64->str (f64+ (f64 \"1.5\") (f64 \"2.25\")))",
        "      (f64->str (f64- (f64 10) (f64 \"3.5\")))",
        "      (f64->str (f64* (f64 \"2.5\") (f64 4)))",
        "      (f64->str (f64/ (f64 9) (f64 4)))",
        "      (f64->str (f64sqrt (f64 \"2.25\")))",
        "      (f64< (f64 \"1.5\") (f64 \"2.0\")) (f64< (f64 \"2.0\") (f64 \"1.5\"))",
        "      (f64> (f64 \"2.0\") (f64 \"1.5\")) (f64> (f64 \"1.5\") (f64 \"2.0\"))",
        "      (f64= (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\"))) (f64= (f64 1) (f64 2))",
        "      (equal (f64 \"3.5\") (f64+ (f64 1) (f64 \"2.5\")))",
        "      (f64-vec-len v0) (f64-vec-len va)",
        "      (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-ref va 2))",
        "      (f64->str (f64-vec-dot va vb)))))",
        "(defun p7-match-sum (xs acc) (match xs (nil acc) ((cons h tl) (p7-match-sum tl (fx+ acc h)))))",
        "(defun p7-match-cnt (n acc) (match n (0 acc) (_ (p7-match-cnt (fx- n 1) (fx+ acc 1)))))",
        "(defun p7-struct-match ()",
        "  (let* ((p1 (make-p7-pt 10 20))",
        "         (p2 (p7-pt-with-x p1 99))",
        "         (bx (make-p7-box 'ok p1)))",
        "    (list",
        "      (p7-pt-p p1) (p7-pt-p '(1 2))",
        "      (p7-pt-x p1) (p7-pt-y p1) (p7-pt-x p2) (p7-pt-y p2)",
        "      (match bx ((p7-box 'ok (p7-pt a b)) (fx+ a b)) (_ -1))",
        "      (match '(10 20 30) ((list a b c) (fx+ a (fx* b c))) (_ 0))",
        "      (match '(7 8 9) ((cons h (cons m _)) (fx+ h m)) (_ 0))",
        "      (match 'unmatched ((list x) x) (_ 'wild-hit))",
        "      (p7-match-sum '(1 2 3 4 5 6 7 8 9 10) 0)",
        "      (p7-match-cnt 100000 0))))",
        "(defun p7-pvec-build (i n pv) (if (fx>= i n) pv (p7-pvec-build (fx+ i 1) n (pvec-push pv i))))",
        "(defun p7-pvec ()",
        "  (let* ((pv0 (pvec-empty))",
        "         (pv1 (p7-pvec-build 0 1500 pv0))",
        "         (pv2 (pvec-set pv1 500 999999))",
        "         (pv3 (pvec-set pv2 -1 888888)))",
        "    (list",
        "      (pvecp pv0) (pvecp #(1 2)) (pvecp nil)",
        "      (pvec-len pv0) (pvec-len pv1) (pvec-len pv3)",
        "      (pvec-ref pv1 0) (pvec-ref pv1 31) (pvec-ref pv1 32)",
        "      (pvec-ref pv1 500) (pvec-ref pv1 1023) (pvec-ref pv1 1024)",
        "      (pvec-ref pv1 1055) (pvec-ref pv1 1056) (pvec-ref pv1 1499)",
        "      (pvec-ref pv1 -1) (pvec-ref pv1 -1500)",
        "      (pvec-ref pv2 500) (pvec-ref pv2 1499)",
        "      (pvec-ref pv3 500) (pvec-ref pv3 -1))))",
        "(defun p7-row-add10 (row) (if (null row) nil (cons (fx+ (car row) 10) (p7-row-add10 (cdr row)))))",
        "(defun p7-pmap () !actors",
        "  (list",
        "    (pmap (lambda (x) (fx* x x)) '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))",
        "    (pmap p7-row-add10 '((1 2 3 4) (5 6 7 8) (9 10 11 12) (13 14 15 16)))",
        "    (pmap (lambda (x) (fx+ x 1)) nil)",
        "    (pmap (lambda (x) (fx+ x 1)) '(41))))",
        "(defun p7-exec-loop (id k) !exec",
        "  (if (fx<= k 0) t",
        "    (let* ((pay (string-append \"w\" (number-to-string id) \"-\" (number-to-string k)))",
        "           (res (sys-exec (list \"cat\") pay)))",
        "      (if (and (fx= (car res) 0) (equal (cadr res) pay) (equal (nth 2 res) \"\"))",
        "        (p7-exec-loop id (fx- k 1)) nil))))",
        "(defun p7-exec-worker (parent id) (!actors !exec) (send parent (cons id (p7-exec-loop id 4))))",
        "(defun p7-spawn8 (me i) (!actors !exec) (if (fx>= i 8) nil (progn (spawn p7-exec-worker (list me i)) (p7-spawn8 me (fx+ i 1)))))",
        "(defun p7-collect8 (rem okc) !actors (if (fx<= rem 0) okc (let ((m (recv))) (p7-collect8 (fx- rem 1) (if (cdr m) (fx+ okc 1) okc)))))",
        "(defun p7-exec-actors () (!actors !exec) (let ((me (self))) (p7-spawn8 me 0) (let ((n (p7-collect8 8 0))) (list (fx= n 8) n))))"
    ].

%% Return the Phase 7 Wave 1-3 fixture testing SSE2 scanners, slices+GC, HAMT, f64, `defstruct`+`match`, 32-way `pvec`, `pmap`, and 8-actor `sys-exec`.
xat_p7_v2_src() ->
    string_join((xat_p7_v2_src_a() ++ xat_p7_v2_src_b()), "\n").

%% Verify every Phase 7 feature call matches expected output under both normal heap and 64KB GC.
% !caps: !exec
xat_check_p7_calls(Bp, Calls) ->
    case (Calls =:= nil orelse Calls =:= []) of
        true -> nil;
        false ->
            C = al_car(Calls),
            Fn = al_car(C),
            Exp = al_car(al_cdr(C)),
            {values, Ok1, Out1, Err1} = xat_exec_check([Bp, "--call", Fn], "", ("P7 AOT " ++ Fn)),
            case ((Ok1 =:= nil orelse Ok1 =:= []) orelse (not (xat_trim(Out1) =:= Exp))) of
                true -> ("Phase7 AOT " ++ Fn ++ " mismatch:\n  GOT=" ++ xat_trim(Out1) ++ "\n  EXP=" ++ Exp);
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([Bp, "--gc-size", "65536", "--call", Fn], "", ("P7 GC64K " ++ Fn)),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= Exp))) of
                        true -> ("Phase7 GC64K " ++ Fn ++ " mismatch:\n  GOT=" ++ xat_trim(Out2) ++ "\n  EXP=" ++ Exp);
                        false -> xat_check_p7_calls(Bp, al_cdr(Calls))
                    end
            end
    end.

%% Phase 7: compile and verify all Wave 1-3 Alien v2 runtime capabilities, static/objdump checks, and slice GC survival.
% !caps: (!io !fs !exec)
xat_run_phase7(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    Lp = xat_put_file(Td, "p7_v2.aln", xat_p7_v2_src()),
    Bp = xat_path_join(Td, "p7_v2_elf"),
    case xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", Lp, Bp, "Phase7 v2") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat_first_err([xat_check_ldd_static(Bp, "Phase7 ELF64"), xat_check_objdump_elf(Bp, "Phase7 ELF64")]) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    begin
                        ExpSse = "(4 4 6 70 70 70 11 5 0 5 72 72 72 4 -1 -1 65 65 -1 -1 123456789012345 -42 -1 -9223372036854775808)",
                        ExpSl = "(t nil nil 0 14 9 3 70 122 122 70 \"\" \"F\" \"Bar\" t t t t t nil nil t)",
                        ExpHm = "(500 41541750 250 nil nil 249001 500 10000 t t nil 2 77 20 0 3 1 99 3 t)",
                        ExpF64 = "(t nil nil \"42.0\" \"-3.25\" 3 -3 \"3.75\" \"6.5\" \"10.0\" \"2.25\" \"1.5\" t nil t nil t nil t 0 3 \"1.5\" \"-3.0\" \"-2.0\")",
                        ExpSm = "(t nil 10 20 99 20 30 610 15 wild-hit 55 100000)",
                        ExpPv = "(t nil nil 0 1500 1500 0 31 32 500 1023 1024 1055 1056 1499 1499 0 999999 1499 999999 888888)",
                        ExpPm = "((1 4 9 16 25 36 49 64 81 100 121 144 169 196 225 256) ((11 12 13 14) (15 16 17 18) (19 20 21 22) (23 24 25 26)) nil (42))",
                        ExpEx = "(t 8)",
                        case xat_check_p7_calls(
                            Bp,
                            [
                                ["p7-sse", ExpSse],
                                ["p7-slice", ExpSl],
                                ["p7-hamt", ExpHm],
                                ["p7-f64", ExpF64],
                                ["p7-struct-match", ExpSm],
                                ["p7-pvec", ExpPv],
                                ["p7-pmap", ExpPm],
                                ["p7-exec-actors", ExpEx]
                            ]
                        ) of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                begin
                                    {values, OkG, OutG, ErrG} = xat_exec_check(
                                        [Bp, "--gc-size", "65536", "--gc-stats", "--call", "p7-slice"],
                                        "",
                                        "Phase7 slice GC stats"
                                    ),
                                    case ((OkG =:= nil orelse OkG =:= []) orelse (not (xat_trim(OutG) =:= ExpSl))) of
                                        true -> ("Phase7 slice GC64K stats mismatch: " ++ OutG);
                                        false ->
                                            GcN = xat_extract_int_after(ErrG, "GC_COLLECTIONS="),
                                            case (GcN < 3) of
                                                true -> ("Phase7 slice expected >=3 GCs, got " ++ al_str(GcN));
                                                false ->
                                                    xat_pass(
                                                        T0,
                                                        "Phase 7",
                                                        ("Wave 1-3 pure-by-default + " ++ xat_objdump_note() ++ ": SSE2, slice+GC(" ++ al_str(GcN) ++ "), " ++ "HAMT(eq-noop/merge), f64+vec, defstruct+match(100k TCO), " ++ "pvec(1500), pmap(pool+nested), 8-actor sys-exec OK")
                                                    )
                                            end
                                    end
                                end
                        end
                    end
            end
    end.

%% Return the Phase 8 -O2 differential fixture exercising leaf TCO, escape slices, FBIP spine reuse, `mv-let`, 6-arg TCO, cons batching, and peel inlining.
xat_p8_o2_src() ->
    string_join(
        [
            "(defun o2-make-alist (n acc)",
            "  (if (fx<= n 0) acc",
            "    (o2-make-alist (fx- n 1)",
            "      (cons (cons (string-to-symbol (string-append \"k\" (number-to-string n))) (fx* n 3)) acc))))",
            "(defun o2-lenv-find (key env)",
            "  (if (null env) nil",
            "    (if (eq (car (car env)) key)",
            "      (cdr (car env))",
            "      (o2-lenv-find key (cdr env)))))",
            "(defun o2-sum-bytes (s i n acc)",
            "  (if (fx>= i n) acc",
            "    (o2-sum-bytes s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
            "(defun o2-swap-loop (n a b)",
            "  (if (fx<= n 0) (list a b)",
            "    (o2-swap-loop (fx- n 1) b (fx+ a 1))))",
            "(defun o2-slice-sym (s i j)",
            "  (let ((sl (slice s i j)))",
            "    (slice-to-symbol sl)))",
            "(defun o2-slice-branch (s i j flag tbl)",
            "  (let ((sl (slice s i j)))",
            "    (if flag (slice-to-symbol sl) (map-get tbl sl))))",
            "(defun o2-slice-sink (s i j tbl val)",
            "  (let ((sl (slice s i j)))",
            "    (if (map-has tbl sl)",
            "      (map-get tbl sl)",
            "      (let ((m2 (map-put tbl sl val)))",
            "        (list (map-len m2) (map-get m2 (substring s i j)))))))",
            "(defun o2-slice-eq-check (s i j)",
            "  (let ((sl (slice s i j)))",
            "    (list (slice-eq sl \"Gamma\") (slice-eq \"Gamma\" sl) (slice-eq sl \"Delta\"))))",
            "(defun-local o2-fbip-loop (n stk acc)",
            "  (if (fx<= n 0)",
            "    (list acc (car (car stk)))",
            "    (if (fx= (fxmod n 3) 0)",
            "      (o2-fbip-loop (fx- n 1) (cons nil stk) (fx+ acc 1))",
            "      (o2-fbip-loop (fx- n 1) (cons (cons n (car stk)) (cdr stk)) (fx+ acc (fxmod n 7))))))",
            "(defun-local o2-fbip-nil-guard (n stk acc)",
            "  (if (fx<= n 0)",
            "    (list acc (car stk))",
            "    (o2-fbip-nil-guard (fx- n 1) (cons n (cdr stk)) (fx+ acc n))))",
            "(defun o2-mv-leaf (x)",
            "  (if (fx< x 0)",
            "    (error \"o2-mv-leaf: negative\")",
            "    (values (fx+ x 1) (fx* x 2) (fx- x 3))))",
            "(defun o2-mv3 (x)",
            "  (if (fx= x 0)",
            "    (values 0 0 0)",
            "    (o2-mv-leaf x)))",
            "(defun o2-mv-use (x)",
            "  (mv-let (a b c) (o2-mv3 x)",
            "    (list a b c)))",
            "(defun o2-tco6 (n idx a b c d)",
            "  (if (fx<= n 0)",
            "    (list idx a b c d)",
            "    (let* ((p (cons (fx+ n a) (fx+ idx b)))",
            "           (u (car p))",
            "           (v (cdr p)))",
            "      (o2-tco6 (fx- n 1) (fx+ idx (fxmod (fx+ u v) 7)) a b c d))))",
            "(defun o2-cons-batch (n acc)",
            "  (if (fx<= n 0)",
            "    (list (car (car acc)) (cdr (car acc)) (car (cdr acc)))",
            "    (o2-cons-batch (fx- n 1) (cons (cons n (fx+ n 1)) (cons (fx* n 2) acc)))))",
            "(defun o2-skip-line (s i n)",
            "  (if (fx>= i n) i",
            "    (if (fx= (char-code-at s i) 10) (fx+ i 1)",
            "      (o2-skip-line s (fx+ i 1) n))))",
            "(defun o2-skip-ws (s i n)",
            "  (if (fx>= i n) i",
            "    (let ((c (char-code-at s i)))",
            "      (if (or (fx= c 32) (or (fx= c 9) (or (fx= c 10) (fx= c 13))))",
            "        (o2-skip-ws s (fx+ i 1) n)",
            "        (if (fx= c 59)",
            "          (o2-skip-ws s (o2-skip-line s (fx+ i 1) n) n)",
            "          i)))))",
            "(defun o2-run-all ()",
            "  (let* ((env (o2-make-alist 50 nil))",
            "         (tbl0 (map-put (map-put (make-map) \"Alpha\" 123) \"Gamma\" 456))",
            "         (tbls (map-put (map-put (make-map) (slice \"zzAlphaww\" 2 7) 888) (slice \"qqGammaee\" 2 7) 999))",
            "         (s-ws \"  \\t; skip comment\\n  ; second\\n  target\")",
            "         (pos (o2-skip-ws s-ws 0 (string-length s-ws))))",
            "    (list",
            "      (o2-lenv-find 'k1 env) (o2-lenv-find 'k25 env) (o2-lenv-find 'k50 env) (o2-lenv-find 'nope env)",
            "      (o2-sum-bytes \"Hello-O2!\" 0 9 0)",
            "      (o2-swap-loop 101 10 20)",
            "      (eq (o2-slice-sym \"xxAlphayy\" 2 7) 'alpha)",
            "      (eq (o2-slice-branch \"xxAlphayy\" 2 7 t tbl0) 'alpha)",
            "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbl0)",
            "      (o2-slice-branch \"xxAlphayy\" 2 7 nil tbls)",
            "      (o2-slice-branch \"xxMissing\" 2 9 nil tbls)",
            "      (o2-slice-sink \"xxAlphayy\" 2 7 tbl0 99)",
            "      (o2-slice-sink \"xxBetayy\" 2 6 tbl0 777)",
            "      (o2-slice-eq-check \"zzGammaww\" 2 7)",
            "      (o2-fbip-loop 5000 (list nil) 0)",
            "      (o2-fbip-nil-guard 10 nil 0)",
            "      (o2-mv-use 0)",
            "      (o2-mv-use 7)",
            "      (o2-tco6 200 1 11 22 33 44)",
            "      (o2-cons-batch 4000 nil)",
            "      pos",
            "      (substring s-ws pos (string-length s-ws)))))"
        ],
        "\n"
    ).

%% Verify `alien -O2` produces a binary whose output matches the Phase 8 differential baseline.
% !caps: (!fs-ro !exec)
xat_verify_cli_o2(CliBin, Comp, Lp, BpCli, ExpOut) ->
    case ((CliBin =:= "") orelse al_null(xat_stat_exists(CliBin))) of
        true -> {values, nil, "cli-o2:skip"};
        false ->
            {values, Ok1, Out1, Err1} = xat_exec_check(
                [CliBin, "--native-compiler", Comp, "--file", Lp, "-O2", "--out-elf", BpCli],
                "",
                "Phase8 cli -O2 build"
            ),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, ("Phase8 cli -O2 build failed: " ++ Out1), "cli-o2:FAIL"};
                false ->
                    {values, Ok2, Out2, Err2} = xat_exec_check([BpCli, "--call", "o2-run-all"], "", "Phase8 cli -O2 run"),
                    case ((Ok2 =:= nil orelse Ok2 =:= []) orelse (not (xat_trim(Out2) =:= ExpOut))) of
                        true -> {values, ("Phase8 cli -O2 parity mismatch:\n  GOT=" ++ xat_trim(Out2) ++ "\n  EXP=" ++ ExpOut), "cli-o2:FAIL"};
                        false -> {values, nil, "cli-o2:PASS"}
                    end
            end
    end.

%% Phase 8: compile the -O2 suite at -O1 and -O2 and verify exact `-O1 == -O2 == GC64K == cli -O2` parity plus objdump.
% !caps: (!io !fs !exec)
xat_run_phase8(Cfg, Td) ->
    T0 = sys_time_ns(),
    Comp = maps:get("compiler", Cfg, nil),
    CliBin = maps:get("cli", Cfg, nil),
    Lp = xat_put_file(Td, "p8_o2.aln", xat_p8_o2_src()),
    Bp1 = xat_path_join(Td, "p8_o1_elf"),
    Bp2 = xat_path_join(Td, "p8_o2_elf"),
    BpCli = xat_path_join(Td, "p8_cli_o2_elf"),
    Ce1 = xat_compile_elf(Comp, "xa-compile-air-m4b-elf-packed", Lp, Bp1, "Phase8 -O1"),
    Ce2 = xat_compile_elf(Comp, "xa-compile-air-m4b-elf-o2", Lp, Bp2, "Phase8 -O2"),
    case xat_first_err([Ce1, Ce2]) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat_first_err([xat_check_ldd_static(Bp2, "Phase8 -O2 ELF64"), xat_check_objdump_elf(Bp2, "Phase8 -O2 ELF64")]) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xat_bind_ok(
                        ok1(out1, err1),
                        xat_exec_check([Bp1, "--call", "o2-run-all"], "", "Phase8 -O1 run"),
                        xat_bind_ok(
                            ok2(out2, err2),
                            xat_exec_check([Bp2, "--call", "o2-run-all"], "", "Phase8 -O2 run"),
                            begin
                                S1 = xat_trim(out1),
                                S2 = xat_trim(out2),
                                case (not (S1 =:= S2)) of
                                    true -> ("Phase8 -O1 vs -O2 parity mismatch:\n  O1=" ++ S1 ++ "\n  O2=" ++ S2);
                                    false ->
                                        {values, Ok1g, Out1g, Err1g} = xat_exec_check([Bp1, "--gc-size", "65536", "--call", "o2-run-all"], "", "Phase8 -O1 GC64K"),
                                        case ((Ok1g =:= nil orelse Ok1g =:= []) orelse (not (xat_trim(Out1g) =:= S1))) of
                                            true -> ("Phase8 -O1 GC64K mismatch: " ++ Out1g);
                                            false ->
                                                {values, Ok2g, Out2g, Err2g} = xat_exec_check(
                                                    [Bp2, "--gc-size", "65536", "--gc-stats", "--call", "o2-run-all"],
                                                    "",
                                                    "Phase8 -O2 GC64K"
                                                ),
                                                case ((Ok2g =:= nil orelse Ok2g =:= []) orelse (not (xat_trim(Out2g) =:= S1))) of
                                                    true -> ("Phase8 -O2 GC64K mismatch: " ++ Out2g);
                                                    false ->
                                                        xat_bind_err(
                                                            e_cli('s-cli'),
                                                            xat_verify_cli_o2(CliBin, Comp, Lp, BpCli, S1),
                                                            begin
                                                                GcN = xat_extract_int_after(Err2g, "GC_COLLECTIONS="),
                                                                Ms = xat_ms_since(T0),
                                                                print(("  [PASS] Phase 8 (" ++ al_str(Ms) ++ " ms): " ++ "-O1 == -O2 exact parity + " ++ xat_objdump_note() ++ " + GC64K(" ++ al_str(GcN) ++ "): " ++ "leaf-TCO, escape-slice, FBIP(5000+nil-guard), mv3, tco6, cons2, peel-inline, " ++ 's-cli')),
                                                                nil
                                                            end
                                                        )
                                                end
                                        end
                                end
                            end
                        )
                    )
            end
    end.

%% Return the Phase 9 gradual-typing fixture exercising typed structs, unboxed f64 ops, polymorphic `len`/`at`/`put`/`str`/`sym`/`int`, and dynamic ops.
xat_p9_types_src() ->
    string_join(
        [
            "(defstruct pt2 (x i64) (y i64))",
            "(defstruct vec3 (x f64) (y f64) (z f64))",
            "(defstruct box1 (val i64))",
            "(defstruct leg2 (a b))",
            "(struct seg (s str) (a i64) (b i64))",
            "(defun p9-add-i64 ((a i64) (b i64)) -> i64 (fx+ a b))",
            "(defun-local p9-str-sum ((s str) (i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx>= i n) acc",
            "    (p9-str-sum s (fx+ i 1) n (fx+ acc (char-code-at s i)))))",
            "(defun p9-dot3 ((a vec3) (b vec3)) -> f64",
            "  (f64+ (f64* (vec3-x a) (vec3-x b))",
            "        (f64+ (f64* (vec3-y a) (vec3-y b))",
            "              (f64* (vec3-z a) (vec3-z b)))))",
            "(def- p9-f64-overload ((a vec3) (b vec3)) -> f64",
            "  (+ (* (vec3-x a) (vec3-x b)) (* (vec3-y a) (vec3-y b)) (* (vec3-z a) (vec3-z b))))",
            "(def- p9-f64-ops ((x f64) (y f64))",
            "  (list (int (+ x y)) (int (- x y)) (int (* x y)) (int (/ x y))",
            "        (< x y) (> x y) (= x y)",
            "        (if (< x y) 11 12)",
            "        (if (> x y) 21 22)",
            "        (if (= x x) 31 32)",
            "        (if (= x y) 41 42)))",
            "(defun p9-pair-sum ((p pair)) -> i64 (fx+ (car p) (cdr p)))",
            "(defun p9-vec-second ((v vec)) -> i64 (vec-ref v 2))",
            "(defun-local p9-f64vec-sum ((fv f64-vec) (i i64) (n i64) (acc f64)) -> f64",
            "  (if (fx>= i n) acc",
            "    (p9-f64vec-sum fv (fx+ i 1) n (f64+ acc (f64-vec-ref fv i)))))",
            "(defun p9-typed-lets ((n i64)) -> i64",
            "  (let (((x i64) (fx+ n 5))",
            "        ((y f64) (f64 3)))",
            "    (let* (((a i64) (fx* x 2))",
            "           ((b f64) (f64+ (f64 a) y)))",
            "      (f64->int b))))",
            "(defun p9-vec-arities ()",
            "  (let* ((v0 (vec))",
            "         (v1a (vec 10)) (v1b (vec (fx+ 5 5)))",
            "         (v2a (vec 1 2)) (v2b (vec (fx+ 0 1) (fx+ 1 1)))",
            "         (v3a (vec 1 2 3)) (v3b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2)))",
            "         (v4a (vec 1 2 3 4)) (v4b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2)))",
            "         (v5a (vec 1 2 3 4 5)) (v5b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3)))",
            "         (v6a (vec 1 2 3 4 5 6)) (v6b (vec (fx+ 0 1) (fx+ 1 1) (fx+ 1 2) (fx+ 2 2) (fx+ 2 3) (fx+ 3 3))))",
            "    (list (vec-len v0) (vec-ref v1a 0) (vec-ref v1b 0)",
            "          (vec-ref v2a 1) (vec-ref v2b 1)",
            "          (vec-ref v3a 2) (vec-ref v3b 2)",
            "          (vec-ref v4a 3) (vec-ref v4b 3)",
            "          (vec-ref v5a 4) (vec-ref v5b 4)",
            "          (vec-ref v6a 5) (vec-ref v6b 5))))",
            "(defun-local p9-churn-loop ((i i64) (acc i64)) -> i64",
            "  (if (fx<= i 0) acc",
            "    (let* (((p pt2) (make-pt2 i (fx+ i 1)))",
            "           ((b box1) (make-box1 (pt2-x p)))",
            "           ((v vec) (vec i (pt2-y p) (box1-val b))))",
            "      (p9-churn-loop (fx- i 1) (fx+ acc (fx+ (vec-ref v 0) (vec-ref v 2)))))))",
            "(defun p9-f64-cmp ()",
            "  (list (f64< (f64 1) (f64 2)) (f64> (f64 1) (f64 2)) (f64= (f64 5) (f64 5))",
            "        (if (f64< (f64 2) (f64 5)) 11 22)",
            "        (if (f64> (f64 2) (f64 5)) 11 22)",
            "        (if (f64= (f64 5) (f64 5)) 33 44)))",
            "(defun p9-preds ((n i64))",
            "  (let ((anyv (if (fx= (p9-add-i64 n 2) 5) \"hi\" 0)))",
            "    (list (stringp \"ok\") (stringp anyv)",
            "          (vecp (make-pt2 1 2)) (pairp (cons 1 2))",
            "          (f64p (f64 1)) (numberp 42) (numberp anyv))))",
            "(defun p9-opt-checks ((x i64)) -> i64",
            "  (let ((dead (cons x 99))",
            "        (p (cons (fx+ x 0) (fx* 1 20)))",
            "        (k (fx* x 1))",
            "        (z (fx* x 0)))",
            "    (let* ((a x)",
            "           (b a)",
            "           (dead2 (vec a b 3))",
            "           (c (if (not (fx< b 5)) (vec-ref (vec 100 b 300) 1) 999))",
            "           (d (if (null (fx= b 10)) 888 (vec-len (vec b 1 2 3))))",
            "           (e (fx+ (car (cons c 0)) (cdr (cons 0 d)))))",
            "      (fx+ (fx+ (car p) (cdr p))",
            "           (fx+ (fx+ k z)",
            "                (fx+ e (fx+ (if (not nil) 7 8) (if (not t) 7 8))))))))",
            "(def- p9-mv-pair ((x i64)) (values (+ x 10) (* x 2)))",
            "(def- p9-dyn ((x any)) -> any x)\n(def- p9-poly-static ((s str) (v vec) (sg seg) (m map) (sl slice) (fv f64-vec) (pr pair) (ls list))",
            "  (let* (((m0 map) (map))",
            "         ((m2 map) (put m 'k4 40))",
            "         ((m3 map) (del m2 'k1))",
            "         ((v2 vec) (put v 1 88))",
            "         ((sg2 vec) (put (p9-dyn sg) 2 99))",
            "         ((n0 i64) 55)",
            "         ((x0 f64) (f64 3))",
            "         ((sy sym) 'bar))",
            "    (list",
            "      (list (len s) (len v) (len sg) (len m0) (len m) (len sl) (len fv) (len pr) (len ls))",
            "      (list (at s 1) (at v 2) (at sg 3) (at sl 1) (int (at fv 2)) (at pr 1) (at ls 2))",
            "      (list (len m2) (get m2 'k4) (has m 'k1) (has m3 'k1) (len m3) (at v2 1) (at sg2 2) (seg-a sg))",
            "      (list (str n0) (str x0) (str 'ok) (str sl) (str s))",
            "      (list (sym \"foo\") (sym (slice s 1 4)) (sym sy))",
            "      (list (int x0) (int \"123\") (int n0))",
            "      (list (cat) (cat \"x\") (cat \"a\" \"b\") (cat \"a\" \"b\" \"c\" \"d\"))",
            "      (list (sub s 1 4) (byte s 0)))))",
            "(def- p9-slice-escape ((s str) (i i64) (j i64) (m map))",
            "  (list (sym (slice s i j)) (str (slice s i j)) (get m (slice s i j))))",
            "(def- p9-dyn-ops (c i m)",
            "  (list (len c) (at c i) (str i) (sym \"DynSym\") (int \"42\")",
            "        (len (put m 'z 99)) (funcall len c) (apply cat (list \"a\" \"b\" \"c\"))))",
            "(def p9-run-all ()",
            "  (let* (((va vec3) (make-vec3 (f64 3) (f64 4) (f64 0)))",
            "         ((vb vec3) (make-vec3 (f64 3) (f64 4) (f64 12)))",
            "         ((d f64) (p9-dot3 va vb))",
            "         ((fv f64-vec) (f64-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))",
            "         (sl (slice \"abcdef\" 1 5))",
            "         (lg (make-leg2 13 29))",
            "         ((sg seg) (make-seg \"abcdef\" 1 4))",
            "         ((m1 map) (map 'k1 10 'k2 20 'k3 30))",
            "         ((ms map) (map (slice \"xxbcdyy\" 2 5) 77 (slice \"qqefzz\" 2 4) 88))",
            "         (v3 (vec 10 20 30))",
            "         (pr (cons 11 (cons 22 nil)))",
            "         (ls (list 11 22 33)))",
            "    (bind (u v) (p9-mv-pair 7)",
            "      (list",
            "        (p9-add-i64 19 23)",
            "        (p9-str-sum \"ABC\" 0 (len \"ABC\") 0)",
            "        (f64->int (f64sqrt d))",
            "        (p9-pair-sum (cons 17 25))",
            "        (p9-typed-lets 10)",
            "        (p9-vec-arities)",
            "        (p9-churn-loop 3000 0)",
            "        (p9-f64-cmp)",
            "        (f64->int (p9-f64vec-sum fv 0 4 (f64 0)))",
            "        (list (slice-ref sl 0) (slice-ref sl 3) (slice-ref sl -1) (slice-ref sl -4))",
            "        (p9-preds 3)",
            "        (p9-opt-checks 10)",
            "        (pt2-x (make-pt2 7 9))",
            "        (if (not nil) 9)",
            "        (if (not t) 9)",
            "        (list (fxand 15 6) (fxor 8 3) (fxxor 12 10) (fxshl 3 4) (fxshr 64 3))",
            "        (fx+ (leg2-a lg) (leg2-b lg))",
            "        (p9-vec-second (make-pt2 33 77))",
            "        (+ u v)",
            "        (int (p9-f64-overload va vb))",
            "        (p9-f64-ops (f64 6) (f64 3))",
            "        (p9-poly-static \"abcdef\" v3 sg m1 sl fv pr ls)",
            "        (p9-slice-escape \"abcdef\" 1 4 ms)",
            "        (list (p9-dyn-ops \"ABCD\" 2 (map 'a 1))",
            "              (p9-dyn-ops v3 1 (map))",
            "              (p9-dyn-ops ls 2 (map 'k 5))",
            "              (p9-dyn-ops sl 0 (map)))))))"
        ],
        "\n"
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

