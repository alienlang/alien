% [Alien pure view (erlang) | 91 fns, 8 structs | 32 effectful]
% effects: spawn=1
-module(acr_swim).
-export([swim_incarnation_max/0, swim_dead_cap/0, swim_relay_cap/0, swim_dead_retention_ns/1, swim_default_config/0, swim_state_tick/2, swim_state_handle/3, swim_state_new/4, swim_state_members/1, swim_state_member/2, swim_state_incarnation/1, swim_state_probe_phase/1, swim_state_probe_target/1, swim_state_probe_seq/1, swim_state_relay_count/1, swim_state_next_tick_ns/1, swim_start_opts/2, swim_start/1, swim_join/2, swim_members/1, swim_alive_members/1, swim_gossip_state/3, swim_get_state/2, swim_inject_suspect/3, swim_crash_node/1, swim_stop/1]).
-export_type([swimpid/0]).

%% Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts).
-record(swimconfig, {period_ms, ack_timeout_ms, indirect_timeout_ms, suspect_timeout_ms, indirect_k, gossip_fanout}).

%% Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE).
-record(swimmember, {id, node_pid, status, incarnation, since_ns}).

%% Compact membership rumor piggybacked on SWIM protocol messages.
-record(swimrumor, {id, node_pid, status, incarnation}).

%% Active failure-detector probe tracking for the current probe phase.
-record(swimprobe, {phase, seq, target_id, target_pid, deadline_ns}).

%% Outstanding ping-req relay accepted by this node as an indirect-probe helper.
-record(swimrelay, {seq, target_id, target_pid, requester, deadline_ns}).

%% Full immutable state threaded through the tail-recursive SWIM actor loop.
-record(swimstate, {id, me, cfg, incarnation, members, crdts, probe, next_seq, next_probe_ns, rng, relays, next_tick_ns, probe_cursor}).

%% Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof.
%% -type swimstatus() :: alive | suspect | dead.

%% Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK.
%% -type swimphase() :: idle | direct | indirect.

%% Positive protocol timing in milliseconds (a zero period or timeout would spin the detector).
% refine ms: (> ms 0)
%% -type swimms() :: integer().

%% Non-negative peer count for indirect-probe helpers and gossip fanout.
% refine k: (>= k 0)
%% -type swimfanout() :: integer().

%% Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max).
% refine n: (and (>= n 0) (<= n 1152921504606846975))
%% -type swiminc() :: integer().

%% Synchronous replies sent by a SWIM node actor back to API callers.
%% -type swimreply() :: {swimok, pid()} | {swimrejected, pid(), string()} | {swimmembersans, pid(), list(swimmember())} | {swimaliveans, pid(), list(string())} | {swimstateans, pid(), acr_crdt:crdtval() | nil} | {swimstopped, pid()}.

