% [Alien pure view (erlang) | 6 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([demo/0]).

%% Increments a number by 1; used as a bare-symbol step in some-> demos.
% local
inc(N) ->
    (N + 1).

%% Doubles a number; used as a bare-symbol step in -> and cond-> demos.
% local
dbl(N) ->
    (N * 2).

%% Returns the map value only when strictly positive, yielding nil otherwise to drive conditional macros.
% local
lookup_pos(M, Key) ->
    V = maps:get(Key, M, nil),
    case (al_truthy(V) andalso (V > 0)) of
        true -> V;
        false -> nil
    end.

%% Halves even integers and returns nil for odd ones to exercise nil-short-circuiting pipelines.
% local
safe_half(N) ->
    case (al_mod(N, 2) == 0) of
        true -> al_div(N, 2);
        false -> nil
    end.

%% Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping.
% local
parse_positive(N) ->
    case (N > 0) of
        true -> [ok | N];
        false -> [err | "non-positive"]
    end.

%% Exercises all 12 standard macros from lib/macros.aln and returns a tagged summary list.
demo() ->
    Scores = #{"alpha" => 10, "beta" => 0},
    A = when_((3 > 2), 10, 11),
    B = unless(nil, 22),
    C = if_let(v(lookup_pos(Scores, "alpha")), (v * 3), 0),
    D = when_let(v(lookup_pos(Scores, "alpha")), (v + 5)),
    E = a__to_(3, 4, fun dbl/1),
    F = doto([1, 2], car(), cdr()),
    G = let_ok((x(parse_positive(7)))(y(parse_positive((x + 3)))), [ok | (y * 2)]),
    H = cond_let(v(lookup_pos(Scores, "beta"), (v + 100)), v(lookup_pos(Scores, "alpha"), (v + 5)), else_(0)),
    I = some_to_(Scores, lookup_pos("alpha"), fun safe_half/1, fun inc/1),
    J = some_to_(Scores, lookup_pos("beta"), fun safe_half/1, fun inc/1),
    K = as_to_(3, n, (n + 7), (n * 2), (100 - n)),
    L = cond_to_(10, (2 > 1), 5, (2 < 1), 99, true, fun dbl/1),
    M = and_let_star_((x(lookup_pos(Scores, "alpha")))(y(safe_half(x))), (x + y)),
    ['macros-ok', ['when', A, unless, B, 'if-let', C, 'when-let', D], [thread, E, doto, F, 'let-ok', G, 'cond-let', H], ['some-ok', I, 'some-nil', J, as, K, 'cond', L, 'and-let', M]].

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

