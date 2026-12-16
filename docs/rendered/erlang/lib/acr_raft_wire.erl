% [Alien pure view (erlang) | 36 fns, 1 structs | 0 effectful]
-module(acr_raft_wire).
-export([pack_append/6, pack_put_append/9, fpa_from/1, fpa_to/1, fpa_term/1, fpa_prev/1, fpa_round/1, fpa_commit/1, fpa_prev_term/1, alive_bit_p/2, alive_mask_all/1, alive_mask_set/3, packed_from/1, packed_to/1, packed_term/1, packed_ok/1, packed_match/1, packed_round/1, tick_ms/0, max_batch/0, compact_threshold/0, min_election_ticks/0, min_election_ticks_for/1, election_stagger_for/1, node_group/2, chaos_hit/2, fill_groups_ids/3, alive_all/3, election_ticks_calc/4, apply_command_res/2, config_cmd_p/1, apply_cfg_cmd/2, count_replicated_voters/6, init_leader_maps_voters/4, count_votes_voters/3, count_acked_voters/5]).
-export_type([packedappend/0]).

%% Flat single-entry 'put AppendEntries message shared unchanged across leader -> router -> follower hops.
-record(fastputappend, {a, b, c, key, val}).

%% Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
-type packedappend() :: {integer(), integer()}.

% module acr_raft_wire

