% [Alien pure view (erlang) | 208 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_rec_head_name/1, xa_rec_type_p/1, xa_rec_unique_p/1, xa_rec_key_byte_ok_p/1, xa_rec_key_chars_ok_p/2, xa_rec_kw_name/1, xa_rec_sym_is_p/2, xa_rec_str_lt/2, xa_rec_str_lt_at/3, xa_rec_insert_field/3, xa_rec_malformed/1, xa_rec_parse_field/1, xa_rec_parse_open_tail/1, xa_rec_push_field/2, xa_rec_parse_items/3, xa_rec_parse/1, xa_rec_p_fields/1, xa_rec_p_open/1, xa_rec_p_row/1, xa_rec_depth_lim/0, xa_rec_chk_depth/1, xa_rec_field_keys/2, xa_rec_join_keys/2, xa_rec_low_sym/1, xa_rec_tparam_p/2, xa_rec_canon_sym/2, xa_rec_canon/3, xa_rec_low_sym_or/1, xa_rec_canon_list/4, xa_rec_canon_fields/4, xa_rec_canon_rec/3, xa_rec_code/2, xa_typ_rec_code_p/1, xa_typ_map_like_p/1, xa_rec_code_canon/1, xa_rec_rd_delim_p/1, xa_rec_rd_tok_end/3, xa_rec_rd_bar_end/3, xa_rec_rd_int_p/2, xa_rec_rd_atom/1, xa_rec_rd_token/3, xa_rec_rd_loop/5, xa_rec_code_tree/1, xa_rec_field_code/1, xa_rec_len_names/2, xa_rec_fnv32_loop/3, xa_rec_fnv32/1, xa_rec_hex_digit/1, xa_rec_hex8/3, xa_rec_default_pred_name/1, xa_rec_pred_name/2, xa_rec_field_guard/3, xa_rec_field_read/3, xa_rec_guard_fields/8, xa_rec_nonnil_code_p/1, xa_rec_exact_guard/3, xa_rec_exact_count/3, xa_rec_mono_get/2, xa_rec_field_of/2, xa_rec_code_parse/1, xa_rec_code_fields/1, xa_rec_code_open_p/1, xa_rec_guard_ast/4, xa_rec_pred_call/3, xa_rec_codes_push/2, xa_rec_codes_push_list/2, xa_rec_codes_push_fields/2, xa_rec_codes_close/2, xa_rec_sig_codes/3, xa_rec_insert_str/3, xa_rec_sort_strs/2, xa_rec_assign_names/4, xa_rec_unique_name/3, xa_rec_pred_frecs/5, xa_rec_cmod_add_preds/1, xa_rec_len_occs/2, xa_rec_len_occs_loop/2, xa_rec_roles_push/2, xa_rec_list_last/1, xa_rec_chk_row_roles/4, xa_rec_forms_use_p/1, xa_rec_forms_use_loop/2, xa_rec_kw_lit_p/1, xa_rec_kw_put_p/2, xa_rec_chk_decl_name/1, xa_rec_raw_field_types/1, xa_rec_raw_field_types_loop/2, xa_rec_sort_raw/1, xa_rec_sort_raw_list/2, xa_rec_sort_raw_fields/2, xa_rec_sort_raw_params/2, xa_rec_collect_aliases/2, xa_rec_alias_entry/3, xa_rec_hdr_params/2, xa_rec_refine_target/2, xa_rec_refine_target_loop/3, xa_rec_palias_p/1, xa_rec_palias_app/2, xa_rec_zip_env/3, xa_rec_psubst/2, xa_rec_psubst_list/3, xa_rec_strip_ref/3, xa_rec_strip_ref_core/3, xa_rec_strip_ref_items/4, xa_rec_rf_var/1, xa_rec_refine_fields/9, xa_rec_refine_one/8, xa_rec_refine_pred/7, xa_rec_ref_scan_p/1, xa_rec_ref_scan_loop/2, xa_rec_ref_scan_items/2, xa_rec_param_guard_refine/3, xa_rec_cw_k_p/1, xa_rec_cw_fkind/1, xa_rec_cw_fkind_nonopt/1, xa_rec_cw_fields/1, xa_rec_cw_fields_loop/2, xa_rec_cw_val_ok_p/2, xa_rec_cw_ent/2, xa_rec_cw_field/2, xa_rec_cw_lit_fields_ok_p/2, xa_rec_cw_lit_keys_in_p/2, xa_rec_cw_lit_sat_p/2, xa_rec_cw_sat_p/2, xa_rec_cw_join_any/2, xa_rec_cw_qkey/1, xa_rec_cw_bi_frame/3, xa_rec_cw_lit_keys/2, xa_rec_cw_lit_kind/3, xa_rec_cw_put_kind/4, xa_rec_cw_drop_ent/3, xa_rec_cw_get_kind/4, xa_rec_cw_step/3, xa_rec_cw_fields_memo/2, xa_rec_cw_memo_fill/2, xa_air_l_cw_raw_ctor_kind/3, xa_air_l_cw_vec_lit_kind/2, xa_cwh_plain_kind/0, xa_cwh_plain_k_p/1, xa_cwh_sat_p/2, xa_cwh_elig/5, xa_cwh_elig_p/2, xa_cwh_guards/3, xa_cwh_zip_guards/3, xa_cwh_note/3, xa_cwh_merge/10, xa_cwh_pass/7, xa_cwh_solve/5, xa_cwh_prune/5, xa_cwh_keep/3, xa_cwh_seeds/5, xa_cwh_seed_params/7, xa_cwh_apply_defs/4, xa_cwh_map_facts/3, xa_cwh_wrap_plain/3, xa_cwh_wrap_plain_loop/3, xa_air_opt_l_fn_post/1, xa_air_opt_l_fns_pre_loop/2, xa_air_ptw_post_fns/2, xa_air_ptw_mod_pass/2]).

%% Lowercased head name of a record type form (`"record"`, `"!record"` or the Wave-T18 borrow `"&record"`), else nil, so callers can test a raw
%% annotation without parsing it.
xa_rec_head_name(Typ) ->
    case ((is_list(Typ) andalso Typ =/= []) andalso
        is_atom(al_car(Typ)) andalso
        (not al_null(al_car(Typ)))) of
        true ->
            S = string:lowercase(al_str(al_car(Typ))),
            case ((S =:= "record") orelse (S =:= "!record") orelse (S =:= "&record")) of
                true -> S;
                false -> nil
            end;
        false -> nil
    end.

%% True when a raw type annotation is a `(record ...)`, `(!record ...)` or `(&record ...)` form.
xa_rec_type_p(Typ) ->
    (not al_null(xa_rec_head_name(Typ))).

%% True when a raw type annotation is the unique (FBIP) record form `(!record ...)`.
xa_rec_unique_p(Typ) ->
    (xa_rec_head_name(Typ) =:= "!record").

%% True for every byte a record key may carry: printable, and none of the reader's delimiters, so a key always
%% survives the canonical `format-sexp` round trip unchanged.
xa_rec_key_byte_ok_p(C) ->
    ((C > 32) andalso
        (C < 127) andalso
        (not (C =:= 40)) andalso
        (not (C =:= 41)) andalso
        (not (C =:= 124)) andalso
        (not (C =:= 34)) andalso
        (not (C =:= 39)) andalso
        (not (C =:= 59)) andalso
        (not (C =:= 96)) andalso
        (not (C =:= 92))).

%% Scans the bytes of a key name from index `i`, failing on the first byte `xa-rec-key-byte-ok-p` rejects.
xa_rec_key_chars_ok_p(S, I) ->
    case (I >= al_len(S)) of
        true -> true;
        false -> case al_truthy(xa_rec_key_byte_ok_p(al_at(S, I))) of
            true -> xa_rec_key_chars_ok_p(S, (I + 1));
            false -> nil
        end
    end.

%% Print name of a keyword symbol usable as a record key (`:host`), else nil. The reader already folded the
%% case, so the name is the exact runtime key.
xa_rec_kw_name(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso (not (X =:= true))) of
        true ->
            S = al_str(X),
            case ((al_len(S) >= 2) andalso (al_at(S, 0) =:= 58) andalso al_truthy(xa_rec_key_chars_ok_p(S, 1))) of
                true -> S;
                false -> nil
            end;
        false -> nil
    end.

%% True when symbol `x` is spelled `nm` (case-insensitively), used for the `&open` and `:opt` markers.
xa_rec_sym_is_p(X, Nm) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (string:lowercase(al_str(X)) =:= Nm)).

%% Byte-wise lexicographic `<` on strings, the canonical field order (no string comparison builtin exists in
%% Stage-0).
xa_rec_str_lt(A, B) ->
    xa_rec_str_lt_at(A, B, 0).

%% Worker of `xa-rec-str-lt` comparing from byte `i`.
xa_rec_str_lt_at(A, B, I) ->
    case (I >= al_len(B)) of
        true -> nil;
        false -> case (I >= al_len(A)) of
            true -> true;
            false -> case (al_at(A, I) < al_at(B, I)) of
                true -> true;
                false -> case (al_at(A, I) > al_at(B, I)) of
                    true -> nil;
                    false -> xa_rec_str_lt_at(A, B, (I + 1))
                end
            end
        end
    end.

%% Inserts field `f` (`(key req rawT)`) into the key-sorted field list `xs`, rebuilding the prefix in `pre`.
xa_rec_insert_field(F, Xs, Pre) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Pre, [F]);
        false -> case al_truthy(xa_rec_str_lt(al_car(F), al_car(al_car(Xs)))) of
            true -> xa_rev_prepend(Pre, al_cons(F, Xs));
            false -> xa_rec_insert_field(F, al_cdr(Xs), al_cons(al_car(Xs), Pre))
        end
    end.

%% Raises the malformed-field diagnostic of Section 4.8 for record field item `it`.
xa_rec_malformed(It) ->
    error(("Type error: malformed record field " ++ (format_sexp(It) ++ ", expected (:key T) or (:key :opt T)"))).

%% Parses one field item into `(key req rawT)`, rejecting malformed shapes and non-keyword keys.
xa_rec_parse_field(It) ->
    case (al_null((is_list(It) andalso It =/= [])) orelse al_null(xa_proper_list_p(It))) of
        true -> xa_rec_malformed(It);
        false ->
            N = xa_list_len(It),
            K = al_car(It),
            case ((not (N =:= 2)) andalso
                (not ((N =:= 3) andalso al_truthy(xa_rec_sym_is_p(al_nth(1, It), ":opt"))))) of
                true -> xa_rec_malformed(It);
                false -> case al_null(xa_rec_kw_name(K)) of
                    true -> error(("Type error: record key must be a keyword symbol, got " ++ format_sexp(K)));
                    false -> case (N =:= 2) of
                        true -> [xa_rec_kw_name(K), true, al_nth(1, It)];
                        false -> [xa_rec_kw_name(K), nil, al_nth(2, It)]
                    end
                end
            end
    end.

%% Validates the tail after `&open`: nothing, or one plain row-variable symbol, and nothing after it.
xa_rec_parse_open_tail(Rest) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> nil;
        false -> case (al_null(al_cdr(Rest)) andalso
            is_atom(al_car(Rest)) andalso
            (not al_null(al_car(Rest))) andalso
            (not (al_car(Rest) =:= true)) andalso
            al_null(xa_rec_kw_name(al_car(Rest))) andalso
            (al_len(al_str(al_car(Rest))) > 0) andalso
            (not (al_at(al_str(al_car(Rest)), 0) =:= 38)) andalso
            (not (al_at(al_str(al_car(Rest)), 0) =:= 33))) of
            true -> string:lowercase(al_str(al_car(Rest)));
            false -> error("Type error: &open must end a record type")
        end
    end.

%% Adds field `f` to the key-descending field list `rfs`: one `cons` when its key follows every key so far (the
%% canonical, already sorted order every record code is printed in), else an insertion at its place.
xa_rec_push_field(F, Rfs) ->
    case ((Rfs =:= nil orelse Rfs =:= []) orelse
        al_truthy(xa_rec_str_lt(al_car(al_car(Rfs)), al_car(F)))) of
        true -> al_cons(F, Rfs);
        false -> lists:reverse(xa_rec_insert_field(F, lists:reverse(Rfs), nil))
    end.

%% Walks the items of a record form into sorted fields, rejecting duplicate keys and a misplaced `&open`;
%% returns `(fields open-p rowvar)`. `rfs` holds the fields in descending key order, so a canonical record code
%% parses in one pass instead of an insertion per field.
xa_rec_parse_items(Items, Rfs, Seen) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> [lists:reverse(Rfs), nil, nil];
        false -> case al_null((is_list(Items) andalso Items =/= [])) of
            true -> error("Type error: malformed record type");
            false -> case al_truthy(xa_rec_sym_is_p(al_car(Items), "&open")) of
                true -> [lists:reverse(Rfs), true, xa_rec_parse_open_tail(al_cdr(Items))];
                false -> F = xa_rec_parse_field(al_car(Items)),
                K = al_car(F),
                case (not al_null(xa_sb_has_p(K, Seen))) of
                    true -> error(("Type error: duplicate record key " ++ K));
                    false -> xa_rec_parse_items(al_cdr(Items), xa_rec_push_field(F, Rfs), xa_avl_put(K, true, Seen))
                end
            end
        end
    end.

%% Parses a record type form into `(fields open-p rowvar unique-p)`; `fields` is sorted by key and each field is
%% `(key required-p raw-type)`.
xa_rec_parse(Typ) ->
    R = xa_rec_parse_items(al_cdr(Typ), nil, nil),
    [al_nth(0, R), al_nth(1, R), al_nth(2, R), xa_rec_unique_p(Typ)].

%% Field list of a parsed record.
xa_rec_p_fields(Pr) ->
    al_nth(0, Pr).

%% Open flag of a parsed record.
xa_rec_p_open(Pr) ->
    al_nth(1, Pr).

%% Row variable name (lowercase) of a parsed record, or nil.
xa_rec_p_row(Pr) ->
    al_nth(2, Pr).

%% Maximum record nesting depth (Section 4.1).
xa_rec_depth_lim() ->
    16.

%% Raises the nesting-depth diagnostic once `depth` exceeds the limit.
xa_rec_chk_depth(Depth) ->
    case (Depth > xa_rec_depth_lim()) of
        true -> error("Type error: record type nests deeper than 16 levels");
        false -> true
    end.

