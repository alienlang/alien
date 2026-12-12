% [Alien pure view (erlang) | 75 fns, 0 structs | 58 effectful]
% effects: sys-exec=28
-module(alien_mod).
-export([xar_ensure_cache_dir_slow/1, xar_cache_sentinel_ok_p/3, xar_ensure_cache_dir/4, xar_default_tmp_cache/2, xar_resolve_cache_dir/5, xar_cache_check_owners_slow/3, xar_cache_check/4, xar_build_alien_cmd/6, xar_compile_to_bin/6, xar_ensure_file_mode/3, xar_publish_hint_in_stage/4, xar_refresh_hint_best_effort/3, xar_cache_compile_store/11, xar_build_exec_argv/3, xar_run_compiled/3, xar_report_compile_fail/1, xar_run_no_cache/4, xar_pick_fast_cache_dir/4, xar_make_hint_key/5, xar_read_valid_hint_key/2, xar_verify_fast_warm_entry/12, xar_try_fast_warm_hit/9, xar_run_cached/8, xar_caps_name_ok_p/1, xar_caps_parts_valid_loop/4, xar_caps_valid_p/1, xar_print_help/0, xar_default_opts/0, xar_take_opt/4, xar_take_caps/2, xar_parse_args_loop/2, xar_st_record/4, xar_st_stamp/2, xar_st_dir_entry_count/1, xar_st_count_real_entries/2, xar_st_all_distinct_p/1, xar_st_base_cmd/4, xar_st_exec/1, xar_st_exec_tmpdir/2, xar_st_exec_env_nocache/2, xar_ends_with_p/2, xar_st_ino_nlink/1, xar_st_run_audit_checks/8, xar_st_run_entry_checks/4, xar_st_run_safety_and_speed/4, xar_run_self_test/4]).

%% Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
% !caps: !exec
% -spec xar_ensure_cache_dir_slow(string()) -> xar_result().
xar_ensure_cache_dir_slow(Dir) ->
    ShCmd = ("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; " ++ "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; " ++ xar_sh_portable_fns() ++ "chk_pfx() { " ++ "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; " ++ "while [ -n \"$p\" ]; do " ++ "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; " ++ "done; return 0; }; " ++ "chk_pfx \"$d\" || exit 2; " ++ "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " ++ "need_purge=0; me=$(id -u) || exit 1; " ++ "if [ -e \"$d\" ]; then " ++ "[ -d \"$d\" ] || exit 3; " ++ "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; " ++ "[ \"$ow\" = \"$me\" ] || exit 4; " ++ "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; " ++ "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " ++ "else " ++ "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " ++ "chk_pfx \"$d\" || exit 2; " ++ "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " ++ "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " ++ "need_purge=1; " ++ "fi; " ++ "chk_pfx \"$d\" || exit 2; " ++ "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " ++ "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " ++ "sent=\"$d/.alien-run-v2-owner\"; " ++ "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; " ++ "if [ \"$need_purge\" = 1 ]; then " ++ "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; " ++ "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; " ++ "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; " ++ "done; set -f; " ++ "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; " ++ "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; " ++ "fi; " ++ "readlink -f -- \"$d\""),
    Ex = sys_exec(xar_safe_sh_argv(ShCmd, ["_", Dir]), ""),
    Rc = al_nth(0, Ex),
    Out = xar_strip_one_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso al_truthy(xar_abs_path_p(Out))) of
        true -> al_cons(true, Out);
        false -> case (Rc =:= 2) of
            true -> al_cons(nil, ("Security error: refusing symlinked cache directory: " ++ case (al_len(Out) > 0) of
    true -> Out;
    false -> Dir
end));
            false -> case (Rc =:= 3) of
                true -> al_cons(nil, ("cache directory path is not a directory: " ++ Dir));
                false -> case (Rc =:= 4) of
                    true -> al_cons(nil, ("Security error: cache directory not owned by current user: " ++ Dir));
                    false -> case (Rc =:= 5) of
                        true -> al_cons(nil, ("Security error: failed to enforce mode 0700 on cache directory: " ++ Dir));
                        false -> case (Rc =:= 6) of
                            true -> al_cons(nil, ("failed to create cache directory: " ++ Dir));
                            false -> al_cons(nil, ("failed to validate cache directory: " ++ Dir))
                        end
                    end
                end
            end
        end
    end.

%% Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
% !caps: (!fs-ro !exec !try)
% -spec xar_cache_sentinel_ok_p(string(), xar_vecres(), any()) -> boolean().
xar_cache_sentinel_ok_p(CanonDir, ProcSt, Mnts) ->
    case (not (al_truthy(al_vec_get_or(ProcSt, 2, nil)) andalso
        al_truthy(xar_posix_dac_mount_p(Mnts, CanonDir)))) of
        true -> nil;
        false ->
            UidStr = al_vec_get_or(ProcSt, 1, ""),
            Sent = xar_path_join(CanonDir, ".alien-run-v2-owner"),
            St1 = sys_lstat(Sent),
            case (not (al_truthy(xar_reg_stat_p(St1)) andalso ((al_nth(2, St1) band 4095) =:= 384))) of
                true -> nil;
                false ->
                    Bs = xar_stat_batch(nil, [CanonDir, Sent]),
                    case (al_null(al_car(Bs)) orelse
                        (not al_truthy(xar_stat_rec_dir_0700_p(al_nth(0, al_cdr(Bs)), UidStr))) orelse
                        (not al_truthy(xar_stat_rec_reg_p(al_nth(1, al_cdr(Bs)), UidStr, 384)))) of
                        true -> nil;
                        false ->
                            Sr = xar_try_mmap_file(Sent),
                            case al_null(al_car(Sr)) of
                                true -> nil;
                                false ->
                                    St2 = sys_lstat(Sent),
                                    ((St1 =:= St2) andalso (xar_trim(al_cdr(Sr)) =:= UidStr))
                            end
                    end
            end
    end.

%% Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
% !caps: (!fs-ro !exec !try)
% -spec xar_ensure_cache_dir(any(), any(), xar_vecres(), any()) -> xar_result().
xar_ensure_cache_dir(Dir, ProcEnv, ProcSt, Mnts) ->
    case ((Dir =:= nil orelse Dir =:= []) orelse
        (al_len(Dir) =:= 0) orelse
        al_truthy(xar_has_bad_ctrl_p(Dir))) of
        true -> al_cons(nil, "invalid cache directory path");
        false ->
            Shit = xar_path_symlink_hit(Dir, ProcEnv),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> al_cons(nil, ("Security error: refusing symlinked cache directory: " ++ Shit));
                false ->
                    Clean = xar_strip_trailing_slashes(Dir, al_len(Dir)),
                    St = sys_lstat(Clean),
                    case (al_truthy(xar_dir_stat_p(St)) andalso
                        ((al_nth(2, St) band 4095) =:= 448) andalso
                        al_truthy(al_vec_get_or(ProcSt, 2, nil))) of
                        true ->
                            Rp = xar_realpath(Clean),
                            case ((not (Rp =:= nil orelse Rp =:= [])) andalso
                                al_truthy(xar_cache_sentinel_ok_p(Rp, ProcSt, Mnts))) of
                                true -> al_cons(true, Rp);
                                false -> xar_ensure_cache_dir_slow(Dir)
                            end;
                        false -> xar_ensure_cache_dir_slow(Dir)
                    end
            end
    end.

%% Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
% !caps: !exec
% -spec xar_default_tmp_cache(any(), xar_vecres()) -> xar_result().
xar_default_tmp_cache(ProcEnv, ProcSt) ->
    case (al_truthy(al_vec_get_or(ProcSt, 0, nil)) andalso (not al_null(al_vec_get_or(ProcSt, 1, nil)))) of
        true ->
            TdRaw = xar_getenv(ProcEnv, "TMPDIR"),
            Td = case ((not (TdRaw =:= nil orelse TdRaw =:= [])) andalso (al_len(TdRaw) > 0)) of
                true -> TdRaw;
                false -> "/tmp"
            end,
            al_cons(true, (Td ++ "/alien-script-cache-" ++ al_vec_get_or(ProcSt, 1, "")));
        false ->
            Ex = sys_exec(
                xar_safe_sh_argv(
                    "IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"",
                    nil
                ),
                ""
            ),
            Out = al_nth(1, Ex),
            case ((al_nth(0, Ex) =:= 0) andalso (al_len(Out) > 0)) of
                true -> al_cons(true, Out);
                false -> al_cons(nil, "failed to determine default temporary cache directory")
            end
    end.

%% Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
% !caps: (!fs-ro !exec !try)
% -spec xar_resolve_cache_dir(any(), any(), any(), xar_vecres(), any()) -> xar_result().
xar_resolve_cache_dir(Explicit, RepoRoot, ProcEnv, ProcSt, Mnts) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true -> xar_ensure_cache_dir(Explicit, ProcEnv, ProcSt, Mnts);
        false ->
            EnvC = xar_getenv(ProcEnv, "ALIEN_SCRIPT_CACHE"),
            case ((not (EnvC =:= nil orelse EnvC =:= [])) andalso (al_len(EnvC) > 0)) of
                true -> xar_ensure_cache_dir(EnvC, ProcEnv, ProcSt, Mnts);
                false -> case (not (RepoRoot =:= nil orelse RepoRoot =:= [])) of
                    true -> RepoC = xar_path_join(xar_path_join(RepoRoot, ".build_cache"), "scripts"),
                    R = xar_ensure_cache_dir(RepoC, ProcEnv, ProcSt, Mnts),
                    case al_truthy(al_car(R)) of
                        true -> R;
                        false -> case al_truthy(xar_str_contains_p(al_cdr(R), "Security error")) of
                            true -> R;
                            false -> xar_let_ok(
                                (tmp_c(xar_default_tmp_cache(ProcEnv, ProcSt)))(),
                                xar_ensure_cache_dir('tmp-c', ProcEnv, ProcSt, Mnts)
                            )
                        end
                    end;
                    false -> xar_let_ok(
                        (tmp_c(xar_default_tmp_cache(ProcEnv, ProcSt)))(),
                        xar_ensure_cache_dir('tmp-c', ProcEnv, ProcSt, Mnts)
                    )
                end
            end
    end.

%% Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
% !caps: !exec
% -spec xar_cache_check_owners_slow(string(), string(), string()) -> boolean().
xar_cache_check_owners_slow(CacheDir, Entry, Sidecar) ->
    ShCmd = ("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; " ++ xar_sh_portable_fns() ++ "me=$(id -u) || exit 1; " ++ "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " ++ "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; " ++ "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0"),
    Ex = sys_exec(xar_safe_sh_argv(ShCmd, ["_", CacheDir, Entry, Sidecar]), ""),
    (al_nth(0, Ex) =:= 0).

%% Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
% !caps: (!fs-ro !exec !try)
% -spec xar_cache_check(string(), string(), xar_vecres(), any()) -> any().
xar_cache_check(CacheDir, Key, ProcSt, Mnts) ->
    Entry = xar_path_join(CacheDir, ("script-" ++ Key)),
    Sidecar = (Entry ++ ".sha256"),
    StDir = sys_lstat(CacheDir),
    StBin = sys_lstat(Entry),
    StSha = sys_lstat(Sidecar),
    case (not (al_truthy(xar_dir_stat_p(StDir)) andalso
        ((al_nth(2, StDir) band 4095) =:= 448) andalso
        al_truthy(xar_reg_stat_p(StBin)) andalso
        ((al_nth(2, StBin) band 4095) =:= 448) andalso
        al_truthy(xar_reg_stat_p(StSha)) andalso
        ((al_nth(2, StSha) band 4095) =:= 384))) of
        true -> nil;
        false ->
            OwnOk = case (al_truthy(al_vec_get_or(ProcSt, 2, nil)) andalso
                al_truthy(xar_posix_dac_mount_p(Mnts, CacheDir))) of
                true ->
                    UidStr = al_vec_get_or(ProcSt, 1, ""),
                    Bs = xar_stat_batch(nil, [CacheDir, Entry, Sidecar]),
                    case al_truthy(al_car(Bs)) of
                        true ->
                            case al_truthy(xar_stat_rec_dir_0700_p(al_nth(0, al_cdr(Bs)), UidStr)) of
                                true ->
                                    case al_truthy(xar_stat_rec_reg_p(al_nth(1, al_cdr(Bs)), UidStr, 448)) of
                                        true ->
                                            xar_stat_rec_reg_p(al_nth(2, al_cdr(Bs)), UidStr, 384);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> xar_cache_check_owners_slow(CacheDir, Entry, Sidecar)
            end,
            case (not al_truthy(OwnOk)) of
                true -> nil;
                false ->
                    Sr = xar_try_mmap_file(Sidecar),
                    case (al_null(al_car(Sr)) orelse (not (StSha =:= sys_lstat(Sidecar)))) of
                        true -> nil;
                        false ->
                            Want = xar_trim(al_cdr(Sr)),
                            case (not al_truthy(xar_hex64_p(Want))) of
                                true -> nil;
                                false ->
                                    Br = xar_try_mmap_file(Entry),
                                    case (al_null(al_car(Br)) orelse (not (StBin =:= sys_lstat(Entry)))) of
                                        true -> nil;
                                        false -> case (Want =:= xar_sha256_hex(al_cdr(Br))) of
                                            true -> al_cons(true, Entry);
                                            false -> nil
                                        end
                                    end
                            end
                    end
            end
    end.

%% Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
% -spec xar_build_alien_cmd(string(), string(), any(), xar_opts(), string(), string()) -> xar_strlist().
xar_build_alien_cmd(Cli, Compiler, LibDir, Opts, ScriptPath, OutBin) ->
    P0 = [Cli, "--compiler", Compiler],
    P1 = case (not (LibDir =:= nil orelse LibDir =:= [])) of
        true -> (P0 ++ ["--lib-dir", LibDir]);
        false -> P0
    end,
    P2 = case al_truthy(al_map_get_or(Opts, "o2", nil)) of
        true -> (P1 ++ ["-O2"]);
        false -> P1
    end,
    P3 = case al_truthy(al_map_get_or(Opts, "no-typecheck", nil)) of
        true -> (P2 ++ ["--no-typecheck"]);
        false -> case al_truthy(al_map_get_or(Opts, "strict-types", nil)) of
            true -> (P2 ++ ["--strict-types"]);
            false -> P2
        end
    end,
    Caps = al_map_get_or(Opts, "caps", nil),
    P4 = case (not (Caps =:= nil orelse Caps =:= [])) of
        true -> (P3 ++ ["--caps", Caps]);
        false -> P3
    end,
    P5 = case al_truthy(al_map_get_or(Opts, "check-contracts", nil)) of
        true -> (P4 ++ ["--check-contracts"]);
        false -> P4
    end,
    P6 = case al_truthy(al_map_get_or(Opts, "fast", nil)) of
        true -> (P5 ++ ["--fast"]);
        false -> P5
    end,
    P7 = case al_truthy(al_map_get_or(Opts, "shake", nil)) of
        true -> (P6 ++ ["--shake"]);
        false -> P6
    end,
    SafeScript = case (al_truthy(xar_starts_with_dash_p(ScriptPath)) andalso
        (xar_last_slash(ScriptPath, al_wrap((al_len(ScriptPath) - 1))) < 0)) of
        true -> ("./" ++ ScriptPath);
        false -> ScriptPath
    end,
    (P7 ++ ["--file", SafeScript, "--bin", OutBin]).

%% Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
% !caps: !exec
% -spec xar_compile_to_bin(string(), string(), any(), xar_opts(), string(), string()) -> xar_vecres().
xar_compile_to_bin(Cli, Compiler, LibDir, Opts, ScriptPath, OutBin) ->
    Cmd = xar_build_alien_cmd(Cli, Compiler, LibDir, Opts, ScriptPath, OutBin),
    Argv = xar_shell_argv((["exec \"$@\"", "_"] ++ Cmd)),
    Ex = sys_exec(Argv, ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    Err = al_nth(2, Ex),
    case (Rc =:= 0) of
        true -> al_vec([ok, nil]);
        false -> al_vec([err, xar_norm_rc(Rc), Out, Err])
    end.

%% Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
% !caps: (!fs-ro !exec)
% -spec xar_ensure_file_mode(string(), integer(), string()) -> boolean().
xar_ensure_file_mode(Path, WantMode, OctStr) ->
    St = sys_lstat(Path),
    case (not al_truthy(xar_reg_stat_p(St))) of
        true -> nil;
        false -> case ((al_nth(2, St) band 4095) =:= WantMode) of
            true -> true;
            false -> case (not (al_nth(0, sys_exec(["chmod", "--", OctStr, Path], "")) =:= 0)) of
                true -> nil;
                false -> St2 = sys_lstat(Path),
                case al_truthy(xar_reg_stat_p(St2)) of
                    true ->
                        ((al_nth(2, St2) band 4095) =:= WantMode);
                    false -> nil
                end
            end
        end
    end.

%% Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
% !caps: (!fs !exec !try)
% -spec xar_publish_hint_in_stage(string(), string(), any(), string()) -> any().
xar_publish_hint_in_stage(StageDir, CacheDir, HintKey, FullKey) ->
    case ((HintKey =:= nil orelse HintKey =:= []) orelse (al_len(HintKey) =:= 0)) of
        true -> nil;
        false ->
            StagedHint = xar_path_join(StageDir, "script.hint"),
            HintPath = xar_path_join(CacheDir, (".hint-" ++ HintKey)),
            Wh = al_try(fun() -> bytes_write_file((FullKey ++ "\n"), StagedHint, 384) end),
            case ((al_vec_get_or(Wh, 0, err) =:= ok) andalso
                al_truthy(xar_ensure_file_mode(StagedHint, 384, "00600"))) of
                true ->
                    _R = al_try(fun() -> sys_rename(StagedHint, HintPath) end),
                    nil;
                false -> nil
            end
    end.

%% Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
% !caps: (!io !fs !try)
% -spec xar_refresh_hint_best_effort(string(), any(), string()) -> any().
xar_refresh_hint_best_effort(CacheDir, HintKey, FullKey) ->
    case ((HintKey =:= nil orelse HintKey =:= []) orelse (al_len(HintKey) =:= 0)) of
        true -> nil;
        false ->
            HintPath = xar_path_join(CacheDir, (".hint-" ++ HintKey)),
            TmpPath = xar_path_join(CacheDir, (".tmp.hint-" ++ al_str(sys_time_ns()))),
            Wh = al_try(fun() -> bytes_write_file((FullKey ++ "\n"), TmpPath, 384) end),
            case (al_vec_get_or(Wh, 0, err) =:= ok) of
                true ->
                    St = sys_lstat(TmpPath),
                    case (al_truthy(xar_reg_stat_p(St)) andalso ((al_nth(2, St) band 4095) =:= 384)) of
                        true ->
                            Rn = al_try(fun() -> sys_rename(TmpPath, HintPath) end),
                            case ((al_vec_get_or(Rn, 0, err) =:= ok) andalso al_truthy(al_vec_get_or(Rn, 1, nil))) of
                                true -> nil;
                                false ->
                                    _U = al_try(fun() -> sys_unlink(TmpPath) end),
                                    nil
                            end;
                        false ->
                            _U_1 = al_try(fun() -> sys_unlink(TmpPath) end),
                            nil
                    end;
                false -> nil
            end
    end.

%% True when the script and every transitively imported module still hash to key after compilation, proving the
%% compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
% local
% !caps: (!fs-ro !try)
% -spec xar_sources_still_match_p(string(), xar_opts(), string(), string(), any()) -> boolean().
xar_sources_still_match_p(Key, Opts, ToolFp, ScriptPath, LibDir) ->
    Dr = xar_collect_script_deps(ScriptPath, LibDir),
    case al_truthy(al_car(Dr)) of
        true ->
            (xar_compute_cache_key(
    Opts,
    ToolFp,
    al_vec_get_or(al_cdr(Dr), 0, ""),
    al_vec_get_or(al_cdr(Dr), 1, nil)
) =:= Key);
        false -> nil
    end.

%% Push the path of each resolved module file onto acc.
% local
% -spec xar_stamp_mod_paths(list(xar_vecres()), xar_strlist()) -> xar_strlist().
xar_stamp_mod_paths(Mods, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> Acc;
        false -> xar_stamp_mod_paths(al_cdr(Mods), al_cons(al_vec_get_or(al_car(Mods), 1, ""), Acc))
    end.

%% Kernel identity stamps (dev, inode, size, and mtime and ctime in ns) of every file a compile reads, the script and
%% each transitively resolved module, or nil when the sources or their metadata cannot be read. Any write updates
%% ctime, which no user call can set back (a rename-over save also changes the inode), so equal stamps before and
%% after a compile prove no source changed in between, even an edit undone before the content re-hash (an A-B-A edit
%% that a content check alone would miss): such a compile is retried on the new sources. Directories are not stamped:
%% unrelated files coming and going in a busy script directory such as /tmp must not force recompiles.
% local
% !caps: (!fs-ro !exec !try)
% -spec xar_source_stamps(string(), any()) -> any().
xar_source_stamps(ScriptPath, LibDir) ->
    Dr = xar_collect_script_deps(ScriptPath, LibDir),
    case (not al_truthy(al_car(Dr))) of
        true -> nil;
        false ->
            Sr = xar_stat_batch(true, xar_stamp_mod_paths(al_vec_get_or(al_cdr(Dr), 1, nil), [ScriptPath])),
            case al_truthy(al_car(Sr)) of
                true -> xar_stamp_fps(al_cdr(Sr), nil);
                false -> nil
            end
    end.

%% The fingerprint field of each stat record, in order.
% local
% -spec xar_stamp_fps(any(), xar_strlist()) -> xar_strlist().
xar_stamp_fps(Recs, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_stamp_fps(al_cdr(Recs), al_cons(al_at(al_car(Recs), 3), Acc))
    end.

%% Create directory `dir` below a private staging directory unless it already exists; true when it is a directory.
% local
% !caps: (!fs !try)
% -spec xar_snap_mkdir(string()) -> boolean().
xar_snap_mkdir(Dir) ->
    case xar_dir_stat_p(xar_try_lstat(Dir)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                _R = al_try(fun() -> sys_mkdir(Dir) end),
                xar_dir_stat_p(xar_try_lstat(Dir))
            end
    end.

%% Write the source bytes `txt` to the new mode-0600 file `path`; true on success.
% local
% !caps: (!fs !try)
% -spec xar_snap_write(string(), string()) -> boolean().
xar_snap_write(Path, Txt) ->
    (al_vec_get_or(al_try(fun() -> bytes_write_file(Txt, Path, 384) end), 0, err) =:= ok).

%% Snapshot path of the module with name segments `segs` below `dir` (`a.b.c` -> dir/a/b/c.aln), creating its
%% directories; nil when one cannot be created.
% local
% !caps: (!fs !try)
% -spec xar_snap_mod_path(string(), xar_strlist()) -> any().
xar_snap_mod_path(Dir, Segs) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Segs)) of
            true -> xar_path_join(Dir, (al_car(Segs) ++ ".aln"));
            false -> Sub = xar_path_join(Dir, al_car(Segs)),
            case al_truthy(xar_snap_mkdir(Sub)) of
                true -> xar_snap_mod_path(Sub, al_cdr(Segs));
                false -> nil
            end
        end
    end.

%% Write each resolved module's bytes at its module path below `root`; nil, or the error.
% local
% !caps: (!fs !try)
% -spec xar_snap_write_mods(string(), list(xar_vecres())) -> any().
xar_snap_write_mods(Root, Mods) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> nil;
        false ->
            Name = al_vec_get_or(al_car(Mods), 0, ""),
            Path = xar_snap_mod_path(Root, xar_split_mod_segs(Name)),
            case (Path =:= nil orelse Path =:= []) of
                true -> ("cannot stage module " ++ Name);
                false -> case (not al_truthy(xar_snap_write(Path, al_vec_get_or(al_car(Mods), 2, "")))) of
                    true -> ("cannot stage module file " ++ Path);
                    false -> xar_snap_write_mods(Root, al_cdr(Mods))
                end
            end
    end.

%% Write the compile snapshot into stage-dir/src: the script bytes `src` as `0-entry.aln` (a name no module path
%% segment can take) and each resolved module (`mods`) at its module path, the exact bytes the cache key hashes. The
%% compiler then resolves every import inside this private directory first, so no symlink retarget, module created in
%% the script's directory (shadowing a --lib-dir module) or edit of a user file can change what it compiles. Returns
%% (t . entry-path) or (nil . error).
% local
% !caps: (!fs !try)
% -spec xar_write_snapshot(string(), string(), list(xar_vecres())) -> xar_result().
xar_write_snapshot(StageDir, Src, Mods) ->
    Root = xar_path_join(StageDir, "src"),
    case (not al_truthy(xar_snap_mkdir(Root))) of
        true -> al_cons(nil, ("cannot create compile snapshot directory " ++ Root));
        false ->
            Err = xar_snap_write_mods(Root, Mods),
            Entry = xar_path_join(Root, "0-entry.aln"),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> al_cons(nil, Err);
                false -> case (not al_truthy(xar_snap_write(Entry, Src))) of
                    true -> al_cons(nil, ("cannot stage script file " ++ Entry));
                    false -> al_cons(true, Entry)
                end
            end
    end.

%% True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
% local
% -spec xar_stale_temp_name_p(string()) -> boolean().
xar_stale_temp_name_p(Name) ->
    case (al_len(Name) > 5) of
        true ->
            case al_truthy(string_eq_at(Name, 0, ".tmp.")) of
                true ->
                    case string_eq_at(Name, 5, "stage.") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case string_eq_at(Name, 5, "hint-") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    string_eq_at(Name, 5, "owner.")
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
% local
% !caps: (!fs !exec !try)
% -spec xar_sweep_stale_loop(string(), xar_strlist(), integer()) -> any().
xar_sweep_stale_loop(CacheDir, Names, NowSec) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Nm = al_car(Names),
            case (not al_truthy(xar_stale_temp_name_p(Nm))) of
                true -> xar_sweep_stale_loop(CacheDir, al_cdr(Names), NowSec);
                false ->
                    P = xar_path_join(CacheDir, Nm),
                    St = xar_try_lstat(P),
                    case ((St =:= nil orelse St =:= []) orelse (not ((al_nth(1, St) + 86400) < NowSec))) of
                        true -> xar_sweep_stale_loop(CacheDir, al_cdr(Names), NowSec);
                        false -> case al_truthy(xar_dir_stat_p(St)) of
                            true -> xar_rm_temp_dir(P),
                            xar_sweep_stale_loop(CacheDir, al_cdr(Names), NowSec);
                            false -> _U = al_try(fun() -> sys_unlink(P) end),
                            xar_sweep_stale_loop(CacheDir, al_cdr(Names), NowSec)
                        end
                    end
            end
    end.

%% Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
% local
% !caps: (!fs !exec !try)
% -spec xar_sweep_stale_temps(string(), string()) -> any().
xar_sweep_stale_temps(CacheDir, StageDir) ->
    St = xar_try_lstat(StageDir),
    R = al_try(fun() -> sys_readdir(CacheDir) end),
    case (al_truthy(xar_dir_stat_p(St)) andalso (al_vec_get_or(R, 0, err) =:= ok)) of
        true -> xar_sweep_stale_loop(CacheDir, al_vec_get_or(R, 1, nil), al_nth(1, St));
        false -> nil
    end.

%% Compile a snapshot of exactly the script and module bytes `key` hashes (`src`, `mods`, see xar-write-snapshot) into a
%% private staging directory inside cache-dir and atomically publish sidecar, binary, and optional hint, so the binary
%% cached under `key` is always built from the sources `key` names. Returns #(changed) without publishing when a user
%% source changed while compiling (its content no longer hashes to key, or its stamps moved or could not be read, see
%% xar-source-stamps), so the caller re-hashes and compiles the new sources.
% !caps: (!fs !exec !try)
% -spec xar_cache_compile_store(string(), string(), any(), string(), string(), any(), xar_opts(), string(), string(), string(), list(xar_vecres())) -> xar_vecres().
xar_cache_compile_store(CacheDir, Key, HintKey, Cli, Compiler, LibDir, Opts, ScriptPath, ToolFp, Src, Mods) ->
    xar_let_ok_with(
        e(al_vec(['sys-err', e])),
        (stage_dir(xar_mktemp_dir_in(CacheDir, ".tmp.stage")))(),
        begin
            _Sw = xar_sweep_stale_temps(CacheDir, 'stage-dir'),
            StagedBin = xar_path_join('stage-dir', "script"),
            StagedSha = xar_path_join('stage-dir', "script.sha256"),
            Entry = xar_path_join(CacheDir, ("script-" ++ Key)),
            Sidecar = (Entry ++ ".sha256"),
            Stamps = xar_source_stamps(ScriptPath, LibDir),
            Snap = xar_write_snapshot('stage-dir', Src, Mods),
            Cres = case al_truthy(al_car(Snap)) of
                true -> xar_compile_to_bin(Cli, Compiler, LibDir, Opts, al_cdr(Snap), StagedBin);
                false -> al_vec(['sys-err', al_cdr(Snap)])
            end,
            case (not (al_vec_get_or(Cres, 0, err) =:= ok)) of
                true -> xar_rm_temp_dir('stage-dir'),
                Cres;
                false -> case (not ((not (Stamps =:= nil orelse Stamps =:= [])) andalso
                    al_truthy(xar_sources_still_match_p(Key, Opts, ToolFp, ScriptPath, LibDir)) andalso
                    (xar_source_stamps(ScriptPath, LibDir) =:= Stamps))) of
                    true -> xar_rm_temp_dir('stage-dir'),
                    al_vec([changed, nil]);
                    false -> xar_cache_publish_staged('stage-dir', StagedBin, StagedSha, Entry, Sidecar, CacheDir, HintKey, Key)
                end
            end
        end
    ).

%% Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
% local
% !caps: (!fs !exec !try)
% -spec xar_cache_publish_staged(string(), string(), string(), string(), string(), string(), any(), string()) -> xar_vecres().
xar_cache_publish_staged(StageDir, StagedBin, StagedSha, Entry, Sidecar, CacheDir, HintKey, Key) ->
    case (not al_truthy(xar_regular_file_p(StagedBin))) of
        true -> xar_rm_temp_dir(StageDir),
        al_vec(['sys-err', "compiler succeeded but produced no binary"]);
        false -> case (not al_truthy(xar_ensure_file_mode(StagedBin, 448, "0700"))) of
            true -> xar_rm_temp_dir(StageDir),
            al_vec(['sys-err', "failed to chmod 0700 staged script binary"]);
            false -> Br = xar_try_mmap_file(StagedBin),
            case al_null(al_car(Br)) of
                true ->
                    xar_rm_temp_dir(StageDir),
                    al_vec(['sys-err', al_cdr(Br)]);
                false ->
                    Bsha = xar_sha256_hex(al_cdr(Br)),
                    Wr = al_try(fun() -> bytes_write_file((Bsha ++ "\n"), StagedSha, 384) end),
                    case (not (al_vec_get_or(Wr, 0, err) =:= ok)) of
                        true -> xar_rm_temp_dir(StageDir),
                        al_vec(['sys-err', "failed to write cache sha256 sidecar"]);
                        false -> case (not al_truthy(xar_ensure_file_mode(StagedSha, 384, "0600"))) of
                            true -> xar_rm_temp_dir(StageDir),
                            al_vec(['sys-err', "failed to chmod 0600 cache sha256 sidecar"]);
                            false -> case (not al_truthy(sys_rename(StagedSha, Sidecar))) of
                                true -> xar_rm_temp_dir(StageDir),
                                al_vec(['sys-err', "failed to publish cache sha256 sidecar"]);
                                false -> case (not al_truthy(sys_rename(StagedBin, Entry))) of
                                    true -> xar_rm_temp_dir(StageDir),
                                    al_vec(['sys-err', "failed to publish cached script binary"]);
                                    false -> xar_publish_hint_in_stage(StageDir, CacheDir, HintKey, Key),
                                    xar_rm_temp_dir(StageDir),
                                    al_vec([ok, Entry])
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Shield an executable path containing '=' from env's NAME=VALUE argument parser.
% local
% !caps: (!fs-ro !try)
% -spec xar_equals_safe_argv(string(), xar_strlist()) -> xar_strlist().
xar_equals_safe_argv(Exe, Args) ->
    NiceBin = case (al_truthy(xar_regular_file_p("/usr/bin/nice")) andalso
        al_truthy(xar_executable_p("/usr/bin/nice"))) of
        true -> "/usr/bin/nice";
        false -> case (al_truthy(xar_regular_file_p("/bin/nice")) andalso al_truthy(xar_executable_p("/bin/nice"))) of
            true -> "/bin/nice";
            false -> nil
        end
    end,
    case al_truthy(NiceBin) of
        true -> [NiceBin | ["-n" | ["0" | ["--" | al_cons(Exe, Args)]]]];
        false -> ["/bin/sh" | ["-c" | ["exec -- \"$@\"" | ["_" | al_cons(Exe, Args)]]]]
    end.

%% Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
% !caps: (!fs-ro !try)
% -spec xar_build_exec_argv(string(), string(), xar_strlist()) -> xar_strlist().
xar_build_exec_argv(BinPath, ScriptPath, ScriptArgs) ->
    AbsScript = xar_realpath(ScriptPath),
    HaveScript = ((not (AbsScript =:= nil orelse AbsScript =:= [])) andalso
        (not al_truthy(xar_has_bad_ctrl_p(AbsScript)))),
    SafeBin = case al_truthy(xar_abs_path_p(BinPath)) of
        true -> BinPath;
        false -> ("./" ++ BinPath)
    end,
    EnvBin = case al_truthy(xar_regular_file_p("/usr/bin/env")) of
        true -> "/usr/bin/env";
        false -> case al_truthy(xar_regular_file_p("/bin/env")) of
            true -> "/bin/env";
            false -> nil
        end
    end,
    EnvCmd = case (al_truthy(EnvBin) andalso (string_find(SafeBin, "=", 0) >= 0)) of
        true -> xar_equals_safe_argv(SafeBin, ScriptArgs);
        false -> al_cons(SafeBin, ScriptArgs)
    end,
    case (al_truthy(HaveScript) andalso al_truthy(EnvBin)) of
        true -> [EnvBin | ["--" | al_cons(("ALIEN_SCRIPT_PATH=" ++ AbsScript), EnvCmd)]];
        false -> case al_truthy(HaveScript) of
            true -> ["/bin/sh" | ["-c" | ["ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"" | ["_" | [AbsScript | al_cons(SafeBin, ScriptArgs)]]]]];
            false -> case al_truthy(EnvBin) of
                true -> [EnvBin | ["-u" | ["ALIEN_SCRIPT_PATH" | al_cons("--", EnvCmd)]]];
                false -> ["/bin/sh" | ["-c" | ["unset ALIEN_SCRIPT_PATH; exec -- \"$@\"" | ["_" | al_cons(SafeBin, ScriptArgs)]]]]
            end
        end
    end.

%% Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
% !caps: (!io !fs-ro !exec !try)
% -spec xar_run_compiled(string(), string(), xar_strlist()) -> integer().
xar_run_compiled(BinPath, ScriptPath, ScriptArgs) ->
    Cmd = xar_build_exec_argv(BinPath, ScriptPath, ScriptArgs),
    Ex = sys_exec(Cmd, ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    Err = al_nth(2, Ex),
    xar_forward_io(Out, Err),
    xar_norm_rc(Rc).

%% Emit compiler diagnostics on failed script compilation and return its normalized exit code.
% !caps: (!io !fs-ro !exec !try)
% -spec xar_report_compile_fail(xar_vecres()) -> integer().
xar_report_compile_fail(Cres) ->
    Rc = al_vec_get_or(Cres, 1, 1),
    Out = al_vec_get_or(Cres, 2, ""),
    Err = al_vec_get_or(Cres, 3, ""),
    xar_forward_io(Out, Err),
    case (Rc =:= 0) of
        true -> 1;
        false -> Rc
    end.

%% Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
%% fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
% local
% !caps: (!fs-ro !try)
% -spec xar_no_cache_entry_diagnostic(string(), any()) -> any().
xar_no_cache_entry_diagnostic(ScriptPath, LibDir) ->
    Dr = xar_collect_script_deps(ScriptPath, LibDir),
    case al_truthy(al_car(Dr)) of
        true ->
            xar_entry_diagnostic(
                ScriptPath,
                al_vec_get_or(al_cdr(Dr), 0, ""),
                al_vec_get_or(al_cdr(Dr), 1, nil),
                true
            );
        false ->
            Sr = xar_try_read_file(ScriptPath),
            case al_truthy(al_car(Sr)) of
                true -> xar_entry_diagnostic(ScriptPath, al_cdr(Sr), nil, nil);
                false -> nil
            end
    end.

%% Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
% !caps: (!io !fs !exec !try)
% -spec xar_run_no_cache(xar_opts(), string(), string(), any()) -> integer().
xar_run_no_cache(Opts, Cli, Compiler, LibDir) ->
    ScriptPath = al_map_get_or(Opts, "script", ""),
    ScriptArgs = al_map_get_or(Opts, "script-args", nil),
    Diag = xar_no_cache_entry_diagnostic(ScriptPath, LibDir),
    case (not (Diag =:= nil orelse Diag =:= [])) of
        true -> xar_err(Diag, 1);
        false ->
            xar_let_ok_with(
                e(xar_err(e, 1)),
                (tmp_dir(xar_mktemp_dir("alien-run")))(),
                begin
                    TmpBin = xar_path_join('tmp-dir', "script"),
                    Cres = xar_compile_to_bin(Cli, Compiler, LibDir, Opts, ScriptPath, TmpBin),
                    case (not (al_vec_get_or(Cres, 0, err) =:= ok)) of
                        true ->
                            xar_rm_temp_dir('tmp-dir'),
                            xar_report_compile_fail(Cres);
                        false ->
                            Rc = xar_run_compiled(TmpBin, ScriptPath, ScriptArgs),
                            xar_rm_temp_dir('tmp-dir'),
                            Rc
                    end
                end
            )
    end.

%% Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
% !caps: !exec
% -spec xar_pick_fast_cache_dir(any(), any(), any(), xar_vecres()) -> any().
xar_pick_fast_cache_dir(Explicit, RepoRoot, ProcEnv, ProcSt) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true -> Explicit;
        false -> EnvC = xar_getenv(ProcEnv, "ALIEN_SCRIPT_CACHE"),
        case ((not (EnvC =:= nil orelse EnvC =:= [])) andalso (al_len(EnvC) > 0)) of
            true -> EnvC;
            false -> case (not (RepoRoot =:= nil orelse RepoRoot =:= [])) of
                true -> xar_path_join(xar_path_join(RepoRoot, ".build_cache"), "scripts");
                false -> case (al_truthy(al_vec_get_or(ProcSt, 0, nil)) andalso (not al_null(al_vec_get_or(ProcSt, 1, nil)))) of
                    true -> TdRaw = xar_getenv(ProcEnv, "TMPDIR"),
                    Td = case ((not (TdRaw =:= nil orelse TdRaw =:= [])) andalso (al_len(TdRaw) > 0)) of
                        true -> TdRaw;
                        false -> "/tmp"
                    end,
                    (Td ++ "/alien-script-cache-" ++ al_vec_get_or(ProcSt, 1, ""));
                    false -> nil
                end
            end
        end
    end.

%% Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
% !caps: (!fs-ro !try)
% -spec xar_make_hint_key(xar_opts(), string(), string(), string(), list(xar_vecres())) -> any().
xar_make_hint_key(Opts, Compiler, Cli, Src, Mods) ->
    Rp1 = xar_realpath(Compiler),
    Rp2 = xar_realpath(Cli),
    case ((Rp1 =:= nil orelse Rp1 =:= []) orelse (Rp2 =:= nil orelse Rp2 =:= [])) of
        true -> nil;
        false ->
            St1 = sys_lstat(Rp1),
            St2 = sys_lstat(Rp2),
            case (al_truthy(xar_reg_stat_p(St1)) andalso al_truthy(xar_reg_stat_p(St2))) of
                true -> xar_compute_hint_key(Opts, Rp1, St1, Rp2, St2, Src, Mods);
                false -> nil
            end
    end.

%% Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
% !caps: (!fs-ro !try)
% -spec xar_read_valid_hint_key(string(), string()) -> any().
xar_read_valid_hint_key(CanonDir, Hkey) ->
    Hpath = xar_path_join(CanonDir, (".hint-" ++ Hkey)),
    StH = sys_lstat(Hpath),
    case (not (al_truthy(xar_reg_stat_p(StH)) andalso
        ((al_nth(2, StH) band 4095) =:= 384) andalso
        (al_nth(0, StH) =< 128))) of
        true -> nil;
        false ->
            Hr = xar_try_mmap_file(Hpath),
            case al_null(al_car(Hr)) of
                true -> nil;
                false ->
                    CandKey = xar_trim(al_cdr(Hr)),
                    case al_truthy(xar_hex64_p(CandKey)) of
                        true -> CandKey;
                        false -> nil
                    end
            end
    end.

%% Return `(cons canon-path lstat-tuple)` avoiding redundant ancestor `xar-realpath` walks when `p` is already clean & non-symlink.
% local
% !caps: (!fs-ro !try)
% -spec xar_fast_canon_reg(string()) -> any().
xar_fast_canon_reg(P) ->
    St0 = case al_truthy(xar_abs_clean_p(P)) of
        true -> sys_lstat(P);
        false -> nil
    end,
    case al_truthy(xar_reg_stat_p(St0)) of
        true -> al_cons(P, St0);
        false ->
            Rp = xar_realpath(P),
            case (Rp =:= nil orelse Rp =:= []) of
                true -> nil;
                false ->
                    St = sys_lstat(Rp),
                    case al_truthy(xar_reg_stat_p(St)) of
                        true -> al_cons(Rp, St);
                        false -> nil
                    end
            end
    end.

%% Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
% !caps: (!fs-ro !exec !try)
% -spec xar_verify_fast_warm_entry(string(), any(), string(), any(), string(), any(), string(), any(), string(), xar_opts(), string(), string()) -> xar_tagresult().
xar_verify_fast_warm_entry(CanonDir, StDir0, Sent, StSent, RpComp, StC1, RpCli, StC2, CandKey, Opts, BodySha, UidStr) ->
    Entry = xar_path_join(CanonDir, ("script-" ++ CandKey)),
    Sidecar = (Entry ++ ".sha256"),
    StBin = sys_lstat(Entry),
    StSha = sys_lstat(Sidecar),
    case (not (al_truthy(xar_reg_stat_p(StBin)) andalso
        ((al_nth(2, StBin) band 4095) =:= 448) andalso
        al_truthy(xar_reg_stat_p(StSha)) andalso
        ((al_nth(2, StSha) band 4095) =:= 384))) of
        true -> [miss];
        false ->
            Bs = xar_stat_batch(nil, [CanonDir, Sent, RpComp, RpCli, Entry, Sidecar]),
            case al_null(al_car(Bs)) of
                true -> [miss];
                false ->
                    Recs = al_cdr(Bs),
                    RDir = al_nth(0, Recs),
                    RSent = al_nth(1, Recs),
                    RComp = al_nth(2, Recs),
                    RCli = al_nth(3, Recs),
                    RBin = al_nth(4, Recs),
                    RSha = al_nth(5, Recs),
                    case (not (al_truthy(xar_stat_rec_dir_0700_p(RDir, UidStr)) andalso
                        al_truthy(xar_stat_rec_reg_p(RSent, UidStr, 384)) andalso
                        al_truthy(xar_stat_rec_any_reg_p(RComp)) andalso
                        al_truthy(xar_stat_rec_any_reg_p(RCli)) andalso
                        al_truthy(xar_stat_rec_reg_p(RBin, UidStr, 448)) andalso
                        al_truthy(xar_stat_rec_reg_p(RSha, UidStr, 384)))) of
                        true -> [miss];
                        false ->
                            ToolFp = (RpComp ++ ":" ++ al_at(RComp, 3) ++ "\n" ++ RpCli ++ ":" ++ al_at(RCli, 3)),
                            RealKey = xar_compute_cache_key_sha(Opts, ToolFp, BodySha),
                            case (not (RealKey =:= CandKey)) of
                                true -> [miss];
                                false ->
                                    SentR = xar_try_mmap_file(Sent),
                                    Sr = xar_try_mmap_file(Sidecar),
                                    Br = xar_try_mmap_file(Entry),
                                    case (al_truthy(al_car(SentR)) andalso
                                        (StSent =:= sys_lstat(Sent)) andalso
                                        (xar_trim(al_cdr(SentR)) =:= UidStr) andalso
                                        al_truthy(al_car(Sr)) andalso
                                        (StSha =:= sys_lstat(Sidecar)) andalso
                                        al_truthy(xar_hex64_p(xar_trim(al_cdr(Sr)))) andalso
                                        al_truthy(al_car(Br)) andalso
                                        (StBin =:= sys_lstat(Entry)) andalso
                                        (StC1 =:= sys_lstat(RpComp)) andalso
                                        (StC2 =:= sys_lstat(RpCli)) andalso
                                        (StDir0 =:= sys_lstat(CanonDir)) andalso
                                        (xar_trim(al_cdr(Sr)) =:= xar_sha256_hex(al_cdr(Br)))) of
                                        true -> al_cons(hit, Entry);
                                        false -> [miss]
                                    end
                            end
                    end
            end
    end.

%% Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
%% Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
% !caps: (!fs-ro !exec !try)
% -spec xar_try_fast_warm_hit(any(), xar_opts(), string(), string(), string(), list(xar_vecres()), any(), xar_vecres(), any()) -> xar_tagresult().
xar_try_fast_warm_hit(RawDir, Opts, Compiler, Cli, Src, Mods, ProcEnv, ProcSt, Mnts) ->
    case ((RawDir =:= nil orelse RawDir =:= []) orelse
        (al_len(RawDir) =:= 0) orelse
        al_truthy(xar_has_bad_ctrl_p(RawDir))) of
        true -> [miss];
        false ->
            Shit = xar_path_symlink_hit(RawDir, ProcEnv),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> al_cons(sec, ("Security error: refusing symlinked cache directory: " ++ Shit));
                false -> case (not al_truthy(al_vec_get_or(ProcSt, 2, nil))) of
                    true -> [miss];
                    false -> UidStr = al_vec_get_or(ProcSt, 1, ""),
                    Clean = xar_strip_trailing_slashes(RawDir, al_len(RawDir)),
                    StDir0 = sys_lstat(Clean),
                    case (not (al_truthy(xar_dir_stat_p(StDir0)) andalso ((al_nth(2, StDir0) band 4095) =:= 448))) of
                        true -> [miss];
                        false ->
                            CanonDir = case al_truthy(xar_abs_clean_p(Clean)) of
                                true -> Clean;
                                false -> xar_realpath(Clean)
                            end,
                            case ((CanonDir =:= nil orelse CanonDir =:= []) orelse
                                (not al_truthy(xar_posix_dac_mount_p(Mnts, CanonDir)))) of
                                true -> [miss];
                                false ->
                                    Sent = xar_path_join(CanonDir, ".alien-run-v2-owner"),
                                    StSent = sys_lstat(Sent),
                                    C1 = case (al_truthy(xar_reg_stat_p(StSent)) andalso ((al_nth(2, StSent) band 4095) =:= 384)) of
                                        true -> xar_fast_canon_reg(Compiler);
                                        false -> nil
                                    end,
                                    C2 = case (not (C1 =:= nil orelse C1 =:= [])) of
                                        true -> xar_fast_canon_reg(Cli);
                                        false -> nil
                                    end,
                                    case (C2 =:= nil orelse C2 =:= []) of
                                        true -> [miss];
                                        false ->
                                            RpComp = al_car(C1),
                                            StC1 = al_cdr(C1),
                                            RpCli = al_car(C2),
                                            StC2 = al_cdr(C2),
                                            BodySha = xar_build_key_body_sha(Src, Mods),
                                            Hkey = xar_compute_hint_key_sha(Opts, RpComp, StC1, RpCli, StC2, BodySha),
                                            CandKey = xar_read_valid_hint_key(CanonDir, Hkey),
                                            case (CandKey =:= nil orelse CandKey =:= []) of
                                                true -> [miss];
                                                false ->
                                                    xar_verify_fast_warm_entry(
                                                        CanonDir,
                                                        StDir0,
                                                        Sent,
                                                        StSent,
                                                        RpComp,
                                                        StC1,
                                                        RpCli,
                                                        StC2,
                                                        CandKey,
                                                        Opts,
                                                        BodySha,
                                                        UidStr
                                                    )
                                            end
                                    end
                            end
                    end
                end
            end
    end.

%% Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
% !caps: (!io !fs !exec !try)
% -spec xar_run_cached(xar_opts(), string(), string(), any(), any(), any(), xar_vecres(), any()) -> integer().
xar_run_cached(Opts, Cli, Compiler, LibDir, RepoRoot, ProcEnv, ProcSt, Mnts) ->
    xar_run_cached_try(Opts, Cli, Compiler, LibDir, RepoRoot, ProcEnv, ProcSt, Mnts, 1).

%% One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_run_cached_try(xar_opts(), string(), string(), any(), any(), any(), xar_vecres(), any(), integer()) -> integer().
xar_run_cached_try(Opts, Cli, Compiler, LibDir, RepoRoot, ProcEnv, ProcSt, Mnts, Attempt) ->
    ScriptPath = al_map_get_or(Opts, "script", ""),
    ScriptArgs = al_map_get_or(Opts, "script-args", nil),
    BuildOnly = al_map_get_or(Opts, "build-only", nil),
    xar_let_ok_with(
        e(xar_err(e, 1)),
        (deps(xar_collect_script_deps(ScriptPath, LibDir)))(),
        begin
            Src = al_vec_get_or(deps, 0, ""),
            Mods = al_vec_get_or(deps, 1, nil),
            RawCdir = xar_pick_fast_cache_dir(al_map_get_or(Opts, "cache-dir", nil), RepoRoot, ProcEnv, ProcSt),
            Fast = xar_try_fast_warm_hit(RawCdir, Opts, Compiler, Cli, Src, Mods, ProcEnv, ProcSt, Mnts),
            case (al_car(Fast) =:= sec) of
                true -> xar_err(al_cdr(Fast), 1);
                false -> case (al_car(Fast) =:= hit) of
                    true -> BinPath = al_cdr(Fast),
                    case al_truthy(BuildOnly) of
                        true ->
                            print(BinPath),
                            0;
                        false -> xar_run_compiled(BinPath, ScriptPath, ScriptArgs)
                    end;
                    false -> xar_let_ok_with(
                        e(xar_err(e, 1)),
                        (cache_dir(xar_resolve_cache_dir(al_map_get_or(Opts, "cache-dir", nil), RepoRoot, ProcEnv, ProcSt, Mnts)))(tool_fp(xar_stat_fingerprint(Compiler, Cli))),
                        begin
                            Key = xar_compute_cache_key(Opts, 'tool-fp', Src, Mods),
                            Hkey = xar_make_hint_key(Opts, Compiler, Cli, Src, Mods),
                            Hit = xar_cache_check('cache-dir', Key, ProcSt, Mnts),
                            case (not (Hit =:= nil orelse Hit =:= [])) of
                                true ->
                                    BinPath_1 = al_cdr(Hit),
                                    xar_refresh_hint_best_effort('cache-dir', Hkey, Key),
                                    case al_truthy(BuildOnly) of
                                        true ->
                                            print(BinPath_1),
                                            0;
                                        false -> xar_run_compiled(BinPath_1, ScriptPath, ScriptArgs)
                                    end;
                                false ->
                                    Diag = xar_entry_diagnostic(ScriptPath, Src, Mods, true),
                                    case (not (Diag =:= nil orelse Diag =:= [])) of
                                        true -> xar_err(Diag, 1);
                                        false ->
                                            Sres = xar_cache_compile_store(
                                                'cache-dir',
                                                Key,
                                                Hkey,
                                                Cli,
                                                Compiler,
                                                LibDir,
                                                Opts,
                                                ScriptPath,
                                                'tool-fp',
                                                Src,
                                                Mods
                                            ),
                                            case (al_vec_get_or(Sres, 0, 'sys-err') =:= ok) of
                                                true -> BinPath_2 = al_vec_get_or(Sres, 1, ""),
                                                case al_truthy(BuildOnly) of
                                                    true ->
                                                        print(BinPath_2),
                                                        0;
                                                    false -> xar_run_compiled(BinPath_2, ScriptPath, ScriptArgs)
                                                end;
                                                false -> case (al_vec_get_or(Sres, 0, 'sys-err') =:= err) of
                                                    true -> xar_report_compile_fail(Sres);
                                                    false -> case ((al_vec_get_or(Sres, 0, 'sys-err') =:= changed) andalso (Attempt < 3)) of
                                                        true -> xar_run_cached_try(
                                                            Opts,
                                                            Cli,
                                                            Compiler,
                                                            LibDir,
                                                            RepoRoot,
                                                            ProcEnv,
                                                            ProcSt,
                                                            Mnts,
                                                            al_wrap((Attempt + 1))
                                                        );
                                                        false -> case (al_vec_get_or(Sres, 0, 'sys-err') =:= changed) of
                                                            true -> xar_err(
                                                                ("script or imported module sources kept changing during compilation (" ++ al_str(Attempt) ++ " attempts); refusing to cache a binary that does not match them"),
                                                                1
                                                            );
                                                            false -> xar_err(al_vec_get_or(Sres, 1, "cache compile error"), 1)
                                                        end
                                                    end
                                                end
                                            end
                                    end
                            end
                        end
                    )
                end
            end
        end
    ).

%% Check whether a single capability token is one of the 9 supported static capability names.
xar_caps_name_ok_p(S) ->
    ((S =:= "io") orelse
        (S =:= "fs-ro") orelse
        (S =:= "fs-rw") orelse
        (S =:= "fs") orelse
        (S =:= "net") orelse
        (S =:= "exec") orelse
        (S =:= "actors") orelse
        (S =:= "jit") orelse
        (S =:= "try")).

%% Validate each comma-separated capability token inside a --caps specification.
xar_caps_parts_valid_loop(S, N, Start, I) ->
    case (I >= N) of
        true -> xar_caps_name_ok_p(al_sub(S, Start, N));
        false -> case (al_at(S, I) =:= 44) of
            true -> case al_truthy(xar_caps_name_ok_p(al_sub(S, Start, I))) of
                true ->
                    xar_caps_parts_valid_loop(S, N, al_wrap((I + 1)), al_wrap((I + 1)));
                false -> nil
            end;
            false -> xar_caps_parts_valid_loop(S, N, Start, al_wrap((I + 1)))
        end
    end.

%% Accept none, all, *, empty string, or a comma-separated list of known capability names.
xar_caps_valid_p(S) ->
    case (S =:= "") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (S =:= "none") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (S =:= "all") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (S =:= "*") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xar_caps_parts_valid_loop(S, al_len(S), 0, 0)
                            end
                    end
            end
    end.

%% Print alien-run usage and option reference to stdout.
% !caps: !io
% -spec xar_print_help() -> integer().
xar_print_help() ->
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]"),
    print("Options:"),
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)"),
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)"),
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)"),
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)"),
    print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)"),
    print("  --check-contracts     Enable runtime requires/ensures contract checks"),
    print("  --fast                Use warm compile daemon when running (falls back to cold)"),
    print("  --shake               Enable dead-code elimination for smaller cached binaries"),
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)"),
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)"),
    print("  --no-typecheck        Skip offline static type checking for faster script launch"),
    print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any"),
    print("  -O2, --O2, --o2       Compile script with -O2 optimization"),
    print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap"),
    print("  --self-test           Run the built-in self-test suite"),
    print("  -h, --help            Print usage and exit 0"),
    0.

