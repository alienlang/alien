% [Alien pure view (erlang) | 36 fns, 2 structs | 29 effectful]
% effects: spawn=3
-module(acr_cluster).
-export([demonitor_2/1, cluster_start/2, cluster_reg_pid/1, cluster_connect/5, cluster_register/3, cluster_whereis/2, cluster_unregister/2, cluster_nodes/1, cluster_stop/1, cluster_tls_listen/4, cluster_tls_port/1, cluster_tls_stop/1, cluster_tls_connect_pinned/4, cluster_tls_send/3, cluster_tls_close/1]).

%% Handle to a running local ACR cluster registry node.
-record(clusternode, {node_id, port, reg_pid}).

%% Handle to a running TLS 1.3 encrypted inter-node RPC listener.
-record(clustertlslistener, {lfd, port, cert_der, pub_key, srv_pid}).

%% Frame read result pairing the updated TLS connection with payload and buffered tail bytes.
%% -type tlsreadchunk() :: {acr_tls:tlsconnection(), {string(), string()}}.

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
% -spec names_to_alist_loop(list(string()), #{string() => pid()}, list({string(), list(pid())})) -> list({string(), list(pid())}).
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
% -spec names_to_alist(#{string() => pid()}) -> list({string(), list(pid())}).
names_to_alist(Names) ->
    names_to_alist_loop(maps:keys(Names), Names, nil).

%% Broadcast a wire message to every connected peer registry actor in peers.
% local
% !caps: (!actors !try)
% -spec broadcast_peers_loop(list(integer()), #{integer() => pid()}, M) -> boolean().
broadcast_peers_loop(Ks, Peers, Msg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Nid = al_car(Ks),
            case maps:is_key(Nid, Peers) of
                true ->
                    Pp = maps:get(Nid, Peers, nil),
                    al_try(fun() -> (Pp ! Msg) end);
                false -> nil
            end,
            broadcast_peers_loop(al_cdr(Ks), Peers, Msg)
    end.

%% Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
% local
% !caps: (!actors !try)
% -spec broadcast_peers(#{integer() => pid()}, M) -> boolean().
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
% -spec find_names_for_pid(list(string()), #{string() => pid()}, pid(), list(string())) -> list(string()).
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

%% Remove a list of names from names and broadcast peer-unreg notices for dead-pid.
% local
% !caps: (!actors !try)
% -spec evict_names_loop(list(string()), #{string() => pid()}, #{integer() => pid()}, pid()) -> #{string() => pid()}.
evict_names_loop(Ks, Names, Peers, DeadPid) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Names;
        false ->
            K = al_car(Ks),
            broadcast_peers(Peers, ['peer-unreg', K, DeadPid]),
            evict_names_loop(al_cdr(Ks), maps:remove(K, Names), Peers, DeadPid)
    end.

%% Install a monitor on target-pid (local or remote) and update name/monitor tracking maps.
%% Returns (vec names2 rmon-names2 name-rmons2).
% local
% !caps: (!actors !dyn)
% -spec reg_bind_name(string(), pid(), #{string() => pid()}, #{integer() => string()}, #{string() => integer()}) -> {#{string() => pid()}, #{integer() => string()}, #{string() => integer()}}.
reg_bind_name(Name, Target, Names, RmonNames, NameRmons) ->
    HadOld = maps:is_key(Name, NameRmons),
    OldRef = case al_truthy(HadOld) of
        true -> maps:get(Name, NameRmons, nil);
        false -> 0
    end,
    _Dm = case al_truthy(HadOld) of
        true -> erlang:demonitor(OldRef);
        false -> nil
    end,
    RmonNames1 = case al_truthy(HadOld) of
        true -> maps:remove(OldRef, RmonNames);
        false -> RmonNames
    end,
    NameRmons1 = case al_truthy(HadOld) of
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
    end.

%% Merge a synced (list (list name pid) ...) alist from a peer into local registry state.
% local
% !caps: (!actors !dyn)
% -spec reg_merge_alist(list({string(), list(pid())}), #{string() => pid()}, #{integer() => string()}, #{string() => integer()}) -> {#{string() => pid()}, #{integer() => string()}, #{string() => integer()}}.
reg_merge_alist(Entries, Names, RmonNames, NameRmons) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> al_vec([Names, RmonNames, NameRmons]);
        false ->
            Ent = al_car(Entries),
            case ((is_list(Ent) andalso Ent =/= []) andalso
                is_list(al_car(Ent)) andalso
                al_pairp(al_cdr(Ent)) andalso
                is_pid(al_car(al_cdr(Ent)))) of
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
% -spec reg_track_peer(integer(), pid(), #{integer() => pid()}, #{integer() => integer()}, #{integer() => integer()}) -> {#{integer() => pid()}, #{integer() => integer()}, #{integer() => integer()}}.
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

%% Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
% local
% !caps: (!net !actors !try !dyn)
% -spec reg_loop(integer(), integer(), #{string() => pid()}, #{integer() => pid()}, #{integer() => string()}, #{string() => integer()}, #{integer() => integer()}, #{integer() => integer()}) -> atom().
reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (not (is_list(Msg) andalso Msg =/= [])) of
        true -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons);
        false ->
            Tag = al_car(Msg),
            case (Tag =:= 'cmd-register') of
                true -> ReplyTo = al_nth(1, Msg),
                Nm = al_nth(2, Msg),
                Tp = al_nth(3, Msg),
                Upd = reg_bind_name(Nm, Tp, Names, RmonNames, NameRmons),
                Names2 = al_at(Upd, 0),
                RmonNames2 = al_at(Upd, 1),
                NameRmons2 = al_at(Upd, 2),
                broadcast_peers(Peers, ['peer-reg', Nm, Tp]),
                (ReplyTo ! ['reg-ok', true]),
                reg_loop(MyNid, MyPort, Names2, Peers, RmonNames2, NameRmons2, PeerRmons, NodeRmons);
                false -> case (Tag =:= 'cmd-whereis') of
                    true -> ReplyTo_1 = al_nth(1, Msg),
                    Nm_1 = al_nth(2, Msg),
                    Res = case maps:is_key(Nm_1, Names) of
                        true -> maps:get(Nm_1, Names, nil);
                        false -> nil
                    end,
                    (ReplyTo_1 ! ['whereis-reply', Res]),
                    reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons);
                    false -> case (Tag =:= 'cmd-unregister') of
                        true -> ReplyTo_2 = al_nth(1, Msg),
                        Nm_2 = al_nth(2, Msg),
                        Had = maps:is_key(Nm_2, Names),
                        OldPid = case al_truthy(Had) of
                            true -> maps:get(Nm_2, Names, nil);
                            false -> self()
                        end,
                        HadR = maps:is_key(Nm_2, NameRmons),
                        OldRef = case al_truthy(HadR) of
                            true -> maps:get(Nm_2, NameRmons, nil);
                            false -> 0
                        end,
                        _Dm = case al_truthy(HadR) of
                            true -> erlang:demonitor(OldRef);
                            false -> nil
                        end,
                        Names2_1 = case al_truthy(Had) of
                            true -> maps:remove(Nm_2, Names);
                            false -> Names
                        end,
                        RmonNames2_1 = case al_truthy(HadR) of
                            true -> maps:remove(OldRef, RmonNames);
                            false -> RmonNames
                        end,
                        NameRmons2_1 = case al_truthy(HadR) of
                            true -> maps:remove(Nm_2, NameRmons);
                            false -> NameRmons
                        end,
                        case al_truthy(Had) of
                            true -> broadcast_peers(Peers, ['peer-unreg', Nm_2, OldPid]);
                            false -> nil
                        end,
                        (ReplyTo_2 ! ['unreg-ok', Had]),
                        reg_loop(MyNid, MyPort, Names2_1, Peers, RmonNames2_1, NameRmons2_1, PeerRmons, NodeRmons);
                        false -> case (Tag =:= 'cmd-nodes') of
                            true -> ReplyTo_3 = al_nth(1, Msg),
                            (ReplyTo_3 ! ['nodes-reply', al_cons(MyNid, maps:keys(Peers))]),
                            reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons);
                            false -> case (Tag =:= 'cmd-add-peer') of
                                true -> ReplyTo_4 = al_nth(1, Msg),
                                PeerNid = al_nth(2, Msg),
                                PeerHost = al_nth(3, Msg),
                                PeerReg = al_nth(4, Msg),
                                Pupd = reg_track_peer(PeerNid, PeerReg, Peers, PeerRmons, NodeRmons),
                                Peers2 = al_at(Pupd, 0),
                                PeerRmons2 = al_at(Pupd, 1),
                                NodeRmons2 = al_at(Pupd, 2),
                                al_try(fun() -> (PeerReg ! ['peer-hello', MyNid, PeerHost, MyPort, self(), names_to_alist(Names), ReplyTo_4]) end),
                                reg_loop(MyNid, MyPort, Names, Peers2, RmonNames, NameRmons, PeerRmons2, NodeRmons2);
                                false -> case (Tag =:= 'peer-hello') of
                                    true -> FromNid = al_nth(1, Msg),
                                    FromHost = al_nth(2, Msg),
                                    FromPort = al_nth(3, Msg),
                                    FromReg = al_nth(4, Msg),
                                    FromAlist = al_nth(5, Msg),
                                    Waiter = al_nth(6, Msg),
                                    _Conn = case ((not maps:is_key(FromNid, Peers)) andalso
                                        is_list(FromHost) andalso
                                        is_number(FromPort) andalso
                                        (FromPort > 0)) of
                                        true -> al_try(fun() -> node_connect(FromNid, FromHost, FromPort) end);
                                        false -> nil
                                    end,
                                    Pupd_1 = reg_track_peer(FromNid, FromReg, Peers, PeerRmons, NodeRmons),
                                    Peers2_1 = al_at(Pupd_1, 0),
                                    PeerRmons2_1 = al_at(Pupd_1, 1),
                                    NodeRmons2_1 = al_at(Pupd_1, 2),
                                    Mupd = reg_merge_alist(FromAlist, Names, RmonNames, NameRmons),
                                    Names2_2 = al_at(Mupd, 0),
                                    RmonNames2_2 = al_at(Mupd, 1),
                                    NameRmons2_2 = al_at(Mupd, 2),
                                    al_try(fun() -> (FromReg ! ['peer-hello-ack', MyNid, self(), names_to_alist(Names), Waiter]) end),
                                    reg_loop(MyNid, MyPort, Names2_2, Peers2_1, RmonNames2_2, NameRmons2_2, PeerRmons2_1, NodeRmons2_1);
                                    false -> case (Tag =:= 'peer-hello-ack') of
                                        true -> FromAlist_1 = al_nth(3, Msg),
                                        Waiter_1 = al_nth(4, Msg),
                                        Mupd_1 = reg_merge_alist(FromAlist_1, Names, RmonNames, NameRmons),
                                        Names2_3 = al_at(Mupd_1, 0),
                                        RmonNames2_3 = al_at(Mupd_1, 1),
                                        NameRmons2_3 = al_at(Mupd_1, 2),
                                        case is_pid(Waiter_1) of
                                            true -> (Waiter_1 ! ['peer-connected', true]);
                                            false -> nil
                                        end,
                                        reg_loop(MyNid, MyPort, Names2_3, Peers, RmonNames2_3, NameRmons2_3, PeerRmons, NodeRmons);
                                        false -> case (Tag =:= 'peer-reg') of
                                            true -> Nm_3 = al_nth(1, Msg),
                                            Tp_1 = al_nth(2, Msg),
                                            Upd_1 = reg_bind_name(Nm_3, Tp_1, Names, RmonNames, NameRmons),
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
                                            false -> case (Tag =:= 'peer-unreg') of
                                                true -> Nm_4 = al_nth(1, Msg),
                                                Tp_2 = al_nth(2, Msg),
                                                Matches = (maps:is_key(Nm_4, Names) andalso (maps:get(Nm_4, Names, nil) =:= Tp_2)),
                                                HadR_1 = case al_truthy(Matches) of true -> maps:is_key(Nm_4, NameRmons); false -> nil end,
                                                OldRef_1 = case al_truthy(HadR_1) of
                                                    true -> maps:get(Nm_4, NameRmons, nil);
                                                    false -> 0
                                                end,
                                                _Dm_1 = case al_truthy(HadR_1) of
                                                    true -> erlang:demonitor(OldRef_1);
                                                    false -> nil
                                                end,
                                                Names2_4 = case al_truthy(Matches) of
                                                    true -> maps:remove(Nm_4, Names);
                                                    false -> Names
                                                end,
                                                RmonNames2_4 = case al_truthy(HadR_1) of
                                                    true -> maps:remove(OldRef_1, RmonNames);
                                                    false -> RmonNames
                                                end,
                                                NameRmons2_4 = case al_truthy(HadR_1) of
                                                    true -> maps:remove(Nm_4, NameRmons);
                                                    false -> NameRmons
                                                end,
                                                reg_loop(MyNid, MyPort, Names2_4, Peers, RmonNames2_4, NameRmons2_4, PeerRmons, NodeRmons);
                                                false -> case (Tag =:= down) of
                                                    true -> DeadPid = al_nth(1, Msg),
                                                    Victims = case is_pid(DeadPid) of
                                                        true -> find_names_for_pid(maps:keys(Names), Names, DeadPid, nil);
                                                        false -> nil
                                                    end,
                                                    Names2_5 = case (Victims =:= nil orelse Victims =:= []) of
                                                        true -> Names;
                                                        false -> evict_names_loop(Victims, Names, Peers, DeadPid)
                                                    end,
                                                    reg_loop(MyNid, MyPort, Names2_5, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons);
                                                    false -> case (Tag =:= ':down') of
                                                        true -> Ref = al_nth(1, Msg),
                                                        DeadPid_1 = al_nth(2, Msg),
                                                        IsName = (is_number(Ref) andalso maps:is_key(Ref, RmonNames)),
                                                        Nm_5 = case al_truthy(IsName) of
                                                            true -> maps:get(Ref, RmonNames, nil);
                                                            false -> ""
                                                        end,
                                                        RmonNames1 = case al_truthy(IsName) of
                                                            true -> maps:remove(Ref, RmonNames);
                                                            false -> RmonNames
                                                        end,
                                                        EvictNm = case al_truthy(IsName) of
                                                            true ->
                                                                (maps:is_key(Nm_5, Names) andalso (maps:get(Nm_5, Names, nil) =:= DeadPid_1));
                                                            false -> nil
                                                        end,
                                                        Names1 = case al_truthy(EvictNm) of
                                                            true -> maps:remove(Nm_5, Names);
                                                            false -> Names
                                                        end,
                                                        NameRmons1 = case al_truthy(EvictNm) of
                                                            true -> maps:remove(Nm_5, NameRmons);
                                                            false -> NameRmons
                                                        end,
                                                        IsPeer = (is_number(Ref) andalso maps:is_key(Ref, PeerRmons)),
                                                        Pnid = case al_truthy(IsPeer) of
                                                            true -> maps:get(Ref, PeerRmons, nil);
                                                            false -> -1
                                                        end,
                                                        PeerRmons1 = case al_truthy(IsPeer) of
                                                            true -> maps:remove(Ref, PeerRmons);
                                                            false -> PeerRmons
                                                        end,
                                                        Peers1 = case (al_truthy(IsPeer) andalso
                                                            maps:is_key(Pnid, Peers) andalso
                                                            (maps:get(Pnid, Peers, nil) =:= DeadPid_1)) of
                                                            true -> maps:remove(Pnid, Peers);
                                                            false -> Peers
                                                        end,
                                                        NodeRmons1 = case (al_truthy(IsPeer) andalso
                                                            maps:is_key(Pnid, NodeRmons) andalso
                                                            (maps:get(Pnid, NodeRmons, nil) =:= Ref)) of
                                                            true -> maps:remove(Pnid, NodeRmons);
                                                            false -> NodeRmons
                                                        end,
                                                        reg_loop(MyNid, MyPort, Names1, Peers1, RmonNames1, NameRmons1, PeerRmons1, NodeRmons1);
                                                        false -> case (Tag =:= 'cmd-stop') of
                                                            true -> ReplyTo_5 = al_nth(1, Msg),
                                                            demonitor_str_refs(maps:keys(NameRmons), NameRmons),
                                                            demonitor_i64_refs(maps:keys(NodeRmons), NodeRmons),
                                                            (ReplyTo_5 ! [stopped, true]),
                                                            stopped;
                                                            false -> reg_loop(MyNid, MyPort, Names, Peers, RmonNames, NameRmons, PeerRmons, NodeRmons)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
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
% -spec cluster_reg_pid(clusternode()) -> pid().
cluster_reg_pid(Cluster) ->
    clusternode_reg_pid(Cluster).

%% Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names.
% !caps: (!net !actors !dyn)
% -spec cluster_connect(clusternode(), integer(), string(), integer(), pid()) -> boolean().
cluster_connect(Cluster, PeerNodeId, Host, PeerPort, PeerRegPid) ->
    node_connect(PeerNodeId, Host, PeerPort),
    (clusternode_reg_pid(Cluster) ! ['cmd-add-peer', self(), PeerNodeId, Host, PeerRegPid]),
    receive
        ['peer-connected', Ok] -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
% !caps: (!actors !dyn)
% -spec cluster_register(clusternode(), string(), pid()) -> boolean().
cluster_register(Cluster, Name, TargetPid) ->
    (clusternode_reg_pid(Cluster) ! ['cmd-register', self(), Name, TargetPid]),
    receive
        ['reg-ok', Ok] -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Look up the live pid (local or remote) registered under name across the cluster, or return nil.
% !caps: (!actors !dyn)
% -spec cluster_whereis(clusternode(), string()) -> pid() | nil.
cluster_whereis(Cluster, Name) ->
    (clusternode_reg_pid(Cluster) ! ['cmd-whereis', self(), Name]),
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
    (clusternode_reg_pid(Cluster) ! ['cmd-unregister', self(), Name]),
    receive
        ['unreg-ok', Ok] -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Return the list of currently connected live cluster node IDs (including this node).
% !caps: (!actors !dyn)
% -spec cluster_nodes(clusternode()) -> list(integer()).
cluster_nodes(Cluster) ->
    (clusternode_reg_pid(Cluster) ! ['cmd-nodes', self()]),
    receive
        ['nodes-reply', Ns] -> Ns
    after 5000 ->
        [clusternode_node_id(Cluster)]
    end.

%% Cleanly stop the local cluster registry actor and cancel its active remote monitors.
% !caps: (!actors !dyn)
% -spec cluster_stop(clusternode()) -> boolean().
cluster_stop(Cluster) ->
    (clusternode_reg_pid(Cluster) ! ['cmd-stop', self()]),
    receive
        [stopped, Ok] -> (not (Ok =:= nil orelse Ok =:= []))
    after 5000 ->
        nil
    end.

%% Encode an unsigned 32-bit frame length in big-endian byte order.
% local
% -spec tls_encode_u32_be(integer()) -> string().
tls_encode_u32_be(N) ->
    (bytes_byte(((N bsr 24) band 255)) ++ bytes_byte(((N bsr 16) band 255)) ++ bytes_byte(((N bsr 8) band 255)) ++ bytes_byte((N band 255))).

%% Decode a 4-byte big-endian unsigned integer from the front of s.
% local
% -spec tls_decode_u32_be(string()) -> integer().
tls_decode_u32_be(S) ->
    (al_wrap((al_at(S, 0) bsl 24)) bor (al_wrap((al_at(S, 1) bsl 16)) bor (al_wrap((al_at(S, 2) bsl 8)) bor al_at(S, 3)))).

%% Gather decrypted records in reverse order, then join once. Keep only the final record's suffix
%% as the next frame's buffer. Bound consecutive empty records, which do not advance the frame.
% local
% !caps: !io
% -spec tls_read_chunks(acr_tls:tlsconnection(), integer(), integer(), list(string()), integer()) -> tlsreadchunk() | nil.
tls_read_chunks(Conn, Want, TimeoutMs, Parts, EmptyLeft) ->
    Rd = acr_tls:acr_tls_read(Conn, TimeoutMs),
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
                    false -> tls_read_chunks(Next, Want, TimeoutMs, Parts, al_wrap((EmptyLeft - 1)))
                end;
                false -> case (N < Want) of
                    true -> tls_read_chunks(Next, al_wrap((Want - N)), TimeoutMs, al_cons(Chunk, Parts), 16);
                    false -> Piece = case (Want =:= N) of
                        true -> Chunk;
                        false -> al_sub(Chunk, 0, Want)
                    end,
                    Rest = case (Want =:= N) of
                        true -> "";
                        false -> al_sub(Chunk, Want, N)
                    end,
                    Payload = case (Parts =:= nil orelse Parts =:= []) of
                        true -> Piece;
                        false -> bytes_concat(lists:reverse(al_cons(Piece, Parts)))
                    end,
                    [Next | al_cons(Payload, Rest)]
                end
            end
        end
    end.

%% Consume an already-buffered frame without joining or copying bytes beyond its end.
% local
% !caps: !io
% -spec tls_read_exact(acr_tls:tlsconnection(), integer(), integer(), string()) -> tlsreadchunk() | nil.
tls_read_exact(Conn, Want, TimeoutMs, Acc) ->
    N = al_len(Acc),
    case (Want =:= N) of
        true -> [Conn | al_cons(Acc, "")];
        false -> case (Want =:= 0) of
            true -> [Conn | al_cons("", Acc)];
            false -> case (Want < N) of
                true -> [Conn | al_cons(al_sub(Acc, 0, Want), al_sub(Acc, Want, N))];
                false -> tls_read_chunks(
                    Conn,
                    al_wrap((Want - N)),
                    TimeoutMs,
                    case (N =:= 0) of
                        true -> nil;
                        false -> [Acc]
                    end,
                    16
                )
            end
        end
    end.

%% Read one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
%% Caller retains ownership of conn on nil and must close it.
% local
% !caps: !io
% -spec tls_read_frame(acr_tls:tlsconnection(), integer(), string()) -> tlsreadchunk() | nil.
tls_read_frame(Conn, TimeoutMs, Buf) ->
    Hdr = tls_read_exact(Conn, 4, TimeoutMs, Buf),
    case (Hdr =:= nil orelse Hdr =:= []) of
        true -> nil;
        false ->
            Conn1 = al_car(Hdr),
            HlenStr = al_car(al_cdr(Hdr)),
            Rest1 = al_cdr(al_cdr(Hdr)),
            Plen = tls_decode_u32_be(HlenStr),
            case ((Plen < 0) orelse (Plen > 4194304)) of
                true -> nil;
                false -> tls_read_exact(Conn1, Plen, TimeoutMs, Rest1)
            end
    end.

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
        false -> acr_tls:acr_tls_write(Conn, (tls_encode_u32_be(Plen) ++ Payload))
    end.

%% Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
%% Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
% local
% !caps: (!io !try !dyn)
% -spec tls_conn_loop(acr_tls:tlsconnection(), fun((string()) -> string()), string()) -> boolean().
tls_conn_loop(Conn, Handler, Buf) ->
    Fr = tls_read_frame(Conn, 30000, Buf),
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
                    spawn(fun() -> al_apply(fun() -> tls_conn_loop(Conn, Handler, "") end, nil) end),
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
                Fr = tls_read_frame(Conn1, TimeoutMs, ""),
                case (Fr =:= nil orelse Fr =:= []) of
                    true ->
                        acr_tls:acr_tls_close(Conn1),
                        nil;
                    false -> al_cons(al_car(Fr), al_car(al_cdr(Fr)))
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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