%% Key names of a field list, in order.
xa_rec_field_keys(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_rec_field_keys(al_cdr(Fields), al_cons(al_car(al_car(Fields)), Acc))
    end.

%% Joins key names with `", "` for diagnostics (`:host, :port`).
xa_rec_join_keys(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> case (Acc =:= "") of
            true -> xa_rec_join_keys(al_cdr(Ks), al_car(Ks));
            false -> xa_rec_join_keys(al_cdr(Ks), (Acc ++ (", " ++ al_car(Ks))))
        end
    end.

%% Lowercased symbol of `x` (nil and `t` kept), the spelling every declaration table is keyed by.
xa_rec_low_sym(X) ->
    case (X =:= nil orelse X =:= []) of
        true -> nil;
        false -> case (X =:= true) of
            true -> true;
            false -> al_sym(string:lowercase(al_str(X)))
        end
    end.

%% True when a lowercase type name is a type parameter in the normalization context `tpctx`
%% (`(stbl isstypes tpset allow_alltp)`), so the canonical form erases it to `any`.
xa_rec_tparam_p(Low, Tpctx) ->
    case (not (Tpctx =:= nil orelse Tpctx =:= [])) of
        true ->
            case ((not al_null(al_nth(2, Tpctx))) andalso (not al_null(xa_sb_has_p(Low, al_nth(2, Tpctx))))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(al_nth(3, Tpctx)) of
                        true ->
                            xa_all_tparams_type_p(Low, al_nth(0, Tpctx), al_nth(1, Tpctx));
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Canonical form of a type symbol: lowercased, a type parameter erased to `any`.
xa_rec_canon_sym(X, Tpctx) ->
    case ((X =:= nil orelse X =:= []) orelse (X =:= true)) of
        true -> X;
        false ->
            Low = string:lowercase(al_str(X)),
            case al_truthy(xa_rec_tparam_p(Low, Tpctx)) of
                true -> any;
                false -> al_sym(Low)
            end
    end.

%% Canonical form of any type expression: records canonicalized (sorted fields, row erased to `&open`),
%% symbols lowercased, `(struct X)` unwrapped, quoted singletons kept, other applications mapped.
xa_rec_canon(Typ, Tpctx, Depth) ->
    case al_truthy(xa_rec_type_p(Typ)) of
        true -> xa_rec_canon_rec(Typ, Tpctx, (Depth + 1));
        false -> case is_atom(Typ) of
            true -> xa_rec_canon_sym(Typ, Tpctx);
            false -> case ((is_list(Typ) andalso Typ =/= []) andalso
                is_atom(al_car(Typ)) andalso
                al_truthy(xa_rec_sym_is_p(al_car(Typ), "quote")) andalso
                al_pairp(al_cdr(Typ))) of
                true -> [quote, xa_rec_low_sym(al_nth(1, Typ))];
                false -> case ((is_list(Typ) andalso Typ =/= []) andalso
                    al_truthy(xa_rec_sym_is_p(al_car(Typ), "struct")) andalso
                    al_pairp(al_cdr(Typ)) andalso
                    is_atom(al_nth(1, Typ))) of
                    true -> xa_rec_canon_sym(al_nth(1, Typ), Tpctx);
                    false -> case (not al_null(xa_vecn_parse(Typ))) of
                        true -> Pr = xa_vecn_parse(Typ),
                        case (al_nth(0, Pr) =:= "vec") of
                            true ->
                                [
                                    xa_rec_low_sym(al_car(Typ)),
                                    al_car(xa_rec_canon_list([al_nth(1, Pr)], Tpctx, Depth, nil)),
                                    xa_rec_low_sym_or(al_nth(2, Pr))
                                ];
                            false -> [xa_rec_low_sym(al_car(Typ)), xa_rec_low_sym_or(al_nth(2, Pr))]
                        end;
                        false -> case ((is_list(Typ) andalso Typ =/= []) andalso al_truthy(xa_proper_list_p(Typ))) of
                            true -> xa_rec_canon_list(Typ, Tpctx, Depth, nil);
                            false -> Typ
                        end
                    end
                end
            end
        end
    end.

%% A length argument kept verbatim (lowercased when it is a symbolic length parameter, never erased: the shared
%% length guard needs its name).
xa_rec_low_sym_or(X) ->
    case is_atom(X) of
        true -> xa_rec_low_sym(X);
        false -> X
    end.

%% Maps `xa-rec-canon` over the elements of a type application.
xa_rec_canon_list(Xs, Tpctx, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_rec_canon_list(al_cdr(Xs), Tpctx, Depth, al_cons(xa_rec_canon(al_car(Xs), Tpctx, Depth), Acc))
    end.

%% Canonical field entries `(:k T)` / `(:k :opt T)` of a sorted field list.
xa_rec_canon_fields(Fields, Tpctx, Depth, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fields),
            K = al_sym(al_car(F)),
            Ct = xa_rec_canon(al_nth(2, F), Tpctx, Depth),
            xa_rec_canon_fields(
                al_cdr(Fields),
                Tpctx,
                Depth,
                al_cons(case al_truthy(al_nth(1, F)) of
                    true -> [K, Ct];
                    false -> [K, ':opt', Ct]
                end, Acc)
            )
    end.

%% Canonical form of one record type at nesting `depth`: `(record <sorted fields> [&open])`, uniqueness dropped
%% (ownership is tracked separately) and the row variable erased.
xa_rec_canon_rec(Typ, Tpctx, Depth) ->
    _D = xa_rec_chk_depth(Depth),
    Pr = xa_rec_parse(Typ),
    Fs = xa_rec_canon_fields(xa_rec_p_fields(Pr), Tpctx, Depth, nil),
    al_cons(record, case al_truthy(xa_rec_p_open(Pr)) of
    true -> xa_append_fast(Fs, ['&open']);
    false -> Fs
end).

%% Mono code `"rec:<canon>"` of a record type under normalization context `tpctx`.
xa_rec_code(Typ, Tpctx) ->
    ("rec:" ++ format_sexp(xa_rec_canon_rec(Typ, Tpctx, 1))).

%% True for a mono code naming a record (`"rec:<canon>"`).
xa_typ_rec_code_p(C) ->
    case is_list(C) of
        true ->
            case (al_len(C) >= 4) of true -> string_eq_at(C, 0, "rec:"); false -> nil end;
        false -> nil
    end.

%% True for mono codes every map operation accepts: plain `"map"` and any record code (records are maps).
xa_typ_map_like_p(C) ->
    case (C =:= "map") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_typ_rec_code_p(C)
    end.

%% Canonical text of a record code (the part after `"rec:"`).
xa_rec_code_canon(C) ->
    al_sub(C, 4, al_len(C)).

%% True for a byte that ends a canonical token.
xa_rec_rd_delim_p(C) ->
    ((C =:= 32) orelse (C =:= 40) orelse (C =:= 41) orelse (C =:= 10) orelse (C =:= 9)).

%% Index just past the token starting at `i` (a `|...|` token runs to its closing bar).
xa_rec_rd_tok_end(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(xa_rec_rd_delim_p(al_at(S, I))) of
            true -> I;
            false -> xa_rec_rd_tok_end(S, (I + 1), N)
        end
    end.

%% Index just past the closing `|` of a barred symbol whose opening bar is at `i - 1`.
xa_rec_rd_bar_end(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(S, I) =:= 124) of
            true -> (I + 1);
            false -> xa_rec_rd_bar_end(S, (I + 1), N)
        end
    end.

%% True when token text is an optionally signed decimal integer.
xa_rec_rd_int_p(Tk, I) ->
    case (I >= al_len(Tk)) of
        true -> (I > case (al_at(Tk, 0) =:= 45) of
    true -> 1;
    false -> 0
end);
        false -> case ((I =:= 0) andalso (al_at(Tk, 0) =:= 45)) of
            true -> xa_rec_rd_int_p(Tk, 1);
            false -> case ((al_at(Tk, I) >= 48) andalso (al_at(Tk, I) =< 57)) of
                true -> xa_rec_rd_int_p(Tk, (I + 1));
                false -> nil
            end
        end
    end.

%% Datum of one canonical token: an integer, `nil`, `t`, or a symbol.
xa_rec_rd_atom(Tk) ->
    case (Tk =:= "nil") of
        true -> nil;
        false -> case (Tk =:= "t") of
            true -> true;
            false -> case al_truthy(xa_rec_rd_int_p(Tk, 0)) of
                true -> case (al_at(Tk, 0) =:= 45) of
                    true -> (0 - xa_parse_uint_str(al_sub(Tk, 1, al_len(Tk)), 0, 0));
                    false -> xa_parse_uint_str(Tk, 0, 0)
                end;
                false -> al_sym(Tk)
            end
        end
    end.

%% Reads the token at `i` into `(datum . next-index)`, handling `|...|` symbols.
xa_rec_rd_token(S, I, N) ->
    case (al_at(S, I) =:= 124) of
        true ->
            E = xa_rec_rd_bar_end(S, (I + 1), N),
            al_cons(al_sym(al_sub(S, (I + 1), (E - 1))), E);
        false ->
            E_1 = xa_rec_rd_tok_end(S, I, N),
            al_cons(xa_rec_rd_atom(al_sub(S, I, E_1)), E_1)
    end.

%% Explicit-stack reader of a canonical type string printed by `format-sexp` (lists, symbols, integers and
%% `'sym` singletons): `cur` is the reversed current list and `stk` the enclosing ones.
xa_rec_rd_loop(S, I, N, Cur, Stk) ->
    case (I >= N) of
        true -> al_car(Cur);
        false -> case al_truthy(xa_rec_rd_delim_p(al_at(S, I))) of
            true -> case (al_at(S, I) =:= 40) of
                true -> xa_rec_rd_loop(S, (I + 1), N, nil, al_cons(Cur, Stk));
                false -> case (al_at(S, I) =:= 41) of
                    true -> xa_rec_rd_loop(S, (I + 1), N, al_cons(lists:reverse(Cur), al_car(Stk)), al_cdr(Stk));
                    false -> xa_rec_rd_loop(S, (I + 1), N, Cur, Stk)
                end
            end;
            false -> case (al_at(S, I) =:= 39) of
                true -> Tr = xa_rec_rd_token(S, (I + 1), N),
                xa_rec_rd_loop(S, al_cdr(Tr), N, al_cons([quote, al_car(Tr)], Cur), Stk);
                false -> Tr_1 = xa_rec_rd_token(S, I, N),
                xa_rec_rd_loop(S, al_cdr(Tr_1), N, al_cons(al_car(Tr_1), Cur), Stk)
            end
        end
    end.

%% Canonical record tree `(record ...)` of a record mono code.
xa_rec_code_tree(C) ->
    S = xa_rec_code_canon(C),
    xa_rec_rd_loop(S, 0, al_len(S), nil, nil).

%% Mono code of a canonical field type: records become their own `"rec:"` code, everything else normalizes
%% through `xa-norm-type-in` without a declaration table (canonical types carry no aliases or parameters).
xa_rec_field_code(Ct) ->
    xa_norm_type_in(Ct, nil, nil, xa_rec_len_names([Ct], nil), nil).

%% Set of the symbolic length names a canonical type mentions (every length slot of a length-indexed vector),
%% declared for `xa-norm-type-in` so a field's `(f64-vec n)` keeps its shared-length descriptor.
xa_rec_len_names(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case al_null(al_pairp(al_car(Stk))) of
            true -> xa_rec_len_names(al_cdr(Stk), Acc);
            false -> X = al_car(Stk),
            Pr = xa_vecn_parse(X),
            Nm = case (Pr =:= nil orelse Pr =:= []) of
                true -> nil;
                false -> xa_vecn_len_sym_name(al_nth(2, Pr))
            end,
            xa_rec_len_names(
                xa_rev_prepend_safe(X, al_cdr(Stk)),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> xa_avl_put(Nm, true, Acc)
                end
            )
        end
    end.

%% FNV-1a 32-bit hash of string `s` from byte `i`, in pure fixnum arithmetic (no runtime hash builtin is
%% involved, so cold bootstrap is unaffected).
xa_rec_fnv32_loop(S, I, H) ->
    case (I >= al_len(S)) of
        true -> H;
        false -> xa_rec_fnv32_loop(S, (I + 1), (((H bxor al_at(S, I)) * 16777619) band 4294967295))
    end.

%% FNV-1a 32 of `s`.
xa_rec_fnv32(S) ->
    xa_rec_fnv32_loop(S, 0, 2166136261).

%% Lowercase hex digit of nibble `d`.
xa_rec_hex_digit(D) ->
    case (D < 10) of
        true -> al_str(D);
        false -> al_sub("abcdef", (D - 10), (D - 9))
    end.

%% Eight lowercase hex digits of a 32-bit value.
xa_rec_hex8(H, I, Acc) ->
    case (I >= 8) of
        true -> Acc;
        false -> xa_rec_hex8((H bsr 4), (I + 1), (xa_rec_hex_digit((H band 15)) ++ Acc))
    end.

%% Default unit-local predicate name `__xa_recg_<8 hex FNV-1a of canon>` of a record code.
xa_rec_default_pred_name(C) ->
    ("__xa_recg_" ++ xa_rec_hex8(xa_rec_fnv32(xa_rec_code_canon(C)), 0, "")).

%% Predicate name of record code `c` in this unit: the collision-resolved name `xa-rec-cmod-add-preds` recorded in
%% the struct-type table, else the default name.
xa_rec_pred_name(C, Cmod) ->
    Tt = case (Cmod =:= nil orelse Cmod =:= []) of
        true -> nil;
        false -> xa_cmod_typtbl(Cmod)
    end,
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Hit = case (St =:= nil orelse St =:= []) of
        true -> nil;
        false -> xa_sb_get_val((" ?recg:" ++ C), St)
    end,
    case is_list(Hit) of
        true -> Hit;
        false -> xa_rec_default_pred_name(C)
    end.

%% Guard of one field value bound to `__air_rv`, or nil when the field type carries no runtime check. Mode
%% `'inline` (lambda guards, built before module lowering) expands nested records inline; mode `'cmod` calls the
%% unit's predicates for nested records.
xa_rec_field_guard(Fc, Mode, Ctx) ->
    case ((Fc =:= 0) orelse (Fc =:= nil orelse Fc =:= []) orelse (Fc =:= "bool")) of
        true -> nil;
        false -> case (Mode =:= inline) of
            true -> xa_inline_type_guard_core('__air_rv', Fc, Ctx);
            false -> case xa_air_l_cmod_struct_guard_expr('__air_rv', Fc, Ctx) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_l_cmod_member_guard_expr('__air_rv', Fc, Ctx)
            end
        end
    end.

%% `(let ((__air_rv (__xa_b_map-get v 'k))) g)`: reads field `k` once for its value guard.
xa_rec_field_read(V, Qk, G) ->
    ['let', [['__air_rv', ['__xa_b_map-get', V, Qk]]], G].

%% Builds the conjuncts of a record guard over `v` for the sorted canonical fields, then the closed-record
%% exactness test; `nreq` counts required keys and `opts` collects optional quoted keys.
xa_rec_guard_fields(Fields, V, Mode, Ctx, Acc, Nreq, Opts, OpenP) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true ->
            lists:reverse(case al_truthy(OpenP) of
    true -> Acc;
    false -> al_cons(xa_rec_exact_guard(V, Nreq, Opts), Acc)
end);
        false ->
            F = al_car(Fields),
            Qk = [quote, al_sym(al_car(F))],
            Req = al_nth(1, F),
            Fc = xa_rec_field_code(al_nth(2, F)),
            G = xa_rec_field_guard(Fc, Mode, Ctx),
            case al_truthy(Req) of
                true ->
                    xa_rec_guard_fields(
                        al_cdr(Fields),
                        V,
                        Mode,
                        Ctx,
                        case (G =:= nil orelse G =:= []) of
                            true -> al_cons(['__xa_b_map-has', V, Qk], Acc);
                            false -> case al_truthy(xa_rec_nonnil_code_p(Fc)) of
                                true -> al_cons(xa_rec_field_read(V, Qk, G), Acc);
                                false -> [xa_rec_field_read(V, Qk, G) | al_cons(['__xa_b_map-has', V, Qk], Acc)]
                            end
                        end,
                        (Nreq + 1),
                        Opts,
                        OpenP
                    );
                false ->
                    xa_rec_guard_fields(
                        al_cdr(Fields),
                        V,
                        Mode,
                        Ctx,
                        case (G =:= nil orelse G =:= []) of
                            true -> Acc;
                            false -> al_cons(['if', ['__xa_b_map-has', V, Qk], xa_rec_field_read(V, Qk, G), true], Acc)
                        end,
                        Nreq,
                        al_cons(Qk, Opts),
                        OpenP
                    )
            end
    end.

%% True for a field type code whose runtime guard rejects `nil` (so a missing key, which `map-get` reads as `nil`, fails
%% it): the non-nullable primitive kinds, records, and the plain-vector shapes (structs, tuples, `pvec`, length-indexed
%% vectors), each of whose checks starts with a kind test `nil` never passes. `sym`, `list`, `bool`, `any`, symbol
%% literals, `opt:` codes and unions may accept `nil` and keep their separate `map-has` presence test.
xa_rec_nonnil_code_p(Fc) ->
    case (Fc =:= 1) of
        true -> true;
        false -> case (not is_list(Fc)) of
            true -> nil;
            false -> case al_truthy(xa_typ_rec_code_p(Fc)) of
                true -> true;
                false -> case (((al_len(Fc) >= 7) andalso al_truthy(string_eq_at(Fc, 0, "struct:"))) orelse
                    ((al_len(Fc) >= 4) andalso al_truthy(string_eq_at(Fc, 0, "tup:"))) orelse
                    (Fc =:= "pvec")) of
                    true -> true;
                    false -> case (not al_null(xa_air_l_vn_spec(Fc))) of
                        true -> true;
                        false -> xa_air_l_cmod_in_str_list_p(
                            Fc,
                            [
                                "i64",
                                "int",
                                "integer",
                                "num",
                                "number",
                                "f64",
                                "str",
                                "pair",
                                "fn",
                                "vec",
                                "map",
                                "slice",
                                "strbuf",
                                "ext-bytes",
                                "pid",
                                "future",
                                "i64-vec",
                                "f64-vec",
                                "f32-vec",
                                "i32-vec",
                                "u8-vec"
                            ]
                        )
                    end
                end
            end
        end
    end.

%% Exactness conjunct of a closed record: the map holds exactly the required keys plus the present optional ones.
xa_rec_exact_guard(V, Nreq, Opts) ->
    ['__xa_b_fx=', ['__xa_b_map-len', V], xa_rec_exact_count(V, Nreq, Opts)].

%% Expected `map-len` expression: `nreq` plus one for every present optional key.
xa_rec_exact_count(V, Acc, Opts) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> Acc;
        false ->
            xa_rec_exact_count(
                V,
                ['__xa_b_fx+', Acc, ['if', ['__xa_b_map-has', V, al_car(Opts)], 1, 0]],
                al_cdr(Opts)
            )
    end.

%% Mono-pass type of `(get r ':k)` on a record-coded `r`: the field's code when it is a required singleton symbol
%% or closed symbol union (what Wave-T12 exhaustive `case` reads), else `0`. Other field codes are not trusted
%% here, since `-O2` reads mono types and an unguarded binder could hold an unvalidated map under
%% `--no-typecheck`; symbol types enable no unchecked operation.
xa_rec_mono_get(C, K) ->
    case al_null(xa_typ_rec_code_p(C)) of
        true -> 0;
        false ->
            F = xa_rec_field_of(xa_rec_code_fields(C), K),
            case ((F =:= nil orelse F =:= []) orelse al_null(al_nth(1, F))) of
                true -> 0;
                false ->
                    Fc = xa_rec_field_code(al_nth(2, F)),
                    case al_null(xa_sym_members_mono(Fc)) of
                        true -> 0;
                        false -> Fc
                    end
            end
    end.

%% Field of key `k` in a parsed field list, or nil.
xa_rec_field_of(Fields, K) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Fields)) =:= K) of
            true -> al_car(Fields);
            false -> xa_rec_field_of(al_cdr(Fields), K)
        end
    end.

%% Parsed record `(fields open-p rowvar unique-p)` of a record code: one canonical read and one in-order field pass
%% (xa-rec-push-field), shared by the field, open-flag and guard readers below.
xa_rec_code_parse(C) ->
    xa_rec_parse(xa_rec_code_tree(C)).

%% Parsed field list `((key req canonT) ...)` of a record code (already sorted canonically).
xa_rec_code_fields(C) ->
    xa_rec_p_fields(xa_rec_code_parse(C)).

%% Open flag of a record code.
xa_rec_code_open_p(C) ->
    xa_rec_p_open(xa_rec_code_parse(C)).

%% Runtime guard AST of record code `c` over variable `v` (Section 4.6): `mapp`, each required key present with
%% a valid value, each present optional key valid, and exactness for closed records. Only shadow-proof
%% `__xa_b_*` aliases and the reserved `__air_rv` temporary are referenced.
xa_rec_guard_ast(V, C, Mode, Ctx) ->
    Pr = xa_rec_code_parse(C),
    ['and' | al_cons(['__xa_b_mapp', V], xa_rec_guard_fields(xa_rec_p_fields(Pr), V, Mode, Ctx, nil, 0, nil, xa_rec_p_open(Pr)))].

%% Parameter or field guard of record code `c` in a lowered unit: one call to the unit's predicate.
xa_rec_pred_call(V, C, Cmod) ->
    [al_sym(xa_rec_pred_name(C, Cmod)), V].

%% Pushes every record code reachable inside a mono code (`"rec:"`, `"opt:rec:"`, unions, nullable descriptors)
%% onto worklist `stk`.
xa_rec_codes_push(C, Stk) ->
    case al_truthy(xa_typ_rec_code_p(C)) of
        true -> al_cons(C, Stk);
        false -> case (is_list(C) andalso (al_len(C) >= 8) andalso al_truthy(string_eq_at(C, 0, "opt:rec:"))) of
            true -> al_cons(al_sub(C, 4, al_len(C)), Stk);
            false -> case ((is_list(C) andalso C =/= []) andalso ((al_car(C) =:= 'or') orelse (al_car(C) =:= 'or-inf'))) of
                true -> case al_truthy(xa_proper_list_p(al_cdr(C))) of
                    true -> xa_rec_codes_push_list(al_cdr(C), Stk);
                    false -> Stk
                end;
                false -> case ((is_list(C) andalso C =/= []) andalso (al_car(C) =:= opt)) of
                    true -> D = al_cdr(C),
                    case ((is_list(D) andalso D =/= []) andalso al_null(al_cdr(D)) andalso (not is_atom(al_car(D)))) of
                        true -> xa_rec_codes_push(al_car(D), Stk);
                        false -> xa_rec_codes_push(D, Stk)
                    end;
                    false -> Stk
                end
            end
        end
    end.

%% `xa-rec-codes-push` over a list of mono codes.
xa_rec_codes_push_list(Cs, Stk) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Stk;
        false -> xa_rec_codes_push_list(al_cdr(Cs), xa_rec_codes_push(al_car(Cs), Stk))
    end.

%% Pushes the record codes of every field type of record code `c`.
xa_rec_codes_push_fields(Fields, Stk) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Stk;
        false ->
            xa_rec_codes_push_fields(
                al_cdr(Fields),
                xa_rec_codes_push(xa_rec_field_code(al_nth(2, al_car(Fields))), Stk)
            )
    end.

%% Closes a worklist of record codes under nested field records, returning the distinct codes in a set.
xa_rec_codes_close(Stk, Seen) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Seen;
        false -> case (not al_null(xa_sb_has_p(al_car(Stk), Seen))) of
            true -> xa_rec_codes_close(al_cdr(Stk), Seen);
            false -> xa_rec_codes_close(
                xa_rec_codes_push_fields(xa_rec_code_fields(al_car(Stk)), al_cdr(Stk)),
                xa_avl_put(al_car(Stk), true, Seen)
            )
        end
    end.

%% Pushes the record codes of every signature `(ptypes . rtype)` of the named functions.
xa_rec_sig_codes(Names, Ft, Stk) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Stk;
        false ->
            Hit = xa_sb_get_val(al_car(Names), Ft),
            xa_rec_sig_codes(
                al_cdr(Names),
                Ft,
                case (is_list(Hit) andalso Hit =/= []) of
                    true ->
                        xa_rec_codes_push(
                            al_cdr(Hit),
                            case al_truthy(xa_proper_list_p(al_car(Hit))) of
                                true -> xa_rec_codes_push_list(al_car(Hit), Stk);
                                false -> Stk
                            end
                        );
                    false -> Stk
                end
            )
    end.

%% Inserts string `s` into sorted list `xs`.
xa_rec_insert_str(S, Xs, Pre) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Pre, [S]);
        false -> case al_truthy(xa_rec_str_lt(S, al_car(Xs))) of
            true -> xa_rev_prepend(Pre, al_cons(S, Xs));
            false -> xa_rec_insert_str(S, al_cdr(Xs), al_cons(al_car(Xs), Pre))
        end
    end.

%% Sorts a list of strings.
xa_rec_sort_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_rec_sort_strs(al_cdr(Xs), xa_rec_insert_str(al_car(Xs), Acc, nil))
    end.

%% Assigns unit-local predicate names to sorted codes: the default FNV name, with a `_2`, `_3` ... suffix when an
%% earlier code (in sorted order) already took it. Returns `(name-table . names-in-order)`.
xa_rec_assign_names(Codes, Used, St, Acc) ->
    case (Codes =:= nil orelse Codes =:= []) of
        true -> al_cons(St, lists:reverse(Acc));
        false ->
            Base = xa_rec_default_pred_name(al_car(Codes)),
            Nm = xa_rec_unique_name(Base, Used, 2),
            xa_rec_assign_names(
                al_cdr(Codes),
                xa_avl_put(Nm, true, Used),
                xa_sb_put((" ?recg:" ++ al_car(Codes)), Nm, St),
                al_cons(Nm, Acc)
            )
    end.

%% First of `base`, `base_2`, `base_3` ... not yet in `used`.
xa_rec_unique_name(Base, Used, I) ->
    Nm = case (I =:= 2) of
        true -> Base;
        false -> (Base ++ ("_" ++ al_str((I - 1))))
    end,
    case al_null(xa_sb_has_p(Nm, Used)) of
        true -> Nm;
        false -> xa_rec_unique_name(Base, Used, (I + 1))
    end.

%% Builds the predicate function records `(id arity (v) (guard))` of the codes, keyed by name into `funs`.
xa_rec_pred_frecs(Codes, Names, Cmod, Funs, Locs) ->
    case (Codes =:= nil orelse Codes =:= []) of
        true -> al_cons(Funs, Locs);
        false ->
            Frec = [0, 1, [v], [xa_rec_guard_ast(v, al_car(Codes), cmod, Cmod)]],
            xa_rec_pred_frecs(
                al_cdr(Codes),
                al_cdr(Names),
                Cmod,
                xa_sb_put(al_car(Names), Frec, Funs),
                xa_sb_put(al_car(Names), true, Locs)
            )
    end.

%% Adds one pure, unit-local predicate definition `__xa_recg_<h>` per distinct record code reachable from the
%% unit's function signatures (struct constructors included), so record parameter, return and nested field
%% guards are single calls. Predicates take one untyped parameter, carry no capability and are never exported.
xa_rec_cmod_add_preds(Cmod) ->
    Tt = xa_cmod_typtbl(Cmod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    Names = xa_cmod_xcmfunord(Cmod),
    Stk = case (Ft =:= nil orelse Ft =:= []) of
        true -> nil;
        false -> xa_rec_sig_codes(Names, Ft, nil)
    end,
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Cmod;
        false ->
            Set = xa_rec_codes_close(Stk, nil),
            Codes = xa_rec_sort_strs(maps:keys(Set), nil),
            St0 = case (Tt =:= nil orelse Tt =:= []) of
                true -> #{};
                false -> al_car(al_cdr(Tt))
            end,
            An = xa_rec_assign_names(
                Codes,
                nil,
                case (St0 =:= nil orelse St0 =:= []) of
                    true -> #{};
                    false -> St0
                end,
                nil
            ),
            Cmod1 = xa_cmod_set_typtbl(Cmod, [Ft, al_car(An)]),
            Fr = xa_rec_pred_frecs(Codes, al_cdr(An), Cmod1, xa_cmod_xcmfuns(Cmod1), xa_cmod_xcmlocals(Cmod1)),
            V = al_cdr(al_cdr(al_cdr(Cmod1))),
            xa_cmod_with_v(
                Cmod1,
                al_put(al_put(al_put(V, 0, al_car(Fr)), 1, xa_append_fast(Names, al_cdr(An))), 15, al_cdr(Fr))
            )
    end.

%% Symbolic-length occurrences `(expr name nullable)` of the fields of record code `pt` read from `base` (Wave-T12
%% shared lengths across parameters and record fields). Nested records are walked with an explicit worklist; a
%% field below an optional key or a nullable record is read nil-tolerantly and is itself nullable.
xa_rec_len_occs(Base, Pt) ->
    case al_truthy(xa_typ_rec_code_p(Pt)) of
        true -> xa_rec_len_occs_loop([[xa_rec_code_fields(Pt), Base, nil]], nil);
        false -> case (is_list(Pt) andalso (al_len(Pt) >= 8) andalso al_truthy(string_eq_at(Pt, 0, "opt:rec:"))) of
            true -> xa_rec_len_occs_loop([[xa_rec_code_fields(al_sub(Pt, 4, al_len(Pt))), Base, true]], nil);
            false -> nil
        end
    end.

%% Worker of `xa-rec-len-occs` over `(fields base ancestor-optional)` items.
xa_rec_len_occs_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_nth(0, al_car(Stk))) of
            true -> xa_rec_len_occs_loop(al_cdr(Stk), Acc);
            false -> It = al_car(Stk),
            F = al_car(al_nth(0, It)),
            Base = al_nth(1, It),
            Anc = al_nth(2, It),
            Qk = [quote, al_sym(al_car(F))],
            Rd = case al_truthy(Anc) of
                true -> ['if', ['__xa_b_null', Base], nil, ['__xa_b_map-get', Base, Qk]];
                false -> ['__xa_b_map-get', Base, Qk]
            end,
            Fc = xa_rec_field_code(al_nth(2, F)),
            Opt = case Anc of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_null(al_nth(1, F)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case is_list(Fc) of
                                true ->
                                    case (al_len(Fc) >= 4) of true -> string_eq_at(Fc, 0, "opt:"); false -> nil end;
                                false -> nil
                            end
                    end
            end,
            Rest = al_cons([al_cdr(al_nth(0, It)), Base, Anc], al_cdr(Stk)),
            Nm = xa_vecn_ptype_sym(Fc),
            case (not (Nm =:= nil orelse Nm =:= [])) of
                true -> xa_rec_len_occs_loop(Rest, al_cons([Rd, Nm, Opt], Acc));
                false -> case al_truthy(xa_typ_rec_code_p(Fc)) of
                    true -> xa_rec_len_occs_loop(al_cons([xa_rec_code_fields(Fc), Rd, Opt], Rest), Acc);
                    false -> case (is_list(Fc) andalso (al_len(Fc) >= 8) andalso al_truthy(string_eq_at(Fc, 0, "opt:rec:"))) of
                        true -> xa_rec_len_occs_loop(al_cons([xa_rec_code_fields(al_sub(Fc, 4, al_len(Fc))), Rd, true], Rest), Acc);
                        false -> xa_rec_len_occs_loop(Rest, Acc)
                    end
                end
            end
        end
    end.

%% Pushes a record form's items onto the vecn role-scan worklist: field types as value types, the row variable after
%% `&open` tagged `'row`, so one signature cannot use a header name both as a row variable and as a type.
xa_rec_roles_push(Items, Rem) ->
    case al_null((is_list(Items) andalso Items =/= [])) of
        true -> Rem;
        false -> case (is_atom(al_car(Items)) andalso
            (not al_null(al_car(Items))) andalso
            (string:lowercase(al_str(al_car(Items))) =:= "&open")) of
            true -> case (al_pairp(al_cdr(Items)) andalso is_atom(al_car(al_cdr(Items)))) of
                true -> al_cons(al_cons(al_car(al_cdr(Items)), row), Rem);
                false -> Rem
            end;
            false -> case (al_pairp(al_car(Items)) andalso
                al_truthy(xa_proper_list_p(al_car(Items))) andalso
                al_pairp(al_cdr(al_car(Items)))) of
                true -> xa_rec_roles_push(al_cdr(Items), al_cons([xa_rec_list_last(al_car(Items))], Rem));
                false -> xa_rec_roles_push(al_cdr(Items), Rem)
            end
        end
    end.

%% Last element of a non-empty proper list.
xa_rec_list_last(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> al_car(Xs);
        false -> xa_rec_list_last(al_cdr(Xs))
    end.

%% Raises when a header name is used both as a row variable (`" row:<n>"` entries of the role scan) and as a value
%% type or a vector length in one signature.
xa_rec_chk_row_roles(Keys, Lens, Vals, Fname) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false -> case ((al_len(al_car(Keys)) >= 5) andalso al_truthy(string_eq_at(al_car(Keys), 0, " row:"))) of
            true -> Nm = al_sub(al_car(Keys), 5, al_len(al_car(Keys))),
            case (al_truthy(xa_sb_has_p(Nm, Vals)) orelse al_truthy(xa_sb_has_p(Nm, Lens))) of
                true -> error(("Type error in " ++ (al_str(Fname) ++ (": " ++ (Nm ++ " cannot be both a row variable and a type")))));
                false -> xa_rec_chk_row_roles(al_cdr(Keys), Lens, Vals, Fname)
            end;
            false -> xa_rec_chk_row_roles(al_cdr(Keys), Lens, Vals, Fname)
        end
    end.

%% Bounded scan for a `record` / `!record` head anywhere in the forms, the fast-path gate of the record hooks
%% (like `xa-ta-has-alias-p` for aliases); past the node budget it answers t, which only costs speed.
xa_rec_forms_use_p(Forms) ->
    xa_rec_forms_use_loop([Forms], 0).

%% Worker of `xa-rec-forms-use-p`.
xa_rec_forms_use_loop(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case (N > 2000000) of
            true -> true;
            false -> X = al_car(Stk),
            case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                true -> case al_truthy(xa_str_in(string:lowercase(al_str(X)), "record", "!record", "&record")) of
                    true -> true;
                    false -> xa_rec_forms_use_loop(al_cdr(Stk), (N + 1))
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_rec_forms_use_loop([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))], (N + 1));
                    false -> xa_rec_forms_use_loop(al_cdr(Stk), (N + 1))
                end
            end
        end
    end.

%% True for a quoted keyword literal `':k`, the only key spelling record literal inference accepts.
xa_rec_kw_lit_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xa_rec_sym_is_p(al_car(X), "quote")) of
                true ->
                    (al_pairp(al_cdr(X)) andalso
                        al_null(al_cdr(al_cdr(X))) andalso
                        (not al_null(xa_rec_kw_name(al_nth(1, X)))));
                false -> nil
            end;
        false -> nil
    end.

%% True for an expanded keyword-key map literal step `(map-put m ':k v)` (the reader expands `(map ':k v ...)` into
%% a `map-put` chain), so the pre-scans route the unit through the generic checker that infers literal records.
xa_rec_kw_put_p(Hn, Args) ->
    case (Hn =:= "map-put") of
        true ->
            case (is_list(Args) andalso Args =/= []) of
                true ->
                    case al_pairp(al_cdr(Args)) of true -> xa_rec_kw_lit_p(al_nth(1, Args)); false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% Rejects a declared type name that starts with a space: `|...|` symbols can spell one, and names starting with
%% `" rec"` are reserved for the checker's record encoding.
xa_rec_chk_decl_name(Nm) ->
    case (is_list(Nm) andalso (al_len(Nm) > 0) andalso (al_at(Nm, 0) =:= 32)) of
        true -> error(("Type error: type name |" ++ (Nm ++ "| is reserved: names may not start with a space")));
        false -> true
    end.

%% Raw field types of a record form, in canonical order (used by the surface walkers).
xa_rec_raw_field_types(Typ) ->
    xa_rec_raw_field_types_loop(xa_rec_p_fields(xa_rec_parse(Typ)), nil).

%% Worker of `xa-rec-raw-field-types`.
xa_rec_raw_field_types_loop(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_rec_raw_field_types_loop(al_cdr(Fields), al_cons(al_nth(2, al_car(Fields)), Acc))
    end.

%% Interface spelling of a raw type: every record form inside it gets its fields sorted by key (row variable and
%% field spellings kept), so reordering a record's fields in the source leaves the export interface text unchanged.
xa_rec_sort_raw(Typ) ->
    case al_truthy(xa_rec_type_p(Typ)) of
        true -> Pr = xa_rec_parse(Typ),
        al_cons(al_car(Typ), xa_append_fast(
    xa_rec_sort_raw_fields(xa_rec_p_fields(Pr), nil),
    case (not al_null(xa_rec_p_row(Pr))) of
        true -> ['&open', al_sym(xa_rec_p_row(Pr))];
        false -> case al_truthy(xa_rec_p_open(Pr)) of
            true -> ['&open'];
            false -> nil
        end
    end
));
        false -> case ((is_list(Typ) andalso Typ =/= []) andalso
            al_truthy(xa_proper_list_p(Typ)) andalso
            (not al_truthy(xa_rec_sym_is_p(al_car(Typ), "quote")))) of
            true -> xa_rec_sort_raw_list(Typ, nil);
            false -> Typ
        end
    end.

%% Maps `xa-rec-sort-raw` over a type application.
xa_rec_sort_raw_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_rec_sort_raw_list(al_cdr(Xs), al_cons(xa_rec_sort_raw(al_car(Xs)), Acc))
    end.

%% Sorted raw field entries of a parsed record.
xa_rec_sort_raw_fields(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fields),
            K = al_sym(al_car(F)),
            Rt = xa_rec_sort_raw(al_nth(2, F)),
            xa_rec_sort_raw_fields(
                al_cdr(Fields),
                al_cons(case al_truthy(al_nth(1, F)) of
                    true -> [K, Rt];
                    false -> [K, ':opt', Rt]
                end, Acc)
            )
    end.

%% Interface parameter list with record types in sorted spelling (`xa-rec-sort-raw`); markers kept verbatim.
xa_rec_sort_raw_params(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Ps) andalso Ps =/= [])) of
            true -> xa_rev_prepend(Acc, Ps);
            false -> case (al_pairp(al_car(Ps)) andalso al_pairp(al_cdr(al_car(Ps)))) of
                true -> xa_rec_sort_raw_params(
                    al_cdr(Ps),
                    al_cons([al_car(al_car(Ps)) | al_cons(xa_rec_sort_raw(al_nth(1, al_car(Ps))), al_cdr(al_cdr(al_car(Ps))))], Acc)
                );
                false -> xa_rec_sort_raw_params(al_cdr(Ps), al_cons(al_car(Ps), Acc))
            end
        end
    end.

%% Collects the unit's record-valued aliases `(type Name (record ...))` (and plain aliases of them) into a table
%% name -> record form, so the refinement desugar can read a parameter typed `Config` as its record. A
%% parameterized alias `(type (Cfg a) T)` records `(" ?palias" params T)`, instantiated at each `(Cfg X)` use.
xa_rec_collect_aliases(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "type") andalso
                al_truthy(xa_proper_list_p(F)) andalso
                (xa_list_len(F) =:= 3)) of
                true -> xa_rec_collect_aliases(al_cdr(Forms), xa_rec_alias_entry(al_nth(1, F), al_nth(2, F), Acc));
                false -> xa_rec_collect_aliases(al_cdr(Forms), Acc)
            end
    end.

