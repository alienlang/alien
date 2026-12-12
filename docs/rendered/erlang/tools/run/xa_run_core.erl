% [Alien pure view (erlang) | 174 fns, 0 structs | 53 effectful]
% effects: sys-exec=7, io=6
-module(alien_mod).
-export([xar_shell_argv/1, xar_write_stdout/1, xar_safe_sh_argv/2, xar_print_err_raw/2, xar_write_stderr/1, xar_forward_io/2, xar_norm_rc/1, xar_err/2, xar_hex_nibble/1, xar_hex_val/1, xar_bytes_to_hex_loop/4, xar_sha256_hex/1, xar_hex_char_p/1, xar_digit_byte_p/1, xar_str_all_bytes_loop/4, xar_hex64_p/1, xar_bad_ctrl_byte_p/1, xar_has_bad_ctrl_loop/3, xar_has_bad_ctrl_p/1, xar_strip_one_nl/1, xar_uint_str_p/1, xar_ws_byte_p/1, xar_trim_right/3, xar_trim/1, xar_last_slash/2, xar_strip_trailing_slashes/2, xar_dirname/1, xar_basename/1, xar_path_join/2, xar_abs_path_p/1, xar_explicit_path/1, xar_starts_with_dash_p/1, xar_match_at_loop/5, xar_str_contains_p/2, xar_str_list_contains_p/2, xar_format_ms/1, xar_lc_first/1, xar_split_slashes_loop/4, xar_split_slashes/1, xar_has_dot_seg_p/1, xar_try_read_file/1, xar_try_mmap_file/1, xar_load_proc_env/0, xar_proc_env_find_loop/5, xar_getenv/2, xar_split_ws_loop/5, xar_parse_proc_status_loop/5, xar_load_proc_status/0, xar_skip_spaces_loop/4, xar_parse_uint_slice_loop/4, xar_parse_uint_slice/3, xar_mount_prefix_at_p/5, xar_mountinfo_tail_in_line/3, xar_mount_collect_loop/6, xar_mount_has_mid_p/2, xar_mount_find_root_loop/3, xar_mount_find_same_child_loop/4, xar_mount_find_shallow_child_loop/6, xar_mount_walk_loop/3, xar_mount_resolve/2, xar_load_mountinfo/0, xar_mount_has_opt_loop/5, xar_posix_dac_fstype_p/1, xar_posix_dac_mount_p/2, xar_mount_exec_ok_p/2, xar_reg_stat_p/1, xar_dir_stat_p/1, xar_symlink_stat_p/1, xar_try_stat/1, xar_try_lstat/1, xar_regular_file_p/1, xar_dir_p/1, xar_executable_p/1, xar_exec_ok_slow_p/1, xar_exec_ok_p/2, xar_try_getcwd/0, xar_realpath_loop/4, xar_realpath/1, xar_logical_cwd/1, xar_walk_abs_symlink_stack/2, xar_walk_rel_symlink_stack/2, xar_check_abs_symlink_hit/1, xar_check_rel_symlink_hit/1, xar_mod_path_symlink_hit/1, xar_path_symlink_hit/2, xar_real_self_exe/1, xar_host_is_macos_p/0, xar_apple_os_symlink_target/1, xar_sh_portable_fns/0, xar_real_self_dir/1, xar_sh_trust_fns/0, xar_which/1, xar_join_abs_all/3, xar_probe_exec/2, xar_which_first/1, xar_resolve_tool/6, xar_detect_repo_root/2, xar_resolve_lib_dir/2, xar_mktemp_dir/1, xar_mktemp_dir_in/2, xar_rm_temp_dir/1, xar_hex_val_ci/1, xar_parse_hex_uint_loop/4, xar_parse_hex_uint/1, xar_split_byte_loop/6, xar_parse_stat_rec/1, xar_parse_stat_lines_loop/2, xar_stat_batch/2, xar_stat_rec_dir_0700_p/2, xar_stat_rec_reg_p/3, xar_stat_rec_any_reg_p/1, xar_stat_fingerprint/2, xar_parse_lisp/1, xar_ascii_tolower/1, xar_import_at_p/3, xar_may_have_import_p/1, xar_mod_seg_start_p/1, xar_mod_seg_char_p/1, xar_valid_mod_name_loop/5, xar_valid_mod_name_p/1, xar_split_mod_segs_loop/5, xar_split_mod_segs/1, xar_probe_mod_segs_loop/2, xar_probe_one_mod_root/2, xar_probe_mod_roots/3, xar_find_mod_file/3, xar_format_bad_mod_arg/1, xar_check_import_form/4, xar_scan_mod_children/4, xar_scan_ast_mods_loop/4, xar_scan_ast_mods_imports/1, xar_filter_ext_imports_loop/3, xar_format_cycle_loop/3, xar_push_visit_frames/3, xar_scan_file_imports/2, xar_resolve_dfs_loop/8, xar_collect_script_deps/2, xar_entry_diagnostic/4, xar_key_append_mods/2, xar_compute_hint_key/7, xar_compute_cache_key/4]).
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

