% [Alien pure view (erlang) | 179 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xar_go_tabs_loop/2, xar_go_indent/1, xar_go_hex_byte/1, xar_go_esc_ascii/1, xar_go_escape_str_loop/5, xar_go_escape_str/1, xar_go_fix_utf8_loop/5, xar_go_fix_utf8/1, xar_go_kw_map/0, xar_go_helper_names/0, xar_go_internal_names/0, xar_go_san_special/1, xar_go_san_loop/5, xar_go_all_under_p/3, xar_go_fix_head/2, xar_go_fmt_mod_segs/3, xar_go_fmt_mod_path/2, xar_go_sanitize_ident_base/2, xar_go_sanitize_ident/2, xar_go_pascal_ident/2, xar_go_ucfirst/1, xar_go_field_name/2, xar_go_user_defs_loop/2, xar_go_mangle_bases_and_map/4, xar_go_mangle_assign2/8, xar_go_build_mangle/2, xar_go_stbl_kw/1, xar_go_detect_sole_mod/1, xar_go_last_dot_seg/1, xar_go_pkg_clean_loop/4, xar_go_pkg_name/2, xar_go_sole_mod_p/2, xar_go_mod_flat_segs/3, xar_go_mod_flat_pfx/2, xar_go_mod_pascal_segs/3, xar_go_mod_pascal_pfx/2, xar_go_env_empty/1, xar_go_env_alloc/2, xar_go_env_alloc_wild/2, xar_go_lookup_pascal/4, xar_go_env_lookup/3, xar_go_add_used_idents/3, xar_go_env_apply_import/3, xar_go_collect_mod_flat_defs/5, xar_go_collect_top_defs/5, xar_go_seed_def_names/5, xar_go_env_seed_top_defs/3, xar_go_render_type_list/6, xar_go_render_type_tp/5, xar_go_render_type/4, xar_go_render_ret_type_tp/5, xar_go_render_ret_type/4, xar_go_multi_ret_ty_p/1, xar_go_any_tuple/2, xar_go_expr_values_arity/1, xar_go_body_values_arity/1, xar_go_int_lit/1, xar_go_f64_lit/1, xar_go_num_lit/1, xar_go_fold_cons/2, xar_go_render_quote_list/2, xar_go_render_quote/1, xar_go_render_qq_list/5, xar_go_render_qq/4, xar_go_wrap_recv/1, xar_go_render_cond_list/4, xar_go_render_cond/3, xar_go_render_andor/4, xar_go_infix_op/1, xar_go_cmp_op_p/1, xar_go_render_cmp_chain/3, xar_go_render_infix_raw/4, xar_go_render_infix/4, xar_go_render_expr_list/4, xar_go_render_map_pairs/2, xar_go_render_map_expr/3, xar_go_struct_lit_fields/4, xar_go_adt_vname/4, xar_go_extract_targs/2, xar_go_render_adt_lit_ty/5, xar_go_render_adt_lit/4, xar_go_render_call_args/5, xar_go_special_head_p/1, xar_go_compound_form_p/1, xar_go_render_iife/3, xar_go_render_lambda_expr/4, xar_go_render_ret_expr/3, xar_go_render_user_call/4, xar_go_render_builtin_expr/3, xar_go_render_expr/3, xar_go_pat_or/5, xar_go_pat_list/4, xar_go_pat_vec/7, xar_go_scrut_is_struct_p/3, xar_go_single_adt_p/3, xar_go_pat_struct_fields/9, xar_go_pat_struct_name/5, xar_go_pat_struct/6, xar_go_pat_quote_eq/2, xar_go_pat_cond/4, xar_go_pat_collect_list_binds/5, xar_go_pat_collect_vec_binds/6, xar_go_pat_collect_struct_binds/9, xar_go_pat_collect_binds/5, xar_go_pat_struct_fields_direct/6, xar_go_pat_collect_struct_binds_direct/6, xar_go_match_struct_pat_info/4, xar_go_emit_pat_binds/4, xar_go_guard_bind_stmts/3, xar_go_render_guard_with_binds/4, xar_go_emit_nil_fallback/3, xar_go_render_ret_match_or_guarded/14, xar_go_render_ret_match_clauses/9, xar_go_render_match_or_guarded/14, xar_go_render_match_clauses/10, xar_go_call_stmt_p/1, xar_go_emit_ret_str/4, xar_go_emit_pass/3, xar_go_emit_let_line/5, xar_go_let_prep_loop/5, xar_go_emit_let_bnds/3, xar_go_letstar_emit_loop/5, xar_go_mvlet_bind_loop/4, xar_go_emit_mvlet/5, xar_go_render_if_chain/10, xar_go_render_cond_chain/8, xar_go_switch_keys_list/2, xar_go_render_switch_clauses/8, xar_go_render_case_stmt/7, xar_go_render_match_stmt/7, xar_go_render_recv_match_stmt/6, xar_go_render_stmts/7, xar_go_bind_params_loop/8, xar_go_bind_params/4, xar_go_record_param_types/3, xar_go_fmt_params/4, xar_go_render_contract_asserts/5, xar_go_render_contract_comments/5, xar_go_render_defun_env/4, xar_go_pascal_tparams/3, xar_go_fmt_tparams_decl/2, xar_go_trait_name/3, xar_go_bound_str/5, xar_go_tparams_decl_b/5, xar_go_sig_params/6, xar_go_sig_args/3, xar_go_trait_methods/6, xar_go_render_trait_env/3, xar_go_mod_fn_name/4, xar_go_impl_methods/7, xar_go_any_params/3, xar_go_assert_args/6, xar_go_forwarder_clauses/8, xar_go_common_ret_type/6, xar_go_trait_forwarders/8, xar_go_render_impl_env/3, xar_go_render_impl_bodies/4, xar_go_fmt_tparams_use/1, xar_go_prep_struct_fields/10, xar_go_struct_field_lines/3, xar_go_ctor_params/3, xar_go_ctor_inits/3, xar_go_render_defstruct_env/3, xar_go_render_data_variants/9, xar_go_render_data_env/3, xar_go_render_type_alias_env/3, xar_go_render_import/2, xar_go_render_module_env/6, xar_go_render_top_form/7, xar_go_render_top_loop/8, xar_go_prelude_code/1, xar_go_render_prelude/1, xar_go_render_banner/2, xar_go_extract_param_tys/3, xar_go_prescan_data_variants/9, xar_go_prescan_extras/4, xar_render_go_program_full/4, xar_render_go_program/3, xar_render_go_program_src/3]).

%% Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache.
xar_go_tabs_loop(N, Acc) ->
    case (N =< 0) of
        true -> bytes_concat(Acc);
        false -> case (N >= 4) of
            true -> xar_go_tabs_loop(al_wrap((N - 4)), al_cons("\t\t\t\t", Acc));
            false -> xar_go_tabs_loop(al_wrap((N - 1)), al_cons("\t", Acc))
        end
    end.

%% Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6.
xar_go_indent(Lvl) ->
    case Lvl of
        0 -> "";
        1 -> "\t";
        2 -> "\t\t";
        3 -> "\t\t\t";
        4 -> "\t\t\t\t";
        5 -> "\t\t\t\t\t";
        6 -> "\t\t\t\t\t\t";
        _ -> xar_go_tabs_loop(Lvl, nil)
    end.

%% Format a byte as a two-digit Go `\xNN` escape for ASCII control bytes or invalid UTF-8 sequences.
xar_go_hex_byte(Cc) ->
    ("\\x" ++ xar_hex_nibble(((Cc bsr 4) band 15)) ++ xar_hex_nibble((Cc band 15))).

%% Map ASCII control characters, quotes, and backslashes to canonical Go double-quoted string escapes.
xar_go_esc_ascii(Cc) ->
    case Cc of
        10 -> "\\n";
        13 -> "\\r";
        9 -> "\\t";
        34 -> "\\\"";
        92 -> "\\\\";
        _ -> xar_go_hex_byte(Cc)
    end.

%% Go double-quoted string literal: valid UTF-8 passes verbatim, ASCII ctrl/quote/backslash
%% and any non-UTF-8 raw byte are escaped as \n/\r/\t/\"/\\/\xNN (100% lossless in Go).
xar_go_escape_str_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            bytes_concat(al_cons("\"", lists:reverse(al_cons("\"", Acc2))));
        false ->
            Cc = al_at(S, I),
            case (Cc < 128) of
                true ->
                    case ((Cc =:= 34) orelse (Cc =:= 92) orelse (Cc < 32) orelse (Cc =:= 127)) of
                        true ->
                            Acc2_1 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xar_go_escape_str_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                al_wrap((I + 1)),
                                al_cons(xar_go_esc_ascii(Cc), Acc2_1)
                            );
                        false -> xar_go_escape_str_loop(S, al_wrap((I + 1)), N, Seg, Acc)
                    end;
                false ->
                    K = xar_utf8_seq_len(S, I, N),
                    case (K > 0) of
                        true -> xar_go_escape_str_loop(S, al_wrap((I + K)), N, Seg, Acc);
                        false ->
                            Acc2_2 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xar_go_escape_str_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                al_wrap((I + 1)),
                                al_cons(xar_go_hex_byte(Cc), Acc2_2)
                            )
                    end
            end
    end.

%% Wrap a byte string in a lossless Go double-quoted literal, preserving valid UTF-8 and escaping raw bytes.
xar_go_escape_str(S) ->
    xar_go_escape_str_loop(S, 0, al_len(S), 0, nil).

%% Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
%% (including comments/docblocks/annotations).
xar_go_fix_utf8_loop(S, I, N, Seg, Acc) ->
    case (I >= N) of
        true ->
            bytes_concat(
                lists:reverse(case (N > Seg) of
                    true -> al_cons(al_sub(S, Seg, N), Acc);
                    false -> Acc
                end)
            );
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 0) of
                true -> xar_go_fix_utf8_loop(
                    S,
                    al_wrap((I + 1)),
                    N,
                    al_wrap((I + 1)),
                    al_cons("?", case (I > Seg) of
                        true -> al_cons(al_sub(S, Seg, I), Acc);
                        false -> Acc
                    end)
                );
                false -> case (Cc < 128) of
                    true -> xar_go_fix_utf8_loop(S, al_wrap((I + 1)), N, Seg, Acc);
                    false -> K = xar_utf8_seq_len(S, I, N),
                    case (K > 0) of
                        true -> xar_go_fix_utf8_loop(S, al_wrap((I + K)), N, Seg, Acc);
                        false ->
                            xar_go_fix_utf8_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                al_wrap((I + 1)),
                                al_cons("?", case (I > Seg) of
                                    true -> al_cons(al_sub(S, Seg, I), Acc);
                                    false -> Acc
                                end)
                            )
                    end
                end
            end
    end.

%% Replace NUL and invalid UTF-8 bytes in rendered Go output with `?` so `gofmt` accepts comments and annotations.
xar_go_fix_utf8(S) ->
    xar_go_fix_utf8_loop(S, 0, al_len(S), 0, nil).

%% Return the set of Go reserved keywords that mangled identifiers must avoid colliding with.
% -spec xar_go_kw_map() -> map().
xar_go_kw_map() ->
    xar_list_to_set(
        [
            "break",
            "case",
            "chan",
            "const",
            "continue",
            "default",
            "defer",
            "else",
            "fallthrough",
            "for",
            "func",
            "go",
            "goto",
            "if",
            "import",
            "interface",
            "map",
            "package",
            "range",
            "return",
            "select",
            "struct",
            "switch",
            "type",
            "var"
        ]
    ).

%% List all `al*` runtime helper functions that the selective Go prelude can emit on demand.
% -spec xar_go_helper_names() -> xar_strlist().
xar_go_helper_names() ->
    [
        "alSym",
        "alTruthy",
        "alAnd",
        "alOr",
        "alEq",
        "alEqual",
        "alDiv",
        "alMod",
        "alWrap",
        "alShl",
        "alShr",
        "alAt",
        "alVecRef",
        "alVecGetOr",
        "alVecFromList",
        "alVecSum",
        "alLen",
        "alSub",
        "alInt",
        "alStr",
        "alCat",
        "alCons",
        "alHead",
        "alListHeadOr",
        "alTail",
        "alIsPair",
        "alIsVec",
        "alList",
        "alGet",
        "alMapGetOr",
        "alPut",
        "alHas",
        "alDel",
        "alApply",
        "alAssert",
        "alBigInt",
        "alNaN",
        "alInf",
        "alCatchReturn",
        "alReturnVal",
        "alFuture",
        "alForce",
        "alRecv",
        "alRecvTimeout",
        "alQuasiquote",
        "alUnquote",
        "alUnquoteSplice",
        "alValues"
    ].

%% Return Go predeclared types, constants, builtins, and renderer helpers that user definitions must not shadow.
% -spec xar_go_internal_names() -> xar_strset().
xar_go_internal_names() ->
    xar_list_to_set(
        xar_append_fast(
            [
                "AlSym",
                "AlPid",
                "AlPair",
                "any",
                "bool",
                "byte",
                "comparable",
                "complex64",
                "complex128",
                "error",
                "float32",
                "float64",
                "int",
                "int8",
                "int16",
                "int32",
                "int64",
                "rune",
                "string",
                "uint",
                "uint8",
                "uint16",
                "uint32",
                "uint64",
                "uintptr",
                "true",
                "false",
                "iota",
                "nil",
                "append",
                "cap",
                "clear",
                "close",
                "complex",
                "copy",
                "delete",
                "imag",
                "len",
                "make",
                "max",
                "min",
                "new",
                "panic",
                "print",
                "println",
                "real",
                "recover"
            ],
            xar_go_helper_names()
        )
    ).

%% Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers.
xar_go_san_special(Cc) ->
    case Cc of
        63 -> "P";
        33 -> "Bang";
        35 -> "Hash";
        43 -> "Plus";
        42 -> "Star";
        47 -> "Div";
        60 -> "Lt";
        62 -> "Gt";
        61 -> "Eq";
        46 -> "Dot";
        58 -> "_";
        _ -> "_"
    end.

