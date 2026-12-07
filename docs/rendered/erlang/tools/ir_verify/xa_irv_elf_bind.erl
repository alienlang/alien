% [Alien pure view (erlang) | 15 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xav_elf_bind_bytes/2, xav_elf_encode/5, xav_elf_bind_form/4, xav_elf_bind_files/4]).

%% Read a small unsigned ELF field after its enclosing header has been bounds checked.
% local
% -spec xav_elf_le(string(), integer(), integer(), integer(), integer()) -> integer().
xav_elf_le(S, Off, N, I, Acc) ->
    case (I =:= N) of
        true -> Acc;
        false ->
            xav_elf_le(
                S,
                Off,
                N,
                al_wrap((I + 1)),
                (Acc bor al_wrap((al_at(S, al_wrap((Off + I))) bsl (al_wrap((8 * I)) band 63))))
            )
    end.

%% Read an ELF64 address or size restricted to 32 bits, without truncating hostile high words.
% local
% -spec xav_elf_small64(string(), integer()) -> integer().
xav_elf_small64(S, Off) ->
    case (xav_elf_le(S, al_wrap((Off + 4)), 4, 0, 0) =:= 0) of
        true -> xav_elf_le(S, Off, 4, 0, 0);
        false -> -1
    end.

%% Check a canonical fully file-backed PT_LOAD. Its end is bounded by the actual file length.
% local
% -spec xav_elf_load_p(string(), integer(), integer(), integer(), integer()) -> boolean().
xav_elf_load_p(S, Ph, Flags, Off, Size) ->
    Addr = al_wrap((4194304 + Off)),
    ((Size >= 0) andalso
        (Off =< al_len(S)) andalso
        (Size =< al_wrap((al_len(S) - Off))) andalso
        (xav_elf_le(S, Ph, 4, 0, 0) =:= 1) andalso
        (xav_elf_le(S, al_wrap((Ph + 4)), 4, 0, 0) =:= Flags) andalso
        (xav_elf_small64(S, al_wrap((Ph + 8))) =:= Off) andalso
        (xav_elf_small64(S, al_wrap((Ph + 16))) =:= Addr) andalso
        (xav_elf_small64(S, al_wrap((Ph + 24))) =:= Addr) andalso
        (xav_elf_small64(S, al_wrap((Ph + 32))) =:= Size) andalso
        (xav_elf_small64(S, al_wrap((Ph + 40))) =:= Size) andalso
        (xav_elf_small64(S, al_wrap((Ph + 48))) =:= 4096)).

%% Find text end and table-data start by parsing PT_LOAD. A zero pair denotes an unsupported layout.
% local
% -spec xav_elf_packed_layout(string()) -> {integer(), integer()}.
xav_elf_packed_layout(S) ->
    case ((al_len(S) >= 4096) andalso
        (al_len(S) =< 16777216) andalso
        (xav_elf_le(S, 0, 4, 0, 0) =:= 1179403647) andalso
        (xav_elf_le(S, 4, 4, 0, 0) =:= 65794) andalso
        (xav_elf_le(S, 16, 4, 0, 0) =:= 4063234) andalso
        (xav_elf_le(S, 20, 4, 0, 0) =:= 1) andalso
        (xav_elf_small64(S, 24) =:= 4194496) andalso
        (xav_elf_small64(S, 32) =:= 64) andalso
        (xav_elf_small64(S, 40) =:= 0) andalso
        (xav_elf_le(S, 48, 4, 0, 0) =:= 0) andalso
        (xav_elf_le(S, 52, 2, 0, 0) =:= 64) andalso
        (xav_elf_le(S, 54, 2, 0, 0) =:= 56) andalso
        (xav_elf_le(S, 56, 2, 0, 0) =:= 2) andalso
        (xav_elf_le(S, 58, 4, 0, 0) =:= 0) andalso
        (xav_elf_le(S, 62, 2, 0, 0) =:= 0)) of
        true ->
            TextEnd = xav_elf_small64(S, 96),
            DataOff = (al_wrap((TextEnd + 4095)) band -4096),
            DataSize = al_wrap((al_len(S) - DataOff)),
            case ((TextEnd > 192) andalso
                (DataSize >= 0) andalso
                ((DataSize band 7) =:= 0) andalso
                al_truthy(xav_elf_load_p(S, 64, 5, 0, TextEnd)) andalso
                al_truthy(xav_elf_load_p(S, 120, 6, DataOff, DataSize))) of
                true -> al_cons(TextEnd, DataOff);
                false -> al_cons(0, 0)
            end;
        false -> al_cons(0, 0)
    end.

