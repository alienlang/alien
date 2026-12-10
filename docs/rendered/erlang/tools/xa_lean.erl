% [Alien pure view (erlang) | 15 fns, 0 structs | 7 effectful]
% effects: sys-exec=3
-module(alien_mod).
-export([xal_run_self_test_in/2, xal_run_self_test/1, xal_print_help/0, xal_default_opts/0, xal_take_str/4, xal_parse_jobs_str/1, xal_take_jobs/2, xal_parse_args_loop/2, xal_format_stats/4, xal_run_extract_file/1, xa_cli_main/0]).

%% Count CPUs visible to this process, not the caller's OpenMP thread request. Fall back to serial if unknown.
% local
% !caps: (!fs-ro !exec)
% -spec xal_st_cpus() -> integer().
xal_st_cpus() ->
    case (not al_truthy(xal_executable_p("/usr/bin/nproc"))) of
        true -> 1;
        false ->
            Ex = sys_exec(["/bin/sh", "-c", "unset OMP_NUM_THREADS OMP_THREAD_LIMIT; exec /usr/bin/nproc"], ""),
            Raw = xal_trim_right(al_nth(1, Ex)),
            Nbytes = al_len(Raw),
            case ((al_car(Ex) =:= 0) andalso
                (Nbytes > 0) andalso
                (Nbytes =< 9) andalso
                al_truthy(xal_all_digits(Raw, 0, Nbytes))) of
                true ->
                    N = al_int(Raw),
                    case (N > 0) of
                        true -> N;
                        false -> 1
                    end;
                false -> 1
            end
    end.

%% Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_run_self_test_in(#{string() => any()}, string()) -> integer().
xal_run_self_test_in(Opts, TmpDir) ->
    T0 = sys_time_ns(),
    LeanBin = xal_resolve_lean(al_map_get_or(Opts, "lean", nil)),
    Cpus = case (LeanBin =:= nil orelse LeanBin =:= []) of
        true -> 1;
        false -> xal_st_cpus()
    end,
    Cap = case (Cpus >= 48) of
        true -> 16;
        false -> 8
    end,
    Njobs = xal_min2(Cpus, xal_min2(Cap, al_map_get_or(Opts, "jobs", 12))),
    Threads = xal_min2(3, al_wrap(al_div(xal_min2(24, Cpus), Njobs))),
    PreOk = case al_truthy(xal_st_prelude_opaque()) of
        true ->
            case al_truthy(xal_st_t18c_lean_erasure()) of true -> xal_st_mv_boxing(); false -> nil end;
        false -> nil
    end,
    Res = case al_truthy(PreOk) of
        true -> xal_run_self_test_suites(LeanBin, TmpDir, Njobs, Threads);
        false -> al_cons(nil, 0)
    end,
    AllOk = al_car(Res),
    Skips = al_cdr(Res),
    Ms = xal_format_ms((sys_time_ns() - T0)),
    print(
        ("SELF-TEST " ++ case (not al_truthy(AllOk)) of
            true -> "FAILED";
            false -> case (Skips > 0) of
                true -> ("PASSED WITH " ++ al_str(Skips) ++ " SKIPPED CHECKS (suite-level; lean not found; not counted as PASS)");
                false -> "ALL PASSED"
            end
        end ++ " in " ++ Ms ++ " ms")
    ),
    case al_truthy(AllOk) of
        true -> 0;
        false -> 1
    end.

%% Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally.
% !caps: (!io !fs !exec !actors !try)
xal_run_self_test(Opts) ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-lean-test.XXXXXXXX"
        ],
        ""
    ),
    TmpDir = xal_trim_right(al_nth(1, Ex)),
    case ((not (al_car(Ex) =:= 0)) orelse (al_len(TmpDir) =:= 0)) of
        true -> xal_err("could not create private Lean self-test directory");
        false ->
            Result = al_try(fun() -> xal_run_self_test_in(Opts, TmpDir) end),
            Cleanup = sys_exec(["/usr/bin/rm", "-rf", "--", TmpDir], ""),
            case (not (al_car(Cleanup) =:= 0)) of
                true -> xal_err("could not remove private Lean self-test directory");
                false -> case (al_at(Result, 0) =:= ok) of
                    true -> al_at(Result, 1);
                    false -> xal_err(("Lean self-test failed: " ++ format_sexp(al_at(Result, 1))))
                end
            end
    end.

%% Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0.
% !caps: !io
xal_print_help() ->
    print("Alien -> Lean 4 Mechanized Pure AST Extractor"),
    print(""),
    print("Usage: alien-lean [options]"),
    print("  --file <in.aln>      Input pure Alien source file to translate"),
    print("  --out <out.lean>     Output Lean 4 file path (default: stdout)"),
    print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)"),
    print("  --roots <a,b,...>    Extract only these definitions and their callees (module-qualified names optional)"),
    print("  --emit-prelude       Emit standalone shared AlienPrelude.lean module"),
    print("  --import-prelude     Import shared AlienPrelude instead of inlining the prelude"),
    print("  --lean <path>        Explicit lean4 binary path for --self-test"),
    print("  --jobs <N>           Requested Lean workers for --self-test (1..16; capped at 8 on narrower hosts)"),
    print("  --stats              Print LEAN stats line"),
    print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)"),
    print("  --help, -h           Show this help message"),
    0.

