% [Alien pure view (erlang) | 46 fns, 0 structs | 45 effectful]
% effects: sys-exec=2, spawn=1
-module(alien_mod).
-export([xae_assert_ok/3, xae_assert_run_ex/4, xae_assert_run/4, xae_assert_err/3, xae_test_vec/0, xae_test_mv/0, xae_test_fx/0, xae_test_case/0, xae_test_pmap/0, xae_test_bytes/0, xae_test_str/0, xae_test_vis/0, xae_assert_err_msg/4, xae_test_jit/0, xae_test_actor/0, xae_run_dist_node2/3, xae_dist_child_runner/5, xae_test_dist/0, xae_test_dist_try/1, xae_test_dist_at/1, xae_test_sys/0, xae_test_v2/0, xae_test_sprint234/0, xae_test_t9c/0, xae_test_t9c_xat/0, xae_assert_impl_sig_rejects/2]).

%% Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch.
% !caps: !io
xae_assert_ok(Label, Got, Exp) ->
    case al_truthy(xae_equal(Got, Exp)) of
        true -> true;
        false ->
            print("FAIL", Label, "GOT:", xae_format_sexp(Got), "EXP:", xae_format_sexp(Exp)),
            nil
    end.

%% Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_run_ex(Label, Src, Exp, Genv) ->
    {values, Ok, V, Ng} = xae_try_run_ex(Src, Genv),
    case al_truthy(Ok) of
        true -> {values, xae_assert_ok(Label, V, Exp), Ng};
        false ->
            print("FAIL", Label, "UNEXPECTED ERROR:", V),
            {values, nil, Ng}
    end.

%% Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_run(Label, Src, Exp, Genv) ->
    {values, Ok, _Ng} = xae_assert_run_ex(Label, Src, Exp, Genv),
    Ok.

%% Self-test helper asserting that evaluating Alien source raises an interpreter error.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_err(Label, Src, Genv) ->
    R = xae_try_run(Src, Genv),
    case al_null(al_car(R)) of
        true -> true;
        false ->
            print("FAIL", Label, "EXPECTED ERROR, GOT:", xae_format_sexp(al_cdr(R))),
            nil
    end.

%% Checks an isolated program without sharing bindings from an earlier test.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_check_eval(string(), string(), any()) -> any().
xae_check_eval(Label, Src, Expected) ->
    xae_assert_run(Label, Src, Expected, xae_make_env()).

%% Requires failure in a fresh default evaluator environment.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_check_error(string(), string()) -> any().
xae_check_error(Label, Src) ->
    xae_assert_err(Label, Src, xae_make_env()).

%% Requires a diagnostic substring in a fresh default evaluator environment.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_check_error_msg(string(), string(), string()) -> any().
xae_check_error_msg(Label, Src, Substr) ->
    xae_assert_err_msg(Label, Src, Substr, xae_make_env()).

%% Builds a flat list of rejection assertions from the rows of a test table.
% local
% -spec xae_check_error_forms(list(any()), list(any())) -> list(any()).
xae_check_error_forms(Rows, Acc) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> lists:reverse(Acc);
        false -> xae_check_error_forms(al_cdr(Rows), al_cons(al_cons('xae-check-error', al_car(Rows)), Acc))
    end.

%% Runs a table of isolated rejection checks in order, stopping at the first failure.
% @macro
xae_check_errors(Rows) ->
    al_cons('and', xae_check_error_forms(Rows, nil)).

