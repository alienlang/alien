% [Alien pure view (erlang) | 222 fns, 0 structs | 92 effectful]
% effects: sys-exec=35, io=6
-module(alien_mod).
-export([xar_shell_argv/1, xar_write_stdout/1, xar_safe_sh_argv/2, xar_print_err_raw/2, xar_write_stderr/1, xar_forward_io/2, xar_norm_rc/1, xar_err/2, xar_hex_nibble/1, xar_hex_val/1, xar_bytes_to_hex_loop/4, xar_sha256_hex/1, xar_hex_char_p/1, xar_digit_byte_p/1, xar_str_all_bytes_loop/4, xar_hex64_p/1, xar_bad_ctrl_byte_p/1, xar_has_bad_ctrl_loop/3, xar_has_bad_ctrl_p/1, xar_strip_one_nl/1, xar_uint_str_p/1, xar_ws_byte_p/1, xar_trim_right/3, xar_trim/1, xar_last_slash/2, xar_strip_trailing_slashes/2, xar_dirname/1, xar_basename/1, xar_path_join/2, xar_abs_path_p/1, xar_explicit_path/1, xar_starts_with_dash_p/1, xar_match_at_loop/5, xar_str_contains_p/2, xar_str_list_contains_p/2, xar_format_ms/1, xar_lc_first/1, xar_split_slashes_loop/4, xar_split_slashes/1, xar_has_dot_seg_p/1, xar_try_read_file/1, xar_try_mmap_file/1, xar_load_proc_env/0, xar_proc_env_find_loop/5, xar_getenv/2, xar_split_ws_loop/5, xar_parse_proc_status_loop/5, xar_load_proc_status/0, xar_skip_spaces_loop/4, xar_parse_uint_slice_loop/4, xar_parse_uint_slice/3, xar_mount_prefix_at_p/5, xar_mountinfo_tail_in_line/3, xar_mount_collect_loop/6, xar_mount_has_mid_p/2, xar_mount_find_root_loop/3, xar_mount_find_same_child_loop/4, xar_mount_find_shallow_child_loop/6, xar_mount_walk_loop/3, xar_mount_resolve/2, xar_load_mountinfo/0, xar_mount_has_opt_loop/5, xar_posix_dac_fstype_p/1, xar_posix_dac_mount_p/2, xar_mount_exec_ok_p/2, xar_reg_stat_p/1, xar_dir_stat_p/1, xar_symlink_stat_p/1, xar_try_stat/1, xar_try_lstat/1, xar_regular_file_p/1, xar_dir_p/1, xar_executable_p/1, xar_exec_ok_slow_p/1, xar_exec_ok_p/2, xar_try_getcwd/0, xar_realpath_loop/4, xar_realpath/1, xar_logical_cwd/1, xar_walk_abs_symlink_stack/2, xar_walk_rel_symlink_stack/2, xar_check_abs_symlink_hit/1, xar_check_rel_symlink_hit/1, xar_mod_path_symlink_hit/1, xar_path_symlink_hit/2, xar_real_self_exe/1, xar_host_is_macos_p/0, xar_apple_os_symlink_target/1, xar_sh_portable_fns/0, xar_real_self_dir/1, xar_sh_trust_fns/0, xar_which/1, xar_join_abs_all/3, xar_probe_exec/2, xar_which_first/1, xar_resolve_tool/6, xar_detect_repo_root/2, xar_resolve_lib_dir/2, xar_mktemp_dir/1, xar_mktemp_dir_in/2, xar_rm_temp_dir/1, xar_hex_val_ci/1, xar_parse_hex_uint_loop/4, xar_parse_hex_uint/1, xar_split_byte_loop/6, xar_parse_stat_rec/1, xar_parse_stat_lines_loop/2, xar_stat_batch/2, xar_stat_rec_dir_0700_p/2, xar_stat_rec_reg_p/3, xar_stat_rec_any_reg_p/1, xar_stat_fingerprint/2, xar_parse_lisp/1, xar_ascii_tolower/1, xar_import_at_p/3, xar_may_have_import_p/1, xar_mod_seg_start_p/1, xar_mod_seg_char_p/1, xar_valid_mod_name_loop/5, xar_valid_mod_name_p/1, xar_split_mod_segs_loop/5, xar_split_mod_segs/1, xar_probe_mod_segs_loop/2, xar_probe_one_mod_root/2, xar_probe_mod_roots/3, xar_find_mod_file/3, xar_format_bad_mod_arg/1, xar_check_import_form/4, xar_scan_mod_children/4, xar_scan_ast_mods_loop/4, xar_scan_ast_mods_imports/1, xar_filter_ext_imports_loop/3, xar_format_cycle_loop/3, xar_push_visit_frames/3, xar_scan_file_imports/2, xar_resolve_dfs_loop/8, xar_collect_script_deps/2, xar_entry_diagnostic/4, xar_key_append_mods/2, xar_compute_hint_key/7, xar_compute_cache_key/4, xar_ensure_cache_dir_slow/1, xar_cache_sentinel_ok_p/3, xar_ensure_cache_dir/4, xar_default_tmp_cache/2, xar_resolve_cache_dir/5, xar_cache_check_owners_slow/3, xar_cache_check/4, xar_build_alien_cmd/6, xar_compile_to_bin/6, xar_ensure_file_mode/3, xar_publish_hint_in_stage/4, xar_refresh_hint_best_effort/3, xar_cache_compile_store/9, xar_build_exec_argv/3, xar_run_compiled/3, xar_report_compile_fail/1, xar_run_no_cache/4, xar_pick_fast_cache_dir/4, xar_make_hint_key/5, xar_read_valid_hint_key/2, xar_verify_fast_warm_entry/12, xar_try_fast_warm_hit/9, xar_run_cached/8, xar_caps_name_ok_p/1, xar_caps_parts_valid_loop/4, xar_caps_valid_p/1, xar_print_help/0, xar_default_opts/0, xar_take_opt/4, xar_take_caps/2, xar_parse_args_loop/2, xar_st_record/4, xar_st_inode_stamp/1, xar_st_dir_entry_count/1, xar_st_count_real_entries/2, xar_st_all_distinct_p/1, xar_st_base_cmd/4, xar_st_exec/1, xar_st_exec_tmpdir/2, xar_st_exec_env_nocache/2, xar_ends_with_p/2, xar_st_ino_nlink/1, xar_st_run_audit_checks/8, xar_st_run_entry_checks/4, xar_st_run_safety_and_speed/4, xar_run_self_test/4, xa_cli_main/0]).
-export_type([xar_strlist/0, xar_opts/0, xar_strset/0, xar_result/0, xar_tagresult/0, xar_vecres/0]).

%% List of strings (CLI arguments, path segments, module names).
-type xar_strlist() :: list(string()).

%% CLI option map storing boolean flags, optional string paths, and forwarded arg lists.
-type xar_opts() :: #{string() => any()}.

%% Set of string names backed by a bool-valued map.
-type xar_strset() :: #{string() => boolean()}.

%% Boolean-tagged result pair: (t . value) on success or (nil . error-message) on failure.
-type xar_result() :: {boolean(), any()}.

%% Symbol-tagged result pair: ('ok . value), ('err . msg), ('sec . msg), or ('missing . nil).
-type xar_tagresult() :: {atom(), any()}.

%% Tagged tuple vector returned by compilation or self-test helpers.
-type xar_vecres() :: list(any()).

%% Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
% @macro
xar_let_ok(Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], 'res#', ['let', [[al_car(B), [cdr, 'res#']]], (['xar-let-ok'] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Result binder invoking custom error handler (evar ebody) on (nil . err).
% @macro
xar_let_ok_with(ErrSpec, Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            Evar = al_car(ErrSpec),
            Ebody = al_car(al_cdr(ErrSpec)),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], ['let', [[Evar, [cdr, 'res#']]], Ebody], ['let', [[al_car(B), [cdr, 'res#']]], (['xar-let-ok-with'] ++ [ErrSpec] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
% @macro
xar_let_err_with(ErrSpec, Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            Evar = al_car(ErrSpec),
            Ebody = al_car(al_cdr(ErrSpec)),
            ['let', [['res#', al_nth(1, B)]], ['if', [eq, [car, 'res#'], [quote, err]], ['let', [[Evar, [cdr, 'res#']]], Ebody], ['let', [[al_car(B), [cdr, 'res#']]], (['xar-let-err-with'] ++ [ErrSpec] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Build an internal shell command without inherited Bash options.
% -spec xar_shell_argv(xar_strlist()) -> xar_strlist().
xar_shell_argv(Args) ->
    (["env", "-u", "SHELLOPTS", "-u", "BASHOPTS", "/bin/sh", "-c"] ++ Args).

%% Write non-empty raw bytes to stdout verbatim via write-stdout without adding a trailing newline.
% !caps: (!io !try)
% -spec xar_write_stdout(string()) -> any().
xar_write_stdout(S) ->
    case (al_len(S) =:= 0) of
        true -> nil;
        false ->
            _R = al_try(fun() -> write_stdout(S) end),
            nil
    end.

%% Build an argv invoking /bin/sh -c with SHELLOPTS and BASHOPTS stripped so caller shell options cannot alter internal helpers.
% -spec xar_safe_sh_argv(string(), xar_strlist()) -> xar_strlist().
xar_safe_sh_argv(Script, Args) ->
    ["/usr/bin/env" | ["-u" | ["SHELLOPTS" | ["-u" | ["BASHOPTS" | ["/bin/sh" | ["-c" | al_cons(Script, Args)]]]]]]].

%% Write non-empty raw bytes to fd 2 without adding a trailing newline (zero-fork print-err when LF-terminated).
% !caps: (!io !fs-ro !exec !try)
% -spec xar_print_err_raw(string(), integer()) -> any().
xar_print_err_raw(S, N) ->
    case (al_at(S, al_wrap((N - 1))) =:= 10) of
        true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
        false ->
            CatBin = case al_truthy(xar_executable_p("/usr/bin/cat")) of
                true -> "/usr/bin/cat";
                false -> "/bin/cat"
            end,
            Cmd = xar_shell_argv([("exec " ++ CatBin ++ " >&2")]),
            Sp = al_try(fun() -> proc_spawn(Cmd) end),
            case (not (al_at(Sp, 0) =:= ok)) of
                true -> print_err(S);
                false ->
                    H = al_at(Sp, 1),
                    Wr = al_try(fun() -> proc_write(H, S),
    proc_write(H, nil),
    true end),
                    _Cl = case (al_at(Wr, 0) =:= ok) of
                        true -> nil;
                        false -> al_try(fun() -> proc_write(H, nil) end)
                    end,
                    Wt = al_try(fun() -> proc_wait(H) end),
                    case ((al_at(Wr, 0) =:= ok) andalso (al_at(Wt, 0) =:= ok) andalso (al_at(Wt, 1) =:= 0)) of
                        true -> nil;
                        false -> print_err(S)
                    end
            end
    end.

%% Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
% !caps: (!io !fs-ro !exec !try)
% -spec xar_write_stderr(string()) -> any().
xar_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(xar_try_stat("/dev/stderr"))) of
            true -> xar_print_err_raw(S, N);
            false -> xar_write_stdout(S)
        end
    end.

%% Relay captured child stdout and stderr faithfully without adding spurious blank lines or trailing newlines.
% !caps: (!io !fs-ro !exec !try)
% -spec xar_forward_io(string(), string()) -> any().
xar_forward_io(Out, Err) ->
    xar_write_stdout(Out),
    xar_write_stderr(Err),
    nil.

%% Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
% -spec xar_norm_rc(integer()) -> integer().
xar_norm_rc(Rc) ->
    case (Rc < 0) of
        true -> al_wrap((128 + al_wrap((0 - Rc))));
        false -> Rc
    end.

%% Print an alien-run error line to stderr and return the requested process exit code.
% !caps: (!io !fs-ro !exec !try)
% -spec xar_err(string(), integer()) -> integer().
xar_err(Msg, Code) ->
    xar_write_stderr(("alien-run: error: " ++ Msg ++ "\n")),
    Code.

%% Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
% -spec xar_hex_nibble(integer()) -> string().
xar_hex_nibble(V) ->
    case (V < 10) of
        true -> bytes_byte(al_wrap((48 + V)));
        false -> bytes_byte(al_wrap((87 + V)))
    end.

%% Decode a lowercase hexadecimal ASCII byte into 0..15, or -1 if invalid.
xar_hex_val(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 97) andalso (C =< 102)) of
            true -> al_wrap((C - 87));
            false -> -1
        end
    end.

%% Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
% -spec xar_bytes_to_hex_loop(string(), integer(), integer(), xar_strlist()) -> string().
xar_bytes_to_hex_loop(B, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(B, I),
            xar_bytes_to_hex_loop(
                B,
                al_wrap((I + 1)),
                N,
                [xar_hex_nibble((C band 15)) | al_cons(xar_hex_nibble(((C bsr 4) band 15)), Acc)]
            )
    end.

%% Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
% -spec xar_sha256_hex(string()) -> string().
xar_sha256_hex(S) ->
    Raw = sha256(S),
    xar_bytes_to_hex_loop(Raw, 0, al_len(Raw), nil).

%% Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
% -spec xar_hex_char_p(integer()) -> boolean().
xar_hex_char_p(C) ->
    (((C >= 48) andalso (C =< 57)) orelse ((C >= 97) andalso (C =< 102))).

%% Test whether an ASCII byte code is a decimal digit ('0'-'9').
% -spec xar_digit_byte_p(integer()) -> boolean().
xar_digit_byte_p(C) ->
    ((C >= 48) andalso (C =< 57)).

%% Tail-recursively verify that every byte of a string satisfies a checked byte predicate.
% -spec xar_str_all_bytes_loop(string(), integer(), integer(), fun((integer()) -> boolean())) -> boolean().
xar_str_all_bytes_loop(S, I, N, Pred) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(Pred(al_at(S, I))) of
            true -> xar_str_all_bytes_loop(S, al_wrap((I + 1)), N, Pred);
            false -> nil
        end
    end.

%% Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
% -spec xar_hex64_p(any()) -> boolean().
xar_hex64_p(S) ->
    case is_list(S) of
        true ->
            case (al_len(S) =:= 64) of
                true ->
                    xar_str_all_bytes_loop(S, 0, 64, fun xar_hex_char_p/1);
                false -> nil
            end;
        false -> nil
    end.

%% Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
% -spec xar_bad_ctrl_byte_p(integer()) -> boolean().
xar_bad_ctrl_byte_p(Cc) ->
    ((Cc < 32) orelse (Cc =:= 127)).

%% Reject ASCII control bytes without going through generic sequence indexing.
% -spec xar_has_bad_ctrl_loop(string(), integer(), integer()) -> boolean().
xar_has_bad_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xar_bad_ctrl_byte_p(al_at(S, I))) of
            true -> true;
            false -> xar_has_bad_ctrl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return true if a string contains any unsafe control byte.
% -spec xar_has_bad_ctrl_p(any()) -> boolean().
xar_has_bad_ctrl_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xar_has_bad_ctrl_loop(S, 0, al_len(S))
    end.

%% Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
% -spec xar_strip_one_nl(any()) -> string().
xar_strip_one_nl(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            case ((N > 0) andalso (al_at(S, al_wrap((N - 1))) =:= 10)) of
                true -> al_sub(S, 0, al_wrap((N - 1)));
                false -> S
            end
    end.

%% Validate that a string is a non-empty unsigned ASCII decimal integer.
% -spec xar_uint_str_p(any()) -> boolean().
xar_uint_str_p(S) ->
    case is_list(S) of
        true ->
            case (al_len(S) > 0) of
                true ->
                    xar_str_all_bytes_loop(S, 0, al_len(S), fun xar_digit_byte_p/1);
                false -> nil
            end;
        false -> nil
    end.

%% Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
% -spec xar_ws_byte_p(integer()) -> boolean().
xar_ws_byte_p(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
% -spec xar_trim_right(string(), integer(), integer()) -> integer().
xar_trim_right(S, Lo, Hi) ->
    case (Hi =< Lo) of
        true -> Lo;
        false -> case al_truthy(xar_ws_byte_p(al_at(S, al_wrap((Hi - 1))))) of
            true -> xar_trim_right(S, Lo, al_wrap((Hi - 1)));
            false -> Hi
        end
    end.

%% Strip leading and trailing ASCII whitespace, returning empty string for nil.
% -spec xar_trim(any()) -> string().
xar_trim(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            Lo = bytes_skip_ws(S, 0),
            Hi = xar_trim_right(S, Lo, N),
            al_sub(S, Lo, Hi)
    end.

%% Scan backward to find the last '/' separator in a path, or -1 if none.
% -spec xar_last_slash(string(), integer()) -> integer().
xar_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xar_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Strip trailing slashes from a POSIX path while preserving root "/".
% -spec xar_strip_trailing_slashes(string(), integer()) -> string().
xar_strip_trailing_slashes(Path, Hi) ->
    case ((Hi > 1) andalso (al_at(Path, al_wrap((Hi - 1))) =:= 47)) of
        true -> xar_strip_trailing_slashes(Path, al_wrap((Hi - 1)));
        false -> al_sub(Path, 0, Hi)
    end.

%% Return the parent directory portion of a POSIX path.
% -spec xar_dirname(any()) -> string().
xar_dirname(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> ".";
        false ->
            Clean = xar_strip_trailing_slashes(Path, al_len(Path)),
            N = al_len(Clean),
            Idx = xar_last_slash(Clean, al_wrap((N - 1))),
            case (Idx < 0) of
                true -> ".";
                false -> case (Idx =:= 0) of
                    true -> "/";
                    false -> al_sub(Clean, 0, Idx)
                end
            end
    end.

%% Return the final path component of a POSIX path after stripping trailing slashes.
% -spec xar_basename(any()) -> string().
xar_basename(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> "";
        false ->
            Clean = xar_strip_trailing_slashes(Path, al_len(Path)),
            N = al_len(Clean),
            Idx = xar_last_slash(Clean, al_wrap((N - 1))),
            case (Idx < 0) of
                true -> Clean;
                false -> al_sub(Clean, al_wrap((Idx + 1)), N)
            end
    end.

%% Join a directory and child entry name with a single slash separator.
% -spec xar_path_join(string(), string()) -> string().
xar_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, -1) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Check whether a path is non-empty and starts with '/'.
% -spec xar_abs_path_p(any()) -> boolean().
xar_abs_path_p(P) ->
    ((not (P =:= nil orelse P =:= [])) andalso (al_len(P) > 0) andalso (al_at(P, 0) =:= 47)).

%% Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
% -spec xar_explicit_path(any()) -> any().
xar_explicit_path(P) ->
    case ((P =:= nil orelse P =:= []) orelse
        (al_len(P) =:= 0) orelse
        (xar_last_slash(P, al_wrap((al_len(P) - 1))) >= 0)) of
        true -> P;
        false -> ("./" ++ P)
    end.

%% Test whether a CLI token begins with '-'.
% -spec xar_starts_with_dash_p(any()) -> boolean().
xar_starts_with_dash_p(S) ->
    ((not (S =:= nil orelse S =:= [])) andalso (al_len(S) > 0) andalso (al_at(S, 0) =:= 45)).

%% Compare needle bytes against haystack starting at pos.
% -spec xar_match_at_loop(string(), integer(), string(), integer(), integer()) -> boolean().
xar_match_at_loop(Hay, Pos, Needle, J, Nlen) ->
    case (J >= Nlen) of
        true -> true;
        false -> case (al_at(Hay, al_wrap((Pos + J))) =:= al_at(Needle, J)) of
            true -> xar_match_at_loop(Hay, Pos, Needle, al_wrap((J + 1)), Nlen);
            false -> nil
        end
    end.

%% Return true if needle occurs anywhere inside haystack.
% -spec xar_str_contains_p(any(), any()) -> boolean().
xar_str_contains_p(Hay, Needle) ->
    ((not (Hay =:= nil orelse Hay =:= [])) andalso
        (not (Needle =:= nil orelse Needle =:= [])) andalso
        (string_find(Hay, Needle, 0) >= 0)).

%% Test list membership by structural equality.
% -spec xar_str_list_contains_p(list(A), A) -> boolean().
xar_str_list_contains_p(Xs, Target) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Target) of
            true -> true;
            false -> xar_str_list_contains_p(al_cdr(Xs), Target)
        end
    end.

%% Format a nanosecond duration as milliseconds rounded to one decimal place.
% -spec xar_format_ms(integer()) -> string().
xar_format_ms(DtNs) ->
    SafeDt = case (DtNs < 0) of
        true -> 0;
        false -> DtNs
    end,
    Tenths = al_div((SafeDt + 50000), 100000),
    Whole = al_div(Tenths, 10),
    Frac = al_mod(Tenths, 10),
    (al_str(Whole) ++ "." ++ al_str(Frac)).

%% Lowercase the first character of a parse-lisp error message for consistent formatting.
% -spec xar_lc_first(any()) -> any().
xar_lc_first(Msg) ->
    case (is_list(Msg) andalso (al_len(Msg) > 0)) of
        true -> (string:lowercase(al_sub(Msg, 0, 1)) ++ al_sub(Msg, 1, al_len(Msg)));
        false -> Msg
    end.

%% Split a path into non-empty segments without allocating for repeated slashes.
% -spec xar_split_slashes_loop(string(), integer(), integer(), xar_strlist()) -> xar_strlist().
xar_split_slashes_loop(S, Start, N, Acc) ->
    case (Start >= N) of
        true -> lists:reverse(Acc);
        false ->
            Hit = bytes_find_byte(S, Start, 47),
            case (Hit < 0) of
                true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
                false -> case (Hit =:= Start) of
                    true -> xar_split_slashes_loop(S, al_wrap((Start + 1)), N, Acc);
                    false -> xar_split_slashes_loop(S, al_wrap((Hit + 1)), N, al_cons(al_sub(S, Start, Hit), Acc))
                end
            end
    end.

%% Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments.
xar_split_slashes(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xar_split_slashes_loop(S, 0, al_len(S), nil)
    end.

%% Check whether a segment list contains "." or ".." dot-traversal segments.
xar_has_dot_seg_p(Segs) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false -> case ((al_car(Segs) =:= ".") orelse (al_car(Segs) =:= "..")) of
            true -> true;
            false -> xar_has_dot_seg_p(al_cdr(Segs))
        end
    end.

%% Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
% !caps: (!fs-ro !try)
% -spec xar_try_read_file(string()) -> xar_result().
xar_try_read_file(Path) ->
    R = al_try(fun() -> read_file(Path) end),
    case (al_vec_get_or(R, 0, err) =:= ok) of
        true -> al_cons(true, al_vec_get_or(R, 1, ""));
        false ->
            Ev = al_vec_get_or(R, 1, "read error"),
            al_cons(nil, ("cannot read " ++ Path ++ ": " ++ case is_list(Ev) of
    true -> Ev;
    false -> format_sexp(Ev)
end))
    end.

%% Safely read a regular file via non-blocking mmap-file under xa-try, returning (t . bytes) or (nil . msg).
% !caps: (!fs-ro !try)
% -spec xar_try_mmap_file(string()) -> xar_result().
xar_try_mmap_file(Path) ->
    R = al_try(fun() -> mmap_file(Path) end),
    case (al_vec_get_or(R, 0, err) =:= ok) of
        true -> al_cons(true, al_vec_get_or(R, 1, ""));
        false ->
            Ev = al_vec_get_or(R, 1, "read error"),
            al_cons(nil, ("cannot read " ++ Path ++ ": " ++ case is_list(Ev) of
    true -> Ev;
    false -> format_sexp(Ev)
end))
    end.

%% Read /proc/self/environ once for zero-fork environment lookups, returning (t . buf) or nil.
% !caps: (!fs-ro !try)
xar_load_proc_env() ->
    R = xar_try_read_file("/proc/self/environ"),
    case al_truthy(al_car(R)) of
        true -> R;
        false -> nil
    end.

%% Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
xar_proc_env_find_loop(Buf, Pos, N, Name, Nlen) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Nul = bytes_find_byte(Buf, Pos, 0),
            End = case (Nul < 0) of
                true -> N;
                false -> Nul
            end,
            Elen = al_wrap((End - Pos)),
            case ((Elen > Nlen) andalso
                (al_at(Buf, al_wrap((Pos + Nlen))) =:= 61) andalso
                al_truthy(string_eq_at(Buf, Pos, Name))) of
                true -> al_cons(true, al_sub(Buf, al_wrap((Pos + al_wrap((Nlen + 1)))), End));
                false -> xar_proc_env_find_loop(Buf, al_wrap((End + 1)), N, Name, Nlen)
            end
    end.

%% Look up an environment variable from cached /proc/self/environ bytes, falling back to /bin/sh if procfs is absent.
% !caps: !exec
xar_getenv(ProcEnv, Name) ->
    case (not (ProcEnv =:= nil orelse ProcEnv =:= [])) of
        true ->
            Buf = al_cdr(ProcEnv),
            Hit = xar_proc_env_find_loop(Buf, 0, al_len(Buf), Name, al_len(Name)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> al_cdr(Hit)
            end;
        false ->
            ShCmd = "IFS=' \t\n'; set -f; unset -f '[' test printf 2>/dev/null; case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"",
            Ex = sys_exec(xar_safe_sh_argv(ShCmd, ["_", Name]), ""),
            case (al_nth(0, Ex) =:= 0) of
                true -> al_nth(1, Ex);
                false -> nil
            end
    end.

%% Split a single line on ASCII space/tab into non-empty tokens for /proc/self/status parsing.
xar_split_ws_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(case (I > Start) of
    true -> al_cons(al_sub(S, Start, I), Acc);
    false -> Acc
end);
        false -> case ((al_at(S, I) =:= 32) orelse (al_at(S, I) =:= 9)) of
            true -> xar_split_ws_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_wrap((I + 1)),
                case (I > Start) of
                    true -> al_cons(al_sub(S, Start, I), Acc);
                    false -> Acc
                end
            );
            false -> xar_split_ws_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Parse Uid: and CapEff: lines from /proc/self/status to identify euid and DAC-bypass capabilities.
xar_parse_proc_status_loop(Buf, Pos, N, UidLine, CapLine) ->
    case ((Pos >= N) orelse
        ((not (UidLine =:= nil orelse UidLine =:= [])) andalso
            (not (CapLine =:= nil orelse CapLine =:= [])))) of
        true -> al_cons(UidLine, CapLine);
        false ->
            Nl = bytes_find_byte(Buf, Pos, 10),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Llen = al_wrap((End - Pos)),
            Nxt = case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end,
            case ((UidLine =:= nil orelse UidLine =:= []) andalso
                (Llen >= 4) andalso
                al_truthy(string_eq_at(Buf, Pos, "Uid:"))) of
                true -> xar_parse_proc_status_loop(Buf, Nxt, N, al_sub(Buf, al_wrap((Pos + 4)), End), CapLine);
                false -> case ((CapLine =:= nil orelse CapLine =:= []) andalso
                    (Llen >= 7) andalso
                    al_truthy(string_eq_at(Buf, Pos, "CapEff:"))) of
                    true -> xar_parse_proc_status_loop(Buf, Nxt, N, UidLine, al_sub(Buf, al_wrap((Pos + 7)), End));
                    false -> xar_parse_proc_status_loop(Buf, Nxt, N, UidLine, CapLine)
                end
            end
    end.

%% Read /proc/self/status once and return #(ok uid-str unpriv-p), where unpriv-p guarantees kernel DAC enforces 0700/0600 ownership.
% !caps: (!fs-ro !try)
xar_load_proc_status() ->
    R = xar_try_read_file("/proc/self/status"),
    case al_null(al_car(R)) of
        true -> al_vec([nil, nil, nil]);
        false ->
            Buf = al_cdr(R),
            Parsed = xar_parse_proc_status_loop(Buf, 0, al_len(Buf), nil, nil),
            UidRaw = al_car(Parsed),
            CapRaw = al_cdr(Parsed),
            case ((UidRaw =:= nil orelse UidRaw =:= []) orelse (CapRaw =:= nil orelse CapRaw =:= [])) of
                true -> al_vec([nil, nil, nil]);
                false ->
                    Utoks = xar_split_ws_loop(UidRaw, 0, al_len(UidRaw), 0, nil),
                    CapS = xar_trim(CapRaw),
                    case ((al_len(Utoks) < 4) orelse
                        (not al_truthy(xar_uint_str_p(al_nth(0, Utoks)))) orelse
                        (not al_truthy(xar_uint_str_p(al_nth(1, Utoks)))) orelse
                        (not al_truthy(xar_uint_str_p(al_nth(3, Utoks)))) orelse
                        (not (al_len(CapS) =:= 16)) orelse
                        (not al_truthy(xar_str_all_bytes_loop(CapS, 0, 16, fun xar_hex_char_p/1)))) of
                        true -> al_vec([nil, nil, nil]);
                        false ->
                            Ruid = al_nth(0, Utoks),
                            Euid = al_nth(1, Utoks),
                            Fsuid = al_nth(3, Utoks),
                            LastNib = xar_hex_val(al_at(CapS, 15)),
                            Unpriv = ((Ruid =:= Euid) andalso
                                (Euid =:= Fsuid) andalso
                                (not (Euid =:= "0")) andalso
                                (LastNib >= 0) andalso
                                ((LastNib band 6) =:= 0)),
                            al_vec([true, Euid, Unpriv])
                    end
            end
    end.

%% Skip k single-space-delimited fields starting at pos within [pos, end), returning the start index of the next field or -1.
xar_skip_spaces_loop(Buf, Pos, End, K) ->
    case (K =< 0) of
        true -> Pos;
        false -> case (Pos >= End) of
            true -> -1;
            false -> Sp = bytes_find_byte(Buf, Pos, 32),
            case ((Sp < 0) orelse (Sp >= End)) of
                true -> -1;
                false -> xar_skip_spaces_loop(Buf, al_wrap((Sp + 1)), End, al_wrap((K - 1)))
            end
        end
    end.

%% Parse a non-empty unsigned decimal integer in buf[pos..end) (at most 15 digits), returning nil on invalid bytes.
xar_parse_uint_slice_loop(Buf, I, End, Acc) ->
    case (I >= End) of
        true -> Acc;
        false ->
            C = al_at(Buf, I),
            case ((C >= 48) andalso (C =< 57)) of
                true ->
                    xar_parse_uint_slice_loop(
                        Buf,
                        al_wrap((I + 1)),
                        End,
                        al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48))))
                    );
                false -> nil
            end
    end.

%% Parse an unsigned fixnum decimal integer from buf[pos..end), or return nil if empty, too long, or non-numeric.
xar_parse_uint_slice(Buf, Pos, End) ->
    N = al_wrap((End - Pos)),
    case ((N =< 0) orelse (N > 15)) of
        true -> nil;
        false -> xar_parse_uint_slice_loop(Buf, Pos, End, 0)
    end.

%% Test in-place (zero allocations) whether buf[mp-s..mp-e) is a path-boundary prefix of canonical path p.
xar_mount_prefix_at_p(Buf, MpS, MpE, P, Plen) ->
    Mlen = al_wrap((MpE - MpS)),
    case (Mlen =< 0) of
        true -> nil;
        false -> case ((Mlen =:= 1) andalso (al_at(Buf, MpS) =:= 47)) of
            true -> xar_abs_path_p(P);
            false -> case (Mlen > Plen) of
                true -> nil;
                false -> case (Mlen =:= Plen) of
                    true -> xar_match_at_loop(Buf, MpS, P, 0, Mlen);
                    false -> case (al_at(P, Mlen) =:= 47) of
                        true ->
                            xar_match_at_loop(Buf, MpS, P, 0, Mlen);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Locate the first matching mountinfo separator without accepting any hit past this line.
%% Extract (fstype . super-options) from the same line, or return nil if malformed.
% -spec xar_mountinfo_tail_in_line(string(), integer(), integer()) -> any().
xar_mountinfo_tail_in_line(Buf, Pos, End) ->
    Dash = string_find(Buf, " - ", Pos),
    case ((Dash < 0) orelse (Dash > al_wrap((End - 3)))) of
        true -> nil;
        false ->
            FtS = al_wrap((Dash + 3)),
            Sp1 = bytes_find_byte(Buf, FtS, 32),
            FtE = case ((Sp1 < 0) orelse (Sp1 > End)) of
                true -> End;
                false -> Sp1
            end,
            case (FtE =< FtS) of
                true -> nil;
                false ->
                    Ft = al_sub(Buf, FtS, FtE),
                    SrcS = case (FtE < End) of
                        true -> al_wrap((FtE + 1));
                        false -> End
                    end,
                    Sp2 = case (SrcS < End) of
                        true -> bytes_find_byte(Buf, SrcS, 32);
                        false -> -1
                    end,
                    SbS = case ((Sp2 >= 0) andalso (Sp2 < End)) of
                        true -> al_wrap((Sp2 + 1));
                        false -> End
                    end,
                    SbOpts = case (SbS < End) of
                        true -> al_sub(Buf, SbS, End);
                        false -> ""
                    end,
                    al_cons(Ft, SbOpts)
            end
    end.

%% Collect all /proc/self/mountinfo entries whose mount point is a path-boundary prefix of p, allocating only for matching lines.
%% Returns (t . entries) where each entry is #(mid pid mlen opts fstype sb-opts), or (nil . nil) on malformed matching lines.
xar_mount_collect_loop(Buf, Pos, N, P, Plen, Acc) ->
    case (Pos >= N) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            Nl = bytes_find_byte(Buf, Pos, 10),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Nxt = case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end,
            MpS = xar_skip_spaces_loop(Buf, Pos, End, 4),
            case (MpS < 0) of
                true -> xar_mount_collect_loop(Buf, Nxt, N, P, Plen, Acc);
                false ->
                    MpE = bytes_find_byte(Buf, MpS, 32),
                    case ((MpE < 0) orelse (MpE >= End)) of
                        true -> xar_mount_collect_loop(Buf, Nxt, N, P, Plen, Acc);
                        false -> case (not al_truthy(xar_mount_prefix_at_p(Buf, MpS, MpE, P, Plen))) of
                            true -> xar_mount_collect_loop(Buf, Nxt, N, P, Plen, Acc);
                            false -> Sp0 = bytes_find_byte(Buf, Pos, 32),
                            Sp1 = case ((Sp0 >= 0) andalso (Sp0 < End)) of
                                true -> bytes_find_byte(Buf, al_wrap((Sp0 + 1)), 32);
                                false -> -1
                            end,
                            Mid = case ((Sp0 >= 0) andalso (Sp0 < End)) of
                                true -> xar_parse_uint_slice(Buf, Pos, Sp0);
                                false -> nil
                            end,
                            Pid = case ((Sp1 >= 0) andalso (Sp1 < End)) of
                                true -> xar_parse_uint_slice(Buf, al_wrap((Sp0 + 1)), Sp1);
                                false -> nil
                            end,
                            Bs = bytes_find_byte(Buf, MpS, 92),
                            HasBs = ((Bs >= 0) andalso (Bs < MpE)),
                            OptS = al_wrap((MpE + 1)),
                            OptE0 = bytes_find_byte(Buf, OptS, 32),
                            OptE = case ((OptE0 < 0) orelse (OptE0 > End)) of
                                true -> End;
                                false -> OptE0
                            end,
                            Tail = xar_mountinfo_tail_in_line(Buf, OptE, End),
                            case ((Mid =:= nil orelse Mid =:= []) orelse
                                (Pid =:= nil orelse Pid =:= []) orelse
                                (Tail =:= nil orelse Tail =:= []) orelse
                                al_truthy(HasBs)) of
                                true -> [nil];
                                false ->
                                    xar_mount_collect_loop(
                                        Buf,
                                        Nxt,
                                        N,
                                        P,
                                        Plen,
                                        al_cons(al_vec([Mid, Pid, al_wrap((MpE - MpS)), al_sub(Buf, OptS, OptE), al_car(Tail), al_cdr(Tail)]), Acc)
                                    )
                            end
                        end
                    end
            end
    end.

%% Test whether any collected mount entry has mount ID equal to target-mid.
xar_mount_has_mid_p(Cands, TargetMid) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case (al_at(al_car(Cands), 0) =:= TargetMid) of
            true -> true;
            false -> xar_mount_has_mid_p(al_cdr(Cands), TargetMid)
        end
    end.

%% Find the unique root mount entry (mount point "/" with self-parent or parent outside cands), returning nil if absent or ambiguous.
xar_mount_find_root_loop(Xs, Cands, Root) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Root;
        false ->
            M = al_car(Xs),
            Mid = al_at(M, 0),
            Pid = al_at(M, 1),
            Mlen = al_at(M, 2),
            case ((Mlen =:= 1) andalso ((Pid =:= Mid) orelse (not al_truthy(xar_mount_has_mid_p(Cands, Pid))))) of
                true ->
                    case (not (Root =:= nil orelse Root =:= [])) of
                        true -> nil;
                        false -> xar_mount_find_root_loop(al_cdr(Xs), Cands, M)
                    end;
                false -> xar_mount_find_root_loop(al_cdr(Xs), Cands, Root)
            end
    end.

%% Find a unique stacked over-mount child mounted at the exact same mount point as cur (follow_mount step).
xar_mount_find_same_child_loop(Xs, CurMid, CurMlen, Hit) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (Hit =:= nil orelse Hit =:= []) of
                true -> [none];
                false -> al_cons(ok, Hit)
            end;
        false ->
            M = al_car(Xs),
            case ((al_at(M, 1) =:= CurMid) andalso
                (al_at(M, 2) =:= CurMlen) andalso
                (not (al_at(M, 0) =:= CurMid))) of
                true ->
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> [ambig];
                        false -> xar_mount_find_same_child_loop(al_cdr(Xs), CurMid, CurMlen, M)
                    end;
                false -> xar_mount_find_same_child_loop(al_cdr(Xs), CurMid, CurMlen, Hit)
            end
    end.

%% Find the unique direct child of cur at the shallowest strictly deeper prefix of p (matching Linux VFS left-to-right lookup).
xar_mount_find_shallow_child_loop(Xs, CurMid, CurMlen, Best, BestMlen, Ambig) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Ambig) of
                true -> [ambig];
                false -> case (Best =:= nil orelse Best =:= []) of
                    true -> [none];
                    false -> al_cons(ok, Best)
                end
            end;
        false ->
            M = al_car(Xs),
            Mlen = al_at(M, 2),
            case ((al_at(M, 1) =:= CurMid) andalso (Mlen > CurMlen)) of
                true ->
                    case (Mlen < BestMlen) of
                        true -> xar_mount_find_shallow_child_loop(al_cdr(Xs), CurMid, CurMlen, M, Mlen, nil);
                        false -> case (Mlen =:= BestMlen) of
                            true -> xar_mount_find_shallow_child_loop(al_cdr(Xs), CurMid, CurMlen, Best, BestMlen, true);
                            false -> xar_mount_find_shallow_child_loop(al_cdr(Xs), CurMid, CurMlen, Best, BestMlen, Ambig)
                        end
                    end;
                false -> xar_mount_find_shallow_child_loop(al_cdr(Xs), CurMid, CurMlen, Best, BestMlen, Ambig)
            end
    end.

%% Walk the Linux VFS mount tree from root to the active mount covering p, failing closed on ambiguity or cycles.
xar_mount_walk_loop(Cur, Cands, Steps) ->
    case (Steps > 256) of
        true -> nil;
        false ->
            Same = xar_mount_find_same_child_loop(Cands, al_at(Cur, 0), al_at(Cur, 2), nil),
            case (al_car(Same) =:= ambig) of
                true -> nil;
                false -> case (al_car(Same) =:= ok) of
                    true -> xar_mount_walk_loop(al_cdr(Same), Cands, al_wrap((Steps + 1)));
                    false -> Nxt = xar_mount_find_shallow_child_loop(Cands, al_at(Cur, 0), al_at(Cur, 2), nil, 2147483647, nil),
                    case (al_car(Nxt) =:= ambig) of
                        true -> nil;
                        false -> case (al_car(Nxt) =:= none) of
                            true -> Cur;
                            false -> xar_mount_walk_loop(al_cdr(Nxt), Cands, al_wrap((Steps + 1)))
                        end
                    end
                end
            end
    end.

%% Resolve the active mountinfo entry #(mid pid mlen opts fstype sb-opts) covering canon-path respecting over-mounts, or nil on error.
xar_mount_resolve(MntBuf, CanonPath) ->
    case ((MntBuf =:= nil orelse MntBuf =:= []) orelse
        (not al_truthy(xar_abs_path_p(CanonPath))) orelse
        al_truthy(xar_has_bad_ctrl_p(CanonPath)) orelse
        al_truthy(xar_str_contains_p(CanonPath, " ")) orelse
        al_truthy(xar_str_contains_p(CanonPath, "\\"))) of
        true -> nil;
        false ->
            Col = xar_mount_collect_loop(MntBuf, 0, al_len(MntBuf), CanonPath, al_len(CanonPath), nil),
            case al_null(al_car(Col)) of
                true -> nil;
                false ->
                    Cands = al_cdr(Col),
                    Root = xar_mount_find_root_loop(Cands, Cands, nil),
                    case (Root =:= nil orelse Root =:= []) of
                        true -> nil;
                        false -> xar_mount_walk_loop(Root, Cands, 0)
                    end
            end
    end.

%% Read /proc/self/mountinfo raw bytes once with zero forks for fast on-demand mount lookups.
% !caps: (!fs-ro !try)
xar_load_mountinfo() ->
    R = xar_try_read_file("/proc/self/mountinfo"),
    case al_truthy(al_car(R)) of
        true -> al_cdr(R);
        false -> nil
    end.

%% Check whether a comma-separated mount option string contains an exact option token (e.g. "noexec").
xar_mount_has_opt_loop(Opts, Pos, N, Target, Tlen) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Comma = bytes_find_byte(Opts, Pos, 44),
            End = case (Comma < 0) of
                true -> N;
                false -> Comma
            end,
            Olen = al_wrap((End - Pos)),
            Nxt = case (Comma < 0) of
                true -> N;
                false -> al_wrap((Comma + 1))
            end,
            case ((Olen =:= Tlen) andalso al_truthy(xar_match_at_loop(Opts, Pos, Target, 0, Tlen))) of
                true -> true;
                false -> xar_mount_has_opt_loop(Opts, Nxt, N, Target, Tlen)
            end
    end.

%% Identify standard local Linux filesystems where kernel POSIX DAC strictly enforces mode 0700/0600 ownership.
xar_posix_dac_fstype_p(Ft) ->
    ((Ft =:= "ext4") orelse
        (Ft =:= "btrfs") orelse
        (Ft =:= "xfs") orelse
        (Ft =:= "tmpfs") orelse
        (Ft =:= "ext3") orelse
        (Ft =:= "ext2") orelse
        (Ft =:= "ramfs") orelse
        (Ft =:= "zfs") orelse
        (Ft =:= "f2fs") orelse
        (Ft =:= "jfs") orelse
        (Ft =:= "bcachefs") orelse
        (Ft =:= "reiserfs") orelse
        (Ft =:= "overlay")).

%% Return true only when mountinfo confirms path's active mount resides on a strict POSIX-DAC local filesystem.
xar_posix_dac_mount_p(MntBuf, CanonPath) ->
    Hit = xar_mount_resolve(MntBuf, CanonPath),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> xar_posix_dac_fstype_p(al_at(Hit, 4))
    end.

%% Return true only when mountinfo confirms path's active mount does not carry the noexec option.
xar_mount_exec_ok_p(MntBuf, CanonPath) ->
    Hit = xar_mount_resolve(MntBuf, CanonPath),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false ->
            Opts = al_at(Hit, 3),
            SbOpts = al_at(Hit, 5),
            ((not al_truthy(xar_mount_has_opt_loop(Opts, 0, al_len(Opts), "noexec", 6))) andalso
                (not al_truthy(xar_mount_has_opt_loop(SbOpts, 0, al_len(SbOpts), "noexec", 6))))
    end.

%% Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG).
xar_reg_stat_p(St) ->
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        ((al_nth(2, St) band 61440) =:= 32768)).

%% Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR).
xar_dir_stat_p(St) ->
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_null(al_nth(3, St))) andalso
        ((al_nth(2, St) band 61440) =:= 16384)).

%% Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK).
xar_symlink_stat_p(St) ->
    ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960)).

%% Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so runner checks print clean diagnostics.
% !caps: (!fs-ro !try)
% -spec xar_try_stat(string()) -> any().
xar_try_stat(Path) ->
    R = al_try(fun() -> sys_stat(Path) end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
% !caps: (!fs-ro !try)
% -spec xar_try_lstat(string()) -> any().
xar_try_lstat(Path) ->
    R = al_try(fun() -> sys_lstat(Path) end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Check via sys-stat that a path exists and is a regular file (S_IFREG).
% !caps: (!fs-ro !try)
% -spec xar_regular_file_p(string()) -> boolean().
xar_regular_file_p(Path) ->
    xar_reg_stat_p(xar_try_stat(Path)).

%% Check via sys-stat that a path exists and is a directory.
% !caps: (!fs-ro !try)
% -spec xar_dir_p(string()) -> boolean().
xar_dir_p(Path) ->
    xar_dir_stat_p(xar_try_stat(Path)).

%% Check via sys-stat that a non-directory path has at least one execute permission bit.
% !caps: (!fs-ro !try)
% -spec xar_executable_p(string()) -> boolean().
xar_executable_p(Path) ->
    St = xar_try_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Verify via sanitized shell test -x that the current user actually has execute permission on path.
% !caps: !exec
% -spec xar_exec_ok_slow_p(string()) -> boolean().
xar_exec_ok_slow_p(Path) ->
    (al_nth(0, sys_exec(
    xar_safe_sh_argv("IFS=' \t\n'; set -f; unset -f '[' test 2>/dev/null; [ -x \"$1\" ]", ["_", Path]),
    ""
)) =:= 0).

%% Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount.
% !caps: (!fs-ro !exec !try)
% -spec xar_exec_ok_p(string(), any()) -> boolean().
xar_exec_ok_p(Path, Mnts) ->
    St = xar_try_stat(Path),
    case (not al_truthy(xar_reg_stat_p(St))) of
        true -> nil;
        false -> case ((al_nth(2, St) band 73) =:= 0) of
            true -> nil;
            false -> case ((al_nth(2, St) band 73) =:= 73) of
                true -> Rp = xar_realpath(Path),
                case ((not (Rp =:= nil orelse Rp =:= [])) andalso al_truthy(xar_mount_exec_ok_p(Mnts, Rp))) of
                    true -> true;
                    false -> xar_exec_ok_slow_p(Path)
                end;
                false -> xar_exec_ok_slow_p(Path)
            end
        end
    end.

%% Read physical current working directory via sys-getcwd under xa-try, returning nil on error.
% !caps: (!fs-ro !try)
% -spec xar_try_getcwd() -> any().
xar_try_getcwd() ->
    R = al_try(fun() -> sys_getcwd() end),
    case ((al_vec_get_or(R, 0, err) =:= ok) andalso al_truthy(xar_abs_path_p(al_vec_get_or(R, 1, nil)))) of
        true -> al_vec_get_or(R, 1, nil);
        false -> nil
    end.

%% Iteratively resolve path segments from root '/', enforcing intermediate directory existence, trailing-slash directory semantics, and following symlinks up to 40 hops.
% !caps: (!fs-ro !try)
% -spec xar_realpath_loop(string(), xar_strlist(), integer(), boolean()) -> any().
xar_realpath_loop(Cur, Segs, Hops, WantDir) ->
    case (Hops > 40) of
        true -> nil;
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> case (al_truthy(WantDir) andalso (not al_truthy(xar_dir_stat_p(xar_try_lstat(Cur))))) of
                true -> nil;
                false -> Cur
            end;
            false -> Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xar_realpath_loop(Cur, Rem, Hops, WantDir);
                false -> case (Seg =:= "..") of
                    true -> case (not al_truthy(xar_dir_stat_p(xar_try_lstat(Cur)))) of
                        true -> nil;
                        false -> xar_realpath_loop(xar_dirname(Cur), Rem, Hops, WantDir)
                    end;
                    false -> Next = xar_path_join(Cur, Seg),
                    St = xar_try_lstat(Next),
                    case al_truthy(xar_symlink_stat_p(St)) of
                        true -> Tgt = sys_readlink(Next),
                        case ((Tgt =:= nil orelse Tgt =:= []) orelse
                            (al_len(Tgt) =:= 0) orelse
                            al_truthy(xar_has_bad_ctrl_p(Tgt))) of
                            true -> nil;
                            false ->
                                Ttrail = ((al_len(Tgt) > 1) andalso (al_at(Tgt, al_wrap((al_len(Tgt) - 1))) =:= 47)),
                                Nwant = case (Rem =:= nil orelse Rem =:= []) of
                                    true -> case WantDir of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ttrail end;
                                    false -> WantDir
                                end,
                                Tsegs = xar_split_slashes(Tgt),
                                case al_truthy(xar_abs_path_p(Tgt)) of
                                    true -> xar_realpath_loop("/", (Tsegs ++ Rem), al_wrap((Hops + 1)), Nwant);
                                    false -> xar_realpath_loop(Cur, (Tsegs ++ Rem), al_wrap((Hops + 1)), Nwant)
                                end
                        end;
                        false -> case (Rem =:= nil orelse Rem =:= []) of
                            true -> case (al_truthy(WantDir) andalso (not al_truthy(xar_dir_stat_p(St)))) of
                                true -> nil;
                                false -> Next
                            end;
                            false -> case al_truthy(xar_dir_stat_p(St)) of
                                true -> xar_realpath_loop(Next, Rem, Hops, WantDir);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Resolve canonical absolute path with zero subprocess forks using sys-getcwd, sys-lstat, and sys-readlink.
% !caps: (!fs-ro !try)
% -spec xar_realpath(any()) -> any().
xar_realpath(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xar_has_bad_ctrl_p(Path))) of
        true -> nil;
        false ->
            WantDir = ((al_len(Path) > 1) andalso (al_at(Path, al_wrap((al_len(Path) - 1))) =:= 47)),
            case al_truthy(xar_abs_path_p(Path)) of
                true -> xar_realpath_loop("/", xar_split_slashes(Path), 0, WantDir);
                false ->
                    Cwd = xar_try_getcwd(),
                    case (Cwd =:= nil orelse Cwd =:= []) of
                        true -> nil;
                        false -> xar_realpath_loop("/", xar_split_slashes(xar_path_join(Cwd, Path)), 0, WantDir)
                    end
            end
    end.

%% Return POSIX logical CWD ($PWD when valid existing directory resolving to physical CWD, else sys-getcwd) with zero forks.
% !caps: (!fs-ro !exec !try)
% -spec xar_logical_cwd(any()) -> any().
xar_logical_cwd(ProcEnv) ->
    Phys = xar_try_getcwd(),
    case (Phys =:= nil orelse Phys =:= []) of
        true -> nil;
        false ->
            PwdRaw = xar_getenv(ProcEnv, "PWD"),
            case ((not (PwdRaw =:= nil orelse PwdRaw =:= [])) andalso
                al_truthy(xar_abs_path_p(PwdRaw)) andalso
                (not al_truthy(xar_has_bad_ctrl_p(PwdRaw)))) of
                true ->
                    PwdClean = xar_strip_trailing_slashes(PwdRaw, al_len(PwdRaw)),
                    case ((not al_truthy(xar_has_dot_seg_p(xar_split_slashes(PwdClean)))) andalso
                        al_truthy(xar_dir_p(PwdClean)) andalso
                        (xar_realpath(PwdClean) =:= Phys)) of
                        true -> PwdClean;
                        false -> Phys
                    end;
                false -> Phys
            end
    end.

%% Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
% !caps: (!fs-ro !try)
% -spec xar_walk_abs_symlink_stack(xar_strlist(), xar_strlist()) -> any().
xar_walk_abs_symlink_stack(Segs, Stk) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false ->
            Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xar_walk_abs_symlink_stack(Rem, Stk);
                false -> case (Seg =:= "..") of
                    true -> xar_walk_abs_symlink_stack(
                        Rem,
                        case (Stk =:= nil orelse Stk =:= []) of
                            true -> nil;
                            false -> al_cdr(Stk)
                        end
                    );
                    false -> Next = case (Stk =:= nil orelse Stk =:= []) of
                        true -> ("/" ++ Seg);
                        false -> (al_car(Stk) ++ "/" ++ Seg)
                    end,
                    St = xar_try_lstat(Next),
                    case al_truthy(xar_symlink_stat_p(St)) of
                        true ->
                            Os = case (Stk =:= nil orelse Stk =:= []) of
                                true -> xar_apple_os_symlink_target(Next);
                                false -> nil
                            end,
                            case (Os =:= nil orelse Os =:= []) of
                                true -> Next;
                                false -> xar_walk_abs_symlink_stack(Rem, [Os, "/private"])
                            end;
                        false -> xar_walk_abs_symlink_stack(Rem, al_cons(Next, Stk))
                    end
                end
            end
    end.

%% Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
% !caps: (!fs-ro !try)
% -spec xar_walk_rel_symlink_stack(xar_strlist(), any()) -> any().
xar_walk_rel_symlink_stack(Segs, Stk) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false ->
            Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xar_walk_rel_symlink_stack(Rem, Stk);
                false -> case (Seg =:= "..") of
                    true -> case ((not (Stk =:= nil orelse Stk =:= [])) andalso (not (al_car(al_car(Stk)) =:= ".."))) of
                        true -> xar_walk_rel_symlink_stack(Rem, al_cdr(Stk));
                        false ->
                            Next = case (Stk =:= nil orelse Stk =:= []) of
                                true -> "..";
                                false -> (al_cdr(al_car(Stk)) ++ "/..")
                            end,
                            xar_walk_rel_symlink_stack(Rem, al_cons(al_cons("..", Next), Stk))
                    end;
                    false -> Next_1 = case (Stk =:= nil orelse Stk =:= []) of
                        true -> Seg;
                        false -> (al_cdr(al_car(Stk)) ++ "/" ++ Seg)
                    end,
                    St = xar_try_lstat(Next_1),
                    case al_truthy(xar_symlink_stat_p(St)) of
                        true -> Next_1;
                        false -> xar_walk_rel_symlink_stack(Rem, al_cons(al_cons(Seg, Next_1), Stk))
                    end
                end
            end
    end.

%% Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
% !caps: (!fs-ro !try)
% -spec xar_check_abs_symlink_hit(string()) -> any().
xar_check_abs_symlink_hit(AbsPath) ->
    xar_walk_abs_symlink_stack(xar_split_slashes(AbsPath), nil).

%% Check every incrementally-pushed prefix of a relative path without prepending $PWD.
% !caps: (!fs-ro !try)
% -spec xar_check_rel_symlink_hit(string()) -> any().
xar_check_rel_symlink_hit(RelPath) ->
    xar_walk_rel_symlink_stack(xar_split_slashes(RelPath), nil).

%% Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
% !caps: (!fs-ro !try)
% -spec xar_mod_path_symlink_hit(any()) -> any().
xar_mod_path_symlink_hit(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xar_has_bad_ctrl_p(Path)) of
            true -> Path;
            false -> Clean = xar_strip_trailing_slashes(Path, al_len(Path)),
            case al_truthy(xar_abs_path_p(Clean)) of
                true -> xar_check_abs_symlink_hit(Clean);
                false -> xar_check_rel_symlink_hit(Clean)
            end
        end
    end.

%% Walk every prefix component of a writable cache path (expanding logical $PWD for relative paths) via sys-lstat and return the first symlink found.
% !caps: (!fs-ro !exec !try)
% -spec xar_path_symlink_hit(any(), any()) -> any().
xar_path_symlink_hit(Path, ProcEnv) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xar_has_bad_ctrl_p(Path)) of
            true -> Path;
            false -> Clean = xar_strip_trailing_slashes(Path, al_len(Path)),
            case al_truthy(xar_abs_path_p(Clean)) of
                true -> xar_check_abs_symlink_hit(Clean);
                false ->
                    Lcwd = xar_logical_cwd(ProcEnv),
                    case (Lcwd =:= nil orelse Lcwd =:= []) of
                        true -> Path;
                        false -> xar_check_abs_symlink_hit(xar_path_join(Lcwd, Clean))
                    end
            end
        end
    end.

%% Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe; without /proc
%% (macOS) fall back to argv0 when absolute or containing '/' (`build/alien-run`, canonicalized against the CWD).
% !caps: (!fs-ro !try)
% -spec xar_real_self_exe(string()) -> string().
xar_real_self_exe(Argv0) ->
    Lnk = sys_readlink("/proc/self/exe"),
    case ((not (Lnk =:= nil orelse Lnk =:= [])) andalso
        (al_len(Lnk) > 1) andalso
        al_truthy(xar_abs_path_p(Lnk))) of
        true -> Lnk;
        false -> case al_truthy(xar_abs_path_p(Argv0)) of
            true -> Rp = xar_realpath(Argv0),
            case (not (Rp =:= nil orelse Rp =:= [])) of
                true -> Rp;
                false -> Argv0
            end;
            false -> case ((al_len(Argv0) > 0) andalso (string_find(Argv0, "/", 0) >= 0)) of
                true -> Rp_1 = xar_realpath(Argv0),
                case (is_list(Rp_1) andalso al_truthy(xar_abs_path_p(Rp_1))) of
                    true -> Rp_1;
                    false -> ""
                end;
                false -> ""
            end
        end
    end.

%% Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
%% every macOS install ships is a regular file, so every Linux code path stays unchanged.
% !caps: (!fs-ro !try)
% -spec xar_host_is_macos_p() -> boolean().
xar_host_is_macos_p() ->
    case al_null(xar_try_lstat("/proc/self")) of
        true ->
            xar_regular_file_p("/System/Library/CoreServices/SystemVersion.plist");
        false -> nil
    end.

%% Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
%% on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
% !caps: (!fs-ro !try)
% -spec xar_apple_os_symlink_target(string()) -> any().
xar_apple_os_symlink_target(P) ->
    case (((P =:= "/tmp") orelse (P =:= "/var")) andalso al_truthy(xar_host_is_macos_p())) of
        true ->
            R = al_try(fun() -> sys_readlink(P) end),
            Tg = case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> nil
            end,
            Phys = ("/private" ++ P),
            case (is_list(Tg) andalso
                ((Tg =:= ("private" ++ P)) orelse (Tg =:= Phys)) andalso
                (not al_truthy(xar_symlink_stat_p(xar_try_lstat("/private")))) andalso
                (not al_truthy(xar_symlink_stat_p(xar_try_lstat(Phys)))) andalso
                al_truthy(xar_dir_p(Phys))) of
                true -> Phys;
                false -> nil
            end;
        false -> nil
    end.

%% POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
%% runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
%% clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
%% mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
% -spec xar_sh_portable_fns() -> string().
xar_sh_portable_fns() ->
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ".

%% Return the canonical directory containing the running executable, or "" when unknown.
% !caps: (!fs-ro !try)
% -spec xar_real_self_dir(string()) -> string().
xar_real_self_dir(Argv0) ->
    Exe = xar_real_self_exe(Argv0),
    case al_truthy(xar_abs_path_p(Exe)) of
        true -> xar_dirname(Exe);
        false -> ""
    end.

%% POSIX shell trust predicates for PATH tool discovery (matching tools/xa_cli.aln plus non-UPG group-write and
%% intermediate symlink-hop checks): unsets shadow functions incl. '['/true, skips empty/relative/dot PATH entries,
%% verifies owner under $HOME, and rejects world/untrusted-group writable hits, intermediate symlink dirs, and ancestors.
% -spec xar_sh_trust_fns() -> string().
xar_sh_trust_fns() ->
    "IFS=' \t\n'; set -f; unset -f '[' test true ls id getent readlink printf 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_uw() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; under_home() { case \"${HOME-}\" in /*) ;; *) return 1;; esac; h=\"${HOME-}\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || :); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || :); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chain_ok() { _p=\"$1\"; _hops=0; while :; do case \"$_p\" in /*) ;; *) return 1;; esac; _cur=\"/\"; _rem=\"${_p#/}\"; while [ -n \"$_rem\" ]; do _seg=\"${_rem%%/*}\"; if [ \"$_seg\" = \"$_rem\" ]; then _rem=\"\"; else _rem=\"${_rem#*/}\"; fi; anc_ok \"$_cur\" || return 1; case \"$_seg\" in ''|.) continue;; ..) if [ \"$_cur\" != \"/\" ]; then _cur=\"${_cur%/*}\"; [ -n \"$_cur\" ] || _cur=\"/\"; fi; continue;; esac; if [ \"$_cur\" = \"/\" ]; then _nxt=\"/$_seg\"; else _nxt=\"$_cur/$_seg\"; fi; if [ -L \"$_nxt\" ]; then no_uw \"$_cur\" || return 1; if under_home \"$_cur\"; then chk \"$_cur\" || return 1; fi; _hops=$((_hops + 1)); [ \"$_hops\" -le 40 ] || return 1; _tgt=$(PATH=/usr/bin:/bin readlink -- \"$_nxt\" 2>/dev/null) || return 1; [ -n \"$_tgt\" ] || return 1; case \"$_tgt\" in /*) _p=\"$_tgt\";; *) if [ \"$_cur\" = \"/\" ]; then _p=\"/$_tgt\"; else _p=\"$_cur/$_tgt\"; fi;; esac; if [ -n \"$_rem\" ]; then _p=\"$_p/$_rem\"; fi; continue 2; fi; _cur=\"$_nxt\"; done; return 0; done; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; chain_ok \"$1\" || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_uw \"$hd\" && no_uw \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_uw \"$rhd\" && no_uw \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _nl='\n'; _ifs=\"$IFS\"; IFS=:; set -f; for _d in ${PATH-}; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d\" in *\"$_nl\"*) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; while [ \"${#_d}\" -gt 1 ]; do case \"$_d\" in */) _d=\"${_d%/}\";; *) break;; esac; done; if [ \"$_d\" = / ]; then _p=\"/$1\"; else _p=\"$_d/$1\"; fi; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )".

%% Resolve a bare binary name on trusted absolute PATH entries, skipping empty/relative/dot entries and verifying owner/permissions.
% !caps: (!fs-ro !exec !try)
% -spec xar_which(string()) -> any().
xar_which(Name) ->
    case ((al_len(Name) =:= 0) orelse
        (Name =:= ".") orelse
        (Name =:= "..") orelse
        (bytes_find_byte(Name, 0, 47) >= 0) orelse
        al_truthy(xar_has_bad_ctrl_p(Name))) of
        true -> nil;
        false ->
            Ex = sys_exec(
                [
                    "/usr/bin/env",
                    "-u",
                    "SHELLOPTS",
                    "-u",
                    "BASHOPTS",
                    "/bin/sh",
                    "-c",
                    (xar_sh_trust_fns() ++ "; case \"$1\" in ''|.|..|*/*) exit 1;; esac; path_hit \"$1\""),
                    "_",
                    Name
                ],
                ""
            ),
            Rc = al_nth(0, Ex),
            Out = xar_strip_one_nl(al_nth(1, Ex)),
            case ((Rc =:= 0) andalso
                al_truthy(xar_abs_path_p(Out)) andalso
                (not al_truthy(xar_has_bad_ctrl_p(Out))) andalso
                al_truthy(xar_regular_file_p(Out)) andalso
                al_truthy(xar_executable_p(Out))) of
                true -> Out;
                false -> nil
            end
    end.

%% Join candidate binary names onto an absolute directory path for sibling probing.
% -spec xar_join_abs_all(string(), xar_strlist(), xar_strlist()) -> xar_strlist().
xar_join_abs_all(Dir, Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = case al_truthy(xar_abs_path_p(Dir)) of
                true -> xar_path_join(Dir, al_car(Names));
                false -> ""
            end,
            xar_join_abs_all(Dir, al_cdr(Names), al_cons(P, Acc))
    end.

%% Return the first regular, executable path from a candidate list, canonicalizing hits via zero-fork xar-realpath.
% !caps: (!fs-ro !exec !try)
% -spec xar_probe_exec(xar_strlist(), any()) -> any().
xar_probe_exec(Paths, Mnts) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            P = al_car(Paths),
            case ((not (P =:= nil orelse P =:= [])) andalso
                (al_len(P) > 0) andalso
                al_truthy(xar_exec_ok_p(P, Mnts))) of
                true ->
                    Rp = xar_realpath(P),
                    case (not (Rp =:= nil orelse Rp =:= [])) of
                        true -> Rp;
                        false -> P
                    end;
                false -> xar_probe_exec(al_cdr(Paths), Mnts)
            end
    end.

%% Search candidate binary names on trusted PATH and return the first hit.
% !caps: (!fs-ro !exec !try)
% -spec xar_which_first(xar_strlist()) -> any().
xar_which_first(Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Hit = xar_which(al_car(Names)),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> xar_which_first(al_cdr(Names))
            end
    end.

%% Resolve an explicit or auto-discovered helper binary (sibling of self or trusted PATH; never untrusted CWD).
% !caps: (!fs-ro !exec !try)
% -spec xar_resolve_tool(any(), string(), xar_strlist(), string(), string(), any()) -> xar_result().
xar_resolve_tool(Explicit, SelfDir, Names, Label, Flag, Mnts) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true ->
            case ((al_len(Explicit) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(Explicit))) of
                true -> al_cons(nil, (Label ++ " binary path is invalid"));
                false -> Ep = xar_explicit_path(Explicit),
                case (not al_truthy(xar_regular_file_p(Ep))) of
                    true -> al_cons(nil, (Label ++ " binary not found: " ++ Explicit));
                    false -> case (not al_truthy(xar_exec_ok_p(Ep, Mnts))) of
                        true -> al_cons(nil, (Label ++ " binary is not executable: " ++ Explicit));
                        false -> Rp = xar_realpath(Ep),
                        al_cons(true, case (not (Rp =:= nil orelse Rp =:= [])) of
    true -> Rp;
    false -> Ep
end)
                    end
                end
            end;
        false ->
            Sib = xar_probe_exec(xar_join_abs_all(SelfDir, Names, nil), Mnts),
            case (not (Sib =:= nil orelse Sib =:= [])) of
                true -> al_cons(true, Sib);
                false ->
                    Wh = xar_which_first(Names),
                    case (not (Wh =:= nil orelse Wh =:= [])) of
                        true -> al_cons(true, Wh);
                        false -> al_cons(nil, ("no native " ++ al_list_head_or(Names, Label) ++ " found (pass " ++ Flag ++ " <path> or run 'make all')"))
                    end
            end
    end.

%% Detect the Alien repository root strictly from the runner's or CLI's own build/ parent directory (never untrusted CWD).
% !caps: (!fs-ro !try)
% -spec xar_detect_repo_root(string(), string()) -> any().
xar_detect_repo_root(SelfDir, CliPath) ->
    SelfParent = case (al_truthy(xar_abs_path_p(SelfDir)) andalso (xar_basename(SelfDir) =:= "build")) of
        true -> xar_dirname(SelfDir);
        false -> nil
    end,
    CliDir = case al_truthy(xar_abs_path_p(CliPath)) of
        true -> xar_dirname(CliPath);
        false -> ""
    end,
    CliParent = case (al_truthy(xar_abs_path_p(CliDir)) andalso (xar_basename(CliDir) =:= "build")) of
        true -> xar_dirname(CliDir);
        false -> nil
    end,
    case ((not (SelfParent =:= nil orelse SelfParent =:= [])) andalso al_truthy(xar_dir_p(SelfParent))) of
        true -> SelfParent;
        false -> case ((not (CliParent =:= nil orelse CliParent =:= [])) andalso al_truthy(xar_dir_p(CliParent))) of
            true -> CliParent;
            false -> nil
        end
    end.

%% Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
% !caps: (!fs-ro !try)
% -spec xar_resolve_lib_dir(any(), any()) -> xar_result().
xar_resolve_lib_dir(Explicit, RepoRoot) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true -> case ((al_len(Explicit) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(Explicit))) of
            true -> al_cons(nil, ("--lib-dir is invalid: " ++ Explicit));
            false -> Shit = xar_mod_path_symlink_hit(Explicit),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> al_cons(nil, ("Security error: refusing symlinked --lib-dir path: " ++ Shit));
                false -> case (not al_truthy(xar_dir_p(Explicit))) of
                    true -> al_cons(nil, ("--lib-dir is not an existing directory: " ++ Explicit));
                    false -> al_cons(true, Explicit)
                end
            end
        end;
        false -> case (RepoRoot =:= nil orelse RepoRoot =:= []) of
            true -> [true];
            false -> Cand = xar_path_join(RepoRoot, "lib"),
            case (al_truthy(xar_dir_p(Cand)) andalso al_null(xar_mod_path_symlink_hit(Cand))) of
                true -> al_cons(true, Cand);
                false -> [true]
            end
        end
    end.

%% Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
% !caps: !exec
% -spec xar_mktemp_dir(string()) -> xar_result().
xar_mktemp_dir(Pfx) ->
    Ex = sys_exec(
        xar_safe_sh_argv(
            "IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"",
            ["_", Pfx]
        ),
        ""
    ),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    case ((Rc =:= 0) andalso (al_len(Out) > 0) andalso (not al_truthy(xar_has_bad_ctrl_p(Out)))) of
        true -> al_cons(true, Out);
        false -> al_cons(nil, "failed to create private temporary directory")
    end.

%% Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
% !caps: !exec
% -spec xar_mktemp_dir_in(string(), string()) -> xar_result().
xar_mktemp_dir_in(Parent, Pfx) ->
    Ex = sys_exec(
        xar_safe_sh_argv(
            "IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"",
            ["_", Parent, Pfx]
        ),
        ""
    ),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    case ((Rc =:= 0) andalso (al_len(Out) > 0) andalso (not al_truthy(xar_has_bad_ctrl_p(Out)))) of
        true -> al_cons(true, Out);
        false -> al_cons(nil, "failed to create staging directory in cache")
    end.

%% Recursively delete a temporary directory created by alien-run.
% !caps: !exec
% -spec xar_rm_temp_dir(any()) -> any().
xar_rm_temp_dir(Dir) ->
    case ((not (Dir =:= nil orelse Dir =:= [])) andalso (al_len(Dir) > 0)) of
        true ->
            _ = sys_exec(["rm", "-rf", "--", Dir], ""),
            nil;
        false -> nil
    end.

%% Decode an ASCII hexadecimal byte ('0'-'9', 'a'-'f', 'A'-'F') into 0..15, or -1 if invalid.
% -spec xar_hex_val_ci(integer()) -> integer().
xar_hex_val_ci(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 97) andalso (C =< 102)) of
            true -> al_wrap((C - 87));
            false -> case ((C >= 65) andalso (C =< 70)) of
                true -> al_wrap((C - 55));
                false -> -1
            end
        end
    end.

%% Tail-recursively parse a non-empty hexadecimal unsigned integer string (at most 14 digits), returning nil on invalid bytes.
% -spec xar_parse_hex_uint_loop(string(), integer(), integer(), integer()) -> any().
xar_parse_hex_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            V = xar_hex_val_ci(al_at(S, I)),
            case (V < 0) of
                true -> nil;
                false -> xar_parse_hex_uint_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc bsl 4)) + V)))
            end
    end.

