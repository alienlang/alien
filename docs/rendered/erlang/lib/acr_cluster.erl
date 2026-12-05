% [Alien pure view (erlang) | 62 fns, 3 structs | 47 effectful]
% effects: spawn=4
-module(acr_cluster).
-export([demonitor_2/1, cluster_start/2, cluster_reg_pid/1, cluster_connect/5, cluster_register/3, cluster_whereis/2, cluster_unregister/2, cluster_nodes/1, cluster_stop/1, cluster_tls_listen/4, cluster_tls_port/1, cluster_tls_stop/1, cluster_tls_connect_pinned/4, cluster_tls_send/3, cluster_tls_close/1]).
-export_type([servicepid/0, namesnapshot/0, registrypid/0, tlscursor/0, registrynames/0, pendingpeer/0, tlsaccfield/0, tlsaccmsg/0]).

%% Handle to a running local ACR cluster registry node.
-record(clusternode, {node_id, port, reg_pid}).

%% Handle to a running TLS 1.3 encrypted inter-node RPC listener.
-record(clustertlslistener, {lfd, port, cert_der, pub_key, srv_pid}).

%% Track in-flight handshakes by fd and start time; index all worker connections in both directions.
-record(tlsaccstate, {stop, hs, conns, fds, next_sweep}).

%% Opaque handles in registry snapshots are monitored, not sent service messages.
-type servicepid() :: pid().

%% Wire snapshots carry rows of the form (name target-pid).
-type namesnapshot() :: list({string(), list(servicepid())}).

%% Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
%% Embedded handles are erased on the wire and recovered at the receiving boundary.
-type registrypid() :: pid().

%% Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix.
-type tlscursor() :: {string(), integer()}.

%% Frame read result pairing updated TLS state and payload with the next record cursor.
%% -type tlsreadchunk() :: {acr_tls:tlsconnection(), {string(), tlscursor()}}.

