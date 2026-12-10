% [Alien pure view (erlang) | 16 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xaf_t21_vec_builtin_p/1, xaf_t21_poly_vec_head_p/1, xaf_t21_packed_vec_head_p/1, xaf_t21_vecn_head_p/1, xaf_t21_len_expr_node_p/1, xaf_t21_flat_len_node/3, xaf_t21_xform_len_node/2, xaf_t21_xform_vecn_type/5, xaf_run_wave_t21_self_tests/0]).

%% Recognize the six Pillar C vector builtins as core symbols safe under opaque imports (not pure-duplicable).
% -spec xaf_t21_vec_builtin_p(string()) -> boolean().
xaf_t21_vec_builtin_p(S) ->
    ((S =:= "vec-append") orelse
        (S =:= "vec-push") orelse
        (S =:= "vec-sub") orelse
        (S =:= "vec-take") orelse
        (S =:= "vec-drop") orelse
        (S =:= "vec-tail")).

%% Recognize polymorphic two-argument length-indexed vector type heads (`vec`, `!vec`, `&vec`, `pvec`).
% -spec xaf_t21_poly_vec_head_p(string()) -> boolean().
xaf_t21_poly_vec_head_p(Hn) ->
    ((Hn =:= "vec") orelse (Hn =:= "!vec") orelse (Hn =:= "&vec") orelse (Hn =:= "pvec")).

%% Recognize specialized one-argument length-indexed packed vector type heads across plain, `!`, and `&` forms.
% -spec xaf_t21_packed_vec_head_p(string()) -> boolean().
xaf_t21_packed_vec_head_p(Hn) ->
    ((Hn =:= "i64-vec") orelse
        (Hn =:= "!i64-vec") orelse
        (Hn =:= "&i64-vec") orelse
        (Hn =:= "f64-vec") orelse
        (Hn =:= "!f64-vec") orelse
        (Hn =:= "&f64-vec") orelse
        (Hn =:= "f32-vec") orelse
        (Hn =:= "!f32-vec") orelse
        (Hn =:= "&f32-vec") orelse
        (Hn =:= "i32-vec") orelse
        (Hn =:= "!i32-vec") orelse
        (Hn =:= "&i32-vec") orelse
        (Hn =:= "u8-vec") orelse
        (Hn =:= "!u8-vec") orelse
        (Hn =:= "&u8-vec")).