%% Run a child alien-run with the shared BASE command prefix followed by the given arguments.
% @macro
xar_m_st_run(Base, Args) ->
    ['xar-st-exec', [append, Base, ([list] ++ Args)]].

%% True when a child run exited 0.
% @macro
xar_m_rc0(R) ->
    ['fx=', ['vec-get-or', R, 0, 1], 0].

%% True when a child run exited 0 and printed exactly OUT on stdout.
% @macro
xar_m_ok_out(R, Out) ->
    ['and', ['fx=', ['vec-get-or', R, 0, 1], 0], [equal, ['vec-get-or', R, 1, ""], Out]].

%% True when a child run failed with a nonzero exit and its stderr mentions SUB.
% @macro
xar_m_fail_has(R, Sub) ->
    ['and', ['not', ['fx=', ['vec-get-or', R, 0, 0], 0]], ['xar-str-contains-p', ['vec-get-or', R, 2, ""], Sub]].

%% Run a child alien-run like `xar-m-st-run`, but from working directory DIR (with CDPATH cleared).
% @macro
xar_m_st_run_in(Dir, Base, Args) ->
    ['xar-st-exec', [append, [list, "/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", Dir], Base, ([list] ++ Args)]].

%% A child run's stdout with one trailing newline stripped (e.g. a `--build-only` binary path).
% @macro
xar_m_out1(R) ->
    ['xar-strip-one-nl', ['vec-get-or', R, 1, ""]].

%% True when every listed child run failed with a nonzero exit and mentions SUB on stderr.
% @macro
xar_m_all_fail_has(Sub, Rs) ->
    case al_null(al_cdr(Rs)) of
        true -> ['xar-m-fail-has', al_car(Rs), Sub];
        false -> ['and', ['xar-m-fail-has', al_car(Rs), Sub], (['xar-m-all-fail-has'] ++ [Sub] ++ al_cdr(Rs))]
    end.

%% Render a child run's exit code (-1 when absent) for failure diagnostics.
% @macro
xar_m_rc_str(R) ->
    [str, ['vec-get-or', R, 0, -1]].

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
%% runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %i %Y %Z %s %f %A), `cm_d` applies a directory mode
%% clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
%% mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
% -spec xar_sh_portable_fns() -> string().
xar_sh_portable_fns() ->
    "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %i*) _so=\"$_so%i\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ".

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

%% Return true when `p` is an absolute path without `/.`, `/..`, or `//` components (already canonical if symlink-free).
% local
% -spec xar_abs_clean_p(string()) -> boolean().
xar_abs_clean_p(P) ->
    case al_truthy(xar_abs_path_p(P)) of
        true ->
            ((string_find(P, "//", 0) < 0) andalso
                (string_find(P, "/./", 0) < 0) andalso
                (string_find(P, "/../", 0) < 0) andalso
                (not ((al_len(P) >= 2) andalso (al_sub(P, al_wrap((al_len(P) - 2)), al_len(P)) =:= "/."))) andalso
                (not ((al_len(P) >= 3) andalso (al_sub(P, al_wrap((al_len(P) - 3)), al_len(P)) =:= "/.."))));
        false -> nil
    end.

