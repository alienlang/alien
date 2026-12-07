% [Alien pure view (erlang) | 8 fns, 0 structs | 2 effectful]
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
    case (not (ErrRet =:= "")) of
        true -> ErrRet;
        false -> case (not (ErrCount =:= "")) of
            true -> ErrCount;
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