%% Adds one `type` declaration (header `hdr`, target `tgt`) to the record alias table when it can denote a
%% record: a plain alias of a record form or a name, or a parameterized alias of a record form, name or application.
xa_rec_alias_entry(Hdr, Tgt, Acc) ->
    case (is_atom(Hdr) andalso
        (not (Hdr =:= nil orelse Hdr =:= [])) andalso
        (al_truthy(xa_rec_type_p(Tgt)) orelse
            (is_atom(Tgt) andalso (not (Tgt =:= nil orelse Tgt =:= []))))) of
        true -> xa_avl_put(string:lowercase(al_str(Hdr)), Tgt, Acc);
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            al_truthy(xa_proper_list_p(Hdr)) andalso
            is_atom(al_car(Hdr)) andalso
            (not al_null(al_car(Hdr))) andalso
            al_pairp(al_cdr(Hdr)) andalso
            (al_truthy(xa_rec_type_p(Tgt)) orelse
                (is_atom(Tgt) andalso (not (Tgt =:= nil orelse Tgt =:= []))) orelse
                ((is_list(Tgt) andalso Tgt =/= []) andalso al_truthy(xa_proper_list_p(Tgt))))) of
            true -> xa_avl_put(
                string:lowercase(al_str(al_car(Hdr))),
                [" ?palias", xa_rec_hdr_params(al_cdr(Hdr), nil), Tgt],
                Acc
            );
            false -> Acc
        end
    end.

%% Lowercased parameter names of a parameterized alias header (a constrained `(a Trait)` parameter by its name).
xa_rec_hdr_params(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Ps)) andalso is_atom(al_car(al_car(Ps)))) of
            true -> xa_rec_hdr_params(al_cdr(Ps), al_cons(string:lowercase(al_str(al_car(al_car(Ps)))), Acc));
            false -> case is_atom(al_car(Ps)) of
                true -> xa_rec_hdr_params(al_cdr(Ps), al_cons(string:lowercase(al_str(al_car(Ps))), Acc));
                false -> xa_rec_hdr_params(al_cdr(Ps), al_cons("", Acc))
            end
        end
    end.

%% Record form a raw annotation denotes for refinement purposes: the form itself, or the target of a
%% record-valued alias; nil otherwise.
xa_rec_refine_target(Rawt, Ratab) ->
    xa_rec_refine_target_loop(Rawt, Ratab, 0).