%% Convert raw Alien symbol bytes into lowerCamelCase Go identifier chunks, translating `->` to `to`/`To`.
xar_go_san_loop(S, I, N, CapNext, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                true -> Tok = case (Acc =:= nil orelse Acc =:= []) of
                    true -> "to";
                    false -> "To"
                end,
                xar_go_san_loop(S, al_wrap((I + 2)), N, true, al_cons(Tok, Acc));
                false -> case (Cc =:= 45) of
                    true -> xar_go_san_loop(
                        S,
                        al_wrap((I + 1)),
                        N,
                        (not (Acc =:= nil orelse Acc =:= [])),
                        case (Acc =:= nil orelse Acc =:= []) of
                            true -> al_cons("_", Acc);
                            false -> Acc
                        end
                    );
                    false -> case al_truthy(xar_is_alnum_or_under(Cc)) of
                        true -> Ch = case (al_truthy(CapNext) andalso (Cc >= 97) andalso (Cc =< 122)) of
                            true -> xar_cap_cc(Cc);
                            false -> bytes_byte(Cc)
                        end,
                        xar_go_san_loop(S, al_wrap((I + 1)), N, nil, al_cons(Ch, Acc));
                        false -> xar_go_san_loop(S, al_wrap((I + 1)), N, nil, al_cons(xar_go_san_special(Cc), Acc))
                    end
                end
            end
    end.

%% Check whether every byte of a Go identifier candidate is `_` so non-wildcard symbols never collapse to `_`.
xar_go_all_under_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case (al_at(S, I) =:= 95) of
            true -> xar_go_all_under_p(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions.
xar_go_fix_head(S, Kw) ->
    S1 = case ((al_len(S) =:= 0) orelse al_truthy(xar_go_all_under_p(S, 0, al_len(S)))) of
        true -> "v_";
        false -> S
    end,
    C0 = al_at(S1, 0),
    S2 = case ((C0 >= 48) andalso (C0 =< 57)) of
        true -> ("_" ++ S1);
        false -> S1
    end,
    case maps:is_key(S2, Kw) of
        true -> (S2 ++ "_");
        false -> S2
    end.

%% Sanitize each dot-separated segment of an Alien module path for Go selector formatting.
xar_go_fmt_mod_segs(Segs, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_go_fmt_mod_segs(al_cdr(Segs), Kw, al_cons(xar_go_sanitize_ident(al_car(Segs), Kw), Acc))
    end.

%% Format a dotted Alien module path as a dot-joined sequence of sanitized Go identifiers.
xar_go_fmt_mod_path(Modraw, Kw) ->
    Segs = xar_split_dot_loop(Modraw, 0, al_len(Modraw), 0, nil),
    Fsegs = xar_go_fmt_mod_segs(Segs, Kw, nil),
    string_join(Fsegs, ".").

%% Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid.
xar_go_sanitize_ident_base(Raw, Kw) ->
    case (Raw =:= "_") of
        true -> "_";
        false ->
            N = al_len(Raw),
            Sl = case ((Raw =:= "/") orelse
                (Raw =:= "fx/") orelse
                (Raw =:= "f64/") orelse
                (bytes_find_byte(Raw, 0, 47) < 0)) of
                true -> -1;
                false -> xar_last_slash_loop(Raw, 0, N, -1)
            end,
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < N) andalso
                al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
                true ->
                    Pfx = al_sub(Raw, 0, Sl),
                    Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
                    (xar_go_fmt_mod_path(Pfx, Kw) ++ "." ++ xar_go_sanitize_ident(Mem, Kw));
                false -> xar_go_fix_head(xar_go_san_loop(Raw, 0, N, nil, nil), Kw)
            end
    end.

%% Look up the injective mangled Go identifier via `scache` fast path, `mg:` override, or base sanitization.
xar_go_sanitize_ident(Raw, Kw) ->
    case (Raw =:= "_") of
        true -> "_";
        false ->
            Sc = maps:get(scache, Kw, nil),
            Hit = case (Sc =:= nil orelse Sc =:= []) of
                true -> nil;
                false -> maps:get(Raw, Sc, nil)
            end,
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false ->
                    Mg = maps:get(("mg: " ++ Raw), Kw, nil),
                    case (not (Mg =:= nil orelse Mg =:= [])) of
                        true -> Mg;
                        false -> xar_go_sanitize_ident_base(Raw, Kw)
                    end
            end
    end.

%% Convert a raw Alien name to a keyword-safe PascalCase Go identifier for types and generic parameters.
xar_go_pascal_ident(Raw, Kw) ->
    Base = xar_pascal_loop(Raw, 0, al_len(Raw), true, nil),
    xar_go_fix_head(Base, Kw).

%% Uppercase an ASCII leading lowercase letter so Go struct fields are exported.
xar_go_ucfirst(S) ->
    case (al_len(S) =:= 0) of
        true -> "_";
        false ->
            C0 = al_at(S, 0),
            case ((C0 >= 97) andalso (C0 =< 122)) of
                true -> (bytes_byte(al_wrap((C0 - 32))) ++ al_sub(S, 1, al_len(S)));
                false -> S
            end
    end.

%% Format an Alien struct or ADT variant field name as an exported PascalCase Go field identifier.
xar_go_field_name(Raw, Kw) ->
    Base = xar_go_sanitize_ident(Raw, Kw),
    case (Base =:= "_") of
        true -> "_";
        false -> xar_go_fix_head(xar_go_ucfirst(Base), Kw)
    end.

%% Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names.
xar_go_user_defs_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_go_user_defs_loop(Rest, Acc);
                false -> case (((al_car(F) =:= def) orelse
                        (al_car(F) =:= defun) orelse
                        (al_car(F) =:= 'def-') orelse
                        (al_car(F) =:= 'defun-local')) andalso
                    al_pairp(al_cdr(F)) andalso
                    al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                    true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_go_user_defs_loop(Rest, al_put(Acc, Fraw, true));
                    false -> case ((al_car(F) =:= defmacro) andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> xar_go_user_defs_loop(Rest, al_put(Acc, al_str(al_car(al_cdr(F))), true));
                        false -> case ((al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                            true -> xar_go_user_defs_loop(xar_append_fast(al_cdr(al_cdr(F)), Rest), Acc);
                            false -> xar_go_user_defs_loop(Rest, Acc)
                        end
                    end
                end
            end
    end.

%% Precompute base Go identifiers and a raw-to-base map in one pass so collision assignment avoids re-sanitizing symbols.
xar_go_mangle_bases_and_map(Names, Kw, Bases, Bmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Bases, Bmap};
        false ->
            Raw = al_car(Names),
            B = xar_go_sanitize_ident_base(Raw, Kw),
            xar_go_mangle_bases_and_map(al_cdr(Names), Kw, al_put(Bases, B, true), al_put(Bmap, Raw, B))
    end.

%% Assign unique Go identifiers across all symbols while populating the `scache` memo table for slash-free names.
xar_go_mangle_assign2(Names, Kw, Bases, Bmap, Taken, Ov, Scache, Udefs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Taken, Ov, Scache};
        false ->
            Raw = al_car(Names),
            B = maps:get(Raw, Bmap, nil),
            OwnerOk = ((maps:get(B, Taken, nil) =:= internal) andalso al_null(maps:get(Raw, Udefs, nil))),
            Cacheable = (bytes_find_byte(Raw, 0, 47) < 0),
            case ((Raw =:= "_") orelse (not maps:is_key(B, Taken)) orelse al_truthy(OwnerOk)) of
                true ->
                    xar_go_mangle_assign2(
                        al_cdr(Names),
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, B, Raw),
                        Ov,
                        case al_truthy(Cacheable) of
                            true -> al_put(Scache, Raw, B);
                            false -> Scache
                        end,
                        Udefs
                    );
                false ->
                    Cand = xar_mangle_fresh(B, 2, Taken, Bases),
                    xar_go_mangle_assign2(
                        al_cdr(Names),
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, Cand, Raw),
                        al_put(Ov, ("mg: " ++ Raw), Cand),
                        case al_truthy(Cacheable) of
                            true -> al_put(Scache, Raw, Cand);
                            false -> Scache
                        end,
                        Udefs
                    )
            end
    end.

%% Build the per-program Go keyword, `scache`, and injective mangling map preventing symbol, builtin, and helper collisions.
xar_go_build_mangle(Forms, Stbl) ->
    Kw00 = al_put(xar_go_kw_map(), "qm-on", true),
    Kw0 = xar_top_slash_marks(Stbl, xar_merge_map(Kw00, xar_qual_mods_loop(Forms, #{}))),
    Names = xar_collect_syms(Forms, nil, #{}, nil),
    Udefs = xar_go_user_defs_loop(Forms, #{}),
    Inames = xar_go_internal_names(),
    Res0 = al_put(xar_list_to_set(xar_go_helper_names()), "_", true),
    Taken0 = xar_mark_internal(maps:keys(Inames), Res0),
    Kw1 = xar_mangle_marks_pfx(maps:keys(Inames), "int: ", Kw0),
    {values, Bases, Bmap} = xar_go_mangle_bases_and_map(Names, Kw0, #{}, #{}),
    {values, Taken, Ov, Scache} = xar_go_mangle_assign2(Names, Kw0, Bases, Bmap, Taken0, #{}, #{}, Udefs),
    al_put(xar_mangle_marks(maps:keys(Taken), xar_merge_map(Kw1, Ov)), scache, Scache).

%% Fetch the prebuilt Go mangling/keyword table from the symbol table, falling back to the base keyword set.
xar_go_stbl_kw(Stbl) ->
    K = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__kw_go", Stbl, nil)
    end,
    case (K =:= nil orelse K =:= []) of
        true -> xar_go_kw_map();
        false -> K
    end.

%% Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause.
xar_go_detect_sole_mod(Forms) ->
    case ((is_list(Forms) andalso Forms =/= []) andalso
        al_null(al_cdr(Forms)) andalso
        al_pairp(al_car(Forms)) andalso
        is_atom(al_car(al_car(Forms))) andalso
        (al_str(al_car(al_car(Forms))) =:= "module") andalso
        al_pairp(al_cdr(al_car(Forms))) andalso
        is_atom(al_car(al_cdr(al_car(Forms))))) of
        true -> string:lowercase(al_str(al_car(al_cdr(al_car(Forms)))));
        false -> nil
    end.

%% Return the final segment of a dot-split module name list.
xar_go_last_dot_seg(Segs) ->
    case al_null(al_cdr(Segs)) of
        true -> al_car(Segs);
        false -> xar_go_last_dot_seg(al_cdr(Segs))
    end.

%% Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name.
xar_go_pkg_clean_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cc = al_at(S, I),
            case ((Cc >= 97) andalso (Cc =< 122)) of
                true -> xar_go_pkg_clean_loop(S, al_wrap((I + 1)), N, al_cons(bytes_byte(Cc), Acc));
                false -> case ((Cc >= 65) andalso (Cc =< 90)) of
                    true -> xar_go_pkg_clean_loop(S, al_wrap((I + 1)), N, al_cons(bytes_byte(al_wrap((Cc + 32))), Acc));
                    false -> case ((Cc >= 48) andalso (Cc =< 57)) of
                        true -> xar_go_pkg_clean_loop(S, al_wrap((I + 1)), N, al_cons(bytes_byte(Cc), Acc));
                        false -> case ((Cc =:= 95) orelse (Cc =:= 45)) of
                            true -> xar_go_pkg_clean_loop(S, al_wrap((I + 1)), N, al_cons("_", Acc));
                            false -> xar_go_pkg_clean_loop(S, al_wrap((I + 1)), N, Acc)
                        end
                    end
                end
            end
    end.

%% Derive a valid Go `package` identifier from a sole top-level module, defaulting to `alien` when absent or invalid.
xar_go_pkg_name(SoleMod, Kw) ->
    case (SoleMod =:= nil orelse SoleMod =:= []) of
        true -> "alien";
        false ->
            Segs = xar_split_dot_loop(SoleMod, 0, al_len(SoleMod), 0, nil),
            Last = xar_go_last_dot_seg(Segs),
            Clean = xar_go_pkg_clean_loop(Last, 0, al_len(Last), nil),
            case ((al_len(Clean) =:= 0) orelse
                (Clean =:= "_") orelse
                ((al_at(Clean, 0) >= 48) andalso (al_at(Clean, 0) =< 57)) orelse
                maps:is_key(Clean, Kw)) of
                true -> "alien";
                false -> Clean
            end
    end.

%% Check whether a module name is the file's sole top-level module so its declarations omit redundant prefixes.
xar_go_sole_mod_p(Mlow, Stbl) ->
    ((not (Mlow =:= nil orelse Mlow =:= [])) andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (Mlow =:= maps:get("__go_sole_mod", Stbl, nil))).

%% Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes.
xar_go_mod_flat_segs(Segs, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> string_join(lists:reverse(Acc), "_");
        false -> xar_go_mod_flat_segs(al_cdr(Segs), Kw, al_cons(xar_go_sanitize_ident(al_car(Segs), Kw), Acc))
    end.

%% Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module.
xar_go_mod_flat_pfx(Mlow, Kw) ->
    xar_go_mod_flat_segs(xar_split_dot_loop(Mlow, 0, al_len(Mlow), 0, nil), Kw, nil).

%% Concatenate PascalCase segments of a module path for flattened Go type prefixes.
xar_go_mod_pascal_segs(Segs, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xar_go_mod_pascal_segs(al_cdr(Segs), Kw, al_cons(xar_go_pascal_ident(al_car(Segs), Kw), Acc))
    end.

%% Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module.
xar_go_mod_pascal_pfx(Mlow, Kw) ->
    xar_go_mod_pascal_segs(xar_split_dot_loop(Mlow, 0, al_len(Mlow), 0, nil), Kw, nil).

%% Create a fresh Go lexical scope environment backed by the symbol table's mangling map.
xar_go_env_empty(Stbl) ->
    al_vec([#{}, #{}, xar_go_stbl_kw(Stbl), nil, #{}, #{}]).

%% Allocate a collision-free Go local variable name, appending numeric suffixes when shadowing an in-scope or internal name.
xar_go_env_alloc(RawSym, Env) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "_v"
    end,
    Kw = xar_env_kw(Env),
    Base = xar_go_sanitize_ident(Raw, Kw),
    Rmap = xar_env_rmap(Env),
    Used = xar_env_used(Env),
    NeedFresh = (maps:is_key(Base, Used) orelse maps:is_key(("int: " ++ Base), Kw)),
    Chosen = case al_truthy(NeedFresh) of
        true -> xar_env_fresh_loop(Base, 2, Used, Kw);
        false -> Base
    end,
    Nrmap = al_put(Rmap, Raw, Chosen),
    Nused = al_put(Used, Chosen, true),
    {values, Chosen, al_vec([Nrmap, Nused, Kw, xar_env_curmod(Env), xar_env_aliases(Env), xar_env_unqual(Env)])}.

%% Allocate a fresh Go local variable name while keeping `_` intact as Go's blank identifier.
xar_go_env_alloc_wild(RawSym, Env) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "_"
    end,
    case (Raw =:= "_") of
        true -> {values, "_", Env};
        false -> xar_go_env_alloc(RawSym, Env)
    end.

%% Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing.
xar_go_lookup_pascal(Raw, Env, Stbl, Kw) ->
    {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, true, Env, Stbl),
    case (not (Tmod =:= nil orelse Tmod =:= [])) of
        true ->
            Qlow = (Tmod ++ "/" ++ string:lowercase(Mem)),
            Hit = case (Stbl =:= nil orelse Stbl =:= []) of
                true -> nil;
                false -> maps:get(("__pascal_" ++ Qlow), Stbl, nil)
            end,
            Mbase = case (Hit =:= nil orelse Hit =:= []) of
                true -> xar_pascal_loop(Mem, 0, al_len(Mem), true, nil);
                false -> Hit
            end,
            case al_truthy(xar_go_sole_mod_p(Tmod, Stbl)) of
                true -> xar_go_fix_head(Mbase, Kw);
                false -> xar_go_fix_head((xar_go_mod_pascal_pfx(Tmod, Kw) ++ "__" ++ Mbase), Kw)
            end;
        false ->
            N = al_len(Raw),
            Sl = case ((Raw =:= "/") orelse (Raw =:= "fx/") orelse (Raw =:= "f64/")) of
                true -> -1;
                false -> xar_last_slash_loop(Raw, 0, N, -1)
            end,
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < N) andalso
                al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw)) andalso
                (not al_truthy(xar_top_type_p(Raw, Stbl)))) of
                true ->
                    Pfx = al_sub(Raw, 0, Sl),
                    Mem_1 = al_sub(Raw, al_wrap((Sl + 1)), N),
                    Low = string:lowercase(Raw),
                    Hit_1 = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__pascal_" ++ Low), Stbl, nil)
                    end,
                    Mbase_1 = case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                        true -> xar_pascal_loop(Mem_1, 0, al_len(Mem_1), true, nil);
                        false -> Hit_1
                    end,
                    (xar_go_fmt_mod_path(Pfx, Kw) ++ "." ++ xar_go_fix_head(Mbase_1, Kw));
                false ->
                    Low_1 = string:lowercase(Raw),
                    Hit_2 = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__pascal_" ++ Low_1), Stbl, nil)
                    end,
                    Base = case (Hit_2 =:= nil orelse Hit_2 =:= []) of
                        true -> xar_pascal_loop(Raw, 0, al_len(Raw), true, nil);
                        false -> Hit_2
                    end,
                    xar_go_fix_head(Base, Kw)
            end
    end.

%% Resolve a symbol reference in Go by checking local bindings, module-qualified targets, and injective mangling in order.
xar_go_env_lookup(Raw, Env, Stbl) ->
    Hit = maps:get(Raw, xar_env_rmap(Env), nil),
    case al_truthy(Hit) of
        true -> Hit;
        false ->
            Kw = xar_env_kw(Env),
            {values, Tmod, Mem} = xar_resolve_mod_sym(Raw, nil, Env, Stbl),
            case (not (Tmod =:= nil orelse Tmod =:= [])) of
                true ->
                    case al_truthy(xar_go_sole_mod_p(Tmod, Stbl)) of
                        true -> xar_go_sanitize_ident(Mem, Kw);
                        false -> xar_go_fix_head((xar_go_mod_flat_pfx(Tmod, Kw) ++ "__" ++ xar_go_sanitize_ident(Mem, Kw)), Kw)
                    end;
                false -> xar_go_sanitize_ident(Raw, Kw)
            end
    end.

%% Mark sanitized imported symbol names as used in the Go scope environment to prevent local shadowing collisions.
xar_go_add_used_idents(Ks, Kw, Used) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Used;
        false -> xar_go_add_used_idents(al_cdr(Ks), Kw, al_put(Used, xar_go_sanitize_ident(al_car(Ks), Kw), true))
    end.

%% Update Go scope aliases, unqualified imports, and reserved names from an `(import ...)` form.
xar_go_env_apply_import(Env, F, Stbl) ->
    case (not (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F))))) of
        true -> Env;
        false ->
            Tm = string:lowercase(al_str(al_car(al_cdr(F)))),
            {values, HasAl, Alias, HasOn, Onlys} = xar_parse_import_opts(al_cdr(al_cdr(F)), nil, nil, nil, nil),
            Apfx = case al_truthy(HasAl) of
                true -> string:lowercase(al_str(Alias));
                false -> Tm
            end,
            Al0 = xar_env_aliases(Env),
            Al1 = al_put(case (Al0 =:= nil orelse Al0 =:= []) of
    true -> #{};
    false -> Al0
end, Apfx, Tm),
            Uq0 = begin
                M = xar_env_unqual(Env),
                case (M =:= nil orelse M =:= []) of
                    true -> #{};
                    false -> M
                end
            end,
            Uq1 = case (al_truthy(HasOn) andalso al_truthy(xar_proper_list_p(Onlys))) of
                true -> xar_env_add_only(Uq0, Tm, Onlys);
                false -> case al_truthy(HasAl) of
                    true -> Uq0;
                    false -> ExpAll = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__mod_exp_all_" ++ Tm), Stbl, nil)
                    end,
                    Exps = case (Stbl =:= nil orelse Stbl =:= []) of
                        true -> nil;
                        false -> maps:get(("__mod_exps_" ++ Tm), Stbl, nil)
                    end,
                    case ((not al_truthy(ExpAll)) andalso (not (Exps =:= nil orelse Exps =:= []))) of
                        true -> xar_env_add_keys(Uq0, Tm, maps:keys(Exps));
                        false ->
                            Defs = case (Stbl =:= nil orelse Stbl =:= []) of
                                true -> nil;
                                false -> maps:get(("__mod_defs_" ++ Tm), Stbl, nil)
                            end,
                            case (Defs =:= nil orelse Defs =:= []) of
                                true -> Uq0;
                                false -> xar_env_add_keys(Uq0, Tm, maps:keys(Defs))
                            end
                    end
                end
            end,
            Kw = xar_env_kw(Env),
            U1 = xar_go_add_used_idents(maps:keys(Uq1), Kw, xar_env_used(Env)),
            U2 = al_put(U1, xar_go_sanitize_ident(Apfx, Kw), true),
            xar_env_with_mod(xar_env_with_used(Env, U2), xar_env_curmod(Env), Al1, Uq1)
    end.

%% Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them.
xar_go_collect_mod_flat_defs(Forms, Kw, Mlow, Stbl, Used) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Used;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xar_proper_list_len(F) >= 3) andalso
                ((((al_car(F) =:= defun) orelse
                            (al_car(F) =:= 'defun-local') orelse
                            (al_car(F) =:= def) orelse
                            (al_car(F) =:= 'def-')) andalso
                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                    ((al_car(F) =:= defmacro) andalso is_atom(al_car(al_cdr(F)))))) of
                true ->
                    {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    BaseFn = xar_go_sanitize_ident(Fraw, Kw),
                    FlatFn = case al_truthy(xar_go_sole_mod_p(Mlow, Stbl)) of
                        true -> BaseFn;
                        false -> xar_go_fix_head((xar_go_mod_flat_pfx(Mlow, Kw) ++ "__" ++ BaseFn), Kw)
                    end,
                    xar_go_collect_mod_flat_defs(Rem, Kw, Mlow, Stbl, al_put(Used, FlatFn, true));
                false -> xar_go_collect_mod_flat_defs(Rem, Kw, Mlow, Stbl, Used)
            end
    end.

%% Pre-register top-level and nested module function names in the Go used-identifier set before rendering bodies.
xar_go_collect_top_defs(Forms, Kw, Curmod, Stbl, Used) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Used;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_go_collect_top_defs(Rem, Kw, Curmod, Stbl, Used);
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    case ((Flen >= 3) andalso
                        ((((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-")) andalso
                                al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                            ((Hn =:= "defmacro") andalso is_atom(al_car(al_cdr(F)))))) of
                        true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                        BaseFn = xar_go_sanitize_ident(Fraw, Kw),
                        U1 = al_put(Used, BaseFn, true),
                        U2 = case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso
                            (not al_truthy(xar_go_sole_mod_p(Curmod, Stbl)))) of
                            true -> al_put(U1, xar_go_fix_head((xar_go_mod_flat_pfx(Curmod, Kw) ++ "__" ++ BaseFn), Kw), true);
                            false -> U1
                        end,
                        xar_go_collect_top_defs(Rem, Kw, Curmod, Stbl, U2);
                        false -> case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                            true -> Mlow = string:lowercase(al_str(al_car(al_cdr(F)))),
                            U1_1 = xar_go_collect_mod_flat_defs(al_cdr(al_cdr(F)), Kw, Mlow, Stbl, Used),
                            xar_go_collect_top_defs(Rem, Kw, Curmod, Stbl, U1_1);
                            false -> xar_go_collect_top_defs(Rem, Kw, Curmod, Stbl, Used)
                        end
                    end
            end
    end.

%% Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope.
xar_go_seed_def_names(Forms, Rmap, Kw, Curmod, Stbl) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Rmap;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (xar_proper_list_len(F) >= 3) andalso
                ((((al_car(F) =:= def) orelse
                            (al_car(F) =:= defun) orelse
                            (al_car(F) =:= 'def-') orelse
                            (al_car(F) =:= 'defun-local')) andalso
                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                    ((al_car(F) =:= defmacro) andalso is_atom(al_car(al_cdr(F)))))) of
                true ->
                    {values, _Fsym, Raw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    Base = xar_go_sanitize_ident(Raw, Kw),
                    Nm = case ((not (Curmod =:= nil orelse Curmod =:= [])) andalso
                        (not al_truthy(xar_go_sole_mod_p(Curmod, Stbl)))) of
                        true -> xar_go_fix_head((xar_go_mod_flat_pfx(Curmod, Kw) ++ "__" ++ Base), Kw);
                        false -> Base
                    end,
                    xar_go_seed_def_names(al_cdr(Forms), al_put(Rmap, Raw, Nm), Kw, Curmod, Stbl);
                false -> xar_go_seed_def_names(al_cdr(Forms), Rmap, Kw, Curmod, Stbl)
            end
    end.

%% Seed a Go scope environment with top-level definition names and used-identifier reservations before rendering.
xar_go_env_seed_top_defs(Forms0, Env, Stbl) ->
    Forms = xar_expand_impl_forms(Forms0, nil),
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    U1 = xar_go_collect_top_defs(Forms, Kw, Cm, Stbl, xar_env_used(Env)),
    Rm = xar_go_seed_def_names(Forms, xar_env_rmap(Env), Kw, Cm, Stbl),
    al_vec([Rm, U1, Kw, Cm, xar_env_aliases(Env), xar_env_unqual(Env)]).

%% Translate a list of Alien type expressions into Go type strings while respecting generic type parameters in scope.
xar_go_render_type_list(Tys, Kw, Env, Stbl, Tpset, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_go_render_type_list(
                al_cdr(Tys),
                Kw,
                Env,
                Stbl,
                Tpset,
                al_cons(xar_go_render_type_tp(al_car(Tys), Kw, Env, Stbl, Tpset), Acc)
            )
    end.

%% Translate an Alien gradual type (primitives, slices, maps, pairs, closed unions, typed actor
%% handles, funcs, generic ADTs) into Go type syntax.
xar_go_render_type_tp(Ty0, Kw, Env, Stbl, Tpset) ->
    Ty = xar_canon_or_nil_ty(Ty0),
    EffTp = xar_eff_tpset(Tpset, Stbl),
    case is_atom(Ty) of
        true -> {values, Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
        RawSym = case al_truthy(Isb) of
            true -> al_sub(al_str(Ty), 1, al_len(al_str(Ty)));
            false -> al_str(Ty)
        end,
        case ((not (EffTp =:= nil orelse EffTp =:= [])) andalso maps:is_key(Nm, EffTp)) of
            true -> Hit = maps:get(Nm, EffTp, nil),
            case is_list(Hit) of
                true -> Hit;
                false -> xar_go_pascal_ident(Nm, Kw)
            end;
            false -> case ((Nm =:= "i64") orelse (Nm =:= "int") orelse (Nm =:= "fixnum")) of
                true -> "int64";
                false -> case al_truthy(xar_str_eq2(Nm, "f64", "float")) of
                    true -> "float64";
                    false -> case al_truthy(xar_str_eq2(Nm, "bool", "boolean")) of
                        true -> "bool";
                        false -> case ((Nm =:= "str") orelse (Nm =:= "string") orelse (Nm =:= "slice")) of
                            true -> "string";
                            false -> case al_truthy(xar_str_eq2(Nm, "sym", "symbol")) of
                                true -> "AlSym";
                                false -> case (Nm =:= "f64-vec") of
                                    true -> "[]float64";
                                    false -> case (Nm =:= "i64-vec") of
                                        true -> "[]int64";
                                        false -> case (Nm =:= "f32-vec") of
                                            true -> "[]float32";
                                            false -> case (Nm =:= "i32-vec") of
                                                true -> "[]int32";
                                                false -> case (Nm =:= "u8-vec") of
                                                    true -> "[]uint8";
                                                    false -> case (Nm =:= "pid") of
                                                        true -> "AlPid[any]";
                                                        false -> case ((Nm =:= "any") orelse (Nm =:= "val") orelse (Nm =:= "t")) of
                                                            true -> "any";
                                                            false -> case ((Nm =:= "list") orelse (Nm =:= "vec") orelse (Nm =:= "vector") orelse (Nm =:= "pvec")) of
                                                                true -> "[]any";
                                                                false -> case (Nm =:= "map") of
                                                                    true -> "map[any]any";
                                                                    false -> case (Nm =:= "pair") of
                                                                        true -> "AlPair";
                                                                        false -> case (Nm =:= "tuple") of
                                                                            true -> "[]any";
                                                                            false -> case (Nm =:= "future") of
                                                                                true -> "any";
                                                                                false -> xar_go_lookup_pascal(RawSym, Env, Stbl, Kw)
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
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
            true -> {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = xar_strip_eff_type_args(al_cdr(Ty), Hn, Stbl, xar_env_to_mod_ctx(Env)),
            case (Hn =:= "?") of
                true -> Inner = case (is_list(Args) andalso Args =/= []) of
                    true -> xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                    false -> "any"
                end,
                case ((Inner =:= "any") orelse
                    ((al_len(Inner) >= 4) andalso (al_sub(Inner, 0, 4) =:= "any ")) orelse
                    ((al_len(Inner) > 0) andalso (al_at(Inner, 0) =:= 42))) of
                    true -> Inner;
                    false -> ("*" ++ Inner)
                end;
                false -> case (Hn =:= "tuple") of
                    true -> "[]any";
                    false -> case (Hn =:= "future") of
                        true -> "any";
                        false -> case ((Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "pvec")) of
                            true -> Elem = case (is_list(Args) andalso Args =/= []) of
                                true -> xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                false -> "any"
                            end,
                            Vlen = case (Hn =:= "list") of
                                true -> -1;
                                false -> xar_vec_tail_len(Args)
                            end,
                            case (Vlen < 0) of
                                true -> ("[]" ++ Elem);
                                false -> case al_truthy(xar_str_contains_p(Elem, "/* len=")) of
                                    true -> ("[]" ++ xar_len_cmt(Vlen) ++ " " ++ Elem);
                                    false -> ("[]" ++ Elem ++ xar_len_cmt(Vlen))
                                end
                            end;
                            false -> case al_truthy(xar_prim_vec_head_p(Hn)) of
                                true -> Vlen_1 = xar_prim_vec_len(Args),
                                case (Vlen_1 < 0) of
                                    true -> xar_go_render_type_tp(al_car(Ty), Kw, Env, Stbl, Tpset);
                                    false -> ("[]" ++ xar_go_prim_vec_elem(Hn) ++ xar_len_cmt(Vlen_1))
                                end;
                                false -> case (Hn =:= "map") of
                                    true -> Kt = case (is_list(Args) andalso Args =/= []) of
                                        true -> xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                        false -> "any"
                                    end,
                                    Vt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> xar_go_render_type_tp(al_car(al_cdr(Args)), Kw, Env, Stbl, Tpset);
                                        false -> "any"
                                    end,
                                    ("map[" ++ Kt ++ "]" ++ Vt);
                                    false -> case (Hn =:= "pair") of
                                        true -> At = case (is_list(Args) andalso Args =/= []) of
                                            true -> xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                            false -> "any"
                                        end,
                                        Bt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xar_go_render_type_tp(al_car(al_cdr(Args)), Kw, Env, Stbl, Tpset);
                                            false -> "any"
                                        end,
                                        ("struct{ Head " ++ At ++ "; Tail " ++ Bt ++ " }");
                                        false -> case (Hn =:= "values") of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                                true -> xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                                false -> "[]any"
                                            end;
                                            false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                                true -> Ps = case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xar_proper_list_p(al_car(Args)))) of
                                                    true -> xar_go_render_type_list(al_car(Args), Kw, Env, Stbl, Tpset, nil);
                                                    false -> nil
                                                end,
                                                Rt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> xar_go_render_ret_type_tp(al_car(al_cdr(Args)), Kw, Env, Stbl, Tpset);
                                                    false -> "any"
                                                end,
                                                case (al_len(Rt) =:= 0) of
                                                    true -> ("func(" ++ string_join(Ps, ", ") ++ ")");
                                                    false -> ("func(" ++ string_join(Ps, ", ") ++ ") " ++ Rt)
                                                end;
                                                false -> case (Hn =:= "struct") of
                                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                                        true -> xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset);
                                                        false -> "any"
                                                    end;
                                                    false -> case (Hn =:= "or") of
                                                        true -> Ts = xar_dedup_strs(
                                                            xar_strip_blk_cmts_list(
                                                                xar_go_render_type_list(xar_flatten_or_args(Args), Kw, Env, Stbl, Tpset, nil),
                                                                nil
                                                            )
                                                        ),
                                                        case (Ts =:= nil orelse Ts =:= []) of
                                                            true -> "any";
                                                            false -> case al_null(al_cdr(Ts)) of
                                                                true -> al_car(Ts);
                                                                false -> ("any /* " ++ string_join(Ts, " | ") ++ " */")
                                                            end
                                                        end;
                                                        false -> case (Hn =:= "pid") of
                                                            true -> case (is_list(Args) andalso Args =/= []) of
                                                                true -> ("AlPid[" ++ xar_go_render_type_tp(al_car(Args), Kw, Env, Stbl, Tpset) ++ "]");
                                                                false -> "AlPid[any]"
                                                            end;
                                                            false -> Cname = xar_go_lookup_pascal(al_str(al_car(Ty)), Env, Stbl, Kw),
                                                            Ts_1 = xar_go_render_type_list(Args, Kw, Env, Stbl, EffTp, nil),
                                                            case (Ts_1 =:= nil orelse Ts_1 =:= []) of
                                                                true -> Cname;
                                                                false -> (Cname ++ "[" ++ string_join(Ts_1, ", ") ++ "]")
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
            end;
            false -> "any"
        end
    end.

%% Translate an Alien type expression into Go syntax without active generic type parameters.
xar_go_render_type(Ty, Kw, Env, Stbl) ->
    xar_go_render_type_tp(Ty, Kw, Env, Stbl, nil).

%% Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax.
xar_go_render_ret_type_tp(Ty, Kw, Env, Stbl, Tpset) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "values")) of
        true ->
            Ts = xar_go_render_type_list(al_cdr(Ty), Kw, Env, Stbl, Tpset, nil),
            N = xar_proper_list_len(Ts),
            case (N =:= 0) of
                true -> "any";
                false -> case (N =:= 1) of
                    true -> al_car(Ts);
                    false -> ("(" ++ string_join(Ts, ", ") ++ ")")
                end
            end;
        false -> xar_go_render_type_tp(Ty, Kw, Env, Stbl, Tpset)
    end.

%% Format a Go function return type without active generic type parameters.
xar_go_render_ret_type(Ty, Kw, Env, Stbl) ->
    xar_go_render_ret_type_tp(Ty, Kw, Env, Stbl, nil).

%% Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2 for native Go multi-return.
xar_go_multi_ret_ty_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "values") andalso
        (xar_proper_list_len(al_cdr(Ty)) >= 2)).

%% Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions.
xar_go_any_tuple(N, Acc) ->
    case (N =< 0) of
        true -> ("(" ++ string_join(Acc, ", ") ++ ")");
        false -> xar_go_any_tuple(al_wrap((N - 1)), al_cons("any", Acc))
    end.

%% Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return.
xar_go_expr_values_arity(E) ->
    case (not ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)))) of
        true -> 0;
        false ->
            Hn = al_str(al_car(E)),
            Args = al_cdr(E),
            case (Hn =:= "values") of
                true -> K = xar_proper_list_len(Args),
                case (K >= 2) of
                    true -> K;
                    false -> 0
                end;
                false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                        true -> xar_go_body_values_arity(al_cdr(Args));
                        false -> 0
                    end;
                    false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                        true -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_pairp(al_cdr(al_cdr(Args)))) of
                            true -> xar_go_body_values_arity(al_cdr(al_cdr(Args)));
                            false -> 0
                        end;
                        false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                            true -> xar_go_body_values_arity(Args);
                            false -> case ((Hn =:= "if") andalso (xar_proper_list_len(Args) >= 2)) of
                                true -> A1 = xar_go_expr_values_arity(al_car(al_cdr(Args))),
                                case (A1 >= 2) of
                                    true -> A1;
                                    false -> case al_pairp(al_cdr(al_cdr(Args))) of
                                        true -> xar_go_expr_values_arity(al_car(al_cdr(al_cdr(Args))));
                                        false -> 0
                                    end
                                end;
                                false -> 0
                            end
                        end
                    end
                end
            end
    end.

%% Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated.
xar_go_body_values_arity(Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> 0;
        false -> case al_null(al_cdr(Body)) of
            true -> xar_go_expr_values_arity(al_car(Body));
            false -> xar_go_body_values_arity(al_cdr(Body))
        end
    end.

%% Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`.
xar_go_int_lit(Q) ->
    case ((Q > 9223372036854775807) orelse (Q < -9223372036854775808)) of
        true -> ("alBigInt(\"" ++ al_str(Q) ++ "\")");
        false -> al_str(Q)
    end.

%% Render an f64 literal for Go, mapping NaN and +/-Inf to zero-import `alNaN()` and `alInf` helpers.
xar_go_f64_lit(X) ->
    T0 = al_str(X),
    case (not (X == X)) of
        true -> "alNaN()";
        false -> case (T0 =:= "inf") of
            true -> "alInf(1)";
            false -> case (T0 =:= "-inf") of
                true -> "alInf(-1)";
                false -> T0
            end
        end
    end.

%% Dispatch numeric literals to the Go integer or floating-point literal renderer.
xar_go_num_lit(X) ->
    case is_float(X) of
        true -> xar_go_f64_lit(X);
        false -> xar_go_int_lit(X)
    end.

%% Fold reversed element expressions into nested `alCons(...)` calls to preserve dotted list tails in Go.
xar_go_fold_cons(Ritems, TailStr) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> TailStr;
        false -> xar_go_fold_cons(al_cdr(Ritems), ("alCons(" ++ al_car(Ritems) ++ ", " ++ TailStr ++ ")"))
    end.

%% Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails.
xar_go_render_quote_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xar_fmt_delim("[]any{", "}", lists:reverse(Acc), "\t", true, 96);
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            (not (is_atom(al_car(Xs)) andalso (al_car(Xs) =:= '__xa_vec_lit')))) of
            true -> xar_go_render_quote_list(al_cdr(Xs), al_cons(xar_go_render_quote(al_car(Xs)), Acc));
            false -> xar_go_fold_cons(Acc, xar_go_render_quote(Xs))
        end
    end.

%% Render quoted Alien data into Go literals (`nil`, `true`, `alSym`, slices, or dotted `alCons` pairs).
xar_go_render_quote(Q) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> "nil";
        false -> case (Q =:= true) of
            true -> "true";
            false -> case is_number(Q) of
                true -> xar_go_int_lit(Q);
                false -> case is_float(Q) of
                    true -> xar_go_f64_lit(Q);
                    false -> case is_list(Q) of
                        true -> xar_go_escape_str(Q);
                        false -> case is_atom(Q) of
                            true -> ("alSym(" ++ xar_go_escape_str(al_str(Q)) ++ ")");
                            false -> case (is_tuple(Q) andalso element(1, Q) =:= al_vec) of
                                true -> xar_go_render_quote_list(xar_vec_to_list(Q), nil);
                                false -> case (is_list(Q) andalso Q =/= []) of
                                    true -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= '__xa_vec_lit')) of
                                        true -> xar_go_render_quote_list(al_cdr(Q), nil);
                                        false -> xar_go_render_quote_list(Q, nil)
                                    end;
                                    false -> xar_go_escape_str(format_sexp(Q))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Render a quasiquoted list via `alList(...)` or `alCons` chains while threading quasiquote nesting depth.
xar_go_render_qq_list(Xs, Env, Stbl, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ("alList(" ++ string_join(lists:reverse(Acc), ", ") ++ ")");
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_go_render_qq_list(
                al_cdr(Xs),
                Env,
                Stbl,
                Depth,
                al_cons(xar_go_render_qq(al_car(Xs), Env, Stbl, Depth), Acc)
            );
            false -> xar_go_fold_cons(Acc, xar_go_render_qq(Xs, Env, Stbl, Depth))
        end
    end.

%% Render a quasiquoted template into Go expressions while tracking nesting depth so `unquote` and
%% `unquote-splicing` evaluate only at depth 1 and nested quasiquotes remain quoted data.
xar_go_render_qq(Q, Env, Stbl, Depth) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> "nil";
        false -> case (Q =:= true) of
            true -> "true";
            false -> case is_number(Q) of
                true -> xar_go_int_lit(Q);
                false -> case is_float(Q) of
                    true -> xar_go_f64_lit(Q);
                    false -> case is_list(Q) of
                        true -> xar_go_escape_str(Q);
                        false -> case is_atom(Q) of
                            true -> ("alSym(" ++ xar_go_escape_str(al_str(Q)) ++ ")");
                            false -> case (is_tuple(Q) andalso element(1, Q) =:= al_vec) of
                                true -> xar_go_render_qq_list(xar_vec_to_list(Q), Env, Stbl, Depth, nil);
                                false -> case (is_list(Q) andalso Q =/= []) of
                                    true -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= unquote) andalso al_pairp(al_cdr(Q))) of
                                        true -> case (Depth =:= 1) of
                                            true -> ("alUnquote(" ++ xar_go_render_expr(al_car(al_cdr(Q)), Env, Stbl) ++ ")");
                                            false -> ("alList(alSym(\"unquote\"), " ++ xar_go_render_qq(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth - 1))) ++ ")")
                                        end;
                                        false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= 'unquote-splicing') andalso al_pairp(al_cdr(Q))) of
                                            true -> case (Depth =:= 1) of
                                                true -> ("alUnquoteSplice(" ++ xar_go_render_expr(al_car(al_cdr(Q)), Env, Stbl) ++ ")");
                                                false -> ("alList(alSym(\"unquote-splicing\"), " ++ xar_go_render_qq(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth - 1))) ++ ")")
                                            end;
                                            false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= quasiquote) andalso al_pairp(al_cdr(Q))) of
                                                true -> ("alList(alSym(\"quasiquote\"), " ++ xar_go_render_qq(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth + 1))) ++ ")");
                                                false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= '__xa_vec_lit')) of
                                                    true -> xar_go_render_qq_list(al_cdr(Q), Env, Stbl, Depth, nil);
                                                    false -> xar_go_render_qq_list(Q, Env, Stbl, Depth, nil)
                                                end
                                            end
                                        end
                                    end;
                                    false -> xar_go_escape_str(format_sexp(Q))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parenthesize a Go subexpression when needed so unary operators or calls bind safely.
xar_go_wrap_recv(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> "nil";
        false ->
            C0 = al_at(S, 0),
            C1 = al_at(S, -1),
            case ((C0 =:= 45) orelse
                (al_truthy(xar_str_contains_p(S, " ")) andalso
                    (not ((C0 =:= 40) andalso (C1 =:= 41))) andalso
                    (not ((C0 =:= 91) andalso (C1 =:= 93))))) of
                true -> ("(" ++ S ++ ")");
                false -> S
            end
    end.

%% Render each operand of a boolean `and`/`or` condition into Go boolean expressions.
xar_go_render_cond_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_go_render_cond_list(
                al_cdr(Xs),
                Env,
                Stbl,
                al_cons(xar_go_render_cond(al_car(Xs), Env, Stbl), Acc)
            )
    end.

%% Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`.
xar_go_render_cond(Expr, Env, Stbl) ->
    Hn = case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
        true -> al_str(al_car(Expr));
        false -> ""
    end,
    Local = (not al_null(maps:get(Hn, xar_env_rmap(Env), nil))),
    Args = case (is_list(Expr) andalso Expr =/= []) of
        true -> al_cdr(Expr);
        false -> nil
    end,
    N = xar_proper_list_len(Args),
    case ((not al_truthy(Local)) andalso (Hn =:= "not") andalso (N =:= 1)) of
        true -> ("(!" ++ xar_go_wrap_recv(xar_go_render_cond(al_car(Args), Env, Stbl)) ++ ")");
        false -> case ((not al_truthy(Local)) andalso al_truthy(xar_str_eq2(Hn, "and", "or")) andalso (N >= 2)) of
            true -> xar_fmt_bin_chain(
                xar_go_render_cond_list(Args, Env, Stbl, nil),
                case (Hn =:= "and") of
                    true -> "&&";
                    false -> "||"
                end,
                "\t",
                96
            );
            false -> S = xar_go_render_expr(Expr, Env, Stbl),
            case al_truthy(xar_static_bool_p(Expr, Env)) of
                true -> S;
                false -> ("alTruthy(" ++ S ++ ")")
            end
        end
    end.

%% Render value-producing `and`/`or` in Go, using native `&&`/`||` when statically boolean and lazy `alAnd`/`alOr` thunks otherwise.
xar_go_render_andor(Hn, Args, Env, Stbl) ->
    N = xar_proper_list_len(Args),
    case (N =:= 0) of
        true -> case (Hn =:= "and") of
            true -> "true";
            false -> "nil"
        end;
        false -> case (N =:= 1) of
            true -> xar_go_render_expr(al_car(Args), Env, Stbl);
            false -> case al_truthy(xar_all_static_bool_p(Args, Env)) of
                true -> Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
                xar_fmt_bin_chain(
                    Vals,
                    case (Hn =:= "and") of
                        true -> "&&";
                        false -> "||"
                    end,
                    "\t",
                    96
                );
                false -> FirstS = xar_go_render_expr(al_car(Args), Env, Stbl),
                RestS = xar_go_render_andor(Hn, al_cdr(Args), Env, Stbl),
                Fn = case (Hn =:= "and") of
                    true -> "alAnd";
                    false -> "alOr"
                end,
                Inline = (Fn ++ "(" ++ FirstS ++ ", func() any { return " ++ RestS ++ " })"),
                case ((al_len(Inline) =< 96) andalso (string_find(Inline, "\n", 0) < 0)) of
                    true -> Inline;
                    false -> (Fn ++ "(\n\t" ++ xar_indent_cont(FirstS, "\t") ++ ",\n\tfunc() any {\n\t\treturn " ++ xar_indent_cont(RestS, "\t\t") ++ "\n\t},\n)")
                end
            end
        end
    end.

%% Map Alien arithmetic, bitwise, and comparison primitives to their corresponding Go infix operator tokens.
xar_go_infix_op(Hn) ->
    case ((Hn =:= "+") orelse (Hn =:= "fx+") orelse (Hn =:= "f64+")) of
        true -> "+";
        false -> case ((Hn =:= "-") orelse (Hn =:= "fx-") orelse (Hn =:= "f64-")) of
            true -> "-";
            false -> case ((Hn =:= "*") orelse (Hn =:= "fx*") orelse (Hn =:= "f64*")) of
                true -> "*";
                false -> case (Hn =:= "f64/") of
                    true -> "/";
                    false -> case (Hn =:= "fxand") of
                        true -> "&";
                        false -> case (Hn =:= "fxor") of
                            true -> "|";
                            false -> case (Hn =:= "fxxor") of
                                true -> "^";
                                false -> case (Hn =:= "fxshl") of
                                    true -> "<<";
                                    false -> case (Hn =:= "fxshr") of
                                        true -> ">>";
                                        false -> case ((Hn =:= "<") orelse (Hn =:= "fx<") orelse (Hn =:= "f64<")) of
                                            true -> "<";
                                            false -> case ((Hn =:= "<=") orelse (Hn =:= "fx<=") orelse (Hn =:= "f64<=")) of
                                                true -> "<=";
                                                false -> case ((Hn =:= ">") orelse (Hn =:= "fx>") orelse (Hn =:= "f64>")) of
                                                    true -> ">";
                                                    false -> case ((Hn =:= ">=") orelse (Hn =:= "fx>=") orelse (Hn =:= "f64>=")) of
                                                        true -> ">=";
                                                        false -> case ((Hn =:= "=") orelse (Hn =:= "fx=") orelse (Hn =:= "f64=")) of
                                                            true -> "==";
                                                            false -> nil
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

%% Check whether a Go infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
xar_go_cmp_op_p(Op) ->
    ((Op =:= "<") orelse
        (Op =:= "<=") orelse
        (Op =:= ">") orelse
        (Op =:= ">=") orelse
        (Op =:= "==")).

%% Expand variadic Alien comparisons into pairwise Go `&&` conjunctions.
xar_go_render_cmp_chain(Op, Vals, Acc) ->
    case ((Vals =:= nil orelse Vals =:= []) orelse al_null(al_cdr(Vals))) of
        true -> ("(" ++ string_join(lists:reverse(Acc), " && ") ++ ")");
        false ->
            xar_go_render_cmp_chain(
                Op,
                al_cdr(Vals),
                al_cons(("(" ++ al_car(Vals) ++ " " ++ Op ++ " " ++ al_car(al_cdr(Vals)) ++ ")"), Acc)
            )
    end.

%% Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains.
xar_go_render_infix_raw(Hn, Args, Env, Stbl) ->
    Op = xar_go_infix_op(Hn),
    N = xar_proper_list_len(Args),
    case (N =:= 0) of
        true -> case ((Hn =:= "+") orelse (Hn =:= "fx+") orelse (Hn =:= "f64+")) of
            true -> "0";
            false -> case ((Hn =:= "*") orelse (Hn =:= "fx*") orelse (Hn =:= "f64*")) of
                true -> "1";
                false -> (xar_go_sanitize_ident(Hn, xar_env_kw(Env)) ++ "()")
            end
        end;
        false -> case (N =:= 1) of
            true -> A0 = xar_go_render_expr(al_car(Args), Env, Stbl),
            case ((Hn =:= "-") orelse (Hn =:= "fx-") orelse (Hn =:= "f64-")) of
                true -> ("(-" ++ xar_go_wrap_recv(A0) ++ ")");
                false -> case ((Hn =:= "+") orelse
                    (Hn =:= "fx+") orelse
                    (Hn =:= "f64+") orelse
                    (Hn =:= "*") orelse
                    (Hn =:= "fx*") orelse
                    (Hn =:= "f64*")) of
                    true -> A0;
                    false -> (xar_go_sanitize_ident(Hn, xar_env_kw(Env)) ++ "(" ++ A0 ++ ")")
                end
            end;
            false -> case (al_truthy(xar_go_cmp_op_p(Op)) andalso (N >= 3)) of
                true -> xar_go_render_cmp_chain(Op, xar_go_render_expr_list(Args, Env, Stbl, nil), nil);
                false -> case (al_truthy(xar_str_eq2(Hn, "fxshl", "fxshr")) andalso (N =:= 2)) of
                    true -> A0_1 = xar_go_render_expr(al_car(Args), Env, Stbl),
                    A1 = xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl),
                    Fn = case (Hn =:= "fxshl") of
                        true -> "alShl";
                        false -> "alShr"
                    end,
                    (Fn ++ "(" ++ A0_1 ++ ", " ++ A1 ++ ")");
                    false -> Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
                    ("(" ++ string_join(Vals, (" " ++ Op ++ " ")) ++ ")")
                end
            end
        end
    end.

%% Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics.
xar_go_render_infix(Hn, Args, Env, Stbl) ->
    S = xar_go_render_infix_raw(Hn, Args, Env, Stbl),
    case (al_truthy(xar_fx_wrap_op_p(Hn)) andalso (xar_proper_list_len(Args) >= 1)) of
        true -> ("alWrap(" ++ S ++ ")");
        false -> S
    end.

%% Render a list of argument expressions into Go expression strings, tolerating improper tails.
xar_go_render_expr_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_go_render_expr_list(
                al_cdr(Xs),
                Env,
                Stbl,
                al_cons(xar_go_render_expr(al_car(Xs), Env, Stbl), Acc)
            );
            false -> lists:reverse(al_cons(xar_go_render_expr(Xs, Env, Stbl), Acc))
        end
    end.

%% Pair alternating key/value Go expressions into `k: v` entries for a Go map literal.
% -spec xar_go_render_map_pairs(xar_strlist(), xar_strlist()) -> xar_strlist().
xar_go_render_map_pairs(Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Vals),
            V = al_list_head_or(al_cdr(Vals), "nil"),
            Rem = case al_pairp(al_cdr(Vals)) of
                true -> al_cdr(al_cdr(Vals));
                false -> nil
            end,
            xar_go_render_map_pairs(Rem, al_cons((K ++ ": " ++ V), Acc))
    end.

%% Render `(map k1 v1 ...)` as a Go `map[any]any{...}` composite literal.
xar_go_render_map_expr(Args, Env, Stbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> "map[any]any{}";
        false ->
            Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
            Pairs = xar_go_render_map_pairs(Vals, nil),
            xar_fmt_delim("map[any]any{", "}", Pairs, "\t", true, 96)
    end.

%% Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries.
xar_go_struct_lit_fields(Fnames, Vals, Kw, Acc) ->
    case ((Fnames =:= nil orelse Fnames =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            Fnm = xar_go_field_name(al_str(al_car(Fnames)), Kw),
            xar_go_struct_lit_fields(
                al_cdr(Fnames),
                al_cdr(Vals),
                Kw,
                al_cons((Fnm ++ ": " ++ al_car(Vals)), Acc)
            )
    end.

%% Resolve a Go ADT variant struct name, applying any disambiguated `<Name>Variant` rename recorded
%% for multi-variant ADTs that share a variant name with their parent interface.
xar_go_adt_vname(Hn, Env, Stbl, Kw) ->
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    Ren = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__go_vrename_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    case is_list(Ren) of
        true -> Ren;
        false -> xar_go_lookup_pascal(Hn, Env, Stbl, Kw)
    end.

%% Extract the `[T1, T2]` generic type-argument suffix from an instantiated Go type string `ty-str`
%% when it matches `adt-name[...]`, or return `""` otherwise.
xar_go_extract_targs(TyStr, AdtName) ->
    case (is_list(TyStr) andalso
        is_list(AdtName) andalso
        (al_len(TyStr) > al_len(AdtName)) andalso
        al_truthy(string_eq_at(TyStr, 0, (AdtName ++ "[")))) of
        true -> al_sub(TyStr, al_len(AdtName), al_len(TyStr));
        false -> ""
    end.

%% Render an ADT variant constructor call as a Go composite struct literal, applying any multi-variant
%% rename and expected generic type-argument instantiation (e.g. `GBoxVariant[int64]`).
xar_go_render_adt_lit_ty(Hn, Args, Env, Stbl, ExpTy) ->
    {values, Ak, Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    Kw = xar_env_kw(Env),
    Vname0 = xar_go_adt_vname(Hn, Env, Stbl, Kw),
    AdtTname = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__go_vgeneric_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    Targs = case (not (AdtTname =:= nil orelse AdtTname =:= [])) of
        true -> xar_go_extract_targs(ExpTy, AdtTname);
        false -> xar_go_extract_targs(ExpTy, Vname0)
    end,
    Vname = (Vname0 ++ Targs),
    Fnames = case (Bk =:= nil orelse Bk =:= []) of
        true -> nil;
        false -> maps:get(Bk, Stbl, nil)
    end,
    Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
    Vn = xar_proper_list_len(Vals),
    Fn = xar_proper_list_len(Fnames),
    case (Vn =:= 0) of
        true -> (Vname ++ "{}");
        false -> case (Vn =:= Fn) of
            true -> (Vname ++ "{" ++ xar_go_struct_lit_fields(Fnames, Vals, Kw, nil) ++ "}");
            false -> (Vname ++ "{" ++ string_join(Vals, ", ") ++ "}")
        end
    end.

%% Render an ADT variant constructor call as a Go composite struct literal, naming fields when arity matches.
xar_go_render_adt_lit(Hn, Args, Env, Stbl) ->
    xar_go_render_adt_lit_ty(Hn, Args, Env, Stbl, nil).

%% Render function call arguments in Go while passing expected parameter types to direct generic ADT
%% constructor calls and bare zero-field ADT constructors so Go structs receive their type instantiation.
xar_go_render_call_args(Xs, Ptys, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> A = al_car(Xs),
            Et = case (is_list(Ptys) andalso Ptys =/= []) of
                true -> al_car(Ptys);
                false -> nil
            end,
            RemPt = case ((is_list(Ptys) andalso Ptys =/= []) andalso al_pairp(al_cdr(Ptys))) of
                true -> al_cdr(Ptys);
                false -> Ptys
            end,
            S = case ((not (Et =:= nil orelse Et =:= [])) andalso
                (is_list(A) andalso A =/= []) andalso
                is_atom(al_car(A)) andalso
                al_truthy(xar_adt_ctor_head_p(al_str(al_car(A)), Env, Stbl))) of
                true -> xar_go_render_adt_lit_ty(
                    al_str(al_car(A)),
                    al_cdr(A),
                    Env,
                    Stbl,
                    xar_go_render_type(Et, xar_env_kw(Env), Env, Stbl)
                );
                false -> case ((not (Et =:= nil orelse Et =:= [])) andalso
                    is_atom(A) andalso
                    al_null(maps:get(al_str(A), xar_env_rmap(Env), nil)) andalso
                    al_truthy(xar_adt_zero_field_in_p(A, Env, Stbl))) of
                    true -> xar_go_render_adt_lit_ty(
                        al_str(A),
                        nil,
                        Env,
                        Stbl,
                        xar_go_render_type(Et, xar_env_kw(Env), Env, Stbl)
                    );
                    false -> xar_go_render_expr(A, Env, Stbl)
                end
            end,
            xar_go_render_call_args(al_cdr(Xs), RemPt, Env, Stbl, al_cons(S, Acc));
            false -> lists:reverse(al_cons(xar_go_render_expr(Xs, Env, Stbl), Acc))
        end
    end.

%% Identify special form heads that local variables must not shadow as ordinary Go function calls.
xar_go_special_head_p(Hn) ->
    case xar_special_head_p(Hn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Hn =:= "quasiquote") orelse
                (Hn =:= "unquote") orelse
                (Hn =:= "unquote-splicing") orelse
                (Hn =:= "catch-return") orelse
                (Hn =:= "return-val") orelse
                (Hn =:= "values"))
    end.

%% Detect statement-like compound forms so postcondition wrappers know when to use an IIFE instead of a simple binding.
xar_go_compound_form_p(E) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case is_atom(al_car(E)) of
                true ->
                    begin
                        Hn = al_str(al_car(E)),
                        ((Hn =:= "let") orelse
                            (Hn =:= "par-let") orelse
                            (Hn =:= "let*") orelse
                            (Hn =:= "mv-let") orelse
                            (Hn =:= "bind") orelse
                            (Hn =:= "progn") orelse
                            (Hn =:= "with-arena") orelse
                            (Hn =:= "if") orelse
                            (Hn =:= "cond") orelse
                            (Hn =:= "case") orelse
                            (Hn =:= "match") orelse
                            (Hn =:= "recv-match") orelse
                            (Hn =:= "error") orelse
                            (Hn =:= "catch-return") orelse
                            (Hn =:= "return-val") orelse
                            (Hn =:= "setq") orelse
                            (Hn =:= "while") orelse
                            (Hn =:= "->>"))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression,
%% clearing any enclosing concrete return type so nested ADT literals are not mis-instantiated.
xar_go_render_iife(Expr, Env, Stbl) ->
    StblAny = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> al_put(Stbl, "__go_cur_ret_ty", nil)
    end,
    Bstr = xar_go_render_stmts([Expr], "ret", 1, Env, StblAny, nil, nil),
    ("func() any {\n" ++ Bstr ++ "}()").

%% Render a `(lambda ((x T) y) [-> RetType] body...)` form as a Go anonymous `func(...) RetType { ... }` literal.
xar_go_render_lambda_expr(Params, Rest, Env, Stbl) ->
    {values, HasRet, RawRet, Body} = xar_split_defun_body(Rest),
    {values, Pnames, Ptypes, HasRest, _Preqs, _Uniqs, Env2} = xar_go_bind_params(Params, nil, Env, Stbl),
    {values, RetTyExpr, _Hrp, _Rpred} = case al_truthy(HasRet) of
        true -> xar_split_ret_refinement_tp(RawRet, Stbl, xar_eff_tpset(nil, Stbl), xar_env_to_mod_ctx(Env));
        false -> {values, nil, nil, nil}
    end,
    Kw = xar_env_kw(Env),
    Pstr = xar_go_fmt_params(Pnames, Ptypes, HasRest, nil),
    MultiRet = case al_truthy(HasRet) of true -> xar_go_multi_ret_ty_p(RetTyExpr); false -> nil end,
    RetAnn = case al_truthy(HasRet) of
        true -> xar_go_render_ret_type_tp(RetTyExpr, Kw, Env2, Stbl, nil);
        false -> "any"
    end,
    RetMode = case ((RetAnn =:= "any") orelse (al_len(RetAnn) =:= 0)) of
        true -> "ret";
        false -> "ret-typed"
    end,
    StblBody = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> case ((RetMode =:= "ret-typed") andalso (not al_truthy(MultiRet))) of
            true -> al_put(Stbl, "__go_cur_ret_ty", RetAnn);
            false -> al_put(Stbl, "__go_cur_ret_ty", nil)
        end
    end,
    RetSp = case (al_len(RetAnn) =:= 0) of
        true -> "";
        false -> (" " ++ RetAnn)
    end,
    B1 = case (Body =:= nil orelse Body =:= []) of
        true -> [nil];
        false -> Body
    end,
    Bstr = xar_go_render_stmts(B1, RetMode, 1, Env2, StblBody, MultiRet, nil),
    ("func(" ++ Pstr ++ ")" ++ RetSp ++ " {\n" ++ Bstr ++ "}").

%% Render a Go expression in tail return position, propagating the enclosing function's concrete
%% return type into direct and zero-field generic ADT constructors when present.
xar_go_render_ret_expr(Expr, Env, Stbl) ->
    Rty = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__go_cur_ret_ty", Stbl, nil)
    end,
    case (is_list(Rty) andalso
        (al_len(Rty) > 0) andalso
        (is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        al_truthy(xar_adt_ctor_head_p(al_str(al_car(Expr)), Env, Stbl))) of
        true -> xar_go_render_adt_lit_ty(al_str(al_car(Expr)), al_cdr(Expr), Env, Stbl, Rty);
        false -> case (is_list(Rty) andalso
            (al_len(Rty) > 0) andalso
            is_atom(Expr) andalso
            al_null(maps:get(al_str(Expr), xar_env_rmap(Env), nil)) andalso
            al_truthy(xar_adt_zero_field_in_p(Expr, Env, Stbl))) of
            true -> xar_go_render_adt_lit_ty(al_str(Expr), nil, Env, Stbl, Rty);
            false -> xar_go_render_expr(Expr, Env, Stbl)
        end
    end.

%% Render a user function call in Go, passing any prescanned parameter types so direct generic ADT
%% constructor arguments receive their expected Go type instantiation.
xar_go_render_user_call(Hn, Args, Env, Stbl) ->
    Fn = xar_go_env_lookup(Hn, Env, Stbl),
    Cm = xar_env_curmod(Env),
    Low = string:lowercase(Hn),
    Ptys = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            H1 = case (Cm =:= nil orelse Cm =:= []) of
                true -> nil;
                false -> maps:get(("__go_fn_ptys_" ++ Cm ++ "/" ++ Low), Stbl, nil)
            end,
            case (not (H1 =:= nil orelse H1 =:= [])) of
                true -> H1;
                false -> maps:get(("__go_fn_ptys_" ++ Low), Stbl, nil)
            end
    end,
    Vals = case (Ptys =:= nil orelse Ptys =:= []) of
        true -> xar_go_render_expr_list(Args, Env, Stbl, nil);
        false -> xar_go_render_call_args(Args, Ptys, Env, Stbl, nil)
    end,
    xar_fmt_delim((Fn ++ "("), ")", Vals, "\t", true, 96).

%% Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls.
xar_go_render_builtin_expr(Expr, Env, Stbl) ->
    Hd = al_car(Expr),
    Args = al_cdr(Expr),
    Hn = al_str(Hd),
    N = xar_proper_list_len(Args),
    case ((not al_truthy(xar_go_special_head_p(Hn))) andalso
        (not al_null(maps:get(Hn, xar_env_rmap(Env), nil)))) of
        true -> xar_go_render_user_call(Hn, Args, Env, Stbl);
        false -> case (Hn =:= "quote") of
            true -> case (is_list(Args) andalso Args =/= []) of
                true -> xar_go_render_quote(al_car(Args));
                false -> "nil"
            end;
            false -> case (Hn =:= "quasiquote") of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> ("alQuasiquote(" ++ xar_go_render_qq(al_car(Args), Env, Stbl, 1) ++ ")");
                    false -> "nil"
                end;
                false -> case ((Hn =:= "unquote") andalso (N =:= 1)) of
                    true -> ("alUnquote(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                    false -> case ((Hn =:= "unquote-splicing") andalso (N =:= 1)) of
                        true -> ("alUnquoteSplice(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                        false -> case (Hn =:= "->>") of
                            true -> xar_go_render_expr(xar_desugar_thread(Args, Env), Env, Stbl);
                            false -> case (Hn =:= "__xa_vec_lit") of
                                true -> xar_fmt_delim("[]any{", "}", xar_go_render_expr_list(Args, Env, Stbl, nil), "\t", true, 96);
                                false -> case al_truthy(xar_str_eq2(Hn, "and", "or")) of
                                    true -> xar_go_render_andor(Hn, Args, Env, Stbl);
                                    false -> case ((Hn =:= "eq") andalso (N =:= 2)) of
                                        true -> ("alEq(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                        false -> case ((Hn =:= "equal") andalso (N =:= 2)) of
                                            true -> ("alEqual(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                            false -> case (al_truthy(xar_str_eq2(Hn, "/", "fx/")) andalso (N >= 2)) of
                                                true -> Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                Folded = xar_render_helper_fold("alDiv", al_cdr(Vals), al_car(Vals)),
                                                case (Hn =:= "fx/") of
                                                    true -> ("alWrap(" ++ Folded ++ ")");
                                                    false -> Folded
                                                end;
                                                false -> case (al_truthy(xar_str_eq2(Hn, "mod", "fxmod")) andalso (N >= 2)) of
                                                    true -> Vals_1 = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                    xar_render_helper_fold("alMod", al_cdr(Vals_1), al_car(Vals_1));
                                                    false -> case al_truthy(xar_go_infix_op(Hn)) of
                                                        true -> xar_go_render_infix(Hn, Args, Env, Stbl);
                                                        false -> case ((Hn =:= "not") andalso (N =:= 1)) of
                                                            true -> xar_go_render_cond(Expr, Env, Stbl);
                                                            false -> case ((Hn =:= "null") andalso (N =:= 1)) of
                                                                true -> ("(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ " == nil)");
                                                                false -> case ((Hn =:= "if") andalso (N >= 2)) of
                                                                    true -> C = xar_go_render_cond(al_car(Args), Env, Stbl),
                                                                    Th = xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl),
                                                                    El = case (N >= 3) of
                                                                        true -> xar_go_render_expr(al_car(al_cdr(al_cdr(Args))), Env, Stbl);
                                                                        false -> "nil"
                                                                    end,
                                                                    case (al_truthy(xar_str_contains_p(C, "\n")) orelse
                                                                        al_truthy(xar_str_contains_p(Th, "\n")) orelse
                                                                        al_truthy(xar_str_contains_p(El, "\n"))) of
                                                                        true -> xar_go_render_iife(Expr, Env, Stbl);
                                                                        false -> ("func() any { if " ++ C ++ " { return " ++ Th ++ " }; return " ++ El ++ " }()")
                                                                    end;
                                                                    false -> case (((Hn =:= "at") orelse (Hn =:= "char-code-at") orelse (Hn =:= "byte")) andalso (N =:= 2)) of
                                                                        true -> ("alAt(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                        false -> case (((Hn =:= "vec-ref") orelse
                                                                                (Hn =:= "i64-vec-ref") orelse
                                                                                (Hn =:= "f64-vec-ref") orelse
                                                                                (Hn =:= "f32-vec-ref") orelse
                                                                                (Hn =:= "i32-vec-ref") orelse
                                                                                (Hn =:= "u8-vec-ref")) andalso
                                                                            (N =:= 2)) of
                                                                            true -> ("alVecRef(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                            false -> case (((Hn =:= "i64-vec-from-list") orelse
                                                                                    (Hn =:= "f64-vec-from-list") orelse
                                                                                    (Hn =:= "f32-vec-from-list") orelse
                                                                                    (Hn =:= "i32-vec-from-list") orelse
                                                                                    (Hn =:= "u8-vec-from-list")) andalso
                                                                                (N =:= 1)) of
                                                                                true -> ("alVecFromList(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                false -> case (((Hn =:= "i64-vec-sum") orelse
                                                                                        (Hn =:= "f64-vec-sum") orelse
                                                                                        (Hn =:= "f32-vec-sum") orelse
                                                                                        (Hn =:= "i32-vec-sum") orelse
                                                                                        (Hn =:= "u8-vec-sum")) andalso
                                                                                    (N =:= 1)) of
                                                                                    true -> ("alVecSum(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                    false -> case (al_truthy(xar_str_eq2(Hn, "map-get", "get")) andalso (N =:= 2)) of
                                                                                        true -> ("alGet(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "map-get-or", "get-or")) andalso (N =:= 3)) of
                                                                                            true -> ("alMapGetOr(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                            false -> case (al_truthy(xar_str_eq2(Hn, "vec-get-or", "pvec-get-or")) andalso (N =:= 3)) of
                                                                                                true -> ("alVecGetOr(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                false -> case ((Hn =:= "list-head-or") andalso (N =:= 2)) of
                                                                                                    true -> ("alListHeadOr(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                    false -> case (al_truthy(xar_str_eq2(Hn, "map-has", "has")) andalso (N =:= 2)) of
                                                                                                        true -> ("alHas(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "map-put", "put")) andalso (N =:= 3)) of
                                                                                                            true -> ("alPut(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                            false -> case (al_truthy(xar_str_eq2(Hn, "map-del", "del")) andalso (N =:= 2)) of
                                                                                                                true -> ("alDel(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                false -> case (((Hn =:= "slice") orelse (Hn =:= "substring") orelse (Hn =:= "sub")) andalso (N =:= 3)) of
                                                                                                                    true -> ("alSub(" ++ string_join(xar_go_render_expr_list(Args, Env, Stbl, nil), ", ") ++ ")");
                                                                                                                    false -> case (((Hn =:= "string-length") orelse
                                                                                                                            (Hn =:= "vec-len") orelse
                                                                                                                            (Hn =:= "map-len") orelse
                                                                                                                            (Hn =:= "length") orelse
                                                                                                                            (Hn =:= "slice-len") orelse
                                                                                                                            (Hn =:= "i64-vec-len") orelse
                                                                                                                            (Hn =:= "f64-vec-len") orelse
                                                                                                                            (Hn =:= "f32-vec-len") orelse
                                                                                                                            (Hn =:= "i32-vec-len") orelse
                                                                                                                            (Hn =:= "u8-vec-len") orelse
                                                                                                                            (Hn =:= "len")) andalso
                                                                                                                        (N =:= 1)) of
                                                                                                                        true -> ("alLen(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                        false -> case al_truthy(xar_str_eq2(Hn, "string-append", "cat")) of
                                                                                                                            true -> Vals_2 = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                            case (Vals_2 =:= nil orelse Vals_2 =:= []) of
                                                                                                                                true -> "\"\"";
                                                                                                                                false -> case al_null(al_cdr(Vals_2)) of
                                                                                                                                    true -> al_car(Vals_2);
                                                                                                                                    false -> ("alCat(" ++ string_join(Vals_2, ", ") ++ ")")
                                                                                                                                end
                                                                                                                            end;
                                                                                                                            false -> case ((Hn =:= "str") andalso (N =:= 1)) of
                                                                                                                                true -> ("alStr(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                false -> case (al_truthy(xar_str_eq2(Hn, "string-to-symbol", "sym")) andalso (N =:= 1)) of
                                                                                                                                    true -> ("alSym(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                    false -> case ((Hn =:= "int") andalso (N =:= 1)) of
                                                                                                                                        true -> ("alInt(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                        false -> case ((Hn =:= "cons") andalso (N =:= 2)) of
                                                                                                                                            true -> ("alCons(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                            false -> case ((Hn =:= "car") andalso (N =:= 1)) of
                                                                                                                                                true -> ("alHead(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                false -> case ((Hn =:= "cdr") andalso (N =:= 1)) of
                                                                                                                                                    true -> ("alTail(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                    false -> case ((Hn =:= "cadr") andalso (N =:= 1)) of
                                                                                                                                                        true -> ("alHead(alTail(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ "))");
                                                                                                                                                        false -> case ((Hn =:= "cddr") andalso (N =:= 1)) of
                                                                                                                                                            true -> ("alTail(alTail(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ "))");
                                                                                                                                                            false -> case ((Hn =:= "list") andalso (N =:= 0)) of
                                                                                                                                                                true -> "nil";
                                                                                                                                                                false -> case al_truthy(xar_str_eq2(Hn, "list", "vec")) of
                                                                                                                                                                    true -> xar_fmt_delim("[]any{", "}", xar_go_render_expr_list(Args, Env, Stbl, nil), "\t", true, 96);
                                                                                                                                                                    false -> case ((Hn =:= "make-map") andalso (N =:= 0)) of
                                                                                                                                                                        true -> "map[any]any{}";
                                                                                                                                                                        false -> case (Hn =:= "map") of
                                                                                                                                                                            true -> xar_go_render_map_expr(Args, Env, Stbl);
                                                                                                                                                                            false -> case ((Hn =:= "funcall") andalso (N >= 1)) of
                                                                                                                                                                                true -> F = xar_go_wrap_recv(xar_go_render_expr(al_car(Args), Env, Stbl)),
                                                                                                                                                                                RestVals = xar_go_render_expr_list(al_cdr(Args), Env, Stbl, nil),
                                                                                                                                                                                (F ++ "(" ++ string_join(RestVals, ", ") ++ ")");
                                                                                                                                                                                false -> case ((Hn =:= "apply") andalso (N =:= 2)) of
                                                                                                                                                                                    true -> ("alApply(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ", " ++ xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl) ++ ")");
                                                                                                                                                                                    false -> case ((Hn =:= "future") andalso (N >= 1)) of
                                                                                                                                                                                        true -> Bstr = xar_go_render_stmts(Args, "ret", 1, Env, Stbl, nil, nil),
                                                                                                                                                                                        ("alFuture(func() any {\n" ++ Bstr ++ "})");
                                                                                                                                                                                        false -> case ((Hn =:= "force") andalso (N =:= 1)) of
                                                                                                                                                                                            true -> ("alForce(" ++ xar_go_render_expr(al_car(Args), Env, Stbl) ++ ")");
                                                                                                                                                                                            false -> case (Hn =:= "values") of
                                                                                                                                                                                                true -> Vals_3 = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                case (Vals_3 =:= nil orelse Vals_3 =:= []) of
                                                                                                                                                                                                    true -> "nil";
                                                                                                                                                                                                    false -> case al_null(al_cdr(Vals_3)) of
                                                                                                                                                                                                        true -> al_car(Vals_3);
                                                                                                                                                                                                        false -> ("alValues(" ++ string_join(Vals_3, ", ") ++ ")")
                                                                                                                                                                                                    end
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case (Hn =:= "lambda") of
                                                                                                                                                                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                        true -> xar_go_render_lambda_expr(al_car(Args), al_cdr(Args), Env, Stbl);
                                                                                                                                                                                                        false -> xar_go_render_lambda_expr(nil, nil, Env, Stbl)
                                                                                                                                                                                                    end;
                                                                                                                                                                                                    false -> case (Hn =:= "catch-return") of
                                                                                                                                                                                                        true -> Bstr_1 = xar_go_render_stmts(
                                                                                                                                                                                                            case (Args =:= nil orelse Args =:= []) of
                                                                                                                                                                                                                true -> [nil];
                                                                                                                                                                                                                false -> Args
                                                                                                                                                                                                            end,
                                                                                                                                                                                                            "ret",
                                                                                                                                                                                                            1,
                                                                                                                                                                                                            Env,
                                                                                                                                                                                                            Stbl,
                                                                                                                                                                                                            nil,
                                                                                                                                                                                                            nil
                                                                                                                                                                                                        ),
                                                                                                                                                                                                        ("alCatchReturn(func() any {\n" ++ Bstr_1 ++ "})");
                                                                                                                                                                                                        false -> case (Hn =:= "return-val") of
                                                                                                                                                                                                            true -> ("alReturnVal(" ++ case (Args =:= nil orelse Args =:= []) of
    true -> "nil";
    false -> xar_go_render_expr(al_car(Args), Env, Stbl)
end ++ ")");
                                                                                                                                                                                                            false -> case (Hn =:= "error") of
                                                                                                                                                                                                                true -> Vals_4 = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                ("func() any { panic(" ++ al_list_head_or(Vals_4, "\"error\"") ++ ") }()");
                                                                                                                                                                                                                false -> case ((Hn =:= "let") orelse
                                                                                                                                                                                                                    (Hn =:= "par-let") orelse
                                                                                                                                                                                                                    (Hn =:= "let*") orelse
                                                                                                                                                                                                                    (Hn =:= "mv-let") orelse
                                                                                                                                                                                                                    (Hn =:= "bind") orelse
                                                                                                                                                                                                                    (Hn =:= "progn") orelse
                                                                                                                                                                                                                    (Hn =:= "with-arena") orelse
                                                                                                                                                                                                                    (Hn =:= "cond") orelse
                                                                                                                                                                                                                    (Hn =:= "case") orelse
                                                                                                                                                                                                                    (Hn =:= "match") orelse
                                                                                                                                                                                                                    (Hn =:= "recv-match") orelse
                                                                                                                                                                                                                    (Hn =:= "setq") orelse
                                                                                                                                                                                                                    (Hn =:= "while")) of
                                                                                                                                                                                                                    true -> xar_go_render_iife(Expr, Env, Stbl);
                                                                                                                                                                                                                    false -> case al_truthy(xar_adt_ctor_head_p(Hn, Env, Stbl)) of
                                                                                                                                                                                                                        true -> xar_go_render_adt_lit(Hn, Args, Env, Stbl);
                                                                                                                                                                                                                        false -> xar_go_render_user_call(Hn, Args, Env, Stbl)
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

%% Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls.
xar_go_render_expr(Expr, Env, Stbl) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> "nil";
        false -> case ((Expr =:= true) andalso al_null(maps:get("t", xar_env_rmap(Env), nil))) of
            true -> "true";
            false -> case is_number(Expr) of
                true -> xar_go_int_lit(Expr);
                false -> case is_float(Expr) of
                    true -> xar_go_f64_lit(Expr);
                    false -> case is_list(Expr) of
                        true -> xar_go_escape_str(Expr);
                        false -> case is_atom(Expr) of
                            true -> case (al_null(maps:get(al_str(Expr), xar_env_rmap(Env), nil)) andalso
                                al_truthy(xar_adt_zero_field_in_p(Expr, Env, Stbl))) of
                                true -> (xar_go_adt_vname(al_str(Expr), Env, Stbl, xar_env_kw(Env)) ++ "{}");
                                false -> xar_go_env_lookup(al_str(Expr), Env, Stbl)
                            end;
                            false -> case (is_tuple(Expr) andalso element(1, Expr) =:= al_vec) of
                                true -> xar_fmt_delim(
                                    "[]any{",
                                    "}",
                                    xar_go_render_expr_list(xar_vec_to_list(Expr), Env, Stbl, nil),
                                    "\t",
                                    true,
                                    96
                                );
                                false -> case (is_list(Expr) andalso Expr =/= []) of
                                    true -> Hd = al_car(Expr),
                                    case is_atom(Hd) of
                                        true -> xar_go_render_builtin_expr(Expr, Env, Stbl);
                                        false ->
                                            Fn = xar_go_wrap_recv(xar_go_render_expr(Hd, Env, Stbl)),
                                            Vals = xar_go_render_expr_list(al_cdr(Expr), Env, Stbl, nil),
                                            xar_fmt_delim((Fn ++ "("), ")", Vals, "\t", true, 96)
                                    end;
                                    false -> "nil"
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Compile an `(or p1 p2 ...)` match pattern into a parenthesized Go `||` disjunction of sub-pattern predicates.
xar_go_pat_or(Pats, Scrut, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "false";
                false -> ("(" ++ string_join(lists:reverse(Acc), " || ") ++ ")")
            end;
        false ->
            xar_go_pat_or(
                al_cdr(Pats),
                Scrut,
                Env,
                Stbl,
                al_cons(xar_go_pat_cond(al_car(Pats), Scrut, Env, Stbl), Acc)
            )
    end.

%% Compile a fixed-length `(list ...)` match pattern into nested Go `alIsPair`/`alHead`/`alTail` checks ending in `== nil`.
xar_go_pat_list(Pats, Scrut, Env, Stbl) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> ("(" ++ Scrut ++ " == nil)");
        false ->
            C0 = xar_go_pat_cond(al_car(Pats), ("alHead(" ++ Scrut ++ ")"), Env, Stbl),
            C1 = xar_go_pat_list(al_cdr(Pats), ("alTail(" ++ Scrut ++ ")"), Env, Stbl),
            Parts = case (C0 =:= "true") of
                true -> [("alIsPair(" ++ Scrut ++ ")"), C1];
                false -> [("alIsPair(" ++ Scrut ++ ")"), C0, C1]
            end,
            xar_fmt_bin_chain(Parts, "&&", "\t", 96)
    end.

%% Compile a `(vec ...)` match pattern into a Go `alIsVec` + length check conjoined with indexed element predicates.
xar_go_pat_vec(Pats, Idx, N, Scrut, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true ->
            Hdr = ("alIsVec(" ++ Scrut ++ ") && (alLen(" ++ Scrut ++ ") == " ++ al_str(N) ++ ")"),
            ("(" ++ string_join(al_cons(Hdr, lists:reverse(Acc)), " && ") ++ ")");
        false ->
            xar_go_pat_vec(
                al_cdr(Pats),
                al_wrap((Idx + 1)),
                N,
                Scrut,
                Env,
                Stbl,
                al_cons(xar_go_pat_cond(al_car(Pats), ("alAt(" ++ Scrut ++ ", " ++ al_str(Idx) ++ ")"), Env, Stbl), Acc)
            )
    end.

%% Check whether a Go scrutinee variable already has static struct type matching `sname` (either exact
%% `sname` or instantiated generic `sname[...]`), enabling direct field access on 1-variant structs.
xar_go_scrut_is_struct_p(Scrut, Sname, Stbl) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false ->
            Lt = maps:get(("__go_ltype_" ++ Scrut), Stbl, nil),
            case is_list(Lt) of
                true ->
                    case (Lt =:= Sname) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (al_len(Lt) > al_len(Sname)) of
                                true ->
                                    string_eq_at(Lt, 0, (Sname ++ "["));
                                false -> nil
                            end
                    end;
                false -> nil
            end
    end.

%% Check whether an ADT variant belongs to a single-variant same-name ADT emitted as a concrete Go struct
%% without a wrapper interface.
xar_go_single_adt_p(Hn, Env, Stbl) ->
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    ((not (Ak =:= nil orelse Ak =:= [])) andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key(("__go_single_" ++ Ak), Stbl)).

%% Compile struct or ADT pattern sub-patterns into Go field predicates, using direct field selection
%% when the scrutinee already has the concrete struct type and type assertions otherwise.
xar_go_pat_struct_fields(Sname, Direct, WrapAny, Fields, Args, Scrut, Env, Stbl, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            F = xar_go_field_name(al_str(al_car(Fields)), xar_go_stbl_kw(Stbl)),
            Facc = case al_truthy(Direct) of
                true -> (Scrut ++ "." ++ F);
                false -> case al_truthy(WrapAny) of
                    true -> ("any(" ++ Scrut ++ ").(" ++ Sname ++ ")." ++ F);
                    false -> (Scrut ++ ".(" ++ Sname ++ ")." ++ F)
                end
            end,
            Sub = xar_go_pat_cond(al_car(Args), Facc, Env, Stbl),
            xar_go_pat_struct_fields(
                Sname,
                Direct,
                WrapAny,
                al_cdr(Fields),
                al_cdr(Args),
                Scrut,
                Env,
                Stbl,
                case (Sub =:= "true") of
                    true -> Acc;
                    false -> al_cons(Sub, Acc)
                end
            )
    end.

%% Resolve the Go struct/variant type name for a `match` pattern, applying any multi-variant rename
%% and propagating generic type arguments from the scrutinee's static Go type when available.
xar_go_pat_struct_name(Hn, Scrut, Env, Stbl, Kw) ->
    Vname0 = xar_go_adt_vname(Hn, Env, Stbl, Kw),
    {values, Ak, _Bk, _M, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
    AdtTname = case ((not (Ak =:= nil orelse Ak =:= [])) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__go_vgeneric_" ++ Ak), Stbl, nil);
        false -> nil
    end,
    Lt = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get(("__go_ltype_" ++ Scrut), Stbl, nil)
    end,
    Targs = case ((not (AdtTname =:= nil orelse AdtTname =:= [])) andalso is_list(Lt)) of
        true -> xar_go_extract_targs(Lt, AdtTname);
        false -> ""
    end,
    (Vname0 ++ Targs).

%% Compile a struct or ADT variant pattern into a zero-import Go type-assertion check (or direct match
%% when the scrutinee already holds a 1-variant concrete struct) conjoined with field predicates.
xar_go_pat_struct(Hn, Fields, Args, Scrut, Env, Stbl) ->
    Kw = xar_go_stbl_kw(Stbl),
    Sname = xar_go_pat_struct_name(Hn, Scrut, Env, Stbl, Kw),
    IsSingle = xar_go_single_adt_p(Hn, Env, Stbl),
    Direct = case al_truthy(IsSingle) of
        true ->
            xar_go_scrut_is_struct_p(Scrut, Sname, Stbl);
        false -> nil
    end,
    Hdr = case al_truthy(Direct) of
        true -> "true";
        false -> case al_truthy(IsSingle) of
            true -> ("func() bool { _, ok := any(" ++ Scrut ++ ").(" ++ Sname ++ "); return ok }()");
            false -> ("func() bool { _, ok := " ++ Scrut ++ ".(" ++ Sname ++ "); return ok }()")
        end
    end,
    Subs = xar_go_pat_struct_fields(Sname, Direct, IsSingle, Fields, Args, Scrut, Env, Stbl, nil),
    case (Subs =:= nil orelse Subs =:= []) of
        true -> Hdr;
        false -> case al_truthy(Direct) of
            true -> case al_null(al_cdr(Subs)) of
                true -> al_car(Subs);
                false -> ("(" ++ string_join(Subs, " && ") ++ ")")
            end;
            false -> ("(" ++ string_join(al_cons(Hdr, Subs), " && ") ++ ")")
        end
    end.

%% Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values.
xar_go_pat_quote_eq(Q, Scrut) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> ("(" ++ Scrut ++ " == nil)");
        false -> case (Q =:= true) of
            true -> ("(" ++ Scrut ++ " == true)");
            false -> case (is_number(Q) orelse al_truthy(xar_finite_f64_p(Q)) orelse is_list(Q) orelse is_atom(Q)) of
                true -> ("(" ++ Scrut ++ " == " ++ xar_go_render_quote(Q) ++ ")");
                false -> ("alEqual(" ++ Scrut ++ ", " ++ xar_go_render_quote(Q) ++ ")")
            end
        end
    end.

%% Compile a single Alien `match` pattern into a Go boolean predicate expression over the scrutinee.
xar_go_pat_cond(Pat, Scrut, Env, Stbl) ->
    case (Pat =:= nil orelse Pat =:= []) of
        true -> ("(" ++ Scrut ++ " == nil)");
        false -> case (Pat =:= true) of
            true -> ("(" ++ Scrut ++ " == true)");
            false -> case is_number(Pat) of
                true -> ("(" ++ Scrut ++ " == " ++ xar_go_int_lit(Pat) ++ ")");
                false -> case is_float(Pat) of
                    true -> case al_truthy(xar_finite_f64_p(Pat)) of
                        true -> ("(" ++ Scrut ++ " == " ++ xar_go_f64_lit(Pat) ++ ")");
                        false -> ("alEqual(" ++ Scrut ++ ", " ++ xar_go_f64_lit(Pat) ++ ")")
                    end;
                    false -> case is_list(Pat) of
                        true -> ("(" ++ Scrut ++ " == " ++ xar_go_escape_str(Pat) ++ ")");
                        false -> case is_atom(Pat) of
                            true -> Nm = al_str(Pat),
                            case (Nm =:= "nil") of
                                true -> ("(" ++ Scrut ++ " == nil)");
                                false -> case (Nm =:= "t") of
                                    true -> ("(" ++ Scrut ++ " == true)");
                                    false -> case al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl)) of
                                        true -> xar_go_pat_struct(Nm, nil, nil, Scrut, Env, Stbl);
                                        false -> "true"
                                    end
                                end
                            end;
                            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                                true -> "true";
                                false -> case (is_atom(al_car(Pat)) andalso (al_car(Pat) =:= quote)) of
                                    true -> xar_go_pat_quote_eq(al_car(al_cdr(Pat)), Scrut);
                                    false -> case (is_atom(al_car(Pat)) andalso (al_car(Pat) =:= '__xa_vec_lit')) of
                                        true -> ("alEqual(" ++ Scrut ++ ", " ++ xar_go_render_quote(Pat) ++ ")");
                                        false -> case is_atom(al_car(Pat)) of
                                            true -> Hn = al_str(al_car(Pat)),
                                            Args = al_cdr(Pat),
                                            case (Hn =:= "or") of
                                                true -> xar_go_pat_or(Args, Scrut, Env, Stbl, nil);
                                                false -> case (Hn =:= "cons") of
                                                    true -> case (xar_proper_list_len(Args) =:= 2) of
                                                        true -> ("(alIsPair(" ++ Scrut ++ ") && " ++ xar_go_pat_cond(al_car(Args), ("alHead(" ++ Scrut ++ ")"), Env, Stbl) ++ " && " ++ xar_go_pat_cond(al_car(al_cdr(Args)), ("alTail(" ++ Scrut ++ ")"), Env, Stbl) ++ ")");
                                                        false -> "false"
                                                    end;
                                                    false -> case (Hn =:= "list") of
                                                        true -> xar_go_pat_list(Args, Scrut, Env, Stbl);
                                                        false -> case (Hn =:= "vec") of
                                                            true -> xar_go_pat_vec(Args, 0, xar_proper_list_len(Args), Scrut, Env, Stbl, nil);
                                                            false -> case al_truthy(xar_stbl_has_in_p(Hn, Env, Stbl)) of
                                                                true -> xar_go_pat_struct(Hn, xar_stbl_get_fields_in(Hn, Env, Stbl), Args, Scrut, Env, Stbl);
                                                                false -> "false"
                                                            end
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> "false"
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

%% Collect pattern variable bindings from a `(list ...)` pattern by walking nested `alHead`/`alTail` accessors.
xar_go_pat_collect_list_binds(Pats, Access, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            xar_go_pat_collect_list_binds(
                al_cdr(Pats),
                ("alTail(" ++ Access ++ ")"),
                Env,
                Stbl,
                xar_go_pat_collect_binds(al_car(Pats), ("alHead(" ++ Access ++ ")"), Env, Stbl, Acc)
            )
    end.

%% Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors.
xar_go_pat_collect_vec_binds(Pats, Idx, Access, Env, Stbl, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            xar_go_pat_collect_vec_binds(
                al_cdr(Pats),
                al_wrap((Idx + 1)),
                Access,
                Env,
                Stbl,
                xar_go_pat_collect_binds(
                    al_car(Pats),
                    ("alAt(" ++ Access ++ ", " ++ al_str(Idx) ++ ")"),
                    Env,
                    Stbl,
                    Acc
                )
            )
    end.

%% Collect pattern variable bindings from struct or ADT pattern fields via Go field selectors.
xar_go_pat_collect_struct_binds(Sname, Direct, WrapAny, Fields, Args, Access, Env, Stbl, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Acc;
        false ->
            F = xar_go_field_name(al_str(al_car(Fields)), xar_go_stbl_kw(Stbl)),
            Facc = case al_truthy(Direct) of
                true -> (Access ++ "." ++ F);
                false -> case al_truthy(WrapAny) of
                    true -> ("any(" ++ Access ++ ").(" ++ Sname ++ ")." ++ F);
                    false -> (Access ++ ".(" ++ Sname ++ ")." ++ F)
                end
            end,
            xar_go_pat_collect_struct_binds(
                Sname,
                Direct,
                WrapAny,
                al_cdr(Fields),
                al_cdr(Args),
                Access,
                Env,
                Stbl,
                xar_go_pat_collect_binds(al_car(Args), Facc, Env, Stbl, Acc)
            )
    end.

%% Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable.
xar_go_pat_collect_binds(Pat, Access, Env, Stbl, Acc) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse
        (Pat =:= true) orelse
        is_number(Pat) orelse
        is_float(Pat) orelse
        is_list(Pat)) of
        true -> Acc;
        false -> case is_atom(Pat) of
            true -> Nm = al_str(Pat),
            case ((Nm =:= "_") orelse
                (Nm =:= "nil") orelse
                (Nm =:= "t") orelse
                al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl))) of
                true -> Acc;
                false -> al_cons(al_cons(Pat, Access), Acc)
            end;
            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                true -> Acc;
                false -> case (is_atom(al_car(Pat)) andalso
                    ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit') orelse (al_car(Pat) =:= 'or'))) of
                    true -> Acc;
                    false -> case is_atom(al_car(Pat)) of
                        true -> Hn = al_str(al_car(Pat)),
                        Args = al_cdr(Pat),
                        case ((Hn =:= "cons") andalso (xar_proper_list_len(Args) =:= 2)) of
                            true -> xar_go_pat_collect_binds(
                                al_car(al_cdr(Args)),
                                ("alTail(" ++ Access ++ ")"),
                                Env,
                                Stbl,
                                xar_go_pat_collect_binds(al_car(Args), ("alHead(" ++ Access ++ ")"), Env, Stbl, Acc)
                            );
                            false -> case (Hn =:= "list") of
                                true -> xar_go_pat_collect_list_binds(Args, Access, Env, Stbl, Acc);
                                false -> case (Hn =:= "vec") of
                                    true -> xar_go_pat_collect_vec_binds(Args, 0, Access, Env, Stbl, Acc);
                                    false -> case al_truthy(xar_stbl_has_in_p(Hn, Env, Stbl)) of
                                        true -> Sname = xar_go_pat_struct_name(Hn, Access, Env, Stbl, xar_go_stbl_kw(Stbl)),
                                        IsSingle = xar_go_single_adt_p(Hn, Env, Stbl),
                                        Direct = case al_truthy(IsSingle) of
                                            true ->
                                                xar_go_scrut_is_struct_p(Access, Sname, Stbl);
                                            false -> nil
                                        end,
                                        xar_go_pat_collect_struct_binds(
                                            Sname,
                                            Direct,
                                            IsSingle,
                                            xar_stbl_get_fields_in(Hn, Env, Stbl),
                                            Args,
                                            Access,
                                            Env,
                                            Stbl,
                                            Acc
                                        );
                                        false -> Acc
                                    end
                                end
                            end
                        end;
                        false -> Acc
                    end
                end
            end
        end
    end.

%% Collect struct sub-field predicates directly from a bound typed variable SV instead of repeating type assertions.
xar_go_pat_struct_fields_direct(Fields, Args, Sv, Env, Stbl, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            F = xar_go_field_name(al_str(al_car(Fields)), xar_go_stbl_kw(Stbl)),
            Sub = xar_go_pat_cond(al_car(Args), (Sv ++ "." ++ F), Env, Stbl),
            xar_go_pat_struct_fields_direct(
                al_cdr(Fields),
                al_cdr(Args),
                Sv,
                Env,
                Stbl,
                case (Sub =:= "true") of
                    true -> Acc;
                    false -> al_cons(Sub, Acc)
                end
            )
    end.

%% Collect pattern variable bindings directly from a bound typed variable SV instead of repeating type assertions.
xar_go_pat_collect_struct_binds_direct(Fields, Args, Sv, Env, Stbl, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Acc;
        false ->
            F = xar_go_field_name(al_str(al_car(Fields)), xar_go_stbl_kw(Stbl)),
            Facc = (Sv ++ "." ++ F),
            xar_go_pat_collect_struct_binds_direct(
                al_cdr(Fields),
                al_cdr(Args),
                Sv,
                Env,
                Stbl,
                xar_go_pat_collect_binds(al_car(Args), Facc, Env, Stbl, Acc)
            )
    end.

%% Detect whether PAT is a direct struct or ADT variant pattern, returning
%% `(values t sname fields pargs is-single direct)` with generic/multi-variant resolution.
xar_go_match_struct_pat_info(Pat, Scrut, Env, Stbl) ->
    Kw = xar_go_stbl_kw(Stbl),
    case (is_atom(Pat) andalso al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl))) of
        true -> Hn = al_str(Pat),
        Sname = xar_go_pat_struct_name(Hn, Scrut, Env, Stbl, Kw),
        IsSingle = xar_go_single_adt_p(Hn, Env, Stbl),
        Direct = case al_truthy(IsSingle) of
            true ->
                xar_go_scrut_is_struct_p(Scrut, Sname, Stbl);
            false -> nil
        end,
        {values, true, Sname, nil, nil, IsSingle, Direct};
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso
            is_atom(al_car(Pat)) andalso
            al_truthy(xar_stbl_has_in_p(al_str(al_car(Pat)), Env, Stbl))) of
            true -> Hn_1 = al_str(al_car(Pat)),
            Sname_1 = xar_go_pat_struct_name(Hn_1, Scrut, Env, Stbl, Kw),
            IsSingle_1 = xar_go_single_adt_p(Hn_1, Env, Stbl),
            Direct_1 = case al_truthy(IsSingle_1) of
                true ->
                    xar_go_scrut_is_struct_p(Scrut, Sname_1, Stbl);
                false -> nil
            end,
            {values, true, Sname_1, xar_stbl_get_fields_in(Hn_1, Env, Stbl), al_cdr(Pat), IsSingle_1, Direct_1};
            false -> {values, nil, nil, nil, nil, nil, nil}
        end
    end.

%% Emit Go `:=` (or `_ =`) binding statements for collected pattern variables (with `_ = nm` so unused
%% pattern binders never fail `go vet`) and return the extended lexical scope.
xar_go_emit_pat_binds(Bnds, Lvl, Env, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Env, bytes_concat(lists:reverse(Acc))};
        false ->
            Sym = al_car(al_car(Bnds)),
            Aexpr = al_cdr(al_car(Bnds)),
            Pad = xar_go_indent(Lvl),
            A2 = xar_indent_cont(Aexpr, Pad),
            {values, Nm, Env2} = xar_go_env_alloc_wild(Sym, Env),
            Line = case (Nm =:= "_") of
                true -> (Pad ++ "_ = " ++ A2 ++ "\n");
                false -> (Pad ++ Nm ++ " := " ++ A2 ++ "\n" ++ Pad ++ "_ = " ++ Nm ++ "\n")
            end,
            xar_go_emit_pat_binds(al_cdr(Bnds), Lvl, Env2, al_cons(Line, Acc))
    end.

%% Build typed local `:=` binding statements (with `_ = nm` guards against unused-var errors) for
%% a zero-arg Go `:when` guard IIFE so bound pattern fields keep their static Go types.
xar_go_guard_bind_stmts(Bnds, Env2, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> string_join(lists:reverse(Acc), "; ");
        false ->
            B = al_car(Bnds),
            Nm = xar_go_env_lookup(al_str(al_car(B)), Env2, nil),
            Ax = al_cdr(B),
            Stmt = case (Nm =:= "_") of
                true -> ("_ = " ++ Ax);
                false -> (Nm ++ " := " ++ Ax ++ "; _ = " ++ Nm)
            end,
            xar_go_guard_bind_stmts(al_cdr(Bnds), Env2, al_cons(Stmt, Acc))
    end.

%% Render a `:when` match guard in Go, wrapping it in a zero-arg `func() bool { ... }()` IIFE when
%% pattern variables are in scope so Go preserves concrete inferred field types.
xar_go_render_guard_with_binds(Guard, Bnds, Env2, Stbl) ->
    Gstr = xar_go_render_cond(Guard, Env2, Stbl),
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Gstr;
        false -> ("func() bool { " ++ xar_go_guard_bind_stmts(Bnds, Env2, nil) ++ "; return " ++ Gstr ++ " }()")
    end.

%% Emit a fallback return statement for empty/non-exhaustive Go value paths (`return nil` for `any`,
%% `panic("non-exhaustive")` for concrete typed functions where `nil` is not assignable).
xar_go_emit_nil_fallback(Mode, Lvl, MultiRet) ->
    case (Mode =:= "void") of
        true -> "";
        false -> case (Mode =:= "ret-typed") of
            true -> (xar_go_indent(Lvl) ++ "panic(\"non-exhaustive\")\n");
            false -> xar_go_emit_ret_str("nil", Mode, Lvl, MultiRet)
        end
    end.

%% Emit Go `if`/`else if` arms for expanded alternatives of a guarded `(or ...)` pattern in return
%% mode, negating prior alternative predicates before falling through to remaining clauses.
xar_go_render_ret_match_or_guarded(Scrut, Alts, Guard, Body, Rem, Mode, Lvl, Env, Stbl, First, IsAdt, MultiRet, PrevConds, Acc) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true ->
            Acc2 = case al_truthy(First) of
                true -> Acc;
                false -> al_cons((xar_go_indent(Lvl) ++ "}\n"), Acc)
            end,
            xar_go_render_ret_match_clauses(Scrut, Rem, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, Acc2);
        false ->
            Pat = al_car(Alts),
            IsWild = case (Pat =:= '_') of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(IsAdt) of true -> (Pat =:= true); false -> nil end
            end,
            CondBase = case al_truthy(IsWild) of
                true -> "true";
                false -> xar_go_pat_cond(Pat, Scrut, Env, Stbl)
            end,
            BaseTrue = (CondBase =:= "true"),
            Pad = xar_go_indent(Lvl),
            Bnds = case al_truthy(IsWild) of
                true -> nil;
                false -> lists:reverse(xar_go_pat_collect_binds(Pat, Scrut, Env, Stbl, nil))
            end,
            {values, Env2, BndS} = xar_go_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, nil),
            Gstr = xar_go_render_guard_with_binds(Guard, Bnds, Env2, Stbl),
            C1 = case al_truthy(BaseTrue) of
                true -> Gstr;
                false -> (CondBase ++ " && " ++ Gstr)
            end,
            CondS = xar_indent_cont(xar_prepend_prev_negs(PrevConds, C1, "go"), Pad),
            Bstr = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2, Stbl, MultiRet, nil),
            Hdr = (Pad ++ case al_truthy(First) of
    true -> "if ";
    false -> "} else if "
end ++ CondS ++ " {\n"),
            xar_go_render_ret_match_or_guarded(
                Scrut,
                al_cdr(Alts),
                Guard,
                Body,
                Rem,
                Mode,
                Lvl,
                Env,
                Stbl,
                nil,
                IsAdt,
                MultiRet,
                al_cons(CondBase, PrevConds),
                [Bstr | [BndS | al_cons(Hdr, Acc)]]
            )
    end.

%% Emit sequential return-mode Go `if` blocks for Alien `match` clauses using native `if v, ok := scrut.(T); ok`
%% checks, concrete 1-variant direct struct access, and `(or ...)` binding expansion.
xar_go_render_ret_match_clauses(Scrut, Clauses, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> bytes_concat(lists:reverse(al_cons(xar_go_emit_nil_fallback(Mode, Lvl, MultiRet), Acc)));
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_go_render_ret_match_clauses(Scrut, Rem, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, Acc);
                false ->
                    {values, Pat, HasG, Guard, RawBody} = xar_split_match_clause(Cl),
                    Body = case (RawBody =:= nil orelse RawBody =:= []) of
                        true -> [nil];
                        false -> RawBody
                    end,
                    case al_truthy(xar_pat_has_or_binds_in_p(Pat, Env, Stbl)) of
                        true ->
                            Alts = xar_pat_expand_ors_in(Pat, Env, Stbl),
                            case al_truthy(HasG) of
                                true ->
                                    xar_go_render_ret_match_or_guarded(
                                        Scrut,
                                        Alts,
                                        Guard,
                                        Body,
                                        Rem,
                                        Mode,
                                        Lvl,
                                        Env,
                                        Stbl,
                                        true,
                                        IsAdt,
                                        MultiRet,
                                        nil,
                                        Acc
                                    );
                                false ->
                                    xar_go_render_ret_match_clauses(
                                        Scrut,
                                        xar_or_plain_clauses(Alts, Body, Rem),
                                        Mode,
                                        Lvl,
                                        Env,
                                        Stbl,
                                        IsAdt,
                                        MultiRet,
                                        Acc
                                    )
                            end;
                        false ->
                            IsWild = case (Pat =:= '_') of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case al_truthy(IsAdt) of true -> (Pat =:= true); false -> nil end
                            end,
                            Pad = xar_go_indent(Lvl),
                            Pad1 = xar_go_indent(al_wrap((Lvl + 1))),
                            {values, IsSp, Sname, Fields, Pargs, IsSingle, Direct} = case al_truthy(IsWild) of
                                true -> {values, nil, nil, nil, nil, nil, nil};
                                false -> xar_go_match_struct_pat_info(Pat, Scrut, Env, Stbl)
                            end,
                            case al_truthy(IsSp) of
                                true ->
                                    case al_truthy(Direct) of
                                        true ->
                                            SubConds = xar_go_pat_struct_fields_direct(Fields, Pargs, Scrut, Env, Stbl, nil),
                                            Bnds = lists:reverse(xar_go_pat_collect_struct_binds_direct(Fields, Pargs, Scrut, Env, Stbl, nil)),
                                            case ((SubConds =:= nil orelse SubConds =:= []) andalso (not al_truthy(HasG))) of
                                                true -> {values, Env2, Bs0} = xar_go_emit_pat_binds(Bnds, Lvl, Env, nil),
                                                B0 = xar_go_render_stmts(Body, Mode, Lvl, Env2, Stbl, MultiRet, nil),
                                                bytes_concat(lists:reverse([B0 | al_cons(Bs0, Acc)]));
                                                false -> case (SubConds =:= nil orelse SubConds =:= []) of
                                                    true -> {values, Env2_1, BndS} = xar_go_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, nil),
                                                    Gstr = xar_indent_cont(xar_go_render_cond(Guard, Env2_1, Stbl), Pad1),
                                                    Bstr = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_1, Stbl, MultiRet, nil),
                                                    Blk = (Pad ++ "{\n" ++ BndS ++ Pad1 ++ "if " ++ Gstr ++ " {\n" ++ Bstr ++ Pad1 ++ "}\n" ++ Pad ++ "}\n"),
                                                    xar_go_render_ret_match_clauses(
                                                        Scrut,
                                                        Rem,
                                                        Mode,
                                                        Lvl,
                                                        Env,
                                                        Stbl,
                                                        IsAdt,
                                                        MultiRet,
                                                        al_cons(Blk, Acc)
                                                    );
                                                    false -> SubC = case al_null(al_cdr(SubConds)) of
                                                        true -> al_car(SubConds);
                                                        false -> xar_fmt_bin_chain(SubConds, "&&", "\t", 92)
                                                    end,
                                                    {values, Env2_2, BndS_1} = xar_go_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, nil),
                                                    Inner = case al_truthy(HasG) of
                                                        true ->
                                                            Gstr_1 = xar_indent_cont(xar_go_render_cond(Guard, Env2_2, Stbl), Pad1),
                                                            Bstr_1 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_2, Stbl, MultiRet, nil),
                                                            (BndS_1 ++ Pad1 ++ "if " ++ Gstr_1 ++ " {\n" ++ Bstr_1 ++ Pad1 ++ "}\n");
                                                        false -> (BndS_1 ++ xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_2, Stbl, MultiRet, nil))
                                                    end,
                                                    Blk_1 = (Pad ++ "if " ++ xar_indent_cont(SubC, Pad) ++ " {\n" ++ Inner ++ Pad ++ "}\n"),
                                                    xar_go_render_ret_match_clauses(
                                                        Scrut,
                                                        Rem,
                                                        Mode,
                                                        Lvl,
                                                        Env,
                                                        Stbl,
                                                        IsAdt,
                                                        MultiRet,
                                                        al_cons(Blk_1, Acc)
                                                    )
                                                end
                                            end;
                                        false ->
                                            AssertExpr = case al_truthy(IsSingle) of
                                                true -> ("any(" ++ Scrut ++ ").(" ++ Sname ++ ")");
                                                false -> (Scrut ++ ".(" ++ Sname ++ ")")
                                            end,
                                            {values, Sv, EnvS} = xar_go_env_alloc('__xar_v', Env),
                                            SubConds_1 = xar_go_pat_struct_fields_direct(Fields, Pargs, Sv, Env, Stbl, nil),
                                            Bnds_1 = lists:reverse(xar_go_pat_collect_struct_binds_direct(Fields, Pargs, Sv, Env, Stbl, nil)),
                                            case ((SubConds_1 =:= nil orelse SubConds_1 =:= []) andalso (Bnds_1 =:= nil orelse Bnds_1 =:= [])) of
                                                true -> Inner_1 = case al_truthy(HasG) of
                                                    true ->
                                                        Gstr_2 = xar_indent_cont(xar_go_render_cond(Guard, Env, Stbl), Pad1),
                                                        Bstr_2 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env, Stbl, MultiRet, nil),
                                                        (Pad1 ++ "if " ++ Gstr_2 ++ " {\n" ++ Bstr_2 ++ Pad1 ++ "}\n");
                                                    false -> xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil)
                                                end,
                                                Blk_2 = (Pad ++ "if _, ok := " ++ AssertExpr ++ "; ok {\n" ++ Inner_1 ++ Pad ++ "}\n"),
                                                xar_go_render_ret_match_clauses(
                                                    Scrut,
                                                    Rem,
                                                    Mode,
                                                    Lvl,
                                                    Env,
                                                    Stbl,
                                                    IsAdt,
                                                    MultiRet,
                                                    al_cons(Blk_2, Acc)
                                                );
                                                false -> case (SubConds_1 =:= nil orelse SubConds_1 =:= []) of
                                                    true -> {values, Env2_3, BndS_2} = xar_go_emit_pat_binds(Bnds_1, al_wrap((Lvl + 1)), EnvS, nil),
                                                    Inner_2 = case al_truthy(HasG) of
                                                        true ->
                                                            Gstr_3 = xar_indent_cont(xar_go_render_cond(Guard, Env2_3, Stbl), Pad1),
                                                            Bstr_3 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_3, Stbl, MultiRet, nil),
                                                            (BndS_2 ++ Pad1 ++ "if " ++ Gstr_3 ++ " {\n" ++ Bstr_3 ++ Pad1 ++ "}\n");
                                                        false -> (BndS_2 ++ xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_3, Stbl, MultiRet, nil))
                                                    end,
                                                    Blk_3 = (Pad ++ "if " ++ Sv ++ ", ok := " ++ AssertExpr ++ "; ok {\n" ++ Inner_2 ++ Pad ++ "}\n"),
                                                    xar_go_render_ret_match_clauses(
                                                        Scrut,
                                                        Rem,
                                                        Mode,
                                                        Lvl,
                                                        Env,
                                                        Stbl,
                                                        IsAdt,
                                                        MultiRet,
                                                        al_cons(Blk_3, Acc)
                                                    );
                                                    false -> SubC_1 = case al_null(al_cdr(SubConds_1)) of
                                                        true -> al_car(SubConds_1);
                                                        false -> xar_fmt_bin_chain(SubConds_1, "&&", "\t", 92)
                                                    end,
                                                    SvUsed = case (not (Bnds_1 =:= nil orelse Bnds_1 =:= [])) of
                                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                        _ ->
                                                            xar_str_contains_p(SubC_1, Sv)
                                                    end,
                                                    SvLhs = case al_truthy(SvUsed) of
                                                        true -> Sv;
                                                        false -> "_"
                                                    end,
                                                    Pad2 = xar_go_indent(al_wrap((Lvl + 2))),
                                                    {values, Env2_4, BndS_3} = xar_go_emit_pat_binds(Bnds_1, al_wrap((Lvl + 2)), EnvS, nil),
                                                    Inner2 = case al_truthy(HasG) of
                                                        true ->
                                                            Gstr_4 = xar_indent_cont(xar_go_render_cond(Guard, Env2_4, Stbl), Pad2),
                                                            Bstr_4 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 3)), Env2_4, Stbl, MultiRet, nil),
                                                            (BndS_3 ++ Pad2 ++ "if " ++ Gstr_4 ++ " {\n" ++ Bstr_4 ++ Pad2 ++ "}\n");
                                                        false -> (BndS_3 ++ xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_4, Stbl, MultiRet, nil))
                                                    end,
                                                    Blk_4 = (Pad ++ "if " ++ SvLhs ++ ", ok := " ++ AssertExpr ++ "; ok {\n" ++ Pad1 ++ "if " ++ xar_indent_cont(SubC_1, Pad1) ++ " {\n" ++ Inner2 ++ Pad1 ++ "}\n" ++ Pad ++ "}\n"),
                                                    xar_go_render_ret_match_clauses(
                                                        Scrut,
                                                        Rem,
                                                        Mode,
                                                        Lvl,
                                                        Env,
                                                        Stbl,
                                                        IsAdt,
                                                        MultiRet,
                                                        al_cons(Blk_4, Acc)
                                                    )
                                                end
                                            end
                                    end;
                                false ->
                                    CondBase = case al_truthy(IsWild) of
                                        true -> "true";
                                        false -> xar_go_pat_cond(Pat, Scrut, Env, Stbl)
                                    end,
                                    BaseTrue = (CondBase =:= "true"),
                                    IsElse = case (not al_truthy(HasG)) of true -> BaseTrue; false -> nil end,
                                    Bnds_2 = case al_truthy(IsWild) of
                                        true -> nil;
                                        false -> lists:reverse(xar_go_pat_collect_binds(Pat, Scrut, Env, Stbl, nil))
                                    end,
                                    case al_truthy(IsElse) of
                                        true -> {values, Env2_5, Bs0_1} = xar_go_emit_pat_binds(Bnds_2, Lvl, Env, nil),
                                        B0_1 = xar_go_render_stmts(Body, Mode, Lvl, Env2_5, Stbl, MultiRet, nil),
                                        bytes_concat(lists:reverse([B0_1 | al_cons(Bs0_1, Acc)]));
                                        false -> case (al_truthy(BaseTrue) andalso al_truthy(HasG)) of
                                            true -> case (Bnds_2 =:= nil orelse Bnds_2 =:= []) of
                                                true ->
                                                    Gstr_5 = xar_indent_cont(xar_go_render_cond(Guard, Env, Stbl), Pad),
                                                    Bstr_5 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                                                    Blk_5 = (Pad ++ "if " ++ Gstr_5 ++ " {\n" ++ Bstr_5 ++ Pad ++ "}\n"),
                                                    xar_go_render_ret_match_clauses(
                                                        Scrut,
                                                        Rem,
                                                        Mode,
                                                        Lvl,
                                                        Env,
                                                        Stbl,
                                                        IsAdt,
                                                        MultiRet,
                                                        al_cons(Blk_5, Acc)
                                                    );
                                                false ->
                                                    {values, Env2_6, BndS_4} = xar_go_emit_pat_binds(Bnds_2, al_wrap((Lvl + 1)), Env, nil),
                                                    Gstr_6 = xar_indent_cont(xar_go_render_cond(Guard, Env2_6, Stbl), Pad1),
                                                    Bstr_6 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_6, Stbl, MultiRet, nil),
                                                    Blk_6 = (Pad ++ "{\n" ++ BndS_4 ++ Pad1 ++ "if " ++ Gstr_6 ++ " {\n" ++ Bstr_6 ++ Pad1 ++ "}\n" ++ Pad ++ "}\n"),
                                                    xar_go_render_ret_match_clauses(
                                                        Scrut,
                                                        Rem,
                                                        Mode,
                                                        Lvl,
                                                        Env,
                                                        Stbl,
                                                        IsAdt,
                                                        MultiRet,
                                                        al_cons(Blk_6, Acc)
                                                    )
                                            end;
                                            false -> {values, Env2_7, BndS_5} = xar_go_emit_pat_binds(Bnds_2, al_wrap((Lvl + 1)), Env, nil),
                                            Inner_3 = case al_truthy(HasG) of
                                                true ->
                                                    Gstr_7 = xar_indent_cont(xar_go_render_cond(Guard, Env2_7, Stbl), Pad1),
                                                    Bstr_7 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 2)), Env2_7, Stbl, MultiRet, nil),
                                                    (BndS_5 ++ Pad1 ++ "if " ++ Gstr_7 ++ " {\n" ++ Bstr_7 ++ Pad1 ++ "}\n");
                                                false -> (BndS_5 ++ xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2_7, Stbl, MultiRet, nil))
                                            end,
                                            Blk_7 = (Pad ++ "if " ++ xar_indent_cont(CondBase, Pad) ++ " {\n" ++ Inner_3 ++ Pad ++ "}\n"),
                                            xar_go_render_ret_match_clauses(
                                                Scrut,
                                                Rem,
                                                Mode,
                                                Lvl,
                                                Env,
                                                Stbl,
                                                IsAdt,
                                                MultiRet,
                                                al_cons(Blk_7, Acc)
                                            )
                                        end
                                    end
                            end
                    end
            end
    end.

%% Emit Go `if`/`else if` arms for expanded alternatives of a guarded `(or ...)` pattern that binds
%% variables in void/if-chain mode, negating prior alternative predicates so the first match owns the guard.
xar_go_render_match_or_guarded(Scrut, Alts, Guard, Body, Rem, Mode, Lvl, Env, Stbl, First, IsAdt, MultiRet, PrevConds, Acc) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> xar_go_render_match_clauses(Scrut, Rem, Mode, Lvl, Env, Stbl, First, IsAdt, MultiRet, Acc);
        false ->
            Pat = al_car(Alts),
            IsWild = case (Pat =:= '_') of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(IsAdt) of true -> (Pat =:= true); false -> nil end
            end,
            CondBase = case al_truthy(IsWild) of
                true -> "true";
                false -> xar_go_pat_cond(Pat, Scrut, Env, Stbl)
            end,
            BaseTrue = (CondBase =:= "true"),
            Pad = xar_go_indent(Lvl),
            Bnds = case al_truthy(IsWild) of
                true -> nil;
                false -> lists:reverse(xar_go_pat_collect_binds(Pat, Scrut, Env, Stbl, nil))
            end,
            {values, Env2, BndS} = xar_go_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, nil),
            Gstr = xar_go_render_guard_with_binds(Guard, Bnds, Env2, Stbl),
            C1 = case al_truthy(BaseTrue) of
                true -> Gstr;
                false -> (CondBase ++ " && " ++ Gstr)
            end,
            CondS = xar_indent_cont(xar_prepend_prev_negs(PrevConds, C1, "go"), Pad),
            Bstr = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2, Stbl, MultiRet, nil),
            Hdr = (Pad ++ case al_truthy(First) of
    true -> "if ";
    false -> "} else if "
end ++ CondS ++ " {\n"),
            xar_go_render_match_or_guarded(
                Scrut,
                al_cdr(Alts),
                Guard,
                Body,
                Rem,
                Mode,
                Lvl,
                Env,
                Stbl,
                nil,
                IsAdt,
                MultiRet,
                al_cons(CondBase, PrevConds),
                [Bstr | [BndS | al_cons(Hdr, Acc)]]
            )
    end.

%% Emit an `if` / `else if` / `else` chain (or sequential `if` blocks in return mode) for Alien `match`
%% clauses with pattern predicates, bindings, `(or ...)` binding expansion, and `:when` guards.
xar_go_render_match_clauses(Scrut, Clauses, Mode, Lvl, Env, Stbl, First, IsAdt, MultiRet, Acc) ->
    case (al_truthy(First) andalso (Acc =:= nil orelse Acc =:= []) andalso (not (Mode =:= "void"))) of
        true -> xar_go_render_ret_match_clauses(Scrut, Clauses, Mode, Lvl, Env, Stbl, IsAdt, MultiRet, nil);
        false -> case (Clauses =:= nil orelse Clauses =:= []) of
            true -> case (not (Mode =:= "void")) of
                true ->
                    Pad = xar_go_indent(Lvl),
                    RetNil = case al_truthy(First) of
                        true -> xar_go_emit_nil_fallback(Mode, Lvl, MultiRet);
                        false -> (Pad ++ "} else {\n" ++ xar_go_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), MultiRet) ++ Pad ++ "}\n")
                    end,
                    bytes_concat(lists:reverse(al_cons(RetNil, Acc)));
                false ->
                    Cls = case (not al_truthy(First)) of
                        true -> al_cons((xar_go_indent(Lvl) ++ "}\n"), Acc);
                        false -> Acc
                    end,
                    bytes_concat(lists:reverse(Cls))
            end;
            false -> Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_go_render_match_clauses(Scrut, Rem, Mode, Lvl, Env, Stbl, First, IsAdt, MultiRet, Acc);
                false ->
                    {values, Pat, HasG, Guard, RawBody} = xar_split_match_clause(Cl),
                    Body = case (RawBody =:= nil orelse RawBody =:= []) of
                        true -> [nil];
                        false -> RawBody
                    end,
                    case al_truthy(xar_pat_has_or_binds_in_p(Pat, Env, Stbl)) of
                        true ->
                            Alts = xar_pat_expand_ors_in(Pat, Env, Stbl),
                            case al_truthy(HasG) of
                                true ->
                                    xar_go_render_match_or_guarded(
                                        Scrut,
                                        Alts,
                                        Guard,
                                        Body,
                                        Rem,
                                        Mode,
                                        Lvl,
                                        Env,
                                        Stbl,
                                        First,
                                        IsAdt,
                                        MultiRet,
                                        nil,
                                        Acc
                                    );
                                false ->
                                    xar_go_render_match_clauses(
                                        Scrut,
                                        xar_or_plain_clauses(Alts, Body, Rem),
                                        Mode,
                                        Lvl,
                                        Env,
                                        Stbl,
                                        First,
                                        IsAdt,
                                        MultiRet,
                                        Acc
                                    )
                            end;
                        false ->
                            IsWild = case (Pat =:= '_') of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case al_truthy(IsAdt) of true -> (Pat =:= true); false -> nil end
                            end,
                            CondBase = case al_truthy(IsWild) of
                                true -> "true";
                                false -> xar_go_pat_cond(Pat, Scrut, Env, Stbl)
                            end,
                            BaseTrue = (CondBase =:= "true"),
                            IsElse = case (not al_truthy(HasG)) of true -> BaseTrue; false -> nil end,
                            Pad_1 = xar_go_indent(Lvl),
                            Bnds = case al_truthy(IsWild) of
                                true -> nil;
                                false -> lists:reverse(xar_go_pat_collect_binds(Pat, Scrut, Env, Stbl, nil))
                            end,
                            {values, Env2, BndS} = xar_go_emit_pat_binds(Bnds, al_wrap((Lvl + 1)), Env, nil),
                            Gstr = case al_truthy(HasG) of
                                true -> xar_go_render_guard_with_binds(Guard, Bnds, Env2, Stbl);
                                false -> nil
                            end,
                            CondS = case (not al_truthy(HasG)) of
                                true -> CondBase;
                                false -> case al_truthy(BaseTrue) of
                                    true -> Gstr;
                                    false -> xar_fmt_bin_chain([CondBase, Gstr], "&&", "\t", 92)
                                end
                            end,
                            CondI = xar_indent_cont(CondS, Pad_1),
                            Bstr = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env2, Stbl, MultiRet, nil),
                            case (al_truthy(First) andalso al_truthy(IsElse)) of
                                true ->
                                    {values, _E, Bs0} = xar_go_emit_pat_binds(Bnds, Lvl, Env, nil),
                                    B0 = xar_go_render_stmts(Body, Mode, Lvl, Env2, Stbl, MultiRet, nil),
                                    bytes_concat(lists:reverse([B0 | al_cons(Bs0, Acc)]));
                                false ->
                                    Hdr = case al_truthy(First) of
                                        true -> (Pad_1 ++ "if " ++ CondI ++ " {\n");
                                        false -> case al_truthy(IsElse) of
                                            true -> (Pad_1 ++ "} else {\n");
                                            false -> (Pad_1 ++ "} else if " ++ CondI ++ " {\n")
                                        end
                                    end,
                                    case al_truthy(IsElse) of
                                        true -> bytes_concat(lists:reverse([(Pad_1 ++ "}\n") | [Bstr | [BndS | al_cons(Hdr, Acc)]]]));
                                        false ->
                                            xar_go_render_match_clauses(
                                                Scrut,
                                                Rem,
                                                Mode,
                                                Lvl,
                                                Env,
                                                Stbl,
                                                nil,
                                                IsAdt,
                                                MultiRet,
                                                [Bstr | [BndS | al_cons(Hdr, Acc)]]
                                            )
                                    end
                            end
                    end
            end
        end
    end.

%% True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops).
xar_go_call_stmt_p(S) ->
    N = al_len(S),
    case (N >= 3) of
        true ->
            case (al_at(S, al_wrap((N - 1))) =:= 41) of
                true ->
                    case al_truthy(begin
                        C0 = al_at(S, 0),
                        (((C0 >= 97) andalso (C0 =< 122)) orelse ((C0 >= 65) andalso (C0 =< 90)) orelse (C0 =:= 95))
                    end) of
                        true ->
                            begin
                                P = string_find(S, "(", 0),
                                ((P > 0) andalso (not al_truthy(xar_str_contains_p(al_sub(S, 0, P), " "))))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Emit a rendered Go expression as a `return` statement in return mode or a bare call / `_ =` statement in void mode.