%% Initialize the default CLI option map.
% -spec xar_default_opts() -> xar_opts().
xar_default_opts() ->
    #{}.

%% Consume a required string value for flag and continue parsing alien-run options.
% -spec xar_take_opt(string(), xar_strlist(), xar_opts(), string()) -> xar_result().
xar_take_opt(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag));
        false -> xar_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, al_car(Rest)))
    end.

%% Consume, lowercase, and validate a --caps argument before continuing option parsing.
xar_take_caps(Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, "missing value for --caps");
        false ->
            V = string:lowercase(al_car(Rest)),
            case al_truthy(xar_caps_valid_p(V)) of
                true -> xar_parse_args_loop(al_cdr(Rest), al_put(Opts, "caps", V));
                false -> al_cons(nil, ("invalid --caps value: " ++ al_car(Rest) ++ " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)"))
            end
    end.

%% Accumulate ASCII decimal digits in [0, 4294967296] without 61-bit fixnum wraparound or BigInt allocation.
% local
% -spec xar_gc_size_loop(string(), integer(), integer(), integer()) -> boolean().
xar_gc_size_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> true;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true ->
                    D = al_wrap((C - 48)),
                    case ((Acc > 429496729) orelse ((Acc =:= 429496729) andalso (D > 6))) of
                        true -> nil;
                        false -> xar_gc_size_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + D)))
                    end;
                false -> nil
            end
    end.

