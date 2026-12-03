% [Alien pure view (erlang) | 108 fns, 0 structs | 49 effectful]
% effects: sys-exec=22
-module(alien_mod).
-export([xar_write_stdout/1, xar_print_err_raw/2, xar_write_stderr/1, xar_forward_io/2, xar_norm_rc/1, xar_err/2, xar_hex_nibble/1, xar_bytes_to_hex_loop/4, xar_sha256_hex/1, xar_hex_char_p/1, xar_hex64_loop/3, xar_hex64_p/1, xar_bad_ctrl_byte_p/1, xar_has_bad_ctrl_loop/3, xar_has_bad_ctrl_p/1, xar_strip_one_nl/1, xar_uint_str_loop/3, xar_uint_str_p/1, xar_ws_byte_p/1, xar_trim_left/3, xar_trim_right/3, xar_trim/1, xar_last_slash/2, xar_strip_trailing_slashes/2, xar_dirname/1, xar_basename/1, xar_path_join/2, xar_abs_path_p/1, xar_explicit_path/1, xar_starts_with_dash_p/1, xar_match_at_loop/5, xar_str_find_loop/5, xar_str_contains_p/2, xar_str_list_contains_p/2, xar_format_ms/1, xar_lc_first/1, xar_regular_file_p/1, xar_dir_p/1, xar_executable_p/1, xar_exec_ok_p/1, xar_path_symlink_hit/1, xar_realpath/1, xar_real_self_exe/1, xar_real_self_dir/1, xar_which/1, xar_join_abs_all/3, xar_probe_exec/1, xar_which_first/1, xar_resolve_tool/6, xar_detect_repo_root/2, xar_resolve_lib_dir/2, xar_mktemp_dir/1, xar_mktemp_dir_in/2, xar_rm_temp_dir/1, xar_stat_fingerprint/2, xar_parse_lisp/1, xar_ascii_tolower/1, xar_import_at_p/3, xar_may_have_import_loop/3, xar_may_have_import_p/1, xar_mod_seg_start_p/1, xar_mod_seg_char_p/1, xar_valid_mod_name_loop/5, xar_valid_mod_name_p/1, xar_split_mod_segs_loop/5, xar_split_mod_segs/1, xar_mod_probe_args_loop/2, xar_probe_mod_roots/3, xar_find_mod_file/3, xar_format_bad_mod_arg/1, xar_check_import_form/4, xar_scan_mod_children/4, xar_scan_ast_mods_loop/4, xar_scan_ast_mods_imports/1, xar_filter_ext_imports_loop/3, xar_format_cycle_loop/3, xar_push_visit_frames/3, xar_scan_file_imports/2, xar_try_read_file/1, xar_resolve_dfs_loop/8, xar_collect_script_deps/2, xar_key_append_mods/2, xar_compute_cache_key/4, xar_ensure_cache_dir/1, xar_get_env_cache/0, xar_default_tmp_cache/0, xar_resolve_cache_dir/2, xar_cache_check/2, xar_build_alien_cmd/6, xar_compile_to_bin/6, xar_cache_compile_store/7, xar_run_compiled/2, xar_report_compile_fail/1, xar_run_no_cache/4, xar_run_cached/5, xar_print_help/0, xar_default_opts/0, xar_take_opt/4, xar_parse_args_loop/2, xar_st_record/4, xar_st_inode_stamp/1, xar_st_dir_entry_count/1, xar_st_count_real_entries/2, xar_st_base_cmd/4, xar_st_exec/1, xar_st_exec_tmpdir/2, xar_run_self_test/3, xa_cli_main/0]).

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

%% Write non-empty text to stdout without duplicating a trailing newline.
% !caps: !io
xar_write_stdout(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, -1) =:= 10) of
            true -> print(al_sub(S, 0, al_wrap((N - 1))));
            false -> print(S)
        end
    end.

%% Write non-empty text to fd 2 via print-err without duplicating a trailing newline.
% !caps: !io
xar_print_err_raw(S, N) ->
    case (al_at(S, -1) =:= 10) of
        true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
        false -> print_err(S)
    end.

%% Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
% !caps: (!io !fs-ro)
xar_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(sys_stat("/dev/stderr"))) of
            true -> xar_print_err_raw(S, N);
            false -> xar_write_stdout(S)
        end
    end.

%% Relay captured child stdout and stderr faithfully without adding spurious blank lines.
% !caps: (!io !fs-ro)
xar_forward_io(Out, Err) ->
    xar_write_stdout(Out),
    xar_write_stderr(Err),
    nil.

%% Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
xar_norm_rc(Rc) ->
    case (Rc < 0) of
        true -> al_wrap((128 + al_wrap((0 - Rc))));
        false -> Rc
    end.

%% Print an alien-run error line to stderr and return the requested process exit code.
% !caps: (!io !fs-ro)
xar_err(Msg, Code) ->
    xar_write_stderr(("alien-run: error: " ++ Msg ++ "\n")),
    Code.

%% Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
xar_hex_nibble(V) ->
    case (V < 10) of
        true -> bytes_byte(al_wrap((48 + V)));
        false -> bytes_byte(al_wrap((87 + V)))
    end.

%% Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
xar_bytes_to_hex_loop(B, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(B, I),
            xar_bytes_to_hex_loop(B, al_wrap((I + 1)), N, [xar_hex_nibble((C band 15)) | [xar_hex_nibble(((C bsr 4) band 15)) | Acc]])
    end.

%% Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
xar_sha256_hex(S) ->
    Raw = sha256(S),
    xar_bytes_to_hex_loop(Raw, 0, al_len(Raw), nil).

%% Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
xar_hex_char_p(C) ->
    (((C >= 48) andalso (C =< 57)) orelse ((C >= 97) andalso (C =< 102))).

%% Tail-recursively verify that every byte of a string is lowercase hexadecimal.
xar_hex64_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xar_hex_char_p(al_at(S, I))) of
            true -> xar_hex64_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
xar_hex64_p(S) ->
    case is_list(S) of true -> case (al_len(S) =:= 64) of true -> xar_hex64_loop(S, 0, 64); false -> nil end; false -> nil end.

%% Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
xar_bad_ctrl_byte_p(Cc) ->
    ((Cc < 32) orelse (Cc =:= 127)).

%% Tail-recursively scan a string for disallowed ASCII control bytes.
xar_has_bad_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xar_bad_ctrl_byte_p(al_at(S, I))) of
            true -> true;
            false -> xar_has_bad_ctrl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return true if a string contains any unsafe control byte.
xar_has_bad_ctrl_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xar_has_bad_ctrl_loop(S, 0, al_len(S))
    end.

%% Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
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

