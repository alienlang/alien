% [Alien pure view (erlang) | 183 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xar_erl_kw/0, xar_erl_bifs/0, xar_erl_helper_names/0, xar_erl_is_lower/1, xar_erl_is_upper/1, xar_erl_is_digit/1, xar_erl_low_cc/1, xar_erl_hex_esc/1, xar_erl_escape_quoted_loop/6, xar_erl_escape_str/1, xar_erl_escape_atom_q/1, xar_erl_bare_atom_chars_p/3, xar_erl_bare_atom_p/2, xar_fnv1a_loop/4, xar_hash_hex8/1, xar_utf8_safe_cut/2, xar_erl_atom_utf8_len/4, xar_erl_atom_utf8_cut/5, xar_erl_cap_atom/2, xar_erl_atom_lit/2, xar_erl_san_atom_loop/4, xar_erl_fix_atom_head/2, xar_erl_san_atom_base/2, xar_erl_mod_segs_loop/3, xar_erl_mod_atom/2, xar_erl_mangle_bases_and_map/4, xar_erl_mangle_assign2/8, xar_erl_mark_bifs/2, xar_erl_collect_all_udefs/2, xar_erl_build_mangle/2, xar_erl_atom_ident/2, xar_erl_var_loop/5, xar_erl_var_base/1, xar_erl_env_make/8, xar_erl_env_rmap/1, xar_erl_env_used/1, xar_erl_env_kw/1, xar_erl_env_curmod/1, xar_erl_env_aliases/1, xar_erl_env_unqual/1, xar_erl_env_funs/1, xar_erl_env_vars/1, xar_erl_env_with_used/2, xar_erl_env_with_mod/4, xar_erl_fresh_var_loop/3, xar_erl_alloc_var/2, xar_erl_fresh_tmp/2, xar_erl_find_char_loop/4, xar_erl_fix_float_str/1, xar_erl_f64_lit/1, xar_erl_num_lit/1, xar_erl_annotate_line/1, xar_erl_detect_single_mod_loop/2, xar_erl_single_mod/1, xar_erl_is_single_mod_p/2, xar_erl_flat_fn_name/4, xar_erl_count_params_loop/3, xar_fn_fixed_arity/3, xar_erl_bind_params_ex/8, xar_erl_render_type_list/5, xar_erl_resolve_type_atom/3, xar_erl_tvar_name/1, xar_erl_render_type/4, xar_erl_collect_funs_loop/8, xar_erl_add_seen_list/2, xar_erl_resolve_call_target/3, xar_erl_lookup_fun_entry/3, xar_erl_lookup_var_macro/3, xar_erl_pack_var_args/3, xar_erl_pack_rest_args/2, xar_erl_lookup_var_def/2, xar_erl_adt_tag/2, xar_erl_struct_rec_name/3, xar_erl_quote_list/3, xar_erl_render_quote/2, xar_erl_qq_list_has_splice_p/1, xar_erl_qq_plain_list/5, xar_erl_qq_splice_parts/5, xar_erl_render_qq_depth/4, xar_erl_render_qq/3, xar_erl_static_bool_p/2, xar_erl_all_static_bool_p/2, xar_erl_guard_args_safe_in_p/3, xar_erl_guard_safe_in_p/3, xar_erl_guard_safe_p/2, xar_erl_cond_list/4, xar_erl_cond/3, xar_erl_guard_expr_list/4, xar_erl_guard_expr/3, xar_erl_pat_expand_list/2, xar_erl_pat_expand_list_alts/4, xar_erl_expand_or_list/2, xar_erl_expand_or_pat/1, xar_erl_prepend_head/3, xar_erl_pat_list/6, xar_erl_pat_struct_fields/8, xar_erl_render_pat/5, xar_erl_expr_list/4, xar_erl_fold_bin/3, xar_erl_fold_cmp/3, xar_erl_infix_op/1, xar_erl_cmp_op/1, xar_erl_render_seq_items/5, xar_erl_render_body/5, xar_erl_let_prep/6, xar_erl_render_let/7, xar_erl_letstar_loop/5, xar_erl_render_letstar/6, xar_erl_bind_vars_loop/3, xar_erl_render_mvlet/7, xar_erl_fmt_branch/4, xar_erl_render_if/6, xar_erl_render_cond_loop/4, xar_erl_fmt_delim/5, xar_erl_render_andor/5, xar_erl_case_guard_list/4, xar_erl_render_case_clauses/6, xar_erl_render_case/5, xar_erl_pat_is_wild_p/4, xar_erl_render_match_alts/10, xar_erl_render_match_clauses/7, xar_erl_render_match_on_var/6, xar_erl_render_match/5, xar_erl_find_wild_clause/4, xar_erl_render_recv_alts/10, xar_erl_render_recv_clauses/7, xar_erl_render_recv_match/4, xar_erl_map_pairs/2, xar_erl_render_spawn/3, xar_erl_expr/5, xar_erl_call_expr/5, xar_erl_render_asserts/5, xar_erl_render_decreases/4, xar_erl_fmt_spec_params/2, xar_erl_has_any_type_p/1, xar_erl_render_defun/7, xar_erl_struct_field_pairs/3, xar_erl_pair_cdrs/2, xar_erl_struct_ctor_args/4, xar_erl_struct_field_helpers/8, xar_erl_render_struct/5, xar_erl_data_var_type/4, xar_erl_data_field_types/5, xar_erl_data_variants_types/5, xar_erl_tparams_vars/2, xar_erl_render_data/5, xar_erl_prim_type_p/1, xar_erl_builtin_type_set/0, xar_erl_tparams_dup_p/2, xar_erl_tvar_used_list_p/2, xar_erl_tvar_used_p/2, xar_erl_alias_tparams_vars/3, xar_erl_type_safe_list_p/5, xar_erl_type_safe_p/5, xar_erl_collect_type_aliases_loop/8, xar_erl_filter_safe_once/5, xar_erl_compute_safe_types/3, xar_erl_finalize_safe_types/4, xar_erl_render_type_alias/6, xar_erl_env_apply_import/3, xar_erl_render_forms_loop/12, xar_erl_helpers_used/1, xar_erl_render_helpers/1, xar_erl_trait_ptys/5, xar_erl_trait_callbacks/6, xar_erl_render_trait/5, xar_erl_vec_elem_guard/3, xar_erl_impl_resolve_tkey/3, xar_erl_adt_tag_checks/4, xar_erl_struct_key_atom/3, xar_erl_type_guard/4, xar_erl_split_guarded/6, xar_erl_order_impls/4, xar_erl_param_vars/2, xar_erl_dispatch_clauses/9, xar_erl_trait_dispatchers/6, xar_erl_render_impl_defs/5, xar_erl_render_impl/5, xar_render_erl_program_docs/4, xar_render_erl_program/3]).

%% Erlang reserved keywords (OTP 27+, including maybe/else)
% -spec xar_erl_kw() -> map().
xar_erl_kw() ->
    xar_list_to_set(
        [
            "after",
            "and",
            "andalso",
            "band",
            "begin",
            "bnot",
            "bor",
            "bsl",
            "bsr",
            "bxor",
            "case",
            "catch",
            "cond",
            "div",
            "end",
            "fun",
            "if",
            "let",
            "not",
            "of",
            "or",
            "orelse",
            "receive",
            "rem",
            "try",
            "when",
            "xor",
            "maybe",
            "else"
        ]
    ).

%% Auto-imported Erlang BIFs that user-defined top-level functions must not shadow
xar_erl_bifs() ->
    xar_list_to_set(
        [
            "abs",
            "apply",
            "atom_to_binary",
            "atom_to_list",
            "binary_part",
            "binary_to_atom",
            "binary_to_existing_atom",
            "binary_to_float",
            "binary_to_integer",
            "binary_to_list",
            "binary_to_term",
            "bit_size",
            "bitstring_to_list",
            "byte_size",
            "ceil",
            "date",
            "demonitor",
            "element",
            "erase",
            "error",
            "exit",
            "float",
            "float_to_binary",
            "float_to_list",
            "floor",
            "garbage_collect",
            "get",
            "get_keys",
            "group_leader",
            "halt",
            "hd",
            "integer_to_binary",
            "integer_to_list",
            "iolist_size",
            "iolist_to_binary",
            "is_alive",
            "is_atom",
            "is_binary",
            "is_bitstring",
            "is_boolean",
            "is_float",
            "is_function",
            "is_integer",
            "is_list",
            "is_map",
            "is_map_key",
            "is_number",
            "is_pid",
            "is_port",
            "is_process_alive",
            "is_record",
            "is_reference",
            "is_tuple",
            "length",
            "link",
            "list_to_atom",
            "list_to_binary",
            "list_to_bitstring",
            "list_to_existing_atom",
            "list_to_float",
            "list_to_integer",
            "list_to_pid",
            "list_to_port",
            "list_to_ref",
            "list_to_tuple",
            "make_ref",
            "map_get",
            "map_size",
            "max",
            "min",
            "monitor",
            "monitor_node",
            "node",
            "nodes",
            "now",
            "open_port",
            "pid_to_list",
            "port_close",
            "port_command",
            "port_connect",
            "port_control",
            "pre_loaded",
            "process_flag",
            "process_info",
            "processes",
            "purge_module",
            "put",
            "register",
            "registered",
            "round",
            "self",
            "setelement",
            "size",
            "spawn",
            "spawn_link",
            "spawn_monitor",
            "spawn_opt",
            "split_binary",
            "statistics",
            "term_to_binary",
            "throw",
            "time",
            "tl",
            "trunc",
            "tuple_size",
            "tuple_to_list",
            "unlink",
            "unregister",
            "whereis"
        ]
    ).

%% Reserved helper names emitted by this renderer
xar_erl_helper_names() ->
    [
        "al_truthy",
        "al_assert",
        "al_div",
        "al_mod",
        "al_wrap",
        "al_equal",
        "al_eq",
        "al_vec",
        "al_at",
        "al_map_get_or",
        "al_vec_get_or",
        "al_list_head_or",
        "al_try_parse_lisp",
        "al_put",
        "al_len",
        "al_sub",
        "al_nth",
        "al_cons",
        "al_car",
        "al_cdr",
        "al_str",
        "al_int",
        "al_f64",
        "al_sym",
        "al_vec_sum",
        "al_apply",
        "al_future",
        "al_force",
        "al_try",
        "al_while",
        "al_pairp",
        "al_null",
        "al_vecp",
        "al_futurep",
        "al_toplevel"
    ].

%% Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification.
xar_erl_is_lower(Cc) ->
    ((Cc >= 97) andalso (Cc =< 122)).

%% Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification.
xar_erl_is_upper(Cc) ->
    ((Cc >= 65) andalso (Cc =< 90)).

%% Check whether an ASCII byte is an ASCII digit `0`..`9`.
xar_erl_is_digit(Cc) ->
    ((Cc >= 48) andalso (Cc =< 57)).

%% Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization.
xar_erl_low_cc(Cc) ->
    case al_truthy(xar_erl_is_upper(Cc)) of
        true -> bytes_byte(al_wrap((Cc + 32)));
        false -> bytes_byte(Cc)
    end.

%% Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes.
xar_erl_hex_esc(Cc) ->
    ("\\x{" ++ xar_hex_nibble(((Cc bsr 4) band 15)) ++ xar_hex_nibble((Cc band 15)) ++ "}").

%% Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes)
xar_erl_escape_quoted_loop(S, I, N, Qcc, Seg, Acc) ->
    case (I >= N) of
        true ->
            Acc2 = case (I > Seg) of
                true -> al_cons(al_sub(S, Seg, I), Acc);
                false -> Acc
            end,
            Qstr = bytes_byte(Qcc),
            bytes_concat(al_cons(Qstr, lists:reverse(al_cons(Qstr, Acc2))));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= Qcc) orelse (Cc =:= 92) orelse (Cc < 32) orelse (Cc =:= 127)) of
                true -> Acc2_1 = case (I > Seg) of
                    true -> al_cons(al_sub(S, Seg, I), Acc);
                    false -> Acc
                end,
                Rep = case (Cc =:= 10) of
                    true -> "\\n";
                    false -> case (Cc =:= 13) of
                        true -> "\\r";
                        false -> case (Cc =:= 9) of
                            true -> "\\t";
                            false -> case (Cc =:= 92) of
                                true -> "\\\\";
                                false -> case (Cc =:= 34) of
                                    true -> "\\\"";
                                    false -> case (Cc =:= 39) of
                                        true -> "\\'";
                                        false -> xar_erl_hex_esc(Cc)
                                    end
                                end
                            end
                        end
                    end
                end,
                xar_erl_escape_quoted_loop(S, al_wrap((I + 1)), N, Qcc, al_wrap((I + 1)), al_cons(Rep, Acc2_1));
                false -> case (Cc >= 128) of
                    true -> K = xar_utf8_seq_len(S, I, N),
                    case (K > 0) of
                        true -> xar_erl_escape_quoted_loop(S, al_wrap((I + K)), N, Qcc, Seg, Acc);
                        false ->
                            Acc2_2 = case (I > Seg) of
                                true -> al_cons(al_sub(S, Seg, I), Acc);
                                false -> Acc
                            end,
                            xar_erl_escape_quoted_loop(
                                S,
                                al_wrap((I + 1)),
                                N,
                                Qcc,
                                al_wrap((I + 1)),
                                al_cons(xar_erl_hex_esc(Cc), Acc2_2)
                            )
                    end;
                    false -> xar_erl_escape_quoted_loop(S, al_wrap((I + 1)), N, Qcc, Seg, Acc)
                end
            end
    end.

%% Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping.
xar_erl_escape_str(S) ->
    xar_erl_escape_quoted_loop(S, 0, al_len(S), 34, 0, nil).

%% Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping.
xar_erl_escape_atom_q(S) ->
    xar_erl_escape_quoted_loop(S, 0, al_len(S), 39, 0, nil).