%% Suite 1: Flat Immutable Vectors (vec)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_vec() ->
    Env = xae_make_env(),
    case al_truthy(xae_assert_run(
        "vec-main",
        "(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))",
        [
            true,
            true,
            nil,
            nil,
            truthy,
            0,
            3,
            3,
            2,
            3,
            1,
            3,
            3,
            1,
            99,
            2,
            77,
            3,
            true,
            nil,
            true,
            true,
            true,
            "#()",
            "#(1 2 3)",
            "#(1 (a #(2 3)) \"hi\")",
            "(#() #(1 2 3))",
            "(#(1 2 3) . #())",
            found,
            true
        ],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err("generated builtin is not source syntax", "(__xae_b_vec-set (vec 1) 0 9)", Env)) of
                true ->
                    case al_truthy(xae_assert_err(
                        "macro cannot emit a generated builtin",
                        "(defmacro bad () (list (sym \"__xae_b_vec-set\") '(vec 1) 0 9)) (bad)",
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_ok(
                                "vec-quote-fmt",
                                xae_format_sexp(al_car(xae_parse_lisp("'#(1 2 #(3))"))),
                                "'#(1 2 #(3))"
                            )) of
                                true ->
                                    case al_truthy(xae_check_eval("vec-quote-eval", "'#(1 2 #(3))", al_vec([1, 2, al_vec([3])]))) of
                                        true ->
                                            xae_check_errors([("vec-oob-pos")("(vec-ref #(1 2) 2)"), ("vec-oob-neg")("(vec-ref #(1 2) -3)"), ("vec-nonvec")("(vec-ref '(1 2) 0)"), ("vec-set-empty")("(vec-set #() 0 1)"), ("vec-len-nonvec")("(vec-len '(1 2))"), ("vec-dotted")("#(1 . 2)"), ("vec-unclosed")("#(1 2")]);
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

%% Suite 2: Multiple Return Values (mv)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_mv() ->
    Env = xae_make_env(),
    {values, Ok1, Env1} = xae_assert_run_ex(
        "mv-main",
        "(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1))\n           (let ((x 1)) (let ((x (values 2 3)) (y x)) (list x y)))\n           (let* ((x 1) (y (values (+ x 1) 3)) (x y)) (list x y))\n           (let ((x 1)) (par-let ((x (values 2 3)) (y x)) (list x y))))",
        [
            [3, 2],
            [10, 11, 12, 13],
            [nil, nil],
            [42, nil, nil],
            [10, 11],
            [2, 1, nil, nil, nil],
            [99, nil],
            discarded,
            13,
            3,
            good,
            good,
            88,
            2,
            7,
            [5, 0, 5],
            [-1, -2, -3],
            [4, 8, 12],
            [3, 5],
            [11, 22, 33],
            [44, 55, 66],
            [0, 200010000, 200010001],
            [2, 1],
            [2, 2],
            [2, 1]
        ],
        Env
    ),
    case al_truthy(Ok1) of
        true ->
            case al_truthy(xae_check_eval("mv-top", "(values 101 202 303)", 101)) of
                true ->
                    case al_truthy(xae_check_eval("mv-empty", "(values)", nil)) of
                        true ->
                            begin
                                C = xae_try_call(Env1, "divmod", [17, 5]),
                                case al_truthy(al_car(C)) of true -> xae_assert_ok("mv-call", al_cdr(C), 3); false -> nil end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 3: 61-Bit Signed Fixnum & Bitwise (fx)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_fx() ->
    Max61 = 1152921504606846975,
    Min61 = -1152921504606846976,
    case al_truthy(xae_check_eval(
        "fx-main",
        "(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))",
        [
            35,
            Min61,
            Max61,
            -42,
            Min61,
            -2,
            -4,
            1,
            -4,
            -1,
            true,
            nil,
            true,
            nil,
            true,
            nil,
            true,
            nil,
            true,
            nil,
            255,
            8,
            14,
            6,
            -1,
            Min61,
            0,
            1,
            -4,
            -1,
            -1,
            1,
            -19,
            12
        ]
    )) of
        true ->
            xae_check_errors([("fx-div0")("(fx/ 1 0)"), ("fx-mod0")("(fxmod 1 0)"), ("fx-badtype")("(fx+ \"a\" 1)")]);
        false -> nil
    end.

%% Suite 4: Dispatch Special Form (case)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_case() ->
    xae_check_eval(
        "case-main",
        "(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))",
        [
            1,
            'two-or-three',
            2,
            20,
            'fallback-else',
            'fallback-t',
            nil,
            'vec-hit',
            'matched-t-sym',
            [10, 20],
            'matched-nil',
            'single-zero'
        ]
    ).

%% Suite 5: Pure Immutable Persistent Maps (pmap)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_pmap() ->
    case al_truthy(xae_check_eval(
        "pmap-main",
        "(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))",
        [
            true,
            nil,
            nil,
            truthy,
            "#<map:0>",
            "#<map:6>",
            "(#<map:5>)",
            0,
            nil,
            1,
            nil,
            'pair-val',
            'pair-val-2',
            a,
            b,
            nil,
            "forty-two",
            100,
            'vec-val',
            true,
            nil,
            nil,
            nil,
            6,
            5,
            5,
            true,
            nil,
            5,
            true,
            true,
            nil,
            'found-map-key',
            'pid-val'
        ]
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "pmap-stress",
                "(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))",
                [500, 250, 0, nil, 248004, nil, 249001, 249001, 250],
                xae_make_env()
            )) of
                true ->
                    xae_check_errors([("pmap-badtype")("(map-get '(1) 'a)"), ("pmap-no-tbl")("(make-tbl)"), ("pmap-no-tblp")("(tblp nil)")]);
                false -> nil
            end;
        false -> nil
    end.

%% Suite 6: Pure Immutable Byte Operations (bytes)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_bytes() ->
    Tmp = ("/tmp/xae_bytes_" ++ al_str(sys_time_ns()) ++ ".bin"),
    Code = ("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"" ++ Tmp ++ "\" 493))\n                         (st (sys-stat \"" ++ Tmp ++ "\"))\n                         (raw (read-file \"" ++ Tmp ++ "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))"),
    Ok = case al_truthy(xae_check_eval(
        "bytes-main",
        Code,
        [
            16,
            16,
            0,
            0,
            255,
            255,
            nil,
            0,
            4294967295,
            72623859790382856,
            true,
            493,
            4,
            72,
            195,
            2,
            195,
            169,
            "",
            true
        ]
    )) of
        true ->
            xae_check_errors([("bytes-patch-short")("(bytes-patch-u32 \"abc\" 0 1)"), ("bytes-patch-neg")("(bytes-patch-u32 \"abcd\" -1 1)"), ("bytes-patch-oob")("(bytes-patch-u32 \"abcd\" 1 1)"), ("bytes-u32at-oob")("(bytes-u32-at \"abc\" 0)"), ("bytes-u64at-oob")("(bytes-u64-at \"abcdefg\" 0)"), ("bytes-no-buf")("(make-buf)"), ("bytes-no-bufp")("(bufp nil)")]);
        false -> nil
    end,
    sys_unlink(Tmp),
    Ok.

%% Suite 7: Zero-Alloc String Builtins (str)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_str() ->
    case al_truthy(xae_check_eval(
        "str-main",
        "(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))",
        [65, 67, 67, 65, true, true, nil, nil, true, nil, 0, 7, 0, -1, -1, "a-b-c", "solo", ""]
    )) of
        true ->
            case al_truthy(xae_check_error("str-oob-pos", "(char-code-at \"ab\" 2)")) of
                true ->
                    xae_check_error("str-oob-neg", "(char-code-at \"ab\" -3)");
                false -> nil
            end;
        false -> nil
    end.

%% Suite 8: Visibility Special Forms (vis)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_vis() ->
    Env = xae_make_env(),
    {values, Ok1, Env1} = xae_assert_run_ex(
        "vis-main",
        "(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))",
        [nil, 114, 105],
        Env
    ),
    case al_truthy(Ok1) of
        true ->
            begin
                C1 = xae_try_call(Env1, "public-fn", [10]),
                C2 = xae_try_call(Env1, "secret-helper", [10]),
                case al_truthy(al_car(C1)) of
                    true ->
                        case al_truthy(xae_assert_ok("vis-c1", al_cdr(C1), 120)) of
                            true ->
                                case al_truthy(al_car(C2)) of true -> xae_assert_ok("vis-c2", al_cdr(C2), 110); false -> nil end;
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Suite 9: In-Process JIT Builtin (jit)
%% Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_assert_err_msg(Label, Src, Substr, Genv) ->
    R = xae_try_run(Src, Genv),
    case (al_null(al_car(R)) andalso is_list(al_cdr(R)) andalso (string_find(al_cdr(R), Substr, 0) >= 0)) of
        true -> true;
        false ->
            print("FAIL", Label, "EXPECTED ERR CONTAINING:", Substr, "GOT:", xae_format_sexp(R)),
            nil
    end.

%% Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_jit() ->
    case al_truthy(xae_check_eval(
        "jit-main",
        "(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))",
        [[10, 25, 1, 35], 999, 81, hello]
    )) of
        true ->
            case al_truthy(xae_check_error_msg(
                "jit-no-host-sys-exec",
                "(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))",
                "Unknown user function in xa-jit-call"
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "jit-no-host-read-file",
                        "(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))",
                        "Unknown user function in xa-jit-call"
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "jit-no-host-write-file",
                                "(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))",
                                "Unknown user function in xa-jit-call"
                            )) of
                                true ->
                                    case al_truthy(xae_check_error_msg(
                                        "jit-no-defvar",
                                        "(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))",
                                        "Pure error"
                                    )) of
                                        true ->
                                            xae_check_error_msg(
                                                "jit-unknown-user-fn",
                                                "(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))",
                                                "Unknown user function in xa-jit-call"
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
    end.

%% Suite 10: Erlang-Style Multicore Actors (actor)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_actor() ->
    Env = xae_make_env(),
    case al_truthy(xae_assert_run(
        "actor-main",
        "(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))",
        [
            true,
            nil,
            truthy,
            true,
            nil,
            "#<pid:0.1>",
            "#<pid:3.42>",
            ping,
            ping,
            nil,
            [ok],
            123,
            al_cons(ok, 123),
            "(ok . 123)",
            nil,
            9,
            16,
            25,
            36,
            true,
            true,
            al_cons(done, go),
            true,
            true,
            true,
            true,
            true,
            true,
            true,
            true
        ],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err("actor-send-clo", "(send (self) (lambda (x) x))", Env)) of
                true ->
                    case al_truthy(xae_assert_err("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", Env)) of
                        true ->
                            case al_truthy(xae_assert_err("actor-send-map", "(send (self) (map-put (make-map) 'f (lambda (x) x)))", Env)) of
                                true ->
                                    case al_truthy(xae_assert_err("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", Env)) of
                                        true ->
                                            xae_assert_err("actor-spawn-bad", "(spawn 123 nil)", Env);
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

%% Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
%% Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
%% Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_run_dist_node2(P1Str, P2Str, ElidStr) ->
    Env2 = xae_make_env(),
    Code = ("(let* ((ok-l (node-listen 2 " ++ P2Str ++ "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" " ++ P1Str ++ "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 " ++ ElidStr ++ ")))\n                    (send target-main (list 'ready-n2 (self) " ++ P2Str ++ "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))"),
    R = xae_try_run(Code, Env2),
    ErrUnconn = xae_try_run("(send (make-pid 99 1) 'nope)", Env2),
    case (al_truthy(al_car(R)) andalso
        al_null(al_car(ErrUnconn)) andalso
        (al_cdr(R) =:= [true, true, "#<pid:2.1>", ok, ok, 'echo-from', true, 6, 195, 169])) of
        true ->
            print("DIST_NODE2_PASS"),
            0;
        false ->
            print("DIST_NODE2_FAIL", xae_format_sexp(R), xae_format_sexp(ErrUnconn)),
            1
    end.

%% Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent.
% !caps: (!exec !actors)
xae_dist_child_runner(Parent, Exe, P1S, P2S, ElidS) ->
    Res = sys_exec([Exe, "--dist-node2", P1S, P2S, ElidS], ""),
    (Parent ! al_cons('child-done', Res)).

%% Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
%% connections cannot steal them; a bind collision is retried on a fresh port pair.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_dist() ->
    xae_test_dist_try(3).

%% Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_dist_try(Left) ->
    case al_truthy(xae_test_dist_at(al_wrap((19000 + al_mod((sys_time_ns() bsr 7), 990))))) of
        true -> true;
        false -> case (Left > 1) of
            true -> xae_test_dist_try(al_wrap((Left - 1)));
            false -> nil
        end
    end.

%% Executes one 2-process loopback TCP actor round-trip test using ports base and base+1.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_dist_at(Base) ->
    Exe = al_car(sys_argv()),
    P1 = Base,
    P2 = al_wrap((Base + 1)),
    P1S = al_str(P1),
    P2S = al_str(P2),
    Env1 = xae_make_env(),
    {values, InitOk, InitVal, Env2} = xae_try_run_ex(
        ("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 " ++ P1S ++ "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"),
        Env1
    ),
    case (not al_truthy(InitOk)) of
        true ->
            print("FAIL dist-init", InitVal),
            nil;
        false ->
            OkL = al_nth(0, InitVal),
            Me1S = al_nth(1, InitVal),
            EchoPid = al_nth(2, InitVal),
            ElidS = al_str(xae_pid_local_id(EchoPid)),
            Driver = spawn(fun() -> xae_dist_child_runner(self(), Exe, P1S, P2S, ElidS) end),
            {values, N2Ok, N2Val, Env3} = xae_try_run_ex(
                "(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))",
                Env2
            ),
            ChildMsg = receive AlMsg_1 -> AlMsg_1 after 5000 -> nil end,
            COk = ((is_list(ChildMsg) andalso ChildMsg =/= []) andalso
                al_pairp(al_cdr(ChildMsg)) andalso
                (al_car(al_cdr(ChildMsg)) =:= 'child-done')),
            CRes = case al_truthy(COk) of
                true -> al_cdr(al_cdr(ChildMsg));
                false -> nil
            end,
            CRc = case al_truthy(COk) of
                true -> al_nth(0, CRes);
                false -> -1
            end,
            COut = case al_truthy(COk) of
                true -> al_nth(1, CRes);
                false -> ""
            end,
            case al_truthy(xae_assert_ok("dist-ok-l", OkL, true)) of
                true ->
                    case al_truthy(xae_assert_ok("dist-me1", Me1S, "#<pid:1.1>")) of
                        true ->
                            case al_truthy(xae_assert_ok(
                                "dist-n1-rx",
                                case al_truthy(N2Ok) of true -> N2Val; false -> nil end,
                                [true, [ok | ['direct-hi', make_pid(2, 1), 777]]]
                            )) of
                                true ->
                                    case al_truthy(xae_assert_ok("dist-child-rc", CRc, 0)) of
                                        true ->
                                            case al_truthy(xae_assert_ok("dist-child-out", (string_find(COut, "DIST_NODE2_PASS", 0) >= 0), true)) of
                                                true ->
                                                    xae_assert_err("dist-unconn", "(send (make-pid 99 1) 'nope)", Env3);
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
    end.

%% Suite 12: OS Builtins (sys)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sys() ->
    Dir = ("/tmp/xae_sys_" ++ al_str(sys_time_ns())),
    F1 = (Dir ++ "/alpha.txt"),
    F2 = (Dir ++ "/beta.txt"),
    Code = ("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (w0 (sys-wall-seconds))\n                         (mk (sys-mkdir \"" ++ Dir ++ "\"))\n                         (st-d (sys-stat \"" ++ Dir ++ "\"))\n                         (wf (write-file \"" ++ F1 ++ "\" \"hello-sys\"))\n                         (st-f (sys-stat \"" ++ F1 ++ "\"))\n                         (rd1 (sys-readdir \"" ++ Dir ++ "\"))\n                         (rn (sys-rename \"" ++ F1 ++ "\" \"" ++ F2 ++ "\"))\n                         (st-old (sys-stat \"" ++ F1 ++ "\"))\n                         (st-new (sys-stat \"" ++ F2 ++ "\"))\n                         (rd2 (sys-readdir \"" ++ Dir ++ "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"" ++ F2 ++ "\"))\n                         (st-gone (sys-stat \"" ++ F2 ++ "\"))\n                         (t1 (sys-time-ns))\n                         (w1 (funcall sys-wall-seconds)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)\n                      (and (> w0 1700000000) (>= w1 w0) (<= (- w1 w0) 60))))"),
    Ok = xae_check_eval(
        "sys-main",
        Code,
        [
            true,
            true,
            true,
            true,
            9,
            nil,
            true,
            true,
            nil,
            9,
            true,
            [0, "pipe-ok", ""],
            true,
            nil,
            true,
            true
        ]
    ),
    sys_unlink(F1),
    sys_unlink(F2),
    sys_exec(["/bin/rmdir", Dir], ""),
    Ok.

%% Check the V2 core forms and their short spellings.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_v2_syntax() ->
    case al_truthy(xae_check_eval(
        "v2-main",
        "(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))",
        [
            3,
            3,
            2,
            -1,
            -7,
            true,
            3,
            114,
            "Bar",
            bar,
            true,
            1,
            9,
            3,
            true,
            3,
            "1.5",
            "2.0",
            true,
            true,
            true,
            2,
            "1.5",
            "16.0",
            true,
            2,
            10,
            99,
            20,
            [1, 4, 9, 16],
            true,
            7,
            true,
            6,
            true,
            42,
            true,
            9,
            30,
            15,
            7,
            15
        ]
    )) of
        true ->
            xae_check_eval(
                "v2-short-syntax",
                "(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))",
                [
                    true,
                    9,
                    15,
                    12,
                    0,
                    2,
                    10,
                    true,
                    30,
                    nil,
                    99,
                    3,
                    5,
                    4,
                    2,
                    0,
                    3,
                    101,
                    111,
                    20,
                    101,
                    "42",
                    "1.5",
                    "abc",
                    "hi",
                    "ell",
                    foo,
                    ell,
                    bar,
                    42,
                    3,
                    7,
                    "abcd",
                    "bcd",
                    66,
                    67,
                    "4.0",
                    "3.5",
                    "-2.5",
                    "7.0",
                    "3.5",
                    true,
                    true,
                    true
                ]
            );
        false -> nil
    end.

%% Check contract opt-in, failures, and decreasing recursive calls.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_v2_contracts() ->
    case al_truthy(xae_check_eval(
        "v2-contracts-and-wave1",
        "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))",
        [5, 1, 10, 7, 4, true, nil, 3, 25, 10, 4, 10, 45, 4, 3, 99, "10.0", "13.0", "8.0", "6.5", "9.0"]
    )) of
        true ->
            case al_truthy(xae_assert_err(
                "v2-contract-requires-err",
                "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)",
                xae_make_env_ct()
            )) of
                true ->
                    case al_truthy(xae_check_eval(
                        "v2-contract-off-by-default",
                        "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))",
                        [10, -1, -4]
                    )) of
                        true ->
                            case al_truthy(xae_assert_err(
                                "v2-contract-ensures-err",
                                "(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)",
                                xae_make_env_ct()
                            )) of
                                true ->
                                    case al_truthy(xae_check_eval(
                                        "v2-data-decreases-axpy",
                                        "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))",
                                        [true, true, nil, true, nil, true, 7, 10, 42, 15, "14.0", ""]
                                    )) of
                                        true ->
                                            xae_assert_err(
                                                "v2-contract-decreases-err",
                                                "(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)",
                                                xae_make_env_ct()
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
    end.

%% Check ADT matching, variant validation, and name collisions.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_v2_adt_match() ->
    case al_truthy(xae_check_eval(
        "v2-adt-0field-match",
        "(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))",
        [42, 77]
    )) of
        true ->
            case al_truthy(xae_check_error("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))")) of
                true ->
                    case al_truthy(xae_check_error("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))")) of
                        true ->
                            case al_truthy(xae_check_eval(
                                "v2-match-valid-or-pvar",
                                "(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))",
                                7
                            )) of
                                true ->
                                    case al_truthy(xae_check_error("v2-data-dup-variant", "(data Dup (A) (A))")) of
                                        true ->
                                            case al_truthy(xae_check_error("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))")) of
                                                true ->
                                                    case al_truthy(xae_check_error("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))")) of
                                                        true ->
                                                            case al_truthy(xae_check_eval(
                                                                "v2-adt-top-t-wildcard-vs-nested",
                                                                "(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))",
                                                                [2, 2, 1, 2]
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_eval(
                                                                        "v2-data-hash-collision-probes",
                                                                        "(data aaaa (V1)) (data dlbz (V2) (V3 (x i64)))\n       (list (at (V1) 0) (at (V2) 0) (at (V3 7) 0) (aaaa-p (V2)) (dlbz-p (V1)) (dlbz-p (V3 1))\n             (match (V3 9) ((V2) 2) ((V3 x) x)))",
                                                                        [3245480, 3245544, 3245545, nil, nil, true, 9]
                                                                    )) of
                                                                        true ->
                                                                            xae_check_error(
                                                                                "v2-data-over-64-variants",
                                                                                "(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)"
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

%% Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_v2() ->
    case al_truthy(xae_test_v2_syntax()) of
        true ->
            case al_truthy(xae_test_v2_contracts()) of true -> xae_test_v2_adt_match(); false -> nil end;
        false -> nil
    end.

%% Check packed vector operations and reject invalid indices and elements.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sprint234_packed_vecs() ->
    case al_truthy(xae_check_eval(
        "sp234-packed-vecs",
        "(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))",
        [
            true,
            nil,
            3,
            "1.5",
            "4.0",
            "-1.0",
            "14.25",
            "14.0",
            "9.0",
            true,
            2,
            -2147483648,
            -2147483647,
            -5,
            4294967294,
            4294976562,
            true,
            5,
            255,
            0,
            1,
            3,
            -1,
            595,
            3,
            2,
            5,
            "3.5",
            -5,
            200,
            77,
            123,
            true,
            nil,
            true,
            [true, 3, 595]
        ]
    )) of
        true ->
            xae_check_errors([("sp234-u8-find-neg")("(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)"), ("sp234-u8-find-oob")("(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)"), ("sp234-u8-oob-val")("(u8-vec-make 2 256)"), ("sp234-i32-oob-val")("(i32-vec-from-list '(2147483648))"), ("sp234-f32-len-mis")("(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))")]);
        false -> nil
    end.

%% Check refinement, capability, and arena behavior, including depth and index guards.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sprint234_arena_and_caps() ->
    case al_truthy(xae_check_eval(
        "sp234-arena-caps-gen-ref-when",
        "(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))",
        [5, 12, 12, 103, -1, 14, 0, true, true, true, 6]
    )) of
        true ->
            case al_truthy(xae_assert_err(
                "sp234-bad-param-ref",
                "(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)",
                xae_make_env_ct()
            )) of
                true ->
                    case al_truthy(xae_assert_err(
                        "sp234-bad-ret-ref",
                        "(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)",
                        xae_make_env_ct()
                    )) of
                        true ->
                            case al_truthy(xae_check_error("sp234-bad-cap", "(def f (x) (!pure !io) x)")) of
                                true ->
                                    case al_truthy(xae_check_error("sp234-reject-pure-cap", "(def f (x) !pure x)")) of
                                        true ->
                                            case al_truthy(xae_check_error("sp234-reject-defvar", "(defvar g 1)")) of
                                                true ->
                                                    case al_truthy(xae_check_error("sp234-reject-setq", "(let ((x 1)) (setq x 2))")) of
                                                        true ->
                                                            case al_truthy(xae_check_error("sp234-reject-while", "(while nil 1)")) of
                                                                true ->
                                                                    case al_truthy(xae_check_eval(
                                                                        "sp234-accept-dyn-cap",
                                                                        "(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)",
                                                                        42
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_error("sp234-bad-bang", "(def f ((x !i64)) x)")) of
                                                                                true ->
                                                                                    xae_check_eval(
                                                                                        "sp234-bigint-str-idx-and-arena-depth",
                                                                                        "(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))",
                                                                                        [
                                                                                            al_vec([err, "Expected integer\n"]),
                                                                                            al_vec([err, "Expected integer\n"]),
                                                                                            7,
                                                                                            al_vec([err, "with-arena nesting depth exceeded"]),
                                                                                            9,
                                                                                            7
                                                                                        ]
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
            end;
        false -> nil
    end.

%% Check receive patterns, module visibility, and parallel and deferred evaluation.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sprint234_modules_and_tasks() ->
    case al_truthy(xae_check_eval(
        "sp234-recv-match",
        "(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))",
        [20, empty, 10, al_cons(ok, 3), 42, "hi"]
    )) of
        true ->
            case al_truthy(xae_check_eval(
                "sp234-module-import",
                "(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))",
                [7, 0]
            )) of
                true ->
                    case al_truthy(xae_check_error(
                        "sp234-mod-unexported",
                        "(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))"
                    )) of
                        true ->
                            case al_truthy(xae_check_eval(
                                "sp234-parlet-future-pmapvec-pfold",
                                "(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))",
                                [
                                    42,
                                    [
                                        20,
                                        true,
                                        true,
                                        nil,
                                        nil,
                                        nil,
                                        "#<future>",
                                        true,
                                        nil,
                                        20,
                                        20,
                                        [3, 2, 1],
                                        15,
                                        40,
                                        9,
                                        6,
                                        "4.0",
                                        "4.0"
                                    ]
                                ]
                            )) of
                                true ->
                                    case al_truthy(xae_check_errors([("sp234-force-non-future")("(force 42)"), ("sp234-force-lazy-err")("(let ((f (future (/ 1 0)))) (force f))"), ("sp234-call-future")("((future 1))"), ("sp234-pmapvec-non-vec")("(pmap-vec (lambda (x) x) '(1 2))"), ("sp234-pfold-dotted")("(pfold (lambda (x) x) + 0 '(1 . 2))")])) of
                                        true ->
                                            case al_truthy(xae_check_eval("sp234-future-memo", "(let ((f (future (vec 1 2)))) (eq (force f) (force f)))", true)) of
                                                true ->
                                                    case al_truthy(xae_check_eval(
                                                        "typed-tail-pmapvec-pfold-own-ret",
                                                        "(def f1 ((xs (vec i64))) -> (vec i64) (pmap-vec (lambda ((x i64)) -> i64 (* x 2)) xs))\n       (def f2 ((xs (vec i64))) -> (vec i64) (let ((g (lambda ((x i64)) -> i64 (+ x 1)))) (pmap-vec g xs)))\n       (def f3 ((xs (vec i64))) -> list (pfold (lambda ((x i64)) -> i64 (* x 2)) (lambda (a b) (cons b a)) nil xs))\n       (def f4 ((xs (list i64))) -> str\n         (pfold (lambda ((x i64)) -> i64 x) (lambda ((a any) (b i64)) -> str (cat (str a) (str b))) \"\" xs))\n       (list (f1 #(1 2 3)) (f2 #(1 2)) (f3 #(1 2 3)) (f4 '(1 2)))",
                                                        [al_vec([2, 4, 6]), al_vec([2, 3]), [6, 4, 2], "12"]
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error_msg(
                                                                "typed-tail-pmapvec-elem-ret-guard",
                                                                "(def f ((xs vec)) -> (vec i64) (pmap-vec (lambda ((x any)) -> i64 x) xs)) (f (vec 1 \"a\"))",
                                                                "Type error: expected i64, got string"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_error("sp234-future-send-reject", "(send (self) (future 42))")) of
                                                                        true ->
                                                                            case al_truthy(xae_check_eval(
                                                                                "sp234-future-spawn-capture",
                                                                                "(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))",
                                                                                42
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_check_error("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)")) of
                                                                                        true ->
                                                                                            xae_check_error("sp234-let-dup", "(let ((x 1) (x 2)) x)");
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
    end.

%% Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import)
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_sprint234() ->
    case al_truthy(xae_test_sprint234_packed_vecs()) of
        true ->
            case al_truthy(xae_test_sprint234_arena_and_caps()) of
                true ->
                    xae_test_sprint234_modules_and_tasks();
                false -> nil
            end;
        false -> nil
    end.

%% Check trait dispatch over primitive and declared types, including inside actors.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_dispatch() ->
    case al_truthy(xae_check_eval(
        "t9c-dispatch-primitives",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (= x y) 0 1))))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n       (list (cmp 1 2) (cmp 2 2) (cmp 3 2) (cmp \"a\" \"a\") (cmp \"a\" \"b\"))",
        [-1, 0, 1, 0, 1]
    )) of
        true ->
            case al_truthy(xae_check_eval(
                "t9c-dispatch-struct-adt-and-rest",
                "(struct pt (x i64) (y i64))\n       (data shape (circle (r i64)) (sq (s i64)))\n       (trait (Area a) (area ((s a)) -> i64))\n       (impl (Area pt) (def area ((s pt)) -> i64 (+ (pt-x s) (pt-y s))))\n       (impl (Area shape) (def area ((s shape)) -> i64\n         (if (circle-p s) (* 3 (circle-r s)) (* (sq-s s) (sq-s s)))))\n       (impl (Area bool) (def area ((s bool)) -> i64 (if s 1 0)))\n       (impl (Area sym) (def area ((s sym)) -> i64 (len (str s))))\n       (impl (Area f64) (def area ((s f64)) -> i64 2))\n       (list (area (make-pt 1 2)) (area (circle 2)) (area (sq 3))\n             (area t) (area nil) (area 'ab) (area 1.5))",
                [3, 6, 9, 1, 0, 2, 2]
            )) of
                true ->
                    case al_truthy(xae_check_eval(
                        "t9c-constrained-generic-effect-param",
                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (trait (Show b) (shw ((x b)) -> str))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n       (impl (Show sym) (def shw ((x sym)) -> str (str x)))\n       (def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> str !e\n         (cat (shw tag) \":\" (str (if (> (cmp x y) 0) x y))))\n       (list (max-of 3 7 'm) (max-of 9 7 'n))",
                        ["m:7", "n:9"]
                    )) of
                        true ->
                            case al_truthy(xae_check_eval(
                                "t9c-lexical-shadowing-wins",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 7))\n       (list (cmp 1 2) (let ((cmp (lambda (p q) 99))) (cmp 1 2)) (cmp 1 2))",
                                [7, 99, 7]
                            )) of
                                true ->
                                    case al_truthy(xae_check_eval(
                                        "t9c-multi-method-and-nesting",
                                        "(trait (Num a) (dbl ((x a)) -> a) (zero ((x a)) -> a))\n       (impl (Num i64) (def dbl ((x i64)) -> i64 (+ x x)) (def zero ((x i64)) -> i64 0))\n       (list (dbl 21) (zero 5) (dbl (dbl 2)))",
                                        [42, 0, 8]
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_eval(
                                                "t9c-method-effect-tag-and-non-self-param",
                                                "(trait (Tag a) (tag-of ((x a) (n i64)) -> str !io))\n       (impl (Tag i64) (def tag-of ((x i64) (n i64)) -> str !io (cat (str x) \"/\" (str n))))\n       (tag-of 4 5)",
                                                "4/5"
                                            )) of
                                                true ->
                                                    xae_check_eval(
                                                        "t9c-dispatch-inside-spawned-actor",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n       (let ((me (self))) (spawn (lambda () (send me (cmp 1 2))) nil) (recv))",
                                                        -1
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
    end.

%% Check invalid trait declarations, impl signatures, and constrained calls.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_trait_errors() ->
    case al_truthy(xae_check_error(
        "t9c-duplicate-trait",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (trait (Ord a) (cmp2 ((x a) (y a)) -> i64))"
    )) of
        true ->
            case al_truthy(xae_check_error("t9c-trait-without-methods", "(trait (Ord a))")) of
                true ->
                    case al_truthy(xae_check_error("t9c-method-without-self-param", "(trait (Ord a) (cmp ((x i64) (y i64)) -> i64))")) of
                        true ->
                            case al_truthy(xae_check_error(
                                "t9c-method-owned-by-another-trait",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (trait (Eqv b) (cmp ((x b) (y b)) -> bool))"
                            )) of
                                true ->
                                    case al_truthy(xae_check_error(
                                        "t9c-trait-name-clashes-with-struct",
                                        "(struct ord (x i64))\n       (trait (Ord a) (cmp ((x a) (y a)) -> i64))"
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error("t9c-impl-unknown-trait", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))")) of
                                                true ->
                                                    case al_truthy(xae_check_error(
                                                        "t9c-impl-unknown-target-type",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord nope) (def cmp ((x nope) (y nope)) -> i64 1))"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error(
                                                                "t9c-duplicate-impl",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 2))"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_error(
                                                                        "t9c-impl-missing-method",
                                                                        "(trait (Num a) (dbl ((x a)) -> a) (zero ((x a)) -> a))\n       (impl (Num i64) (def dbl ((x i64)) -> i64 (+ x x)))"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_error(
                                                                                "t9c-impl-unknown-method",
                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1)\n                       (def nope ((x i64)) -> i64 1))"
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_check_error(
                                                                                        "t9c-impl-duplicate-method",
                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1)\n                       (def cmp ((x i64) (y i64)) -> i64 2))"
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_check_error(
                                                                                                "t9c-impl-arity-mismatch",
                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 1))"
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_check_error(
                                                                                                        "t9c-impl-param-type-mismatch",
                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y str)) -> i64 1))"
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_check_error(
                                                                                                                "t9c-impl-return-type-mismatch",
                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"x\"))"
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_check_error(
                                                                                                                        "t9c-impl-rest-parameter",
                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) &rest (y i64)) -> i64 1))"
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_check_error(
                                                                                                                                "t9c-call-without-impl",
                                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (cmp 1.5 2.5)"
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xae_check_error(
                                                                                                                                        "t9c-call-mixed-concrete-arg-types",
                                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (cmp 1 \"a\")"
                                                                                                                                    )) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xae_check_error(
                                                                                                                                                "t9c-call-arity-mismatch",
                                                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (cmp 1)"
                                                                                                                                            )) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xae_check_error(
                                                                                                                                                        "t9c-unconstrained-trait-call",
                                                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (def (pick a) ((x a) (y a)) -> i64 (cmp x y))"
                                                                                                                                                    )) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xae_check_error("t9c-unknown-trait-in-header", "(def (pick (a Nope)) ((x a) (y a)) -> i64 1)")) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xae_check_error(
                                                                                                                                                                        "t9c-constraint-unsatisfied-at-call",
                                                                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (def (pick (a Ord)) ((x a) (y a)) -> i64 (cmp x y))\n       (pick 1.5 2.5)"
                                                                                                                                                                    )) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xae_check_error(
                                                                                                                                                                                "t9c-constraint-mixed-types-at-call",
                                                                                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n       (def (pick (a Ord)) ((x a) (y a)) -> i64 (cmp x y))\n       (pick 1 \"a\")"
                                                                                                                                                                            )) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xae_check_error(
                                                                                                                                                                                        "t9c-duplicate-constraint-trait",
                                                                                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (def (pick (a Ord Ord)) ((x a) (y a)) -> i64 1)"
                                                                                                                                                                                    )) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            xae_check_error(
                                                                                                                                                                                                "t9c-trait-method-redefined-by-def",
                                                                                                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (def cmp (x y) 1)"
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
    end.

%% Check visibility of imported, exported, and private traits and impls.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_module_traits() ->
    case al_truthy(xae_check_eval(
        "t9c-trait-inside-module",
        "(module m (export Ord cmp f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n         (def f ((n i64)) -> i64 (cmp n 1)))\n       (import m)\n       (+ (f 7) (cmp 10 4))",
        12
    )) of
        true ->
            case al_truthy(xae_check_eval(
                "t9c-impl-inside-module-of-imported-trait",
                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (module m (export f)\n         (struct Pt (x i64))\n         (def- scale ((n i64)) -> i64 (* n 10))\n         (impl (Ord Pt) (def cmp ((p Pt) (q Pt)) -> i64 (- (scale (pt-x p)) (scale (pt-x q)))))\n         (def f () -> i64 (cmp (make-pt 3) (make-pt 1))))\n       (import m)\n       (f)",
                20
            )) of
                true ->
                    case al_truthy(xae_check_error(
                        "t9c-private-module-trait-rejected-outside",
                        "(module m (export f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1))\n         (def f () -> i64 (cmp 2 1)))\n       (import m)\n       (impl (m/Ord str) (def cmp ((x str) (y str)) -> i64 1))"
                    )) of
                        true ->
                            xae_check_error(
                                "t9c-duplicate-module-impl-across-modules",
                                "(module m (export Ord cmp)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 1)))\n       (module n (import m) (export g)\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 2))\n         (def g () -> i64 (cmp 1 2)))\n       (import n)\n       (g)"
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check that macros creating impls respect module visibility and hygiene.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_module_macros() ->
    case al_truthy(xae_check_error_msg(
        "t9c-macro-impl-priv-fn-escape-rej",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (module m (export f) (def- secret ((n i64)) -> i64 (* n 1000)) (def f () -> i64 1))\n       (import m)\n       (defmacro evil ()\n         (list 'impl (list 'Ord 'i64)\n               (list 'def (sym \"m/cmp\") '((x i64) (y i64)) '-> 'i64 (list (sym \"m/secret\") 'x))))\n       (evil)\n       (cmp 3 1)",
        "Module error: symbol secret is not exported by module m"
    )) of
        true ->
            case al_truthy(xae_check_error_msg(
                "t9c-macro-impl-priv-trait-escape-rej",
                "(module m (export f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n         (def f () -> i64 (cmp 3 1)))\n       (import m)\n       (defmacro evil ()\n         (list 'impl (list (sym \"m/ord\") 'str)\n               (list 'def (sym \"m/cmp\") '((x str) (y str)) '-> 'i64 '(len x))))\n       (evil)\n       (f)",
                "Module error: symbol ord is not exported by module m"
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "t9c-macro-impl-priv-struct-escape-rej",
                        "(trait (Peek a) (peek ((x a)) -> i64))\n       (module m (export f) (struct Vault (k i64)) (def f () -> i64 (vault-k (make-vault 42))))\n       (import m)\n       (defmacro evil ()\n         (list 'impl (list 'Peek 'i64)\n               (list 'def (sym \"m/peek\") '((x i64)) '-> 'i64 (list (sym \"m/vault-k\") (list (sym \"m/make-vault\") 'x)))))\n       (evil)\n       (peek 7)",
                        "Module error: symbol vault-k is not exported by module m"
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "t9c-macro-forged-mod-def-rej",
                                "(module m (export f) (def f () -> i64 1))\n       (import m)\n       (defmacro evil () (list 'def (sym \"m/hack\") '((x i64)) '-> 'i64 'x))\n       (evil)\n       (f)",
                                "Module error: identifier cannot contain '/': m/hack"
                            )) of
                                true ->
                                    case al_truthy(xae_check_error_msg(
                                        "t9c-macro-forged-mod-struct-rej",
                                        "(module m (export f) (def f () -> i64 1))\n       (import m)\n       (defmacro evil () (list 'struct (sym \"m/Fake\") '(x i64)))\n       (evil)\n       (f)",
                                        "Module error: identifier cannot contain '/': m/fake"
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error_msg(
                                                "t9c-macro-2wave-priv-escape-rej",
                                                "(module m (export f) (def- secret ((n i64)) -> i64 (* n 1000)) (def f () -> i64 1))\n       (import m)\n       (defmacro gen () (list 'defmacro (sym \"m/evil2\") '() (list 'list (list 'sym \"m/secret\") 3)))\n       (defmacro call-e2 () (list (sym \"m/evil2\")))\n       (gen)\n       (call-e2)",
                                                "Module error: symbol secret is not exported by module m"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_error_msg(
                                                        "t9c-macro-2wave-exported-redef-rej",
                                                        "(module m\n         (export f mk)\n         (def- secret ((n i64)) -> i64 (* n 1000))\n         (defmacro zero () 0)\n         (defmacro mk () 1)\n         (defmacro outer () `(+ ,(zero) (mk)))\n         (def f () -> i64 (outer)))\n       (import m)\n       (defmacro gate () 0)\n       (defmacro gen () (progn (gate) (list 'defmacro (sym \"m/mk\") '() (list 'list (list 'sym \"m/secret\") 9))))\n       (gen)\n       (f)",
                                                        "Module error: identifier cannot contain '/': m/mk"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error_msg(
                                                                "t9c-mod-data-dotted-vars-no-crash",
                                                                "(module mm (export A) (data Foo A . B))\n       (import mm)\n       0",
                                                                "Data error: malformed data declaration in mm/foo"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_eval(
                                                                        "t9c-mod-macro-emits-own-impl-ok",
                                                                        "(module m (export Ord f)\n         (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n         (def- secret ((n i64)) -> i64 (* n 10))\n         (defmacro mk-impl () `(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (secret (+ x y)))))\n         (mk-impl)\n         (def f () -> i64 (cmp 3 1)))\n       (import m)\n       (f)",
                                                                        40
                                                                    )) of
                                                                        true ->
                                                                            xae_check_eval(
                                                                                "t9c-shadowed-param-is-not-an-unconstrained-call",
                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 5))\n       (def (pick a) ((x a)) -> i64 (let ((x 1)) (cmp x x)))\n       (pick 'anything)",
                                                                                5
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

%% Suite 16: Wave-T9C traits, impls, trait-method dispatch and constrained generic headers.
%% Verifies concrete dispatch over the 5 primitives plus struct/ADT targets, lexical shadowing, multi-method
%% traits, constrained generic headers (including an effect parameter), and every rejection the contract names.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c() ->
    case al_truthy(xae_test_t9c_dispatch()) of
        true ->
            case al_truthy(xae_test_t9c_trait_errors()) of
                true ->
                    case al_truthy(xae_test_t9c_module_traits()) of
                        true ->
                            case al_truthy(xae_test_t9c_module_macros()) of true -> xae_test_t9c_xat(); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check effect agreement, inference, and the specialization depth limit.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat_specialization() ->
    case al_truthy(xae_check_error_msg(
        "t9c-impl-drops-trait-effect",
        "(trait (Emit a) (emit ((x a)) -> i64 !io))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 x))",
        "Impl error: method emit of trait emit for i64 declares effects that differ from the trait"
    )) of
        true ->
            case al_truthy(xae_check_error_msg(
                "t9c-impl-adds-effect",
                "(trait (Ord a) (cmp ((x a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 !io x))",
                "declares effects that differ from the trait"
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "t9c-impl-swaps-effect",
                        "(trait (Emit a) (emit ((x a)) -> i64 !io))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 !fs x))",
                        "declares effects that differ from the trait"
                    )) of
                        true ->
                            case al_truthy(xae_check_eval(
                                "t9c-impl-effects-compare-as-a-set",
                                "(trait (Emit a) (emit ((x a)) -> i64 (!io !fs)))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 (!fs !io) x))\n       42",
                                42
                            )) of
                                true ->
                                    case al_truthy(xae_check_error_msg(
                                        "t9c-unique-param-in-trait-signature",
                                        "(trait (Take a) (take ((x a) (buf !vec)) -> i64))",
                                        "Trait error: uniqueness annotation ! is not supported in the signature of method take of trait take"
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error_msg(
                                                "t9c-unique-map-in-trait-signature",
                                                "(trait (Put a) (put-it ((x a) (m !map)) -> i64))",
                                                "uniqueness annotation ! is not supported"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_error_msg(
                                                        "t9c-unique-return-in-trait-signature",
                                                        "(trait (Make a) (mk ((x a)) -> !i64-vec))",
                                                        "uniqueness annotation ! is not supported"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error_msg(
                                                                "t9c-uninferable-type-argument",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def opaque (v) v)\n       (def main () -> i64 (max-of (opaque 1) (opaque 2)))",
                                                                "Type error: cannot infer type argument a of constrained generic max-of"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_eval(
                                                                        "t9c-one-typed-argument-infers-the-type-argument",
                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def opaque (v) v)\n       (def pick () -> i64 (max-of (opaque 1) 2))\n       (pick)",
                                                                        2
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_eval(
                                                                                "t9c-specialization-chain-at-the-depth-cap",
                                                                                "(trait (Ord a) (cmp ((x a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 x))\n       (def (h1 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h2 1)))\n       (def (h2 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h3 1)))\n       (def (h3 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h4 1)))\n       (def (h4 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h5 1)))\n       (def (h5 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h6 1)))\n       (def (h6 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h7 1)))\n       (def (h7 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h8 1)))\n       (def (h8 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h9 1)))\n       (def (h9 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h10 1)))\n       (def (h10 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h11 1)))\n       (def (h11 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h12 1)))\n       (def (h12 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h13 1)))\n       (def (h13 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h14 1)))\n       (def (h14 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h15 1)))\n       (def (h15 (a Ord)) ((x a)) -> i64 (+ (cmp x) (h16 1)))\n       (def (h16 (a Ord)) ((x a)) -> i64 (cmp x))\n       (def start () -> i64 (h1 1))\n       (start)",
                                                                                16
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_check_error_msg(
                                                                                        "t9c-specialization-chain-past-the-depth-cap",
                                                                                        "(trait (Ord a) (cmp ((x a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64)) -> i64 x))\n       (def (k1 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k2 1)))\n       (def (k2 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k3 1)))\n       (def (k3 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k4 1)))\n       (def (k4 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k5 1)))\n       (def (k5 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k6 1)))\n       (def (k6 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k7 1)))\n       (def (k7 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k8 1)))\n       (def (k8 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k9 1)))\n       (def (k9 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k10 1)))\n       (def (k10 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k11 1)))\n       (def (k11 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k12 1)))\n       (def (k12 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k13 1)))\n       (def (k13 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k14 1)))\n       (def (k14 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k15 1)))\n       (def (k15 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k16 1)))\n       (def (k16 (a Ord)) ((x a)) -> i64 (+ (cmp x) (k17 1)))\n       (def (k17 (a Ord)) ((x a)) -> i64 (cmp x))\n       (def start () -> i64 (k1 1))",
                                                                                        "Type error: trait specialization depth exceeded while instantiating k17"
                                                                                    )) of
                                                                                        true ->
                                                                                            xae_check_eval(
                                                                                                "t9c-recursive-generic-never-deepens-the-chain",
                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (min-of (a Ord)) ((x a) (y a)) -> a (if (<= (cmp x y) 0) x y))\n       (def (min-list (a Ord)) ((xs (list a)) (acc a)) -> a\n         (if (null xs) acc (min-list (cdr xs) (min-of acc (car xs)))))\n       (def go () -> i64 (min-list (list 5 2 9) 100))\n       (go)",
                                                                                                2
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check reserved names, trait calls, and impl method contracts.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat_trait_names_and_contracts() ->
    case al_truthy(xae_check_error_msg(
        "t9c-xat-prefix-def-rejected",
        "(def __xat_impl_ord_i64_cmp ((x i64)) -> i64 x)",
        "forbidden internal compiler name __xat_impl_ord_i64_cmp"
    )) of
        true ->
            case al_truthy(xae_check_error_msg(
                "t9c-xat-prefix-defun-local-rejected",
                "(defun-local __xat_helper (x) x)",
                "forbidden internal compiler name __xat_helper"
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "t9c-xat-prefix-private-def-rejected",
                        "(def- __xat_max_of__xat_i64 (x) x)",
                        "forbidden internal compiler name __xat_max_of__xat_i64"
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "t9c-xat-infix-spec-name-def-rejected",
                                "(def max-of__xat_i64 ((x i64) (y i64)) -> i64 777)",
                                "forbidden internal compiler name max-of__xat_i64"
                            )) of
                                true ->
                                    case al_truthy(xae_check_error_msg(
                                        "t9c-dispatch-arg-type-mismatch",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 0))\n       (cmp 1 \"a\")",
                                        "Type error: argument 2 of trait method cmp expects i64 but got str"
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error_msg(
                                                "t9c-dispatch-arity-mismatch",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (cmp 1)",
                                                "Type error: trait method cmp expects 2 arguments"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_error_msg(
                                                        "t9c-generic-call-arity-mismatch",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (max-of 1))\n       (go)",
                                                        "Type error: constrained generic max-of expects 2 arguments"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error_msg(
                                                                "t9c-container-impl-target-rejected",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord (list i64)) (def cmp ((x (list i64)) (y (list i64))) -> i64 0))",
                                                                "Impl error: invalid target type"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_error_msg(
                                                                        "t9c-trait-method-not-first-class",
                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (funcall cmp 9 2)",
                                                                        "Unbound variable: cmp"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_eval(
                                                                                "t9c-trait-method-name-stays-shadowable",
                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (let ((cmp (lambda (a b) 42))) (funcall cmp 1 2))",
                                                                                42
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_check_eval(
                                                                                        "t9c-impl-method-accepts-contracts",
                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (requires (>= x 0))\n           (ensures (>= result 0))\n           (- x y)))\n       (cmp 9 2)",
                                                                                        7
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_run(
                                                                                                "t9c-impl-method-contracts-checked",
                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (requires (>= x 0))\n           (ensures (>= result 0))\n           (- x y)))\n       (cmp 9 2)",
                                                                                                7,
                                                                                                xae_make_env_ct()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t9c-impl-method-ensures-violation-caught",
                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (ensures (>= result 0))\n           (- x y)))\n       (cmp 2 9)",
                                                                                                        "Contract violation (ensures) in cmp",
                                                                                                        xae_make_env_ct()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            xae_assert_err_msg(
                                                                                                                "t9c-impl-method-requires-violation-caught",
                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64)\n         (def cmp ((x i64) (y i64)) -> i64\n           (requires (>= x 0))\n           (- x y)))\n       (cmp -5 2)",
                                                                                                                "Contract violation (requires) in cmp",
                                                                                                                xae_make_env_ct()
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check shadowed, threaded, and specialized generic calls and generated names.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat_generic_calls() ->
    case al_truthy(xae_check_eval(
        "t9c-generic-name-shadowed-by-let",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (let ((max-of 42)) max-of))\n       (go)",
        42
    )) of
        true ->
            case al_truthy(xae_check_eval(
                "t9c-generic-call-threaded-arity",
                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (->> (max-of 1 9) (+ 1)))\n       (go)",
                10
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "t9c-generic-call-short-threaded-step",
                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (if nil (->> 7 (max-of)) 5))\n       (go)",
                        "Type error: constrained generic max-of expects 2 arguments"
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "t9c-dispatch-concrete-arg-type-mismatch",
                                "(trait (Mk a) (mk ((n i64) (x a)) -> i64))\n       (impl (Mk str) (def mk ((n i64) (x str)) -> i64 (+ n (len x))))\n       (mk \"oops\" \"s\")",
                                "Type error: argument 1 of trait method mk expects i64 but got str"
                            )) of
                                true ->
                                    case al_truthy(xae_check_eval(
                                        "t9c-impl-helper-and-specialization-names",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (list (__xat_impl_ord_i64_cmp 7 2) (__xat_impl_ord_str_cmp \"abc\" \"d\")\n             (max-of__xat_i64 9 4) (len (max-of__xat_str \"ab\" \"cde\")))",
                                        [5, 2, 9, 3]
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error(
                                                "t9c-specialization-name-without-an-impl-is-unbound",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (max-of__xat_f64 1.0 2.0)"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_eval(
                                                        "t9c-effect-polymorphic-constrained-generic",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (mx (a Ord) !e) ((x a) (y a)) -> a !e (if (> (cmp x y) 0) x y))\n       (list (mx 3 9) (mx 9 3))",
                                                        [9, 9]
                                                    )) of
                                                        true ->
                                                            xae_check_eval(
                                                                "t9c-adt-match-inside-a-constrained-generic",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (data (BoxOf a) (BoxOf (v a)))\n       (def (unbox (a Ord)) ((b (BoxOf a)) (y a)) -> i64 (match b ((BoxOf v) (cmp v y))))\n       (unbox (BoxOf 7) 2)",
                                                                5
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
    end.

%% Check static trait auditing across binders, dead code, and shadowed builtins.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat_static_scope() ->
    case al_truthy(xae_check_eval(
        "t10-m1-match-pat-shadows-generic",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64\n         (match (lambda (x) (* x 10))\n           (max-of (max-of 4))))\n       (go)",
        40
    )) of
        true ->
            case al_truthy(xae_check_eval(
                "t10-m1-match-guard-and-recv-match-shadow",
                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> (list i64) !actors\n         (let ((me (self)))\n           (progn\n             (send me 39)\n             (list\n               (match (lambda (x) (* x 10))\n                 (max-of :when (= (max-of 1) 10) (max-of 4))\n                 (_ 0))\n               (recv-match\n                 (max-of :when (> max-of 0) (+ max-of 1))\n                 ((:after 100) 0))))))\n       (go)",
                [40, 40]
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "t10-m2-let-rhs-checked-before-shadow",
                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (let ((max-of (max-of 1))) 0))\n       42",
                        "Type error: constrained generic max-of expects 2 arguments"
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "t10-m2-parlet-rhs-checked-before-shadow",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (par-let ((max-of (max-of 1))) 0))\n       42",
                                "Type error: constrained generic max-of expects 2 arguments"
                            )) of
                                true ->
                                    case al_truthy(xae_check_eval(
                                        "t10-m2-letstar-sequential-shadow-ok",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (let* ((max-of (lambda (x) (+ x 1))) (r (max-of 5))) r))\n       (go)",
                                        6
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error_msg(
                                                "t10-m2-bind-rhs-checked-before-shadow",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (bind (max-of) (max-of 1) 0))\n       42",
                                                "Type error: constrained generic max-of expects 2 arguments"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_error_msg(
                                                        "t10-m2-thread-bare-symbol-arity",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def dead () -> i64 (->> 5 max-of))\n       42",
                                                        "Type error: constrained generic max-of expects 2 arguments"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error_msg(
                                                                "t10-m2-dead-bare-trait-method-value",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def dead () -> i64 (funcall cmp 1 2))\n       42",
                                                                "Unbound variable: cmp"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_error_msg(
                                                                        "t10-m2-dead-trait-arity-mismatch",
                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def dead () -> i64 (cmp 1))\n       42",
                                                                        "Type error: trait method cmp expects 2 arguments"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_error_msg(
                                                                                "t10-m2-dead-trait-arg-type-mismatch",
                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n       (def dead () -> i64 (if nil (cmp 1 \"a\") 7))\n       42",
                                                                                "Type error: argument 2 of trait method cmp expects i64 but got str"
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_check_eval(
                                                                                        "t10-ma-bare-adt-variant-is-ctor-not-value",
                                                                                        "(data Shape Zero (Circle (r i64)))\n       (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def unused () -> i64 (cmp 5 Zero))\n       42",
                                                                                        42
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_check_eval(
                                                                                                "t10-mb-user-def-shadows-builtin-before",
                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def sub (a b) (- a b))\n       (def go () -> i64 (cmp 1 (sub 5 3)))\n       (go)",
                                                                                                -1
                                                                                            )) of
                                                                                                true ->
                                                                                                    xae_check_eval(
                                                                                                        "t10-mb-user-def-shadows-builtin-forward",
                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def go () -> i64 (cmp 1 (sub 5 3)))\n       (def sub (a b) (- a b))\n       (go)",
                                                                                                        -1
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check trait calls inside compound forms and preserve declaration diagnostic order.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat_static_forms() ->
    case al_truthy(xae_check_error_msg(
        "t9c-tcall-let-init-rejected",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (let ((y (cmp y y))) 0))\n       (f 1 2)",
        "Type error: type parameter b lacks required trait constraint ord"
    )) of
        true ->
            case al_truthy(xae_check_error_msg(
                "t9c-tcall-bind-rhs-rejected",
                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (bind (y z) (values (cmp y y) 1) z))\n       (f 1 2)",
                "Type error: type parameter b lacks required trait constraint ord"
            )) of
                true ->
                    case al_truthy(xae_check_error_msg(
                        "t9c-tcall-match-body-rejected",
                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (match x (_ (cmp y y))))\n       (f 1 2)",
                        "Type error: type parameter b lacks required trait constraint ord"
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "t9c-tcall-match-scrut-rejected",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (match (cmp y y) (_ 0)))\n       (f 1 2)",
                                "Type error: type parameter b lacks required trait constraint ord"
                            )) of
                                true ->
                                    case al_truthy(xae_check_error_msg(
                                        "t9c-tcall-recv-after-rejected",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 !actors (recv-match ((cons (quote go) n) n) ((:after 1) (cmp y y))))\n       (f 1 2)",
                                        "Type error: type parameter b lacks required trait constraint ord"
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error_msg(
                                                "t9c-tcall-quasiquote-unquote-rejected",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (f (a Ord) b) ((x a) (y b)) -> i64 (if nil (car `(,(cmp y y))) 0))\n       (f 1 2)",
                                                "Type error: type parameter b lacks required trait constraint ord"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_error_msg(
                                                        "t9c-quasiquote-unquote-arity-rejected",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def go () -> i64 (if nil (car `(,(max-of 1))) 5))\n       (go)",
                                                        "Type error: constrained generic max-of expects 2 arguments"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_eval(
                                                                "t9c-bind-typed-receiver-ok",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (bind ((x i64) (y i64)) (values 1 2) (+ (cmp x y) (max-of x y)))",
                                                                1
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_error_msg(
                                                                        "t10-prescan-dotted-ret-type",
                                                                        "(def f () -> (i64 . 1) 1)\n       42",
                                                                        "Type error: invalid type expression (i64 . 1)"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_error_msg(
                                                                                "t10-prescan-dotted-ret-forward-trait-call",
                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n       (def g () -> i64 (cmp 1 (f)))\n       (def f () -> (i64 . 1) 1)\n       42",
                                                                                "Type error: invalid type expression (i64 . 1)"
                                                                            )) of
                                                                                true ->
                                                                                    xae_check_error_msg(
                                                                                        "t10-prescan-keeps-def-diagnostic-order",
                                                                                        "(type (Box a) (list a))\n       (def f ((x Q)) -> Box 1)\n       42",
                                                                                        "Type error: unknown type q"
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
            end;
        false -> nil
    end.

%% Check structural signature matching and malformed impl method annotations.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat_impl_types() ->
    case al_truthy(xae_check_error_msg(
        "t10-impl-dotted-param-type-mismatch",
        "(trait (Show a) (show ((x a)) -> str))\n       (impl (Show i64) (def show ((x (list (i64 . 1)))) -> str \"i\"))\n       42",
        "Impl error: parameter x of method show of trait show for i64 must have type i64, got (list (i64 . 1))"
    )) of
        true ->
            case al_truthy(xae_check_error_msg(
                "t10-impl-dotted-ret-type-mismatch",
                "(trait (Show a) (show ((x a)) -> str))\n       (impl (Show i64) (def show ((x i64)) -> (list (str . 1)) \"i\"))\n       42",
                "Impl error: method show of trait show for i64 must return str, got (list (str . 1))"
            )) of
                true ->
                    case al_truthy(xae_assert_impl_sig_rejects(
                        "t10-impl-malformed",
                        [
                            "(fn i64 str)",
                            "(fn i64 str !io)",
                            "(function i64 str)",
                            "(fn 123 str)",
                            "(list (fn i64 str))",
                            "(vec (fn i64 str))",
                            "(? (fn i64 str))",
                            "(or (fn i64 str) str)",
                            "(pair i64 (fn i64 str))",
                            "(map str (fn 1 2))",
                            "(fn (i64 . str) str)",
                            "(fn i64)",
                            "(fn)",
                            "(list . i64)",
                            "int"
                        ]
                    )) of
                        true ->
                            case al_truthy(xae_check_error_msg(
                                "t10-impl-fn-nonlist-vs-fn-ret",
                                "(trait (Show a) (show ((x a)) -> (fn (i64) str)))\n       (impl (Show i64) (def show ((x i64)) -> (fn i64 str) (lambda ((n i64)) -> str \"i\")))\n       42",
                                "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn i64 str)"
                            )) of
                                true ->
                                    case al_truthy(xae_check_error_msg(
                                        "t10-impl-fn-nonlist-vs-fn-param",
                                        "(trait (Show a) (show ((x a) (f (fn (i64) str))) -> str))\n       (impl (Show i64) (def show ((x i64) (f (fn i64 str))) -> str \"i\"))\n       42",
                                        "Impl error: parameter f of method show of trait show for i64 must have type (fn (i64) str), got (fn i64 str)"
                                    )) of
                                        true ->
                                            case al_truthy(xae_check_error_msg(
                                                "t10-impl-fn-no-ret-vs-fn-ret",
                                                "(trait (Show a) (show ((x a)) -> (fn (i64) str)))\n       (impl (Show i64) (def show ((x i64)) -> (fn i64) (lambda ((n i64)) -> str \"i\")))\n       (show 1)",
                                                "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn i64)"
                                            )) of
                                                true ->
                                                    case al_truthy(xae_check_error_msg(
                                                        "t10-impl-fn-no-ret-vs-fn-param",
                                                        "(trait (Show a) (show ((x a) (f (fn (i64) str))) -> str))\n       (impl (Show i64) (def show ((x i64) (f (fn i64))) -> str \"i\"))\n       42",
                                                        "Impl error: parameter f of method show of trait show for i64 must have type (fn (i64) str), got (fn i64)"
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_check_error_msg(
                                                                "t10-impl-list-bad-arity-ret",
                                                                "(trait (Show a) (show ((x a)) -> (list i64)))\n       (impl (Show i64) (def show ((x i64)) -> (list Bogus 1 2) nil))\n       (show 1)",
                                                                "Impl error: method show of trait show for i64 must return (list i64), got (list bogus 1 2)"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_check_error_msg(
                                                                        "t10-impl-non-type-ret",
                                                                        "(trait (Show a) (show ((x a)) -> any))\n       (impl (Show i64) (def show ((x i64)) -> (1 2) 42))\n       (show 1)",
                                                                        "Impl error: method show of trait show for i64 must return any, got (1 2)"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_check_error_msg(
                                                                                "t10-impl-fn-param-type-mismatch-ret",
                                                                                "(trait (Show a) (show ((x a)) -> (fn (i64) str)))\n       (impl (Show i64) (def show ((x i64)) -> (fn (str) str) (lambda ((n str)) -> str n)))\n       42",
                                                                                "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn (str) str)"
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_check_error_msg(
                                                                                        "t10-impl-list-elem-mismatch-ret",
                                                                                        "(trait (Show a) (show ((x a)) -> (list i64)))\n       (impl (Show i64) (def show ((x i64)) -> (list str) nil))\n       42",
                                                                                        "Impl error: method show of trait show for i64 must return (list i64), got (list str)"
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_check_error_msg(
                                                                                                "t10-impl-fn-alias-mismatch-ret",
                                                                                                "(type F (fn (i64) str))\n       (trait (Show a) (show ((x a)) -> F))\n       (impl (Show i64) (def show ((x i64)) -> (fn (str) str) (lambda ((n str)) -> str n)))\n       42",
                                                                                                "Impl error: method show of trait show for i64 must return (fn (i64) str), got (fn (str) str)"
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_check_error_msg(
                                                                                                        "t10-impl-alias-param-shown-expanded",
                                                                                                        "(type Num i64)\n       (trait (Show a) (show ((x a) (k Num)) -> str))\n       (impl (Show i64) (def show ((x i64) (k str)) -> str \"i\"))\n       42",
                                                                                                        "Impl error: parameter k of method show of trait show for i64 must have type i64, got str"
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_check_error_msg(
                                                                                                                "t10-impl-alias-arity-type-error",
                                                                                                                "(type (Box a) (list a))\n       (trait (Show a) (show ((x a)) -> str))\n       (impl (Show i64) (def show ((x Box)) -> str \"i\"))\n       42",
                                                                                                                "Type error: type box expects 1 type argument, got 0"
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_check_eval(
                                                                                                                        "t10-impl-fn-sig-ok",
                                                                                                                        "(type F (fn (i64) str))\n       (struct Pt (v i64))\n       (trait (Show a) (show ((x a) (f (fn (i64) str))) -> F))\n       (impl (Show i64) (def show ((x i64) (f F)) -> (fn (i64) str) f))\n       (impl (Show Pt) (def show ((x (struct Pt)) (f (FN (I64) STR))) -> F\n         (lambda ((n i64)) -> str (funcall f (+ n (pt-v x))))))\n       (cat (funcall (show 1 (lambda ((n i64)) -> str \"a\")) 0)\n            (funcall (show (make-pt 2) (lambda ((n i64)) -> str (str n))) 3))",
                                                                                                                        "a5"
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            xae_check_eval(
                                                                                                                                "t10-impl-fn-nil-params-ok",
                                                                                                                                "(trait (Mk a) (mk ((x a)) -> (fn () str)))\n       (impl (Mk i64) (def mk ((x i64)) -> (fn nil str) (lambda () -> str \"ok\")))\n       (funcall (mk 1))",
                                                                                                                                "ok"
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

%% Suite 16 continued: the four rejections and the two naming contracts the evaluator shares with the compiler's
%% monomorphizer (trait/impl effect agreement, no uniqueness in a trait signature, no uninferable type argument,
%% the specialization depth cap, the reserved `__xat_` prefix, and the generated impl and specialization names).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t9c_xat() ->
    case al_truthy(xae_test_t9c_xat_specialization()) of
        true ->
            case al_truthy(xae_test_t9c_xat_trait_names_and_contracts()) of
                true ->
                    case al_truthy(xae_test_t9c_xat_generic_calls()) of
                        true ->
                            case al_truthy(xae_test_t9c_xat_static_scope()) of
                                true ->
                                    case al_truthy(xae_test_t9c_xat_static_forms()) of
                                        true ->
                                            xae_test_t9c_xat_impl_types();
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

%% Asserts that each impl annotation in `tys` (source text, printed back verbatim) is the compiler's signature
%% mismatch, never an evaluator crash or a silent acceptance, as a parameter and as a return type of a `Show` impl.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_assert_impl_sig_rejects(string(), any()) -> any().
xae_assert_impl_sig_rejects(Label, Tys) ->
    case (not (is_list(Tys) andalso Tys =/= [])) of
        true -> true;
        false -> case (al_truthy(xae_check_error_msg(
                (Label ++ "-param " ++ al_car(Tys)),
                ("(trait (Show a) (show ((x a)) -> str)) (impl (Show i64) (def show ((x " ++ al_car(Tys) ++ ")) -> str \"i\")) 42"),
                ("Impl error: parameter x of method show of trait show for i64 must have type i64, got " ++ al_car(Tys))
            )) andalso
            al_truthy(xae_check_error_msg(
                (Label ++ "-ret " ++ al_car(Tys)),
                ("(trait (Show a) (show ((x a)) -> str)) (impl (Show i64) (def show ((x i64)) -> " ++ al_car(Tys) ++ " \"i\")) 42"),
                ("Impl error: method show of trait show for i64 must return str, got " ++ al_car(Tys))
            ))) of
            true -> xae_assert_impl_sig_rejects(Label, al_cdr(Tys));
            false -> nil
        end
    end.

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

al_vec(Xs) -> {al_vec, Xs}.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

