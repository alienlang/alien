% [Alien pure view (erlang) | 11 fns, 0 structs | 4 effectful]
% effects: sys-exec=3
-module(alien_mod).
-export([xav_sip_selftest/2]).

%% Two verified user functions with distinct tables, including a two-slot table with distinct local targets.
% local
% -spec xav_sip_test_dump() -> list().
xav_sip_test_dump() ->
    [
        'xa-air-mir-dump',
        "binding-test",
        nil,
        nil,
        [
            [
                "xfn_sip_entry",
                0,
                0,
                true,
                [
                    [0, "xfn_sip_entry"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "xfn_sip_leaf"],
                    [4, 1, 0],
                    [15, 10, "xjtbl_sip"],
                    [44, 11, 10, 1],
                    [60, 11],
                    [0, "xjta_sip"],
                    [4, 0, 7],
                    [7, 50],
                    [0, "xjtd_sip"],
                    [4, 0, 15],
                    [0, 50],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_sip", "xjta_sip", "xjtd_sip"]]
            ],
            [
                "xfn_sip_leaf",
                0,
                0,
                true,
                [
                    [0, "xfn_sip_leaf"],
                    [4, 1, 0],
                    [15, 10, "xjtbl_sip_leaf"],
                    [44, 11, 10, 1],
                    [60, 11],
                    [0, "xjta_sip_leaf"],
                    [4, 0, 7],
                    [21]
                ],
                [["xjtbl_sip_leaf", "xjta_sip_leaf"]]
            ]
        ]
    ].

%% Change one byte without changing layout, to distinguish content failures from parse failures.
% local
% -spec xav_sip_test_flip(string(), integer()) -> string().
xav_sip_test_flip(S, I) ->
    (al_sub(S, 0, I) ++ bytes_byte((al_at(S, I) bxor 1)) ++ al_sub(S, al_wrap((I + 1)), al_len(S))).

%% Exercise exact binding even when all files still have valid PT_LOAD headers.
% local
% !caps: (!fs !exec)
% -spec xav_sip_test_binding(string(), any(), string(), string()) -> string().
xav_sip_test_binding(Elf, Dump, Comp, Td) ->
    Text = xav_elf_bind_form(xav_sip_test_flip(Elf, 192), Dump, Comp, Td),
    Data = xav_elf_bind_form(xav_sip_test_flip(Elf, al_wrap((al_len(Elf) - 8))), Dump, Comp, Td),
    Dead = xav_elf_bind_form(Elf, xav_sip_test_dead_dump(), Comp, Td),
    FirstTable = xav_elf_bind_form(xav_sip_test_flip(Elf, al_wrap((al_len(Elf) - 24))), Dump, Comp, Td),
    case (not (Text =:= "ELF text differs from re-encoded MIR")) of
        true -> ("text mutation: " ++ Text);
        false -> case (not (Data =:= "ELF jump-table data differs from the MIR manifest")) of
            true -> ("second table mutation: " ++ Data);
            false -> case (not (FirstTable =:= "ELF jump-table data differs from the MIR manifest")) of
                true -> ("first table mutation: " ++ FirstTable);
                false -> case (string_find(Dead, "unreachable instruction", 0) < 0) of
                    true -> ("unreachable gadget block: " ++ Dead);
                    false -> case (xav_elf_bind_bytes(xav_sip_test_flip(Elf, 128), Elf) =:= "") of
                        true -> "accepted a modified PT_LOAD offset";
                        false -> case (xav_elf_bind_bytes((Elf ++ "extra"), Elf) =:= "") of
                            true -> "accepted trailing file bytes";
                            false -> case (xav_elf_bind_bytes(xav_sip_test_flip(Elf, 176), Elf) =:= "") of
                                true -> "accepted modified padding";
                                false -> xav_elf_bind_form(Elf, Dump, Comp, Td)
                            end
                        end
                    end
                end
            end
        end
    end.

%% The caller relies on the callee's checked return ABI. A local frame address must not reach its rax.
% local
% -spec xav_sip_test_return_dump() -> list().
xav_sip_test_return_dump() ->
    [
        'xa-air-mir-dump',
        "return-test",
        nil,
        nil,
        [
            [
                "xfn_sip_caller",
                0,
                0,
                true,
                [
                    [0, "xfn_sip_caller"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "xfn_sip_bad_result"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                nil
            ],
            [
                "xfn_sip_bad_result",
                0,
                0,
                true,
                [[0, "xfn_sip_bad_result"], [18, 5], [1, 5, 4], [20, 0], [14, 0, 5, -8], [1, 4, 5], [19, 5], [21]],
                nil
            ]
        ]
    ].

%% An unrestricted user argument cannot serve as the count of a staged runtime frame window.
% local
% -spec xav_sip_test_count_dump(boolean()) -> list().
xav_sip_test_count_dump(Bounded) ->
    Body = append(
        [[0, "xfn_sip_count"], [18, 5], [1, 5, 4], [20, 1], [12, 4, 8], [142, 5, -16, 7]],
        case al_truthy(Bounded) of
            true -> [[31, 7, 1]];
            false -> nil
        end,
        [[14, 6, 5, -16], [9, "rt_b_vec"], [1, 4, 5], [19, 5], [21]]
    ),
    [
        'xa-air-mir-dump',
        "count-test",
        nil,
        nil,
        [
            [
                "xfn_sip_forward_count",
                0,
                0,
                true,
                [
                    [0, "xfn_sip_forward_count"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "xfn_sip_count"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                nil
            ],
            ["xfn_sip_count", 1, 0, true, Body, nil]
        ]
    ].

%% A block no control path reaches is checked for opcode and label bounds only, so its bytes must never be bound.
% local
% -spec xav_sip_test_dead_dump() -> list().
xav_sip_test_dead_dump() ->
    [
        'xa-air-mir-dump',
        "dead-test",
        nil,
        nil,
        [
            [
                "xfn_sip_dead",
                0,
                0,
                true,
                [
                    [0, "xfn_sip_dead"],
                    [4, 0, 7],
                    [21],
                    [0, ".Lsip_dead"],
                    [4, 0, 4198408],
                    [3, 0, 0, 1],
                    [4, 11, 4194496],
                    [60, 11],
                    [71, 208, 0],
                    [21]
                ],
                nil
            ]
        ]
    ].

%% Require a negative to fail at the intended verifier check, not an unrelated shape or encoder error.
% local
% -spec xav_sip_test_mir_err(any(), string()) -> string().
xav_sip_test_mir_err(Dump, Diagnostic) ->
    {values, Ok, Msg, _Af, _Mf, _Mi} = xav_verify_air_form_rt(Dump, xav_make_rt_tables_opts(true)),
    case ((not al_truthy(Ok)) andalso (string_find(Msg, Diagnostic, 0) >= 0)) of
        true -> "";
        false -> ("expected " ++ Diagnostic ++ ": " ++ Msg)
    end.

%% A checked build must compile the stock code: `-O2 --verify-ir` takes the stock `-O2` inline plan, so a module whose
%% private helpers that plan inlines yields the stock ELF byte for byte.
% local
% !caps: (!fs !exec)
% -spec xav_sip_verify_ir_parity(string(), string()) -> string().
xav_sip_verify_ir_parity(Comp, Td) ->
    Src = xav_path_join(Td, "vir-parity.aln"),
    Stock = xav_path_join(Td, "vir-parity-o2"),
    Checked = xav_path_join(Td, "vir-parity-checked"),
    _W = write_file(
        Src,
        ("(def- sq ((x i64)) -> i64 (* x x))\n" ++ "(def- add3 ((a i64) (b i64) (c i64)) -> i64 (+ a (+ b c)))\n" ++ "(def main () -> i64 (add3 (sq 3) (sq 4) 5))\n")
    ),
    R1 = sys_exec(
        [Comp, "--call", "xa-compile-air-m4b-elf-o2", "--aln-file-arg", Src, "--out-elf", Stock],
        ""
    ),
    R2 = sys_exec(
        [
            Comp,
            "--call",
            "xa-compile-air-elf-verified",
            "--aln-file-arg",
            Src,
            "--args",
            "(\"all\" t nil t t nil nil nil nil)",
            "--out-elf",
            Checked,
            "--",
            "--verify-ir"
        ],
        ""
    ),
    case (not (al_car(R1) =:= 0)) of
        true -> ("stock -O2 build: " ++ al_nth(2, R1));
        false -> case (not (al_car(R2) =:= 0)) of
            true -> ("--verify-ir -O2 build: " ++ al_nth(2, R2));
            false -> case (not (read_file(Stock) =:= read_file(Checked))) of
                true -> "the --verify-ir -O2 ELF differs from the stock -O2 ELF";
                false -> ""
            end
        end
    end.

%% Each final x86-64 IR case is `(args-tail expected-output-prefix)`: a guarded function passes, while a lost entry
%% stack guard, a dangling local label and a compile result without frame facts are rejected.
% local
% -spec xav_sip_final_ir_cases() -> list().
xav_sip_final_ir_cases() ->
    G = "(70 11 504) (22 4 11) (5 \"be\" \"rt_sb_stack_err\")",
    Facts = " (0 0 0 full (nil 0 nil 0))",
    Fail = "\"Post-peephole IR check failed in f: ",
    [
        [("((0 \"xfn_f\") " ++ G ++ " (4 0 7) (21))" ++ Facts), "nil"],
        [("((0 \"xfn_f\") (4 0 7) (21))" ++ Facts), (Fail ++ "missing entry stack guard")],
        [
            ("((0 \"xfn_f\") " ++ G ++ " (7 77) (21))" ++ Facts),
            (Fail ++ "undefined local numeric label: 77")
        ],
        [
            ("((0 \"xfn_f\") " ++ G ++ " (4 0 7) (21)) (0 0 0 full)"),
            (Fail ++ "no post-emission frame facts")
        ]
    ].

%% Run the final (post-peephole) x86-64 IR check that checked builds apply to every user function; "" when each case
%% prints its expected result.
% local
% !caps: !exec
% -spec xav_sip_final_ir_loop(string(), list()) -> string().
xav_sip_final_ir_loop(Comp, Cases) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> "";
        false ->
            C = al_car(Cases),
            R = sys_exec([Comp, "--call", "xa-be-x64-final-ir-err", "--args", ("(\"f\" " ++ al_car(C) ++ ")")], ""),
            Out = al_nth(1, R),
            case ((al_car(R) =:= 0) andalso al_truthy(string_eq_at(Out, 0, al_nth(1, C)))) of
                true -> xav_sip_final_ir_loop(Comp, al_cdr(Cases));
                false -> ("final x86-64 IR check, expected " ++ al_nth(1, C) ++ ": " ++ Out ++ al_nth(2, R))
            end
    end.

%% Generate the candidate with independent ordered relocations, then test strict MIR and full-image binding.
% !caps: (!fs !exec)
% -spec xav_sip_selftest(string(), string()) -> string().
xav_sip_selftest(Comp, Td) ->
    Dump = xav_sip_test_dump(),
    Fns = al_nth(4, Dump),
    Code = al_cons([0, "_start"], (al_nth(4, al_car(Fns)) ++ al_nth(4, al_car(al_cdr(Fns))))),
    Data = [[0, "xjtbl_sip"], [47, "xjta_sip"], [47, "xjtd_sip"], [0, "xjtbl_sip_leaf"], [47, "xjta_sip_leaf"]],
    Out = xav_path_join(Td, "elf-bind-fixture"),
    ErrRet = xav_sip_test_mir_err(xav_sip_test_return_dump(), "frame pointer passed in rax to <return>"),
    ErrCount = xav_sip_test_mir_err(xav_sip_test_count_dump(nil), "staged-array count in rdi"),
    ErrFinal = xav_sip_final_ir_loop(Comp, xav_sip_final_ir_cases()),
    ErrParity = xav_sip_verify_ir_parity(Comp, Td),
    case (not (ErrRet =:= "")) of
        true -> ErrRet;
        false -> case (not (ErrCount =:= "")) of
            true -> ErrCount;
            false -> case (not (ErrFinal =:= "")) of
                true -> ErrFinal;
                false -> case (not (ErrParity =:= "")) of
                    true -> ErrParity;
                    false -> {values, OkCount, MsgCount, _Af, _Mf, _Mi} = xav_verify_air_form_rt(xav_sip_test_count_dump(true), xav_make_rt_tables_opts(true)),
                    case (not al_truthy(OkCount)) of
                        true -> ("bounded dynamic staged count: " ++ MsgCount);
                        false ->
                            {values, Ok, Msg} = xav_elf_encode(Comp, Td, Code, Data, Out),
                            case al_truthy(Ok) of
                                true -> xav_sip_test_binding(read_file(Out), Dump, Comp, Td);
                                false -> Msg
                            end
                    end
                end
            end
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