%% Keep bindings, the remote-monitor indexes, and the set of local watchers together.
-type registrynames() :: {#{string() => servicepid()}, #{integer() => string()}, #{string() => integer()}, #{string() => boolean()}}.

%% Hold the expected registry and its optional acknowledged name snapshot until commit.
-type pendingpeer() :: {integer(), registrypid(), boolean(), namesnapshot()}.

%% One field of an accept-actor list message: a tag, a socket handle, a worker pid, or a 'down reason.
-type tlsaccfield() :: atom() | integer() | pid().

%% Accept-actor mailbox protocol: 'stop, a completed handshake's fd, or a runtime (down pid reason) notice.
-type tlsaccmsg() :: atom() | integer() | list(tlsaccfield()).

% module acr_cluster

make_clusternode(NodeId, Port, RegPid) -> #clusternode{node_id = NodeId, port = Port, reg_pid = RegPid}.
clusternode_p(X) -> is_record(X, clusternode).
clusternode_node_id(#clusternode{node_id = Val}) -> Val.
clusternode_with_node_id(Rec, Val) -> Rec#clusternode{node_id = Val}.
clusternode_port(#clusternode{port = Val}) -> Val.
clusternode_with_port(Rec, Val) -> Rec#clusternode{port = Val}.
clusternode_reg_pid(#clusternode{reg_pid = Val}) -> Val.
clusternode_with_reg_pid(Rec, Val) -> Rec#clusternode{reg_pid = Val}.

make_clustertlslistener(Lfd, Port, CertDer, PubKey, SrvPid) -> #clustertlslistener{lfd = Lfd, port = Port, cert_der = CertDer, pub_key = PubKey, srv_pid = SrvPid}.
clustertlslistener_p(X) -> is_record(X, clustertlslistener).
clustertlslistener_lfd(#clustertlslistener{lfd = Val}) -> Val.
clustertlslistener_with_lfd(Rec, Val) -> Rec#clustertlslistener{lfd = Val}.
clustertlslistener_port(#clustertlslistener{port = Val}) -> Val.
clustertlslistener_with_port(Rec, Val) -> Rec#clustertlslistener{port = Val}.
clustertlslistener_cert_der(#clustertlslistener{cert_der = Val}) -> Val.
clustertlslistener_with_cert_der(Rec, Val) -> Rec#clustertlslistener{cert_der = Val}.
clustertlslistener_pub_key(#clustertlslistener{pub_key = Val}) -> Val.
clustertlslistener_with_pub_key(Rec, Val) -> Rec#clustertlslistener{pub_key = Val}.
clustertlslistener_srv_pid(#clustertlslistener{srv_pid = Val}) -> Val.
clustertlslistener_with_srv_pid(Rec, Val) -> Rec#clustertlslistener{srv_pid = Val}.

%% Create an attempt that has not yet received an ACK, even if its eventual snapshot is empty.
% local
% -spec pending_peer(integer(), registrypid()) -> pendingpeer().
pending_peer(Nid, Reg) ->
    al_vec([Nid, Reg, nil, nil]).

%% Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
%% Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !actors
% -spec a___acr_rt_demonitor(integer()) -> boolean().
a___acr_rt_demonitor(Ref) ->
    _S = self(),
    case is_pid(_S) of
        true -> (Ref >= 0);
        false -> nil
    end.

%% Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped.
% !caps: !actors
% -spec demonitor_2(integer()) -> boolean().
demonitor_2(Ref) ->
    a___acr_rt_demonitor(Ref).

%% Convert a name->pid registry map into a serializable list of (list name pid) entries.
% local
% -spec names_to_alist_loop(list(string()), #{string() => servicepid()}, namesnapshot()) -> namesnapshot().
names_to_alist_loop(Ks, Names, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case maps:is_key(K, Names) of
                true -> names_to_alist_loop(al_cdr(Ks), Names, al_cons([K | [maps:get(K, Names, nil)]], Acc));
                false -> names_to_alist_loop(al_cdr(Ks), Names, Acc)
            end
    end.

%% Serialize all active registry name bindings for initial peer synchronization.
% local
% -spec names_to_alist(#{string() => servicepid()}) -> namesnapshot().
names_to_alist(Names) ->
    names_to_alist_loop(maps:keys(Names), Names, nil).

%% Preserve the existing heterogeneous wire lists at the gradual mailbox boundary.
% local
% !caps: (!actors !dyn)
% -spec send_wire(pid(), N) -> boolean().
send_wire(P, Msg) ->
    Wire = case (0 =:= 1) of
        true -> wire;
        false -> Msg
    end,
    (P ! Wire),
    true.

%% Keep a failed asynchronous reply or gossip send from taking down the registry.
% local
% !caps: (!actors !try !dyn)
% -spec reg_send(pid(), N) -> boolean().
reg_send(P, Msg) ->
    Res = al_try(fun() -> send_wire(P, Msg) end),
    (al_at(Res, 0) =:= ok).

%% Broadcast a wire message to every connected peer registry actor in peers.
% local
% !caps: (!actors !try !dyn)
% -spec broadcast_peers_loop(list(integer()), #{integer() => registrypid()}, M) -> boolean().
broadcast_peers_loop(Ks, Peers, Msg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Nid = al_car(Ks),
            case maps:is_key(Nid, Peers) of
                true -> reg_send(maps:get(Nid, Peers, nil), Msg);
                false -> nil
            end,
            broadcast_peers_loop(al_cdr(Ks), Peers, Msg)
    end.

%% Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
% local
% !caps: (!actors !try !dyn)
% -spec broadcast_peers(#{integer() => registrypid()}, M) -> boolean().
broadcast_peers(Peers, Msg) ->
    broadcast_peers_loop(maps:keys(Peers), Peers, Msg).

%% Demonitor every remote monitor ref stored in a string->ref map.
% local
% !caps: !actors
% -spec demonitor_str_refs(list(string()), #{string() => integer()}) -> boolean().
demonitor_str_refs(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            K = al_car(Ks),
            case maps:is_key(K, M) of
                true -> erlang:demonitor(maps:get(K, M, nil));
                false -> nil
            end,
            demonitor_str_refs(al_cdr(Ks), M)
    end.

%% Demonitor every remote monitor ref stored in an i64->ref map.
% local
% !caps: !actors
% -spec demonitor_i64_refs(list(integer()), #{integer() => integer()}) -> boolean().
demonitor_i64_refs(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            K = al_car(Ks),
            case maps:is_key(K, M) of
                true -> erlang:demonitor(maps:get(K, M, nil));
                false -> nil
            end,
            demonitor_i64_refs(al_cdr(Ks), M)
    end.

%% Pre-listen PIDs use node 0 as a local alias, but exit notices use the current node ID.
% local
% -spec local_watch_key(servicepid(), integer()) -> string().
local_watch_key(P, Nid) ->
    Key = format_sexp(P),
    case al_truthy(string_eq_at(Key, 0, "#<pid:0.")) of
        true -> ("#<pid:" ++ al_str(Nid) ++ al_sub(Key, 7, al_len(Key)));
        false -> Key
    end.

%% Collect bindings for the exited local actor, including its pre-listen aliases.
% local
% -spec find_names_for_pid(list(string()), #{string() => servicepid()}, integer(), string(), list(string())) -> list(string()).
find_names_for_pid(Ks, Names, Nid, TargetKey, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case (local_watch_key(maps:get(K, Names, nil), Nid) =:= TargetKey) of
                true -> find_names_for_pid(al_cdr(Ks), Names, Nid, TargetKey, al_cons(K, Acc));
                false -> find_names_for_pid(al_cdr(Ks), Names, Nid, TargetKey, Acc)
            end
    end.

%% Remove a binding and retire both sides of its remote-monitor index together.
% local
% !caps: !actors
% -spec reg_unbind_name(string(), registrynames()) -> registrynames().
reg_unbind_name(Name, State) ->
    Names = maps:remove(Name, al_at(State, 0)),
    RmonNames = al_at(State, 1),
    NameRmons = al_at(State, 2),
    Ref = al_map_get_or(NameRmons, Name, 0),
    case (Ref =:= 0) of
        true -> al_vec([Names, RmonNames, NameRmons, al_at(State, 3)]);
        false ->
            erlang:demonitor(Ref),
            al_vec([Names, maps:remove(Ref, RmonNames), maps:remove(Name, NameRmons), al_at(State, 3)])
    end.

%% Retire all bindings for an exited local actor, including any monitor index entries.
% local
% !caps: (!actors !try !dyn)
% -spec evict_names_loop(list(string()), registrynames(), #{integer() => registrypid()}) -> registrynames().
evict_names_loop(Ks, State, Peers) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> State;
        false ->
            K = al_car(Ks),
            broadcast_peers(Peers, ['peer-unreg', K, maps:get(K, al_at(State, 0), nil)]),
            evict_names_loop(al_cdr(Ks), reg_unbind_name(K, State), Peers)
    end.

%% Rearm remote monitors across reconnects, but reuse local watchers until their actors exit.
% local
% !caps: (!actors !dyn)
% -spec reg_bind_name(string(), servicepid(), integer(), registrynames()) -> registrynames().
reg_bind_name(Name, Target, Nid, State) ->
    RmonNames = al_at(State, 1),
    NameRmons = al_at(State, 2),
    LocalWatchers = al_at(State, 3),
    OldRef = al_map_get_or(NameRmons, Name, 0),
    _Dm = case (OldRef > 0) of
        true -> erlang:demonitor(OldRef);
        false -> nil
    end,
    RmonNames1 = case (OldRef > 0) of
        true -> maps:remove(OldRef, RmonNames);
        false -> RmonNames
    end,
    NameRmons1 = case (OldRef > 0) of
        true -> maps:remove(Name, NameRmons);
        false -> NameRmons
    end,
    Names1 = al_put(al_at(State, 0), Name, Target),
    Key = local_watch_key(Target, Nid),
    case maps:is_key(Key, LocalWatchers) of
        true -> al_vec([Names1, RmonNames1, NameRmons1, LocalWatchers]);
        false ->
            Mref = erlang:monitor(process, Target),
            case is_number(Mref) of
                true ->
                    R = al_wrap((Mref + 0)),
                    al_vec([Names1, al_put(RmonNames1, R, Name), al_put(NameRmons1, Name, R), LocalWatchers]);
                false -> al_vec([Names1, RmonNames1, NameRmons1, al_put(LocalWatchers, Key, true)])
            end
    end.

%% Merge the peer's snapshot through the same monitor bookkeeping as a local bind.
% local
% !caps: (!actors !dyn)
% -spec reg_merge_alist(namesnapshot(), integer(), registrynames()) -> registrynames().
reg_merge_alist(Entries, Nid, State) ->
    case (not (is_list(Entries) andalso Entries =/= [])) of
        true -> State;
        false ->
            Ent = al_car(Entries),
            case ((is_list(Ent) andalso Ent =/= []) andalso
                is_list(al_car(Ent)) andalso
                al_pairp(al_cdr(Ent)) andalso
                is_pid(al_car(al_cdr(Ent))) andalso
                al_null(al_cdr(al_cdr(Ent)))) of
                true -> reg_merge_alist(al_cdr(Entries), Nid, reg_bind_name(al_car(Ent), al_car(al_cdr(Ent)), Nid, State));
                false -> reg_merge_alist(al_cdr(Entries), Nid, State)
            end
    end.

%% Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
%% Returns (vec peers2 peer-rmons2 node-rmons2).
% local
% !caps: (!actors !dyn)
% -spec reg_track_peer(integer(), registrypid(), #{integer() => registrypid()}, #{integer() => integer()}, #{integer() => integer()}) -> {#{integer() => registrypid()}, #{integer() => integer()}, #{integer() => integer()}}.
reg_track_peer(PeerNid, PeerReg, Peers, PeerRmons, NodeRmons) ->
    HadOld = maps:is_key(PeerNid, NodeRmons),
    OldRef = case al_truthy(HadOld) of
        true -> maps:get(PeerNid, NodeRmons, nil);
        false -> 0
    end,
    _Dm = case al_truthy(HadOld) of
        true -> erlang:demonitor(OldRef);
        false -> nil
    end,
    PeerRmons1 = case al_truthy(HadOld) of
        true -> maps:remove(OldRef, PeerRmons);
        false -> PeerRmons
    end,
    NodeRmons1 = case al_truthy(HadOld) of
        true -> maps:remove(PeerNid, NodeRmons);
        false -> NodeRmons
    end,
    Peers1 = al_put(Peers, PeerNid, PeerReg),
    Mref = erlang:monitor(process, PeerReg),
    case is_number(Mref) of
        true ->
            R = al_wrap((Mref + 0)),
            al_vec([Peers1, al_put(PeerRmons1, R, PeerNid), al_put(NodeRmons1, PeerNid, R)]);
        false -> al_vec([Peers1, PeerRmons1, NodeRmons1])
    end.

%% Bound dynamic wire integers before passing them to fixnum operations.
% local
% !caps: !dyn
% -spec wire_id_ok(A, integer(), integer()) -> boolean().
wire_id_ok(Field, MinVal, MaxVal) ->
    N = case (0 =:= 1) of
        true -> wire;
        false -> Field
    end,
    (is_number(N) andalso (N >= MinVal) andalso (N =< MaxVal)).

%% Alien exposes no PID node accessor; the canonical #<pid:N.A> prefix gives the exact node.
% local
% -spec pid_on_node(pid(), integer()) -> boolean().
pid_on_node(P, Nid) ->
    string_eq_at(format_sexp(P), 0, ("#<pid:" ++ al_str(Nid) ++ ".")).

%% Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
% local
% !caps: (!net !actors !try !dyn)
% -spec reg_loop(integer(), integer(), registrynames(), #{integer() => registrypid()}, #{integer() => integer()}, #{integer() => integer()}, #{string() => pendingpeer()}) -> atom().
reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending) ->
    Names = al_at(State, 0),
    case receive AlMsg_1 -> AlMsg_1 end of
        ['cmd-register', ReplyTo, Nm, Tp] when (is_pid(ReplyTo) andalso is_list(Nm) andalso is_pid(Tp)) -> Upd = reg_bind_name(Nm, Tp, MyNid, State),
        broadcast_peers(Peers, ['peer-reg', Nm, Tp]),
        reg_send(ReplyTo, ['reg-ok', Nm, true]),
        reg_loop(MyNid, MyPort, Upd, Peers, PeerRmons, NodeRmons, Pending);
        ['cmd-whereis', ReplyTo_1, Nm_1] when (is_pid(ReplyTo_1) andalso is_list(Nm_1)) -> Res = al_map_get_or(Names, Nm_1, nil),
        reg_send(ReplyTo_1, ['whereis-reply', Nm_1, Res]),
        reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending);
        ['cmd-unregister', ReplyTo_2, Nm_2] when (is_pid(ReplyTo_2) andalso is_list(Nm_2)) -> OldPid = al_map_get_or(Names, Nm_2, nil),
        Upd_1 = reg_unbind_name(Nm_2, State),
        case is_pid(OldPid) of
            true -> broadcast_peers(Peers, ['peer-unreg', Nm_2, OldPid]);
            false -> nil
        end,
        reg_send(ReplyTo_2, ['unreg-ok', Nm_2, is_pid(OldPid)]),
        reg_loop(MyNid, MyPort, Upd_1, Peers, PeerRmons, NodeRmons, Pending);
        ['cmd-nodes', ReplyTo_3] when is_pid(ReplyTo_3) -> reg_send(ReplyTo_3, ['nodes-reply', al_cons(MyNid, maps:keys(Peers))]),
        reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending);
        ['cmd-add-peer', Waiter, PeerNid, PeerHost, PeerReg] = AlVal_1 ->
            case (is_pid(Waiter) andalso al_truthy(pid_on_node(Waiter, MyNid))) of
                true -> case (al_truthy(wire_id_ok(PeerNid, 1, 4294967294)) andalso
                (not (PeerNid =:= MyNid)) andalso
                is_list(PeerHost) andalso
                is_pid(PeerReg) andalso
                (not (PeerReg =:= self())) andalso
                al_truthy(pid_on_node(PeerReg, PeerNid)) andalso
                al_truthy(reg_send(PeerReg, ['peer-hello', MyNid, PeerHost, MyPort, self(), names_to_alist(Names), Waiter]))) of
                true ->
                    reg_loop(
                        MyNid,
                        MyPort,
                        State,
                        Peers,
                        PeerRmons,
                        NodeRmons,
                        al_put(Pending, format_sexp(Waiter), pending_peer(PeerNid, PeerReg))
                    );
                false ->
                    reg_send(Waiter, ['peer-connected', nil]),
                    reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end;
                false -> case AlVal_1 of
                ['cmd-cancel-peer', Waiter_1] = AlVal_2 ->
                    case (is_pid(Waiter_1) andalso al_truthy(pid_on_node(Waiter_1, MyNid))) of
                        true -> reg_loop(
                        MyNid,
                        MyPort,
                        State,
                        Peers,
                        PeerRmons,
                        NodeRmons,
                        maps:remove(format_sexp(Waiter_1), Pending)
                    );
                        false -> case AlVal_2 of
                        ['cmd-confirm-peer', Waiter_2] = AlVal_3 ->
                            case (is_pid(Waiter_2) andalso al_truthy(pid_on_node(Waiter_2, MyNid))) of
                                true -> Key = format_sexp(Waiter_2),
                            Attempt = al_map_get_or(Pending, Key, nil),
                            case ((is_tuple(Attempt) andalso element(1, Attempt) =:= al_vec) andalso
                                al_truthy(al_at(Attempt, 2))) of
                                true ->
                                    Pupd = reg_track_peer(al_at(Attempt, 0), al_at(Attempt, 1), Peers, PeerRmons, NodeRmons),
                                    Mupd = reg_merge_alist(al_at(Attempt, 3), MyNid, State),
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        Mupd,
                                        al_at(Pupd, 0),
                                        al_at(Pupd, 1),
                                        al_at(Pupd, 2),
                                        maps:remove(Key, Pending)
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_3 of
                                ['peer-hello', FromNid, FromHost, FromPort, FromReg, FromAlist, Waiter_3] = AlVal_4 ->
                                    case (al_truthy(wire_id_ok(FromNid, 1, 4294967294)) andalso
    (not (FromNid =:= MyNid)) andalso
    is_list(FromHost) andalso
    al_truthy(wire_id_ok(FromPort, 0, 65535)) andalso
    is_pid(FromReg) andalso
    al_truthy(pid_on_node(FromReg, FromNid)) andalso
    ((is_list(FromAlist) andalso FromAlist =/= []) orelse
        (FromAlist =:= nil orelse FromAlist =:= [])) andalso
    is_pid(Waiter_3) andalso
    al_truthy(pid_on_node(Waiter_3, FromNid))) of
                                        true -> case ((not maps:is_key(FromNid, Peers)) andalso (FromPort > 0)) of
                                        true -> al_try(fun() -> node_connect(FromNid, FromHost, FromPort) end);
                                        false -> nil
                                    end,
                                    case al_truthy(reg_send(FromReg, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_3])) of
                                        true ->
                                            Pupd_1 = reg_track_peer(FromNid, FromReg, Peers, PeerRmons, NodeRmons),
                                            Mupd_1 = reg_merge_alist(FromAlist, MyNid, State),
                                            reg_loop(MyNid, MyPort, Mupd_1, al_at(Pupd_1, 0), al_at(Pupd_1, 1), al_at(Pupd_1, 2), Pending);
                                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end;
                                        false -> case AlVal_4 of
                                        ['peer-hello-ack', FromNid_1, FromReg_1, FromAlist_1, Waiter_4] = AlVal_5 ->
                                            case (al_truthy(wire_id_ok(FromNid_1, 1, 4294967294)) andalso
    is_pid(FromReg_1) andalso
    ((is_list(FromAlist_1) andalso FromAlist_1 =/= []) orelse
        (FromAlist_1 =:= nil orelse FromAlist_1 =:= [])) andalso
    is_pid(Waiter_4)) of
                                                true -> Key_1 = format_sexp(Waiter_4),
                                            Attempt_1 = al_map_get_or(Pending, Key_1, nil),
                                            case ((is_tuple(Attempt_1) andalso element(1, Attempt_1) =:= al_vec) andalso
                                                (not al_truthy(al_at(Attempt_1, 2))) andalso
                                                (FromNid_1 =:= al_at(Attempt_1, 0)) andalso
                                                (FromReg_1 =:= al_at(Attempt_1, 1)) andalso
                                                al_truthy(reg_send(Waiter_4, ['peer-connected', true]))) of
                                                true ->
                                                    reg_loop(
                                                        MyNid,
                                                        MyPort,
                                                        State,
                                                        Peers,
                                                        PeerRmons,
                                                        NodeRmons,
                                                        al_put(Pending, Key_1, al_vec([FromNid_1, FromReg_1, true, FromAlist_1]))
                                                    );
                                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                            end;
                                                false -> case AlVal_5 of
                                                ['peer-reg', Nm_3, Tp_1] when (is_list(Nm_3) andalso is_pid(Tp_1)) -> reg_loop(
                                                    MyNid,
                                                    MyPort,
                                                    reg_bind_name(Nm_3, Tp_1, MyNid, State),
                                                    Peers,
                                                    PeerRmons,
                                                    NodeRmons,
                                                    Pending
                                                );
                                                ['peer-unreg', Nm_4, Tp_2] when (is_list(Nm_4) andalso is_pid(Tp_2)) -> reg_loop(
                                                    MyNid,
                                                    MyPort,
                                                    case (al_map_get_or(Names, Nm_4, nil) =:= Tp_2) of
                                                        true -> reg_unbind_name(Nm_4, State);
                                                        false -> State
                                                    end,
                                                    Peers,
                                                    PeerRmons,
                                                    NodeRmons,
                                                    Pending
                                                );
                                                [down, DeadPid, _Reason] when is_pid(DeadPid) -> Key_2 = local_watch_key(DeadPid, MyNid),
                                                Victims = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_2, nil),
                                                Retired = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_2, al_at(State, 3))]),
                                                Upd_2 = evict_names_loop(Victims, Retired, Peers),
                                                reg_loop(MyNid, MyPort, Upd_2, Peers, PeerRmons, NodeRmons, Pending);
                                                [':down', Ref, DeadPid_1, _Reason_1] when (is_number(Ref) andalso is_pid(DeadPid_1)) -> RmonNames = al_at(State, 1),
                                                NameRmons = al_at(State, 2),
                                                Nm_5 = al_map_get_or(RmonNames, Ref, ""),
                                                EvictNm = (maps:is_key(Ref, RmonNames) andalso
                                                    (al_map_get_or(NameRmons, Nm_5, nil) =:= Ref) andalso
                                                    (al_map_get_or(Names, Nm_5, nil) =:= DeadPid_1)),
                                                RmonNames1 = case al_truthy(EvictNm) of
                                                    true -> maps:remove(Ref, RmonNames);
                                                    false -> RmonNames
                                                end,
                                                Names1 = case al_truthy(EvictNm) of
                                                    true -> maps:remove(Nm_5, Names);
                                                    false -> Names
                                                end,
                                                NameRmons1 = case al_truthy(EvictNm) of
                                                    true -> maps:remove(Nm_5, NameRmons);
                                                    false -> NameRmons
                                                end,
                                                Pnid = al_map_get_or(PeerRmons, Ref, -1),
                                                EvictPeer = ((Pnid >= 0) andalso
                                                    (al_map_get_or(NodeRmons, Pnid, nil) =:= Ref) andalso
                                                    (al_map_get_or(Peers, Pnid, nil) =:= DeadPid_1)),
                                                PeerRmons1 = case al_truthy(EvictPeer) of
                                                    true -> maps:remove(Ref, PeerRmons);
                                                    false -> PeerRmons
                                                end,
                                                Peers1 = case al_truthy(EvictPeer) of
                                                    true -> maps:remove(Pnid, Peers);
                                                    false -> Peers
                                                end,
                                                NodeRmons1 = case al_truthy(EvictPeer) of
                                                    true -> maps:remove(Pnid, NodeRmons);
                                                    false -> NodeRmons
                                                end,
                                                reg_loop(
                                                    MyNid,
                                                    MyPort,
                                                    al_vec([Names1, RmonNames1, NameRmons1, al_at(State, 3)]),
                                                    Peers1,
                                                    PeerRmons1,
                                                    NodeRmons1,
                                                    Pending
                                                );
                                                ['cmd-stop', ReplyTo_4] when is_pid(ReplyTo_4) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                                reg_send(ReplyTo_4, [stopped, true]),
                                                stopped;
                                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                            end
                                            end;
                                        ['peer-reg', Nm_6, Tp_3] when (is_list(Nm_6) andalso is_pid(Tp_3)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            reg_bind_name(Nm_6, Tp_3, MyNid, State),
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        ['peer-unreg', Nm_7, Tp_4] when (is_list(Nm_7) andalso is_pid(Tp_4)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            case (al_map_get_or(Names, Nm_7, nil) =:= Tp_4) of
                                                true -> reg_unbind_name(Nm_7, State);
                                                false -> State
                                            end,
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        [down, DeadPid_2, _Reason_2] when is_pid(DeadPid_2) -> Key_3 = local_watch_key(DeadPid_2, MyNid),
                                        Victims_1 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_3, nil),
                                        Retired_1 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_3, al_at(State, 3))]),
                                        Upd_3 = evict_names_loop(Victims_1, Retired_1, Peers),
                                        reg_loop(MyNid, MyPort, Upd_3, Peers, PeerRmons, NodeRmons, Pending);
                                        [':down', Ref_1, DeadPid_3, _Reason_3] when (is_number(Ref_1) andalso is_pid(DeadPid_3)) -> RmonNames_1 = al_at(State, 1),
                                        NameRmons_1 = al_at(State, 2),
                                        Nm_8 = al_map_get_or(RmonNames_1, Ref_1, ""),
                                        EvictNm_1 = (maps:is_key(Ref_1, RmonNames_1) andalso
                                            (al_map_get_or(NameRmons_1, Nm_8, nil) =:= Ref_1) andalso
                                            (al_map_get_or(Names, Nm_8, nil) =:= DeadPid_3)),
                                        RmonNames1_1 = case al_truthy(EvictNm_1) of
                                            true -> maps:remove(Ref_1, RmonNames_1);
                                            false -> RmonNames_1
                                        end,
                                        Names1_1 = case al_truthy(EvictNm_1) of
                                            true -> maps:remove(Nm_8, Names);
                                            false -> Names
                                        end,
                                        NameRmons1_1 = case al_truthy(EvictNm_1) of
                                            true -> maps:remove(Nm_8, NameRmons_1);
                                            false -> NameRmons_1
                                        end,
                                        Pnid_1 = al_map_get_or(PeerRmons, Ref_1, -1),
                                        EvictPeer_1 = ((Pnid_1 >= 0) andalso
                                            (al_map_get_or(NodeRmons, Pnid_1, nil) =:= Ref_1) andalso
                                            (al_map_get_or(Peers, Pnid_1, nil) =:= DeadPid_3)),
                                        PeerRmons1_1 = case al_truthy(EvictPeer_1) of
                                            true -> maps:remove(Ref_1, PeerRmons);
                                            false -> PeerRmons
                                        end,
                                        Peers1_1 = case al_truthy(EvictPeer_1) of
                                            true -> maps:remove(Pnid_1, Peers);
                                            false -> Peers
                                        end,
                                        NodeRmons1_1 = case al_truthy(EvictPeer_1) of
                                            true -> maps:remove(Pnid_1, NodeRmons);
                                            false -> NodeRmons
                                        end,
                                        reg_loop(
                                            MyNid,
                                            MyPort,
                                            al_vec([Names1_1, RmonNames1_1, NameRmons1_1, al_at(State, 3)]),
                                            Peers1_1,
                                            PeerRmons1_1,
                                            NodeRmons1_1,
                                            Pending
                                        );
                                        ['cmd-stop', ReplyTo_5] when is_pid(ReplyTo_5) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                        reg_send(ReplyTo_5, [stopped, true]),
                                        stopped;
                                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end
                                    end;
                                ['peer-hello-ack', FromNid_2, FromReg_2, FromAlist_2, Waiter_5] = AlVal_6 ->
                                    case (al_truthy(wire_id_ok(FromNid_2, 1, 4294967294)) andalso
    is_pid(FromReg_2) andalso
    ((is_list(FromAlist_2) andalso FromAlist_2 =/= []) orelse
        (FromAlist_2 =:= nil orelse FromAlist_2 =:= [])) andalso
    is_pid(Waiter_5)) of
                                        true -> Key_4 = format_sexp(Waiter_5),
                                    Attempt_2 = al_map_get_or(Pending, Key_4, nil),
                                    case ((is_tuple(Attempt_2) andalso element(1, Attempt_2) =:= al_vec) andalso
                                        (not al_truthy(al_at(Attempt_2, 2))) andalso
                                        (FromNid_2 =:= al_at(Attempt_2, 0)) andalso
                                        (FromReg_2 =:= al_at(Attempt_2, 1)) andalso
                                        al_truthy(reg_send(Waiter_5, ['peer-connected', true]))) of
                                        true ->
                                            reg_loop(
                                                MyNid,
                                                MyPort,
                                                State,
                                                Peers,
                                                PeerRmons,
                                                NodeRmons,
                                                al_put(Pending, Key_4, al_vec([FromNid_2, FromReg_2, true, FromAlist_2]))
                                            );
                                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end;
                                        false -> case AlVal_6 of
                                        ['peer-reg', Nm_9, Tp_5] when (is_list(Nm_9) andalso is_pid(Tp_5)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            reg_bind_name(Nm_9, Tp_5, MyNid, State),
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        ['peer-unreg', Nm_10, Tp_6] when (is_list(Nm_10) andalso is_pid(Tp_6)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            case (al_map_get_or(Names, Nm_10, nil) =:= Tp_6) of
                                                true -> reg_unbind_name(Nm_10, State);
                                                false -> State
                                            end,
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        [down, DeadPid_4, _Reason_4] when is_pid(DeadPid_4) -> Key_5 = local_watch_key(DeadPid_4, MyNid),
                                        Victims_2 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_5, nil),
                                        Retired_2 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_5, al_at(State, 3))]),
                                        Upd_4 = evict_names_loop(Victims_2, Retired_2, Peers),
                                        reg_loop(MyNid, MyPort, Upd_4, Peers, PeerRmons, NodeRmons, Pending);
                                        [':down', Ref_2, DeadPid_5, _Reason_5] when (is_number(Ref_2) andalso is_pid(DeadPid_5)) -> RmonNames_2 = al_at(State, 1),
                                        NameRmons_2 = al_at(State, 2),
                                        Nm_11 = al_map_get_or(RmonNames_2, Ref_2, ""),
                                        EvictNm_2 = (maps:is_key(Ref_2, RmonNames_2) andalso
                                            (al_map_get_or(NameRmons_2, Nm_11, nil) =:= Ref_2) andalso
                                            (al_map_get_or(Names, Nm_11, nil) =:= DeadPid_5)),
                                        RmonNames1_2 = case al_truthy(EvictNm_2) of
                                            true -> maps:remove(Ref_2, RmonNames_2);
                                            false -> RmonNames_2
                                        end,
                                        Names1_2 = case al_truthy(EvictNm_2) of
                                            true -> maps:remove(Nm_11, Names);
                                            false -> Names
                                        end,
                                        NameRmons1_2 = case al_truthy(EvictNm_2) of
                                            true -> maps:remove(Nm_11, NameRmons_2);
                                            false -> NameRmons_2
                                        end,
                                        Pnid_2 = al_map_get_or(PeerRmons, Ref_2, -1),
                                        EvictPeer_2 = ((Pnid_2 >= 0) andalso
                                            (al_map_get_or(NodeRmons, Pnid_2, nil) =:= Ref_2) andalso
                                            (al_map_get_or(Peers, Pnid_2, nil) =:= DeadPid_5)),
                                        PeerRmons1_2 = case al_truthy(EvictPeer_2) of
                                            true -> maps:remove(Ref_2, PeerRmons);
                                            false -> PeerRmons
                                        end,
                                        Peers1_2 = case al_truthy(EvictPeer_2) of
                                            true -> maps:remove(Pnid_2, Peers);
                                            false -> Peers
                                        end,
                                        NodeRmons1_2 = case al_truthy(EvictPeer_2) of
                                            true -> maps:remove(Pnid_2, NodeRmons);
                                            false -> NodeRmons
                                        end,
                                        reg_loop(
                                            MyNid,
                                            MyPort,
                                            al_vec([Names1_2, RmonNames1_2, NameRmons1_2, al_at(State, 3)]),
                                            Peers1_2,
                                            PeerRmons1_2,
                                            NodeRmons1_2,
                                            Pending
                                        );
                                        ['cmd-stop', ReplyTo_6] when is_pid(ReplyTo_6) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                        reg_send(ReplyTo_6, [stopped, true]),
                                        stopped;
                                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end
                                    end;
                                ['peer-reg', Nm_12, Tp_7] when (is_list(Nm_12) andalso is_pid(Tp_7)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_12, Tp_7, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_13, Tp_8] when (is_list(Nm_13) andalso is_pid(Tp_8)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_13, nil) =:= Tp_8) of
                                        true -> reg_unbind_name(Nm_13, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_6, _Reason_6] when is_pid(DeadPid_6) -> Key_6 = local_watch_key(DeadPid_6, MyNid),
                                Victims_3 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_6, nil),
                                Retired_3 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_6, al_at(State, 3))]),
                                Upd_5 = evict_names_loop(Victims_3, Retired_3, Peers),
                                reg_loop(MyNid, MyPort, Upd_5, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_3, DeadPid_7, _Reason_7] when (is_number(Ref_3) andalso is_pid(DeadPid_7)) -> RmonNames_3 = al_at(State, 1),
                                NameRmons_3 = al_at(State, 2),
                                Nm_14 = al_map_get_or(RmonNames_3, Ref_3, ""),
                                EvictNm_3 = (maps:is_key(Ref_3, RmonNames_3) andalso
                                    (al_map_get_or(NameRmons_3, Nm_14, nil) =:= Ref_3) andalso
                                    (al_map_get_or(Names, Nm_14, nil) =:= DeadPid_7)),
                                RmonNames1_3 = case al_truthy(EvictNm_3) of
                                    true -> maps:remove(Ref_3, RmonNames_3);
                                    false -> RmonNames_3
                                end,
                                Names1_3 = case al_truthy(EvictNm_3) of
                                    true -> maps:remove(Nm_14, Names);
                                    false -> Names
                                end,
                                NameRmons1_3 = case al_truthy(EvictNm_3) of
                                    true -> maps:remove(Nm_14, NameRmons_3);
                                    false -> NameRmons_3
                                end,
                                Pnid_3 = al_map_get_or(PeerRmons, Ref_3, -1),
                                EvictPeer_3 = ((Pnid_3 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_3, nil) =:= Ref_3) andalso
                                    (al_map_get_or(Peers, Pnid_3, nil) =:= DeadPid_7)),
                                PeerRmons1_3 = case al_truthy(EvictPeer_3) of
                                    true -> maps:remove(Ref_3, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_3 = case al_truthy(EvictPeer_3) of
                                    true -> maps:remove(Pnid_3, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_3 = case al_truthy(EvictPeer_3) of
                                    true -> maps:remove(Pnid_3, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_3, RmonNames1_3, NameRmons1_3, al_at(State, 3)]),
                                    Peers1_3,
                                    PeerRmons1_3,
                                    NodeRmons1_3,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_7] when is_pid(ReplyTo_7) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_7, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-hello', FromNid_3, FromHost_1, FromPort_1, FromReg_3, FromAlist_3, Waiter_6] = AlVal_7 ->
                            case (al_truthy(wire_id_ok(FromNid_3, 1, 4294967294)) andalso
    (not (FromNid_3 =:= MyNid)) andalso
    is_list(FromHost_1) andalso
    al_truthy(wire_id_ok(FromPort_1, 0, 65535)) andalso
    is_pid(FromReg_3) andalso
    al_truthy(pid_on_node(FromReg_3, FromNid_3)) andalso
    ((is_list(FromAlist_3) andalso FromAlist_3 =/= []) orelse
        (FromAlist_3 =:= nil orelse FromAlist_3 =:= [])) andalso
    is_pid(Waiter_6) andalso
    al_truthy(pid_on_node(Waiter_6, FromNid_3))) of
                                true -> case ((not maps:is_key(FromNid_3, Peers)) andalso (FromPort_1 > 0)) of
                                true -> al_try(fun() -> node_connect(FromNid_3, FromHost_1, FromPort_1) end);
                                false -> nil
                            end,
                            case al_truthy(reg_send(FromReg_3, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_6])) of
                                true ->
                                    Pupd_2 = reg_track_peer(FromNid_3, FromReg_3, Peers, PeerRmons, NodeRmons),
                                    Mupd_2 = reg_merge_alist(FromAlist_3, MyNid, State),
                                    reg_loop(MyNid, MyPort, Mupd_2, al_at(Pupd_2, 0), al_at(Pupd_2, 1), al_at(Pupd_2, 2), Pending);
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_7 of
                                ['peer-hello-ack', FromNid_4, FromReg_4, FromAlist_4, Waiter_7] = AlVal_8 ->
                                    case (al_truthy(wire_id_ok(FromNid_4, 1, 4294967294)) andalso
    is_pid(FromReg_4) andalso
    ((is_list(FromAlist_4) andalso FromAlist_4 =/= []) orelse
        (FromAlist_4 =:= nil orelse FromAlist_4 =:= [])) andalso
    is_pid(Waiter_7)) of
                                        true -> Key_7 = format_sexp(Waiter_7),
                                    Attempt_3 = al_map_get_or(Pending, Key_7, nil),
                                    case ((is_tuple(Attempt_3) andalso element(1, Attempt_3) =:= al_vec) andalso
                                        (not al_truthy(al_at(Attempt_3, 2))) andalso
                                        (FromNid_4 =:= al_at(Attempt_3, 0)) andalso
                                        (FromReg_4 =:= al_at(Attempt_3, 1)) andalso
                                        al_truthy(reg_send(Waiter_7, ['peer-connected', true]))) of
                                        true ->
                                            reg_loop(
                                                MyNid,
                                                MyPort,
                                                State,
                                                Peers,
                                                PeerRmons,
                                                NodeRmons,
                                                al_put(Pending, Key_7, al_vec([FromNid_4, FromReg_4, true, FromAlist_4]))
                                            );
                                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end;
                                        false -> case AlVal_8 of
                                        ['peer-reg', Nm_15, Tp_9] when (is_list(Nm_15) andalso is_pid(Tp_9)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            reg_bind_name(Nm_15, Tp_9, MyNid, State),
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        ['peer-unreg', Nm_16, Tp_10] when (is_list(Nm_16) andalso is_pid(Tp_10)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            case (al_map_get_or(Names, Nm_16, nil) =:= Tp_10) of
                                                true -> reg_unbind_name(Nm_16, State);
                                                false -> State
                                            end,
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        [down, DeadPid_8, _Reason_8] when is_pid(DeadPid_8) -> Key_8 = local_watch_key(DeadPid_8, MyNid),
                                        Victims_4 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_8, nil),
                                        Retired_4 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_8, al_at(State, 3))]),
                                        Upd_6 = evict_names_loop(Victims_4, Retired_4, Peers),
                                        reg_loop(MyNid, MyPort, Upd_6, Peers, PeerRmons, NodeRmons, Pending);
                                        [':down', Ref_4, DeadPid_9, _Reason_9] when (is_number(Ref_4) andalso is_pid(DeadPid_9)) -> RmonNames_4 = al_at(State, 1),
                                        NameRmons_4 = al_at(State, 2),
                                        Nm_17 = al_map_get_or(RmonNames_4, Ref_4, ""),
                                        EvictNm_4 = (maps:is_key(Ref_4, RmonNames_4) andalso
                                            (al_map_get_or(NameRmons_4, Nm_17, nil) =:= Ref_4) andalso
                                            (al_map_get_or(Names, Nm_17, nil) =:= DeadPid_9)),
                                        RmonNames1_4 = case al_truthy(EvictNm_4) of
                                            true -> maps:remove(Ref_4, RmonNames_4);
                                            false -> RmonNames_4
                                        end,
                                        Names1_4 = case al_truthy(EvictNm_4) of
                                            true -> maps:remove(Nm_17, Names);
                                            false -> Names
                                        end,
                                        NameRmons1_4 = case al_truthy(EvictNm_4) of
                                            true -> maps:remove(Nm_17, NameRmons_4);
                                            false -> NameRmons_4
                                        end,
                                        Pnid_4 = al_map_get_or(PeerRmons, Ref_4, -1),
                                        EvictPeer_4 = ((Pnid_4 >= 0) andalso
                                            (al_map_get_or(NodeRmons, Pnid_4, nil) =:= Ref_4) andalso
                                            (al_map_get_or(Peers, Pnid_4, nil) =:= DeadPid_9)),
                                        PeerRmons1_4 = case al_truthy(EvictPeer_4) of
                                            true -> maps:remove(Ref_4, PeerRmons);
                                            false -> PeerRmons
                                        end,
                                        Peers1_4 = case al_truthy(EvictPeer_4) of
                                            true -> maps:remove(Pnid_4, Peers);
                                            false -> Peers
                                        end,
                                        NodeRmons1_4 = case al_truthy(EvictPeer_4) of
                                            true -> maps:remove(Pnid_4, NodeRmons);
                                            false -> NodeRmons
                                        end,
                                        reg_loop(
                                            MyNid,
                                            MyPort,
                                            al_vec([Names1_4, RmonNames1_4, NameRmons1_4, al_at(State, 3)]),
                                            Peers1_4,
                                            PeerRmons1_4,
                                            NodeRmons1_4,
                                            Pending
                                        );
                                        ['cmd-stop', ReplyTo_8] when is_pid(ReplyTo_8) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                        reg_send(ReplyTo_8, [stopped, true]),
                                        stopped;
                                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end
                                    end;
                                ['peer-reg', Nm_18, Tp_11] when (is_list(Nm_18) andalso is_pid(Tp_11)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_18, Tp_11, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_19, Tp_12] when (is_list(Nm_19) andalso is_pid(Tp_12)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_19, nil) =:= Tp_12) of
                                        true -> reg_unbind_name(Nm_19, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_10, _Reason_10] when is_pid(DeadPid_10) -> Key_9 = local_watch_key(DeadPid_10, MyNid),
                                Victims_5 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_9, nil),
                                Retired_5 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_9, al_at(State, 3))]),
                                Upd_7 = evict_names_loop(Victims_5, Retired_5, Peers),
                                reg_loop(MyNid, MyPort, Upd_7, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_5, DeadPid_11, _Reason_11] when (is_number(Ref_5) andalso is_pid(DeadPid_11)) -> RmonNames_5 = al_at(State, 1),
                                NameRmons_5 = al_at(State, 2),
                                Nm_20 = al_map_get_or(RmonNames_5, Ref_5, ""),
                                EvictNm_5 = (maps:is_key(Ref_5, RmonNames_5) andalso
                                    (al_map_get_or(NameRmons_5, Nm_20, nil) =:= Ref_5) andalso
                                    (al_map_get_or(Names, Nm_20, nil) =:= DeadPid_11)),
                                RmonNames1_5 = case al_truthy(EvictNm_5) of
                                    true -> maps:remove(Ref_5, RmonNames_5);
                                    false -> RmonNames_5
                                end,
                                Names1_5 = case al_truthy(EvictNm_5) of
                                    true -> maps:remove(Nm_20, Names);
                                    false -> Names
                                end,
                                NameRmons1_5 = case al_truthy(EvictNm_5) of
                                    true -> maps:remove(Nm_20, NameRmons_5);
                                    false -> NameRmons_5
                                end,
                                Pnid_5 = al_map_get_or(PeerRmons, Ref_5, -1),
                                EvictPeer_5 = ((Pnid_5 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_5, nil) =:= Ref_5) andalso
                                    (al_map_get_or(Peers, Pnid_5, nil) =:= DeadPid_11)),
                                PeerRmons1_5 = case al_truthy(EvictPeer_5) of
                                    true -> maps:remove(Ref_5, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_5 = case al_truthy(EvictPeer_5) of
                                    true -> maps:remove(Pnid_5, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_5 = case al_truthy(EvictPeer_5) of
                                    true -> maps:remove(Pnid_5, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_5, RmonNames1_5, NameRmons1_5, al_at(State, 3)]),
                                    Peers1_5,
                                    PeerRmons1_5,
                                    NodeRmons1_5,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_9] when is_pid(ReplyTo_9) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_9, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-hello-ack', FromNid_5, FromReg_5, FromAlist_5, Waiter_8] = AlVal_9 ->
                            case (al_truthy(wire_id_ok(FromNid_5, 1, 4294967294)) andalso
    is_pid(FromReg_5) andalso
    ((is_list(FromAlist_5) andalso FromAlist_5 =/= []) orelse
        (FromAlist_5 =:= nil orelse FromAlist_5 =:= [])) andalso
    is_pid(Waiter_8)) of
                                true -> Key_10 = format_sexp(Waiter_8),
                            Attempt_4 = al_map_get_or(Pending, Key_10, nil),
                            case ((is_tuple(Attempt_4) andalso element(1, Attempt_4) =:= al_vec) andalso
                                (not al_truthy(al_at(Attempt_4, 2))) andalso
                                (FromNid_5 =:= al_at(Attempt_4, 0)) andalso
                                (FromReg_5 =:= al_at(Attempt_4, 1)) andalso
                                al_truthy(reg_send(Waiter_8, ['peer-connected', true]))) of
                                true ->
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        State,
                                        Peers,
                                        PeerRmons,
                                        NodeRmons,
                                        al_put(Pending, Key_10, al_vec([FromNid_5, FromReg_5, true, FromAlist_5]))
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_9 of
                                ['peer-reg', Nm_21, Tp_13] when (is_list(Nm_21) andalso is_pid(Tp_13)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_21, Tp_13, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_22, Tp_14] when (is_list(Nm_22) andalso is_pid(Tp_14)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_22, nil) =:= Tp_14) of
                                        true -> reg_unbind_name(Nm_22, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_12, _Reason_12] when is_pid(DeadPid_12) -> Key_11 = local_watch_key(DeadPid_12, MyNid),
                                Victims_6 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_11, nil),
                                Retired_6 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_11, al_at(State, 3))]),
                                Upd_8 = evict_names_loop(Victims_6, Retired_6, Peers),
                                reg_loop(MyNid, MyPort, Upd_8, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_6, DeadPid_13, _Reason_13] when (is_number(Ref_6) andalso is_pid(DeadPid_13)) -> RmonNames_6 = al_at(State, 1),
                                NameRmons_6 = al_at(State, 2),
                                Nm_23 = al_map_get_or(RmonNames_6, Ref_6, ""),
                                EvictNm_6 = (maps:is_key(Ref_6, RmonNames_6) andalso
                                    (al_map_get_or(NameRmons_6, Nm_23, nil) =:= Ref_6) andalso
                                    (al_map_get_or(Names, Nm_23, nil) =:= DeadPid_13)),
                                RmonNames1_6 = case al_truthy(EvictNm_6) of
                                    true -> maps:remove(Ref_6, RmonNames_6);
                                    false -> RmonNames_6
                                end,
                                Names1_6 = case al_truthy(EvictNm_6) of
                                    true -> maps:remove(Nm_23, Names);
                                    false -> Names
                                end,
                                NameRmons1_6 = case al_truthy(EvictNm_6) of
                                    true -> maps:remove(Nm_23, NameRmons_6);
                                    false -> NameRmons_6
                                end,
                                Pnid_6 = al_map_get_or(PeerRmons, Ref_6, -1),
                                EvictPeer_6 = ((Pnid_6 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_6, nil) =:= Ref_6) andalso
                                    (al_map_get_or(Peers, Pnid_6, nil) =:= DeadPid_13)),
                                PeerRmons1_6 = case al_truthy(EvictPeer_6) of
                                    true -> maps:remove(Ref_6, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_6 = case al_truthy(EvictPeer_6) of
                                    true -> maps:remove(Pnid_6, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_6 = case al_truthy(EvictPeer_6) of
                                    true -> maps:remove(Pnid_6, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_6, RmonNames1_6, NameRmons1_6, al_at(State, 3)]),
                                    Peers1_6,
                                    PeerRmons1_6,
                                    NodeRmons1_6,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_10] when is_pid(ReplyTo_10) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_10, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-reg', Nm_24, Tp_15] when (is_list(Nm_24) andalso is_pid(Tp_15)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_24, Tp_15, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_25, Tp_16] when (is_list(Nm_25) andalso is_pid(Tp_16)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_25, nil) =:= Tp_16) of
                                true -> reg_unbind_name(Nm_25, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_14, _Reason_14] when is_pid(DeadPid_14) -> Key_12 = local_watch_key(DeadPid_14, MyNid),
                        Victims_7 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_12, nil),
                        Retired_7 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_12, al_at(State, 3))]),
                        Upd_9 = evict_names_loop(Victims_7, Retired_7, Peers),
                        reg_loop(MyNid, MyPort, Upd_9, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_7, DeadPid_15, _Reason_15] when (is_number(Ref_7) andalso is_pid(DeadPid_15)) -> RmonNames_7 = al_at(State, 1),
                        NameRmons_7 = al_at(State, 2),
                        Nm_26 = al_map_get_or(RmonNames_7, Ref_7, ""),
                        EvictNm_7 = (maps:is_key(Ref_7, RmonNames_7) andalso
                            (al_map_get_or(NameRmons_7, Nm_26, nil) =:= Ref_7) andalso
                            (al_map_get_or(Names, Nm_26, nil) =:= DeadPid_15)),
                        RmonNames1_7 = case al_truthy(EvictNm_7) of
                            true -> maps:remove(Ref_7, RmonNames_7);
                            false -> RmonNames_7
                        end,
                        Names1_7 = case al_truthy(EvictNm_7) of
                            true -> maps:remove(Nm_26, Names);
                            false -> Names
                        end,
                        NameRmons1_7 = case al_truthy(EvictNm_7) of
                            true -> maps:remove(Nm_26, NameRmons_7);
                            false -> NameRmons_7
                        end,
                        Pnid_7 = al_map_get_or(PeerRmons, Ref_7, -1),
                        EvictPeer_7 = ((Pnid_7 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_7, nil) =:= Ref_7) andalso
                            (al_map_get_or(Peers, Pnid_7, nil) =:= DeadPid_15)),
                        PeerRmons1_7 = case al_truthy(EvictPeer_7) of
                            true -> maps:remove(Ref_7, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_7 = case al_truthy(EvictPeer_7) of
                            true -> maps:remove(Pnid_7, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_7 = case al_truthy(EvictPeer_7) of
                            true -> maps:remove(Pnid_7, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_7, RmonNames1_7, NameRmons1_7, al_at(State, 3)]),
                            Peers1_7,
                            PeerRmons1_7,
                            NodeRmons1_7,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_11] when is_pid(ReplyTo_11) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_11, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['cmd-confirm-peer', Waiter_9] = AlVal_10 ->
                    case (is_pid(Waiter_9) andalso al_truthy(pid_on_node(Waiter_9, MyNid))) of
                        true -> Key_13 = format_sexp(Waiter_9),
                    Attempt_5 = al_map_get_or(Pending, Key_13, nil),
                    case ((is_tuple(Attempt_5) andalso element(1, Attempt_5) =:= al_vec) andalso
                        al_truthy(al_at(Attempt_5, 2))) of
                        true ->
                            Pupd_3 = reg_track_peer(al_at(Attempt_5, 0), al_at(Attempt_5, 1), Peers, PeerRmons, NodeRmons),
                            Mupd_3 = reg_merge_alist(al_at(Attempt_5, 3), MyNid, State),
                            reg_loop(
                                MyNid,
                                MyPort,
                                Mupd_3,
                                al_at(Pupd_3, 0),
                                al_at(Pupd_3, 1),
                                al_at(Pupd_3, 2),
                                maps:remove(Key_13, Pending)
                            );
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_10 of
                        ['peer-hello', FromNid_6, FromHost_2, FromPort_2, FromReg_6, FromAlist_6, Waiter_10] = AlVal_11 ->
                            case (al_truthy(wire_id_ok(FromNid_6, 1, 4294967294)) andalso
    (not (FromNid_6 =:= MyNid)) andalso
    is_list(FromHost_2) andalso
    al_truthy(wire_id_ok(FromPort_2, 0, 65535)) andalso
    is_pid(FromReg_6) andalso
    al_truthy(pid_on_node(FromReg_6, FromNid_6)) andalso
    ((is_list(FromAlist_6) andalso FromAlist_6 =/= []) orelse
        (FromAlist_6 =:= nil orelse FromAlist_6 =:= [])) andalso
    is_pid(Waiter_10) andalso
    al_truthy(pid_on_node(Waiter_10, FromNid_6))) of
                                true -> case ((not maps:is_key(FromNid_6, Peers)) andalso (FromPort_2 > 0)) of
                                true -> al_try(fun() -> node_connect(FromNid_6, FromHost_2, FromPort_2) end);
                                false -> nil
                            end,
                            case al_truthy(reg_send(FromReg_6, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_10])) of
                                true ->
                                    Pupd_4 = reg_track_peer(FromNid_6, FromReg_6, Peers, PeerRmons, NodeRmons),
                                    Mupd_4 = reg_merge_alist(FromAlist_6, MyNid, State),
                                    reg_loop(MyNid, MyPort, Mupd_4, al_at(Pupd_4, 0), al_at(Pupd_4, 1), al_at(Pupd_4, 2), Pending);
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_11 of
                                ['peer-hello-ack', FromNid_7, FromReg_7, FromAlist_7, Waiter_11] = AlVal_12 ->
                                    case (al_truthy(wire_id_ok(FromNid_7, 1, 4294967294)) andalso
    is_pid(FromReg_7) andalso
    ((is_list(FromAlist_7) andalso FromAlist_7 =/= []) orelse
        (FromAlist_7 =:= nil orelse FromAlist_7 =:= [])) andalso
    is_pid(Waiter_11)) of
                                        true -> Key_14 = format_sexp(Waiter_11),
                                    Attempt_6 = al_map_get_or(Pending, Key_14, nil),
                                    case ((is_tuple(Attempt_6) andalso element(1, Attempt_6) =:= al_vec) andalso
                                        (not al_truthy(al_at(Attempt_6, 2))) andalso
                                        (FromNid_7 =:= al_at(Attempt_6, 0)) andalso
                                        (FromReg_7 =:= al_at(Attempt_6, 1)) andalso
                                        al_truthy(reg_send(Waiter_11, ['peer-connected', true]))) of
                                        true ->
                                            reg_loop(
                                                MyNid,
                                                MyPort,
                                                State,
                                                Peers,
                                                PeerRmons,
                                                NodeRmons,
                                                al_put(Pending, Key_14, al_vec([FromNid_7, FromReg_7, true, FromAlist_7]))
                                            );
                                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end;
                                        false -> case AlVal_12 of
                                        ['peer-reg', Nm_27, Tp_17] when (is_list(Nm_27) andalso is_pid(Tp_17)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            reg_bind_name(Nm_27, Tp_17, MyNid, State),
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        ['peer-unreg', Nm_28, Tp_18] when (is_list(Nm_28) andalso is_pid(Tp_18)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            case (al_map_get_or(Names, Nm_28, nil) =:= Tp_18) of
                                                true -> reg_unbind_name(Nm_28, State);
                                                false -> State
                                            end,
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        [down, DeadPid_16, _Reason_16] when is_pid(DeadPid_16) -> Key_15 = local_watch_key(DeadPid_16, MyNid),
                                        Victims_8 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_15, nil),
                                        Retired_8 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_15, al_at(State, 3))]),
                                        Upd_10 = evict_names_loop(Victims_8, Retired_8, Peers),
                                        reg_loop(MyNid, MyPort, Upd_10, Peers, PeerRmons, NodeRmons, Pending);
                                        [':down', Ref_8, DeadPid_17, _Reason_17] when (is_number(Ref_8) andalso is_pid(DeadPid_17)) -> RmonNames_8 = al_at(State, 1),
                                        NameRmons_8 = al_at(State, 2),
                                        Nm_29 = al_map_get_or(RmonNames_8, Ref_8, ""),
                                        EvictNm_8 = (maps:is_key(Ref_8, RmonNames_8) andalso
                                            (al_map_get_or(NameRmons_8, Nm_29, nil) =:= Ref_8) andalso
                                            (al_map_get_or(Names, Nm_29, nil) =:= DeadPid_17)),
                                        RmonNames1_8 = case al_truthy(EvictNm_8) of
                                            true -> maps:remove(Ref_8, RmonNames_8);
                                            false -> RmonNames_8
                                        end,
                                        Names1_8 = case al_truthy(EvictNm_8) of
                                            true -> maps:remove(Nm_29, Names);
                                            false -> Names
                                        end,
                                        NameRmons1_8 = case al_truthy(EvictNm_8) of
                                            true -> maps:remove(Nm_29, NameRmons_8);
                                            false -> NameRmons_8
                                        end,
                                        Pnid_8 = al_map_get_or(PeerRmons, Ref_8, -1),
                                        EvictPeer_8 = ((Pnid_8 >= 0) andalso
                                            (al_map_get_or(NodeRmons, Pnid_8, nil) =:= Ref_8) andalso
                                            (al_map_get_or(Peers, Pnid_8, nil) =:= DeadPid_17)),
                                        PeerRmons1_8 = case al_truthy(EvictPeer_8) of
                                            true -> maps:remove(Ref_8, PeerRmons);
                                            false -> PeerRmons
                                        end,
                                        Peers1_8 = case al_truthy(EvictPeer_8) of
                                            true -> maps:remove(Pnid_8, Peers);
                                            false -> Peers
                                        end,
                                        NodeRmons1_8 = case al_truthy(EvictPeer_8) of
                                            true -> maps:remove(Pnid_8, NodeRmons);
                                            false -> NodeRmons
                                        end,
                                        reg_loop(
                                            MyNid,
                                            MyPort,
                                            al_vec([Names1_8, RmonNames1_8, NameRmons1_8, al_at(State, 3)]),
                                            Peers1_8,
                                            PeerRmons1_8,
                                            NodeRmons1_8,
                                            Pending
                                        );
                                        ['cmd-stop', ReplyTo_12] when is_pid(ReplyTo_12) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                        reg_send(ReplyTo_12, [stopped, true]),
                                        stopped;
                                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end
                                    end;
                                ['peer-reg', Nm_30, Tp_19] when (is_list(Nm_30) andalso is_pid(Tp_19)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_30, Tp_19, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_31, Tp_20] when (is_list(Nm_31) andalso is_pid(Tp_20)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_31, nil) =:= Tp_20) of
                                        true -> reg_unbind_name(Nm_31, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_18, _Reason_18] when is_pid(DeadPid_18) -> Key_16 = local_watch_key(DeadPid_18, MyNid),
                                Victims_9 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_16, nil),
                                Retired_9 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_16, al_at(State, 3))]),
                                Upd_11 = evict_names_loop(Victims_9, Retired_9, Peers),
                                reg_loop(MyNid, MyPort, Upd_11, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_9, DeadPid_19, _Reason_19] when (is_number(Ref_9) andalso is_pid(DeadPid_19)) -> RmonNames_9 = al_at(State, 1),
                                NameRmons_9 = al_at(State, 2),
                                Nm_32 = al_map_get_or(RmonNames_9, Ref_9, ""),
                                EvictNm_9 = (maps:is_key(Ref_9, RmonNames_9) andalso
                                    (al_map_get_or(NameRmons_9, Nm_32, nil) =:= Ref_9) andalso
                                    (al_map_get_or(Names, Nm_32, nil) =:= DeadPid_19)),
                                RmonNames1_9 = case al_truthy(EvictNm_9) of
                                    true -> maps:remove(Ref_9, RmonNames_9);
                                    false -> RmonNames_9
                                end,
                                Names1_9 = case al_truthy(EvictNm_9) of
                                    true -> maps:remove(Nm_32, Names);
                                    false -> Names
                                end,
                                NameRmons1_9 = case al_truthy(EvictNm_9) of
                                    true -> maps:remove(Nm_32, NameRmons_9);
                                    false -> NameRmons_9
                                end,
                                Pnid_9 = al_map_get_or(PeerRmons, Ref_9, -1),
                                EvictPeer_9 = ((Pnid_9 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_9, nil) =:= Ref_9) andalso
                                    (al_map_get_or(Peers, Pnid_9, nil) =:= DeadPid_19)),
                                PeerRmons1_9 = case al_truthy(EvictPeer_9) of
                                    true -> maps:remove(Ref_9, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_9 = case al_truthy(EvictPeer_9) of
                                    true -> maps:remove(Pnid_9, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_9 = case al_truthy(EvictPeer_9) of
                                    true -> maps:remove(Pnid_9, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_9, RmonNames1_9, NameRmons1_9, al_at(State, 3)]),
                                    Peers1_9,
                                    PeerRmons1_9,
                                    NodeRmons1_9,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_13] when is_pid(ReplyTo_13) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_13, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-hello-ack', FromNid_8, FromReg_8, FromAlist_8, Waiter_12] = AlVal_13 ->
                            case (al_truthy(wire_id_ok(FromNid_8, 1, 4294967294)) andalso
    is_pid(FromReg_8) andalso
    ((is_list(FromAlist_8) andalso FromAlist_8 =/= []) orelse
        (FromAlist_8 =:= nil orelse FromAlist_8 =:= [])) andalso
    is_pid(Waiter_12)) of
                                true -> Key_17 = format_sexp(Waiter_12),
                            Attempt_7 = al_map_get_or(Pending, Key_17, nil),
                            case ((is_tuple(Attempt_7) andalso element(1, Attempt_7) =:= al_vec) andalso
                                (not al_truthy(al_at(Attempt_7, 2))) andalso
                                (FromNid_8 =:= al_at(Attempt_7, 0)) andalso
                                (FromReg_8 =:= al_at(Attempt_7, 1)) andalso
                                al_truthy(reg_send(Waiter_12, ['peer-connected', true]))) of
                                true ->
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        State,
                                        Peers,
                                        PeerRmons,
                                        NodeRmons,
                                        al_put(Pending, Key_17, al_vec([FromNid_8, FromReg_8, true, FromAlist_8]))
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_13 of
                                ['peer-reg', Nm_33, Tp_21] when (is_list(Nm_33) andalso is_pid(Tp_21)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_33, Tp_21, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_34, Tp_22] when (is_list(Nm_34) andalso is_pid(Tp_22)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_34, nil) =:= Tp_22) of
                                        true -> reg_unbind_name(Nm_34, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_20, _Reason_20] when is_pid(DeadPid_20) -> Key_18 = local_watch_key(DeadPid_20, MyNid),
                                Victims_10 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_18, nil),
                                Retired_10 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_18, al_at(State, 3))]),
                                Upd_12 = evict_names_loop(Victims_10, Retired_10, Peers),
                                reg_loop(MyNid, MyPort, Upd_12, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_10, DeadPid_21, _Reason_21] when (is_number(Ref_10) andalso is_pid(DeadPid_21)) -> RmonNames_10 = al_at(State, 1),
                                NameRmons_10 = al_at(State, 2),
                                Nm_35 = al_map_get_or(RmonNames_10, Ref_10, ""),
                                EvictNm_10 = (maps:is_key(Ref_10, RmonNames_10) andalso
                                    (al_map_get_or(NameRmons_10, Nm_35, nil) =:= Ref_10) andalso
                                    (al_map_get_or(Names, Nm_35, nil) =:= DeadPid_21)),
                                RmonNames1_10 = case al_truthy(EvictNm_10) of
                                    true -> maps:remove(Ref_10, RmonNames_10);
                                    false -> RmonNames_10
                                end,
                                Names1_10 = case al_truthy(EvictNm_10) of
                                    true -> maps:remove(Nm_35, Names);
                                    false -> Names
                                end,
                                NameRmons1_10 = case al_truthy(EvictNm_10) of
                                    true -> maps:remove(Nm_35, NameRmons_10);
                                    false -> NameRmons_10
                                end,
                                Pnid_10 = al_map_get_or(PeerRmons, Ref_10, -1),
                                EvictPeer_10 = ((Pnid_10 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_10, nil) =:= Ref_10) andalso
                                    (al_map_get_or(Peers, Pnid_10, nil) =:= DeadPid_21)),
                                PeerRmons1_10 = case al_truthy(EvictPeer_10) of
                                    true -> maps:remove(Ref_10, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_10 = case al_truthy(EvictPeer_10) of
                                    true -> maps:remove(Pnid_10, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_10 = case al_truthy(EvictPeer_10) of
                                    true -> maps:remove(Pnid_10, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_10, RmonNames1_10, NameRmons1_10, al_at(State, 3)]),
                                    Peers1_10,
                                    PeerRmons1_10,
                                    NodeRmons1_10,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_14] when is_pid(ReplyTo_14) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_14, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-reg', Nm_36, Tp_23] when (is_list(Nm_36) andalso is_pid(Tp_23)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_36, Tp_23, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_37, Tp_24] when (is_list(Nm_37) andalso is_pid(Tp_24)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_37, nil) =:= Tp_24) of
                                true -> reg_unbind_name(Nm_37, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_22, _Reason_22] when is_pid(DeadPid_22) -> Key_19 = local_watch_key(DeadPid_22, MyNid),
                        Victims_11 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_19, nil),
                        Retired_11 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_19, al_at(State, 3))]),
                        Upd_13 = evict_names_loop(Victims_11, Retired_11, Peers),
                        reg_loop(MyNid, MyPort, Upd_13, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_11, DeadPid_23, _Reason_23] when (is_number(Ref_11) andalso is_pid(DeadPid_23)) -> RmonNames_11 = al_at(State, 1),
                        NameRmons_11 = al_at(State, 2),
                        Nm_38 = al_map_get_or(RmonNames_11, Ref_11, ""),
                        EvictNm_11 = (maps:is_key(Ref_11, RmonNames_11) andalso
                            (al_map_get_or(NameRmons_11, Nm_38, nil) =:= Ref_11) andalso
                            (al_map_get_or(Names, Nm_38, nil) =:= DeadPid_23)),
                        RmonNames1_11 = case al_truthy(EvictNm_11) of
                            true -> maps:remove(Ref_11, RmonNames_11);
                            false -> RmonNames_11
                        end,
                        Names1_11 = case al_truthy(EvictNm_11) of
                            true -> maps:remove(Nm_38, Names);
                            false -> Names
                        end,
                        NameRmons1_11 = case al_truthy(EvictNm_11) of
                            true -> maps:remove(Nm_38, NameRmons_11);
                            false -> NameRmons_11
                        end,
                        Pnid_11 = al_map_get_or(PeerRmons, Ref_11, -1),
                        EvictPeer_11 = ((Pnid_11 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_11, nil) =:= Ref_11) andalso
                            (al_map_get_or(Peers, Pnid_11, nil) =:= DeadPid_23)),
                        PeerRmons1_11 = case al_truthy(EvictPeer_11) of
                            true -> maps:remove(Ref_11, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_11 = case al_truthy(EvictPeer_11) of
                            true -> maps:remove(Pnid_11, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_11 = case al_truthy(EvictPeer_11) of
                            true -> maps:remove(Pnid_11, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_11, RmonNames1_11, NameRmons1_11, al_at(State, 3)]),
                            Peers1_11,
                            PeerRmons1_11,
                            NodeRmons1_11,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_15] when is_pid(ReplyTo_15) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_15, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-hello', FromNid_9, FromHost_3, FromPort_3, FromReg_9, FromAlist_9, Waiter_13] = AlVal_14 ->
                    case (al_truthy(wire_id_ok(FromNid_9, 1, 4294967294)) andalso
    (not (FromNid_9 =:= MyNid)) andalso
    is_list(FromHost_3) andalso
    al_truthy(wire_id_ok(FromPort_3, 0, 65535)) andalso
    is_pid(FromReg_9) andalso
    al_truthy(pid_on_node(FromReg_9, FromNid_9)) andalso
    ((is_list(FromAlist_9) andalso FromAlist_9 =/= []) orelse
        (FromAlist_9 =:= nil orelse FromAlist_9 =:= [])) andalso
    is_pid(Waiter_13) andalso
    al_truthy(pid_on_node(Waiter_13, FromNid_9))) of
                        true -> case ((not maps:is_key(FromNid_9, Peers)) andalso (FromPort_3 > 0)) of
                        true -> al_try(fun() -> node_connect(FromNid_9, FromHost_3, FromPort_3) end);
                        false -> nil
                    end,
                    case al_truthy(reg_send(FromReg_9, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_13])) of
                        true ->
                            Pupd_5 = reg_track_peer(FromNid_9, FromReg_9, Peers, PeerRmons, NodeRmons),
                            Mupd_5 = reg_merge_alist(FromAlist_9, MyNid, State),
                            reg_loop(MyNid, MyPort, Mupd_5, al_at(Pupd_5, 0), al_at(Pupd_5, 1), al_at(Pupd_5, 2), Pending);
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_14 of
                        ['peer-hello-ack', FromNid_10, FromReg_10, FromAlist_10, Waiter_14] = AlVal_15 ->
                            case (al_truthy(wire_id_ok(FromNid_10, 1, 4294967294)) andalso
    is_pid(FromReg_10) andalso
    ((is_list(FromAlist_10) andalso FromAlist_10 =/= []) orelse
        (FromAlist_10 =:= nil orelse FromAlist_10 =:= [])) andalso
    is_pid(Waiter_14)) of
                                true -> Key_20 = format_sexp(Waiter_14),
                            Attempt_8 = al_map_get_or(Pending, Key_20, nil),
                            case ((is_tuple(Attempt_8) andalso element(1, Attempt_8) =:= al_vec) andalso
                                (not al_truthy(al_at(Attempt_8, 2))) andalso
                                (FromNid_10 =:= al_at(Attempt_8, 0)) andalso
                                (FromReg_10 =:= al_at(Attempt_8, 1)) andalso
                                al_truthy(reg_send(Waiter_14, ['peer-connected', true]))) of
                                true ->
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        State,
                                        Peers,
                                        PeerRmons,
                                        NodeRmons,
                                        al_put(Pending, Key_20, al_vec([FromNid_10, FromReg_10, true, FromAlist_10]))
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_15 of
                                ['peer-reg', Nm_39, Tp_25] when (is_list(Nm_39) andalso is_pid(Tp_25)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_39, Tp_25, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_40, Tp_26] when (is_list(Nm_40) andalso is_pid(Tp_26)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_40, nil) =:= Tp_26) of
                                        true -> reg_unbind_name(Nm_40, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_24, _Reason_24] when is_pid(DeadPid_24) -> Key_21 = local_watch_key(DeadPid_24, MyNid),
                                Victims_12 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_21, nil),
                                Retired_12 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_21, al_at(State, 3))]),
                                Upd_14 = evict_names_loop(Victims_12, Retired_12, Peers),
                                reg_loop(MyNid, MyPort, Upd_14, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_12, DeadPid_25, _Reason_25] when (is_number(Ref_12) andalso is_pid(DeadPid_25)) -> RmonNames_12 = al_at(State, 1),
                                NameRmons_12 = al_at(State, 2),
                                Nm_41 = al_map_get_or(RmonNames_12, Ref_12, ""),
                                EvictNm_12 = (maps:is_key(Ref_12, RmonNames_12) andalso
                                    (al_map_get_or(NameRmons_12, Nm_41, nil) =:= Ref_12) andalso
                                    (al_map_get_or(Names, Nm_41, nil) =:= DeadPid_25)),
                                RmonNames1_12 = case al_truthy(EvictNm_12) of
                                    true -> maps:remove(Ref_12, RmonNames_12);
                                    false -> RmonNames_12
                                end,
                                Names1_12 = case al_truthy(EvictNm_12) of
                                    true -> maps:remove(Nm_41, Names);
                                    false -> Names
                                end,
                                NameRmons1_12 = case al_truthy(EvictNm_12) of
                                    true -> maps:remove(Nm_41, NameRmons_12);
                                    false -> NameRmons_12
                                end,
                                Pnid_12 = al_map_get_or(PeerRmons, Ref_12, -1),
                                EvictPeer_12 = ((Pnid_12 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_12, nil) =:= Ref_12) andalso
                                    (al_map_get_or(Peers, Pnid_12, nil) =:= DeadPid_25)),
                                PeerRmons1_12 = case al_truthy(EvictPeer_12) of
                                    true -> maps:remove(Ref_12, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_12 = case al_truthy(EvictPeer_12) of
                                    true -> maps:remove(Pnid_12, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_12 = case al_truthy(EvictPeer_12) of
                                    true -> maps:remove(Pnid_12, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_12, RmonNames1_12, NameRmons1_12, al_at(State, 3)]),
                                    Peers1_12,
                                    PeerRmons1_12,
                                    NodeRmons1_12,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_16] when is_pid(ReplyTo_16) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_16, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-reg', Nm_42, Tp_27] when (is_list(Nm_42) andalso is_pid(Tp_27)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_42, Tp_27, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_43, Tp_28] when (is_list(Nm_43) andalso is_pid(Tp_28)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_43, nil) =:= Tp_28) of
                                true -> reg_unbind_name(Nm_43, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_26, _Reason_26] when is_pid(DeadPid_26) -> Key_22 = local_watch_key(DeadPid_26, MyNid),
                        Victims_13 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_22, nil),
                        Retired_13 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_22, al_at(State, 3))]),
                        Upd_15 = evict_names_loop(Victims_13, Retired_13, Peers),
                        reg_loop(MyNid, MyPort, Upd_15, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_13, DeadPid_27, _Reason_27] when (is_number(Ref_13) andalso is_pid(DeadPid_27)) -> RmonNames_13 = al_at(State, 1),
                        NameRmons_13 = al_at(State, 2),
                        Nm_44 = al_map_get_or(RmonNames_13, Ref_13, ""),
                        EvictNm_13 = (maps:is_key(Ref_13, RmonNames_13) andalso
                            (al_map_get_or(NameRmons_13, Nm_44, nil) =:= Ref_13) andalso
                            (al_map_get_or(Names, Nm_44, nil) =:= DeadPid_27)),
                        RmonNames1_13 = case al_truthy(EvictNm_13) of
                            true -> maps:remove(Ref_13, RmonNames_13);
                            false -> RmonNames_13
                        end,
                        Names1_13 = case al_truthy(EvictNm_13) of
                            true -> maps:remove(Nm_44, Names);
                            false -> Names
                        end,
                        NameRmons1_13 = case al_truthy(EvictNm_13) of
                            true -> maps:remove(Nm_44, NameRmons_13);
                            false -> NameRmons_13
                        end,
                        Pnid_13 = al_map_get_or(PeerRmons, Ref_13, -1),
                        EvictPeer_13 = ((Pnid_13 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_13, nil) =:= Ref_13) andalso
                            (al_map_get_or(Peers, Pnid_13, nil) =:= DeadPid_27)),
                        PeerRmons1_13 = case al_truthy(EvictPeer_13) of
                            true -> maps:remove(Ref_13, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_13 = case al_truthy(EvictPeer_13) of
                            true -> maps:remove(Pnid_13, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_13 = case al_truthy(EvictPeer_13) of
                            true -> maps:remove(Pnid_13, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_13, RmonNames1_13, NameRmons1_13, al_at(State, 3)]),
                            Peers1_13,
                            PeerRmons1_13,
                            NodeRmons1_13,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_17] when is_pid(ReplyTo_17) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_17, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-hello-ack', FromNid_11, FromReg_11, FromAlist_11, Waiter_15] = AlVal_16 ->
                    case (al_truthy(wire_id_ok(FromNid_11, 1, 4294967294)) andalso
    is_pid(FromReg_11) andalso
    ((is_list(FromAlist_11) andalso FromAlist_11 =/= []) orelse
        (FromAlist_11 =:= nil orelse FromAlist_11 =:= [])) andalso
    is_pid(Waiter_15)) of
                        true -> Key_23 = format_sexp(Waiter_15),
                    Attempt_9 = al_map_get_or(Pending, Key_23, nil),
                    case ((is_tuple(Attempt_9) andalso element(1, Attempt_9) =:= al_vec) andalso
                        (not al_truthy(al_at(Attempt_9, 2))) andalso
                        (FromNid_11 =:= al_at(Attempt_9, 0)) andalso
                        (FromReg_11 =:= al_at(Attempt_9, 1)) andalso
                        al_truthy(reg_send(Waiter_15, ['peer-connected', true]))) of
                        true ->
                            reg_loop(
                                MyNid,
                                MyPort,
                                State,
                                Peers,
                                PeerRmons,
                                NodeRmons,
                                al_put(Pending, Key_23, al_vec([FromNid_11, FromReg_11, true, FromAlist_11]))
                            );
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_16 of
                        ['peer-reg', Nm_45, Tp_29] when (is_list(Nm_45) andalso is_pid(Tp_29)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_45, Tp_29, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_46, Tp_30] when (is_list(Nm_46) andalso is_pid(Tp_30)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_46, nil) =:= Tp_30) of
                                true -> reg_unbind_name(Nm_46, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_28, _Reason_28] when is_pid(DeadPid_28) -> Key_24 = local_watch_key(DeadPid_28, MyNid),
                        Victims_14 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_24, nil),
                        Retired_14 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_24, al_at(State, 3))]),
                        Upd_16 = evict_names_loop(Victims_14, Retired_14, Peers),
                        reg_loop(MyNid, MyPort, Upd_16, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_14, DeadPid_29, _Reason_29] when (is_number(Ref_14) andalso is_pid(DeadPid_29)) -> RmonNames_14 = al_at(State, 1),
                        NameRmons_14 = al_at(State, 2),
                        Nm_47 = al_map_get_or(RmonNames_14, Ref_14, ""),
                        EvictNm_14 = (maps:is_key(Ref_14, RmonNames_14) andalso
                            (al_map_get_or(NameRmons_14, Nm_47, nil) =:= Ref_14) andalso
                            (al_map_get_or(Names, Nm_47, nil) =:= DeadPid_29)),
                        RmonNames1_14 = case al_truthy(EvictNm_14) of
                            true -> maps:remove(Ref_14, RmonNames_14);
                            false -> RmonNames_14
                        end,
                        Names1_14 = case al_truthy(EvictNm_14) of
                            true -> maps:remove(Nm_47, Names);
                            false -> Names
                        end,
                        NameRmons1_14 = case al_truthy(EvictNm_14) of
                            true -> maps:remove(Nm_47, NameRmons_14);
                            false -> NameRmons_14
                        end,
                        Pnid_14 = al_map_get_or(PeerRmons, Ref_14, -1),
                        EvictPeer_14 = ((Pnid_14 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_14, nil) =:= Ref_14) andalso
                            (al_map_get_or(Peers, Pnid_14, nil) =:= DeadPid_29)),
                        PeerRmons1_14 = case al_truthy(EvictPeer_14) of
                            true -> maps:remove(Ref_14, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_14 = case al_truthy(EvictPeer_14) of
                            true -> maps:remove(Pnid_14, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_14 = case al_truthy(EvictPeer_14) of
                            true -> maps:remove(Pnid_14, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_14, RmonNames1_14, NameRmons1_14, al_at(State, 3)]),
                            Peers1_14,
                            PeerRmons1_14,
                            NodeRmons1_14,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_18] when is_pid(ReplyTo_18) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_18, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-reg', Nm_48, Tp_31] when (is_list(Nm_48) andalso is_pid(Tp_31)) -> reg_loop(
                    MyNid,
                    MyPort,
                    reg_bind_name(Nm_48, Tp_31, MyNid, State),
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                ['peer-unreg', Nm_49, Tp_32] when (is_list(Nm_49) andalso is_pid(Tp_32)) -> reg_loop(
                    MyNid,
                    MyPort,
                    case (al_map_get_or(Names, Nm_49, nil) =:= Tp_32) of
                        true -> reg_unbind_name(Nm_49, State);
                        false -> State
                    end,
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                [down, DeadPid_30, _Reason_30] when is_pid(DeadPid_30) -> Key_25 = local_watch_key(DeadPid_30, MyNid),
                Victims_15 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_25, nil),
                Retired_15 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_25, al_at(State, 3))]),
                Upd_17 = evict_names_loop(Victims_15, Retired_15, Peers),
                reg_loop(MyNid, MyPort, Upd_17, Peers, PeerRmons, NodeRmons, Pending);
                [':down', Ref_15, DeadPid_31, _Reason_31] when (is_number(Ref_15) andalso is_pid(DeadPid_31)) -> RmonNames_15 = al_at(State, 1),
                NameRmons_15 = al_at(State, 2),
                Nm_50 = al_map_get_or(RmonNames_15, Ref_15, ""),
                EvictNm_15 = (maps:is_key(Ref_15, RmonNames_15) andalso
                    (al_map_get_or(NameRmons_15, Nm_50, nil) =:= Ref_15) andalso
                    (al_map_get_or(Names, Nm_50, nil) =:= DeadPid_31)),
                RmonNames1_15 = case al_truthy(EvictNm_15) of
                    true -> maps:remove(Ref_15, RmonNames_15);
                    false -> RmonNames_15
                end,
                Names1_15 = case al_truthy(EvictNm_15) of
                    true -> maps:remove(Nm_50, Names);
                    false -> Names
                end,
                NameRmons1_15 = case al_truthy(EvictNm_15) of
                    true -> maps:remove(Nm_50, NameRmons_15);
                    false -> NameRmons_15
                end,
                Pnid_15 = al_map_get_or(PeerRmons, Ref_15, -1),
                EvictPeer_15 = ((Pnid_15 >= 0) andalso
                    (al_map_get_or(NodeRmons, Pnid_15, nil) =:= Ref_15) andalso
                    (al_map_get_or(Peers, Pnid_15, nil) =:= DeadPid_31)),
                PeerRmons1_15 = case al_truthy(EvictPeer_15) of
                    true -> maps:remove(Ref_15, PeerRmons);
                    false -> PeerRmons
                end,
                Peers1_15 = case al_truthy(EvictPeer_15) of
                    true -> maps:remove(Pnid_15, Peers);
                    false -> Peers
                end,
                NodeRmons1_15 = case al_truthy(EvictPeer_15) of
                    true -> maps:remove(Pnid_15, NodeRmons);
                    false -> NodeRmons
                end,
                reg_loop(
                    MyNid,
                    MyPort,
                    al_vec([Names1_15, RmonNames1_15, NameRmons1_15, al_at(State, 3)]),
                    Peers1_15,
                    PeerRmons1_15,
                    NodeRmons1_15,
                    Pending
                );
                ['cmd-stop', ReplyTo_19] when is_pid(ReplyTo_19) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_19, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end
            end;
        ['cmd-cancel-peer', Waiter_16] = AlVal_17 ->
            case (is_pid(Waiter_16) andalso al_truthy(pid_on_node(Waiter_16, MyNid))) of
                true -> reg_loop(
                MyNid,
                MyPort,
                State,
                Peers,
                PeerRmons,
                NodeRmons,
                maps:remove(format_sexp(Waiter_16), Pending)
            );
                false -> case AlVal_17 of
                ['cmd-confirm-peer', Waiter_17] = AlVal_18 ->
                    case (is_pid(Waiter_17) andalso al_truthy(pid_on_node(Waiter_17, MyNid))) of
                        true -> Key_26 = format_sexp(Waiter_17),
                    Attempt_10 = al_map_get_or(Pending, Key_26, nil),
                    case ((is_tuple(Attempt_10) andalso element(1, Attempt_10) =:= al_vec) andalso
                        al_truthy(al_at(Attempt_10, 2))) of
                        true ->
                            Pupd_6 = reg_track_peer(al_at(Attempt_10, 0), al_at(Attempt_10, 1), Peers, PeerRmons, NodeRmons),
                            Mupd_6 = reg_merge_alist(al_at(Attempt_10, 3), MyNid, State),
                            reg_loop(
                                MyNid,
                                MyPort,
                                Mupd_6,
                                al_at(Pupd_6, 0),
                                al_at(Pupd_6, 1),
                                al_at(Pupd_6, 2),
                                maps:remove(Key_26, Pending)
                            );
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_18 of
                        ['peer-hello', FromNid_12, FromHost_4, FromPort_4, FromReg_12, FromAlist_12, Waiter_18] = AlVal_19 ->
                            case (al_truthy(wire_id_ok(FromNid_12, 1, 4294967294)) andalso
    (not (FromNid_12 =:= MyNid)) andalso
    is_list(FromHost_4) andalso
    al_truthy(wire_id_ok(FromPort_4, 0, 65535)) andalso
    is_pid(FromReg_12) andalso
    al_truthy(pid_on_node(FromReg_12, FromNid_12)) andalso
    ((is_list(FromAlist_12) andalso FromAlist_12 =/= []) orelse
        (FromAlist_12 =:= nil orelse FromAlist_12 =:= [])) andalso
    is_pid(Waiter_18) andalso
    al_truthy(pid_on_node(Waiter_18, FromNid_12))) of
                                true -> case ((not maps:is_key(FromNid_12, Peers)) andalso (FromPort_4 > 0)) of
                                true -> al_try(fun() -> node_connect(FromNid_12, FromHost_4, FromPort_4) end);
                                false -> nil
                            end,
                            case al_truthy(reg_send(FromReg_12, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_18])) of
                                true ->
                                    Pupd_7 = reg_track_peer(FromNid_12, FromReg_12, Peers, PeerRmons, NodeRmons),
                                    Mupd_7 = reg_merge_alist(FromAlist_12, MyNid, State),
                                    reg_loop(MyNid, MyPort, Mupd_7, al_at(Pupd_7, 0), al_at(Pupd_7, 1), al_at(Pupd_7, 2), Pending);
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_19 of
                                ['peer-hello-ack', FromNid_13, FromReg_13, FromAlist_13, Waiter_19] = AlVal_20 ->
                                    case (al_truthy(wire_id_ok(FromNid_13, 1, 4294967294)) andalso
    is_pid(FromReg_13) andalso
    ((is_list(FromAlist_13) andalso FromAlist_13 =/= []) orelse
        (FromAlist_13 =:= nil orelse FromAlist_13 =:= [])) andalso
    is_pid(Waiter_19)) of
                                        true -> Key_27 = format_sexp(Waiter_19),
                                    Attempt_11 = al_map_get_or(Pending, Key_27, nil),
                                    case ((is_tuple(Attempt_11) andalso element(1, Attempt_11) =:= al_vec) andalso
                                        (not al_truthy(al_at(Attempt_11, 2))) andalso
                                        (FromNid_13 =:= al_at(Attempt_11, 0)) andalso
                                        (FromReg_13 =:= al_at(Attempt_11, 1)) andalso
                                        al_truthy(reg_send(Waiter_19, ['peer-connected', true]))) of
                                        true ->
                                            reg_loop(
                                                MyNid,
                                                MyPort,
                                                State,
                                                Peers,
                                                PeerRmons,
                                                NodeRmons,
                                                al_put(Pending, Key_27, al_vec([FromNid_13, FromReg_13, true, FromAlist_13]))
                                            );
                                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end;
                                        false -> case AlVal_20 of
                                        ['peer-reg', Nm_51, Tp_33] when (is_list(Nm_51) andalso is_pid(Tp_33)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            reg_bind_name(Nm_51, Tp_33, MyNid, State),
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        ['peer-unreg', Nm_52, Tp_34] when (is_list(Nm_52) andalso is_pid(Tp_34)) -> reg_loop(
                                            MyNid,
                                            MyPort,
                                            case (al_map_get_or(Names, Nm_52, nil) =:= Tp_34) of
                                                true -> reg_unbind_name(Nm_52, State);
                                                false -> State
                                            end,
                                            Peers,
                                            PeerRmons,
                                            NodeRmons,
                                            Pending
                                        );
                                        [down, DeadPid_32, _Reason_32] when is_pid(DeadPid_32) -> Key_28 = local_watch_key(DeadPid_32, MyNid),
                                        Victims_16 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_28, nil),
                                        Retired_16 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_28, al_at(State, 3))]),
                                        Upd_18 = evict_names_loop(Victims_16, Retired_16, Peers),
                                        reg_loop(MyNid, MyPort, Upd_18, Peers, PeerRmons, NodeRmons, Pending);
                                        [':down', Ref_16, DeadPid_33, _Reason_33] when (is_number(Ref_16) andalso is_pid(DeadPid_33)) -> RmonNames_16 = al_at(State, 1),
                                        NameRmons_16 = al_at(State, 2),
                                        Nm_53 = al_map_get_or(RmonNames_16, Ref_16, ""),
                                        EvictNm_16 = (maps:is_key(Ref_16, RmonNames_16) andalso
                                            (al_map_get_or(NameRmons_16, Nm_53, nil) =:= Ref_16) andalso
                                            (al_map_get_or(Names, Nm_53, nil) =:= DeadPid_33)),
                                        RmonNames1_16 = case al_truthy(EvictNm_16) of
                                            true -> maps:remove(Ref_16, RmonNames_16);
                                            false -> RmonNames_16
                                        end,
                                        Names1_16 = case al_truthy(EvictNm_16) of
                                            true -> maps:remove(Nm_53, Names);
                                            false -> Names
                                        end,
                                        NameRmons1_16 = case al_truthy(EvictNm_16) of
                                            true -> maps:remove(Nm_53, NameRmons_16);
                                            false -> NameRmons_16
                                        end,
                                        Pnid_16 = al_map_get_or(PeerRmons, Ref_16, -1),
                                        EvictPeer_16 = ((Pnid_16 >= 0) andalso
                                            (al_map_get_or(NodeRmons, Pnid_16, nil) =:= Ref_16) andalso
                                            (al_map_get_or(Peers, Pnid_16, nil) =:= DeadPid_33)),
                                        PeerRmons1_16 = case al_truthy(EvictPeer_16) of
                                            true -> maps:remove(Ref_16, PeerRmons);
                                            false -> PeerRmons
                                        end,
                                        Peers1_16 = case al_truthy(EvictPeer_16) of
                                            true -> maps:remove(Pnid_16, Peers);
                                            false -> Peers
                                        end,
                                        NodeRmons1_16 = case al_truthy(EvictPeer_16) of
                                            true -> maps:remove(Pnid_16, NodeRmons);
                                            false -> NodeRmons
                                        end,
                                        reg_loop(
                                            MyNid,
                                            MyPort,
                                            al_vec([Names1_16, RmonNames1_16, NameRmons1_16, al_at(State, 3)]),
                                            Peers1_16,
                                            PeerRmons1_16,
                                            NodeRmons1_16,
                                            Pending
                                        );
                                        ['cmd-stop', ReplyTo_20] when is_pid(ReplyTo_20) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                        reg_send(ReplyTo_20, [stopped, true]),
                                        stopped;
                                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                                    end
                                    end;
                                ['peer-reg', Nm_54, Tp_35] when (is_list(Nm_54) andalso is_pid(Tp_35)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_54, Tp_35, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_55, Tp_36] when (is_list(Nm_55) andalso is_pid(Tp_36)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_55, nil) =:= Tp_36) of
                                        true -> reg_unbind_name(Nm_55, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_34, _Reason_34] when is_pid(DeadPid_34) -> Key_29 = local_watch_key(DeadPid_34, MyNid),
                                Victims_17 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_29, nil),
                                Retired_17 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_29, al_at(State, 3))]),
                                Upd_19 = evict_names_loop(Victims_17, Retired_17, Peers),
                                reg_loop(MyNid, MyPort, Upd_19, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_17, DeadPid_35, _Reason_35] when (is_number(Ref_17) andalso is_pid(DeadPid_35)) -> RmonNames_17 = al_at(State, 1),
                                NameRmons_17 = al_at(State, 2),
                                Nm_56 = al_map_get_or(RmonNames_17, Ref_17, ""),
                                EvictNm_17 = (maps:is_key(Ref_17, RmonNames_17) andalso
                                    (al_map_get_or(NameRmons_17, Nm_56, nil) =:= Ref_17) andalso
                                    (al_map_get_or(Names, Nm_56, nil) =:= DeadPid_35)),
                                RmonNames1_17 = case al_truthy(EvictNm_17) of
                                    true -> maps:remove(Ref_17, RmonNames_17);
                                    false -> RmonNames_17
                                end,
                                Names1_17 = case al_truthy(EvictNm_17) of
                                    true -> maps:remove(Nm_56, Names);
                                    false -> Names
                                end,
                                NameRmons1_17 = case al_truthy(EvictNm_17) of
                                    true -> maps:remove(Nm_56, NameRmons_17);
                                    false -> NameRmons_17
                                end,
                                Pnid_17 = al_map_get_or(PeerRmons, Ref_17, -1),
                                EvictPeer_17 = ((Pnid_17 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_17, nil) =:= Ref_17) andalso
                                    (al_map_get_or(Peers, Pnid_17, nil) =:= DeadPid_35)),
                                PeerRmons1_17 = case al_truthy(EvictPeer_17) of
                                    true -> maps:remove(Ref_17, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_17 = case al_truthy(EvictPeer_17) of
                                    true -> maps:remove(Pnid_17, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_17 = case al_truthy(EvictPeer_17) of
                                    true -> maps:remove(Pnid_17, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_17, RmonNames1_17, NameRmons1_17, al_at(State, 3)]),
                                    Peers1_17,
                                    PeerRmons1_17,
                                    NodeRmons1_17,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_21] when is_pid(ReplyTo_21) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_21, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-hello-ack', FromNid_14, FromReg_14, FromAlist_14, Waiter_20] = AlVal_21 ->
                            case (al_truthy(wire_id_ok(FromNid_14, 1, 4294967294)) andalso
    is_pid(FromReg_14) andalso
    ((is_list(FromAlist_14) andalso FromAlist_14 =/= []) orelse
        (FromAlist_14 =:= nil orelse FromAlist_14 =:= [])) andalso
    is_pid(Waiter_20)) of
                                true -> Key_30 = format_sexp(Waiter_20),
                            Attempt_12 = al_map_get_or(Pending, Key_30, nil),
                            case ((is_tuple(Attempt_12) andalso element(1, Attempt_12) =:= al_vec) andalso
                                (not al_truthy(al_at(Attempt_12, 2))) andalso
                                (FromNid_14 =:= al_at(Attempt_12, 0)) andalso
                                (FromReg_14 =:= al_at(Attempt_12, 1)) andalso
                                al_truthy(reg_send(Waiter_20, ['peer-connected', true]))) of
                                true ->
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        State,
                                        Peers,
                                        PeerRmons,
                                        NodeRmons,
                                        al_put(Pending, Key_30, al_vec([FromNid_14, FromReg_14, true, FromAlist_14]))
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_21 of
                                ['peer-reg', Nm_57, Tp_37] when (is_list(Nm_57) andalso is_pid(Tp_37)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_57, Tp_37, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_58, Tp_38] when (is_list(Nm_58) andalso is_pid(Tp_38)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_58, nil) =:= Tp_38) of
                                        true -> reg_unbind_name(Nm_58, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_36, _Reason_36] when is_pid(DeadPid_36) -> Key_31 = local_watch_key(DeadPid_36, MyNid),
                                Victims_18 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_31, nil),
                                Retired_18 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_31, al_at(State, 3))]),
                                Upd_20 = evict_names_loop(Victims_18, Retired_18, Peers),
                                reg_loop(MyNid, MyPort, Upd_20, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_18, DeadPid_37, _Reason_37] when (is_number(Ref_18) andalso is_pid(DeadPid_37)) -> RmonNames_18 = al_at(State, 1),
                                NameRmons_18 = al_at(State, 2),
                                Nm_59 = al_map_get_or(RmonNames_18, Ref_18, ""),
                                EvictNm_18 = (maps:is_key(Ref_18, RmonNames_18) andalso
                                    (al_map_get_or(NameRmons_18, Nm_59, nil) =:= Ref_18) andalso
                                    (al_map_get_or(Names, Nm_59, nil) =:= DeadPid_37)),
                                RmonNames1_18 = case al_truthy(EvictNm_18) of
                                    true -> maps:remove(Ref_18, RmonNames_18);
                                    false -> RmonNames_18
                                end,
                                Names1_18 = case al_truthy(EvictNm_18) of
                                    true -> maps:remove(Nm_59, Names);
                                    false -> Names
                                end,
                                NameRmons1_18 = case al_truthy(EvictNm_18) of
                                    true -> maps:remove(Nm_59, NameRmons_18);
                                    false -> NameRmons_18
                                end,
                                Pnid_18 = al_map_get_or(PeerRmons, Ref_18, -1),
                                EvictPeer_18 = ((Pnid_18 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_18, nil) =:= Ref_18) andalso
                                    (al_map_get_or(Peers, Pnid_18, nil) =:= DeadPid_37)),
                                PeerRmons1_18 = case al_truthy(EvictPeer_18) of
                                    true -> maps:remove(Ref_18, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_18 = case al_truthy(EvictPeer_18) of
                                    true -> maps:remove(Pnid_18, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_18 = case al_truthy(EvictPeer_18) of
                                    true -> maps:remove(Pnid_18, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_18, RmonNames1_18, NameRmons1_18, al_at(State, 3)]),
                                    Peers1_18,
                                    PeerRmons1_18,
                                    NodeRmons1_18,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_22] when is_pid(ReplyTo_22) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_22, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-reg', Nm_60, Tp_39] when (is_list(Nm_60) andalso is_pid(Tp_39)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_60, Tp_39, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_61, Tp_40] when (is_list(Nm_61) andalso is_pid(Tp_40)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_61, nil) =:= Tp_40) of
                                true -> reg_unbind_name(Nm_61, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_38, _Reason_38] when is_pid(DeadPid_38) -> Key_32 = local_watch_key(DeadPid_38, MyNid),
                        Victims_19 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_32, nil),
                        Retired_19 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_32, al_at(State, 3))]),
                        Upd_21 = evict_names_loop(Victims_19, Retired_19, Peers),
                        reg_loop(MyNid, MyPort, Upd_21, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_19, DeadPid_39, _Reason_39] when (is_number(Ref_19) andalso is_pid(DeadPid_39)) -> RmonNames_19 = al_at(State, 1),
                        NameRmons_19 = al_at(State, 2),
                        Nm_62 = al_map_get_or(RmonNames_19, Ref_19, ""),
                        EvictNm_19 = (maps:is_key(Ref_19, RmonNames_19) andalso
                            (al_map_get_or(NameRmons_19, Nm_62, nil) =:= Ref_19) andalso
                            (al_map_get_or(Names, Nm_62, nil) =:= DeadPid_39)),
                        RmonNames1_19 = case al_truthy(EvictNm_19) of
                            true -> maps:remove(Ref_19, RmonNames_19);
                            false -> RmonNames_19
                        end,
                        Names1_19 = case al_truthy(EvictNm_19) of
                            true -> maps:remove(Nm_62, Names);
                            false -> Names
                        end,
                        NameRmons1_19 = case al_truthy(EvictNm_19) of
                            true -> maps:remove(Nm_62, NameRmons_19);
                            false -> NameRmons_19
                        end,
                        Pnid_19 = al_map_get_or(PeerRmons, Ref_19, -1),
                        EvictPeer_19 = ((Pnid_19 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_19, nil) =:= Ref_19) andalso
                            (al_map_get_or(Peers, Pnid_19, nil) =:= DeadPid_39)),
                        PeerRmons1_19 = case al_truthy(EvictPeer_19) of
                            true -> maps:remove(Ref_19, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_19 = case al_truthy(EvictPeer_19) of
                            true -> maps:remove(Pnid_19, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_19 = case al_truthy(EvictPeer_19) of
                            true -> maps:remove(Pnid_19, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_19, RmonNames1_19, NameRmons1_19, al_at(State, 3)]),
                            Peers1_19,
                            PeerRmons1_19,
                            NodeRmons1_19,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_23] when is_pid(ReplyTo_23) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_23, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-hello', FromNid_15, FromHost_5, FromPort_5, FromReg_15, FromAlist_15, Waiter_21] = AlVal_22 ->
                    case (al_truthy(wire_id_ok(FromNid_15, 1, 4294967294)) andalso
    (not (FromNid_15 =:= MyNid)) andalso
    is_list(FromHost_5) andalso
    al_truthy(wire_id_ok(FromPort_5, 0, 65535)) andalso
    is_pid(FromReg_15) andalso
    al_truthy(pid_on_node(FromReg_15, FromNid_15)) andalso
    ((is_list(FromAlist_15) andalso FromAlist_15 =/= []) orelse
        (FromAlist_15 =:= nil orelse FromAlist_15 =:= [])) andalso
    is_pid(Waiter_21) andalso
    al_truthy(pid_on_node(Waiter_21, FromNid_15))) of
                        true -> case ((not maps:is_key(FromNid_15, Peers)) andalso (FromPort_5 > 0)) of
                        true -> al_try(fun() -> node_connect(FromNid_15, FromHost_5, FromPort_5) end);
                        false -> nil
                    end,
                    case al_truthy(reg_send(FromReg_15, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_21])) of
                        true ->
                            Pupd_8 = reg_track_peer(FromNid_15, FromReg_15, Peers, PeerRmons, NodeRmons),
                            Mupd_8 = reg_merge_alist(FromAlist_15, MyNid, State),
                            reg_loop(MyNid, MyPort, Mupd_8, al_at(Pupd_8, 0), al_at(Pupd_8, 1), al_at(Pupd_8, 2), Pending);
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_22 of
                        ['peer-hello-ack', FromNid_16, FromReg_16, FromAlist_16, Waiter_22] = AlVal_23 ->
                            case (al_truthy(wire_id_ok(FromNid_16, 1, 4294967294)) andalso
    is_pid(FromReg_16) andalso
    ((is_list(FromAlist_16) andalso FromAlist_16 =/= []) orelse
        (FromAlist_16 =:= nil orelse FromAlist_16 =:= [])) andalso
    is_pid(Waiter_22)) of
                                true -> Key_33 = format_sexp(Waiter_22),
                            Attempt_13 = al_map_get_or(Pending, Key_33, nil),
                            case ((is_tuple(Attempt_13) andalso element(1, Attempt_13) =:= al_vec) andalso
                                (not al_truthy(al_at(Attempt_13, 2))) andalso
                                (FromNid_16 =:= al_at(Attempt_13, 0)) andalso
                                (FromReg_16 =:= al_at(Attempt_13, 1)) andalso
                                al_truthy(reg_send(Waiter_22, ['peer-connected', true]))) of
                                true ->
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        State,
                                        Peers,
                                        PeerRmons,
                                        NodeRmons,
                                        al_put(Pending, Key_33, al_vec([FromNid_16, FromReg_16, true, FromAlist_16]))
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_23 of
                                ['peer-reg', Nm_63, Tp_41] when (is_list(Nm_63) andalso is_pid(Tp_41)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_63, Tp_41, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_64, Tp_42] when (is_list(Nm_64) andalso is_pid(Tp_42)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_64, nil) =:= Tp_42) of
                                        true -> reg_unbind_name(Nm_64, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_40, _Reason_40] when is_pid(DeadPid_40) -> Key_34 = local_watch_key(DeadPid_40, MyNid),
                                Victims_20 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_34, nil),
                                Retired_20 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_34, al_at(State, 3))]),
                                Upd_22 = evict_names_loop(Victims_20, Retired_20, Peers),
                                reg_loop(MyNid, MyPort, Upd_22, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_20, DeadPid_41, _Reason_41] when (is_number(Ref_20) andalso is_pid(DeadPid_41)) -> RmonNames_20 = al_at(State, 1),
                                NameRmons_20 = al_at(State, 2),
                                Nm_65 = al_map_get_or(RmonNames_20, Ref_20, ""),
                                EvictNm_20 = (maps:is_key(Ref_20, RmonNames_20) andalso
                                    (al_map_get_or(NameRmons_20, Nm_65, nil) =:= Ref_20) andalso
                                    (al_map_get_or(Names, Nm_65, nil) =:= DeadPid_41)),
                                RmonNames1_20 = case al_truthy(EvictNm_20) of
                                    true -> maps:remove(Ref_20, RmonNames_20);
                                    false -> RmonNames_20
                                end,
                                Names1_20 = case al_truthy(EvictNm_20) of
                                    true -> maps:remove(Nm_65, Names);
                                    false -> Names
                                end,
                                NameRmons1_20 = case al_truthy(EvictNm_20) of
                                    true -> maps:remove(Nm_65, NameRmons_20);
                                    false -> NameRmons_20
                                end,
                                Pnid_20 = al_map_get_or(PeerRmons, Ref_20, -1),
                                EvictPeer_20 = ((Pnid_20 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_20, nil) =:= Ref_20) andalso
                                    (al_map_get_or(Peers, Pnid_20, nil) =:= DeadPid_41)),
                                PeerRmons1_20 = case al_truthy(EvictPeer_20) of
                                    true -> maps:remove(Ref_20, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_20 = case al_truthy(EvictPeer_20) of
                                    true -> maps:remove(Pnid_20, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_20 = case al_truthy(EvictPeer_20) of
                                    true -> maps:remove(Pnid_20, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_20, RmonNames1_20, NameRmons1_20, al_at(State, 3)]),
                                    Peers1_20,
                                    PeerRmons1_20,
                                    NodeRmons1_20,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_24] when is_pid(ReplyTo_24) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_24, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-reg', Nm_66, Tp_43] when (is_list(Nm_66) andalso is_pid(Tp_43)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_66, Tp_43, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_67, Tp_44] when (is_list(Nm_67) andalso is_pid(Tp_44)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_67, nil) =:= Tp_44) of
                                true -> reg_unbind_name(Nm_67, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_42, _Reason_42] when is_pid(DeadPid_42) -> Key_35 = local_watch_key(DeadPid_42, MyNid),
                        Victims_21 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_35, nil),
                        Retired_21 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_35, al_at(State, 3))]),
                        Upd_23 = evict_names_loop(Victims_21, Retired_21, Peers),
                        reg_loop(MyNid, MyPort, Upd_23, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_21, DeadPid_43, _Reason_43] when (is_number(Ref_21) andalso is_pid(DeadPid_43)) -> RmonNames_21 = al_at(State, 1),
                        NameRmons_21 = al_at(State, 2),
                        Nm_68 = al_map_get_or(RmonNames_21, Ref_21, ""),
                        EvictNm_21 = (maps:is_key(Ref_21, RmonNames_21) andalso
                            (al_map_get_or(NameRmons_21, Nm_68, nil) =:= Ref_21) andalso
                            (al_map_get_or(Names, Nm_68, nil) =:= DeadPid_43)),
                        RmonNames1_21 = case al_truthy(EvictNm_21) of
                            true -> maps:remove(Ref_21, RmonNames_21);
                            false -> RmonNames_21
                        end,
                        Names1_21 = case al_truthy(EvictNm_21) of
                            true -> maps:remove(Nm_68, Names);
                            false -> Names
                        end,
                        NameRmons1_21 = case al_truthy(EvictNm_21) of
                            true -> maps:remove(Nm_68, NameRmons_21);
                            false -> NameRmons_21
                        end,
                        Pnid_21 = al_map_get_or(PeerRmons, Ref_21, -1),
                        EvictPeer_21 = ((Pnid_21 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_21, nil) =:= Ref_21) andalso
                            (al_map_get_or(Peers, Pnid_21, nil) =:= DeadPid_43)),
                        PeerRmons1_21 = case al_truthy(EvictPeer_21) of
                            true -> maps:remove(Ref_21, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_21 = case al_truthy(EvictPeer_21) of
                            true -> maps:remove(Pnid_21, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_21 = case al_truthy(EvictPeer_21) of
                            true -> maps:remove(Pnid_21, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_21, RmonNames1_21, NameRmons1_21, al_at(State, 3)]),
                            Peers1_21,
                            PeerRmons1_21,
                            NodeRmons1_21,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_25] when is_pid(ReplyTo_25) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_25, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-hello-ack', FromNid_17, FromReg_17, FromAlist_17, Waiter_23] = AlVal_24 ->
                    case (al_truthy(wire_id_ok(FromNid_17, 1, 4294967294)) andalso
    is_pid(FromReg_17) andalso
    ((is_list(FromAlist_17) andalso FromAlist_17 =/= []) orelse
        (FromAlist_17 =:= nil orelse FromAlist_17 =:= [])) andalso
    is_pid(Waiter_23)) of
                        true -> Key_36 = format_sexp(Waiter_23),
                    Attempt_14 = al_map_get_or(Pending, Key_36, nil),
                    case ((is_tuple(Attempt_14) andalso element(1, Attempt_14) =:= al_vec) andalso
                        (not al_truthy(al_at(Attempt_14, 2))) andalso
                        (FromNid_17 =:= al_at(Attempt_14, 0)) andalso
                        (FromReg_17 =:= al_at(Attempt_14, 1)) andalso
                        al_truthy(reg_send(Waiter_23, ['peer-connected', true]))) of
                        true ->
                            reg_loop(
                                MyNid,
                                MyPort,
                                State,
                                Peers,
                                PeerRmons,
                                NodeRmons,
                                al_put(Pending, Key_36, al_vec([FromNid_17, FromReg_17, true, FromAlist_17]))
                            );
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_24 of
                        ['peer-reg', Nm_69, Tp_45] when (is_list(Nm_69) andalso is_pid(Tp_45)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_69, Tp_45, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_70, Tp_46] when (is_list(Nm_70) andalso is_pid(Tp_46)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_70, nil) =:= Tp_46) of
                                true -> reg_unbind_name(Nm_70, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_44, _Reason_44] when is_pid(DeadPid_44) -> Key_37 = local_watch_key(DeadPid_44, MyNid),
                        Victims_22 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_37, nil),
                        Retired_22 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_37, al_at(State, 3))]),
                        Upd_24 = evict_names_loop(Victims_22, Retired_22, Peers),
                        reg_loop(MyNid, MyPort, Upd_24, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_22, DeadPid_45, _Reason_45] when (is_number(Ref_22) andalso is_pid(DeadPid_45)) -> RmonNames_22 = al_at(State, 1),
                        NameRmons_22 = al_at(State, 2),
                        Nm_71 = al_map_get_or(RmonNames_22, Ref_22, ""),
                        EvictNm_22 = (maps:is_key(Ref_22, RmonNames_22) andalso
                            (al_map_get_or(NameRmons_22, Nm_71, nil) =:= Ref_22) andalso
                            (al_map_get_or(Names, Nm_71, nil) =:= DeadPid_45)),
                        RmonNames1_22 = case al_truthy(EvictNm_22) of
                            true -> maps:remove(Ref_22, RmonNames_22);
                            false -> RmonNames_22
                        end,
                        Names1_22 = case al_truthy(EvictNm_22) of
                            true -> maps:remove(Nm_71, Names);
                            false -> Names
                        end,
                        NameRmons1_22 = case al_truthy(EvictNm_22) of
                            true -> maps:remove(Nm_71, NameRmons_22);
                            false -> NameRmons_22
                        end,
                        Pnid_22 = al_map_get_or(PeerRmons, Ref_22, -1),
                        EvictPeer_22 = ((Pnid_22 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_22, nil) =:= Ref_22) andalso
                            (al_map_get_or(Peers, Pnid_22, nil) =:= DeadPid_45)),
                        PeerRmons1_22 = case al_truthy(EvictPeer_22) of
                            true -> maps:remove(Ref_22, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_22 = case al_truthy(EvictPeer_22) of
                            true -> maps:remove(Pnid_22, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_22 = case al_truthy(EvictPeer_22) of
                            true -> maps:remove(Pnid_22, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_22, RmonNames1_22, NameRmons1_22, al_at(State, 3)]),
                            Peers1_22,
                            PeerRmons1_22,
                            NodeRmons1_22,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_26] when is_pid(ReplyTo_26) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_26, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-reg', Nm_72, Tp_47] when (is_list(Nm_72) andalso is_pid(Tp_47)) -> reg_loop(
                    MyNid,
                    MyPort,
                    reg_bind_name(Nm_72, Tp_47, MyNid, State),
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                ['peer-unreg', Nm_73, Tp_48] when (is_list(Nm_73) andalso is_pid(Tp_48)) -> reg_loop(
                    MyNid,
                    MyPort,
                    case (al_map_get_or(Names, Nm_73, nil) =:= Tp_48) of
                        true -> reg_unbind_name(Nm_73, State);
                        false -> State
                    end,
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                [down, DeadPid_46, _Reason_46] when is_pid(DeadPid_46) -> Key_38 = local_watch_key(DeadPid_46, MyNid),
                Victims_23 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_38, nil),
                Retired_23 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_38, al_at(State, 3))]),
                Upd_25 = evict_names_loop(Victims_23, Retired_23, Peers),
                reg_loop(MyNid, MyPort, Upd_25, Peers, PeerRmons, NodeRmons, Pending);
                [':down', Ref_23, DeadPid_47, _Reason_47] when (is_number(Ref_23) andalso is_pid(DeadPid_47)) -> RmonNames_23 = al_at(State, 1),
                NameRmons_23 = al_at(State, 2),
                Nm_74 = al_map_get_or(RmonNames_23, Ref_23, ""),
                EvictNm_23 = (maps:is_key(Ref_23, RmonNames_23) andalso
                    (al_map_get_or(NameRmons_23, Nm_74, nil) =:= Ref_23) andalso
                    (al_map_get_or(Names, Nm_74, nil) =:= DeadPid_47)),
                RmonNames1_23 = case al_truthy(EvictNm_23) of
                    true -> maps:remove(Ref_23, RmonNames_23);
                    false -> RmonNames_23
                end,
                Names1_23 = case al_truthy(EvictNm_23) of
                    true -> maps:remove(Nm_74, Names);
                    false -> Names
                end,
                NameRmons1_23 = case al_truthy(EvictNm_23) of
                    true -> maps:remove(Nm_74, NameRmons_23);
                    false -> NameRmons_23
                end,
                Pnid_23 = al_map_get_or(PeerRmons, Ref_23, -1),
                EvictPeer_23 = ((Pnid_23 >= 0) andalso
                    (al_map_get_or(NodeRmons, Pnid_23, nil) =:= Ref_23) andalso
                    (al_map_get_or(Peers, Pnid_23, nil) =:= DeadPid_47)),
                PeerRmons1_23 = case al_truthy(EvictPeer_23) of
                    true -> maps:remove(Ref_23, PeerRmons);
                    false -> PeerRmons
                end,
                Peers1_23 = case al_truthy(EvictPeer_23) of
                    true -> maps:remove(Pnid_23, Peers);
                    false -> Peers
                end,
                NodeRmons1_23 = case al_truthy(EvictPeer_23) of
                    true -> maps:remove(Pnid_23, NodeRmons);
                    false -> NodeRmons
                end,
                reg_loop(
                    MyNid,
                    MyPort,
                    al_vec([Names1_23, RmonNames1_23, NameRmons1_23, al_at(State, 3)]),
                    Peers1_23,
                    PeerRmons1_23,
                    NodeRmons1_23,
                    Pending
                );
                ['cmd-stop', ReplyTo_27] when is_pid(ReplyTo_27) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_27, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end
            end;
        ['cmd-confirm-peer', Waiter_24] = AlVal_25 ->
            case (is_pid(Waiter_24) andalso al_truthy(pid_on_node(Waiter_24, MyNid))) of
                true -> Key_39 = format_sexp(Waiter_24),
            Attempt_15 = al_map_get_or(Pending, Key_39, nil),
            case ((is_tuple(Attempt_15) andalso element(1, Attempt_15) =:= al_vec) andalso
                al_truthy(al_at(Attempt_15, 2))) of
                true ->
                    Pupd_9 = reg_track_peer(al_at(Attempt_15, 0), al_at(Attempt_15, 1), Peers, PeerRmons, NodeRmons),
                    Mupd_9 = reg_merge_alist(al_at(Attempt_15, 3), MyNid, State),
                    reg_loop(
                        MyNid,
                        MyPort,
                        Mupd_9,
                        al_at(Pupd_9, 0),
                        al_at(Pupd_9, 1),
                        al_at(Pupd_9, 2),
                        maps:remove(Key_39, Pending)
                    );
                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end;
                false -> case AlVal_25 of
                ['peer-hello', FromNid_18, FromHost_6, FromPort_6, FromReg_18, FromAlist_18, Waiter_25] = AlVal_26 ->
                    case (al_truthy(wire_id_ok(FromNid_18, 1, 4294967294)) andalso
    (not (FromNid_18 =:= MyNid)) andalso
    is_list(FromHost_6) andalso
    al_truthy(wire_id_ok(FromPort_6, 0, 65535)) andalso
    is_pid(FromReg_18) andalso
    al_truthy(pid_on_node(FromReg_18, FromNid_18)) andalso
    ((is_list(FromAlist_18) andalso FromAlist_18 =/= []) orelse
        (FromAlist_18 =:= nil orelse FromAlist_18 =:= [])) andalso
    is_pid(Waiter_25) andalso
    al_truthy(pid_on_node(Waiter_25, FromNid_18))) of
                        true -> case ((not maps:is_key(FromNid_18, Peers)) andalso (FromPort_6 > 0)) of
                        true -> al_try(fun() -> node_connect(FromNid_18, FromHost_6, FromPort_6) end);
                        false -> nil
                    end,
                    case al_truthy(reg_send(FromReg_18, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_25])) of
                        true ->
                            Pupd_10 = reg_track_peer(FromNid_18, FromReg_18, Peers, PeerRmons, NodeRmons),
                            Mupd_10 = reg_merge_alist(FromAlist_18, MyNid, State),
                            reg_loop(MyNid, MyPort, Mupd_10, al_at(Pupd_10, 0), al_at(Pupd_10, 1), al_at(Pupd_10, 2), Pending);
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_26 of
                        ['peer-hello-ack', FromNid_19, FromReg_19, FromAlist_19, Waiter_26] = AlVal_27 ->
                            case (al_truthy(wire_id_ok(FromNid_19, 1, 4294967294)) andalso
    is_pid(FromReg_19) andalso
    ((is_list(FromAlist_19) andalso FromAlist_19 =/= []) orelse
        (FromAlist_19 =:= nil orelse FromAlist_19 =:= [])) andalso
    is_pid(Waiter_26)) of
                                true -> Key_40 = format_sexp(Waiter_26),
                            Attempt_16 = al_map_get_or(Pending, Key_40, nil),
                            case ((is_tuple(Attempt_16) andalso element(1, Attempt_16) =:= al_vec) andalso
                                (not al_truthy(al_at(Attempt_16, 2))) andalso
                                (FromNid_19 =:= al_at(Attempt_16, 0)) andalso
                                (FromReg_19 =:= al_at(Attempt_16, 1)) andalso
                                al_truthy(reg_send(Waiter_26, ['peer-connected', true]))) of
                                true ->
                                    reg_loop(
                                        MyNid,
                                        MyPort,
                                        State,
                                        Peers,
                                        PeerRmons,
                                        NodeRmons,
                                        al_put(Pending, Key_40, al_vec([FromNid_19, FromReg_19, true, FromAlist_19]))
                                    );
                                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end;
                                false -> case AlVal_27 of
                                ['peer-reg', Nm_75, Tp_49] when (is_list(Nm_75) andalso is_pid(Tp_49)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    reg_bind_name(Nm_75, Tp_49, MyNid, State),
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                ['peer-unreg', Nm_76, Tp_50] when (is_list(Nm_76) andalso is_pid(Tp_50)) -> reg_loop(
                                    MyNid,
                                    MyPort,
                                    case (al_map_get_or(Names, Nm_76, nil) =:= Tp_50) of
                                        true -> reg_unbind_name(Nm_76, State);
                                        false -> State
                                    end,
                                    Peers,
                                    PeerRmons,
                                    NodeRmons,
                                    Pending
                                );
                                [down, DeadPid_48, _Reason_48] when is_pid(DeadPid_48) -> Key_41 = local_watch_key(DeadPid_48, MyNid),
                                Victims_24 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_41, nil),
                                Retired_24 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_41, al_at(State, 3))]),
                                Upd_26 = evict_names_loop(Victims_24, Retired_24, Peers),
                                reg_loop(MyNid, MyPort, Upd_26, Peers, PeerRmons, NodeRmons, Pending);
                                [':down', Ref_24, DeadPid_49, _Reason_49] when (is_number(Ref_24) andalso is_pid(DeadPid_49)) -> RmonNames_24 = al_at(State, 1),
                                NameRmons_24 = al_at(State, 2),
                                Nm_77 = al_map_get_or(RmonNames_24, Ref_24, ""),
                                EvictNm_24 = (maps:is_key(Ref_24, RmonNames_24) andalso
                                    (al_map_get_or(NameRmons_24, Nm_77, nil) =:= Ref_24) andalso
                                    (al_map_get_or(Names, Nm_77, nil) =:= DeadPid_49)),
                                RmonNames1_24 = case al_truthy(EvictNm_24) of
                                    true -> maps:remove(Ref_24, RmonNames_24);
                                    false -> RmonNames_24
                                end,
                                Names1_24 = case al_truthy(EvictNm_24) of
                                    true -> maps:remove(Nm_77, Names);
                                    false -> Names
                                end,
                                NameRmons1_24 = case al_truthy(EvictNm_24) of
                                    true -> maps:remove(Nm_77, NameRmons_24);
                                    false -> NameRmons_24
                                end,
                                Pnid_24 = al_map_get_or(PeerRmons, Ref_24, -1),
                                EvictPeer_24 = ((Pnid_24 >= 0) andalso
                                    (al_map_get_or(NodeRmons, Pnid_24, nil) =:= Ref_24) andalso
                                    (al_map_get_or(Peers, Pnid_24, nil) =:= DeadPid_49)),
                                PeerRmons1_24 = case al_truthy(EvictPeer_24) of
                                    true -> maps:remove(Ref_24, PeerRmons);
                                    false -> PeerRmons
                                end,
                                Peers1_24 = case al_truthy(EvictPeer_24) of
                                    true -> maps:remove(Pnid_24, Peers);
                                    false -> Peers
                                end,
                                NodeRmons1_24 = case al_truthy(EvictPeer_24) of
                                    true -> maps:remove(Pnid_24, NodeRmons);
                                    false -> NodeRmons
                                end,
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_vec([Names1_24, RmonNames1_24, NameRmons1_24, al_at(State, 3)]),
                                    Peers1_24,
                                    PeerRmons1_24,
                                    NodeRmons1_24,
                                    Pending
                                );
                                ['cmd-stop', ReplyTo_28] when is_pid(ReplyTo_28) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_28, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                            end
                            end;
                        ['peer-reg', Nm_78, Tp_51] when (is_list(Nm_78) andalso is_pid(Tp_51)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_78, Tp_51, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_79, Tp_52] when (is_list(Nm_79) andalso is_pid(Tp_52)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_79, nil) =:= Tp_52) of
                                true -> reg_unbind_name(Nm_79, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_50, _Reason_50] when is_pid(DeadPid_50) -> Key_42 = local_watch_key(DeadPid_50, MyNid),
                        Victims_25 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_42, nil),
                        Retired_25 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_42, al_at(State, 3))]),
                        Upd_27 = evict_names_loop(Victims_25, Retired_25, Peers),
                        reg_loop(MyNid, MyPort, Upd_27, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_25, DeadPid_51, _Reason_51] when (is_number(Ref_25) andalso is_pid(DeadPid_51)) -> RmonNames_25 = al_at(State, 1),
                        NameRmons_25 = al_at(State, 2),
                        Nm_80 = al_map_get_or(RmonNames_25, Ref_25, ""),
                        EvictNm_25 = (maps:is_key(Ref_25, RmonNames_25) andalso
                            (al_map_get_or(NameRmons_25, Nm_80, nil) =:= Ref_25) andalso
                            (al_map_get_or(Names, Nm_80, nil) =:= DeadPid_51)),
                        RmonNames1_25 = case al_truthy(EvictNm_25) of
                            true -> maps:remove(Ref_25, RmonNames_25);
                            false -> RmonNames_25
                        end,
                        Names1_25 = case al_truthy(EvictNm_25) of
                            true -> maps:remove(Nm_80, Names);
                            false -> Names
                        end,
                        NameRmons1_25 = case al_truthy(EvictNm_25) of
                            true -> maps:remove(Nm_80, NameRmons_25);
                            false -> NameRmons_25
                        end,
                        Pnid_25 = al_map_get_or(PeerRmons, Ref_25, -1),
                        EvictPeer_25 = ((Pnid_25 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_25, nil) =:= Ref_25) andalso
                            (al_map_get_or(Peers, Pnid_25, nil) =:= DeadPid_51)),
                        PeerRmons1_25 = case al_truthy(EvictPeer_25) of
                            true -> maps:remove(Ref_25, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_25 = case al_truthy(EvictPeer_25) of
                            true -> maps:remove(Pnid_25, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_25 = case al_truthy(EvictPeer_25) of
                            true -> maps:remove(Pnid_25, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_25, RmonNames1_25, NameRmons1_25, al_at(State, 3)]),
                            Peers1_25,
                            PeerRmons1_25,
                            NodeRmons1_25,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_29] when is_pid(ReplyTo_29) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_29, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-hello-ack', FromNid_20, FromReg_20, FromAlist_20, Waiter_27] = AlVal_28 ->
                    case (al_truthy(wire_id_ok(FromNid_20, 1, 4294967294)) andalso
    is_pid(FromReg_20) andalso
    ((is_list(FromAlist_20) andalso FromAlist_20 =/= []) orelse
        (FromAlist_20 =:= nil orelse FromAlist_20 =:= [])) andalso
    is_pid(Waiter_27)) of
                        true -> Key_43 = format_sexp(Waiter_27),
                    Attempt_17 = al_map_get_or(Pending, Key_43, nil),
                    case ((is_tuple(Attempt_17) andalso element(1, Attempt_17) =:= al_vec) andalso
                        (not al_truthy(al_at(Attempt_17, 2))) andalso
                        (FromNid_20 =:= al_at(Attempt_17, 0)) andalso
                        (FromReg_20 =:= al_at(Attempt_17, 1)) andalso
                        al_truthy(reg_send(Waiter_27, ['peer-connected', true]))) of
                        true ->
                            reg_loop(
                                MyNid,
                                MyPort,
                                State,
                                Peers,
                                PeerRmons,
                                NodeRmons,
                                al_put(Pending, Key_43, al_vec([FromNid_20, FromReg_20, true, FromAlist_20]))
                            );
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_28 of
                        ['peer-reg', Nm_81, Tp_53] when (is_list(Nm_81) andalso is_pid(Tp_53)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_81, Tp_53, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_82, Tp_54] when (is_list(Nm_82) andalso is_pid(Tp_54)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_82, nil) =:= Tp_54) of
                                true -> reg_unbind_name(Nm_82, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_52, _Reason_52] when is_pid(DeadPid_52) -> Key_44 = local_watch_key(DeadPid_52, MyNid),
                        Victims_26 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_44, nil),
                        Retired_26 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_44, al_at(State, 3))]),
                        Upd_28 = evict_names_loop(Victims_26, Retired_26, Peers),
                        reg_loop(MyNid, MyPort, Upd_28, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_26, DeadPid_53, _Reason_53] when (is_number(Ref_26) andalso is_pid(DeadPid_53)) -> RmonNames_26 = al_at(State, 1),
                        NameRmons_26 = al_at(State, 2),
                        Nm_83 = al_map_get_or(RmonNames_26, Ref_26, ""),
                        EvictNm_26 = (maps:is_key(Ref_26, RmonNames_26) andalso
                            (al_map_get_or(NameRmons_26, Nm_83, nil) =:= Ref_26) andalso
                            (al_map_get_or(Names, Nm_83, nil) =:= DeadPid_53)),
                        RmonNames1_26 = case al_truthy(EvictNm_26) of
                            true -> maps:remove(Ref_26, RmonNames_26);
                            false -> RmonNames_26
                        end,
                        Names1_26 = case al_truthy(EvictNm_26) of
                            true -> maps:remove(Nm_83, Names);
                            false -> Names
                        end,
                        NameRmons1_26 = case al_truthy(EvictNm_26) of
                            true -> maps:remove(Nm_83, NameRmons_26);
                            false -> NameRmons_26
                        end,
                        Pnid_26 = al_map_get_or(PeerRmons, Ref_26, -1),
                        EvictPeer_26 = ((Pnid_26 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_26, nil) =:= Ref_26) andalso
                            (al_map_get_or(Peers, Pnid_26, nil) =:= DeadPid_53)),
                        PeerRmons1_26 = case al_truthy(EvictPeer_26) of
                            true -> maps:remove(Ref_26, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_26 = case al_truthy(EvictPeer_26) of
                            true -> maps:remove(Pnid_26, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_26 = case al_truthy(EvictPeer_26) of
                            true -> maps:remove(Pnid_26, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_26, RmonNames1_26, NameRmons1_26, al_at(State, 3)]),
                            Peers1_26,
                            PeerRmons1_26,
                            NodeRmons1_26,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_30] when is_pid(ReplyTo_30) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_30, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-reg', Nm_84, Tp_55] when (is_list(Nm_84) andalso is_pid(Tp_55)) -> reg_loop(
                    MyNid,
                    MyPort,
                    reg_bind_name(Nm_84, Tp_55, MyNid, State),
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                ['peer-unreg', Nm_85, Tp_56] when (is_list(Nm_85) andalso is_pid(Tp_56)) -> reg_loop(
                    MyNid,
                    MyPort,
                    case (al_map_get_or(Names, Nm_85, nil) =:= Tp_56) of
                        true -> reg_unbind_name(Nm_85, State);
                        false -> State
                    end,
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                [down, DeadPid_54, _Reason_54] when is_pid(DeadPid_54) -> Key_45 = local_watch_key(DeadPid_54, MyNid),
                Victims_27 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_45, nil),
                Retired_27 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_45, al_at(State, 3))]),
                Upd_29 = evict_names_loop(Victims_27, Retired_27, Peers),
                reg_loop(MyNid, MyPort, Upd_29, Peers, PeerRmons, NodeRmons, Pending);
                [':down', Ref_27, DeadPid_55, _Reason_55] when (is_number(Ref_27) andalso is_pid(DeadPid_55)) -> RmonNames_27 = al_at(State, 1),
                NameRmons_27 = al_at(State, 2),
                Nm_86 = al_map_get_or(RmonNames_27, Ref_27, ""),
                EvictNm_27 = (maps:is_key(Ref_27, RmonNames_27) andalso
                    (al_map_get_or(NameRmons_27, Nm_86, nil) =:= Ref_27) andalso
                    (al_map_get_or(Names, Nm_86, nil) =:= DeadPid_55)),
                RmonNames1_27 = case al_truthy(EvictNm_27) of
                    true -> maps:remove(Ref_27, RmonNames_27);
                    false -> RmonNames_27
                end,
                Names1_27 = case al_truthy(EvictNm_27) of
                    true -> maps:remove(Nm_86, Names);
                    false -> Names
                end,
                NameRmons1_27 = case al_truthy(EvictNm_27) of
                    true -> maps:remove(Nm_86, NameRmons_27);
                    false -> NameRmons_27
                end,
                Pnid_27 = al_map_get_or(PeerRmons, Ref_27, -1),
                EvictPeer_27 = ((Pnid_27 >= 0) andalso
                    (al_map_get_or(NodeRmons, Pnid_27, nil) =:= Ref_27) andalso
                    (al_map_get_or(Peers, Pnid_27, nil) =:= DeadPid_55)),
                PeerRmons1_27 = case al_truthy(EvictPeer_27) of
                    true -> maps:remove(Ref_27, PeerRmons);
                    false -> PeerRmons
                end,
                Peers1_27 = case al_truthy(EvictPeer_27) of
                    true -> maps:remove(Pnid_27, Peers);
                    false -> Peers
                end,
                NodeRmons1_27 = case al_truthy(EvictPeer_27) of
                    true -> maps:remove(Pnid_27, NodeRmons);
                    false -> NodeRmons
                end,
                reg_loop(
                    MyNid,
                    MyPort,
                    al_vec([Names1_27, RmonNames1_27, NameRmons1_27, al_at(State, 3)]),
                    Peers1_27,
                    PeerRmons1_27,
                    NodeRmons1_27,
                    Pending
                );
                ['cmd-stop', ReplyTo_31] when is_pid(ReplyTo_31) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_31, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end
            end;
        ['peer-hello', FromNid_21, FromHost_7, FromPort_7, FromReg_21, FromAlist_21, Waiter_28] = AlVal_29 ->
            case (al_truthy(wire_id_ok(FromNid_21, 1, 4294967294)) andalso
    (not (FromNid_21 =:= MyNid)) andalso
    is_list(FromHost_7) andalso
    al_truthy(wire_id_ok(FromPort_7, 0, 65535)) andalso
    is_pid(FromReg_21) andalso
    al_truthy(pid_on_node(FromReg_21, FromNid_21)) andalso
    ((is_list(FromAlist_21) andalso FromAlist_21 =/= []) orelse
        (FromAlist_21 =:= nil orelse FromAlist_21 =:= [])) andalso
    is_pid(Waiter_28) andalso
    al_truthy(pid_on_node(Waiter_28, FromNid_21))) of
                true -> case ((not maps:is_key(FromNid_21, Peers)) andalso (FromPort_7 > 0)) of
                true -> al_try(fun() -> node_connect(FromNid_21, FromHost_7, FromPort_7) end);
                false -> nil
            end,
            case al_truthy(reg_send(FromReg_21, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_28])) of
                true ->
                    Pupd_11 = reg_track_peer(FromNid_21, FromReg_21, Peers, PeerRmons, NodeRmons),
                    Mupd_11 = reg_merge_alist(FromAlist_21, MyNid, State),
                    reg_loop(MyNid, MyPort, Mupd_11, al_at(Pupd_11, 0), al_at(Pupd_11, 1), al_at(Pupd_11, 2), Pending);
                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end;
                false -> case AlVal_29 of
                ['peer-hello-ack', FromNid_22, FromReg_22, FromAlist_22, Waiter_29] = AlVal_30 ->
                    case (al_truthy(wire_id_ok(FromNid_22, 1, 4294967294)) andalso
    is_pid(FromReg_22) andalso
    ((is_list(FromAlist_22) andalso FromAlist_22 =/= []) orelse
        (FromAlist_22 =:= nil orelse FromAlist_22 =:= [])) andalso
    is_pid(Waiter_29)) of
                        true -> Key_46 = format_sexp(Waiter_29),
                    Attempt_18 = al_map_get_or(Pending, Key_46, nil),
                    case ((is_tuple(Attempt_18) andalso element(1, Attempt_18) =:= al_vec) andalso
                        (not al_truthy(al_at(Attempt_18, 2))) andalso
                        (FromNid_22 =:= al_at(Attempt_18, 0)) andalso
                        (FromReg_22 =:= al_at(Attempt_18, 1)) andalso
                        al_truthy(reg_send(Waiter_29, ['peer-connected', true]))) of
                        true ->
                            reg_loop(
                                MyNid,
                                MyPort,
                                State,
                                Peers,
                                PeerRmons,
                                NodeRmons,
                                al_put(Pending, Key_46, al_vec([FromNid_22, FromReg_22, true, FromAlist_22]))
                            );
                        false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end;
                        false -> case AlVal_30 of
                        ['peer-reg', Nm_87, Tp_57] when (is_list(Nm_87) andalso is_pid(Tp_57)) -> reg_loop(
                            MyNid,
                            MyPort,
                            reg_bind_name(Nm_87, Tp_57, MyNid, State),
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        ['peer-unreg', Nm_88, Tp_58] when (is_list(Nm_88) andalso is_pid(Tp_58)) -> reg_loop(
                            MyNid,
                            MyPort,
                            case (al_map_get_or(Names, Nm_88, nil) =:= Tp_58) of
                                true -> reg_unbind_name(Nm_88, State);
                                false -> State
                            end,
                            Peers,
                            PeerRmons,
                            NodeRmons,
                            Pending
                        );
                        [down, DeadPid_56, _Reason_56] when is_pid(DeadPid_56) -> Key_47 = local_watch_key(DeadPid_56, MyNid),
                        Victims_28 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_47, nil),
                        Retired_28 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_47, al_at(State, 3))]),
                        Upd_30 = evict_names_loop(Victims_28, Retired_28, Peers),
                        reg_loop(MyNid, MyPort, Upd_30, Peers, PeerRmons, NodeRmons, Pending);
                        [':down', Ref_28, DeadPid_57, _Reason_57] when (is_number(Ref_28) andalso is_pid(DeadPid_57)) -> RmonNames_28 = al_at(State, 1),
                        NameRmons_28 = al_at(State, 2),
                        Nm_89 = al_map_get_or(RmonNames_28, Ref_28, ""),
                        EvictNm_28 = (maps:is_key(Ref_28, RmonNames_28) andalso
                            (al_map_get_or(NameRmons_28, Nm_89, nil) =:= Ref_28) andalso
                            (al_map_get_or(Names, Nm_89, nil) =:= DeadPid_57)),
                        RmonNames1_28 = case al_truthy(EvictNm_28) of
                            true -> maps:remove(Ref_28, RmonNames_28);
                            false -> RmonNames_28
                        end,
                        Names1_28 = case al_truthy(EvictNm_28) of
                            true -> maps:remove(Nm_89, Names);
                            false -> Names
                        end,
                        NameRmons1_28 = case al_truthy(EvictNm_28) of
                            true -> maps:remove(Nm_89, NameRmons_28);
                            false -> NameRmons_28
                        end,
                        Pnid_28 = al_map_get_or(PeerRmons, Ref_28, -1),
                        EvictPeer_28 = ((Pnid_28 >= 0) andalso
                            (al_map_get_or(NodeRmons, Pnid_28, nil) =:= Ref_28) andalso
                            (al_map_get_or(Peers, Pnid_28, nil) =:= DeadPid_57)),
                        PeerRmons1_28 = case al_truthy(EvictPeer_28) of
                            true -> maps:remove(Ref_28, PeerRmons);
                            false -> PeerRmons
                        end,
                        Peers1_28 = case al_truthy(EvictPeer_28) of
                            true -> maps:remove(Pnid_28, Peers);
                            false -> Peers
                        end,
                        NodeRmons1_28 = case al_truthy(EvictPeer_28) of
                            true -> maps:remove(Pnid_28, NodeRmons);
                            false -> NodeRmons
                        end,
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_vec([Names1_28, RmonNames1_28, NameRmons1_28, al_at(State, 3)]),
                            Peers1_28,
                            PeerRmons1_28,
                            NodeRmons1_28,
                            Pending
                        );
                        ['cmd-stop', ReplyTo_32] when is_pid(ReplyTo_32) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_32, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
                    end
                    end;
                ['peer-reg', Nm_90, Tp_59] when (is_list(Nm_90) andalso is_pid(Tp_59)) -> reg_loop(
                    MyNid,
                    MyPort,
                    reg_bind_name(Nm_90, Tp_59, MyNid, State),
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                ['peer-unreg', Nm_91, Tp_60] when (is_list(Nm_91) andalso is_pid(Tp_60)) -> reg_loop(
                    MyNid,
                    MyPort,
                    case (al_map_get_or(Names, Nm_91, nil) =:= Tp_60) of
                        true -> reg_unbind_name(Nm_91, State);
                        false -> State
                    end,
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                [down, DeadPid_58, _Reason_58] when is_pid(DeadPid_58) -> Key_48 = local_watch_key(DeadPid_58, MyNid),
                Victims_29 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_48, nil),
                Retired_29 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_48, al_at(State, 3))]),
                Upd_31 = evict_names_loop(Victims_29, Retired_29, Peers),
                reg_loop(MyNid, MyPort, Upd_31, Peers, PeerRmons, NodeRmons, Pending);
                [':down', Ref_29, DeadPid_59, _Reason_59] when (is_number(Ref_29) andalso is_pid(DeadPid_59)) -> RmonNames_29 = al_at(State, 1),
                NameRmons_29 = al_at(State, 2),
                Nm_92 = al_map_get_or(RmonNames_29, Ref_29, ""),
                EvictNm_29 = (maps:is_key(Ref_29, RmonNames_29) andalso
                    (al_map_get_or(NameRmons_29, Nm_92, nil) =:= Ref_29) andalso
                    (al_map_get_or(Names, Nm_92, nil) =:= DeadPid_59)),
                RmonNames1_29 = case al_truthy(EvictNm_29) of
                    true -> maps:remove(Ref_29, RmonNames_29);
                    false -> RmonNames_29
                end,
                Names1_29 = case al_truthy(EvictNm_29) of
                    true -> maps:remove(Nm_92, Names);
                    false -> Names
                end,
                NameRmons1_29 = case al_truthy(EvictNm_29) of
                    true -> maps:remove(Nm_92, NameRmons_29);
                    false -> NameRmons_29
                end,
                Pnid_29 = al_map_get_or(PeerRmons, Ref_29, -1),
                EvictPeer_29 = ((Pnid_29 >= 0) andalso
                    (al_map_get_or(NodeRmons, Pnid_29, nil) =:= Ref_29) andalso
                    (al_map_get_or(Peers, Pnid_29, nil) =:= DeadPid_59)),
                PeerRmons1_29 = case al_truthy(EvictPeer_29) of
                    true -> maps:remove(Ref_29, PeerRmons);
                    false -> PeerRmons
                end,
                Peers1_29 = case al_truthy(EvictPeer_29) of
                    true -> maps:remove(Pnid_29, Peers);
                    false -> Peers
                end,
                NodeRmons1_29 = case al_truthy(EvictPeer_29) of
                    true -> maps:remove(Pnid_29, NodeRmons);
                    false -> NodeRmons
                end,
                reg_loop(
                    MyNid,
                    MyPort,
                    al_vec([Names1_29, RmonNames1_29, NameRmons1_29, al_at(State, 3)]),
                    Peers1_29,
                    PeerRmons1_29,
                    NodeRmons1_29,
                    Pending
                );
                ['cmd-stop', ReplyTo_33] when is_pid(ReplyTo_33) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_33, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end
            end;
        ['peer-hello-ack', FromNid_23, FromReg_23, FromAlist_23, Waiter_30] = AlVal_31 ->
            case (al_truthy(wire_id_ok(FromNid_23, 1, 4294967294)) andalso
    is_pid(FromReg_23) andalso
    ((is_list(FromAlist_23) andalso FromAlist_23 =/= []) orelse
        (FromAlist_23 =:= nil orelse FromAlist_23 =:= [])) andalso
    is_pid(Waiter_30)) of
                true -> Key_49 = format_sexp(Waiter_30),
            Attempt_19 = al_map_get_or(Pending, Key_49, nil),
            case ((is_tuple(Attempt_19) andalso element(1, Attempt_19) =:= al_vec) andalso
                (not al_truthy(al_at(Attempt_19, 2))) andalso
                (FromNid_23 =:= al_at(Attempt_19, 0)) andalso
                (FromReg_23 =:= al_at(Attempt_19, 1)) andalso
                al_truthy(reg_send(Waiter_30, ['peer-connected', true]))) of
                true ->
                    reg_loop(
                        MyNid,
                        MyPort,
                        State,
                        Peers,
                        PeerRmons,
                        NodeRmons,
                        al_put(Pending, Key_49, al_vec([FromNid_23, FromReg_23, true, FromAlist_23]))
                    );
                false -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end;
                false -> case AlVal_31 of
                ['peer-reg', Nm_93, Tp_61] when (is_list(Nm_93) andalso is_pid(Tp_61)) -> reg_loop(
                    MyNid,
                    MyPort,
                    reg_bind_name(Nm_93, Tp_61, MyNid, State),
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                ['peer-unreg', Nm_94, Tp_62] when (is_list(Nm_94) andalso is_pid(Tp_62)) -> reg_loop(
                    MyNid,
                    MyPort,
                    case (al_map_get_or(Names, Nm_94, nil) =:= Tp_62) of
                        true -> reg_unbind_name(Nm_94, State);
                        false -> State
                    end,
                    Peers,
                    PeerRmons,
                    NodeRmons,
                    Pending
                );
                [down, DeadPid_60, _Reason_60] when is_pid(DeadPid_60) -> Key_50 = local_watch_key(DeadPid_60, MyNid),
                Victims_30 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_50, nil),
                Retired_30 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_50, al_at(State, 3))]),
                Upd_32 = evict_names_loop(Victims_30, Retired_30, Peers),
                reg_loop(MyNid, MyPort, Upd_32, Peers, PeerRmons, NodeRmons, Pending);
                [':down', Ref_30, DeadPid_61, _Reason_61] when (is_number(Ref_30) andalso is_pid(DeadPid_61)) -> RmonNames_30 = al_at(State, 1),
                NameRmons_30 = al_at(State, 2),
                Nm_95 = al_map_get_or(RmonNames_30, Ref_30, ""),
                EvictNm_30 = (maps:is_key(Ref_30, RmonNames_30) andalso
                    (al_map_get_or(NameRmons_30, Nm_95, nil) =:= Ref_30) andalso
                    (al_map_get_or(Names, Nm_95, nil) =:= DeadPid_61)),
                RmonNames1_30 = case al_truthy(EvictNm_30) of
                    true -> maps:remove(Ref_30, RmonNames_30);
                    false -> RmonNames_30
                end,
                Names1_30 = case al_truthy(EvictNm_30) of
                    true -> maps:remove(Nm_95, Names);
                    false -> Names
                end,
                NameRmons1_30 = case al_truthy(EvictNm_30) of
                    true -> maps:remove(Nm_95, NameRmons_30);
                    false -> NameRmons_30
                end,
                Pnid_30 = al_map_get_or(PeerRmons, Ref_30, -1),
                EvictPeer_30 = ((Pnid_30 >= 0) andalso
                    (al_map_get_or(NodeRmons, Pnid_30, nil) =:= Ref_30) andalso
                    (al_map_get_or(Peers, Pnid_30, nil) =:= DeadPid_61)),
                PeerRmons1_30 = case al_truthy(EvictPeer_30) of
                    true -> maps:remove(Ref_30, PeerRmons);
                    false -> PeerRmons
                end,
                Peers1_30 = case al_truthy(EvictPeer_30) of
                    true -> maps:remove(Pnid_30, Peers);
                    false -> Peers
                end,
                NodeRmons1_30 = case al_truthy(EvictPeer_30) of
                    true -> maps:remove(Pnid_30, NodeRmons);
                    false -> NodeRmons
                end,
                reg_loop(
                    MyNid,
                    MyPort,
                    al_vec([Names1_30, RmonNames1_30, NameRmons1_30, al_at(State, 3)]),
                    Peers1_30,
                    PeerRmons1_30,
                    NodeRmons1_30,
                    Pending
                );
                ['cmd-stop', ReplyTo_34] when is_pid(ReplyTo_34) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_34, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
            end
            end;
        ['peer-reg', Nm_96, Tp_63] when (is_list(Nm_96) andalso is_pid(Tp_63)) -> reg_loop(
            MyNid,
            MyPort,
            reg_bind_name(Nm_96, Tp_63, MyNid, State),
            Peers,
            PeerRmons,
            NodeRmons,
            Pending
        );
        ['peer-unreg', Nm_97, Tp_64] when (is_list(Nm_97) andalso is_pid(Tp_64)) -> reg_loop(
            MyNid,
            MyPort,
            case (al_map_get_or(Names, Nm_97, nil) =:= Tp_64) of
                true -> reg_unbind_name(Nm_97, State);
                false -> State
            end,
            Peers,
            PeerRmons,
            NodeRmons,
            Pending
        );
        [down, DeadPid_62, _Reason_62] when is_pid(DeadPid_62) -> Key_51 = local_watch_key(DeadPid_62, MyNid),
        Victims_31 = find_names_for_pid(maps:keys(Names), Names, MyNid, Key_51, nil),
        Retired_31 = al_vec([Names, al_at(State, 1), al_at(State, 2), maps:remove(Key_51, al_at(State, 3))]),
        Upd_33 = evict_names_loop(Victims_31, Retired_31, Peers),
        reg_loop(MyNid, MyPort, Upd_33, Peers, PeerRmons, NodeRmons, Pending);
        [':down', Ref_31, DeadPid_63, _Reason_63] when (is_number(Ref_31) andalso is_pid(DeadPid_63)) -> RmonNames_31 = al_at(State, 1),
        NameRmons_31 = al_at(State, 2),
        Nm_98 = al_map_get_or(RmonNames_31, Ref_31, ""),
        EvictNm_31 = (maps:is_key(Ref_31, RmonNames_31) andalso
            (al_map_get_or(NameRmons_31, Nm_98, nil) =:= Ref_31) andalso
            (al_map_get_or(Names, Nm_98, nil) =:= DeadPid_63)),
        RmonNames1_31 = case al_truthy(EvictNm_31) of
            true -> maps:remove(Ref_31, RmonNames_31);
            false -> RmonNames_31
        end,
        Names1_31 = case al_truthy(EvictNm_31) of
            true -> maps:remove(Nm_98, Names);
            false -> Names
        end,
        NameRmons1_31 = case al_truthy(EvictNm_31) of
            true -> maps:remove(Nm_98, NameRmons_31);
            false -> NameRmons_31
        end,
        Pnid_31 = al_map_get_or(PeerRmons, Ref_31, -1),
        EvictPeer_31 = ((Pnid_31 >= 0) andalso
            (al_map_get_or(NodeRmons, Pnid_31, nil) =:= Ref_31) andalso
            (al_map_get_or(Peers, Pnid_31, nil) =:= DeadPid_63)),
        PeerRmons1_31 = case al_truthy(EvictPeer_31) of
            true -> maps:remove(Ref_31, PeerRmons);
            false -> PeerRmons
        end,
        Peers1_31 = case al_truthy(EvictPeer_31) of
            true -> maps:remove(Pnid_31, Peers);
            false -> Peers
        end,
        NodeRmons1_31 = case al_truthy(EvictPeer_31) of
            true -> maps:remove(Pnid_31, NodeRmons);
            false -> NodeRmons
        end,
        reg_loop(
            MyNid,
            MyPort,
            al_vec([Names1_31, RmonNames1_31, NameRmons1_31, al_at(State, 3)]),
            Peers1_31,
            PeerRmons1_31,
            NodeRmons1_31,
            Pending
        );
        ['cmd-stop', ReplyTo_35] when is_pid(ReplyTo_35) -> demonitor_str_refs(maps:keys(al_at(State, 2)), al_at(State, 2)),
        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
        reg_send(ReplyTo_35, [stopped, true]),
        stopped;
        _ -> reg_loop(MyNid, MyPort, State, Peers, PeerRmons, NodeRmons, Pending)
    end.

%% Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
% !caps: (!net !actors !try !dyn)
% -spec cluster_start(integer(), integer()) -> clusternode().
cluster_start(NodeId, Port) ->
    node_listen(NodeId, Port),
    Names = #{},
    RmonNames = #{},
    NameRmons = #{},
    LocalWatchers = #{},
    Parent = self(),
    Rpid = spawn(fun() -> al_apply(fun() -> (Parent ! ['reg-ready', self()]),
    reg_loop(NodeId, Port, al_vec([Names, RmonNames, NameRmons, LocalWatchers]), #{}, #{}, #{}, #{}) end, nil) end),
    receive
        ['reg-ready', P] -> make_clusternode(NodeId, Port, P)
    after 5000 ->
        error("cluster-start: registry startup timeout")
    end.

%% Return the registry coordinator actor pid of a running ClusterNode.
% -spec cluster_reg_pid(clusternode()) -> registrypid().
cluster_reg_pid(Cluster) ->
    clusternode_reg_pid(Cluster).

%% A private wire waiter bounds ACK delivery and isolates responses from later attempts.
% local
% !caps: (!actors !dyn)
% -spec await_peer(pid()) -> boolean().
await_peer(Caller) ->
    Ok = receive
        ['peer-connected', Success] -> (not (Success =:= nil orelse Success =:= []))
    after 5000 ->
        nil
    end,
    send_wire(Caller, ['connect-result', self(), Ok]).

%% Connect a remote registry, publishing it only after its matching handshake ack.
% !caps: (!net !actors !dyn)
% -spec cluster_connect(clusternode(), integer(), string(), integer(), registrypid()) -> boolean().
cluster_connect(Cluster, PeerNodeId, Host, PeerPort, PeerRegPid) ->
    Reg = clusternode_reg_pid(Cluster),
    case ((PeerNodeId < 1) orelse
        (PeerNodeId > 4294967294) orelse
        (PeerNodeId =:= clusternode_node_id(Cluster)) orelse
        (PeerRegPid =:= Reg) orelse
        (not al_truthy(pid_on_node(PeerRegPid, PeerNodeId)))) of
        true -> nil;
        false ->
            _Dial = node_connect(PeerNodeId, Host, PeerPort),
            Caller = self(),
            Waiter = spawn(fun() -> al_apply(fun() -> await_peer(Caller) end, nil) end),
            _Request = send_wire(Reg, ['cmd-add-peer', Waiter, PeerNodeId, Host, PeerRegPid]),
            Ok = receive
                ['connect-result', Attempt, Success] when (Attempt =:= Waiter) -> (not (Success =:= nil orelse Success =:= []))
            after 6000 ->
                nil
            end,
            send_wire(
                Reg,
                [
                    case al_truthy(Ok) of
                        true -> 'cmd-confirm-peer';
                        false -> 'cmd-cancel-peer'
                    end,
                    Waiter
                ]
            ),
            Ok
    end.

%% Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
% !caps: (!actors !dyn)
% -spec cluster_register(clusternode(), string(), pid()) -> boolean().
cluster_register(Cluster, Name, TargetPid) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-register', self(), Name, TargetPid]),
    receive
        ['reg-ok', Nm, Ok] when (Nm =:= Name) -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Look up the live pid (local or remote) registered under name across the cluster, or return nil.
% !caps: (!actors !dyn)
% -spec cluster_whereis(clusternode(), string()) -> pid() | nil.
cluster_whereis(Cluster, Name) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-whereis', self(), Name]),
    receive
        ['whereis-reply', Nm, Res] when (Nm =:= Name) -> case is_pid(Res) of
            true -> Res;
            false -> nil
        end
    after 5000 ->
        nil
    end.

%% Remove name from the cluster registry and propagate unregistration to connected peers.
% !caps: (!actors !dyn)
% -spec cluster_unregister(clusternode(), string()) -> boolean().
cluster_unregister(Cluster, Name) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-unregister', self(), Name]),
    receive
        ['unreg-ok', Nm, Ok] when (Nm =:= Name) -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Return the list of currently connected live cluster node IDs (including this node).
% !caps: (!actors !dyn)
% -spec cluster_nodes(clusternode()) -> list(integer()).
cluster_nodes(Cluster) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-nodes', self()]),
    receive
        ['nodes-reply', Ns] -> Ns
    after 5000 ->
        [clusternode_node_id(Cluster)]
    end.

%% Cleanly stop the local cluster registry actor and cancel its active remote monitors.
% !caps: (!actors !dyn)
% -spec cluster_stop(clusternode()) -> boolean().
cluster_stop(Cluster) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-stop', self()]),
    receive
        [stopped, Ok] -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Reverse the low four bytes for big-endian frame lengths using one word read or write.
% local
% -spec tls_swap_u32(integer()) -> integer().
tls_swap_u32(N) ->
    (al_wrap(((N band 255) bsl 24)) bor (al_wrap(((N band 65280) bsl 8)) bor (((N bsr 8) band 65280) bor (N bsr 24)))).

%% Share one monotonic budget across the header and all payload fragments.
% local
% !caps: !io
% -spec tls_frame_deadline(integer()) -> integer().
tls_frame_deadline(TimeoutMs) ->
    case (TimeoutMs =< 0) of
        true -> TimeoutMs;
        false ->
            al_wrap((sys_time_ns() + al_wrap((case (TimeoutMs > 86400000) of
    true -> 86400000;
    false -> TimeoutMs
end * 1000000))))
    end.

%% Round positive remaining time up for TLS reads, preserving poll and unlimited modes.
% local
% !caps: !io
% -spec tls_frame_ms_left(integer()) -> integer().
tls_frame_ms_left(Deadline) ->
    case (Deadline =< 0) of
        true -> Deadline;
        false ->
            Left = al_wrap((Deadline - sys_time_ns())),
            case (Left =< 0) of
                true -> 0;
                false -> al_wrap((al_wrap(al_div(al_wrap((Left - 1)), 1000000)) + 1))
            end
    end.

%% Read one application record without restarting the frame's timeout budget.
% local
% !caps: !io
% -spec tls_read_before(acr_tls:tlsconnection(), integer()) -> a__p().
tls_read_before(Conn, Deadline) ->
    Result_1 = begin
        Ms = tls_frame_ms_left(Deadline),
        case ((Deadline > 0) andalso (Ms =:= 0)) of
            true -> nil;
            false -> acr_tls:acr_tls_read(Conn, Ms)
        end
    end,
    al_assert(al_truthy(pair('tls/tlsconnection', r)), "ensures"),
    Result_1.

%% Keep the last decrypted record only if it contains unread bytes.
% local
% -spec tls_cursor(string(), integer(), integer()) -> tlscursor().
tls_cursor(Buf, Off, N) ->
    case (Off =:= N) of
        true -> ["" | 0];
        false -> al_cons(Buf, Off)
    end.

%% Gather decrypted records in reverse order, then join once. Bound consecutive empty records,
%% which do not advance the frame.
% local
% !caps: !io
% -spec tls_read_chunks(acr_tls:tlsconnection(), integer(), integer(), list(string()), integer()) -> tlsreadchunk() | nil.
tls_read_chunks(Conn, Want, Deadline, Parts, EmptyLeft) ->
    Rd = tls_read_before(Conn, Deadline),
    case (Rd =:= nil orelse Rd =:= []) of
        true -> nil;
        false -> case (al_cdr(Rd) =:= eof) of
            true -> nil;
            false -> Chunk = al_cdr(Rd),
            N = al_len(Chunk),
            Next = al_car(Rd),
            case (N =:= 0) of
                true -> case (EmptyLeft =:= 0) of
                    true -> nil;
                    false -> tls_read_chunks(Next, Want, Deadline, Parts, al_wrap((EmptyLeft - 1)))
                end;
                false -> case (N < Want) of
                    true -> tls_read_chunks(Next, al_wrap((Want - N)), Deadline, al_cons(Chunk, Parts), 16);
                    false -> Piece = case (Want =:= N) of
                        true -> Chunk;
                        false -> al_sub(Chunk, 0, Want)
                    end,
                    Payload = case (Parts =:= nil orelse Parts =:= []) of
                        true -> Piece;
                        false -> bytes_concat(lists:reverse(al_cons(Piece, Parts)))
                    end,
                    [Next | al_cons(Payload, tls_cursor(Chunk, Want, N))]
                end
            end
        end
    end.

%% Validate the decoded length before accumulating any payload. Consume buffered data in place.
% local
% !caps: !io
% -spec tls_frame_payload(acr_tls:tlsconnection(), integer(), integer(), string(), integer()) -> tlsreadchunk() | nil.
tls_frame_payload(Conn, Deadline, Want, Buf, Off) ->
    N = al_len(Buf),
    End = al_wrap((Off + Want)),
    case (Want > 4194304) of
        true -> nil;
        false -> case (End =< N) of
            true -> [Conn | al_cons(case (Want =:= 0) of
    true -> "";
    false -> al_sub(Buf, Off, End)
end, tls_cursor(Buf, End, N))];
            false -> tls_read_chunks(
                Conn,
                al_wrap((End - N)),
                Deadline,
                case (Off =:= N) of
                    true -> nil;
                    false -> [al_sub(Buf, Off, N)]
                end,
                16
            )
        end
    end.

%% Read the length at the cursor, assembling a separate header only if split across records.
% local
% !caps: !io
% -spec tls_frame_in_buffer(acr_tls:tlsconnection(), integer(), string(), integer(), integer()) -> tlsreadchunk() | nil.
tls_frame_in_buffer(Conn, Deadline, Buf, Off, EmptyLeft) ->
    N = al_len(Buf),
    Have = al_wrap((N - Off)),
    case (Have >= 4) of
        true -> tls_frame_payload(Conn, Deadline, tls_swap_u32(bytes_u32_at(Buf, Off)), Buf, al_wrap((Off + 4)));
        false -> case (Have > 0) of
            true -> Header = tls_read_chunks(Conn, al_wrap((4 - Have)), Deadline, [al_sub(Buf, Off, N)], 16),
            case (Header =:= nil orelse Header =:= []) of
                true -> nil;
                false ->
                    Data = al_cdr(Header),
                    Cursor = al_cdr(Data),
                    tls_frame_payload(
                        al_car(Header),
                        Deadline,
                        tls_swap_u32(bytes_u32_at(al_car(Data), 0)),
                        al_car(Cursor),
                        al_cdr(Cursor)
                    )
            end;
            false -> case (EmptyLeft =:= 0) of
                true -> nil;
                false -> Rd = tls_read_before(Conn, Deadline),
                case ((Rd =:= nil orelse Rd =:= []) orelse (al_cdr(Rd) =:= eof)) of
                    true -> nil;
                    false -> tls_frame_in_buffer(al_car(Rd), Deadline, al_cdr(Rd), 0, al_wrap((EmptyLeft - 1)))
                end
            end
        end
    end.

%% Bound the entire frame read; nil is terminal and the caller must release the socket.
% local
% !caps: !io
% -spec tls_read_frame(acr_tls:tlsconnection(), integer(), tlscursor()) -> tlsreadchunk() | nil.
tls_read_frame(Conn, TimeoutMs, Cursor) ->
    tls_frame_in_buffer(Conn, tls_frame_deadline(TimeoutMs), al_car(Cursor), al_cdr(Cursor), 16).

%% Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
%% Packs header and payload into minimum TLS records so each frame avoids extra record crypto/syscalls.
%% Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
% local
% !caps: !io
% -spec tls_write_frame(acr_tls:tlsconnection(), string()) -> acr_tls:tlsconnection() | nil.
tls_write_frame(Conn, Payload) ->
    Plen = al_len(Payload),
    case ((Plen < 0) orelse (Plen > 4194304)) of
        true ->
            acr_tls:acr_tls_close(Conn),
            nil;
        false -> acr_tls:acr_tls_write(Conn, (bytes_u32(tls_swap_u32(Plen)) ++ Payload))
    end.

%% Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
%% Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
% local
% !caps: (!io !try !dyn)
% -spec tls_conn_loop(acr_tls:tlsconnection(), fun((string()) -> string()), tlscursor()) -> boolean().
tls_conn_loop(Conn, Handler, Cursor) ->
    Fr = tls_read_frame(Conn, 30000, Cursor),
    case (Fr =:= nil orelse Fr =:= []) of
        true -> acr_tls:acr_tls_close(Conn);
        false ->
            Conn1 = al_car(Fr),
            Req = al_car(al_cdr(Fr)),
            Rest = al_cdr(al_cdr(Fr)),
            Hr = al_try(fun() -> Handler(Req) end),
            case (not ((is_tuple(Hr) andalso element(1, Hr) =:= al_vec) andalso
                (al_at(Hr, 0) =:= ok) andalso
                is_list(al_at(Hr, 1)))) of
                true ->
                    acr_tls:acr_tls_close(Conn1),
                    nil;
                false ->
                    Resp = al_at(Hr, 1),
                    Conn2 = tls_write_frame(Conn1, Resp),
                    case (Conn2 =:= nil orelse Conn2 =:= []) of
                        true -> nil;
                        false -> tls_conn_loop(Conn2, Handler, Rest)
                    end
            end
    end.

%% Bound on one accepted tunnel's TLS 1.3 server handshake, run in its own actor.
% local
% -spec tls_handshake_ms() -> integer().
tls_handshake_ms() ->
    10000.

%% End-to-end handshake deadline checked on each acceptor sweep, including stalled handshake writes.
% local
% -spec tls_handshake_deadline_ns() -> integer().
tls_handshake_deadline_ns() ->
    15000000000.

%% Maximum concurrent in-flight TLS handshakes per listener; further accepts are closed at once so a
%% burst of stalled peers cannot exhaust the shared socket table or actor budget.
% local
% -spec tls_max_handshakes() -> integer().
tls_max_handshakes() ->
    64.

%% Accept poll interval so handshake completions, deadlines, and 'stop are serviced while idle.
% local
% -spec tls_accept_poll_ms() -> integer().
tls_accept_poll_ms() ->
    1000.

make_tlsaccstate(Stop, Hs, Conns, Fds, NextSweep) -> #tlsaccstate{stop = Stop, hs = Hs, conns = Conns, fds = Fds, next_sweep = NextSweep}.
tlsaccstate_p(X) -> is_record(X, tlsaccstate).
tlsaccstate_stop(#tlsaccstate{stop = Val}) -> Val.
tlsaccstate_with_stop(Rec, Val) -> Rec#tlsaccstate{stop = Val}.
tlsaccstate_hs(#tlsaccstate{hs = Val}) -> Val.
tlsaccstate_with_hs(Rec, Val) -> Rec#tlsaccstate{hs = Val}.
tlsaccstate_conns(#tlsaccstate{conns = Val}) -> Val.
tlsaccstate_with_conns(Rec, Val) -> Rec#tlsaccstate{conns = Val}.
tlsaccstate_fds(#tlsaccstate{fds = Val}) -> Val.
tlsaccstate_with_fds(Rec, Val) -> Rec#tlsaccstate{fds = Val}.
tlsaccstate_next_sweep(#tlsaccstate{next_sweep = Val}) -> Val.
tlsaccstate_with_next_sweep(Rec, Val) -> Rec#tlsaccstate{next_sweep = Val}.

%% Complete one accepted socket's TLS 1.3 handshake off the accept loop, report completion to the
%% accept actor, then serve its frames (a failed handshake or an unreportable completion closes the fd).
% local
% !caps: (!io !fs-ro !actors !try !dyn)
% -spec tls_handshake_conn(integer(), string(), string(), fun((string()) -> string()), pid()) -> boolean().
tls_handshake_conn(Fd, CertDer, PrivSeed, Handler, Acceptor) ->
    al_try(fun() -> Conn = acr_tls:acr_tls_accept_fd(Fd, CertDer, PrivSeed, tls_handshake_ms()),
    case (Conn =:= nil orelse Conn =:= []) of
        true -> nil;
        false ->
            (Acceptor ! Fd),
            tls_conn_loop(Conn, Handler, ["" | 0])
    end end),
    acr_net:acr_tcp_close(Fd).

%% Forget a worker after its socket was closed, including any occupied handshake slot.
% local
% -spec tls_acc_remove(tlsaccstate(), integer()) -> tlsaccstate().
tls_acc_remove(St, Fd) ->
    Conns = tlsaccstate_conns(St),
    make_tlsaccstate(
        tlsaccstate_stop(St),
        maps:remove(Fd, tlsaccstate_hs(St)),
        maps:remove(Fd, Conns),
        maps:remove(maps:get(Fd, Conns, nil), tlsaccstate_fds(St)),
        tlsaccstate_next_sweep(St)
    ).

%% Apply a stop, handshake completion, or worker exit; close the fd even on an abnormal exit.
% local
% !caps: !io
% -spec tls_acc_apply(tlsaccstate(), tlsaccmsg()) -> tlsaccstate().
tls_acc_apply(St, Msg) ->
    case Msg of
        stop -> tlsaccstate_with_stop(St, true);
        [down, P, _] -> Fds = tlsaccstate_fds(St),
        case (is_pid(P) andalso maps:is_key(P, Fds)) of
            true ->
                Fd = maps:get(P, Fds, nil),
                acr_net:acr_tcp_close(Fd),
                tls_acc_remove(St, Fd);
            false -> St
        end;
        _ -> case is_number(Msg) of
            true -> tlsaccstate_with_hs(St, maps:remove(Msg, tlsaccstate_hs(St)));
            false -> St
        end
    end.

%% Process messages until the mailbox empties or a stop arrives, including during accept backoff.
% local
% !caps: (!io !actors)
% -spec tls_acc_drain(tlsaccstate(), integer()) -> tlsaccstate().
tls_acc_drain(St, WaitMs) ->
    case al_truthy(tlsaccstate_stop(St)) of
        true -> St;
        false ->
            M = receive AlMsg_1 -> AlMsg_1 after WaitMs -> nil end,
            case (is_list(M) andalso M =/= []) of
                true -> tls_acc_drain(tls_acc_apply(St, al_cdr(M)), 0);
                false -> St
            end
    end.

%% Cancel a worker and close its generation-checked socket to wake any pending I/O.
% local
% !caps: (!io !actors)
% -spec tls_close_worker(pid(), integer()) -> boolean().
tls_close_worker(P, Fd) ->
    acr_supervisor:exit_actor(P, kill),
    acr_net:acr_tcp_close(Fd).

%% Drop closed sockets even if a down notice was lost; cancel handshakes past the cutoff.
% local
% !caps: (!io !actors)
% -spec tls_reap_conns(tlsaccstate(), list(integer()), integer()) -> tlsaccstate().
tls_reap_conns(St, Ks, CutoffNs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> St;
        false ->
            Fd = al_car(Ks),
            Hs = tlsaccstate_hs(St),
            St1 = case al_null(acr_net:acr_tcp_read_opt(Fd, 0, 0)) of
                true -> tls_acc_remove(St, Fd);
                false -> case (maps:is_key(Fd, Hs) andalso (maps:get(Fd, Hs, nil) =< CutoffNs)) of
                    true -> tls_close_worker(maps:get(Fd, tlsaccstate_conns(St), nil), Fd),
                    tls_acc_remove(St, Fd);
                    false -> St
                end
            end,
            tls_reap_conns(St1, al_cdr(Ks), CutoffNs)
    end.

%% Sweep at most once per poll interval, even while accepts are continuously ready.
% local
% !caps: (!io !actors)
% -spec tls_reap_expired(tlsaccstate()) -> tlsaccstate().
tls_reap_expired(St) ->
    Now = sys_time_ns(),
    case (Now < tlsaccstate_next_sweep(St)) of
        true -> St;
        false ->
            tls_reap_conns(
                tlsaccstate_with_next_sweep(St, al_wrap((Now + al_wrap((tls_accept_poll_ms() * 1000000))))),
                maps:keys(tlsaccstate_conns(St)),
                al_wrap((Now - tls_handshake_deadline_ns()))
            )
    end.

%% Release all accepted sockets before the accept actor exits and notifies its stopper.
% local
% !caps: (!io !actors)
% -spec tls_acc_shutdown(#{integer() => pid()}, list(integer())) -> boolean().
tls_acc_shutdown(Conns, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Fd = al_car(Ks),
            tls_close_worker(maps:get(Fd, Conns, nil), Fd),
            tls_acc_shutdown(Conns, al_cdr(Ks))
    end.

%% Admit one accepted socket: close it when at the handshake cap or when spawning or monitoring its
%% worker fails, otherwise start a gated, monitored handshake actor and record it.
% local
% !caps: (!io !fs-ro !actors !try !dyn)
% -spec tls_admit(tlsaccstate(), integer(), string(), string(), fun((string()) -> string())) -> tlsaccstate().
tls_admit(St, Fd, CertDer, PrivSeed, Handler) ->
    case (al_len(tlsaccstate_hs(St)) >= tls_max_handshakes()) of
        true ->
            acr_net:acr_tcp_close(Fd),
            St;
        false ->
            Me = self(),
            Sr = al_try(fun() -> spawn(fun() -> al_apply(fun() -> receive AlMsg_1 -> AlMsg_1 end,
    tls_handshake_conn(Fd, CertDer, PrivSeed, Handler, Me) end, nil) end) end),
            case (not ((is_tuple(Sr) andalso element(1, Sr) =:= al_vec) andalso (al_at(Sr, 0) =:= ok))) of
                true ->
                    acr_net:acr_tcp_close(Fd),
                    St;
                false ->
                    W = al_at(Sr, 1),
                    Mr = al_try(fun() -> erlang:monitor(process, W),
    (W ! go),
    true end),
                    case (not ((is_tuple(Mr) andalso element(1, Mr) =:= al_vec) andalso (al_at(Mr, 0) =:= ok))) of
                        true ->
                            acr_supervisor:exit_actor(W, kill),
                            acr_net:acr_tcp_close(Fd),
                            St;
                        false ->
                            make_tlsaccstate(
                                nil,
                                al_put(tlsaccstate_hs(St), Fd, sys_time_ns()),
                                al_put(tlsaccstate_conns(St), Fd, W),
                                al_put(tlsaccstate_fds(St), W, Fd),
                                tlsaccstate_next_sweep(St)
                            )
                    end
            end
    end.

%% Stop accepting first, then signal cancellation and close all admitted connections.
% local
% !caps: (!io !actors)
% -spec tls_stop_acceptor(integer(), tlsaccstate()) -> boolean().
tls_stop_acceptor(Lfd, St) ->
    acr_net:acr_tcp_close(Lfd),
    Conns = tlsaccstate_conns(St),
    tls_acc_shutdown(Conns, maps:keys(Conns)).

%% Accept TCP peer connections in a green actor loop and admit one handshake + handler actor per tunnel
%% (at most tls-max-handshakes handshaking at once). Continues after handshake failures and exits on
%% 'stop or a closed lfd after killing every connection; transient accept failures (EMFILE) back off
%% after 8 fast errors, and a 'stop arriving during that backoff is never lost.
% local
% !caps: (!io !fs-ro !actors !try !dyn)
% -spec tls_accept_loop(integer(), string(), string(), fun((string()) -> string()), integer(), tlsaccstate()) -> boolean().
tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, FastErrs, St0) ->
    St = tls_acc_drain(St0, 0),
    case al_truthy(tlsaccstate_stop(St)) of
        true -> tls_stop_acceptor(Lfd, St);
        false ->
            Live = tls_reap_expired(St),
            T0 = sys_time_ns(),
            Fd = acr_net:acr_tcp_accept_opt(Lfd, tls_accept_poll_ms()),
            St2 = tls_acc_drain(Live, 0),
            Elapsed = al_wrap((sys_time_ns() - T0)),
            case al_truthy(tlsaccstate_stop(St2)) of
                true -> case (not (Fd =:= nil orelse Fd =:= [])) of
                    true -> acr_net:acr_tcp_close(Fd);
                    false -> nil
                end,
                tls_stop_acceptor(Lfd, St2);
                false -> case al_null(acr_net:acr_tcp_read_opt(Lfd, 0, 0)) of
                    true -> case (not (Fd =:= nil orelse Fd =:= [])) of
                        true -> acr_net:acr_tcp_close(Fd);
                        false -> nil
                    end,
                    tls_stop_acceptor(Lfd, St2);
                    false -> case (not (Fd =:= nil orelse Fd =:= [])) of
                        true -> tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, 0, tls_admit(St2, Fd, CertDer, PrivSeed, Handler));
                        false -> case ((Elapsed < 5000000) andalso (FastErrs >= 8)) of
                            true -> tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, 0, tls_acc_drain(St2, 20));
                            false -> tls_accept_loop(
                                Lfd,
                                CertDer,
                                PrivSeed,
                                Handler,
                                case (Elapsed < 5000000) of
                                    true -> al_wrap((FastErrs + 1));
                                    false -> 0
                                end,
                                St2
                            )
                        end
                    end
                end
            end
    end.

%% Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
%% Validates certificate, 32-byte Ed25519 private seed, and listener bind synchronously before spawning.
% !caps: (!io !fs-ro !actors !try !dyn)
% -spec cluster_tls_listen(integer(), string(), string(), fun((string()) -> string())) -> clustertlslistener().
cluster_tls_listen(Port, CertDer, PrivSeed, Handler) ->
    Pub = acr_tls:acr_tls_cert_pubkey(CertDer),
    case ((al_len(CertDer) > 262131) orelse
        (Pub =:= nil orelse Pub =:= []) orelse
        (not (al_len(Pub) =:= 32))) of
        true -> error("cluster-tls-listen: invalid Ed25519 certificate");
        false -> case (not (al_len(PrivSeed) =:= 32)) of
            true -> error("cluster-tls-listen: invalid Ed25519 private seed");
            false -> Lr = acr_net:acr_tcp_listen_opt(Port),
            case (Lr =:= nil orelse Lr =:= []) of
                true -> error(("cluster-tls-listen: failed to listen on port " ++ al_str(Port)));
                false ->
                    Lfd = al_car(Lr),
                    ActualPort = al_cdr(Lr),
                    Sr = al_try(fun() -> spawn(fun() -> al_apply(fun() -> tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, 0, make_tlsaccstate(nil, #{}, #{}, #{}, 0)) end, nil) end) end),
                    case (al_at(Sr, 0) =:= ok) of
                        true -> make_clustertlslistener(Lfd, ActualPort, CertDer, Pub, al_at(Sr, 1));
                        false ->
                            acr_net:acr_tcp_close(Lfd),
                            error("cluster-tls-listen: could not spawn acceptor")
                    end
            end
        end
    end.

%% Return the bound TCP port of a running ClusterTlsListener.
% -spec cluster_tls_port(clustertlslistener()) -> integer().
cluster_tls_port(Listener) ->
    clustertlslistener_port(Listener).

%% Stop the acceptor and close its sockets. Return nil if its exit is not confirmed within 5 s.
% !caps: (!io !actors !try)
% -spec cluster_tls_stop(clustertlslistener()) -> boolean().
cluster_tls_stop(Listener) ->
    Spid = clustertlslistener_srv_pid(Listener),
    erlang:monitor(process, Spid),
    al_try(fun() -> (Spid ! stop) end),
    acr_net:acr_tcp_close(clustertlslistener_lfd(Listener)),
    receive
        [down, P, Why] when (P =:= Spid) -> (not (Why =:= error))
    after 5000 ->
        nil
    end.

%% Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
%% Rejects any non-32-byte pin or mismatched server certificate key.
% !caps: (!io !fs-ro)
% -spec cluster_tls_connect_pinned(string(), integer(), string(), integer()) -> acr_tls:tlsconnection() | nil.
cluster_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_tls:acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs)
    end.

%% Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
%% Rejects unexpected trailing bytes after the reply frame; nil is terminal and closes the socket cleanly.
% !caps: !io
% -spec cluster_tls_send(acr_tls:tlsconnection(), string(), integer()) -> a__p().
cluster_tls_send(Conn, Payload, TimeoutMs) ->
    Result_1 = begin
        Conn1 = tls_write_frame(Conn, Payload),
        case (Conn1 =:= nil orelse Conn1 =:= []) of
            true -> nil;
            false ->
                Fr = tls_read_frame(Conn1, TimeoutMs, ["" | 0]),
                case (Fr =:= nil orelse Fr =:= []) of
                    true ->
                        acr_tls:acr_tls_close(Conn1),
                        nil;
                    false ->
                        Data = al_cdr(Fr),
                        Cursor = al_cdr(Data),
                        case (al_car(Cursor) =:= "") of
                            true -> al_cons(al_car(Fr), al_car(Data));
                            false ->
                                acr_tls:acr_tls_close(al_car(Fr)),
                                nil
                        end
                end
        end
    end,
    al_assert(al_truthy(pair('tls/tlsconnection', str)), "ensures"),
    Result_1.

%% Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket.
% !caps: !io
% -spec cluster_tls_close(acr_tls:tlsconnection()) -> boolean().
cluster_tls_close(Conn) ->
    acr_tls:acr_tls_close(Conn).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