%% Tail-recursively check that every byte in a string is an ASCII decimal digit ('0'-'9').
xar_uint_str_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case ((al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
            true -> xar_uint_str_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Validate that a string is a non-empty unsigned ASCII decimal integer.
xar_uint_str_p(S) ->
    case is_list(S) of true -> case (al_len(S) > 0) of true -> xar_uint_str_loop(S, 0, al_len(S)); false -> nil end; false -> nil end.

%% Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
xar_ws_byte_p(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Advance past leading ASCII whitespace to find the first non-blank index.
xar_trim_left(S, I, N) ->
    case (I >= N) of
        true -> I;
        false -> case al_truthy(xar_ws_byte_p(al_at(S, I))) of
            true -> xar_trim_left(S, al_wrap((I + 1)), N);
            false -> I
        end
    end.

%% Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
xar_trim_right(S, Lo, Hi) ->
    case (Hi =< Lo) of
        true -> Lo;
        false -> case al_truthy(xar_ws_byte_p(al_at(S, al_wrap((Hi - 1))))) of
            true -> xar_trim_right(S, Lo, al_wrap((Hi - 1)));
            false -> Hi
        end
    end.

%% Strip leading and trailing ASCII whitespace, returning empty string for nil.
xar_trim(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> "";
        false ->
            N = al_len(S),
            Lo = xar_trim_left(S, 0, N),
            Hi = xar_trim_right(S, Lo, N),
            al_sub(S, Lo, Hi)
    end.

%% Scan backward to find the last '/' separator in a path, or -1 if none.
xar_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xar_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Strip trailing slashes from a POSIX path while preserving root "/".
xar_strip_trailing_slashes(Path, Hi) ->
    case ((Hi > 1) andalso (al_at(Path, al_wrap((Hi - 1))) =:= 47)) of
        true -> xar_strip_trailing_slashes(Path, al_wrap((Hi - 1)));
        false -> al_sub(Path, 0, Hi)
    end.

%% Return the parent directory portion of a POSIX path.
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
xar_abs_path_p(P) ->
    ((not (P =:= nil orelse P =:= [])) andalso (al_len(P) > 0) andalso (al_at(P, 0) =:= 47)).

%% Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
xar_explicit_path(P) ->
    case ((P =:= nil orelse P =:= []) orelse (al_len(P) =:= 0) orelse (xar_last_slash(P, al_wrap((al_len(P) - 1))) >= 0)) of
        true -> P;
        false -> ("./" ++ P)
    end.

%% Test whether a CLI token begins with '-'.
xar_starts_with_dash_p(S) ->
    ((not (S =:= nil orelse S =:= [])) andalso (al_len(S) > 0) andalso (al_at(S, 0) =:= 45)).

%% Compare needle bytes against haystack starting at pos.
xar_match_at_loop(Hay, Pos, Needle, J, Nlen) ->
    case (J >= Nlen) of
        true -> true;
        false -> case (al_at(Hay, al_wrap((Pos + J))) =:= al_at(Needle, J)) of
            true -> xar_match_at_loop(Hay, Pos, Needle, al_wrap((J + 1)), Nlen);
            false -> nil
        end
    end.

%% Linearly scan haystack positions for the first occurrence of needle.
xar_str_find_loop(Hay, Pos, Maxpos, Needle, Nlen) ->
    case (Pos > Maxpos) of
        true -> -1;
        false -> case al_truthy(xar_match_at_loop(Hay, Pos, Needle, 0, Nlen)) of
            true -> Pos;
            false -> xar_str_find_loop(Hay, al_wrap((Pos + 1)), Maxpos, Needle, Nlen)
        end
    end.

%% Return true if needle occurs anywhere inside haystack.
xar_str_contains_p(Hay, Needle) ->
    case ((Hay =:= nil orelse Hay =:= []) orelse (Needle =:= nil orelse Needle =:= [])) of
        true -> nil;
        false ->
            Hlen = al_len(Hay),
            Nlen = al_len(Needle),
            case (Nlen =:= 0) of
                true -> true;
                false -> case (Nlen > Hlen) of
                    true -> nil;
                    false -> (xar_str_find_loop(Hay, 0, al_wrap((Hlen - Nlen)), Needle, Nlen) >= 0)
                end
            end
    end.

%% Test string list membership by structural equality.
xar_str_list_contains_p(Xs, Target) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Target) of
            true -> true;
            false -> xar_str_list_contains_p(al_cdr(Xs), Target)
        end
    end.

%% Format a nanosecond duration as milliseconds rounded to one decimal place.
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
xar_lc_first(Msg) ->
    case (is_list(Msg) andalso (al_len(Msg) > 0)) of
        true -> (string:lowercase(al_sub(Msg, 0, 1)) ++ al_sub(Msg, 1, al_len(Msg)));
        false -> Msg
    end.

%% Check via sys-stat that a path exists and is a regular file (S_IFREG).
% !caps: !fs-ro
xar_regular_file_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_truthy(al_nth(3, St))) andalso ((al_nth(2, St) band 61440) =:= 32768)).

%% Check via sys-stat that a path exists and is a directory.
% !caps: !fs-ro
xar_dir_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_null(al_nth(3, St)))).

%% Check via sys-stat that a non-directory path has at least one execute permission bit.
% !caps: !fs-ro
xar_executable_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_truthy(al_nth(3, St))) andalso (not ((al_nth(2, St) band 73) =:= 0))).

%% Verify via shell test -x that the current user actually has execute permission on path.
% !caps: !exec
xar_exec_ok_p(Path) ->
    (al_nth(0, sys_exec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", Path], "")) =:= 0).

%% Walk every prefix component of a path (expanding logical $PWD for relative paths) and return the first symlink found.
% !caps: !exec
xar_path_symlink_hit(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xar_has_bad_ctrl_p(Path)) of
            true -> Path;
            false -> ShCmd = ("PATH=/usr/bin:/bin; p=\"$1\"; " ++ "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "[ -n \"$p\" ] || exit 0; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; " ++ "while [ -n \"$p\" ]; do " ++ "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "[ -n \"$seg\" ] || continue; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; " ++ "done; exit 0"),
            Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Path], ""),
            case (al_nth(0, Ex) =:= 2) of
                true -> al_nth(1, Ex);
                false -> nil
            end
        end
    end.

%% Resolve canonical absolute path via readlink -f, stripping only the single trailing newline.
% !caps: !exec
xar_realpath(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(Path))) of
        true -> nil;
        false ->
            Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f -- \"$1\" 2>/dev/null", "_", Path], ""),
            Out = xar_strip_one_nl(al_nth(1, Ex)),
            case ((al_nth(0, Ex) =:= 0) andalso al_truthy(xar_abs_path_p(Out))) of
                true -> Out;
                false -> nil
            end
    end.

%% Return the canonical absolute path of the running executable via /proc/$PPID/exe, falling back to argv0.
% !caps: !exec
xar_real_self_exe(Argv0) ->
    Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], ""),
    Out = xar_strip_one_nl(al_nth(1, Ex)),
    case ((al_nth(0, Ex) =:= 0) andalso (al_len(Out) > 1) andalso al_truthy(xar_abs_path_p(Out))) of
        true -> Out;
        false -> case al_truthy(xar_abs_path_p(Argv0)) of
            true -> Argv0;
            false -> ""
        end
    end.

%% Return the canonical directory containing the running executable, or "" when unknown.
% !caps: !exec
xar_real_self_dir(Argv0) ->
    Exe = xar_real_self_exe(Argv0),
    case al_truthy(xar_abs_path_p(Exe)) of
        true -> xar_dirname(Exe);
        false -> ""
    end.

%% Resolve a binary name on PATH, accepting only absolute executable hits to prevent CWD hijacking.
% !caps: (!fs-ro !exec)
xar_which(Name) ->
    Ex = sys_exec(["/bin/sh", "-c", "p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) [ -x \"$p\" ] && printf %s \"$p\" ;; esac", "_", Name], ""),
    Rc = al_nth(0, Ex),
    Out = xar_strip_one_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso al_truthy(xar_abs_path_p(Out)) andalso al_truthy(xar_regular_file_p(Out)) andalso al_truthy(xar_executable_p(Out))) of
        true -> Out;
        false -> nil
    end.

