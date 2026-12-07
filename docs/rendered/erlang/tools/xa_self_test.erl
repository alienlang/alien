% [Alien pure view (erlang) | 53 fns, 0 structs | 24 effectful]
% effects: sys-exec=7, spawn=1
-module(alien_mod).
-export([xat_all_digits/3, xat_parse_only/2, xat_parse_jobs/2, xat_int_in_list/2, xat_parse_phases_loop/2, xat_parse_phases/2, xat_parse_args_loop/2, xat_parse_args/1, xat_mktemp_dir/1, xat_darwin_phase/3, xat_run_phase_n/4, xat_total_phases/0, xat_all_phase_nums/0, xat_order_phase_deps/2, xat_selected_phases/1, xat_print_skips_loop/3, xat_skip_count/1, xat_run_phase_list/8, xat_print_fails/1, xat_flatten_str_loop/4, xat_strip_cr_loop/4, xat_flatten_fail/1, xat_map_flatten_fails/2, xat_write_worker_outs/6, xat_cleanup_and_finish_cfg/4, xat_cleanup_and_finish/3, xat_build_worker_base_args/1, xat_lpt_phase_buckets/0, xat_filter_lpt_buckets/2, xat_canonical_specs_22/0, xat_unified_worker/10, xat_unified_spawn_workers/9, xat_phase_crash_msg/2, xat_unified_fail_queued/4, xat_unified_pool_loop/6, xat_strip_one_nl/1, xat_append_skip_file/2, xat_split_lines_loop/4, xat_valid_uint_p/1, xat_filter_nonempty/2, xat_parse_summary_file/1, xat_aggregate_buckets_sb/9, xat_aggregate_buckets/8, xat_run_parallel_phases/2, xat_usage_line/0, xat_main_run/2, xat_self_dir/0, xat_join_or_empty/2, xat_resolve_default/4, xat_resolve_defaults/1, xat_cookie_ok/0, xat_selected_has_6/1, xa_cli_main/0]).

%% Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
%% Check that a CLI argument string consists solely of ASCII decimal digits.
xat_all_digits(S, Idx, N) ->
    case (Idx >= N) of
        true -> true;
        false -> case ((al_at(S, Idx) >= 48) andalso (al_at(S, Idx) =< 57)) of
            true -> xat_all_digits(S, al_wrap((Idx + 1)), N);
            false -> nil
        end
    end.

%% Validate and store `--only N` (strictly 0..23).
xat_parse_only(Cfg, V) ->
    case ((al_len(V) > 0) andalso
        (al_len(V) =< 2) andalso
        al_truthy(xat_all_digits(V, 0, al_len(V))) andalso
        (al_int(V) < 24)) of
        true -> al_put(Cfg, "only", al_int(V));
        false -> al_put(Cfg, "bad-arg", ("--only expects a phase number 0..23, got '" ++ xat_trunc(V, 40) ++ "'"))
    end.

%% Validate and store `--jobs N` (strictly 1..64).
xat_parse_jobs(Cfg, V) ->
    case ((al_len(V) > 0) andalso (al_len(V) =< 2) andalso al_truthy(xat_all_digits(V, 0, al_len(V)))) of
        true ->
            N = al_int(V),
            case ((N >= 1) andalso (N =< 64)) of
                true -> al_put(Cfg, "jobs", N);
                false -> al_put(Cfg, "bad-arg", ("--jobs expects an integer 1..64, got '" ++ xat_trunc(V, 40) ++ "'"))
            end;
        false -> al_put(Cfg, "bad-arg", ("--jobs expects an integer 1..64, got '" ++ xat_trunc(V, 40) ++ "'"))
    end.

%% Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks).
xat_int_in_list(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xat_int_in_list(X, al_cdr(Xs))
        end
    end.

%% Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers.
xat_parse_phases_loop(S, Acc) ->
    C = string_find(S, ",", 0),
    Tok = case (C < 0) of
        true -> S;
        false -> al_sub(S, 0, C)
    end,
    case (not ((al_len(Tok) > 0) andalso
        (al_len(Tok) =< 2) andalso
        al_truthy(xat_all_digits(Tok, 0, al_len(Tok))) andalso
        (al_int(Tok) < 24))) of
        true -> [("--phases expects comma-separated numbers 0..23, got '" ++ xat_trunc(S, 40) ++ "'")];
        false ->
            P = al_int(Tok),
            case al_truthy(xat_int_in_list(P, Acc)) of
                true -> [("--phases contains duplicate phase " ++ al_str(P))];
                false -> case (C < 0) of
                    true -> al_cons(nil, lists:reverse(al_cons(P, Acc)));
                    false -> xat_parse_phases_loop(al_sub(S, al_wrap((C + 1)), al_len(S)), al_cons(P, Acc))
                end
            end
    end.

%% Parse `--phases LIST` into the config map or record a `bad-arg` usage error.
xat_parse_phases(Cfg, V) ->
    Res = xat_parse_phases_loop(V, nil),
    case (not al_null(al_car(Res))) of
        true -> al_put(Cfg, "bad-arg", al_car(Res));
        false -> al_put(Cfg, "phases", al_cdr(Res))
    end.

%% Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.).
xat_parse_args_loop(Args, Cfg) ->
    case ((Args =:= nil orelse Args =:= []) orelse al_truthy(maps:get("bad-arg", Cfg, nil))) of
        true -> Cfg;
        false ->
            A = al_car(Args),
            Rem = al_cdr(Args),
            case (al_truthy(member(
                    A,
                    [
                        "--dir",
                        "--compiler",
                        "--eval",
                        "--linker",
                        "--cli",
                        "--only",
                        "--phases",
                        "--jobs",
                        "--skip-out",
                        "--summary-out",
                        "--work-dir",
                        "--regress-dir"
                    ]
                )) andalso
                ((Rem =:= nil orelse Rem =:= []) orelse
                    (al_car(Rem) =:= "") orelse
                    al_truthy(xat_startswith(al_car(Rem), "--")) orelse
                    (al_car(Rem) =:= "-h"))) of
                true -> al_put(Cfg, "bad-arg", ("missing value for " ++ A));
                false -> case ((A =:= "--dir") andalso (is_list(Rem) andalso Rem =/= [])) of
                    true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "dir", al_car(Rem)));
                    false -> case ((A =:= "--compiler") andalso (is_list(Rem) andalso Rem =/= [])) of
                        true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "compiler", al_car(Rem)));
                        false -> case ((A =:= "--eval") andalso (is_list(Rem) andalso Rem =/= [])) of
                            true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "eval", al_car(Rem)));
                            false -> case ((A =:= "--linker") andalso (is_list(Rem) andalso Rem =/= [])) of
                                true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "linker", al_car(Rem)));
                                false -> case ((A =:= "--cli") andalso (is_list(Rem) andalso Rem =/= [])) of
                                    true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "cli", al_car(Rem)));
                                    false -> case ((A =:= "--only") andalso (is_list(Rem) andalso Rem =/= [])) of
                                        true -> xat_parse_args_loop(al_cdr(Rem), xat_parse_only(Cfg, al_car(Rem)));
                                        false -> case ((A =:= "--jobs") andalso (is_list(Rem) andalso Rem =/= [])) of
                                            true -> xat_parse_args_loop(al_cdr(Rem), xat_parse_jobs(Cfg, al_car(Rem)));
                                            false -> case ((A =:= "--phases") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                true -> xat_parse_args_loop(al_cdr(Rem), xat_parse_phases(Cfg, al_car(Rem)));
                                                false -> case (A =:= "--worker") of
                                                    true -> xat_parse_args_loop(Rem, al_put(Cfg, "worker", true));
                                                    false -> case (A =:= "--skip-bootstrap") of
                                                        true -> xat_parse_args_loop(Rem, al_put(Cfg, "skip-bootstrap", true));
                                                        false -> case ((A =:= "--skip-out") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                            true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "skip-out", al_car(Rem)));
                                                            false -> case ((A =:= "--summary-out") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                                true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "summary-out", al_car(Rem)));
                                                                false -> case ((A =:= "--work-dir") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                                    true -> xat_parse_args_loop(
                                                                        al_cdr(Rem),
                                                                        case ((al_len(al_car(Rem)) > 1) andalso (al_at(al_car(Rem), 0) =:= 47)) of
                                                                            true -> al_put(Cfg, "work-dir", al_car(Rem));
                                                                            false -> al_put(Cfg, "bad-arg", ("--work-dir expects an absolute path, got '" ++ xat_trunc(al_car(Rem), 60) ++ "'"))
                                                                        end
                                                                    );
                                                                    false -> case ((A =:= "--regress-dir") andalso (is_list(Rem) andalso Rem =/= [])) of
                                                                        true -> xat_parse_args_loop(al_cdr(Rem), al_put(Cfg, "regress-dir", al_car(Rem)));
                                                                        false -> case ((A =:= "--help") orelse (A =:= "-h")) of
                                                                            true -> xat_parse_args_loop(Rem, al_put(Cfg, "help", true));
                                                                            false -> xat_parse_args_loop(
                                                                                Rem,
                                                                                al_put(Cfg, "bad-arg", ("unknown or incomplete argument '" ++ xat_trunc(A, 60) ++ "'"))
                                                                            )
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

%% Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`.
xat_parse_args(Args) ->
    Cfg = xat_parse_args_loop(Args, xat_default_cfg()),
    case (not al_null(maps:get("bad-arg", Cfg, nil))) of
        true -> Cfg;
        false -> case ((maps:get("only", Cfg, nil) >= 0) andalso (not al_null(maps:get("phases", Cfg, nil)))) of
            true -> al_put(Cfg, "bad-arg", "--only and --phases cannot be combined");
            false -> case ((not al_null(maps:get("skip-bootstrap", Cfg, nil))) andalso (maps:get("only", Cfg, nil) =:= 2)) of
                true -> al_put(Cfg, "bad-arg", "--skip-bootstrap cannot be combined with --only 2");
                false -> Cfg
            end
        end
    end.

%% Create a private 0700 run directory under the requested parent or the system temp root.
% !caps: !exec
xat_mktemp_dir(Parent) ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("PATH=/usr/bin:/bin; umask 077; d=$1; " ++ "if [ -n \"$d\" ]; then mkdir -p \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; " ++ "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d \"$d/xa_self_test.XXXXXXXX\""),
            "sh",
            Parent
        ],
        ""
    ),
    Rc = al_nth(0, Ex),
    Td = xat_rstrip_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> al_cons(true, Td);
        false -> al_cons(nil, ("Could not create private temp dir: " ++ xat_trim(al_nth(2, Ex))))
    end.

%% Run the native phase subset and mark Linux-only or otherwise unported coverage separately.
% !caps: (!io !fs !exec)
xat_darwin_phase(N, Cfg, Td) ->
    Phase = al_str(N),
    Label = ("Phase " ++ Phase ++ ": Linux ELF/kernel or unported fixtures"),
    append_file(xat_path_join(Td, "skips.log"), ("Darwin|" ++ Label ++ "\n")),
    case (not al_truthy(xat_int_in_list(N, [1, 6, 7, 8, 9, 17, 18, 19, 21]))) of
        true -> 'xat-skipped';
        false ->
            Root = xat_sl_root(maps:get("dir", Cfg, nil)),
            Cwd = sys_getcwd(),
            R = sys_exec(
                [
                    "/bin/sh",
                    "-c",
                    "cd \"$1\" || exit; shift; exec \"$@\"",
                    "sh",
                    Root,
                    "build/alien-run",
                    "--lib-dir",
                    "lib",
                    "tests/multi_target/darwin_portable_test.aln",
                    "--",
                    Phase,
                    Td,
                    xat_dm_abs(maps:get("compiler", Cfg, nil), Cwd),
                    xat_dm_abs(maps:get("eval", Cfg, nil), Cwd),
                    xat_dm_abs(maps:get("cli", Cfg, nil), Cwd)
                ],
                ""
            ),
            case (al_car(al_cdr(R)) =:= "") of
                true -> nil;
                false -> print(xat_rstrip_nl(al_car(al_cdr(R))))
            end,
            case (al_car(R) =:= 0) of
                true -> nil;
                false -> ("Darwin Phase " ++ Phase ++ " failed (rc=" ++ al_str(al_car(R)) ++ "): " ++ al_nth(2, R))
            end
    end.

%% Dispatch phase index 0..23, using the native Mach-O subset instead of executing Linux ELF fixtures on Darwin.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_phase_n(N, Cfg, Td, Pexp) ->
    case (N =:= 0) of
        true -> {values, xat_run_phase0(Cfg), Pexp};
        false -> case al_truthy(maps:get("darwin", Cfg, nil)) of
            true -> {values, xat_darwin_phase(N, Cfg, Td), Pexp};
            false -> case (N =:= 1) of
                true -> xat_run_phase1(Cfg, Td);
                false -> case (N =:= 2) of
                    true -> {values, xat_run_phase2(Cfg, Td), Pexp};
                    false -> case (N =:= 3) of
                        true -> case (Pexp =:= "") of
                            true ->
                                {values, begin
    xat_skip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", Td),
    'xat-skipped'
end, Pexp};
                            false -> {values, xat_run_phase3(Cfg, Td, Pexp), Pexp}
                        end;
                        false -> case (N =:= 4) of
                            true -> {values, xat_run_phase4(Cfg, Td), Pexp};
                            false -> case (N =:= 5) of
                                true -> {values, xat_run_phase5(Cfg, Td), Pexp};
                                false -> case (N =:= 6) of
                                    true -> {values, xat_run_phase6(Cfg, Td), Pexp};
                                    false -> case (N =:= 7) of
                                        true -> {values, xat_run_phase7(Cfg, Td), Pexp};
                                        false -> case (N =:= 8) of
                                            true -> {values, xat_run_phase8(Cfg, Td), Pexp};
                                            false -> case (N =:= 9) of
                                                true -> {values, xat_run_phase9(Cfg, Td), Pexp};
                                                false -> case (N =:= 10) of
                                                    true -> {values, xat_run_phase10(Cfg, Td), Pexp};
                                                    false -> case (N =:= 11) of
                                                        true -> {values, xat_run_phase11(Cfg, Td), Pexp};
                                                        false -> case (N =:= 12) of
                                                            true -> {values, xat_run_phase12(Cfg, Td), Pexp};
                                                            false -> case (N =:= 13) of
                                                                true -> {values, xat_run_phase13(Cfg, Td), Pexp};
                                                                false -> case (N =:= 14) of
                                                                    true -> {values, xat_run_phase14(Cfg, Td), Pexp};
                                                                    false -> case (N =:= 15) of
                                                                        true -> {values, xat_run_phase15(Cfg, Td), Pexp};
                                                                        false -> case (N =:= 16) of
                                                                            true -> {values, xat_run_phase16(Cfg, Td), Pexp};
                                                                            false -> case (N =:= 17) of
                                                                                true -> {values, xat_run_phase17(Cfg, Td), Pexp};
                                                                                false -> case (N =:= 18) of
                                                                                    true -> {values, xat_run_phase18(Cfg, Td), Pexp};
                                                                                    false -> case (N =:= 19) of
                                                                                        true -> {values, xat_run_phase19(Cfg, Td), Pexp};
                                                                                        false -> case (N =:= 20) of
                                                                                            true -> {values, xat_run_phase20(Cfg, Td), Pexp};
                                                                                            false -> case (N =:= 21) of
                                                                                                true -> {values, xat_run_phase21(Cfg, Td), Pexp};
                                                                                                false -> case (N =:= 22) of
                                                                                                    true -> {values, xat_run_sec_toolchain(Cfg, Td), Pexp};
                                                                                                    false -> {values, xat_run_regress(Cfg, Td), Pexp}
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

%% Return the total number of self-test phases (24: Phases 0..23).
xat_total_phases() ->
    24.

%% Return the ordered list of all phase numbers `0..23`.
xat_all_phase_nums() ->
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23].

%% Ensure phase 1 produces its parity data before phase 3 when both are requested.
xat_order_phase_deps(Phases, Defer3) ->
    case (Phases =:= nil orelse Phases =:= []) of
        true -> nil;
        false -> case (al_car(Phases) =:= 1) of
            true -> case al_truthy(Defer3) of
                true -> [1 | al_cons(3, al_cdr(Phases))];
                false -> Phases
            end;
            false -> case ((al_car(Phases) =:= 3) andalso al_truthy(xat_int_in_list(1, al_cdr(Phases)))) of
                true -> xat_order_phase_deps(al_cdr(Phases), true);
                false -> al_cons(al_car(Phases), xat_order_phase_deps(al_cdr(Phases), Defer3))
            end
        end
    end.

%% Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default.
xat_selected_phases(Cfg) ->
    case (maps:get("only", Cfg, nil) >= 0) of
        true -> [maps:get("only", Cfg, nil)];
        false -> case (not al_null(maps:get("phases", Cfg, nil))) of
            true -> xat_order_phase_deps(maps:get("phases", Cfg, nil), nil);
            false -> xat_all_phase_nums()
        end
    end.

%% Pretty-print each `tool|label` record from `skips.log` in the final test summary (tool "=": a forwarded child skip,
%% printed verbatim).
% !caps: (!io)
xat_print_skips_loop(S, Idx, N) ->
    case (Idx >= N) of
        true -> nil;
        false ->
            Nl = string_find(S, "\n", Idx),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Line = al_sub(S, Idx, End),
            Bar = string_find(Line, "|", 0),
            case (Bar < 0) of
                true -> nil;
                false ->
                    Tool = al_sub(Line, 0, Bar),
                    Label = al_sub(Line, al_wrap((Bar + 1)), al_len(Line)),
                    print(
                        ("  [SKIP] " ++ Label ++ case (Tool =:= "Darwin") of
                            true -> " on Darwin";
                            false -> case (Tool =:= "=") of
                                true -> "";
                                false -> (": " ++ Tool ++ " not found")
                            end
                        end)
                    )
            end,
            xat_print_skips_loop(S, al_wrap((End + 1)), N)
    end.

%% Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
%% A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
%% A passing phase during which skips.log grew counts as passed-with-skips.
%% Returns (list npass fail-list nphase-with-skips nphase-skipped).
%% Count the total number of `[SKIP]` entries logged so far in a temp directory.
% !caps: !fs
xat_skip_count(Td) ->
    Sk = xat_read_skips(Td),
    xat_count_lines_loop(Sk, 0, al_len(Sk), 0).

%% Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_phase_list(Phases, Cfg, Td, Pexp, Npass, Fails, Nws, Nps) ->
    case (Phases =:= nil orelse Phases =:= []) of
        true -> [Npass, lists:reverse(Fails), Nws, Nps];
        false ->
            N = al_car(Phases),
            Sk0 = xat_skip_count(Td),
            {values, E, Pe2} = case ((N =:= 2) andalso (not al_null(maps:get("skip-bootstrap", Cfg, nil)))) of
                true ->
                    xat_skip("=", "Phase 2: omitted via --skip-bootstrap", Td),
                    {values, 'xat-skipped', Pexp};
                false -> xat_run_phase_n(N, Cfg, Td, Pexp)
            end,
            Pexp2 = case (N =:= 1) of
                true -> Pe2;
                false -> Pexp
            end,
            case (E =:= nil orelse E =:= []) of
                true -> xat_run_phase_list(
                    al_cdr(Phases),
                    Cfg,
                    Td,
                    Pexp2,
                    al_wrap((Npass + 1)),
                    Fails,
                    case (xat_skip_count(Td) > Sk0) of
                        true -> al_wrap((Nws + 1));
                        false -> Nws
                    end,
                    Nps
                );
                false -> case (E =:= 'xat-skipped') of
                    true -> print(("  [SKIP] Phase " ++ al_str(N) ++ " executed nothing")),
                    xat_run_phase_list(al_cdr(Phases), Cfg, Td, Pexp2, Npass, Fails, Nws, al_wrap((Nps + 1)));
                    false -> print(("  [FAIL] " ++ E)),
                    xat_run_phase_list(al_cdr(Phases), Cfg, Td, Pexp2, Npass, al_cons(E, Fails), Nws, Nps)
                end
            end
    end.

%% Print each accumulated failure message under the final `Failed phases:` summary.
% !caps: !io
xat_print_fails(Fails) ->
    case (Fails =:= nil orelse Fails =:= []) of
        true -> nil;
        false ->
            print(("  [FAIL] " ++ al_car(Fails))),
            xat_print_fails(al_cdr(Fails))
    end.

%% Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files.
xat_flatten_str_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> string_join(lists:reverse(Acc), " ");
        false ->
            Nl = string_find(S, "\n", Idx),
            case (Nl < 0) of
                true -> string_join(lists:reverse(al_cons(al_sub(S, Idx, N), Acc)), " ");
                false -> xat_flatten_str_loop(S, al_wrap((Nl + 1)), N, al_cons(al_sub(S, Idx, Nl), Acc))
            end
    end.

%% Remove CR bytes before flattening a failure string for single-line summary serialization.
xat_strip_cr_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> string_join(lists:reverse(Acc), "");
        false ->
            Cr = string_find(S, "\r", Idx),
            case (Cr < 0) of
                true -> string_join(lists:reverse(al_cons(al_sub(S, Idx, N), Acc)), "");
                false -> xat_strip_cr_loop(S, al_wrap((Cr + 1)), N, al_cons(al_sub(S, Idx, Cr), Acc))
            end
    end.

%% Normalize a failure message to a single non-empty trimmed line for worker summary handoff.
xat_flatten_fail(S) ->
    S2 = xat_strip_cr_loop(S, 0, al_len(S), nil),
    Flat = xat_trim(xat_flatten_str_loop(S2, 0, al_len(S2), nil)),
    case (Flat =:= "") of
        true -> "(empty failure)";
        false -> Flat
    end.

%% Flatten every failure string in a list for writing to `--summary-out`.
xat_map_flatten_fails(Fails, Acc) ->
    case (Fails =:= nil orelse Fails =:= []) of
        true -> lists:reverse(Acc);
        false -> xat_map_flatten_fails(al_cdr(Fails), al_cons(xat_flatten_fail(al_car(Fails)), Acc))
    end.

%% Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`.
% !caps: !fs
xat_write_worker_outs(Cfg, Skips, Npass, Nws, Nps, Fails) ->
    SkipOut = maps:get("skip-out", Cfg, nil),
    SumOut = maps:get("summary-out", Cfg, nil),
    case ((not (SkipOut =:= nil orelse SkipOut =:= [])) andalso (not (SkipOut =:= ""))) of
        true -> write_file(SkipOut, Skips);
        false -> nil
    end,
    case ((not (SumOut =:= nil orelse SumOut =:= [])) andalso (not (SumOut =:= ""))) of
        true ->
            Hdr = [al_str(Npass), al_str(Nws), al_str(Nps)],
            Lines = xat_append_list(Hdr, xat_map_flatten_fails(Fails, nil)),
            write_file(SumOut, (string_join(Lines, "\n") ++ "\n"));
        false -> nil
    end.

%% Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1.
% !caps: (!io !fs !exec)
xat_cleanup_and_finish_cfg(Cfg, Td, T0, Res) ->
    Skips = xat_read_skips(Td),
    Nskip = xat_count_lines_loop(Skips, 0, al_len(Skips), 0),
    Npass = al_car(Res),
    Fails = al_car(al_cdr(Res)),
    Nws = al_nth(2, Res),
    Nps = al_nth(3, Res),
    Nfail = xat_list_len(Fails),
    TotMs = xat_ms_since(T0),
    WorkerP = (not al_null(maps:get("worker", Cfg, nil))),
    xat_write_worker_outs(Cfg, Skips, Npass, Nws, Nps, Fails),
    case (not al_truthy(WorkerP)) of
        true ->
            print(("=== SUMMARY: PASS=" ++ al_str(al_wrap((Npass - Nws))) ++ " PASS-WITH-SKIPS=" ++ al_str(Nws) ++ " SKIPPED-PHASES=" ++ al_str(Nps) ++ " FAIL=" ++ al_str(Nfail) ++ " SKIP=" ++ al_str(Nskip) ++ " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ===")),
            case (Nskip > 0) of
                true ->
                    print("Skipped checks (NOT counted as PASS):"),
                    xat_print_skips_loop(Skips, 0, al_len(Skips));
                false -> nil
            end,
            case (Nfail > 0) of
                true ->
                    print("Failed phases:"),
                    xat_print_fails(Fails);
                false -> nil
            end;
        false -> nil
    end,
    xat_dm_kill_leftovers(Td),
    sys_exec(["/bin/rm", "-rf", "--", Td], ""),
    case (al_wrap((Npass + Nfail)) =:= 0) of
        true -> case (not al_truthy(WorkerP)) of
            true ->
                print(
                    case (Nps > 0) of
                        true -> "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)";
                        false -> "FAILED: zero phases executed (nothing was verified)"
                    end
                );
            false -> nil
        end,
        1;
        false -> case (Nfail =:= 0) of
            true -> case (not al_truthy(WorkerP)) of
                true ->
                    case ((Nskip > 0) orelse (Nps > 0)) of
                        true -> print(("PASSED WITH " ++ al_str(Nskip) ++ " SKIPPED CHECKS: " ++ al_str(al_wrap((Npass - Nws))) ++ " phases fully passed, " ++ al_str(Nws) ++ " passed with skipped sub-checks, " ++ al_str(Nps) ++ " phases skipped entirely (see [SKIP] lines; skipped checks are NOT verified) (" ++ al_str(TotMs) ++ " ms total)"));
                        false -> print(("ALL " ++ al_str(Npass) ++ " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (" ++ al_str(TotMs) ++ " ms total, 0 optional-tool checks SKIPPED)!"))
                    end;
                false -> nil
            end,
            0;
            false -> case (not al_truthy(WorkerP)) of
                true -> print(("FAILED: " ++ al_str(Nfail) ++ " phase(s) after " ++ al_str(TotMs) ++ " ms"));
                false -> nil
            end,
            1
        end
    end.

%% Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration.
% !caps: (!io !fs !exec)
xat_cleanup_and_finish(Td, T0, Res) ->
    xat_cleanup_and_finish_cfg(xat_default_cfg(), Td, T0, Res).

%% Assemble the shared path flags forwarded to every parallel `--worker` child process.
xat_build_worker_base_args(Cfg) ->
    Base = [
        "--dir",
        maps:get("dir", Cfg, nil),
        "--compiler",
        maps:get("compiler", Cfg, nil),
        "--eval",
        maps:get("eval", Cfg, nil),
        "--linker",
        maps:get("linker", Cfg, nil),
        "--cli",
        maps:get("cli", Cfg, nil),
        "--regress-dir",
        maps:get("regress-dir", Cfg, nil)
    ],
    Base.

%% Canonical indices 0..21 correspond to Phases 0..22 display order:
%% 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
%% Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
%% Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
xat_lpt_phase_buckets() ->
    [
        al_vec([phase, 5, "6"]),
        al_vec([phase, 16, "17"]),
        al_vec([phase, 17, "18"]),
        al_vec([phase, 20, "21"]),
        al_vec([phase, 2, "2"]),
        al_vec([phase, 21, "22"]),
        al_vec([phase, 14, "15"]),
        al_vec([phase, 12, "13"]),
        al_vec([phase, 4, "5"]),
        al_vec([phase, 10, "11"]),
        al_vec([phase, 11, "12"]),
        al_vec([phase, 8, "9"]),
        al_vec([phase, 18, "19"]),
        al_vec([phase, 9, "10"]),
        al_vec([phase, 13, "14"]),
        al_vec([phase, 0, "0"]),
        al_vec([phase, 15, "16"]),
        al_vec([phase, 19, "20"]),
        al_vec([phase, 3, "4"]),
        al_vec([phase, 1, "1,3"]),
        al_vec([phase, 6, "7"]),
        al_vec([phase, 7, "8"])
    ].

%% Filter Phase 2 bucket out of LPT list when --skip-bootstrap is set.
xat_filter_lpt_buckets(Buckets, SkipBoot) ->
    case (Buckets =:= nil orelse Buckets =:= []) of
        true -> nil;
        false -> case (al_truthy(SkipBoot) andalso (al_at(al_car(Buckets), 2) =:= "2")) of
            true -> xat_filter_lpt_buckets(al_cdr(Buckets), SkipBoot);
            false -> al_cons(al_car(Buckets), xat_filter_lpt_buckets(al_cdr(Buckets), SkipBoot))
        end
    end.

%% Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation.
xat_canonical_specs_22() ->
    [
        "0",
        "1,3",
        "2",
        "4",
        "5",
        "6",
        "7",
        "8",
        "9",
        "10",
        "11",
        "12",
        "13",
        "14",
        "15",
        "16",
        "17",
        "18",
        "19",
        "20",
        "21",
        "22"
    ].

%% Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
%% in the same pool of `jobs` workers so zero cores sit idle on the tail!
% !caps: (!actors !fs !net !exec !try)
xat_unified_worker(Parent, Wid, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, Dm, DmTried) ->
    Job = receive AlMsg_1 -> AlMsg_1 end,
    case (Job =:= nil orelse Job =:= []) of
        true -> xat_dm_stop(Dm),
        nil;
        false -> case (al_at(Job, 0) =:= phase) of
            true -> Idx = al_at(Job, 1),
            Spec = al_at(Job, 2),
            SkipP = (Td ++ "/w_" ++ al_str(Idx) ++ ".skips"),
            SumP = (Td ++ "/w_" ++ al_str(Idx) ++ ".sum"),
            WArgs = [
                "--phases",
                Spec,
                "--jobs",
                "1",
                "--worker",
                "--work-dir",
                (Td ++ "/c_" ++ al_str(Idx)),
                "--skip-out",
                SkipP,
                "--summary-out",
                SumP
            ],
            Argv = al_cons(SelfExe, xat_append_list(BaseArgs, WArgs)),
            Tr = al_try(fun() -> sys_exec(Argv, "") end),
            Res = case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
                true -> al_at(Tr, 1);
                false -> [-1, "", ("phase worker exception: " ++ al_str(al_at(Tr, 1)))]
            end,
            (Parent ! al_vec(['ph-ok', self(), Idx, Spec, al_car(Res), al_car(al_cdr(Res)), al_nth(2, Res)])),
            xat_unified_worker(Parent, Wid, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, Dm, DmTried);
            false -> NeedDm = case (Dm =:= nil orelse Dm =:= []) of
                true ->
                    case (not al_truthy(DmTried)) of true -> xat_rg_unit_needs_dm_p(Job); false -> nil end;
                false -> nil
            end,
            Dm2 = case al_truthy(NeedDm) of
                true -> xat_dm_start(Comp, Td, ("u" ++ al_str(Wid)));
                false -> Dm
            end,
            Tried2 = case al_truthy(NeedDm) of
                true -> true;
                false -> DmTried
            end,
            Name = al_at(Job, 3),
            Tr_1 = al_try(fun() -> xat_rg_exec_unit(Dm2, Comp, EvalBin, Qemu, Td, Job) end),
            OkP = ((is_tuple(Tr_1) andalso element(1, Tr_1) =:= al_vec) andalso (al_at(Tr_1, 0) =:= ok)),
            Pairs = case al_truthy(OkP) of
                true -> al_car(al_at(Tr_1, 1));
                false ->
                    xat_rg_unit_fail_pairs(
                        Job,
                        ("regress " ++ Name ++ ": worker exception: " ++ al_str(al_at(Tr_1, 1)))
                    )
            end,
            Dm3 = case (al_truthy(OkP) andalso al_truthy(al_cdr(al_at(Tr_1, 1)))) of
                true -> Dm2;
                false ->
                    case (not al_truthy(OkP)) of
                        true -> xat_dm_stop(Dm2);
                        false -> nil
                    end,
                    nil
            end,
            (Parent ! al_vec(['rg-ok', self(), Name, Pairs])),
            xat_unified_worker(Parent, Wid, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, Dm3, Tried2)
        end
    end.

%% Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units.
% !caps: (!actors !fs !net !exec !try)
xat_unified_spawn_workers(Parent, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xat_unified_worker(Parent, N, SelfExe, BaseArgs, Comp, EvalBin, Qemu, Td, nil, nil) end),
            erlang:monitor(process, Pid),
            xat_unified_spawn_workers(
                Parent,
                SelfExe,
                BaseArgs,
                Comp,
                EvalBin,
                Qemu,
                Td,
                al_wrap((N - 1)),
                al_cons(Pid, Acc)
            )
    end.

%% Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died.
xat_phase_crash_msg(Job, Reason) ->
    al_vec([
        'ph-ok',
        nil,
        al_at(Job, 1),
        al_at(Job, 2),
        -1,
        "",
        ("phase worker crashed (" ++ al_str(Reason) ++ ")")
    ]).

%% Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies.
xat_unified_fail_queued(RemJobs, Reason, PhMap, RgMap) ->
    case (RemJobs =:= nil orelse RemJobs =:= []) of
        true -> {values, PhMap, RgMap};
        false ->
            Job = al_car(RemJobs),
            case (al_at(Job, 0) =:= phase) of
                true ->
                    xat_unified_fail_queued(
                        al_cdr(RemJobs),
                        Reason,
                        al_put(PhMap, al_at(Job, 1), xat_phase_crash_msg(Job, Reason)),
                        RgMap
                    );
                false ->
                    Name = al_at(Job, 3),
                    Msg = ("regress " ++ Name ++ ": not run (all pool workers crashed: " ++ al_str(Reason) ++ ")"),
                    xat_unified_fail_queued(
                        al_cdr(RemJobs),
                        Reason,
                        PhMap,
                        xat_rg_store_pairs(RgMap, Name, xat_rg_unit_fail_pairs(Job, Msg))
                    )
            end
    end.

%% Workers are monitored: a worker that dies without replying yields a (down pid reason)
%% message, its active job is recorded as failed, and the loop waits until both pending == 0
%% and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
% !caps: !actors
xat_unified_pool_loop(RemJobs, Pending, Alive, PhMap, RgMap, Active) ->
    case ((Pending =< 0) andalso (Alive =< 0)) of
        true -> {values, PhMap, RgMap};
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                true -> Wpid = al_nth(1, Msg),
                Reason = al_nth(2, Msg),
                Cur = maps:get(Wpid, Active, nil),
                Nalive = al_wrap((Alive - 1)),
                case (Cur =:= nil orelse Cur =:= []) of
                    true -> xat_unified_pool_loop(RemJobs, Pending, Nalive, PhMap, RgMap, Active);
                    false ->
                        Nactive = maps:remove(Wpid, Active),
                        Npend = al_wrap((Pending - 1)),
                        case (al_at(Cur, 0) =:= phase) of
                            true ->
                                Nph = al_put(PhMap, al_at(Cur, 1), xat_phase_crash_msg(Cur, Reason)),
                                case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                                    true ->
                                        {values, Fph, Frg} = xat_unified_fail_queued(RemJobs, Reason, Nph, RgMap),
                                        xat_unified_pool_loop(nil, 0, Nalive, Fph, Frg, Nactive);
                                    false -> xat_unified_pool_loop(RemJobs, Npend, Nalive, Nph, RgMap, Nactive)
                                end;
                            false ->
                                Name = al_at(Cur, 3),
                                Cmsg = ("regress " ++ Name ++ ": worker crashed (" ++ al_str(Reason) ++ ")"),
                                Nrg = xat_rg_store_pairs(RgMap, Name, xat_rg_unit_fail_pairs(Cur, Cmsg)),
                                case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                                    true ->
                                        {values, Fph_1, Frg_1} = xat_unified_fail_queued(RemJobs, Reason, PhMap, Nrg),
                                        xat_unified_pool_loop(nil, 0, Nalive, Fph_1, Frg_1, Nactive);
                                    false -> xat_unified_pool_loop(RemJobs, Npend, Nalive, PhMap, Nrg, Nactive)
                                end
                        end
                end;
                false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso
                    (al_len(Msg) =:= 7) andalso
                    (al_at(Msg, 0) =:= 'ph-ok')) of
                    true -> Wpid_1 = al_at(Msg, 1),
                    Nph_1 = al_put(PhMap, al_at(Msg, 2), Msg),
                    Nactive_1 = case maps:is_key(Wpid_1, Active) of
                        true -> maps:remove(Wpid_1, Active);
                        false -> Active
                    end,
                    case (RemJobs =:= nil orelse RemJobs =:= []) of
                        true ->
                            (Wpid_1 ! nil),
                            xat_unified_pool_loop(nil, al_wrap((Pending - 1)), Alive, Nph_1, RgMap, Nactive_1);
                        false ->
                            (Wpid_1 ! al_car(RemJobs)),
                            xat_unified_pool_loop(
                                al_cdr(RemJobs),
                                Pending,
                                Alive,
                                Nph_1,
                                RgMap,
                                al_put(Nactive_1, Wpid_1, al_car(RemJobs))
                            )
                    end;
                    false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso
                        (al_len(Msg) =:= 4) andalso
                        (al_at(Msg, 0) =:= 'rg-ok')) of
                        true -> Wpid_2 = al_at(Msg, 1),
                        Name_1 = al_at(Msg, 2),
                        Nrg_1 = xat_rg_store_pairs(RgMap, Name_1, al_at(Msg, 3)),
                        case (RemJobs =:= nil orelse RemJobs =:= []) of
                            true ->
                                (Wpid_2 ! nil),
                                xat_unified_pool_loop(nil, al_wrap((Pending - 1)), Alive, PhMap, Nrg_1, maps:remove(Wpid_2, Active));
                            false ->
                                (Wpid_2 ! al_car(RemJobs)),
                                xat_unified_pool_loop(
                                    al_cdr(RemJobs),
                                    Pending,
                                    Alive,
                                    PhMap,
                                    Nrg_1,
                                    al_put(Active, Wpid_2, al_car(RemJobs))
                                )
                        end;
                        false -> xat_unified_pool_loop(RemJobs, Pending, Alive, PhMap, RgMap, Active)
                    end
                end
            end
    end.