%% Follows plain alias chains (`(type Cfg2 Cfg1)`) and parameterized alias applications (`(Cfg str)`, its
%% parameters substituted) up to 16 hops to the record form they name, else nil.
xa_rec_refine_target_loop(X, Ratab, N) ->
    case al_truthy(xa_rec_type_p(X)) of
        true -> X;
        false -> case ((Ratab =:= nil orelse Ratab =:= []) orelse (N >= 16)) of
            true -> nil;
            false -> case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                true -> E = xa_sb_get_val(string:lowercase(al_str(X)), Ratab),
                case al_truthy(xa_rec_palias_p(E)) of
                    true -> nil;
                    false -> xa_rec_refine_target_loop(E, Ratab, (N + 1))
                end;
                false -> case ((is_list(X) andalso X =/= []) andalso
                    al_truthy(xa_proper_list_p(X)) andalso
                    is_atom(al_car(X)) andalso
                    (not al_null(al_car(X)))) of
                    true -> xa_rec_refine_target_loop(
                        xa_rec_palias_app(xa_sb_get_val(string:lowercase(al_str(al_car(X))), Ratab), al_cdr(X)),
                        Ratab,
                        (N + 1)
                    );
                    false -> nil
                end
            end
        end
    end.

%% True for a parameterized alias entry of the record alias table.
xa_rec_palias_p(E) ->
    ((is_list(E) andalso E =/= []) andalso (al_car(E) =:= " ?palias")).

%% Body of parameterized alias entry `e` instantiated with type arguments `args`, or nil when `e` is no such
%% entry or the arity differs.
xa_rec_palias_app(E, Args) ->
    case (al_truthy(xa_rec_palias_p(E)) andalso (xa_list_len(al_nth(1, E)) =:= xa_list_len(Args))) of
        true -> xa_rec_psubst(al_nth(2, E), xa_rec_zip_env(al_nth(1, E), Args, nil));
        false -> nil
    end.

%% Lookup table parameter name -> type argument.
xa_rec_zip_env(Ps, Args, Acc) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> Acc;
        false -> xa_rec_zip_env(al_cdr(Ps), al_cdr(Args), xa_avl_put(al_car(Ps), al_car(Args), Acc))
    end.

%% Raw type `x` with every parameter symbol bound in `env` replaced by its argument (a row name after `&open`
%% stays verbatim, so the record form always parses).
xa_rec_psubst(X, Env) ->
    case (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (not (X =:= true)) andalso
        (not al_null(xa_sb_has_p(string:lowercase(al_str(X)), Env)))) of
        true -> xa_sb_get_val(string:lowercase(al_str(X)), Env);
        false -> case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_proper_list_p(X))) of
            true -> xa_rec_psubst_list(X, Env, nil);
            false -> X
        end
    end.

%% Maps `xa-rec-psubst` over the elements of a raw type application.
xa_rec_psubst_list(Xs, Env, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_rec_sym_is_p(al_car(Xs), "&open")) of
            true -> xa_rev_prepend(Acc, Xs);
            false -> xa_rec_psubst_list(al_cdr(Xs), Env, al_cons(xa_rec_psubst(al_car(Xs), Env), Acc))
        end
    end.

%% Base spelling of a raw type for the record refinement lowering: an inline refinement `(i64 p (> p 0))` on a
%% record field (at any record depth, also under `(? ...)`) is replaced by its base, its predicate going to the
%% synthesized contract; every other type is kept verbatim.
xa_rec_strip_ref(Typ, Tnames, Tpset) ->
    Uw = xa_ref_unwrap_opt(Typ, 0),
    case (al_cdr(Uw) =:= 0) of
        true -> xa_rec_strip_ref_core(Typ, Tnames, Tpset);
        false -> xa_ref_rewrap_opt(xa_rec_strip_ref_core(al_car(Uw), Tnames, Tpset), al_cdr(Uw))
    end.

%% `xa-rec-strip-ref` of a type with its `(? ...)` wrappers already peeled.
xa_rec_strip_ref_core(Typ, Tnames, Tpset) ->
    case al_truthy(xa_rec_type_p(Typ)) of
        true -> al_cons(al_car(Typ), xa_rec_strip_ref_items(al_cdr(Typ), Tnames, Tpset, nil));
        false -> case (not al_null(xa_ref_ctr_parts(Typ, Tnames))) of
            true -> xa_ref_ctr_strip(Typ, Tnames, Tpset);
            false -> case (xa_ref_spec_kind(Typ, Tnames, Tpset) =:= 2) of
                true -> al_car(Typ);
                false -> Typ
            end
        end
    end.

%% Strips the field types of a record form's items (`(:k T)`, `(:k :opt T)`), keeping `&open` and its row.
xa_rec_strip_ref_items(Items, Tnames, Tpset, Acc) ->
    case al_null((is_list(Items) andalso Items =/= [])) of
        true -> xa_rev_prepend(Acc, Items);
        false -> case al_truthy(xa_rec_sym_is_p(al_car(Items), "&open")) of
            true -> xa_rev_prepend(Acc, Items);
            false -> case (al_pairp(al_car(Items)) andalso
                al_truthy(xa_proper_list_p(al_car(Items))) andalso
                (xa_list_len(al_car(Items)) =:= 2)) of
                true -> xa_rec_strip_ref_items(
                    al_cdr(Items),
                    Tnames,
                    Tpset,
                    al_cons([al_car(al_car(Items)), xa_rec_strip_ref(al_nth(1, al_car(Items)), Tnames, Tpset)], Acc)
                );
                false -> case (al_pairp(al_car(Items)) andalso
                    al_truthy(xa_proper_list_p(al_car(Items))) andalso
                    (xa_list_len(al_car(Items)) =:= 3)) of
                    true -> xa_rec_strip_ref_items(
                        al_cdr(Items),
                        Tnames,
                        Tpset,
                        al_cons([
                            al_car(al_car(Items)),
                            al_nth(1, al_car(Items)),
                            xa_rec_strip_ref(al_nth(2, al_car(Items)), Tnames, Tpset)
                        ], Acc)
                    );
                    false -> xa_rec_strip_ref_items(al_cdr(Items), Tnames, Tpset, al_cons(al_car(Items), Acc))
                end
            end
        end
    end.

%% Fresh local naming a field read below value `to`: distinct from every enclosing one (it extends `to`'s own
%% name), so a nested `null` / `has` test narrows a variable, never a `map-get` expression.
xa_rec_rf_var(To) ->
    case (is_atom(To) andalso
        (not (To =:= nil orelse To =:= [])) andalso
        al_truthy(xa_ref_prefix_p(al_str(To), "__xa_rf"))) of
        true -> al_sym((al_str(To) ++ "_"));
        false -> al_sym("__xa_rf")
    end.

%% Conjoins the field predicates of a record over local `to`. Each field is read with the shadow-proof
%% `__xa_b_map-get` into a fresh `let` local the field predicate tests; an optional field only checks when its
%% key is present (`(or (not (__xa_b_map-has to ...)) pred)`, which narrows `to`), so an absent field never traps.
xa_rec_refine_fields(Fields, To, Rtab, Tnames, Tpset, Ctx, Ratab, Depth, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false ->
            F = al_car(Fields),
            Qk = [quote, al_sym(al_car(F))],
            V = xa_rec_rf_var(To),
            P0 = xa_rec_refine_one(al_nth(2, F), V, Rtab, Tnames, Tpset, Ctx, Ratab, Depth),
            P = case (P0 =:= nil orelse P0 =:= []) of
                true -> nil;
                false -> ['let', [[V, ['__xa_b_map-get', To, Qk]]], P0]
            end,
            Gp = case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> case al_truthy(al_nth(1, F)) of
                    true -> P;
                    false -> ['or', ['__xa_b_not', ['__xa_b_map-has', To, Qk]], P]
                end
            end,
            xa_rec_refine_fields(
                al_cdr(Fields),
                To,
                Rtab,
                Tnames,
                Tpset,
                Ctx,
                Ratab,
                Depth,
                xa_ref_conj(Acc, Gp)
            )
    end.

%% Predicate a field type contributes over `to`: a nested record recurses (bounded by the depth limit), any
%% other type goes through the ordinary refinement split `xa-ref-type-pred`.
xa_rec_refine_one(Ftype, To, Rtab, Tnames, Tpset, Ctx, Ratab, Depth) ->
    Rt = xa_rec_refine_target(Ftype, Ratab),
    case (not (Rt =:= nil orelse Rt =:= [])) of
        true -> _D = xa_rec_chk_depth((Depth + 1)),
        xa_rec_refine_fields(
            xa_rec_p_fields(xa_rec_parse(Rt)),
            To,
            Rtab,
            Tnames,
            Tpset,
            Ctx,
            Ratab,
            (Depth + 1),
            nil
        );
        false -> R = xa_ref_type_pred(Ftype, To, Rtab, Tnames, Tpset, Ctx),
        case (R =:= nil orelse R =:= []) of
            true -> nil;
            false -> al_cdr(R)
        end
    end.

%% Binder contract of a record-typed parameter or return (`(base . pred)`), or nil when no field is refined (or the
%% name is a generic type parameter of `tpset`, which shadows a record alias of the same spelling);
%% the base type keeps its spelling with inline field refinements stripped (`xa-rec-strip-ref`), and alias
%% expansion reduces refined field aliases to their base later.
xa_rec_refine_pred(Rawt, To, Rtab, Tnames, Tpset, Ctx, Ratab) ->
    Rt = xa_ref_recal_tgt(Rawt, Ratab, Tpset),
    case (Rt =:= nil orelse Rt =:= []) of
        true -> nil;
        false ->
            P = xa_rec_refine_fields(xa_rec_p_fields(xa_rec_parse(Rt)), To, Rtab, Tnames, Tpset, Ctx, Ratab, 1, nil),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> al_cons(xa_rec_strip_ref(Rawt, Tnames, Tpset), P)
            end
    end.

%% True when a record type (directly, under `(? ...)`, or nested in a field) has a field type that may be an
%% inline refinement spec (a list of 3+ items), so the refinement desugar's shallow scan runs on its unit.
xa_rec_ref_scan_p(Typ) ->
    xa_rec_ref_scan_loop([Typ], 0).

%% Worklist worker of `xa-rec-ref-scan-p`, bounded by a node budget.
xa_rec_ref_scan_loop(Stk, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 4096)) of
        true -> nil;
        false ->
            X = al_car(Stk),
            case al_truthy(xa_rec_type_p(X)) of
                true -> xa_rec_ref_scan_loop(xa_rec_ref_scan_items(al_cdr(X), al_cdr(Stk)), (N + 1));
                false -> case ((is_list(X) andalso X =/= []) andalso
                    al_truthy(xa_proper_list_p(X)) andalso
                    (xa_list_len(X) =:= 2) andalso
                    al_truthy(xa_rec_sym_is_p(al_car(X), "?"))) of
                    true -> xa_rec_ref_scan_loop(al_cons(al_nth(1, X), al_cdr(Stk)), (N + 1));
                    false -> case ((N > 0) andalso al_truthy(xa_ref_spec_maybe_p(X))) of
                        true -> true;
                        false -> xa_rec_ref_scan_loop(al_cdr(Stk), (N + 1))
                    end
                end
            end
    end.

%% Pushes the field type of every `(:k T)` / `(:k :opt T)` item of a record form onto `stk`.
xa_rec_ref_scan_items(Items, Stk) ->
    case al_null((is_list(Items) andalso Items =/= [])) of
        true -> Stk;
        false -> case (al_pairp(al_car(Items)) andalso
            al_truthy(xa_proper_list_p(al_car(Items))) andalso
            (xa_list_len(al_car(Items)) >= 2)) of
            true -> xa_rec_ref_scan_items(al_cdr(Items), al_cons(al_car(lists:reverse(al_car(Items))), Stk));
            false -> xa_rec_ref_scan_items(al_cdr(Items), Stk)
        end
    end.

%% Body-wrapping guard `g` of record-typed parameter `p` prefixed by an inline `mapp` test: the predicate call proves
%% nothing to AIR lowering, while the `mapp` conjunct refines `p` to kind `map` for the whole guarded body, so every
%% `get`/`put` on the parameter takes the inline HAMT path. Any other guard is returned unchanged.
xa_rec_param_guard_refine(P, Pt, G) ->
    case ((not (G =:= nil orelse G =:= [])) andalso al_truthy(xa_typ_rec_code_p(Pt))) of
        true -> ['and', ['__xa_b_mapp', P], G];
        false -> G
    end.

%% True for a closed-world record kind (see `xa-air-l-cw-*`): `(M "<canon>")` for a value that passed, or provably
%% satisfies, the record predicate of canonical text `canon`, or `(L (key . kind) ...)` for a map built by a literal
%% `(map)` / keyword `map-put` chain holding exactly those distinct keys. Both are maps; a guard is never `L`.
xa_rec_cw_k_p(K) ->
    ((is_list(K) andalso K =/= []) andalso ((al_car(K) =:= m) orelse (al_car(K) =:= l))).

%% Closed-world kind every value passing the record field guard of field type code `fc` has (mirroring
%% `xa-rec-field-guard`): `'any` when the field has no guard, the AIR kind of a primitive guard, `(M canon)` for a
%% nested record, `(O . k)` for a nullable one, and `'none` (never provable) for every other code. `num`/`number` stay
%% `'none`: a user `Num`/`Number` struct, ADT or alias may shadow them, and the field guard then checks that type.
xa_rec_cw_fkind(Fc) ->
    case (is_list(Fc) andalso (al_len(Fc) >= 5) andalso al_truthy(string_eq_at(Fc, 0, "opt:"))) of
        true ->
            Ik = xa_rec_cw_fkind_nonopt(xa_air_l_strip_opt_pfx(Fc)),
            case ((Ik =:= any) orelse (Ik =:= none) orelse (Ik =:= "list")) of
                true -> Ik;
                false -> al_cons(o, Ik)
            end;
        false -> xa_rec_cw_fkind_nonopt(Fc)
    end.

%% `xa-rec-cw-fkind` of a code without an `opt:` prefix.
xa_rec_cw_fkind_nonopt(Fc) ->
    case ((Fc =:= 0) orelse (Fc =:= nil orelse Fc =:= []) orelse (Fc =:= "bool")) of
        true -> any;
        false -> case (Fc =:= 1) of
            true -> "fix";
            false -> case al_truthy(xa_typ_rec_code_p(Fc)) of
                true -> [m, xa_rec_code_canon(Fc)];
                false -> case (not is_list(Fc)) of
                    true -> none;
                    false -> case al_truthy(xa_air_l_cmod_in_str_list_p(
                        Fc,
                        [
                            "i64",
                            "int",
                            "integer",
                            "f64",
                            "str",
                            "sym",
                            "pair",
                            "list",
                            "map",
                            "fn",
                            "i64-vec",
                            "f64-vec",
                            "f32-vec",
                            "i32-vec",
                            "u8-vec"
                        ]
                    )) of
                        true -> xa_air_l_guard_kind_sym(Fc);
                        false -> none
                    end
                end
            end
        end
    end.

%% Closed-world field table `(open-p (key required-p fkind) ...)` of a record's canonical text.
xa_rec_cw_fields(Canon) ->
    Pr = xa_rec_code_parse(("rec:" ++ Canon)),
    al_cons(xa_rec_p_open(Pr), xa_rec_cw_fields_loop(xa_rec_p_fields(Pr), nil)).

%% Worker of `xa-rec-cw-fields` over parsed `(key req canonT)` fields.
xa_rec_cw_fields_loop(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fs),
            xa_rec_cw_fields_loop(
                al_cdr(Fs),
                al_cons([al_car(F), al_nth(1, F), xa_rec_cw_fkind(xa_rec_field_code(al_nth(2, F)))], Acc)
            )
    end.

%% True when a value of kind `vk` passes a field guard of closed-world kind `fk`.
xa_rec_cw_val_ok_p(Vk, Fk) ->
    case (Fk =:= any) of
        true -> true;
        false -> case (Fk =:= none) of
            true -> nil;
            false -> xa_air_l_cw_sat_p(Vk, Fk)
        end
    end.

%% Entry `(key . kind)` of key `k` in a literal kind's entry list, else nil.
xa_rec_cw_ent(K, Ents) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Ents)) =:= K) of
            true -> al_car(Ents);
            false -> xa_rec_cw_ent(K, al_cdr(Ents))
        end
    end.

%% Field `(key req fkind)` of key `k` in a closed-world field list, else nil.
xa_rec_cw_field(K, Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Fs)) =:= K) of
            true -> al_car(Fs);
            false -> xa_rec_cw_field(K, al_cdr(Fs))
        end
    end.

%% True when the literal entries `ents` satisfy every field of `fs`: a required field present, and each present field's
%% value kind passing its guard.
xa_rec_cw_lit_fields_ok_p(Fs, Ents) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            F = al_car(Fs),
            Hit = xa_rec_cw_ent(al_car(F), Ents),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> case al_truthy(al_nth(1, F)) of
                    true -> nil;
                    false -> xa_rec_cw_lit_fields_ok_p(al_cdr(Fs), Ents)
                end;
                false -> case al_truthy(xa_rec_cw_val_ok_p(al_cdr(Hit), al_nth(2, F))) of
                    true -> xa_rec_cw_lit_fields_ok_p(al_cdr(Fs), Ents);
                    false -> nil
                end
            end
    end.

%% True when every literal key is a declared field (the exactness a closed record's predicate checks).
xa_rec_cw_lit_keys_in_p(Ents, Fs) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> true;
        false -> case al_null(xa_rec_cw_field(al_car(al_car(Ents)), Fs)) of
            true -> nil;
            false -> xa_rec_cw_lit_keys_in_p(al_cdr(Ents), Fs)
        end
    end.

%% True when every map of literal kind `lk` passes the record predicate of `canon`.
xa_rec_cw_lit_sat_p(Lk, Canon) ->
    Tb = xa_rec_cw_fields(Canon),
    case al_truthy(xa_rec_cw_lit_fields_ok_p(al_cdr(Tb), al_cdr(Lk))) of
        true ->
            case al_car(Tb) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_rec_cw_lit_keys_in_p(al_cdr(Lk), al_cdr(Tb))
            end;
        false -> nil
    end.

%% True when every value of kind `k` passes record guard kind `g` (`(M canon)`): the same canonical record, or a literal
%% satisfying it. Distinct canonical texts are never related, so any other shape keeps its guard.
xa_rec_cw_sat_p(K, G) ->
    case (K =:= G) of
        true -> true;
        false -> case (not (al_car(G) =:= m)) of
            true -> nil;
            false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= l)) of
                true -> xa_rec_cw_lit_sat_p(K, al_nth(1, G));
                false -> nil
            end
        end
    end.

%% Upper bound of two closed-world kinds at least one of which is a record kind: a literal joins the record it
%% satisfies, and every other mix widens to plain `map` (joined on with the other side).
xa_rec_cw_join_any(A, B) ->
    case (not al_truthy(xa_rec_cw_k_p(B))) of
        true -> xa_air_l_cw_join_nonopt("map", B);
        false -> case (not al_truthy(xa_rec_cw_k_p(A))) of
            true -> xa_air_l_cw_join_nonopt(A, "map");
            false -> case (A =:= B) of
                true -> A;
                false -> case ((al_car(A) =:= m) andalso
                    (al_car(B) =:= l) andalso
                    al_truthy(xa_rec_cw_lit_sat_p(B, al_nth(1, A)))) of
                    true -> A;
                    false -> case ((al_car(B) =:= m) andalso
                        (al_car(A) =:= l) andalso
                        al_truthy(xa_rec_cw_lit_sat_p(A, al_nth(1, B)))) of
                        true -> B;
                        false -> "map"
                    end
                end
            end
        end
    end.

