% [Alien pure view (erlang) | 52 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_as_fn_ident/1, xal_as_var_base/1, xal_as_ident_used_p/2, xal_as_blank_unused/2, xal_as_tuple_type/1, xal_as_tuple_val/1, xal_as_tuple_pat/2, xal_as_mslots_types/2, xal_as_pack_ms/2, xal_as_live_vars/3, xal_as_fresh_var/2, xal_as_fresh_lid/1, xal_as_set_live/3, xal_as_replace_live/2, xal_as_replace_scope/2, xal_as_set_val/3, xal_as_bind_scalar/3, xal_as_fresh_slots/4, xal_as_indent/2, xal_as_wrap_steps/2, xal_as_expr_pure_p/1, xal_as_slice_cur_var/3, xal_as_emit_lit/1, xal_as_emit_expr/4]).

%% Converts a validated Alien-S leaf, struct, or field name into its readable Lean 4 definition identifier.
% -spec xal_as_fn_ident(string()) -> string().
xal_as_fn_ident(Raw) ->
    R = xal_as_lean_def_ident(Raw),
    case al_truthy(al_car(R)) of
        true -> al_cdr(R);
        false -> xal_lean_ident(Raw)
    end.

%% Returns the 2-character lowercase hex escape `_xHH_` for byte `b` in 0..255.
% local
% -spec xal_as_hex_escape(integer()) -> string().
xal_as_hex_escape(B) ->
    Hex = "0123456789abcdef",
    Hi = ((B bsr 4) band 15),
    Lo = (B band 15),
    ("_x" ++ al_sub(Hex, Hi, al_wrap((Hi + 1))) ++ al_sub(Hex, Lo, al_wrap((Lo + 1))) ++ "_").

%% Tail-recursively encodes each byte of `s` with a prefix-free injective code (`_` -> `_u`, `-` -> `_d`, other -> `_xHH_`).
% local
% -spec xal_as_var_encode_loop(string(), integer(), integer(), list(string())) -> string().
xal_as_var_encode_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            case (((C >= 65) andalso (C =< 90)) orelse
                ((C >= 97) andalso (C =< 122)) orelse
                ((C >= 48) andalso (C =< 57))) of
                true -> xal_as_var_encode_loop(S, al_wrap((I + 1)), N, al_cons(al_sub(S, I, al_wrap((I + 1))), Acc));
                false -> case (C =:= 95) of
                    true -> xal_as_var_encode_loop(S, al_wrap((I + 1)), N, al_cons("_u", Acc));
                    false -> case (C =:= 45) of
                        true -> xal_as_var_encode_loop(S, al_wrap((I + 1)), N, al_cons("_d", Acc));
                        false -> xal_as_var_encode_loop(S, al_wrap((I + 1)), N, al_cons(xal_as_hex_escape(C), Acc))
                    end
                end
            end
    end.

%% Injectively encodes an Alien-S parameter or local name under the `v_` prefix, disjoint from `t_*`, keywords, and prelude symbols.
% -spec xal_as_var_base(string()) -> string().
xal_as_var_base(Raw) ->
    ("v_" ++ xal_as_var_encode_loop(Raw, 0, al_len(Raw), nil)).

%% Returns true if ASCII byte `c` can appear inside a Lean 4 identifier token.
% local
% -spec xal_as_ident_byte_p(integer()) -> boolean().
xal_as_ident_byte_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse
        ((C >= 97) andalso (C =< 122)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 95) orelse
        (C =:= 39)).

%% Scans Lean source string `src` outside double-quoted strings for whole-token occurrence of identifier `nm`.
% local
% -spec xal_as_ident_used_loop(string(), integer(), string(), integer(), integer(), boolean()) -> boolean().
xal_as_ident_used_loop(Nm, Nlen, Src, Slen, I, InStr) ->
    case (I >= Slen) of
        true -> nil;
        false ->
            C = al_at(Src, I),
            case al_truthy(InStr) of
                true -> case (C =:= 92) of
                    true -> xal_as_ident_used_loop(Nm, Nlen, Src, Slen, al_wrap((I + 2)), true);
                    false -> case (C =:= 34) of
                        true -> xal_as_ident_used_loop(Nm, Nlen, Src, Slen, al_wrap((I + 1)), nil);
                        false -> xal_as_ident_used_loop(Nm, Nlen, Src, Slen, al_wrap((I + 1)), true)
                    end
                end;
                false -> case (C =:= 34) of
                    true -> xal_as_ident_used_loop(Nm, Nlen, Src, Slen, al_wrap((I + 1)), true);
                    false -> case ((al_wrap((I + Nlen)) =< Slen) andalso
                        al_truthy(string_eq_at(Src, I, Nm)) andalso
                        ((I =:= 0) orelse (not al_truthy(xal_as_ident_byte_p(al_at(Src, al_wrap((I - 1))))))) andalso
                        ((al_wrap((I + Nlen)) =:= Slen) orelse
                            (not al_truthy(xal_as_ident_byte_p(al_at(Src, al_wrap((I + Nlen)))))))) of
                        true -> true;
                        false -> xal_as_ident_used_loop(Nm, Nlen, Src, Slen, al_wrap((I + 1)), nil)
                    end
                end
            end
    end.

%% Returns true when Lean identifier `nm` is referenced outside string literals in `src`.
% -spec xal_as_ident_used_p(string(), string()) -> boolean().
xal_as_ident_used_p(Nm, Src) ->
    case ((al_len(Nm) =:= 0) orelse (Nm =:= "_")) of
        true -> nil;
        false -> xal_as_ident_used_loop(Nm, al_len(Nm), Src, al_len(Src), 0, nil)
    end.

%% Returns `nm` if used in `body`, else `"_"` so `lean -DwarningAsError=true` emits zero unused-variable warnings.
% -spec xal_as_blank_unused(string(), string()) -> string().
xal_as_blank_unused(Nm, Body) ->
    case al_truthy(xal_as_ident_used_p(Nm, Body)) of
        true -> Nm;
        false -> "_"
    end.

%% Formats a right-nested Lean type tuple from a list of type strings (`Unit` when empty).
% -spec xal_as_tuple_type(list(string())) -> string().
xal_as_tuple_type(Tys) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> "Unit";
        false -> case al_null(al_cdr(Tys)) of
            true -> al_car(Tys);
            false -> (al_car(Tys) ++ " × (" ++ xal_as_tuple_type(al_cdr(Tys)) ++ ")")
        end
    end.

%% Formats a right-nested Lean value or pattern tuple from a list of element strings (`()` when empty).
% -spec xal_as_tuple_val(list(string())) -> string().
xal_as_tuple_val(Vs) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> "()";
        false -> case al_null(al_cdr(Vs)) of
            true -> al_car(Vs);
            false -> ("(" ++ al_car(Vs) ++ ", " ++ xal_as_tuple_val(al_cdr(Vs)) ++ ")")
        end
    end.

%% Formats a right-nested Lean pattern tuple blanking any variable unused in `body`.
% -spec xal_as_tuple_pat(list(string()), string()) -> string().
xal_as_tuple_pat(Vs, Body) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> "_";
        false -> case al_null(al_cdr(Vs)) of
            true -> xal_as_blank_unused(al_car(Vs), Body);
            false -> ("(" ++ xal_as_blank_unused(al_car(Vs), Body) ++ ", " ++ xal_as_tuple_pat(al_cdr(Vs), Body) ++ ")")
        end
    end.