make_fastputappend(A, B, C, Key, Val) -> #fastputappend{a = A, b = B, c = C, key = Key, val = Val}.
fastputappend_p(X) -> is_record(X, fastputappend).
fastputappend_a(#fastputappend{a = Val}) -> Val.
fastputappend_with_a(Rec, Val) -> Rec#fastputappend{a = Val}.
fastputappend_b(#fastputappend{b = Val}) -> Val.
fastputappend_with_b(Rec, Val) -> Rec#fastputappend{b = Val}.
fastputappend_c(#fastputappend{c = Val}) -> Val.
fastputappend_with_c(Rec, Val) -> Rec#fastputappend{c = Val}.
fastputappend_key(#fastputappend{key = Val}) -> Val.
fastputappend_with_key(Rec, Val) -> Rec#fastputappend{key = Val}.
fastputappend_val(#fastputappend{val = Val}) -> Val.
fastputappend_with_val(Rec, Val) -> Rec#fastputappend{val = Val}.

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

%% Pack a single-entry current-term 'put AppendEntries (entry index = prev + 1, entry term = term), or nil if out of range.
% -spec pack_put_append(integer(), integer(), integer(), integer(), integer(), integer(), integer(), string(), string()) -> fastputappend() | nil.
pack_put_append(From, To, Term, Prev, PrevTerm, LeaderCommit, Round, Key, Val) ->
    case ((From >= 0) andalso
        (From < 1024) andalso
        (To >= 0) andalso
        (To < 1024) andalso
        (Term >= 0) andalso
        (Term < 549755813888) andalso
        (Prev >= 0) andalso
        (Prev < 536870912) andalso
        (Round >= 0) andalso
        (Round < 536870912) andalso
        (LeaderCommit >= 0) andalso
        (LeaderCommit < 536870912) andalso
        (PrevTerm >= 0) andalso
        (PrevTerm < 536870912)) of
        true ->
            make_fastputappend(
                (al_wrap((Term bsl 20)) bor (al_wrap((To bsl 10)) bor From)),
                (al_wrap((Prev bsl 29)) bor Round),
                (al_wrap((LeaderCommit bsl 29)) bor PrevTerm),
                Key,
                Val
            );
        false -> nil
    end.

%% Recover source replica id from FastPutAppend word a.
% -spec fpa_from(integer()) -> integer().
fpa_from(A) ->
    (A band 1023).

%% Recover destination replica id from FastPutAppend word a.
% -spec fpa_to(integer()) -> integer().
fpa_to(A) ->
    ((A bsr 10) band 1023).

%% Recover leader term (also the single entry's term) from FastPutAppend word a.
% -spec fpa_term(integer()) -> integer().
fpa_term(A) ->
    (A bsr 20).

%% Recover prev-index (the single entry's index is prev + 1) from FastPutAppend word b.
% -spec fpa_prev(integer()) -> integer().
fpa_prev(B) ->
    (B bsr 29).

%% Recover leader heartbeat round from FastPutAppend word b.
% -spec fpa_round(integer()) -> integer().
fpa_round(B) ->
    (B band 536870911).

%% Recover leader commit-index from FastPutAppend word c.
% -spec fpa_commit(integer()) -> integer().
fpa_commit(C) ->
    (C bsr 29).

%% Recover prev-term from FastPutAppend word c.
% -spec fpa_prev_term(integer()) -> integer().
fpa_prev_term(C) ->
    (C band 536870911).

%% True when node id is in [0, 59] and its bit is set in alive-mask.
% -spec alive_bit_p(integer(), integer()) -> boolean().
alive_bit_p(Mask, Id) ->
    ((Id >= 0) andalso (Id < 59) andalso (not ((Mask band al_wrap((1 bsl (Id band 63)))) =:= 0))).

%% Build a bitmask with bits [0, min(n, 59)) set for initial live dense node ids.
% -spec alive_mask_all(integer()) -> integer().
alive_mask_all(N) ->
    K = case (N > 59) of
        true -> 59;
        false -> case (N < 0) of
            true -> 0;
            false -> N
        end
    end,
    al_wrap((al_wrap((1 bsl (K band 63))) - 1)).

%% Update bit id in alive-mask when id is in [0, 59].
% -spec alive_mask_set(integer(), integer(), boolean()) -> integer().
alive_mask_set(Mask, Id, Alive) ->
    case ((Id < 0) orelse (Id >= 59)) of
        true -> Mask;
        false ->
            Bit = al_wrap((1 bsl (Id band 63))),
            case al_truthy(Alive) of
                true -> (Mask bor Bit);
                false -> (Mask band (Bit bxor -1))
            end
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

%% Mark node ids [id, n) alive in a liveness map.
% -spec alive_all(integer(), integer(), #{integer() => boolean()}) -> #{integer() => boolean()}.
alive_all(Id, N, Acc) ->
    case (Id >= N) of
        true -> Acc;
        false -> alive_all(al_wrap((Id + 1)), N, al_put(Acc, Id, true))
    end.

%% Deterministic, staggered election timeout in ticks that shifts order across terms (wrap-safe).
% -spec election_ticks_calc(integer(), integer(), integer(), boolean()) -> integer().
election_ticks_calc(Id, Term, N, HasStore) ->
    Slots = case (N > 0) of
        true -> N;
        false -> 1
    end,
    R0 = al_mod((Id band 1152921504606846975), Slots),
    R1 = al_mod((Term band 1152921504606846975), Slots),
    al_wrap((min_election_ticks_for(HasStore) + al_wrap((election_stagger_for(HasStore) * al_mod(al_wrap((R0 + al_wrap((3 * R1)))), Slots))))).

%% Apply one replicated key/value command atomically, returning updated map and CAS status.
% -spec apply_command_res(#{string() => string()}, {atom(), string(), string(), string()}) -> {#{string() => string()}, boolean()}.
apply_command_res(Kv, Cmd) ->
    Tag = al_at(Cmd, 0),
    Key = al_at(Cmd, 1),
    case (Tag =:= put) of
        true -> al_cons(al_put(Kv, Key, al_at(Cmd, 2)), true);
        false -> case (Tag =:= del) of
            true -> al_cons(case maps:is_key(Key, Kv) of
    true -> maps:remove(Key, Kv);
    false -> Kv
end, true);
            false -> case (Tag =:= cas) of
                true -> case (maps:is_key(Key, Kv) andalso (maps:get(Key, Kv, nil) =:= al_at(Cmd, 2))) of
                    true -> al_cons(al_put(Kv, Key, al_at(Cmd, 3)), true);
                    false -> [Kv]
                end;
                false -> al_cons(Kv, true)
            end
        end
    end.

%% True when command cmd is a Raft §6 membership configuration entry.
% -spec config_cmd_p({atom(), string(), string(), string()}) -> boolean().
config_cmd_p(Cmd) ->
    Tag = al_at(Cmd, 0),
    ((Tag =:= 'cfg-add') orelse (Tag =:= 'cfg-rem')).

%% Apply one config entry to voter list vs.
% -spec apply_cfg_cmd(list(integer()), {atom(), string(), string(), string()}) -> list(integer()).
apply_cfg_cmd(Vs, Cmd) ->
    Tag = al_at(Cmd, 0),
    Nid = acr_raft_store:parse_node_id(al_at(Cmd, 1)),
    case (Nid < 0) of
        true -> Vs;
        false -> case (Tag =:= 'cfg-add') of
            true -> acr_raft_store:voters_add(Vs, Nid);
            false -> case (Tag =:= 'cfg-rem') of
                true -> acr_raft_store:voters_rem(Vs, Nid);
                false -> Vs
            end
        end
    end.

%% Count voters in vs whose match-index is at least idx (leader counts itself only if in vs).
% -spec count_replicated_voters(list(integer()), integer(), integer(), integer(), #{integer() => integer()}, integer()) -> integer().
count_replicated_voters(Vs, Idx, LeaderId, LeaderLast, MatchMap, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Acc;
        false ->
            Id = al_car(Vs),
            Mi = case (Id =:= LeaderId) of
                true -> LeaderLast;
                false -> al_map_get_or(MatchMap, Id, 0)
            end,
            count_replicated_voters(
                al_cdr(Vs),
                Idx,
                LeaderId,
                LeaderLast,
                MatchMap,
                case (Mi >= Idx) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Initialize leader next-index and match-index maps for every voter in vs.
% -spec init_leader_maps_voters(list(integer()), integer(), #{integer() => integer()}, #{integer() => integer()}) -> {#{integer() => integer()}, #{integer() => integer()}}.
init_leader_maps_voters(Vs, NextVal, Ni, Mi) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> al_cons(Ni, Mi);
        false ->
            init_leader_maps_voters(
                al_cdr(Vs),
                NextVal,
                al_put(Ni, al_car(Vs), NextVal),
                al_put(Mi, al_car(Vs), 0)
            )
    end.

%% Count votes granted by members of vs.
% -spec count_votes_voters(list(integer()), #{integer() => boolean()}, integer()) -> integer().
count_votes_voters(Vs, Votes, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Acc;
        false ->
            count_votes_voters(
                al_cdr(Vs),
                Votes,
                case al_truthy(al_map_get_or(Votes, al_car(Vs), nil)) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Count voters in vs (self included if in vs) that acknowledged a heartbeat round >= round.
% -spec count_acked_voters(list(integer()), integer(), #{integer() => integer()}, integer(), integer()) -> integer().
count_acked_voters(Vs, SelfId, Acked, Round, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Acc;
        false ->
            Id = al_car(Vs),
            count_acked_voters(
                al_cdr(Vs),
                SelfId,
                Acked,
                Round,
                case ((Id =:= SelfId) orelse (al_map_get_or(Acked, Id, 0) >= Round)) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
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