%% Return true when `s` is a non-empty unsigned decimal integer in 0..4294967296 (matching alien-runner and alien).
% local
% -spec xar_gc_size_ok_p(string()) -> boolean().
xar_gc_size_ok_p(S) ->
    N = al_len(S),
    case (N > 0) of true -> xar_gc_size_loop(S, 0, N, 0); false -> nil end.

%% Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
% -spec xar_parse_args_loop(xar_strlist(), xar_opts()) -> xar_result().
xar_parse_args_loop(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Opts);
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case (A =:= "--") of
                true -> case (Rest =:= nil orelse Rest =:= []) of
                    true -> al_cons(nil, "missing <script.aln> after --");
                    false -> al_cons(true, al_put(al_put(Opts, "script", al_car(Rest)), "script-args", al_cdr(Rest)))
                end;
                false -> case ((A =:= "-h") orelse (A =:= "--help")) of
                    true -> al_cons(true, al_put(Opts, "help", true));
                    false -> case (A =:= "--self-test") of
                        true -> xar_parse_args_loop(Rest, al_put(Opts, "self-test", true));
                        false -> case (A =:= "--build-only") of
                            true -> xar_parse_args_loop(Rest, al_put(Opts, "build-only", true));
                            false -> case (A =:= "--no-cache") of
                                true -> xar_parse_args_loop(Rest, al_put(Opts, "no-cache", true));
                                false -> case (A =:= "--no-typecheck") of
                                    true -> xar_parse_args_loop(Rest, al_put(Opts, "no-typecheck", true));
                                    false -> case (A =:= "--strict-types") of
                                        true -> xar_parse_args_loop(Rest, al_put(Opts, "strict-types", true));
                                        false -> case ((A =:= "-O2") orelse (A =:= "--o2") orelse (A =:= "--O2")) of
                                            true -> xar_parse_args_loop(Rest, al_put(Opts, "o2", true));
                                            false -> case (A =:= "--check-contracts") of
                                                true -> xar_parse_args_loop(Rest, al_put(Opts, "check-contracts", true));
                                                false -> case (A =:= "--fast") of
                                                    true -> xar_parse_args_loop(Rest, al_put(Opts, "fast", true));
                                                    false -> case (A =:= "--shake") of
                                                        true -> xar_parse_args_loop(Rest, al_put(Opts, "shake", true));
                                                        false -> case (A =:= "--caps") of
                                                            true -> xar_take_caps(Rest, Opts);
                                                            false -> case (A =:= "--lib-dir") of
                                                                true -> xar_take_opt(A, Rest, Opts, "lib-dir");
                                                                false -> case (A =:= "--compiler") of
                                                                    true -> xar_take_opt(A, Rest, Opts, "compiler");
                                                                    false -> case (A =:= "--cli") of
                                                                        true -> xar_take_opt(A, Rest, Opts, "cli");
                                                                        false -> case (A =:= "--cache-dir") of
                                                                            true -> xar_take_opt(A, Rest, Opts, "cache-dir");
                                                                            false -> case ((A =:= "--gc-size") orelse (A =:= "--gc-thresh")) of
                                                                                true -> case (Rest =:= nil orelse Rest =:= []) of
                                                                                    true -> al_cons(nil, ("missing value for " ++ A));
                                                                                    false -> case (not al_truthy(xar_gc_size_ok_p(al_car(Rest)))) of
                                                                                        true -> al_cons(nil, ("invalid integer for " ++ A ++ " (expected 0..4294967296): " ++ al_car(Rest)));
                                                                                        false -> xar_parse_args_loop(al_cdr(Rest), al_put(Opts, "gc-size", al_car(Rest)))
                                                                                    end
                                                                                end;
                                                                                false -> case al_truthy(xar_starts_with_dash_p(A)) of
                                                                                    true -> al_cons(nil, ("unknown option: " ++ A));
                                                                                    false -> al_cons(true, al_put(al_put(Opts, "script", A), "script-args", Rest))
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

%% Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
% !caps: !io
% -spec xar_st_record(boolean(), string(), string(), list(integer())) -> list(integer()).
xar_st_record(Ok, Name, Detail, St) ->
    Passed = al_vec_get_or(St, 0, 0),
    Failed = al_vec_get_or(St, 1, 0),
    Label = (al_str(al_wrap((al_wrap((Passed + Failed)) + 1))) ++ ". " ++ Name),
    case al_truthy(Ok) of
        true ->
            print(
                ("[PASS] " ++ Label ++ case (al_len(Detail) > 0) of
                    true -> (" (" ++ Detail ++ ")");
                    false -> ""
                end)
            ),
            al_vec([al_wrap((Passed + 1)), Failed]);
        false ->
            print(
                ("[FAIL] " ++ Label ++ case (al_len(Detail) > 0) of
                    true -> (": " ++ Detail);
                    false -> ""
                end)
            ),
            al_vec([Passed, al_wrap((Failed + 1))])
    end.

%% Read a portable stat stamp for self-tests that compare cached inode metadata.
% !caps: !exec
% -spec xar_st_stamp(string(), string()) -> string().
xar_st_stamp(Fmt, Path) ->
    Cmd = ("PATH=/usr/bin:/bin; " ++ xar_sh_portable_fns() ++ "st \"$1\" -- \"$2\""),
    Ex = sys_exec(["/bin/sh", "-c", Cmd, "_", Fmt, Path], ""),
    Out = xar_trim(al_nth(1, Ex)),
    case (al_nth(0, Ex) =:= 0) of
        true -> Out;
        false -> ""
    end.

%% Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
% !caps: !fs-ro
% -spec xar_st_dir_entry_count(string()) -> integer().
xar_st_dir_entry_count(Dir) ->
    Xs = sys_readdir(Dir),
    xar_st_count_real_entries(Xs, 0).