%% Typed protocol and control messages handled by a SWIM node actor.
%% -type swimmsg() :: {swimping, integer(), string(), pid(), list(swimrumor()), #{string() => string()}} | {swimack, integer(), string(), pid(), list(swimrumor()), #{string() => string()}} | {swimpingreq, integer(), string(), pid(), pid(), list(swimrumor())} | {swimindirectping, integer(), pid(), pid()} | {swimindirectack, integer(), string(), pid(), pid()} | {swimgossip, list(swimrumor()), #{string() => string()}} | {swimjoinreq, pid(), pid()} | {swimjoinhello, string(), pid(), integer(), list(swimrumor()), #{string() => string()}} | {swimmembersreq, pid()} | {swimalivereq, pid()} | {swimupdatecrdt, string(), acr_crdt:crdtval(), pid()} | {swimgetcrdt, string(), pid()} | {swiminjectsuspect, string(), integer(), pid()} | {swimcrash, pid()} | {swimstop, pid()}.

%% Typed handle to a running SWIM node actor.
-type swimpid() :: pid().

% module acr_swim

make_swimconfig(PeriodMs, AckTimeoutMs, IndirectTimeoutMs, SuspectTimeoutMs, IndirectK, GossipFanout) -> #swimconfig{period_ms = PeriodMs, ack_timeout_ms = AckTimeoutMs, indirect_timeout_ms = IndirectTimeoutMs, suspect_timeout_ms = SuspectTimeoutMs, indirect_k = IndirectK, gossip_fanout = GossipFanout}.
swimconfig_p(X) -> is_record(X, swimconfig).
swimconfig_period_ms(#swimconfig{period_ms = Val}) -> Val.
swimconfig_with_period_ms(Rec, Val) -> Rec#swimconfig{period_ms = Val}.
swimconfig_ack_timeout_ms(#swimconfig{ack_timeout_ms = Val}) -> Val.
swimconfig_with_ack_timeout_ms(Rec, Val) -> Rec#swimconfig{ack_timeout_ms = Val}.
swimconfig_indirect_timeout_ms(#swimconfig{indirect_timeout_ms = Val}) -> Val.
swimconfig_with_indirect_timeout_ms(Rec, Val) -> Rec#swimconfig{indirect_timeout_ms = Val}.
swimconfig_suspect_timeout_ms(#swimconfig{suspect_timeout_ms = Val}) -> Val.
swimconfig_with_suspect_timeout_ms(Rec, Val) -> Rec#swimconfig{suspect_timeout_ms = Val}.
swimconfig_indirect_k(#swimconfig{indirect_k = Val}) -> Val.
swimconfig_with_indirect_k(Rec, Val) -> Rec#swimconfig{indirect_k = Val}.
swimconfig_gossip_fanout(#swimconfig{gossip_fanout = Val}) -> Val.
swimconfig_with_gossip_fanout(Rec, Val) -> Rec#swimconfig{gossip_fanout = Val}.

make_swimmember(Id, NodePid, Status, Incarnation, SinceNs) -> #swimmember{id = Id, node_pid = NodePid, status = Status, incarnation = Incarnation, since_ns = SinceNs}.
swimmember_p(X) -> is_record(X, swimmember).
swimmember_id(#swimmember{id = Val}) -> Val.
swimmember_with_id(Rec, Val) -> Rec#swimmember{id = Val}.
swimmember_node_pid(#swimmember{node_pid = Val}) -> Val.
swimmember_with_node_pid(Rec, Val) -> Rec#swimmember{node_pid = Val}.
swimmember_status(#swimmember{status = Val}) -> Val.
swimmember_with_status(Rec, Val) -> Rec#swimmember{status = Val}.
swimmember_incarnation(#swimmember{incarnation = Val}) -> Val.
swimmember_with_incarnation(Rec, Val) -> Rec#swimmember{incarnation = Val}.
swimmember_since_ns(#swimmember{since_ns = Val}) -> Val.
swimmember_with_since_ns(Rec, Val) -> Rec#swimmember{since_ns = Val}.

make_swimrumor(Id, NodePid, Status, Incarnation) -> #swimrumor{id = Id, node_pid = NodePid, status = Status, incarnation = Incarnation}.
swimrumor_p(X) -> is_record(X, swimrumor).
swimrumor_id(#swimrumor{id = Val}) -> Val.
swimrumor_with_id(Rec, Val) -> Rec#swimrumor{id = Val}.
swimrumor_node_pid(#swimrumor{node_pid = Val}) -> Val.
swimrumor_with_node_pid(Rec, Val) -> Rec#swimrumor{node_pid = Val}.
swimrumor_status(#swimrumor{status = Val}) -> Val.
swimrumor_with_status(Rec, Val) -> Rec#swimrumor{status = Val}.
swimrumor_incarnation(#swimrumor{incarnation = Val}) -> Val.
swimrumor_with_incarnation(Rec, Val) -> Rec#swimrumor{incarnation = Val}.

make_swimprobe(Phase, Seq, TargetId, TargetPid, DeadlineNs) -> #swimprobe{phase = Phase, seq = Seq, target_id = TargetId, target_pid = TargetPid, deadline_ns = DeadlineNs}.
swimprobe_p(X) -> is_record(X, swimprobe).
swimprobe_phase(#swimprobe{phase = Val}) -> Val.
swimprobe_with_phase(Rec, Val) -> Rec#swimprobe{phase = Val}.
swimprobe_seq(#swimprobe{seq = Val}) -> Val.
swimprobe_with_seq(Rec, Val) -> Rec#swimprobe{seq = Val}.
swimprobe_target_id(#swimprobe{target_id = Val}) -> Val.
swimprobe_with_target_id(Rec, Val) -> Rec#swimprobe{target_id = Val}.
swimprobe_target_pid(#swimprobe{target_pid = Val}) -> Val.
swimprobe_with_target_pid(Rec, Val) -> Rec#swimprobe{target_pid = Val}.
swimprobe_deadline_ns(#swimprobe{deadline_ns = Val}) -> Val.
swimprobe_with_deadline_ns(Rec, Val) -> Rec#swimprobe{deadline_ns = Val}.

make_swimrelay(Seq, TargetId, TargetPid, Requester, DeadlineNs) -> #swimrelay{seq = Seq, target_id = TargetId, target_pid = TargetPid, requester = Requester, deadline_ns = DeadlineNs}.
swimrelay_p(X) -> is_record(X, swimrelay).
swimrelay_seq(#swimrelay{seq = Val}) -> Val.
swimrelay_with_seq(Rec, Val) -> Rec#swimrelay{seq = Val}.
swimrelay_target_id(#swimrelay{target_id = Val}) -> Val.
swimrelay_with_target_id(Rec, Val) -> Rec#swimrelay{target_id = Val}.
swimrelay_target_pid(#swimrelay{target_pid = Val}) -> Val.
swimrelay_with_target_pid(Rec, Val) -> Rec#swimrelay{target_pid = Val}.
swimrelay_requester(#swimrelay{requester = Val}) -> Val.
swimrelay_with_requester(Rec, Val) -> Rec#swimrelay{requester = Val}.
swimrelay_deadline_ns(#swimrelay{deadline_ns = Val}) -> Val.
swimrelay_with_deadline_ns(Rec, Val) -> Rec#swimrelay{deadline_ns = Val}.

make_swimstate(Id, Me, Cfg, Incarnation, Members, Crdts, Probe, NextSeq, NextProbeNs, Rng, Relays, NextTickNs, ProbeCursor) -> #swimstate{id = Id, me = Me, cfg = Cfg, incarnation = Incarnation, members = Members, crdts = Crdts, probe = Probe, next_seq = NextSeq, next_probe_ns = NextProbeNs, rng = Rng, relays = Relays, next_tick_ns = NextTickNs, probe_cursor = ProbeCursor}.
swimstate_p(X) -> is_record(X, swimstate).
swimstate_id(#swimstate{id = Val}) -> Val.
swimstate_with_id(Rec, Val) -> Rec#swimstate{id = Val}.
swimstate_me(#swimstate{me = Val}) -> Val.
swimstate_with_me(Rec, Val) -> Rec#swimstate{me = Val}.
swimstate_cfg(#swimstate{cfg = Val}) -> Val.
swimstate_with_cfg(Rec, Val) -> Rec#swimstate{cfg = Val}.
swimstate_incarnation(#swimstate{incarnation = Val}) -> Val.
swimstate_with_incarnation(Rec, Val) -> Rec#swimstate{incarnation = Val}.
swimstate_members(#swimstate{members = Val}) -> Val.
swimstate_with_members(Rec, Val) -> Rec#swimstate{members = Val}.
swimstate_crdts(#swimstate{crdts = Val}) -> Val.
swimstate_with_crdts(Rec, Val) -> Rec#swimstate{crdts = Val}.
swimstate_probe(#swimstate{probe = Val}) -> Val.
swimstate_with_probe(Rec, Val) -> Rec#swimstate{probe = Val}.
swimstate_next_seq(#swimstate{next_seq = Val}) -> Val.
swimstate_with_next_seq(Rec, Val) -> Rec#swimstate{next_seq = Val}.
swimstate_next_probe_ns(#swimstate{next_probe_ns = Val}) -> Val.
swimstate_with_next_probe_ns(Rec, Val) -> Rec#swimstate{next_probe_ns = Val}.
swimstate_rng(#swimstate{rng = Val}) -> Val.
swimstate_with_rng(Rec, Val) -> Rec#swimstate{rng = Val}.
swimstate_relays(#swimstate{relays = Val}) -> Val.
swimstate_with_relays(Rec, Val) -> Rec#swimstate{relays = Val}.
swimstate_next_tick_ns(#swimstate{next_tick_ns = Val}) -> Val.
swimstate_with_next_tick_ns(Rec, Val) -> Rec#swimstate{next_tick_ns = Val}.
swimstate_probe_cursor(#swimstate{probe_cursor = Val}) -> Val.
swimstate_with_probe_cursor(Rec, Val) -> Rec#swimstate{probe_cursor = Val}.

%% Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped.
% -spec swim_incarnation_max() -> integer().
swim_incarnation_max() ->
    1152921504606846975.

%% Maximum DEAD tombstones retained in the membership table (oldest retired first).
% -spec swim_dead_cap() -> integer().
swim_dead_cap() ->
    256.

%% Maximum outstanding ping-req relays a helper tracks; further requests are dropped.
% -spec swim_relay_cap() -> integer().
swim_relay_cap() ->
    64.

%% DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow.
% -spec swim_dead_retention_ns(swimconfig()) -> integer().
swim_dead_retention_ns(Cfg) ->
    Ms0 = swimconfig_suspect_timeout_ms(Cfg),
    Ms = case (Ms0 =< 0) of
        true -> 0;
        false -> case (Ms0 > 2882303761) of
            true -> 2882303761;
            false -> Ms0
        end
    end,
    al_wrap((al_wrap((20 * Ms)) * 1000000)).

%% Return default SWIM protocol timings suitable for local and emulated clusters.
% -spec swim_default_config() -> swimconfig().
swim_default_config() ->
    make_swimconfig(40, 60, 80, 300, 3, 3).

%% Construct an idle SwimProbe sentinel.
% local
% -spec idle_probe() -> swimprobe().
idle_probe() ->
    make_swimprobe(idle, 0, "", nil, 0).

%% Emit one SwimState construction, copying all fields not explicitly replaced by an update.
% @macro
swim_copy_state(St, Updates) ->
    FieldValue = fun(Self, Field, Xs) -> case (Xs =:= nil orelse Xs =:= []) of
            true -> al_cdr(Field);
            false -> case (al_car(Field) =:= al_car(al_car(Xs))) of
                true -> al_car(al_cdr(al_car(Xs)));
                false -> Self(Self, Field, al_cdr(Xs))
            end
        end end,
    Fields = fun(Self_1, Xs_1, Acc) -> case (Xs_1 =:= nil orelse Xs_1 =:= []) of
            true -> lists:reverse(Acc);
            false -> Self_1(Self_1, al_cdr(Xs_1), al_cons(FieldValue(FieldValue, al_car(Xs_1), Updates), Acc))
        end end,
    (['make-swimstate'] ++ Fields(Fields, [[id, 'swimstate-id', St], [me, 'swimstate-me', St], [cfg, 'swimstate-cfg', St], [incarnation, 'swimstate-incarnation', St], [members, 'swimstate-members', St], [crdts, 'swimstate-crdts', St], [probe, 'swimstate-probe', St], ['next-seq', 'swimstate-next-seq', St], ['next-probe-ns', 'swimstate-next-probe-ns', St], [rng, 'swimstate-rng', St], [relays, 'swimstate-relays', St], ['next-tick-ns', 'swimstate-next-tick-ns', St], ['probe-cursor', 'swimstate-probe-cursor', St]], nil)).

%% Replace the membership map without changing other state.
% local
% -spec with_members(swimstate(), #{string() => swimmember()}) -> swimstate().
with_members(St, M) ->
    swim_copy_state(St, [members(M)]).

%% Commit the new incarnation and membership map together during self-refutation.
% local
% -spec with_inc_members(swimstate(), integer(), #{string() => swimmember()}) -> swimstate().
with_inc_members(St, Inc, M) ->
    swim_copy_state(St, [incarnation(Inc), members(M)]).

%% Replace the local CRDT map after a gossip merge or update.
% local
% -spec with_crdts(swimstate(), #{string() => acr_crdt:crdtval()}) -> swimstate().
with_crdts(St, Cm) ->
    swim_copy_state(St, [crdts(Cm)]).

%% Replace the outstanding probe record.
% local
% -spec with_probe(swimstate(), swimprobe()) -> swimstate().
with_probe(St, Pr) ->
    swim_copy_state(St, [probe(Pr)]).

%% Advance the stored PRNG state.
% local
% -spec with_rng(swimstate(), integer()) -> swimstate().
with_rng(St, Rng) ->
    swim_copy_state(St, [Rng(Rng)]).

%% Replace the outstanding ping-req relays.
% local
% -spec with_relays(swimstate(), list(swimrelay())) -> swimstate().
with_relays(St, Rs) ->
    swim_copy_state(St, [relays(Rs)]).

%% Record the probe, next sequence and deadline, and PRNG state for a new round.
% local
% -spec with_probe_round(swimstate(), swimprobe(), integer(), integer(), integer()) -> swimstate().
with_probe_round(St, Pr, Seq, NextP, Rng) ->
    swim_copy_state(St, [probe(Pr), next_seq(Seq), next_probe_ns(NextP), Rng(Rng)]).

%% Advance the round-robin probe cursor to the last probed member.
% local
% -spec with_cursor(swimstate(), string()) -> swimstate().
with_cursor(St, C) ->
    swim_copy_state(St, [probe_cursor(C)]).

%% Set the monotonic deadline for the next tick.
% local
% -spec with_next_tick(swimstate(), integer()) -> swimstate().
with_next_tick(St, TNs) ->
    swim_copy_state(St, [next_tick_ns(TNs)]).

%% Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
%% since the low bits of a power-of-two LCG have tiny periods).
% local
% -spec next_rng(integer()) -> integer().
next_rng(Seed) ->
    (al_wrap((al_wrap((Seed * 1103515245)) + 12345)) band 2147483647).

%% Compute an initial non-zero PRNG seed from node id bytes.
% local
% -spec hash_str_loop(string(), integer(), integer(), integer()) -> integer().
hash_str_loop(S, I, N, Acc) ->
    case (I >= N) of
        true ->
            case (Acc =:= 0) of
                true -> 1;
                false -> Acc
            end;
        false ->
            hash_str_loop(
                S,
                al_wrap((I + 1)),
                N,
                (al_wrap((al_wrap((Acc * 33)) + al_at(S, I))) band 2147483647)
            )
    end.

%% Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored).
% local
% -spec rumor_status(atom()) -> swimstatus() | nil.
rumor_status(St) ->
    case St of
        alive -> alive;
        suspect -> suspect;
        dead -> dead;
        _ -> nil
    end.

%% Precedence rank of a member status (alive < suspect < dead) for equal-incarnation merges.
% local
% -spec status_rank(swimstatus()) -> integer().
status_rank(St) ->
    case St of
        alive -> 0;
        suspect -> 1;
        dead -> 2;
        _ -> nil
    end.

%% Convert non-negative milliseconds to nanoseconds, clamped against 61-bit fixnum overflow.
% local
% -spec ms_to_ns(integer()) -> integer().
ms_to_ns(Ms) ->
    case (Ms =< 0) of
        true -> 0;
        false -> case (Ms > 57646075230) of
            true -> 57646075230000000;
            false -> al_wrap((Ms * 1000000))
        end
    end.

%% Return the minimum of two fixnums.
% local
% -spec fx_min(integer(), integer()) -> integer().
fx_min(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Collect all SwimMember records from map m over keys ks.
% local
% -spec collect_members_loop(list(string()), #{string() => swimmember()}, list(swimmember())) -> list(swimmember()).
collect_members_loop(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> collect_members_loop(al_cdr(Ks), M, al_cons(maps:get(al_car(Ks), M, nil), Acc))
    end.

%% Collect ids of all members currently in 'alive status.
% local
% -spec collect_alive_ids_loop(list(string()), #{string() => swimmember()}, list(string())) -> list(string()).
collect_alive_ids_loop(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Mb = maps:get(al_car(Ks), M, nil),
            collect_alive_ids_loop(
                al_cdr(Ks),
                M,
                case (swimmember_status(Mb) =:= alive) of
                    true -> al_cons(swimmember_id(Mb), Acc);
                    false -> Acc
                end
            )
    end.

%% Build a rumor list snapshot from the current membership map.
% local
% -spec build_rumors_loop(list(string()), #{string() => swimmember()}, list(swimrumor())) -> list(swimrumor()).
build_rumors_loop(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Mb = maps:get(al_car(Ks), M, nil),
            build_rumors_loop(
                al_cdr(Ks),
                M,
                al_cons(make_swimrumor(
                    swimmember_id(Mb),
                    swimmember_node_pid(Mb),
                    swimmember_status(Mb),
                    swimmember_incarnation(Mb)
                ), Acc)
            )
    end.

%% Build full membership rumor snapshot for piggybacking.
% local
% -spec state_rumors(swimstate()) -> list(swimrumor()).
state_rumors(St) ->
    M = swimstate_members(St),
    build_rumors_loop(maps:keys(M), M, nil).

%% Encode all local CRDT states into a wire map (key -> encoded string).
% local
% -spec encode_crdts_loop(list(string()), #{string() => acr_crdt:crdtval()}, #{string() => string()}) -> #{string() => string()}.
encode_crdts_loop(Ks, Cm, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            encode_crdts_loop(al_cdr(Ks), Cm, al_put(Acc, K, acr_crdt:crdt_encode(maps:get(K, Cm, nil))))
    end.

%% Produce wire-encoded snapshot of all CRDT keys on this node.
% local
% -spec state_crdt_wire(swimstate()) -> #{string() => string()}.
state_crdt_wire(St) ->
    Cm = swimstate_crdts(St),
    encode_crdts_loop(maps:keys(Cm), Cm, #{}).

%% Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped).
% local
% -spec merge_crdt_wire_loop(list(string()), #{string() => string()}, #{string() => acr_crdt:crdtval()}) -> #{string() => acr_crdt:crdtval()}.
merge_crdt_wire_loop(Ks, Wire, Cm) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Cm;
        false ->
            K = al_car(Ks),
            Dec = acr_crdt:crdt_decode(maps:get(K, Wire, nil)),
            case (Dec =:= nil orelse Dec =:= []) of
                true -> merge_crdt_wire_loop(al_cdr(Ks), Wire, Cm);
                false ->
                    Nv = case maps:is_key(K, Cm) of
                        true -> acr_crdt:crdt_merge(maps:get(K, Cm, nil), Dec);
                        false -> Dec
                    end,
                    merge_crdt_wire_loop(al_cdr(Ks), Wire, al_put(Cm, K, Nv))
            end
    end.

%% Merge an incoming CRDT wire map into SwimState.
% local
% -spec merge_crdt_wire(swimstate(), #{string() => string()}) -> swimstate().
merge_crdt_wire(St, Wire) ->
    Ks = maps:keys(Wire),
    case (Ks =:= nil orelse Ks =:= []) of
        true -> St;
        false -> with_crdts(St, merge_crdt_wire_loop(Ks, Wire, swimstate_crdts(St)))
    end.

%% Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2.
% local
% -spec collect_peers_loop(list(string()), #{string() => swimmember()}, string(), string(), boolean(), list(swimmember())) -> list(swimmember()).
collect_peers_loop(Ks, M, Skip1, Skip2, OnlyAlive, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            Mb = maps:get(K, M, nil),
            St = swimmember_status(Mb),
            Ok = case (not (K =:= Skip1)) of
                true ->
                    case (not (K =:= Skip2)) of
                        true ->
                            case al_truthy(OnlyAlive) of
                                true -> (St =:= alive);
                                false -> (not (St =:= dead))
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            collect_peers_loop(
                al_cdr(Ks),
                M,
                Skip1,
                Skip2,
                OnlyAlive,
                case al_truthy(Ok) of
                    true -> al_cons(Mb, Acc);
                    false -> Acc
                end
            )
    end.

%% Return the nth element of a non-empty SwimMember list (0-indexed).
% local
% -spec nth_member(list(swimmember()), integer()) -> swimmember().
nth_member(Xs, Idx) ->
    case ((Idx =< 0) orelse al_null(al_cdr(Xs))) of
        true -> al_car(Xs);
        false -> nth_member(al_cdr(Xs), al_wrap((Idx - 1)))
    end.

%% Remove the element at idx from a SwimMember list.
% local
% -spec remove_nth_member(list(swimmember()), integer(), list(swimmember())) -> list(swimmember()).
remove_nth_member(Xs, Idx, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (Idx =:= 0) of
            true -> case (Acc =:= nil orelse Acc =:= []) of
                true -> al_cdr(Xs);
                false -> remove_nth_member(al_cdr(Xs), -1, Acc)
            end;
            false -> remove_nth_member(al_cdr(Xs), al_wrap((Idx - 1)), al_cons(al_car(Xs), Acc))
        end
    end.

%% Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng).
% local
% -spec pick_k_members(list(swimmember()), integer(), integer(), list(swimmember())) -> {list(swimmember()), integer()}.
pick_k_members(Pool, K, Rng, Acc) ->
    Plen = al_len(Pool),
    case ((K =< 0) orelse (Plen =:= 0)) of
        true -> al_cons(Acc, Rng);
        false ->
            R1 = next_rng(Rng),
            Idx = al_mod(al_wrap(al_div(R1, 65536)), Plen),
            Chosen = nth_member(Pool, Idx),
            Rest = remove_nth_member(Pool, Idx, nil),
            pick_k_members(Rest, al_wrap((K - 1)), R1, al_cons(Chosen, Acc))
    end.

%% Send a SwimMsg to each member in xs.
% local
% !caps: !actors
% -spec send_to_members(list(swimmember()), swimmsg()) -> boolean().
send_to_members(Xs, Msg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            (swimmember_node_pid(al_car(Xs)) ! Msg),
            send_to_members(al_cdr(Xs), Msg)
    end.

%% Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng.
% local
% !caps: !actors
% -spec gossip_to_peers(swimstate(), list(swimrumor()), #{string() => string()}, integer()) -> integer().
gossip_to_peers(St, Rumors, Wire, Fanout) ->
    Peers = collect_peers_loop(
        maps:keys(swimstate_members(St)),
        swimstate_members(St),
        swimstate_id(St),
        "",
        nil,
        nil
    ),
    Picked = pick_k_members(Peers, Fanout, swimstate_rng(St), nil),
    send_to_members(al_car(Picked), {swimgossip, Rumors, Wire}),
    al_cdr(Picked).

%% Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE.
% local
% !caps: !actors
% -spec refute_self(swimstate(), integer()) -> swimstate().
refute_self(St, Rinc) ->
    MyId = swimstate_id(St),
    NewInc = al_wrap((Rinc + 1)),
    SelfMb = make_swimmember(MyId, swimstate_me(St), alive, NewInc, 0),
    M2 = al_put(swimstate_members(St), MyId, SelfMb),
    St2 = with_inc_members(St, NewInc, M2),
    RefuteRumor = make_swimrumor(MyId, swimstate_me(St), alive, NewInc),
    Rng2 = gossip_to_peers(St2, [RefuteRumor], state_crdt_wire(St2), al_wrap((1 + al_len(maps:keys(M2))))),
    with_rng(St2, Rng2).

%% Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
%% ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
%% record starts a fresh since-ns timer.
% local
% !caps: !actors
% -spec apply_rumor(swimstate(), swimrumor(), integer()) -> swimstate().
apply_rumor(St, R, Now) ->
    Rst = rumor_status(swimrumor_status(R)),
    Rinc = swimrumor_incarnation(R),
    case ((Rst =:= nil orelse Rst =:= []) orelse (Rinc < 0) orelse (Rinc > swim_incarnation_max())) of
        true -> St;
        false -> apply_known_rumor(St, R, Rst, Rinc, Now)
    end.

%% Merge a rumor whose status and incarnation were already validated by apply-rumor.
% local
% !caps: !actors
% -spec apply_known_rumor(swimstate(), swimrumor(), swimstatus(), swiminc(), integer()) -> swimstate().
apply_known_rumor(St, R, Rst, Rinc, Now) ->
    MyId = swimstate_id(St),
    Rid = swimrumor_id(R),
    Rpid = swimrumor_node_pid(R),
    case (Rid =:= MyId) of
        true -> case ((not (Rst =:= alive)) andalso
            (Rinc >= swimstate_incarnation(St)) andalso
            (Rinc < swim_incarnation_max())) of
            true -> refute_self(St, Rinc);
            false -> St
        end;
        false -> Members = swimstate_members(St),
        Since = case (Rst =:= alive) of
            true -> 0;
            false -> Now
        end,
        case (not maps:is_key(Rid, Members)) of
            true ->
                case (Rst =:= dead) of
                    true -> St;
                    false -> with_members(St, al_put(Members, Rid, make_swimmember(Rid, Rpid, Rst, Rinc, Since)))
                end;
            false ->
                Cur = maps:get(Rid, Members, nil),
                CurInc = swimmember_incarnation(Cur),
                Wins = ((Rinc > CurInc) orelse
                    ((Rinc =:= CurInc) andalso (status_rank(Rst) > status_rank(swimmember_status(Cur))))),
                case al_truthy(Wins) of
                    true -> with_members(St, al_put(Members, Rid, make_swimmember(Rid, Rpid, Rst, Rinc, Since)));
                    false -> St
                end
        end
    end.

%% Apply a list of SwimRumors sequentially into SwimState.
% local
% !caps: !actors
% -spec apply_rumors(swimstate(), list(swimrumor()), integer()) -> swimstate().
apply_rumors(St, Rs, Now) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> St;
        false -> apply_rumors(apply_rumor(St, al_car(Rs), Now), al_cdr(Rs), Now)
    end.

%% Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged.
% local
% !caps: !actors
% -spec mark_suspect(swimstate(), string(), integer()) -> swimstate().
mark_suspect(St, TargetId, Now) ->
    Members = swimstate_members(St),
    case (not maps:is_key(TargetId, Members)) of
        true -> St;
        false ->
            Cur = maps:get(TargetId, Members, nil),
            case (not (swimmember_status(Cur) =:= alive)) of
                true -> St;
                false ->
                    Inc = swimmember_incarnation(Cur),
                    Tpid = swimmember_node_pid(Cur),
                    St2 = with_members(St, al_put(Members, TargetId, make_swimmember(TargetId, Tpid, suspect, Inc, Now))),
                    Rumor = make_swimrumor(TargetId, Tpid, suspect, Inc),
                    Rng2 = gossip_to_peers(St2, [Rumor], state_crdt_wire(St2), swimconfig_gossip_fanout(swimstate_cfg(St2))),
                    with_rng(St2, Rng2)
            end
    end.

%% Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors.
% local
% -spec promote_suspects_loop(list(string()), #{string() => swimmember()}, string(), integer(), integer(), list(swimrumor())) -> {#{string() => swimmember()}, list(swimrumor())}.
promote_suspects_loop(Ks, M, MyId, Now, SusTmoNs, Promoted) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(M, Promoted);
        false ->
            K = al_car(Ks),
            Mb = maps:get(K, M, nil),
            case ((not (K =:= MyId)) andalso
                (swimmember_status(Mb) =:= suspect) andalso
                (al_wrap((Now - swimmember_since_ns(Mb))) >= SusTmoNs)) of
                true ->
                    Mb2 = make_swimmember(K, swimmember_node_pid(Mb), dead, swimmember_incarnation(Mb), Now),
                    R = make_swimrumor(K, swimmember_node_pid(Mb), dead, swimmember_incarnation(Mb)),
                    promote_suspects_loop(al_cdr(Ks), al_put(M, K, Mb2), MyId, Now, SusTmoNs, al_cons(R, Promoted));
                false -> promote_suspects_loop(al_cdr(Ks), M, MyId, Now, SusTmoNs, Promoted)
            end
    end.

%% Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors.
% local
% !caps: !actors
% -spec check_suspect_timeouts(swimstate(), integer()) -> swimstate().
check_suspect_timeouts(St, Now) ->
    SusNs = ms_to_ns(swimconfig_suspect_timeout_ms(swimstate_cfg(St))),
    M = swimstate_members(St),
    Res = promote_suspects_loop(maps:keys(M), M, swimstate_id(St), Now, SusNs, nil),
    DeadRs = al_cdr(Res),
    case (DeadRs =:= nil orelse DeadRs =:= []) of
        true -> St;
        false ->
            St2 = with_members(St, al_car(Res)),
            Rng2 = gossip_to_peers(St2, DeadRs, state_crdt_wire(St2), swimconfig_gossip_fanout(swimstate_cfg(St2))),
            with_rng(St2, Rng2)
    end.

%% Remove DEAD records (other than self) that have been dead for at least retention-ns.
% local
% -spec drop_expired_dead(list(string()), #{string() => swimmember()}, string(), integer(), integer()) -> #{string() => swimmember()}.
drop_expired_dead(Ks, M, MyId, Now, RetentionNs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            Mb = maps:get(K, M, nil),
            drop_expired_dead(
                al_cdr(Ks),
                case ((not (K =:= MyId)) andalso
                    (swimmember_status(Mb) =:= dead) andalso
                    (al_wrap((Now - swimmember_since_ns(Mb))) >= RetentionNs)) of
                    true -> maps:remove(K, M);
                    false -> M
                end,
                MyId,
                Now,
                RetentionNs
            )
    end.

%% Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id).
% local
% -spec oldest_dead_loop(list(string()), #{string() => swimmember()}, integer(), string(), integer()) -> {integer(), string()}.
oldest_dead_loop(Ks, M, Cnt, BestId, BestNs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Cnt, BestId);
        false ->
            Mb = maps:get(al_car(Ks), M, nil),
            case (swimmember_status(Mb) =:= dead) of
                true ->
                    case ((Cnt =:= 0) orelse (swimmember_since_ns(Mb) < BestNs)) of
                        true -> oldest_dead_loop(al_cdr(Ks), M, al_wrap((Cnt + 1)), al_car(Ks), swimmember_since_ns(Mb));
                        false -> oldest_dead_loop(al_cdr(Ks), M, al_wrap((Cnt + 1)), BestId, BestNs)
                    end;
                false -> oldest_dead_loop(al_cdr(Ks), M, Cnt, BestId, BestNs)
            end
    end.

%% Retire the oldest DEAD records until at most swim-dead-cap tombstones remain.
% local
% -spec cap_dead(#{string() => swimmember()}) -> #{string() => swimmember()}.
cap_dead(M) ->
    R = oldest_dead_loop(maps:keys(M), M, 0, "", 0),
    case (al_car(R) =< swim_dead_cap()) of
        true -> M;
        false -> cap_dead(maps:remove(al_cdr(R), M))
    end.

%% Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded.
% local
% -spec retire_dead(swimstate(), integer()) -> swimstate().
retire_dead(St, Now) ->
    M = swimstate_members(St),
    M2 = cap_dead(drop_expired_dead(maps:keys(M), M, swimstate_id(St), Now, swim_dead_retention_ns(swimstate_cfg(St)))),
    case (al_len(maps:keys(M2)) =:= al_len(maps:keys(M))) of
        true -> St;
        false -> with_members(St, M2)
    end.

%% Keep only relays whose deadline has not passed.
% local
% -spec live_relays(list(swimrelay()), integer(), list(swimrelay())) -> list(swimrelay()).
live_relays(Rs, Now, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false -> case (Now < swimrelay_deadline_ns(al_car(Rs))) of
            true -> live_relays(al_cdr(Rs), Now, al_cons(al_car(Rs), Acc));
            false -> live_relays(al_cdr(Rs), Now, Acc)
        end
    end.

%% Drop expired ping-req relays.
% local
% -spec expire_relays(swimstate(), integer()) -> swimstate().
expire_relays(St, Now) ->
    case al_null(swimstate_relays(St)) of
        true -> St;
        false -> with_relays(St, live_relays(swimstate_relays(St), Now, nil))
    end.

%% Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1).
% local
% -spec ns_add(integer(), integer()) -> integer().
ns_add(A, B) ->
    Mx = swim_incarnation_max(),
    case (B =< 0) of
        true -> A;
        false -> case (A >= al_wrap((Mx - B))) of
            true -> Mx;
            false -> al_wrap((A + B))
        end
    end.

%% Overflow-safe non-negative nanosecond difference deadline - now saturated at 2^60 - 1 (0 when deadline <= now).
% local
% -spec ns_rem(integer(), integer()) -> integer().
ns_rem(Deadline, Now) ->
    case (Deadline =< Now) of
        true -> 0;
        false -> case ((Deadline >= 0) andalso (Now < 0)) of
            true -> Mx = swim_incarnation_max(),
            NegNow = case (Now =:= -1152921504606846976) of
                true -> swim_incarnation_max();
                false -> al_wrap((0 - Now))
            end,
            case (Deadline >= al_wrap((Mx - NegNow))) of
                true -> Mx;
                false -> al_wrap((Deadline + NegNow))
            end;
            false -> al_wrap((Deadline - Now))
        end
    end.

%% Escalate an expired direct probe to ping-req via up to indirect-k alive helpers, or suspect the
%% target at once when no helper (or no target pid) is available.
% local
% !caps: !actors
% -spec escalate_direct_probe(swimstate(), swimprobe(), integer()) -> swimstate().
escalate_direct_probe(St, Pr, Now) ->
    Tid = swimprobe_target_id(Pr),
    Tpid = swimprobe_target_pid(Pr),
    Cfg = swimstate_cfg(St),
    Helpers = collect_peers_loop(
        maps:keys(swimstate_members(St)),
        swimstate_members(St),
        swimstate_id(St),
        Tid,
        true,
        nil
    ),
    Picked = pick_k_members(Helpers, swimconfig_indirect_k(Cfg), swimstate_rng(St), nil),
    Chosen = al_car(Picked),
    case ((Chosen =:= nil orelse Chosen =:= []) orelse (Tpid =:= nil orelse Tpid =:= [])) of
        true -> with_probe(mark_suspect(St, Tid, Now), idle_probe());
        false ->
            send_to_members(
                Chosen,
                {swimpingreq, swimprobe_seq(Pr), Tid, Tpid, swimstate_me(St), state_rumors(St)}
            ),
            with_rng(
                with_probe(
                    St,
                    make_swimprobe(
                        indirect,
                        swimprobe_seq(Pr),
                        Tid,
                        Tpid,
                        ns_add(Now, ms_to_ns(swimconfig_indirect_timeout_ms(Cfg)))
                    )
                ),
                al_cdr(Picked)
            )
    end.

%% Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
%% target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
% local
% !caps: !actors
% -spec check_probe_timeout(swimstate(), integer()) -> swimstate().
check_probe_timeout(St, Now) ->
    Pr = swimstate_probe(St),
    Pending = (Now < swimprobe_deadline_ns(Pr)),
    case swimprobe_phase(Pr) of
        idle -> St;
        direct -> case al_truthy(Pending) of
            true -> St;
            false -> escalate_direct_probe(St, Pr, Now)
        end;
        indirect -> case al_truthy(Pending) of
            true -> St;
            false -> with_probe(mark_suspect(St, swimprobe_target_id(Pr), Now), idle_probe())
        end;
        _ -> nil
    end.

%% Compare two strings bytewise starting at index i; returns t iff a < b.
% local
% -spec str_lt_at(string(), string(), integer(), integer(), integer()) -> boolean().
str_lt_at(A, B, I, La, Lb) ->
    case ((I =:= La) andalso (I =:= Lb)) of
        true -> nil;
        false -> case (I =:= La) of
            true -> true;
            false -> case (I =:= Lb) of
                true -> nil;
                false -> case (al_at(A, I) < al_at(B, I)) of
                    true -> true;
                    false -> case (al_at(A, I) > al_at(B, I)) of
                        true -> nil;
                        false -> str_lt_at(A, B, al_wrap((I + 1)), La, Lb)
                    end
                end
            end
        end
    end.

%% Strict lexicographic bytewise less-than on strings.
% local
% -spec str_lt(string(), string()) -> boolean().
str_lt(A, B) ->
    str_lt_at(A, B, 0, al_len(A), al_len(B)).

%% Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
%% so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
% local
% -spec rr_pick(list(swimmember()), string(), string(), boolean(), string()) -> string().
rr_pick(Ms, Cursor, Succ, HasSucc, Least) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true ->
            case al_truthy(HasSucc) of
                true -> Succ;
                false -> Least
            end;
        false ->
            Id = swimmember_id(al_car(Ms)),
            case (al_truthy(str_lt(Cursor, Id)) andalso
                ((not al_truthy(HasSucc)) orelse al_truthy(str_lt(Id, Succ)))) of
                true ->
                    rr_pick(
                        al_cdr(Ms),
                        Cursor,
                        Id,
                        true,
                        case al_truthy(str_lt(Id, Least)) of
                            true -> Id;
                            false -> Least
                        end
                    );
                false ->
                    rr_pick(
                        al_cdr(Ms),
                        Cursor,
                        Succ,
                        HasSucc,
                        case al_truthy(str_lt(Id, Least)) of
                            true -> Id;
                            false -> Least
                        end
                    )
            end
    end.

%% Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due.
% local
% !caps: !actors
% -spec maybe_start_probe(swimstate(), integer()) -> swimstate().
maybe_start_probe(St, Now) ->
    Pr = swimstate_probe(St),
    Cfg = swimstate_cfg(St),
    case ((not (swimprobe_phase(Pr) =:= idle)) orelse (Now < swimstate_next_probe_ns(St))) of
        true -> St;
        false ->
            NextP = ns_add(Now, ms_to_ns(swimconfig_period_ms(Cfg))),
            Members = swimstate_members(St),
            Peers = collect_peers_loop(maps:keys(Members), Members, swimstate_id(St), "", nil, nil),
            case (Peers =:= nil orelse Peers =:= []) of
                true -> with_probe_round(St, Pr, swimstate_next_seq(St), NextP, swimstate_rng(St));
                false ->
                    Tid = rr_pick(Peers, swimstate_probe_cursor(St), "", nil, swimmember_id(al_car(Peers))),
                    Tpid = swimmember_node_pid(maps:get(Tid, Members, nil)),
                    Seq = swimstate_next_seq(St),
                    Rumors = state_rumors(St),
                    Wire = state_crdt_wire(St),
                    _ = (Tpid ! {swimping, Seq, swimstate_id(St), swimstate_me(St), Rumors, Wire}),
                    St1 = with_probe_round(
                        with_cursor(St, Tid),
                        make_swimprobe(direct, Seq, Tid, Tpid, ns_add(Now, ms_to_ns(swimconfig_ack_timeout_ms(Cfg)))),
                        case (Seq >= swim_incarnation_max()) of
                            true -> 1;
                            false -> al_wrap((Seq + 1))
                        end,
                        NextP,
                        swimstate_rng(St)
                    ),
                    Rng2 = gossip_to_peers(St1, Rumors, Wire, swimconfig_gossip_fanout(Cfg)),
                    with_rng(St1, Rng2)
            end
    end.

%% Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms].
% local
% -spec next_wait_ms(swimstate(), integer()) -> integer().
next_wait_ms(St, Now) ->
    Cfg = swimstate_cfg(St),
    Cap = swimconfig_period_ms(Cfg),
    DProbe = ns_rem(swimstate_next_probe_ns(St), Now),
    Pr = swimstate_probe(St),
    DNs = case (swimprobe_phase(Pr) =:= idle) of
        true -> DProbe;
        false -> fx_min(DProbe, ns_rem(swimprobe_deadline_ns(Pr), Now))
    end,
    Ms = al_wrap(al_div(DNs, 1000000)),
    case (Ms =< 5) of
        true -> 5;
        false -> case (Ms > Cap) of
            true -> Cap;
            false -> Ms
        end
    end.

%% Run one protocol tick at monotonic time now: promote suspects, retire DEAD records, expire relays,
%% check probe deadlines, start the next probe, and schedule the next tick deadline.
% !caps: !actors
% -spec swim_state_tick(swimstate(), integer()) -> swimstate().
swim_state_tick(St, Now) ->
    St1 = check_suspect_timeouts(St, Now),
    St2 = retire_dead(St1, Now),
    St3 = expire_relays(St2, Now),
    St4 = check_probe_timeout(St3, Now),
    St5 = maybe_start_probe(St4, Now),
    with_next_tick(St5, ns_add(Now, ms_to_ns(next_wait_ms(St5, Now)))).

%% Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns.
% local
% -spec wait_until_ms(integer(), integer()) -> integer().
wait_until_ms(DeadlineNs, Now) ->
    D = ns_rem(DeadlineNs, Now),
    case (D =< 0) of
        true -> 0;
        false ->
            Q = al_wrap(al_div(D, 1000000)),
            case (al_mod(D, 1000000) =:= 0) of
                true -> Q;
                false -> al_wrap((Q + 1))
            end
    end.

%% Handle a direct SwimPing: merge piggybacked state and reply with an ACK carrying our snapshot.
% local
% !caps: !actors
% -spec on_ping(swimstate(), integer(), string(), swimpid(), list(swimrumor()), #{string() => string()}, integer()) -> swimstate().
on_ping(St, Seq, FromId, FromPid, Rumors, Wire, Now) ->
    St1 = apply_rumors(St, Rumors, Now),
    St2 = apply_rumor(St1, make_swimrumor(FromId, FromPid, alive, 0), Now),
    St3 = merge_crdt_wire(St2, Wire),
    (FromPid ! {swimack, Seq, swimstate_id(St3), swimstate_me(St3), state_rumors(St3), state_crdt_wire(St3)}),
    St3.

%% Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target.
% local
% !caps: !actors
% -spec on_ack(swimstate(), integer(), string(), swimpid(), list(swimrumor()), #{string() => string()}, integer()) -> swimstate().
on_ack(St, Seq, FromId, FromPid, Rumors, Wire, Now) ->
    St1 = apply_rumors(St, Rumors, Now),
    St2 = apply_rumor(St1, make_swimrumor(FromId, FromPid, alive, 0), Now),
    St3 = merge_crdt_wire(St2, Wire),
    Pr = swimstate_probe(St3),
    case ((not (swimprobe_phase(Pr) =:= idle)) andalso
        (swimprobe_seq(Pr) =:= Seq) andalso
        (swimprobe_target_id(Pr) =:= FromId) andalso
        (swimprobe_target_pid(Pr) =:= FromPid)) of
        true -> with_probe(St3, idle_probe());
        false -> St3
    end.

%% Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf.
% local
% !caps: !actors
% -spec on_ping_req(swimstate(), integer(), string(), swimpid(), swimpid(), list(swimrumor()), integer()) -> swimstate().
on_ping_req(St, Seq, TargetId, TargetPid, Requester, Rumors, Now) ->
    St1 = apply_rumors(St, Rumors, Now),
    case (al_len(swimstate_relays(St1)) >= swim_relay_cap()) of
        true -> St1;
        false ->
            Dl = ns_add(Now, ms_to_ns(swimconfig_indirect_timeout_ms(swimstate_cfg(St1)))),
            (TargetPid ! {swimindirectping, Seq, swimstate_me(St1), Requester}),
            with_relays(
                St1,
                al_cons(make_swimrelay(Seq, TargetId, TargetPid, Requester, Dl), swimstate_relays(St1))
            )
    end.

%% Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester).
% local
% -spec relay_matches(swimrelay(), integer(), string(), swimpid(), swimpid()) -> boolean().
relay_matches(R, Seq, TargetId, TargetPid, Requester) ->
    ((swimrelay_seq(R) =:= Seq) andalso
        (swimrelay_target_id(R) =:= TargetId) andalso
        (swimrelay_target_pid(R) =:= TargetPid) andalso
        (swimrelay_requester(R) =:= Requester)).

%% Reverse-append a relay list onto tail.
% local
% -spec rev_append_relays(list(swimrelay()), list(swimrelay())) -> list(swimrelay()).
rev_append_relays(Xs, Tail) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tail;
        false -> rev_append_relays(al_cdr(Xs), al_cons(al_car(Xs), Tail))
    end.

%% Remove the first relay matching an indirect ACK, returning (found . remaining-relays).
% local
% -spec take_relay(list(swimrelay()), integer(), string(), swimpid(), swimpid(), list(swimrelay())) -> {boolean(), list(swimrelay())}.
take_relay(Rs, Seq, TargetId, TargetPid, Requester, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> al_cons(nil, Acc);
        false -> case al_truthy(relay_matches(al_car(Rs), Seq, TargetId, TargetPid, Requester)) of
            true -> al_cons(true, rev_append_relays(Acc, al_cdr(Rs)));
            false -> take_relay(al_cdr(Rs), Seq, TargetId, TargetPid, Requester, al_cons(al_car(Rs), Acc))
        end
    end.

%% Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay.
% local
% !caps: !actors
% -spec on_indirect_ack(swimstate(), integer(), string(), swimpid(), swimpid()) -> swimstate().
on_indirect_ack(St, Seq, TargetId, TargetPid, Requester) ->
    R = take_relay(swimstate_relays(St), Seq, TargetId, TargetPid, Requester, nil),
    case (not al_truthy(al_car(R))) of
        true -> St;
        false ->
            St1 = with_relays(St, al_cdr(R)),
            (Requester ! {swimack, Seq, TargetId, TargetPid, state_rumors(St1), state_crdt_wire(St1)}),
            St1
    end.

%% Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot.
% local
% !caps: !actors
% -spec on_join_hello(swimstate(), string(), swimpid(), integer(), list(swimrumor()), #{string() => string()}, integer()) -> swimstate().
on_join_hello(St, FromId, FromPid, Inc, Rumors, Wire, Now) ->
    St1 = apply_rumors(St, Rumors, Now),
    St2 = apply_rumor(St1, make_swimrumor(FromId, FromPid, alive, Inc), Now),
    St3 = merge_crdt_wire(St2, Wire),
    AllRumors = state_rumors(St3),
    AllWire = state_crdt_wire(St3),
    (FromPid ! {swimgossip, AllRumors, AllWire}),
    with_rng(
        St3,
        gossip_to_peers(St3, AllRumors, AllWire, swimconfig_gossip_fanout(swimstate_cfg(St3)))
    ).

%% Apply one peer protocol message to st at monotonic time now (control messages are ignored).
% !caps: !actors
% -spec swim_state_handle(swimstate(), swimmsg(), integer()) -> swimstate().
swim_state_handle(St, Msg, Now) ->
    case Msg of
        {swimping, Seq, FromId, FromPid, Rumors, Wire} -> on_ping(St, Seq, FromId, FromPid, Rumors, Wire, Now);
        {swimack, Seq_1, FromId_1, FromPid_1, Rumors_1, Wire_1} -> on_ack(St, Seq_1, FromId_1, FromPid_1, Rumors_1, Wire_1, Now);
        {swimpingreq, Seq_2, TargetId, TargetPid, Requester, Rumors_2} -> on_ping_req(St, Seq_2, TargetId, TargetPid, Requester, Rumors_2, Now);
        {swimindirectping, Seq_3, FromPid_2, Requester_1} -> (FromPid_2 ! {swimindirectack, Seq_3, swimstate_id(St), swimstate_me(St), Requester_1}),
        St;
        {swimindirectack, Seq_4, TargetId_1, TargetPid_1, Requester_2} -> on_indirect_ack(St, Seq_4, TargetId_1, TargetPid_1, Requester_2);
        {swimgossip, Rumors_3, Wire_2} -> merge_crdt_wire(apply_rumors(St, Rumors_3, Now), Wire_2);
        {swimjoinhello, FromId_2, FromPid_3, Inc, Rumors_4, Wire_3} -> on_join_hello(St, FromId_2, FromPid_3, Inc, Rumors_4, Wire_3, Now);
        _ -> St
    end.

%% Create a fresh single-member SwimState for node id with handle me at monotonic time now.
% -spec swim_state_new(string(), swimpid(), swimconfig(), integer()) -> swimstate().
swim_state_new(Id, Me, Cfg, Now) ->
    P = ns_add(Now, ms_to_ns(swimconfig_period_ms(Cfg))),
    make_swimstate(
        Id,
        Me,
        Cfg,
        0,
        al_put(#{}, Id, make_swimmember(Id, Me, alive, 0, 0)),
        #{},
        idle_probe(),
        1,
        P,
        hash_str_loop(Id, 0, al_len(Id), 5381),
        nil,
        P,
        ""
    ).

%% Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st.
% -spec swim_state_members(swimstate()) -> list(swimmember()).
swim_state_members(St) ->
    M = swimstate_members(St),
    collect_members_loop(maps:keys(M), M, nil).

%% Membership record for id in st, or nil when unknown or retired.
% -spec swim_state_member(swimstate(), string()) -> swimmember() | nil.
swim_state_member(St, Id) ->
    M = swimstate_members(St),
    case maps:is_key(Id, M) of
        true -> maps:get(Id, M, nil);
        false -> nil
    end.

%% Current self incarnation of st.
% -spec swim_state_incarnation(swimstate()) -> integer().
swim_state_incarnation(St) ->
    swimstate_incarnation(St).

%% Phase of the active probe in st ('idle, 'direct, or 'indirect).
% -spec swim_state_probe_phase(swimstate()) -> swimphase().
swim_state_probe_phase(St) ->
    swimprobe_phase(swimstate_probe(St)).

%% Target id of the active probe in st ("" when idle).
% -spec swim_state_probe_target(swimstate()) -> string().
swim_state_probe_target(St) ->
    swimprobe_target_id(swimstate_probe(St)).

%% Sequence number of the active probe in st (0 when idle).
% -spec swim_state_probe_seq(swimstate()) -> integer().
swim_state_probe_seq(St) ->
    swimprobe_seq(swimstate_probe(St)).

%% Number of outstanding ping-req relays tracked by st.
% -spec swim_state_relay_count(swimstate()) -> integer().
swim_state_relay_count(St) ->
    al_len(swimstate_relays(St)).

%% Monotonic deadline (ns) at which st's next protocol tick is due.
% -spec swim_state_next_tick_ns(swimstate()) -> integer().
swim_state_next_tick_ns(St) ->
    swimstate_next_tick_ns(St).

%% Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
%% the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
% local
% !caps: (!io !actors)
% -spec swim_loop(swimstate()) -> atom().
swim_loop(St) ->
    Now = sys_time_ns(),
    St0 = case (Now >= swimstate_next_tick_ns(St)) of
        true -> swim_state_tick(St, Now);
        false -> St
    end,
    WaitMs = wait_until_ms(swimstate_next_tick_ns(St0), Now),
    receive
        {swimping, Seq, FromId, FromPid, Rumors, Wire} -> swim_loop(on_ping(St0, Seq, FromId, FromPid, Rumors, Wire, sys_time_ns()));
        {swimack, Seq_1, FromId_1, FromPid_1, Rumors_1, Wire_1} -> swim_loop(on_ack(St0, Seq_1, FromId_1, FromPid_1, Rumors_1, Wire_1, sys_time_ns()));
        {swimpingreq, Seq_2, TargetId, TargetPid, Requester, Rumors_2} -> swim_loop(on_ping_req(St0, Seq_2, TargetId, TargetPid, Requester, Rumors_2, sys_time_ns()));
        {swimindirectping, Seq_3, FromPid_2, Requester_1} -> (FromPid_2 ! {swimindirectack, Seq_3, swimstate_id(St0), swimstate_me(St0), Requester_1}),
        swim_loop(St0);
        {swimindirectack, Seq_4, TargetId_1, TargetPid_1, Requester_2} -> swim_loop(on_indirect_ack(St0, Seq_4, TargetId_1, TargetPid_1, Requester_2));
        {swimgossip, Rumors_3, Wire_2} -> swim_loop(merge_crdt_wire(apply_rumors(St0, Rumors_3, sys_time_ns()), Wire_2));
        {swimjoinreq, Seed, ReplyTo} -> (Seed ! {swimjoinhello, swimstate_id(St0), swimstate_me(St0), swimstate_incarnation(St0), state_rumors(St0), state_crdt_wire(St0)}),
        (ReplyTo ! {swimok, swimstate_me(St0)}),
        swim_loop(St0);
        {swimjoinhello, FromId_2, FromPid_3, Inc, Rumors_4, Wire_3} -> swim_loop(on_join_hello(St0, FromId_2, FromPid_3, Inc, Rumors_4, Wire_3, sys_time_ns()));
        {swimmembersreq, ReplyTo_1} -> (ReplyTo_1 ! {swimmembersans, swimstate_me(St0), swim_state_members(St0)}),
        swim_loop(St0);
        {swimalivereq, ReplyTo_2} -> M = swimstate_members(St0),
        (ReplyTo_2 ! {swimaliveans, swimstate_me(St0), collect_alive_ids_loop(maps:keys(M), M, nil)}),
        swim_loop(St0);
        {swimupdatecrdt, Key, Val, ReplyTo_3} -> Cm = swimstate_crdts(St0),
        case (maps:is_key(Key, Cm) andalso
            (not al_truthy(acr_crdt:crdt_same_variant(maps:get(Key, Cm, nil), Val)))) of
            true ->
                (ReplyTo_3 ! {swimrejected, swimstate_me(St0), "incompatible CRDT variant for key"}),
                swim_loop(St0);
            false ->
                Nv = case maps:is_key(Key, Cm) of
                    true -> acr_crdt:crdt_merge(maps:get(Key, Cm, nil), Val);
                    false -> Val
                end,
                St1 = with_crdts(St0, al_put(Cm, Key, Nv)),
                Rng2 = gossip_to_peers(
                    St1,
                    state_rumors(St1),
                    state_crdt_wire(St1),
                    swimconfig_gossip_fanout(swimstate_cfg(St1))
                ),
                (ReplyTo_3 ! {swimok, swimstate_me(St1)}),
                swim_loop(with_rng(St1, Rng2))
        end;
        {swimgetcrdt, Key_1, ReplyTo_4} -> Cm_1 = swimstate_crdts(St0),
        V = case maps:is_key(Key_1, Cm_1) of
            true -> maps:get(Key_1, Cm_1, nil);
            false -> nil
        end,
        (ReplyTo_4 ! {swimstateans, swimstate_me(St0), V}),
        swim_loop(St0);
        {swiminjectsuspect, TargetId_2, Inc_1, ReplyTo_5} -> M_1 = swimstate_members(St0),
        case maps:is_key(TargetId_2, M_1) of
            true ->
                Tpid = swimmember_node_pid(maps:get(TargetId_2, M_1, nil)),
                Rumor = make_swimrumor(TargetId_2, Tpid, suspect, Inc_1),
                St1_1 = apply_rumor(St0, Rumor, sys_time_ns()),
                AllPeers = collect_peers_loop(
                    maps:keys(swimstate_members(St1_1)),
                    swimstate_members(St1_1),
                    swimstate_id(St1_1),
                    "",
                    nil,
                    nil
                ),
                send_to_members(AllPeers, {swimgossip, [Rumor], #{}}),
                (ReplyTo_5 ! {swimok, swimstate_me(St1_1)}),
                swim_loop(St1_1);
            false ->
                (ReplyTo_5 ! {swimok, swimstate_me(St0)}),
                swim_loop(St0)
        end;
        {swimcrash, ReplyTo_6} -> (ReplyTo_6 ! {swimok, swimstate_me(St0)}),
        crashed;
        {swimstop, ReplyTo_7} -> (ReplyTo_7 ! {swimstopped, swimstate_me(St0)}),
        stopped
    after WaitMs ->
        swim_loop(St0)
    end.

%% Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
% local
% !caps: !actors
% -spec a___acr_rt_pid_alive(pid()) -> boolean().
a___acr_rt_pid_alive(P) ->
    _S = self(),
    case (P =:= _S) of
        true -> true;
        false -> is_pid(P)
    end.

%% Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors).
% local
% !caps: !actors
% -spec swim_await_reply(swimpid(), integer(), integer()) -> swimreply() | nil.
swim_await_reply(Node, Slice, Rem) ->
    W = case (Rem < Slice) of
        true -> Rem;
        false -> Slice
    end,
    Got = receive
        {swimok, From} when (From =:= Node) -> {swimok, From};
        {swimrejected, From_1, Why} when (From_1 =:= Node) -> {swimrejected, From_1, Why};
        {swimmembersans, From_2, Ms} when (From_2 =:= Node) -> {swimmembersans, From_2, Ms};
        {swimaliveans, From_3, Ids} when (From_3 =:= Node) -> {swimaliveans, From_3, Ids};
        {swimstateans, From_4, V} when (From_4 =:= Node) -> {swimstateans, From_4, V};
        {swimstopped, From_5} when (From_5 =:= Node) -> {swimstopped, From_5}
    after W ->
        nil
    end,
    case (not (Got =:= nil orelse Got =:= [])) of
        true -> Got;
        false -> case (al_wrap((Rem - W)) =< 0) of
            true -> nil;
            false -> case al_truthy(a___acr_rt_pid_alive(Node)) of
                true -> swim_await_reply(
                    Node,
                    case (Slice < 250) of
                        true -> al_wrap((Slice * 2));
                        false -> 500
                    end,
                    al_wrap((Rem - W))
                );
                false -> receive
                    {swimok, From_6} when (From_6 =:= Node) -> {swimok, From_6};
                    {swimrejected, From_7, Why_1} when (From_7 =:= Node) -> {swimrejected, From_7, Why_1};
                    {swimmembersans, From_8, Ms_1} when (From_8 =:= Node) -> {swimmembersans, From_8, Ms_1};
                    {swimaliveans, From_9, Ids_1} when (From_9 =:= Node) -> {swimaliveans, From_9, Ids_1};
                    {swimstateans, From_10, V_1} when (From_10 =:= Node) -> {swimstateans, From_10, V_1};
                    {swimstopped, From_11} when (From_11 =:= Node) -> {swimstopped, From_11}
                after 0 ->
                    nil
                end
            end
        end
    end.

%% Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node).
% local
% !caps: !actors
% -spec swim_rpc(swimpid(), swimmsg()) -> swimreply() | nil.
swim_rpc(Node, Msg) ->
    case (not al_truthy(a___acr_rt_pid_alive(Node))) of
        true -> nil;
        false ->
            (Node ! Msg),
            swim_await_reply(Node, 25, 5000)
    end.

%% Start a new SWIM node actor with custom SwimConfig timings.
% !caps: (!io !actors)
% -spec swim_start_opts(string(), swimconfig()) -> swimpid().
swim_start_opts(Id, Cfg) ->
    spawn(fun() -> al_apply(fun() -> swim_loop(swim_state_new(Id, self(), Cfg, sys_time_ns())) end, nil) end).

%% Start a new SWIM node actor using default protocol timings.
% !caps: (!io !actors)
% -spec swim_start(string()) -> swimpid().
swim_start(Id) ->
    swim_start_opts(Id, swim_default_config()).

%% Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement).
% !caps: !actors
% -spec swim_join(swimpid(), swimpid()) -> boolean().
swim_join(Node, Seed) ->
    Rep = swim_rpc(Node, {swimjoinreq, Seed, self()}),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {swimok, _} -> true;
                _ -> nil
            end
    end.

%% Query all known membership records (ALIVE, SUSPECT, DEAD) on node.
% !caps: !actors
% -spec swim_members(swimpid()) -> list(swimmember()).
swim_members(Node) ->
    Rep = swim_rpc(Node, {swimmembersreq, self()}),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {swimmembersans, _, Ms} -> Ms;
                _ -> nil
            end
    end.

%% Query the ids of all members currently considered ALIVE by node.
% !caps: !actors
% -spec swim_alive_members(swimpid()) -> list(string()).
swim_alive_members(Node) ->
    Rep = swim_rpc(Node, {swimalivereq, self()}),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {swimaliveans, _, Ids} -> Ids;
                _ -> nil
            end
    end.

%% Merge a local CRDT update under key on node and disseminate it; nil when the key already holds a
%% different CRDT variant (the update is rejected) or the node does not answer.
% !caps: !actors
% -spec swim_gossip_state(swimpid(), string(), acr_crdt:crdtval()) -> boolean().
swim_gossip_state(Node, Key, Val) ->
    Rep = swim_rpc(Node, {swimupdatecrdt, Key, Val, self()}),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {swimok, _} -> true;
                _ -> nil
            end
    end.

%% Retrieve the current merged CRDT value for key on node, or nil if absent.
% !caps: !actors
% -spec swim_get_state(swimpid(), string()) -> acr_crdt:crdtval() | nil.
swim_get_state(Node, Key) ->
    Rep = swim_rpc(Node, {swimgetcrdt, Key, self()}),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {swimstateans, _, V} -> V;
                _ -> nil
            end
    end.

%% Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation.
% !caps: !actors
% -spec swim_inject_suspect(swimpid(), string(), integer()) -> boolean().
swim_inject_suspect(Node, TargetId, Incarnation) ->
    Rep = swim_rpc(Node, {swiminjectsuspect, TargetId, Incarnation, self()}),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {swimok, _} -> true;
                _ -> nil
            end
    end.

%% Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice.
% !caps: !actors
% -spec swim_crash_node(swimpid()) -> boolean().
swim_crash_node(Node) ->
    case (not al_truthy(a___acr_rt_pid_alive(Node))) of
        true -> nil;
        false ->
            Me = self(),
            erlang:monitor(process, Node),
            (Node ! {swimcrash, Me}),
            receive
                {swimok, From} when (From =:= Node) -> receive
                    [down, P, _] when (P =:= Node) -> true
                after 2000 ->
                    nil
                end,
                true;
                [down, P_1, _] when (P_1 =:= Node) -> nil
            after 5000 ->
                nil
            end
    end.

%% Gracefully shut down a SWIM node actor, waiting for confirmation and its DOWN notice (zero stale mail).
% !caps: !actors
% -spec swim_stop(swimpid()) -> boolean().
swim_stop(Node) ->
    case (not al_truthy(a___acr_rt_pid_alive(Node))) of
        true -> nil;
        false ->
            Me = self(),
            erlang:monitor(process, Node),
            (Node ! {swimstop, Me}),
            receive
                {swimstopped, From} when (From =:= Node) -> receive
                    [down, P, _] when (P =:= Node) -> true
                after 2000 ->
                    nil
                end,
                true;
                [down, P_1, _] when (P_1 =:= Node) -> nil
            after 5000 ->
                nil
            end
    end.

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

