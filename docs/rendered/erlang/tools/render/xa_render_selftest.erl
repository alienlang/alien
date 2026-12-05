% [Alien pure view (erlang) | 229 fns, 0 structs | 121 effectful]
% effects: sys-exec=64, spawn=1
-module(alien_mod).
-export([xar_st_report/3, xar_exec_file_p/1, xar_trusted_sys_path_p/1, xar_which_loop/2, xar_which_local/1, xar_py310_ok_p/1, xar_which_py_loop/3, xar_which_py/0, xar_which/1, xar_trusted_cached_tool_p/2, xar_cache_dir_safe_p/1, xar_write_tool_cache/3, xar_which_cached/2, xar_td_of/1, xar_skip_td_of/1, xar_skip/3, xar_count_nl/3, xar_skip_count/1, xar_okstr/2, xar_preflight_td/1, xar_preflight/0, xar_validate_py/1, xar_validate_js/1, xar_validate_ts/1, xar_validate_rust/2, xar_validate_go/1, xar_validate_erl/2, xar_validate_cpp/1, xar_compile_run_cpp/4, xar_st_synthetic_src/0, xar_trim_ws_end/2, xar_trim/1, xar_make_temp_dir/0, xar_rm_temp_dir/1, xar_st_synthetic/1, xar_st_effects_pure_by_default/1, xar_st_mini_alien/1, xar_st_typed_hints/1, xar_st_compact/0, xar_st_contracts/1, xar_st_adt_and_decreases/1, xar_st_security_fixes/1, xar_st_sprint234/1, xar_st_fid_src/0, xar_st_fidelity/1, xar_st_cf_kept/1, xar_st_cf_safe/1, xar_st_compact_fidelity/0, xar_st_mod_scope_and_refinements/1, xar_st_float_src/0, xar_st_float_literals/1, xar_st_float_check/5, xar_st_js_ints/1, xar_st_bytes_case/1, xar_st_shadowing/1, xar_st_thread_last/1, xar_rc_snippets/0, xar_rc_same/2, xar_rc_check/1, xar_rc_check_all/2, xar_rc_corpus_path/0, xar_rc_py_def_names/4, xar_rc_distinct_p/2, xar_st_reader_parity/1, xar_st_render_py/1, xar_st_run_py/5, xar_st_fix3/1, xar_st_sym_case/1, xar_st_docblocks/1, xar_st_go_check_one/3, xar_st_go/1, xar_st_erl/1, xar_st_compact_shadow_kept_p/1, xar_st_containers_and_helpers/1, xar_st_r4_10_match/1, xar_st_render_raises_p/2, xar_st_render_raises_all_p/2, xar_st_else_or_patterns/1, xar_st_r4_11_sem/1, xar_st_rev_parity/1, xar_st_sol_5_compact/0, xar_st_wave2_edge_checks/1, xar_st_wave2_typing/1, xar_st_sol_1_shebang_eof/1, xar_st_neon_n23_n24_n25/1, xar_st_t7_types_all_langs/1, xar_st_max_line_len_loop/4, xar_st_readable_multiline/1, xar_st_r17_improper_case_ok/2, xar_st_check_erl_str/2, xar_st_neon_r1_r9/1, xar_st_run_erl/5, xar_st_repeat_a/2, xar_st_neon_r10_r17/1, xar_st_neon_r1_r17/1, xar_st_repeat_byte/3, xar_st_neon_adv_h1_h6/1, xar_st_neon_adv_m1_l2/1, xar_st_neon_adv_extra/1, xar_st_neon_adv_12/1, xar_st_render_all7/2, xar_st_validate_all7/4, xar_st_w8_slash_adt_ok/1, xar_st_w8_slash_mod_ok/2, xar_st_w8_ctor_mangle/1, xar_st_w8_bug_render/1, xar_st_t9a_src/0, xar_st_t9a_rs_src/0, xar_st_t9a_rs_shim/0, xar_st_t9a_py_tail/0, xar_st_t9a_js_tail/0, xar_st_t9a_py_ok/1, xar_st_t9a_js_ok/1, xar_st_t9a_ts_ok/1, xar_st_t9a_rs_ok/1, xar_st_t9a_go_ok/1, xar_st_t9a_erl_ok/1, xar_st_t9a_cpp_extra_src/0, xar_st_t9a_cpp_ok/2, xar_st_t9a_cmp_ok/2, xar_st_t9a_types_all_langs/1, xar_st_cpp_check_one/3, xar_st_cpp/1, xar_st_t9a_fix_src/0, xar_st_t9a_fix_rs_src/0, xar_st_t9a_fix_or_src/0, xar_st_t9a_fix_py_tail/0, xar_st_t9a_fix_js_tail/0, xar_st_t9a_fix_py_ok/1, xar_st_t9a_fix_js_ok/1, xar_st_t9a_fix_ts_ok/1, xar_st_t9a_fix_rs_ok/2, xar_st_t9a_fix_go_ok/1, xar_st_t9a_fix_erl_ok/1, xar_st_t9a_fix_cpp_ok/1, xar_st_t9a_fixes/1, xar_st_cpp_nest_acc/2, xar_st_cpp_regress/1, xar_st_t9b_src/0, xar_st_t9b_rs_src/0, xar_st_t9b_py_tail/0, xar_st_t9b_js_tail/0, xar_st_t9b_py_ok/1, xar_st_t9b_js_ok/1, xar_st_t9b_ts_ok/1, xar_st_t9b_rs_ok/2, xar_st_t9b_go_ok/1, xar_st_t9b_erl_ok/1, xar_st_t9b_cpp_ok/1, xar_st_t9b_cmp_ok/2, xar_st_t9b_ext_src/0, xar_st_t9b_ext_view/3, xar_st_t9b_ext_ok/0, xar_st_t9b_types_all_langs/1, xar_st_t9c_src/0, xar_st_t9c_py_tail/0, xar_st_t9c_js_tail/0, xar_st_t9c_py_ok/1, xar_st_t9c_js_ok/1, xar_st_t9c_ts_ok/1, xar_st_t9c_rs_ok/1, xar_st_t9c_go_ok/1, xar_st_t9c_erl_ok/1, xar_st_t9c_cpp_ok/1, xar_st_t9c_cmp_ok/2, xar_st_t9c_edge_src/0, xar_st_t9c_edge_ok/4, xar_st_t9c_edge_check/1, xar_st_t9c_traits_all_langs/1, xar_st_w10_a_src/0, xar_st_w10_b1_src/0, xar_st_w10_b2_src/0, xar_st_w10_c1_src/0, xar_st_w10_c2_src/0, xar_st_w10_c3_src/0, xar_st_w10_ab_check/1, xar_st_w10_c_check/1, xar_st_w10_render_gaps/1, xar_st_run_js/5, xar_st_run_ts/5, xar_st_run_cpp_one/5, xar_st_t10_run5/11, xar_st_t10_multi_impl_traits/1, xar_st_run_go_ex/5, xar_st_run_go/4, xar_st_t9c_same_struct/1, xar_st_t9c_mod_traits/1, xar_st_t11_run_src/0, xar_st_t11_typed_src/0, xar_st_t11_mod_src/0, xar_st_t11_col_src/0, xar_st_t11_rs_tail/0, xar_st_t11_cpp_tail/0, xar_st_run_rust/5, xar_st_go_build/3, xar_st_t11_py_ok/1, xar_st_t11_js_ok/1, xar_st_t11_ts_ok/1, xar_st_t11_rs_ok/1, xar_st_t11_go_ok/1, xar_st_t11_erl_ok/1, xar_st_t11_cpp_ok/1, xar_st_t11_cmp_ok/2, xar_st_t11_run_check/1, xar_st_t11_typed_check/1, xar_st_t11_mod_check/1, xar_st_t11_col_check/1, xar_st_t11_int_num_traits_v2/1, xar_st_t11_fix_scope_src/0, xar_st_t11_fix_mod_trait_scope/1, xar_st_t11_fix_or_src/0, xar_st_t11_fix_or_defaults/1, xar_st_run_one/2, xar_st_worker/3, xar_st_spawn_workers/5, xar_st_dispatch_init/4, xar_st_pool_loop/5, xar_strip_nl1/1, xar_st_collect/6, xar_run_self_test/0]).

%% Assert that none of `needles` appear in pre-bound haystack `h`.
% @macro
xar_st_m_has_none_in(H, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> ['not', nil];
        false ->
            case al_null(al_cdr(Needles)) of
                true -> ['not', ['xar-str-contains-p', H, al_car(Needles)]];
                false -> ['and', ['not', ['xar-str-contains-p', H, al_car(Needles)]], (['xar-st-m-has-none-in'] ++ [H] ++ al_cdr(Needles))]
            end
    end.

%% Evaluate `hay` once and assert that none of the listed substrings appear in it.
% @macro
xar_st_m_has_none(Hay, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> [progn, Hay, ['not', nil]];
        false -> ['let', [['h#', Hay]], (['xar-st-m-has-none-in'] ++ ['h#'] ++ Needles)]
    end.

%% Evaluate `hay` once and check `(:has s1 ...)` and `(:no s1 ...)` substring assertions.
% @macro
xar_st_m_chk(Hay, Clauses) ->
    Go = fun(Self, H, Cls, Acc) -> case (Cls =:= nil orelse Cls =:= []) of
            true -> lists:reverse(Acc);
            false ->
                Cl = al_car(Cls),
                Chk = case (al_car(Cl) =:= ':no') of
                    true -> (['xar-st-m-has-none-in'] ++ [H] ++ al_cdr(Cl));
                    false -> (['xar-has-all-in'] ++ [H] ++ al_cdr(Cl))
                end,
                Self(Self, H, al_cdr(Cls), al_cons(Chk, Acc))
        end end,
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> [progn, Hay, ['not', nil]];
        false -> ['let', [['h#', Hay]], (['and'] ++ Go(Go, 'h#', Clauses, nil))]
    end.

%% Render `forms` to one or more targets `(var lang [ann])`, binding each output string in a flat `let`.
% @macro
xar_st_m_render(Forms, Specs, Body) ->
    Bforms = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    Go = fun(Self, F, Sp, Acc) -> case (Sp =:= nil orelse Sp =:= []) of
            true -> lists:reverse(Acc);
            false ->
                It = al_car(Sp),
                V = al_car(It),
                Lg = al_car(al_cdr(It)),
                An = case al_null(al_cdr(al_cdr(It))) of
                    true -> nil;
                    false -> al_car(al_cdr(al_cdr(It)))
                end,
                Self(Self, F, al_cdr(Sp), al_cons([V, ['xar-st-m-r', F, Lg, An]], Acc))
        end end,
    ['let', [['fs#', Forms]], (['let'] ++ [Go(Go, 'fs#', Specs, nil)] ++ Bforms)].

%% Render `forms` with original `src` to one or more targets, binding each output string in a flat `let`.
% @macro
xar_st_m_render_src(Src, Forms, Specs, Body) ->
    Bforms = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    Go = fun(Self, S, F, Sp, Acc) -> case (Sp =:= nil orelse Sp =:= []) of
            true -> lists:reverse(Acc);
            false ->
                It = al_car(Sp),
                V = al_car(It),
                Lg = al_car(al_cdr(It)),
                An = case al_null(al_cdr(al_cdr(It))) of
                    true -> nil;
                    false -> al_car(al_cdr(al_cdr(It)))
                end,
                Rhs = case (Lg =:= ':go') of
                    true -> ['xar-st-m-rgo', S, F, An];
                    false -> case (Lg =:= ':cmp-src') of
                        true -> ['xar-st-m-rcmp-src', S, F, case (An =:= nil orelse An =:= []) of
    true -> [map];
    false -> An
end];
                        false -> case (Lg =:= ':cmp') of
                            true -> ['xar-st-m-rcmp', F, case (An =:= nil orelse An =:= []) of
    true -> "";
    false -> An
end, [map]];
                            false -> ['xar-st-m-rs', S, F, Lg, An]
                        end
                    end
                end,
                Self(Self, S, F, al_cdr(Sp), al_cons([V, Rhs], Acc))
        end end,
    ['let', [['src#', Src], ['fs#', Forms]], (['let'] ++ [Go(Go, 'src#', 'fs#', Specs, nil)] ++ Bforms)].

%% Validate one or more `(ok-var err-var fname content kind)` specs in `td` with automatic unlink.
% @macro
xar_st_m_with_val(Td, Specs, Body) ->
    Bforms = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    Go = fun(Self, Tdv, Sp) -> case (Sp =:= nil orelse Sp =:= []) of
            true -> ([progn] ++ Bforms);
            false ->
                It = al_car(Sp),
                Okv = al_car(It),
                Errv = al_car(al_cdr(It)),
                Fn = al_car(al_cdr(al_cdr(It))),
                Cnt = al_car(al_cdr(al_cdr(al_cdr(It)))),
                Knd = al_car(al_cdr(al_cdr(al_cdr(al_cdr(It))))),
                [bind, [Okv, Errv], ['xar-st-m-val', Tdv, Fn, Cnt, Knd], Self(Self, Tdv, al_cdr(Sp))]
        end end,
    ['let', [['td#', Td]], Go(Go, 'td#', Specs)].

%% Format boolean diagnostic flags `((label expr) ...)` into `" k1=<t|nil> k2=<t|nil>..."`.
% @macro
xar_st_m_flags(Pairs) ->
    Go = fun(Self, Ps, Acc) -> case (Ps =:= nil orelse Ps =:= []) of
            true -> lists:reverse(Acc);
            false ->
                P = al_car(Ps),
                Self(Self, al_cdr(Ps), [['xar-st-m-tf', al_car(al_cdr(P))] | al_cons((" " ++ al_car(P) ++ "="), Acc)])
        end end,
    ([cat] ++ Go(Go, Pairs, nil)).

%% Format validator result triples `((label ok err) ...)` using `xar-okstr`.
% @macro
xar_st_m_okstrs(Triples) ->
    Go = fun(Self, Ts, First, Acc) -> case (Ts =:= nil orelse Ts =:= []) of
            true -> lists:reverse(Acc);
            false ->
                It = al_car(Ts),
                Lbl = case al_truthy(First) of
                    true -> (al_car(It) ++ "=");
                    false -> (" " ++ al_car(It) ++ "=")
                end,
                Self(Self, al_cdr(Ts), nil, [['xar-okstr', al_car(al_cdr(It)), al_car(al_cdr(al_cdr(It)))] | al_cons(Lbl, Acc)])
        end end,
    ([cat] ++ Go(Go, Triples, true, nil)).

%% Return `"t"` for truthy and `"nil"` for nil in self-test diagnostic strings.
% local
xar_st_m_tf(B) ->
    case al_truthy(B) of
        true -> "t";
        false -> "nil"
    end.

%% Render `forms` to `lang` and return only the rendered output string.
% local
xar_st_m_r(Forms, Lang, Ann) ->
    {values, Out, _D, _S, _I, _L} = xar_render_program(Forms, Lang, Ann),
    Out.

%% Render `forms` with original `src` to `lang` and return only the rendered output string.
% local
xar_st_m_rs(Src, Forms, Lang, Ann) ->
    {values, Out, _D, _S, _I, _L} = xar_render_program_src(Src, Forms, Lang, Ann),
    Out.

%% Render `forms` with original `src` to Go and return only the rendered output string.
% local
xar_st_m_rgo(Src, Forms, Ann) ->
    {values, Out, _D, _S, _I, _L} = xar_render_go_program_src(Src, Forms, Ann),
    Out.

%% Render `forms` with original `src` to Compact Alien and return only the rendered output string.
% local
xar_st_m_rcmp_src(Src, Forms, Docmap) ->
    {values, Out, _D, _S, _I, _L} = xar_render_compact_src(Src, Forms, Docmap),
    Out.

%% Render `forms` from AST to Compact Alien and return only the rendered output string.
% local
xar_st_m_rcmp(Forms, Pfx, Docmap) ->
    {values, Out, _D, _S, _I, _L} = xar_render_compact(Forms, Pfx, Docmap),
    Out.

%% Write `content` to `td/fname`, validate with `kind`, unlink temp files, and return `(values ok err)`.
% local
% !caps: (!io !fs !exec)
xar_st_m_val(Td, Fname, Content, Kind) ->
    P = xar_path_join(Td, Fname),
    write_file(P, Content),
    {values, Ok, Err} = case (Kind =:= "py") of
        true -> xar_validate_py(P);
        false -> case (Kind =:= "js") of
            true -> xar_validate_js(P);
            false -> case (Kind =:= "ts") of
                true -> xar_validate_ts(P);
                false -> case (Kind =:= "rust") of
                    true -> xar_validate_rust(P, Td);
                    false -> case (Kind =:= "go") of
                        true -> xar_validate_go(P);
                        false -> case (Kind =:= "erl") of
                            true -> xar_validate_erl(P, Td);
                            false -> xar_validate_cpp(P)
                        end
                    end
                end
            end
        end
    end,
    xar_safe_unlink(P),
    case ((Kind =:= "erl") andalso (al_len(Fname) > 4)) of
        true -> xar_safe_unlink(xar_path_join(Td, (al_sub(Fname, 0, al_wrap((al_len(Fname) - 4))) ++ ".beam")));
        false -> nil
    end,
    {values, Ok, Err}.

%% Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
%% outcome.
% !caps: !io
xar_st_report(Name, Ok, Detail) ->
    print(
        (case al_truthy(Ok) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ Name ++ case (al_len(Detail) =:= 0) of
            true -> "";
            false -> (" -- " ++ Detail)
        end)
    ),
    Ok.

%% ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
%% sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
%% exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
%% $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
% !caps: !fs-ro
xar_exec_file_p(P) ->
    St = sys_stat(P),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
%% (if group-writable) is owned by root or current user's group.
% !caps: !exec
xar_trusted_sys_path_p(P) ->
    ShCmd = "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\"",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", P], ""),
    (al_car(Ex) =:= 0).

%% Probe a list of standard binary directories for an executable regular file matching the requested
%% tool name.
% !caps: !fs-ro
xar_which_loop(Name, Dirs) ->
    case (Dirs =:= nil orelse Dirs =:= []) of
        true -> "";
        false ->
            P = (al_car(Dirs) ++ "/" ++ Name),
            case al_truthy(xar_exec_file_p(P)) of
                true -> P;
                false -> xar_which_loop(Name, al_cdr(Dirs))
            end
    end.

%% Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
%% and non-world-writable checks.
% !caps: !exec
xar_which_local(Name) ->
    ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
    case (al_car(Ex) =:= 0) of
        true -> al_car(al_cdr(Ex));
        false -> ""
    end.

%% Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code.
% !caps: !exec
xar_py310_ok_p(P) ->
    Ex = sys_exec([P, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"], ""),
    (al_car(Ex) =:= 0).

%% Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback.
% !caps: (!fs-ro !exec)
xar_which_py_loop(Cands, FirstAny, CheckTrust) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> {values, nil, FirstAny};
        false ->
            P = al_car(Cands),
            case ((al_len(P) > 0) andalso
                al_truthy(xar_exec_file_p(P)) andalso
                ((not al_truthy(CheckTrust)) orelse
                    (not al_truthy(string_eq_at(P, 0, "/usr/local/"))) orelse
                    al_truthy(xar_trusted_sys_path_p(P)))) of
                true ->
                    case al_truthy(xar_py310_ok_p(P)) of
                        true -> {values, true, P};
                        false ->
                            xar_which_py_loop(
                                al_cdr(Cands),
                                case (FirstAny =:= "") of
                                    true -> P;
                                    false -> FirstAny
                                end,
                                CheckTrust
                            )
                    end;
                false -> xar_which_py_loop(al_cdr(Cands), FirstAny, CheckTrust)
            end
    end.

%% Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates.
% !caps: (!fs-ro !exec)
xar_which_py() ->
    {values, Ok0, P0} = xar_which_py_loop(["/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"], "", true),
    case al_truthy(Ok0) of
        true -> P0;
        false ->
            LocCands = [
                xar_which_local("python3"),
                xar_which_local("python3.12"),
                xar_which_local("python3.11"),
                xar_which_local("python3.10")
            ],
            {values, _Ok1, P1} = xar_which_py_loop(LocCands, P0, nil),
            P1
    end.

%% Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
%% validated `$HOME/.local/bin`.
% !caps: (!fs-ro !exec)
xar_which(Name) ->
    case (Name =:= "python3") of
        true -> xar_which_py();
        false ->
            P = xar_which_loop(Name, ["/usr/bin", "/bin", "/usr/local/bin"]),
            case (P =:= "") of
                true -> xar_which_local(Name);
                false -> P
            end
    end.

%% Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable.
% !caps: (!fs-ro !exec)
xar_trusted_cached_tool_p(Name, P) ->
    case (P =:= "") of
        true -> true;
        false -> case ((P =:= ("/usr/bin/" ++ Name)) orelse (P =:= ("/bin/" ++ Name))) of
            true -> xar_exec_file_p(P);
            false -> case (P =:= ("/usr/local/bin/" ++ Name)) of
                true -> case al_truthy(xar_exec_file_p(P)) of true -> xar_trusted_sys_path_p(P); false -> nil end;
                false -> case (Name =:= "python3") of
                    true -> ((P =:= xar_which_local("python3")) orelse
                        (P =:= xar_which_local("python3.12")) orelse
                        (P =:= xar_which_local("python3.11")) orelse
                        (P =:= xar_which_local("python3.10")));
                    false -> (P =:= xar_which_local(Name))
                end
            end
        end
    end.

%% Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it.
% !caps: !exec
xar_cache_dir_safe_p(Td) ->
    ShCmd = "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Td], ""),
    (al_car(Ex) =:= 0).

%% Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery.
% !caps: !exec
xar_write_tool_cache(Td, Name, P) ->
    ShCmd = "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }",
    sys_exec(["/bin/sh", "-c", ShCmd, "_", Td, Name, P], "").

%% Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
%% spawning workers). Strictly validates both td ownership/mode and the cached executable against
%% the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
% !caps: (!fs !exec)
xar_which_cached(Name, RefPath) ->
    Td = xar_td_of(RefPath),
    Cf = case (Td =:= "") of
        true -> "";
        false -> (Td ++ "/tool_" ++ Name ++ ".path")
    end,
    case ((al_len(Cf) > 0) andalso
        (not al_null(sys_stat(Cf))) andalso
        al_truthy(xar_cache_dir_safe_p(Td))) of
        true ->
            P = read_file(Cf),
            case al_truthy(xar_trusted_cached_tool_p(Name, P)) of
                true -> P;
                false -> xar_which(Name)
            end;
        false -> xar_which(Name)
    end.

%% Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
%% logging.
xar_td_of(Path) ->
    Pos = string_find(Path, "xa_render_st_", 0),
    case (Pos < 0) of
        true -> "";
        false ->
            Sl = string_find(Path, "/", Pos),
            case (Sl < 0) of
                true -> Path;
                false -> al_sub(Path, 0, Sl)
            end
    end.

%% Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`.
xar_skip_td_of(Path) ->
    Pos = string_find(Path, "xa_render_st_", 0),
    case (Pos < 0) of
        true -> "";
        false ->
            Sl = string_find(Path, "/", Pos),
            case (Sl < 0) of
                true -> Path;
                false ->
                    Nxt = al_wrap((Sl + 1)),
                    case al_truthy(string_eq_at(Path, Nxt, "c_")) of
                        true ->
                            Sl2 = string_find(Path, "/", Nxt),
                            case (Sl2 < 0) of
                                true -> Path;
                                false -> al_sub(Path, 0, Sl2)
                            end;
                        false -> al_sub(Path, 0, Sl)
                    end
            end
    end.

%% Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
%% `skips.log`.
% !caps: (!io !fs)
xar_skip(Tool, Label, RefPath) ->
    Td = xar_skip_td_of(RefPath),
    print(("[SKIP] " ++ Label ++ ": " ++ Tool ++ " not found")),
    case (Td =:= "") of
        true -> nil;
        false ->
            Lp = (Td ++ "/skips.log"),
            Old = case al_null(sys_stat(Lp)) of
                true -> "";
                false -> read_file(Lp)
            end,
            write_file(Lp, (Old ++ Tool ++ "|" ++ Label ++ "\n"))
    end,
    nil.

%% Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`).
xar_count_nl(S, Idx, Acc) ->
    case (Idx >= al_len(S)) of
        true -> Acc;
        false ->
            xar_count_nl(
                S,
                al_wrap((Idx + 1)),
                case (al_at(S, Idx) =:= 10) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Read `skips.log` from the self-test temp directory and return the total number of skipped
%% optional-tool checks.
% !caps: !fs
xar_skip_count(Td) ->
    Lp = (Td ++ "/skips.log"),
    case al_null(sys_stat(Lp)) of
        true -> 0;
        false -> xar_count_nl(read_file(Lp), 0, 0)
    end.

%% "t" / "nil" / "skip" for report details
xar_okstr(Ok, Err) ->
    case (Err =:= "SKIPPED") of
        true -> "skip";
        false -> case al_truthy(Ok) of
            true -> "t";
            false -> "nil"
        end
    end.

%% Run dependency preflight for optional `python3`/`node`/`gofmt`/`erlc`/`rustc`/`g++`/`go` tools, print availability, and cache resolved paths in `td` for parallel workers.
% !caps: (!io !fs !exec)
xar_preflight_td(Td) ->
    print("--- dependency preflight (python3/node/gofmt/erlc/rustc/g++/go are optional; checks needing them [SKIP] when missing) ---"),
    begin
        Py = xar_which("python3"),
        Nd = xar_which("node"),
        Gf = xar_which("gofmt"),
        El = xar_which("erlc"),
        Rs = xar_which("rustc"),
        Gp = xar_which("g++"),
        Go = xar_which("go"),
        xar_write_tool_cache(Td, "go", Go),
        xar_write_tool_cache(Td, "python3", Py),
        xar_write_tool_cache(Td, "node", Nd),
        xar_write_tool_cache(Td, "gofmt", Gf),
        xar_write_tool_cache(Td, "erlc", El),
        xar_write_tool_cache(Td, "rustc", Rs),
        xar_write_tool_cache(Td, "g++", Gp),
        print(
            ("  python3: " ++ case (Py =:= "") of
                true -> "MISSING";
                false -> Py
            end)
        ),
        print(
            ("  node: " ++ case (Nd =:= "") of
                true -> "MISSING";
                false -> Nd
            end)
        ),
        print(
            ("  gofmt: " ++ case (Gf =:= "") of
                true -> "MISSING";
                false -> Gf
            end)
        ),
        print(
            ("  erlc: " ++ case (El =:= "") of
                true -> "MISSING";
                false -> El
            end)
        ),
        print(
            ("  rustc: " ++ case (Rs =:= "") of
                true -> "MISSING";
                false -> Rs
            end)
        ),
        print(
            ("  g++: " ++ case (Gp =:= "") of
                true -> "MISSING";
                false -> Gp
            end)
        ),
        print(
            ("  go: " ++ case (Go =:= "") of
                true -> "MISSING";
                false -> Go
            end)
        )
    end,
    print("--- end preflight ---").

%% Print the startup dependency preflight banner reporting whether optional host validator tools
%% were found.
% !caps: (!io !fs-ro !exec)
xar_preflight() ->
    print("--- dependency preflight (python3/node/gofmt/erlc/g++ are optional; checks needing them [SKIP] when missing) ---"),
    begin
        Py = xar_which("python3"),
        Nd = xar_which("node"),
        Gf = xar_which("gofmt"),
        El = xar_which("erlc"),
        Gp = xar_which("g++"),
        print(
            ("  python3: " ++ case (Py =:= "") of
                true -> "MISSING";
                false -> Py
            end)
        ),
        print(
            ("  node: " ++ case (Nd =:= "") of
                true -> "MISSING";
                false -> Nd
            end)
        ),
        print(
            ("  gofmt: " ++ case (Gf =:= "") of
                true -> "MISSING";
                false -> Gf
            end)
        ),
        print(
            ("  erlc: " ++ case (El =:= "") of
                true -> "MISSING";
                false -> El
            end)
        ),
        print(
            ("  g++: " ++ case (Gp =:= "") of
                true -> "MISSING";
                false -> Gp
            end)
        )
    end,
    print("--- end preflight ---").

%% Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
%% "SKIPPED")` if `python3` is absent.
% !caps: (!io !fs !exec)
xar_validate_py(Path) ->
    Py = xar_which_cached("python3", Path),
    case (Py =:= "") of
        true ->
            xar_skip("python3", ("python syntax check " ++ Path), Path),
            {values, true, "SKIPPED"};
        false ->
            Res = sys_exec([Py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", Path], ""),
            {values, (al_car(Res) =:= 0), al_nth(2, Res)}
    end.

%% Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
%% absent.
% !caps: (!io !fs !exec)
xar_validate_js(Path) ->
    Node = xar_which_cached("node", Path),
    case (Node =:= "") of
        true ->
            xar_skip("node", ("javascript syntax check " ++ Path), Path),
            {values, true, "SKIPPED"};
        false ->
            Res = sys_exec([Node, "--check", Path], ""),
            {values, (al_car(Res) =:= 0), al_nth(2, Res)}
    end.

%% Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
%% `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
% !caps: (!io !fs !exec)
xar_validate_ts(Path) ->
    Node = xar_which_cached("node", Path),
    case (Node =:= "") of
        true ->
            xar_skip("node", ("typescript syntax check " ++ Path), Path),
            {values, true, "SKIPPED"};
        false ->
            JsCmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" ++ "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" ++ "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" ++ "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});" ++ "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}"),
            Res = sys_exec([Node, "-e", JsCmd, Path], ""),
            case ((al_car(Res) =:= 0) andalso (al_nth(1, Res) =:= "NO_STRIP_TS")) of
                true ->
                    xar_skip("node(stripTypeScriptTypes)", ("typescript syntax check " ++ Path), Path),
                    {values, true, "SKIPPED"};
                false -> {values, (al_car(Res) =:= 0), al_nth(2, Res)}
            end
    end.

%% Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
%% returning `(values t "SKIPPED")` if `rustc` is absent.
% !caps: (!io !fs !exec)
xar_validate_rust(Path, Td) ->
    Rs = xar_which_cached("rustc", Path),
    case (Rs =:= "") of
        true ->
            xar_skip("rustc", ("rust syntax check " ++ Path), Path),
            {values, true, "SKIPPED"};
        false ->
            Rmeta = xar_path_join(Td, "check.rmeta"),
            Res = sys_exec([Rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", Rmeta, Path], ""),
            xar_safe_unlink(Rmeta),
            {values, (al_car(Res) =:= 0), al_nth(2, Res)}
    end.

%% Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent.
% !caps: (!io !fs !exec)
xar_validate_go(Path) ->
    Gf = xar_which_cached("gofmt", Path),
    case (Gf =:= "") of
        true ->
            xar_skip("gofmt", "go syntax check", Path),
            {values, true, "SKIPPED"};
        false ->
            Res = sys_exec([Gf, "-e", Path], ""),
            {values, (al_car(Res) =:= 0), al_nth(2, Res)}
    end.

%% Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent.
% !caps: (!io !fs !exec)
xar_validate_erl(Path, Td) ->
    Erlc = xar_which_cached("erlc", Path),
    case (Erlc =:= "") of
        true ->
            xar_skip("erlc", "erlang erlc check", Path),
            {values, true, "SKIPPED"};
        false ->
            Res = sys_exec([Erlc, "-o", Td, Path], ""),
            {values, (al_car(Res) =:= 0), (al_nth(1, Res) ++ al_nth(2, Res))}
    end.

%% Validate rendered C++20 output via `g++ -std=c++20 -Wall -Wextra -Werror -fsyntax-only`, reporting an explicit `[SKIP]` when `g++` is absent.
% !caps: (!io !fs !exec)
xar_validate_cpp(Path) ->
    Gpp = xar_which_cached("g++", Path),
    case (Gpp =:= "") of
        true ->
            xar_skip("g++", "c++20 syntax check", Path),
            {values, true, "SKIPPED"};
        false ->
            Res = sys_exec([Gpp, "-std=c++20", "-Wall", "-Wextra", "-Werror", "-fsyntax-only", Path], ""),
            {values, (al_car(Res) =:= 0), al_nth(2, Res)}
    end.

%% Compile a rendered C++20 program with `tool` (`g++` or `clang++`) under `-std=c++20 -Wall -Wextra -Werror` and execute it, expecting exit 0 and `want-out`.
% !caps: (!io !fs !exec)
xar_compile_run_cpp(Tool, Path, Td, WantOut) ->
    Bin = xar_which_cached(Tool, Path),
    case (Bin =:= "") of
        true ->
            xar_skip(Tool, ("c++20 compile+run (" ++ Tool ++ ")"), Path),
            {values, true, "SKIPPED"};
        false ->
            Exe = xar_path_join(Td, ("run_" ++ Tool)),
            Cres = sys_exec([Bin, "-std=c++20", "-Wall", "-Wextra", "-Werror", Path, "-o", Exe], ""),
            case (not (al_car(Cres) =:= 0)) of
                true ->
                    xar_safe_unlink(Exe),
                    {values, nil, (Tool ++ " compile: " ++ al_nth(2, Cres))};
                false ->
                    Rres = sys_exec([Exe], ""),
                    xar_safe_unlink(Exe),
                    case ((al_car(Rres) =:= 0) andalso (al_nth(1, Rres) =:= WantOut)) of
                        true -> {values, true, ""};
                        false -> {values, nil, (Tool ++ " run rc=" ++ al_str(al_car(Rres)) ++ " out=" ++ al_nth(1, Rres) ++ " err=" ++ al_nth(2, Rres))}
                    end
            end
    end.

%% Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
%% `match`, f64, vectors, and quotes.
xar_st_synthetic_src() ->
    ("(export calc-pt)\n" ++ "(defstruct pt x y)\n" ++ "(defstruct box tag inner)\n" ++ "(defun-local helper-inc (x)\n" ++ "  (let* ((x (fx+ x 1))\n" ++ "         (y (fx* x 2))\n" ++ "         (x (fx+ y 3)))\n" ++ "    x))\n" ++ "(defun match-stmt-demo (bx)\n" ++ "  (match bx\n" ++ "    ((box 'ok (pt px py)) (fx+ px py))\n" ++ "    (_ 0)))\n" ++ "(defun calc-pt (a b s m v)\n" ++ "  (let ((pt1 (make-pt a b))\n" ++ "        (a (fx+ a 10)))\n" ++ "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n" ++ "      (let* ((fn (lambda (k) (fx+ k q)))\n" ++ "             (sub (slice s 0 2))\n" ++ "             (ch (char-code-at sub 0))\n" ++ "             (mv1 (map-put (make-map) 'k r))\n" ++ "             (has (map-has mv1 'k))\n" ++ "             (got (map-get mv1 'k))\n" ++ "             (v0 (vec-ref v 0))\n" ++ "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n" ++ "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n" ++ "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n" ++ "             (m1 (match (make-box 'ok pt1)\n" ++ "                   ((box 'ok (pt px py)) (fx+ px py))\n" ++ "                   (_ (error \"bad box\")))))\n" ++ "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n" ++ "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n").

%% Strip trailing ASCII whitespace and newlines from a string.
xar_trim_ws_end(S, I) ->
    case (I =< 0) of
        true -> "";
        false ->
            Cc = al_at(S, al_wrap((I - 1))),
            case ((Cc =:= 10) orelse (Cc =:= 13) orelse (Cc =:= 32) orelse (Cc =:= 9)) of
                true -> xar_trim_ws_end(S, al_wrap((I - 1)));
                false -> al_sub(S, 0, I)
            end
    end.

%% Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout).
xar_trim(S) ->
    xar_trim_ws_end(S, al_len(S)).

%% Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
%% execution checks.
% !caps: !exec
xar_make_temp_dir() ->
    Res = sys_exec(["mktemp", "-d", "/tmp/xa_render_st_XXXXXX"], ""),
    case (al_car(Res) =:= 0) of
        true ->
            Raw = al_nth(1, Res),
            Td = xar_trim_ws_end(Raw, al_len(Raw)),
            case (al_len(Td) > 0) of
                true -> Td;
                false -> nil
            end;
        false -> nil
    end.

%% Remove `skips.log` and the self-test temporary directory once all checks complete.
% !caps: (!fs-rw !exec)
xar_rm_temp_dir(Td) ->
    case (not (Td =:= nil orelse Td =:= [])) of
        true -> sys_exec(["/bin/rm", "-rf", "--", Td], "");
        false -> nil
    end.

%% Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
%% syntax and idioms.
% !caps: (!io !fs !exec)
xar_st_synthetic(Td) ->
    xar_with_parsed(
        "synthetic-all-features",
        forms,
        xar_st_synthetic_src(),
        xar_st_m_render(
            forms,
            (py_out("py", true))(js_out("js", true), ts_out("ts"), rs_out("rust")),
            [xar_with_py_js_check(
                Td,
                "syn",
                'py-out',
                'js-out',
                'py-ok',
                'py-err',
                'js-ok',
                'js-err',
                begin
                    HasPure = case al_truthy(xar_has_all('py-out', "pure view (python)", "0 effectful")) of
                        true ->
                            xar_has_all('js-out', "pure view (js)", "0 effectful");
                        false -> nil
                    end,
                    HasIdioms = case al_truthy(xar_has_all('py-out', "@dataclass(frozen=True)", "match ")) of
                        true ->
                            case al_truthy(xar_str_contains_p('js-out', "function ")) of
                                true ->
                                    case al_truthy(xar_str_contains_p('ts-out', "export interface ")) of
                                        true ->
                                            xar_str_contains_p('rs-out', "pub struct ");
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Ok = case al_truthy('py-ok') of
                        true ->
                            case al_truthy('js-ok') of
                                true ->
                                    case al_truthy(HasPure) of true -> HasIdioms; false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    xar_st_report(
                        "synthetic-all-features",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "py ast.parse=0, js node--check=0, ts/rust idioms ok";
                            false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("pure")(HasPure), ("idioms")(HasIdioms)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                        end
                    )
                end
            )]
        )
    ).

%% Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
%% `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
% !caps: (!io !fs !exec)
xar_st_effects_pure_by_default(Td) ->
    Src = ("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n" ++ "(def log-msg ((s str)) -> i64 !io (print s) 0)\n" ++ "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n" ++ "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n" ++ "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n"),
    xar_with_parsed(
        "effects-pure-by-default",
        forms,
        Src,
        begin
            {values, PyOut, _D1, _S1, Ef1, _L1} = xar_render_program(forms, "py", nil),
            xar_st_m_render(
                forms,
                (js_out("js"))(ts_out("ts"), rs_out("rust")),
                [begin
                    {values, CmpOut, _D5, _S5, Ef5, _L5} = xar_render_program(forms, "compact", nil),
                    xar_with_py_js_check(
                        Td,
                        "eff",
                        PyOut,
                        'js-out',
                        'py-ok',
                        'py-err',
                        'js-ok',
                        'js-err',
                        begin
                            ReCmp = xar_parse_lisp(CmpOut),
                            NoLegacy = ((not al_truthy(xar_str_contains_p(PyOut, "!IMPURE"))) andalso
                                (not al_truthy(xar_str_contains_p('js-out', "!IMPURE"))) andalso
                                (not al_truthy(xar_str_contains_p(PyOut, "!pure"))) andalso
                                (not al_truthy(xar_str_contains_p('js-out', "@pure")))),
                            HasBanner = case (Ef1 =:= 4) of
                                true ->
                                    case (Ef5 =:= 4) of
                                        true ->
                                            case al_truthy(xar_has_all(
                                                PyOut,
                                                "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]",
                                                "effects: sys-exec=1"
                                            )) of
                                                true ->
                                                    xar_str_contains_p('js-out', "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            HasCaps = case al_truthy(xar_has_all(
                                PyOut,
                                "# !caps: !io\n",
                                "# !caps: (!io !fs-ro)\n",
                                "# !caps: !dyn\n",
                                "# !caps: !exec\n"
                            )) of
                                true ->
                                    case al_truthy(xar_has_all('js-out', "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn")) of
                                        true ->
                                            case al_truthy(xar_str_contains_p('ts-out', "@caps !dyn")) of
                                                true ->
                                                    case al_truthy(xar_has_all('rs-out', "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n")) of
                                                        true ->
                                                            case (not al_null(al_car(ReCmp))) of
                                                                true ->
                                                                    xar_has_all(CmpOut, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn");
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
                            Ok = case al_truthy('py-ok') of
                                true ->
                                    case al_truthy('js-ok') of
                                        true ->
                                            case al_truthy(NoLegacy) of
                                                true ->
                                                    case al_truthy(HasBanner) of true -> HasCaps; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            xar_st_report(
                                "effects-pure-by-default",
                                Ok,
                                case al_truthy(Ok) of
                                    true -> "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok";
                                    false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("leg")(NoLegacy), ("bnr")(HasBanner), ("caps")(HasCaps)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                                end
                            )
                        end
                    )
                end]
            )
        end
    ).

%% Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
%% syntax-checking both.
% !caps: (!io !fs !exec)
xar_st_mini_alien(Td) ->
    case (not al_truthy(xar_regular_file_p("bench/mini_alien.aln"))) of
        true -> xar_st_report("stress-mini-alien", true, "skipped (bench/mini_alien.aln not in cwd)");
        false ->
            T0 = sys_time_ns(),
            xar_with_parsed(
                "stress-mini-alien",
                forms,
                read_file("bench/mini_alien.aln"),
                begin
                    {values, PyOut, Df, _St, _Imp, Pyl} = xar_render_program(forms, "py", nil),
                    {values, JsOut, _Df2, _St2, _Imp2, Jsl} = xar_render_program(forms, "js", nil),
                    DtMs = xar_format_ms((sys_time_ns() - T0)),
                    xar_with_py_js_check(
                        Td,
                        "mini",
                        PyOut,
                        JsOut,
                        'py-ok',
                        'py-err',
                        'js-ok',
                        'js-err',
                        begin
                            Ok = case al_truthy('py-ok') of true -> 'js-ok'; false -> nil end,
                            xar_st_report(
                                "stress-mini-alien",
                                Ok,
                                case al_truthy(Ok) of
                                    true -> ("defuns=" ++ al_str(Df) ++ " py_lines=" ++ al_str(Pyl) ++ " js_lines=" ++ al_str(Jsl) ++ " render_ms=" ++ DtMs);
                                    false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                                end
                            )
                        end
                    )
                end
            )
    end.

%% Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
%% and short alias ops across all 4 target languages.
% !caps: (!io !fs !exec)
xar_st_typed_hints(Td) ->
    Src = ("(defstruct point (x i64) (y i64))\n" ++ "(defstruct box (val f64))\n" ++ "(defstruct legacy-pt (x y))\n" ++ "(defstruct node (tag sym) val (next any))\n" ++ "(struct pair-box (a i64) (b str))\n" ++ "(defun add-pts ((a point) (b point)) -> point\n" ++ "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n" ++ "        ((y i64) (fx+ (point-y a) (point-y b))))\n" ++ "    (make-point x y)))\n" ++ "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n" ++ "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n" ++ "         (v (f64-vec-ref fv 0)))\n" ++ "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n" ++ "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n" ++ "  (bind (k c) (values (len xs) (byte s 0))\n" ++ "    (let* ((m0 (map))\n" ++ "           (m1 (map \"a\" k \"b\" c))\n" ++ "           (m2 (put m1 \"c\" (int v)))\n" ++ "           (m3 (del m2 \"b\"))\n" ++ "           (ok (has m3 \"a\"))\n" ++ "           (g (get m3 \"a\"))\n" ++ "           (s1 (cat (sub s 0 1) (str g)))\n" ++ "           (x0 (at xs 0))\n" ++ "           (sy (sym s1)))\n" ++ "      (values (if ok (+ x0 g) 0) (str sy)))))\n" ++ "(def- local-inc ((x i64)) -> i64 (+ x 1))\n"),
    xar_with_parsed(
        "typed-hints-all-langs",
        forms,
        Src,
        xar_st_m_render(
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust")),
            [xar_with_py_js_check(
                Td,
                "ty",
                'py-out',
                'js-out',
                'py-ok',
                'py-err',
                'js-ok',
                'js-err',
                begin
                    PyChk = xar_has_all(
                        'py-out',
                        "def add_pts(a: Point, b: Point) -> Point:",
                        "x: int",
                        "val: float",
                        "list[int]",
                        "dict[str, int]",
                        "list[float]",
                        "tuple[int, str]",
                        "y: object",
                        "class PairBox:",
                        "def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:",
                        "al_at(s, 0)",
                        "al_int(v)",
                        "map_del(m2, \"b\")",
                        "def local_inc(x: int) -> int:"
                    ),
                    JsChk = xar_has_all(
                        'js-out',
                        "@param {Point}",
                        "@returns {Point}",
                        "new Map([[\"a\", k], [\"b\", c]])",
                        "al_at(s, 0n)",
                        "al_int(v)"
                    ),
                    TsChk = xar_has_all(
                        'ts-out',
                        "export function addPts(a: Point, b: Point): Point",
                        "readonly x: bigint;",
                        "readonly val: number;",
                        "ReadonlyMap<string, bigint>",
                        "Float64Array",
                        "export interface PairBox",
                        "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]",
                        "new Map()",
                        "al_len(xs)"
                    ),
                    RsChk = xar_has_all(
                        'rs-out',
                        "pub fn add_pts(a: Point, b: Point) -> Point",
                        "pub x: i64,",
                        "pub val: f64,",
                        "HashMap<String, i64>",
                        "Vec<f64>",
                        "pub struct PairBox",
                        "pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)",
                        "HashMap::new()",
                        "HashMap::from([(\"a\", k), (\"b\", c)])",
                        "al_at(s, 0)",
                        "(v as i64)",
                        "g.to_string()"
                    ),
                    Ok = case al_truthy('py-ok') of
                        true ->
                            case al_truthy('js-ok') of
                                true ->
                                    case al_truthy(PyChk) of
                                        true ->
                                            case al_truthy(JsChk) of
                                                true ->
                                                    case al_truthy(TsChk) of true -> RsChk; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    xar_st_report(
                        "typed-hints-all-langs",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok";
                            false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                        end
                    )
                end
            )]
        )
    ).

%% Self-test verifying source-preserving compact rewriting: canonical renames, preserved
%% comments/quotes, shadowing safety, size shrink, and re-parse parity.
% !caps: !io
xar_st_compact() ->
    Src = ("; keep-this-comment!\n" ++ "(defstruct pt (x i64) (y i64))\n" ++ "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n" ++ "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n" ++ "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n" ++ "    (let* ((m0 (make-map))\n" ++ "           (m1 (map-put m0 \"k\" (number-to-string a)))\n" ++ "           (g (map-get m1 \"k\"))\n" ++ "           (c (char-code-at s i))\n" ++ "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n" ++ "           (q '(defun string-append map-get))\n" ++ "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n" ++ "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n" ++ "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n" ++ "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n" ++ "                  (fx+ (string-length sub) (len msg)))))\n" ++ "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n"),
    xar_with_parsed(
        "compact-rerender-roundtrip",
        forms,
        Src,
        begin
            CmpOut = xar_st_m_rcmp_src(Src, forms, #{}),
            HasRenames = xar_has_all(
                CmpOut,
                "(def ",
                "(def- ",
                "(struct ",
                "(bind ",
                "(map)",
                "(cat ",
                "(get ",
                "(number-to-string a)",
                "(vec-ref v 0)",
                "(char-code-at s i)"
            ),
            HasComment = xar_str_contains_p(CmpOut, "; keep-this-comment!"),
            HasQuote = xar_str_contains_p(CmpOut, "'(defun string-append map-get)"),
            HasF64vec = xar_has_all(CmpOut, "(f64-vec-len fv)", "(f64-vec-ref fv 0)"),
            HasShadow = xar_has_all(CmpOut, "(number-to-string 5)", "(sub 1)", "(string-length sub)"),
            HasTypes = xar_str_contains_p(CmpOut, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64"),
            ShrankOk = ((al_len(CmpOut) < al_len(Src)) andalso (xar_count_lines(CmpOut) =:= xar_count_lines(Src))),
            ReparsedStd = xa_std_parse_lisp(CmpOut),
            ReparsedFast = xar_parse_lisp(CmpOut),
            ParseOk = ((not al_null(al_car(ReparsedFast))) andalso
                (xar_proper_list_len(ReparsedStd) =:= 3) andalso
                (xar_proper_list_len(al_cdr(ReparsedFast)) =:= 3)),
            Ok = case al_truthy(HasRenames) of
                true ->
                    case al_truthy(HasComment) of
                        true ->
                            case al_truthy(HasQuote) of
                                true ->
                                    case al_truthy(HasF64vec) of
                                        true ->
                                            case al_truthy(HasShadow) of
                                                true ->
                                                    case al_truthy(HasTypes) of
                                                        true ->
                                                            case al_truthy(ShrankOk) of true -> ParseOk; false -> nil end;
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
            xar_st_report(
                "compact-rerender-roundtrip",
                Ok,
                case al_truthy(Ok) of
                    true -> "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok";
                    false -> ("renames=" ++ xar_st_m_tf(HasRenames) ++ xar_st_m_flags([("comment")(HasComment), ("quote")(HasQuote), ("f64vec")(HasF64vec), ("shadow")(HasShadow), ("types")(HasTypes), ("shrink")(ShrankOk), ("parse")(ParseOk)]))
                end
            )
        end
    ).

%% Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
%% and `xa-jit-sandbox` rendering across all 5 targets.
% !caps: (!io !fs !exec)
xar_st_contracts(Td) ->
    Src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" ++ "  (requires (<= lo hi))\n" ++ "  (ensures (and (>= result lo) (<= result hi)))\n" ++ "  (if (< x lo) lo (if (> x hi) hi x)))\n" ++ "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n" ++ "  (requires (> (vec-len xs) 0))\n" ++ "  (ensures (>= result 0))\n" ++ "  (let* ((v1 (i64-vec-make 3 1))\n" ++ "         (v2 (i64-vec-from-list '(1 2 3)))\n" ++ "         (v3 (i64-vec-set v1 0 9))\n" ++ "         (s1 (i64-vec-sum v3))\n" ++ "         (fv2 (f64-vec-set fv 0 (f64 1)))\n" ++ "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n" ++ "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n" ++ "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n"),
    xar_with_parsed(
        "contracts-and-wave1",
        forms,
        Src,
        xar_st_m_render(
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust")),
            [begin
                CmpOut = xar_st_m_rcmp_src(Src, forms, #{}),
                xar_with_py_js_check(
                    Td,
                    "ctr",
                    'py-out',
                    'js-out',
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        PyChk = xar_has_all(
                            'py-out',
                            "assert (lo <= hi), \"requires\"",
                            "assert ((result >= lo) and (result <= hi)), \"ensures\"",
                            "return result",
                            "xs: list[int]",
                            "f64_vec_set(",
                            "isinstance(fv, list)",
                            "sum("
                        ),
                        JsChk = xar_has_all(
                            'js-out',
                            "@requires (lo <= hi)",
                            "@ensures ((result >= lo) && (result <= hi))",
                            "f64VecSet(",
                            "(fv instanceof Float64Array)",
                            "@param {bigint[]} xs"
                        ),
                        TsChk = xar_has_all(
                            'ts-out',
                            "@requires (lo <= hi)",
                            "@ensures ((result >= lo) && (result <= hi))",
                            "f64VecSet(",
                            "xs: bigint[]"
                        ),
                        RsChk = xar_has_all(
                            'rs-out',
                            "debug_assert!((lo <= hi));",
                            "debug_assert!(((result >= lo) && (result <= hi)));",
                            "xs: Vec<i64>",
                            "f64_vec_set(",
                            "let result ="
                        ),
                        CmpChk = xar_has_all(
                            CmpOut,
                            "(requires (<= lo hi))",
                            "(requires (> (vec-len xs) 0))",
                            "(f64-vec-set ",
                            "(f64-vecp fv)",
                            "(ensures (>= result 0))"
                        ),
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyChk) of
                                            true ->
                                                case al_truthy(JsChk) of
                                                    true ->
                                                        case al_truthy(TsChk) of
                                                            true ->
                                                                case al_truthy(RsChk) of true -> CmpChk; false -> nil end;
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
                        xar_st_report(
                            "contracts-and-wave1",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk), ("cmp_chk")(CmpChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                            end
                        )
                    end
                )
            end]
        )
    ).

%% Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
%% `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
% !caps: (!io !fs !exec)
xar_st_adt_and_decreases(Td) ->
    Src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" ++ "(def eval-expr ((e Expr)) -> i64\n" ++ "  (match e\n" ++ "    ((Lit n) n)\n" ++ "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" ++ "(def sample-expr () -> Expr\n" ++ "  (Add (Lit 2) (Lit 3)))\n" ++ "(def is-lit ((e Expr)) -> i64\n" ++ "  (match e\n" ++ "    ((Lit _) 1)\n" ++ "    (t 0)))\n" ++ "(def is-lit-expr ((e Expr)) -> i64\n" ++ "  (+ 0 (match e\n" ++ "         ((Lit _) 1)\n" ++ "         (t 0))))\n" ++ "(def is-add ((e Expr)) -> i64\n" ++ "  (match e\n" ++ "    ((Add _ _) 1)\n" ++ "    (else 0)))\n" ++ "(def bool-t ((b bool)) -> i64\n" ++ "  (match b\n" ++ "    (t 1)\n" ++ "    (else 0)))\n" ++ "(def sum-to ((n i64)) -> i64\n" ++ "  (requires (>= n 0))\n" ++ "  (decreases n)\n" ++ "  (ensures (>= result 0))\n" ++ "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" ++ "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n" ++ "  (let* ((raw (mmap-file p))\n" ++ "         (ax (f64-vec-axpy a x y))\n" ++ "         (st (xa-jit-sandbox-stats))\n" ++ "         (srv (unix-listen \"/tmp/s\"))\n" ++ "         (cli (unix-connect \"/tmp/s\"))\n" ++ "         (acc (unix-accept srv))\n" ++ "         (ln (unix-read-line acc))\n" ++ "         (wr (unix-write cli \"ok\")))\n" ++ "    (unix-close acc)\n" ++ "    (unix-close cli)\n" ++ "    (unix-close srv)\n" ++ "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n"),
    xar_with_parsed(
        "adt-and-decreases",
        forms,
        Src,
        xar_st_m_render(
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust")),
            [begin
                CmpOut = xar_st_m_rcmp_src(Src, forms, #{}),
                xar_with_py_js_check(
                    Td,
                    "adt",
                    'py-out',
                    'js-out',
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        PyChk = xar_has_all(
                            'py-out',
                            "@dataclass(frozen=True)",
                            "class Lit:",
                            "class Add:",
                            "Expr = Lit | Add",
                            "case _:",
                            "case True:",
                            "(1 if isinstance(",
                            "# decreases: n",
                            "assert (n >= 0), \"requires\"",
                            "assert (result >= 0), \"ensures\"",
                            "mmap_file(",
                            "f64_vec_axpy(",
                            "xa_jit_sandbox_stats(",
                            "unix_listen(",
                            "effects: xa-jit-call=1, io=9"
                        ),
                        JsChk = xar_has_all(
                            'js-out',
                            "@typedef",
                            "function Lit(n)",
                            "function Add(a, b)",
                            "} else {",
                            "(__xar_m === true)",
                            "// decreases: n",
                            "mmapFile(",
                            "f64VecAxpy("
                        ),
                        TsChk = xar_has_all(
                            'ts-out',
                            "export type Expr = ",
                            "export function Lit(",
                            "export function Add(",
                            "} else {",
                            "(__xar_m === true)",
                            "// decreases: n"
                        ),
                        RsChk = xar_has_all(
                            'rs-out',
                            "#[derive(Debug, Clone, PartialEq)]",
                            "pub enum Expr",
                            "Lit(i64),",
                            "Add(Box<Expr>, Box<Expr>),",
                            "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))",
                            "_ => {",
                            "true => {",
                            "// decreases: n"
                        ),
                        CmpFast = xar_parse_lisp(CmpOut),
                        CmpChk = case (not al_null(al_car(CmpFast))) of
                            true ->
                                xar_has_all(CmpOut, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)");
                            false -> nil
                        end,
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyChk) of
                                            true ->
                                                case al_truthy(JsChk) of
                                                    true ->
                                                        case al_truthy(TsChk) of
                                                            true ->
                                                                case al_truthy(RsChk) of true -> CmpChk; false -> nil end;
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
                        xar_st_report(
                            "adt-and-decreases",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk), ("cmp_chk")(CmpChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                            end
                        )
                    end
                )
            end]
        )
    ).

%% Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
%% JS/TS `_tag`, comment `*/`/newline sanitization, and `_xa_m0` hygiene.
% !caps: (!io !fs !exec)
xar_st_security_fixes(Td) ->
    Src = ("(data Opt (None) (Some (val i64)))\n" ++ "(data TagNode (Leaf (tag sym)) (EmptyVal))\n" ++ "(def opt-or ((o Opt) (d i64)) -> i64\n" ++ "  (match o (None d) ((Some v) v)))\n" ++ "(def mk-none () -> Opt None)\n" ++ "(def mk-empty-tag () -> TagNode EmptyVal)\n" ++ "(def match-tag ((n TagNode)) -> sym\n" ++ "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n" ++ "(def cmt-safe ((s str) (n i64)) -> i64\n" ++ "  (requires (equal s \"*/ alert(1) /*\"))\n" ++ "  (decreases \"a\\nb\")\n" ++ "  n)\n" ++ "(def py-sym-match ((_g0 i64) (x any)) -> i64\n" ++ "  (match x ('ok _g0) (_ 0)))\n"),
    xar_with_parsed(
        "security-fixes",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust")),
            [xar_with_py_js_check(
                Td,
                "sec",
                'py-out',
                'js-out',
                'py-ok',
                'py-err',
                'js-ok',
                'js-err',
                begin
                    SanNl = (xar_sanitize_comment("a\nb*/c", true) =:= "a b* /c"),
                    PyChk = case al_truthy(SanNl) of
                        true ->
                            xar_has_all(
                                'py-out',
                                "return None_()",
                                "case None_():",
                                "class EmptyVal:",
                                "TagNode = Leaf | EmptyVal",
                                "return EmptyVal()",
                                "case EmptyVal():",
                                "_xa_m0",
                                "# decreases: \"a\\nb\""
                            );
                        false -> nil
                    end,
                    JsChk = xar_st_m_chk(
                        'js-out',
                        [a__has(
                            "return None();",
                            "=== \"None\"",
                            "_tag: \"Leaf\", tag",
                            "return EmptyVal();",
                            "_tag === \"EmptyVal\"",
                            "// decreases: \"a\\nb\"",
                            "* / alert(1)"
                        ), a__no("*/ alert(1)")]
                    ),
                    TsChk = xar_st_m_chk(
                        'ts-out',
                        [a__has(
                            "return None();",
                            "export type TagNode =",
                            "return EmptyVal();",
                            "{ _tag: \"Leaf\"; tag:",
                            "_tag === \"EmptyVal\"",
                            "// decreases: \"a\\nb\"",
                            "* / alert(1)"
                        ), a__no("*/ alert(1)")]
                    ),
                    RsChk = xar_has_all(
                        'rs-out',
                        "Opt::None",
                        "pub enum TagNode",
                        "TagNode::EmptyVal =>",
                        "// decreases: \"a\\nb\""
                    ),
                    Ok = case al_truthy('py-ok') of
                        true ->
                            case al_truthy('js-ok') of
                                true ->
                                    case al_truthy(PyChk) of
                                        true ->
                                            case al_truthy(JsChk) of
                                                true ->
                                                    case al_truthy(TsChk) of true -> RsChk; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    xar_st_report(
                        "security-fixes",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok";
                            false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                        end
                    )
                end
            )]
        )
    ).

%% Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
%% `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
% !caps: (!io !fs !exec)
xar_st_sprint234(Td) ->
    Src = ("(data (Option a) (None) (Some (val a)))\n" ++ "(data (Result a e) (Ok (val a)) (Err (err e)))\n" ++ "(struct (Box a) (val a))\n" ++ "(data Msg (Ping (n i64)))\n" ++ "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n" ++ "  (Some x))\n" ++ "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n" ++ "  (match o\n" ++ "    ((Some v) :when (> v 0) v)\n" ++ "    ((Some v) 0)\n" ++ "    (None 0)))\n" ++ "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" ++ "  (funcall f x))\n" ++ "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n" ++ "  (with-arena\n" ++ "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n" ++ "      (let ((d (f32-vec-dot a tmp))\n" ++ "            (s1 (i32-vec-sum b))\n" ++ "            (idx (u8-vec-find c 65 0)))\n" ++ "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n" ++ "(def check-res ((r (Result i64 str))) -> i64\n" ++ "  (match r\n" ++ "    ((Ok v) :when (> v 10) v)\n" ++ "    ((Ok v) (unwrap-pos (Some v)))\n" ++ "    ((Err _) -1)))\n" ++ "(def guard-fall ((x i64)) -> i64\n" ++ "  (match x\n" ++ "    (n :when (> n 5) n)\n" ++ "    (_ 0)))\n" ++ "(def wait-msg () -> i64\n" ++ "  (recv-match\n" ++ "    ((Ping v) :when (> v 0) v)\n" ++ "    ((:after 50) 0)))\n" ++ "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n" ++ "  (par-let (((a i64) (force (future 10)))\n" ++ "            (b (if (futurep (future 1)) 1 0)))\n" ++ "    (let ((ys (pmap-vec f xs)))\n" ++ "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n" ++ "(module Geo\n" ++ "  (export norm2)\n" ++ "  (import Extra :only (helper) :as ex)\n" ++ "  (def norm2 ((x i64)) -> i64\n" ++ "    (+ (ex/helper x) 1)))\n"),
    xar_with_parsed(
        "sprint234",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust"), cmp_src(':cmp-src', nil)),
            [begin
                CmpAst = xar_st_m_r(forms, "compact", nil),
                xar_with_py_js_check(
                    Td,
                    "sp234",
                    'py-out',
                    'js-out',
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        ReSrc = xar_parse_lisp('cmp-src'),
                        ReAst = xar_parse_lisp(CmpAst),
                        PyChk = xar_st_m_chk(
                            'py-out',
                            [a__has(
                                "Generic[A]",
                                "Option[int]",
                                "Result[int, str]",
                                "f32_vec_dot",
                                "if (v > 0):",
                                "if (n > 5):",
                                "# with-arena",
                                "# par-let",
                                "pmap_vec",
                                "pfold",
                                "futurep",
                                "force(future(10))",
                                "# recv-match",
                                "pure view (python)",
                                "2 effectful",
                                "# !caps: (!io !fs-ro)",
                                "# !caps: !dyn",
                                "ex.helper",
                                "!unique"
                            ), a__no("!pure")]
                        ),
                        JsChk = xar_st_m_chk(
                            'js-out',
                            [a__has(
                                "f32VecDot",
                                "@caps (!io !fs-ro)",
                                "@caps !dyn",
                                "with-arena",
                                "// par-let",
                                "pmapVec",
                                "pfold",
                                "recv-match",
                                "ex.helper",
                                "&&"
                            ), a__no("@pure")]
                        ),
                        TsChk = xar_has_all(
                            'ts-out',
                            "type Option<A> =",
                            "type Result<A, E> =",
                            "interface Box<A>",
                            "Option<bigint>",
                            "Result<bigint, string>",
                            "@caps !dyn",
                            "namespace geo",
                            "ex.helper",
                            "// par-let",
                            "pmapVec",
                            "Float32Array"
                        ),
                        RsChk = xar_has_all(
                            'rs-out',
                            "pub enum Option<A>",
                            "pub struct Box<A>",
                            "Option<i64>",
                            "Result<i64, String>",
                            "// !caps: !dyn",
                            "if (v > 0) =>",
                            "pub mod geo",
                            "ex::helper",
                            "// par-let",
                            "pmap_vec",
                            "Vec<f32>"
                        ),
                        CmpChk = case (not al_null(al_car(ReSrc))) of
                            true ->
                                case (not al_null(al_car(ReAst))) of
                                    true ->
                                        case al_truthy(xar_has_all(
                                            'cmp-src',
                                            "(Option a)",
                                            "!f32-vec",
                                            "(!io !fs-ro)",
                                            "-> i64 !dyn",
                                            "(x i64 (> x 0))",
                                            "-> (i64 (>= result 0))",
                                            ":when",
                                            "(with-arena",
                                            "(par-let",
                                            "(recv-match",
                                            "(module Geo"
                                        )) of
                                            true ->
                                                xar_has_all(
                                                    CmpAst,
                                                    "!f32-vec",
                                                    "(!io !fs-ro)",
                                                    "-> i64 !dyn",
                                                    ":when",
                                                    "(with-arena",
                                                    "(par-let",
                                                    "(pmap-vec",
                                                    "(pfold",
                                                    "(recv-match",
                                                    "(module geo"
                                                );
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyChk) of
                                            true ->
                                                case al_truthy(JsChk) of
                                                    true ->
                                                        case al_truthy(TsChk) of
                                                            true ->
                                                                case al_truthy(RsChk) of true -> CmpChk; false -> nil end;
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
                        xar_st_report(
                            "sprint234",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk), ("cmp_chk")(CmpChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                            end
                        )
                    end
                )
            end]
        )
    ).

%% Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
%% truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
xar_st_fid_src() ->
    ("(def foo-bar (x) (+ x 1))\n" ++ "(def foo_bar (x) (+ x 1000))\n" ++ "(def a? (x) x)\n" ++ "(def a-p (x) x)\n" ++ "(def class (x) x)\n" ++ "(def class_ (x) x)\n" ++ "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n" ++ "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n" ++ "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n" ++ "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n" ++ "(def truthy (x) (if x 'yes 'no))\n" ++ "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n" ++ "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n" ++ "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n" ++ "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n" ++ "(def big () 100000000000000000000)\n").

%% Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
%% parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
% !caps: (!io !fs !exec)
xar_st_fidelity(Td) ->
    xar_with_parsed(
        "render-fidelity",
        forms,
        xar_st_fid_src(),
        xar_st_m_render(
            forms,
            (py("py"))(js("js"), ts("ts"), rs("rust")),
            [xar_with_py_js_check(
                Td,
                "fid",
                py,
                js,
                'py-ok',
                'py-err',
                'js-ok',
                'js-err',
                begin
                    MPy = xar_has_all(
                        py,
                        "def foo_bar(x)",
                        "def foo_bar_2(x)",
                        "foo_bar_2(1)",
                        "def a_p_2(x)",
                        "def class__2(x)"
                    ),
                    MJs = xar_has_all(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)"),
                    MRs = xar_has_all(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x"),
                    DPy = xar_has_all(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))"),
                    DJs = xar_st_m_chk(
                        js,
                        [a__has("al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)"), a__no("(a / b)", "(a % b)")]
                    ),
                    DTs = xar_has_all(ts, "al_div(a, b)", "function al_mod(a: any, b: any)"),
                    DRs = xar_st_m_chk(
                        rs,
                        [a__has(
                            "al_div(a, b)",
                            "al_mod(a, b)",
                            "fn al_div(a: i64, b: i64)",
                            "(if (a == 1) { 42 } else { None })"
                        ), a__no("(a / b)")]
                    ),
                    LRs = xar_has_all(rs, "let x_2 = y;", "let y_2 = x;"),
                    LPy = xar_has_all(py, "x_2 = y", "y_2 = x", "x_2 = 2"),
                    TPy = xar_st_m_chk(
                        py,
                        [a__has(
                            "if al_truthy(x):",
                            "def al_truthy(x)",
                            "al_truthy(a)",
                            "al_or(",
                            "((a < 1) and al_truthy(g(b)))"
                        ), a__no("if x:")]
                    ),
                    TJs = xar_st_m_chk(js, [a__has("if (al_truthy(x))", "const al_truthy ="), a__no("if (x)")]),
                    TTs = xar_str_contains_p(ts, "al_truthy(x)"),
                    EJs = xar_has_all(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)"),
                    EPy = xar_has_all(py, "al_eq(a, b)", "def al_eq(a, b)"),
                    IAll = case al_truthy(xar_str_contains_p(py, "al_at(v, -1)")) of
                        true ->
                            case al_truthy(xar_str_contains_p(js, "al_at(v, -1n)")) of
                                true ->
                                    case al_truthy(xar_str_contains_p(rs, "al_vec_ref(v, -2)")) of
                                        true ->
                                            case al_truthy(xar_str_contains_p(js, "al_vec_ref(v, 1n)")) of
                                                true ->
                                                    xar_str_contains_p(py, "v[1]");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    WAll = case al_truthy(xar_has_all(py, "al_wrap((a + 1))", "def al_wrap(x)")) of
                        true ->
                            case al_truthy(xar_str_contains_p(js, "al_wrap((a * a))")) of
                                true ->
                                    case al_truthy(xar_str_contains_p(rs, "al_wrap((a << 3))")) of
                                        true ->
                                            xar_str_contains_p(ts, "al_wrap((-a))");
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    BAll = case al_truthy(xar_str_contains_p(js, "100000000000000000000n")) of
                        true ->
                            case al_truthy(xar_str_contains_p(py, "return 100000000000000000000")) of
                                true ->
                                    xar_str_contains_p(rs, "100000000000000000000i128");
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Ok = case al_truthy('py-ok') of
                        true ->
                            case al_truthy('js-ok') of
                                true ->
                                    case al_truthy(MPy) of
                                        true ->
                                            case al_truthy(MJs) of
                                                true ->
                                                    case al_truthy(MRs) of
                                                        true ->
                                                            case al_truthy(DPy) of
                                                                true ->
                                                                    case al_truthy(DJs) of
                                                                        true ->
                                                                            case al_truthy(DTs) of
                                                                                true ->
                                                                                    case al_truthy(DRs) of
                                                                                        true ->
                                                                                            case al_truthy(LRs) of
                                                                                                true ->
                                                                                                    case al_truthy(LPy) of
                                                                                                        true ->
                                                                                                            case al_truthy(TPy) of
                                                                                                                true ->
                                                                                                                    case al_truthy(TJs) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(TTs) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(EJs) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(EPy) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(IAll) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(WAll) of true -> BAll; false -> nil end;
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
                    xar_st_report(
                        "render-fidelity",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok";
                            false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ " mangle=" ++ xar_st_m_tf(MPy) ++ xar_st_m_tf(MJs) ++ xar_st_m_tf(MRs) ++ " div=" ++ xar_st_m_tf(DPy) ++ xar_st_m_tf(DJs) ++ xar_st_m_tf(DTs) ++ xar_st_m_tf(DRs) ++ " let=" ++ xar_st_m_tf(LRs) ++ xar_st_m_tf(LPy) ++ " truthy=" ++ xar_st_m_tf(TPy) ++ xar_st_m_tf(TJs) ++ xar_st_m_tf(TTs) ++ " eq=" ++ xar_st_m_tf(EJs) ++ xar_st_m_tf(EPy) ++ xar_st_m_flags([("at")(IAll), ("wrap")(WAll), ("big")(BAll)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                        end
                    )
                end
            )]
        )
    ).

%% Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
%% rewritten to non-equivalent polymorphic aliases.
xar_st_cf_kept(O) ->
    xar_has_all(
        O,
        "(number-to-string a)",
        "(symbol-to-string a)",
        "(string-length s)",
        "(vec-ref a 0)",
        "(char-code-at s 0)",
        "(map-put a b 1)",
        "(vec-set a 0 1)",
        "(string-to-number s)",
        "(f64->str a)",
        "(f64->int a)",
        "(string-to-symbol s)",
        "(map-len a)",
        "(vec-len a)"
    ).

%% Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
%% `map-get`/`has`/`del`) still canonicalize.
xar_st_cf_safe(O) ->
    xar_has_all(O, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)").

%% Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
%% exact aliases, and respect pattern-bound shadowing.
% !caps: !io
xar_st_compact_fidelity() ->
    Src = ("(def f (a b s)\n" ++ "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n" ++ "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n" ++ "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n" ++ "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n" ++ "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n"),
    xar_with_parsed(
        "compact-fidelity",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (out(':cmp-src'))(out2(':cmp')),
            [begin
                Ok = case al_truthy(xar_st_cf_kept(out)) of
                    true ->
                        case al_truthy(xar_st_cf_kept(out2)) of
                            true ->
                                case al_truthy(xar_st_cf_safe(out)) of
                                    true ->
                                        case al_truthy(xar_st_cf_safe(out2)) of
                                            true ->
                                                case al_truthy(xar_str_contains_p(out, "(substring \"ab\" 0 1)")) of
                                                    true ->
                                                        xar_str_contains_p(out2, "(substring \"ab\" 0 1)");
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
                xar_st_report(
                    "compact-fidelity",
                    Ok,
                    case al_truthy(Ok) of
                        true -> "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize";
                        false -> ("src-rewriter=" ++ out ++ " ast-rewriter=" ++ out2)
                    end
                )
            end]
        )
    ).

%% Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
%% generic-arity vs refinement return-type disambiguation.
% !caps: (!io !fs !exec)
xar_st_mod_scope_and_refinements(Td) ->
    Src = ("(struct Point (x i64) (y i64))\n" ++ "(struct (Box a) (val a))\n" ++ "(data (Option a) (None) (Some (val a)))\n" ++ "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n" ++ "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n" ++ "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n" ++ "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n" ++ "(module Alpha\n" ++ "  (export helper Tag MakeTag EmptyTag)\n" ++ "  (struct Tag (v i64))\n" ++ "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" ++ "  (def helper ((x i64)) -> i64 (+ x 1))\n" ++ "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n" ++ "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n" ++ "(module Beta\n" ++ "  (export helper Tag MakeTag EmptyTag)\n" ++ "  (struct Tag (v i64))\n" ++ "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" ++ "  (def helper ((x i64)) -> i64 (+ x 10))\n" ++ "  (def use-beta ((x i64)) -> i64 (helper x)))\n" ++ "(module foo-bar (export k) (def k () -> i64 1))\n" ++ "(module foo_bar (export k) (def k () -> i64 2))\n" ++ "(import Alpha :as al)\n" ++ "(import Beta :only (helper))\n" ++ "(import ExtMod :only (extfn))\n" ++ "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n"),
    xar_with_parsed(
        "mod-scope-and-refinements",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust")),
            [begin
                CmpAst = xar_st_m_r(forms, "compact", nil),
                xar_with_py_js_check(
                    Td,
                    "r3m2h1",
                    'py-out',
                    'js-out',
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        PyChk = xar_st_m_chk(
                            'py-out',
                            [a__has(
                                "def use_box_opt(x: int) -> Box[Option[int]]:",
                                "def use_box_ref(x: int) -> Box[int]:",
                                "def use_point_ref(x: int) -> Point:",
                                "assert (point_x(result) > 0), \"ensures\"",
                                "assert (not (result is None)), \"ensures\"",
                                "assert (box_val(result) > 0), \"ensures\"",
                                "def alpha__helper(",
                                "def beta__helper(",
                                "class Alpha__Tag:",
                                "class Beta__Tag:",
                                "class Alpha__MakeTag:",
                                "class Beta__MakeTag:",
                                "alpha__helper(5)",
                                "beta__helper(5)",
                                "return beta__helper(x)",
                                "from extmod import extfn"
                            ), a__no("import alpha", "from beta import")]
                        ),
                        JsChk = xar_st_m_chk(
                            'js-out',
                            [a__has(
                                "@returns {Box<Option<bigint>>}",
                                "@ensures (pointX(result) > 0n)",
                                "@ensures (!(result === null))",
                                "function alpha__helper(",
                                "function beta__helper(",
                                "class Alpha__Tag",
                                "class Beta__Tag",
                                "alpha__helper(5n)",
                                "beta__helper(5n)",
                                "// import extmod (extfn)"
                            ), a__no("// import alpha", "// import beta")]
                        ),
                        TsRsCmpChk = case al_truthy(xar_has_all('ts-out', "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;")) of
                            true ->
                                case al_truthy(xar_has_all(
                                    'rs-out',
                                    "Box<Option<i64>>",
                                    "pub mod foo_bar",
                                    "pub mod foo_bar_2",
                                    "use crate::alpha as al;",
                                    "debug_assert!((point_x(result) > 0));"
                                )) of
                                    true ->
                                        xar_has_all(
                                            CmpAst,
                                            "-> (box (option i64))",
                                            "-> (point (> (point-x result) 0))",
                                            "-> (list (not (null result)))"
                                        );
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyChk) of
                                            true ->
                                                case al_truthy(JsChk) of true -> TsRsCmpChk; false -> nil end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        xar_st_report(
                            "mod-scope-and-refinements",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "inline module scoping (py/js) & generic-arity refinements ok";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("trc")(TsRsCmpChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                            end
                        )
                    end
                )
            end]
        )
    ).

%% Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
%% Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
%% match patterns, and non-literal symbol tokens.
xar_st_float_src() ->
    ("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n" ++ "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n" ++ "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n" ++ "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n" ++ "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n").

%% f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
%% literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
% !caps: (!io !fs !exec)
xar_st_float_literals(Td) ->
    xar_with_parsed(
        "float-literals",
        forms,
        xar_st_float_src(),
        xar_st_m_render(
            forms,
            (py("py"))(js("js"), ts("ts"), rs("rust")),
            [xar_st_float_check(Td, py, js, ts, rs)]
        )
    ).

%% Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
%% literal rendering and non-literal symbol preservation.
% !caps: (!io !fs !exec)
xar_st_float_check(Td, Py, Js, Ts, Rs) ->
    Pyp = xar_path_join(Td, "fl.py"),
    Jsp = xar_path_join(Td, "fl.js"),
    write_file(Pyp, Py),
    write_file(Jsp, Js),
    {values, PyOk, PyErr} = xar_validate_py(Pyp),
    {values, JsOk, JsErr} = xar_validate_js(Jsp),
    Pyb = xar_which_cached("python3", Td),
    Nodeb = xar_which_cached("node", Td),
    Pr = case (Pyb =:= "") of
        true ->
            xar_skip("python3", "float-literals python execution", Pyp),
            [0, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""];
        false -> sys_exec([Pyb, "-"], (Py ++ "\nprint(plain())\n"))
    end,
    Jr = case (Nodeb =:= "") of
        true ->
            xar_skip("node", "float-literals node execution", Jsp),
            [0, "1.5,1e+22,5e-324,0.1,100000,0.25", ""];
        false -> sys_exec([Nodeb, "-"], (Js ++ "\nconsole.log(plain().join(\",\"));\n"))
    end,
    TxtOk = case al_truthy(xar_has_all(
        Py,
        "(3.14159 * (r * r))",
        "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]",
        "al_equal(__xar_m, 1.5)",
        "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")"
    )) of
        true ->
            case al_truthy(xar_has_all(
                Js,
                "(3.14159 * (r * r))",
                "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
                "(__xar_m === 1.5)"
            )) of
                true ->
                    case al_truthy(xar_has_all(Ts, "(3.14159 * (r * r))", "-0.0")) of
                        true ->
                            xar_has_all(
                                Rs,
                                "(3.14159 * (r * r))",
                                "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
                                "1.5 =>"
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    RunOk = ((al_car(Pr) =:= 0) andalso
        (xar_trim(al_car(al_cdr(Pr))) =:= "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") andalso
        (al_car(Jr) =:= 0) andalso
        (xar_trim(al_car(al_cdr(Jr))) =:= "1.5,1e+22,5e-324,0.1,100000,0.25")),
    Ok = case al_truthy(PyOk) of
        true ->
            case al_truthy(JsOk) of
                true ->
                    case al_truthy(TxtOk) of true -> RunOk; false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    xar_safe_unlink(Pyp),
    xar_safe_unlink(Jsp),
    xar_st_report(
        "float-literals",
        Ok,
        case al_truthy(Ok) of
            true -> "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols";
            false -> ("txt=" ++ xar_st_m_tf(TxtOk) ++ " run=" ++ xar_st_m_tf(RunOk) ++ " py_err=" ++ PyErr ++ " js_err=" ++ JsErr ++ " py=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " js=" ++ xar_trim(al_car(al_cdr(Jr))) ++ "\n" ++ Py)
        end
    ).

%% JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
%% and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
% !caps: (!io !fs !exec)
xar_st_js_ints(Td) ->
    Src = ("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n" ++ "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)" ++ " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)" ++ " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)" ++ " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))" ++ " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")" ++ " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n" ++ "(def bad () (+ 1 1.5))\n" ++ "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("js-integers", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render(
                Forms,
                (js("js"))(ts("ts")),
                [begin
                    Nodeb = xar_which_cached("node", Td),
                    Want = "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30",
                    Jr = case (Nodeb =:= "") of
                        true ->
                            xar_skip("node", "js-integers execution", (Td ++ "/x")),
                            [0, Want, ""];
                        false ->
                            sys_exec(
                                [Nodeb, "-"],
                                (js ++ "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n" ++ "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n")
                            )
                    end,
                    Ok = case (al_car(Jr) =:= 0) of
                        true ->
                            case (xar_trim(al_car(al_cdr(Jr))) =:= Want) of
                                true ->
                                    case al_truthy(xar_has_all(js, "9007199254740993n", "integer model: every Alien integer is a BigInt")) of
                                        true ->
                                            xar_str_contains_p(ts, "bigint");
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    xar_st_report(
                        "js-integers",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws";
                            false -> ("js=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)))
                        end
                    )
                end]
            )
    end.

%% Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
%% confirming a `nil` `case` key never matches.
% !caps: (!io !fs !exec)
xar_st_bytes_case(Td) ->
    Src = ("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n" ++ "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n" ++ "(def cm (x) (case x (nil 0) (else 3)))\n"),
    xar_with_parsed(
        "bytes-and-nil-case",
        forms,
        Src,
        xar_st_m_render(
            forms,
            (py("py"))(js("js"), rs("rust")),
            [begin
                Pyb = xar_which_cached("python3", Td),
                Nodeb = xar_which_cached("node", Td),
                Pr = case (Pyb =:= "") of
                    true ->
                        xar_skip("python3", "bytes-and-nil-case python execution", (Td ++ "/x")),
                        [0, "[6, 195, 195, 3] 9 3 1 1 9", ""];
                    false -> sys_exec([Pyb, "-"], (py ++ "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n"))
                end,
                Jr = case (Nodeb =:= "") of
                    true ->
                        xar_skip("node", "bytes-and-nil-case javascript execution", (Td ++ "/x")),
                        [0, "6,195,195,3 9 3 1 1 9", ""];
                    false ->
                        sys_exec(
                            [Nodeb, "-"],
                            (js ++ "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n")
                        )
                end,
                Ok = case (al_car(Pr) =:= 0) of
                    true ->
                        case (xar_trim(al_car(al_cdr(Pr))) =:= "[6, 195, 195, 3] 9 3 1 1 9") of
                            true ->
                                case (al_car(Jr) =:= 0) of
                                    true ->
                                        case (xar_trim(al_car(al_cdr(Jr))) =:= "6,195,195,3 9 3 1 1 9") of
                                            true ->
                                                case (not al_truthy(xar_str_contains_p(py, "case None"))) of
                                                    true ->
                                                        case (not al_truthy(xar_str_contains_p(js, "case null"))) of
                                                            true ->
                                                                xar_st_m_chk(rs, [a__has("approximate: byte-string sub"), a__no("None =>")]);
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
                xar_st_report(
                    "bytes-and-nil-case",
                    Ok,
                    case al_truthy(Ok) of
                        true -> "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches";
                        false -> ("py=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)))
                    end
                )
            end]
        )
    ).

%% Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
%% defs and deduplicate across all 4 targets.
% !caps: (!io !fs !exec)
xar_st_shadowing(Td) ->
    Src = ("(def g () 10)\n" ++ "(def- h () 5)\n" ++ "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n" ++ "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n" ++ "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n" ++ "(def f3 (g) (+ g 1))\n" ++ "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n" ++ "(module ShMod\n" ++ "  (export mg mf)\n" ++ "  (def mg () 10)\n" ++ "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n" ++ "(import ShMod)\n" ++ "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n"),
    xar_with_parsed(
        "shadowing-dedup",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust")),
            [xar_with_py_js_check(
                Td,
                "shad",
                'py-out',
                'js-out',
                'py-ok',
                'py-err',
                'js-ok',
                'js-err',
                begin
                    PyChk = xar_st_m_chk(
                        'py-out',
                        [a__has(
                            "g_2 = 20",
                            "y = (g() + 1)",
                            "return (g_2 + y)",
                            "h_2 = 20",
                            "x_2 = 20",
                            "def f3(g):",
                            "def mf_imp():",
                            "mg_2 = 20"
                        ), a__no("par_let(x(")]
                    ),
                    JsChk = xar_st_m_chk(
                        'js-out',
                        [a__has(
                            "const g_2 = 20n;",
                            "const y = (g() + 1n);",
                            "return (g_2 + y);",
                            "const h_2 = 20n;",
                            "const x_2 = 20n;",
                            "function f3(g)",
                            "const mg_2 = 20n;"
                        ), a__no("parLet(x(")]
                    ),
                    TsChk = xar_st_m_chk(
                        'ts-out',
                        [a__has(
                            "const g_2 = 20n;",
                            "const y = (g() + 1n);",
                            "const h_2 = 20n;",
                            "const x_2 = 20n;",
                            "function f3(g: unknown)",
                            "const mg_2 = 20n;"
                        ), a__no("parLet(x(", "const mg = 20n;")]
                    ),
                    RsChk = xar_st_m_chk(
                        'rs-out',
                        [a__has(
                            "let g_2 = 20;",
                            "let y = (g() + 1);",
                            "(g_2 + y)",
                            "let h_2 = 20;",
                            "let x_2 = 20;",
                            "let y = (x + 1);",
                            "pub fn f3(g: Val)",
                            "let mg_2 = 20;"
                        ), a__no("par_let(x(", "let mg = 20;")]
                    ),
                    Ok = case al_truthy('py-ok') of
                        true ->
                            case al_truthy('js-ok') of
                                true ->
                                    case al_truthy(PyChk) of
                                        true ->
                                            case al_truthy(JsChk) of
                                                true ->
                                                    case al_truthy(TsChk) of true -> RsChk; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    xar_st_report(
                        "shadowing-dedup",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "top-level/module def shadowing & Rust let dedup ok";
                            false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                        end
                    )
                end
            )]
        )
    ).

%% Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
%% in JS/Rust, compact preservation, and bad-step rejection.
% !caps: (!io !fs !exec)
xar_st_thread_last(Td) ->
    Src = ("(def inc (x) (+ x 1))\n" ++ "(def g (a b) (+ a b))\n" ++ "(def h (a b) (- a b))\n" ++ "(def demo () (->> 5 inc (- 20) inc))\n" ++ "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n" ++ "(print (demo))\n" ++ "(print (ord))\n"),
    xar_with_parsed(
        "thread-last-render",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (py_out("py"))(js_out("js"), rs_out("rust")),
            [begin
                CmpOut = xar_compact_src_rewrite(Src, forms),
                PyP = xar_path_join(Td, "th.py"),
                _W = write_file(PyP, 'py-out'),
                Pyb = xar_which_cached("python3", Td),
                Pr = case (Pyb =:= "") of
                    true ->
                        xar_skip("python3", "thread-last-render python execution", (Td ++ "/x")),
                        [0, "15\n1\n2\n3\n85", ""];
                    false -> sys_exec([Pyb, PyP], "")
                end,
                _U = xar_safe_unlink(PyP),
                PyOk = ((al_car(Pr) =:= 0) andalso (xar_trim(al_nth(1, Pr)) =:= "15\n1\n2\n3\n85")),
                JsChk = xar_has_all('js-out', "__th_1", "inc("),
                RsChk = xar_has_all('rs-out', "__th_1", "inc("),
                CmpChk = xar_str_contains_p(CmpOut, "(->> 5 inc (- 20) inc)"),
                BadChk = ((not al_truthy(xar_thread_step_ok_p(42))) andalso
                    (not al_truthy(xar_thread_step_ok_p(true))) andalso
                    (not al_truthy(xar_thread_step_ok_p([true, 1]))) andalso
                    (not al_truthy(xar_thread_step_ok_p([nil, 2]))) andalso
                    (not al_truthy(xar_thread_step_ok_p([42, 2]))) andalso
                    (not al_truthy(xar_thread_step_ok_p(['let', [[x, 1]], x])))),
                Ok = case al_truthy(PyOk) of
                    true ->
                        case al_truthy(JsChk) of
                            true ->
                                case al_truthy(RsChk) of
                                    true ->
                                        case al_truthy(CmpChk) of true -> BadChk; false -> nil end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end,
                xar_st_report(
                    "thread-last-render",
                    Ok,
                    case al_truthy(Ok) of
                        true -> "py=15,1,2,3,85 js/rs/compact/bad-step ok";
                        false -> ("py=" ++ xar_trim(al_nth(1, Pr)) ++ xar_st_m_flags([("js")(JsChk), ("rs")(RsChk), ("cmp")(CmpChk), ("bad")(BadChk)]))
                    end
                )
            end]
        )
    ).

%% ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
%% renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
%% with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
%% Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
%% comments, and malformed inputs) for reader-parity testing.
xar_rc_snippets() ->
    [
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ].

%% Check that two parsed ASTs are structurally equal and format identically via `format-program`.
xar_rc_same(A, B) ->
    ((A =:= B) andalso (format_program(A) =:= format_program(B))).

%% Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
%% yields the exact adapted AST.
% !caps: !try
xar_rc_check(Txt) ->
    B = al_try(fun() -> parse_lisp(Txt) end),
    M = xar_parse_lisp(Txt),
    case (al_at(B, 0) =:= ok) of
        true -> case al_null(al_car(M)) of
            true -> "tool rejects input the compiler accepts";
            false -> case al_truthy(xar_rc_same(xar_vl(al_at(B, 1)), al_cdr(M))) of
                true -> nil;
                false -> "AST differs from the compiler's reader"
            end
        end;
        false -> case al_truthy(al_car(M)) of
            true -> "tool accepts input the compiler rejects";
            false -> nil
        end
    end.

%% Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
%% mismatch or nil.
% !caps: !try
xar_rc_check_all(Items, I) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            E = xar_rc_check(al_car(Items)),
            case (E =:= nil orelse E =:= []) of
                true -> xar_rc_check_all(al_cdr(Items), al_wrap((I + 1)));
                false -> ("snippet " ++ al_str(I) ++ ": " ++ E)
            end
    end.

%% Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory.
% !caps: !fs-ro
xar_rc_corpus_path() ->
    case (not al_null(sys_stat("tests/reader_corpus.aln"))) of
        true -> "tests/reader_corpus.aln";
        false -> case (not al_null(sys_stat("../tests/reader_corpus.aln"))) of
            true -> "../tests/reader_corpus.aln";
            false -> nil
        end
    end.

%% names defined by "def NAME(" lines of a python rendering
% -spec xar_rc_py_def_names(string(), integer(), integer(), xar_strlist()) -> xar_strlist().
xar_rc_py_def_names(Py, I, N, Acc) ->
    P = string_find(Py, "\ndef ", I),
    case (P < 0) of
        true -> lists:reverse(Acc);
        false ->
            Q = string_find(Py, "(", al_wrap((P + 5))),
            case (Q < 0) of
                true -> lists:reverse(Acc);
                false -> xar_rc_py_def_names(Py, Q, N, al_cons(al_sub(Py, al_wrap((P + 5)), Q), Acc))
            end
    end.

%% Return true when all rendered Python `def` names in a list are pairwise distinct.
% -spec xar_rc_distinct_p(xar_strlist(), xar_strset()) -> boolean().
xar_rc_distinct_p(Names, Seen) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Names), Seen) of
            true -> nil;
            false -> xar_rc_distinct_p(al_cdr(Names), al_put(Seen, al_car(Names), true))
        end
    end.

%% Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
%% `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
% !caps: (!io !fs !exec !try)
xar_st_reader_parity(Td) ->
    E1 = xar_rc_check_all(xar_rc_snippets(), 0),
    Cp = xar_rc_corpus_path(),
    Src = case (Cp =:= nil orelse Cp =:= []) of
        true -> nil;
        false -> read_file(Cp)
    end,
    E2 = case (Src =:= nil orelse Src =:= []) of
        true -> nil;
        false -> xar_rc_check(Src)
    end,
    Pres = case (Src =:= nil orelse Src =:= []) of
        true -> [true];
        false -> xar_parse_lisp(Src)
    end,
    Forms = al_cdr(Pres),
    ClashSrc = "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n",
    Cres = xar_parse_lisp(ClashSrc),
    case (Cp =:= nil orelse Cp =:= []) of
        true -> print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
        false ->
            print(
                (case (E2 =:= nil orelse E2 =:= []) of
                    true -> "[PASS] ";
                    false -> "[FAIL] "
                end ++ "reader-corpus " ++ Cp ++ case (E2 =:= nil orelse E2 =:= []) of
                    true -> "";
                    false -> (": " ++ E2)
                end)
            )
    end,
    Ok1 = (E1 =:= nil orelse E1 =:= []),
    Ok2 = (E2 =:= nil orelse E2 =:= []),
    print(
        (case al_truthy(Ok1) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "reader-snippets" ++ case al_truthy(Ok1) of
            true -> "";
            false -> (": " ++ E1)
        end)
    ),
    Cpy = xar_st_m_r(al_cdr(Cres), "py", nil),
    Names = xar_rc_py_def_names(("\n" ++ Cpy), 0, al_len(Cpy), nil),
    Ok3 = case (al_len(Names) =:= 5) of true -> xar_rc_distinct_p(Names, #{}); false -> nil end,
    print(
        (case al_truthy(Ok3) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "mangled-names-distinct (|a b| a_b |a-b| |a;b|): " ++ format_sexp(Names))
    ),
    case (Src =:= nil orelse Src =:= []) of
        true -> case al_truthy(Ok1) of true -> Ok3; false -> nil end;
        false ->
            xar_st_m_render(
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust")),
                [begin
                    Cmp = xar_compact_src_rewrite(Src, Forms),
                    CmpAst = xar_parse_lisp(Cmp),
                    Ok4 = case al_truthy(al_car(CmpAst)) of true -> xar_rc_same(al_cdr(CmpAst), Forms); false -> nil end,
                    Pyp = xar_path_join(Td, "rc.py"),
                    Jsp = xar_path_join(Td, "rc.js"),
                    write_file(Pyp, py),
                    write_file(Jsp, js),
                    {values, PyOk, PyErr} = xar_validate_py(Pyp),
                    {values, JsOk, JsErr} = xar_validate_js(Jsp),
                    All = case al_truthy(Ok1) of
                        true ->
                            case al_truthy(Ok2) of
                                true ->
                                    case al_truthy(Ok3) of
                                        true ->
                                            case al_truthy(Ok4) of
                                                true ->
                                                    case al_truthy(PyOk) of
                                                        true ->
                                                            case al_truthy(JsOk) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(py, "sym(\";\")", "sym(\"a b\")", "(x + 1000)")) of
                                                                        true ->
                                                                            case al_truthy(xar_str_contains_p(js, "(x + 1000n)")) of
                                                                                true ->
                                                                                    case al_truthy(xar_str_contains_p(rs, "(x + 1000)")) of
                                                                                        true ->
                                                                                            xar_str_contains_p(ts, "(x + 1000n)");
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
                    xar_safe_unlink(Pyp),
                    xar_safe_unlink(Jsp),
                    xar_st_report(
                        "reader-render-corpus",
                        All,
                        case al_truthy(All) of
                            true -> "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept";
                            false -> ("compact=" ++ xar_st_m_tf(Ok4) ++ " py_err=" ++ PyErr ++ " js_err=" ++ JsErr ++ "\n" ++ py)
                        end
                    )
                end]
            )
    end.

%% Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
%% Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
% !caps: !io
% -spec xar_st_render_py(string()) -> any().
xar_st_render_py(Src) ->
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> al_cons(nil, al_cdr(Pres));
        false -> xar_st_m_render(al_cdr(Pres), (py("py"))(js("js"), rs("rust")), [[true | [py, js, rs]]])
    end.

%% Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
%% compare stdout against expected output.
% !caps: (!io !fs !exec)
xar_st_run_py(Td, Label, Py, Tail, Want) ->
    Pyb = xar_which_cached("python3", Td),
    case (Pyb =:= "") of
        true ->
            xar_skip("python3", Label, (Td ++ "/x")),
            true;
        false ->
            R = sys_exec([Pyb, "-"], (Py ++ "\n" ++ Tail ++ "\n")),
            ((al_car(R) =:= 0) andalso (xar_trim(al_car(al_cdr(R))) =:= Want))
    end.

%% Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
%% literals, and non-UTF-8 byte escaping across Py/JS/Rust.
% !caps: (!io !fs !exec)
xar_st_fix3(Td) ->
    R1 = xar_st_render_py(("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n" ++ "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n")),
    R2 = xar_st_render_py(("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n" ++ "(def q () 'a)\n" ++ "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n")),
    R3 = xar_st_render_py("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n"),
    R4 = xar_st_render_py(("(def main () (len \"a" ++ bytes_byte(255) ++ "b" ++ bytes_byte(128) ++ "\"))\n(def u () \"caf" ++ bytes_byte(195) ++ bytes_byte(169) ++ "\")\n")),
    Ok1 = case al_truthy(al_car(R1)) of
        true ->
            case (not al_truthy(xar_str_contains_p(al_car(al_cdr(R1)), "a.b"))) of
                true ->
                    case (not al_truthy(xar_str_contains_p(al_car(al_cdr(R1)), "c.d"))) of
                        true ->
                            case (not al_truthy(xar_str_contains_p(al_nth(2, R1), "a.b"))) of
                                true ->
                                    case (not al_truthy(xar_str_contains_p(al_nth(3, R1), "a::b"))) of
                                        true ->
                                            xar_st_run_py(
                                                Td,
                                                "slash-binders python execution",
                                                al_car(al_cdr(R1)),
                                                "print(main())",
                                                "[6, 3, 100]"
                                            );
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
    Ok2 = case al_truthy(al_car(R2)) of
        true ->
            case al_truthy(xar_str_contains_p(al_car(al_cdr(R2)), "sym_2(1)")) of
                true ->
                    case (not al_truthy(xar_str_contains_p(al_car(al_cdr(R2)), "string_to_symbol"))) of
                        true ->
                            case al_truthy(xar_str_contains_p(al_car(al_cdr(R2)), "return sym(\"a\")")) of
                                true ->
                                    case al_truthy(xar_str_contains_p(al_nth(2, R2), "len_2(2n)")) of
                                        true ->
                                            case al_truthy(xar_str_contains_p(al_nth(3, R2), "len_2(2)")) of
                                                true ->
                                                    case (not al_truthy(xar_str_contains_p(al_car(al_cdr(R2)), "al_len"))) of
                                                        true ->
                                                            xar_st_run_py(
                                                                Td,
                                                                "shadowed-builtins python execution",
                                                                al_car(al_cdr(R2)),
                                                                "sym = lambda s: s\nprint(main())",
                                                                "73"
                                                            );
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
    Ok3 = case al_truthy(al_car(R3)) of
        true ->
            case al_truthy(xar_str_contains_p(al_car(al_cdr(R3)), "float('inf')")) of
                true ->
                    case al_truthy(xar_str_contains_p(al_nth(2, R3), "Infinity")) of
                        true ->
                            case al_truthy(xar_str_contains_p(al_nth(3, R3), "f64::INFINITY")) of
                                true ->
                                    case al_truthy(xar_str_contains_p(al_nth(3, R3), "f64::NEG_INFINITY")) of
                                        true ->
                                            case (not al_truthy(xar_str_contains_p(al_car(al_cdr(R3)), "case inf:"))) of
                                                true ->
                                                    case (not al_truthy(xar_str_contains_p(al_nth(3, R3), "inf =>"))) of
                                                        true ->
                                                            xar_st_run_py(
                                                                Td,
                                                                "inf-literals python execution",
                                                                al_car(al_cdr(R3)),
                                                                "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])",
                                                                "[inf, -inf, [inf, 2.5]] [1, -1, 0]"
                                                            );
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
    Ok4 = case al_truthy(al_car(R4)) of
        true ->
            case al_truthy(xar_str_contains_p(al_car(al_cdr(R4)), "\\udcff")) of
                true ->
                    case al_truthy(xar_str_contains_p(al_car(al_cdr(R4)), "\\udc80")) of
                        true ->
                            case al_truthy(xar_str_contains_p(al_car(al_cdr(R4)), ("caf" ++ bytes_byte(195) ++ bytes_byte(169)))) of
                                true ->
                                    case al_truthy(xar_str_contains_p(al_nth(2, R4), "\\udcff")) of
                                        true ->
                                            case al_truthy(xar_str_contains_p(al_nth(3, R4), "\\u{FFFD}")) of
                                                true ->
                                                    xar_st_run_py(Td, "non-utf8-bytes python execution", al_car(al_cdr(R4)), "print(main())", "4");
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
    Ok = case al_truthy(Ok1) of
        true ->
            case al_truthy(Ok2) of
                true ->
                    case al_truthy(Ok3) of true -> Ok4; false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_report(
        "fix3-slash-shadow-inf-bytes",
        Ok,
        case al_truthy(Ok) of
            true -> "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes";
            false -> ("slash=" ++ xar_st_m_tf(Ok1) ++ xar_st_m_flags([("shadow")(Ok2), ("inf")(Ok3), ("bytes")(Ok4)]))
        end
    ).

%% Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
%% The rendered code is executed under python3 / node and compared with what Alien itself returns.
% !caps: (!io !fs !exec)
xar_st_sym_case(Td) ->
    Src = ("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n" ++ "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n" ++ "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n" ++ "(def cs (x) (case x (a 1) (b 2) (else 3)))\n" ++ "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n" ++ "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n" ++ "(def ints () (list (int \"" ++ bytes_byte(11) ++ "12\") (int \"" ++ bytes_byte(12) ++ "12\") (int \"" ++ bytes_byte(0) ++ "12\") " ++ "(int \"12" ++ bytes_byte(0) ++ "5\") (int \" " ++ bytes_byte(11) ++ "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n"),
    Want = "all,all,all,one,dflt,2,3,1,2,4,3,1,1",
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("symbol-case-keys", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render(
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust")),
                [begin
                    Pyb = xar_which_cached("python3", Td),
                    Nodeb = xar_which_cached("node", Td),
                    Pr = case (Pyb =:= "") of
                        true ->
                            xar_skip("python3", "symbol-case-keys python execution", (Td ++ "/x")),
                            [0, Want, ""];
                        false -> sys_exec([Pyb, "-"], (py ++ "\nprint(\",\".join(map(str, main())))\n"))
                    end,
                    Jr = case (Nodeb =:= "") of
                        true ->
                            xar_skip("node", "symbol-case-keys javascript execution", (Td ++ "/x")),
                            [0, (Want ++ " 0,0,0,12,0,-7,5,0"), ""];
                        false ->
                            sys_exec(
                                [Nodeb, "-"],
                                (js ++ "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n")
                            )
                    end,
                    Ok = case (al_car(Pr) =:= 0) of
                        true ->
                            case (xar_trim(al_car(al_cdr(Pr))) =:= Want) of
                                true ->
                                    case (al_car(Jr) =:= 0) of
                                        true ->
                                            case (xar_trim(al_car(al_cdr(Jr))) =:= (Want ++ " 0,0,0,12,0,-7,5,0")) of
                                                true ->
                                                    case al_truthy(xar_has_all(ts, "const sym = (s: string): symbol => Symbol.for(s)", "case sym(\"a\"):")) of
                                                        true ->
                                                            xar_st_m_chk(rs, [a__has("== sym(\"a\")"), a__no("const sym")]);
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
                    xar_st_report(
                        "symbol-case-keys",
                        Ok,
                        case al_truthy(Ok) of
                            true -> "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)";
                            false -> ("py=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)))
                        end
                    )
                end]
            )
    end.

%% Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust.
% !caps: (!io !fs !exec)
xar_st_docblocks(Td) ->
    Src = (";;; FILE-HEADER-MUST-NOT-ATTACH\n" ++ ";;; Second file header line\n" ++ "\n" ++ ";;; ========\n" ++ ";; --------\n" ++ ";; Core math module.\r\n" ++ "(module doc.math\n" ++ "  (export Box make-box Val ok-p add-safe)\n" ++ "  ;; Tagged value ADT.\n" ++ "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n" ++ "  (struct Box (x i64))\n" ++ "\n" ++ "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n" ++ "  ;;\n" ++ "  ;;   - preserves extra leading space\n" ++ "  (def add-safe ((x i64) (y i64)) -> i64\n" ++ "    (+ x y)))\n" ++ "\n" ++ "(import doc.math :as dm)\n" ++ "\n" ++ ";; Private helper after elided inline import.\n" ++ "(def- helper-double ((n i64)) -> i64\n" ++ "  (dm/add-safe n n))\n" ++ "\n" ++ ";;; ========\n" ++ ";;; SECTION-BANNER-MUST-NOT-ATTACH\n" ++ ";;; ========\n" ++ "(def no-doc-after-divider ((n i64)) -> i64 n)\n" ++ "\n" ++ ";; Pipe-escaped function docblock.\n" ++ "(def |pipe-fn| ((x i64)) -> i64 x)\n" ++ "\n" ++ ";; Macro docblock.\n" ++ "(defmacro id-mac (x) x)\n"),
    xar_with_parsed(
        "docblocks",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (py_out("py"))(js_out("js"), ts_out("ts"), rs_out("rust"), go_out("go"), erl_out("erl"), py_ann("py", true), js_ann("js", true), rs_ann("rust", true)),
            [xar_with_py_js_check(
                Td,
                "doc",
                'py-out',
                'js-out',
                'py-ok',
                'py-err',
                'js-ok',
                'js-err',
                xar_with_py_js_check(
                    Td,
                    "docann",
                    'py-ann',
                    'js-ann',
                    'pya-ok',
                    'pya-err',
                    'jsa-ok',
                    'jsa-err',
                    begin
                        PyChk = case al_truthy(xar_has_all(
                            'py-out',
                            "# Core math module.\n# module doc.math",
                            "# Tagged value ADT.\n",
                            "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n",
                            "# Private helper after elided inline import.\n# local\ndef helper_double",
                            "# Pipe-escaped function docblock.\n",
                            "# Macro docblock.\n"
                        )) of
                            true ->
                                case al_truthy(xar_has_all('py-ann', "# Alien: ", "# Private helper after elided inline import.")) of
                                    true ->
                                        xar_st_m_has_none(
                                            'py-out',
                                            ["FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========", "--------", "\r"]
                                        );
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        JsChk = case al_truthy(xar_has_all(
                            'js-out',
                            "/** Core math module. */\n// module doc.math",
                            "/** Tagged value ADT. */\n",
                            "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n",
                            "/** Private helper after elided inline import. */\n// local\n",
                            "/** Macro docblock. */\n"
                        )) of
                            true ->
                                case al_truthy(xar_has_all('js-ann', "// Alien: ", "/** Private helper after elided inline import. */")) of
                                    true ->
                                        xar_st_m_has_none(
                                            'js-out',
                                            ["*/ alert(1)", "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========"]
                                        );
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        TsChk = xar_st_m_chk(
                            'ts-out',
                            [a__has(
                                "/** Core math module. */\nexport namespace doc.math",
                                "  /** Tagged value ADT. */\n",
                                "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n",
                                "/** Private helper after elided inline import. */\n"
                            ), a__no(
                                "*/ alert(1)",
                                "FILE-HEADER-MUST-NOT-ATTACH",
                                "SECTION-BANNER-MUST-NOT-ATTACH",
                                "TRAILING-MUST-NOT-ATTACH"
                            )]
                        ),
                        RsChk = case al_truthy(xar_has_all(
                            'rs-out',
                            "/// Core math module.\npub mod doc {",
                            "        /// Tagged value ADT.\n",
                            "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe",
                            "/// Private helper after elided inline import.\n// local\nfn helper_double",
                            "/// Macro docblock.\n"
                        )) of
                            true ->
                                case al_truthy(xar_has_all('rs-ann', "// Alien: ", "/// Private helper after elided inline import.")) of
                                    true ->
                                        xar_st_m_has_none(
                                            'rs-out',
                                            ["FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========"]
                                        );
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        GoChk = xar_st_m_chk(
                            'go-out',
                            [a__has(
                                "// Core math module.\n// module doc.math",
                                "// Pipe-escaped function docblock.\nfunc pipeFn",
                                "// Private helper after elided inline import.\n// local\nfunc helperDouble"
                            ), a__no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH")]
                        ),
                        ErlChk = xar_st_m_chk(
                            'erl-out',
                            [a__has(
                                "%% Core math module.\n% module doc.math",
                                "%% Pipe-escaped function docblock.\n% -spec pipe_fn(",
                                "%% Private helper after elided inline import.\n% local\n"
                            ), a__no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH")]
                        ),
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy('pya-ok') of
                                            true ->
                                                case al_truthy('jsa-ok') of
                                                    true ->
                                                        case al_truthy(PyChk) of
                                                            true ->
                                                                case al_truthy(JsChk) of
                                                                    true ->
                                                                        case al_truthy(TsChk) of
                                                                            true ->
                                                                                case al_truthy(RsChk) of
                                                                                    true ->
                                                                                        case al_truthy(GoChk) of true -> ErlChk; false -> nil end;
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
                        xar_st_report(
                            "docblocks",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err'), ("pya_ok")('pya-ok', 'pya-err'), ("jsa_ok")('jsa-ok', 'jsa-err')]) ++ xar_st_m_flags([("py_chk")(PyChk), ("js_chk")(JsChk), ("ts_chk")(TsChk), ("rs_chk")(RsChk), ("go_chk")(GoChk), ("erl_chk")(ErlChk)]) ++ " py_err=" ++ 'py-err' ++ " js_err=" ++ 'js-err')
                            end
                        )
                    end
                )
            )]
        )
    ).

%% Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it.
% !caps: (!io !fs !exec)
xar_st_go_check_one(Td, Stem, SrcGo) ->
    xar_st_m_with_val(Td, (ok(err, (Stem ++ ".go"), SrcGo, "go"))(), [{values, ok, err}]).

%% Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`.
% !caps: (!io !fs !exec)
xar_st_go(Td) ->
    NormOk = ((xar_norm_lang("go") =:= "go") andalso
        (xar_norm_lang("golang") =:= "go") andalso
        (xar_norm_lang("GoLang") =:= "go")),
    RichSrc = (";;; ============================================================================\n" ++ ";;; Section 1: Should NOT attach as docblock\n" ++ ";;; ============================================================================\n" ++ "(def no-banner-doc ((x i64)) -> i64 x)\n\n" ++ ";; Detached comment before blank line.\n\n" ++ "(def detached-doc ((x i64)) -> i64 x)\n\n" ++ ";; Core ADT module.\n" ++ "(module adt.core\n" ++ "  ;; Generic option sum type.\n" ++ "  (data (Option a) (None) (Some (val a)))\n" ++ "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n" ++ "  ;; Boxed value struct.\n" ++ "  (struct (Box a) (val a))\n" ++ "  ;; Unwraps positive option values.\n" ++ "  ;; Falls back when None or non-positive.\n" ++ "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" ++ "    (decreases fb)\n" ++ "    (match opt\n" ++ "      (None fb)\n" ++ "      ((Some v) :when (> v 0) v)\n" ++ "      ((Some _) fb)))\n" ++ "  ;; Pure macro inside module.\n" ++ "  (defmacro when-ok (c &rest body)\n" ++ "    `(if ,c (progn ,@body) nil)))\n\n" ++ "(import adt.core :as adt)\n\n" ++ ";; Injective mangling + Go keywords + literals + actors.\n" ++ "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n" ++ "  (+ type func range select))\n" ++ "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n" ++ "  (let* ((big 1000000000000000000000000000000)\n" ++ "         (inf 1e999)\n" ++ "         (ninf -1e999)\n" ++ "         (nan (f64/ (f64 0) (f64 0)))\n" ++ "         (raw \"a\\nb\\t\\\"" ++ bytes_byte(255) ++ bytes_byte(128) ++ "caf" ++ bytes_byte(195) ++ bytes_byte(169) ++ "\")\n" ++ "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n" ++ "         (res (adt/unwrap-pos opt 0))\n" ++ "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n" ++ "         (rm (recv-match\n" ++ "               ((or 'ping 'pong) 1)\n" ++ "               ((:after 100) 0))))\n" ++ "    (with-arena\n" ++ "      (catch-return\n" ++ "        (if (> res 0)\n" ++ "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n" ++ "          (foo-bar 1 2 3 4))))))\n" ++ "(def punct-arg (|-|) (+ |-| 1))\n"),
    Pres1 = xar_parse_lisp(xar_st_synthetic_src()),
    Pres2 = xar_parse_lisp(RichSrc),
    case (al_null(al_car(Pres1)) orelse al_null(al_car(Pres2))) of
        true -> xar_st_report("go-renderer", nil, "failed to parse go self-test sources");
        false ->
            GoSyn = xar_st_m_r(al_cdr(Pres1), "go", true),
            xar_st_m_render_src(
                RichSrc,
                al_cdr(Pres2),
                (go_rich("go"))(go_rich_ann("go", true)),
                [begin
                    {values, Ok1, Err1} = xar_st_go_check_one(Td, "go_syn", GoSyn),
                    {values, Ok2, Err2} = xar_st_go_check_one(Td, "go_rich", 'go-rich'),
                    {values, Ok3, Err3} = xar_st_go_check_one(Td, "go_rich_ann", 'go-rich-ann'),
                    SynChk = xar_has_all(
                        GoSyn,
                        "// [Alien pure view (go)",
                        "package alien",
                        "// Alien: ",
                        "type Pt struct",
                        "func makePt(",
                        "switch ",
                        "alSym(",
                        "alWrap("
                    ),
                    RichChk = xar_st_m_chk(
                        'go-rich',
                        [a__has(
                            "type AdtCore__Option[A any] interface",
                            "type AdtCore__None[A any] struct{}",
                            "type AdtCore__Some[A any] struct",
                            "type AdtCore__Result[Ok any, Err any] interface",
                            "\tVal Ok\n",
                            "\tMsg Err\n",
                            "type AdtCore__Box[A any] struct",
                            "func adt_core__whenOk(c any, body ...any)",
                            "func fooBar(",
                            "func foo_bar(",
                            "type_ int64",
                            "func_ int64",
                            "range_ int64",
                            "select_ int64",
                            "alBigInt(\"1000000000000000000000000000000\")",
                            "alInf(1)",
                            "alInf(-1)",
                            "\\xff\\x80",
                            "alAssert(",
                            "// decreases: ",
                            "// !caps: !actors",
                            "alFuture(",
                            "alRecvTimeout(",
                            "alCatchReturn(",
                            "alQuasiquote(",
                            "_, ok := __xar_m.(AdtCore__None[int64])",
                            "_, ok := __xar_m.(AdtCore__Some[int64])",
                            "if r := recover(); r != nil"
                        ), a__no("alIsStruct", "func punctArg(_ ", "import \"")]
                    ),
                    DocChk = case al_truthy(xar_st_m_chk(
                        'go-rich',
                        [a__has(
                            "// Core ADT module.\n// module adt.core\n",
                            "// Generic option sum type.\ntype AdtCore__Option",
                            "// Boxed value struct.\ntype AdtCore__Box",
                            "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos",
                            "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk",
                            "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"
                        ), a__no("Should NOT attach", "Detached comment")]
                    )) of
                        true ->
                            xar_has_all(
                                'go-rich-ann',
                                "// Alien: ",
                                "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"
                            );
                        false -> nil
                    end,
                    Ok = case al_truthy(NormOk) of
                        true ->
                            case al_truthy(Ok1) of
                                true ->
                                    case al_truthy(Ok2) of
                                        true ->
                                            case al_truthy(Ok3) of
                                                true ->
                                                    case al_truthy(SynChk) of
                                                        true ->
                                                            case al_truthy(RichChk) of true -> DocChk; false -> nil end;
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
                    xar_st_report(
                        "go-renderer",
                        Ok,
                        case al_truthy(Ok) of
                            true -> ("gofmt=" ++ xar_okstr(Ok1, Err1) ++ "/" ++ xar_okstr(Ok2, Err2) ++ "/" ++ xar_okstr(Ok3, Err3) ++ ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok");
                            false -> ("norm=" ++ xar_st_m_tf(NormOk) ++ " ok1=" ++ xar_okstr(Ok1, Err1) ++ " ok2=" ++ xar_okstr(Ok2, Err2) ++ " ok3=" ++ xar_okstr(Ok3, Err3) ++ xar_st_m_flags([("syn")(SynChk), ("rich")(RichChk), ("doc")(DocChk)]) ++ " e1=" ++ Err1 ++ " e2=" ++ Err2 ++ " e3=" ++ Err3)
                        end
                    )
                end]
            )
    end.

%% Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`.
% !caps: (!io !fs !exec)
xar_st_erl(Td) ->
    Src = (";;; ============================================================================\n" ++ ";;; Section 1: Erlang self-test\n" ++ ";;; ============================================================================\n" ++ "\n" ++ ";; Detached comment followed by blank line must NOT attach.\n" ++ "\n" ++ ";; Option ADT for testing tagged tuples.\n" ++ "(data (Option a) (None) (Some (val a)))\n" ++ ";; Point record.\n" ++ "(defstruct pt x y)\n" ++ ";; Helper with shadowed let* bindings.\n" ++ "(def- helper-inc ((x i64))\n" ++ "  (let* ((x (fx+ x 1))\n" ++ "         (y (fx* x 2))\n" ++ "         (x (fx+ y 3)))\n" ++ "    x))\n" ++ ";; Actor demo with spawn, send, recv-match, and timeout.\n" ++ "(def actor-demo ((opt (Option i64))) !actors\n" ++ "  (let* ((me (self))\n" ++ "         (_p (spawn helper-inc (list 5)))\n" ++ "         (_s (send me (Some 42)))\n" ++ "         (v (match opt\n" ++ "              (None 0)\n" ++ "              ((Some n) :when (> n 0) n)\n" ++ "              ((Some _) 0)))\n" ++ "         (r (recv-match\n" ++ "              ((Some m) :when (> m 0) m)\n" ++ "              ((:after 100) nil))))\n" ++ "    (if (and r (> v 0))\n" ++ "      (+ r v 1000000000000000000000000000000)\n" ++ "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n" ++ "(def foo-bar (x) x)\n" ++ "(def foo_bar (x) (+ x 1))\n" ++ "(def case (after) (if after 1 2))\n" ++ "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n" ++ "(def under-arg (__) (+ __ 1))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("erlang-renderer", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            {values, Out, Df, St, Ef, _Lines} = xar_render_program_src(Src, Forms, "erl", nil),
            OutAnn = xar_st_m_rs(Src, Forms, "erl", true),
            OutNodoc = xar_st_m_r(Forms, "erl", nil),
            Ep = xar_path_join(Td, "alien_mod.erl"),
            write_file(Ep, Out),
            {values, ErlcOk, ErlcErr} = xar_validate_erl(Ep, Td),
            xar_safe_unlink(Ep),
            xar_safe_unlink(xar_path_join(Td, "alien_mod.beam")),
            OkHdr = xar_has_all(
                Out,
                "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]",
                "-module(alien_mod).",
                "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1])."
            ),
            OkNoPriv = (not al_truthy(xar_str_contains_p(Out, "helper_inc/1"))),
            OkStructs = xar_has_all(
                Out,
                "-record(pt, {x, y}).",
                "%% -type option(A) :: {none} | {some, A}.",
                "make_pt(X, Y) -> #pt{x = X, y = Y}."
            ),
            OkShadow = xar_has_all(Out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))"),
            OkActors = xar_has_all(
                Out,
                "self()",
                "spawn(fun() -> helper_inc(5) end)",
                "(Me ! {some, 42})",
                "receive",
                "{some, M} when (M > 0) -> M",
                "after 100 ->"
            ),
            OkExprs = xar_st_m_chk(
                Out,
                [a__has(
                    "case ",
                    "true -> ",
                    "false -> ",
                    "1000000000000000000000000000000",
                    "al_vec([1, 2])",
                    "#{k => 1}",
                    "al_wrap(",
                    "al_truthy(",
                    "case_(After) ->",
                    "when ((X =/= nil) andalso (X =/= false)) -> 1",
                    "when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2",
                    "under_arg(_V) ->"
                ), a__no("when al_truthy(", "when (al_truthy(", "under_arg(_)")]
            ),
            OkNoUnusedHelpers = (not al_truthy(xar_str_contains_p(Out, "al_div("))),
            OkDocs = case al_truthy(xar_st_m_chk(
                Out,
                [a__has(
                    "%% Option ADT for testing tagged tuples.\n%% -type option(A)",
                    "%% Point record.\n-record(pt, {x, y}).",
                    "%% Helper with shadowed let* bindings.\n% local\n",
                    "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors"
                ), a__no("Detached comment", "Section 1: Erlang self-test")]
            )) of
                true ->
                    case al_truthy(xar_has_all(OutAnn, "% Alien: (def actor-demo", "%% Actor demo with spawn")) of
                        true ->
                            xar_st_m_chk(OutNodoc, [a__has("-module(alien_mod)."), a__no("%% Actor demo with spawn")]);
                        false -> nil
                    end;
                false -> nil
            end,
            OkCounts = ((Df =:= 7) andalso (St =:= 2) andalso (Ef =:= 1)),
            Ok = case al_truthy(ErlcOk) of
                true ->
                    case al_truthy(OkHdr) of
                        true ->
                            case al_truthy(OkNoPriv) of
                                true ->
                                    case al_truthy(OkStructs) of
                                        true ->
                                            case al_truthy(OkShadow) of
                                                true ->
                                                    case al_truthy(OkActors) of
                                                        true ->
                                                            case al_truthy(OkExprs) of
                                                                true ->
                                                                    case al_truthy(OkNoUnusedHelpers) of
                                                                        true ->
                                                                            case al_truthy(OkDocs) of true -> OkCounts; false -> nil end;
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
            xar_st_report(
                "erlang-renderer",
                Ok,
                case al_truthy(Ok) of
                    true -> ("erlc=" ++ xar_okstr(ErlcOk, ErlcErr) ++ " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok");
                    false -> ("erlc=" ++ xar_okstr(ErlcOk, ErlcErr) ++ " err=" ++ xar_trim(ErlcErr) ++ " hdr=" ++ al_str(OkHdr) ++ " nopriv=" ++ al_str(OkNoPriv) ++ " structs=" ++ al_str(OkStructs) ++ " shadow=" ++ al_str(OkShadow) ++ " actors=" ++ al_str(OkActors) ++ " exprs=" ++ al_str(OkExprs) ++ " unused=" ++ al_str(OkNoUnusedHelpers) ++ " docs=" ++ al_str(OkDocs) ++ " counts=" ++ al_str(OkCounts))
                end
            )
    end.

%% Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed.
% -spec xar_st_compact_shadow_kept_p(string()) -> boolean().
xar_st_compact_shadow_kept_p(Src) ->
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> nil;
        false ->
            Forms = al_cdr(Pres),
            {values, Cmp, _A, _B, _C, _D} = xar_render_compact(Forms, "", nil),
            Cs = xar_st_m_rcmp_src(Src, Forms, nil),
            case al_truthy(xar_str_contains_p(Cmp, "(map-get-or m")) of
                true ->
                    xar_str_contains_p(Cs, "(map-get-or m");
                false -> nil
            end
    end.

%% Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
%% container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
%% and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
% !caps: (!io !fs !exec)
xar_st_containers_and_helpers(Td) ->
    Src = ("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n" ++ "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n" ++ "  (let* (((u (!vec i64)) v)\n" ++ "         (a (map-get-or m \"a\" 99))\n" ++ "         (b (get-or m \"nilk\" 99))\n" ++ "         (c (map-get-or m \"missing\" 7))\n" ++ "         (d (vec-get-or u -1 -1))\n" ++ "         (e (vec-get-or u 9 -5))\n" ++ "         (f (pvec-get-or p 0 -2))\n" ++ "         (g (pvec-get-or p -9 -3))\n" ++ "         (h (list-head-or xs 11))\n" ++ "         (k (list-head-or nil 13)))\n" ++ "    (list a b c d e f g h k)))\n" ++ "(def parse-demo ((s str)) (try-parse-lisp s))\n" ++ "(def run-demo ()\n" ++ "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("containers-and-helpers", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render(
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out("go"), erl_out("erl")),
                [begin
                    {values, Cmp, _A7, _B7, _C7, _D7} = xar_render_compact(Forms, "", nil),
                    xar_st_m_with_val(
                        Td,
                        (go_fmt_ok('go-fmt-err', "ct_helpers.go", 'go-out', "go"))(erlc_ok('erlc-err', "alien_mod.erl", 'erl-out', "erl")),
                        [begin
                            Pyb = xar_which_cached("python3", Td),
                            Nodeb = xar_which_cached("node", Td),
                            PyWant = "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok",
                            JsWant = "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok",
                            PyDrv = (py ++ "\ndef _chk(fn):\n" ++ "    try:\n" ++ "        fn()\n" ++ "        return 'bad'\n" ++ "    except TypeError:\n" ++ "        return 'ok'\n" ++ "print(\",\".join(map(str, run_demo()))" ++ " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))" ++ " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))" ++ " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))" ++ " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))" ++ " + '|' + _chk(lambda: al_list_head_or('abc', -1))" ++ " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n"),
                            JsDrv = (js ++ "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n" ++ "console.log(runDemo().map(String).join(',')" ++ " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))" ++ " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))" ++ " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))" ++ " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))" ++ " + '|' + _chk(() => al_list_head_or('abc', -1n))" ++ " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n"),
                            Pr = case (Pyb =:= "") of
                                true ->
                                    xar_skip("python3", "containers-and-helpers python", (Td ++ "/x")),
                                    [0, PyWant, ""];
                                false -> sys_exec([Pyb, "-"], PyDrv)
                            end,
                            Jr = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "containers-and-helpers node", (Td ++ "/x")),
                                    [0, JsWant, ""];
                                false -> sys_exec([Nodeb, "-"], JsDrv)
                            end,
                            PyOk = case (al_car(Pr) =:= 0) of
                                true ->
                                    case (xar_trim(al_car(al_cdr(Pr))) =:= PyWant) of
                                        true ->
                                            xar_has_all(
                                                py,
                                                "pv: list[int]",
                                                "uv: list[str]",
                                                "um: dict[str, int]",
                                                "pr: tuple[str, int]",
                                                "u: list[int] = v  # !unique",
                                                "try_parse_lisp(s)"
                                            );
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            JsOk = case (al_car(Jr) =:= 0) of
                                true ->
                                    case (xar_trim(al_car(al_cdr(Jr))) =:= JsWant) of
                                        true ->
                                            xar_str_contains_p(js, "tryParseLisp(s)");
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            TsOk = xar_has_all(
                                ts,
                                "pv: readonly bigint[]",
                                "uv: readonly string[]",
                                "um: ReadonlyMap<string, bigint>",
                                "pr: [string, bigint]",
                                "nested: readonly (readonly bigint[])[]",
                                "const u: readonly bigint[] = v; // !unique",
                                "al_map_get_or",
                                "al_vec_get_or",
                                "al_list_head_or"
                            ),
                            RsOk = xar_has_all(
                                rs,
                                "pv: Vec<i64>",
                                "uv: Vec<String>",
                                "um: HashMap<String, i64>",
                                "pr: (String, i64)",
                                "let u: Vec<i64> = v; // !unique",
                                "try_parse_lisp(s)"
                            ),
                            GoOk = case al_truthy('go-fmt-ok') of
                                true ->
                                    xar_has_all(
                                        'go-out',
                                        "Pv []int64",
                                        "Uv []string",
                                        "Um map[string]int64",
                                        "Nested [][]int64",
                                        "alMapGetOr(",
                                        "alVecGetOr(",
                                        "alListHeadOr(",
                                        "tryParseLisp(s)"
                                    );
                                false -> nil
                            end,
                            ErlOk = case al_truthy('erlc-ok') of
                                true ->
                                    xar_has_all(
                                        'erl-out',
                                        "list(integer())",
                                        "#{string() => integer()}",
                                        "al_map_get_or(",
                                        "al_vec_get_or(",
                                        "al_list_head_or(",
                                        "al_try_parse_lisp(S)"
                                    );
                                false -> nil
                            end,
                            CmpRe = xar_parse_lisp(Cmp),
                            ShOk = case al_truthy(xar_st_compact_shadow_kept_p("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n")) of
                                true ->
                                    case al_truthy(xar_st_compact_shadow_kept_p("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n")) of
                                        true ->
                                            case al_truthy(xar_st_compact_shadow_kept_p("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n")) of
                                                true ->
                                                    xar_st_compact_shadow_kept_p("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            CmpOk = case (not al_null(al_car(CmpRe))) of
                                true ->
                                    case al_truthy(xar_has_all(
                                        Cmp,
                                        "(pvec i64)",
                                        "(!vec i64)",
                                        "(!map str i64)",
                                        "(get-or m",
                                        "(vec-get-or u",
                                        "(pvec-get-or p",
                                        "(list-head-or xs",
                                        "(try-parse-lisp s)"
                                    )) of
                                        true ->
                                            ShOk;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            Ok = case al_truthy(PyOk) of
                                true ->
                                    case al_truthy(JsOk) of
                                        true ->
                                            case al_truthy(TsOk) of
                                                true ->
                                                    case al_truthy(RsOk) of
                                                        true ->
                                                            case al_truthy(GoOk) of
                                                                true ->
                                                                    case al_truthy(ErlOk) of true -> CmpOk; false -> nil end;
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
                            xar_st_report(
                                "containers-and-helpers",
                                Ok,
                                case al_truthy(Ok) of
                                    true -> "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok";
                                    false -> ("py=" ++ al_str(PyOk) ++ ":" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js=" ++ al_str(JsOk) ++ ":" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)) ++ " ts=" ++ al_str(TsOk) ++ " rs=" ++ al_str(RsOk) ++ " go=" ++ al_str(GoOk) ++ ":" ++ 'go-fmt-err' ++ " erl=" ++ al_str(ErlOk) ++ ":" ++ 'erlc-err' ++ " cmp=" ++ al_str(CmpOk) ++ " sh=" ++ al_str(ShOk))
                                end
                            )
                        end]
                    )
                end]
            )
    end.

%% R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback.
% !caps: (!io !fs !exec)
xar_st_r4_10_match(Td) ->
    Src = ("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n" ++ "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n" ++ "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n" ++ "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n" ++ "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n" ++ "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("r4-10-match-or-cons-rust", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render(
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust")),
                [xar_with_py_js_check(
                    Td,
                    "r410",
                    py,
                    js,
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        Pyb = xar_which_cached("python3", Td),
                        Nodeb = xar_which_cached("node", Td),
                        PyWant = "7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope",
                        Pr = case (Pyb =:= "") of
                            true ->
                                xar_skip("python3", "r4-10 python execution", (Td ++ "/x")),
                                [0, PyWant, ""];
                            false ->
                                sys_exec(
                                    [Pyb, "-"],
                                    (py ++ "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), " ++ "fexpr(A(10, 3)), fexpr(B(3, 10)), " ++ "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n")
                                )
                        end,
                        JsWant = "7,7,7,0,8,8",
                        Jr = case (Nodeb =:= "") of
                            true ->
                                xar_skip("node", "r4-10 node execution", (Td ++ "/x")),
                                [0, JsWant, ""];
                            false ->
                                sys_exec(
                                    [Nodeb, "-"],
                                    (js ++ "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), " ++ "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n")
                                )
                        end,
                        PyRun = ((al_car(Pr) =:= 0) andalso (xar_trim(al_car(al_cdr(Pr))) =:= PyWant)),
                        JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= JsWant)),
                        RsOk = xar_st_m_chk(
                            rs,
                            [a__has("E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()"), a__no("y_2", "x_2", "===", "null")]
                        ),
                        TsOk = xar_has_all(ts, "const x = __xar_m.x;", "const y = __xar_m.y;"),
                        PyTxt = xar_st_m_chk(py, [a__has("case A(x, y) | B(y, x):", "case [a, b, *rest]:"), a__no("*[")]),
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyRun) of
                                            true ->
                                                case al_truthy(JsRun) of
                                                    true ->
                                                        case al_truthy(RsOk) of
                                                            true ->
                                                                case al_truthy(TsOk) of true -> PyTxt; false -> nil end;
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
                        xar_st_report(
                            "r4-10-match-or-cons-rust",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ " py_run=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js_run=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)) ++ xar_st_m_flags([("rs")(RsOk), ("ts")(TsOk), ("py_txt")(PyTxt)]))
                            end
                        )
                    end
                )]
            )
    end.

%% Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output.
% !caps: !try
xar_st_render_raises_p(Forms, Lang) ->
    R = al_try(fun() -> Out = xar_st_m_r(Forms, Lang, nil),
    Out end),
    (not (al_at(R, 0) =:= ok)).

%% Tests whether rendering fails closed for every language in a list.
% !caps: !try
xar_st_render_raises_all_p(Forms, Langs) ->
    case (Langs =:= nil orelse Langs =:= []) of
        true -> true;
        false -> case al_truthy(xar_st_render_raises_p(Forms, al_car(Langs))) of
            true -> xar_st_render_raises_all_p(Forms, al_cdr(Langs));
            false -> nil
        end
    end.

%% Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
%% compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
% !caps: (!io !fs !exec !try)
xar_st_else_or_patterns(Td) ->
    Src = ("(data Wrapper (WrapElse (item any)))\n" ++ "(data Pair2 (P2 (a any) (b any)))\n" ++ "(def f ()\n" ++ "  (let ((else 1))\n" ++ "    (list (match (WrapElse 99) ((WrapElse else) else))\n" ++ "          (match (P2 3 4) ((P2 _ else) else))\n" ++ "          (match 7 (else else))\n" ++ "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n" ++ "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n" ++ "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n"),
    NogoSrc = ("(data Wrapper (WrapElse (item any)))\n" ++ "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n"),
    AsymSrc = "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n",
    Pres = xar_parse_lisp(Src),
    Gres = xar_parse_lisp(NogoSrc),
    Ares = xar_parse_lisp(AsymSrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(Gres)) orelse al_null(al_car(Ares))) of
        true -> xar_st_report("else-or-pattern-semantics", nil, "self-test source parse error");
        false ->
            Forms = al_cdr(Pres),
            Gforms = al_cdr(Gres),
            Aforms = al_cdr(Ares),
            xar_st_m_render(
                Forms,
                (py("py"))(js("js")),
                [xar_st_m_render(
                    Gforms,
                    (rs("rust"))(er("erl"), go("go")),
                    [xar_with_py_js_check(
                        Td,
                        "elsepat",
                        py,
                        js,
                        'py-ok',
                        'py-err',
                        'js-ok',
                        'js-err',
                        begin
                            Pyb = xar_which_cached("python3", Td),
                            Nodeb = xar_which_cached("node", Td),
                            PyWant = "[99, 4, 1, 5, 8] 0 3 0",
                            Pr = case (Pyb =:= "") of
                                true ->
                                    xar_skip("python3", "else-pattern python execution", (Td ++ "/x")),
                                    [0, PyWant, ""];
                                false -> sys_exec([Pyb, "-"], (py ++ "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n"))
                            end,
                            JsWant = "99,4,1,5,8 0 3 0",
                            Jr = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "else-pattern node execution", (Td ++ "/x")),
                                    [0, JsWant, ""];
                                false ->
                                    sys_exec(
                                        [Nodeb, "-"],
                                        (js ++ "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n")
                                    )
                            end,
                            PyRun = ((al_car(Pr) =:= 0) andalso (xar_trim(al_car(al_cdr(Pr))) =:= PyWant)),
                            JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= JsWant)),
                            RsOk = (not al_truthy(xar_str_contains_p(rs, "WrapElse(_)"))),
                            ErOk = (not al_truthy(xar_str_contains_p(er, "{wrapelse, _} -> Else"))),
                            GoOk = xar_has_all(go, "if __xar_v, ok := __xar_m.(", "else__2 := __xar_v.Item", "return else__2"),
                            RejAsym = xar_st_render_raises_all_p(Aforms, ["py", "js", "ts", "rust", "go", "erl"]),
                            RejGuard = xar_st_render_raises_all_p(Forms, ["rust", "erl"]),
                            Ok = case al_truthy('py-ok') of
                                true ->
                                    case al_truthy('js-ok') of
                                        true ->
                                            case al_truthy(PyRun) of
                                                true ->
                                                    case al_truthy(JsRun) of
                                                        true ->
                                                            case al_truthy(RsOk) of
                                                                true ->
                                                                    case al_truthy(ErOk) of
                                                                        true ->
                                                                            case al_truthy(GoOk) of
                                                                                true ->
                                                                                    case al_truthy(RejAsym) of true -> RejGuard; false -> nil end;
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
                            xar_st_report(
                                "else-or-pattern-semantics",
                                Ok,
                                case al_truthy(Ok) of
                                    true -> "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded rust/erl binding ors fail closed";
                                    false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ " py_run=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js_run=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)) ++ xar_st_m_flags([("rs")(RsOk), ("erl")(ErOk), ("go")(GoOk), ("rej_asym")(RejAsym), ("rej_guard")(RejGuard)]))
                                end
                            )
                        end
                    )]
                )]
            )
    end.

%% R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63.
% !caps: (!io !fs !exec)
xar_st_r4_11_sem(Td) ->
    Src = ("(def f ()\n" ++ "  (list (eq t 1) (equal 1 1.0)\n" ++ "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n" ++ "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n" ++ "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n" ++ "        (+ (+) 1) (* (*) 5)\n" ++ "        (not t) (not nil)\n" ++ "        (int \"12abc\") (int \"abc\") (int -3.7)\n" ++ "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n" ++ "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n" ++ "        (case (= 1 1) (1 10) (else 20))\n" ++ "        (case 1.0 (1 10) (else 30))))\n" ++ "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("r4-11-sem-parity", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render(
                Forms,
                (py("py"))(js("js"), ts("ts")),
                [xar_with_py_js_check(
                    Td,
                    "r411",
                    py,
                    js,
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        Pyb = xar_which_cached("python3", Td),
                        Nodeb = xar_which_cached("node", Td),
                        PyWant = "[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]",
                        Pr = case (Pyb =:= "") of
                            true ->
                                xar_skip("python3", "r4-11 python execution", (Td ++ "/x")),
                                [0, PyWant, ""];
                            false -> sys_exec([Pyb, "-"], (py ++ "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n"))
                        end,
                        JsWant = "null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9",
                        Jr = case (Nodeb =:= "") of
                            true ->
                                xar_skip("node", "r4-11 node execution", (Td ++ "/x")),
                                [0, JsWant, ""];
                            false ->
                                sys_exec(
                                    [Nodeb, "-"],
                                    (js ++ "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n")
                                )
                        end,
                        PyRun = ((al_car(Pr) =:= 0) andalso (xar_trim(al_car(al_cdr(Pr))) =:= PyWant)),
                        JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= JsWant)),
                        TsOk = xar_has_all(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n"),
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyRun) of
                                            true ->
                                                case al_truthy(JsRun) of true -> TsOk; false -> nil end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        xar_st_report(
                            "r4-11-sem-parity",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ " py=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)) ++ " ts=" ++ xar_st_m_tf(TsOk))
                            end
                        )
                    end
                )]
            )
    end.

%% Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
%% dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
% !caps: (!io !fs !exec)
xar_st_rev_parity(Td) ->
    Src = ("(data E (A (x any) (y any)) (B (y any) (x any)))\n" ++ "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n" ++ "(def mcons (xs)\n" ++ "  (match xs\n" ++ "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n" ++ "    ((cons a (cons b rest)) (list a b rest))\n" ++ "    (nil 'empty)\n" ++ "    (_ 'other)))\n" ++ "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n" ++ "(def mguard-shadow (e)\n" ++ "  (+ 10 (match e\n" ++ "          ((or (A not _) (B _ not)) :when (not 1) 5)\n" ++ "          (_ 0))))\n" ++ "(def sem-extra ()\n" ++ "  (list\n" ++ "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n" ++ "    (equal (map 1 10) (map t 10))\n" ++ "    (equal (map 1 10) (map 1.0 10))\n" ++ "    (equal (map 1 10) (map 1 10))\n" ++ "    (mguard-shadow (A (lambda (z) 0) 99))\n" ++ "    (mguard-shadow (B 99 (lambda (z) 0)))\n" ++ "    (mguard-shadow (A (lambda (z) nil) 99))\n" ++ "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n" ++ "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n" ++ "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("rev-h5-m1-m3-m4-l1-l2", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render(
                Forms,
                (py("py"))(js("js")),
                [xar_with_py_js_check(
                    Td,
                    "revp",
                    py,
                    js,
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        Pyb = xar_which_cached("python3", Td),
                        Nodeb = xar_which_cached("node", Td),
                        PyWant = "[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]",
                        Pr = case (Pyb =:= "") of
                            true ->
                                xar_skip("python3", "rev-parity python execution", (Td ++ "/x")),
                                [0, PyWant, ""];
                            false ->
                                sys_exec(
                                    [Pyb, "-"],
                                    (py ++ "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n")
                                )
                        end,
                        JsWant = "Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null",
                        Jr = case (Nodeb =:= "") of
                            true ->
                                xar_skip("node", "rev-parity node execution", (Td ++ "/x")),
                                [0, JsWant, ""];
                            false -> sys_exec([Nodeb, "-"], (js ++ "\nconsole.log(semExtra().map(String).join(\",\"));\n"))
                        end,
                        PyRun = ((al_car(Pr) =:= 0) andalso (xar_trim(al_car(al_cdr(Pr))) =:= PyWant)),
                        JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= JsWant)),
                        PyTxt = xar_st_m_chk(py, [a__has("al_num_eq(", "rest = rest or None"), a__no("case 1:")]),
                        Ok = case al_truthy('py-ok') of
                            true ->
                                case al_truthy('js-ok') of
                                    true ->
                                        case al_truthy(PyRun) of
                                            true ->
                                                case al_truthy(JsRun) of true -> PyTxt; false -> nil end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        xar_st_report(
                            "rev-h5-m1-m3-m4-l1-l2",
                            Ok,
                            case al_truthy(Ok) of
                                true -> "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok";
                                false -> (xar_st_m_okstrs([("py_ok")('py-ok', 'py-err'), ("js_ok")('js-ok', 'js-err')]) ++ " py=" ++ xar_trim(al_car(al_cdr(Pr))) ++ " " ++ xar_trim(al_nth(2, Pr)) ++ " js=" ++ xar_trim(al_car(al_cdr(Jr))) ++ " " ++ xar_trim(al_nth(2, Jr)) ++ " txt=" ++ xar_st_m_tf(PyTxt))
                            end
                        )
                    end
                )]
            )
    end.

%% Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|.
% !caps: !io
xar_st_sol_5_compact() ->
    Src = ("(def q () `(defun foo () (string-append \"a\" \"b\")))\n" ++ "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n" ++ "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n" ++ "(def s (|cat|) (string-append \"a\" \"b\"))\n" ++ "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" ++ "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" ++ "(def ok-act () (string-append \"a\" \"b\"))\n"),
    xar_with_parsed(
        "sol-5-compact-qq-bar",
        forms,
        Src,
        xar_st_m_render_src(
            Src,
            forms,
            (out_src(':cmp-src'))(out_ast(':cmp')),
            [begin
                SrcOk = xar_st_m_chk(
                    'out-src',
                    [a__has(
                        "`(defun foo () (string-append \"a\" \"b\"))",
                        ",(cat x \"b\")",
                        "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))",
                        "(quasiquote (defun bar () (string-append \"x\" \"y\")))",
                        "(def s (|cat|) (string-append \"a\" \"b\"))",
                        "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
                        "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
                        "(def ok-act () (cat \"a\" \"b\"))"
                    ), a__no("`(def foo")]
                ),
                AstOk = xar_st_m_chk(
                    'out-ast',
                    [a__has(
                        "(quasiquote (defun foo nil (string-append \"a\" \"b\")))",
                        "(unquote (cat x \"b\"))",
                        "(unquote (string-append \"c\" \"d\"))",
                        "(unquote (cat x \"e\"))",
                        "(def s (cat) (string-append \"a\" \"b\"))",
                        "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))",
                        "(def ok-act ()\n  (cat \"a\" \"b\"))"
                    ), a__no("(quasiquote (def foo")]
                ),
                Ok = case al_truthy(SrcOk) of true -> AstOk; false -> nil end,
                xar_st_report(
                    "sol-5-compact-qq-bar",
                    Ok,
                    case al_truthy(Ok) of
                        true -> "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders";
                        false -> ("src_ok=" ++ xar_st_m_tf(SrcOk) ++ " ast_ok=" ++ xar_st_m_tf(AstOk) ++ "\nSRC:\n" ++ 'out-src' ++ "\nAST:\n" ++ 'out-ast')
                    end
                )
            end]
        )
    ).

%% Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
%% colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
% !caps: (!io !fs !exec)
xar_st_wave2_edge_checks(Td) ->
    Src = ("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n" ++ "(type (ColAlias a-b a_b) (pair a-b a_b))\n" ++ "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n" ++ "(def (take-uniq a) ((x !a)) -> !a x)\n" ++ "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n" ++ "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n" ++ "(module Outer (module Inner (type DeepAlias i64)))\n" ++ "(type (UnderTp _) i64)\n" ++ "(type (UnderUse _) _)\n" ++ "(type (ExtraList a b) (list a b))\n" ++ "(type (ExtraPair a b c) (pair a b c))\n" ++ "(type (ExtraStruct a b) (struct a b))\n" ++ "(type (BadHead a) ((i64 a) i64))\n" ++ "(type (ImpFn a b) (fn (a . b) i64))\n" ++ "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n" ++ "(import ValOnly)\n" ++ "(type foo i64)\n" ++ "(type bar foo)\n" ++ "(type node i64)\n" ++ "(type (list a) a)\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> {values, nil, al_cdr(Pres)};
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cmp_ast(':cmp')),
                [begin
                    Pyp = xar_path_join(Td, "w2_edge.py"),
                    Jsp = xar_path_join(Td, "w2_edge.js"),
                    Gp = xar_path_join(Td, "w2_edge.go"),
                    Ep = xar_path_join(Td, "alien_mod.erl"),
                    write_file(Pyp, py),
                    write_file(Jsp, js),
                    write_file(Gp, 'go-out'),
                    write_file(Ep, 'erl-out'),
                    {values, JsOk, JsErr} = xar_validate_js(Jsp),
                    {values, GoOk, GoErr} = xar_validate_go(Gp),
                    {values, ErlcOk, ErlcErr} = xar_validate_erl(Ep, Td),
                    Pyb = xar_which_cached("python3", Td),
                    PycRes = case (Pyb =:= "") of
                        true ->
                            xar_skip("python3", "wave2-edge python compile", (Td ++ "/x")),
                            [0, "", ""];
                        false -> sys_exec([Pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", Pyp], "")
                    end,
                    PyOk = (al_car(PycRes) =:= 0),
                    PyErr = al_nth(2, PycRes),
                    xar_safe_unlink(Pyp),
                    xar_safe_unlink(Jsp),
                    xar_safe_unlink(Gp),
                    xar_safe_unlink(Ep),
                    xar_safe_unlink(xar_path_join(Td, "alien_mod.beam")),
                    H2Ok = case al_truthy(xar_has_all(
                        py,
                        "AB = TypeVar(\"AB\")",
                        "AB2 = TypeVar(\"AB2\")",
                        "class ColBox(Generic[AB, AB2]):",
                        "type ColAlias[AB, AB2] = tuple[AB, AB2]",
                        "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:"
                    )) of
                        true ->
                            case al_truthy(xar_has_all(
                                ts,
                                "export type ColAlias<AB, AB2> = [AB, AB2];",
                                "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]"
                            )) of
                                true ->
                                    case al_truthy(xar_has_all(
                                        rs,
                                        "pub type ColAlias<AB, AB2> = (AB, AB2);",
                                        "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)"
                                    )) of
                                        true ->
                                            xar_has_all(
                                                'go-out',
                                                "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }",
                                                "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }"
                                            );
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    M4Ok = case al_truthy(xar_str_contains_p(py, "def take_uniq[A](x: A) -> A:")) of
                        true ->
                            case al_truthy(xar_str_contains_p(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}")) of
                                true ->
                                    case al_truthy(xar_str_contains_p(ts, "export function takeUniq<A>(x: A): A")) of
                                        true ->
                                            case al_truthy(xar_str_contains_p(rs, "pub fn take_uniq<A>(x: A) -> A")) of
                                                true ->
                                                    case al_truthy(xar_str_contains_p('go-out', "func takeUniq[A any](x A) A")) of
                                                        true ->
                                                            xar_str_contains_p('erl-out', "-spec take_uniq(A) -> A.");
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
                    M6Ok = xar_st_m_chk('cmp-ast', [a__has("(fn ()"), a__no("(fn nil")]),
                    M8Ok = xar_str_contains_p(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64"),
                    ErlOk = case al_truthy(ErlcOk) of
                        true ->
                            case (not al_truthy(xar_str_contains_p(ErlcErr, "local redefinition of built-in type"))) of
                                true ->
                                    xar_st_m_chk(
                                        'erl-out',
                                        [a__has(
                                            "inner__deepalias/0",
                                            "-type inner__deepalias() :: integer().",
                                            "-type undertp(_V) :: integer().",
                                            "-type underuse(_V) :: _V.",
                                            "-type extralist(A, _B) :: list(A).",
                                            "-type extrapair(A, B, _C) :: {A, B}.",
                                            "-type extrastruct(_A, _B) :: any().",
                                            "-type badhead(_A) :: any().",
                                            "-type impfn(_A, _B) :: fun(() -> integer()).",
                                            "-type foo() :: integer().",
                                            "-type bar() :: foo().",
                                            "%% -type node() :: integer().",
                                            "%% -type list(A) :: A."
                                        ), a__no("valonly__foo()", "node/0", "list/1")]
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Ok = case al_truthy(PyOk) of
                        true ->
                            case al_truthy(JsOk) of
                                true ->
                                    case al_truthy(GoOk) of
                                        true ->
                                            case al_truthy(ErlOk) of
                                                true ->
                                                    case al_truthy(H2Ok) of
                                                        true ->
                                                            case al_truthy(M4Ok) of
                                                                true ->
                                                                    case al_truthy(M6Ok) of true -> M8Ok; false -> nil end;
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
                    {values, Ok, case al_truthy(Ok) of
                    true -> "";
                    false -> ("edge[py=" ++ xar_okstr(PyOk, PyErr) ++ " js=" ++ xar_okstr(JsOk, JsErr) ++ " go=" ++ xar_okstr(GoOk, GoErr) ++ " erlc=" ++ xar_okstr(ErlcOk, ErlcErr) ++ xar_st_m_flags([("h2")(H2Ok), ("m4")(M4Ok), ("m6")(M6Ok), ("m8")(M8Ok), ("erl")(ErlOk)]) ++ "]")
                end}
                end]
            )
    end.

%% Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
%% and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
% !caps: (!io !fs !exec)
xar_st_wave2_typing(Td) ->
    Src = (";; Integer score alias.\n" ++ "(type Score i64)\n" ++ ";; String-to-i64 environment map.\n" ++ "(type Env (map str i64))\n" ++ "(type (Table v) (map str v))\n" ++ "(type Thunk (fn () i64))\n" ++ "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n" ++ "(type (Phantom v) i64)\n" ++ ";; Swap the two elements of a pair.\n" ++ "(def (swap a b) ((p (pair a b))) -> (pair b a)\n" ++ "  (cons (cdr p) (car p)))\n" ++ "(def- (id t) ((x t)) -> t\n" ++ "  (let (((y t) x)) y))\n" ++ "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n" ++ "  (f x))\n" ++ "(defun-local (const-fn a b) ((x a) (y b)) -> a\n" ++ "  x)\n" ++ "(def run-thunk ((f (fn () i64))) -> Score\n" ++ "  (f))\n" ++ "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n" ++ "  (f n s))\n" ++ "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n" ++ "  (list (f (car xs))))\n" ++ "(def lookup-score ((e Env) (k str)) -> Score\n" ++ "  (map-get-or e k 0))\n" ++ "(def pvec-erl-ops ((p (pvec i64))) -> i64\n" ++ "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n" ++ "(module PolyMod\n" ++ "  (export mswap mid BoxTable)\n" ++ "  (type (BoxTable v) (map str v))\n" ++ "  ;; Module-scoped generic swap.\n" ++ "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" ++ "    (cons (cdr p) (car p)))\n" ++ "  (def (mid a) ((x a)) -> a x))\n" ++ "(def use-mod ()\n" ++ "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n" ++ "        (const-fn 7 \"ok\")\n" ++ "        (run-thunk (lambda () 99))\n" ++ "        (id 5)\n" ++ "        (PolyMod/mid 20)))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("wave2-typing-all-langs", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cmp_src(':cmp-src'), cmp_ast(':cmp')),
                [xar_with_py_js_check(
                    Td,
                    "w2ty",
                    py,
                    js,
                    'py-syn-ok',
                    'py-syn-err',
                    'js-syn-ok',
                    'js-syn-err',
                    xar_st_m_with_val(
                        Td,
                        (go_fmt_ok('go-fmt-err', "w2_typing.go", 'go-out', "go"))(erlc_ok('erlc-err', "alien_mod.erl", 'erl-out', "erl")),
                        [begin
                            Pyb = xar_which_cached("python3", Td),
                            Nodeb = xar_which_cached("node", Td),
                            PyWant = "[42, 7, 99, 5, 20]",
                            JsWant = "42,7,99,5,20",
                            Pr = case (Pyb =:= "") of
                                true ->
                                    xar_skip("python3", "wave2-typing python", (Td ++ "/x")),
                                    [0, PyWant, ""];
                                false -> sys_exec([Pyb, "-"], (py ++ "\nprint(use_mod())\n"))
                            end,
                            Jr = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "wave2-typing node", (Td ++ "/x")),
                                    [0, JsWant, ""];
                                false -> sys_exec([Nodeb, "-"], (js ++ "\nconsole.log(useMod().map(String).join(','));\n"))
                            end,
                            PyRun = ((al_car(Pr) =:= 0) andalso (xar_trim(al_car(al_cdr(Pr))) =:= PyWant)),
                            JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= JsWant)),
                            PyChk = xar_has_all(
                                py,
                                "# Integer score alias.\ntype Score = int",
                                "# String-to-i64 environment map.\ntype Env = dict[str, int]",
                                "type Table[V] = dict[str, V]",
                                "type Thunk = Callable[[], int]",
                                "type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]",
                                "# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:",
                                "def id[T](x: T) -> T:",
                                "y: T = x",
                                "def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:",
                                "def run_thunk(f: Callable[[], int]) -> Score:",
                                "def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:",
                                "type Polymod__BoxTable[V] = dict[str, V]",
                                "def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:",
                                "polymod__mid("
                            ),
                            JsChk = xar_has_all(
                                js,
                                "/** @typedef {bigint} Score */",
                                "/** @typedef {ReadonlyMap<string, bigint>} Env */",
                                "/** @template V @typedef {ReadonlyMap<string, V>} Table */",
                                "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)",
                                "/** @template T @param {T} x @returns {T} */\nfunction id(x)",
                                "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */",
                                "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)"
                            ),
                            TsChk = xar_has_all(
                                ts,
                                "export type Score = bigint;",
                                "export type Env = ReadonlyMap<string, bigint>;",
                                "export type Table<V> = ReadonlyMap<string, V>;",
                                "export type Thunk = (() => bigint);",
                                "export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);",
                                "export function swap<A, B>(p: [A, B]): [B, A]",
                                "function id<T>(x: T): T",
                                "const y: T = x;",
                                "export function runThunk(f: (() => bigint)): Score",
                                "export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean",
                                "export namespace polymod",
                                "export type BoxTable<V> = ReadonlyMap<string, V>;",
                                "export function mswap<A, B>(p: [A, B]): [B, A]"
                            ),
                            RsChk = xar_has_all(
                                rs,
                                "pub type Score = i64;",
                                "pub type Env = HashMap<String, i64>;",
                                "pub type Table<V> = HashMap<String, V>;",
                                "pub type Thunk = Box<dyn Fn() -> i64>;",
                                "pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;",
                                "pub fn swap<A, B>(p: (A, B)) -> (B, A)",
                                "fn id<T>(x: T) -> T",
                                "let y: T = x;",
                                "pub fn run_thunk(f: impl Fn() -> i64) -> Score",
                                "pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool",
                                "pub mod polymod",
                                "pub type BoxTable<V> = HashMap<String, V>;",
                                "pub fn mswap<A, B>(p: (A, B)) -> (B, A)"
                            ),
                            GoChk = xar_has_all(
                                'go-out',
                                "type Score = int64",
                                "type Env = map[string]int64",
                                "type Table[V any] = map[string]V",
                                "type Thunk = func() int64",
                                "type Mapper[A any, B any] = func([]A, func(A) B) []B",
                                "func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }",
                                "func id[T any](x T) T",
                                "func runThunk(f func() int64) Score",
                                "func combine2(f func(int64, string) bool, n int64, s string) bool",
                                "type Polymod__BoxTable[V any] = map[string]V",
                                "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }"
                            ),
                            ErlChk = xar_has_all(
                                'erl-out',
                                "-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).",
                                "-type score() :: integer().",
                                "-type env() :: #{string() => integer()}.",
                                "-type table(V) :: #{string() => V}.",
                                "-type thunk() :: fun(() -> integer()).",
                                "-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).",
                                "-type phantom(_V) :: integer().",
                                "-type polymod__boxtable(V) :: #{string() => V}.",
                                "-spec swap({A, B}) -> {B, A}.",
                                "-spec id(T) -> T.",
                                "-spec run_thunk(fun(() -> integer())) -> score().",
                                "-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().",
                                "polymod__mswap/1",
                                "-spec polymod__mswap({A, B}) -> {B, A}.",
                                "al_vecp(P)",
                                "al_len(P)",
                                "al_at(P, 0)"
                            ),
                            CmpSrcOk = case (not al_null(al_car(xar_parse_lisp('cmp-src')))) of
                                true ->
                                    xar_st_m_chk(
                                        'cmp-src',
                                        [a__has(
                                            "(type Score i64)",
                                            "(type Env (map str i64))",
                                            "(type (Table v) (map str v))",
                                            "(type Thunk (fn () i64))",
                                            "(def (swap a b) ((p (pair a b))) -> (pair b a)",
                                            "(def- (id t) ((x t)) -> t",
                                            "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b",
                                            "(def- (const-fn a b) ((x a) (y b)) -> a"
                                        ), a__no("(defun ", "(defun-local ")]
                                    );
                                false -> nil
                            end,
                            CmpAstOk = case (not al_null(al_car(xar_parse_lisp('cmp-ast')))) of
                                true ->
                                    xar_st_m_chk(
                                        'cmp-ast',
                                        [a__has(
                                            "(type score i64)",
                                            "(type env (map str i64))",
                                            "(type (table v) (map str v))",
                                            "(type thunk (fn () i64))",
                                            "(def (swap a b)",
                                            "(def- (id t)",
                                            "(def (apply-fn a b)",
                                            "(def- (const-fn a b)"
                                        ), a__no("(fn nil ", "(defun ", "(defun-local ")]
                                    );
                                false -> nil
                            end,
                            Ok = case al_truthy('py-syn-ok') of
                                true ->
                                    case al_truthy('js-syn-ok') of
                                        true ->
                                            case al_truthy('go-fmt-ok') of
                                                true ->
                                                    case al_truthy('erlc-ok') of
                                                        true ->
                                                            case al_truthy(PyRun) of
                                                                true ->
                                                                    case al_truthy(JsRun) of
                                                                        true ->
                                                                            case al_truthy(PyChk) of
                                                                                true ->
                                                                                    case al_truthy(JsChk) of
                                                                                        true ->
                                                                                            case al_truthy(TsChk) of
                                                                                                true ->
                                                                                                    case al_truthy(RsChk) of
                                                                                                        true ->
                                                                                                            case al_truthy(GoChk) of
                                                                                                                true ->
                                                                                                                    case al_truthy(ErlChk) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(CmpSrcOk) of true -> CmpAstOk; false -> nil end;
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
                            {values, EdgeOk, EdgeErr} = xar_st_wave2_edge_checks(Td),
                            AllOk = case al_truthy(Ok) of true -> EdgeOk; false -> nil end,
                            xar_st_report(
                                "wave2-typing-all-langs",
                                AllOk,
                                case al_truthy(AllOk) of
                                    true -> "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok";
                                    false ->
                                        (xar_st_m_okstrs([("py_syn")('py-syn-ok', 'py-syn-err'), ("js_syn")('js-syn-ok', 'js-syn-err'), ("gofmt")('go-fmt-ok', 'go-fmt-err'), ("erlc")('erlc-ok', 'erlc-err')]) ++ " py_run=" ++ case al_truthy(PyRun) of
                                    true -> "t";
                                    false -> ("nil:" ++ xar_trim(al_car(al_cdr(Pr))) ++ "|" ++ xar_trim(al_nth(2, Pr)))
                                end ++ " js_run=" ++ case al_truthy(JsRun) of
                                    true -> "t";
                                    false -> ("nil:" ++ xar_trim(al_car(al_cdr(Jr))) ++ "|" ++ xar_trim(al_nth(2, Jr)))
                                end ++ xar_st_m_flags([("py")(PyChk), ("js")(JsChk), ("ts")(TsChk), ("rs")(RsChk), ("go")(GoChk), ("erl")(ErlChk), ("cmp_src")(CmpSrcOk), ("cmp_ast")(CmpAstOk)]) ++ " " ++ EdgeErr)
                                end
                            )
                        end]
                    )
                )]
            )
    end.

%% Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair.
% !caps: (!io !fs !exec !try)
xar_st_sol_1_shebang_eof(Td) ->
    SelfR = al_try(fun() -> sys_readlink("/proc/self/exe") end),
    SelfExe = case ((al_at(SelfR, 0) =:= ok) andalso
        is_list(al_at(SelfR, 1)) andalso
        (al_len(al_at(SelfR, 1)) > 0)) of
        true -> al_at(SelfR, 1);
        false -> al_car(sys_argv())
    end,
    FSb = xar_path_join(Td, "shebang.aln"),
    FOut = xar_path_join(Td, "out.bin"),
    FCmp = xar_path_join(Td, "cmp.bin"),
    UDir = xar_path_join(Td, "u"),
    _W = write_file(FSb, "#!"),
    _Mu = sys_mkdir(UDir),
    RPipe = sys_exec([SelfExe, "--lang", "compact", "--file", FSb], ""),
    RFile = sys_exec(
        ["/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", SelfExe, FSb, FOut],
        ""
    ),
    FileBytes = case (al_car(RFile) =:= 0) of
        true -> read_file(FOut);
        false -> ""
    end,
    RCmp = sys_exec(
        [
            "/bin/sh",
            "-c",
            "(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"",
            "_",
            SelfExe,
            FSb,
            FCmp
        ],
        ""
    ),
    CmpBytes = case (al_car(RCmp) =:= 0) of
        true -> read_file(FCmp);
        false -> ""
    end,
    RUnlk = sys_exec(
        [
            "/bin/sh",
            "-c",
            "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
            "_",
            SelfExe,
            FSb,
            UDir
        ],
        ""
    ),
    UEntries = sys_readdir(UDir),
    RSock = sys_exec(
        [
            "/bin/sh",
            "-c",
            "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
            "_",
            SelfExe,
            FSb
        ],
        ""
    ),
    Ok = ((al_car(RPipe) =:= 0) andalso
        (al_car(al_cdr(RPipe)) =:= "#!") andalso
        (al_car(RFile) =:= 0) andalso
        (FileBytes =:= "#!") andalso
        (al_car(RCmp) =:= 0) andalso
        (CmpBytes =:= "#!AFTER\n") andalso
        (al_car(RUnlk) =:= 0) andalso
        (al_car(al_cdr(RUnlk)) =:= "#!") andalso
        (UEntries =:= nil orelse UEntries =:= []) andalso
        (al_car(RSock) =:= 0)),
    xar_st_report(
        "sol-1-shebang-eof-stdout",
        Ok,
        case al_truthy(Ok) of
            true -> "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair";
            false -> ("pipe=" ++ format_sexp(al_car(al_cdr(RPipe))) ++ " file=" ++ format_sexp(FileBytes) ++ " cmp=" ++ format_sexp(CmpBytes) ++ " unlk=" ++ format_sexp(al_car(al_cdr(RUnlk))) ++ " u-ent=" ++ format_sexp(UEntries) ++ " sock-rc=" ++ al_str(al_car(RSock)))
        end
    ).

%% Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
%% `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
% !caps: (!io !fs !exec !try)
xar_st_neon_n23_n24_n25(Td) ->
    SrcMac = (";; Top-level addition macro.\n" ++ "(defmacro add-mac (a b) `(+ ,a ,b))\n" ++ ";; Module with macros.\n" ++ "(module m_mac\n" ++ "  (import result)\n" ++ "  (export try-it when-mac)\n" ++ "  ;; Captures thunk error.\n" ++ "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n" ++ "  ;; Conditional sequence macro.\n" ++ "  (defmacro when-mac (c &rest body)\n" ++ "    (cond\n" ++ "      ((null body) `(if ,c nil nil))\n" ++ "      (t `(if ,c (progn ,@body) nil)))))\n"),
    SrcMacRs = (";; Typed top-level macro.\n" ++ "(defmacro id-num ((x i64)) -> i64 x)\n" ++ "(module m_typed\n" ++ "  ;; Typed module macro.\n" ++ "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n"),
    SrcTs = (";; First module doc.\n" ++ "(module mod_a\n" ++ "  (import result)\n" ++ "  (import exp.str :as s)\n" ++ "  (import exp.path :only (join))\n" ++ "  ;; Child doc after imports.\n" ++ "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n" ++ ";; Second module doc.\n" ++ "(module mod_b\n" ++ "  (import exp.str :as s)\n" ++ "  (module inner_b\n" ++ "    (import exp.json :as j)\n" ++ "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n"),
    SrcRsLet = ("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n" ++ "  (let (((h (fn (i64) i64)) g)) h))\n" ++ "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n" ++ "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n" ++ "(def fc () -> i64\n" ++ "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n" ++ "(def fc-ret () -> (fn (i64) i64)\n" ++ "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n" ++ "(def fc-cap ((a i64)) -> i64\n" ++ "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n" ++ "(type F1 (fn (i64) i64))\n" ++ "(def fc-ho ((cb F1)) -> i64\n" ++ "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n" ++ "    (funcall h cb 41)))\n" ++ "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n" ++ "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n" ++ "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n" ++ "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n" ++ "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n" ++ "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n"),
    PMac = xar_parse_lisp(SrcMac),
    PMrs = xar_parse_lisp(SrcMacRs),
    PTs = xar_parse_lisp(SrcTs),
    PLet = xar_parse_lisp(SrcRsLet),
    case (al_null(al_car(PMac)) orelse
        al_null(al_car(PMrs)) orelse
        al_null(al_car(PTs)) orelse
        al_null(al_car(PLet))) of
        true -> xar_st_report("neon-n23-n24-n25", nil, "parse failure in regression test sources");
        false ->
            xar_st_m_render_src(
                SrcMac,
                al_cdr(PMac),
                (m_py("py"))(m_js("js"), m_ts("ts"), m_rs("rust")),
                [begin
                    MrsOut = xar_st_m_rs(SrcMacRs, al_cdr(PMrs), "rust", nil),
                    TsOut = xar_st_m_rs(SrcTs, al_cdr(PTs), "ts", nil),
                    LetRs = xar_st_m_rs(SrcRsLet, al_cdr(PLet), "rust", nil),
                    xar_with_py_js_check(
                        Td,
                        "n23m",
                        'm-py',
                        'm-js',
                        'py-ok',
                        'py-err',
                        'js-ok',
                        'js-err',
                        xar_st_m_with_val(
                            Td,
                            (mts_ok('mts-err', "n23_mac.ts", 'm-ts', "ts"))(ts_ok('ts-err', "n24_hoist.ts", TsOut, "ts"), mrs_ok('mrs-err', "n23_typed_mac.rs", MrsOut, "rust"), lrs_ok('lrs-err', "n25_let_fn.rs", LetRs, "rust")),
                            [begin
                                N23Chk = case (not al_truthy(xar_str_contains_p('m-py', "defmacro("))) of
                                    true ->
                                        case (not al_truthy(xar_str_contains_p('m-js', "defmacro("))) of
                                            true ->
                                                case (not al_truthy(xar_str_contains_p('m-ts', "defmacro("))) of
                                                    true ->
                                                        case (not al_truthy(xar_str_contains_p('m-rs', "defmacro("))) of
                                                            true ->
                                                                case al_truthy(xar_has_all(
                                                                    'm-py',
                                                                    "# Top-level addition macro.\n# macro\ndef add_mac(a, b):",
                                                                    "# macro\ndef m_mac__try_it(thunk):",
                                                                    "# macro\ndef m_mac__when_mac(c, *body):"
                                                                )) of
                                                                    true ->
                                                                        case al_truthy(xar_has_all(
                                                                            'm-js',
                                                                            "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)",
                                                                            "// macro\nfunction m_mac__whenMac(c, ...body)"
                                                                        )) of
                                                                            true ->
                                                                                case al_truthy(xar_has_all(
                                                                                    'm-ts',
                                                                                    "import * as result from \"./result\";",
                                                                                    "// macro\nexport function addMac(a: unknown, b: unknown): unknown",
                                                                                    "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown"
                                                                                )) of
                                                                                    true ->
                                                                                        xar_has_all(
                                                                                            'm-rs',
                                                                                            "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val",
                                                                                            "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val",
                                                                                            "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val"
                                                                                        );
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
                                ImpSPos = string_find(TsOut, "import * as s from \"./exp/str\";", 0),
                                ImpSDup = case (ImpSPos < 0) of
                                    true -> -1;
                                    false -> string_find(TsOut, "import * as s from \"./exp/str\";", al_wrap((ImpSPos + 1)))
                                end,
                                NsAPos = string_find(TsOut, "/** First module doc. */\nexport namespace mod_a", 0),
                                ImpJPos = string_find(TsOut, "import * as j from \"./exp/json\";", 0),
                                NsBPos = string_find(TsOut, "/** Second module doc. */\nexport namespace mod_b", 0),
                                N24Chk = case (ImpSPos >= 0) of
                                    true ->
                                        case (ImpSDup < 0) of
                                            true ->
                                                case (NsAPos >= 0) of
                                                    true ->
                                                        case (ImpSPos < NsAPos) of
                                                            true ->
                                                                case (ImpJPos >= 0) of
                                                                    true ->
                                                                        case (NsBPos >= 0) of
                                                                            true ->
                                                                                case (ImpJPos < NsBPos) of
                                                                                    true ->
                                                                                        xar_st_m_chk(
                                                                                            TsOut,
                                                                                            [a__has(
                                                                                                "import * as result from \"./result\";",
                                                                                                "import { join } from \"./exp/path\";",
                                                                                                "  /** Child doc after imports. */\n  export function fa("
                                                                                            ), a__no("  import ")]
                                                                                        );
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
                                N25Chk = xar_st_m_chk(
                                    LetRs,
                                    [a__has(
                                        "let h = g;",
                                        "let k = h;",
                                        "let h = (|x: i64| -> i64 {",
                                        "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;",
                                        "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;"
                                    ), a__no("let h: impl Fn", "let k: impl Fn")]
                                ),
                                Ok = case al_truthy('py-ok') of
                                    true ->
                                        case al_truthy('js-ok') of
                                            true ->
                                                case al_truthy('mts-ok') of
                                                    true ->
                                                        case al_truthy('ts-ok') of
                                                            true ->
                                                                case al_truthy('mrs-ok') of
                                                                    true ->
                                                                        case al_truthy('lrs-ok') of
                                                                            true ->
                                                                                case al_truthy(N23Chk) of
                                                                                    true ->
                                                                                        case al_truthy(N24Chk) of true -> N25Chk; false -> nil end;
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
                                xar_st_report(
                                    "neon-n23-n24-n25",
                                    Ok,
                                    case al_truthy(Ok) of
                                        true -> "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings";
                                        false -> (xar_st_m_okstrs([("py")('py-ok', 'py-err'), ("js")('js-ok', 'js-err'), ("mts")('mts-ok', 'mts-err'), ("ts")('ts-ok', 'ts-err'), ("mrs")('mrs-ok', 'mrs-err'), ("lrs")('lrs-ok', 'lrs-err')]) ++ xar_st_m_flags([("n23")(N23Chk), ("n24")(N24Chk), ("n25")(N25Chk)]) ++ " errs=" ++ 'py-err' ++ "|" ++ 'js-err' ++ "|" ++ 'mts-err' ++ "|" ++ 'ts-err' ++ "|" ++ 'mrs-err' ++ "|" ++ 'lrs-err')
                                    end
                                )
                            end]
                        )
                    )
                end]
            )
    end.

%% Wave-T7 typing & effect parity: `(values ...)`, typed `bind`/`mv-let`, `(? T)` + narrowing,
%% typed `lambda`, effect-polymorphic `(def (f a b !e) ... !e)`, 3-arg `(fn ... eff)`, `(future T)`/bare `future`,
%% and `(tuple ...)` across all 7 targets with live python3, node, TS, gofmt, and erlc checks.
% !caps: (!io !fs !exec)
xar_st_t7_types_all_langs(Td) ->
    Src = ("(data (Option a) None (Some (val a)))\n" ++ "(type MaybeInt (? i64))\n" ++ "(type MaybeFn (? (fn (i64) i64)))\n" ++ "(type Triple (tuple i64 str bool))\n" ++ "(type Single (tuple i64))\n" ++ "(type IntFut (future i64))\n" ++ "(type AnyFut future)\n" ++ "(type PureThunk (fn () i64 ()))\n" ++ "(type IoCb (fn (i64) str !io))\n" ++ "(type RetOne (values i64))\n" ++ "(type RetTwo (values i64 str))\n" ++ "(type (EffAlias a !e) (fn (a) a !e))\n" ++ "(type LongFnEmptyEff (fn (VeryLongTypeNameOne VeryLongTypeNameTwo VeryLongTypeNameThree) VeryLongReturnTypeName ()))\n" ++ "(def !reset ((b i64)) -> i64 (+ b 1))\n" ++ "(def keep-bang-call ((!buf i64)) -> i64\n" ++ "  (!reset !buf)\n" ++ "  !buf)\n" ++ "(def single-val ((n i64)) -> (values i64)\n" ++ "  (values n))\n" ++ "(def empty-vals () -> (values)\n" ++ "  (values))\n" ++ "(def use-single-bind ((n i64)) -> i64\n" ++ "  (+ 1 (bind ((a i64)) (single-val n) a)))\n" ++ "(def maybe-inc ((x (? i64)) (xs (list (? i64)))) -> (? i64)\n" ++ "  (if (null x) nil (+ x 1)))\n" ++ "(def pair-vals ((n i64)) -> (values i64 str)\n" ++ "  (values (+ n 1) \"ok\"))\n" ++ "(def use-typed-bind ((n i64)) -> i64\n" ++ "  (bind ((a i64) (b str)) (pair-vals n)\n" ++ "    (mv-let ((c i64) d) (values a (len b))\n" ++ "      (+ c d))))\n" ++ "(def use-typed-lambda ((n i64)) -> i64\n" ++ "  (let ((add (lambda ((x i64) y) -> i64 (+ x y)))\n" ++ "        (inc (lambda ((z i64)) (+ z 1))))\n" ++ "    (funcall add (funcall inc n) 10)))\n" ++ "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n" ++ "  (match o\n" ++ "    (None None)\n" ++ "    ((Some v) (Some (funcall f v)))))\n" ++ "(def (with-io-eff a !e) ((f (fn (a) a (!io !e))) (x a)) -> a (!io !e)\n" ++ "  (funcall f x))\n" ++ "(def run-pure-cb ((f (fn () i64 ()))) -> i64 (!pure)\n" ++ "  (funcall f))\n" ++ "(def mk-triple () -> (tuple i64 str bool)\n" ++ "  #(1 \"hi\" t))\n" ++ "(def mk-single ((n i64)) -> (tuple i64)\n" ++ "  #(n))\n" ++ "(def fut-pass ((ft (future i64)) (raw future)) -> (future i64)\n" ++ "  (if (null raw) ft ft))\n" ++ "(def t7-demo () -> i64\n" ++ "  (let* ((a (use-typed-bind 10))\n" ++ "         (b (use-typed-lambda 5))\n" ++ "         (c (maybe-inc 3 nil))\n" ++ "         (d (run-pure-cb (lambda () -> i64 7)))\n" ++ "         (e (use-single-bind 2))\n" ++ "         (f (keep-bang-call 4)))\n" ++ "    (+ (+ (+ a b) (+ c d)) (+ e f))))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("t7-types-all-langs", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cmp_src(':cmp-src'), cmp_ast(':cmp')),
                [xar_with_py_js_check(
                    Td,
                    "t7ty",
                    py,
                    js,
                    'py-syn-ok',
                    'py-syn-err',
                    'js-syn-ok',
                    'js-syn-err',
                    xar_st_m_with_val(
                        Td,
                        (ts_ok('ts-err', "t7_typing.ts", ts, "ts"))(go_ok('go-err', "t7_typing.go", 'go-out', "go"), erl_ok('erl-err', "alien_mod.erl", 'erl-out', "erl")),
                        [begin
                            Pyb = xar_which_cached("python3", Td),
                            Nodeb = xar_which_cached("node", Td),
                            PyWant = "47",
                            JsWant = "47",
                            Pr = case (Pyb =:= "") of
                                true ->
                                    xar_skip("python3", "t7-types python", (Td ++ "/x")),
                                    [0, PyWant, ""];
                                false -> sys_exec([Pyb, "-"], (py ++ "\nprint(t7_demo())\n"))
                            end,
                            Jr = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "t7-types node", (Td ++ "/x")),
                                    [0, JsWant, ""];
                                false -> sys_exec([Nodeb, "-"], (js ++ "\nconsole.log(String(t7Demo()));\n"))
                            end,
                            PyAnySrc = "(def any-tup ((x tuple) (y (? any))) -> (? any) (if (null y) nil x))\n",
                            PyAnyP = xar_parse_lisp(PyAnySrc),
                            PyAnyOk = case (al_null(al_car(PyAnyP)) orelse (Pyb =:= "")) of
                                true -> true;
                                false ->
                                    Pya = xar_st_m_rs(PyAnySrc, al_cdr(PyAnyP), "py", nil),
                                    Rr = sys_exec([Pyb, "-"], (Pya ++ "\nprint(any_tup((1,), 2))\n")),
                                    ((al_car(Rr) =:= 0) andalso (xar_trim(al_car(al_cdr(Rr))) =:= "(1,)"))
                            end,
                            PyRun = case al_truthy(PyAnyOk) of
                                true ->
                                    ((al_car(Pr) =:= 0) andalso (xar_trim(al_car(al_cdr(Pr))) =:= PyWant));
                                false -> nil
                            end,
                            JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= JsWant)),
                            PyChk = xar_st_m_chk(
                                py,
                                [a__has(
                                    "| 2 effectful]",
                                    "_bangreset(_bangbuf)",
                                    "type MaybeInt = int | None",
                                    "type Triple = tuple[int, str, bool]",
                                    "type Single = tuple[int]",
                                    "type IntFut = Future[int]",
                                    "type AnyFut = Future[Any]",
                                    "type PureThunk = Callable[[], int]",
                                    "type IoCb = Callable[[int], str]",
                                    "type RetOne = int",
                                    "type RetTwo = tuple[int, str]",
                                    "def maybe_inc(x: int | None, xs: list[int | None]) -> int | None:",
                                    "a, b = pair_vals(n)",
                                    "c, d = (a, al_len(b))",
                                    "add = (lambda x, y: (x + y))",
                                    "inc = (lambda z: (z + 1))",
                                    "# !caps: !e\ndef option_map[A, B](o: Option[A], f: Callable[[A], B]) -> Option[B]:",
                                    "# !caps: (!io !e)\ndef with_io_eff[A](f: Callable[[A], A], x: A) -> A:",
                                    "def fut_pass(ft: Future[int], raw: Future[Any]) -> Future[int]:"
                                ), a__no("def option_map[A, B,", "# !caps: (!reset !buf)")]
                            ),
                            JsChk = xar_st_m_chk(
                                js,
                                [a__has(
                                    "@typedef {(bigint | null)} MaybeInt",
                                    "@typedef {[bigint, string, boolean]} Triple",
                                    "@typedef {Promise<bigint>} IntFut",
                                    "@typedef {Promise<any>} AnyFut",
                                    "const [a, b] = pairVals(n);",
                                    "const [c, d] = [a, al_len(b)];",
                                    "const a = singleVal(n);",
                                    "const add = ((x, y) => {",
                                    "@template A, B",
                                    "@caps !e",
                                    "function optionMap(o, f)"
                                ), a__no("@template A, B,", "@caps (!reset !buf)")]
                            ),
                            TsChk = xar_st_m_chk(
                                ts,
                                [a__has(
                                    "export type MaybeInt = bigint | null;",
                                    "export type MaybeFn = ((a0: bigint) => bigint) | null;",
                                    "export type Triple = [bigint, string, boolean];",
                                    "export type Single = [bigint];",
                                    "export type IntFut = Promise<bigint>;",
                                    "export type AnyFut = Promise<any>;",
                                    "export type PureThunk = (() => bigint);",
                                    "export type IoCb = ((a0: bigint) => string);",
                                    "export type RetOne = bigint;",
                                    "export type RetTwo = [bigint, string];",
                                    "export function singleVal(n: bigint): bigint {\n  return n;",
                                    "const a: bigint = singleVal(n);",
                                    "export function maybeInc(x: bigint | null, xs: readonly (bigint | null)[]): bigint | null",
                                    "const [a, b]: [bigint, string] = pairVals(n);",
                                    "const [c, d]: [bigint, unknown] = [a, al_len(b)];",
                                    "const add = ((x: bigint, y: any): bigint => {",
                                    "const inc = ((z: bigint) => {",
                                    "/** @caps !e */\nexport function optionMap<A, B>(o: Option<A>, f: ((a0: A) => B)): Option<B>",
                                    "/** @caps (!io !e) */\nexport function withIoEff<A>(f: ((a0: A) => A), x: A): A"
                                ), a__no("optionMap<A, B,")]
                            ),
                            RsChk = xar_st_m_chk(
                                rs,
                                [a__has(
                                    "pub type MaybeInt = Option<i64>;",
                                    "pub type Triple = (i64, String, bool);",
                                    "pub type Single = (i64,);",
                                    "pub type IntFut = Future<i64>;",
                                    "pub type AnyFut = Future<Value>;",
                                    "pub type PureThunk = Box<dyn Fn() -> i64>;",
                                    "pub type IoCb = Box<dyn Fn(i64) -> String>;",
                                    "pub type RetOne = i64;",
                                    "pub type RetTwo = (i64, String);",
                                    "let (a, b): (i64, String) = pair_vals(n);",
                                    "let (c, d): (i64, _) = (a, b.len());",
                                    "let add = (|x: i64, y| -> i64 {",
                                    "let inc = (|z: i64| {",
                                    "// !caps: !e\npub fn option_map<A, B>(o: Option<A>, f: impl Fn(A) -> B) -> Option<B>",
                                    "// !caps: (!io !e)\npub fn with_io_eff<A>(f: impl Fn(A) -> A, x: A) -> A"
                                ), a__no("option_map<A, B,")]
                            ),
                            GoChk = xar_st_m_chk(
                                'go-out',
                                [a__has(
                                    "type MaybeInt = *int64",
                                    "type Triple = []any",
                                    "type Single = []any",
                                    "type IntFut = any",
                                    "type AnyFut = any",
                                    "type PureThunk = func() int64",
                                    "type IoCb = func(int64) string",
                                    "type RetOne = int64",
                                    "func emptyVals() any {",
                                    "func maybeInc(x *int64, xs []*int64) *int64",
                                    "func pairVals(n int64) (int64, string)",
                                    "a, b := pairVals(n)",
                                    "c, d := a, alLen(b)",
                                    "add := func(x int64, y any) int64 {",
                                    "// !caps: !e\nfunc optionMap[A any, B any](o Option[A], f func(A) B) Option[B]",
                                    "// !caps: (!io !e)\nfunc withIoEff[A any](f func(A) A, x A) A"
                                ), a__no("optionMap[A any, B any,")]
                            ),
                            ErlChk = xar_st_m_chk(
                                'erl-out',
                                [a__has(
                                    "-type effalias(A) :: fun((A) -> A).",
                                    "-type maybeint() :: integer() | nil.",
                                    "-type triple() :: {integer(), string(), boolean()}.",
                                    "-type single() :: {integer()}.",
                                    "-type intfut() :: any().",
                                    "-type anyfut() :: any().",
                                    "-type purethunk() :: fun(() -> integer()).",
                                    "-type iocb() :: fun((integer()) -> string()).",
                                    "-type retone() :: integer().",
                                    "-type rettwo() :: {integer(), string()}.",
                                    "% -spec maybe_inc(integer() | nil, list(integer() | nil)) -> integer() | nil.",
                                    "% -spec pair_vals(integer()) -> {integer(), string()}.",
                                    "{values, A, B} = pair_vals(N)",
                                    "Add = fun(X, Y) -> (X + Y) end",
                                    "% !caps: !e\n% -spec option_map(option(A), fun((A) -> B)) -> option(B).",
                                    "% !caps: (!io !e)\n% -spec with_io_eff(fun((A) -> A), A) -> A."
                                ), a__no("effalias(A,")]
                            ),
                            CmpOk = case (not al_null(al_car(xar_parse_lisp('cmp-src')))) of
                                true ->
                                    case (not al_null(al_car(xar_parse_lisp('cmp-ast')))) of
                                        true ->
                                            case (not al_truthy(xar_str_contains_p('cmp-ast', "verylongreturntypename\n      nil"))) of
                                                true ->
                                                    case al_truthy(xar_has_all(
                                                        'cmp-src',
                                                        "(? i64)",
                                                        "(tuple i64 str bool)",
                                                        "(future i64)",
                                                        "(fn () i64 ())",
                                                        "(fn (a) b !e)",
                                                        "(def (option-map a b !e)",
                                                        "(lambda ((x i64) y) -> i64",
                                                        "(bind ((a i64) (b str))"
                                                    )) of
                                                        true ->
                                                            xar_has_all(
                                                                'cmp-ast',
                                                                "(? i64)",
                                                                "(tuple i64 str bool)",
                                                                "(future i64)",
                                                                "(fn () i64 ())",
                                                                "(fn (a) b !e)",
                                                                "(def (option-map a b !e)",
                                                                "(lambda ((x i64) y) -> i64",
                                                                "(bind ((a i64) (b str))"
                                                            );
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            Ok = case al_truthy('py-syn-ok') of
                                true ->
                                    case al_truthy('js-syn-ok') of
                                        true ->
                                            case al_truthy('ts-ok') of
                                                true ->
                                                    case al_truthy('go-ok') of
                                                        true ->
                                                            case al_truthy('erl-ok') of
                                                                true ->
                                                                    case al_truthy(PyRun) of
                                                                        true ->
                                                                            case al_truthy(JsRun) of
                                                                                true ->
                                                                                    case al_truthy(PyChk) of
                                                                                        true ->
                                                                                            case al_truthy(JsChk) of
                                                                                                true ->
                                                                                                    case al_truthy(TsChk) of
                                                                                                        true ->
                                                                                                            case al_truthy(RsChk) of
                                                                                                                true ->
                                                                                                                    case al_truthy(GoChk) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(ErlChk) of true -> CmpOk; false -> nil end;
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
                            xar_st_report(
                                "t7-types-all-langs",
                                Ok,
                                case al_truthy(Ok) of
                                    true -> "all 7 targets + py/js run=47 + TS/gofmt/erlc + compact ok";
                                    false ->
                                        (xar_st_m_okstrs([("py-syn")('py-syn-ok', 'py-syn-err'), ("js-syn")('js-syn-ok', 'js-syn-err'), ("ts")('ts-ok', 'ts-err'), ("go")('go-ok', 'go-err'), ("erl")('erl-ok', 'erl-err')]) ++ " py-run=" ++ case al_truthy(PyRun) of
                                    true -> "t";
                                    false -> ("nil(" ++ al_car(al_cdr(Pr)) ++ "|" ++ al_nth(2, Pr) ++ ")")
                                end ++ " js-run=" ++ case al_truthy(JsRun) of
                                    true -> "t";
                                    false -> ("nil(" ++ al_car(al_cdr(Jr)) ++ "|" ++ al_nth(2, Jr) ++ ")")
                                end ++ xar_st_m_flags([("py")(PyChk), ("js")(JsChk), ("ts-c")(TsChk), ("rs")(RsChk), ("go-c")(GoChk), ("erl-c")(ErlChk), ("cmp")(CmpOk)]))
                                end
                            )
                        end]
                    )
                )]
            )
    end.

%% Compute the longest single line length in a rendered output string for readability checks.
% -spec xar_st_max_line_len_loop(string(), integer(), integer(), integer()) -> integer().
xar_st_max_line_len_loop(S, I, N, Mx) ->
    case (I >= N) of
        true -> Mx;
        false ->
            Nl = string_find(S, "\n", I),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Ln = al_wrap((End - I)),
            Mx2 = case (Ln > Mx) of
                true -> Ln;
                false -> Mx
            end,
            xar_st_max_line_len_loop(S, al_wrap((End + 1)), N, Mx2)
    end.

%% Verify multi-line formatting across Go, JS, TS, Python, Rust, and Erlang avoids giant single-line match/guard/list/and chains.
% !caps: (!io !fs !exec)
xar_st_readable_multiline(Td) ->
    Src = ("(data (Option a) (None) (Some (val a)))\n" ++ "(data Req (JitReq (reply-pid pid) (reply-port i64) (code list) (fn-name str) (payload map)) (Bye))\n" ++ "(def unwrap-pos ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))\n" ++ "  (match opt\n" ++ "    (None fallback)\n" ++ "    ((Some v) :when (> v 0) v)\n" ++ "    ((Some _) fallback)))\n" ++ "(def handle-req ((r Req)) -> i64\n" ++ "  (match r\n" ++ "    ((JitReq reply-pid reply-port code fn-name payload) :when (and (>= reply-port 1024) (<= reply-port 65535))\n" ++ "     reply-port)\n" ++ "    (Bye 0)))\n" ++ "(def big-struct (a b c d e f g h)\n" ++ "  (list 'summary (list 'alpha a 'beta b 'gamma c 'delta d) (list 'epsilon e 'zeta f 'eta g 'theta h)))\n" ++ "(def long-and (a b c d e f)\n" ++ "  (and (numberp a) (> a 0) (numberp b) (> b 0) (numberp c) (> c 0) (numberp d) (> d 0) (numberp e) (numberp f)))\n" ++ "(def bad-subpat ((opt (Option any))) -> i64\n" ++ "  (match opt ((Some (cons 1)) 5) (_ 0)))\n" ++ "(def long-py-guard ((opt (Option i64)) (a i64) (b i64) (c i64) (d i64)) -> i64\n" ++ "  (match opt ((Some v) :when (and (> v 0) (> a 0) (> b 0) (> c 0) (> d 0) (< v 100) (< a 100) (< b 100) (< c 100)) v) (_ -1)))\n"),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("readable-multiline", nil, al_cdr(Pres));
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go("go"), er("erl")),
                [xar_with_py_js_check(
                    Td,
                    "ml",
                    py,
                    js,
                    'py-ok',
                    'py-err',
                    'js-ok',
                    'js-err',
                    begin
                        {values, GoOk, GoErr} = xar_st_go_check_one(Td, "ml", go),
                        xar_st_m_with_val(
                            Td,
                            (er_ok('er-err', "alien_mod.erl", er, "erl"))(),
                            [begin
                                MxPy = xar_st_max_line_len_loop(py, 0, al_len(py), 0),
                                MxJs = xar_st_max_line_len_loop(js, 0, al_len(js), 0),
                                MxTs = xar_st_max_line_len_loop(ts, 0, al_len(ts), 0),
                                MxRs = xar_st_max_line_len_loop(rs, 0, al_len(rs), 0),
                                MxGo = xar_st_max_line_len_loop(go, 0, al_len(go), 0),
                                MxEr = xar_st_max_line_len_loop(er, 0, al_len(er), 0),
                                GoClean = xar_st_m_chk(
                                    go,
                                    [a__has(
                                        "if __xar_v, ok := __xar_m.(Some[int64]); ok",
                                        "if __xar_v, ok := __xar_m.(JitReq); ok",
                                        "if _, ok := __xar_m.(Some[any]); ok {\n\t\tif false {"
                                    ), a__no("func() bool { _, ok :=", "&& func(")]
                                ),
                                JsClean = xar_st_m_chk(js, [a__has("const replyPid = __xar_m.replyPid;"), a__no("&& ((replyPid")]),
                                PyClean = case al_truthy(xar_str_contains_p(py, "\n            (a > 0) and\n")) of
                                    true ->
                                        (xar_wrap_py_cond("(a) and\n(b)") =:= "(\n    (a) and\n    (b)\n)");
                                    false -> nil
                                end,
                                LensOk = ((MxPy =< 125) andalso (MxRs =< 125) andalso (MxGo =< 105) andalso (MxEr =< 175)),
                                Ok = case al_truthy('py-ok') of
                                    true ->
                                        case al_truthy('js-ok') of
                                            true ->
                                                case al_truthy(GoOk) of
                                                    true ->
                                                        case al_truthy('er-ok') of
                                                            true ->
                                                                case al_truthy(GoClean) of
                                                                    true ->
                                                                        case al_truthy(JsClean) of
                                                                            true ->
                                                                                case al_truthy(PyClean) of true -> LensOk; false -> nil end;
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
                                xar_st_report(
                                    "readable-multiline",
                                    Ok,
                                    ("py=" ++ al_str(MxPy) ++ " js=" ++ al_str(MxJs) ++ " ts=" ++ al_str(MxTs) ++ " rs=" ++ al_str(MxRs) ++ " go=" ++ al_str(MxGo) ++ " erl=" ++ al_str(MxEr) ++ " syn=" ++ xar_okstr('py-ok', 'py-err') ++ "/" ++ xar_okstr('js-ok', 'js-err') ++ "/" ++ xar_okstr(GoOk, GoErr) ++ "/" ++ xar_okstr('er-ok', 'er-err') ++ " clean=" ++ xar_st_m_tf(GoClean) ++ "/" ++ xar_st_m_tf(JsClean) ++ "/" ++ xar_st_m_tf(PyClean))
                                )
                            end]
                        )
                    end
                )]
            )
    end.

%% Verify improper `case` key lists raise a clean error (never uncaught `Expected pair`) across all 6
%% non-compact targets.
% !caps: !try
xar_st_r17_improper_case_ok(Forms, Langs) ->
    case (Langs =:= nil orelse Langs =:= []) of
        true -> true;
        false ->
            Lg = al_car(Langs),
            Tr = al_try(fun() -> xar_render_program(Forms, Lg, nil) end),
            case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso
                (al_at(Tr, 0) =:= err) andalso
                al_truthy(xar_str_contains_p(al_str(al_at(Tr, 1)), "proper list"))) of
                true -> xar_st_r17_improper_case_ok(Forms, al_cdr(Langs));
                false -> nil
            end
    end.

%% Validate an Erlang rendered string by writing it to `alien_mod.erl`, running `erlc`, and cleaning up.
% !caps: (!io !fs !exec)
xar_st_check_erl_str(Td, SrcErl) ->
    xar_st_m_with_val(Td, (ok(err, "alien_mod.erl", SrcErl, "erl"))(), [{values, ok, err}]).

%% Check R1..R9 renderer regressions across Py/JS/TS/Rust/Go/Erlang with live tool validation.
% !caps: (!io !fs !exec !try)
xar_st_neon_r1_r9(Td) ->
    SR1 = "(def main () (let ((x 1)) x) (let ((x 2)) x))\n",
    SR2 = "(defmacro m-qq (x) ``(+ ,,x 1))\n(defmacro m-bad-th () `(->>))\n(def main () 42)\n",
    SR2Rs = "(newtype Score i64)\n(def main () 42)\n",
    SR3 = ("(module adt.core\n" ++ "  (export Option None Some unwrap-or)\n" ++ "  (data (Option a) (None) (Some (val a)))\n" ++ "  (def unwrap-or ((o (Option i64)) (d i64)) -> i64 (match o (None d) ((Some v) v))))\n" ++ "(import adt.core :as adt)\n" ++ "(def main () (adt/unwrap-or (adt/Some 7) 0))\n"),
    SR456 = ("(struct ri22b (p i64) (q i64))\n" ++ "(struct Pair2 (a-1 i64) (a1 i64))\n" ++ "(def f (x y) (match (list x y) ((list a b) :when (eq a (not b)) 1) (_ 0)))\n" ++ "(def main () (let ((p (make-pair2 10 20))) (list (f t nil) (ri22b-p (make-ri22b 42 7)) (pair2-a-1 p) (pair2-a1 p))))\n"),
    SR7 = "(def f (x) (match x (_ 2) (\"a\" 1)))\n(def main () (f \"a\"))\n",
    SR8 = "(def main () (let ((v (f64-vec-from-list (list 1.5 2.5)))) (list (f64-vec-len v) (f64-vec-ref v 1))))\n",
    SR9 = ("(def sum-all (a &rest xs) (cons a xs))\n" ++ "(defmacro m-var (&rest xs) `(list ,@xs))\n" ++ "(def main () (list (sum-all 1 2 3) (m-var 4 5 6)))\n"),
    P1 = xar_parse_lisp(SR1),
    P2 = xar_parse_lisp(SR2),
    P2r = xar_parse_lisp(SR2Rs),
    P3 = xar_parse_lisp(SR3),
    P456 = xar_parse_lisp(SR456),
    P7 = xar_parse_lisp(SR7),
    P8 = xar_parse_lisp(SR8),
    P9 = xar_parse_lisp(SR9),
    case (al_null(al_car(P1)) orelse
        al_null(al_car(P2)) orelse
        al_null(al_car(P2r)) orelse
        al_null(al_car(P3)) orelse
        al_null(al_car(P456)) orelse
        al_null(al_car(P7)) orelse
        al_null(al_car(P8)) orelse
        al_null(al_car(P9))) of
        true -> {values, nil, "parse error in r1-r9 fixtures"};
        false ->
            xar_st_m_render(
                al_cdr(P1),
                (r1_js("js"))(r1_ts("ts"), r1_go("go")),
                [begin
                    R2Erl = xar_st_m_r(al_cdr(P2), "erl", nil),
                    R2Rs = xar_st_m_r(al_cdr(P2r), "rust", nil),
                    R2Go = xar_st_m_r(al_cdr(P2), "go", nil),
                    R3Ts = xar_st_m_rs(SR3, al_cdr(P3), "ts", nil),
                    R456Erl = xar_st_m_rs(SR456, al_cdr(P456), "erl", nil),
                    R7Py = xar_st_m_r(al_cdr(P7), "py", nil),
                    xar_st_m_render(
                        al_cdr(P8),
                        (r8_py("py"))(r8_js("js"), r8_go("go"), r8_erl("erl")),
                        [xar_st_m_render(
                            al_cdr(P9),
                            (r9_py("py"))(r9_go("go"), r9_erl("erl")),
                            [begin
                                FR1js = xar_path_join(Td, "r1.js"),
                                FR1ts = xar_path_join(Td, "r1.ts"),
                                FR1go = xar_path_join(Td, "r1.go"),
                                FR3ts = xar_path_join(Td, "r3.ts"),
                                write_file(FR1js, 'r1-js'),
                                write_file(FR1ts, 'r1-ts'),
                                write_file(FR1go, 'r1-go'),
                                write_file(FR3ts, R3Ts),
                                {values, Ok1j, E1j} = xar_validate_js(FR1js),
                                {values, Ok1t, E1t} = xar_validate_ts(FR1ts),
                                {values, Ok1g, E1g} = xar_validate_go(FR1go),
                                {values, Ok2e, E2e} = xar_st_check_erl_str(Td, R2Erl),
                                {values, Ok3t, E3t} = xar_validate_ts(FR3ts),
                                {values, Ok456, E456} = xar_st_check_erl_str(Td, R456Erl),
                                {values, Ok8e, E8e} = xar_st_check_erl_str(Td, 'r8-erl'),
                                {values, Ok9e, E9e} = xar_st_check_erl_str(Td, 'r9-erl'),
                                xar_safe_unlink(FR1js),
                                xar_safe_unlink(FR1ts),
                                xar_safe_unlink(FR1go),
                                xar_safe_unlink(FR3ts),
                                Ok7 = xar_st_run_py(Td, "r7 wildcard", R7Py, "print(main())", "2"),
                                Ok8p = xar_st_run_py(Td, "r8 f64-vec py", 'r8-py', "print(main())", "[2, 2.5]"),
                                Nodeb = xar_which_cached("node", Td),
                                Jr8 = case (Nodeb =:= "") of
                                    true ->
                                        xar_skip("node", "r8 f64-vec js", (Td ++ "/x")),
                                        [0, "2,2.5", ""];
                                    false -> sys_exec([Nodeb, "-"], ('r8-js' ++ "\nconsole.log(main().map(String).join(','));\n"))
                                end,
                                Ok8j = ((al_car(Jr8) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr8))) =:= "2,2.5")),
                                TxtOk = case al_truthy(xar_str_contains_p(R2Rs, "pub fn al_toplevel()")) of
                                    true ->
                                        case al_truthy(xar_str_contains_p(R2Erl, "[quasiquote, ['+', [unquote, X], 1]]")) of
                                            true ->
                                                case al_truthy(xar_str_contains_p(R2Go, "alList(alSym(\"unquote\"), alUnquote(x))")) of
                                                    true ->
                                                        case al_truthy(xar_st_m_chk(
                                                            R3Ts,
                                                            [a__has("adt.core.unwrapOr(adt.core.Some(7n), 0n)"), a__no("import adt = adt.core;")]
                                                        )) of
                                                            true ->
                                                                case al_truthy(xar_st_m_chk(R456Erl, [a__has("make_pair2(A1, A1_1)"), a__no("ri22b_p(X)")])) of
                                                                    true ->
                                                                        case al_truthy(xar_str_contains_p('r8-go', "alVecFromList(")) of
                                                                            true ->
                                                                                case al_truthy(xar_has_all('r9-py', "def sum_all(a, *xs):", "def m_var(*xs):")) of
                                                                                    true ->
                                                                                        case al_truthy(xar_has_all('r9-go', "func sumAll(a any, xs ...any) any", "func mVar(xs ...any) any")) of
                                                                                            true ->
                                                                                                xar_has_all('r9-erl', "sum_all(1, [2, 3])", "m_var([4, 5, 6])");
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
                                AllOk = case al_truthy(Ok1j) of
                                    true ->
                                        case al_truthy(Ok1t) of
                                            true ->
                                                case al_truthy(Ok1g) of
                                                    true ->
                                                        case al_truthy(Ok2e) of
                                                            true ->
                                                                case al_truthy(Ok3t) of
                                                                    true ->
                                                                        case al_truthy(Ok456) of
                                                                            true ->
                                                                                case al_truthy(Ok8e) of
                                                                                    true ->
                                                                                        case al_truthy(Ok9e) of
                                                                                            true ->
                                                                                                case al_truthy(Ok7) of
                                                                                                    true ->
                                                                                                        case al_truthy(Ok8p) of
                                                                                                            true ->
                                                                                                                case al_truthy(Ok8j) of true -> TxtOk; false -> nil end;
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
                                {values, AllOk, case al_truthy(AllOk) of
                                true -> "";
                                false -> ("r1-r9[1j=" ++ xar_okstr(Ok1j, E1j) ++ " 1t=" ++ xar_okstr(Ok1t, E1t) ++ " 1g=" ++ xar_okstr(Ok1g, E1g) ++ " 2e=" ++ xar_okstr(Ok2e, E2e) ++ " 3t=" ++ xar_okstr(Ok3t, E3t) ++ " 456=" ++ xar_okstr(Ok456, E456) ++ " 8e=" ++ xar_okstr(Ok8e, E8e) ++ " 9e=" ++ xar_okstr(Ok9e, E9e) ++ xar_st_m_flags([("7")(Ok7), ("8p")(Ok8p), ("8j")(Ok8j), ("txt")(TxtOk)]) ++ "]")
                            end}
                            end]
                        )]
                    )
                end]
            )
    end.

%% Compile and execute an Erlang rendered module via `erlc` + `erl -noshell`, checking output equals
%% `want` (reporting `[SKIP]` when `erlc` or `erl` is absent).
% !caps: (!io !fs !exec)
xar_st_run_erl(Td, Label, SrcErl, EvalExpr, Want) ->
    Erlc = xar_which_cached("erlc", Td),
    Erl = xar_which("erl"),
    case (Erlc =:= "") of
        true -> xar_skip("erlc", Label, (Td ++ "/x")),
        true;
        false -> case (Erl =:= "") of
            true -> xar_skip("erl", Label, (Td ++ "/x")),
            true;
            false -> Ep = xar_path_join(Td, "alien_mod.erl"),
            write_file(Ep, SrcErl),
            Cr = sys_exec([Erlc, "-o", Td, Ep], ""),
            xar_safe_unlink(Ep),
            case (not (al_car(Cr) =:= 0)) of
                true ->
                    xar_safe_unlink(xar_path_join(Td, "alien_mod.beam")),
                    nil;
                false ->
                    Rr = sys_exec(
                        [Erl, "-noshell", "-pa", Td, "-eval", ("io:format(\"~p~n\", [" ++ EvalExpr ++ "]), halt(0).")],
                        ""
                    ),
                    xar_safe_unlink(xar_path_join(Td, "alien_mod.beam")),
                    ((al_car(Rr) =:= 0) andalso (xar_trim(al_car(al_cdr(Rr))) =:= Want))
            end
        end
    end.

%% Build a repeated ASCII string of length `n` for testing >255-byte Erlang atom truncation.
xar_st_repeat_a(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> xar_st_repeat_a(al_wrap((N - 1)), al_cons("a", Acc))
    end.

%% Check R10..R17 renderer regressions across Py/JS/TS/Go/Erlang/compact with live tool validation.
% !caps: (!io !fs !exec !try)
xar_st_neon_r10_r17(Td) ->
    LongNm = xar_st_repeat_a(300, nil),
    HugeInt = "179769313486231580793728971405303415079934132710037826936173778980444968292764750946649017977587207096330286416692887910946555547851940402630657488671505820681908902000708383676273854845817711531764475730270069855571366959622842914819860834936475292719074168444365510704342711559699508093042880177904174497792",
    SR10 = ("(def " ++ LongNm ++ " (x) x)\n" ++ "(def main () (list (f64 " ++ HugeInt ++ ") (f64 -" ++ HugeInt ++ ") (" ++ LongNm ++ " 1)))\n"),
    SR11 = "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) (+ x 1))))\n",
    SR12Py = (";; doc" ++ bytes_byte(0) ++ "nul\n(def main () 42)\n"),
    SR12Erl = (";; bad " ++ bytes_byte(255) ++ bytes_byte(254) ++ bytes_byte(0) ++ "\n(def main () 42)\n"),
    SR13 = "(data (GBox a) (GBox (v a)))\n(def unwrap ((g (GBox i64))) -> i64 (match g ((GBox x) x)))\n(def main () (unwrap (GBox 9)))\n",
    SR14 = "(def id-any ((x any)) -> any x)\n(def id-pid ((p pid)) -> pid p)\n(def main () (list (f64/ 1.0 0.0) (id-any 7)))\n",
    SR15 = "(def f (x) (match x ('(1 2) \"list\") ('#(3 4) \"vec\") (_ \"miss\")))\n(def main () (list (f '(1 2)) (f '#(3 4)) (f '(1 3))))\n",
    SR16 = "(def mk (t) (cons 1 t))\n(def main () (list (fxshl 1 64) (fxshr 16 66) (match (mk nil) ((list a) a) (_ -1))))\n",
    SR17Cmp = "(defun f (x) (string-append x \"!\"))\n",
    SR17Bad = "(def main () (case 1 ((1 . 2) 3)))\n",
    P10 = xar_parse_lisp(SR10),
    P11 = xar_parse_lisp(SR11),
    P12p = xar_parse_lisp(SR12Py),
    P12e = xar_parse_lisp(SR12Erl),
    P13 = xar_parse_lisp(SR13),
    P14 = xar_parse_lisp(SR14),
    P15 = xar_parse_lisp(SR15),
    P16 = xar_parse_lisp(SR16),
    P17c = xar_parse_lisp(SR17Cmp),
    P17b = xar_parse_lisp(SR17Bad),
    case (al_null(al_car(P10)) orelse
        al_null(al_car(P11)) orelse
        al_null(al_car(P12p)) orelse
        al_null(al_car(P12e)) orelse
        al_null(al_car(P13)) orelse
        al_null(al_car(P14)) orelse
        al_null(al_car(P15)) orelse
        al_null(al_car(P16)) orelse
        al_null(al_car(P17c)) orelse
        al_null(al_car(P17b))) of
        true -> {values, nil, "parse error in r10-r17 fixtures"};
        false ->
            R10Erl = xar_st_m_r(al_cdr(P10), "erl", nil),
            R11Go = xar_st_m_rgo(SR11, al_cdr(P11), nil),
            R12Py = xar_st_m_rs(SR12Py, al_cdr(P12p), "py", nil),
            R12Erl = xar_st_m_rs(SR12Erl, al_cdr(P12e), "erl", nil),
            xar_st_m_render_src(
                SR13,
                al_cdr(P13),
                (r13_py("py"))(r13_go(':go')),
                [begin
                    R14Py = xar_st_m_r(al_cdr(P14), "py", nil),
                    R15Js = xar_st_m_r(al_cdr(P15), "js", nil),
                    xar_st_m_render(
                        al_cdr(P16),
                        (r16_go("go"))(r16_erl("erl")),
                        [begin
                            R17Out = xar_st_m_rcmp_src(SR17Cmp, al_cdr(P17c), al_put(#{}, "annotate", true)),
                            F11 = xar_path_join(Td, "r11.go"),
                            F12p = xar_path_join(Td, "r12.py"),
                            F13g = xar_path_join(Td, "r13.go"),
                            F16g = xar_path_join(Td, "r16.go"),
                            write_file(F11, R11Go),
                            write_file(F12p, R12Py),
                            write_file(F13g, 'r13-go'),
                            write_file(F16g, 'r16-go'),
                            {values, Ok10, E10} = xar_st_check_erl_str(Td, R10Erl),
                            {values, Ok11, E11} = xar_validate_go(F11),
                            {values, Ok12p, E12p} = xar_validate_py(F12p),
                            {values, Ok12e, E12e} = xar_st_check_erl_str(Td, R12Erl),
                            {values, Ok13g, E13g} = xar_validate_go(F13g),
                            {values, Ok16g, E16g} = xar_validate_go(F16g),
                            {values, Ok16e, E16e} = xar_st_check_erl_str(Td, 'r16-erl'),
                            xar_safe_unlink(F11),
                            xar_safe_unlink(F12p),
                            xar_safe_unlink(F13g),
                            xar_safe_unlink(F16g),
                            Ok10r = xar_st_run_erl(Td, "r10 erl huge f64", R10Erl, "alien_mod:main()", "[al_inf,al_neg_inf,1]"),
                            Ok13p = xar_st_run_py(Td, "r13 py gbox", 'r13-py', "print(main())", "9"),
                            Ok14p = xar_st_run_py(Td, "r14 py f64div", R14Py, "print(main())", "[inf, 7]"),
                            Nodeb = xar_which_cached("node", Td),
                            Jr15 = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "r15 js quote match", (Td ++ "/x")),
                                    [0, "list,vec,miss", ""];
                                false -> sys_exec([Nodeb, "-"], (R15Js ++ "\nconsole.log(main().join(','));\n"))
                            end,
                            Ok15j = ((al_car(Jr15) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr15))) =:= "list,vec,miss")),
                            Ok17b = xar_st_r17_improper_case_ok(al_cdr(P17b), ["py", "js", "ts", "rust", "go", "erl"]),
                            TxtOk = case al_truthy(xar_has_all(R10Erl, "al_f64(", "error:badarg ->", "_h")) of
                                true ->
                                    case al_truthy(xar_has_all(
                                        R11Go,
                                        "if __xar_v, ok := __xar_m.(Va); ok",
                                        "if __xar_v, ok := __xar_m.(Vb); ok",
                                        "x := __xar_v.V"
                                    )) of
                                        true ->
                                            case (bytes_find_byte(R12Py, 0, 0) < 0) of
                                                true ->
                                                    case (not al_truthy(xar_str_contains_p('r13-py', "GBox = GBox[A]"))) of
                                                        true ->
                                                            case al_truthy(xar_st_m_chk('r13-go', [a__has("GBox[int64]{V: 9}"), a__no("type GBox[A any] interface")])) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(R14Py, "from __future__ import annotations", "al_div(1.0, 0.0)")) of
                                                                        true ->
                                                                            case al_truthy(xar_str_contains_p(R15Js, "al_equal(")) of
                                                                                true ->
                                                                                    case al_truthy(xar_str_contains_p('r16-go', "alShl(1, 64)")) of
                                                                                        true ->
                                                                                            case al_truthy(xar_has_all('r16-erl', "(64 band 63)", "al_cons(1, T)")) of
                                                                                                true ->
                                                                                                    xar_has_all(R17Out, "; Alien: (defun f (x)", "(def f (x) (cat x \"!\"))");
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
                            AllOk = case al_truthy(Ok10) of
                                true ->
                                    case al_truthy(Ok10r) of
                                        true ->
                                            case al_truthy(Ok11) of
                                                true ->
                                                    case al_truthy(Ok12p) of
                                                        true ->
                                                            case al_truthy(Ok12e) of
                                                                true ->
                                                                    case al_truthy(Ok13g) of
                                                                        true ->
                                                                            case al_truthy(Ok16g) of
                                                                                true ->
                                                                                    case al_truthy(Ok16e) of
                                                                                        true ->
                                                                                            case al_truthy(Ok13p) of
                                                                                                true ->
                                                                                                    case al_truthy(Ok14p) of
                                                                                                        true ->
                                                                                                            case al_truthy(Ok15j) of
                                                                                                                true ->
                                                                                                                    case al_truthy(Ok17b) of true -> TxtOk; false -> nil end;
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
                            {values, AllOk, case al_truthy(AllOk) of
                            true -> "";
                            false -> ("r10-r17[10=" ++ xar_okstr(Ok10, E10) ++ " 10r=" ++ xar_st_m_tf(Ok10r) ++ " 11=" ++ xar_okstr(Ok11, E11) ++ " 12p=" ++ xar_okstr(Ok12p, E12p) ++ " 12e=" ++ xar_okstr(Ok12e, E12e) ++ " 13g=" ++ xar_okstr(Ok13g, E13g) ++ " 16g=" ++ xar_okstr(Ok16g, E16g) ++ " 16e=" ++ xar_okstr(Ok16e, E16e) ++ xar_st_m_flags([("13p")(Ok13p), ("14p")(Ok14p), ("15j")(Ok15j), ("17b")(Ok17b), ("txt")(TxtOk)]) ++ "]")
                        end}
                        end]
                    )
                end]
            )
    end.

%% Regression suite covering all 17 renderer audit findings (R1 through R17) across Py/JS/TS/Rust/Go/Erlang/compact.
% !caps: (!io !fs !exec !try)
xar_st_neon_r1_r17(Td) ->
    {values, Ok1, Err1} = xar_st_neon_r1_r9(Td),
    {values, Ok2, Err2} = xar_st_neon_r10_r17(Td),
    Ok = case al_truthy(Ok1) of true -> Ok2; false -> nil end,
    xar_st_report(
        "neon-r1-r17",
        Ok,
        case al_truthy(Ok) of
            true -> "R1-R17 block scoping, qq/macros/rust-top, TS ns-alias, Erl guards/structs/atoms/f64/cons, Py wild/f64/ann, f64-vec, &rest, Go or-binds/GBox, NUL/UTF-8, JS quote-match, shift mask, compact --annotate & case error ok";
            false -> (Err1 ++ " " ++ Err2)
        end
    ).

%% Repeat a single-byte string `ch` `n` times for constructing long/non-UTF-8 Erlang atom fixtures.
xar_st_repeat_byte(Ch, N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> xar_st_repeat_byte(Ch, al_wrap((N - 1)), al_cons(Ch, Acc))
    end.

%% Verify adversarial review findings H1..H6 (bound `t`, TS tags/imports, multi-variant ADTs, Erlang
%% struct raw-field helpers and non-UTF-8 atom cap, Rust `||` -> `_wild`).
% !caps: (!io !fs !exec !try)
xar_st_neon_adv_h1_h6(Td) ->
    SH1 = ("(def f1 (t) (if t 1 2))\n" ++ "(def f2 (t) (list (and t 99) (or t 99) (not t)))\n" ++ "(def f3 (t) (cond (nil 1) (t 2)))\n" ++ "(def f4 (t) (match t (x :when t 1) (_ 0)))\n" ++ "(def main () (list (f1 nil) (f1 0) (f1 5) (f2 nil) (f2 0) (f2 5) (f3 nil) (f3 5) (f4 nil) (f4 5)))\n"),
    SH2a = ("(module a.b (export Option None Some) (data (Option u) (None) (Some (val u))))\n" ++ "(import a.b :as a)\n" ++ "(def use-opt ((o (a/Option i64))) -> i64 (match o (a/None 0) ((a/Some v) v)))\n" ++ "(def main () (list (use-opt (a/Some 7)) (use-opt (a/None))))\n"),
    SH2b = "(module a.b (export f) (def f () 1))\n(import ext.pkg :as a)\n(def main () (+ (a.b/f) (a/g)))\n",
    SH2c = "(module m1 (import ext.foo :as s) (def f () (s/a)))\n(module m2 (import ext.bar :as s) (def g () (s/b)))\n",
    SH3 = ("(data (GBox a) (GBox (v a)) (GEmpty))\n" ++ "(data Box (Box (v i64)) (Empty))\n" ++ "(def ug ((g (GBox i64))) -> i64 (match g ((GBox x) x) (GEmpty 0)))\n" ++ "(def ub ((b Box)) -> i64 (match b ((Box x) x) (Empty 0)))\n" ++ "(def main () (list (list (ug (GBox 9)) (ug (GEmpty))) (list (ub (Box 9)) (ub (Empty)))))\n"),
    LongS = xar_st_repeat_byte("a", 260, nil),
    SH4 = ("(struct Pair3 (a-1 i64) (a1 i64) (a_1 i64))\n" ++ "(struct " ++ LongS ++ "rec (" ++ LongS ++ "fld i64))\n" ++ "(def main () (let ((v (make-pair3 1 2 3)) (w (make-" ++ LongS ++ "rec 7)))" ++ " (list (pair3-a-1 v) (pair3-a1 v) (pair3-a_1 v) (" ++ LongS ++ "rec-" ++ LongS ++ "fld w))))\n"),
    SH5 = ("(def main () '|" ++ xar_st_repeat_byte(bytes_byte(255), 130, nil) ++ "|)\n"),
    SH6 = "(def || (x) (+ x 4))\n(def main () (|| 0))\n",
    Ph1 = xar_parse_lisp(SH1),
    Ph2a = xar_parse_lisp(SH2a),
    Ph2b = xar_parse_lisp(SH2b),
    Ph2c = xar_parse_lisp(SH2c),
    Ph3 = xar_parse_lisp(SH3),
    Ph4 = xar_parse_lisp(SH4),
    Ph5 = xar_parse_lisp(SH5),
    Ph6 = xar_parse_lisp(SH6),
    case (al_null(al_car(Ph1)) orelse
        al_null(al_car(Ph2a)) orelse
        al_null(al_car(Ph2b)) orelse
        al_null(al_car(Ph2c)) orelse
        al_null(al_car(Ph3)) orelse
        al_null(al_car(Ph4)) orelse
        al_null(al_car(Ph5)) orelse
        al_null(al_car(Ph6))) of
        true -> {values, nil, "parse error in adv h1-h6"};
        false ->
            xar_st_m_render(
                al_cdr(Ph1),
                (h1_py("py"))(h1_js("js"), h1_go("go"), h1_erl("erl")),
                [begin
                    H2aTs = xar_st_m_rs(SH2a, al_cdr(Ph2a), "ts", nil),
                    H2bTs = xar_st_m_rs(SH2b, al_cdr(Ph2b), "ts", nil),
                    H2cTs = xar_st_m_rs(SH2c, al_cdr(Ph2c), "ts", nil),
                    xar_st_m_render_src(
                        SH3,
                        al_cdr(Ph3),
                        (h3_py("py"))(h3_go(':go')),
                        [begin
                            H4Erl = xar_st_m_r(al_cdr(Ph4), "erl", nil),
                            H5Erl = xar_st_m_r(al_cdr(Ph5), "erl", nil),
                            H6Rs = xar_st_m_r(al_cdr(Ph6), "rust", nil),
                            FH1j = xar_path_join(Td, "h1.js"),
                            FH2a = xar_path_join(Td, "h2a.ts"),
                            FH2b = xar_path_join(Td, "h2b.ts"),
                            FH2c = xar_path_join(Td, "h2c.ts"),
                            FH3g = xar_path_join(Td, "h3.go"),
                            write_file(FH1j, 'h1-js'),
                            write_file(FH2a, H2aTs),
                            write_file(FH2b, H2bTs),
                            write_file(FH2c, H2cTs),
                            write_file(FH3g, 'h3-go'),
                            {values, Ok1j, E1j} = xar_validate_js(FH1j),
                            {values, Ok1e, E1e} = xar_st_check_erl_str(Td, 'h1-erl'),
                            {values, Ok2a, E2a} = xar_validate_ts(FH2a),
                            {values, Ok2b, E2b} = xar_validate_ts(FH2b),
                            {values, Ok2c, E2c} = xar_validate_ts(FH2c),
                            {values, Ok3g, E3g} = xar_validate_go(FH3g),
                            {values, Ok4e, E4e} = xar_st_check_erl_str(Td, H4Erl),
                            {values, Ok5e, E5e} = xar_st_check_erl_str(Td, H5Erl),
                            xar_safe_unlink(FH1j),
                            xar_safe_unlink(FH2a),
                            xar_safe_unlink(FH2b),
                            xar_safe_unlink(FH2c),
                            xar_safe_unlink(FH3g),
                            Ok1p = xar_st_run_py(
                                Td,
                                "h1 bound t py",
                                'h1-py',
                                "print(main())",
                                "[2, 1, 1, [None, 99, True], [99, 0, None], [99, 5, None], None, 2, 0, 1]"
                            ),
                            Ok3p = xar_st_run_py(Td, "h3 multi-variant py", 'h3-py', "print(main())", "[[9, 0], [9, 0]]"),
                            TxtOk = case al_truthy(xar_has_all('h1-go', "alTruthy(t)", "alAnd(t,", "alOr(t,")) of
                                true ->
                                    case al_truthy(xar_has_all('h1-erl', "al_truthy(T)", "when ((T =/= nil) andalso (T =/= false))")) of
                                        true ->
                                            case al_truthy(xar_st_m_chk(H2aTs, [a__has("tag === \"None\"", "tag === \"Some\""), a__no("tag === \"a.b.")])) of
                                                true ->
                                                    case al_truthy(xar_has_all(H2bTs, "import * as a_2 from \"./ext/pkg\";", "a_2.g()")) of
                                                        true ->
                                                            case al_truthy(xar_has_all(
                                                                H2cTs,
                                                                "import * as s from \"./ext/foo\";",
                                                                "import * as s_2 from \"./ext/bar\";",
                                                                "s_2.b()"
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(
                                                                        'h3-go',
                                                                        "type GBoxVariant[A any] struct",
                                                                        "GBoxVariant[int64]{V: 9}",
                                                                        "GEmpty[int64]{}",
                                                                        "type BoxVariant struct",
                                                                        "BoxVariant{V: 9}"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xar_has_all(H4Erl, "pair3_a_1(#pair3{a_1 = Val})", "pair3_a_1_2(#pair3{a_1_2 = Val})")) of
                                                                                true ->
                                                                                    xar_st_m_chk(H6Rs, [a__has("pub fn _wild(", "_wild(0)"), a__no("pub fn _(")]);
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
                            AllOk = case al_truthy(Ok1j) of
                                true ->
                                    case al_truthy(Ok1e) of
                                        true ->
                                            case al_truthy(Ok2a) of
                                                true ->
                                                    case al_truthy(Ok2b) of
                                                        true ->
                                                            case al_truthy(Ok2c) of
                                                                true ->
                                                                    case al_truthy(Ok3g) of
                                                                        true ->
                                                                            case al_truthy(Ok4e) of
                                                                                true ->
                                                                                    case al_truthy(Ok5e) of
                                                                                        true ->
                                                                                            case al_truthy(Ok1p) of
                                                                                                true ->
                                                                                                    case al_truthy(Ok3p) of true -> TxtOk; false -> nil end;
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
                            {values, AllOk, case al_truthy(AllOk) of
                            true -> "";
                            false -> ("h1-h6[1j=" ++ xar_okstr(Ok1j, E1j) ++ " 1e=" ++ xar_okstr(Ok1e, E1e) ++ " 2a=" ++ xar_okstr(Ok2a, E2a) ++ " 2b=" ++ xar_okstr(Ok2b, E2b) ++ " 2c=" ++ xar_okstr(Ok2c, E2c) ++ " 3g=" ++ xar_okstr(Ok3g, E3g) ++ " 4e=" ++ xar_okstr(Ok4e, E4e) ++ " 5e=" ++ xar_okstr(Ok5e, E5e) ++ xar_st_m_flags([("1p")(Ok1p), ("3p")(Ok3p), ("txt")(TxtOk)]) ++ "]")
                        end}
                        end]
                    )
                end]
            )
    end.

%% Verify adversarial review findings M1..M4 and L1..L2 (top/mod JS/TS let blocks, Python int f64/,
%% Go negative/63 shift helpers, Go typed guard IIFE, Go vec-sum, Python param-only annotations).
% !caps: (!io !fs !exec !try)
xar_st_neon_adv_m1_l2(Td) ->
    SM1 = "(let ((a 1)) a)\n(let ((a 2)) a)\n(module foo (let ((a 1)) a) (let ((a 2)) a))\n(def main () 0)\n",
    SM2 = "(def main () (list (f64/ 7 2) (f64/ 1 0) (f64/ -1 0) (f64/ 0 0)))\n",
    SM3 = "(def main () (list (fxshl 1 -1) (fxshl 1 63) (fxshl 1 64) (fxshr -16 -62)))\n",
    SM4 = "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) :when (> x 0) (+ x 1)) (_ 0)))\n",
    SL1 = "(def main () (list (f64-vec-sum (f64-vec-from-list (list 1.5 2.5))) (i64-vec-sum (i64-vec-from-list (list 3 4)))))\n",
    SL2 = "(def f ((x Foo)) x)\n(def main () (f 7))\n",
    Pm1 = xar_parse_lisp(SM1),
    Pm2 = xar_parse_lisp(SM2),
    Pm3 = xar_parse_lisp(SM3),
    Pm4 = xar_parse_lisp(SM4),
    Pl1 = xar_parse_lisp(SL1),
    Pl2 = xar_parse_lisp(SL2),
    case (al_null(al_car(Pm1)) orelse
        al_null(al_car(Pm2)) orelse
        al_null(al_car(Pm3)) orelse
        al_null(al_car(Pm4)) orelse
        al_null(al_car(Pl1)) orelse
        al_null(al_car(Pl2))) of
        true -> {values, nil, "parse error in adv m1-l2"};
        false ->
            xar_st_m_render(
                al_cdr(Pm1),
                (m1_js("js"))(m1_ts("ts")),
                [begin
                    M2Py = xar_st_m_r(al_cdr(Pm2), "py", nil),
                    M3Go = xar_st_m_r(al_cdr(Pm3), "go", nil),
                    M4Go = xar_st_m_rgo(SM4, al_cdr(Pm4), nil),
                    L1Go = xar_st_m_r(al_cdr(Pl1), "go", nil),
                    L2Py = xar_st_m_r(al_cdr(Pl2), "py", nil),
                    xar_st_m_with_val(
                        Td,
                        (ok1j(e1j, "m1.js", 'm1-js', "js"))(ok1t(e1t, "m1.ts", 'm1-ts', "ts"), ok3g(e3g, "m3.go", M3Go, "go"), ok4g(e4g, "m4.go", M4Go, "go"), okl1(el1, "l1.go", L1Go, "go")),
                        [begin
                            Okm2 = xar_st_run_py(
                                Td,
                                "m2 py int f64/",
                                M2Py,
                                "r = main(); print(r[0], r[1], r[2], r[3] != r[3])",
                                "3.5 inf -inf True"
                            ),
                            Okl2 = xar_st_run_py(Td, "l2 py param ann", L2Py, "print(main())", "7"),
                            TxtOk = case al_truthy(xar_has_all(M3Go, "alShl(1, -1)", "alShl(1, 63)", "alShr(-16, -62)")) of
                                true ->
                                    case al_truthy(xar_has_all(
                                        M4Go,
                                        "func() bool { x := __xar_m.(Va).V; _ = x; return (x > 0) }()",
                                        "func() bool { x := __xar_m.(Vb).V; _ = x; return (x > 0) }()"
                                    )) of
                                        true ->
                                            case al_truthy(xar_str_contains_p(L1Go, "alVecSum(")) of
                                                true ->
                                                    xar_str_contains_p(L2Py, "from __future__ import annotations");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            AllOk = case al_truthy(ok1j) of
                                true ->
                                    case al_truthy(ok1t) of
                                        true ->
                                            case al_truthy(ok3g) of
                                                true ->
                                                    case al_truthy(ok4g) of
                                                        true ->
                                                            case al_truthy(okl1) of
                                                                true ->
                                                                    case al_truthy(Okm2) of
                                                                        true ->
                                                                            case al_truthy(Okl2) of true -> TxtOk; false -> nil end;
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
                            {values, AllOk, case al_truthy(AllOk) of
                            true -> "";
                            false -> ("m1-l2[1j=" ++ xar_okstr(ok1j, e1j) ++ " 1t=" ++ xar_okstr(ok1t, e1t) ++ " 3g=" ++ xar_okstr(ok3g, e3g) ++ " 4g=" ++ xar_okstr(ok4g, e4g) ++ " l1=" ++ xar_okstr(okl1, el1) ++ xar_st_m_flags([("m2")(Okm2), ("l2")(Okl2), ("txt")(TxtOk)]) ++ "]")
                        end}
                        end]
                    )
                end]
            )
    end.

%% Verify extra review regressions: TS overlapping `:only` & inline-vs-external alias collision,
%% Go `ret-typed` 2-arg `if` + return-position generic ADT, and Python top-level annotated `let`.
% !caps: (!io !fs !exec !try)
xar_st_neon_adv_extra(Td) ->
    STsOnly = ("(module m1 (import exp.path :only (join dir)) (def f () (join (dir \"a\") \"b\")))\n" ++ "(module m2 (import exp.path :only (join base)) (def g () (join (base \"a\") \"c\")))\n" ++ "(import exp.path :only (join))\n" ++ "(def main () (join \"x\" \"y\"))\n"),
    STsInex = ("(module a.b (export f) (def f () 1))\n" ++ "(import a.b :as s)\n" ++ "(module m1 (import ext.foo :as s) (def g () (s/h)))\n" ++ "(def main () (+ (s/f) (m1/g)))\n"),
    SGoRet = ("(data (GBox a) (GBox (v a)) (GEmpty))\n" ++ "(def pos-only ((x i64)) -> i64 (if (> x 0) x))\n" ++ "(def mk ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) (GEmpty)))\n" ++ "(def mk-bare ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) GEmpty))\n"),
    SPyLet = "(let (((x Foo) 7)) x)\n",
    Pt1 = xar_parse_lisp(STsOnly),
    Pt2 = xar_parse_lisp(STsInex),
    Pg = xar_parse_lisp(SGoRet),
    Pp = xar_parse_lisp(SPyLet),
    case (al_null(al_car(Pt1)) orelse
        al_null(al_car(Pt2)) orelse
        al_null(al_car(Pg)) orelse
        al_null(al_car(Pp))) of
        true -> {values, nil, "parse error in adv extra"};
        false ->
            T1Ts = xar_st_m_rs(STsOnly, al_cdr(Pt1), "ts", nil),
            T2Ts = xar_st_m_rs(STsInex, al_cdr(Pt2), "ts", nil),
            GGo = xar_st_m_rs(SGoRet, al_cdr(Pg), "go", nil),
            PPy = xar_st_m_rs(SPyLet, al_cdr(Pp), "py", nil),
            FT1 = xar_path_join(Td, "ex_t1.ts"),
            FT2 = xar_path_join(Td, "ex_t2.ts"),
            FGo = xar_path_join(Td, "ex_go.go"),
            write_file(FT1, T1Ts),
            write_file(FT2, T2Ts),
            write_file(FGo, GGo),
            {values, Okt1, Et1} = xar_validate_ts(FT1),
            {values, Okt2, Et2} = xar_validate_ts(FT2),
            {values, Okg, Eg} = xar_validate_go(FGo),
            xar_safe_unlink(FT1),
            xar_safe_unlink(FT2),
            xar_safe_unlink(FGo),
            Okp = xar_st_run_py(Td, "py top annotated let", PPy, "print(x)", "7"),
            TxtOk = case al_truthy(xar_st_m_chk(
                T1Ts,
                [a__has("import { join, dir } from \"./exp/path\";", "import { base } from \"./exp/path\";"), a__no("import { join } from")]
            )) of
                true ->
                    case al_truthy(xar_has_all(T2Ts, "import s = a.b;", "import * as s_2 from \"./ext/foo\";", "s_2.h()", "s.f()")) of
                        true ->
                            case al_truthy(xar_st_m_chk(
                                GGo,
                                [a__has("panic(\"non-exhaustive\")", "return GBoxVariant[int64]{V: n}", "return GEmpty[int64]{}"), a__no("return nil")]
                            )) of
                                true ->
                                    xar_str_contains_p(PPy, "from __future__ import annotations");
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            AllOk = case al_truthy(Okt1) of
                true ->
                    case al_truthy(Okt2) of
                        true ->
                            case al_truthy(Okg) of
                                true ->
                                    case al_truthy(Okp) of true -> TxtOk; false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            {values, AllOk, case al_truthy(AllOk) of
    true -> "";
    false -> ("extra[t1=" ++ xar_okstr(Okt1, Et1) ++ " t2=" ++ xar_okstr(Okt2, Et2) ++ " go=" ++ xar_okstr(Okg, Eg) ++ xar_st_m_flags([("py")(Okp), ("txt")(TxtOk)]) ++ "]")
end}
    end.

%% Regression suite covering all adversarial review findings (H1-H6, M1-M4, L1-L2, plus rebase/extra fixes).
% !caps: (!io !fs !exec !try)
xar_st_neon_adv_12(Td) ->
    {values, Ok1, Err1} = xar_st_neon_adv_h1_h6(Td),
    {values, Ok2, Err2} = xar_st_neon_adv_m1_l2(Td),
    {values, Ok3, Err3} = xar_st_neon_adv_extra(Td),
    Ok = case al_truthy(Ok1) of
        true ->
            case al_truthy(Ok2) of true -> Ok3; false -> nil end;
        false -> nil
    end,
    xar_st_report(
        "neon-adv-12",
        Ok,
        case al_truthy(Ok) of
            true -> "H1-H6/M1-M4/L1-L2 + TS :only/inline-alias + Go ret-typed if/ADT + Py top-let annotations ok";
            false -> (Err1 ++ " " ++ Err2 ++ " " ++ Err3)
        end
    ).

%% Render one self-test source across all seven targets, returning the views in
%% py/js/ts/rust/go/erl/compact order so one case can assert on every target at once.
xar_st_render_all7(Src, Forms) ->
    xar_st_m_render_src(
        Src,
        Forms,
        (py("py"))(js("js"), ts("ts"), rs("rust"), go("go"), er("erl"), cp(':cmp-src', nil)),
        [al_vec([py, js, ts, rs, go, er, cp])]
    ).

%% Live-validate the rendered views of one self-test source with python3, node, Node TS stripping,
%% rustc, gofmt and erlc, skipping only the Rust check for sources using unmodelled Rust helpers.
% !caps: (!io !fs !exec !try)
xar_st_validate_all7(Td, Tag, Rv, RustLive) ->
    FPy = xar_path_join(Td, (Tag ++ ".py")),
    FJs = xar_path_join(Td, (Tag ++ ".js")),
    FTs = xar_path_join(Td, (Tag ++ ".ts")),
    FRs = xar_path_join(Td, (Tag ++ ".rs")),
    FGo = xar_path_join(Td, (Tag ++ ".go")),
    write_file(FPy, al_at(Rv, 0)),
    write_file(FJs, al_at(Rv, 1)),
    write_file(FTs, al_at(Rv, 2)),
    write_file(FRs, al_at(Rv, 3)),
    write_file(FGo, al_at(Rv, 4)),
    {values, Okp, Ep} = xar_validate_py(FPy),
    {values, Okj, Ej} = xar_validate_js(FJs),
    {values, Okt, Et} = xar_validate_ts(FTs),
    {values, Okr, Er} = case al_truthy(RustLive) of
        true -> xar_validate_rust(FRs, Td);
        false -> {values, true, "SKIPPED-BY-CASE"}
    end,
    {values, Okg, Eg} = xar_validate_go(FGo),
    {values, Oke, Ee} = xar_st_check_erl_str(Td, al_at(Rv, 5)),
    xar_safe_unlink(FPy),
    xar_safe_unlink(FJs),
    xar_safe_unlink(FTs),
    xar_safe_unlink(FRs),
    xar_safe_unlink(FGo),
    {values, case al_truthy(Okp) of
    true ->
        case al_truthy(Okj) of
            true ->
                case al_truthy(Okt) of
                    true ->
                        case al_truthy(Okr) of
                            true ->
                                case al_truthy(Okg) of true -> Oke; false -> nil end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end;
    false -> nil
end, (Tag ++ ": py=" ++ xar_okstr(Okp, Ep) ++ " js=" ++ xar_okstr(Okj, Ej) ++ " ts=" ++ xar_okstr(Okt, Et) ++ " rs=" ++ xar_okstr(Okr, Er) ++ " go=" ++ xar_okstr(Okg, Eg) ++ " erl=" ++ xar_okstr(Oke, Ee))}.

%% Assert that the rendered views of the bar-escaped slash struct/ADT reproducer name the right
%% struct record, enum and variants on every target (AdvRev-B R1 regression).
xar_st_w8_slash_adt_ok(Rv) ->
    case al_truthy(xar_has_all(al_at(Rv, 0), "class SDivA:", "class VDivA:", "class WDivA:", "DDivA = VDivA | WDivA")) of
        true ->
            case al_truthy(xar_has_all(al_at(Rv, 1), "class SDivA", "tag: \"VDivA\"", "tag: \"WDivA\"")) of
                true ->
                    case al_truthy(xar_has_all(al_at(Rv, 2), "export interface SDivA", "export type DDivA =", "tag: \"WDivA\"")) of
                        true ->
                            case al_truthy(xar_has_all(
                                al_at(Rv, 3),
                                "pub struct SDivA",
                                "pub enum DDivA",
                                "pub fn make_s_div_a",
                                "SDivA { x }",
                                "DDivA::VDivA(y)",
                                "DDivA::WDivA(z)"
                            )) of
                                true ->
                                    case (not al_truthy(xar_str_contains_p(al_at(Rv, 3), "VDivDDivA"))) of
                                        true ->
                                            case (not al_truthy(xar_str_contains_p(al_at(Rv, 3), "SDivA(x)"))) of
                                                true ->
                                                    case al_truthy(xar_has_all(al_at(Rv, 4), "type SDivA struct", "type VDivA struct", "type WDivA struct")) of
                                                        true ->
                                                            case al_truthy(xar_has_all(
                                                                al_at(Rv, 5),
                                                                "-record(s_div_a, {x})",
                                                                "#s_div_a{x = X}",
                                                                "{v_div_a, Y}",
                                                                "{w_div_a, Z}",
                                                                "make_s_div_a(10)"
                                                            )) of
                                                                true ->
                                                                    case (not al_truthy(xar_str_contains_p(al_at(Rv, 5), "#s__a{"))) of
                                                                        true ->
                                                                            case (not al_truthy(xar_str_contains_p(al_at(Rv, 5), "{a, Y}"))) of
                                                                                true ->
                                                                                    xar_has_all(
                                                                                        al_at(Rv, 6),
                                                                                        "(struct |S/a| (x i64))",
                                                                                        "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))",
                                                                                        "(|make-S/a| 10)"
                                                                                    );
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
    end.

%% Assert that top-level slash names coexisting with a same-named `(module m ...)` resolve to the
%% top-level entity while genuine module members keep their module qualification (AdvRev-B R1b).
xar_st_w8_slash_mod_ok(Rv, Rva) ->
    case al_truthy(xar_has_all(al_at(Rv, 0), "class M__MyStruct:", "class MDivS:", "m__foo()")) of
        true ->
            case al_truthy(xar_has_all(al_at(Rv, 3), "pub struct MDivS", "MDivD::MDivV", "m::foo()")) of
                true ->
                    case (not al_truthy(xar_str_contains_p(al_at(Rv, 3), "MDivMDivD"))) of
                        true ->
                            case al_truthy(xar_has_all(al_at(Rv, 5), "-record(m_div_s, {x})", "#m_div_s{x = X}", "{m_div_v, Y}", "m__foo()")) of
                                true ->
                                    case al_truthy(xar_has_all(al_at(Rva, 0), "m_div_s_p(make_m_div_s(5))", "m_div_s_x(make_m_div_s(6))", "m__foo()")) of
                                        true ->
                                            case (not al_truthy(xar_str_contains_p(al_at(Rva, 0), "m__s_x"))) of
                                                true ->
                                                    case al_truthy(xar_has_all(al_at(Rva, 3), "m_div_s_x(make_m_div_s(6))", "m::foo()")) of
                                                        true ->
                                                            case (not al_truthy(xar_str_contains_p(al_at(Rva, 3), "m::s_x"))) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(
                                                                        al_at(Rva, 5),
                                                                        "m_div_s_x(#m_div_s{x = Val}) -> Val.",
                                                                        "m_div_s_x(make_m_div_s(6))",
                                                                        "m__foo()"
                                                                    )) of
                                                                        true ->
                                                                            (not al_truthy(xar_str_contains_p(al_at(Rva, 5), "m__s_x")));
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
    end.

%% Rust `make-<struct>` constructors are synthesized rather than declared, so they must pass through the same
%% injective mangling as source names: two structs differing only in `-` vs `_`, and a user `make_x` def beside
%% `(struct x ...)`, must render as distinct `pub fn`s that `rustc` accepts (W8-Rev-BugTools-Merge R3).
% !caps: (!io !fs !exec !try)
xar_st_w8_ctor_mangle(Td) ->
    S4 = ("(struct a-b (x i64))\n" ++ "(struct a_b (y i64))\n" ++ "(def main () -> i64 42)\n"),
    S5 = ("(struct point (x i64))\n" ++ "(def make_point () -> i64 1)\n" ++ "(def main () -> i64 (make_point))\n"),
    P4 = xar_parse_lisp(S4),
    P5 = xar_parse_lisp(S5),
    case (al_null(al_car(P4)) orelse al_null(al_car(P5))) of
        true -> al_vec([nil, "parse error in w8 ctor-mangle case"]);
        false ->
            R4 = xar_st_m_rs(S4, al_cdr(P4), "rust", nil),
            R5 = xar_st_m_rs(S5, al_cdr(P5), "rust", nil),
            F4 = xar_path_join(Td, "w8_ctor4.rs"),
            F5 = xar_path_join(Td, "w8_ctor5.rs"),
            write_file(F4, R4),
            write_file(F5, R5),
            {values, Ok4, E4} = xar_validate_rust(F4, Td),
            {values, Ok5, E5} = xar_validate_rust(F5, Td),
            xar_safe_unlink(F4),
            xar_safe_unlink(F5),
            NamesOk = case al_truthy(xar_has_all(R4, "pub fn make_a_b(x: i64) -> AB", "pub fn make_a_b_2(y: i64) -> AB2")) of
                true ->
                    xar_has_all(R5, "pub fn make_point_2(x: i64) -> Point", "pub fn make_point() -> i64");
                false -> nil
            end,
            Ok = case al_truthy(Ok4) of
                true ->
                    case al_truthy(Ok5) of true -> NamesOk; false -> nil end;
                false -> nil
            end,
            al_vec([
                Ok,
                (xar_st_m_okstrs([("ctor-dash-underscore")(Ok4, E4), ("ctor-vs-userdef")(Ok5, E5)]) ++ " distinct_names=" ++ xar_st_m_tf(NamesOk))
            ])
    end.

%% Verify bar-escaped slash type/struct names across all 7 targets plus module-qualified types and compact `|->|` return types.
% !caps: (!io !fs !exec !try)
xar_st_w8_bug_render(Td) ->
    S1 = "(type |T/a| (? i64))\n(struct |S/a| (x i64))\n(def main () -> i64 42)\n",
    S1m = ("(module m\n" ++ "  (export MyStruct)\n" ++ "  (struct MyStruct (v i64)))\n" ++ "(import m)\n" ++ "(type |m/a| (? i64))\n" ++ "(def take-s ((s m/MyStruct)) -> i64 1)\n" ++ "(def main () -> i64 42)\n"),
    S2 = ("(type (map-get a) (list a))\n" ++ "(def f ((x (map-get i64))) |->| (map-get i64) x)\n" ++ "(def g () -> (fn ((map-get i64)) (map-get i64))\n" ++ "  (lambda ((x (map-get i64))) |->| (map-get i64) x))\n" ++ "(def main () -> i64 (car (f (list 42))))\n"),
    S3 = ("(struct |S/a| (x i64))\n" ++ "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))\n" ++ "(def f ((s |S/a|) (d |D/a|)) -> i64\n" ++ "  (+ (match s ((|S/a| x) x))\n" ++ "     (match d ((|V/a| y) y) ((|W/a| z) z))))\n" ++ "(def main () -> i64 (f (|make-S/a| 10) (|W/a| 20)))\n"),
    S3m = ("(module m\n" ++ "  (export MyStruct foo)\n" ++ "  (struct MyStruct (v i64))\n" ++ "  (def foo () -> i64 7))\n" ++ "(import m)\n" ++ "(struct |m/s| (x i64))\n" ++ "(data |m/D| (|m/V| (y i64)))\n" ++ "(def use-m ((s |m/s|) (d |m/D|)) -> i64\n" ++ "  (+ (match s ((|m/s| x) x)) (match d ((|m/V| y) y)) (m/foo)))\n" ++ "(def main () -> i64 (use-m (|make-m/s| 1) (|m/V| 3)))\n"),
    S3a = ("(struct |m/s| (x i64))\n" ++ "(module m\n" ++ "  (export foo)\n" ++ "  (def foo () -> i64 7))\n" ++ "(import m)\n" ++ "(def g () -> i64 (if (|m/s-p| (|make-m/s| 5)) (|m/s-x| (|make-m/s| 6)) (m/foo)))\n" ++ "(def main () -> i64 (g))\n"),
    P1 = xar_parse_lisp(S1),
    P1m = xar_parse_lisp(S1m),
    P2 = xar_parse_lisp(S2),
    P3 = xar_parse_lisp(S3),
    P3m = xar_parse_lisp(S3m),
    P3a = xar_parse_lisp(S3a),
    case (al_null(al_car(P1)) orelse
        al_null(al_car(P1m)) orelse
        al_null(al_car(P2)) orelse
        al_null(al_car(P3)) orelse
        al_null(al_car(P3m)) orelse
        al_null(al_car(P3a))) of
        true -> xar_st_report("w8-bug-render", nil, "parse error in w8-bug-render self-test");
        false ->
            xar_st_m_render_src(
                S1,
                al_cdr(P1),
                (r1_py("py"))(r1_js("js"), r1_ts("ts"), r1_rs("rust"), r1_go("go"), r1_er("erl")),
                [xar_st_m_render_src(
                    S1m,
                    al_cdr(P1m),
                    (r1m_py("py"))(r1m_ts("ts"), r1m_rs("rust"), r1m_go("go")),
                    [begin
                        R2Cmp = xar_st_m_rcmp_src(S2, al_cdr(P2), nil),
                        FPy = xar_path_join(Td, "w8_r1.py"),
                        FJs = xar_path_join(Td, "w8_r1.js"),
                        FTs = xar_path_join(Td, "w8_r1.ts"),
                        FRs = xar_path_join(Td, "w8_r1.rs"),
                        FGo = xar_path_join(Td, "w8_r1.go"),
                        FmTs = xar_path_join(Td, "w8_r1m.ts"),
                        FmRs = xar_path_join(Td, "w8_r1m.rs"),
                        FmGo = xar_path_join(Td, "w8_r1m.go"),
                        write_file(FPy, 'r1-py'),
                        write_file(FJs, 'r1-js'),
                        write_file(FTs, 'r1-ts'),
                        write_file(FRs, 'r1-rs'),
                        write_file(FGo, 'r1-go'),
                        write_file(FmTs, 'r1m-ts'),
                        write_file(FmRs, 'r1m-rs'),
                        write_file(FmGo, 'r1m-go'),
                        {values, Okp, Ep} = xar_validate_py(FPy),
                        {values, Okj, Ej} = xar_validate_js(FJs),
                        {values, Okt, Et} = xar_validate_ts(FTs),
                        {values, Okr, Er} = xar_validate_rust(FRs, Td),
                        {values, Okg, Eg} = xar_validate_go(FGo),
                        {values, Oke, Ee} = xar_st_check_erl_str(Td, 'r1-er'),
                        {values, Okmt, Emt} = xar_validate_ts(FmTs),
                        {values, Okmr, Emr} = xar_validate_rust(FmRs, Td),
                        {values, Okmg, Emg} = xar_validate_go(FmGo),
                        xar_safe_unlink(FPy),
                        xar_safe_unlink(FJs),
                        xar_safe_unlink(FTs),
                        xar_safe_unlink(FRs),
                        xar_safe_unlink(FGo),
                        xar_safe_unlink(FmTs),
                        xar_safe_unlink(FmRs),
                        xar_safe_unlink(FmGo),
                        Rv3 = xar_st_render_all7(S3, al_cdr(P3)),
                        Rv3m = xar_st_render_all7(S3m, al_cdr(P3m)),
                        Rv3a = xar_st_render_all7(S3a, al_cdr(P3a)),
                        {values, Ok3, E3} = xar_st_validate_all7(Td, "w8_s3", Rv3, true),
                        {values, Ok3m, E3m} = xar_st_validate_all7(Td, "w8_s3m", Rv3m, true),
                        {values, Ok3a, E3a} = xar_st_validate_all7(Td, "w8_s3a", Rv3a, nil),
                        T1Ok = case al_truthy(xar_has_all('r1-py', "type TDivA =", "class SDivA:")) of
                            true ->
                                case al_truthy(xar_has_all('r1-js', "TDivA", "class SDivA")) of
                                    true ->
                                        case al_truthy(xar_has_all('r1-ts', "export type TDivA =", "export interface SDivA")) of
                                            true ->
                                                case al_truthy(xar_has_all('r1-rs', "pub type TDivA =", "pub struct SDivA")) of
                                                    true ->
                                                        case al_truthy(xar_has_all('r1-go', "type TDivA =", "type SDivA struct")) of
                                                            true ->
                                                                ((not al_truthy(xar_str_contains_p('r1-py', "t.TDivA"))) andalso
                                                                    (not al_truthy(xar_str_contains_p('r1-rs', "t::TDivA"))) andalso
                                                                    (not al_truthy(xar_str_contains_p('r1-go', "t.TDivA"))));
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
                        TmOk = case al_truthy(xar_has_all('r1m-py', "type MDivA =", "M__MyStruct")) of
                            true ->
                                case al_truthy(xar_has_all('r1m-ts', "export type MDivA =", "m.MyStruct")) of
                                    true ->
                                        case al_truthy(xar_has_all('r1m-rs', "pub type MDivA =", "m::MyStruct")) of
                                            true ->
                                                xar_has_all('r1m-go', "type MDivA =", "M__MyStruct");
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        C2Ok = xar_st_m_chk(
                            R2Cmp,
                            [a__has(
                                "(def f ((x (map-get i64))) |->| (map-get i64) x)",
                                "(lambda ((x (map-get i64))) |->| (map-get i64) x)"
                            ), a__no("(get i64)")]
                        ),
                        SaOk = xar_st_w8_slash_adt_ok(Rv3),
                        SmOk = xar_st_w8_slash_mod_ok(Rv3m, Rv3a),
                        Cm = xar_st_w8_ctor_mangle(Td),
                        CmOk = al_at(Cm, 0),
                        AllOk = case al_truthy(Okp) of
                            true ->
                                case al_truthy(Okj) of
                                    true ->
                                        case al_truthy(Okt) of
                                            true ->
                                                case al_truthy(Okr) of
                                                    true ->
                                                        case al_truthy(Okg) of
                                                            true ->
                                                                case al_truthy(Oke) of
                                                                    true ->
                                                                        case al_truthy(Okmt) of
                                                                            true ->
                                                                                case al_truthy(Okmr) of
                                                                                    true ->
                                                                                        case al_truthy(Okmg) of
                                                                                            true ->
                                                                                                case al_truthy(T1Ok) of
                                                                                                    true ->
                                                                                                        case al_truthy(TmOk) of
                                                                                                            true ->
                                                                                                                case al_truthy(C2Ok) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(Ok3) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(Ok3m) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(Ok3a) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(SaOk) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_truthy(SmOk) of true -> CmOk; false -> nil end;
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
                        xar_st_report(
                            "w8-bug-render",
                            AllOk,
                            case al_truthy(AllOk) of
                                true -> "bar-escaped slash types, slash struct/ADT match patterns, slash-vs-module names across all 7 targets, compact |->| def/lambda and injectively mangled synthesized Rust make-* constructors ok";
                                false -> (xar_st_m_okstrs([("py")(Okp, Ep), ("js")(Okj, Ej), ("ts")(Okt, Et), ("rs")(Okr, Er), ("go")(Okg, Eg), ("erl")(Oke, Ee), ("mts")(Okmt, Emt), ("mrs")(Okmr, Emr), ("mgo")(Okmg, Emg)]) ++ xar_st_m_flags([("t1")(T1Ok), ("tm")(TmOk), ("c2")(C2Ok)]) ++ " [" ++ E3 ++ "] [" ++ E3m ++ "] [" ++ E3a ++ "]" ++ xar_st_m_flags([("sa")(SaOk), ("sm")(SmOk)]) ++ " [" ++ al_at(Cm, 1) ++ "]")
                            end
                        )
                    end]
                )]
            )
    end.

%% Alien source exercising every Wave-T9A typing form: closed unions `(or T1 T2 ...)` (bare, nested,
%% generic, and inside `list`/`fn`/`pid`), typed actor handles `(pid M)`, and typed plus untyped
%% `&rest` variadics.
xar_st_t9a_src() ->
    ("(type IntOrStr (or i64 str))\n" ++ "(type IntWorker (pid i64))\n" ++ "(type (OrFirst a) (or a i64))\n" ++ "(type (PidOf a) (pid a))\n" ++ "(type UnionList (list (or i64 str)))\n" ++ "(type UnionFn (fn ((or i64 str)) (or i64 str)))\n" ++ "(type SymOrStr (or sym str))\n" ++ "(def t9a-tag ((x (or i64 str))) -> str\n" ++ "  (if (stringp x) \"str\" \"int\"))\n" ++ "(def t9a-echo-pid ((p (pid i64))) -> (pid i64) p)\n" ++ "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool\n" ++ "  (pidp p))\n" ++ "(def t9a-union-len ((xs (list (or i64 str)))) -> i64\n" ++ "  (len xs))\n" ++ "(def t9a-count-rest ((a i64) &rest (xs (list i64))) -> i64\n" ++ "  (+ a (len xs)))\n" ++ "(def t9a-str-rest (&rest (ss (list str))) -> i64\n" ++ "  (len ss))\n" ++ "(def t9a-plain-rest ((a i64) &rest xs) -> i64\n" ++ "  (+ a (len xs)))\n" ++ "(def (t9a-first-or a) ((x (or a i64))) -> (or a i64) x)\n" ++ "(def t9a-demo () -> i64\n" ++ "  (+ (+ (t9a-count-rest 1 2 3 4) (t9a-str-rest \"a\" \"b\"))\n" ++ "     (+ (+ (t9a-union-len (list 1 \"x\" 2)) (len (t9a-tag 7)))\n" ++ "        (t9a-plain-rest 5 7 8))))\n").

%% Fully typed Wave-T9A source whose Rust view is self-contained, so `rustc` can type-check the
%% rendered `AlienVal` union, `Pid<M>` handle, and `Vec<T>` variadic signatures for real.
xar_st_t9a_rs_src() ->
    ("(type IntOrStr (or i64 str))\n" ++ "(type IntWorker (pid i64))\n" ++ "(type (PidOf a) (pid a))\n" ++ "(type (OrFirst a) (or a i64))\n" ++ "(type Nested (or i64 (or str bool)))\n" ++ "(def t9a-rs-pid ((p (pid i64))) -> (pid i64) p)\n" ++ "(def t9a-rs-union ((x (or i64 str))) -> (or i64 str) x)\n" ++ "(def t9a-rs-rest ((a i64) &rest (xs (list i64))) -> i64 a)\n" ++ "(def t9a-rs-call () -> i64 (+ (t9a-rs-rest 1 2 3 4) (t9a-rs-rest 5)))\n").

%% Host-view shim supplying the ambient `Pid<M>` handle and `AlienVal` closed-union value the Rust
%% view is written against (the Rust target is a view over the host's value type, as `Val` already is).
xar_st_t9a_rs_shim() ->
    ("use core::marker::PhantomData;\n" ++ "#[derive(Debug, Clone, Copy, PartialEq, Eq)]\n" ++ "pub struct Pid<M>(pub i64, pub PhantomData<M>);\n" ++ "#[derive(Debug, Clone, PartialEq)]\n" ++ "pub struct AlienVal<T>(pub i64, pub PhantomData<T>);\n").

%% Python/JavaScript definitions for the Alien predicates the Wave-T9A source narrows unions with, so
%% the rendered views run end to end under python3 and node.
xar_st_t9a_py_tail() ->
    ("def stringp(x): return isinstance(x, str)\n" ++ "def pidp(x): return isinstance(x, int)\n" ++ "print(t9a_demo())\n").

%% Node tail defining the same narrowing predicates before invoking the rendered demo.
xar_st_t9a_js_tail() ->
    ("const stringp = (x) => typeof x === \"string\";\n" ++ "const pidp = (x) => typeof x === \"bigint\";\n" ++ "console.log(String(t9aDemo()));\n").

%% Assert the Python view renders unions as PEP 604 alternatives, typed actors as `Pid[M]`, and typed
%% `&rest` as a per-element `*xs: T` variadic (never the old `_rest` placeholder parameter).
xar_st_t9a_py_ok(Py) ->
    xar_st_m_chk(
        Py,
        [a__has(
            "type IntOrStr = int | str",
            "type IntWorker = Pid[int]",
            "type OrFirst[A] = A | int",
            "type PidOf[A] = Pid[A]",
            "type UnionList = list[int | str]",
            "type SymOrStr = str",
            "def t9a_tag(x: int | str) -> str:",
            "def t9a_echo_pid(p: Pid[int]) -> Pid[int]:",
            "def t9a_pid_ok(p: Pid[int | str]) -> bool:",
            "def t9a_count_rest(a: int, *xs: int) -> int:",
            "def t9a_str_rest(*ss: str) -> int:",
            "def t9a_plain_rest(a: int, *xs) -> int:",
            "def t9a_first_or[A](x: A | int) -> A | int:"
        ), a__no(", _rest", "Or[")]
    ).

%% Assert the JSDoc view spells unions as parenthesized alternatives, typed actors as `Pid<M>`, and
%% variadics with the native `...xs` rest form.
xar_st_t9a_js_ok(Js) ->
    xar_st_m_chk(
        Js,
        [a__has(
            "@typedef {(bigint | string)} IntOrStr",
            "@typedef {Pid<bigint>} IntWorker",
            "@typedef {Pid<A>} PidOf",
            "@param {(bigint | string)} x",
            "@param {Pid<bigint>} p",
            "function t9aCountRest(a, ...xs)",
            "@param {...bigint} xs",
            "function t9aStrRest(...ss)",
            "function t9aPlainRest(a, ...xs)"
        ), a__no(", _rest")]
    ).

%% Assert the TypeScript view renders unions as `T1 | T2` (parenthesized inside array element
%% position), typed actors as `Pid<M>`, and typed `&rest` as `...xs: readonly T[]`.
xar_st_t9a_ts_ok(Ts) ->
    xar_st_m_chk(
        Ts,
        [a__has(
            "export type IntOrStr = bigint | string;",
            "export type IntWorker = Pid<bigint>;",
            "export type OrFirst<A> = A | bigint;",
            "export type PidOf<A> = Pid<A>;",
            "export type UnionList = readonly (bigint | string)[];",
            "export type UnionFn = ((a0: bigint | string) => bigint | string);",
            "export type SymOrStr = string;",
            "export function t9aTag(x: bigint | string): string {",
            "export function t9aPidOk(p: Pid<bigint | string>): boolean {",
            "export function t9aCountRest(a: bigint, ...xs: readonly bigint[]): bigint {",
            "export function t9aStrRest(...ss: readonly string[]): bigint {",
            "export function t9aPlainRest(a: bigint, ...xs: readonly unknown[]): bigint {"
        ), a__no(", _rest")]
    ).

%% Assert the Rust view renders unions as a commented `AlienVal`, typed actors as `Pid<M>`, and typed
%% `&rest` as an owned `Vec<T>` tail.
xar_st_t9a_rs_ok(Rs) ->
    xar_has_all(
        Rs,
        "pub type IntOrStr = AlienVal<(i64, String)>;",
        "pub type IntWorker = Pid<i64>;",
        "pub type OrFirst<A> = AlienVal<(A, i64)>;",
        "pub type PidOf<A> = Pid<A>;",
        "pub type UnionList = Vec<AlienVal<(i64, String)>>;",
        "pub type SymOrStr = AlienVal<(Symbol, String)>;",
        "pub fn t9a_pid_ok(p: Pid<AlienVal<(i64, String)>>) -> bool {",
        "pub fn t9a_count_rest(a: i64, xs: Vec<i64>) -> i64 {",
        "pub fn t9a_str_rest(ss: Vec<String>) -> i64 {"
    ).

%% Assert the Go view documents unions in an `any` comment, instantiates the generic `AlPid[M]`
%% handle, and emits native `xs ...T` variadics.
xar_st_t9a_go_ok(GoOut) ->
    xar_st_m_chk(
        GoOut,
        [a__has(
            "type AlPid[M any] any",
            "type IntOrStr = any /* int64 | string */",
            "type IntWorker = AlPid[int64]",
            "type OrFirst[A any] = any /* A | int64 */",
            "type PidOf[A any] = AlPid[A]",
            "type UnionList = []any /* int64 | string */",
            "type SymOrStr = any /* AlSym | string */",
            "func t9aPidOk(p AlPid[any /* int64 | string */]) bool {",
            "func t9aCountRest(a int64, xs ...int64) int64 {",
            "func t9aStrRest(ss ...string) int64 {",
            "func t9aPlainRest(a int64, xs ...any) int64 {"
        ), a__no("type AlPid any")]
    ).

%% Assert the Erlang view emits real `-type` attributes for unions, erases the message type of
%% `(pid M)` to `pid()`, and packs a variadic tail into the single list argument its arity declares.
xar_st_t9a_erl_ok(ErlOut) ->
    xar_st_m_chk(
        ErlOut,
        [a__has(
            "-type intorstr() :: integer() | string().",
            "-type intworker() :: pid().",
            "-type orfirst(A) :: A | integer().",
            "-type pidof(_A) :: pid().",
            "-type unionlist() :: list(integer() | string()).",
            "-type unionfn() :: fun((integer() | string()) -> integer() | string()).",
            "-type symorstr() :: atom() | string().",
            "t9a_count_rest/2",
            "t9a_str_rest/1",
            "% -spec t9a_count_rest(integer(), list(integer())) -> integer().",
            "% -spec t9a_echo_pid(pid()) -> pid().",
            "t9a_count_rest(1, [2, 3, 4])",
            "t9a_str_rest([\"a\", \"b\"])",
            "t9a_plain_rest(5, [7, 8])"
        ), a__no("pid(integer())", "%% -type intorstr")]
    ).

%% Extra Alien source pinning the two Wave-T9A spellings the shared fixture never reaches in the
%% C++20 view: the untyped `pid` handle (`AlPid<>`) and a nested union, which flattens into one
%% comment because C++ block comments do not nest.
xar_st_t9a_cpp_extra_src() ->
    ("(type AnyWorker pid)\n" ++ "(type Nested (or i64 (or str bool)))\n" ++ "(def t9a-cpp-any-pid ((p pid)) -> pid p)\n" ++ "(def t9a-cpp-nested ((x (or i64 (or str bool)))) -> (or i64 (or str bool)) x)\n").

%% Assert the C++20 view spells closed unions as an `AlVal` value plus an alternatives comment,
%% typed actors as the generic `AlPid<M>` handle, and a typed `&rest` tail as one
%% `const std::vector<T>&` parameter the call site fills with a braced list.
xar_st_t9a_cpp_ok(CppOut, CppX) ->
    case al_truthy(xar_st_m_chk(
        CppOut,
        [a__has(
            "template <typename M = void>\nstruct AlPid {",
            "using IntOrStr = AlVal /* int64_t | std::string */;",
            "using IntWorker = AlPid<int64_t>;",
            "template <typename A = AlVal>\nusing OrFirst = AlVal /* A | int64_t */;",
            "template <typename A = AlVal>\nusing PidOf = AlPid<A>;",
            "using UnionList = std::vector<AlVal /* int64_t | std::string */>;",
            "using UnionFn = std::function<AlVal /* int64_t | std::string */(AlVal /* int64_t | std::string */)>;",
            "using SymOrStr = AlVal /* AlSym | std::string */;",
            "[[nodiscard]] std::string t9a_tag(AlVal /* int64_t | std::string */ x) {",
            "[[nodiscard]] AlPid<int64_t> t9a_echo_pid(AlPid<int64_t> p) {",
            "[[nodiscard]] bool t9a_pid_ok(AlPid<AlVal /* int64_t | std::string */> p) {",
            "al_is_pid(p)",
            "[[nodiscard]] int64_t t9a_count_rest(int64_t a, const std::vector<int64_t>& xs) {",
            "[[nodiscard]] int64_t t9a_str_rest(const std::vector<std::string>& ss) {",
            "[[nodiscard]] int64_t t9a_plain_rest(int64_t a, const std::vector<AlVal>& xs) {",
            "t9a_count_rest(int64_t{1}, {int64_t{2}, int64_t{3}, int64_t{4}})",
            "t9a_str_rest({\"a\", \"b\"})",
            "t9a_plain_rest(int64_t{5}, {int64_t{7}, int64_t{8}})"
        ), a__no("Or<", ", _rest", "using AlPid = int64_t;")]
    )) of
        true ->
            xar_has_all(
                CppX,
                "using AnyWorker = AlPid<>;",
                "using Nested = AlVal /* int64_t | std::string | bool */;",
                "[[nodiscard]] AlPid<> t9a_cpp_any_pid(AlPid<> p) {"
            );
        false -> nil
    end.

%% Assert both compact rewriters round-trip every Wave-T9A form verbatim and still re-read as Alien.
xar_st_t9a_cmp_ok(CmpSrc, CmpAst) ->
    case (not al_null(al_car(xar_parse_lisp(CmpSrc)))) of
        true ->
            case (not al_null(al_car(xar_parse_lisp(CmpAst)))) of
                true ->
                    case al_truthy(xar_has_all(
                        CmpSrc,
                        "(type IntOrStr (or i64 str))",
                        "(type IntWorker (pid i64))",
                        "(type (OrFirst a) (or a i64))",
                        "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool",
                        "&rest (xs (list i64))",
                        "(def t9a-str-rest (&rest (ss (list str))) -> i64",
                        "(def t9a-plain-rest ((a i64) &rest xs) -> i64"
                    )) of
                        true ->
                            xar_has_all(
                                CmpAst,
                                "(type intorstr (or i64 str))",
                                "(type intworker (pid i64))",
                                "(type (orfirst a) (or a i64))",
                                "&rest (xs (list i64))",
                                "(def t9a-str-rest (&rest (ss (list str))) -> i64",
                                "(def t9a-plain-rest ((a i64) &rest xs) -> i64"
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Wave-T9A typing parity: closed unions `(or T1 T2 ...)`, typed actor handles `(pid M)`, and typed
%% `&rest (xs (list T))` variadics rendered idiomatically across all 7 targets, with live python3 and
%% node runs (`19`), Node TS stripping, `rustc`, `gofmt`, `erlc`, and compact round-trip checks.
% !caps: (!io !fs !exec)
xar_st_t9a_types_all_langs(Td) ->
    Src = xar_st_t9a_src(),
    RsSrc = xar_st_t9a_rs_src(),
    CxSrc = xar_st_t9a_cpp_extra_src(),
    Pres = xar_parse_lisp(Src),
    RsPres = xar_parse_lisp(RsSrc),
    CxPres = xar_parse_lisp(CxSrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(RsPres)) orelse al_null(al_car(CxPres))) of
        true -> xar_st_report("t9a-types-all-langs", nil, "parse error in t9a-types-all-langs fixtures");
        false ->
            Forms = al_cdr(Pres),
            RsForms = al_cdr(RsPres),
            CxForms = al_cdr(CxPres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cmp_src(':cmp-src'), cmp_ast(':cmp')),
                [begin
                    RsLive = xar_st_m_rs(RsSrc, RsForms, "rust", nil),
                    CppOut = xar_st_m_rs(Src, Forms, "cpp", nil),
                    CppX = xar_st_m_rs(CxSrc, CxForms, "cpp", nil),
                    xar_with_py_js_check(
                        Td,
                        "t9aty",
                        py,
                        js,
                        'py-syn-ok',
                        'py-syn-err',
                        'js-syn-ok',
                        'js-syn-err',
                        xar_st_m_with_val(
                            Td,
                            (ts_ok('ts-err', "t9a_typing.ts", ts, "ts"))(go_ok('go-err', "t9a_typing.go", 'go-out', "go"), rs_ok('rs-err', "t9a_typing.rs", (xar_st_t9a_rs_shim() ++ RsLive), "rust"), erl_ok('erl-err', "alien_mod.erl", 'erl-out', "erl"), cpp_ok('cpp-err', "t9a_cpp.cpp", CppOut, "cpp"), cppx_ok('cppx-err', "t9a_cpp_x.cpp", CppX, "cpp")),
                            [begin
                                Nodeb = xar_which_cached("node", Td),
                                Jr = case (Nodeb =:= "") of
                                    true ->
                                        xar_skip("node", "t9a-types node", (Td ++ "/x")),
                                        [0, "19", ""];
                                    false -> sys_exec([Nodeb, "-"], (js ++ "\n" ++ xar_st_t9a_js_tail()))
                                end,
                                PyRun = xar_st_run_py(Td, "t9a-types python", py, xar_st_t9a_py_tail(), "19"),
                                JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= "19")),
                                PyChk = xar_st_t9a_py_ok(py),
                                JsChk = xar_st_t9a_js_ok(js),
                                TsChk = xar_st_t9a_ts_ok(ts),
                                RsChk = case al_truthy(xar_st_t9a_rs_ok(rs)) of
                                    true ->
                                        xar_has_all(
                                            RsLive,
                                            "pub type Nested = AlienVal<(i64, String, bool)>;",
                                            "pub fn t9a_rs_union(x: AlienVal<(i64, String)>) -> AlienVal<(i64, String)> {",
                                            "pub fn t9a_rs_pid(p: Pid<i64>) -> Pid<i64> {",
                                            "pub fn t9a_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
                                            "(t9a_rs_rest(1, vec![2, 3, 4]) + t9a_rs_rest(5, vec![]))"
                                        );
                                    false -> nil
                                end,
                                GoChk = xar_st_t9a_go_ok('go-out'),
                                ErlChk = xar_st_t9a_erl_ok('erl-out'),
                                CmpOk = xar_st_t9a_cmp_ok('cmp-src', 'cmp-ast'),
                                CppChk = xar_st_t9a_cpp_ok(CppOut, CppX),
                                Ok = case al_truthy('py-syn-ok') of
                                    true ->
                                        case al_truthy('js-syn-ok') of
                                            true ->
                                                case al_truthy('ts-ok') of
                                                    true ->
                                                        case al_truthy('go-ok') of
                                                            true ->
                                                                case al_truthy('rs-ok') of
                                                                    true ->
                                                                        case al_truthy('erl-ok') of
                                                                            true ->
                                                                                case al_truthy('cpp-ok') of
                                                                                    true ->
                                                                                        case al_truthy('cppx-ok') of
                                                                                            true ->
                                                                                                case al_truthy(PyRun) of
                                                                                                    true ->
                                                                                                        case al_truthy(JsRun) of
                                                                                                            true ->
                                                                                                                case al_truthy(PyChk) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(JsChk) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(TsChk) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(RsChk) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(GoChk) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_truthy(ErlChk) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(CppChk) of true -> CmpOk; false -> nil end;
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
                                xar_st_report(
                                    "t9a-types-all-langs",
                                    Ok,
                                    case al_truthy(Ok) of
                                        true -> "closed unions, typed (pid M) actors and typed &rest across all 8 targets + py/js run=19 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok";
                                        false ->
                                            (xar_st_m_okstrs([("py-syn")('py-syn-ok', 'py-syn-err'), ("js-syn")('js-syn-ok', 'js-syn-err'), ("ts")('ts-ok', 'ts-err'), ("go")('go-ok', 'go-err'), ("rs")('rs-ok', 'rs-err'), ("erl")('erl-ok', 'erl-err'), ("cpp")('cpp-ok', 'cpp-err'), ("cppx")('cppx-ok', 'cppx-err')]) ++ " py-run=" ++ xar_st_m_tf(PyRun) ++ " js-run=" ++ case al_truthy(JsRun) of
                                        true -> "t";
                                        false -> ("nil(" ++ al_car(al_cdr(Jr)) ++ "|" ++ al_nth(2, Jr) ++ ")")
                                    end ++ xar_st_m_flags([("py")(PyChk), ("js")(JsChk), ("ts-c")(TsChk), ("rs-c")(RsChk), ("go-c")(GoChk), ("erl-c")(ErlChk), ("cpp-c")(CppChk), ("cmp")(CmpOk)]))
                                    end
                                )
                            end]
                        )
                    )
                end]
            )
    end.

%% Write one rendered C++20 test program to a temporary `.cpp` file, syntax-check via `g++ -std=c++20 -fsyntax-only`, and unlink it.
% !caps: (!io !fs !exec)
xar_st_cpp_check_one(Td, Stem, SrcCpp) ->
    xar_st_m_with_val(Td, (ok(err, (Stem ++ ".cpp"), SrcCpp, "cpp"))(), [{values, ok, err}]).

%% Self-test verifying the C++20 renderer across `cpp`/`c++`/`cxx` aliases, namespaces, structs, `std::variant` ADTs,
%% `std::optional`, `std::get_if` matching, infix/bitwise ops, `sexp(...)` GPU AST literals, docblocks, and `g++ -std=c++20`.
% !caps: (!io !fs !exec)
xar_st_cpp(Td) ->
    NormOk = ((xar_norm_lang("cpp") =:= "cpp") andalso
        (xar_norm_lang("c++") =:= "cpp") andalso
        (xar_norm_lang("cxx") =:= "cpp") andalso
        (xar_norm_lang("C++") =:= "cpp")),
    RichSrc = (";;; ============================================================================\n" ++ ";;; Section 1: Banner comment should NOT attach as docblock\n" ++ ";;; ============================================================================\n" ++ "(def no-banner-doc ((x i64)) -> i64 x)\n\n" ++ ";; Detached comment before blank line.\n\n" ++ "(def detached-doc ((x i64)) -> i64 x)\n\n" ++ ";; Core GPU and ADT module.\n" ++ "(module adt.core\n" ++ "  ;; Generic option sum type.\n" ++ "  (data (Option a) (None) (Some (val a)))\n" ++ "  ;; Recursive integer list.\n" ++ "  (data IntList (Nil) (Cons (head i64) (tail IntList)))\n" ++ "  ;; Shape ADT via deftype.\n" ++ "  (deftype Shape (Circle (r f64)) (Rect (w f64) (h f64)))\n" ++ "  ;; Boxed value struct.\n" ++ "  (struct (Box a) (val a))\n" ++ "  ;; Self-recursive node struct.\n" ++ "  (defstruct Node (id i64) (next Node))\n" ++ "  ;; Unwraps positive option values.\n" ++ "  ;; Falls back when None or non-positive.\n" ++ "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" ++ "    (decreases fb)\n" ++ "    (match opt\n" ++ "      (None fb)\n" ++ "      ((Some v) :when (> v 0) v)\n" ++ "      ((Some _) fb)))\n" ++ "  ;; Optional lookup returning (? i64).\n" ++ "  (def safe-div ((a i64) (b i64)) -> (? i64)\n" ++ "    (if (= b 0) nil (/ a b)))\n" ++ "  ;; Bitwise and arithmetic helper.\n" ++ "  (def bit-mix ((a i64) (b i64)) -> i64\n" ++ "    (let* ((lo (fxand a 255))\n" ++ "           (hi (fxshl (fxor b 1) 4))\n" ++ "           (sh (fxshr hi 2))\n" ++ "           (xr (fxxor lo sh)))\n" ++ "      (+ (mod xr 97) (- a b))))\n" ++ "  ;; Computes grid dimensions as typed vector.\n" ++ "  (def launch-grid ((n i64) (bs i64)) -> (list i64)\n" ++ "    (list (/ (+ n (- bs 1)) bs) 1 1))\n" ++ "  ;; Pure macro inside module.\n" ++ "  (defmacro when-ok (c &rest body)\n" ++ "    `(if ,c (progn ,@body) nil)))\n\n" ++ "(import adt.core :as adt)\n\n" ++ ";; Mutual recursion forward-declaration test.\n" ++ "(def is-even ((n i64)) -> bool (if (= n 0) t (is-odd (- n 1))))\n" ++ "(def is-odd ((n i64)) -> bool (if (= n 0) nil (is-even (- n 1))))\n\n" ++ ";; Keyword mangling + effects + lambda + quoted GPU kernel AST.\n" ++ "(def foo-bar ((class i64) (template i64) (operator i64) (and i64)) -> i64 !io\n" ++ "  (let ((f (lambda (x) (+ x 1))))\n" ++ "    (progn\n" ++ "      (print (str (funcall f class)))\n" ++ "      (+ class template operator and))))\n" ++ "(def foo_bar (x) x)\n" ++ "(def gpu-kernel-ast () -> any\n" ++ "  '(def-kernel axpy\n" ++ "     ((alpha f32) (x (slice f32 global)) (out (slice f32 global mut)) (n i32))\n" ++ "     (:block (32 1 1))\n" ++ "     (let ((idx i64 (tid-x)))\n" ++ "       (if (< idx (cast i64 n))\n" ++ "         (put! out idx (* alpha (at x idx)))))))\n" ++ ";; Global entrypoint renamed safely away from C++ int ::main.\n" ++ "(def main () -> i64\n" ++ "  (let* (((opt (adt/Option i64)) (adt/Some (adt/box-val (adt/make-box 42))))\n" ++ "         ((v i64) (adt/unwrap-pos opt 0))\n" ++ "         (d (adt/safe-div v 2))\n" ++ "         (raw \"a\\nb\\t\\\"" ++ bytes_byte(255) ++ bytes_byte(128) ++ "ok\")\n" ++ "         (ast (gpu-kernel-ast)))\n" ++ "    (if (and (is-even 4) (!= v 0) (not (null d)) (not (null raw)) (not (null ast)))\n" ++ "      (+ v (adt/bit-mix 10 3))\n" ++ "      0)))\n"),
    Pres1 = xar_parse_lisp(xar_st_synthetic_src()),
    Pres2 = xar_parse_lisp(RichSrc),
    case (al_null(al_car(Pres1)) orelse al_null(al_car(Pres2))) of
        true -> xar_st_report("cpp-renderer", nil, "failed to parse cpp self-test sources");
        false ->
            CppSyn = xar_st_m_r(al_cdr(Pres1), "cpp", true),
            xar_st_m_render_src(
                RichSrc,
                al_cdr(Pres2),
                (cpp_rich("cpp"))(cpp_rich_ann("cpp", true)),
                [begin
                    {values, Ok1, Err1} = xar_st_cpp_check_one(Td, "cpp_syn", CppSyn),
                    {values, Ok2, Err2} = xar_st_cpp_check_one(Td, "cpp_rich", 'cpp-rich'),
                    {values, Ok3, Err3} = xar_st_cpp_check_one(Td, "cpp_rich_ann", 'cpp-rich-ann'),
                    SynChk = xar_has_all(
                        CppSyn,
                        "// [Alien pure view (cpp)",
                        "#include <cstdint>",
                        "#include <variant>",
                        "#include <optional>",
                        "// Alien: ",
                        "struct Pt {",
                        "make_pt(",
                        "switch (al_int(",
                        "al_sym("
                    ),
                    RichChk = xar_st_m_chk(
                        'cpp-rich',
                        [a__has(
                            "namespace adt::core {",
                            "}  // namespace adt::core",
                            "template <typename A = AlVal>\nstruct None {};",
                            "template <typename A = AlVal>\nstruct Some {",
                            "using Option = std::variant<None<A>, Some<A>>;",
                            "using IntList = std::variant<Nil, Cons>;",
                            "AlBox<IntList> tail;",
                            "using Shape = std::variant<Circle, Rect>;",
                            "AlBox<Node> next;",
                            "std::optional<int64_t> safe_div(",
                            "return std::nullopt;",
                            "std::vector<int64_t> launch_grid(",
                            "std::get_if<None<int64_t>>(&",
                            "std::get_if<Some<int64_t>>(&",
                            "// effects: !io",
                            "[[nodiscard]] bool is_odd(int64_t n);",
                            "class_",
                            "template_",
                            "operator_",
                            "and_",
                            "foo_bar(",
                            "foo_bar_2(",
                            "sexp(",
                            "al_sym(\"def-kernel\")",
                            "[=](auto x)",
                            "int64_t main_()",
                            "\\377\\200",
                            "const auto ",
                            "const int64_t "
                        ), a__no("/// Section 1:", "/// Detached comment")]
                    ),
                    DocChk = xar_has_all(
                        'cpp-rich',
                        "/// Core GPU and ADT module.\nnamespace adt::core {",
                        "/// Generic option sum type.\ntemplate <typename A = AlVal>\nstruct None",
                        "/// Boxed value struct.\ntemplate <typename A = AlVal>\nstruct Box",
                        "/// Unwraps positive option values.\n/// Falls back when None or non-positive.\n[[nodiscard]] int64_t unwrap_pos("
                    ),
                    AnnChk = xar_str_contains_p('cpp-rich-ann', "// Alien: "),
                    AllOk = case al_truthy(NormOk) of
                        true ->
                            case al_truthy(Ok1) of
                                true ->
                                    case al_truthy(Ok2) of
                                        true ->
                                            case al_truthy(Ok3) of
                                                true ->
                                                    case al_truthy(SynChk) of
                                                        true ->
                                                            case al_truthy(RichChk) of
                                                                true ->
                                                                    case al_truthy(DocChk) of true -> AnnChk; false -> nil end;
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
                    xar_st_report(
                        "cpp-renderer",
                        AllOk,
                        case al_truthy(AllOk) of
                            true -> ("g++ -std=c++20=" ++ xar_st_m_tf(Ok1) ++ "/" ++ xar_st_m_tf(Ok2) ++ "/" ++ xar_st_m_tf(Ok3) ++ ", cpp/c++/cxx norm, namespace/variant/optional/get_if/sexp/docblocks ok");
                            false -> ("norm=" ++ xar_st_m_tf(NormOk) ++ xar_st_m_flags([("ok1")(Ok1), ("ok2")(Ok2), ("ok3")(Ok3), ("syn")(SynChk), ("rich")(RichChk), ("doc")(DocChk), ("ann")(AnnChk)]) ++ " e1=" ++ Err1 ++ " e2=" ++ Err2 ++ " e3=" ++ Err3)
                        end
                    )
                end]
            )
    end.

%% Alien source pinning the Wave-T9A renderer fixes: a type alias on a `&rest` binder (H14), narrowed
%% closed-union and nullable returns (H15), `&rest` lambdas packed at their call sites (H16), and
%% `(or T nil)` / `(or nil T)` canonicalized to the nullable wrapper (H17).
xar_st_t9a_fix_src() ->
    ("(type T9afIds (list i64))\n" ++ "(type T9afNullI (or i64 nil))\n" ++ "(type T9afScalar (or i64 str))\n" ++ "(def t9af-head-alias ((a i64) &rest (xs T9afIds)) -> i64 (fx+ a (len xs)))\n" ++ "(def t9af-or-nil ((x (or i64 nil))) -> i64 (if (null x) 0 x))\n" ++ "(def t9af-nil-or ((x (or nil str))) -> i64 (if (null x) 0 (string-length x)))\n" ++ "(def t9af-alias-nil ((x T9afNullI)) -> i64 (if (null x) 7 x))\n" ++ "(def t9af-narrow ((x (or i64 str))) -> i64 (if (stringp x) (string-length x) x))\n" ++ "(def t9af-alias-narrow ((x T9afScalar)) -> i64 (if (numberp x) x 0))\n" ++ "(def t9af-opt-union ((x (? (or i64 str)))) -> i64\n" ++ "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n" ++ "(def t9af-lam ((n i64)) -> i64\n" ++ "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 (fx+ a (len zs)))))\n" ++ "    (fx+ (funcall f n 1 2 3)\n" ++ "         (funcall (lambda ((a i64) &rest (ws (list i64))) -> i64 (fx+ a (len ws))) n 4 5))))\n" ++ "(def t9af-demo () -> i64\n" ++ "  (let* ((v1 (t9af-head-alias 1 2 3))\n" ++ "         (v2 (t9af-or-nil 4))\n" ++ "         (v3 (t9af-nil-or \"ab\"))\n" ++ "         (v4 (t9af-alias-nil 7))\n" ++ "         (v5 (t9af-narrow 9))\n" ++ "         (v6 (t9af-alias-narrow 5))\n" ++ "         (v7 (t9af-opt-union 8))\n" ++ "         (v8 (t9af-opt-union nil))\n" ++ "         (v9 (t9af-lam 1)))\n" ++ "    (fx+ v1 (fx+ v2 (fx+ v3 (fx+ v4 (fx+ v5 (fx+ v6 (fx+ v7 (fx+ v8 v9))))))))))\n").

%% Self-contained Wave-T9A fix source whose Rust view type-checks under `rustc` on its own: aliased
%% and plain `&rest` tails, nullable unions in both member orders, and packed `&rest` lambda calls.
xar_st_t9a_fix_rs_src() ->
    ("(type T9afRsIds (list i64))\n" ++ "(def t9af-rs-rest ((a i64) &rest (xs T9afRsIds)) -> i64 a)\n" ++ "(def t9af-rs-null ((x (or i64 nil))) -> (or nil i64) x)\n" ++ "(def t9af-rs-lam ((n i64)) -> i64\n" ++ "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 a)))\n" ++ "    (fx+ (funcall f n 1 2 3) (t9af-rs-rest n 4 5))))\n").

%% Wave-T9A closed-union regression source (`tests/regress/t9a_or_basic_ok.aln`) whose C++20 view must
%% pass `g++ -std=c++20 -fsyntax-only` with zero errors now that narrowed union returns convert.
xar_st_t9a_fix_or_src() ->
    ("(type Scalar (or i64 str))\n" ++ "(def wrap-i ((n i64)) -> (or i64 str) n)\n" ++ "(def wrap-s ((s str)) -> (or i64 str) s)\n" ++ "(def size ((x (or i64 str))) -> i64\n" ++ "  (if (stringp x) (string-length x) x))\n" ++ "(def nested ((x (or i64 (or str (or i64 sym))))) -> i64\n" ++ "  (cond ((stringp x) 1) ((symbolp x) 2) (t x)))\n" ++ "(def nullable ((x (? (or i64 str)))) -> i64\n" ++ "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n" ++ "(def via-alias ((x Scalar)) -> i64\n" ++ "  (if (numberp x) x 0))\n" ++ "(def pick ((n i64)) -> (or i64 str)\n" ++ "  (cond ((> n 0) n) ((equal n 0) \"zero\") (t -1)))\n").

%% Python tail defining the narrowing predicates the fix fixture uses before printing the demo total.
xar_st_t9a_fix_py_tail() ->
    ("def stringp(x): return isinstance(x, str)\n" ++ "def numberp(x): return isinstance(x, int) and not isinstance(x, bool)\n" ++ "print(t9af_demo())\n").

%% Node tail defining the same predicates over the BigInt integer model before printing the total.
xar_st_t9a_fix_js_tail() ->
    ("const stringp = (x) => typeof x === \"string\";\n" ++ "const numberp = (x) => typeof x === \"bigint\";\n" ++ "console.log(String(t9afDemo()));\n").

%% Assert the Python view unwraps an aliased `&rest` element type and spells both nil-union orders
%% with `| None` instead of the dynamic `Any` fallback.
xar_st_t9a_fix_py_ok(Py) ->
    xar_st_m_chk(
        Py,
        [a__has(
            "type T9afIds = list[int]",
            "type T9afNullI = int | None",
            "def t9af_head_alias(a: int, *xs: int) -> int:",
            "def t9af_or_nil(x: int | None) -> int:",
            "def t9af_nil_or(x: str | None) -> int:",
            "def t9af_opt_union(x: int | str | None) -> int:"
        ), a__no("T9afIds]", "*xs: T9afIds", "| Any")]
    ).

%% Assert the JSDoc view documents the aliased variadic per element and both nil-union orders as
%% `| null`, never the dynamic `*` / `unknown` fallback.
xar_st_t9a_fix_js_ok(Js) ->
    xar_st_m_chk(
        Js,
        [a__has(
            "@typedef {(bigint | null)} T9afNullI",
            "@param {bigint} a @param {...bigint} xs",
            "@param {(bigint | null)} x",
            "@param {(string | null)} x",
            "@param {((bigint | string) | null)} x"
        ), a__no("...T9afIds")]
    ).

%% Assert the TypeScript view spells the aliased variadic as `...xs: readonly bigint[]` and the
%% nil unions as `T | null`.
xar_st_t9a_fix_ts_ok(Ts) ->
    xar_st_m_chk(
        Ts,
        [a__has(
            "export type T9afNullI = bigint | null;",
            "export function t9afHeadAlias(a: bigint, ...xs: readonly bigint[]): bigint {",
            "export function t9afOrNil(x: bigint | null): bigint {",
            "export function t9afNilOr(x: string | null): bigint {"
        ), a__no("readonly T9afIds[]")]
    ).

%% Assert the Rust view owns the aliased `&rest` tail as `Vec<i64>`, renders both nil-union orders as
%% `Option<T>`, and packs every variadic call (top level, let-bound lambda, inline lambda).
xar_st_t9a_fix_rs_ok(Rs, RsLive) ->
    case al_truthy(xar_st_m_chk(
        Rs,
        [a__has(
            "pub type T9afIds = Vec<i64>;",
            "pub type T9afNullI = Option<i64>;",
            "pub fn t9af_head_alias(a: i64, xs: Vec<i64>) -> i64 {",
            "pub fn t9af_or_nil(x: Option<i64>) -> i64 {",
            "pub fn t9af_nil_or(x: Option<String>) -> i64 {",
            "f(n, vec![1, 2, 3])",
            "})(n, vec![4, 5])"
        ), a__no("Vec<T9afIds>")]
    )) of
        true ->
            xar_has_all(
                RsLive,
                "pub fn t9af_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
                "pub fn t9af_rs_null(x: Option<i64>) -> Option<i64> {",
                "t9af_rs_rest(n, vec![4, 5])"
            );
        false -> nil
    end.

%% Assert the Go view keeps the aliased `&rest` tail as a native `...int64` variadic and renders both
%% nil-union orders as pointer nullables.
xar_st_t9a_fix_go_ok(GoOut) ->
    xar_st_m_chk(
        GoOut,
        [a__has(
            "type T9afIds = []int64",
            "type T9afNullI = *int64",
            "func t9afHeadAlias(a int64, xs ...int64) int64 {",
            "func t9afOrNil(x *int64) int64 {",
            "func t9afNilOr(x *string) int64 {"
        ), a__no("...T9afIds")]
    ).

%% Assert the Erlang view declares the nil unions through its `nil` alternative and packs every
%% `&rest` lambda call into the single list argument the rendered `fun` takes.
xar_st_t9a_fix_erl_ok(ErlOut) ->
    xar_has_all(
        ErlOut,
        "-type t9afnulli() :: integer() | nil.",
        "t9af_head_alias(1, [2, 3])",
        "F(N, [1, 2, 3])",
        "end)(N, [4, 5])"
    ).

%% Assert the C++20 view unwraps the aliased `&rest` element type, spells both nil-union orders as
%% `std::optional<T>`, narrows every dynamic return through `al_narrow`, and packs `&rest` lambdas.
xar_st_t9a_fix_cpp_ok(CppOut) ->
    xar_st_m_chk(
        CppOut,
        [a__has(
            "using T9afIds = std::vector<int64_t>;",
            "using T9afNullI = std::optional<int64_t>;",
            "template <typename R, typename T> inline R al_narrow(T&& x) {",
            "[[nodiscard]] int64_t t9af_head_alias(int64_t a, const std::vector<int64_t>& xs) {",
            "[[nodiscard]] int64_t t9af_or_nil(std::optional<int64_t> x) {",
            "[[nodiscard]] int64_t t9af_nil_or(std::optional<std::string> x) {",
            "return al_narrow<int64_t>(x);",
            "f(n, {int64_t{1}, int64_t{2}, int64_t{3}})",
            "})(n, {int64_t{4}, int64_t{5}})"
        ), a__no("std::vector<T9afIds>")]
    ).

%% Wave-T9A fix regressions (H14 aliased `&rest` element types, H15 narrowed union and nullable
%% returns in C++20, H16 packed `&rest` lambda call sites, H17 `(or T nil)` nullable canonicalization)
%% across all 8 targets, with live python3, node, TypeScript, gofmt, erlc, rustc and g++ -std=c++20.
% !caps: (!io !fs !exec)
xar_st_t9a_fixes(Td) ->
    Src = xar_st_t9a_fix_src(),
    RsSrc = xar_st_t9a_fix_rs_src(),
    OrSrc = xar_st_t9a_fix_or_src(),
    Pres = xar_parse_lisp(Src),
    RsPres = xar_parse_lisp(RsSrc),
    OrPres = xar_parse_lisp(OrSrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(RsPres)) orelse al_null(al_car(OrPres))) of
        true -> xar_st_report("t9a-fixes", nil, "parse error in t9a-fixes fixtures");
        false ->
            Forms = al_cdr(Pres),
            RsForms = al_cdr(RsPres),
            OrForms = al_cdr(OrPres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cpp_out("cpp")),
                [begin
                    RsLive = xar_st_m_rs(RsSrc, RsForms, "rust", nil),
                    OrCpp = xar_st_m_rs(OrSrc, OrForms, "cpp", nil),
                    CmpSrc = xar_st_m_rcmp_src(Src, Forms, #{}),
                    xar_with_py_js_check(
                        Td,
                        "t9afix",
                        py,
                        js,
                        'py-syn-ok',
                        'py-syn-err',
                        'js-syn-ok',
                        'js-syn-err',
                        xar_st_m_with_val(
                            Td,
                            (ts_ok('ts-err', "t9a_fix.ts", ts, "ts"))(go_ok('go-err', "t9a_fix.go", 'go-out', "go"), rs_ok('rs-err', "t9a_fix.rs", RsLive, "rust"), erl_ok('erl-err', "alien_mod.erl", 'erl-out', "erl"), cpp_ok('cpp-err', "t9a_fix_cpp.cpp", 'cpp-out', "cpp"), orc_ok('orc-err', "t9a_fix_or.cpp", OrCpp, "cpp")),
                            [begin
                                Nodeb = xar_which_cached("node", Td),
                                Jr = case (Nodeb =:= "") of
                                    true ->
                                        xar_skip("node", "t9a-fixes node", (Td ++ "/x")),
                                        [0, "44", ""];
                                    false -> sys_exec([Nodeb, "-"], (js ++ "\n" ++ xar_st_t9a_fix_js_tail()))
                                end,
                                PyRun = xar_st_run_py(Td, "t9a-fixes python", py, xar_st_t9a_fix_py_tail(), "44"),
                                JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= "44")),
                                PyChk = xar_st_t9a_fix_py_ok(py),
                                JsChk = xar_st_t9a_fix_js_ok(js),
                                TsChk = xar_st_t9a_fix_ts_ok(ts),
                                RsChk = xar_st_t9a_fix_rs_ok(rs, RsLive),
                                GoChk = xar_st_t9a_fix_go_ok('go-out'),
                                ErlChk = xar_st_t9a_fix_erl_ok('erl-out'),
                                CppChk = xar_st_t9a_fix_cpp_ok('cpp-out'),
                                CmpChk = xar_has_all(CmpSrc, "(type T9afNullI (or i64 nil))", "((a i64) &rest (xs T9afIds))"),
                                Ok = case al_truthy('py-syn-ok') of
                                    true ->
                                        case al_truthy('js-syn-ok') of
                                            true ->
                                                case al_truthy('ts-ok') of
                                                    true ->
                                                        case al_truthy('go-ok') of
                                                            true ->
                                                                case al_truthy('rs-ok') of
                                                                    true ->
                                                                        case al_truthy('erl-ok') of
                                                                            true ->
                                                                                case al_truthy('cpp-ok') of
                                                                                    true ->
                                                                                        case al_truthy('orc-ok') of
                                                                                            true ->
                                                                                                case al_truthy(PyRun) of
                                                                                                    true ->
                                                                                                        case al_truthy(JsRun) of
                                                                                                            true ->
                                                                                                                case al_truthy(PyChk) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(JsChk) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(TsChk) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(RsChk) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(GoChk) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_truthy(ErlChk) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(CppChk) of true -> CmpChk; false -> nil end;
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
                                xar_st_report(
                                    "t9a-fixes",
                                    Ok,
                                    case al_truthy(Ok) of
                                        true -> "H14 aliased &rest elements, H15 narrowed union/nullable returns, H16 packed &rest lambdas, H17 (or T nil) nullables across all 8 targets + py/js run=44 + TS/gofmt/rustc/erlc/g++ -std=c++20 (t9a_or_basic_ok too)";
                                        false ->
                                            (xar_st_m_okstrs([("py-syn")('py-syn-ok', 'py-syn-err'), ("js-syn")('js-syn-ok', 'js-syn-err'), ("ts")('ts-ok', 'ts-err'), ("go")('go-ok', 'go-err'), ("rs")('rs-ok', 'rs-err'), ("erl")('erl-ok', 'erl-err'), ("cpp")('cpp-ok', 'cpp-err'), ("or-cpp")('orc-ok', 'orc-err')]) ++ " py-run=" ++ xar_st_m_tf(PyRun) ++ " js-run=" ++ case al_truthy(JsRun) of
                                        true -> "t";
                                        false -> ("nil(" ++ al_car(al_cdr(Jr)) ++ "|" ++ al_nth(2, Jr) ++ ")")
                                    end ++ xar_st_m_flags([("py")(PyChk), ("js")(JsChk), ("ts-c")(TsChk), ("rs-c")(RsChk), ("go-c")(GoChk), ("erl-c")(ErlChk), ("cpp-c")(CppChk), ("cmp")(CmpChk)]))
                                    end
                                )
                            end]
                        )
                    )
                end]
            )
    end.

%% Build a `depth`-deep nested `(pt-x (pt-x ... p))` Alien expression to verify O(N) rendering (C-C7 regression guard).
xar_st_cpp_nest_acc(Depth, Inner) ->
    case (Depth =< 0) of
        true -> Inner;
        false -> xar_st_cpp_nest_acc(al_wrap((Depth - 1)), ("(pt-x " ++ Inner ++ ")"))
    end.

%% Self-test compiling and executing C++20 regression programs under both `g++ -std=c++20 -Wall -Wextra -Werror` and `clang++ -std=c++20 -Wall -Wextra -Werror` covering C-C1..C-C7, C-H1..C-H9, and C-M1..C-M4.
% !caps: (!io !fs !exec)
xar_st_cpp_regress(Td) ->
    BidiRlo = (bytes_byte(226) ++ bytes_byte(128) ++ bytes_byte(174)),
    NulStr = ("a" ++ bytes_byte(0) ++ "b"),
    RegSrc = (";; Trailing backslash comment should not splice the next line \\\n" ++ ";; Trailing backslash with spaces \\   \n" ++ "(def after-bs-doc ((x i64)) -> i64 (+ x 1))\n\n" ++ ";; C-C6: Forward references to def, defmacro, struct, data, type, and inferred multi-return.\n" ++ "(def call-fwd ((p LatePair)) -> i64\n" ++ "  (bind (a b) (late-mv (latepair-x p))\n" ++ "    (+ a b (late-mac 3))))\n" ++ "(type LateInt i64)\n" ++ "(struct LatePair (x LateInt) (y LateInt))\n" ++ "(def late-mv (n) (if (> n 0) (values n (+ n 1)) (values 0 0)))\n" ++ "(defmacro late-mac (v) (+ v 10))\n\n" ++ ";; C-C3 & C-H6: Generic ADT whose type params match variant names + nested generic ADT match.\n" ++ "(data (Result ok err) (Ok (val ok)) (Err (err err)))\n" ++ "(data (Option a) (None) (Some (val a)))\n" ++ "(def (result-unwrap-or ok err) ((r (Result ok err)) (d ok)) -> ok\n" ++ "  (match r ((Ok v) v) ((Err _) d)))\n" ++ "(def nested-gen-match ((o (Option (Result i64 str)))) -> i64\n" ++ "  (match o (None -1) ((Some r) (match r ((Ok n) n) ((Err _) -2)))))\n\n" ++ ";; C-C1: Guarded or-pattern with 4 bindings (>120 bytes, must not truncate with ...).\n" ++ "(struct Quad (alpha-field i64) (beta-field i64) (gamma-field i64) (delta-field i64))\n" ++ "(def guarded-or-long ((q Quad)) -> i64\n" ++ "  (match q\n" ++ "    ((or (Quad alpha-field beta-field gamma-field delta-field)\n" ++ "         (Quad delta-field gamma-field beta-field alpha-field))\n" ++ "     :when (> (+ alpha-field beta-field gamma-field delta-field) 10)\n" ++ "     (+ alpha-field beta-field gamma-field delta-field))\n" ++ "    (_ 0)))\n\n" ++ ";; C-C4 & C-C5: Top-level init lambda uses [] and escaping closure captures by value [=].\n" ++ "(defvar top-val (let ((a 20)) (+ a 22)))\n" ++ "(def make-adder ((k i64)) -> (fn (i64) i64)\n" ++ "  (lambda ((x i64)) -> i64 (+ x k)))\n" ++ "(def use-future ((k i64)) (force (future (+ k 5))))\n" ++ "(+ 1 2)\n\n" ++ ";; C-H1 & C-H2 + MEDIUM-3: 64-bit literals, floored div/mod, 61-bit fixnum wrap, masked shifts.\n" ++ "(def arith-check () -> i64\n" ++ "  (let* ((big (+ 2000000000 2000000000))\n" ++ "         (sh (fxshl 1 40))\n" ++ "         (d1 (/ -7 2))\n" ++ "         (m1 (mod -7 2))\n" ++ "         (d2 (/ 7 -2))\n" ++ "         (m2 (mod 7 -2))\n" ++ "         (ms1 (fxshl 1 65))\n" ++ "         (ms2 (fxshr -16 66))\n" ++ "         (ms3 (fxshl 1 62))\n" ++ "         (ms4 (fxshl 1 -1))\n" ++ "         (ms5 (fxshl 1 60))\n" ++ "         (ms6 (fxshr -16 -62))\n" ++ "         (wrap-add (fx+ 1152921504606846975 1))\n" ++ "         (wrap-neg (fx- -1152921504606846976))\n" ++ "         (wrap-div (fx/ -1152921504606846976 -1))\n" ++ "         (plain-neg (- -1152921504606846976)))\n" ++ "    (if (and (= big 4000000000) (= sh 1099511627776)\n" ++ "             (= d1 -4) (= m1 1) (= d2 -4) (= m2 -1)\n" ++ "             (= ms1 2) (= ms2 -4) (= ms3 0) (= ms4 0)\n" ++ "             (= ms5 -1152921504606846976) (= ms6 -4)\n" ++ "             (= wrap-add -1152921504606846976)\n" ++ "             (= wrap-neg -1152921504606846976)\n" ++ "             (= wrap-div -1152921504606846976)\n" ++ "             (= plain-neg 1152921504606846976))\n" ++ "      1 0)))\n\n" ++ ";; C-H3: Integer switch on static i64 and dynamic AlVal (non-int must NOT hit case 0).\n" ++ "(def case-i64 ((k i64)) -> i64\n" ++ "  (case k (0 100) (2 200) (else 300)))\n" ++ "(def case-dyn (k) -> i64\n" ++ "  (case k (0 100) (2 200) (else 300)))\n\n" ++ ";; C-H4: Empty string and empty map are truthy; only nil/false are falsy.\n" ++ "(def truthy-check () -> i64\n" ++ "  (if (and (not (null \"\")) (not (null (map))) (not (null 0))\n" ++ "           (null nil) (= (if \"\" 1 0) 1) (= (if (map) 1 0) 1))\n" ++ "    1 0))\n\n" ++ ";; C-H5: Recursive struct (AlBox + ->), recursive ADT, and forward sibling struct.\n" ++ "(struct Chain (id i64) (next Chain))\n" ++ "(data IList (INil) (ICons (hd i64) (tl IList)))\n" ++ "(struct Outer (in Inner))\n" ++ "(struct Inner (v i64))\n" ++ "(def sum-ilist ((xs IList)) -> i64\n" ++ "  (match xs (INil 0) ((ICons h tl) (+ h (sum-ilist tl)))))\n" ++ "(def chain-second ((c Chain)) -> i64 (chain-id (chain-next c)))\n" ++ "(def outer-val ((o Outer)) -> i64 (inner-v (outer-in o)))\n\n" ++ ";; C-H7: Keyword symbols in expressions and match arms.\n" ++ "(def kw-check ((k sym)) -> i64\n" ++ "  (match k (:code 10) (:ok 20) (_ 0)))\n" ++ "(def kw-val () -> sym :code)\n\n" ++ ";; C-H8: Slash defs, C macros, qualified preds, shadowed top-level dedup.\n" ++ "(module submod\n" ++ "  (data Leaf (MkLeaf (x i64)))\n" ++ "  (def val () -> i64 5))\n" ++ "(def |submod/extra| () -> i64 9)\n" ++ "(def macro-names ((errno i64) (NULL i64) (EOF i64) (stdin i64) (SIZE_MAX i64)) -> i64\n" ++ "  (+ errno NULL EOF stdin SIZE_MAX))\n" ++ "(def check-sub-pred (x) -> bool (submod/mkleaf-p x))\n" ++ "(def dup-fn () -> i64 1)\n" ++ "(def dup-fn () -> i64 2)\n\n" ++ ";; C-H9 & C-M1..C-M4: Empty data, 1-var bind, mutable nil/bind/match, (or) bool, al_eq match, NUL/??/bidi, single-eval cmp.\n" ++ "(data Empty)\n" ++ "(def nil-ens () -> (? i64) (ensures (null result)) nil)\n" ++ "(def noreturn-check ((b bool)) -> i64 !io\n" ++ "  (if b (return-val 1) (if nil (error \"boom\") 42)))\n" ++ "(def mut-checks () -> i64\n" ++ "  (let ((x nil) (calls 0))\n" ++ "    (setq x 7)\n" ++ "    (bind (b1) 35\n" ++ "      (setq b1 (+ b1 1))\n" ++ "      (let* ((mres (let ((orig 10))\n" ++ "                     (match orig (v (setq orig 99) (setq v (+ v 1)) v))))\n" ++ "             (or-res (if (or) 1 2))\n" ++ "             (eq-res (match \"hi\" (0 1) (\"hi\" 2) (_ 3)))\n" ++ "             (cmp-ok (< 0 (progn (setq calls (+ calls 1)) 5) 10))\n" ++ "             (nul-s \"" ++ NulStr ++ "\")\n" ++ "             (tri-s \"??=??/\")\n" ++ "             (bidi-s \"x" ++ BidiRlo ++ "y\"))\n" ++ "        (if (and (= x 7) (= b1 36) (= mres 11) (= or-res 2) (= eq-res 2)\n" ++ "                 cmp-ok (= calls 1) (= (len nul-s) 3) (= (byte nul-s 2) 98)\n" ++ "                 (= (len tri-s) 6) (> (len bidi-s) 2))\n" ++ "          1 0)))))\n\n" ++ ";; Opus audit HIGH-1..2 & MEDIUM-1..4 regressions.\n" ++ ";; HIGH-1: equal/eq with nil and strings must not trigger -Wnonnull or SEGV in string_view(nullptr).\n" ++ "(def nil-eq-check ((s str)) -> i64\n" ++ "  (if (and (equal nil nil) (not (equal s nil)) (not (equal nil s))\n" ++ "           (eq nil nil) (not (eq s nil)) (not (eq nil s)))\n" ++ "    1 0))\n" ++ ";; HIGH-2: ternary with dynamic AlVal vs int64_t must not be ambiguous.\n" ++ "(def dyn-id (x) x)\n" ++ "(def tern-alval ((n i64)) -> i64\n" ++ "  (let* ((y (dyn-id n))\n" ++ "         (z (if (= y 0) 7 y)))\n" ++ "    z))\n" ++ ";; MEDIUM-1: module calling later top-level helper + top-level struct referencing later module type.\n" ++ "(module mod-top-fwd\n" ++ "  (def call-late ((x i64)) -> i64 (late-top-helper x)))\n" ++ "(def pre-mod-fn ((x i64)) -> i64 (+ x 1))\n" ++ "(module mod-mid-ty\n" ++ "  (struct MidInner (v i64))\n" ++ "  (def mk-mid ((x i64)) -> MidInner (make-midinner x)))\n" ++ "(struct UsesMid (in mod-mid-ty/MidInner))\n" ++ "(def late-top-helper ((x i64)) -> i64 (+ x 100))\n" ++ "(def read-uses-mid ((u UsesMid)) -> i64 (mod-mid-ty/midinner-v (usesmid-in u)))\n" ++ ";; MEDIUM-2: 1-var bind from tuple/multi-value extracts std::get<0>.\n" ++ "(def two-vals () (values 1 2))\n" ++ "(def bind-one-mv () -> i64\n" ++ "  (bind (a) (two-vals)\n" ++ "    (bind (b) (values 10 20)\n" ++ "      (+ a b))))\n" ++ ";; MEDIUM-4: concrete & generic recursive binary trees with recursive first field + 1-field nested variant.\n" ++ "(data T2 (L2) (N2 (l T2) (v i64) (r T2)))\n" ++ "(def build2 ((n i64)) -> T2\n" ++ "  (if (<= n 0) (L2) (N2 (build2 (- n 1)) n (L2))))\n" ++ "(def sum2 ((t T2)) -> i64\n" ++ "  (match t ((L2) 0) ((N2 l v r) (+ (sum2 l) v (sum2 r)))))\n" ++ "(data (Tree a) (TLeaf) (TBranch (l (Tree a)) (v a) (r (Tree a))))\n" ++ "(def build-tree ((n i64)) -> (Tree i64)\n" ++ "  (if (<= n 0) (TLeaf) (TBranch (build-tree (- n 1)) n (TLeaf))))\n" ++ "(def (sum-tree a) ((t (Tree a))) -> i64\n" ++ "  (match t ((TLeaf) 0) ((TBranch l v r) (+ (sum-tree l) (int v) (sum-tree r)))))\n" ++ "(data Expr (Lit (n i64)) (Neg (inner Expr)))\n" ++ "(def eval-expr ((e Expr)) -> i64\n" ++ "  (match e ((Lit n) n) ((Neg inner) (- (eval-expr inner)))))\n" ++ "(def double-neg () -> i64 (eval-expr (Neg (Neg (Lit 42)))))\n" ++ ";; R12 AlVal multi-value mixed if + len on AlVal holding std::string.\n" ++ "(def mv-mixed-if ((c bool)) -> i64\n" ++ "  (bind (a) (if c (values 10 20) 30) a))\n" ++ "(def mv-mixed-if-str ((c bool)) -> i64\n" ++ "  (bind (a) (if c (values \"hello\" 20) \"yo\") (len a)))\n" ++ "(def mv-mixed-if-het ((c bool)) -> i64\n" ++ "  (bind (a) (if c (values (dyn-id \"hello\") 20) \"yo\") (len a)))\n" ++ "(def len-alval-str ((s str)) -> i64\n" ++ "  (let ((z (dyn-id s))) (len z)))\n" ++ "(def ret-mv-single () -> i64 (values 77 88))\n" ++ "(def packed-tup () -> (tuple i64 i64) (vec 7 8))\n" ++ "(def hide-val (x) x)\n" ++ "(def check-tup-not-int () -> bool (eq (hide-val (packed-tup)) 7))\n"),
    DriverCpp = ("\n#include <cstdio>\n" ++ "int main() {\n" ++ "  int ok = 1;\n" ++ "  ok &= (after_bs_doc(41) == 42);\n" ++ "  ok &= (call_fwd(make_latepair(5, 0)) == 24);\n" ++ "  ok &= (result_unwrap_or(Result<int64_t, std::string>(Ok<int64_t, std::string>{42}), int64_t{0}) == 42);\n" ++ "  ok &= (nested_gen_match(Option<Result<int64_t, std::string>>(Some<Result<int64_t, std::string>>{Ok<int64_t, std::string>{77}})) == 77);\n" ++ "  ok &= (guarded_or_long(make_quad(1, 2, 3, 5)) == 11);\n" ++ "  ok &= (guarded_or_long(make_quad(1, 1, 1, 1)) == 0);\n" ++ "  ok &= (al_int(top_val) == 42);\n" ++ "  auto add30 = make_adder(30);\n" ++ "  ok &= (add30(12) == 42);\n" ++ "  ok &= (al_int(use_future(37)) == 42);\n" ++ "  ok &= (arith_check() == 1);\n" ++ "  ok &= (case_i64(0) == 100 && case_i64(2) == 200 && case_i64(9) == 300);\n" ++ "  ok &= (case_dyn(int64_t{2}) == 200 && case_dyn(AlVal(int64_t{2})) == 200 && case_dyn(AlVal(\"hi\")) == 300 && case_dyn(AlVal(nullptr)) == 300);\n" ++ "  ok &= (truthy_check() == 1);\n" ++ "  ok &= (chain_second(make_chain(10, make_chain(20, nullptr))) == 20);\n" ++ "  ok &= (sum_ilist(ICons{10, ICons{32, INil{}}}) == 42);\n" ++ "  ok &= (outer_val(make_outer(make_inner(88))) == 88);\n" ++ "  ok &= (kw_check(kw_val()) == 10 && kw_check(al_sym(\":ok\")) == 20);\n" ++ "  ok &= (submod_div_extra() == 9 && submod::val() == 5);\n" ++ "  ok &= (macro_names(1, 2, 3, 4, 5) == 15);\n" ++ "  ok &= (check_sub_pred(submod::MkLeaf{3}) && !check_sub_pred(int64_t{3}));\n" ++ "  ok &= (dup_fn() == 2);\n" ++ "  Empty e_val{}; (void)e_val;\n" ++ "  ok &= (!nil_ens().has_value());\n" ++ "  ok &= (mut_checks() == 1);\n" ++ "  ok &= (nil_eq_check(\"hi\") == 1);\n" ++ "  ok &= (tern_alval(0) == 7 && tern_alval(5) == 5);\n" ++ "  ok &= (mod_top_fwd::call_late(5) == 105 && pre_mod_fn(41) == 42 && read_uses_mid(make_usesmid(mod_mid_ty::mk_mid(33))) == 33);\n" ++ "  ok &= (bind_one_mv() == 11);\n" ++ "  ok &= (sum2(build2(4)) == 10 && sum_tree(build_tree(4)) == 10 && double_neg() == 42);\n" ++ "  ok &= (mv_mixed_if(true) == 10 && mv_mixed_if(false) == 30);\n" ++ "  ok &= (mv_mixed_if_str(true) == 5 && mv_mixed_if_str(false) == 2);\n" ++ "  ok &= (mv_mixed_if_het(true) == 5 && mv_mixed_if_het(false) == 2);\n" ++ "  ok &= (len_alval_str(\"hello!\") == 6 && len_alval_str(std::string(\"a\\0b\", 3)) == 3 && len_alval_str(\"\") == 0);\n" ++ "  ok &= (ret_mv_single() == 77);\n" ++ "  ok &= (!check_tup_not_int());\n" ++ "  std::printf(ok ? \"CPP20_REGRESS_OK\\n\" : \"CPP20_REGRESS_FAIL\\n\");\n" ++ "  return ok ? 0 : 1;\n" ++ "}\n"),
    DosSrc = ("(struct Pt (x Pt))\n(def deep ((p Pt)) " ++ xar_st_cpp_nest_acc(24, "p") ++ ")\n"),
    PresReg = xar_parse_lisp(RegSrc),
    PresDos = xar_parse_lisp(DosSrc),
    case (al_null(al_car(PresReg)) orelse al_null(al_car(PresDos))) of
        true -> xar_st_report("cpp-regress", nil, "failed to parse cpp-regress sources");
        false ->
            T0 = sys_time_ns(),
            DosOk = begin
                DosCpp = xar_st_m_r(al_cdr(PresDos), "cpp", nil),
                Ms = xar_ms_since(T0),
                case (Ms < 250) of true -> xar_str_contains_p(DosCpp, "p.x->x->x"); false -> nil end
            end,
            RegRes = begin
                CppCode = xar_st_m_rs(RegSrc, al_cdr(PresReg), "cpp", true),
                CppCode
            end,
            TxtOk = xar_st_m_chk(
                RegRes,
                [a__has(
                    "OkT",
                    "ErrT",
                    "AlBox<Chain>",
                    "AlBox<IList>",
                    "std::monostate",
                    "[[noreturn]]",
                    "std::string(\"a\\000b\", 3)",
                    "?\\?=",
                    "\\342\\200\\256",
                    "xar_init_",
                    "[]() -> int",
                    "// effects: !io"
                ), a__no("... return", "__xar_", "__v")]
            ),
            Cp = xar_path_join(Td, "cpp_regress.cpp"),
            write_file(Cp, (RegRes ++ DriverCpp)),
            {values, GOk, GErr} = xar_compile_run_cpp("g++", Cp, Td, "CPP20_REGRESS_OK\n"),
            {values, COk, CErr} = xar_compile_run_cpp("clang++", Cp, Td, "CPP20_REGRESS_OK\n"),
            xar_safe_unlink(Cp),
            AllOk = case al_truthy(DosOk) of
                true ->
                    case al_truthy(TxtOk) of
                        true ->
                            case al_truthy(GOk) of true -> COk; false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end,
            xar_st_report(
                "cpp-regress",
                AllOk,
                case al_truthy(AllOk) of
                    true -> ("g++(-Werror)=" ++ xar_okstr(GOk, GErr) ++ " clang++(-Werror)=" ++ xar_okstr(COk, CErr) ++ ", C-C1..C-C7/C-H1..C-H9/C-M1..C-M4 exec & depth-24 O(N) ok");
                    false -> ("dos=" ++ xar_st_m_tf(DosOk) ++ " txt=" ++ xar_st_m_tf(TxtOk) ++ " g++=" ++ xar_okstr(GOk, GErr) ++ " clang++=" ++ xar_okstr(COk, CErr) ++ " ge=" ++ GErr ++ " ce=" ++ CErr)
                end
            )
    end.

%% Alien source exercising every Wave-T9B typing form: effect-parameterized `struct`/`data`/`type`
%% declarations and their `!io` applications, plus all six length-indexed vector annotations.
xar_st_t9b_src() ->
    ("(struct (Router !e) (id i64))\n" ++ "(struct (Route v w !e) (k v) (val w))\n" ++ "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" ++ "(type RouterIo (Router !io))\n" ++ "(type RouterPure (Router ()))\n" ++ "(type RouteIo (Route str i64 !io))\n" ++ "(type RouteFs (Route str i64 (!io !fs)))\n" ++ "(type ResIo (Res i64 !io))\n" ++ "(type Cells (f64-vec 4))\n" ++ "(type Tags (vec str 3))\n" ++ "(type Mask (u8-vec 8))\n" ++ "(type Counts (i64-vec 5))\n" ++ "(type Mixf (f32-vec 6))\n" ++ "(type Idx (i32-vec 7))\n" ++ "(type Grid (vec (vec i64 2) 3))\n" ++ "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" ++ "(def t9b-router-id ((r (Router !io))) -> i64 (Router-id r))\n" ++ "(def t9b-route-key ((r (Route str i64 !io))) -> str (Route-k r))\n" ++ "(def t9b-board-cells ((b Board)) -> (f64-vec 4) (Board-cells b))\n" ++ "(def t9b-tag-count ((ts (vec str 3))) -> i64 (len ts))\n" ++ "(def t9b-cells-len ((cs (f64-vec 4))) -> i64 (len cs))\n" ++ "(def t9b-mask-len ((m (u8-vec 8))) -> i64 (len m))\n" ++ "(def t9b-grid-rows ((g (vec (vec i64 2) 3))) -> i64 (len g))\n" ++ "(def t9b-demo () -> i64\n" ++ "  (+ (+ (t9b-tag-count (vec \"a\" \"b\" \"c\")) (t9b-cells-len (vec 1.0 2.0 3.0 4.0)))\n" ++ "     (t9b-mask-len (vec 1 2 3 4 5 6 7 8))))\n").

%% Type-only Wave-T9B source whose Rust view is self-contained, so `rustc` type-checks the erased
%% effect parameters and the `[T; N]` length-indexed arrays for real.
xar_st_t9b_rs_src() ->
    ("(struct (Router !e) (id i64))\n" ++ "(struct (Route v w !e) (k v) (val w))\n" ++ "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" ++ "(type RouterIo (Router !io))\n" ++ "(type RouterPure (Router ()))\n" ++ "(type RouteIo (Route str i64 !io))\n" ++ "(type RouteFs (Route str i64 (!io !fs)))\n" ++ "(type ResIo (Res i64 !io))\n" ++ "(type Cells (f64-vec 4))\n" ++ "(type Mask (u8-vec 8))\n" ++ "(type Counts (i64-vec 5))\n" ++ "(type Mixf (f32-vec 6))\n" ++ "(type Idx (i32-vec 7))\n" ++ "(type Tags (vec str 3))\n" ++ "(type Grid (vec (vec i64 2) 3))\n" ++ "(def t9b-rs-cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n" ++ "(def t9b-rs-mask ((m (u8-vec 8))) -> (u8-vec 8) m)\n" ++ "(def t9b-rs-counts ((c (i64-vec 5))) -> (i64-vec 5) c)\n" ++ "(def t9b-rs-mix ((m (f32-vec 6))) -> (f32-vec 6) m)\n" ++ "(def t9b-rs-idx ((i (i32-vec 7))) -> (i32-vec 7) i)\n" ++ "(def t9b-rs-tags ((ts (vec str 3))) -> (vec str 3) ts)\n" ++ "(def t9b-rs-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3) g)\n" ++ "(def t9b-rs-router ((r (Router !io))) -> (Router !io) r)\n" ++ "(def t9b-rs-route ((r (Route str i64 !io))) -> (Route str i64 !io) r)\n" ++ "(def t9b-rs-res ((r (Res i64 !io))) -> (Res i64 !io) r)\n").

%% Python tail invoking the rendered demo so the length-indexed view runs end to end under python3.
xar_st_t9b_py_tail() ->
    "print(t9b_demo())\n".

%% Node tail invoking the rendered demo so the JSDoc view runs end to end under node.
xar_st_t9b_js_tail() ->
    "console.log(String(t9bDemo()));\n".

%% Assert the Python view erases `!e`/`!io` from class and alias type parameters and spells every
%% length-indexed vector as an imported `Annotated[list[T], N]`.
xar_st_t9b_py_ok(Py) ->
    xar_st_m_chk(
        Py,
        [a__has(
            "from typing import Annotated",
            "class Route(Generic[V, W]):",
            "type RouterIo = Router",
            "type RouterPure = Router",
            "type RouteIo = Route[str, int]",
            "type RouteFs = Route[str, int]",
            "type ResIo = Res[int]",
            "type Cells = Annotated[list[float], 4]",
            "type Tags = Annotated[list[str], 3]",
            "type Mask = Annotated[list[int], 8]",
            "type Counts = Annotated[list[int], 5]",
            "type Mixf = Annotated[list[float], 6]",
            "type Idx = Annotated[list[int], 7]",
            "type Grid = Annotated[list[Annotated[list[int], 2]], 3]",
            "    cells: Annotated[list[float], 4]",
            "    tags: Annotated[list[str], 3]",
            "def t9b_router_id(r: Router) -> int:",
            "def t9b_route_key(r: Route[str, int]) -> str:",
            "def t9b_board_cells(b: Board) -> Annotated[list[float], 4]:",
            "def t9b_grid_rows(g: Annotated[list[Annotated[list[int], 2]], 3]) -> int:"
        ), a__no("Io]", "class Router(Generic")]
    ).

%% Assert the JSDoc view drops effect arguments from `@typedef` applications and spells a
%% length-indexed `(vec T N)` as `Array<T>` (JSDoc types carry no comments) with typed arrays intact.
xar_st_t9b_js_ok(Js) ->
    xar_st_m_chk(
        Js,
        [a__has(
            "/** @typedef {Router} RouterIo */",
            "/** @typedef {Route<string, bigint>} RouteIo */",
            "/** @typedef {Res<bigint>} ResIo */",
            "/** @typedef {Float64Array} Cells */",
            "/** @typedef {Array<string>} Tags */",
            "/** @typedef {Uint8Array} Mask */",
            "/** @typedef {bigint[]} Counts */",
            "/** @typedef {Float32Array} Mixf */",
            "/** @typedef {Int32Array} Idx */",
            "/** @typedef {Array<Array<bigint>>} Grid */",
            "@param {Router} r",
            "@param {Route<string, bigint>} r"
        ), a__no("<Io>", "Io>")]
    ).

%% Assert the TypeScript view erases effect arguments and carries every vector length in a
%% `/* len=N */` comment, parenthesizing a commented element before the array suffix.
xar_st_t9b_ts_ok(Ts) ->
    xar_st_m_chk(
        Ts,
        [a__has(
            "export interface Route<V, W> {",
            "export type RouterIo = Router;",
            "export type RouterPure = Router;",
            "export type RouteIo = Route<string, bigint>;",
            "export type RouteFs = Route<string, bigint>;",
            "export type ResIo = Res<bigint>;",
            "export type Cells = Float64Array /* len=4 */;",
            "export type Tags = readonly string[] /* len=3 */;",
            "export type Mask = Uint8Array /* len=8 */;",
            "export type Counts = bigint[] /* len=5 */;",
            "export type Mixf = Float32Array /* len=6 */;",
            "export type Idx = Int32Array /* len=7 */;",
            "export type Grid = readonly (readonly bigint[] /* len=2 */)[] /* len=3 */;",
            "  readonly cells: Float64Array /* len=4 */;",
            "  readonly tags: readonly string[] /* len=3 */;",
            "export function t9bRouterId(r: Router): bigint {",
            "export function t9bTagCount(ts: readonly string[] /* len=3 */): bigint {"
        ), a__no("<Io>")]
    ).

%% Assert the Rust view erases effect parameters from struct and alias generics and lowers every
%% length-indexed vector to a native fixed-size array `[T; N]`.
xar_st_t9b_rs_ok(Rs, RsLive) ->
    case al_truthy(xar_st_m_chk(
        Rs,
        [a__has(
            "pub struct Route<V, W> {",
            "pub type RouterIo = Router;",
            "pub type RouteIo = Route<String, i64>;",
            "pub type ResIo = Res<i64>;",
            "pub type Cells = [f64; 4];",
            "pub type Tags = [String; 3];",
            "pub type Grid = [[i64; 2]; 3];",
            "    pub cells: [f64; 4],"
        ), a__no("<Io>")]
    )) of
        true ->
            xar_has_all(
                RsLive,
                "pub type RouterPure = Router;",
                "pub type RouteFs = Route<String, i64>;",
                "pub type Mask = [u8; 8];",
                "pub type Counts = [i64; 5];",
                "pub type Mixf = [f32; 6];",
                "pub type Idx = [i32; 7];",
                "pub fn t9b_rs_cells(c: [f64; 4]) -> [f64; 4] {",
                "pub fn t9b_rs_mask(m: [u8; 8]) -> [u8; 8] {",
                "pub fn t9b_rs_grid(g: [[i64; 2]; 3]) -> [[i64; 2]; 3] {",
                "pub fn t9b_rs_router(r: Router) -> Router {",
                "pub fn t9b_rs_route(r: Route<String, i64>) -> Route<String, i64> {",
                "pub fn t9b_rs_res(r: Res<i64>) -> Res<i64> {"
            );
        false -> nil
    end.

%% Assert the Go view erases effect arguments from instantiations and documents each slice length in
%% a `/* len=N */` comment, keeping a nested length with its own `[]`.
xar_st_t9b_go_ok(GoOut) ->
    xar_st_m_chk(
        GoOut,
        [a__has(
            "type Route[V any, W any] struct {",
            "type RouterIo = Router",
            "type RouterPure = Router",
            "type RouteIo = Route[string, int64]",
            "type RouteFs = Route[string, int64]",
            "type ResIo = Res[int64]",
            "type Cells = []float64 /* len=4 */",
            "type Tags = []string /* len=3 */",
            "type Mask = []uint8 /* len=8 */",
            "type Counts = []int64 /* len=5 */",
            "type Mixf = []float32 /* len=6 */",
            "type Idx = []int32 /* len=7 */",
            "type Grid = [] /* len=3 */ []int64 /* len=2 */",
            "\tCells []float64 /* len=4 */",
            "func t9bRouterId(r Router) int64 {",
            "func t9bCellsLen(cs []float64 /* len=4 */) int64 {"
        ), a__no("[Io]")]
    ).

%% Assert the Erlang view erases the effect argument of a record-backed type and emits real `-type`
%% attributes for the length-indexed vectors, whose lists carry no length.
xar_st_t9b_erl_ok(ErlOut) ->
    xar_st_m_chk(
        ErlOut,
        [a__has(
            "-export_type([cells/0, tags/0, mask/0, counts/0, mixf/0, idx/0, grid/0]).",
            "-type cells() :: list(float()).",
            "-type tags() :: list(string()).",
            "-type mask() :: list(integer()).",
            "-type counts() :: list(integer()).",
            "-type mixf() :: list(float()).",
            "-type idx() :: list(integer()).",
            "-type grid() :: list(list(integer())).",
            "%% -type routerio() :: router().",
            "%% -type routerpure() :: router().",
            "%% -type routeio() :: route(string(), integer()).",
            "%% -type routefs() :: route(string(), integer()).",
            "%% -type resio() :: res(integer()).",
            "% -spec t9b_router_id(router()) -> integer().",
            "% -spec t9b_cells_len(list(float())) -> integer()."
        ), a__no("router(io())", "f64_vec(", "%% -type cells")]
    ).

%% Assert the C++20 view erases effect arguments from alias templates and documents each
%% `std::vector` length in a non-nesting `/* len=N */` comment.
xar_st_t9b_cpp_ok(CppOut) ->
    xar_st_m_chk(
        CppOut,
        [a__has(
            "using RouterIo = Router;",
            "using RouterPure = Router;",
            "using RouteIo = Route<std::string, int64_t>;",
            "using RouteFs = Route<std::string, int64_t>;",
            "using ResIo = Res<int64_t>;",
            "using Cells = std::vector<double> /* len=4 */;",
            "using Tags = std::vector<std::string> /* len=3 */;",
            "using Mask = std::vector<uint8_t> /* len=8 */;",
            "using Counts = std::vector<int64_t> /* len=5 */;",
            "using Mixf = std::vector<float> /* len=6 */;",
            "using Idx = std::vector<int32_t> /* len=7 */;",
            "using Grid = std::vector<std::vector<int64_t> /* len=2 */> /* len=3 */;",
            "  std::vector<double> /* len=4 */ cells;",
            "[[nodiscard]] int64_t t9b_router_id(Router r) {"
        ), a__no("Router<")]
    ).

%% Assert both compact rewriters round-trip every Wave-T9B form verbatim (effect parameters and
%% vector lengths preserved) and still re-read as Alien.
xar_st_t9b_cmp_ok(CmpSrc, CmpAst) ->
    case (not al_null(al_car(xar_parse_lisp(CmpSrc)))) of
        true ->
            case (not al_null(al_car(xar_parse_lisp(CmpAst)))) of
                true ->
                    case al_truthy(xar_has_all(
                        CmpSrc,
                        "(struct (Router !e) (id i64))",
                        "(struct (Route v w !e) (k v) (val w))",
                        "(data (Res a !e) (Ok (v a)) (Err (m str)))",
                        "(type RouterIo (Router !io))",
                        "(type RouterPure (Router ()))",
                        "(type RouteIo (Route str i64 !io))",
                        "(type RouteFs (Route str i64 (!io !fs)))",
                        "(type Cells (f64-vec 4))",
                        "(type Grid (vec (vec i64 2) 3))",
                        "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))",
                        "(def t9b-tag-count ((ts (vec str 3))) -> i64"
                    )) of
                        true ->
                            xar_has_all(
                                CmpAst,
                                "(struct (router !e) (id i64))",
                                "(struct (route v w !e) (k v) (val w))",
                                "(type routerio (router !io))",
                                "(type routerpure (router nil))",
                                "(type routeio (route str i64 !io))",
                                "(type routefs (route str i64 (!io !fs)))",
                                "(type cells (f64-vec 4))",
                                "(type grid (vec (vec i64 2) 3))",
                                "(def t9b-tag-count ((ts (vec str 3))) -> i64"
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Wave-T9B external-constructor fixture: `ExtRouter` and `ExtBox` are imported, so the renderer cannot resolve
%% their headers and must still erase a declared `!e`, a concrete capability `!io`, `!pure`, and `()` across
%% functions AND `struct`/`data`/`type` declarations (including single-field structs), while keeping `!Node`
%% uniqueness arguments, real value type parameters, and Python's `Annotated` import for generic `(vec a 4)`.
xar_st_t9b_ext_src() ->
    ("(struct (ExtBox1 !e) (r (ExtRouter !e)))\n" ++ "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))\n" ++ "(type (ExtAlias !e) (ExtRouter !e))\n" ++ "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))\n" ++ "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))\n" ++ "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))\n" ++ "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))\n" ++ "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)\n" ++ "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)\n" ++ "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)\n").

%% Render the external-constructor fixture into one target view, so the erasure assertions cover all 8 targets
%% with no external toolchain and therefore no optional-tool skips.
xar_st_t9b_ext_view(Src, Forms, Lang) ->
    case (Lang =:= "go") of
        true -> O = xar_st_m_rgo(Src, Forms, nil),
        O;
        false -> case (Lang =:= "compact") of
            true -> O_1 = xar_st_m_rcmp_src(Src, Forms, #{}),
            O_1;
            false -> O_2 = xar_st_m_rs(Src, Forms, Lang, nil),
            O_2
        end
    end.

%% Assert that an imported or external type constructor erases its effect argument on every target (across functions,
%% single-field structs, data variants, and type aliases), and that generic `(vec a 4)` imports `Annotated` in Python.
xar_st_t9b_ext_ok() ->
    Src = xar_st_t9b_ext_src(),
    Pres = xar_parse_lisp(Src),
    PolySrc = "(def (t9b-poly-vec a) ((v (vec a 4))) -> i64 (len v))\n",
    PolyPres = xar_parse_lisp(PolySrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(PolyPres))) of
        true -> nil;
        false ->
            Forms = al_cdr(Pres),
            Py = xar_st_t9b_ext_view(Src, Forms, "py"),
            PyPoly = xar_st_t9b_ext_view(PolySrc, al_cdr(PolyPres), "py"),
            Js = xar_st_t9b_ext_view(Src, Forms, "js"),
            Ts = xar_st_t9b_ext_view(Src, Forms, "ts"),
            Rs = xar_st_t9b_ext_view(Src, Forms, "rust"),
            GoOut = xar_st_t9b_ext_view(Src, Forms, "go"),
            ErlOut = xar_st_t9b_ext_view(Src, Forms, "erl"),
            CppOut = xar_st_t9b_ext_view(Src, Forms, "cpp"),
            Cmp = xar_st_t9b_ext_view(Src, Forms, "compact"),
            case al_truthy(xar_st_m_has_none(Py, ["Extrouter[E]", "Extrouter[Any]", "Extbox[A, E]"])) of
                true ->
                    case al_truthy(xar_st_m_has_none(Js, ["Extrouter<E>", "Extrouter<unknown>", "Extbox<A, E>"])) of
                        true ->
                            case al_truthy(xar_st_m_has_none(Ts, ["Extrouter<E>", "Extrouter<unknown>", "<A, E>"])) of
                                true ->
                                    case al_truthy(xar_st_m_has_none(Rs, ["Extrouter<E>", "Extrouter<Val>", "<A, E>"])) of
                                        true ->
                                            case al_truthy(xar_st_m_has_none(GoOut, ["Extrouter[E]", "Extrouter[any]", "[A any, E any]"])) of
                                                true ->
                                                    case al_truthy(xar_st_m_has_none(ErlOut, ["extrouter(e())", "extrouter(any())"])) of
                                                        true ->
                                                            case al_truthy(xar_st_m_has_none(CppOut, ["Extrouter<E>", "Extrouter<AlVal>", "typename A, typename E"])) of
                                                                true ->
                                                                    case al_truthy(xar_has_all(
                                                                        PyPoly,
                                                                        "from typing import Annotated",
                                                                        "def t9b_poly_vec[A](v: Annotated[list[A], 4]) -> int:"
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xar_has_all(
                                                                                Py,
                                                                                "class ExtBox1:\n    r: Extrouter",
                                                                                "type ExtAlias = Extrouter",
                                                                                "def t9b_ext_var(r: Extrouter) -> int:",
                                                                                "def t9b_ext_io(r: Extrouter) -> int:",
                                                                                "def t9b_ext_pure(r: Extrouter) -> int:",
                                                                                "def t9b_ext_empty(r: Extrouter) -> int:",
                                                                                "def t9b_ext_ret(r: Extrouter) -> Extrouter:",
                                                                                "def t9b_ext_val[A](r: Extbox[A]) -> Extbox[A]:",
                                                                                "def t9b_ext_uniq(r: Extrouter[Node]) -> int:"
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xar_has_all(
                                                                                        Js,
                                                                                        "/** @typedef {{ tag: \"MkW\", r: Extrouter }} ExtWrap */",
                                                                                        "/** @typedef {Extrouter} ExtAlias */",
                                                                                        "/** @param {Extrouter} r @caps !e @returns {bigint} */",
                                                                                        "/** @param {Extrouter} r @caps !io @returns {bigint} */",
                                                                                        "/** @param {Extrouter} r @returns {bigint} */",
                                                                                        "/** @param {Extrouter} r @caps !e @returns {Extrouter} */",
                                                                                        "/** @template A @param {Extbox<A>} r @caps !e @returns {Extbox<A>} */",
                                                                                        "/** @param {Extrouter<Node>} r @caps !e @returns {bigint} */"
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xar_has_all(
                                                                                                Ts,
                                                                                                "export interface ExtBox1 {\n  readonly r: Extrouter;\n}",
                                                                                                "export type ExtWrap = { tag: \"MkW\"; r: Extrouter };",
                                                                                                "export type ExtAlias = Extrouter;",
                                                                                                "export function t9bExtVar(r: Extrouter): bigint {",
                                                                                                "export function t9bExtIo(r: Extrouter): bigint {",
                                                                                                "export function t9bExtPure(r: Extrouter): bigint {",
                                                                                                "export function t9bExtEmpty(r: Extrouter): bigint {",
                                                                                                "export function t9bExtRet(r: Extrouter): Extrouter {",
                                                                                                "export function t9bExtVal<A>(r: Extbox<A>): Extbox<A> {",
                                                                                                "export function t9bExtUniq(r: Extrouter<Node>): bigint {"
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xar_has_all(
                                                                                                        Rs,
                                                                                                        "pub struct ExtBox1 {\n    pub r: Extrouter,\n}",
                                                                                                        "pub fn make_extbox1(r: Extrouter) -> ExtBox1 {",
                                                                                                        "pub enum ExtWrap {\n    MkW(Extrouter),\n}",
                                                                                                        "pub type ExtAlias = Extrouter;",
                                                                                                        "pub fn t9b_ext_var(r: Extrouter) -> i64 {",
                                                                                                        "pub fn t9b_ext_io(r: Extrouter) -> i64 {",
                                                                                                        "pub fn t9b_ext_pure(r: Extrouter) -> i64 {",
                                                                                                        "pub fn t9b_ext_empty(r: Extrouter) -> i64 {",
                                                                                                        "pub fn t9b_ext_ret(r: Extrouter) -> Extrouter {",
                                                                                                        "pub fn t9b_ext_val<A>(r: Extbox<A>) -> Extbox<A> {",
                                                                                                        "pub fn t9b_ext_uniq(r: Extrouter<Node>) -> i64 {"
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xar_has_all(
                                                                                                                GoOut,
                                                                                                                "type ExtBox1 struct {\n\tR Extrouter\n}",
                                                                                                                "func makeExtbox1(r Extrouter) ExtBox1 {",
                                                                                                                "type ExtAlias = Extrouter",
                                                                                                                "func t9bExtVar(r Extrouter) int64 {",
                                                                                                                "func t9bExtIo(r Extrouter) int64 {",
                                                                                                                "func t9bExtPure(r Extrouter) int64 {",
                                                                                                                "func t9bExtEmpty(r Extrouter) int64 {",
                                                                                                                "func t9bExtRet(r Extrouter) Extrouter {",
                                                                                                                "func t9bExtVal[A any](r Extbox[A]) Extbox[A] {",
                                                                                                                "func t9bExtUniq(r Extrouter[Node]) int64 {"
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xar_has_all(
                                                                                                                        ErlOut,
                                                                                                                        "make_extbox1(R) -> #extbox1{r = R}.",
                                                                                                                        "%% -type extwrap() :: {mkw, extrouter()}.",
                                                                                                                        "%% -type extalias() :: extrouter().",
                                                                                                                        "% -spec t9b_ext_var(extrouter()) -> integer().",
                                                                                                                        "% -spec t9b_ext_io(extrouter()) -> integer().",
                                                                                                                        "% -spec t9b_ext_pure(extrouter()) -> integer().",
                                                                                                                        "% -spec t9b_ext_empty(extrouter()) -> integer().",
                                                                                                                        "% -spec t9b_ext_ret(extrouter()) -> extrouter().",
                                                                                                                        "% -spec t9b_ext_val(extbox(A)) -> extbox(A).",
                                                                                                                        "% -spec t9b_ext_uniq(extrouter(node())) -> integer()."
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xar_has_all(
                                                                                                                                CppOut,
                                                                                                                                "struct ExtBox1 {\n  Extrouter r;\n};",
                                                                                                                                "[[nodiscard]] inline ExtBox1 make_extbox1(Extrouter r) {",
                                                                                                                                "using ExtAlias = Extrouter;",
                                                                                                                                "[[nodiscard]] int64_t t9b_ext_var(Extrouter r) {",
                                                                                                                                "[[nodiscard]] int64_t t9b_ext_io(Extrouter r) {",
                                                                                                                                "[[nodiscard]] int64_t t9b_ext_pure(Extrouter r) {",
                                                                                                                                "[[nodiscard]] int64_t t9b_ext_empty(Extrouter r) {",
                                                                                                                                "[[nodiscard]] Extrouter t9b_ext_ret(Extrouter r) {",
                                                                                                                                "[[nodiscard]] Extbox<A> t9b_ext_val(Extbox<A> r) {",
                                                                                                                                "[[nodiscard]] int64_t t9b_ext_uniq([[maybe_unused]] Extrouter<Node> r) {"
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    xar_has_all(
                                                                                                                                        Cmp,
                                                                                                                                        "(struct (ExtBox1 !e) (r (ExtRouter !e)))",
                                                                                                                                        "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))",
                                                                                                                                        "(type (ExtAlias !e) (ExtRouter !e))",
                                                                                                                                        "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))",
                                                                                                                                        "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))",
                                                                                                                                        "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))",
                                                                                                                                        "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))",
                                                                                                                                        "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)",
                                                                                                                                        "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)",
                                                                                                                                        "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)"
                                                                                                                                    );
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
            end
    end.

%% Wave-T9B typing parity: effect-parameterized `struct`/`data`/`type` (`!e` erased in every target
%% type parameter list, preserved in compact), imported or external constructors (`(ExtRouter !e)`),
%% and length-indexed vectors `(vec T N)` / `(f64-vec N)` .. `(u8-vec N)` rendered idiomatically across
%% all 8 targets, with live python3 and node runs (`15`), Node TS stripping, `rustc`, `gofmt`, `erlc`
%% and `g++ -std=c++20` checks.
% !caps: (!io !fs !exec)
xar_st_t9b_types_all_langs(Td) ->
    Src = xar_st_t9b_src(),
    RsSrc = xar_st_t9b_rs_src(),
    Pres = xar_parse_lisp(Src),
    RsPres = xar_parse_lisp(RsSrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(RsPres))) of
        true -> xar_st_report("t9b-types-all-langs", nil, "parse error in t9b-types-all-langs fixtures");
        false ->
            Forms = al_cdr(Pres),
            RsForms = al_cdr(RsPres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cmp_src(':cmp-src'), cmp_ast(':cmp')),
                [begin
                    RsLive = xar_st_m_rs(RsSrc, RsForms, "rust", nil),
                    CppOut = xar_st_m_rs(Src, Forms, "cpp", nil),
                    xar_with_py_js_check(
                        Td,
                        "t9bty",
                        py,
                        js,
                        'py-syn-ok',
                        'py-syn-err',
                        'js-syn-ok',
                        'js-syn-err',
                        xar_st_m_with_val(
                            Td,
                            (ts_ok('ts-err', "t9b_typing.ts", ts, "ts"))(go_ok('go-err', "t9b_typing.go", 'go-out', "go"), rs_ok('rs-err', "t9b_typing.rs", RsLive, "rust"), erl_ok('erl-err', "alien_mod.erl", 'erl-out', "erl"), cpp_ok('cpp-err', "t9b_cpp.cpp", CppOut, "cpp")),
                            [begin
                                Nodeb = xar_which_cached("node", Td),
                                Jr = case (Nodeb =:= "") of
                                    true ->
                                        xar_skip("node", "t9b-types node", (Td ++ "/x")),
                                        [0, "15", ""];
                                    false -> sys_exec([Nodeb, "-"], (js ++ "\n" ++ xar_st_t9b_js_tail()))
                                end,
                                PyRun = xar_st_run_py(Td, "t9b-types python", py, xar_st_t9b_py_tail(), "15"),
                                JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= "15")),
                                PyChk = xar_st_t9b_py_ok(py),
                                JsChk = xar_st_t9b_js_ok(js),
                                TsChk = xar_st_t9b_ts_ok(ts),
                                RsChk = xar_st_t9b_rs_ok(rs, RsLive),
                                GoChk = xar_st_t9b_go_ok('go-out'),
                                ErlChk = xar_st_t9b_erl_ok('erl-out'),
                                CppChk = xar_st_t9b_cpp_ok(CppOut),
                                CmpOk = xar_st_t9b_cmp_ok('cmp-src', 'cmp-ast'),
                                ExtOk = xar_st_t9b_ext_ok(),
                                Ok = case al_truthy('py-syn-ok') of
                                    true ->
                                        case al_truthy('js-syn-ok') of
                                            true ->
                                                case al_truthy('ts-ok') of
                                                    true ->
                                                        case al_truthy('go-ok') of
                                                            true ->
                                                                case al_truthy('rs-ok') of
                                                                    true ->
                                                                        case al_truthy('erl-ok') of
                                                                            true ->
                                                                                case al_truthy('cpp-ok') of
                                                                                    true ->
                                                                                        case al_truthy(PyRun) of
                                                                                            true ->
                                                                                                case al_truthy(JsRun) of
                                                                                                    true ->
                                                                                                        case al_truthy(PyChk) of
                                                                                                            true ->
                                                                                                                case al_truthy(JsChk) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(TsChk) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(RsChk) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(GoChk) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(ErlChk) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_truthy(CppChk) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(CmpOk) of true -> ExtOk; false -> nil end;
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
                                xar_st_report(
                                    "t9b-types-all-langs",
                                    Ok,
                                    case al_truthy(Ok) of
                                        true -> "effect-parameterized struct/data/type (declared and imported) and length-indexed vectors across all 8 targets + py/js run=15 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok";
                                        false ->
                                            (xar_st_m_okstrs([("py-syn")('py-syn-ok', 'py-syn-err'), ("js-syn")('js-syn-ok', 'js-syn-err'), ("ts")('ts-ok', 'ts-err'), ("go")('go-ok', 'go-err'), ("rs")('rs-ok', 'rs-err'), ("erl")('erl-ok', 'erl-err'), ("cpp")('cpp-ok', 'cpp-err')]) ++ " py-run=" ++ xar_st_m_tf(PyRun) ++ " js-run=" ++ case al_truthy(JsRun) of
                                        true -> "t";
                                        false -> ("nil(" ++ al_car(al_cdr(Jr)) ++ "|" ++ al_nth(2, Jr) ++ ")")
                                    end ++ xar_st_m_flags([("py")(PyChk), ("js")(JsChk), ("ts-c")(TsChk), ("rs-c")(RsChk), ("go-c")(GoChk), ("erl-c")(ErlChk), ("cpp-c")(CppChk), ("ext")(ExtOk), ("cmp")(CmpOk)]))
                                    end
                                )
                            end]
                        )
                    )
                end]
            )
    end.

%% Alien source exercising every Wave-T9C trait form: trait declarations with method headers, impls
%% for several concrete types, and constrained generic headers (single, multiple and effect-variable).
xar_st_t9c_src() ->
    ("(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (eqv ((x a) (y a)) -> bool))\n" ++ "\n" ++ "(trait (Eq a)\n" ++ "  (same ((x a) (y a)) -> bool))\n" ++ "\n" ++ "(trait (Show a)\n" ++ "  (show ((x a)) -> str))\n" ++ "\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n" ++ "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n" ++ "\n" ++ "(impl (Ord str)\n" ++ "  (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1))\n" ++ "  (def eqv ((x str) (y str)) -> bool (equal x y)))\n" ++ "\n" ++ "(impl (Eq i64)\n" ++ "  (def same ((x i64) (y i64)) -> bool (fx= x y)))\n" ++ "\n" ++ "(impl (Show i64)\n" ++ "  (def show ((x i64)) -> str (str x)))\n" ++ "\n" ++ "(def (max-of (a Ord)) ((x a) (y a)) -> a\n" ++ "  (if (fx> (cmp x y) 0) x y))\n" ++ "\n" ++ "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64\n" ++ "  (cmp x y))\n" ++ "\n" ++ "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e\n" ++ "  (cmp x y))\n" ++ "\n" ++ "(def main () -> i64 (fx+ (max-of 3 9) (rank 1 2)))\n").

%% Python tail running the monomorphic forwarders of both `Ord` impls end to end.
xar_st_t9c_py_tail() ->
    "print(str(main()) + \":\" + str(cmp(\"a\", \"b\")))\n".

%% Node tail running the monomorphic forwarders of both `Ord` impls end to end.
xar_st_t9c_js_tail() ->
    "console.log(String(main()) + \":\" + String(cmp(\"a\", \"b\")));\n".

%% Assert the Python view renders traits as `Protocol` classes, impls as static-method bundles and a
%% constrained header as a PEP 695 bound, with a type dispatch across the two `Ord` impls.
xar_st_t9c_py_ok(Py) ->
    xar_st_m_chk(
        Py,
        [a__has(
            "from typing import Protocol",
            "class Ord[A](Protocol):",
            "    def cmp(self, x: A, y: A) -> int: ...",
            "    def eqv(self, x: A, y: A) -> bool: ...",
            "class Show[A](Protocol):",
            "def ord_i64_cmp(x: int, y: int) -> int:",
            "class Ord_i64:",
            "    cmp = staticmethod(ord_i64_cmp)",
            "class Ord_str:",
            "    cmp = staticmethod(ord_str_cmp)",
            "def cmp(x, y):",
            "    if isinstance(x, int) and not isinstance(x, bool):",
            "        return ord_i64_cmp(x, y)",
            "    return ord_str_cmp(x, y)",
            "def max_of[A: Ord](x: A, y: A) -> A:",
            "# requires: A: Eq + Ord",
            "def rank[A](x: A, y: A) -> int:",
            "def tagged[A: Ord, B: Show](x: A, y: A, tag: B) -> int:"
        ), a__no("trait(", "impl(")]
    ).

%% Assert the JavaScript view renders a trait as a JSDoc typedef, an impl as a frozen dictionary and
%% a bare trait-method call as a `typeof` dispatch.
xar_st_t9c_js_ok(Js) ->
    xar_st_m_chk(
        Js,
        [a__has(
            " * @typedef {Object} Ord",
            " * @property {(x: A, y: A) => bigint} cmp",
            " * @property {(x: A) => string} show",
            "const Ord_i64 = Object.freeze({ cmp: ordI64Cmp, eqv: ordI64Eqv });",
            "const Ord_str = Object.freeze({ cmp: ordStrCmp, eqv: ordStrEqv });",
            "function cmp(x, y) {",
            "  if (typeof x === \"bigint\") {",
            "    return ordI64Cmp(x, y);",
            "@requires A: Ord",
            "const show = showI64Show;"
        ), a__no("trait(")]
    ).

%% Assert the TypeScript view renders a trait as an exported interface, an impl as a typed dictionary
%% and constrained headers as `extends` bounds (intersection for several constraints).
xar_st_t9c_ts_ok(Ts) ->
    xar_st_m_chk(
        Ts,
        [a__has(
            "export interface Ord<A = unknown> {",
            "  cmp(x: A, y: A): bigint;",
            "  eqv(x: A, y: A): boolean;",
            "export interface Show<A = unknown> {",
            "  show(x: A): string;",
            "const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp, eqv: ordI64Eqv };",
            "const Ord_str: Ord<string> = { cmp: ordStrCmp, eqv: ordStrEqv };",
            "export function maxOf<A extends Ord>(x: A, y: A): A {",
            "export function rank<A extends Eq & Ord>(x: A, y: A): bigint {",
            "export function tagged<A extends Ord, B extends Show>(x: A, y: A, tag: B): bigint {"
        ), a__no("impl(")]
    ).

%% Assert the Rust view renders a real `trait`, real `impl` blocks and trait-bounded generics whose
%% method calls resolve through the bound.
xar_st_t9c_rs_ok(Rs) ->
    xar_st_m_chk(
        Rs,
        [a__has(
            "pub trait Ord {",
            "    fn cmp(x: Self, y: Self) -> i64;",
            "    fn eqv(x: Self, y: Self) -> bool;",
            "pub trait Show {",
            "    fn show(x: Self) -> String;",
            "impl Ord for i64 {",
            "    fn cmp(x: i64, y: i64) -> i64 {",
            "impl Ord for String {",
            "impl Eq for i64 {",
            "pub fn max_of<A: Ord + Clone>(x: A, y: A) -> A {",
            "    if (A::cmp(x.clone(), y.clone()) > 0) {",
            "pub fn rank<A: Eq + Ord + Clone>(x: A, y: A) -> i64 {",
            "pub fn tagged<A: Ord + Clone, B: Show + Clone>(x: A, y: A, tag: B) -> i64 {"
        ), a__no("pub fn al_toplevel", "pub fn cmp(x: i64")]
    ).

%% Assert the Go view renders a trait as a constraint interface, an impl as a dictionary type with a
%% conformance check, and constrained generics as bounded type parameters.
xar_st_t9c_go_ok(Go) ->
    xar_st_m_chk(
        Go,
        [a__has(
            "type Ord[A any] interface {",
            "\tcmp(x A, y A) int64",
            "\teqv(x A, y A) bool",
            "type Show[A any] interface {",
            "type OrdI64 struct{}",
            "func (OrdI64) cmp(x int64, y int64) int64 {",
            "\treturn ordI64Cmp(x, y)",
            "var _ Ord[int64] = OrdI64{}",
            "var _ Ord[string] = OrdStr{}",
            "// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)\nfunc maxOf[A any](x A, y A) A {",
            "func rank[A any](x A, y A) int64 {",
            "func tagged[A any, B any](x A, y A, tag B) int64 {",
            "func show(x any) string {"
        ), a__no("func init() {\n\ttrait")]
    ).

%% Assert the Erlang view documents the trait as callbacks, emits per-impl functions, dispatches a
%% multi-impl method with guards and forwards a single-impl one directly.
xar_st_t9c_erl_ok(Erl) ->
    xar_st_m_chk(
        Erl,
        [a__has(
            "% -callback cmp(A, A) -> integer().",
            "% -callback show(A) -> string().",
            "ord_i64_cmp(X, Y) ->",
            "ord_str_cmp(X, Y) ->",
            "cmp(X, Y) when is_integer(X) ->",
            "    ord_i64_cmp(X, Y);",
            "    ord_str_cmp(X, Y).",
            "show(X) ->",
            "% requires: A: Ord",
            "% requires: A: Eq + Ord"
        ), a__no("al_toplevel")]
    ).

%% Assert the C++20 view renders a trait as a concept over the impls' overload set, hoists the impl
%% prototypes above it and spells constrained generics as terse or `requires` template headers.
xar_st_t9c_cpp_ok(Cpp) ->
    xar_st_m_chk(
        Cpp,
        [a__has(
            "#include <concepts>",
            "concept Ord = requires(A cmp_x, A cmp_y, A eqv_x, A eqv_y) {",
            "  { cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
            "  { eqv(eqv_x, eqv_y) } -> std::convertible_to<bool>;",
            "concept Show = requires(A show_x) {",
            "[[nodiscard]] int64_t cmp(int64_t x, int64_t y);",
            "[[nodiscard]] int64_t cmp(int64_t x, int64_t y) {",
            "template <Ord A>",
            "requires (Eq<A> && Ord<A>)",
            "[[nodiscard]] int64_t rank(A x, A y) {"
        ), a__no("xar_init_")]
    ).

%% Assert both compact paths round-trip the trait, impl and constrained generic headers unchanged,
%% the source-backed path keeping the declaration casing and the AST path the parsed lowercase names.
xar_st_t9c_cmp_ok(CmpSrc, CmpAst) ->
    case al_truthy(xar_has_all(
        CmpSrc,
        "(trait (Ord a)",
        "  (cmp ((x a) (y a)) -> i64)",
        "(impl (Ord i64)",
        "(impl (Ord str)",
        "(def (max-of (a Ord)) ((x a) (y a)) -> a",
        "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64",
        "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e"
    )) of
        true ->
            xar_has_all(
                CmpAst,
                "(trait (ord a) (cmp ((x a) (y a)) -> i64)",
                "(impl (ord i64)",
                "(def cmp ((x i64) (y i64)) -> i64",
                "(def (max-of (a ord)) ((x a) (y a)) -> a",
                "(def (rank (a eq ord)) ((x a) (y a)) -> i64",
                "(def (tagged (a ord) (b show) !e)"
            );
        false -> nil
    end.

%% Alien source for the Wave-T9C edge battery: a method-free trait, an empty impl, a trait method
%% whose bare name an ordinary function already owns, an impl declared before its trait, and a
%% single-impl method reached by a bare call.
xar_st_t9c_edge_src() ->
    ("(trait (Empty a))\n" ++ "(impl (Empty i64))\n" ++ "(impl (Late i64)\n" ++ "  (def tick ((x i64)) -> i64 (fx+ x 1)))\n" ++ "(trait (Late a)\n" ++ "  (tick ((x a)) -> i64))\n" ++ "(def cmp ((a i64) (b i64)) -> i64 (fx- a b))\n" ++ "(trait (Ord a)\n" ++ "  (cmp ((x a) (y a)) -> i64))\n" ++ "(impl (Ord i64)\n" ++ "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "(trait (Show a)\n" ++ "  (show ((x a)) -> str))\n" ++ "(impl (Show i64)\n" ++ "  (def show ((x i64)) -> str (str x)))\n" ++ "(def main () -> i64 (fx+ (cmp 5 2) (tick 1)))\n").

%% Assert the edge battery renders a method-free trait as a satisfiable concept, keeps an ordinary
%% function that owns a trait method's name as the only holder of that name, and still reaches a
%% single-impl method from a bare call.
xar_st_t9c_edge_ok(Py, Rs, GoOut, Cpp) ->
    case al_truthy(xar_has_all(
        Cpp,
        "concept Empty = true;",
        "[[nodiscard]] int64_t ord_cmp(int64_t x, int64_t y);",
        "{ ord_cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
        "[[nodiscard]] int64_t cmp(int64_t a, int64_t b) {",
        "[[nodiscard]] int64_t tick(int64_t x) {"
    )) of
        true ->
            case al_truthy(xar_st_m_chk(
                Rs,
                [a__has(
                    "pub trait Empty {",
                    "pub fn cmp(a: i64, b: i64) -> i64 {",
                    "impl Ord for i64 {",
                    "pub fn tick<A: Late>(x: A) -> i64 {",
                    "    A::tick(x)"
                ), a__no("pub fn cmp(x: i64, y: i64)")]
            )) of
                true ->
                    case al_truthy(xar_st_m_chk(
                        Py,
                        [a__has(
                            "class Empty[A](Protocol):",
                            "    pass",
                            "class Empty_i64:",
                            "def cmp(a: int, b: int) -> int:",
                            "tick = late_i64_tick"
                        ), a__no("cmp = ord_i64_cmp")]
                    )) of
                        true ->
                            xar_st_m_chk(
                                GoOut,
                                [a__has(
                                    "type Empty[A any] interface {",
                                    "var _ Empty[int64] = EmptyI64{}",
                                    "func tick(x any) int64 {"
                                ), a__no("func cmp(x int64, y int64) int64 {")]
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Render and live-validate the Wave-T9C edge battery, the shapes a trait with no methods, a name
%% already owned by an ordinary function, and an impl preceding its trait would otherwise break.
% !caps: (!io !fs !exec)
xar_st_t9c_edge_check(Td) ->
    Src = xar_st_t9c_edge_src(),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> al_vec([nil, "parse error in t9c edge battery"]);
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(rs("rust"), go_out(':go'), cpp("cpp")),
                [xar_st_m_with_val(
                    Td,
                    (rs_ok('rs-err', "t9c_edge.rs", rs, "rust"))(go_ok('go-err', "t9c_edge.go", 'go-out', "go"), cpp_ok('cpp-err', "t9c_edge_cpp.cpp", cpp, "cpp")),
                    [begin
                        TxtOk = xar_st_t9c_edge_ok(py, rs, 'go-out', cpp),
                        Ok = case al_truthy('rs-ok') of
                            true ->
                                case al_truthy('go-ok') of
                                    true ->
                                        case al_truthy('cpp-ok') of true -> TxtOk; false -> nil end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        al_vec([
                            Ok,
                            (xar_st_m_okstrs([("edge-rs")('rs-ok', 'rs-err'), ("edge-go")('go-ok', 'go-err'), ("edge-cpp")('cpp-ok', 'cpp-err')]) ++ " edge-txt=" ++ xar_st_m_tf(TxtOk))
                        ])
                    end]
                )]
            )
    end.

%% Wave-T9C trait parity: lightweight traits, impls for several concrete types and constrained
%% generic headers rendered idiomatically across all 8 targets, with live python3 and node runs
%% (`8:1`), Node TS stripping, `rustc`, `gofmt`, `erlc` and `g++ -std=c++20` checks.
% !caps: (!io !fs !exec)
xar_st_t9c_traits_all_langs(Td) ->
    Src = xar_st_t9c_src(),
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xar_st_report("t9c-traits-all-langs", nil, "parse error in t9c-traits-all-langs fixture");
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), rs("rust"), go_out(':go'), erl_out("erl"), cmp_src(':cmp-src'), cmp_ast(':cmp'), cpp_out("cpp")),
                [xar_with_py_js_check(
                    Td,
                    "t9ctr",
                    py,
                    js,
                    'py-syn-ok',
                    'py-syn-err',
                    'js-syn-ok',
                    'js-syn-err',
                    xar_st_m_with_val(
                        Td,
                        (ts_ok('ts-err', "t9c_traits.ts", ts, "ts"))(go_ok('go-err', "t9c_traits.go", 'go-out', "go"), rs_ok('rs-err', "t9c_traits.rs", rs, "rust"), erl_ok('erl-err', "alien_mod.erl", 'erl-out', "erl"), cpp_ok('cpp-err', "t9c_cpp.cpp", 'cpp-out', "cpp")),
                        [begin
                            Nodeb = xar_which_cached("node", Td),
                            Jr = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "t9c-traits node", (Td ++ "/x")),
                                    [0, "8:1", ""];
                                false -> sys_exec([Nodeb, "-"], (js ++ "\n" ++ xar_st_t9c_js_tail()))
                            end,
                            PyRun = xar_st_run_py(Td, "t9c-traits python", py, xar_st_t9c_py_tail(), "8:1"),
                            JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= "8:1")),
                            PyChk = xar_st_t9c_py_ok(py),
                            JsChk = xar_st_t9c_js_ok(js),
                            TsChk = xar_st_t9c_ts_ok(ts),
                            RsChk = xar_st_t9c_rs_ok(rs),
                            GoChk = xar_st_t9c_go_ok('go-out'),
                            ErlChk = xar_st_t9c_erl_ok('erl-out'),
                            CppChk = xar_st_t9c_cpp_ok('cpp-out'),
                            CmpOk = xar_st_t9c_cmp_ok('cmp-src', 'cmp-ast'),
                            Edge = xar_st_t9c_edge_check(Td),
                            EdgeOk = al_at(Edge, 0),
                            Ok = case al_truthy('py-syn-ok') of
                                true ->
                                    case al_truthy('js-syn-ok') of
                                        true ->
                                            case al_truthy('ts-ok') of
                                                true ->
                                                    case al_truthy('go-ok') of
                                                        true ->
                                                            case al_truthy('rs-ok') of
                                                                true ->
                                                                    case al_truthy('erl-ok') of
                                                                        true ->
                                                                            case al_truthy('cpp-ok') of
                                                                                true ->
                                                                                    case al_truthy(PyRun) of
                                                                                        true ->
                                                                                            case al_truthy(JsRun) of
                                                                                                true ->
                                                                                                    case al_truthy(PyChk) of
                                                                                                        true ->
                                                                                                            case al_truthy(JsChk) of
                                                                                                                true ->
                                                                                                                    case al_truthy(TsChk) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(RsChk) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(GoChk) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(ErlChk) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(CppChk) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(CmpOk) of true -> EdgeOk; false -> nil end;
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
                            xar_st_report(
                                "t9c-traits-all-langs",
                                Ok,
                                case al_truthy(Ok) of
                                    true -> "lightweight traits, impls and constrained generics across all 8 targets + py/js run=8:1 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact + edge battery ok";
                                    false -> (xar_st_m_okstrs([("py-syn")('py-syn-ok', 'py-syn-err'), ("js-syn")('js-syn-ok', 'js-syn-err'), ("ts")('ts-ok', 'ts-err'), ("go")('go-ok', 'go-err'), ("rs")('rs-ok', 'rs-err'), ("erl")('erl-ok', 'erl-err'), ("cpp")('cpp-ok', 'cpp-err')]) ++ xar_st_m_flags([("py-run")(PyRun), ("js-run")(JsRun), ("py")(PyChk), ("js")(JsChk), ("ts-c")(TsChk), ("rs-c")(RsChk), ("go-c")(GoChk), ("erl-c")(ErlChk), ("cpp-c")(CppChk), ("cmp")(CmpOk)]) ++ " " ++ al_at(Edge, 1))
                                end
                            )
                        end]
                    )
                )]
            )
    end.

%% Alien fixture for W10-Render gap (a): multi-type-param same-trait calls, non-zero dispatch index,
%% local let aliasing and shadowing, local method shadowing, concrete args, and 3-param + `!e`.
xar_st_w10_a_src() ->
    ("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "(trait (Tag a) (tag-it ((k i64) (v a)) -> i64))\n" ++ "(trait (Size a) (size ((x a)) -> i64))\n" ++ "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if (equal x y) 0 1)))\n" ++ "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n" ++ "(impl (Tag i64) (def tag-it ((k i64) (v i64)) -> i64 (fx+ k v)))\n" ++ "(impl (Tag bool) (def tag-it ((k i64) (v bool)) -> i64 (if (equal v t) k 0)))\n" ++ "(impl (Size i64) (def size ((x i64)) -> i64 x))\n" ++ "(data OptI64 (OptNone) (OptSome (v i64)))\n" ++ "(def (both (a Ord) (b Ord)) ((x a) (y b)) -> i64\n" ++ "  (let ((z y))\n" ++ "    (fx+ (cmp x x) (fx+ (cmp y y) (fx+ (cmp z y) (cmp 5 2))))))\n" ++ "(def (both-tag (a Tag) (b Tag)) ((x a) (y b)) -> i64\n" ++ "  (fx+ (tag-it 1 x) (tag-it 2 y)))\n" ++ "(def (shadow-var (a Ord) (b Ord)) ((x a) (y b)) -> i64\n" ++ "  (let ((x y)) (cmp x x)))\n" ++ "(def (shadow-method (a Ord)) ((x a)) -> i64\n" ++ "  (let ((cmp (lambda ((u i64)) -> i64 (fx+ u 1)))) (cmp 5)))\n" ++ "(def (concrete-let (a Ord)) ((x a)) -> i64\n" ++ "  (let ((k 5) (s \"a\")) (fx+ (cmp x x) (fx+ (cmp k 2) (fx+ (cmp (fx+ 1 2) 3) (cmp s \"b\"))))))\n" ++ "(def (shadow-bind-match (a Size)) ((x a) (o OptI64)) -> i64\n" ++ "  (fx+ (size x) (fx+ (bind (x y) (values 5 6) (fx+ (size x) y)) (match o ((OptSome x) (size x)) (OptNone 0)))))\n" ++ "(def (three-eff (a Ord) (b Ord) (c Ord) !e) ((x a) (y b) (z c)) -> i64 !e\n" ++ "  (fx+ (cmp x x) (fx+ (cmp y y) (cmp z z))))\n" ++ "(def main () -> i64\n" ++ "  (fx+ (both 10 t) (fx+ (both-tag 5 t) (fx+ (shadow-var 1 t) (fx+ (shadow-method 2) (fx+ (concrete-let 3) (fx+ (shadow-bind-match 4 (OptSome 7)) (three-eff 1 t 2))))))))\n").

%% Alien fixture for W10-Render gap (b1): impl for an undeclared trait must never invent `impl Ghost`.
xar_st_w10_b1_src() ->
    ("(impl (Ghost i64) (def boo ((x i64)) -> i64 (fx+ x 1)))\n" ++ "(def main () -> i64 (boo 5))\n").

%% Alien fixture for W10-Render gap (b2): function-typed trait params (including Self-referencing fn
%% types and repeated calls through a constrained generic) across Rust, C++20, Go, TS, Py, and Erl.
xar_st_w10_b2_src() ->
    ("(trait (Fold a)\n" ++ "  (fold1 ((x a) (f (fn (a i64) i64))) -> i64)\n" ++ "  (fold2 ((x a) (g (fn (i64) i64))) -> i64))\n" ++ "(impl (Fold i64)\n" ++ "  (def fold1 ((x i64) (f (fn (i64 i64) i64))) -> i64 (f x 1))\n" ++ "  (def fold2 ((x i64) (g (fn (i64) i64))) -> i64 (g x)))\n" ++ "(def (run-fold (a Fold)) ((x a) (f (fn (a i64) i64)) (g (fn (i64) i64))) -> i64\n" ++ "  (fx+ (fold1 x f) (fx+ (fold1 x f) (fold2 x g))))\n" ++ "(def main () -> i64\n" ++ "  (run-fold 5 (lambda ((a i64) (b i64)) -> i64 (fx+ a b)) (lambda ((n i64)) -> i64 (fx* n 2))))\n").

%% Alien fixture for W10-Render gap (c1): multi-method trait with different impl parameter names,
%% polymorphic `-> a` return, and zero-arg method across C++20, Go, TS, Py, and Erl.
xar_st_w10_c1_src() ->
    ("(trait (Pick a)\n" ++ "  (choose ((a1 a) (a2 a)) -> a)\n" ++ "  (tag ((k i64) (v a)) -> i64)\n" ++ "  (zero () -> i64))\n" ++ "(impl (Pick i64)\n" ++ "  (def choose ((x i64) (y i64)) -> i64 (if (fx> x y) x y))\n" ++ "  (def tag ((k i64) (n i64)) -> i64 (fx+ k n))\n" ++ "  (def zero () -> i64 0))\n" ++ "(impl (Pick str)\n" ++ "  (def choose ((s1 str) (s2 str)) -> str s1)\n" ++ "  (def tag ((k i64) (s str)) -> i64 (fx+ k (len s)))\n" ++ "  (def zero () -> i64 1))\n" ++ "(def main () -> i64 (fx+ (choose 3 7) (fx+ (tag 1 \"hi\") (zero))))\n").

%% Alien fixture for W10-Render gap (c2): length-indexed vectors `(vec i64 4)`, `(f64-vec 4)`,
%% `(f64-vec 8)`, and `i64` (with `(vec i64 4)` declared before `(f64-vec 4)`) plus constrained
%% generic with `!e` and sized-vector parameters.
xar_st_w10_c2_src() ->
    ("(trait (Score a)\n" ++ "  (score ((x a)) -> i64)\n" ++ "  (pair-up ((x a) (v (f64-vec 4))) -> (vec a 2)))\n" ++ "(impl (Score (vec i64 4))\n" ++ "  (def score ((x (vec i64 4))) -> i64 (fx+ (at x 0) 100))\n" ++ "  (def pair-up ((x (vec i64 4)) (v (f64-vec 4))) -> (vec (vec i64 4) 2) (vec x x)))\n" ++ "(impl (Score (f64-vec 4))\n" ++ "  (def score ((x (f64-vec 4))) -> i64 (int (f64-vec-ref x 0)))\n" ++ "  (def pair-up ((x (f64-vec 4)) (v (f64-vec 4))) -> (vec (f64-vec 4) 2) (vec x v)))\n" ++ "(impl (Score (f64-vec 8))\n" ++ "  (def score ((x (f64-vec 8))) -> i64 (fx+ (int (f64-vec-ref x 0)) 10))\n" ++ "  (def pair-up ((x (f64-vec 8)) (v (f64-vec 4))) -> (vec (f64-vec 8) 2) (vec x x)))\n" ++ "(impl (Score i64)\n" ++ "  (def score ((x i64)) -> i64 (fx+ x 1000))\n" ++ "  (def pair-up ((x i64) (v (f64-vec 4))) -> (vec i64 2) (vec x x)))\n" ++ "(def (combo (a Score) !e) ((x a) (ws (f64-vec 4)) (xs (vec a 3))) -> i64 !e\n" ++ "  (fx+ (score x) (int (f64-vec-ref ws 0))))\n" ++ "(def main () -> i64\n" ++ "  (let ((v4 (f64-vec-from-list (list 1.0 2.0 3.0 4.0)))\n" ++ "        (v8 (f64-vec-from-list (list 2.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0)))\n" ++ "        ((vi (vec i64 4)) (vec 3 4 5 6)))\n" ++ "    (fx+ (score v4) (fx+ (score v8) (fx+ (score vi) (score 4))))))\n").

%% Alien fixture for W10-Render gap (c3): inline module containing a trait, impl, and constrained def.
xar_st_w10_c3_src() ->
    ("(module m\n" ++ "  (export Ord cmp use-cmp)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" ++ "  (def (use-cmp (a Ord)) ((x a) (y a)) -> i64 (cmp x y)))\n" ++ "(def main () -> i64 (m/use-cmp 5 3))\n").

%% Validate W10-Render gap (a) and (b1)/(b2) in Rust plus cross-backend checks on (b1)/(b2).
% !caps: (!io !fs !exec)
xar_st_w10_ab_check(Td) ->
    Sa = xar_st_w10_a_src(),
    Sb1 = xar_st_w10_b1_src(),
    Sb2 = xar_st_w10_b2_src(),
    Pa = xar_parse_lisp(Sa),
    Pb1 = xar_parse_lisp(Sb1),
    Pb2 = xar_parse_lisp(Sb2),
    case (al_null(al_car(Pa)) orelse al_null(al_car(Pb1)) orelse al_null(al_car(Pb2))) of
        true -> al_vec([nil, "parse error in w10 ab fixtures"]);
        false ->
            Rsa = xar_st_m_rs(Sa, al_cdr(Pa), "rust", nil),
            xar_st_m_render_src(
                Sb1,
                al_cdr(Pb1),
                (rsb1("rust"))(gob1(':go'), tsb1("ts"), pyb1("py")),
                [xar_st_m_render_src(
                    Sb2,
                    al_cdr(Pb2),
                    (rsb2("rust"))(cppb2("cpp")),
                    [xar_st_m_with_val(
                        Td,
                        (oka(ea, "w10_a.rs", Rsa, "rust"))(okb1(eb1, "w10_b1.rs", rsb1, "rust"), okb2(eb2, "w10_b2.rs", rsb2, "rust"), okcb2(ecb2, "w10_b2_cpp.cpp", cppb2, "cpp"), okgb1(egb1, "w10_b1.go", gob1, "go"), oktb1(etb1, "w10_b1.ts", tsb1, "ts")),
                        [begin
                            ATxt = xar_has_all(
                                Rsa,
                                "A::cmp(x.clone(), x.clone())",
                                "B::cmp(y.clone(), y.clone())",
                                "B::cmp(z.clone(), y.clone())",
                                "cmp(5, 2)",
                                "A::tag_it(1, x.clone())",
                                "B::tag_it(2, y.clone())",
                                "B::cmp(x_2.clone(), x_2.clone())",
                                "cmp(5)",
                                "cmp(k, 2)",
                                "cmp(al_wrap((1 + 2)), 3)",
                                "cmp(s.to_string(), \"b\".to_string())",
                                "A::size(x.clone())",
                                "size(x_2)",
                                "C::cmp(z.clone(), z.clone())"
                            ),
                            B1Txt = case al_truthy(xar_st_m_chk(rsb1, [a__has("pub fn ghost_i64_boo"), a__no("impl Ghost", "as Ghost")])) of
                                true ->
                                    ((not al_truthy(xar_str_contains_p(gob1, "var _ Ghost"))) andalso
                                        (not al_truthy(xar_str_contains_p(tsb1, ": Ghost<"))) andalso
                                        (not al_truthy(xar_str_contains_p(pyb1, "from typing import Protocol"))));
                                false -> nil
                            end,
                            B2Txt = case al_truthy(xar_st_m_chk(
                                rsb2,
                                [a__has(
                                    "fn fold1(x: Self, f: impl Fn(Self, i64) -> i64) -> i64 where Self: Sized;",
                                    "fn fold2(x: Self, g: impl Fn(i64) -> i64) -> i64;",
                                    "A::fold1(x.clone(), &f)",
                                    "A::fold2(x.clone(), &g)"
                                ), a__no("f.clone()")]
                            )) of
                                true ->
                                    xar_str_contains_p(cppb2, "std::type_identity_t<std::function<int64_t(A, int64_t)>>");
                                false -> nil
                            end,
                            Ok = case al_truthy(oka) of
                                true ->
                                    case al_truthy(okb1) of
                                        true ->
                                            case al_truthy(okb2) of
                                                true ->
                                                    case al_truthy(okcb2) of
                                                        true ->
                                                            case al_truthy(okgb1) of
                                                                true ->
                                                                    case al_truthy(oktb1) of
                                                                        true ->
                                                                            case al_truthy(ATxt) of
                                                                                true ->
                                                                                    case al_truthy(B1Txt) of true -> B2Txt; false -> nil end;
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
                            al_vec([
                                Ok,
                                (xar_st_m_okstrs([("a-rs")(oka, ea), ("b1-rs")(okb1, eb1), ("b2-rs")(okb2, eb2), ("b2-cpp")(okcb2, ecb2), ("b1-go")(okgb1, egb1), ("b1-ts")(oktb1, etb1)]) ++ xar_st_m_flags([("a-txt")(ATxt), ("b1-txt")(B1Txt), ("b2-txt")(B2Txt)]))
                            ])
                        end]
                    )]
                )]
            )
    end.

%% Validate W10-Render gap (c) across C++20, Go, TS, Py, JS, and Erlang including live 1120 runs.
% !caps: (!io !fs !exec)
xar_st_w10_c_check(Td) ->
    Sc1 = xar_st_w10_c1_src(),
    Sc2 = xar_st_w10_c2_src(),
    Sc3 = xar_st_w10_c3_src(),
    Pc1 = xar_parse_lisp(Sc1),
    Pc2 = xar_parse_lisp(Sc2),
    Pc3 = xar_parse_lisp(Sc3),
    case (al_null(al_car(Pc1)) orelse al_null(al_car(Pc2)) orelse al_null(al_car(Pc3))) of
        true -> al_vec([nil, "parse error in w10 c fixtures"]);
        false ->
            xar_st_m_render_src(
                Sc1,
                al_cdr(Pc1),
                (c1_cpp("cpp"))(c1_go(':go')),
                [xar_st_m_render_src(
                    Sc2,
                    al_cdr(Pc2),
                    (c2_cpp("cpp"))(c2_go(':go'), c2_ts("ts"), c2_py("py"), c2_js("js"), c2_erl("erl")),
                    [xar_st_m_render_src(
                        Sc3,
                        al_cdr(Pc3),
                        (c3_erl("erl"))(c3_go(':go')),
                        [begin
                            Fg1 = xar_path_join(Td, "w10_c1.go"),
                            Fg2 = xar_path_join(Td, "w10_c2.go"),
                            Fg3 = xar_path_join(Td, "w10_c3.go"),
                            Ft2 = xar_path_join(Td, "w10_c2.ts"),
                            Fe2 = xar_path_join(Td, "alien_mod.erl"),
                            write_file(Fg1, 'c1-go'),
                            write_file(Fg2, 'c2-go'),
                            write_file(Fg3, 'c3-go'),
                            write_file(Ft2, 'c2-ts'),
                            write_file(Fe2, 'c2-erl'),
                            {values, Okc1, Ec1} = xar_st_cpp_check_one(Td, "w10_c1_cpp", 'c1-cpp'),
                            {values, Okc2, Ec2} = xar_st_cpp_check_one(Td, "w10_c2_cpp", 'c2-cpp'),
                            {values, Okg1, Eg1} = xar_validate_go(Fg1),
                            {values, Okg2, Eg2} = xar_validate_go(Fg2),
                            {values, Okg3, Eg3} = xar_validate_go(Fg3),
                            {values, Okt2, Et2} = xar_validate_ts(Ft2),
                            {values, Oke2, Ee2} = xar_validate_erl(Fe2, Td),
                            xar_safe_unlink(Fe2),
                            xar_safe_unlink(xar_path_join(Td, "alien_mod.beam")),
                            write_file(Fe2, 'c3-erl'),
                            {values, Oke3, Ee3} = xar_validate_erl(Fe2, Td),
                            xar_safe_unlink(Fg1),
                            xar_safe_unlink(Fg2),
                            xar_safe_unlink(Fg3),
                            xar_safe_unlink(Ft2),
                            xar_safe_unlink(Fe2),
                            xar_safe_unlink(xar_path_join(Td, "alien_mod.beam")),
                            Nodeb = xar_which_cached("node", Td),
                            Jr = case (Nodeb =:= "") of
                                true ->
                                    xar_skip("node", "w10-c2 node", (Td ++ "/x")),
                                    [0, "1120", ""];
                                false -> sys_exec([Nodeb, "-"], ('c2-js' ++ "\nconsole.log(String(main()));\n"))
                            end,
                            PyRun = xar_st_run_py(Td, "w10-c2 python", 'c2-py', "print(main())\n", "1120"),
                            JsRun = ((al_car(Jr) =:= 0) andalso (xar_trim(al_car(al_cdr(Jr))) =:= "1120")),
                            C1Txt = case al_truthy(xar_st_m_chk(
                                'c1-go',
                                [a__has(
                                    "func choose(x any, y any) any {",
                                    "return pickStrChoose(x.(string), y.(string))",
                                    "return pickStrTag(k.(int64), n.(string))"
                                ), a__no("s1.(string)")]
                            )) of
                                true ->
                                    xar_str_contains_p('c1-cpp', "pick_str_zero()");
                                false -> nil
                            end,
                            C2Txt = case al_truthy(xar_has_all(
                                'c2-ts',
                                "x instanceof Float64Array && x.length === 4",
                                "x instanceof Float64Array && x.length === 8",
                                "Array.isArray(x) && x.length === 4"
                            )) of
                                true ->
                                    case al_truthy(xar_has_all(
                                        'c2-go',
                                        "len(x.([]float64 /* len=4 */)) == 4",
                                        "len(x.([]float64 /* len=8 */)) == 8",
                                        "func pairUp(x any, v any) any {"
                                    )) of
                                        true ->
                                            case al_truthy(xar_has_all(
                                                'c2-erl',
                                                "element(1, X) =:= al_vec",
                                                "length(element(2, X)) =:= 4",
                                                "length(element(2, X)) =:= 8",
                                                "is_float(hd(element(2, X)))"
                                            )) of
                                                true ->
                                                    xar_str_contains_p('c2-cpp', "score_f64_vec_8_score");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            C3Txt = case al_truthy(xar_str_contains_p('c3-erl', "m__cmp(X, Y).")) of
                                true ->
                                    xar_str_contains_p('c3-go', "return m__ordI64Cmp(x, y)");
                                false -> nil
                            end,
                            Ok = case al_truthy(Okc1) of
                                true ->
                                    case al_truthy(Okc2) of
                                        true ->
                                            case al_truthy(Okg1) of
                                                true ->
                                                    case al_truthy(Okg2) of
                                                        true ->
                                                            case al_truthy(Okg3) of
                                                                true ->
                                                                    case al_truthy(Okt2) of
                                                                        true ->
                                                                            case al_truthy(Oke2) of
                                                                                true ->
                                                                                    case al_truthy(Oke3) of
                                                                                        true ->
                                                                                            case al_truthy(PyRun) of
                                                                                                true ->
                                                                                                    case al_truthy(JsRun) of
                                                                                                        true ->
                                                                                                            case al_truthy(C1Txt) of
                                                                                                                true ->
                                                                                                                    case al_truthy(C2Txt) of true -> C3Txt; false -> nil end;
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
                            al_vec([
                                Ok,
                                (xar_st_m_okstrs([("c1-cpp")(Okc1, Ec1), ("c2-cpp")(Okc2, Ec2), ("g")(Okg1, Eg1)]) ++ "/" ++ xar_okstr(Okg2, Eg2) ++ "/" ++ xar_okstr(Okg3, Eg3) ++ " ts=" ++ xar_okstr(Okt2, Et2) ++ " erl=" ++ xar_okstr(Oke2, Ee2) ++ "/" ++ xar_okstr(Oke3, Ee3) ++ xar_st_m_flags([("py-run")(PyRun), ("js-run")(JsRun), ("txt")(C1Txt)]) ++ "/" ++ xar_st_m_tf(C2Txt) ++ "/" ++ xar_st_m_tf(C3Txt))
                            ])
                        end]
                    )]
                )]
            )
    end.

%% Self-test case 44: W10-Render gaps (a) Rust multi-type-param same-trait qualification, (b) no
%% invented Rust impls for undeclared traits and `(fn ...)` trait params, and (c) multi-method,
%% effect + trait, sized-vector dispatch, and module-scoped trait fixes across all backends.
% !caps: (!io !fs !exec)
xar_st_w10_render_gaps(Td) ->
    Ab = xar_st_w10_ab_check(Td),
    Cc = xar_st_w10_c_check(Td),
    Ok = case al_truthy(al_at(Ab, 0)) of true -> al_at(Cc, 0); false -> nil end,
    xar_st_report(
        "w10-render-gaps",
        Ok,
        case al_truthy(Ok) of
            true -> "Rust multi-tp same-trait + undeclared-trait + fn-param + C++20/Go/TS/Py/Erl multi-method/eff/sized-vec/module ok (py/js run=1120)";
            false -> (al_at(Ab, 1) ++ " " ++ al_at(Cc, 1))
        end
    ).

%% Execute rendered JavaScript plus a driver tail under `node` (skipping cleanly when absent) and
%% compare trimmed stdout against `want`.
% !caps: (!io !fs !exec)
xar_st_run_js(Td, Label, Js, Tail, Want) ->
    Nodeb = xar_which_cached("node", Td),
    case (Nodeb =:= "") of
        true ->
            xar_skip("node", Label, (Td ++ "/x")),
            true;
        false ->
            R = sys_exec([Nodeb, "-"], (Js ++ "\n" ++ Tail ++ "\n")),
            ((al_car(R) =:= 0) andalso (xar_trim(al_car(al_cdr(R))) =:= Want))
    end.

%% Strip TypeScript annotations via Node `stripTypeScriptTypes` and execute under ESM Node,
%% comparing trimmed stdout against `want` (skipping cleanly when unavailable).
% !caps: (!io !fs !exec)
xar_st_run_ts(Td, Label, Ts, Tail, Want) ->
    Nodeb = xar_which_cached("node", Td),
    case (Nodeb =:= "") of
        true ->
            xar_skip("node", Label, (Td ++ "/x")),
            true;
        false ->
            Tp = xar_path_join(Td, ("run_" ++ Label ++ ".ts")),
            _W = write_file(Tp, (Ts ++ "\n" ++ Tail ++ "\n")),
            JsCmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" ++ "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" ++ "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" ++ "const r=cp.spawnSync(process.execPath,['--input-type=module'],{input:out,encoding:'utf8'});" ++ "if(r.status!==0){process.stderr.write(r.stderr||'ts exec failed');process.exit(r.status||1);}" ++ "process.stdout.write(r.stdout||'');"),
            R = sys_exec([Nodeb, "-e", JsCmd, Tp], ""),
            xar_safe_unlink(Tp),
            case ((al_car(R) =:= 0) andalso (al_nth(1, R) =:= "NO_STRIP_TS")) of
                true ->
                    xar_skip("node(stripTypeScriptTypes)", Label, (Td ++ "/x")),
                    true;
                false -> ((al_car(R) =:= 0) andalso (xar_trim(al_car(al_cdr(R))) =:= Want))
            end
    end.

%% Compile and execute a rendered C++20 program plus a `main()` driver under `g++ -std=c++20 -Werror`.
% !caps: (!io !fs !exec)
xar_st_run_cpp_one(Td, Stem, Cpp, Tail, Want) ->
    Cp = xar_path_join(Td, (Stem ++ ".cpp")),
    write_file(Cp, (Cpp ++ "\n" ++ Tail ++ "\n")),
    {values, Ok, _Err} = xar_compile_run_cpp("g++", Cp, Td, (Want ++ "\n")),
    xar_safe_unlink(Cp),
    Ok.

%% Render one multi-impl trait fixture to py/js/ts/erl/cpp and execute all 5 targets, asserting exact
%% Alien parity on every target.
% !caps: (!io !fs !exec)
xar_st_t10_run5(Td, Stem, Src, PyTail, JsTail, TsTail, CppTail, PyWant, JsWant, ErlWant, CppWant) ->
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> al_vec([nil, (Stem ++ ":parse-err")]);
        false ->
            Forms = al_cdr(Pres),
            xar_st_m_render_src(
                Src,
                Forms,
                (py("py"))(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
                [begin
                    OkPy = xar_st_run_py(Td, (Stem ++ "-py"), py, PyTail, PyWant),
                    OkJs = xar_st_run_js(Td, (Stem ++ "-js"), js, JsTail, JsWant),
                    OkTs = xar_st_run_ts(Td, (Stem ++ "-ts"), ts, TsTail, JsWant),
                    OkErl = xar_st_run_erl(Td, (Stem ++ "-erl"), erl, "alien_mod:main()", ErlWant),
                    OkCpp = xar_st_run_cpp_one(Td, (Stem ++ "_cpp"), cpp, CppTail, CppWant),
                    Ok = case al_truthy(OkPy) of
                        true ->
                            case al_truthy(OkJs) of
                                true ->
                                    case al_truthy(OkTs) of
                                        true ->
                                            case al_truthy(OkErl) of true -> OkCpp; false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    al_vec([
                        Ok,
                        (Stem ++ "=" ++ case al_truthy(OkPy) of
                            true -> "P";
                            false -> "p"
                        end ++ case al_truthy(OkJs) of
                            true -> "J";
                            false -> "j"
                        end ++ case al_truthy(OkTs) of
                            true -> "T";
                            false -> "t"
                        end ++ case al_truthy(OkErl) of
                            true -> "E";
                            false -> "e"
                        end ++ case al_truthy(OkCpp) of
                            true -> "C";
                            false -> "c"
                        end)
                    ])
                end]
            )
    end.

%% Self-test case 45: M4 multi-impl trait dispatch parity across Python, JS, TS, Erlang, and C++20
%% covering `sym`+`bool`, multi-`struct` (`Point`+`Box`), multi-ADT (`Color`+`Shape`+`i64`), `bool`+`str`,
%% module-scoped ADT (`geo/Color`+`i64`, M-C), and fail-closed TS dispatch on identical-field structs (M-D).
% !caps: (!io !fs !exec)
xar_st_t10_multi_impl_traits(Td) ->
    SSb = ("(trait (Rank a) (rank ((x a)) -> i64))\n" ++ "(impl (Rank sym) (def rank ((x sym)) -> i64 (len (str x))))\n" ++ "(impl (Rank bool) (def rank ((x bool)) -> i64 (if x 1 0)))\n" ++ "(def main () -> (list i64)\n" ++ "  (let (((f bool) nil))\n" ++ "    (list (rank 'abc) (rank 'z) (rank t) (rank f) (rank (equal 1 2)))))\n"),
    SSt = ("(struct Point (px i64) (py i64))\n" ++ "(struct Box (w i64) (h i64))\n" ++ "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (- (+ (Point-px x) (Point-py x)) (+ (Point-px y) (Point-py y)))))\n" ++ "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (* (Box-w x) (Box-h x)) (* (Box-w y) (Box-h y)))))\n" ++ "(def main () -> (list i64)\n" ++ "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (b1 (make-Box 2 3)) (b2 (make-Box 1 1)))\n" ++ "    (list (cmp p1 p2) (cmp p2 p1) (cmp b1 b2) (cmp b2 b2))))\n"),
    SAdt = ("(data Color (Red (shade i64)) (Blue (shade i64)))\n" ++ "(data Shape Zero (Circle (r i64)) (Square (s i64)))\n" ++ "(trait (Rank a) (rank ((x a)) -> i64))\n" ++ "(impl (Rank Color) (def rank ((x Color)) -> i64 (match x ((Red s) s) ((Blue s) (+ 100 s)))))\n" ++ "(impl (Rank Shape) (def rank ((x Shape)) -> i64 (match x (Zero 0) ((Circle r) (* 3 r)) ((Square s) (* s s)))))\n" ++ "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n" ++ "(def (twice (a Rank)) ((x a)) -> i64 (* 2 (rank x)))\n" ++ "(def main () -> (list i64)\n" ++ "  (list (rank (Red 3)) (rank (Blue 3)) (rank (Zero)) (rank (Circle 4)) (rank (Square 5)) (rank 7) (twice (Red 4)) (twice (Blue 4))))\n"),
    SBs = ("(trait (Show a) (sh ((x a)) -> str))\n" ++ "(impl (Show bool) (def sh ((x bool)) -> str (if x \"TRUE\" \"FALSE\")))\n" ++ "(impl (Show str) (def sh ((x str)) -> str (cat \"S:\" x)))\n" ++ "(def (wrap (a Show)) ((x a)) -> str (sh x))\n" ++ "(def main () -> (list str)\n" ++ "  (let (((f bool) nil))\n" ++ "    (list (sh t) (sh f) (sh (equal 1 2)) (sh \"abc\") (wrap t) (wrap f) (wrap \"hi\"))))\n"),
    SMod = ("(module geo\n" ++ "  (export Color Red Blue)\n" ++ "  (data Color (Red (shade i64)) (Blue (shade i64))))\n" ++ "(trait (Rank a) (rank ((x a)) -> i64))\n" ++ "(impl (Rank geo/Color) (def rank ((x geo/Color)) -> i64 (match x ((geo/Red s) s) ((geo/Blue s) (+ 100 s)))))\n" ++ "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n" ++ "(def main () -> (list i64) (list (rank (geo/Red 5)) (rank (geo/Blue -3)) (rank 7)))\n"),
    SDup = ("(struct Point (x i64) (y i64))\n" ++ "(struct Vec2 (x i64) (y i64))\n" ++ "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (+ (- (Point-x x) (Point-x y)) (- (Point-y x) (Point-y y)))))\n" ++ "(impl (Ord Vec2) (def cmp ((x Vec2) (y Vec2)) -> i64 (- (* (Vec2-x x) (Vec2-y x)) (* (Vec2-x y) (Vec2-y y)))))\n" ++ "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" ++ "(def main () -> (list i64)\n" ++ "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (v1 (make-Vec2 2 3)) (v2 (make-Vec2 1 1)))\n" ++ "    (list (cmp p1 p2) (cmp v1 v2) (cmp 10 3))))\n"),
    CppVecI64 = ("#include <iostream>\n" ++ "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }"),
    CppVecStr = CppVecI64,
    R1 = xar_st_t10_run5(
        Td,
        "t10_sb",
        SSb,
        "print(main())",
        "console.log(main().map(String).join(','));",
        "console.log(main().map(String).join(','));",
        CppVecI64,
        "[3, 1, 1, 0, 0]",
        "3,1,1,0,0",
        "[3,1,1,0,0]",
        "3,1,1,0,0"
    ),
    R2 = xar_st_t10_run5(
        Td,
        "t10_st",
        SSt,
        "make_point = Point\nmake_box = Box\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nbox_w = lambda b: b.w\nbox_h = lambda b: b.h\nprint(main())",
        "const makePoint=(px,py)=>new Point(px,py), makeBox=(w,h)=>new Box(w,h), pointPx=p=>p.px, pointPy=p=>p.py, boxW=b=>b.w, boxH=b=>b.h; console.log(main().map(String).join(','));",
        "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), makeBox=(w:bigint,h:bigint):Box=>({w,h}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py, boxW=(b:Box)=>b.w, boxH=(b:Box)=>b.h; console.log(main().map(String).join(','));",
        CppVecI64,
        "[-7, 7, 5, 0]",
        "-7,7,5,0",
        "[-7,7,5,0]",
        "-7,7,5,0"
    ),
    R3 = xar_st_t10_run5(
        Td,
        "t10_adt",
        SAdt,
        "print(main())",
        "console.log(main().map(String).join(','));",
        "console.log(main().map(String).join(','));",
        CppVecI64,
        "[3, 103, 0, 12, 25, 1007, 8, 208]",
        "3,103,0,12,25,1007,8,208",
        "[3,103,0,12,25,1007,8,208]",
        "3,103,0,12,25,1007,8,208"
    ),
    R4 = xar_st_t10_run5(
        Td,
        "t10_bs",
        SBs,
        "print(main())",
        "console.log(main().join(','));",
        "console.log(main().join(','));",
        CppVecStr,
        "['TRUE', 'FALSE', 'FALSE', 'S:abc', 'TRUE', 'FALSE', 'S:hi']",
        "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi",
        "[\"TRUE\",\"FALSE\",\"FALSE\",\"S:abc\",\"TRUE\",\"FALSE\",\"S:hi\"]",
        "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi"
    ),
    R5 = xar_st_t10_run5(
        Td,
        "t10_mod",
        SMod,
        "print(main())",
        "console.log(main().map(String).join(','));",
        "console.log(main().map(String).join(','));",
        CppVecI64,
        "[5, 97, 1007]",
        "5,97,1007",
        "[5,97,1007]",
        "5,97,1007"
    ),
    PDup = xar_parse_lisp(SDup),
    R6 = case al_null(al_car(PDup)) of
        true -> al_vec([nil, "t10_dup:parse-err"]);
        false ->
            Fs = al_cdr(PDup),
            xar_st_m_render_src(
                SDup,
                Fs,
                (py("py"))(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
                [begin
                    OkPy = xar_st_run_py(
                        Td,
                        "t10_dup-py",
                        py,
                        "make_point = Point\nmake_vec2 = Vec2\npoint_x = lambda p: p.x\npoint_y = lambda p: p.y\nvec2_x = lambda v: v.x\nvec2_y = lambda v: v.y\nprint(main())",
                        "[-7, 5, 7]"
                    ),
                    OkJs = xar_st_run_js(
                        Td,
                        "t10_dup-js",
                        js,
                        "const makePoint=(x,y)=>new Point(x,y), makeVec2=(x,y)=>new Vec2(x,y), pointX=p=>p.x, pointY=p=>p.y, vec2X=v=>v.x, vec2Y=v=>v.y; console.log(main().map(String).join(','));",
                        "-7,5,7"
                    ),
                    OkTsTxt = xar_st_m_chk(
                        ts,
                        [a__has("ambiguous TypeScript struct dispatch for cmp: Point, Vec2"), a__no("export const cmp =")]
                    ),
                    OkTsRun = xar_st_run_ts(
                        Td,
                        "t10_dup-ts",
                        ts,
                        ("const makePoint=(x:bigint,y:bigint):Point=>({x,y}), makeVec2=(x:bigint,y:bigint):Vec2=>({x,y}), pointX=(p:Point)=>p.x, pointY=(p:Point)=>p.y, vec2X=(v:Vec2)=>v.x, vec2Y=(v:Vec2)=>v.y;\n" ++ "let e1='', e2='';\n" ++ "try { cmp(makePoint(1n,2n), makePoint(5n,5n)); } catch (e: any) { e1 = e.message; }\n" ++ "try { cmp(makeVec2(2n,3n), makeVec2(1n,1n)); } catch (e: any) { e2 = e.message; }\n" ++ "console.log(String(cmp(10n,3n)) + '|' + String(e1.includes('ambiguous')) + '|' + String(e2.includes('ambiguous')));\n"),
                        "7|true|true"
                    ),
                    OkErl = xar_st_run_erl(Td, "t10_dup-erl", erl, "alien_mod:main()", "[-7,5,7]"),
                    OkCpp = xar_st_run_cpp_one(Td, "t10_dup_cpp", cpp, CppVecI64, "-7,5,7"),
                    Ok6 = case al_truthy(OkPy) of
                        true ->
                            case al_truthy(OkJs) of
                                true ->
                                    case al_truthy(OkTsTxt) of
                                        true ->
                                            case al_truthy(OkTsRun) of
                                                true ->
                                                    case al_truthy(OkErl) of true -> OkCpp; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    al_vec([
                        Ok6,
                        ("t10_dup=" ++ case al_truthy(OkPy) of
                            true -> "P";
                            false -> "p"
                        end ++ case al_truthy(OkJs) of
                            true -> "J";
                            false -> "j"
                        end ++ case (al_truthy(OkTsTxt) andalso al_truthy(OkTsRun)) of
                            true -> "T";
                            false -> "t"
                        end ++ case al_truthy(OkErl) of
                            true -> "E";
                            false -> "e"
                        end ++ case al_truthy(OkCpp) of
                            true -> "C";
                            false -> "c"
                        end)
                    ])
                end]
            )
    end,
    Ok = case al_truthy(al_at(R1, 0)) of
        true ->
            case al_truthy(al_at(R2, 0)) of
                true ->
                    case al_truthy(al_at(R3, 0)) of
                        true ->
                            case al_truthy(al_at(R4, 0)) of
                                true ->
                                    case al_truthy(al_at(R5, 0)) of true -> al_at(R6, 0); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    OkT10 = xar_st_report(
        "t10-multi-impl-traits",
        Ok,
        case al_truthy(Ok) of
            true -> "sym+bool, struct+struct, multi-ADT+i64, bool+str, module-ADT, and TS identical-field fail-closed dispatch verified across Py/JS/TS/Erl/C++20";
            false -> (al_at(R1, 1) ++ " " ++ al_at(R2, 1) ++ " " ++ al_at(R3, 1) ++ " " ++ al_at(R4, 1) ++ " " ++ al_at(R5, 1) ++ " " ++ al_at(R6, 1))
        end
    ),
    OkMod = xar_st_t9c_mod_traits(Td),
    case al_truthy(OkT10) of true -> OkMod; false -> nil end.

%% Validate and execute a rendered Go program with `go build` (printing `goCheck(7, 2)`), reporting `[SKIP]` if `go` is absent.
% !caps: (!io !fs !exec)
% -spec xar_st_run_go_ex(any(), string(), string(), string(), string()) -> any().
xar_st_run_go_ex(Td, Tag, Src, Tail, Want) ->
    Gob = xar_which_cached("go", (Td ++ "/x")),
    case (Gob =:= "") of
        true ->
            xar_skip("go", (Tag ++ " go build"), (Td ++ "/x")),
            true;
        false ->
            PkgLine = "package alien\n",
            Pos = string_find(Src, PkgLine, 0),
            MainHdr = "package main\nimport \"fmt\"\nfunc main() { fmt.Println(goCheck(7, 2)) }\n",
            Full0 = case (Pos >= 0) of
                true -> (al_sub(Src, 0, Pos) ++ MainHdr ++ al_sub(Src, al_wrap((Pos + al_len(PkgLine))), al_len(Src)));
                false -> Src
            end,
            Full = case (al_len(Tail) > 0) of
                true -> (Full0 ++ "\n" ++ Tail ++ "\n");
                false -> Full0
            end,
            Gp = xar_path_join(Td, (Tag ++ "_main.go")),
            Bin = xar_path_join(Td, (Tag ++ "_bin")),
            write_file(Gp, Full),
            Bres = sys_exec([Gob, "build", "-o", Bin, Gp], ""),
            xar_safe_unlink(Gp),
            case (not (al_car(Bres) =:= 0)) of
                true ->
                    xar_safe_unlink(Bin),
                    nil;
                false ->
                    Rres = sys_exec([Bin], ""),
                    xar_safe_unlink(Bin),
                    ((al_car(Rres) =:= 0) andalso (xar_trim(al_car(al_cdr(Rres))) =:= Want))
            end
    end.

%% Validate and execute a rendered Go program without extra helper shims.
% !caps: (!io !fs !exec)
% -spec xar_st_run_go(any(), string(), string(), string()) -> any().
xar_st_run_go(Td, Tag, Src, Want) ->
    xar_st_run_go_ex(Td, Tag, Src, "", Want).

%% Verify same-named struct impls across modules (`m/Pt` and `n/Pt` implementing `a/Show`) across
%% Python, JS, TS, Erlang, and Go with live execution and zero impl-record label collisions.
% !caps: (!io !fs !exec)
xar_st_t9c_same_struct(Td) ->
    SSameSt = ("(module a\n" ++ "  (export Show show)\n" ++ "  (trait (Show a) (show ((x a)) -> i64)))\n" ++ "(module m\n" ++ "  (import a)\n" ++ "  (export Pt mk)\n" ++ "  (struct Pt (x i64))\n" ++ "  (def mk ((x i64)) -> Pt (make-pt x))\n" ++ "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n" ++ "(module n\n" ++ "  (import a)\n" ++ "  (export Pt mk)\n" ++ "  (struct Pt (u i64) (v i64))\n" ++ "  (def mk ((y i64)) -> Pt (make-pt y y))\n" ++ "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n" ++ "(import a)\n" ++ "(import m :as mm)\n" ++ "(import n :as nn)\n" ++ "(def main () -> (list i64) (list (show (mm/mk 3)) (show (nn/mk 4))))\n"),
    SGoSt = ("(module a\n" ++ "  (export Show show)\n" ++ "  (trait (Show a) (show ((x a)) -> i64)))\n" ++ "(module m\n" ++ "  (import a)\n" ++ "  (export Pt mk)\n" ++ "  (struct Pt (x i64))\n" ++ "  (def mk ((x i64)) -> Pt (make-pt x))\n" ++ "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n" ++ "(module n\n" ++ "  (import a)\n" ++ "  (export Pt mk)\n" ++ "  (struct Pt (u i64) (v i64))\n" ++ "  (def mk ((y i64)) -> Pt (make-pt y y))\n" ++ "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n" ++ "(import a)\n" ++ "(import m :as mm)\n" ++ "(import n :as nn)\n" ++ "(def go-check ((a i64) (b i64)) -> i64 (+ (* 1000 (show (mm/mk a))) (show (nn/mk b))))\n"),
    PSt = xar_parse_lisp(SSameSt),
    PGo = xar_parse_lisp(SGoSt),
    case (al_null(al_car(PSt)) orelse al_null(al_car(PGo))) of
        true -> al_vec([nil, "same_struct=parse-err"]);
        false ->
            xar_st_m_render_src(
                SSameSt,
                al_cdr(PSt),
                (py("py"))(js("js"), ts("ts"), erl("erl")),
                [begin
                    {values, GoSrc, _A, _B, _C, _D} = xar_render_go_program_src(SGoSt, al_cdr(PGo), nil),
                    Fg = xar_path_join(Td, "t9c_same_struct.go"),
                    write_file(Fg, GoSrc),
                    {values, OkGf, _EGf} = xar_validate_go(Fg),
                    xar_safe_unlink(Fg),
                    OkPyTxt = xar_has_all(py, "class A__Show_m_pt:", "class A__Show_n_pt:"),
                    OkPyRun = xar_st_run_py(
                        Td,
                        "t9c_st_py",
                        py,
                        "m__make_pt = M__Pt\nn__make_pt = N__Pt\nm__pt_x = lambda p: p.x\nn__pt_u = lambda p: p.u\nn__pt_v = lambda p: p.v\nprint(main())",
                        "[1003, 108]"
                    ),
                    OkJsTxt = xar_has_all(js, "const A__Show_m_pt =", "const A__Show_n_pt ="),
                    OkJsRun = xar_st_run_js(
                        Td,
                        "t9c_st_js",
                        js,
                        "const m__makePt=x=>new M__Pt(x), n__makePt=(u,v)=>new N__Pt(u,v), m__ptX=p=>p.x, n__ptU=p=>p.u, n__ptV=p=>p.v; console.log(main().map(String).join(','));",
                        "1003,108"
                    ),
                    OkTsRun = xar_st_run_ts(
                        Td,
                        "t9c_st_ts",
                        ts,
                        "const makePt=(a:bigint,b?:bigint):any=>b===undefined?{x:a}:{u:a,v:b}, ptX=(p:any)=>p.x, ptU=(p:any)=>p.u, ptV=(p:any)=>p.v; console.log(main().map(String).join(','));",
                        "1003,108"
                    ),
                    OkErlRun = xar_st_run_erl(Td, "t9c_st_erl", erl, "alien_mod:main()", "[1003,108]"),
                    OkGoTxt = xar_has_all(GoSrc, "type A__ShowMPt struct{}", "type A__ShowNPt struct{}"),
                    OkGoRun = xar_st_run_go_ex(
                        Td,
                        "t9c_st_go",
                        GoSrc,
                        "func m__ptX(p M__Pt) int64 { return p.X }\nfunc n__ptU(p N__Pt) int64 { return p.U }\nfunc n__ptV(p N__Pt) int64 { return p.V }",
                        "1007104"
                    ),
                    Ok = case al_truthy(OkPyTxt) of
                        true ->
                            case al_truthy(OkPyRun) of
                                true ->
                                    case al_truthy(OkJsTxt) of
                                        true ->
                                            case al_truthy(OkJsRun) of
                                                true ->
                                                    case al_truthy(OkTsRun) of
                                                        true ->
                                                            case al_truthy(OkErlRun) of
                                                                true ->
                                                                    case al_truthy(OkGf) of
                                                                        true ->
                                                                            case al_truthy(OkGoTxt) of true -> OkGoRun; false -> nil end;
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
                    al_vec([
                        Ok,
                        ("same_struct=" ++ case (al_truthy(OkPyTxt) andalso al_truthy(OkPyRun)) of
                            true -> "P";
                            false -> "p"
                        end ++ case (al_truthy(OkJsTxt) andalso al_truthy(OkJsRun)) of
                            true -> "J";
                            false -> "j"
                        end ++ case al_truthy(OkTsRun) of
                            true -> "T";
                            false -> "t"
                        end ++ case al_truthy(OkErlRun) of
                            true -> "E";
                            false -> "e"
                        end ++ case (al_truthy(OkGf) andalso al_truthy(OkGoTxt) andalso al_truthy(OkGoRun)) of
                            true -> "G";
                            false -> "g"
                        end)
                    ])
                end]
            )
    end.

%% Self-test case 46: module-scoped traits, same-name traits across modules, cross-module caller impls
%% through constrained generics (C++20 prototype hoisting), and same-named struct impls across modules
%% across all 7 targets (Python, JS, TS, Rust, Go, C++20, and Erlang) with live execution checks.
% !caps: (!io !fs !exec)
xar_st_t9c_mod_traits(Td) ->
    SExp = ("(module m\n" ++ "  (export Ord)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" ++ "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n" ++ "(import m)\n" ++ "(def main () -> (list i64) (list (cmp 7 2) (m/cmp 2 7) (cmp \"abc\" \"z\")))\n"),
    SSame = ("(module m\n" ++ "  (export Ord cmp)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n" ++ "(module n\n" ++ "  (export Ord cmp)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n" ++ "(import m :as mm)\n" ++ "(import n :as nn)\n" ++ "(def main () -> (list i64) (list (mm/cmp 7 2) (nn/cmp 7 2)))\n"),
    SCross = ("(module m\n" ++ "  (export Ord cmp)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n" ++ "(import m :only (Ord cmp))\n" ++ "(struct Box (w i64))\n" ++ "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n" ++ "(def main () -> (list i64) (list (cmp 9 4) (m/cmp 1 3) (cmp (make-box 7) (make-box 2))))\n"),
    SCallerGen = ("(module m\n" ++ "  (export Ord twice)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" ++ "  (def (twice (a Ord)) ((x a) (y a)) -> i64 (+ (cmp x y) (cmp x y))))\n" ++ "(import m)\n" ++ "(struct Box (w i64))\n" ++ "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n" ++ "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n" ++ "(def main () -> (list i64) (list (twice 5 2) (twice \"abcd\" \"z\") (twice (make-box 7) (make-box 2))))\n"),
    SGo = ("(module m\n" ++ "  (export Ord)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" ++ "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n" ++ "(module n\n" ++ "  (export Ord cmp)\n" ++ "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n" ++ "(import m)\n" ++ "(import n :as nn)\n" ++ "(def go-check ((a i64) (b i64)) -> i64 (+ (* 100 (cmp a b)) (+ (* 10 (m/cmp b a)) (+ (cmp \"abc\" \"z\") (nn/cmp a b)))))\n"),
    CppVecI64 = ("#include <iostream>\n" ++ "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }"),
    R1 = xar_st_t10_run5(
        Td,
        "t9c_mod_exp",
        SExp,
        "print(main())",
        "console.log(main().map(String).join(','));",
        "console.log(main().map(String).join(','));",
        CppVecI64,
        "[5, -5, 2]",
        "5,-5,2",
        "[5,-5,2]",
        "5,-5,2"
    ),
    R2 = xar_st_t10_run5(
        Td,
        "t9c_mod_same",
        SSame,
        "print(main())",
        "console.log(main().map(String).join(','));",
        "console.log(main().map(String).join(','));",
        CppVecI64,
        "[5, 9]",
        "5,9",
        "[5,9]",
        "5,9"
    ),
    R3 = xar_st_t10_run5(
        Td,
        "t9c_mod_cross",
        SCross,
        "make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
        "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
        "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
        CppVecI64,
        "[5, -2, 5]",
        "5,-2,5",
        "[5,-2,5]",
        "5,-2,5"
    ),
    R4 = xar_st_t10_run5(
        Td,
        "t9c_mod_caller_gen",
        SCallerGen,
        "make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
        "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
        "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
        CppVecI64,
        "[6, 6, 10]",
        "6,6,10",
        "[6,6,10]",
        "6,6,10"
    ),
    R5 = xar_st_t9c_same_struct(Td),
    PSame = xar_parse_lisp(SSame),
    PCross = xar_parse_lisp(SCross),
    PGo = xar_parse_lisp(SGo),
    case (al_null(al_car(PSame)) orelse al_null(al_car(PCross)) orelse al_null(al_car(PGo))) of
        true -> xar_st_report("t9c-mod-traits", nil, "parse error in t9c-mod-traits fixtures");
        false ->
            {values, RsSame, _A1, _B1, _C1, _D1} = xar_render_program_src(SSame, al_cdr(PSame), "rust", nil),
            {values, RsCross, _A2, _B2, _C2, _D2} = xar_render_program_src(SCross, al_cdr(PCross), "rust", nil),
            {values, GoSrc, _A3, _B3, _C3, _D3} = xar_render_go_program_src(SGo, al_cdr(PGo), nil),
            Fr = xar_path_join(Td, "t9c_mod_same.rs"),
            Fg = xar_path_join(Td, "t9c_mod_traits.go"),
            write_file(Fr, RsSame),
            write_file(Fg, GoSrc),
            {values, OkRs, ERs} = xar_validate_rust(Fr, Td),
            {values, OkGf, EGf} = xar_validate_go(Fg),
            xar_safe_unlink(Fr),
            xar_safe_unlink(Fg),
            OkGoRun = xar_st_run_go(Td, "t9c_mod_go", GoSrc, "461"),
            OkRsTxt = xar_has_all(RsCross, "use crate::m::{Ord, cmp};", "impl crate::m::Ord for Box {"),
            OkGoTxt = xar_has_all(
                GoSrc,
                "type M__Ord[A any] interface {",
                "type N__Ord[A any] interface {",
                "type M__OrdI64 struct{}",
                "type N__OrdI64 struct{}",
                "func m__cmp(",
                "func n__cmp("
            ),
            Ok = case al_truthy(al_at(R1, 0)) of
                true ->
                    case al_truthy(al_at(R2, 0)) of
                        true ->
                            case al_truthy(al_at(R3, 0)) of
                                true ->
                                    case al_truthy(al_at(R4, 0)) of
                                        true ->
                                            case al_truthy(al_at(R5, 0)) of
                                                true ->
                                                    case al_truthy(OkRs) of
                                                        true ->
                                                            case al_truthy(OkGf) of
                                                                true ->
                                                                    case al_truthy(OkGoRun) of
                                                                        true ->
                                                                            case al_truthy(OkRsTxt) of true -> OkGoTxt; false -> nil end;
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
            xar_st_report(
                "t9c-mod-traits",
                Ok,
                case al_truthy(Ok) of
                    true -> "module-scoped traits (export, same-name m/n, cross-module impl, caller-side generic C++20, same-named struct impls) verified live across Py/JS/TS/Erl/C++20 + rustc + gofmt + go build";
                    false ->
                        (al_at(R1, 1) ++ " " ++ al_at(R2, 1) ++ " " ++ al_at(R3, 1) ++ " " ++ al_at(R4, 1) ++ " " ++ al_at(R5, 1) ++ " rs=" ++ xar_okstr(OkRs, ERs) ++ " gofmt=" ++ xar_okstr(OkGf, EGf) ++ " go-run=" ++ case al_truthy(OkGoRun) of
                    true -> "t";
                    false -> "nil"
                end ++ " rs-txt=" ++ case al_truthy(OkRsTxt) of
                    true -> "t";
                    false -> "nil"
                end ++ " go-txt=" ++ case al_truthy(OkGoTxt) of
                    true -> "t";
                    false -> "nil"
                end)
                end
            )
    end.

%% Executable Wave-T11 fixture: `int`/`number`/`num` signatures, single, multiple and 3-deep
%% supertraits, defaults inherited and overridden (one written with `defun`, one returning the type
%% variable from no argument), and parameterized impls over `(list a)`, nested lists and `(pair a b)`.
xar_st_t11_run_src() ->
    ("(struct Point (px i64) (py i64))\n" ++ "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" ++ "(trait (Show a) (shw ((x a)) -> str))\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (lt ((x a) (y a)) -> bool)\n" ++ "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" ++ "(trait (Pretty a) :super ((Eq a) (Show a))\n" ++ "  (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n" ++ "  (defun twice ((x a)) -> str (cat (shw x) (shw x))))\n" ++ "(trait (Top a) :super (Pretty a)\n" ++ "  (def top ((x a)) -> str (cat (pretty x) (twice x))))\n" ++ "(trait (Zero a)\n" ++ "  (zero () -> a)\n" ++ "  (def dup-zero () -> a (zero)))\n" ++ "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" ++ "(impl (Eq Point) (def eqv ((x Point) (y Point)) -> bool (and (= (Point-px x) (Point-px y)) (= (Point-py x) (Point-py y)))))\n" ++ "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (and (= (len x) (len y)) (eqv (list-head-or x 0) (list-head-or y 0)))))\n" ++ "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n" ++ "(impl (Show i64) (def shw ((x i64)) -> str (str x)))\n" ++ "(impl (Show Point) (def shw ((x Point)) -> str (cat \"P\" (str (Point-px x)))))\n" ++ "(impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> str (cat \"L\" (str (len x)))))\n" ++ "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" ++ "(impl (Ord Point)\n" ++ "  (def lt ((x Point) (y Point)) -> bool (< (Point-px x) (Point-px y)))\n" ++ "  (def le ((x Point) (y Point)) -> bool (<= (Point-py x) (Point-py y))))\n" ++ "(impl (Pretty i64))\n" ++ "(impl (Pretty Point) (def pretty ((x Point)) -> str (cat \"[\" (shw x) \"]\")))\n" ++ "(impl (Top i64))\n" ++ "(trait (Tag a) (tag ((x a)) -> str))\n" ++ "(impl (Tag num) (def tag ((x num)) -> str \"num\"))\n" ++ "(impl (Tag f64) (def tag ((x f64)) -> str \"f64\"))\n" ++ "(impl (Tag int) (def tag ((x int)) -> str \"int\"))\n" ++ "(impl (Zero i64) (def zero () -> i64 0))\n" ++ "(def (le3 (a Ord)) ((x a) (y a) (z a)) -> bool (and (le x y) (le y z)))\n" ++ "(def bump ((n int)) -> int (+ n 1))\n" ++ "(def keep ((k number)) -> number k)\n" ++ "(def add-num ((a num) (b num)) -> num (+ a b))\n" ++ "(def sq ((n int)) -> int (* n n))\n" ++ "(def b2i ((b bool)) -> i64 (if b 1 0))\n" ++ "(def main () -> (list i64)\n" ++ "  (let* ((p1 (make-Point 5 1)) (p2 (make-Point 1 2)) (p3 (make-Point 1 9)) (p4 (make-Point 5 2))\n" ++ "         ((l12 (list i64)) (list 1 2)) ((l15 (list i64)) (list 1 5)) ((l22 (list i64)) (list 2 2))\n" ++ "         ((n1 (list (list i64))) (list (list 1 2) (list 3))) ((n2 (list (list i64))) (list (list 9 9) (list 4))))\n" ++ "    (list (b2i (le 1 2)) (b2i (le 2 1)) (b2i (le 2 2)) (b2i (le p1 p2)) (b2i (le p3 p4))\n" ++ "          (b2i (le3 1 2 3)) (b2i (eqv l12 l15)) (b2i (eqv l12 l22)) (bump 41) (keep 7) (b2i (eqv n1 n2)) (dup-zero) (add-num 30 12))))\n" ++ "(def strs () -> (list str)\n" ++ "  (let (((l3 (list i64)) (list 1 2 3)))\n" ++ "    (list (pretty 7) (pretty (make-Point 3 4)) (twice 7) (twice (make-Point 3 4)) (shw l3) (top 5) (tag 42) (tag 3.5) (str (sq 3037000500)))))\n").

%% Typed Wave-T11 fixture whose Rust, Go and C++20 views are complete programs: every rendered
%% signature (defaults, parameterized impls, `int`, `num`, `number`) is called, and `big` / `bad`
%% must fail loudly (int overflow, int mixed with f64) instead of answering wrongly.
xar_st_t11_typed_src() ->
    ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" ++ "(trait (Show a) (shw ((x a)) -> i64))\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (lt ((x a) (y a)) -> bool)\n" ++ "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" ++ "(trait (Pretty a) :super ((Eq a) (Show a))\n" ++ "  (def pretty ((x a)) -> i64 (+ 1 (shw x)))\n" ++ "  (defun twice ((x a)) -> i64 (* 2 (shw x))))\n" ++ "(trait (Top a) :super (Pretty a)\n" ++ "  (def top ((x a)) -> i64 (+ (shw x) (pretty x))))\n" ++ "(trait (Zero a)\n" ++ "  (zero () -> a)\n" ++ "  (def unit () -> a)\n" ++ "  (def dup-zero () -> a (zero)))\n" ++ "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" ++ "(impl (Show i64) (def shw ((x i64)) -> i64 x))\n" ++ "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" ++ "(impl (Pretty i64) (def twice ((x i64)) -> i64 (* 3 x)))\n" ++ "(impl (Top i64))\n" ++ "(impl (Zero i64) (def zero () -> i64 0) (def unit () -> i64 1))\n" ++ "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (= (len x) (len y))))\n" ++ "(impl ((a Ord)) (Ord (list a)) (def lt ((x (list a)) (y (list a))) -> bool (< (len x) (len y))))\n" ++ "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n" ++ "(def (ge (a Ord)) ((x a) (y a)) -> bool (le y x))\n" ++ "(def sq ((n int)) -> int (* n n))\n" ++ "(def bump ((n int)) -> int (+ n 1))\n" ++ "(def add-num ((a num) (b number)) -> num (+ a b))\n" ++ "(def keep ((k number)) -> number k)\n" ++ "(def b2i ((b bool)) -> i64 (if b 1 0))\n" ++ "(def drive ((l1 (list i64)) (l2 (list i64)) (l3 (list i64)) (l4 (list i64))) -> i64\n" ++ "  (+ (b2i (le 1 2)) (* 10 (b2i (le 2 1))) (* 100 (b2i (eqv l1 l2))) (* 1000 (b2i (le l3 l4)))\n" ++ "     (pretty 7) (twice 7) (top 7) (b2i (ge 2 1)) (dup-zero) (unit)))\n" ++ "(def dint () -> int (bump (sq 1000)))\n" ++ "(def dnum () -> num (add-num (keep 30) 12))\n" ++ "(def big () -> int (sq (sq (sq 3037000500))))\n" ++ "(def bad () -> num (add-num 1 2.5))\n").

%% Module-scoped Wave-T11 fixture: a top-level defaulting trait implemented inside one module, and a
%% defaulting trait declared, implemented and called inside another.
xar_st_t11_mod_src() ->
    ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (lt ((x a) (y a)) -> bool)\n" ++ "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" ++ "(module m1\n" ++ "  (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" ++ "  (impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" ++ "  (def run1 () -> bool (le 1 2)))\n" ++ "(module m2\n" ++ "  (trait (Area a)\n" ++ "    (area ((x a)) -> i64)\n" ++ "    (def dbl-area ((x a)) -> i64 (* 2 (area x))))\n" ++ "  (impl (Area i64) (def area ((x i64)) -> i64 (* x x)))\n" ++ "  (def run2 () -> i64 (dbl-area 3)))\n" ++ "(def main () -> i64 (if (m1/run1) (m2/run2) 0))\n").

%% Name-collision Wave-T11 fixture: user declarations already named like every synthesized name
%% (`AlienInt`, `AlienNum`, `AlInt`, `OrdDefaults`, `Ord_i64`, `ord-default-le`).
xar_st_t11_col_src() ->
    ("(struct AlienInt (v i64))\n" ++ "(struct AlienNum (v i64))\n" ++ "(struct AlInt (v i64))\n" ++ "(struct OrdDefaults (v i64))\n" ++ "(struct Ord_i64 (v i64))\n" ++ "(def ord-default-le ((x i64) (y i64)) -> bool (= x y))\n" ++ "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (lt ((x a) (y a)) -> bool)\n" ++ "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" ++ "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" ++ "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" ++ "(trait (Tag a) (def tag ((x a)) -> str (str \"AlienSelfTy fn foo<T>(x)\")))\n" ++ "(impl (Tag i64))\n" ++ "(impl ((a Tag)) (Tag (list a)) (def tag ((x (list a))) -> str (str \"fn bar<U>(y)\")))\n" ++ "(trait (Fmt a) (fmt ((x a)) -> i64))\n" ++ "(impl (Fmt int) (def fmt ((x int)) -> i64 1))\n" ++ "(impl (Fmt i64) (def fmt ((x i64)) -> i64 2))\n" ++ "(def bump ((n int)) -> int (+ n 1))\n" ++ "(def fmt1 () -> i64 (fmt (bump 0)))\n" ++ "(def keep ((k num)) -> num k)\n" ++ "(def main () -> i64 (if (le 1 2) (if (ord-default-le 5 5) 2 1) 0))\n").

%% Rust driver for the typed fixture: a `main` printing every result and catching the two expected
%% panics (the view defines `al_truthy` itself).
xar_st_t11_rs_tail() ->
    ("fn main() {\n" ++ "    println!(\"{}|{}|{}\", drive(vec![1, 2], vec![3, 4], vec![1, 2], vec![5, 6, 7]), dint(), dnum());\n" ++ "    std::panic::set_hook(Box::new(|_| {}));\n" ++ "    println!(\"{}|{}\", if std::panic::catch_unwind(|| big()).is_err() { \"overflow\" } else { \"wrapped\" },\n" ++ "             if std::panic::catch_unwind(|| bad()).is_err() { \"mixed\" } else { \"silent\" });\n" ++ "}\n").

%% C++20 driver for the typed fixture, catching the two expected exceptions.
xar_st_t11_cpp_tail() ->
    ("#include <iostream>\n" ++ "int main() {\n" ++ "  std::cout << drive({1, 2}, {3, 4}, {1, 2}, {5, 6, 7}) << \"|\" << dint() << \"|\" << dnum().iv << \"\\n\";\n" ++ "  const char* a = \"wrapped\"; const char* b = \"silent\";\n" ++ "  try { (void)big(); } catch (const std::overflow_error&) { a = \"overflow\"; }\n" ++ "  try { (void)bad(); } catch (const std::domain_error&) { b = \"mixed\"; }\n" ++ "  std::cout << a << \"|\" << b << \"\\n\";\n" ++ "  return 0;\n" ++ "}\n").

%% Compile a rendered Rust program plus `tail` into a binary with `rustc` and compare its stdout with
%% `want` (reporting `[SKIP]` when `rustc` is absent).
% !caps: (!io !fs !exec)
xar_st_run_rust(Td, Stem, Rs, Tail, Want) ->
    Rc = xar_which_cached("rustc", Td),
    case (Rc =:= "") of
        true ->
            xar_skip("rustc", (Stem ++ " rust run"), (Td ++ "/x")),
            true;
        false ->
            Src = xar_path_join(Td, (Stem ++ ".rs")),
            Exe = xar_path_join(Td, (Stem ++ "_bin")),
            _W = write_file(Src, (Rs ++ "\n" ++ Tail)),
            Cr = sys_exec([Rc, "--edition=2021", "-o", Exe, Src], ""),
            xar_safe_unlink(Src),
            case (not (al_car(Cr) =:= 0)) of
                true ->
                    print(("  " ++ Stem ++ " rustc: " ++ xar_trim(al_nth(2, Cr)))),
                    nil;
                false ->
                    Rr = sys_exec([Exe], ""),
                    xar_safe_unlink(Exe),
                    ((al_car(Rr) =:= 0) andalso (xar_trim(al_car(al_cdr(Rr))) =:= Want))
            end
    end.

%% Type-check a rendered Go file as a real module with `go build` and `go vet` (offline, local
%% toolchain), reporting `[SKIP]` when `go` is absent.
% !caps: (!io !fs !exec)
xar_st_go_build(Td, Stem, GoSrc) ->
    Gob = xar_which_cached("go", Td),
    case (Gob =:= "") of
        true ->
            xar_skip("go", (Stem ++ " go build"), (Td ++ "/x")),
            true;
        false ->
            Dir = xar_path_join(Td, (Stem ++ "_go")),
            _M = sys_mkdir(Dir),
            _A = write_file(xar_path_join(Dir, "go.mod"), ("module " ++ Stem ++ "\n\ngo 1.21\n")),
            _B = write_file(xar_path_join(Dir, "view.go"), GoSrc),
            Sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" build ./... && \"$1\" vet ./...",
            R = sys_exec(["/bin/sh", "-c", Sh, "_", Gob, Dir], ""),
            sys_exec(["/bin/rm", "-rf", "--", Dir], ""),
            case (al_car(R) =:= 0) of
                true -> true;
                false ->
                    print(("  " ++ Stem ++ " go build/vet: " ++ xar_trim((al_nth(1, R) ++ al_nth(2, R))))),
                    nil
            end
    end.

%% Assert the Python view: `Protocol` supertrait bases, concrete default methods, inherited-default
%% stubs, a monomorphized return-only default, PEP 695 constrained impl classes, checked `num` math.
xar_st_t11_py_ok(Py) ->
    xar_st_m_chk(
        Py,
        [a__has(
            "class Ord[A](Eq[A], Protocol):",
            "    def le(self, x: A, y: A) -> bool:\n        return ord_default_le(x, y)",
            "class Pretty[A](Eq[A], Show[A], Protocol):",
            "class Top[A](Pretty[A], Protocol):",
            "    def twice(self, x: A) -> str:\n        return pretty_default_twice(x)",
            "def ord_i64_le(x: int, y: int) -> bool:\n    return ord_default_le(x, y)",
            "def zero_i64_dup_zero() -> int:\n    return zero()",
            "def ord_default_le[A: Ord](x: A, y: A) -> bool:",
            "class Eq_list_a[A: Eq]:",
            "class Eq_pair_a_b[A: Eq, B: Eq]:",
            "def bump(n: int) -> int:",
            "def keep(k: int | float) -> int | float:",
            "    return al_num_add(a, b)",
            "raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")"
        ), a__no(":super", ":alien")]
    ).

%% Assert the JavaScript view: JSDoc `@see` supertrait links, frozen defaults companions and stubs.
xar_st_t11_js_ok(Js) ->
    xar_st_m_chk(
        Js,
        [a__has(
            " * @see Eq supertrait: every Ord impl also implements Eq<A>",
            " * @see Show supertrait: every Pretty impl also implements Show<A>",
            "const OrdDefaults = Object.freeze({ le: ordDefaultLe });",
            "const PrettyDefaults = Object.freeze({ pretty: prettyDefaultPretty, twice: prettyDefaultTwice });",
            "function ordI64Le(x, y) {\n  return ordDefaultLe(x, y);",
            "@template A @type {Eq<readonly A[]>} */",
            "/** @param {(bigint | number)} k @returns {(bigint | number)} */"
        ), a__no(":super", ":alien")]
    ).

%% Assert the TypeScript view: `extends` interfaces, impl objects that also expose their supertrait
%% methods through lazy getters (plain and in generic factories), defaults companions, exact types.
xar_st_t11_ts_ok(Ts) ->
    xar_st_m_chk(
        Ts,
        [a__has(
            "export interface Ord<A = unknown> extends Eq<A> {",
            "export interface Pretty<A = unknown> extends Eq<A>, Show<A> {",
            "export interface Top<A = unknown> extends Pretty<A> {",
            "export const OrdDefaults = { le: ordDefaultLe } as const;",
            "const Ord_i64: Ord<bigint> = { get eqv() { return Eq_i64.eqv; }, lt: ordI64Lt, le: ordI64Le };",
            "const Pretty_i64: Pretty<bigint> = { get eqv() { return Eq_i64.eqv; }, get shw() { return Show_i64.shw; }, ",
            "const Top_i64: Top<bigint> = { get pretty() { return Pretty_i64.pretty; }, ",
            "const Eq_list_a = <A extends Eq>(): Eq<readonly A[]> => ({ eqv: eqListAEqv });",
            "export function bump(n: bigint): bigint {",
            "export function keep(k: (bigint | number)): (bigint | number) {"
        ), a__no(":super", ":alien")]
    ).

%% Assert the Rust typed view: checked `int` / `num` preamble stating the i128 limit, transitive
%% supertrait calls through `Self::`, a concrete forwarder for a non-dispatching method, and
%% `impl<...>` blocks that never strip a method's own generics or touch string literals.
xar_st_t11_rs_ok(Rs) ->
    xar_st_m_chk(
        Rs,
        [a__has(
            "// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and",
            "pub type AlienInt = i128;",
            "pub enum AlienNum {\n    Int(AlienInt),\n    F64(f64),\n}",
            "    a.into().checked_mul(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")",
            "pub trait Ord: Eq {",
            "pub trait Pretty: Eq + Show {",
            "pub trait Top: Pretty {",
            "    fn top(x: Self) -> i64 where Self: Sized + Clone {\n        (Self::shw(x.clone()) + Self::pretty(x.clone()))",
            "impl Pretty for i64 {\n    fn twice(x: i64) -> i64 {",
            "impl<A: Eq + Clone> Eq for Vec<A> {\n    fn eqv(x: Vec<A>, y: Vec<A>) -> bool {",
            "impl<A: Eq + Clone, B: Eq + Clone> Eq for (A, B) {",
            "pub fn dup_zero() -> i64 {\n    <i64 as Zero>::dup_zero()",
            "    fn unit() -> Self;",
            "pub fn sq(n: AlienInt) -> AlienInt {\n    al_int_mul(n, n)",
            "pub fn add_num(a: AlienNum, b: AlienNum) -> AlienNum {\n    al_num_add(a, b)",
            "    add_num(keep(al_num_from(30)), al_num_from(12))"
        ), a__no("AlienSelfTy", "default_", "bigint(")]
    ).

%% Assert the Go typed view: checked 64-bit `AlInt`, embedded supertrait interfaces, the embeddable
%% defaults struct, impl structs embedding supertrait impls (with type arguments) and defaults,
%% `any` forwarders and unconstrained generics with a requires note.
xar_st_t11_go_ok(Go) ->
    xar_st_m_chk(
        Go,
        [a__has(
            "type AlInt = int64",
            "func alIntMul(a, b AlInt) AlInt {",
            "func sq(n AlInt) AlInt {\n\treturn alIntMul(n, n)",
            "func addNum(a any, b any) any {\n\treturn alNumAdd(a, b)",
            "type Ord[A any] interface {\n\tEq[A]\n\tlt(x A, y A) bool\n\tle(x A, y A) bool\n}",
            "type Top[A any] interface {\n\tPretty[A]\n",
            "type OrdDefaults[A any] struct{}",
            "func (OrdDefaults[A]) le(x A, y A) bool {\n\treturn ordDefaultLe(x, y)",
            "type OrdI64 struct {\n\tEqI64\n\tOrdDefaults[int64]\n}",
            "type TopI64 struct {\n\tPrettyI64\n\tTopDefaults[int64]\n}",
            "type OrdListA[A any] struct {\n\tEqListA[A]\n\tOrdDefaults[[]A]\n}",
            "func (ZeroI64) dupZero() int64 {",
            "func ordDefaultLe[A any](x A, y A) bool {",
            "func ge[A any](x A, y A) bool {"
        ), a__no("math/big", "*big.Int", "func (OrdI64) le(")]
    ).

%% Assert the Erlang view: supertrait and optional-callback notes, stub forwarding, `number()` specs.
xar_st_t11_erl_ok(Erl) ->
    xar_st_m_chk(
        Erl,
        [a__has(
            "% Supertraits: Eq (every Ord impl also implements each).",
            "% Supertraits: Eq, Show (every Pretty impl also implements each).",
            "% -optional_callbacks([le/2]).",
            "% Defaults: an impl omitting a method falls back to ord_default_le/2.",
            "ord_i64_le(X, Y) ->\n    ord_default_le(X, Y).",
            "% -spec keep(number()) -> number().",
            "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}})."
        ), a__no(":super", ":alien")]
    ).

%% Assert the C++20 typed view: the checked `AlInt` preamble, supertrait-conjoined concepts, and
%% parameterized impl overloads declared unconstrained above the concept that must see them.
xar_st_t11_cpp_ok(Cpp) ->
    case al_truthy(xar_st_m_chk(
        Cpp,
        [a__has(
            "using AlInt = int64_t;",
            "throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");",
            "throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");",
            "[[nodiscard]] AlInt sq(AlInt n) {\n  return al_int_mul(n, n);",
            "concept Ord = Eq<A> && requires(A lt_x, A lt_y, A le_x, A le_y) {",
            "concept Top = Pretty<A> && requires(A top_x) {",
            "template <typename A = AlVal>\n[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);\n",
            "// requires: Eq<A> (checked by Alien; these overloads are declared unconstrained above the concept so it can see them)",
            "[[nodiscard]] bool le(int64_t x, int64_t y) {\n  return ord_default_le(x, y);",
            "[[nodiscard]] int64_t dup_zero() {\n  return zero();",
            "[[nodiscard]] int64_t unit();"
        ), a__no(":super")]
    )) of
        true ->
            (string_find(Cpp, "[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);", 0) < string_find(Cpp, "concept Eq = ", 0));
        false -> nil
    end.

%% Assert both compact paths keep `:super`, `defun` defaults and parameterized impl headers verbatim.
xar_st_t11_cmp_ok(CmpSrc, CmpAst) ->
    case al_truthy(xar_has_all(
        CmpSrc,
        "(trait (Ord a) :super (Eq a)",
        "(trait (Pretty a) :super ((Eq a) (Show a))",
        "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))",
        "twice ((x a)) -> str (cat (shw x) (shw x))))",
        "(impl ((a Eq)) (Eq (list a))",
        "(impl ((a Eq) (b Eq)) (Eq (pair a b))",
        "(def keep ((k number)) -> number k)"
    )) of
        true ->
            xar_has_all(
                CmpAst,
                "(trait (ord a) :super (eq a)",
                "(trait (pretty a) :super ((eq a) (show a))",
                "(impl ((a eq)) (eq (list a))",
                "(def bump ((n int)) -> int"
            );
        false -> nil
    end.

%% Render one source to a target, returning only the output text.
% local
% -spec xar_st_t11_r(any(), string()) -> any().
xar_st_t11_r(Src, Lang) ->
    Pres = xar_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> "";
        false -> xar_st_m_rs(Src, al_cdr(Pres), Lang, nil)
    end.

%% Run the executable fixture on Python, JavaScript, TypeScript, Erlang and C++20 (C++20's 64-bit
%% view must throw on the exact 2^63-scale square that the other targets print).
% !caps: (!io !fs !exec)
xar_st_t11_run_check(Td) ->
    Src = xar_st_t11_run_src(),
    Want = "1,0,1,1,0,1,1,0,42,7,0,0,42|<7>,[P3],77,P3P3,L3,<5>55,int,f64,9223372037000250000",
    Py = xar_st_t11_r(Src, "py"),
    Js = xar_st_t11_r(Src, "js"),
    Ts = xar_st_t11_r(Src, "ts"),
    Erl = xar_st_t11_r(Src, "erl"),
    Cpp = xar_st_t11_r(Src, "cpp"),
    OkPy = xar_st_run_py(
        Td,
        "t11v2-py",
        Py,
        "make_point = Point\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nprint(','.join(map(str, main())) + '|' + ','.join(strs()))",
        Want
    ),
    OkJs = xar_st_run_js(
        Td,
        "t11v2-js",
        Js,
        "const makePoint=(px,py)=>new Point(px,py), pointPx=p=>p.px, pointPy=p=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
        Want
    ),
    OkTs = xar_st_run_ts(
        Td,
        "t11v2-ts",
        Ts,
        "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
        Want
    ),
    OkErl1 = xar_st_run_erl(Td, "t11v2-erl1", Erl, "alien_mod:main()", "[1,0,1,1,0,1,1,0,42,7,0,0,42]"),
    OkErl2 = xar_st_run_erl(
        Td,
        "t11v2-erl2",
        Erl,
        "alien_mod:strs()",
        "[\"<7>\",\"[P3]\",\"77\",\"P3P3\",\"L3\",\"<5>55\",\"int\",\"f64\",\"9223372037000250000\"]"
    ),
    OkCpp = xar_st_run_cpp_one(
        Td,
        "t11v2_run",
        Cpp,
        ("#include <iostream>\n" ++ "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"|\"; try { (void)strs(); std::cout << \"wrapped\"; } catch (const std::overflow_error&) { std::cout << \"overflow\"; } std::cout << \"\\n\"; return 0; }"),
        "1,0,1,1,0,1,1,0,42,7,0,0,42|overflow"
    ),
    Txt = case al_truthy(xar_st_t11_py_ok(Py)) of
        true ->
            case al_truthy(xar_st_t11_js_ok(Js)) of
                true ->
                    case al_truthy(xar_st_t11_ts_ok(Ts)) of true -> xar_st_t11_erl_ok(Erl); false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    Ok = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkTs) of
                        true ->
                            case al_truthy(OkErl1) of
                                true ->
                                    case al_truthy(OkErl2) of
                                        true ->
                                            case al_truthy(OkCpp) of true -> Txt; false -> nil end;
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
    al_vec([
        Ok,
        ("run:" ++ xar_st_m_flags([("py")(OkPy), ("js")(OkJs), ("ts")(OkTs), ("erl")(case al_truthy(OkErl1) of true -> OkErl2; false -> nil end), ("cpp")(OkCpp), ("txt")(Txt)]))
    ]).

%% Compile and run the typed fixture's Rust and C++20 views (every signature called; overflow and
%% mixed arithmetic caught) and `go build` + `go vet` its Go view.
% !caps: (!io !fs !exec)
xar_st_t11_typed_check(Td) ->
    Src = xar_st_t11_typed_src(),
    Want = "1147|1000001|42\noverflow|mixed",
    Rs = xar_st_t11_r(Src, "rust"),
    Go = xar_st_t11_r(Src, "go"),
    Cpp = xar_st_t11_r(Src, "cpp"),
    OkRs = xar_st_run_rust(Td, "t11v2_typed", Rs, xar_st_t11_rs_tail(), Want),
    OkGo = xar_st_go_build(Td, "t11v2typed", Go),
    OkCpp = xar_st_run_cpp_one(Td, "t11v2_typed_cpp", Cpp, xar_st_t11_cpp_tail(), Want),
    Txt = case al_truthy(xar_st_t11_rs_ok(Rs)) of
        true ->
            case al_truthy(xar_st_t11_go_ok(Go)) of true -> xar_st_t11_cpp_ok(Cpp); false -> nil end;
        false -> nil
    end,
    Ok = case al_truthy(OkRs) of
        true ->
            case al_truthy(OkGo) of
                true ->
                    case al_truthy(OkCpp) of true -> Txt; false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    al_vec([
        Ok,
        (" typed:" ++ xar_st_m_flags([("rs")(OkRs), ("go")(OkGo), ("cpp")(OkCpp), ("rs-c")(xar_st_t11_rs_ok(Rs)), ("go-c")(xar_st_t11_go_ok(Go)), ("cpp-c")(xar_st_t11_cpp_ok(Cpp))]))
    ]).

%% Run the module-scoped fixture on Python, JavaScript, Erlang and C++20 (`18`), `go build` its Go
%% view, and check that the TypeScript view homes the shared default beside the module's impls.
% !caps: (!io !fs !exec)
xar_st_t11_mod_check(Td) ->
    Src = xar_st_t11_mod_src(),
    Py = xar_st_t11_r(Src, "py"),
    Js = xar_st_t11_r(Src, "js"),
    Ts = xar_st_t11_r(Src, "ts"),
    Erl = xar_st_t11_r(Src, "erl"),
    Cpp = xar_st_t11_r(Src, "cpp"),
    Go = xar_st_t11_r(Src, "go"),
    OkPy = xar_st_run_py(Td, "t11v2-mod-py", Py, "print(main())", "18"),
    OkJs = xar_st_run_js(Td, "t11v2-mod-js", Js, "console.log(String(main()));", "18"),
    OkErl = xar_st_run_erl(Td, "t11v2-mod-erl", Erl, "alien_mod:main()", "18"),
    OkCpp = xar_st_run_cpp_one(
        Td,
        "t11v2_mod_cpp",
        Cpp,
        "#include <iostream>\nint main() { std::cout << main_() << \"\\n\"; return 0; }",
        "18"
    ),
    OkGo = xar_st_go_build(Td, "t11v2mod", Go),
    OkTs = xar_st_m_chk(
        Ts,
        [a__has(
            "export namespace m1 {",
            "    return ordDefaultLe(x, y);",
            "  function ordDefaultLe<A extends Ord>(x: A, y: A): boolean {",
            "export namespace m2 {",
            "  export const AreaDefaults = { dblArea: areaDefaultDblArea } as const;"
        ), a__no("m1.ordDefaultLe")]
    ),
    Ok = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkErl) of
                        true ->
                            case al_truthy(OkCpp) of
                                true ->
                                    case al_truthy(OkGo) of true -> OkTs; false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    al_vec([
        Ok,
        (" mod:" ++ xar_st_m_flags([("py")(OkPy), ("js")(OkJs), ("erl")(OkErl), ("cpp")(OkCpp), ("go")(OkGo), ("ts-c")(OkTs)]))
    ]).

%% Check that every synthesized name steps around the user's declarations in all 7 targets (fresh
%% `AlienInt2`, `AlInt2`, `OrdDefaults2`, `Ord_i642`, `ord-default-le2`), running or compiling each
%% view, that `--annotate` shows user source only, and that names merely mentioned in a string or
%% comment emit no alias, helper or import.
% !caps: (!io !fs !exec)
xar_st_t11_col_check(Td) ->
    Src = xar_st_t11_col_src(),
    Forms = al_cdr(xar_parse_lisp(Src)),
    Py = xar_st_t11_r(Src, "py"),
    Js = xar_st_t11_r(Src, "js"),
    Ts = xar_st_t11_r(Src, "ts"),
    Erl = xar_st_t11_r(Src, "erl"),
    Cpp = xar_st_t11_r(Src, "cpp"),
    Go = xar_st_t11_r(Src, "go"),
    Rs = xar_st_t11_r(Src, "rust"),
    PyAnn = xar_st_m_rs(Src, Forms, "py", true),
    OkPy = xar_st_run_py(Td, "t11v2-col-py", Py, "print(str(main()) + ' ' + str(fmt1()))", "2 1"),
    OkJs = xar_st_run_js(Td, "t11v2-col-js", Js, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1"),
    OkTs = xar_st_run_ts(Td, "t11v2-col-ts", Ts, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1"),
    OkErl = xar_st_run_erl(Td, "t11v2-col-erl", Erl, "{alien_mod:main(), alien_mod:fmt1()}", "{2,1}"),
    OkCpp = xar_st_run_cpp_one(
        Td,
        "t11v2_col_cpp",
        Cpp,
        "#include <iostream>\nint main() { std::cout << main_() << \" \" << fmt1() << \"\\n\"; return 0; }",
        "2 1"
    ),
    OkGo = xar_st_go_build(Td, "t11v2col", Go),
    OkRs = begin
        {values, Ok, _E} = xar_st_m_val(Td, "t11v2_col.rs", Rs, "rust"),
        Ok
    end,
    Txt = case al_truthy(xar_has_all(
        Rs,
        "pub type AlienInt2 = i128;",
        "pub enum AlienNum2 {",
        "pub struct AlienInt {",
        "        (\"AlienSelfTy fn foo<T>(x)\").to_string()",
        "        (\"fn bar<U>(y)\").to_string()",
        "impl Fmt for AlienInt2 {"
    )) of
        true ->
            case al_truthy(xar_has_all(
                Go,
                "type AlInt2 = int64",
                "type OrdDefaults2[A any] struct{}",
                "func bump(n AlInt2) AlInt2 {"
            )) of
                true ->
                    case al_truthy(xar_has_all(Cpp, "using AlInt2 = int64_t;", "struct AlInt {")) of
                        true ->
                            case al_truthy(xar_has_all(
                                Ts,
                                "export const OrdDefaults2 = { le: ordDefaultLe2 } as const;",
                                "const Ord_i642: Ord<bigint> = {"
                            )) of
                                true ->
                                    case al_truthy(xar_has_all(
                                        Py,
                                        "class Ord_i642:",
                                        "def ord_default_le2[A: Ord](x: A, y: A) -> bool:",
                                        "def ord_default_le(x: int, y: int) -> bool:"
                                    )) of
                                        true ->
                                            xar_has_all(Erl, "ord_default_le2(X, Y) ->", "ord_default_le(X, Y) ->");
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
    M1src = (";; *big.Int AlienInt AlienNum AlInt\n" ++ "(def s () -> str \"*big.Int AlienInt AlienNum AlInt al_int_add( alIntAdd( al_num_add(\")\n"),
    M1 = case al_truthy(xar_st_m_has_none(
        xar_st_t11_r(M1src, "rust"),
        ["pub type AlienInt", "pub enum AlienNum", "pub fn al_int_add"]
    )) of
        true ->
            case al_truthy(xar_st_m_has_none(xar_st_t11_r(M1src, "cpp"), ["using AlInt", "inline AlInt al_int_add"])) of
                true ->
                    case al_truthy(xar_st_m_has_none(xar_st_t11_r(M1src, "go"), ["type AlInt", "math/big", "func alIntAdd"])) of
                        true ->
                            xar_st_m_has_none(xar_st_t11_r(M1src, "py"), ["def al_num_add"]);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Ann = xar_st_m_chk(
        PyAnn,
        [a__has(
            "# Alien: (def bump ((n int)) -> int (+ n 1))",
            "# Alien: (impl (ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))"
        ), a__no("Alien: (def- ", ":alien", "al-int")]
    ),
    Ok_1 = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkTs) of
                        true ->
                            case al_truthy(OkErl) of
                                true ->
                                    case al_truthy(OkCpp) of
                                        true ->
                                            case al_truthy(OkGo) of
                                                true ->
                                                    case al_truthy(OkRs) of
                                                        true ->
                                                            case al_truthy(Txt) of
                                                                true ->
                                                                    case al_truthy(Ann) of true -> M1; false -> nil end;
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
    al_vec([
        Ok_1,
        (" col:" ++ xar_st_m_flags([("py")(OkPy), ("js")(OkJs), ("ts")(OkTs), ("erl")(OkErl), ("cpp")(OkCpp), ("go")(OkGo), ("rs")(OkRs), ("txt")(Txt), ("ann")(Ann), ("ast-only")(M1)]))
    ]).

%% Self-test case 46 (check 50): Wave-T11 exact numerics (`int`, `num`, `number`), `:super`
%% supertraits (single, multiple, 3-deep), default trait methods inherited and overridden (`def` and
%% `defun`), and parameterized impls (list, nested list, pair) across all 8 targets. Executable
%% views run to identical values under python3, node, Node TS stripping, erl and g++ -std=c++20;
%% the typed Rust view is compiled and run with every signature called, the Go views pass `go build`
%% and `go vet`, int overflow and int/f64 mixing fail loudly, module-scoped traits and name collisions
%% are rendered correctly, and both compact paths round-trip.
% !caps: (!io !fs !exec)
xar_st_t11_int_num_traits_v2(Td) ->
    R1 = xar_st_t11_run_check(Td),
    R2 = xar_st_t11_typed_check(Td),
    R3 = xar_st_t11_mod_check(Td),
    R4 = xar_st_t11_col_check(Td),
    Src = xar_st_t11_run_src(),
    Forms = al_cdr(xar_parse_lisp(Src)),
    CmpOk = xar_st_m_render_src(
        Src,
        Forms,
        (cmp_src(':cmp-src'))(cmp_ast(':cmp')),
        [xar_st_t11_cmp_ok('cmp-src', 'cmp-ast')]
    ),
    Ok = case al_truthy(al_at(R1, 0)) of
        true ->
            case al_truthy(al_at(R2, 0)) of
                true ->
                    case al_truthy(al_at(R3, 0)) of
                        true ->
                            case al_truthy(al_at(R4, 0)) of true -> CmpOk; false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_st_report(
        "t11-int-num-traits-v2",
        Ok,
        case al_truthy(Ok) of
            true -> "int/num/number, :super (single, multiple, 3-deep), def+defun defaults inherited/overridden, list/nested/pair parameterized impls: py/js/ts/erl/c++20 run=1,0,1,1,0,1,1,0,42,7,0,0,42|..., rust+c++20 typed run=1147|1000001|42 with overflow|mixed caught, go build+vet, modules, name collisions, annotate and compact ok";
            false ->
                (al_at(R1, 1) ++ al_at(R2, 1) ++ al_at(R3, 1) ++ al_at(R4, 1) ++ " cmp=" ++ case al_truthy(CmpOk) of
            true -> "t";
            false -> "nil"
        end)
        end
    ).

%% Wave-T11 review fixture [Tools-C1]: two modules each declaring a same-name defaulting trait
%% (`Ord`, whose `le` default returns a different constant) and a same-labelled impl target
%% (`Point`, whose `Shape` impls carry different method sets), the two shapes a trait table keyed by
%% bare trait name bound to the wrong module.
xar_st_t11_fix_scope_src() ->
    ("(module ma\n" ++ "  (struct Point (px i64))\n" ++ "  (trait (Ord a)\n" ++ "    (cmp ((x a) (y a)) -> i64)\n" ++ "    (def le ((x a) (y a)) -> i64 111))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n" ++ "  (trait (Shape a)\n" ++ "    (area ((x a)) -> i64)\n" ++ "    (def dbl ((x a)) -> i64 (* 2 (area x))))\n" ++ "  (impl (Shape Point) (def area ((x Point)) -> i64 7))\n" ++ "  (def run () -> i64 (le 1 2)))\n" ++ "(module mb\n" ++ "  (struct Point (px i64))\n" ++ "  (trait (Ord a)\n" ++ "    (cmp ((x a) (y a)) -> i64)\n" ++ "    (def le ((x a) (y a)) -> i64 999))\n" ++ "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n" ++ "  (trait (Shape a)\n" ++ "    (area ((x a)) -> i64)\n" ++ "    (def dbl ((x a)) -> i64 (* 3 (area x)))\n" ++ "    (def trip ((x a)) -> i64 (* 30 (area x))))\n" ++ "  (impl (Shape Point) (def area ((x Point)) -> i64 5))\n" ++ "  (def run () -> i64 (le 1 2)))\n" ++ "(def main () -> i64 (ma/run))\n" ++ "(def main2 () -> i64 (mb/run))\n").

%% Assert every code target binds each module's impl to that module's own default and leaves `ma`'s
%% same-labelled `Point` impl without `mb`'s extra `trip` method.
% local
% -spec xar_st_t11_fix_scope_text(any(), any(), any(), any(), any(), any(), any()) -> boolean().
xar_st_t11_fix_scope_text(Py, Js, Ts, Go, Rs, Erl, Cpp) ->
    case al_truthy(xar_st_m_chk(
        Py,
        [a__has(
            "def ma__ord_default_le[A: Ma__Ord](x: A, y: A) -> int:\n    return 111",
            "def mb__ord_default_le[A: Mb__Ord](x: A, y: A) -> int:\n    return 999",
            "def ma__ord_i64_le(x: int, y: int) -> int:\n    return ma__ord_default_le(x, y)",
            "def mb__ord_i64_le(x: int, y: int) -> int:\n    return mb__ord_default_le(x, y)"
        ), a__no("ma__shape_default_trip", "ma__shape_point_trip", "ma__ord_default_le2")]
    )) of
        true ->
            case al_truthy(xar_st_m_chk(
                Js,
                [a__has(
                    "function ma__ordDefaultLe(x, y) {\n  return 111n;",
                    "function mb__ordDefaultLe(x, y) {\n  return 999n;",
                    "const Ma__ShapeDefaults = Object.freeze({ dbl: ma__shapeDefaultDbl });",
                    "const Mb__ShapeDefaults = Object.freeze({ dbl: mb__shapeDefaultDbl, trip: mb__shapeDefaultTrip });"
                ), a__no("ma__shapeDefaultTrip", "ma__shapePointTrip")]
            )) of
                true ->
                    case al_truthy(xar_st_m_chk(
                        Ts,
                        [a__has(
                            "export namespace ma {",
                            "export namespace mb {",
                            "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 111n;",
                            "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 999n;",
                            "  export const ShapeDefaults = { dbl: shapeDefaultDbl } as const;",
                            "  export const ShapeDefaults = { dbl: shapeDefaultDbl, trip: shapeDefaultTrip } as const;"
                        ), a__no("ma.ordDefaultLe", "mb.ordDefaultLe")]
                    )) of
                        true ->
                            case al_truthy(xar_st_m_chk(
                                Go,
                                [a__has(
                                    "func ma__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 111",
                                    "func mb__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 999",
                                    "func (Ma__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn ma__ordDefaultLe(x, y)",
                                    "func (Mb__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn mb__ordDefaultLe(x, y)",
                                    "\tMa__ShapeDefaults[Ma__Point]",
                                    "\tMb__ShapeDefaults[Mb__Point]"
                                ), a__no("func (Ma__ShapeDefaults[A]) trip(", "ma__shapeDefaultTrip")]
                            )) of
                                true ->
                                    case al_truthy(xar_st_m_chk(
                                        Rs,
                                        [a__has(
                                            "pub mod ma {",
                                            "pub mod mb {",
                                            "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            111",
                                            "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            999",
                                            "            (2 * Self::area(x.clone()))",
                                            "            (3 * Self::area(x.clone()))"
                                        ), a__no("ma::ord_default_le")]
                                    )) of
                                        true ->
                                            case al_truthy(xar_st_m_chk(
                                                Erl,
                                                [a__has(
                                                    "ma__ord_default_le(X, Y) ->\n    111.",
                                                    "mb__ord_default_le(X, Y) ->\n    999.",
                                                    "ma__ord_i64_le(X, Y) ->\n    ma__ord_default_le(X, Y).",
                                                    "mb__ord_i64_le(X, Y) ->\n    mb__ord_default_le(X, Y)."
                                                ), a__no("ma__shape_default_trip", "ma__shape_point_trip")]
                                            )) of
                                                true ->
                                                    xar_st_m_chk(
                                                        Cpp,
                                                        [a__has(
                                                            "namespace ma {",
                                                            "namespace mb {",
                                                            "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{111};",
                                                            "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{999};",
                                                            "[[nodiscard]] int64_t shape_default_trip(A x);"
                                                        ), a__no("}  // namespace ma\n\nnamespace mb {\n\n[[nodiscard]] int64_t trip(Point x);\n[[nodiscard]] int64_t quad(")]
                                                    );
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
    end.

%% Self-test case 47 (check 50): Wave-T11 adversarial review finding Tools-C1. Two modules declaring
%% same-name traits and same-labelled impl targets must bind each module to its own default and its
%% own method set across all 7 code targets; Python, JavaScript, Erlang and C++20 run `111,999` and
%% the Go and Rust views build.
% !caps: (!io !fs !exec)
xar_st_t11_fix_mod_trait_scope(Td) ->
    Src = xar_st_t11_fix_scope_src(),
    Py = xar_st_t11_r(Src, "py"),
    Js = xar_st_t11_r(Src, "js"),
    Ts = xar_st_t11_r(Src, "ts"),
    Go = xar_st_t11_r(Src, "go"),
    Rs = xar_st_t11_r(Src, "rust"),
    Erl = xar_st_t11_r(Src, "erl"),
    Cpp = xar_st_t11_r(Src, "cpp"),
    OkPy = xar_st_run_py(Td, "t11fix-scope-py", Py, "print(str(main()) + ',' + str(main2()))", "111,999"),
    OkJs = xar_st_run_js(
        Td,
        "t11fix-scope-js",
        Js,
        "console.log(String(main()) + ',' + String(main2()));",
        "111,999"
    ),
    OkErl = xar_st_run_erl(Td, "t11fix-scope-erl", Erl, "{alien_mod:main(), alien_mod:main2()}", "{111,999}"),
    OkCpp = xar_st_run_cpp_one(
        Td,
        "t11fix_scope_cpp",
        Cpp,
        "#include <iostream>\nint main() { std::cout << main_() << \",\" << main2() << \"\\n\"; return 0; }",
        "111,999"
    ),
    OkGo = xar_st_go_build(Td, "t11fixscope", Go),
    OkRs = begin
        {values, Ok, _E} = xar_st_m_val(Td, "t11fix_scope.rs", Rs, "rust"),
        Ok
    end,
    Txt = xar_st_t11_fix_scope_text(Py, Js, Ts, Go, Rs, Erl, Cpp),
    Ok_1 = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkErl) of
                        true ->
                            case al_truthy(OkCpp) of
                                true ->
                                    case al_truthy(OkGo) of
                                        true ->
                                            case al_truthy(OkRs) of true -> Txt; false -> nil end;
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
    xar_st_report(
        "t11-fix-mod-trait-scope",
        Ok_1,
        case al_truthy(Ok_1) of
            true -> "same-name module traits and same-labelled impl targets bind per module across py/js/ts/go/rust/erl/c++20: py/js/erl/c++20 run=111,999, go build+vet, rustc ok";
            false -> ("scope:" ++ xar_st_m_flags([("py")(OkPy), ("js")(OkJs), ("erl")(OkErl), ("cpp")(OkCpp), ("go")(OkGo), ("rs")(OkRs), ("txt")(Txt)]))
        end
    ).

%% Wave-T11 review fixture [Tools-H6]: a trait default method whose body is an `(or ...)` over
%% non-boolean-headed calls, plus a parameterized impl body doing the same, the shapes whose Go view
%% returned the `any`-typed `alOr` thunk from a `bool` function and whose Rust view called `al_or`
%% with no helper defined.
xar_st_t11_fix_or_src() ->
    ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" ++ "(trait (Ord a) :super (Eq a)\n" ++ "  (cmp ((x a) (y a)) -> i64)\n" ++ "  (def le ((x a) (y a)) -> bool (or (eqv x y) (< (cmp x y) 0))))\n" ++ "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" ++ "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" ++ "(def same ((p i64) (q i64)) -> bool (= p q))\n" ++ "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (or (same 7 7) (same 1 2))))\n" ++ "(def b2i ((b bool)) -> i64 (if b 1 0))\n" ++ "(def drive () -> i64 (+ (b2i (le 1 2)) (* 10 (b2i (le 2 2))) (* 100 (b2i (le 3 2)))))\n").

%% Self-test case 48 (check 51): Wave-T11 adversarial review finding Tools-H6. A trait default and a
%% parameterized impl whose bodies are `(or ...)` over non-boolean-headed calls must compile on every
%% target: Go returns a native `bool` (never the `any`-typed `alOr` thunk) and the Rust preamble
%% defines the `al_or` its default-method and parameterized-impl bodies call.
% !caps: (!io !fs !exec)
xar_st_t11_fix_or_defaults(Td) ->
    Src = xar_st_t11_fix_or_src(),
    Py = xar_st_t11_r(Src, "py"),
    Js = xar_st_t11_r(Src, "js"),
    Ts = xar_st_t11_r(Src, "ts"),
    Go = xar_st_t11_r(Src, "go"),
    Rs = xar_st_t11_r(Src, "rust"),
    Erl = xar_st_t11_r(Src, "erl"),
    Cpp = xar_st_t11_r(Src, "cpp"),
    OkPy = xar_st_run_py(Td, "t11fix-or-py", Py, "print(drive())", "11"),
    OkJs = xar_st_run_js(Td, "t11fix-or-js", Js, "console.log(String(drive()));", "11"),
    OkTs = xar_st_run_ts(Td, "t11fix-or-ts", Ts, "console.log(String(drive()));", "11"),
    OkErl = xar_st_run_erl(Td, "t11fix-or-erl", Erl, "alien_mod:drive()", "11"),
    OkCpp = xar_st_run_cpp_one(
        Td,
        "t11fix_or_cpp",
        Cpp,
        "#include <iostream>\nint main() { std::cout << drive() << \"\\n\"; return 0; }",
        "11"
    ),
    OkGo = xar_st_go_build(Td, "t11fixor", Go),
    OkRs = xar_st_run_rust(Td, "t11fix_or", Rs, "fn main() { println!(\"{}\", drive()); }\n", "11"),
    Txt = case al_truthy(xar_st_m_chk(
        Go,
        [a__has(
            "func ordDefaultLe[A any](x A, y A) bool {\n\treturn (alTruthy(eqv(x, y)) || (cmp(x, y) < 0))",
            "func eqListAEqv[A any](x []A, y []A) bool {\n\treturn (alTruthy(same(7, 7)) || alTruthy(same(1, 2)))"
        ), a__no("alOr(", "alAnd(")]
    )) of
        true ->
            case al_truthy(xar_st_m_chk(
                Rs,
                [a__has(
                    "fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } }",
                    "pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; }",
                    "        al_or(Self::eqv(x.clone(), y.clone()), || (Self::cmp(x.clone(), y.clone()) < 0))",
                    "        al_or(same(7, 7), || same(1, 2))"
                ), a__no("pub fn al_or")]
            )) of
                true ->
                    case al_truthy(xar_st_m_chk(
                        Py,
                        [a__has(
                            "def al_or(a, b): return a if al_truthy(a) else b()",
                            "    return al_or(eqv(x, y), lambda: al_bool((cmp(x, y) < 0)))",
                            "    return al_or(same(7, 7), lambda: same(1, 2))"
                        ), a__no(":alien")]
                    )) of
                        true ->
                            case al_truthy(xar_st_m_chk(
                                Js,
                                [a__has(
                                    "const al_or = (a, b) => (al_truthy(a) ? a : b());",
                                    "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                                ), a__no(":alien")]
                            )) of
                                true ->
                                    case al_truthy(xar_st_m_chk(
                                        Ts,
                                        [a__has(
                                            "const al_or = (a: any, b: any) => (al_truthy(a) ? a : b());",
                                            "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                                        ), a__no(":alien")]
                                    )) of
                                        true ->
                                            case al_truthy(xar_st_m_chk(Erl, [a__has("ord_default_le(X, Y) ->\n    case eqv(X, Y) of"), a__no(":alien")])) of
                                                true ->
                                                    xar_st_m_chk(
                                                        Cpp,
                                                        [a__has("[[nodiscard]] bool ord_default_le(A x, A y) {\n  return (al_truthy(eqv(x, y)) || (cmp(x, y) < int64_t{0}));"), a__no(":alien")]
                                                    );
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
    Ok = case al_truthy(OkPy) of
        true ->
            case al_truthy(OkJs) of
                true ->
                    case al_truthy(OkTs) of
                        true ->
                            case al_truthy(OkErl) of
                                true ->
                                    case al_truthy(OkCpp) of
                                        true ->
                                            case al_truthy(OkGo) of
                                                true ->
                                                    case al_truthy(OkRs) of true -> Txt; false -> nil end;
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
    xar_st_report(
        "t11-fix-or-defaults",
        Ok,
        case al_truthy(Ok) of
            true -> "trait default and parameterized impl bodies using (or ...) compile and run on all 7 targets: py/js/ts/erl/c++20/rust run=11, go build+vet with native bool ||, rust preamble defines al_or";
            false -> ("or:" ++ xar_st_m_flags([("py")(OkPy), ("js")(OkJs), ("ts")(OkTs), ("erl")(OkErl), ("cpp")(OkCpp), ("go")(OkGo), ("rs")(OkRs), ("txt")(Txt)]))
        end
    ).

%% Dispatch one numbered self-test case (1..48) in an isolated temp directory for `--st-case` worker subprocesses.
% !caps: (!io !fs !exec !try)
xar_st_run_one(Idx, Td) ->
    case Idx of
        1 -> xar_st_synthetic(Td);
        2 -> xar_st_effects_pure_by_default(Td);
        3 -> xar_st_mini_alien(Td);
        4 -> xar_st_typed_hints(Td);
        5 -> xar_st_compact();
        6 -> xar_st_contracts(Td);
        7 -> xar_st_adt_and_decreases(Td);
        8 -> xar_st_security_fixes(Td);
        9 -> xar_st_sprint234(Td);
        10 -> xar_st_fidelity(Td);
        11 -> xar_st_compact_fidelity();
        12 -> xar_st_mod_scope_and_refinements(Td);
        13 -> xar_st_bytes_case(Td);
        14 -> xar_st_shadowing(Td);
        15 -> xar_st_float_literals(Td);
        16 -> xar_st_reader_parity(Td);
        17 -> xar_st_fix3(Td);
        18 -> xar_st_thread_last(Td);
        19 -> xar_st_js_ints(Td);
        20 -> xar_st_sym_case(Td);
        21 -> xar_st_docblocks(Td);
        22 -> xar_st_go(Td);
        23 -> xar_st_erl(Td);
        24 -> xar_st_r4_10_match(Td);
        25 -> xar_st_r4_11_sem(Td);
        26 -> xar_st_rev_parity(Td);
        27 -> xar_st_sol_5_compact();
        28 -> xar_st_containers_and_helpers(Td);
        29 -> xar_st_wave2_typing(Td);
        30 -> xar_st_sol_1_shebang_eof(Td);
        31 -> xar_st_neon_n23_n24_n25(Td);
        32 -> xar_st_else_or_patterns(Td);
        33 -> xar_st_t7_types_all_langs(Td);
        34 -> xar_st_readable_multiline(Td);
        35 -> xar_st_neon_r1_r17(Td);
        36 -> xar_st_neon_adv_12(Td);
        37 -> xar_st_w8_bug_render(Td);
        38 -> xar_st_cpp(Td);
        39 -> xar_st_t9a_types_all_langs(Td);
        40 -> xar_st_t9a_fixes(Td);
        41 -> xar_st_cpp_regress(Td);
        42 -> xar_st_t9b_types_all_langs(Td);
        43 -> xar_st_t9c_traits_all_langs(Td);
        44 -> xar_st_w10_render_gaps(Td);
        45 -> xar_st_t10_multi_impl_traits(Td);
        46 -> xar_st_t11_int_num_traits_v2(Td);
        47 -> xar_st_t11_fix_mod_trait_scope(Td);
        48 -> xar_st_t11_fix_or_defaults(Td);
        _ -> nil
    end.

%% Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
% !caps: (!actors !fs !exec !try)
xar_st_worker(Parent, SelfExe, Td) ->
    Idx = receive AlMsg_1 -> AlMsg_1 end,
    case (Idx =:= nil orelse Idx =:= []) of
        true -> nil;
        false ->
            Subd = (Td ++ "/c_" ++ al_str(Idx)),
            _Mk = sys_mkdir(Subd),
            Tr = al_try(fun() -> sys_exec([SelfExe, "--st-case", al_str(Idx), Subd], "") end),
            Res = case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
                true -> al_at(Tr, 1);
                false -> [-1, "", ("self-test worker exception: " ++ al_str(al_at(Tr, 1)))]
            end,
            (Parent ! al_vec([ok, self(), Idx, al_car(Res), al_car(al_cdr(Res)), al_nth(2, Res)])),
            xar_st_worker(Parent, SelfExe, Td)
    end.

%% Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
% !caps: (!actors !fs !exec !try)
xar_st_spawn_workers(Parent, SelfExe, Td, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xar_st_worker(Parent, SelfExe, Td) end),
            erlang:monitor(process, Pid),
            xar_st_spawn_workers(Parent, SelfExe, Td, al_wrap((N - 1)), al_cons(Pid, Acc))
    end.

%% Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
% !caps: !actors
xar_st_dispatch_init(Pids, Jobs, Pend, Active) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> {values, Jobs, Pend, Active};
        false -> case (Jobs =:= nil orelse Jobs =:= []) of
            true -> (al_car(Pids) ! nil),
            xar_st_dispatch_init(al_cdr(Pids), nil, Pend, Active);
            false -> (al_car(Pids) ! al_car(Jobs)),
            xar_st_dispatch_init(
                al_cdr(Pids),
                al_cdr(Jobs),
                al_wrap((Pend + 1)),
                al_put(Active, al_car(Pids), al_car(Jobs))
            )
        end
    end.

%% Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
% !caps: !actors
xar_st_pool_loop(Rem, Pend, Alive, Rmap, Active) ->
    case ((Pend =< 0) andalso (Alive =< 0)) of
        true -> Rmap;
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= down)) of
                true -> Wpid = al_nth(1, Msg),
                Cur = maps:get(Wpid, Active, nil),
                Nalive = al_wrap((Alive - 1)),
                case (Cur =:= nil orelse Cur =:= []) of
                    true -> xar_st_pool_loop(Rem, Pend, Nalive, Rmap, Active);
                    false ->
                        xar_st_pool_loop(
                            Rem,
                            al_wrap((Pend - 1)),
                            Nalive,
                            al_put(Rmap, Cur, al_vec([ok, nil, Cur, -1, "", ("[FAIL] self-test case " ++ al_str(Cur) ++ " crashed")])),
                            maps:remove(Wpid, Active)
                        )
                end;
                false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso
                    (al_len(Msg) =:= 6) andalso
                    (al_at(Msg, 0) =:= ok)) of
                    true -> Wpid_1 = al_at(Msg, 1),
                    Idx = al_at(Msg, 2),
                    Nmap = al_put(Rmap, Idx, Msg),
                    Nact = case maps:is_key(Wpid_1, Active) of
                        true -> maps:remove(Wpid_1, Active);
                        false -> Active
                    end,
                    case (Rem =:= nil orelse Rem =:= []) of
                        true ->
                            (Wpid_1 ! nil),
                            xar_st_pool_loop(nil, al_wrap((Pend - 1)), Alive, Nmap, Nact);
                        false ->
                            (Wpid_1 ! al_car(Rem)),
                            xar_st_pool_loop(al_cdr(Rem), Pend, Alive, Nmap, al_put(Nact, Wpid_1, al_car(Rem)))
                    end;
                    false -> xar_st_pool_loop(Rem, Pend, Alive, Rmap, Active)
                end
            end
    end.

%% Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
% -spec xar_strip_nl1(string()) -> string().
xar_strip_nl1(S) ->
    N = al_len(S),
    case ((N > 0) andalso (al_at(S, al_wrap((N - 1))) =:= 10)) of
        true -> al_sub(S, 0, al_wrap((N - 1)));
        false -> S
    end.

%% Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
% !caps: (!io !fs)
xar_st_collect(I, N, Td, Rmap, AllOk, Nskip) ->
    case (I > N) of
        true -> {values, AllOk, Nskip};
        false ->
            M = maps:get(I, Rmap, nil),
            Subd = (Td ++ "/c_" ++ al_str(I)),
            Skp = xar_skip_count(Subd),
            case (M =:= nil orelse M =:= []) of
                true ->
                    print(("[FAIL] self-test case " ++ al_str(I) ++ " missing result")),
                    xar_st_collect(al_wrap((I + 1)), N, Td, Rmap, nil, al_wrap((Nskip + Skp)));
                false ->
                    Rc = al_at(M, 3),
                    Out = al_at(M, 4),
                    Err = al_at(M, 5),
                    case (al_len(Out) > 0) of
                        true -> print(xar_strip_nl1(Out));
                        false -> nil
                    end,
                    case (al_len(Err) > 0) of
                        true -> print(xar_strip_nl1(Err));
                        false -> nil
                    end,
                    case ((not (Rc =:= 0)) andalso (al_len(Out) =:= 0) andalso (al_len(Err) =:= 0)) of
                        true -> print(("[FAIL] self-test case " ++ al_str(I) ++ " exited rc=" ++ al_str(Rc)));
                        false -> nil
                    end,
                    xar_st_collect(
                        al_wrap((I + 1)),
                        N,
                        Td,
                        Rmap,
                        case al_truthy(AllOk) of true -> (Rc =:= 0); false -> nil end,
                        al_wrap((Nskip + Skp))
                    )
            end
    end.

%% Orchestrate all 48 built-in `--self-test` cases (51 reported checks), report optional-tool skip counts and elapsed
%% time, clean up the temp dir, and return exit code 0 or 1.
% !caps: (!io !fs !exec !actors !try)
xar_run_self_test() ->
    Td = xar_make_temp_dir(),
    case (Td =:= nil orelse Td =:= []) of
        true ->
            xar_preflight(),
            xar_st_report("mktemp-dir", nil, "failed to create private temp dir"),
            1;
        false ->
            _Pf = xar_preflight_td(Td),
            T0 = sys_time_ns(),
            Argv0 = al_car(sys_argv()),
            SelfExe = case (is_list(Argv0) andalso (string_find(Argv0, "/", 0) >= 0)) of
                true -> Argv0;
                false -> "/proc/self/exe"
            end,
            Order = [
                15,
                46,
                45,
                41,
                40,
                42,
                43,
                44,
                38,
                39,
                37,
                35,
                36,
                48,
                47,
                32,
                33,
                34,
                6,
                10,
                12,
                16,
                21,
                22,
                28,
                29,
                30,
                31,
                3,
                2,
                20,
                14,
                8,
                9,
                4,
                19,
                1,
                7,
                13,
                17,
                18,
                23,
                24,
                25,
                26,
                27,
                5,
                11
            ],
            Pids = xar_st_spawn_workers(self(), SelfExe, Td, 6, nil),
            {values, Rem, Pend, Active} = xar_st_dispatch_init(Pids, Order, 0, #{}),
            Rmap = xar_st_pool_loop(Rem, Pend, 6, #{}, Active),
            {values, AllOk, Nskip} = xar_st_collect(1, 48, Td, Rmap, true, 0),
            Ms = xar_format_ms((sys_time_ns() - T0)),
            print(
                ("SUMMARY: " ++ case al_truthy(AllOk) of
                    true -> "all checks PASS";
                    false -> "FAIL present"
                end ++ "; SKIP=" ++ al_str(Nskip) ++ " optional-tool checks skipped (not counted as PASS)")
            ),
            xar_rm_temp_dir(Td),
            print(
                ("SELF-TEST " ++ case al_truthy(AllOk) of
                    true -> "ALL PASSED";
                    false -> "FAILED"
                end ++ " in " ++ Ms ++ " ms")
            ),
            case al_truthy(AllOk) of
                true -> 0;
                false -> 1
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

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_equal(A, B) -> A =:= B.

al_eq(A, B) -> A =:= B.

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