%% Parse a non-empty ASCII hexadecimal unsigned integer (e.g. stat %f mode), returning nil on malformed input.
% -spec xar_parse_hex_uint(any()) -> any().
xar_parse_hex_uint(S) ->
    N = case is_list(S) of
        true -> al_len(S);
        false -> 0
    end,
    case ((N =:= 0) orelse (N > 14)) of
        true -> nil;
        false -> xar_parse_hex_uint_loop(S, 0, N, 0)
    end.

%% Split on a single byte, preserving empty fields (or omitting the last empty field for lines).
% -spec xar_split_byte_loop(string(), integer(), integer(), integer(), boolean(), xar_strlist()) -> xar_strlist().
xar_split_byte_loop(S, Start, N, Sep, OmitFinalEmpty, Acc) ->
    case (Start >= N) of
        true ->
            lists:reverse(case al_truthy(OmitFinalEmpty) of
    true -> Acc;
    false -> al_cons("", Acc)
end);
        false ->
            Hit = bytes_find_byte(S, Start, Sep),
            case (Hit < 0) of
                true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
                false ->
                    xar_split_byte_loop(
                        S,
                        al_wrap((Hit + 1)),
                        N,
                        Sep,
                        OmitFinalEmpty,
                        al_cons(al_sub(S, Start, Hit), Acc)
                    )
            end
    end.

%% Parse one pipe-delimited stat line (%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z) into #(mode-int uid-str nlink-str fp-str), or nil.
% -spec xar_parse_stat_rec(string()) -> any().
xar_parse_stat_rec(Line) ->
    Fs = xar_split_byte_loop(Line, 0, al_len(Line), 124, nil, nil),
    case (not (al_len(Fs) =:= 10)) of
        true -> nil;
        false ->
            ModeS = al_nth(0, Fs),
            UidS = al_nth(1, Fs),
            NlinkS = al_nth(2, Fs),
            DevS = al_nth(3, Fs),
            InoS = al_nth(4, Fs),
            SzS = al_nth(5, Fs),
            MtS = al_nth(6, Fs),
            CtS = al_nth(7, Fs),
            MnsS = al_nth(8, Fs),
            CnsS = al_nth(9, Fs),
            ModeI = xar_parse_hex_uint(ModeS),
            case ((ModeI =:= nil orelse ModeI =:= []) orelse
                (not al_truthy(xar_uint_str_p(UidS))) orelse
                (not al_truthy(xar_uint_str_p(NlinkS))) orelse
                (not al_truthy(xar_uint_str_p(DevS))) orelse
                (not al_truthy(xar_uint_str_p(InoS))) orelse
                (not al_truthy(xar_uint_str_p(SzS))) orelse
                (al_len(MtS) =:= 0) orelse
                (al_len(CtS) =:= 0) orelse
                (al_len(MnsS) =:= 0) orelse
                (al_len(CnsS) =:= 0)) of
                true -> nil;
                false ->
                    al_vec([
                        ModeI,
                        UidS,
                        NlinkS,
                        (DevS ++ ":" ++ InoS ++ ":" ++ SzS ++ ":" ++ MtS ++ ":" ++ CtS ++ ":" ++ MnsS ++ ":" ++ CnsS ++ ":" ++ ModeS)
                    ])
            end
    end.

%% Parse a list of stat output lines into parsed records, returning nil if any line is malformed.
% -spec xar_parse_stat_lines_loop(xar_strlist(), any()) -> any().
xar_parse_stat_lines_loop(Lines, Acc) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Rec = xar_parse_stat_rec(al_car(Lines)),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> xar_parse_stat_lines_loop(al_cdr(Lines), al_cons(Rec, Acc))
            end
    end.

%% Query authoritative kernel stat metadata (mode/uid/nlink/dev/ino/size/mtime/ctime) for paths in one direct stat call (no shell).
%% macOS BSD stat prints the same ten fields via `stat [-L] -f` (%Xp hex mode, %l nlink, %z size, %m/%c and %Sm/%Sc).
% !caps: (!fs-ro !exec !try)
% -spec xar_stat_batch(boolean(), xar_strlist()) -> xar_result().
xar_stat_batch(FollowP, Paths) ->
    Bsd = xar_host_is_macos_p(),
    Flags = case al_truthy(Bsd) of
        true -> case al_truthy(FollowP) of
            true -> ["-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"];
            false -> ["-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
        end;
        false -> [
            case al_truthy(FollowP) of
                true -> "-Lc";
                false -> "-c"
            end,
            "%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z"
        ]
    end,
    Cmd = al_cons("stat", (Flags ++ al_cons("--", Paths))),
    Ex = sys_exec(Cmd, ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    case (not (Rc =:= 0)) of
        true -> al_cons(nil, "stat failed");
        false ->
            Lines = xar_split_byte_loop(Out, 0, al_len(Out), 10, true, nil),
            Recs = case (al_len(Lines) =:= al_len(Paths)) of
                true -> xar_parse_stat_lines_loop(Lines, nil);
                false -> nil
            end,
            case (Recs =:= nil orelse Recs =:= []) of
                true -> al_cons(nil, "unexpected stat output");
                false -> al_cons(true, Recs)
            end
    end.

%% Verify that a stat record is a non-symlink mode-0700 directory owned by uid-str.
% -spec xar_stat_rec_dir_0700_p(any(), string()) -> boolean().
xar_stat_rec_dir_0700_p(Rec, UidStr) ->
    ((not (Rec =:= nil orelse Rec =:= [])) andalso
        ((al_at(Rec, 0) band 61440) =:= 16384) andalso
        ((al_at(Rec, 0) band 4095) =:= 448) andalso
        (al_at(Rec, 1) =:= UidStr)).

%% Verify that a stat record is a non-symlink regular file with exact permission bits, owner uid-str, and nlink == 1.
% -spec xar_stat_rec_reg_p(any(), string(), integer()) -> boolean().
xar_stat_rec_reg_p(Rec, UidStr, WantMode) ->
    ((not (Rec =:= nil orelse Rec =:= [])) andalso
        ((al_at(Rec, 0) band 61440) =:= 32768) andalso
        ((al_at(Rec, 0) band 4095) =:= WantMode) andalso
        (al_at(Rec, 1) =:= UidStr) andalso
        (al_at(Rec, 2) =:= "1")).

%% Verify that a stat record is a non-symlink regular file (S_IFREG).
% -spec xar_stat_rec_any_reg_p(any()) -> boolean().
xar_stat_rec_any_reg_p(Rec) ->
    ((not (Rec =:= nil orelse Rec =:= [])) andalso ((al_at(Rec, 0) band 61440) =:= 32768)).

%% Compute authoritative stat fingerprints (canonical-path:dev:ino:size:mtime:ctime:mode) for compiler and CLI binaries.
% !caps: (!fs-ro !exec !try)
% -spec xar_stat_fingerprint(string(), string()) -> xar_result().
xar_stat_fingerprint(Compiler, Cli) ->
    Rp1 = xar_realpath(Compiler),
    Rp2 = xar_realpath(Cli),
    P1 = case (not (Rp1 =:= nil orelse Rp1 =:= [])) of
        true -> Rp1;
        false -> Compiler
    end,
    P2 = case (not (Rp2 =:= nil orelse Rp2 =:= [])) of
        true -> Rp2;
        false -> Cli
    end,
    Sr = xar_stat_batch(true, [Compiler, Cli]),
    case al_null(al_car(Sr)) of
        true -> al_cons(nil, "failed to stat compiler/CLI binaries for cache fingerprint");
        false ->
            Recs = al_cdr(Sr),
            R1 = al_nth(0, Recs),
            R2 = al_nth(1, Recs),
            al_cons(true, (P1 ++ ":" ++ al_at(R1, 3) ++ "\n" ++ P2 ++ ":" ++ al_at(R2, 3)))
    end.

%% Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg).
% -spec xar_parse_lisp(string()) -> xar_result().
xar_parse_lisp(Src) ->
    R = al_try_parse_lisp(Src),
    case (al_vec_get_or(R, 0, err) =:= ok) of
        true -> al_cons(true, al_vec_get_or(R, 1, nil));
        false -> al_cons(nil, xar_lc_first(al_vec_get_or(R, 1, "")))
    end.

%% Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
% -spec xar_ascii_tolower(integer()) -> integer().
xar_ascii_tolower(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

%% Test whether the 6 bytes at index i spell 'import' case-insensitively.
% -spec xar_import_at_p(string(), integer(), integer()) -> boolean().
xar_import_at_p(S, I, N) ->
    ((al_wrap((I + 6)) =< N) andalso
        (xar_ascii_tolower(al_at(S, I)) =:= 105) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 1)))) =:= 109) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 2)))) =:= 112) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 3)))) =:= 111) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 4)))) =:= 114) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 5)))) =:= 116)).

%% Probe only possible initial bytes of a mixed-case import token, skipping intervening bytes natively.
% local
% -spec xar_find_import_loop(string(), integer(), integer(), integer()) -> boolean().
xar_find_import_loop(S, I, N, Initial) ->
    P = bytes_find_byte(S, I, Initial),
    case (P >= 0) of
        true ->
            case (al_wrap((P + 6)) =< N) of
                true ->
                    case xar_import_at_p(S, P, N) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xar_find_import_loop(S, al_wrap((P + 1)), N, Initial)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Fall back to AST scanning on any case of `import` or a possible escaped symbol.
% -spec xar_may_have_import_p(any()) -> boolean().
xar_may_have_import_p(S) ->
    case (not (S =:= nil orelse S =:= [])) of
        true ->
            case (bytes_find_byte(S, 0, 124) >= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (bytes_find_byte(S, 0, 92) >= 0) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            begin
                                N = al_len(S),
                                case xar_find_import_loop(S, 0, N, 105) of
                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                    _ ->
                                        xar_find_import_loop(S, 0, N, 73)
                                end
                            end
                    end
            end;
        false -> nil
    end.

%% Check whether a byte is a valid leading character of a module segment (letter or underscore).
% -spec xar_mod_seg_start_p(integer()) -> boolean().
xar_mod_seg_start_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
% -spec xar_mod_seg_char_p(integer()) -> boolean().
xar_mod_seg_char_p(C) ->
    case xar_mod_seg_start_p(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (((C >= 48) andalso (C =< 57)) orelse (C =:= 45))
    end.

%% Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
% -spec xar_valid_mod_name_loop(string(), integer(), integer(), integer(), integer()) -> boolean().
xar_valid_mod_name_loop(S, I, N, SegLen, SegCnt) ->
    case (I >= N) of
        true -> ((SegLen > 0) andalso (SegCnt =< 8));
        false ->
            C = al_at(S, I),
            case (C =:= 46) of
                true -> case ((SegLen =:= 0) orelse (SegCnt >= 8)) of
                    true -> nil;
                    false -> xar_valid_mod_name_loop(S, al_wrap((I + 1)), N, 0, al_wrap((SegCnt + 1)))
                end;
                false -> case (SegLen =:= 0) of
                    true -> case al_truthy(xar_mod_seg_start_p(C)) of
                        true -> xar_valid_mod_name_loop(S, al_wrap((I + 1)), N, 1, SegCnt);
                        false -> nil
                    end;
                    false -> case al_truthy(xar_mod_seg_char_p(C)) of
                        true -> xar_valid_mod_name_loop(S, al_wrap((I + 1)), N, al_wrap((SegLen + 1)), SegCnt);
                        false -> nil
                    end
                end
            end
    end.

%% Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...).
% -spec xar_valid_mod_name_p(any()) -> boolean().
xar_valid_mod_name_p(Name) ->
    case ((Name =:= nil orelse Name =:= []) orelse (not is_list(Name))) of
        true -> nil;
        false ->
            N = al_len(Name),
            case ((N =:= 0) orelse (N > 64)) of
                true -> nil;
                false -> xar_valid_mod_name_loop(Name, 0, N, 0, 1)
            end
    end.

%% Tail-recursively split a validated dotted module name on '.' into relative path segments.
% -spec xar_split_mod_segs_loop(string(), integer(), integer(), integer(), xar_strlist()) -> xar_strlist().
xar_split_mod_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
        false -> case (al_at(S, I) =:= 46) of
            true -> xar_split_mod_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(al_sub(S, Start, I), Acc));
            false -> xar_split_mod_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Split a module name like 'exp.sh' into relative directory and filename segments.
% -spec xar_split_mod_segs(string()) -> xar_strlist().
xar_split_mod_segs(Name) ->
    xar_split_mod_segs_loop(Name, 0, al_len(Name), 0, nil).

%% Walk module segments below an already-validated root via sys-lstat, refusing symlinks and non-regular leaves.
% !caps: (!fs-ro !try)
% -spec xar_probe_mod_segs_loop(string(), xar_strlist()) -> xar_tagresult().
xar_probe_mod_segs_loop(Cur, Segs) ->
    case al_null(al_cdr(Segs)) of
        true ->
            Leaf = xar_path_join(Cur, (al_car(Segs) ++ ".aln")),
            St = xar_try_lstat(Leaf),
            case (St =:= nil orelse St =:= []) of
                true -> [missing];
                false -> case al_truthy(xar_symlink_stat_p(St)) of
                    true -> al_cons(sec, ("Security error: refusing symlinked module path: " ++ Leaf));
                    false -> case (not al_truthy(xar_reg_stat_p(St))) of
                        true -> al_cons(sec, ("Security error: module path is not a regular file: " ++ Leaf));
                        false -> al_cons(ok, Leaf)
                    end
                end
            end;
        false ->
            Next = xar_path_join(Cur, al_car(Segs)),
            St_1 = xar_try_lstat(Next),
            case (St_1 =:= nil orelse St_1 =:= []) of
                true -> [missing];
                false -> case al_truthy(xar_symlink_stat_p(St_1)) of
                    true -> al_cons(sec, ("Security error: refusing symlinked module path: " ++ Next));
                    false -> case (not al_truthy(xar_dir_stat_p(St_1))) of
                        true -> [missing];
                        false -> xar_probe_mod_segs_loop(Next, al_cdr(Segs))
                    end
                end
            end
    end.

%% Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
% !caps: (!fs-ro !try)
% -spec xar_probe_one_mod_root(any(), xar_strlist()) -> xar_tagresult().
xar_probe_one_mod_root(Root, Segs) ->
    case ((Root =:= nil orelse Root =:= []) orelse (al_len(Root) =:= 0)) of
        true -> [missing];
        false ->
            Clean = xar_strip_trailing_slashes(Root, al_len(Root)),
            Shit = xar_mod_path_symlink_hit(Clean),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> al_cons(sec, ("Security error: refusing symlinked module path: " ++ Shit));
                false ->
                    St = xar_try_lstat(Clean),
                    case (not al_truthy(xar_dir_stat_p(St))) of
                        true -> [missing];
                        false -> xar_probe_mod_segs_loop(Clean, Segs)
                    end
            end
    end.

%% Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
% !caps: (!fs-ro !try)
% -spec xar_probe_mod_roots(string(), any(), xar_strlist()) -> xar_tagresult().
xar_probe_mod_roots(EntryDir, LibDir, Segs) ->
    case al_truthy(xar_has_bad_ctrl_p(EntryDir)) of
        true -> al_cons(sec, ("Security error: invalid search root: " ++ EntryDir));
        false -> case ((not (LibDir =:= nil orelse LibDir =:= [])) andalso al_truthy(xar_has_bad_ctrl_p(LibDir))) of
            true -> al_cons(sec, ("Security error: invalid search root: " ++ LibDir));
            false -> R1 = xar_probe_one_mod_root(EntryDir, Segs),
            case (not (al_car(R1) =:= missing)) of
                true -> R1;
                false -> case (not (LibDir =:= nil orelse LibDir =:= [])) of
                    true -> xar_probe_one_mod_root(LibDir, Segs);
                    false -> [missing]
                end
            end
        end
    end.

%% Locate an imported module file by probing the script's directory first and --lib-dir second.
% !caps: (!fs-ro !try)
% -spec xar_find_mod_file(string(), string(), any()) -> xar_tagresult().
xar_find_mod_file(ModName, EntryDir, LibDir) ->
    case (not al_truthy(xar_valid_mod_name_p(ModName))) of
        true -> al_cons(err, ("Security error: invalid module name: " ++ ModName));
        false ->
            Segs = xar_split_mod_segs(ModName),
            R = xar_probe_mod_roots(EntryDir, LibDir, Segs),
            case (al_car(R) =:= ok) of
                true -> R;
                false -> case (al_car(R) =:= sec) of
                    true -> al_cons(err, al_cdr(R));
                    false -> case (not (LibDir =:= nil orelse LibDir =:= [])) of
                        true -> al_cons(err, ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir ++ " or " ++ LibDir));
                        false -> al_cons(err, ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir))
                    end
                end
            end
    end.

%% Format a non-symbol (import ...) argument for error diagnostics.
% -spec xar_format_bad_mod_arg(any()) -> string().
xar_format_bad_mod_arg(Arg) ->
    case is_list(Arg) of
        true -> Arg;
        false -> case (Arg =:= nil orelse Arg =:= []) of
            true -> "nil";
            false -> case (Arg =:= true) of
                true -> "t";
                false -> case is_atom(Arg) of
                    true -> al_str(Arg);
                    false -> format_sexp(Arg)
                end
            end
        end
    end.

%% Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports.
% -spec xar_check_import_form(any(), any(), xar_strset(), xar_strlist()) -> xar_result().
xar_check_import_form(Form, CurMod, SeenImps, ImpsRev) ->
    case (not al_pairp(al_cdr(Form))) of
        true -> al_cons(nil, "Security error: invalid module name: ");
        false ->
            Arg = al_car(al_cdr(Form)),
            case (not is_atom(Arg)) of
                true -> al_cons(nil, ("Security error: invalid module name: " ++ xar_format_bad_mod_arg(Arg)));
                false ->
                    Nm = al_str(Arg),
                    case (not al_truthy(xar_valid_mod_name_p(Nm))) of
                        true -> al_cons(nil, ("Security error: invalid module name: " ++ Nm));
                        false -> case ((not (CurMod =:= nil orelse CurMod =:= [])) andalso (Nm =:= CurMod)) of
                            true -> al_cons(nil, ("Module error: circular import detected: " ++ CurMod ++ " -> " ++ CurMod));
                            false -> case maps:is_key(Nm, SeenImps) of
                                true -> [true | al_cons(SeenImps, ImpsRev)];
                                false -> [true | [al_put(SeenImps, Nm, true) | al_cons(Nm, ImpsRev)]]
                            end
                        end
                    end
            end
    end.

%% Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
% -spec xar_scan_mod_children(any(), any(), xar_strset(), xar_strlist()) -> xar_result().
xar_scan_mod_children(Forms, CurMod, SeenImps, ImpsRev) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> [true | al_cons(SeenImps, ImpsRev)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true ->
                    xar_let_ok(
                        (ir(xar_check_import_form(F, CurMod, SeenImps, ImpsRev)))(),
                        [xar_scan_mod_children(al_cdr(Forms), CurMod, al_car(ir), al_cdr(ir))]
                    );
                false -> xar_scan_mod_children(al_cdr(Forms), CurMod, SeenImps, ImpsRev)
            end
    end.

%% Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
% -spec xar_scan_ast_mods_loop(any(), xar_strset(), xar_strset(), xar_strlist()) -> xar_result().
xar_scan_ast_mods_loop(Forms, Inlines, SeenImps, ImpsRev) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, al_vec([Inlines, lists:reverse(ImpsRev)]));
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= module)) of
                true -> Mname = case (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                    true -> al_str(al_car(al_cdr(F)));
                    false -> nil
                end,
                In2 = case (not (Mname =:= nil orelse Mname =:= [])) of
                    true -> al_put(Inlines, Mname, true);
                    false -> Inlines
                end,
                xar_let_ok(
                    (cr(
                        case al_pairp(al_cdr(F)) of
                            true -> xar_scan_mod_children(al_cdr(al_cdr(F)), Mname, SeenImps, ImpsRev);
                            false -> [true | al_cons(SeenImps, ImpsRev)]
                        end
                    ))(),
                    [xar_scan_ast_mods_loop(al_cdr(Forms), In2, al_car(cr), al_cdr(cr))]
                );
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                    true -> xar_let_ok(
                        (ir(xar_check_import_form(F, nil, SeenImps, ImpsRev)))(),
                        [xar_scan_ast_mods_loop(al_cdr(Forms), Inlines, al_car(ir), al_cdr(ir))]
                    );
                    false -> xar_scan_ast_mods_loop(al_cdr(Forms), Inlines, SeenImps, ImpsRev)
                end
            end
    end.

%% Extract inline module names and ordered external import names from parsed top-level AST forms.
% -spec xar_scan_ast_mods_imports(any()) -> xar_result().
xar_scan_ast_mods_imports(Forms) ->
    xar_scan_ast_mods_loop(Forms, #{}, #{}, nil).

%% Filter out inline-defined modules from an import list so only external file dependencies remain.
% -spec xar_filter_ext_imports_loop(xar_strlist(), xar_strset(), xar_strlist()) -> xar_strlist().
xar_filter_ext_imports_loop(Imps, Inlines, Acc) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(Imps),
            case maps:is_key(M, Inlines) of
                true -> xar_filter_ext_imports_loop(al_cdr(Imps), Inlines, Acc);
                false -> xar_filter_ext_imports_loop(al_cdr(Imps), Inlines, al_cons(M, Acc))
            end
    end.

%% Format a circular import chain from the active DFS stack for diagnostics.
% -spec xar_format_cycle_loop(xar_strlist(), string(), xar_strlist()) -> string().
xar_format_cycle_loop(Active, Target, Acc) ->
    case (Active =:= nil orelse Active =:= []) of
        true -> string_join(al_cons(Target, Acc), " -> ");
        false ->
            M = al_car(Active),
            case (M =:= Target) of
                true -> string_join(al_cons(M, Acc), " -> ");
                false -> xar_format_cycle_loop(al_cdr(Active), Target, al_cons(M, Acc))
            end
    end.

%% Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
% -spec xar_push_visit_frames(xar_strlist(), integer(), list(any())) -> list(any()).
xar_push_visit_frames(Imps, Depth, Stack) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> Stack;
        false -> xar_push_visit_frames(al_cdr(Imps), Depth, al_cons([visit, al_car(Imps), Depth], Stack))
    end.

%% Test whether the 6 bytes at index i spell 'module' case-insensitively.
% local
% -spec xar_module_at_p(string(), integer(), integer()) -> boolean().
xar_module_at_p(S, I, N) ->
    ((al_wrap((I + 6)) =< N) andalso
        (xar_ascii_tolower(al_at(S, I)) =:= 109) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 1)))) =:= 111) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 2)))) =:= 100) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 3)))) =:= 117) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 4)))) =:= 108) andalso
        (xar_ascii_tolower(al_at(S, al_wrap((I + 5)))) =:= 101)).

%% Advance past optional line-0 `#!` shebang matching `try-parse-lisp`.
% local
% -spec xar_raw_skip_shebang(string(), integer()) -> integer().
xar_raw_skip_shebang(S, N) ->
    case ((N >= 2) andalso (al_at(S, 0) =:= 35) andalso (al_at(S, 1) =:= 33)) of
        true ->
            Nl = bytes_find_byte(S, 2, 10),
            case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end;
        false -> 0
    end.

%% Skip ASCII whitespace and `;`-to-newline comments natively.
% local
% -spec xar_raw_skip_ws(string(), integer(), integer()) -> integer().
xar_raw_skip_ws(S, I, N) ->
    P = bytes_skip_ws(S, I),
    case (P >= N) of
        true -> N;
        false -> case (al_at(S, P) =:= 59) of
            true -> Nl = bytes_find_byte(S, al_wrap((P + 1)), 10),
            case (Nl < 0) of
                true -> N;
                false -> xar_raw_skip_ws(S, al_wrap((Nl + 1)), N)
            end;
            false -> P
        end
    end.

%% Advance through a `"..."` or `|...|` literal in O(N) total bytes by retaining the next terminator offset `q` across non-terminator escapes.
% local
% -spec xar_raw_skip_lit_loop(string(), integer(), integer(), integer(), integer()) -> integer().
xar_raw_skip_lit_loop(S, N, Term, Q, Bs) ->
    case ((Bs < 0) orelse (Bs > Q)) of
        true -> al_wrap((Q + 1));
        false -> case (al_wrap((Bs + 1)) =:= Q) of
            true -> Next = al_wrap((Bs + 2)),
            case (Next >= N) of
                true -> -1;
                false ->
                    Nq = bytes_find_byte(S, Next, Term),
                    case (Nq < 0) of
                        true -> -1;
                        false -> xar_raw_skip_lit_loop(S, N, Term, Nq, bytes_find_byte(S, Next, 92))
                    end
            end;
            false -> Next_1 = al_wrap((Bs + 2)),
            case (Next_1 >= N) of
                true -> -1;
                false -> xar_raw_skip_lit_loop(S, N, Term, Q, bytes_find_byte(S, Next_1, 92))
            end
        end
    end.

%% Skip a `"..."` string or `|...|` bar-symbol literal in linear O(N) time using native `bytes-find-byte`, returning -1 if unterminated.
% local
% -spec xar_raw_skip_lit(string(), integer(), integer(), integer()) -> integer().
xar_raw_skip_lit(S, I, N, Term) ->
    case (I >= N) of
        true -> -1;
        false ->
            Q = bytes_find_byte(S, I, Term),
            case (Q < 0) of
                true -> -1;
                false -> xar_raw_skip_lit_loop(S, N, Term, Q, bytes_find_byte(S, I, 92))
            end
    end.

%% Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, inlining whitespace, comments, and post-atom delimiters.
% local
% -spec xar_raw_skip_balanced(string(), integer(), integer(), integer(), boolean()) -> integer().
xar_raw_skip_balanced(S, I, N, Depth, Dq) ->
    P = case ((I < N) andalso (al_at(S, I) > 32)) of
        true -> I;
        false -> bytes_skip_ws(S, I)
    end,
    case (P >= N) of
        true -> -1;
        false ->
            C = al_at(S, P),
            case (C =:= 41) of
                true -> case al_truthy(Dq) of
                    true -> -1;
                    false -> case (Depth =< 1) of
                        true -> al_wrap((P + 1));
                        false -> xar_raw_skip_balanced(S, al_wrap((P + 1)), N, al_wrap((Depth - 1)), nil)
                    end
                end;
                false -> case (C =:= 40) of
                    true -> xar_raw_skip_balanced(S, al_wrap((P + 1)), N, al_wrap((Depth + 1)), nil);
                    false -> case (C =:= 59) of
                        true -> Nl = bytes_find_byte(S, al_wrap((P + 1)), 10),
                        case (Nl < 0) of
                            true -> -1;
                            false -> xar_raw_skip_balanced(S, al_wrap((Nl + 1)), N, Depth, Dq)
                        end;
                        false -> case ((C =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(S, al_wrap((P + 1))) =:= 40)) of
                            true -> xar_raw_skip_balanced(S, al_wrap((P + 2)), N, al_wrap((Depth + 1)), nil);
                            false -> case ((C =:= 34) orelse (C =:= 124)) of
                                true -> End = xar_raw_skip_lit(S, al_wrap((P + 1)), N, C),
                                case (End < 0) of
                                    true -> -1;
                                    false -> xar_raw_skip_balanced(S, End, N, Depth, nil)
                                end;
                                false -> case ((C =:= 39) orelse (C =:= 96)) of
                                    true -> xar_raw_skip_balanced(S, al_wrap((P + 1)), N, Depth, true);
                                    false -> case (C =:= 44) of
                                        true -> Step = case ((al_wrap((P + 1)) < N) andalso (al_at(S, al_wrap((P + 1))) =:= 64)) of
                                            true -> 2;
                                            false -> 1
                                        end,
                                        xar_raw_skip_balanced(S, al_wrap((P + Step)), N, Depth, true);
                                        false -> End_1 = bytes_scan_atom(S, al_wrap((P + 1))),
                                        case (End_1 >= N) of
                                            true -> -1;
                                            false ->
                                                C1 = al_at(S, End_1),
                                                case (C1 =:= 32) of
                                                    true -> xar_raw_skip_balanced(S, al_wrap((End_1 + 1)), N, Depth, nil);
                                                    false -> case (C1 =:= 41) of
                                                        true -> case (Depth =< 1) of
                                                            true -> al_wrap((End_1 + 1));
                                                            false -> xar_raw_skip_balanced(S, al_wrap((End_1 + 1)), N, al_wrap((Depth - 1)), nil)
                                                        end;
                                                        false -> xar_raw_skip_balanced(S, End_1, N, Depth, nil)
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

%% Skip one raw S-expression datum (including leading quote prefixes), returning end offset or -1 on error.
% local
% -spec xar_raw_skip_datum(string(), integer(), integer()) -> integer().
xar_raw_skip_datum(S, I, N) ->
    P = xar_raw_skip_ws(S, I, N),
    case (P >= N) of
        true -> -1;
        false ->
            C = al_at(S, P),
            case (C =:= 41) of
                true -> -1;
                false -> case (C =:= 40) of
                    true -> xar_raw_skip_balanced(S, al_wrap((P + 1)), N, 1, nil);
                    false -> case ((C =:= 35) andalso (al_wrap((P + 1)) < N) andalso (al_at(S, al_wrap((P + 1))) =:= 40)) of
                        true -> xar_raw_skip_balanced(S, al_wrap((P + 2)), N, 1, nil);
                        false -> case ((C =:= 34) orelse (C =:= 124)) of
                            true -> xar_raw_skip_lit(S, al_wrap((P + 1)), N, C);
                            false -> case ((C =:= 39) orelse (C =:= 96)) of
                                true -> xar_raw_skip_datum(S, al_wrap((P + 1)), N);
                                false -> case (C =:= 44) of
                                    true -> Step = case ((al_wrap((P + 1)) < N) andalso (al_at(S, al_wrap((P + 1))) =:= 64)) of
                                        true -> 2;
                                        false -> 1
                                    end,
                                    xar_raw_skip_datum(S, al_wrap((P + Step)), N);
                                    false -> End = bytes_scan_atom(S, P),
                                    case (End =< P) of
                                        true -> al_wrap((P + 1));
                                        false -> End
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Parse a tiny single-form slice `(import ...)` via `try-parse-lisp` and validate it via `xar-check-import-form`.
% local
% -spec xar_check_raw_import(string(), integer(), integer(), any(), xar_strset(), xar_strlist()) -> any().
xar_check_raw_import(Txt, Start, End, CurMod, SeenImps, ImpsRev) ->
    R = al_try_parse_lisp(al_sub(Txt, Start, End)),
    case (not (al_vec_get_or(R, 0, err) =:= ok)) of
        true -> {values, fallback, nil, nil};
        false ->
            Fs = al_vec_get_or(R, 1, nil),
            case ((is_list(Fs) andalso Fs =/= []) andalso al_null(al_cdr(Fs)) andalso al_pairp(al_car(Fs))) of
                true ->
                    Ir = xar_check_import_form(al_car(Fs), CurMod, SeenImps, ImpsRev),
                    case al_truthy(al_car(Ir)) of
                        true -> {values, ok, al_car(al_cdr(Ir)), al_cdr(al_cdr(Ir))};
                        false -> {values, err, al_cdr(Ir), nil}
                    end;
                false -> {values, fallback, nil, nil}
            end
    end.

%% Parse one tiny token slice via `try-parse-lisp` to decode bar-escaped `|...|` symbols with 100% One-Reader fidelity.
% local
% -spec xar_parse_one_sym(string(), integer(), integer()) -> any().
xar_parse_one_sym(S, Start, End) ->
    R = al_try_parse_lisp(al_sub(S, Start, End)),
    case (al_vec_get_or(R, 0, err) =:= ok) of
        true ->
            Fs = al_vec_get_or(R, 1, nil),
            case ((is_list(Fs) andalso Fs =/= []) andalso al_null(al_cdr(Fs)) andalso is_atom(al_car(Fs))) of
                true -> al_car(Fs);
                false -> nil
            end;
        false -> nil
    end.

%% Scan direct child forms inside a top-level `(module ...)` body, parsing only `(import ...)` forms and skipping all other forms.
% local
% -spec xar_fast_scan_mod_children(string(), integer(), integer(), any(), xar_strset(), xar_strlist()) -> any().
xar_fast_scan_mod_children(Txt, I, N, CurMod, SeenImps, ImpsRev) ->
    P = xar_raw_skip_ws(Txt, I, N),
    case (P >= N) of
        true -> {values, fallback, N, SeenImps, ImpsRev};
        false ->
            C = al_at(Txt, P),
            case (C =:= 41) of
                true -> {values, ok, al_wrap((P + 1)), SeenImps, ImpsRev};
                false -> case (C =:= 40) of
                    true -> Hp = xar_raw_skip_ws(Txt, al_wrap((P + 1)), N),
                    case (Hp >= N) of
                        true -> {values, fallback, N, SeenImps, ImpsRev};
                        false ->
                            Hc = al_at(Txt, Hp),
                            case (Hc =:= 41) of
                                true -> xar_fast_scan_mod_children(Txt, al_wrap((Hp + 1)), N, CurMod, SeenImps, ImpsRev);
                                false -> case (Hc =:= 124) of
                                    true -> Hend = xar_raw_skip_lit(Txt, al_wrap((Hp + 1)), N, 124),
                                    case (Hend < 0) of
                                        true -> {values, fallback, N, SeenImps, ImpsRev};
                                        false ->
                                            End = xar_raw_skip_balanced(Txt, Hend, N, 1, nil),
                                            case (End < 0) of
                                                true -> {values, fallback, N, SeenImps, ImpsRev};
                                                false -> case (xar_parse_one_sym(Txt, Hp, Hend) =:= import) of
                                                    true -> {values, St, A, B} = xar_check_raw_import(Txt, P, End, CurMod, SeenImps, ImpsRev),
                                                    case (St =:= ok) of
                                                        true -> xar_fast_scan_mod_children(Txt, End, N, CurMod, A, B);
                                                        false -> {values, St, A, B, nil}
                                                    end;
                                                    false -> xar_fast_scan_mod_children(Txt, End, N, CurMod, SeenImps, ImpsRev)
                                                end
                                            end
                                    end;
                                    false -> case ((Hc =:= 40) orelse
                                        (Hc =:= 34) orelse
                                        (Hc =:= 39) orelse
                                        (Hc =:= 96) orelse
                                        (Hc =:= 44) orelse
                                        ((Hc =:= 35) andalso (al_wrap((Hp + 1)) < N) andalso (al_at(Txt, al_wrap((Hp + 1))) =:= 40))) of
                                        true -> End_1 = xar_raw_skip_balanced(Txt, Hp, N, 1, nil),
                                        case (End_1 < 0) of
                                            true -> {values, fallback, N, SeenImps, ImpsRev};
                                            false -> xar_fast_scan_mod_children(Txt, End_1, N, CurMod, SeenImps, ImpsRev)
                                        end;
                                        false -> Hend_1 = bytes_scan_atom(Txt, Hp),
                                        IsImp = case (al_wrap((Hend_1 - Hp)) =:= 6) of true -> xar_import_at_p(Txt, Hp, N); false -> nil end,
                                        End_2 = xar_raw_skip_balanced(Txt, Hend_1, N, 1, nil),
                                        case (End_2 < 0) of
                                            true -> {values, fallback, N, SeenImps, ImpsRev};
                                            false -> case al_truthy(IsImp) of
                                                true -> {values, St_1, A_1, B_1} = xar_check_raw_import(Txt, P, End_2, CurMod, SeenImps, ImpsRev),
                                                case (St_1 =:= ok) of
                                                    true -> xar_fast_scan_mod_children(Txt, End_2, N, CurMod, A_1, B_1);
                                                    false -> {values, St_1, A_1, B_1, nil}
                                                end;
                                                false -> xar_fast_scan_mod_children(Txt, End_2, N, CurMod, SeenImps, ImpsRev)
                                            end
                                        end
                                    end
                                end
                            end
                    end;
                    false -> End_3 = xar_raw_skip_datum(Txt, P, N),
                    case (End_3 < 0) of
                        true -> {values, fallback, N, SeenImps, ImpsRev};
                        false -> case ((al_wrap((End_3 - P)) =:= 1) andalso (C =:= 46)) of
                            true -> {values, fallback, N, SeenImps, ImpsRev};
                            false -> xar_fast_scan_mod_children(Txt, End_3, N, CurMod, SeenImps, ImpsRev)
                        end
                    end
                end
            end
    end.

%% Scan top-level forms in raw source bytes without building a full AST, parsing only `(import ...)` and `(module <name> ...)` headers.
% local
% -spec xar_fast_scan_top(string(), integer(), integer(), xar_strset(), xar_strset(), xar_strlist()) -> any().
xar_fast_scan_top(Txt, I, N, Inlines, SeenImps, ImpsRev) ->
    P = xar_raw_skip_ws(Txt, I, N),
    case (P >= N) of
        true -> {values, ok, Inlines, lists:reverse(ImpsRev)};
        false ->
            C = al_at(Txt, P),
            case (C =:= 41) of
                true -> {values, fallback, nil, nil};
                false -> case (C =:= 40) of
                    true -> Hp = xar_raw_skip_ws(Txt, al_wrap((P + 1)), N),
                    case (Hp >= N) of
                        true -> {values, fallback, nil, nil};
                        false ->
                            Hc = al_at(Txt, Hp),
                            case (Hc =:= 41) of
                                true -> xar_fast_scan_top(Txt, al_wrap((Hp + 1)), N, Inlines, SeenImps, ImpsRev);
                                false -> case (Hc =:= 124) of
                                    true -> Hend = xar_raw_skip_lit(Txt, al_wrap((Hp + 1)), N, 124),
                                    case (Hend < 0) of
                                        true -> {values, fallback, nil, nil};
                                        false ->
                                            Hsym = xar_parse_one_sym(Txt, Hp, Hend),
                                            case (Hsym =:= import) of
                                                true -> End = xar_raw_skip_balanced(Txt, Hend, N, 1, nil),
                                                case (End < 0) of
                                                    true -> {values, fallback, nil, nil};
                                                    false ->
                                                        {values, St, A, B} = xar_check_raw_import(Txt, P, End, nil, SeenImps, ImpsRev),
                                                        case (St =:= ok) of
                                                            true -> xar_fast_scan_top(Txt, End, N, Inlines, A, B);
                                                            false -> {values, St, A, nil}
                                                        end
                                                end;
                                                false -> case (Hsym =:= module) of
                                                    true -> Np = xar_raw_skip_ws(Txt, Hend, N),
                                                    case (Np >= N) of
                                                        true -> {values, fallback, nil, nil};
                                                        false -> case (al_at(Txt, Np) =:= 41) of
                                                            true -> xar_fast_scan_top(Txt, al_wrap((Np + 1)), N, Inlines, SeenImps, ImpsRev);
                                                            false -> Nend = xar_raw_skip_datum(Txt, Np, N),
                                                            Nc = al_at(Txt, Np),
                                                            case ((Nend < 0) orelse ((al_wrap((Nend - Np)) =:= 1) andalso (Nc =:= 46))) of
                                                                true -> {values, fallback, nil, nil};
                                                                false ->
                                                                    Msym = case ((Nc =:= 40) orelse (Nc =:= 34) orelse (Nc =:= 39) orelse (Nc =:= 96) orelse (Nc =:= 44)) of
                                                                        true -> nil;
                                                                        false -> xar_parse_one_sym(Txt, Np, Nend)
                                                                    end,
                                                                    Mname = case (Msym =:= nil orelse Msym =:= []) of
                                                                        true -> nil;
                                                                        false -> al_str(Msym)
                                                                    end,
                                                                    In2 = case (Mname =:= nil orelse Mname =:= []) of
                                                                        true -> Inlines;
                                                                        false -> al_put(Inlines, Mname, true)
                                                                    end,
                                                                    {values, St_1, Mend, S2, Ir2} = xar_fast_scan_mod_children(Txt, Nend, N, Mname, SeenImps, ImpsRev),
                                                                    case (St_1 =:= ok) of
                                                                        true -> xar_fast_scan_top(Txt, Mend, N, In2, S2, Ir2);
                                                                        false -> {values, St_1, Mend, nil}
                                                                    end
                                                            end
                                                        end
                                                    end;
                                                    false -> End_1 = xar_raw_skip_balanced(Txt, Hend, N, 1, nil),
                                                    case (End_1 < 0) of
                                                        true -> {values, fallback, nil, nil};
                                                        false -> xar_fast_scan_top(Txt, End_1, N, Inlines, SeenImps, ImpsRev)
                                                    end
                                                end
                                            end
                                    end;
                                    false -> case ((Hc =:= 40) orelse
                                        (Hc =:= 34) orelse
                                        (Hc =:= 39) orelse
                                        (Hc =:= 96) orelse
                                        (Hc =:= 44) orelse
                                        ((Hc =:= 35) andalso (al_wrap((Hp + 1)) < N) andalso (al_at(Txt, al_wrap((Hp + 1))) =:= 40))) of
                                        true -> End_2 = xar_raw_skip_balanced(Txt, Hp, N, 1, nil),
                                        case (End_2 < 0) of
                                            true -> {values, fallback, nil, nil};
                                            false -> xar_fast_scan_top(Txt, End_2, N, Inlines, SeenImps, ImpsRev)
                                        end;
                                        false -> Hend_1 = bytes_scan_atom(Txt, Hp),
                                        Hlen = al_wrap((Hend_1 - Hp)),
                                        case ((Hlen =:= 6) andalso al_truthy(xar_import_at_p(Txt, Hp, N))) of
                                            true -> End_3 = xar_raw_skip_balanced(Txt, Hend_1, N, 1, nil),
                                            case (End_3 < 0) of
                                                true -> {values, fallback, nil, nil};
                                                false ->
                                                    {values, St_2, A_1, B_1} = xar_check_raw_import(Txt, P, End_3, nil, SeenImps, ImpsRev),
                                                    case (St_2 =:= ok) of
                                                        true -> xar_fast_scan_top(Txt, End_3, N, Inlines, A_1, B_1);
                                                        false -> {values, St_2, A_1, nil}
                                                    end
                                            end;
                                            false -> case ((Hlen =:= 6) andalso al_truthy(xar_module_at_p(Txt, Hp, N))) of
                                                true -> Np_1 = xar_raw_skip_ws(Txt, Hend_1, N),
                                                case (Np_1 >= N) of
                                                    true -> {values, fallback, nil, nil};
                                                    false -> case (al_at(Txt, Np_1) =:= 41) of
                                                        true -> xar_fast_scan_top(Txt, al_wrap((Np_1 + 1)), N, Inlines, SeenImps, ImpsRev);
                                                        false -> Nend_1 = xar_raw_skip_datum(Txt, Np_1, N),
                                                        Nc_1 = al_at(Txt, Np_1),
                                                        case ((Nend_1 < 0) orelse ((al_wrap((Nend_1 - Np_1)) =:= 1) andalso (Nc_1 =:= 46))) of
                                                            true -> {values, fallback, nil, nil};
                                                            false ->
                                                                Msym_1 = case ((Nc_1 =:= 40) orelse
                                                                    (Nc_1 =:= 34) orelse
                                                                    (Nc_1 =:= 39) orelse
                                                                    (Nc_1 =:= 96) orelse
                                                                    (Nc_1 =:= 44)) of
                                                                    true -> nil;
                                                                    false -> xar_parse_one_sym(Txt, Np_1, Nend_1)
                                                                end,
                                                                Mname_1 = case (Msym_1 =:= nil orelse Msym_1 =:= []) of
                                                                    true -> nil;
                                                                    false -> al_str(Msym_1)
                                                                end,
                                                                In2_1 = case (Mname_1 =:= nil orelse Mname_1 =:= []) of
                                                                    true -> Inlines;
                                                                    false -> al_put(Inlines, Mname_1, true)
                                                                end,
                                                                {values, St_3, Mend_1, S2_1, Ir2_1} = xar_fast_scan_mod_children(Txt, Nend_1, N, Mname_1, SeenImps, ImpsRev),
                                                                case (St_3 =:= ok) of
                                                                    true -> xar_fast_scan_top(Txt, Mend_1, N, In2_1, S2_1, Ir2_1);
                                                                    false -> {values, St_3, Mend_1, nil}
                                                                end
                                                        end
                                                    end
                                                end;
                                                false -> End_4 = xar_raw_skip_balanced(Txt, Hend_1, N, 1, nil),
                                                case (End_4 < 0) of
                                                    true -> {values, fallback, nil, nil};
                                                    false -> xar_fast_scan_top(Txt, End_4, N, Inlines, SeenImps, ImpsRev)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end;
                    false -> End_5 = xar_raw_skip_datum(Txt, P, N),
                    case ((End_5 < 0) orelse ((al_wrap((End_5 - P)) =:= 1) andalso (C =:= 46))) of
                        true -> {values, fallback, nil, nil};
                        false -> xar_fast_scan_top(Txt, End_5, N, Inlines, SeenImps, ImpsRev)
                    end
                end
            end
    end.

