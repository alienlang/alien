// [Alien pure view (rust) | 48 fns, 2 structs | 38 effectful]
// effects: spawn=4
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_cluster {
    // export: clusternode, clustertlslistener, registrypid, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

    use acr_net as net;

    use acr_tls as tls;

    /// Opaque handles in registry snapshots are monitored, not sent service messages.
    pub type ServicePid = Pid<Symbol>;

    /// Wire snapshots carry rows of the form (name target-pid).
    pub type NameSnapshot = Vec<(String, Vec<ServicePid>)>;

    /// Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
    /// Embedded handles are erased on the wire and recovered at the receiving boundary.
    pub type RegistryPid = Pid<Vec<AlienVal<(Symbol, String, i64, ServicePid, NameSnapshot)>>>;

    /// Handle to a running local ACR cluster registry node.
    pub struct ClusterNode {
        pub node_id: i64,
        pub port: i64,
        pub reg_pid: RegistryPid,
    }

    pub fn make_clusternode(node_id: i64, port: i64, reg_pid: RegistryPid) -> ClusterNode {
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

    /// Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix.
    pub type TlsCursor = (String, i64);

    /// Frame read result pairing updated TLS state and payload with the next record cursor.
    pub type TlsReadChunk = (tls::Tlsconnection, (String, TlsCursor));

    /// Keep bindings, the remote-monitor indexes, and the set of local watchers together.
    pub type RegistryNames = (HashMap<String, ServicePid>, HashMap<i64, String>, HashMap<String, i64>, HashMap<String, bool>);

    /// Hold the expected registry and its optional acknowledged name snapshot until commit.
    pub type PendingPeer = (i64, RegistryPid, bool, NameSnapshot);

    /// Create an attempt that has not yet received an ACK, even if its eventual snapshot is empty.
    // local
    fn pending_peer(nid: i64, reg: RegistryPid) -> PendingPeer {
        vec![nid, reg, None, None]
    }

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
    fn names_to_alist_loop(ks: Vec<String>, names: HashMap<String, ServicePid>, acc: NameSnapshot) -> NameSnapshot {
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
    fn names_to_alist(names: HashMap<String, ServicePid>) -> NameSnapshot {
        names_to_alist_loop(map_keys(names), names, None)
    }

    /// Preserve the existing heterogeneous wire lists at the gradual mailbox boundary.
    // local
    // !caps: (!actors !dyn)
    fn send_wire<M, N>(p: Pid<M>, msg: N) -> bool {
        let wire = (if (0 == 1) { sym("wire") } else { msg });
        send(p, wire);
        true
    }

    /// Keep a failed asynchronous reply or gossip send from taking down the registry.
    // local
    // !caps: (!actors !try !dyn)
    fn reg_send<M, N>(p: Pid<M>, msg: N) -> bool {
        let res = xa_try(
            (|| {
                send_wire(p, msg)
            })
        );
        al_eq(al_at(res, 0), sym("ok"))
    }

    /// Broadcast a wire message to every connected peer registry actor in peers.
    // local
    // !caps: (!actors !try !dyn)
    fn broadcast_peers_loop<M>(ks: Vec<i64>, peers: HashMap<i64, RegistryPid>, msg: M) -> bool {
        if ks.is_none() {
            true
        } else {
            let nid = head(ks);
            if peers.contains_key(nid) {
                reg_send(peers.get(nid), msg);
            }
            broadcast_peers_loop(tail(ks), peers, msg)
        }
    }

    /// Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
    // local
    // !caps: (!actors !try !dyn)
    fn broadcast_peers<M>(peers: HashMap<i64, RegistryPid>, msg: M) -> bool {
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

    /// Pre-listen PIDs use node 0 as a local alias, but exit notices use the current node ID.
    // local
    fn local_watch_key(p: ServicePid, nid: i64) -> String {
        let key = format_sexp(p);
        if al_truthy(string_eq_at(key, 0, "#<pid:0.")) {
            concat("#<pid:", nid.to_string(), (&key[7..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            key
        }
    }

    /// Collect bindings for the exited local actor, including its pre-listen aliases.
    // local
    fn find_names_for_pid(ks: Vec<String>, names: HashMap<String, ServicePid>, nid: i64, target_key: String, acc: Vec<String>) -> Vec<String> {
        if ks.is_none() {
            acc
        } else {
            let k = head(ks);
            if (local_watch_key(names.get(k), nid) == target_key) {
                find_names_for_pid(tail(ks), names, nid, target_key, cons(k, acc))
            } else {
                find_names_for_pid(tail(ks), names, nid, target_key, acc)
            }
        }
    }

    /// Remove a binding and retire both sides of its remote-monitor index together.
    // local
    // !caps: !actors
    fn reg_unbind_name(name: String, state: RegistryNames) -> RegistryNames {
        let names = map_del(al_at(state, 0), name);
        let rmon_names = al_at(state, 1);
        let name_rmons = al_at(state, 2);
        let ref_ = al_map_get_or(name_rmons, name, 0);
        if (ref_ == 0) {
            vec![names, rmon_names, name_rmons, al_at(state, 3)]
        } else {
            demonitor(ref_);
            vec![names, map_del(rmon_names, ref_), map_del(name_rmons, name), al_at(state, 3)]
        }
    }

    /// Retire all bindings for an exited local actor, including any monitor index entries.
    // local
    // !caps: (!actors !try !dyn)
    fn evict_names_loop(ks: Vec<String>, state: RegistryNames, peers: HashMap<i64, RegistryPid>) -> RegistryNames {
        if ks.is_none() {
            state
        } else {
            let k = head(ks);
            broadcast_peers(peers, vec![sym("peer-unreg"), k, (al_at(state, 0)).get(k)]);
            evict_names_loop(tail(ks), reg_unbind_name(k, state), peers)
        }
    }

    /// Rearm remote monitors across reconnects, but reuse local watchers until their actors exit.
    // local
    // !caps: (!actors !dyn)
    fn reg_bind_name(name: String, target: ServicePid, nid: i64, state: RegistryNames) -> RegistryNames {
        let rmon_names = al_at(state, 1);
        let name_rmons = al_at(state, 2);
        let local_watchers = al_at(state, 3);
        let old_ref = al_map_get_or(name_rmons, name, 0);
        let _dm = (if (old_ref > 0) { demonitor(old_ref) } else { None });
        let rmon_names1 = (if (old_ref > 0) { map_del(rmon_names, old_ref) } else { rmon_names });
        let name_rmons1 = (if (old_ref > 0) { map_del(name_rmons, name) } else { name_rmons });
        let names1 = map_put(al_at(state, 0), name, target);
        let key = local_watch_key(target, nid);
        if local_watchers.contains_key(key) {
            vec![names1, rmon_names1, name_rmons1, local_watchers]
        } else {
            let mref = monitor(target);
            if numberp(mref) {
                let r: i64 = al_wrap((mref + 0));
                vec![names1, map_put(rmon_names1, r, name), map_put(name_rmons1, name, r), local_watchers]
            } else {
                vec![names1, rmon_names1, name_rmons1, map_put(local_watchers, key, true)]
            }
        }
    }

    /// Merge the peer's snapshot through the same monitor bookkeeping as a local bind.
    // local
    // !caps: (!actors !dyn)
    fn reg_merge_alist(entries: NameSnapshot, nid: i64, state: RegistryNames) -> RegistryNames {
        if (!pairp(entries)) {
            state
        } else {
            let ent = head(entries);
            if (pairp(ent) &&
                stringp(head(ent)) &&
                pairp(tail(ent)) &&
                al_truthy(pidp(head(tail(ent)))) &&
                tail(tail(ent)).is_none()) {
                reg_merge_alist(tail(entries), nid, reg_bind_name(head(ent), head(tail(ent)), nid, state))
            } else {
                reg_merge_alist(tail(entries), nid, state)
            }
        }
    }

    /// Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
    /// Returns (vec peers2 peer-rmons2 node-rmons2).
    // local
    // !caps: (!actors !dyn)
    fn reg_track_peer(peer_nid: i64, peer_reg: RegistryPid, peers: HashMap<i64, RegistryPid>, peer_rmons: HashMap<i64, i64>, node_rmons: HashMap<i64, i64>) -> (HashMap<i64, RegistryPid>, HashMap<i64, i64>, HashMap<i64, i64>) {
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

    /// Bound dynamic wire integers before passing them to fixnum operations.
    // local
    // !caps: !dyn
    fn wire_id_ok<A>(field: A, min_val: i64, max_val: i64) -> bool {
        let n = (if (0 == 1) { sym("wire") } else { field });
        (numberp(n) && ((n >= min_val) && (n <= max_val)))
    }

    /// Alien exposes no PID node accessor; the canonical #<pid:N.A> prefix gives the exact node.
    // local
    fn pid_on_node<M>(p: Pid<M>, nid: i64) -> bool {
        string_eq_at(format_sexp(p), 0, concat("#<pid:", nid.to_string(), "."))
    }

    /// Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
    // local
    // !caps: (!net !actors !try !dyn)
    fn reg_loop(my_nid: i64, my_port: i64, state: RegistryNames, peers: HashMap<i64, RegistryPid>, peer_rmons: HashMap<i64, i64>, node_rmons: HashMap<i64, i64>, pending: HashMap<String, PendingPeer>) -> Symbol {
        let names = al_at(state, 0);
        let __xar_m = recv();
        if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-register")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && tail(tail(tail(tail(__xar_m)))).is_none())))) &&
            (|reply_to, nm, tp| (al_truthy(pidp(reply_to)) && stringp(nm) && al_truthy(pidp(tp))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))))) {
            let reply_to = head(tail(__xar_m));
            let nm = head(tail(tail(__xar_m)));
            let tp = head(tail(tail(tail(__xar_m))));
            let upd = reg_bind_name(nm, tp, my_nid, state);
            broadcast_peers(peers, vec![sym("peer-reg"), nm, tp]);
            reg_send(reply_to, vec![sym("reg-ok"), true]);
            reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-whereis")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
            (|reply_to, nm| (al_truthy(pidp(reply_to)) && stringp(nm)))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
            let reply_to = head(tail(__xar_m));
            let nm = head(tail(tail(__xar_m)));
            let res = al_map_get_or(names, nm, None);
            reg_send(reply_to, vec![sym("whereis-reply"), res]);
            reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-unregister")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
            (|reply_to, nm| (al_truthy(pidp(reply_to)) && stringp(nm)))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
            let reply_to = head(tail(__xar_m));
            let nm = head(tail(tail(__xar_m)));
            let old_pid = al_map_get_or(names, nm, None);
            let upd = reg_unbind_name(nm, state);
            if al_truthy(pidp(old_pid)) {
                broadcast_peers(peers, vec![sym("peer-unreg"), nm, old_pid]);
            }
            reg_send(reply_to, vec![sym("unreg-ok"), pidp(old_pid)]);
            reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-nodes")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
            (|reply_to| al_truthy(pidp(reply_to)))(head(tail(__xar_m)))) {
            let reply_to = head(tail(__xar_m));
            reg_send(reply_to, vec![sym("nodes-reply"), cons(my_nid, map_keys(peers))]);
            reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-add-peer")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && (is_pair(tail(tail(tail(tail(__xar_m))))) && tail(tail(tail(tail(tail(__xar_m))))).is_none()))))) &&
            (|waiter, peer_nid, peer_host, peer_reg| (al_truthy(pidp(waiter)) && al_truthy(pid_on_node(waiter, my_nid))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))), head(tail(tail(tail(tail(__xar_m))))))) {
            let waiter = head(tail(__xar_m));
            let peer_nid = head(tail(tail(__xar_m)));
            let peer_host = head(tail(tail(tail(__xar_m))));
            let peer_reg = head(tail(tail(tail(tail(__xar_m)))));
            if (al_truthy(wire_id_ok(peer_nid, 1, 4294967294)) &&
                (!(peer_nid == my_nid)) &&
                stringp(peer_host) &&
                al_truthy(pidp(peer_reg)) &&
                (!(peer_reg == self_())) &&
                al_truthy(pid_on_node(peer_reg, peer_nid)) &&
                al_truthy(reg_send(peer_reg, vec![sym("peer-hello"), my_nid, peer_host, my_port, self_(), names_to_alist(names), waiter]))) {
                reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, map_put(pending, format_sexp(waiter), pending_peer(peer_nid, peer_reg)))
            } else {
                reg_send(waiter, vec![sym("peer-connected"), None]);
                reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
            }
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-cancel-peer")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
            (|waiter| (al_truthy(pidp(waiter)) && al_truthy(pid_on_node(waiter, my_nid))))(head(tail(__xar_m)))) {
            let waiter = head(tail(__xar_m));
            reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, map_del(pending, format_sexp(waiter)))
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-confirm-peer")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
            (|waiter| (al_truthy(pidp(waiter)) && al_truthy(pid_on_node(waiter, my_nid))))(head(tail(__xar_m)))) {
            let waiter = head(tail(__xar_m));
            let key = format_sexp(waiter);
            let attempt = al_map_get_or(pending, key, None);
            if (vecp(attempt) && al_truthy(al_at(attempt, 2))) {
                let pupd = reg_track_peer(al_at(attempt, 0), al_at(attempt, 1), peers, peer_rmons, node_rmons);
                let mupd = reg_merge_alist(al_at(attempt, 3), my_nid, state);
                reg_loop(my_nid, my_port, mupd, al_at(pupd, 0), al_at(pupd, 1), al_at(pupd, 2), map_del(pending, key))
            } else {
                reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
            }
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("peer-hello")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && (is_pair(tail(tail(tail(tail(__xar_m))))) && (is_pair(tail(tail(tail(tail(tail(__xar_m)))))) && (is_pair(tail(tail(tail(tail(tail(tail(__xar_m))))))) && tail(tail(tail(tail(tail(tail(tail(__xar_m))))))).is_none()))))))) &&
            (|from_nid, from_host, from_port, from_reg, from_alist, waiter| (al_truthy(wire_id_ok(from_nid, 1, 4294967294)) &&
                (!(from_nid == my_nid)) &&
                stringp(from_host) &&
                al_truthy(wire_id_ok(from_port, 0, 65535)) &&
                al_truthy(pidp(from_reg)) &&
                al_truthy(pid_on_node(from_reg, from_nid)) &&
                (pairp(from_alist) || from_alist.is_none()) &&
                al_truthy(pidp(waiter)) &&
                al_truthy(pid_on_node(waiter, from_nid))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))), head(tail(tail(tail(tail(__xar_m))))), head(tail(tail(tail(tail(tail(__xar_m)))))), head(tail(tail(tail(tail(tail(tail(__xar_m))))))))) {
            let from_nid = head(tail(__xar_m));
            let from_host = head(tail(tail(__xar_m)));
            let from_port = head(tail(tail(tail(__xar_m))));
            let from_reg = head(tail(tail(tail(tail(__xar_m)))));
            let from_alist = head(tail(tail(tail(tail(tail(__xar_m))))));
            let waiter = head(tail(tail(tail(tail(tail(tail(__xar_m)))))));
            if ((!peers.contains_key(from_nid)) && (from_port > 0)) {
                xa_try(
                    (|| {
                        node_connect(from_nid, from_host, from_port)
                    })
                );
            }
            if al_truthy(reg_send(from_reg, vec![sym("peer-hello-ack"), my_nid, self_(), names_to_alist(names), waiter])) {
                let pupd = reg_track_peer(from_nid, from_reg, peers, peer_rmons, node_rmons);
                let mupd = reg_merge_alist(from_alist, my_nid, state);
                reg_loop(my_nid, my_port, mupd, al_at(pupd, 0), al_at(pupd, 1), al_at(pupd, 2), pending)
            } else {
                reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
            }
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("peer-hello-ack")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && (is_pair(tail(tail(tail(tail(__xar_m))))) && tail(tail(tail(tail(tail(__xar_m))))).is_none()))))) &&
            (|from_nid, from_reg, from_alist, waiter| (al_truthy(wire_id_ok(from_nid, 1, 4294967294)) &&
                al_truthy(pidp(from_reg)) &&
                (pairp(from_alist) || from_alist.is_none()) &&
                al_truthy(pidp(waiter))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))), head(tail(tail(tail(tail(__xar_m))))))) {
            let from_nid = head(tail(__xar_m));
            let from_reg = head(tail(tail(__xar_m)));
            let from_alist = head(tail(tail(tail(__xar_m))));
            let waiter = head(tail(tail(tail(tail(__xar_m)))));
            let key = format_sexp(waiter);
            let attempt = al_map_get_or(pending, key, None);
            if (vecp(attempt) &&
                (!(al_truthy(al_at(attempt, 2)))) &&
                (from_nid == al_at(attempt, 0)) &&
                (from_reg == al_at(attempt, 1)) &&
                al_truthy(reg_send(waiter, vec![sym("peer-connected"), true]))) {
                reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, map_put(pending, key, vec![from_nid, from_reg, true, from_alist]))
            } else {
                reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
            }
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("peer-reg")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
            (|nm, tp| (stringp(nm) && al_truthy(pidp(tp))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
            let nm = head(tail(__xar_m));
            let tp = head(tail(tail(__xar_m)));
            reg_loop(my_nid, my_port, reg_bind_name(nm, tp, my_nid, state), peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("peer-unreg")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
            (|nm, tp| (stringp(nm) && al_truthy(pidp(tp))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
            let nm = head(tail(__xar_m));
            let tp = head(tail(tail(__xar_m)));
            reg_loop(my_nid, my_port, (if (al_map_get_or(names, nm, None) == tp) { reg_unbind_name(nm, state) } else { state }), peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
            (|dead_pid, _reason| al_truthy(pidp(dead_pid)))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
            let dead_pid = head(tail(__xar_m));
            let _reason = head(tail(tail(__xar_m)));
            let key = local_watch_key(dead_pid, my_nid);
            let victims = find_names_for_pid(map_keys(names), names, my_nid, key, None);
            let retired = vec![names, al_at(state, 1), al_at(state, 2), map_del(al_at(state, 3), key)];
            let upd = evict_names_loop(victims, retired, peers);
            reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym(":down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && tail(tail(tail(tail(__xar_m)))).is_none())))) &&
            (|ref_, dead_pid, _reason| (numberp(ref_) && al_truthy(pidp(dead_pid))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))))) {
            let ref_ = head(tail(__xar_m));
            let dead_pid = head(tail(tail(__xar_m)));
            let _reason = head(tail(tail(tail(__xar_m))));
            let rmon_names = al_at(state, 1);
            let name_rmons = al_at(state, 2);
            let nm = al_map_get_or(rmon_names, ref_, "");
            let evict_nm = (
                rmon_names.contains_key(ref_) &&
                ((al_map_get_or(name_rmons, nm, None) == ref_) && (al_map_get_or(names, nm, None) == dead_pid))
            );
            let rmon_names1 = (if al_truthy(evict_nm) { map_del(rmon_names, ref_) } else { rmon_names });
            let names1 = (if al_truthy(evict_nm) { map_del(names, nm) } else { names });
            let name_rmons1 = (if al_truthy(evict_nm) { map_del(name_rmons, nm) } else { name_rmons });
            let pnid = al_map_get_or(peer_rmons, ref_, -1);
            let evict_peer = (
                (pnid >= 0) &&
                (
                    (al_map_get_or(node_rmons, pnid, None) == ref_) &&
                    (al_map_get_or(peers, pnid, None) == dead_pid)
                )
            );
            let peer_rmons1 = (if al_truthy(evict_peer) { map_del(peer_rmons, ref_) } else { peer_rmons });
            let peers1 = (if al_truthy(evict_peer) { map_del(peers, pnid) } else { peers });
            let node_rmons1 = (if al_truthy(evict_peer) { map_del(node_rmons, pnid) } else { node_rmons });
            reg_loop(my_nid, my_port, vec![names1, rmon_names1, name_rmons1, al_at(state, 3)], peers1, peer_rmons1, node_rmons1, pending)
        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("cmd-stop")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
            (|reply_to| al_truthy(pidp(reply_to)))(head(tail(__xar_m)))) {
            let reply_to = head(tail(__xar_m));
            demonitor_str_refs(map_keys(al_at(state, 2)), al_at(state, 2));
            demonitor_i64_refs(map_keys(node_rmons), node_rmons);
            reg_send(reply_to, vec![sym("stopped"), true]);
            sym("stopped")
        } else {
            reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        }
    }

    /// Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
    // !caps: (!net !actors !try !dyn)
    pub fn cluster_start(node_id: i64, port: i64) -> ClusterNode {
        node_listen(node_id, port);
        let names: HashMap<String, ServicePid> = Map::new();
        let rmon_names: HashMap<i64, String> = Map::new();
        let name_rmons: HashMap<String, i64> = Map::new();
        let local_watchers: HashMap<String, bool> = Map::new();
        let parent = self_();
        let rpid = spawn(
            (|| {
                send(parent, vec![sym("reg-ready"), self_()]);
                reg_loop(node_id, port, vec![names, rmon_names, name_rmons, local_watchers], Map::new(), Map::new(), Map::new(), Map::new())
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
    pub fn cluster_reg_pid(cluster: ClusterNode) -> RegistryPid {
        clusternode_reg_pid(cluster)
    }

    /// A private wire waiter bounds ACK delivery and isolates responses from later attempts.
    // local
    // !caps: (!actors !dyn)
    fn await_peer<M>(caller: Pid<M>) -> bool {
        let ok = {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("peer-connected")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                        let success = head(tail(__xar_m));
                        (!success.is_none())
                    } else {
                        None
                    }
                }
            }
        };
        send_wire(caller, vec![sym("connect-result"), self_(), ok])
    }

    /// Connect a remote registry, publishing it only after its matching handshake ack.
    // !caps: (!net !actors !dyn)
    pub fn cluster_connect(cluster: ClusterNode, peer_node_id: i64, host: String, peer_port: i64, peer_reg_pid: RegistryPid) -> bool {
        let reg = clusternode_reg_pid(cluster);
        if ((peer_node_id < 1) ||
            (peer_node_id > 4294967294) ||
            (peer_node_id == clusternode_node_id(cluster)) ||
            (peer_reg_pid == reg) ||
            (!(al_truthy(pid_on_node(peer_reg_pid, peer_node_id))))) {
            None
        } else {
            let _dial = node_connect(peer_node_id, host, peer_port);
            let caller = self_();
            let waiter = spawn(
                (|| {
                    await_peer(caller)
                }),
                None
            );
            let _request = send_wire(reg, vec![sym("cmd-add-peer"), waiter, peer_node_id, host, peer_reg_pid]);
            let ok = {
                let __xar_msg = recv_timeout(6000); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("connect-result")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|attempt, success| (attempt == waiter))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                            let attempt = head(tail(__xar_m));
                            let success = head(tail(tail(__xar_m)));
                            (!success.is_none())
                        } else {
                            None
                        }
                    }
                }
            };
            send_wire(reg, vec![(if al_truthy(ok) { sym("cmd-confirm-peer") } else { sym("cmd-cancel-peer") }), waiter]);
            ok
        }
    }

    /// Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
    // !caps: (!actors !dyn)
    pub fn cluster_register<M>(cluster: ClusterNode, name: String, target_pid: Pid<M>) -> bool {
        send_wire(clusternode_reg_pid(cluster), vec![sym("cmd-register"), self_(), name, target_pid]);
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
        send_wire(clusternode_reg_pid(cluster), vec![sym("cmd-whereis"), self_(), name]);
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
        send_wire(clusternode_reg_pid(cluster), vec![sym("cmd-unregister"), self_(), name]);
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
        send_wire(clusternode_reg_pid(cluster), vec![sym("cmd-nodes"), self_()]);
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
        send_wire(clusternode_reg_pid(cluster), vec![sym("cmd-stop"), self_()]);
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

    /// Reverse the low four bytes for big-endian frame lengths using one word read or write.
    // local
    fn tls_swap_u32(n: i64) -> i64 {
        (al_wrap(((n & 255) << 24)) | (al_wrap(((n & 65280) << 8)) | (((n >> 8) & 65280) | (n >> 24))))
    }

    /// Share one monotonic budget across the header and all payload fragments.
    // local
    // !caps: !io
    fn tls_frame_deadline(timeout_ms: i64) -> i64 {
        if (timeout_ms <= 0) {
            timeout_ms
        } else {
            al_wrap((sys_time_ns() + al_wrap(((if (timeout_ms > 86400000) { 86400000 } else { timeout_ms }) * 1000000))))
        }
    }

    /// Round positive remaining time up for TLS reads, preserving poll and unlimited modes.
    // local
    // !caps: !io
    fn tls_frame_ms_left(deadline: i64) -> i64 {
        if (deadline <= 0) {
            deadline
        } else {
            let left = al_wrap((deadline - sys_time_ns()));
            if (left <= 0) {
                0
            } else {
                al_wrap((al_wrap(al_div(al_wrap((left - 1)), 1000000)) + 1))
            }
        }
    }

    /// Read one application record without restarting the frame's timeout budget.
    // local
    // !caps: !io
    fn tls_read_before<R>(conn: tls::Tlsconnection, deadline: i64) -> P {
        let result = {
            let ms = tls_frame_ms_left(deadline);
            if ((deadline > 0) && (ms == 0)) {
                None
            } else {
                tls::acr_tls_read(conn, ms)
            }
        };
        debug_assert!(al_truthy(pair(tls::tlsconnection, r)));
        result
    }

    /// Keep the last decrypted record only if it contains unread bytes.
    // local
    fn tls_cursor(buf: String, off: i64, n: i64) -> TlsCursor {
        if (off == n) {
            cons("", 0)
        } else {
            cons(buf, off)
        }
    }

    /// Gather decrypted records in reverse order, then join once. Bound consecutive empty records,
    /// which do not advance the frame.
    // local
    // !caps: !io
    fn tls_read_chunks(conn: tls::Tlsconnection, want: i64, deadline: i64, parts: Vec<String>, empty_left: i64) -> Option<TlsReadChunk> {
        let rd = tls_read_before(conn, deadline);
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
                    tls_read_chunks(next, want, deadline, parts, al_wrap((empty_left - 1)))
                }
            } else if (n < want) {
                tls_read_chunks(next, al_wrap((want - n)), deadline, cons(chunk, parts), 16)
            } else {
                let piece = if (want == n) {
                    chunk
                } else {
                    (&chunk[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                let payload = (if parts.is_none() { piece } else { bytes_concat(reverse(cons(piece, parts))) });
                cons(next, cons(payload, tls_cursor(chunk, want, n)))
            }
        }
    }

    /// Validate the decoded length before accumulating any payload. Consume buffered data in place.
    // local
    // !caps: !io
    fn tls_frame_payload(conn: tls::Tlsconnection, deadline: i64, want: i64, buf: String, off: i64) -> Option<TlsReadChunk> {
        let n = buf.len();
        let end = al_wrap((off + want));
        if (want > 4194304) {
            None
        } else if (end <= n) {
            cons(
                conn,
                cons(
                    if (want == 0) {
                        ""
                    } else {
                        (&buf[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    },
                    tls_cursor(buf, end, n)
                )
            )
        } else {
            tls_read_chunks(conn, al_wrap((end - n)), deadline, if (off == n) {
                None
            } else {
                vec![(&buf[off..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)]
            }, 16)
        }
    }

    /// Read the length at the cursor, assembling a separate header only if split across records.
    // local
    // !caps: !io
    fn tls_frame_in_buffer(conn: tls::Tlsconnection, deadline: i64, buf: String, off: i64, empty_left: i64) -> Option<TlsReadChunk> {
        let n = buf.len();
        let have = al_wrap((n - off));
        if (have >= 4) {
            tls_frame_payload(conn, deadline, tls_swap_u32(bytes_u32_at(buf, off)), buf, al_wrap((off + 4)))
        } else if (have > 0) {
            let header = tls_read_chunks(conn, al_wrap((4 - have)), deadline, vec![(&buf[off..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)], 16);
            if header.is_none() {
                None
            } else {
                let data = tail(header);
                let cursor = tail(data);
                tls_frame_payload(head(header), deadline, tls_swap_u32(bytes_u32_at(head(data), 0)), head(cursor), tail(cursor))
            }
        } else if (empty_left == 0) {
            None
        } else {
            let rd = tls_read_before(conn, deadline);
            if (rd.is_none() || al_eq(tail(rd), sym("eof"))) {
                None
            } else {
                tls_frame_in_buffer(head(rd), deadline, tail(rd), 0, al_wrap((empty_left - 1)))
            }
        }
    }

    /// Bound the entire frame read; nil is terminal and the caller must release the socket.
    // local
    // !caps: !io
    fn tls_read_frame(conn: tls::Tlsconnection, timeout_ms: i64, cursor: TlsCursor) -> Option<TlsReadChunk> {
        tls_frame_in_buffer(conn, tls_frame_deadline(timeout_ms), head(cursor), tail(cursor), 16)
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
            tls::acr_tls_write(conn, concat(bytes_u32(tls_swap_u32(plen)), payload))
        }
    }

    /// Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
    /// Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
    // local
    // !caps: (!io !try !dyn)
    fn tls_conn_loop(conn: tls::Tlsconnection, handler: impl Fn(String) -> String, cursor: TlsCursor) -> bool {
        let fr = tls_read_frame(conn, 30000, cursor);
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
                        tls_conn_loop(conn, handler, cons("", 0))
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
                let fr = tls_read_frame(conn1, timeout_ms, cons("", 0));
                if fr.is_none() {
                    tls::acr_tls_close(conn1);
                    None
                } else {
                    let data = tail(fr);
                    let cursor = tail(data);
                    if (head(cursor) == "") {
                        cons(head(fr), head(data))
                    } else {
                        tls::acr_tls_close(head(fr));
                        None
                    }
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

