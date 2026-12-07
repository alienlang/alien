% [Alien pure view (erlang) | 16 fns, 0 structs | 0 effectful]
-module(acr_raft_wire).
-export([pack_append/6, packed_from/1, packed_to/1, packed_term/1, packed_ok/1, packed_match/1, packed_round/1, tick_ms/0, max_batch/0, compact_threshold/0, min_election_ticks/0, min_election_ticks_for/1, election_stagger_for/1, node_group/2, chaos_hit/2, fill_groups_ids/3]).
-export_type([packedappend/0]).

%% Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
-type packedappend() :: {integer(), integer()}.

% module acr_raft_wire

%% Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
%% A field outside its unsigned range selects the regular, full-width RPC instead.
% -spec pack_append(integer(), integer(), integer(), boolean(), integer(), integer()) -> packedappend() | nil.
pack_append(From, To, Term, Ok, Idx, Round) ->
    case ((From >= 0) andalso
        (From < 1024) andalso
        (To >= 0) andalso
        (To < 1024) andalso
        (Term >= 0) andalso
        (Term < 549755813888) andalso
        (Idx >= 0) andalso
        (Idx < 536870912) andalso
        (Round >= 0) andalso
        (Round < 536870912)) of
        true ->
            al_cons((al_wrap((Term bsl 21)) bor (al_wrap((To bsl 11)) bor (al_wrap((From bsl 1)) bor case al_truthy(Ok) of
    true -> 1;
    false -> 0
end))), (al_wrap((Idx bsl 29)) bor Round));
        false -> nil
    end.

%% Recover the original follower id for the leader's per-peer progress table.
% -spec packed_from(integer()) -> integer().
packed_from(Word) ->
    ((Word bsr 1) band 1023).

%% Recover the destination id so the router can enforce topology and chaos.
% -spec packed_to(integer()) -> integer().
packed_to(Word) ->
    ((Word bsr 11) band 1023).

%% Recover the full packed term so stale replies cannot advance commit.
% -spec packed_term(integer()) -> integer().
packed_term(Word) ->
    (Word bsr 21).

%% Recover the acceptance flag; failed replies drive replication backoff.
% -spec packed_ok(integer()) -> boolean().
packed_ok(Word) ->
    ((Word band 1) =:= 1).

%% Recover the follower's acknowledged or hinted index.
% -spec packed_match(integer()) -> integer().
packed_match(Word) ->
    (Word bsr 29).

%% Recover the round for quorum-confirmed leader contact and ReadIndex.
% -spec packed_round(integer()) -> integer().
packed_round(Word) ->
    (Word band 536870911).

%% Logical clock period in milliseconds: one heartbeat per tick on leaders.
% -spec tick_ms() -> integer().
tick_ms() ->
    25.

%% Maximum number of entries shipped in one AppendEntries RPC.
% -spec max_batch() -> integer().
max_batch() ->
    128.

%% Applied entries retained past the snapshot before automatic compaction triggers.
% -spec compact_threshold() -> integer().
compact_threshold() ->
    256.

%% Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers).
% -spec min_election_ticks() -> integer().
min_election_ticks() ->
    6.

%% Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
%% multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
% -spec min_election_ticks_for(boolean()) -> integer().
min_election_ticks_for(HasStore) ->
    case al_truthy(HasStore) of
        true -> 10;
        false -> 6
    end.

%% Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory).
% -spec election_stagger_for(boolean()) -> integer().
election_stagger_for(HasStore) ->
    case al_truthy(HasStore) of
        true -> 4;
        false -> 2
    end.

%% Return the partition label of one node id (default 0).
% -spec node_group(#{integer() => integer()}, integer()) -> integer().
node_group(Groups, Id) ->
    al_map_get_or(Groups, Id, 0).

%% Return true when a chaos period is enabled and divides the message counter.
% -spec chaos_hit(integer(), integer()) -> boolean().
chaos_hit(Every, Counter) ->
    ((Every > 0) andalso (al_mod(Counter, Every) =:= 0)).

%% Set every node in ids to one partition label.
% -spec fill_groups_ids(list(integer()), integer(), #{integer() => integer()}) -> #{integer() => integer()}.
fill_groups_ids(Ids, Label, Groups) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> Groups;
        false -> fill_groups_ids(al_cdr(Ids), Label, al_put(Groups, al_car(Ids), Label))
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