%% Tail-recursively count directory entries excluding "." and "..".
% -spec xar_st_count_real_entries(xar_strlist(), integer()) -> integer().
xar_st_count_real_entries(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            E = al_car(Xs),
            case ((E =:= ".") orelse (E =:= "..")) of
                true -> xar_st_count_real_entries(al_cdr(Xs), Acc);
                false -> xar_st_count_real_entries(al_cdr(Xs), al_wrap((Acc + 1)))
            end
    end.

%% Verify that every element of a string list is pairwise distinct (for cache key separation checks).
xar_st_all_distinct_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xar_str_list_contains_p(al_cdr(Xs), al_car(Xs))) of
            true -> nil;
            false -> xar_st_all_distinct_p(al_cdr(Xs))
        end
    end.

%% Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
% -spec xar_st_base_cmd(string(), string(), string(), any()) -> xar_strlist().
xar_st_base_cmd(SelfExe, Cli, Compiler, GcSize) ->
    case (not (GcSize =:= nil orelse GcSize =:= [])) of
        true -> [SelfExe, "--gc-size", GcSize, "--cli", Cli, "--compiler", Compiler];
        false -> [SelfExe, "--cli", Cli, "--compiler", Compiler]
    end.

%% Run a child alien-run invocation and return #(rc out err elapsed-ns).
% !caps: (!io !exec)
% -spec xar_st_exec(xar_strlist()) -> xar_vecres().
xar_st_exec(Cmd) ->
    T0 = sys_time_ns(),
    Ex = sys_exec(Cmd, ""),
    T1 = sys_time_ns(),
    al_vec([xar_norm_rc(al_nth(0, Ex)), al_nth(1, Ex), al_nth(2, Ex), (T1 - T0)]).

%% Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
% !caps: (!io !exec)
% -spec xar_st_exec_tmpdir(string(), xar_strlist()) -> xar_vecres().
xar_st_exec_tmpdir(Tmpdir, Cmd) ->
    xar_st_exec((["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", Tmpdir] ++ Cmd)).

%% Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
% !caps: (!io !exec)
% -spec xar_st_exec_env_nocache(string(), xar_strlist()) -> xar_vecres().
xar_st_exec_env_nocache(Tmpdir, Cmd) ->
    xar_st_exec(
        ([
            "/bin/sh",
            "-c",
            "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
            "_",
            Tmpdir
        ] ++ Cmd)
    ).

%% Return t iff string s ends with exact suffix sfx.
% -spec xar_ends_with_p(string(), string()) -> boolean().
xar_ends_with_p(S, Sfx) ->
    Slen = al_len(S),
    Flen = al_len(Sfx),
    case (Slen >= Flen) of
        true ->
            xar_match_at_loop(S, al_wrap((Slen - Flen)), Sfx, 0, Flen);
        false -> nil
    end.

%% Read inode:nlink to verify hardlink rejection and inode replacement.
% !caps: !exec
% -spec xar_st_ino_nlink(string()) -> string().
xar_st_ino_nlink(Path) ->
    xar_st_stamp("%i:%h", Path).

%% Check mountinfo over-mount guards, hardlink nlink == 1 enforcement, and realpath trailing-slash rules.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_audit_fs_checks(xar_strlist(), string(), list(integer())) -> list(integer()).
xar_st_audit_fs_checks(Base, Work, St0) ->
    Mi1 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" ++ "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" ++ "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n"),
    Mi2 = (Mi1 ++ "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n"),
    Mi3 = (Mi2 ++ "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n"),
    Mi4 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" ++ "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n" ++ "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n"),
    Mi5 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" ++ "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" ++ "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n"),
    Ok15 = case (not al_truthy(xar_mount_exec_ok_p(Mi1, "/a/parent/sub/comp"))) of
        true ->
            case al_truthy(xar_mount_exec_ok_p(Mi2, "/a/parent/sub/comp")) of
                true ->
                    ((not al_truthy(xar_mount_exec_ok_p(Mi3, "/a/parent/sub/comp"))) andalso
                        (not al_truthy(xar_posix_dac_mount_p(Mi4, "/a/parent/sub/c"))) andalso
                        (not al_truthy(xar_posix_dac_mount_p(Mi5, "/a/parent/sub/c"))));
                false -> nil
            end;
        false -> nil
    end,
    St15 = xar_st_record(
        Ok15,
        "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)",
        case al_truthy(Ok15) of
            true -> "5 over-mount cases verified";
            false -> "over-mount bypassed"
        end,
        St0
    ),
    HlCache = xar_path_join(Work, "hl_cache"),
    HlOther = xar_path_join(Work, "hl_other"),
    HlScript = xar_path_join(Work, "hl_s.aln"),
    _Mhl = sys_mkdir(HlOther),
    _Whl = write_file(HlScript, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n"),
    R160 = xar_m_st_run(Base, "--cache-dir", HlCache, "--build-only", HlScript),
    HlBin = xar_trim(al_vec_get_or(R160, 1, "")),
    HlSha = (HlBin ++ ".sha256"),
    HlSent = xar_path_join(HlCache, ".alien-run-v2-owner"),
    In1 = xar_st_ino_nlink(HlBin),
    _L1 = sys_exec(["ln", "--", HlBin, xar_path_join(HlOther, "b1")], ""),
    _L2 = sys_exec(["ln", "--", HlSent, xar_path_join(HlOther, "s1")], ""),
    R161 = xar_m_st_run(Base, "--cache-dir", HlCache, HlScript),
    In2 = xar_st_ino_nlink(HlBin),
    Sn2 = xar_st_ino_nlink(HlSent),
    _L3 = sys_exec(["ln", "--", HlBin, xar_path_join(HlOther, "b2")], ""),
    R162 = xar_m_st_run(Base, "--cache-dir", HlCache, HlScript),
    In3 = xar_st_ino_nlink(HlBin),
    Sh3 = xar_st_ino_nlink(HlSha),
    _L4 = sys_exec(["ln", "--", HlSha, xar_path_join(HlOther, "h4")], ""),
    R163 = xar_m_st_run(Base, "--cache-dir", HlCache, HlScript),
    Sh4 = xar_st_ino_nlink(HlSha),
    Ok16 = case al_truthy(xar_m_rc0(R160)) of
        true ->
            case al_truthy(xar_m_ok_out(R161, "hl-ok\n")) of
                true ->
                    case (not (In1 =:= In2)) of
                        true ->
                            case al_truthy(xar_ends_with_p(In2, ":1")) of
                                true ->
                                    case al_truthy(xar_ends_with_p(Sn2, ":1")) of
                                        true ->
                                            case al_truthy(xar_m_ok_out(R162, "hl-ok\n")) of
                                                true ->
                                                    case (not (In2 =:= In3)) of
                                                        true ->
                                                            case al_truthy(xar_ends_with_p(In3, ":1")) of
                                                                true ->
                                                                    case al_truthy(xar_m_ok_out(R163, "hl-ok\n")) of
                                                                        true ->
                                                                            case (not (Sh3 =:= Sh4)) of true -> xar_ends_with_p(Sh4, ":1"); false -> nil end;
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
    end,
    St16 = xar_st_record(
        Ok16,
        "cache fast path enforces nlink == 1 on sentinel/binary/sidecar",
        case al_truthy(Ok16) of
            true -> "hardlinks rejected & replaced";
            false -> (In1 ++ " -> " ++ In2 ++ " -> " ++ In3 ++ " / " ++ Sh3 ++ " -> " ++ Sh4)
        end,
        St15
    ),
    RpFile = xar_path_join(Work, "rp_reg_file"),
    RpDir = xar_path_join(Work, "rp_real_dir"),
    RpBad = xar_path_join(Work, "rp_bad_slash"),
    RpFlink = xar_path_join(Work, "rp_file_link"),
    RpBadCh = xar_path_join(Work, "rp_bad_chain"),
    RpGood = xar_path_join(Work, "rp_good_slash"),
    RpDlink = xar_path_join(Work, "rp_dir_link"),
    RpGoodCh = xar_path_join(Work, "rp_good_chain"),
    _Wrf = write_file(RpFile, "x"),
    _Mrd = sys_mkdir(RpDir),
    _Rl1 = sys_exec(["ln", "-s", (RpFile ++ "/"), RpBad], ""),
    _Rl2 = sys_exec(["ln", "-s", RpFile, RpFlink], ""),
    _Rl3 = sys_exec(["ln", "-s", (RpFlink ++ "/"), RpBadCh], ""),
    _Rl4 = sys_exec(["ln", "-s", (RpDir ++ "/"), RpGood], ""),
    _Rl5 = sys_exec(["ln", "-s", RpDir, RpDlink], ""),
    _Rl6 = sys_exec(["ln", "-s", (RpDlink ++ "/"), RpGoodCh], ""),
    RpDirC = xar_realpath(RpDir),
    Ok17 = (al_null(xar_realpath(RpBad)) andalso
        al_null(xar_realpath(RpBadCh)) andalso
        (not (RpDirC =:= nil orelse RpDirC =:= [])) andalso
        (xar_realpath(RpGood) =:= RpDirC) andalso
        (xar_realpath(RpGoodCh) =:= RpDirC)),
    xar_st_record(
        Ok17,
        "xar-realpath preserves trailing '/' on symlink targets",
        case al_truthy(Ok17) of
            true -> "file/ -> nil, dir/ -> dir";
            false -> "trailing-slash mismatch"
        end,
        St16
    ).

%% Check tool discovery, dev:ino:ctime fingerprinting, ALIEN_SCRIPT_PATH sanitizing, and hostile shell envs.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_audit_env_checks(string(), string(), string(), xar_strlist(), string(), string(), string(), list(integer())) -> list(integer()).
xar_st_audit_env_checks(SelfExe, Cli, Compiler, Base, Work, CacheDir, FastScript, St17) ->
    F3Sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; " ++ "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; " ++ "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; " ++ "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; " ++ "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " ++ "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " ++ "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); " ++ "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); " ++ "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; " ++ "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; " ++ "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; " ++ "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; " ++ "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; " ++ "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; " ++ "exit 0"),
    R18 = xar_st_exec(["/bin/sh", "-c", F3Sh, "_", Work, SelfExe, Cli, Compiler, FastScript, CacheDir]),
    Ok18 = xar_m_rc0(R18),
    St18 = xar_st_record(
        Ok18,
        "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)",
        case al_truthy(Ok18) of
            true -> "CWD hijack & lib injection blocked";
            false -> ("rc=" ++ xar_m_rc_str(R18) ++ " " ++ al_vec_get_or(R18, 2, ""))
        end,
        St17
    ),
    F4Sh = ("set -eu; " ++ xar_sh_portable_fns() ++ "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; " ++ "mkdir -p \"$w/fp/build\"; " ++ "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; " ++ "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; " ++ "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; " ++ "sz=$(st %s -- \"$w/fp/build/alien-compiler\"); " ++ "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 0755 \"$w/fp/build/c.new\"; " ++ "touch -r \"$w/fp/build/alien-compiler\" \"$w/fp/build/c.new\"; mv_t \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; " ++ "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; " ++ "exit 0"),
    R19 = xar_st_exec(["/bin/sh", "-c", F4Sh, "_", Work, SelfExe, Cli, Compiler]),
    Ok19 = xar_m_rc0(R19),
    St19 = xar_st_record(
        Ok19,
        "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)",
        case al_truthy(Ok19) of
            true -> "same-size/mtime swap caused cache miss";
            false -> ("rc=" ++ xar_m_rc_str(R19))
        end,
        St18
    ),
    F11Sh = ("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; " ++ "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; " ++ "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; " ++ "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); " ++ "[ \"$out\" = \"UNSET\" ]"),
    R20 = xar_st_exec((["/bin/sh", "-c", F11Sh, "_", Work, CacheDir] ++ Base)),
    Ok20 = xar_m_rc0(R20),
    St20 = xar_st_record(
        Ok20,
        "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)",
        case al_truthy(Ok20) of
            true -> "ALIEN_SCRIPT_PATH=UNSET";
            false -> ("rc=" ++ xar_m_rc_str(R20) ++ " " ++ al_vec_get_or(R20, 2, ""))
        end,
        St19
    ),
    BfSh = ("set -eu; " ++ xar_sh_portable_fns() ++ "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " ++ "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; " ++ "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; " ++ "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; " ++ "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; " ++ "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; " ++ "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" " ++ "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " ++ "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; " ++ "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" " ++ "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" " ++ "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " ++ "[ \"$out2\" = \"fast-ok\" ]; [ \"$(st '%a' -- \"$c0777\")\" = \"700\" ]; " ++ "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" " ++ "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); " ++ "[ \"$out3\" = \"fast-ok\" ]"),
    R21 = xar_st_exec(["/bin/sh", "-c", BfSh, "_", Work, SelfExe, Cli, Compiler, FastScript]),
    Ok21 = xar_m_rc0(R21),
    St21 = xar_st_record(
        Ok21,
        "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]",
        case al_truthy(Ok21) of
            true -> "mktemp/0700/exec-ok hardened";
            false -> ("rc=" ++ xar_m_rc_str(R21) ++ " " ++ al_vec_get_or(R21, 2, ""))
        end,
        St20
    ),
    EqSh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " ++ "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; " ++ "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); " ++ "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]"),
    R22 = xar_st_exec(["/bin/sh", "-c", EqSh, "_", Work, SelfExe, Cli, Compiler, FastScript]),
    Ok22 = xar_m_rc0(R22),
    xar_st_record(
        Ok22,
        "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths",
        case al_truthy(Ok22) of
            true -> "stderr clean on '=' cache path";
            false -> ("rc=" ++ xar_m_rc_str(R22) ++ " " ++ al_vec_get_or(R22, 2, ""))
        end,
        St21
    ).

%% Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_audit_checks(string(), string(), string(), xar_strlist(), string(), string(), string(), list(integer())) -> list(integer()).
xar_st_run_audit_checks(SelfExe, Cli, Compiler, Base, Work, CacheDir, FastScript, St0) ->
    St17 = xar_st_audit_fs_checks(Base, Work, St0),
    xar_st_audit_env_checks(SelfExe, Cli, Compiler, Base, Work, CacheDir, FastScript, St17).

%% Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
% local
% !caps: (!io !exec)
% -spec xar_st_entry_rejected_p(xar_strlist(), xar_strlist(), string(), string()) -> boolean().
xar_st_entry_rejected_p(Base, Flags, Script, DiagSub) ->
    R = xar_st_exec((Base ++ (Flags ++ [Script]))),
    case (al_vec_get_or(R, 0, 0) =:= 1) of
        true ->
            case (al_vec_get_or(R, 1, "x") =:= "") of
                true ->
                    xar_str_contains_p(al_vec_get_or(R, 2, ""), DiagSub);
                false -> nil
            end;
        false -> nil
    end.

%% Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
%% a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_entry_checks(string(), xar_strlist(), string(), list(integer())) -> list(integer()).
xar_st_run_entry_checks(Cli, Base, Work, St0) ->
    EpMain = xar_path_join(Work, "ep_main.aln"),
    EpPriv = xar_path_join(Work, "ep_priv.aln"),
    EpUnexp = xar_path_join(Work, "ep_unexported.aln"),
    EpMod = xar_path_join(Work, "ep_module.aln"),
    EpNone = xar_path_join(Work, "ep_none.aln"),
    EpTop = xar_path_join(Work, "ep_toplevel.aln"),
    EpCall = xar_path_join(Work, "ep_main_called.aln"),
    EpMac = xar_path_join(Work, "ep_macro.aln"),
    EpGen = xar_path_join(Work, "ep_generic.aln"),
    EpCache = xar_path_join(Work, "ep_cache"),
    _W1 = write_file(EpMain, "(def main () -> i64 !io (print \"main-ran\") 7)\n"),
    _W2 = write_file(EpPriv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n"),
    _W3 = write_file(
        EpUnexp,
        "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n"
    ),
    _W4 = write_file(
        EpMod,
        "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n"
    ),
    _W5 = write_file(EpNone, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n"),
    _W6 = write_file(EpTop, "(def helper () 1)\n(print \"top-ran\")\n"),
    _W7 = write_file(EpCall, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n"),
    _W8 = write_file(
        EpMac,
        "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n"
    ),
    _W9 = write_file(EpGen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n"),
    Cf = ["--cache-dir", EpCache],
    RejOk = case al_truthy(xar_st_entry_rejected_p(Base, Cf, EpMain, "defines main but no xa-cli-main entrypoint")) of
        true ->
            case al_truthy(xar_st_entry_rejected_p(Base, ["--no-cache"], EpMain, "defines main but no xa-cli-main entrypoint")) of
                true ->
                    case al_truthy(xar_st_entry_rejected_p(Base, (Cf ++ ["--build-only"]), EpMain, "defines main but no xa-cli-main")) of
                        true ->
                            case al_truthy(xar_st_entry_rejected_p(Base, Cf, EpPriv, "defined with def- or defun-local")) of
                                true ->
                                    case al_truthy(xar_st_entry_rejected_p(Base, Cf, EpUnexp, "omits xa-cli-main")) of
                                        true ->
                                            case al_truthy(xar_st_entry_rejected_p(Base, Cf, EpMod, "module-scoped")) of
                                                true ->
                                                    xar_st_entry_rejected_p(Base, Cf, EpNone, "defines no xa-cli-main entrypoint");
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
    end,
    RTop = xar_st_exec((Base ++ (Cf ++ [EpTop]))),
    RCall = xar_st_exec((Base ++ (Cf ++ [EpCall]))),
    RMac = xar_st_exec((Base ++ (Cf ++ [EpMac]))),
    RGen = xar_st_exec((Base ++ (Cf ++ [EpGen]))),
    Left = case al_truthy(xar_dir_p(EpCache)) of
        true -> xar_st_dir_entry_count(EpCache);
        false -> 0
    end,
    Ok24 = case al_truthy(RejOk) of
        true ->
            case al_truthy(xar_m_ok_out(RTop, "top-ran\n")) of
                true ->
                    case al_truthy(xar_m_ok_out(RCall, "called-ran\n")) of
                        true ->
                            ((al_vec_get_or(RMac, 0, 1) =:= 5) andalso
                                (al_vec_get_or(RMac, 1, "") =:= "macro-ran\n") andalso
                                (al_vec_get_or(RGen, 0, 1) =:= 6) andalso
                                (al_vec_get_or(RGen, 1, "") =:= "generic-ran\n"));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    St24 = xar_st_record(
        Ok24,
        "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0",
        case al_truthy(Ok24) of
            true -> "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run";
            false ->
                ("rejected=" ++ case al_truthy(RejOk) of
            true -> "ok";
            false -> "FAIL"
        end ++ " top=" ++ xar_m_rc_str(RTop) ++ " call=" ++ xar_m_rc_str(RCall) ++ " macro=" ++ xar_m_rc_str(RMac) ++ " generic=" ++ xar_m_rc_str(RGen) ++ " cache-entries=" ++ al_str(Left))
        end,
        St0
    ),
    TtDir = xar_path_join(Work, "toctou"),
    _Md = sys_mkdir(TtDir),
    TtScript = xar_path_join(TtDir, "s.aln"),
    TtCli = xar_path_join(TtDir, "fakecli"),
    TtCache = xar_path_join(TtDir, "cache"),
    V1Src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n",
    _Wv1 = write_file(TtScript, V1Src),
    _Wfc = write_file(
        TtCli,
        ("#!/bin/sh\n" ++ "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; " ++ "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n" ++ "exec \"$XAR_TT_CLI\" \"$@\"\n")
    ),
    _Cfc = sys_exec(["chmod", "--", "755", TtCli], ""),
    TtEnv = ["/usr/bin/env", ("XAR_TT_DIR=" ++ TtDir), ("XAR_TT_CLI=" ++ Cli)],
    TtCmd = (TtEnv ++ (Base ++ ["--cli", TtCli, "--cache-dir", TtCache, TtScript])),
    R25a = xar_st_exec(TtCmd),
    _Wv2 = write_file(TtScript, V1Src),
    R25b = xar_st_exec(TtCmd),
    Ok25 = case al_truthy(xar_m_ok_out(R25a, "v2\n")) of
        true ->
            xar_m_ok_out(R25b, "v1\n");
        false -> nil
    end,
    St25 = xar_st_record(
        Ok25,
        "source edited mid-compile is never cached under the pre-edit key",
        case al_truthy(Ok25) of
            true -> "edit re-hashed & recompiled; restored source recompiled";
            false -> ("run1=" ++ xar_m_out1(R25a) ++ " run2=" ++ xar_m_out1(R25b) ++ " " ++ al_vec_get_or(R25a, 2, "") ++ al_vec_get_or(R25b, 2, ""))
        end,
        St24
    ),
    SwCache = xar_path_join(Work, "sweep_cache"),
    SwScript = xar_path_join(Work, "sweep_s.aln"),
    _Ws1 = write_file(SwScript, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n"),
    R26a = xar_m_st_run(Base, "--cache-dir", SwCache, SwScript),
    SwSh = ("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; " ++ ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; " ++ "touch -t 200001010000 -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\""),
    R26s = xar_st_exec(["/bin/sh", "-c", SwSh, "_", SwCache]),
    _Ws2 = write_file(SwScript, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n"),
    R26b = xar_m_st_run(Base, "--cache-dir", SwCache, SwScript),
    Ok26 = case al_truthy(xar_m_rc0(R26a)) of
        true ->
            case al_truthy(xar_m_rc0(R26s)) of
                true ->
                    case al_truthy(xar_m_ok_out(R26b, "sw2\n")) of
                        true ->
                            case al_null(xar_try_lstat(xar_path_join(SwCache, ".tmp.stage.OLDX"))) of
                                true ->
                                    case al_null(xar_try_lstat(xar_path_join(SwCache, ".tmp.hint-1"))) of
                                        true ->
                                            case al_truthy(xar_dir_p(xar_path_join(SwCache, ".tmp.stage.NEWX"))) of
                                                true ->
                                                    (not al_null(xar_try_lstat(xar_path_join(SwCache, ".tmp.keep"))));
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
    end,
    St26 = xar_st_record(
        Ok26,
        "day-old staging dirs/temps of killed runs are swept on the next cold compile",
        case al_truthy(Ok26) of
            true -> "stale stage dir & hint temp removed; fresh stage dir kept";
            false -> ("rc=" ++ xar_m_rc_str(R26a) ++ "/" ++ xar_m_rc_str(R26s) ++ "/" ++ xar_m_rc_str(R26b) ++ " " ++ al_vec_get_or(R26s, 2, ""))
        end,
        St25
    ),
    St26.

%% Run self-test checks 27 and 28: an edit to only a transitively imported --lib-dir module (same size, mtime put back) is
%% seen at once by a run, by --build-only and by the built binary; and a module edited and restored while the compiler
%% runs (an A-B-A edit whose content re-hash matches; only its ctime moves) never caches the binary of the transient
%% content under the restored content's key.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_libcache_checks(string(), xar_strlist(), string(), list(integer())) -> list(integer()).
xar_st_run_libcache_checks(Cli, Base, Work, St0) ->
    LcDir = xar_path_join(Work, "libcache"),
    LcLib = xar_path_join(LcDir, "lib"),
    LcCache = xar_path_join(LcDir, "cache"),
    LcScript = xar_path_join(LcDir, "app.aln"),
    LcLeaf = xar_path_join(xar_path_join(LcLib, "ab"), "leaf.aln"),
    _Md = begin
        sys_mkdir(LcDir),
        sys_mkdir(LcLib),
        sys_mkdir(xar_path_join(LcLib, "ab"))
    end,
    _Wl = write_file(LcLeaf, "(module ab.leaf\n  (export leaf)\n  (def leaf () 1))\n"),
    _Wm = write_file(
        xar_path_join(LcLib, "ab.aln"),
        "(module ab\n  (export ab-val)\n  (import ab.leaf)\n  (def ab-val () (+ (leaf) 40)))\n"
    ),
    _Ws = write_file(
        LcScript,
        "(import ab)\n(def xa-cli-main () !io\n  (print (cat \"ab=\" (str (ab-val))))\n  0)\n"
    ),
    LcArgs = ["--lib-dir", LcLib, "--cache-dir", LcCache],
    R27a = xar_st_exec((Base ++ (LcArgs ++ [LcScript]))),
    R27e = xar_st_exec(
        [
            "/bin/sh",
            "-c",
            ("set -eu; f=\"$1\"; cp -p -- \"$f\" \"$f.ref\"; " ++ "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 2))' > \"$f\"; " ++ "touch -r \"$f.ref\" -- \"$f\"; rm -f -- \"$f.ref\""),
            "_",
            LcLeaf
        ]
    ),
    R27b = xar_st_exec((Base ++ (LcArgs ++ [LcScript]))),
    B27 = xar_st_exec((Base ++ (LcArgs ++ ["--build-only", LcScript]))),
    D27 = case al_truthy(xar_m_rc0(B27)) of
        true -> xar_st_exec([xar_m_out1(B27)]);
        false -> al_vec([1, "", "", 0])
    end,
    Ok27 = case al_truthy(xar_m_ok_out(R27a, "ab=41\n")) of
        true ->
            case al_truthy(xar_m_rc0(R27e)) of
                true ->
                    case al_truthy(xar_m_ok_out(R27b, "ab=42\n")) of
                        true ->
                            xar_m_ok_out(D27, "ab=42\n");
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    St27 = xar_st_record(
        Ok27,
        "edit to only an imported --lib-dir module is seen by run, --build-only and its binary",
        case al_truthy(Ok27) of
            true -> "same-size leaf edit with mtime restored recompiled";
            false -> ("run1=" ++ xar_m_out1(R27a) ++ " edit=" ++ xar_m_rc_str(R27e) ++ " run2=" ++ xar_m_out1(R27b) ++ " built=" ++ xar_m_out1(D27) ++ " " ++ al_vec_get_or(R27b, 2, ""))
        end,
        St0
    ),
    AbCli = xar_path_join(LcDir, "abacli"),
    _Wc = write_file(
        AbCli,
        ("#!/bin/sh\n" ++ "if [ ! -e \"$XAR_AB_DIR/marker\" ]; then : > \"$XAR_AB_DIR/marker\"; f=\"$XAR_AB_LEAF\"; " ++ "cp -p -- \"$f\" \"$f.keep\"; " ++ "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 7))' > \"$f\"; " ++ "\"$XAR_AB_CLI\" \"$@\"; rc=$?; cp -p -- \"$f.keep\" \"$f\"; rm -f -- \"$f.keep\"; exit $rc; fi\n" ++ "exec \"$XAR_AB_CLI\" \"$@\"\n")
    ),
    _Cc = sys_exec(["chmod", "--", "755", AbCli], ""),
    AbEnv = ["/usr/bin/env", ("XAR_AB_DIR=" ++ LcDir), ("XAR_AB_LEAF=" ++ LcLeaf), ("XAR_AB_CLI=" ++ Cli)],
    AbArgs = ["--cli", AbCli, "--lib-dir", LcLib, "--cache-dir", xar_path_join(LcDir, "abacache")],
    R28a = xar_st_exec((AbEnv ++ (Base ++ (AbArgs ++ [LcScript])))),
    R28b = xar_st_exec((AbEnv ++ (Base ++ (AbArgs ++ [LcScript])))),
    B28 = xar_st_exec((AbEnv ++ (Base ++ (AbArgs ++ ["--build-only", LcScript])))),
    D28 = case al_truthy(xar_m_rc0(B28)) of
        true -> xar_st_exec([xar_m_out1(B28)]);
        false -> al_vec([1, "", "", 0])
    end,
    Ok28 = case al_truthy(xar_m_ok_out(R28a, "ab=42\n")) of
        true ->
            case al_truthy(xar_m_ok_out(R28b, "ab=42\n")) of
                true ->
                    xar_m_ok_out(D28, "ab=42\n");
                false -> nil
            end;
        false -> nil
    end,
    xar_st_record(
        Ok28,
        "module edited and restored mid-compile (A-B-A, same content hash) is never cached stale",
        case al_truthy(Ok28) of
            true -> "ctime stamp mismatch re-hashed & recompiled the restored source";
            false -> ("run1=" ++ xar_m_out1(R28a) ++ " run2=" ++ xar_m_out1(R28b) ++ " built=" ++ xar_m_out1(D28) ++ " " ++ al_vec_get_or(R28a, 2, ""))
        end,
        St27
    ).

%% Write an executable wrapper CLI that runs the shell fragments `once-pre` before and `once-post` after the first real
%% compile only (with $D the case directory), then delegates every later compile unchanged to $XAR_SN_CLI.
% local
% !caps: (!fs !exec)
% -spec xar_st_write_once_cli(string(), string(), string()) -> any().
xar_st_write_once_cli(Path, OncePre, OncePost) ->
    _W = write_file(
        Path,
        ("#!/bin/sh\n" ++ "D=\"$XAR_SN_DIR\"\n" ++ "if [ ! -e \"$D/marker\" ]; then : > \"$D/marker\"; " ++ OncePre ++ " \"$XAR_SN_CLI\" \"$@\"; rc=$?; " ++ OncePost ++ " exit $rc; fi\n" ++ "exec \"$XAR_SN_CLI\" \"$@\"\n")
    ),
    sys_exec(["chmod", "--", "755", Path], "").

%% Run one snapshot case with wrapper `wcli` (run, run again, --build-only and the built binary), true when every run
%% prints `want`; `detail` collects the outputs for the failure report.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_snap_case(string(), xar_strlist(), string(), string(), xar_strlist(), string(), string()) -> any().
xar_st_snap_case(Cli, Base, Dir, Wcli, Extra, Script, Want) ->
    Env = ["/usr/bin/env", ("XAR_SN_DIR=" ++ Dir), ("XAR_SN_CLI=" ++ Cli)],
    Args = (["--cli", Wcli, "--cache-dir", xar_path_join(Dir, "cache")] ++ Extra),
    R1 = xar_st_exec((Env ++ (Base ++ (Args ++ [Script])))),
    R2 = xar_st_exec((Env ++ (Base ++ (Args ++ [Script])))),
    B = xar_st_exec((Env ++ (Base ++ (Args ++ ["--build-only", Script])))),
    D = case al_truthy(xar_m_rc0(B)) of
        true -> xar_st_exec([xar_m_out1(B)]);
        false -> al_vec([1, "", "", 0])
    end,
    al_cons(case al_truthy(xar_m_ok_out(R1, Want)) of
    true ->
        case al_truthy(xar_m_ok_out(R2, Want)) of true -> xar_m_ok_out(D, Want); false -> nil end;
    false -> nil
end, ("run1=" ++ xar_m_out1(R1) ++ " run2=" ++ xar_m_out1(R2) ++ " built=" ++ xar_m_out1(D) ++ " " ++ al_vec_get_or(R1, 2, ""))).

%% Run self-test checks 29 and 30: the binary cached under a key is built from exactly the sources the key hashes, even
%% when, during the first compile only, the symlinked script is retargeted to another file and back (#29) or a module
%% shadowing the --lib-dir one appears in the script's directory and is removed again (#30).
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_snapshot_checks(string(), xar_strlist(), string(), list(integer())) -> list(integer()).
xar_st_run_snapshot_checks(Cli, Base, Work, St0) ->
    SlDir = xar_path_join(Work, "snaplink"),
    ShDir = xar_path_join(Work, "snapshadow"),
    ShLib = xar_path_join(ShDir, "lib"),
    _Md = begin
        sys_mkdir(SlDir),
        sys_mkdir(ShDir),
        sys_mkdir(ShLib),
        sys_mkdir(xar_path_join(ShLib, "ab"))
    end,
    _W1 = write_file(xar_path_join(SlDir, "s1.aln"), "(def xa-cli-main () !io\n  (print \"S1\")\n  0)\n"),
    _W2 = write_file(xar_path_join(SlDir, "s2.aln"), "(def xa-cli-main () !io\n  (print \"S2\")\n  0)\n"),
    _Ln = sys_exec(["ln", "-s", "--", "s1.aln", xar_path_join(SlDir, "app.aln")], ""),
    SlCli = xar_path_join(SlDir, "swapcli"),
    _C1 = xar_st_write_once_cli(SlCli, "ln -sfn s2.aln \"$D/app.aln\";", "ln -sfn s1.aln \"$D/app.aln\";"),
    R29 = xar_st_snap_case(Cli, Base, SlDir, SlCli, nil, xar_path_join(SlDir, "app.aln"), "S1\n"),
    St29 = xar_st_record(
        al_car(R29),
        "script symlink retargeted and restored mid-compile never caches the other file",
        case al_truthy(al_car(R29)) of
            true -> "compiled the hashed snapshot of the symlink target";
            false -> al_cdr(R29)
        end,
        St0
    ),
    _Wl = write_file(
        xar_path_join(xar_path_join(ShLib, "ab"), "leaf.aln"),
        "(module ab.leaf\n  (export leaf)\n  (def leaf () 10))\n"
    ),
    _Ws = write_file(
        xar_path_join(ShDir, "app.aln"),
        "(import ab.leaf)\n(def xa-cli-main () !io\n  (print (str (leaf)))\n  0)\n"
    ),
    ShCli = xar_path_join(ShDir, "shadowcli"),
    _C2 = xar_st_write_once_cli(
        ShCli,
        "mkdir -p -- \"$D/ab\"; printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 99))' > \"$D/ab/leaf.aln\";",
        "rm -rf -- \"$D/ab\";"
    ),
    R30 = xar_st_snap_case(
        Cli,
        Base,
        ShDir,
        ShCli,
        ["--lib-dir", ShLib],
        xar_path_join(ShDir, "app.aln"),
        "10\n"
    ),
    xar_st_record(
        al_car(R30),
        "module shadowing a --lib-dir module in the script directory mid-compile never caches it",
        case al_truthy(al_car(R30)) of
            true -> "compiled the hashed --lib-dir module snapshot";
            false -> al_cdr(R30)
        end,
        St29
    ).

%% Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_safety_and_speed(xar_strlist(), string(), string(), list(integer())) -> list(integer()).
xar_st_run_safety_and_speed(Base, Work, CacheDir, St0) ->
    PureScript = xar_path_join(Work, "pure_ok.aln"),
    IoScript = xar_path_join(Work, "io_need.aln"),
    CcScript = xar_path_join(Work, "contracts.aln"),
    FastScript = xar_path_join(Work, "fast_hello.aln"),
    write_file(PureScript, "(def xa-cli-main ()\n  0)\n"),
    write_file(IoScript, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n"),
    write_file(
        CcScript,
        ("(def pos-inc (x)\n" ++ "  (requires (> x 0))\n" ++ "  (ensures (> result 0))\n" ++ "  (+ x 1))\n" ++ "(def bad-ens (x)\n" ++ "  (requires (> x 0))\n" ++ "  (ensures (> result 100))\n" ++ "  (+ x 1))\n" ++ "(def xa-cli-main () !io\n" ++ "  (let ((a (cdr (sys-argv))))\n" ++ "    (cond\n" ++ "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n" ++ "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n" ++ "      (t (print (pos-inc 5)) 0))))\n")
    ),
    write_file(FastScript, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n"),
    R10Pure = xar_m_st_run(Base, "--cache-dir", CacheDir, "--caps", "none", PureScript),
    R10Io = xar_m_st_run(Base, "--cache-dir", CacheDir, "--caps", "none", IoScript),
    R10IoOk = xar_m_st_run(Base, "--cache-dir", CacheDir, "--caps", "io", IoScript),
    Ok10 = case al_truthy(xar_m_rc0(R10Pure)) of
        true ->
            case al_truthy(xar_m_fail_has(R10Io, "Capability error")) of
                true ->
                    xar_m_ok_out(R10IoOk, "io-ok\n");
                false -> nil
            end;
        false -> nil
    end,
    St10 = xar_st_record(
        Ok10,
        "--caps static isolation (pure ok, !io rejected under none)",
        ("pure=" ++ xar_m_rc_str(R10Pure) ++ ", io/none=" ++ xar_m_rc_str(R10Io) ++ ", io/io=" ++ xar_m_rc_str(R10IoOk)),
        St0
    ),
    R11Ok = xar_m_st_run(Base, "--cache-dir", CacheDir, "--check-contracts", CcScript),
    R11Req = xar_m_st_run(Base, "--cache-dir", CacheDir, "--check-contracts", CcScript, "req"),
    R11Ens = xar_m_st_run(Base, "--cache-dir", CacheDir, "--check-contracts", CcScript, "ens"),
    Ok11 = case al_truthy(xar_m_ok_out(R11Ok, "6\n")) of
        true ->
            case al_truthy(xar_m_fail_has(R11Req, "Contract violation")) of
                true ->
                    xar_m_fail_has(R11Ens, "Contract violation");
                false -> nil
            end;
        false -> nil
    end,
    St11 = xar_st_record(
        Ok11,
        "--check-contracts catches requires & ensures violations",
        ("ok=" ++ xar_m_rc_str(R11Ok) ++ ", req=" ++ xar_m_rc_str(R11Req) ++ ", ens=" ++ xar_m_rc_str(R11Ens)),
        St10
    ),
    BBase = xar_m_st_run(Base, "--cache-dir", CacheDir, "--build-only", IoScript),
    BO2 = xar_m_st_run(Base, "--cache-dir", CacheDir, "-O2", "--build-only", IoScript),
    BCaps = xar_m_st_run(Base, "--cache-dir", CacheDir, "--caps", "io", "--build-only", IoScript),
    BCc = xar_m_st_run(Base, "--cache-dir", CacheDir, "--check-contracts", "--build-only", IoScript),
    BShk = xar_m_st_run(Base, "--cache-dir", CacheDir, "--shake", "--build-only", IoScript),
    BFst = xar_m_st_run(Base, "--cache-dir", CacheDir, "--fast", "--build-only", IoScript),
    Paths12 = [
        xar_m_out1(BBase),
        xar_m_out1(BO2),
        xar_m_out1(BCaps),
        xar_m_out1(BCc),
        xar_m_out1(BShk),
        xar_m_out1(BFst)
    ],
    StB0 = sys_lstat(al_car(Paths12)),
    StS0 = sys_lstat((al_car(Paths12) ++ ".sha256")),
    Ok12 = case al_truthy(xar_m_rc0(BBase)) of
        true ->
            case al_truthy(xar_m_rc0(BO2)) of
                true ->
                    case al_truthy(xar_m_rc0(BCaps)) of
                        true ->
                            case al_truthy(xar_m_rc0(BCc)) of
                                true ->
                                    case al_truthy(xar_m_rc0(BShk)) of
                                        true ->
                                            case al_truthy(xar_m_rc0(BFst)) of
                                                true ->
                                                    case al_truthy(xar_st_all_distinct_p(Paths12)) of
                                                        true ->
                                                            case al_truthy(xar_reg_stat_p(StB0)) of
                                                                true ->
                                                                    case ((al_nth(2, StB0) band 4095) =:= 448) of
                                                                        true ->
                                                                            case al_truthy(xar_reg_stat_p(StS0)) of
                                                                                true ->
                                                                                    ((al_nth(2, StS0) band 4095) =:= 384);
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
    end,
    St12 = xar_st_record(
        Ok12,
        "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast",
        case al_truthy(Ok12) of
            true -> "6 distinct 0700/0600 entries";
            false -> "cache key collision or build error"
        end,
        St11
    ),
    SpScript = xar_path_join(Work, "script_path_check.aln"),
    _Wsp = write_file(
        SpScript,
        "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n"
    ),
    R13Sp = xar_m_st_run(Base, "--cache-dir", CacheDir, SpScript),
    WantSp = xar_realpath(SpScript),
    R13Cold = xar_m_st_run(Base, "--cache-dir", CacheDir, FastScript),
    R13Warm = xar_m_st_run(Base, "--cache-dir", CacheDir, FastScript),
    Ok13 = case al_truthy(xar_m_rc0(R13Sp)) of
        true ->
            case (not (WantSp =:= nil orelse WantSp =:= [])) of
                true ->
                    case (xar_m_out1(R13Sp) =:= WantSp) of
                        true ->
                            case al_truthy(xar_m_ok_out(R13Cold, "fast-ok\n")) of
                                true ->
                                    case al_truthy(xar_m_ok_out(R13Warm, "fast-ok\n")) of
                                        true ->
                                            ((al_vec_get_or(R13Warm, 3, 0) < al_vec_get_or(R13Cold, 3, 0)) andalso
                                                (al_vec_get_or(R13Warm, 3, 0) < 50000000));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    St13 = xar_st_record(
        Ok13,
        "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH",
        ("cold=" ++ xar_format_ms(al_vec_get_or(R13Cold, 3, 0)) ++ "ms, warm=" ++ xar_format_ms(al_vec_get_or(R13Warm, 3, 0)) ++ "ms"),
        St12
    ),
    St13.

%% Run core self-tests 1-8: cold/warm caching, invalidation, args, exit codes, --build-only, and --no-cache.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_core_checks(xar_strlist(), xar_strlist(), string(), string(), string(), string(), string(), string(), string(), string()) -> list(integer()).
xar_st_run_core_checks(Base, RawBase, Work, LibDir, CacheDir, TmpRoot, ModLeaf, AppScript, ArgsScript, ExitScript) ->
    UnusedCache = xar_path_join(Work, "unused_nocache_dir"),
    CmdApp = (Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, AppScript]),
    R1 = xar_st_exec(CmdApp),
    B1 = xar_m_st_run(Base, "--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript),
    Bin1 = xar_trim(al_vec_get_or(B1, 1, "")),
    Stamp1 = xar_st_stamp("%i:%Z", Bin1),
    Ok1 = case al_truthy(xar_m_ok_out(R1, "val=15\n")) of
        true ->
            case al_truthy(xar_m_rc0(B1)) of
                true ->
                    case al_truthy(xar_regular_file_p(Bin1)) of
                        true ->
                            xar_regular_file_p((Bin1 ++ ".sha256"));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    St1 = xar_st_record(
        Ok1,
        "cold compile + transitive --lib-dir import",
        ("cold=" ++ xar_format_ms(al_vec_get_or(R1, 3, 0)) ++ "ms"),
        al_vec([0, 0])
    ),
    R2 = xar_st_exec(CmdApp),
    Stamp2 = xar_st_stamp("%i:%Z", Bin1),
    Ok2 = case al_truthy(xar_m_ok_out(R2, "val=15\n")) of
        true ->
            ((al_len(Stamp1) > 0) andalso
                (Stamp1 =:= Stamp2) andalso
                (al_vec_get_or(R2, 3, 0) < al_vec_get_or(R1, 3, 0)));
        false -> nil
    end,
    St2 = xar_st_record(
        Ok2,
        "warm cache hit (reused + faster)",
        ("warm=" ++ xar_format_ms(al_vec_get_or(R2, 3, 0)) ++ "ms vs cold=" ++ xar_format_ms(al_vec_get_or(R1, 3, 0)) ++ "ms"),
        St1
    ),
    write_file(
        AppScript,
        "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"
    ),
    R3 = xar_st_exec(CmdApp),
    B3 = xar_m_st_run(Base, "--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript),
    Bin3 = xar_trim(al_vec_get_or(B3, 1, "")),
    Ok3 = case al_truthy(xar_m_ok_out(R3, "val2=15\n")) of true -> (not (Bin3 =:= Bin1)); false -> nil end,
    St3 = xar_st_record(
        Ok3,
        "cache invalidation on script change",
        case al_truthy(Ok3) of
            true -> "new cache key";
            false -> ("out=" ++ al_vec_get_or(R3, 1, ""))
        end,
        St2
    ),
    write_file(ModLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n"),
    R4 = xar_st_exec(CmdApp),
    B4 = xar_m_st_run(Base, "--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript),
    Bin4 = xar_trim(al_vec_get_or(B4, 1, "")),
    Ok4 = case al_truthy(xar_m_ok_out(R4, "val2=42\n")) of true -> (not (Bin4 =:= Bin3)); false -> nil end,
    St4 = xar_st_record(
        Ok4,
        "cache invalidation on transitive module change",
        case al_truthy(Ok4) of
            true -> "new cache key";
            false -> ("out=" ++ al_vec_get_or(R4, 1, ""))
        end,
        St3
    ),
    R5a = xar_m_st_run(
        Base,
        "--cache-dir",
        CacheDir,
        ArgsScript,
        "--help",
        "--unknown",
        "-h",
        "--",
        "-j",
        "4"
    ),
    R5b = xar_m_st_run(Base, "--cache-dir", CacheDir, "--", ArgsScript, "--help"),
    Ok5 = case al_truthy(xar_m_ok_out(R5a, "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n")) of
        true ->
            xar_m_ok_out(R5b, "(\"--help\")\n");
        false -> nil
    end,
    St5 = xar_st_record(
        Ok5,
        "verbatim argument forwarding (--help/--unknown/--)",
        case al_truthy(Ok5) of
            true -> "forwarded exact";
            false -> ("out=" ++ al_vec_get_or(R5a, 1, ""))
        end,
        St4
    ),
    E0 = xar_m_st_run(Base, "--cache-dir", CacheDir, ExitScript, "0"),
    E1 = xar_m_st_run(Base, "--cache-dir", CacheDir, ExitScript, "1"),
    E2 = xar_m_st_run(Base, "--cache-dir", CacheDir, ExitScript, "2"),
    E42 = xar_m_st_run(Base, "--cache-dir", CacheDir, ExitScript, "42"),
    Ok6 = case al_truthy(xar_m_rc0(E0)) of
        true ->
            ((al_vec_get_or(E1, 0, 0) =:= 1) andalso
                (al_vec_get_or(E2, 0, 0) =:= 2) andalso
                (al_vec_get_or(E42, 0, 0) =:= 42));
        false -> nil
    end,
    St6 = xar_st_record(
        Ok6,
        "exact exit code propagation (0, 1, 2, 42)",
        (xar_m_rc_str(E0) ++ "," ++ xar_m_rc_str(E1) ++ "," ++ xar_m_rc_str(E2) ++ "," ++ xar_m_rc_str(E42)),
        St5
    ),
    B7 = xar_m_st_run(Base, "--cache-dir", CacheDir, "--build-only", ArgsScript),
    Bin7 = xar_m_out1(B7),
    D7 = case (al_truthy(xar_m_rc0(B7)) andalso
        al_truthy(xar_abs_path_p(Bin7)) andalso
        al_truthy(xar_executable_p(Bin7))) of
        true -> xar_st_exec([Bin7, "direct", "--ok"]);
        false -> al_vec([1, "", "", 0])
    end,
    Bad7 = xar_m_st_run(Base, "--build-only", "--no-cache", ArgsScript),
    GcOk = case al_truthy(al_car(xar_parse_args_loop(["--gc-size", "4294967296", ArgsScript], xar_default_opts()))) of
        true ->
            case al_truthy(al_car(xar_parse_args_loop(["--gc-size", "0", ArgsScript], xar_default_opts()))) of
                true ->
                    (al_null(al_car(xar_parse_args_loop(["--gc-size", "4294967297", ArgsScript], xar_default_opts()))) andalso
                        al_null(al_car(xar_parse_args_loop(["--gc-size", "2305843009213693953", ArgsScript], xar_default_opts()))) andalso
                        al_null(al_car(xar_parse_args_loop(["--gc-thresh", "999999999999999999999999", ArgsScript], xar_default_opts()))));
                false -> nil
            end;
        false -> nil
    end,
    Ok7 = case al_truthy(xar_m_rc0(B7)) of
        true ->
            case al_truthy(xar_m_ok_out(D7, "(\"direct\" \"--ok\")\n")) of
                true ->
                    case (al_vec_get_or(Bad7, 0, 0) =:= 2) of true -> GcOk; false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    St7 = xar_st_record(
        Ok7,
        "--build-only direct exec, --no-cache conflict & --gc-size 0..4294967296 bound",
        case al_truthy(Ok7) of
            true -> "verified";
            false -> ("rc=" ++ xar_m_rc_str(B7) ++ "/" ++ xar_m_rc_str(D7) ++ "/" ++ xar_m_rc_str(Bad7))
        end,
        St6
    ),
    R8a = xar_st_exec_tmpdir(TmpRoot, (Base ++ ["--no-cache", ArgsScript, "nocache"])),
    Left8a = xar_st_dir_entry_count(TmpRoot),
    R8b = xar_st_exec_tmpdir(TmpRoot, (Base ++ ["--no-cache", ExitScript, "42"])),
    Left8b = xar_st_dir_entry_count(TmpRoot),
    R8c = xar_st_exec_env_nocache(
        TmpRoot,
        (RawBase ++ ["--cache-dir", UnusedCache, ArgsScript, "env-nocache"])
    ),
    Left8c = xar_st_dir_entry_count(TmpRoot),
    R8d = xar_st_exec_env_nocache(TmpRoot, (RawBase ++ ["--cache-dir", CacheDir, "--build-only", ArgsScript])),
    Ok8 = case al_truthy(xar_m_ok_out(R8a, "(\"nocache\")\n")) of
        true ->
            case (Left8a =:= 0) of
                true ->
                    case (al_vec_get_or(R8b, 0, 0) =:= 42) of
                        true ->
                            case (Left8b =:= 0) of
                                true ->
                                    case al_truthy(xar_m_ok_out(R8c, "(\"env-nocache\")\n")) of
                                        true ->
                                            case (Left8c =:= 0) of
                                                true ->
                                                    case (not al_truthy(xar_dir_p(UnusedCache))) of
                                                        true ->
                                                            case al_truthy(xar_m_rc0(R8d)) of true -> xar_regular_file_p(xar_m_out1(R8d)); false -> nil end;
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
    end,
    xar_st_record(
        Ok8,
        "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup",
        ("leftover=" ++ al_str(Left8a) ++ "," ++ al_str(Left8b) ++ "," ++ al_str(Left8c)),
        St7
    ).

%% Run self-test 9: cache and module symlink guards (fail closed on symlinked cache/lib paths, allow symlinked CWD).
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_symlink_checks(xar_strlist(), string(), string(), string(), string(), string(), string(), list(integer())) -> list(integer()).
xar_st_run_symlink_checks(Base, Work, CacheDir, RealSymTgt, SymCache, SymWork, ArgsScript, St8) ->
    R9a = xar_m_st_run(Base, "--cache-dir", SymCache, ArgsScript),
    R9b = xar_m_st_run(Base, "--cache-dir", (SymCache ++ " "), ArgsScript),
    R9c = xar_m_st_run_in(SymCache, Base, "--cache-dir", "relcache", ArgsScript),
    R9e = xar_m_st_run(Base, "--cache-dir", xar_path_join(Work, "ghost/../sym_cache/sub"), ArgsScript),
    DangSym = xar_path_join(Work, "dang_sym"),
    _Ds9 = sys_exec(["ln", "-s", xar_path_join(RealSymTgt, "nonexistent"), DangSym], ""),
    R9j = xar_m_st_run(Base, "--cache-dir", xar_path_join(Work, "ghost/../sym_cache/.."), ArgsScript),
    R9k = xar_m_st_run(Base, "--cache-dir", xar_path_join(Work, "ghost/../dang_sym/.."), ArgsScript),
    R9l = xar_m_st_run(Base, "--cache-dir", xar_path_join(Work, "ghost/../dang_sym/../sub"), ArgsScript),
    SgidParent = xar_path_join(Work, "sgid_parent"),
    _Sg1 = sys_mkdir(SgidParent),
    _Sg2 = sys_exec(["chmod", "--", "2755", SgidParent], ""),
    R9d = xar_m_st_run(Base, "--cache-dir", xar_path_join(SgidParent, "subcache"), ArgsScript, "sgid-ok"),
    RealCwd9 = xar_path_join(Work, "real_cwd9"),
    DangPwd9 = xar_path_join(Work, "dangling_pwd9"),
    _Rc9 = sys_mkdir(RealCwd9),
    _Dp9 = sys_exec(["ln", "-s", xar_path_join(Work, "no_such_dir/../real_cwd9"), DangPwd9], ""),
    R9f = xar_st_exec(
        append(
            [
                "/bin/sh",
                "-c",
                "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
                "_",
                RealCwd9,
                DangPwd9
            ],
            Base,
            ["--cache-dir", "okcache", ArgsScript, "dpwd-ok"]
        )
    ),
    R9g = xar_m_st_run_in(SymWork, Base, "--lib-dir", "lib", "--cache-dir", CacheDir, "./app.aln"),
    R9h = xar_m_st_run_in(Work, Base, "--lib-dir", "sym_lib", "--cache-dir", CacheDir, "./app.aln"),
    R9i = xar_m_st_run_in(Work, Base, "--lib-dir", "ghost/../sym_lib", "--cache-dir", CacheDir, "./app.aln"),
    R9m = xar_m_st_run_in(
        Work,
        Base,
        "--lib-dir",
        "ghost/../sym_lib/../lib",
        "--cache-dir",
        CacheDir,
        "./app.aln"
    ),
    TgtCnt = xar_st_dir_entry_count(RealSymTgt),
    Ok9 = case al_truthy(xar_m_all_fail_has("symlink", R9a, R9c, R9e, R9j, R9k, R9l, R9h, R9i, R9m)) of
        true ->
            case al_truthy(xar_m_rc0(R9b)) of
                true ->
                    case (TgtCnt =:= 0) of
                        true ->
                            case al_truthy(xar_m_ok_out(R9d, "(\"sgid-ok\")\n")) of
                                true ->
                                    case al_truthy(xar_m_ok_out(R9f, "(\"dpwd-ok\")\n")) of
                                        true ->
                                            xar_m_ok_out(R9g, "val2=42\n");
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_record(
        Ok9,
        "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)",
        ("rc=" ++ xar_m_rc_str(R9a) ++ "/" ++ xar_m_rc_str(R9c) ++ "/" ++ xar_m_rc_str(R9e) ++ "/" ++ xar_m_rc_str(R9g) ++ "/" ++ xar_m_rc_str(R9h) ++ "/" ++ xar_m_rc_str(R9i) ++ ", target-entries=" ++ al_str(TgtCnt)),
        St8
    ).

%% Run self-tests 14-15: --no-typecheck bypass, --strict-types conflict, and typecheck-mode cache key separation.
% local
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_typecheck_checks(xar_strlist(), string(), string(), string(), string(), string(), list(integer())) -> list(integer()).
xar_st_run_typecheck_checks(Base, Work, CacheDir, TmpRoot, ArgsScript, NotcScript, St13) ->
    R14a = xar_m_st_run(Base, "--cache-dir", CacheDir, NotcScript),
    R14b = xar_m_st_run(Base, "--cache-dir", CacheDir, "--no-typecheck", NotcScript),
    R14c = xar_st_exec_tmpdir(TmpRoot, (Base ++ ["--no-cache", "--no-typecheck", NotcScript])),
    B14a = xar_m_st_run(Base, "--cache-dir", CacheDir, "--build-only", ArgsScript),
    B14b = xar_m_st_run(Base, "--cache-dir", CacheDir, "--no-typecheck", "--build-only", ArgsScript),
    Bin14a = xar_m_out1(B14a),
    Bin14b = xar_m_out1(B14b),
    Ok14 = case (not (al_vec_get_or(R14a, 0, 0) =:= 0)) of
        true ->
            case (al_truthy(xar_str_contains_p(al_vec_get_or(R14a, 2, ""), "Type error")) orelse
                al_truthy(xar_str_contains_p(al_vec_get_or(R14a, 1, ""), "Type error"))) of
                true ->
                    case al_truthy(xar_m_ok_out(R14b, "2\n")) of
                        true ->
                            case al_truthy(xar_m_ok_out(R14c, "2\n")) of
                                true ->
                                    case al_truthy(xar_m_rc0(B14a)) of
                                        true ->
                                            case al_truthy(xar_m_rc0(B14b)) of
                                                true ->
                                                    case al_truthy(xar_regular_file_p(Bin14a)) of
                                                        true ->
                                                            case al_truthy(xar_regular_file_p(Bin14b)) of
                                                                true ->
                                                                    (not (Bin14a =:= Bin14b));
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
    end,
    St14 = xar_st_record(
        Ok14,
        "--no-typecheck bypass + cache key separation",
        case al_truthy(Ok14) of
            true -> "distinct cache keys";
            false -> ("rc=" ++ xar_m_rc_str(R14a) ++ "/" ++ xar_m_rc_str(R14b) ++ "/" ++ xar_m_rc_str(R14c))
        end,
        St13
    ),
    StrictScript = xar_path_join(Work, "strict_ok.aln"),
    _W15 = write_file(StrictScript, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n"),
    R15Cf = xar_m_st_run(Base, "--strict-types", "--no-typecheck", StrictScript),
    R15Run = xar_m_st_run(Base, "--cache-dir", CacheDir, "--strict-types", StrictScript),
    B15d = xar_m_st_run(Base, "--cache-dir", CacheDir, "--build-only", StrictScript),
    B15n = xar_m_st_run(Base, "--cache-dir", CacheDir, "--no-typecheck", "--build-only", StrictScript),
    B15s = xar_m_st_run(Base, "--cache-dir", CacheDir, "--strict-types", "--build-only", StrictScript),
    Bin15d = xar_m_out1(B15d),
    Bin15n = xar_m_out1(B15n),
    Bin15s = xar_m_out1(B15s),
    Ok15s = case al_truthy(xar_m_fail_has(R15Cf, "--strict-types cannot be combined with --no-typecheck")) of
        true ->
            case al_truthy(xar_m_ok_out(R15Run, "strict-ok\n")) of
                true ->
                    case al_truthy(xar_m_rc0(B15d)) of
                        true ->
                            case al_truthy(xar_m_rc0(B15n)) of
                                true ->
                                    case al_truthy(xar_m_rc0(B15s)) of
                                        true ->
                                            case al_truthy(xar_regular_file_p(Bin15d)) of
                                                true ->
                                                    case al_truthy(xar_regular_file_p(Bin15n)) of
                                                        true ->
                                                            case al_truthy(xar_regular_file_p(Bin15s)) of
                                                                true ->
                                                                    ((not (Bin15s =:= Bin15d)) andalso (not (Bin15s =:= Bin15n)));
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
    end,
    xar_st_record(
        Ok15s,
        "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key",
        case al_truthy(Ok15s) of
            true -> "3 distinct tc/no-tc/strict cache keys";
            false -> ("cf=" ++ xar_m_rc_str(R15Cf) ++ " run=" ++ xar_m_rc_str(R15Run))
        end,
        St14
    ).

%% Execute the 30-check built-in self-test suite in an isolated temporary workspace.
% !caps: (!io !fs !exec !try)
% -spec xar_run_self_test(xar_opts(), string(), string(), any()) -> integer().
xar_run_self_test(Opts, SelfExe, SelfDir, Mnts) ->
    xar_let_ok_with(
        e(xar_err(e, 1)),
        (cli(xar_resolve_tool(al_map_get_or(Opts, "cli", nil), SelfDir, ["alien"], "alien CLI", "--cli", Mnts)))(compiler(
            xar_resolve_tool(
                al_map_get_or(Opts, "compiler", nil),
                SelfDir,
                ["alien-compiler", "xa_stage2"],
                "compiler",
                "--compiler",
                Mnts
            )
        ), work(xar_mktemp_dir("alien-run-selftest"))),
        begin
            ProcEnv = xar_load_proc_env(),
            GcSize = al_map_get_or(Opts, "gc-size", nil),
            CliRp = xar_realpath(cli),
            CompRp = xar_realpath(compiler),
            CliAbs = case (not (CliRp =:= nil orelse CliRp =:= [])) of
                true -> CliRp;
                false -> cli
            end,
            CompAbs = case (not (CompRp =:= nil orelse CompRp =:= [])) of
                true -> CompRp;
                false -> compiler
            end,
            RawBase = xar_st_base_cmd(SelfExe, CliAbs, CompAbs, GcSize),
            Base = case (xar_getenv(ProcEnv, "ALIEN_SCRIPT_NO_CACHE") =:= "1") of
                true -> (["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"] ++ RawBase);
                false -> RawBase
            end,
            LibDir = xar_path_join(work, "lib"),
            SubDir = xar_path_join(LibDir, "sub"),
            CacheDir = xar_path_join(work, "cache"),
            TmpRoot = xar_path_join(work, "tmproot"),
            RealSymTgt = xar_path_join(work, "real_cache"),
            SymCache = xar_path_join(work, "sym_cache"),
            SymWork = xar_path_join(work, "sym_work"),
            SymLib = xar_path_join(work, "sym_lib"),
            ModLeaf = xar_path_join(SubDir, "leaf.aln"),
            ModWrap = xar_path_join(LibDir, "wrap.aln"),
            AppScript = xar_path_join(work, "app.aln"),
            ArgsScript = xar_path_join(work, "args.aln"),
            ExitScript = xar_path_join(work, "exit_code.aln"),
            NotcScript = xar_path_join(work, "notc.aln"),
            sys_mkdir(LibDir),
            sys_mkdir(SubDir),
            sys_mkdir(TmpRoot),
            sys_mkdir(RealSymTgt),
            sys_exec(["ln", "-s", RealSymTgt, SymCache], ""),
            sys_exec(["ln", "-s", work, SymWork], ""),
            sys_exec(["ln", "-s", LibDir, SymLib], ""),
            write_file(ModLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n"),
            write_file(
                ModWrap,
                "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"
            ),
            write_file(
                AppScript,
                "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"
            ),
            write_file(ArgsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n"),
            write_file(
                ExitScript,
                "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"
            ),
            write_file(
                NotcScript,
                "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"
            ),
            St8 = xar_st_run_core_checks(
                Base,
                RawBase,
                work,
                LibDir,
                CacheDir,
                TmpRoot,
                ModLeaf,
                AppScript,
                ArgsScript,
                ExitScript
            ),
            St9 = xar_st_run_symlink_checks(Base, work, CacheDir, RealSymTgt, SymCache, SymWork, ArgsScript, St8),
            St13 = xar_st_run_safety_and_speed(Base, work, CacheDir, St9),
            St15s = xar_st_run_typecheck_checks(Base, work, CacheDir, TmpRoot, ArgsScript, NotcScript, St13),
            St23 = xar_st_run_audit_checks(
                SelfExe,
                CliAbs,
                CompAbs,
                Base,
                work,
                CacheDir,
                xar_path_join(work, "fast_hello.aln"),
                St15s
            ),
            StFinal = xar_st_run_snapshot_checks(
                CliAbs,
                Base,
                work,
                xar_st_run_libcache_checks(CliAbs, Base, work, xar_st_run_entry_checks(CliAbs, Base, work, St23))
            ),
            xar_rm_temp_dir(work),
            print(("alien-run self-test: " ++ al_str(al_vec_get_or(StFinal, 0, 0)) ++ " passed, " ++ al_str(al_vec_get_or(StFinal, 1, 1)) ++ " failed")),
            case (al_vec_get_or(StFinal, 1, 1) =:= 0) of
                true -> 0;
                false -> 1
            end
        end
    ).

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