%% Check if raw string is a valid bare unquoted Erlang atom
xar_erl_bare_atom_chars_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Cc = al_at(S, I),
            case (al_truthy(xar_erl_is_lower(Cc)) orelse al_truthy(xar_erl_is_digit(Cc)) orelse (Cc =:= 95)) of
                true -> xar_erl_bare_atom_chars_p(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords.
xar_erl_bare_atom_p(S, Kw) ->
    N = al_len(S),
    case (N > 0) of
        true ->
            case al_truthy(xar_erl_is_lower(al_at(S, 0))) of
                true ->
                    case al_truthy(xar_erl_bare_atom_chars_p(S, 1, N)) of
                        true ->
                            (not maps:is_key(S, Kw));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Compute a deterministic 32-bit FNV-1a hash of byte string `s` using 61-bit fixnum arithmetic.
xar_fnv1a_loop(S, I, N, H) ->
    case (I >= N) of
        true -> H;
        false -> xar_fnv1a_loop(S, al_wrap((I + 1)), N, (al_wrap(((H bxor al_at(S, I)) * 16777619)) band 4294967295))
    end.

%% Format a 32-bit FNV-1a hash as 8 lowercase hexadecimal digits for deterministic long-atom suffixes.
xar_hash_hex8(S) ->
    H = xar_fnv1a_loop(S, 0, al_len(S), 2166136261),
    (xar_hex_nibble(((H bsr 28) band 15)) ++ xar_hex_nibble(((H bsr 24) band 15)) ++ xar_hex_nibble(((H bsr 20) band 15)) ++ xar_hex_nibble(((H bsr 16) band 15)) ++ xar_hex_nibble(((H bsr 12) band 15)) ++ xar_hex_nibble(((H bsr 8) band 15)) ++ xar_hex_nibble(((H bsr 4) band 15)) ++ xar_hex_nibble((H band 15))).

%% Step back from `lim` past UTF-8 continuation bytes so slicing `s` at the returned offset never splits
%% a valid multi-byte UTF-8 sequence.
xar_utf8_safe_cut(S, Lim) ->
    case (Lim =< 0) of
        true -> 0;
        false ->
            B = al_at(S, Lim),
            case ((B >= 128) andalso (B =< 191)) of
                true -> xar_utf8_safe_cut(S, al_wrap((Lim - 1)));
                false -> Lim
            end
    end.

%% Measure the BEAM UTF-8 byte length of an escaped Erlang atom (valid UTF-8 sequences keep their
%% byte length; ill-formed bytes `>= 128` escape to `\x{XX}` which occupies 2 UTF-8 bytes in BEAM).
xar_erl_atom_utf8_len(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Cc = al_at(S, I),
            case (Cc < 128) of
                true -> xar_erl_atom_utf8_len(S, al_wrap((I + 1)), N, al_wrap((Acc + 1)));
                false ->
                    K = xar_utf8_seq_len(S, I, N),
                    case (K > 0) of
                        true -> xar_erl_atom_utf8_len(S, al_wrap((I + K)), N, al_wrap((Acc + K)));
                        false -> xar_erl_atom_utf8_len(S, al_wrap((I + 1)), N, al_wrap((Acc + 2)))
                    end
            end
    end.

%% Find the largest raw byte prefix offset of `s` whose BEAM UTF-8 atom length does not exceed `lim`,
%% never splitting a valid multi-byte UTF-8 sequence.
xar_erl_atom_utf8_cut(S, I, N, Lim, Acc) ->
    case (I >= N) of
        true -> I;
        false ->
            Cc = al_at(S, I),
            case (Cc < 128) of
                true ->
                    case (al_wrap((Acc + 1)) > Lim) of
                        true -> I;
                        false -> xar_erl_atom_utf8_cut(S, al_wrap((I + 1)), N, Lim, al_wrap((Acc + 1)))
                    end;
                false ->
                    K = xar_utf8_seq_len(S, I, N),
                    case (K > 0) of
                        true -> case (al_wrap((Acc + K)) > Lim) of
                            true -> I;
                            false -> xar_erl_atom_utf8_cut(S, al_wrap((I + K)), N, Lim, al_wrap((Acc + K)))
                        end;
                        false -> case (al_wrap((Acc + 2)) > Lim) of
                            true -> I;
                            false -> xar_erl_atom_utf8_cut(S, al_wrap((I + 1)), N, Lim, al_wrap((Acc + 2)))
                        end
                    end
            end
    end.

%% Cap an Erlang atom or identifier string to `max-len` BEAM UTF-8 bytes (below BEAM's 255-byte hard
%% limit) by keeping a sequence-safe prefix plus a deterministic `_h<8hex>` suffix.
xar_erl_cap_atom(S, MaxLen) ->
    N = al_len(S),
    case (xar_erl_atom_utf8_len(S, 0, N, 0) =< MaxLen) of
        true -> S;
        false ->
            Cut = xar_erl_atom_utf8_cut(S, 0, N, al_wrap((MaxLen - 10)), 0),
            (al_sub(S, 0, Cut) ++ "_h" ++ xar_hash_hex8(S))
    end.

%% Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise,
%% capping BEAM UTF-8 atom length safely below BEAM's 255-byte limit.
xar_erl_atom_lit(Raw, Kw) ->
    R = xar_erl_cap_atom(Raw, 240),
    case al_truthy(xar_erl_bare_atom_p(R, Kw)) of
        true -> R;
        false -> xar_erl_escape_atom_q(R)
    end.

%% Sanitize raw Alien identifier to lowercase unquoted Erlang atom base
xar_erl_san_atom_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                true -> xar_erl_san_atom_loop(S, al_wrap((I + 2)), N, al_cons("_to_", Acc));
                false -> case (Cc =:= 45) of
                    true -> xar_erl_san_atom_loop(S, al_wrap((I + 1)), N, al_cons("_", Acc));
                    false -> case (al_truthy(xar_erl_is_lower(Cc)) orelse al_truthy(xar_erl_is_digit(Cc)) orelse (Cc =:= 95)) of
                        true -> xar_erl_san_atom_loop(S, al_wrap((I + 1)), N, al_cons(bytes_byte(Cc), Acc));
                        false -> case al_truthy(xar_erl_is_upper(Cc)) of
                            true -> xar_erl_san_atom_loop(S, al_wrap((I + 1)), N, al_cons(xar_erl_low_cc(Cc), Acc));
                            false -> Tok = xar_san_special(Cc, nil, (not (Acc =:= nil orelse Acc =:= []))),
                            xar_erl_san_atom_loop(S, al_wrap((I + 1)), N, al_cons(Tok, Acc))
                        end
                    end
                end
            end
    end.

%% Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`), stays safely below
%% BEAM's 255-char atom cap, and avoids Erlang keywords by appending `_`.
xar_erl_fix_atom_head(S, Kw) ->
    S1 = case (al_len(S) =:= 0) of
        true -> "a_sym";
        false -> S
    end,
    C0 = al_at(S1, 0),
    S2 = case al_truthy(xar_erl_is_lower(C0)) of
        true -> S1;
        false -> ("a_" ++ S1)
    end,
    S3 = xar_erl_cap_atom(S2, 220),
    case maps:is_key(S3, Kw) of
        true -> (S3 ++ "_");
        false -> S3
    end.

%% Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`.
xar_erl_san_atom_base(Raw, Kw) ->
    case (Raw =:= "_") of
        true -> "a_wild";
        false -> xar_erl_fix_atom_head(xar_erl_san_atom_loop(Raw, 0, al_len(Raw), nil), Kw)
    end.

%% Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom.
xar_erl_mod_segs_loop(Segs, Kw, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> xar_erl_fix_atom_head(string_join(lists:reverse(Acc), "_"), Kw);
        false -> xar_erl_mod_segs_loop(al_cdr(Segs), Kw, al_cons(xar_erl_san_atom_base(al_car(Segs), Kw), Acc))
    end.

%% Convert a dotted Alien module name into a valid unquoted Erlang module atom.
xar_erl_mod_atom(Mraw, Kw) ->
    Segs = xar_split_dot_loop(Mraw, 0, al_len(Mraw), 0, nil),
    xar_erl_mod_segs_loop(Segs, Kw, nil).

%% Precompute base Erlang atom identifiers and a raw-to-base map in one pass so collision assignment avoids re-sanitizing symbols.
xar_erl_mangle_bases_and_map(Names, Kw, Bases, Bmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Bases, Bmap};
        false ->
            Raw = al_car(Names),
            B = xar_erl_san_atom_base(Raw, Kw),
            xar_erl_mangle_bases_and_map(al_cdr(Names), Kw, al_put(Bases, B, true), al_put(Bmap, Raw, B))
    end.

%% Assign unique Erlang atom identifiers across all symbols while populating the `scache` memo table.
xar_erl_mangle_assign2(Names, Kw, Bases, Bmap, Taken, Ov, Scache, Udefs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Taken, Ov, Scache};
        false ->
            Raw = al_car(Names),
            B = maps:get(Raw, Bmap, nil),
            Hit = maps:get(B, Taken, nil),
            BifOk = ((Hit =:= bif) andalso al_null(maps:get(Raw, Udefs, nil))),
            case ((Raw =:= "_") orelse (Hit =:= nil orelse Hit =:= []) orelse al_truthy(BifOk)) of
                true ->
                    xar_erl_mangle_assign2(
                        al_cdr(Names),
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, B, Raw),
                        Ov,
                        al_put(Scache, Raw, B),
                        Udefs
                    );
                false ->
                    Cand = xar_mangle_fresh(B, 2, Taken, Bases),
                    xar_erl_mangle_assign2(
                        al_cdr(Names),
                        Kw,
                        Bases,
                        Bmap,
                        al_put(Taken, Cand, Raw),
                        al_put(Ov, ("mg: " ++ Raw), Cand),
                        al_put(Scache, Raw, Cand),
                        Udefs
                    )
            end
    end.

%% Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed.
xar_erl_mark_bifs(Ks, Taken) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Taken;
        false -> xar_erl_mark_bifs(al_cdr(Ks), al_put(Taken, al_car(Ks), bif))
    end.

%% Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers.
xar_erl_collect_all_udefs(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            F = al_car(Stk),
            Rest = al_cdr(Stk),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_erl_collect_all_udefs(Rest, Acc);
                false -> case (((al_car(F) =:= def) orelse
                        (al_car(F) =:= defun) orelse
                        (al_car(F) =:= 'def-') orelse
                        (al_car(F) =:= 'defun-local')) andalso
                    al_pairp(al_cdr(F)) andalso
                    al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) of
                    true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                    xar_erl_collect_all_udefs(Rest, al_put(Acc, Fraw, true));
                    false -> case (((al_car(F) =:= defmacro) orelse (al_car(F) =:= defvar)) andalso
                        al_pairp(al_cdr(F)) andalso
                        is_atom(al_car(al_cdr(F)))) of
                        true -> xar_erl_collect_all_udefs(Rest, al_put(Acc, al_str(al_car(al_cdr(F))), true));
                        false -> case ((al_car(F) =:= module) andalso al_pairp(al_cdr(F))) of
                            true -> xar_erl_collect_all_udefs(xar_append_fast(al_cdr(al_cdr(F)), Rest), Acc);
                            false -> xar_erl_collect_all_udefs(Rest, Acc)
                        end
                    end
                end
            end
    end.

%% Build the per-program Erlang keyword, `scache`, and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions.
xar_erl_build_mangle(Forms, Stbl) ->
    Kw00 = al_put(xar_erl_kw(), "qm-on", true),
    Kw0 = xar_top_slash_marks(Stbl, xar_merge_map(Kw00, xar_qual_mods_loop(Forms, #{}))),
    Names = xar_collect_syms(Forms, nil, #{}, nil),
    Udefs = xar_erl_collect_all_udefs(Forms, #{}),
    Bifs = xar_erl_bifs(),
    Taken0 = xar_erl_mark_bifs(maps:keys(Bifs), xar_list_to_set(xar_erl_helper_names())),
    {values, Bases, Bmap} = xar_erl_mangle_bases_and_map(Names, Kw0, #{}, #{}),
    {values, Taken, Ov, Scache} = xar_erl_mangle_assign2(Names, Kw0, Bases, Bmap, Taken0, #{}, #{}, Udefs),
    al_put(xar_mangle_marks(maps:keys(Taken), xar_merge_map(Kw0, Ov)), scache, Scache).

%% Look up the injective mangled Erlang atom via `scache` fast path, `mg:` override, or base atom sanitization.
xar_erl_atom_ident(Raw, Kw) ->
    Sc = maps:get(scache, Kw, nil),
    Shit = case (Sc =:= nil orelse Sc =:= []) of
        true -> nil;
        false -> maps:get(Raw, Sc, nil)
    end,
    case (not (Shit =:= nil orelse Shit =:= [])) of
        true -> Shit;
        false ->
            Hit = maps:get(("mg: " ++ Raw), Kw, nil),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> xar_erl_san_atom_base(Raw, Kw)
            end
    end.

%% Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*)
xar_erl_var_loop(S, I, N, CapNext, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 45) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 62)) of
                true -> xar_erl_var_loop(S, al_wrap((I + 2)), N, true, al_cons("To", Acc));
                false -> case ((Cc =:= 45) orelse (Cc =:= 95)) of
                    true -> xar_erl_var_loop(S, al_wrap((I + 1)), N, true, Acc);
                    false -> case (al_truthy(xar_erl_is_lower(Cc)) orelse
                        al_truthy(xar_erl_is_upper(Cc)) orelse
                        al_truthy(xar_erl_is_digit(Cc))) of
                        true -> Ch = case (al_truthy(CapNext) andalso al_truthy(xar_erl_is_lower(Cc))) of
                            true -> xar_cap_cc(Cc);
                            false -> bytes_byte(Cc)
                        end,
                        xar_erl_var_loop(S, al_wrap((I + 1)), N, nil, al_cons(Ch, Acc));
                        false -> Tok = xar_san_special(Cc, true, (not (Acc =:= nil orelse Acc =:= []))),
                        xar_erl_var_loop(S, al_wrap((I + 1)), N, true, al_cons(Tok, Acc))
                    end
                end
            end
    end.

%% Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`,
%% capping length safely below BEAM's 255-char limit.
xar_erl_var_base(Raw) ->
    Res = case (Raw =:= "_") of
        true -> "_";
        false -> case (al_len(Raw) =:= 0) of
            true -> "V";
            false -> case (al_at(Raw, 0) =:= 95) of
                true -> Rest = xar_erl_var_loop(Raw, 1, al_len(Raw), true, nil),
                case (al_len(Rest) =:= 0) of
                    true -> "_V";
                    false -> ("_" ++ Rest)
                end;
                false -> B = xar_erl_var_loop(Raw, 0, al_len(Raw), true, nil),
                case (al_len(B) =:= 0) of
                    true -> "V";
                    false -> case al_truthy(xar_erl_is_upper(al_at(B, 0))) of
                        true -> B;
                        false -> case al_truthy(xar_erl_is_lower(al_at(B, 0))) of
                            true -> (xar_cap_cc(al_at(B, 0)) ++ al_sub(B, 1, al_len(B)));
                            false -> ("V" ++ B)
                        end
                    end
                end
            end
        end
    end,
    case (al_len(Res) > 220) of
        true -> xar_erl_cap_atom(Res, 220);
        false -> Res
    end.

%% Erlang env: (vec rmap used kw curmod aliases unqual funs vars)
xar_erl_env_make(Rmap, Used, Kw, Curmod, Aliases, Unqual, Funs, Vars) ->
    al_vec([Rmap, Used, Kw, Curmod, Aliases, Unqual, Funs, Vars]).

%% Read the local variable rename map slot from an Erlang renderer environment vector.
xar_erl_env_rmap(E) ->
    al_at(E, 0).

%% Read the set of already-allocated Erlang variable names from an Erlang environment vector.
xar_erl_env_used(E) ->
    al_at(E, 1).

%% Read the keyword and injective mangling map slot from an Erlang environment vector.
xar_erl_env_kw(E) ->
    al_at(E, 2).

%% Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector.
xar_erl_env_curmod(E) ->
    al_at(E, 3).

%% Read the imported module alias map slot from an Erlang environment vector.
xar_erl_env_aliases(E) ->
    al_at(E, 4).

%% Read the unqualified-import lookup map slot from an Erlang environment vector.
xar_erl_env_unqual(E) ->
    al_at(E, 5).

%% Read the prescanned function name/arity table slot from an Erlang environment vector.
xar_erl_env_funs(E) ->
    al_at(E, 6).

%% Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector.
xar_erl_env_vars(E) ->
    al_at(E, 7).

%% Return a copy of an Erlang environment with an updated set of allocated variable names, reusing `e` when unchanged.
xar_erl_env_with_used(E, Used) ->
    case (xar_erl_env_used(E) =:= Used) of
        true -> E;
        false ->
            xar_erl_env_make(
                xar_erl_env_rmap(E),
                Used,
                xar_erl_env_kw(E),
                xar_erl_env_curmod(E),
                xar_erl_env_aliases(E),
                xar_erl_env_unqual(E),
                xar_erl_env_funs(E),
                xar_erl_env_vars(E)
            )
    end.

%% Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports.
xar_erl_env_with_mod(E, Curmod, Aliases, Unqual) ->
    xar_erl_env_make(
        xar_erl_env_rmap(E),
        xar_erl_env_used(E),
        xar_erl_env_kw(E),
        Curmod,
        Aliases,
        Unqual,
        xar_erl_env_funs(E),
        xar_erl_env_vars(E)
    ).

%% Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics.
xar_erl_fresh_var_loop(Base, K, Used) ->
    Cand = (Base ++ "_" ++ al_str(K)),
    case maps:is_key(Cand, Used) of
        true -> xar_erl_fresh_var_loop(Base, al_wrap((K + 1)), Used);
        false -> Cand
    end.

%% Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope.
xar_erl_alloc_var(RawSym, Env) ->
    Raw = case is_atom(RawSym) of
        true -> al_str(RawSym);
        false -> "_v"
    end,
    case (Raw =:= "_") of
        true -> {values, "_", Env};
        false ->
            Base = xar_erl_var_base(Raw),
            Used = xar_erl_env_used(Env),
            Chosen = case maps:is_key(Base, Used) of
                true -> xar_erl_fresh_var_loop(Base, 1, Used);
                false -> Base
            end,
            Nrmap = al_put(xar_erl_env_rmap(Env), Raw, Chosen),
            Nused = al_put(Used, Chosen, true),
            {values, Chosen, xar_erl_env_make(
    Nrmap,
    Nused,
    xar_erl_env_kw(Env),
    xar_erl_env_curmod(Env),
    xar_erl_env_aliases(Env),
    xar_erl_env_unqual(Env),
    xar_erl_env_funs(Env),
    xar_erl_env_vars(Env)
)}
    end.

%% Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used.
xar_erl_fresh_tmp(Pfx, Env) ->
    Used = xar_erl_env_used(Env),
    Chosen = xar_erl_fresh_var_loop(Pfx, 1, Used),
    {values, Chosen, xar_erl_env_with_used(Env, al_put(Used, Chosen, true))}.

%% Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals)
xar_erl_find_char_loop(S, I, N, Cc) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(S, I) =:= Cc) of
            true -> I;
            false -> xar_erl_find_char_loop(S, al_wrap((I + 1)), N, Cc)
        end
    end.

%% Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`.
xar_erl_fix_float_str(S) ->
    N = al_len(S),
    Dot = xar_erl_find_char_loop(S, 0, N, 46),
    El = xar_erl_find_char_loop(S, 0, N, 101),
    Eu = xar_erl_find_char_loop(S, 0, N, 69),
    Epos = case (El >= 0) of
        true -> El;
        false -> Eu
    end,
    case ((Dot < 0) andalso (Epos >= 0)) of
        true -> (al_sub(S, 0, Epos) ++ ".0" ++ al_sub(S, Epos, N));
        false -> case (Dot < 0) of
            true -> (S ++ ".0");
            false -> case (Dot =:= 0) of
                true -> ("0" ++ S);
                false -> case ((Dot =:= 1) andalso (al_at(S, 0) =:= 45)) of
                    true -> ("-0" ++ al_sub(S, 1, N));
                    false -> case (al_wrap((Dot + 1)) =:= N) of
                        true -> (S ++ "0");
                        false -> case ((Epos >= 0) andalso (al_wrap((Dot + 1)) =:= Epos)) of
                            true -> (al_sub(S, 0, al_wrap((Dot + 1))) ++ "0" ++ al_sub(S, Epos, N));
                            false -> S
                        end
                    end
                end
            end
        end
    end.

%% Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats.
xar_erl_f64_lit(X) ->
    T0 = al_str(X),
    case (not (X == X)) of
        true -> "al_nan";
        false -> case (T0 =:= "inf") of
            true -> "al_inf";
            false -> case (T0 =:= "-inf") of
                true -> "al_neg_inf";
                false -> xar_erl_fix_float_str(T0)
            end
        end
    end.

%% Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing.
xar_erl_num_lit(X) ->
    case is_float(X) of
        true -> xar_erl_f64_lit(X);
        false -> al_str(X)
    end.

%% Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode.
xar_erl_annotate_line(Form) ->
    Raw = format_sexp(Form),
    Cmp = xar_compact_str_loop(Raw, 0, al_len(Raw), 0, nil, nil),
    ("% Alien: " ++ Cmp ++ "\n").

%% Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms.
xar_erl_detect_single_mod_loop(Forms, Found) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Found;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (al_car(F) =:= module) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F))) andalso
                (Found =:= nil orelse Found =:= [])) of
                true -> xar_erl_detect_single_mod_loop(al_cdr(Forms), string:lowercase(al_str(al_car(al_cdr(F)))));
                false -> nil
            end
    end.

%% Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms.
xar_erl_single_mod(Forms) ->
    xar_erl_detect_single_mod_loop(Forms, nil).

%% Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes.
xar_erl_is_single_mod_p(Mlow, Stbl) ->
    ((not (Mlow =:= nil orelse Mlow =:= [])) andalso
        (not (Stbl =:= nil orelse Stbl =:= [])) andalso
        (maps:get("__erl_single_mod", Stbl, nil) =:= Mlow)).

%% Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module.
xar_erl_flat_fn_name(Raw, Curmod, Kw, Stbl) ->
    Base = xar_erl_atom_ident(Raw, Kw),
    case ((Curmod =:= nil orelse Curmod =:= []) orelse al_truthy(xar_erl_is_single_mod_p(Curmod, Stbl))) of
        true -> Base;
        false -> xar_erl_fix_atom_head((xar_erl_mod_atom(Curmod, Kw) ++ "__" ++ Base), Kw)
    end.

%% Compute a function's Erlang arity from its parameter list, skipping the `&rest` marker itself so a
%% variadic tail counts as the single list argument callers pack it into.
xar_erl_count_params_loop(Ps, IsMacro, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
                true -> xar_erl_count_params_loop(al_cdr(Ps), IsMacro, Acc);
                false -> xar_erl_count_params_loop(al_cdr(Ps), IsMacro, al_wrap((Acc + 1)))
            end;
            false -> case is_atom(Ps) of
                true -> al_wrap((Acc + 1));
                false -> Acc
            end
        end
    end.

%% Return the number of fixed leading parameters of a variadic function or `defmacro`, or -1 when the
%% parameter list is fixed-arity. A dotted tail `(a . xs)` counts as variadic only for `defmacro`, so
%% ordinary dotted-tail functions keep the same shape Python, JS, TS, Rust, and Go give them.
xar_fn_fixed_arity(Ps, AllowDot, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> -1;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
                true ->
                    case al_pairp(al_cdr(Ps)) of
                        true -> Acc;
                        false -> -1
                    end;
                false -> xar_fn_fixed_arity(al_cdr(Ps), AllowDot, al_wrap((Acc + 1)))
            end;
            false -> case is_atom(Ps) of
                true -> case al_truthy(AllowDot) of
                    true -> Acc;
                    false -> -1
                end;
                false -> -1
            end
        end
    end.

%% Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types,
%% refinement predicates, and `!unique` notes (skipping the `&rest` marker itself).
xar_erl_bind_params_ex(Ps, IsMacro, Env, Stbl, AccN, AccT, AccP, AccU) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> {values, lists:reverse(AccN), lists:reverse(AccT), lists:reverse(AccP), lists:reverse(AccU), Env};
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
                true -> xar_erl_bind_params_ex(al_cdr(Ps), IsMacro, Env, Stbl, AccN, AccT, AccP, AccU);
                false ->
                    {values, Sym, HasTy, Ty, HasPred, Pred} = xar_split_typed_param(al_car(Ps)),
                    {values, Nm, Env2} = xar_erl_alloc_var(Sym, Env),
                    Tys = case al_truthy(HasTy) of
                        true -> xar_erl_render_type(Ty, Env, Stbl, nil);
                        false -> nil
                    end,
                    NaccP = case al_truthy(HasPred) of
                        true -> al_cons(Pred, AccP);
                        false -> AccP
                    end,
                    NaccU = case (al_truthy(HasTy) andalso al_truthy(xar_ty_is_unique_p(Ty))) of
                        true -> al_cons((Nm ++ ": " ++ al_str(Ty)), AccU);
                        false -> AccU
                    end,
                    xar_erl_bind_params_ex(
                        al_cdr(Ps),
                        IsMacro,
                        Env2,
                        Stbl,
                        al_cons(Nm, AccN),
                        al_cons(Tys, AccT),
                        NaccP,
                        NaccU
                    )
            end;
            false -> case is_atom(Ps) of
                true -> {values, Nm_1, Env2_1} = xar_erl_alloc_var(Ps, Env),
                {values, lists:reverse(al_cons(Nm_1, AccN)), lists:reverse(al_cons(nil, AccT)), lists:reverse(AccP), lists:reverse(AccU), Env2_1};
                false -> {values, lists:reverse(AccN), lists:reverse(AccT), lists:reverse(AccP), lists:reverse(AccU), Env}
            end
        end
    end.

%% Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings.
xar_erl_render_type_list(Tys, Env, Stbl, Tpset, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_erl_render_type_list(
                al_cdr(Tys),
                Env,
                Stbl,
                Tpset,
                al_cons(xar_erl_render_type(al_car(Tys), Env, Stbl, Tpset), Acc)
            )
    end.

%% Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
%% returning `(values rendered-name is-remote)`.
xar_erl_resolve_type_atom(Raw, Env, Stbl) ->
    Kw = xar_erl_env_kw(Env),
    Low = string:lowercase(Raw),
    Cm = xar_erl_env_curmod(Env),
    case ((not (Cm =:= nil orelse Cm =:= [])) andalso al_truthy(xar_mod_has_type_p(Cm, Low, Stbl))) of
        true -> {values, xar_erl_flat_fn_name(Raw, Cm, Kw, Stbl), nil};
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
                true -> Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
                Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
                Al = xar_erl_env_aliases(Env),
                Tm = case (Al =:= nil orelse Al =:= []) of
                    true -> Pfx;
                    false -> al_map_get_or(Al, Pfx, Pfx)
                end,
                case al_truthy(xar_inline_mod_p(Tm, Stbl)) of
                    true -> {values, xar_erl_flat_fn_name(Mem, Tm, Kw, Stbl), nil};
                    false -> {values, (xar_erl_mod_atom(Tm, Kw) ++ ":" ++ xar_erl_atom_ident(Mem, Kw)), true}
                end;
                false -> case al_truthy(begin
                    Uq = xar_erl_env_unqual(Env),
                    Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                        true -> nil;
                        false -> maps:get(Low, Uq, nil)
                    end,
                    case (not (Tm_1 =:= nil orelse Tm_1 =:= [])) of
                        true ->
                            case al_truthy(xar_inline_mod_p(Tm_1, Stbl)) of
                                true ->
                                    xar_mod_has_type_p(Tm_1, Low, Stbl);
                                false -> nil
                            end;
                        false -> nil
                    end
                end) of
                    true -> {values, xar_erl_flat_fn_name(Raw, maps:get(Low, xar_erl_env_unqual(Env), nil), Kw, Stbl), nil};
                    false -> {values, xar_erl_atom_ident(Low, Kw), nil}
                end
            end
    end.

%% Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`.
xar_erl_tvar_name(Tp) ->
    V = xar_erl_var_base(Tp),
    case (V =:= "_") of
        true -> "_V";
        false -> V
    end.

%% Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.).
xar_erl_render_type(Ty0, Env, Stbl, Tpset) ->
    Ty = xar_canon_or_nil_ty(Ty0),
    EffTp = xar_eff_tpset(Tpset, Stbl),
    case is_atom(Ty) of
        true -> {values, Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
        RawSym = case al_truthy(Isb) of
            true -> al_sub(al_str(Ty), 1, al_len(al_str(Ty)));
            false -> al_str(Ty)
        end,
        case ((not (EffTp =:= nil orelse EffTp =:= [])) andalso maps:is_key(Nm, EffTp)) of
            true -> xar_erl_tvar_name(Nm);
            false -> case ((Nm =:= "i64") orelse (Nm =:= "int") orelse (Nm =:= "fixnum")) of
                true -> "integer()";
                false -> case al_truthy(xar_str_eq2(Nm, "f64", "float")) of
                    true -> "float()";
                    false -> case al_truthy(xar_str_eq2(Nm, "bool", "boolean")) of
                        true -> "boolean()";
                        false -> case ((Nm =:= "str") orelse (Nm =:= "string") orelse (Nm =:= "slice")) of
                            true -> "string()";
                            false -> case al_truthy(xar_str_eq2(Nm, "sym", "symbol")) of
                                true -> "atom()";
                                false -> case (Nm =:= "pid") of
                                    true -> "pid()";
                                    false -> case ((Nm =:= "any") orelse (Nm =:= "val") orelse (Nm =:= "t")) of
                                        true -> "any()";
                                        false -> case ((Nm =:= "f64-vec") orelse (Nm =:= "f32-vec")) of
                                            true -> "list(float())";
                                            false -> case ((Nm =:= "i64-vec") orelse (Nm =:= "i32-vec") orelse (Nm =:= "u8-vec")) of
                                                true -> "list(integer())";
                                                false -> case ((Nm =:= "list") orelse (Nm =:= "vec") orelse (Nm =:= "vector") orelse (Nm =:= "pvec")) of
                                                    true -> "list()";
                                                    false -> case (Nm =:= "map") of
                                                        true -> "map()";
                                                        false -> case (Nm =:= "pair") of
                                                            true -> "{any(), any()}";
                                                            false -> case (Nm =:= "tuple") of
                                                                true -> "tuple()";
                                                                false -> case (Nm =:= "future") of
                                                                    true -> "any()";
                                                                    false -> {values, Tatom, _Rem} = xar_erl_resolve_type_atom(RawSym, Env, Stbl),
                                                                    (Tatom ++ "()")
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
            true -> {values, Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = xar_strip_eff_type_args(al_cdr(Ty), Hn, Stbl, xar_env_to_mod_ctx(Env)),
            RawHd = case al_truthy(Isb_1) of
                true -> al_sub(al_str(al_car(Ty)), 1, al_len(al_str(al_car(Ty))));
                false -> al_str(al_car(Ty))
            end,
            case (Hn =:= "?") of
                true -> El = case (is_list(Args) andalso Args =/= []) of
                    true -> xar_erl_render_type(al_car(Args), Env, Stbl, EffTp);
                    false -> "any()"
                end,
                (El ++ " | nil");
                false -> case (Hn =:= "tuple") of
                    true -> Ts = xar_erl_render_type_list(Args, Env, Stbl, EffTp, nil),
                    ("{" ++ string_join(Ts, ", ") ++ "}");
                    false -> case (Hn =:= "future") of
                        true -> "any()";
                        false -> case ((Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "pvec")) of
                            true -> El_1 = case (is_list(Args) andalso Args =/= []) of
                                true -> xar_erl_render_type(al_car(Args), Env, Stbl, EffTp);
                                false -> "any()"
                            end,
                            ("list(" ++ El_1 ++ ")");
                            false -> case al_truthy(xar_prim_vec_head_p(Hn)) of
                                true -> case (xar_prim_vec_len(Args) < 0) of
                                    true -> xar_erl_render_type(al_car(Ty), Env, Stbl, EffTp);
                                    false -> ("list(" ++ xar_erl_prim_vec_elem(Hn) ++ ")")
                                end;
                                false -> case (Hn =:= "map") of
                                    true -> Kt = case (is_list(Args) andalso Args =/= []) of
                                        true -> xar_erl_render_type(al_car(Args), Env, Stbl, EffTp);
                                        false -> "any()"
                                    end,
                                    Vt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> xar_erl_render_type(al_car(al_cdr(Args)), Env, Stbl, EffTp);
                                        false -> "any()"
                                    end,
                                    ("#{" ++ Kt ++ " => " ++ Vt ++ "}");
                                    false -> case (Hn =:= "pair") of
                                        true -> At = case (is_list(Args) andalso Args =/= []) of
                                            true -> xar_erl_render_type(al_car(Args), Env, Stbl, EffTp);
                                            false -> "any()"
                                        end,
                                        Bt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xar_erl_render_type(al_car(al_cdr(Args)), Env, Stbl, EffTp);
                                            false -> "any()"
                                        end,
                                        ("{" ++ At ++ ", " ++ Bt ++ "}");
                                        false -> case (Hn =:= "values") of
                                            true -> Ts_1 = xar_erl_render_type_list(Args, Env, Stbl, EffTp, nil),
                                            case (Ts_1 =:= nil orelse Ts_1 =:= []) of
                                                true -> "{}";
                                                false -> case al_null(al_cdr(Ts_1)) of
                                                    true -> al_car(Ts_1);
                                                    false -> ("{" ++ string_join(Ts_1, ", ") ++ "}")
                                                end
                                            end;
                                            false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                                true -> Ps = case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xar_proper_list_p(al_car(Args)))) of
                                                    true -> xar_erl_render_type_list(al_car(Args), Env, Stbl, EffTp, nil);
                                                    false -> nil
                                                end,
                                                Rt = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> xar_erl_render_type(al_car(al_cdr(Args)), Env, Stbl, EffTp);
                                                    false -> "any()"
                                                end,
                                                ("fun((" ++ string_join(Ps, ", ") ++ ") -> " ++ Rt ++ ")");
                                                false -> case (Hn =:= "struct") of
                                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                                        true -> xar_erl_render_type(al_car(Args), Env, Stbl, EffTp);
                                                        false -> "any()"
                                                    end;
                                                    false -> case (Hn =:= "or") of
                                                        true -> Ts_2 = xar_dedup_strs(xar_erl_render_type_list(xar_flatten_or_args(Args), Env, Stbl, EffTp, nil)),
                                                        case (Ts_2 =:= nil orelse Ts_2 =:= []) of
                                                            true -> "any()";
                                                            false -> string_join(Ts_2, " | ")
                                                        end;
                                                        false -> case (Hn =:= "pid") of
                                                            true -> "pid()";
                                                            false -> {values, Tatom_1, _Rem_1} = xar_erl_resolve_type_atom(RawHd, Env, Stbl),
                                                            Ts_3 = xar_erl_render_type_list(Args, Env, Stbl, EffTp, nil),
                                                            (Tatom_1 ++ "(" ++ string_join(Ts_3, ", ") ++ ")")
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
            false -> "any()"
        end
    end.

%% Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list.
xar_erl_collect_funs_loop(Forms, Curmod, Kw, Stbl, Funs, Vars, Exps, ExpSeen) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, Funs, Vars, lists:reverse(Exps)};
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_erl_collect_funs_loop(Rem, Curmod, Kw, Stbl, Funs, Vars, Exps, ExpSeen);
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> Mlow = string:lowercase(al_str(al_car(al_cdr(F)))),
                        {values, F1, V1, E1} = xar_erl_collect_funs_loop(al_cdr(al_cdr(F)), Mlow, Kw, Stbl, Funs, Vars, nil, ExpSeen),
                        Exps2 = xar_rev_append(E1, Exps),
                        Seen2 = xar_erl_add_seen_list(E1, ExpSeen),
                        xar_erl_collect_funs_loop(Rem, Curmod, Kw, Stbl, F1, V1, Exps2, Seen2);
                        false -> case al_truthy(xar_impl_form_p(F)) of
                            true -> xar_erl_collect_funs_loop(
                                xar_append_fast(xar_impl_expansion_defs(F, Stbl), Rem),
                                Curmod,
                                Kw,
                                Stbl,
                                Funs,
                                Vars,
                                Exps,
                                ExpSeen
                            );
                            false -> case ((Flen >= 3) andalso
                                ((((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                                        al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                                    ((Hn =:= "defmacro") andalso is_atom(al_car(al_cdr(F)))))) of
                                true -> {values, _Fsym, Raw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                                Low = string:lowercase(Raw),
                                IsMac = (Hn =:= "defmacro"),
                                Plist = al_car(al_cdr(al_cdr(F))),
                                Arity = xar_erl_count_params_loop(Plist, IsMac, 0),
                                FixK = xar_fn_fixed_arity(Plist, IsMac, 0),
                                Ename = xar_erl_flat_fn_name(Raw, Curmod, Kw, Stbl),
                                Key = case (Curmod =:= nil orelse Curmod =:= []) of
                                    true -> Low;
                                    false -> (Curmod ++ "/" ++ Low)
                                end,
                                EaKey = (Ename ++ "/" ++ al_str(Arity)),
                                Funs0 = al_put(al_put(Funs, Key, al_cons(Ename, Arity)), ("__def_" ++ EaKey), true),
                                Funs1 = case (FixK >= 0) of
                                    true -> al_put(Funs0, ("__var_macro_" ++ Key), FixK);
                                    false -> Funs0
                                end,
                                IsPub = xar_str_eq2(Hn, "def", "defun"),
                                AddExp = case al_truthy(IsPub) of true -> (not maps:is_key(EaKey, ExpSeen)); false -> nil end,
                                xar_erl_collect_funs_loop(
                                    Rem,
                                    Curmod,
                                    Kw,
                                    Stbl,
                                    Funs1,
                                    Vars,
                                    case al_truthy(AddExp) of
                                        true -> al_cons(EaKey, Exps);
                                        false -> Exps
                                    end,
                                    case al_truthy(AddExp) of
                                        true -> al_put(ExpSeen, EaKey, true);
                                        false -> ExpSeen
                                    end
                                );
                                false -> case ((Hn =:= "defvar") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                                    true -> Raw_1 = al_str(al_car(al_cdr(F))),
                                    Low_1 = string:lowercase(Raw_1),
                                    Ename_1 = xar_erl_flat_fn_name(Raw_1, Curmod, Kw, Stbl),
                                    Key_1 = case (Curmod =:= nil orelse Curmod =:= []) of
                                        true -> Low_1;
                                        false -> (Curmod ++ "/" ++ Low_1)
                                    end,
                                    EaKey_1 = (Ename_1 ++ "/0"),
                                    Funs1_1 = al_put(Funs, ("__def_" ++ EaKey_1), true),
                                    Vars1 = al_put(Vars, Key_1, Ename_1),
                                    xar_erl_collect_funs_loop(Rem, Curmod, Kw, Stbl, Funs1_1, Vars1, Exps, ExpSeen);
                                    false -> xar_erl_collect_funs_loop(Rem, Curmod, Kw, Stbl, Funs, Vars, Exps, ExpSeen)
                                end
                            end
                        end
                    end
            end
    end.

%% Insert a list of exported `name/arity` keys into the export deduplication map.
xar_erl_add_seen_list(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xar_erl_add_seen_list(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call.
xar_erl_resolve_call_target(Raw, Env, Stbl) ->
    Kw = xar_erl_env_kw(Env),
    N = al_len(Raw),
    Sl = case ((Raw =:= "/") orelse (Raw =:= "fx/") orelse (Raw =:= "f64/")) of
        true -> -1;
        false -> xar_last_slash_loop(Raw, 0, N, -1)
    end,
    case ((Sl > 0) andalso
        (al_wrap((Sl + 1)) < N) andalso
        al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
        true ->
            Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
            Mem = al_sub(Raw, al_wrap((Sl + 1)), N),
            Al = xar_erl_env_aliases(Env),
            Tm = case (Al =:= nil orelse Al =:= []) of
                true -> Pfx;
                false -> al_map_get_or(Al, Pfx, Pfx)
            end,
            case al_truthy(xar_inline_mod_p(Tm, Stbl)) of
                true -> xar_erl_flat_fn_name(Mem, Tm, Kw, Stbl);
                false -> (xar_erl_mod_atom(Tm, Kw) ++ ":" ++ xar_erl_atom_ident(Mem, Kw))
            end;
        false ->
            Low = string:lowercase(Raw),
            Cm = xar_erl_env_curmod(Env),
            case ((not (Cm =:= nil orelse Cm =:= [])) andalso
                (al_truthy(xar_mod_has_def_p(Cm, Low, Stbl)) orelse
                    maps:is_key((Cm ++ "/" ++ Low), xar_erl_env_funs(Env)))) of
                true -> xar_erl_flat_fn_name(Raw, Cm, Kw, Stbl);
                false -> case al_truthy(begin
                    Uq = xar_erl_env_unqual(Env),
                    case (not (Uq =:= nil orelse Uq =:= [])) of
                        true ->
                            case (not al_null(maps:get(Low, Uq, nil))) of
                                true ->
                                    xar_inline_mod_p(maps:get(Low, Uq, nil), Stbl);
                                false -> nil
                            end;
                        false -> nil
                    end
                end) of
                    true -> xar_erl_flat_fn_name(Raw, maps:get(Low, xar_erl_env_unqual(Env), nil), Kw, Stbl);
                    false -> xar_erl_atom_ident(Raw, Kw)
                end
            end
    end.

%% Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`.
xar_erl_lookup_fun_entry(Raw, Env, Stbl) ->
    Funs = xar_erl_env_funs(Env),
    Kw = xar_erl_env_kw(Env),
    N = al_len(Raw),
    Sl = case ((Raw =:= "/") orelse (Raw =:= "fx/") orelse (Raw =:= "f64/")) of
        true -> -1;
        false -> xar_last_slash_loop(Raw, 0, N, -1)
    end,
    case ((Sl > 0) andalso
        (al_wrap((Sl + 1)) < N) andalso
        al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
        true ->
            Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
            Meml = string:lowercase(al_sub(Raw, al_wrap((Sl + 1)), N)),
            Al = xar_erl_env_aliases(Env),
            Tm = case (Al =:= nil orelse Al =:= []) of
                true -> Pfx;
                false -> al_map_get_or(Al, Pfx, Pfx)
            end,
            maps:get((Tm ++ "/" ++ Meml), Funs, nil);
        false ->
            Low = string:lowercase(Raw),
            Cm = xar_erl_env_curmod(Env),
            HitCm = case (Cm =:= nil orelse Cm =:= []) of
                true -> nil;
                false -> maps:get((Cm ++ "/" ++ Low), Funs, nil)
            end,
            case (not (HitCm =:= nil orelse HitCm =:= [])) of
                true -> HitCm;
                false ->
                    Uq = xar_erl_env_unqual(Env),
                    Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                        true -> nil;
                        false -> maps:get(Low, Uq, nil)
                    end,
                    HitUq = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                        true -> nil;
                        false -> maps:get((Tm_1 ++ "/" ++ Low), Funs, nil)
                    end,
                    case (not (HitUq =:= nil orelse HitUq =:= [])) of
                        true -> HitUq;
                        false -> maps:get(Low, Funs, nil)
                    end
            end
    end.

%% Look up the fixed leading parameter count of a variadic function or `defmacro` (`&rest` or dotted
%% tail) in scope, returning nil for fixed-arity callees.
xar_erl_lookup_var_macro(Raw, Env, Stbl) ->
    Funs = xar_erl_env_funs(Env),
    Kw = xar_erl_env_kw(Env),
    N = al_len(Raw),
    Sl = case ((Raw =:= "/") orelse (Raw =:= "fx/") orelse (Raw =:= "f64/")) of
        true -> -1;
        false -> xar_last_slash_loop(Raw, 0, N, -1)
    end,
    case ((Sl > 0) andalso
        (al_wrap((Sl + 1)) < N) andalso
        al_truthy(xar_qual_prefix_ok(Raw, al_sub(Raw, 0, Sl), Kw))) of
        true ->
            Pfx = string:lowercase(al_sub(Raw, 0, Sl)),
            Meml = string:lowercase(al_sub(Raw, al_wrap((Sl + 1)), N)),
            Al = xar_erl_env_aliases(Env),
            Tm = case (Al =:= nil orelse Al =:= []) of
                true -> Pfx;
                false -> al_map_get_or(Al, Pfx, Pfx)
            end,
            maps:get(("__var_macro_" ++ Tm ++ "/" ++ Meml), Funs, nil);
        false ->
            Low = string:lowercase(Raw),
            Cm = xar_erl_env_curmod(Env),
            HitCm = case (Cm =:= nil orelse Cm =:= []) of
                true -> nil;
                false -> maps:get(("__var_macro_" ++ Cm ++ "/" ++ Low), Funs, nil)
            end,
            case (not (HitCm =:= nil orelse HitCm =:= [])) of
                true -> HitCm;
                false ->
                    Uq = xar_erl_env_unqual(Env),
                    Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                        true -> nil;
                        false -> maps:get(Low, Uq, nil)
                    end,
                    HitUq = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                        true -> nil;
                        false -> maps:get(("__var_macro_" ++ Tm_1 ++ "/" ++ Low), Funs, nil)
                    end,
                    case (not (HitUq =:= nil orelse HitUq =:= [])) of
                        true -> HitUq;
                        false -> maps:get(("__var_macro_" ++ Low), Funs, nil)
                    end
            end
    end.

%% Split rendered call arguments into `k` fixed leading arguments (padding with `nil` if short) plus
%% one Erlang list packing all remaining variadic arguments for a `&rest` macro call.
xar_erl_pack_var_args(Avals, K, Acc) ->
    case (K =< 0) of
        true -> lists:reverse(al_cons(("[" ++ string_join(Avals, ", ") ++ "]"), Acc));
        false -> case (Avals =:= nil orelse Avals =:= []) of
            true -> xar_erl_pack_var_args(nil, al_wrap((K - 1)), al_cons("nil", Acc));
            false -> xar_erl_pack_var_args(al_cdr(Avals), al_wrap((K - 1)), al_cons(al_car(Avals), Acc))
        end
    end.

%% Pack an Erlang call's trailing arguments into one list after `k` fixed leading arguments, leaving
%% a fixed-arity callee and an under-applied call untouched.
xar_erl_pack_rest_args(Avals, K) ->
    case ((K < 0) orelse (xar_proper_list_len(Avals) < K)) of
        true -> Avals;
        false -> xar_erl_pack_var_args(Avals, K, nil)
    end.

%% Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`.
xar_erl_lookup_var_def(Raw, Env) ->
    Vars = xar_erl_env_vars(Env),
    Low = string:lowercase(Raw),
    Cm = xar_erl_env_curmod(Env),
    HitCm = case (Cm =:= nil orelse Cm =:= []) of
        true -> nil;
        false -> maps:get((Cm ++ "/" ++ Low), Vars, nil)
    end,
    case (not (HitCm =:= nil orelse HitCm =:= [])) of
        true -> HitCm;
        false -> maps:get(Low, Vars, nil)
    end.

%% Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result)
xar_erl_adt_tag(Vmem, Kw) ->
    xar_erl_atom_ident(Vmem, Kw).

%% Resolve struct record name atom, keeping a top-level name whose own text contains a slash
%% (`|S/a|` -> `s_div_a`) intact instead of reading it as a `module/member` record.
xar_erl_struct_rec_name(Raw, Env, Stbl) ->
    Kw = xar_erl_env_kw(Env),
    Key = xar_stbl_resolve_key(Raw, Env, Stbl),
    case (Key =:= nil orelse Key =:= []) of
        true -> xar_erl_atom_ident(Raw, Kw);
        false ->
            Sl = xar_last_slash_loop(Key, 0, al_len(Key), -1),
            case ((Sl > 0) andalso
                (al_wrap((Sl + 1)) < al_len(Key)) andalso
                al_truthy(xar_mod_has_type_p(al_sub(Key, 0, Sl), al_sub(Key, al_wrap((Sl + 1)), al_len(Key)), Stbl))) of
                true ->
                    Tm = al_sub(Key, 0, Sl),
                    Mem = al_sub(Key, al_wrap((Sl + 1)), al_len(Key)),
                    xar_erl_flat_fn_name(Mem, Tm, Kw, Stbl);
                false ->
                    xar_erl_atom_ident(
                        case (string:lowercase(Raw) =:= Key) of
                            true -> Raw;
                            false -> Key
                        end,
                        Kw
                    )
            end
    end.

%% Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails.
xar_erl_quote_list(Xs, Kw, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xar_fmt_delim("[", "]", lists:reverse(Acc), "    ", nil, 100);
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso
            (not (is_atom(al_car(Xs)) andalso (al_car(Xs) =:= '__xa_vec_lit')))) of
            true -> xar_erl_quote_list(al_cdr(Xs), Kw, al_cons(xar_erl_render_quote(al_car(Xs), Kw), Acc));
            false -> TailS = xar_erl_render_quote(Xs, Kw),
            ("[" ++ string_join(lists:reverse(Acc), ", ") ++ " | " ++ TailS ++ "]")
        end
    end.

%% Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists).
xar_erl_render_quote(Q, Kw) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> "nil";
        false -> case (Q =:= true) of
            true -> "true";
            false -> case is_number(Q) of
                true -> al_str(Q);
                false -> case is_float(Q) of
                    true -> xar_erl_f64_lit(Q);
                    false -> case is_list(Q) of
                        true -> xar_erl_escape_str(Q);
                        false -> case is_atom(Q) of
                            true -> xar_erl_atom_lit(al_str(Q), Kw);
                            false -> case (is_tuple(Q) andalso element(1, Q) =:= al_vec) of
                                true -> ("{al_vec, " ++ xar_erl_quote_list(xar_vec_to_list(Q), Kw, nil) ++ "}");
                                false -> case (is_list(Q) andalso Q =/= []) of
                                    true -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= '__xa_vec_lit')) of
                                        true -> ("{al_vec, " ++ xar_erl_quote_list(al_cdr(Q), Kw, nil) ++ "}");
                                        false -> xar_erl_quote_list(Q, Kw, nil)
                                    end;
                                    false -> xar_erl_escape_str(format_sexp(Q))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Quasiquote renderer: tracks nesting depth so (unquote x) and (unquote-splicing xs) evaluate only at depth 1.
xar_erl_qq_list_has_splice_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Xs)) andalso
            is_atom(al_car(al_car(Xs))) andalso
            (al_car(al_car(Xs)) =:= 'unquote-splicing')) of
            true -> true;
            false -> xar_erl_qq_list_has_splice_p(al_cdr(Xs))
        end
    end.

%% Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression while
%% threading quasiquote nesting depth.
xar_erl_qq_plain_list(Xs, Env, Stbl, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, ("[" ++ string_join(lists:reverse(Acc), ", ") ++ "]"), xar_erl_env_used(Env)};
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> {values, S, U1} = xar_erl_render_qq_depth(al_car(Xs), Env, Stbl, Depth),
            xar_erl_qq_plain_list(al_cdr(Xs), xar_erl_env_with_used(Env, U1), Stbl, Depth, al_cons(S, Acc));
            false -> {values, Ts, U1_1} = xar_erl_render_qq_depth(Xs, Env, Stbl, Depth),
            {values, ("[" ++ string_join(lists:reverse(Acc), ", ") ++ " | " ++ Ts ++ "]"), U1_1}
        end
    end.

%% Render a depth-1 quasiquoted list containing `unquote-splicing` by concatenating singleton lists and
%% spliced subexpressions with `++`.
xar_erl_qq_splice_parts(Xs, Env, Stbl, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, ("(" ++ string_join(lists:reverse(Acc), " ++ ") ++ ")"), xar_erl_env_used(Env)};
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> It = al_car(Xs),
            case ((Depth =:= 1) andalso
                (is_list(It) andalso It =/= []) andalso
                is_atom(al_car(It)) andalso
                (al_car(It) =:= 'unquote-splicing') andalso
                al_pairp(al_cdr(It))) of
                true ->
                    {values, S, U1} = xar_erl_expr(al_car(al_cdr(It)), Env, Stbl, nil, 0),
                    xar_erl_qq_splice_parts(al_cdr(Xs), xar_erl_env_with_used(Env, U1), Stbl, Depth, al_cons(S, Acc));
                false ->
                    {values, S_1, U1_1} = xar_erl_render_qq_depth(It, Env, Stbl, Depth),
                    xar_erl_qq_splice_parts(
                        al_cdr(Xs),
                        xar_erl_env_with_used(Env, U1_1),
                        Stbl,
                        Depth,
                        al_cons(("[" ++ S_1 ++ "]"), Acc)
                    )
            end;
            false -> {values, Ts, U1_2} = xar_erl_render_qq_depth(Xs, Env, Stbl, Depth),
            {values, ("(" ++ string_join(lists:reverse(al_cons(Ts, Acc)), " ++ ") ++ ")"), U1_2}
        end
    end.

%% Render a quasiquoted template into Erlang expressions while tracking nesting depth so nested
%% quasiquotes emit `[quasiquote, ...]` / `[unquote, ...]` data rather than undefined calls.
xar_erl_render_qq_depth(Q, Env, Stbl, Depth) ->
    Kw = xar_erl_env_kw(Env),
    U = xar_erl_env_used(Env),
    case (Q =:= nil orelse Q =:= []) of
        true -> {values, "nil", U};
        false -> case (Q =:= true) of
            true -> {values, "true", U};
            false -> case is_number(Q) of
                true -> {values, al_str(Q), U};
                false -> case is_float(Q) of
                    true -> {values, xar_erl_f64_lit(Q), U};
                    false -> case is_list(Q) of
                        true -> {values, xar_erl_escape_str(Q), U};
                        false -> case is_atom(Q) of
                            true -> {values, xar_erl_atom_lit(al_str(Q), Kw), U};
                            false -> case (is_tuple(Q) andalso element(1, Q) =:= al_vec) of
                                true -> {values, Ls, U1} = xar_erl_qq_plain_list(xar_vec_to_list(Q), Env, Stbl, Depth, nil),
                                {values, ("al_vec(" ++ Ls ++ ")"), U1};
                                false -> case (is_list(Q) andalso Q =/= []) of
                                    true -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= unquote) andalso al_pairp(al_cdr(Q))) of
                                        true -> case (Depth =:= 1) of
                                            true -> xar_erl_expr(al_car(al_cdr(Q)), Env, Stbl, nil, 0);
                                            false ->
                                                {values, Inner, U1_1} = xar_erl_render_qq_depth(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth - 1))),
                                                {values, ("[unquote, " ++ Inner ++ "]"), U1_1}
                                        end;
                                        false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= 'unquote-splicing') andalso al_pairp(al_cdr(Q))) of
                                            true -> case (Depth =:= 1) of
                                                true -> xar_erl_expr(al_car(al_cdr(Q)), Env, Stbl, nil, 0);
                                                false ->
                                                    {values, Inner_1, U1_2} = xar_erl_render_qq_depth(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth - 1))),
                                                    {values, ("['unquote-splicing', " ++ Inner_1 ++ "]"), U1_2}
                                            end;
                                            false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= quasiquote) andalso al_pairp(al_cdr(Q))) of
                                                true -> {values, Inner_2, U1_3} = xar_erl_render_qq_depth(al_car(al_cdr(Q)), Env, Stbl, al_wrap((Depth + 1))),
                                                {values, ("[quasiquote, " ++ Inner_2 ++ "]"), U1_3};
                                                false -> case (is_atom(al_car(Q)) andalso (al_car(Q) =:= '__xa_vec_lit')) of
                                                    true -> {values, Ls_1, U1_4} = xar_erl_qq_plain_list(al_cdr(Q), Env, Stbl, Depth, nil),
                                                    {values, ("al_vec(" ++ Ls_1 ++ ")"), U1_4};
                                                    false -> case ((Depth =:= 1) andalso al_truthy(xar_erl_qq_list_has_splice_p(Q))) of
                                                        true -> xar_erl_qq_splice_parts(Q, Env, Stbl, Depth, nil);
                                                        false -> xar_erl_qq_plain_list(Q, Env, Stbl, Depth, nil)
                                                    end
                                                end
                                            end
                                        end
                                    end;
                                    false -> {values, xar_erl_escape_str(format_sexp(Q)), U}
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Render a top-level quasiquoted template (starting at nesting depth 1) into Erlang expressions.
xar_erl_render_qq(Q, Env, Stbl) ->
    xar_erl_render_qq_depth(Q, Env, Stbl, 1).

%% Zero-allocation check whether an Alien head name is guaranteed to evaluate to an Erlang boolean.
% local
% -spec xar_erl_bool_head_p(string()) -> boolean().
xar_erl_bool_head_p(Hn) ->
    case (al_len(Hn) =:= 0) of
        true -> nil;
        false ->
            case al_at(Hn, 0) of
                60 -> ((Hn =:= "<") orelse (Hn =:= "<="));
                62 -> ((Hn =:= ">") orelse (Hn =:= ">="));
                61 -> (Hn =:= "=");
                102 -> ((Hn =:= "fx<") orelse
                    (Hn =:= "fx<=") orelse
                    (Hn =:= "fx>") orelse
                    (Hn =:= "fx>=") orelse
                    (Hn =:= "fx=") orelse
                    (Hn =:= "f64<") orelse
                    (Hn =:= "f64>") orelse
                    (Hn =:= "f64<=") orelse
                    (Hn =:= "f64>=") orelse
                    (Hn =:= "f64=") orelse
                    (Hn =:= "f64p") orelse
                    (Hn =:= "futurep") orelse
                    (Hn =:= "f64-vecp") orelse
                    (Hn =:= "f32-vecp"));
                101 -> ((Hn =:= "eq") orelse (Hn =:= "equal"));
                110 -> ((Hn =:= "null") orelse (Hn =:= "not") orelse (Hn =:= "numberp"));
                112 -> ((Hn =:= "pairp") orelse (Hn =:= "pidp"));
                115 -> ((Hn =:= "symbolp") orelse (Hn =:= "stringp"));
                118 -> (Hn =:= "vecp");
                109 -> ((Hn =:= "mapp") orelse (Hn =:= "map-has"));
                104 -> (Hn =:= "has");
                105 -> ((Hn =:= "i64-vecp") orelse (Hn =:= "i32-vecp"));
                117 -> (Hn =:= "u8-vecp");
                _ -> nil
            end
    end.

%% Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted.
xar_erl_static_bool_p(Expr, Env) ->
    case (Expr =:= true) of
        true -> al_null(maps:get("t", xar_erl_env_rmap(Env), nil));
        false -> case (not (is_list(Expr) andalso Expr =/= [])) of
            true -> nil;
            false -> case (not is_atom(al_car(Expr))) of
                true -> nil;
                false -> Hn = al_str(al_car(Expr)),
                case (not al_null(maps:get(Hn, xar_erl_env_rmap(Env), nil))) of
                    true -> nil;
                    false -> case al_truthy(xar_str_eq2(Hn, "and", "or")) of
                        true -> case al_truthy(xar_proper_list_p(al_cdr(Expr))) of
                            true ->
                                xar_erl_all_static_bool_p(al_cdr(Expr), Env);
                            false -> nil
                        end;
                        false -> xar_erl_bool_head_p(Hn)
                    end
                end
            end
        end
    end.

%% Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices.
xar_erl_all_static_bool_p(Xs, Env) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xar_erl_static_bool_p(al_car(Xs), Env)) of
            true -> xar_erl_all_static_bool_p(al_cdr(Xs), Env);
            false -> nil
        end
    end.

%% Zero-allocation check whether an Alien operator lowers to a legal Erlang `when` guard expression in value position.
% local
% -spec xar_erl_guard_op_p(string()) -> boolean().
xar_erl_guard_op_p(Hn) ->
    case (al_len(Hn) =:= 0) of
        true -> nil;
        false ->
            case al_at(Hn, 0) of
                60 -> ((Hn =:= "<") orelse (Hn =:= "<="));
                62 -> ((Hn =:= ">") orelse (Hn =:= ">="));
                61 -> (Hn =:= "=");
                43 -> (Hn =:= "+");
                45 -> (Hn =:= "-");
                42 -> (Hn =:= "*");
                101 -> ((Hn =:= "eq") orelse (Hn =:= "equal"));
                102 -> ((Hn =:= "fx<") orelse
                    (Hn =:= "fx<=") orelse
                    (Hn =:= "fx>") orelse
                    (Hn =:= "fx>=") orelse
                    (Hn =:= "fx=") orelse
                    (Hn =:= "f64<") orelse
                    (Hn =:= "f64>") orelse
                    (Hn =:= "f64<=") orelse
                    (Hn =:= "f64>=") orelse
                    (Hn =:= "f64=") orelse
                    (Hn =:= "f64+") orelse
                    (Hn =:= "f64-") orelse
                    (Hn =:= "f64*"));
                _ -> nil
            end
    end.

%% Zero-allocation check whether a unary predicate head maps directly to a 1-arg Erlang guard BIF.
% local
% -spec xar_erl_guard_unary_pred_p(string()) -> boolean().
xar_erl_guard_unary_pred_p(Hn) ->
    ((Hn =:= "numberp") orelse
        (Hn =:= "f64p") orelse
        (Hn =:= "symbolp") orelse
        (Hn =:= "mapp") orelse
        (Hn =:= "pidp") orelse
        (Hn =:= "stringp")).

%% Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe
%% under the requested boolean-vs-value guard context.
xar_erl_guard_args_safe_in_p(Xs, Env, BoolCtx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xar_erl_guard_safe_in_p(al_car(Xs), Env, BoolCtx)) of
                true ->
                    xar_erl_guard_args_safe_in_p(al_cdr(Xs), Env, BoolCtx);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check whether an expression is safe in an Erlang `when` guard under `bool-ctx` (`t` for top-level
%% boolean guard position where `not`/`and`/`or` lower directly; `nil` for value position).
xar_erl_guard_safe_in_p(Expr, Env, BoolCtx) ->
    case ((Expr =:= nil orelse Expr =:= []) orelse
        (Expr =:= true) orelse
        is_number(Expr) orelse
        is_float(Expr) orelse
        is_list(Expr)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> (not al_null(maps:get(al_str(Expr), xar_erl_env_rmap(Env), nil)));
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
                true -> Hn = al_str(al_car(Expr)),
                Args = al_cdr(Expr),
                case (Hn =:= "quote") of
                    true -> true;
                    false -> case (not al_null(maps:get(Hn, xar_erl_env_rmap(Env), nil))) of
                        true -> nil;
                        false -> case (Hn =:= "not") of
                            true -> case al_truthy(BoolCtx) of
                                true ->
                                    case (xar_proper_list_len(Args) =:= 1) of
                                        true ->
                                            xar_erl_guard_safe_in_p(al_car(Args), Env, true);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                            false -> case al_truthy(xar_str_eq2(Hn, "and", "or")) of
                                true -> case al_truthy(BoolCtx) of
                                    true ->
                                        case al_truthy(xar_proper_list_p(Args)) of
                                            true ->
                                                xar_erl_guard_args_safe_in_p(Args, Env, true);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                                false -> case ((Hn =:= "null") orelse (Hn =:= "pairp") orelse (Hn =:= "vecp")) of
                                    true -> case (xar_proper_list_len(Args) =:= 1) of
                                        true ->
                                            case al_truthy(xar_atom_expr_p(al_car(Args))) of
                                                true ->
                                                    xar_erl_guard_safe_in_p(al_car(Args), Env, nil);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                    false -> case al_truthy(xar_erl_guard_unary_pred_p(Hn)) of
                                        true -> case (xar_proper_list_len(Args) =:= 1) of
                                            true ->
                                                xar_erl_guard_safe_in_p(al_car(Args), Env, nil);
                                            false -> nil
                                        end;
                                        false -> case (al_truthy(xar_erl_guard_op_p(Hn)) andalso al_truthy(xar_proper_list_p(Args))) of
                                            true -> xar_erl_guard_args_safe_in_p(Args, Env, nil);
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without
%% violating BEAM guard restrictions.
xar_erl_guard_safe_p(Expr, Env) ->
    xar_erl_guard_safe_in_p(Expr, Env, true).

%% Render a boolean condition expression (always evaluates to true/false)
xar_erl_cond_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, lists:reverse(Acc), xar_erl_env_used(Env)};
        false ->
            {values, S, U1} = xar_erl_cond(al_car(Xs), Env, Stbl),
            xar_erl_cond_list(al_cdr(Xs), xar_erl_env_with_used(Env, U1), Stbl, al_cons(S, Acc))
    end.

%% Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`.
xar_erl_cond(Expr, Env, Stbl) ->
    Hn = case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
        true -> al_str(al_car(Expr));
        false -> ""
    end,
    Local = (not al_null(maps:get(Hn, xar_erl_env_rmap(Env), nil))),
    Args = case (is_list(Expr) andalso Expr =/= []) of
        true -> al_cdr(Expr);
        false -> nil
    end,
    N = xar_proper_list_len(Args),
    case ((not al_truthy(Local)) andalso (Hn =:= "not") andalso (N =:= 1)) of
        true -> {values, S, U1} = xar_erl_cond(al_car(Args), Env, Stbl),
        {values, ("(not " ++ S ++ ")"), U1};
        false -> case ((not al_truthy(Local)) andalso al_truthy(xar_str_eq2(Hn, "and", "or")) andalso (N >= 2)) of
            true -> {values, Parts, U1_1} = xar_erl_cond_list(Args, Env, Stbl, nil),
            Op = case (Hn =:= "and") of
                true -> "andalso";
                false -> "orelse"
            end,
            {values, xar_fmt_bin_chain(Parts, Op, "    ", 96), U1_1};
            false -> {values, S_1, U1_2} = xar_erl_expr(Expr, Env, Stbl, nil, 0),
            case al_truthy(xar_erl_static_bool_p(Expr, Env)) of
                true -> {values, S_1, U1_2};
                false -> {values, ("al_truthy(" ++ S_1 ++ ")"), U1_2}
            end
        end
    end.

%% Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context.
xar_erl_guard_expr_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, lists:reverse(Acc), xar_erl_env_used(Env)};
        false ->
            {values, S, U1} = xar_erl_guard_expr(al_car(Xs), Env, Stbl),
            xar_erl_guard_expr_list(al_cdr(Xs), xar_erl_env_with_used(Env, U1), Stbl, al_cons(S, Acc))
    end.

%% Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
%% using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
xar_erl_guard_expr(Expr, Env, Stbl) ->
    Hn = case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
        true -> al_str(al_car(Expr));
        false -> ""
    end,
    Local = (not al_null(maps:get(Hn, xar_erl_env_rmap(Env), nil))),
    Args = case (is_list(Expr) andalso Expr =/= []) of
        true -> al_cdr(Expr);
        false -> nil
    end,
    N = xar_proper_list_len(Args),
    case ((not al_truthy(Local)) andalso (Hn =:= "not") andalso (N =:= 1)) of
        true -> {values, S, U1} = xar_erl_guard_expr(al_car(Args), Env, Stbl),
        {values, ("(not " ++ S ++ ")"), U1};
        false -> case ((not al_truthy(Local)) andalso (Hn =:= "and") andalso (N =:= 0)) of
            true -> {values, "true", xar_erl_env_used(Env)};
            false -> case ((not al_truthy(Local)) andalso (Hn =:= "or") andalso (N =:= 0)) of
                true -> {values, "false", xar_erl_env_used(Env)};
                false -> case ((not al_truthy(Local)) andalso al_truthy(xar_str_eq2(Hn, "and", "or")) andalso (N =:= 1)) of
                    true -> xar_erl_guard_expr(al_car(Args), Env, Stbl);
                    false -> case ((not al_truthy(Local)) andalso al_truthy(xar_str_eq2(Hn, "and", "or")) andalso (N >= 2)) of
                        true -> {values, Parts, U1_1} = xar_erl_guard_expr_list(Args, Env, Stbl, nil),
                        Op = case (Hn =:= "and") of
                            true -> " andalso ";
                            false -> " orelse "
                        end,
                        {values, ("(" ++ string_join(Parts, Op) ++ ")"), U1_1};
                        false -> {values, S_1, U1_2} = xar_erl_expr(Expr, Env, Stbl, nil, 0),
                        case al_truthy(xar_erl_static_bool_p(Expr, Env)) of
                            true -> {values, S_1, U1_2};
                            false -> {values, ("((" ++ S_1 ++ " =/= nil) andalso (" ++ S_1 ++ " =/= false))"), U1_2}
                        end
                    end
                end
            end
        end
    end.

%% Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses.
xar_erl_pat_expand_list(Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> [lists:reverse(Acc)];
        false ->
            Alts = xar_erl_expand_or_pat(al_car(Pats)),
            xar_erl_pat_expand_list_alts(Alts, al_cdr(Pats), Acc, nil)
    end.

%% Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments.
xar_erl_pat_expand_list_alts(Alts, Rem, Acc, Out) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> Out;
        false ->
            Sub = xar_erl_pat_expand_list(Rem, al_cons(al_car(Alts), Acc)),
            xar_erl_pat_expand_list_alts(al_cdr(Alts), Rem, Acc, xar_append_fast(Out, Sub))
    end.

%% Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns.
xar_erl_expand_or_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xar_erl_expand_or_list(al_cdr(Xs), xar_append_fast(Acc, xar_erl_expand_or_pat(al_car(Xs))))
    end.

%% Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts.
xar_erl_expand_or_pat(Pat) ->
    case (not (is_list(Pat) andalso Pat =/= [])) of
        true -> [Pat];
        false -> case (is_atom(al_car(Pat)) andalso ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit'))) of
            true -> [Pat];
            false -> case (is_atom(al_car(Pat)) andalso
                (al_car(Pat) =:= 'or') andalso
                al_truthy(xar_proper_list_p(al_cdr(Pat)))) of
                true -> case al_null(al_cdr(Pat)) of
                    true -> ['_'];
                    false -> xar_erl_expand_or_list(al_cdr(Pat), nil)
                end;
                false -> case (is_atom(al_car(Pat)) andalso al_truthy(xar_proper_list_p(al_cdr(Pat)))) of
                    true -> ArgLists = xar_erl_pat_expand_list(al_cdr(Pat), nil),
                    xar_erl_prepend_head(al_car(Pat), ArgLists, nil);
                    false -> [Pat]
                end
            end
        end
    end.

%% Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion.
xar_erl_prepend_head(Hd, ArgLists, Acc) ->
    case (ArgLists =:= nil orelse ArgLists =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_erl_prepend_head(Hd, al_cdr(ArgLists), al_cons(al_cons(Hd, al_car(ArgLists)), Acc))
    end.

%% Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks.
xar_erl_pat_list(Pats, Env, Stbl, IsAdt, Pvars, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> {values, lists:reverse(Acc), Env, Pvars};
        false ->
            {values, Ps, Env1, Pv1} = xar_erl_render_pat(al_car(Pats), Env, Stbl, IsAdt, Pvars),
            xar_erl_pat_list(al_cdr(Pats), Env1, Stbl, IsAdt, Pv1, al_cons(Ps, Acc))
    end.

%% Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots.
xar_erl_pat_struct_fields(Fields, Args, Env, Stbl, IsAdt, Pvars, Kw, Acc) ->
    case ((Fields =:= nil orelse Fields =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> {values, lists:reverse(Acc), Env, Pvars};
        false ->
            Fname = xar_erl_atom_ident(al_str(al_car(Fields)), Kw),
            Apat = al_car(Args),
            case (is_atom(Apat) andalso (al_str(Apat) =:= "_")) of
                true -> xar_erl_pat_struct_fields(al_cdr(Fields), al_cdr(Args), Env, Stbl, IsAdt, Pvars, Kw, Acc);
                false ->
                    {values, Ps, Env1, Pv1} = xar_erl_render_pat(Apat, Env, Stbl, IsAdt, Pvars),
                    xar_erl_pat_struct_fields(
                        al_cdr(Fields),
                        al_cdr(Args),
                        Env1,
                        Stbl,
                        IsAdt,
                        Pv1,
                        Kw,
                        al_cons((Fname ++ " = " ++ Ps), Acc)
                    )
            end
    end.

%% Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax.
xar_erl_render_pat(Pat, Env, Stbl, IsAdt, Pvars) ->
    Kw = xar_erl_env_kw(Env),
    case (Pat =:= nil orelse Pat =:= []) of
        true -> {values, "nil", Env, Pvars};
        false -> case (Pat =:= true) of
            true -> {values, case al_truthy(IsAdt) of
    true -> "_";
    false -> "true"
end, Env, Pvars};
            false -> case is_number(Pat) of
                true -> {values, al_str(Pat), Env, Pvars};
                false -> case is_float(Pat) of
                    true -> {values, xar_erl_f64_lit(Pat), Env, Pvars};
                    false -> case is_list(Pat) of
                        true -> {values, xar_erl_escape_str(Pat), Env, Pvars};
                        false -> case is_atom(Pat) of
                            true -> Nm = al_str(Pat),
                            case (Nm =:= "_") of
                                true -> {values, "_", Env, Pvars};
                                false -> case (Nm =:= "nil") of
                                    true -> {values, "nil", Env, Pvars};
                                    false -> case (Nm =:= "t") of
                                        true -> {values, case al_truthy(IsAdt) of
    true -> "_";
    false -> "true"
end, Env, Pvars};
                                        false -> case al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl)) of
                                            true -> {values, _Ak, _Bk, Vmem, _Tm} = xar_resolve_adt_var(Nm, Env, Stbl),
                                            {values, ("{" ++ xar_erl_adt_tag(Vmem, Kw) ++ "}"), Env, Pvars};
                                            false -> case (not al_null(maps:get(Nm, Pvars, nil))) of
                                                true -> {values, maps:get(Nm, Pvars, nil), Env, Pvars};
                                                false -> {values, Vnm, Env1} = xar_erl_alloc_var(Pat, Env),
                                                {values, Vnm, Env1, al_put(Pvars, Nm, Vnm)}
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> case (not (is_list(Pat) andalso Pat =/= [])) of
                                true -> {values, "_", Env, Pvars};
                                false -> case (is_atom(al_car(Pat)) andalso (al_car(Pat) =:= quote)) of
                                    true -> {values, xar_erl_render_quote(
    case al_pairp(al_cdr(Pat)) of
        true -> al_car(al_cdr(Pat));
        false -> nil
    end,
    Kw
), Env, Pvars};
                                    false -> case (is_atom(al_car(Pat)) andalso (al_car(Pat) =:= '__xa_vec_lit')) of
                                        true -> {values, Els, Env1_1, Pv1} = xar_erl_pat_list(al_cdr(Pat), Env, Stbl, IsAdt, Pvars, nil),
                                        {values, ("{al_vec, [" ++ string_join(Els, ", ") ++ "]}"), Env1_1, Pv1};
                                        false -> case is_atom(al_car(Pat)) of
                                            true -> Hn = al_str(al_car(Pat)),
                                            Args = al_cdr(Pat),
                                            case ((Hn =:= "cons") andalso (xar_proper_list_len(Args) =:= 2)) of
                                                true -> {values, Hs, Env1_2, Pv1_1} = xar_erl_render_pat(al_car(Args), Env, Stbl, IsAdt, Pvars),
                                                {values, Ts, Env2, Pv2} = xar_erl_render_pat(al_car(al_cdr(Args)), Env1_2, Stbl, IsAdt, Pv1_1),
                                                {values, ("[" ++ Hs ++ " | " ++ Ts ++ "]"), Env2, Pv2};
                                                false -> case (Hn =:= "list") of
                                                    true -> {values, Els_1, Env1_3, Pv1_2} = xar_erl_pat_list(Args, Env, Stbl, IsAdt, Pvars, nil),
                                                    {values, ("[" ++ string_join(Els_1, ", ") ++ "]"), Env1_3, Pv1_2};
                                                    false -> case (Hn =:= "vec") of
                                                        true -> {values, Els_2, Env1_4, Pv1_3} = xar_erl_pat_list(Args, Env, Stbl, IsAdt, Pvars, nil),
                                                        {values, ("{al_vec, [" ++ string_join(Els_2, ", ") ++ "]}"), Env1_4, Pv1_3};
                                                        false -> case al_truthy(xar_adt_ctor_head_p(Hn, Env, Stbl)) of
                                                            true -> {values, _Ak_1, _Bk_1, Vmem_1, _Tm_1} = xar_resolve_adt_var(Hn, Env, Stbl),
                                                            {values, Els_3, Env1_5, Pv1_4} = xar_erl_pat_list(Args, Env, Stbl, IsAdt, Pvars, nil),
                                                            Tag = xar_erl_adt_tag(Vmem_1, Kw),
                                                            case (Els_3 =:= nil orelse Els_3 =:= []) of
                                                                true -> {values, ("{" ++ Tag ++ "}"), Env1_5, Pv1_4};
                                                                false -> {values, ("{" ++ Tag ++ ", " ++ string_join(Els_3, ", ") ++ "}"), Env1_5, Pv1_4}
                                                            end;
                                                            false -> case al_truthy(xar_stbl_has_in_p(Hn, Env, Stbl)) of
                                                                true -> Rname = xar_erl_struct_rec_name(Hn, Env, Stbl),
                                                                Fields = xar_stbl_get_fields_in(Hn, Env, Stbl),
                                                                {values, Fls, Env1_6, Pv1_5} = xar_erl_pat_struct_fields(Fields, Args, Env, Stbl, IsAdt, Pvars, Kw, nil),
                                                                {values, ("#" ++ Rname ++ "{" ++ string_join(Fls, ", ") ++ "}"), Env1_6, Pv1_5};
                                                                false -> {values, "_", Env, Pvars}
                                                            end
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> {values, "_", Env, Pvars}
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

%% Render a list of argument expressions into Erlang expression strings while threading the used-variable set.
xar_erl_expr_list(Xs, Env, Stbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, lists:reverse(Acc), xar_erl_env_used(Env)};
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> {values, S, U1} = xar_erl_expr(al_car(Xs), Env, Stbl, nil, 0),
            xar_erl_expr_list(al_cdr(Xs), xar_erl_env_with_used(Env, U1), Stbl, al_cons(S, Acc));
            false -> {values, S_1, U1_1} = xar_erl_expr(Xs, Env, Stbl, nil, 0),
            {values, lists:reverse(al_cons(S_1, Acc)), U1_1}
        end
    end.

%% Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence.
xar_erl_fold_bin(Op, Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> Acc;
        false -> xar_erl_fold_bin(Op, al_cdr(Vals), ("(" ++ Acc ++ " " ++ Op ++ " " ++ al_car(Vals) ++ ")"))
    end.

%% Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons.
xar_erl_fold_cmp(Op, Vals, Acc) ->
    case ((Vals =:= nil orelse Vals =:= []) orelse al_null(al_cdr(Vals))) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "true";
                false -> case al_null(al_cdr(Acc)) of
                    true -> al_car(Acc);
                    false -> ("(" ++ string_join(lists:reverse(Acc), " andalso ") ++ ")")
                end
            end;
        false ->
            xar_erl_fold_cmp(
                Op,
                al_cdr(Vals),
                al_cons(("(" ++ al_car(Vals) ++ " " ++ Op ++ " " ++ al_car(al_cdr(Vals)) ++ ")"), Acc)
            )
    end.

%% Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`).
xar_erl_infix_op(Hn) ->
    case ((Hn =:= "+") orelse (Hn =:= "fx+") orelse (Hn =:= "f64+")) of
        true -> "+";
        false -> case ((Hn =:= "-") orelse (Hn =:= "fx-") orelse (Hn =:= "f64-")) of
            true -> "-";
            false -> case ((Hn =:= "*") orelse (Hn =:= "fx*") orelse (Hn =:= "f64*")) of
                true -> "*";
                false -> case (Hn =:= "f64/") of
                    true -> "/";
                    false -> case (Hn =:= "fxand") of
                        true -> "band";
                        false -> case (Hn =:= "fxor") of
                            true -> "bor";
                            false -> case (Hn =:= "fxxor") of
                                true -> "bxor";
                                false -> case (Hn =:= "fxshl") of
                                    true -> "bsl";
                                    false -> case (Hn =:= "fxshr") of
                                        true -> "bsr";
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

%% Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`).
xar_erl_cmp_op(Hn) ->
    case ((Hn =:= "<") orelse (Hn =:= "fx<") orelse (Hn =:= "f64<")) of
        true -> "<";
        false -> case ((Hn =:= "<=") orelse (Hn =:= "fx<=") orelse (Hn =:= "f64<=")) of
            true -> "=<";
            false -> case ((Hn =:= ">") orelse (Hn =:= "fx>") orelse (Hn =:= "f64>")) of
                true -> ">";
                false -> case ((Hn =:= ">=") orelse (Hn =:= "fx>=") orelse (Hn =:= "f64>=")) of
                    true -> ">=";
                    false -> case ((Hn =:= "=") orelse (Hn =:= "f64=")) of
                        true -> "==";
                        false -> case ((Hn =:= "fx=") orelse (Hn =:= "eq") orelse (Hn =:= "equal")) of
                            true -> "=:=";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end.
xar_erl_render_seq_items(Exprs, Env, Stbl, Lvl, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, lists:reverse(Acc), xar_erl_env_used(Env)};
        false ->
            IsLast = al_null(al_cdr(Exprs)),
            {values, S, U1} = xar_erl_expr(al_car(Exprs), Env, Stbl, IsLast, Lvl),
            xar_erl_render_seq_items(al_cdr(Exprs), xar_erl_env_with_used(Env, U1), Stbl, Lvl, al_cons(S, Acc))
    end.

%% Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed.
xar_erl_render_body(Exprs, Env, Stbl, InSeq, Lvl) ->
    Pad = xar_indent(Lvl),
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, "nil", xar_erl_env_used(Env)};
        false -> case al_null(al_cdr(Exprs)) of
            true -> xar_erl_expr(al_car(Exprs), Env, Stbl, InSeq, Lvl);
            false -> {values, Items, U1} = xar_erl_render_seq_items(
                Exprs,
                Env,
                Stbl,
                case al_truthy(InSeq) of
                    true -> Lvl;
                    false -> al_wrap((Lvl + 1))
                end,
                nil
            ),
            Sep = (",\n" ++ xar_indent(
    case al_truthy(InSeq) of
        true -> Lvl;
        false -> al_wrap((Lvl + 1))
    end
)),
            case al_truthy(InSeq) of
                true -> {values, string_join(Items, Sep), U1};
                false -> {values, ("begin\n" ++ xar_indent(al_wrap((Lvl + 1))) ++ string_join(Items, Sep) ++ "\n" ++ Pad ++ "end"), U1}
            end
        end
    end.

%% let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars)
xar_erl_let_prep(Bnds, OuterEnv, BindEnv, Stbl, Lvl, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, lists:reverse(Acc), BindEnv};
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
            {values, Rstr, U1} = xar_erl_expr(Rhs, xar_erl_env_with_used(OuterEnv, xar_erl_env_used(BindEnv)), Stbl, nil, Lvl),
            Benv1 = xar_erl_env_with_used(BindEnv, U1),
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(Lhs),
            {values, Nm, Benv2} = xar_erl_alloc_var(Sym, Benv1),
            xar_erl_let_prep(al_cdr(Bnds), OuterEnv, Benv2, Stbl, Lvl, al_cons((Nm ++ " = " ++ Rstr), Acc))
    end.

%% Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables.
xar_erl_render_let(Bnds, Body, IsPar, Env, Stbl, InSeq, Lvl) ->
    case ((Bnds =:= nil orelse Bnds =:= []) orelse (not al_truthy(xar_proper_list_p(Bnds)))) of
        true -> xar_erl_render_body(Body, Env, Stbl, InSeq, Lvl);
        false ->
            Ilvl = case al_truthy(InSeq) of
                true -> Lvl;
                false -> al_wrap((Lvl + 1))
            end,
            {values, Assigns, Env2} = xar_erl_let_prep(Bnds, Env, Env, Stbl, Ilvl, nil),
            {values, Bstr, U2} = xar_erl_render_body(Body, Env2, Stbl, true, Ilvl),
            Pad = xar_indent(Ilvl),
            Sep = (",\n" ++ Pad),
            Cmt = case al_truthy(IsPar) of
                true -> ("% par-let\n" ++ Pad);
                false -> ""
            end,
            Seq = (Cmt ++ string_join(Assigns, Sep) ++ Sep ++ Bstr),
            case al_truthy(InSeq) of
                true -> {values, Seq, U2};
                false -> {values, ("begin\n" ++ Pad ++ Seq ++ "\n" ++ xar_indent(Lvl) ++ "end"), U2}
            end
    end.

%% let* (sequential bindings)
xar_erl_letstar_loop(Bnds, Env, Stbl, Lvl, Acc) ->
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
            {values, Rstr, U1} = xar_erl_expr(Rhs, Env, Stbl, nil, Lvl),
            Env1 = xar_erl_env_with_used(Env, U1),
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(Lhs),
            {values, Nm, Env2} = xar_erl_alloc_var(Sym, Env1),
            xar_erl_letstar_loop(al_cdr(Bnds), Env2, Stbl, Lvl, al_cons((Nm ++ " = " ++ Rstr), Acc))
    end.

%% Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence.
xar_erl_render_letstar(Bnds, Body, Env, Stbl, InSeq, Lvl) ->
    case ((Bnds =:= nil orelse Bnds =:= []) orelse (not al_truthy(xar_proper_list_p(Bnds)))) of
        true -> xar_erl_render_body(Body, Env, Stbl, InSeq, Lvl);
        false ->
            Ilvl = case al_truthy(InSeq) of
                true -> Lvl;
                false -> al_wrap((Lvl + 1))
            end,
            {values, Assigns, Env2} = xar_erl_letstar_loop(Bnds, Env, Stbl, Ilvl, nil),
            {values, Bstr, U2} = xar_erl_render_body(Body, Env2, Stbl, true, Ilvl),
            Pad = xar_indent(Ilvl),
            Sep = (",\n" ++ Pad),
            Seq = (string_join(Assigns, Sep) ++ Sep ++ Bstr),
            case al_truthy(InSeq) of
                true -> {values, Seq, U2};
                false -> {values, ("begin\n" ++ Pad ++ Seq ++ "\n" ++ xar_indent(Lvl) ++ "end"), U2}
            end
    end.

%% bind / mv-let (multiple values via {values, A, B, ...})
xar_erl_bind_vars_loop(Vars, Env, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> {values, lists:reverse(Acc), Env};
        false ->
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(al_car(Vars)),
            {values, Nm, Env1} = xar_erl_alloc_var(Sym, Env),
            xar_erl_bind_vars_loop(al_cdr(Vars), Env1, al_cons(Nm, Acc))
    end.

%% Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples.
xar_erl_render_mvlet(Vars, Prod, Body, Env, Stbl, InSeq, Lvl) ->
    Ilvl = case al_truthy(InSeq) of
        true -> Lvl;
        false -> al_wrap((Lvl + 1))
    end,
    {values, Pstr, U1} = xar_erl_expr(Prod, Env, Stbl, nil, Ilvl),
    Env1 = xar_erl_env_with_used(Env, U1),
    case ((Vars =:= nil orelse Vars =:= []) orelse (not al_truthy(xar_proper_list_p(Vars)))) of
        true ->
            {values, Bstr, U2} = xar_erl_render_body(Body, Env1, Stbl, true, Ilvl),
            Pad = xar_indent(Ilvl),
            Seq = ("_ = " ++ Pstr ++ ",\n" ++ Pad ++ Bstr),
            case al_truthy(InSeq) of
                true -> {values, Seq, U2};
                false -> {values, ("begin\n" ++ Pad ++ Seq ++ "\n" ++ xar_indent(Lvl) ++ "end"), U2}
            end;
        false ->
            {values, Vnames, Env2} = xar_erl_bind_vars_loop(Vars, Env1, nil),
            {values, Bstr_1, U2_1} = xar_erl_render_body(Body, Env2, Stbl, true, Ilvl),
            Pad_1 = xar_indent(Ilvl),
            Lhs = case al_null(al_cdr(Vnames)) of
                true -> al_car(Vnames);
                false -> ("{values, " ++ string_join(Vnames, ", ") ++ "}")
            end,
            Seq_1 = (Lhs ++ " = " ++ Pstr ++ ",\n" ++ Pad_1 ++ Bstr_1),
            case al_truthy(InSeq) of
                true -> {values, Seq_1, U2_1};
                false -> {values, ("begin\n" ++ Pad_1 ++ Seq_1 ++ "\n" ++ xar_indent(Lvl) ++ "end"), U2_1}
            end
    end.

%% if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!)
xar_erl_fmt_branch(Cpad, Head, Bstr, Blvl) ->
    case al_truthy(xar_str_contains_p(Bstr, "\n")) of
        true -> (Cpad ++ Head ++ " ->\n" ++ xar_indent(Blvl) ++ Bstr);
        false -> (Cpad ++ Head ++ " -> " ++ Bstr)
    end.

%% Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position.
xar_erl_render_if(Tst, Thn, Els, Env, Stbl, Lvl) ->
    {values, Cstr, U1} = xar_erl_cond(Tst, Env, Stbl),
    Env1 = xar_erl_env_with_used(Env, U1),
    Clvl = al_wrap((Lvl + 1)),
    Blvl = al_wrap((Lvl + 2)),
    Pad = xar_indent(Lvl),
    Cpad = xar_indent(al_wrap((Lvl + 1))),
    {values, Tstr, U2} = xar_erl_expr(Thn, Env1, Stbl, true, Blvl),
    {values, Estr, U3} = xar_erl_expr(Els, xar_erl_env_with_used(Env1, U2), Stbl, true, Blvl),
    {values, ("case " ++ xar_indent_cont(Cstr, Pad) ++ " of\n" ++ xar_erl_fmt_branch(Cpad, "true", Tstr, Blvl) ++ ";\n" ++ xar_erl_fmt_branch(Cpad, "false", Estr, Blvl) ++ "\n" ++ Pad ++ "end"), U3}.

%% Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults.
xar_erl_render_cond_loop(Clauses, Env, Stbl, Lvl) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, "nil", xar_erl_env_used(Env)};
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_erl_render_cond_loop(Rem, Env, Stbl, Lvl);
                false ->
                    Test = al_car(Cl),
                    Body = al_cdr(Cl),
                    case (((Test =:= true) andalso al_null(maps:get("t", xar_erl_env_rmap(Env), nil))) orelse
                        ((Test =:= 'else') andalso al_null(maps:get("else", xar_erl_env_rmap(Env), nil))) orelse
                        ((is_list(Test) andalso Test =/= []) andalso
                            (al_car(Test) =:= quote) andalso
                            (al_car(al_cdr(Test)) =:= true))) of
                        true -> case (Body =:= nil orelse Body =:= []) of
                            true -> {values, "true", xar_erl_env_used(Env)};
                            false -> xar_erl_render_body(Body, Env, Stbl, true, Lvl)
                        end;
                        false -> case (Body =:= nil orelse Body =:= []) of
                            true -> {values, Ts, U1} = xar_erl_expr(Test, Env, Stbl, nil, 0),
                            {values, Vnm, Env1} = xar_erl_fresh_tmp("AlCond", xar_erl_env_with_used(Env, U1)),
                            {values, RestS, U2} = xar_erl_render_cond_loop(Rem, Env1, Stbl, al_wrap((Lvl + 1))),
                            Pad = xar_indent(Lvl),
                            Cpad = xar_indent(al_wrap((Lvl + 1))),
                            {values, ("case " ++ Ts ++ " of\n" ++ Cpad ++ Vnm ++ " when " ++ Vnm ++ " =/= nil, " ++ Vnm ++ " =/= false -> " ++ Vnm ++ ";\n" ++ Cpad ++ "_ -> " ++ RestS ++ "\n" ++ Pad ++ "end"), U2};
                            false -> {values, Cstr, U1_1} = xar_erl_cond(Test, Env, Stbl),
                            Env1_1 = xar_erl_env_with_used(Env, U1_1),
                            Clvl = al_wrap((Lvl + 1)),
                            Pad_1 = xar_indent(Lvl),
                            Cpad_1 = xar_indent(al_wrap((Lvl + 1))),
                            {values, Bstr, U2_1} = xar_erl_render_body(Body, Env1_1, Stbl, true, Clvl),
                            {values, RestS_1, U3} = xar_erl_render_cond_loop(Rem, xar_erl_env_with_used(Env1_1, U2_1), Stbl, Clvl),
                            {values, ("case " ++ xar_indent_cont(Cstr, Pad_1) ++ " of\n" ++ Cpad_1 ++ "true -> " ++ Bstr ++ ";\n" ++ Cpad_1 ++ "false -> " ++ RestS_1 ++ "\n" ++ Pad_1 ++ "end"), U3}
                        end
                    end
            end
    end.

%% Format an Erlang delimited list or argument list (never emitting a trailing comma) aligned to indent LVL.
% -spec xar_erl_fmt_delim(string(), string(), xar_strlist(), integer(), integer()) -> string().
xar_erl_fmt_delim(Open, Close, Items, Lvl, Limit) ->
    xar_indent_cont(xar_fmt_delim(Open, Close, Items, "    ", nil, Limit), xar_indent(Lvl)).

%% and / or in value position (preserves Alien deciding-operand semantics)
xar_erl_render_andor(Hn, Args, Env, Stbl, Lvl) ->
    N = xar_proper_list_len(Args),
    Pad = xar_indent(Lvl),
    Cpad = xar_indent(al_wrap((Lvl + 1))),
    Bpad = xar_indent(al_wrap((Lvl + 2))),
    case (N =:= 0) of
        true -> {values, case (Hn =:= "and") of
    true -> "true";
    false -> "nil"
end, xar_erl_env_used(Env)};
        false -> case (N =:= 1) of
            true -> xar_erl_expr(al_car(Args), Env, Stbl, nil, Lvl);
            false -> case al_truthy(xar_erl_all_static_bool_p(Args, Env)) of
                true -> {values, Parts, U1} = xar_erl_expr_list(Args, Env, Stbl, nil),
                Op = case (Hn =:= "and") of
                    true -> "andalso";
                    false -> "orelse"
                end,
                {values, xar_indent_cont(xar_fmt_bin_chain(Parts, Op, "    ", 96), Pad), U1};
                false -> case (Hn =:= "and") of
                    true -> {values, Cstr, U1_1} = xar_erl_cond(al_car(Args), Env, Stbl),
                    {values, Rstr, U2} = xar_erl_render_andor(Hn, al_cdr(Args), xar_erl_env_with_used(Env, U1_1), Stbl, al_wrap((Lvl + 2))),
                    Inline = ("case " ++ Cstr ++ " of true -> " ++ Rstr ++ "; false -> nil end"),
                    case ((al_len(Inline) =< 96) andalso (string_find(Inline, "\n", 0) < 0)) of
                        true -> {values, Inline, U2};
                        false -> {values, ("case " ++ xar_indent_cont(Cstr, Pad) ++ " of\n" ++ Cpad ++ "true ->\n" ++ Bpad ++ Rstr ++ ";\n" ++ Cpad ++ "false -> nil\n" ++ Pad ++ "end"), U2}
                    end;
                    false -> {values, Fstr, U1_2} = xar_erl_expr(al_car(Args), Env, Stbl, nil, Lvl),
                    {values, Vnm, Env1} = xar_erl_fresh_tmp("AlOr", xar_erl_env_with_used(Env, U1_2)),
                    {values, Rstr_1, U2_1} = xar_erl_render_andor(Hn, al_cdr(Args), Env1, Stbl, al_wrap((Lvl + 2))),
                    Inline_1 = ("case " ++ Fstr ++ " of " ++ Vnm ++ " when " ++ Vnm ++ " =/= nil, " ++ Vnm ++ " =/= false -> " ++ Vnm ++ "; _ -> " ++ Rstr_1 ++ " end"),
                    case ((al_len(Inline_1) =< 96) andalso (string_find(Inline_1, "\n", 0) < 0)) of
                        true -> {values, Inline_1, U2_1};
                        false -> {values, ("case " ++ Fstr ++ " of\n" ++ Cpad ++ Vnm ++ " when " ++ Vnm ++ " =/= nil, " ++ Vnm ++ " =/= false -> " ++ Vnm ++ ";\n" ++ Cpad ++ "_ ->\n" ++ Bpad ++ Rstr_1 ++ "\n" ++ Pad ++ "end"), U2_1}
                    end
                end
            end
        end
    end.

%% case (Alien multi-key equality dispatch)
xar_erl_case_guard_list(Vnm, Keys, Kw, Acc) ->
    case (not (is_list(Keys) andalso Keys =/= [])) of
        true -> string_join(lists:reverse(Acc), "; ");
        false ->
            xar_erl_case_guard_list(
                Vnm,
                al_cdr(Keys),
                Kw,
                al_cons((Vnm ++ " =:= " ++ xar_erl_render_quote(al_car(Keys), Kw)), Acc)
            )
    end.

%% Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults.
xar_erl_render_case_clauses(Clauses, Env, Stbl, Lvl, HasDef, Acc) ->
    case ((Clauses =:= nil orelse Clauses =:= []) orelse al_truthy(HasDef)) of
        true ->
            Cpad = xar_indent(al_wrap((Lvl + 1))),
            FinalAcc = case al_truthy(HasDef) of
                true -> Acc;
                false -> al_cons((Cpad ++ "_ -> nil"), Acc)
            end,
            {values, lists:reverse(FinalAcc), xar_erl_env_used(Env)};
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_erl_render_case_clauses(Rem, Env, Stbl, Lvl, HasDef, Acc);
                false ->
                    Kpat = al_car(Cl),
                    Body = case al_null(al_cdr(Cl)) of
                        true -> [nil];
                        false -> al_cdr(Cl)
                    end,
                    Cpad_1 = xar_indent(al_wrap((Lvl + 1))),
                    Kw = xar_erl_env_kw(Env),
                    case al_truthy(xar_case_default_p(Kpat)) of
                        true -> {values, Bstr, U1} = xar_erl_render_body(Body, Env, Stbl, true, al_wrap((Lvl + 1))),
                        xar_erl_render_case_clauses(
                            nil,
                            xar_erl_env_with_used(Env, U1),
                            Stbl,
                            Lvl,
                            true,
                            al_cons((Cpad_1 ++ "_ -> " ++ Bstr), Acc)
                        );
                        false -> case al_null(xar_case_keys(Kpat)) of
                            true -> xar_erl_render_case_clauses(Rem, Env, Stbl, Lvl, nil, Acc);
                            false -> Keys = xar_case_keys(Kpat),
                            case al_null(al_cdr(Keys)) of
                                true ->
                                    Klit = xar_erl_render_quote(al_car(Keys), Kw),
                                    {values, Bstr_1, U1_1} = xar_erl_render_body(Body, Env, Stbl, true, al_wrap((Lvl + 1))),
                                    xar_erl_render_case_clauses(
                                        Rem,
                                        xar_erl_env_with_used(Env, U1_1),
                                        Stbl,
                                        Lvl,
                                        nil,
                                        al_cons((Cpad_1 ++ Klit ++ " -> " ++ Bstr_1), Acc)
                                    );
                                false ->
                                    {values, Vnm, Env1} = xar_erl_fresh_tmp("AlCase", Env),
                                    Grd = xar_erl_case_guard_list(Vnm, Keys, Kw, nil),
                                    {values, Bstr_2, U1_2} = xar_erl_render_body(Body, Env1, Stbl, true, al_wrap((Lvl + 1))),
                                    xar_erl_render_case_clauses(
                                        Rem,
                                        xar_erl_env_with_used(Env1, U1_2),
                                        Stbl,
                                        Lvl,
                                        nil,
                                        al_cons((Cpad_1 ++ Vnm ++ " when " ++ Grd ++ " -> " ++ Bstr_2), Acc)
                                    )
                            end
                        end
                    end
            end
    end.

%% Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty.
xar_erl_render_case(Scrut, Clauses, Env, Stbl, Lvl) ->
    {values, Sstr, U1} = xar_erl_expr(Scrut, Env, Stbl, nil, 0),
    Env1 = xar_erl_env_with_used(Env, U1),
    Pad = xar_indent(Lvl),
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, ("begin _ = " ++ Sstr ++ ", nil end"), U1};
        false ->
            {values, Cls, U2} = xar_erl_render_case_clauses(Clauses, Env1, Stbl, Lvl, nil, nil),
            {values, ("case " ++ Sstr ++ " of\n" ++ string_join(Cls, ";\n") ++ "\n" ++ Pad ++ "end"), U2}
    end.

%% match (Alien structural/ADT pattern matching with :when guards and or-patterns)
xar_erl_pat_is_wild_p(Pat, Env, Stbl, IsAdt) ->
    case (Pat =:= '_') of
        true -> true;
        false -> case (Pat =:= 'else') of
            true -> true;
            false -> case (al_truthy(IsAdt) andalso (Pat =:= true)) of
                true -> true;
                false -> case is_atom(Pat) of
                    true -> Nm = al_str(Pat),
                    ((not (Nm =:= "nil")) andalso
                        (not (Nm =:= "t")) andalso
                        (not al_truthy(xar_adt_zero_field_in_p(Pat, Env, Stbl))));
                    false -> nil
                end
            end
        end
    end.

%% Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks.
xar_erl_render_match_alts(Alts, HasG, Guard, Body, RemClauses, Env, Stbl, IsAdt, Lvl, Acc) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> {values, Acc, xar_erl_env_used(Env)};
        false ->
            Pat = al_car(Alts),
            Cpad = xar_indent(al_wrap((Lvl + 1))),
            {values, Pstr, Env1, _Pv} = xar_erl_render_pat(Pat, Env, Stbl, IsAdt, #{}),
            case (not al_truthy(HasG)) of
                true -> {values, Bstr, U2} = xar_erl_render_body(Body, Env1, Stbl, true, al_wrap((Lvl + 1))),
                xar_erl_render_match_alts(
                    al_cdr(Alts),
                    HasG,
                    Guard,
                    Body,
                    RemClauses,
                    xar_erl_env_with_used(Env, U2),
                    Stbl,
                    IsAdt,
                    Lvl,
                    al_cons((Cpad ++ Pstr ++ " -> " ++ Bstr), Acc)
                );
                false -> case al_truthy(xar_erl_guard_safe_p(Guard, Env1)) of
                    true -> {values, Gstr, U2_1} = xar_erl_guard_expr(Guard, Env1, Stbl),
                    {values, Bstr_1, U3} = xar_erl_render_body(Body, xar_erl_env_with_used(Env1, U2_1), Stbl, true, al_wrap((Lvl + 1))),
                    xar_erl_render_match_alts(
                        al_cdr(Alts),
                        HasG,
                        Guard,
                        Body,
                        RemClauses,
                        xar_erl_env_with_used(Env, U3),
                        Stbl,
                        IsAdt,
                        Lvl,
                        al_cons((Cpad ++ Pstr ++ " when " ++ Gstr ++ " -> " ++ Bstr_1), Acc)
                    );
                    false -> {values, Gstr_1, U2_2} = xar_erl_cond(Guard, Env1, Stbl),
                    Env2 = xar_erl_env_with_used(Env1, U2_2),
                    {values, Bstr_2, U3_1} = xar_erl_render_body(Body, Env2, Stbl, true, al_wrap((Lvl + 2))),
                    {values, Vnm, Env3} = xar_erl_fresh_tmp("AlVal", xar_erl_env_with_used(Env, U3_1)),
                    {values, Fstr, U4} = case (RemClauses =:= nil orelse RemClauses =:= []) of
                        true -> {values, "nil", xar_erl_env_used(Env3)};
                        false -> xar_erl_render_match_on_var(Vnm, RemClauses, Env3, Stbl, IsAdt, al_wrap((Lvl + 2)))
                    end,
                    Pbind = case (Pstr =:= "_") of
                        true -> Vnm;
                        false -> (Pstr ++ " = " ++ Vnm)
                    end,
                    Bpad = xar_indent(al_wrap((Lvl + 2))),
                    ClS = (Cpad ++ Pbind ++ " ->\n" ++ Bpad ++ "case " ++ Gstr_1 ++ " of\n" ++ Bpad ++ "    true -> " ++ Bstr_2 ++ ";\n" ++ Bpad ++ "    false -> " ++ Fstr ++ "\n" ++ Bpad ++ "end"),
                    xar_erl_render_match_alts(
                        al_cdr(Alts),
                        HasG,
                        Guard,
                        Body,
                        RemClauses,
                        xar_erl_env_with_used(Env, U4),
                        Stbl,
                        IsAdt,
                        Lvl,
                        al_cons(ClS, Acc)
                    )
                end
            end
    end.

%% Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive.
xar_erl_render_match_clauses(Clauses, Env, Stbl, IsAdt, Lvl, HasWild, Acc) ->
    case ((Clauses =:= nil orelse Clauses =:= []) orelse al_truthy(HasWild)) of
        true ->
            Cpad = xar_indent(al_wrap((Lvl + 1))),
            FinalAcc = case al_truthy(HasWild) of
                true -> Acc;
                false -> al_cons((Cpad ++ "_ -> nil"), Acc)
            end,
            {values, lists:reverse(FinalAcc), xar_erl_env_used(Env)};
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_erl_render_match_clauses(Rem, Env, Stbl, IsAdt, Lvl, HasWild, Acc);
                false ->
                    {values, Pat, HasG, Guard, RawBody} = xar_split_match_clause(Cl),
                    Body = case (RawBody =:= nil orelse RawBody =:= []) of
                        true -> [nil];
                        false -> RawBody
                    end,
                    Alts = xar_erl_expand_or_pat(Pat),
                    WildNow = case (not al_truthy(HasG)) of
                        true ->
                            xar_erl_pat_is_wild_p(Pat, Env, Stbl, IsAdt);
                        false -> nil
                    end,
                    {values, Acc1, U1} = xar_erl_render_match_alts(Alts, HasG, Guard, Body, Rem, Env, Stbl, IsAdt, Lvl, Acc),
                    xar_erl_render_match_clauses(
                        case al_truthy(WildNow) of
                            true -> nil;
                            false -> Rem
                        end,
                        xar_erl_env_with_used(Env, U1),
                        Stbl,
                        IsAdt,
                        Lvl,
                        WildNow,
                        Acc1
                    )
            end
    end.

%% Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false.
xar_erl_render_match_on_var(Vnm, Clauses, Env, Stbl, IsAdt, Lvl) ->
    Pad = xar_indent(Lvl),
    {values, Cls, U1} = xar_erl_render_match_clauses(Clauses, Env, Stbl, IsAdt, Lvl, nil, nil),
    {values, ("case " ++ Vnm ++ " of\n" ++ string_join(Cls, ";\n") ++ "\n" ++ Pad ++ "end"), U1}.

%% Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards.
xar_erl_render_match(Scrut, Clauses, Env, Stbl, Lvl) ->
    {values, Sstr, U1} = xar_erl_expr(Scrut, Env, Stbl, nil, 0),
    Env1 = xar_erl_env_with_used(Env, U1),
    Pad = xar_indent(Lvl),
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, ("begin _ = " ++ Sstr ++ ", nil end"), U1};
        false ->
            IsAdt = xar_match_adt_in_p(Clauses, Env1, Stbl),
            {values, Cls, U2} = xar_erl_render_match_clauses(Clauses, Env1, Stbl, IsAdt, Lvl, nil, nil),
            {values, ("case " ++ Sstr ++ " of\n" ++ string_join(Cls, ";\n") ++ "\n" ++ Pad ++ "end"), U2}
    end.

%% recv-match -> native Erlang `receive ... after ... end`!
xar_erl_find_wild_clause(Clauses, Env, Stbl, IsAdt) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Clauses),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    {values, Pat, HasG, _G, RawBody} = xar_split_match_clause(Cl),
                    case ((not al_truthy(HasG)) andalso al_truthy(xar_erl_pat_is_wild_p(Pat, Env, Stbl, IsAdt))) of
                        true ->
                            case (RawBody =:= nil orelse RawBody =:= []) of
                                true -> [nil];
                                false -> RawBody
                            end;
                        false -> xar_erl_find_wild_clause(al_cdr(Clauses), Env, Stbl, IsAdt)
                    end;
                false -> xar_erl_find_wild_clause(al_cdr(Clauses), Env, Stbl, IsAdt)
            end
    end.

%% Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions.
xar_erl_render_recv_alts(Alts, HasG, Guard, Body, WildBody, Env, Stbl, IsAdt, Lvl, Acc) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> {values, Acc, xar_erl_env_used(Env)};
        false ->
            Pat = al_car(Alts),
            Cpad = xar_indent(al_wrap((Lvl + 1))),
            {values, Pstr, Env1, _Pv} = xar_erl_render_pat(Pat, Env, Stbl, IsAdt, #{}),
            case (not al_truthy(HasG)) of
                true -> {values, Bstr, U2} = xar_erl_render_body(Body, Env1, Stbl, true, al_wrap((Lvl + 1))),
                xar_erl_render_recv_alts(
                    al_cdr(Alts),
                    HasG,
                    Guard,
                    Body,
                    WildBody,
                    xar_erl_env_with_used(Env, U2),
                    Stbl,
                    IsAdt,
                    Lvl,
                    al_cons((Cpad ++ Pstr ++ " -> " ++ Bstr), Acc)
                );
                false -> case al_truthy(xar_erl_guard_safe_p(Guard, Env1)) of
                    true -> {values, Gstr, U2_1} = xar_erl_guard_expr(Guard, Env1, Stbl),
                    {values, Bstr_1, U3} = xar_erl_render_body(Body, xar_erl_env_with_used(Env1, U2_1), Stbl, true, al_wrap((Lvl + 1))),
                    xar_erl_render_recv_alts(
                        al_cdr(Alts),
                        HasG,
                        Guard,
                        Body,
                        WildBody,
                        xar_erl_env_with_used(Env, U3),
                        Stbl,
                        IsAdt,
                        Lvl,
                        al_cons((Cpad ++ Pstr ++ " when " ++ Gstr ++ " -> " ++ Bstr_1), Acc)
                    );
                    false -> {values, Gstr_1, U2_2} = xar_erl_cond(Guard, Env1, Stbl),
                    Env2 = xar_erl_env_with_used(Env1, U2_2),
                    {values, Bstr_2, U3_1} = xar_erl_render_body(Body, Env2, Stbl, true, al_wrap((Lvl + 2))),
                    {values, Fstr, U4} = case (not (WildBody =:= nil orelse WildBody =:= [])) of
                        true -> xar_erl_render_body(WildBody, xar_erl_env_with_used(Env, U3_1), Stbl, true, al_wrap((Lvl + 2)));
                        false -> {values, "error(invalid_message)", U3_1}
                    end,
                    Bpad = xar_indent(al_wrap((Lvl + 2))),
                    ClS = (Cpad ++ Pstr ++ " ->\n" ++ Bpad ++ "case " ++ Gstr_1 ++ " of\n" ++ Bpad ++ "    true -> " ++ Bstr_2 ++ ";\n" ++ Bpad ++ "    false -> " ++ Fstr ++ "\n" ++ Bpad ++ "end"),
                    xar_erl_render_recv_alts(
                        al_cdr(Alts),
                        HasG,
                        Guard,
                        Body,
                        WildBody,
                        xar_erl_env_with_used(Env, U4),
                        Stbl,
                        IsAdt,
                        Lvl,
                        al_cons(ClS, Acc)
                    )
                end
            end
    end.

%% Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms.
xar_erl_render_recv_clauses(Clauses, WildBody, Env, Stbl, IsAdt, Lvl, Acc) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, lists:reverse(Acc), xar_erl_env_used(Env)};
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xar_erl_render_recv_clauses(Rem, WildBody, Env, Stbl, IsAdt, Lvl, Acc);
                false ->
                    {values, Pat, HasG, Guard, RawBody} = xar_split_match_clause(Cl),
                    Body = case (RawBody =:= nil orelse RawBody =:= []) of
                        true -> [nil];
                        false -> RawBody
                    end,
                    Alts = xar_erl_expand_or_pat(Pat),
                    {values, Acc1, U1} = xar_erl_render_recv_alts(Alts, HasG, Guard, Body, WildBody, Env, Stbl, IsAdt, Lvl, Acc),
                    xar_erl_render_recv_clauses(Rem, WildBody, xar_erl_env_with_used(Env, U1), Stbl, IsAdt, Lvl, Acc1)
            end
    end.

%% Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block.
xar_erl_render_recv_match(Args, Env, Stbl, Lvl) ->
    {values, Pcls, HasAfter, ToE, Abody} = xar_split_recv_clauses(Args, nil),
    case ((Pcls =:= nil orelse Pcls =:= []) andalso (not al_truthy(HasAfter))) of
        true -> {values, "nil", xar_erl_env_used(Env)};
        false ->
            IsAdt = xar_match_adt_in_p(Pcls, Env, Stbl),
            WildBody = xar_erl_find_wild_clause(Pcls, Env, Stbl, IsAdt),
            Pad = xar_indent(Lvl),
            Cpad = xar_indent(al_wrap((Lvl + 1))),
            {values, Cls, U1} = xar_erl_render_recv_clauses(Pcls, WildBody, Env, Stbl, IsAdt, Lvl, nil),
            Env1 = xar_erl_env_with_used(Env, U1),
            Pstr = case (Cls =:= nil orelse Cls =:= []) of
                true -> "";
                false -> ("\n" ++ string_join(Cls, ";\n"))
            end,
            case (not al_truthy(HasAfter)) of
                true -> {values, ("receive" ++ Pstr ++ "\n" ++ Pad ++ "end"), U1};
                false ->
                    {values, Tstr, U2} = xar_erl_expr(ToE, Env1, Stbl, nil, 0),
                    {values, Astr, U3} = xar_erl_render_body(Abody, xar_erl_env_with_used(Env1, U2), Stbl, true, al_wrap((Lvl + 1))),
                    {values, ("receive" ++ Pstr ++ "\n" ++ Pad ++ "after " ++ Tstr ++ " ->\n" ++ Cpad ++ Astr ++ "\n" ++ Pad ++ "end"), U3}
            end
    end.

%% Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal.
% -spec xar_erl_map_pairs(xar_strlist(), xar_strlist()) -> xar_strlist().
xar_erl_map_pairs(Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Vals),
            V = al_list_head_or(al_cdr(Vals), "nil"),
            Rem = case al_pairp(al_cdr(Vals)) of
                true -> al_cdr(al_cdr(Vals));
                false -> nil
            end,
            xar_erl_map_pairs(Rem, al_cons((K ++ " => " ++ V), Acc))
    end.

%% Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly.
xar_erl_render_spawn(Args, Env, Stbl) ->
    N = xar_proper_list_len(Args),
    case (N =:= 0) of
        true -> {values, "spawn(fun() -> nil end)", xar_erl_env_used(Env)};
        false -> case (N =:= 1) of
            true -> FnE = al_car(Args),
            case (is_atom(FnE) andalso al_null(maps:get(al_str(FnE), xar_erl_env_rmap(Env), nil))) of
                true -> {values, ("spawn(fun() -> " ++ xar_erl_resolve_call_target(al_str(FnE), Env, Stbl) ++ "() end)"), xar_erl_env_used(Env)};
                false ->
                    {values, Fs, U1} = xar_erl_expr(FnE, Env, Stbl, nil, 0),
                    {values, ("spawn(fun() -> (" ++ Fs ++ ")() end)"), U1}
            end;
            false -> FnE_1 = al_car(Args),
            Alst = al_car(al_cdr(Args)),
            case ((is_list(Alst) andalso Alst =/= []) andalso
                is_atom(al_car(Alst)) andalso
                (al_car(Alst) =:= list) andalso
                al_truthy(xar_proper_list_p(al_cdr(Alst)))) of
                true ->
                    {values, Avals, U1_1} = xar_erl_expr_list(al_cdr(Alst), Env, Stbl, nil),
                    case (is_atom(FnE_1) andalso al_null(maps:get(al_str(FnE_1), xar_erl_env_rmap(Env), nil))) of
                        true -> {values, ("spawn(fun() -> " ++ xar_erl_resolve_call_target(al_str(FnE_1), Env, Stbl) ++ "(" ++ string_join(Avals, ", ") ++ ") end)"), U1_1};
                        false ->
                            {values, Fs_1, U2} = xar_erl_expr(FnE_1, xar_erl_env_with_used(Env, U1_1), Stbl, nil, 0),
                            {values, ("spawn(fun() -> (" ++ Fs_1 ++ ")(" ++ string_join(Avals, ", ") ++ ") end)"), U2}
                    end;
                false ->
                    {values, Fs_2, U1_2} = xar_erl_expr(FnE_1, Env, Stbl, nil, 0),
                    {values, As, U2_1} = xar_erl_expr(Alst, xar_erl_env_with_used(Env, U1_2), Stbl, nil, 0),
                    {values, ("spawn(fun() -> al_apply(" ++ Fs_2 ++ ", " ++ As ++ ") end)"), U2_1}
            end
        end
    end.

%% Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars.
xar_erl_expr(Expr, Env, Stbl, InSeq, Lvl) ->
    Kw = xar_erl_env_kw(Env),
    U = xar_erl_env_used(Env),
    case (Expr =:= nil orelse Expr =:= []) of
        true -> {values, "nil", U};
        false -> case ((Expr =:= true) andalso al_null(maps:get("t", xar_erl_env_rmap(Env), nil))) of
            true -> {values, "true", U};
            false -> case is_number(Expr) of
                true -> {values, al_str(Expr), U};
                false -> case is_float(Expr) of
                    true -> {values, xar_erl_f64_lit(Expr), U};
                    false -> case is_list(Expr) of
                        true -> {values, xar_erl_escape_str(Expr), U};
                        false -> case is_atom(Expr) of
                            true -> Raw = al_str(Expr),
                            Lhit = maps:get(Raw, xar_erl_env_rmap(Env), nil),
                            case (not (Lhit =:= nil orelse Lhit =:= [])) of
                                true -> {values, Lhit, U};
                                false -> case (Raw =:= "nil") of
                                    true -> {values, "nil", U};
                                    false -> case (Raw =:= "t") of
                                        true -> {values, "true", U};
                                        false -> case al_truthy(xar_adt_zero_field_in_p(Expr, Env, Stbl)) of
                                            true -> {values, _Ak, _Bk, Vmem, _Tm} = xar_resolve_adt_var(Raw, Env, Stbl),
                                            {values, ("{" ++ xar_erl_adt_tag(Vmem, Kw) ++ "}"), U};
                                            false -> case (not al_null(xar_erl_lookup_var_def(Raw, Env))) of
                                                true -> {values, (xar_erl_lookup_var_def(Raw, Env) ++ "()"), U};
                                                false -> case (not al_null(xar_erl_lookup_fun_entry(Raw, Env, Stbl))) of
                                                    true -> Fe = xar_erl_lookup_fun_entry(Raw, Env, Stbl),
                                                    {values, ("fun " ++ al_car(Fe) ++ "/" ++ al_str(al_cdr(Fe))), U};
                                                    false -> {values, xar_erl_atom_lit(Raw, Kw), U}
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> case (not (is_list(Expr) andalso Expr =/= [])) of
                                true -> {values, xar_erl_escape_str(format_sexp(Expr)), U};
                                false -> case (not is_atom(al_car(Expr))) of
                                    true -> {values, Fs, U1} = xar_erl_expr(al_car(Expr), Env, Stbl, nil, 0),
                                    {values, Avals, U2} = xar_erl_expr_list(al_cdr(Expr), xar_erl_env_with_used(Env, U1), Stbl, nil),
                                    {values, ("(" ++ Fs ++ ")(" ++ string_join(Avals, ", ") ++ ")"), U2};
                                    false -> xar_erl_call_expr(Expr, Env, Stbl, InSeq, Lvl)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls.
xar_erl_call_expr(Expr, Env, Stbl, InSeq, Lvl) ->
    Hd = al_car(Expr),
    Args = al_cdr(Expr),
    Hn = al_str(Hd),
    N = xar_proper_list_len(Args),
    Kw = xar_erl_env_kw(Env),
    U = xar_erl_env_used(Env),
    Lhit = maps:get(Hn, xar_erl_env_rmap(Env), nil),
    case ((not al_truthy(xar_special_head_p(Hn))) andalso (not (Lhit =:= nil orelse Lhit =:= []))) of
        true -> {values, Avals0, U1} = xar_erl_expr_list(Args, Env, Stbl, nil),
        Avals = xar_erl_pack_rest_args(Avals0, xar_lamvar_call_k(Hd, Stbl)),
        {values, (Lhit ++ "(" ++ string_join(Avals, ", ") ++ ")"), U1};
        false -> case (Hn =:= "quote") of
            true -> {values, case (is_list(Args) andalso Args =/= []) of
    true -> xar_indent_cont(xar_erl_render_quote(al_car(Args), Kw), xar_indent(Lvl));
    false -> "nil"
end, U};
            false -> case (Hn =:= "quasiquote") of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> xar_erl_render_qq(al_car(Args), Env, Stbl);
                    false -> {values, "nil", U}
                end;
                false -> case (Hn =:= "__xa_vec_lit") of
                    true -> {values, Avals_1, U1_1} = xar_erl_expr_list(Args, Env, Stbl, nil),
                    {values, xar_erl_fmt_delim("al_vec([", "])", Avals_1, Lvl, 100), U1_1};
                    false -> case (Hn =:= "->>") of
                        true -> xar_erl_expr(xar_desugar_thread(Args, Env), Env, Stbl, InSeq, Lvl);
                        false -> case (Hn =:= "if") of
                            true -> case (N < 2) of
                                true -> {values, "nil", U};
                                false ->
                                    xar_erl_render_if(
                                        al_car(Args),
                                        al_car(al_cdr(Args)),
                                        case (N >= 3) of
                                            true -> al_car(al_cdr(al_cdr(Args)));
                                            false -> nil
                                        end,
                                        Env,
                                        Stbl,
                                        Lvl
                                    )
                            end;
                            false -> case (Hn =:= "cond") of
                                true -> xar_erl_render_cond_loop(Args, Env, Stbl, Lvl);
                                false -> case al_truthy(xar_str_eq2(Hn, "and", "or")) of
                                    true -> xar_erl_render_andor(Hn, Args, Env, Stbl, Lvl);
                                    false -> case ((Hn =:= "not") andalso (N =:= 1)) of
                                        true -> {values, S, U1_2} = xar_erl_cond(al_car(Args), Env, Stbl),
                                        {values, ("(not " ++ S ++ ")"), U1_2};
                                        false -> case al_truthy(xar_str_eq2(Hn, "let", "par-let")) of
                                            true -> case (not (is_list(Args) andalso Args =/= [])) of
                                                true -> {values, "nil", U};
                                                false ->
                                                    xar_erl_render_let(
                                                        al_car(Args),
                                                        case al_null(al_cdr(Args)) of
                                                            true -> [nil];
                                                            false -> al_cdr(Args)
                                                        end,
                                                        (Hn =:= "par-let"),
                                                        Env,
                                                        Stbl,
                                                        InSeq,
                                                        Lvl
                                                    )
                                            end;
                                            false -> case (Hn =:= "let*") of
                                                true -> case (not (is_list(Args) andalso Args =/= [])) of
                                                    true -> {values, "nil", U};
                                                    false ->
                                                        xar_erl_render_letstar(
                                                            al_car(Args),
                                                            case al_null(al_cdr(Args)) of
                                                                true -> [nil];
                                                                false -> al_cdr(Args)
                                                            end,
                                                            Env,
                                                            Stbl,
                                                            InSeq,
                                                            Lvl
                                                        )
                                                end;
                                                false -> case al_truthy(xar_str_eq2(Hn, "bind", "mv-let")) of
                                                    true -> case (N < 2) of
                                                        true -> {values, "nil", U};
                                                        false ->
                                                            xar_erl_render_mvlet(
                                                                al_car(Args),
                                                                al_car(al_cdr(Args)),
                                                                case al_null(al_cdr(al_cdr(Args))) of
                                                                    true -> [nil];
                                                                    false -> al_cdr(al_cdr(Args))
                                                                end,
                                                                Env,
                                                                Stbl,
                                                                InSeq,
                                                                Lvl
                                                            )
                                                    end;
                                                    false -> case (Hn =:= "progn") of
                                                        true -> xar_erl_render_body(Args, Env, Stbl, InSeq, Lvl);
                                                        false -> case (Hn =:= "with-arena") of
                                                            true -> Ilvl = case al_truthy(InSeq) of
                                                                true -> Lvl;
                                                                false -> al_wrap((Lvl + 1))
                                                            end,
                                                            {values, Bstr, U1_3} = xar_erl_render_body(Args, Env, Stbl, true, Ilvl),
                                                            case al_truthy(InSeq) of
                                                                true -> {values, ("% with-arena\n" ++ xar_indent(Ilvl) ++ Bstr), U1_3};
                                                                false -> {values, ("begin\n" ++ xar_indent(Ilvl) ++ "% with-arena\n" ++ xar_indent(Ilvl) ++ Bstr ++ "\n" ++ xar_indent(Lvl) ++ "end"), U1_3}
                                                            end;
                                                            false -> case (Hn =:= "case") of
                                                                true -> case (not (is_list(Args) andalso Args =/= [])) of
                                                                    true -> {values, "nil", U};
                                                                    false -> xar_erl_render_case(al_car(Args), al_cdr(Args), Env, Stbl, Lvl)
                                                                end;
                                                                false -> case (Hn =:= "match") of
                                                                    true -> case (not (is_list(Args) andalso Args =/= [])) of
                                                                        true -> {values, "nil", U};
                                                                        false -> xar_erl_render_match(al_car(Args), al_cdr(Args), Env, Stbl, Lvl)
                                                                    end;
                                                                    false -> case ((Hn =:= "self") andalso (N =:= 0)) of
                                                                        true -> {values, "self()", U};
                                                                        false -> case (Hn =:= "spawn") of
                                                                            true -> xar_erl_render_spawn(Args, Env, Stbl);
                                                                            false -> case ((Hn =:= "monitor") andalso (N =:= 1)) of
                                                                                true -> {values, P, U1_4} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                {values, ("erlang:monitor(process, " ++ P ++ ")"), U1_4};
                                                                                false -> case ((Hn =:= "demonitor") andalso (N =:= 1)) of
                                                                                    true -> {values, R, U1_5} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                    {values, ("erlang:demonitor(" ++ R ++ ")"), U1_5};
                                                                                    false -> case ((Hn =:= "send") andalso (N =:= 2)) of
                                                                                        true -> {values, P_1, U1_6} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                        {values, M, U2} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_6), Stbl, nil, 0),
                                                                                        {values, ("(" ++ P_1 ++ " ! " ++ M ++ ")"), U2};
                                                                                        false -> case ((Hn =:= "recv") andalso (N =:= 0)) of
                                                                                            true -> {values, Mv, Env1} = xar_erl_fresh_tmp("AlMsg", Env),
                                                                                            {values, ("receive " ++ Mv ++ " -> " ++ Mv ++ " end"), xar_erl_env_used(Env1)};
                                                                                            false -> case ((Hn =:= "recv-timeout") andalso (N =:= 1)) of
                                                                                                true -> {values, Ms, U1_7} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                {values, Mv_1, Env1_1} = xar_erl_fresh_tmp("AlMsg", xar_erl_env_with_used(Env, U1_7)),
                                                                                                {values, ("receive " ++ Mv_1 ++ " -> " ++ Mv_1 ++ " after " ++ Ms ++ " -> nil end"), xar_erl_env_used(Env1_1)};
                                                                                                false -> case (Hn =:= "recv-match") of
                                                                                                    true -> xar_erl_render_recv_match(Args, Env, Stbl, Lvl);
                                                                                                    false -> case (Hn =:= "lambda") of
                                                                                                        true -> Params = case (is_list(Args) andalso Args =/= []) of
                                                                                                            true -> al_car(Args);
                                                                                                            false -> nil
                                                                                                        end,
                                                                                                        Rest = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                                                            true -> al_cdr(Args);
                                                                                                            false -> [nil]
                                                                                                        end,
                                                                                                        {values, _HasRet, _RetTy, Body} = xar_split_defun_body(Rest),
                                                                                                        {values, Pnames, _Pt, _Pr, _Pu, Env1_2} = xar_erl_bind_params_ex(Params, nil, Env, Stbl, nil, nil, nil, nil),
                                                                                                        {values, Bstr_1, U1_8} = xar_erl_render_body(Body, Env1_2, Stbl, true, al_wrap((Lvl + 1))),
                                                                                                        {values, ("fun(" ++ string_join(Pnames, ", ") ++ ") -> " ++ Bstr_1 ++ " end"), U1_8};
                                                                                                        false -> case ((Hn =:= "funcall") andalso (N >= 1)) of
                                                                                                            true -> {values, Fs, U1_9} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                            {values, Avals0_1, U2_1} = xar_erl_expr_list(al_cdr(Args), xar_erl_env_with_used(Env, U1_9), Stbl, nil),
                                                                                                            Fcall = case (is_atom(al_car(Args)) andalso
                                                                                                                (not al_null(maps:get(al_str(al_car(Args)), xar_erl_env_rmap(Env), nil)))) of
                                                                                                                true -> Fs;
                                                                                                                false -> ("(" ++ Fs ++ ")")
                                                                                                            end,
                                                                                                            Avals_2 = xar_erl_pack_rest_args(Avals0_1, xar_lamvar_call_k(al_car(Args), Stbl)),
                                                                                                            {values, (Fcall ++ "(" ++ string_join(Avals_2, ", ") ++ ")"), U2_1};
                                                                                                            false -> case ((Hn =:= "apply") andalso (N =:= 2)) of
                                                                                                                true -> {values, Fs_1, U1_10} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                {values, As, U2_2} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_10), Stbl, nil, 0),
                                                                                                                {values, ("al_apply(" ++ Fs_1 ++ ", " ++ As ++ ")"), U2_2};
                                                                                                                false -> case (Hn =:= "values") of
                                                                                                                    true -> {values, Avals_3, U1_11} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                    case (Avals_3 =:= nil orelse Avals_3 =:= []) of
                                                                                                                        true -> {values, "{values}", U1_11};
                                                                                                                        false -> case al_null(al_cdr(Avals_3)) of
                                                                                                                            true -> {values, al_car(Avals_3), U1_11};
                                                                                                                            false -> {values, ("{values, " ++ string_join(Avals_3, ", ") ++ "}"), U1_11}
                                                                                                                        end
                                                                                                                    end;
                                                                                                                    false -> case (Hn =:= "error") of
                                                                                                                        true -> {values, Avals_4, U1_12} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                        case (Avals_4 =:= nil orelse Avals_4 =:= []) of
                                                                                                                            true -> {values, "error(alien_error)", U1_12};
                                                                                                                            false -> case al_null(al_cdr(Avals_4)) of
                                                                                                                                true -> {values, ("error(" ++ al_car(Avals_4) ++ ")"), U1_12};
                                                                                                                                false -> {values, ("error({" ++ string_join(Avals_4, ", ") ++ "})"), U1_12}
                                                                                                                            end
                                                                                                                        end;
                                                                                                                        false -> case (Hn =:= "catch-return") of
                                                                                                                            true -> Cbody = case (Args =:= nil orelse Args =:= []) of
                                                                                                                                true -> [nil];
                                                                                                                                false -> Args
                                                                                                                            end,
                                                                                                                            {values, Bstr_2, U1_13} = xar_erl_render_body(Cbody, Env, Stbl, true, al_wrap((Lvl + 1))),
                                                                                                                            {values, Rv, Env1_3} = xar_erl_fresh_tmp("AlRv", xar_erl_env_with_used(Env, U1_13)),
                                                                                                                            Pad = xar_indent(Lvl),
                                                                                                                            Cpad = xar_indent(al_wrap((Lvl + 1))),
                                                                                                                            {values, ("try\n" ++ Cpad ++ Bstr_2 ++ "\n" ++ Pad ++ "catch\n" ++ Cpad ++ "throw:{al_return, " ++ Rv ++ "} -> " ++ Rv ++ "\n" ++ Pad ++ "end"), xar_erl_env_used(Env1_3)};
                                                                                                                            false -> case (Hn =:= "return-val") of
                                                                                                                                true -> {values, Vstr, U1_14} = case (Args =:= nil orelse Args =:= []) of
                                                                                                                                    true -> {values, "nil", U};
                                                                                                                                    false -> xar_erl_expr(al_car(Args), Env, Stbl, nil, 0)
                                                                                                                                end,
                                                                                                                                {values, ("throw({al_return, " ++ Vstr ++ "})"), U1_14};
                                                                                                                                false -> case ((Hn =:= "future") andalso (N >= 1)) of
                                                                                                                                    true -> {values, Bstr_3, U1_15} = xar_erl_render_body(Args, Env, Stbl, true, al_wrap((Lvl + 1))),
                                                                                                                                    {values, ("al_future(fun() -> " ++ Bstr_3 ++ " end)"), U1_15};
                                                                                                                                    false -> case ((Hn =:= "force") andalso (N =:= 1)) of
                                                                                                                                        true -> {values, Fs_2, U1_16} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                        {values, ("al_force(" ++ Fs_2 ++ ")"), U1_16};
                                                                                                                                        false -> case ((Hn =:= "futurep") andalso (N =:= 1)) of
                                                                                                                                            true -> {values, Xs, U1_17} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                            case al_truthy(xar_atom_expr_p(al_car(Args))) of
                                                                                                                                                true -> {values, ("(is_tuple(" ++ Xs ++ ") andalso element(1, " ++ Xs ++ ") =:= al_future)"), U1_17};
                                                                                                                                                false -> {values, ("al_futurep(" ++ Xs ++ ")"), U1_17}
                                                                                                                                            end;
                                                                                                                                            false -> case ((Hn =:= "xa-try") andalso (N =:= 1)) of
                                                                                                                                                true -> {values, Ts, U1_18} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                {values, ("al_try(" ++ Ts ++ ")"), U1_18};
                                                                                                                                                false -> case ((Hn =:= "setq") andalso (N =:= 2) andalso is_atom(al_car(Args))) of
                                                                                                                                                    true -> Katom = xar_erl_atom_lit(al_str(al_car(Args)), Kw),
                                                                                                                                                    {values, Vs, U1_19} = xar_erl_expr(al_car(al_cdr(Args)), Env, Stbl, nil, 0),
                                                                                                                                                    {values, Tv, Env1_4} = xar_erl_fresh_tmp("AlSet", xar_erl_env_with_used(Env, U1_19)),
                                                                                                                                                    {values, ("begin " ++ Tv ++ " = " ++ Vs ++ ", _ = put(" ++ Katom ++ ", " ++ Tv ++ "), " ++ Tv ++ " end"), xar_erl_env_used(Env1_4)};
                                                                                                                                                    false -> case ((Hn =:= "while") andalso (N >= 1)) of
                                                                                                                                                        true -> {values, Cs, U1_20} = xar_erl_cond(al_car(Args), Env, Stbl),
                                                                                                                                                        {values, Bs, U2_3} = xar_erl_render_body(
                                                                                                                                                            case al_null(al_cdr(Args)) of
                                                                                                                                                                true -> [nil];
                                                                                                                                                                false -> al_cdr(Args)
                                                                                                                                                            end,
                                                                                                                                                            xar_erl_env_with_used(Env, U1_20),
                                                                                                                                                            Stbl,
                                                                                                                                                            true,
                                                                                                                                                            al_wrap((Lvl + 1))
                                                                                                                                                        ),
                                                                                                                                                        {values, ("al_while(fun() -> " ++ Cs ++ " end, fun() -> " ++ Bs ++ " end)"), U2_3};
                                                                                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "/", "fx/")) andalso (N >= 2)) of
                                                                                                                                                            true -> {values, Avals_5, U1_21} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                            Res = xar_render_helper_fold("al_div", al_cdr(Avals_5), al_car(Avals_5)),
                                                                                                                                                            {values, case (Hn =:= "fx/") of
    true -> ("al_wrap(" ++ Res ++ ")");
    false -> Res
end, U1_21};
                                                                                                                                                            false -> case (al_truthy(xar_str_eq2(Hn, "mod", "fxmod")) andalso (N >= 2)) of
                                                                                                                                                                true -> {values, Avals_6, U1_22} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                {values, xar_render_helper_fold("al_mod", al_cdr(Avals_6), al_car(Avals_6)), U1_22};
                                                                                                                                                                false -> case (not al_null(xar_erl_infix_op(Hn))) of
                                                                                                                                                                    true -> Op = xar_erl_infix_op(Hn),
                                                                                                                                                                    Wrap = xar_fx_wrap_op_p(Hn),
                                                                                                                                                                    case (N =:= 0) of
                                                                                                                                                                        true -> case ((Hn =:= "+") orelse (Hn =:= "fx+") orelse (Hn =:= "f64+")) of
                                                                                                                                                                            true -> {values, "0", U};
                                                                                                                                                                            false -> case ((Hn =:= "*") orelse (Hn =:= "fx*") orelse (Hn =:= "f64*")) of
                                                                                                                                                                                true -> {values, "1", U};
                                                                                                                                                                                false -> {values, "0", U}
                                                                                                                                                                            end
                                                                                                                                                                        end;
                                                                                                                                                                        false -> case (N =:= 1) of
                                                                                                                                                                            true -> {values, A0, U1_23} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                            case ((Hn =:= "-") orelse (Hn =:= "fx-") orelse (Hn =:= "f64-")) of
                                                                                                                                                                                true -> R_1 = ("(-" ++ xar_wrap_recv(A0) ++ ")"),
                                                                                                                                                                                {values, case al_truthy(Wrap) of
    true -> ("al_wrap(" ++ R_1 ++ ")");
    false -> R_1
end, U1_23};
                                                                                                                                                                                false -> {values, A0, U1_23}
                                                                                                                                                                            end;
                                                                                                                                                                            false -> case (al_truthy(xar_str_eq2(Hn, "fxshl", "fxshr")) andalso (N =:= 2)) of
                                                                                                                                                                                true -> {values, A0_1, U1_24} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                A1Ast = al_car(al_cdr(Args)),
                                                                                                                                                                                {values, A1, U2_4} = xar_erl_expr(A1Ast, xar_erl_env_with_used(Env, U1_24), Stbl, nil, 0),
                                                                                                                                                                                Rhs = case (is_number(A1Ast) andalso (A1Ast >= 0) andalso (A1Ast =< 63)) of
                                                                                                                                                                                    true -> A1;
                                                                                                                                                                                    false -> ("(" ++ A1 ++ " band 63)")
                                                                                                                                                                                end,
                                                                                                                                                                                R_2 = ("(" ++ A0_1 ++ " " ++ Op ++ " " ++ Rhs ++ ")"),
                                                                                                                                                                                {values, case al_truthy(Wrap) of
    true -> ("al_wrap(" ++ R_2 ++ ")");
    false -> R_2
end, U2_4};
                                                                                                                                                                                false -> {values, Avals_7, U1_25} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                R_3 = xar_erl_fold_bin(Op, al_cdr(Avals_7), al_car(Avals_7)),
                                                                                                                                                                                {values, case al_truthy(Wrap) of
    true -> ("al_wrap(" ++ R_3 ++ ")");
    false -> R_3
end, U1_25}
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end;
                                                                                                                                                                    false -> case (not al_null(xar_erl_cmp_op(Hn))) of
                                                                                                                                                                        true -> Op_1 = xar_erl_cmp_op(Hn),
                                                                                                                                                                        case (N < 2) of
                                                                                                                                                                            true -> {values, "true", U};
                                                                                                                                                                            false ->
                                                                                                                                                                                {values, Avals_8, U1_26} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                {values, xar_erl_fold_cmp(Op_1, Avals_8, nil), U1_26}
                                                                                                                                                                        end;
                                                                                                                                                                        false -> case ((Hn =:= "null") andalso (N =:= 1)) of
                                                                                                                                                                            true -> {values, A0_2, U1_27} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                            case al_truthy(xar_atom_expr_p(al_car(Args))) of
                                                                                                                                                                                true -> {values, ("(" ++ A0_2 ++ " =:= nil orelse " ++ A0_2 ++ " =:= [])"), U1_27};
                                                                                                                                                                                false -> {values, ("al_null(" ++ A0_2 ++ ")"), U1_27}
                                                                                                                                                                            end;
                                                                                                                                                                            false -> case ((Hn =:= "pairp") andalso (N =:= 1)) of
                                                                                                                                                                                true -> {values, A0_3, U1_28} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                case al_truthy(xar_atom_expr_p(al_car(Args))) of
                                                                                                                                                                                    true -> {values, ("(is_list(" ++ A0_3 ++ ") andalso " ++ A0_3 ++ " =/= [])"), U1_28};
                                                                                                                                                                                    false -> {values, ("al_pairp(" ++ A0_3 ++ ")"), U1_28}
                                                                                                                                                                                end;
                                                                                                                                                                                false -> case ((Hn =:= "numberp") andalso (N =:= 1)) of
                                                                                                                                                                                    true -> {values, A0_4, U1_29} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                    {values, ("is_number(" ++ A0_4 ++ ")"), U1_29};
                                                                                                                                                                                    false -> case ((Hn =:= "f64p") andalso (N =:= 1)) of
                                                                                                                                                                                        true -> {values, A0_5, U1_30} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                        {values, ("is_float(" ++ A0_5 ++ ")"), U1_30};
                                                                                                                                                                                        false -> case ((Hn =:= "symbolp") andalso (N =:= 1)) of
                                                                                                                                                                                            true -> {values, A0_6, U1_31} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                            {values, ("is_atom(" ++ A0_6 ++ ")"), U1_31};
                                                                                                                                                                                            false -> case ((Hn =:= "stringp") andalso (N =:= 1)) of
                                                                                                                                                                                                true -> {values, A0_7, U1_32} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                {values, ("is_list(" ++ A0_7 ++ ")"), U1_32};
                                                                                                                                                                                                false -> case ((Hn =:= "mapp") andalso (N =:= 1)) of
                                                                                                                                                                                                    true -> {values, A0_8, U1_33} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                    {values, ("is_map(" ++ A0_8 ++ ")"), U1_33};
                                                                                                                                                                                                    false -> case ((Hn =:= "pidp") andalso (N =:= 1)) of
                                                                                                                                                                                                        true -> {values, A0_9, U1_34} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                        {values, ("is_pid(" ++ A0_9 ++ ")"), U1_34};
                                                                                                                                                                                                        false -> case ((Hn =:= "pvecp") andalso (N =:= 1)) of
                                                                                                                                                                                                            true -> {values, A0_10, U1_35} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                            {values, ("al_vecp(" ++ A0_10 ++ ")"), U1_35};
                                                                                                                                                                                                            false -> case (((Hn =:= "vecp") orelse
                                                                                                                                                                                                                    (Hn =:= "i64-vecp") orelse
                                                                                                                                                                                                                    (Hn =:= "f64-vecp") orelse
                                                                                                                                                                                                                    (Hn =:= "f32-vecp") orelse
                                                                                                                                                                                                                    (Hn =:= "i32-vecp") orelse
                                                                                                                                                                                                                    (Hn =:= "u8-vecp")) andalso
                                                                                                                                                                                                                (N =:= 1)) of
                                                                                                                                                                                                                true -> {values, A0_11, U1_36} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                case al_truthy(xar_atom_expr_p(al_car(Args))) of
                                                                                                                                                                                                                    true -> {values, ("(is_tuple(" ++ A0_11 ++ ") andalso element(1, " ++ A0_11 ++ ") =:= al_vec)"), U1_36};
                                                                                                                                                                                                                    false -> {values, ("al_vecp(" ++ A0_11 ++ ")"), U1_36}
                                                                                                                                                                                                                end;
                                                                                                                                                                                                                false -> case ((Hn =:= "cons") andalso (N =:= 2)) of
                                                                                                                                                                                                                    true -> {values, H, U1_37} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                    TlAst = al_car(al_cdr(Args)),
                                                                                                                                                                                                                    case ((TlAst =:= nil orelse TlAst =:= []) orelse
                                                                                                                                                                                                                        ((is_list(TlAst) andalso TlAst =/= []) andalso
                                                                                                                                                                                                                            is_atom(al_car(TlAst)) andalso
                                                                                                                                                                                                                            (al_car(TlAst) =:= quote) andalso
                                                                                                                                                                                                                            al_null(al_car(al_cdr(TlAst))))) of
                                                                                                                                                                                                                        true -> {values, ("[" ++ H ++ "]"), U1_37};
                                                                                                                                                                                                                        false -> case ((is_list(TlAst) andalso TlAst =/= []) andalso
                                                                                                                                                                                                                            is_atom(al_car(TlAst)) andalso
                                                                                                                                                                                                                            al_truthy(xar_str_eq2(al_str(al_car(TlAst)), "list", "cons"))) of
                                                                                                                                                                                                                            true -> {values, Tl, U2_5} = xar_erl_expr(TlAst, xar_erl_env_with_used(Env, U1_37), Stbl, nil, 0),
                                                                                                                                                                                                                            {values, ("[" ++ H ++ " | " ++ Tl ++ "]"), U2_5};
                                                                                                                                                                                                                            false -> {values, Tl_1, U2_6} = xar_erl_expr(TlAst, xar_erl_env_with_used(Env, U1_37), Stbl, nil, 0),
                                                                                                                                                                                                                            {values, ("al_cons(" ++ H ++ ", " ++ Tl_1 ++ ")"), U2_6}
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                    false -> case ((Hn =:= "car") andalso (N =:= 1)) of
                                                                                                                                                                                                                        true -> {values, A0_12, U1_38} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                        {values, ("al_car(" ++ A0_12 ++ ")"), U1_38};
                                                                                                                                                                                                                        false -> case ((Hn =:= "cdr") andalso (N =:= 1)) of
                                                                                                                                                                                                                            true -> {values, A0_13, U1_39} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                            {values, ("al_cdr(" ++ A0_13 ++ ")"), U1_39};
                                                                                                                                                                                                                            false -> case ((Hn =:= "cadr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                true -> {values, A0_14, U1_40} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                {values, ("al_car(al_cdr(" ++ A0_14 ++ "))"), U1_40};
                                                                                                                                                                                                                                false -> case ((Hn =:= "cddr") andalso (N =:= 1)) of
                                                                                                                                                                                                                                    true -> {values, A0_15, U1_41} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                    {values, ("al_cdr(al_cdr(" ++ A0_15 ++ "))"), U1_41};
                                                                                                                                                                                                                                    false -> case (Hn =:= "list") of
                                                                                                                                                                                                                                        true -> {values, Avals_9, U1_42} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                        {values, xar_erl_fmt_delim("[", "]", Avals_9, Lvl, 100), U1_42};
                                                                                                                                                                                                                                        false -> case (Hn =:= "vec") of
                                                                                                                                                                                                                                            true -> {values, Avals_10, U1_43} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                            {values, xar_erl_fmt_delim("al_vec([", "])", Avals_10, Lvl, 100), U1_43};
                                                                                                                                                                                                                                            false -> case ((Hn =:= "nth") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                true -> {values, I, U1_44} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                {values, Xs_1, U2_7} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_44), Stbl, nil, 0),
                                                                                                                                                                                                                                                {values, ("al_nth(" ++ I ++ ", " ++ Xs_1 ++ ")"), U2_7};
                                                                                                                                                                                                                                                false -> case ((Hn =:= "reverse") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                    true -> {values, Xs_2, U1_45} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                    {values, ("lists:reverse(" ++ Xs_2 ++ ")"), U1_45};
                                                                                                                                                                                                                                                    false -> case ((Hn =:= "append") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                        true -> {values, A, U1_46} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                        {values, B, U2_8} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_46), Stbl, nil, 0),
                                                                                                                                                                                                                                                        {values, ("(" ++ A ++ " ++ " ++ B ++ ")"), U2_8};
                                                                                                                                                                                                                                                        false -> case ((Hn =:= "make-map") andalso (N =:= 0)) of
                                                                                                                                                                                                                                                            true -> {values, "#{}", U};
                                                                                                                                                                                                                                                            false -> case (Hn =:= "map") of
                                                                                                                                                                                                                                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                                                                                                                                                                                                                                    true -> {values, "#{}", U};
                                                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                                                        {values, Avals_11, U1_47} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                        {values, ("#{" ++ string_join(xar_erl_map_pairs(Avals_11, nil), ", ") ++ "}"), U1_47}
                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                false -> case (al_truthy(xar_str_eq2(Hn, "map-get", "get")) andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                    true -> {values, M_1, U1_48} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                    {values, K, U2_9} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_48), Stbl, nil, 0),
                                                                                                                                                                                                                                                                    {values, ("maps:get(" ++ K ++ ", " ++ M_1 ++ ", nil)"), U2_9};
                                                                                                                                                                                                                                                                    false -> case (al_truthy(xar_str_eq2(Hn, "map-get-or", "get-or")) andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                        true -> {values, Avals_12, U1_49} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                        {values, ("al_map_get_or(" ++ string_join(Avals_12, ", ") ++ ")"), U1_49};
                                                                                                                                                                                                                                                                        false -> case (al_truthy(xar_str_eq2(Hn, "vec-get-or", "pvec-get-or")) andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                            true -> {values, Avals_13, U1_50} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                            {values, ("al_vec_get_or(" ++ string_join(Avals_13, ", ") ++ ")"), U1_50};
                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "list-head-or") andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                true -> {values, Avals_14, U1_51} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                {values, ("al_list_head_or(" ++ string_join(Avals_14, ", ") ++ ")"), U1_51};
                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "try-parse-lisp") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                    true -> {values, A0_16, U1_52} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                    {values, ("al_try_parse_lisp(" ++ A0_16 ++ ")"), U1_52};
                                                                                                                                                                                                                                                                                    false -> case (al_truthy(xar_str_eq2(Hn, "map-has", "has")) andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                        true -> {values, M_2, U1_53} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                        {values, K_1, U2_10} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_53), Stbl, nil, 0),
                                                                                                                                                                                                                                                                                        {values, ("maps:is_key(" ++ K_1 ++ ", " ++ M_2 ++ ")"), U2_10};
                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "map-put") andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                            true -> {values, Avals_15, U1_54} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                            {values, ("maps:put(" ++ al_car(al_cdr(Avals_15)) ++ ", " ++ al_car(al_cdr(al_cdr(Avals_15))) ++ ", " ++ al_car(Avals_15) ++ ")"), U1_54};
                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "put") andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                                true -> {values, Avals_16, U1_55} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                {values, ("al_put(" ++ string_join(Avals_16, ", ") ++ ")"), U1_55};
                                                                                                                                                                                                                                                                                                false -> case (al_truthy(xar_str_eq2(Hn, "map-del", "del")) andalso (N =:= 2)) of
                                                                                                                                                                                                                                                                                                    true -> {values, M_3, U1_56} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                    {values, K_2, U2_11} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_56), Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                    {values, ("maps:remove(" ++ K_2 ++ ", " ++ M_3 ++ ")"), U2_11};
                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "map-keys") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                        true -> {values, M_4, U1_57} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                        {values, ("maps:keys(" ++ M_4 ++ ")"), U1_57};
                                                                                                                                                                                                                                                                                                        false -> case al_truthy(xar_str_eq2(Hn, "string-append", "cat")) of
                                                                                                                                                                                                                                                                                                            true -> {values, Avals_17, U1_58} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                            case (Avals_17 =:= nil orelse Avals_17 =:= []) of
                                                                                                                                                                                                                                                                                                                true -> {values, "\"\"", U1_58};
                                                                                                                                                                                                                                                                                                                false -> case al_null(al_cdr(Avals_17)) of
                                                                                                                                                                                                                                                                                                                    true -> {values, al_car(Avals_17), U1_58};
                                                                                                                                                                                                                                                                                                                    false -> {values, ("(" ++ string_join(Avals_17, " ++ ") ++ ")"), U1_58}
                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "str") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                true -> {values, A0_17, U1_59} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                {values, ("al_str(" ++ A0_17 ++ ")"), U1_59};
                                                                                                                                                                                                                                                                                                                false -> case ((Hn =:= "int") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                    true -> {values, A0_18, U1_60} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                    {values, ("al_int(" ++ A0_18 ++ ")"), U1_60};
                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "f64") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                        true -> A0Ast = al_car(Args),
                                                                                                                                                                                                                                                                                                                        case (is_number(A0Ast) andalso
                                                                                                                                                                                                                                                                                                                            (A0Ast >= -9223372036854775808) andalso
                                                                                                                                                                                                                                                                                                                            (A0Ast =< 9223372036854775807)) of
                                                                                                                                                                                                                                                                                                                            true -> {values, (al_str(A0Ast) ++ ".0"), U};
                                                                                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                                                                                {values, A0_19, U1_61} = xar_erl_expr(A0Ast, Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                {values, ("al_f64(" ++ A0_19 ++ ")"), U1_61}
                                                                                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                                                                                        false -> case ((Hn =:= "f64->int") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                            true -> {values, A0_20, U1_62} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                            {values, ("trunc(" ++ A0_20 ++ ")"), U1_62};
                                                                                                                                                                                                                                                                                                                            false -> case ((Hn =:= "f64->str") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                true -> {values, A0_21, U1_63} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                {values, ("al_str(" ++ A0_21 ++ ")"), U1_63};
                                                                                                                                                                                                                                                                                                                                false -> case (al_truthy(xar_str_eq2(Hn, "string-to-symbol", "sym")) andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                    true -> {values, A0_22, U1_64} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                    {values, ("al_sym(" ++ A0_22 ++ ")"), U1_64};
                                                                                                                                                                                                                                                                                                                                    false -> case ((Hn =:= "string-downcase") andalso (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                        true -> {values, A0_23, U1_65} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                        {values, ("string:lowercase(" ++ A0_23 ++ ")"), U1_65};
                                                                                                                                                                                                                                                                                                                                        false -> case (((Hn =:= "string-length") orelse
                                                                                                                                                                                                                                                                                                                                                (Hn =:= "vec-len") orelse
                                                                                                                                                                                                                                                                                                                                                (Hn =:= "pvec-len") orelse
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
                                                                                                                                                                                                                                                                                                                                            true -> {values, A0_24, U1_66} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                            {values, ("al_len(" ++ A0_24 ++ ")"), U1_66};
                                                                                                                                                                                                                                                                                                                                            false -> case (((Hn =:= "at") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "vec-ref") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "pvec-ref") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "char-code-at") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "byte") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "i64-vec-ref") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "f64-vec-ref") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "f32-vec-ref") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "i32-vec-ref") orelse
                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "u8-vec-ref")) andalso
                                                                                                                                                                                                                                                                                                                                                (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                true -> {values, V, U1_67} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                                {values, I_1, U2_12} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_67), Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                                {values, ("al_at(" ++ V ++ ", " ++ I_1 ++ ")"), U2_12};
                                                                                                                                                                                                                                                                                                                                                false -> case (((Hn =:= "sub") orelse (Hn =:= "slice") orelse (Hn =:= "substring")) andalso (N =:= 3)) of
                                                                                                                                                                                                                                                                                                                                                    true -> {values, Avals_18, U1_68} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                    {values, ("al_sub(" ++ string_join(Avals_18, ", ") ++ ")"), U1_68};
                                                                                                                                                                                                                                                                                                                                                    false -> case (((Hn =:= "i64-vec-from-list") orelse
                                                                                                                                                                                                                                                                                                                                                            (Hn =:= "f64-vec-from-list") orelse
                                                                                                                                                                                                                                                                                                                                                            (Hn =:= "f32-vec-from-list") orelse
                                                                                                                                                                                                                                                                                                                                                            (Hn =:= "i32-vec-from-list") orelse
                                                                                                                                                                                                                                                                                                                                                            (Hn =:= "u8-vec-from-list")) andalso
                                                                                                                                                                                                                                                                                                                                                        (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                        true -> {values, Xs_3, U1_69} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                                        {values, ("al_vec(" ++ Xs_3 ++ ")"), U1_69};
                                                                                                                                                                                                                                                                                                                                                        false -> case (((Hn =:= "i64-vec-make") orelse
                                                                                                                                                                                                                                                                                                                                                                (Hn =:= "f32-vec-make") orelse
                                                                                                                                                                                                                                                                                                                                                                (Hn =:= "i32-vec-make") orelse
                                                                                                                                                                                                                                                                                                                                                                (Hn =:= "u8-vec-make")) andalso
                                                                                                                                                                                                                                                                                                                                                            (N =:= 2)) of
                                                                                                                                                                                                                                                                                                                                                            true -> {values, Cnt, U1_70} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                                            {values, Fill, U2_13} = xar_erl_expr(al_car(al_cdr(Args)), xar_erl_env_with_used(Env, U1_70), Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                                            {values, ("al_vec(lists:duplicate(" ++ Cnt ++ ", " ++ Fill ++ "))"), U2_13};
                                                                                                                                                                                                                                                                                                                                                            false -> case (((Hn =:= "i64-vec-sum") orelse
                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "f64-vec-sum") orelse
                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "f32-vec-sum") orelse
                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "i32-vec-sum") orelse
                                                                                                                                                                                                                                                                                                                                                                    (Hn =:= "u8-vec-sum")) andalso
                                                                                                                                                                                                                                                                                                                                                                (N =:= 1)) of
                                                                                                                                                                                                                                                                                                                                                                true -> {values, V_1, U1_71} = xar_erl_expr(al_car(Args), Env, Stbl, nil, 0),
                                                                                                                                                                                                                                                                                                                                                                {values, ("al_vec_sum(" ++ V_1 ++ ")"), U1_71};
                                                                                                                                                                                                                                                                                                                                                                false -> case al_truthy(xar_adt_ctor_head_p(Hn, Env, Stbl)) of
                                                                                                                                                                                                                                                                                                                                                                    true -> {values, _Ak, _Bk, Vmem, _Tm} = xar_resolve_adt_var(Hn, Env, Stbl),
                                                                                                                                                                                                                                                                                                                                                                    {values, Avals_19, U1_72} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                                    Tag = xar_erl_adt_tag(Vmem, Kw),
                                                                                                                                                                                                                                                                                                                                                                    case (Avals_19 =:= nil orelse Avals_19 =:= []) of
                                                                                                                                                                                                                                                                                                                                                                        true -> {values, ("{" ++ Tag ++ "}"), U1_72};
                                                                                                                                                                                                                                                                                                                                                                        false -> {values, ("{" ++ Tag ++ ", " ++ string_join(Avals_19, ", ") ++ "}"), U1_72}
                                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                                    false -> Target = xar_erl_resolve_call_target(Hn, Env, Stbl),
                                                                                                                                                                                                                                                                                                                                                                    Vk = xar_erl_lookup_var_macro(Hn, Env, Stbl),
                                                                                                                                                                                                                                                                                                                                                                    {values, Avals_20, U1_73} = xar_erl_expr_list(Args, Env, Stbl, nil),
                                                                                                                                                                                                                                                                                                                                                                    Fvals = case (Vk =:= nil orelse Vk =:= []) of
                                                                                                                                                                                                                                                                                                                                                                        true -> Avals_20;
                                                                                                                                                                                                                                                                                                                                                                        false -> xar_erl_pack_var_args(Avals_20, Vk, nil)
                                                                                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                                                                                    {values, xar_erl_fmt_delim((Target ++ "("), ")", Fvals, Lvl, 100), U1_73}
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

%% Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions.
xar_erl_render_asserts(Exprs, Kind, Env, Stbl, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, lists:reverse(Acc), xar_erl_env_used(Env)};
        false ->
            {values, Cs, U1} = xar_erl_cond(al_car(Exprs), Env, Stbl),
            xar_erl_render_asserts(
                al_cdr(Exprs),
                Kind,
                xar_erl_env_with_used(Env, U1),
                Stbl,
                al_cons(("    al_assert(" ++ Cs ++ ", \"" ++ Kind ++ "\")"), Acc)
            )
    end.

%% Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies.
xar_erl_render_decreases(Decs, Env, Stbl, Acc) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Es, _U} = xar_erl_expr(al_car(Decs), Env, Stbl, nil, 0),
            xar_erl_render_decreases(
                al_cdr(Decs),
                Env,
                Stbl,
                al_cons(("    % decreases: " ++ xar_sanitize_comment(Es, nil) ++ "\n"), Acc)
            )
    end.

%% Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`.
xar_erl_fmt_spec_params(Ptypes, Acc) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            xar_erl_fmt_spec_params(
                al_cdr(Ptypes),
                al_cons(case al_null(al_car(Ptypes)) of
                    true -> "any()";
                    false -> al_car(Ptypes)
                end, Acc)
            )
    end.

%% Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed.
xar_erl_has_any_type_p(Ptypes) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> nil;
        false -> case (not al_null(al_car(Ptypes))) of
            true -> true;
            false -> xar_erl_has_any_type_p(al_cdr(Ptypes))
        end
    end.

%% Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks.
xar_erl_render_defun(Form, IsLocal, IsMacro, Env0, Stbl, Doc, Annotate) ->
    {values, _FnSym, RawFn, Tparams0} = xar_split_fn_hdr(al_car(al_cdr(Form))),
    {values, Tparams, Evars} = xar_partition_tparams(Tparams0),
    Params = al_car(al_cdr(al_cdr(Form))),
    Rest = al_cdr(al_cdr(al_cdr(Form))),
    Kw = xar_erl_env_kw(Env0),
    Cm = xar_erl_env_curmod(Env0),
    FnName = xar_erl_flat_fn_name(RawFn, Cm, Kw, Stbl),
    ModCtx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), Cm, xar_erl_env_aliases(Env0), xar_erl_env_unqual(Env0))),
    Tpset = case (Tparams =:= nil orelse Tparams =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Tparams, #{})
    end,
    Evset = case (Evars =:= nil orelse Evars =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Evars, #{})
    end,
    StblTp = xar_stbl_with_evset(xar_stbl_with_tpset(Stbl, Tpset), Evset),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(Form);
        false -> ""
    end,
    {values, HasRet, RawRet, HasCap, CapSpec, Reqs0, Ens0, Decs, Body} = xar_split_defun_parts_ev(Rest, Evset),
    {values, RetTyExpr, HasRpred, Rpred} = case al_truthy(HasRet) of
        true -> xar_split_ret_refinement_tp(RawRet, StblTp, Tpset, ModCtx);
        false -> {values, nil, nil, nil}
    end,
    FnEnv0 = xar_erl_env_make(
        #{},
        #{},
        Kw,
        Cm,
        xar_erl_env_aliases(Env0),
        xar_erl_env_unqual(Env0),
        xar_erl_env_funs(Env0),
        xar_erl_env_vars(Env0)
    ),
    {values, Pnames, Ptypes, ParamReqs, UniqPs, Env1} = xar_erl_bind_params_ex(Params, IsMacro, FnEnv0, StblTp, nil, nil, nil, nil),
    Reqs = xar_append_fast(ParamReqs, Reqs0),
    Ens = case al_truthy(HasRpred) of
        true -> al_cons(Rpred, Ens0);
        false -> Ens0
    end,
    RetTy = case al_truthy(HasRet) of
        true -> xar_erl_render_type(RetTyExpr, Env1, StblTp, Tpset);
        false -> nil
    end,
    UniqAll = case (al_truthy(HasRet) andalso al_truthy(xar_ty_is_unique_p(RetTyExpr))) of
        true -> xar_append_fast(UniqPs, [("-> " ++ al_str(RetTyExpr))]);
        false -> UniqPs
    end,
    SpecCmt = case (al_truthy(HasRet) orelse al_truthy(xar_erl_has_any_type_p(Ptypes))) of
        true ->
            ("% -spec " ++ FnName ++ "(" ++ xar_erl_fmt_spec_params(Ptypes, nil) ++ ") -> " ++ case al_truthy(HasRet) of
    true -> RetTy;
    false -> "any()"
end ++ ".\n");
        false -> ""
    end,
    Bounds = xar_tparam_bounds(Tparams, xar_hdr_constraints(al_car(al_cdr(Form))), nil),
    ReqCmt = case al_truthy(xar_any_bounds_p(Bounds)) of
        true ->
            ("% requires: " ++ xar_sanitize_comment(
    xar_bounds_note(xar_pascal_tparams(Tparams, Kw, nil), Bounds, Stbl, Kw, nil),
    nil
) ++ "\n");
        false -> ""
    end,
    LocCmt = case al_truthy(IsMacro) of
        true -> "% @macro\n";
        false -> case al_truthy(IsLocal) of
            true -> "% local\n";
            false -> ""
        end
    end,
    CapS = case al_truthy(HasCap) of
        true -> xar_fmt_cap_spec(CapSpec);
        false -> case (not (Evars =:= nil orelse Evars =:= [])) of
            true -> string_join(Evars, " ");
            false -> nil
        end
    end,
    CapCmt = case (CapS =:= nil orelse CapS =:= []) of
        true -> "";
        false -> ("% !caps: " ++ xar_sanitize_comment(CapS, nil) ++ "\n")
    end,
    UniqCmt = case (UniqAll =:= nil orelse UniqAll =:= []) of
        true -> "";
        false -> ("% !unique: " ++ xar_sanitize_comment(string_join(UniqAll, ", "), nil) ++ "\n")
    end,
    DecS = xar_erl_render_decreases(Decs, Env1, StblTp, nil),
    {values, ReqLines, U1} = xar_erl_render_asserts(Reqs, "requires", Env1, StblTp, nil),
    Env2 = xar_erl_env_with_used(Env1, U1),
    ReqPfx = case (ReqLines =:= nil orelse ReqLines =:= []) of
        true -> "";
        false -> (string_join(ReqLines, ",\n") ++ ",\n")
    end,
    case (Ens =:= nil orelse Ens =:= []) of
        true ->
            {values, Bstr, _U2} = xar_erl_render_body(Body, Env2, StblTp, true, 1),
            (Ann ++ Doc ++ LocCmt ++ CapCmt ++ UniqCmt ++ ReqCmt ++ SpecCmt ++ FnName ++ "(" ++ string_join(Pnames, ", ") ++ ") ->\n" ++ DecS ++ ReqPfx ++ "    " ++ Bstr ++ ".\n\n");
        false ->
            {values, Rvar, Env3} = xar_erl_fresh_tmp("Result", Env2),
            {values, Bstr_1, U2} = xar_erl_render_body(Body, Env3, StblTp, nil, 1),
            EnsEnv = xar_erl_env_make(
                al_put(xar_erl_env_rmap(Env3), "result", Rvar),
                U2,
                Kw,
                Cm,
                xar_erl_env_aliases(Env3),
                xar_erl_env_unqual(Env3),
                xar_erl_env_funs(Env3),
                xar_erl_env_vars(Env3)
            ),
            {values, EnsLines, _U3} = xar_erl_render_asserts(Ens, "ensures", EnsEnv, StblTp, nil),
            (Ann ++ Doc ++ LocCmt ++ CapCmt ++ UniqCmt ++ ReqCmt ++ SpecCmt ++ FnName ++ "(" ++ string_join(Pnames, ", ") ++ ") ->\n" ++ DecS ++ ReqPfx ++ "    " ++ Rvar ++ " = " ++ Bstr_1 ++ ",\n" ++ string_join(EnsLines, ",\n") ++ ",\n" ++ "    " ++ Rvar ++ ".\n\n")
    end.

%% Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
%% Collect `(raw-field-str . mangled-field-atom)` pairs so getters/updaters derive names from raw
%% Alien field spellings while record patterns match the mangled Erlang field atoms.
xar_erl_struct_field_pairs(Fields, Kw, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            {values, Fsym, _Ht, _Ty} = xar_split_typed_item(al_car(Fields)),
            Raw = al_str(Fsym),
            xar_erl_struct_field_pairs(
                al_cdr(Fields),
                Kw,
                al_cons(al_cons(Raw, xar_erl_atom_ident(Raw, Kw)), Acc)
            )
    end.

%% Extract the mangled Erlang field atom list from `(raw . atom)` struct field pairs.
xar_erl_pair_cdrs(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_erl_pair_cdrs(al_cdr(Ps), al_cons(al_cdr(al_car(Ps)), Acc))
    end.

%% Build deduplicated Erlang constructor variable names and `field = Var` record initializer pairs from
%% a struct's field atoms so distinct fields like `a-1` and `a1` never collide in the head pattern.
xar_erl_struct_ctor_args(Fatoms, Used, AccV, AccP) ->
    case (Fatoms =:= nil orelse Fatoms =:= []) of
        true -> {values, lists:reverse(AccV), lists:reverse(AccP)};
        false ->
            Fa = al_car(Fatoms),
            Base = xar_erl_var_base(Fa),
            Vn = case maps:is_key(Base, Used) of
                true -> xar_erl_fresh_var_loop(Base, 1, Used);
                false -> Base
            end,
            xar_erl_struct_ctor_args(
                al_cdr(Fatoms),
                al_put(Used, Vn, true),
                al_cons(Vn, AccV),
                al_cons((Fa ++ " = " ++ Vn), AccP)
            )
    end.

%% Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an
%% Erlang `-record`, deriving function names from raw Alien field names and threading `seen`.
xar_erl_struct_field_helpers(Rname, Sraw, Curmod, Fentries, Kw, Stbl, Seen, Acc) ->
    case (Fentries =:= nil orelse Fentries =:= []) of
        true -> {values, bytes_concat(lists:reverse(Acc)), Seen};
        false ->
            Fraw = al_car(al_car(Fentries)),
            Fa = al_cdr(al_car(Fentries)),
            Gfn = xar_erl_flat_fn_name((Sraw ++ "-" ++ Fraw), Curmod, Kw, Stbl),
            Wfn = xar_erl_flat_fn_name((Sraw ++ "-with-" ++ Fraw), Curmod, Kw, Stbl),
            Gkey = ("__def_" ++ Gfn ++ "/1"),
            Wkey = ("__def_" ++ Wfn ++ "/2"),
            HasG = maps:is_key(Gkey, Seen),
            Gline = case al_truthy(HasG) of
                true -> "";
                false -> (Gfn ++ "(#" ++ Rname ++ "{" ++ Fa ++ " = Val}) -> Val.\n")
            end,
            Seen1 = case al_truthy(HasG) of
                true -> Seen;
                false -> al_put(Seen, Gkey, true)
            end,
            HasW = maps:is_key(Wkey, Seen1),
            Wline = case al_truthy(HasW) of
                true -> "";
                false -> (Wfn ++ "(Rec, Val) -> Rec#" ++ Rname ++ "{" ++ Fa ++ " = Val}.\n")
            end,
            Seen2 = case al_truthy(HasW) of
                true -> Seen1;
                false -> al_put(Seen1, Wkey, true)
            end,
            xar_erl_struct_field_helpers(
                Rname,
                Sraw,
                Curmod,
                al_cdr(Fentries),
                Kw,
                Stbl,
                Seen2,
                al_cons((Gline ++ Wline), Acc)
            )
    end.

%% Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding
%% `make_*`, `*_p`, getter, and updater helpers (giving a field named `p` priority over `s_p/1` as in Alien).
xar_erl_render_struct(Form, Env, Stbl, Doc, Annotate) ->
    {values, _Ssym, SnameRaw, Tparams0} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Tparams, _Evs} = xar_partition_tparams(Tparams0),
    Kw = xar_erl_env_kw(Env),
    Cm = xar_erl_env_curmod(Env),
    Rname = xar_erl_flat_fn_name(SnameRaw, Cm, Kw, Stbl),
    ModCtx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), Cm, xar_erl_env_aliases(Env), xar_erl_env_unqual(Env))),
    Fields = xar_struct_fields_ctx(Form, Stbl, xar_tparam_strs_to_set(Tparams, #{}), ModCtx),
    Fentries = xar_erl_struct_field_pairs(Fields, Kw, nil),
    Fatoms = xar_erl_pair_cdrs(Fentries, nil),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(Form);
        false -> ""
    end,
    RecDecl = (Ann ++ Doc ++ "-record(" ++ Rname ++ ", {" ++ string_join(Fatoms, ", ") ++ "}).\n\n"),
    Funs = xar_erl_env_funs(Env),
    Nfields = xar_proper_list_len(Fatoms),
    MkFn = xar_erl_flat_fn_name(("make-" ++ SnameRaw), Cm, Kw, Stbl),
    PFn = xar_erl_flat_fn_name((SnameRaw ++ "-p"), Cm, Kw, Stbl),
    MkKey = ("__def_" ++ MkFn ++ "/" ++ al_str(Nfields)),
    PKey = ("__def_" ++ PFn ++ "/1"),
    {values, Vargs, Fpairs} = xar_erl_struct_ctor_args(Fatoms, #{}, nil, nil),
    HasMk = maps:is_key(MkKey, Funs),
    MkLine = case al_truthy(HasMk) of
        true -> "";
        false -> (MkFn ++ "(" ++ string_join(Vargs, ", ") ++ ") -> #" ++ Rname ++ "{" ++ string_join(Fpairs, ", ") ++ "}.\n")
    end,
    Seen1 = case al_truthy(HasMk) of
        true -> Funs;
        false -> al_put(Funs, MkKey, true)
    end,
    {values, Flines, Seen2} = xar_erl_struct_field_helpers(Rname, SnameRaw, Cm, Fentries, Kw, Stbl, Seen1, nil),
    HasP = maps:is_key(PKey, Seen2),
    PLine = case al_truthy(HasP) of
        true -> "";
        false -> (PFn ++ "(X) -> is_record(X, " ++ Rname ++ ").\n")
    end,
    Seen3 = case al_truthy(HasP) of
        true -> Seen2;
        false -> al_put(Seen2, PKey, true)
    end,
    Hblock = (MkLine ++ PLine ++ Flines),
    {values, RecDecl, case (al_len(Hblock) =:= 0) of
    true -> "";
    false -> (Hblock ++ "\n")
end, Seen3}.

%% Data ADT -> tagged tuple -type comment/spec
xar_erl_data_var_type(V, Env, Stbl, Tpset) ->
    Kw = xar_erl_env_kw(Env),
    case is_atom(V) of
        true -> ("{" ++ xar_erl_adt_tag(al_str(V), Kw) ++ "}");
        false ->
            Vraw = al_str(al_car(V)),
            Tag = xar_erl_adt_tag(Vraw, Kw),
            Ftys = xar_erl_data_field_types(al_cdr(V), Env, Stbl, Tpset, nil),
            case (Ftys =:= nil orelse Ftys =:= []) of
                true -> ("{" ++ Tag ++ "}");
                false -> ("{" ++ Tag ++ ", " ++ string_join(Ftys, ", ") ++ "}")
            end
    end.

%% Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`.
xar_erl_data_field_types(Fields, Env, Stbl, Tpset, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            {values, _Fsym, HasTy, Ty} = xar_split_typed_item(al_car(Fields)),
            xar_erl_data_field_types(
                al_cdr(Fields),
                Env,
                Stbl,
                Tpset,
                al_cons(case al_truthy(HasTy) of
                    true -> xar_erl_render_type(Ty, Env, Stbl, Tpset);
                    false -> "any()"
                end, Acc)
            )
    end.

%% Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions.
xar_erl_data_variants_types(Vs, Env, Stbl, Tpset, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xar_erl_data_variants_types(
                al_cdr(Vs),
                Env,
                Stbl,
                Tpset,
                al_cons(xar_erl_data_var_type(al_car(Vs), Env, Stbl, Tpset), Acc)
            )
    end.

%% Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments.
xar_erl_tparams_vars(Tps, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false -> xar_erl_tparams_vars(al_cdr(Tps), al_cons(xar_erl_tvar_name(al_car(Tps)), Acc))
    end.

%% Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment.
xar_erl_render_data(Form, Env, Stbl, Doc, Annotate) ->
    {values, _Tsym, TnameRaw, Tparams0} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Tparams, _Evs} = xar_partition_tparams(Tparams0),
    Kw = xar_erl_env_kw(Env),
    Cm = xar_erl_env_curmod(Env),
    Tatom = xar_erl_flat_fn_name(TnameRaw, Cm, Kw, Stbl),
    Tpset = xar_tparam_strs_to_set(Tparams, #{}),
    Tvars = xar_erl_tparams_vars(Tparams, nil),
    Vstrs = xar_erl_data_variants_types(al_cdr(al_cdr(Form)), Env, Stbl, Tpset, nil),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(Form);
        false -> ""
    end,
    Rhs = case (Vstrs =:= nil orelse Vstrs =:= []) of
        true -> "none()";
        false -> string_join(Vstrs, " | ")
    end,
    (Ann ++ Doc ++ "%% -type " ++ Tatom ++ "(" ++ string_join(Tvars, ", ") ++ ") :: " ++ Rhs ++ ".\n\n").

%% Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types.
xar_erl_prim_type_p(Nm) ->
    ((Nm =:= "i64") orelse
        (Nm =:= "int") orelse
        (Nm =:= "fixnum") orelse
        (Nm =:= "f64") orelse
        (Nm =:= "float") orelse
        (Nm =:= "bool") orelse
        (Nm =:= "boolean") orelse
        (Nm =:= "str") orelse
        (Nm =:= "string") orelse
        (Nm =:= "slice") orelse
        (Nm =:= "sym") orelse
        (Nm =:= "symbol") orelse
        (Nm =:= "pid") orelse
        (Nm =:= "any") orelse
        (Nm =:= "val") orelse
        (Nm =:= "t") orelse
        (Nm =:= "f64-vec") orelse
        (Nm =:= "f32-vec") orelse
        (Nm =:= "i64-vec") orelse
        (Nm =:= "i32-vec") orelse
        (Nm =:= "u8-vec") orelse
        (Nm =:= "list") orelse
        (Nm =:= "vec") orelse
        (Nm =:= "vector") orelse
        (Nm =:= "pvec") orelse
        (Nm =:= "map") orelse
        (Nm =:= "pair") orelse
        (Nm =:= "tuple") orelse
        (Nm =:= "future")).

%% Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes.
xar_erl_builtin_type_set() ->
    xar_list_to_set(
        [
            "integer/0",
            "string/0",
            "list/0",
            "list/1",
            "map/0",
            "boolean/0",
            "term/0",
            "number/0",
            "node/0",
            "timeout/0",
            "byte/0",
            "char/0",
            "any/0",
            "none/0",
            "tuple/0",
            "atom/0",
            "float/0",
            "binary/0",
            "bitstring/0",
            "pid/0",
            "port/0",
            "reference/0",
            "function/0",
            "fun/0",
            "iolist/0",
            "iodata/0",
            "module/0",
            "mfa/0",
            "arity/0",
            "identifier/0",
            "no_return/0",
            "pos_integer/0",
            "neg_integer/0",
            "non_neg_integer/0",
            "nonempty_list/0",
            "nonempty_list/1",
            "maybe_improper_list/0",
            "maybe_improper_list/2",
            "nonempty_improper_list/2",
            "nonempty_maybe_improper_list/0",
            "nonempty_maybe_improper_list/2",
            "nonempty_string/0",
            "nonempty_binary/0",
            "nonempty_bitstring/0",
            "nil/0",
            "dynamic/0"
        ]
    ).

%% Check whether a list of type parameter names contains duplicate Erlang variable spellings.
xar_erl_tparams_dup_p(Tps, Seen) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> nil;
        false ->
            V = xar_erl_tvar_name(al_car(Tps)),
            case maps:is_key(V, Seen) of
                true -> true;
                false -> xar_erl_tparams_dup_p(al_cdr(Tps), al_put(Seen, V, true))
            end
    end.

%% Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions.
xar_erl_tvar_used_list_p(Tp, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xar_erl_tvar_used_p(Tp, al_car(Xs))) of
                true -> true;
                false -> xar_erl_tvar_used_list_p(Tp, al_cdr(Xs))
            end;
            false -> nil
        end
    end.

%% Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed.
xar_erl_tvar_used_p(Tp, Ty) ->
    case is_atom(Ty) of
        true -> {values, _Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
        (Nm =:= Tp);
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
            true -> {values, _Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = al_cdr(Ty),
            case ((Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "pvec") orelse (Hn =:= "?")) of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true ->
                        xar_erl_tvar_used_p(Tp, al_car(Args));
                    false -> nil
                end;
                false -> case al_truthy(xar_str_eq2(Hn, "map", "pair")) of
                    true -> case case (is_list(Args) andalso Args =/= []) of
                        true ->
                            xar_erl_tvar_used_p(Tp, al_car(Args));
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (is_list(Args) andalso Args =/= []) of
                                true ->
                                    case al_pairp(al_cdr(Args)) of
                                        true ->
                                            xar_erl_tvar_used_p(Tp, al_car(al_cdr(Args)));
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end;
                    false -> case al_truthy(xar_str_eq2(Hn, "values", "tuple")) of
                        true -> case al_truthy(xar_proper_list_p(Args)) of
                            true ->
                                xar_erl_tvar_used_list_p(Tp, Args);
                            false -> nil
                        end;
                        false -> case (Hn =:= "future") of
                            true -> nil;
                            false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                true -> case case (is_list(Args) andalso Args =/= []) of
                                    true ->
                                        case al_truthy(xar_proper_list_p(al_car(Args))) of
                                            true ->
                                                xar_erl_tvar_used_list_p(Tp, al_car(Args));
                                            false -> nil
                                        end;
                                    false -> nil
                                end of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case (is_list(Args) andalso Args =/= []) of
                                            true ->
                                                case al_pairp(al_cdr(Args)) of
                                                    true ->
                                                        xar_erl_tvar_used_p(Tp, al_car(al_cdr(Args)));
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                end;
                                false -> case (Hn =:= "struct") of
                                    true -> case (is_list(Args) andalso Args =/= []) of
                                        true ->
                                            case al_null(al_cdr(Args)) of true -> xar_erl_tvar_used_p(Tp, al_car(Args)); false -> nil end;
                                        false -> nil
                                    end;
                                    false -> case (Hn =:= "or") of
                                        true -> case al_truthy(xar_proper_list_p(Args)) of
                                            true ->
                                                xar_erl_tvar_used_list_p(Tp, Args);
                                            false -> nil
                                        end;
                                        false -> case (Hn =:= "pid") of
                                            true -> nil;
                                            false -> case al_truthy(xar_proper_list_p(Args)) of
                                                true ->
                                                    xar_erl_tvar_used_list_p(Tp, Args);
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> nil
        end
    end.

%% Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them.
xar_erl_alias_tparams_vars(Tps, Ty, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Tp = al_car(Tps),
            V0 = xar_erl_tvar_name(Tp),
            V = case (al_truthy(xar_erl_tvar_used_p(Tp, Ty)) orelse ((al_len(V0) > 0) andalso (al_at(V0, 0) =:= 95))) of
                true -> V0;
                false -> ("_" ++ V0)
            end,
            xar_erl_alias_tparams_vars(al_cdr(Tps), Ty, al_cons(V, Acc))
    end.

%% Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute.
xar_erl_type_safe_list_p(Xs, Env, Stbl, Tpset, SafeSet) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xar_erl_type_safe_p(al_car(Xs), Env, Stbl, Tpset, SafeSet)) of
                true -> xar_erl_type_safe_list_p(al_cdr(Xs), Env, Stbl, Tpset, SafeSet);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases.
xar_erl_type_safe_p(Ty, Env, Stbl, Tpset, SafeSet) ->
    case is_atom(Ty) of
        true -> {values, Isb, Nm} = xar_strip_bang(string:lowercase(al_str(Ty))),
        RawSym = case al_truthy(Isb) of
            true -> al_sub(al_str(Ty), 1, al_len(al_str(Ty)));
            false -> al_str(Ty)
        end,
        case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(Nm, Tpset)) of
            true -> true;
            false -> case al_truthy(xar_erl_prim_type_p(Nm)) of
                true -> true;
                false -> {values, Tatom, IsRem} = xar_erl_resolve_type_atom(RawSym, Env, Stbl),
                ((not al_truthy(IsRem)) andalso maps:is_key((Tatom ++ "/0"), SafeSet))
            end
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty))) of
            true -> {values, Isb_1, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(Ty)))),
            Args = al_cdr(Ty),
            RawHd = case al_truthy(Isb_1) of
                true -> al_sub(al_str(al_car(Ty)), 1, al_len(al_str(al_car(Ty))));
                false -> al_str(al_car(Ty))
            end,
            case ((Hn =:= "list") orelse (Hn =:= "vec") orelse (Hn =:= "pvec") orelse (Hn =:= "?")) of
                true -> case (is_list(Args) andalso Args =/= []) of
                    true -> xar_erl_type_safe_p(al_car(Args), Env, Stbl, Tpset, SafeSet);
                    false -> true
                end;
                false -> case al_truthy(xar_str_eq2(Hn, "map", "pair")) of
                    true -> case al_truthy(case (is_list(Args) andalso Args =/= []) of
                        true -> xar_erl_type_safe_p(al_car(Args), Env, Stbl, Tpset, SafeSet);
                        false -> true
                    end) of
                        true ->
                            case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                true -> xar_erl_type_safe_p(al_car(al_cdr(Args)), Env, Stbl, Tpset, SafeSet);
                                false -> true
                            end;
                        false -> nil
                    end;
                    false -> case al_truthy(xar_str_eq2(Hn, "values", "tuple")) of
                        true -> case al_truthy(xar_proper_list_p(Args)) of
                            true ->
                                xar_erl_type_safe_list_p(Args, Env, Stbl, Tpset, SafeSet);
                            false -> nil
                        end;
                        false -> case (Hn =:= "future") of
                            true -> true;
                            false -> case al_truthy(xar_str_eq2(Hn, "fn", "function")) of
                                true -> case al_truthy(case ((is_list(Args) andalso Args =/= []) andalso al_truthy(xar_proper_list_p(al_car(Args)))) of
                                    true -> xar_erl_type_safe_list_p(al_car(Args), Env, Stbl, Tpset, SafeSet);
                                    false -> true
                                end) of
                                    true ->
                                        case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xar_erl_type_safe_p(al_car(al_cdr(Args)), Env, Stbl, Tpset, SafeSet);
                                            false -> true
                                        end;
                                    false -> nil
                                end;
                                false -> case (Hn =:= "struct") of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                        true -> xar_erl_type_safe_p(al_car(Args), Env, Stbl, Tpset, SafeSet);
                                        false -> true
                                    end;
                                    false -> case (Hn =:= "or") of
                                        true -> case al_truthy(xar_proper_list_p(Args)) of
                                            true ->
                                                xar_erl_type_safe_list_p(Args, Env, Stbl, Tpset, SafeSet);
                                            false -> nil
                                        end;
                                        false -> case (Hn =:= "pid") of
                                            true -> true;
                                            false -> case al_truthy(xar_prim_vec_head_p(Hn)) of
                                                true -> (xar_prim_vec_len(Args) >= 0);
                                                false -> {values, Tatom_1, IsRem_1} = xar_erl_resolve_type_atom(RawHd, Env, Stbl),
                                                Vargs = xar_strip_eff_type_args(Args, string:lowercase(al_str(al_car(Ty))), Stbl, xar_env_to_mod_ctx(Env)),
                                                N = xar_proper_list_len(Vargs),
                                                case (not al_truthy(IsRem_1)) of
                                                    true ->
                                                        case (N >= 0) of
                                                            true ->
                                                                case maps:is_key((Tatom_1 ++ "/" ++ al_str(N)), SafeSet) of
                                                                    true ->
                                                                        xar_erl_type_safe_list_p(Vargs, Env, Stbl, Tpset, SafeSet);
                                                                    false -> nil
                                                                end;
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
                end
            end;
            false -> true
        end
    end.

%% Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys.
xar_erl_collect_type_aliases_loop(Forms, Env, Stbl, PosPfx, Idx, Builtins, Seen, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, lists:reverse(Acc), Seen};
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            Nidx = al_wrap((Idx + 1)),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_erl_collect_type_aliases_loop(Rem, Env, Stbl, PosPfx, Nidx, Builtins, Seen, Acc);
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    case (Hn =:= "import") of
                        true -> xar_erl_collect_type_aliases_loop(
                            Rem,
                            xar_erl_env_apply_import(Env, F, Stbl),
                            Stbl,
                            PosPfx,
                            Nidx,
                            Builtins,
                            Seen,
                            Acc
                        );
                        false -> case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                            true -> Mlow = string:lowercase(al_str(al_car(al_cdr(F)))),
                            Cpfx = case (PosPfx =:= "t:") of
                                true -> ("m:" ++ al_str(Idx) ++ ":");
                                false -> (PosPfx ++ al_str(Idx) ++ ":")
                            end,
                            Menv = xar_erl_env_with_mod(Env, Mlow, #{}, #{}),
                            {values, SubEntries, Seen1} = xar_erl_collect_type_aliases_loop(al_cdr(al_cdr(F)), Menv, Stbl, Cpfx, 0, Builtins, Seen, nil),
                            xar_erl_collect_type_aliases_loop(
                                Rem,
                                Env,
                                Stbl,
                                PosPfx,
                                Nidx,
                                Builtins,
                                Seen1,
                                xar_rev_append(SubEntries, Acc)
                            );
                            false -> case ((Hn =:= "type") andalso
                                (Flen >= 3) andalso
                                (is_atom(al_car(al_cdr(F))) orelse
                                    (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                                true -> {values, _Tsym, Traw, Tparams0} = xar_split_type_hdr(al_car(al_cdr(F))),
                                {values, Tparams, _Evs} = xar_partition_tparams(Tparams0),
                                Kw = xar_erl_env_kw(Env),
                                Cm = xar_erl_env_curmod(Env),
                                Tatom = xar_erl_flat_fn_name(Traw, Cm, Kw, Stbl),
                                Arity = xar_proper_list_len(Tparams),
                                TaKey = (Tatom ++ "/" ++ al_str(Arity)),
                                PosKey = (PosPfx ++ al_str(Idx)),
                                DupTp = xar_erl_tparams_dup_p(Tparams, #{}),
                                case (al_truthy(DupTp) orelse maps:is_key(TaKey, Seen) orelse maps:is_key(TaKey, Builtins)) of
                                    true -> xar_erl_collect_type_aliases_loop(Rem, Env, Stbl, PosPfx, Nidx, Builtins, Seen, Acc);
                                    false ->
                                        xar_erl_collect_type_aliases_loop(
                                            Rem,
                                            Env,
                                            Stbl,
                                            PosPfx,
                                            Nidx,
                                            Builtins,
                                            al_put(Seen, TaKey, true),
                                            al_cons(al_vec([TaKey, PosKey, Tparams, al_car(al_cdr(al_cdr(F))), Env]), Acc)
                                        )
                                end;
                                false -> xar_erl_collect_type_aliases_loop(Rem, Env, Stbl, PosPfx, Nidx, Builtins, Seen, Acc)
                            end
                        end
                    end
            end
    end.

%% Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`.
xar_erl_filter_safe_once(Entries, Stbl, SafeSet, NextSet, Dropped) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> {values, NextSet, Dropped};
        false ->
            E = al_car(Entries),
            TaKey = al_at(E, 0),
            Tparams = al_at(E, 2),
            Target = al_at(E, 3),
            Eenv = al_at(E, 4),
            case (not maps:is_key(TaKey, SafeSet)) of
                true -> xar_erl_filter_safe_once(al_cdr(Entries), Stbl, SafeSet, NextSet, Dropped);
                false ->
                    Tpset = case (Tparams =:= nil orelse Tparams =:= []) of
                        true -> nil;
                        false -> xar_tparam_strs_to_set(Tparams, #{})
                    end,
                    case al_truthy(xar_erl_type_safe_p(Target, Eenv, Stbl, Tpset, SafeSet)) of
                        true -> xar_erl_filter_safe_once(al_cdr(Entries), Stbl, SafeSet, al_put(NextSet, TaKey, true), Dropped);
                        false -> xar_erl_filter_safe_once(al_cdr(Entries), Stbl, SafeSet, NextSet, true)
                    end
            end
    end.

%% Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases.
xar_erl_compute_safe_types(Entries, Stbl, SafeSet) ->
    {values, NextSet, Dropped} = xar_erl_filter_safe_once(Entries, Stbl, SafeSet, #{}, nil),
    case al_truthy(Dropped) of
        true -> xar_erl_compute_safe_types(Entries, Stbl, NextSet);
        false -> NextSet
    end.

%% Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases.
xar_erl_finalize_safe_types(Entries, SafeSet, SafePos, ExpAcc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> {values, SafePos, lists:reverse(ExpAcc)};
        false ->
            E = al_car(Entries),
            TaKey = al_at(E, 0),
            PosKey = al_at(E, 1),
            case maps:is_key(TaKey, SafeSet) of
                true ->
                    xar_erl_finalize_safe_types(
                        al_cdr(Entries),
                        SafeSet,
                        al_put(SafePos, PosKey, true),
                        al_cons(TaKey, ExpAcc)
                    );
                false -> xar_erl_finalize_safe_types(al_cdr(Entries), SafeSet, SafePos, ExpAcc)
            end
    end.

%% Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise.
xar_erl_render_type_alias(Form, Env, Stbl, Doc, Annotate, PosKey) ->
    {values, _Tsym, TnameRaw, Tparams0} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Tparams, _Evs} = xar_partition_tparams(Tparams0),
    TargetTy = al_car(al_cdr(al_cdr(Form))),
    Kw = xar_erl_env_kw(Env),
    Cm = xar_erl_env_curmod(Env),
    Tatom = xar_erl_flat_fn_name(TnameRaw, Cm, Kw, Stbl),
    Tpset = case (Tparams =:= nil orelse Tparams =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Tparams, #{})
    end,
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Tvars = xar_erl_alias_tparams_vars(Tparams, TargetTy, nil),
    Rhs = xar_erl_render_type(TargetTy, Env, StblTp, Tpset),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(Form);
        false -> ""
    end,
    Spos = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__erl_safe_pos", Stbl, nil)
    end,
    Pfx = case ((not (Spos =:= nil orelse Spos =:= [])) andalso maps:is_key(PosKey, Spos)) of
        true -> "-type ";
        false -> "%% -type "
    end,
    (Ann ++ Doc ++ Pfx ++ Tatom ++ "(" ++ string_join(Tvars, ", ") ++ ") :: " ++ Rhs ++ ".\n\n").

%% Apply (import ...) to Erlang env
xar_erl_env_apply_import(Env, F, Stbl) ->
    case (not (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F))))) of
        true -> Env;
        false ->
            Tm = string:lowercase(al_str(al_car(al_cdr(F)))),
            {values, HasAl, Alias, HasOn, Onlys} = xar_parse_import_opts(al_cdr(al_cdr(F)), nil, nil, nil, nil),
            Apfx = case al_truthy(HasAl) of
                true -> string:lowercase(al_str(Alias));
                false -> Tm
            end,
            Al1 = al_put(xar_erl_env_aliases(Env), Apfx, Tm),
            Uq0 = xar_erl_env_unqual(Env),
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
            xar_erl_env_with_mod(Env, xar_erl_env_curmod(Env), Al1, Uq1)
    end.

%% Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys.
xar_erl_render_forms_loop(Forms, Env, Stbl, Docs, DocPfx, PosPfx, Idx, Annotate, RecAcc, TypeAcc, FnAcc, TopAcc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, RecAcc, TypeAcc, FnAcc, TopAcc};
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            Nidx = al_wrap((Idx + 1)),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true ->
                    xar_erl_render_forms_loop(
                        Rem,
                        Env,
                        Stbl,
                        Docs,
                        DocPfx,
                        PosPfx,
                        Nidx,
                        Annotate,
                        RecAcc,
                        TypeAcc,
                        FnAcc,
                        al_cons(F, TopAcc)
                    );
                false ->
                    Hn = al_str(al_car(F)),
                    Flen = xar_proper_list_len(F),
                    Doc = xar_render_docblock_for(F, Docs, DocPfx, Idx, "erl"),
                    case ((Flen >= 3) andalso
                        ((((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                                al_truthy(xar_fn_hdr_p(al_car(al_cdr(F))))) orelse
                            ((Hn =:= "defmacro") andalso is_atom(al_car(al_cdr(F)))))) of
                        true -> Code = xar_erl_render_defun(
                            F,
                            xar_str_eq2(Hn, "def-", "defun-local"),
                            (Hn =:= "defmacro"),
                            Env,
                            Stbl,
                            Doc,
                            Annotate
                        ),
                        xar_erl_render_forms_loop(
                            Rem,
                            Env,
                            Stbl,
                            Docs,
                            DocPfx,
                            PosPfx,
                            Nidx,
                            Annotate,
                            RecAcc,
                            TypeAcc,
                            al_cons(Code, FnAcc),
                            TopAcc
                        );
                        false -> case (al_truthy(xar_str_eq2(Hn, "struct", "defstruct")) andalso
                            (Flen >= 2) andalso
                            (is_atom(al_car(al_cdr(F))) orelse
                                (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                            true -> {values, Rdecl, Hcode, Funs2} = xar_erl_render_struct(F, Env, Stbl, Doc, Annotate),
                            Env2 = xar_erl_env_make(
                                xar_erl_env_rmap(Env),
                                xar_erl_env_used(Env),
                                xar_erl_env_kw(Env),
                                xar_erl_env_curmod(Env),
                                xar_erl_env_aliases(Env),
                                xar_erl_env_unqual(Env),
                                Funs2,
                                xar_erl_env_vars(Env)
                            ),
                            xar_erl_render_forms_loop(
                                Rem,
                                Env2,
                                Stbl,
                                Docs,
                                DocPfx,
                                PosPfx,
                                Nidx,
                                Annotate,
                                al_cons(Rdecl, RecAcc),
                                TypeAcc,
                                case (al_len(Hcode) =:= 0) of
                                    true -> FnAcc;
                                    false -> al_cons(Hcode, FnAcc)
                                end,
                                TopAcc
                            );
                            false -> case ((Hn =:= "data") andalso
                                (Flen >= 2) andalso
                                (is_atom(al_car(al_cdr(F))) orelse
                                    (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                                true -> Tdecl = xar_erl_render_data(F, Env, Stbl, Doc, Annotate),
                                xar_erl_render_forms_loop(
                                    Rem,
                                    Env,
                                    Stbl,
                                    Docs,
                                    DocPfx,
                                    PosPfx,
                                    Nidx,
                                    Annotate,
                                    RecAcc,
                                    al_cons(Tdecl, TypeAcc),
                                    FnAcc,
                                    TopAcc
                                );
                                false -> case ((Hn =:= "type") andalso
                                    (Flen >= 3) andalso
                                    (is_atom(al_car(al_cdr(F))) orelse
                                        (al_pairp(al_car(al_cdr(F))) andalso is_atom(al_car(al_car(al_cdr(F))))))) of
                                    true -> Tdecl_1 = xar_erl_render_type_alias(F, Env, Stbl, Doc, Annotate, (PosPfx ++ al_str(Idx))),
                                    xar_erl_render_forms_loop(
                                        Rem,
                                        Env,
                                        Stbl,
                                        Docs,
                                        DocPfx,
                                        PosPfx,
                                        Nidx,
                                        Annotate,
                                        RecAcc,
                                        al_cons(Tdecl_1, TypeAcc),
                                        FnAcc,
                                        TopAcc
                                    );
                                    false -> case ((Hn =:= "defvar") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                                        true -> Raw = al_str(al_car(al_cdr(F))),
                                        Kw = xar_erl_env_kw(Env),
                                        Cm = xar_erl_env_curmod(Env),
                                        Vfn = xar_erl_flat_fn_name(Raw, Cm, Kw, Stbl),
                                        Init = case (Flen >= 3) of
                                            true -> al_car(al_cdr(al_cdr(F)));
                                            false -> nil
                                        end,
                                        Ann = case al_truthy(Annotate) of
                                            true -> xar_erl_annotate_line(F);
                                            false -> ""
                                        end,
                                        {values, Istr, _U} = xar_erl_expr(Init, Env, Stbl, true, 1),
                                        Code_1 = (Ann ++ Vfn ++ "() ->\n    " ++ Istr ++ ".\n\n"),
                                        xar_erl_render_forms_loop(
                                            Rem,
                                            Env,
                                            Stbl,
                                            Docs,
                                            DocPfx,
                                            PosPfx,
                                            Nidx,
                                            Annotate,
                                            RecAcc,
                                            TypeAcc,
                                            al_cons(Code_1, FnAcc),
                                            TopAcc
                                        );
                                        false -> case al_truthy(xar_trait_form_p(F)) of
                                            true -> Tdecl_2 = xar_erl_render_trait(F, Env, Stbl, Doc, Annotate),
                                            xar_erl_render_forms_loop(
                                                Rem,
                                                Env,
                                                Stbl,
                                                Docs,
                                                DocPfx,
                                                PosPfx,
                                                Nidx,
                                                Annotate,
                                                RecAcc,
                                                al_cons(Tdecl_2, TypeAcc),
                                                FnAcc,
                                                TopAcc
                                            );
                                            false -> case al_truthy(xar_impl_form_p(F)) of
                                                true -> Code_2 = xar_erl_render_impl(F, Env, Stbl, Doc, Annotate),
                                                xar_erl_render_forms_loop(
                                                    Rem,
                                                    Env,
                                                    Stbl,
                                                    Docs,
                                                    DocPfx,
                                                    PosPfx,
                                                    Nidx,
                                                    Annotate,
                                                    RecAcc,
                                                    TypeAcc,
                                                    al_cons(Code_2, FnAcc),
                                                    TopAcc
                                                );
                                                false -> case (Hn =:= "export") of
                                                    true -> xar_erl_render_forms_loop(
                                                        Rem,
                                                        Env,
                                                        Stbl,
                                                        Docs,
                                                        DocPfx,
                                                        PosPfx,
                                                        Nidx,
                                                        Annotate,
                                                        RecAcc,
                                                        TypeAcc,
                                                        FnAcc,
                                                        TopAcc
                                                    );
                                                    false -> case (Hn =:= "extern-c") of
                                                        true -> Code_3 = (Doc ++ xar_render_extern_c(F, xar_env_empty_s("erl", Stbl), "erl")),
                                                        xar_erl_render_forms_loop(
                                                            Rem,
                                                            Env,
                                                            Stbl,
                                                            Docs,
                                                            DocPfx,
                                                            PosPfx,
                                                            Nidx,
                                                            Annotate,
                                                            RecAcc,
                                                            TypeAcc,
                                                            al_cons(Code_3, FnAcc),
                                                            TopAcc
                                                        );
                                                        false -> case (Hn =:= "export-c") of
                                                            true -> Code_4 = (Doc ++ xar_render_export_c(F, xar_env_empty_s("erl", Stbl), "erl")),
                                                            xar_erl_render_forms_loop(
                                                                Rem,
                                                                Env,
                                                                Stbl,
                                                                Docs,
                                                                DocPfx,
                                                                PosPfx,
                                                                Nidx,
                                                                Annotate,
                                                                RecAcc,
                                                                TypeAcc,
                                                                al_cons(Code_4, FnAcc),
                                                                TopAcc
                                                            );
                                                            false -> case (Hn =:= "import") of
                                                                true -> Env2_1 = xar_erl_env_apply_import(Env, F, Stbl),
                                                                xar_erl_render_forms_loop(
                                                                    Rem,
                                                                    Env2_1,
                                                                    Stbl,
                                                                    Docs,
                                                                    DocPfx,
                                                                    PosPfx,
                                                                    Nidx,
                                                                    Annotate,
                                                                    RecAcc,
                                                                    TypeAcc,
                                                                    FnAcc,
                                                                    TopAcc
                                                                );
                                                                false -> case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                                                                    true -> Mraw = al_str(al_car(al_cdr(F))),
                                                                    Mlow = string:lowercase(Mraw),
                                                                    Cpfx = case (DocPfx =:= "t:") of
                                                                        true -> ("m:" ++ al_str(Idx) ++ ":");
                                                                        false -> ""
                                                                    end,
                                                                    Pcpfx = case (PosPfx =:= "t:") of
                                                                        true -> ("m:" ++ al_str(Idx) ++ ":");
                                                                        false -> (PosPfx ++ al_str(Idx) ++ ":")
                                                                    end,
                                                                    Mhdr = (Doc ++ "% module " ++ xar_sanitize_comment(Mraw, nil) ++ "\n\n"),
                                                                    Menv = xar_erl_env_with_mod(Env, Mlow, #{}, #{}),
                                                                    {values, R1, T1, F1, Top1} = xar_erl_render_forms_loop(
                                                                        al_cdr(al_cdr(F)),
                                                                        Menv,
                                                                        Stbl,
                                                                        Docs,
                                                                        Cpfx,
                                                                        Pcpfx,
                                                                        0,
                                                                        Annotate,
                                                                        RecAcc,
                                                                        TypeAcc,
                                                                        al_cons(Mhdr, FnAcc),
                                                                        TopAcc
                                                                    ),
                                                                    xar_erl_render_forms_loop(Rem, Env, Stbl, Docs, DocPfx, PosPfx, Nidx, Annotate, R1, T1, F1, Top1);
                                                                    false -> xar_erl_render_forms_loop(
                                                                        Rem,
                                                                        Env,
                                                                        Stbl,
                                                                        Docs,
                                                                        DocPfx,
                                                                        PosPfx,
                                                                        Nidx,
                                                                        Annotate,
                                                                        RecAcc,
                                                                        TypeAcc,
                                                                        FnAcc,
                                                                        al_cons(F, TopAcc)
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

%% Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`).
xar_erl_helpers_used(Body) ->
    U0 = xar_list_to_set(xar_helpers_used_loop(xar_erl_helper_names(), Body, nil)),
    U1 = case maps:is_key("al_assert", U0) of
        true -> al_put(U0, "al_truthy", true);
        false -> U0
    end,
    U2 = case maps:is_key("al_f64", U1) of
        true -> al_put(U1, "al_int", true);
        false -> U1
    end,
    U2.

%% Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module.
xar_erl_render_helpers(Body) ->
    Used = xar_erl_helpers_used(Body),
    case al_null(maps:keys(Used)) of
        true -> "";
        false ->
            ("%% Alien semantics helpers\n\n" ++ case maps:is_key("al_truthy", Used) of
    true -> ("al_truthy(nil) -> false;\n" ++ "al_truthy(false) -> false;\n" ++ "al_truthy(_) -> true.\n\n");
    false -> ""
end ++ case maps:is_key("al_assert", Used) of
    true -> ("al_assert(Cond, Kind) ->\n" ++ "    case al_truthy(Cond) of\n" ++ "        true -> ok;\n" ++ "        false -> erlang:error({contract_failed, Kind})\n" ++ "    end.\n\n");
    false -> ""
end ++ case maps:is_key("al_div", Used) of
    true -> ("al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n" ++ "    Q = A div B,\n" ++ "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n" ++ "        true -> Q - 1;\n" ++ "        false -> Q\n" ++ "    end;\n" ++ "al_div(A, B) when is_float(A), is_float(B) ->\n" ++ "    A / B.\n\n");
    false -> ""
end ++ case maps:is_key("al_mod", Used) of
    true -> ("al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n" ++ "    M = A rem B,\n" ++ "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n" ++ "        true -> M + B;\n" ++ "        false -> M\n" ++ "    end.\n\n");
    false -> ""
end ++ case maps:is_key("al_wrap", Used) of
    true -> ("al_wrap(X) when is_integer(X) ->\n" ++ "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n");
    false -> ""
end ++ case maps:is_key("al_equal", Used) of
    true -> "al_equal(A, B) -> A =:= B.\n\n";
    false -> ""
end ++ case maps:is_key("al_eq", Used) of
    true -> "al_eq(A, B) -> A =:= B.\n\n";
    false -> ""
end ++ case maps:is_key("al_vec", Used) of
    true -> "al_vec(Xs) -> {al_vec, Xs}.\n\n";
    false -> ""
end ++ case maps:is_key("al_at", Used) of
    true -> ("al_at(nil, _) -> nil;\n" ++ "al_at({al_vec, L}, I) ->\n" ++ "    Len = length(L),\n" ++ "    K = case I < 0 of true -> Len + I; false -> I end,\n" ++ "    lists:nth(K + 1, L);\n" ++ "al_at(L, I) when is_list(L) ->\n" ++ "    Len = length(L),\n" ++ "    K = case I < 0 of true -> Len + I; false -> I end,\n" ++ "    lists:nth(K + 1, L).\n\n");
    false -> ""
end ++ case maps:is_key("al_map_get_or", Used) of
    true -> ("al_map_get_or(M, K, D) when is_map(M) ->\n" ++ "    case maps:find(K, M) of\n" ++ "        {ok, V} -> V;\n" ++ "        error -> D\n" ++ "    end;\n" ++ "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n");
    false -> ""
end ++ case maps:is_key("al_vec_get_or", Used) of
    true -> ("al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n" ++ "    Len = length(L),\n" ++ "    K = case I < 0 of true -> Len + I; false -> I end,\n" ++ "    case K >= 0 andalso K < Len of\n" ++ "        true -> lists:nth(K + 1, L);\n" ++ "        false -> D\n" ++ "    end;\n" ++ "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n");
    false -> ""
end ++ case maps:is_key("al_list_head_or", Used) of
    true -> ("al_list_head_or(nil, D) -> D;\n" ++ "al_list_head_or([], D) -> D;\n" ++ "al_list_head_or([H | _], _) -> H;\n" ++ "al_list_head_or(_, _) -> erlang:error(badarg).\n\n");
    false -> ""
end ++ case maps:is_key("al_try_parse_lisp", Used) of
    true -> ("al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n" ++ "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n");
    false -> ""
end ++ case maps:is_key("al_put", Used) of
    true -> ("al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n" ++ "al_put({al_vec, L}, I, V) ->\n" ++ "    Len = length(L),\n" ++ "    K = case I < 0 of true -> Len + I; false -> I end,\n" ++ "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n" ++ "    {al_vec, Prefix ++ [V | Suffix]}.\n\n");
    false -> ""
end ++ case maps:is_key("al_len", Used) of
    true -> ("al_len(nil) -> 0;\n" ++ "al_len({al_vec, L}) -> length(L);\n" ++ "al_len(M) when is_map(M) -> map_size(M);\n" ++ "al_len(L) when is_list(L) -> length(L);\n" ++ "al_len(B) when is_binary(B) -> byte_size(B).\n\n");
    false -> ""
end ++ case maps:is_key("al_sub", Used) of
    true -> ("al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n" ++ "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n");
    false -> ""
end ++ case maps:is_key("al_nth", Used) of
    true -> ("al_nth(I, L) when is_list(L), I >= 0 ->\n" ++ "    case I < length(L) of\n" ++ "        true -> lists:nth(I + 1, L);\n" ++ "        false -> nil\n" ++ "    end;\n" ++ "al_nth(_, _) -> nil.\n\n");
    false -> ""
end ++ case maps:is_key("al_cons", Used) of
    true -> ("al_cons(H, nil) -> [H];\n" ++ "al_cons(H, T) -> [H | T].\n\n");
    false -> ""
end ++ case maps:is_key("al_car", Used) of
    true -> ("al_car([H | _]) -> H;\n" ++ "al_car(_) -> nil.\n\n");
    false -> ""
end ++ case maps:is_key("al_cdr", Used) of
    true -> ("al_cdr([_ | T]) -> T;\n" ++ "al_cdr(_) -> nil.\n\n");
    false -> ""
end ++ case maps:is_key("al_str", Used) of
    true -> ("al_str(X) when is_integer(X) -> integer_to_list(X);\n" ++ "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n" ++ "al_str(X) when is_atom(X) -> atom_to_list(X);\n" ++ "al_str(X) when is_list(X) -> X;\n" ++ "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n");
    false -> ""
end ++ case maps:is_key("al_int", Used) of
    true -> ("al_int(X) when is_integer(X) -> X;\n" ++ "al_int(X) when is_float(X) -> trunc(X);\n" ++ "al_int(S) when is_list(S) ->\n" ++ "    case string:to_integer(string:trim(S, leading)) of\n" ++ "        {N, _} when is_integer(N) -> N;\n" ++ "        _ -> 0\n" ++ "    end.\n\n");
    false -> ""
end ++ case maps:is_key("al_f64", Used) of
    true -> ("al_f64(X) when is_float(X) -> X;\n" ++ "al_f64(X) when is_integer(X) ->\n" ++ "    try float(X)\n" ++ "    catch\n" ++ "        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;\n" ++ "        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end\n" ++ "    end;\n" ++ "al_f64(S) when is_list(S) ->\n" ++ "    case string:to_float(S) of\n" ++ "        {F, _} when is_float(F) -> F;\n" ++ "        _ -> al_f64(al_int(S))\n" ++ "    end.\n\n");
    false -> ""
end ++ case maps:is_key("al_sym", Used) of
    true -> ("al_sym(S) when is_list(S) -> list_to_atom(S);\n" ++ "al_sym(A) when is_atom(A) -> A.\n\n");
    false -> ""
end ++ case maps:is_key("al_vec_sum", Used) of
    true -> ("al_vec_sum({al_vec, L}) -> lists:sum(L);\n" ++ "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n");
    false -> ""
end ++ case maps:is_key("al_apply", Used) of
    true -> "al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n";
    false -> ""
end ++ case maps:is_key("al_future", Used) of
    true -> ("al_future(Thunk) ->\n" ++ "    Ref = make_ref(),\n" ++ "    Parent = self(),\n" ++ "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n" ++ "    {al_future, Ref}.\n\n");
    false -> ""
end ++ case maps:is_key("al_force", Used) of
    true -> ("al_force({al_future, Ref}) ->\n" ++ "    receive {Ref, Val} -> Val end.\n\n");
    false -> ""
end ++ case maps:is_key("al_try", Used) of
    true -> ("al_try(Thunk) ->\n" ++ "    try {al_vec, [ok, Thunk()]}\n" ++ "    catch _:Reason -> {al_vec, [err, Reason]}\n" ++ "    end.\n\n");
    false -> ""
end ++ case maps:is_key("al_while", Used) of
    true -> ("al_while(Cond, Body) ->\n" ++ "    case Cond() of\n" ++ "        true -> Body(), al_while(Cond, Body);\n" ++ "        false -> nil\n" ++ "    end.\n\n");
    false -> ""
end ++ case maps:is_key("al_pairp", Used) of
    true -> ("al_pairp([_ | _]) -> true;\n" ++ "al_pairp(_) -> false.\n\n");
    false -> ""
end ++ case maps:is_key("al_null", Used) of
    true -> ("al_null(nil) -> true;\n" ++ "al_null([]) -> true;\n" ++ "al_null(_) -> false.\n\n");
    false -> ""
end ++ case maps:is_key("al_vecp", Used) of
    true -> ("al_vecp({al_vec, _}) -> true;\n" ++ "al_vecp(_) -> false.\n\n");
    false -> ""
end ++ case maps:is_key("al_futurep", Used) of
    true -> ("al_futurep({al_future, _}) -> true;\n" ++ "al_futurep(_) -> false.\n\n");
    false -> ""
end)
    end.

%% Render the parameter types of a trait method header for an Erlang callback comment.
% -spec xar_erl_trait_ptys(any(), any(), any(), any(), xar_strlist()) -> string().
xar_erl_trait_ptys(Params, Env, Stbl, Tpset, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> string_join(lists:reverse(Acc), ", ");
        false ->
            {values, _Ps, HasTy, Ty} = xar_split_typed_item(al_car(Params)),
            xar_erl_trait_ptys(
                al_cdr(Params),
                Env,
                Stbl,
                Tpset,
                al_cons(case al_truthy(HasTy) of
                    true -> xar_erl_render_type(Ty, Env, Stbl, Tpset);
                    false -> "any()"
                end, Acc)
            )
    end.

%% Emit one `-callback` comment per trait method, the Erlang reading of the contract each impl meets.
% -spec xar_erl_trait_callbacks(any(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_erl_trait_callbacks(Ms, Env, Stbl, Kw, Tpset, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Mraw, Params, HasRet, Ret} = xar_trait_method_parts(al_car(Ms)),
            xar_erl_trait_callbacks(
                al_cdr(Ms),
                Env,
                Stbl,
                Kw,
                Tpset,
                al_cons(("% -callback " ++ xar_erl_flat_fn_name(Mraw, nil, Kw, Stbl) ++ "(" ++ xar_erl_trait_ptys(Params, Env, Stbl, Tpset, nil) ++ ") -> " ++ case al_truthy(HasRet) of
                    true -> xar_erl_render_type(Ret, Env, Stbl, Tpset);
                    false -> "any()"
                end ++ ".\n"), Acc)
            )
    end.

%% Render a Wave-T9C trait in Erlang: a commented callback block, since the dispatch itself is
%% resolved before any Erlang code exists.
xar_erl_render_trait(F, Env, Stbl, Doc, Annotate) ->
    {values, Traw, Tyvar} = xar_trait_hdr(F),
    Kw = xar_erl_env_kw(Env),
    Tname = al_map_get_or(Stbl, ("__trait_pascal_" ++ string:lowercase(Traw)), Traw),
    Tpset = case (Tyvar =:= "") of
        true -> nil;
        false -> xar_tparam_strs_to_set([Tyvar], #{})
    end,
    StblTp = xar_stbl_with_tpset(Stbl, Tpset),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(F);
        false -> ""
    end,
    (Doc ++ Ann ++ "% " ++ xar_sanitize_comment(xar_trait_note(Tname), nil) ++ "\n" ++ xar_erl_trait_callbacks(xar_trait_methods(F), Env, StblTp, Kw, Tpset, nil) ++ "\n").

%% Append an Erlang first-element guard on `{al_vec, L}` containers so `(vec i64 4)` and
%% `(f64-vec 4)` stay disjoint regardless of impl declaration order.
% -spec xar_erl_vec_elem_guard(string(), string(), string()) -> string().
xar_erl_vec_elem_guard(Base, Vn, Elem) ->
    case (Elem =:= "f64") of
        true -> (Base ++ ", (element(2, " ++ Vn ++ ") =:= [] orelse is_float(hd(element(2, " ++ Vn ++ "))))");
        false -> case (Elem =:= "i64") of
            true -> (Base ++ ", (element(2, " ++ Vn ++ ") =:= [] orelse is_integer(hd(element(2, " ++ Vn ++ "))))");
            false -> case (Elem =:= "bool") of
                true -> (Base ++ ", (element(2, " ++ Vn ++ ") =:= [] orelse is_boolean(hd(element(2, " ++ Vn ++ "))) orelse hd(element(2, " ++ Vn ++ ")) =:= nil)");
                false -> case (Elem =:= "str") of
                    true -> (Base ++ ", (element(2, " ++ Vn ++ ") =:= [] orelse is_list(hd(element(2, " ++ Vn ++ "))))");
                    false -> Base
                end
            end
        end
    end.

%% Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
%% ADT key in `stbl` using Erlang's module scope, aliases, and unqualified imports.
% -spec xar_erl_impl_resolve_tkey(string(), any(), any()) -> any().
xar_erl_impl_resolve_tkey(Tlab, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (al_len(Tlab) =:= 0)) of
        true -> nil;
        false ->
            N = al_len(Tlab),
            Sl = xar_last_slash_loop(Tlab, 0, N, -1),
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                true ->
                    Pfx = string:lowercase(al_sub(Tlab, 0, Sl)),
                    Meml = string:lowercase(al_sub(Tlab, al_wrap((Sl + 1)), N)),
                    Al = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_erl_env_aliases(Env)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> al_map_get_or(Al, Pfx, Pfx)
                    end,
                    Qk = (Tm ++ "/" ++ Meml),
                    case (maps:is_key(("__is_struct_" ++ Qk), Stbl) orelse maps:is_key(("__adt_vraws_" ++ Qk), Stbl)) of
                        true -> Qk;
                        false -> nil
                    end;
                false ->
                    Cm = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_erl_env_curmod(Env)
                    end,
                    Uq = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_erl_env_unqual(Env)
                    end,
                    Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                        true -> nil;
                        false -> maps:get(Tlab, Uq, nil)
                    end,
                    Ck = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> (Cm ++ "/" ++ Tlab)
                    end,
                    Uk = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                        true -> nil;
                        false -> (Tm_1 ++ "/" ++ Tlab)
                    end,
                    case ((not (Ck =:= nil orelse Ck =:= [])) andalso
                        (maps:is_key(("__is_struct_" ++ Ck), Stbl) orelse maps:is_key(("__adt_vraws_" ++ Ck), Stbl))) of
                        true -> Ck;
                        false -> case ((not (Uk =:= nil orelse Uk =:= [])) andalso
                            (maps:is_key(("__is_struct_" ++ Uk), Stbl) orelse maps:is_key(("__adt_vraws_" ++ Uk), Stbl))) of
                            true -> Uk;
                            false -> case (maps:is_key(("__is_struct_" ++ Tlab), Stbl) orelse maps:is_key(("__adt_vraws_" ++ Tlab), Stbl)) of
                                true -> Tlab;
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Build `element(1, X) =:= <tag>` disjuncts for every variant of an Erlang ADT tuple guard.
% -spec xar_erl_adt_tag_checks(any(), string(), any(), any()) -> any().
xar_erl_adt_tag_checks(Vraws, Vn, Kw, Acc) ->
    case (not (is_list(Vraws) andalso Vraws =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Tag = xar_erl_adt_tag(al_car(Vraws), Kw),
            xar_erl_adt_tag_checks(
                al_cdr(Vraws),
                Vn,
                Kw,
                al_cons(("element(1, " ++ Vn ++ ") =:= " ++ Tag), Acc)
            )
    end.

%% Compute the Erlang record atom for a resolved struct key (`point` or `m/point`).
% -spec xar_erl_struct_key_atom(string(), any(), any()) -> string().
xar_erl_struct_key_atom(Tkey, Kw, Stbl) ->
    Sl = xar_last_slash_loop(Tkey, 0, al_len(Tkey), -1),
    case ((Sl > 0) andalso
        (al_wrap((Sl + 1)) < al_len(Tkey)) andalso
        al_truthy(xar_mod_has_type_p(al_sub(Tkey, 0, Sl), al_sub(Tkey, al_wrap((Sl + 1)), al_len(Tkey)), Stbl))) of
        true -> xar_erl_flat_fn_name(al_sub(Tkey, al_wrap((Sl + 1)), al_len(Tkey)), al_sub(Tkey, 0, Sl), Kw, Stbl);
        false -> xar_erl_flat_fn_name(Tkey, nil, Kw, Stbl)
    end.

%% Erlang guard testing one impl's concrete type (including primitives, nil-inclusive booleans,
%% non-boolean symbols, structs, ADTs, `{al_vec, L}` vectors, and length-indexed vectors), or `""`
%% when the type has no cheap guard and becomes the catch-all.
% -spec xar_erl_type_guard(any(), string(), any(), any()) -> string().
xar_erl_type_guard(Ty, Vn, Env, Stbl) ->
    Tlab = xar_ty_head_label(Ty),
    Vlen = xar_ty_sized_len(Ty),
    Elem = xar_ty_elem_head(Ty),
    Kw = case (Env =:= nil orelse Env =:= []) of
        true -> nil;
        false -> xar_erl_env_kw(Env)
    end,
    Tkey = xar_erl_impl_resolve_tkey(Tlab, Env, Stbl),
    Vraws = case (Tkey =:= nil orelse Tkey =:= []) of
        true -> nil;
        false -> maps:get(("__adt_vraws_" ++ Tkey), Stbl, nil)
    end,
    IsStruct = ((not (Tkey =:= nil orelse Tkey =:= [])) andalso maps:is_key(("__is_struct_" ++ Tkey), Stbl)),
    case (Tlab =:= "i64") of
        true -> ("is_integer(" ++ Vn ++ ")");
        false -> case (Tlab =:= "f64") of
            true -> ("is_float(" ++ Vn ++ ")");
            false -> case (Tlab =:= "bool") of
                true -> ("(is_boolean(" ++ Vn ++ ") orelse " ++ Vn ++ " =:= nil)");
                false -> case ((Tlab =:= "f64-vec") orelse (Tlab =:= "f32-vec")) of
                    true -> Base = ("is_tuple(" ++ Vn ++ "), tuple_size(" ++ Vn ++ ") =:= 2, element(1, " ++ Vn ++ ") =:= al_vec, is_list(element(2, " ++ Vn ++ "))"),
                    Lchk = case (Vlen >= 0) of
                        true -> (", length(element(2, " ++ Vn ++ ")) =:= " ++ al_str(Vlen));
                        false -> ""
                    end,
                    xar_erl_vec_elem_guard((Base ++ Lchk), Vn, "f64");
                    false -> case ((Tlab =:= "i64-vec") orelse (Tlab =:= "i32-vec") orelse (Tlab =:= "u8-vec")) of
                        true -> Base_1 = ("is_tuple(" ++ Vn ++ "), tuple_size(" ++ Vn ++ ") =:= 2, element(1, " ++ Vn ++ ") =:= al_vec, is_list(element(2, " ++ Vn ++ "))"),
                        Lchk_1 = case (Vlen >= 0) of
                            true -> (", length(element(2, " ++ Vn ++ ")) =:= " ++ al_str(Vlen));
                            false -> ""
                        end,
                        xar_erl_vec_elem_guard((Base_1 ++ Lchk_1), Vn, "i64");
                        false -> case ((Tlab =:= "vec") orelse (Tlab =:= "pvec")) of
                            true -> Base_2 = ("is_tuple(" ++ Vn ++ "), tuple_size(" ++ Vn ++ ") =:= 2, element(1, " ++ Vn ++ ") =:= al_vec, is_list(element(2, " ++ Vn ++ "))"),
                            Lchk_2 = case (Vlen >= 0) of
                                true -> (", length(element(2, " ++ Vn ++ ")) =:= " ++ al_str(Vlen));
                                false -> ""
                            end,
                            xar_erl_vec_elem_guard((Base_2 ++ Lchk_2), Vn, Elem);
                            false -> case ((Tlab =:= "str") orelse (Tlab =:= "list")) of
                                true -> ("is_list(" ++ Vn ++ ")");
                                false -> case (Tlab =:= "sym") of
                                    true -> ("is_atom(" ++ Vn ++ ") andalso not is_boolean(" ++ Vn ++ ") andalso " ++ Vn ++ " =/= nil");
                                    false -> case (Tlab =:= "map") of
                                        true -> ("is_map(" ++ Vn ++ ")");
                                        false -> case al_truthy(IsStruct) of
                                            true -> Rname = xar_erl_struct_key_atom(Tkey, Kw, Stbl),
                                            ("is_tuple(" ++ Vn ++ "), tuple_size(" ++ Vn ++ ") >= 1, element(1, " ++ Vn ++ ") =:= " ++ Rname);
                                            false -> case (not (Vraws =:= nil orelse Vraws =:= [])) of
                                                true -> Chks = xar_erl_adt_tag_checks(Vraws, Vn, Kw, nil),
                                                case (Chks =:= nil orelse Chks =:= []) of
                                                    true -> "";
                                                    false -> case al_null(al_cdr(Chks)) of
                                                        true -> ("is_tuple(" ++ Vn ++ "), tuple_size(" ++ Vn ++ ") >= 1, " ++ al_car(Chks));
                                                        false -> ("is_tuple(" ++ Vn ++ "), tuple_size(" ++ Vn ++ ") >= 1, (" ++ string_join(Chks, " orelse ") ++ ")")
                                                    end
                                                end;
                                                false -> ""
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

%% Split Erlang impls into those with a guard and those without, so the unguarded one lands last.
% -spec xar_erl_split_guarded(any(), string(), any(), any(), any(), any()) -> any().
xar_erl_split_guarded(Impls, Vn, Env, Stbl, AccG, AccU) ->
    case (Impls =:= nil orelse Impls =:= []) of
        true -> {values, lists:reverse(AccG), lists:reverse(AccU)};
        false ->
            {values, _Tr, Ty} = xar_impl_hdr(al_car(Impls)),
            case (al_len(xar_erl_type_guard(Ty, Vn, Env, Stbl)) =:= 0) of
                true -> xar_erl_split_guarded(al_cdr(Impls), Vn, Env, Stbl, AccG, al_cons(al_car(Impls), AccU));
                false -> xar_erl_split_guarded(al_cdr(Impls), Vn, Env, Stbl, al_cons(al_car(Impls), AccG), AccU)
            end
    end.

%% Order Erlang dispatch impls: every guarded clause first, then the single catch-all clause.
% -spec xar_erl_order_impls(any(), string(), any(), any()) -> any().
xar_erl_order_impls(Impls, Vn, Env, Stbl) ->
    {values, G, U} = xar_erl_split_guarded(Impls, Vn, Env, Stbl, nil, nil),
    case (U =:= nil orelse U =:= []) of
        true -> G;
        false -> xar_append_fast(G, [al_car(U)])
    end.

%% Erlang variable names of a parameter list, the arguments a dispatch clause threads through.
% -spec xar_erl_param_vars(any(), xar_strlist()) -> xar_strlist().
xar_erl_param_vars(Params, Acc) ->
    case (not (is_list(Params) andalso Params =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            {values, Psym, _Ht, _Ty} = xar_split_typed_item(al_car(Params)),
            xar_erl_param_vars(al_cdr(Params), al_cons(xar_erl_var_base(al_str(Psym)), Acc))
    end.

%% Emit the guarded clauses of an Erlang trait-method dispatcher, the last impl staying unguarded so
%% the function is total.
% -spec xar_erl_dispatch_clauses(string(), string(), any(), xar_strlist(), string(), any(), any(), any(), xar_strlist()) -> string().
xar_erl_dispatch_clauses(Nm, Mlow, Impls, Vars, Vn, Env, Kw, Stbl, Acc) ->
    case (Impls =:= nil orelse Impls =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Traw, Ty} = xar_impl_hdr(al_car(Impls)),
            Last = al_null(al_cdr(Impls)),
            G = case al_truthy(Last) of
                true -> "";
                false -> xar_erl_type_guard(Ty, Vn, Env, Stbl)
            end,
            Call = (xar_erl_flat_fn_name(
    (xar_impl_base_raw(Traw, Ty) ++ "-" ++ Mlow),
    maps:get("__erl_disp_mod", Stbl, nil),
    Kw,
    Stbl
) ++ "(" ++ string_join(Vars, ", ") ++ ")"),
            Head = (Nm ++ "(" ++ string_join(Vars, ", ") ++ ")" ++ case (al_len(G) =:= 0) of
    true -> "";
    false -> (" when " ++ G)
end ++ " ->\n    " ++ Call ++ case al_truthy(Last) of
    true -> ".\n\n";
    false -> ";\n"
end),
            xar_erl_dispatch_clauses(Nm, Mlow, al_cdr(Impls), Vars, Vn, Env, Kw, Stbl, al_cons(Head, Acc))
    end.

%% Render the Erlang dispatchers of a trait's multi-impl methods as one guarded multi-clause
%% function each, the idiomatic Erlang stand-in for a dispatch Alien already resolved.
% -spec xar_erl_trait_dispatchers(any(), any(), any(), any(), any(), xar_strlist()) -> string().
xar_erl_trait_dispatchers(Mlows, Tlow, Impls, Env, Stbl, Acc) ->
    case (Mlows =:= nil orelse Mlows =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Mlow = al_car(Mlows),
            Kw = xar_erl_env_kw(Env),
            Defs = xar_filter(Impls, fun(I) -> xar_impl_has_member_p(I, Mlow) end),
            xar_erl_trait_dispatchers(
                al_cdr(Mlows),
                Tlow,
                Impls,
                Env,
                Stbl,
                case ((Defs =:= nil orelse Defs =:= []) orelse
                    al_null(al_cdr(Defs)) orelse
                    (not al_truthy(xar_trait_owns_method_p(Tlow, Mlow, Stbl)))) of
                    true -> Acc;
                    false ->
                        D = al_car(xar_filter(
                    xar_impl_members(al_car(Defs)),
                    fun(M) -> (string:lowercase(xar_impl_member_name(M)) =:= Mlow) end
                )),
                        {values, Params, _Hr, _Rt} = xar_def_sig_parts(D),
                        Vars = xar_erl_param_vars(Params, nil),
                        Didx = xar_trait_dispatch_idx(Mlow, xar_trait_form_of(Tlow, Stbl)),
                        Vn = case ((Didx < 0) orelse (Didx >= xar_proper_list_len(Vars))) of
                            true -> "";
                            false -> al_nth(Didx, Vars)
                        end,
                        Ordered = case (Vn =:= "") of
                            true -> [al_car(Defs)];
                            false -> xar_erl_order_impls(Defs, Vn, Env, Stbl)
                        end,
                        al_cons(("% " ++ xar_sanitize_comment(
                    ("Alien resolves trait method " ++ Mlow ++ " statically; this view dispatches on the implementing argument."),
                    nil
                ) ++ "\n" ++ xar_erl_dispatch_clauses(
                    xar_erl_flat_fn_name(Mlow, xar_erl_env_curmod(Env), Kw, Stbl),
                    Mlow,
                    Ordered,
                    Vars,
                    case (Vn =:= "") of
                        true ->
                            case (Vars =:= nil orelse Vars =:= []) of
                                true -> "X";
                                false -> al_car(Vars)
                            end;
                        false -> Vn
                    end,
                    Env,
                    Kw,
                    Stbl,
                    nil
                )), Acc)
                end
            )
    end.

%% Render every definition one impl expands to with the ordinary Erlang function renderer.
% -spec xar_erl_render_impl_defs(any(), any(), any(), any(), xar_strlist()) -> string().
xar_erl_render_impl_defs(Ds, Env, Stbl, Annotate, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xar_erl_render_impl_defs(
                al_cdr(Ds),
                Env,
                Stbl,
                Annotate,
                al_cons(xar_erl_render_defun(al_car(Ds), nil, nil, Env, Stbl, "", Annotate), Acc)
            )
    end.

%% Render a Wave-T9C impl in Erlang: the per-impl functions plus, at the trait's last impl, the
%% monomorphic forwarders a bare trait-method call resolves through.
xar_erl_render_impl(F, Env, Stbl, Doc, Annotate) ->
    {values, Traw, Ty} = xar_impl_hdr(F),
    Tlow = string:lowercase(Traw),
    Tname = al_map_get_or(Stbl, ("__trait_pascal_" ++ Tlow), Traw),
    Impls = xar_trait_impls(Tlow, Stbl),
    IsLast = xar_impl_is_last_p(F, Impls),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(F);
        false -> ""
    end,
    Defs = xar_append_fast(
        xar_impl_renamed_members(F),
        case al_truthy(IsLast) of
            true -> xar_trait_forwarder_defs(Tlow, Stbl);
            false -> nil
        end
    ),
    Disp = case al_truthy(IsLast) of
        true ->
            xar_erl_trait_dispatchers(
                xar_trait_method_lows(xar_trait_form_of(Tlow, Stbl), Impls),
                Tlow,
                Impls,
                Env,
                al_put(Stbl, "__erl_disp_mod", xar_erl_env_curmod(Env)),
                nil
            );
        false -> ""
    end,
    (Doc ++ Ann ++ "% " ++ xar_sanitize_comment(("Alien impl (" ++ Tname ++ " " ++ xar_ty_expr_label(Ty) ++ ")"), nil) ++ "\n" ++ xar_erl_render_impl_defs(Defs, Env, Stbl, Annotate, nil) ++ Disp).

%% Full Erlang rendering pipeline combining prescan, injective mangling, single-module naming,
%% records, functions, `al_toplevel/0`, and selective helpers.
xar_render_erl_program_docs(Forms, Annotate, Cases, Docs) ->
    R = begin
        % with-arena
        Stats = xar_prescan_with_cases(Forms, Cases),
        Df = al_at(Stats, 0),
        St = al_at(Stats, 1),
        Ef = al_at(Stats, 2),
        Kw = xar_erl_build_mangle(Forms, al_at(Stats, 7)),
        Smod = xar_erl_single_mod(Forms),
        Stbl0 = al_put(al_at(Stats, 7), "__kw_erl", Kw),
        Stbl = case (Smod =:= nil orelse Smod =:= []) of
            true -> Stbl0;
            false -> al_put(Stbl0, "__erl_single_mod", Smod)
        end,
        ModName = case (Smod =:= nil orelse Smod =:= []) of
            true -> "alien_mod";
            false -> xar_erl_mod_atom(Smod, Kw)
        end,
        Eff = xar_format_effects(Stats),
        Banner = ("% [Alien pure view (erlang) | " ++ al_str(Df) ++ " fns, " ++ al_str(St) ++ " structs | " ++ al_str(Ef) ++ " effectful]\n" ++ case (Eff =:= nil orelse Eff =:= []) of
    true -> "";
    false -> ("% effects: " ++ Eff ++ "\n")
end),
        {values, Funs, Vars, Exps} = xar_erl_collect_funs_loop(Forms, nil, Kw, Stbl, #{}, #{}, nil, #{}),
        Env0 = xar_erl_env_make(#{}, #{}, Kw, nil, #{}, #{}, Funs, Vars),
        {values, TaEntries, TaSeen} = xar_erl_collect_type_aliases_loop(Forms, Env0, Stbl, "t:", 0, xar_erl_builtin_type_set(), #{}, nil),
        SafeKeys = xar_erl_compute_safe_types(TaEntries, Stbl, TaSeen),
        {values, SafePos, ExpTypes} = xar_erl_finalize_safe_types(TaEntries, SafeKeys, #{}, nil),
        Stbl2 = al_put(Stbl, "__erl_safe_pos", SafePos),
        {values, RecAcc, TypeAcc, FnAcc, TopAcc} = xar_erl_render_forms_loop(Forms, Env0, Stbl2, Docs, "t:", "t:", 0, Annotate, nil, nil, nil, nil),
        TopExprs = lists:reverse(TopAcc),
        TopFn = case (TopExprs =:= nil orelse TopExprs =:= []) of
            true -> "";
            false ->
                {values, Tb, _U} = xar_erl_render_body(TopExprs, Env0, Stbl2, true, 1),
                ("al_toplevel() ->\n    " ++ Tb ++ ".\n\n")
        end,
        ExpsAll = case (TopExprs =:= nil orelse TopExprs =:= []) of
            true -> Exps;
            false -> xar_append_fast(Exps, ["al_toplevel/0"])
        end,
        ExpTypeLine = case (ExpTypes =:= nil orelse ExpTypes =:= []) of
            true -> "";
            false -> ("-export_type([" ++ string_join(ExpTypes, ", ") ++ "]).\n")
        end,
        ModHdr = ("-module(" ++ ModName ++ ").\n" ++ case (ExpsAll =:= nil orelse ExpsAll =:= []) of
    true -> "-export([]).\n";
    false -> ("-export([" ++ string_join(ExpsAll, ", ") ++ "]).\n")
end ++ ExpTypeLine ++ "\n"),
        RecStr = bytes_concat(lists:reverse(RecAcc)),
        TypeStr = bytes_concat(lists:reverse(TypeAcc)),
        FnStr = (bytes_concat(lists:reverse(FnAcc)) ++ TopFn),
        HelperStr = xar_erl_render_helpers(FnStr),
        Out = xar_go_fix_utf8((Banner ++ ModHdr ++ RecStr ++ TypeStr ++ FnStr ++ HelperStr)),
        al_vec([Out, Df, St, Ef, xar_count_lines(Out)])
    end,
    {values, al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3), al_at(R, 4)}.

%% Render parsed Alien forms to Erlang without raw-source docblocks.
xar_render_erl_program(Forms, Annotate, Cases) ->
    xar_render_erl_program_docs(Forms, Annotate, Cases, #{}).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_vec_sum({al_vec, L}) -> lists:sum(L);
al_vec_sum(L) when is_list(L) -> lists:sum(L).

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_future(Thunk) ->
    Ref = make_ref(),
    Parent = self(),
    spawn(fun() -> Parent ! {Ref, Thunk()} end),
    {al_future, Ref}.

al_force({al_future, Ref}) ->
    receive {Ref, Val} -> Val end.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_while(Cond, Body) ->
    case Cond() of
        true -> Body(), al_while(Cond, Body);
        false -> nil
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

al_futurep({al_future, _}) -> true;
al_futurep(_) -> false.