%% Join candidate binary names onto an absolute directory path for sibling probing.
xar_join_abs_all(Dir, Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = case al_truthy(xar_abs_path_p(Dir)) of
                true -> xar_path_join(Dir, al_car(Names));
                false -> ""
            end,
            xar_join_abs_all(Dir, al_cdr(Names), [P | Acc])
    end.

%% Return the first regular, executable path from a candidate list, canonicalizing relative hits.
% !caps: (!fs-ro !exec)
xar_probe_exec(Paths) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> nil;
        false ->
            P = al_car(Paths),
            case ((not (P =:= nil orelse P =:= [])) andalso (al_len(P) > 0) andalso al_truthy(xar_regular_file_p(P)) andalso al_truthy(xar_executable_p(P)) andalso al_truthy(xar_exec_ok_p(P))) of
                true ->
                    Rp = xar_realpath(P),
                    case (not (Rp =:= nil orelse Rp =:= [])) of
                        true -> Rp;
                        false -> P
                    end;
                false -> xar_probe_exec(al_cdr(Paths))
            end
    end.

%% Search candidate binary names on trusted PATH and return the first hit.
% !caps: (!fs-ro !exec)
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

%% Resolve an explicit or auto-discovered helper binary (sibling of self, build/ fallback, or trusted PATH).
% !caps: (!fs-ro !exec)
xar_resolve_tool(Explicit, SelfDir, Names, RelFallbacks, Label, Flag) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true ->
            case ((al_len(Explicit) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(Explicit))) of
                true -> [nil | (Label ++ " binary path is invalid")];
                false -> Ep = xar_explicit_path(Explicit),
                case (not al_truthy(xar_regular_file_p(Ep))) of
                    true -> [nil | (Label ++ " binary not found: " ++ Explicit)];
                    false -> case (not (al_truthy(xar_executable_p(Ep)) andalso al_truthy(xar_exec_ok_p(Ep)))) of
                        true -> [nil | (Label ++ " binary is not executable: " ++ Explicit)];
                        false -> [true | Ep]
                    end
                end
            end;
        false ->
            Sib = xar_probe_exec(xar_join_abs_all(SelfDir, Names, nil)),
            case (not (Sib =:= nil orelse Sib =:= [])) of
                true -> [true | Sib];
                false ->
                    Rel = xar_probe_exec(RelFallbacks),
                    case (not (Rel =:= nil orelse Rel =:= [])) of
                        true -> [true | Rel];
                        false ->
                            Wh = xar_which_first(Names),
                            case (not (Wh =:= nil orelse Wh =:= [])) of
                                true -> [true | Wh];
                                false -> [nil | ("no native " ++ al_car(Names) ++ " found (pass " ++ Flag ++ " <path> or run 'make all')")]
                            end
                    end
            end
    end.

%% Detect the Alien repository root from the runner's build/ parent, CLI's build/ parent, or CWD with Alien markers.
% !caps: (!fs-ro !exec)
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
            false -> Cwd = xar_realpath("."),
            case ((not (Cwd =:= nil orelse Cwd =:= [])) andalso (al_truthy(xar_regular_file_p(xar_path_join(Cwd, "src/xa_compiler_all.aln"))) orelse al_truthy(xar_regular_file_p(xar_path_join(Cwd, "lib/macros.aln"))))) of
                true -> Cwd;
                false -> nil
            end
        end
    end.

%% Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
% !caps: (!fs-ro !exec)
xar_resolve_lib_dir(Explicit, RepoRoot) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true -> case ((al_len(Explicit) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(Explicit))) of
            true -> [nil | ("--lib-dir is invalid: " ++ Explicit)];
            false -> Shit = xar_path_symlink_hit(Explicit),
            case (not (Shit =:= nil orelse Shit =:= [])) of
                true -> [nil | ("Security error: refusing symlinked --lib-dir path: " ++ Shit)];
                false -> case (not al_truthy(xar_dir_p(Explicit))) of
                    true -> [nil | ("--lib-dir is not an existing directory: " ++ Explicit)];
                    false -> [true | Explicit]
                end
            end
        end;
        false -> case (RepoRoot =:= nil orelse RepoRoot =:= []) of
            true -> [true];
            false -> Cand = xar_path_join(RepoRoot, "lib"),
            case (al_truthy(xar_dir_p(Cand)) andalso al_null(xar_path_symlink_hit(Cand))) of
                true -> [true | Cand];
                false -> [true]
            end
        end
    end.

%% Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
% !caps: !exec
xar_mktemp_dir(Pfx) ->
    Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", Pfx], ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    case ((Rc =:= 0) andalso (al_len(Out) > 0)) of
        true -> [true | Out];
        false -> [nil | "failed to create private temporary directory"]
    end.

%% Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
% !caps: !exec
xar_mktemp_dir_in(Parent, Pfx) ->
    Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", Parent, Pfx], ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    case ((Rc =:= 0) andalso (al_len(Out) > 0)) of
        true -> [true | Out];
        false -> [nil | "failed to create staging directory in cache"]
    end.

%% Recursively delete a temporary directory created by alien-run.
% !caps: !exec
xar_rm_temp_dir(Dir) ->
    case ((not (Dir =:= nil orelse Dir =:= [])) andalso (al_len(Dir) > 0)) of
        true ->
            _ = sys_exec(["rm", "-rf", "--", Dir], ""),
            nil;
        false -> nil
    end.

%% Compute stable stat fingerprints (dev:ino:size:mtime:ctime) for compiler and CLI binaries.
% !caps: !exec
xar_stat_fingerprint(Compiler, Cli) ->
    ShCmd = ("PATH=/usr/bin:/bin; " ++ "a=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$1\" 2>/dev/null) || exit 1; " ++ "b=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$2\" 2>/dev/null) || exit 1; " ++ "printf '%s\\n%s' \"$a\" \"$b\""),
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Compiler, Cli], ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    case ((Rc =:= 0) andalso (al_len(Out) > 0)) of
        true -> [true | Out];
        false -> [nil | "failed to stat compiler/CLI binaries for cache fingerprint"]
    end.

%% Parse Alien source via builtin parse-lisp under xa-try, normalizing errors to (nil . msg).
% !caps: !try
xar_parse_lisp(Src) ->
    R = al_try(fun() -> parse_lisp(Src) end),
    case (al_at(R, 0) =:= ok) of
        true -> [true | al_at(R, 1)];
        false -> [nil | xar_lc_first(al_at(R, 1))]
    end.

%% Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
xar_ascii_tolower(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

%% Test whether the 6 bytes at index i spell 'import' case-insensitively.
xar_import_at_p(S, I, N) ->
    ((al_wrap((I + 6)) =< N) andalso (xar_ascii_tolower(al_at(S, I)) =:= 105) andalso (xar_ascii_tolower(al_at(S, al_wrap((I + 1)))) =:= 109) andalso (xar_ascii_tolower(al_at(S, al_wrap((I + 2)))) =:= 112) andalso (xar_ascii_tolower(al_at(S, al_wrap((I + 3)))) =:= 111) andalso (xar_ascii_tolower(al_at(S, al_wrap((I + 4)))) =:= 114) andalso (xar_ascii_tolower(al_at(S, al_wrap((I + 5)))) =:= 116)).

%% Conservative prescan for any potential import form or '|'/'\' escape that requires full parsing.
xar_may_have_import_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xar_import_at_p(S, I, N)) of
            true -> true;
            false -> case (al_at(S, I) =:= 124) of
                true -> true;
                false -> case (al_at(S, I) =:= 92) of
                    true -> true;
                    false -> xar_may_have_import_loop(S, al_wrap((I + 1)), N)
                end
            end
        end
    end.

%% Return true if source text could contain an (import ...) form and needs AST import scanning.
xar_may_have_import_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xar_may_have_import_loop(S, 0, al_len(S))
    end.

%% Check whether a byte is a valid leading character of a module segment (letter or underscore).
xar_mod_seg_start_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
xar_mod_seg_char_p(C) ->
    case xar_mod_seg_start_p(C) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (((C >= 48) andalso (C =< 57)) orelse (C =:= 45)) end.

%% Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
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
xar_split_mod_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse([al_sub(S, Start, N) | Acc]);
        false -> case (al_at(S, I) =:= 46) of
            true -> xar_split_mod_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), [al_sub(S, Start, I) | Acc]);
            false -> xar_split_mod_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Split a module name like 'exp.sh' into relative directory and filename segments.
xar_split_mod_segs(Name) ->
    xar_split_mod_segs_loop(Name, 0, al_len(Name), 0, nil).

%% Convert module path segments into shell arguments, appending '.aln' to the leaf filename.
xar_mod_probe_args_loop(Segs, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Segs)) of
            true -> lists:reverse([(al_car(Segs) ++ ".aln") | Acc]);
            false -> xar_mod_probe_args_loop(al_cdr(Segs), [al_car(Segs) | Acc])
        end
    end.

%% Safely probe a module under entry-dir first and optional lib-dir second in one symlink-safe shell check.
% !caps: !exec
xar_probe_mod_roots(EntryDir, LibDir, Segs) ->
    case al_truthy(xar_has_bad_ctrl_p(EntryDir)) of
        true -> [sec | ("Security error: invalid search root: " ++ EntryDir)];
        false -> case ((not (LibDir =:= nil orelse LibDir =:= [])) andalso al_truthy(xar_has_bad_ctrl_p(LibDir))) of
            true -> [sec | ("Security error: invalid search root: " ++ LibDir)];
            false -> ShCmd = ("PATH=/usr/bin:/bin; r1=\"$1\"; r2=\"$2\"; shift 2; " ++ "probe_one() { " ++ "r=\"$1\"; shift; " ++ "while [ \"${#r}\" -gt 1 ]; do case \"$r\" in */) r=\"${r%/}\";; *) break;; esac; done; " ++ "[ -n \"$r\" ] || return 1; " ++ "p=\"$r\"; case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; " ++ "while [ -n \"$p\" ]; do " ++ "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "[ -n \"$seg\" ] || continue; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " ++ "done; " ++ "cur=\"$r\"; if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; " ++ "while [ \"$#\" -gt 1 ]; do " ++ "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; " ++ "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " ++ "if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; " ++ "shift; done; " ++ "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; " ++ "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " ++ "if [ ! -e \"$cur\" ]; then return 1; fi; " ++ "if [ ! -f \"$cur\" ]; then printf '%s' \"$cur\"; return 3; fi; " ++ "printf '%s' \"$cur\"; return 0; }; " ++ "probe_one \"$r1\" \"$@\"; rc=$?; " ++ "if [ \"$rc\" -ne 1 ]; then exit \"$rc\"; fi; " ++ "if [ -n \"$r2\" ]; then probe_one \"$r2\" \"$@\"; exit $?; fi; " ++ "exit 1"),
            Args = xar_mod_probe_args_loop(Segs, nil),
            Cmd = (["/bin/sh", "-c", ShCmd, "_", EntryDir, case (LibDir =:= nil orelse LibDir =:= []) of
    true -> "";
    false -> LibDir
end] ++ Args),
            Ex = sys_exec(Cmd, ""),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            case (Rc =:= 0) of
                true -> [ok | Out];
                false -> case (Rc =:= 2) of
                    true -> [sec | ("Security error: refusing symlinked module path: " ++ Out)];
                    false -> case (Rc =:= 3) of
                        true -> [sec | ("Security error: module path is not a regular file: " ++ Out)];
                        false -> [missing]
                    end
                end
            end
        end
    end.

%% Locate an imported module file by probing the script's directory first and --lib-dir second.
% !caps: !exec
xar_find_mod_file(ModName, EntryDir, LibDir) ->
    case (not al_truthy(xar_valid_mod_name_p(ModName))) of
        true -> [err | ("Security error: invalid module name: " ++ ModName)];
        false ->
            Segs = xar_split_mod_segs(ModName),
            R = xar_probe_mod_roots(EntryDir, LibDir, Segs),
            case (al_car(R) =:= ok) of
                true -> R;
                false -> case (al_car(R) =:= sec) of
                    true -> [err | al_cdr(R)];
                    false -> case (not (LibDir =:= nil orelse LibDir =:= [])) of
                        true -> [err | ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir ++ " or " ++ LibDir)];
                        false -> [err | ("Module error: module '" ++ ModName ++ "' not found in " ++ EntryDir)]
                    end
                end
            end
    end.

