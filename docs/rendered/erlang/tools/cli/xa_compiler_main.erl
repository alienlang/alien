% [Alien pure view (erlang) | 22 fns, 1 structs | 6 effectful]
-module(alien_mod).
-export([xa_cli_main/0]).

%% Parsed dispatcher state: the `--call` name, reversed call arguments, output paths, `--raw` mode and first error.
-record(xacm_cli, {call, args_rev, out, out_elf, raw, err}).

%% The compiler entry points reachable through `--call` and their arities (every name `build/alien`, `alien-fuzz`,
%% `alien-ir-verify`, `alien-self-test`, the Makefile and the tests pass); entries are invoked by direct calls in
%% `xacm-invoke`, never as first-class closures.
% local
% -spec xacm_entries() -> list(any()).
xacm_entries() ->
    [
        al_cons("xa-compile-air-obj-cli", 0),
        al_cons("xa-acr-compile-a64-obj-cli", 0),
        al_cons("xa-acr-compile-x64-obj-cli", 0),
        al_cons("xa-obj-wasm-selftest-cli", 0),
        al_cons("xa-qs-min-cells", 0),
        al_cons("xa-compile-air-m4b-elf-packed", 1),
        al_cons("xa-compile-air-m4b-elf-o2", 1),
        al_cons("xa-compile-air-m4b-elf", 1),
        al_cons("xa-compile-air-m4b-elf-contracts", 1),
        al_cons("xa-compile-air-m4b-elf-contracts-o2", 1),
        al_cons("xa-compile-air-m4b-elf-full-prof", 8),
        al_cons("xa-compile-air-m4b-elf-dbg", 9),
        al_cons("xa-compile-air-m4b-elf-eval", 1),
        al_cons("xa-compile-air-a64-to-elf-packed", 1),
        al_cons("xa-compile-air-a64-to-elf-o2", 1),
        al_cons("xa-compile-air-a64-to-elf-full-prof", 8),
        al_cons("xa-compile-air-a64-elf-dbg", 9),
        al_cons("xa-acr-compile-elf-packed", 1),
        al_cons("xa-acr-compile-elf-rt-qos-packed", 1),
        al_cons("xa-acr-compile-elf-o2-packed", 1),
        al_cons("xa-acr-compile-elf-o2-rt-qos-packed", 1),
        al_cons("xa-acr-compile-elf-coop-packed", 1),
        al_cons("xa-acr-compile-elf-coop-rt-qos-packed", 1),
        al_cons("xa-acr-compile-elf-opts", 7),
        al_cons("xa-acr-compile-a64-elf-packed", 1),
        al_cons("xa-acr-compile-a64-elf-rt-qos-packed", 1),
        al_cons("xa-acr-compile-a64-elf-o2-packed", 1),
        al_cons("xa-acr-compile-a64-elf-o2-rt-qos-packed", 1),
        al_cons("xa-acr-compile-a64-elf-coop-packed", 1),
        al_cons("xa-acr-compile-a64-elf-coop-rt-qos-packed", 1),
        al_cons("xa-acr-compile-a64-elf-opts", 7),
        al_cons("xa-expand-program-source", 1),
        al_cons("xa-expand-program-source-cacheable", 1),
        al_cons("xa-expand-program", 1),
        al_cons("xa-expand-module-private-macros-source", 1),
        al_cons("xa-xao-macro-prelude-srcs", 1),
        al_cons("xa-xao-expand-unit", 3),
        al_cons("xa-xao-expand-unit-xme", 3),
        al_cons("xa-xao-iface", 1),
        al_cons("xa-xao-iface-with", 2),
        al_cons("xa-xao-iface-with-xme", 2),
        al_cons("xa-xao-iface-xme", 1),
        al_cons("xa-compile-xao-air-x64", 3),
        al_cons("xa-compile-xao-air-x64-xme", 3),
        al_cons("xa-compile-rt-xao-air-x64", 0),
        al_cons("xa-compile-stdlib-xao-air-x64", 0),
        al_cons("xa-compile-xao7-air-x64", 3),
        al_cons("xa-compile-xao7-air-x64-xme", 3),
        al_cons("xa-compile-rt-xao7-air-x64", 0),
        al_cons("xa-compile-stdlib-xao7-air-x64", 0),
        al_cons("xa-compile-xao-a64", 3),
        al_cons("xa-compile-xao-a64-xme", 3),
        al_cons("xa-compile-rt-xao-a64", 0),
        al_cons("xa-compile-stdlib-xao-a64", 0),
        al_cons("xa-compile-xao7-a64", 3),
        al_cons("xa-compile-xao7-a64-xme", 3),
        al_cons("xa-compile-rt-xao7-a64", 0),
        al_cons("xa-compile-stdlib-xao7-a64", 0),
        al_cons("xa-emit-air-text", 4),
        al_cons("xa-emit-air-l-text", 4),
        al_cons("xa-unix-daemon-serve-air", 1),
        al_cons("xa-dump-air-mir-to", 2),
        al_cons("xa-dump-air-m4b-mir-to", 2),
        al_cons("xa-dump-air-mir-o2-to", 2),
        al_cons("xa-check-enc-sizes", 1),
        al_cons("xa-assemble-raw-ir-elf", 1),
        al_cons("xa-emit-raw-ir-gas-to", 2),
        al_cons("xa-emit-gas", 3),
        al_cons("xa-emit-elf-packed", 3),
        al_cons("xa-gcd-run", 7),
        al_cons("xa-be-x64-stub-hoist", 4),
        al_cons("xa-peephole-o2", 1),
        al_cons("xa-peep-op-modifies-reg-p", 2)
    ].

