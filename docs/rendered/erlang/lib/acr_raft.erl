% [Alien pure view (erlang) | 115 fns, 14 structs | 56 effectful]
% effects: spawn=3
-module(acr_raft).
-export([raft_majority/2, raft_log_up_to_date/4, raft_term_at/2, raft_log_length/1, raft_log_entries/1, raft_role_of/1, raft_make_node/8, raft_apply_committed/1, raft_request_vote/5, raft_handle_vote_reply/3, raft_client_append/2, raft_become_leader/2, raft_append_entries/6, raft_advance_commit/2, raft_handle_append_reply/6, raft_install_snapshot/5, raft_handle_snapshot_reply/6, raft_compact_log/1, raft_read_ready/1, raft_cluster_start/1, raft_kv_put/4, raft_kv_put_on/5, raft_kv_get/3, raft_kv_get_on/4, raft_kv_del/3, raft_kv_del_on/4, raft_kv_cas/5, raft_kv_cas_on/6, raft_partition/3, raft_heal/1, raft_kill_node/2, raft_restart_node/2, raft_set_chaos/4, raft_chaos_stats/1, raft_leader/1, raft_await_leader/2, raft_node_state/2, raft_snapshot/1, raft_cluster_stop/1]).
-export_type([raftcommand/0]).

%% A Raft log record carrying its originating term, absolute index, and state-machine command.
-record(raftlogentry, {term, index, cmd}).

%% Complete persistent and volatile state for one Raft replica. The log is an absolute-index
%% map holding entries in (snapshot-index, last-index], with the tail term cached for O(1) access.
-record(raftnodestate, {id, term, role, voted_for, log, last_index, last_term, commit_index, last_applied, snapshot_index, snapshot_term, snapshot_kv, kv, next_index, match_index, alive}).

%% Opaque handle to a running Raft transport router and its replica actors.
-record(raftcluster, {size, router}).

%% A leader-side client write waiting for its log index to commit in the recorded term.
-record(raftpendwrite, {term, reply_to, ref}).

%% A leader-side ReadIndex read waiting for a heartbeat quorum acknowledging round or later.
-record(raftpendread, {round, reply_to, ref, key}).

%% Actor-private runtime of one replica: Raft state plus votes, rounds, and pending client calls.
-record(raftnodert, {st, n, router, votes, leader_hint, round, acked, pend_w, pend_r, down, idle, ticker}).

%% Transport router state: replica pids, partition labels, liveness, discovery table, cached leader, and chaos.
-record(raftrouterst, {n, nodes, groups, alive, terms, roles, cached_leader, next_ref, drop_every, dup_every, reorder_every, counter, held_from, held_to, held, stat_fwd, stat_drop, stat_dup, stat_reord}).

%% Raft server role (section 5.1); a closed union so role dispatch is exhaustive and typo-proof.
%% -type raftrole() :: follower | candidate | leader.

%% Fixed-shape command tuple storing tag, key, expected/current value, and replacement value.
-type raftcommand() :: {atom(), string(), string(), string()}.

%% Typed result payload returned to a client for one correlated request reference.
%% -type raftresult() :: {resbool, boolean()} | {resval, string() | nil} | {resnotleader, integer()} | {resleader, integer()} | {resstate, raftnodestate() | nil} | {resstats, integer(), integer(), integer(), integer()}.

%% Reply messages delivered to client actors; every RaftReply carries its request reference.
%% -type raftreplymsg() :: {raftrefreply, integer()} | {raftreply, integer(), raftresult()}.