%% Format a non-symbol (import ...) argument for error diagnostics.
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
xar_check_import_form(Form, CurMod, SeenImps, ImpsRev) ->
    case (not al_pairp(al_cdr(Form))) of
        true -> [nil | "Security error: invalid module name: "];
        false ->
            Arg = al_car(al_cdr(Form)),
            case (not is_atom(Arg)) of
                true -> [nil | ("Security error: invalid module name: " ++ xar_format_bad_mod_arg(Arg))];
                false ->
                    Nm = al_str(Arg),
                    case (not al_truthy(xar_valid_mod_name_p(Nm))) of
                        true -> [nil | ("Security error: invalid module name: " ++ Nm)];
                        false -> case ((not (CurMod =:= nil orelse CurMod =:= [])) andalso (Nm =:= CurMod)) of
                            true -> [nil | ("Module error: circular import detected: " ++ CurMod ++ " -> " ++ CurMod)];
                            false -> case maps:is_key(Nm, SeenImps) of
                                true -> [true | [SeenImps | ImpsRev]];
                                false -> [true | [al_put(SeenImps, Nm, true) | [Nm | ImpsRev]]]
                            end
                        end
                    end
            end
    end.

%% Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
xar_scan_mod_children(Forms, CurMod, SeenImps, ImpsRev) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> [true | [SeenImps | ImpsRev]];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true -> xar_let_ok((ir(xar_check_import_form(F, CurMod, SeenImps, ImpsRev)))(), xar_scan_mod_children(al_cdr(Forms), CurMod, al_car(ir), al_cdr(ir)));
                false -> xar_scan_mod_children(al_cdr(Forms), CurMod, SeenImps, ImpsRev)
            end
    end.

%% Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
xar_scan_ast_mods_loop(Forms, Inlines, SeenImps, ImpsRev) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> [true | al_vec([Inlines, lists:reverse(ImpsRev)])];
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
                xar_let_ok((cr(case al_pairp(al_cdr(F)) of
    true -> xar_scan_mod_children(al_cdr(al_cdr(F)), Mname, SeenImps, ImpsRev);
    false -> [true | [SeenImps | ImpsRev]]
end))(), xar_scan_ast_mods_loop(al_cdr(Forms), In2, al_car(cr), al_cdr(cr)));
                false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                    true -> xar_let_ok((ir(xar_check_import_form(F, nil, SeenImps, ImpsRev)))(), xar_scan_ast_mods_loop(al_cdr(Forms), Inlines, al_car(ir), al_cdr(ir)));
                    false -> xar_scan_ast_mods_loop(al_cdr(Forms), Inlines, SeenImps, ImpsRev)
                end
            end
    end.