%% Find the entry named `name`, or nil when `--call` names a function outside the table.
% local
% -spec xacm_find(list(any()), string()) -> any().
xacm_find(Es, Name) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Es)) =:= Name) of
            true -> al_car(Es);
            false -> xacm_find(al_cdr(Es), Name)
        end
    end.

%% Comma-separated list of every dispatchable entry name, for the unknown `--call` diagnostic.
% local
% -spec xacm_names(list(any()), string()) -> string().
xacm_names(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Acc;
        false ->
            xacm_names(
                al_cdr(Es),
                case (Acc =:= "") of
                    true -> al_car(al_car(Es));
                    false -> (Acc ++ ", " ++ al_car(al_car(Es)))
                end
            )
    end.

%% Trim leading and trailing spaces, tabs and carriage returns (the runtime manifest reader's whitespace set).
% local
% -spec xacm_trim(string()) -> string().
xacm_trim(S) ->
    N = al_len(S),
    B = xacm_trim_left(S, 0, N),
    E = xacm_trim_right(S, B, N),
    al_sub(S, B, E).

%% First index at or after `i` that is not manifest whitespace.
% local
% -spec xacm_trim_left(string(), integer(), integer()) -> integer().
xacm_trim_left(S, I, N) ->
    case ((I < N) andalso al_truthy(xacm_ws_p(al_at(S, I)))) of
        true -> xacm_trim_left(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Exclusive end index after dropping trailing manifest whitespace down to `b`.
% local
% -spec xacm_trim_right(string(), integer(), integer()) -> integer().
xacm_trim_right(S, B, E) ->
    case ((E > B) andalso al_truthy(xacm_ws_p(al_at(S, al_wrap((E - 1)))))) of
        true -> xacm_trim_right(S, B, al_wrap((E - 1)));
        false -> E
    end.

%% Space, tab or carriage return.
% local
% -spec xacm_ws_p(integer()) -> boolean().
xacm_ws_p(C) ->
    ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)).

%% Split manifest text on newlines into trimmed, non-empty, non-`#` file paths (rt_cli_aln_manifest_val rules).
% local
% -spec xacm_manifest_paths(string(), integer(), integer(), list(string())) -> list(string()).
xacm_manifest_paths(S, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = string_find(S, "\n", Pos),
            Eol = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Ln = xacm_trim(al_sub(S, Pos, Eol)),
            Keep = ((al_len(Ln) > 0) andalso (not (al_at(Ln, 0) =:= 35))),
            xacm_manifest_paths(
                S,
                al_wrap((Eol + 1)),
                N,
                case al_truthy(Keep) of
                    true -> al_cons(Ln, Acc);
                    false -> Acc
                end
            )
    end.

%% Parse every manifest file in order and concatenate their top-level forms into one list.
% local
% !caps: !fs-ro
% -spec xacm_manifest_forms(list(string()), list(any())) -> list(any()).
xacm_manifest_forms(Paths, Acc) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> lists:reverse(Acc);
        false -> xacm_manifest_forms(al_cdr(Paths), xacm_rev_onto(parse_lisp(read_file(al_car(Paths))), Acc))
    end.

%% Prepend the elements of `xs` onto `acc` in reverse order.
% local
% -spec xacm_rev_onto(list(any()), list(any())) -> list(any()).
xacm_rev_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xacm_rev_onto(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Runtime flags that take no value and that the compiler entry points read from argv themselves (or ignore).
% local
% -spec xacm_bool_flag_p(string()) -> boolean().
xacm_bool_flag_p(A) ->
    ((A =:= "--no-typecheck") orelse
        (A =:= "--strict-types") orelse
        (A =:= "--gc-stats") orelse
        (A =:= "--profile") orelse
        (A =:= "--profile-json")).

%% Runtime flags whose value the dispatcher skips (heap sizing is fixed when the object is linked).
% local
% -spec xacm_skip_val_flag_p(string()) -> boolean().
xacm_skip_val_flag_p(A) ->
    ((A =:= "--gc-size") orelse (A =:= "--gc-thresh") orelse (A =:= "-s")).

make_xacm_cli(Call, ArgsRev, Out, OutElf, Raw, Err) -> #xacm_cli{call = Call, args_rev = ArgsRev, out = Out, out_elf = OutElf, raw = Raw, err = Err}.
xacm_cli_p(X) -> is_record(X, xacm_cli).
xacm_cli_call(#xacm_cli{call = Val}) -> Val.
xacm_cli_with_call(Rec, Val) -> Rec#xacm_cli{call = Val}.
xacm_cli_args_rev(#xacm_cli{args_rev = Val}) -> Val.
xacm_cli_with_args_rev(Rec, Val) -> Rec#xacm_cli{args_rev = Val}.
xacm_cli_out(#xacm_cli{out = Val}) -> Val.
xacm_cli_with_out(Rec, Val) -> Rec#xacm_cli{out = Val}.
xacm_cli_out_elf(#xacm_cli{out_elf = Val}) -> Val.
xacm_cli_with_out_elf(Rec, Val) -> Rec#xacm_cli{out_elf = Val}.
xacm_cli_raw(#xacm_cli{raw = Val}) -> Val.
xacm_cli_with_raw(Rec, Val) -> Rec#xacm_cli{raw = Val}.
xacm_cli_err(#xacm_cli{err = Val}) -> Val.
xacm_cli_with_err(Rec, Val) -> Rec#xacm_cli{err = Val}.

%% Record a parse error (scanning stops at the first one).
% local
% -spec xacm_fail(xacm_cli(), string()) -> xacm_cli().
xacm_fail(C, Msg) ->
    xacm_cli_with_err(C, Msg).

%% Push one call argument.
% local
% -spec xacm_push(xacm_cli(), any()) -> xacm_cli().
xacm_push(C, V) ->
    xacm_cli_with_args_rev(C, al_cons(V, xacm_cli_args_rev(C))).

%% True when `v` is nil or a nil-terminated chain of pairs.
% local
% -spec xacm_proper_list_p(any()) -> boolean().
xacm_proper_list_p(V) ->
    case (V =:= nil orelse V =:= []) of
        true -> true;
        false -> case (is_list(V) andalso V =/= []) of
            true -> xacm_proper_list_p(al_cdr(V));
            false -> nil
        end
    end.

%% Unwrap `--args` like rt_cli_args_list: no forms push nothing, exactly one proper list pushes each of its elements
%% as a separate call argument, anything else fails closed before dispatch.
% local
% -spec xacm_push_args(xacm_cli(), string()) -> xacm_cli().
xacm_push_args(C, V) ->
    Forms = parse_lisp(V),
    case (Forms =:= nil orelse Forms =:= []) of
        true -> C;
        false -> case (al_null(al_cdr(Forms)) andalso al_truthy(xacm_proper_list_p(al_car(Forms)))) of
            true -> xacm_push_all(C, al_car(Forms));
            false -> xacm_fail(C, "invalid --args: expected exactly one proper list")
        end
    end.

%% Push every element of a parsed `--args` list as a separate call argument.
% local
% -spec xacm_push_all(xacm_cli(), any()) -> xacm_cli().
xacm_push_all(C, Vs) ->
    case (is_list(Vs) andalso Vs =/= []) of
        true -> xacm_push_all(xacm_push(C, al_car(Vs)), al_cdr(Vs));
        false -> C
    end.

%% Scan argv up to `--` the way the packed ELF runtime does, collecting the call, its arguments and the outputs.
% local
% !caps: !fs-ro
% -spec xacm_parse(list(string()), xacm_cli()) -> xacm_cli().
xacm_parse(Av, C) ->
    case ((Av =:= nil orelse Av =:= []) orelse
        (al_car(Av) =:= "--") orelse
        (not al_null(xacm_cli_err(C)))) of
        true -> C;
        false -> case al_truthy(xacm_bool_flag_p(al_car(Av))) of
            true -> xacm_parse(al_cdr(Av), C);
            false -> case (al_car(Av) =:= "--raw") of
                true -> xacm_parse(al_cdr(Av), xacm_cli_with_raw(C, 1));
                false -> case (al_car(Av) =:= "--format-program") of
                    true -> xacm_parse(al_cdr(Av), xacm_cli_with_raw(C, 2));
                    false -> case al_null(al_cdr(Av)) of
                        true -> xacm_fail(C, ("missing value for " ++ al_car(Av)));
                        false -> xacm_parse(al_cdr(al_cdr(Av)), xacm_parse_kv(al_car(Av), al_car(al_cdr(Av)), C))
                    end
                end
            end
        end
    end.

%% Apply one value-taking flag.
% local
% !caps: !fs-ro
% -spec xacm_parse_kv(string(), string(), xacm_cli()) -> xacm_cli().
xacm_parse_kv(A, V, C) ->
    case (A =:= "--call") of
        true -> xacm_cli_with_call(C, V);
        false -> case (A =:= "--out") of
            true -> xacm_cli_with_out(C, V);
            false -> case (A =:= "--out-elf") of
                true -> xacm_cli_with_out_elf(C, V);
                false -> case (A =:= "--aln-file-arg") of
                    true -> xacm_push(C, parse_lisp(read_file(V)));
                    false -> case (A =:= "--aln-manifest") of
                        true -> M = read_file(V),
                        xacm_push(C, xacm_manifest_forms(xacm_manifest_paths(M, 0, al_len(M), nil), nil));
                        false -> case ((A =:= "--file-arg") orelse (A =:= "--file-arg2")) of
                            true -> xacm_push(C, read_file(V));
                            false -> case (A =:= "--arg") of
                                true -> xacm_push(C, V);
                                false -> case (A =:= "--int-arg") of
                                    true -> xacm_push(C, string_to_number(V));
                                    false -> case (A =:= "--args") of
                                        true -> xacm_push_args(C, V);
                                        false -> case al_truthy(xacm_skip_val_flag_p(A)) of
                                            true -> C;
                                            false -> xacm_fail(C, ("unsupported flag for an object-built compiler: " ++ A))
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

%% Write the entry's result like rt_cli_emit_result: `--out-elf` (packed chunks or bytes, mode 0755), `--out` (0644),
%% else stdout; `--raw` prints strings verbatim and `--format-program` pretty-prints a form list.
% local
% !caps: (!io !fs)
% -spec xacm_emit(xacm_cli(), any()) -> integer().
xacm_emit(C, Res) ->
    Raw = xacm_cli_raw(C),
    Text = fun() -> case (Raw =:= 2) of
            true -> format_program(Res);
            false -> case ((Raw =:= 1) andalso is_list(Res)) of
                true -> Res;
                false -> format_sexp(Res)
            end
        end end,
    case (not al_null(xacm_cli_out_elf(C))) of
        true -> case is_list(Res) of
            true -> bytes_write_file(Res, xacm_cli_out_elf(C), 493);
            false -> xa_write_elf_raw(xacm_cli_out_elf(C), Res)
        end,
        0;
        false -> case (not al_null(xacm_cli_out(C))) of
            true -> bytes_write_file(Text(), xacm_cli_out(C), 420),
            0;
            false -> case ((Raw =:= 2) orelse ((Raw =:= 1) andalso is_list(Res))) of
                true -> write_stdout(Text()),
                0;
                false -> print(Text()),
                0
            end
        end
    end.

%% Call the named entry with the already arity-checked argument list `xs` (direct calls keep the module free of
%% escaping effectful closures, so no `!dyn` taint reaches the compiler's own funcalls).
% local
% !caps: (!io !fs !fs-ro !exec !net !try !jit)
% -spec xacm_invoke(string(), list(any())) -> any().
xacm_invoke(Name, Xs) ->
    case (Name =:= "xa-compile-air-obj-cli") of
        true -> xa_compile_air_obj_cli();
        false -> case (Name =:= "xa-acr-compile-a64-obj-cli") of
            true -> xa_acr_compile_a64_obj_cli();
            false -> case (Name =:= "xa-acr-compile-x64-obj-cli") of
                true -> xa_acr_compile_x64_obj_cli();
                false -> case (Name =:= "xa-obj-wasm-selftest-cli") of
                    true -> xa_obj_wasm_selftest_cli();
                    false -> case (Name =:= "xa-qs-min-cells") of
                        true -> xa_qs_min_cells();
                        false -> case (Name =:= "xa-compile-air-m4b-elf-packed") of
                            true -> xa_compile_air_m4b_elf_packed(al_nth(0, Xs));
                            false -> case (Name =:= "xa-compile-air-m4b-elf-o2") of
                                true -> xa_compile_air_m4b_elf_o2(al_nth(0, Xs));
                                false -> case (Name =:= "xa-compile-air-m4b-elf") of
                                    true -> xa_compile_air_m4b_elf(al_nth(0, Xs));
                                    false -> case (Name =:= "xa-compile-air-m4b-elf-contracts") of
                                        true -> xa_compile_air_m4b_elf_contracts(al_nth(0, Xs));
                                        false -> case (Name =:= "xa-compile-air-m4b-elf-contracts-o2") of
                                            true -> xa_compile_air_m4b_elf_contracts_o2(al_nth(0, Xs));
                                            false -> case (Name =:= "xa-compile-air-m4b-elf-full-prof") of
                                                true -> xa_compile_air_m4b_elf_full_prof(
                                                    al_nth(0, Xs),
                                                    al_nth(1, Xs),
                                                    al_nth(2, Xs),
                                                    al_nth(3, Xs),
                                                    al_nth(4, Xs),
                                                    al_nth(5, Xs),
                                                    al_nth(6, Xs),
                                                    al_nth(7, Xs)
                                                );
                                                false -> case (Name =:= "xa-compile-air-m4b-elf-dbg") of
                                                    true -> xa_compile_air_m4b_elf_dbg(
                                                        al_nth(0, Xs),
                                                        al_nth(1, Xs),
                                                        al_nth(2, Xs),
                                                        al_nth(3, Xs),
                                                        al_nth(4, Xs),
                                                        al_nth(5, Xs),
                                                        al_nth(6, Xs),
                                                        al_nth(7, Xs),
                                                        al_nth(8, Xs)
                                                    );
                                                    false -> case (Name =:= "xa-compile-air-m4b-elf-eval") of
                                                        true -> xa_compile_air_m4b_elf_eval(al_nth(0, Xs));
                                                        false -> case (Name =:= "xa-compile-air-a64-to-elf-packed") of
                                                            true -> xa_compile_air_a64_to_elf_packed(al_nth(0, Xs));
                                                            false -> case (Name =:= "xa-compile-air-a64-to-elf-o2") of
                                                                true -> xa_compile_air_a64_to_elf_o2(al_nth(0, Xs));
                                                                false -> case (Name =:= "xa-compile-air-a64-to-elf-full-prof") of
                                                                    true -> xa_compile_air_a64_to_elf_full_prof(
                                                                        al_nth(0, Xs),
                                                                        al_nth(1, Xs),
                                                                        al_nth(2, Xs),
                                                                        al_nth(3, Xs),
                                                                        al_nth(4, Xs),
                                                                        al_nth(5, Xs),
                                                                        al_nth(6, Xs),
                                                                        al_nth(7, Xs)
                                                                    );
                                                                    false -> case (Name =:= "xa-compile-air-a64-elf-dbg") of
                                                                        true -> xa_compile_air_a64_elf_dbg(
                                                                            al_nth(0, Xs),
                                                                            al_nth(1, Xs),
                                                                            al_nth(2, Xs),
                                                                            al_nth(3, Xs),
                                                                            al_nth(4, Xs),
                                                                            al_nth(5, Xs),
                                                                            al_nth(6, Xs),
                                                                            al_nth(7, Xs),
                                                                            al_nth(8, Xs)
                                                                        );
                                                                        false -> case (Name =:= "xa-acr-compile-elf-packed") of
                                                                            true -> xa_acr_compile_elf_packed(al_nth(0, Xs));
                                                                            false -> case (Name =:= "xa-acr-compile-elf-rt-qos-packed") of
                                                                                true -> xa_acr_compile_elf_rt_qos_packed(al_nth(0, Xs));
                                                                                false -> case (Name =:= "xa-acr-compile-elf-o2-packed") of
                                                                                    true -> xa_acr_compile_elf_o2_packed(al_nth(0, Xs));
                                                                                    false -> case (Name =:= "xa-acr-compile-elf-o2-rt-qos-packed") of
                                                                                        true -> xa_acr_compile_elf_o2_rt_qos_packed(al_nth(0, Xs));
                                                                                        false -> case (Name =:= "xa-acr-compile-elf-coop-packed") of
                                                                                            true -> xa_acr_compile_elf_coop_packed(al_nth(0, Xs));
                                                                                            false -> case (Name =:= "xa-acr-compile-elf-coop-rt-qos-packed") of
                                                                                                true -> xa_acr_compile_elf_coop_rt_qos_packed(al_nth(0, Xs));
                                                                                                false -> case (Name =:= "xa-acr-compile-elf-opts") of
                                                                                                    true -> xa_acr_compile_elf_opts(
                                                                                                        al_nth(0, Xs),
                                                                                                        al_nth(1, Xs),
                                                                                                        al_nth(2, Xs),
                                                                                                        al_nth(3, Xs),
                                                                                                        al_nth(4, Xs),
                                                                                                        al_nth(5, Xs),
                                                                                                        al_nth(6, Xs)
                                                                                                    );
                                                                                                    false -> case (Name =:= "xa-acr-compile-a64-elf-packed") of
                                                                                                        true -> xa_acr_compile_a64_elf_packed(al_nth(0, Xs));
                                                                                                        false -> case (Name =:= "xa-acr-compile-a64-elf-rt-qos-packed") of
                                                                                                            true -> xa_acr_compile_a64_elf_rt_qos_packed(al_nth(0, Xs));
                                                                                                            false -> case (Name =:= "xa-acr-compile-a64-elf-o2-packed") of
                                                                                                                true -> xa_acr_compile_a64_elf_o2_packed(al_nth(0, Xs));
                                                                                                                false -> case (Name =:= "xa-acr-compile-a64-elf-o2-rt-qos-packed") of
                                                                                                                    true -> xa_acr_compile_a64_elf_o2_rt_qos_packed(al_nth(0, Xs));
                                                                                                                    false -> case (Name =:= "xa-acr-compile-a64-elf-coop-packed") of
                                                                                                                        true -> xa_acr_compile_a64_elf_coop_packed(al_nth(0, Xs));
                                                                                                                        false -> case (Name =:= "xa-acr-compile-a64-elf-coop-rt-qos-packed") of
                                                                                                                            true -> xa_acr_compile_a64_elf_coop_rt_qos_packed(al_nth(0, Xs));
                                                                                                                            false -> case (Name =:= "xa-acr-compile-a64-elf-opts") of
                                                                                                                                true -> xa_acr_compile_a64_elf_opts(
                                                                                                                                    al_nth(0, Xs),
                                                                                                                                    al_nth(1, Xs),
                                                                                                                                    al_nth(2, Xs),
                                                                                                                                    al_nth(3, Xs),
                                                                                                                                    al_nth(4, Xs),
                                                                                                                                    al_nth(5, Xs),
                                                                                                                                    al_nth(6, Xs)
                                                                                                                                );
                                                                                                                                false -> case (Name =:= "xa-expand-program-source") of
                                                                                                                                    true -> xa_expand_program_source(al_nth(0, Xs));
                                                                                                                                    false -> case (Name =:= "xa-expand-program-source-cacheable") of
                                                                                                                                        true -> xa_expand_program_source_cacheable(al_nth(0, Xs));
                                                                                                                                        false -> case (Name =:= "xa-expand-program") of
                                                                                                                                            true -> xa_expand_program(al_nth(0, Xs));
                                                                                                                                            false -> case (Name =:= "xa-expand-module-private-macros-source") of
                                                                                                                                                true -> xa_expand_module_private_macros_source(al_nth(0, Xs));
                                                                                                                                                false -> case (Name =:= "xa-xao-macro-prelude-srcs") of
                                                                                                                                                    true -> xa_xao_macro_prelude_srcs(al_nth(0, Xs));
                                                                                                                                                    false -> case (Name =:= "xa-xao-expand-unit") of
                                                                                                                                                        true -> xa_xao_expand_unit(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                        false -> case (Name =:= "xa-xao-expand-unit-xme") of
                                                                                                                                                            true -> xa_xao_expand_unit_xme(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                            false -> case (Name =:= "xa-xao-iface") of
                                                                                                                                                                true -> xa_xao_iface(al_nth(0, Xs));
                                                                                                                                                                false -> case (Name =:= "xa-xao-iface-with") of
                                                                                                                                                                    true -> xa_xao_iface_with(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                    false -> case (Name =:= "xa-xao-iface-with-xme") of
                                                                                                                                                                        true -> xa_xao_iface_with_xme(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                        false -> case (Name =:= "xa-xao-iface-xme") of
                                                                                                                                                                            true -> xa_xao_iface_xme(al_nth(0, Xs));
                                                                                                                                                                            false -> case (Name =:= "xa-compile-xao-air-x64") of
                                                                                                                                                                                true -> xa_compile_xao_air_x64(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                false -> case (Name =:= "xa-compile-xao-air-x64-xme") of
                                                                                                                                                                                    true -> xa_compile_xao_air_x64_xme(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                    false -> case (Name =:= "xa-compile-rt-xao-air-x64") of
                                                                                                                                                                                        true -> xa_compile_rt_xao_air_x64();
                                                                                                                                                                                        false -> case (Name =:= "xa-compile-stdlib-xao-air-x64") of
                                                                                                                                                                                            true -> xa_compile_stdlib_xao_air_x64();
                                                                                                                                                                                            false -> case (Name =:= "xa-compile-xao7-air-x64") of
                                                                                                                                                                                                true -> xa_compile_xao7_air_x64(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                false -> case (Name =:= "xa-compile-xao7-air-x64-xme") of
                                                                                                                                                                                                    true -> xa_compile_xao7_air_x64_xme(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                    false -> case (Name =:= "xa-compile-rt-xao7-air-x64") of
                                                                                                                                                                                                        true -> xa_compile_rt_xao7_air_x64();
                                                                                                                                                                                                        false -> case (Name =:= "xa-compile-stdlib-xao7-air-x64") of
                                                                                                                                                                                                            true -> xa_compile_stdlib_xao7_air_x64();
                                                                                                                                                                                                            false -> case (Name =:= "xa-compile-xao-a64") of
                                                                                                                                                                                                                true -> xa_compile_xao_a64(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                                false -> case (Name =:= "xa-compile-xao-a64-xme") of
                                                                                                                                                                                                                    true -> xa_compile_xao_a64_xme(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                                    false -> case (Name =:= "xa-compile-rt-xao-a64") of
                                                                                                                                                                                                                        true -> xa_compile_rt_xao_a64();
                                                                                                                                                                                                                        false -> case (Name =:= "xa-compile-stdlib-xao-a64") of
                                                                                                                                                                                                                            true -> xa_compile_stdlib_xao_a64();
                                                                                                                                                                                                                            false -> case (Name =:= "xa-compile-xao7-a64") of
                                                                                                                                                                                                                                true -> xa_compile_xao7_a64(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                                                false -> case (Name =:= "xa-compile-xao7-a64-xme") of
                                                                                                                                                                                                                                    true -> xa_compile_xao7_a64_xme(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                                                    false -> case (Name =:= "xa-compile-rt-xao7-a64") of
                                                                                                                                                                                                                                        true -> xa_compile_rt_xao7_a64();
                                                                                                                                                                                                                                        false -> case (Name =:= "xa-compile-stdlib-xao7-a64") of
                                                                                                                                                                                                                                            true -> xa_compile_stdlib_xao7_a64();
                                                                                                                                                                                                                                            false -> case (Name =:= "xa-emit-air-text") of
                                                                                                                                                                                                                                                true -> xa_emit_air_text(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs), al_nth(3, Xs));
                                                                                                                                                                                                                                                false -> case (Name =:= "xa-emit-air-l-text") of
                                                                                                                                                                                                                                                    true -> xa_emit_air_l_text(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs), al_nth(3, Xs));
                                                                                                                                                                                                                                                    false -> case (Name =:= "xa-unix-daemon-serve-air") of
                                                                                                                                                                                                                                                        true -> xa_unix_daemon_serve_air(al_nth(0, Xs));
                                                                                                                                                                                                                                                        false -> case (Name =:= "xa-dump-air-mir-to") of
                                                                                                                                                                                                                                                            true -> xa_dump_air_mir_to(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                                                                                                            false -> case (Name =:= "xa-dump-air-m4b-mir-to") of
                                                                                                                                                                                                                                                                true -> xa_dump_air_m4b_mir_to(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                                                                                                                false -> case (Name =:= "xa-dump-air-mir-o2-to") of
                                                                                                                                                                                                                                                                    true -> xa_dump_air_mir_o2_to(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                                                                                                                    false -> case (Name =:= "xa-check-enc-sizes") of
                                                                                                                                                                                                                                                                        true -> xa_check_enc_sizes(al_nth(0, Xs));
                                                                                                                                                                                                                                                                        false -> case (Name =:= "xa-assemble-raw-ir-elf") of
                                                                                                                                                                                                                                                                            true -> xa_assemble_raw_ir_elf(al_nth(0, Xs));
                                                                                                                                                                                                                                                                            false -> case (Name =:= "xa-emit-raw-ir-gas-to") of
                                                                                                                                                                                                                                                                                true -> xa_emit_raw_ir_gas_to(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                                                                                                                                false -> case (Name =:= "xa-emit-gas") of
                                                                                                                                                                                                                                                                                    true -> xa_emit_gas(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                                                                                                    false -> case (Name =:= "xa-emit-elf-packed") of
                                                                                                                                                                                                                                                                                        true -> xa_emit_elf_packed(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs));
                                                                                                                                                                                                                                                                                        false -> case (Name =:= "xa-gcd-run") of
                                                                                                                                                                                                                                                                                            true -> xa_gcd_run(
                                                                                                                                                                                                                                                                                                al_nth(0, Xs),
                                                                                                                                                                                                                                                                                                al_nth(1, Xs),
                                                                                                                                                                                                                                                                                                al_nth(2, Xs),
                                                                                                                                                                                                                                                                                                al_nth(3, Xs),
                                                                                                                                                                                                                                                                                                al_nth(4, Xs),
                                                                                                                                                                                                                                                                                                al_nth(5, Xs),
                                                                                                                                                                                                                                                                                                al_nth(6, Xs)
                                                                                                                                                                                                                                                                                            );
                                                                                                                                                                                                                                                                                            false -> case (Name =:= "xa-be-x64-stub-hoist") of
                                                                                                                                                                                                                                                                                                true -> xa_be_x64_stub_hoist(al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs), al_nth(3, Xs));
                                                                                                                                                                                                                                                                                                false -> case (Name =:= "xa-peephole-o2") of
                                                                                                                                                                                                                                                                                                    true -> xa_peephole_o2(al_nth(0, Xs));
                                                                                                                                                                                                                                                                                                    false -> case (Name =:= "xa-peep-op-modifies-reg-p") of
                                                                                                                                                                                                                                                                                                        true -> xa_peep_op_modifies_reg_p(al_nth(0, Xs), al_nth(1, Xs));
                                                                                                                                                                                                                                                                                                        false -> error(("alien-compiler: no dispatch for " ++ Name))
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

%% C `main` of object-built compilers: dispatch `--call <fn>` with the packed ELF runtime's argument conventions.
% !caps: (!io !fs !fs-ro !exec !net !try !jit)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    Av = sys_argv(),
    C = xacm_parse(
        case (is_list(Av) andalso Av =/= []) of
            true -> al_cdr(Av);
            false -> nil
        end,
        make_xacm_cli(nil, nil, nil, nil, 0, nil)
    ),
    case (not al_null(xacm_cli_err(C))) of
        true -> error(("alien-compiler: " ++ xacm_cli_err(C)));
        false -> case al_null(xacm_cli_call(C)) of
            true -> error("alien-compiler: missing --call <fn> (object-built compiler; see tools/cli/xa_compiler_main.aln)");
            false -> E = xacm_find(xacm_entries(), xacm_cli_call(C)),
            case (E =:= nil orelse E =:= []) of
                true -> error(("alien-compiler: --call " ++ xacm_cli_call(C) ++ " is not dispatchable from an object-built compiler" ++ " (supported: " ++ xacm_names(xacm_entries(), "") ++ ")"));
                false ->
                    Xs = lists:reverse(xacm_cli_args_rev(C)),
                    case (not (al_len(Xs) =:= al_cdr(E))) of
                        true -> error(("alien-compiler: --call " ++ al_car(E) ++ " expects " ++ al_str(al_cdr(E)) ++ " argument(s), got " ++ al_str(al_len(Xs))));
                        false -> xacm_emit(C, xacm_invoke(al_car(E), Xs))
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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