%% Keyword name of a quoted keyword literal argument AST (`':k` -> `":k"`), else nil.
xa_rec_cw_qkey(X) ->
    case al_truthy(xa_rec_kw_lit_p(X)) of
        true -> xa_rec_kw_name(al_nth(1, X));
        false -> nil
    end.

%% Closed-world frame of a builtin call: `(rput key bn)` for `put`/`map-put` with a quoted keyword key, `(rget key bn)`
%% for a 2-argument `get`/`map-get` with one, `(rlit keys)` for a keyword-keyed `map` literal (or the empty
%% `(make-map)` its sugar expands from), else `(bi bn argc)`.
xa_rec_cw_bi_frame(Bn, Args, Argc) ->
    case ((Argc =:= 3) andalso
        ((Bn =:= "put") orelse (Bn =:= "map-put")) andalso
        (not al_null(xa_rec_cw_qkey(al_nth(1, Args))))) of
        true -> [rput, xa_rec_cw_qkey(al_nth(1, Args)), Bn];
        false -> case ((Argc =:= 2) andalso
            ((Bn =:= "get") orelse (Bn =:= "map-get")) andalso
            (not al_null(xa_rec_cw_qkey(al_nth(1, Args))))) of
            true -> [rget, xa_rec_cw_qkey(al_nth(1, Args)), Bn];
            false -> case ((Argc =:= 0) andalso (Bn =:= "make-map")) of
                true -> [rlit, nil];
                false -> case ((Bn =:= "map") andalso (not (xa_rec_cw_lit_keys(Args, nil) =:= bad))) of
                    true -> [rlit, xa_rec_cw_lit_keys(Args, nil)];
                    false -> Vf = xa_vlin_sv_cw_frame(Bn, Args, Argc),
                    case (Vf =:= nil orelse Vf =:= []) of
                        true -> [bi, Bn, Argc];
                        false -> Vf
                    end
                end
            end
        end
    end.

%% Keys of a `(map ':k1 v1 ...)` literal's argument ASTs in order, or `'bad` unless every key is a quoted keyword and
%% the arguments pair up.
xa_rec_cw_lit_keys(Args, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((not (is_list(Args) andalso Args =/= [])) orelse
            (not al_pairp(al_cdr(Args))) orelse
            al_null(xa_rec_cw_qkey(al_car(Args)))) of
            true -> bad;
            false -> xa_rec_cw_lit_keys(al_cdr(al_cdr(Args)), al_cons(xa_rec_cw_qkey(al_car(Args)), Acc))
        end
    end.

%% Literal kind of the entries `keys` with value kinds at the odd positions of `kinds` (push order), inserted in order
%% like the `map-put` chain the literal lowers to, so a repeated key keeps its last value.
xa_rec_cw_lit_kind(Keys, Kinds, Ents) ->
    case ((Keys =:= nil orelse Keys =:= []) orelse
        (not (is_list(Kinds) andalso Kinds =/= [])) orelse
        (not al_pairp(al_cdr(Kinds)))) of
        true -> al_cons(l, Ents);
        false ->
            xa_rec_cw_lit_kind(
                al_cdr(Keys),
                al_cdr(al_cdr(Kinds)),
                xa_append_fast(
                    xa_rec_cw_drop_ent(al_car(Keys), Ents, nil),
                    [al_cons(al_car(Keys), xa_air_l_cw_k1(al_nth(1, Kinds)))]
                )
            )
    end.

%% Kind of a keyword `put` of a value of kind `kv` under key `k` into a map of kind `k0`: a record stays itself when the
%% value passes the field's guard (or the key is an extra key of an open record), a literal records the entry, and
%% anything else takes the builtin's own result kind.
xa_rec_cw_put_kind(K, Bn, Ks, Ctx) ->
    K0 = al_car(Ks),
    Kv = al_nth(2, Ks),
    case (K0 =:= bot) of
        true -> bot;
        false -> case ((is_list(K0) andalso K0 =/= []) andalso (al_car(K0) =:= m)) of
            true -> Tb = xa_rec_cw_fields_memo(al_nth(1, K0), Ctx),
            F = xa_rec_cw_field(K, al_cdr(Tb)),
            case (F =:= nil orelse F =:= []) of
                true -> case al_truthy(al_car(Tb)) of
                    true -> K0;
                    false -> "map"
                end;
                false -> case al_truthy(xa_rec_cw_val_ok_p(Kv, al_nth(2, F))) of
                    true -> K0;
                    false -> "map"
                end
            end;
            false -> case ((is_list(K0) andalso K0 =/= []) andalso (al_car(K0) =:= l)) of
                true -> al_cons(l, xa_append_fast(xa_rec_cw_drop_ent(K, al_cdr(K0), nil), [al_cons(K, Kv)]));
                false -> xa_air_l_cw_bi_kind(Bn, 3, Ks)
            end
        end
    end.

%% Literal entries without key `k`.
xa_rec_cw_drop_ent(K, Ents, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(al_car(Ents)) =:= K) of
            true -> xa_rec_cw_drop_ent(K, al_cdr(Ents), Acc);
            false -> xa_rec_cw_drop_ent(K, al_cdr(Ents), al_cons(al_car(Ents), Acc))
        end
    end.

%% Kind of a keyword `get` of key `k` from a map of kind `k0`: a required record field's guard kind (nullable for an
%% optional field), a literal entry's kind (`nil` when absent), else the builtin's own result kind.
xa_rec_cw_get_kind(K, Bn, Ks, Ctx) ->
    K0 = al_car(Ks),
    case (K0 =:= bot) of
        true -> bot;
        false -> case ((is_list(K0) andalso K0 =/= []) andalso (al_car(K0) =:= m)) of
            true -> F = xa_rec_cw_field(K, al_cdr(xa_rec_cw_fields_memo(al_nth(1, K0), Ctx))),
            case ((F =:= nil orelse F =:= []) orelse (al_nth(2, F) =:= any) orelse (al_nth(2, F) =:= none)) of
                true -> none;
                false -> case al_truthy(al_nth(1, F)) of
                    true -> al_nth(2, F);
                    false -> xa_air_l_cw_join("nil", al_nth(2, F))
                end
            end;
            false -> case ((is_list(K0) andalso K0 =/= []) andalso (al_car(K0) =:= l)) of
                true -> E = xa_rec_cw_ent(K, al_cdr(K0)),
                case (E =:= nil orelse E =:= []) of
                    true -> "nil";
                    false -> al_cdr(E)
                end;
                false -> xa_air_l_cw_bi_kind(Bn, 2, Ks)
            end
        end
    end.

%% Run one closed-world record frame (`rput`, `rget`, `rlit`) over kind stack `vs`, returning `(new-stack . ctx)` (the
%% context's field-table memo slot 9 is filled for the record a `put`/`get` reads).
xa_rec_cw_step(Fr, Vs, Ctx) ->
    case (al_car(Fr) =:= vop) of
        true -> xa_vlin_sv_cw_step(Fr, Vs, Ctx);
        false -> case (al_car(Fr) =:= rlit) of
            true -> Pr = xa_air_l_cw_take(Vs, al_wrap((2 * xa_list_len(al_nth(1, Fr)))), nil),
            al_cons(al_cons(xa_rec_cw_lit_kind(al_nth(1, Fr), al_car(Pr), nil), al_cdr(Pr)), Ctx);
            false -> PutP = (al_car(Fr) =:= rput),
            Pr_1 = xa_air_l_cw_take(
                Vs,
                case al_truthy(PutP) of
                    true -> 3;
                    false -> 2
                end,
                nil
            ),
            Ks = xa_air_l_cw_k1_all(al_car(Pr_1), nil),
            K0 = al_car(Ks),
            Ctx1 = case ((is_list(K0) andalso K0 =/= []) andalso (al_car(K0) =:= m)) of
                true -> xa_rec_cw_memo_fill(al_nth(1, K0), Ctx);
                false -> Ctx
            end,
            al_cons(al_cons(case al_truthy(PutP) of
    true -> xa_rec_cw_put_kind(al_nth(1, Fr), al_nth(2, Fr), Ks, Ctx1);
    false -> xa_rec_cw_get_kind(al_nth(1, Fr), al_nth(2, Fr), Ks, Ctx1)
end, al_cdr(Pr_1)), Ctx1)
        end
    end.

%% Closed-world field table of `canon` from the context memo (slot 9), parsing it when absent.
xa_rec_cw_fields_memo(Canon, Ctx) ->
    Hit = xa_sb_get_val(Canon, al_at(Ctx, 9)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> xa_rec_cw_fields(Canon);
        false -> Hit
    end.

%% Context with `canon`'s closed-world field table memoized in slot 9 (field tables are never nil).
xa_rec_cw_memo_fill(Canon, Ctx) ->
    case al_truthy(xa_sb_has_p(Canon, al_at(Ctx, 9))) of
        true -> Ctx;
        false -> xa_air_l_cw_ctx_set(Ctx, 9, xa_sb_put(Canon, xa_rec_cw_fields(Canon), al_at(Ctx, 9)))
    end.

%% Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
%% exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
xa_air_l_cw_raw_ctor_kind(F64P, Args, Argc) ->
    Tg = case (is_list(Args) andalso Args =/= []) of
        true -> xa_air_l_unwrap_tag_sym(al_car(Args));
        false -> nil
    end,
    case (is_atom(Tg) andalso (not (Tg =:= nil orelse Tg =:= [])) andalso (Argc >= 2)) of
        true -> [
            s,
            case al_truthy(F64P) of
                true -> 'raw-f64-struct';
                false -> 'raw-i64-struct'
            end,
            al_wrap((Argc - 1)),
            al_str(Tg)
        ];
        false -> case al_truthy(F64P) of
            true -> "raw-f64-struct";
            false -> "raw-i64-struct"
        end
    end.

%% Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
%% with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
xa_air_l_cw_vec_lit_kind(Args, Argc) ->
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    case (Argc < 1) of
        true -> [s, tup, 0];
        false -> case ((is_list(A0) andalso A0 =/= []) andalso
            al_truthy(xa_air_proper_list_p(A0)) andalso
            (xa_list_len(A0) =:= 2) andalso
            al_truthy(xa_air_l_sym_eq(al_car(A0), "quote")) andalso
            is_atom(al_nth(1, A0)) andalso
            (not al_null(al_nth(1, A0)))) of
            true -> [s, struct, al_wrap((Argc - 1)), al_str(al_nth(1, A0))];
            false -> case (is_number(A0) andalso (not is_float(A0)) andalso al_truthy(xa_air_l_fixnum_fits(A0))) of
                true -> [r, A0, A0, Argc];
                false -> [s, tup, Argc]
            end
        end
    end.

%% The kind a verified plain-vector hypothesis assumes: a plain boxed vector of unknown length.
xa_cwh_plain_kind() ->
    [s, tup, nil].

%% True when every value of closed-world kind `k` is a plain tag-5 boxed vector (subtag 104): a plain vector or tuple,
%% a boxed struct, a `pvec` root, or an ADT value (`(R lo hi ...)`, which also types a vector literal whose first
%% element is a fixnum).
xa_cwh_plain_k_p(K) ->
    ((is_list(K) andalso K =/= []) andalso
        al_pairp(al_cdr(K)) andalso
        ((al_car(K) =:= r) orelse
            ((al_car(K) =:= s) andalso
                ((al_nth(1, K) =:= tup) orelse (al_nth(1, K) =:= struct) orelse (al_nth(1, K) =:= pvec))))).

%% True when an argument of kind `k` satisfies hypothesis `h` (`'bot`, a value that never arrives, satisfies all).
xa_cwh_sat_p(K, H) ->
    case (K =:= bot) of
        true -> true;
        false -> case al_truthy(xa_cwh_plain_k_p(H)) of
            true -> xa_cwh_plain_k_p(K);
            false -> xa_air_l_cw_sat_p(K, H)
        end
    end.

