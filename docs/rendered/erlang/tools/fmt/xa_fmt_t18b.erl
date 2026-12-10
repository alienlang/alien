% [Alien pure view (erlang) | 13 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xaf_t18b_impl_prefix_p/1, xaf_t18b_flat_effect_header/3, xaf_t18b_emit_trait_hdr_item/3, xaf_t18b_trait_hdr_change_p/2, xaf_t18b_xform_pack/4, xaf_run_wave_t18b_self_tests/0]).

%% Recognize effect tokens without folding a unique type annotation into an effect argument.
% local
% -spec xaf_t18b_effect_token_p(list()) -> boolean().
xaf_t18b_effect_token_p(Nd) ->
    Name = xaf_sym_low(Nd),
    case (not (Name =:= nil orelse Name =:= [])) of
        true ->
            case (al_len(Name) > 1) of
                true ->
                    case (al_at(Name, 0) =:= 33) of
                        true ->
                            begin
                                Base = al_sub(Name, 1, al_len(Name)),
                                ((not al_truthy(member(
                                        Base,
                                        ["vec", "map", "record", "strbuf", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "unique"]
                                    ))) andalso
                                    (bytes_find_byte(Name, 0, 47) < 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Detect a direct effect argument or parameter, including a grouped effect list.
% local
% -spec xaf_t18b_effect_arg_p(list()) -> boolean().
xaf_t18b_effect_arg_p(Nd) ->
    case xaf_t18b_effect_token_p(Nd) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(Nd, 0) =:= list) of
                true ->
                    case al_pairp(al_at(Nd, 1)) of
                        true ->
                            xaf_all_p(al_at(Nd, 1), fun(It) -> xaf_t18b_effect_token_p(xaf_item_node(It)) end);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Recognize the effect-parameter spelling, distinct from a concrete impl's !cap argument.
% local
% -spec xaf_t18b_effect_param_p(list()) -> boolean().
xaf_t18b_effect_param_p(Nd) ->
    case al_truthy(xaf_t18b_effect_token_p(Nd)) of
        true ->
            (not al_truthy(xaf_cap_sym_p(xaf_sym_low(Nd))));
        false -> nil
    end.

%% Identify the new impl prefix independently of the effect arguments in its target.
% -spec xaf_t18b_impl_prefix_p(list()) -> boolean().
xaf_t18b_impl_prefix_p(Nd) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            case al_pairp(al_at(Nd, 1)) of
                true ->
                    begin
                        {values, Pre, WhereIt, Constraints} = xaf_t15_split_where(al_at(Nd, 1), nil),
                        case (is_list(Pre) andalso Pre =/= []) of
                            true ->
                                case al_truthy(xaf_all_p(Pre, 'xaf-impl-cons-elem-p')) of
                                    true ->
                                        case ((not (WhereIt =:= nil orelse WhereIt =:= [])) andalso
                                            (is_list(Constraints) andalso Constraints =/= [])) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                xaf_any_p(Pre, fun(It) -> xaf_t18b_effect_param_p(xaf_item_node(It)) end)
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Render one header item inline only when doing so preserves every comment and quoted atom.
% local
% -spec xaf_t18b_header_item(string(), list(), integer()) -> any().
xaf_t18b_header_item(Src, It, Col) ->
    case ((not al_null(xaf_item_triv(It))) orelse (al_len(xaf_item_eol(It)) > 0)) of
        true -> nil;
        false -> xaf_t18b_header_node(Src, xaf_item_node(It), Col)
    end.

%% Reflow whitespace in a comment-free header, with no line-break budget for effect argument lists.
% local
% -spec xaf_t18b_header_list(string(), list(list()), integer(), list(string())) -> any().
xaf_t18b_header_list(Src, Items, Col, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> string_join(lists:reverse(Acc), " ");
        false ->
            Part = xaf_t18b_header_item(Src, al_car(Items), Col),
            case (Part =:= nil orelse Part =:= []) of
                true -> nil;
                false ->
                    xaf_t18b_header_list(
                        Src,
                        al_cdr(Items),
                        al_wrap((Col + al_wrap((al_len(Part) + 1)))),
                        al_cons(Part, Acc)
                    )
            end
    end.

%% Preserve ordinary atom spelling; fall back to the existing emitter for comment-bearing or complex headers.
% local
% -spec xaf_t18b_header_node(string(), list(), integer()) -> any().
xaf_t18b_header_node(Src, Nd, Col) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            case (not al_null(al_at(Nd, 2))) of
                true -> nil;
                false ->
                    Inside = xaf_t18b_header_list(Src, al_at(Nd, 1), al_wrap((Col + 1)), nil),
                    case (Inside =:= nil orelse Inside =:= []) of
                        true -> nil;
                        false -> ("(" ++ Inside ++ ")")
                    end
            end;
        false ->
            Out = xaf_emit_node(Src, Nd, Col),
            case al_truthy(xaf_has_nl(Out)) of
                true -> nil;
                false -> Out
            end
    end.

%% Find a direct effect argument or one within a supertrait / :where application.
% local
% -spec xaf_t18b_header_effect_p(list()) -> boolean().
xaf_t18b_header_effect_p(Nd) ->
    case xaf_t18b_effect_arg_p(Nd) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(Nd, 0) =:= list) of
                true ->
                    xaf_any_p(al_at(Nd, 1), fun(It) -> xaf_t18b_header_effect_p(xaf_item_node(It)) end);
                false -> nil
            end
    end.

%% Flatten an effectful generic header only when width and trivia permit its normal inline layout.
% -spec xaf_t18b_flat_effect_header(string(), list(), integer()) -> any().
xaf_t18b_flat_effect_header(Src, Nd, Col) ->
    case al_truthy(xaf_t18b_header_effect_p(Nd)) of
        true -> xaf_t18b_header_node(Src, Nd, Col);
        false -> nil
    end.

%% Hand the ordinary emitter the same item whenever comments, not width, need to break the line.
% -spec xaf_t18b_emit_trait_hdr_item(string(), list(), integer()) -> string().
xaf_t18b_emit_trait_hdr_item(Src, It, Col) ->
    Nd = xaf_item_node(It),
    Flat = case al_truthy(xaf_t18b_header_effect_p(Nd)) of
        true -> xaf_t18b_header_item(Src, It, Col);
        false -> nil
    end,
    case (Flat =:= nil orelse Flat =:= []) of
        true -> xaf_emit_item_body(Src, It, Col);
        false -> Flat
    end.

%% Force a declaration rebuild only where a comment-free effect header is not already canonical.
% -spec xaf_t18b_trait_hdr_change_p(list(list()), any()) -> boolean().
xaf_t18b_trait_hdr_change_p(Hdr, Bound) ->
    Src = al_map_get_or(Bound, "__xaf_src__", ""),
    case (al_len(Src) > 0) of
        true ->
            xaf_any_p(
                Hdr,
                fun(It) -> Nd = xaf_item_node(It),
                    Start = xaf_node_start(Nd),
                    Stop = xaf_node_end(Nd),
                    Flat = case ((Start >= 0) andalso al_truthy(xaf_t18b_header_effect_p(Nd))) of
                        true -> xaf_t18b_header_item(Src, It, xaf_node_col(Nd));
                        false -> nil
                    end,
                    ((not (Flat =:= nil orelse Flat =:= [])) andalso (not (Flat =:= al_sub(Src, Start, Stop)))) end
            );
        false -> nil
    end.

%% Rebuild only the receiver expression of a pack, leaving the effect-bearing trait spec as type syntax.
xaf_t18b_xform_pack(Nd, Items, Bound, Flags) ->
    case (not (xaf_list_len(Items) =:= 3)) of
        true -> {values, nil, Nd};
        false ->
            Receiver = al_nth(2, Items),
            {values, Changed, Value} = xaf_xform_node(xaf_item_node(Receiver), Bound, Flags),
            xaf_ret_list_if(
                Changed,
                [al_car(Items), al_car(al_cdr(Items)), xaf_item_with_node(Receiver, Value)],
                al_at(Nd, 2),
                Nd
            )
    end.

%% Exercise reflow and idempotence for explicit, grouped and constraint-determined effects.
% !caps: (!io !fs !exec)
xaf_run_wave_t18b_self_tests() ->
    Flags = al_vec([true, true, true, true, nil, nil]),
    xaf_all_pass(
        xaf_st_case(
            "t18b-effect-impl-header-reflow",
            ("(impl (s !e :where (Store s !e)) (Store (Cached s)\n" ++ "  !e)\n" ++ "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
            ("(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n" ++ "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
            Flags
        ),
        xaf_st_unchanged(
            "t18b-headers-and-pack",
            ("(trait (Store s !e)\n" ++ "  (store-get ((x s)) -> str !e))\n" ++ "(impl (Store Db (!io !fs))\n" ++ "  (def store-get ((x Db)) -> str (!io !fs) (Db-label x)))\n" ++ "(def (get-store s !e :where (Store s !e)) ((x s)) -> str !e\n" ++ "  (store-get x))\n" ++ "(def wrap ((x Db)) -> (dyn (Store (!io !fs)))\n" ++ "  (pack-dyn (Store (!io !fs)) x))\n"),
            Flags
        ),
        xaf_st_case(
            "t18b-where-effect-arguments-stay-with-constraint",
            ("(def (load s :where (Store s\n" ++ "  (!io !fs))) ((x s)) -> str\n" ++ "  (store-get x))\n"),
            ("(def (load s :where (Store s (!io !fs))) ((x s)) -> str\n" ++ "  (store-get x))\n"),
            Flags
        )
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