%% Scan an Alien source file purely to extract its inline module names and import list, falling back to full `xar-parse-lisp` on syntax errors.
% -spec xar_scan_file_imports(string(), string()) -> xar_result().
xar_scan_file_imports(Path, Txt) ->
    N = al_len(Txt),
    Start = xar_raw_skip_shebang(Txt, N),
    {values, St, A, B} = xar_fast_scan_top(Txt, Start, N, #{}, #{}, nil),
    case (St =:= ok) of
        true -> al_cons(true, al_vec([A, B]));
        false -> case (St =:= err) of
            true -> al_cons(nil, A);
            false -> xar_let_ok_with(
                e(al_cons(nil, ("parse error in " ++ Path ++ ": " ++ e))),
                (forms(xar_parse_lisp(Txt)))(),
                [xar_scan_ast_mods_imports(forms)]
            )
        end
    end.

%% Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
% !caps: (!fs-ro !try)
% -spec xar_resolve_dfs_loop(list(any()), xar_strset(), xar_strlist(), xar_strset(), integer(), list(xar_vecres()), string(), any()) -> xar_result().
xar_resolve_dfs_loop(Stack, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir) ->
    case (Stack =:= nil orelse Stack =:= []) of
        true -> al_cons(true, lists:reverse(OrderedRev));
        false ->
            Fr = al_car(Stack),
            Rem = al_cdr(Stack),
            Tag = al_car(Fr),
            Mname = al_nth(1, Fr),
            case (Tag =:= finish) of
                true ->
                    Mpath = al_nth(2, Fr),
                    Mtxt = al_nth(3, Fr),
                    xar_resolve_dfs_loop(
                        Rem,
                        maps:remove(Mname, Visiting),
                        al_cdr(Active),
                        al_put(Visited, Mname, true),
                        Cnt,
                        al_cons(al_vec([Mname, Mpath, Mtxt]), OrderedRev),
                        EntryDir,
                        LibDir
                    );
                false ->
                    Depth = al_nth(2, Fr),
                    case maps:is_key(Mname, Visited) of
                        true -> xar_resolve_dfs_loop(Rem, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir);
                        false -> case maps:is_key(Mname, Visiting) of
                            true -> al_cons(nil, ("Module error: circular import detected: " ++ xar_format_cycle_loop(Active, Mname, [Mname])));
                            false -> case (Depth > 64) of
                                true -> al_cons(nil, "Module error: import recursion depth exceeds limit (64)");
                                false -> case (Cnt >= 256) of
                                    true -> al_cons(nil, "Module error: resolved module count exceeds limit (256)");
                                    false -> xar_let_err_with(
                                        e(al_cons(nil, e)),
                                        (mpath(xar_find_mod_file(Mname, EntryDir, LibDir)))(),
                                        [xar_let_ok(
                                            (mtxt(xar_try_read_file(mpath)))(info(xar_scan_file_imports(mpath, mtxt))),
                                            [begin
                                                Inlines = al_vec_get_or(info, 0, #{}),
                                                Imps = al_vec_get_or(info, 1, nil),
                                                case (not maps:is_key(Mname, Inlines)) of
                                                    true -> al_cons(nil, ("Module error: file " ++ mpath ++ " must declare (module " ++ Mname ++ " ...)"));
                                                    false -> case al_truthy(xar_str_list_contains_p(Imps, Mname)) of
                                                        true -> al_cons(nil, ("Module error: circular import detected: " ++ Mname ++ " -> " ++ Mname));
                                                        false -> ExtImps = xar_filter_ext_imports_loop(Imps, Inlines, nil),
                                                        St1 = al_cons([finish, Mname, mpath, mtxt], Rem),
                                                        St2 = xar_push_visit_frames(lists:reverse(ExtImps), al_wrap((Depth + 1)), St1),
                                                        xar_resolve_dfs_loop(
                                                            St2,
                                                            al_put(Visiting, Mname, true),
                                                            al_cons(Mname, Active),
                                                            Visited,
                                                            al_wrap((Cnt + 1)),
                                                            OrderedRev,
                                                            EntryDir,
                                                            LibDir
                                                        )
                                                    end
                                                end
                                            end]
                                        )]
                                    )
                                end
                            end
                        end
                    end
            end
    end.

%% Read the script source and resolve all transitive imported modules into (t . #(src mods)).
% !caps: (!fs-ro !try)
% -spec xar_collect_script_deps(string(), any()) -> xar_result().
xar_collect_script_deps(ScriptPath, LibDir) ->
    xar_let_ok(
        (src(xar_try_read_file(ScriptPath)))(),
        [case (not al_truthy(xar_may_have_import_p(src))) of
            true -> al_cons(true, al_vec([src, nil]));
            false ->
                xar_let_ok(
                    (info(xar_scan_file_imports(ScriptPath, src)))(),
                    [begin
                        Inlines = al_vec_get_or(info, 0, #{}),
                        Imps = al_vec_get_or(info, 1, nil),
                        ExtImps = xar_filter_ext_imports_loop(Imps, Inlines, nil),
                        case (ExtImps =:= nil orelse ExtImps =:= []) of
                            true -> al_cons(true, al_vec([src, nil]));
                            false ->
                                EntryDir = xar_dirname(ScriptPath),
                                InitSt = xar_push_visit_frames(lists:reverse(ExtImps), 1, nil),
                                xar_let_ok(
                                    (mods(xar_resolve_dfs_loop(InitSt, #{}, nil, #{}, 0, nil, EntryDir, LibDir)))(),
                                    [al_cons(true, al_vec([src, mods]))]
                                )
                        end
                    end]
                )
        end]
    ).

%% Classify a top-level definition head as 'pub (def/defun), 'priv (def-/defun-local), or nil for any other head.
% local
% -spec xar_def_kind(any()) -> any().
xar_def_kind(Hd) ->
    case ((Hd =:= def) orelse (Hd =:= defun)) of
        true -> pub;
        false -> case ((Hd =:= 'def-') orelse (Hd =:= 'defun-local')) of
            true -> priv;
            false -> nil
        end
    end.

%% Return the name a `(def name ...)` or generic `(def (name tvar ...) ...)` form defines, or nil when it has none.
% local
% -spec xar_def_name(any()) -> any().
xar_def_name(F) ->
    case (not al_pairp(al_cdr(F))) of
        true -> nil;
        false ->
            H = al_car(al_cdr(F)),
            case is_atom(H) of
                true -> al_str(H);
                false -> case ((is_list(H) andalso H =/= []) andalso is_atom(al_car(H))) of
                    true -> al_str(al_car(H));
                    false -> nil
                end
            end
    end.

%% Recognize declaration heads (functions, macros, types, exports, FFI) that never run code at program init.
% local
% -spec xar_inert_head_p(any()) -> boolean().
xar_inert_head_p(Hd) ->
    ((not al_null(xar_def_kind(Hd))) orelse
        (Hd =:= defmacro) orelse
        (Hd =:= struct) orelse
        (Hd =:= data) orelse
        (Hd =:= type) orelse
        (Hd =:= export) orelse
        (Hd =:= 'export-c') orelse
        (Hd =:= 'extern-c')).

%% True when every form of a list is a declaration or an `(import ...)`, so evaluating it at init runs no code.
% local
% -spec xar_inert_forms_p(any()) -> boolean().
xar_inert_forms_p(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> (Forms =:= nil orelse Forms =:= []);
        false ->
            F = al_car(Forms),
            case (is_list(F) andalso F =/= []) of
                true ->
                    case (al_truthy(xar_inert_head_p(al_car(F))) orelse (al_car(F) =:= import)) of
                        true ->
                            xar_inert_forms_p(al_cdr(Forms));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Collect the compiler's export names from an `(export ...)` element list (it applies `str` to every element).
% local
% -spec xar_export_names_loop(any(), xar_strlist()) -> xar_strlist().
xar_export_names_loop(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            xar_export_names_loop(
                al_cdr(Xs),
                al_cons(case (is_atom(X) orelse is_list(X)) of
                    true -> al_str(X);
                    false -> ""
                end, Acc)
            )
    end.

%% True when a `(module name ...)` body directly defines xa-cli-main, which stays module-scoped and is never exported.
% local
% -spec xar_mod_defines_cli_p(any()) -> boolean().
xar_mod_defines_cli_p(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (not al_null(xar_def_kind(al_car(F)))) andalso
                (xar_def_name(F) =:= "xa-cli-main")) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xar_mod_defines_cli_p(al_cdr(Forms))
            end
    end.

%% Fold entry-script top-level forms into #(cli-kind cli-in-mod main-def export-names active-p), where active-p
%% marks a form (expression, macro call, defvar, code-running module) that runs or may generate code at init.
% local
% -spec xar_entry_scan_loop(any(), any(), boolean(), boolean(), xar_strlist(), boolean()) -> xar_vecres().
xar_entry_scan_loop(Forms, CliKind, CliInMod, MainDef, Exps, Active) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_vec([CliKind, CliInMod, MainDef, Exps, Active]);
        false ->
            F = al_car(Forms),
            Rest = al_cdr(Forms),
            Hd = case (is_list(F) andalso F =/= []) of
                true -> al_car(F);
                false -> nil
            end,
            Kind = xar_def_kind(Hd),
            Nm = case (Kind =:= nil orelse Kind =:= []) of
                true -> nil;
                false -> xar_def_name(F)
            end,
            case (not (is_list(F) andalso F =/= [])) of
                true -> xar_entry_scan_loop(Rest, CliKind, CliInMod, MainDef, Exps, true);
                false -> case ((not (Kind =:= nil orelse Kind =:= [])) andalso (Nm =:= "xa-cli-main")) of
                    true -> xar_entry_scan_loop(
                        Rest,
                        case (CliKind =:= pub) of
                            true -> pub;
                            false -> Kind
                        end,
                        CliInMod,
                        MainDef,
                        Exps,
                        Active
                    );
                    false -> case ((not (Kind =:= nil orelse Kind =:= [])) andalso (Nm =:= "main")) of
                        true -> xar_entry_scan_loop(Rest, CliKind, CliInMod, true, Exps, Active);
                        false -> case (Hd =:= export) of
                            true -> xar_entry_scan_loop(
                                Rest,
                                CliKind,
                                CliInMod,
                                MainDef,
                                xar_export_names_loop(al_cdr(F), Exps),
                                Active
                            );
                            false -> case (Hd =:= 'export-c') of
                                true -> Afn = case (al_pairp(al_cdr(F)) andalso
                                    al_pairp(al_cdr(al_cdr(F))) andalso
                                    is_atom(al_car(al_cdr(al_cdr(F))))) of
                                    true -> al_str(al_car(al_cdr(al_cdr(F))));
                                    false -> ""
                                end,
                                xar_entry_scan_loop(Rest, CliKind, CliInMod, MainDef, al_cons(Afn, Exps), Active);
                                false -> case (al_truthy(xar_inert_head_p(Hd)) orelse (Hd =:= import)) of
                                    true -> xar_entry_scan_loop(Rest, CliKind, CliInMod, MainDef, Exps, Active);
                                    false -> case (Hd =:= module) of
                                        true -> Body = case al_pairp(al_cdr(F)) of
                                            true -> al_cdr(al_cdr(F));
                                            false -> nil
                                        end,
                                        xar_entry_scan_loop(
                                            Rest,
                                            CliKind,
                                            case CliInMod of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    xar_mod_defines_cli_p(Body)
                                            end,
                                            MainDef,
                                            Exps,
                                            case Active of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    (not al_truthy(xar_inert_forms_p(Body)))
                                            end
                                        );
                                        false -> xar_entry_scan_loop(Rest, CliKind, CliInMod, MainDef, Exps, true)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when every transitively imported module source parses to declarations only (no init-time code).
% local
% -spec xar_mods_inert_p(list(xar_vecres())) -> boolean().
xar_mods_inert_p(Mods) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> true;
        false ->
            R = al_try_parse_lisp(al_vec_get_or(al_car(Mods), 2, "")),
            case (al_vec_get_or(R, 0, err) =:= ok) of
                true ->
                    case al_truthy(xar_mods_forms_inert_p(al_vec_get_or(R, 1, nil))) of
                        true ->
                            xar_mods_inert_p(al_cdr(Mods));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations.
% local
% -spec xar_mods_forms_inert_p(any()) -> boolean().
xar_mods_forms_inert_p(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> (Forms =:= nil orelse Forms =:= []);
        false ->
            F = al_car(Forms),
            case (is_list(F) andalso F =/= []) of
                true ->
                    case (al_truthy(xar_inert_head_p(al_car(F))) orelse
                        (al_car(F) =:= import) orelse
                        ((al_car(F) =:= module) andalso
                            al_pairp(al_cdr(F)) andalso
                            al_truthy(xar_inert_forms_p(al_cdr(al_cdr(F)))))) of
                        true ->
                            xar_mods_forms_inert_p(al_cdr(Forms));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Diagnose an entry script whose compiled binary would never call an exported `(def xa-cli-main () ...)`: the
%% runtime then runs only top-level init code and exits 0, so a `main`/private/unexported entry silently does nothing.
%% Returns nil when xa-cli-main is exported, the source does not parse (the compiler reports it), or init code may run
%% (mods-known nil means the imported modules were not resolved, so they may hold init code).
% -spec xar_entry_diagnostic(string(), string(), list(xar_vecres()), boolean()) -> any().
xar_entry_diagnostic(Label, Src, Mods, ModsKnown) ->
    R = al_try_parse_lisp(Src),
    case (not (al_vec_get_or(R, 0, err) =:= ok)) of
        true -> nil;
        false ->
            Sc = xar_entry_scan_loop(al_vec_get_or(R, 1, nil), nil, nil, nil, nil, nil),
            CliKind = al_vec_get_or(Sc, 0, nil),
            Exps = al_vec_get_or(Sc, 3, nil),
            Active = al_vec_get_or(Sc, 4, nil),
            Listed = xar_str_list_contains_p(Exps, "xa-cli-main"),
            Pfx = (Label ++ ": "),
            Hint = " (alien-run calls (def xa-cli-main () ...), whose integer result is the exit code)",
            case ((CliKind =:= pub) andalso ((Exps =:= nil orelse Exps =:= []) orelse al_truthy(Listed))) of
                true -> nil;
                false -> case (CliKind =:= pub) of
                    true -> (Pfx ++ "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and" ++ " the script would exit 0 without running it; add xa-cli-main to the export list");
                    false -> case (CliKind =:= priv) of
                        true -> (Pfx ++ "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would" ++ " exit 0 without running it; define it with def");
                        false -> case al_truthy(al_vec_get_or(Sc, 1, nil)) of
                            true -> (Pfx ++ "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;" ++ " define it at top level");
                            false -> case (al_truthy(al_vec_get_or(Sc, 2, nil)) andalso (not al_truthy(Active))) of
                                true -> (Pfx ++ "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;" ++ " rename main to xa-cli-main" ++ Hint ++ ", or run: alien --file " ++ Label ++ " --run main");
                                false -> case ((not al_truthy(Active)) andalso al_truthy(ModsKnown) andalso al_truthy(xar_mods_inert_p(Mods))) of
                                    true -> (Pfx ++ "defines no xa-cli-main entrypoint and no top-level expressions, so the script would exit 0" ++ " without running anything; define (def xa-cli-main () ...)" ++ Hint);
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Append length-framed module name and source byte entries onto the SHA-256 preimage list.
% -spec xar_key_append_mods(list(xar_vecres()), xar_strlist()) -> xar_strlist().
xar_key_append_mods(Mods, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(Mods),
            Mname = al_vec_get_or(M, 0, ""),
            Mtxt = al_vec_get_or(M, 2, ""),
            Entry = bytes_concat(["mod:", al_str(al_len(Mname)), ":", Mname, ":", al_str(al_len(Mtxt)), ":", Mtxt, "\n"]),
            xar_key_append_mods(al_cdr(Mods), al_cons(Entry, Acc))
    end.

%% Push length-framed module name and source byte pieces onto a reversed preimage list for a single `bytes-concat`.
% local
% -spec xar_key_push_mods_rev(list(xar_vecres()), xar_strlist()) -> xar_strlist().
xar_key_push_mods_rev(Mods, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> Acc;
        false ->
            M = al_car(Mods),
            Mname = al_vec_get_or(M, 0, ""),
            Mtxt = al_vec_get_or(M, 2, ""),
            xar_key_push_mods_rev(
                al_cdr(Mods),
                ["\n" | [Mtxt | [":" | [al_str(al_len(Mtxt)) | [":" | [Mname | [":" | [al_str(al_len(Mname)) | al_cons("mod:", Acc)]]]]]]]]
            )
    end.

%% Pre-encode the shared `"script:<len>:<src>\n" + mods` SHA-256 preimage suffix in one flat `bytes-concat`.
% local
% -spec xar_build_key_body_blob(string(), list(xar_vecres())) -> string().
xar_build_key_body_blob(Src, Mods) ->
    Acc0 = ["\n", Src, ":", al_str(al_len(Src)), "script:"],
    bytes_concat(lists:reverse(xar_key_push_mods_rev(Mods, Acc0))).

%% Compute an untrusted zero-fork speculative hint key reusing a pre-built script+mods payload blob.
% local
% -spec xar_compute_hint_key_blob(xar_opts(), string(), any(), string(), any(), string()) -> string().
xar_compute_hint_key_blob(Opts, Rp1, St1, Rp2, St2, BodyBlob) ->
    FastFp = (Rp1 ++ ":" ++ al_str(al_nth(0, St1)) ++ ":" ++ al_str(al_nth(1, St1)) ++ ":" ++ al_str(al_nth(2, St1)) ++ "\n" ++ Rp2 ++ ":" ++ al_str(al_nth(0, St2)) ++ ":" ++ al_str(al_nth(1, St2)) ++ ":" ++ al_str(al_nth(2, St2))),
    Tier = case al_truthy(al_map_get_or(Opts, "o2", nil)) of
        true -> "O2";
        false -> "O1"
    end,
    Tc = case al_truthy(al_map_get_or(Opts, "no-typecheck", nil)) of
        true -> "no-tc";
        false -> case al_truthy(al_map_get_or(Opts, "strict-types", nil)) of
            true -> "strict";
            false -> "tc"
        end
    end,
    Caps = al_map_get_or(Opts, "caps", nil),
    CapsK = case (Caps =:= nil orelse Caps =:= []) of
        true -> "-";
        false -> ("=" ++ Caps)
    end,
    CcK = case al_truthy(al_map_get_or(Opts, "check-contracts", nil)) of
        true -> "1";
        false -> "0"
    end,
    FastK = case al_truthy(al_map_get_or(Opts, "fast", nil)) of
        true -> "1";
        false -> "0"
    end,
    ShakeK = case al_truthy(al_map_get_or(Opts, "shake", nil)) of
        true -> "1";
        false -> "0"
    end,
    Parts = [
        "alien-run-hint-v1\n",
        "tier:",
        al_str(al_len(Tier)),
        ":",
        Tier,
        "\n",
        "tc:",
        al_str(al_len(Tc)),
        ":",
        Tc,
        "\n",
        "caps:",
        al_str(al_len(CapsK)),
        ":",
        CapsK,
        "\n",
        "contracts:",
        al_str(al_len(CcK)),
        ":",
        CcK,
        "\n",
        "fast:",
        al_str(al_len(FastK)),
        ":",
        FastK,
        "\n",
        "shake:",
        al_str(al_len(ShakeK)),
        ":",
        ShakeK,
        "\n",
        "tools:",
        al_str(al_len(FastFp)),
        ":",
        FastFp,
        "\n",
        BodyBlob
    ],
    xar_sha256_hex(bytes_concat(Parts)).

%% Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
% -spec xar_compute_hint_key(xar_opts(), string(), any(), string(), any(), string(), list(xar_vecres())) -> string().
xar_compute_hint_key(Opts, Rp1, St1, Rp2, St2, Src, Mods) ->
    xar_compute_hint_key_blob(Opts, Rp1, St1, Rp2, St2, xar_build_key_body_blob(Src, Mods)).

%% Compute the alien-run-v3 SHA-256 hex cache key reusing a pre-built script+mods payload blob (v3 retires v2
%% entries, which predate the entrypoint check and could cache a silently no-op entrypoint-less binary).
% local
% -spec xar_compute_cache_key_blob(xar_opts(), string(), string()) -> string().
xar_compute_cache_key_blob(Opts, ToolFp, BodyBlob) ->
    Tier = case al_truthy(al_map_get_or(Opts, "o2", nil)) of
        true -> "O2";
        false -> "O1"
    end,
    Tc = case al_truthy(al_map_get_or(Opts, "no-typecheck", nil)) of
        true -> "no-tc";
        false -> case al_truthy(al_map_get_or(Opts, "strict-types", nil)) of
            true -> "strict";
            false -> "tc"
        end
    end,
    Caps = al_map_get_or(Opts, "caps", nil),
    CapsK = case (Caps =:= nil orelse Caps =:= []) of
        true -> "-";
        false -> ("=" ++ Caps)
    end,
    CcK = case al_truthy(al_map_get_or(Opts, "check-contracts", nil)) of
        true -> "1";
        false -> "0"
    end,
    FastK = case al_truthy(al_map_get_or(Opts, "fast", nil)) of
        true -> "1";
        false -> "0"
    end,
    ShakeK = case al_truthy(al_map_get_or(Opts, "shake", nil)) of
        true -> "1";
        false -> "0"
    end,
    Parts = [
        "alien-run-v3\n",
        "tier:",
        al_str(al_len(Tier)),
        ":",
        Tier,
        "\n",
        "tc:",
        al_str(al_len(Tc)),
        ":",
        Tc,
        "\n",
        "caps:",
        al_str(al_len(CapsK)),
        ":",
        CapsK,
        "\n",
        "contracts:",
        al_str(al_len(CcK)),
        ":",
        CcK,
        "\n",
        "fast:",
        al_str(al_len(FastK)),
        ":",
        FastK,
        "\n",
        "shake:",
        al_str(al_len(ShakeK)),
        ":",
        ShakeK,
        "\n",
        "tools:",
        al_str(al_len(ToolFp)),
        ":",
        ToolFp,
        "\n",
        BodyBlob
    ],
    xar_sha256_hex(bytes_concat(Parts)).

%% Compute the alien-run-v3 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
% -spec xar_compute_cache_key(xar_opts(), string(), string(), list(xar_vecres())) -> string().
xar_compute_cache_key(Opts, ToolFp, Src, Mods) ->
    xar_compute_cache_key_blob(Opts, ToolFp, xar_build_key_body_blob(Src, Mods)).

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
                                [xar_ensure_cache_dir('tmp-c', ProcEnv, ProcSt, Mnts)]
                            )
                        end
                    end;
                    false -> xar_let_ok(
                        (tmp_c(xar_default_tmp_cache(ProcEnv, ProcSt)))(),
                        [xar_ensure_cache_dir('tmp-c', ProcEnv, ProcSt, Mnts)]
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

%% Compile script into a private staging directory inside cache-dir and atomically publish sidecar, binary, and optional
%% hint; returns #(changed) without publishing when a source changed while compiling, so the caller re-hashes and retries.
% !caps: (!fs !exec !try)
% -spec xar_cache_compile_store(string(), string(), any(), string(), string(), any(), xar_opts(), string(), string()) -> xar_vecres().
xar_cache_compile_store(CacheDir, Key, HintKey, Cli, Compiler, LibDir, Opts, ScriptPath, ToolFp) ->
    xar_let_ok_with(
        e(al_vec(['sys-err', e])),
        (stage_dir(xar_mktemp_dir_in(CacheDir, ".tmp.stage")))(),
        [begin
            _Sw = xar_sweep_stale_temps(CacheDir, 'stage-dir'),
            StagedBin = xar_path_join('stage-dir', "script"),
            StagedSha = xar_path_join('stage-dir', "script.sha256"),
            Entry = xar_path_join(CacheDir, ("script-" ++ Key)),
            Sidecar = (Entry ++ ".sha256"),
            Cres = xar_compile_to_bin(Cli, Compiler, LibDir, Opts, ScriptPath, StagedBin),
            case (not (al_vec_get_or(Cres, 0, err) =:= ok)) of
                true -> xar_rm_temp_dir('stage-dir'),
                Cres;
                false -> case (not al_truthy(xar_sources_still_match_p(Key, Opts, ToolFp, ScriptPath, LibDir))) of
                    true -> xar_rm_temp_dir('stage-dir'),
                    al_vec([changed, nil]);
                    false -> xar_cache_publish_staged('stage-dir', StagedBin, StagedSha, Entry, Sidecar, CacheDir, HintKey, Key)
                end
            end
        end]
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
                [begin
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
                end]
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

%% Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
% !caps: (!fs-ro !exec !try)
% -spec xar_verify_fast_warm_entry(string(), any(), string(), any(), string(), any(), string(), any(), string(), xar_opts(), string(), string()) -> xar_tagresult().
xar_verify_fast_warm_entry(CanonDir, StDir0, Sent, StSent, RpComp, StC1, RpCli, StC2, CandKey, Opts, BodyBlob, UidStr) ->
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
                            RealKey = xar_compute_cache_key_blob(Opts, ToolFp, BodyBlob),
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
                            CanonDir = xar_realpath(Clean),
                            case ((CanonDir =:= nil orelse CanonDir =:= []) orelse
                                (not al_truthy(xar_posix_dac_mount_p(Mnts, CanonDir)))) of
                                true -> [miss];
                                false ->
                                    Sent = xar_path_join(CanonDir, ".alien-run-v2-owner"),
                                    StSent = sys_lstat(Sent),
                                    RpComp = xar_realpath(Compiler),
                                    RpCli = xar_realpath(Cli),
                                    case ((not (al_truthy(xar_reg_stat_p(StSent)) andalso ((al_nth(2, StSent) band 4095) =:= 384))) orelse
                                        (RpComp =:= nil orelse RpComp =:= []) orelse
                                        (RpCli =:= nil orelse RpCli =:= [])) of
                                        true -> [miss];
                                        false ->
                                            StC1 = sys_lstat(RpComp),
                                            StC2 = sys_lstat(RpCli),
                                            case ((not al_truthy(xar_reg_stat_p(StC1))) orelse (not al_truthy(xar_reg_stat_p(StC2)))) of
                                                true -> [miss];
                                                false ->
                                                    BodyBlob = xar_build_key_body_blob(Src, Mods),
                                                    Hkey = xar_compute_hint_key_blob(Opts, RpComp, StC1, RpCli, StC2, BodyBlob),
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
                                                                BodyBlob,
                                                                UidStr
                                                            )
                                                    end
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
        [begin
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
                        [begin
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
                                            Sres = xar_cache_compile_store('cache-dir', Key, Hkey, Cli, Compiler, LibDir, Opts, ScriptPath, 'tool-fp'),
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
                        end]
                    )
                end
            end
        end]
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
                                                                                    false -> case (not al_truthy(xar_uint_str_p(al_car(Rest)))) of
                                                                                        true -> al_cons(nil, ("invalid integer for " ++ A ++ ": " ++ al_car(Rest)));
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

%% Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
% !caps: !exec
% -spec xar_st_inode_stamp(string()) -> string().
xar_st_inode_stamp(Path) ->
    Ex = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", Path],
        ""
    ),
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
    ShCmd = (["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", Tmpdir] ++ Cmd),
    T0 = sys_time_ns(),
    Ex = sys_exec(ShCmd, ""),
    T1 = sys_time_ns(),
    al_vec([xar_norm_rc(al_nth(0, Ex)), al_nth(1, Ex), al_nth(2, Ex), (T1 - T0)]).

%% Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
% !caps: (!io !exec)
% -spec xar_st_exec_env_nocache(string(), xar_strlist()) -> xar_vecres().
xar_st_exec_env_nocache(Tmpdir, Cmd) ->
    ShCmd = ([
    "/bin/sh",
    "-c",
    "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
    "_",
    Tmpdir
] ++ Cmd),
    T0 = sys_time_ns(),
    Ex = sys_exec(ShCmd, ""),
    T1 = sys_time_ns(),
    al_vec([xar_norm_rc(al_nth(0, Ex)), al_nth(1, Ex), al_nth(2, Ex), (T1 - T0)]).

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

%% Read stat inode:nlink string for path via stat -c '%i:%h' to verify hardlink rejection and inode replacement.
% !caps: !exec
% -spec xar_st_ino_nlink(string()) -> string().
xar_st_ino_nlink(Path) ->
    Ex = sys_exec(["stat", "-c", "%i:%h", "--", Path], ""),
    Out = xar_trim(al_nth(1, Ex)),
    case (al_nth(0, Ex) =:= 0) of
        true -> Out;
        false -> ""
    end.

%% Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
% !caps: (!io !fs !exec !try)
% -spec xar_st_run_audit_checks(string(), string(), string(), xar_strlist(), string(), string(), string(), list(integer())) -> list(integer()).
xar_st_run_audit_checks(SelfExe, Cli, Compiler, Base, Work, CacheDir, FastScript, St0) ->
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
    R160 = xar_st_exec((Base ++ ["--cache-dir", HlCache, "--build-only", HlScript])),
    HlBin = xar_trim(al_vec_get_or(R160, 1, "")),
    HlSha = (HlBin ++ ".sha256"),
    HlSent = xar_path_join(HlCache, ".alien-run-v2-owner"),
    In1 = xar_st_ino_nlink(HlBin),
    _L1 = sys_exec(["ln", "--", HlBin, xar_path_join(HlOther, "b1")], ""),
    _L2 = sys_exec(["ln", "--", HlSent, xar_path_join(HlOther, "s1")], ""),
    R161 = xar_st_exec((Base ++ ["--cache-dir", HlCache, HlScript])),
    In2 = xar_st_ino_nlink(HlBin),
    Sn2 = xar_st_ino_nlink(HlSent),
    _L3 = sys_exec(["ln", "--", HlBin, xar_path_join(HlOther, "b2")], ""),
    R162 = xar_st_exec((Base ++ ["--cache-dir", HlCache, HlScript])),
    In3 = xar_st_ino_nlink(HlBin),
    Sh3 = xar_st_ino_nlink(HlSha),
    _L4 = sys_exec(["ln", "--", HlSha, xar_path_join(HlOther, "h4")], ""),
    R163 = xar_st_exec((Base ++ ["--cache-dir", HlCache, HlScript])),
    Sh4 = xar_st_ino_nlink(HlSha),
    Ok16 = case (al_vec_get_or(R160, 0, 1) =:= 0) of
        true ->
            case (al_vec_get_or(R161, 0, 1) =:= 0) of
                true ->
                    case (al_vec_get_or(R161, 1, "") =:= "hl-ok\n") of
                        true ->
                            case (not (In1 =:= In2)) of
                                true ->
                                    case al_truthy(xar_ends_with_p(In2, ":1")) of
                                        true ->
                                            case al_truthy(xar_ends_with_p(Sn2, ":1")) of
                                                true ->
                                                    case (al_vec_get_or(R162, 0, 1) =:= 0) of
                                                        true ->
                                                            case (al_vec_get_or(R162, 1, "") =:= "hl-ok\n") of
                                                                true ->
                                                                    case (not (In2 =:= In3)) of
                                                                        true ->
                                                                            case al_truthy(xar_ends_with_p(In3, ":1")) of
                                                                                true ->
                                                                                    case (al_vec_get_or(R163, 0, 1) =:= 0) of
                                                                                        true ->
                                                                                            case (al_vec_get_or(R163, 1, "") =:= "hl-ok\n") of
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
    St17 = xar_st_record(
        Ok17,
        "xar-realpath preserves trailing '/' on symlink targets",
        case al_truthy(Ok17) of
            true -> "file/ -> nil, dir/ -> dir";
            false -> "trailing-slash mismatch"
        end,
        St16
    ),
    F3Sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; " ++ "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; " ++ "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; " ++ "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; " ++ "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " ++ "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " ++ "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); " ++ "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); " ++ "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; " ++ "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; " ++ "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; " ++ "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; " ++ "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; " ++ "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; " ++ "exit 0"),
    R18 = xar_st_exec(["/bin/sh", "-c", F3Sh, "_", Work, SelfExe, Cli, Compiler, FastScript, CacheDir]),
    Ok18 = (al_vec_get_or(R18, 0, 1) =:= 0),
    St18 = xar_st_record(
        Ok18,
        "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)",
        case al_truthy(Ok18) of
            true -> "CWD hijack & lib injection blocked";
            false -> ("rc=" ++ al_str(al_vec_get_or(R18, 0, -1)) ++ " " ++ al_vec_get_or(R18, 2, ""))
        end,
        St17
    ),
    F4Sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; " ++ "mkdir -p \"$w/fp/build\"; " ++ "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; " ++ "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; " ++ "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; " ++ "sz=$(stat -c %s -- \"$w/fp/build/alien-compiler\"); mt=$(stat -c %Y -- \"$w/fp/build/alien-compiler\"); " ++ "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 755 \"$w/fp/build/c.new\"; " ++ "mv -f -- \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; touch -d \"@$mt\" -- \"$w/fp/build/alien-compiler\"; " ++ "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; " ++ "exit 0"),
    R19 = xar_st_exec(["/bin/sh", "-c", F4Sh, "_", Work, SelfExe, Cli, Compiler]),
    Ok19 = (al_vec_get_or(R19, 0, 1) =:= 0),
    St19 = xar_st_record(
        Ok19,
        "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)",
        case al_truthy(Ok19) of
            true -> "same-size/mtime swap caused cache miss";
            false -> ("rc=" ++ al_str(al_vec_get_or(R19, 0, -1)))
        end,
        St18
    ),
    F11Sh = ("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; " ++ "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; " ++ "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; " ++ "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); " ++ "[ \"$out\" = \"UNSET\" ]"),
    R20 = xar_st_exec((["/bin/sh", "-c", F11Sh, "_", Work, CacheDir] ++ Base)),
    Ok20 = (al_vec_get_or(R20, 0, 1) =:= 0),
    St20 = xar_st_record(
        Ok20,
        "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)",
        case al_truthy(Ok20) of
            true -> "ALIEN_SCRIPT_PATH=UNSET";
            false -> ("rc=" ++ al_str(al_vec_get_or(R20, 0, -1)) ++ " " ++ al_vec_get_or(R20, 2, ""))
        end,
        St19
    ),
    BfSh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " ++ "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; " ++ "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; " ++ "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; " ++ "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; " ++ "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; " ++ "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" " ++ "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " ++ "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; " ++ "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" " ++ "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" " ++ "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " ++ "[ \"$out2\" = \"fast-ok\" ]; [ \"$(stat -c '%a' -- \"$c0777\")\" = \"700\" ]; " ++ "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" " ++ "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); " ++ "[ \"$out3\" = \"fast-ok\" ]"),
    R21 = xar_st_exec(["/bin/sh", "-c", BfSh, "_", Work, SelfExe, Cli, Compiler, FastScript]),
    Ok21 = (al_vec_get_or(R21, 0, 1) =:= 0),
    St21 = xar_st_record(
        Ok21,
        "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]",
        case al_truthy(Ok21) of
            true -> "mktemp/0700/exec-ok hardened";
            false -> ("rc=" ++ al_str(al_vec_get_or(R21, 0, -1)) ++ " " ++ al_vec_get_or(R21, 2, ""))
        end,
        St20
    ),
    EqSh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " ++ "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; " ++ "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); " ++ "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]"),
    R22 = xar_st_exec(["/bin/sh", "-c", EqSh, "_", Work, SelfExe, Cli, Compiler, FastScript]),
    Ok22 = (al_vec_get_or(R22, 0, 1) =:= 0),
    St22 = xar_st_record(
        Ok22,
        "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths",
        case al_truthy(Ok22) of
            true -> "stderr clean on '=' cache path";
            false -> ("rc=" ++ al_str(al_vec_get_or(R22, 0, -1)) ++ " " ++ al_vec_get_or(R22, 2, ""))
        end,
        St21
    ),
    St22.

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
            ((al_vec_get_or(RTop, 0, 1) =:= 0) andalso
                (al_vec_get_or(RTop, 1, "") =:= "top-ran\n") andalso
                (al_vec_get_or(RCall, 0, 1) =:= 0) andalso
                (al_vec_get_or(RCall, 1, "") =:= "called-ran\n") andalso
                (al_vec_get_or(RMac, 0, 1) =:= 5) andalso
                (al_vec_get_or(RMac, 1, "") =:= "macro-ran\n") andalso
                (al_vec_get_or(RGen, 0, 1) =:= 6) andalso
                (al_vec_get_or(RGen, 1, "") =:= "generic-ran\n"));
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
        end ++ " top=" ++ al_str(al_vec_get_or(RTop, 0, -1)) ++ " call=" ++ al_str(al_vec_get_or(RCall, 0, -1)) ++ " macro=" ++ al_str(al_vec_get_or(RMac, 0, -1)) ++ " generic=" ++ al_str(al_vec_get_or(RGen, 0, -1)) ++ " cache-entries=" ++ al_str(Left))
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
    Ok25 = ((al_vec_get_or(R25a, 0, 1) =:= 0) andalso
        (al_vec_get_or(R25a, 1, "") =:= "v2\n") andalso
        (al_vec_get_or(R25b, 0, 1) =:= 0) andalso
        (al_vec_get_or(R25b, 1, "") =:= "v1\n")),
    St25 = xar_st_record(
        Ok25,
        "source edited mid-compile is never cached under the pre-edit key",
        case al_truthy(Ok25) of
            true -> "edit re-hashed & recompiled; restored source recompiled";
            false -> ("run1=" ++ xar_strip_one_nl(al_vec_get_or(R25a, 1, "")) ++ " run2=" ++ xar_strip_one_nl(al_vec_get_or(R25b, 1, "")) ++ " " ++ al_vec_get_or(R25a, 2, "") ++ al_vec_get_or(R25b, 2, ""))
        end,
        St24
    ),
    SwCache = xar_path_join(Work, "sweep_cache"),
    SwScript = xar_path_join(Work, "sweep_s.aln"),
    _Ws1 = write_file(SwScript, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n"),
    R26a = xar_st_exec((Base ++ ["--cache-dir", SwCache, SwScript])),
    SwSh = ("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; " ++ ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; " ++ "touch -d '2 days ago' -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\""),
    R26s = xar_st_exec(["/bin/sh", "-c", SwSh, "_", SwCache]),
    _Ws2 = write_file(SwScript, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n"),
    R26b = xar_st_exec((Base ++ ["--cache-dir", SwCache, SwScript])),
    Ok26 = case (al_vec_get_or(R26a, 0, 1) =:= 0) of
        true ->
            case (al_vec_get_or(R26s, 0, 1) =:= 0) of
                true ->
                    case (al_vec_get_or(R26b, 0, 1) =:= 0) of
                        true ->
                            case (al_vec_get_or(R26b, 1, "") =:= "sw2\n") of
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
            end;
        false -> nil
    end,
    St26 = xar_st_record(
        Ok26,
        "day-old staging dirs/temps of killed runs are swept on the next cold compile",
        case al_truthy(Ok26) of
            true -> "stale stage dir & hint temp removed; fresh stage dir kept";
            false -> ("rc=" ++ al_str(al_vec_get_or(R26a, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R26s, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R26b, 0, -1)) ++ " " ++ al_vec_get_or(R26s, 2, ""))
        end,
        St25
    ),
    St26.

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
    R10Pure = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--caps", "none", PureScript])),
    R10Io = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--caps", "none", IoScript])),
    R10IoOk = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--caps", "io", IoScript])),
    Ok10 = case (al_vec_get_or(R10Pure, 0, 1) =:= 0) of
        true ->
            case (not (al_vec_get_or(R10Io, 0, 0) =:= 0)) of
                true ->
                    case al_truthy(xar_str_contains_p(al_vec_get_or(R10Io, 2, ""), "Capability error")) of
                        true ->
                            ((al_vec_get_or(R10IoOk, 0, 1) =:= 0) andalso (al_vec_get_or(R10IoOk, 1, "") =:= "io-ok\n"));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    St10 = xar_st_record(
        Ok10,
        "--caps static isolation (pure ok, !io rejected under none)",
        ("pure=" ++ al_str(al_vec_get_or(R10Pure, 0, -1)) ++ ", io/none=" ++ al_str(al_vec_get_or(R10Io, 0, -1)) ++ ", io/io=" ++ al_str(al_vec_get_or(R10IoOk, 0, -1))),
        St0
    ),
    R11Ok = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--check-contracts", CcScript])),
    R11Req = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--check-contracts", CcScript, "req"])),
    R11Ens = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--check-contracts", CcScript, "ens"])),
    Ok11 = case (al_vec_get_or(R11Ok, 0, 1) =:= 0) of
        true ->
            case (al_vec_get_or(R11Ok, 1, "") =:= "6\n") of
                true ->
                    case (not (al_vec_get_or(R11Req, 0, 0) =:= 0)) of
                        true ->
                            case al_truthy(xar_str_contains_p(al_vec_get_or(R11Req, 2, ""), "Contract violation")) of
                                true ->
                                    case (not (al_vec_get_or(R11Ens, 0, 0) =:= 0)) of
                                        true ->
                                            xar_str_contains_p(al_vec_get_or(R11Ens, 2, ""), "Contract violation");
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
    St11 = xar_st_record(
        Ok11,
        "--check-contracts catches requires & ensures violations",
        ("ok=" ++ al_str(al_vec_get_or(R11Ok, 0, -1)) ++ ", req=" ++ al_str(al_vec_get_or(R11Req, 0, -1)) ++ ", ens=" ++ al_str(al_vec_get_or(R11Ens, 0, -1))),
        St10
    ),
    BBase = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--build-only", IoScript])),
    BO2 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "-O2", "--build-only", IoScript])),
    BCaps = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--caps", "io", "--build-only", IoScript])),
    BCc = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--check-contracts", "--build-only", IoScript])),
    BShk = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--shake", "--build-only", IoScript])),
    BFst = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--fast", "--build-only", IoScript])),
    Paths12 = [
        xar_strip_one_nl(al_vec_get_or(BBase, 1, "")),
        xar_strip_one_nl(al_vec_get_or(BO2, 1, "")),
        xar_strip_one_nl(al_vec_get_or(BCaps, 1, "")),
        xar_strip_one_nl(al_vec_get_or(BCc, 1, "")),
        xar_strip_one_nl(al_vec_get_or(BShk, 1, "")),
        xar_strip_one_nl(al_vec_get_or(BFst, 1, ""))
    ],
    StB0 = sys_lstat(al_car(Paths12)),
    StS0 = sys_lstat((al_car(Paths12) ++ ".sha256")),
    Ok12 = case (al_vec_get_or(BBase, 0, 1) =:= 0) of
        true ->
            case (al_vec_get_or(BO2, 0, 1) =:= 0) of
                true ->
                    case (al_vec_get_or(BCaps, 0, 1) =:= 0) of
                        true ->
                            case (al_vec_get_or(BCc, 0, 1) =:= 0) of
                                true ->
                                    case (al_vec_get_or(BShk, 0, 1) =:= 0) of
                                        true ->
                                            case (al_vec_get_or(BFst, 0, 1) =:= 0) of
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
    R13Sp = xar_st_exec((Base ++ ["--cache-dir", CacheDir, SpScript])),
    WantSp = xar_realpath(SpScript),
    R13Cold = xar_st_exec((Base ++ ["--cache-dir", CacheDir, FastScript])),
    R13Warm = xar_st_exec((Base ++ ["--cache-dir", CacheDir, FastScript])),
    Ok13 = ((al_vec_get_or(R13Sp, 0, 1) =:= 0) andalso
        (not (WantSp =:= nil orelse WantSp =:= [])) andalso
        (xar_strip_one_nl(al_vec_get_or(R13Sp, 1, "")) =:= WantSp) andalso
        (al_vec_get_or(R13Cold, 0, 1) =:= 0) andalso
        (al_vec_get_or(R13Cold, 1, "") =:= "fast-ok\n") andalso
        (al_vec_get_or(R13Warm, 0, 1) =:= 0) andalso
        (al_vec_get_or(R13Warm, 1, "") =:= "fast-ok\n") andalso
        (al_vec_get_or(R13Warm, 3, 0) < al_vec_get_or(R13Cold, 3, 0)) andalso
        (al_vec_get_or(R13Warm, 3, 0) < 50000000)),
    St13 = xar_st_record(
        Ok13,
        "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH",
        ("cold=" ++ xar_format_ms(al_vec_get_or(R13Cold, 3, 0)) ++ "ms, warm=" ++ xar_format_ms(al_vec_get_or(R13Warm, 3, 0)) ++ "ms"),
        St12
    ),
    St13.

%% Execute the 26-check built-in self-test suite in an isolated temporary workspace.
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
        [begin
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
            UnusedCache = xar_path_join(work, "unused_nocache_dir"),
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
            CmdApp = (Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, AppScript]),
            R1 = xar_st_exec(CmdApp),
            B1 = xar_st_exec((Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript])),
            Bin1 = xar_trim(al_vec_get_or(B1, 1, "")),
            Stamp1 = xar_st_inode_stamp(Bin1),
            Ok1 = case (al_vec_get_or(R1, 0, 1) =:= 0) of
                true ->
                    case (al_vec_get_or(R1, 1, "") =:= "val=15\n") of
                        true ->
                            case (al_vec_get_or(B1, 0, 1) =:= 0) of
                                true ->
                                    case al_truthy(xar_regular_file_p(Bin1)) of
                                        true ->
                                            xar_regular_file_p((Bin1 ++ ".sha256"));
                                        false -> nil
                                    end;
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
            Stamp2 = xar_st_inode_stamp(Bin1),
            Ok2 = ((al_vec_get_or(R2, 0, 1) =:= 0) andalso
                (al_vec_get_or(R2, 1, "") =:= "val=15\n") andalso
                (al_len(Stamp1) > 0) andalso
                (Stamp1 =:= Stamp2) andalso
                (al_vec_get_or(R2, 3, 0) < al_vec_get_or(R1, 3, 0))),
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
            B3 = xar_st_exec((Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript])),
            Bin3 = xar_trim(al_vec_get_or(B3, 1, "")),
            Ok3 = ((al_vec_get_or(R3, 0, 1) =:= 0) andalso
                (al_vec_get_or(R3, 1, "") =:= "val2=15\n") andalso
                (not (Bin3 =:= Bin1))),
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
            B4 = xar_st_exec((Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript])),
            Bin4 = xar_trim(al_vec_get_or(B4, 1, "")),
            Ok4 = ((al_vec_get_or(R4, 0, 1) =:= 0) andalso
                (al_vec_get_or(R4, 1, "") =:= "val2=42\n") andalso
                (not (Bin4 =:= Bin3))),
            St4 = xar_st_record(
                Ok4,
                "cache invalidation on transitive module change",
                case al_truthy(Ok4) of
                    true -> "new cache key";
                    false -> ("out=" ++ al_vec_get_or(R4, 1, ""))
                end,
                St3
            ),
            R5a = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ArgsScript, "--help", "--unknown", "-h", "--", "-j", "4"])),
            R5b = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--", ArgsScript, "--help"])),
            Ok5 = ((al_vec_get_or(R5a, 0, 1) =:= 0) andalso
                (al_vec_get_or(R5a, 1, "") =:= "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") andalso
                (al_vec_get_or(R5b, 0, 1) =:= 0) andalso
                (al_vec_get_or(R5b, 1, "") =:= "(\"--help\")\n")),
            St5 = xar_st_record(
                Ok5,
                "verbatim argument forwarding (--help/--unknown/--)",
                case al_truthy(Ok5) of
                    true -> "forwarded exact";
                    false -> ("out=" ++ al_vec_get_or(R5a, 1, ""))
                end,
                St4
            ),
            E0 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "0"])),
            E1 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "1"])),
            E2 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "2"])),
            E42 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "42"])),
            Ok6 = ((al_vec_get_or(E0, 0, 1) =:= 0) andalso
                (al_vec_get_or(E1, 0, 0) =:= 1) andalso
                (al_vec_get_or(E2, 0, 0) =:= 2) andalso
                (al_vec_get_or(E42, 0, 0) =:= 42)),
            St6 = xar_st_record(
                Ok6,
                "exact exit code propagation (0, 1, 2, 42)",
                (al_str(al_vec_get_or(E0, 0, -1)) ++ "," ++ al_str(al_vec_get_or(E1, 0, -1)) ++ "," ++ al_str(al_vec_get_or(E2, 0, -1)) ++ "," ++ al_str(al_vec_get_or(E42, 0, -1))),
                St5
            ),
            B7 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--build-only", ArgsScript])),
            Bin7 = xar_strip_one_nl(al_vec_get_or(B7, 1, "")),
            D7 = case ((al_vec_get_or(B7, 0, 1) =:= 0) andalso
                al_truthy(xar_abs_path_p(Bin7)) andalso
                al_truthy(xar_executable_p(Bin7))) of
                true -> xar_st_exec([Bin7, "direct", "--ok"]);
                false -> al_vec([1, "", "", 0])
            end,
            Bad7 = xar_st_exec((Base ++ ["--build-only", "--no-cache", ArgsScript])),
            Ok7 = ((al_vec_get_or(B7, 0, 1) =:= 0) andalso
                (al_vec_get_or(D7, 0, 1) =:= 0) andalso
                (al_vec_get_or(D7, 1, "") =:= "(\"direct\" \"--ok\")\n") andalso
                (al_vec_get_or(Bad7, 0, 0) =:= 2)),
            St7 = xar_st_record(
                Ok7,
                "--build-only direct exec + --no-cache conflict (rc=2)",
                case al_truthy(Ok7) of
                    true -> "verified";
                    false -> ("rc=" ++ al_str(al_vec_get_or(B7, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(D7, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(Bad7, 0, -1)))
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
            Ok8 = case (al_vec_get_or(R8a, 0, 1) =:= 0) of
                true ->
                    case (al_vec_get_or(R8a, 1, "") =:= "(\"nocache\")\n") of
                        true ->
                            case (Left8a =:= 0) of
                                true ->
                                    case (al_vec_get_or(R8b, 0, 0) =:= 42) of
                                        true ->
                                            case (Left8b =:= 0) of
                                                true ->
                                                    case (al_vec_get_or(R8c, 0, 1) =:= 0) of
                                                        true ->
                                                            case (al_vec_get_or(R8c, 1, "") =:= "(\"env-nocache\")\n") of
                                                                true ->
                                                                    case (Left8c =:= 0) of
                                                                        true ->
                                                                            case (not al_truthy(xar_dir_p(UnusedCache))) of
                                                                                true ->
                                                                                    case (al_vec_get_or(R8d, 0, 1) =:= 0) of
                                                                                        true ->
                                                                                            xar_regular_file_p(xar_strip_one_nl(al_vec_get_or(R8d, 1, "")));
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
            St8 = xar_st_record(
                Ok8,
                "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup",
                ("leftover=" ++ al_str(Left8a) ++ "," ++ al_str(Left8b) ++ "," ++ al_str(Left8c)),
                St7
            ),
            R9a = xar_st_exec((Base ++ ["--cache-dir", SymCache, ArgsScript])),
            R9b = xar_st_exec((Base ++ ["--cache-dir", (SymCache ++ " "), ArgsScript])),
            R9c = xar_st_exec(
                append(
                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", SymCache],
                    Base,
                    ["--cache-dir", "relcache", ArgsScript]
                )
            ),
            R9e = xar_st_exec((Base ++ ["--cache-dir", xar_path_join(work, "ghost/../sym_cache/sub"), ArgsScript])),
            DangSym = xar_path_join(work, "dang_sym"),
            _Ds9 = sys_exec(["ln", "-s", xar_path_join(RealSymTgt, "nonexistent"), DangSym], ""),
            R9j = xar_st_exec((Base ++ ["--cache-dir", xar_path_join(work, "ghost/../sym_cache/.."), ArgsScript])),
            R9k = xar_st_exec((Base ++ ["--cache-dir", xar_path_join(work, "ghost/../dang_sym/.."), ArgsScript])),
            R9l = xar_st_exec((Base ++ ["--cache-dir", xar_path_join(work, "ghost/../dang_sym/../sub"), ArgsScript])),
            SgidParent = xar_path_join(work, "sgid_parent"),
            _Sg1 = sys_mkdir(SgidParent),
            _Sg2 = sys_exec(["chmod", "--", "2755", SgidParent], ""),
            R9d = xar_st_exec((Base ++ ["--cache-dir", xar_path_join(SgidParent, "subcache"), ArgsScript, "sgid-ok"])),
            RealCwd9 = xar_path_join(work, "real_cwd9"),
            DangPwd9 = xar_path_join(work, "dangling_pwd9"),
            _Rc9 = sys_mkdir(RealCwd9),
            _Dp9 = sys_exec(["ln", "-s", xar_path_join(work, "no_such_dir/../real_cwd9"), DangPwd9], ""),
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
            R9g = xar_st_exec(
                append(
                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", SymWork],
                    Base,
                    ["--lib-dir", "lib", "--cache-dir", CacheDir, "./app.aln"]
                )
            ),
            R9h = xar_st_exec(
                append(
                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
                    Base,
                    ["--lib-dir", "sym_lib", "--cache-dir", CacheDir, "./app.aln"]
                )
            ),
            R9i = xar_st_exec(
                append(
                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
                    Base,
                    ["--lib-dir", "ghost/../sym_lib", "--cache-dir", CacheDir, "./app.aln"]
                )
            ),
            R9m = xar_st_exec(
                append(
                    ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
                    Base,
                    ["--lib-dir", "ghost/../sym_lib/../lib", "--cache-dir", CacheDir, "./app.aln"]
                )
            ),
            TgtCnt = xar_st_dir_entry_count(RealSymTgt),
            Ok9 = case (not (al_vec_get_or(R9a, 0, 0) =:= 0)) of
                true ->
                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9a, 2, ""), "symlink")) of
                        true ->
                            case (al_vec_get_or(R9b, 0, 1) =:= 0) of
                                true ->
                                    case (TgtCnt =:= 0) of
                                        true ->
                                            case (not (al_vec_get_or(R9c, 0, 0) =:= 0)) of
                                                true ->
                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9c, 2, ""), "symlink")) of
                                                        true ->
                                                            case (not (al_vec_get_or(R9e, 0, 0) =:= 0)) of
                                                                true ->
                                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9e, 2, ""), "symlink")) of
                                                                        true ->
                                                                            case (not (al_vec_get_or(R9j, 0, 0) =:= 0)) of
                                                                                true ->
                                                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9j, 2, ""), "symlink")) of
                                                                                        true ->
                                                                                            case (not (al_vec_get_or(R9k, 0, 0) =:= 0)) of
                                                                                                true ->
                                                                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9k, 2, ""), "symlink")) of
                                                                                                        true ->
                                                                                                            case (not (al_vec_get_or(R9l, 0, 0) =:= 0)) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9l, 2, ""), "symlink")) of
                                                                                                                        true ->
                                                                                                                            case (al_vec_get_or(R9d, 0, 1) =:= 0) of
                                                                                                                                true ->
                                                                                                                                    case (al_vec_get_or(R9d, 1, "") =:= "(\"sgid-ok\")\n") of
                                                                                                                                        true ->
                                                                                                                                            case (al_vec_get_or(R9f, 0, 1) =:= 0) of
                                                                                                                                                true ->
                                                                                                                                                    case (al_vec_get_or(R9f, 1, "") =:= "(\"dpwd-ok\")\n") of
                                                                                                                                                        true ->
                                                                                                                                                            case (al_vec_get_or(R9g, 0, 1) =:= 0) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (al_vec_get_or(R9g, 1, "") =:= "val2=42\n") of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (not (al_vec_get_or(R9h, 0, 0) =:= 0)) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9h, 2, ""), "symlink")) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (not (al_vec_get_or(R9i, 0, 0) =:= 0)) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xar_str_contains_p(al_vec_get_or(R9i, 2, ""), "symlink")) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (not (al_vec_get_or(R9m, 0, 0) =:= 0)) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    xar_str_contains_p(al_vec_get_or(R9m, 2, ""), "symlink");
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            St9 = xar_st_record(
                Ok9,
                "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)",
                ("rc=" ++ al_str(al_vec_get_or(R9a, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R9c, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R9e, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R9g, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R9h, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R9i, 0, -1)) ++ ", target-entries=" ++ al_str(TgtCnt)),
                St8
            ),
            St13 = xar_st_run_safety_and_speed(Base, work, CacheDir, St9),
            R14a = xar_st_exec((Base ++ ["--cache-dir", CacheDir, NotcScript])),
            R14b = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--no-typecheck", NotcScript])),
            R14c = xar_st_exec_tmpdir(TmpRoot, (Base ++ ["--no-cache", "--no-typecheck", NotcScript])),
            B14a = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--build-only", ArgsScript])),
            B14b = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--no-typecheck", "--build-only", ArgsScript])),
            Bin14a = xar_strip_one_nl(al_vec_get_or(B14a, 1, "")),
            Bin14b = xar_strip_one_nl(al_vec_get_or(B14b, 1, "")),
            Ok14 = case (not (al_vec_get_or(R14a, 0, 0) =:= 0)) of
                true ->
                    case (al_truthy(xar_str_contains_p(al_vec_get_or(R14a, 2, ""), "Type error")) orelse
                        al_truthy(xar_str_contains_p(al_vec_get_or(R14a, 1, ""), "Type error"))) of
                        true ->
                            case (al_vec_get_or(R14b, 0, 1) =:= 0) of
                                true ->
                                    case (al_vec_get_or(R14b, 1, "") =:= "2\n") of
                                        true ->
                                            case (al_vec_get_or(R14c, 0, 1) =:= 0) of
                                                true ->
                                                    case (al_vec_get_or(R14c, 1, "") =:= "2\n") of
                                                        true ->
                                                            case (al_vec_get_or(B14a, 0, 1) =:= 0) of
                                                                true ->
                                                                    case (al_vec_get_or(B14b, 0, 1) =:= 0) of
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
                    false -> ("rc=" ++ al_str(al_vec_get_or(R14a, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R14b, 0, -1)) ++ "/" ++ al_str(al_vec_get_or(R14c, 0, -1)))
                end,
                St13
            ),
            StrictScript = xar_path_join(work, "strict_ok.aln"),
            _W15 = write_file(StrictScript, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n"),
            R15Cf = xar_st_exec((Base ++ ["--strict-types", "--no-typecheck", StrictScript])),
            R15Run = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--strict-types", StrictScript])),
            B15d = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--build-only", StrictScript])),
            B15n = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--no-typecheck", "--build-only", StrictScript])),
            B15s = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--strict-types", "--build-only", StrictScript])),
            Bin15d = xar_strip_one_nl(al_vec_get_or(B15d, 1, "")),
            Bin15n = xar_strip_one_nl(al_vec_get_or(B15n, 1, "")),
            Bin15s = xar_strip_one_nl(al_vec_get_or(B15s, 1, "")),
            Ok15s = case (not (al_vec_get_or(R15Cf, 0, 0) =:= 0)) of
                true ->
                    case al_truthy(xar_str_contains_p(
                        al_vec_get_or(R15Cf, 2, ""),
                        "--strict-types cannot be combined with --no-typecheck"
                    )) of
                        true ->
                            case (al_vec_get_or(R15Run, 0, 1) =:= 0) of
                                true ->
                                    case (al_vec_get_or(R15Run, 1, "") =:= "strict-ok\n") of
                                        true ->
                                            case (al_vec_get_or(B15d, 0, 1) =:= 0) of
                                                true ->
                                                    case (al_vec_get_or(B15n, 0, 1) =:= 0) of
                                                        true ->
                                                            case (al_vec_get_or(B15s, 0, 1) =:= 0) of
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            St15s = xar_st_record(
                Ok15s,
                "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key",
                case al_truthy(Ok15s) of
                    true -> "3 distinct tc/no-tc/strict cache keys";
                    false -> ("cf=" ++ al_str(al_vec_get_or(R15Cf, 0, -1)) ++ " run=" ++ al_str(al_vec_get_or(R15Run, 0, -1)))
                end,
                St14
            ),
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
            StFinal = xar_st_run_entry_checks(CliAbs, Base, work, St23),
            xar_rm_temp_dir(work),
            print(("alien-run self-test: " ++ al_str(al_vec_get_or(StFinal, 0, 0)) ++ " passed, " ++ al_str(al_vec_get_or(StFinal, 1, 1)) ++ " failed")),
            case (al_vec_get_or(StFinal, 1, 1) =:= 0) of
                true -> 0;
                false -> 1
            end
        end]
    ).

%% Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
% !caps: (!io !fs !exec !try)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    Argv = sys_argv(),
    Argv0 = al_list_head_or(Argv, ""),
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    case (Args =:= nil orelse Args =:= []) of
        true -> xar_err("no script given (use --help for usage)", 2);
        false ->
            xar_let_ok_with(
                e(xar_err(e, 2)),
                (opts(xar_parse_args_loop(Args, xar_default_opts())))(),
                [case al_truthy(al_map_get_or(opts, "help", nil)) of
                    true -> xar_print_help();
                    false -> case al_truthy(al_map_get_or(opts, "self-test", nil)) of
                        true -> SelfExe = xar_real_self_exe(Argv0),
                        SelfDir = case al_truthy(xar_abs_path_p(SelfExe)) of
                            true -> xar_dirname(SelfExe);
                            false -> ""
                        end,
                        Mnts = xar_load_mountinfo(),
                        xar_run_self_test(opts, SelfExe, SelfDir, Mnts);
                        false -> case (al_truthy(al_map_get_or(opts, "strict-types", nil)) andalso
                            al_truthy(al_map_get_or(opts, "no-typecheck", nil))) of
                            true -> xar_err("--strict-types cannot be combined with --no-typecheck", 2);
                            false -> case (al_truthy(al_map_get_or(opts, "build-only", nil)) andalso
                                al_truthy(al_map_get_or(opts, "no-cache", nil))) of
                                true -> xar_err("--build-only cannot be combined with --no-cache", 2);
                                false -> case al_null(al_map_get_or(opts, "script", nil)) of
                                    true -> xar_err("missing <script.aln> (use --help for usage)", 2);
                                    false -> ScriptPath = al_map_get_or(opts, "script", ""),
                                    case ((al_len(ScriptPath) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(ScriptPath))) of
                                        true -> xar_err("invalid script path", 1);
                                        false -> case (not al_truthy(xar_regular_file_p(ScriptPath))) of
                                            true -> xar_err(("script file not found or not a regular file: " ++ ScriptPath), 1);
                                            false -> SelfDir_1 = xar_real_self_dir(Argv0),
                                            ProcEnv = xar_load_proc_env(),
                                            ProcSt = xar_load_proc_status(),
                                            Mnts_1 = xar_load_mountinfo(),
                                            xar_let_ok_with(
                                                e(xar_err(e, 1)),
                                                (cli(
                                                    xar_resolve_tool(
                                                        al_map_get_or(opts, "cli", nil),
                                                        SelfDir_1,
                                                        ["alien"],
                                                        "alien CLI",
                                                        "--cli",
                                                        Mnts_1
                                                    )
                                                ))(compiler(
                                                    xar_resolve_tool(
                                                        al_map_get_or(opts, "compiler", nil),
                                                        SelfDir_1,
                                                        ["alien-compiler", "xa_stage2"],
                                                        "compiler",
                                                        "--compiler",
                                                        Mnts_1
                                                    )
                                                )),
                                                [begin
                                                    RepoRoot = xar_detect_repo_root(SelfDir_1, cli),
                                                    xar_let_ok_with(
                                                        e(xar_err(e, 1)),
                                                        (lib_dir(xar_resolve_lib_dir(al_map_get_or(opts, "lib-dir", nil), RepoRoot)))(),
                                                        [begin
                                                            EnvNoCache = (xar_getenv(ProcEnv, "ALIEN_SCRIPT_NO_CACHE") =:= "1"),
                                                            NoCache = case al_map_get_or(opts, "no-cache", nil) of
                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                _ ->
                                                                    case al_truthy(EnvNoCache) of
                                                                        true ->
                                                                            (not al_truthy(al_map_get_or(opts, "build-only", nil)));
                                                                        false -> nil
                                                                    end
                                                            end,
                                                            case al_truthy(NoCache) of
                                                                true -> xar_run_no_cache(opts, cli, compiler, 'lib-dir');
                                                                false -> xar_run_cached(opts, cli, compiler, 'lib-dir', RepoRoot, ProcEnv, ProcSt, Mnts_1)
                                                            end
                                                        end]
                                                    )
                                                end]
                                            )
                                        end
                                    end
                                end
                            end
                        end
                    end
                end]
            )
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

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