%% Extract inline module names and ordered external import names from parsed top-level AST forms.
xar_scan_ast_mods_imports(Forms) ->
    xar_scan_ast_mods_loop(Forms, #{}, #{}, nil).

%% Filter out inline-defined modules from an import list so only external file dependencies remain.
xar_filter_ext_imports_loop(Imps, Inlines, Acc) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(Imps),
            case maps:is_key(M, Inlines) of
                true -> xar_filter_ext_imports_loop(al_cdr(Imps), Inlines, Acc);
                false -> xar_filter_ext_imports_loop(al_cdr(Imps), Inlines, [M | Acc])
            end
    end.

%% Format a circular import chain from the active DFS stack for diagnostics.
xar_format_cycle_loop(Active, Target, Acc) ->
    case (Active =:= nil orelse Active =:= []) of
        true -> string_join([Target | Acc], " -> ");
        false ->
            M = al_car(Active),
            case (M =:= Target) of
                true -> string_join([M | Acc], " -> ");
                false -> xar_format_cycle_loop(al_cdr(Active), Target, [M | Acc])
            end
    end.

%% Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
xar_push_visit_frames(Imps, Depth, Stack) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> Stack;
        false -> xar_push_visit_frames(al_cdr(Imps), Depth, [[visit, al_car(Imps), Depth] | Stack])
    end.

%% Parse an Alien source file and extract its inline module names and import list.
% !caps: !try
xar_scan_file_imports(Path, Txt) ->
    xar_let_ok_with(e([nil | ("parse error in " ++ Path ++ ": " ++ e)]), (forms(xar_parse_lisp(Txt)))(), xar_scan_ast_mods_imports(forms)).

%% Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
% !caps: (!fs-ro !try)
xar_try_read_file(Path) ->
    R = al_try(fun() -> read_file(Path) end),
    case (al_at(R, 0) =:= ok) of
        true -> [true | al_at(R, 1)];
        false ->
            [nil | ("cannot read " ++ Path ++ ": " ++ case is_list(al_at(R, 1)) of
    true -> al_at(R, 1);
    false -> format_sexp(al_at(R, 1))
end)]
    end.

%% Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
% !caps: (!fs-ro !exec !try)
xar_resolve_dfs_loop(Stack, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir) ->
    case (Stack =:= nil orelse Stack =:= []) of
        true -> [true | lists:reverse(OrderedRev)];
        false ->
            Fr = al_car(Stack),
            Rem = al_cdr(Stack),
            Tag = al_car(Fr),
            Mname = al_nth(1, Fr),
            case (Tag =:= finish) of
                true ->
                    Mpath = al_nth(2, Fr),
                    Mtxt = al_nth(3, Fr),
                    xar_resolve_dfs_loop(Rem, maps:remove(Mname, Visiting), al_cdr(Active), al_put(Visited, Mname, true), Cnt, [al_vec([Mname, Mpath, Mtxt]) | OrderedRev], EntryDir, LibDir);
                false ->
                    Depth = al_nth(2, Fr),
                    case maps:is_key(Mname, Visited) of
                        true -> xar_resolve_dfs_loop(Rem, Visiting, Active, Visited, Cnt, OrderedRev, EntryDir, LibDir);
                        false -> case maps:is_key(Mname, Visiting) of
                            true -> [nil | ("Module error: circular import detected: " ++ xar_format_cycle_loop(Active, Mname, [Mname]))];
                            false -> case (Depth > 64) of
                                true -> [nil | "Module error: import recursion depth exceeds limit (64)"];
                                false -> case (Cnt >= 256) of
                                    true -> [nil | "Module error: resolved module count exceeds limit (256)"];
                                    false -> xar_let_err_with(e([nil | e]), (mpath(xar_find_mod_file(Mname, EntryDir, LibDir)))(), xar_let_ok((mtxt(xar_try_read_file(mpath)))(info(xar_scan_file_imports(mpath, mtxt))), begin
    Inlines = al_at(info, 0),
    Imps = al_at(info, 1),
    case (not maps:is_key(Mname, Inlines)) of
        true -> [nil | ("Module error: file " ++ mpath ++ " must declare (module " ++ Mname ++ " ...)")];
        false -> case al_truthy(xar_str_list_contains_p(Imps, Mname)) of
            true -> [nil | ("Module error: circular import detected: " ++ Mname ++ " -> " ++ Mname)];
            false -> ExtImps = xar_filter_ext_imports_loop(Imps, Inlines, nil),
            St1 = [[finish, Mname, mpath, mtxt] | Rem],
            St2 = xar_push_visit_frames(lists:reverse(ExtImps), al_wrap((Depth + 1)), St1),
            xar_resolve_dfs_loop(St2, al_put(Visiting, Mname, true), [Mname | Active], Visited, al_wrap((Cnt + 1)), OrderedRev, EntryDir, LibDir)
        end
    end
end))
                                end
                            end
                        end
                    end
            end
    end.

%% Read the script source and resolve all transitive imported modules into (t . #(src mods)).
% !caps: (!fs-ro !exec !try)
xar_collect_script_deps(ScriptPath, LibDir) ->
    xar_let_ok((src(xar_try_read_file(ScriptPath)))(), case (not al_truthy(xar_may_have_import_p(src))) of
    true -> [true | al_vec([src, nil])];
    false ->
        xar_let_ok((info(xar_scan_file_imports(ScriptPath, src)))(), begin
    Inlines = al_at(info, 0),
    Imps = al_at(info, 1),
    ExtImps = xar_filter_ext_imports_loop(Imps, Inlines, nil),
    case (ExtImps =:= nil orelse ExtImps =:= []) of
        true -> [true | al_vec([src, nil])];
        false ->
            EntryDir = xar_dirname(ScriptPath),
            InitSt = xar_push_visit_frames(lists:reverse(ExtImps), 1, nil),
            xar_let_ok((mods(xar_resolve_dfs_loop(InitSt, #{}, nil, #{}, 0, nil, EntryDir, LibDir)))(), [true | al_vec([src, mods])])
    end
end)
end).

%% Append length-framed module name and source byte entries onto the SHA-256 preimage list.
xar_key_append_mods(Mods, Acc) ->
    case (Mods =:= nil orelse Mods =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_car(Mods),
            Mname = al_at(M, 0),
            Mtxt = al_at(M, 2),
            Entry = bytes_concat(["mod:", al_str(al_len(Mname)), ":", Mname, ":", al_str(al_len(Mtxt)), ":", Mtxt, "\n"]),
            xar_key_append_mods(al_cdr(Mods), [Entry | Acc])
    end.

%% Compute the single SHA-256 hex cache key covering version tag, optimization tier, tool fingerprint, script, and transitive modules.
xar_compute_cache_key(O2, ToolFp, Src, Mods) ->
    Tier = case al_truthy(O2) of
        true -> "O2";
        false -> "O1"
    end,
    Hdr = ["alien-run-v1\n", "tier:", al_str(al_len(Tier)), ":", Tier, "\n", "tools:", al_str(al_len(ToolFp)), ":", ToolFp, "\n", "script:", al_str(al_len(Src)), ":", Src, "\n"],
    Parts = (Hdr ++ xar_key_append_mods(Mods, nil)),
    xar_sha256_hex(bytes_concat(Parts)).

%% Validate or create a mode-0700 user-owned non-symlink cache directory and return its canonical path.
% !caps: !exec
xar_ensure_cache_dir(Dir) ->
    case ((Dir =:= nil orelse Dir =:= []) orelse (al_len(Dir) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(Dir))) of
        true -> [nil | "invalid cache directory path"];
        false ->
            ShCmd = ("PATH=/usr/bin:/bin; d=\"$1\"; " ++ "p=\"$d\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " ++ "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " ++ "cur=\"/\"; p=\"${p#/}\"; " ++ "while [ -n \"$p\" ]; do " ++ "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " ++ "[ -n \"$seg\" ] || continue; " ++ "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " ++ "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; " ++ "done; " ++ "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " ++ "if [ -e \"$d\" ]; then " ++ "[ -d \"$d\" ] || exit 3; " ++ "me=$(id -u) || exit 1; " ++ "ow=$(stat -c '%u' -- \"$d\" 2>/dev/null) || exit 1; " ++ "[ \"$ow\" = \"$me\" ] || exit 4; " ++ "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " ++ "else " ++ "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " ++ "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " ++ "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " ++ "fi; " ++ "me=$(id -u) || exit 1; " ++ "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " ++ "[ \"$(stat -c '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " ++ "readlink -f -- \"$d\""),
            Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Dir], ""),
            Rc = al_nth(0, Ex),
            Out = xar_strip_one_nl(al_nth(1, Ex)),
            case ((Rc =:= 0) andalso al_truthy(xar_abs_path_p(Out))) of
                true -> [true | Out];
                false -> case (Rc =:= 2) of
                    true -> [nil | ("Security error: refusing symlinked cache directory: " ++ case (al_len(Out) > 0) of
    true -> Out;
    false -> Dir
end)];
                    false -> case (Rc =:= 3) of
                        true -> [nil | ("cache directory path is not a directory: " ++ Dir)];
                        false -> case (Rc =:= 4) of
                            true -> [nil | ("Security error: cache directory not owned by current user: " ++ Dir)];
                            false -> case (Rc =:= 5) of
                                true -> [nil | ("Security error: failed to enforce mode 0700 on cache directory: " ++ Dir)];
                                false -> case (Rc =:= 6) of
                                    true -> [nil | ("failed to create cache directory: " ++ Dir)];
                                    false -> [nil | ("failed to validate cache directory: " ++ Dir)]
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Read $ALIEN_SCRIPT_CACHE from the process environment, returning "" when unset.
% !caps: !exec
xar_get_env_cache() ->
    Ex = sys_exec(["/bin/sh", "-c", "printf %s \"${ALIEN_SCRIPT_CACHE:-}\""], ""),
    case (al_nth(0, Ex) =:= 0) of
        true -> al_nth(1, Ex);
        false -> ""
    end.

%% Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid>.
% !caps: !exec
xar_default_tmp_cache() ->
    Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\""], ""),
    Out = al_nth(1, Ex),
    case ((al_nth(0, Ex) =:= 0) andalso (al_len(Out) > 0)) of
        true -> [true | Out];
        false -> [nil | "failed to determine default temporary cache directory"]
    end.

%% Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
% !caps: !exec
xar_resolve_cache_dir(Explicit, RepoRoot) ->
    case (not (Explicit =:= nil orelse Explicit =:= [])) of
        true -> xar_ensure_cache_dir(Explicit);
        false ->
            EnvC = xar_get_env_cache(),
            case (al_len(EnvC) > 0) of
                true -> xar_ensure_cache_dir(EnvC);
                false -> case (not (RepoRoot =:= nil orelse RepoRoot =:= [])) of
                    true -> RepoC = xar_path_join(xar_path_join(RepoRoot, ".build_cache"), "scripts"),
                    R = xar_ensure_cache_dir(RepoC),
                    case al_truthy(al_car(R)) of
                        true -> R;
                        false -> case al_truthy(xar_str_contains_p(al_cdr(R), "Security error")) of
                            true -> R;
                            false -> xar_let_ok((tmp_c(xar_default_tmp_cache()))(), xar_ensure_cache_dir('tmp-c'))
                        end
                    end;
                    false -> xar_let_ok((tmp_c(xar_default_tmp_cache()))(), xar_ensure_cache_dir('tmp-c'))
                end
            end
    end.

%% Verify an existing cached binary and its .sha256 sidecar (ownership, non-symlink, executable, exact SHA-256 match).
% !caps: (!fs-ro !exec !try)
xar_cache_check(CacheDir, Key) ->
    Entry = xar_path_join(CacheDir, ("script-" ++ Key)),
    Sidecar = (Entry ++ ".sha256"),
    ShCmd = ("PATH=/usr/bin:/bin; me=$(id -u) || exit 1; " ++ "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(stat -c '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " ++ "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(stat -c '%u' -- \"$2\" 2>/dev/null)\" = \"$me\" ] || exit 1; " ++ "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(stat -c '%u' -- \"$3\" 2>/dev/null)\" = \"$me\" ] || exit 1; exit 0"),
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", CacheDir, Entry, Sidecar], ""),
    case (not (al_nth(0, Ex) =:= 0)) of
        true -> nil;
        false ->
            Sr = xar_try_read_file(Sidecar),
            case al_null(al_car(Sr)) of
                true -> nil;
                false ->
                    Want = xar_trim(al_cdr(Sr)),
                    case (not al_truthy(xar_hex64_p(Want))) of
                        true -> nil;
                        false ->
                            Br = xar_try_read_file(Entry),
                            case al_null(al_car(Br)) of
                                true -> nil;
                                false -> case (Want =:= xar_sha256_hex(al_cdr(Br))) of
                                    true -> [true | Entry];
                                    false -> nil
                                end
                            end
                    end
            end
    end.

%% Build the argv list for invoking the alien CLI to compile a script to an ELF binary.
xar_build_alien_cmd(Cli, Compiler, LibDir, O2, ScriptPath, OutBin) ->
    P0 = [Cli, "--compiler", Compiler],
    P1 = case (not (LibDir =:= nil orelse LibDir =:= [])) of
        true -> (P0 ++ ["--lib-dir", LibDir]);
        false -> P0
    end,
    P2 = case al_truthy(O2) of
        true -> (P1 ++ ["-O2"]);
        false -> P1
    end,
    SafeScript = case (al_truthy(xar_starts_with_dash_p(ScriptPath)) andalso (xar_last_slash(ScriptPath, al_wrap((al_len(ScriptPath) - 1))) < 0)) of
        true -> ("./" ++ ScriptPath);
        false -> ScriptPath
    end,
    (P2 ++ ["--file", SafeScript, "--bin", OutBin]).

%% Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
% !caps: !exec
xar_compile_to_bin(Cli, Compiler, LibDir, O2, ScriptPath, OutBin) ->
    Cmd = xar_build_alien_cmd(Cli, Compiler, LibDir, O2, ScriptPath, OutBin),
    Ex = sys_exec(Cmd, ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    Err = al_nth(2, Ex),
    case (Rc =:= 0) of
        true -> al_vec([ok, nil]);
        false -> al_vec([err, xar_norm_rc(Rc), Out, Err])
    end.

%% Compile script into a private staging directory inside cache-dir and atomically publish sidecar before binary.
% !caps: (!fs !exec !try)
xar_cache_compile_store(CacheDir, Key, Cli, Compiler, LibDir, O2, ScriptPath) ->
    xar_let_ok_with(e(al_vec(['sys-err', e])), (stage_dir(xar_mktemp_dir_in(CacheDir, ".tmp.stage")))(), begin
    StagedBin = xar_path_join('stage-dir', "script"),
    StagedSha = xar_path_join('stage-dir', "script.sha256"),
    Entry = xar_path_join(CacheDir, ("script-" ++ Key)),
    Sidecar = (Entry ++ ".sha256"),
    Cres = xar_compile_to_bin(Cli, Compiler, LibDir, O2, ScriptPath, StagedBin),
    case (not (al_at(Cres, 0) =:= ok)) of
        true ->
            xar_rm_temp_dir('stage-dir'),
            Cres;
        false ->
            case (not al_truthy(xar_regular_file_p(StagedBin))) of
                true ->
                    xar_rm_temp_dir('stage-dir'),
                    al_vec(['sys-err', "compiler succeeded but produced no binary"]);
                false ->
                    Chm = sys_exec(["chmod", "00755", "--", StagedBin], ""),
                    case (not (al_nth(0, Chm) =:= 0)) of
                        true ->
                            xar_rm_temp_dir('stage-dir'),
                            al_vec(['sys-err', "failed to chmod 755 staged script binary"]);
                        false ->
                            Br = xar_try_read_file(StagedBin),
                            case al_null(al_car(Br)) of
                                true ->
                                    xar_rm_temp_dir('stage-dir'),
                                    al_vec(['sys-err', al_cdr(Br)]);
                                false ->
                                    Bsha = xar_sha256_hex(al_cdr(Br)),
                                    Wr = al_try(fun() -> bytes_write_file((Bsha ++ "\n"), StagedSha, 384) end),
                                    case (not (al_at(Wr, 0) =:= ok)) of
                                        true ->
                                            xar_rm_temp_dir('stage-dir'),
                                            al_vec(['sys-err', "failed to write cache sha256 sidecar"]);
                                        false ->
                                            case (not al_truthy(sys_rename(StagedSha, Sidecar))) of
                                                true ->
                                                    xar_rm_temp_dir('stage-dir'),
                                                    al_vec(['sys-err', "failed to publish cache sha256 sidecar"]);
                                                false ->
                                                    case (not al_truthy(sys_rename(StagedBin, Entry))) of
                                                        true ->
                                                            xar_rm_temp_dir('stage-dir'),
                                                            al_vec(['sys-err', "failed to publish cached script binary"]);
                                                        false ->
                                                            xar_rm_temp_dir('stage-dir'),
                                                            al_vec([ok, Entry])
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end
end).

%% Execute a compiled script binary with verbatim forwarded arguments and relay stdout/stderr and exit code.
% !caps: (!io !fs-ro !exec)
xar_run_compiled(BinPath, ScriptArgs) ->
    Ex = sys_exec([BinPath | ScriptArgs], ""),
    Rc = al_nth(0, Ex),
    Out = al_nth(1, Ex),
    Err = al_nth(2, Ex),
    xar_forward_io(Out, Err),
    xar_norm_rc(Rc).

%% Emit compiler diagnostics on failed script compilation and return its normalized exit code.
% !caps: (!io !fs-ro)
xar_report_compile_fail(Cres) ->
    Rc = al_at(Cres, 1),
    Out = al_at(Cres, 2),
    Err = al_at(Cres, 3),
    xar_forward_io(Out, Err),
    case (Rc =:= 0) of
        true -> 1;
        false -> Rc
    end.

%% Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
% !caps: (!io !fs !exec !try)
xar_run_no_cache(Opts, Cli, Compiler, LibDir) ->
    ScriptPath = maps:get("script", Opts, nil),
    ScriptArgs = maps:get("script-args", Opts, nil),
    O2 = maps:get("o2", Opts, nil),
    xar_let_ok_with(e(xar_err(e, 1)), (tmp_dir(xar_mktemp_dir("alien-run")))(), begin
    TmpBin = xar_path_join('tmp-dir', "script"),
    Cres = xar_compile_to_bin(Cli, Compiler, LibDir, O2, ScriptPath, TmpBin),
    case (not (al_at(Cres, 0) =:= ok)) of
        true ->
            xar_rm_temp_dir('tmp-dir'),
            xar_report_compile_fail(Cres);
        false ->
            Rc = xar_run_compiled(TmpBin, ScriptArgs),
            xar_rm_temp_dir('tmp-dir'),
            Rc
    end
end).

%% Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
% !caps: (!io !fs !exec !try)
xar_run_cached(Opts, Cli, Compiler, LibDir, RepoRoot) ->
    ScriptPath = maps:get("script", Opts, nil),
    ScriptArgs = maps:get("script-args", Opts, nil),
    O2 = maps:get("o2", Opts, nil),
    BuildOnly = maps:get("build-only", Opts, nil),
    xar_let_ok_with(e(xar_err(e, 1)), (cache_dir(xar_resolve_cache_dir(maps:get("cache-dir", Opts, nil), RepoRoot)))(deps(xar_collect_script_deps(ScriptPath, LibDir)), tool_fp(xar_stat_fingerprint(Compiler, Cli))), begin
    Src = al_at(deps, 0),
    Mods = al_at(deps, 1),
    Key = xar_compute_cache_key(O2, 'tool-fp', Src, Mods),
    Hit = xar_cache_check('cache-dir', Key),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true ->
            BinPath = al_cdr(Hit),
            case al_truthy(BuildOnly) of
                true ->
                    print(BinPath),
                    0;
                false -> xar_run_compiled(BinPath, ScriptArgs)
            end;
        false ->
            Sres = xar_cache_compile_store('cache-dir', Key, Cli, Compiler, LibDir, O2, ScriptPath),
            case (al_at(Sres, 0) =:= ok) of
                true -> BinPath_1 = al_at(Sres, 1),
                case al_truthy(BuildOnly) of
                    true ->
                        print(BinPath_1),
                        0;
                    false -> xar_run_compiled(BinPath_1, ScriptArgs)
                end;
                false -> case (al_at(Sres, 0) =:= err) of
                    true -> xar_report_compile_fail(Sres);
                    false -> xar_err(al_at(Sres, 1), 1)
                end
            end
    end
end).

%% Print alien-run usage and option reference to stdout.
% !caps: !io
xar_print_help() ->
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]"),
    print("Options:"),
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)"),
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)"),
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)"),
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)"),
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)"),
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (cleaned up after run)"),
    print("  -O2, --o2             Compile script with -O2 optimization"),
    print("  --self-test           Run built-in self-test suite"),
    print("  -h, --help            Print usage and exit 0"),
    0.

