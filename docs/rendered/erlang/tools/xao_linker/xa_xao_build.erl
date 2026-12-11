% [Alien pure view (erlang) | 205 fns, 0 structs | 68 effectful]
% effects: sys-exec=14, spawn=2
-module(alien_mod).
-export([xal_mac_tolower/1, xal_mac_delim_p/1, xal_mac_skip_cmt/3, xal_mac_skip_str/3, xal_mac_match_at_p/3, xal_mac_bar_unesc/1, xal_mac_defmacro_byte/1, xal_mac_scan_bar/5, xal_may_have_defmacro_loop/4, xal_any_has_defmacro_loop_with/2, xal_any_has_defmacro_loop/1, xal_package_unit_srcs_loop_with/4, xal_package_unit_srcs_loop/3, xal_prelude_macro_names_loop/2, xal_prelude_macro_names/1, xal_unit_needs_mexp_loop/4, xal_unit_needs_mexp_p/2, xal_xme_path_narrow/7, xal_index_pre_mod_entries/2, xal_split_prelude_parts/5, xal_split_prelude/2, xal_unit_mod_refs_loop/8, xal_unit_narrow_pre_shas/2, xal_ref_mod_entries_loop/3, xal_xme_collect_loop/14, xal_xme_load_fstats/7, xal_upre_path/5, xal_parse_upre/1, xal_cleanup_upre_tmps/2, xal_exec_upre_job_nt/2, xal_upre_collect_loop/10, xal_upre_merge_types/2, xal_upre_types_list/3, xal_upre_put_strs/2, xal_upre_put_mod_pubs/2, xal_upre_put_mod_exps/3, xal_upre_refs_hit_pub_p/2, xal_upre_merge_mods/3, xal_upre_merge_items/4, xal_format_sexp_lines/2, xal_upre_load_merge/11, xal_prepare_macro_fstats_with/8, xal_prelude_memo_path/3, xal_package_all_src/2, xal_extract_macro_prelude/4, xal_macro_fstats_from_prelude/11, xal_prepare_macro_fstats_full/10, xal_prepare_macro_fstats/7, xal_plan_user_objs/23, xal_plan_all_objs/7, xal_ns_to_ms10/1, xal_fmt_ms10/1, xal_cleanup_stage_info/1, xal_finish_build_staged/8, xal_reap_stale_tmps_script/0, xal_reap_old_format_script/0, xal_hex_run_p/3, xal_legacy_hex16_before_p/2, xal_may_be_legacy_entry_p/1, xal_scan_reap_needs_loop/3, xal_cache_reap_needs/1, xal_check_cache_entries_script/0, xal_has_bad_ctrl_loop/3, xal_has_bad_ctrl_p/1, xal_abs_path_p/1, xal_has_dot_seg_p/1, xal_lstat_symlink_p/1, xal_dir_p/1, xal_match_at_loop/5, xal_proc_env_find_loop/5, xal_getenv/1, xal_current_dir/0, xal_realpath_f_loop/4, xal_realpath_f/1, xal_logical_cwd/0, xal_walk_abs_symlink_stack/2, xal_check_abs_symlink_hit/1, xal_path_symlink_hit/1, xal_prepare_cache_dir/1, xal_strip_trail_slashes_loop/2, xal_strip_trail_slashes/1, xal_split_segs_loop/5, xal_split_segs/1, xal_abs_parent/1, xal_realpath_m_loop/3, xal_realpath_missing/1, xal_resolve_out_native/1, xal_in_dir_p/2, xal_stat_may_be_ef_p/2, xal_read_proc_env/0, xal_env_get_loop/5, xal_env_get/2, xal_default_key_from_env/1, xal_trim_trail_lf/2, xal_sh_resolve_out_script/0, xal_format_cache_alias/1, xal_output_cache_alias_sh/5, xal_native_same_p/4, xal_native_in_dir_p/5, xal_output_cache_alias/5, xal_output_input_alias_loop/3, xal_output_input_alias_native_loop/5, xal_output_input_alias/2, xal_norm_target/1, xal_preflight_build/2, xal_cache_dir_access_err/1, xal_compiler_build_mode_ex/6, xal_o2_mode_p/1, xal_acr_mode_of/1, xal_build_dd_flags_ext/1, xal_rt_acr_key/3, xal_build_manifest_target_tc/7, xal_build_manifest_target/6, xal_rt_compile_worker/2, xal_join_rt_actor/1, xal_incr_pipeline/20, xal_run_miss_build/21, xal_ensure_cached_compiler_snap/3, xal_run_miss_with_compiler/21, xal_build_manifest_private/5, xal_tgen_mod_of/1, xal_tgen_name_p/1, xal_tgen_int_in_p/3, xal_tgen_tp_p/1, xal_tgen_tps_p/2, xal_tgen_def_p/2, xal_tgen_links_p/2, xal_tgen_stub_tail_p/1, xal_tgen_cap_spec_p/1, xal_tgen_bang_p/1, xal_tgen_all_bang_p/1, xal_tgen_has_body_p/1, xal_tgen_stub_p/3, xal_tgen_has_rest_p/1, xal_tgen_valid_p/1, xal_tgen_frees_p/1, xal_tgen_forms/2, xal_tgen_add_names/3, xal_tgen_add_links/3, xal_tgen_tokens/3, xal_tgen_ext_val/1, xal_tgen_link_map/2, xal_tgen_link_map_one/2, xal_tgen_extend/7, xal_tgen_bin_names/4, xal_tgen_add_externs/2, xal_tgen_ext_names/2, xal_tgen_add_externs_loop/4, xal_comdat_sym_p/1, xal_dup_sym_fn/1, xal_comdat_agree_p/3, xal_comdat_ident_p/3, xal_dup_syms_bin/7, xal_dup_syms_loop/3, xal_check_dup_syms/1, xal_stub_cap_mask/1, xal_stub_cap_list_mask/2, xal_xif_seed_impl_caps/3, xal_sig_stdlib_overrides/5, xal_sig_overrides_of/3, xal_sig_override_sigs/7, xal_build_ext_target_manifest/7, xal_dbg_mode_p/1, xal_build_linux_dbg_manifest/7]).

%% Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
% -spec xal_mac_tolower(integer()) -> integer().
xal_mac_tolower(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

%% Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
% -spec xal_mac_delim_p(integer()) -> boolean().
xal_mac_delim_p(C) ->
    ((C =< 32) orelse
        (C =:= 40) orelse
        (C =:= 41) orelse
        (C =:= 59) orelse
        (C =:= 34) orelse
        (C =:= 39) orelse
        (C =:= 44) orelse
        (C =:= 96)).

%% Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
% -spec xal_mac_skip_cmt(string(), integer(), integer()) -> integer().
xal_mac_skip_cmt(S, I, N) ->
    Nl = bytes_find_byte(S, I, 10),
    case (Nl < 0) of
        true -> N;
        false -> Nl
    end.

%% Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
% -spec xal_mac_skip_str(string(), integer(), integer()) -> integer().
xal_mac_skip_str(S, I, N) ->
    case (I >= N) of
        true -> N;
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> al_wrap((I + 1));
                false -> case ((C =:= 92) andalso (al_wrap((I + 1)) < N)) of
                    true -> xal_mac_skip_str(S, al_wrap((I + 2)), N);
                    false -> xal_mac_skip_str(S, al_wrap((I + 1)), N)
                end
            end
    end.

%% Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
% -spec xal_mac_match_at_p(string(), integer(), integer()) -> boolean().
xal_mac_match_at_p(S, I, N) ->
    case (al_wrap((I + 8)) =< N) of
        true ->
            case (xal_mac_tolower(al_at(S, I)) =:= 100) of
                true ->
                    case (xal_mac_tolower(al_at(S, al_wrap((I + 1)))) =:= 101) of
                        true ->
                            case (xal_mac_tolower(al_at(S, al_wrap((I + 2)))) =:= 102) of
                                true ->
                                    case (xal_mac_tolower(al_at(S, al_wrap((I + 3)))) =:= 109) of
                                        true ->
                                            case (xal_mac_tolower(al_at(S, al_wrap((I + 4)))) =:= 97) of
                                                true ->
                                                    case (xal_mac_tolower(al_at(S, al_wrap((I + 5)))) =:= 99) of
                                                        true ->
                                                            case (xal_mac_tolower(al_at(S, al_wrap((I + 6)))) =:= 114) of
                                                                true ->
                                                                    case (xal_mac_tolower(al_at(S, al_wrap((I + 7)))) =:= 111) of
                                                                        true ->
                                                                            case (al_wrap((I + 8)) =:= N) of
                                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                _ ->
                                                                                    xal_mac_delim_p(al_at(S, al_wrap((I + 8))))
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

%% Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
% -spec xal_mac_bar_unesc(integer()) -> integer().
xal_mac_bar_unesc(C) ->
    case (C =:= 110) of
        true -> 10;
        false -> case (C =:= 116) of
            true -> 9;
            false -> case (C =:= 114) of
                true -> 13;
                false -> case (C =:= 34) of
                    true -> 34;
                    false -> case (C =:= 92) of
                        true -> 92;
                        false -> C
                    end
                end
            end
        end
    end.

%% Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
% -spec xal_mac_defmacro_byte(integer()) -> integer().
xal_mac_defmacro_byte(Pos) ->
    case (Pos =:= 0) of
        true -> 100;
        false -> case (Pos =:= 1) of
            true -> 101;
            false -> case (Pos =:= 2) of
                true -> 102;
                false -> case (Pos =:= 3) of
                    true -> 109;
                    false -> case (Pos =:= 4) of
                        true -> 97;
                        false -> case (Pos =:= 5) of
                            true -> 99;
                            false -> case (Pos =:= 6) of
                                true -> 114;
                                false -> case (Pos =:= 7) of
                                    true -> 111;
                                    false -> -1
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
% -spec xal_mac_scan_bar(string(), integer(), integer(), integer(), boolean()) -> {boolean(), integer()}.
xal_mac_scan_bar(S, Idx, N, Pos, Ok) ->
    case (Idx >= N) of
        true -> al_cons(nil, N);
        false ->
            C = al_at(S, Idx),
            case (C =:= 124) of
                true -> al_cons(case al_truthy(Ok) of true -> (Pos =:= 8); false -> nil end, al_wrap((Idx + 1)));
                false -> case (C =:= 92) of
                    true -> case (al_wrap((Idx + 1)) >= N) of
                        true -> al_cons(nil, N);
                        false ->
                            Uc = xal_mac_bar_unesc(al_at(S, al_wrap((Idx + 1)))),
                            Nok = case al_truthy(Ok) of
                                true ->
                                    ((Pos < 8) andalso (xal_mac_tolower(Uc) =:= xal_mac_defmacro_byte(Pos)));
                                false -> nil
                            end,
                            xal_mac_scan_bar(S, al_wrap((Idx + 2)), N, al_wrap((Pos + 1)), Nok)
                    end;
                    false -> Nok_1 = case al_truthy(Ok) of
                        true ->
                            ((Pos < 8) andalso (xal_mac_tolower(C) =:= xal_mac_defmacro_byte(Pos)));
                        false -> nil
                    end,
                    xal_mac_scan_bar(S, al_wrap((Idx + 1)), N, al_wrap((Pos + 1)), Nok_1)
                end
            end
    end.

%% Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
% -spec xal_may_have_defmacro_loop(string(), integer(), integer(), boolean()) -> boolean().
xal_may_have_defmacro_loop(S, I, N, PrevDelim) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case (C =:= 59) of
                true -> xal_may_have_defmacro_loop(S, xal_mac_skip_cmt(S, al_wrap((I + 1)), N), N, true);
                false -> case (C =:= 34) of
                    true -> xal_may_have_defmacro_loop(S, xal_mac_skip_str(S, al_wrap((I + 1)), N), N, true);
                    false -> case (al_truthy(PrevDelim) andalso (C =:= 124)) of
                        true -> Res = xal_mac_scan_bar(S, al_wrap((I + 1)), N, 0, true),
                        case al_truthy(al_car(Res)) of
                            true -> true;
                            false -> xal_may_have_defmacro_loop(S, al_cdr(Res), N, true)
                        end;
                        false -> case al_truthy(xal_mac_delim_p(C)) of
                            true -> xal_may_have_defmacro_loop(S, al_wrap((I + 1)), N, true);
                            false -> case (al_truthy(PrevDelim) andalso al_truthy(xal_mac_match_at_p(S, I, N))) of
                                true -> true;
                                false -> xal_may_have_defmacro_loop(S, al_wrap((I + 1)), N, nil)
                            end
                        end
                    end
                end
            end
    end.

%% Rule out ordinary macro-free units with native byte search before the exact lexical scan.
%% A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
% local
% -spec xal_may_have_defmacro_p(string() | nil) -> boolean().
xal_may_have_defmacro_p(S) ->
    case al_truthy(S) of
        true ->
            case ((bytes_find_byte(S, 0, 124) >= 0) orelse
                (string_find(string:lowercase(S), "defmacro", 0) >= 0)) of
                true ->
                    begin
                        N = al_len(S),
                        xal_may_have_defmacro_loop(S, xal_skip_shebang(S, N), N, true)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
% !caps: (!fs-ro !try)
xal_any_has_defmacro_loop_with(Fstats, SrcMap) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, nil, nil};
        false ->
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            P = al_at(Fs, 1),
            H16 = al_at(Fs, 4),
            Cached = case al_truthy(SrcMap) of
                true -> maps:get(Idx, SrcMap, nil);
                false -> nil
            end,
            Src = case Cached of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_read_matching_source(P, H16)
            end,
            case (Src =:= nil orelse Src =:= []) of
                true -> {values, nil, ("Source changed during XAO build: " ++ P)};
                false -> case al_truthy(xal_may_have_defmacro_p(Src)) of
                    true -> {values, true, nil};
                    false -> xal_any_has_defmacro_loop_with(al_cdr(Fstats), SrcMap)
                end
            end
    end.

%% Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
% !caps: (!fs-ro !try)
xal_any_has_defmacro_loop(Fstats) ->
    xal_any_has_defmacro_loop_with(Fstats, nil).

%% Read every manifest unit source (reusing in-memory src-map when present, verified against scan-time SHA-256), returning digests and sources in order.
% !caps: (!fs-ro !try)
% -spec xal_package_unit_srcs_loop_with(xal_veclist(), any(), xal_strlist(), xal_strlist()) -> any().
xal_package_unit_srcs_loop_with(Fstats, SrcMap, ShasRev, SrcsRev) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, lists:reverse(ShasRev), lists:reverse(SrcsRev), nil};
        false ->
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            P = al_at(Fs, 1),
            H16 = al_at(Fs, 4),
            Cached = case al_truthy(SrcMap) of
                true -> maps:get(Idx, SrcMap, nil);
                false -> nil
            end,
            Src = case Cached of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_read_matching_source(P, H16)
            end,
            case (Src =:= nil orelse Src =:= []) of
                true -> {values, nil, nil, ("Source changed during XAO build: " ++ P)};
                false ->
                    xal_package_unit_srcs_loop_with(
                        al_cdr(Fstats),
                        SrcMap,
                        al_cons(H16, ShasRev),
                        al_cons(Src, SrcsRev)
                    )
            end
    end.

%% Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
% !caps: (!fs-ro !try)
% -spec xal_package_unit_srcs_loop(xal_veclist(), xal_strlist(), xal_strlist()) -> any().
xal_package_unit_srcs_loop(Fstats, ShasRev, SrcsRev) ->
    xal_package_unit_srcs_loop_with(Fstats, nil, ShasRev, SrcsRev).

%% Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
xal_prelude_macro_names_loop(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso is_atom(al_car(It))) of
                true ->
                    Tag = string:lowercase(al_str(al_car(It))),
                    case ((Tag =:= "xao-pre-item") andalso
                        al_pairp(al_cdr(It)) andalso
                        al_pairp(al_cdr(al_cdr(It))) andalso
                        al_null(al_cdr(al_cdr(al_cdr(It))))) of
                        true -> Form = al_nth(2, It),
                        case ((is_list(Form) andalso Form =/= []) andalso
                            is_atom(al_car(Form)) andalso
                            (string:lowercase(al_str(al_car(Form))) =:= "defmacro") andalso
                            al_pairp(al_cdr(Form)) andalso
                            is_atom(al_nth(1, Form))) of
                            true ->
                                xal_prelude_macro_names_loop(
                                    al_cdr(Items),
                                    al_put(Acc, string:lowercase(al_str(al_nth(1, Form))), true)
                                );
                            false -> xal_prelude_macro_names_loop(al_cdr(Items), Acc)
                        end;
                        false -> case ((Tag =:= "xao-pre-alias") orelse
                            ((Tag =:= "xao-pre-types") andalso al_pairp(al_cdr(It)) andalso al_null(al_cdr(al_cdr(It)))) orelse
                            ((Tag =:= "xao-pre-mods") andalso al_pairp(al_cdr(It)) andalso al_null(al_cdr(al_cdr(It))))) of
                            true -> xal_prelude_macro_names_loop(al_cdr(Items), Acc);
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
% !caps: !try
xal_prelude_macro_names(PreTxt) ->
    Pr = xal_dup_parse(PreTxt),
    case al_truthy(al_car(Pr)) of
        true -> xal_prelude_macro_names_loop(al_cdr(Pr), #{});
        false -> nil
    end.

%% Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
xal_unit_needs_mexp_loop(S, I, N, Pmset) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_unit_needs_mexp_loop(S, bytes_skip_ws(S, al_wrap((I + 1))), N, Pmset);
                false -> case (C < 32) of
                    true -> true;
                    false -> case (C =:= 59) of
                        true -> xal_unit_needs_mexp_loop(S, xal_mac_skip_cmt(S, al_wrap((I + 1)), N), N, Pmset);
                        false -> case (C =:= 34) of
                            true -> xal_unit_needs_mexp_loop(S, xal_mac_skip_str(S, al_wrap((I + 1)), N), N, Pmset);
                            false -> case ((C =:= 124) orelse (C =:= 92)) of
                                true -> true;
                                false -> case al_truthy(xal_prescan_delim_p(C)) of
                                    true -> xal_unit_needs_mexp_loop(S, al_wrap((I + 1)), N, Pmset);
                                    false -> E = xal_prescan_atom_end(S, I, N),
                                    case ((E < N) andalso
                                        ((al_at(S, E) =:= 124) orelse
                                            (al_at(S, E) =:= 92) orelse
                                            ((al_at(S, E) < 32) andalso
                                                (not ((al_at(S, E) =:= 9) orelse (al_at(S, E) =:= 10) orelse (al_at(S, E) =:= 13)))))) of
                                        true -> true;
                                        false ->
                                            Tok = string:lowercase(al_sub(S, I, E)),
                                            Tl = al_len(Tok),
                                            case ((Tok =:= "defmacro") orelse (Tok =:= "module") orelse (Tok =:= "import")) of
                                                true -> true;
                                                false -> case ((Tl >= 6) andalso al_truthy(string_eq_at(Tok, 0, "__xam_"))) of
                                                    true -> true;
                                                    false -> case maps:is_key(Tok, Pmset) of
                                                        true -> true;
                                                        false -> xal_unit_needs_mexp_loop(S, E, N, Pmset)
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

%% Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
xal_unit_needs_mexp_p(Src, Pmset) ->
    case ((Pmset =:= nil orelse Pmset =:= []) orelse (Src =:= nil orelse Src =:= [])) of
        true -> true;
        false ->
            N = al_len(Src),
            xal_unit_needs_mexp_loop(Src, xal_skip_shebang(Src, N), N, Pmset)
    end.

%% Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit using narrow keys.
% -spec xal_xme_path_narrow(string(), string(), integer(), string(), string(), string(), string()) -> string().
xal_xme_path_narrow(CacheDir, CompKey, Idx, SrcSha, TypesSha, MacSha, ModsSha) ->
    xal_path_join(
        CacheDir,
        ("xme_" ++ xal_sha256_multi_hex([CompKey, "xme6", al_str(Idx), SrcSha, TypesSha, MacSha, ModsSha]) ++ ".xme")
    ).

%% Index `(mname exps typs nullaries macs)` entries of `(xao-pre-mods (...))` into `lowercase-mname -> formatted-entry`.
xal_index_pre_mod_entries(Ents, Acc) ->
    case (not (is_list(Ents) andalso Ents =/= [])) of
        true -> Acc;
        false ->
            E = al_car(Ents),
            xal_index_pre_mod_entries(
                al_cdr(Ents),
                case ((is_list(E) andalso E =/= []) andalso is_list(al_car(E))) of
                    true -> al_put(Acc, string:lowercase(al_car(E)), format_sexp(E));
                    false -> Acc
                end
            )
    end.

%% Partition parsed macro prelude forms into `(types-sha mod-map all-mods-sha mac-items-sha)` for narrow `.xme` keys.
xal_split_prelude_parts(Items, TypesSha, ModMap, AllModsSha, MacAcc) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> al_vec([TypesSha, ModMap, AllModsSha, xal_sha256_multi_hex(lists:reverse(MacAcc))]);
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso is_atom(al_car(It))) of
                true ->
                    Tag = string:lowercase(al_str(al_car(It))),
                    case ((Tag =:= "xao-pre-types") andalso al_pairp(al_cdr(It)) andalso al_null(al_cdr(al_cdr(It)))) of
                        true -> xal_split_prelude_parts(al_cdr(Items), xal_sha256_hex(format_sexp(It)), ModMap, AllModsSha, MacAcc);
                        false -> case ((Tag =:= "xao-pre-mods") andalso al_pairp(al_cdr(It)) andalso al_null(al_cdr(al_cdr(It)))) of
                            true -> xal_split_prelude_parts(
                                al_cdr(Items),
                                TypesSha,
                                xal_index_pre_mod_entries(al_car(al_cdr(It)), ModMap),
                                xal_sha256_hex(format_sexp(It)),
                                MacAcc
                            );
                            false -> xal_split_prelude_parts(
                                al_cdr(Items),
                                TypesSha,
                                ModMap,
                                AllModsSha,
                                al_cons(format_sexp(It), MacAcc)
                            )
                        end
                    end;
                false ->
                    xal_split_prelude_parts(
                        al_cdr(Items),
                        TypesSha,
                        ModMap,
                        AllModsSha,
                        al_cons(format_sexp(It), MacAcc)
                    )
            end
    end.