%% Hypothesis-eligible helpers: non-entry `def-` definitions that are neither hook names nor explicitly exported,
%% mapped to their def records (a name defined twice maps to `'dup` and is never eligible). A unit record predicate
%% `__xa_recg_*` never is: synthesized guards call it before their parameter's guard kind holds, which the walk (binding
%% each parameter to its guard kind throughout the body) would otherwise count as a proof.
xa_cwh_elig(Defs, Locals, Exports, Tfn, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            Nm = al_nth(0, D),
            xa_cwh_elig(
                al_cdr(Defs),
                Locals,
                Exports,
                Tfn,
                case (not (is_list(Nm) andalso al_truthy(xa_sb_get_val(Nm, Locals)))) of
                    true -> Acc;
                    false -> case al_truthy(xa_sb_has_p(Nm, Acc)) of
                        true -> xa_sb_put(Nm, dup, Acc);
                        false -> case ((not al_null(al_nth(5, D))) orelse
                            (Nm =:= Tfn) orelse
                            al_truthy(xa_air_l_cw_hook_name_p(Nm)) orelse
                            al_truthy(xa_sb_has_p(Nm, Exports)) orelse
                            al_truthy(string_eq_at(Nm, 0, "__xa_recg_"))) of
                            true -> Acc;
                            false -> xa_sb_put(Nm, D, Acc)
                        end
                    end
                end
            )
    end.

%% True when `nm` is a hypothesis-eligible helper of the closed-world context `ctx`.
xa_cwh_elig_p(Nm, Ctx) ->
    Eh = al_at(Ctx, 10),
    ((is_list(Eh) andalso Eh =/= []) andalso al_pairp(xa_sb_get_val(Nm, al_car(Eh)))).

%% Guard kinds of `nm`'s parameters with each hypothesis of `nm` in force taking its slot's place.
xa_cwh_guards(Nm, Gs, Ctx) ->
    Eh = al_at(Ctx, 10),
    Hs = case (is_list(Eh) andalso Eh =/= []) of
        true -> xa_sb_get_val(Nm, al_cdr(Eh));
        false -> nil
    end,
    case (Hs =:= nil orelse Hs =:= []) of
        true -> Gs;
        false -> xa_cwh_zip_guards(Hs, Gs, nil)
    end.

%% Worker of `xa-cwh-guards`: a hypothesis wins over the guard kind of its slot.
xa_cwh_zip_guards(Hs, Gs, Acc) ->
    case ((not (is_list(Hs) andalso Hs =/= [])) andalso (not (is_list(Gs) andalso Gs =/= []))) of
        true -> lists:reverse(Acc);
        false ->
            xa_cwh_zip_guards(
                case (is_list(Hs) andalso Hs =/= []) of
                    true -> al_cdr(Hs);
                    false -> nil
                end,
                case (is_list(Gs) andalso Gs =/= []) of
                    true -> al_cdr(Gs);
                    false -> nil
                end,
                al_cons(case ((is_list(Hs) andalso Hs =/= []) andalso (not al_null(al_car(Hs)))) of
                    true -> al_car(Hs);
                    false -> case (is_list(Gs) andalso Gs =/= []) of
                        true -> al_car(Gs);
                        false -> nil
                    end
                end, Acc)
            )
    end.

%% Track one direct call of eligible helper `nm` with argument kinds `kinds` in context slot 11.
xa_cwh_note(Nm, Kinds, Ctx) ->
    Eh = al_at(Ctx, 10),
    case ((not (is_list(Eh) andalso Eh =/= [])) orelse (not al_pairp(xa_sb_get_val(Nm, al_car(Eh))))) of
        true -> Ctx;
        false ->
            Tr = al_at(Ctx, 11),
            Old = xa_sb_get_val(Nm, Tr),
            N = xa_list_len(al_nth(1, xa_sb_get_val(Nm, al_car(Eh)))),
            xa_air_l_cw_ctx_set(
                Ctx,
                11,
                xa_sb_put(
                    Nm,
                    xa_cwh_merge(
                        xa_air_l_nth_or_nil(Old, 0),
                        xa_air_l_nth_or_nil(Old, 1),
                        xa_air_l_nth_or_nil(Old, 2),
                        (Old =:= nil orelse Old =:= []),
                        Kinds,
                        xa_sb_get_val(Nm, al_cdr(Eh)),
                        N,
                        nil,
                        nil,
                        nil
                    ),
                    Tr
                )
            )
    end.

%% Per-parameter call tracking `(recs plains oks)`: the record kind every call passing one passed (`'mix` for two
%% different ones), whether some call passed a plain vector, and whether every call satisfied the slot's hypothesis.
xa_cwh_merge(Rs, Ps, Oks, Fresh, Ks, Hs, N, Racc, Pacc, Oacc) ->
    case (N =< 0) of
        true -> [lists:reverse(Racc), lists:reverse(Pacc), lists:reverse(Oacc)];
        false ->
            K = case (is_list(Ks) andalso Ks =/= []) of
                true -> xa_air_l_cw_k1(al_car(Ks));
                false -> none
            end,
            R0 = case (is_list(Rs) andalso Rs =/= []) of
                true -> al_car(Rs);
                false -> nil
            end,
            H = case (is_list(Hs) andalso Hs =/= []) of
                true -> al_car(Hs);
                false -> nil
            end,
            R1 = case (not al_truthy(xa_rec_cw_k_p(K))) of
                true -> R0;
                false -> case ((R0 =:= nil orelse R0 =:= []) orelse (R0 =:= K)) of
                    true -> K;
                    false -> mix
                end
            end,
            P1 = case (((is_list(Ps) andalso Ps =/= []) andalso al_truthy(al_car(Ps))) orelse
                al_truthy(xa_cwh_plain_k_p(K))) of
                true -> true;
                false -> nil
            end,
            O1 = case ((al_truthy(Fresh) orelse ((is_list(Oks) andalso Oks =/= []) andalso al_truthy(al_car(Oks)))) andalso
                ((H =:= nil orelse H =:= []) orelse al_truthy(xa_cwh_sat_p(K, H)))) of
                true -> true;
                false -> nil
            end,
            xa_cwh_merge(
                case (is_list(Rs) andalso Rs =/= []) of
                    true -> al_cdr(Rs);
                    false -> nil
                end,
                case (is_list(Ps) andalso Ps =/= []) of
                    true -> al_cdr(Ps);
                    false -> nil
                end,
                case (is_list(Oks) andalso Oks =/= []) of
                    true -> al_cdr(Oks);
                    false -> nil
                end,
                Fresh,
                case (is_list(Ks) andalso Ks =/= []) of
                    true -> al_cdr(Ks);
                    false -> nil
                end,
                case (is_list(Hs) andalso Hs =/= []) of
                    true -> al_cdr(Hs);
                    false -> nil
                end,
                al_wrap((N - 1)),
                al_cons(R1, Racc),
                al_cons(P1, Pacc),
                al_cons(O1, Oacc)
            )
    end.

%% One closed-world walk under hypotheses `hyps`, returning `(list sr ctx1 logs)` so `xa-cwh-solve` can reuse the base
%% pass's converged return kinds, caller graph, and logs for incremental hypothesis iterations.
% local
xa_cwh_pass_raw(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps) ->
    Names = al_cdr(Ir),
    Bottoms = xa_air_l_cw_bot_kinds(Names, #{}),
    Eh = al_cons(Elig, Hyps),
    Ctx0 = al_vec([Cands, FnSigs, #{}, #{}, Bottoms, #{}, nil, nil, #{}, #{}, Eh, #{}, #{}]),
    Fx = xa_air_l_cw_fix(
        Names,
        Bottoms,
        al_car(Ir),
        Ctx0,
        al_wrap((al_wrap((8 * xa_list_len(Names))) + 64)),
        #{}
    ),
    Ctx1 = al_car(Fx),
    Sctx = al_vec([
        Cands,
        FnSigs,
        xa_air_l_cw_init_proofs(maps:keys(Cands), Cands, #{}),
        #{},
        al_at(Ctx1, 4),
        #{},
        nil,
        nil,
        al_at(Ctx1, 8),
        al_at(Ctx1, 9),
        Eh,
        #{},
        #{}
    ]),
    Sr = case al_null(al_cdr(Fx)) of
        true -> xa_air_l_cw_scan_defs(Defs, Sqs, Sctx, #{});
        false -> xa_air_l_cw_scan_logged(Defs, Sqs, al_car(Ir), al_cdr(Fx), Sctx, #{})
    end,
    [Sr, Ctx1, al_cdr(Fx)].

%% One closed-world walk under hypotheses `hyps` (the return-kind fixpoint, then the final scan), returning its
%% `(ctx . body-kinds)`; `ir` is xa-air-l-cw-infer-defs of `defs`.
xa_cwh_pass(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps) ->
    al_nth(0, xa_cwh_pass_raw(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps)).

%% Seeds the backward BFS queue and seen set with every hypothesis target in `dm`, then runs `xa-cwh-aff-bfs`.
% local
% !unique: Seen: !map
% -spec xa_cwh_aff_seed(any(), any(), any(), any(), map()) -> any().
xa_cwh_aff_seed(Ks, Callers, Dm, Wl, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xa_cwh_aff_bfs(Wl, nil, Callers, Dm, Seen, Wl);
        false ->
            Nm = al_car(Ks),
            case (al_truthy(xa_sb_has_p(Nm, Dm)) andalso (not maps:is_key(Nm, Seen))) of
                true -> xa_cwh_aff_seed(al_cdr(Ks), Callers, Dm, al_cons(Nm, Wl), al_put(Seen, Nm, true));
                false -> xa_cwh_aff_seed(al_cdr(Ks), Callers, Dm, Wl, Seen)
            end
    end.

%% Backward BFS over caller graph `callers`: collects every inferred def in `dm` that is in `hyps` or transitively calls
%% one, returning `(aff-list . aff-set)`.
% local
% !unique: Seen: !map
% -spec xa_cwh_aff_bfs(any(), any(), any(), any(), map(), any()) -> any().
xa_cwh_aff_bfs(Wl, CsRem, Callers, Dm, Seen, Acc) ->
    case (is_list(CsRem) andalso CsRem =/= []) of
        true -> C = al_car(CsRem),
        case (al_truthy(xa_sb_has_p(C, Dm)) andalso (not maps:is_key(C, Seen))) of
            true -> xa_cwh_aff_bfs(al_cons(C, Wl), al_cdr(CsRem), Callers, Dm, al_put(Seen, C, true), al_cons(C, Acc));
            false -> xa_cwh_aff_bfs(Wl, al_cdr(CsRem), Callers, Dm, Seen, Acc)
        end;
        false -> case (Wl =:= nil orelse Wl =:= []) of
            true -> al_cons(Acc, Seen);
            false -> Nm = al_car(Wl),
            Cs = xa_sb_get_val(Nm, Callers),
            xa_cwh_aff_bfs(
                al_cdr(Wl),
                case (Cs =:= nil orelse Cs =:= []) of
                    true -> nil;
                    false -> maps:keys(Cs)
                end,
                Callers,
                Dm,
                Seen,
                Acc
            )
        end
    end.

%% Resets return kinds of affected defs `xs` to `'bot` while leaving all unaffected entries of `rk` intact.
% local
xa_cwh_reset_rk(Xs, Rk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Rk;
        false -> xa_cwh_reset_rk(al_cdr(Xs), xa_sb_put(al_car(Xs), bot, Rk))
    end.

%% Incremental closed-world walk under `hyps`: re-runs `xa-air-l-cw-fix` only on the backward-reachable affected subset
%% from `hyps` (reusing `base`'s converged return kinds, caller graph, memo caches, and logs for all unaffected defs).
% local
xa_cwh_pass_inc(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps, Base) ->
    Logs0 = al_nth(2, Base),
    case (Logs0 =:= nil orelse Logs0 =:= []) of
        true -> xa_cwh_pass(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps);
        false ->
            Dm = al_car(Ir),
            Names = al_cdr(Ir),
            CtxB = al_nth(1, Base),
            Rk0 = al_at(CtxB, 4),
            Callers0 = al_at(CtxB, 5),
            Bcache0 = al_at(CtxB, 8),
            Rcache0 = al_at(CtxB, 9),
            Aff = xa_cwh_aff_seed(maps:keys(Hyps), Callers0, Dm, nil, #{}),
            AffList = al_car(Aff),
            AffSet = al_cdr(Aff),
            Eh = al_cons(Elig, Hyps),
            case (AffList =:= nil orelse AffList =:= []) of
                true ->
                    Sctx = al_vec([
                        Cands,
                        FnSigs,
                        xa_air_l_cw_init_proofs(maps:keys(Cands), Cands, #{}),
                        #{},
                        Rk0,
                        #{},
                        nil,
                        nil,
                        Bcache0,
                        Rcache0,
                        Eh,
                        #{},
                        #{}
                    ]),
                    xa_air_l_cw_scan_logged(Defs, Sqs, Dm, Logs0, Sctx, #{});
                false ->
                    RkSeed = xa_cwh_reset_rk(AffList, Rk0),
                    Ctx0 = al_vec([Cands, FnSigs, #{}, #{}, RkSeed, Callers0, nil, nil, Bcache0, Rcache0, Eh, #{}, #{}]),
                    Fx = xa_air_l_cw_fix(AffList, AffSet, Dm, Ctx0, al_wrap((al_wrap((8 * xa_list_len(Names))) + 64)), Logs0),
                    Ctx1 = al_car(Fx),
                    Sctx_1 = al_vec([
                        Cands,
                        FnSigs,
                        xa_air_l_cw_init_proofs(maps:keys(Cands), Cands, #{}),
                        #{},
                        al_at(Ctx1, 4),
                        #{},
                        nil,
                        nil,
                        al_at(Ctx1, 8),
                        al_at(Ctx1, 9),
                        Eh,
                        #{},
                        #{}
                    ]),
                    case al_null(al_cdr(Fx)) of
                        true -> xa_air_l_cw_scan_defs(Defs, Sqs, Sctx_1, #{});
                        false -> xa_air_l_cw_scan_logged(Defs, Sqs, Dm, al_cdr(Fx), Sctx_1, #{})
                    end
            end
    end.

%% Closed-world analysis with verified parameter kind hypotheses: the walk without hypotheses when no helper seeds one,
%% else the first walk under which every remaining hypothesis holds (at most 5 rounds, then none).
xa_cwh_solve(Defs, Sqs, Cands, FnSigs, Elig) ->
    Ir = xa_air_l_cw_infer_defs(Defs, Sqs, #{}, nil),
    B0 = xa_cwh_pass_raw(Defs, Sqs, Ir, Cands, FnSigs, Elig, #{}),
    Sr0 = al_nth(0, B0),
    Seeds = xa_cwh_seeds(Defs, Sqs, Elig, al_car(Sr0), #{}),
    case (al_len(Seeds) =:= 0) of
        true -> Sr0;
        false -> xa_cwh_iter_inc(Defs, Sqs, Ir, Cands, FnSigs, Elig, Seeds, Sr0, B0, 0)
    end.

%% Incremental re-walk under `hyps` until no hypothesis fails; `sr0`/`b0` hold the base walk without hypotheses.
% local
xa_cwh_iter_inc(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps, Sr0, B0, Round) ->
    Sr = xa_cwh_pass_inc(Defs, Sqs, Ir, Cands, FnSigs, Elig, Hyps, B0),
    Pr = xa_cwh_prune(maps:keys(Hyps), Hyps, al_at(al_car(Sr), 11), al_at(al_car(Sr), 3), nil),
    case (not al_truthy(al_cdr(Pr))) of
        true -> Sr;
        false -> case ((Round >= 4) orelse (al_len(al_car(Pr)) =:= 0)) of
            true -> Sr0;
            false -> xa_cwh_iter_inc(Defs, Sqs, Ir, Cands, FnSigs, Elig, al_car(Pr), Sr0, B0, al_wrap((Round + 1)))
        end
    end.

%% Hypotheses without the ones a call failed (all of a helper that escaped or was never called); `(hyps . changed)`.
xa_cwh_prune(Names, Hyps, Tr, Esc, Changed) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Hyps, Changed);
        false ->
            Nm = al_car(Names),
            Te = xa_sb_get_val(Nm, Tr),
            Hs = xa_sb_get_val(Nm, Hyps),
            Nhs = case ((Te =:= nil orelse Te =:= []) orelse al_truthy(xa_sb_has_p(Nm, Esc))) of
                true -> nil;
                false -> xa_cwh_keep(Hs, al_nth(2, Te), nil)
            end,
            case (Nhs =:= Hs) of
                true -> xa_cwh_prune(al_cdr(Names), Hyps, Tr, Esc, Changed);
                false -> case al_truthy(xa_air_l_has_nonnil_p(Nhs)) of
                    true -> xa_cwh_prune(al_cdr(Names), xa_sb_put(Nm, Nhs, Hyps), Tr, Esc, true);
                    false -> xa_cwh_prune(al_cdr(Names), maps:remove(Nm, Hyps), Tr, Esc, true)
                end
            end
    end.

%% Hypotheses `hs` with each slot every call did not satisfy (`oks`) cleared.
xa_cwh_keep(Hs, Oks, Acc) ->
    case (not (is_list(Hs) andalso Hs =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_cwh_keep(
                al_cdr(Hs),
                case (is_list(Oks) andalso Oks =/= []) of
                    true -> al_cdr(Oks);
                    false -> nil
                end,
                al_cons(case ((not al_null(al_car(Hs))) andalso
                    (is_list(Oks) andalso Oks =/= []) andalso
                    al_truthy(al_car(Oks))) of
                    true -> al_car(Hs);
                    false -> nil
                end, Acc)
            )
    end.

%% Seed hypotheses from the tracking of a walk without them: per eligible, non-escaped helper, its parameters' seeds. A
%% plain-vector seed needs a single-form, setq-free, self-tail loop body: the shape whose entry guards the self-tail
%% bypass (xa-air-l-s1-plan) skips on every iteration.
xa_cwh_seeds(Defs, Sqs, Elig, Ctx, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            Nm = al_nth(0, D),
            Te = case (is_list(Nm) andalso
                (xa_sb_get_val(Nm, Elig) =:= D) andalso
                (not al_truthy(xa_sb_has_p(Nm, al_at(Ctx, 3))))) of
                true -> xa_sb_get_val(Nm, al_at(Ctx, 11));
                false -> nil
            end,
            Body = al_nth(4, D),
            Sq = al_car(Sqs),
            LoopP = case (is_list(Te) andalso Te =/= []) of
                true ->
                    case (is_list(Body) andalso Body =/= []) of
                        true ->
                            case al_null(al_cdr(Body)) of
                                true ->
                                    case ((Sq =:= nil orelse Sq =:= []) orelse (al_len(Sq) =:= 0)) of
                                        true ->
                                            case al_truthy(xa_air_l_cw_tail_self_p(Nm, Body)) of
                                                true ->
                                                    xa_air_l_s1_mentions_p([al_car(Body)], al_sym(Nm));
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
            Hs = case (Te =:= nil orelse Te =:= []) of
                true -> nil;
                false ->
                    xa_cwh_seed_params(
                        al_nth(9, D),
                        xa_air_l_cw_guards(D),
                        al_nth(0, Te),
                        al_nth(1, Te),
                        Sq,
                        LoopP,
                        nil
                    )
            end,
            xa_cwh_seeds(
                al_cdr(Defs),
                al_cdr(Sqs),
                Elig,
                Ctx,
                case al_truthy(xa_air_l_has_nonnil_p(Hs)) of
                    true -> xa_sb_put(Nm, Hs, Acc);
                    false -> Acc
                end
            )
    end.

%% Per-parameter seeds: the record kind every record-passing call agreed on, for an unguarded or `map`-guarded
%% parameter, or the plain-vector kind for an unguarded or `vec`-guarded loop parameter some call passes one; never a
%% parameter the body reassigns (`sq`).
xa_cwh_seed_params(Rnames, Gs, Rs, Ps, Sq, LoopP, Acc) ->
    case (not (is_list(Rnames) andalso Rnames =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Pn = al_car(Rnames),
            G = case (is_list(Gs) andalso Gs =/= []) of
                true -> al_car(Gs);
                false -> nil
            end,
            R = case (is_list(Rs) andalso Rs =/= []) of
                true -> al_car(Rs);
                false -> nil
            end,
            H = case ((not is_list(Pn)) orelse
                ((not (Sq =:= nil orelse Sq =:= [])) andalso al_truthy(xa_sb_has_p(Pn, Sq)))) of
                true -> nil;
                false -> case (((G =:= nil orelse G =:= []) orelse (G =:= "map")) andalso al_truthy(xa_rec_cw_k_p(R))) of
                    true -> R;
                    false -> case (G =:= "list") of
                        true -> "plist";
                        false -> case (al_truthy(LoopP) andalso
                            (is_list(Ps) andalso Ps =/= []) andalso
                            al_truthy(al_car(Ps)) andalso
                            ((G =:= nil orelse G =:= []) orelse (G =:= "vec"))) of
                            true -> xa_cwh_plain_kind();
                            false -> nil
                        end
                    end
                end
            end,
            xa_cwh_seed_params(
                al_cdr(Rnames),
                case (is_list(Gs) andalso Gs =/= []) of
                    true -> al_cdr(Gs);
                    false -> nil
                end,
                case (is_list(Rs) andalso Rs =/= []) of
                    true -> al_cdr(Rs);
                    false -> nil
                end,
                case (is_list(Ps) andalso Ps =/= []) of
                    true -> al_cdr(Ps);
                    false -> nil
                end,
                Sq,
                LoopP,
                al_cons(H, Acc)
            )
    end.

%% Apply verified hypotheses (`eh`, context slot 10) to the rewritten definitions: a `(kind map)` fact on each record
%% parameter, and a never-failing `__xa_plain_vec_p` guard around the body for each plain-vector one.
xa_cwh_apply_defs(Defs, Sqs, Eh, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Defs),
            Hs = case ((is_list(Eh) andalso Eh =/= []) andalso is_list(al_nth(0, D))) of
                true -> xa_sb_get_val(al_nth(0, D), al_cdr(Eh));
                false -> nil
            end,
            xa_cwh_apply_defs(
                al_cdr(Defs),
                al_cdr(Sqs),
                Eh,
                al_cons(case (Hs =:= nil orelse Hs =:= []) of
                    true -> D;
                    false ->
                        xa_dws_def_keep(
                            D,
                            [al_nth(0, D) | [xa_cwh_map_facts(al_nth(1, D), Hs, nil) | [al_nth(2, D) | [al_nth(3, D) | al_cons(xa_cwh_wrap_plain(al_nth(4, D), al_nth(9, D), Hs), xa_air_l_def_tail(D, 5))]]]]
                        )
                end, Acc)
            )
    end.

%% Parameter specs with `(kind map)` added to each parameter holding a verified record hypothesis.
xa_cwh_map_facts(Ps, Hs, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            F0 = case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                true -> al_nth(2, P);
                false -> nil
            end,
            Mf = ["kind", "map"],
            RecP = case (is_list(Hs) andalso Hs =/= []) of
                true ->
                    case al_truthy(xa_rec_cw_k_p(al_car(Hs))) of
                        true ->
                            ((is_list(P) andalso P =/= []) andalso
                                al_pairp(al_cdr(P)) andalso
                                (not al_truthy(xa_air_h2l_bce_mem_fact_p(Mf, F0))));
                        false -> nil
                    end;
                false -> nil
            end,
            xa_cwh_map_facts(
                al_cdr(Ps),
                case (is_list(Hs) andalso Hs =/= []) of
                    true -> al_cdr(Hs);
                    false -> nil
                end,
                al_cons(case al_truthy(RecP) of
                    true -> [al_nth(0, P), al_nth(1, P), al_cons(Mf, F0)];
                    false -> P
                end, Acc)
            )
    end.

%% Single-form body wrapped in one `(if (__xa_plain_vec_p p) ... (__xa_b_error ...))` guard per plain-vector parameter,
%% the synthesized guard shape xa-air-l-s1-plan peels.
xa_cwh_wrap_plain(Body, Rnames, Hs) ->
    case ((not (is_list(Body) andalso Body =/= [])) orelse (not al_null(al_cdr(Body)))) of
        true -> Body;
        false -> [xa_cwh_wrap_plain_loop(al_car(Body), Rnames, Hs)]
    end.

%% Worker of `xa-cwh-wrap-plain`.
xa_cwh_wrap_plain_loop(Core, Rnames, Hs) ->
    case ((not (is_list(Rnames) andalso Rnames =/= [])) orelse (not (is_list(Hs) andalso Hs =/= []))) of
        true -> Core;
        false ->
            xa_cwh_wrap_plain_loop(
                case (al_truthy(xa_cwh_plain_k_p(al_car(Hs))) andalso is_list(al_car(Rnames))) of
                    true -> ['if', ['__xa_plain_vec_p', al_sym(al_car(Rnames))], Core, ['__xa_b_error', "Runtime type error\n"]];
                    false -> Core
                end,
                al_cdr(Rnames),
                al_cdr(Hs)
            )
    end.

% local
xa_air_ptw_kind_ok_p(K) ->
    ((K =:= i64) orelse (K =:= f64) orelse (K =:= i32) orelse (K =:= f32) orelse (K =:= u8)).

% local
xa_air_ptw_trap_rt_p(Rtn) ->
    case is_list(Rtn) of
        true ->
            case string_eq_at(Rtn, 0, "rt_err_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case string_eq_at(Rtn, 0, "rt_prim_oob") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case string_eq_at(Rtn, 0, "rt_w1d_err_") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    (Rtn =:= "rt_sb_stack_err")
                            end
                    end
            end;
        false -> nil
    end.

% local
xa_air_ptw_fbip_rt_p(Rtn) ->
    K = xa_air_pwf_rt_kind(Rtn),
    case (not (K =:= nil orelse K =:= [])) of true -> xa_air_ptw_kind_ok_p(K); false -> nil end.

%% True when every site in `sites` has an allowed packed-vector kind (rejects strbuf).
% local
xa_air_ptw_sites_kind_ok_p(Sites) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> true;
        false -> case (not al_truthy(xa_air_ptw_kind_ok_p(al_nth(5, al_car(Sites))))) of
            true -> nil;
            false -> xa_air_ptw_sites_kind_ok_p(al_cdr(Sites))
        end
    end.

%% True when any key in `ks` begins with `"ptw_"` (avoids block/SSA name collisions).
% local
xa_air_ptw_has_pfx_p(Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (is_list(al_car(Ks)) andalso al_truthy(string_eq_at(al_car(Ks), 0, "ptw_"))) of
            true -> true;
            false -> xa_air_ptw_has_pfx_p(al_cdr(Ks))
        end
    end.

%% Scan instructions of one block for strict no-alloc/no-GC/no-sandbox eligibility; returns (ok . callees).
% local
xa_air_ptw_scan_insts(Insts, I, N, Callees) ->
    case (I >= N) of
        true -> al_cons(true, Callees);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_pwf_op(Ins),
            Args = xa_air_inst_args(Ins),
            case al_truthy(xa_air_pwf_safe_inst_p(Ins)) of
                true -> xa_air_ptw_scan_insts(Insts, al_wrap((I + 1)), N, Callees);
                false -> case (Op =:= "call.rt") of
                    true -> Rtn = xa_air_v_callee_name(Args),
                    case (al_truthy(xa_air_ptw_trap_rt_p(Rtn)) orelse al_truthy(xa_air_ptw_fbip_rt_p(Rtn))) of
                        true -> xa_air_ptw_scan_insts(Insts, al_wrap((I + 1)), N, Callees);
                        false -> [nil]
                    end;
                    false -> case ((Op =:= "call") andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                        (not al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(Ins), "wproof")))) of
                        true -> xa_air_ptw_scan_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_cons(al_cons(al_str(xa_air_v_op_arg1(al_car(Args))), al_cdr(Args)), Callees)
                        );
                        false -> [nil]
                    end
                end
            end
    end.

%% Scan all blocks of fn for no-alloc/no-GC eligibility; returns (ok . callees).
% local
xa_air_ptw_scan_blks(Blocks, B, Nb, Callees) ->
    case (B >= Nb) of
        true -> al_cons(true, Callees);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Top = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) of
                true -> [nil];
                false ->
                    Ir = xa_air_ptw_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), Callees),
                    case (not al_truthy(al_car(Ir))) of
                        true -> [nil];
                        false -> case ((Top =:= "jump") orelse
                            (Top =:= "br") orelse
                            (Top =:= "switch") orelse
                            (Top =:= "ret") orelse
                            (Top =:= "trap")) of
                            true -> xa_air_ptw_scan_blks(Blocks, al_wrap((B + 1)), Nb, al_cdr(Ir));
                            false -> case ((Top =:= "tailcall") andalso
                                (is_list(Targs) andalso Targs =/= []) andalso
                                (xa_air_v_op_tag(al_car(Targs)) =:= 'imm-sym') andalso
                                (not al_truthy(xa_air_v_has_attr_p(xa_air_term_attrs(Term), "wproof")))) of
                                true -> xa_air_ptw_scan_blks(
                                    Blocks,
                                    al_wrap((B + 1)),
                                    Nb,
                                    al_cons(al_cons(al_str(xa_air_v_op_arg1(al_car(Targs))), al_cdr(Targs)), al_cdr(Ir))
                                );
                                false -> [nil]
                            end
                        end
                    end
            end
    end.

% local
xa_air_ptw_has_loop_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, B)), "loop-header")) of
            true -> true;
            false -> xa_air_ptw_has_loop_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

% local
xa_air_ptw_pick_param(Params, Idx) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false ->
            P = al_car(Params),
            case (al_str(xa_air_v_param_type(P)) =:= "val") of
                true -> al_cons(Idx, xa_air_v_param_name(P));
                false -> xa_air_ptw_pick_param(al_cdr(Params), al_wrap((Idx + 1)))
            end
    end.

% local
xa_air_ptw_sites_kind(Sites, K) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> K;
        false ->
            Sk = al_nth(5, al_car(Sites)),
            case (K =:= nil orelse K =:= []) of
                true -> xa_air_ptw_sites_kind(al_cdr(Sites), Sk);
                false -> case (K =:= Sk) of
                    true -> xa_air_ptw_sites_kind(al_cdr(Sites), K);
                    false -> mix
                end
            end
    end.

% local
xa_air_ptw_all_names(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_air_ptw_all_names(al_cdr(Fns), al_put(Acc, xa_air_fn_name(al_car(Fns)), true))
    end.

%% Analyze one function into candidate record `#(fn pidx pname kind sites callees blkidx rr preds)` or nil.
% local
xa_air_ptw_analyze_fn(Fn, AllNames) ->
    Fname = xa_air_fn_name(Fn),
    Flen = al_len(Fname),
    Attrs = xa_air_fn_attrs(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    Elig = case (Nb >= 2) of
        true ->
            case al_truthy(xa_air_v_has_attr_p(Attrs, "loop-opt")) of
                true ->
                    ((not al_truthy(xa_air_v_has_attr_p(Attrs, "entry"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "acr-preempt"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "wproof-calls"))) andalso
                        (not al_truthy(xa_air_v_has_attr_p(Attrs, "ffi-export"))) andalso
                        (not ((Flen >= 5) andalso al_truthy(string_eq_at(Fname, al_wrap((Flen - 5)), "__pwf")))) andalso
                        (not maps:is_key((Fname ++ "__pwf"), AllNames)) andalso
                        (not al_truthy(xa_air_ptw_has_pfx_p(maps:keys(xa_air_fn_blkidx(Fn))))) andalso
                        (not al_truthy(xa_air_ptw_has_pfx_p(maps:keys(xa_air_fn_valtbl(Fn))))) andalso
                        (not al_truthy(xa_air_pwf_entry_loop_p(Blocks, 0, Nb, xa_air_blk_name(al_at(Blocks, 0))))));
                false -> nil
            end;
        false -> nil
    end,
    case (not al_truthy(Elig)) of
        true -> nil;
        false ->
            Pp = xa_air_ptw_pick_param(xa_air_blk_params(al_at(Blocks, 0)), 0),
            case (Pp =:= nil orelse Pp =:= []) of
                true -> nil;
                false ->
                    Blkidx = xa_air_fn_blkidx(Fn),
                    Cfg = xa_air_pwf_cfg(Blocks, 0, Nb, Blkidx, #{}, #{}),
                    Preds = al_car(Cfg),
                    Defs = xa_air_pwf_defs(Blocks, 0, Nb, nil, 0, #{}),
                    Uses = xa_air_pwf_uses(Blocks, 0, Nb, #{}),
                    Sites = xa_air_pwf_sites(Blocks, 0, Nb, Preds, Defs, Uses, Blkidx, nil),
                    case (not al_truthy(xa_air_ptw_sites_kind_ok_p(Sites))) of
                        true -> nil;
                        false ->
                            Sk = xa_air_ptw_sites_kind(Sites, nil),
                            case (Sk =:= mix) of
                                true -> nil;
                                false ->
                                    Sr = xa_air_ptw_scan_blks(Blocks, 0, Nb, nil),
                                    case (not al_truthy(al_car(Sr))) of
                                        true -> nil;
                                        false ->
                                            Rr = xa_air_opt_blks_rpo(Blocks, Blkidx),
                                            al_vec([Fn, al_car(Pp), al_cdr(Pp), Sk, Sites, al_cdr(Sr), Blkidx, Rr, Preds])
                                    end
                            end
                    end
            end
    end.

% local
xa_air_ptw_collect(Fns, AllNames, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            R = xa_air_ptw_analyze_fn(al_car(Fns), AllNames),
            xa_air_ptw_collect(
                al_cdr(Fns),
                AllNames,
                case (R =:= nil orelse R =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, xa_air_fn_name(al_car(Fns)), R)
                end
            )
    end.

% local
xa_air_ptw_prop_kind_callees(Cs, Cands, K) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> K;
        false ->
            Cn = al_car(al_car(Cs)),
            Cr = maps:get(Cn, Cands, nil),
            Ck = case (Cr =:= nil orelse Cr =:= []) of
                true -> nil;
                false -> al_at(Cr, 3)
            end,
            case (Ck =:= nil orelse Ck =:= []) of
                true -> xa_air_ptw_prop_kind_callees(al_cdr(Cs), Cands, K);
                false -> case (K =:= nil orelse K =:= []) of
                    true -> xa_air_ptw_prop_kind_callees(al_cdr(Cs), Cands, Ck);
                    false -> case (K =:= Ck) of
                        true -> xa_air_ptw_prop_kind_callees(al_cdr(Cs), Cands, K);
                        false -> mix
                    end
                end
            end
    end.

% local
xa_air_ptw_prop_kinds_step(Ks, Cands, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Cands, Chg);
        false ->
            Nm = al_car(Ks),
            R = maps:get(Nm, Cands, nil),
            K0 = al_at(R, 3),
            case (not (K0 =:= nil orelse K0 =:= [])) of
                true -> xa_air_ptw_prop_kinds_step(al_cdr(Ks), Cands, Chg);
                false ->
                    Nk = xa_air_ptw_prop_kind_callees(al_at(R, 5), Cands, nil),
                    case ((not (Nk =:= nil orelse Nk =:= [])) andalso (not (Nk =:= mix))) of
                        true ->
                            xa_air_ptw_prop_kinds_step(
                                al_cdr(Ks),
                                al_put(Cands, Nm, al_vec([
                                    al_at(R, 0),
                                    al_at(R, 1),
                                    al_at(R, 2),
                                    Nk,
                                    al_at(R, 4),
                                    al_at(R, 5),
                                    al_at(R, 6),
                                    al_at(R, 7),
                                    al_at(R, 8)
                                ])),
                                true
                            );
                        false -> xa_air_ptw_prop_kinds_step(al_cdr(Ks), Cands, Chg)
                    end
            end
    end.

% local
xa_air_ptw_prop_kinds(Cands, Rounds) ->
    case (Rounds =< 0) of
        true -> Cands;
        false ->
            Pr = xa_air_ptw_prop_kinds_step(maps:keys(Cands), Cands, nil),
            case al_truthy(al_cdr(Pr)) of
                true -> xa_air_ptw_prop_kinds(al_car(Pr), al_wrap((Rounds - 1)));
                false -> al_car(Pr)
            end
    end.

% local
xa_air_ptw_callees_in_p(Cs, Cands) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(al_car(Cs)), Cands)) of
            true -> nil;
            false -> xa_air_ptw_callees_in_p(al_cdr(Cs), Cands)
        end
    end.

% local
xa_air_ptw_prune_callees(Ks, Cands, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Cands, Chg);
        false ->
            Nm = al_car(Ks),
            R = maps:get(Nm, Cands, nil),
            case ((not al_null(al_at(R, 3))) andalso al_truthy(xa_air_ptw_callees_in_p(al_at(R, 5), Cands))) of
                true -> xa_air_ptw_prune_callees(al_cdr(Ks), Cands, Chg);
                false -> xa_air_ptw_prune_callees(al_cdr(Ks), maps:remove(Nm, Cands), true)
            end
    end.

% local
xa_air_ptw_xfer_insts(Insts, I, N, St, Cands, Retp) ->
    case (I >= N) of
        true -> al_cons(true, St);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_pwf_op(Ins),
            Args = xa_air_inst_args(Ins),
            Dst = xa_air_pwf_dst(Ins),
            case ((Op =:= "l.copy") orelse (Op =:= "h.refine")) of
                true -> V = case (is_list(Args) andalso Args =/= []) of
                    true -> xa_air_pwf_var(al_car(Args));
                    false -> nil
                end,
                Vk = case (V =:= nil orelse V =:= []) of
                    true -> nil;
                    false -> maps:get(V, St, nil)
                end,
                St1 = case (Dst =:= nil orelse Dst =:= []) of
                    true -> St;
                    false -> case (Vk =:= nil orelse Vk =:= []) of
                        true -> xa_air_pwf_kill(St, Dst);
                        false -> al_put(St, Dst, Vk)
                    end
                end,
                xa_air_ptw_xfer_insts(Insts, al_wrap((I + 1)), N, St1, Cands, Retp);
                false -> case (Op =:= "call") of
                    true -> Cn = al_str(xa_air_v_op_arg1(al_car(Args))),
                    Cr = maps:get(Cn, Cands, nil),
                    Ca = case (Cr =:= nil orelse Cr =:= []) of
                        true -> nil;
                        false -> al_nth(al_at(Cr, 1), al_cdr(Args))
                    end,
                    Cv = case (Ca =:= nil orelse Ca =:= []) of
                        true -> nil;
                        false -> xa_air_pwf_var(Ca)
                    end,
                    Ok = ((not (Cr =:= nil orelse Cr =:= [])) andalso
                        (not (Cv =:= nil orelse Cv =:= [])) andalso
                        (maps:get(Cv, St, nil) =:= al_at(Cr, 3))),
                    case (not al_truthy(Ok)) of
                        true -> al_cons(nil, St);
                        false ->
                            Rk = maps:get(Cn, Retp, nil),
                            St1_1 = case (Dst =:= nil orelse Dst =:= []) of
                                true -> St;
                                false -> case (Rk =:= nil orelse Rk =:= []) of
                                    true -> xa_air_pwf_kill(St, Dst);
                                    false -> al_put(St, Dst, Rk)
                                end
                            end,
                            xa_air_ptw_xfer_insts(Insts, al_wrap((I + 1)), N, St1_1, Cands, Retp)
                    end;
                    false -> case ((Op =:= "call.rt") andalso al_truthy(xa_air_ptw_fbip_rt_p(xa_air_v_callee_name(Args)))) of
                        true -> Fk = xa_air_pwf_rt_kind(xa_air_v_callee_name(Args)),
                        V_1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                            true -> xa_air_pwf_var(al_nth(1, Args));
                            false -> nil
                        end,
                        Ok_1 = ((not (V_1 =:= nil orelse V_1 =:= [])) andalso (maps:get(V_1, St, nil) =:= Fk)),
                        case (not al_truthy(Ok_1)) of
                            true -> al_cons(nil, St);
                            false ->
                                St1_2 = case (Dst =:= nil orelse Dst =:= []) of
                                    true -> St;
                                    false -> al_put(St, Dst, Fk)
                                end,
                                xa_air_ptw_xfer_insts(Insts, al_wrap((I + 1)), N, St1_2, Cands, Retp)
                        end;
                        false -> xa_air_ptw_xfer_insts(Insts, al_wrap((I + 1)), N, xa_air_pwf_kill(St, Dst), Cands, Retp)
                    end
                end
            end
    end.

% local
xa_air_ptw_meet_two(Ks, M1, M2, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            V1 = maps:get(K, M1, nil),
            xa_air_ptw_meet_two(
                al_cdr(Ks),
                M1,
                M2,
                case (V1 =:= maps:get(K, M2, nil)) of
                    true -> al_put(Acc, K, V1);
                    false -> Acc
                end
            )
    end.

% local
xa_air_ptw_join_edges(Es, Exits, Params, Pacc, StAcc, FirstP, StrictP) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> al_cons(StAcc, Pacc);
        false ->
            E = al_car(Es),
            Pst0 = maps:get(al_nth(0, E), Exits, nil),
            case ((Pst0 =:= nil orelse Pst0 =:= []) andalso (not al_truthy(StrictP))) of
                true -> xa_air_ptw_join_edges(al_cdr(Es), Exits, Params, Pacc, StAcc, FirstP, StrictP);
                false ->
                    Pst = case (Pst0 =:= nil orelse Pst0 =:= []) of
                        true -> #{};
                        false -> Pst0
                    end,
                    Nst = case al_truthy(FirstP) of
                        true -> Pst;
                        false -> xa_air_ptw_meet_two(maps:keys(StAcc), StAcc, Pst, #{})
                    end,
                    Eargs = al_nth(2, E),
                    Np = xa_air_ptw_join_pargs(Params, Eargs, Pst, Pacc, FirstP, 0),
                    xa_air_ptw_join_edges(al_cdr(Es), Exits, Params, Np, Nst, nil, StrictP)
            end
    end.

% local
xa_air_ptw_join_pargs(Params, Eargs, Pst, Pacc, FirstP, Idx) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Eargs =:= nil orelse Eargs =:= [])) of
        true -> Pacc;
        false ->
            Pn = xa_air_v_param_name(al_car(Params)),
            Av = xa_air_pwf_var(al_car(Eargs)),
            Ak = case (Av =:= nil orelse Av =:= []) of
                true -> nil;
                false -> maps:get(Av, Pst, nil)
            end,
            Np = case al_truthy(FirstP) of
                true -> case (Ak =:= nil orelse Ak =:= []) of
                    true -> Pacc;
                    false -> al_put(Pacc, Pn, Ak)
                end;
                false -> case (maps:get(Pn, Pacc, nil) =:= Ak) of
                    true -> Pacc;
                    false -> xa_air_pwf_kill(Pacc, Pn)
                end
            end,
            xa_air_ptw_join_pargs(al_cdr(Params), al_cdr(Eargs), Pst, Np, FirstP, al_wrap((Idx + 1)))
    end.

% local
xa_air_ptw_merge_params(Ks, Pm, St) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> St;
        false -> xa_air_ptw_merge_params(al_cdr(Ks), Pm, al_put(St, al_car(Ks), maps:get(al_car(Ks), Pm, nil)))
    end.

% local
xa_air_ptw_walk_pass(Rpo, Blocks, Preds, Cands, Retp, Exits, EntrySt, StrictP, OkP, RetK, RetSeen) ->
    case ((Rpo =:= nil orelse Rpo =:= []) orelse (not al_truthy(OkP))) of
        true -> [OkP, Exits, RetK, RetSeen];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Es = maps:get(B, Preds, nil),
            St0 = case (B =:= 0) of
                true -> EntrySt;
                false ->
                    Jr = xa_air_ptw_join_edges(Es, Exits, xa_air_blk_params(Blk), #{}, #{}, true, StrictP),
                    xa_air_ptw_merge_params(maps:keys(al_cdr(Jr)), al_cdr(Jr), al_car(Jr))
            end,
            Insts = xa_air_blk_insts(Blk),
            Xr = xa_air_ptw_xfer_insts(Insts, 0, xa_air_v_ninsts(Insts), St0, Cands, Retp),
            case (not al_truthy(al_car(Xr))) of
                true -> [nil, Exits, nil, nil];
                false ->
                    St1 = al_cdr(Xr),
                    Term = xa_air_blk_term(Blk),
                    Top = case (Term =:= nil orelse Term =:= []) of
                        true -> "";
                        false -> al_str(xa_air_term_op(Term))
                    end,
                    Targs = case (Term =:= nil orelse Term =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Term)
                    end,
                    case (Top =:= "tailcall") of
                        true -> Cn = al_str(xa_air_v_op_arg1(al_car(Targs))),
                        Cr = maps:get(Cn, Cands, nil),
                        Ca = case (Cr =:= nil orelse Cr =:= []) of
                            true -> nil;
                            false -> al_nth(al_at(Cr, 1), al_cdr(Targs))
                        end,
                        Cv = case (Ca =:= nil orelse Ca =:= []) of
                            true -> nil;
                            false -> xa_air_pwf_var(Ca)
                        end,
                        Tok = ((not (Cr =:= nil orelse Cr =:= [])) andalso
                            (not (Cv =:= nil orelse Cv =:= [])) andalso
                            (maps:get(Cv, St1, nil) =:= al_at(Cr, 3))),
                        Rk = case al_truthy(Tok) of
                            true -> maps:get(Cn, Retp, nil);
                            false -> nil
                        end,
                        Nrk = case (not al_truthy(RetSeen)) of
                            true -> Rk;
                            false -> case (RetK =:= Rk) of
                                true -> RetK;
                                false -> nil
                            end
                        end,
                        xa_air_ptw_walk_pass(
                            al_cdr(Rpo),
                            Blocks,
                            Preds,
                            Cands,
                            Retp,
                            al_put(Exits, B, St1),
                            EntrySt,
                            StrictP,
                            Tok,
                            Nrk,
                            true
                        );
                        false -> case (Top =:= "ret") of
                            true -> Rv = case ((is_list(Targs) andalso Targs =/= []) andalso al_null(al_cdr(Targs))) of
                                true -> xa_air_pwf_var(al_car(Targs));
                                false -> nil
                            end,
                            Rk_1 = case (Rv =:= nil orelse Rv =:= []) of
                                true -> nil;
                                false -> maps:get(Rv, St1, nil)
                            end,
                            Nrk_1 = case (not al_truthy(RetSeen)) of
                                true -> Rk_1;
                                false -> case (RetK =:= Rk_1) of
                                    true -> RetK;
                                    false -> nil
                                end
                            end,
                            xa_air_ptw_walk_pass(
                                al_cdr(Rpo),
                                Blocks,
                                Preds,
                                Cands,
                                Retp,
                                al_put(Exits, B, St1),
                                EntrySt,
                                StrictP,
                                true,
                                Nrk_1,
                                true
                            );
                            false -> xa_air_ptw_walk_pass(
                                al_cdr(Rpo),
                                Blocks,
                                Preds,
                                Cands,
                                Retp,
                                al_put(Exits, B, St1),
                                EntrySt,
                                StrictP,
                                true,
                                RetK,
                                RetSeen
                            )
                        end
                    end
            end
    end.

% local
xa_air_ptw_sites_ok_p(Sites, Exits) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> true;
        false ->
            S = al_car(Sites),
            St = maps:get(al_nth(0, S), Exits, nil),
            case ((not (St =:= nil orelse St =:= [])) andalso (maps:get(al_nth(4, S), St, nil) =:= al_nth(5, S))) of
                true -> xa_air_ptw_sites_ok_p(al_cdr(Sites), Exits);
                false -> nil
            end
    end.

%% Iterate RPO dataflow until exit maps stabilize (fail-closed if round cap 16 is exhausted).
% local
xa_air_ptw_verify_fp(Rpo, Blocks, Preds, Sites, Cands, Retp, Est, Exits, PrevExits, Rounds) ->
    case (Rounds =< 0) of
        true -> [nil];
        false ->
            Pr = xa_air_ptw_walk_pass(
                Rpo,
                Blocks,
                Preds,
                Cands,
                Retp,
                Exits,
                Est,
                (not (PrevExits =:= nil orelse PrevExits =:= [])),
                true,
                nil,
                nil
            ),
            case (not al_truthy(al_nth(0, Pr))) of
                true -> [nil];
                false ->
                    Nex = al_nth(1, Pr),
                    case ((not (PrevExits =:= nil orelse PrevExits =:= [])) andalso (Nex =:= PrevExits)) of
                        true ->
                            case al_truthy(xa_air_ptw_sites_ok_p(Sites, Nex)) of
                                true -> al_cons(true, al_nth(2, Pr));
                                false -> [nil]
                            end;
                        false -> xa_air_ptw_verify_fp(Rpo, Blocks, Preds, Sites, Cands, Retp, Est, Nex, Nex, al_wrap((Rounds - 1)))
                    end
            end
    end.

% local
xa_air_ptw_verify_rec(Rec, Cands, Retp) ->
    Fn = al_at(Rec, 0),
    Blocks = xa_air_fn_blocks(Fn),
    Rpo = al_car(al_at(Rec, 7)),
    Preds = al_at(Rec, 8),
    Sites = al_at(Rec, 4),
    Est = al_put(#{}, al_at(Rec, 2), al_at(Rec, 3)),
    xa_air_ptw_verify_fp(Rpo, Blocks, Preds, Sites, Cands, Retp, Est, #{}, nil, 16).

%% Synchronous GFP step: every candidate is verified against the same frozen (cands, retp) snapshot.
% local
xa_air_ptw_gfp_step(Ks, Cands, Retp, Ncands, Nretp, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> [Ncands, Nretp, Chg];
        false ->
            Nm = al_car(Ks),
            R = maps:get(Nm, Cands, nil),
            Vr = xa_air_ptw_verify_rec(R, Cands, Retp),
            case (not al_truthy(al_car(Vr))) of
                true ->
                    xa_air_ptw_gfp_step(
                        al_cdr(Ks),
                        Cands,
                        Retp,
                        maps:remove(Nm, Ncands),
                        xa_air_pwf_kill(Nretp, Nm),
                        true
                    );
                false ->
                    OldRk = maps:get(Nm, Retp, nil),
                    NewRk = al_cdr(Vr),
                    RkChg = (not (OldRk =:= NewRk)),
                    Nr2 = case (NewRk =:= nil orelse NewRk =:= []) of
                        true -> xa_air_pwf_kill(Nretp, Nm);
                        false -> al_put(Nretp, Nm, NewRk)
                    end,
                    xa_air_ptw_gfp_step(
                        al_cdr(Ks),
                        Cands,
                        Retp,
                        Ncands,
                        Nr2,
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> RkChg end
                    )
            end
    end.

% local
xa_air_ptw_init_retp(Ks, Cands, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Ks),
            R = maps:get(Nm, Cands, nil),
            Rets = xa_air_fn_rets(al_at(R, 0)),
            xa_air_ptw_init_retp(
                al_cdr(Ks),
                Cands,
                case ((is_list(Rets) andalso Rets =/= []) andalso
                    al_null(al_cdr(Rets)) andalso
                    (al_str(al_car(Rets)) =:= "val")) of
                    true -> al_put(Acc, Nm, al_at(R, 3));
                    false -> Acc
                end
            )
    end.

%% Fail-closed greatest fixpoint: returns `(map)` if round cap is hit without convergence.
% local
xa_air_ptw_gfp(Cands, Retp, Rounds) ->
    case (al_len(Cands) =:= 0) of
        true -> Cands;
        false -> case (Rounds =< 0) of
            true -> #{};
            false -> P0 = xa_air_ptw_prune_callees(maps:keys(Cands), Cands, nil),
            C1 = al_car(P0),
            St = xa_air_ptw_gfp_step(maps:keys(C1), C1, Retp, C1, Retp, al_cdr(P0)),
            case al_truthy(al_nth(2, St)) of
                true -> xa_air_ptw_gfp(al_nth(0, St), al_nth(1, St), al_wrap((Rounds - 1)));
                false -> al_nth(0, St)
            end
        end
    end.

% local
xa_air_ptw_called_set(Ks, Cands, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_air_ptw_called_set(
                al_cdr(Ks),
                Cands,
                xa_air_ptw_add_cs(al_at(maps:get(al_car(Ks), Cands, nil), 5), Acc)
            )
    end.

% local
xa_air_ptw_add_cs(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false -> xa_air_ptw_add_cs(al_cdr(Cs), al_put(Acc, al_car(al_car(Cs)), true))
    end.

% local
xa_air_ptw_select_twins(Ks, Cands, Called, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Ks),
            R = maps:get(Nm, Cands, nil),
            Fn = al_at(R, 0),
            Blks = xa_air_fn_blocks(Fn),
            Worth = case maps:is_key(Nm, Called) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_pairp(al_at(R, 5)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_ptw_has_loop_p(Blks, 0, al_len(Blks))
                    end
            end,
            xa_air_ptw_select_twins(
                al_cdr(Ks),
                Cands,
                Called,
                case al_truthy(Worth) of
                    true -> al_put(Acc, Nm, R);
                    false -> Acc
                end
            )
    end.

% local
xa_air_ptw_retarget_insts(Insts, I, N, Twins, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_pwf_op(Ins),
            Args = xa_air_inst_args(Ins),
            Nins = case ((Op =:= "call") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                maps:is_key(al_str(xa_air_v_op_arg1(al_car(Args))), Twins)) of
                true ->
                    xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        "call",
                        al_cons(['imm-sym', (al_str(xa_air_v_op_arg1(al_car(Args))) ++ "__pwf")], al_cdr(Args)),
                        xa_air_inst_facts(Ins),
                        xa_air_inst_src(Ins),
                        xa_air_inst_attrs(Ins)
                    );
                false -> Ins
            end,
            xa_air_ptw_retarget_insts(Insts, al_wrap((I + 1)), N, Twins, al_cons(Nins, Acc))
    end.

% local
xa_air_ptw_retarget_blks(Blocks, B, Nb, Twins, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ninsts = xa_air_ptw_retarget_insts(Insts, 0, xa_air_v_ninsts(Insts), Twins, nil),
            Term = xa_air_blk_term(Blk),
            Top = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            Nterm = case ((Top =:= "tailcall") andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                (xa_air_v_op_tag(al_car(Targs)) =:= 'imm-sym') andalso
                maps:is_key(al_str(xa_air_v_op_arg1(al_car(Targs))), Twins)) of
                true ->
                    xa_air_mk_term(
                        "tailcall",
                        al_cons(['imm-sym', (al_str(xa_air_v_op_arg1(al_car(Targs))) ++ "__pwf")], al_cdr(Targs)),
                        xa_air_term_src(Term),
                        xa_air_term_attrs(Term)
                    );
                false -> Term
            end,
            xa_air_ptw_retarget_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Twins,
                al_cons(xa_air_mk_blk(B, xa_air_blk_name(Blk), xa_air_blk_params(Blk), Ninsts, Nterm, xa_air_blk_attrs(Blk)), Acc)
            )
    end.

% local
xa_air_ptw_all_decs(Sites, Acc) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> Acc;
        false -> xa_air_ptw_all_decs(al_cdr(Sites), al_cons(al_cons(al_car(Sites), true), Acc))
    end.

% local
xa_air_ptw_twin_attrs(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Attrs),
            xa_air_ptw_twin_attrs(
                al_cdr(Attrs),
                case (A =:= "entry") of
                    true -> Acc;
                    false -> al_cons(A, Acc)
                end
            )
    end.

% local
xa_air_ptw_build_twin(Rec, Twins) ->
    Fn = al_at(Rec, 0),
    Blocks0 = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks0),
    Sites = al_at(Rec, 4),
    Uses = xa_air_pwf_uses(Blocks0, 0, Nb, #{}),
    Bv1 = case (Sites =:= nil orelse Sites =:= []) of
        true -> Blocks0;
        false ->
            Decs = xa_air_ptw_all_decs(Sites, nil),
            Sr = xa_air_pwf_rw_sites(
                Decs,
                Blocks0,
                Uses,
                [0, nil, xa_air_fn_valtbl(Fn), xa_air_fn_blkidx(Fn), #{}],
                #{},
                nil,
                Nb
            ),
            xa_air_pwf_assemble(Blocks0, 0, Nb, al_nth(1, Sr), al_nth(2, Sr), nil)
    end,
    Bv2 = xa_air_ptw_retarget_blks(Bv1, 0, al_len(Bv1), Twins, nil),
    Tfn0 = xa_air_mk_fn(
        (xa_air_fn_name(Fn) ++ "__pwf"),
        xa_air_fn_params(Fn),
        xa_air_fn_rets(Fn),
        xa_air_fn_effects(Fn),
        xa_air_fn_caps(Fn),
        Bv2,
        #{},
        nil,
        #{},
        xa_air_ptw_twin_attrs(xa_air_fn_attrs(Fn), nil)
    ),
    xa_air_opt_l_cfg_dce(xa_air_opt_kb_fn(xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(Tfn0, Bv2)))).

% local
xa_air_ptw_param_vars(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ptw_param_vars(al_cdr(Ps), al_cons([var, xa_air_v_param_name(al_car(Ps))], Acc))
    end.

% local
xa_air_ptw_shift_blks(Blocks, I, Nb, Off, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            B = al_at(Blocks, I),
            xa_air_ptw_shift_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                Off,
                al_cons(xa_air_mk_blk(
                    al_wrap((I + Off)),
                    xa_air_blk_name(B),
                    case (I =:= 0) of
                        true -> nil;
                        false -> xa_air_blk_params(B)
                    end,
                    xa_air_blk_insts(B),
                    xa_air_blk_term(B),
                    xa_air_blk_attrs(B)
                ), Acc)
            )
    end.

% local
xa_air_ptw_wrap_orig(Rec) ->
    Fn = al_at(Rec, 0),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    B0 = al_at(Blocks, 0),
    B0n = xa_air_blk_name(B0),
    Wps = xa_air_blk_params(B0),
    Wvs = xa_air_ptw_param_vars(Wps, nil),
    Vp = al_nth(al_at(Rec, 1), Wvs),
    Sub = xa_air_pwf_subtag(al_at(Rec, 3)),
    Fbref = ['blk-ref', B0n, nil],
    BSb = xa_air_mk_blk(
        0,
        "ptw_sb",
        Wps,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [["ptw_sbv", "i64"]],
                    "l.tc.load",
                    [['imm-type', "i64"], ['imm-sym', "sandbox"]],
                    nil,
                    nil,
                    nil
                ),
                xa_air_mk_inst([["ptw_sbc", "b1"]], "l.ne", [[var, "ptw_sbv"], ['imm-i', 2]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term("br", [[var, "ptw_sbc"], ['blk-ref', "ptw_tg", nil], Fbref], nil, nil),
        nil
    ),
    BTg = xa_air_mk_blk(
        1,
        "ptw_tg",
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([["ptw_vb", "i64"]], "l.val.bits", [Vp], nil, nil, nil),
                xa_air_mk_inst([["ptw_t", "i64"]], "l.and", [[var, "ptw_vb"], ['imm-i', 7]], nil, nil, nil),
                xa_air_mk_inst([["ptw_tc", "b1"]], "l.eq", [[var, "ptw_t"], ['imm-i', 5]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term("br", [[var, "ptw_tc"], ['blk-ref', "ptw_hd", nil], Fbref], nil, nil),
        nil
    ),
    BHd = xa_air_mk_blk(
        2,
        "ptw_hd",
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [["ptw_h", "i64"]],
                    "l.load",
                    [['imm-type', "i64"], Vp, ['imm-i', -5]],
                    nil,
                    nil,
                    nil
                ),
                xa_air_mk_inst([["ptw_st", "i64"]], "l.and", [[var, "ptw_h"], ['imm-i', 248]], nil, nil, nil),
                xa_air_mk_inst([["ptw_hc", "b1"]], "l.eq", [[var, "ptw_st"], ['imm-i', Sub]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term("br", [[var, "ptw_hc"], ['blk-ref', "ptw_ow", nil], Fbref], nil, nil),
        nil
    ),
    BOw = xa_air_mk_blk(
        3,
        "ptw_ow",
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([["ptw_ob", "i64"]], "l.sub", [[var, "ptw_vb"], ['imm-i', 5]], nil, nil, nil),
                xa_air_mk_inst(
                    [["ptw_ow", "i64"]],
                    "call.rt",
                    [['imm-sym', "rt_w1d_vec_writable"], [var, "ptw_ob"]],
                    nil,
                    nil,
                    nil
                ),
                xa_air_mk_inst([["ptw_oc", "b1"]], "l.ne", [[var, "ptw_ow"], ['imm-i', 0]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term("br", [[var, "ptw_oc"], ['blk-ref', "ptw_go", nil], Fbref], nil, nil),
        nil
    ),
    BGo = xa_air_mk_blk(
        4,
        "ptw_go",
        nil,
        xa_air_list_to_vec(nil),
        xa_air_mk_term("tailcall", al_cons(['imm-sym', (xa_air_fn_name(Fn) ++ "__pwf")], Wvs), nil, nil),
        nil
    ),
    Nblks = xa_air_list_to_vec(xa_append_fast([BSb, BTg, BHd, BOw, BGo], xa_air_ptw_shift_blks(Blocks, 0, Nb, 5, nil))),
    xa_air_opt_rebuild_fn(Fn, Nblks).

% local
xa_air_ptw_apply_fns(Fns, Twins, Acc, Extra) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> xa_append_fast(lists:reverse(Acc), lists:reverse(Extra));
        false ->
            Fn = al_car(Fns),
            R = maps:get(xa_air_fn_name(Fn), Twins, nil),
            case (R =:= nil orelse R =:= []) of
                true -> xa_air_ptw_apply_fns(al_cdr(Fns), Twins, al_cons(Fn, Acc), Extra);
                false ->
                    xa_air_ptw_apply_fns(
                        al_cdr(Fns),
                        Twins,
                        al_cons(xa_air_ptw_wrap_orig(R), Acc),
                        al_cons(xa_air_ptw_build_twin(R, Twins), Extra)
                    )
            end
    end.

xa_air_opt_l_fn_post(Fn) ->
    xa_air_wproof_l_check(xa_air_opt_lv_id_tramp_fn(xa_air_opt_pwf_fn(Fn))).

xa_air_opt_l_fns_pre_loop(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_l_fns_pre_loop(al_cdr(Fns), al_cons(xa_air_opt_l_fn_pre(al_car(Fns)), Acc))
    end.

xa_air_ptw_post_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_ptw_post_fns(al_cdr(Fns), al_cons(xa_air_opt_l_fn_post(al_car(Fns)), Acc))
    end.

%% Module-wide Proven-Writable Fast Twin pass on finalized AIR-L functions.
xa_air_ptw_mod_pass(Fns, ModData) ->
    AllNames = xa_air_ptw_all_names(Fns, #{}),
    C0 = xa_air_ptw_collect(Fns, AllNames, #{}),
    case (al_len(C0) =:= 0) of
        true -> Fns;
        false ->
            C1 = xa_air_ptw_prop_kinds(C0, 6),
            Retp0 = xa_air_ptw_init_retp(maps:keys(C1), C1, #{}),
            Conv = xa_air_ptw_gfp(C1, Retp0, 12),
            Called = xa_air_ptw_called_set(maps:keys(Conv), Conv, #{}),
            Twins = xa_air_ptw_select_twins(maps:keys(Conv), Conv, Called, #{}),
            case (al_len(Twins) =:= 0) of
                true -> Fns;
                false -> xa_air_ptw_apply_fns(Fns, Twins, nil, nil)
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

