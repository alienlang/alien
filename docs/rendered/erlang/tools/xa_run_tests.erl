% [Alien pure view (erlang) | 175 fns, 0 structs | 90 effectful]
% effects: sys-exec=1, spawn=1
-module(alien_mod).
-export([xrt_as_cmd_res/1, xrt_write_stdout/1, xrt_write_stderr/1, xrt_combine_output/2, xrt_safe_home_p/1, xrt_augment_path/2, xrt_repo_root_p/1, xrt_walk_up_repo/2, xrt_which_in_dirs/2, xrt_which_in_path/2, xrt_self_exe/2, xrt_detect_repo_root/4, xrt_plain_reg_file_p/1, xrt_filter_dir_files/7, xrt_list_matching_files/5, xrt_build_config/1, xrt_cli_specs/0, xrt_usage_text/1, xrt_skip_zeros/3, xrt_validate_jobs/1, xrt_validate_gc_opt/2, xrt_check_raw_gc_eq/1, xrt_detect_jobs/0, xrt_cap16/1, xrt_valid_cmd_p/1, xrt_sys_tools/0, xrt_path_tools/0, xrt_required_bins/0, xrt_probe_path_tool/2, xrt_deps_sys_loop/1, xrt_deps_path_loop/2, xrt_deps_bins_loop/3, xrt_run_deps/2, xrt_new_state/1, xrt_emit_line/2, xrt_emit_output_lines/2, xrt_emit_output/2, xrt_captured_text/1, xrt_append_skiplines/3, xrt_symlink_p/1, xrt_save_log/3, xrt_record_step/6, xrt_emit_list/2, xrt_emit_fails/2, xrt_summary/1, xrt_dup_defs_allow/0, xrt_hws_byte_p/1, xrt_def_dash_byte_p/1, xrt_all_def_dash_p/3, xrt_def_keyword_p/1, xrt_name_delim_p/1, xrt_scan_kw_end/3, xrt_skip_hws/3, xrt_scan_name_end/3, xrt_extract_def_name/1, xrt_reader_delim_p/1, xrt_byte_at_p/4, xrt_lex_line_state/5, xrt_line_end_state/2, xrt_collect_def_names_lines/3, xrt_drop_shebang/1, xrt_collect_def_names_files/4, xrt_unterminated_msg/1, xrt_find_sorted_dups/5, xrt_dup_names_only/1, xrt_dup_defs_tools_loop/4, xrt_dup_defs_check/1, xrt_scan_vm_builtins_line/4, xrt_scan_vm_builtins_lines/2, xrt_lisp_comment_cut/5, xrt_extract_quoted_loop/5, xrt_parse_stage0_lists/6, xrt_filter_have/4, xrt_stage0_map_check/1, xrt_resolve_bin_in_path/2, xrt_stage0_vm_selftest/3, xrt_compiler_modules/0, xrt_write_stub_modules/2, xrt_files_eq_raw/2, xrt_assemble_make_checks/9, xrt_assemble_atomicity_check/3, xrt_aln_script/3, xrt_sh_script/2, xrt_exec_in_repo/4, xrt_verify_summary_selftest/3, xrt_run_verify_cmd/4, xrt_tcp_check/5, xrt_temp_cmd/5, xrt_run_remote_jit_elf/5, xrt_ex_remote_jit_cleanup/4, xrt_ex_remote_jit/4, xrt_ex_tcp_actors/4, xrt_mk_job/4, xrt_cmd_job/6, xrt_exec_job/1, xrt_exec_job_safe/1, xrt_run_serial_step/2, xrt_run_serial_list/2, xrt_all_cmd_jobs_p/1, xrt_jobs_to_sh_specs/2, xrt_record_sh_results/3, xrt_wave_worker_loop/1, xrt_index_jobs/3, xrt_spawn_workers/3, xrt_init_live/2, xrt_dispatch_init/4, xrt_fail_remaining/3, xrt_wave_coord_loop/5, xrt_drain_downs/1, xrt_record_actor_results/4, xrt_clamp_wave_jobs/1, xrt_run_wave_actors/3, xrt_run_wave/3, xrt_fmt_check_files/1, xrt_compression_jobs/1, xrt_mt_ml_jobs/1, xrt_wave1_jobs/2, xrt_wave2_jobs/6, xrt_do_linux_test_body/5, xrt_do_test_body/5, xrt_run_examples_work/4, xrt_do_examples_body/3, xrt_dec_num_str_p/1, xrt_lean_all_passed_line_p/1, xrt_any_lean_all_passed_p/1, xrt_lean_log_reusable_p/1, xrt_irv_log_reusable_p/1, xrt_ensure_deps/1, xrt_cmd_test/2, xrt_cmd_examples/2, xrt_cmd_verify/1, xrt_cmd_all/2, xrt_cmd_fuzz/2, xrt_has_exact_line_p/2, xrt_has_prefix_line_p/2, xrt_pass_dur_line_p/2, xrt_has_pass_dur_line_p/2, xrt_fail_pos_rc_line_p/2, xrt_has_fail_pos_rc_line_p/2, xrt_line_index/3, xrt_st_check/3, xrt_st_bad_cli_loop/3, xrt_cmd_summary_selftest/1, xa_cli_main/0]).
-export_type([xrt_str_list/0, xrt_cmd_res/0, xrt_job_res/0, xrt_state/0, xrt_job/0, xrt_idx_job/0, xrt_str_set/0, xrt_pid_set/0, xrt_active_map/0, xrt_res_map/0, xrt_cfg/0]).

%% List of string tokens (argv, lines, file paths, tool names).
-type xrt_str_list() :: list(string()).

%% Fixed-arity command result triple #(rc stdout stderr).
-type xrt_cmd_res() :: {integer(), string(), string()}.

%% Timed job execution result #(rc stdout stderr elapsed-ms).
-type xrt_job_res() :: {integer(), string(), string(), integer()}.

%% Immutable runner accounting state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev).
-type xrt_state() :: {xrt_str_list(), xrt_str_list(), xrt_str_list(), boolean(), xrt_str_list()}.

%% Tagged job specification #(kind label log-save payload).
-type xrt_job() :: {atom(), string(), string(), any()}.

%% Indexed actor-wave work item #(idx job).
-type xrt_idx_job() :: {integer(), xrt_job()}.

%% Map from string keys to boolean membership flags.
-type xrt_str_set() :: #{string() => boolean()}.

%% Map from worker actor PID to boolean live-monitor membership.
-type xrt_pid_set() :: #{pid() => boolean()}.

%% Map from worker actor PID to its active indexed job item.
-type xrt_active_map() :: #{pid() => xrt_idx_job()}.

%% Map from 0-based submission index to settled timed job result.
-type xrt_res_map() :: #{integer() => xrt_job_res()}.

%% Immutable runner configuration map.
-type xrt_cfg() :: #{string() => any()}.

%% Convert a dynamic exp.sh ExecRes vector into a statically checked #(rc stdout stderr) tuple.
% -spec xrt_as_cmd_res(list(any())) -> xrt_cmd_res().
xrt_as_cmd_res(R) ->
    al_vec([al_at(R, 0), al_at(R, 1), al_at(R, 2)]).

%% Write non-empty text to stdout without adding a duplicate trailing newline.
% !caps: !io
% -spec xrt_write_stdout(string()) -> any().
xrt_write_stdout(Text) ->
    N = al_len(Text),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(Text, al_wrap((N - 1))) =:= 10) of
            true -> print(al_sub(Text, 0, al_wrap((N - 1))));
            false -> print(Text)
        end
    end.

%% Write non-empty text to stderr via print-err without adding a duplicate trailing newline.
% !caps: !io
% -spec xrt_write_stderr(string()) -> any().
xrt_write_stderr(Text) ->
    N = al_len(Text),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(Text, al_wrap((N - 1))) =:= 10) of
            true -> print_err(al_sub(Text, 0, al_wrap((N - 1))));
            false -> print_err(Text)
        end
    end.

%% Combine captured stdout and stderr strings without gluing adjacent lines when stdout lacks a trailing LF.
% -spec xrt_combine_output(string(), string()) -> string().
xrt_combine_output(Out, Err) ->
    case (al_len(Err) =:= 0) of
        true -> Out;
        false -> case (al_len(Out) =:= 0) of
            true -> Err;
            false -> case (al_at(Out, al_wrap((al_len(Out) - 1))) =:= 10) of
                true -> (Out ++ Err);
                false -> (Out ++ "\n" ++ Err)
            end
        end
    end.

%% Check whether a string contains no unsafe control bytes (CR, LF, NUL) or '..' path segments.
xrt_safe_home_p(Home) ->
    (is_list(Home) andalso
        (al_len(Home) > 0) andalso
        (al_at(Home, 0) =:= 47) andalso
        (bytes_find_byte(Home, 0, 0) < 0) andalso
        (bytes_find_byte(Home, 0, 10) < 0) andalso
        (bytes_find_byte(Home, 0, 13) < 0) andalso
        (not al_truthy(exp_str:ends_with(Home, "/.."))) andalso
        (not al_truthy(exp_str:contains(Home, "/../")))).

%% Build the augmented PATH including rootless user tool directories.
xrt_augment_path(Home, BasePath) ->
    Base = case is_list(BasePath) of
        true -> BasePath;
        false -> "/usr/bin:/bin"
    end,
    case (not al_truthy(xrt_safe_home_p(Home))) of
        true -> Base;
        false ->
            exp_str:join_nonempty(
                [
                    (Home ++ "/.local/bin"),
                    (Home ++ "/.local/lean4/bin"),
                    (Home ++ "/.elan/bin"),
                    (Home ++ "/.cargo/bin"),
                    Base
                ],
                ":"
            )
    end.

%% Test whether dir looks like an Alien repository root containing compiler sources and CLI tool.
% !caps: !fs-ro
xrt_repo_root_p(Dir) ->
    case is_list(Dir) of
        true ->
            case (al_len(Dir) > 0) of
                true ->
                    case al_truthy(exp_sh:file_p(exp_sh:path_join(Dir, "src/xa_ir_asm.aln"))) of
                        true ->
                            exp_sh:file_p(exp_sh:path_join(Dir, "tools/xa_cli.aln"));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Walk upward from dir (bounded to 16 levels) to locate an enclosing Alien repository root, or nil.
% !caps: !fs-ro
% -spec xrt_walk_up_repo(string() | nil, integer()) -> string() | nil.
xrt_walk_up_repo(Dir, Depth) ->
    case ((Dir =:= nil orelse Dir =:= []) orelse (Depth =< 0)) of
        true -> nil;
        false -> case al_truthy(xrt_repo_root_p(Dir)) of
            true -> Dir;
            false -> Parent = exp_sh:dirname(Dir),
            case (Parent =:= Dir) of
                true -> nil;
                false -> xrt_walk_up_repo(Parent, al_wrap((Depth - 1)))
            end
        end
    end.

%% Scan colon-separated absolute PATH directories in order for an executable regular file matching name.
% !caps: !fs-ro
% -spec xrt_which_in_dirs(string(), xrt_str_list()) -> string() | nil.
xrt_which_in_dirs(Name, Dirs) ->
    case (Dirs =:= nil orelse Dirs =:= []) of
        true -> nil;
        false ->
            D = al_car(Dirs),
            case ((al_len(D) =:= 0) orelse (not (al_at(D, 0) =:= 47))) of
                true -> xrt_which_in_dirs(Name, al_cdr(Dirs));
                false ->
                    P = exp_sh:path_join(D, Name),
                    case (al_truthy(exp_sh:file_p(P)) andalso al_truthy(exp_sh:exec_p(P))) of
                        true -> P;
                        false -> xrt_which_in_dirs(Name, al_cdr(Dirs))
                    end
            end
    end.

%% Locate a bare executable strictly along search-path in PATH precedence order with zero forks.
% !caps: !fs-ro
% -spec xrt_which_in_path(any(), any()) -> string() | nil.
xrt_which_in_path(Name, SearchPath) ->
    case ((not is_list(Name)) orelse
        (al_len(Name) =:= 0) orelse
        (Name =:= ".") orelse
        (Name =:= "..") orelse
        al_truthy(exp_str:contains(Name, "/"))) of
        true -> nil;
        false -> case ((not is_list(SearchPath)) orelse (al_len(SearchPath) =:= 0)) of
            true -> nil;
            false -> xrt_which_in_dirs(Name, exp_str:split_char(SearchPath, ":"))
        end
    end.

%% Resolve the canonical path of the running executable via /proc/self/exe with PATH/slash-safe argv0 fallback.
% !caps: (!fs-ro !exec)
% -spec xrt_self_exe(string(), string()) -> string().
xrt_self_exe(Argv0, BasePath) ->
    Lnk = sys_readlink("/proc/self/exe"),
    case (is_list(Lnk) andalso
        (al_len(Lnk) > 1) andalso
        (al_at(Lnk, 0) =:= 47) andalso
        al_truthy(exp_sh:file_p(Lnk))) of
        true -> Lnk;
        false -> case ((al_len(Argv0) > 0) andalso al_truthy(exp_str:contains(Argv0, "/"))) of
            true -> Rp = exp_sh:realpath(Argv0),
            case (is_list(Rp) andalso al_truthy(exp_sh:file_p(Rp))) of
                true -> Rp;
                false -> ""
            end;
            false -> case (al_len(Argv0) > 0) of
                true -> Hit = xrt_which_in_path(Argv0, BasePath),
                case (not (Hit =:= nil orelse Hit =:= [])) of
                    true -> Hit;
                    false -> ""
                end;
                false -> ""
            end
        end
    end.

%% Detect the Alien repository root from ALIEN_REPO_ROOT, CWD, ALIEN_SCRIPT_PATH ancestors, executable ancestors, or CWD ancestors.
% !caps: !fs-ro
% -spec xrt_detect_repo_root(string() | nil, string(), string(), string() | nil) -> string().
xrt_detect_repo_root(EnvRepo, CurDir, SelfExe, EnvScript) ->
    DSp = case ((not (EnvScript =:= nil orelse EnvScript =:= [])) andalso (al_len(EnvScript) > 0)) of
        true -> exp_sh:dirname(EnvScript);
        false -> ""
    end,
    D1 = case (al_len(SelfExe) > 0) of
        true -> exp_sh:dirname(SelfExe);
        false -> ""
    end,
    case ((not (EnvRepo =:= nil orelse EnvRepo =:= [])) andalso
        (al_len(EnvRepo) > 0) andalso
        al_truthy(xrt_repo_root_p(EnvRepo))) of
        true -> EnvRepo;
        false -> case al_truthy(xrt_repo_root_p(CurDir)) of
            true -> CurDir;
            false -> FromSp = case (al_len(DSp) > 0) of
                true -> xrt_walk_up_repo(DSp, 16);
                false -> nil
            end,
            case (not (FromSp =:= nil orelse FromSp =:= [])) of
                true -> FromSp;
                false ->
                    FromExe = case (al_len(D1) > 0) of
                        true -> xrt_walk_up_repo(D1, 16);
                        false -> nil
                    end,
                    case (not (FromExe =:= nil orelse FromExe =:= [])) of
                        true -> FromExe;
                        false ->
                            Up = xrt_walk_up_repo(CurDir, 16),
                            case (not (Up =:= nil orelse Up =:= [])) of
                                true -> Up;
                                false -> CurDir
                            end
                    end
            end
        end
    end.