%% Parse `pre-txt` into its narrow-key prelude components; falls back cleanly to hashing full `pre-txt` if unparsable.
% !caps: !try
% -spec xal_split_prelude(string(), string()) -> list().
xal_split_prelude(PreTxt, PreSha) ->
    Pr = xal_dup_parse(PreTxt),
    case al_truthy(al_car(Pr)) of
        true -> xal_split_prelude_parts(al_cdr(Pr), "", #{}, "", nil);
        false -> al_vec([PreSha, #{}, PreSha, PreSha])
    end.

%% Scan a unit's source for `(module ...)`, `(import M ...)`, and `M/...` references to modules in `mod-map`.
%% Returns `(values has-mod-imp ref-set conservative-p)`.
% -spec xal_unit_mod_refs_loop(string(), integer(), integer(), #{string() => string()}, boolean(), boolean(), boolean(), xal_strset()) -> any().
xal_unit_mod_refs_loop(S, I, N, ModMap, AfterLp, WantImp, HasMi, Refs) ->
    case (I >= N) of
        true -> {values, HasMi, Refs, nil};
        false ->
            C = al_at(S, I),
            case ((C =:= 32) orelse (C =:= 10) orelse (C =:= 9) orelse (C =:= 13)) of
                true -> xal_unit_mod_refs_loop(
                    S,
                    bytes_skip_ws(S, al_wrap((I + 1))),
                    N,
                    ModMap,
                    AfterLp,
                    WantImp,
                    HasMi,
                    Refs
                );
                false -> case (C < 32) of
                    true -> {values, true, Refs, true};
                    false -> case (C =:= 59) of
                        true -> xal_unit_mod_refs_loop(
                            S,
                            xal_mac_skip_cmt(S, al_wrap((I + 1)), N),
                            N,
                            ModMap,
                            AfterLp,
                            WantImp,
                            HasMi,
                            Refs
                        );
                        false -> case (C =:= 34) of
                            true -> xal_unit_mod_refs_loop(
                                S,
                                xal_mac_skip_str(S, al_wrap((I + 1)), N),
                                N,
                                ModMap,
                                nil,
                                nil,
                                HasMi,
                                Refs
                            );
                            false -> case ((C =:= 124) orelse (C =:= 92)) of
                                true -> {values, true, Refs, true};
                                false -> case (C =:= 40) of
                                    true -> xal_unit_mod_refs_loop(S, al_wrap((I + 1)), N, ModMap, true, nil, HasMi, Refs);
                                    false -> case al_truthy(xal_prescan_delim_p(C)) of
                                        true -> xal_unit_mod_refs_loop(S, al_wrap((I + 1)), N, ModMap, nil, nil, HasMi, Refs);
                                        false -> E = xal_prescan_atom_end(S, I, N),
                                        case ((E < N) andalso
                                            ((al_at(S, E) =:= 124) orelse
                                                (al_at(S, E) =:= 92) orelse
                                                ((al_at(S, E) < 32) andalso
                                                    (not ((al_at(S, E) =:= 9) orelse (al_at(S, E) =:= 10) orelse (al_at(S, E) =:= 13)))))) of
                                            true -> {values, true, Refs, true};
                                            false ->
                                                Tok = string:lowercase(al_sub(S, I, E)),
                                                Sl = string_find(Tok, "/", 0),
                                                Pfx = case (Sl > 0) of
                                                    true -> al_sub(Tok, 0, Sl);
                                                    false -> ""
                                                end,
                                                Refs1 = case al_truthy(WantImp) of
                                                    true -> al_put(Refs, Tok, true);
                                                    false -> Refs
                                                end,
                                                Refs2 = case ((Sl > 0) andalso maps:is_key(Pfx, ModMap)) of
                                                    true -> al_put(Refs1, Pfx, true);
                                                    false -> Refs1
                                                end,
                                                IsImp = case al_truthy(AfterLp) of true -> (Tok =:= "import"); false -> nil end,
                                                IsMod = case al_truthy(AfterLp) of true -> (Tok =:= "module"); false -> nil end,
                                                xal_unit_mod_refs_loop(
                                                    S,
                                                    E,
                                                    N,
                                                    ModMap,
                                                    nil,
                                                    IsImp,
                                                    case HasMi of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            case IsImp of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> IsMod end
                                                    end,
                                                    Refs2
                                                )
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Compute narrow `(values unit-types-sha unit-mods-sha)` for one unit against `pre-parts`.
% -spec xal_unit_narrow_pre_shas(string(), list()) -> any().
xal_unit_narrow_pre_shas(Src, PreParts) ->
    TypesSha = al_at(PreParts, 0),
    ModMap = al_at(PreParts, 1),
    AllModsSha = al_at(PreParts, 2),
    N = al_len(Src),
    {values, HasMi, Refs, ConsP} = xal_unit_mod_refs_loop(Src, xal_skip_shebang(Src, N), N, ModMap, nil, nil, nil, #{}),
    case (not al_truthy(HasMi)) of
        true -> {values, "", ""};
        false -> case al_truthy(ConsP) of
            true -> {values, TypesSha, AllModsSha};
            false -> Ks = xal_sort_str_list(maps:keys(Refs)),
            Ms = xal_ref_mod_entries_loop(Ks, ModMap, nil),
            {values, TypesSha, case (Ms =:= nil orelse Ms =:= []) of
    true -> "";
    false -> xal_sha256_multi_hex(Ms)
end}
        end
    end.

%% Collect deterministic `"mname:entry"` strings for sorted referenced module names `ks`.
% -spec xal_ref_mod_entries_loop(xal_strlist(), #{string() => string()}, xal_strlist()) -> xal_strlist().
xal_ref_mod_entries_loop(Ks, ModMap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xal_ref_mod_entries_loop(
                al_cdr(Ks),
                ModMap,
                al_cons((K ++ ":" ++ al_map_get_or(ModMap, K, "")), Acc)
            )
    end.

%% Probe HMAC-authenticated .xme expanded units (keyed narrowly on imported module sigs + macro items, skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
% !caps: (!fs-ro !try)
% -spec xal_xme_collect_loop(xal_veclist(), xal_strlist(), xal_strlist(), any(), string(), string(), list(), string(), string(), string(), string(), xal_strset(), xal_veclist(), list()) -> any().
xal_xme_collect_loop(Fstats, SrcShas, Srcs, Pmset, PrePath, PreSha, PreParts, CompKey, CacheDir, CompilerBin, Secret, Queued, JobsRev, EntriesRev) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, lists:reverse(JobsRev), lists:reverse(EntriesRev)};
        false ->
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            P = al_at(Fs, 1),
            Sz = al_at(Fs, 2),
            H16 = al_at(Fs, 4),
            SrcSha = al_car(SrcShas),
            Src = al_car(Srcs),
            case (not al_truthy(xal_unit_needs_mexp_p(Src, Pmset))) of
                true ->
                    xal_xme_collect_loop(
                        al_cdr(Fstats),
                        al_cdr(SrcShas),
                        al_cdr(Srcs),
                        Pmset,
                        PrePath,
                        PreSha,
                        PreParts,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Queued,
                        JobsRev,
                        al_cons(al_cons(nil, Fs), EntriesRev)
                    );
                false ->
                    {values, UTypesSha, UModsSha} = xal_unit_narrow_pre_shas(Src, PreParts),
                    Xp = xal_xme_path_narrow(CacheDir, CompKey, Idx, SrcSha, UTypesSha, al_at(PreParts, 3), UModsSha),
                    Need = ((not maps:is_key(Xp, Queued)) andalso (not al_truthy(xal_authentic_p(Secret, Xp)))),
                    Queued2 = case al_truthy(Need) of
                        true -> al_put(Queued, Xp, true);
                        false -> Queued
                    end,
                    Jobs2 = case al_truthy(Need) of
                        true ->
                            al_cons(al_vec([
    mexp,
    CompilerBin,
    P,
    PrePath,
    al_vec([CacheDir, Idx, H16, SrcSha, PreSha, CompKey]),
    Xp,
    Sz,
    Secret
]), JobsRev);
                        false -> JobsRev
                    end,
                    xal_xme_collect_loop(
                        al_cdr(Fstats),
                        al_cdr(SrcShas),
                        al_cdr(Srcs),
                        Pmset,
                        PrePath,
                        PreSha,
                        PreParts,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Queued2,
                        Jobs2,
                        al_cons(al_cons(true, Xp), EntriesRev)
                    )
            end
    end.

%% Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
%% import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
% !caps: (!fs-ro !try)
% -spec xal_xme_load_fstats(list(), string(), integer(), xal_strlist(), xal_veclist(), #{string() => integer()}, #{string() => integer()}) -> any().
xal_xme_load_fstats(Entries, Secret, Idx, PathsRev, FstatsRev, Mowners, Iowners) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> {values, lists:reverse(PathsRev), lists:reverse(FstatsRev), Mowners, Iowners, nil};
        false ->
            Ent = al_car(Entries),
            case al_null(al_car(Ent)) of
                true ->
                    Fs = al_cdr(Ent),
                    xal_xme_load_fstats(
                        al_cdr(Entries),
                        Secret,
                        al_wrap((Idx + 1)),
                        al_cons(al_at(Fs, 1), PathsRev),
                        al_cons(Fs, FstatsRev),
                        Mowners,
                        Iowners
                    );
                false ->
                    Xp = al_cdr(Ent),
                    Txt = xal_read_authentic(Secret, Xp),
                    case (Txt =:= nil orelse Txt =:= []) of
                        true -> {values, nil, nil, #{}, #{}, ("Cannot read cached macro expansion: " ++ Xp)};
                        false ->
                            Meta = xal_parse_xme_meta(Txt),
                            case (Meta =:= nil orelse Meta =:= []) of
                                true -> {values, nil, nil, #{}, #{}, ("Malformed cached macro expansion metadata: " ++ Xp)};
                                false ->
                                    xal_xme_load_fstats(
                                        al_cdr(Entries),
                                        Secret,
                                        al_wrap((Idx + 1)),
                                        al_cons(Xp, PathsRev),
                                        al_cons(al_vec([Idx, Xp, al_len(Txt), 0, xal_hash16(Txt)]), FstatsRev),
                                        xal_put_owner(al_car(Meta), Idx, Mowners),
                                        xal_put_owner(al_cdr(Meta), Idx, Iowners)
                                    )
                            end
                    end
            end
    end.

%% Compute the per-unit prelude slice cache path (`xpu_<sha256>.xpu`), mixing unit index only when `defmacro` may appear.
% -spec xal_upre_path(string(), string(), integer(), string(), boolean()) -> string().
xal_upre_path(CacheDir, CompKey, Idx, SrcSha, MayMac) ->
    Parts = case al_truthy(MayMac) of
        true -> [CompKey, "xpu4", al_str(Idx), SrcSha];
        false -> [CompKey, "xpu4", SrcSha]
    end,
    xal_path_join(CacheDir, ("xpu_" ++ xal_sha256_multi_hex(Parts) ++ ".xpu")).

%% Validate and parse one cached `(xao-unit-pre types mods has-exp self-items need-full pub-defs ext-refs)` record.
% !caps: !try
% -spec xal_parse_upre(string()) -> any().
xal_parse_upre(Txt) ->
    R = al_try_parse_lisp(Txt),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_null(al_cdr(al_at(R, 1)))) of
        true ->
            F = al_car(al_at(R, 1)),
            case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xal_xif_proper_list_p(F)) andalso
                (xal_list_len(F) =:= 8) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "xao-unit-pre")) of
                true -> F;
                false -> nil
            end;
        false -> nil
    end.

%% Clean up temporary files created by a failed or aborted `'upre` job.
% !caps: !fs
% -spec xal_cleanup_upre_tmps(list(), string()) -> any().
xal_cleanup_upre_tmps(Job, Ts) ->
    Meta = al_at(Job, 4),
    Cdir = al_at(Meta, 0),
    Idx = al_at(Meta, 1),
    Suffix = ("p" ++ al_str(Idx) ++ "_" ++ Ts ++ ".aln"),
    sys_unlink(xal_path_join(Cdir, (".tmp_upresrc_" ++ Suffix))),
    sys_unlink(xal_path_join(Cdir, (".tmp_upreout_" ++ Suffix))),
    xal_cleanup_atomic_tmps(al_at(Job, 5), ("upre" ++ al_str(Idx)), Ts).

%% Execute a `'upre` job: verify source, run `xa-xao-unit-prelude-slice`, validate, and HMAC-cache `.xpu`.
% !caps: (!io !fs !exec)
% -spec xal_exec_upre_job_nt(list(), string()) -> any().
xal_exec_upre_job_nt(Job, Ts) ->
    Comp = al_at(Job, 1),
    SrcPath = al_at(Job, 2),
    Meta = al_at(Job, 4),
    Out = al_at(Job, 5),
    Secret = al_at(Job, 7),
    Cdir = al_at(Meta, 0),
    Idx = al_at(Meta, 1),
    SrcH16 = al_at(Meta, 2),
    SrcSha = al_at(Meta, 3),
    Source = xal_read_matching_source_notry(SrcPath, SrcH16),
    Suffix = ("p" ++ al_str(Idx) ++ "_" ++ Ts ++ ".aln"),
    SrcTmp = xal_path_join(Cdir, (".tmp_upresrc_" ++ Suffix)),
    OutTmp = xal_path_join(Cdir, (".tmp_upreout_" ++ Suffix)),
    case ((Source =:= nil orelse Source =:= []) orelse (not (xal_sha256_hex(Source) =:= SrcSha))) of
        true -> ("Source changed during XAO build: " ++ SrcPath);
        false ->
            bytes_write_file(Source, SrcTmp, 420),
            Res = sys_exec(
                [
                    Comp,
                    "--call",
                    "xa-xao-unit-prelude-slice",
                    "--aln-file-arg",
                    SrcTmp,
                    "--arg",
                    al_str(Idx),
                    "--format-program",
                    "--out",
                    OutTmp
                ],
                ""
            ),
            Rc = al_car(Res),
            sys_unlink(SrcTmp),
            case (not (Rc =:= 0)) of
                true ->
                    sys_unlink(OutTmp),
                    case al_truthy(xal_xao6_missing_err_p(al_car(al_cdr(Res)), al_nth(2, Res))) of
                        true -> "__xal_upre_unsupported__";
                        false ->
                            bytes_concat(
                                [
                                    "Compiler failed for ",
                                    SrcPath,
                                    " (prelude slice, rc=",
                                    al_str(Rc),
                                    "):\nstdout: ",
                                    xal_tail_str(al_car(al_cdr(Res)), 800),
                                    "\nstderr: ",
                                    xal_tail_str(al_nth(2, Res), 800)
                                ]
                            )
                    end;
                false ->
                    St = sys_stat(OutTmp),
                    case ((St =:= nil orelse St =:= []) orelse (al_car(St) =< 0)) of
                        true ->
                            sys_unlink(OutTmp),
                            ("Compiler produced empty prelude slice for " ++ SrcPath);
                        false ->
                            Txt = read_file(OutTmp),
                            sys_unlink(OutTmp),
                            case al_null(xal_parse_upre(Txt)) of
                                true -> ("Compiler produced malformed prelude slice for " ++ SrcPath);
                                false -> case al_truthy(xal_atomic_write_auth_ts(Secret, Txt, Out, 420, ("upre" ++ al_str(Idx)), Ts)) of
                                    true -> nil;
                                    false -> ("Failed writing prelude slice for " ++ SrcPath)
                                end
                            end
                    end
            end
    end.

%% Probe cached per-unit `.xpu` slices and queue parallel `'upre` jobs for misses.
% !caps: (!fs-ro !try)
% -spec xal_upre_collect_loop(xal_veclist(), xal_strlist(), xal_strlist(), string(), string(), string(), string(), xal_strset(), xal_veclist(), list()) -> any().
xal_upre_collect_loop(Fstats, SrcShas, Srcs, CompKey, CacheDir, CompilerBin, Secret, Queued, JobsRev, EntriesRev) ->
    case (Fstats =:= nil orelse Fstats =:= []) of
        true -> {values, lists:reverse(JobsRev), lists:reverse(EntriesRev)};
        false ->
            Fs = al_car(Fstats),
            Idx = al_at(Fs, 0),
            P = al_at(Fs, 1),
            Sz = al_at(Fs, 2),
            H16 = al_at(Fs, 4),
            SrcSha = al_car(SrcShas),
            Src = al_car(Srcs),
            Xp = xal_upre_path(CacheDir, CompKey, Idx, SrcSha, xal_may_have_defmacro_p(Src)),
            Hit = xal_read_authentic(Secret, Xp),
            case al_truthy(Hit) of
                true ->
                    xal_upre_collect_loop(
                        al_cdr(Fstats),
                        al_cdr(SrcShas),
                        al_cdr(Srcs),
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Queued,
                        JobsRev,
                        al_cons(al_cons(hit, Hit), EntriesRev)
                    );
                false ->
                    Need = (not maps:is_key(Xp, Queued)),
                    Queued2 = case al_truthy(Need) of
                        true -> al_put(Queued, Xp, true);
                        false -> Queued
                    end,
                    Jobs2 = case al_truthy(Need) of
                        true -> al_cons(al_vec([upre, CompilerBin, P, nil, al_vec([CacheDir, Idx, H16, SrcSha]), Xp, Sz, Secret]), JobsRev);
                        false -> JobsRev
                    end,
                    xal_upre_collect_loop(
                        al_cdr(Fstats),
                        al_cdr(SrcShas),
                        al_cdr(Srcs),
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Queued2,
                        Jobs2,
                        al_cons(al_cons(miss, Xp), EntriesRev)
                    )
            end
    end.

%% Merge `(name arity)` type pairs into `tmap` (last definition wins, matching `xa-xao-prescan-types`).
xal_upre_merge_types(Ts, Tmap) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> Tmap;
        false ->
            E = al_car(Ts),
            Nm = case ((is_list(E) andalso E =/= []) andalso is_list(al_car(E))) of
                true -> string:lowercase(al_car(E));
                false -> ""
            end,
            xal_upre_merge_types(
                al_cdr(Ts),
                case (al_len(Nm) =:= 0) of
                    true -> Tmap;
                    false -> al_put(Tmap, Nm, E)
                end
            )
    end.

%% Convert a merged type-entry map into a deterministically sorted list of `(name arity)` pairs.
% -spec xal_upre_types_list(xal_strlist(), any(), any()) -> any().
xal_upre_types_list(Ks, Tmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_upre_types_list(al_cdr(Ks), Tmap, al_cons(maps:get(al_car(Ks), Tmap, nil), Acc))
    end.

%% Insert a list of lowercase symbol names into a set map.
xal_upre_put_strs(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            xal_upre_put_strs(
                al_cdr(Xs),
                case is_list(al_car(Xs)) of
                    true -> al_put(Acc, string:lowercase(al_car(Xs)), true);
                    false -> Acc
                end
            )
    end.

%% Insert qualified `mname/exp` names for each module's export list into `pub-set`.
xal_upre_put_mod_pubs(Ms, PubSet) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> PubSet;
        false ->
            E = al_car(Ms),
            Mnm = case ((is_list(E) andalso E =/= []) andalso is_list(al_car(E))) of
                true -> string:lowercase(al_car(E));
                false -> ""
            end,
            Exps = case ((is_list(E) andalso E =/= []) andalso al_pairp(al_cdr(E))) of
                true -> al_car(al_cdr(E));
                false -> nil
            end,
            xal_upre_put_mod_pubs(
                al_cdr(Ms),
                case (al_len(Mnm) =:= 0) of
                    true -> PubSet;
                    false -> xal_upre_put_mod_exps(Mnm, Exps, PubSet)
                end
            )
    end.

%% Insert `mnm/exp` and `@t:mnm/exp` entries for one module's export list into `pub-set`.
% -spec xal_upre_put_mod_exps(string(), any(), any()) -> any().
xal_upre_put_mod_exps(Mnm, Exps, PubSet) ->
    case (not (is_list(Exps) andalso Exps =/= [])) of
        true -> PubSet;
        false ->
            xal_upre_put_mod_exps(
                Mnm,
                al_cdr(Exps),
                case is_list(al_car(Exps)) of
                    true ->
                        Q = (Mnm ++ "/" ++ string:lowercase(al_car(Exps))),
                        al_put(al_put(PubSet, Q, true), ("@t:" ++ Q), true);
                    false -> PubSet
                end
            )
    end.

%% Return true if any external macro reference in `refs` matches a public definition in `pub-set`.
% -spec xal_upre_refs_hit_pub_p(xal_strlist(), any()) -> boolean().
xal_upre_refs_hit_pub_p(Refs, PubSet) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Refs), PubSet) of
            true -> true;
            false -> xal_upre_refs_hit_pub_p(al_cdr(Refs), PubSet)
        end
    end.

%% Merge `(mname exps typs nullaries macs)` entries from one unit slice, rejecting duplicate module names.
xal_upre_merge_mods(Ms, Seen, AccRev) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> {values, Seen, AccRev, nil};
        false ->
            E = al_car(Ms),
            Nm = case ((is_list(E) andalso E =/= []) andalso is_list(al_car(E))) of
                true -> string:lowercase(al_car(E));
                false -> ""
            end,
            case (al_len(Nm) =:= 0) of
                true -> xal_upre_merge_mods(al_cdr(Ms), Seen, AccRev);
                false -> case maps:is_key(Nm, Seen) of
                    true -> {values, Seen, AccRev, ("Module error: duplicate module " ++ Nm)};
                    false -> xal_upre_merge_mods(al_cdr(Ms), al_put(Seen, Nm, true), al_cons(E, AccRev))
                end
            end
    end.

%% Merge self-contained `xao-pre-item`/`xao-pre-alias` items, flagging duplicate exported macro names as `dup-p`.
xal_upre_merge_items(Items, Mseen, AccRev, DupP) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> {values, Mseen, AccRev, DupP};
        false ->
            It = al_car(Items),
            IsMac = case (is_list(It) andalso It =/= []) of
                true ->
                    case is_atom(al_car(It)) of
                        true ->
                            case (string:lowercase(al_str(al_car(It))) =:= "xao-pre-item") of
                                true ->
                                    case al_pairp(al_cdr(It)) of
                                        true ->
                                            case al_pairp(al_cdr(al_cdr(It))) of
                                                true ->
                                                    begin
                                                        Fm = al_nth(2, It),
                                                        ((is_list(Fm) andalso Fm =/= []) andalso
                                                            is_atom(al_car(Fm)) andalso
                                                            (string:lowercase(al_str(al_car(Fm))) =:= "defmacro") andalso
                                                            al_pairp(al_cdr(Fm)) andalso
                                                            is_atom(al_nth(1, Fm)))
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
            Mnm = case al_truthy(IsMac) of
                true -> string:lowercase(al_str(al_nth(1, al_nth(2, It))));
                false -> ""
            end,
            case (al_truthy(IsMac) andalso maps:is_key(Mnm, Mseen)) of
                true -> xal_upre_merge_items(al_cdr(Items), Mseen, al_cons(It, AccRev), true);
                false ->
                    xal_upre_merge_items(
                        al_cdr(Items),
                        case al_truthy(IsMac) of
                            true -> al_put(Mseen, Mnm, true);
                            false -> Mseen
                        end,
                        al_cons(It, AccRev),
                        DupP
                    )
            end
    end.

%% Format a list of S-expressions separated by newlines.
% -spec xal_format_sexp_lines(any(), any()) -> string().
xal_format_sexp_lines(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xal_format_sexp_lines(al_cdr(Xs), ["\n" | al_cons(format_sexp(al_car(Xs)), Acc)])
    end.

%% Load and merge all cached `.xpu` slices; returns `(values status pre-txt err)` where status is `'priv-only`, `'empty`, `'ok`, or `'full`.
%% Falls back to `'full` whenever any unit's exported macro references a symbol publicly defined by any manifest unit.
% !caps: (!fs-ro !try)
xal_upre_load_merge(Entries, Secret, Tmap, Mseen, ModsRev, Macseen, ItemsRev, PubSet, ExtSet, HasExp, NeedFull) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true ->
            TypesList = case (al_len(Tmap) =:= 0) of
                true -> nil;
                false -> xal_upre_types_list(xal_sort_str_list(maps:keys(Tmap)), Tmap, nil)
            end,
            HitPub = xal_upre_refs_hit_pub_p(maps:keys(ExtSet), PubSet),
            case (al_truthy(NeedFull) orelse al_truthy(HitPub)) of
                true -> {values, full, "", nil};
                false -> case (not al_truthy(HasExp)) of
                    true -> I1 = case (ModsRev =:= nil orelse ModsRev =:= []) of
                        true -> nil;
                        false -> [['xao-pre-mods', lists:reverse(ModsRev)]]
                    end,
                    I2 = case (TypesList =:= nil orelse TypesList =:= []) of
                        true -> I1;
                        false -> al_cons(['xao-pre-types', TypesList], I1)
                    end,
                    case (I2 =:= nil orelse I2 =:= []) of
                        true -> {values, empty, "", nil};
                        false -> {values, 'priv-only', xal_format_sexp_lines(I2, nil), nil}
                    end;
                    false -> I0 = lists:reverse(ItemsRev),
                    I1_1 = case (ModsRev =:= nil orelse ModsRev =:= []) of
                        true -> I0;
                        false -> al_cons(['xao-pre-mods', lists:reverse(ModsRev)], I0)
                    end,
                    I2_1 = case (TypesList =:= nil orelse TypesList =:= []) of
                        true -> I1_1;
                        false -> al_cons(['xao-pre-types', TypesList], I1_1)
                    end,
                    {values, ok, xal_format_sexp_lines(I2_1, nil), nil}
                end
            end;
        false ->
            Ent = al_car(Entries),
            Txt = case (al_car(Ent) =:= hit) of
                true -> al_cdr(Ent);
                false -> xal_read_authentic(Secret, al_cdr(Ent))
            end,
            case (Txt =:= nil orelse Txt =:= []) of
                true ->
                    {values, full, "", ("Cannot read cached prelude slice: " ++ case (al_car(Ent) =:= hit) of
    true -> "<hit>";
    false -> al_cdr(Ent)
end)};
                false ->
                    F = xal_parse_upre(Txt),
                    case (F =:= nil orelse F =:= []) of
                        true -> {values, full, "", "Malformed cached prelude slice"};
                        false ->
                            Tmap2 = xal_upre_merge_types(al_nth(1, F), Tmap),
                            {values, Mseen2, Mods2, Merr} = xal_upre_merge_mods(al_nth(2, F), Mseen, ModsRev),
                            case al_truthy(Merr) of
                                true -> {values, full, "", Merr};
                                false ->
                                    {values, Macseen2, Items2, DupP} = xal_upre_merge_items(al_nth(4, F), Macseen, ItemsRev, nil),
                                    Pub2 = xal_upre_put_mod_pubs(al_nth(2, F), xal_upre_put_strs(al_nth(6, F), PubSet)),
                                    Ext2 = xal_upre_put_strs(al_nth(7, F), ExtSet),
                                    xal_upre_load_merge(
                                        al_cdr(Entries),
                                        Secret,
                                        Tmap2,
                                        Mseen2,
                                        Mods2,
                                        Macseen2,
                                        Items2,
                                        Pub2,
                                        Ext2,
                                        case HasExp of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                (not al_null(al_nth(3, F)))
                                        end,
                                        case NeedFull of
                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                            _ ->
                                                case (not al_null(al_nth(5, F))) of
                                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                    _ ->
                                                        DupP
                                                end
                                        end
                                    )
                            end
                    end
            end
    end.

%% When any manifest file has a defmacro, build or assemble the prelude from cached per-unit slices (falling back to
%% whole-manifest extraction only when exported macros reference manifest-defined helpers/overrides or macro generators)
%% and expand affected units in parallel (.xme).
% !caps: (!io !fs !exec !actors !try)
xal_prepare_macro_fstats_with(UserPaths, Fstats, SrcMap, CompKey, CacheDir, CompilerBin, Secret, Nw) ->
    {values, HasMac, Herr} = xal_any_has_defmacro_loop_with(Fstats, SrcMap),
    case al_truthy(Herr) of
        true -> {values, nil, nil, nil, "", #{}, #{}, Herr};
        false -> case (HasMac =:= nil orelse HasMac =:= []) of
            true -> {values, UserPaths, Fstats, SrcMap, "", #{}, #{}, nil};
            false -> {values, SrcShas, Srcs, Cerr} = xal_package_unit_srcs_loop_with(Fstats, SrcMap, nil, nil),
            case al_truthy(Cerr) of
                true -> {values, nil, nil, nil, "", #{}, #{}, Cerr};
                false ->
                    Ts = al_str(sys_time_ns()),
                    {values, Ujobs, Uentries} = xal_upre_collect_loop(Fstats, SrcShas, Srcs, CompKey, CacheDir, CompilerBin, Secret, #{}, nil, nil),
                    Uerr = xal_run_compile_jobs(Ujobs, Nw),
                    case (al_truthy(Uerr) andalso (Uerr =:= "__xal_upre_unsupported__")) of
                        true -> {values, EffP, EffF, PreTxt, XmeM, XmeI, Err} = xal_prepare_macro_fstats_full(
                            UserPaths,
                            Fstats,
                            SrcShas,
                            Srcs,
                            CompKey,
                            CacheDir,
                            CompilerBin,
                            Secret,
                            Nw,
                            Ts
                        ),
                        {values, EffP, EffF, case (al_len(PreTxt) =:= 0) of
    true -> SrcMap;
    false -> nil
end, PreTxt, XmeM, XmeI, Err};
                        false -> case al_truthy(Uerr) of
                            true -> {values, nil, nil, nil, "", #{}, #{}, Uerr};
                            false -> {values, Ust, PreTxt_1, Merr} = xal_upre_load_merge(Uentries, Secret, #{}, #{}, nil, #{}, nil, #{}, #{}, nil, nil),
                            case al_truthy(Merr) of
                                true -> {values, nil, nil, nil, "", #{}, #{}, Merr};
                                false -> case (Ust =:= empty) of
                                    true -> {values, UserPaths, Fstats, SrcMap, "", #{}, #{}, nil};
                                    false -> case ((Ust =:= ok) orelse (Ust =:= 'priv-only')) of
                                        true -> {values, EffP_1, EffF_1, Pt, XmeM_1, XmeI_1, Err_1} = xal_macro_fstats_from_prelude(
                                            PreTxt_1,
                                            UserPaths,
                                            Fstats,
                                            SrcShas,
                                            Srcs,
                                            CompKey,
                                            CacheDir,
                                            CompilerBin,
                                            Secret,
                                            Nw,
                                            Ts
                                        ),
                                        {values, EffP_1, EffF_1, nil, Pt, XmeM_1, XmeI_1, Err_1};
                                        false -> {values, EffP_2, EffF_2, Pt_1, XmeM_2, XmeI_2, Err_2} = xal_prepare_macro_fstats_full(
                                            UserPaths,
                                            Fstats,
                                            SrcShas,
                                            Srcs,
                                            CompKey,
                                            CacheDir,
                                            CompilerBin,
                                            Secret,
                                            Nw,
                                            Ts
                                        ),
                                        {values, EffP_2, EffF_2, case (al_len(Pt_1) =:= 0) of
    true -> SrcMap;
    false -> nil
end, Pt_1, XmeM_2, XmeI_2, Err_2}
                                    end
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
%% extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
%% skips re-parsing every unit in a compiler process.
% -spec xal_prelude_memo_path(string(), string(), xal_strlist()) -> string().
xal_prelude_memo_path(CacheDir, CompKey, SrcShas) ->
    xal_path_join(
        CacheDir,
        ("xmq_" ++ xal_sha256_multi_hex([CompKey | al_cons("xmpq1", SrcShas)]) ++ ".xmq")
    ).

%% Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
% -spec xal_package_all_src(xal_strlist(), xal_strlist()) -> string().
xal_package_all_src(Srcs, Acc) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xal_package_all_src(al_cdr(Srcs), ["\n" | al_cons(format_sexp(al_car(Srcs)), Acc)])
    end.

%% Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
%% (values prelude-text nil) or (values nil error).
% !caps: (!fs !exec !try)
% -spec xal_extract_macro_prelude(xal_strlist(), string(), string(), string()) -> any().
xal_extract_macro_prelude(Srcs, CompilerBin, CacheDir, Ts) ->
    AllTmp = xal_path_join(CacheDir, (".tmp_mall_" ++ Ts ++ ".aln")),
    PreTmp = xal_path_join(CacheDir, (".tmp_mpre_out_" ++ Ts ++ ".aln")),
    Wr = al_try(fun() -> bytes_write_file(xal_package_all_src(Srcs, nil), AllTmp, 420) end),
    case (not (al_at(Wr, 0) =:= ok)) of
        true ->
            sys_unlink(AllTmp),
            {values, nil, ("Failed writing macro prelude input: " ++ al_at(Wr, 1))};
        false ->
            Res = sys_exec(
                [
                    CompilerBin,
                    "--call",
                    "xa-xao-macro-prelude-srcs",
                    "--aln-file-arg",
                    AllTmp,
                    "--format-program",
                    "--out",
                    PreTmp
                ],
                ""
            ),
            Rc = al_car(Res),
            sys_unlink(AllTmp),
            case (not (Rc =:= 0)) of
                true ->
                    sys_unlink(PreTmp),
                    {values, nil, bytes_concat(
    [
        "Compiler failed extracting manifest macro prelude (rc=",
        al_str(Rc),
        "):\nstdout: ",
        xal_tail_str(al_car(al_cdr(Res)), 800),
        "\nstderr: ",
        xal_tail_str(al_nth(2, Res), 800)
    ]
)};
                false ->
                    St = sys_stat(PreTmp),
                    case ((St =:= nil orelse St =:= []) orelse (al_car(St) < 0)) of
                        true ->
                            sys_unlink(PreTmp),
                            {values, nil, "Compiler produced no macro prelude output"};
                        false ->
                            Rd = case (al_car(St) =:= 0) of
                                true -> al_vec([ok, ""]);
                                false -> al_try(fun() -> read_file(PreTmp) end)
                            end,
                            sys_unlink(PreTmp),
                            case (not (al_at(Rd, 0) =:= ok)) of
                                true -> {values, nil, ("Failed reading macro prelude output: " ++ al_at(Rd, 1))};
                                false -> case (not (al_at(al_try_parse_lisp(al_at(Rd, 1)), 0) =:= ok)) of
                                    true -> {values, nil, "Compiler produced malformed manifest macro prelude"};
                                    false -> {values, al_at(Rd, 1), nil}
                                end
                            end
                    end
            end
    end.

%% Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel, using narrow per-unit keys.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_macro_fstats_from_prelude(string(), xal_strlist(), xal_veclist(), xal_strlist(), xal_strlist(), string(), string(), string(), string(), integer(), string()) -> any().
xal_macro_fstats_from_prelude(PreTxt, UserPaths, Fstats, SrcShas, Srcs, CompKey, CacheDir, CompilerBin, Secret, Nw, Ts) ->
    case (al_len(PreTxt) =:= 0) of
        true -> {values, UserPaths, Fstats, "", #{}, #{}, nil};
        false ->
            PreSha = xal_sha256_multi_hex([CompKey, "xmac2", PreTxt]),
            PrePath = xal_path_join(CacheDir, ("xmp_" ++ PreSha ++ ".xmp")),
            ExistingPre = xal_read_authentic(Secret, PrePath),
            PreRes = case ((not (ExistingPre =:= nil orelse ExistingPre =:= [])) andalso (ExistingPre =:= PreTxt)) of
                true -> al_vec([ok, true]);
                false -> al_try(fun() -> xal_atomic_write_auth_ts(Secret, PreTxt, PrePath, 420, "xmp", Ts) end)
            end,
            case (not (al_at(PreRes, 0) =:= ok)) of
                true -> xal_cleanup_atomic_tmps(PrePath, "xmp", Ts),
                {values, nil, nil, "", #{}, #{}, ("Failed writing macro prelude cache: " ++ PrePath ++ " (" ++ al_at(PreRes, 1) ++ ")")};
                false -> case (not al_truthy(al_at(PreRes, 1))) of
                    true -> {values, nil, nil, "", #{}, #{}, ("Failed writing macro prelude cache: " ++ PrePath)};
                    false -> Pmset = xal_prelude_macro_names(PreTxt),
                    PreParts = xal_split_prelude(PreTxt, PreSha),
                    {values, Jobs, Entries} = xal_xme_collect_loop(
                        Fstats,
                        SrcShas,
                        Srcs,
                        Pmset,
                        PrePath,
                        PreSha,
                        PreParts,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        #{},
                        nil,
                        nil
                    ),
                    Jerr = xal_run_compile_jobs(Jobs, Nw),
                    case al_truthy(Jerr) of
                        true -> {values, nil, nil, "", #{}, #{}, Jerr};
                        false ->
                            {values, EffPaths, EffFstats, XmeM, XmeI, Lerr} = xal_xme_load_fstats(Entries, Secret, 0, nil, nil, #{}, #{}),
                            case al_truthy(Lerr) of
                                true -> {values, nil, nil, "", #{}, #{}, Lerr};
                                false -> {values, EffPaths, EffFstats, PreTxt, XmeM, XmeI, nil}
                            end
                    end
                end
            end
    end.

%% Fallback whole-manifest prelude extraction (used only when a unit has cross-unit macro helpers/generators).
% !caps: (!io !fs !exec !actors !try)
% -spec xal_prepare_macro_fstats_full(xal_strlist(), xal_veclist(), xal_strlist(), xal_strlist(), string(), string(), string(), string(), integer(), string()) -> any().
xal_prepare_macro_fstats_full(UserPaths, Fstats, SrcShas, Srcs, CompKey, CacheDir, CompilerBin, Secret, Nw, Ts) ->
    MemoPath = xal_prelude_memo_path(CacheDir, CompKey, SrcShas),
    Memo = xal_read_authentic(Secret, MemoPath),
    case (not (Memo =:= nil orelse Memo =:= [])) of
        true ->
            xal_macro_fstats_from_prelude(
                Memo,
                UserPaths,
                Fstats,
                SrcShas,
                Srcs,
                CompKey,
                CacheDir,
                CompilerBin,
                Secret,
                Nw,
                Ts
            );
        false ->
            {values, PreTxt, Perr} = xal_extract_macro_prelude(Srcs, CompilerBin, CacheDir, Ts),
            case al_truthy(Perr) of
                true -> {values, nil, nil, "", #{}, #{}, Perr};
                false ->
                    Mw = al_try(fun() -> xal_atomic_write_auth_ts(Secret, PreTxt, MemoPath, 420, "xmq", Ts) end),
                    case ((al_at(Mw, 0) =:= ok) andalso al_truthy(al_at(Mw, 1))) of
                        true -> nil;
                        false -> xal_cleanup_atomic_tmps(MemoPath, "xmq", Ts)
                    end,
                    xal_macro_fstats_from_prelude(
                        PreTxt,
                        UserPaths,
                        Fstats,
                        SrcShas,
                        Srcs,
                        CompKey,
                        CacheDir,
                        CompilerBin,
                        Secret,
                        Nw,
                        Ts
                    )
            end
    end.

%% When any manifest file has a defmacro, extract (or reuse per-unit slices) shared macro prelude (.xmp) and expand only
%% affected units in parallel (.xme).
% !caps: (!io !fs !exec !actors !try)
% -spec xal_prepare_macro_fstats(xal_strlist(), xal_veclist(), string(), string(), string(), string(), integer()) -> any().
xal_prepare_macro_fstats(UserPaths, Fstats, CompKey, CacheDir, CompilerBin, Secret, Nw) ->
    {values, EffP, EffF, _Sm, PreTxt, XmeM, XmeI, Err} = xal_prepare_macro_fstats_with(UserPaths, Fstats, nil, CompKey, CacheDir, CompilerBin, Secret, Nw),
    {values, EffP, EffF, PreTxt, XmeM, XmeI, Err}.

%% Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
% !caps: (!fs-ro !try)
xal_plan_user_objs(OrigPaths, Paths, Hashes, Sizes, Sums, Idx, CompilerBin, CompilerKey, CacheDir, Secret, Gmap, Umap, Cmap, ModSigMap, GlobalDeclsH16, Ictx, TgtTag, UsedIds, X2pathsRev, JobsRev, Uhits, Umisses, RawsMap) ->
    case (Paths =:= nil orelse Paths =:= []) of
        true -> al_vec([lists:reverse(X2pathsRev), lists:reverse(JobsRev), Uhits, Umisses, RawsMap]);
        false ->
            OrigPath = al_car(OrigPaths),
            SrcPath = al_car(Paths),
            SrcH16 = al_car(Hashes),
            SrcSz = al_car(Sizes),
            Sum = al_car(Sums),
            BaseId = ("o" ++ xal_hash8(OrigPath) ++ "_"),
            ObjId = case maps:is_key(BaseId, UsedIds) of
                true -> (BaseId ++ al_str(Idx) ++ "_");
                false -> BaseId
            end,
            Nused = al_put(UsedIds, ObjId, true),
            Cbin = al_at(Sum, 5),
            Pbin = al_at(Sum, 10),
            Ibin = al_at(Sum, 6),
            Xms = xal_xif_mods_for(Idx, Cbin, Pbin, Ibin, Ictx),
            Xcbin = case (al_len(al_at(Xms, 2)) =:= 0) of
                true -> Cbin;
                false -> (Cbin ++ al_at(Xms, 2))
            end,
            ExtsRaw = case (al_len(Ibin) =:= 0) of
                true -> xal_collect_externs_bin(Xcbin, 0, al_len(Xcbin), Gmap, Umap, Cmap, nil);
                false ->
                    SelfSigs = xal_collect_tbin_set(al_at(Sum, 4), 0, al_len(al_at(Sum, 4)), #{}),
                    Em0 = xal_collect_externs_map(Xcbin, 0, al_len(Xcbin), Gmap, Umap, Cmap, #{}),
                    Em1 = xal_collect_import_externs(Ibin, 0, al_len(Ibin), ModSigMap, SelfSigs, Em0),
                    xal_map_to_alist(maps:keys(Em1), Em1, nil)
            end,
            Selfrec = maps:get(Idx, al_at(Ictx, 0), nil),
            Exts = xal_sort_by_car_str(
                xal_xif_drop_self(
                    xal_tgen_add_externs(ExtsRaw, al_at(Xms, 3)),
                    xal_xif_self_names(al_at(Selfrec, 2), #{}),
                    nil
                )
            ),
            ExtBytes = (xal_format_externs(Exts) ++ xal_xif_items_with_pins(xal_xif_text_of(Xms, Xcbin, Ictx), xal_xif_pin_for(Ictx, Idx))),
            KeyParts = case (al_len(GlobalDeclsH16) =:= 0) of
                true -> [CompilerKey, "xif5", ObjId, SrcH16, ExtBytes];
                false -> [CompilerKey, "xif5", ObjId, SrcH16, ExtBytes, GlobalDeclsH16]
            end,
            Key16 = xal_hash16_multi(KeyParts),
            RawStem = xal_strip_ext(xal_path_basename(OrigPath)),
            Stem = xal_safe_stem(RawStem, ("eng" ++ al_str(Idx))),
            X2path = xal_path_join(CacheDir, (Stem ++ "_" ++ Key16 ++ ".xao2")),
            RawHit = xal_read_authentic(Secret, X2path),
            case al_truthy(RawHit) of
                true ->
                    xal_plan_user_objs(
                        al_cdr(OrigPaths),
                        al_cdr(Paths),
                        al_cdr(Hashes),
                        al_cdr(Sizes),
                        al_cdr(Sums),
                        al_wrap((Idx + 1)),
                        CompilerBin,
                        CompilerKey,
                        CacheDir,
                        Secret,
                        Gmap,
                        Umap,
                        Cmap,
                        ModSigMap,
                        GlobalDeclsH16,
                        Ictx,
                        TgtTag,
                        Nused,
                        al_cons(X2path, X2pathsRev),
                        JobsRev,
                        al_wrap((Uhits + 1)),
                        Umisses,
                        al_put(RawsMap, X2path, RawHit)
                    );
                false ->
                    TcMode = case (is_list(TgtTag) andalso TgtTag =/= []) of
                        true -> al_cdr(TgtTag);
                        false -> ""
                    end,
                    RealTgt = case (is_list(TgtTag) andalso TgtTag =/= []) of
                        true -> al_car(TgtTag);
                        false -> TgtTag
                    end,
                    Job = al_vec([
                        user,
                        CompilerBin,
                        SrcPath,
                        ObjId,
                        al_vec([Stem, ExtBytes, CacheDir, Idx, SrcH16, OrigPath, RealTgt, TcMode]),
                        X2path,
                        SrcSz,
                        Secret
                    ]),
                    xal_plan_user_objs(
                        al_cdr(OrigPaths),
                        al_cdr(Paths),
                        al_cdr(Hashes),
                        al_cdr(Sizes),
                        al_cdr(Sums),
                        al_wrap((Idx + 1)),
                        CompilerBin,
                        CompilerKey,
                        CacheDir,
                        Secret,
                        Gmap,
                        Umap,
                        Cmap,
                        ModSigMap,
                        GlobalDeclsH16,
                        Ictx,
                        TgtTag,
                        Nused,
                        al_cons(X2path, X2pathsRev),
                        al_cons(Job, JobsRev),
                        Uhits,
                        al_wrap((Umisses + 1)),
                        RawsMap
                    )
            end
    end.

%% Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
% !caps: (!fs-ro !try)
xal_plan_all_objs(OrigPaths, Paths, Hashes, Sizes, Sums, Cfg, RawsMap) ->
    Gmap = al_at(Cfg, 3),
    Umap = al_at(Cfg, 4),
    Cmap = al_at(Cfg, 5),
    TgtTag = al_vec_get_or(Cfg, 8, nil),
    ModSigMap = xal_build_mod_sig_map(Sums, Gmap, Umap, Cmap),
    Gdecls = xal_collect_global_decls_h16(Sums, nil, nil),
    R = xal_plan_user_objs(
        OrigPaths,
        Paths,
        Hashes,
        Sizes,
        Sums,
        0,
        al_at(Cfg, 0),
        al_at(Cfg, 1),
        al_at(Cfg, 2),
        al_at(Cfg, 6),
        Gmap,
        Umap,
        Cmap,
        ModSigMap,
        Gdecls,
        al_at(Cfg, 7),
        TgtTag,
        #{},
        nil,
        nil,
        0,
        0,
        RawsMap
    ),
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3), al_at(R, 4)}.

%% Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
% -spec xal_ns_to_ms10(integer()) -> integer().
xal_ns_to_ms10(Ns) ->
    al_wrap(al_div(al_wrap((Ns + 50000)), 100000)).

%% Format tenths of a millisecond as '<whole>.<frac>'.
% -spec xal_fmt_ms10(integer()) -> string().
xal_fmt_ms10(Ms10) ->
    (al_str(al_wrap(al_div(Ms10, 10))) ++ "." ++ al_str(al_mod(Ms10, 10))).

%% Clean up an unused preflight staging directory when a build aborts before ELF publication.
% !caps: !exec
xal_cleanup_stage_info(StageInfo) ->
    case (al_truthy(StageInfo) andalso (al_at(StageInfo, 0) =:= stage)) of
        true -> xal_rm_empty_stage(al_at(StageInfo, 1));
        false -> nil
    end.

%% Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`.
% local
% !caps: !exec
xal_fail_staged(StageInfo, Err) ->
    xal_cleanup_stage_info(StageInfo),
    {values, nil, Err}.

%% Shared load+link tail for both plan-hit fast path and full incremental build path
% !caps: (!io !fs !exec !actors !try)
xal_finish_build_staged(AllX2s, VerifiedRaws, RawsMap, Meta, TTot0, ScanNs, CompNs, StageInfo) ->
    OutElf = al_at(Meta, 0),
    ManifestPath = al_at(Meta, 1),
    CompilerBin = al_at(Meta, 2),
    CacheDir = al_at(Meta, 3),
    NUser = al_at(Meta, 4),
    IncludeStdlib = al_at(Meta, 5),
    Hits = al_at(Meta, 6),
    MissesTot = al_at(Meta, 7),
    Uhits = al_at(Meta, 8),
    Umisses = al_at(Meta, 9),
    RtHit = al_at(Meta, 10),
    StdHit = al_at(Meta, 11),
    Nw = al_at(Meta, 12),
    BssSize = al_at(Meta, 13),
    TLoad0 = sys_time_ns(),
    EffStage = case (al_truthy(StageInfo) andalso (al_at(StageInfo, 0) =:= priv)) of
        true -> al_vec([priv, al_at(StageInfo, 1), al_str(sys_time_ns())]);
        false -> StageInfo
    end,
    {values, Loaded, Lerr} = xal_load_xao2_seq_map(al_at(Meta, 14), AllX2s, VerifiedRaws, RawsMap, nil),
    case al_truthy(Lerr) of
        true -> xal_fail_staged(StageInfo, Lerr);
        false ->
            RtObj = al_put(al_car(Loaded), 2, true),
            AllObjs = al_cons(RtObj, al_cdr(Loaded)),
            LoadNs = al_wrap((sys_time_ns() - TLoad0)),
            TLink0 = sys_time_ns(),
            {values, Lstats, Lkerr} = xal_link_xao_objects_staged(AllObjs, OutElf, BssSize, Nw, EffStage),
            case al_truthy(Lkerr) of
                true -> xal_fail_staged(StageInfo, Lkerr);
                false ->
                    LinkNs = al_wrap((sys_time_ns() - TLink0)),
                    TotNs = al_wrap((sys_time_ns() - TTot0)),
                    {values, al_vec([
    OutElf,
    ManifestPath,
    CompilerBin,
    CacheDir,
    xal_list_len(AllObjs),
    NUser,
    IncludeStdlib,
    Hits,
    MissesTot,
    Uhits,
    Umisses,
    RtHit,
    StdHit,
    xal_ns_to_ms10(ScanNs),
    xal_ns_to_ms10(CompNs),
    xal_ns_to_ms10(LoadNs),
    xal_ns_to_ms10(LinkNs),
    xal_ns_to_ms10(TotNs),
    al_at(Lstats, 1),
    al_at(Lstats, 2),
    al_at(Lstats, 3),
    al_at(Lstats, 5),
    al_at(Lstats, 6),
    al_at(Lstats, 7),
    al_at(Lstats, 8)
]), nil}
            end
    end.

%% Main incremental build entry: returns (values stats-vec err-or-nil)
%% Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
%% `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
%% (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
% -spec xal_reap_stale_tmps_script() -> string().
xal_reap_stale_tmps_script() ->
    ("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; " ++ "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" " ++ "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else " ++ "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " ++ "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ").

%% Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
%% the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
%% key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
%% Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
%% old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
%% without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
%% Regular, user-owned, non-symlink files directly inside the validated cache dir only.
% -spec xal_reap_old_format_script() -> string().
xal_reap_old_format_script() ->
    ("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else " ++ "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; " ++ "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' " ++ "-exec /bin/sh -c 'for f; do case \"$f\" in " ++ "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; " ++ "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; " ++ "esac; done' _ {} +) 2>/dev/null || true; ").

%% Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
xal_hex_run_p(S, I, Rem) ->
    case (Rem =< 0) of
        true -> true;
        false ->
            B = al_at(S, I),
            case (((B >= 48) andalso (B =< 57)) orelse ((B >= 97) andalso (B =< 102))) of
                true -> xal_hex_run_p(S, al_wrap((I + 1)), al_wrap((Rem - 1)));
                false -> nil
            end
    end.

%% Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
xal_legacy_hex16_before_p(S, End) ->
    case (End >= 18) of
        true ->
            case (al_at(S, al_wrap((End - 17))) =:= 95) of
                true ->
                    xal_hex_run_p(S, al_wrap((End - 16)), 16);
                false -> nil
            end;
        false -> nil
    end.

%% Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
xal_may_be_legacy_entry_p(Name) ->
    N = al_len(Name),
    case ((N >= 12) andalso
        al_truthy(string_eq_at(Name, 0, "_sigs_v")) andalso
        (al_at(Name, 7) >= 49) andalso
        (al_at(Name, 7) =< 53)) of
        true -> true;
        false -> case ((N >= 12) andalso al_truthy(string_eq_at(Name, 0, "_plan_v1.bin"))) of
            true -> true;
            false -> case ((N >= 23) andalso al_truthy(string_eq_at(Name, al_wrap((N - 5)), ".xao2"))) of
                true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 5)));
                false -> case ((N >= 27) andalso al_truthy(string_eq_at(Name, al_wrap((N - 9)), ".xao2.mac"))) of
                    true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 9)));
                    false -> case ((N >= 22) andalso al_truthy(string_eq_at(Name, al_wrap((N - 4)), ".xif"))) of
                        true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 4)));
                        false -> case ((N >= 26) andalso al_truthy(string_eq_at(Name, al_wrap((N - 8)), ".xif.mac"))) of
                            true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 8)));
                            false -> case ((N >= 22) andalso al_truthy(string_eq_at(Name, al_wrap((N - 4)), ".xme"))) of
                                true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 4)));
                                false -> case ((N >= 26) andalso al_truthy(string_eq_at(Name, al_wrap((N - 8)), ".xme.mac"))) of
                                    true -> xal_legacy_hex16_before_p(Name, al_wrap((N - 8)));
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
xal_scan_reap_needs_loop(Ents, NeedTmp, NeedOld) ->
    case ((Ents =:= nil orelse Ents =:= []) orelse (al_truthy(NeedTmp) andalso al_truthy(NeedOld))) of
        true -> {values, NeedTmp, NeedOld};
        false ->
            Nm = al_car(Ents),
            Nt = case NeedTmp of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_len(Nm) >= 5) of true -> string_eq_at(Nm, 0, ".tmp_"); false -> nil end
            end,
            No = case NeedOld of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xal_may_be_legacy_entry_p(Nm)
            end,
            xal_scan_reap_needs_loop(al_cdr(Ents), Nt, No)
    end.

%% Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
% !caps: (!fs-ro !try)
xal_cache_reap_needs(Dir) ->
    Rd = al_try(fun() -> sys_readdir(Dir) end),
    case (al_at(Rd, 0) =:= ok) of
        true -> xal_scan_reap_needs_loop(al_at(Rd, 1), nil, nil);
        false -> {values, true, true}
    end.

%% POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
%% using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
xal_check_cache_entries_script() ->
    ("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " ++ "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; " ++ "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; " ++ "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; " ++ "set -f; IFS=$_nl; for _ln in $_cs; do " ++ "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " ++ "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " ++ "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; " ++ "done; ); " ++ "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " ++ "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; " ++ "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then " ++ "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ").

%% Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
xal_has_bad_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case ((al_at(S, I) < 32) orelse (al_at(S, I) =:= 127)) of
            true -> true;
            false -> xal_has_bad_ctrl_loop(S, al_wrap((I + 1)), N)
        end
    end.

%% Return true if a path contains unsafe ASCII control bytes.
xal_has_bad_ctrl_p(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> nil;
        false -> xal_has_bad_ctrl_loop(S, 0, al_len(S))
    end.

%% Check whether a path is non-empty and begins with '/'.
xal_abs_path_p(P) ->
    ((not (P =:= nil orelse P =:= [])) andalso (al_len(P) > 0) andalso (al_at(P, 0) =:= 47)).

%% Check whether a path segment list contains "." or ".." dot segments.
xal_has_dot_seg_p(Segs) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false -> case ((al_car(Segs) =:= ".") orelse (al_car(Segs) =:= "..")) of
            true -> true;
            false -> xal_has_dot_seg_p(al_cdr(Segs))
        end
    end.

%% Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
%% (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
% !caps: (!fs-ro !try)
xal_lstat_symlink_p(P) ->
    St = xal_lstat_or_err(P),
    ((St =:= err) orelse
        ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960))).

%% Check via sys-stat whether a path exists and resolves to a directory.
% !caps: (!fs-ro !try)
xal_dir_p(P) ->
    St = xal_stat_quiet(P),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_null(al_nth(3, St)))).

%% Compare needle bytes against haystack starting at byte offset pos.
xal_match_at_loop(Hay, Pos, Needle, J, Nlen) ->
    case (J >= Nlen) of
        true -> true;
        false -> case (al_at(Hay, al_wrap((Pos + J))) =:= al_at(Needle, J)) of
            true -> xal_match_at_loop(Hay, Pos, Needle, al_wrap((J + 1)), Nlen);
            false -> nil
        end
    end.

%% Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
xal_proc_env_find_loop(Buf, Pos, N, Name, Nlen) ->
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
                al_truthy(xal_match_at_loop(Buf, Pos, Name, 0, Nlen))) of
                true -> al_cons(true, al_sub(Buf, al_wrap((Pos + al_wrap((Nlen + 1)))), End));
                false -> xal_proc_env_find_loop(Buf, al_wrap((End + 1)), N, Name, Nlen)
            end
    end.

%% Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
% !caps: (!fs-ro !exec !try)
xal_getenv(Name) ->
    Pr = al_try(fun() -> read_file("/proc/self/environ") end),
    case (al_at(Pr, 0) =:= ok) of
        true ->
            Buf = al_at(Pr, 1),
            Hit = xal_proc_env_find_loop(Buf, 0, al_len(Buf), Name, al_len(Name)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> al_cdr(Hit)
            end;
        false ->
            ShCmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"",
            Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
            case (al_nth(0, Ex) =:= 0) of
                true -> al_nth(1, Ex);
                false -> nil
            end
    end.

%% Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
% !caps: (!fs-ro !try)
xal_current_dir() ->
    R = al_try(fun() -> sys_getcwd() end),
    case ((al_at(R, 0) =:= ok) andalso al_truthy(xal_abs_path_p(al_at(R, 1)))) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
%% a component that cannot be probed resolves to nil like a missing one.
% !caps: (!fs-ro !try)
xal_realpath_f_loop(Cur, Segs, Hops, WantDir) ->
    case (Hops > 40) of
        true -> nil;
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> case (al_truthy(WantDir) andalso
                al_truthy(begin
                    St = xal_lstat_quiet(Cur),
                    ((St =:= nil orelse St =:= []) orelse al_null(al_nth(3, St)))
                end)) of
                true -> nil;
                false -> Cur
            end;
            false -> Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xal_realpath_f_loop(Cur, Rem, Hops, WantDir);
                false -> case (Seg =:= "..") of
                    true -> Cst = xal_lstat_quiet(Cur),
                    case ((Cst =:= nil orelse Cst =:= []) orelse al_null(al_nth(3, Cst))) of
                        true -> nil;
                        false -> xal_realpath_f_loop(xal_abs_parent(Cur), Rem, Hops, WantDir)
                    end;
                    false -> Next = case (Cur =:= "/") of
                        true -> ("/" ++ Seg);
                        false -> (Cur ++ "/" ++ Seg)
                    end,
                    St_1 = xal_lstat_quiet(Next),
                    case ((not (St_1 =:= nil orelse St_1 =:= [])) andalso ((al_nth(2, St_1) band 61440) =:= 40960)) of
                        true -> Tgt = xal_readlink_quiet(Next),
                        case ((Tgt =:= nil orelse Tgt =:= []) orelse
                            (al_len(Tgt) =:= 0) orelse
                            al_truthy(xal_has_bad_ctrl_p(Tgt))) of
                            true -> nil;
                            false ->
                                Ttrail = ((al_len(Tgt) > 1) andalso (al_at(Tgt, al_wrap((al_len(Tgt) - 1))) =:= 47)),
                                Nwant = case (Rem =:= nil orelse Rem =:= []) of
                                    true -> case WantDir of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ttrail end;
                                    false -> WantDir
                                end,
                                Tsegs = xal_split_segs(Tgt),
                                Base = case al_truthy(xal_abs_path_p(Tgt)) of
                                    true -> "/";
                                    false -> Cur
                                end,
                                xal_realpath_f_loop(Base, (Tsegs ++ Rem), al_wrap((Hops + 1)), Nwant)
                        end;
                        false -> case (Rem =:= nil orelse Rem =:= []) of
                            true -> case (al_truthy(WantDir) andalso ((St_1 =:= nil orelse St_1 =:= []) orelse al_null(al_nth(3, St_1)))) of
                                true -> nil;
                                false -> Next
                            end;
                            false -> case ((not (St_1 =:= nil orelse St_1 =:= [])) andalso (not al_null(al_nth(3, St_1)))) of
                                true -> xal_realpath_f_loop(Next, Rem, Hops, WantDir);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
% !caps: (!fs-ro !try)
xal_realpath_f(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xal_has_bad_ctrl_p(Path))) of
        true -> nil;
        false ->
            WantDir = ((al_len(Path) > 1) andalso (al_at(Path, al_wrap((al_len(Path) - 1))) =:= 47)),
            AbsP = case al_truthy(xal_abs_path_p(Path)) of
                true -> Path;
                false ->
                    Cwd = xal_current_dir(),
                    case (Cwd =:= nil orelse Cwd =:= []) of
                        true -> nil;
                        false -> xal_path_join(Cwd, Path)
                    end
            end,
            case (AbsP =:= nil orelse AbsP =:= []) of
                true -> nil;
                false -> xal_realpath_f_loop("/", xal_split_segs(AbsP), 0, WantDir)
            end
    end.

%% Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
% !caps: (!fs-ro !exec !try)
xal_logical_cwd() ->
    Phys = xal_current_dir(),
    case (Phys =:= nil orelse Phys =:= []) of
        true -> nil;
        false ->
            PwdRaw = xal_getenv("PWD"),
            case ((not (PwdRaw =:= nil orelse PwdRaw =:= [])) andalso
                al_truthy(xal_abs_path_p(PwdRaw)) andalso
                (not al_truthy(xal_has_bad_ctrl_p(PwdRaw)))) of
                true ->
                    PwdClean = xal_strip_trail_slashes(PwdRaw),
                    case ((not al_truthy(xal_has_dot_seg_p(xal_split_segs(PwdClean)))) andalso
                        al_truthy(xal_dir_p(PwdClean)) andalso
                        (xal_realpath_f(PwdClean) =:= Phys)) of
                        true -> PwdClean;
                        false -> Phys
                    end;
                false -> Phys
            end
    end.

%% Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path.
% local
% !caps: !exec
% -spec xal_os_link_p(string()) -> boolean().
xal_os_link_p(Path) ->
    (((Path =:= "/tmp") orelse (Path =:= "/var")) andalso
        (al_car(sys_exec(["/bin/sh", "-c", (xal_bsd_host_script() ++ "os_lnk \"$1\""), "_", Path], "")) =:= 0)).

%% Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
% !caps: (!fs-ro !exec !try)
xal_walk_abs_symlink_stack(Segs, Stk) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> nil;
        false ->
            Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xal_walk_abs_symlink_stack(Rem, Stk);
                false -> case (Seg =:= "..") of
                    true -> xal_walk_abs_symlink_stack(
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
                    case (not al_truthy(xal_lstat_symlink_p(Next))) of
                        true -> xal_walk_abs_symlink_stack(Rem, al_cons(Next, Stk));
                        false -> case al_truthy(xal_os_link_p(Next)) of
                            true -> xal_walk_abs_symlink_stack(Rem, [("/private" ++ Next), "/private"]);
                            false -> Next
                        end
                    end
                end
            end
    end.

%% Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
% !caps: (!fs-ro !exec !try)
xal_check_abs_symlink_hit(AbsPath) ->
    xal_walk_abs_symlink_stack(xal_split_segs(AbsPath), nil).

%% Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
% !caps: (!fs-ro !exec !try)
xal_path_symlink_hit(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse (al_len(Path) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xal_has_bad_ctrl_p(Path)) of
            true -> Path;
            false -> P = xal_strip_trail_slashes(Path),
            case al_truthy(xal_abs_path_p(P)) of
                true -> xal_check_abs_symlink_hit(P);
                false ->
                    Lcwd = xal_logical_cwd(),
                    case (Lcwd =:= nil orelse Lcwd =:= []) of
                        true -> Path;
                        false -> xal_check_abs_symlink_hit(xal_path_join(Lcwd, P))
                    end
            end
        end
    end.

%% Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
% !caps: (!fs-ro !exec !try)
xal_prepare_cache_dir(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xal_has_bad_ctrl_p(Path)) orelse
        (not al_null(xal_path_symlink_hit(Path)))) of
        true -> nil;
        false ->
            Cpath = xal_strip_trail_slashes(Path),
            Lst = xal_lstat_or_err(Cpath),
            case ((Lst =:= err) orelse (al_truthy(Lst) andalso ((al_nth(2, Lst) band 61440) =:= 40960))) of
                true -> nil;
                false ->
                    {values, NeedTmp, NeedOld} = case (al_truthy(Lst) andalso al_truthy(al_nth(3, Lst))) of
                        true -> xal_cache_reap_needs(Cpath);
                        false -> {values, nil, nil}
                    end,
                    Check = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " ++ xal_bsd_host_script() ++ xal_bsd_stat_script() ++ xal_bsd_realpath_script() ++ xal_chk_pfx_script() ++ "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; " ++ xal_sh_me_script() ++ xal_check_ancestors_script() ++ "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; " ++ "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; " ++ xal_check_cache_entries_script() ++ case al_truthy(NeedTmp) of
    true -> xal_reap_stale_tmps_script();
    false -> ""
end ++ case al_truthy(NeedOld) of
    true -> xal_reap_old_format_script();
    false -> ""
end ++ "printf %s \"$directory\""),
                    Res = sys_exec(["/bin/sh", "-c", Check, "_", Cpath], ""),
                    case (al_car(Res) =:= 0) of
                        true -> al_car(al_cdr(Res));
                        false -> nil
                    end
            end
    end.

%% Strip trailing '/' bytes from a non-root path.
xal_strip_trail_slashes_loop(P, Hi) ->
    case ((Hi > 1) andalso (al_at(P, al_wrap((Hi - 1))) =:= 47)) of
        true -> xal_strip_trail_slashes_loop(P, al_wrap((Hi - 1)));
        false -> al_sub(P, 0, Hi)
    end.

%% Return path with redundant trailing '/' characters removed while preserving "/".
xal_strip_trail_slashes(P) ->
    N = al_len(P),
    case (N =< 1) of
        true -> P;
        false -> xal_strip_trail_slashes_loop(P, N)
    end.

%% Tail-recursively split a POSIX path string on '/' into non-empty segments.
xal_split_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(case (I > Start) of
    true -> al_cons(al_sub(S, Start, I), Acc);
    false -> Acc
end);
        false -> case (al_at(S, I) =:= 47) of
            true -> Acc2 = case (I > Start) of
                true -> al_cons(al_sub(S, Start, I), Acc);
                false -> Acc
            end,
            xal_split_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), Acc2);
            false -> xal_split_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Split a POSIX path on '/' into non-empty components.
xal_split_segs(S) ->
    xal_split_segs_loop(S, 0, al_len(S), 0, nil).

%% Pop the last segment of an absolute canonical path, clamping at "/".
xal_abs_parent(Cur) ->
    N = al_len(Cur),
    case (N =< 1) of
        true -> "/";
        false ->
            Idx = xal_rfind_byte(Cur, 47, al_wrap((N - 1))),
            case (Idx =< 0) of
                true -> "/";
                false -> al_sub(Cur, 0, Idx)
            end
    end.

%% Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
%% component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
% !caps: (!fs-ro !try)
xal_realpath_m_loop(Cur, Segs, Hops) ->
    case (Hops > 40) of
        true -> nil;
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> Cur;
            false -> Seg = al_car(Segs),
            Rem = al_cdr(Segs),
            case ((Seg =:= "") orelse (Seg =:= ".")) of
                true -> xal_realpath_m_loop(Cur, Rem, Hops);
                false -> case (Seg =:= "..") of
                    true -> xal_realpath_m_loop(xal_abs_parent(Cur), Rem, Hops);
                    false -> NextP = case (Cur =:= "/") of
                        true -> ("/" ++ Seg);
                        false -> (Cur ++ "/" ++ Seg)
                    end,
                    St = xal_lstat_or_err(NextP),
                    case (St =:= err) of
                        true -> nil;
                        false -> case ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 40960)) of
                            true -> Target = xal_readlink_quiet(NextP),
                            case ((Target =:= nil orelse Target =:= []) orelse
                                (al_len(Target) =:= 0) orelse
                                al_truthy(xal_has_nul_p(Target, 0, al_len(Target)))) of
                                true -> nil;
                                false ->
                                    Base = case (al_at(Target, 0) =:= 47) of
                                        true -> "/";
                                        false -> Cur
                                    end,
                                    xal_realpath_m_loop(Base, (xal_split_segs(Target) ++ Rem), al_wrap((Hops + 1)))
                            end;
                            false -> xal_realpath_m_loop(NextP, Rem, Hops)
                        end
                    end
                end
            end
        end
    end.

%% Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
%% an unreadable working directory, or a component that cannot be probed.
% !caps: (!fs-ro !try)
xal_realpath_missing(Path) ->
    case ((Path =:= nil orelse Path =:= []) orelse
        (al_len(Path) =:= 0) orelse
        al_truthy(xal_has_nul_p(Path, 0, al_len(Path)))) of
        true -> nil;
        false ->
            AbsP = case (al_at(Path, 0) =:= 47) of
                true -> Path;
                false ->
                    Cwd = xal_current_dir(),
                    case ((Cwd =:= nil orelse Cwd =:= []) orelse (al_len(Cwd) =:= 0)) of
                        true -> nil;
                        false -> case (Cwd =:= "/") of
                            true -> ("/" ++ Path);
                            false -> (Cwd ++ "/" ++ Path)
                        end
                    end
            end,
            case (AbsP =:= nil orelse AbsP =:= []) of
                true -> nil;
                false -> xal_realpath_m_loop("/", xal_split_segs(AbsP), 0)
            end
    end.

%% Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
% !caps: (!fs-ro !try)
xal_resolve_out_native(Out) ->
    case ((Out =:= nil orelse Out =:= []) orelse (al_len(Out) =:= 0)) of
        true -> {values, nil, nil, nil};
        false ->
            OutR = xal_realpath_missing(Out),
            case (OutR =:= nil orelse OutR =:= []) of
                true -> {values, nil, nil, nil};
                false ->
                    Tpath = xal_strip_trail_slashes(Out),
                    Tn = al_len(Tpath),
                    Sl = xal_rfind_byte(Tpath, 47, al_wrap((Tn - 1))),
                    case (Tpath =:= "/") of
                        true -> {values, OutR, "/", "/"};
                        false -> case (Sl >= 0) of
                            true -> D = case (Sl =:= 0) of
                                true -> "/";
                                false -> al_sub(Tpath, 0, Sl)
                            end,
                            B = al_sub(Tpath, al_wrap((Sl + 1)), Tn),
                            OutP = xal_realpath_missing(D),
                            case (OutP =:= nil orelse OutP =:= []) of
                                true -> {values, nil, nil, nil};
                                false ->
                                    OutD = case ((al_len(B) =:= 0) orelse (B =:= ".")) of
                                        true -> OutP;
                                        false -> case (B =:= "..") of
                                            true -> xal_realpath_missing((OutP ++ "/.."));
                                            false -> case (OutP =:= "/") of
                                                true -> ("/" ++ B);
                                                false -> (OutP ++ "/" ++ B)
                                            end
                                        end
                                    end,
                                    case (OutD =:= nil orelse OutD =:= []) of
                                        true -> {values, nil, nil, nil};
                                        false -> {values, OutR, OutP, OutD}
                                    end
                            end;
                            false -> case ((Tpath =:= ".") orelse (Tpath =:= "..")) of
                                true -> OutP_1 = xal_realpath_missing("."),
                                case (OutP_1 =:= nil orelse OutP_1 =:= []) of
                                    true -> {values, nil, nil, nil};
                                    false -> {values, OutR, OutP_1, OutR}
                                end;
                                false -> OutP_2 = xal_realpath_missing("."),
                                case (OutP_2 =:= nil orelse OutP_2 =:= []) of
                                    true -> {values, nil, nil, nil};
                                    false ->
                                        {values, OutR, OutP_2, case (OutP_2 =:= "/") of
    true -> ("/" ++ Tpath);
    false -> (OutP_2 ++ "/" ++ Tpath)
end}
                                end
                            end
                        end
                    end
            end
    end.

%% Check whether canonical path a equals or lies inside canonical directory b.
xal_in_dir_p(A, B) ->
    La = al_len(A),
    Lb = al_len(B),
    case (A =:= B) of
        true -> true;
        false -> case (B =:= "/") of
            true -> true;
            false -> case ((La > Lb) andalso al_truthy(string_eq_at(A, 0, B)) andalso (al_at(A, Lb) =:= 47)) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
xal_stat_may_be_ef_p(St1, St2) ->
    ((not (St1 =:= nil orelse St1 =:= [])) andalso
        (not (St2 =:= nil orelse St2 =:= [])) andalso
        (al_car(St1) =:= al_car(St2)) andalso
        (al_car(al_cdr(St1)) =:= al_car(al_cdr(St2))) andalso
        (al_nth(2, St1) =:= al_nth(2, St2)) andalso
        (al_nth(3, St1) =:= al_nth(3, St2))).

%% Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
% !caps: (!fs-ro !try)
xal_read_proc_env() ->
    R = al_try(fun() -> read_file("/proc/self/environ") end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
xal_env_get_loop(Buf, Pos, N, Pfx, Plen) ->
    case (Pos >= N) of
        true -> nil;
        false ->
            Nul = bytes_find_byte(Buf, Pos, 0),
            End = case (Nul < 0) of
                true -> N;
                false -> Nul
            end,
            Nxt = case (Nul < 0) of
                true -> N;
                false -> al_wrap((Nul + 1))
            end,
            case ((al_wrap((End - Pos)) >= Plen) andalso al_truthy(string_eq_at(Buf, Pos, Pfx))) of
                true -> al_sub(Buf, al_wrap((Pos + Plen)), End);
                false -> xal_env_get_loop(Buf, Nxt, N, Pfx, Plen)
            end
    end.

%% Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
xal_env_get(EnvBuf, Name) ->
    case (EnvBuf =:= nil orelse EnvBuf =:= []) of
        true -> nil;
        false ->
            Pfx = (Name ++ "="),
            xal_env_get_loop(EnvBuf, 0, al_len(EnvBuf), Pfx, al_len(Pfx))
    end.

%% Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
xal_default_key_from_env(EnvBuf) ->
    Akf = xal_env_get(EnvBuf, "ALIEN_XAO_KEY_FILE"),
    case (al_truthy(Akf) andalso (al_len(Akf) > 0)) of
        true -> {values, Akf, true};
        false ->
            Xdg = xal_env_get(EnvBuf, "XDG_CONFIG_HOME"),
            case (al_truthy(Xdg) andalso (al_len(Xdg) > 0)) of
                true -> {values, (Xdg ++ "/alien/xao-cache.key"), nil};
                false ->
                    Hm = xal_env_get(EnvBuf, "HOME"),
                    case (al_truthy(Hm) andalso (al_len(Hm) > 0)) of
                        true -> {values, (Hm ++ "/.config/alien/xao-cache.key"), nil};
                        false -> {values, nil, nil}
                    end
            end
    end.

%% Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
xal_trim_trail_lf(S, Hi) ->
    case ((Hi > 0) andalso (al_at(S, al_wrap((Hi - 1))) =:= 10)) of
        true -> xal_trim_trail_lf(S, al_wrap((Hi - 1)));
        false -> al_sub(S, 0, Hi)
    end.

%% Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
% -spec xal_sh_resolve_out_script() -> string().
xal_sh_resolve_out_script() ->
    (xal_bsd_host_script() ++ xal_bsd_realpath_script() ++ "[ -n \"$out\" ] || exit 2; " ++ "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; " ++ "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; " ++ "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; " ++ ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ").

%% Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
% -spec xal_format_cache_alias(string()) -> string().
xal_format_cache_alias(Raw) ->
    case ((al_len(Raw) >= 4) andalso (al_sub(Raw, 0, 4) =:= "key:")) of
        true -> ("XAO output aliases the XAO cache key file: " ++ al_sub(Raw, 4, al_len(Raw)));
        false -> case ((al_len(Raw) >= 5) andalso (al_sub(Raw, 0, 5) =:= "plan:")) of
            true -> ("XAO output aliases the XAO cache plan file: " ++ al_sub(Raw, 5, al_len(Raw)));
            false -> case ((al_len(Raw) >= 6) andalso (al_sub(Raw, 0, 6) =:= "cache:")) of
                true -> ("XAO output aliases the XAO cache directory or a file inside it: " ++ al_sub(Raw, 6, al_len(Raw)));
                false -> case ((al_len(Raw) >= 6) andalso (al_sub(Raw, 0, 6) =:= "stage:")) of
                    true -> ("XAO output aliases the XAO private staging directory: " ++ al_sub(Raw, 6, al_len(Raw)));
                    false -> ("XAO output aliases an XAO cache path: " ++ Raw)
                end
            end
        end
    end.

%% Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
% !caps: !exec
xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir) ->
    Check = ("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; " ++ xal_sh_resolve_out_script() ++ "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; " ++ "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; " ++ "if [ -z \"$kf\" ]; then " ++ "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; " ++ "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; " ++ "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; " ++ "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; " ++ "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; " ++ "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; " ++ "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; " ++ "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; " ++ "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; " ++ "exit 1"),
    Res = sys_exec(
        [
            "/bin/sh",
            "-c",
            Check,
            "_",
            Output,
            case (CacheDir =:= nil orelse CacheDir =:= []) of
                true -> "";
                false -> CacheDir
            end,
            case (KeyPath =:= nil orelse KeyPath =:= []) of
                true -> "";
                false -> KeyPath
            end,
            case (PlanPath =:= nil orelse PlanPath =:= []) of
                true -> "";
                false -> PlanPath
            end,
            case (StagingDir =:= nil orelse StagingDir =:= []) of
                true -> "";
                false -> StagingDir
            end
        ],
        ""
    ),
    case (al_car(Res) =:= 0) of
        true -> {values, xal_format_cache_alias(al_car(al_cdr(Res))), nil};
        false -> case (al_car(Res) =:= 1) of
            true -> {values, nil, nil};
            false -> {values, nil, "Cannot check XAO output against XAO cache paths"}
        end
    end.

%% Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
% !caps: (!fs-ro !try)
xal_native_same_p(OutR, OutD, OutSt, Target) ->
    Tr = xal_realpath_missing(Target),
    case (Tr =:= nil orelse Tr =:= []) of
        true -> fallback;
        false -> case ((OutR =:= Tr) orelse (OutD =:= Tr)) of
            true -> yes;
            false -> case (al_truthy(OutSt) andalso al_truthy(xal_stat_may_be_ef_p(OutSt, xal_stat_quiet(Target)))) of
                true -> fallback;
                false -> no
            end
        end
    end.

%% Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
% !caps: (!fs-ro !try)
xal_native_in_dir_p(OutR, OutP, OutD, OutSt, Dir) ->
    Dr = xal_realpath_missing(Dir),
    case (Dr =:= nil orelse Dr =:= []) of
        true -> {values, fallback, nil};
        false -> case (al_truthy(xal_in_dir_p(OutR, Dr)) orelse
            al_truthy(xal_in_dir_p(OutD, Dr)) orelse
            al_truthy(xal_in_dir_p(OutP, Dr))) of
            true -> {values, yes, Dr};
            false -> case (al_truthy(OutSt) andalso al_truthy(xal_stat_may_be_ef_p(OutSt, xal_stat_quiet(Dir)))) of
                true -> {values, fallback, Dr};
                false -> {values, no, Dr}
            end
        end
    end.

%% Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
%% or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
% !caps: (!fs-ro !exec !try)
xal_output_cache_alias(Output, CacheDir, KeyPath, PlanPath, StagingDir) ->
    {values, OutR, OutP, OutD} = xal_resolve_out_native(Output),
    case (OutR =:= nil orelse OutR =:= []) of
        true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
        false ->
            EnvBuf = case ((KeyPath =:= nil orelse KeyPath =:= []) orelse (al_len(KeyPath) =:= 0)) of
                true -> xal_read_proc_env();
                false -> nil
            end,
            Kf = case (al_truthy(KeyPath) andalso (al_len(KeyPath) > 0)) of
                true -> KeyPath;
                false -> case (EnvBuf =:= nil orelse EnvBuf =:= []) of
                    true -> nil;
                    false -> {values, Dkf, _Exp} = xal_default_key_from_env(EnvBuf),
                    case Dkf of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> "" end
                end
            end,
            case (Kf =:= nil orelse Kf =:= []) of
                true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                false ->
                    OutSt = xal_stat_quiet(Output),
                    Kres = case (al_len(Kf) > 0) of
                        true -> xal_native_same_p(OutR, OutD, OutSt, Kf);
                        false -> no
                    end,
                    case (Kres =:= yes) of
                        true -> {values, xal_format_cache_alias(("key:" ++ Kf)), nil};
                        false -> case (Kres =:= fallback) of
                            true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                            false -> Pres = case (al_truthy(PlanPath) andalso (al_len(PlanPath) > 0)) of
                                true -> xal_native_same_p(OutR, OutD, OutSt, PlanPath);
                                false -> no
                            end,
                            case (Pres =:= yes) of
                                true -> {values, xal_format_cache_alias(("plan:" ++ PlanPath)), nil};
                                false -> case (Pres =:= fallback) of
                                    true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                                    false -> {values, Cres, Cr} = case (al_truthy(CacheDir) andalso (al_len(CacheDir) > 0)) of
                                        true -> xal_native_in_dir_p(OutR, OutP, OutD, OutSt, CacheDir);
                                        false -> {values, no, nil}
                                    end,
                                    case (Cres =:= yes) of
                                        true -> {values, xal_format_cache_alias(("cache:" ++ Cr)), nil};
                                        false -> case (Cres =:= fallback) of
                                            true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                                            false -> {values, Sres, Sr} = case (al_truthy(StagingDir) andalso (al_len(StagingDir) > 0)) of
                                                true -> xal_native_in_dir_p(OutR, OutP, OutD, OutSt, StagingDir);
                                                false -> {values, no, nil}
                                            end,
                                            case (Sres =:= yes) of
                                                true -> {values, xal_format_cache_alias(("stage:" ++ Sr)), nil};
                                                false -> case (Sres =:= fallback) of
                                                    true -> xal_output_cache_alias_sh(Output, CacheDir, KeyPath, PlanPath, StagingDir);
                                                    false -> {values, nil, nil}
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

%% Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
% !caps: !exec
% -spec xal_output_input_alias_loop(string(), xal_strlist(), integer()) -> any().
xal_output_input_alias_loop(Output, Inputs, BatchSize) ->
    case (Inputs =:= nil orelse Inputs =:= []) of
        true -> {values, nil, nil};
        false ->
            {values, Batch, Remaining} = xal_split_prefix(Inputs, BatchSize, nil),
            Check = ("out=$1; shift; " ++ xal_sh_resolve_out_script() ++ case al_pairp(al_cdr(Batch)) of
    true -> ("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; " ++ "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; " ++ "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; " ++ "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; " ++ "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; " ++ "check_batch \"$@\"; ");
    false -> ""
end ++ "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " ++ "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1"),
            Res = sys_exec(["/bin/sh" | ["-c" | [Check | ["_" | al_cons(Output, Batch)]]]], ""),
            case (al_car(Res) =:= 0) of
                true -> {values, al_car(al_cdr(Res)), nil};
                false -> case (al_car(Res) =:= 1) of
                    true -> xal_output_input_alias_loop(Output, Remaining, BatchSize);
                    false -> case al_pairp(al_cdr(Batch)) of
                        true -> xal_output_input_alias_loop(Output, Inputs, 1);
                        false -> {values, nil, "Cannot check XAO output against build inputs"}
                    end
                end
            end
    end.

%% Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
% !caps: (!fs-ro !try)
xal_output_input_alias_native_loop(Inputs, OutR, OutD, OutSt, NeedEf) ->
    case (Inputs =:= nil orelse Inputs =:= []) of
        true -> {values, nil, lists:reverse(NeedEf), nil};
        false ->
            Inp = al_car(Inputs),
            InR = xal_realpath_missing(Inp),
            case (InR =:= nil orelse InR =:= []) of
                true -> {values, nil, Inputs, true};
                false -> case ((OutR =:= InR) orelse (OutD =:= InR)) of
                    true -> {values, Inp, nil, nil};
                    false -> case (al_truthy(OutSt) andalso al_truthy(xal_stat_may_be_ef_p(OutSt, xal_stat_quiet(Inp)))) of
                        true -> xal_output_input_alias_native_loop(al_cdr(Inputs), OutR, OutD, OutSt, al_cons(Inp, NeedEf));
                        false -> xal_output_input_alias_native_loop(al_cdr(Inputs), OutR, OutD, OutSt, NeedEf)
                    end
                end
            end
    end.

%% Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
% !caps: (!fs-ro !exec !try)
xal_output_input_alias(Output, Inputs) ->
    {values, OutR, _OutP, OutD} = xal_resolve_out_native(Output),
    case (OutR =:= nil orelse OutR =:= []) of
        true -> xal_output_input_alias_loop(Output, Inputs, 16);
        false ->
            {values, Hit, NeedEf, FullFb} = xal_output_input_alias_native_loop(Inputs, OutR, OutD, xal_stat_quiet(Output), nil),
            case al_truthy(Hit) of
                true -> {values, Hit, nil};
                false -> case al_truthy(FullFb) of
                    true -> xal_output_input_alias_loop(Output, Inputs, 16);
                    false -> case (NeedEf =:= nil orelse NeedEf =:= []) of
                        true -> {values, nil, nil};
                        false -> xal_output_input_alias_loop(Output, Inputs, 16)
                    end
                end
            end
    end.

%% Normalize target triples (x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios,
%% aarch64-apple-ios-sim, x86_64-pc-windows-msvc) or return nil on invalid targets.
% -spec xal_norm_target(string()) -> any().
xal_norm_target(Tgt) ->
    case ((Tgt =:= "x86_64-linux") orelse (Tgt =:= "x86-64-linux")) of
        true -> "x86_64-linux";
        false -> case ((Tgt =:= "aarch64-linux") orelse
            (Tgt =:= "arm64-linux") orelse
            (Tgt =:= "aarch64") orelse
            (Tgt =:= "arm64")) of
            true -> "aarch64-linux";
            false -> case ((Tgt =:= "aarch64-apple-darwin") orelse
                (Tgt =:= "arm64-darwin") orelse
                (Tgt =:= "macos-arm64") orelse
                (Tgt =:= "arm64-apple-darwin")) of
                true -> "aarch64-apple-darwin";
                false -> case ((Tgt =:= "aarch64-apple-ios") orelse (Tgt =:= "arm64-ios") orelse (Tgt =:= "arm64-apple-ios")) of
                    true -> "aarch64-apple-ios";
                    false -> case ((Tgt =:= "aarch64-apple-ios-sim") orelse
                        (Tgt =:= "arm64-ios-sim") orelse
                        (Tgt =:= "arm64-apple-ios-sim")) of
                        true -> "aarch64-apple-ios-sim";
                        false -> case ((Tgt =:= "x86_64-pc-windows-msvc") orelse
                            (Tgt =:= "x86-64-pc-windows-msvc") orelse
                            (Tgt =:= "x86-64-windows") orelse
                            (Tgt =:= "x86_64-windows") orelse
                            (Tgt =:= "win64")) of
                            true -> "x86_64-pc-windows-msvc";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
%% Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
% !caps: (!fs-ro !exec !try)
xal_preflight_build(CacheDir, OutElf) ->
    case ((CacheDir =:= nil orelse CacheDir =:= []) orelse
        (al_len(CacheDir) =:= 0) orelse
        al_truthy(xal_has_bad_ctrl_p(CacheDir)) orelse
        (not al_null(xal_path_symlink_hit(CacheDir)))) of
        true -> {values, 'bad-cache', nil, nil, nil, nil};
        false ->
            EnvBuf = xal_read_proc_env(),
            CdirClean = xal_strip_trail_slashes(CacheDir),
            CdirLst = xal_lstat_or_err(CdirClean),
            case (EnvBuf =:= nil orelse EnvBuf =:= []) of
                true -> {values, fallback, nil, nil, nil, nil};
                false -> case ((CdirLst =:= err) orelse
                    (al_truthy(CdirLst) andalso ((al_nth(2, CdirLst) band 61440) =:= 40960))) of
                    true -> {values, 'bad-cache', nil, nil, nil, nil};
                    false -> {values, RawKf, _ExpKf} = xal_default_key_from_env(EnvBuf),
                    RawKd = case (al_truthy(RawKf) andalso (al_len(RawKf) > 1) andalso (al_at(RawKf, 0) =:= 47)) of
                        true -> xal_strip_trail_slashes(xal_path_dirname(RawKf));
                        false -> nil
                    end,
                    RawOd = xal_path_dirname(OutElf),
                    CdirR = case (al_truthy(CdirLst) andalso al_truthy(al_nth(3, CdirLst))) of
                        true -> xal_realpath_missing(CdirClean);
                        false -> nil
                    end,
                    KdLst = case al_truthy(RawKd) of
                        true -> xal_lstat_quiet(RawKd);
                        false -> nil
                    end,
                    KdSym = case al_truthy(KdLst) of true -> ((al_nth(2, KdLst) band 61440) =:= 40960); false -> nil end,
                    KdirR = case (al_truthy(KdLst) andalso al_truthy(al_nth(3, KdLst)) andalso (not al_truthy(KdSym))) of
                        true -> xal_realpath_missing(RawKd);
                        false -> nil
                    end,
                    KfR = case al_truthy(KdirR) of
                        true -> xal_path_join(KdirR, xal_path_basename(RawKf));
                        false -> nil
                    end,
                    KfLst = case al_truthy(KfR) of
                        true -> xal_lstat_quiet(KfR);
                        false -> nil
                    end,
                    OdR = xal_realpath_missing(RawOd),
                    OdSt = case al_truthy(OdR) of
                        true -> xal_stat_quiet(OdR);
                        false -> nil
                    end,
                    case al_truthy(KdSym) of
                        true -> {values, 'bad-key', nil, nil, nil, nil};
                        false -> case ((CdirR =:= nil orelse CdirR =:= []) orelse
                            (KdirR =:= nil orelse KdirR =:= []) orelse
                            (KfR =:= nil orelse KfR =:= []) orelse
                            (KfLst =:= nil orelse KfLst =:= []) orelse
                            (not ((al_nth(2, KfLst) band 61440) =:= 32768)) orelse
                            (OdR =:= nil orelse OdR =:= []) orelse
                            (OdSt =:= nil orelse OdSt =:= []) orelse
                            (not al_truthy(al_nth(3, OdSt)))) of
                            true -> {values, fallback, nil, nil, nil, nil};
                            false -> {values, NeedTmp, NeedOld} = xal_cache_reap_needs(CdirR),
                            Script = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " ++ "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; " ++ xal_bsd_host_script() ++ xal_chk_pfx_script() ++ xal_sh_me_script() ++ xal_pgsafe_defs_script() ++ "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; " ++ "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; " ++ "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; " ++ "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; " ++ "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; " ++ "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " ++ "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " ++ "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " ++ "_n_e=0; _over=0; " ++ "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do " ++ "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; " ++ "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; " ++ "set -- \"$@\" \"$_e\"; done; " ++ "if [ \"$_over\" -eq 1 ]; then exit 10; fi; " ++ "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; " ++ "_nl=$(printf '\\n_'); _nl=${_nl%_}; " ++ "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; " ++ "chk_anc() { [ \"$_f\" = directory ] || exit $2; " ++ "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; " ++ "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; " ++ "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; " ++ "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; " ++ "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; " ++ "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; " ++ "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && " ++ "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; " ++ "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; " ++ "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; " ++ "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; " ++ "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; " ++ "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && " ++ "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; " ++ "shift; done; unset IFS; set +f; " ++ "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; " ++ "directory=$cdir; " ++ case al_truthy(NeedTmp) of
    true -> xal_reap_stale_tmps_script();
    false -> ""
end ++ case al_truthy(NeedOld) of
    true -> xal_reap_old_format_script();
    false -> ""
end ++ "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then " ++ "printf 'P%s' \"$odir\"; " ++ "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi"),
                            Res = sys_exec(["/bin/sh", "-c", Script, "_", CdirClean, CdirR, RawKd, KdirR, KfR, OdR], ""),
                            Rc = al_car(Res),
                            Out = al_car(al_cdr(Res)),
                            case (Rc =:= 11) of
                                true -> {values, 'bad-cache', nil, nil, nil, nil};
                                false -> case (Rc =:= 12) of
                                    true -> {values, 'bad-key', nil, nil, nil, nil};
                                    false -> case (Rc =:= 13) of
                                        true -> {values, 'bad-out', nil, nil, nil, nil};
                                        false -> case ((not (Rc =:= 0)) orelse (al_len(Out) < 2)) of
                                            true -> {values, fallback, nil, nil, nil, nil};
                                            false -> RawSec = xal_read_input(KfR),
                                            Sec = case al_truthy(RawSec) of
                                                true -> xal_trim_trail_lf(RawSec, al_len(RawSec));
                                                false -> nil
                                            end,
                                            Tag = al_at(Out, 0),
                                            Spath = al_sub(Out, 1, al_len(Out)),
                                            Sinfo = case (Tag =:= 80) of
                                                true -> al_vec([priv, Spath, ""]);
                                                false -> al_vec([stage, Spath])
                                            end,
                                            case ((Sec =:= nil orelse Sec =:= []) orelse (al_len(Sec) < 32)) of
                                                true ->
                                                    xal_cleanup_stage_info(Sinfo),
                                                    {values, 'bad-key', nil, nil, nil, nil};
                                                false -> {values, ok, CdirR, KfR, Sec, Sinfo}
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

%% Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
%% returning a clear error string (nil when the directory is accessible or does not exist yet).
% !caps: (!fs-ro !try)
% -spec xal_cache_dir_access_err(string()) -> any().
xal_cache_dir_access_err(CacheDir) ->
    C = xal_strip_trail_slashes(CacheDir),
    St = xal_lstat_or_err(C),
    case (St =:= err) of
        true -> ("Cannot access XAO cache directory (permission denied or not a directory): " ++ CacheDir);
        false -> case (al_truthy(St) andalso
            al_truthy(al_nth(3, St)) andalso
            (xal_lstat_or_err(xal_path_join(C, ".")) =:= err)) of
            true -> ("Cannot access XAO cache directory (permission denied): " ++ CacheDir);
            false -> nil
        end
    end.

%% Run the independent filesystem preflight while the coordinator hashes compiler bytes.
% local
% !caps: (!fs-ro !exec !actors !try)
% -spec xal_preflight_worker(pid(), string(), string()) -> any().
xal_preflight_worker(Parent, CacheDir, OutElf) ->
    Res = al_try(fun() -> {values, Status, Dir, Key, Secret, Stage} = xal_preflight_build(CacheDir, OutElf),
    al_vec([Status, Dir, Key, Secret, Stage]) end),
    (Parent ! al_vec(['xal-preflight', self(), Res])).

%% Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
%% Serial/one-worker builds and small compiler files keep the cheaper sequential path.
% local
% !caps: (!fs-ro !exec !actors !try)
% -spec xal_preflight_and_key(string(), string(), string(), string(), string(), integer()) -> any().
xal_preflight_and_key(CacheDir, OutElf, Target, TcMode, Bytes, Workers) ->
    case ((not (Workers =:= 1)) andalso (al_len(Bytes) >= 4194304)) of
        true ->
            Worker = spawn(fun() -> xal_preflight_worker(self(), CacheDir, OutElf) end),
            CompKey = xal_compiler_cache_key_tc(Target, TcMode, Bytes),
            R = receive
                {al_vec, ['xal-preflight', Pid, Result]} when (Pid =:= Worker) -> Result
            end,
            case (al_at(R, 0) =:= ok) of
                true ->
                    P = al_at(R, 1),
                    {values, al_at(P, 0), al_at(P, 1), al_at(P, 2), al_at(P, 3), al_at(P, 4), CompKey};
                false -> error(al_at(R, 1))
            end;
        false ->
            {values, Pstat, Pdir, Kp, Sec, Sinfo} = xal_preflight_build(CacheDir, OutElf),
            {values, Pstat, Pdir, Kp, Sec, Sinfo, nil}
    end.

%% Encode typechecking, verification, float contraction, `-O2`, `--acr`/`--acr-coop`, and AArch64 LSE into the cache key.
% -spec xal_compiler_build_mode_ex(string(), boolean(), string(), boolean(), string(), string()) -> string().
xal_compiler_build_mode_ex(TcMode, VerifyIr, Fpc, O2, AcrMode, A64Lse) ->
    M0 = xal_compiler_build_mode(TcMode, VerifyIr, Fpc),
    M1 = case al_truthy(O2) of
        true -> (M0 ++ "+O2");
        false -> M0
    end,
    M2 = case (AcrMode =:= "acr") of
        true -> (M1 ++ "+acr");
        false -> case (AcrMode =:= "acr-coop") of
            true -> (M1 ++ "+acr-coop");
            false -> M1
        end
    end,
    xal_compiler_build_mode_lse(M2, A64Lse).

%% Detect the `+O2` optimization suffix in a compiler build mode.
% -spec xal_o2_mode_p(string()) -> boolean().
xal_o2_mode_p(Mode) ->
    (string_find(Mode, "+O2", 0) >= 0).

%% Recover the ACR runtime mode (`"acr-coop"`, `"acr"`, or `""`) from a compiler build mode.
% -spec xal_acr_mode_of(string()) -> string().
xal_acr_mode_of(Mode) ->
    case (string_find(Mode, "+acr-coop", 0) >= 0) of
        true -> "acr-coop";
        false -> case (string_find(Mode, "+acr", 0) >= 0) of
            true -> "acr";
            false -> ""
        end
    end.

%% Recover the AArch64 LSE override flag (`"--no-a64-lse"`, `"--a64-lse"`, or `nil`) from a compiler build mode.
% local
% -spec xal_a64_lse_dd_flag(string()) -> any().
xal_a64_lse_dd_flag(Mode) ->
    case (string_find(Mode, "+no-a64-lse", 0) >= 0) of
        true -> "--no-a64-lse";
        false -> case (string_find(Mode, "+a64-lse", 0) >= 0) of
            true -> "--a64-lse";
            false -> nil
        end
    end.

%% Recover the AArch64 dotprod override flag (`"--no-a64-dotprod"`, `"--a64-dotprod"`, or `nil`) from a build mode.
% local
% -spec xal_a64_dp_dd_flag(string()) -> any().
xal_a64_dp_dd_flag(Mode) ->
    case (string_find(Mode, "+no-a64-dotprod", 0) >= 0) of
        true -> "--no-a64-dotprod";
        false -> case (string_find(Mode, "+a64-dotprod", 0) >= 0) of
            true -> "--a64-dotprod";
            false -> nil
        end
    end.

%% Compiler flags after `--` forwarded to user and stdlib compilation jobs (`--verify-ir` first for `xa-cli-verify-ir-p`).
% -spec xal_build_dd_flags_ext(string()) -> xal_strlist().
xal_build_dd_flags_ext(Mode) ->
    Acr = xal_acr_mode_of(Mode),
    Lse = xal_a64_lse_dd_flag(Mode),
    Dp = xal_a64_dp_dd_flag(Mode),
    (case al_truthy(xal_verify_ir_mode_p(Mode)) of
    true -> ["--verify-ir"];
    false -> nil
end ++ (case (string_find(Mode, "+fp-contract=fast", 0) >= 0) of
    true -> ["--fp-contract=fast"];
    false -> nil
end ++ (case al_truthy(xal_o2_mode_p(Mode)) of
    true -> ["-O2"];
    false -> nil
end ++ (case (Acr =:= "acr") of
    true -> ["--acr"];
    false -> case (Acr =:= "acr-coop") of
        true -> ["--acr-coop"];
        false -> nil
    end
end ++ (case al_truthy(Lse) of
    true -> [Lse];
    false -> nil
end ++ case al_truthy(Dp) of
    true -> [Dp];
    false -> nil
end))))).

%% Cache key for `_runtime_acr_<sha>.xao2`: keyed per compiler binary and target so one ACR runtime serves all modes.
% -spec xal_rt_acr_key(string(), string(), any()) -> string().
xal_rt_acr_key(Target, CompKey, CompBytes) ->
    case is_list(CompBytes) of
        true -> xal_hash16_multi([xal_cache_format_ver(), Target, "acr-rt1", sha256(CompBytes)]);
        false -> CompKey
    end.

%% Probe before using the post-delimiter flag that older compilers would silently ignore.
% local
% !caps: !exec
% -spec xal_compiler_verify_ir_p(string()) -> boolean().
xal_compiler_verify_ir_p(Compiler) ->
    R = sys_exec([Compiler, "--call", "xa-cli-verify-ir-p", "--", "--verify-ir"], ""),
    ((al_car(R) =:= 0) andalso (al_nth(1, R) =:= "t\n")).

%% Build with a compiler mode that encodes typechecking and optional IR verification for the cache.
% !caps: (!io !fs !exec !actors !try)
xal_build_manifest_target_tc(ManifestPath, OutElf, CompilerBin, CacheDir, WbPair, Target, TcMode) ->
    Ntgt = xal_norm_target(
        case ((Target =:= nil orelse Target =:= []) orelse (Target =:= "")) of
            true -> "x86_64-linux";
            false -> Target
        end
    ),
    Tcm = case ((TcMode =:= nil orelse TcMode =:= []) orelse (TcMode =:= "")) of
        true -> "";
        false -> TcMode
    end,
    Cacc = case ((CacheDir =:= nil orelse CacheDir =:= []) orelse (CacheDir =:= "")) of
        true -> nil;
        false -> xal_cache_dir_access_err(CacheDir)
    end,
    case (Ntgt =:= nil orelse Ntgt =:= []) of
        true -> {values, nil, ("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): " ++ Target)};
        false -> case al_truthy(Cacc) of
            true -> {values, nil, Cacc};
            false -> Bytes = xal_read_input(CompilerBin),
            case (Bytes =:= nil orelse Bytes =:= []) of
                true -> {values, nil, ("Cannot read native compiler: " ++ CompilerBin)};
                false ->
                    PrePlan = xal_path_join(CacheDir, xal_plan_file_name_for(Ntgt)),
                    {values, Calias, Cerr} = xal_output_cache_alias(OutElf, CacheDir, nil, PrePlan, nil),
                    case al_truthy(Cerr) of
                        true -> {values, nil, Cerr};
                        false -> case al_truthy(Calias) of
                            true -> {values, nil, Calias};
                            false -> {values, Upaths, Merr} = xal_read_manifest(ManifestPath),
                            {values, Ialias, Ierr} = case (not al_truthy(Merr)) of
                                true -> xal_output_input_alias(OutElf, [CompilerBin | al_cons(ManifestPath, Upaths)]);
                                false -> {values, nil, nil}
                            end,
                            case al_truthy(Merr) of
                                true -> {values, nil, Merr};
                                false -> case al_truthy(Ierr) of
                                    true -> {values, nil, Ierr};
                                    false -> case al_truthy(Ialias) of
                                        true -> {values, nil, ("XAO output aliases a build input: " ++ Ialias)};
                                        false -> {values, Pstat, Pdir, Kp, Sec, Sinfo, PreKey} = xal_preflight_and_key(CacheDir, OutElf, Ntgt, Tcm, Bytes, al_car(WbPair)),
                                        case (Pstat =:= 'bad-cache') of
                                            true -> {values, nil, "XAO cache must be a private, user-owned directory containing regular cache files"};
                                            false -> case (Pstat =:= 'bad-key') of
                                                true -> {values, nil, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)"};
                                                false -> case (Pstat =:= 'bad-out') of
                                                    true -> {values, nil, "Cannot stage XAO output under an untrusted or inaccessible directory"};
                                                    false -> case (Pstat =:= ok) of
                                                        true -> Key = case PreKey of
                                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                            _ ->
                                                                xal_compiler_cache_key_tc(Ntgt, Tcm, Bytes)
                                                        end,
                                                        Sdir = case (al_truthy(Sinfo) andalso (al_at(Sinfo, 0) =:= stage)) of
                                                            true -> al_at(Sinfo, 1);
                                                            false -> nil
                                                        end,
                                                        xal_build_manifest_private(
                                                            ManifestPath,
                                                            OutElf,
                                                            al_vec([nil, Key, CompilerBin, Sec, Ntgt, Kp, Sdir, Bytes, Sinfo, Upaths, Tcm]),
                                                            Pdir,
                                                            WbPair
                                                        );
                                                        false -> PrivateDir = xal_prepare_cache_dir(CacheDir),
                                                        case (PrivateDir =:= nil orelse PrivateDir =:= []) of
                                                            true -> {values, nil, "XAO cache must be a private, user-owned directory containing regular cache files"};
                                                            false ->
                                                                {values, Secret, KeyPath, Serr} = xal_resolve_cache_secret_with_path(),
                                                                case al_truthy(Serr) of
                                                                    true -> {values, nil, Serr};
                                                                    false ->
                                                                        Key_1 = case PreKey of
                                                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                            _ ->
                                                                                xal_compiler_cache_key_tc(Ntgt, Tcm, Bytes)
                                                                        end,
                                                                        xal_build_manifest_private(
                                                                            ManifestPath,
                                                                            OutElf,
                                                                            al_vec([nil, Key_1, CompilerBin, Secret, Ntgt, KeyPath, nil, Bytes, nil, Upaths, Tcm]),
                                                                            PrivateDir,
                                                                            WbPair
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
    end.

%% Top-level incremental manifest builder defaulting to normal typechecking.
% !caps: (!io !fs !exec !actors !try)
xal_build_manifest_target(ManifestPath, OutElf, CompilerBin, CacheDir, WbPair, Target) ->
    xal_build_manifest_target_tc(ManifestPath, OutElf, CompilerBin, CacheDir, WbPair, Target, "").

%% Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_rt_compile_worker(pid(), list()) -> any().
xal_rt_compile_worker(Parent, Job) ->
    Err = xal_exec_compile_job(Job),
    (Parent ! al_vec(['rt-done', self(), Err])).

%% Wait for the background _runtime compilation actor (if spawned) and return its error status.
% !caps: !actors
xal_join_rt_actor(RtPid) ->
    case (RtPid =:= nil orelse RtPid =:= []) of
        true -> nil;
        false ->
            receive
                {al_vec, ['rt-done', Pid, Err]} when (Pid =:= RtPid) -> Err
            end
    end.

%% Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
% !caps: (!io !fs !exec !actors !try)
xal_incr_pipeline(UserPaths, Fstats, SrcMap, RtX2, RtHit, RtRaw, RtSeqJob, ManifestPath, OutElf, CompilerBin, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TScan0, TcMode) ->
    xal_let_chain(
        xal_pipe_fail(),
        (n_user(xal_list_len(UserPaths)))(bind_ok(
            eff_paths('eff-fstats', 'eff-src-map', 'pre-txt', 'xme-mowners', 'xme-iowners', 'mac-err'),
            xal_prepare_macro_fstats_with(UserPaths, Fstats, SrcMap, CompKey, CacheDir, CompilerBin, Secret, Nw)
        ), sig_cache_path(xal_path_join(CacheDir, xal_sig_file_name_for(Target))), sig_cache0(xal_load_sig_cache(Secret, 'sig-cache-path')), begin
            {values, Hashes, Sizes, HitMap, Misses} = xal_prep_all_sources(UserPaths, 'eff-fstats', 'sig-cache0'),
            nil
        end, miss_map(xal_run_scan_misses_with(misses, Nw, 'eff-src-map')), changed(xal_first_missing_scan(misses, 'miss-map')), fail_when(changed, ("Source changed during XAO build: " ++ changed)), begin
            {values, Sums, SigCache1, HasStdParse} = xal_merge_all_summaries(UserPaths, 'hit-map', 'miss-map', 'sig-cache0'),
            nil
        end, a__sv(
            case (not (misses =:= nil orelse misses =:= [])) of
                true -> xal_save_sig_cache(Secret, 'sig-cache-path', 'sig-cache1');
                false -> nil
            end
        ), include_stdlib((not al_truthy('has-std-parse'))), scan_ns(al_wrap((sys_time_ns() - TScan0))), t_comp0(sys_time_ns()), std_x2(xal_path_join(CacheDir, ("_stdlib_" ++ CompKey ++ ".xao2"))), std_raw0(
            case al_truthy('include-stdlib') of
                true -> xal_read_authentic(Secret, 'std-x2');
                false -> nil
            end
        ), std_hit(
            case al_truthy('include-stdlib') of
                true -> (not ('std-raw0' =:= nil orelse 'std-raw0' =:= []));
                false -> true
            end
        ), std_entry(
            case (Target =:= "aarch64-linux") of
                true -> "xa-compile-stdlib-xao-a64";
                false -> "xa-compile-stdlib-xao-air-x64"
            end
        ), bj0(
            case (al_truthy('include-stdlib') andalso (not al_truthy('std-hit'))) of
                true -> [al_vec([base, CompilerBin, 'std-entry', "_stdlib", CacheDir, 'std-x2', 500000, Secret, TcMode])];
                false -> nil
            end
        ), base_jobs(
            case al_truthy(RtSeqJob) of
                true -> al_cons(RtSeqJob, bj0);
                false -> bj0
            end
        ), begin
            {values, XifJobs, XifXps} = xal_xif_collect_loop_with(
                UserPaths,
                'eff-paths',
                hashes,
                sizes,
                0,
                CompKey,
                CacheDir,
                CompilerBin,
                Secret,
                'eff-src-map',
                nil,
                nil
            ),
            nil
        end, fail_if(xal_run_compile_jobs(('base-jobs' ++ 'xif-jobs'), Nw)), std_raw(
            case (al_truthy('include-stdlib') andalso ('std-raw0' =:= nil orelse 'std-raw0' =:= [])) of
                true -> xal_read_authentic(Secret, 'std-x2');
                false -> 'std-raw0'
            end
        ), bind_ok(
            std_obj(serr),
            case al_truthy('include-stdlib') of
                true ->
                    case ('std-raw' =:= nil orelse 'std-raw' =:= []) of
                        true -> {values, nil, ("Missing or unauthenticated XAO2 cache file: " ++ 'std-x2')};
                        false -> xal_decode_xao2_safe('std-raw')
                    end;
                false -> {values, nil, nil}
            end
        ), gmap0(
            case al_truthy('include-stdlib') of
                true ->
                    Eb = al_at('std-obj', 14),
                    xal_seed_stdlib_sigs(Eb, 0, al_len(Eb), #{});
                false -> #{}
            end
        ), umap0(
            case al_truthy('include-stdlib') of
                true -> xal_unpack_u64_map(al_at('std-obj', 16));
                false -> #{}
            end
        ), cmap0(
            case al_truthy('include-stdlib') of
                true -> xal_unpack_u64_map(al_at('std-obj', 18));
                false -> #{}
            end
        ), begin
            {values, Gmap1, Umap, Cmap} = xal_merge_all_sigs(sums, gmap0, umap0, cmap0),
            nil
        end, bind_ok(imap0(lerr), xal_xif_load_all('xif-xps', Secret, 0, #{})), fail_if(
            case xal_xif_dup_check(0, al_len('xif-xps'), imap0, UserPaths, #{}) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(xal_xif_any_trait_p(0, al_len('xif-xps'), imap0)) of
                        true ->
                            NU = al_len('xif-xps'),
                            ModExps = xal_prelude_mod_exports('pre-txt', xal_imap_mod_exports(0, NU, imap0, #{})),
                            Mowners = xal_merge_owner_map(
                                'xme-mowners',
                                xal_prelude_macro_owners('pre-txt', 'n-user', xal_macro_owner_map(UserPaths, 0, #{}))
                            ),
                            Iowners = xal_merge_owner_map('xme-iowners', xal_import_owner_map(UserPaths, ModExps, 0, #{})),
                            Sowners = xal_scope_owner_map(UserPaths, ModExps, 0, #{}),
                            xal_xif_trait_collide_check_with(imap0, sums, NU, UserPaths, Mowners, Iowners, Sowners);
                        false -> nil
                    end
            end
        ), bind_ok(
            imap(rerr),
            xal_xif_refine(
                imap0,
                xal_xif_context(imap0, 'n-user', #{}),
                sums,
                UserPaths,
                'eff-paths',
                hashes,
                sizes,
                CompKey,
                CacheDir,
                CompilerBin,
                Secret,
                'eff-src-map',
                Nw
            )
        ), sovr(xal_stdlib_overrides(sums, gmap0, #{})), ictx(
            xal_xif_with_pins(
                xal_xif_context(imap, 'n-user', xal_sig_stdlib_overrides(0, 'n-user', imap, gmap0, sovr)),
                xal_dbase_pins(imap0, 'n-user')
            )
        ), begin
            {values, Gmap, Umap2, Cmap1} = xal_sig_override_sigs(
                maps:keys(al_at(ictx, 2)),
                al_at(ictx, 2),
                al_at(ictx, 4),
                sovr,
                xal_xif_seed_gmap(maps:keys(al_at(ictx, 2)), al_at(ictx, 2), gmap1),
                umap,
                cmap
            ),
            nil
        end, cmap2(xal_xif_seed_impl_caps(maps:keys(al_at(ictx, 2)), al_at(ictx, 2), cmap1)), raws0(
            begin
                M0 = case al_truthy(RtRaw) of
                    true -> al_put(#{}, RtX2, RtRaw);
                    false -> #{}
                end,
                case al_truthy('std-raw') of
                    true -> al_put(M0, 'std-x2', 'std-raw');
                    false -> M0
                end
            end
        ), begin
            {values, UserX2s, CompJobs, Uhits, Umisses, RawsMap} = xal_plan_all_objs(
                UserPaths,
                'eff-paths',
                hashes,
                sizes,
                sums,
                al_vec([CompilerBin, CompKey, CacheDir, gmap, umap2, cmap2, Secret, ictx, al_cons(Target, TcMode)]),
                raws0
            ),
            nil
        end, fail_if(xal_run_compile_jobs('comp-jobs', Nw)), all_x2s(
            al_cons(RtX2, case al_truthy('include-stdlib') of
                true -> al_cons('std-x2', 'user-x2s');
                false -> 'user-x2s'
            end)
        ), btot(
            al_wrap((1 + case al_truthy('include-stdlib') of
                true -> 1;
                false -> 0
            end))
        ), bhits(
            al_wrap((case al_truthy(RtHit) of
                true -> 1;
                false -> 0
            end + case (al_truthy('include-stdlib') andalso al_truthy('std-hit')) of
                true -> 1;
                false -> 0
            end))
        ), hits(al_wrap((bhits + uhits))), misses_tot(al_wrap((al_wrap((btot - bhits)) + umisses))), meta(
            al_vec([
                OutElf,
                ManifestPath,
                CompilerLabel,
                CacheDir,
                'n-user',
                'include-stdlib',
                hits,
                'misses-tot',
                uhits,
                umisses,
                RtHit,
                'std-hit',
                Nw,
                BssSize,
                Secret
            ])
        )),
        al_vec(['all-x2s', meta, 'scan-ns', 't-comp0', nil, 'raws-map'])
    ).

%% Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`.
% local
% -spec xal_pipe_fail(any()) -> list().
xal_pipe_fail(Err) ->
    al_vec([nil, nil, 0, 0, Err, nil]).

%% Validate target/mode flags (`-O2` works on x86_64-linux and aarch64-linux; `--acr` is x86_64-linux only)
%% and probe the exact compiler snapshot before enabling verified jobs.
% !caps: (!io !fs !exec !actors !try)
xal_run_miss_build(UserPaths, Fstats, SrcMap, Mkey, PlanPath, ManifestPath, OutElf, CompilerBin, CompBytes, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TTot0, TScan0, StageInfo, TcMode) ->
    case (al_truthy(IsA64) andalso (not (xal_acr_mode_of(TcMode) =:= ""))) of
        true -> xal_fail_staged(
            StageInfo,
            "--acr / --acr-coop in alien-link is currently supported for x86_64-linux only"
        );
        false -> case (al_truthy(xal_verify_ir_mode_p(TcMode)) andalso
            (not al_truthy(xal_compiler_verify_ir_p(CompilerBin)))) of
            true -> xal_fail_staged(StageInfo, "Compiler does not support --verify-ir");
            false -> xal_run_miss_build_checked(
                UserPaths,
                Fstats,
                SrcMap,
                Mkey,
                PlanPath,
                ManifestPath,
                OutElf,
                CompilerBin,
                CompBytes,
                CompKey,
                CompilerLabel,
                Secret,
                Target,
                IsA64,
                CacheDir,
                Nw,
                BssSize,
                TTot0,
                TScan0,
                StageInfo,
                TcMode
            )
        end
    end.

%% Execute the object pipeline with the accepted compiler and save the authenticated plan.
% local
% !caps: (!io !fs !exec !actors !try)
xal_run_miss_build_checked(UserPaths, Fstats, SrcMap, Mkey, PlanPath, ManifestPath, OutElf, CompilerBin, CompBytes, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TTot0, TScan0, StageInfo, TcMode) ->
    AcrP = (not (xal_acr_mode_of(TcMode) =:= "")),
    RtX2 = case al_truthy(AcrP) of
        true -> xal_path_join(CacheDir, ("_runtime_acr_" ++ xal_rt_acr_key(Target, CompKey, CompBytes) ++ ".xao2"));
        false -> xal_path_join(CacheDir, ("_runtime_" ++ CompKey ++ ".xao2"))
    end,
    RtRaw = xal_read_authentic(Secret, RtX2),
    RtHit = (not (RtRaw =:= nil orelse RtRaw =:= [])),
    RtEntry = case (Target =:= "aarch64-linux") of
        true -> "xa-compile-rt-xao-a64";
        false -> case al_truthy(AcrP) of
            true -> "xa-compile-rt-acr-xao-air-x64";
            false -> "xa-compile-rt-xao-air-x64"
        end
    end,
    RtBmode = case al_truthy(IsA64) of
        true ->
            M0 = case (string_find(TcMode, "+no-a64-lse", 0) >= 0) of
                true -> "+no-a64-lse";
                false -> case (string_find(TcMode, "+a64-lse", 0) >= 0) of
                    true -> "+a64-lse";
                    false -> ""
                end
            end,
            M1 = case (string_find(TcMode, "+no-a64-dotprod", 0) >= 0) of
                true -> (M0 ++ "+no-a64-dotprod");
                false -> case (string_find(TcMode, "+a64-dotprod", 0) >= 0) of
                    true -> (M0 ++ "+a64-dotprod");
                    false -> M0
                end
            end,
            case (M1 =:= "") of
                true -> nil;
                false -> M1
            end;
        false -> nil
    end,
    RtJob = case (not al_truthy(RtHit)) of
        true ->
            case al_truthy(RtBmode) of
                true ->
                    al_vec([
                        base,
                        CompilerBin,
                        RtEntry,
                        case al_truthy(AcrP) of
                            true -> "_runtime_acr";
                            false -> "_runtime"
                        end,
                        CacheDir,
                        RtX2,
                        200000,
                        Secret,
                        RtBmode
                    ]);
                false ->
                    al_vec([
                        base,
                        CompilerBin,
                        RtEntry,
                        case al_truthy(AcrP) of
                            true -> "_runtime_acr";
                            false -> "_runtime"
                        end,
                        CacheDir,
                        RtX2,
                        200000,
                        Secret
                    ])
            end;
        false -> nil
    end,
    RtPid = case (al_truthy(RtJob) andalso (Nw > 1)) of
        true -> spawn(fun() -> xal_rt_compile_worker(self(), RtJob) end);
        false -> nil
    end,
    RtSeqJob = case (al_truthy(RtJob) andalso (Nw =< 1)) of
        true -> RtJob;
        false -> nil
    end,
    Pres = xal_t21a_run_pipe(
        fun() -> xal_incr_pipeline(
                UserPaths,
                Fstats,
                SrcMap,
                RtX2,
                RtHit,
                RtRaw,
                RtSeqJob,
                ManifestPath,
                OutElf,
                CompilerBin,
                CompKey,
                CompilerLabel,
                Secret,
                Target,
                IsA64,
                CacheDir,
                Nw,
                BssSize,
                TScan0,
                TcMode
            ) end
    ),
    RtErr = xal_join_rt_actor(RtPid),
    PipeErr = al_at(Pres, 4),
    case al_truthy(PipeErr) of
        true -> xal_fail_staged(StageInfo, PipeErr);
        false -> case al_truthy(RtErr) of
            true -> xal_fail_staged(StageInfo, RtErr);
            false -> AllX2s = al_at(Pres, 0),
            Meta = al_at(Pres, 1),
            ScanNs = al_at(Pres, 2),
            CompNs = al_wrap((sys_time_ns() - al_at(Pres, 3))),
            RawsMap = al_at(Pres, 5),
            _Sp = xal_save_plan(Secret, PlanPath, Mkey, al_at(Meta, 5), AllX2s),
            xal_finish_build_staged(AllX2s, nil, RawsMap, Meta, TTot0, ScanNs, CompNs, StageInfo)
        end
    end.

%% Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
% !caps: (!io !fs !try)
xal_ensure_cached_compiler_snap(CacheDir, CompKey, CompBytes) ->
    Snap = xal_path_join(CacheDir, ("_compiler_" ++ CompKey ++ ".bin")),
    St = xal_lstat_quiet(Snap),
    case (al_truthy(St) andalso
        ((al_nth(2, St) band 61440) =:= 32768) andalso
        (al_car(St) =:= al_len(CompBytes)) andalso
        (not ((al_nth(2, St) band 64) =:= 0)) andalso
        al_truthy(begin
            Existing = xal_read_input(Snap),
            case al_truthy(Existing) of true -> (Existing =:= CompBytes); false -> nil end
        end)) of
        true -> Snap;
        false ->
            Wr = al_try(fun() -> xal_atomic_write(CompBytes, Snap, 448, "comp") end),
            case ((al_at(Wr, 0) =:= ok) andalso al_truthy(al_at(Wr, 1))) of
                true -> Snap;
                false -> nil
            end
    end.

%% Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
% !caps: (!io !fs !exec !actors !try)
xal_run_miss_with_compiler(UserPaths, Fstats, SrcMap, Mkey, PlanPath, ManifestPath, OutElf, CompilerBin, CompBytes, CompKey, CompilerLabel, Secret, Target, IsA64, CacheDir, Nw, BssSize, TTot0, TScan0, StageInfo, TcMode) ->
    case (not (CompilerBin =:= nil orelse CompilerBin =:= [])) of
        true -> xal_run_miss_build(
            UserPaths,
            Fstats,
            SrcMap,
            Mkey,
            PlanPath,
            ManifestPath,
            OutElf,
            CompilerBin,
            CompBytes,
            CompKey,
            CompilerLabel,
            Secret,
            Target,
            IsA64,
            CacheDir,
            Nw,
            BssSize,
            TTot0,
            TScan0,
            StageInfo,
            TcMode
        );
        false -> case (CompBytes =:= nil orelse CompBytes =:= []) of
            true -> xal_fail_staged(StageInfo, "Cannot write the native compiler snapshot");
            false -> CachedSnap = xal_ensure_cached_compiler_snap(CacheDir, CompKey, CompBytes),
            case al_truthy(CachedSnap) of
                true ->
                    xal_run_miss_build(
                        UserPaths,
                        Fstats,
                        SrcMap,
                        Mkey,
                        PlanPath,
                        ManifestPath,
                        OutElf,
                        CachedSnap,
                        CompBytes,
                        CompKey,
                        CompilerLabel,
                        Secret,
                        Target,
                        IsA64,
                        CacheDir,
                        Nw,
                        BssSize,
                        TTot0,
                        TScan0,
                        StageInfo,
                        TcMode
                    );
                false ->
                    {values, Dir, Err} = xal_output_staging(OutElf),
                    case al_truthy(Err) of
                        true -> xal_fail_staged(StageInfo, Err);
                        false ->
                            Snapshot = xal_path_join(Dir, "compiler"),
                            Written = al_try(fun() -> bytes_write_file(CompBytes, Snapshot, 448) end),
                            case (al_at(Written, 0) =:= ok) of
                                true ->
                                    {values, Stats, BuildErr} = xal_run_miss_build(
                                        UserPaths,
                                        Fstats,
                                        SrcMap,
                                        Mkey,
                                        PlanPath,
                                        ManifestPath,
                                        OutElf,
                                        Snapshot,
                                        CompBytes,
                                        CompKey,
                                        CompilerLabel,
                                        Secret,
                                        Target,
                                        IsA64,
                                        CacheDir,
                                        Nw,
                                        BssSize,
                                        TTot0,
                                        TScan0,
                                        StageInfo,
                                        TcMode
                                    ),
                                    xal_rm_temp_dir(Dir),
                                    {values, Stats, BuildErr};
                                false ->
                                    xal_rm_temp_dir(Dir),
                                    xal_cleanup_stage_info(StageInfo),
                                    {values, nil, "Cannot write the native compiler snapshot"}
                            end
                    end
            end
        end
    end.

%% Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_build_manifest_private(string(), string(), list(), string(), xal_intpair()) -> any().
xal_build_manifest_private(ManifestPath, OutElf, Compiler, CacheDir, WbPair) ->
    Workers = al_car(WbPair),
    BssSize = al_cdr(WbPair),
    TTot0 = sys_time_ns(),
    CompilerBin = al_at(Compiler, 0),
    CompKey = al_at(Compiler, 1),
    CompilerLabel = al_at(Compiler, 2),
    Secret = al_at(Compiler, 3),
    RawTarget = al_vec_get_or(Compiler, 4, "x86_64-linux"),
    KeyPath = al_vec_get_or(Compiler, 5, nil),
    StagingDir = al_vec_get_or(Compiler, 6, nil),
    CompBytes = al_vec_get_or(Compiler, 7, nil),
    StageInfo = al_vec_get_or(Compiler, 8, nil),
    PreUpaths = al_vec_get_or(Compiler, 9, nil),
    TcMode = al_vec_get_or(Compiler, 10, ""),
    Target = xal_norm_target(
        case ((RawTarget =:= nil orelse RawTarget =:= []) orelse (RawTarget =:= "")) of
            true -> "x86_64-linux";
            false -> RawTarget
        end
    ),
    IsA64 = (Target =:= "aarch64-linux"),
    case (Target =:= nil orelse Target =:= []) of
        true -> xal_fail_staged(
            StageInfo,
            ("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): " ++ RawTarget)
        );
        false -> case ((Workers < 0) orelse (Workers > 64)) of
            true -> xal_fail_staged(StageInfo, "Invalid workers (must be 0..64)");
            false -> case ((BssSize < 0) orelse (BssSize > 268435456)) of
                true -> xal_fail_staged(StageInfo, "Invalid bss-size (must be 0..268435456)");
                false -> case (al_truthy(xal_dbg_mode_p(TcMode)) andalso
                    (not ((Target =:= "x86_64-linux") orelse (Target =:= "aarch64-linux")))) of
                    true -> xal_fail_staged(
                        StageInfo,
                        ("-g / --debug-prefix-map is only supported on Linux ELF64 targets (x86_64-linux, aarch64-linux), not " ++ Target)
                    );
                    false -> case (Target =:= "aarch64-apple-darwin") of
                        true -> xal_build_macho_manifest(ManifestPath, OutElf, Compiler, CacheDir, WbPair, TTot0);
                        false -> case ((Target =:= "aarch64-apple-ios") orelse
                            (Target =:= "aarch64-apple-ios-sim") orelse
                            (Target =:= "x86_64-pc-windows-msvc")) of
                            true -> xal_build_ext_target_manifest(Target, ManifestPath, OutElf, Compiler, CacheDir, WbPair, TTot0);
                            false -> case al_truthy(xal_dbg_mode_p(TcMode)) of
                                true -> xal_build_linux_dbg_manifest(Target, ManifestPath, OutElf, Compiler, CacheDir, WbPair, TTot0);
                                false -> xal_let_chain(
                                    xal_fail_staged(StageInfo),
                                    (nw(
                                        case (Workers =< 0) of
                                            true -> 4;
                                            false -> Workers
                                        end
                                    ))(t_scan0(sys_time_ns()), plan_path(xal_path_join(CacheDir, xal_plan_file_name_for(Target))), bind_ok(calias(cerr), xal_output_cache_alias(OutElf, CacheDir, KeyPath, 'plan-path', StagingDir)), fail_if(calias), begin
                                        {values, UserPaths, Merr} = case al_truthy(PreUpaths) of
                                            true -> {values, PreUpaths, nil};
                                            false -> xal_read_manifest(ManifestPath)
                                        end,
                                        nil
                                    end, begin
                                        {values, Alias, AliasErr} = case ((not al_truthy(merr)) andalso (PreUpaths =:= nil orelse PreUpaths =:= [])) of
                                            true -> xal_output_input_alias(OutElf, [CompilerLabel | al_cons(ManifestPath, 'user-paths')]);
                                            false -> {values, nil, nil}
                                        end,
                                        nil
                                    end, fail_if(merr), fail_if('alias-err'), fail_when(alias, ("XAO output aliases a build input: " ++ alias)), bind_ok(fstats('src-map', ferr), xal_hash_all_sources_with_srcs('user-paths', nw)), n_user(xal_list_len('user-paths')), mkey(xal_manifest_key(CompKey, fstats)), begin
                                        {values, PlanOk, PIncStd, PX2s, PRaws} = xal_try_load_plan_par(Secret, 'plan-path', mkey, CacheDir, nw),
                                        nil
                                    end),
                                    case al_truthy('plan-ok') of
                                        true ->
                                            ScanNs = al_wrap((sys_time_ns() - 't-scan0')),
                                            NAll = xal_list_len('p-x2s'),
                                            Meta = al_vec([
                                                OutElf,
                                                ManifestPath,
                                                CompilerLabel,
                                                CacheDir,
                                                'n-user',
                                                'p-inc-std',
                                                NAll,
                                                0,
                                                'n-user',
                                                0,
                                                true,
                                                true,
                                                nw,
                                                BssSize,
                                                Secret
                                            ]),
                                            xal_finish_build_staged('p-x2s', 'p-raws', nil, Meta, TTot0, ScanNs, 0, StageInfo);
                                        false ->
                                            DupErr = xal_manifest_dup_err_with_srcs('user-paths', nw, 'src-map'),
                                            case is_list(DupErr) of
                                                true -> xal_fail_staged(StageInfo, DupErr);
                                                false ->
                                                    xal_run_miss_with_compiler(
                                                        'user-paths',
                                                        fstats,
                                                        'src-map',
                                                        mkey,
                                                        'plan-path',
                                                        ManifestPath,
                                                        OutElf,
                                                        CompilerBin,
                                                        CompBytes,
                                                        CompKey,
                                                        CompilerLabel,
                                                        Secret,
                                                        Target,
                                                        IsA64,
                                                        CacheDir,
                                                        nw,
                                                        BssSize,
                                                        TTot0,
                                                        't-scan0',
                                                        StageInfo,
                                                        TcMode
                                                    )
                                            end
                                    end
                                )
                            end
                        end
                    end
                end
            end
        end
    end.

%% Module prefix of a qualified name (`m` of `m/f`), or "" for an unqualified name, as `xa-tr-name-mod` reads it.
% -spec xal_tgen_mod_of(string()) -> string().
xal_tgen_mod_of(Nm) ->
    Sl = xal_xif_last_slash(Nm, 0, al_len(Nm), -1),
    case (Sl =< 0) of
        true -> "";
        false -> al_sub(Nm, 0, Sl)
    end.

%% A published name: non-empty, lowercase, outside the reserved `__xat_` namespace.
% -spec xal_tgen_name_p(any()) -> boolean().
xal_tgen_name_p(Nm) ->
    (is_list(Nm) andalso
        (al_len(Nm) > 0) andalso
        (Nm =:= string:lowercase(Nm)) andalso
        (string_find(Nm, "__xat_", 0) < 0)).

%% An integer in `[lo, hi)`.
% -spec xal_tgen_int_in_p(any(), integer(), integer()) -> boolean().
xal_tgen_int_in_p(X, Lo, Hi) ->
    (is_number(X) andalso (not is_float(X)) andalso (X >= Lo) andalso (X < Hi)).

%% One generic header entry: a bare type or effect parameter, or a constrained `(a Trait ...)` list of symbols.
% -spec xal_tgen_tp_p(any()) -> boolean().
xal_tgen_tp_p(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of
                true ->
                    case al_truthy(xal_xif_proper_list_p(X)) of
                        true ->
                            case al_pairp(al_cdr(X)) of true -> xal_xif_sym_list_p(X); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Every entry of a header tail is a valid generic parameter, and at least one (`seen`) carries a trait constraint.
% -spec xal_tgen_tps_p(any(), boolean()) -> boolean().
xal_tgen_tps_p(Xs, Seen) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Seen;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            is_atom(al_car(Xs)) andalso
            (string:lowercase(al_str(al_car(Xs))) =:= ":where")) of
            true -> xal_t15_where_p(al_cdr(Xs));
            false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xal_tgen_tp_p(al_car(Xs)))) of
                true -> xal_tgen_tps_p(
                    al_cdr(Xs),
                    case Seen of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            al_pairp(al_car(Xs))
                    end
                );
                false -> nil
            end
        end
    end.

%% The template definition: a proper `def`/`def-`/`defun`/`defun-local` form defining exactly `nm` under a
%% constrained generic header, with a proper parameter list and a body.
% -spec xal_tgen_def_p(any(), string()) -> boolean().
xal_tgen_def_p(F, Nm) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(F)) of
                true ->
                    case (xal_list_len(F) >= 4) of
                        true ->
                            case is_atom(al_car(F)) of
                                true ->
                                    case (not al_null(al_car(F))) of
                                        true ->
                                            case al_truthy(begin
                                                H = string:lowercase(al_str(al_car(F))),
                                                ((H =:= "def") orelse (H =:= "def-") orelse (H =:= "defun") orelse (H =:= "defun-local"))
                                            end) of
                                                true ->
                                                    case al_truthy(begin
                                                        Hdr = al_nth(1, F),
                                                        case (is_list(Hdr) andalso Hdr =/= []) of
                                                            true ->
                                                                case al_truthy(xal_xif_proper_list_p(Hdr)) of
                                                                    true ->
                                                                        case is_atom(al_car(Hdr)) of
                                                                            true ->
                                                                                case (not al_null(al_car(Hdr))) of
                                                                                    true ->
                                                                                        case (string:lowercase(al_str(al_car(Hdr))) =:= Nm) of
                                                                                            true ->
                                                                                                xal_tgen_tps_p(al_cdr(Hdr), nil);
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
                                                    end) of
                                                        true ->
                                                            case al_truthy(xal_xif_proper_list_p(al_nth(2, F))) of
                                                                true ->
                                                                    xal_tgen_has_body_p(al_cdr(al_cdr(al_cdr(F))));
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

%% The link list: `("<fn>" <ar> <umask> <cmask> <pub> <stub>)` entries naming functions of the template's own module
%% (a top-level template links only public top-level functions), an arity below 4096, a non-negative fixnum unique
%% mask, a capability mask of defined bits (0..9) and a body-less `defun` stub of exactly that name and arity.
% -spec xal_tgen_links_p(any(), string()) -> boolean().
xal_tgen_links_p(Ls, Mod) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> true;
        false -> case (not (is_list(Ls) andalso Ls =/= [])) of
            true -> nil;
            false -> E = al_car(Ls),
            case (is_list(E) andalso E =/= []) of
                true ->
                    case al_truthy(xal_xif_proper_list_p(E)) of
                        true ->
                            case (xal_list_len(E) =:= 6) of
                                true ->
                                    case al_truthy(xal_tgen_name_p(al_nth(0, E))) of
                                        true ->
                                            case (xal_tgen_mod_of(al_nth(0, E)) =:= Mod) of
                                                true ->
                                                    case al_truthy(xal_tgen_int_in_p(al_nth(1, E), 0, 4096)) of
                                                        true ->
                                                            case is_number(al_nth(2, E)) of
                                                                true ->
                                                                    case (not is_float(al_nth(2, E))) of
                                                                        true ->
                                                                            case (al_nth(2, E) >= 0) of
                                                                                true ->
                                                                                    case (al_nth(2, E) =< 1152921504606846975) of
                                                                                        true ->
                                                                                            case al_truthy(xal_tgen_int_in_p(al_nth(3, E), 0, 1024)) of
                                                                                                true ->
                                                                                                    case (al_null(al_nth(4, E)) orelse (al_nth(4, E) =:= true)) of
                                                                                                        true ->
                                                                                                            case ((not (Mod =:= "")) orelse (al_nth(4, E) =:= true)) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xal_tgen_stub_p(al_nth(5, E), al_nth(0, E), al_nth(1, E))) of
                                                                                                                        true ->
                                                                                                                            xal_tgen_links_p(al_cdr(Ls), Mod);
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
        end
    end.

%% The tail of a stub after its parameters: an optional `-> <ret>`, an optional capability spec, then the `nil` body.
% -spec xal_tgen_stub_tail_p(any()) -> boolean().
xal_tgen_stub_tail_p(Xs) ->
    R1 = case ((is_list(Xs) andalso Xs =/= []) andalso (al_car(Xs) =:= '->') andalso al_pairp(al_cdr(Xs))) of
        true -> al_cdr(al_cdr(Xs));
        false -> Xs
    end,
    R2 = case ((is_list(R1) andalso R1 =/= []) andalso
        al_pairp(al_cdr(R1)) andalso
        al_truthy(xal_tgen_cap_spec_p(al_car(R1)))) of
        true -> al_cdr(R1);
        false -> R1
    end,
    ((is_list(R2) andalso R2 =/= []) andalso al_null(al_car(R2)) andalso al_null(al_cdr(R2))).

%% A capability spec: a `!cap` symbol or a non-empty proper list of them.
% -spec xal_tgen_cap_spec_p(any()) -> boolean().
xal_tgen_cap_spec_p(X) ->
    case xal_tgen_bang_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of
                true ->
                    case al_truthy(xal_xif_proper_list_p(X)) of true -> xal_tgen_all_bang_p(X); false -> nil end;
                false -> nil
            end
    end.

%% A non-nil symbol spelled with a leading `!`.
% -spec xal_tgen_bang_p(any()) -> boolean().
xal_tgen_bang_p(X) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (al_len(al_str(X)) > 1) andalso
        (al_at(al_str(X), 0) =:= 33)).

%% Every element of a proper list is a `!` symbol.
% -spec xal_tgen_all_bang_p(any()) -> boolean().
xal_tgen_all_bang_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xal_tgen_bang_p(al_car(Xs))) of
            true -> xal_tgen_all_bang_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% A template body follows the parameters, an optional `-> <ret>` and an optional capability spec.
% -spec xal_tgen_has_body_p(any()) -> boolean().
xal_tgen_has_body_p(Xs) ->
    R1 = case ((is_list(Xs) andalso Xs =/= []) andalso (al_car(Xs) =:= '->') andalso al_pairp(al_cdr(Xs))) of
        true -> al_cdr(al_cdr(Xs));
        false -> Xs
    end,
    R2 = case ((is_list(R1) andalso R1 =/= []) andalso
        al_pairp(al_cdr(R1)) andalso
        al_truthy(xal_tgen_cap_spec_p(al_car(R1)))) of
        true -> al_cdr(R1);
        false -> R1
    end,
    (is_list(R2) andalso R2 =/= []).

%% A link-list signature stub: `(defun <hdr> (<params>) [-> <ret>] [<caps>] nil)` defining exactly `nm` under a plain
%% or unconstrained generic header, with `ar` parameters and no `&rest` tail.
% -spec xal_tgen_stub_p(any(), string(), integer()) -> boolean().
xal_tgen_stub_p(St, Nm, Ar) ->
    case (is_list(St) andalso St =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(St)) of
                true ->
                    case (al_car(St) =:= defun) of
                        true ->
                            case (xal_list_len(St) >= 4) of
                                true ->
                                    case al_truthy(xal_tgen_stub_tail_p(al_cdr(al_cdr(al_cdr(St))))) of
                                        true ->
                                            case al_truthy(begin
                                                Hdr = al_nth(1, St),
                                                case (is_atom(Hdr) andalso
                                                    (not (Hdr =:= nil orelse Hdr =:= [])) andalso
                                                    (string:lowercase(al_str(Hdr)) =:= Nm)) of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        case (is_list(Hdr) andalso Hdr =/= []) of
                                                            true ->
                                                                case al_truthy(xal_xif_proper_list_p(Hdr)) of
                                                                    true ->
                                                                        case is_atom(al_car(Hdr)) of
                                                                            true ->
                                                                                case (not al_null(al_car(Hdr))) of
                                                                                    true ->
                                                                                        case (string:lowercase(al_str(al_car(Hdr))) =:= Nm) of
                                                                                            true ->
                                                                                                xal_xif_sym_list_p(al_cdr(Hdr));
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
                                                end
                                            end) of
                                                true ->
                                                    case al_truthy(xal_xif_proper_list_p(al_nth(2, St))) of
                                                        true ->
                                                            ((not al_truthy(xal_tgen_has_rest_p(al_nth(2, St)))) andalso
                                                                (xal_xif_param_count(al_nth(2, St), 0) =:= Ar));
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

%% Whether a parameter list carries an `&rest` marker.
% -spec xal_tgen_has_rest_p(any()) -> boolean().
xal_tgen_has_rest_p(Ps) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Ps)) andalso
            (not al_null(al_car(Ps))) andalso
            (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> true;
            false -> xal_tgen_has_rest_p(al_cdr(Ps))
        end
    end.

%% Validate one parsed `__xa_tgen_meta` record, mirroring `xa-tgx-valid-meta-p` in src/xa_comp_traits.aln.
% -spec xal_tgen_valid_p(any()) -> boolean().
xal_tgen_valid_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(F)) of
                true ->
                    case (xal_list_len(F) =:= 6) of
                        true ->
                            case al_truthy(xal_tgen_name_p(al_nth(1, F))) of
                                true ->
                                    case (al_null(al_nth(2, F)) orelse (al_nth(2, F) =:= true)) of
                                        true ->
                                            case al_truthy(xal_tgen_def_p(al_nth(3, F), al_nth(1, F))) of
                                                true ->
                                                    case al_truthy(xal_tgen_links_p(al_nth(4, F), xal_tgen_mod_of(al_nth(1, F)))) of
                                                        true ->
                                                            xal_tgen_frees_p(al_nth(5, F));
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

%% The free-reference list: a proper list of published names.
% -spec xal_tgen_frees_p(any()) -> boolean().
xal_tgen_frees_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xal_tgen_name_p(al_car(Xs)))) of
            true -> xal_tgen_frees_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Parsed `__xa_tgen_meta` records among a list of pulled metadata texts, plus the import shape of the Wave-T18E
%% parameterized-impl and default-method records (`xal-xu-tgen-forms`), whose link and free lists work the same way.
% -spec xal_tgen_forms(xal_strlist(), list(any())) -> list(any()).
xal_tgen_forms(Metas, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false ->
            xal_tgen_forms(
                al_cdr(Metas),
                case al_truthy(string_eq_at(al_car(Metas), 0, "(__xa_tgen_meta")) of
                    true ->
                        R = al_try_parse_lisp(al_car(Metas)),
                        case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
                            true -> al_cons(al_car(al_at(R, 1)), Acc);
                            false -> Acc
                        end;
                    false -> xal_xu_tgen_forms(al_car(Metas), Acc)
                end
            )
    end.

%% Adds every string of a list to a set unless `self` (the caller's own definitions) holds it.
% -spec xal_tgen_add_names(any(), xal_strset(), xal_strset()) -> xal_strset().
xal_tgen_add_names(Xs, Self, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case maps:is_key(al_car(Xs), Self) of
            true -> xal_tgen_add_names(al_cdr(Xs), Self, Acc);
            false -> xal_tgen_add_names(al_cdr(Xs), Self, al_put(Acc, al_car(Xs), true))
        end
    end.

%% Adds the link-list names of one record to a set unless `self` holds them.
% -spec xal_tgen_add_links(any(), xal_strset(), xal_strset()) -> xal_strset().
xal_tgen_add_links(Ls, Self, Acc) ->
    case (not (is_list(Ls) andalso Ls =/= [])) of
        true -> Acc;
        false -> case maps:is_key(al_nth(0, al_car(Ls)), Self) of
            true -> xal_tgen_add_links(al_cdr(Ls), Self, Acc);
            false -> xal_tgen_add_links(al_cdr(Ls), Self, al_put(Acc, al_nth(0, al_car(Ls)), true))
        end
    end.

%% The candidate references the imported templates of a record list add to a caller: each record's free
%% references and linked functions, never a name the caller defines itself (a caller definition must not be
%% overridden by an extern, and one that collides with a template reference is refused by the caller's compile).
% -spec xal_tgen_tokens(list(any()), xal_strset(), xal_strset()) -> xal_strset().
xal_tgen_tokens(Fs, Self, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            xal_tgen_tokens(
                al_cdr(Fs),
                Self,
                xal_tgen_add_links(
                    al_nth(4, al_car(Fs)),
                    Self,
                    xal_tgen_add_names(al_nth(5, al_car(Fs)), Self, Acc)
                )
            )
    end.

%% Extern entry value of one link-list entry, in the `xal-ext-sig-val` shape.
% -spec xal_tgen_ext_val(any()) -> any().
xal_tgen_ext_val(E) ->
    Ar = al_nth(1, E),
    Um = al_nth(2, E),
    Cm = al_nth(3, E),
    case (Cm > 0) of
        true -> [Ar | al_cons(Um, Cm)];
        false -> case (Um > 0) of
            true -> al_cons(Ar, Um);
            false -> Ar
        end
    end.

%% Map of the externs the link lists of a record list declare, `name -> extern value`.
% -spec xal_tgen_link_map(list(any()), #{string() => any()}) -> #{string() => any()}.
xal_tgen_link_map(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false -> xal_tgen_link_map(al_cdr(Fs), xal_tgen_link_map_one(al_nth(4, al_car(Fs)), Acc))
    end.

%% Adds one record's link-list entries to an extern map.
% -spec xal_tgen_link_map_one(any(), #{string() => any()}) -> #{string() => any()}.
xal_tgen_link_map_one(Ls, Acc) ->
    case (not (is_list(Ls) andalso Ls =/= [])) of
        true -> Acc;
        false -> xal_tgen_link_map_one(al_cdr(Ls), al_put(Acc, al_nth(0, al_car(Ls)), xal_tgen_ext_val(al_car(Ls))))
    end.

%% Pull closure of a unit's imported templates: their symbols are scanned like the unit's own candidate references,
%% pulling the sibling units and signatures they name, until no new symbol appears (bounded, since each round only
%% grows `toks`). Returns (vec mods sigs toks forms).
% -spec xal_tgen_extend(integer(), list(), any(), any(), xal_strset(), integer(), xal_strset()) -> list().
xal_tgen_extend(Self, Ictx, Mods, Sigs, Toks, Rounds, Own) ->
    Fs = xal_tgen_forms(xal_xif_mods_metas(xal_xif_sort_fx(maps:keys(Mods)), al_at(Ictx, 0), nil), nil),
    Ntoks = xal_tgen_tokens(Fs, Own, Toks),
    case ((Fs =:= nil orelse Fs =:= []) orelse (al_len(Ntoks) =:= al_len(Toks)) orelse (Rounds > 64)) of
        true -> al_vec([Mods, Sigs, Ntoks, Fs]);
        false ->
            Bin = xal_xif_names_bin(xal_sort_str_list(maps:keys(Ntoks)), nil),
            R = xal_xif_scan_cands(Bin, 0, al_len(Bin), Self, Ictx, Mods, Sigs),
            Seed = xal_xif_closure_seed(
                maps:keys(al_at(R, 1)),
                al_at(Ictx, 2),
                maps:keys(al_at(R, 0)),
                al_at(Ictx, 0),
                nil
            ),
            M2 = xal_xif_meta_closure(Seed, Self, Ictx, al_at(R, 0)),
            xal_tgen_extend(Self, Ictx, M2, al_at(R, 1), Ntoks, al_wrap((Rounds + 1)), Own)
    end.

%% Adds the names of a packed `[u32 len, name]*` table to a set: applied to a unit's XSG8 pruned references, the
%% names it both references and defines itself (public, `def-` and module members alike).
% -spec xal_tgen_bin_names(string(), integer(), integer(), any()) -> xal_strset().
xal_tgen_bin_names(Bin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Nm, Np} = xal_read_str_at(Bin, Pos),
            xal_tgen_bin_names(Bin, Np, N, al_put(Acc, Nm, true))
    end.

%% Adds the extern entries of a template link map that a unit's externs alist does not already carry.
% -spec xal_tgen_add_externs(list(xal_stranypair()), #{string() => any()}) -> list(xal_stranypair()).
xal_tgen_add_externs(Exts, Lm) ->
    case (al_len(Lm) =:= 0) of
        true -> Exts;
        false ->
            Have = xal_tgen_ext_names(Exts, #{}),
            xal_tgen_add_externs_loop(maps:keys(Lm), Lm, Have, Exts)
    end.

%% The names of an externs alist.
% -spec xal_tgen_ext_names(list(xal_stranypair()), xal_strset()) -> xal_strset().
xal_tgen_ext_names(Exts, Acc) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> Acc;
        false -> xal_tgen_ext_names(al_cdr(Exts), al_put(Acc, al_car(al_car(Exts)), true))
    end.

%% Appends every link-map entry whose name `have` lacks.
% -spec xal_tgen_add_externs_loop(xal_strlist(), #{string() => any()}, xal_strset(), list(xal_stranypair())) -> list(xal_stranypair()).
xal_tgen_add_externs_loop(Ks, Lm, Have, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xal_tgen_add_externs_loop(
                al_cdr(Ks),
                Lm,
                Have,
                case maps:is_key(al_car(Ks), Have) of
                    true -> Acc;
                    false -> al_cons(al_cons(al_car(Ks), maps:get(al_car(Ks), Lm, nil)), Acc)
                end
            )
    end.

%% A COMDAT symbol: the function or closure symbol of a compiler-generated `__xat_` definition (a template instance
%% or impl helper). No source definition can spell such a name (compiler and linker reject it), and every unit derives
%% it identically from one published template and the manifest's single impl per `(trait, type)`.
% -spec xal_comdat_sym_p(string()) -> boolean().
xal_comdat_sym_p(Sym) ->
    case (al_truthy(string_eq_at(Sym, 0, "xfn:")) orelse al_truthy(string_eq_at(Sym, 0, "xclo:"))) of
        true ->
            (string_find(Sym, "__xat_", 0) >= 0);
        false -> nil
    end.

%% Lowercase function name a `xfn:` / `xclo:` symbol carries (the CAP_EXPORT / UNIQ_EXPORT key).
% -spec xal_dup_sym_fn(string()) -> string().
xal_dup_sym_fn(Sym) ->
    string:lowercase(al_sub(Sym, case al_truthy(string_eq_at(Sym, 0, "xfn:")) of
    true -> 4;
    false -> 5
end, al_len(Sym))).

%% Two definers of one COMDAT symbol must export the same capability, uniqueness and (Wave-T18) borrow masks for it.
% -spec xal_comdat_agree_p(string(), list(), list()) -> boolean().
xal_comdat_agree_p(Sym, A, B) ->
    Fn = xal_dup_sym_fn(Sym),
    case al_truthy(xal_t18c_comdat_bor_agree_p(Fn, A, B)) of
        true ->
            ((maps:get(Fn, xal_unpack_u64_map(al_at(A, 18)), nil) =:= maps:get(Fn, xal_unpack_u64_map(al_at(B, 18)), nil)) andalso
                (maps:get(Fn, xal_unpack_u64_map(al_at(A, 16)), nil) =:= maps:get(Fn, xal_unpack_u64_map(al_at(B, 16)), nil)));
        false -> nil
    end.

%% Wave-T15 (Section 3.6): two definers of one COMDAT symbol fold only when both record a generated-body identity
%% for it and the identities are equal; a missing or differing identity is a link error, never a fold. The compiler
%% records the identity as the `__xat_gid:<fn>` entry of the object's CAP_EXPORT table (`xa-trmp-fmt-gen-idents`),
%% a name no function can take, so every object format and cache path carries it unchanged.
% -spec xal_comdat_ident_p(string(), list(), list()) -> boolean().
xal_comdat_ident_p(Sym, A, B) ->
    K = ("__xat_gid:" ++ xal_dup_sym_fn(Sym)),
    Ia = maps:get(K, xal_unpack_u64_map(al_at(A, 18)), nil),
    Ib = maps:get(K, xal_unpack_u64_map(al_at(B, 18)), nil),
    ((not (Ia =:= nil orelse Ia =:= [])) andalso
        (not (Ib =:= nil orelse Ib =:= [])) andalso
        (Ia =:= Ib)).

%% Checks one packed `[u32 off, u32 slen, sym]*` definition table of user object `idx` against the owners seen so far.
% -spec xal_dup_syms_bin(string(), integer(), integer(), integer(), list(), xal_intmap(), xal_idxvecmap()) -> list().
xal_dup_syms_bin(Bin, Pos, N, Idx, Obj, Owners, Objs) ->
    case (Pos >= N) of
        true -> al_vec([Owners, nil]);
        false ->
            Slen = xal_read_u32_at(Bin, al_wrap((Pos + 4))),
            S0 = al_wrap((Pos + 8)),
            Sym = xal_read_slice_at(Bin, S0, Slen, "def sym"),
            Prev = case (al_truthy(string_eq_at(Sym, 0, "xfn:")) orelse al_truthy(string_eq_at(Sym, 0, "xclo:"))) of
                true -> maps:get(Sym, Owners, nil);
                false -> nil
            end,
            case ((Prev =:= nil orelse Prev =:= []) orelse (Prev =:= Idx)) of
                true -> xal_dup_syms_bin(
                    Bin,
                    al_wrap((S0 + Slen)),
                    N,
                    Idx,
                    Obj,
                    case (al_truthy(string_eq_at(Sym, 0, "xfn:")) orelse al_truthy(string_eq_at(Sym, 0, "xclo:"))) of
                        true -> al_put(Owners, Sym, Idx);
                        false -> Owners
                    end,
                    Objs
                );
                false -> case (not al_truthy(xal_comdat_sym_p(Sym))) of
                    true -> al_vec([
                        Owners,
                        ("Link error: symbol " ++ Sym ++ " is defined by both units " ++ al_at(maps:get(Prev, Objs, nil), 0) ++ " and " ++ al_at(Obj, 0))
                    ]);
                    false -> case (not al_truthy(xal_comdat_agree_p(Sym, maps:get(Prev, Objs, nil), Obj))) of
                        true -> al_vec([
                            Owners,
                            ("Link error: template instance " ++ Sym ++ " has different capability or uniqueness exports in units " ++ al_at(maps:get(Prev, Objs, nil), 0) ++ " and " ++ al_at(Obj, 0))
                        ]);
                        false -> case (not al_truthy(xal_comdat_ident_p(Sym, maps:get(Prev, Objs, nil), Obj))) of
                            true -> al_vec([
                                Owners,
                                ("Link error: generated symbol " ++ Sym ++ " differs between " ++ al_at(maps:get(Prev, Objs, nil), 0) ++ " and " ++ al_at(Obj, 0))
                            ]);
                            false -> xal_dup_syms_bin(Bin, al_wrap((S0 + Slen)), N, Idx, Obj, Owners, Objs)
                        end
                    end
                end
            end
    end.

%% Walks every user object's global text and deferred closure definitions in manifest order (`xal-check-dup-syms`).
% -spec xal_dup_syms_loop(list(xal_idxobjpair()), xal_intmap(), xal_idxvecmap()) -> any().
xal_dup_syms_loop(Iobjs, Owners, Objs) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> nil;
        false ->
            Idx = al_car(al_car(Iobjs)),
            Obj = al_cdr(al_car(Iobjs)),
            case (al_truthy(al_at(Obj, 2)) orelse (not al_truthy(xal_obj_has_local_pfx(al_at(Obj, 0))))) of
                true -> xal_dup_syms_loop(al_cdr(Iobjs), Owners, Objs);
                false ->
                    Objs1 = al_put(Objs, Idx, Obj),
                    R1 = xal_dup_syms_bin(al_at(Obj, 7), 0, al_len(al_at(Obj, 7)), Idx, Obj, Owners, Objs1),
                    R2 = case al_truthy(al_at(R1, 1)) of
                        true -> R1;
                        false -> xal_dup_syms_bin(al_at(Obj, 15), 0, al_len(al_at(Obj, 15)), Idx, Obj, al_at(R1, 0), Objs1)
                    end,
                    case al_truthy(al_at(R2, 1)) of
                        true -> al_at(R2, 1);
                        false -> xal_dup_syms_loop(al_cdr(Iobjs), al_at(R2, 0), Objs1)
                    end
            end
    end.

%% Rejects a function or closure symbol two user units both define, except a COMDAT `__xat_` duplicate whose
%% exports agree; the layout passes then keep its first definition (`xal-reg-defs-loop`, `xal-scan-xclo-defs-loop`).
%% Returns an error string or nil.
% -spec xal_check_dup_syms(list(xal_idxobjpair())) -> any().
xal_check_dup_syms(Iobjs) ->
    xal_dup_syms_loop(Iobjs, #{}, #{}).

%% Capability mask of an `S` stub's trailing capability spec (the form before its `nil` body), or 0.
% -spec xal_stub_cap_mask(any()) -> integer().
xal_stub_cap_mask(Stub) ->
    N = case al_truthy(xal_xif_proper_list_p(Stub)) of
        true -> xal_list_len(Stub);
        false -> 0
    end,
    C = case (N >= 5) of
        true -> al_nth(al_wrap((N - 2)), Stub);
        false -> nil
    end,
    case al_truthy(xal_tgen_bang_p(C)) of
        true -> xal_cap_tok_mask(string:lowercase(al_str(C)));
        false -> case ((is_list(C) andalso C =/= []) andalso al_truthy(xal_tgen_cap_spec_p(C))) of
            true -> xal_stub_cap_list_mask(C, 0);
            false -> 0
        end
    end.

%% Sum of the masks of a list of `!cap` symbols.
% -spec xal_stub_cap_list_mask(any(), integer()) -> integer().
xal_stub_cap_list_mask(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false -> xal_stub_cap_list_mask(al_cdr(Cs), (Acc bor xal_cap_tok_mask(string:lowercase(al_str(al_car(Cs))))))
    end.

%% Seeds the capability masks of the Wave-T9C impl helpers (`__xat_impl_*`) from their `S` stubs. No source scan sees a
%% lowered impl name, so without this a caller's extern for an effectful impl method carries mask 0 and either fails
%% the link-time CAP_EXPORT equality or misses the caller's compile-time capability check.
% -spec xal_xif_seed_impl_caps(xal_strlist(), xal_vecmap(), xal_intmap()) -> xal_intmap().
xal_xif_seed_impl_caps(Names, Smap, Cmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Cmap;
        false ->
            Nm = al_car(Names),
            xal_xif_seed_impl_caps(
                al_cdr(Names),
                Smap,
                case (al_truthy(string_eq_at(Nm, 0, "__xat_impl_")) andalso (not maps:is_key(Nm, Cmap))) of
                    true ->
                        R = al_try_parse_lisp(al_at(maps:get(Nm, Smap, nil), 2)),
                        St = case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
                            true -> al_car(al_at(R, 1));
                            false -> nil
                        end,
                        Cm = case (St =:= nil orelse St =:= []) of
                            true -> 0;
                            false -> xal_stub_cap_mask(St)
                        end,
                        case (Cm > 0) of
                            true -> al_put(Cmap, Nm, Cm);
                            false -> Cmap
                        end;
                    false -> Cmap
                end
            )
    end.

%% Stdlib-override set `acc` plus every XIF1 signature name that user units `i..n-1` publish over a stdlib export. A
%% generated struct, ADT or newtype helper (`get-or` of `(newtype Get i64 or)`) overrides the stdlib function at link
%% time like a top-level `def`, but only the `def` reaches the source scan's override set.
% -spec xal_sig_stdlib_overrides(integer(), integer(), xal_idxvecmap(), xal_intmap(), xal_strset()) -> xal_strset().
xal_sig_stdlib_overrides(I, N, Imap, Std, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xal_sig_stdlib_overrides(
                al_wrap((I + 1)),
                N,
                Imap,
                Std,
                xal_sig_overrides_of(al_at(maps:get(I, Imap, nil), 2), Std, Acc)
            )
    end.

%% One unit's signature loop of `xal-sig-stdlib-overrides`.
% -spec xal_sig_overrides_of(xal_veclist(), xal_intmap(), xal_strset()) -> xal_strset().
xal_sig_overrides_of(Sigs, Std, Acc) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> Acc;
        false ->
            Low = string:lowercase(al_at(al_car(Sigs), 0)),
            xal_sig_overrides_of(
                al_cdr(Sigs),
                Std,
                case maps:is_key(Low, Std) of
                    true -> al_put(Acc, Low, true);
                    false -> Acc
                end
            )
    end.

%% Gives each signature of `smap` that overrides a stdlib function without a scanned `def` (in `ovr`, not in `sovr`) its
%% own arity and drops the stdlib's unique, capability and borrow masks, as `xal-merge-top-ord-bin` does for a `def`,
%% so a caller's extern for such a helper is checked against the helper it links to, not the stdlib function.
% -spec xal_sig_override_sigs(xal_strlist(), xal_vecmap(), xal_strset(), xal_strset(), xal_intmap(), xal_intmap(), xal_intmap()) -> any().
xal_sig_override_sigs(Names, Smap, Ovr, Sovr, Gmap, Umap, Cmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Gmap, Umap, Cmap};
        false ->
            Nm = al_car(Names),
            Low = string:lowercase(Nm),
            case (maps:is_key(Low, Ovr) andalso (not maps:is_key(Low, Sovr))) of
                true ->
                    xal_sig_override_sigs(
                        al_cdr(Names),
                        Smap,
                        Ovr,
                        Sovr,
                        al_put(Gmap, Nm, al_at(maps:get(Nm, Smap, nil), 1)),
                        case maps:is_key(Nm, Umap) of
                            true -> maps:remove(Nm, Umap);
                            false -> Umap
                        end,
                        xal_t18c_del_bor(
                            case maps:is_key(Nm, Cmap) of
                                true -> maps:remove(Nm, Cmap);
                                false -> Cmap
                            end,
                            Nm
                        )
                    );
                false -> xal_sig_override_sigs(al_cdr(Names), Smap, Ovr, Sovr, Gmap, Umap, Cmap)
            end
    end.

%% Read an unsigned 16-bit little-endian integer at byte offset `off` in `bs`.
% local
% -spec xal_coff_u16le(string(), integer()) -> integer().
xal_coff_u16le(Bs, Off) ->
    (al_at(Bs, Off) bor al_wrap((al_at(Bs, al_wrap((Off + 1))) bsl 8))).

%% Read an unsigned 32-bit little-endian integer at byte offset `off` in `bs`.
% local
% -spec xal_coff_u32le(string(), integer()) -> integer().
xal_coff_u32le(Bs, Off) ->
    ((al_at(Bs, Off) bor al_wrap((al_at(Bs, al_wrap((Off + 1))) bsl 8))) bor (al_wrap((al_at(Bs, al_wrap((Off + 2))) bsl 16)) bor al_wrap((al_at(Bs, al_wrap((Off + 3))) bsl 24)))).

%% Encode an unsigned 32-bit big-endian integer as a 4-byte binary string for COFF `.lib` linker member `/`.
% local
% -spec xal_coff_u32be(integer()) -> string().
xal_coff_u32be(V) ->
    xal_bytes_of([((V bsr 24) band 255), ((V bsr 16) band 255), ((V bsr 8) band 255), (V band 255)]).

%% Validate a Win64 x86-64 COFF `.obj` header (`IMAGE_FILE_MACHINE_AMD64 == 0x8664` and in-bounds symbol table).
% local
% -spec xal_coff_x64_valid_p(string()) -> boolean().
xal_coff_x64_valid_p(Bs) ->
    N = al_len(Bs),
    case (N < 20) of
        true -> nil;
        false ->
            Mach = xal_coff_u16le(Bs, 0),
            SymOff = xal_coff_u32le(Bs, 8),
            Nsyms = xal_coff_u32le(Bs, 12),
            ((Mach =:= 34404) andalso
                ((SymOff =:= 0) orelse
                    ((SymOff >= 20) andalso (al_wrap((SymOff + al_wrap((Nsyms * 18)))) =< N))))
    end.

%% Scan up to `lim` bytes in `bs` starting at `i` for a NUL terminator.
% local
% -spec xal_coff_nul_end(string(), integer(), integer()) -> integer().
xal_coff_nul_end(Bs, I, Lim) ->
    case ((I >= Lim) orelse (al_at(Bs, I) =:= 0)) of
        true -> I;
        false -> xal_coff_nul_end(Bs, al_wrap((I + 1)), Lim)
    end.

%% Decode a COFF symbol name at `pos` (8-byte inline short name or `strtab-off + offset` long name).
% local
% -spec xal_coff_sym_name(string(), integer(), integer(), integer()) -> string().
xal_coff_sym_name(Bs, Pos, StrtabOff, N) ->
    case (xal_coff_u32le(Bs, Pos) =:= 0) of
        true ->
            Soff = al_wrap((StrtabOff + xal_coff_u32le(Bs, al_wrap((Pos + 4))))),
            case ((Soff < StrtabOff) orelse (Soff >= N)) of
                true -> "";
                false -> al_sub(Bs, Soff, xal_coff_nul_end(Bs, Soff, N))
            end;
        false -> al_sub(Bs, Pos, xal_coff_nul_end(Bs, Pos, al_wrap((Pos + 8))))
    end.

%% Collect all defined external symbol names (`SectionNumber > 0`, `StorageClass == 2`) from a COFF `.obj`.
% local
% -spec xal_coff_ext_syms_loop(string(), integer(), integer(), integer(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_coff_ext_syms_loop(Bs, SymOff, Nsyms, StrtabOff, N, Idx, Acc) ->
    case (Idx >= Nsyms) of
        true -> lists:reverse(Acc);
        false ->
            Pos = al_wrap((SymOff + al_wrap((Idx * 18)))),
            Sec = xal_coff_u16le(Bs, al_wrap((Pos + 12))),
            Sclass = al_at(Bs, al_wrap((Pos + 16))),
            Naux = al_at(Bs, al_wrap((Pos + 17))),
            NextIdx = al_wrap((Idx + al_wrap((1 + Naux)))),
            case ((Sec > 0) andalso (Sec < 32768) andalso (Sclass =:= 2)) of
                true ->
                    Nm = xal_coff_sym_name(Bs, Pos, StrtabOff, N),
                    xal_coff_ext_syms_loop(
                        Bs,
                        SymOff,
                        Nsyms,
                        StrtabOff,
                        N,
                        NextIdx,
                        case (al_len(Nm) > 0) of
                            true -> al_cons(Nm, Acc);
                            false -> Acc
                        end
                    );
                false -> xal_coff_ext_syms_loop(Bs, SymOff, Nsyms, StrtabOff, N, NextIdx, Acc)
            end
    end.

%% Right-pad `s` with ASCII spaces to exact width `w` (truncating if longer) for `ar` headers.
% local
% -spec xal_coff_sp_pad(string(), integer(), xal_strlist()) -> string().
xal_coff_sp_pad(S, W, Acc) ->
    N = al_len(S),
    case (N >= W) of
        true -> al_sub(S, 0, W);
        false -> case (al_wrap((N + xal_list_len(Acc))) =:= W) of
            true -> (S ++ bytes_concat(Acc));
            false -> xal_coff_sp_pad(S, W, al_cons(" ", Acc))
        end
    end.

%% Format a 60-byte standard `ar` member header for COFF `.lib` archives.
% local
% -spec xal_coff_ar_hdr(string(), integer(), string()) -> string().
xal_coff_ar_hdr(Name, Sz, Mode) ->
    (xal_coff_sp_pad(Name, 16, nil) ++ "0           " ++ "0     " ++ "0     " ++ xal_coff_sp_pad(Mode, 8, nil) ++ xal_coff_sp_pad(al_str(Sz), 10, nil) ++ "`\n").

%% Repeat `u32be(off)` `cnt` times for the COFF `.lib` first-linker member offset table.
% local
% -spec xal_coff_rep_off(string(), integer(), xal_strlist()) -> string().
xal_coff_rep_off(OffB, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> bytes_concat(Acc);
        false -> xal_coff_rep_off(OffB, al_wrap((Cnt - 1)), al_cons(OffB, Acc))
    end.

%% Concatenate `syms` as NUL-terminated strings for the COFF `.lib` first-linker member string table.
% local
% -spec xal_coff_nul_join(xal_strlist(), xal_strlist()) -> string().
xal_coff_nul_join(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xal_coff_nul_join(al_cdr(Syms), [bytes_byte(0) | al_cons(al_car(Syms), Acc)])
    end.

%% Pack a single Win64 COFF `.obj` into a standard COFF `.lib` archive (`!<arch>\n` + `/` linker member + `<name>/`).
% local
% -spec xal_coff_lib_pack(string(), string()) -> string().
xal_coff_lib_pack(MemberName, ObjBytes) ->
    N = al_len(ObjBytes),
    SymOff = xal_coff_u32le(ObjBytes, 8),
    Nsyms = xal_coff_u32le(ObjBytes, 12),
    StrtabOff = al_wrap((SymOff + al_wrap((Nsyms * 18)))),
    Syms = case ((SymOff > 0) andalso (Nsyms > 0)) of
        true -> xal_coff_ext_syms_loop(ObjBytes, SymOff, Nsyms, StrtabOff, N, 0, nil);
        false -> nil
    end,
    Cnt = xal_list_len(Syms),
    StrTbl = xal_coff_nul_join(Syms, nil),
    TocLen = al_wrap((4 + al_wrap((al_wrap((Cnt * 4)) + al_len(StrTbl))))),
    TocPad = case ((TocLen band 1) =:= 1) of
        true -> "\n";
        false -> ""
    end,
    MemOff = al_wrap((68 + al_wrap((TocLen + al_len(TocPad))))),
    TocBody = (xal_coff_u32be(Cnt) ++ xal_coff_rep_off(xal_coff_u32be(MemOff), Cnt, nil) ++ StrTbl),
    ObjPad = case ((N band 1) =:= 1) of
        true -> "\n";
        false -> ""
    end,
    bytes_concat(
        [
            "!<arch>\n",
            xal_coff_ar_hdr("/", TocLen, "0"),
            TocBody,
            TocPad,
            xal_coff_ar_hdr((MemberName ++ "/"), N, "100644"),
            ObjBytes,
            ObjPad
        ]
    ).

%% Build `xa-compile-air-obj-cli` argv for iOS (`--lib` enforced), iOS-Sim (`--lib`), or Win64 COFF targets.
% local
% -spec xal_ext_obj_argv(string(), string(), string(), string(), string(), string()) -> xal_strlist().
xal_ext_obj_argv(CompBin, Target, TcMode, InFlag, InVal, OutObj) ->
    IsIos = ((Target =:= "aarch64-apple-ios") orelse (Target =:= "aarch64-apple-ios-sim")),
    B0 = ([CompBin, "--call", "xa-compile-air-obj-cli", "--", "--target", Target] ++ case al_truthy(IsIos) of
    true -> ["--lib", "--out-obj", OutObj];
    false -> ["--out-obj", OutObj]
end),
    B1 = case al_truthy(xal_o2_mode_p(TcMode)) of
        true -> (B0 ++ ["-O2"]);
        false -> (B0 ++ ["-O1"])
    end,
    B2 = case (string_find(TcMode, "strict", 0) >= 0) of
        true -> (B1 ++ ["--strict-types"]);
        false -> case (string_find(TcMode, "notc", 0) >= 0) of
            true -> (B1 ++ ["--no-typecheck"]);
            false -> B1
        end
    end,
    B3 = case (string_find(TcMode, "verify-ir", 0) >= 0) of
        true -> (B2 ++ ["--verify-ir"]);
        false -> B2
    end,
    B4 = case (string_find(TcMode, "+fp-contract=fast", 0) >= 0) of
        true -> (B3 ++ ["--fp-contract=fast"]);
        false -> B3
    end,
    Lse = case al_truthy(IsIos) of
        true -> xal_a64_lse_dd_flag(TcMode);
        false -> nil
    end,
    Dp = case al_truthy(IsIos) of
        true -> xal_a64_dp_dd_flag(TcMode);
        false -> nil
    end,
    B5 = case al_truthy(Lse) of
        true -> (B4 ++ [Lse]);
        false -> B4
    end,
    B6 = case al_truthy(Dp) of
        true -> (B5 ++ [Dp]);
        false -> B5
    end,
    (B6 ++ [InFlag, InVal]).

%% Compile or reuse the cached iOS Mach-O `.o` or Win64 COFF `.obj` using the verified compiler snapshot and
%% TOCTOU-free staged source copies, with key-bound SHA-256 verification and mode-0600 atomic cache publication.
% local
% !caps: (!io !fs !exec !try)
% -spec xal_ext_ensure_obj(string(), list(integer()), list(), xal_strlist(), any(), list(), string(), string()) -> any().
xal_ext_ensure_obj(Target, TopoIdxs, Fvec, OrdHashes, SrcMap, Compiler, TcMode, CacheDir) ->
    IsWin = (Target =:= "x86_64-pc-windows-msvc"),
    CompKey = al_at(Compiler, 1),
    Okey = xal_hash16_multi(["ext-obj-v1" | [CompKey | [Target | al_cons(TcMode, OrdHashes)]]]),
    Pfx = case al_truthy(IsWin) of
        true -> "coff_";
        false -> "ios_"
    end,
    Ext = case al_truthy(IsWin) of
        true -> ".obj";
        false -> ".o"
    end,
    Dom = case al_truthy(IsWin) of
        true -> "COFF-OBJ-V1\n";
        false -> "IOS-OBJ-V1\n"
    end,
    ObjPath = xal_path_join(CacheDir, (Pfx ++ Okey ++ Ext)),
    ShaPath = xal_path_join(CacheDir, (Pfx ++ Okey ++ ".sha256")),
    CObj = xal_read_input(ObjPath),
    CSha = xal_read_input(ShaPath),
    ValidC = case is_list(CObj) of
        true ->
            case al_truthy(IsWin) of
                true -> xal_coff_x64_valid_p(CObj);
                false -> xal_macho_arm64_valid_p(CObj)
            end;
        false -> nil
    end,
    HitP = case al_truthy(ValidC) of
        true ->
            (is_list(CSha) andalso (xal_sha256_hex((Dom ++ Okey ++ "\n" ++ CObj)) =:= CSha));
        false -> nil
    end,
    case al_truthy(HitP) of
        true -> {values, ObjPath, CObj, true, nil};
        false ->
            Snap0 = al_at(Compiler, 0),
            CompBytes = al_vec_get_or(Compiler, 7, nil),
            CompBin = case (is_list(Snap0) andalso (al_len(Snap0) > 0)) of
                true -> Snap0;
                false -> case is_list(CompBytes) of
                    true -> xal_ensure_cached_compiler_snap(CacheDir, CompKey, CompBytes);
                    false -> nil
                end
            end,
            case (CompBin =:= nil orelse CompBin =:= []) of
                true -> {values, nil, nil, nil, ("Cannot materialize private compiler snapshot for " ++ Target ++ " build")};
                false ->
                    TmpTag = al_str(sys_time_ns()),
                    StageDir = (ObjPath ++ ".src." ++ TmpTag),
                    case (not al_truthy(sys_mkdir(StageDir))) of
                        true -> {values, nil, nil, nil, ("Cannot create private source staging directory: " ++ StageDir)};
                        false ->
                            {values, StagedPaths, Serr} = xal_macho_stage_srcs(TopoIdxs, Fvec, SrcMap, StageDir, 0, nil),
                            case al_truthy(Serr) of
                                true ->
                                    xal_macho_unlink_list(StagedPaths),
                                    xal_rm_empty_stage(StageDir),
                                    {values, nil, nil, nil, Serr};
                                false ->
                                    TmpObj = (ObjPath ++ ".tmp." ++ TmpTag),
                                    SingleP = ((is_list(StagedPaths) andalso StagedPaths =/= []) andalso al_null(al_cdr(StagedPaths))),
                                    TmpMan = case al_truthy(SingleP) of
                                        true -> nil;
                                        false -> (ObjPath ++ ".man." ++ TmpTag)
                                    end,
                                    _Wm = case al_truthy(TmpMan) of
                                        true -> bytes_write_file(bytes_concat(xal_macho_man_lines(StagedPaths, nil)), TmpMan, 384);
                                        false -> nil
                                    end,
                                    Argv = xal_ext_obj_argv(
                                        CompBin,
                                        Target,
                                        TcMode,
                                        case al_truthy(TmpMan) of
                                            true -> "--aln-manifest";
                                            false -> "--file"
                                        end,
                                        case TmpMan of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                al_car(StagedPaths)
                                        end,
                                        TmpObj
                                    ),
                                    Ex = sys_exec(Argv, ""),
                                    case al_truthy(TmpMan) of
                                        true -> sys_unlink(TmpMan);
                                        false -> nil
                                    end,
                                    xal_macho_unlink_list(StagedPaths),
                                    xal_rm_empty_stage(StageDir),
                                    case (not (al_car(Ex) =:= 0)) of
                                        true ->
                                            sys_unlink(TmpObj),
                                            {values, nil, nil, nil, (Target ++ " object compile failed: " ++ al_nth(2, Ex) ++ al_car(al_cdr(Ex)))};
                                        false ->
                                            Bs = xal_read_input(TmpObj),
                                            case (not (is_list(Bs) andalso
                                                al_truthy(case al_truthy(IsWin) of
                                                    true -> xal_coff_x64_valid_p(Bs);
                                                    false -> xal_macho_arm64_valid_p(Bs)
                                                end))) of
                                                true ->
                                                    sys_unlink(TmpObj),
                                                    {values, nil, nil, nil, ("Invalid object emitted for " ++ Target)};
                                                false ->
                                                    Dig = xal_sha256_hex((Dom ++ Okey ++ "\n" ++ Bs)),
                                                    TmpSha = (ShaPath ++ ".tmp." ++ TmpTag),
                                                    ChOk = (al_car(sys_exec(["/bin/chmod", "0600", TmpObj], "")) =:= 0),
                                                    PubOk = case al_truthy(ChOk) of
                                                        true ->
                                                            case al_truthy(bytes_write_file(Dig, TmpSha, 384)) of
                                                                true ->
                                                                    case al_truthy(sys_rename(TmpObj, ObjPath)) of
                                                                        true ->
                                                                            sys_rename(TmpSha, ShaPath);
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end,
                                                    case al_truthy(PubOk) of
                                                        true -> {values, ObjPath, Bs, nil, nil};
                                                        false ->
                                                            al_try(fun() -> sys_unlink(TmpObj) end),
                                                            al_try(fun() -> sys_unlink(TmpSha) end),
                                                            {values, nil, nil, nil, ("Cannot publish cached object: " ++ ObjPath)}
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Build deterministic JSON link plan sidecar for iOS, iOS-Sim, or Win64 cached static libraries.
% local
% -spec xal_ext_link_plan_json(string(), string(), string(), integer(), integer(), boolean()) -> string().
xal_ext_link_plan_json(Target, OutPath, ObjPath, ParseHits, ParseMisses, ObjHit) ->
    Cmd = case (Target =:= "aarch64-apple-ios") of
        true -> ["clang", "-arch", "arm64", "-mios-version-min=17.0", "-Wl,-dead_strip", OutPath];
        false -> case (Target =:= "aarch64-apple-ios-sim") of
            true -> ["clang", "-arch", "arm64", "-mios-simulator-version-min=17.0", "-Wl,-dead_strip", OutPath];
            false -> [
                "lld-link",
                "/nologo",
                "/subsystem:console",
                OutPath,
                "kernel32.lib",
                "ws2_32.lib",
                "bcrypt.lib",
                "libcmt.lib"
            ]
        end
    end,
    bytes_concat(
        [
            "{\n",
            "  \"target\": ",
            xal_json_str(Target),
            ",\n",
            "  \"archive\": ",
            xal_json_str(OutPath),
            ",\n",
            "  \"object\": ",
            xal_json_str(ObjPath),
            ",\n",
            "  \"link_cmd\": ",
            xal_macho_json_arr(Cmd, nil),
            ",\n",
            "  \"mod_parse_hits\": ",
            al_str(ParseHits),
            ",\n",
            "  \"mod_parse_misses\": ",
            al_str(ParseMisses),
            ",\n",
            "  \"obj_hit\": ",
            case al_truthy(ObjHit) of
                true -> "true";
                false -> "false"
            end,
            "\n",
            "}\n"
        ]
    ).

%% Incremental cached static-library builder for `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `x86_64-pc-windows-msvc`.
%% Emits an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` (iOS/iOS-sim, `--lib`) or standard COFF `.lib` (Win64).
% !caps: (!io !fs !exec !actors !try)
% -spec xal_build_ext_target_manifest(string(), string(), string(), list(), string(), xal_intpair(), integer()) -> any().
xal_build_ext_target_manifest(Target, ManifestPath, OutPath, Compiler, CacheDir, WbPair, TTot0) ->
    Nw = case (al_car(WbPair) =< 0) of
        true -> 4;
        false -> al_car(WbPair)
    end,
    CompKey = al_at(Compiler, 1),
    CompilerLabel = al_at(Compiler, 2),
    KeyPath = al_vec_get_or(Compiler, 5, nil),
    StagingDir = al_vec_get_or(Compiler, 6, nil),
    StageInfo = al_vec_get_or(Compiler, 8, nil),
    PreUpaths = al_vec_get_or(Compiler, 9, nil),
    TcMode = al_vec_get_or(Compiler, 10, ""),
    AcrM = xal_acr_mode_of(TcMode),
    IsWin = (Target =:= "x86_64-pc-windows-msvc"),
    TScan0 = sys_time_ns(),
    case (not (AcrM =:= "")) of
        true ->
            xal_fail_staged(
                StageInfo,
                ("--acr / --acr-coop is not supported on --target " ++ Target ++ " in alien-link")
            );
        false ->
            {values, UserPaths, Merr} = case al_truthy(PreUpaths) of
                true -> {values, PreUpaths, nil};
                false -> xal_read_manifest(ManifestPath)
            end,
            case al_truthy(Merr) of
                true -> xal_fail_staged(StageInfo, Merr);
                false ->
                    PlanP = (OutPath ++ case al_truthy(IsWin) of
    true -> ".win64-link.json";
    false -> ".ios-link.json"
end),
                    PlanErr = xal_macho_plan_safe_err(
                        PlanP,
                        CacheDir,
                        KeyPath,
                        StagingDir,
                        CompilerLabel,
                        ManifestPath,
                        UserPaths
                    ),
                    case al_truthy(PlanErr) of
                        true -> xal_fail_staged(StageInfo, PlanErr);
                        false ->
                            {values, Fstats, SrcMap, Ferr} = xal_hash_all_sources_with_srcs(UserPaths, Nw),
                            case al_truthy(Ferr) of
                                true -> xal_fail_staged(StageInfo, Ferr);
                                false ->
                                    Fvec = al_apply(vec, Fstats),
                                    NUser = al_len(Fvec),
                                    {values, Metas, ModOwner, ParseHits, ParseMisses} = xal_macho_load_metas_loop(0, NUser, Fvec, SrcMap, CompKey, CacheDir, nil, #{}, 0, 0),
                                    ScanNs = al_wrap((sys_time_ns() - TScan0)),
                                    TComp0 = sys_time_ns(),
                                    TopoIdxs = xal_macho_topo_all(0, NUser, Metas, ModOwner, #{}, nil),
                                    OrdHashes = xal_macho_idx_field(TopoIdxs, Fvec, 4, nil),
                                    {values, ObjPath, ObjBytes, ObjHit, Oerr} = xal_ext_ensure_obj(Target, TopoIdxs, Fvec, OrdHashes, SrcMap, Compiler, TcMode, CacheDir),
                                    case al_truthy(Oerr) of
                                        true -> xal_fail_staged(StageInfo, Oerr);
                                        false ->
                                            CompNs = al_wrap((sys_time_ns() - TComp0)),
                                            TLnk0 = sys_time_ns(),
                                            ArBytes = case al_truthy(IsWin) of
                                                true -> xal_coff_lib_pack("app.obj", ObjBytes);
                                                false -> xal_bsd_ar_pack("app.o", ObjBytes)
                                            end,
                                            PlanJson = xal_ext_link_plan_json(Target, OutPath, ObjPath, ParseHits, ParseMisses, ObjHit),
                                            LinkErr = xal_macho_publish_pair(OutPath, ArBytes, PlanP, PlanJson, StageInfo),
                                            case al_truthy(LinkErr) of
                                                true -> xal_fail_staged(StageInfo, LinkErr);
                                                false ->
                                                    LnkNs = al_wrap((sys_time_ns() - TLnk0)),
                                                    TotNs = al_wrap((sys_time_ns() - TTot0)),
                                                    OutBs = case xal_read_input(OutPath) of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            ""
                                                    end,
                                                    OutSz = al_len(OutBs),
                                                    xal_cleanup_stage_info(StageInfo),
                                                    {values, al_vec([
    OutPath,
    ManifestPath,
    CompilerLabel,
    CacheDir,
    NUser,
    NUser,
    nil,
    ParseHits,
    ParseMisses,
    ParseHits,
    ParseMisses,
    ObjHit,
    nil,
    al_wrap(al_div(al_wrap((ScanNs + 50000)), 100000)),
    al_wrap(al_div(al_wrap((CompNs + 50000)), 100000)),
    0,
    al_wrap(al_div(al_wrap((LnkNs + 50000)), 100000)),
    al_wrap(al_div(al_wrap((TotNs + 50000)), 100000)),
    OutSz,
    al_len(ObjBytes),
    0,
    0,
    0,
    0,
    0,
    Target,
    PlanP
]), nil}
                                            end
                                    end
                            end
                    end
            end
    end.

%% True when `tc-mode` carries the `-g` / `--debug-info` (`+dbg`) flag.
% -spec xal_dbg_mode_p(string()) -> boolean().
xal_dbg_mode_p(TcMode) ->
    (string_find(TcMode, "+dbg", 0) >= 0).

%% Convert one lowercase/uppercase hex ASCII byte to 0..15, or -1 if invalid.
% local
% -spec xal_dbg_hex_val(integer()) -> integer().
xal_dbg_hex_val(C) ->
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

%% Decode a hex-encoded byte string `s` from `i` to `n`.
% local
% -spec xal_dbg_hex_decode(string(), integer(), integer(), xal_strlist()) -> string().
xal_dbg_hex_decode(S, I, N, Acc) ->
    case (al_wrap((I + 1)) >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Hi = xal_dbg_hex_val(al_at(S, I)),
            Lo = xal_dbg_hex_val(al_at(S, al_wrap((I + 1)))),
            case ((Hi < 0) orelse (Lo < 0)) of
                true -> bytes_concat(lists:reverse(Acc));
                false -> xal_dbg_hex_decode(S, al_wrap((I + 2)), N, al_cons(bytes_byte((al_wrap((Hi bsl 4)) bor Lo)), Acc))
            end
    end.

%% Extract all `+dmap:<hex>` `--debug-prefix-map` `(old . new)` pairs from `tc-mode` in CLI order.
% local
% -spec xal_dbg_extract_maps(string(), integer(), list(xal_strpair())) -> list(xal_strpair()).
xal_dbg_extract_maps(TcMode, Pos, Acc) ->
    Hit = string_find(TcMode, "+dmap:", Pos),
    case (Hit < 0) of
        true -> lists:reverse(Acc);
        false ->
            Hs = al_wrap((Hit + 6)),
            Nxt = string_find(TcMode, "+", Hs),
            He = case (Nxt < 0) of
                true -> al_len(TcMode);
                false -> Nxt
            end,
            Raw = xal_dbg_hex_decode(al_sub(TcMode, Hs, He), 0, al_wrap((He - Hs)), nil),
            Eqp = string_find(Raw, "=", 0),
            Acc2 = case (Eqp > 0) of
                true -> al_cons(al_cons(al_sub(Raw, 0, Eqp), al_sub(Raw, al_wrap((Eqp + 1)), al_len(Raw))), Acc);
                false -> Acc
            end,
            xal_dbg_extract_maps(TcMode, He, Acc2)
    end.

%% Format `s` as an Alien double-quoted string literal escaping `\`, `"`, `\n`, `\r`, `\t` and dropping raw controls.
% local
% -spec xal_dbg_lisp_str_loop(string(), integer(), integer(), xal_strlist()) -> string().
xal_dbg_lisp_str_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> ("\"" ++ bytes_concat(lists:reverse(Acc)) ++ "\"");
        false ->
            C = al_at(S, I),
            xal_dbg_lisp_str_loop(
                S,
                al_wrap((I + 1)),
                N,
                case (C =:= 92) of
                    true -> al_cons("\\\\", Acc);
                    false -> case (C =:= 34) of
                        true -> al_cons("\\\"", Acc);
                        false -> case (C =:= 10) of
                            true -> al_cons("\\n", Acc);
                            false -> case (C =:= 13) of
                                true -> al_cons("\\r", Acc);
                                false -> case (C =:= 9) of
                                    true -> al_cons("\\t", Acc);
                                    false -> case ((C < 32) orelse (C =:= 127)) of
                                        true -> Acc;
                                        false -> al_cons(bytes_byte(C), Acc)
                                    end
                                end
                            end
                        end
                    end
                end
            )
    end.

%% Format a list of strings as an Alien string list literal `("a" "b" ...)`.
% local
% -spec xal_dbg_lisp_slist(xal_strlist(), xal_strlist()) -> string().
xal_dbg_lisp_slist(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ("(" ++ bytes_concat(lists:reverse(Acc)) ++ ")");
        false ->
            xal_dbg_lisp_slist(
                al_cdr(Xs),
                al_cons((case (Acc =:= nil orelse Acc =:= []) of
                    true -> "";
                    false -> " "
                end ++ xal_dbg_lisp_str_loop(al_car(Xs), 0, al_len(al_car(Xs)), nil)), Acc)
            )
    end.

%% Format a list of `(old . new)` pairs as an Alien alist literal `(("old" . "new") ...)`.
% local
% -spec xal_dbg_lisp_plist(list(xal_strpair()), xal_strlist()) -> string().
xal_dbg_lisp_plist(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> ("(" ++ bytes_concat(lists:reverse(Acc)) ++ ")");
        false ->
            P = al_car(Ps),
            xal_dbg_lisp_plist(
                al_cdr(Ps),
                al_cons((case (Acc =:= nil orelse Acc =:= []) of
                    true -> "";
                    false -> " "
                end ++ "(" ++ xal_dbg_lisp_str_loop(al_car(P), 0, al_len(al_car(P)), nil) ++ " . " ++ xal_dbg_lisp_str_loop(al_cdr(P), 0, al_len(al_cdr(P)), nil) ++ ")"), Acc)
            )
    end.

%% Resolve the current working directory via `pwd`, falling back to `"/"`.
% local
% !caps: (!exec !try)
% -spec xal_dbg_cwd() -> string().
xal_dbg_cwd() ->
    R = sys_exec(["pwd"], ""),
    O = al_car(al_cdr(R)),
    case ((al_car(R) =:= 0) andalso (al_len(O) > 1)) of
        true -> al_sub(O, 0, al_wrap((al_len(O) - 1)));
        false -> "/"
    end.

%% Make relative paths absolute against `cwd` while preserving manifest order.
% local
% -spec xal_dbg_abs_paths(string(), xal_strlist(), xal_strlist()) -> xal_strlist().
xal_dbg_abs_paths(Cwd, Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Ap = case ((al_len(P) > 0) andalso (al_at(P, 0) =:= 47)) of
                true -> P;
                false -> xal_path_join(Cwd, P)
            end,
            xal_dbg_abs_paths(Cwd, al_cdr(Ps), al_cons(Ap, Acc))
    end.

%% Collect source hashes from `fvec` in manifest order `0..n-1`.
% local
% -spec xal_dbg_ordered_hashes(list(), integer(), integer(), xal_strlist()) -> xal_strlist().
xal_dbg_ordered_hashes(Fvec, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xal_dbg_ordered_hashes(Fvec, al_wrap((I + 1)), N, al_cons(al_at(al_at(Fvec, I), 4), Acc))
    end.

%% True when `bs` begins with a valid 64-byte ELF header (`\x7fELF`).
% local
% -spec xal_dbg_elf_valid_p(any()) -> boolean().
xal_dbg_elf_valid_p(Bs) ->
    (is_list(Bs) andalso
        (al_len(Bs) >= 64) andalso
        (al_at(Bs, 0) =:= 127) andalso
        (al_at(Bs, 1) =:= 69) andalso
        (al_at(Bs, 2) =:= 76) andalso
        (al_at(Bs, 3) =:= 70)).

%% Build compiler argv for Linux ELF64 `-g` build using the verified compiler snapshot, placing compiler-side flags after `--`.
% local
% -spec xal_dbg_compile_argv(string(), string(), string(), string(), string(), string()) -> xal_strlist().
xal_dbg_compile_argv(CompBin, Target, TcMode, ManPath, OutElf, DbgSpec) ->
    IsA64 = (Target =:= "aarch64-linux"),
    O2 = xal_o2_mode_p(TcMode),
    Acr = xal_acr_mode_of(TcMode),
    Vir = xal_verify_ir_mode_p(TcMode),
    Plus = string_find(TcMode, "+", 0),
    Tcm = case (Plus < 0) of
        true -> TcMode;
        false -> al_sub(TcMode, 0, Plus)
    end,
    Entry = case (not (Acr =:= "")) of
        true -> case al_truthy(IsA64) of
            true -> "xa-acr-compile-a64-elf-opts";
            false -> "xa-acr-compile-elf-opts"
        end;
        false -> case al_truthy(Vir) of
            true -> "xa-compile-air-elf-verified";
            false -> case al_truthy(IsA64) of
                true -> "xa-compile-air-a64-elf-dbg";
                false -> "xa-compile-air-m4b-elf-dbg"
            end
        end
    end,
    ArgsS = case (not (Acr =:= "")) of
        true -> ("(" ++ case al_truthy(O2) of
    true -> "t ";
    false -> "nil "
end ++ case (Acr =:= "acr-coop") of
    true -> "nil ";
    false -> "t "
end ++ "nil \"all\" nil " ++ DbgSpec ++ ")");
        false -> case al_truthy(Vir) of
            true -> ("(\"all\" t nil t " ++ case al_truthy(O2) of
    true -> "t ";
    false -> "nil "
end ++ "nil nil " ++ case al_truthy(IsA64) of
    true -> "t ";
    false -> "nil "
end ++ DbgSpec ++ ")");
            false -> ("(\"all\" t nil t " ++ case al_truthy(O2) of
    true -> "t ";
    false -> "nil "
end ++ "nil nil " ++ DbgSpec ++ ")")
        end
    end,
    B0 = [CompBin, "--call", Entry, "--aln-manifest", ManPath, "--args", ArgsS, "--out-elf", OutElf],
    B1 = case (Tcm =:= "strict") of
        true -> (B0 ++ ["--strict-types"]);
        false -> case (Tcm =:= "notc") of
            true -> (B0 ++ ["--no-typecheck"]);
            false -> B0
        end
    end,
    Lse = case al_truthy(IsA64) of
        true -> xal_a64_lse_dd_flag(TcMode);
        false -> nil
    end,
    Dp = case al_truthy(IsA64) of
        true -> xal_a64_dp_dd_flag(TcMode);
        false -> nil
    end,
    Fpc = (string_find(TcMode, "+fp-contract=fast", 0) >= 0),
    Extra = (case al_truthy(Vir) of
    true -> ["--verify-ir"];
    false -> nil
end ++ (case al_truthy(Fpc) of
    true -> ["--fp-contract=fast"];
    false -> nil
end ++ (case al_truthy(Lse) of
    true -> [Lse];
    false -> nil
end ++ case al_truthy(Dp) of
    true -> [Dp];
    false -> nil
end))),
    case al_truthy(Extra) of
        true -> (B1 ++ al_cons("--", Extra));
        false -> B1
    end.

%% Re-verify every manifest source file still matches its pre-compile digest before publishing to the cache.
% local
% !caps: (!fs-ro !try)
% -spec xal_dbg_hashes_match_p(xal_strlist(), xal_strlist()) -> boolean().
xal_dbg_hashes_match_p(Ps, Hs) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> (Hs =:= nil orelse Hs =:= []);
        false -> case (Hs =:= nil orelse Hs =:= []) of
            true -> nil;
            false -> case al_null(xal_read_matching_source(al_car(Ps), al_car(Hs))) of
                true -> nil;
                false -> xal_dbg_hashes_match_p(al_cdr(Ps), al_cdr(Hs))
            end
        end
    end.

%% Read a little-endian unsigned 64-bit integer from `bs` at byte offset `off`.
% local
% -spec xal_dbg_rd_u64_le(string(), integer()) -> integer().
xal_dbg_rd_u64_le(Bs, Off) ->
    (al_at(Bs, Off) bor (al_wrap((al_at(Bs, al_wrap((Off + 1))) bsl 8)) bor (al_wrap((al_at(Bs, al_wrap((Off + 2))) bsl 16)) bor (al_wrap((al_at(Bs, al_wrap((Off + 3))) bsl 24)) bor (al_wrap((al_at(Bs, al_wrap((Off + 4))) bsl 32)) bor (al_wrap((al_at(Bs, al_wrap((Off + 5))) bsl 40)) bor (al_wrap((al_at(Bs, al_wrap((Off + 6))) bsl 48)) bor al_wrap((al_at(Bs, al_wrap((Off + 7))) bsl 56))))))))).

%% Encode a 64-bit integer as 8 little-endian bytes.
% local
% -spec xal_dbg_wr_u64_le(integer()) -> string().
xal_dbg_wr_u64_le(V) ->
    bytes_concat(
        [
            bytes_byte((V band 255)),
            bytes_byte(((V bsr 8) band 255)),
            bytes_byte(((V bsr 16) band 255)),
            bytes_byte(((V bsr 24) band 255)),
            bytes_byte(((V bsr 32) band 255)),
            bytes_byte(((V bsr 40) band 255)),
            bytes_byte(((V bsr 48) band 255)),
            bytes_byte(((V bsr 56) band 255))
        ]
    ).

%% Expand the RW `PT_LOAD` segment's `p_memsz` by `bss-size - 180224` when `--bss-size > 180224`.
% local
% -spec xal_dbg_patch_bss_size(string(), integer()) -> string() | nil.
xal_dbg_patch_bss_size(Bs, BssSize) ->
    case (BssSize =:= 180224) of
        true -> Bs;
        false -> case ((al_len(Bs) < 176) orelse
            (not (al_at(Bs, 120) =:= 1)) orelse
            (not (al_at(Bs, 121) =:= 0)) orelse
            (not (al_at(Bs, 122) =:= 0)) orelse
            (not (al_at(Bs, 123) =:= 0)) orelse
            (not (al_at(Bs, 124) =:= 6)) orelse
            (not (al_at(Bs, 125) =:= 0)) orelse
            (not (al_at(Bs, 126) =:= 0)) orelse
            (not (al_at(Bs, 127) =:= 0))) of
            true -> nil;
            false -> OldMemsz = xal_dbg_rd_u64_le(Bs, 160),
            NewMemsz = al_wrap((OldMemsz + al_wrap((BssSize - 180224)))),
            bytes_concat([al_sub(Bs, 0, 160), xal_dbg_wr_u64_le(NewMemsz), al_sub(Bs, 168, al_len(Bs))])
        end
    end.

%% Compile or reuse a content-addressed whole-program Linux ELF64 `-g` executable in `cache-dir` with key-bound SHA-256 verification.
% local
% !caps: (!io !fs !exec !try)
% -spec xal_dbg_ensure_elf(string(), xal_strlist(), xal_strlist(), list(), string(), integer(), string(), string()) -> any().
xal_dbg_ensure_elf(Target, AbsPaths, OrdHashes, Compiler, TcMode, BssSize, CacheDir, Cwd) ->
    CompKey = al_at(Compiler, 1),
    Dkey = xal_hash16_multi(["elf-dbg-v1" | [CompKey | [Target | [TcMode | [al_str(BssSize) | al_cons(Cwd, (AbsPaths ++ OrdHashes))]]]]]),
    ElfPath = xal_path_join(CacheDir, ("elfdbg_" ++ Dkey ++ ".elf")),
    ShaPath = xal_path_join(CacheDir, ("elfdbg_" ++ Dkey ++ ".sha256")),
    CElf = xal_read_input(ElfPath),
    CSha = xal_read_input(ShaPath),
    HitP = case al_truthy(xal_dbg_elf_valid_p(CElf)) of
        true ->
            (is_list(CSha) andalso (xal_sha256_hex(("ELF-DBG-V1\n" ++ Dkey ++ "\n" ++ CElf)) =:= CSha));
        false -> nil
    end,
    case al_truthy(HitP) of
        true -> {values, CElf, true, nil};
        false ->
            Snap0 = al_at(Compiler, 0),
            CompBytes = al_vec_get_or(Compiler, 7, nil),
            CompBin = case (is_list(Snap0) andalso (al_len(Snap0) > 0)) of
                true -> Snap0;
                false -> case is_list(CompBytes) of
                    true -> xal_ensure_cached_compiler_snap(CacheDir, CompKey, CompBytes);
                    false -> nil
                end
            end,
            case (CompBin =:= nil orelse CompBin =:= []) of
                true -> {values, nil, nil, "Cannot materialize private compiler snapshot for -g ELF64 build"};
                false ->
                    Tag = al_str(sys_time_ns()),
                    TmpMan = (ElfPath ++ ".man." ++ Tag),
                    TmpElf = (ElfPath ++ ".tmp." ++ Tag),
                    TmpSha = (ShaPath ++ ".tmp." ++ Tag),
                    Pmaps = xal_dbg_extract_maps(TcMode, 0, nil),
                    Dspec = ("(" ++ xal_dbg_lisp_str_loop(Cwd, 0, al_len(Cwd), nil) ++ " " ++ xal_dbg_lisp_slist(lists:reverse(AbsPaths), nil) ++ " () " ++ xal_dbg_lisp_plist(Pmaps, nil) ++ " nil)"),
                    WmOk = bytes_write_file(bytes_concat(xal_macho_man_lines(AbsPaths, nil)), TmpMan, 384),
                    case (not al_truthy(WmOk)) of
                        true ->
                            al_try(fun() -> sys_unlink(TmpMan) end),
                            {values, nil, nil, "Cannot write temporary manifest for -g ELF64 build"};
                        false ->
                            Ex = sys_exec(xal_dbg_compile_argv(CompBin, Target, TcMode, TmpMan, TmpElf, Dspec), ""),
                            al_try(fun() -> sys_unlink(TmpMan) end),
                            case (not (al_car(Ex) =:= 0)) of
                                true -> al_try(fun() -> sys_unlink(TmpElf) end),
                                {values, nil, nil, ("-g ELF64 compile failed: " ++ al_nth(2, Ex) ++ al_car(al_cdr(Ex)))};
                                false -> case (not al_truthy(xal_dbg_hashes_match_p(AbsPaths, OrdHashes))) of
                                    true -> al_try(fun() -> sys_unlink(TmpElf) end),
                                    {values, nil, nil, "Source changed during -g ELF64 build"};
                                    false -> Bs0 = xal_read_input(TmpElf),
                                    case (not al_truthy(xal_dbg_elf_valid_p(Bs0))) of
                                        true ->
                                            al_try(fun() -> sys_unlink(TmpElf) end),
                                            {values, nil, nil, "Invalid ELF64 binary emitted for -g build"};
                                        false ->
                                            Bs = xal_dbg_patch_bss_size(Bs0, BssSize),
                                            case (Bs =:= nil orelse Bs =:= []) of
                                                true ->
                                                    al_try(fun() -> sys_unlink(TmpElf) end),
                                                    {values, nil, nil, "Cannot patch RW PT_LOAD p_memsz for --bss-size in -g ELF64"};
                                                false ->
                                                    WroteP = case (BssSize =:= 180224) of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            bytes_write_file(Bs, TmpElf, 384)
                                                    end,
                                                    Dig = xal_sha256_hex(("ELF-DBG-V1\n" ++ Dkey ++ "\n" ++ Bs)),
                                                    ChOk = case al_truthy(WroteP) of
                                                        true ->
                                                            (al_car(sys_exec(["/bin/chmod", "0600", TmpElf], "")) =:= 0);
                                                        false -> nil
                                                    end,
                                                    PubOk = case al_truthy(ChOk) of
                                                        true ->
                                                            case al_truthy(bytes_write_file(Dig, TmpSha, 384)) of
                                                                true ->
                                                                    case al_truthy(sys_rename(TmpElf, ElfPath)) of
                                                                        true ->
                                                                            sys_rename(TmpSha, ShaPath);
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end,
                                                    case al_truthy(PubOk) of
                                                        true -> {values, Bs, nil, nil};
                                                        false ->
                                                            al_try(fun() -> sys_unlink(TmpElf) end),
                                                            al_try(fun() -> sys_unlink(TmpSha) end),
                                                            {values, nil, nil, ("Cannot publish cached -g ELF64 binary: " ++ ElfPath)}
                                                    end
                                            end
                                    end
                                end
                            end
                    end
            end
    end.

%% Whole-program cached Linux ELF64 `-g` builder preserving full DWARF sections across all manifest modules.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_build_linux_dbg_manifest(string(), string(), string(), list(), string(), xal_intpair(), integer()) -> any().
xal_build_linux_dbg_manifest(Target, ManifestPath, OutElf, Compiler, CacheDir, WbPair, TTot0) ->
    Nw = case (al_car(WbPair) =< 0) of
        true -> 4;
        false -> al_car(WbPair)
    end,
    BssSize = al_cdr(WbPair),
    CompilerLabel = al_at(Compiler, 2),
    KeyPath = al_vec_get_or(Compiler, 5, nil),
    StagingDir = al_vec_get_or(Compiler, 6, nil),
    StageInfo = al_vec_get_or(Compiler, 8, nil),
    PreUpaths = al_vec_get_or(Compiler, 9, nil),
    TcMode = al_vec_get_or(Compiler, 10, ""),
    TScan0 = sys_time_ns(),
    PlanPath = xal_path_join(CacheDir, xal_plan_file_name_for(Target)),
    case (BssSize < 180224) of
        true ->
            xal_fail_staged(
                StageInfo,
                "--bss-size < 180224 is not supported with -g (minimum runtime BSS is 180224)"
            );
        false ->
            xal_let_chain(
                xal_fail_staged(StageInfo),
                (bind_ok(calias(cerr), xal_output_cache_alias(OutElf, CacheDir, KeyPath, PlanPath, StagingDir)))(fail_if(calias), begin
                    {values, UserPaths, Merr} = case al_truthy(PreUpaths) of
                        true -> {values, PreUpaths, nil};
                        false -> xal_read_manifest(ManifestPath)
                    end,
                    nil
                end, begin
                    {values, Alias, AliasErr} = case ((not al_truthy(merr)) andalso (PreUpaths =:= nil orelse PreUpaths =:= [])) of
                        true -> xal_output_input_alias(OutElf, [CompilerLabel | al_cons(ManifestPath, 'user-paths')]);
                        false -> {values, nil, nil}
                    end,
                    nil
                end, fail_if(merr), fail_if('alias-err'), fail_when(alias, ("XAO output aliases a build input: " ++ alias)), bind_ok(fstats('src-map', ferr), xal_hash_all_sources_with_srcs('user-paths', Nw))),
                begin
                    DupErr = xal_manifest_dup_err_with_srcs('user-paths', Nw, 'src-map'),
                    case is_list(DupErr) of
                        true -> xal_fail_staged(StageInfo, DupErr);
                        false ->
                            Fvec = al_apply(vec, fstats),
                            NUser = al_len(Fvec),
                            Cwd = xal_dbg_cwd(),
                            AbsPaths = xal_dbg_abs_paths(Cwd, 'user-paths', nil),
                            OrdHashes = xal_dbg_ordered_hashes(Fvec, 0, NUser, nil),
                            ScanNs = al_wrap((sys_time_ns() - TScan0)),
                            TComp0 = sys_time_ns(),
                            {values, ElfBytes, HitP, Cerr2} = xal_dbg_ensure_elf(Target, AbsPaths, OrdHashes, Compiler, TcMode, BssSize, CacheDir, Cwd),
                            case al_truthy(Cerr2) of
                                true -> xal_fail_staged(StageInfo, Cerr2);
                                false ->
                                    CompNs = al_wrap((sys_time_ns() - TComp0)),
                                    TLnk0 = sys_time_ns(),
                                    case (not al_truthy(xal_publish_elf_with_stage(ElfBytes, OutElf, StageInfo))) of
                                        true -> xal_fail_staged(StageInfo, ("Failed to publish -g ELF64 atomically to " ++ OutElf));
                                        false ->
                                            LnkNs = al_wrap((sys_time_ns() - TLnk0)),
                                            TotNs = al_wrap((sys_time_ns() - TTot0)),
                                            Hits = case al_truthy(HitP) of
                                                true -> 1;
                                                false -> 0
                                            end,
                                            Misses = case al_truthy(HitP) of
                                                true -> 0;
                                                false -> 1
                                            end,
                                            xal_cleanup_stage_info(StageInfo),
                                            {values, al_vec([
                    OutElf,
                    ManifestPath,
                    CompilerLabel,
                    CacheDir,
                    NUser,
                    NUser,
                    true,
                    Hits,
                    Misses,
                    Hits,
                    Misses,
                    HitP,
                    true,
                    al_wrap(al_div(al_wrap((ScanNs + 50000)), 100000)),
                    al_wrap(al_div(al_wrap((CompNs + 50000)), 100000)),
                    0,
                    al_wrap(al_div(al_wrap((LnkNs + 50000)), 100000)),
                    al_wrap(al_div(al_wrap((TotNs + 50000)), 100000)),
                    al_len(ElfBytes),
                    0,
                    0,
                    0,
                    0,
                    0,
                    0,
                    "linux-dbg-elf",
                    Target
                ]), nil}
                                    end
                            end
                    end
                end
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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

