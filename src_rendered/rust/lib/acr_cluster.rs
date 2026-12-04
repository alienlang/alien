// [Alien pure view (rust) | 37 fns, 3 structs | 29 effectful]
// effects: spawn=3
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_cluster {
    // export: clusternode, clustertlslistener, clusterregmsg, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

    use acr_net as net;

    use acr_tls as tls;

    /// Opaque actor handle stored in the cluster registry (the registry only monitors and returns it).
    pub type RegTargetPid = Pid<Symbol>;

    /// Serializable name->pid entry used during peer synchronization.
    pub type RegAlistEntry = (String, Vec<RegTargetPid>);

    /// Reply messages sent back to local cluster-* callers.
    pub type RegCallerReply = (Symbol, Vec<AlienVal<(bool, Option<RegTargetPid>, Vec<i64>)>>);

    /// Messages accepted by a cluster registry coordinator actor (local commands and peer gossip).
    #[derive(Debug, Clone, PartialEq)]
    pub enum ClusterRegMsg {
        RegCmdRegister(Pid<RegCallerReply>, String, RegTargetPid),
        RegCmdWhereis(Pid<RegCallerReply>, String),
        RegCmdUnregister(Pid<RegCallerReply>, String),
        RegCmdNodes(Pid<RegCallerReply>),
        RegCmdAddPeer(Pid<RegCallerReply>, i64, String, Pid<ClusterRegMsg>),
        RegCmdStop(Pid<RegCallerReply>),
        RegPeerHello(i64, String, i64, Pid<ClusterRegMsg>, Vec<RegAlistEntry>, Pid<RegCallerReply>),
        RegPeerHelloAck(i64, Pid<ClusterRegMsg>, Vec<RegAlistEntry>, Pid<RegCallerReply>),
        RegPeerReg(String, RegTargetPid),
        RegPeerUnreg(String, RegTargetPid),
    }

    /// Handle to a running local ACR cluster registry node.
    pub struct ClusterNode {
        pub node_id: i64,
        pub port: i64,
        pub reg_pid: Pid<ClusterRegMsg>,
    }

    pub fn make_clusternode(node_id: i64, port: i64, reg_pid: Pid<ClusterRegMsg>) -> ClusterNode {
        ClusterNode { node_id, port, reg_pid }
    }

    /// Handle to a running TLS 1.3 encrypted inter-node RPC listener.
    pub struct ClusterTlsListener {
        pub lfd: i64,
        pub port: i64,
        pub cert_der: String,
        pub pub_key: String,
        pub srv_pid: Pid<Symbol>,
    }

    pub fn make_clustertlslistener(lfd: i64, port: i64, cert_der: String, pub_key: String, srv_pid: Pid<Symbol>) -> ClusterTlsListener {
        ClusterTlsListener { lfd, port, cert_der, pub_key, srv_pid }
    }

    /// Frame read result pairing the updated TLS connection with payload and buffered tail bytes.
    pub type TlsReadChunk = (tls::Tlsconnection, (String, String));

    /// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
    /// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !actors
    fn __acr_rt_demonitor(ref_: i64) -> bool {
        let _s = self_();
        if al_truthy(pidp(_s)) {
            (ref_ >= 0)
        } else {
            None
        }
    }

    /// Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped.
    // !caps: !actors
    pub fn demonitor(ref_: i64) -> bool {
        __acr_rt_demonitor(ref_)
    }

    /// Convert a name->pid registry map into a serializable list of (list name pid) entries.
    // local
    fn names_to_alist_loop(ks: Vec<String>, names: HashMap<String, RegTargetPid>, acc: Vec<RegAlistEntry>) -> Vec<RegAlistEntry> {
        if ks.is_none() {
            acc
        } else {
            let k = head(ks);
            if names.contains_key(k) {
                names_to_alist_loop(tail(ks), names, cons(cons(k, cons(names.get(k), None)), acc))
            } else {
                names_to_alist_loop(tail(ks), names, acc)
            }
        }
    }

    /// Serialize all active registry name bindings for initial peer synchronization.
    // local
    fn names_to_alist(names: HashMap<String, RegTargetPid>) -> Vec<RegAlistEntry> {
        names_to_alist_loop(map_keys(names), names, None)
    }

    /// Broadcast a wire message to every connected peer registry actor in peers.
    // local
    // !caps: (!actors !try)
    fn broadcast_peers_loop<M>(ks: Vec<i64>, peers: HashMap<i64, Pid<M>>, msg: M) -> bool {
        if ks.is_none() {
            true
        } else {
            let nid = head(ks);
            if peers.contains_key(nid) {
                let pp = peers.get(nid);
                xa_try(
                    (|| {
                        send(pp, msg)
                    })
                );
            }
            broadcast_peers_loop(tail(ks), peers, msg)
        }
    }

    /// Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
    // local
    // !caps: (!actors !try)
    fn broadcast_peers<M>(peers: HashMap<i64, Pid<M>>, msg: M) -> bool {
        broadcast_peers_loop(map_keys(peers), peers, msg)
    }

    /// Demonitor every remote monitor ref stored in a string->ref map.
    // local
    // !caps: !actors
    fn demonitor_str_refs(ks: Vec<String>, m: HashMap<String, i64>) -> bool {
        if ks.is_none() {
            true
        } else {
            let k = head(ks);
            if m.contains_key(k) {
                demonitor(m.get(k));
            }
            demonitor_str_refs(tail(ks), m)
        }
    }

    /// Demonitor every remote monitor ref stored in an i64->ref map.
    // local
    // !caps: !actors
    fn demonitor_i64_refs(ks: Vec<i64>, m: HashMap<i64, i64>) -> bool {
        if ks.is_none() {
            true
        } else {
            let k = head(ks);
            if m.contains_key(k) {
                demonitor(m.get(k));
            }
            demonitor_i64_refs(tail(ks), m)
        }
    }

    /// Collect all registered names currently bound to target-pid.
    // local
    fn find_names_for_pid(ks: Vec<String>, names: HashMap<String, RegTargetPid>, target: RegTargetPid, acc: Vec<String>) -> Vec<String> {
        if ks.is_none() {
            acc
        } else {
            let k = head(ks);
            if (names.contains_key(k) && (names.get(k) == target)) {
                find_names_for_pid(tail(ks), names, target, cons(k, acc))
            } else {
                find_names_for_pid(tail(ks), names, target, acc)
            }
        }
    }

    /// Remove a list of names from names and broadcast peer-unreg notices for dead-pid.
    // local
    // !caps: (!actors !try)
    fn evict_names_loop(ks: Vec<String>, names: HashMap<String, RegTargetPid>, peers: HashMap<i64, Pid<ClusterRegMsg>>, dead_pid: RegTargetPid) -> HashMap<String, RegTargetPid> {
        if ks.is_none() {
            names
        } else {
            let k = head(ks);
            broadcast_peers(peers, acr_cluster::ClusterRegMsg::RegPeerUnreg(k, dead_pid));
            evict_names_loop(tail(ks), map_del(names, k), peers, dead_pid)
        }
    }

    /// Install a monitor on target-pid (local or remote) and update name/monitor tracking maps.
    /// Returns (vec names2 rmon-names2 name-rmons2).
    // local
    // !caps: (!actors !dyn)
    fn reg_bind_name(name: String, target: RegTargetPid, names: HashMap<String, RegTargetPid>, rmon_names: HashMap<i64, String>, name_rmons: HashMap<String, i64>) -> (HashMap<String, RegTargetPid>, HashMap<i64, String>, HashMap<String, i64>) {
        let had_old = name_rmons.contains_key(name);
        let old_ref = (if al_truthy(had_old) { name_rmons.get(name) } else { 0 });
        let _dm = (if al_truthy(had_old) { demonitor(old_ref) } else { None });
        let rmon_names1 = (if al_truthy(had_old) { map_del(rmon_names, old_ref) } else { rmon_names });
        let name_rmons1 = (if al_truthy(had_old) { map_del(name_rmons, name) } else { name_rmons });
        let mref = monitor(target);
        let names2 = map_put(names, name, target);
        if numberp(mref) {
            let r: i64 = al_wrap((mref + 0));
            vec![names2, map_put(rmon_names1, r, name), map_put(name_rmons1, name, r)]
        } else {
            vec![names2, rmon_names1, name_rmons1]
        }
    }

    /// Merge a synced (list (list name pid) ...) alist from a peer into local registry state.
    // local
    // !caps: (!actors !dyn)
    fn reg_merge_alist(entries: Vec<RegAlistEntry>, names: HashMap<String, RegTargetPid>, rmon_names: HashMap<i64, String>, name_rmons: HashMap<String, i64>) -> (HashMap<String, RegTargetPid>, HashMap<i64, String>, HashMap<String, i64>) {
        if entries.is_none() {
            vec![names, rmon_names, name_rmons]
        } else {
            let ent = head(entries);
            if (pairp(ent) && stringp(head(ent)) && pairp(tail(ent)) && al_truthy(pidp(head(tail(ent))))) {
                let nm = head(ent);
                let tp = head(tail(ent));
                let upd = reg_bind_name(nm, tp, names, rmon_names, name_rmons);
                reg_merge_alist(tail(entries), al_at(upd, 0), al_at(upd, 1), al_at(upd, 2))
            } else {
                reg_merge_alist(tail(entries), names, rmon_names, name_rmons)
            }
        }
    }

    /// Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
    /// Returns (vec peers2 peer-rmons2 node-rmons2).
    // local
    // !caps: (!actors !dyn)
    fn reg_track_peer(peer_nid: i64, peer_reg: Pid<ClusterRegMsg>, peers: HashMap<i64, Pid<ClusterRegMsg>>, peer_rmons: HashMap<i64, i64>, node_rmons: HashMap<i64, i64>) -> (HashMap<i64, Pid<ClusterRegMsg>>, HashMap<i64, i64>, HashMap<i64, i64>) {
        let had_old = node_rmons.contains_key(peer_nid);
        let old_ref = (if al_truthy(had_old) { node_rmons.get(peer_nid) } else { 0 });
        let _dm = (if al_truthy(had_old) { demonitor(old_ref) } else { None });
        let peer_rmons1 = (if al_truthy(had_old) { map_del(peer_rmons, old_ref) } else { peer_rmons });
        let node_rmons1 = (if al_truthy(had_old) { map_del(node_rmons, peer_nid) } else { node_rmons });
        let peers1 = map_put(peers, peer_nid, peer_reg);
        let mref = monitor(peer_reg);
        if numberp(mref) {
            let r: i64 = al_wrap((mref + 0));
            vec![peers1, map_put(peer_rmons1, r, peer_nid), map_put(node_rmons1, peer_nid, r)]
        } else {
            vec![peers1, peer_rmons1, node_rmons1]
        }
    }

    /// Erase the message-type parameter of a pid for storage in the heterogeneous named registry.
    /// The registry never sends user messages to registered pids; it only monitors and returns them.
    // local
    fn reg_erase_pid<M>(p: Pid<M>) -> RegTargetPid {
        nth(0, vec![p, sym("pid")])
    }

    /// Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
    // local
    // !caps: (!net !actors !try !dyn)
    fn reg_loop(my_nid: i64, my_port: i64, names: HashMap<String, RegTargetPid>, peers: HashMap<i64, Pid<ClusterRegMsg>>, rmon_names: HashMap<i64, String>, name_rmons: HashMap<String, i64>, peer_rmons: HashMap<i64, i64>, node_rmons: HashMap<i64, i64>) -> Symbol {
        let msg = recv();
        if pairp(msg) {
            let tag = head(msg);
            if al_eq(tag, sym("down")) {
                let dead_pid = nth(1, msg);
                let victims = if al_truthy(pidp(dead_pid)) {
                    find_names_for_pid(map_keys(names), names, dead_pid, None)
                } else {
                    None
                };
                let names2 = (if victims.is_none() { names } else { evict_names_loop(victims, names, peers, dead_pid) });
                reg_loop(my_nid, my_port, names2, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
            } else if al_eq(tag, sym(":down")) {
                let ref_ = nth(1, msg);
                let dead_pid = nth(2, msg);
                let is_name = (numberp(ref_) && rmon_names.contains_key(ref_));
                let nm = (if al_truthy(is_name) { rmon_names.get(ref_) } else { "" });
                let rmon_names1 = (if al_truthy(is_name) { map_del(rmon_names, ref_) } else { rmon_names });
                let evict_nm = if al_truthy(is_name) {
                    (names.contains_key(nm) && (names.get(nm) == dead_pid))
                } else {
                    None
                };
                let names1 = (if al_truthy(evict_nm) { map_del(names, nm) } else { names });
                let name_rmons1 = (if al_truthy(evict_nm) { map_del(name_rmons, nm) } else { name_rmons });
                let is_peer = (numberp(ref_) && peer_rmons.contains_key(ref_));
                let pnid = (if al_truthy(is_peer) { peer_rmons.get(ref_) } else { -1 });
                let peer_rmons1 = (if al_truthy(is_peer) { map_del(peer_rmons, ref_) } else { peer_rmons });
                let peers1 = if (al_truthy(is_peer) && peers.contains_key(pnid) && (peers.get(pnid) == dead_pid)) {
                    map_del(peers, pnid)
                } else {
                    peers
                };
                let node_rmons1 = if (al_truthy(is_peer) && node_rmons.contains_key(pnid) && (node_rmons.get(pnid) == ref_)) {
                    map_del(node_rmons, pnid)
                } else {
                    node_rmons
                };
                reg_loop(my_nid, my_port, names1, peers1, rmon_names1, name_rmons1, peer_rmons1, node_rmons1)
            } else {
                reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
            }
        } else if al_truthy(clusterregmsg_p(msg)) {
            match msg {
                acr_cluster::ClusterRegMsg::RegCmdRegister(reply_to, nm, tp) => {
                    let upd = reg_bind_name(nm, tp, names, rmon_names, name_rmons);
                    let names2 = al_at(upd, 0);
                    let rmon_names2 = al_at(upd, 1);
                    let name_rmons2 = al_at(upd, 2);
                    broadcast_peers(peers, acr_cluster::ClusterRegMsg::RegPeerReg(nm, tp));
                    send(reply_to, vec![sym("reg-ok"), true]);
                    reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegCmdWhereis(reply_to, nm) => {
                    let res = (if names.contains_key(nm) { names.get(nm) } else { None });
                    send(reply_to, vec![sym("whereis-reply"), res]);
                    reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegCmdUnregister(reply_to, nm) => {
                    let had = names.contains_key(nm);
                    let old_pid = (if al_truthy(had) { names.get(nm) } else { self_() });
                    let had_r = name_rmons.contains_key(nm);
                    let old_ref = (if al_truthy(had_r) { name_rmons.get(nm) } else { 0 });
                    let _dm = (if al_truthy(had_r) { demonitor(old_ref) } else { None });
                    let names2 = (if al_truthy(had) { map_del(names, nm) } else { names });
                    let rmon_names2 = (if al_truthy(had_r) { map_del(rmon_names, old_ref) } else { rmon_names });
                    let name_rmons2 = (if al_truthy(had_r) { map_del(name_rmons, nm) } else { name_rmons });
                    if al_truthy(had) {
                        broadcast_peers(peers, acr_cluster::ClusterRegMsg::RegPeerUnreg(nm, old_pid));
                    }
                    send(reply_to, vec![sym("unreg-ok"), had]);
                    reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegCmdNodes(reply_to) => {
                    send(reply_to, vec![sym("nodes-reply"), cons(my_nid, map_keys(peers))]);
                    reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegCmdAddPeer(reply_to, peer_nid, peer_host, peer_reg) => {
                    let pupd = reg_track_peer(peer_nid, peer_reg, peers, peer_rmons, node_rmons);
                    let peers2 = al_at(pupd, 0);
                    let peer_rmons2 = al_at(pupd, 1);
                    let node_rmons2 = al_at(pupd, 2);
                    xa_try(
                        (|| {
                            send(
                                peer_reg,
                                acr_cluster::ClusterRegMsg::RegPeerHello(
                                    my_nid,
                                    peer_host,
                                    my_port,
                                    self_(),
                                    names_to_alist(names),
                                    reply_to
                                )
                            )
                        })
                    );
                    reg_loop(my_nid, my_port, names, peers2, rmon_names, name_rmons, peer_rmons2, node_rmons2)
                }
                acr_cluster::ClusterRegMsg::RegPeerHello(from_nid, from_host, from_port, from_reg, from_alist, waiter) => {
                    let _conn = if ((!peers.contains_key(from_nid)) && stringp(from_host) && numberp(from_port) && (from_port > 0)) {
                        xa_try(
                            (|| {
                                node_connect(from_nid, from_host, from_port)
                            })
                        )
                    } else {
                        None
                    };
                    let pupd = reg_track_peer(from_nid, from_reg, peers, peer_rmons, node_rmons);
                    let peers2 = al_at(pupd, 0);
                    let peer_rmons2 = al_at(pupd, 1);
                    let node_rmons2 = al_at(pupd, 2);
                    let mupd = reg_merge_alist(from_alist, names, rmon_names, name_rmons);
                    let names2 = al_at(mupd, 0);
                    let rmon_names2 = al_at(mupd, 1);
                    let name_rmons2 = al_at(mupd, 2);
                    xa_try(
                        (|| {
                            send(
                                from_reg,
                                acr_cluster::ClusterRegMsg::RegPeerHelloAck(my_nid, self_(), names_to_alist(names), waiter)
                            )
                        })
                    );
                    reg_loop(my_nid, my_port, names2, peers2, rmon_names2, name_rmons2, peer_rmons2, node_rmons2)
                }
                acr_cluster::ClusterRegMsg::RegPeerHelloAck(_from_nid, _from_reg, from_alist, waiter) => {
                    let mupd = reg_merge_alist(from_alist, names, rmon_names, name_rmons);
                    let names2 = al_at(mupd, 0);
                    let rmon_names2 = al_at(mupd, 1);
                    let name_rmons2 = al_at(mupd, 2);
                    if al_truthy(pidp(waiter)) {
                        send(waiter, vec![sym("peer-connected"), true]);
                    }
                    reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegPeerReg(nm, tp) => {
                    let upd = reg_bind_name(nm, tp, names, rmon_names, name_rmons);
                    reg_loop(my_nid, my_port, al_at(upd, 0), peers, al_at(upd, 1), al_at(upd, 2), peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegPeerUnreg(nm, tp) => {
                    let matches = (names.contains_key(nm) && (names.get(nm) == tp));
                    let had_r = (if al_truthy(matches) { name_rmons.contains_key(nm) } else { None });
                    let old_ref = (if al_truthy(had_r) { name_rmons.get(nm) } else { 0 });
                    let _dm = (if al_truthy(had_r) { demonitor(old_ref) } else { None });
                    let names2 = (if al_truthy(matches) { map_del(names, nm) } else { names });
                    let rmon_names2 = (if al_truthy(had_r) { map_del(rmon_names, old_ref) } else { rmon_names });
                    let name_rmons2 = (if al_truthy(had_r) { map_del(name_rmons, nm) } else { name_rmons });
                    reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
                }
                acr_cluster::ClusterRegMsg::RegCmdStop(reply_to) => {
                    demonitor_str_refs(map_keys(name_rmons), name_rmons);
                    demonitor_i64_refs(map_keys(node_rmons), node_rmons);
                    send(reply_to, vec![sym("stopped"), true]);
                    sym("stopped")
                }
            }
        } else {
            reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
        }
    }

    /// Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
    // !caps: (!net !actors !try !dyn)
    pub fn cluster_start(node_id: i64, port: i64) -> ClusterNode {
        node_listen(node_id, port);
        let parent = self_();
        let rpid = spawn(
            (|| {
                send(parent, vec![sym("reg-ready"), self_()]);
                reg_loop(node_id, port, Map::new(), Map::new(), Map::new(), Map::new(), Map::new(), Map::new())
            }),
            None
        );
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                panic!("{}", "cluster-start: registry startup timeout");
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("reg-ready")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let p = head(tail(__xar_m));
                    make_clusternode(node_id, port, p)
                } else {
                    None
                }
            }
        }
    }

    /// Return the registry coordinator actor pid of a running ClusterNode.
    pub fn cluster_reg_pid(cluster: ClusterNode) -> Pid<ClusterRegMsg> {
        clusternode_reg_pid(cluster)
    }

    /// Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names.
    // !caps: (!net !actors !dyn)
    pub fn cluster_connect(cluster: ClusterNode, peer_node_id: i64, host: String, peer_port: i64, peer_reg_pid: Pid<ClusterRegMsg>) -> bool {
        node_connect(peer_node_id, host, peer_port);
        send(
            clusternode_reg_pid(cluster),
            acr_cluster::ClusterRegMsg::RegCmdAddPeer(self_(), peer_node_id, host, peer_reg_pid)
        );
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("peer-connected")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let ok = head(tail(__xar_m));
                    (!ok.is_none())
                } else {
                    None
                }
            }
        }
    }

    /// Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
    // !caps: (!actors !dyn)
    pub fn cluster_register<M>(cluster: ClusterNode, name: String, target_pid: Pid<M>) -> bool {
        send(
            clusternode_reg_pid(cluster),
            acr_cluster::ClusterRegMsg::RegCmdRegister(self_(), name, reg_erase_pid(target_pid))
        );
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("reg-ok")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let ok = head(tail(__xar_m));
                    (!ok.is_none())
                } else {
                    None
                }
            }
        }
    }

    /// Look up the live pid (local or remote) registered under name across the cluster, or return nil.
    // !caps: (!actors !dyn)
    pub fn cluster_whereis<M>(cluster: ClusterNode, name: String) -> Option<Pid<M>> {
        send(clusternode_reg_pid(cluster), acr_cluster::ClusterRegMsg::RegCmdWhereis(self_(), name));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("whereis-reply")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let res = head(tail(__xar_m));
                    if al_truthy(pidp(res)) {
                        res
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Remove name from the cluster registry and propagate unregistration to connected peers.
    // !caps: (!actors !dyn)
    pub fn cluster_unregister(cluster: ClusterNode, name: String) -> bool {
        send(clusternode_reg_pid(cluster), acr_cluster::ClusterRegMsg::RegCmdUnregister(self_(), name));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("unreg-ok")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let ok = head(tail(__xar_m));
                    (!ok.is_none())
                } else {
                    None
                }
            }
        }
    }

    /// Return the list of currently connected live cluster node IDs (including this node).
    // !caps: (!actors !dyn)
    pub fn cluster_nodes(cluster: ClusterNode) -> Vec<i64> {
        send(clusternode_reg_pid(cluster), acr_cluster::ClusterRegMsg::RegCmdNodes(self_()));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                vec![clusternode_node_id(cluster)]
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("nodes-reply")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let ns = head(tail(__xar_m));
                    ns
                } else {
                    None
                }
            }
        }
    }

    /// Cleanly stop the local cluster registry actor and cancel its active remote monitors.
    // !caps: (!actors !dyn)
    pub fn cluster_stop(cluster: ClusterNode) -> bool {
        send(clusternode_reg_pid(cluster), acr_cluster::ClusterRegMsg::RegCmdStop(self_()));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (head(__xar_m) == sym("stopped")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                    let ok = head(tail(__xar_m));
                    (!ok.is_none())
                } else {
                    None
                }
            }
        }
    }

    /// Encode an unsigned 32-bit frame length in big-endian byte order.
    // local
    fn tls_encode_u32_be(n: i64) -> String {
        concat(bytes_byte(((n >> 24) & 255)), bytes_byte(((n >> 16) & 255)), bytes_byte(((n >> 8) & 255)), bytes_byte((n & 255)))
    }

    /// Decode a 4-byte big-endian unsigned integer from the front of s.
    // local
    fn tls_decode_u32_be(s: String) -> i64 {
        (al_wrap((al_at(s, 0) << 24)) | (al_wrap((al_at(s, 1) << 16)) | (al_wrap((al_at(s, 2) << 8)) | al_at(s, 3))))
    }

    /// Gather decrypted records in reverse order, then join once. Keep only the final record's suffix
    /// as the next frame's buffer. Bound consecutive empty records, which do not advance the frame.
    // local
    // !caps: !io
    fn tls_read_chunks(conn: tls::Tlsconnection, want: i64, timeout_ms: i64, parts: Vec<String>, empty_left: i64) -> Option<TlsReadChunk> {
        let rd = tls::acr_tls_read(conn, timeout_ms);
        if rd.is_none() {
            None
        } else if al_eq(tail(rd), sym("eof")) {
            None
        } else {
            let chunk: String = tail(rd);
            let n = chunk.len();
            let next = head(rd);
            if (n == 0) {
                if (empty_left == 0) {
                    None
                } else {
                    tls_read_chunks(next, want, timeout_ms, parts, al_wrap((empty_left - 1)))
                }
            } else if (n < want) {
                tls_read_chunks(next, al_wrap((want - n)), timeout_ms, cons(chunk, parts), 16)
            } else {
                let piece = if (want == n) {
                    chunk
                } else {
                    (&chunk[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                let rest = if (want == n) {
                    ""
                } else {
                    (&chunk[want..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                let payload = (if parts.is_none() { piece } else { bytes_concat(reverse(cons(piece, parts))) });
                cons(next, cons(payload, rest))
            }
        }
    }

    /// Consume an already-buffered frame without joining or copying bytes beyond its end.
    // local
    // !caps: !io
    fn tls_read_exact(conn: tls::Tlsconnection, want: i64, timeout_ms: i64, acc: String) -> Option<TlsReadChunk> {
        let n = acc.len();
        if (want == n) {
            cons(conn, cons(acc, ""))
        } else if (want == 0) {
            cons(conn, cons("", acc))
        } else if (want < n) {
            cons(
                conn,
                cons(
                    (&acc[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&acc[want..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )
            )
        } else {
            tls_read_chunks(conn, al_wrap((want - n)), timeout_ms, (if (n == 0) { None } else { vec![acc] }), 16)
        }
    }

    /// Read one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
    /// Caller retains ownership of conn on nil and must close it.
    // local
    // !caps: !io
    fn tls_read_frame(conn: tls::Tlsconnection, timeout_ms: i64, buf: String) -> Option<TlsReadChunk> {
        let hdr = tls_read_exact(conn, 4, timeout_ms, buf);
        if hdr.is_none() {
            None
        } else {
            let conn1 = head(hdr);
            let hlen_str = head(tail(hdr));
            let rest1 = tail(tail(hdr));
            let plen = tls_decode_u32_be(hlen_str);
            if ((plen < 0) || (plen > 4194304)) {
                None
            } else {
                tls_read_exact(conn1, plen, timeout_ms, rest1)
            }
        }
    }

    /// Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
    /// Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
    // local
    // !caps: !io
    fn tls_write_frame(conn: tls::Tlsconnection, payload: String) -> Option<tls::Tlsconnection> {
        let plen = payload.len();
        if (plen > 4194304) {
            tls::acr_tls_close(conn);
            None
        } else {
            tls::acr_tls_write(conn, concat(tls_encode_u32_be(plen), payload))
        }
    }

    /// Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
    /// Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
    // local
    // !caps: (!io !try !dyn)
    fn tls_conn_loop(conn: tls::Tlsconnection, handler: impl Fn(String) -> String, buf: String) -> bool {
        let fr = tls_read_frame(conn, 30000, buf);
        if fr.is_none() {
            tls::acr_tls_close(conn)
        } else {
            let conn1 = head(fr);
            let req = head(tail(fr));
            let rest = tail(tail(fr));
            let hr = xa_try(
                (|| {
                    handler(req)
                })
            );
            if (!(vecp(hr) && al_eq(al_at(hr, 0), sym("ok")) && stringp(al_at(hr, 1)))) {
                tls::acr_tls_close(conn1);
                None
            } else {
                let resp: String = al_at(hr, 1);
                let conn2 = tls_write_frame(conn1, resp);
                if conn2.is_none() {
                    None
                } else {
                    tls_conn_loop(conn2, handler, rest)
                }
            }
        }
    }

    /// Accept TLS 1.3 peer connections in a green actor loop and spawn a handler actor per tunnel.
    /// Continues accepting after client handshake failures (e.g. bad pin) and exits cleanly on 'stop or closed lfd.
    // local
    // !caps: (!io !fs-ro !actors !try !dyn)
    fn tls_accept_loop(lfd: i64, cert_der: String, priv_seed: String, handler: impl Fn(String) -> String, fast_errs: i64) -> bool {
        let stop_msg = recv_timeout(0);
        if (pairp(stop_msg) && al_eq(tail(stop_msg), sym("stop"))) {
            true
        } else {
            let t0 = sys_time_ns();
            let conn = tls::acr_tls_accept(lfd, cert_der, priv_seed, 60000);
            if (!conn.is_none()) {
                spawn(
                    (|| {
                        tls_conn_loop(conn, handler, "")
                    }),
                    None
                );
                tls_accept_loop(lfd, cert_der, priv_seed, handler, 0)
            } else {
                let stop2 = recv_timeout(0);
                let elapsed = al_wrap((sys_time_ns() - t0));
                if (pairp(stop2) && al_eq(tail(stop2), sym("stop"))) {
                    true
                } else if ((elapsed < 5000000) && (fast_errs >= 8)) {
                    None
                } else {
                    tls_accept_loop(lfd, cert_der, priv_seed, handler, (if (elapsed < 5000000) { al_wrap((fast_errs + 1)) } else { 0 }))
                }
            }
        }
    }

    /// Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
    /// handler maps each decrypted request payload string to its response payload string.
    // !caps: (!io !fs-ro !actors !try !dyn)
    pub fn cluster_tls_listen(port: i64, cert_der: String, priv_seed: String, handler: impl Fn(String) -> String) -> ClusterTlsListener {
        let pub_ = tls::acr_tls_cert_pubkey(cert_der);
        if (pub_.is_none() || (!(pub_.len() == 32))) {
            panic!("{}", "cluster-tls-listen: invalid Ed25519 certificate");
        } else {
            let lr = net::acr_tcp_listen(port);
            let lfd = head(lr);
            let actual_port = tail(lr);
            let parent = self_();
            let spid = spawn(
                (|| {
                    send(parent, vec![sym("tls-ready"), actual_port]);
                    tls_accept_loop(lfd, cert_der, priv_seed, handler, 0)
                }),
                None
            );
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    net::acr_tcp_close(lfd);
                    panic!("{}", "cluster-tls-listen: startup timeout");
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("tls-ready")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                        let p = head(tail(__xar_m));
                        make_clustertlslistener(lfd, p, cert_der, pub_, spid)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Return the bound TCP port of a running ClusterTlsListener.
    pub fn cluster_tls_port(listener: ClusterTlsListener) -> i64 {
        clustertlslistener_port(listener)
    }

    /// Stop a running ClusterTlsListener by signaling its accept actor and closing its listening socket.
    // !caps: (!io !actors)
    pub fn cluster_tls_stop(listener: ClusterTlsListener) -> bool {
        send(clustertlslistener_srv_pid(listener), sym("stop"));
        net::acr_tcp_close(clustertlslistener_lfd(listener))
    }

    /// Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
    /// Rejects any non-32-byte pin or mismatched server certificate key.
    // !caps: (!io !fs-ro)
    pub fn cluster_tls_connect_pinned(host: String, port: i64, expected_pub: String, timeout_ms: i64) -> Option<tls::Tlsconnection> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            tls::acr_tls_connect_pinned(host, port, expected_pub, timeout_ms)
        }
    }

    /// Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
    /// Returns (cons updated-conn reply-str); nil is terminal and closes the socket cleanly on all errors/timeouts.
    // !caps: !io
    pub fn cluster_tls_send(conn: tls::Tlsconnection, payload: String, timeout_ms: i64) -> P {
        let result = {
            let conn1 = tls_write_frame(conn, payload);
            if conn1.is_none() {
                None
            } else {
                let fr = tls_read_frame(conn1, timeout_ms, "");
                if fr.is_none() {
                    tls::acr_tls_close(conn1);
                    None
                } else {
                    cons(head(fr), head(tail(fr)))
                }
            }
        };
        debug_assert!(al_truthy(pair(tls::tlsconnection, str)));
        result
    }

    /// Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket.
    // !caps: !io
    pub fn cluster_tls_close(conn: tls::Tlsconnection) -> bool {
        tls::acr_tls_close(conn)
    }

}