%% Recognize any length-indexed vector type constructor head.
% -spec xaf_t21_vecn_head_p(string()) -> boolean().
xaf_t21_vecn_head_p(Hn) ->
    case xaf_t21_poly_vec_head_p(Hn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xaf_t21_packed_vec_head_p(Hn)
    end.

%% Recognize a linear length arithmetic operator head (`+`, `-`, `*`).
% local
% -spec xaf_t21_len_op_p(string()) -> boolean().
xaf_t21_len_op_p(Hn) ->
    ((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*")).

%% Check whether a CST node is a syntactically well-shaped compound length expression (`+`, `-`, `*` tree).
% -spec xaf_t21_len_expr_node_p(list()) -> boolean().
xaf_t21_len_expr_node_p(Nd) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            begin
                Items = al_at(Nd, 1),
                case (is_list(Items) andalso Items =/= []) of
                    true ->
                        case al_pairp(al_cdr(Items)) of
                            true ->
                                case al_pairp(al_cdr(al_cdr(Items))) of
                                    true ->
                                        begin
                                            Hn = xaf_sym_low(xaf_item_node(al_car(Items))),
                                            case (not (Hn =:= nil orelse Hn =:= [])) of
                                                true ->
                                                    case al_truthy(xaf_t21_len_op_p(Hn)) of
                                                        true ->
                                                            xaf_all_p(
                                                                al_cdr(Items),
                                                                fun(It) -> Cnd = xaf_item_node(It),
                                                                    case (al_at(Cnd, 0) =:= atom) of
                                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                        _ ->
                                                                            xaf_t21_len_expr_node_p(Cnd)
                                                                    end end
                                                            );
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Check whether a compound length CST node is completely free of leading, inline, or trailing comments.
% local
% -spec xaf_t21_len_cmt_free_p(list()) -> boolean().
xaf_t21_len_cmt_free_p(Nd) ->
    case (al_at(Nd, 0) =:= atom) of
        true -> true;
        false -> case (al_at(Nd, 0) =:= list) of
            true -> case al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil)) of
                true ->
                    xaf_all_p(
                        al_at(Nd, 1),
                        fun(It) -> case (not al_truthy(xaf_item_has_cmts_p(It))) of
                                true ->
                                    xaf_t21_len_cmt_free_p(xaf_item_node(It));
                                false -> nil
                            end end
                    );
                false -> nil
            end;
            false -> nil
        end
    end.

%% Render a comment-free CST item inside a compound length expression onto a single line.
% local
% -spec xaf_t21_flat_len_item(string(), list(), integer()) -> any().
xaf_t21_flat_len_item(Src, It, Col) ->
    case al_truthy(xaf_item_has_cmts_p(It)) of
        true -> nil;
        false -> xaf_t21_flat_len_node(Src, xaf_item_node(It), Col)
    end.

%% Join rendered child items of a comment-free compound length list with single spaces.
% local
% -spec xaf_t21_flat_len_list(string(), list(list()), integer(), list(string())) -> any().
xaf_t21_flat_len_list(Src, Items, Col, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> string_join(lists:reverse(Acc), " ");
        false ->
            Part = xaf_t21_flat_len_item(Src, al_car(Items), Col),
            case (Part =:= nil orelse Part =:= []) of
                true -> nil;
                false ->
                    xaf_t21_flat_len_list(
                        Src,
                        al_cdr(Items),
                        al_wrap((Col + al_wrap((al_len(Part) + 1)))),
                        al_cons(Part, Acc)
                    )
            end
    end.

%% Render a comment-free compound length CST node as a single line, or nil if comments or newlines block it.
% -spec xaf_t21_flat_len_node(string(), list(), integer()) -> any().
xaf_t21_flat_len_node(Src, Nd, Col) ->
    case (al_at(Nd, 0) =:= list) of
        true ->
            case (not al_null(xaf_strip_blank_triv(al_at(Nd, 2), nil))) of
                true -> nil;
                false ->
                    Inside = xaf_t21_flat_len_list(Src, al_at(Nd, 1), al_wrap((Col + 1)), nil),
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

%% Rebuild a comment-free compound length CST tree with `'t21-len` tags so the emitter always keeps it on one line.
% local
% -spec xaf_t21_tag_len_items(list(list()), any()) -> any().
xaf_t21_tag_len_items(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            Cnd = xaf_item_node(It),
            Nnd = case (al_at(Cnd, 0) =:= list) of
                true -> xaf_t21_tag_len_node(Cnd);
                false -> Cnd
            end,
            xaf_t21_tag_len_items(al_cdr(Items), al_cons(xaf_mk_item(nil, Nnd, ""), Acc))
    end.

%% Construct a synthetic `'t21-len`-tagged CST list node for a comment-free compound length expression.
% local
% -spec xaf_t21_tag_len_node(list()) -> list().
xaf_t21_tag_len_node(Nd) ->
    al_vec([list, xaf_t21_tag_len_items(al_at(Nd, 1), nil), nil, -1, -1, -1, 't21-len']).

%% Normalize a compound length slot onto one line when comment-free and not already canonical; preserve comments.
% -spec xaf_t21_xform_len_node(list(), any()) -> any().
xaf_t21_xform_len_node(Nd, Src) ->
    case ((not al_truthy(xaf_t21_len_expr_node_p(Nd))) orelse
        (not al_truthy(xaf_t21_len_cmt_free_p(Nd)))) of
        true -> {values, nil, Nd};
        false ->
            St = xaf_node_start(Nd),
            case ((St < 0) orelse (Src =:= nil orelse Src =:= [])) of
                true -> {values, nil, Nd};
                false ->
                    Flat = xaf_t21_flat_len_node(Src, Nd, xaf_node_col(Nd)),
                    Orig = al_sub(Src, St, xaf_node_end(Nd)),
                    case ((not (Flat =:= nil orelse Flat =:= [])) andalso (not (Flat =:= Orig))) of
                        true -> {values, true, xaf_t21_tag_len_node(Nd)};
                        false -> {values, nil, Nd}
                    end
            end
    end.

%% Construct a rebuilt vector type node tagged `'t21-len` when comment-free so `(vec T (+ ...))` stays on one line.
% local
% -spec xaf_t21_ret_vecn_if(boolean(), list(list()), any(), list()) -> any().
xaf_t21_ret_vecn_if(Chg, Items, Trail, Orig) ->
    case (not al_truthy(Chg)) of
        true -> {values, nil, Orig};
        false -> case (al_null(xaf_strip_blank_triv(Trail, nil)) andalso
            al_truthy(xaf_all_p(Items, fun(It) -> (not al_truthy(xaf_item_has_cmts_p(It))) end))) of
            true -> {values, true, al_vec([list, Items, nil, -1, -1, -1, 't21-len'])};
            false -> {values, true, xaf_mk_list_node(Items, Trail)}
        end
    end.

%% Transform a length-indexed vector type node, formatting its element type (if any) and keeping compound lengths on one line.
% -spec xaf_t21_xform_vecn_type(list(), list(list()), any(), any(), any()) -> any().
xaf_t21_xform_vecn_type(Nd, Items, Bound, Flags, Src) ->
    HdIt = al_car(Items),
    Hn = xaf_sym_low(xaf_item_node(HdIt)),
    Args = al_cdr(Items),
    Argc = xaf_list_len(Args),
    case (al_truthy(xaf_t21_poly_vec_head_p(Hn)) andalso (Argc =:= 2)) of
        true -> EIt = al_car(Args),
        LIt = al_car(al_cdr(Args)),
        {values, Echg, E2} = xaf_xform_type_node(xaf_item_node(EIt), Bound, Flags),
        {values, Lchg, L2} = xaf_t21_xform_len_node(xaf_item_node(LIt), Src),
        xaf_t21_ret_vecn_if(
            case Echg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Lchg end,
            [HdIt, xaf_item_with_node(EIt, E2), xaf_item_with_node(LIt, L2)],
            al_at(Nd, 2),
            Nd
        );
        false -> case (al_truthy(xaf_t21_packed_vec_head_p(Hn)) andalso (Argc =:= 1)) of
            true -> LIt_1 = al_car(Args),
            {values, Lchg_1, L2_1} = xaf_t21_xform_len_node(xaf_item_node(LIt_1), Src),
            xaf_t21_ret_vecn_if(Lchg_1, [HdIt, xaf_item_with_node(LIt_1, L2_1)], al_at(Nd, 2), Nd);
            false -> case (al_truthy(xaf_t21_poly_vec_head_p(Hn)) andalso (Argc =:= 1)) of
                true -> EIt_1 = al_car(Args),
                {values, Echg_1, E2_1} = xaf_xform_type_node(xaf_item_node(EIt_1), Bound, Flags),
                xaf_ret_list_if(Echg_1, [HdIt, xaf_item_with_node(EIt_1, E2_1)], al_at(Nd, 2), Nd);
                false -> {values, nil, Nd}
            end
        end
    end.

%% Exercise one-line compound length reflow, idempotence, comment preservation, refinement disambiguation, and builtin safety.
% !caps: (!io !fs !exec)
xaf_run_wave_t21_self_tests() ->
    All = al_vec([true, true, true, true, nil, nil]),
    Fold = al_vec([true, true, true, true, true, nil]),
    xaf_all_pass(
        xaf_st_case(
            "t21c-compound-len-reflow-one-line",
            ("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N)))\n" ++ "  -> (vec i64 (+\n" ++ "               M\n" ++ "               N))\n" ++ "  (vec-append a b))\n" ++ "(def (tail-f N) ((v (f64-vec (+\n" ++ "                               (* 2 N)\n" ++ "                               1)))) -> (f64-vec (-\n" ++ "                                                   (* 2 N)\n" ++ "                                                   0))\n" ++ "  (vec-tail v))\n"),
            ("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n" ++ "  (vec-append a b))\n" ++ "(def (tail-f N) ((v (f64-vec (+ (* 2 N) 1)))) -> (f64-vec (- (* 2 N) 0))\n" ++ "  (vec-tail v))\n"),
            All
        ),
        xaf_st_case(
            "t21c-long-compound-len-stays-one-line",
            ("(def (wide-concat a b c d e f g h) ((xs (vec i64 (+ 1 (* 2 a) b c d e f (+ g\n" ++ "                                                                          h)))))\n" ++ "  -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n" ++ "  xs)\n"),
            ("(def (wide-concat a b c d e f g h) ((xs\n" ++ "                                      (vec i64 (+ 1 (* 2 a) b c d e f (+ g h))))) -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n" ++ "  xs)\n"),
            All
        ),
        xaf_st_unchanged(
            "t21c-all-families-and-disambig-idempotent",
            ("(def (six M N)\n" ++ "  ((a (vec i64 (+ M N))) (b (!i64-vec (- (+ M N) 1))) (c (&f64-vec (* 2 N)))\n" ++ "   (d (f32-vec (+ M (+ M 1)))) (e (!i32-vec (* N 3))) (f (&u8-vec (+ 1 M))))\n" ++ "  -> (? (vec i64 (+ M N)))\n" ++ "  (vec-append a (vec-push (vec-take a M) 1)))\n" ++ "(def (nine a b c d e f g h) ((v (vec i64 (+ 1 (+ a b c d e f g h)))))\n" ++ "  -> (vec i64 (+ 1 (+ a b c d e f g h)))\n" ++ "  v)\n" ++ "(def (bor-len M N) ((v (&vec i64 (+ M N)))) -> (vec i64 (- (+ M N) 1))\n" ++ "  (vec-tail v))\n"),
            All
        ),
        xaf_st_cmt_ok(
            "t21c-compound-len-comments-preserved",
            ("(def (f M N)\n" ++ "  ((v (vec i64 (+ M ; left\n" ++ "                  N)))) ; right\n" ++ "  -> (vec i64 (+ M N))\n" ++ "  (let ((x (vec-take v M)))\n" ++ "    (let ((y (vec-drop v M)))\n" ++ "      (vec-append x y))))\n"),
            All
        ),
        xaf_st_case(
            "t21c-body-letstar-and-builtins-preserved",
            ("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" ++ "  (let ((x (vec-sub a 0 M)))\n" ++ "    (let ((y (vec-sub b 0 N)))\n" ++ "      (vec-append x y))))\n"),
            ("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" ++ "  (let* ((x (vec-sub a 0 M))\n" ++ "         (y (vec-sub b 0 N)))\n" ++ "    (vec-append x y)))\n"),
            All
        ),
        xaf_st_unchanged(
            "t21c-fold-macros-does-not-duplicate-vec-push",
            ("(defmacro dup2 (x) `(list ,x ,x))\n" ++ "(def f ((v (vec i64))) -> (list (vec i64))\n" ++ "  (list (vec-push v 1) (vec-push v 1)))\n"),
            Fold
        ),
        xaf_st_thread_typing(
            "t21c-compound-uniq-and-bor-no-thread",
            All,
            "(import ext)\n",
            ("(def (f-uniq M N) ((v (!vec i64 (+ M N)))) -> (!vec i64 (+ M N))")("v", "a", "b", true),
            ("(def (f-bor M N) ((v (&f64-vec (+ M N)))) -> (f64-vec (+ M N))")("v", "a", "b", true)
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

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