%% Strip a single trailing newline before re-printing captured worker stdout/stderr.
xat_strip_one_nl(S) ->
    N = al_len(S),
    case ((N > 0) andalso (al_at(S, al_wrap((N - 1))) =:= 10)) of
        true -> al_sub(S, 0, al_wrap((N - 1)));
        false -> S
    end.

%% Merge a child worker's `.skips` file into the parent coordinator's `skips.log`.
% !caps: !fs
xat_append_skip_file(ParentTd, SkipP) ->
    case al_truthy(xat_stat_exists(SkipP)) of
        true ->
            S = read_file(SkipP),
            case (S =:= "") of
                true -> nil;
                false ->
                    Lp = (ParentTd ++ "/skips.log"),
                    Old = case al_truthy(xat_stat_exists(Lp)) of
                        true -> read_file(Lp);
                        false -> ""
                    end,
                    write_file(Lp, (Old ++ S))
            end;
        false -> nil
    end.

%% Split text on LF bytes into a list of line strings.
xat_split_lines_loop(S, Idx, N, Acc) ->
    case (Idx >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = string_find(S, "\n", Idx),
            case (Nl < 0) of
                true -> lists:reverse(al_cons(al_sub(S, Idx, N), Acc));
                false -> xat_split_lines_loop(S, al_wrap((Nl + 1)), N, al_cons(al_sub(S, Idx, Nl), Acc))
            end
    end.

%% Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file.
xat_valid_uint_p(S) ->
    case (al_len(S) > 0) of
        true ->
            case (al_len(S) =< 9) of true -> xat_all_digits(S, 0, al_len(S)); false -> nil end;
        false -> nil
    end.

%% Drop empty lines from parsed worker summary failure lists.
xat_filter_nonempty(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (X =:= "") of
                true -> xat_filter_nonempty(al_cdr(Xs), Acc);
                false -> xat_filter_nonempty(al_cdr(Xs), al_cons(X, Acc))
            end
    end.

%% Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt.
% !caps: !fs
xat_parse_summary_file(SumP) ->
    case (not al_truthy(xat_stat_exists(SumP))) of
        true -> nil;
        false ->
            Raw = read_file(SumP),
            Lines = xat_split_lines_loop(Raw, 0, al_len(Raw), nil),
            case (xat_list_len(Lines) < 3) of
                true -> nil;
                false ->
                    L0 = al_nth(0, Lines),
                    L1 = al_nth(1, Lines),
                    L2 = al_nth(2, Lines),
                    Rest = al_cdr(al_cdr(al_cdr(Lines))),
                    case (al_truthy(xat_valid_uint_p(L0)) andalso
                        al_truthy(xat_valid_uint_p(L1)) andalso
                        al_truthy(xat_valid_uint_p(L2))) of
                        true -> [al_int(L0), al_int(L1), al_int(L2), xat_filter_nonempty(Rest, nil)];
                        false -> nil
                    end
            end
    end.

%% Replay worker logs in canonical 0..23 order (honoring skip-boot for bucket 2), merge skip logs, and sum pass/skip/fail counts.
% !caps: (!io !fs)
xat_aggregate_buckets_sb(Idx, Specs, Td, ResMap, SkipBoot, Npass, FailsRev, Nws, Nps) ->
    case ((is_list(Specs) andalso Specs =/= []) andalso
        al_truthy(SkipBoot) andalso
        (al_car(Specs) =:= "2")) of
        true -> print("  [SKIP] Phase 2 omitted via --skip-bootstrap"),
        xat_skip("=", "Phase 2: omitted via --skip-bootstrap", Td),
        xat_aggregate_buckets_sb(
            al_wrap((Idx + 1)),
            al_cdr(Specs),
            Td,
            ResMap,
            SkipBoot,
            Npass,
            FailsRev,
            Nws,
            al_wrap((Nps + 1))
        );
        false -> case (Specs =:= nil orelse Specs =:= []) of
            true -> [Npass, lists:reverse(FailsRev), Nws, Nps];
            false -> One = xat_aggregate_buckets(Idx, [al_car(Specs)], Td, ResMap, Npass, FailsRev, Nws, Nps),
            xat_aggregate_buckets_sb(
                al_wrap((Idx + 1)),
                al_cdr(Specs),
                Td,
                ResMap,
                SkipBoot,
                al_car(One),
                lists:reverse(al_car(al_cdr(One))),
                al_nth(2, One),
                al_nth(3, One)
            )
        end
    end.

%% Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets.
% !caps: (!io !fs)
xat_aggregate_buckets(Idx, Specs, Td, ResMap, Npass, FailsRev, Nws, Nps) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> [Npass, lists:reverse(FailsRev), Nws, Nps];
        false ->
            Spec = al_car(Specs),
            Msg = maps:get(Idx, ResMap, nil),
            case (Msg =:= nil orelse Msg =:= []) of
                true ->
                    Syn = ("Phase bucket " ++ Spec ++ " failed unexpectedly (rc=-1)"),
                    print(("  [FAIL] " ++ Syn)),
                    xat_aggregate_buckets(
                        al_wrap((Idx + 1)),
                        al_cdr(Specs),
                        Td,
                        ResMap,
                        Npass,
                        al_cons(Syn, FailsRev),
                        Nws,
                        Nps
                    );
                false ->
                    Rc = al_at(Msg, 4),
                    Out = al_at(Msg, 5),
                    Err = al_at(Msg, 6),
                    SkipP = (Td ++ "/w_" ++ al_str(Idx) ++ ".skips"),
                    SumP = (Td ++ "/w_" ++ al_str(Idx) ++ ".sum"),
                    _Po = case (Out =:= "") of
                        true -> nil;
                        false -> print(xat_strip_one_nl(Out))
                    end,
                    _Pe = case (Err =:= "") of
                        true -> nil;
                        false -> print(xat_strip_one_nl(Err))
                    end,
                    _As = xat_append_skip_file(Td, SkipP),
                    Parsed = xat_parse_summary_file(SumP),
                    case (Parsed =:= nil orelse Parsed =:= []) of
                        true ->
                            Syn_1 = ("Phase bucket " ++ Spec ++ " failed unexpectedly (rc=" ++ al_str(Rc) ++ ")"),
                            print(("  [FAIL] " ++ Syn_1)),
                            xat_aggregate_buckets(
                                al_wrap((Idx + 1)),
                                al_cdr(Specs),
                                Td,
                                ResMap,
                                Npass,
                                al_cons(Syn_1, FailsRev),
                                Nws,
                                Nps
                            );
                        false ->
                            CNpass = al_nth(0, Parsed),
                            CNws = al_nth(1, Parsed),
                            CNps = al_nth(2, Parsed),
                            CFails = al_nth(3, Parsed),
                            ZeroRun = ((CNpass =:= 0) andalso (CNps =:= 0) andalso (CFails =:= nil orelse CFails =:= [])),
                            SynNeeded = case ZeroRun of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    ((not (Rc =:= 0)) andalso (CFails =:= nil orelse CFails =:= []))
                            end,
                            Syn_2 = case al_truthy(SynNeeded) of
                                true ->
                                    case al_truthy(ZeroRun) of
                                        true -> ("Phase bucket " ++ Spec ++ " executed zero phases (rc=" ++ al_str(Rc) ++ ")");
                                        false -> ("Phase bucket " ++ Spec ++ " failed unexpectedly (rc=" ++ al_str(Rc) ++ ")")
                                    end;
                                false -> ""
                            end,
                            _Psyn = case al_truthy(SynNeeded) of
                                true -> print(("  [FAIL] " ++ Syn_2));
                                false -> nil
                            end,
                            Nfails = case al_truthy(SynNeeded) of
                                true -> al_cons(Syn_2, FailsRev);
                                false -> xat_rev_prepend(CFails, FailsRev)
                            end,
                            xat_aggregate_buckets(
                                al_wrap((Idx + 1)),
                                al_cdr(Specs),
                                Td,
                                ResMap,
                                al_wrap((Npass + CNpass)),
                                Nfails,
                                al_wrap((Nws + CNws)),
                                al_wrap((Nps + CNps))
                            )
                    end
            end
    end.

%% Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes.
% !caps: (!io !fs !net !exec !actors !try)
xat_run_parallel_phases(Cfg, Td) ->
    T0Rg = sys_time_ns(),
    Argv0 = al_car(sys_argv()),
    SelfExe = case (is_list(Argv0) andalso (string_find(Argv0, "/", 0) >= 0)) of
        true -> Argv0;
        false -> "/proc/self/exe"
    end,
    BaseArgs = xat_build_worker_base_args(Cfg),
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    Jobs = maps:get("jobs", Cfg, nil),
    Prep = xat_rg_prepare(Cfg, Td),
    RgOk = (al_at(Prep, 0) =:= ok),
    RgUnits = case al_truthy(RgOk) of
        true -> al_at(Prep, 2);
        false -> nil
    end,
    RgQemu = case al_truthy(RgOk) of
        true -> al_at(Prep, 3);
        false -> ""
    end,
    SkipBoot = (not al_null(maps:get("skip-bootstrap", Cfg, nil))),
    AllJobs = xat_append_list(xat_filter_lpt_buckets(xat_lpt_phase_buckets(), SkipBoot), RgUnits),
    Nj = xat_list_len(AllJobs),
    Nw = case (Jobs < Nj) of
        true -> Jobs;
        false -> Nj
    end,
    Pids = xat_unified_spawn_workers(self(), SelfExe, BaseArgs, Comp, EvalBin, RgQemu, Td, Nw, nil),
    {values, Rem, Pend, Active} = xat_rg_dispatch_init(Pids, AllJobs, 0, #{}),
    {values, PhMap, RgMap} = xat_unified_pool_loop(Rem, Pend, Nw, #{}, #{}, Active),
    BaseRes = xat_aggregate_buckets_sb(0, xat_canonical_specs_22(), Td, PhMap, SkipBoot, 0, nil, 0, 0),
    Npass0 = al_car(BaseRes),
    Fails0 = al_car(al_cdr(BaseRes)),
    Nws0 = al_nth(2, BaseRes),
    Nps0 = al_nth(3, BaseRes),
    Sk0 = xat_skip_count(Td),
    RgErr = case al_truthy(RgOk) of
        true -> xat_rg_aggregate(Prep, RgMap, Td, T0Rg);
        false -> al_at(Prep, 1)
    end,
    case (RgErr =:= nil orelse RgErr =:= []) of
        true ->
            [
                al_wrap((Npass0 + 1)),
                Fails0,
                case (xat_skip_count(Td) > Sk0) of
                    true -> al_wrap((Nws0 + 1));
                    false -> Nws0
                end,
                Nps0
            ];
        false ->
            print(("  [FAIL] " ++ RgErr)),
            [Npass0, xat_append_list(Fails0, [RgErr]), Nws0, Nps0]
    end.

%% Return the CLI usage and environment help text for `alien-test`.
xat_usage_line() ->
    "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..64)] [--skip-bootstrap] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test".

%% Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish.
% !caps: (!io !fs !net !exec !actors !try)
xat_main_run(T0, Cfg) ->
    WorkerP = (not al_null(maps:get("worker", Cfg, nil))),
    case (not al_truthy(WorkerP)) of
        true ->
            print(("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=" ++ maps:get("compiler", Cfg, nil) ++ ") ===")),
            xat_preflight();
        false -> nil
    end,
    case (not al_null(maps:get("bad-arg", Cfg, nil))) of
        true ->
            print(("usage error: " ++ maps:get("bad-arg", Cfg, nil))),
            print(xat_usage_line()),
            2;
        false ->
            TdRes = xat_mktemp_dir(maps:get("work-dir", Cfg, nil)),
            case al_null(al_car(TdRes)) of
                true ->
                    print(("[FAIL] " ++ al_cdr(TdRes))),
                    1;
                false ->
                    Td = al_cdr(TdRes),
                    case ((maps:get("only", Cfg, nil) < 0) andalso
                        al_null(maps:get("phases", Cfg, nil)) andalso
                        (not al_truthy(WorkerP)) andalso
                        (not al_truthy(maps:get("darwin", Cfg, nil))) andalso
                        (maps:get("jobs", Cfg, nil) > 1)) of
                        true -> xat_cleanup_and_finish_cfg(Cfg, Td, T0, xat_run_parallel_phases(Cfg, Td));
                        false ->
                            xat_cleanup_and_finish_cfg(
                                Cfg,
                                Td,
                                T0,
                                xat_run_phase_list(xat_selected_phases(Cfg), Cfg, Td, "", 0, nil, 0, 0)
                            )
                    end
            end
    end.

%% Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error.
% @macro
xat_run_phases_step(Td, T0, Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> ['xat-cleanup-and-finish', Td, T0, nil];
        false ->
            St = al_car(Steps),
            case ((is_list(St) andalso St =/= []) andalso (al_car(St) =:= bind)) of
                true -> [bind, al_nth(1, St), al_nth(2, St), ['if', ['not', [null, al_car(al_nth(1, St))]], ['xat-cleanup-and-finish', Td, T0, al_car(al_nth(1, St))], (['xat-run-phases-step'] ++ [Td] ++ [T0] ++ al_cdr(Steps))]];
                false -> ['let', [['err#', St]], ['if', ['not', [null, 'err#']], ['xat-cleanup-and-finish', Td, T0, 'err#'], (['xat-run-phases-step'] ++ [Td] ++ [T0] ++ al_cdr(Steps))]]
            end
    end.

%% Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure.
% @macro
xat_run_phases(Td, T0, Steps) ->
    ['let', [['td#', Td], ['t0#', T0]], (['xat-run-phases-step'] ++ ['td#'] ++ ['t0#'] ++ Steps)].

%% Find the executable directory via Linux procfs, else argv/PATH and bounded BSD readlink resolution.
% !caps: (!io !exec)
xat_self_dir() ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            ("xat_path=$PATH; PATH=/usr/bin:/bin; p=$(readlink \"/proc/$PPID/exe\" 2>/dev/null); xat_proc=$p; " ++ "if [ -z \"$p\" ]; then p=$1; case $p in */*) ;; *) p=$(PATH=$xat_path command -v \"$p\") || exit 1 ;; esac; fi; case $p in /*) ;; *) p=$PWD/$p ;; esac; " ++ "i=0; while [ -L \"$p\" ]; do [ \"$i\" -lt 40 ] || exit 1; q=$(readlink \"$p\") || exit 1; case $q in /*) p=$q ;; *) p=${p%/*}/$q ;; esac; i=$((i+1)); done; " ++ "[ -n \"$xat_proc\" ] || { [ -f \"$p\" ] && [ -x \"$p\" ] || exit 1; }; CDPATH= cd -P \"${p%/*}/.\" && pwd -P"),
            "_",
            al_car(sys_argv())
        ],
        ""
    ),
    Out = xat_rstrip_nl(al_nth(1, Ex)),
    case ((al_nth(0, Ex) =:= 0) andalso (al_len(Out) > 0) andalso (al_at(Out, 0) =:= 47)) of
        true -> Out;
        false -> ""
    end.

%% <base>/<n>, or "" when base is unknown.
xat_join_or_empty(Base, N) ->
    case (Base =:= "") of
        true -> "";
        false -> xat_path_join(Base, N)
    end.

%% Replace a still-default relative path by its executable-relative twin when that exists.
%% kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
% !caps: (!fs-ro)
xat_resolve_default(Cfg, Key, Dflt, Cand) ->
    case ((maps:get(Key, Cfg, nil) =:= Dflt) andalso
        (not (Cand =:= "")) andalso
        al_truthy(xat_stat_exists(Cand))) of
        true -> al_put(Cfg, Key, Cand);
        false -> Cfg
    end.

%% Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout.
% !caps: (!io !fs-ro !exec)
xat_resolve_defaults(Cfg) ->
    Sd = xat_self_dir(),
    Root0 = case (Sd =:= "") of
        true -> "";
        false -> xat_dirname(Sd)
    end,
    Root = case ((not (Root0 =:= "")) andalso
        al_truthy(xat_stat_exists(xat_path_join(Root0, "src/xa_ir_asm.aln"))) andalso
        al_truthy(xat_stat_exists(xat_path_join(Root0, "tests/regress/README")))) of
        true -> Root0;
        false -> ""
    end,
    C = xat_resolve_default(
        Cfg,
        "compiler",
        "build/alien-compiler",
        xat_join_or_empty(Sd, "alien-compiler")
    ),
    C_1 = xat_resolve_default(C, "eval", "build/alien-eval", xat_join_or_empty(Sd, "alien-eval")),
    C_2 = xat_resolve_default(C_1, "linker", "build/alien-link", xat_join_or_empty(Sd, "alien-link")),
    C_3 = xat_resolve_default(C_2, "cli", "build/alien", xat_join_or_empty(Sd, "alien")),
    C_4 = xat_resolve_default(C_3, "dir", "src", xat_join_or_empty(Root, "src")),
    C_5 = xat_resolve_default(C_4, "regress-dir", "tests/regress", xat_join_or_empty(Root, "tests/regress")),
    C_5.

%% Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError.
% !caps: !exec
xat_cookie_ok() ->
    (al_car(sys_exec(["/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"], "")) =:= 0).

%% Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases.
xat_selected_has_6(Cfg) ->
    xat_int_in_list(6, xat_selected_phases(Cfg)).

%% Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite.
% !caps: (!io !fs !net !exec !actors !try)
xa_cli_main() ->
    T0 = sys_time_ns(),
    Cfg0 = xat_parse_args(al_cdr(sys_argv())),
    Cfg = case al_null(maps:get("bad-arg", Cfg0, nil)) of
        true -> al_put(xat_resolve_defaults(Cfg0), "darwin", (al_car(al_cdr(sys_exec(["uname", "-sm"], ""))) =:= "Darwin arm64\n"));
        false -> Cfg0
    end,
    case (not al_null(maps:get("bad-arg", Cfg, nil))) of
        true -> print(("usage error: " ++ maps:get("bad-arg", Cfg, nil))),
        print(xat_usage_line()),
        2;
        false -> case (not al_null(maps:get("help", Cfg, nil))) of
            true -> print(xat_usage_line()),
            0;
            false -> case ((not al_truthy(maps:get("darwin", Cfg, nil))) andalso
                al_null(maps:get("worker", Cfg, nil)) andalso
                al_truthy(xat_selected_has_6(Cfg)) andalso
                (not al_truthy(xat_cookie_ok()))) of
                true -> print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length."),
                print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)"),
                2;
                false -> xat_main_run(T0, Cfg)
            end
        end
    end.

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