%% Test whether path is a non-symlink regular file with at least one read permission bit via sys-lstat.
% !caps: !fs-ro
xrt_plain_reg_file_p(Path) ->
    case ((not is_list(Path)) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false ->
            St = sys_lstat(Path),
            ((not (St =:= nil orelse St =:= [])) andalso
                (not al_truthy(al_nth(3, St))) andalso
                ((al_nth(2, St) band 61440) =:= 32768) andalso
                (not ((al_nth(2, St) band 292) =:= 0)))
    end.

%% Filter sys-readdir entries (excluding hidden dotfiles) by prefix, suffix, exclusion, and regular-file status.
% !caps: !fs-ro
xrt_filter_dir_files(AbsDir, RelDir, Entries, Pfx, Sfx, Excl, Acc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> exp_str:sort_strings(Acc);
        false ->
            Nm = al_car(Entries),
            case ((al_len(Nm) > 0) andalso
                (not (al_at(Nm, 0) =:= 46)) andalso
                ((al_len(Pfx) =:= 0) orelse al_truthy(exp_str:starts_with(Nm, Pfx))) andalso
                ((al_len(Sfx) =:= 0) orelse al_truthy(exp_str:ends_with(Nm, Sfx))) andalso
                ((Excl =:= nil orelse Excl =:= []) orelse (not (Nm =:= Excl))) andalso
                al_truthy(exp_sh:file_p(exp_sh:path_join(AbsDir, Nm)))) of
                true ->
                    xrt_filter_dir_files(
                        AbsDir,
                        RelDir,
                        al_cdr(Entries),
                        Pfx,
                        Sfx,
                        Excl,
                        al_cons(exp_sh:path_join(RelDir, Nm), Acc)
                    );
                false -> xrt_filter_dir_files(AbsDir, RelDir, al_cdr(Entries), Pfx, Sfx, Excl, Acc)
            end
    end.

%% List sorted repo-relative regular files under rel-dir matching optional prefix, suffix, and exclusion.
% !caps: !fs-ro
xrt_list_matching_files(RepoRoot, RelDir, Pfx, Sfx, Excl) ->
    AbsDir = exp_sh:path_join(RepoRoot, RelDir),
    case (not al_truthy(exp_sh:dir_p(AbsDir))) of
        true -> nil;
        false -> xrt_filter_dir_files(AbsDir, RelDir, sys_readdir(AbsDir), Pfx, Sfx, Excl, nil)
    end.

%% Parse NUL-delimited /proc/self/environ into a map keeping only keys in want-set (zero forks).
% local
% -spec xrt_parse_proc_env_loop(string(), integer(), integer(), xrt_str_set(), #{string() => string()}) -> #{string() => string()}.
xrt_parse_proc_env_loop(Buf, Pos, N, Want, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            Nul = bytes_find_byte(Buf, Pos, 0),
            End = case (Nul < 0) of
                true -> N;
                false -> Nul
            end,
            Eqp = bytes_find_byte(Buf, Pos, 61),
            case ((Eqp > Pos) andalso (Eqp < End)) of
                true ->
                    K = al_sub(Buf, Pos, Eqp),
                    case maps:is_key(K, Want) of
                        true ->
                            xrt_parse_proc_env_loop(
                                Buf,
                                al_wrap((End + 1)),
                                N,
                                Want,
                                al_put(Acc, K, al_sub(Buf, al_wrap((Eqp + 1)), End))
                            );
                        false -> xrt_parse_proc_env_loop(Buf, al_wrap((End + 1)), N, Want, Acc)
                    end;
                false -> xrt_parse_proc_env_loop(Buf, al_wrap((End + 1)), N, Want, Acc)
            end
    end.

%% Build a membership map from a list of environment variable names.
% local
% -spec xrt_str_list_to_set(xrt_str_list(), xrt_str_set()) -> xrt_str_set().
xrt_str_list_to_set(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xrt_str_list_to_set(al_cdr(Xs), al_put(Acc, al_car(Xs), true))
    end.

%% Read requested environment variables directly from /proc/self/environ without forking, falling back to exp.sh/getenv-many.
% local
% !caps: (!fs-ro !exec !try)
% -spec xrt_getenv_many(xrt_str_list()) -> #{string() => string()}.
xrt_getenv_many(Names) ->
    R = al_try(fun() -> read_file("/proc/self/environ") end),
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)) of
        true ->
            Buf = al_at(R, 1),
            xrt_parse_proc_env_loop(Buf, 0, al_len(Buf), xrt_str_list_to_set(Names, #{}), #{});
        false -> exp_sh:getenv_many(Names)
    end.

%% Load runner environment variables without forking when procfs is available and construct the immutable config map.
% !caps: (!fs-ro !exec !try)
xrt_build_config(Argv0) ->
    Envm = xrt_getenv_many(
        [
            "HOME",
            "PATH",
            "ALIEN_TEST_JOBS",
            "ALIEN_DEPS_DONE",
            "CC",
            "MAKE",
            "FULL_A64_COMPILER",
            "ALIEN_REPO_ROOT",
            "ALIEN_SCRIPT_PATH",
            "OMP_NUM_THREADS",
            "OMP_THREAD_LIMIT"
        ]
    ),
    Cur = sys_getcwd(),
    Home = case maps:is_key("HOME", Envm) of
        true -> maps:get("HOME", Envm, nil);
        false -> ""
    end,
    BasePath = case maps:is_key("PATH", Envm) of
        true -> maps:get("PATH", Envm, nil);
        false -> "/usr/bin:/bin"
    end,
    AugPath = xrt_augment_path(Home, BasePath),
    SelfExe = xrt_self_exe(Argv0, AugPath),
    EnvRepo = case maps:is_key("ALIEN_REPO_ROOT", Envm) of
        true -> maps:get("ALIEN_REPO_ROOT", Envm, nil);
        false -> nil
    end,
    EnvScript = case maps:is_key("ALIEN_SCRIPT_PATH", Envm) of
        true -> maps:get("ALIEN_SCRIPT_PATH", Envm, nil);
        false -> nil
    end,
    Repo = xrt_detect_repo_root(EnvRepo, Cur, SelfExe, EnvScript),
    ScriptPath = exp_str:join_nonempty([exp_sh:path_join(Repo, "build"), AugPath], ":"),
    CcVal = case maps:is_key("CC", Envm) of
        true -> maps:get("CC", Envm, nil);
        false -> "cc"
    end,
    MakeVal = case maps:is_key("MAKE", Envm) of
        true -> maps:get("MAKE", Envm, nil);
        false -> "make"
    end,
    FullA64 = case (maps:is_key("FULL_A64_COMPILER", Envm) andalso
        (al_len(maps:get("FULL_A64_COMPILER", Envm, nil)) > 0)) of
        true -> maps:get("FULL_A64_COMPILER", Envm, nil);
        false -> "1"
    end,
    DepsDone = (maps:is_key("ALIEN_DEPS_DONE", Envm) andalso
        (al_len(maps:get("ALIEN_DEPS_DONE", Envm, nil)) > 0)),
    HasEnvJobs = maps:is_key("ALIEN_TEST_JOBS", Envm),
    EnvJobs = case al_truthy(HasEnvJobs) of
        true -> maps:get("ALIEN_TEST_JOBS", Envm, nil);
        false -> nil
    end,
    HasOmpEnv = ((maps:is_key("OMP_NUM_THREADS", Envm) andalso
            (al_len(maps:get("OMP_NUM_THREADS", Envm, nil)) > 0)) orelse
        (maps:is_key("OMP_THREAD_LIMIT", Envm) andalso
            (al_len(maps:get("OMP_THREAD_LIMIT", Envm, nil)) > 0))),
    NeedCd = (not (Cur =:= Repo)),
    #{"repo" => Repo, "cwd" => Cur, "need-cd" => NeedCd, "self-exe" => SelfExe, "home" => Home, "aug-path" => AugPath, "script-path" => ScriptPath, "cc" => CcVal, "make" => MakeVal, "full-a64" => FullA64, "deps-done" => DepsDone, "has-env-jobs" => HasEnvJobs, "env-jobs" => EnvJobs, "has-omp-env" => HasOmpEnv}.

%% Declare CLI option specs parsed by exp.cli (keeping jobs as string for strict 1..9999 validation).
xrt_cli_specs() ->
    [
        ["jobs", str, "-j", nil, "Max parallel jobs (1..9999; default auto 1..8)"],
        ["gc-size", str, nil, nil, "Runtime GC nursery size in bytes (ELF _start flag)"],
        ["gc-thresh", str, nil, nil, "Runtime GC threshold in bytes (ELF _start flag)"],
        ["fast", flag, nil, nil, "Run the default AlienWeb suite (web only)"],
        ["full", flag, nil, nil, "Include long fuzz and DST suites (web only)"]
    ].

%% Format the concise usage string plus exp.cli option details.
xrt_usage_text(Prog) ->
    P = case (is_list(Prog) andalso (al_len(Prog) > 0)) of
        true -> Prog;
        false -> "alien-runner"
    end,
    ("usage: " ++ P ++ " [-j N|--jobs N] [deps|test|web|examples|verify|all|fuzz|summary-selftest]\n\n" ++ exp_cli:format_usage(P, "Native Alien test, examples, and verification runner.", xrt_cli_specs())).

%% Scan past leading '0' bytes in an all-digit string, returning the index of the first non-zero digit.
xrt_skip_zeros(Raw, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(Raw, I) =:= 48) of
            true -> xrt_skip_zeros(Raw, al_wrap((I + 1)), N);
            false -> I
        end
    end.

%% Strictly validate a jobs string (digits only, 1..9999 after stripping leading zeros) without huge-int noise.
xrt_validate_jobs(Raw) ->
    case ((not is_list(Raw)) orelse (not al_truthy(exp_str:digits_p(Raw)))) of
        true ->
            exp_cli:err(
                ("ERROR: invalid jobs value '" ++ case is_list(Raw) of
                    true -> Raw;
                    false -> ""
                end ++ "' (expected positive integer >= 1)")
            );
        false ->
            N = al_len(Raw),
            Nz = xrt_skip_zeros(Raw, 0, N),
            Norm = al_sub(Raw, Nz, N),
            Nl = al_len(Norm),
            case (Nl > 4) of
                true -> exp_cli:err(("ERROR: invalid jobs value '" ++ Raw ++ "' (expected positive integer 1..9999)"));
                false -> case (Nl =:= 0) of
                    true -> exp_cli:err(("ERROR: invalid jobs value '" ++ Raw ++ "' (expected positive integer >= 1)"));
                    false -> V = al_int(Norm),
                    case (V < 1) of
                        true -> exp_cli:err(("ERROR: invalid jobs value '" ++ Raw ++ "' (expected positive integer >= 1)"));
                        false -> exp_cli:ok(V)
                    end
                end
            end
    end.

%% Strictly validate a --gc-size or --gc-thresh value (unsigned decimal integer 0..4294967296).
xrt_validate_gc_opt(Flag, Raw) ->
    case (Raw =:= nil orelse Raw =:= []) of
        true -> exp_cli:ok(nil);
        false -> case ((not is_list(Raw)) orelse (not al_truthy(exp_str:digits_p(Raw)))) of
            true -> exp_cli:err(
                ("ERROR: invalid value '" ++ case is_list(Raw) of
                    true -> Raw;
                    false -> ""
                end ++ "' for '" ++ Flag ++ "' (expected integer 0..4294967296)")
            );
            false -> N = al_len(Raw),
            Nz = xrt_skip_zeros(Raw, 0, N),
            Norm = al_sub(Raw, Nz, N),
            case (al_len(Norm) =:= 0) of
                true -> exp_cli:ok(0);
                false -> case (al_len(Norm) > 10) of
                    true -> exp_cli:err(("ERROR: invalid value '" ++ Raw ++ "' for '" ++ Flag ++ "' (expected integer 0..4294967296)"));
                    false -> V = al_int(Norm),
                    case (V > 4294967296) of
                        true -> exp_cli:err(("ERROR: invalid value '" ++ Raw ++ "' for '" ++ Flag ++ "' (expected integer 0..4294967296)"));
                        false -> exp_cli:ok(V)
                    end
                end
            end
        end
    end.

%% Reject `--gc-size=...` or `--gc-thresh=...` forms before `--` because ELF `_start` only accepts space-separated values.
xrt_check_raw_gc_eq(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> exp_cli:ok(true);
        false -> case (al_car(Args) =:= "--") of
            true -> exp_cli:ok(true);
            false -> case (al_truthy(exp_str:starts_with(al_car(Args), "--gc-size=")) orelse
                al_truthy(exp_str:starts_with(al_car(Args), "--gc-thresh="))) of
                true -> exp_cli:err(("ERROR: unsupported syntax '" ++ al_car(Args) ++ "' (use space-separated --gc-size N / --gc-thresh N)"));
                false -> xrt_check_raw_gc_eq(al_cdr(Args))
            end
        end
    end.

%% Parse comma-separated strictly ascending Linux CPU range tokens (e.g. "0,2-3") into inclusive (lo . hi) pairs, or nil on invalid syntax.
% local
% -spec xrt_parse_cpu_range_list(xrt_str_list(), integer(), list({integer(), integer()})) -> list({integer(), integer()}) | nil.
xrt_parse_cpu_range_list(Parts, PrevHi, Acc) ->
    case (Parts =:= nil orelse Parts =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> nil;
                false -> lists:reverse(Acc)
            end;
        false ->
            Seg = exp_str:trim(al_car(Parts)),
            Dash = exp_str:index_of(Seg, "-"),
            case (al_len(Seg) =:= 0) of
                true -> nil;
                false -> case (Dash < 0) of
                    true -> case al_truthy(exp_str:digits_p(Seg)) of
                        true ->
                            V = al_int(Seg),
                            case ((V >= 0) andalso (V =< 65536) andalso (V > PrevHi)) of
                                true -> xrt_parse_cpu_range_list(al_cdr(Parts), V, al_cons(al_cons(V, V), Acc));
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> LoS = al_sub(Seg, 0, Dash),
                    HiS = al_sub(Seg, al_wrap((Dash + 1)), al_len(Seg)),
                    case ((al_len(LoS) > 0) andalso
                        (al_len(HiS) > 0) andalso
                        al_truthy(exp_str:digits_p(LoS)) andalso
                        al_truthy(exp_str:digits_p(HiS))) of
                        true ->
                            Lo = al_int(LoS),
                            Hi = al_int(HiS),
                            case ((Lo >= 0) andalso (Hi >= Lo) andalso (Hi =< 65536) andalso (Lo > PrevHi)) of
                                true -> xrt_parse_cpu_range_list(al_cdr(Parts), Hi, al_cons(al_cons(Lo, Hi), Acc));
                                false -> nil
                            end;
                        false -> nil
                    end
                end
            end
    end.

%% Sum the number of CPUs covered by a list of inclusive (lo . hi) ranges.
% local
% -spec xrt_sum_cpu_ranges(list({integer(), integer()}), integer()) -> integer().
xrt_sum_cpu_ranges(Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false ->
            R = al_car(Rs),
            xrt_sum_cpu_ranges(al_cdr(Rs), al_wrap((Acc + al_wrap((al_wrap((al_cdr(R) - al_car(R))) + 1)))))
    end.

%% Count CPUs in the intersection of two sorted disjoint inclusive (lo . hi) range lists in O(|a| + |b|).
% local
% -spec xrt_intersect_cpu_ranges(list({integer(), integer()}), list({integer(), integer()}), integer()) -> integer().
xrt_intersect_cpu_ranges(A, B, Acc) ->
    case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
        true -> Acc;
        false ->
            Ra = al_car(A),
            Rb = al_car(B),
            Alo = al_car(Ra),
            Ahi = al_cdr(Ra),
            Blo = al_car(Rb),
            Bhi = al_cdr(Rb),
            Lo = case (Alo > Blo) of
                true -> Alo;
                false -> Blo
            end,
            Hi = case (Ahi < Bhi) of
                true -> Ahi;
                false -> Bhi
            end,
            Add = case (Lo =< Hi) of
                true -> al_wrap((al_wrap((Hi - Lo)) + 1));
                false -> 0
            end,
            case (Ahi =< Bhi) of
                true -> xrt_intersect_cpu_ranges(al_cdr(A), B, al_wrap((Acc + Add)));
                false -> xrt_intersect_cpu_ranges(A, al_cdr(B), al_wrap((Acc + Add)))
            end
    end.

%% Extract the trimmed Cpus_allowed_list value from /proc/self/status text, or nil.
% local
% -spec xrt_extract_cpus_allowed(string()) -> string() | nil.
xrt_extract_cpus_allowed(Txt) ->
    Key = "\nCpus_allowed_list:",
    Klen = al_len(Key),
    P0 = case al_truthy(exp_str:starts_with(Txt, "Cpus_allowed_list:")) of
        true -> 18;
        false ->
            Hit = string_find(Txt, Key, 0),
            case (Hit < 0) of
                true -> -1;
                false -> al_wrap((Hit + Klen))
            end
    end,
    case (P0 < 0) of
        true -> nil;
        false ->
            Nl = bytes_find_byte(Txt, P0, 10),
            End = case (Nl < 0) of
                true -> al_len(Txt);
                false -> Nl
            end,
            Val = exp_str:trim(al_sub(Txt, P0, End)),
            case (al_len(Val) > 0) of
                true -> Val;
                false -> nil
            end
    end.

%% Count effective affinity-allowed online CPUs via /proc/self/status Cpus_allowed_list intersected with sysfs online, or -1 if unavailable.
% local
% !caps: (!fs-ro !try)
% -spec xrt_detect_affinity_cpus() -> integer().
xrt_detect_affinity_cpus() ->
    Rs = al_try(fun() -> read_file("/proc/self/status") end),
    case (not ((is_tuple(Rs) andalso element(1, Rs) =:= al_vec) andalso (al_at(Rs, 0) =:= ok))) of
        true -> -1;
        false ->
            AllowedS = xrt_extract_cpus_allowed(al_at(Rs, 1)),
            case (AllowedS =:= nil orelse AllowedS =:= []) of
                true -> -1;
                false ->
                    Allowed = xrt_parse_cpu_range_list(exp_str:split_char(AllowedS, ","), -1, nil),
                    case (Allowed =:= nil orelse Allowed =:= []) of
                        true -> -1;
                        false ->
                            Ro = al_try(fun() -> read_file("/sys/devices/system/cpu/online") end),
                            Online = case ((is_tuple(Ro) andalso element(1, Ro) =:= al_vec) andalso (al_at(Ro, 0) =:= ok)) of
                                true ->
                                    Ot = exp_str:trim(al_at(Ro, 1)),
                                    case (al_len(Ot) > 0) of
                                        true -> xrt_parse_cpu_range_list(exp_str:split_char(Ot, ","), -1, nil);
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            case (not (Online =:= nil orelse Online =:= [])) of
                                true -> xrt_intersect_cpu_ranges(Allowed, Online, 0);
                                false -> xrt_sum_cpu_ranges(Allowed, 0)
                            end
                    end
            end
    end.

%% Auto-detect default parallel job count honoring process CPU affinity (taskset/cpuset) and OMP_* env vars, clamped to 1..8.
% local
% !caps: (!fs-ro !exec !try)
% -spec xrt_detect_jobs_with(boolean()) -> integer().
xrt_detect_jobs_with(HasOmpEnv) ->
    FastN = case al_truthy(HasOmpEnv) of
        true -> -1;
        false -> xrt_detect_affinity_cpus()
    end,
    N = case (FastN > 0) of
        true -> FastN;
        false -> exp_sh:nproc()
    end,
    case (N < 1) of
        true -> 4;
        false -> case (N > 8) of
            true -> 8;
            false -> N
        end
    end.

%% Auto-detect default parallel job count honoring process CPU affinity (falling back to exp.sh/nproc), clamped to 1..8.
% !caps: (!fs-ro !exec !try)
xrt_detect_jobs() ->
    xrt_detect_jobs_with(nil).

%% Clamp a parallel worker count to the 1..16 range accepted by Alien tool --jobs flags.
xrt_cap16(N) ->
    case (N > 16) of
        true -> 16;
        false -> case (N < 1) of
            true -> 1;
            false -> N
        end
    end.

%% Recognize a supported subcommand before probing the toolchain.
xrt_valid_cmd_p(Cmd) ->
    ((Cmd =:= "deps") orelse
        (Cmd =:= "test") orelse
        (Cmd =:= "web") orelse
        (Cmd =:= "examples") orelse
        (Cmd =:= "verify") orelse
        (Cmd =:= "all") orelse
        (Cmd =:= "fuzz") orelse
        (Cmd =:= "summary-selftest")).

%% System-path optional tools probed strictly via exp.sh/sys-which.
xrt_sys_tools() ->
    ["as", "ld", "objdump", "ldd", "python3", "node", "gcc"].

%% PATH/user-dir optional tools probed via exp.sh/which (with specialized probes for lean and qemu-aarch64).
xrt_path_tools() ->
    ["rustc", "cargo", "lean", "make", "timeout", "qemu-aarch64", "go", "erlc", "erl"].

%% Required native binaries under build/ that must exist and be executable for any gate to run.
xrt_required_bins() ->
    [
        "alien-compiler",
        "alien",
        "alien-link",
        "alien-eval",
        "alien-air-eval",
        "alien-opt",
        "alien-test",
        "alien-lean",
        "alien-verify",
        "alien-render",
        "alien-fuzz",
        "alien-ir-verify",
        "alien-fmt",
        "alien-run",
        "alien-runner"
    ].

%% Probe an optional tool along aug-path in PATH order (checking qemu-aarch64-static fallback for qemu-aarch64).
% !caps: !fs-ro
% -spec xrt_probe_path_tool(string(), string()) -> string() | nil.
xrt_probe_path_tool(Name, AugPath) ->
    Hit = xrt_which_in_path(Name, AugPath),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> Hit;
        false -> case (Name =:= "qemu-aarch64") of
            true -> xrt_which_in_path("qemu-aarch64-static", AugPath);
            false -> nil
        end
    end.

%% Probe and print status lines for system-path optional host tools.
% !caps: (!io !fs-ro !exec)
xrt_deps_sys_loop(Tools) ->
    case (Tools =:= nil orelse Tools =:= []) of
        true -> nil;
        false ->
            Tname = al_car(Tools),
            Hit = exp_sh:sys_which(Tname),
            case is_list(Hit) of
                true -> print(("  found    " ++ Tname ++ ": " ++ Hit));
                false -> print(("  MISSING  " ++ Tname ++ " (dependent checks will [SKIP]; checked /usr/bin, /bin, /usr/local/bin, ~/.local/bin)"))
            end,
            xrt_deps_sys_loop(al_cdr(Tools))
    end.

%% Probe and print status lines for PATH/user-dir optional host tools in PATH precedence order.
% !caps: (!io !fs-ro)
xrt_deps_path_loop(Tools, AugPath) ->
    case (Tools =:= nil orelse Tools =:= []) of
        true -> nil;
        false ->
            Tname = al_car(Tools),
            Hit = xrt_probe_path_tool(Tname, AugPath),
            case is_list(Hit) of
                true -> print(("  found    " ++ Tname ++ ": " ++ Hit));
                false -> print(("  MISSING  " ++ Tname ++ " (dependent checks will [SKIP])"))
            end,
            xrt_deps_path_loop(al_cdr(Tools), AugPath)
    end.

%% Check that every required build/<bin> artifact exists and is executable, returning missing names.
% !caps: (!io !fs-ro)
xrt_deps_bins_loop(RepoRoot, Bins, MissingRev) ->
    case (Bins =:= nil orelse Bins =:= []) of
        true -> lists:reverse(MissingRev);
        false ->
            B = al_car(Bins),
            P = exp_sh:path_join(RepoRoot, ("build/" ++ B)),
            case (al_truthy(exp_sh:file_p(P)) andalso al_truthy(exp_sh:exec_p(P))) of
                true -> xrt_deps_bins_loop(RepoRoot, al_cdr(Bins), MissingRev);
                false ->
                    print(("  MISSING  build/" ++ B ++ " (REQUIRED: build it first, see Makefile)")),
                    xrt_deps_bins_loop(RepoRoot, al_cdr(Bins), al_cons(B, MissingRev))
            end
    end.

%% Run the full dependency preflight; fail closed (exit 1) if any required build/ binary is missing.
% !caps: (!io !fs-ro !exec)
xrt_run_deps(RepoRoot, AugPath) ->
    print("--- dependency preflight (kernel-only core; everything below is OPTIONAL) ---"),
    xrt_deps_sys_loop(xrt_sys_tools()),
    xrt_deps_path_loop(xrt_path_tools(), AugPath),
    Missing = xrt_deps_bins_loop(RepoRoot, xrt_required_bins(), nil),
    print("--- end preflight ---"),
    case (Missing =:= nil orelse Missing =:= []) of
        true -> 0;
        false ->
            print_err(("FATAL: required build artifacts missing: " ++ string_join(Missing, " ") ++ " (not optional tools; nothing was verified)")),
            1
    end.

%% Construct a fresh immutable runner state #(fails-rev skipped-rev skiplines-rev capture-p captured-rev).
% -spec xrt_new_state(boolean()) -> xrt_state().
xrt_new_state(CaptureP) ->
    al_vec([nil, nil, nil, CaptureP, nil]).

%% Emit one line either directly to stdout (normal mode) or into the state capture buffer (selftest mode).
% !caps: !io
% -spec xrt_emit_line(xrt_state(), string()) -> xrt_state().
xrt_emit_line(St, Line) ->
    case al_truthy(al_at(St, 3)) of
        true -> al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), true, al_cons(Line, al_at(St, 4))]);
        false ->
            print(Line),
            St
    end.

%% Emit captured multi-line step output directly to stdout or append its lines to the state capture buffer.
% -spec xrt_emit_output_lines(xrt_str_list(), xrt_str_list()) -> xrt_str_list().
xrt_emit_output_lines(Lines, CapRev) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> CapRev;
        false -> xrt_emit_output_lines(al_cdr(Lines), al_cons(al_car(Lines), CapRev))
    end.

%% Emit a step's combined output string to stdout or into the selftest capture buffer without extra blank lines.
% !caps: !io
% -spec xrt_emit_output(xrt_state(), string()) -> xrt_state().
xrt_emit_output(St, Text) ->
    case (al_len(Text) =:= 0) of
        true -> St;
        false -> case al_truthy(al_at(St, 3)) of
            true -> al_vec([
                al_at(St, 0),
                al_at(St, 1),
                al_at(St, 2),
                true,
                xrt_emit_output_lines(exp_str:split_lines(Text), al_at(St, 4))
            ]);
            false -> xrt_write_stdout(Text),
            St
        end
    end.

%% Return the full newline-joined text captured in a selftest state.
% -spec xrt_captured_text(xrt_state()) -> string().
xrt_captured_text(St) ->
    string_join(lists:reverse(al_at(St, 4)), "\n").

%% Prepend formatted "  (<label>) <skip-line>" entries onto skiplines-rev in submission order.
% -spec xrt_append_skiplines(string(), xrt_str_list(), xrt_str_list()) -> xrt_str_list().
xrt_append_skiplines(Label, Skips, SkiplinesRev) ->
    case (Skips =:= nil orelse Skips =:= []) of
        true -> SkiplinesRev;
        false ->
            xrt_append_skiplines(
                Label,
                al_cdr(Skips),
                al_cons(("  (" ++ Label ++ ") " ++ al_car(Skips)), SkiplinesRev)
            )
    end.

%% Test whether path is a symbolic link without following it via sys-lstat (zero forks).
% !caps: !fs-ro
% -spec xrt_symlink_p(any()) -> boolean().
xrt_symlink_p(Path) ->
    case ((not is_list(Path)) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false ->
            St = sys_lstat(Path),
            ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960))
    end.

%% Save step output and exit code sidecar (<path> and <path>.rc) safely, refusing symlinks and catching I/O errors.
% !caps: (!io !fs !try)
% -spec xrt_save_log(string(), string(), integer()) -> any().
xrt_save_log(LogSave, Text, Rc) ->
    case (al_len(LogSave) > 0) of
        true ->
            RcPath = (LogSave ++ ".rc"),
            case (al_truthy(xrt_symlink_p(LogSave)) orelse al_truthy(xrt_symlink_p(RcPath))) of
                true ->
                    print_err(("WARNING: refusing to write log through symlink: " ++ LogSave)),
                    nil;
                false ->
                    Tr = al_try(fun() -> write_file(LogSave, Text),
    write_file(RcPath, (al_str(Rc) ++ "\n")),
    true end),
                    case (al_at(Tr, 0) =:= ok) of
                        true -> nil;
                        false ->
                            print_err(("WARNING: failed to save log " ++ LogSave ++ ": " ++ al_str(al_at(Tr, 1)))),
                            nil
                    end
            end;
        false -> nil
    end.

%% Emit a step's header, output, and [PASS]/[PASS-WITH-SKIPS]/[FAIL] verdict, updating runner state.
% !caps: (!io !fs !try)
% -spec xrt_record_step(xrt_state(), string(), string(), integer(), string(), string()) -> xrt_state().
xrt_record_step(St, Label, Combined, Rc, DurStr, LogSave) ->
    _Sv = xrt_save_log(LogSave, Combined, Rc),
    St1 = xrt_emit_line(St, (">>> " ++ Label)),
    St2 = xrt_emit_output(St1, Combined),
    Skips = case ((string_find(Combined, "[SKIP]", 0) >= 0) orelse
        (string_find(Combined, "elf_vs_gas=SKIPPED(", 0) >= 0)) of
        true -> exp_testkit:skip_scan(Combined);
        false -> nil
    end,
    Nsk = al_len(Skips),
    DurSfx = case (al_len(DurStr) > 0) of
        true -> (" (" ++ DurStr ++ ")");
        false -> ""
    end,
    case (not (Rc =:= 0)) of
        true -> St3 = xrt_emit_line(St2, ("[FAIL] " ++ Label ++ " (rc=" ++ al_str(Rc) ++ ")")),
        al_vec([al_cons(Label, al_at(St3, 0)), al_at(St3, 1), al_at(St3, 2), al_at(St3, 3), al_at(St3, 4)]);
        false -> case (Nsk > 0) of
            true -> Tools = exp_testkit:skip_tools(Skips),
            ToolsDisp = case (al_len(Tools) > 0) of
                true -> Tools;
                false -> "see [SKIP] lines"
            end,
            ToolsSum = case (al_len(Tools) > 0) of
                true -> Tools;
                false -> "unspecified"
            end,
            Verdict = ("[PASS-WITH-SKIPS] " ++ Label ++ " (" ++ al_str(Nsk) ++ " skipped: " ++ ToolsDisp ++ "; skipped checks are NOT verified)" ++ DurSfx),
            StepRec = ("  " ++ Label ++ ": " ++ al_str(Nsk) ++ " skipped (" ++ ToolsSum ++ ")"),
            St3_1 = xrt_emit_line(St2, Verdict),
            al_vec([
                al_at(St3_1, 0),
                al_cons(StepRec, al_at(St3_1, 1)),
                xrt_append_skiplines(Label, Skips, al_at(St3_1, 2)),
                al_at(St3_1, 3),
                al_at(St3_1, 4)
            ]);
            false -> xrt_emit_line(St2, ("[PASS] " ++ Label ++ DurSfx))
        end
    end.

%% Emit every string in xs sequentially through xrt-emit-line.
% !caps: !io
% -spec xrt_emit_list(xrt_state(), xrt_str_list()) -> xrt_state().
xrt_emit_list(St, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> St;
        false -> xrt_emit_list(xrt_emit_line(St, al_car(Xs)), al_cdr(Xs))
    end.

%% Emit failure labels prefixed with two spaces through xrt-emit-line.
% !caps: !io
% -spec xrt_emit_fails(xrt_state(), xrt_str_list()) -> xrt_state().
xrt_emit_fails(St, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> St;
        false -> xrt_emit_fails(xrt_emit_line(St, ("  " ++ al_car(Xs))), al_cdr(Xs))
    end.

%% Print the honest final runner summary and return (cons rc final-state); skips never yield plain all-passed.
% !caps: !io
% -spec xrt_summary(xrt_state()) -> {integer(), xrt_state()}.
xrt_summary(St) ->
    Fails = lists:reverse(al_at(St, 0)),
    Skipped = lists:reverse(al_at(St, 1)),
    Skiplines = lists:reverse(al_at(St, 2)),
    Nsteps = al_len(Skipped),
    Nskips = al_len(Skiplines),
    St1 = xrt_emit_line(St, "=== alien-runner summary ==="),
    St2 = case (Nsteps > 0) of
        true ->
            Sa = xrt_emit_line(
                St1,
                ("SKIPPED: " ++ al_str(Nskips) ++ " skipped check(s) in " ++ al_str(Nsteps) ++ " step(s) (optional tools missing; NOT verified):")
            ),
            Sb = xrt_emit_list(Sa, Skipped),
            xrt_emit_list(Sb, Skiplines);
        false -> St1
    end,
    case (not (Fails =:= nil orelse Fails =:= [])) of
        true -> St3 = xrt_emit_line(St2, "FAILED steps:"),
        St4 = xrt_emit_fails(St3, Fails),
        al_cons(1, St4);
        false -> case (Nsteps > 0) of
            true -> St3_1 = xrt_emit_line(
                St2,
                ("PASSED-WITH-SKIPS: all executed steps passed, but " ++ al_str(Nskips) ++ " check(s) were skipped (see SKIPPED list above); this is NOT a full pass")
            ),
            al_cons(0, St3_1);
            false -> St3_2 = xrt_emit_line(St2, "all steps passed (0 checks skipped)"),
            al_cons(0, St3_2)
        end
    end.

%% Whitelist of intentionally allowed duplicate top-level definitions (currently empty).
xrt_dup_defs_allow() ->
    nil.

%% Test whether byte c is ASCII horizontal/vertical whitespace (space, tab, VT, FF, CR).
xrt_hws_byte_p(C) ->
    ((C =:= 32) orelse (C =:= 9) orelse (C =:= 11) orelse (C =:= 12) orelse (C =:= 13)).

%% Test whether byte c belongs to [a-z0-9-] for matching def-* definition form keywords.
xrt_def_dash_byte_p(C) ->
    (((C >= 97) andalso (C =< 122)) orelse ((C >= 48) andalso (C =< 57)) orelse (C =:= 45)).

%% Verify every byte in kw[i..n) is in [a-z0-9-].
xrt_all_def_dash_p(Kw, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xrt_def_dash_byte_p(al_at(Kw, I))) of
            true -> xrt_all_def_dash_p(Kw, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Test whether a column-0 form head matches def|defun|defun-local|defmacro|defvar|defconst|defstruct|defn|def-[a-z0-9-]*.
xrt_def_keyword_p(Kw) ->
    case (Kw =:= "def") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Kw =:= "defun") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Kw =:= "defun-local") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Kw =:= "defmacro") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Kw =:= "defvar") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Kw =:= "defconst") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Kw =:= "defstruct") of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case (Kw =:= "defn") of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case (al_len(Kw) >= 4) of
                                                                        true ->
                                                                            case al_truthy(exp_str:starts_with(Kw, "def-")) of
                                                                                true ->
                                                                                    xrt_all_def_dash_p(Kw, 4, al_len(Kw));
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Test whether byte c terminates the defined name token in dup_defs_check (whitespace or []()).
xrt_name_delim_p(C) ->
    case xrt_hws_byte_p(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((C =:= 10) orelse (C =:= 40) orelse (C =:= 41) orelse (C =:= 91) orelse (C =:= 93))
    end.

%% Scan forward over non-whitespace bytes to find the end of a column-0 form keyword.
xrt_scan_kw_end(Ln, I, N) ->
    case ((I < N) andalso
        (not al_truthy(xrt_hws_byte_p(al_at(Ln, I)))) andalso
        (not (al_at(Ln, I) =:= 40)) andalso
        (not (al_at(Ln, I) =:= 41)) andalso
        (not (al_at(Ln, I) =:= 91)) andalso
        (not (al_at(Ln, I) =:= 93))) of
        true -> xrt_scan_kw_end(Ln, al_wrap((I + 1)), N);
        false -> I
    end.

%% Scan forward past horizontal whitespace bytes.
xrt_skip_hws(Ln, I, N) ->
    case ((I < N) andalso al_truthy(xrt_hws_byte_p(al_at(Ln, I)))) of
        true -> xrt_skip_hws(Ln, al_wrap((I + 1)), N);
        false -> I
    end.

%% Scan forward over name token bytes (anything except whitespace, '[', ']', '(', ')').
xrt_scan_name_end(Ln, I, N) ->
    case ((I < N) andalso (not al_truthy(xrt_name_delim_p(al_at(Ln, I))))) of
        true -> xrt_scan_name_end(Ln, al_wrap((I + 1)), N);
        false -> I
    end.

%% Extract the top-level defined symbol name from a column-0 source line (plain or generic header), or return nil if not a definition.
% -spec xrt_extract_def_name(string()) -> string() | nil.
xrt_extract_def_name(Ln) ->
    N = al_len(Ln),
    case ((N < 5) orelse (not (al_at(Ln, 0) =:= 40))) of
        true -> nil;
        false ->
            KwEnd = xrt_scan_kw_end(Ln, 1, N),
            Kw = al_sub(Ln, 1, KwEnd),
            case ((not al_truthy(xrt_def_keyword_p(Kw))) orelse
                (KwEnd >= N) orelse
                (not al_truthy(xrt_hws_byte_p(al_at(Ln, KwEnd))))) of
                true -> nil;
                false ->
                    Nm0 = xrt_skip_hws(Ln, KwEnd, N),
                    NmStart = case ((Nm0 < N) andalso (al_at(Ln, Nm0) =:= 40)) of
                        true -> xrt_skip_hws(Ln, al_wrap((Nm0 + 1)), N);
                        false -> Nm0
                    end,
                    NmEnd = xrt_scan_name_end(Ln, NmStart, N),
                    case (NmEnd > NmStart) of
                        true -> al_sub(Ln, NmStart, NmEnd);
                        false -> nil
                    end
            end
    end.

%% Test whether byte c ends a bare atom for the builtin reader (xa-std-is-delim: tab, LF, CR, space, `"`, `'`, `(`,
%% `)`, `,`, `;`, backtick), so the duplicate-definition scanner opens literals exactly where parse-lisp does.
% -spec xrt_reader_delim_p(integer()) -> boolean().
xrt_reader_delim_p(C) ->
    ((C =:= 9) orelse
        (C =:= 10) orelse
        (C =:= 13) orelse
        (C =:= 32) orelse
        (C =:= 34) orelse
        (C =:= 39) orelse
        (C =:= 40) orelse
        (C =:= 41) orelse
        (C =:= 44) orelse
        (C =:= 59) orelse
        (C =:= 96)).

%% Test whether ln[i] exists and is byte b.
% -spec xrt_byte_at_p(string(), integer(), integer(), integer()) -> boolean().
xrt_byte_at_p(Ln, I, N, B) ->
    ((I < N) andalso (al_at(Ln, I) =:= B)).

%% Advance the reader's lexical state over ln[i..n): 0 = code, 34 = inside a "string", 124 = inside a |symbol| (both
%% span lines; a backslash escapes one byte). `at-tok` marks a token start, the only place `|` opens a symbol.
% -spec xrt_lex_line_state(string(), integer(), integer(), integer(), boolean()) -> integer().
xrt_lex_line_state(Ln, I, N, St, AtTok) ->
    case (I >= N) of
        true -> St;
        false ->
            C = al_at(Ln, I),
            case (not (St =:= 0)) of
                true -> case (C =:= 92) of
                    true -> xrt_lex_line_state(Ln, al_wrap((I + 2)), N, St, nil);
                    false -> case (C =:= St) of
                        true -> xrt_lex_line_state(Ln, al_wrap((I + 1)), N, 0, true);
                        false -> xrt_lex_line_state(Ln, al_wrap((I + 1)), N, St, nil)
                    end
                end;
                false -> case (not al_truthy(AtTok)) of
                    true -> case al_truthy(xrt_reader_delim_p(C)) of
                        true -> xrt_lex_line_state(Ln, I, N, 0, true);
                        false -> xrt_lex_line_state(Ln, al_wrap((I + 1)), N, 0, nil)
                    end;
                    false -> case (C =:= 59) of
                        true -> 0;
                        false -> case ((C =:= 34) orelse (C =:= 124)) of
                            true -> xrt_lex_line_state(Ln, al_wrap((I + 1)), N, C, nil);
                            false -> case (((C =:= 44) andalso al_truthy(xrt_byte_at_p(Ln, al_wrap((I + 1)), N, 64))) orelse
                                ((C =:= 35) andalso al_truthy(xrt_byte_at_p(Ln, al_wrap((I + 1)), N, 40)))) of
                                true -> xrt_lex_line_state(Ln, al_wrap((I + 2)), N, 0, true);
                                false -> case al_truthy(xrt_reader_delim_p(C)) of
                                    true -> xrt_lex_line_state(Ln, al_wrap((I + 1)), N, 0, true);
                                    false -> xrt_lex_line_state(Ln, al_wrap((I + 1)), N, 0, nil)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Return the lexical state after one whole line, skipping the byte walk when no byte can change it.
% -spec xrt_line_end_state(string(), integer()) -> integer().
xrt_line_end_state(Ln, St) ->
    case (St =:= 0) of
        true -> case ((bytes_find_byte(Ln, 0, 34) < 0) andalso (bytes_find_byte(Ln, 0, 124) < 0)) of
            true -> 0;
            false -> xrt_lex_line_state(Ln, 0, al_len(Ln), 0, true)
        end;
        false -> case ((bytes_find_byte(Ln, 0, St) < 0) andalso (bytes_find_byte(Ln, 0, 92) < 0)) of
            true -> St;
            false -> xrt_lex_line_state(Ln, 0, al_len(Ln), St, nil)
        end
    end.

%% Collect column-0 definition names from lines that start outside every multi-line string or |symbol| literal
%% (embedded source payloads hold column-0 `(defun ...` text), returning (values names state-at-EOF).
% -spec xrt_collect_def_names_lines(xrt_str_list(), integer(), xrt_str_list()) -> {xrt_str_list(), integer()}.
xrt_collect_def_names_lines(Lines, St, Acc) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> {values, Acc, St};
        false ->
            Ln = al_car(Lines),
            Nm = case (St =:= 0) of
                true -> xrt_extract_def_name(Ln);
                false -> nil
            end,
            xrt_collect_def_names_lines(
                al_cdr(Lines),
                xrt_line_end_state(Ln, St),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> al_cons(Nm, Acc)
                end
            )
    end.

%% Drop a line-0 `#!` shebang, which the builtin reader skips as a comment.
% -spec xrt_drop_shebang(xrt_str_list()) -> xrt_str_list().
xrt_drop_shebang(Lines) ->
    case ((not (Lines =:= nil orelse Lines =:= [])) andalso
        al_truthy(exp_str:starts_with(al_car(Lines), "#!"))) of
        true -> al_cdr(Lines);
        false -> Lines
    end.

%% Collect column-0 definition names across repo-relative files via pure read-file, returning (values names bad)
%% where bad lists the files that end inside a string or |symbol| literal (their line states cannot be trusted).
% !caps: !fs-ro
% -spec xrt_collect_def_names_files(string(), xrt_str_list(), xrt_str_list(), xrt_str_list()) -> {xrt_str_list(), xrt_str_list()}.
xrt_collect_def_names_files(RootDir, RelFiles, Acc, Bad) ->
    case (RelFiles =:= nil orelse RelFiles =:= []) of
        true -> {values, Acc, Bad};
        false ->
            Rel = al_car(RelFiles),
            Full = exp_sh:path_join(RootDir, Rel),
            Src = case al_truthy(exp_sh:file_p(Full)) of
                true -> read_file(Full);
                false -> ""
            end,
            {values, Acc2, St} = xrt_collect_def_names_lines(xrt_drop_shebang(exp_str:split_lines(Src)), 0, Acc),
            xrt_collect_def_names_files(
                RootDir,
                al_cdr(RelFiles),
                Acc2,
                case (St =:= 0) of
                    true -> Bad;
                    false -> al_cons(Rel, Bad)
                end
            )
    end.

%% Format the failure for files whose source ends inside a string or |symbol| literal.
% -spec xrt_unterminated_msg(xrt_str_list()) -> string().
xrt_unterminated_msg(Files) ->
    ("unterminated string or |symbol| literal (duplicate-definition scan cannot trust its line state) in:\n" ++ string_join(lists:reverse(Files), "\n") ++ "\n").

%% Scan a sorted list of strings and return sorted unique names that appear at least twice (excluding whitelist).
% -spec xrt_find_sorted_dups(xrt_str_list(), string() | nil, boolean(), xrt_str_list(), xrt_str_list()) -> xrt_str_list().
xrt_find_sorted_dups(Xs, Prev, PrevDup, Allow, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cur = al_car(Xs),
            case ((not (Prev =:= nil orelse Prev =:= [])) andalso (Cur =:= Prev)) of
                true -> case (al_truthy(PrevDup) orelse (not al_null(member(Cur, Allow)))) of
                    true -> xrt_find_sorted_dups(al_cdr(Xs), Cur, true, Allow, Acc);
                    false -> xrt_find_sorted_dups(al_cdr(Xs), Cur, true, Allow, al_cons(Cur, Acc))
                end;
                false -> xrt_find_sorted_dups(al_cdr(Xs), Cur, nil, Allow, Acc)
            end
    end.

%% Compute sorted unique duplicate definition names from an unsorted list of extracted names.
% -spec xrt_dup_names_only(xrt_str_list()) -> xrt_str_list().
xrt_dup_names_only(Names) ->
    xrt_find_sorted_dups(exp_str:sort_strings(Names), nil, nil, xrt_dup_defs_allow(), nil).

%% Check each tools/*.aln file individually for duplicate top-level definitions and unterminated literals.
% !caps: !fs-ro
% -spec xrt_dup_defs_tools_loop(string(), xrt_str_list(), xrt_str_list(), boolean()) -> {boolean(), xrt_str_list()}.
xrt_dup_defs_tools_loop(RootDir, Files, OutRev, FailP) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> {values, FailP, OutRev};
        false ->
            Rel = al_car(Files),
            {values, Names, Bad} = xrt_collect_def_names_files(RootDir, [Rel], nil, nil),
            Dups = xrt_dup_names_only(Names),
            Out1 = case (Bad =:= nil orelse Bad =:= []) of
                true -> OutRev;
                false -> al_cons(xrt_unterminated_msg(Bad), OutRev)
            end,
            Out2 = case (Dups =:= nil orelse Dups =:= []) of
                true -> Out1;
                false -> al_cons(("duplicate top-level definition in " ++ Rel ++ ":\n" ++ string_join(Dups, "\n") ++ "\n"), Out1)
            end,
            xrt_dup_defs_tools_loop(
                RootDir,
                al_cdr(Files),
                Out2,
                case FailP of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        ((not (Bad =:= nil orelse Bad =:= [])) orelse (not (Dups =:= nil orelse Dups =:= [])))
                end
            )
    end.

%% Check tools/*.aln (per file) and src/xa_*.aln (across modules, excluding xa_compiler_all.aln) for duplicate defs.
% !caps: !fs-ro
% -spec xrt_dup_defs_check(string()) -> xrt_cmd_res().
xrt_dup_defs_check(RootDir) ->
    ToolFiles = xrt_list_matching_files(RootDir, "tools", "", ".aln", nil),
    SrcFiles = xrt_list_matching_files(RootDir, "src", "xa_", ".aln", "xa_compiler_all.aln"),
    {values, Fail1, Out1} = xrt_dup_defs_tools_loop(RootDir, ToolFiles, nil, nil),
    {values, SrcNames, SrcBad} = xrt_collect_def_names_files(RootDir, SrcFiles, nil, nil),
    SrcDups = xrt_dup_names_only(SrcNames),
    Out1b = case (SrcBad =:= nil orelse SrcBad =:= []) of
        true -> Out1;
        false -> al_cons(xrt_unterminated_msg(SrcBad), Out1)
    end,
    Fail2 = case Fail1 of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not (SrcBad =:= nil orelse SrcBad =:= [])) orelse
                (not (SrcDups =:= nil orelse SrcDups =:= [])))
    end,
    Out2 = case (SrcDups =:= nil orelse SrcDups =:= []) of
        true -> Out1b;
        false -> al_cons(("duplicate top-level definition across src/xa_*.aln:\n" ++ string_join(SrcDups, "\n") ++ "\n"), Out1b)
    end,
    al_vec([
        case al_truthy(Fail2) of
            true -> 1;
            false -> 0
        end,
        bytes_concat(lists:reverse(Out2)),
        ""
    ]).

%% Scan one line of tools/bootstrap/stage0_vm.c for every `reg_builtin(vm, "<nonempty>"` registration.
xrt_scan_vm_builtins_line(Ln, Pos, N, Have) ->
    Hit = string_find(Ln, "reg_builtin(vm,", Pos),
    case (Hit < 0) of
        true -> Have;
        false ->
            P1 = xrt_skip_hws(Ln, al_wrap((Hit + 15)), N),
            case ((P1 < N) andalso (al_at(Ln, P1) =:= 34)) of
                true ->
                    Q2 = bytes_find_byte(Ln, al_wrap((P1 + 1)), 34),
                    case (Q2 < 0) of
                        true -> Have;
                        false -> case (Q2 > al_wrap((P1 + 1))) of
                            true -> Nm = al_sub(Ln, al_wrap((P1 + 1)), Q2),
                            xrt_scan_vm_builtins_line(Ln, al_wrap((Q2 + 1)), N, al_put(Have, Nm, true));
                            false -> xrt_scan_vm_builtins_line(Ln, al_wrap((Q2 + 1)), N, Have)
                        end
                    end;
                false -> xrt_scan_vm_builtins_line(Ln, al_wrap((Hit + 15)), N, Have)
            end
    end.

%% Scan tools/bootstrap/stage0_vm.c line-by-line for every `reg_builtin(vm, "<name>"` registration and return a HAMT set.
xrt_scan_vm_builtins_lines(Lines, Have) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> Have;
        false ->
            Ln = al_car(Lines),
            xrt_scan_vm_builtins_lines(al_cdr(Lines), xrt_scan_vm_builtins_line(Ln, 0, al_len(Ln), Have))
    end.

%% Find the byte offset of the first unquoted ';' comment character on a Lisp line, or n if absent.
xrt_lisp_comment_cut(Ln, I, N, InStr, Esc) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(Ln, I),
            case al_truthy(InStr) of
                true -> case al_truthy(Esc) of
                    true -> xrt_lisp_comment_cut(Ln, al_wrap((I + 1)), N, true, nil);
                    false -> case (C =:= 92) of
                        true -> xrt_lisp_comment_cut(Ln, al_wrap((I + 1)), N, true, true);
                        false -> case (C =:= 34) of
                            true -> xrt_lisp_comment_cut(Ln, al_wrap((I + 1)), N, nil, nil);
                            false -> xrt_lisp_comment_cut(Ln, al_wrap((I + 1)), N, true, nil)
                        end
                    end
                end;
                false -> case (C =:= 34) of
                    true -> xrt_lisp_comment_cut(Ln, al_wrap((I + 1)), N, true, nil);
                    false -> case (C =:= 59) of
                        true -> I;
                        false -> xrt_lisp_comment_cut(Ln, al_wrap((I + 1)), N, nil, nil)
                    end
                end
            end
    end.

%% Extract every double-quoted string literal on a comment-stripped line, deduplicating via seen map.
% -spec xrt_extract_quoted_loop(string(), integer(), integer(), xrt_str_set(), xrt_str_list()) -> {xrt_str_set(), xrt_str_list()}.
xrt_extract_quoted_loop(Ln, Pos, N, Seen, AccRev) ->
    Q1 = bytes_find_byte(Ln, Pos, 34),
    case ((Q1 < 0) orelse (al_wrap((Q1 + 1)) >= N)) of
        true -> {values, Seen, AccRev};
        false ->
            Q2 = bytes_find_byte(Ln, al_wrap((Q1 + 1)), 34),
            case (Q2 < 0) of
                true -> {values, Seen, AccRev};
                false ->
                    Nm = al_sub(Ln, al_wrap((Q1 + 1)), Q2),
                    case ((al_len(Nm) > 0) andalso (not maps:is_key(Nm, Seen))) of
                        true -> xrt_extract_quoted_loop(Ln, al_wrap((Q2 + 1)), N, al_put(Seen, Nm, true), al_cons(Nm, AccRev));
                        false -> xrt_extract_quoted_loop(Ln, al_wrap((Q2 + 1)), N, Seen, AccRev)
                    end
            end
    end.

%% Parse xat-stage0-vm-names and xat-stage0-native-only-names from tools/xa_self_test.aln lines.
% -spec xrt_parse_stage0_lists(xrt_str_list(), integer(), xrt_str_set(), xrt_str_list(), xrt_str_set(), xrt_str_list()) -> {xrt_str_list(), xrt_str_list()}.
xrt_parse_stage0_lists(Lines, Sec, SeenV, VmnRev, SeenN, NatRev) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> {values, lists:reverse(VmnRev), lists:reverse(NatRev)};
        false ->
            Ln = al_car(Lines),
            Sec2 = case al_truthy(exp_str:contains(Ln, "(def xat-stage0-vm-names")) of
                true -> 1;
                false -> case al_truthy(exp_str:contains(Ln, "(def xat-stage0-native-only-names")) of
                    true -> 2;
                    false -> case al_truthy(exp_str:contains(Ln, "(def xat-stage0-builtins-map")) of
                        true -> 0;
                        false -> Sec
                    end
                end
            end,
            case ((Sec2 =:= 1) orelse (Sec2 =:= 2)) of
                true ->
                    N = al_len(Ln),
                    Cut = xrt_lisp_comment_cut(Ln, 0, N, nil, nil),
                    Clean = case (Cut < N) of
                        true -> al_sub(Ln, 0, Cut);
                        false -> Ln
                    end,
                    case (Sec2 =:= 1) of
                        true ->
                            {values, Sv2, Vr2} = xrt_extract_quoted_loop(Clean, 0, al_len(Clean), SeenV, VmnRev),
                            xrt_parse_stage0_lists(al_cdr(Lines), Sec2, Sv2, Vr2, SeenN, NatRev);
                        false ->
                            {values, Sn2, Nr2} = xrt_extract_quoted_loop(Clean, 0, al_len(Clean), SeenN, NatRev),
                            xrt_parse_stage0_lists(al_cdr(Lines), Sec2, SeenV, VmnRev, Sn2, Nr2)
                    end;
                false -> xrt_parse_stage0_lists(al_cdr(Lines), Sec2, SeenV, VmnRev, SeenN, NatRev)
            end
    end.

%% Partition names into those missing from have (want-present = nil) or unexpectedly present (want-present = t).
% -spec xrt_filter_have(xrt_str_list(), xrt_str_set(), boolean(), xrt_str_list()) -> xrt_str_list().
xrt_filter_have(Names, Have, WantPresent, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            InH = maps:is_key(Nm, Have),
            case al_truthy(case al_truthy(WantPresent) of
                true -> InH;
                false -> (not al_truthy(InH))
            end) of
                true -> xrt_filter_have(al_cdr(Names), Have, WantPresent, al_cons(Nm, Acc));
                false -> xrt_filter_have(al_cdr(Names), Have, WantPresent, Acc)
            end
    end.

%% Pure Alien port of stage0_map_check: verify xat-stage0-vm-names vs tools/bootstrap/stage0_vm.c builtins.
% !caps: !fs-ro
% -spec xrt_stage0_map_check(string()) -> xrt_cmd_res().
xrt_stage0_map_check(RepoRoot) ->
    VmPath = exp_sh:path_join(RepoRoot, "tools/bootstrap/stage0_vm.c"),
    StPath = exp_sh:path_join(RepoRoot, "tools/self_test/xa_st_core.aln"),
    case (not al_truthy(exp_sh:file_p(VmPath))) of
        true -> al_vec([1, "", ("missing " ++ VmPath ++ "\n")]);
        false -> case (not al_truthy(exp_sh:file_p(StPath))) of
            true -> al_vec([1, "", ("missing " ++ StPath ++ "\n")]);
            false -> VmSrc = read_file(VmPath),
            Have = xrt_scan_vm_builtins_lines(exp_str:split_lines(VmSrc), #{}),
            StSrc = read_file(StPath),
            {values, Vmn, Nat} = xrt_parse_stage0_lists(exp_str:split_lines(StSrc), 0, #{}, nil, #{}, nil),
            Miss = xrt_filter_have(Vmn, Have, nil, nil),
            Both = xrt_filter_have(Nat, Have, true, nil),
            M1 = case (Miss =:= nil orelse Miss =:= []) of
                true -> nil;
                false -> [("names in xat-stage0-vm-names missing from stage0_vm.c: " ++ string_join(Miss, " "))]
            end,
            M2 = case (Both =:= nil orelse Both =:= []) of
                true -> M1;
                false -> (M1 ++ [("names in xat-stage0-native-only-names that stage0_vm.c provides (move them): " ++ string_join(Both, " "))])
            end,
            M3 = case ((Vmn =:= nil orelse Vmn =:= []) orelse (Nat =:= nil orelse Nat =:= [])) of
                true -> (M2 ++ ["could not parse the stage0 name lists"]);
                false -> M2
            end,
            case (M3 =:= nil orelse M3 =:= []) of
                true -> al_vec([0, "", ""]);
                false -> al_vec([1, (string_join(M3, "\n") ++ "\n"), ""])
            end
        end
    end.

%% Resolve an executable command token (slash path or strict PATH-order lookup along search-path).
% !caps: !fs-ro
% -spec xrt_resolve_bin_in_path(any(), string()) -> string() | nil.
xrt_resolve_bin_in_path(Bin, SearchPath) ->
    case ((not is_list(Bin)) orelse (al_len(Bin) =:= 0)) of
        true -> nil;
        false -> case al_truthy(exp_str:contains(Bin, "/")) of
            true -> case (al_truthy(exp_sh:file_p(Bin)) andalso al_truthy(exp_sh:exec_p(Bin))) of
                true -> Bin;
                false -> nil
            end;
            false -> xrt_which_in_path(Bin, SearchPath)
        end
    end.

%% Compile tools/bootstrap/stage0_vm.c with CC into a private temp dir and run --self-test ([SKIP] if CC absent).
% !caps: (!fs !exec)
% -spec xrt_stage0_vm_selftest(string(), any(), string()) -> xrt_cmd_res().
xrt_stage0_vm_selftest(RepoRoot, CcCmd, AugPath) ->
    Parts0 = exp_str:split_ws(
        case is_list(CcCmd) of
            true -> CcCmd;
            false -> ""
        end
    ),
    Parts = case (Parts0 =:= nil orelse Parts0 =:= []) of
        true -> ["cc"];
        false -> Parts0
    end,
    CcBin = al_car(Parts),
    Resolved = xrt_resolve_bin_in_path(CcBin, AugPath),
    case (Resolved =:= nil orelse Resolved =:= []) of
        true -> al_vec([0, ("[SKIP] stage0_vm --self-test: " ++ CcBin ++ " not found\n"), ""]);
        false ->
            S0d = exp_sh:mktemp_dir("alien-s0vm"),
            case (S0d =:= nil orelse S0d =:= []) of
                true -> al_vec([1, "", "stage0_vm_selftest: failed to create temp dir\n"]);
                false ->
                    OutBin = exp_sh:path_join(S0d, "stage0_vm"),
                    SrcC = exp_sh:path_join(RepoRoot, "tools/bootstrap/stage0_vm.c"),
                    Envp = [al_cons("PATH", AugPath)],
                    CompileArgv = (al_cons(Resolved, al_cdr(Parts)) ++ ["-O2", "-std=c11", "-Wall", "-Wextra", "-o", OutBin, SrcC, "-lm"]),
                    Cr = xrt_as_cmd_res(exp_sh:exec_env(Envp, CompileArgv, "")),
                    case (not (al_at(Cr, 0) =:= 0)) of
                        true ->
                            exp_sh:rm_rf(S0d),
                            Cr;
                        false ->
                            Rr = xrt_as_cmd_res(exp_sh:exec_env(Envp, [OutBin, "--self-test"], "")),
                            exp_sh:rm_rf(S0d),
                            al_vec([
                                al_at(Rr, 0),
                                xrt_combine_output(xrt_combine_output(al_at(Cr, 1), al_at(Cr, 2)), al_at(Rr, 1)),
                                al_at(Rr, 2)
                            ])
                    end
            end
    end.

%% Canonical ordered list of the 101 compiler modules matching Makefile COMPILER_MODULES.
xrt_compiler_modules() ->
    [
        "src/xa_ir_asm.aln",
        "src/xa_ir_asm_enc.aln",
        "src/xa_obj_elf.aln",
        "src/xa_obj_macho.aln",
        "src/xa_obj_coff.aln",
        "src/xa_obj_wasm.aln",
        "src/xa_stdlib.aln",
        "src/xa_stdlib_embed.aln",
        "src/xa_air.aln",
        "src/xa_air_fmt.aln",
        "src/xa_air_verify.aln",
        "src/xa_air_selftest.aln",
        "src/xa_air_lower.aln",
        "src/xa_air_lower_plan.aln",
        "src/xa_air_lower_expr.aln",
        "src/xa_air_lower_mod.aln",
        "src/xa_air_lower_dual.aln",
        "src/xa_air_lower_h2l.aln",
        "src/xa_air_lower_h2l_ops.aln",
        "src/xa_air_lower_h2l_flow.aln",
        "src/xa_air_lower_tvec.aln",
        "src/xa_ffi_abi.aln",
        "src/xa_air_rt.aln",
        "src/xa_air_rt_expand.aln",
        "src/xa_air_rt_core.aln",
        "src/xa_air_rt_core_str.aln",
        "src/xa_air_rt_link.aln",
        "src/xa_air_rt_pal.aln",
        "src/xa_air_rt_pal_ffi.aln",
        "src/xa_air_rt_pal_lib.aln",
        "src/xa_air_rt_pal_win.aln",
        "src/xa_air_rt_w1_num.aln",
        "src/xa_air_rt_w1_num_big.aln",
        "src/xa_air_rt_w1_data.aln",
        "src/xa_air_rt_w1_data_hamt_a.aln",
        "src/xa_air_rt_w1_data_hamt_b.aln",
        "src/xa_air_rt_w1_data_str.aln",
        "src/xa_air_rt_w1_data_pvec.aln",
        "src/xa_air_rt_w1_data_bytes.aln",
        "src/xa_air_rt_w1_data_poly.aln",
        "src/xa_air_rt_w1_data_aead.aln",
        "src/xa_air_rt_w1_sys.aln",
        "src/xa_air_rt_w1_sys_gc.aln",
        "src/xa_air_rt_w1_sys_gc_b.aln",
        "src/xa_air_rt_w1_sys_io.aln",
        "src/xa_air_rt_w1_fd.aln",
        "src/xa_air_rt_w1_uring.aln",
        "src/xa_air_rt_w2_sb.aln",
        "src/xa_air_rt_w2_sb_iso.aln",
        "src/xa_air_rt_w2_par.aln",
        "src/xa_air_rt_w2_par_lock.aln",
        "src/xa_air_rt_w2_par_pool.aln",
        "src/xa_air_rt_w2_par_tcp.aln",
        "src/xa_air_rt_x64_tmpl.aln",
        "src/xa_air_rt_x64_tmpl_core.aln",
        "src/xa_air_rt_x64_tmpl_num.aln",
        "src/xa_air_rt_x64_tmpl_data.aln",
        "src/xa_air_rt_x64_tmpl_sys.aln",
        "src/xa_air_rt_x64_tmpl_sb.aln",
        "src/xa_air_rt_x64_tmpl_par.aln",
        "src/xa_air_rt_x64_tmpl_pal.aln",
        "src/xa_air_opt.aln",
        "src/xa_air_opt_airh.aln",
        "src/xa_air_opt_sroa.aln",
        "src/xa_air_opt_ipa.aln",
        "src/xa_air_opt_airl_a.aln",
        "src/xa_air_opt_licm.aln",
        "src/xa_air_opt_loop.aln",
        "src/xa_air_opt_loop_vec.aln",
        "src/xa_air_opt_loop_slp.aln",
        "src/xa_air_opt_kb.aln",
        "src/xa_air_opt_airl_b.aln",
        "src/xa_air_opt_pwf.aln",
        "src/xa_air_opt_selftest.aln",
        "src/xa_air_ra.aln",
        "src/xa_air_ra_live.aln",
        "src/xa_air_ra_alloc.aln",
        "src/xa_air_ra_emit.aln",
        "src/xa_be_x64.aln",
        "src/xa_be_x64_isel_a.aln",
        "src/xa_be_x64_isel_b.aln",
        "src/xa_be_x64_term.aln",
        "src/xa_be_x64_peep.aln",
        "src/xa_be_x64_opts_a.aln",
        "src/xa_be_x64_opts_b.aln",
        "src/xa_be_x64_api.aln",
        "src/xa_be_x64_selftest_a.aln",
        "src/xa_be_x64_selftest_b.aln",
        "src/xa_be_x64_leaf.aln",
        "src/xa_be_a64.aln",
        "src/xa_be_a64_asm_a.aln",
        "src/xa_be_a64_asm_b.aln",
        "src/xa_be_a64_elf.aln",
        "src/xa_be_a64_abi.aln",
        "src/xa_be_a64_isel_a.aln",
        "src/xa_be_a64_isel_b.aln",
        "src/xa_be_a64_term.aln",
        "src/xa_be_a64_api_a.aln",
        "src/xa_be_a64_api_b.aln",
        "src/xa_be_a64_peep.aln",
        "src/xa_be_a64_prog_a.aln",
        "src/xa_be_a64_prog_b.aln",
        "src/xa_be_a64_selftest_a.aln",
        "src/xa_be_a64_selftest_b.aln",
        "src/xa_be_wasm.aln",
        "src/xa_be_wasm_isel.aln",
        "src/xa_comp_mac.aln",
        "src/xa_comp_mac_struct.aln",
        "src/xa_comp_mac_match.aln",
        "src/xa_comp_mpat.aln",
        "src/xa_comp_mac_expand.aln",
        "src/xa_comp_mac_hygiene.aln",
        "src/xa_comp_mac_module.aln",
        "src/xa_comp_traits.aln",
        "src/xa_comp_traits_mono.aln",
        "src/xa_comp_traits_prepass.aln",
        "src/xa_comp_traits_mp.aln",
        "src/xa_comp_traits_at.aln",
        "src/xa_comp_traits_xu.aln",
        "src/xa_comp_tref.aln",
        "src/xa_comp_trdyn.aln",
        "src/xa_comp_types.aln",
        "src/xa_comp_types_unify.aln",
        "src/xa_comp_types_join.aln",
        "src/xa_comp_types_bipoly.aln",
        "src/xa_comp_types_apply.aln",
        "src/xa_comp_types_chk.aln",
        "src/xa_comp_types_strict.aln",
        "src/xa_comp_o2.aln",
        "src/xa_comp_o2_rewrite.aln",
        "src/xa_comp_o2_fbip.aln",
        "src/xa_comp_o2_noalloc.aln",
        "src/xa_comp_caps.aln",
        "src/xa_comp_caps_check.aln",
        "src/xa_comp_borrow.aln",
        "src/xa_comp_effclaim.aln",
        "src/xa_comp_sym.aln",
        "src/xa_comp_vecn.aln",
        "src/xa_comp_refine.aln",
        "src/xa_comp_refine_ctr.aln",
        "src/xa_comp_rec.aln",
        "src/xa_comp_rec_ty.aln",
        "src/xa_comp_mty.aln",
        "src/xa_comp_mod.aln",
        "src/xa_comp_mod_xao.aln",
        "src/xa_comp_mod_iface.aln",
        "src/xa_comp_mod_macro.aln",
        "src/xa_comp_mod_mprelude.aln",
        "src/xa_comp_mod_mir.aln",
        "src/xa_comp_mod_tramp.aln",
        "src/xa_comp_mod_m4b.aln",
        "src/xa_comp_mod_obj.aln",
        "src/xa_comp_modscope.aln",
        "src/xa_comp_word.aln",
        "src/xa_comp_aead_x64.aln",
        "src/xa_comp_aead_a64.aln",
        "src/xa_dwarf_cfi.aln",
        "src/xa_dwarf.aln",
        "src/xa_dwarf_obj.aln",
        "src/xa_dwarf_stmt.aln",
        "src/xa_dwarf_a64.aln",
        "src/xa_dwarf_loc.aln",
        "src/xa_acr_driver.aln",
        "src/xa_acr_x64_switch.aln",
        "src/xa_acr_a64_switch.aln",
        "src/xa_acr_links.aln",
        "src/xa_acr_runtime.aln",
        "src/xa_acr_runtime_core.aln",
        "src/xa_acr_runtime_sched.aln",
        "src/xa_acr_dirty_io.aln",
        "src/xa_acr_dirty_io_pool.aln",
        "src/xa_acr_reactor.aln",
        "src/xa_acr_reactor_uring.aln",
        "src/xa_acr_reactor_core.aln",
        "src/xa_acr_reactor_net.aln",
        "src/xa_acr_reactor_node.aln",
        "src/xa_acr_reactor_tcp.aln",
        "src/xa_acr_uring_pbuf.aln",
        "src/xa_acr_par.aln",
        "src/xa_acr_pass.aln",
        "src/xa_acr_compile.aln",
        "src/xa_acr_compile_a64.aln"
    ].

%% Populate stub compiler module files under temp-dir/src for assemble atomicity verification.
% !caps: !fs
xrt_write_stub_modules(Dir, Mods) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> nil;
        false ->
            M = al_car(Mods),
            write_file(exp_sh:path_join(Dir, M), (";; " ++ M ++ "\n")),
            xrt_write_stub_modules(Dir, al_cdr(Mods))
    end.

%% Compare two regular files byte-for-byte without nesting xa-try (caller provides error boundary).
% !caps: !fs-ro
xrt_files_eq_raw(P1, P2) ->
    case al_truthy(exp_sh:file_p(P1)) of
        true ->
            case al_truthy(exp_sh:file_p(P2)) of true -> (read_file(P1) =:= read_file(P2)); false -> nil end;
        false -> nil
    end.

%% Run optional Makefile assemble stale-rebuild, failure-preservation, and SIGTERM interruption checks.
% !caps: (!fs !exec)
% -spec xrt_assemble_make_checks(string(), string(), string(), string(), string(), xrt_str_list(), string(), string(), string()) -> xrt_cmd_res().
xrt_assemble_make_checks(RepoRoot, D, Out, Expected, Last, MakeParts, MakeResolved, ToResolved, AugPath) ->
    Envp = [al_cons("PATH", AugPath), ["MAKEFLAGS"], ["MFLAGS"], ["MAKELEVEL"]],
    MkArgv = (al_cons(MakeResolved, al_cdr(MakeParts)) ++ ["--no-print-directory", "-s", "-C", D, "assemble"]),
    CpOk = exp_sh:cp_file(exp_sh:path_join(RepoRoot, "Makefile"), exp_sh:path_join(D, "Makefile")),
    case (not al_truthy(CpOk)) of
        true -> al_vec([1, "", "assemble-atomicity: failed to copy Makefile\n"]);
        false ->
            R1 = xrt_as_cmd_res(exp_sh:exec_env(Envp, MkArgv, "")),
            case (not (al_at(R1, 0) =:= 0)) of
                true -> R1;
                false -> case (not al_truthy(xrt_files_eq_raw(Out, Expected))) of
                    true -> al_vec([1, "", "assemble-atomicity: make assemble output mismatch\n"]);
                    false -> write_file(Out, "stale\n"),
                    R2 = xrt_as_cmd_res(exp_sh:exec_env(Envp, MkArgv, "")),
                    case (not (al_at(R2, 0) =:= 0)) of
                        true -> R2;
                        false -> case (not al_truthy(xrt_files_eq_raw(Out, Expected))) of
                            true -> al_vec([1, "", "assemble-atomicity: make assemble failed to rebuild stale output\n"]);
                            false -> LastBak = exp_sh:path_join(D, "last-module"),
                            case (not (al_truthy(sys_rename(Last, LastBak)) andalso al_truthy(sys_mkdir(Last)))) of
                                true -> al_vec([1, "", "assemble-atomicity: failed to replace last module with directory\n"]);
                                false ->
                                    R3 = xrt_as_cmd_res(exp_sh:exec_env(Envp, MkArgv, "")),
                                    case (al_at(R3, 0) =:= 0) of
                                        true -> al_vec([1, "", "make assemble unexpectedly succeeded on directory module\n"]);
                                        false -> case (not al_truthy(xrt_files_eq_raw(Out, Expected))) of
                                            true -> al_vec([1, "", "assemble-atomicity: make assemble clobbered output on error\n"]);
                                            false -> exp_sh:rm_rf(Last),
                                            SigSh = ("set -eu; d=\"$1\"; last=\"$2\"; out=\"$3\"; exp=\"$4\"; to_bin=\"$5\"; shift 5; " ++ "writer=\"\"; cleanup_sig() { [ -z \"$writer\" ] || { kill -TERM \"$writer\" 2>/dev/null || true; wait \"$writer\" 2>/dev/null || true; }; rm -f -- \"$last\"; }; " ++ "trap 'cleanup_sig' EXIT; trap 'cleanup_sig; trap - EXIT; exit 1' HUP INT TERM; " ++ "mkfifo \"$last\"; " ++ "\"$to_bin\" 10s \"$@\" > \"$d/interruption\" 2>&1 & writer=$!; " ++ "while :; do set -- \"$d/src\"/.xa_compiler_all.*; [ ! -s \"$1\" ] || break; " ++ "if ! kill -0 \"$writer\" 2>/dev/null; then cat \"$d/interruption\"; exit 1; fi; " ++ "sleep 0.05 2>/dev/null || sleep 1; done; " ++ "kill -TERM \"$writer\"; if wait \"$writer\" 2>/dev/null; then exit 1; fi; writer=\"\"; " ++ "rm -f -- \"$last\"; cmp \"$out\" \"$exp\""),
                                            SigArgv = (["/bin/sh", "-c", SigSh, "_", D, Last, Out, Expected, ToResolved] ++ MkArgv),
                                            R4 = xrt_as_cmd_res(exp_sh:exec_env(Envp, SigArgv, "")),
                                            sys_rename(LastBak, Last),
                                            R4
                                        end
                                    end
                            end
                        end
                    end
                end
            end
    end.

%% Return the final element of a non-empty list, or nil if empty.
% local
xrt_last_item(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_car(Xs);
            false -> xrt_last_item(al_cdr(Xs))
        end
    end.

%% Port of assemble_atomicity_check: test build/alien --assemble atomicity + optional make assemble checks.
% !caps: (!fs !exec)
% -spec xrt_assemble_atomicity_check(string(), any(), string()) -> xrt_cmd_res().
xrt_assemble_atomicity_check(RepoRoot, MakeCmd, AugPath) ->
    D = exp_sh:mktemp_dir("alien-asm"),
    case (D =:= nil orelse D =:= []) of
        true -> al_vec([1, "", "assemble-atomicity: failed to create temp dir\n"]);
        false ->
            SrcDir = exp_sh:path_join(D, "src"),
            AlienBin = exp_sh:path_join(RepoRoot, "build/alien"),
            Out = exp_sh:path_join(D, "src/xa_compiler_all.aln"),
            Expected = exp_sh:path_join(D, "expected"),
            Mods = xrt_compiler_modules(),
            LastMod = xrt_last_item(Mods),
            Last = exp_sh:path_join(D, LastMod),
            LastBak = exp_sh:path_join(D, "last-module"),
            OldLink = exp_sh:path_join(D, "old"),
            case (not al_truthy(sys_mkdir(SrcDir))) of
                true ->
                    exp_sh:rm_rf(D),
                    al_vec([1, "", "assemble-atomicity: failed to create src dir\n"]);
                false ->
                    xrt_write_stub_modules(D, Mods),
                    R0 = xrt_as_cmd_res(exp_sh:exec_cmd([AlienBin, "--assemble", SrcDir], "")),
                    case (not (al_at(R0, 0) =:= 0)) of
                        true -> exp_sh:rm_rf(D),
                        R0;
                        false -> case (not al_truthy(exp_sh:file_p(Out))) of
                            true -> exp_sh:rm_rf(D),
                            al_vec([1, "", "assemble-atomicity: build/alien --assemble produced no output\n"]);
                            false -> write_file(Expected, read_file(Out)),
                            case (not (al_truthy(sys_rename(Last, LastBak)) andalso al_truthy(sys_mkdir(Last)))) of
                                true ->
                                    exp_sh:rm_rf(D),
                                    al_vec([1, "", "assemble-atomicity: failed to stage directory module\n"]);
                                false ->
                                    R1 = xrt_as_cmd_res(exp_sh:exec_cmd([AlienBin, "--assemble", SrcDir], "")),
                                    case (al_at(R1, 0) =:= 0) of
                                        true -> exp_sh:rm_rf(D),
                                        al_vec([1, "", "build/alien --assemble unexpectedly succeeded on directory module\n"]);
                                        false -> case (not al_truthy(xrt_files_eq_raw(Out, Expected))) of
                                            true -> exp_sh:rm_rf(D),
                                            al_vec([1, "", "assemble-atomicity: build/alien --assemble clobbered output on error\n"]);
                                            false -> exp_sh:rm_rf(Last),
                                            case (not al_truthy(sys_rename(LastBak, Last))) of
                                                true ->
                                                    exp_sh:rm_rf(D),
                                                    al_vec([1, "", "assemble-atomicity: failed to restore last module\n"]);
                                                false ->
                                                    write_file(Out, "previous\n"),
                                                    HlOk = exp_sh:hardlink(Out, OldLink),
                                                    R2 = case al_truthy(HlOk) of
                                                        true -> xrt_as_cmd_res(exp_sh:exec_cmd([AlienBin, "--assemble", SrcDir], ""));
                                                        false -> al_vec([1, "", "assemble-atomicity: hardlink failed\n"])
                                                    end,
                                                    case (not (al_at(R2, 0) =:= 0)) of
                                                        true -> exp_sh:rm_rf(D),
                                                        R2;
                                                        false -> case ((not al_truthy(exp_sh:file_p(OldLink))) orelse (not (read_file(OldLink) =:= "previous\n"))) of
                                                            true -> exp_sh:rm_rf(D),
                                                            al_vec([1, "", "assemble-atomicity: build/alien --assemble overwrote hardlink in place\n"]);
                                                            false -> case (not al_truthy(xrt_files_eq_raw(Out, Expected))) of
                                                                true -> exp_sh:rm_rf(D),
                                                                al_vec([1, "", "assemble-atomicity: hardlink replacement output mismatch\n"]);
                                                                false -> Mp0 = exp_str:split_ws(
                                                                    case is_list(MakeCmd) of
                                                                        true -> MakeCmd;
                                                                        false -> ""
                                                                    end
                                                                ),
                                                                Mp = case (Mp0 =:= nil orelse Mp0 =:= []) of
                                                                    true -> ["make"];
                                                                    false -> Mp0
                                                                end,
                                                                Mbin = al_car(Mp),
                                                                Mres = xrt_resolve_bin_in_path(Mbin, AugPath),
                                                                Tres = xrt_which_in_path("timeout", AugPath),
                                                                case ((not (Mres =:= nil orelse Mres =:= [])) andalso (not (Tres =:= nil orelse Tres =:= []))) of
                                                                    true ->
                                                                        Rm = xrt_assemble_make_checks(RepoRoot, D, Out, Expected, Last, Mp, Mres, Tres, AugPath),
                                                                        exp_sh:rm_rf(D),
                                                                        Rm;
                                                                    false ->
                                                                        Sk = (case (Mres =:= nil orelse Mres =:= []) of
    true -> ("[SKIP] assemble-atomicity (make assemble checks): " ++ Mbin ++ " not found\n");
    false -> ""
end ++ case (Tres =:= nil orelse Tres =:= []) of
    true -> "[SKIP] assemble-atomicity (make assemble checks): timeout not found\n";
    false -> ""
end),
                                                                        exp_sh:rm_rf(D),
                                                                        al_vec([0, Sk, ""])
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

%% Build argv invoking a ported executable Alien script through build/alien-run.
xrt_aln_script(RepoRoot, AlnRel, ExtraArgs) ->
    [exp_sh:path_join(RepoRoot, "build/alien-run") | al_cons(AlnRel, ExtraArgs)].

%% Build argv invoking one of the kept POSIX shell scripts through /bin/sh.
xrt_sh_script(ShRel, ExtraArgs) ->
    ["/bin/sh" | al_cons(ShRel, ExtraArgs)].

%% Execute argv inside repo-root with env-pairs, skipping the cd shell wrapper when already in repo-root.
% !caps: !exec
% -spec xrt_exec_in_repo(string(), boolean(), any(), xrt_str_list()) -> xrt_cmd_res().
xrt_exec_in_repo(RepoRoot, NeedCd, EnvPairs, Argv) ->
    xrt_as_cmd_res(
        case al_truthy(NeedCd) of
            true -> exp_sh:exec_in_dir(RepoRoot, EnvPairs, Argv, "");
            false -> exp_sh:exec_env(EnvPairs, Argv, "")
        end
    ).

%% Run bench/verify/run_verify.aln --summary-selftest directly via build/alien-run (zero bash dependency).
% !caps: (!fs-ro !exec)
% -spec xrt_verify_summary_selftest(string(), boolean(), string()) -> xrt_cmd_res().
xrt_verify_summary_selftest(RepoRoot, NeedCd, ScriptPath) ->
    AlnAbs = exp_sh:path_join(RepoRoot, "bench/verify/run_verify.aln"),
    Envp = [al_cons("PATH", ScriptPath)],
    case (not al_truthy(exp_sh:file_p(AlnAbs))) of
        true -> al_vec([1, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"]);
        false ->
            xrt_exec_in_repo(
                RepoRoot,
                NeedCd,
                Envp,
                xrt_aln_script(RepoRoot, "bench/verify/run_verify.aln", ["--summary-selftest"])
            )
    end.

%% Run bench/verify/run_verify.aln directly via build/alien-run (zero bash dependency; fails closed if missing).
% !caps: (!fs-ro !exec)
% -spec xrt_run_verify_cmd(string(), boolean(), string(), xrt_str_list()) -> xrt_cmd_res().
xrt_run_verify_cmd(RepoRoot, NeedCd, ScriptPath, ExtraArgs) ->
    AlnAbs = exp_sh:path_join(RepoRoot, "bench/verify/run_verify.aln"),
    Envp = [al_cons("PATH", ScriptPath)],
    case (not al_truthy(exp_sh:file_p(AlnAbs))) of
        true -> al_vec([1, "", "[FAIL] bench/verify/run_verify.aln: file not found\n"]);
        false ->
            xrt_exec_in_repo(
                RepoRoot,
                NeedCd,
                Envp,
                xrt_aln_script(RepoRoot, "bench/verify/run_verify.aln", ExtraArgs)
            )
    end.

%% Run a raw-socket TCP wire/auth check script for a given target inside a private temp dir ([SKIP] if python3 missing).
% !caps: (!fs-ro !exec)
% -spec xrt_tcp_check(string(), boolean(), string(), string(), string()) -> xrt_cmd_res().
xrt_tcp_check(RepoRoot, NeedCd, ScriptPath, Kind, Be) ->
    IsWire = (Kind =:= "wire"),
    LabelBase = case al_truthy(IsWire) of
        true -> "tcp-wire-and-mailbox-cap";
        false -> "tcp-handshake-negative-auth"
    end,
    ShRel = case al_truthy(IsWire) of
        true -> "tests/act_tcp_check.sh";
        false -> "tests/act_auth_check.sh"
    end,
    Pfx = case al_truthy(IsWire) of
        true -> "acttcp";
        false -> "actauth"
    end,
    case ((not (Be =:= "aarch64")) andalso al_null(xrt_which_in_path("python3", ScriptPath))) of
        true -> al_vec([0, ("[SKIP] " ++ LabelBase ++ " (" ++ Be ++ "): python3 not found\n"), ""]);
        false ->
            Td = exp_sh:mktemp_dir(Pfx),
            case (Td =:= nil orelse Td =:= []) of
                true -> al_vec([1, "", (LabelBase ++ ": failed to create temp dir\n")]);
                false ->
                    Res = xrt_exec_in_repo(
                        RepoRoot,
                        NeedCd,
                        [al_cons("PATH", ScriptPath), al_cons("TARGET", Be)],
                        xrt_sh_script(ShRel, [Td])
                    ),
                    exp_sh:rm_rf(Td),
                    Res
            end
    end.

%% Run a script inside a private temp dir passed as its final argument, removing the temp dir afterward.
% !caps: (!fs-ro !exec)
% -spec xrt_temp_cmd(string(), boolean(), string(), xrt_str_list(), any()) -> xrt_cmd_res().
xrt_temp_cmd(RepoRoot, NeedCd, Pfx, ArgvPrefix, EnvPairs) ->
    Td = exp_sh:mktemp_dir(Pfx),
    case (Td =:= nil orelse Td =:= []) of
        true -> al_vec([1, "", (Pfx ++ ": failed to create temp dir\n")]);
        false ->
            Res = xrt_exec_in_repo(RepoRoot, NeedCd, EnvPairs, (ArgvPrefix ++ [Td])),
            exp_sh:rm_rf(Td),
            Res
    end.

%% Run the ELF showcase after delaying the compiler beyond the old fixed startup wait.
% !caps: (!fs !exec !try)
% -spec xrt_run_remote_jit_elf(string(), boolean(), string(), string(), string()) -> xrt_cmd_res().
xrt_run_remote_jit_elf(RepoRoot, NeedCd, ScriptPath, Bin, Work) ->
    Ck = exp_sh:rand_hex(24),
    Env = [al_cons("PATH", ScriptPath), al_cons("ALIEN_NODE_COOKIE", Ck)],
    SleepBin = exp_sh:sys_which("sleep"),
    case (SleepBin =:= nil orelse SleepBin =:= []) of
        true ->
            R = xrt_exec_in_repo(
                RepoRoot,
                NeedCd,
                Env,
                [Bin, "--call", "demo", "--args", "(\"build/alien-compiler\")"]
            ),
            al_vec([
                al_at(R, 0),
                ("[SKIP] delayed remote JIT startup: sleep not found\n" ++ al_at(R, 1)),
                al_at(R, 2)
            ]);
        false ->
            Comp = exp_sh:path_join(Work, "remote_jit_delayed_compiler"),
            Wrapper = ("#!/bin/sh\n" ++ SleepBin ++ " 1 || exit $?\nexec build/alien-compiler \"$@\"\n"),
            case al_truthy(exp_sh:write_atomic(Comp, Wrapper, 448)) of
                true -> xrt_exec_in_repo(RepoRoot, NeedCd, Env, [Bin, "--call", "demo", "--args", format_sexp([Comp])]);
                false -> al_vec([1, "", "remote_jit_tcp: failed to stage delayed compiler\n"])
            end
    end.

%% Check that a server launch failure reports the child exit and leaves no staged files behind.
% !caps: (!fs-ro !exec)
% -spec xrt_ex_remote_jit_cleanup(string(), boolean(), string(), string()) -> xrt_cmd_res().
xrt_ex_remote_jit_cleanup(RepoRoot, NeedCd, ScriptPath, Bin) ->
    Td = exp_sh:mktemp_dir("rjitfail"),
    case (Td =:= nil orelse Td =:= []) of
        true -> al_vec([1, "", "remote_jit_tcp cleanup: failed to create temp dir"]);
        false ->
            Env = [
                al_cons("PATH", ScriptPath),
                al_cons("TMPDIR", Td),
                al_cons("ALIEN_NODE_BIND", "127.0.0.1"),
                al_cons("ALIEN_NODE_COOKIE", exp_sh:rand_hex(24))
            ],
            R = xrt_exec_in_repo(
                RepoRoot,
                NeedCd,
                Env,
                [Bin, "--call", "demo", "--args", format_sexp([exp_sh:path_join(Td, "missing-compiler")])]
            ),
            Left = sys_readdir(Td),
            Cleaned = exp_sh:rm_rf(Td),
            case (not ((al_at(R, 0) =:= 1) andalso
                al_truthy(exp_str:contains(al_at(R, 2), "Remote JIT server exited (rc=127):")))) of
                true -> al_vec([
                    1,
                    al_at(R, 1),
                    ("remote_jit_tcp cleanup: expected the server's launch failure: " ++ al_at(R, 2))
                ]);
                false -> case al_truthy(Left) of
                    true -> al_vec([1, "", ("remote_jit_tcp cleanup: staging directory leaked: " ++ format_sexp(Left))]);
                    false -> case (Cleaned =:= nil orelse Cleaned =:= []) of
                        true -> al_vec([1, "", "remote_jit_tcp cleanup: failed to remove test temp dir"]);
                        false -> al_vec([0, "", ""])
                    end
                end
            end
    end.

%% Compile examples/remote_jit_tcp.aln into the runner's private work directory and run it against a delayed
%% build/alien-compiler JIT server, requiring the exact shipped-AST reply.
% !caps: (!fs !exec !try)
% -spec xrt_ex_remote_jit(string(), boolean(), string(), string()) -> xrt_cmd_res().
xrt_ex_remote_jit(RepoRoot, NeedCd, ScriptPath, Work) ->
    Want = "(remote-jit-ok #<pid:1.1> (shipped-ast 2000000000000000000000000000000 4))",
    Bin = exp_sh:path_join(Work, "ex_remote_jit"),
    Env0 = [al_cons("PATH", ScriptPath)],
    R1 = xrt_exec_in_repo(
        RepoRoot,
        NeedCd,
        Env0,
        ["build/alien", "--file", "examples/remote_jit_tcp.aln", "--out-elf", Bin]
    ),
    case (not (al_at(R1, 0) =:= 0)) of
        true -> R1;
        false ->
            R2 = xrt_run_remote_jit_elf(RepoRoot, NeedCd, ScriptPath, Bin, Work),
            Out2 = exp_str:rstrip_nl(al_at(R2, 1)),
            BaseOut = xrt_combine_output(al_at(R1, 1), (Out2 ++ "\n")),
            BaseErr = xrt_combine_output(al_at(R1, 2), al_at(R2, 2)),
            case (not (al_at(R2, 0) =:= 0)) of
                true -> al_vec([al_at(R2, 0), xrt_combine_output(al_at(R1, 1), al_at(R2, 1)), BaseErr]);
                false -> case (not al_truthy(exp_str:ends_with(Out2, Want))) of
                    true -> al_vec([
                        1,
                        xrt_combine_output(al_at(R1, 1), ("FAIL: remote_jit_tcp unexpected output: " ++ Out2 ++ "\n")),
                        BaseErr
                    ]);
                    false -> R3 = xrt_ex_remote_jit_cleanup(RepoRoot, NeedCd, ScriptPath, Bin),
                    al_vec([
                        al_at(R3, 0),
                        xrt_combine_output(BaseOut, al_at(R3, 1)),
                        xrt_combine_output(BaseErr, al_at(R3, 2))
                    ])
                end
            end
    end.

%% Compile and run the loopback exchange in both a native binary and two evaluator processes.
% !caps: (!fs-ro !exec)
% -spec xrt_ex_tcp_actors(string(), boolean(), string(), string()) -> xrt_cmd_res().
xrt_ex_tcp_actors(RepoRoot, NeedCd, ScriptPath, Work) ->
    Bin = exp_sh:path_join(Work, "ex_tcp_actors"),
    Env0 = [al_cons("PATH", ScriptPath)],
    R1 = xrt_exec_in_repo(
        RepoRoot,
        NeedCd,
        Env0,
        ["build/alien", "--file", "examples/tcp_actors.aln", "--out-elf", Bin]
    ),
    case (not (al_at(R1, 0) =:= 0)) of
        true -> R1;
        false ->
            Env = [al_cons("ALIEN_NODE_BIND", "127.0.0.1") | al_cons(al_cons("ALIEN_NODE_COOKIE", exp_sh:rand_hex(24)), Env0)],
            R2 = xrt_exec_in_repo(RepoRoot, NeedCd, Env, [Bin, "--call", "demo"]),
            case (not (al_at(R2, 0) =:= 0)) of
                true -> R2;
                false ->
                    R3 = xrt_exec_in_repo(
                        RepoRoot,
                        NeedCd,
                        Env,
                        [
                            "build/alien-eval",
                            "--eval-file",
                            "examples/tcp_actors.aln",
                            "--call",
                            "demo-with-server",
                            "--args",
                            "((\"build/alien-eval\" \"--eval-file\" \"examples/tcp_actors.aln\"))"
                        ]
                    ),
                    Want = "(tcp-actors-ok 2000000000000000000000000000000 4)",
                    case (not (al_at(R3, 0) =:= 0)) of
                        true -> R3;
                        false -> case (not ((exp_str:rstrip_nl(al_at(R2, 1)) =:= Want) andalso (exp_str:rstrip_nl(al_at(R3, 1)) =:= Want))) of
                            true -> al_vec([
                                1,
                                xrt_combine_output(al_at(R2, 1), al_at(R3, 1)),
                                "TCP actor exchange returned an unexpected result"
                            ]);
                            false -> al_vec([
                                0,
                                xrt_combine_output(al_at(R1, 1), al_at(R2, 1)),
                                xrt_combine_output(al_at(R1, 2), al_at(R2, 2))
                            ])
                        end
                    end
            end
    end.

%% Construct a tagged job spec vector #(kind label log-save payload).
% -spec xrt_mk_job(atom(), string(), string(), any()) -> xrt_job().
xrt_mk_job(Kind, Label, LogSave, Payload) ->
    al_vec([Kind, Label, LogSave, Payload]).

%% Construct a plain external command job spec #(cmd label log-save #(argv env-pairs cwd timeout-secs)).
% -spec xrt_cmd_job(string(), string(), xrt_str_list(), any(), any(), any()) -> xrt_job().
xrt_cmd_job(Label, LogSave, Argv, EnvPairs, Cwd, TimeoutSecs) ->
    xrt_mk_job(cmd, Label, LogSave, al_vec([Argv, EnvPairs, Cwd, TimeoutSecs])).

%% Return the first n elements of xs in order.
% local
% -spec xrt_take_n(any(), integer(), any()) -> any().
xrt_take_n(Xs, N, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> lists:reverse(Acc);
        false -> xrt_take_n(al_cdr(Xs), al_wrap((N - 1)), al_cons(al_car(Xs), Acc))
    end.

%% Drop the first n elements of xs and return the remaining tail.
% local
% -spec xrt_drop_n(any(), integer()) -> any().
xrt_drop_n(Xs, N) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> Xs;
        false -> xrt_drop_n(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Run build/alien-fmt --check in bounded argv batches so large shard counts never overflow sys-exec argv limits.
% local
% !caps: !exec
% -spec xrt_fmt_check_batched(any(), any(), any(), string(), string(), integer()) -> xrt_cmd_res().
xrt_fmt_check_batched(Files, Envp, Dir, OutAcc, ErrAcc, RcAcc) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> al_vec([RcAcc, OutAcc, ErrAcc]);
        false ->
            Batch = xrt_take_n(Files, 100, nil),
            Rest = xrt_drop_n(Files, 100),
            Argv = ["build/alien-fmt" | al_cons("--check", Batch)],
            R = xrt_as_cmd_res(
                case (Dir =:= nil orelse Dir =:= []) of
                    true -> exp_sh:exec_env(Envp, Argv, "");
                    false -> exp_sh:exec_in_dir(Dir, Envp, Argv, "")
                end
            ),
            Rc2 = case (not (al_at(R, 0) =:= 0)) of
                true -> al_at(R, 0);
                false -> RcAcc
            end,
            xrt_fmt_check_batched(
                Rest,
                Envp,
                Dir,
                xrt_combine_output(OutAcc, al_at(R, 1)),
                xrt_combine_output(ErrAcc, al_at(R, 2)),
                Rc2
            )
    end.

%% Execute one tagged job; the caller owns the outer error boundary for reporting unhandled failures.
% !caps: (!io !fs !exec !try)
% -spec xrt_exec_job(xrt_job()) -> xrt_job_res().
xrt_exec_job(Job) ->
    Kind = al_at(Job, 0),
    Pay = al_at(Job, 3),
    T0 = sys_time_ns(),
    Res = case (Kind =:= cmd) of
        true -> Argv = al_at(Pay, 0),
        Envp = al_at(Pay, 1),
        Dir = al_at(Pay, 2),
        Tsecs = al_at(Pay, 3),
        xrt_as_cmd_res(
            case ((Dir =:= nil orelse Dir =:= []) andalso (Tsecs =:= nil orelse Tsecs =:= [])) of
                true -> exp_sh:exec_env(Envp, Argv, "");
                false -> case (Dir =:= nil orelse Dir =:= []) of
                    true -> exp_sh:exec_timeout(Tsecs, Envp, Argv, "");
                    false -> case (Tsecs =:= nil orelse Tsecs =:= []) of
                        true -> exp_sh:exec_in_dir(Dir, Envp, Argv, "");
                        false -> ShArgv = ["/bin/sh" | ["-c" | ["CDPATH=; d=\"$1\"; case \"$d\" in -) d=\"./-\";; esac; cd -- \"$d\" && shift && exec -- \"$@\"" | ["_" | al_cons(Dir, Argv)]]]],
                        exp_sh:exec_timeout(Tsecs, Envp, ShArgv, "")
                    end
                end
            end
        );
        false -> case (Kind =:= 'temp-cmd') of
            true -> xrt_temp_cmd(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), al_at(Pay, 3), al_at(Pay, 4));
            false -> case (Kind =:= 'dup-defs') of
                true -> xrt_dup_defs_check(Pay);
                false -> case (Kind =:= 'stage0-map') of
                    true -> xrt_stage0_map_check(Pay);
                    false -> case (Kind =:= 'stage0-vm') of
                        true -> xrt_stage0_vm_selftest(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2));
                        false -> case (Kind =:= 'assemble-atomicity') of
                            true -> xrt_assemble_atomicity_check(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2));
                            false -> case (Kind =:= 'fmt-check') of
                                true -> xrt_fmt_check_batched(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), "", "", 0);
                                false -> case (Kind =:= 'verify-selftest') of
                                    true -> xrt_verify_summary_selftest(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2));
                                    false -> case (Kind =:= 'verify-cmd') of
                                        true -> xrt_run_verify_cmd(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), al_at(Pay, 3));
                                        false -> case (Kind =:= 'tcp-check') of
                                            true -> xrt_tcp_check(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), al_at(Pay, 3), al_at(Pay, 4));
                                            false -> case (Kind =:= 'ex-remote-jit') of
                                                true -> xrt_ex_remote_jit(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), al_at(Pay, 3));
                                                false -> case (Kind =:= 'ex-tcp-actors') of
                                                    true -> xrt_ex_tcp_actors(al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), al_at(Pay, 3));
                                                    false -> al_vec([1, "", ("alien-runner: unknown job kind: " ++ al_str(Kind))])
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
    end,
    T1 = sys_time_ns(),
    Ms = case (T1 > T0) of
        true -> al_div((T1 - T0), 1000000);
        false -> 0
    end,
    al_vec([al_at(Res, 0), al_at(Res, 1), al_at(Res, 2), Ms]).

%% Execute one job spec guarded by a single-depth xa-try boundary, returning #(rc out err elapsed-ms).
% !caps: (!io !fs !exec !try)
% -spec xrt_exec_job_safe(xrt_job()) -> xrt_job_res().
xrt_exec_job_safe(Job) ->
    T0 = sys_time_ns(),
    Tr = al_try(fun() -> xrt_exec_job(Job) end),
    case (al_at(Tr, 0) =:= ok) of
        true -> al_at(Tr, 1);
        false ->
            T1 = sys_time_ns(),
            Ms = case (T1 > T0) of
                true -> al_div((T1 - T0), 1000000);
                false -> 0
            end,
            al_vec([1, "", ("alien-runner: unhandled step error: " ++ al_str(al_at(Tr, 1)) ++ "\n"), Ms])
    end.

%% Run one job serially and record its output and verdict in runner state (no duration suffix on serial runs).
% !caps: (!io !fs !exec !try)
% -spec xrt_run_serial_step(xrt_state(), xrt_job()) -> xrt_state().
xrt_run_serial_step(St, Job) ->
    Res = xrt_exec_job_safe(Job),
    Comb = xrt_combine_output(al_at(Res, 1), al_at(Res, 2)),
    xrt_record_step(St, al_at(Job, 1), Comb, al_at(Res, 0), "", al_at(Job, 2)).

%% Run a list of jobs serially in order, threading runner state.
% !caps: (!io !fs !exec !try)
% -spec xrt_run_serial_list(xrt_state(), list(xrt_job())) -> xrt_state().
xrt_run_serial_list(St, Jobs) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> St;
        false -> xrt_run_serial_list(xrt_run_serial_step(St, al_car(Jobs)), al_cdr(Jobs))
    end.

%% Test whether every job in jobs has kind 'cmd so the wave can delegate directly to exp.sh/run-parallel.
% -spec xrt_all_cmd_jobs_p(list(xrt_job())) -> boolean().
xrt_all_cmd_jobs_p(Jobs) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> true;
        false -> case (al_at(al_car(Jobs), 0) =:= cmd) of
            true -> xrt_all_cmd_jobs_p(al_cdr(Jobs));
            false -> nil
        end
    end.

%% Convert a list of 'cmd jobs into exp.sh/run-parallel 5-element spec vectors #(id argv env-pairs cwd timeout-secs).
% -spec xrt_jobs_to_sh_specs(list(xrt_job()), any()) -> any().
xrt_jobs_to_sh_specs(Jobs, Acc) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            J = al_car(Jobs),
            Pay = al_at(J, 3),
            xrt_jobs_to_sh_specs(
                al_cdr(Jobs),
                al_cons(al_vec([al_at(J, 1), al_at(Pay, 0), al_at(Pay, 1), al_at(Pay, 2), al_at(Pay, 3)]), Acc)
            )
    end.

%% Replay ordered subprocess results; missing or mismatched records must never turn into a passing wave.
% !caps: (!io !fs !try)
% -spec xrt_record_sh_results(xrt_state(), list(xrt_job()), any()) -> xrt_state().
xrt_record_sh_results(St, Jobs, Results) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> case (Results =:= nil orelse Results =:= []) of
            true -> St;
            false -> xrt_record_step(St, "unexpected extra wave result", "", 1, "", "")
        end;
        false -> J = al_car(Jobs),
        Label = al_at(J, 1),
        R = al_car(Results),
        St2 = case (Results =:= nil orelse Results =:= []) of
            true -> xrt_record_step(St, Label, "[FAIL] wave job produced no result\n", 1, "", al_at(J, 2));
            false -> case (not (al_at(R, 0) =:= Label)) of
                true -> xrt_record_step(St, Label, "[FAIL] wave result does not match its job\n", 1, "", al_at(J, 2));
                false -> Comb = xrt_combine_output(al_at(R, 2), al_at(R, 3)),
                SecStr = (al_str(al_div(al_at(R, 4), 1000)) ++ "s"),
                xrt_record_step(St, Label, Comb, al_at(R, 1), SecStr, al_at(J, 2))
            end
        end,
        xrt_record_sh_results(St2, al_cdr(Jobs), al_cdr(Results))
    end.

%% OS-thread worker actor loop executing heterogeneous wave jobs until receiving a nil shutdown sentinel.
% !caps: (!io !fs !exec !actors !try)
% -spec xrt_wave_worker_loop(pid()) -> any().
xrt_wave_worker_loop(Parent) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (Msg =:= nil orelse Msg =:= []) of
        true -> nil;
        false ->
            Idx = al_at(Msg, 0),
            Job = al_at(Msg, 1),
            Res = xrt_exec_job_safe(Job),
            (Parent ! al_vec(['xrt-done', self(), Idx, Res])),
            xrt_wave_worker_loop(Parent)
    end.

%% Tag each job with its 0-based submission index, returning (values total indexed-items).
% -spec xrt_index_jobs(list(xrt_job()), integer(), list(xrt_idx_job())) -> {integer(), list(xrt_idx_job())}.
xrt_index_jobs(Jobs, Idx, Acc) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> {values, Idx, lists:reverse(Acc)};
        false -> xrt_index_jobs(al_cdr(Jobs), al_wrap((Idx + 1)), al_cons(al_vec([Idx, al_car(Jobs)]), Acc))
    end.

%% Spawn and monitor nw bounded OS-thread worker actors reporting back to parent.
% !caps: (!io !fs !exec !actors !try)
% -spec xrt_spawn_workers(pid(), integer(), list(pid())) -> list(pid()).
xrt_spawn_workers(Parent, Nw, Acc) ->
    case (Nw =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xrt_wave_worker_loop(Parent) end),
            erlang:monitor(process, Pid),
            xrt_spawn_workers(Parent, al_wrap((Nw - 1)), al_cons(Pid, Acc))
    end.

%% Build a HAMT membership set tracking monitored worker PIDs whose DOWN notices have not yet been drained.
% -spec xrt_init_live(list(pid()), xrt_pid_set()) -> xrt_pid_set().
xrt_init_live(Pids, Acc) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> Acc;
        false -> xrt_init_live(al_cdr(Pids), al_put(Acc, al_car(Pids), true))
    end.

%% Dispatch one initial job to each worker actor and return (values rem-jobs pending active-map).
% !caps: !actors
% -spec xrt_dispatch_init(list(pid()), list(xrt_idx_job()), integer(), xrt_active_map()) -> {list(xrt_idx_job()), integer(), xrt_active_map()}.
xrt_dispatch_init(Pids, Items, Pending, Active) ->
    case ((Pids =:= nil orelse Pids =:= []) orelse (Items =:= nil orelse Items =:= [])) of
        true -> {values, Items, Pending, Active};
        false ->
            Wpid = al_car(Pids),
            Item = al_car(Items),
            (Wpid ! Item),
            xrt_dispatch_init(al_cdr(Pids), al_cdr(Items), al_wrap((Pending + 1)), al_put(Active, Wpid, Item))
    end.

%% Synthesize failure results for queued items if every monitored worker crashes unexpectedly.
% -spec xrt_fail_remaining(list(xrt_idx_job()), any(), xrt_res_map()) -> xrt_res_map().
xrt_fail_remaining(RemItems, Reason, Results) ->
    case (RemItems =:= nil orelse RemItems =:= []) of
        true -> Results;
        false ->
            Item = al_car(RemItems),
            Idx = al_at(Item, 0),
            ErrRes = al_vec([
                1,
                "",
                ("[FAIL] wave job wrapper died without reporting a result: " ++ al_str(Reason) ++ "\n"),
                0
            ]),
            xrt_fail_remaining(al_cdr(RemItems), Reason, al_put(Results, Idx, ErrRes))
    end.

%% Coordinator loop collecting OS-thread worker results and monitor DOWN notices while feeding queued jobs.
% !caps: !actors
% -spec xrt_wave_coord_loop(list(xrt_idx_job()), integer(), xrt_res_map(), xrt_active_map(), xrt_pid_set()) -> {xrt_res_map(), xrt_pid_set()}.
xrt_wave_coord_loop(RemItems, Pending, Results, Active, Live) ->
    case (Pending =< 0) of
        true -> {values, Results, Live};
        false ->
            Ev = receive
                {al_vec, ['xrt-done', Wpid, Idx, Res]} ->
                    case maps:is_key(Wpid, Live) of
                        true -> al_vec([done, Wpid, Idx, Res]);
                        false -> error(invalid_message)
                    end;
                [down, Wpid_1, Reason] ->
                    case maps:is_key(Wpid_1, Live) of
                        true -> al_vec([down, Wpid_1, Reason]);
                        false -> error(invalid_message)
                    end
            end,
            case (al_at(Ev, 0) =:= done) of
                true ->
                    Wpid_2 = al_at(Ev, 1),
                    Idx_1 = al_at(Ev, 2),
                    Res_1 = al_at(Ev, 3),
                    Results1 = al_put(Results, Idx_1, Res_1),
                    Active1 = case maps:is_key(Wpid_2, Active) of
                        true -> maps:remove(Wpid_2, Active);
                        false -> Active
                    end,
                    case (RemItems =:= nil orelse RemItems =:= []) of
                        true ->
                            (Wpid_2 ! nil),
                            xrt_wave_coord_loop(nil, al_wrap((Pending - 1)), Results1, Active1, Live);
                        false ->
                            Nxt = al_car(RemItems),
                            (Wpid_2 ! Nxt),
                            xrt_wave_coord_loop(al_cdr(RemItems), Pending, Results1, al_put(Active1, Wpid_2, Nxt), Live)
                    end;
                false ->
                    Wpid_3 = al_at(Ev, 1),
                    Reason_1 = al_at(Ev, 2),
                    Live1 = maps:remove(Wpid_3, Live),
                    case (not maps:is_key(Wpid_3, Active)) of
                        true -> xrt_wave_coord_loop(RemItems, Pending, Results, Active, Live1);
                        false ->
                            Item = maps:get(Wpid_3, Active, nil),
                            Idx_2 = al_at(Item, 0),
                            ErrRes = al_vec([
                                1,
                                "",
                                ("[FAIL] wave job wrapper died without reporting a result: " ++ al_str(Reason_1) ++ "\n"),
                                0
                            ]),
                            Results1_1 = al_put(Results, Idx_2, ErrRes),
                            Active1_1 = maps:remove(Wpid_3, Active),
                            Pending1 = al_wrap((Pending - 1)),
                            case ((Pending1 =< 0) andalso (is_list(RemItems) andalso RemItems =/= [])) of
                                true -> {values, xrt_fail_remaining(RemItems, Reason_1, Results1_1), Live1};
                                false -> xrt_wave_coord_loop(RemItems, Pending1, Results1_1, Active1_1, Live1)
                            end
                    end
            end
    end.

%% Drain remaining worker monitor DOWN notices so none leak into subsequent wave calls.
% !caps: !actors
% -spec xrt_drain_downs(xrt_pid_set()) -> any().
xrt_drain_downs(Live) ->
    case (al_len(Live) =< 0) of
        true -> nil;
        false ->
            Wpid = receive
                [down, P, _] ->
                    case maps:is_key(P, Live) of
                        true -> P;
                        false -> error(invalid_message)
                    end
            end,
            xrt_drain_downs(maps:remove(Wpid, Live))
    end.

%% Replay indexed actor-pool results 0..total-1 in deterministic submission order into runner state.
% !caps: (!io !fs !try)
% -spec xrt_record_actor_results(xrt_state(), list(xrt_job()), integer(), xrt_res_map()) -> xrt_state().
xrt_record_actor_results(St, Jobs, Idx, Results) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> St;
        false ->
            J = al_car(Jobs),
            Raw = case maps:is_key(Idx, Results) of
                true -> maps:get(Idx, Results, nil);
                false -> nil
            end,
            R = case (not (Raw =:= nil orelse Raw =:= [])) of
                true -> Raw;
                false -> al_vec([1, "", "[FAIL] wave job produced no result\n", 0])
            end,
            Comb = xrt_combine_output(al_at(R, 1), al_at(R, 2)),
            SecStr = (al_str(al_div(al_at(R, 3), 1000)) ++ "s"),
            St2 = xrt_record_step(St, al_at(J, 1), Comb, al_at(R, 0), SecStr, al_at(J, 2)),
            xrt_record_actor_results(St2, al_cdr(Jobs), al_wrap((Idx + 1)), Results)
    end.

%% Clamp a wave worker count to 1..64 so high -j values are not artificially capped to 16 on Wave 1.
% -spec xrt_clamp_wave_jobs(any()) -> integer().
xrt_clamp_wave_jobs(N) ->
    case (not is_number(N)) of
        true -> 1;
        false -> case (N < 1) of
            true -> 1;
            false -> case (N > 64) of
                true -> 64;
                false -> N
            end
        end
    end.

%% Identify known multi-second Wave 1 and example jobs so LPT scheduling dispatches them first to minimize straggler tails.
% local
% -spec xrt_heavy_job_p(string()) -> boolean().
xrt_heavy_job_p(Label) ->
    ((Label =:= "air-m6-selfhost") orelse
        (Label =:= "air-m4b-selftest") orelse
        (Label =:= "air-m5b-selftest") orelse
        (Label =:= "alien-fmt --check") orelse
        (Label =:= "alien-ir-verify --self-test") orelse
        (Label =:= "cli-flag-handling") orelse
        (Label =:= "air-m3-selftest") orelse
        (Label =:= "air-m4b-jit-selftest") orelse
        (Label =:= "air-m6-features") orelse
        (Label =:= "alien-s-selftest") orelse
        (Label =:= "alien-s-num-selftest") orelse
        (Label =:= "sync-doc-links --check") orelse
        (Label =:= "stage0_vm --self-test") orelse
        (Label =:= "alien-opt --self-test") orelse
        (Label =:= "alien-render --self-test") orelse
        (Label =:= "alien-verify --self-test") orelse
        (Label =:= "example: remote_jit_tcp.aln") orelse
        (Label =:= "example: macros_demo.aln") orelse
        (Label =:= "example: tcp_actors.aln")).

%% Partition indexed wave items into heavy-first LPT dispatch order while keeping original 0-based indices for deterministic replay.
% local
% -spec xrt_prioritize_items(list(xrt_idx_job()), list(xrt_idx_job()), list(xrt_idx_job())) -> list(xrt_idx_job()).
xrt_prioritize_items(Items, Heavy, Light) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> (lists:reverse(Heavy) ++ lists:reverse(Light));
        false ->
            It = al_car(Items),
            Lbl = al_at(al_at(It, 1), 1),
            case al_truthy(xrt_heavy_job_p(Lbl)) of
                true -> xrt_prioritize_items(al_cdr(Items), al_cons(It, Heavy), Light);
                false -> xrt_prioritize_items(al_cdr(Items), Heavy, al_cons(It, Light))
            end
    end.

%% Execute a wave of jobs using the monitored OS-thread actor pool with LPT dispatch and deterministic submission-order replay.
% !caps: (!io !fs !exec !actors !try)
% -spec xrt_run_wave_actors(xrt_state(), any(), list(xrt_job())) -> xrt_state().
xrt_run_wave_actors(St, MaxJobs, Jobs) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> St;
        false ->
            Mj = xrt_clamp_wave_jobs(MaxJobs),
            {values, Total, Items} = xrt_index_jobs(Jobs, 0, nil),
            DispatchItems = xrt_prioritize_items(Items, nil, nil),
            Nw = case (Mj < Total) of
                true -> Mj;
                false -> Total
            end,
            Pids = xrt_spawn_workers(self(), Nw, nil),
            Live0 = xrt_init_live(Pids, #{}),
            {values, Rem, Pend, Active} = xrt_dispatch_init(Pids, DispatchItems, 0, #{}),
            {values, ResMap, LiveRem} = xrt_wave_coord_loop(Rem, Pend, #{}, Active, Live0),
            _Drain = xrt_drain_downs(LiveRem),
            xrt_record_actor_results(St, Jobs, 0, ResMap)
    end.

%% Execute a wave of jobs with bounded concurrency (delegating pure-cmd waves to exp.sh/run-parallel).
% !caps: (!io !fs !exec !actors !try)
% -spec xrt_run_wave(xrt_state(), any(), list(xrt_job())) -> xrt_state().
xrt_run_wave(St, MaxJobs, Jobs) ->
    case (Jobs =:= nil orelse Jobs =:= []) of
        true -> St;
        false -> case al_truthy(xrt_all_cmd_jobs_p(Jobs)) of
            true -> Mj = xrt_cap16(
                case is_number(MaxJobs) of
                    true -> MaxJobs;
                    false -> 1
                end
            ),
            Specs = xrt_jobs_to_sh_specs(Jobs, nil),
            Results = exp_sh:run_parallel(Mj, Specs),
            xrt_record_sh_results(St, Jobs, Results);
            false -> xrt_run_wave_actors(St, MaxJobs, Jobs)
        end
    end.

%% Collect xa_*.aln files from tool shard subdirectories under tools/ (excluding cli, scripts, bootstrap, ci).
% local
% !caps: !fs-ro
xrt_tool_shard_files_loop(RepoRoot, ToolsAbs, Entries, Acc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Acc;
        false ->
            E = al_car(Entries),
            case ((E =:= ".") orelse
                (E =:= "..") orelse
                al_truthy(exp_str:starts_with(E, ".")) orelse
                (E =:= "cli") orelse
                (E =:= "scripts") orelse
                (E =:= "bootstrap") orelse
                (E =:= "ci")) of
                true -> xrt_tool_shard_files_loop(RepoRoot, ToolsAbs, al_cdr(Entries), Acc);
                false ->
                    SubAbs = exp_sh:path_join(ToolsAbs, E),
                    case al_truthy(exp_sh:dir_p(SubAbs)) of
                        true ->
                            RelDir = ("tools/" ++ E),
                            xrt_tool_shard_files_loop(
                                RepoRoot,
                                ToolsAbs,
                                al_cdr(Entries),
                                (Acc ++ xrt_list_matching_files(RepoRoot, RelDir, "xa_", ".aln", nil))
                            );
                        false -> xrt_tool_shard_files_loop(RepoRoot, ToolsAbs, al_cdr(Entries), Acc)
                    end
            end
    end.

%% Discover all xa_*.aln tool shard files across tools/<subdir>/ (excluding tools/cli/).
% local
% !caps: !fs-ro
xrt_tool_shard_files(RepoRoot) ->
    ToolsAbs = exp_sh:path_join(RepoRoot, "tools"),
    case (not al_truthy(exp_sh:dir_p(ToolsAbs))) of
        true -> nil;
        false -> xrt_tool_shard_files_loop(RepoRoot, ToolsAbs, exp_str:sort_strings(sys_readdir(ToolsAbs)), nil)
    end.

%% Static benchmark source paths checked by alien-fmt --check.
% local
xrt_fmt_check_bench_files() ->
    [
        "bench/vib_rotor/alien_arm.aln",
        "bench/vib_rotor/run.aln",
        "bench/plasma_mhd/alien_arm.aln",
        "bench/plasma_mhd/run.aln",
        "bench/echem_battery/alien_arm.aln",
        "bench/echem_battery/run.aln",
        "bench/power_grid/alien_arm.aln",
        "bench/power_grid/run.aln",
        "bench/astro_ephem/alien_arm.aln",
        "bench/astro_ephem/run.aln",
        "bench/rf_network/alien_arm.aln",
        "bench/rf_network/run.aln",
        "bench/sph_xpbd/alien_arm.aln",
        "bench/sph_xpbd/run.aln",
        "bench/color_cie/alien_arm.aln",
        "bench/color_cie/run.aln",
        "bench/mvg/alien_arm.aln",
        "bench/mvg/run.aln",
        "bench/sharm_optics/alien_arm.aln",
        "bench/sharm_optics/run.aln",
        "bench/mplan/alien_arm.aln",
        "bench/mplan/run.aln",
        "bench/poly2d/alien_arm.aln",
        "bench/poly2d/run.aln",
        "bench/gopt/alien_arm.aln",
        "bench/gopt/run.aln",
        "bench/heat_transfer/alien_arm.aln",
        "bench/heat_transfer/run.aln",
        "bench/manifold/alien_arm.aln",
        "bench/manifold/run.aln",
        "bench/bvp_colloc/alien_arm.aln",
        "bench/bvp_colloc/run.aln",
        "bench/tomo_radon/alien_arm.aln",
        "bench/tomo_radon/run.aln",
        "bench/struct_frame/alien_arm.aln",
        "bench/struct_frame/run.aln",
        "bench/sat/run.aln",
        "bench/sat/sat_alien.aln",
        "bench/sat/dlx_alien.aln",
        "bench/sat/maxsat_alien.aln",
        "bench/specfn/alien_arm.aln",
        "bench/specfn/run.aln",
        "bench/seis_ray/alien_arm.aln",
        "bench/seis_ray/run.aln",
        "bench/quad_nd/alien_arm.aln",
        "bench/quad_nd/run.aln",
        "bench/pcloud/alien_arm.aln",
        "bench/pcloud/run.aln",
        "bench/robo/alien_arm.aln",
        "bench/robo/run.aln",
        "bench/pgm/alien_arm.aln",
        "bench/pgm/run.aln",
        "bench/interp_rbf/alien_arm.aln",
        "bench/interp_rbf/run.aln",
        "bench/tsa/alien_arm.aln",
        "bench/tsa/run.aln",
        "bench/nfilt/alien_arm.aln",
        "bench/nfilt/run.aln",
        "bench/ntheory/alien_arm.aln",
        "bench/ntheory/run.aln",
        "bench/ssm/alien_arm.aln",
        "bench/ssm/run.aln",
        "bench/sysid/alien_arm.aln",
        "bench/sysid/run.aln",
        "bench/ecc/alien_arm.aln",
        "bench/ecc/run.aln",
        "bench/orbital/alien_arm.aln",
        "bench/orbital/run.aln",
        "bench/cas_poly/alien_arm.aln",
        "bench/cas_poly/run.aln",
        "bench/geodesy/alien_arm.aln",
        "bench/geodesy/run.aln",
        "bench/dist_copula/run.aln",
        "bench/dist_copula/alien_arm.aln",
        "bench/prox_opt/alien_arm.aln",
        "bench/prox_opt/run.aln",
        "bench/mini_alien.aln",
        "bench/workload_eval.aln",
        "bench/survival/run.aln",
        "bench/survival/alien_arm.aln",
        "bench/f64_bench_run.aln",
        "bench/hmac_bench_run.aln",
        "bench/milp/run.aln",
        "bench/milp/alien_arm.aln",
        "bench/run_bench.aln",
        "bench/verify/verif_targets.aln",
        "bench/verify/opt_law_obligations.aln",
        "bench/verify/audit_verif.aln",
        "bench/verify/run_verify.aln",
        "bench/pdf/pdf_report.aln",
        "bench/pdf/run_pdf_bench.aln",
        "bench/linalg_fft/alien_arm.aln",
        "bench/linalg_fft/run_bench.aln",
        "bench/graph_analytics/alien_arm.aln",
        "bench/graph_analytics/run.aln",
        "bench/econ/alien_arm.aln",
        "bench/econ/run.aln",
        "bench/tensor_decomp/alien_arm.aln",
        "bench/tensor_decomp/run.aln",
        "bench/sig_stats/alien_arm.aln",
        "bench/sig_stats/run.aln",
        "bench/bzip2_xz/run.aln",
        "bench/bzip2_xz/worker.aln",
        "bench/audio/run.aln",
        "bench/audio/bench_audio.aln",
        "bench/ot/run.aln",
        "bench/ot/alien_arm.aln",
        "bench/tsdb/run.aln",
        "bench/tsdb/driver.aln",
        "bench/tsdb/fixtures.aln",
        "bench/search/run.aln",
        "bench/search/bm25_alien.aln",
        "bench/search/hnsw_alien.aln",
        "bench/raster/scene.aln",
        "bench/raster/run.aln",
        "bench/physics2d/scene.aln",
        "bench/physics2d/run.aln",
        "bench/physics3d/scene.aln",
        "bench/physics3d/run.aln",
        "bench/gif_webp/run.aln",
        "bench/gif_webp/alien_arm.aln",
        "bench/raft/run.aln",
        "bench/raft/driver.aln",
        "bench/ecc_qr/alien_arm.aln",
        "bench/ecc_qr/run.aln",
        "bench/crypto_proto/alien_arm.aln",
        "bench/crypto_proto/run.aln",
        "bench/rope_crdt/workload.aln",
        "bench/rope_crdt/run.aln",
        "bench/h2_ws/run.aln",
        "bench/h2_ws/driver.aln",
        "bench/h2_ws/fixtures.aln",
        "bench/peg/fixtures.aln",
        "bench/peg/peg_alien.aln",
        "bench/peg/run.aln",
        "bench/scicomp/run.aln",
        "bench/scicomp/bench_scicomp.aln",
        "bench/sparse_direct/run.aln",
        "bench/sparse_direct/alien_arm.aln",
        "bench/multigrid/run.aln",
        "bench/multigrid/alien_arm.aln",
        "bench/stiff_ode/run.aln",
        "bench/stiff_ode/alien_arm.aln",
        "bench/nlp_opt/run.aln",
        "bench/nlp_opt/alien_arm.aln",
        "bench/fem/run.aln",
        "bench/fem/alien.aln",
        "bench/fem2d/run.aln",
        "bench/fem2d/alien.aln",
        "bench/bem_hmatrix/run.aln",
        "bench/bem_hmatrix/alien.aln",
        "bench/cfd/run.aln",
        "bench/cfd/alien.aln",
        "bench/fvm_euler/run.aln",
        "bench/fvm_euler/alien.aln",
        "bench/aero_vlm/run.aln",
        "bench/aero_vlm/alien.aln",
        "bench/acoust_room/run.aln",
        "bench/acoust_room/alien.aln",
        "bench/em_fdtd/run.aln",
        "bench/em_fdtd/alien_arm.aln",
        "bench/gp_bo/run.aln",
        "bench/gp_bo/alien.aln",
        "bench/spectral_pde/run.aln",
        "bench/spectral_pde/alien.aln",
        "bench/fmm_levelset/run.aln",
        "bench/fmm_levelset/alien.aln",
        "bench/raytrace/run.aln",
        "bench/raytrace/raytrace_alien.aln",
        "bench/vision/vision_alien.aln",
        "bench/vision/run.aln",
        "bench/bio/alien_arm.aln",
        "bench/bio/run.aln",
        "bench/pathfind/driver.aln",
        "bench/pathfind/run.aln",
        "bench/cas/run.aln",
        "bench/cas/bench_cas.aln",
        "bench/dsp/run.aln",
        "bench/dsp/alien_arm.aln",
        "bench/prob/alien_arm.aln",
        "bench/prob/run.aln",
        "bench/bayes_nuts/alien_arm.aln",
        "bench/bayes_nuts/run.aln",
        "bench/spice/alien_arm.aln",
        "bench/spice/run.aln",
        "bench/hydro_pipe/alien_arm.aln",
        "bench/hydro_pipe/run.aln",
        "bench/quant/alien_arm.aln",
        "bench/quant/run.aln",
        "bench/html5/alien_arm.aln",
        "bench/html5/run.aln",
        "bench/jsonschema/run.aln",
        "bench/jsonschema/alien_arm.aln",
        "bench/jsonschema/fixtures.aln",
        "bench/datalog/fixtures.aln",
        "bench/datalog/datalog_alien.aln",
        "bench/datalog/run.aln",
        "bench/geom3d/alien_arm.aln",
        "bench/geom3d/run.aln",
        "bench/delaunay/alien_arm.aln",
        "bench/delaunay/run.aln",
        "bench/hull3d/alien_arm.aln",
        "bench/hull3d/run.aln",
        "bench/spatial/alien_arm.aln",
        "bench/spatial/run.aln",
        "bench/nbody/alien_arm.aln",
        "bench/nbody/run.aln",
        "bench/md_thermo/alien_arm.aln",
        "bench/md_thermo/run.aln",
        "bench/chem_kinetics/alien_arm.aln",
        "bench/chem_kinetics/run.aln",
        "bench/cheb/alien_arm.aln",
        "bench/cheb/run.aln",
        "bench/ann/alien_arm.aln",
        "bench/ann/run.aln",
        "bench/cone/alien_arm.aln",
        "bench/cone/run.aln",
        "bench/sdp/alien_arm.aln",
        "bench/sdp/run.aln",
        "bench/ddg/alien_arm.aln",
        "bench/ddg/run.aln",
        "bench/slam/alien_arm.aln",
        "bench/slam/run.aln",
        "bench/control/alien_arm.aln",
        "bench/control/run.aln",
        "bench/wavelet/alien_arm.aln",
        "bench/wavelet/run.aln",
        "bench/nurbs/alien_arm.aln",
        "bench/nurbs/run.aln",
        "bench/stoch/alien_arm.aln",
        "bench/stoch/run.aln",
        "bench/quantum/alien_arm.aln",
        "bench/quantum/run.aln",
        "bench/netflow/alien_arm.aln",
        "bench/netflow/run.aln",
        "bench/textidx/alien_arm.aln",
        "bench/textidx/run.aln"
    ].

%% Static test source paths checked by alien-fmt --check.
% local
xrt_fmt_check_test_files() ->
    [
        "tests/exp_vib_rotor_test.aln",
        "tests/exp_vib_rotor_edge_test.aln",
        "tests/exp_vib_rotor_review_test.aln",
        "tests/exp_plasma_mhd_test.aln",
        "tests/exp_plasma_mhd_edge_test.aln",
        "tests/exp_plasma_mhd_review_test.aln",
        "tests/exp_echem_battery_test.aln",
        "tests/exp_echem_battery_edge_test.aln",
        "tests/exp_echem_battery_review_test.aln",
        "tests/exp_power_grid_test.aln",
        "tests/exp_power_grid_edge_test.aln",
        "tests/exp_power_grid_review_test.aln",
        "tests/exp_astro_ephem_test.aln",
        "tests/exp_astro_ephem_edge_test.aln",
        "tests/exp_rf_network_test.aln",
        "tests/exp_rf_network_edge_test.aln",
        "tests/exp_rf_network_review_test.aln",
        "tests/exp_sph_xpbd_test.aln",
        "tests/exp_sph_xpbd_edge_test.aln",
        "tests/exp_color_cie_test.aln",
        "tests/exp_color_cie_edge_test.aln",
        "tests/exp_mvg_sfm_test.aln",
        "tests/exp_mvg_sfm_edge_test.aln",
        "tests/exp_sharm_optics_test.aln",
        "tests/exp_sharm_optics_edge_test.aln",
        "tests/exp_mplan_ompl_test.aln",
        "tests/exp_mplan_ompl_edge_test.aln",
        "tests/exp_poly2d_bool_test.aln",
        "tests/exp_poly2d_bool_edge_test.aln",
        "tests/exp_poly2d_offset_regress_test.aln",
        "tests/exp_gopt_cmaes_test.aln",
        "tests/exp_gopt_cmaes_edge_test.aln",
        "tests/exp_manifold_tsne_test.aln",
        "tests/exp_manifold_tsne_edge_test.aln",
        "tests/exp_manifold_review_test.aln",
        "tests/exp_heat_transfer_test.aln",
        "tests/exp_heat_transfer_edge_test.aln",
        "tests/exp_heat_transfer_review_test.aln",
        "tests/exp_quad_cubature_test.aln",
        "tests/exp_quad_cubature_edge_test.aln",
        "tests/exp_bvp_colloc_test.aln",
        "tests/exp_bvp_colloc_edge_test.aln",
        "tests/exp_tomo_radon_test.aln",
        "tests/exp_struct_frame_test.aln",
        "tests/exp_struct_frame_edge_test.aln",
        "tests/exp_tomo_radon_edge_test.aln",
        "tests/exp_tomo_radon_review_test.aln",
        "tests/exp_specfn_test.aln",
        "tests/exp_specfn_edge_test.aln",
        "tests/exp_seis_ray_test.aln",
        "tests/exp_seis_ray_edge_test.aln",
        "tests/exp_pcloud_icp_test.aln",
        "tests/exp_pcloud_icp_edge_test.aln",
        "tests/exp_pcloud_scaling_test.aln",
        "tests/exp_pgm_hmm_crf_test.aln",
        "tests/exp_pgm_hmm_crf_edge_test.aln",
        "tests/exp_interp_rbf_test.aln",
        "tests/exp_interp_rbf_edge_test.aln",
        "tests/exp_interp_rbf_scale_test.aln",
        "tests/exp_tsa_arima_garch_test.aln",
        "tests/exp_tsa_arima_garch_edge_test.aln",
        "tests/exp_tsa_scaling_test.aln",
        "tests/exp_nfilt_ukf_pf_test.aln",
        "tests/exp_nfilt_ukf_pf_edge_test.aln",
        "tests/exp_ssm_kalman_test.aln",
        "tests/exp_ssm_kalman_edge_test.aln",
        "tests/exp_ssm_kalman_review_test.aln",
        "tests/exp_sysid_dmd_test.aln",
        "tests/exp_sysid_dmd_edge_test.aln",
        "tests/exp_orbital_test.aln",
        "tests/exp_orbital_edge_test.aln",
        "tests/exp_orbital_review_test.aln",
        "tests/exp_geodesy_test.aln",
        "tests/exp_geodesy_edge_test.aln",
        "tests/exp_geodesy_regress_test.aln",
        "tests/exp_dist_copula_test.aln",
        "tests/exp_dist_copula_edge_test.aln",
        "tests/exp_prox_opt_test.aln",
        "tests/exp_prox_opt_edge_test.aln",
        "tests/compiler/p10_phi_clo_sroa_test.aln",
        "tests/compiler/p11_ipa_ret_sroa_test.aln",
        "tests/compiler/p11_autovec_v4_wasm_simd_test.aln",
        "tests/compiler/p11_ra_loop_opt_test.aln",
        ["p12-typefacts", "tests/compiler/p12_typefacts_debug_compat_test.aln", "run", nil],
        ["p12-scalar-fp-los", "tests/compiler/p12_scalar_fp_los_test.aln", "run", nil],
        ["p12-compile-speed-inliner", "tests/compiler/p12_compile_speed_inliner_test.aln", "run", nil],
        "tests/multi_target/p10_a64_codegen_w2_test.aln",
        "tests/multi_target/p10_mt_apple_android_ml_test.aln",
        "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln",
        "tests/multi_target/p12_wasm32_opt_w2_test.aln",
        "tests/tooling_harness_check.aln",
        "tests/t2_cli_flags.aln",
        "tests/act2_oom_check.aln",
        "tests/rt3_tls_check.aln",
        "tests/dwarf_debuginfo_test.aln",
        "tests/run_alien_s_selftest.aln",
        "tests/run_alien_s_num_selftest.aln",
        "tests/run_alien_s_s2_mmio_test.aln",
        "tests/alien_s_s2_mmio_test.aln",
        "tests/run_air_selftest.aln",
        "tests/run_air_m1_selftest.aln",
        "tests/run_air_m2_selftest.aln",
        "tests/run_air_m3_selftest.aln",
        "tests/run_air_m4b_selftest.aln",
        "tests/run_air_m4b_jit_selftest.aln",
        "tests/air_m4b_jit_driver.aln",
        "tests/run_air_m4b_gen_templates.aln",
        "tests/air_m4b_gen_templates.aln",
        "tests/run_air_m5a_selftest.aln",
        "tests/run_air_m5b_selftest.aln",
        "tests/air_m6_features_test.aln",
        "tests/air_m6_selfhost.aln",
        "tests/run_exp_pkg_test.aln",
        "tests/run_exp_fs_safe_test.aln",
        "tests/exp_bio_test.aln",
        "tests/exp_bio_edge_test.aln",
        "tests/exp_cone_test.aln",
        "tests/exp_cone_edge_test.aln",
        "tests/exp_cone_review_test.aln",
        "tests/exp_sdp_solver_test.aln",
        "tests/exp_sdp_solver_edge_test.aln",
        "tests/exp_smt_test.aln",
        "tests/exp_smt_edge_test.aln",
        "tests/exp_cfd_test.aln",
        "tests/exp_cfd_edge_test.aln",
        "tests/exp_gp_bo_test.aln",
        "tests/exp_gp_bo_edge_test.aln",
        "tests/exp_gp_bo_review_test.aln",
        "tests/exp_spectral_pde_test.aln",
        "tests/exp_spectral_pde_edge_test.aln",
        "tests/exp_fmm_levelset_test.aln",
        "tests/exp_fmm_levelset_edge_test.aln",
        "tests/exp_cfd_ns_regress_test.aln",
        "tests/exp_fvm_euler_test.aln",
        "tests/exp_fvm_euler_edge_test.aln",
        "tests/exp_aero_vlm_test.aln",
        "tests/exp_aero_vlm_edge_test.aln",
        "tests/exp_acoust_room_test.aln",
        "tests/exp_acoust_room_edge_test.aln",
        "tests/exp_fdtd_test.aln",
        "tests/exp_fdtd_edge_test.aln",
        "tests/exp_sparse_direct_test.aln",
        "tests/exp_sparse_direct_edge_test.aln",
        "tests/exp_multigrid_test.aln",
        "tests/exp_multigrid_edge_test.aln",
        "tests/exp_multigrid_review_test.aln",
        "tests/exp_stiff_dae_test.aln",
        "tests/exp_stiff_dae_edge_test.aln",
        "tests/exp_stiff_dae_review_test.aln",
        "tests/exp_nlp_opt_test.aln",
        "tests/exp_nlp_opt_edge_test.aln",
        "tests/exp_nlp_opt_review_test.aln",
        "tests/exp_bzip2_xz_test.aln",
        "tests/exp_bzip2_xz_edge_test.aln",
        "tests/run_exp_bzip2_xz_oracle.aln",
        "tests/exp_script_pure_test.aln",
        "tests/exp_script_os_test.aln",
        "tests/exp_script_raises_test.aln",
        "tests/exp_pkg_test.aln",
        "tests/exp_fs_safe_test.aln",
        "tests/exp_sse_jsonrpc_test.aln",
        "tests/exp_sse_regress_test.aln",
        "tests/exp_jsonrpc_regress_test.aln",
        "tests/exp_lib_fastpaths_test.aln",
        "tests/exp_lsp_test.aln",
        "tests/exp_lsp_e2e_test.aln",
        "tests/exp_prop_test.aln",
        "tests/exp_prop_cli_test.aln",
        "tests/exp_regex_test.aln",
        "tests/exp_regex_redos_test.aln",
        "tests/exp_regex_diff_test.aln",
        "tests/exp_regex_perf_time.aln",
        "tests/exp_deflate_test.aln",
        "tests/exp_deflate_bomb_time.aln",
        "tests/exp_zstd_test.aln",
        "tests/exp_lz4_test.aln",
        "tests/exp_compression_scale_test.aln",
        "tests/exp_compression_mutations_test.aln",
        "tests/exp_crypto_test.aln",
        "tests/exp_crypto_mem_test.aln",
        "tests/exp_crypto_proto_test.aln",
        "tests/exp_crypto_proto_hostile_test.aln",
        "tests/exp_webauth_test.aln",
        "tests/exp_wasm_test.aln",
        "tests/exp_wasm_e2e_test.aln",
        "tests/exp_wasm_scale_test.aln",
        "tests/exp_archive_test.aln",
        "tests/exp_archive_bomb_time.aln",
        "tests/exp_sat_test.aln",
        "tests/exp_sql_test.aln",
        "tests/exp_sql_dos_time.aln",
        "tests/exp_toml_test.aln",
        "tests/exp_toml_dos_time.aln",
        "tests/exp_toml_mem_test.aln",
        "tests/exp_cbor_scale_test.aln",
        "tests/exp_graph_comm_test.aln",
        "tests/exp_graph_comm_edge_test.aln",
        "tests/exp_graph_comm_review_test.aln",
        "tests/exp_graph_test.aln",
        "tests/exp_diff_test.aln",
        "tests/exp_diff_scale_test.aln",
        "tests/exp_datetime_test.aln",
        "tests/exp_datetime_cron_time.aln",
        "tests/exp_markdown_test.aln",
        "tests/exp_markdown_redos_test.aln",
        "tests/exp_semver_test.aln",
        "tests/exp_http1_test.aln",
        "tests/exp_csv_test.aln",
        "tests/exp_csv_scale_test.aln",
        "tests/exp_template_test.aln",
        "tests/exp_template_bomb_time.aln",
        "tests/exp_glob_test.aln",
        "tests/exp_glob_redos_test.aln",
        "tests/exp_cbor_test.aln",
        "tests/exp_cbor_bomb_time.aln",
        "tests/exp_xml_test.aln",
        "tests/exp_xml_scale_test.aln",
        "tests/exp_cidr_test.aln",
        "tests/exp_cidr_scale_test.aln",
        "tests/exp_jsonpath_test.aln",
        "tests/exp_jsonpath_dos_time.aln",
        "tests/exp_yaml_test.aln",
        "tests/exp_yaml_bomb_time.aln",
        "tests/exp_uri_test.aln",
        "tests/exp_uri_scale_test.aln",
        "tests/exp_protobuf_test.aln",
        "tests/exp_protobuf_bomb_time.aln",
        "tests/exp_dns_test.aln",
        "tests/exp_dns_scale_test.aln",
        "tests/exp_graphql_test.aln",
        "tests/exp_graphql_dos_time.aln",
        "tests/exp_asn1_test.aln",
        "tests/exp_asn1_scale_test.aln",
        "tests/exp_sketch_test.aln",
        "tests/exp_sketch_scale_test.aln",
        "tests/exp_mime_test.aln",
        "tests/exp_mime_scale_test.aln",
        "tests/exp_cron_test.aln",
        "tests/exp_cron_scale_test.aln",
        "tests/exp_unicode_test.aln",
        "tests/exp_unicode_scale_test.aln",
        "tests/exp_unicode_python_test.aln",
        "tests/exp_thrift_compact_test.aln",
        "tests/exp_snappy_test.aln",
        "tests/exp_parquet_test.aln",
        "tests/exp_parquet_scale_test.aln",
        "tests/exp_parquet_fuzz_test.aln",
        "tests/exp_parquet_oracle_test.aln",
        "tests/exp_parquet_hostile_test.aln",
        "tests/exp_image_test.aln",
        "tests/exp_png_test.aln",
        "tests/exp_jpeg_test.aln",
        "tests/exp_image_scale_test.aln",
        "tests/exp_sqlite_test.aln",
        "tests/exp_sqlite_scale_test.aln",
        "tests/exp_sqlite_oracle_test.aln",
        "tests/exp_git_test.aln",
        "tests/exp_git_scale_test.aln",
        "tests/exp_git_oracle_test.aln",
        "tests/exp_survival_test.aln",
        "tests/exp_survival_edge_test.aln",
        "tests/exp_survival_review_test.aln",
        "tests/exp_econ_causal_test.aln",
        "tests/exp_econ_causal_edge_test.aln",
        "tests/exp_econ_causal_review_test.aln",
        "tests/exp_stats_test.aln",
        "tests/exp_stats_numeric_review_test.aln",
        "tests/exp_ntheory_test.aln",
        "tests/exp_ntheory_edge_test.aln",
        "tests/exp_sig_stats_test.aln",
        "tests/exp_sig_stats_edge_test.aln",
        "tests/exp_sig_stats_review_test.aln",
        "tests/exp_trees_test.aln",
        "tests/exp_cheb_test.aln",
        "tests/exp_cheb_edge_test.aln",
        "tests/exp_cheb_review_test.aln",
        "tests/exp_combopt_test.aln",
        "tests/exp_combopt_edge_test.aln",
        "tests/exp_combopt_milp_review_test.aln",
        "tests/exp_milp_test.aln",
        "tests/exp_milp_edge_test.aln",
        "tests/exp_milp_review_test.aln",
        "tests/exp_flatbuffers_test.aln",
        "tests/exp_arrow_ipc_test.aln",
        "tests/exp_arrow_ipc_hostile_test.aln",
        "tests/exp_arrow_ipc_oracle_test.aln",
        "tests/exp_arrow_ipc_scale_test.aln",
        "tests/exp_arrow_ipc_regress_test.aln",
        "tests/exp_pdf_test.aln",
        "tests/exp_pdf_hostile_test.aln",
        "tests/exp_pdf_oracle_test.aln",
        "tests/exp_pdf_scale_test.aln",
        "tests/exp_fft_test.aln",
        "tests/exp_linalg_test.aln",
        "tests/exp_linalg_fft_oracle_test.aln",
        "tests/exp_tensor_decomp_test.aln",
        "tests/exp_tensor_decomp_edge_test.aln",
        "tests/exp_tensor_decomp_scale_test.aln",
        "tests/exp_autodiff_test.aln",
        "tests/exp_autodiff_edge_test.aln",
        "tests/exp_autodiff_review_test.aln",
        "tests/exp_geom3d_test.aln",
        "tests/exp_geom3d_edge_test.aln",
        "tests/exp_geom3d_review_test.aln",
        "tests/exp_ddg_test.aln",
        "tests/exp_ddg_edge_test.aln",
        "tests/exp_ddg_review_test.aln",
        "tests/exp_slam_test.aln",
        "tests/exp_slam_edge_test.aln",
        "tests/exp_slam_review_test.aln",
        "tests/exp_stoch_test.aln",
        "tests/exp_stoch_edge_test.aln",
        "tests/exp_stoch_review_test.aln",
        "tests/exp_robo_dyn_ik_test.aln",
        "tests/exp_robo_dyn_ik_edge_test.aln",
        "tests/exp_delaunay_test.aln",
        "tests/exp_delaunay_review_test.aln",
        "tests/exp_delaunay_voronoi_test.aln",
        "tests/exp_delaunay_voronoi_edge_test.aln",
        "tests/exp_hull3d_tet_test.aln",
        "tests/exp_hull3d_tet_edge_test.aln",
        "tests/exp_spatial_test.aln",
        "tests/exp_spatial_edge_test.aln",
        "tests/exp_spatial_review_test.aln",
        "tests/exp_nbody_test.aln",
        "tests/exp_nbody_edge_test.aln",
        "tests/exp_md_thermo_test.aln",
        "tests/exp_md_thermo_edge_test.aln",
        "tests/exp_md_thermo_review_test.aln",
        "tests/exp_chem_kinetics_test.aln",
        "tests/exp_chem_kinetics_edge_test.aln",
        "tests/exp_chem_kinetics_review_test.aln",
        "tests/exp_ann_test.aln",
        "tests/exp_ann_edge_test.aln",
        "tests/exp_binfmt_test.aln",
        "tests/exp_binfmt_hostile_test.aln",
        "tests/exp_binfmt_oracle_test.aln",
        "tests/exp_audio_test.aln",
        "tests/exp_audio_hostile_test.aln",
        "tests/exp_audio_oracle_test.aln",
        "tests/exp_audio_regress_test.aln",
        "tests/exp_audio_mem_test.aln",
        "tests/exp_ot_test.aln",
        "tests/exp_ot_edge_test.aln",
        "tests/exp_ot_regress_test.aln",
        "tests/exp_tsdb_test.aln",
        "tests/exp_tsdb_hostile_test.aln",
        "tests/exp_tsdb_regress_test.aln",
        "tests/exp_search_test.aln",
        "tests/exp_search_hostile_test.aln",
        "tests/exp_geo_test.aln",
        "tests/exp_geo_hostile_test.aln",
        "tests/exp_geo_regress_test.aln",
        "tests/exp_xlsx_test.aln",
        "tests/exp_xlsx_regress_test.aln",
        "tests/exp_xlsx_hostile_test.aln",
        "tests/exp_xlsx_oracle_test.aln",
        "tests/exp_raster_test.aln",
        "tests/exp_raster_hostile_test.aln",
        "tests/exp_physics2d_test.aln",
        "tests/exp_physics2d_edge_test.aln",
        "tests/exp_physics2d_review_test.aln",
        "tests/exp_physics3d_test.aln",
        "tests/exp_physics3d_edge_test.aln",
        "tests/exp_physics3d_review_test.aln",
        "tests/exp_x509_test.aln",
        "tests/exp_x509_hostile_test.aln",
        "tests/exp_x509_oracle_test.aln",
        "tests/exp_x509_regress_test.aln",
        "tests/exp_gif_webp_test.aln",
        "tests/exp_gif_webp_hostile_test.aln",
        "tests/exp_gif_oracle_test.aln",
        "tests/exp_raft_test.aln",
        "tests/exp_raft_hostile_test.aln",
        "tests/exp_rope_crdt_test.aln",
        "tests/exp_rope_crdt_hostile_test.aln",
        "tests/exp_rope_crdt_oracle_test.aln",
        "tests/exp_ecc_qr_test.aln",
        "tests/exp_ecc_qr_edge_test.aln",
        "tests/exp_rope_crdt_regress_test.aln",
        "tests/exp_h2_ws_test.aln",
        "tests/exp_h2_ws_hostile_test.aln",
        "tests/exp_h2_ws_regress_test.aln",
        "tests/exp_peg_test.aln",
        "tests/exp_peg_hostile_test.aln",
        "tests/exp_scicomp_test.aln",
        "tests/exp_scicomp_oracle_test.aln",
        "tests/exp_scicomp_fuzz_test.aln",
        "tests/exp_scicomp_regress_test.aln",
        "tests/exp_fem_test.aln",
        "tests/exp_fem_edge_test.aln",
        "tests/exp_fem2d_test.aln",
        "tests/exp_fem2d_edge_test.aln",
        "tests/exp_bem_hmatrix_test.aln",
        "tests/exp_bem_hmatrix_edge_test.aln",
        "tests/exp_bem_hmatrix_review_test.aln",
        "tests/exp_raytrace_test.aln",
        "tests/exp_raytrace_hostile_test.aln",
        "tests/exp_raytrace_regress_test.aln",
        "tests/exp_vision_test.aln",
        "tests/exp_vision_regress_test.aln",
        "tests/exp_vision_hostile_test.aln",
        "tests/exp_vision_oracle_test.aln",
        "tests/exp_pathfind_test.aln",
        "tests/exp_pathfind_hostile_test.aln",
        "tests/exp_cas_test.aln",
        "tests/exp_cas_hostile_test.aln",
        "tests/exp_cas_oracle_test.aln",
        "tests/exp_cas_regress_test.aln",
        "tests/exp_cas_groebner_test.aln",
        "tests/exp_cas_groebner_edge_test.aln",
        "tests/exp_dsp_test.aln",
        "tests/exp_dsp_hostile_test.aln",
        "tests/exp_dsp_oracle_test.aln",
        "tests/exp_prob_test.aln",
        "tests/exp_prob_edge_test.aln",
        "tests/exp_bayes_nuts_test.aln",
        "tests/exp_bayes_nuts_edge_test.aln",
        "tests/exp_spice_test.aln",
        "tests/exp_spice_edge_test.aln",
        "tests/exp_spice_review_test.aln",
        "tests/exp_hydro_pipe_test.aln",
        "tests/exp_hydro_pipe_edge_test.aln",
        "tests/exp_hydro_pipe_review_test.aln",
        "tests/exp_quant_test.aln",
        "tests/exp_quant_hostile_test.aln",
        "tests/exp_quant_regress_test.aln",
        "tests/exp_html5_test.aln",
        "tests/exp_html5_hostile_test.aln",
        "tests/exp_html5_regress_test.aln",
        "tests/exp_jsonschema_test.aln",
        "tests/exp_jsonschema_hostile_test.aln",
        "tests/exp_jsonschema_regress_test.aln",
        "tests/exp_datalog_test.aln",
        "tests/exp_datalog_hostile_test.aln",
        "tests/exp_control_test.aln",
        "tests/exp_control_edge_test.aln",
        "tests/exp_wavelet_test.aln",
        "tests/exp_wavelet_edge_test.aln",
        "tests/exp_quantum_test.aln",
        "tests/exp_quantum_edge_test.aln",
        "tests/exp_ecc_coding_test.aln",
        "tests/exp_ecc_coding_edge_test.aln",
        "tests/exp_nurbs_test.aln",
        "tests/exp_nurbs_edge_test.aln",
        "tests/exp_nurbs_review_test.aln",
        "tests/exp_netflow_test.aln",
        "tests/exp_netflow_edge_test.aln",
        "tests/exp_textidx_test.aln",
        "tests/exp_textidx_edge_test.aln"
    ].

%% Collect all source files checked by alien-fmt --check (excluding the generated src/xa_compiler_all.aln).
% !caps: !fs-ro
xrt_fmt_check_files(RepoRoot) ->
    SrcFs = xrt_list_matching_files(RepoRoot, "src", "xa_", ".aln", "xa_compiler_all.aln"),
    ToolFs = xrt_list_matching_files(RepoRoot, "tools", "xa_", ".aln", nil),
    ToolShardFs = xrt_tool_shard_files(RepoRoot),
    LibFs = xrt_list_matching_files(RepoRoot, "lib", "", ".aln", nil),
    ExpFs = xrt_list_matching_files(RepoRoot, "lib/exp", "", ".aln", nil),
    MlFs = xrt_list_matching_files(RepoRoot, "lib/exp/ml", "", ".aln", nil),
    ExFs = xrt_list_matching_files(RepoRoot, "examples", "", ".aln", nil),
    BenchFs = xrt_fmt_check_bench_files(),
    ScriptFs = xrt_list_matching_files(RepoRoot, "tools/scripts", "", ".aln", nil),
    TestFs = xrt_fmt_check_test_files(),
    (SrcFs ++ (ToolFs ++ (ToolShardFs ++ (LibFs ++ (ExpFs ++ (MlFs ++ (ExFs ++ (BenchFs ++ (ScriptFs ++ TestFs))))))))).

%% Adds the experimental compression gates to the regular test wave.
xrt_compression_jobs(Cfg) ->
    Repo = maps:get("repo", Cfg, nil),
    Wd = case al_truthy(maps:get("need-cd", Cfg, nil)) of
        true -> Repo;
        false -> nil
    end,
    Env = [al_cons("PATH", maps:get("script-path", Cfg, nil))],
    [
        xrt_cmd_job(
            "exp-zstd-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["zstd"]),
            Env,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-lz4-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["lz4"]),
            Env,
            Wd,
            nil
        )
    ].

%% Adds P10-MT1/P11-MT1 multi-target ML and P12-C3 wasm32 optimization checks.
xrt_mt_ml_jobs(Cfg) ->
    Repo = maps:get("repo", Cfg, nil),
    Wd = case al_truthy(maps:get("need-cd", Cfg, nil)) of
        true -> Repo;
        false -> nil
    end,
    Env = [al_cons("PATH", maps:get("script-path", Cfg, nil))],
    [
        xrt_cmd_job(
            "p10-mt-apple-android-ml",
            "",
            xrt_aln_script(Repo, "tests/multi_target/p10_mt_apple_android_ml_test.aln", nil),
            Env,
            Wd,
            300
        ),
        xrt_cmd_job(
            "p11-mt-gpu-fp16-wasm",
            "",
            xrt_aln_script(Repo, "tests/multi_target/p11_mt_gpu_fp16_wasm_test.aln", nil),
            Env,
            Wd,
            300
        ),
        xrt_cmd_job(
            "p12-wasm32-opt-w2",
            "",
            xrt_aln_script(Repo, "tests/multi_target/p12_wasm32_opt_w2_test.aln", nil),
            Env,
            Wd,
            120
        )
    ].

%% Build Wave 1 core, actor, TLS, Alien-S, and AIR selftest jobs in deterministic order.
% local
xrt_wave1_core_jobs(Repo, NeedCd, Wd, SelfExe, ScriptPath, EnvS, EnvM5b) ->
    [
        xrt_cmd_job(
            "alien-runner summary-selftest",
            "",
            [SelfExe, "summary-selftest"],
            [al_cons("PATH", ScriptPath), ["ALIEN_TEST_JOBS"]],
            Wd,
            nil
        ),
        xrt_mk_job(
            'verify-selftest',
            "run_verify --summary-selftest",
            "",
            al_vec([Repo, NeedCd, ScriptPath])
        ),
        xrt_mk_job('dup-defs', "no-duplicate-toplevel-defs", "", Repo),
        xrt_cmd_job(
            "cli-flag-handling",
            "",
            xrt_aln_script(Repo, "tests/t2_cli_flags.aln", nil),
            EnvS,
            Wd,
            nil
        ),
        xrt_mk_job(
            'tcp-check',
            "tcp-wire-and-mailbox-cap",
            "",
            al_vec([Repo, NeedCd, ScriptPath, "wire", "x86-64"])
        ),
        xrt_mk_job(
            'tcp-check',
            "tcp-wire-and-mailbox-cap (aarch64)",
            "",
            al_vec([Repo, NeedCd, ScriptPath, "wire", "aarch64"])
        ),
        xrt_mk_job(
            'tcp-check',
            "tcp-handshake-negative-auth",
            "",
            al_vec([Repo, NeedCd, ScriptPath, "auth", "x86-64"])
        ),
        xrt_mk_job(
            'tcp-check',
            "tcp-handshake-negative-auth (aarch64)",
            "",
            al_vec([Repo, NeedCd, ScriptPath, "auth", "aarch64"])
        ),
        xrt_mk_job(
            'temp-cmd',
            "actor-oom-isolation",
            "",
            al_vec([
                Repo,
                NeedCd,
                "actoom",
                xrt_aln_script(Repo, "tests/act2_oom_check.aln", nil),
                [al_cons("PATH", ScriptPath), al_cons("TARGET", "x86-64")]
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "actor-oom-isolation (aarch64)",
            "",
            al_vec([
                Repo,
                NeedCd,
                "actoom",
                xrt_aln_script(Repo, "tests/act2_oom_check.aln", nil),
                [al_cons("PATH", ScriptPath), al_cons("TARGET", "aarch64")]
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "tls-layout-sandbox",
            "",
            al_vec([Repo, NeedCd, "tlschk", xrt_aln_script(Repo, "tests/rt3_tls_check.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "dwarf-debuginfo (-g)",
            "",
            al_vec([Repo, NeedCd, "dwarf", xrt_aln_script(Repo, "tests/dwarf_debuginfo_test.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "alien-s-selftest",
            "",
            al_vec([Repo, NeedCd, "alien-s", xrt_aln_script(Repo, "tests/run_alien_s_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "alien-s-s2-mmio-test",
            "",
            al_vec([
                Repo,
                NeedCd,
                "alien-s-mmio",
                xrt_aln_script(Repo, "tests/run_alien_s_s2_mmio_test.aln", nil),
                EnvS
            ])
        ),
        xrt_cmd_job(
            "alien-s-num-selftest",
            "",
            xrt_aln_script(
                Repo,
                "tests/run_alien_s_num_selftest.aln",
                ["--use-compiler", "build/alien-compiler"]
            ),
            EnvS,
            Wd,
            nil
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-selftest",
            "",
            al_vec([Repo, NeedCd, "air-st", xrt_aln_script(Repo, "tests/run_air_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m1-selftest",
            "",
            al_vec([Repo, NeedCd, "air-m1", xrt_aln_script(Repo, "tests/run_air_m1_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m2-selftest",
            "",
            al_vec([Repo, NeedCd, "air-m2", xrt_aln_script(Repo, "tests/run_air_m2_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m3-selftest",
            "",
            al_vec([Repo, NeedCd, "air-m3", xrt_aln_script(Repo, "tests/run_air_m3_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m4b-selftest",
            "",
            al_vec([Repo, NeedCd, "air-m4b", xrt_aln_script(Repo, "tests/run_air_m4b_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m4b-jit-selftest",
            "",
            al_vec([
                Repo,
                NeedCd,
                "air-m4b-jit",
                xrt_aln_script(Repo, "tests/run_air_m4b_jit_selftest.aln", nil),
                EnvS
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m5a-selftest",
            "",
            al_vec([Repo, NeedCd, "air-m5a", xrt_aln_script(Repo, "tests/run_air_m5a_selftest.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m5b-selftest",
            "",
            al_vec([
                Repo,
                NeedCd,
                "air-m5b",
                xrt_aln_script(Repo, "tests/run_air_m5b_selftest.aln", nil),
                EnvM5b
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m6-features",
            "",
            al_vec([Repo, NeedCd, "air-m6f", xrt_aln_script(Repo, "tests/air_m6_features_test.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "air-m6-selfhost",
            "",
            al_vec([Repo, NeedCd, "air-m6s", xrt_aln_script(Repo, "tests/air_m6_selfhost.aln", nil), EnvS])
        ),
        xrt_mk_job(
            'temp-cmd',
            "p10-autovec-v3",
            "",
            al_vec([
                Repo,
                NeedCd,
                "p10-autovec-v3",
                xrt_aln_script(Repo, "tests/compiler/p10_autovec_v3_test.aln", nil),
                EnvS
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "p10-phi-clo-sroa",
            "",
            al_vec([
                Repo,
                NeedCd,
                "p10pcs",
                xrt_aln_script(Repo, "tests/compiler/p10_phi_clo_sroa_test.aln", nil),
                EnvS
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "p11-ipa-ret-sroa",
            "",
            al_vec([
                Repo,
                NeedCd,
                "p11ipa",
                xrt_aln_script(Repo, "tests/compiler/p11_ipa_ret_sroa_test.aln", nil),
                EnvS
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "p11-autovec-v4-wasm-simd",
            "",
            al_vec([
                Repo,
                NeedCd,
                "p11-autovec-v4",
                xrt_aln_script(Repo, "tests/compiler/p11_autovec_v4_wasm_simd_test.aln", nil),
                EnvS
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "p11-ra-loop-opt",
            "",
            al_vec([
                Repo,
                NeedCd,
                "p11rlo",
                xrt_aln_script(Repo, "tests/compiler/p11_ra_loop_opt_test.aln", nil),
                EnvS
            ])
        )
    ].

%% Build Wave 1 exp-* jobs (first half) to stay under the 150-LOC function cap.
% local
xrt_wave1_exp_jobs_a(Repo, EnvS, Wd) ->
    [
        xrt_cmd_job(
            "exp-pkg-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["pkg"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-fs-safe-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_fs_safe_test.aln", nil),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-script-pure-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["pure"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-script-os-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["os"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-lib-fastpaths-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["fastpaths"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-lsp-e2e-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["lsp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-prop-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["prop"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-regex-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["regex"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-deflate-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["deflate"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-bzip2-xz-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["bzip2xz"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-crypto-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["crypto"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-webauth-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["webauth"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-wasm-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["wasm"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-archive-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["archive"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sql-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sql"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-toml-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["toml"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-graph-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["graph"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-diff-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["diff"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-datetime-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["datetime"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-markdown-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["markdown"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-semver-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["semver"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-http1-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["http1"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-csv-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["csv"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-template-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["template"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-glob-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["glob"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cbor-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cbor"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-msgpack-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["msgpack"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-xml-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["xml"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cidr-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cidr"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-jsonpath-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["jsonpath"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-yaml-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["yaml"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-uri-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["uri"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-protobuf-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["protobuf"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-dns-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["dns"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-graphql-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["graphql"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-asn1-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["asn1"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sketch-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sketch"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-mime-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["mime"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cron-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cron"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-unicode-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["unicode"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-thrift-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["thrift"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-snappy-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["snappy"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-parquet-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["parquet"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-image-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["png", "jpeg", "image"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sqlite-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sqlite"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-git-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["git"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-flatbuffers-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["flatbuffers"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cheb-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cheb"]),
            EnvS,
            Wd,
            nil
        )
    ].

%% Build Wave 1 exp-* jobs (second half) to stay under the 150-LOC function cap.
% local
xrt_wave1_exp_jobs_b(Repo, EnvS, Wd) ->
    [
        xrt_cmd_job(
            "exp-vib-rotor-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["vib_rotor"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-heat-transfer-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["heat_transfer"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-echem-battery-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["echem_battery"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sph-xpbd-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sph_xpbd"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-color-cie-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["color_cie"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-plasma-mhd-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["plasma_mhd"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-astro-ephem-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["astro_ephem"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-rf-network-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["rf_network"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-power-grid-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["power_grid"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sharm-optics-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sharm_optics"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-mvg-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["mvg"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-mplan-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["mplan"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-manifold-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["manifold"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-bvp-colloc-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["bvp_colloc"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-specfn-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["specfn"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-quad-nd-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["quad_nd"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-interp-rbf-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["interp_rbf"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-tsa-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["tsa"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sat-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sat"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-nfilt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["nfilt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ssm-kalman-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ssm"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sysid-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sysid"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ecc-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ecc"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-geodesy-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["geodesy"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-gopt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["gopt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-prox-opt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["prox_opt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-survival-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["survival"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-econ-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["econ"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-milp-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["milp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-dist-copula-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["dist_copula"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ntheory-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ntheory"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-stats-trees-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["stats", "trees"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sig-stats-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sig_stats"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-graph-analytics-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["graph_comm"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cfd-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cfd"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-fvm-euler-aero-vlm-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["fvm_euler", "aero_vlm"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-fdtd-acoust-room-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["fdtd", "acoust_room"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-combopt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["combopt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-arrow-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["arrow"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-pdf-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["pdf"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-fft-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["fft", "tomo_radon"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-gp-bo-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["gp_bo"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-spectral-pde-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["spectral_pde"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-fmm-levelset-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["fmm_levelset"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-tensor-decomp-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["tensor_decomp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-linalg-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["linalg"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-autodiff-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["autodiff"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-geom3d-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["geom3d"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-delaunay-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["delaunay"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-hull3d-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["hull3d"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-poly2d-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["poly2d"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-struct-frame-seis-ray-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["struct_frame", "seis_ray"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-pcloud-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["pcloud"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-orbital-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["orbital"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-pgm-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["pgm"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-spatial-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["spatial"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-nbody-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["nbody"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-md-thermo-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["md_thermo"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-chem-kinetics-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["chem_kinetics"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cone-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cone"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sdp-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sdp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ann-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ann"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ddg-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ddg"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-binfmt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["binfmt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-bpe-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["bpe"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-audio-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["audio"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ot-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ot"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-tsdb-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["tsdb"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cp-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-smt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["smt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-timeseries-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["timeseries"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-search-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["search"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-geo-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["geo"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-xlsx-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["xlsx"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-raster-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["raster"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-physics2d-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["physics2d"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-physics3d-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["physics3d"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-robo-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["robo"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-x509-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["x509"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-gif-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["gif"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-automata-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["automata"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-bio-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["bio"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-raft-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["raft"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cryptoproto-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cryptoproto"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-eccqr-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["eccqr"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-ropecrdt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["ropecrdt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-http2-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["http2"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-peg-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["peg"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-scicomp-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["scicomp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-sparse-direct-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["sparse_direct"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-multigrid-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["multigrid"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-stiff-dae-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["stiff_dae"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-nlp-opt-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["nlp_opt"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-fem-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["fem", "fem2d", "bem_hmatrix"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-raytrace-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["raytrace"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-vision-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["vision"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-pathfind-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["pathfind"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cas-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cas"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-cas-groebner-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["cas_groebner"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-dsp-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["dsp"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-spice-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["spice"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-hydro-pipe-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["hydro_pipe"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-prob-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["prob"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-bayes-nuts-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["bayes_nuts"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-quant-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["quant"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-html5-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["html5"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-jsonschema-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["jsonschema"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-datalog-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["datalog"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-slam-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["slam"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-control-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["control"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-wavelet-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["wavelet"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-stoch-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["stoch"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-quantum-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["quantum"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-netflow-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["netflow"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "exp-textidx-test",
            "",
            xrt_aln_script(Repo, "tests/run_exp_pkg_test.aln", ["textidx"]),
            EnvS,
            Wd,
            nil
        )
    ].

%% Build Wave 1 jobs for the exp-* package, scripting, and library suites in deterministic order.
% local
xrt_wave1_exp_jobs(Repo, EnvS, Wd) ->
    (xrt_wave1_exp_jobs_a(Repo, EnvS, Wd) ++ xrt_wave1_exp_jobs_b(Repo, EnvS, Wd)).

%% Build Wave 1 tool self-test, stage0, formatting, and doc-link check jobs in deterministic order.
% local
xrt_wave1_tool_jobs(Cfg, Repo, NeedCd, Wd, AugPath, ScriptPath, EnvS, IrvLog, FmtFiles) ->
    [
        xrt_cmd_job("alien-run --self-test", "", ["build/alien-run", "--self-test"], EnvS, Wd, nil),
        xrt_cmd_job(
            "alien-air-eval --self-test",
            "",
            ["build/alien-air-eval", "--self-test"],
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "tooling-harness-check",
            "",
            xrt_aln_script(Repo, "tests/tooling_harness_check.aln", nil),
            EnvS,
            Wd,
            nil
        ),
        xrt_mk_job(
            'temp-cmd',
            "node-auth-negative",
            "",
            al_vec([
                Repo,
                NeedCd,
                "nodeauth",
                xrt_sh_script("tests/node_auth_check.sh", nil),
                [al_cons("PATH", ScriptPath), al_cons("TARGET", "x86-64")]
            ])
        ),
        xrt_mk_job(
            'temp-cmd',
            "node-auth-negative (aarch64)",
            "",
            al_vec([
                Repo,
                NeedCd,
                "nodeauth",
                xrt_sh_script("tests/node_auth_check.sh", nil),
                [al_cons("PATH", ScriptPath), al_cons("TARGET", "aarch64")]
            ])
        ),
        xrt_mk_job(
            'assemble-atomicity',
            "assemble-atomicity",
            "",
            al_vec([Repo, maps:get("make", Cfg, nil), AugPath])
        ),
        xrt_mk_job('stage0-map', "stage0-map-vs-vm", "", Repo),
        xrt_mk_job(
            'stage0-vm',
            "stage0_vm --self-test",
            "",
            al_vec([Repo, maps:get("cc", Cfg, nil), AugPath])
        ),
        xrt_cmd_job("alien-opt --self-test", "", ["build/alien-opt", "--self-test"], EnvS, Wd, nil),
        xrt_cmd_job("alien-render --self-test", "", ["build/alien-render", "--self-test"], EnvS, Wd, nil),
        xrt_cmd_job("alien --reader-self-test", "", ["build/alien", "--reader-self-test"], EnvS, Wd, nil),
        xrt_cmd_job(
            "alien-ir-verify --self-test",
            IrvLog,
            ["build/alien-ir-verify", "--self-test"],
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job("alien-verify --self-test", "", ["build/alien-verify", "--self-test"], EnvS, Wd, nil),
        xrt_cmd_job("alien-fmt --self-test", "", ["build/alien-fmt", "--self-test"], EnvS, Wd, nil),
        xrt_mk_job('fmt-check', "alien-fmt --check", "", al_vec([FmtFiles, EnvS, Wd])),
        xrt_cmd_job(
            "sync-doc-links --check",
            "",
            xrt_aln_script(Repo, "tools/scripts/sync-doc-links.aln", ["--check"]),
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "update-bench-docs --check",
            "",
            xrt_aln_script(Repo, "tools/scripts/update-bench-docs.aln", ["--check"]),
            EnvS,
            Wd,
            nil
        )
    ].

%% Build the complete Wave 1 fast-check job list with exact parity plus Wave 1/2 scripting suites.
% !caps: !fs-ro
xrt_wave1_jobs(Cfg, IrvLog) ->
    Repo = maps:get("repo", Cfg, nil),
    NeedCd = maps:get("need-cd", Cfg, nil),
    Wd = case al_truthy(NeedCd) of
        true -> Repo;
        false -> nil
    end,
    SelfExe = maps:get("self-exe", Cfg, nil),
    AugPath = maps:get("aug-path", Cfg, nil),
    ScriptPath = maps:get("script-path", Cfg, nil),
    EnvS = [al_cons("PATH", ScriptPath)],
    EnvM5b = [al_cons("PATH", ScriptPath), al_cons("FULL_A64_COMPILER", maps:get("full-a64", Cfg, nil))],
    FmtFiles = xrt_fmt_check_files(Repo),
    (xrt_wave1_core_jobs(Repo, NeedCd, Wd, SelfExe, ScriptPath, EnvS, EnvM5b) ++ (xrt_wave1_exp_jobs(Repo, EnvS, Wd) ++ xrt_wave1_tool_jobs(Cfg, Repo, NeedCd, Wd, AugPath, ScriptPath, EnvS, IrvLog, FmtFiles))).

%% Build the Wave 2 heavy suite job list (alien-test, alien-lean, alien-fuzz) with per-suite sub-job counts and a fresh cookie.
% !caps: !fs-ro
xrt_wave2_jobs(Cfg, TestConfig, TestJobs, LeanJobs, FuzzJobs, LeanLog) ->
    Repo = maps:get("repo", Cfg, nil),
    Wd = case al_truthy(maps:get("need-cd", Cfg, nil)) of
        true -> Repo;
        false -> nil
    end,
    ScriptPath = maps:get("script-path", Cfg, nil),
    TjStr = al_str(xrt_cap16(TestJobs)),
    LjStr = al_str(xrt_cap16(LeanJobs)),
    FjStr = al_str(xrt_cap16(FuzzJobs)),
    EnvS = [al_cons("PATH", ScriptPath)],
    EnvTest = [
        al_cons("PATH", ScriptPath),
        al_cons("XDG_CONFIG_HOME", TestConfig),
        al_cons("ALIEN_XAO_KEY_FILE", ""),
        al_cons("ALIEN_NODE_COOKIE", exp_sh:rand_hex(24))
    ],
    [
        xrt_cmd_job(
            "alien-test",
            "",
            [
                "build/alien-test",
                "--jobs",
                TjStr,
                "--dir",
                "src",
                "--compiler",
                "build/alien-compiler",
                "--eval",
                "build/alien-eval",
                "--linker",
                "build/alien-link",
                "--cli",
                "build/alien"
            ],
            EnvTest,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "alien-lean --self-test",
            LeanLog,
            ["build/alien-lean", "--self-test", "--jobs", LjStr],
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "alien-fuzz --self-test --ir-verify",
            "",
            ["build/alien-fuzz", "--self-test", "--ir-verify", "--jobs", FjStr],
            EnvS,
            Wd,
            nil
        )
    ].

%% Select native Mach-O tests only on the host for which the compiler and tools are built as Mach-O.
% local
% !caps: !exec
% -spec xrt_darwin_arm64_p() -> boolean().
xrt_darwin_arm64_p() ->
    R = sys_exec(["/usr/bin/uname", "-sm"], ""),
    ((al_car(R) =:= 0) andalso (al_car(al_cdr(R)) =:= "Darwin arm64\n")).

%% Run the native phases plus host-independent source hygiene instead of executing Linux ELF test drivers.
% local
% !caps: (!io !fs !exec !try)
% -spec xrt_darwin_test_body(xrt_state(), any()) -> xrt_state().
xrt_darwin_test_body(St, Cfg) ->
    Repo = maps:get("repo", Cfg, nil),
    Wd = case al_truthy(maps:get("need-cd", Cfg, nil)) of
        true -> Repo;
        false -> nil
    end,
    Envp = [al_cons("PATH", maps:get("script-path", Cfg, nil))],
    xrt_run_serial_list(
        St,
        [
            xrt_cmd_job("alien-test (native Mach-O phases)", "", ["build/alien-test"], Envp, Wd, nil),
            xrt_mk_job('fmt-check', "alien-fmt --check", "", al_vec([xrt_fmt_check_files(Repo), Envp, Wd])),
            xrt_cmd_job(
                "sync-doc-links --check",
                "",
                xrt_aln_script(Repo, "tools/scripts/sync-doc-links.aln", ["--check"]),
                Envp,
                Wd,
                nil
            ),
            xrt_cmd_job(
                "update-bench-docs --check",
                "",
                xrt_aln_script(Repo, "tools/scripts/update-bench-docs.aln", ["--check"]),
                Envp,
                Wd,
                nil
            )
        ]
    ).

%% Run Wave 1 and Wave 2 test suites with CPU partitioning (3-way Wave 2 concurrency when jobs >= 6), returning updated runner state.
% !caps: (!io !fs !exec !actors !try)
xrt_do_linux_test_body(St, Cfg, Jobs, LeanLog, IrvLog) ->
    TestConfig = exp_sh:mktemp_dir("alien-tcfg"),
    case (TestConfig =:= nil orelse TestConfig =:= []) of
        true -> xrt_record_step(St, "test-config", "failed to create temp XDG_CONFIG_HOME dir\n", 1, "", "");
        false ->
            W1 = (xrt_wave1_jobs(Cfg, IrvLog) ++ (xrt_compression_jobs(Cfg) ++ xrt_mt_ml_jobs(Cfg))),
            St1 = case (Jobs > 1) of
                true -> xrt_run_wave(St, Jobs, W1);
                false -> xrt_run_serial_list(St, W1)
            end,
            St2 = case (Jobs >= 6) of
                true -> Q = al_div(Jobs, 4),
                Lj = case (Q < 2) of
                    true -> 2;
                    false -> Q
                end,
                Fj = Lj,
                R = (Jobs - (Lj + Fj)),
                Tj = case (R < 2) of
                    true -> 2;
                    false -> R
                end,
                xrt_run_wave(St1, 3, xrt_wave2_jobs(Cfg, TestConfig, Tj, Lj, Fj, LeanLog));
                false -> case (Jobs >= 4) of
                    true -> Sj = al_div(Jobs, 2),
                    xrt_run_wave(St1, 2, xrt_wave2_jobs(Cfg, TestConfig, Sj, Sj, Sj, LeanLog));
                    false -> case (Jobs >= 2) of
                        true -> xrt_run_wave(St1, 1, xrt_wave2_jobs(Cfg, TestConfig, Jobs, Jobs, Jobs, LeanLog));
                        false -> xrt_run_serial_list(St1, xrt_wave2_jobs(Cfg, TestConfig, 1, 1, 1, LeanLog))
                    end
                end
            end,
            exp_sh:rm_rf(TestConfig),
            St2
    end.

%% Use the native phase dispatcher on Darwin and retain the full Linux suite elsewhere.
% !caps: (!io !fs !exec !actors !try)
xrt_do_test_body(St, Cfg, Jobs, LeanLog, IrvLog) ->
    case al_truthy(xrt_darwin_arm64_p()) of
        true -> xrt_darwin_test_body(St, Cfg);
        false -> xrt_do_linux_test_body(St, Cfg, Jobs, LeanLog, IrvLog)
    end.

%% Build and execute the six showcase jobs inside a caller-owned private run directory, parallelizing when jobs > 1.
% !caps: (!io !fs !exec !actors !try)
xrt_run_examples_work(St, Cfg, Work, Jobs) ->
    Repo = maps:get("repo", Cfg, nil),
    NeedCd = maps:get("need-cd", Cfg, nil),
    Wd = case al_truthy(NeedCd) of
        true -> Repo;
        false -> nil
    end,
    ScriptPath = maps:get("script-path", Cfg, nil),
    EnvS = [al_cons("PATH", ScriptPath)],
    ExJobs = [
        xrt_cmd_job(
            "example: hello_pure.aln",
            "",
            ["build/alien", "--strict-types", "--file", "examples/hello_pure.aln", "--run", "demo"],
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "example: macros_demo.aln",
            "",
            ["build/alien", "--lib-dir", "lib", "--file", "examples/macros_demo.aln", "--run", "demo"],
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "example: traits_demo.aln",
            "",
            [
                "build/alien",
                "--strict-types",
                "--caps",
                "none",
                "--file",
                "examples/traits_demo.aln",
                "--run",
                "main"
            ],
            EnvS,
            Wd,
            nil
        ),
        xrt_cmd_job(
            "example: multicore_actors.aln",
            "",
            ["build/alien", "--strict-types", "--file", "examples/multicore_actors.aln", "--run", "demo"],
            EnvS,
            Wd,
            nil
        ),
        xrt_mk_job(
            'ex-remote-jit',
            "example: remote_jit_tcp.aln",
            "",
            al_vec([Repo, NeedCd, ScriptPath, Work])
        ),
        xrt_mk_job('ex-tcp-actors', "example: tcp_actors.aln", "", al_vec([Repo, NeedCd, ScriptPath, Work]))
    ],
    case (Jobs > 1) of
        true -> xrt_run_wave(St, Jobs, ExJobs);
        false -> xrt_run_serial_list(St, ExJobs)
    end.

%% Clean example binaries on both passing and failing steps, keeping concurrent runs independent.
% !caps: (!io !fs !exec !actors !try)
xrt_do_examples_body(St, Cfg, Jobs) ->
    Work = exp_sh:mktemp_dir("alien-examples"),
    case (Work =:= nil orelse Work =:= []) of
        true -> xrt_record_step(St, "examples workspace", "failed to create temp dir", 1, "", "");
        false ->
            Out = xrt_run_examples_work(St, Cfg, Work, Jobs),
            case al_truthy(exp_sh:rm_rf(Work)) of
                true -> Out;
                false -> xrt_record_step(Out, "examples workspace", ("could not clean " ++ Work), 1, "", "")
            end
    end.

%% Validate that a string is a decimal number matching ^[0-9]+(\.[0-9]+)?$.
xrt_dec_num_str_p(Txt) ->
    Dot = exp_str:index_of(Txt, "."),
    case (Dot < 0) of
        true -> exp_str:digits_p(Txt);
        false ->
            case al_truthy(exp_str:digits_p(al_sub(Txt, 0, Dot))) of
                true ->
                    exp_str:digits_p(al_sub(Txt, al_wrap((Dot + 1)), al_len(Txt)));
                false -> nil
            end
    end.

%% Match anchored `^SELF-TEST ALL PASSED in [0-9]+(\.[0-9]+)? ms$` in an alien-lean log.
xrt_lean_all_passed_line_p(Ln) ->
    Pfx = "SELF-TEST ALL PASSED in ",
    Sfx = " ms",
    case al_truthy(exp_str:starts_with(Ln, Pfx)) of
        true ->
            case al_truthy(exp_str:ends_with(Ln, Sfx)) of
                true ->
                    begin
                        Start = al_len(Pfx),
                        End = al_wrap((al_len(Ln) - al_len(Sfx))),
                        case (End > Start) of true -> xrt_dec_num_str_p(al_sub(Ln, Start, End)); false -> nil end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Scan lines to check whether any line satisfies xrt-lean-all-passed-line-p.
xrt_any_lean_all_passed_p(Lines) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false -> case al_truthy(xrt_lean_all_passed_line_p(al_car(Lines))) of
            true -> true;
            false -> xrt_any_lean_all_passed_p(al_cdr(Lines))
        end
    end.

%% Verify that a saved alien-lean log represents a complete, skip-free, passing run eligible for reuse in `all`.
% !caps: (!fs-ro !try)
xrt_lean_log_reusable_p(LogPath) ->
    RcPath = (LogPath ++ ".rc"),
    case (not (al_truthy(xrt_plain_reg_file_p(LogPath)) andalso al_truthy(xrt_plain_reg_file_p(RcPath)))) of
        true -> nil;
        false ->
            RcRaw = exp_sh:read_file_or(RcPath, nil),
            case ((RcRaw =:= nil orelse RcRaw =:= []) orelse (not (exp_str:trim(RcRaw) =:= "0"))) of
                true -> nil;
                false ->
                    Body = exp_sh:read_file_or(LogPath, nil),
                    case is_list(Body) of
                        true ->
                            case al_truthy(xrt_any_lean_all_passed_p(exp_str:split_lines(Body))) of
                                true ->
                                    ((not al_truthy(exp_str:contains(Body, "[SKIP]"))) andalso
                                        (not al_truthy(exp_str:contains(Body, "[FAIL]"))) andalso
                                        (not al_truthy(exp_str:contains(Body, "SELF-TEST FAILED"))) andalso
                                        (not al_truthy(exp_str:contains(Body, "SKIPPED CHECKS"))));
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Verify that a saved alien-ir-verify log represents a clean passing run eligible for reuse in `all`.
% !caps: (!fs-ro !try)
xrt_irv_log_reusable_p(LogPath) ->
    RcPath = (LogPath ++ ".rc"),
    case (not (al_truthy(xrt_plain_reg_file_p(LogPath)) andalso al_truthy(xrt_plain_reg_file_p(RcPath)))) of
        true -> nil;
        false ->
            RcRaw = exp_sh:read_file_or(RcPath, nil),
            case ((RcRaw =:= nil orelse RcRaw =:= []) orelse (not (exp_str:trim(RcRaw) =:= "0"))) of
                true -> nil;
                false ->
                    Body = exp_sh:read_file_or(LogPath, nil),
                    (is_list(Body) andalso
                        (not al_truthy(exp_str:contains(Body, "IR-VERIFY FAIL"))) andalso
                        (not al_truthy(exp_str:contains(Body, "[FAIL]"))))
            end
    end.

%% Run deps preflight unless ALIEN_DEPS_DONE is set, returning 0 on success or 1 on fatal missing binaries.
% !caps: (!io !fs-ro !exec)
xrt_ensure_deps(Cfg) ->
    case al_truthy(maps:get("deps-done", Cfg, nil)) of
        true -> 0;
        false -> xrt_run_deps(maps:get("repo", Cfg, nil), maps:get("aug-path", Cfg, nil))
    end.

%% Run the `test` command: deps preflight, Wave 1 + Wave 2 test suites, and summary.
% !caps: (!io !fs !exec !actors !try)
xrt_cmd_test(Cfg, Jobs) ->
    Drc = xrt_ensure_deps(Cfg),
    case (not (Drc =:= 0)) of
        true -> Drc;
        false ->
            St = xrt_do_test_body(xrt_new_state(nil), Cfg, Jobs, "", ""),
            al_car(xrt_summary(St))
    end.

%% Delegate the opt-in web gate without requiring the compiler self-test or proof tools.
% local
% !caps: (!io !fs-ro !exec)
xrt_cmd_web(Cfg, Jobs, Opts) ->
    Repo = maps:get("repo", Cfg, nil),
    Runner = exp_sh:path_join(Repo, "build/alien-run"),
    Script = "tests/web/run_web_tests.aln",
    Args = append(
        ["--lib-dir", "lib", Script, "--jobs", al_str(xrt_cap16(Jobs))],
        case al_truthy(maps:get("fast", Opts, nil)) of
            true -> ["--fast"];
            false -> nil
        end,
        case al_truthy(maps:get("full", Opts, nil)) of
            true -> ["--full"];
            false -> nil
        end
    ),
    case (not (al_truthy(exp_sh:file_p(Runner)) andalso al_truthy(exp_sh:exec_p(Runner)))) of
        true ->
            print_err("[FAIL] web: build/alien-run not found or not executable"),
            1;
        false ->
            R = xrt_exec_in_repo(
                Repo,
                maps:get("need-cd", Cfg, nil),
                [al_cons("PATH", maps:get("script-path", Cfg, nil))],
                al_cons(Runner, Args)
            ),
            xrt_write_stdout(al_at(R, 1)),
            xrt_write_stderr(al_at(R, 2)),
            al_at(R, 0)
    end.

%% Run the `examples` command: deps preflight, all examples (parallel when jobs > 1), and summary.
% !caps: (!io !fs !exec !actors !try)
xrt_cmd_examples(Cfg, Jobs) ->
    Drc = xrt_ensure_deps(Cfg),
    case (not (Drc =:= 0)) of
        true -> Drc;
        false ->
            St = xrt_do_examples_body(xrt_new_state(nil), Cfg, Jobs),
            al_car(xrt_summary(St))
    end.

%% Run the `verify` command: deps preflight, bench/verify/run_verify, and summary.
% !caps: (!io !fs !exec !try)
xrt_cmd_verify(Cfg) ->
    Drc = xrt_ensure_deps(Cfg),
    case (not (Drc =:= 0)) of
        true -> Drc;
        false ->
            Job = xrt_mk_job(
                'verify-cmd',
                "bench/verify/run_verify",
                "",
                al_vec([
                    maps:get("repo", Cfg, nil),
                    maps:get("need-cd", Cfg, nil),
                    maps:get("script-path", Cfg, nil),
                    nil
                ])
            ),
            St = xrt_run_serial_step(xrt_new_state(nil), Job),
            al_car(xrt_summary(St))
    end.

%% Run the `all` command: deps once, test + examples + verify with verified log reuse, and summary.
% !caps: (!io !fs !exec !actors !try)
xrt_cmd_all(Cfg, Jobs) ->
    Drc = xrt_ensure_deps(Cfg),
    case (not (Drc =:= 0)) of
        true -> Drc;
        false ->
            Vdir = exp_sh:mktemp_dir("alien-vlogs"),
            case (Vdir =:= nil orelse Vdir =:= []) of
                true ->
                    print_err("FATAL: failed to create verify logs temp dir"),
                    1;
                false ->
                    LeanLog = exp_sh:path_join(Vdir, "alien_lean_selftest.log"),
                    IrvLog = exp_sh:path_join(Vdir, "alien_ir_verify_selftest.log"),
                    St1 = xrt_do_test_body(xrt_new_state(nil), Cfg, Jobs, LeanLog, IrvLog),
                    St2 = xrt_do_examples_body(St1, Cfg, Jobs),
                    Vargs1 = case al_truthy(xrt_lean_log_reusable_p(LeanLog)) of
                        true -> ["--lean-selftest-log", LeanLog];
                        false -> nil
                    end,
                    Vargs2 = case al_truthy(xrt_irv_log_reusable_p(IrvLog)) of
                        true -> (Vargs1 ++ ["--ir-verify-log", IrvLog]);
                        false -> Vargs1
                    end,
                    Vjob = xrt_mk_job(
                        'verify-cmd',
                        "bench/verify/run_verify",
                        "",
                        al_vec([
                            maps:get("repo", Cfg, nil),
                            maps:get("need-cd", Cfg, nil),
                            maps:get("script-path", Cfg, nil),
                            Vargs2
                        ])
                    ),
                    St3 = xrt_run_serial_step(St2, Vjob),
                    exp_sh:rm_rf(Vdir),
                    al_car(xrt_summary(St3))
            end
    end.

%% Run the `fuzz` command: deps preflight, alien-fuzz --self-test --lean-oracle --ir-verify, and summary.
% !caps: (!io !fs !exec !try)
xrt_cmd_fuzz(Cfg, Jobs) ->
    Drc = xrt_ensure_deps(Cfg),
    case (not (Drc =:= 0)) of
        true -> Drc;
        false ->
            Wd = case al_truthy(maps:get("need-cd", Cfg, nil)) of
                true -> maps:get("repo", Cfg, nil);
                false -> nil
            end,
            EnvS = [al_cons("PATH", maps:get("script-path", Cfg, nil))],
            Job = xrt_cmd_job(
                "alien-fuzz --self-test --lean-oracle --ir-verify",
                "",
                [
                    "build/alien-fuzz",
                    "--self-test",
                    "--lean-oracle",
                    "--ir-verify",
                    "--jobs",
                    al_str(xrt_cap16(Jobs))
                ],
                EnvS,
                Wd,
                nil
            ),
            St = xrt_run_serial_step(xrt_new_state(nil), Job),
            al_car(xrt_summary(St))
    end.

%% Scan lines to test whether any line equals exact-str.
xrt_has_exact_line_p(Lines, ExactStr) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false -> case (al_car(Lines) =:= ExactStr) of
            true -> true;
            false -> xrt_has_exact_line_p(al_cdr(Lines), ExactStr)
        end
    end.

%% Scan lines to test whether any line starts with pfx.
xrt_has_prefix_line_p(Lines, Pfx) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false -> case al_truthy(exp_str:starts_with(al_car(Lines), Pfx)) of
            true -> true;
            false -> xrt_has_prefix_line_p(al_cdr(Lines), Pfx)
        end
    end.

%% Test whether line matches `[PASS] <label> (<digits>s)`.
xrt_pass_dur_line_p(Ln, Label) ->
    Pfx = ("[PASS] " ++ Label ++ " ("),
    case al_truthy(exp_str:starts_with(Ln, Pfx)) of
        true ->
            case al_truthy(exp_str:ends_with(Ln, "s)")) of
                true ->
                    begin
                        Mid = al_sub(Ln, al_len(Pfx), al_wrap((al_len(Ln) - 2))),
                        exp_str:digits_p(Mid)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Scan lines to test whether any line matches `[PASS] <label> (<digits>s)`.
xrt_has_pass_dur_line_p(Lines, Label) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false -> case al_truthy(xrt_pass_dur_line_p(al_car(Lines), Label)) of
            true -> true;
            false -> xrt_has_pass_dur_line_p(al_cdr(Lines), Label)
        end
    end.

%% Test whether line matches `[FAIL] <label> (rc=<positive-int>)`.
xrt_fail_pos_rc_line_p(Ln, Label) ->
    Pfx = ("[FAIL] " ++ Label ++ " (rc="),
    case al_truthy(exp_str:starts_with(Ln, Pfx)) of
        true ->
            case al_truthy(exp_str:ends_with(Ln, ")")) of
                true ->
                    begin
                        Mid = al_sub(Ln, al_len(Pfx), al_wrap((al_len(Ln) - 1))),
                        V = exp_str:parse_pos_int(Mid),
                        (not (V =:= nil orelse V =:= []))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Scan lines to test whether any line matches `[FAIL] <label> (rc=<positive-int>)`.
xrt_has_fail_pos_rc_line_p(Lines, Label) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false -> case al_truthy(xrt_fail_pos_rc_line_p(al_car(Lines), Label)) of
            true -> true;
            false -> xrt_has_fail_pos_rc_line_p(al_cdr(Lines), Label)
        end
    end.

%% Return the 0-based line index of exact-str in lines, or -1 if not found.
xrt_line_index(Lines, ExactStr, Idx) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> -1;
        false -> case (al_car(Lines) =:= ExactStr) of
            true -> Idx;
            false -> xrt_line_index(al_cdr(Lines), ExactStr, al_wrap((Idx + 1)))
        end
    end.

%% Assert condition ok in summary-selftest, printing a [FAIL] line on mismatch and returning updated fail count.
% !caps: !io
xrt_st_check(Ok, Desc, Fail) ->
    case al_truthy(Ok) of
        true -> Fail;
        false ->
            print(("[FAIL] summary-selftest: " ++ Desc)),
            al_wrap((Fail + 1))
    end.

%% Run all invalid CLI flag tests against self-exe, verifying exit code 2 and zero arithmetic noise.
% !caps: (!io !exec)
xrt_st_bad_cli_loop(SelfExe, Cases, Fail) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> Fail;
        false ->
            C = al_car(Cases),
            Desc = al_car(C),
            Argv = al_cons(SelfExe, al_cdr(C)),
            Res = exp_sh:exec_cmd(Argv, ""),
            Rc = al_at(Res, 0),
            Comb = xrt_combine_output(al_at(Res, 1), al_at(Res, 2)),
            _Th1 = Fail,
            _Th2 = xrt_st_check((Rc =:= 2), ("'" ++ Desc ++ "' must exit 2 (got " ++ al_str(Rc) ++ ")"), _Th1),
            _Th3 = xrt_st_check(
                ((not al_truthy(exp_str:contains(Comb, "Illegal number"))) andalso
                    (not al_truthy(exp_str:contains(Comb, "integer expression")))),
                ("no arithmetic noise for '" ++ Desc ++ "'"),
                _Th2
            ),
            xrt_st_bad_cli_loop(SelfExe, al_cdr(Cases), _Th3)
    end.

%% Run summary-selftest Cases 1-3 covering serial clean, skip-aware, and failing step accounting.
% local
% !caps: (!io !fs !exec !try)
xrt_st_serial_cases(F) ->
    S1a = xrt_run_serial_step(
        xrt_new_state(true),
        xrt_cmd_job("fake-clean", "", ["/bin/sh", "-c", "echo ok"], nil, nil, nil)
    ),
    R1 = xrt_summary(S1a),
    L1 = exp_str:split_lines(xrt_captured_text(al_cdr(R1))),
    F0 = xrt_st_check(xrt_has_exact_line_p(L1, "[PASS] fake-clean"), "case1 clean PASS", F),
    F1 = xrt_st_check(
        xrt_has_exact_line_p(L1, "all steps passed (0 checks skipped)"),
        "case1 clean headline",
        F0
    ),
    F2 = xrt_st_check((al_car(R1) =:= 0), "case1 clean rc", F1),
    S2a = xrt_run_serial_step(
        xrt_new_state(true),
        xrt_cmd_job(
            "fake-ir",
            "",
            ["/bin/sh", "-c", "echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""],
            nil,
            nil,
            nil
        )
    ),
    S2b = xrt_run_serial_step(
        S2a,
        xrt_cmd_job(
            "fake-skip",
            "",
            [
                "/bin/sh",
                "-c",
                "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
            ],
            nil,
            nil,
            nil
        )
    ),
    R2 = xrt_summary(S2b),
    L2 = exp_str:split_lines(xrt_captured_text(al_cdr(R2))),
    F3 = xrt_st_check(
        xrt_has_prefix_line_p(L2, "[PASS-WITH-SKIPS] fake-ir (1 skipped: objdump"),
        "case2 ir skip not PASS",
        F2
    ),
    F4 = xrt_st_check(
        (not al_truthy(xrt_has_prefix_line_p(L2, "[PASS] fake-ir"))),
        "case2 ir plain PASS absent",
        F3
    ),
    F5 = xrt_st_check(
        xrt_has_prefix_line_p(L2, "[PASS-WITH-SKIPS] fake-skip (2 skipped: as, node"),
        "case2 count and tools",
        F4
    ),
    F6 = xrt_st_check(
        xrt_has_prefix_line_p(L2, "SKIPPED: 3 skipped check(s) in 2 step(s)"),
        "case2 SKIPPED list",
        F5
    ),
    F7 = xrt_st_check(xrt_has_prefix_line_p(L2, "PASSED-WITH-SKIPS: "), "case2 final headline", F6),
    F8 = xrt_st_check(
        (not al_truthy(xrt_has_prefix_line_p(L2, "all steps passed"))),
        "case2 no plain all-passed",
        F7
    ),
    F9 = xrt_st_check((al_car(R2) =:= 0), "case2 skip rc must stay 0", F8),
    S3a = xrt_run_serial_step(
        xrt_new_state(true),
        xrt_cmd_job("fake-bad", "", ["/bin/sh", "-c", "exit 3"], nil, nil, nil)
    ),
    R3 = xrt_summary(S3a),
    L3 = exp_str:split_lines(xrt_captured_text(al_cdr(R3))),
    F10 = xrt_st_check(xrt_has_exact_line_p(L3, "[FAIL] fake-bad (rc=3)"), "case3 fail line", F9),
    xrt_st_check((al_car(R3) =:= 1), "case3 fail rc", F10).

%% Run summary-selftest Cases 3b-3e covering dup-defs-check on clean, duplicate, multiline-literal, and unterminated trees.
% local
% !caps: (!io !fs)
xrt_st_dup_defs_cases(DdRoot, DdTools, DdSrc, F) ->
    _M1 = exp_sh:mkdir_p(DdTools),
    _M2 = exp_sh:mkdir_p(DdSrc),
    _W1 = write_file(exp_sh:path_join(DdTools, "t.aln"), "(def a (x) 1)\n(defun b () 1)\n"),
    _W2 = write_file(exp_sh:path_join(DdSrc, "xa_a.aln"), "(def q () 1)\n"),
    _W3 = write_file(exp_sh:path_join(DdSrc, "xa_b.aln"), "(def r () 2)\n"),
    _W4 = write_file(exp_sh:path_join(DdSrc, "xa_compiler_all.aln"), "(def q () 1)\n(def r () 2)\n"),
    Dd1 = xrt_dup_defs_check(DdRoot),
    F12 = xrt_st_check((al_at(Dd1, 0) =:= 0), "case3b dup_defs_check rejected a clean tree", F),
    _W5 = write_file(
        exp_sh:path_join(DdTools, "t.aln"),
        "(def a (x) 1)\n(defun b () 1)\n(defmacro a (y) 2)\n"
    ),
    Dd2 = xrt_dup_defs_check(DdRoot),
    F13 = xrt_st_check(
        (not (al_at(Dd2, 0) =:= 0)),
        "case3b dup_defs_check missed a def/defmacro repeat in tools/",
        F12
    ),
    _W6 = write_file(
        exp_sh:path_join(DdTools, "t.aln"),
        "(def (g a) ((x a)) -> a x)\n(defun-local g (x) x)\n"
    ),
    Dd2b = xrt_dup_defs_check(DdRoot),
    F13b = xrt_st_check(
        (not (al_at(Dd2b, 0) =:= 0)),
        "case3b dup_defs_check missed generic def / defun-local repeat in tools/",
        F13
    ),
    _W6b = write_file(exp_sh:path_join(DdTools, "t.aln"), "(def (g a) ((x a)) -> a x)\n"),
    _W7 = write_file(exp_sh:path_join(DdSrc, "xa_b.aln"), "(def r () 2)\n(defun q () 2)\n"),
    Dd3 = xrt_dup_defs_check(DdRoot),
    F14a = xrt_st_check(
        (not (al_at(Dd3, 0) =:= 0)),
        "case3b dup_defs_check missed a cross-module repeat in src/",
        F13b
    ),
    _W7b = write_file(exp_sh:path_join(DdSrc, "xa_b.aln"), "(def (q a) ((x a)) -> a x)\n"),
    Dd3b = xrt_dup_defs_check(DdRoot),
    F14 = xrt_st_check(
        (not (al_at(Dd3b, 0) =:= 0)),
        "case3b dup_defs_check missed a generic cross-module repeat in src/",
        F14a
    ),
    _W7c = write_file(exp_sh:path_join(DdSrc, "xa_b.aln"), "(def r () 2)\n"),
    DdEmbed = (";; payload whose column-0 lines are string bytes\n" ++ "(def xa-c-embed () -> str\n" ++ "  \"(def q () 1)\n" ++ "(defun r () \\\"x\\\")\n" ++ "(def s () \\\"(\\\")\")\n" ++ ";; |bar| in a comment: \"quote\n" ++ "(def xa-c-sym () '|a\n" ++ "(def q () 2)|)\n" ++ "(def xa-c-after () 1)\n"),
    _W7d = write_file(exp_sh:path_join(DdSrc, "xa_c.aln"), DdEmbed),
    Dd3c = xrt_dup_defs_check(DdRoot),
    F14c = xrt_st_check(
        (al_at(Dd3c, 0) =:= 0),
        "case3c dup_defs_check counted text inside a multi-line literal",
        F14
    ),
    _W7e = write_file(exp_sh:path_join(DdSrc, "xa_c.aln"), (DdEmbed ++ "(def q () 9)\n")),
    Dd3d = xrt_dup_defs_check(DdRoot),
    F14d = xrt_st_check(
        case (not (al_at(Dd3d, 0) =:= 0)) of
            true ->
                exp_str:contains(al_at(Dd3d, 1), "\nq\n");
            false -> nil
        end,
        "case3d dup_defs_check missed a repeat after a multi-line literal",
        F14c
    ),
    _W7f = write_file(exp_sh:path_join(DdSrc, "xa_c.aln"), "(def xa-c-bad () \"never closed\n(def q () 1)\n"),
    Dd3e = xrt_dup_defs_check(DdRoot),
    F14e = xrt_st_check(
        case (not (al_at(Dd3e, 0) =:= 0)) of
            true ->
                exp_str:contains(al_at(Dd3e, 1), "unterminated string");
            false -> nil
        end,
        "case3e dup_defs_check accepted a file that ends inside a string literal",
        F14d
    ),
    _W7g = write_file(exp_sh:path_join(DdSrc, "xa_c.aln"), DdEmbed),
    F14e.

%% Run summary-selftest Cases 4-6b covering parallel wave throttling, ordering, LOG_SAVE_PATH, failures, SIGKILL, and mixed actors.
% local
% !caps: (!io !fs !exec !actors !try)
xrt_st_wave_cases(Tdir, DdRoot, DdSrc, F) ->
    P4Log = exp_sh:path_join(Tdir, "p4.log"),
    S4a = xrt_run_wave(
        xrt_new_state(true),
        2,
        [
            xrt_cmd_job(
                "fake-p1",
                "",
                ["/bin/sh", "-c", "sleep 0.25 2>/dev/null || true; echo ok1"],
                nil,
                nil,
                nil
            ),
            xrt_cmd_job(
                "fake-p2",
                "",
                [
                    "/bin/sh",
                    "-c",
                    "sleep 0.1 2>/dev/null || true; echo \"IR-VERIFY PASS (1 ms): elf_vs_gas=SKIPPED(objdump not found)\""
                ],
                nil,
                nil,
                nil
            ),
            xrt_cmd_job(
                "fake-p3",
                "",
                [
                    "/bin/sh",
                    "-c",
                    "echo \"  [SKIP] a check: node not found\"; echo \"  [SKIP] b check: as not found\""
                ],
                nil,
                nil,
                nil
            ),
            xrt_cmd_job("fake-p4", P4Log, ["/bin/sh", "-c", "echo saved-line; exit 0"], nil, nil, nil)
        ]
    ),
    R4 = xrt_summary(S4a),
    L4 = exp_str:split_lines(xrt_captured_text(al_cdr(R4))),
    I4a = xrt_line_index(L4, ">>> fake-p1", 0),
    I4b = xrt_line_index(L4, ">>> fake-p2", 0),
    I4c = xrt_line_index(L4, ">>> fake-p3", 0),
    I4d = xrt_line_index(L4, ">>> fake-p4", 0),
    F15 = xrt_st_check(xrt_has_pass_dur_line_p(L4, "fake-p1"), "case4 wave clean PASS", F),
    F16 = xrt_st_check(
        xrt_has_prefix_line_p(L4, "[PASS-WITH-SKIPS] fake-p2 (1 skipped: objdump"),
        "case4 wave ir skip",
        F15
    ),
    F17 = xrt_st_check(
        xrt_has_prefix_line_p(L4, "[PASS-WITH-SKIPS] fake-p3 (2 skipped: as, node"),
        "case4 wave two skips",
        F16
    ),
    F18 = xrt_st_check(xrt_has_pass_dur_line_p(L4, "fake-p4"), "case4 wave throttled 4th job", F17),
    F19 = xrt_st_check(
        xrt_has_prefix_line_p(L4, "SKIPPED: 3 skipped check(s) in 2 step(s)"),
        "case4 wave SKIPPED list",
        F18
    ),
    F20 = xrt_st_check(xrt_has_prefix_line_p(L4, "PASSED-WITH-SKIPS: "), "case4 wave final headline", F19),
    F21 = xrt_st_check(
        (not al_truthy(xrt_has_prefix_line_p(L4, "all steps passed"))),
        "case4 wave no plain all-passed",
        F20
    ),
    F22 = xrt_st_check((al_car(R4) =:= 0), "case4 wave skip rc must stay 0", F21),
    F23 = xrt_st_check(
        ((I4a >= 0) andalso (I4b > I4a) andalso (I4c > I4b) andalso (I4d > I4c)),
        "case4 wave ordering broken",
        F22
    ),
    P4Body = exp_sh:read_file_or(P4Log, nil),
    P4Rc = exp_sh:read_file_or((P4Log ++ ".rc"), nil),
    P4Ok = case is_list(P4Body) of
        true ->
            case is_list(P4Rc) of
                true ->
                    case al_truthy(xrt_has_exact_line_p(exp_str:split_lines(P4Body), "saved-line")) of
                        true ->
                            (exp_str:trim(P4Rc) =:= "0");
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    F24 = xrt_st_check(P4Ok, "case4 wave LOG_SAVE_PATH not captured", F23),
    S5a = xrt_run_wave(
        xrt_new_state(true),
        3,
        [
            xrt_cmd_job(
                "fake-ok1",
                "",
                ["/bin/sh", "-c", "sleep 0.2 2>/dev/null || true; echo ok1"],
                nil,
                nil,
                nil
            ),
            xrt_cmd_job(
                "fake-bad2",
                "",
                ["/bin/sh", "-c", "sleep 0.05 2>/dev/null || true; echo boom; exit 3"],
                nil,
                nil,
                nil
            ),
            xrt_cmd_job("fake-ok3", "", ["/bin/sh", "-c", "echo ok3"], nil, nil, nil)
        ]
    ),
    R5 = xrt_summary(S5a),
    L5 = exp_str:split_lines(xrt_captured_text(al_cdr(R5))),
    I5a = xrt_line_index(L5, ">>> fake-ok1", 0),
    I5b = xrt_line_index(L5, ">>> fake-bad2", 0),
    I5c = xrt_line_index(L5, ">>> fake-ok3", 0),
    F25 = xrt_st_check(xrt_has_pass_dur_line_p(L5, "fake-ok1"), "case5 ok1", F24),
    F26 = xrt_st_check(xrt_has_exact_line_p(L5, "[FAIL] fake-bad2 (rc=3)"), "case5 bad2", F25),
    F27 = xrt_st_check(xrt_has_pass_dur_line_p(L5, "fake-ok3"), "case5 ok3", F26),
    F28 = xrt_st_check(xrt_has_exact_line_p(L5, "FAILED steps:"), "case5 failed headline", F27),
    F29 = xrt_st_check((al_car(R5) =:= 1), "case5 wave fail rc must be 1", F28),
    F30 = xrt_st_check(
        ((I5a >= 0) andalso (I5b > I5a) andalso (I5c > I5b)),
        "case5 wave ordering broken",
        F29
    ),
    S6a = xrt_run_wave(
        xrt_new_state(true),
        0,
        [
            xrt_cmd_job("fake-killed", "", ["/bin/sh", "-c", "kill -9 $$"], nil, nil, nil),
            xrt_cmd_job("fake-ok6", "", ["/bin/sh", "-c", "echo ok6"], nil, nil, nil)
        ]
    ),
    R6 = xrt_summary(S6a),
    L6 = exp_str:split_lines(xrt_captured_text(al_cdr(R6))),
    F31 = xrt_st_check(xrt_has_fail_pos_rc_line_p(L6, "fake-killed"), "case6 killed FAIL", F30),
    F32 = xrt_st_check(xrt_has_pass_dur_line_p(L6, "fake-ok6"), "case6 ok PASS", F31),
    F33 = xrt_st_check((al_car(R6) =:= 1), "case6 SIGKILLed job rc must be 1", F32),
    _W8 = write_file(exp_sh:path_join(DdSrc, "xa_b.aln"), "(def r () 2)\n"),
    S6b = xrt_run_wave(
        xrt_new_state(true),
        2,
        [
            xrt_cmd_job(
                "actor-cmd1",
                "",
                ["/bin/sh", "-c", "sleep 0.1 2>/dev/null || true; echo a1"],
                nil,
                nil,
                nil
            ),
            xrt_mk_job('dup-defs', "actor-dup-clean", "", DdRoot),
            xrt_cmd_job("actor-cmd2", "", ["/bin/sh", "-c", "echo a2"], nil, nil, nil)
        ]
    ),
    R6b = xrt_summary(S6b),
    L6b = exp_str:split_lines(xrt_captured_text(al_cdr(R6b))),
    I6a = xrt_line_index(L6b, ">>> actor-cmd1", 0),
    I6b = xrt_line_index(L6b, ">>> actor-dup-clean", 0),
    I6c = xrt_line_index(L6b, ">>> actor-cmd2", 0),
    xrt_st_check(
        case (al_car(R6b) =:= 0) of
            true ->
                case al_truthy(xrt_has_pass_dur_line_p(L6b, "actor-dup-clean")) of
                    true ->
                        ((I6a >= 0) andalso (I6b > I6a) andalso (I6c > I6b));
                    false -> nil
                end;
            false -> nil
        end,
        "case6b heterogeneous actor wave",
        F33
    ).

%% Run summary-selftest Cases 7-8 covering invalid CLI flags, empty ALIEN_TEST_JOBS, cap16, and result-list mismatches.
% local
% !caps: (!io !fs !exec !try)
xrt_st_cli_and_accounting_cases(SelfExe, F) ->
    BadCases = [
        ["-j ''" | ["-j", "", "deps"]],
        ["--jobs ''" | ["--jobs", "", "deps"]],
        ["-j 0" | ["-j", "0", "deps"]],
        ["-j0" | ["-j0", "deps"]],
        ["-j abc" | ["-j", "abc", "deps"]],
        ["-j huge" | ["-j", "100000000000000000000", "deps"]],
        ["--jobs=" | ["--jobs=", "deps"]],
        ["--jobs 10000" | ["--jobs", "10000", "deps"]],
        ["-j missing" | ["-j"]],
        ["--jobs missing" | ["--jobs"]],
        ["--gc-size abc" | ["--gc-size", "abc", "deps"]],
        ["--gc-thresh -1" | ["--gc-thresh", "-1", "deps"]],
        ["--gc-size=65536" | ["--gc-size=65536", "deps"]]
    ],
    F35 = xrt_st_bad_cli_loop(SelfExe, BadCases, F),
    R7Env = exp_sh:exec_env([al_cons("ALIEN_TEST_JOBS", "")], [SelfExe, "deps"], ""),
    F36 = xrt_st_check(
        (al_at(R7Env, 0) =:= 2),
        ("case7 empty ALIEN_TEST_JOBS must exit 2 (got " ++ al_str(al_at(R7Env, 0)) ++ ")"),
        F35
    ),
    F37 = xrt_st_check(
        ((xrt_cap16(34) =:= 16) andalso
            (xrt_cap16(3) =:= 3) andalso
            (xrt_cap16(0) =:= 1) andalso
            (xrt_cap16(-5) =:= 1)),
        "case7 cap16 broken",
        F36
    ),
    ProbeJobs = [xrt_cmd_job("expected", "", nil, nil, nil, nil)],
    ProbeResults = [al_vec(["wrong", 0, "", "", 0])],
    ProbeState = xrt_new_state(true),
    xrt_st_check(
        ((al_car(xrt_summary(xrt_record_sh_results(ProbeState, ProbeJobs, nil))) =:= 1) andalso
            (al_car(xrt_summary(xrt_record_sh_results(ProbeState, ProbeJobs, ProbeResults))) =:= 1) andalso
            (al_car(xrt_summary(xrt_record_sh_results(ProbeState, nil, ProbeResults))) =:= 1)),
        "case8 missing, mismatched, or extra results must fail",
        F37
    ).

%% Comprehensive regression test of serial/parallel accounting, dup_defs, SIGKILL, LOG_SAVE_PATH, and CLI exit 2.
% !caps: (!io !fs !exec !actors !try)
xrt_cmd_summary_selftest(Cfg) ->
    Tdir = exp_sh:mktemp_dir("alien-sst"),
    case (Tdir =:= nil orelse Tdir =:= []) of
        true ->
            print("[FAIL] summary-selftest: failed to create temp dir"),
            1;
        false ->
            SelfExe = maps:get("self-exe", Cfg, nil),
            DdRoot = exp_sh:path_join(Tdir, "dd"),
            DdTools = exp_sh:path_join(DdRoot, "tools"),
            DdSrc = exp_sh:path_join(DdRoot, "src"),
            F1 = xrt_st_serial_cases(0),
            F2 = xrt_st_dup_defs_cases(DdRoot, DdTools, DdSrc, F1),
            F3 = xrt_st_wave_cases(Tdir, DdRoot, DdSrc, F2),
            F4 = xrt_st_cli_and_accounting_cases(SelfExe, F3),
            exp_sh:rm_rf(Tdir),
            case (F4 =:= 0) of
                true ->
                    print("[PASS] alien-runner summary-selftest (serial+parallel clean/skip/fail/throttle/SIGKILL/CLI accounting)"),
                    0;
                false -> 1
            end
    end.

%% Standalone entrypoint supporting both build/alien-run invocation and native ELF64 compilation.
% !caps: (!io !fs !exec !actors !try)
xa_cli_main() ->
    Argv = sys_argv(),
    Prog = case (Argv =:= nil orelse Argv =:= []) of
        true -> "alien-runner";
        false -> al_car(Argv)
    end,
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    GcEqRes = xrt_check_raw_gc_eq(Args),
    case (not al_truthy(exp_cli:ok_p(GcEqRes))) of
        true ->
            print_err(al_cdr(GcEqRes)),
            print_err(xrt_usage_text(Prog)),
            2;
        false ->
            Parsed = exp_cli:parse_args(Args, xrt_cli_specs()),
            case (not al_truthy(exp_cli:ok_p(Parsed))) of
                true ->
                    print_err(("ERROR: " ++ al_cdr(Parsed))),
                    print_err(xrt_usage_text(Prog)),
                    2;
                false ->
                    Opts = al_cdr(Parsed),
                    case al_truthy(maps:get("help", Opts, nil)) of
                        true ->
                            print(xrt_usage_text(Prog)),
                            0;
                        false ->
                            GcSzRes = xrt_validate_gc_opt("--gc-size", maps:get("gc-size", Opts, nil)),
                            GcThRes = xrt_validate_gc_opt("--gc-thresh", maps:get("gc-thresh", Opts, nil)),
                            case (not al_truthy(exp_cli:ok_p(GcSzRes))) of
                                true -> print_err(al_cdr(GcSzRes)),
                                2;
                                false -> case (not al_truthy(exp_cli:ok_p(GcThRes))) of
                                    true -> print_err(al_cdr(GcThRes)),
                                    2;
                                    false -> Pos = maps:get("_pos", Opts, nil),
                                    case ((is_list(Pos) andalso Pos =/= []) andalso (not al_null(al_cdr(Pos)))) of
                                        true ->
                                            print_err(("ERROR: unexpected extra argument '" ++ al_car(al_cdr(Pos)) ++ "'")),
                                            print_err(xrt_usage_text(Prog)),
                                            2;
                                        false ->
                                            Cmd = case (Pos =:= nil orelse Pos =:= []) of
                                                true -> "test";
                                                false -> al_car(Pos)
                                            end,
                                            case (not al_truthy(xrt_valid_cmd_p(Cmd))) of
                                                true ->
                                                    print_err(("ERROR: unknown command '" ++ Cmd ++ "'")),
                                                    print_err(xrt_usage_text(Prog)),
                                                    2;
                                                false ->
                                                    Cfg = xrt_build_config(Prog),
                                                    CliJobs = maps:get("jobs", Opts, nil),
                                                    JobsRes = case (not (CliJobs =:= nil orelse CliJobs =:= [])) of
                                                        true -> xrt_validate_jobs(CliJobs);
                                                        false -> case al_truthy(maps:get("has-env-jobs", Cfg, nil)) of
                                                            true -> xrt_validate_jobs(maps:get("env-jobs", Cfg, nil));
                                                            false -> exp_cli:ok(xrt_detect_jobs_with(maps:get("has-omp-env", Cfg, nil)))
                                                        end
                                                    end,
                                                    case (not al_truthy(exp_cli:ok_p(JobsRes))) of
                                                        true ->
                                                            print_err(al_cdr(JobsRes)),
                                                            2;
                                                        false ->
                                                            Jobs = al_cdr(JobsRes),
                                                            case (Cmd =:= "web") of
                                                                true -> xrt_cmd_web(Cfg, Jobs, Opts);
                                                                false -> case (al_truthy(maps:get("fast", Opts, nil)) orelse al_truthy(maps:get("full", Opts, nil))) of
                                                                    true -> print_err("ERROR: --fast and --full are only supported by web"),
                                                                    2;
                                                                    false -> case (Cmd =:= "deps") of
                                                                        true -> xrt_run_deps(maps:get("repo", Cfg, nil), maps:get("aug-path", Cfg, nil));
                                                                        false -> case (Cmd =:= "summary-selftest") of
                                                                            true -> xrt_cmd_summary_selftest(Cfg);
                                                                            false -> case (Cmd =:= "test") of
                                                                                true -> xrt_cmd_test(Cfg, Jobs);
                                                                                false -> case (Cmd =:= "examples") of
                                                                                    true -> xrt_cmd_examples(Cfg, Jobs);
                                                                                    false -> case (Cmd =:= "verify") of
                                                                                        true -> xrt_cmd_verify(Cfg);
                                                                                        false -> case (Cmd =:= "all") of
                                                                                            true -> xrt_cmd_all(Cfg, Jobs);
                                                                                            false -> case (Cmd =:= "fuzz") of
                                                                                                true -> xrt_cmd_fuzz(Cfg, Jobs);
                                                                                                false -> print_err(xrt_usage_text(Prog)),
                                                                                                2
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

