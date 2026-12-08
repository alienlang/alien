% [Alien pure view (erlang) | 18 fns, 0 structs | 4 effectful]
% effects: sys-exec=3
-module(alien_mod).
-export([xav_sip_selftest/2, xav_pol_pos_vscr_ext_cases/0, xav_pol_neg_vscr_ext_cases/0, xav_run_vscr_unit_tests/0]).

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

%% Additional positive vector-scratch cases: compiled Wave 311 `rax` buffer reload shape and `ubnd <= 2` half proof.
% -spec xav_pol_pos_vscr_ext_cases() -> list().
xav_pol_pos_vscr_ext_cases() ->
    [
        [
            "vscr-pos-fma-ret-reload",
            true,
            xav_pol_dump(
                "xfn_vscrep1",
                0,
                [
                    [0, "xfn_vscrep1"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 64],
                    [14, 7, 5, -64],
                    [98, 7, 0, 0],
                    [98, 7, 16, 0],
                    [98, 7, 32, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [1, 6, 0],
                    [97, 0, 6, 0],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            )
        ],
        [
            "vscr-pos-f16w-ubnd2",
            true,
            xav_pol_dump(
                "xfn_vscrep2",
                0,
                [
                    [0, "xfn_vscrep2"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 32],
                    [14, 7, 5, -32],
                    [98, 7, 0, 0],
                    [10, 6, 2],
                    [5, "ae", 1],
                    [9, "rt_f16_widen_v"],
                    [0, 1],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            )
        ]
    ].

%% Additional negative vector-scratch cases: returned `rax` frame provenance (retaddr/saved-rbp/escape), full 48/32B
%% input-lane raw & R2-03 `'adr` checks, `'clob` spill overlap, `ubnd <= 3` half bound, and TC `rsi` under `ubnd <= 2`.
% -spec xav_pol_neg_vscr_ext_cases() -> list().
xav_pol_neg_vscr_ext_cases() ->
    [
        [
            "vscr-neg-fma-ret-rax-retaddr",
            true,
            xav_pol_dump(
                "xfn_vscren1",
                0,
                [
                    [0, "xfn_vscren1"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 64],
                    [14, 7, 5, -64],
                    [98, 7, 0, 0],
                    [98, 7, 16, 0],
                    [98, 7, 32, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [4, 1, 4702111234474983745],
                    [3, 0, 72, 1],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "overlaps protected frame header/retaddr"
        ],
        [
            "vscr-neg-fma-ret-rax-savedrbp",
            true,
            xav_pol_dump(
                "xfn_vscren2",
                0,
                [
                    [0, "xfn_vscren2"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 64],
                    [14, 7, 5, -64],
                    [98, 7, 0, 0],
                    [98, 7, 16, 0],
                    [98, 7, 32, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [4, 1, 4702111234474983745],
                    [3, 0, 64, 1],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "overlaps protected frame header/retaddr"
        ],
        [
            "vscr-neg-fma-ret-rax-escape",
            true,
            xav_pol_dump(
                "xfn_vscren3",
                0,
                [
                    [0, "xfn_vscren3"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 64],
                    [14, 7, 5, -64],
                    [98, 7, 0, 0],
                    [98, 7, 16, 0],
                    [98, 7, 32, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [3, 5, -24, 0],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "frame-derived address"
        ],
        [
            "vscr-neg-f16w-ret-rax-retaddr",
            true,
            xav_pol_dump(
                "xfn_vscren4",
                0,
                [
                    [0, "xfn_vscren4"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 64],
                    [14, 7, 5, -32],
                    [98, 7, 0, 0],
                    [163, 6, 6],
                    [9, "rt_f16_widen_v"],
                    [4, 1, 4702111234474983745],
                    [3, 0, 40, 1],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "overlaps protected frame header/retaddr"
        ],
        [
            "vscr-neg-fma-uninit-input",
            true,
            xav_pol_dump(
                "xfn_vscren5",
                0,
                [
                    [0, "xfn_vscren5"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 64],
                    [14, 7, 5, -64],
                    [98, 7, 0, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "vector scratch footprint [rbp-64..-16) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
        ],
        [
            "vscr-neg-narrow-uninit-input",
            true,
            xav_pol_dump(
                "xfn_vscren6",
                0,
                [
                    [0, "xfn_vscren6"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 48],
                    [14, 7, 5, -48],
                    [98, 7, 0, 0],
                    [9, "rt_f16_narrow_v"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "vector scratch footprint [rbp-48..-16) is not pre-initialized raw scratch for rt_f16_narrow_v"
        ],
        [
            "vscr-neg-fma-heap-ptr-input",
            true,
            xav_pol_dump(
                "xfn_vscren7h",
                1,
                [
                    [0, "xfn_vscren7h"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [20, 7],
                    [12, 4, 96],
                    [4, 7, 7],
                    [4, 6, 7],
                    [9, "rt_b_cons"],
                    [14, 7, 5, -80],
                    [98, 7, 0, 0],
                    [98, 7, 16, 0],
                    [98, 7, 32, 0],
                    [3, 5, -48, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "vector scratch footprint [rbp-80..-32) is not pre-initialized raw scratch for rt_fma_soft_v2f64"
        ],
        [
            "vscr-neg-fma-adr-input",
            true,
            xav_pol_dump(
                "xfn_vscren7",
                1,
                [
                    [0, "xfn_vscren7"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [20, 7],
                    [12, 4, 96],
                    [4, 7, 7],
                    [4, 6, 7],
                    [9, "rt_b_cons"],
                    [31, 0, -8],
                    [14, 7, 5, -80],
                    [98, 7, 0, 0],
                    [98, 7, 16, 0],
                    [98, 7, 32, 0],
                    [3, 5, -48, 0],
                    [9, "rt_fma_soft_v2f64"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "reads an address spill into unmarked raw output for rt_fma_soft_v2f64"
        ],
        [
            "vscr-neg-f16w-adr-input",
            true,
            xav_pol_dump(
                "xfn_vscren8",
                1,
                [
                    [0, "xfn_vscren8"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [20, 7],
                    [12, 4, 64],
                    [4, 7, 7],
                    [4, 6, 7],
                    [9, "rt_b_cons"],
                    [31, 0, -8],
                    [14, 7, 5, -48],
                    [98, 7, 0, 0],
                    [3, 5, -40, 0],
                    [4, 6, 1],
                    [9, "rt_f16_widen_v"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "reads an address spill into unmarked raw output for rt_f16_widen_v"
        ],
        [
            "vscr-neg-fma-clob-overlap",
            true,
            xav_pol_fns_dump(
                [
                    [
                        "xfn_vscren9a",
                        0,
                        80,
                        true,
                        [
                            [0, "xfn_vscren9a"],
                            [18, 5],
                            [1, 5, 4],
                            [20, 0],
                            [12, 4, 64],
                            [9, "xfn_vscren9b"],
                            [14, 7, 5, -64],
                            [98, 7, 0, 0],
                            [98, 7, 16, 0],
                            [98, 7, 32, 0],
                            [3, 5, -24, 6],
                            [9, "rt_fma_soft_v2f64"],
                            [4, 0, 7],
                            [1, 4, 5],
                            [19, 5],
                            [21]
                        ]
                    ],
                    ["xfn_vscren9b", 0, 80, true, [[0, "xfn_vscren9b"], [70, 6, 0], [4, 0, 7], [21]]]
                ]
            ),
            "overlaps call-clobbered spill slot for rt_fma_soft_v2f64"
        ],
        [
            "vscr-neg-f16w-half-ubnd3",
            true,
            xav_pol_dump(
                "xfn_vscren10",
                0,
                [
                    [0, "xfn_vscren10"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 32],
                    [14, 7, 5, -32],
                    [98, 7, 0, 0],
                    [10, 6, 3],
                    [5, "ae", 1],
                    [9, "rt_f16_widen_v"],
                    [0, 1],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "rt_f16_widen_v half selector in rsi is not proven in {0, 1}"
        ],
        [
            "vscr-neg-f16w-half-tc-ubnd2",
            true,
            xav_pol_dump(
                "xfn_vscren11",
                0,
                [
                    [0, "xfn_vscren11"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [12, 4, 32],
                    [14, 7, 5, -32],
                    [98, 7, 0, 0],
                    [70, 6, 0],
                    [10, 6, 2],
                    [5, "ae", 1],
                    [9, "rt_f16_widen_v"],
                    [0, 1],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "thread-context pointer passed in rsi to rt_f16_widen_v"
        ]
    ].

%% Direct unit checks for vector-scratch CFI memory taint (`cfm`), helper arity/use-mask, and unframed end overlap.
xav_run_vscr_unit_tests() ->
    StCfi = xav_amir_st_cfi(
        xav_amir_mk_st(-72, 0, 3, 4096, 0, 1515543125, 0, nil, 0, 0, al_put(#{}, 7, -72), #{}, 0, 0),
        0,
        0,
        nil
    ),
    StUnf = xav_amir_mk_st(-64, 0, 0, 4096, 0, 1515543125, 0, nil, 0, 0, al_put(#{}, 7, -16), #{}, 0, 0),
    UnfErr = xav_amir_vec_scratch_err(StUnf, 48, "rt_fma_soft_v2f64", "u_vscr", 0),
    {values, _A, _B, M1, _E} = xav_amir_cfi_words([9, "rt_fma_soft_v2f64"], nil, StCfi, 0, 0, 1515543125, #{}, #{}),
    case (((xav_cfm_get(M1, -72) band 1) =:= 0) orelse ((xav_cfm_get(M1, -64) band 1) =:= 0)) of
        true -> {values, nil, "vscr unit failed: xav-amir-cfi-words did not taint [buf, buf+16) in cfm"};
        false -> case (not ((xav_amir_rt_arity("rt_fma_soft_v2f64") =:= 1) andalso
            (xav_amir_rt_arity("rt_fma_soft_v4f32") =:= 1) andalso
            (xav_amir_rt_arity("rt_f16_narrow_v") =:= 1) andalso
            (xav_amir_rt_arity("rt_f16_widen_v") =:= 2) andalso
            (xav_amir_rt_use_mask("rt_fma_soft_v2f64") =:= 128) andalso
            (xav_amir_rt_use_mask("rt_f16_widen_v") =:= 192))) of
            true -> {values, nil, "vscr unit failed: vector scratch helper arity/use-mask mismatch"};
            false -> case (not al_truthy(xav_str_contains_p(UnfErr, "unframed vector scratch buffer overlaps saved rbp/caller frame"))) of
                true -> {values, nil, ("vscr unit failed: unframed end overlap check missed: " ++ UnfErr)};
                false -> {values, true, nil}
            end
        end
    end.

%% Negatives (R159) on catch-handler lanes: x1..x7 are dead at a handler (whatever this function, the thrower or the
%% unwinder left there) and x10 holds the live outer record after rt_unwind_return; only the verified multi-value
%% receive (entry marker == x29 and entry count > lane, the marker and count unchanged since entry, the lane untouched
%% and the other csel source plain) revives a lane.
% local
% -spec xav_a64_neg_r159_cases() -> list().
xav_a64_neg_r159_cases() ->
    Un = "store through unknown-offset frame/TC pointer x",
    Es = "forbidden store escaping TC/frame/stack pointer to memory",
    [
        [
            "a64-neg-r159-lane-x1-link",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15901",
                [['ldr-x', 1, 29, 0], [bl, "rt_b_car"]],
                [[movz, 0, 4096, 0], ['str-x', 0, 1, 8]]
            ),
            ("xfn_r15901@38: " ++ Un ++ "1")
        ],
        [
            "a64-neg-r159-lane-x3-trap",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15902",
                [['ldr-x', 3, 29, 0], [cbz, 4, "rt_prim_oob"]],
                [[movz, 0, 4096, 0], ['str-x', 0, 3, 8]]
            ),
            ("xfn_r15902@38: " ++ Un ++ "3")
        ],
        [
            "a64-neg-r159-lane-x7-tc",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15903",
                [['mov-rr', 7, 28], [bl, "rt_b_car"]],
                [[movz, 0, 0, 0], ['str-x', 0, 7, 496]]
            ),
            ("xfn_r15903@38: " ++ Un ++ "7")
        ],
        [
            "a64-neg-r159-lane-x1-outer-record",
            true,
            xav_a64_w6_catch_fn("xfn_r15904", [[bl, "rt_b_car"]], [[movz, 0, 0, 0], ['str-x', 0, 1, 24]]),
            ("xfn_r15904@37: " ++ Un ++ "1")
        ],
        [
            "a64-neg-r159-lane-x2-popped-record",
            true,
            xav_a64_w6_catch_fn("xfn_r15905", [[bl, "rt_b_car"]], [[movz, 0, 0, 0], ['str-x', 0, 2, 24]]),
            ("xfn_r15905@37: " ++ Un ++ "2")
        ],
        [
            "a64-neg-r159-x10-prev-link",
            true,
            xav_a64_w6_catch_fn("xfn_r15906", [[bl, "rt_b_car"]], [[movz, 0, 0, 0], ['str-x', 0, 10, 24]]),
            ("xfn_r15906@37: " ++ Un ++ "10")
        ],
        [
            "a64-neg-r159-lane-clean-pre-throw",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15907",
                [[movz, 3, 5, 0], [bl, "rt_b_car"]],
                [[movz, 0, 0, 0], ['str-x', 0, 3, 0]]
            ),
            ("xfn_r15907@38: " ++ Un ++ "3")
        ],
        [
            "a64-neg-r159-lane-stored",
            true,
            xav_a64_w6_catch_fn("xfn_r15908", [[movz, 5, 7, 0], [bl, "rt_b_car"]], [['str-x', 5, 0, 0]]),
            ("xfn_r15908@37: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-marker-stored",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15909",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    [['str-x', 29, 28, 224], [movz, 17, 8, 0], ['str-x', 17, 28, 216]],
                    [['ccmp-i', 17, 1, 4, "eq"], [csel, 1, 1, 16, "gt"], ['str-x', 31, 28, 224], ['str-x', 1, 0, 0]]
                )
            ),
            ("xfn_r15909@45: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-nzcv0",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15910",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    nil,
                    [['ccmp-i', 17, 1, 0, "eq"], [csel, 1, 1, 16, "gt"], ['str-x', 31, 28, 224], ['str-x', 1, 0, 0]]
                )
            ),
            ("xfn_r15910@42: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-lane-above-count",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15911",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    nil,
                    [['ccmp-i', 17, 1, 4, "eq"], [csel, 2, 2, 16, "gt"], ['str-x', 31, 28, 224], ['str-x', 2, 0, 0]]
                )
            ),
            ("xfn_r15911@42: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-flags-clobbered",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15912",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    nil,
                    [
                        ['cmp-i', 0, 0],
                        ['ccmp-i', 17, 1, 4, "eq"],
                        [csel, 1, 1, 16, "gt"],
                        ['str-x', 31, 28, 224],
                        ['str-x', 1, 0, 0]
                    ]
                )
            ),
            ("xfn_r15912@43: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-flags-subs",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15932",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    nil,
                    [
                        ['ccmp-i', 17, 1, 4, "eq"],
                        ['subs-i', 12, 12, 0],
                        [csel, 1, 1, 16, "gt"],
                        ['str-x', 31, 28, 224],
                        ['str-x', 1, 0, 0]
                    ]
                )
            ),
            ("xfn_r15932@43: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-count-forged",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15913",
                [[bl, "rt_b_car"]],
                [
                    ['ldr-x', 16, 28, 224],
                    [movz, 17, 8, 0],
                    ['cmp-r', 16, 29],
                    [movz, 16, 7, 0],
                    ['ccmp-i', 17, 1, 4, "eq"],
                    [csel, 1, 1, 16, "gt"],
                    ['str-x', 31, 28, 224],
                    ['str-x', 1, 0, 0]
                ]
            ),
            ("xfn_r15913@43: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-marker-forged",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15914",
                [[bl, "rt_b_car"]],
                [
                    ['ldr-x', 16, 28, 216],
                    ['ldr-x', 17, 28, 216],
                    ['cmp-r', 16, 29],
                    [movz, 16, 7, 0],
                    ['ccmp-i', 17, 1, 4, "eq"],
                    [csel, 1, 1, 16, "gt"],
                    ['str-x', 31, 28, 224],
                    ['str-x', 1, 0, 0]
                ]
            ),
            ("xfn_r15914@43: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-count-unchecked-marker",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15915",
                [[bl, "rt_b_car"]],
                [
                    ['ldr-x', 17, 28, 216],
                    [movz, 16, 7, 0],
                    ['cmp-i', 17, 1],
                    [csel, 1, 1, 16, "gt"],
                    ['str-x', 31, 28, 224],
                    ['str-x', 1, 0, 0]
                ]
            ),
            ("xfn_r15915@41: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-marker-mismatch-edge",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15916",
                [[bl, "rt_b_car"]],
                [
                    ['ldr-x', 16, 28, 224],
                    ['cmp-r', 16, 29],
                    [bcond, "eq", ".Lk"],
                    ['ldr-x', 17, 28, 216],
                    [movz, 16, 7, 0],
                    ['cmp-i', 17, 1],
                    [csel, 1, 1, 16, "gt"],
                    ['str-x', 1, 0, 0],
                    [lbl, ".Lk"],
                    ['str-x', 31, 28, 224]
                ]
            ),
            ("xfn_r15916@43: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-mkok-other-flags",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15933",
                [[bl, "rt_b_car"]],
                [
                    ['cmp-i', 0, 0],
                    [bcond, "ne", ".Lk"],
                    ['ldr-x', 17, 28, 216],
                    [movz, 16, 7, 0],
                    ['cmp-i', 17, 1],
                    [csel, 1, 1, 16, "gt"],
                    ['str-x', 1, 0, 0],
                    [lbl, ".Lk"],
                    ['str-x', 31, 28, 224]
                ]
            ),
            ("xfn_r15933@42: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-lane-overwritten",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15917",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    [['add-i', 1, 29, 0]],
                    [['ccmp-i', 17, 1, 4, "eq"], [csel, 1, 1, 16, "gt"], ['str-x', 31, 28, 224], ['str-x', 1, 0, 0]]
                )
            ),
            ("xfn_r15917@43: " ++ Es)
        ],
        [
            "a64-neg-r159-recv-else-pointer",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15918",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    nil,
                    [['ccmp-i', 17, 1, 4, "eq"], [csel, 1, 1, 29, "gt"], ['str-x', 31, 28, 224], ['str-x', 1, 0, 0]]
                )
            ),
            ("xfn_r15918@42: " ++ Es)
        ]
    ].

%% Negatives (R159) on deliveries and trap edges: x0 handed to rt_unwind_return (branch, call or conditional branch) and
%% x0..x7 at an inline catch unwind tail may not be frame, stack, TC or catch pointers, a trap edge carries this
%% function's own x0 (an address, the handler label the catch-enter sequence leaves there, or a forged closure word),
%% static addresses in x8..x27 and the FP/SIMD registers stay tainted across the unwind, and a dead lane is no closure.
% local
% -spec xav_a64_neg_r159_cases_b() -> list().
xav_a64_neg_r159_cases_b() ->
    Un = "store through unknown-offset frame/TC pointer x",
    Sa = "forbidden store through static code/data label address x",
    Dv = "catch-return value x0 is a frame/stack/TC pointer",
    Cc = "closure dispatcher rt_call_clo called with an unverified closure value in x0",
    [
        [
            "a64-neg-r159-deliver-b",
            true,
            xav_a64_dump(
                "xfn_r15919",
                [
                    [lbl, "xfn_r15919"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['add-i', 0, 31, 0],
                    [b, "rt_unwind_return"]
                ]
            ),
            ("xfn_r15919@4: " ++ Dv)
        ],
        [
            "a64-neg-r159-deliver-bl",
            true,
            xav_a64_dump(
                "xfn_r15920",
                [
                    [lbl, "xfn_r15920"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['mov-rr', 0, 28],
                    [bl, "rt_unwind_return"],
                    [brk, 0]
                ]
            ),
            ("xfn_r15920@4: " ++ Dv)
        ],
        [
            "a64-neg-r159-deliver-cbz",
            true,
            xav_a64_dump(
                "xfn_r15921",
                [
                    [lbl, "xfn_r15921"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['add-i', 0, 29, 0],
                    [cbz, 4, "rt_unwind_return"],
                    [movz, 0, 0, 0],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            ("xfn_r15921@4: " ++ Dv)
        ],
        [
            "a64-neg-r159-deliver-tail-lane",
            true,
            xav_a64_dump(
                "xfn_r15922",
                [
                    [lbl, "xfn_r15922"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 0, 1, 0],
                    ['add-i', 3, 29, 0],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, "rt_unwind_return"],
                    [movz, 16, 2, 0],
                    ['str-x', 16, 28, 216],
                    ['ldr-x', 16, 9, 8],
                    ['str-x', 16, 28, 224],
                    ['ldr-x', 16, 9, 0],
                    ['str-x', 16, 28, 208],
                    ['ldp-off', 29, 16, 9, 1],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16]
                ]
            ),
            "xfn_r15922@13: catch unwind tail delivers a frame/stack/TC pointer in x3"
        ],
        [
            "a64-neg-r159-trap-call-x0-label",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15934",
                [['adr-lbl', 0, ".Lj"], [bl, "rt_unwind_return"]],
                [[movz, 1, 0, 0], ['str-x', 1, 0, 0]]
            ),
            ("xfn_r15934@38: " ++ Sa ++ "0")
        ],
        [
            "a64-neg-r159-trap-x0-frame",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15923",
                [['add-i', 0, 29, 0], [cbz, 4, "rt_prim_oob"], [movz, 0, 0, 0]],
                [[movz, 1, 0, 0], ['str-x', 1, 0, 8]]
            ),
            ("xfn_r15923@39: " ++ Un ++ "0")
        ],
        [
            "a64-neg-r159-trap-x0-handler-label",
            true,
            xav_a64_w6_catch_fn("xfn_r15924", [[cbz, 4, "rt_prim_oob"]], [[movz, 1, 0, 0], ['str-x', 1, 0, 0]]),
            ("xfn_r15924@37: " ++ Sa ++ "0")
        ],
        [
            "a64-neg-r159-sa-x11-call",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15925",
                [['adr-lbl', 11, ".Lj"], [bl, "rt_b_car"]],
                [[movz, 0, 0, 0], ['str-x', 0, 11, 0]]
            ),
            ("xfn_r15925@38: " ++ Sa ++ "11")
        ],
        [
            "a64-neg-r159-sa-x17-trap",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15926",
                [['adr-lbl', 17, ".Lj"], [cbz, 4, "rt_prim_oob"]],
                [[movz, 0, 0, 0], ['str-x', 0, 17, 0]]
            ),
            ("xfn_r15926@38: " ++ Sa ++ "17")
        ],
        [
            "a64-neg-r159-sa-x10-trap",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15927",
                [['adr-lbl', 10, ".Lj"], [b, "rt_prim_oob"]],
                [[movz, 0, 0, 0], ['str-x', 0, 10, 0]]
            ),
            ("xfn_r15927@38: " ++ Sa ++ "10")
        ],
        [
            "a64-neg-r159-sa-x8-call",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15928",
                [['adr-lbl', 8, ".Lj"], [bl, "rt_b_car"]],
                [[movz, 0, 0, 0], ['str-x', 0, 8, 0]]
            ),
            ("xfn_r15928@38: " ++ Sa ++ "8")
        ],
        [
            "a64-neg-r159-sa-d0-call",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15929",
                [['adr-lbl', 11, ".Lj"], ['fmov-dx', 0, 11], [bl, "rt_b_car"]],
                [['fmov-xd', 12, 0], [movz, 0, 0, 0], ['str-x', 0, 12, 0]]
            ),
            ("xfn_r15929@40: " ++ Sa ++ "12")
        ],
        [
            "a64-neg-r159-lane-forged-closure",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15930",
                [[movz, 3, 4, 0], [movk, 3, 4096, 1], [bl, "rt_b_car"]],
                [['mov-rr', 0, 3], [movz, 1, 0, 0], [bl, "rt_call_clo"]]
            ),
            ("xfn_r15930@40: " ++ Cc)
        ],
        [
            "a64-neg-r159-trap-x0-forged-closure",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r15931",
                [[movz, 0, 4, 0], [movk, 0, 4096, 1], [cbz, 4, "rt_prim_oob"], [movz, 0, 0, 0]],
                [[movz, 1, 0, 0], [bl, "rt_call_clo"]]
            ),
            ("xfn_r15931@40: " ++ Cc)
        ]
    ].

%% The compiled multi-value receive head (load the count and the marker, compare the marker with x29, load the tagged nil)
%% after `pre`, followed by the lane selects `lanes`.
% local
% -spec xav_a64_r159_recv(list(), list()) -> list().
xav_a64_r159_recv(Pre, Lanes) ->
    (Pre ++ ([['ldp-off', 17, 16, 28, 27], ['cmp-r', 16, 29], [movz, 16, 7, 0]] ++ Lanes)).

%% Positives (R159): compiled multi-value receives revive the lanes they check (the cascade with skipped lanes and a
%% csel into another register, the branching form for nine or more values) as plain values a handler may also dispatch
%% as closures, pre-throw pointers in lanes and x10 stay harmless when the receive replaces them, and checked deliveries
%% (nil to rt_unwind_return, clean mv tail lanes) pass.
% local
% -spec xav_a64_r159_pos_cases() -> list().
xav_a64_r159_pos_cases() ->
    [
        [
            "a64-pos-r159-recv-skipped-lanes",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r159p1",
                [[bl, "rt_b_car"]],
                [
                    ['ldp-off', 17, 16, 28, 27],
                    ['cmp-r', 16, 29],
                    [movz, 16, 7, 0],
                    ['ccmp-i', 17, 1, 4, "eq"],
                    ['ccmp-i', 17, 2, 4, "gt"],
                    ['ccmp-i', 17, 3, 4, "gt"],
                    [csel, 3, 3, 16, "gt"],
                    ['ccmp-i', 17, 4, 4, "gt"],
                    ['ccmp-i', 17, 5, 4, "gt"],
                    ['ccmp-i', 17, 6, 4, "gt"],
                    ['ccmp-i', 17, 7, 4, "gt"],
                    [csel, 20, 7, 16, "gt"],
                    ['str-x', 31, 28, 224],
                    ['stp-off', 3, 20, 0, 0]
                ]
            )
        ],
        [
            "a64-pos-r159-recv-branching",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r159p2",
                [[bl, "rt_b_car"]],
                [
                    ['ldr-x', 16, 28, 224],
                    ['cmp-r', 16, 29],
                    [bcond, "ne", ".Lsng"],
                    ['ldr-x', 17, 28, 216],
                    ['stur-x', 17, 29, -64],
                    [movz, 16, 7, 0],
                    ['cmp-i', 17, 1],
                    [csel, 1, 1, 16, "gt"],
                    ['cmp-i', 17, 2],
                    [csel, 2, 2, 16, "gt"],
                    ['stp-off', 1, 2, 0, 0],
                    [b, ".Ldn"],
                    [lbl, ".Lsng"],
                    [movz, 3, 7, 0],
                    ['stp-off', 3, 3, 0, 0],
                    [lbl, ".Ldn"],
                    ['str-x', 31, 28, 224]
                ]
            )
        ],
        [
            "a64-pos-r159-recv-replaces-ptrs",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r159p3",
                [['ldr-x', 3, 29, 0], ['add-i', 10, 29, 0], [bl, "rt_b_car"]],
                [
                    ['ldp-off', 17, 16, 28, 27],
                    ['cmp-r', 16, 29],
                    [movz, 16, 7, 0],
                    ['ccmp-i', 17, 1, 4, "eq"],
                    [csel, 1, 1, 16, "gt"],
                    ['ccmp-i', 17, 2, 4, "gt"],
                    [csel, 2, 2, 16, "gt"],
                    ['str-x', 31, 28, 224],
                    ['mov-rr', 3, 0],
                    ['stp-off', 1, 2, 3, 0]
                ]
            )
        ],
        [
            "a64-pos-r159-deliver-nil",
            true,
            xav_a64_dump(
                "xfn_r159p4",
                [
                    [lbl, "xfn_r159p4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 0, 7, 0],
                    ['str-x', 31, 28, 224],
                    [b, "rt_unwind_return"]
                ]
            )
        ],
        [
            "a64-pos-r159-deliver-tail",
            true,
            xav_a64_dump(
                "xfn_r159p5",
                [
                    [lbl, "xfn_r159p5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 0, 1, 0],
                    [movz, 1, 2, 0],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, "rt_unwind_return"],
                    [movz, 16, 2, 0],
                    ['str-x', 16, 28, 216],
                    ['ldr-x', 16, 9, 8],
                    ['str-x', 16, 28, 224],
                    ['ldr-x', 16, 9, 0],
                    ['str-x', 16, 28, 208],
                    ['ldp-off', 29, 16, 9, 1],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16]
                ]
            )
        ],
        [
            "a64-pos-r159-recv-closure",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r159p7",
                [[bl, "rt_b_car"]],
                xav_a64_r159_recv(
                    nil,
                    [
                        ['ccmp-i', 17, 1, 4, "eq"],
                        [csel, 1, 1, 16, "gt"],
                        ['str-x', 31, 28, 224],
                        ['mov-rr', 0, 1],
                        [movz, 1, 0, 0],
                        [bl, "rt_call_clo"]
                    ]
                )
            )
        ],
        [
            "a64-pos-r159-sa-overwritten",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r159p6",
                [['adr-lbl', 11, ".Lj"], [bl, "rt_b_car"]],
                [[movz, 11, 0, 0], ['str-x', 0, 31, 0]]
            )
        ]
    ].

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