%% Default to a wide-host worker request; execution applies the affinity and thread caps.
% -spec xal_default_opts() -> #{string() => any()}.
xal_default_opts() ->
    al_put(al_put(#{}, "module", "AlienExtracted"), "jobs", 12).

%% Consumes a required string argument following a CLI flag and resumes argument parsing.
% -spec xal_take_str(string(), xal_strlist(), #{string() => any()}, string()) -> xal_respair().
xal_take_str(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag));
        false -> xal_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, al_car(Rest)))
    end.

%% Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`.
% -spec xal_parse_jobs_str(string()) -> any().
xal_parse_jobs_str(S) ->
    N = al_len(S),
    case ((N =:= 0) orelse (not al_truthy(xal_all_digits(S, 0, N)))) of
        true -> nil;
        false ->
            V = al_int(S),
            case ((V >= 1) andalso (V =< 16)) of
                true -> al_wrap((0 + V));
                false -> nil
            end
    end.

%% Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values.
% -spec xal_take_jobs(xal_strlist(), #{string() => any()}) -> xal_respair().
xal_take_jobs(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> [nil | al_cons("missing value for --jobs", 2)];
        false ->
            V = xal_parse_jobs_str(al_car(Rest)),
            case (V =:= nil orelse V =:= []) of
                true -> [nil | al_cons(("invalid --jobs value (expected integer 1..16): " ++ al_car(Rest)), 2)];
                false -> xal_parse_args_loop(al_cdr(Rest), al_put(Opts, "jobs", V))
            end
    end.

%% Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic.
% -spec xal_parse_args_loop(xal_strlist(), #{string() => any()}) -> xal_respair().
xal_parse_args_loop(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Opts);
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xal_parse_args_loop(Rest, al_put(Opts, "help", true));
                false -> case (A =:= "--file") of
                    true -> xal_take_str(A, Rest, Opts, "file");
                    false -> case (A =:= "--out") of
                        true -> xal_take_str(A, Rest, Opts, "out");
                        false -> case (A =:= "--module") of
                            true -> xal_take_str(A, Rest, Opts, "module");
                            false -> case (A =:= "--roots") of
                                true -> xal_take_str(A, Rest, Opts, "roots");
                                false -> case (A =:= "--emit-prelude") of
                                    true -> xal_parse_args_loop(Rest, al_put(Opts, "emit-prelude", true));
                                    false -> case (A =:= "--import-prelude") of
                                        true -> xal_parse_args_loop(Rest, al_put(Opts, "import-prelude", true));
                                        false -> case (A =:= "--lean") of
                                            true -> xal_take_str(A, Rest, Opts, "lean");
                                            false -> case (A =:= "--jobs") of
                                                true -> xal_take_jobs(Rest, Opts);
                                                false -> case (A =:= "--stats") of
                                                    true -> xal_parse_args_loop(Rest, al_put(Opts, "stats", true));
                                                    false -> case (A =:= "--self-test") of
                                                        true -> xal_parse_args_loop(Rest, al_put(Opts, "self-test", true));
                                                        false -> case (A =:= "--") of
                                                            true -> al_cons(true, Opts);
                                                            false -> al_cons(nil, ("unknown argument: " ++ A))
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

%% Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`.
xal_format_stats(Dcnt, PureOk, Lcnt, Ms) ->
    ("LEAN defuns=" ++ al_str(Dcnt) ++ " pure_ok=" ++ case al_truthy(PureOk) of
    true -> "t";
    false -> "nil"
end ++ " lean_lines=" ++ al_str(Lcnt) ++ " ms=" ++ al_str(Ms)).

%% Splits a `--roots` value at commas, dropping empty segments.
% local
% -spec xal_split_commas(string(), integer(), integer(), list(string())) -> list(string()).
xal_split_commas(S, I, Start, Acc) ->
    case (I =:= al_len(S)) of
        true -> lists:reverse(case (I > Start) of
    true -> al_cons(al_sub(S, Start, I), Acc);
    false -> Acc
end);
        false -> case (al_at(S, I) =:= 44) of
            true -> xal_split_commas(
                S,
                al_wrap((I + 1)),
                al_wrap((I + 1)),
                case (I > Start) of
                    true -> al_cons(al_sub(S, Start, I), Acc);
                    false -> Acc
                end
            );
            false -> xal_split_commas(S, al_wrap((I + 1)), Start, Acc)
        end
    end.