%% Return the first regular, executable path from a candidate list, skipping `xar-realpath` when already canonical under `self-dir`.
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
                    case (al_truthy(xar_abs_clean_p(P)) andalso al_truthy(xar_reg_stat_p(xar_try_lstat(P)))) of
                        true -> P;
                        false ->
                            Rp = xar_realpath(P),
                            case (not (Rp =:= nil orelse Rp =:= [])) of
                                true -> Rp;
                                false -> P
                            end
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

%% Split a module name like 'sh' into relative directory and filename segments.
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

%% Pre-validate a module search root once (control chars, symlink-free prefix, and directory check) for repeated DFS lookups.
% local
% !caps: (!fs-ro !try)
% -spec xar_prep_mod_root(any()) -> xar_tagresult().
xar_prep_mod_root(Root) ->
    case ((Root =:= nil orelse Root =:= []) orelse (al_len(Root) =:= 0)) of
        true -> [missing];
        false -> case al_truthy(xar_has_bad_ctrl_p(Root)) of
            true -> al_cons(sec, ("Security error: invalid search root: " ++ Root));
            false -> Clean = xar_strip_trailing_slashes(Root, al_len(Root)),
            Shit = xar_mod_path_symlink_hit(Clean),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> al_cons(sec, ("Security error: refusing symlinked module path: " ++ Shit));
                false ->
                    St = xar_try_lstat(Clean),
                    case (not al_truthy(xar_dir_stat_p(St))) of
                        true -> [missing];
                        false -> al_cons(ok, Clean)
                    end
            end
        end
    end.

%% Probe a module under an already-validated search root descriptor without repeating ancestor lstat walks.
% local
% !caps: (!fs-ro !try)
% -spec xar_probe_prepped_root(xar_tagresult(), xar_strlist()) -> xar_tagresult().
xar_probe_prepped_root(Prep, Segs) ->
    case (al_car(Prep) =:= ok) of
        true -> xar_probe_mod_segs_loop(al_cdr(Prep), Segs);
        false -> Prep
    end.

%% Locate an imported module file using pre-validated entry-dir and lib-dir descriptors.
% local
% !caps: (!fs-ro !try)
% -spec xar_find_mod_file_prepped(string(), xar_tagresult(), xar_tagresult(), string(), any()) -> xar_tagresult().
xar_find_mod_file_prepped(ModName, EntryR, LibR, EntryDir, LibDir) ->
    case (not al_truthy(xar_valid_mod_name_p(ModName))) of
        true -> al_cons(err, ("Security error: invalid module name: " ++ ModName));
        false ->
            Segs = xar_split_mod_segs(ModName),
            R1 = xar_probe_prepped_root(EntryR, Segs),
            case (al_car(R1) =:= ok) of
                true -> R1;
                false -> case (al_car(R1) =:= sec) of
                    true -> al_cons(err, al_cdr(R1));
                    false -> case (not (LibDir =:= nil orelse LibDir =:= [])) of
                        true -> R2 = xar_probe_prepped_root(LibR, Segs),
                        case (al_car(R2) =:= ok) of
                            true -> R2;
                            false -> case (al_car(R2) =:= sec) of
                                true -> al_cons(err, al_cdr(R2));
                                false -> al_cons(err, ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir ++ " or " ++ LibDir))
                            end
                        end;
                        false -> al_cons(err, ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir))
                    end
                end
            end
    end.

%% Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
% !caps: (!fs-ro !try)
% -spec xar_probe_one_mod_root(any(), xar_strlist()) -> xar_tagresult().
xar_probe_one_mod_root(Root, Segs) ->
    xar_probe_prepped_root(xar_prep_mod_root(Root), Segs).

%% Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
% !caps: (!fs-ro !try)
% -spec xar_probe_mod_roots(string(), any(), xar_strlist()) -> xar_tagresult().
xar_probe_mod_roots(EntryDir, LibDir, Segs) ->
    R1 = xar_probe_one_mod_root(EntryDir, Segs),
    case (not (al_car(R1) =:= missing)) of
        true -> R1;
        false -> case (not (LibDir =:= nil orelse LibDir =:= [])) of
            true -> xar_probe_one_mod_root(LibDir, Segs);
            false -> [missing]
        end
    end.

%% Locate an imported module file by probing the script's directory first and --lib-dir second.
% !caps: (!fs-ro !try)
% -spec xar_find_mod_file(string(), string(), any()) -> xar_tagresult().
xar_find_mod_file(ModName, EntryDir, LibDir) ->
    xar_find_mod_file_prepped(
        ModName,
        xar_prep_mod_root(EntryDir),
        xar_prep_mod_root(LibDir),
        EntryDir,
        LibDir
    ).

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

%% Finish one module-body child form whose head ends at HEND: validate it when it is an `(import ...)`, then
%% resume the child scan after it.
% local
% -spec xar_m_scan_mod_form(string(), integer(), integer(), boolean(), integer(), any(), xar_strset(), xar_strlist()) -> any().
xar_m_scan_mod_form(Txt, P, Hend, IsImp, N, CurMod, SeenImps, ImpsRev) ->
    End = xar_raw_skip_balanced(Txt, Hend, N, 1, nil),
    case (End < 0) of
        true -> {values, fallback, N, SeenImps, ImpsRev};
        false -> case al_truthy(IsImp) of
            true -> {values, St, A, B} = xar_check_raw_import(Txt, P, End, CurMod, SeenImps, ImpsRev),
            case (St =:= ok) of
                true -> xar_fast_scan_mod_children(Txt, End, N, CurMod, A, B);
                false -> {values, St, A, B, nil}
            end;
            false -> xar_fast_scan_mod_children(Txt, End, N, CurMod, SeenImps, ImpsRev)
        end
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
                                            xar_m_scan_mod_form(
                                                Txt,
                                                P,
                                                Hend,
                                                (xar_parse_one_sym(Txt, Hp, Hend) =:= import),
                                                N,
                                                CurMod,
                                                SeenImps,
                                                ImpsRev
                                            )
                                    end;
                                    false -> case ((Hc =:= 40) orelse
                                        (Hc =:= 34) orelse
                                        (Hc =:= 39) orelse
                                        (Hc =:= 96) orelse
                                        (Hc =:= 44) orelse
                                        ((Hc =:= 35) andalso (al_wrap((Hp + 1)) < N) andalso (al_at(Txt, al_wrap((Hp + 1))) =:= 40))) of
                                        true -> End = xar_raw_skip_balanced(Txt, Hp, N, 1, nil),
                                        case (End < 0) of
                                            true -> {values, fallback, N, SeenImps, ImpsRev};
                                            false -> xar_fast_scan_mod_children(Txt, End, N, CurMod, SeenImps, ImpsRev)
                                        end;
                                        false -> Hend_1 = bytes_scan_atom(Txt, Hp),
                                        xar_m_scan_mod_form(
                                            Txt,
                                            P,
                                            Hend_1,
                                            case (al_wrap((Hend_1 - Hp)) =:= 6) of true -> xar_import_at_p(Txt, Hp, N); false -> nil end,
                                            N,
                                            CurMod,
                                            SeenImps,
                                            ImpsRev
                                        )
                                    end
                                end
                            end
                    end;
                    false -> End_1 = xar_raw_skip_datum(Txt, P, N),
                    case (End_1 < 0) of
                        true -> {values, fallback, N, SeenImps, ImpsRev};
                        false -> case ((al_wrap((End_1 - P)) =:= 1) andalso (C =:= 46)) of
                            true -> {values, fallback, N, SeenImps, ImpsRev};
                            false -> xar_fast_scan_mod_children(Txt, End_1, N, CurMod, SeenImps, ImpsRev)
                        end
                    end
                end
            end
    end.