%% Raft peer-to-peer RPCs and replies; rounds let a leader confirm ReadIndex heartbeat quorums.
%% -type raftrpc() :: {rpcvotereq, integer(), integer(), integer()} | {rpcvoteresp, integer(), boolean()} | {rpcappendreq, integer(), integer(), integer(), list(raftlogentry()), integer(), integer()} | {rpcappendresp, integer(), boolean(), integer(), integer()} | {rpcsnapreq, integer(), integer(), integer(), #{string() => string()}, integer()} | {rpcsnapresp, integer(), boolean(), integer(), integer()}.

%% Client commands accepted by a leader replica.
%% -type raftclientreq() :: {clientwrite, raftcommand()} | {clientread, string()}.

%% Messages accepted by each autonomous replica actor.
%% -type raftnodemsg() :: {noderpc, integer(), raftrpc()} | {nodeclient, pid(), integer(), raftclientreq()} | {nodeinspect, pid(), integer()} | {nodecompact, pid(), integer()} | {nodetick} | {nodecrash} | {noderestart} | {nodestop}.

%% Messages accepted by a replica's private heartbeat ticker actor.
%% -type rafttickmsg() :: {tickstop}.

%% Messages accepted by the transport router (peer RPC forwarding, discovery, and test controls).
%% -type raftroutermsg() :: {routerattach, #{integer() => pid()}} | {routerrpc, integer(), integer(), raftrpc()} | {routerrole, integer(), integer(), raftrole()} | {routernewref, pid()} | {routerclient, pid(), integer(), integer(), raftclientreq()} | {routerinspect, pid(), integer(), integer()} | {routerleader, pid(), integer()} | {routerpartition, pid(), integer(), list(integer()), list(integer())} | {routerheal, pid(), integer()} | {routeralive, pid(), integer(), integer(), boolean()} | {routersnapshot, pid(), integer()} | {routerchaos, pid(), integer(), integer(), integer(), integer()} | {routerstats, pid(), integer()} | {routerstop, pid(), integer()}.

% module acr_raft

make_raftlogentry(Term, Index, Cmd) -> #raftlogentry{term = Term, index = Index, cmd = Cmd}.
raftlogentry_p(X) -> is_record(X, raftlogentry).
raftlogentry_term(#raftlogentry{term = Val}) -> Val.
raftlogentry_with_term(Rec, Val) -> Rec#raftlogentry{term = Val}.
raftlogentry_index(#raftlogentry{index = Val}) -> Val.
raftlogentry_with_index(Rec, Val) -> Rec#raftlogentry{index = Val}.
raftlogentry_cmd(#raftlogentry{cmd = Val}) -> Val.
raftlogentry_with_cmd(Rec, Val) -> Rec#raftlogentry{cmd = Val}.

make_raftnodestate(Id, Term, Role, VotedFor, Log, LastIndex, LastTerm, CommitIndex, LastApplied, SnapshotIndex, SnapshotTerm, SnapshotKv, Kv, NextIndex, MatchIndex, Alive) -> #raftnodestate{id = Id, term = Term, role = Role, voted_for = VotedFor, log = Log, last_index = LastIndex, last_term = LastTerm, commit_index = CommitIndex, last_applied = LastApplied, snapshot_index = SnapshotIndex, snapshot_term = SnapshotTerm, snapshot_kv = SnapshotKv, kv = Kv, next_index = NextIndex, match_index = MatchIndex, alive = Alive}.
raftnodestate_p(X) -> is_record(X, raftnodestate).
raftnodestate_id(#raftnodestate{id = Val}) -> Val.
raftnodestate_with_id(Rec, Val) -> Rec#raftnodestate{id = Val}.
raftnodestate_term(#raftnodestate{term = Val}) -> Val.
raftnodestate_with_term(Rec, Val) -> Rec#raftnodestate{term = Val}.
raftnodestate_role(#raftnodestate{role = Val}) -> Val.
raftnodestate_with_role(Rec, Val) -> Rec#raftnodestate{role = Val}.
raftnodestate_voted_for(#raftnodestate{voted_for = Val}) -> Val.
raftnodestate_with_voted_for(Rec, Val) -> Rec#raftnodestate{voted_for = Val}.
raftnodestate_log(#raftnodestate{log = Val}) -> Val.
raftnodestate_with_log(Rec, Val) -> Rec#raftnodestate{log = Val}.
raftnodestate_last_index(#raftnodestate{last_index = Val}) -> Val.
raftnodestate_with_last_index(Rec, Val) -> Rec#raftnodestate{last_index = Val}.
raftnodestate_last_term(#raftnodestate{last_term = Val}) -> Val.
raftnodestate_with_last_term(Rec, Val) -> Rec#raftnodestate{last_term = Val}.
raftnodestate_commit_index(#raftnodestate{commit_index = Val}) -> Val.
raftnodestate_with_commit_index(Rec, Val) -> Rec#raftnodestate{commit_index = Val}.
raftnodestate_last_applied(#raftnodestate{last_applied = Val}) -> Val.
raftnodestate_with_last_applied(Rec, Val) -> Rec#raftnodestate{last_applied = Val}.
raftnodestate_snapshot_index(#raftnodestate{snapshot_index = Val}) -> Val.
raftnodestate_with_snapshot_index(Rec, Val) -> Rec#raftnodestate{snapshot_index = Val}.
raftnodestate_snapshot_term(#raftnodestate{snapshot_term = Val}) -> Val.
raftnodestate_with_snapshot_term(Rec, Val) -> Rec#raftnodestate{snapshot_term = Val}.
raftnodestate_snapshot_kv(#raftnodestate{snapshot_kv = Val}) -> Val.
raftnodestate_with_snapshot_kv(Rec, Val) -> Rec#raftnodestate{snapshot_kv = Val}.
raftnodestate_kv(#raftnodestate{kv = Val}) -> Val.
raftnodestate_with_kv(Rec, Val) -> Rec#raftnodestate{kv = Val}.
raftnodestate_next_index(#raftnodestate{next_index = Val}) -> Val.
raftnodestate_with_next_index(Rec, Val) -> Rec#raftnodestate{next_index = Val}.
raftnodestate_match_index(#raftnodestate{match_index = Val}) -> Val.
raftnodestate_with_match_index(Rec, Val) -> Rec#raftnodestate{match_index = Val}.
raftnodestate_alive(#raftnodestate{alive = Val}) -> Val.
raftnodestate_with_alive(Rec, Val) -> Rec#raftnodestate{alive = Val}.

make_raftcluster(Size, Router) -> #raftcluster{size = Size, router = Router}.
raftcluster_p(X) -> is_record(X, raftcluster).
raftcluster_size(#raftcluster{size = Val}) -> Val.
raftcluster_with_size(Rec, Val) -> Rec#raftcluster{size = Val}.
raftcluster_router(#raftcluster{router = Val}) -> Val.
raftcluster_with_router(Rec, Val) -> Rec#raftcluster{router = Val}.

make_raftpendwrite(Term, ReplyTo, Ref) -> #raftpendwrite{term = Term, reply_to = ReplyTo, ref = Ref}.
raftpendwrite_p(X) -> is_record(X, raftpendwrite).
raftpendwrite_term(#raftpendwrite{term = Val}) -> Val.
raftpendwrite_with_term(Rec, Val) -> Rec#raftpendwrite{term = Val}.
raftpendwrite_reply_to(#raftpendwrite{reply_to = Val}) -> Val.
raftpendwrite_with_reply_to(Rec, Val) -> Rec#raftpendwrite{reply_to = Val}.
raftpendwrite_ref(#raftpendwrite{ref = Val}) -> Val.
raftpendwrite_with_ref(Rec, Val) -> Rec#raftpendwrite{ref = Val}.

make_raftpendread(Round, ReplyTo, Ref, Key) -> #raftpendread{round = Round, reply_to = ReplyTo, ref = Ref, key = Key}.
raftpendread_p(X) -> is_record(X, raftpendread).
raftpendread_round(#raftpendread{round = Val}) -> Val.
raftpendread_with_round(Rec, Val) -> Rec#raftpendread{round = Val}.
raftpendread_reply_to(#raftpendread{reply_to = Val}) -> Val.
raftpendread_with_reply_to(Rec, Val) -> Rec#raftpendread{reply_to = Val}.
raftpendread_ref(#raftpendread{ref = Val}) -> Val.
raftpendread_with_ref(Rec, Val) -> Rec#raftpendread{ref = Val}.
raftpendread_key(#raftpendread{key = Val}) -> Val.
raftpendread_with_key(Rec, Val) -> Rec#raftpendread{key = Val}.

make_raftnodert(St, N, Router, Votes, LeaderHint, Round, Acked, PendW, PendR, Down, Idle, Ticker) -> #raftnodert{st = St, n = N, router = Router, votes = Votes, leader_hint = LeaderHint, round = Round, acked = Acked, pend_w = PendW, pend_r = PendR, down = Down, idle = Idle, ticker = Ticker}.
raftnodert_p(X) -> is_record(X, raftnodert).
raftnodert_st(#raftnodert{st = Val}) -> Val.
raftnodert_with_st(Rec, Val) -> Rec#raftnodert{st = Val}.
raftnodert_n(#raftnodert{n = Val}) -> Val.
raftnodert_with_n(Rec, Val) -> Rec#raftnodert{n = Val}.
raftnodert_router(#raftnodert{router = Val}) -> Val.
raftnodert_with_router(Rec, Val) -> Rec#raftnodert{router = Val}.
raftnodert_votes(#raftnodert{votes = Val}) -> Val.
raftnodert_with_votes(Rec, Val) -> Rec#raftnodert{votes = Val}.
raftnodert_leader_hint(#raftnodert{leader_hint = Val}) -> Val.
raftnodert_with_leader_hint(Rec, Val) -> Rec#raftnodert{leader_hint = Val}.
raftnodert_round(#raftnodert{round = Val}) -> Val.
raftnodert_with_round(Rec, Val) -> Rec#raftnodert{round = Val}.
raftnodert_acked(#raftnodert{acked = Val}) -> Val.
raftnodert_with_acked(Rec, Val) -> Rec#raftnodert{acked = Val}.
raftnodert_pend_w(#raftnodert{pend_w = Val}) -> Val.
raftnodert_with_pend_w(Rec, Val) -> Rec#raftnodert{pend_w = Val}.
raftnodert_pend_r(#raftnodert{pend_r = Val}) -> Val.
raftnodert_with_pend_r(Rec, Val) -> Rec#raftnodert{pend_r = Val}.
raftnodert_down(#raftnodert{down = Val}) -> Val.
raftnodert_with_down(Rec, Val) -> Rec#raftnodert{down = Val}.
raftnodert_idle(#raftnodert{idle = Val}) -> Val.
raftnodert_with_idle(Rec, Val) -> Rec#raftnodert{idle = Val}.
raftnodert_ticker(#raftnodert{ticker = Val}) -> Val.
raftnodert_with_ticker(Rec, Val) -> Rec#raftnodert{ticker = Val}.

make_raftrouterst(N, Nodes, Groups, Alive, Terms, Roles, CachedLeader, NextRef, DropEvery, DupEvery, ReorderEvery, Counter, HeldFrom, HeldTo, Held, StatFwd, StatDrop, StatDup, StatReord) -> #raftrouterst{n = N, nodes = Nodes, groups = Groups, alive = Alive, terms = Terms, roles = Roles, cached_leader = CachedLeader, next_ref = NextRef, drop_every = DropEvery, dup_every = DupEvery, reorder_every = ReorderEvery, counter = Counter, held_from = HeldFrom, held_to = HeldTo, held = Held, stat_fwd = StatFwd, stat_drop = StatDrop, stat_dup = StatDup, stat_reord = StatReord}.
raftrouterst_p(X) -> is_record(X, raftrouterst).
raftrouterst_n(#raftrouterst{n = Val}) -> Val.
raftrouterst_with_n(Rec, Val) -> Rec#raftrouterst{n = Val}.
raftrouterst_nodes(#raftrouterst{nodes = Val}) -> Val.
raftrouterst_with_nodes(Rec, Val) -> Rec#raftrouterst{nodes = Val}.
raftrouterst_groups(#raftrouterst{groups = Val}) -> Val.
raftrouterst_with_groups(Rec, Val) -> Rec#raftrouterst{groups = Val}.
raftrouterst_alive(#raftrouterst{alive = Val}) -> Val.
raftrouterst_with_alive(Rec, Val) -> Rec#raftrouterst{alive = Val}.
raftrouterst_terms(#raftrouterst{terms = Val}) -> Val.
raftrouterst_with_terms(Rec, Val) -> Rec#raftrouterst{terms = Val}.
raftrouterst_roles(#raftrouterst{roles = Val}) -> Val.
raftrouterst_with_roles(Rec, Val) -> Rec#raftrouterst{roles = Val}.
raftrouterst_cached_leader(#raftrouterst{cached_leader = Val}) -> Val.
raftrouterst_with_cached_leader(Rec, Val) -> Rec#raftrouterst{cached_leader = Val}.
raftrouterst_next_ref(#raftrouterst{next_ref = Val}) -> Val.
raftrouterst_with_next_ref(Rec, Val) -> Rec#raftrouterst{next_ref = Val}.
raftrouterst_drop_every(#raftrouterst{drop_every = Val}) -> Val.
raftrouterst_with_drop_every(Rec, Val) -> Rec#raftrouterst{drop_every = Val}.
raftrouterst_dup_every(#raftrouterst{dup_every = Val}) -> Val.
raftrouterst_with_dup_every(Rec, Val) -> Rec#raftrouterst{dup_every = Val}.
raftrouterst_reorder_every(#raftrouterst{reorder_every = Val}) -> Val.
raftrouterst_with_reorder_every(Rec, Val) -> Rec#raftrouterst{reorder_every = Val}.
raftrouterst_counter(#raftrouterst{counter = Val}) -> Val.
raftrouterst_with_counter(Rec, Val) -> Rec#raftrouterst{counter = Val}.
raftrouterst_held_from(#raftrouterst{held_from = Val}) -> Val.
raftrouterst_with_held_from(Rec, Val) -> Rec#raftrouterst{held_from = Val}.
raftrouterst_held_to(#raftrouterst{held_to = Val}) -> Val.
raftrouterst_with_held_to(Rec, Val) -> Rec#raftrouterst{held_to = Val}.
raftrouterst_held(#raftrouterst{held = Val}) -> Val.
raftrouterst_with_held(Rec, Val) -> Rec#raftrouterst{held = Val}.
raftrouterst_stat_fwd(#raftrouterst{stat_fwd = Val}) -> Val.
raftrouterst_with_stat_fwd(Rec, Val) -> Rec#raftrouterst{stat_fwd = Val}.
raftrouterst_stat_drop(#raftrouterst{stat_drop = Val}) -> Val.
raftrouterst_with_stat_drop(Rec, Val) -> Rec#raftrouterst{stat_drop = Val}.
raftrouterst_stat_dup(#raftrouterst{stat_dup = Val}) -> Val.
raftrouterst_with_stat_dup(Rec, Val) -> Rec#raftrouterst{stat_dup = Val}.
raftrouterst_stat_reord(#raftrouterst{stat_reord = Val}) -> Val.
raftrouterst_with_stat_reord(Rec, Val) -> Rec#raftrouterst{stat_reord = Val}.

%% Thread a struct through a sequence of (setter-fn value) updates in left-to-right order.
% @macro
set_st(St, Updates) ->
    Go = fun(Self, Acc, Us) -> case (Us =:= nil orelse Us =:= []) of
            true -> Acc;
            false -> Self(Self, [al_car(al_car(Us)), Acc, al_car(al_cdr(al_car(Us)))], al_cdr(Us))
        end end,
    Go(Go, St, Updates).

%% Emit a correlated router control RPC allocating ref via new-ref and awaiting reply up to 2000 ms.
% @macro
rcall(Cluster, MsgCtor, Args) ->
    [
        'let',
        [['__ref', ['new-ref', Cluster]]],
        ['router-call', Cluster, '__ref', [MsgCtor | [[self] | al_cons('__ref', Args)]], 2000]
    ].

%% Emit a correlated router RPC and extract one RaftResult variant, returning default on nil or mismatch.
% @macro
rcall_as(Cluster, MsgCtor, Args, Default, Pat, Expr) ->
    [
        'let',
        [['__res', [rcall | [Cluster | al_cons(MsgCtor, Args)]]]],
        ['if', [null, '__res'], Default, [match, '__res', [Pat, Expr], ['_', Default]]]
    ].

%% Logical clock period in milliseconds: one heartbeat per tick on leaders.
% local
% -spec tick_ms() -> integer().
tick_ms() ->
    25.

%% Maximum number of entries shipped in one AppendEntries RPC.
% local
% -spec max_batch() -> integer().
max_batch() ->
    128.

%% Applied entries retained past the snapshot before automatic compaction triggers.
% local
% -spec compact_threshold() -> integer().
compact_threshold() ->
    256.

%% Staggered election timeout in ticks without leader contact (6..6+2(n-1)), varying per term
%% so replicas rarely split votes.
% local
% -spec election_ticks(raftnodestate(), integer()) -> integer().
election_ticks(St, N) ->
    Slots = case (N > 0) of
        true -> N;
        false -> 1
    end,
    al_wrap((6 + al_wrap((2 * al_mod(al_wrap((raftnodestate_id(St) + al_wrap((3 * raftnodestate_term(St))))), Slots))))).

%% Return true when votes form a strict majority of total replicas.
% -spec raft_majority(integer(), integer()) -> boolean().
raft_majority(Votes, Total) ->
    ((Total > 0) andalso (al_wrap((Votes * 2)) > Total)).

%% Compare candidate and voter log tails using Raft's term-first ordering.
% -spec raft_log_up_to_date(integer(), integer(), integer(), integer()) -> boolean().
raft_log_up_to_date(CandidateTerm, CandidateIndex, VoterTerm, VoterIndex) ->
    ((CandidateTerm > VoterTerm) orelse
        ((CandidateTerm =:= VoterTerm) andalso (CandidateIndex >= VoterIndex))).

%% Return the term at an absolute index honoring the snapshot boundary, or -1 when absent.
% -spec raft_term_at(raftnodestate(), integer()) -> integer().
raft_term_at(St, Index) ->
    Snap = raftnodestate_snapshot_index(St),
    case (Index < Snap) of
        true -> -1;
        false -> case (Index =:= Snap) of
            true -> raftnodestate_snapshot_term(St);
            false -> case (Index > raftnodestate_last_index(St)) of
                true -> -1;
                false -> case (Index =:= raftnodestate_last_index(St)) of
                    true -> raftnodestate_last_term(St);
                    false -> M = raftnodestate_log(St),
                    case maps:is_key(Index, M) of
                        true -> raftlogentry_term(maps:get(Index, M, nil));
                        false -> -1
                    end
                end
            end
        end
    end.

%% Count entries retained after the snapshot boundary.
% -spec raft_log_length(raftnodestate()) -> integer().
raft_log_length(St) ->
    al_wrap((raftnodestate_last_index(St) - raftnodestate_snapshot_index(St))).

%% Collect retained entries with indices in [from, to] into a chronological list.
% local
% -spec log_range(#{integer() => raftlogentry()}, integer(), integer(), list(raftlogentry())) -> list(raftlogentry()).
log_range(M, From, To, Acc) ->
    case (To < From) of
        true -> Acc;
        false ->
            log_range(
                M,
                From,
                al_wrap((To - 1)),
                case maps:is_key(To, M) of
                    true -> al_cons(maps:get(To, M, nil), Acc);
                    false -> Acc
                end
            )
    end.

%% Return every retained entry of a replica as a chronological list (tests and inspection).
% -spec raft_log_entries(raftnodestate()) -> list(raftlogentry()).
raft_log_entries(St) ->
    log_range(
        raftnodestate_log(St),
        al_wrap((raftnodestate_snapshot_index(St) + 1)),
        raftnodestate_last_index(St),
        nil
    ).

%% Copy retained entries in [from, to] into a fresh indexed map (faster than dropping a large prefix).
% local
% -spec log_copy_range(#{integer() => raftlogentry()}, integer(), integer(), #{integer() => raftlogentry()}) -> #{integer() => raftlogentry()}.
log_copy_range(Src, From, To, Acc) ->
    case (From > To) of
        true -> Acc;
        false ->
            log_copy_range(
                Src,
                al_wrap((From + 1)),
                To,
                case maps:is_key(From, Src) of
                    true -> al_put(Acc, From, maps:get(From, Src, nil));
                    false -> Acc
                end
            )
    end.

%% Remove every entry with index in [from, to] from the indexed log.
% local
% -spec log_drop_range(#{integer() => raftlogentry()}, integer(), integer()) -> #{integer() => raftlogentry()}.
log_drop_range(M, From, To) ->
    case (From > To) of
        true -> M;
        false ->
            log_drop_range(
                case maps:is_key(From, M) of
                    true -> maps:remove(From, M);
                    false -> M
                end,
                al_wrap((From + 1)),
                To
            )
    end.

%% Append one entry at last-index + 1 in O(log n), updating the cached tail index and term.
% local
% -spec st_append(raftnodestate(), raftlogentry()) -> raftnodestate().
st_append(St, E) ->
    set_st(
        St,
        [raftnodestate_with_log(al_put(raftnodestate_log(St), raftlogentry_index(E), E)), raftnodestate_with_last_index(raftlogentry_index(E)), raftnodestate_with_last_term(raftlogentry_term(E))]
    ).

%% Drop every entry after keep-index (conflict truncation), recomputing the cached tail.
% local
% -spec st_truncate_after(raftnodestate(), integer()) -> raftnodestate().
st_truncate_after(St, KeepIndex) ->
    KeepTerm = raft_term_at(St, KeepIndex),
    set_st(
        St,
        [raftnodestate_with_log(log_drop_range(raftnodestate_log(St), al_wrap((KeepIndex + 1)), raftnodestate_last_index(St))), raftnodestate_with_last_index(KeepIndex), raftnodestate_with_last_term(KeepTerm)]
    ).

%% Insert chronological entries into an indexed log map.
% local
% -spec log_index_list(list(raftlogentry()), #{integer() => raftlogentry()}) -> #{integer() => raftlogentry()}.
log_index_list(Entries, Acc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Acc;
        false -> log_index_list(al_cdr(Entries), al_put(Acc, raftlogentry_index(al_car(Entries)), al_car(Entries)))
    end.

%% Return the last entry of a chronological list, or nil when empty.
% local
% -spec list_last_entry(list(raftlogentry())) -> raftlogentry() | nil.
list_last_entry(Entries) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Entries)) of
            true -> al_car(Entries);
            false -> list_last_entry(al_cdr(Entries))
        end
    end.

%% Narrow a caller-supplied role symbol into RaftRole (e.g. before make-raftnodestate), aborting on an
%% unknown role.
% -spec raft_role_of(atom()) -> raftrole().
raft_role_of(Role) ->
    case Role of
        follower -> follower;
        candidate -> candidate;
        leader -> leader;
        _ -> error(("raft: unknown role: " ++ al_str(Role)))
    end.

%% Build a replica from a chronological entry list (unit tests); kv is rebuilt by applying commits.
%% role stays a plain sym for existing callers and is narrowed (unknown roles abort) here.
% -spec raft_make_node(integer(), integer(), atom(), integer() | nil, list(raftlogentry()), integer(), integer(), integer()) -> raftnodestate().
raft_make_node(Id, Term, Role0, VotedFor, Entries, CommitIndex, SnapIdx, SnapTerm) ->
    Role = raft_role_of(Role0),
    Last = list_last_entry(Entries),
    LastIndex = case (Last =:= nil orelse Last =:= []) of
        true -> SnapIdx;
        false -> raftlogentry_index(Last)
    end,
    LastTerm = case (Last =:= nil orelse Last =:= []) of
        true -> SnapTerm;
        false -> raftlogentry_term(Last)
    end,
    make_raftnodestate(
        Id,
        Term,
        Role,
        VotedFor,
        log_index_list(Entries, #{}),
        LastIndex,
        LastTerm,
        CommitIndex,
        SnapIdx,
        SnapIdx,
        SnapTerm,
        #{},
        #{},
        #{},
        #{},
        true
    ).

%% Update term, step down to follower, and clear voted-for when rpc-term exceeds current term.
% local
% -spec step_down_if_higher(raftnodestate(), integer()) -> raftnodestate().
step_down_if_higher(St, RpcTerm) ->
    case (RpcTerm > raftnodestate_term(St)) of
        true ->
            set_st(
                St,
                [raftnodestate_with_term(RpcTerm), raftnodestate_with_role(follower), raftnodestate_with_voted_for(nil)]
            );
        false -> St
    end.

%% Transition a replica to follower in its current term without clearing voted-for.
% local
% -spec become_follower(raftnodestate()) -> raftnodestate().
become_follower(St) ->
    case (raftnodestate_role(St) =:= follower) of
        true -> St;
        false -> raftnodestate_with_role(St, follower)
    end.

%% Apply one replicated key/value command atomically, returning updated map and CAS status.
% local
% -spec apply_command_res(#{string() => string()}, raftcommand()) -> {#{string() => string()}, boolean()}.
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

%% Apply entries in (last-applied, commit-index] one at a time, collecting (index . result) pairs.
% local
% -spec apply_collect(raftnodestate(), list({integer(), boolean()})) -> {raftnodestate(), list({integer(), boolean()})}.
apply_collect(St, Results) ->
    Idx = al_wrap((raftnodestate_last_applied(St) + 1)),
    M = raftnodestate_log(St),
    case ((Idx > raftnodestate_commit_index(St)) orelse (not maps:is_key(Idx, M))) of
        true -> al_cons(St, Results);
        false ->
            Res = apply_command_res(raftnodestate_kv(St), raftlogentry_cmd(maps:get(Idx, M, nil))),
            apply_collect(
                raftnodestate_with_last_applied(raftnodestate_with_kv(St, al_car(Res)), Idx),
                al_cons(al_cons(Idx, al_cdr(Res)), Results)
            )
    end.

%% Advance last-applied up to commit-index, applying newly committed entries to kv.
% -spec raft_apply_committed(raftnodestate()) -> raftnodestate().
raft_apply_committed(St) ->
    al_car(apply_collect(St, nil)).

%% Evaluate RequestVote without effects, enforcing term, single-vote, and log freshness rules.
% -spec raft_request_vote(raftnodestate(), integer(), integer(), integer(), integer()) -> {raftnodestate(), boolean()}.
raft_request_vote(St, Candidate, Term, LastTerm, LastIndex) ->
    case (Term < raftnodestate_term(St)) of
        true -> [St];
        false ->
            St1 = step_down_if_higher(St, Term),
            Vf = raftnodestate_voted_for(St1),
            VoteOk = ((Vf =:= nil orelse Vf =:= []) orelse (Vf =:= Candidate)),
            LogOk = raft_log_up_to_date(
                LastTerm,
                LastIndex,
                raftnodestate_last_term(St1),
                raftnodestate_last_index(St1)
            ),
            Grant = case al_truthy(VoteOk) of true -> LogOk; false -> nil end,
            case al_truthy(Grant) of
                true ->
                    Voted = raftnodestate_with_voted_for(St1, Candidate),
                    al_cons(case (Candidate =:= raftnodestate_id(St1)) of
    true -> Voted;
    false -> become_follower(Voted)
end, true);
                false -> [St1]
            end
    end.

%% Process RequestVoteReply: step down on higher term, else report whether the vote counts now.
% -spec raft_handle_vote_reply(raftnodestate(), integer(), boolean()) -> {raftnodestate(), boolean()}.
raft_handle_vote_reply(St, ReplyTerm, Granted) ->
    case (ReplyTerm > raftnodestate_term(St)) of
        true -> [step_down_if_higher(St, ReplyTerm)];
        false ->
            al_cons(St, case al_truthy(Granted) of
    true ->
        ((raftnodestate_role(St) =:= candidate) andalso (ReplyTerm =:= raftnodestate_term(St)));
    false -> nil
end)
    end.

%% Initialize leader next-index and match-index maps for all peers.
% local
% -spec init_leader_maps(integer(), integer(), integer(), #{integer() => integer()}, #{integer() => integer()}) -> {#{integer() => integer()}, #{integer() => integer()}}.
init_leader_maps(Id, N, NextVal, Ni, Mi) ->
    case (Id >= N) of
        true -> al_cons(Ni, Mi);
        false -> init_leader_maps(al_wrap((Id + 1)), N, NextVal, al_put(Ni, Id, NextVal), al_put(Mi, Id, 0))
    end.

%% Append a client command at last-index + 1 in the leader's current term (O(log n)).
% -spec raft_client_append(raftnodestate(), raftcommand()) -> raftnodestate().
raft_client_append(St, Cmd) ->
    Idx = al_wrap((raftnodestate_last_index(St) + 1)),
    Id = raftnodestate_id(St),
    St1 = st_append(St, make_raftlogentry(raftnodestate_term(St), Idx, Cmd)),
    raftnodestate_with_match_index(
        raftnodestate_with_next_index(St1, al_put(raftnodestate_next_index(St1), Id, al_wrap((Idx + 1)))),
        al_put(raftnodestate_match_index(St1), Id, Idx)
    ).

%% Promote a candidate: reset peer progress and append the current-term no-op entry so the
%% new leader commits an entry of its own term (Raft section 8; required by ReadIndex).
% -spec raft_become_leader(raftnodestate(), integer()) -> raftnodestate().
raft_become_leader(St, N) ->
    Maps = init_leader_maps(0, N, al_wrap((raftnodestate_last_index(St) + 1)), #{}, #{}),
    St1 = raftnodestate_with_match_index(
        raftnodestate_with_next_index(raftnodestate_with_role(St, leader), al_car(Maps)),
        al_cdr(Maps)
    ),
    raft_client_append(St1, al_vec([noop, "", "", ""])).

%% Single-pass contiguity check + conflict-only merge + entry count; returns (cons merged last-new)
%% or nil if entries are non-contiguous, open a gap, or conflict with a committed/snapshot index.
% local
% -spec merge_contiguous(raftnodestate(), list(raftlogentry()), integer()) -> {raftnodestate(), integer()} | nil.
merge_contiguous(St, Entries, ExpectedIndex) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> al_cons(St, al_wrap((ExpectedIndex - 1)));
        false ->
            E = al_car(Entries),
            I = raftlogentry_index(E),
            case (not (I =:= ExpectedIndex)) of
                true -> nil;
                false ->
                    Snap = raftnodestate_snapshot_index(St),
                    Last = raftnodestate_last_index(St),
                    NextExp = al_wrap((ExpectedIndex + 1)),
                    case (I < Snap) of
                        true -> merge_contiguous(St, al_cdr(Entries), NextExp);
                        false -> case (I =:= Snap) of
                            true -> case (raftlogentry_term(E) =:= raftnodestate_snapshot_term(St)) of
                                true -> merge_contiguous(St, al_cdr(Entries), NextExp);
                                false -> nil
                            end;
                            false -> case (I > al_wrap((Last + 1))) of
                                true -> nil;
                                false -> case (I =:= al_wrap((Last + 1))) of
                                    true -> merge_contiguous(st_append(St, E), al_cdr(Entries), NextExp);
                                    false -> case (raft_term_at(St, I) =:= raftlogentry_term(E)) of
                                        true -> merge_contiguous(St, al_cdr(Entries), NextExp);
                                        false -> case (I =< raftnodestate_commit_index(St)) of
                                            true -> nil;
                                            false -> merge_contiguous(st_append(st_truncate_after(St, al_wrap((I - 1))), E), al_cdr(Entries), NextExp)
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Evaluate AppendEntries: term monotonicity, prev-index/prev-term match, conflict-only
%% truncation, and a monotonic commit-index bounded by the last new entry, then apply.
% -spec raft_append_entries(raftnodestate(), integer(), integer(), integer(), list(raftlogentry()), integer()) -> {raftnodestate(), boolean()}.
raft_append_entries(St, Term, PrevIndex, PrevTerm, Entries, LeaderCommit) ->
    case (Term < raftnodestate_term(St)) of
        true -> [St];
        false ->
            St1 = become_follower(step_down_if_higher(St, Term)),
            case (PrevIndex < 0) of
                true -> [St1];
                false -> case ((PrevIndex >= raftnodestate_snapshot_index(St1)) andalso
                    (not (raft_term_at(St1, PrevIndex) =:= PrevTerm))) of
                    true -> [St1];
                    false -> case (Entries =:= nil orelse Entries =:= []) of
                        true -> OldCommit = raftnodestate_commit_index(St1),
                        Cand = case (LeaderCommit < PrevIndex) of
                            true -> LeaderCommit;
                            false -> PrevIndex
                        end,
                        NewCommit = case (Cand > OldCommit) of
                            true -> Cand;
                            false -> OldCommit
                        end,
                        case (NewCommit > OldCommit) of
                            true -> al_cons(raft_apply_committed(raftnodestate_with_commit_index(St1, NewCommit)), true);
                            false ->
                                al_cons(case (OldCommit > raftnodestate_last_applied(St1)) of
    true -> raft_apply_committed(St1);
    false -> St1
end, true)
                        end;
                        false -> Res = merge_contiguous(St1, Entries, al_wrap((PrevIndex + 1))),
                        case (Res =:= nil orelse Res =:= []) of
                            true -> [St1];
                            false ->
                                Merged = al_car(Res),
                                LastNew = al_cdr(Res),
                                OldCommit_1 = raftnodestate_commit_index(Merged),
                                Cand_1 = case (LeaderCommit < LastNew) of
                                    true -> LeaderCommit;
                                    false -> LastNew
                                end,
                                NewCommit_1 = case (Cand_1 > OldCommit_1) of
                                    true -> Cand_1;
                                    false -> OldCommit_1
                                end,
                                St2 = case (NewCommit_1 > OldCommit_1) of
                                    true -> raftnodestate_with_commit_index(Merged, NewCommit_1);
                                    false -> Merged
                                end,
                                al_cons(case (NewCommit_1 > raftnodestate_last_applied(St2)) of
    true -> raft_apply_committed(St2);
    false -> St2
end, true)
                        end
                    end
                end
            end
    end.

%% Count replicas in [0, n) whose match-index is at least idx (the leader counts its tail).
% local
% -spec count_replicated(integer(), integer(), integer(), integer(), integer(), #{integer() => integer()}, integer()) -> integer().
count_replicated(Id, N, Idx, LeaderId, LeaderLast, MatchMap, Acc) ->
    case (Id >= N) of
        true -> Acc;
        false ->
            Mi = case (Id =:= LeaderId) of
                true -> LeaderLast;
                false -> al_map_get_or(MatchMap, Id, 0)
            end,
            count_replicated(
                al_wrap((Id + 1)),
                N,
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

%% Scan current-term entries downward from start-idx for the highest majority-replicated index
%% (Figure 8); entries from older terms are never committed by counting replicas.
% local
% -spec find_figure8_commit(raftnodestate(), integer(), integer(), integer(), integer()) -> integer().
find_figure8_commit(St, N, CurTerm, CurCommit, Idx) ->
    case (Idx =< CurCommit) of
        true -> CurCommit;
        false -> case (not (raft_term_at(St, Idx) =:= CurTerm)) of
            true -> CurCommit;
            false -> case al_truthy(raft_majority(
                count_replicated(
                    0,
                    N,
                    Idx,
                    raftnodestate_id(St),
                    raftnodestate_last_index(St),
                    raftnodestate_match_index(St),
                    0
                ),
                N
            )) of
                true -> Idx;
                false -> find_figure8_commit(St, N, CurTerm, CurCommit, al_wrap((Idx - 1)))
            end
        end
    end.

%% Raise a leader's commit-index under Figure 8 scanning downward from start-idx.
% local
% -spec advance_commit_from(raftnodestate(), integer(), integer()) -> raftnodestate().
advance_commit_from(St, N, StartIdx) ->
    CurCommit = raftnodestate_commit_index(St),
    case ((not (raftnodestate_role(St) =:= leader)) orelse (StartIdx =< CurCommit)) of
        true -> St;
        false ->
            Best = find_figure8_commit(St, N, raftnodestate_term(St), CurCommit, StartIdx),
            case (Best > CurCommit) of
                true -> raftnodestate_with_commit_index(St, Best);
                false -> St
            end
    end.

%% Raise a leader's commit-index under the Figure 8 rule without applying entries.
% local
% -spec advance_commit_index(raftnodestate(), integer()) -> raftnodestate().
advance_commit_index(St, N) ->
    advance_commit_from(St, N, raftnodestate_last_index(St)).

%% Advance leader commit-index strictly under Raft's Figure 8 rule and apply committed entries.
% -spec raft_advance_commit(raftnodestate(), integer()) -> raftnodestate().
raft_advance_commit(St, N) ->
    raft_apply_committed(advance_commit_index(St, N)).

%% AppendEntriesReply core: step down on higher term, raise match-index monotonically, back off
%% next-index on rejection (match-idx then carries the follower's last-index hint), commit.
% local
% -spec append_reply_core(raftnodestate(), integer(), integer(), boolean(), integer(), integer()) -> raftnodestate().
append_reply_core(St, Peer, ReplyTerm, Success, MatchIdx, N) ->
    case (ReplyTerm > raftnodestate_term(St)) of
        true -> step_down_if_higher(St, ReplyTerm);
        false -> case ((not (raftnodestate_role(St) =:= leader)) orelse (ReplyTerm < raftnodestate_term(St))) of
            true -> St;
            false -> case al_truthy(Success) of
                true -> OldMatch = al_map_get_or(raftnodestate_match_index(St), Peer, 0),
                NewMatch = case (MatchIdx > OldMatch) of
                    true -> MatchIdx;
                    false -> OldMatch
                end,
                Capped = case (NewMatch > raftnodestate_last_index(St)) of
                    true -> raftnodestate_last_index(St);
                    false -> NewMatch
                end,
                St1 = raftnodestate_with_match_index(
                    raftnodestate_with_next_index(St, al_put(raftnodestate_next_index(St), Peer, al_wrap((Capped + 1)))),
                    al_put(raftnodestate_match_index(St), Peer, Capped)
                ),
                case ((Capped > OldMatch) andalso (Capped > raftnodestate_commit_index(St1))) of
                    true -> advance_commit_from(St1, N, Capped);
                    false -> St1
                end;
                false -> OldNext = al_map_get_or(raftnodestate_next_index(St), Peer, al_wrap((raftnodestate_last_index(St) + 1))),
                Floor = al_wrap((al_map_get_or(raftnodestate_match_index(St), Peer, 0) + 1)),
                Hinted = al_wrap((MatchIdx + 1)),
                Dec = case (Hinted < al_wrap((OldNext - 1))) of
                    true -> Hinted;
                    false -> al_wrap((OldNext - 1))
                end,
                Next = case (Dec > Floor) of
                    true -> Dec;
                    false -> Floor
                end,
                raftnodestate_with_next_index(
                    St,
                    al_put(raftnodestate_next_index(St), Peer, case (Next > 1) of
                        true -> Next;
                        false -> 1
                    end)
                )
            end
        end
    end.

%% Handle AppendEntriesReply on a leader and apply any newly committed entries.
% -spec raft_handle_append_reply(raftnodestate(), integer(), integer(), boolean(), integer(), integer()) -> raftnodestate().
raft_handle_append_reply(St, Peer, ReplyTerm, Success, MatchIdx, ClusterSize) ->
    raft_apply_committed(append_reply_core(St, Peer, ReplyTerm, Success, MatchIdx, ClusterSize)).

%% Evaluate InstallSnapshot: enforce term monotonicity and bounds, ignore stale snapshots, and
%% retain the log suffix only when the snapshot's last entry matches the local log.
% -spec raft_install_snapshot(raftnodestate(), integer(), integer(), integer(), #{string() => string()}) -> {raftnodestate(), boolean()}.
raft_install_snapshot(St, Term, LastIncludedIndex, LastIncludedTerm, SnapKv) ->
    case ((Term < raftnodestate_term(St)) orelse (LastIncludedIndex =< 0) orelse (LastIncludedTerm < 0)) of
        true -> [St];
        false ->
            St1 = become_follower(step_down_if_higher(St, Term)),
            case ((LastIncludedIndex =< raftnodestate_commit_index(St1)) orelse
                (LastIncludedIndex =< raftnodestate_snapshot_index(St1))) of
                true -> al_cons(St1, true);
                false ->
                    SameEntry = (raft_term_at(St1, LastIncludedIndex) =:= LastIncludedTerm),
                    NewLog = case al_truthy(SameEntry) of
                        true ->
                            case (LastIncludedIndex =:= raftnodestate_last_index(St1)) of
                                true -> #{};
                                false ->
                                    log_drop_range(
                                        raftnodestate_log(St1),
                                        al_wrap((raftnodestate_snapshot_index(St1) + 1)),
                                        LastIncludedIndex
                                    )
                            end;
                        false -> #{}
                    end,
                    LastIndex = case al_truthy(SameEntry) of
                        true -> raftnodestate_last_index(St1);
                        false -> LastIncludedIndex
                    end,
                    LastTerm = case al_truthy(SameEntry) of
                        true -> raftnodestate_last_term(St1);
                        false -> LastIncludedTerm
                    end,
                    al_cons(make_raftnodestate(
    raftnodestate_id(St1),
    raftnodestate_term(St1),
    follower,
    raftnodestate_voted_for(St1),
    NewLog,
    LastIndex,
    LastTerm,
    LastIncludedIndex,
    LastIncludedIndex,
    LastIncludedIndex,
    LastIncludedTerm,
    SnapKv,
    SnapKv,
    raftnodestate_next_index(St1),
    raftnodestate_match_index(St1),
    raftnodestate_alive(St1)
), true)
            end
    end.

%% InstallSnapshotReply core: step down on higher term; only a successful install advances
%% the peer's match-index and next-index.
% local
% -spec snapshot_reply_core(raftnodestate(), integer(), integer(), boolean(), integer(), integer()) -> raftnodestate().
snapshot_reply_core(St, Peer, ReplyTerm, Success, SnapIndex, N) ->
    case (ReplyTerm > raftnodestate_term(St)) of
        true -> step_down_if_higher(St, ReplyTerm);
        false -> case ((not (raftnodestate_role(St) =:= leader)) orelse
            (ReplyTerm < raftnodestate_term(St)) orelse
            (not al_truthy(Success))) of
            true -> St;
            false -> OldMatch = al_map_get_or(raftnodestate_match_index(St), Peer, 0),
            LastIdx = raftnodestate_last_index(St),
            RawMatch = case (SnapIndex > OldMatch) of
                true -> SnapIndex;
                false -> OldMatch
            end,
            Capped = case (RawMatch < LastIdx) of
                true -> RawMatch;
                false -> LastIdx
            end,
            St1 = raftnodestate_with_match_index(
                raftnodestate_with_next_index(St, al_put(raftnodestate_next_index(St), Peer, al_wrap((Capped + 1)))),
                al_put(raftnodestate_match_index(St), Peer, Capped)
            ),
            case ((Capped > OldMatch) andalso (Capped > raftnodestate_commit_index(St1))) of
                true -> advance_commit_from(St1, N, Capped);
                false -> St1
            end
        end
    end.

%% Handle InstallSnapshotReply on a leader, ignoring failed installs, and apply commits.
% -spec raft_handle_snapshot_reply(raftnodestate(), integer(), integer(), boolean(), integer(), integer()) -> raftnodestate().
raft_handle_snapshot_reply(St, Peer, ReplyTerm, Success, SnapIndex, ClusterSize) ->
    raft_apply_committed(snapshot_reply_core(St, Peer, ReplyTerm, Success, SnapIndex, ClusterSize)).

%% Compact applied entries up to last-applied into a snapshot, preserving the unapplied suffix.
%% O(1) when all retained entries are compacted, or O(min(prefix, suffix)) otherwise.
% -spec raft_compact_log(raftnodestate()) -> raftnodestate().
raft_compact_log(St) ->
    St1 = case (raftnodestate_commit_index(St) > raftnodestate_last_applied(St)) of
        true -> raft_apply_committed(St);
        false -> St
    end,
    Idx = raftnodestate_last_applied(St1),
    Snap = raftnodestate_snapshot_index(St1),
    Tm = raft_term_at(St1, Idx),
    case ((Idx =< Snap) orelse (Tm < 0)) of
        true -> St1;
        false ->
            Last = raftnodestate_last_index(St1),
            NewLog = case (Idx =:= Last) of
                true -> #{};
                false -> case (al_wrap((Last - Idx)) < al_wrap((Idx - Snap))) of
                    true -> log_copy_range(raftnodestate_log(St1), al_wrap((Idx + 1)), Last, #{});
                    false -> log_drop_range(raftnodestate_log(St1), al_wrap((Snap + 1)), Idx)
                end
            end,
            raftnodestate_with_snapshot_kv(
                raftnodestate_with_snapshot_term(
                    raftnodestate_with_snapshot_index(raftnodestate_with_log(St1, NewLog), Idx),
                    Tm
                ),
                raftnodestate_kv(St1)
            )
    end.

%% ReadIndex gate (Raft section 6.4): a leader may serve reads only after committing an entry
%% from its current term, so its commit-index covers every previously committed write.
% -spec raft_read_ready(raftnodestate()) -> boolean().
raft_read_ready(St) ->
    ((raftnodestate_role(St) =:= leader) andalso
        (raft_term_at(St, raftnodestate_commit_index(St)) =:= raftnodestate_term(St))).

%% Build the initial follower state for one replica.
% local
% -spec initial_state(integer()) -> raftnodestate().
initial_state(Id) ->
    make_raftnodestate(Id, 0, follower, nil, #{}, 0, 0, 0, 0, 0, 0, #{}, #{}, #{}, #{}, true).

%% Send one peer RPC through the transport router.
% local
% !caps: !actors
% -spec rt_send(raftnodert(), integer(), raftrpc()) -> boolean().
rt_send(Rt, To, Rpc) ->
    (raftnodert_router(Rt) ! {routerrpc, raftnodestate_id(raftnodert_st(Rt)), To, Rpc}),
    true.

%% Build the AppendEntries (or InstallSnapshot when behind the snapshot) a leader owes a peer.
% local
% -spec replicate_rpc(raftnodestate(), integer(), integer()) -> raftrpc().
replicate_rpc(St, Peer, Round) ->
    Last = raftnodestate_last_index(St),
    RawNi = al_map_get_or(raftnodestate_next_index(St), Peer, al_wrap((Last + 1))),
    Ni = case (RawNi > al_wrap((Last + 1))) of
        true -> al_wrap((Last + 1));
        false -> RawNi
    end,
    Snap = raftnodestate_snapshot_index(St),
    case (Ni =< Snap) of
        true -> {rpcsnapreq, raftnodestate_term(St), Snap, raftnodestate_snapshot_term(St), raftnodestate_snapshot_kv(St), Round};
        false ->
            Prev = al_wrap((Ni - 1)),
            Cap = al_wrap((Prev + max_batch())),
            Hi = case (Cap < Last) of
                true -> Cap;
                false -> Last
            end,
            {rpcappendreq, raftnodestate_term(St), Prev, raft_term_at(St, Prev), log_range(raftnodestate_log(St), Ni, Hi, nil), raftnodestate_commit_index(St), Round}
    end.

%% Send every peer the replication RPC it is owed, sharing a prebuilt RPC for peers at fast-ni.
% local
% !caps: !actors
% -spec broadcast_append_fast(raftnodert(), integer(), integer(), raftrpc() | nil) -> boolean().
broadcast_append_fast(Rt, Peer, FastNi, FastRpc) ->
    St = raftnodert_st(Rt),
    case (Peer >= raftnodert_n(Rt)) of
        true -> true;
        false -> case (Peer =:= raftnodestate_id(St)) of
            true -> broadcast_append_fast(Rt, al_wrap((Peer + 1)), FastNi, FastRpc);
            false -> Last = raftnodestate_last_index(St),
            RawNi = al_map_get_or(raftnodestate_next_index(St), Peer, al_wrap((Last + 1))),
            Ni = case (RawNi > al_wrap((Last + 1))) of
                true -> al_wrap((Last + 1));
                false -> RawNi
            end,
            Rpc = case ((not (FastRpc =:= nil orelse FastRpc =:= [])) andalso (Ni =:= FastNi)) of
                true -> FastRpc;
                false -> replicate_rpc(St, Peer, raftnodert_round(Rt))
            end,
            rt_send(Rt, Peer, Rpc),
            broadcast_append_fast(Rt, al_wrap((Peer + 1)), FastNi, FastRpc)
        end
    end.

%% Send every peer the replication RPC it is owed in the current round, prebuilding the common
%% caught-up RPC once (heartbeat or single new entry) to avoid per-peer log-range allocations.
% local
% !caps: !actors
% -spec broadcast_append(raftnodert(), integer()) -> boolean().
broadcast_append(Rt, Peer) ->
    St = raftnodert_st(Rt),
    Last = raftnodestate_last_index(St),
    Snap = raftnodestate_snapshot_index(St),
    Round = raftnodert_round(Rt),
    FastNi = case (Last > Snap) of
        true -> Last;
        false -> al_wrap((Last + 1))
    end,
    FastRpc = case (Last > Snap) of
        true ->
            Prev = al_wrap((Last - 1)),
            {rpcappendreq, raftnodestate_term(St), Prev, raft_term_at(St, Prev), begin
    M = raftnodestate_log(St),
    case maps:is_key(Last, M) of
        true -> [maps:get(Last, M, nil)];
        false -> nil
    end
end, raftnodestate_commit_index(St), Round};
        false -> {rpcappendreq, raftnodestate_term(St), Last, raftnodestate_last_term(St), nil, raftnodestate_commit_index(St), Round}
    end,
    broadcast_append_fast(Rt, Peer, FastNi, FastRpc).

%% Send RequestVote for the candidate's current term to every peer.
% local
% !caps: !actors
% -spec broadcast_vote(raftnodert(), integer()) -> boolean().
broadcast_vote(Rt, Peer) ->
    St = raftnodert_st(Rt),
    case (Peer >= raftnodert_n(Rt)) of
        true -> true;
        false -> case (Peer =:= raftnodestate_id(St)) of
            true -> broadcast_vote(Rt, al_wrap((Peer + 1)));
            false -> rt_send(
                Rt,
                Peer,
                {rpcvotereq, raftnodestate_term(St), raftnodestate_last_index(St), raftnodestate_last_term(St)}
            ),
            broadcast_vote(Rt, al_wrap((Peer + 1)))
        end
    end.

%% Start a new heartbeat/replication round (used by ticks and ReadIndex confirmation).
% local
% !caps: !actors
% -spec leader_round(raftnodert()) -> raftnodert().
leader_round(Rt) ->
    Rt1 = raftnodert_with_round(Rt, al_wrap((raftnodert_round(Rt) + 1))),
    broadcast_append(Rt1, 0),
    Rt1.

%% Become leader once a strict majority granted votes: append the no-op and replicate it.
% local
% !caps: !actors
% -spec maybe_win(raftnodert()) -> raftnodert().
maybe_win(Rt) ->
    St = raftnodert_st(Rt),
    N = raftnodert_n(Rt),
    case ((raftnodestate_role(St) =:= candidate) andalso
        al_truthy(raft_majority(al_len(raftnodert_votes(Rt)), N))) of
        true ->
            Rt1 = raftnodert_with_acked(
                raftnodert_with_leader_hint(raftnodert_with_st(Rt, raft_become_leader(St, N)), raftnodestate_id(St)),
                #{}
            ),
            leader_round(Rt1);
        false -> Rt
    end.

%% Election timeout: increment term, vote for self, and request votes from every peer.
% local
% !caps: !actors
% -spec start_election(raftnodert()) -> raftnodert().
start_election(Rt) ->
    St = raftnodert_st(Rt),
    Id = raftnodestate_id(St),
    St1 = raftnodestate_with_voted_for(
        raftnodestate_with_role(
            raftnodestate_with_term(St, al_wrap((raftnodestate_term(St) + 1))),
            candidate
        ),
        Id
    ),
    Rt1 = raftnodert_with_leader_hint(
        raftnodert_with_votes(raftnodert_with_st(Rt, St1), al_put(#{}, Id, true)),
        -1
    ),
    broadcast_vote(Rt1, 0),
    maybe_win(Rt1).

%% Record that a peer acknowledged leadership for a heartbeat round in the current term.
% local
% -spec note_ack(raftnodert(), integer(), integer()) -> raftnodert().
note_ack(Rt, Peer, Round) ->
    Old = al_map_get_or(raftnodert_acked(Rt), Peer, 0),
    case (Round > Old) of
        true -> raftnodert_with_acked(Rt, al_put(raftnodert_acked(Rt), Peer, Round));
        false -> Rt
    end.

%% Handle one peer RPC or reply asynchronously, replying through the router where required.
% local
% !caps: !actors
% -spec node_handle_rpc(raftnodert(), integer(), raftrpc()) -> raftnodert().
node_handle_rpc(Rt, From, Rpc) ->
    St = raftnodert_st(Rt),
    Cur = raftnodestate_term(St),
    N = raftnodert_n(Rt),
    case Rpc of
        {rpcvotereq, Term, LastIndex, LastTerm} -> R = raft_request_vote(St, From, Term, LastTerm, LastIndex),
        rt_send(Rt, From, {rpcvoteresp, raftnodestate_term(al_car(R)), al_cdr(R)}),
        Rt1 = raftnodert_with_st(Rt, al_car(R)),
        case al_truthy(al_cdr(R)) of
            true -> raftnodert_with_idle(Rt1, 0);
            false -> Rt1
        end;
        {rpcvoteresp, Term_1, Granted} -> R_1 = raft_handle_vote_reply(St, Term_1, Granted),
        Rt1_1 = raftnodert_with_st(Rt, al_car(R_1)),
        case al_truthy(al_cdr(R_1)) of
            true -> maybe_win(raftnodert_with_votes(Rt1_1, al_put(raftnodert_votes(Rt1_1), From, true)));
            false -> Rt1_1
        end;
        {rpcappendreq, Term_2, PrevIndex, PrevTerm, Entries, LeaderCommit, Round} -> R_2 = raft_append_entries(St, Term_2, PrevIndex, PrevTerm, Entries, LeaderCommit),
        St1 = al_car(R_2),
        Ok = al_cdr(R_2),
        MatchIdx = case al_truthy(Ok) of
            true -> al_wrap((PrevIndex + al_len(Entries)));
            false -> raftnodestate_last_index(St1)
        end,
        Rt1_2 = raftnodert_with_st(Rt, St1),
        rt_send(Rt, From, {rpcappendresp, raftnodestate_term(St1), Ok, MatchIdx, Round}),
        case (Term_2 >= Cur) of
            true -> raftnodert_with_idle(raftnodert_with_leader_hint(Rt1_2, From), 0);
            false -> Rt1_2
        end;
        {rpcappendresp, Term_3, Success, MatchIdx_1, Round_1} -> St1_1 = append_reply_core(St, From, Term_3, Success, MatchIdx_1, N),
        Rt1_3 = raftnodert_with_st(Rt, St1_1),
        Current = ((Term_3 =:= Cur) andalso (raftnodestate_role(St1_1) =:= leader)),
        case (not al_truthy(Current)) of
            true -> Rt1_3;
            false ->
                Rt2 = note_ack(Rt1_3, From, Round_1),
                case ((not al_truthy(Success)) orelse
                    (al_map_get_or(raftnodestate_match_index(St1_1), From, 0) < raftnodestate_last_index(St1_1))) of
                    true -> rt_send(Rt2, From, replicate_rpc(St1_1, From, raftnodert_round(Rt2)));
                    false -> true
                end,
                Rt2
        end;
        {rpcsnapreq, Term_4, LastIndex_1, LastTerm_1, Kv, Round_2} -> R_3 = raft_install_snapshot(St, Term_4, LastIndex_1, LastTerm_1, Kv),
        St1_2 = al_car(R_3),
        Rt1_4 = raftnodert_with_st(Rt, St1_2),
        rt_send(Rt, From, {rpcsnapresp, raftnodestate_term(St1_2), al_cdr(R_3), LastIndex_1, Round_2}),
        case (Term_4 >= Cur) of
            true -> raftnodert_with_idle(raftnodert_with_leader_hint(Rt1_4, From), 0);
            false -> Rt1_4
        end;
        {rpcsnapresp, Term_5, Success_1, LastIndex_2, Round_3} -> St1_3 = snapshot_reply_core(St, From, Term_5, Success_1, LastIndex_2, N),
        Rt1_5 = raftnodert_with_st(Rt, St1_3),
        Current_1 = ((Term_5 =:= Cur) andalso (raftnodestate_role(St1_3) =:= leader)),
        case (not al_truthy(Current_1)) of
            true -> Rt1_5;
            false ->
                Rt2_1 = note_ack(Rt1_5, From, Round_3),
                case (al_map_get_or(raftnodestate_match_index(St1_3), From, 0) < raftnodestate_last_index(St1_3)) of
                    true -> rt_send(Rt2_1, From, replicate_rpc(St1_3, From, raftnodert_round(Rt2_1)));
                    false -> true
                end,
                Rt2_1
        end;
        _ -> nil
    end.

%% Accept a client write or ReadIndex read on the leader, or redirect with the leader hint.
% local
% !caps: !actors
% -spec node_handle_client(raftnodert(), pid(), integer(), raftclientreq()) -> raftnodert().
node_handle_client(Rt, ReplyTo, Ref, Req) ->
    St = raftnodert_st(Rt),
    case (not (raftnodestate_role(St) =:= leader)) of
        true ->
            (ReplyTo ! {raftreply, Ref, {resnotleader, raftnodert_leader_hint(Rt)}}),
            Rt;
        false ->
            case Req of
                {clientwrite, Cmd} -> St1 = raft_client_append(St, Cmd),
                Idx = raftnodestate_last_index(St1),
                Pw = make_raftpendwrite(raftnodestate_term(St1), ReplyTo, Ref),
                Rt1 = raftnodert_with_pend_w(raftnodert_with_st(Rt, St1), al_put(raftnodert_pend_w(Rt), Idx, Pw)),
                broadcast_append(Rt1, 0),
                Rt1;
                {clientread, Key} -> Round = al_wrap((raftnodert_round(Rt) + 1)),
                Pr = make_raftpendread(Round, ReplyTo, Ref, Key),
                leader_round(raftnodert_with_pend_r(Rt, al_cons(Pr, raftnodert_pend_r(Rt))));
                _ -> nil
            end
    end.

%% Reply to pending writes whose indices were just applied, confirming only entries whose
%% committed term matches the term in which the client's command was appended.
% local
% !caps: !actors
% -spec answer_writes(raftnodert(), list({integer(), boolean()})) -> raftnodert().
answer_writes(Rt, Results) ->
    case (Results =:= nil orelse Results =:= []) of
        true -> Rt;
        false ->
            Idx = al_car(al_car(Results)),
            Ok = al_cdr(al_car(Results)),
            Pend = raftnodert_pend_w(Rt),
            case (not maps:is_key(Idx, Pend)) of
                true -> answer_writes(Rt, al_cdr(Results));
                false ->
                    Pw = maps:get(Idx, Pend, nil),
                    (raftpendwrite_reply_to(Pw) ! {raftreply, raftpendwrite_ref(Pw), {resbool, case al_truthy(Ok) of
    true ->
        (raft_term_at(raftnodert_st(Rt), Idx) =:= raftpendwrite_term(Pw));
    false -> nil
end}}),
                    answer_writes(raftnodert_with_pend_w(Rt, maps:remove(Idx, Pend)), al_cdr(Results))
            end
    end.

%% Report every pending write in keys as not acknowledged (leadership lost or replica crashed).
% local
% !caps: !actors
% -spec fail_writes(list(integer()), #{integer() => raftpendwrite()}) -> boolean().
fail_writes(Keys, Pend) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false ->
            Pw = maps:get(al_car(Keys), Pend, nil),
            (raftpendwrite_reply_to(Pw) ! {raftreply, raftpendwrite_ref(Pw), {resbool, nil}}),
            fail_writes(al_cdr(Keys), Pend)
    end.

%% Report every pending read as unavailable after leadership loss.
% local
% !caps: !actors
% -spec fail_reads(list(raftpendread())) -> boolean().
fail_reads(Reads) ->
    case (Reads =:= nil orelse Reads =:= []) of
        true -> true;
        false ->
            Pr = al_car(Reads),
            (raftpendread_reply_to(Pr) ! {raftreply, raftpendread_ref(Pr), {resval, nil}}),
            fail_reads(al_cdr(Reads))
    end.

%% Count replicas (self included) that acknowledged a heartbeat round at least round.
% local
% -spec count_acked(integer(), integer(), integer(), #{integer() => integer()}, integer(), integer()) -> integer().
count_acked(Id, N, SelfId, Acked, Round, Acc) ->
    case (Id >= N) of
        true -> Acc;
        false ->
            count_acked(
                al_wrap((Id + 1)),
                N,
                SelfId,
                Acked,
                Round,
                case ((Id =:= SelfId) orelse (al_map_get_or(Acked, Id, 0) >= Round)) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Serve every pending read whose heartbeat round reached a quorum once the ReadIndex gate holds.
% local
% !caps: !actors
% -spec answer_reads(raftnodert(), list(raftpendread()), list(raftpendread())) -> raftnodert().
answer_reads(Rt, Reads, Keep) ->
    case (Reads =:= nil orelse Reads =:= []) of
        true -> raftnodert_with_pend_r(Rt, Keep);
        false ->
            Pr = al_car(Reads),
            St = raftnodert_st(Rt),
            Ready = case al_truthy(raft_read_ready(St)) of
                true ->
                    raft_majority(
                        count_acked(
                            0,
                            raftnodert_n(Rt),
                            raftnodestate_id(St),
                            raftnodert_acked(Rt),
                            raftpendread_round(Pr),
                            0
                        ),
                        raftnodert_n(Rt)
                    );
                false -> nil
            end,
            case al_truthy(Ready) of
                true ->
                    Kv = raftnodestate_kv(St),
                    Key = raftpendread_key(Pr),
                    (raftpendread_reply_to(Pr) ! {raftreply, raftpendread_ref(Pr), {resval, case maps:is_key(Key, Kv) of
    true -> maps:get(Key, Kv, nil);
    false -> nil
end}}),
                    answer_reads(Rt, al_cdr(Reads), Keep);
                false -> answer_reads(Rt, al_cdr(Reads), al_cons(Pr, Keep))
            end
    end.

%% Announce a term or role change to the router's discovery table.
% local
% !caps: !actors
% -spec announce(raftnodert()) -> boolean().
announce(Rt) ->
    St = raftnodert_st(Rt),
    (raftnodert_router(Rt) ! {routerrole, raftnodestate_id(St), raftnodestate_term(St), raftnodestate_role(St)}),
    true.

%% After each event: commit (for 1-node clusters), apply newly committed entries, answer or fail
%% pending client calls, auto-compact, and announce term/role changes.
% local
% !caps: !actors
% -spec node_progress(raftnodestate(), raftnodert()) -> raftnodert().
node_progress(Old, Rt) ->
    St0 = raftnodert_st(Rt),
    St = case (raftnodert_n(Rt) =:= 1) of
        true -> advance_commit_index(St0, 1);
        false -> St0
    end,
    Rt1 = case (raftnodestate_commit_index(St) > raftnodestate_last_applied(St)) of
        true -> Ap = apply_collect(St, nil),
        answer_writes(raftnodert_with_st(Rt, al_car(Ap)), al_cdr(Ap));
        false -> case (St =:= St0) of
            true -> Rt;
            false -> raftnodert_with_st(Rt, St)
        end
    end,
    Leader = (raftnodestate_role(raftnodert_st(Rt1)) =:= leader),
    Rt2 = case al_truthy(Leader) of
        true -> case al_null(raftnodert_pend_r(Rt1)) of
            true -> Rt1;
            false -> answer_reads(Rt1, raftnodert_pend_r(Rt1), nil)
        end;
        false -> case ((al_len(raftnodert_pend_w(Rt1)) =:= 0) andalso al_null(raftnodert_pend_r(Rt1))) of
            true -> Rt1;
            false -> fail_writes(maps:keys(raftnodert_pend_w(Rt1)), raftnodert_pend_w(Rt1)),
            fail_reads(raftnodert_pend_r(Rt1)),
            raftnodert_with_pend_r(raftnodert_with_pend_w(Rt1, #{}), nil)
        end
    end,
    St2 = raftnodert_st(Rt2),
    Rt3 = case (al_wrap((raftnodestate_last_applied(St2) - raftnodestate_snapshot_index(St2))) >= compact_threshold()) of
        true -> raftnodert_with_st(Rt2, raft_compact_log(St2));
        false -> Rt2
    end,
    case ((not (raftnodestate_term(Old) =:= raftnodestate_term(St2))) orelse
        (not (raftnodestate_role(Old) =:= raftnodestate_role(St2)))) of
        true -> announce(Rt3);
        false -> true
    end,
    Rt3.

%% Crash: drop volatile leader/candidate state and pending calls while keeping persistent state.
% local
% !caps: !actors
% -spec node_crash(raftnodert()) -> raftnodert().
node_crash(Rt) ->
    St = raftnodert_st(Rt),
    St1 = raftnodestate_with_alive(raftnodestate_with_role(St, follower), nil),
    Rt1 = raftnodert_with_down(
        raftnodert_with_pend_r(
            raftnodert_with_pend_w(raftnodert_with_votes(raftnodert_with_st(Rt, St1), #{}), #{}),
            nil
        ),
        true
    ),
    announce(Rt1),
    Rt1.

%% Restart: recover term, vote, log and snapshot; rebuild kv from the snapshot and relearn commits.
% local
% !caps: !actors
% -spec node_restart(raftnodert()) -> raftnodert().
node_restart(Rt) ->
    St = raftnodert_st(Rt),
    Snap = raftnodestate_snapshot_index(St),
    St1 = make_raftnodestate(
        raftnodestate_id(St),
        raftnodestate_term(St),
        follower,
        raftnodestate_voted_for(St),
        raftnodestate_log(St),
        raftnodestate_last_index(St),
        raftnodestate_last_term(St),
        Snap,
        Snap,
        Snap,
        raftnodestate_snapshot_term(St),
        raftnodestate_snapshot_kv(St),
        raftnodestate_snapshot_kv(St),
        #{},
        #{},
        true
    ),
    Rt1 = raftnodert_with_idle(
        raftnodert_with_leader_hint(
            raftnodert_with_acked(raftnodert_with_down(raftnodert_with_st(Rt, St1), nil), #{}),
            -1
        ),
        0
    ),
    announce(Rt1),
    Rt1.

%% Logical clock tick: leaders heartbeat; followers and candidates count ticks without leader
%% contact and start an election once the staggered timeout elapses.
% local
% !caps: !actors
% -spec node_tick(raftnodert()) -> raftnodert().
node_tick(Rt) ->
    St = raftnodert_st(Rt),
    Idle = al_wrap((raftnodert_idle(Rt) + 1)),
    case raftnodestate_role(St) of
        leader -> leader_round(Rt);
        AlCase_1 when AlCase_1 =:= follower; AlCase_1 =:= candidate -> case (Idle >= election_ticks(St, raftnodert_n(Rt))) of
            true -> start_election(raftnodert_with_idle(Rt, 0));
            false -> raftnodert_with_idle(Rt, Idle)
        end;
        _ -> nil
    end.

%% Stop the private ticker actor, if one was started.
% local
% !caps: !actors
% -spec stop_ticker(raftnodert()) -> atom().
stop_ticker(Rt) ->
    Tk = raftnodert_ticker(Rt),
    case (Tk =:= nil orelse Tk =:= []) of
        true -> stopped;
        false ->
            (Tk ! {tickstop}),
            stopped
    end.

%% Private ticker actor: sends one NodeTick per period until told to stop.
% local
% !caps: !actors
% -spec tick_loop(pid()) -> atom().
tick_loop(Node) ->
    receive
        {tickstop} -> stopped
    after tick_ms() ->
        (Node ! {nodetick}),
        tick_loop(Node)
    end.

%% Crashed replica loop: no timers; drops RPCs and client calls until restarted or stopped.
% local
% !caps: !actors
% -spec node_down_loop(raftnodert()) -> atom().
node_down_loop(Rt) ->
    receive
        {noderestart} -> node_loop(node_restart(Rt));
        {nodeinspect, ReplyTo, Ref} -> (ReplyTo ! {raftreply, Ref, {resstate, raftnodert_st(Rt)}}),
        node_down_loop(Rt);
        {nodecompact, ReplyTo_1, Ref_1} -> (ReplyTo_1 ! {raftreply, Ref_1, {resbool, nil}}),
        node_down_loop(Rt);
        {noderpc, _, _} -> node_down_loop(Rt);
        {nodeclient, _, _, _} -> node_down_loop(Rt);
        {nodetick} -> node_down_loop(Rt);
        {nodecrash} -> node_down_loop(Rt);
        {nodestop} -> stop_ticker(Rt)
    end.

%% Autonomous replica actor loop handling RPCs, client calls, timers, and fault injection.
% local
% !caps: !actors
% -spec node_loop(raftnodert()) -> atom().
node_loop(Rt) ->
    Old = raftnodert_st(Rt),
    receive
        {noderpc, From, Rpc} -> node_loop(node_progress(Old, node_handle_rpc(Rt, From, Rpc)));
        {nodeclient, ReplyTo, Ref, Req} -> node_loop(node_progress(Old, node_handle_client(Rt, ReplyTo, Ref, Req)));
        {nodeinspect, ReplyTo_1, Ref_1} -> (ReplyTo_1 ! {raftreply, Ref_1, {resstate, raftnodert_st(Rt)}}),
        node_loop(Rt);
        {nodecompact, ReplyTo_2, Ref_2} -> St1 = raft_compact_log(raftnodert_st(Rt)),
        (ReplyTo_2 ! {raftreply, Ref_2, {resbool, (raftnodestate_snapshot_index(St1) > 0)}}),
        node_loop(raftnodert_with_st(Rt, St1));
        {nodecrash} -> node_down_loop(node_crash(Rt));
        {noderestart} -> node_loop(Rt);
        {nodetick} -> node_loop(node_progress(Old, node_tick(Rt)));
        {nodestop} -> stop_ticker(Rt)
    end.

%% Replica actor entry: start the private ticker, then run the event loop (no idle :after timers).
% local
% !caps: !actors
% -spec node_start(raftnodert()) -> atom().
node_start(Rt) ->
    node_loop(raftnodert_with_ticker(Rt, spawn(fun() -> tick_loop(self()) end))).

%% Spawn every replica actor bound to the router and return the id -> pid map.
% local
% !caps: !actors
% -spec spawn_nodes(integer(), integer(), pid(), #{integer() => pid()}) -> #{integer() => pid()}.
spawn_nodes(Id, N, Router, Nodes) ->
    case (Id >= N) of
        true -> Nodes;
        false ->
            Rt = make_raftnodert(initial_state(Id), N, Router, #{}, -1, 0, #{}, #{}, nil, nil, 0, nil),
            P = spawn(fun() -> node_start(Rt) end),
            spawn_nodes(al_wrap((Id + 1)), N, Router, al_put(Nodes, Id, P))
    end.

%% Return the partition label of one node id (default 0).
% local
% -spec node_group(#{integer() => integer()}, integer()) -> integer().
node_group(Groups, Id) ->
    al_map_get_or(Groups, Id, 0).

%% Return true when a node id is in range and currently alive.
% local
% -spec router_alive_p(raftrouterst(), integer()) -> boolean().
router_alive_p(Rs, Id) ->
    case (Id >= 0) of
        true ->
            case (Id < raftrouterst_n(Rs)) of
                true ->
                    al_map_get_or(raftrouterst_alive(Rs), Id, nil);
                false -> nil
            end;
        false -> nil
    end.

%% Return true when two live nodes share a partition component.
% local
% -spec router_link_p(raftrouterst(), integer(), integer()) -> boolean().
router_link_p(Rs, A, B) ->
    case al_truthy(router_alive_p(Rs, A)) of
        true ->
            case al_truthy(router_alive_p(Rs, B)) of
                true ->
                    (node_group(raftrouterst_groups(Rs), A) =:= node_group(raftrouterst_groups(Rs), B));
                false -> nil
            end;
        false -> nil
    end.

%% Count live nodes carrying one partition label.
% local
% -spec live_in_group(raftrouterst(), integer(), integer(), integer()) -> integer().
live_in_group(Rs, Id, Group, Acc) ->
    case (Id >= raftrouterst_n(Rs)) of
        true -> Acc;
        false ->
            live_in_group(
                Rs,
                al_wrap((Id + 1)),
                Group,
                case (al_truthy(router_alive_p(Rs, Id)) andalso (node_group(raftrouterst_groups(Rs), Id) =:= Group)) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Discovery: the highest-term live self-announced leader whose component holds a majority.
% local
% -spec router_best_leader(raftrouterst(), integer(), integer(), integer()) -> integer().
router_best_leader(Rs, Id, Best, BestTerm) ->
    case (Id >= raftrouterst_n(Rs)) of
        true -> Best;
        false ->
            Term = al_map_get_or(raftrouterst_terms(Rs), Id, 0),
            case (al_truthy(router_alive_p(Rs, Id)) andalso
                (al_map_get_or(raftrouterst_roles(Rs), Id, follower) =:= leader) andalso
                al_truthy(raft_majority(live_in_group(Rs, 0, node_group(raftrouterst_groups(Rs), Id), 0), raftrouterst_n(Rs))) andalso
                (Term > BestTerm)) of
                true -> router_best_leader(Rs, al_wrap((Id + 1)), Id, Term);
                false -> router_best_leader(Rs, al_wrap((Id + 1)), Best, BestTerm)
            end
    end.

%% Recompute and cache the discovered majority-backed leader id after topology/role changes.
% local
% -spec router_refresh_leader(raftrouterst()) -> raftrouterst().
router_refresh_leader(Rs) ->
    raftrouterst_with_cached_leader(Rs, router_best_leader(Rs, 0, -1, -1)).

%% Deliver one RPC to a node when the link is currently up.
% local
% !caps: !actors
% -spec router_deliver(raftrouterst(), integer(), integer(), raftrpc()) -> boolean().
router_deliver(Rs, From, To, Rpc) ->
    case al_truthy(router_link_p(Rs, From, To)) of
        true ->
            (maps:get(To, raftrouterst_nodes(Rs), nil) ! {noderpc, From, Rpc}),
            true;
        false -> nil
    end.

%% Return true when a chaos period is enabled and divides the message counter.
% local
% -spec chaos_hit(integer(), integer()) -> boolean().
chaos_hit(Every, Counter) ->
    ((Every > 0) andalso (al_mod(Counter, Every) =:= 0)).

%% Release a message held back for reordering (it is now delivered after a later message).
% local
% !caps: !actors
% -spec release_held(raftrouterst()) -> raftrouterst().
release_held(Rs) ->
    Held = raftrouterst_held(Rs),
    case (Held =:= nil orelse Held =:= []) of
        true -> Rs;
        false ->
            router_deliver(Rs, raftrouterst_held_from(Rs), raftrouterst_held_to(Rs), Held),
            raftrouterst_with_held(Rs, nil)
    end.

%% Forward one peer RPC, applying partitions, liveness, and deterministic drop/dup/reorder chaos.
%% Fast-paths the common zero-chaos case without modulo arithmetic or HAMT stat updates.
% local
% !caps: !actors
% -spec router_forward(raftrouterst(), integer(), integer(), raftrpc()) -> raftrouterst().
router_forward(Rs, From, To, Rpc) ->
    case (not al_truthy(router_link_p(Rs, From, To))) of
        true -> raftrouterst_with_stat_drop(Rs, al_wrap((raftrouterst_stat_drop(Rs) + 1)));
        false -> case ((raftrouterst_drop_every(Rs) =:= 0) andalso
            (raftrouterst_dup_every(Rs) =:= 0) andalso
            (raftrouterst_reorder_every(Rs) =:= 0) andalso
            al_null(raftrouterst_held(Rs))) of
            true -> (maps:get(To, raftrouterst_nodes(Rs), nil) ! {noderpc, From, Rpc}),
            raftrouterst_with_stat_fwd(
                raftrouterst_with_counter(Rs, al_wrap((raftrouterst_counter(Rs) + 1))),
                al_wrap((raftrouterst_stat_fwd(Rs) + 1))
            );
            false -> C = al_wrap((raftrouterst_counter(Rs) + 1)),
            Rs1 = raftrouterst_with_counter(Rs, C),
            case al_truthy(chaos_hit(raftrouterst_drop_every(Rs1), C)) of
                true -> raftrouterst_with_stat_drop(Rs1, al_wrap((raftrouterst_stat_drop(Rs1) + 1)));
                false -> case al_truthy(chaos_hit(raftrouterst_dup_every(Rs1), C)) of
                    true -> router_deliver(Rs1, From, To, Rpc),
                    router_deliver(Rs1, From, To, Rpc),
                    release_held(
                        raftrouterst_with_stat_dup(
                            raftrouterst_with_stat_fwd(Rs1, al_wrap((raftrouterst_stat_fwd(Rs1) + 1))),
                            al_wrap((raftrouterst_stat_dup(Rs1) + 1))
                        )
                    );
                    false -> case (al_truthy(chaos_hit(raftrouterst_reorder_every(Rs1), C)) andalso
                        al_null(raftrouterst_held(Rs1))) of
                        true -> set_st(
                            Rs1,
                            [raftrouterst_with_stat_reord(al_wrap((raftrouterst_stat_reord(Rs1) + 1))), raftrouterst_with_held_from(From), raftrouterst_with_held_to(To), raftrouterst_with_held(Rpc)]
                        );
                        false -> router_deliver(Rs1, From, To, Rpc),
                        release_held(raftrouterst_with_stat_fwd(Rs1, al_wrap((raftrouterst_stat_fwd(Rs1) + 1))))
                    end
                end
            end
        end
    end.

%% Replace each listed in-range node's partition label.
% local
% -spec label_group(list(integer()), integer(), #{integer() => integer()}, integer()) -> #{integer() => integer()}.
label_group(Ids, Label, Groups, N) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> Groups;
        false ->
            Id = al_car(Ids),
            label_group(
                al_cdr(Ids),
                Label,
                case ((Id >= 0) andalso (Id < N)) of
                    true -> al_put(Groups, Id, Label);
                    false -> Groups
                end,
                N
            )
    end.

%% Set every node's partition label to one value.
% local
% -spec fill_groups(integer(), integer(), integer(), #{integer() => integer()}) -> #{integer() => integer()}.
fill_groups(Id, N, Label, Groups) ->
    case (Id >= N) of
        true -> Groups;
        false -> fill_groups(al_wrap((Id + 1)), N, Label, al_put(Groups, Id, Label))
    end.

%% Stop every replica actor in an id list.
% local
% !caps: !actors
% -spec stop_nodes(list(integer()), #{integer() => pid()}) -> boolean().
stop_nodes(Ids, Nodes) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> true;
        false ->
            (maps:get(al_car(Ids), Nodes, nil) ! {nodestop}),
            stop_nodes(al_cdr(Ids), Nodes)
    end.

%% Forward a request to a node actor, or reply with the fallback result when it is absent.
% local
% !caps: !actors
% -spec router_to_node(raftrouterst(), integer(), raftnodemsg(), pid(), integer(), raftresult()) -> boolean().
router_to_node(Rs, Id, Msg, ReplyTo, Ref, Fallback) ->
    case ((Id >= 0) andalso (Id < raftrouterst_n(Rs)) andalso maps:is_key(Id, raftrouterst_nodes(Rs))) of
        true -> (maps:get(Id, raftrouterst_nodes(Rs), nil) ! Msg);
        false -> (ReplyTo ! {raftreply, Ref, Fallback})
    end,
    true.

%% Transport router loop: blocks without timers, forwarding peer RPCs and serving controls.
% local
% !caps: !actors
% -spec router_loop(raftrouterst()) -> atom().
router_loop(Rs) ->
    receive
        {routerrpc, From, To, Rpc} -> router_loop(router_forward(Rs, From, To, Rpc));
        {routerrole, Id, Term, Role} -> router_loop(
            router_refresh_leader(
                raftrouterst_with_roles(
                    raftrouterst_with_terms(Rs, al_put(raftrouterst_terms(Rs), Id, Term)),
                    al_put(raftrouterst_roles(Rs), Id, Role)
                )
            )
        );
        {routerattach, Nodes} -> router_loop(raftrouterst_with_nodes(Rs, Nodes));
        {routernewref, ReplyTo} -> (ReplyTo ! {raftrefreply, raftrouterst_next_ref(Rs)}),
        router_loop(raftrouterst_with_next_ref(Rs, al_wrap((raftrouterst_next_ref(Rs) + 1))));
        {routerclient, ReplyTo_1, Ref, Target, Req} -> Tgt = case (Target >= 0) of
            true -> Target;
            false -> raftrouterst_cached_leader(Rs)
        end,
        case al_truthy(router_alive_p(Rs, Tgt)) of
            true -> router_to_node(Rs, Tgt, {nodeclient, ReplyTo_1, Ref, Req}, ReplyTo_1, Ref, {resnotleader, -1});
            false ->
                (ReplyTo_1 ! {raftreply, Ref, {resnotleader, -1}}),
                true
        end,
        router_loop(Rs);
        {routerinspect, ReplyTo_2, Ref_1, Id_1} -> router_to_node(Rs, Id_1, {nodeinspect, ReplyTo_2, Ref_1}, ReplyTo_2, Ref_1, {resstate, nil}),
        router_loop(Rs);
        {routerleader, ReplyTo_3, Ref_2} -> (ReplyTo_3 ! {raftreply, Ref_2, {resleader, raftrouterst_cached_leader(Rs)}}),
        router_loop(Rs);
        {routerpartition, ReplyTo_4, Ref_3, A, B} -> N = raftrouterst_n(Rs),
        G = label_group(B, 1, label_group(A, 0, fill_groups(0, N, 2, #{}), N), N),
        (ReplyTo_4 ! {raftreply, Ref_3, {resbool, true}}),
        router_loop(router_refresh_leader(raftrouterst_with_groups(Rs, G)));
        {routerheal, ReplyTo_5, Ref_4} -> (ReplyTo_5 ! {raftreply, Ref_4, {resbool, true}}),
        router_loop(router_refresh_leader(raftrouterst_with_groups(Rs, fill_groups(0, raftrouterst_n(Rs), 0, #{}))));
        {routeralive, ReplyTo_6, Ref_5, Id_2, Alive} -> case ((Id_2 >= 0) andalso
            (Id_2 < raftrouterst_n(Rs)) andalso
            maps:is_key(Id_2, raftrouterst_nodes(Rs))) of
            true ->
                (maps:get(Id_2, raftrouterst_nodes(Rs), nil) ! case al_truthy(Alive) of
    true -> {noderestart};
    false -> {nodecrash}
end),
                (ReplyTo_6 ! {raftreply, Ref_5, {resbool, true}}),
                router_loop(router_refresh_leader(raftrouterst_with_alive(Rs, al_put(raftrouterst_alive(Rs), Id_2, Alive))));
            false ->
                (ReplyTo_6 ! {raftreply, Ref_5, {resbool, nil}}),
                router_loop(Rs)
        end;
        {routersnapshot, ReplyTo_7, Ref_6} -> Lid = raftrouterst_cached_leader(Rs),
        router_to_node(Rs, Lid, {nodecompact, ReplyTo_7, Ref_6}, ReplyTo_7, Ref_6, {resbool, nil}),
        router_loop(Rs);
        {routerchaos, ReplyTo_8, Ref_7, DropEvery, DupEvery, ReorderEvery} -> Rs1 = set_st(
            Rs,
            [raftrouterst_with_drop_every(DropEvery), raftrouterst_with_dup_every(DupEvery), raftrouterst_with_reorder_every(ReorderEvery)]
        ),
        Rs2 = case (ReorderEvery > 0) of
            true -> Rs1;
            false -> release_held(Rs1)
        end,
        (ReplyTo_8 ! {raftreply, Ref_7, {resbool, true}}),
        router_loop(Rs2);
        {routerstats, ReplyTo_9, Ref_8} -> (ReplyTo_9 ! {raftreply, Ref_8, {resstats, raftrouterst_stat_fwd(Rs), raftrouterst_stat_drop(Rs), raftrouterst_stat_dup(Rs), raftrouterst_stat_reord(Rs)}}),
        router_loop(Rs);
        {routerstop, ReplyTo_10, Ref_9} -> stop_nodes(maps:keys(raftrouterst_nodes(Rs)), raftrouterst_nodes(Rs)),
        (ReplyTo_10 ! {raftreply, Ref_9, {resbool, true}}),
        stopped
    end.

%% Build the initial router state with every node alive in one component.
% local
% -spec initial_router_st(integer()) -> raftrouterst().
initial_router_st(N) ->
    make_raftrouterst(
        N,
        #{},
        fill_groups(0, N, 0, #{}),
        alive_all(0, N, #{}),
        #{},
        #{},
        -1,
        1,
        0,
        0,
        0,
        0,
        -1,
        -1,
        nil,
        0,
        0,
        0,
        0
    ).

%% Mark node ids [id, n) alive.
% local
% -spec alive_all(integer(), integer(), #{integer() => boolean()}) -> #{integer() => boolean()}.
alive_all(Id, N, Acc) ->
    case (Id >= N) of
        true -> Acc;
        false -> alive_all(al_wrap((Id + 1)), N, al_put(Acc, Id, true))
    end.

%% Allocate a fresh cluster-unique request reference (-1 when the router is unreachable).
%% A late RaftRefReply from an earlier timed-out allocation is still unique, so it is safe to use.
% local
% !caps: !actors
% -spec new_ref(raftcluster()) -> integer().
new_ref(Cluster) ->
    (raftcluster_router(Cluster) ! {routernewref, self()}),
    receive
        {raftrefreply, R} -> R
    after 2000 ->
        -1
    end.

%% Discard queued replies to older (timed-out) requests so they never answer a later call.
% local
% !caps: !actors
% -spec drain_stale(integer()) -> boolean().
drain_stale(Ref) ->
    receive
        {raftreply, R, _} when (R < Ref) -> drain_stale(Ref)
    after 0 ->
        true
    end.

%% Wait at most timeout-ms for the reply carrying exactly ref; nil on timeout.
% local
% !caps: !actors
% -spec await_reply(integer(), integer()) -> raftresult() | nil.
await_reply(Ref, TimeoutMs) ->
    Ms = case (TimeoutMs > 0) of
        true -> TimeoutMs;
        false -> 0
    end,
    receive
        {raftreply, R, Res} when (R =:= Ref) -> Res
    after Ms ->
        nil
    end.

%% Send one correlated control request to the router and await its typed result.
% local
% !caps: !actors
% -spec router_call(raftcluster(), integer(), raftroutermsg(), integer()) -> raftresult() | nil.
router_call(Cluster, Ref, Msg, TimeoutMs) ->
    case (Ref < 0) of
        true -> nil;
        false ->
            drain_stale(Ref),
            (raftcluster_router(Cluster) ! Msg),
            await_reply(Ref, TimeoutMs)
    end.

%% Sleep for ms milliseconds without consuming any mailbox message.
% local
% !caps: !actors
% -spec sleep_ms(integer()) -> boolean().
sleep_ms(Ms) ->
    receive
    after Ms ->
        true
    end.

%% Route one client request (target -1 = discovered leader) with a strict per-attempt deadline;
%% untargeted calls retry redirects while budget remains.
% local
% !caps: !actors
% -spec client_call(raftcluster(), integer(), raftclientreq(), integer()) -> raftresult() | nil.
client_call(Cluster, Target, Req, Budget) ->
    Ref = new_ref(Cluster),
    case (Ref < 0) of
        true -> nil;
        false ->
            drain_stale(Ref),
            (raftcluster_router(Cluster) ! {routerclient, self(), Ref, Target, Req}),
            Res = await_reply(Ref, Budget),
            case (Res =:= nil orelse Res =:= []) of
                true -> nil;
                false -> case ((Target < 0) andalso
                    (Budget > 20) andalso
                    al_truthy(case Res of
                        {resnotleader, _} -> true;
                        _ -> nil
                    end)) of
                    true -> sleep_ms(15),
                    client_call(Cluster, Target, Req, al_wrap((Budget - 20)));
                    false -> Res
                end
            end
    end.

%% Extract a boolean outcome; any other result or a timeout is nil (not acknowledged).
% local
% -spec result_bool(raftresult() | nil) -> boolean().
result_bool(Res) ->
    case (Res =:= nil orelse Res =:= []) of
        true -> nil;
        false ->
            case Res of
                {resbool, Ok} -> Ok;
                _ -> nil
            end
    end.

%% Extract a read value; redirects, timeouts and other results are nil.
% local
% -spec result_val(raftresult() | nil) -> string() | nil.
result_val(Res) ->
    case (Res =:= nil orelse Res =:= []) of
        true -> nil;
        false ->
            case Res of
                {resval, V} -> V;
                _ -> nil
            end
    end.

%% Start n autonomous replicas plus the router and wait (up to 3 s) for an elected leader.
% !caps: !actors
% -spec raft_cluster_start(integer()) -> raftcluster().
raft_cluster_start(N) ->
    case (N =< 0) of
        true -> error("raft-cluster-start: n must be positive");
        false ->
            Router = spawn(fun() -> router_loop(initial_router_st(N)) end),
            Nodes = spawn_nodes(0, N, Router, #{}),
            Cluster = make_raftcluster(N, Router),
            (Router ! {routerattach, Nodes}),
            raft_await_leader(Cluster, 3000),
            Cluster
    end.

%% Linearizable put via the discovered leader; nil means not acknowledged within timeout-ms.
% !caps: !actors
% -spec raft_kv_put(raftcluster(), string(), string(), integer()) -> boolean().
raft_kv_put(Cluster, Key, Val, TimeoutMs) ->
    result_bool(client_call(Cluster, -1, {clientwrite, al_vec([put, Key, Val, ""])}, TimeoutMs)).

%% Put submitted directly to one replica (fails on followers, stale or minority leaders).
% !caps: !actors
% -spec raft_kv_put_on(raftcluster(), integer(), string(), string(), integer()) -> boolean().
raft_kv_put_on(Cluster, NodeId, Key, Val, TimeoutMs) ->
    result_bool(client_call(Cluster, NodeId, {clientwrite, al_vec([put, Key, Val, ""])}, TimeoutMs)).

%% Linearizable ReadIndex get via the discovered leader (nil when absent or unavailable).
% !caps: !actors
% -spec raft_kv_get(raftcluster(), string(), integer()) -> string() | nil.
raft_kv_get(Cluster, Key, TimeoutMs) ->
    result_val(client_call(Cluster, -1, {clientread, Key}, TimeoutMs)).

%% ReadIndex get on one replica (nil on followers, partitioned or not-yet-ready leaders).
% !caps: !actors
% -spec raft_kv_get_on(raftcluster(), integer(), string(), integer()) -> string() | nil.
raft_kv_get_on(Cluster, NodeId, Key, TimeoutMs) ->
    result_val(client_call(Cluster, NodeId, {clientread, Key}, TimeoutMs)).

%% Replicated delete via the discovered leader.
% !caps: !actors
% -spec raft_kv_del(raftcluster(), string(), integer()) -> boolean().
raft_kv_del(Cluster, Key, TimeoutMs) ->
    result_bool(client_call(Cluster, -1, {clientwrite, al_vec([del, Key, "", ""])}, TimeoutMs)).

%% Replicated delete submitted directly to one replica.
% !caps: !actors
% -spec raft_kv_del_on(raftcluster(), integer(), string(), integer()) -> boolean().
raft_kv_del_on(Cluster, NodeId, Key, TimeoutMs) ->
    result_bool(client_call(Cluster, NodeId, {clientwrite, al_vec([del, Key, "", ""])}, TimeoutMs)).

%% Atomic compare-and-set through the replicated log (t only when committed and matched).
% !caps: !actors
% -spec raft_kv_cas(raftcluster(), string(), string(), string(), integer()) -> boolean().
raft_kv_cas(Cluster, Key, Expected, NewVal, TimeoutMs) ->
    result_bool(client_call(Cluster, -1, {clientwrite, al_vec([cas, Key, Expected, NewVal])}, TimeoutMs)).

%% Atomic compare-and-set submitted directly to one replica.
% !caps: !actors
% -spec raft_kv_cas_on(raftcluster(), integer(), string(), string(), string(), integer()) -> boolean().
raft_kv_cas_on(Cluster, NodeId, Key, Expected, NewVal, TimeoutMs) ->
    result_bool(client_call(Cluster, NodeId, {clientwrite, al_vec([cas, Key, Expected, NewVal])}, TimeoutMs)).

%% Split the transport into group-a, group-b, and a third group of all unlisted nodes.
% !caps: !actors
% -spec raft_partition(raftcluster(), list(integer()), list(integer())) -> boolean().
raft_partition(Cluster, GroupA, GroupB) ->
    result_bool(rcall(Cluster, routerpartition, [GroupA, GroupB])).

%% Restore full transport connectivity.
% !caps: !actors
% -spec raft_heal(raftcluster()) -> boolean().
raft_heal(Cluster) ->
    result_bool(rcall(Cluster, routerheal, [])).

%% Crash one replica: it stops participating but keeps persistent state for restart.
% !caps: !actors
% -spec raft_kill_node(raftcluster(), integer()) -> boolean().
raft_kill_node(Cluster, Id) ->
    result_bool(rcall(Cluster, routeralive, [Id, nil])).

%% Restart one replica; it catches up from AppendEntries or an InstallSnapshot.
% !caps: !actors
% -spec raft_restart_node(raftcluster(), integer()) -> boolean().
raft_restart_node(Cluster, Id) ->
    result_bool(rcall(Cluster, routeralive, [Id, true])).

%% Enable deterministic transport chaos: drop, duplicate, or reorder every k-th peer RPC (0 = off).
% !caps: !actors
% -spec raft_set_chaos(raftcluster(), integer(), integer(), integer()) -> boolean().
raft_set_chaos(Cluster, DropEvery, DupEvery, ReorderEvery) ->
    result_bool(rcall(Cluster, routerchaos, [DropEvery, DupEvery, ReorderEvery])).

%% Return #(forwarded dropped duplicated reordered) peer RPC counters, or nil on timeout.
% !caps: !actors
% -spec raft_chaos_stats(raftcluster()) -> {integer(), integer(), integer(), integer()} | nil.
raft_chaos_stats(Cluster) ->
    rcall_as(Cluster, routerstats, nil, nil, {resstats, f, d, u, r}, al_vec([f, d, u, r])).

%% Return the discovered majority-backed leader id, or -1 while none is known.
% !caps: !actors
% -spec raft_leader(raftcluster()) -> integer().
raft_leader(Cluster) ->
    rcall_as(Cluster, routerleader, nil, -1, {resleader, id}, id).

%% Poll for a majority-backed leader for up to timeout-ms, returning its id or -1.
% !caps: !actors
% -spec raft_await_leader(raftcluster(), integer()) -> integer().
raft_await_leader(Cluster, TimeoutMs) ->
    Lid = raft_leader(Cluster),
    case ((Lid >= 0) orelse (TimeoutMs =< 0)) of
        true -> Lid;
        false ->
            sleep_ms(10),
            raft_await_leader(Cluster, al_wrap((TimeoutMs - 10)))
    end.

%% Return a snapshot of one replica's Raft state (alive is nil while crashed), or nil.
% !caps: !actors
% -spec raft_node_state(raftcluster(), integer()) -> raftnodestate() | nil.
raft_node_state(Cluster, Id) ->
    rcall_as(Cluster, routerinspect, Id(), nil, {resstate, st}, st).

%% Compact the discovered leader at lastApplied; lagging peers then receive InstallSnapshot.
% !caps: !actors
% -spec raft_snapshot(raftcluster()) -> boolean().
raft_snapshot(Cluster) ->
    result_bool(rcall(Cluster, routersnapshot, [])).

%% Stop the router and every replica actor.
% !caps: !actors
% -spec raft_cluster_stop(raftcluster()) -> boolean().
raft_cluster_stop(Cluster) ->
    result_bool(rcall(Cluster, routerstop, [])).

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