xar_go_emit_ret_str(S, Mode, Lvl, _MultiRet) ->
    Pad = xar_go_indent(Lvl),
    S2 = xar_indent_cont(S, Pad),
    case (Mode =:= "void") of
        true ->
            case al_truthy(xar_go_call_stmt_p(S)) of
                true -> (Pad ++ S2 ++ "\n");
                false -> (Pad ++ "_ = " ++ S2 ++ "\n")
            end;
        false -> (Pad ++ "return " ++ S2 ++ "\n")
    end.

%% Emit a fallback return statement for empty return-mode blocks, or empty text in void mode.
xar_go_emit_pass(Mode, Lvl, MultiRet) ->
    xar_go_emit_nil_fallback(Mode, Lvl, MultiRet).

%% Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker.
xar_go_emit_let_line(Nm, Rstr, TyS, IsU, Pad) ->
    R2 = xar_indent_cont(Rstr, Pad),
    Ucmt = case al_truthy(IsU) of
        true -> " // !unique";
        false -> ""
    end,
    case (Nm =:= "_") of
        true -> (Pad ++ "_ = " ++ R2 ++ Ucmt ++ "\n");
        false -> case (not (TyS =:= nil orelse TyS =:= [])) of
            true -> (Pad ++ "var " ++ Nm ++ " " ++ TyS ++ " = " ++ R2 ++ Ucmt ++ "\n");
            false -> (Pad ++ Nm ++ " := " ++ R2 ++ Ucmt ++ "\n")
        end
    end.

%% Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh Go names for the LHS bindings.
xar_go_let_prep_loop(Bnds, OuterEnv, Env, Stbl, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, lists:reverse(Acc), Env};
        false ->
            B = al_car(Bnds),
            Lhs = case (is_list(B) andalso B =/= []) of
                true -> al_car(B);
                false -> B
            end,
            Rhs = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_car(al_cdr(B));
                false -> nil
            end,
            Rstr = xar_go_render_expr(Rhs, OuterEnv, Stbl),
            {values, Sym, HasTy, Ty} = xar_split_let_lhs(Lhs),
            {values, Nm, Env2} = xar_go_env_alloc_wild(Sym, Env),
            TyS = case al_truthy(HasTy) of
                true -> xar_go_render_type(Ty, xar_env_kw(Env), OuterEnv, Stbl);
                false -> nil
            end,
            IsU = case al_truthy(HasTy) of true -> xar_ty_is_unique_p(Ty); false -> nil end,
            xar_go_let_prep_loop(al_cdr(Bnds), OuterEnv, Env2, Stbl, al_cons(al_vec([Nm, Rstr, TyS, IsU]), Acc))
    end.

%% Emit prepared `let`/`par-let` variable declarations at the requested Go indentation level.
xar_go_emit_let_bnds(Pbnds, Lvl, Acc) ->
    case (Pbnds =:= nil orelse Pbnds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_car(Pbnds),
            Line = xar_go_emit_let_line(al_at(B, 0), al_at(B, 1), al_at(B, 2), al_at(B, 3), xar_go_indent(Lvl)),
            xar_go_emit_let_bnds(al_cdr(Pbnds), Lvl, al_cons(Line, Acc))
    end.

%% Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names.
xar_go_letstar_emit_loop(Bnds, Lvl, Env, Stbl, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, Env, bytes_concat(lists:reverse(Acc))};
        false ->
            B = al_car(Bnds),
            Lhs = case (is_list(B) andalso B =/= []) of
                true -> al_car(B);
                false -> B
            end,
            Rhs = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_car(al_cdr(B));
                false -> nil
            end,
            Rstr = xar_go_render_expr(Rhs, Env, Stbl),
            {values, Sym, HasTy, Ty} = xar_split_let_lhs(Lhs),
            TyS = case al_truthy(HasTy) of
                true -> xar_go_render_type(Ty, xar_env_kw(Env), Env, Stbl);
                false -> nil
            end,
            IsU = case al_truthy(HasTy) of true -> xar_ty_is_unique_p(Ty); false -> nil end,
            {values, Nm, Env2} = xar_go_env_alloc_wild(Sym, Env),
            Line = xar_go_emit_let_line(Nm, Rstr, TyS, IsU, xar_go_indent(Lvl)),
            xar_go_letstar_emit_loop(al_cdr(Bnds), Lvl, Env2, Stbl, al_cons(Line, Acc))
    end.

%% Allocate Go target variable names for `mv-let`/`bind` and track whether at least one non-blank variable requires `:=`.
xar_go_mvlet_bind_loop(Vars, Env, Acc, HasNonwild) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> {values, lists:reverse(Acc), Env, HasNonwild};
        false ->
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(al_car(Vars)),
            {values, Nm, Env2} = xar_go_env_alloc_wild(Sym, Env),
            xar_go_mvlet_bind_loop(
                al_cdr(Vars),
                Env2,
                al_cons(Nm, Acc),
                case HasNonwild of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (Nm =:= "_"))
                end
            )
    end.

%% Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly.
xar_go_emit_mvlet(Vars, Prod, Lvl, Env, Stbl) ->
    Pad = xar_go_indent(Lvl),
    case ((Vars =:= nil orelse Vars =:= []) orelse (not al_truthy(xar_proper_list_p(Vars)))) of
        true -> {values, Env, xar_go_emit_ret_str(xar_go_render_expr(Prod, Env, Stbl), "void", Lvl, nil)};
        false ->
            {values, Nms, Env2, HasNw} = xar_go_mvlet_bind_loop(Vars, Env, nil, nil),
            Op = case al_truthy(HasNw) of
                true -> " := ";
                false -> " = "
            end,
            Rhs = case ((is_list(Prod) andalso Prod =/= []) andalso
                is_atom(al_car(Prod)) andalso
                (al_car(Prod) =:= values) andalso
                (xar_proper_list_len(al_cdr(Prod)) =:= xar_proper_list_len(Nms))) of
                true -> string_join(xar_go_render_expr_list(al_cdr(Prod), Env, Stbl, nil), ", ");
                false -> xar_go_render_expr(Prod, Env, Stbl)
            end,
            {values, Env2, (Pad ++ string_join(Nms, ", ") ++ Op ++ Rhs ++ "\n")}
    end.

%% Render nested `(if ...)` trees as flat Go `if` / `else if` / `else` chains, omitting empty `else` blocks in void mode.
xar_go_render_if_chain(Tst, Thn, Els, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc) ->
    Pad = xar_go_indent(Lvl),
    Cstr = xar_indent_cont(xar_go_render_cond(Tst, Env, Stbl), Pad),
    Hdr = (Pad ++ case al_truthy(IsFirst) of
    true -> "if ";
    false -> "} else if "
end ++ Cstr ++ " {\n"),
    ThnS = xar_go_render_stmts([Thn], Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
    Acc1 = [ThnS | al_cons(Hdr, Acc)],
    case ((is_list(Els) andalso Els =/= []) andalso
        is_atom(al_car(Els)) andalso
        (al_car(Els) =:= 'if') andalso
        (xar_proper_list_len(al_cdr(Els)) >= 2)) of
        true -> Ea = al_cdr(Els),
        Et = al_car(Ea),
        Eth = al_car(al_cdr(Ea)),
        Eel = case al_pairp(al_cdr(al_cdr(Ea))) of
            true -> al_car(al_cdr(al_cdr(Ea)));
            false -> nil
        end,
        xar_go_render_if_chain(Et, Eth, Eel, Mode, Lvl, Env, Stbl, nil, MultiRet, Acc1);
        false -> case ((Els =:= nil orelse Els =:= []) andalso (Mode =:= "void")) of
            true -> bytes_concat(lists:reverse(al_cons((Pad ++ "}\n"), Acc1)));
            false -> case ((Els =:= nil orelse Els =:= []) andalso (Mode =:= "ret-typed")) of
                true -> Ehdr = (Pad ++ "} else {\n"),
                bytes_concat(lists:reverse([(Pad ++ "}\n") | [xar_go_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), MultiRet) | al_cons(Ehdr, Acc1)]]));
                false -> Ehdr_1 = (Pad ++ "} else {\n"),
                ElsS = xar_go_render_stmts([Els], Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                bytes_concat(lists:reverse([(Pad ++ "}\n") | [ElsS | al_cons(Ehdr_1, Acc1)]]))
            end
        end
    end.

%% Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses.
xar_go_render_cond_chain(Clauses, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            case (not (Mode =:= "void")) of
                true -> Pad = xar_go_indent(Lvl),
                Tail = case al_truthy(IsFirst) of
                    true -> xar_go_emit_nil_fallback(Mode, Lvl, MultiRet);
                    false -> (Pad ++ "} else {\n" ++ xar_go_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), MultiRet) ++ Pad ++ "}\n")
                end,
                bytes_concat(lists:reverse(al_cons(Tail, Acc)));
                false -> case al_truthy(IsFirst) of
                    true -> bytes_concat(lists:reverse(Acc));
                    false -> bytes_concat(lists:reverse(al_cons((xar_go_indent(Lvl) ++ "}\n"), Acc)))
                end
            end;
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_go_render_cond_chain(Rem, Mode, Lvl, Env, Stbl, IsFirst, MultiRet, Acc);
                false ->
                    Tst = al_car(Cl),
                    NoBody = al_null(al_cdr(Cl)),
                    Body = case al_truthy(NoBody) of
                        true -> [Tst];
                        false -> al_cdr(Cl)
                    end,
                    IsElse = (((Tst =:= true) andalso al_null(maps:get("t", xar_env_rmap(Env), nil))) orelse
                        ((is_list(Tst) andalso Tst =/= []) andalso
                            (al_car(Tst) =:= quote) andalso
                            (al_car(al_cdr(Tst)) =:= true))),
                    Pad_1 = xar_go_indent(Lvl),
                    case al_truthy(IsElse) of
                        true -> case al_truthy(IsFirst) of
                            true -> bytes_concat(lists:reverse(al_cons(xar_go_render_stmts(Body, Mode, Lvl, Env, Stbl, MultiRet, nil), Acc)));
                            false ->
                                Hdr = (Pad_1 ++ "} else {\n"),
                                Bstr = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                                bytes_concat(lists:reverse([(Pad_1 ++ "}\n") | [Bstr | al_cons(Hdr, Acc)]]))
                        end;
                        false -> case al_truthy(NoBody) of
                            true -> {values, Cv, Env2} = xar_go_env_alloc('__xar_cond', Env),
                            Tstr = xar_indent_cont(xar_go_render_expr(Tst, Env, Stbl), Pad_1),
                            Hdr_1 = (Pad_1 ++ case al_truthy(IsFirst) of
    true -> "if ";
    false -> "} else if "
end ++ Cv ++ " := " ++ Tstr ++ "; alTruthy(" ++ Cv ++ ") {\n"),
                            Bstr_1 = xar_go_emit_ret_str(Cv, Mode, al_wrap((Lvl + 1)), MultiRet),
                            xar_go_render_cond_chain(Rem, Mode, Lvl, Env2, Stbl, nil, MultiRet, [Bstr_1 | al_cons(Hdr_1, Acc)]);
                            false -> Cstr = xar_indent_cont(xar_go_render_cond(Tst, Env, Stbl), Pad_1),
                            Hdr_2 = (Pad_1 ++ case al_truthy(IsFirst) of
    true -> "if ";
    false -> "} else if "
end ++ Cstr ++ " {\n"),
                            Bstr_2 = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                            xar_go_render_cond_chain(Rem, Mode, Lvl, Env, Stbl, nil, MultiRet, [Bstr_2 | al_cons(Hdr_2, Acc)])
                        end
                    end
            end
    end.

%% Render a list of `(case ...)` datum keys as comma-separated Go `case` literal expressions.
xar_go_switch_keys_list(Ks, Acc) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false -> xar_go_switch_keys_list(al_cdr(Ks), al_cons(xar_go_render_quote(al_car(Ks)), Acc))
    end.

%% Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns.
xar_go_render_switch_clauses(Clauses, Mode, Lvl, Env, Stbl, HasDef, MultiRet, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            Acc2 = case ((not al_truthy(HasDef)) andalso (not (Mode =:= "void"))) of
                true -> al_cons((xar_go_indent(Lvl) ++ "default:\n" ++ xar_go_emit_nil_fallback(Mode, al_wrap((Lvl + 1)), MultiRet)), Acc);
                false -> Acc
            end,
            bytes_concat(lists:reverse(Acc2));
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_go_render_switch_clauses(Rem, Mode, Lvl, Env, Stbl, HasDef, MultiRet, Acc);
                false ->
                    Kpat = al_car(Cl),
                    Body = case al_null(al_cdr(Cl)) of
                        true -> [nil];
                        false -> al_cdr(Cl)
                    end,
                    IsElse = xar_case_default_p(Kpat),
                    Pad = xar_go_indent(Lvl),
                    Keys = case al_truthy(IsElse) of
                        true -> nil;
                        false -> xar_case_keys(Kpat)
                    end,
                    case ((not al_truthy(IsElse)) andalso (Keys =:= nil orelse Keys =:= [])) of
                        true -> xar_go_render_switch_clauses(Rem, Mode, Lvl, Env, Stbl, HasDef, MultiRet, Acc);
                        false -> case (al_truthy(IsElse) andalso al_truthy(HasDef)) of
                            true -> xar_go_render_switch_clauses(nil, Mode, Lvl, Env, Stbl, HasDef, MultiRet, Acc);
                            false -> Lbl = case al_truthy(IsElse) of
                                true -> (Pad ++ "default:\n");
                                false -> (Pad ++ "case " ++ xar_go_switch_keys_list(Keys, nil) ++ ":\n")
                            end,
                            Bstr = xar_go_render_stmts(Body, Mode, al_wrap((Lvl + 1)), Env, Stbl, MultiRet, nil),
                            xar_go_render_switch_clauses(
                                case al_truthy(IsElse) of
                                    true -> nil;
                                    false -> Rem
                                end,
                                Mode,
                                Lvl,
                                Env,
                                Stbl,
                                case HasDef of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> IsElse end,
                                MultiRet,
                                [Bstr | al_cons(Lbl, Acc)]
                            )
                        end
                    end
            end
    end.

%% Render `(case ...)` as a Go `switch`, binding the key to a local variable first so composite literals cannot collide with `{`.
xar_go_render_case_stmt(Key, Clauses, Mode, Lvl, Env, Stbl, MultiRet) ->
    Pad = xar_go_indent(Lvl),
    Kstr = xar_indent_cont(xar_go_render_expr(Key, Env, Stbl), Pad),
    {values, Kv, Env2} = xar_go_env_alloc('__xar_case_k', Env),
    (Pad ++ Kv ++ " := " ++ Kstr ++ "\n" ++ Pad ++ "switch " ++ Kv ++ " {\n" ++ xar_go_render_switch_clauses(Clauses, Mode, Lvl, Env2, Stbl, nil, MultiRet, nil) ++ Pad ++ "}\n").

%% Render `(match ...)` in Go by binding the scrutinee once (widening direct ADT constructor
%% literals to `any` so Go type assertions stay valid), propagating any known local struct type,
%% and emitting the clause `if`/`else if` chain.
xar_go_render_match_stmt(Scrut, Clauses, Mode, Lvl, Env, Stbl, MultiRet) ->
    Pad = xar_go_indent(Lvl),
    Sstr = xar_indent_cont(xar_go_render_expr(Scrut, Env, Stbl), Pad),
    IsAdt = xar_match_adt_in_p(Clauses, Env, Stbl),
    IsAdtLit = case case (is_list(Scrut) andalso Scrut =/= []) of
        true ->
            case is_atom(al_car(Scrut)) of
                true ->
                    xar_adt_ctor_head_p(al_str(al_car(Scrut)), Env, Stbl);
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case is_atom(Scrut) of
                true ->
                    case al_null(maps:get(al_str(Scrut), xar_env_rmap(Env), nil)) of
                        true ->
                            xar_adt_zero_field_in_p(Scrut, Env, Stbl);
                        false -> nil
                    end;
                false -> nil
            end
    end,
    {values, Mv, Env2} = xar_go_env_alloc('__xar_m', Env),
    Slt = case (is_atom(Scrut) andalso (not (Stbl =:= nil orelse Stbl =:= []))) of
        true -> maps:get(("__go_ltype_" ++ Sstr), Stbl, nil);
        false -> nil
    end,
    Stbl2 = case is_list(Slt) of
        true -> al_put(Stbl, ("__go_ltype_" ++ Mv), Slt);
        false -> Stbl
    end,
    Mstr = xar_go_render_match_clauses(Mv, Clauses, Mode, Lvl, Env2, Stbl2, true, IsAdt, MultiRet, nil),
    BindS = case (not al_truthy(xar_str_contains_p(Mstr, Mv))) of
        true -> (Pad ++ "_ = " ++ Sstr ++ "\n");
        false -> case al_truthy(IsAdtLit) of
            true -> (Pad ++ "var " ++ Mv ++ " any = " ++ Sstr ++ "\n");
            false -> (Pad ++ Mv ++ " := " ++ Sstr ++ "\n")
        end
    end,
    (BindS ++ Mstr).

%% Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches.
xar_go_render_recv_match_stmt(Clauses, Mode, Lvl, Env, Stbl, MultiRet) ->
    {values, Pcls, HasAfter, ToE, Abody} = xar_split_recv_clauses(Clauses, nil),
    Pad = xar_go_indent(Lvl),
    IsAdt = xar_match_adt_in_p(Pcls, Env, Stbl),
    case (not al_truthy(HasAfter)) of
        true ->
            {values, Mv, Env2} = xar_go_env_alloc('__xar_msg', Env),
            (Pad ++ Mv ++ " := alRecv() // recv-match\n" ++ case (Pcls =:= nil orelse Pcls =:= []) of
    true -> xar_go_emit_pass(Mode, Lvl, MultiRet);
    false -> xar_go_render_match_clauses(Mv, Pcls, Mode, Lvl, Env2, Stbl, true, IsAdt, MultiRet, nil)
end);
        false ->
            {values, Msgv, Env1} = xar_go_env_alloc('__xar_msg', Env),
            {values, Mv_1, Env2_1} = xar_go_env_alloc('__xar_m', Env1),
            Tstr = xar_go_render_expr(ToE, Env, Stbl),
            Pad1 = xar_go_indent(al_wrap((Lvl + 1))),
            Astr = xar_go_render_stmts(Abody, Mode, al_wrap((Lvl + 1)), Env1, Stbl, MultiRet, nil),
            Mstr = case (Pcls =:= nil orelse Pcls =:= []) of
                true -> xar_go_emit_pass(Mode, al_wrap((Lvl + 1)), MultiRet);
                false ->
                    xar_go_render_match_clauses(
                        Mv_1,
                        Pcls,
                        Mode,
                        al_wrap((Lvl + 1)),
                        Env2_1,
                        Stbl,
                        true,
                        IsAdt,
                        MultiRet,
                        nil
                    )
            end,
            (Pad ++ Msgv ++ " := alRecvTimeout(" ++ Tstr ++ ") // recv-match\n" ++ Pad ++ "if " ++ Msgv ++ " == nil {\n" ++ Astr ++ Pad ++ "} else {\n" ++ case (Pcls =:= nil orelse Pcls =:= []) of
    true -> "";
    false -> (Pad1 ++ Mv_1 ++ " := alAt(" ++ Msgv ++ ", 1)\n")
end ++ Mstr ++ Pad ++ "}\n")
    end.

%% Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, wrapping
%% non-tail binding blocks in `{ ... }` so sequential `let`/`let*` bindings never redeclare Go locals.
xar_go_render_stmts(Stmts, Mode, Lvl, Env, Stbl, MultiRet, Acc) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> bytes_concat(lists:reverse(al_cons(xar_go_emit_pass(Mode, Lvl, MultiRet), Acc)));
        false ->
            Cur = al_car(Stmts),
            Rem = al_cdr(Stmts),
            case (is_list(Rem) andalso Rem =/= []) of
                true -> S1 = case al_truthy(xar_stmt_needs_block_p(Cur, true)) of
                    true ->
                        Pad = xar_go_indent(Lvl),
                        (Pad ++ "{\n" ++ xar_go_render_stmts([Cur], "void", al_wrap((Lvl + 1)), Env, Stbl, nil, nil) ++ Pad ++ "}\n");
                    false -> xar_go_render_stmts([Cur], "void", Lvl, Env, Stbl, nil, nil)
                end,
                xar_go_render_stmts(Rem, Mode, Lvl, Env, Stbl, MultiRet, al_cons(S1, Acc));
                false -> case ((is_list(Cur) andalso Cur =/= []) andalso is_atom(al_car(Cur))) of
                    true -> Hn = al_str(al_car(Cur)),
                    Args = al_cdr(Cur),
                    case (Hn =:= "progn") of
                        true -> case (Args =:= nil orelse Args =:= []) of
                            true -> bytes_concat(lists:reverse(al_cons(xar_go_emit_pass(Mode, Lvl, MultiRet), Acc)));
                            false -> xar_go_render_stmts(Args, Mode, Lvl, Env, Stbl, MultiRet, Acc)
                        end;
                        false -> case (Hn =:= "with-arena") of
                            true -> Pad_1 = xar_go_indent(Lvl),
                            Cbody = case (Args =:= nil orelse Args =:= []) of
                                true -> [nil];
                                false -> Args
                            end,
                            bytes_concat(lists:reverse(al_cons((Pad_1 ++ "// with-arena\n" ++ xar_go_render_stmts(Cbody, Mode, Lvl, Env, Stbl, MultiRet, nil)), Acc)));
                            false -> case (al_truthy(xar_str_eq2(Hn, "let", "par-let")) andalso (is_list(Args) andalso Args =/= [])) of
                                true -> Bnds = al_car(Args),
                                Body = case al_null(al_cdr(Args)) of
                                    true -> [nil];
                                    false -> al_cdr(Args)
                                end,
                                IsPar = (Hn =:= "par-let"),
                                Pad_2 = xar_go_indent(Lvl),
                                case (not al_truthy(xar_proper_list_p(Bnds))) of
                                    true -> xar_go_render_stmts(Body, Mode, Lvl, Env, Stbl, MultiRet, Acc);
                                    false ->
                                        {values, Pbnds, Env2} = xar_go_let_prep_loop(Bnds, Env, Env, Stbl, nil),
                                        Cmt = case al_truthy(IsPar) of
                                            true -> (Pad_2 ++ "// par-let\n");
                                            false -> ""
                                        end,
                                        Bstr = (Cmt ++ xar_go_emit_let_bnds(Pbnds, Lvl, nil)),
                                        xar_go_render_stmts(Body, Mode, Lvl, Env2, Stbl, MultiRet, al_cons(Bstr, Acc))
                                end;
                                false -> case ((Hn =:= "let*") andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> Bnds_1 = al_car(Args),
                                    Body_1 = case al_null(al_cdr(Args)) of
                                        true -> [nil];
                                        false -> al_cdr(Args)
                                    end,
                                    case (not al_truthy(xar_proper_list_p(Bnds_1))) of
                                        true -> xar_go_render_stmts(Body_1, Mode, Lvl, Env, Stbl, MultiRet, Acc);
                                        false ->
                                            {values, Env2_1, Bstr_1} = xar_go_letstar_emit_loop(Bnds_1, Lvl, Env, Stbl, nil),
                                            xar_go_render_stmts(Body_1, Mode, Lvl, Env2_1, Stbl, MultiRet, al_cons(Bstr_1, Acc))
                                    end;
                                    false -> case (al_truthy(xar_str_eq2(Hn, "mv-let", "bind")) andalso
                                        (is_list(Args) andalso Args =/= []) andalso
                                        al_pairp(al_cdr(Args))) of
                                        true -> Vars = al_car(Args),
                                        Prod = al_car(al_cdr(Args)),
                                        Body_2 = case al_null(al_cdr(al_cdr(Args))) of
                                            true -> [nil];
                                            false -> al_cdr(al_cdr(Args))
                                        end,
                                        {values, Env2_2, Bstr_2} = xar_go_emit_mvlet(Vars, Prod, Lvl, Env, Stbl),
                                        xar_go_render_stmts(Body_2, Mode, Lvl, Env2_2, Stbl, MultiRet, al_cons(Bstr_2, Acc));
                                        false -> case (Hn =:= "if") of
                                            true -> N = xar_proper_list_len(Args),
                                            case (N < 2) of
                                                true -> bytes_concat(lists:reverse(al_cons(xar_go_emit_pass(Mode, Lvl, MultiRet), Acc)));
                                                false ->
                                                    Tst = al_car(Args),
                                                    Thn = al_car(al_cdr(Args)),
                                                    Els = case (N >= 3) of
                                                        true -> al_car(al_cdr(al_cdr(Args)));
                                                        false -> nil
                                                    end,
                                                    S = xar_go_render_if_chain(Tst, Thn, Els, Mode, Lvl, Env, Stbl, true, MultiRet, nil),
                                                    bytes_concat(lists:reverse(al_cons(S, Acc)))
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> bytes_concat(lists:reverse(al_cons(xar_go_render_cond_chain(Args, Mode, Lvl, Env, Stbl, true, MultiRet, nil), Acc)));
                                                false -> case (Hn =:= "->>") of
                                                    true -> xar_go_render_stmts([xar_desugar_thread(Args, Env)], Mode, Lvl, Env, Stbl, MultiRet, Acc);
                                                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                                        true -> bytes_concat(lists:reverse(al_cons(xar_go_render_case_stmt(al_car(Args), al_cdr(Args), Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                        false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                                            true -> bytes_concat(lists:reverse(al_cons(xar_go_render_match_stmt(al_car(Args), al_cdr(Args), Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                            false -> case ((Hn =:= "recv-match") andalso (is_list(Args) andalso Args =/= [])) of
                                                                true -> bytes_concat(lists:reverse(al_cons(xar_go_render_recv_match_stmt(Args, Mode, Lvl, Env, Stbl, MultiRet), Acc)));
                                                                false -> case (Hn =:= "error") of
                                                                    true -> Pad_3 = xar_go_indent(Lvl),
                                                                    Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                                    ArgS = al_list_head_or(Vals, "\"error\""),
                                                                    bytes_concat(lists:reverse(al_cons((Pad_3 ++ "panic(" ++ ArgS ++ ")\n"), Acc)));
                                                                    false -> case ((Hn =:= "setq") andalso (xar_proper_list_len(Args) =:= 2) andalso is_atom(al_car(Args))) of
                                                                        true -> Pad_4 = xar_go_indent(Lvl),
                                                                        Vnm = xar_go_env_lookup(al_str(al_car(Args)), Env, Stbl),
                                                                        Val = xar_indent_cont(xar_go_render_expr(al_car(al_cdr(Args)), Env, Stbl), Pad_4),
                                                                        Asgn = (Pad_4 ++ Vnm ++ " = " ++ Val ++ "\n"),
                                                                        Tail = case (Mode =:= "void") of
                                                                            true -> "";
                                                                            false -> (Pad_4 ++ "return " ++ Vnm ++ "\n")
                                                                        end,
                                                                        bytes_concat(lists:reverse(al_cons((Asgn ++ Tail), Acc)));
                                                                        false -> case ((Hn =:= "while") andalso (is_list(Args) andalso Args =/= [])) of
                                                                            true -> Pad_5 = xar_go_indent(Lvl),
                                                                            Cstr = xar_indent_cont(xar_go_render_cond(al_car(Args), Env, Stbl), Pad_5),
                                                                            Bstr_3 = xar_go_render_stmts(al_cdr(Args), "void", al_wrap((Lvl + 1)), Env, Stbl, nil, nil),
                                                                            LoopS = (Pad_5 ++ "for " ++ Cstr ++ " {\n" ++ Bstr_3 ++ Pad_5 ++ "}\n"),
                                                                            Tail_1 = case (Mode =:= "void") of
                                                                                true -> "";
                                                                                false -> xar_go_emit_ret_str("nil", Mode, Lvl, MultiRet)
                                                                            end,
                                                                            bytes_concat(lists:reverse(al_cons((LoopS ++ Tail_1), Acc)));
                                                                            false -> case (Hn =:= "catch-return") of
                                                                                true -> Pad_6 = xar_go_indent(Lvl),
                                                                                Cbody_1 = case (Args =:= nil orelse Args =:= []) of
                                                                                    true -> [nil];
                                                                                    false -> Args
                                                                                end,
                                                                                StblAny = case (Stbl =:= nil orelse Stbl =:= []) of
                                                                                    true -> nil;
                                                                                    false -> al_put(Stbl, "__go_cur_ret_ty", nil)
                                                                                end,
                                                                                Bstr_4 = xar_go_render_stmts(Cbody_1, "ret", al_wrap((Lvl + 1)), Env, StblAny, nil, nil),
                                                                                Call = ("alCatchReturn(func() any {\n" ++ Bstr_4 ++ Pad_6 ++ "})"),
                                                                                bytes_concat(lists:reverse(al_cons(xar_go_emit_ret_str(Call, Mode, Lvl, MultiRet), Acc)));
                                                                                false -> case (Hn =:= "return-val") of
                                                                                    true -> Pad_7 = xar_go_indent(Lvl),
                                                                                    Vstr = case (Args =:= nil orelse Args =:= []) of
                                                                                        true -> "nil";
                                                                                        false -> xar_indent_cont(xar_go_render_expr(al_car(Args), Env, Stbl), Pad_7)
                                                                                    end,
                                                                                    bytes_concat(lists:reverse(al_cons((Pad_7 ++ "alReturnVal(" ++ Vstr ++ ")\n"), Acc)));
                                                                                    false -> case (Hn =:= "values") of
                                                                                        true -> Vals_1 = xar_go_render_expr_list(Args, Env, Stbl, nil),
                                                                                        N_1 = xar_proper_list_len(Vals_1),
                                                                                        Pad_8 = xar_go_indent(Lvl),
                                                                                        case (Mode =:= "void") of
                                                                                            true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "_ = alValues(" ++ xar_indent_cont(string_join(Vals_1, ", "), Pad_8) ++ ")\n"), Acc)));
                                                                                            false -> case (N_1 =:= 0) of
                                                                                                true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return nil\n"), Acc)));
                                                                                                false -> case (N_1 =:= 1) of
                                                                                                    true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return " ++ xar_indent_cont(al_car(Vals_1), Pad_8) ++ "\n"), Acc)));
                                                                                                    false -> case al_truthy(MultiRet) of
                                                                                                        true -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return " ++ xar_indent_cont(string_join(Vals_1, ", "), Pad_8) ++ "\n"), Acc)));
                                                                                                        false -> bytes_concat(lists:reverse(al_cons((Pad_8 ++ "return alValues(" ++ xar_indent_cont(string_join(Vals_1, ", "), Pad_8) ++ ")\n"), Acc)))
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end;
                                                                                        false -> Estr = case (Mode =:= "void") of
                                                                                            true -> xar_go_render_expr(Cur, Env, Stbl);
                                                                                            false -> xar_go_render_ret_expr(Cur, Env, Stbl)
                                                                                        end,
                                                                                        bytes_concat(lists:reverse(al_cons(xar_go_emit_ret_str(Estr, Mode, Lvl, MultiRet), Acc)))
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
                    end;
                    false -> Estr_1 = case (Mode =:= "void") of
                        true -> xar_go_render_expr(Cur, Env, Stbl);
                        false -> xar_go_render_ret_expr(Cur, Env, Stbl)
                    end,
                    bytes_concat(lists:reverse(al_cons(xar_go_emit_ret_str(Estr_1, Mode, Lvl, MultiRet), Acc)))
                end
            end
    end.

%% Bind function or lambda parameters into Go scope, collecting Go types, `&rest`/dotted
%% variadic flags, refinements, and `!unique` notes.
xar_go_bind_params_loop(Ps, IsMacro, Env, Stbl, AccN, AccT, AccP, AccU) ->
    Kw = xar_env_kw(Env),
    case (Ps =:= nil orelse Ps =:= []) of
        true -> {values, lists:reverse(AccN), lists:reverse(AccT), nil, lists:reverse(AccP), lists:reverse(AccU), Env};
        false -> case ((is_list(Ps) andalso Ps =/= []) andalso
            is_atom(al_car(Ps)) andalso
            (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> case al_pairp(al_cdr(Ps)) of
                true ->
                    {values, Sym, HasTy, Ty, HasPred, Pred} = xar_split_typed_param(al_car(al_cdr(Ps))),
                    {values, Nm, Env2} = xar_go_env_alloc_wild(Sym, Env),
                    Tys = case al_truthy(HasTy) of
                        true -> xar_go_render_type(xar_rest_elem_ty(Ty, Env, Stbl), Kw, Env, Stbl);
                        false -> "any"
                    end,
                    NaccP = case al_truthy(HasPred) of
                        true -> al_cons(Pred, AccP);
                        false -> AccP
                    end,
                    {values, lists:reverse(al_cons(Nm, AccN)), lists:reverse(al_cons(Tys, AccT)), true, lists:reverse(NaccP), lists:reverse(AccU), Env2};
                false -> {values, lists:reverse(AccN), lists:reverse(AccT), nil, lists:reverse(AccP), lists:reverse(AccU), Env}
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> {values, Sym_1, HasTy_1, Ty_1, HasPred_1, Pred_1} = xar_split_typed_param(al_car(Ps)),
                {values, Nm_1, Env2_1} = xar_go_env_alloc_wild(Sym_1, Env),
                Tys_1 = case al_truthy(HasTy_1) of
                    true -> xar_go_render_type(Ty_1, Kw, Env, Stbl);
                    false -> "any"
                end,
                NaccP_1 = case al_truthy(HasPred_1) of
                    true -> al_cons(Pred_1, AccP);
                    false -> AccP
                end,
                NaccU = case (al_truthy(HasTy_1) andalso al_truthy(xar_ty_is_unique_p(Ty_1))) of
                    true -> al_cons((Nm_1 ++ ": " ++ al_str(Ty_1)), AccU);
                    false -> AccU
                end,
                xar_go_bind_params_loop(
                    al_cdr(Ps),
                    IsMacro,
                    Env2_1,
                    Stbl,
                    al_cons(Nm_1, AccN),
                    al_cons(Tys_1, AccT),
                    NaccP_1,
                    NaccU
                );
                false -> case is_atom(Ps) of
                    true -> {values, Nm_2, Env2_2} = xar_go_env_alloc_wild(Ps, Env),
                    {values, lists:reverse(al_cons(Nm_2, AccN)), lists:reverse(al_cons("any", AccT)), IsMacro, lists:reverse(AccP), lists:reverse(AccU), Env2_2};
                    false -> {values, lists:reverse(AccN), lists:reverse(AccT), nil, lists:reverse(AccP), lists:reverse(AccU), Env}
                end
            end
        end
    end.

%% Bind a parameter list in a fresh local used-set and merge those few param names into `top-used`
%% (O(|params|) instead of O(|globals|), honoring `&rest` only when `is-macro` is true).
xar_go_bind_params(Params, IsMacro, Env0, Stbl) ->
    TopUsed = xar_env_used(Env0),
    ParamEnv0 = xar_env_with_used(Env0, #{}),
    {values, Pnames, Ptypes, HasRest, Preqs, UniqPs, Env1Raw} = xar_go_bind_params_loop(Params, IsMacro, ParamEnv0, Stbl, nil, nil, nil, nil),
    Env1 = xar_env_with_used(Env1Raw, xar_merge_used_loop(maps:keys(xar_env_used(Env1Raw)), TopUsed)),
    {values, Pnames, Ptypes, HasRest, Preqs, UniqPs, Env1}.

%% Record rendered Go parameter types in the function-local symbol table so `match` can recognize
%% concrete 1-variant struct scrutinees.
xar_go_record_param_types(Pnames, Ptypes, Stbl) ->
    case ((Pnames =:= nil orelse Pnames =:= []) orelse (Ptypes =:= nil orelse Ptypes =:= [])) of
        true -> Stbl;
        false ->
            Nm = al_car(Pnames),
            Ty = al_car(Ptypes),
            xar_go_record_param_types(
                al_cdr(Pnames),
                al_cdr(Ptypes),
                case (is_list(Ty) andalso (not (Ty =:= "any"))) of
                    true -> al_put(Stbl, ("__go_ltype_" ++ Nm), Ty);
                    false -> Stbl
                end
            )
    end.

%% Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters.
xar_go_fmt_params(Pnames, Ptypes, HasRest, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            Nm = al_car(Pnames),
            Ty = al_car(Ptypes),
            IsLast = al_null(al_cdr(Pnames)),
            Entry = case (al_truthy(HasRest) andalso al_truthy(IsLast)) of
                true -> (Nm ++ " ..." ++ Ty);
                false -> (Nm ++ " " ++ Ty)
            end,
            xar_go_fmt_params(al_cdr(Pnames), al_cdr(Ptypes), HasRest, al_cons(Entry, Acc))
    end.

%% Emit `alAssert(..., kind)` statements for function `requires` preconditions or `ensures` postconditions in Go.
xar_go_render_contract_asserts(Exprs, Kind, Env, Stbl, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Es = xar_go_render_cond(al_car(Exprs), Env, Stbl),
            Line = ("\talAssert(" ++ Es ++ ", \"" ++ Kind ++ "\")\n"),
            xar_go_render_contract_asserts(al_cdr(Exprs), Kind, Env, Stbl, al_cons(Line, Acc))
    end.

%% Emit Go `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts.
xar_go_render_contract_comments(Exprs, Kind, Env, Stbl, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Es = xar_sanitize_comment(xar_go_render_expr(al_car(Exprs), Env, Stbl), nil),
            Line = ("\t// " ++ Kind ++ ": " ++ Es ++ "\n"),
            xar_go_render_contract_comments(al_cdr(Exprs), Kind, Env, Stbl, al_cons(Line, Acc))
    end.

%% Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant.
xar_go_render_defun_env(Form, KindTag, Env0, Stbl) ->
    {values, _FnSym, FnRaw, Tparams0} = xar_split_fn_hdr(al_car(al_cdr(Form))),
    {values, Tparams, Evars} = xar_partition_tparams(Tparams0),
    Params = al_car(al_cdr(al_cdr(Form))),
    Rest = al_cdr(al_cdr(al_cdr(Form))),
    Kw = xar_env_kw(Env0),
    Cm = xar_env_curmod(Env0),
    BaseFn = xar_go_sanitize_ident(FnRaw, Kw),
    FnName = case ((not (Cm =:= nil orelse Cm =:= [])) andalso (not al_truthy(xar_go_sole_mod_p(Cm, Stbl)))) of
        true -> xar_go_fix_head((xar_go_mod_flat_pfx(Cm, Kw) ++ "__" ++ BaseFn), Kw);
        false -> BaseFn
    end,
    ModCtx = xar_env_to_mod_ctx(Env0),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, true),
    Bounds = xar_tparam_bounds(Tparams, xar_hdr_constraints(al_car(al_cdr(Form))), nil),
    Tdecl = case al_truthy(xar_any_bounds_p(Bounds)) of
        true -> xar_go_tparams_decl_b(Tvars, Bounds, Stbl, Kw, nil);
        false -> xar_go_fmt_tparams_decl(Tvars, nil)
    end,
    Evset = case (Evars =:= nil orelse Evars =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Evars, #{})
    end,
    StblTp = xar_stbl_with_evset(xar_stbl_with_tpset(Stbl, Tpset), Evset),
    case (not ((Params =:= nil orelse Params =:= []) orelse
        (is_list(Params) andalso Params =/= []) orelse
        is_atom(Params))) of
        true -> ("var " ++ FnName ++ " = " ++ xar_go_render_expr(Params, Env0, Stbl) ++ "\n\n");
        false ->
            {values, HasRet, RawRet, HasCap, CapSpec, Reqs0, Ens0, Decs, Body} = xar_split_defun_parts_ev(Rest, Evset),
            {values, RetTyExpr, HasRpred, Rpred} = case al_truthy(HasRet) of
                true -> xar_split_ret_refinement_tp(RawRet, StblTp, Tpset, ModCtx);
                false -> {values, nil, nil, nil}
            end,
            {values, Pnames, Ptypes, HasRest, ParamReqs, UniqPs, Env1} = xar_go_bind_params(Params, (KindTag =:= "macro"), Env0, StblTp),
            StblFn = xar_go_record_param_types(Pnames, Ptypes, StblTp),
            Reqs = xar_append_fast(ParamReqs, Reqs0),
            Ens = case al_truthy(HasRpred) of
                true -> al_cons(Rpred, Ens0);
                false -> Ens0
            end,
            InferredMv = case al_truthy(HasRet) of
                true -> 0;
                false -> xar_go_body_values_arity(Body)
            end,
            MultiRet = case case al_truthy(HasRet) of true -> xar_go_multi_ret_ty_p(RetTyExpr); false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (InferredMv >= 2)
            end,
            RetAnn = case al_truthy(HasRet) of
                true -> xar_go_render_ret_type_tp(RetTyExpr, Kw, Env1, StblFn, Tpset);
                false -> case (InferredMv >= 2) of
                    true -> xar_go_any_tuple(InferredMv, nil);
                    false -> "any"
                end
            end,
            RetMode = case ((RetAnn =:= "any") orelse (al_len(RetAnn) =:= 0)) of
                true -> "ret";
                false -> "ret-typed"
            end,
            StblBody = case ((RetMode =:= "ret-typed") andalso (not al_truthy(MultiRet))) of
                true -> al_put(StblFn, "__go_cur_ret_ty", RetAnn);
                false -> al_put(StblFn, "__go_cur_ret_ty", nil)
            end,
            RetSp = case (al_len(RetAnn) =:= 0) of
                true -> "";
                false -> (" " ++ RetAnn)
            end,
            UniqAll = case (al_truthy(HasRet) andalso al_truthy(xar_ty_is_unique_p(RetTyExpr))) of
                true -> xar_append_fast(UniqPs, [("-> " ++ al_str(RetTyExpr))]);
                false -> UniqPs
            end,
            CapS = case al_truthy(HasCap) of
                true -> xar_fmt_cap_spec(CapSpec);
                false -> case (not (Evars =:= nil orelse Evars =:= [])) of
                    true -> string_join(Evars, " ");
                    false -> nil
                end
            end,
            KindCmt = case (KindTag =:= "local") of
                true -> "// local\n";
                false -> case (KindTag =:= "macro") of
                    true -> "// macro\n";
                    false -> ""
                end
            end,
            CapCmt = case (CapS =:= nil orelse CapS =:= []) of
                true -> "";
                false -> ("// !caps: " ++ xar_sanitize_comment(CapS, nil) ++ "\n")
            end,
            UniqCmt = case (UniqAll =:= nil orelse UniqAll =:= []) of
                true -> "";
                false -> ("// !unique: " ++ xar_sanitize_comment(string_join(UniqAll, ", "), nil) ++ "\n")
            end,
            DecS = xar_go_render_contract_comments(Decs, "decreases", Env1, StblFn, nil),
            ReqS = xar_go_render_contract_asserts(Reqs, "requires", Env1, StblFn, nil),
            Pstr = xar_go_fmt_params(Pnames, Ptypes, HasRest, nil),
            Bstr = case (Ens =:= nil orelse Ens =:= []) of
                true -> xar_go_render_stmts(Body, RetMode, 1, Env1, StblBody, MultiRet, nil);
                false -> case al_truthy(MultiRet) of
                    true -> (xar_go_render_contract_comments(Ens, "ensures", Env1, StblFn, nil) ++ xar_go_render_stmts(Body, RetMode, 1, Env1, StblBody, MultiRet, nil));
                    false -> {values, ResNm, EnvEns} = xar_go_env_alloc(result, Env1),
                    ResBind = case (al_null(al_cdr(Body)) andalso (not al_truthy(xar_go_compound_form_p(al_car(Body))))) of
                        true -> ("\t" ++ ResNm ++ " := " ++ xar_go_render_ret_expr(al_car(Body), Env1, StblBody) ++ "\n");
                        false -> ("\t" ++ ResNm ++ " := func()" ++ RetSp ++ " {\n" ++ xar_go_render_stmts(Body, RetMode, 2, Env1, StblBody, nil, nil) ++ "\t}()\n")
                    end,
                    (ResBind ++ xar_go_render_contract_asserts(Ens, "ensures", EnvEns, StblFn, nil) ++ "\treturn " ++ ResNm ++ "\n")
                end
            end,
            (KindCmt ++ CapCmt ++ UniqCmt ++ "func " ++ FnName ++ Tdecl ++ "(" ++ Pstr ++ ")" ++ RetSp ++ " {\n" ++ DecS ++ ReqS ++ Bstr ++ "}\n\n")
    end.

%% Convert generic type parameter names to PascalCase Go type parameter identifiers.
xar_go_pascal_tparams(Tparams, Kw, Acc) ->
    case (Tparams =:= nil orelse Tparams =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_go_pascal_tparams(al_cdr(Tparams), Kw, al_cons(xar_go_pascal_ident(al_car(Tparams), Kw), Acc))
    end.

%% Format Go generic type parameter declarations as `[T any, U any]` when non-empty.
xar_go_fmt_tparams_decl(Tvars, Acc) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> ("[" ++ string_join(lists:reverse(Acc), ", ") ++ "]")
            end;
        false -> xar_go_fmt_tparams_decl(al_cdr(Tvars), al_cons((al_car(Tvars) ++ " any"), Acc))
    end.

%% Exported Go name of a trait, honoring the declaration's own casing.
% -spec xar_go_trait_name(string(), any(), any()) -> string().
xar_go_trait_name(Traw, Stbl, Kw) ->
    xar_go_pascal_ident(al_map_get_or(Stbl, ("__trait_pascal_" ++ string:lowercase(Traw)), Traw), Kw).

%% Go constraint one type parameter carries: the trait interface applied to the parameter itself, or
%% an inline interface when a parameter is constrained by several traits.
% -spec xar_go_bound_str(any(), string(), any(), any(), xar_strlist()) -> string().
xar_go_bound_str(Cs, Tv, Stbl, Kw, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true ->
            case al_null(al_cdr(Acc)) of
                true -> al_car(Acc);
                false -> ("interface { " ++ string_join(lists:reverse(Acc), "; ") ++ " }")
            end;
        false ->
            Tlow = string:lowercase(al_car(Cs)),
            Tf = xar_trait_form_of(Tlow, Stbl),
            Gen = case (Tf =:= nil orelse Tf =:= []) of
                true -> nil;
                false ->
                    {values, _Tr, Tyv} = xar_trait_hdr(Tf),
                    (not (Tyv =:= ""))
            end,
            Nm = xar_go_trait_name(al_car(Cs), Stbl, Kw),
            xar_go_bound_str(
                al_cdr(Cs),
                Tv,
                Stbl,
                Kw,
                al_cons(case al_truthy(Gen) of
                    true -> (Nm ++ "[" ++ Tv ++ "]");
                    false -> Nm
                end, Acc)
            )
    end.

%% Format a Go type parameter list carrying Wave-T9C bounds, falling back to `any` where a parameter
%% is unconstrained.
% -spec xar_go_tparams_decl_b(any(), any(), any(), any(), xar_strlist()) -> string().
xar_go_tparams_decl_b(Tvars, Bounds, Stbl, Kw, Acc) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> ("[" ++ string_join(lists:reverse(Acc), ", ") ++ "]")
            end;
        false ->
            Cs = case (Bounds =:= nil orelse Bounds =:= []) of
                true -> nil;
                false -> al_car(Bounds)
            end,
            xar_go_tparams_decl_b(
                al_cdr(Tvars),
                case (Bounds =:= nil orelse Bounds =:= []) of
                    true -> nil;
                    false -> al_cdr(Bounds)
                end,
                Stbl,
                Kw,
                al_cons((al_car(Tvars) ++ " " ++ case (Cs =:= nil orelse Cs =:= []) of
                    true -> "any";
                    false -> xar_go_bound_str(Cs, al_car(Tvars), Stbl, Kw, nil)
                end), Acc)
            )
    end.

%% Format the `name Type` parameters of a Go trait method or generated forwarder.
% -spec xar_go_sig_params(any(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_go_sig_params(Params, Env, Stbl, Kw, Tpset, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, Psym, HasTy, Ty} = xar_split_typed_item(al_car(Params)),
            xar_go_sig_params(
                al_cdr(Params),
                Env,
                Stbl,
                Kw,
                Tpset,
                al_cons((xar_go_sanitize_ident(al_str(Psym), Kw) ++ " " ++ case al_truthy(HasTy) of
                    true -> xar_go_render_type_tp(Ty, Kw, Env, Stbl, Tpset);
                    false -> "any"
                end), Acc)
            )
    end.

%% Argument list of a generated Go forwarder, the parameter names in declaration order.
% -spec xar_go_sig_args(any(), any(), xar_strlist()) -> string().
xar_go_sig_args(Params, Kw, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, Psym, _Ht, _Ty} = xar_split_typed_item(al_car(Params)),
            xar_go_sig_args(al_cdr(Params), Kw, al_cons(xar_go_sanitize_ident(al_str(Psym), Kw), Acc))
    end.

%% Emit the method set of a Go trait interface.
% -spec xar_go_trait_methods(any(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_go_trait_methods(Ms, Env, Stbl, Kw, Tpset, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Mraw, Params, HasRet, Ret} = xar_trait_method_parts(al_car(Ms)),
            xar_go_trait_methods(
                al_cdr(Ms),
                Env,
                Stbl,
                Kw,
                Tpset,
                al_cons(("\t" ++ xar_go_sanitize_ident(Mraw, Kw) ++ "(" ++ xar_go_sig_params(Params, Env, Stbl, Kw, Tpset, nil) ++ ") " ++ case al_truthy(HasRet) of
                    true -> xar_go_render_ret_type_tp(Ret, Kw, Env, Stbl, Tpset);
                    false -> "any"
                end ++ "\n"), Acc)
            )
    end.

%% Render a Wave-T9C trait as a Go constraint interface over its type parameter.
xar_go_render_trait_env(F, Env, Stbl) ->
    {values, Traw, Tyvar} = xar_trait_hdr(F),
    Kw = xar_env_kw(Env),
    Tname = xar_go_trait_name(Traw, Stbl, Kw),
    Tv = case (Tyvar =:= "") of
        true -> "";
        false -> xar_go_pascal_ident(Tyvar, Kw)
    end,
    Tpset = case (Tyvar =:= "") of
        true -> nil;
        false -> al_put(#{}, Tyvar, Tv)
    end,
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Body = xar_go_trait_methods(xar_trait_methods(F), Env, StblTp, Kw, Tpset, nil),
    ("// " ++ xar_sanitize_comment(xar_trait_note(Tname), nil) ++ "\n" ++ "type " ++ Tname ++ case (Tv =:= "") of
    true -> "";
    false -> ("[" ++ Tv ++ " any]")
end ++ " interface {\n" ++ Body ++ "}\n\n").

%% Resolve a per-impl function name in Go, applying the flattened inline-module prefix when the impl
%% lives inside a non-sole module so dictionary methods and forwarders match the emitted definition.
% -spec xar_go_mod_fn_name(string(), any(), any(), any()) -> string().
xar_go_mod_fn_name(Raw, Env, Stbl, Kw) ->
    Cm = xar_env_curmod(Env),
    Base = xar_go_sanitize_ident(Raw, Kw),
    case ((not (Cm =:= nil orelse Cm =:= [])) andalso (not al_truthy(xar_go_sole_mod_p(Cm, Stbl)))) of
        true -> xar_go_fix_head((xar_go_mod_flat_pfx(Cm, Kw) ++ "__" ++ Base), Kw);
        false -> Base
    end.

%% Emit the Go dictionary methods of one impl, each forwarding to the per-impl function that carries
%% the rendered body.
% -spec xar_go_impl_methods(any(), string(), string(), any(), any(), any(), xar_strlist()) -> string().
xar_go_impl_methods(Ds, Recv, Base, Env, Stbl, Kw, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            D = al_car(Ds),
            Mlow = string:lowercase(xar_impl_member_name(D)),
            Fn = xar_go_mod_fn_name((Base ++ "-" ++ Mlow), Env, Stbl, Kw),
            {values, Params, HasRet, Ret} = xar_def_sig_parts(D),
            xar_go_impl_methods(
                al_cdr(Ds),
                Recv,
                Base,
                Env,
                Stbl,
                Kw,
                al_cons(("func (" ++ Recv ++ ") " ++ xar_go_sanitize_ident(Mlow, Kw) ++ "(" ++ xar_go_sig_params(Params, Env, Stbl, Kw, nil, nil) ++ ") " ++ case al_truthy(HasRet) of
                    true -> xar_go_render_ret_type(Ret, Kw, Env, Stbl);
                    false -> "any"
                end ++ " {\n" ++ "\treturn " ++ Fn ++ "(" ++ xar_go_sig_args(Params, Kw, nil) ++ ")\n}\n\n"), Acc)
            )
    end.

%% Format the `x any, y any` parameter list a Go forwarder declares: one forwarder spans every impl
%% of the method, so its parameters stay dynamically typed and each clause asserts its own types.
% -spec xar_go_any_params(any(), any(), xar_strlist()) -> string().
xar_go_any_params(Params, Kw, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, Psym, _Ht, _Ty} = xar_split_typed_item(al_car(Params)),
            xar_go_any_params(
                al_cdr(Params),
                Kw,
                al_cons((xar_go_sanitize_ident(al_str(Psym), Kw) ++ " any"), Acc)
            )
    end.

%% Format one impl clause's arguments using the forwarder's own parameter names `fnames`, asserting
%% each argument to the type that impl declares so impls with different parameter names stay valid.
% -spec xar_go_assert_args(xar_strlist(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_go_assert_args(Fnames, Params, Env, Stbl, Kw, Acc) ->
    case ((Fnames =:= nil orelse Fnames =:= []) orelse (not (is_list(Params) andalso Params =/= []))) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, _Psym, HasTy, Ty} = xar_split_typed_item(al_car(Params)),
            Nm = al_car(Fnames),
            xar_go_assert_args(
                al_cdr(Fnames),
                al_cdr(Params),
                Env,
                Stbl,
                Kw,
                al_cons(case al_truthy(HasTy) of
                    true -> (Nm ++ ".(" ++ xar_go_render_type(Ty, Kw, Env, Stbl) ++ ")");
                    false -> Nm
                end, Acc)
            )
    end.

%% Emit one type-asserted `if` clause per impl in a Go multi-impl forwarder, adding a `len(...)`
%% check for length-indexed vector impls and leaving the last impl unguarded.
% -spec xar_go_forwarder_clauses(any(), string(), xar_strlist(), string(), any(), any(), any(), xar_strlist()) -> string().
xar_go_forwarder_clauses(Defs, Mlow, Fnames, Vn, Env, Stbl, Kw, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Traw, Ty} = xar_impl_hdr(al_car(Defs)),
            Last = al_null(al_cdr(Defs)),
            D = al_car(xar_filter(
    xar_impl_members(al_car(Defs)),
    fun(M) -> (string:lowercase(xar_impl_member_name(M)) =:= Mlow) end
)),
            Fn = xar_go_mod_fn_name((xar_impl_base_raw(Traw, Ty) ++ "-" ++ Mlow), Env, Stbl, Kw),
            Gty = xar_go_render_type(Ty, Kw, Env, Stbl),
            Vlen = xar_ty_sized_len(Ty),
            Lchk = case (Vlen >= 0) of
                true -> (" && len(" ++ Vn ++ ".(" ++ Gty ++ ")) == " ++ al_str(Vlen));
                false -> ""
            end,
            {values, Params, _Hr, _Rt} = xar_def_sig_parts(D),
            Call = (Fn ++ "(" ++ xar_go_assert_args(Fnames, Params, Env, Stbl, Kw, nil) ++ ")"),
            xar_go_forwarder_clauses(
                al_cdr(Defs),
                Mlow,
                Fnames,
                Vn,
                Env,
                Stbl,
                Kw,
                al_cons(case al_truthy(Last) of
                    true -> ("\treturn " ++ Call ++ "\n");
                    false -> ("\tif _, ok := " ++ Vn ++ ".(" ++ Gty ++ "); ok" ++ Lchk ++ " {\n" ++ "\t\treturn " ++ Call ++ "\n\t}\n")
                end, Acc)
            )
    end.

%% Check whether every impl in `defs` renders the same Go return type for `mlow`; return that common
%% type, or `"any"` when impls disagree (such as a method returning the trait's type parameter `a`).
% -spec xar_go_common_ret_type(any(), string(), string(), any(), any(), any()) -> string().
xar_go_common_ret_type(Defs, Mlow, Cur, Env, Stbl, Kw) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Cur;
        false ->
            D = al_car(xar_filter(
    xar_impl_members(al_car(Defs)),
    fun(M) -> (string:lowercase(xar_impl_member_name(M)) =:= Mlow) end
)),
            {values, _P, HasRet, Ret} = xar_def_sig_parts(D),
            Rty = case al_truthy(HasRet) of
                true -> xar_go_render_ret_type(Ret, Kw, Env, Stbl);
                false -> "any"
            end,
            case (Cur =:= "") of
                true -> xar_go_common_ret_type(al_cdr(Defs), Mlow, Rty, Env, Stbl, Kw);
                false -> case (xar_strip_blk_cmts(Cur) =:= xar_strip_blk_cmts(Rty)) of
                    true -> xar_go_common_ret_type(al_cdr(Defs), Mlow, Cur, Env, Stbl, Kw);
                    false -> "any"
                end
            end
    end.

%% Emit the Go monomorphic forwarders of a trait: one package-level function per method, forwarding
%% to the single impl or asserting the implementing argument's type across several impls.
% -spec xar_go_trait_forwarders(any(), any(), any(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_go_trait_forwarders(Mlows, Tlow, Tf, Impls, Env, Stbl, Kw, Acc) ->
    case (Mlows =:= nil orelse Mlows =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Mlow = al_car(Mlows),
            Defs = xar_filter(Impls, fun(I) -> xar_impl_has_member_p(I, Mlow) end),
            Skip = ((Defs =:= nil orelse Defs =:= []) orelse
                (not al_truthy(xar_trait_owns_method_p(Tlow, Mlow, Stbl)))),
            xar_go_trait_forwarders(
                al_cdr(Mlows),
                Tlow,
                Tf,
                Impls,
                Env,
                Stbl,
                Kw,
                case al_truthy(Skip) of
                    true -> Acc;
                    false ->
                        D = al_car(xar_filter(
                    xar_impl_members(al_car(Defs)),
                    fun(M) -> (string:lowercase(xar_impl_member_name(M)) =:= Mlow) end
                )),
                        {values, Params, HasRet, Ret} = xar_def_sig_parts(D),
                        Vars = xar_go_sig_args(Params, Kw, nil),
                        Didx = xar_trait_dispatch_idx(Mlow, Tf),
                        Names = xar_map_list(xar_param_syms(Params, nil), fun(Ps) -> xar_go_sanitize_ident(al_str(Ps), Kw) end),
                        Vn = case ((Didx < 0) orelse (Didx >= xar_proper_list_len(Names))) of
                            true -> "";
                            false -> al_nth(Didx, Names)
                        end,
                        Ordered = case al_null(al_cdr(Defs)) of
                            true -> Defs;
                            false -> case (Vn =:= "") of
                                true -> [al_car(Defs)];
                                false -> Defs
                            end
                        end,
                        Single = al_null(al_cdr(Ordered)),
                        RetS = case al_truthy(Single) of
                            true ->
                                case al_truthy(HasRet) of
                                    true -> xar_go_render_ret_type(Ret, Kw, Env, Stbl);
                                    false -> "any"
                                end;
                            false -> xar_go_common_ret_type(Ordered, Mlow, "", Env, Stbl, Kw)
                        end,
                        al_cons(("// " ++ xar_sanitize_comment(
                    ("Alien resolves trait method " ++ Mlow ++ " statically; this view forwards to the impls."),
                    nil
                ) ++ "\n" ++ "func " ++ xar_go_sanitize_ident(Mlow, Kw) ++ "(" ++ case al_truthy(Single) of
                    true -> xar_go_sig_params(Params, Env, Stbl, Kw, nil, nil);
                    false -> xar_go_any_params(Params, Kw, nil)
                end ++ ") " ++ RetS ++ " {\n" ++ case al_truthy(Single) of
                    true ->
                        ("\treturn " ++ begin
                    {values, Traw, Ty} = xar_impl_hdr(al_car(Ordered)),
                    xar_go_mod_fn_name((xar_impl_base_raw(Traw, Ty) ++ "-" ++ Mlow), Env, Stbl, Kw)
                end ++ "(" ++ Vars ++ ")\n");
                    false -> xar_go_forwarder_clauses(Ordered, Mlow, Names, Vn, Env, Stbl, Kw, nil)
                end ++ "}\n\n"), Acc)
                end
            )
    end.

%% Render a Wave-T9C impl in Go: the per-impl functions, an empty dictionary type carrying the trait
%% methods, a compile-time conformance check (when the trait is declared in this unit), and the
%% monomorphic forwarders.
xar_go_render_impl_env(F, Env, Stbl) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Kw = xar_env_kw(Env),
    Tlow = string:lowercase(Traw),
    Tname = xar_go_trait_name(Traw, Stbl, Kw),
    Base = xar_impl_base_raw(Traw, Ty),
    Recv = xar_go_pascal_ident(Base, Kw),
    Ds = xar_impl_members(F),
    Bodies = xar_go_render_impl_bodies(xar_impl_renamed_members(F), Env, Stbl, nil),
    Tf = xar_trait_form_of(Tlow, Stbl),
    Gen = case (Tf =:= nil orelse Tf =:= []) of
        true -> nil;
        false ->
            {values, _Tr, Tyv} = xar_trait_hdr(Tf),
            (not (Tyv =:= ""))
    end,
    Tystr = xar_go_render_type(Ty, Kw, Env, Stbl),
    Conf = case (Tf =:= nil orelse Tf =:= []) of
        true -> "";
        false ->
            ("var _ " ++ Tname ++ case al_truthy(Gen) of
    true -> ("[" ++ Tystr ++ "]");
    false -> ""
end ++ " = " ++ Recv ++ "{}\n\n")
    end,
    Fwd = case al_truthy(xar_impl_is_last_p(F, xar_trait_impls(Tlow, Stbl))) of
        true ->
            xar_go_trait_forwarders(
                xar_trait_method_lows(Tf, xar_trait_impls(Tlow, Stbl)),
                Tlow,
                Tf,
                xar_trait_impls(Tlow, Stbl),
                Env,
                Stbl,
                Kw,
                nil
            );
        false -> ""
    end,
    (Bodies ++ "// " ++ xar_sanitize_comment(("Alien impl (" ++ Tname ++ " " ++ xar_ty_expr_label(Ty) ++ ")"), nil) ++ "\n" ++ "type " ++ Recv ++ " struct{}\n\n" ++ xar_go_impl_methods(Ds, Recv, Base, Env, Stbl, Kw, nil) ++ Conf ++ Fwd).

%% Render the per-impl member functions of an impl with the ordinary Go function renderer.
% -spec xar_go_render_impl_bodies(any(), any(), any(), xar_strlist()) -> string().
xar_go_render_impl_bodies(Ds, Env, Stbl, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_go_render_impl_bodies(
                al_cdr(Ds),
                Env,
                Stbl,
                al_cons(xar_go_render_defun_env(al_car(Ds), "pub", Env, Stbl), Acc)
            )
    end.

%% Format Go generic type argument applications as `[T, U]` when non-empty.
xar_go_fmt_tparams_use(Tvars) ->
    case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false -> ("[" ++ string_join(Tvars, ", ") ++ "]")
    end.

%% Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields.
xar_go_prep_struct_fields(Fields, Env, Stbl, Kw, Slow, Tpset, AccFn, AccPn, AccT, SeenF) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> {values, lists:reverse(AccFn), lists:reverse(AccPn), lists:reverse(AccT)};
        false ->
            {values, Fsym, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            Fbase = xar_go_field_name(al_str(Fsym), Kw),
            Fnm = case maps:is_key(Fbase, SeenF) of
                true -> xar_mangle_fresh(Fbase, 2, SeenF, SeenF);
                false -> Fbase
            end,
            Pnm = xar_go_sanitize_ident(al_str(Fsym), Kw),
            Fty0 = case al_truthy(HasTy) of
                true -> xar_go_render_type_tp(Ty, Kw, Env, Stbl, Tpset);
                false -> "any"
            end,
            IsSelf = case al_truthy(HasTy) of
                true ->
                    ((not (Slow =:= nil orelse Slow =:= [])) andalso
                        ((is_atom(Ty) andalso (string:lowercase(al_str(Ty)) =:= Slow)) orelse
                            ((is_list(Ty) andalso Ty =/= []) andalso
                                is_atom(al_car(Ty)) andalso
                                (string:lowercase(al_str(al_car(Ty))) =:= Slow))));
                false -> nil
            end,
            Fty = case al_truthy(IsSelf) of
                true -> ("*" ++ Fty0);
                false -> Fty0
            end,
            xar_go_prep_struct_fields(
                al_cdr(Fields),
                Env,
                Stbl,
                Kw,
                Slow,
                Tpset,
                al_cons(Fnm, AccFn),
                al_cons(Pnm, AccPn),
                al_cons(Fty, AccT),
                al_put(SeenF, Fnm, true)
            )
    end.

%% Format Go struct field declarations as tab-indented `Field Type` lines.
xar_go_struct_field_lines(Fnames, Ftypes, Acc) ->
    case (Fnames =:= nil orelse Fnames =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_go_struct_field_lines(
                al_cdr(Fnames),
                al_cdr(Ftypes),
                al_cons(("\t" ++ al_car(Fnames) ++ " " ++ al_car(Ftypes) ++ "\n"), Acc)
            )
    end.

%% Format constructor parameter declarations as comma-separated `name Type` pairs for Go `make<Struct>` helpers.
xar_go_ctor_params(Pnames, Ftypes, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            xar_go_ctor_params(
                al_cdr(Pnames),
                al_cdr(Ftypes),
                al_cons((al_car(Pnames) ++ " " ++ al_car(Ftypes)), Acc)
            )
    end.

%% Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors.
xar_go_ctor_inits(Fnames, Pnames, Acc) ->
    case (Fnames =:= nil orelse Fnames =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            xar_go_ctor_inits(
                al_cdr(Fnames),
                al_cdr(Pnames),
                al_cons((al_car(Fnames) ++ ": " ++ al_car(Pnames)), Acc)
            )
    end.

%% Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined.
xar_go_render_defstruct_env(Form, Env, Stbl) ->
    {values, _Ssym, SnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    Slow = string:lowercase(SnameRaw),
    Cname = xar_go_lookup_pascal(SnameRaw, Env, Stbl, Kw),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, true),
    Tdecl = xar_go_fmt_tparams_decl(Tvars, nil),
    Tuse = xar_go_fmt_tparams_use(Tvars),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Fields = xar_struct_fields_ctx(
        Form,
        StblTp,
        case (Tpset =:= nil orelse Tpset =:= []) of
            true -> #{};
            false -> Tpset
        end,
        xar_env_to_mod_ctx(Env)
    ),
    {values, Fnames, Pnames, Ftypes} = xar_go_prep_struct_fields(Fields, Env, StblTp, Kw, Slow, Tpset, nil, nil, nil, #{}),
    Tdef = case (Fnames =:= nil orelse Fnames =:= []) of
        true -> ("type " ++ Cname ++ Tdecl ++ " struct{}\n\n");
        false -> ("type " ++ Cname ++ Tdecl ++ " struct {\n" ++ xar_go_struct_field_lines(Fnames, Ftypes, nil) ++ "}\n\n")
    end,
    MakeRaw = ("make-" ++ SnameRaw),
    UserHasMake = (not al_null(maps:get(MakeRaw, xar_env_rmap(Env), nil))),
    MakeBase = xar_go_sanitize_ident(MakeRaw, Kw),
    MakeFn = case ((not (Cm =:= nil orelse Cm =:= [])) andalso (not al_truthy(xar_go_sole_mod_p(Cm, Stbl)))) of
        true -> xar_go_fix_head((xar_go_mod_flat_pfx(Cm, Kw) ++ "__" ++ MakeBase), Kw);
        false -> MakeBase
    end,
    Ctor = case al_truthy(UserHasMake) of
        true -> "";
        false -> ("func " ++ MakeFn ++ Tdecl ++ "(" ++ xar_go_ctor_params(Pnames, Ftypes, nil) ++ ") " ++ Cname ++ Tuse ++ " {\n" ++ "\treturn " ++ Cname ++ Tuse ++ "{" ++ xar_go_ctor_inits(Fnames, Pnames, nil) ++ "}\n" ++ "}\n\n")
    end,
    (Tdef ++ Ctor).

%% Render each `(data ...)` ADT variant as a Go struct type, omitting the marker method for 1-variant
%% same-name ADTs and disambiguating any colliding variant struct name in multi-variant ADTs.
xar_go_render_data_variants(Variants, Env, Tname, Tvars, Tpset, Stbl, Kw, OmitIface, Acc) ->
    case (Variants =:= nil orelse Variants =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            V = al_car(Variants),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vname0 = xar_go_lookup_pascal(Vraw, Env, Stbl, Kw),
            Vname = case ((not al_truthy(OmitIface)) andalso (Vname0 =:= Tname)) of
                true -> (Vname0 ++ "Variant");
                false -> Vname0
            end,
            Fields = case (is_list(V) andalso V =/= []) of
                true -> al_cdr(V);
                false -> nil
            end,
            Tdecl = xar_go_fmt_tparams_decl(Tvars, nil),
            Tuse = xar_go_fmt_tparams_use(Tvars),
            Marker = ("is" ++ Tname ++ "()"),
            {values, Fnames, _Pnames, Ftypes} = xar_go_prep_struct_fields(Fields, Env, Stbl, Kw, nil, Tpset, nil, nil, nil, #{}),
            Mdef = case al_truthy(OmitIface) of
                true -> "";
                false -> ("func (" ++ Vname ++ Tuse ++ ") " ++ Marker ++ " {}\n\n")
            end,
            Vdef = case (Fnames =:= nil orelse Fnames =:= []) of
                true -> ("type " ++ Vname ++ Tdecl ++ " struct{}\n\n" ++ Mdef);
                false -> ("type " ++ Vname ++ Tdecl ++ " struct {\n" ++ xar_go_struct_field_lines(Fnames, Ftypes, nil) ++ "}\n\n" ++ Mdef)
            end,
            xar_go_render_data_variants(
                al_cdr(Variants),
                Env,
                Tname,
                Tvars,
                Tpset,
                Stbl,
                Kw,
                OmitIface,
                al_cons(Vdef, Acc)
            )
    end.

%% Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant
%% struct types, or directly as a concrete struct when a single variant shares the ADT's exact name.
xar_go_render_data_env(Form, Env, Stbl) ->
    {values, _Tsym, TnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Kw = xar_env_kw(Env),
    Tname = xar_go_lookup_pascal(TnameRaw, Env, Stbl, Kw),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, true),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Tdecl = xar_go_fmt_tparams_decl(Tvars, nil),
    Vs = al_cdr(al_cdr(Form)),
    SingleSame = case (is_list(Vs) andalso Vs =/= []) of
        true ->
            case al_null(al_cdr(Vs)) of
                true ->
                    begin
                        V0 = al_car(Vs),
                        Vraw = case (is_list(V0) andalso V0 =/= []) of
                            true -> al_str(al_car(V0));
                            false -> al_str(V0)
                        end,
                        (xar_go_lookup_pascal(Vraw, Env, Stbl, Kw) =:= Tname)
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Iface = case al_truthy(SingleSame) of
        true -> "";
        false -> ("type " ++ Tname ++ Tdecl ++ " interface {\n\tis" ++ Tname ++ "()\n}\n\n")
    end,
    Vdefs = xar_go_render_data_variants(Vs, Env, Tname, Tvars, Tpset, StblTp, Kw, SingleSame, nil),
    (Iface ++ Vdefs).

%% Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias.
xar_go_render_type_alias_env(Form, Env, Stbl) ->
    {values, _Tsym, TnameRaw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    Kw = xar_env_kw(Env),
    Cname = xar_go_lookup_pascal(TnameRaw, Env, Stbl, Kw),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, true),
    Tdecl = xar_go_fmt_tparams_decl(Tvars, nil),
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Rhs = xar_go_render_type_tp(al_car(al_cdr(al_cdr(Form))), Kw, Env, StblTp, Tpset),
    ("type " ++ Cname ++ Tdecl ++ " = " ++ Rhs ++ "\n\n").

%% Render external `(import ...)` forms as Go comments while eliding imports of inline modules defined in the same file.
xar_go_render_import(Args, Stbl) ->
    case ((Args =:= nil orelse Args =:= []) orelse (not is_atom(al_car(Args)))) of
        true -> "";
        false ->
            Mraw = al_str(al_car(Args)),
            Mlow = string:lowercase(Mraw),
            case al_truthy(xar_inline_mod_p(Mlow, Stbl)) of
                true -> "";
                false ->
                    {values, HasAl, Alias, HasOn, Onlys} = xar_parse_import_opts(al_cdr(Args), nil, nil, nil, nil),
                    Ap = case al_truthy(HasAl) of
                        true -> (" as " ++ al_str(Alias));
                        false -> ""
                    end,
                    Op = case (al_truthy(HasOn) andalso al_truthy(xar_proper_list_p(Onlys))) of
                        true -> (" (" ++ string_join(xar_export_names(Onlys, nil), ", ") ++ ")");
                        false -> ""
                    end,
                    ("// import " ++ xar_sanitize_comment((Mraw ++ Ap ++ Op), nil) ++ "\n\n")
            end
    end.

%% Render a `(module ...)` block in Go by seeding a module-scoped environment and emitting its comment header and flattened body.
xar_go_render_module_env(Form, Env, Stbl, Annotate, Docmap, DocPfx) ->
    Mname = al_str(al_car(al_cdr(Form))),
    Mlow = string:lowercase(Mname),
    Body = al_cdr(al_cdr(Form)),
    Menv0 = xar_env_with_mod(xar_env_with_used(xar_go_env_empty(Stbl), xar_env_used(Env)), Mlow, #{}, #{}),
    Menv = xar_go_env_seed_top_defs(Body, Menv0, Stbl),
    Bstr = xar_go_render_top_loop(Body, Stbl, Annotate, Menv, Docmap, DocPfx, 0, nil),
    ("// module " ++ xar_sanitize_comment(Mname, nil) ++ "\n\n" ++ Bstr).

%% Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks.
xar_go_render_top_form(F, Env, Stbl, Annotate, Docmap, DocPfx, Idx) ->
    case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
        true ->
            Hn = al_str(al_car(F)),
            Flen = xar_proper_list_len(F),
            case ((Flen >= 3) andalso
                ((((Hn =:= "defun") orelse (Hn =:= "defun-local") orelse (Hn =:= "def") orelse (Hn =:= "def-")) andalso
                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                    ((Hn =:= "defmacro") andalso is_atom(al_car(al_cdr(F)))))) of
                true -> Ktag = case al_truthy(xar_str_eq2(Hn, "defun-local", "def-")) of
                    true -> "local";
                    false -> case (Hn =:= "defmacro") of
                        true -> "macro";
                        false -> "pub"
                    end
                end,
                xar_go_render_defun_env(F, Ktag, Env, Stbl);
                false -> case (al_truthy(xar_str_eq2(Hn, "defstruct", "struct")) andalso
                    (Flen >= 2) andalso
                    (is_atom(al_car(al_cdr(F))) orelse
                        (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                    true -> xar_go_render_defstruct_env(F, Env, Stbl);
                    false -> case ((Hn =:= "data") andalso
                        (Flen >= 2) andalso
                        (is_atom(al_car(al_cdr(F))) orelse
                            (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                        true -> xar_go_render_data_env(F, Env, Stbl);
                        false -> case ((Hn =:= "type") andalso
                            (Flen >= 3) andalso
                            (is_atom(al_car(al_cdr(F))) orelse
                                (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                            true -> xar_go_render_type_alias_env(F, Env, Stbl);
                            false -> case ((Hn =:= "defvar") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                                true -> Vnm = xar_go_sanitize_ident(al_str(al_car(al_cdr(F))), xar_env_kw(Env)),
                                Vval = case (Flen >= 3) of
                                    true -> xar_go_render_expr(al_car(al_cdr(al_cdr(F))), Env, Stbl);
                                    false -> "nil"
                                end,
                                ("var " ++ Vnm ++ " = " ++ Vval ++ "\n\n");
                                false -> case (Hn =:= "export") of
                                    true -> ("// export: " ++ xar_sanitize_comment(string_join(xar_export_names(al_cdr(F), nil), ", "), nil) ++ "\n\n");
                                    false -> case (Hn =:= "extern-c") of
                                        true -> xar_render_extern_c(F, Env, "go");
                                        false -> case (Hn =:= "export-c") of
                                            true -> xar_render_export_c(F, Env, "go");
                                            false -> case (Hn =:= "import") of
                                                true -> xar_go_render_import(al_cdr(F), Stbl);
                                                false -> case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                                                    true -> Cpfx = case (DocPfx =:= "t:") of
                                                        true -> ("m:" ++ al_str(Idx) ++ ":");
                                                        false -> ""
                                                    end,
                                                    xar_go_render_module_env(F, Env, Stbl, Annotate, Docmap, Cpfx);
                                                    false -> case al_truthy(xar_trait_form_p(F)) of
                                                        true -> xar_go_render_trait_env(F, Env, Stbl);
                                                        false -> case al_truthy(xar_impl_form_p(F)) of
                                                            true -> xar_go_render_impl_env(F, Env, Stbl);
                                                            false -> ("func init() {\n" ++ xar_go_render_stmts([F], "void", 1, Env, Stbl, nil, nil) ++ "}\n\n")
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
            end;
        false -> ("func init() {\n" ++ xar_go_render_stmts([F], "void", 1, Env, Stbl, nil, nil) ++ "}\n\n")
    end.

%% Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines.
xar_go_render_top_loop(Forms, Stbl, Annotate, Env, Docmap, DocPfx, Idx, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            F = al_car(Forms),
            IsImp = ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (al_str(al_car(F)) =:= "import")),
            Env2 = case al_truthy(IsImp) of
                true -> xar_go_env_apply_import(Env, F, Stbl);
                false -> Env
            end,
            Code = xar_go_render_top_form(F, Env, Stbl, Annotate, Docmap, DocPfx, Idx),
            case (al_truthy(IsImp) andalso (al_len(Code) =:= 0)) of
                true -> xar_go_render_top_loop(al_cdr(Forms), Stbl, Annotate, Env2, Docmap, DocPfx, al_wrap((Idx + 1)), Acc);
                false ->
                    Ann = case al_truthy(Annotate) of
                        true -> xar_annotate_line(F, "go");
                        false -> ""
                    end,
                    Doc = xar_render_docblock_for(F, Docmap, DocPfx, Idx, "go"),
                    xar_go_render_top_loop(
                        al_cdr(Forms),
                        Stbl,
                        Annotate,
                        Env2,
                        Docmap,
                        DocPfx,
                        al_wrap((Idx + 1)),
                        [Code | [Doc | al_cons(Ann, Acc)]]
                    )
            end
    end.

%% Emit Go source definitions for only the `Al*` types and `al*` runtime helper functions present in the used set.
xar_go_prelude_code(Used) ->
    (case (maps:is_key("AlSym", Used) orelse maps:is_key("alSym", Used)) of
    true -> "type AlSym string\n\n";
    false -> ""
end ++ case maps:is_key("AlPid", Used) of
    true -> "type AlPid[M any] any\n\n";
    false -> ""
end ++ case (maps:is_key("AlPair", Used) orelse
    maps:is_key("alCons", Used) orelse
    maps:is_key("alHead", Used) orelse
    maps:is_key("alTail", Used) orelse
    maps:is_key("alIsPair", Used)) of
    true -> "type AlPair struct {\n\tHead any\n\tTail any\n}\n\n";
    false -> ""
end ++ case maps:is_key("alSym", Used) of
    true -> "func alSym(s string) AlSym { return AlSym(s) }\n";
    false -> ""
end ++ case maps:is_key("alTruthy", Used) of
    true -> "func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, \"\", [] are true)\n";
    false -> ""
end ++ case maps:is_key("alAnd", Used) of
    true -> "func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }\n";
    false -> ""
end ++ case maps:is_key("alOr", Used) of
    true -> "func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }\n";
    false -> ""
end ++ case maps:is_key("alEq", Used) of
    true -> ("func alEq(a, b any) (eq bool) {\n" ++ "\tswitch a.(type) {\n" ++ "\tcase []any, map[any]any:\n" ++ "\t\treturn false\n" ++ "\t}\n" ++ "\tdefer func() {\n" ++ "\t\tif recover() != nil {\n" ++ "\t\t\teq = false\n" ++ "\t\t}\n" ++ "\t}()\n" ++ "\treturn a == b\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alEqual", Used) of
    true -> ("func alEqual(a, b any) bool { // structural equality\n" ++ "\tswitch x := a.(type) {\n" ++ "\tcase []any:\n" ++ "\t\ty, ok := b.([]any)\n" ++ "\t\tif !ok || len(x) != len(y) {\n" ++ "\t\t\treturn false\n" ++ "\t\t}\n" ++ "\t\tfor i := range x {\n" ++ "\t\t\tif !alEqual(x[i], y[i]) {\n" ++ "\t\t\t\treturn false\n" ++ "\t\t\t}\n" ++ "\t\t}\n" ++ "\t\treturn true\n" ++ "\tcase map[any]any:\n" ++ "\t\ty, ok := b.(map[any]any)\n" ++ "\t\tif !ok || len(x) != len(y) {\n" ++ "\t\t\treturn false\n" ++ "\t\t}\n" ++ "\t\tfor k, v := range x {\n" ++ "\t\t\tyv, exists := y[k]\n" ++ "\t\t\tif !exists || !alEqual(v, yv) {\n" ++ "\t\t\t\treturn false\n" ++ "\t\t\t}\n" ++ "\t\t}\n" ++ "\t\treturn true\n" ++ "\tdefault:\n" ++ "\t\treturn alEq(a, b)\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alDiv", Used) of
    true -> "func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored\n";
    false -> ""
end ++ case maps:is_key("alMod", Used) of
    true -> "func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored\n";
    false -> ""
end ++ case maps:is_key("alWrap", Used) of
    true -> "func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap\n";
    false -> ""
end ++ case maps:is_key("alShl", Used) of
    true -> "func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }\n";
    false -> ""
end ++ case maps:is_key("alShr", Used) of
    true -> "func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }\n";
    false -> ""
end ++ case maps:is_key("alAt", Used) of
    true -> ("func alAt(v any, i int64) any {\n" ++ "\tswitch x := v.(type) {\n" ++ "\tcase string:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn int64(x[i])\n" ++ "\tcase []any:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn x[i]\n" ++ "\tcase []float64:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn x[i]\n" ++ "\tcase []int64:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn x[i]\n" ++ "\tcase []float32:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn float64(x[i])\n" ++ "\tcase []int32:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn int64(x[i])\n" ++ "\tcase []uint8:\n" ++ "\t\tif i < 0 { i += int64(len(x)) }\n" ++ "\t\treturn int64(x[i])\n" ++ "\tdefault:\n" ++ "\t\treturn nil\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alVecRef", Used) of
    true -> "func alVecRef(v any, i int64) any { return alAt(v, i) }\n";
    false -> ""
end ++ case maps:is_key("alVecFromList", Used) of
    true -> ("func alVecFromList(xs any) []any {\n" ++ "\tif s, ok := xs.([]any); ok {\n" ++ "\t\tout := make([]any, len(s))\n" ++ "\t\tcopy(out, s)\n" ++ "\t\treturn out\n" ++ "\t}\n" ++ "\tvar out []any\n" ++ "\tfor p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {\n" ++ "\t\tout = append(out, p.Head)\n" ++ "\t\txs = p.Tail\n" ++ "\t}\n" ++ "\treturn out\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alVecSum", Used) of
    true -> ("func alVecSum(v any) any {\n" ++ "\tswitch xs := v.(type) {\n" ++ "\tcase []float64:\n" ++ "\t\tvar s float64\n" ++ "\t\tfor _, x := range xs {\n" ++ "\t\t\ts += x\n" ++ "\t\t}\n" ++ "\t\treturn s\n" ++ "\tcase []float32:\n" ++ "\t\tvar s float64\n" ++ "\t\tfor _, x := range xs {\n" ++ "\t\t\ts += float64(x)\n" ++ "\t\t}\n" ++ "\t\treturn s\n" ++ "\tcase []int64:\n" ++ "\t\tvar s int64\n" ++ "\t\tfor _, x := range xs {\n" ++ "\t\t\ts += x\n" ++ "\t\t}\n" ++ "\t\treturn s\n" ++ "\tcase []int32:\n" ++ "\t\tvar s int64\n" ++ "\t\tfor _, x := range xs {\n" ++ "\t\t\ts += int64(x)\n" ++ "\t\t}\n" ++ "\t\treturn s\n" ++ "\tcase []uint8:\n" ++ "\t\tvar s int64\n" ++ "\t\tfor _, x := range xs {\n" ++ "\t\t\ts += int64(x)\n" ++ "\t\t}\n" ++ "\t\treturn s\n" ++ "\tcase []any:\n" ++ "\t\tvar sf float64\n" ++ "\t\tvar si int64\n" ++ "\t\tisF := false\n" ++ "\t\tfor _, e := range xs {\n" ++ "\t\t\tswitch n := e.(type) {\n" ++ "\t\t\tcase float64:\n" ++ "\t\t\t\tif !isF {\n" ++ "\t\t\t\t\tsf = float64(si)\n" ++ "\t\t\t\t\tisF = true\n" ++ "\t\t\t\t}\n" ++ "\t\t\t\tsf += n\n" ++ "\t\t\tcase int64:\n" ++ "\t\t\t\tif isF {\n" ++ "\t\t\t\t\tsf += float64(n)\n" ++ "\t\t\t\t} else {\n" ++ "\t\t\t\t\tsi += n\n" ++ "\t\t\t\t}\n" ++ "\t\t\tcase int:\n" ++ "\t\t\t\tif isF {\n" ++ "\t\t\t\t\tsf += float64(n)\n" ++ "\t\t\t\t} else {\n" ++ "\t\t\t\t\tsi += int64(n)\n" ++ "\t\t\t\t}\n" ++ "\t\t\t}\n" ++ "\t\t}\n" ++ "\t\tif isF {\n" ++ "\t\t\treturn sf\n" ++ "\t\t}\n" ++ "\t\treturn si\n" ++ "\tdefault:\n" ++ "\t\treturn int64(0)\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alVecGetOr", Used) of
    true -> ("func alVecGetOr(v any, i any, d any) any {\n" ++ "\txs, ok := v.([]any)\n" ++ "\tif !ok {\n" ++ "\t\tpanic(\"vec-get-or: expected vec\")\n" ++ "\t}\n" ++ "\tvar idx int64\n" ++ "\tswitch iv := i.(type) {\n" ++ "\tcase int64:\n" ++ "\t\tidx = iv\n" ++ "\tcase int:\n" ++ "\t\tidx = int64(iv)\n" ++ "\tdefault:\n" ++ "\t\tpanic(\"vec-get-or: expected integer index\")\n" ++ "\t}\n" ++ "\tif idx < 0 {\n" ++ "\t\tidx += int64(len(xs))\n" ++ "\t}\n" ++ "\tif idx < 0 || idx >= int64(len(xs)) {\n" ++ "\t\treturn d\n" ++ "\t}\n" ++ "\treturn xs[idx]\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alLen", Used) of
    true -> ("func alLen(v any) int64 {\n" ++ "\tswitch x := v.(type) {\n" ++ "\tcase string:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase []any:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase []float64:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase []int64:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase []float32:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase []int32:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase []uint8:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tcase map[any]any:\n" ++ "\t\treturn int64(len(x))\n" ++ "\tdefault:\n" ++ "\t\treturn 0\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alSub", Used) of
    true -> ("func alSub(s any, i, j int64) any {\n" ++ "\tswitch x := s.(type) {\n" ++ "\tcase string:\n" ++ "\t\treturn x[i:j]\n" ++ "\tcase []any:\n" ++ "\t\treturn x[i:j]\n" ++ "\tdefault:\n" ++ "\t\treturn nil\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alInt", Used) of
    true -> ("func alInt(x any) int64 {\n" ++ "\tswitch v := x.(type) {\n" ++ "\tcase int64:\n" ++ "\t\treturn v\n" ++ "\tcase float64:\n" ++ "\t\treturn int64(v)\n" ++ "\tdefault:\n" ++ "\t\treturn 0\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alStr", Used) of
    true -> "func alStr(x any) string { if s, ok := x.(string); ok { return s }; return \"\" }\n";
    false -> ""
end ++ case maps:is_key("alCat", Used) of
    true -> "func alCat(parts ...any) string { out := \"\"; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }\n";
    false -> ""
end ++ case maps:is_key("alCons", Used) of
    true -> "func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }\n";
    false -> ""
end ++ case maps:is_key("alHead", Used) of
    true -> "func alHead(x any) any { return x.(AlPair).Head }\n";
    false -> ""
end ++ case maps:is_key("alListHeadOr", Used) of
    true -> ("func alListHeadOr(xs any, d any) any {\n" ++ "\tif xs == nil {\n" ++ "\t\treturn d\n" ++ "\t}\n" ++ "\tswitch v := xs.(type) {\n" ++ "\tcase AlPair:\n" ++ "\t\treturn v.Head\n" ++ "\tcase []any:\n" ++ "\t\tif len(v) == 0 {\n" ++ "\t\t\treturn d\n" ++ "\t\t}\n" ++ "\t\treturn v[0]\n" ++ "\tdefault:\n" ++ "\t\tpanic(\"list-head-or: expected list\")\n" ++ "\t}\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alTail", Used) of
    true -> "func alTail(x any) any { return x.(AlPair).Tail }\n";
    false -> ""
end ++ case maps:is_key("alIsPair", Used) of
    true -> "func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }\n";
    false -> ""
end ++ case maps:is_key("alIsVec", Used) of
    true -> "func alIsVec(x any) bool { _, ok := x.([]any); return ok }\n";
    false -> ""
end ++ case maps:is_key("alList", Used) of
    true -> "func alList(xs ...any) []any { return xs }\n";
    false -> ""
end ++ case maps:is_key("alGet", Used) of
    true -> "func alGet(m map[any]any, k any) any { return m[k] }\n";
    false -> ""
end ++ case maps:is_key("alMapGetOr", Used) of
    true -> ("func alMapGetOr(m any, k any, d any) any {\n" ++ "\tmp, ok := m.(map[any]any)\n" ++ "\tif !ok {\n" ++ "\t\tpanic(\"map-get-or: expected map\")\n" ++ "\t}\n" ++ "\tif v, found := mp[k]; found {\n" ++ "\t\treturn v\n" ++ "\t}\n" ++ "\treturn d\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alPut", Used) of
    true -> ("func alPut(m any, k, v any) any {\n" ++ "\tif mp, ok := m.(map[any]any); ok {\n" ++ "\t\tout := make(map[any]any, len(mp)+1)\n" ++ "\t\tfor mk, mv := range mp { out[mk] = mv }\n" ++ "\t\tout[k] = v\n" ++ "\t\treturn out\n" ++ "\t}\n" ++ "\treturn m\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alHas", Used) of
    true -> "func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }\n";
    false -> ""
end ++ case maps:is_key("alDel", Used) of
    true -> ("func alDel(m map[any]any, k any) map[any]any {\n" ++ "\tout := make(map[any]any, len(m))\n" ++ "\tfor mk, mv := range m { if mk != k { out[mk] = mv } }\n" ++ "\treturn out\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alApply", Used) of
    true -> "func alApply(fn any, args any) any { _ = args; return fn }\n";
    false -> ""
end ++ case maps:is_key("alAssert", Used) of
    true -> "func alAssert(ok bool, kind string) { if !ok { panic(kind + \" contract failed\") } }\n";
    false -> ""
end ++ case maps:is_key("alBigInt", Used) of
    true -> "func alBigInt(s string) any { return s } // arbitrary-precision Alien integer\n";
    false -> ""
end ++ case maps:is_key("alNaN", Used) of
    true -> "func alNaN() float64 { var z float64; return z / z }\n";
    false -> ""
end ++ case maps:is_key("alInf", Used) of
    true -> "func alInf(sign float64) float64 { var z float64; return sign / z }\n";
    false -> ""
end ++ case maps:is_key("alCatchReturn", Used) of
    true -> ("func alCatchReturn(fn func() any) (res any) {\n" ++ "\tdefer func() {\n" ++ "\t\tif r := recover(); r != nil {\n" ++ "\t\t\tres = r\n" ++ "\t\t}\n" ++ "\t}()\n" ++ "\treturn fn()\n" ++ "}\n");
    false -> ""
end ++ case maps:is_key("alReturnVal", Used) of
    true -> "func alReturnVal(v any) any { panic(v) }\n";
    false -> ""
end ++ case maps:is_key("alFuture", Used) of
    true -> "func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }\n";
    false -> ""
end ++ case maps:is_key("alForce", Used) of
    true -> "func alForce(ch chan any) any { return <-ch }\n";
    false -> ""
end ++ case maps:is_key("alRecv", Used) of
    true -> "func alRecv() any { return nil }\n";
    false -> ""
end ++ case maps:is_key("alRecvTimeout", Used) of
    true -> "func alRecvTimeout(ms int64) any { _ = ms; return nil }\n";
    false -> ""
end ++ case maps:is_key("alQuasiquote", Used) of
    true -> "func alQuasiquote(x any) any { return x }\n";
    false -> ""
end ++ case maps:is_key("alUnquote", Used) of
    true -> "func alUnquote(x any) any { return x }\n";
    false -> ""
end ++ case maps:is_key("alUnquoteSplice", Used) of
    true -> "func alUnquoteSplice(x any) any { return x }\n";
    false -> ""
end ++ case maps:is_key("alValues", Used) of
    true -> "func alValues(xs ...any) []any { return xs }\n";
    false -> ""
end).

%% Scan rendered Go body text for referenced helpers and types, closing transitive dependencies before emitting the zero-import prelude.
xar_go_render_prelude(Body) ->
    Names = xar_helpers_used_loop(xar_go_helper_names(), Body, nil),
    U0 = xar_list_to_set(Names),
    U1 = case (maps:is_key("alAnd", U0) orelse maps:is_key("alOr", U0)) of
        true -> al_put(U0, "alTruthy", true);
        false -> U0
    end,
    U2 = case maps:is_key("alVecRef", U1) of
        true -> al_put(U1, "alAt", true);
        false -> U1
    end,
    U2b = case maps:is_key("alEqual", U2) of
        true -> al_put(U2, "alEq", true);
        false -> U2
    end,
    U3 = case al_truthy(xar_str_contains_p(Body, "AlSym")) of
        true -> al_put(U2b, "AlSym", true);
        false -> U2b
    end,
    U4 = case al_truthy(xar_str_contains_p(Body, "AlPid")) of
        true -> al_put(U3, "AlPid", true);
        false -> U3
    end,
    U5 = case (al_truthy(xar_str_contains_p(Body, "AlPair")) orelse
        maps:is_key("alListHeadOr", U4) orelse
        maps:is_key("alVecFromList", U4)) of
        true -> al_put(U4, "AlPair", true);
        false -> U4
    end,
    case (al_len(maps:keys(U5)) =:= 0) of
        true -> "";
        false -> ("// Alien semantics helpers used below\n" ++ xar_go_prelude_code(U5) ++ "\n")
    end.

%% Emit the Go view summary header comment, optional effect list, and `package <name>` declaration.
xar_go_render_banner(Stats, PkgName) ->
    Df = al_at(Stats, 0),
    St = al_at(Stats, 1),
    Ef = al_at(Stats, 2),
    Head = ("// [Alien pure view (go) | " ++ al_str(Df) ++ " fns, " ++ al_str(St) ++ " structs | " ++ al_str(Ef) ++ " effectful]\n"),
    Eff = xar_format_effects(Stats),
    EffLine = case (Eff =:= nil orelse Eff =:= []) of
        true -> "";
        false -> ("// effects: " ++ Eff ++ "\n")
    end,
    (Head ++ EffLine ++ "package " ++ PkgName ++ "\n\n").

%% Extract raw parameter type annotations (or nil for untyped params) from a Go function parameter list.
xar_go_extract_param_tys(Ps, Stbl, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> case al_pairp(al_cdr(Ps)) of
                true ->
                    {values, _Sym, HasTy, Ty, _Hp, _Pred} = xar_split_typed_param(al_car(al_cdr(Ps))),
                    lists:reverse(al_cons(case al_truthy(HasTy) of
    true -> xar_rest_elem_ty(Ty, nil, Stbl);
    false -> nil
end, Acc));
                false -> lists:reverse(Acc)
            end;
            false -> {values, _Sym_1, HasTy_1, Ty_1, _Hp_1, _Pred_1} = xar_split_typed_param(al_car(Ps)),
            xar_go_extract_param_tys(
                al_cdr(Ps),
                Stbl,
                al_cons(case al_truthy(HasTy_1) of
                    true -> Ty_1;
                    false -> nil
                end, Acc)
            )
        end
    end.

%% Record Go generic-ADT parent links and colliding multi-variant `<Name>Variant` renames for every
%% variant of a `(data ...)` declaration in `stbl`.
xar_go_prescan_data_variants(Vs, ModPfx, Tlow, Tname, IsMulti, IsGen, Menv, Kw, Stbl) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> Stbl;
        false ->
            V = al_car(Vs),
            Vraw = case (is_list(V) andalso V =/= []) of
                true -> al_str(al_car(V));
                false -> al_str(V)
            end,
            Vlow = string:lowercase(Vraw),
            Vkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                true -> Vlow;
                false -> (ModPfx ++ "/" ++ Vlow)
            end,
            Vname = xar_go_lookup_pascal(Vraw, Menv, Stbl, Kw),
            Same = ((Tlow =:= Vlow) orelse (Tname =:= Vname)),
            S1 = case (al_truthy(Same) andalso (not al_truthy(IsMulti))) of
                true -> al_put(Stbl, ("__go_single___adt_" ++ Vkey), true);
                false -> case (al_truthy(Same) andalso al_truthy(IsMulti)) of
                    true -> al_put(Stbl, ("__go_vrename___adt_" ++ Vkey), (Vname ++ "Variant"));
                    false -> Stbl
                end
            end,
            S2 = case al_truthy(IsGen) of
                true -> al_put(S1, ("__go_vgeneric___adt_" ++ Vkey), Tname);
                false -> S1
            end,
            xar_go_prescan_data_variants(al_cdr(Vs), ModPfx, Tlow, Tname, IsMulti, IsGen, Menv, Kw, S2)
    end.

%% Prescan Go single-variant and multi-variant same-name ADTs, generic ADT variant links, and function
%% parameter type lists into `stbl` so constructors and matches emit `go vet`-clean Go code.
xar_go_prescan_extras(Forms, ModPfx, Kw, Stbl) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Stbl;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_go_prescan_extras(Rem, ModPfx, Kw, Stbl);
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                        S1 = xar_go_prescan_extras(al_cdr(al_cdr(F)), Mpfx, Kw, Stbl),
                        xar_go_prescan_extras(Rem, ModPfx, Kw, S1);
                        false -> case ((Hn =:= "data") andalso
                            (Flen >= 3) andalso
                            (is_atom(al_car(al_cdr(F))) orelse
                                (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                            true -> {values, _Tsym, Traw, Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
                            Vs = al_cdr(al_cdr(F)),
                            Tlow = string:lowercase(Traw),
                            Menv = xar_env_with_mod(xar_go_env_empty(Stbl), ModPfx, #{}, #{}),
                            Tname = xar_go_lookup_pascal(Traw, Menv, Stbl, Kw),
                            IsMulti = ((is_list(Vs) andalso Vs =/= []) andalso al_pairp(al_cdr(Vs))),
                            IsGen = (not (Tps =:= nil orelse Tps =:= [])),
                            S1_1 = xar_go_prescan_data_variants(Vs, ModPfx, Tlow, Tname, IsMulti, IsGen, Menv, Kw, Stbl),
                            xar_go_prescan_extras(Rem, ModPfx, Kw, S1_1);
                            false -> case ((Flen >= 3) andalso
                                ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                                al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                                true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                                Params = al_car(al_cdr(al_cdr(F))),
                                Ptys = case (is_list(Params) andalso Params =/= []) of
                                    true -> xar_go_extract_param_tys(Params, Stbl, nil);
                                    false -> nil
                                end,
                                Flow = string:lowercase(Fraw),
                                Fkey = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                    true -> Flow;
                                    false -> (ModPfx ++ "/" ++ Flow)
                                end,
                                S1_2 = case (Ptys =:= nil orelse Ptys =:= []) of
                                    true -> Stbl;
                                    false -> al_put(Stbl, ("__go_fn_ptys_" ++ Fkey), Ptys)
                                end,
                                xar_go_prescan_extras(Rem, ModPfx, Kw, S1_2);
                                false -> xar_go_prescan_extras(Rem, ModPfx, Kw, Stbl)
                            end
                        end
                    end
            end
    end.

%% Full Go rendering pipeline combining prescan, injective mangling, sole-module package detection, selective prelude, and UTF-8 sanitization.
xar_render_go_program_full(Forms, Annotate, Cases, Docs) ->
    R = begin
        % with-arena
        Stats = xar_prescan_with_cases(Forms, Cases),
        Kw = xar_go_build_mangle(Forms, al_at(Stats, 7)),
        SoleMod = xar_go_detect_sole_mod(Forms),
        PkgName = xar_go_pkg_name(SoleMod, Kw),
        Stbl0 = xar_fix_pascal_collisions(al_put(al_at(Stats, 7), "__kw_go", Kw)),
        Stbl1 = case (SoleMod =:= nil orelse SoleMod =:= []) of
            true -> Stbl0;
            false -> al_put(Stbl0, "__go_sole_mod", SoleMod)
        end,
        Stbl = xar_go_prescan_extras(Forms, nil, Kw, Stbl1),
        Banner = xar_go_render_banner(Stats, PkgName),
        Env0 = xar_go_env_seed_top_defs(Forms, xar_go_env_empty(Stbl), Stbl),
        Body = xar_go_render_top_loop(Forms, Stbl, Annotate, Env0, Docs, "t:", 0, nil),
        Prelude = xar_go_render_prelude(Body),
        Out = xar_go_fix_utf8(
            case (al_len(Body) =:= 0) of
                true -> Banner;
                false -> (Banner ++ Prelude ++ Body)
            end
        ),
        al_vec([Out, al_at(Stats, 0), al_at(Stats, 1), al_at(Stats, 2), xar_count_lines(Out)])
    end,
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3), al_at(R, 4)}.

%% Render parsed Alien forms to Go without raw-source docblocks.
xar_render_go_program(Forms, Annotate, Cases) ->
    xar_render_go_program_full(Forms, Annotate, Cases, #{}).

%% Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks.
xar_render_go_program_src(Src, Forms, Annotate) ->
    xar_render_go_program_full(Forms, Annotate, xar_scan_decl_cases(Src), xar_scan_docblocks(Src)).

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

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