%% Finish one top-level form whose head symbol ends at HEND: validate an `import` head, descend into a
%% `module` body, or skip any other form, then resume the top-level scan after it.
% local
% -spec xar_m_scan_top_form(string(), integer(), integer(), any(), integer(), xar_strset(), xar_strset(), xar_strlist()) -> any().
xar_m_scan_top_form(Txt, P, Hend, Kind, N, Inlines, SeenImps, ImpsRev) ->
    case (Kind =:= import) of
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
        false -> case (Kind =:= module) of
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
                                        false -> xar_m_scan_top_form(Txt, P, Hend, xar_parse_one_sym(Txt, Hp, Hend), N, Inlines, SeenImps, ImpsRev)
                                    end;
                                    false -> case ((Hc =:= 40) orelse
                                        (Hc =:= 34) orelse
                                        (Hc =:= 39) orelse
                                        (Hc =:= 96) orelse
                                        (Hc =:= 44) orelse
                                        ((Hc =:= 35) andalso (al_wrap((Hp + 1)) < N) andalso (al_at(Txt, al_wrap((Hp + 1))) =:= 40))) of
                                        true -> End = xar_raw_skip_balanced(Txt, Hp, N, 1, nil),
                                        case (End < 0) of
                                            true -> {values, fallback, nil, nil};
                                            false -> xar_fast_scan_top(Txt, End, N, Inlines, SeenImps, ImpsRev)
                                        end;
                                        false -> Hend_1 = bytes_scan_atom(Txt, Hp),
                                        Hlen = al_wrap((Hend_1 - Hp)),
                                        Kind = case ((Hlen =:= 6) andalso al_truthy(xar_import_at_p(Txt, Hp, N))) of
                                            true -> import;
                                            false -> case ((Hlen =:= 6) andalso al_truthy(xar_module_at_p(Txt, Hp, N))) of
                                                true -> module;
                                                false -> nil
                                            end
                                        end,
                                        xar_m_scan_top_form(Txt, P, Hend_1, Kind, N, Inlines, SeenImps, ImpsRev)
                                    end
                                end
                            end
                    end;
                    false -> End_1 = xar_raw_skip_datum(Txt, P, N),
                    case ((End_1 < 0) orelse ((al_wrap((End_1 - P)) =:= 1) andalso (C =:= 46))) of
                        true -> {values, fallback, nil, nil};
                        false -> xar_fast_scan_top(Txt, End_1, N, Inlines, SeenImps, ImpsRev)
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