%% Compare the exact mapped code and ordered table bytes, then reject changes in headers or padding too.
% -spec xav_elf_bind_bytes(string(), string()) -> string().
xav_elf_bind_bytes(Elf, Expected) ->
    Layout = xav_elf_packed_layout(Elf),
    Want = xav_elf_packed_layout(Expected),
    case (al_car(Layout) =:= 0) of
        true -> "unsupported ELF layout (expected closed packed x86-64 ELF)";
        false -> case (not (Layout =:= Want)) of
            true -> "ELF load ranges do not match re-encoded MIR";
            false -> case (not (al_sub(Elf, 192, al_car(Layout)) =:= al_sub(Expected, 192, al_car(Want)))) of
                true -> "ELF text differs from re-encoded MIR";
                false -> case (not (al_sub(Elf, al_cdr(Layout), al_len(Elf)) =:= al_sub(Expected, al_cdr(Want), al_len(Expected)))) of
                    true -> "ELF jump-table data differs from the MIR manifest";
                    false -> case (not (Elf =:= Expected)) of
                        true -> "ELF headers or padding differ from the canonical encoding";
                        false -> ""
                    end
                end
            end
        end
    end.

%% Restrict strings crossing the encoder subprocess boundary to printable ASCII (then escape quotes and backslashes).
% local
% -spec xav_elf_printable_p(string(), integer()) -> boolean().
xav_elf_printable_p(S, I) ->
    case (I =:= al_len(S)) of
        true -> true;
        false ->
            C = al_at(S, I),
            case (C >= 32) of
                true ->
                    case (C =< 126) of true -> xav_elf_printable_p(S, al_wrap((I + 1))); false -> nil end;
                false -> nil
            end
    end.

%% Check operands before serializing verified instructions back into the native reader.
% local
% -spec xav_elf_operands_p(list()) -> boolean().
xav_elf_operands_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            case (al_truthy(integerp(al_car(Xs))) orelse
                (is_list(al_car(Xs)) andalso al_truthy(xav_elf_printable_p(al_car(Xs), 0)))) of
                true ->
                    xav_elf_operands_p(al_cdr(Xs));
                false -> nil
            end
    end.