%% Initialize the default CLI option map.
xar_default_opts() ->
    al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(#{}, "lib-dir", nil), "compiler", nil), "cli", nil), "cache-dir", nil), "build-only", nil), "no-cache", nil), "o2", nil), "self-test", nil), "help", nil), "gc-size", nil), "script", nil).

%% Consume a required string value for flag and continue parsing alien-run options.
xar_take_opt(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> [nil | ("missing value for " ++ Flag)];
        false -> xar_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, al_car(Rest)))
    end.

%% Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
xar_parse_args_loop(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Opts];
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case (A =:= "--") of
                true -> case (Rest =:= nil orelse Rest =:= []) of
                    true -> [nil | "missing <script.aln> after --"];
                    false -> [true | al_put(al_put(Opts, "script", al_car(Rest)), "script-args", al_cdr(Rest))]
                end;
                false -> case ((A =:= "-h") orelse (A =:= "--help")) of
                    true -> [true | al_put(Opts, "help", true)];
                    false -> case (A =:= "--self-test") of
                        true -> xar_parse_args_loop(Rest, al_put(Opts, "self-test", true));
                        false -> case (A =:= "--build-only") of
                            true -> xar_parse_args_loop(Rest, al_put(Opts, "build-only", true));
                            false -> case (A =:= "--no-cache") of
                                true -> xar_parse_args_loop(Rest, al_put(Opts, "no-cache", true));
                                false -> case ((A =:= "-O2") orelse (A =:= "--o2") orelse (A =:= "--O2")) of
                                    true -> xar_parse_args_loop(Rest, al_put(Opts, "o2", true));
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
                                                            true -> [nil | ("missing value for " ++ A)];
                                                            false -> case (not al_truthy(xar_uint_str_p(al_car(Rest)))) of
                                                                true -> [nil | ("invalid integer for " ++ A ++ ": " ++ al_car(Rest))];
                                                                false -> xar_parse_args_loop(al_cdr(Rest), al_put(Opts, "gc-size", al_car(Rest)))
                                                            end
                                                        end;
                                                        false -> case al_truthy(xar_starts_with_dash_p(A)) of
                                                            true -> [nil | ("unknown option: " ++ A)];
                                                            false -> [true | al_put(al_put(Opts, "script", A), "script-args", Rest)]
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