%% Parses for `--roots` slicing: the f64 check runs now, the non-UTF-8 check after pruning (xal-roots-prune).
% local
% -spec xal_parse_lisp_for_roots(string()) -> xal_respair().
xal_parse_lisp_for_roots(Src) ->
    R = al_try_parse_lisp(Src),
    case (not (al_at(R, 0) =:= ok)) of
        true -> al_cons(nil, ("parse error: " ++ al_str(al_at(R, 1))));
        false -> case al_truthy(xal_has_f64_p([al_at(R, 1)])) of
            true -> al_cons(nil, "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)");
            false -> al_cons(true, al_at(R, 1))
        end
    end.

%% Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats.
% !caps: (!io !fs)
% -spec xal_run_extract_file(#{string() => any()}) -> integer().
xal_run_extract_file(Opts) ->
    InPath = al_map_get_or(Opts, "file", nil),
    case (InPath =:= nil orelse InPath =:= []) of
        true -> xal_err("missing --file <in.aln> (or pass --self-test / --help)");
        false -> case (not al_truthy(xal_regular_file_p(InPath))) of
            true -> xal_err(("input file not found: " ++ InPath));
            false -> T0 = sys_time_ns(),
            RootsS = al_map_get_or(Opts, "roots", nil),
            Roots = case (RootsS =:= nil orelse RootsS =:= []) of
                true -> nil;
                false -> xal_split_commas(RootsS, 0, 0, nil)
            end,
            Src = read_file(InPath),
            Pres = case ((not (RootsS =:= nil orelse RootsS =:= [])) andalso (Roots =:= nil orelse Roots =:= [])) of
                true -> al_cons(nil, "--roots needs at least one name");
                false -> case (Roots =:= nil orelse Roots =:= []) of
                    true -> xal_parse_lisp_guarded(Src);
                    false -> xal_parse_lisp_for_roots(Src)
                end
            end,
            case al_null(al_car(Pres)) of
                true -> xal_err(("parse error in " ++ InPath ++ ": " ++ al_cdr(Pres)));
                false ->
                    ModName = al_map_get_or(Opts, "module", "AlienExtracted"),
                    OutPath = al_map_get_or(Opts, "out", nil),
                    WantStats = al_map_get_or(Opts, "stats", nil),
                    {values, Ok, Res, Dcnt, Lcnt} = xal_translate_program_roots(
                        xal_t18c_lean_erase_forms(al_cdr(Pres), nil),
                        ModName,
                        case al_truthy(maps:get("import-prelude", Opts, nil)) of
                            true -> open;
                            false -> nil
                        end,
                        Roots
                    ),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> xal_err(Res);
                        false ->
                            Ms = xal_ms_since(T0),
                            StLine = xal_format_stats(Dcnt, true, Lcnt, Ms),
                            case (not (OutPath =:= nil orelse OutPath =:= [])) of
                                true ->
                                    write_file(OutPath, Res),
                                    case al_truthy(WantStats) of
                                        true -> print(StLine);
                                        false -> nil
                                    end;
                                false ->
                                    xal_write_stdout(Res),
                                    case al_truthy(WantStats) of
                                        true -> xal_write_stderr((StLine ++ "\n"));
                                        false -> nil
                                    end
                            end,
                            0
                    end
            end
        end
    end.

%% Emits the standalone shared AlienPrelude.lean module to `--out` or stdout.
% local
% !caps: (!io !fs)
% -spec xal_run_emit_prelude(#{string() => any()}) -> integer().
xal_run_emit_prelude(Opts) ->
    OutPath = al_map_get_or(Opts, "out", nil),
    Res = xal_emit_prelude_standalone(),
    case (not (OutPath =:= nil orelse OutPath =:= [])) of
        true -> write_file(OutPath, Res);
        false -> xal_write_stdout(Res)
    end,
    0.

%% Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, `--emit-prelude`, and single-file Lean 4 extraction.
% !caps: (!io !fs !exec !actors !try)
xa_cli_main() ->
    Argv = sys_argv(),
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    case (Args =:= nil orelse Args =:= []) of
        true -> xal_err("no arguments given (use --help for usage)");
        false ->
            Pres = xal_parse_args_loop(Args, xal_default_opts()),
            case al_null(al_car(Pres)) of
                true ->
                    case al_pairp(al_cdr(Pres)) of
                        true -> xal_err_code(al_car(al_cdr(Pres)), al_cdr(al_cdr(Pres)));
                        false -> xal_err(al_cdr(Pres))
                    end;
                false ->
                    Opts = al_cdr(Pres),
                    case al_truthy(maps:get("help", Opts, nil)) of
                        true -> xal_print_help();
                        false -> case al_truthy(maps:get("self-test", Opts, nil)) of
                            true -> xal_run_self_test(Opts);
                            false -> case al_truthy(maps:get("emit-prelude", Opts, nil)) of
                                true -> xal_run_emit_prelude(Opts);
                                false -> xal_run_extract_file(Opts)
                            end
                        end
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