%% Iteratively resolve transitive external (import ...) dependencies using pre-validated search roots.
% local
% !caps: (!fs-ro !try)
% -spec xar_resolve_dfs_prepped(list(any()), xar_strset(), xar_strlist(), xar_strset(), integer(), list(xar_vecres()), string(), any(), xar_tagresult(), xar_tagresult()) -> xar_result().
xar_resolve_dfs_prepped(Stack, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir, EntryR, LibR) ->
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
                    xar_resolve_dfs_prepped(
                        Rem,
                        maps:remove(Mname, Visiting),
                        al_cdr(Active),
                        al_put(Visited, Mname, true),
                        Cnt,
                        al_cons(al_vec([Mname, Mpath, Mtxt]), OrderedRev),
                        EntryDir,
                        LibDir,
                        EntryR,
                        LibR
                    );
                false ->
                    Depth = al_nth(2, Fr),
                    case maps:is_key(Mname, Visited) of
                        true -> xar_resolve_dfs_prepped(
                            Rem,
                            Visiting,
                            Active,
                            Visited,
                            Cnt,
                            OrderedRev,
                            EntryDir,
                            LibDir,
                            EntryR,
                            LibR
                        );
                        false -> case maps:is_key(Mname, Visiting) of
                            true -> al_cons(nil, ("Module error: circular import detected: " ++ xar_format_cycle_loop(Active, Mname, [Mname])));
                            false -> case (Depth > 64) of
                                true -> al_cons(nil, "Module error: import recursion depth exceeds limit (64)");
                                false -> case (Cnt >= 256) of
                                    true -> al_cons(nil, "Module error: resolved module count exceeds limit (256)");
                                    false -> xar_let_err_with(
                                        e(al_cons(nil, e)),
                                        (mpath(xar_find_mod_file_prepped(Mname, EntryR, LibR, EntryDir, LibDir)))(),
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
                                                        xar_resolve_dfs_prepped(
                                                            St2,
                                                            al_put(Visiting, Mname, true),
                                                            al_cons(Mname, Active),
                                                            Visited,
                                                            al_wrap((Cnt + 1)),
                                                            OrderedRev,
                                                            EntryDir,
                                                            LibDir,
                                                            EntryR,
                                                            LibR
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

%% Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
% !caps: (!fs-ro !try)
% -spec xar_resolve_dfs_loop(list(any()), xar_strset(), xar_strlist(), xar_strset(), integer(), list(xar_vecres()), string(), any()) -> xar_result().
xar_resolve_dfs_loop(Stack, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir) ->
    xar_resolve_dfs_prepped(
        Stack,
        Visiting,
        Active,
        Visited,
        Cnt,
        OrderedRev,
        EntryDir,
        LibDir,
        xar_prep_mod_root(EntryDir),
        xar_prep_mod_root(LibDir)
    ).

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

%% Pre-hash the shared `"script:<len>:<src>\n" + mods` payload once into a 64-hex SHA-256 digest so hint and real keys never hash sources twice.
% local
% -spec xar_build_key_body_sha(string(), list(xar_vecres())) -> string().
xar_build_key_body_sha(Src, Mods) ->
    xar_sha256_hex(xar_build_key_body_blob(Src, Mods)).

%% Compute an untrusted zero-fork speculative hint key reusing a precomputed 64-hex `body-sha`.
% local
% -spec xar_compute_hint_key_sha(xar_opts(), string(), any(), string(), any(), string()) -> string().
xar_compute_hint_key_sha(Opts, Rp1, St1, Rp2, St2, BodySha) ->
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
        "alien-run-hint-v2\n",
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
        "body:",
        BodySha,
        "\n"
    ],
    xar_sha256_hex(bytes_concat(Parts)).

%% Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
% -spec xar_compute_hint_key(xar_opts(), string(), any(), string(), any(), string(), list(xar_vecres())) -> string().
xar_compute_hint_key(Opts, Rp1, St1, Rp2, St2, Src, Mods) ->
    xar_compute_hint_key_sha(Opts, Rp1, St1, Rp2, St2, xar_build_key_body_sha(Src, Mods)).

%% Compute the alien-run-v4 SHA-256 hex cache key reusing a precomputed 64-hex `body-sha` (eliminating duplicate source hashing on warm hits).
% local
% -spec xar_compute_cache_key_sha(xar_opts(), string(), string()) -> string().
xar_compute_cache_key_sha(Opts, ToolFp, BodySha) ->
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
        "alien-run-v4\n",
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
        "body:",
        BodySha,
        "\n"
    ],
    xar_sha256_hex(bytes_concat(Parts)).

%% Compute the alien-run-v4 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
% -spec xar_compute_cache_key(xar_opts(), string(), string(), list(xar_vecres())) -> string().
xar_compute_cache_key(Opts, ToolFp, Src, Mods) ->
    xar_compute_cache_key_sha(Opts, ToolFp, xar_build_key_body_sha(Src, Mods)).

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