%% Collect code in reverse order. The synthetic entry alias must never shadow a verified code label.
% local
% -spec xav_elf_text_rev(list(), list()) -> any().
xav_elf_text_rev(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case (((Op =:= 0) andalso (xav_i1(Ins) =:= "_start")) orelse
                ((Op >= 46) andalso (Op =< 50)) orelse
                (not al_truthy(xav_elf_operands_p(al_cdr(Ins))))) of
                true -> nil;
                false -> xav_elf_text_rev(al_cdr(Insts), al_cons(Ins, Acc))
            end
    end.

%% Emit absolute 64-bit relocations in manifest order, including duplicated targets if present.
% local
% -spec xav_elf_slots_rev(list(), list()) -> list().
xav_elf_slots_rev(Slots, Acc) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> Acc;
        false -> xav_elf_slots_rev(al_cdr(Slots), al_cons([47, al_car(Slots)], Acc))
    end.

%% Emit only the validated table manifests, never take raw data instructions from the dump.
% local
% -spec xav_elf_tables_rev(list(), list()) -> list().
xav_elf_tables_rev(Tables, Acc) ->
    case (Tables =:= nil orelse Tables =:= []) of
        true -> Acc;
        false ->
            Jt = al_car(Tables),
            xav_elf_tables_rev(al_cdr(Tables), xav_elf_slots_rev(al_cdr(Jt), al_cons([0, al_car(Jt)], Acc)))
    end.

%% Reject table names or targets that cannot round trip through the encoder's reader.
% local
% -spec xav_elf_table_names_p(list()) -> boolean().
xav_elf_table_names_p(Tables) ->
    case (Tables =:= nil orelse Tables =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(xav_elf_operands_p(al_car(Tables))) of
                true ->
                    xav_elf_table_names_p(al_cdr(Tables));
                false -> nil
            end
    end.

%% Commit to the complete function list and every table; legacy entries lack a binding manifest.
% local
% -spec xav_elf_plan(list(), list(), list()) -> {boolean(), list(), list()}.
xav_elf_plan(Fns, CodeRev, DataRev) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> {values, true, lists:reverse(CodeRev), lists:reverse(DataRev)};
        false ->
            Fe = al_car(Fns),
            Code = xav_elf_text_rev(al_nth(4, Fe), CodeRev),
            case ((Code =:= nil orelse Code =:= []) orelse
                (not (xav_list_len(Fe) =:= 6)) orelse
                (not al_truthy(xav_elf_table_names_p(al_nth(5, Fe))))) of
                true -> {values, nil, nil, nil};
                false -> xav_elf_plan(al_cdr(Fns), Code, xav_elf_tables_rev(al_nth(5, Fe), DataRev))
            end
    end.

%% Invoke the same native encoder used by the exhaustive oracle check, without running the candidate ELF.
% !caps: (!fs !exec)
% -spec xav_elf_encode(string(), string(), list(), list(), string()) -> {boolean(), string()}.
xav_elf_encode(Comp, Td, Code, Data, Out) ->
    Cp = xav_path_join(Td, "elf-bind-code.aln"),
    Dp = xav_path_join(Td, "elf-bind-data.aln"),
    write_file(Cp, xav_fmt_ir_loop(Code, nil)),
    write_file(Dp, xav_fmt_ir_loop(Data, nil)),
    xav_run_cmd(
        [
            Comp,
            "--call",
            "xa-emit-elf-packed",
            "--aln-file-arg",
            Cp,
            "--aln-file-arg",
            Dp,
            "--args",
            "(0)",
            "--out-elf",
            Out
        ],
        "re-encode MIR"
    ).

%% Verify and re-encode the exact same parsed MIR, rejecting AIR-only dumps or unresolved external symbols.
% !caps: (!fs !exec)
% -spec xav_elf_bind_form(string(), any(), string(), string()) -> string().
xav_elf_bind_form(Elf, Form, Comp, Td) ->
    case (al_car(xav_elf_packed_layout(Elf)) =:= 0) of
        true -> "unsupported ELF layout (expected closed packed x86-64 ELF)";
        false -> case (not ((is_list(Form) andalso Form =/= []) andalso
            (xav_list_len(Form) =:= 5) andalso
            (xav_air_id(al_car(Form)) =:= "xa-air-mir-dump") andalso
            al_pairp(al_nth(4, Form)))) of
            true -> "ELF binding requires a nonempty x86-64 MIR dump";
            false -> {values, Ok, Msg, _Af, _Mf, _Mi} = xav_verify_air_form_rt(Form, xav_make_rt_tables_opts(true)),
            case (not al_truthy(Ok)) of
                true -> Msg;
                false ->
                    {values, Planned, Code, Data} = xav_elf_plan(al_nth(4, Form), [[0, "_start"]], nil),
                    case (not al_truthy(Planned)) of
                        true -> "MIR is not in the closed packed ELF profile";
                        false ->
                            Out = xav_path_join(Td, "elf-bind-expected"),
                            {values, Encoded, Why} = xav_elf_encode(Comp, Td, Code, Data, Out),
                            case al_truthy(Encoded) of
                                true -> xav_elf_bind_bytes(Elf, read_file(Out));
                                false -> Why
                            end
                    end
            end
        end
    end.

%% Parse a single dump snapshot and bind it to a single candidate snapshot; I/O or reader errors reject.
% !caps: (!fs !exec !try)
% -spec xav_elf_bind_files(string(), string(), string(), string()) -> string().
xav_elf_bind_files(ElfPath, MirPath, Comp, Td) ->
    R = al_try(fun() -> Forms = parse_lisp(read_file(MirPath)),
    case ((is_list(Forms) andalso Forms =/= []) andalso al_null(al_cdr(Forms))) of
        true -> xav_elf_bind_form(read_file(ElfPath), al_car(Forms), Comp, Td);
        false -> "expected exactly one MIR dump form"
    end end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> ("ELF binding error: " ++ al_str(al_at(R, 1)))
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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

