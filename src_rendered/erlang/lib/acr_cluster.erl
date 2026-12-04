% [Alien pure view (erlang) | 44 fns, 2 structs | 37 effectful]
% effects: spawn=3
-module(acr_cluster).
-export([demonitor_2/1, cluster_start/2, cluster_reg_pid/1, cluster_connect/5, cluster_register/3, cluster_whereis/2, cluster_unregister/2, cluster_nodes/1, cluster_stop/1, cluster_tls_listen/4, cluster_tls_port/1, cluster_tls_stop/1, cluster_tls_connect_pinned/4, cluster_tls_send/3, cluster_tls_close/1]).
-export_type([servicepid/0, namesnapshot/0, registrypid/0, tlscursor/0, registrynames/0]).

%% Handle to a running local ACR cluster registry node.
-record(clusternode, {node_id, port, reg_pid}).

%% Handle to a running TLS 1.3 encrypted inter-node RPC listener.
-record(clustertlslistener, {lfd, port, cert_der, pub_key, srv_pid}).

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

%% Keep the name table and both directions of the remote-monitor index in step.
-type registrynames() :: {#{string() => servicepid()}, #{integer() => string()}, #{string() => integer()}}.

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

%% Collect all registered names currently bound to target-pid.
% local
% -spec find_names_for_pid(list(string()), #{string() => servicepid()}, servicepid(), list(string())) -> list(string()).
find_names_for_pid(Ks, Names, Target, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case (maps:is_key(K, Names) andalso (maps:get(K, Names, nil) =:= Target)) of
                true -> find_names_for_pid(al_cdr(Ks), Names, Target, al_cons(K, Acc));
                false -> find_names_for_pid(al_cdr(Ks), Names, Target, Acc)
            end
    end.

%% Remove a binding and retire both sides of its remote-monitor index together.
% local
% !caps: !actors
% -spec reg_unbind_name(string(), #{string() => servicepid()}, #{integer() => string()}, #{string() => integer()}) -> registrynames().
reg_unbind_name(Name, Names, RmonNames, NameRmons) ->
    Ref = al_map_get_or(NameRmons, Name, 0),
    case (Ref =:= 0) of
        true -> al_vec([maps:remove(Name, Names), RmonNames, NameRmons]);
        false ->
            erlang:demonitor(Ref),
            al_vec([maps:remove(Name, Names), maps:remove(Ref, RmonNames), maps:remove(Name, NameRmons)])
    end.

%% Retire all bindings for an exited local actor, including any monitor index entries.
% local
% !caps: (!actors !try !dyn)
% -spec evict_names_loop(list(string()), #{string() => servicepid()}, #{integer() => registrypid()}, servicepid(), #{integer() => string()}, #{string() => integer()}) -> registrynames().
evict_names_loop(Ks, Names, Peers, DeadPid, RmonNames, NameRmons) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_vec([Names, RmonNames, NameRmons]);
        false ->
            K = al_car(Ks),
            Upd = reg_unbind_name(K, Names, RmonNames, NameRmons),
            broadcast_peers(Peers, ['peer-unreg', K, DeadPid]),
            evict_names_loop(al_cdr(Ks), al_at(Upd, 0), Peers, DeadPid, al_at(Upd, 1), al_at(Upd, 2))
    end.

%% Replace a binding and rearm remote monitors across reconnects. An unchanged local binding
%% already has a runtime watcher, which cannot be explicitly cancelled by reference.
% local
% !caps: (!actors !dyn)
% -spec reg_bind_name(string(), servicepid(), #{string() => servicepid()}, #{integer() => string()}, #{string() => integer()}) -> registrynames().
reg_bind_name(Name, Target, Names, RmonNames, NameRmons) ->
    OldRef = al_map_get_or(NameRmons, Name, 0),
    case ((OldRef =:= 0) andalso (al_map_get_or(Names, Name, nil) =:= Target)) of
        true -> al_vec([Names, RmonNames, NameRmons]);
        false ->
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
            Mref = erlang:monitor(process, Target),
            Names2 = al_put(Names, Name, Target),
            case is_number(Mref) of
                true ->
                    R = al_wrap((Mref + 0)),
                    al_vec([Names2, al_put(RmonNames1, R, Name), al_put(NameRmons1, Name, R)]);
                false -> al_vec([Names2, RmonNames1, NameRmons1])
            end
    end.

%% Merge a synced (list (list name pid) ...) alist from a peer into local registry state.
% local
% !caps: (!actors !dyn)
% -spec reg_merge_alist(namesnapshot(), #{string() => servicepid()}, #{integer() => string()}, #{string() => integer()}) -> registrynames().
reg_merge_alist(Entries, Names, RmonNames, NameRmons) ->
    case (not (is_list(Entries) andalso Entries =/= [])) of
        true -> al_vec([Names, RmonNames, NameRmons]);
        false ->
            Ent = al_car(Entries),
            case ((is_list(Ent) andalso Ent =/= []) andalso
                is_list(al_car(Ent)) andalso
                al_pairp(al_cdr(Ent)) andalso
                is_pid(al_car(al_cdr(Ent))) andalso
                al_null(al_cdr(al_cdr(Ent)))) of
                true ->
                    Nm = al_car(Ent),
                    Tp = al_car(al_cdr(Ent)),
                    Upd = reg_bind_name(Nm, Tp, Names, RmonNames, NameRmons),
                    reg_merge_alist(al_cdr(Entries), al_at(Upd, 0), al_at(Upd, 1), al_at(Upd, 2));
                false -> reg_merge_alist(al_cdr(Entries), Names, RmonNames, NameRmons)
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

%% Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
% local
% !caps: (!net !actors !try !dyn)
% -spec reg_loop(integer(), integer(), #{string() => servicepid()}, #{integer() => registrypid()}, #{integer() => string()}, #{string() => integer()}, #{integer() => integer()}, #{integer() => integer()}) -> atom().
reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons) ->
    case receive AlMsg_1 -> AlMsg_1 end of
        ['cmd-register', ReplyTo, Nm, Tp] when (is_pid(ReplyTo) andalso is_list(Nm) andalso is_pid(Tp)) -> Upd = reg_bind_name(Nm, Tp, Names, RmonNames, NameRmons),
        Names2 = al_at(Upd, 0),
        RmonNames2 = al_at(Upd, 1),
        NameRmons2 = al_at(Upd, 2),
        broadcast_peers(Peers, ['peer-reg', Nm, Tp]),
        reg_send(ReplyTo, ['reg-ok', true]),
        reg_loop(MyNid, MyPort, Names2, Peers, RmonNames2, NameRmons2, PeerRmons, NodeRmons);
        ['cmd-whereis', ReplyTo_1, Nm_1] when (is_pid(ReplyTo_1) andalso is_list(Nm_1)) -> Res = al_map_get_or(Names, Nm_1, nil),
        reg_send(ReplyTo_1, ['whereis-reply', Res]),
        reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons);
        ['cmd-unregister', ReplyTo_2, Nm_2] when (is_pid(ReplyTo_2) andalso is_list(Nm_2)) -> OldPid = al_map_get_or(Names, Nm_2, nil),
        Upd_1 = reg_unbind_name(Nm_2, Names, RmonNames, NameRmons),
        case is_pid(OldPid) of
            true -> broadcast_peers(Peers, ['peer-unreg', Nm_2, OldPid]);
            false -> nil
        end,
        reg_send(ReplyTo_2, ['unreg-ok', is_pid(OldPid)]),
        reg_loop(
            MyNid,
            MyPort,
            al_at(Upd_1, 0),
            Peers,
            al_at(Upd_1, 1),
            al_at(Upd_1, 2),
            PeerRmons,
            NodeRmons
        );
        ['cmd-nodes', ReplyTo_3] when is_pid(ReplyTo_3) -> reg_send(ReplyTo_3, ['nodes-reply', al_cons(MyNid, maps:keys(Peers))]),
        reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons);
        ['cmd-add-peer', ReplyTo_4, PeerNid, PeerHost, PeerReg] = AlVal_1 ->
            case (is_pid(ReplyTo_4) andalso
    al_truthy(wire_id_ok(PeerNid, 1, 4294967294)) andalso
    (not (PeerNid =:= MyNid)) andalso
    is_list(PeerHost) andalso
    is_pid(PeerReg)) of
                true -> case al_truthy(reg_send(PeerReg, ['peer-hello', MyNid, PeerHost, MyPort, self(), names_to_alist(Names), ReplyTo_4])) of
                true ->
                    Pupd = reg_track_peer(PeerNid, PeerReg, Peers, PeerRmons, NodeRmons),
                    reg_loop(MyNid, MyPort, Names, al_at(Pupd, 0), RmonNames, NameRmons, al_at(Pupd, 1), al_at(Pupd, 2));
                false ->
                    reg_send(ReplyTo_4, ['peer-connected', nil]),
                    reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
            end;
                false -> case AlVal_1 of
                ['peer-hello', FromNid, FromHost, FromPort, FromReg, FromAlist, Waiter] = AlVal_2 ->
                    case (al_truthy(wire_id_ok(FromNid, 1, 4294967294)) andalso
    (not (FromNid =:= MyNid)) andalso
    is_list(FromHost) andalso
    al_truthy(wire_id_ok(FromPort, 0, 65535)) andalso
    is_pid(FromReg) andalso
    ((is_list(FromAlist) andalso FromAlist =/= []) orelse
        (FromAlist =:= nil orelse FromAlist =:= [])) andalso
    is_pid(Waiter)) of
                        true -> case ((not maps:is_key(FromNid, Peers)) andalso (FromPort > 0)) of
                        true -> al_try(fun() -> node_connect(FromNid, FromHost, FromPort) end);
                        false -> nil
                    end,
                    case al_truthy(reg_send(FromReg, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter])) of
                        true ->
                            Pupd_1 = reg_track_peer(FromNid, FromReg, Peers, PeerRmons, NodeRmons),
                            Mupd = reg_merge_alist(FromAlist, Names, RmonNames, NameRmons),
                            reg_loop(
                                MyNid,
                                MyPort,
                                al_at(Mupd, 0),
                                al_at(Pupd_1, 0),
                                al_at(Mupd, 1),
                                al_at(Mupd, 2),
                                al_at(Pupd_1, 1),
                                al_at(Pupd_1, 2)
                            );
                        false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                    end;
                        false -> case AlVal_2 of
                        ['peer-hello-ack', FromNid_1, FromReg_1, FromAlist_1, Waiter_1] = AlVal_3 ->
                            case (al_truthy(wire_id_ok(FromNid_1, 1, 4294967294)) andalso
    is_pid(FromReg_1) andalso
    maps:is_key(FromNid_1, Peers) andalso
    (FromReg_1 =:= maps:get(FromNid_1, Peers, nil)) andalso
    ((is_list(FromAlist_1) andalso FromAlist_1 =/= []) orelse
        (FromAlist_1 =:= nil orelse FromAlist_1 =:= [])) andalso
    is_pid(Waiter_1)) of
                                true -> Mupd_1 = reg_merge_alist(FromAlist_1, Names, RmonNames, NameRmons),
                            Names2_1 = al_at(Mupd_1, 0),
                            RmonNames2_1 = al_at(Mupd_1, 1),
                            NameRmons2_1 = al_at(Mupd_1, 2),
                            reg_send(Waiter_1, ['peer-connected', true]),
                            reg_loop(MyNid, MyPort, Names2_1, Peers, RmonNames2_1, NameRmons2_1, PeerRmons, NodeRmons);
                                false -> case AlVal_3 of
                                ['peer-reg', Nm_3, Tp_1] when (is_list(Nm_3) andalso is_pid(Tp_1)) -> Upd_2 = reg_bind_name(Nm_3, Tp_1, Names, RmonNames, NameRmons),
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_at(Upd_2, 0),
                                    Peers,
                                    al_at(Upd_2, 1),
                                    al_at(Upd_2, 2),
                                    PeerRmons,
                                    NodeRmons
                                );
                                ['peer-unreg', Nm_4, Tp_2] when (is_list(Nm_4) andalso is_pid(Tp_2)) -> case (al_map_get_or(Names, Nm_4, nil) =:= Tp_2) of
                                    true ->
                                        Upd_3 = reg_unbind_name(Nm_4, Names, RmonNames, NameRmons),
                                        reg_loop(
                                            MyNid,
                                            MyPort,
                                            al_at(Upd_3, 0),
                                            Peers,
                                            al_at(Upd_3, 1),
                                            al_at(Upd_3, 2),
                                            PeerRmons,
                                            NodeRmons
                                        );
                                    false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                                end;
                                [down, DeadPid, _Reason] when is_pid(DeadPid) -> Victims = find_names_for_pid(maps:keys(Names), Names, DeadPid, nil),
                                Upd_4 = evict_names_loop(Victims, Names, Peers, DeadPid, RmonNames, NameRmons),
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_at(Upd_4, 0),
                                    Peers,
                                    al_at(Upd_4, 1),
                                    al_at(Upd_4, 2),
                                    PeerRmons,
                                    NodeRmons
                                );
                                [':down', Ref, DeadPid_1, _Reason_1] when (is_number(Ref) andalso is_pid(DeadPid_1)) -> Nm_5 = al_map_get_or(RmonNames, Ref, ""),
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
                                reg_loop(MyNid, MyPort, Names1, Peers1, RmonNames1, NameRmons1, PeerRmons1, NodeRmons1);
                                ['cmd-stop', ReplyTo_5] when is_pid(ReplyTo_5) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                reg_send(ReplyTo_5, [stopped, true]),
                                stopped;
                                _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                            end
                            end;
                        ['peer-reg', Nm_6, Tp_3] when (is_list(Nm_6) andalso is_pid(Tp_3)) -> Upd_5 = reg_bind_name(Nm_6, Tp_3, Names, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_5, 0),
                            Peers,
                            al_at(Upd_5, 1),
                            al_at(Upd_5, 2),
                            PeerRmons,
                            NodeRmons
                        );
                        ['peer-unreg', Nm_7, Tp_4] when (is_list(Nm_7) andalso is_pid(Tp_4)) -> case (al_map_get_or(Names, Nm_7, nil) =:= Tp_4) of
                            true ->
                                Upd_6 = reg_unbind_name(Nm_7, Names, RmonNames, NameRmons),
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_at(Upd_6, 0),
                                    Peers,
                                    al_at(Upd_6, 1),
                                    al_at(Upd_6, 2),
                                    PeerRmons,
                                    NodeRmons
                                );
                            false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                        end;
                        [down, DeadPid_2, _Reason_2] when is_pid(DeadPid_2) -> Victims_1 = find_names_for_pid(maps:keys(Names), Names, DeadPid_2, nil),
                        Upd_7 = evict_names_loop(Victims_1, Names, Peers, DeadPid_2, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_7, 0),
                            Peers,
                            al_at(Upd_7, 1),
                            al_at(Upd_7, 2),
                            PeerRmons,
                            NodeRmons
                        );
                        [':down', Ref_1, DeadPid_3, _Reason_3] when (is_number(Ref_1) andalso is_pid(DeadPid_3)) -> Nm_8 = al_map_get_or(RmonNames, Ref_1, ""),
                        EvictNm_1 = (maps:is_key(Ref_1, RmonNames) andalso
                            (al_map_get_or(NameRmons, Nm_8, nil) =:= Ref_1) andalso
                            (al_map_get_or(Names, Nm_8, nil) =:= DeadPid_3)),
                        RmonNames1_1 = case al_truthy(EvictNm_1) of
                            true -> maps:remove(Ref_1, RmonNames);
                            false -> RmonNames
                        end,
                        Names1_1 = case al_truthy(EvictNm_1) of
                            true -> maps:remove(Nm_8, Names);
                            false -> Names
                        end,
                        NameRmons1_1 = case al_truthy(EvictNm_1) of
                            true -> maps:remove(Nm_8, NameRmons);
                            false -> NameRmons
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
                        reg_loop(MyNid, MyPort, Names1_1, Peers1_1, RmonNames1_1, NameRmons1_1, PeerRmons1_1, NodeRmons1_1);
                        ['cmd-stop', ReplyTo_6] when is_pid(ReplyTo_6) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_6, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                    end
                    end;
                ['peer-hello-ack', FromNid_2, FromReg_2, FromAlist_2, Waiter_2] = AlVal_4 ->
                    case (al_truthy(wire_id_ok(FromNid_2, 1, 4294967294)) andalso
    is_pid(FromReg_2) andalso
    maps:is_key(FromNid_2, Peers) andalso
    (FromReg_2 =:= maps:get(FromNid_2, Peers, nil)) andalso
    ((is_list(FromAlist_2) andalso FromAlist_2 =/= []) orelse
        (FromAlist_2 =:= nil orelse FromAlist_2 =:= [])) andalso
    is_pid(Waiter_2)) of
                        true -> Mupd_2 = reg_merge_alist(FromAlist_2, Names, RmonNames, NameRmons),
                    Names2_2 = al_at(Mupd_2, 0),
                    RmonNames2_2 = al_at(Mupd_2, 1),
                    NameRmons2_2 = al_at(Mupd_2, 2),
                    reg_send(Waiter_2, ['peer-connected', true]),
                    reg_loop(MyNid, MyPort, Names2_2, Peers, RmonNames2_2, NameRmons2_2, PeerRmons, NodeRmons);
                        false -> case AlVal_4 of
                        ['peer-reg', Nm_9, Tp_5] when (is_list(Nm_9) andalso is_pid(Tp_5)) -> Upd_8 = reg_bind_name(Nm_9, Tp_5, Names, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_8, 0),
                            Peers,
                            al_at(Upd_8, 1),
                            al_at(Upd_8, 2),
                            PeerRmons,
                            NodeRmons
                        );
                        ['peer-unreg', Nm_10, Tp_6] when (is_list(Nm_10) andalso is_pid(Tp_6)) -> case (al_map_get_or(Names, Nm_10, nil) =:= Tp_6) of
                            true ->
                                Upd_9 = reg_unbind_name(Nm_10, Names, RmonNames, NameRmons),
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_at(Upd_9, 0),
                                    Peers,
                                    al_at(Upd_9, 1),
                                    al_at(Upd_9, 2),
                                    PeerRmons,
                                    NodeRmons
                                );
                            false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                        end;
                        [down, DeadPid_4, _Reason_4] when is_pid(DeadPid_4) -> Victims_2 = find_names_for_pid(maps:keys(Names), Names, DeadPid_4, nil),
                        Upd_10 = evict_names_loop(Victims_2, Names, Peers, DeadPid_4, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_10, 0),
                            Peers,
                            al_at(Upd_10, 1),
                            al_at(Upd_10, 2),
                            PeerRmons,
                            NodeRmons
                        );
                        [':down', Ref_2, DeadPid_5, _Reason_5] when (is_number(Ref_2) andalso is_pid(DeadPid_5)) -> Nm_11 = al_map_get_or(RmonNames, Ref_2, ""),
                        EvictNm_2 = (maps:is_key(Ref_2, RmonNames) andalso
                            (al_map_get_or(NameRmons, Nm_11, nil) =:= Ref_2) andalso
                            (al_map_get_or(Names, Nm_11, nil) =:= DeadPid_5)),
                        RmonNames1_2 = case al_truthy(EvictNm_2) of
                            true -> maps:remove(Ref_2, RmonNames);
                            false -> RmonNames
                        end,
                        Names1_2 = case al_truthy(EvictNm_2) of
                            true -> maps:remove(Nm_11, Names);
                            false -> Names
                        end,
                        NameRmons1_2 = case al_truthy(EvictNm_2) of
                            true -> maps:remove(Nm_11, NameRmons);
                            false -> NameRmons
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
                        reg_loop(MyNid, MyPort, Names1_2, Peers1_2, RmonNames1_2, NameRmons1_2, PeerRmons1_2, NodeRmons1_2);
                        ['cmd-stop', ReplyTo_7] when is_pid(ReplyTo_7) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_7, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                    end
                    end;
                ['peer-reg', Nm_12, Tp_7] when (is_list(Nm_12) andalso is_pid(Tp_7)) -> Upd_11 = reg_bind_name(Nm_12, Tp_7, Names, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_11, 0),
                    Peers,
                    al_at(Upd_11, 1),
                    al_at(Upd_11, 2),
                    PeerRmons,
                    NodeRmons
                );
                ['peer-unreg', Nm_13, Tp_8] when (is_list(Nm_13) andalso is_pid(Tp_8)) -> case (al_map_get_or(Names, Nm_13, nil) =:= Tp_8) of
                    true ->
                        Upd_12 = reg_unbind_name(Nm_13, Names, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_12, 0),
                            Peers,
                            al_at(Upd_12, 1),
                            al_at(Upd_12, 2),
                            PeerRmons,
                            NodeRmons
                        );
                    false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                end;
                [down, DeadPid_6, _Reason_6] when is_pid(DeadPid_6) -> Victims_3 = find_names_for_pid(maps:keys(Names), Names, DeadPid_6, nil),
                Upd_13 = evict_names_loop(Victims_3, Names, Peers, DeadPid_6, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_13, 0),
                    Peers,
                    al_at(Upd_13, 1),
                    al_at(Upd_13, 2),
                    PeerRmons,
                    NodeRmons
                );
                [':down', Ref_3, DeadPid_7, _Reason_7] when (is_number(Ref_3) andalso is_pid(DeadPid_7)) -> Nm_14 = al_map_get_or(RmonNames, Ref_3, ""),
                EvictNm_3 = (maps:is_key(Ref_3, RmonNames) andalso
                    (al_map_get_or(NameRmons, Nm_14, nil) =:= Ref_3) andalso
                    (al_map_get_or(Names, Nm_14, nil) =:= DeadPid_7)),
                RmonNames1_3 = case al_truthy(EvictNm_3) of
                    true -> maps:remove(Ref_3, RmonNames);
                    false -> RmonNames
                end,
                Names1_3 = case al_truthy(EvictNm_3) of
                    true -> maps:remove(Nm_14, Names);
                    false -> Names
                end,
                NameRmons1_3 = case al_truthy(EvictNm_3) of
                    true -> maps:remove(Nm_14, NameRmons);
                    false -> NameRmons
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
                reg_loop(MyNid, MyPort, Names1_3, Peers1_3, RmonNames1_3, NameRmons1_3, PeerRmons1_3, NodeRmons1_3);
                ['cmd-stop', ReplyTo_8] when is_pid(ReplyTo_8) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_8, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
            end
            end;
        ['peer-hello', FromNid_3, FromHost_1, FromPort_1, FromReg_3, FromAlist_3, Waiter_3] = AlVal_5 ->
            case (al_truthy(wire_id_ok(FromNid_3, 1, 4294967294)) andalso
    (not (FromNid_3 =:= MyNid)) andalso
    is_list(FromHost_1) andalso
    al_truthy(wire_id_ok(FromPort_1, 0, 65535)) andalso
    is_pid(FromReg_3) andalso
    ((is_list(FromAlist_3) andalso FromAlist_3 =/= []) orelse
        (FromAlist_3 =:= nil orelse FromAlist_3 =:= [])) andalso
    is_pid(Waiter_3)) of
                true -> case ((not maps:is_key(FromNid_3, Peers)) andalso (FromPort_1 > 0)) of
                true -> al_try(fun() -> node_connect(FromNid_3, FromHost_1, FromPort_1) end);
                false -> nil
            end,
            case al_truthy(reg_send(FromReg_3, ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter_3])) of
                true ->
                    Pupd_2 = reg_track_peer(FromNid_3, FromReg_3, Peers, PeerRmons, NodeRmons),
                    Mupd_3 = reg_merge_alist(FromAlist_3, Names, RmonNames, NameRmons),
                    reg_loop(
                        MyNid,
                        MyPort,
                        al_at(Mupd_3, 0),
                        al_at(Pupd_2, 0),
                        al_at(Mupd_3, 1),
                        al_at(Mupd_3, 2),
                        al_at(Pupd_2, 1),
                        al_at(Pupd_2, 2)
                    );
                false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
            end;
                false -> case AlVal_5 of
                ['peer-hello-ack', FromNid_4, FromReg_4, FromAlist_4, Waiter_4] = AlVal_6 ->
                    case (al_truthy(wire_id_ok(FromNid_4, 1, 4294967294)) andalso
    is_pid(FromReg_4) andalso
    maps:is_key(FromNid_4, Peers) andalso
    (FromReg_4 =:= maps:get(FromNid_4, Peers, nil)) andalso
    ((is_list(FromAlist_4) andalso FromAlist_4 =/= []) orelse
        (FromAlist_4 =:= nil orelse FromAlist_4 =:= [])) andalso
    is_pid(Waiter_4)) of
                        true -> Mupd_4 = reg_merge_alist(FromAlist_4, Names, RmonNames, NameRmons),
                    Names2_3 = al_at(Mupd_4, 0),
                    RmonNames2_3 = al_at(Mupd_4, 1),
                    NameRmons2_3 = al_at(Mupd_4, 2),
                    reg_send(Waiter_4, ['peer-connected', true]),
                    reg_loop(MyNid, MyPort, Names2_3, Peers, RmonNames2_3, NameRmons2_3, PeerRmons, NodeRmons);
                        false -> case AlVal_6 of
                        ['peer-reg', Nm_15, Tp_9] when (is_list(Nm_15) andalso is_pid(Tp_9)) -> Upd_14 = reg_bind_name(Nm_15, Tp_9, Names, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_14, 0),
                            Peers,
                            al_at(Upd_14, 1),
                            al_at(Upd_14, 2),
                            PeerRmons,
                            NodeRmons
                        );
                        ['peer-unreg', Nm_16, Tp_10] when (is_list(Nm_16) andalso is_pid(Tp_10)) -> case (al_map_get_or(Names, Nm_16, nil) =:= Tp_10) of
                            true ->
                                Upd_15 = reg_unbind_name(Nm_16, Names, RmonNames, NameRmons),
                                reg_loop(
                                    MyNid,
                                    MyPort,
                                    al_at(Upd_15, 0),
                                    Peers,
                                    al_at(Upd_15, 1),
                                    al_at(Upd_15, 2),
                                    PeerRmons,
                                    NodeRmons
                                );
                            false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                        end;
                        [down, DeadPid_8, _Reason_8] when is_pid(DeadPid_8) -> Victims_4 = find_names_for_pid(maps:keys(Names), Names, DeadPid_8, nil),
                        Upd_16 = evict_names_loop(Victims_4, Names, Peers, DeadPid_8, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_16, 0),
                            Peers,
                            al_at(Upd_16, 1),
                            al_at(Upd_16, 2),
                            PeerRmons,
                            NodeRmons
                        );
                        [':down', Ref_4, DeadPid_9, _Reason_9] when (is_number(Ref_4) andalso is_pid(DeadPid_9)) -> Nm_17 = al_map_get_or(RmonNames, Ref_4, ""),
                        EvictNm_4 = (maps:is_key(Ref_4, RmonNames) andalso
                            (al_map_get_or(NameRmons, Nm_17, nil) =:= Ref_4) andalso
                            (al_map_get_or(Names, Nm_17, nil) =:= DeadPid_9)),
                        RmonNames1_4 = case al_truthy(EvictNm_4) of
                            true -> maps:remove(Ref_4, RmonNames);
                            false -> RmonNames
                        end,
                        Names1_4 = case al_truthy(EvictNm_4) of
                            true -> maps:remove(Nm_17, Names);
                            false -> Names
                        end,
                        NameRmons1_4 = case al_truthy(EvictNm_4) of
                            true -> maps:remove(Nm_17, NameRmons);
                            false -> NameRmons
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
                        reg_loop(MyNid, MyPort, Names1_4, Peers1_4, RmonNames1_4, NameRmons1_4, PeerRmons1_4, NodeRmons1_4);
                        ['cmd-stop', ReplyTo_9] when is_pid(ReplyTo_9) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                        reg_send(ReplyTo_9, [stopped, true]),
                        stopped;
                        _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                    end
                    end;
                ['peer-reg', Nm_18, Tp_11] when (is_list(Nm_18) andalso is_pid(Tp_11)) -> Upd_17 = reg_bind_name(Nm_18, Tp_11, Names, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_17, 0),
                    Peers,
                    al_at(Upd_17, 1),
                    al_at(Upd_17, 2),
                    PeerRmons,
                    NodeRmons
                );
                ['peer-unreg', Nm_19, Tp_12] when (is_list(Nm_19) andalso is_pid(Tp_12)) -> case (al_map_get_or(Names, Nm_19, nil) =:= Tp_12) of
                    true ->
                        Upd_18 = reg_unbind_name(Nm_19, Names, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_18, 0),
                            Peers,
                            al_at(Upd_18, 1),
                            al_at(Upd_18, 2),
                            PeerRmons,
                            NodeRmons
                        );
                    false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                end;
                [down, DeadPid_10, _Reason_10] when is_pid(DeadPid_10) -> Victims_5 = find_names_for_pid(maps:keys(Names), Names, DeadPid_10, nil),
                Upd_19 = evict_names_loop(Victims_5, Names, Peers, DeadPid_10, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_19, 0),
                    Peers,
                    al_at(Upd_19, 1),
                    al_at(Upd_19, 2),
                    PeerRmons,
                    NodeRmons
                );
                [':down', Ref_5, DeadPid_11, _Reason_11] when (is_number(Ref_5) andalso is_pid(DeadPid_11)) -> Nm_20 = al_map_get_or(RmonNames, Ref_5, ""),
                EvictNm_5 = (maps:is_key(Ref_5, RmonNames) andalso
                    (al_map_get_or(NameRmons, Nm_20, nil) =:= Ref_5) andalso
                    (al_map_get_or(Names, Nm_20, nil) =:= DeadPid_11)),
                RmonNames1_5 = case al_truthy(EvictNm_5) of
                    true -> maps:remove(Ref_5, RmonNames);
                    false -> RmonNames
                end,
                Names1_5 = case al_truthy(EvictNm_5) of
                    true -> maps:remove(Nm_20, Names);
                    false -> Names
                end,
                NameRmons1_5 = case al_truthy(EvictNm_5) of
                    true -> maps:remove(Nm_20, NameRmons);
                    false -> NameRmons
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
                reg_loop(MyNid, MyPort, Names1_5, Peers1_5, RmonNames1_5, NameRmons1_5, PeerRmons1_5, NodeRmons1_5);
                ['cmd-stop', ReplyTo_10] when is_pid(ReplyTo_10) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_10, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
            end
            end;
        ['peer-hello-ack', FromNid_5, FromReg_5, FromAlist_5, Waiter_5] = AlVal_7 ->
            case (al_truthy(wire_id_ok(FromNid_5, 1, 4294967294)) andalso
    is_pid(FromReg_5) andalso
    maps:is_key(FromNid_5, Peers) andalso
    (FromReg_5 =:= maps:get(FromNid_5, Peers, nil)) andalso
    ((is_list(FromAlist_5) andalso FromAlist_5 =/= []) orelse
        (FromAlist_5 =:= nil orelse FromAlist_5 =:= [])) andalso
    is_pid(Waiter_5)) of
                true -> Mupd_5 = reg_merge_alist(FromAlist_5, Names, RmonNames, NameRmons),
            Names2_4 = al_at(Mupd_5, 0),
            RmonNames2_4 = al_at(Mupd_5, 1),
            NameRmons2_4 = al_at(Mupd_5, 2),
            reg_send(Waiter_5, ['peer-connected', true]),
            reg_loop(MyNid, MyPort, Names2_4, Peers, RmonNames2_4, NameRmons2_4, PeerRmons, NodeRmons);
                false -> case AlVal_7 of
                ['peer-reg', Nm_21, Tp_13] when (is_list(Nm_21) andalso is_pid(Tp_13)) -> Upd_20 = reg_bind_name(Nm_21, Tp_13, Names, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_20, 0),
                    Peers,
                    al_at(Upd_20, 1),
                    al_at(Upd_20, 2),
                    PeerRmons,
                    NodeRmons
                );
                ['peer-unreg', Nm_22, Tp_14] when (is_list(Nm_22) andalso is_pid(Tp_14)) -> case (al_map_get_or(Names, Nm_22, nil) =:= Tp_14) of
                    true ->
                        Upd_21 = reg_unbind_name(Nm_22, Names, RmonNames, NameRmons),
                        reg_loop(
                            MyNid,
                            MyPort,
                            al_at(Upd_21, 0),
                            Peers,
                            al_at(Upd_21, 1),
                            al_at(Upd_21, 2),
                            PeerRmons,
                            NodeRmons
                        );
                    false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                end;
                [down, DeadPid_12, _Reason_12] when is_pid(DeadPid_12) -> Victims_6 = find_names_for_pid(maps:keys(Names), Names, DeadPid_12, nil),
                Upd_22 = evict_names_loop(Victims_6, Names, Peers, DeadPid_12, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_22, 0),
                    Peers,
                    al_at(Upd_22, 1),
                    al_at(Upd_22, 2),
                    PeerRmons,
                    NodeRmons
                );
                [':down', Ref_6, DeadPid_13, _Reason_13] when (is_number(Ref_6) andalso is_pid(DeadPid_13)) -> Nm_23 = al_map_get_or(RmonNames, Ref_6, ""),
                EvictNm_6 = (maps:is_key(Ref_6, RmonNames) andalso
                    (al_map_get_or(NameRmons, Nm_23, nil) =:= Ref_6) andalso
                    (al_map_get_or(Names, Nm_23, nil) =:= DeadPid_13)),
                RmonNames1_6 = case al_truthy(EvictNm_6) of
                    true -> maps:remove(Ref_6, RmonNames);
                    false -> RmonNames
                end,
                Names1_6 = case al_truthy(EvictNm_6) of
                    true -> maps:remove(Nm_23, Names);
                    false -> Names
                end,
                NameRmons1_6 = case al_truthy(EvictNm_6) of
                    true -> maps:remove(Nm_23, NameRmons);
                    false -> NameRmons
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
                reg_loop(MyNid, MyPort, Names1_6, Peers1_6, RmonNames1_6, NameRmons1_6, PeerRmons1_6, NodeRmons1_6);
                ['cmd-stop', ReplyTo_11] when is_pid(ReplyTo_11) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                reg_send(ReplyTo_11, [stopped, true]),
                stopped;
                _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
            end
            end;
        ['peer-reg', Nm_24, Tp_15] when (is_list(Nm_24) andalso is_pid(Tp_15)) -> Upd_23 = reg_bind_name(Nm_24, Tp_15, Names, RmonNames, NameRmons),
        reg_loop(
            MyNid,
            MyPort,
            al_at(Upd_23, 0),
            Peers,
            al_at(Upd_23, 1),
            al_at(Upd_23, 2),
            PeerRmons,
            NodeRmons
        );
        ['peer-unreg', Nm_25, Tp_16] when (is_list(Nm_25) andalso is_pid(Tp_16)) -> case (al_map_get_or(Names, Nm_25, nil) =:= Tp_16) of
            true ->
                Upd_24 = reg_unbind_name(Nm_25, Names, RmonNames, NameRmons),
                reg_loop(
                    MyNid,
                    MyPort,
                    al_at(Upd_24, 0),
                    Peers,
                    al_at(Upd_24, 1),
                    al_at(Upd_24, 2),
                    PeerRmons,
                    NodeRmons
                );
            false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
        end;
        [down, DeadPid_14, _Reason_14] when is_pid(DeadPid_14) -> Victims_7 = find_names_for_pid(maps:keys(Names), Names, DeadPid_14, nil),
        Upd_25 = evict_names_loop(Victims_7, Names, Peers, DeadPid_14, RmonNames, NameRmons),
        reg_loop(
            MyNid,
            MyPort,
            al_at(Upd_25, 0),
            Peers,
            al_at(Upd_25, 1),
            al_at(Upd_25, 2),
            PeerRmons,
            NodeRmons
        );
        [':down', Ref_7, DeadPid_15, _Reason_15] when (is_number(Ref_7) andalso is_pid(DeadPid_15)) -> Nm_26 = al_map_get_or(RmonNames, Ref_7, ""),
        EvictNm_7 = (maps:is_key(Ref_7, RmonNames) andalso
            (al_map_get_or(NameRmons, Nm_26, nil) =:= Ref_7) andalso
            (al_map_get_or(Names, Nm_26, nil) =:= DeadPid_15)),
        RmonNames1_7 = case al_truthy(EvictNm_7) of
            true -> maps:remove(Ref_7, RmonNames);
            false -> RmonNames
        end,
        Names1_7 = case al_truthy(EvictNm_7) of
            true -> maps:remove(Nm_26, Names);
            false -> Names
        end,
        NameRmons1_7 = case al_truthy(EvictNm_7) of
            true -> maps:remove(Nm_26, NameRmons);
            false -> NameRmons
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
        reg_loop(MyNid, MyPort, Names1_7, Peers1_7, RmonNames1_7, NameRmons1_7, PeerRmons1_7, NodeRmons1_7);
        ['cmd-stop', ReplyTo_12] when is_pid(ReplyTo_12) -> demonitor_str_refs(maps:keys(NameRmons), NameRmons),
        demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
        reg_send(ReplyTo_12, [stopped, true]),
        stopped;
        _ -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
    end.

%% Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
% !caps: (!net !actors !try !dyn)
% -spec cluster_start(integer(), integer()) -> clusternode().
cluster_start(NodeId, Port) ->
    node_listen(NodeId, Port),
    Parent = self(),
    Rpid = spawn(fun() -> al_apply(fun() -> (Parent ! ['reg-ready', self()]),
    reg_loop(NodeId, Port, #{}, #{}, #{}, #{}, #{}, #{}) end, nil) end),
    receive
        ['reg-ready', P] -> make_clusternode(NodeId, Port, P)
    after 5000 ->
        error("cluster-start: registry startup timeout")
    end.

%% Return the registry coordinator actor pid of a running ClusterNode.
% -spec cluster_reg_pid(clusternode()) -> registrypid().
cluster_reg_pid(Cluster) ->
    clusternode_reg_pid(Cluster).

%% Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names.
% !caps: (!net !actors !dyn)
% -spec cluster_connect(clusternode(), integer(), string(), integer(), registrypid()) -> boolean().
cluster_connect(Cluster, PeerNodeId, Host, PeerPort, PeerRegPid) ->
    case (PeerNodeId =:= clusternode_node_id(Cluster)) of
        true -> nil;
        false ->
            node_connect(PeerNodeId, Host, PeerPort),
            send_wire(clusternode_reg_pid(Cluster), ['cmd-add-peer', self(), PeerNodeId, Host, PeerRegPid]),
            receive
                ['peer-connected', Ok] -> (not (Ok =:= nil orelse Ok =:= []))
            after 5000 ->
                nil
            end
    end.

%% Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
% !caps: (!actors !dyn)
% -spec cluster_register(clusternode(), string(), pid()) -> boolean().
cluster_register(Cluster, Name, TargetPid) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-register', self(), Name, TargetPid]),
    receive
        ['reg-ok', Ok] -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Look up the live pid (local or remote) registered under name across the cluster, or return nil.
% !caps: (!actors !dyn)
% -spec cluster_whereis(clusternode(), string()) -> pid() | nil.
cluster_whereis(Cluster, Name) ->
    send_wire(clusternode_reg_pid(Cluster), ['cmd-whereis', self(), Name]),
    receive
        ['whereis-reply', Res] -> case is_pid(Res) of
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
        ['unreg-ok', Ok] -> (not (Ok =:= nil orelse Ok =:= []))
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
%% Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
% local
% !caps: !io
% -spec tls_write_frame(acr_tls:tlsconnection(), string()) -> acr_tls:tlsconnection() | nil.
tls_write_frame(Conn, Payload) ->
    Plen = al_len(Payload),
    case (Plen > 4194304) of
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

%% Accept TLS 1.3 peer connections in a green actor loop and spawn a handler actor per tunnel.
%% Continues accepting after client handshake failures (e.g. bad pin) and exits cleanly on 'stop or closed lfd.
% local
% !caps: (!io !fs-ro !actors !try !dyn)
% -spec tls_accept_loop(integer(), string(), string(), fun((string()) -> string()), integer()) -> boolean().
tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, FastErrs) ->
    StopMsg = receive AlMsg_1 -> AlMsg_1 after 0 -> nil end,
    case ((is_list(StopMsg) andalso StopMsg =/= []) andalso (al_cdr(StopMsg) =:= stop)) of
        true -> true;
        false ->
            T0 = sys_time_ns(),
            Conn = acr_tls:acr_tls_accept(Lfd, CertDer, PrivSeed, 60000),
            case (not (Conn =:= nil orelse Conn =:= [])) of
                true ->
                    spawn(fun() -> al_apply(fun() -> tls_conn_loop(Conn, Handler, ["" | 0]) end, nil) end),
                    tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, 0);
                false ->
                    Stop2 = receive AlMsg_2 -> AlMsg_2 after 0 -> nil end,
                    Elapsed = al_wrap((sys_time_ns() - T0)),
                    case ((is_list(Stop2) andalso Stop2 =/= []) andalso (al_cdr(Stop2) =:= stop)) of
                        true -> true;
                        false -> case ((Elapsed < 5000000) andalso (FastErrs >= 8)) of
                            true -> nil;
                            false -> tls_accept_loop(
                                Lfd,
                                CertDer,
                                PrivSeed,
                                Handler,
                                case (Elapsed < 5000000) of
                                    true -> al_wrap((FastErrs + 1));
                                    false -> 0
                                end
                            )
                        end
                    end
            end
    end.

%% Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
%% handler maps each decrypted request payload string to its response payload string.
% !caps: (!io !fs-ro !actors !try !dyn)
% -spec cluster_tls_listen(integer(), string(), string(), fun((string()) -> string())) -> clustertlslistener().
cluster_tls_listen(Port, CertDer, PrivSeed, Handler) ->
    Pub = acr_tls:acr_tls_cert_pubkey(CertDer),
    case ((Pub =:= nil orelse Pub =:= []) orelse (not (al_len(Pub) =:= 32))) of
        true -> error("cluster-tls-listen: invalid Ed25519 certificate");
        false ->
            Lr = acr_net:acr_tcp_listen(Port),
            Lfd = al_car(Lr),
            ActualPort = al_cdr(Lr),
            Parent = self(),
            Spid = spawn(fun() -> al_apply(fun() -> (Parent ! ['tls-ready', ActualPort]),
    tls_accept_loop(Lfd, CertDer, PrivSeed, Handler, 0) end, nil) end),
            receive
                ['tls-ready', P] -> make_clustertlslistener(Lfd, P, CertDer, Pub, Spid)
            after 5000 ->
                acr_net:acr_tcp_close(Lfd),
                error("cluster-tls-listen: startup timeout")
            end
    end.

%% Return the bound TCP port of a running ClusterTlsListener.
% -spec cluster_tls_port(clustertlslistener()) -> integer().
cluster_tls_port(Listener) ->
    clustertlslistener_port(Listener).

%% Stop a running ClusterTlsListener by signaling its accept actor and closing its listening socket.
% !caps: (!io !actors)
% -spec cluster_tls_stop(clustertlslistener()) -> boolean().
cluster_tls_stop(Listener) ->
    (clustertlslistener_srv_pid(Listener) ! stop),
    acr_net:acr_tcp_close(clustertlslistener_lfd(Listener)).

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
%% Returns (cons updated-conn reply-str); nil is terminal and closes the socket cleanly on all errors/timeouts.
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