%% Record one self-test check result, printing [PASS] or [FAIL] and incrementing pass/fail counters.
% !caps: !io
xar_st_record(Ok, Name, Detail, St) ->
    Passed = al_at(St, 0),
    Failed = al_at(St, 1),
    case al_truthy(Ok) of
        true ->
            print(("[PASS] " ++ Name ++ case (al_len(Detail) > 0) of
    true -> (" (" ++ Detail ++ ")");
    false -> ""
end)),
            al_vec([al_wrap((Passed + 1)), Failed]);
        false ->
            print(("[FAIL] " ++ Name ++ case (al_len(Detail) > 0) of
    true -> (": " ++ Detail);
    false -> ""
end)),
            al_vec([Passed, al_wrap((Failed + 1))])
    end.

%% Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
% !caps: !exec
xar_st_inode_stamp(Path) ->
    Ex = sys_exec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", Path], ""),
    Out = xar_trim(al_nth(1, Ex)),
    case (al_nth(0, Ex) =:= 0) of
        true -> Out;
        false -> ""
    end.

%% Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
% !caps: !fs-ro
xar_st_dir_entry_count(Dir) ->
    Xs = sys_readdir(Dir),
    xar_st_count_real_entries(Xs, 0).

%% Tail-recursively count directory entries excluding "." and "..".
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

%% Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
xar_st_base_cmd(SelfExe, Cli, Compiler, GcSize) ->
    case (not (GcSize =:= nil orelse GcSize =:= [])) of
        true -> [SelfExe, "--gc-size", GcSize, "--cli", Cli, "--compiler", Compiler];
        false -> [SelfExe, "--cli", Cli, "--compiler", Compiler]
    end.

%% Run a child alien-run invocation and return #(rc out err elapsed-ns).
% !caps: (!io !exec)
xar_st_exec(Cmd) ->
    T0 = sys_time_ns(),
    Ex = sys_exec(Cmd, ""),
    T1 = sys_time_ns(),
    al_vec([xar_norm_rc(al_nth(0, Ex)), al_nth(1, Ex), al_nth(2, Ex), (T1 - T0)]).

%% Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
% !caps: (!io !exec)
xar_st_exec_tmpdir(Tmpdir, Cmd) ->
    ShCmd = (["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", Tmpdir] ++ Cmd),
    T0 = sys_time_ns(),
    Ex = sys_exec(ShCmd, ""),
    T1 = sys_time_ns(),
    al_vec([xar_norm_rc(al_nth(0, Ex)), al_nth(1, Ex), al_nth(2, Ex), (T1 - T0)]).

