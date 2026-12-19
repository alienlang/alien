% [Alien pure view (erlang) | 17 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([demo/0]).
-export_type([scoremap/0, optscore/0, scorecard/0, parseout/0, jobreq/0, eventpayload/0, demoatom/0, demorow/0, score/0]).

%% Map associating string keys with 64-bit integer scores for lookup demos.
-type scoremap() :: #{string() => integer()}.

%% Nullable score used by the nil-short-circuiting macro examples.
-type optscore() :: integer() | nil.

%% Fixed-shape card pairing an entry label with its normalized score.
-type scorecard() :: {string(), integer()}.

%% Closed-union payload of a parse-positive result: the accepted score or its error message.
-type parseout() :: integer() | string().

%% Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field.
-type jobreq() :: #{':kind' := string(), ':path' := string(), ':timeout' => integer()}.

%% Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns.
-type eventpayload() :: integer() | atom() | jobreq() | nil.

%% Strict element type for tagged demo summary rows (zero explicit 'any').
-type demoatom() :: atom() | integer() | string() | list(integer()) | {atom(), parseout()} | nil.

%% Strict top-level entry in the demo summary list.
-type demorow() :: atom() | list(demoatom()).

-opaque score() :: integer().

%% Increments a number by 1; used as a bare-symbol step in some-> demos.
% local
% -spec inc(integer()) -> integer().
inc(N) ->
    (N + 1).

%% Doubles a number; used as a bare-symbol step in -> and cond-> demos.
% local
% -spec dbl(integer()) -> integer().
dbl(N) ->
    (N * 2).

%% Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
% local
% -spec lookup_pos(scoremap(), string()) -> optscore().
lookup_pos(M, Key) ->
    V = al_map_get_or(M, Key, 0),
    case (V > 0) of
        true -> V;
        false -> nil
    end.

%% Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
% local
% -spec safe_half(integer()) -> optscore().
safe_half(N) ->
    case (al_mod(N, 2) == 0) of
        true -> al_div(N, 2);
        false -> nil
    end.

%% Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
% local
% -spec score_or(optscore(), integer()) -> integer().
score_or(V, Fallback) ->
    case (not (V =:= nil orelse V =:= [])) of
        true -> V;
        false -> Fallback
    end.

%% Splits an integer into quotient and remainder using statically checked multiple return values.
% local
% -spec split_score(integer()) -> {integer(), integer()}.
split_score(N) ->
    {values, al_div(N, 2), al_mod(N, 2)}.

%% Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
% local
% -spec make_score_card(string(), optscore()) -> scorecard().
make_score_card(Label, V) ->
    al_vec([Label, score_or(V, 0)]).

%% Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
% local
% !caps: !e
% -spec apply_score(fun((integer()) -> integer()), integer()) -> integer().
apply_score(F, N) ->
    F(N).

%% Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
%% widening each payload into the closed union (or i64 str).
% local
% -spec parse_positive(integer()) -> {atom(), parseout()}.
parse_positive(N) ->
    case (N > 0) of
        true ->
            V = N,
            al_cons(ok, V);
        false ->
            V_1 = "non-positive",
            al_cons(err, V_1)
    end.

%% Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
% local
% -spec parse_out_i64(parseout()) -> integer().
parse_out_i64(V) ->
    case is_list(V) of
        true -> 0;
        false -> V
    end.

%% Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
% local
% -spec check_pos_res(integer()) -> result:result(integer(), string()).
check_pos_res(N) ->
    case (N > 0) of
        true -> result:ok(N);
        false -> result:err("non-positive")
    end.

%% Looks up a strictly positive score as a typed Option for let-some and do-with demos.
% local
% -spec lookup_pos_opt(scoremap(), string()) -> result:option(integer()).
lookup_pos_opt(M, Key) ->
    V = al_map_get_or(M, Key, 0),
    case (V > 0) of
        true -> result:some(V);
        false -> result:none()
    end.

%% Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default.
% local
% -spec route_job(jobreq()) -> integer().
route_job(Q) ->
    _XarT18Tmp183 = Q,
    _XarT18Tmp184 = is_map(_XarT18Tmp183),
    _XarT18Tmp185 = case al_truthy(_XarT18Tmp184) of
        true -> maps:get(':kind', _XarT18Tmp183, nil);
        false -> nil
    end,
    _XarT18Tmp186 = case al_truthy(_XarT18Tmp184) of
        true ->
            case (_XarT18Tmp185 =:= nil orelse _XarT18Tmp185 =:= false) of
                true -> is_map_key(':kind', _XarT18Tmp183);
                false -> true
            end;
        false -> nil
    end,
    _XarT18Tmp187 = case (al_truthy(_XarT18Tmp184) andalso al_truthy(_XarT18Tmp186)) of
        true ->
            (_XarT18Tmp185 =:= "GET");
        false -> nil
    end,
    _XarT18Tmp188 = case al_truthy(_XarT18Tmp187) of
        true -> maps:get(':path', _XarT18Tmp183, nil);
        false -> nil
    end,
    _XarT18Tmp189 = case al_truthy(_XarT18Tmp187) of
        true ->
            case (_XarT18Tmp188 =:= nil orelse _XarT18Tmp188 =:= false) of
                true -> is_map_key(':path', _XarT18Tmp183);
                false -> true
            end;
        false -> nil
    end,
    _XarT18Tmp190 = case al_truthy(_XarT18Tmp187) of true -> _XarT18Tmp189; false -> nil end,
    _XarT18Tmp191 = case al_truthy(_XarT18Tmp190) of
        true -> maps:get(':timeout', _XarT18Tmp183, nil);
        false -> nil
    end,
    _XarT18Tmp192 = case al_truthy(_XarT18Tmp190) of
        true ->
            case (_XarT18Tmp191 =:= nil orelse _XarT18Tmp191 =:= false) of
                true -> is_map_key(':timeout', _XarT18Tmp183);
                false -> true
            end;
        false -> nil
    end,
    case (al_truthy(_XarT18Tmp190) andalso
        (map_size(_XarT18Tmp183) =:= ((case al_truthy(_XarT18Tmp192) of
            true -> 1;
            false -> 0
        end) + (1) + (1)))) of
        true ->
            _XarT18Tmp193 = case al_truthy(_XarT18Tmp192) of
                true -> _XarT18Tmp191;
                false -> 5000
            end,
            P = _XarT18Tmp188,
            Tmo = _XarT18Tmp193,
            (al_len(P) + Tmo);
        false ->
            _XarT18Tmp184_1 = is_map(_XarT18Tmp183),
            _XarT18Tmp185_1 = case al_truthy(_XarT18Tmp184_1) of
                true -> maps:get(':kind', _XarT18Tmp183, nil);
                false -> nil
            end,
            _XarT18Tmp186_1 = case al_truthy(_XarT18Tmp184_1) of
                true ->
                    case (_XarT18Tmp185_1 =:= nil orelse _XarT18Tmp185_1 =:= false) of
                        true -> is_map_key(':kind', _XarT18Tmp183);
                        false -> true
                    end;
                false -> nil
            end,
            _XarT18Tmp187_1 = case al_truthy(_XarT18Tmp184_1) of true -> _XarT18Tmp186_1; false -> nil end,
            _XarT18Tmp188_1 = case al_truthy(_XarT18Tmp187_1) of
                true -> maps:get(':path', _XarT18Tmp183, nil);
                false -> nil
            end,
            _XarT18Tmp189_1 = case al_truthy(_XarT18Tmp187_1) of
                true ->
                    case (_XarT18Tmp188_1 =:= nil orelse _XarT18Tmp188_1 =:= false) of
                        true -> is_map_key(':path', _XarT18Tmp183);
                        false -> true
                    end;
                false -> nil
            end,
            _XarT18Tmp190_1 = case al_truthy(_XarT18Tmp187_1) of true -> _XarT18Tmp189_1; false -> nil end,
            _XarT18Tmp191_1 = case al_truthy(_XarT18Tmp190_1) of
                true -> maps:get(':timeout', _XarT18Tmp183, nil);
                false -> nil
            end,
            _XarT18Tmp192_1 = case al_truthy(_XarT18Tmp190_1) of
                true ->
                    case (_XarT18Tmp191_1 =:= nil orelse _XarT18Tmp191_1 =:= false) of
                        true -> is_map_key(':timeout', _XarT18Tmp183);
                        false -> true
                    end;
                false -> nil
            end,
            case (al_truthy(_XarT18Tmp190_1) andalso
                (map_size(_XarT18Tmp183) =:= ((case al_truthy(_XarT18Tmp192_1) of
                    true -> 1;
                    false -> 0
                end) + (1) + (1)))) of
                true ->
                    K = _XarT18Tmp185_1,
                    al_len(K);
                false -> erlang:error(match_failure)
            end
    end.

%% Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern.
% local
% -spec describe_payload(eventpayload()) -> integer().
describe_payload(V) ->
    _XarT18Tmp183 = V,
    case (_XarT18Tmp183 =:= nil orelse _XarT18Tmp183 =:= false) of
        true -> 0;
        false ->
            case (is_integer(_XarT18Tmp183) andalso _XarT18Tmp183 >= -(1 bsl 60) andalso _XarT18Tmp183 < (1 bsl 60)) of
                true ->
                    N = _XarT18Tmp183,
                    N;
                false ->
                    case (is_atom(_XarT18Tmp183) andalso _XarT18Tmp183 =/= nil andalso _XarT18Tmp183 =/= false) of
                        true ->
                            Tag = _XarT18Tmp183,
                            al_len(al_str(Tag));
                        false ->
                            _XarT18Tmp184 = is_map(_XarT18Tmp183),
                            _XarT18Tmp185 = case al_truthy(_XarT18Tmp184) of
                                true -> maps:get(':path', _XarT18Tmp183, nil);
                                false -> nil
                            end,
                            _XarT18Tmp186 = case al_truthy(_XarT18Tmp184) of
                                true ->
                                    case (_XarT18Tmp185 =:= nil orelse _XarT18Tmp185 =:= false) of
                                        true -> is_map_key(':path', _XarT18Tmp183);
                                        false -> true
                                    end;
                                false -> nil
                            end,
                            case (al_truthy(_XarT18Tmp184) andalso al_truthy(_XarT18Tmp186)) of
                                true ->
                                    P = _XarT18Tmp185,
                                    al_len(P);
                                false -> erlang:error(match_failure)
                            end
                    end
            end
    end.

%% Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match.
% local
% -spec demo_t18a(scoremap()) -> list(demoatom()).
demo_t18a(Scores) ->
    GetDflt = #{':kind' => "GET", ':path' => "/jobs"},
    GetFast = #{':kind' => "GET", ':path' => "/jobs", ':timeout' => 75},
    PostReq = #{':kind' => "POST", ':path' => "/jobs"},
    PNil = nil,
    PInt = 17,
    PSym = hello,
    PReq = GetDflt,
    RDflt = route_job(GetDflt),
    RFast = route_job(GetFast),
    RPost = route_job(PostReq),
    USum = ((describe_payload(PNil) + describe_payload(PInt)) + (describe_payload(PSym) + describe_payload(PReq))),
    IsChain = begin
        _XarT18Tmp183 = lookup_pos(Scores, "alpha"),
        _XarT18Tmp184 = case (_XarT18Tmp183 =:= nil orelse _XarT18Tmp183 =:= false) of
            true -> nil;
            false ->
                X = _XarT18Tmp183,
                safe_half(X)
        end,
        case (_XarT18Tmp184 =:= nil orelse _XarT18Tmp184 =:= false) of
            true -> 0;
            false ->
                Y = _XarT18Tmp184,
                X_1 = _XarT18Tmp183,
                (X_1 + Y)
        end
    end,
    WsHit = begin
        _XarT18Tmp183_1 = lookup_pos(Scores, "alpha"),
        case (_XarT18Tmp183_1 =:= nil orelse _XarT18Tmp183_1 =:= false) of
            true -> nil;
            false ->
                X_2 = _XarT18Tmp183_1,
                (X_2 + 2)
        end
    end,
    ImRec = begin
        _XarT18Tmp183_2 = GetDflt,
        _XarT18Tmp184_1 = is_map(_XarT18Tmp183_2),
        _XarT18Tmp185 = case al_truthy(_XarT18Tmp184_1) of
            true -> maps:get(':kind', _XarT18Tmp183_2, nil);
            false -> nil
        end,
        _XarT18Tmp186 = case al_truthy(_XarT18Tmp184_1) of
            true ->
                case (_XarT18Tmp185 =:= nil orelse _XarT18Tmp185 =:= false) of
                    true -> is_map_key(':kind', _XarT18Tmp183_2);
                    false -> true
                end;
            false -> nil
        end,
        _XarT18Tmp187 = case (al_truthy(_XarT18Tmp184_1) andalso al_truthy(_XarT18Tmp186)) of
            true ->
                (_XarT18Tmp185 =:= "GET");
            false -> nil
        end,
        _XarT18Tmp188 = case al_truthy(_XarT18Tmp187) of
            true -> maps:get(':timeout', _XarT18Tmp183_2, nil);
            false -> nil
        end,
        _XarT18Tmp189 = case al_truthy(_XarT18Tmp187) of
            true ->
                case (_XarT18Tmp188 =:= nil orelse _XarT18Tmp188 =:= false) of
                    true -> is_map_key(':timeout', _XarT18Tmp183_2);
                    false -> true
                end;
            false -> nil
        end,
        case al_truthy(_XarT18Tmp187) of
            true ->
                _XarT18Tmp190 = case al_truthy(_XarT18Tmp189) of
                    true -> _XarT18Tmp188;
                    false -> 250
                end,
                Tmo = _XarT18Tmp190,
                Tmo;
            false -> 0
        end
    end,
    ImTy = begin
        _XarT18Tmp183_3 = PInt,
        case (is_integer(_XarT18Tmp183_3) andalso _XarT18Tmp183_3 >= -(1 bsl 60) andalso _XarT18Tmp183_3 < (1 bsl 60)) of
            true ->
                N = _XarT18Tmp183_3,
                (N * 2);
            false -> 0
        end
    end,
    [
        t18a,
        'route-dflt',
        RDflt,
        'route-fast',
        RFast,
        'route-post',
        RPost,
        'union-sum',
        USum,
        'if-some',
        IsChain,
        'when-some',
        score_or(WsHit, 0),
        'if-match-rec',
        ImRec,
        'if-match-ty',
        ImTy
    ].

%% Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types.
% local
% -spec da(demoatom()) -> demoatom().
da(X) ->
    X.

%% Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms.
% -spec demo() -> list(demorow()).
demo() ->
    Scores = #{"alpha" => 10, "beta" => 0},
    A = when_((3 > 2), 10, 11),
    B = unless(nil, 22),
    C = if_let(v(lookup_pos(Scores, "alpha")), (v * 3), 0),
    D = when_let(v(lookup_pos(Scores, "alpha")), (v + 5)),
    E = a__to_(3, 4, fun dbl/1),
    F = doto([1, 2], car(), cdr()),
    G = let_ok(
        (x(parse_positive(7)))(y(parse_positive((parse_out_i64(x) + 3)))),
        al_cons(ok, (parse_out_i64(y) * 2))
    ),
    H = cond_let(
        v(lookup_pos(Scores, "beta"), (v + 100)),
        v(lookup_pos(Scores, "alpha"), (v + 5)),
        else_(0)
    ),
    I = some_to_(Scores, lookup_pos("alpha"), fun safe_half/1, fun inc/1),
    J = some_to_(Scores, lookup_pos("beta"), fun safe_half/1, fun inc/1),
    K = as_to_(3, n, (n + 7), (n * 2), (100 - n)),
    L = cond_to_(10, (2 > 1), 5, (2 < 1), 99, true, fun dbl/1),
    M = and_let_star_((x(lookup_pos(Scores, "alpha")))(y(safe_half(x))), (x + y)),
    Nt = 42,
    Lr = let_result((x(check_pos_res(7)))(y(check_pos_res((x + 3)))), result:ok((y * 2))),
    Ls = let_some((x(lookup_pos_opt(Scores, "alpha")))(y(result:some(5))), result:some((x + y))),
    Dw = do_with(
        'result/option-and-then',
        (x(lookup_pos_opt(Scores, "alpha")))(a_wild(result:some(0)), y(result:some(2))),
        result:some((x * y))
    ),
    Card = make_score_card("alpha", lookup_pos(Scores, "alpha")),
    Boosted = apply_score(fun(X) -> (X + 1) end, al_at(Card, 1)),
    SplitSum = begin
        {values, Q, R} = split_score(Boosted),
        (Q + R)
    end,
    R1 = [da('when'), da(A), da(unless), da(B), da('if-let'), da(C), da('when-let'), da(D)],
    R2 = [thread, E, doto, F, 'let-ok', G, 'cond-let', H],
    R3 = [
        da('some-ok'),
        da(I),
        da('some-nil'),
        da(J),
        da(as),
        da(K),
        da('cond'),
        da(L),
        da('and-let'),
        da(M)
    ],
    R4 = [
        da(newtype),
        da(Nt),
        da('let-result'),
        da(result:result_unwrap_or(Lr, 0)),
        da('let-some'),
        da(result:option_unwrap_or(Ls, 0)),
        da('do-with'),
        da(result:option_unwrap_or(Dw, 0))
    ],
    R5 = ['card-label', al_at(Card, 0), boosted, Boosted, 'split-sum', SplitSum],
    R6 = demo_t18a(Scores),
    ['macros-ok', R1, R2, R3, R4, R5, R6].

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

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