%% Maps `mslots` `(slot-key . 'slice|'io)` to their Lean type strings.
% -spec xal_as_mslots_types(list({string(), atom()}), list(string())) -> list(string()).
xal_as_mslots_types(Mslots, Acc) ->
    case (Mslots =:= nil orelse Mslots =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_as_mslots_types(
                al_cdr(Mslots),
                al_cons(case (al_cdr(al_car(Mslots)) =:= io) of
                    true -> "IoEnv σ";
                    false -> "Slice"
                end, Acc)
            )
    end.

%% Packs current live Lean variable names for `mslots` from `live` map into a `MutState` tuple expression.
% -spec xal_as_pack_ms(list({string(), atom()}), #{string() => string()}) -> string().
xal_as_pack_ms(Mslots, Live) ->
    xal_as_tuple_val(xal_as_live_vars(Mslots, Live, nil)).

%% Collects current live Lean variable names for `mslots` in slot order.
% -spec xal_as_live_vars(list({string(), atom()}), #{string() => string()}, list(string())) -> list(string()).
xal_as_live_vars(Mslots, Live, Acc) ->
    case (Mslots =:= nil orelse Mslots =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_as_live_vars(al_cdr(Mslots), Live, al_cons(maps:get(al_car(al_car(Mslots)), Live, nil), Acc))
    end.

%% Allocates a fresh SSA temporary strictly under the disjoint `t_<n>` prefix, returning `(cons fresh-name est')`.
% -spec xal_as_fresh_var(string(), list()) -> {string(), list()}.
xal_as_fresh_var(_Pfx, Est) ->
    Id = al_at(Est, 0),
    Nm = ("t_" ++ al_str(Id)),
    al_cons(Nm, al_vec([
    al_wrap((Id + 1)),
    al_at(Est, 1),
    al_at(Est, 2),
    al_at(Est, 3),
    al_at(Est, 4),
    al_at(Est, 5),
    al_at(Est, 6)
])).

%% Allocates a fresh lexical variable id `lid`, returning `(cons lid est')`.
% -spec xal_as_fresh_lid(list()) -> {integer(), list()}.
xal_as_fresh_lid(Est) ->
    Lid = al_at(Est, 1),
    al_cons(Lid, al_vec([
    al_at(Est, 0),
    al_wrap((Lid + 1)),
    al_at(Est, 2),
    al_at(Est, 3),
    al_at(Est, 4),
    al_at(Est, 5),
    al_at(Est, 6)
])).

%% Updates `est`'s `live` map for one mutable state slot `key -> new-var`.
% -spec xal_as_set_live(list(), string(), string()) -> list().
xal_as_set_live(Est, Key, V) ->
    al_vec([
        al_at(Est, 0),
        al_at(Est, 1),
        al_at(Est, 2),
        al_at(Est, 3),
        al_put(al_at(Est, 4), Key, V),
        al_at(Est, 5),
        al_at(Est, 6)
    ]).

%% Replaces `est`'s `live` map completely.
% -spec xal_as_replace_live(list(), #{string() => string()}) -> list().
xal_as_replace_live(Est, Nlive) ->
    al_vec([
        al_at(Est, 0),
        al_at(Est, 1),
        al_at(Est, 2),
        al_at(Est, 3),
        Nlive,
        al_at(Est, 5),
        al_at(Est, 6)
    ]).

%% Replaces `est`'s `scope` map while keeping all updated `vals`, `live`, counters, and `loop-defs`.
% -spec xal_as_replace_scope(list(), #{string() => integer()}) -> list().
xal_as_replace_scope(Est, Nscope) ->
    al_vec([
        al_at(Est, 0),
        al_at(Est, 1),
        Nscope,
        al_at(Est, 3),
        al_at(Est, 4),
        al_at(Est, 5),
        al_at(Est, 6)
    ]).

%% Updates `est`'s `vals` map for lexical id `lid -> new-var`.
% -spec xal_as_set_val(list(), integer(), string()) -> list().
xal_as_set_val(Est, Lid, V) ->
    al_vec([
        al_at(Est, 0),
        al_at(Est, 1),
        al_at(Est, 2),
        al_put(al_at(Est, 3), Lid, V),
        al_at(Est, 4),
        al_at(Est, 5),
        al_at(Est, 6)
    ]).

%% Binds a new lexical scalar variable `src-nm -> (fresh lid -> lv)` in `est`.
% -spec xal_as_bind_scalar(list(), string(), string()) -> list().
xal_as_bind_scalar(Est, SrcNm, Lv) ->
    R = xal_as_fresh_lid(Est),
    Lid = al_car(R),
    E1 = al_cdr(R),
    al_vec([
        al_at(E1, 0),
        al_at(E1, 1),
        al_put(al_at(E1, 2), SrcNm, Lid),
        al_put(al_at(E1, 3), Lid, Lv),
        al_at(E1, 4),
        al_at(E1, 5),
        al_at(E1, 6)
    ]).

%% Allocates fresh Lean variable names for every slot in `slots`, returning `(vec vars-list new-live est')`.
% -spec xal_as_fresh_slots(list({string(), atom()}), #{string() => string()}, list(), list(string())) -> list().
xal_as_fresh_slots(Slots, Live, Est, Acc) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> al_vec([lists:reverse(Acc), Live, Est]);
        false ->
            Sl = al_car(Slots),
            K = al_car(Sl),
            Pfx = case (al_cdr(Sl) =:= io) of
                true -> "io";
                false -> xal_as_var_base(K)
            end,
            Fv = xal_as_fresh_var(Pfx, Est),
            xal_as_fresh_slots(al_cdr(Slots), al_put(Live, K, al_car(Fv)), al_cdr(Fv), al_cons(al_car(Fv), Acc))
    end.

%% Advances index `i` past a maximal contiguous run of Lean identifier bytes in `src`.
% local
% -spec xal_as_scan_ident_end(string(), integer(), integer()) -> integer().
xal_as_scan_ident_end(Src, Slen, I) ->
    case ((I < Slen) andalso al_truthy(xal_as_ident_byte_p(al_at(Src, I)))) of
        true -> xal_as_scan_ident_end(Src, Slen, al_wrap((I + 1)));
        false -> I
    end.

%% Collects all whole-token Lean identifiers occurring outside double-quoted strings in `src` into `acc`.
% local
% -spec xal_as_collect_idents_loop(string(), integer(), integer(), boolean(), #{string() => boolean()}) -> #{string() => boolean()}.
xal_as_collect_idents_loop(Src, Slen, I, InStr, Acc) ->
    case (I >= Slen) of
        true -> Acc;
        false ->
            C = al_at(Src, I),
            case al_truthy(InStr) of
                true -> case (C =:= 92) of
                    true -> xal_as_collect_idents_loop(Src, Slen, al_wrap((I + 2)), true, Acc);
                    false -> case (C =:= 34) of
                        true -> xal_as_collect_idents_loop(Src, Slen, al_wrap((I + 1)), nil, Acc);
                        false -> xal_as_collect_idents_loop(Src, Slen, al_wrap((I + 1)), true, Acc)
                    end
                end;
                false -> case (C =:= 34) of
                    true -> xal_as_collect_idents_loop(Src, Slen, al_wrap((I + 1)), true, Acc);
                    false -> case al_truthy(xal_as_ident_byte_p(C)) of
                        true -> J = xal_as_scan_ident_end(Src, Slen, al_wrap((I + 1))),
                        Tok = al_sub(Src, I, J),
                        Acc2 = case maps:is_key(Tok, Acc) of
                            true -> Acc;
                            false -> al_put(Acc, Tok, true)
                        end,
                        xal_as_collect_idents_loop(Src, Slen, J, nil, Acc2);
                        false -> xal_as_collect_idents_loop(Src, Slen, al_wrap((I + 1)), nil, Acc)
                    end
                end
            end
    end.

%% Returns `nm` when present in `used`, else `"_"` to suppress unused-variable warnings.
% local
% -spec xal_as_blank_from_set(string(), #{string() => boolean()}) -> string().
xal_as_blank_from_set(Nm, Used) ->
    case ((al_len(Nm) > 0) andalso (not (Nm =:= "_")) andalso maps:is_key(Nm, Used)) of
        true -> Nm;
        false -> "_"
    end.

%% Appends `n` closing parentheses onto `sb`.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec xal_as_push_rparens(strbuf(), integer()) -> strbuf().
xal_as_push_rparens(Sb, N) ->
    case (N =< 0) of
        true -> Sb;
        false -> xal_as_push_rparens(strbuf_push_byte_bang(Sb, 41), al_wrap((N - 1)))
    end.

%% Tail-recursively formats a right-nested Lean tuple pattern into `sb`, blanking names absent from `used`.
% local
% !unique: Sb: !strbuf
% -spec xal_as_tuple_pat_sb(list(string()), #{string() => boolean()}, integer(), strbuf()) -> string().
xal_as_tuple_pat_sb(Vs, Used, Opens, Sb) ->
    case al_null(al_cdr(Vs)) of
        true ->
            Sb1 = strbuf_push_str_bang(Sb, xal_as_blank_from_set(al_car(Vs), Used)),
            Sb2 = xal_as_push_rparens(Sb1, Opens),
            strbuf_to_str(Sb2);
        false ->
            Sb1_1 = strbuf_push_byte_bang(Sb, 40),
            Sb2_1 = strbuf_push_str_bang(Sb1_1, xal_as_blank_from_set(al_car(Vs), Used)),
            Sb3 = strbuf_push_str_bang(Sb2_1, ", "),
            xal_as_tuple_pat_sb(al_cdr(Vs), Used, al_wrap((Opens + 1)), Sb3)
    end.

%% Formats a right-nested Lean pattern tuple blanking any variable absent from `used`.
% local
% -spec xal_as_tuple_pat_set(list(string()), #{string() => boolean()}) -> string().
xal_as_tuple_pat_set(Vs, Used) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> "_";
        false -> case al_null(al_cdr(Vs)) of
            true -> xal_as_blank_from_set(al_car(Vs), Used);
            false -> xal_as_tuple_pat_sb(Vs, Used, 0, strbuf_new(64))
        end
    end.

%% Appends `n` ASCII space bytes onto `sb` in 64-byte chunks.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec xal_as_push_spaces(strbuf(), integer()) -> strbuf().
xal_as_push_spaces(Sb, N) ->
    Sp64 = "                                                                ",
    case (N =< 0) of
        true -> Sb;
        false -> case (N >= 64) of
            true -> xal_as_push_spaces(strbuf_push_str_bang(Sb, Sp64), al_wrap((N - 64)));
            false -> strbuf_push_slice_bang(Sb, Sp64, 0, N)
        end
    end.

%% Tail-recursively appends `s[i..n)` into `sb`, inserting `sp` spaces after every internal newline.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec xal_as_push_indented_loop(strbuf(), string(), integer(), integer(), integer()) -> strbuf().
xal_as_push_indented_loop(Sb, S, I, N, Sp) ->
    Hit = bytes_find_byte(S, I, 10),
    case ((Hit < 0) orelse (al_wrap((Hit + 1)) =:= N)) of
        true -> strbuf_push_slice_bang(Sb, S, I, N);
        false ->
            Sb1 = strbuf_push_slice_bang(Sb, S, I, al_wrap((Hit + 1))),
            Sb2 = xal_as_push_spaces(Sb1, Sp),
            xal_as_push_indented_loop(Sb2, S, al_wrap((Hit + 1)), N, Sp)
    end.

%% Appends `s` into `sb` with `sp` leading spaces on its first line and after every internal newline.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec xal_as_push_indented(strbuf(), string(), integer()) -> strbuf().
xal_as_push_indented(Sb, S, Sp) ->
    case (Sp =< 0) of
        true -> strbuf_push_str_bang(Sb, S);
        false -> xal_as_push_indented_loop(xal_as_push_spaces(Sb, Sp), S, 0, al_len(S), Sp)
    end.

%% Tail-recursively appends `s[i..n)` into `sb`, inserting `pad` after every internal newline.
% local
% !unique: Sb: !strbuf
% -spec xal_as_indent_sb(strbuf(), string(), integer(), integer(), string()) -> string().
xal_as_indent_sb(Sb, S, I, N, Pad) ->
    Hit = bytes_find_byte(S, I, 10),
    case ((Hit < 0) orelse (al_wrap((Hit + 1)) =:= N)) of
        true -> strbuf_to_str(strbuf_push_slice_bang(Sb, S, I, N));
        false ->
            Sb1 = strbuf_push_slice_bang(Sb, S, I, al_wrap((Hit + 1))),
            Sb2 = strbuf_push_str_bang(Sb1, Pad),
            xal_as_indent_sb(Sb2, S, al_wrap((Hit + 1)), N, Pad)
    end.

%% Formats an indented block by prefixing `pad` to every line of `s`.
% -spec xal_as_indent(string(), string()) -> string().
xal_as_indent(S, Pad) ->
    N = al_len(S),
    xal_as_indent_sb(strbuf_push_str_bang(strbuf_new(al_wrap((N + al_len(Pad)))), Pad), S, 0, N, Pad).

%% Builds `(cons header-str adds-indent-p)` for one step against the live `used` identifier set, or `(cons "" nil)` for unknown tags.
% local
% -spec xal_as_step_header(list(), #{string() => boolean()}) -> {string(), boolean()}.
xal_as_step_header(St, Used) ->
    Tag = al_at(St, 0),
    case (Tag =:= 'let-val') of
        true -> [("let " ++ xal_as_blank_from_set(al_at(St, 1), Used) ++ " : " ++ al_at(St, 2) ++ " := " ++ al_at(St, 3) ++ "\n")];
        false -> case (Tag =:= 'let-tuple') of
            true -> [("let " ++ xal_as_tuple_pat_set(al_at(St, 1), Used) ++ " := " ++ al_at(St, 2) ++ "\n")];
            false -> case (Tag =:= 'opt-val') of
                true -> al_cons(("match " ++ al_at(St, 2) ++ " with\n" ++ "| none => SRes.trap " ++ al_at(St, 3) ++ "\n" ++ "| some " ++ xal_as_blank_from_set(al_at(St, 1), Used) ++ " =>\n"), true);
                false -> case (Tag =:= 'opt-pair') of
                    true -> al_cons(("match " ++ al_at(St, 3) ++ " with\n" ++ "| none => SRes.trap " ++ al_at(St, 4) ++ "\n" ++ "| some (" ++ xal_as_blank_from_set(al_at(St, 1), Used) ++ ", " ++ xal_as_blank_from_set(al_at(St, 2), Used) ++ ") =>\n"), true);
                    false -> case (Tag =:= 'sres-sub') of
                        true -> al_cons(("match " ++ al_at(St, 3) ++ " with\n" ++ "| SRes.trap ms_t => SRes.trap ms_t\n" ++ "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" ++ "| SRes.ok " ++ xal_as_blank_from_set(al_at(St, 1), Used) ++ " " ++ xal_as_tuple_pat_set(al_at(St, 2), Used) ++ " =>\n"), true);
                        false -> case (Tag =:= 'sres-call') of
                            true -> al_cons(("match " ++ al_at(St, 1) ++ " with\n" ++ "| SRes.trap " ++ al_at(St, 3) ++ " => SRes.trap " ++ al_at(St, 4) ++ "\n" ++ "| SRes.outOfFuel " ++ al_at(St, 5) ++ " => SRes.outOfFuel " ++ al_at(St, 6) ++ "\n" ++ "| SRes.ok " ++ xal_as_blank_from_set(al_at(St, 2), Used) ++ " " ++ xal_as_tuple_pat_set(al_at(St, 7), Used) ++ " =>\n"), true);
                            false -> [""]
                        end
                    end
                end
            end
        end
    end.

%% Resolves innermost-first `steps` into outermost-first `(header . adds-indent-p)` items while accumulating used identifiers.
% local
% -spec xal_as_resolve_steps(list(list()), #{string() => boolean()}, list({string(), boolean()})) -> list({string(), boolean()}).
xal_as_resolve_steps(Steps, Used, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> Acc;
        false ->
            Item = xal_as_step_header(al_car(Steps), Used),
            Hdr = al_car(Item),
            case (al_len(Hdr) =:= 0) of
                true -> xal_as_resolve_steps(al_cdr(Steps), Used, Acc);
                false ->
                    xal_as_resolve_steps(
                        al_cdr(Steps),
                        xal_as_collect_idents_loop(Hdr, al_len(Hdr), 0, nil, Used),
                        al_cons(Item, Acc)
                    )
            end
    end.

%% Emits outermost-first step headers and final `body` into `sb` directly at each line's exact indentation depth.
% local
% !unique: Sb: !strbuf
% -spec xal_as_emit_steps_sb(list({string(), boolean()}), integer(), string(), strbuf()) -> string().
xal_as_emit_steps_sb(Items, Depth, Body, Sb) ->
    case (Items =:= nil orelse Items =:= []) of
        true ->
            case (al_len(Body) =:= 0) of
                true -> strbuf_to_str(Sb);
                false -> strbuf_to_str(xal_as_push_indented(Sb, Body, al_wrap((Depth * 2))))
            end;
        false ->
            It = al_car(Items),
            Sb1 = xal_as_push_indented(Sb, al_car(It), al_wrap((Depth * 2))),
            Nd = case al_truthy(al_cdr(It)) of
                true -> al_wrap((Depth + 1));
                false -> Depth
            end,
            xal_as_emit_steps_sb(al_cdr(Items), Nd, Body, Sb1)
    end.

%% Wraps accumulated expression steps (stored innermost-first in `steps`) around continuation `body`.
% -spec xal_as_wrap_steps(list(list()), string()) -> string().
xal_as_wrap_steps(Steps, Body) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> Body;
        false ->
            Used = xal_as_collect_idents_loop(Body, al_len(Body), 0, nil, #{}),
            Items = xal_as_resolve_steps(Steps, Used, nil),
            case (Items =:= nil orelse Items =:= []) of
                true -> Body;
                false -> xal_as_emit_steps_sb(Items, 0, Body, strbuf_new(al_wrap((al_len(Body) + 256))))
            end
    end.

%% Returns true when an expression has zero traps, zero MutState reads/writes, and zero calls (pure Lean term).
% -spec xal_as_expr_pure_p(any()) -> boolean().
xal_as_expr_pure_p(X) ->
    case (is_number(X) orelse is_atom(X)) of
        true -> true;
        false -> case (not ((is_list(X) andalso X =/= []) andalso
            al_truthy(xal_proper_list_p(X)) andalso
            is_atom(al_car(X)))) of
            true -> nil;
            false -> Op = al_car(X),
            case ((Op =:= len) orelse (Op =:= sizeof) orelse (Op =:= offsetof)) of
                true -> true;
                false -> case ((Op =:= '+') orelse
                    (Op =:= '-') orelse
                    (Op =:= '*') orelse
                    (Op =:= umulh) orelse
                    (Op =:= mulh) orelse
                    (Op =:= 'bit-and') orelse
                    (Op =:= 'bit-or') orelse
                    (Op =:= 'bit-xor') orelse
                    (Op =:= shl) orelse
                    (Op =:= shr) orelse
                    (Op =:= sar) orelse
                    (Op =:= '=') orelse
                    (Op =:= '!=') orelse
                    (Op =:= '<') orelse
                    (Op =:= '<=') orelse
                    (Op =:= '>') orelse
                    (Op =:= '>=') orelse
                    (Op =:= 'u<') orelse
                    (Op =:= 'u<=') orelse
                    (Op =:= 'u>') orelse
                    (Op =:= 'u>=') orelse
                    (Op =:= ctz) orelse
                    (Op =:= clz) orelse
                    (Op =:= popcnt) orelse
                    (Op =:= 'popcnt-swar') orelse
                    (Op =:= bswap64) orelse
                    (Op =:= neg) orelse
                    (Op =:= 'bit-not') orelse
                    (Op =:= 'and') orelse
                    (Op =:= 'or') orelse
                    (Op =:= 'not') orelse
                    (Op =:= 'if')) of
                    true -> xal_list_all_p(fun xal_as_expr_pure_p/1, al_cdr(X));
                    false -> nil
                end
            end
        end
    end.

%% Resolves the current Lean variable name for slice parameter `snm` (live snapshot if mutable, else ro param).
% -spec xal_as_slice_cur_var(string(), list(), list()) -> string().
xal_as_slice_cur_var(Snm, Ectx, Est) ->
    Live = al_at(Est, 4),
    case maps:is_key(Snm, Live) of
        true -> maps:get(Snm, Live, nil);
        false -> maps:get(Snm, al_at(Ectx, 8), nil)
    end.

%% Emits a signed 64-bit integer literal (fixnum or BigInt in -2^63..2^63-1) as `sWord <n>`.
% -spec xal_as_emit_lit(any()) -> string().
xal_as_emit_lit(N) ->
    case (N < 0) of
        true -> ("(sWord (" ++ al_str(N) ++ "))");
        false -> ("(sWord " ++ al_str(N) ++ ")")
    end.

%% Emits a binary ALU, shift, or comparison expression over already-emitted Lean operand strings `a` and `b`.
% local
% -spec xal_as_fmt_binop(atom(), string(), string()) -> string().
xal_as_fmt_binop(Op, A, B) ->
    case (Op =:= '+') of
        true -> ("(" ++ A ++ " + " ++ B ++ ")");
        false -> case (Op =:= '-') of
            true -> ("(" ++ A ++ " - " ++ B ++ ")");
            false -> case (Op =:= '*') of
                true -> ("(" ++ A ++ " * " ++ B ++ ")");
                false -> case (Op =:= umulh) of
                    true -> ("(sUmulh " ++ A ++ " " ++ B ++ ")");
                    false -> case (Op =:= mulh) of
                        true -> ("(sMulh " ++ A ++ " " ++ B ++ ")");
                        false -> case (Op =:= 'bit-and') of
                            true -> ("(" ++ A ++ " &&& " ++ B ++ ")");
                            false -> case (Op =:= 'bit-or') of
                                true -> ("(" ++ A ++ " ||| " ++ B ++ ")");
                                false -> case (Op =:= 'bit-xor') of
                                    true -> ("(" ++ A ++ " ^^^ " ++ B ++ ")");
                                    false -> case (Op =:= shl) of
                                        true -> ("(sShl " ++ A ++ " " ++ B ++ ")");
                                        false -> case (Op =:= shr) of
                                            true -> ("(sShr " ++ A ++ " " ++ B ++ ")");
                                            false -> case (Op =:= sar) of
                                                true -> ("(sSar " ++ A ++ " " ++ B ++ ")");
                                                false -> case (Op =:= '=') of
                                                    true -> ("(" ++ A ++ " == " ++ B ++ ")");
                                                    false -> case (Op =:= '!=') of
                                                        true -> ("(" ++ A ++ " != " ++ B ++ ")");
                                                        false -> case (Op =:= '<') of
                                                            true -> ("(BitVec.slt " ++ A ++ " " ++ B ++ ")");
                                                            false -> case (Op =:= '<=') of
                                                                true -> ("(BitVec.sle " ++ A ++ " " ++ B ++ ")");
                                                                false -> case (Op =:= '>') of
                                                                    true -> ("(BitVec.slt " ++ B ++ " " ++ A ++ ")");
                                                                    false -> case (Op =:= '>=') of
                                                                        true -> ("(BitVec.sle " ++ B ++ " " ++ A ++ ")");
                                                                        false -> case (Op =:= 'u<') of
                                                                            true -> ("(BitVec.ult " ++ A ++ " " ++ B ++ ")");
                                                                            false -> case (Op =:= 'u<=') of
                                                                                true -> ("(BitVec.ule " ++ A ++ " " ++ B ++ ")");
                                                                                false -> case (Op =:= 'u>') of
                                                                                    true -> ("(BitVec.ult " ++ B ++ " " ++ A ++ ")");
                                                                                    false -> case (Op =:= 'u>=') of
                                                                                        true -> ("(BitVec.ule " ++ B ++ " " ++ A ++ ")");
                                                                                        false -> ("(" ++ A ++ " + " ++ B ++ ")")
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

%% Emits a unary ALU expression over already-emitted Lean operand string `a`.
% local
% -spec xal_as_fmt_unop(atom(), string()) -> string().
xal_as_fmt_unop(Op, A) ->
    case (Op =:= ctz) of
        true -> ("(sCtz " ++ A ++ ")");
        false -> case (Op =:= clz) of
            true -> ("(sClz " ++ A ++ ")");
            false -> case (Op =:= popcnt) of
                true -> ("(sPopcnt " ++ A ++ ")");
                false -> case (Op =:= 'popcnt-swar') of
                    true -> ("(sPopcntSwar " ++ A ++ ")");
                    false -> case (Op =:= bswap64) of
                        true -> ("(sBswap64 " ++ A ++ ")");
                        false -> case (Op =:= neg) of
                            true -> ("(-" ++ A ++ ")");
                            false -> case (Op =:= 'bit-not') of
                                true -> ("(~~~" ++ A ++ ")");
                                false -> A
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emits a pure short-circuit `and` / `or` list directly as Lean `&&` / `||`.
% local
% -spec xal_as_emit_pure_logic(atom(), list(any()), list(), list()) -> string().
xal_as_emit_pure_logic(Op, Xs, Ectx, Est) ->
    Sep = case (Op =:= 'and') of
        true -> " && ";
        false -> " || "
    end,
    Parts = xal_as_emit_pure_list(Xs, Ectx, Est, nil),
    case al_null(al_cdr(Parts)) of
        true -> al_car(Parts);
        false -> ("(" ++ xal_join(Parts, Sep) ++ ")")
    end.

%% Emits a list of guaranteed-pure expressions into Lean strings.
% local
% -spec xal_as_emit_pure_list(list(any()), list(), list(), list(string())) -> list(string()).
xal_as_emit_pure_list(Xs, Ectx, Est, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = xal_as_emit_expr(al_car(Xs), Ectx, Est, nil),
            xal_as_emit_pure_list(al_cdr(Xs), Ectx, Est, al_cons(al_at(R, 0), Acc))
    end.

%% Emits an effectful or trapping `and`/`or` chain as an `SRes Bool MutState` expression preserving LHS mutations.
% local
% -spec xal_as_emit_logic_sres(atom(), list(any()), list(), list()) -> {string(), list()}.
xal_as_emit_logic_sres(Op, Xs, Ectx, Est) ->
    R = xal_as_emit_expr(al_car(Xs), Ectx, Est, nil),
    V = al_at(R, 0),
    E1 = al_at(R, 1),
    St1 = al_at(R, 2),
    Ms1 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1, 4)),
    case al_null(al_cdr(Xs)) of
        true -> al_cons(xal_as_wrap_steps(St1, ("SRes.ok " ++ V ++ " " ++ Ms1)), E1);
        false ->
            RestR = xal_as_emit_logic_sres(Op, al_cdr(Xs), Ectx, E1),
            RestS = al_car(RestR),
            E2 = al_cdr(RestR),
            Branch = case (Op =:= 'and') of
                true -> ("if !(" ++ V ++ ") then\n  SRes.ok false " ++ Ms1 ++ "\nelse\n" ++ xal_as_indent(RestS, "  "));
                false -> ("if " ++ V ++ " then\n  SRes.ok true " ++ Ms1 ++ "\nelse\n" ++ xal_as_indent(RestS, "  "))
            end,
            al_cons(xal_as_wrap_steps(St1, Branch), E2)
    end.

%% Emits an effectful or trapping expression-position `(if c a b)` as `SRes Word MutState`.
% local
% -spec xal_as_emit_if_expr_sres(any(), any(), any(), list(), list()) -> {string(), list()}.
xal_as_emit_if_expr_sres(C, A, B, Ectx, Est) ->
    Rc = xal_as_emit_expr(C, Ectx, Est, nil),
    Cv = al_at(Rc, 0),
    E1 = al_at(Rc, 1),
    Stc = al_at(Rc, 2),
    Ra = xal_as_emit_expr(A, Ectx, E1, nil),
    Ea = al_at(Ra, 1),
    Sa = xal_as_wrap_steps(
        al_at(Ra, 2),
        ("SRes.ok " ++ al_at(Ra, 0) ++ " " ++ xal_as_pack_ms(al_at(Ectx, 5), al_at(Ea, 4)))
    ),
    E1b = al_vec([
        al_at(Ea, 0),
        al_at(Ea, 1),
        al_at(E1, 2),
        al_at(E1, 3),
        al_at(E1, 4),
        al_at(Ea, 5),
        al_at(Ea, 6)
    ]),
    Rb = xal_as_emit_expr(B, Ectx, E1b, nil),
    Eb = al_at(Rb, 1),
    Sb = xal_as_wrap_steps(
        al_at(Rb, 2),
        ("SRes.ok " ++ al_at(Rb, 0) ++ " " ++ xal_as_pack_ms(al_at(Ectx, 5), al_at(Eb, 4)))
    ),
    Body = ("if " ++ Cv ++ " then\n" ++ xal_as_indent(Sa, "  ") ++ "\nelse\n" ++ xal_as_indent(Sb, "  ")),
    al_cons(xal_as_wrap_steps(Stc, Body), Eb).

%% Emits a `call-leaf` argument list left-to-right, evaluating scalar args and resolving live slice snapshots.
% local
% -spec xal_as_emit_call_args(list(any()), list(list()), list(), list(), list(list()), list(string()), #{string() => string()}) -> list().
xal_as_emit_call_args(Args, Cparams, Ectx, Est, Steps, AStrs, SlMap) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_vec([lists:reverse(AStrs), SlMap, Est, Steps]);
        false ->
            A = al_car(Args),
            Cp = al_car(Cparams),
            Pnm = al_at(Cp, 0),
            Pk = al_at(Cp, 1),
            case (Pk =:= i64) of
                true ->
                    R = xal_as_emit_expr(A, Ectx, Est, Steps),
                    xal_as_emit_call_args(
                        al_cdr(Args),
                        al_cdr(Cparams),
                        Ectx,
                        al_at(R, 1),
                        al_at(R, 2),
                        al_cons(al_at(R, 0), AStrs),
                        SlMap
                    );
                false ->
                    Snm = al_str(A),
                    Svar = xal_as_slice_cur_var(Snm, Ectx, Est),
                    xal_as_emit_call_args(
                        al_cdr(Args),
                        al_cdr(Cparams),
                        Ectx,
                        Est,
                        Steps,
                        al_cons(Svar, AStrs),
                        al_put(SlMap, Pnm, Snm)
                    )
            end
    end.

%% Maps callee MutState slots to caller slot keys `(caller-key . 'slice|'io)` for exact 3-way writeback.
% local
% -spec xal_as_map_callee_slots(list({string(), atom()}), #{string() => string()}, list({string(), atom()})) -> list({string(), atom()}).
xal_as_map_callee_slots(Cms, SlMap, Acc) ->
    case (Cms =:= nil orelse Cms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sl = al_car(Cms),
            K = al_car(Sl),
            Kind = al_cdr(Sl),
            Ck = case (Kind =:= io) of
                true -> "io";
                false -> maps:get(K, SlMap, nil)
            end,
            xal_as_map_callee_slots(al_cdr(Cms), SlMap, al_cons(al_cons(Ck, Kind), Acc))
    end.

%% Emits `(call-leaf callee arg...)` with exact `mut->ro` snapshot passing and 3-way `ok`/`trap`/`outOfFuel` writeback.
% local
% -spec xal_as_emit_call_leaf(list(any()), list(), list(), list(list())) -> list().
xal_as_emit_call_leaf(X, Ectx, Est, Steps) ->
    Cnm = al_str(al_nth(1, X)),
    Cal = maps:get(Cnm, al_at(Ectx, 2), nil),
    Cparams = al_at(Cal, 1),
    Cio = al_at(Cal, 4),
    Cms = al_at(Cal, 6),
    Ar = xal_as_emit_call_args(al_cdr(al_cdr(X)), Cparams, Ectx, Est, Steps, nil, #{}),
    AStrs = al_at(Ar, 0),
    SlMap = al_at(Ar, 1),
    E1 = al_at(Ar, 2),
    St1 = al_at(Ar, 3),
    LiveBefore = al_at(E1, 4),
    FullArgs = case al_truthy(Cio) of
        true -> xal_append_fast(AStrs, ["oracle", maps:get("io", LiveBefore, nil)]);
        false -> AStrs
    end,
    CalRef = (al_at(Ectx, 9) ++ "." ++ xal_as_fn_ident(Cnm)),
    CallExpr = case (FullArgs =:= nil orelse FullArgs =:= []) of
        true -> CalRef;
        false -> (CalRef ++ " " ++ xal_join(FullArgs, " "))
    end,
    Mapped = xal_as_map_callee_slots(Cms, SlMap, nil),
    Rv = xal_as_fresh_var("rv", E1),
    Tr = xal_as_fresh_slots(Mapped, LiveBefore, al_cdr(Rv), nil),
    Of = xal_as_fresh_slots(Mapped, LiveBefore, al_at(Tr, 2), nil),
    Ok = xal_as_fresh_slots(Mapped, LiveBefore, al_at(Of, 2), nil),
    Tpat = case al_null(al_at(Tr, 0)) of
        true -> "_";
        false -> xal_as_tuple_val(al_at(Tr, 0))
    end,
    Tms = xal_as_pack_ms(al_at(Ectx, 5), al_at(Tr, 1)),
    Opat = case al_null(al_at(Of, 0)) of
        true -> "_";
        false -> xal_as_tuple_val(al_at(Of, 0))
    end,
    Oms = xal_as_pack_ms(al_at(Ectx, 5), al_at(Of, 1)),
    E2 = xal_as_replace_live(al_at(Ok, 2), al_at(Ok, 1)),
    Step = al_vec(['sres-call', CallExpr, al_car(Rv), Tpat, Tms, Opat, Oms, al_at(Ok, 0)]),
    al_vec([al_car(Rv), E2, al_cons(Step, St1)]).

%% Emits a single-value ISA expression (`a64-mrs`, `x64-in8/16/32`, `x64-rdmsr`, `x64-rdtsc`) stepping `IoEnv`.
% local
% -spec xal_as_emit_isa_expr(list(any()), atom(), list(), list(), list(list())) -> list().
xal_as_emit_isa_expr(X, Op, Ectx, Est, Steps) ->
    ROp = case (Op =:= 'a64-mrs') of
        true -> Si = xal_as_sysreg_info(al_str(al_nth(1, X))),
        Sr = case (Si =:= nil orelse Si =:= []) of
            true -> "";
            false -> al_car(Si)
        end,
        al_vec([("(IoOp.a64Mrs \"" ++ Sr ++ "\")"), Est, Steps]);
        false -> case (Op =:= 'x64-rdtsc') of
            true -> al_vec(["IoOp.x64Rdtsc", Est, Steps]);
            false -> Ra = xal_as_emit_expr(al_nth(1, X), Ectx, Est, Steps),
            Av = al_at(Ra, 0),
            Ops = case (Op =:= 'x64-in8') of
                true -> ("(IoOp.x64In 1 " ++ Av ++ ")");
                false -> case (Op =:= 'x64-in16') of
                    true -> ("(IoOp.x64In 2 " ++ Av ++ ")");
                    false -> case (Op =:= 'x64-in32') of
                        true -> ("(IoOp.x64In 4 " ++ Av ++ ")");
                        false -> ("(IoOp.x64Rdmsr " ++ Av ++ ")")
                    end
                end
            end,
            al_vec([Ops, al_at(Ra, 1), al_at(Ra, 2)])
        end
    end,
    E1 = al_at(ROp, 1),
    St1 = al_at(ROp, 2),
    IoCur = maps:get("io", al_at(E1, 4), nil),
    Rv = xal_as_fresh_var("isa", E1),
    Nio = xal_as_fresh_var("io", al_cdr(Rv)),
    E2 = xal_as_set_live(al_cdr(Nio), "io", al_car(Nio)),
    Rhs = ("sIsaWord oracle " ++ al_at(ROp, 0) ++ " " ++ IoCur),
    Step = al_vec(['let-tuple', [al_car(Rv), al_car(Nio)], Rhs]),
    al_vec([al_car(Rv), E2, al_cons(Step, St1)]).

%% Emits RAM/struct/MMIO/atomic load or RMW expressions, threading MutState left-to-right.
% local
% -spec xal_as_emit_mem_expr(list(any()), atom(), list(), list(), list(list())) -> list().
xal_as_emit_mem_expr(X, Op, Ectx, Est, Steps) ->
    case (Op =:= len) of
        true -> al_vec([(xal_as_slice_cur_var(al_str(al_nth(1, X)), Ectx, Est) ++ ".len"), Est, Steps]);
        false -> case ((Op =:= at) orelse
            (Op =:= 'at-unchecked') orelse
            (Op =:= 'load-u16') orelse
            (Op =:= 'load-u32') orelse
            (Op =:= 'load-u64')) of
            true -> W = case ((Op =:= at) orelse (Op =:= 'at-unchecked')) of
                true -> 1;
                false -> case (Op =:= 'load-u16') of
                    true -> 2;
                    false -> case (Op =:= 'load-u32') of
                        true -> 4;
                        false -> 8
                    end
                end
            end,
            Snm = al_str(al_nth(1, X)),
            Ri = xal_as_emit_expr(al_nth(2, X), Ectx, Est, Steps),
            E1 = al_at(Ri, 1),
            Svar = xal_as_slice_cur_var(Snm, Ectx, E1),
            Rv = xal_as_fresh_var("ld", E1),
            Ms = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1, 4)),
            Step = al_vec([
                'opt-val',
                al_car(Rv),
                ("Slice.load " ++ al_str(W) ++ " " ++ Svar ++ " " ++ al_at(Ri, 0)),
                Ms
            ]),
            al_vec([al_car(Rv), al_cdr(Rv), al_cons(Step, al_at(Ri, 2))]);
            false -> case (Op =:= 'field-get') of
                true -> Srec = maps:get(al_str(al_nth(1, X)), al_at(Ectx, 1), nil),
                Frec = maps:get(al_str(al_nth(2, X)), al_at(Srec, 5), nil),
                Snm_1 = al_str(al_nth(3, X)),
                Ri_1 = xal_as_emit_expr(al_nth(4, X), Ectx, Est, Steps),
                E1_1 = al_at(Ri_1, 1),
                Svar_1 = xal_as_slice_cur_var(Snm_1, Ectx, E1_1),
                Rv_1 = xal_as_fresh_var("fld", E1_1),
                Ms_1 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_1, 4)),
                Expr = ("Slice.fieldLoad " ++ al_str(al_at(Frec, 1)) ++ " " ++ al_str(al_at(Frec, 2)) ++ " " ++ Svar_1 ++ " " ++ al_at(Ri_1, 0)),
                Step_1 = al_vec(['opt-val', al_car(Rv_1), Expr, Ms_1]),
                al_vec([al_car(Rv_1), al_cdr(Rv_1), al_cons(Step_1, al_at(Ri_1, 2))]);
                false -> case ((Op =:= 'mmio-load-u8') orelse
                    (Op =:= 'mmio-load-u16') orelse
                    (Op =:= 'mmio-load-u32') orelse
                    (Op =:= 'mmio-load-u64')) of
                    true -> W_1 = case (Op =:= 'mmio-load-u8') of
                        true -> 1;
                        false -> case (Op =:= 'mmio-load-u16') of
                            true -> 2;
                            false -> case (Op =:= 'mmio-load-u32') of
                                true -> 4;
                                false -> 8
                            end
                        end
                    end,
                    Snm_2 = al_str(al_nth(1, X)),
                    Ri_2 = xal_as_emit_expr(al_nth(2, X), Ectx, Est, Steps),
                    E1_2 = al_at(Ri_2, 1),
                    Svar_2 = xal_as_slice_cur_var(Snm_2, Ectx, E1_2),
                    Ms_2 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_2, 4)),
                    Rv_2 = xal_as_fresh_var("mv", E1_2),
                    case (al_at(Ectx, 3) =:= "trace") of
                        true ->
                            Nio = xal_as_fresh_var("io", al_cdr(Rv_2)),
                            IoCur = maps:get("io", al_at(E1_2, 4), nil),
                            Expr_1 = ("Slice.mmioLoad " ++ al_str(W_1) ++ " oracle " ++ Svar_2 ++ " " ++ al_at(Ri_2, 0) ++ " " ++ IoCur),
                            E2 = xal_as_set_live(al_cdr(Nio), "io", al_car(Nio)),
                            Step_2 = al_vec(['opt-pair', al_car(Rv_2), al_car(Nio), Expr_1, Ms_2]),
                            al_vec([al_car(Rv_2), E2, al_cons(Step_2, al_at(Ri_2, 2))]);
                        false ->
                            Step_3 = al_vec([
                                'opt-val',
                                al_car(Rv_2),
                                ("Slice.mmioLoadRam " ++ al_str(W_1) ++ " " ++ Svar_2 ++ " " ++ al_at(Ri_2, 0)),
                                Ms_2
                            ]),
                            al_vec([al_car(Rv_2), al_cdr(Rv_2), al_cons(Step_3, al_at(Ri_2, 2))])
                    end;
                    false -> case (Op =:= 'atomic-load-acq-u64') of
                        true -> Snm_3 = al_str(al_nth(1, X)),
                        Ri_3 = xal_as_emit_expr(al_nth(2, X), Ectx, Est, Steps),
                        E1_3 = al_at(Ri_3, 1),
                        Svar_3 = xal_as_slice_cur_var(Snm_3, Ectx, E1_3),
                        Rv_3 = xal_as_fresh_var("al", E1_3),
                        Ms_3 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_3, 4)),
                        Step_4 = al_vec(['opt-val', al_car(Rv_3), ("Slice.atomicLoadAcq " ++ Svar_3 ++ " " ++ al_at(Ri_3, 0)), Ms_3]),
                        al_vec([al_car(Rv_3), al_cdr(Rv_3), al_cons(Step_4, al_at(Ri_3, 2))]);
                        false -> case (Op =:= 'atomic-xadd-u64!') of
                            true -> Snm_4 = al_str(al_nth(1, X)),
                            Ri_4 = xal_as_emit_expr(al_nth(2, X), Ectx, Est, Steps),
                            Rd = xal_as_emit_expr(al_nth(3, X), Ectx, al_at(Ri_4, 1), al_at(Ri_4, 2)),
                            E1_4 = al_at(Rd, 1),
                            Svar_4 = xal_as_slice_cur_var(Snm_4, Ectx, E1_4),
                            Ms_4 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_4, 4)),
                            Rv_4 = xal_as_fresh_var("ax", E1_4),
                            Ns = xal_as_fresh_var(xal_as_var_base(Snm_4), al_cdr(Rv_4)),
                            E2_1 = xal_as_set_live(al_cdr(Ns), Snm_4, al_car(Ns)),
                            Step_5 = al_vec([
                                'opt-pair',
                                al_car(Rv_4),
                                al_car(Ns),
                                ("Slice.atomicXadd " ++ Svar_4 ++ " " ++ al_at(Ri_4, 0) ++ " " ++ al_at(Rd, 0)),
                                Ms_4
                            ]),
                            al_vec([al_car(Rv_4), E2_1, al_cons(Step_5, al_at(Rd, 2))]);
                            false -> Snm_5 = al_str(al_nth(1, X)),
                            Ri_5 = xal_as_emit_expr(al_nth(2, X), Ectx, Est, Steps),
                            Re = xal_as_emit_expr(al_nth(3, X), Ectx, al_at(Ri_5, 1), al_at(Ri_5, 2)),
                            Rd_1 = xal_as_emit_expr(al_nth(4, X), Ectx, al_at(Re, 1), al_at(Re, 2)),
                            E1_5 = al_at(Rd_1, 1),
                            Svar_5 = xal_as_slice_cur_var(Snm_5, Ectx, E1_5),
                            Ms_5 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_5, 4)),
                            Rv_5 = xal_as_fresh_var("ac", E1_5),
                            Ns_1 = xal_as_fresh_var(xal_as_var_base(Snm_5), al_cdr(Rv_5)),
                            E2_2 = xal_as_set_live(al_cdr(Ns_1), Snm_5, al_car(Ns_1)),
                            Expr_2 = ("Slice.atomicCas " ++ Svar_5 ++ " " ++ al_at(Ri_5, 0) ++ " " ++ al_at(Re, 0) ++ " " ++ al_at(Rd_1, 0)),
                            Step_6 = al_vec(['opt-pair', al_car(Rv_5), al_car(Ns_1), Expr_2, Ms_5]),
                            al_vec([al_car(Rv_5), E2_2, al_cons(Step_6, al_at(Rd_1, 2))])
                        end
                    end
                end
            end
        end
    end.

%% Emits any Typed Alien-S expression left-to-right, returning `(vec val-str est' steps-rev)`.
% -spec xal_as_emit_expr(any(), list(), list(), list(list())) -> list().
xal_as_emit_expr(X, Ectx, Est, Steps) ->
    case is_number(X) of
        true -> al_vec([xal_as_emit_lit(X), Est, Steps]);
        false -> case is_atom(X) of
            true -> Lid = maps:get(al_str(X), al_at(Est, 2), nil),
            al_vec([maps:get(Lid, al_at(Est, 3), nil), Est, Steps]);
            false -> Op = al_car(X),
            case ((Op =:= 'and') orelse (Op =:= 'or')) of
                true -> case al_truthy(xal_as_expr_pure_p(X)) of
                    true -> al_vec([xal_as_emit_pure_logic(Op, al_cdr(X), Ectx, Est), Est, Steps]);
                    false ->
                        Sr = xal_as_emit_logic_sres(Op, al_cdr(X), Ectx, Est),
                        Rv = xal_as_fresh_var("b", al_cdr(Sr)),
                        Fs = xal_as_fresh_slots(al_at(Ectx, 5), al_at(al_cdr(Rv), 4), al_cdr(Rv), nil),
                        E2 = xal_as_replace_live(al_at(Fs, 2), al_at(Fs, 1)),
                        Step = al_vec(['sres-sub', al_car(Rv), al_at(Fs, 0), ("(" ++ al_car(Sr) ++ ")")]),
                        al_vec([al_car(Rv), E2, al_cons(Step, Steps)])
                end;
                false -> case (Op =:= 'not') of
                    true -> R = xal_as_emit_expr(al_nth(1, X), Ectx, Est, Steps),
                    al_vec([("(!(" ++ al_at(R, 0) ++ "))"), al_at(R, 1), al_at(R, 2)]);
                    false -> case (Op =:= 'if') of
                        true -> case al_truthy(xal_as_expr_pure_p(X)) of
                            true ->
                                Rc = xal_as_emit_expr(al_nth(1, X), Ectx, Est, nil),
                                Ra = xal_as_emit_expr(al_nth(2, X), Ectx, Est, nil),
                                Rb = xal_as_emit_expr(al_nth(3, X), Ectx, Est, nil),
                                al_vec([
                                    ("(if " ++ al_at(Rc, 0) ++ " then " ++ al_at(Ra, 0) ++ " else " ++ al_at(Rb, 0) ++ ")"),
                                    Est,
                                    Steps
                                ]);
                            false ->
                                Sr_1 = xal_as_emit_if_expr_sres(al_nth(1, X), al_nth(2, X), al_nth(3, X), Ectx, Est),
                                Rv_1 = xal_as_fresh_var("iv", al_cdr(Sr_1)),
                                Fs_1 = xal_as_fresh_slots(al_at(Ectx, 5), al_at(al_cdr(Rv_1), 4), al_cdr(Rv_1), nil),
                                E2_1 = xal_as_replace_live(al_at(Fs_1, 2), al_at(Fs_1, 1)),
                                Step_1 = al_vec(['sres-sub', al_car(Rv_1), al_at(Fs_1, 0), ("(" ++ al_car(Sr_1) ++ ")")]),
                                al_vec([al_car(Rv_1), E2_1, al_cons(Step_1, Steps)])
                        end;
                        false -> case ((Op =:= '+') orelse
                            (Op =:= '-') orelse
                            (Op =:= '*') orelse
                            (Op =:= umulh) orelse
                            (Op =:= mulh) orelse
                            (Op =:= 'bit-and') orelse
                            (Op =:= 'bit-or') orelse
                            (Op =:= 'bit-xor') orelse
                            (Op =:= shl) orelse
                            (Op =:= shr) orelse
                            (Op =:= sar) orelse
                            (Op =:= '=') orelse
                            (Op =:= '!=') orelse
                            (Op =:= '<') orelse
                            (Op =:= '<=') orelse
                            (Op =:= '>') orelse
                            (Op =:= '>=') orelse
                            (Op =:= 'u<') orelse
                            (Op =:= 'u<=') orelse
                            (Op =:= 'u>') orelse
                            (Op =:= 'u>=')) of
                            true -> R1 = xal_as_emit_expr(al_nth(1, X), Ectx, Est, Steps),
                            R2 = xal_as_emit_expr(al_nth(2, X), Ectx, al_at(R1, 1), al_at(R1, 2)),
                            al_vec([xal_as_fmt_binop(Op, al_at(R1, 0), al_at(R2, 0)), al_at(R2, 1), al_at(R2, 2)]);
                            false -> case ((Op =:= ctz) orelse
                                (Op =:= clz) orelse
                                (Op =:= popcnt) orelse
                                (Op =:= 'popcnt-swar') orelse
                                (Op =:= bswap64) orelse
                                (Op =:= neg) orelse
                                (Op =:= 'bit-not')) of
                                true -> R1_1 = xal_as_emit_expr(al_nth(1, X), Ectx, Est, Steps),
                                al_vec([xal_as_fmt_unop(Op, al_at(R1_1, 0)), al_at(R1_1, 1), al_at(R1_1, 2)]);
                                false -> case (Op =:= sizeof) of
                                    true -> al_vec([xal_as_emit_lit(al_at(maps:get(al_str(al_nth(1, X)), al_at(Ectx, 1), nil), 1)), Est, Steps]);
                                    false -> case (Op =:= offsetof) of
                                        true -> Srec = maps:get(al_str(al_nth(1, X)), al_at(Ectx, 1), nil),
                                        Frec = maps:get(al_str(al_nth(2, X)), al_at(Srec, 5), nil),
                                        al_vec([xal_as_emit_lit(al_at(Frec, 1)), Est, Steps]);
                                        false -> case (Op =:= 'call-leaf') of
                                            true -> xal_as_emit_call_leaf(X, Ectx, Est, Steps);
                                            false -> case (not al_null(xal_as_isa_info(Op))) of
                                                true -> xal_as_emit_isa_expr(X, Op, Ectx, Est, Steps);
                                                false -> xal_as_emit_mem_expr(X, Op, Ectx, Est, Steps)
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