%% Execute the 9-check built-in self-test suite in an isolated temporary workspace.
% !caps: (!io !fs !exec !try)
xar_run_self_test(Opts, SelfExe, SelfDir) ->
    xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(maps:get("cli", Opts, nil), SelfDir, ["alien"], ["build/alien"], "alien CLI", "--cli")))(compiler(xar_resolve_tool(maps:get("compiler", Opts, nil), SelfDir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler")), work(xar_mktemp_dir("alien-run-selftest"))), begin
    GcSize = maps:get("gc-size", Opts, nil),
    Base = xar_st_base_cmd(SelfExe, cli, compiler, GcSize),
    LibDir = xar_path_join(work, "lib"),
    SubDir = xar_path_join(LibDir, "sub"),
    CacheDir = xar_path_join(work, "cache"),
    TmpRoot = xar_path_join(work, "tmproot"),
    RealSymTgt = xar_path_join(work, "real_cache"),
    SymCache = xar_path_join(work, "sym_cache"),
    ModLeaf = xar_path_join(SubDir, "leaf.aln"),
    ModWrap = xar_path_join(LibDir, "wrap.aln"),
    AppScript = xar_path_join(work, "app.aln"),
    ArgsScript = xar_path_join(work, "args.aln"),
    ExitScript = xar_path_join(work, "exit_code.aln"),
    sys_mkdir(LibDir),
    sys_mkdir(SubDir),
    sys_mkdir(TmpRoot),
    sys_mkdir(RealSymTgt),
    sys_exec(["ln", "-s", RealSymTgt, SymCache], ""),
    write_file(ModLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n"),
    write_file(ModWrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"),
    write_file(AppScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"),
    write_file(ArgsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n"),
    write_file(ExitScript, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"),
    CmdApp = (Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, AppScript]),
    R1 = xar_st_exec(CmdApp),
    B1 = xar_st_exec((Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript])),
    Bin1 = xar_trim(al_at(B1, 1)),
    Stamp1 = xar_st_inode_stamp(Bin1),
    Ok1 = case (al_at(R1, 0) =:= 0) of true -> case (al_at(R1, 1) =:= "val=15\n") of true -> case (al_at(B1, 0) =:= 0) of true -> case al_truthy(xar_regular_file_p(Bin1)) of true -> xar_regular_file_p((Bin1 ++ ".sha256")); false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    St1 = xar_st_record(Ok1, "1. cold compile + transitive --lib-dir import", ("cold=" ++ xar_format_ms(al_at(R1, 3)) ++ "ms"), al_vec([0, 0])),
    R2 = xar_st_exec(CmdApp),
    Stamp2 = xar_st_inode_stamp(Bin1),
    Ok2 = ((al_at(R2, 0) =:= 0) andalso (al_at(R2, 1) =:= "val=15\n") andalso (al_len(Stamp1) > 0) andalso (Stamp1 =:= Stamp2) andalso (al_at(R2, 3) < al_at(R1, 3))),
    St2 = xar_st_record(Ok2, "2. warm cache hit (reused + faster)", ("warm=" ++ xar_format_ms(al_at(R2, 3)) ++ "ms vs cold=" ++ xar_format_ms(al_at(R1, 3)) ++ "ms"), St1),
    write_file(AppScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"),
    R3 = xar_st_exec(CmdApp),
    B3 = xar_st_exec((Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript])),
    Bin3 = xar_trim(al_at(B3, 1)),
    Ok3 = ((al_at(R3, 0) =:= 0) andalso (al_at(R3, 1) =:= "val2=15\n") andalso (not (Bin3 =:= Bin1))),
    St3 = xar_st_record(Ok3, "3. cache invalidation on script change", case al_truthy(Ok3) of
    true -> "new cache key";
    false -> ("out=" ++ al_at(R3, 1))
end, St2),
    write_file(ModLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n"),
    R4 = xar_st_exec(CmdApp),
    B4 = xar_st_exec((Base ++ ["--lib-dir", LibDir, "--cache-dir", CacheDir, "--build-only", AppScript])),
    Bin4 = xar_trim(al_at(B4, 1)),
    Ok4 = ((al_at(R4, 0) =:= 0) andalso (al_at(R4, 1) =:= "val2=42\n") andalso (not (Bin4 =:= Bin3))),
    St4 = xar_st_record(Ok4, "4. cache invalidation on transitive module change", case al_truthy(Ok4) of
    true -> "new cache key";
    false -> ("out=" ++ al_at(R4, 1))
end, St3),
    R5a = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ArgsScript, "--help", "--unknown", "-h", "--", "-j", "4"])),
    R5b = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--", ArgsScript, "--help"])),
    Ok5 = ((al_at(R5a, 0) =:= 0) andalso (al_at(R5a, 1) =:= "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") andalso (al_at(R5b, 0) =:= 0) andalso (al_at(R5b, 1) =:= "(\"--help\")\n")),
    St5 = xar_st_record(Ok5, "5. verbatim argument forwarding (--help/--unknown/--)", case al_truthy(Ok5) of
    true -> "forwarded exact";
    false -> ("out=" ++ al_at(R5a, 1))
end, St4),
    E0 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "0"])),
    E1 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "1"])),
    E2 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "2"])),
    E42 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, ExitScript, "42"])),
    Ok6 = ((al_at(E0, 0) =:= 0) andalso (al_at(E1, 0) =:= 1) andalso (al_at(E2, 0) =:= 2) andalso (al_at(E42, 0) =:= 42)),
    St6 = xar_st_record(Ok6, "6. exact exit code propagation (0, 1, 2, 42)", (al_str(al_at(E0, 0)) ++ "," ++ al_str(al_at(E1, 0)) ++ "," ++ al_str(al_at(E2, 0)) ++ "," ++ al_str(al_at(E42, 0))), St5),
    B7 = xar_st_exec((Base ++ ["--cache-dir", CacheDir, "--build-only", ArgsScript])),
    Bin7 = xar_strip_one_nl(al_at(B7, 1)),
    D7 = case ((al_at(B7, 0) =:= 0) andalso al_truthy(xar_abs_path_p(Bin7)) andalso al_truthy(xar_executable_p(Bin7))) of
        true -> xar_st_exec([Bin7, "direct", "--ok"]);
        false -> al_vec([1, "", ""])
    end,
    Bad7 = xar_st_exec((Base ++ ["--build-only", "--no-cache", ArgsScript])),
    Ok7 = ((al_at(B7, 0) =:= 0) andalso (al_at(D7, 0) =:= 0) andalso (al_at(D7, 1) =:= "(\"direct\" \"--ok\")\n") andalso (al_at(Bad7, 0) =:= 2)),
    St7 = xar_st_record(Ok7, "7. --build-only direct exec + --no-cache conflict (rc=2)", case al_truthy(Ok7) of
    true -> "verified";
    false -> ("rc=" ++ al_str(al_at(B7, 0)) ++ "/" ++ al_str(al_at(D7, 0)) ++ "/" ++ al_str(al_at(Bad7, 0)))
end, St6),
    R8a = xar_st_exec_tmpdir(TmpRoot, (Base ++ ["--no-cache", ArgsScript, "nocache"])),
    Left8a = xar_st_dir_entry_count(TmpRoot),
    R8b = xar_st_exec_tmpdir(TmpRoot, (Base ++ ["--no-cache", ExitScript, "42"])),
    Left8b = xar_st_dir_entry_count(TmpRoot),
    Ok8 = ((al_at(R8a, 0) =:= 0) andalso (al_at(R8a, 1) =:= "(\"nocache\")\n") andalso (Left8a =:= 0) andalso (al_at(R8b, 0) =:= 42) andalso (Left8b =:= 0)),
    St8 = xar_st_record(Ok8, "8. --no-cache temp directory cleanup", ("leftover=" ++ al_str(Left8a) ++ "," ++ al_str(Left8b)), St7),
    R9a = xar_st_exec((Base ++ ["--cache-dir", SymCache, ArgsScript])),
    R9b = xar_st_exec((Base ++ ["--cache-dir", (SymCache ++ " "), ArgsScript])),
    R9c = xar_st_exec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", SymCache], Base, ["--cache-dir", "relcache", ArgsScript])),
    SgidParent = xar_path_join(work, "sgid_parent"),
    _Sg1 = sys_mkdir(SgidParent),
    _Sg2 = sys_exec(["chmod", "2755", "--", SgidParent], ""),
    R9d = xar_st_exec((Base ++ ["--cache-dir", xar_path_join(SgidParent, "subcache"), ArgsScript, "sgid-ok"])),
    TgtCnt = xar_st_dir_entry_count(RealSymTgt),
    Ok9 = case (not (al_at(R9a, 0) =:= 0)) of true -> case al_truthy(xar_str_contains_p(al_at(R9a, 2), "symlink")) of true -> case (al_at(R9b, 0) =:= 0) of true -> case (TgtCnt =:= 0) of true -> case (not (al_at(R9c, 0) =:= 0)) of true -> case al_truthy(xar_str_contains_p(al_at(R9c, 2), "symlink")) of true -> ((al_at(R9d, 0) =:= 0) andalso (al_at(R9d, 1) =:= "(\"sgid-ok\")\n")); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    St9 = xar_st_record(Ok9, "9. cache security guards (symlink/trailing-space/symlink-cwd/setgid)", ("rc=" ++ al_str(al_at(R9a, 0)) ++ "/" ++ al_str(al_at(R9c, 0)) ++ ", target-entries=" ++ al_str(TgtCnt)), St8),
    xar_rm_temp_dir(work),
    print(("alien-run self-test: " ++ al_str(al_at(St9, 0)) ++ " passed, " ++ al_str(al_at(St9, 1)) ++ " failed")),
    case (al_at(St9, 1) =:= 0) of
        true -> 0;
        false -> 1
    end
end).

%% Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
% !caps: (!io !fs !exec !try)
xa_cli_main() ->
    Argv = sys_argv(),
    Argv0 = case (Argv =:= nil orelse Argv =:= []) of
        true -> "";
        false -> al_car(Argv)
    end,
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    case (Args =:= nil orelse Args =:= []) of
        true -> xar_err("no script given (use --help for usage)", 2);
        false ->
            xar_let_ok_with(e(xar_err(e, 2)), (opts(xar_parse_args_loop(Args, xar_default_opts())))(), case al_truthy(maps:get("help", opts, nil)) of
    true -> xar_print_help();
    false -> case al_truthy(maps:get("self-test", opts, nil)) of
        true -> SelfExe = xar_real_self_exe(Argv0),
        SelfDir = case al_truthy(xar_abs_path_p(SelfExe)) of
            true -> xar_dirname(SelfExe);
            false -> ""
        end,
        xar_run_self_test(opts, SelfExe, SelfDir);
        false -> case (al_truthy(maps:get("build-only", opts, nil)) andalso al_truthy(maps:get("no-cache", opts, nil))) of
            true -> xar_err("--build-only cannot be combined with --no-cache", 2);
            false -> case al_null(maps:get("script", opts, nil)) of
                true -> xar_err("missing <script.aln> (use --help for usage)", 2);
                false -> ScriptPath = maps:get("script", opts, nil),
                case ((al_len(ScriptPath) =:= 0) orelse al_truthy(xar_has_bad_ctrl_p(ScriptPath))) of
                    true -> xar_err("invalid script path", 1);
                    false -> case (not al_truthy(xar_regular_file_p(ScriptPath))) of
                        true -> xar_err(("script file not found or not a regular file: " ++ ScriptPath), 1);
                        false -> SelfDir_1 = xar_real_self_dir(Argv0),
                        xar_let_ok_with(e(xar_err(e, 1)), (cli(xar_resolve_tool(maps:get("cli", opts, nil), SelfDir_1, ["alien"], ["build/alien"], "alien CLI", "--cli")))(compiler(xar_resolve_tool(maps:get("compiler", opts, nil), SelfDir_1, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler"))), begin
    RepoRoot = xar_detect_repo_root(SelfDir_1, cli),
    xar_let_ok_with(e(xar_err(e, 1)), (lib_dir(xar_resolve_lib_dir(maps:get("lib-dir", opts, nil), RepoRoot)))(), case al_truthy(maps:get("no-cache", opts, nil)) of
    true -> xar_run_no_cache(opts, cli, compiler, 'lib-dir');
    false -> xar_run_cached(opts, cli, compiler, 'lib-dir', RepoRoot)
end)
end)
                    end
                end
            end
        end
    end
end)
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

