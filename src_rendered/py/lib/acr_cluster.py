# [Alien pure view (python) | 37 fns, 3 structs | 29 effectful]
# effects: spawn=3
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_cluster

# export: clusternode, clustertlslistener, clusterregmsg, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

import acr_net as net

import acr_tls as tls

# Opaque actor handle stored in the cluster registry (the registry only monitors and returns it).
type AcrCluster__RegTargetPid = Pid[str]

# Serializable name->pid entry used during peer synchronization.
type AcrCluster__RegAlistEntry = tuple[str, list[AcrCluster__RegTargetPid]]

# Reply messages sent back to local cluster-* callers.
type AcrCluster__RegCallerReply = tuple[str, list[bool | AcrCluster__RegTargetPid | None | list[int]]]

# Messages accepted by a cluster registry coordinator actor (local commands and peer gossip).
@dataclass(frozen=True)
class AcrCluster__RegCmdRegister:
    reply_to: Pid[AcrCluster__RegCallerReply]
    name: str
    target_pid: AcrCluster__RegTargetPid

@dataclass(frozen=True)
class AcrCluster__RegCmdWhereis:
    reply_to: Pid[AcrCluster__RegCallerReply]
    name: str

@dataclass(frozen=True)
class AcrCluster__RegCmdUnregister:
    reply_to: Pid[AcrCluster__RegCallerReply]
    name: str

@dataclass(frozen=True)
class AcrCluster__RegCmdNodes:
    reply_to: Pid[AcrCluster__RegCallerReply]

@dataclass(frozen=True)
class AcrCluster__RegCmdAddPeer:
    reply_to: Pid[AcrCluster__RegCallerReply]
    peer_nid: int
    peer_host: str
    peer_reg_pid: Pid[AcrCluster__ClusterRegMsg]

@dataclass(frozen=True)
class AcrCluster__RegCmdStop:
    reply_to: Pid[AcrCluster__RegCallerReply]

@dataclass(frozen=True)
class AcrCluster__RegPeerHello:
    from_nid: int
    from_host: str
    from_port: int
    from_reg: Pid[AcrCluster__ClusterRegMsg]
    from_alist: list[AcrCluster__RegAlistEntry]
    waiter: Pid[AcrCluster__RegCallerReply]

@dataclass(frozen=True)
class AcrCluster__RegPeerHelloAck:
    from_nid: int
    from_reg: Pid[AcrCluster__ClusterRegMsg]
    from_alist: list[AcrCluster__RegAlistEntry]
    waiter: Pid[AcrCluster__RegCallerReply]

@dataclass(frozen=True)
class AcrCluster__RegPeerReg:
    name: str
    target_pid: AcrCluster__RegTargetPid

@dataclass(frozen=True)
class AcrCluster__RegPeerUnreg:
    name: str
    target_pid: AcrCluster__RegTargetPid

AcrCluster__ClusterRegMsg = AcrCluster__RegCmdRegister | AcrCluster__RegCmdWhereis | AcrCluster__RegCmdUnregister | AcrCluster__RegCmdNodes | AcrCluster__RegCmdAddPeer | AcrCluster__RegCmdStop | AcrCluster__RegPeerHello | AcrCluster__RegPeerHelloAck | AcrCluster__RegPeerReg | AcrCluster__RegPeerUnreg

# Handle to a running local ACR cluster registry node.
@dataclass(frozen=True)
class AcrCluster__ClusterNode:
    node_id: int
    port: int
    reg_pid: Pid[AcrCluster__ClusterRegMsg]

# Handle to a running TLS 1.3 encrypted inter-node RPC listener.
@dataclass(frozen=True)
class AcrCluster__ClusterTlsListener:
    lfd: int
    port: int
    cert_der: str
    pub_key: str
    srv_pid: Pid[str]

# Frame read result pairing the updated TLS connection with payload and buffered tail bytes.
type AcrCluster__TlsReadChunk = tuple[tls.Tlsconnection, tuple[str, str]]

# Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
# Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !actors
def acr_cluster____acr_rt_demonitor(ref: int) -> bool:
    _s = self()
    if al_truthy(pidp(_s)):
        return al_bool((ref >= 0))
    else:
        return None

# Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped.
# !caps: !actors
def acr_cluster__demonitor(ref: int) -> bool:
    return acr_cluster____acr_rt_demonitor(ref)

# Convert a name->pid registry map into a serializable list of (list name pid) entries.
# local
def acr_cluster__names_to_alist_loop(ks: list[str], names: dict[str, AcrCluster__RegTargetPid], acc: list[AcrCluster__RegAlistEntry]) -> list[AcrCluster__RegAlistEntry]:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if (k in names):
            return acr_cluster__names_to_alist_loop(tail(ks), names, cons(cons(k, cons(names.get(k), None)), acc))
        else:
            return acr_cluster__names_to_alist_loop(tail(ks), names, acc)

# Serialize all active registry name bindings for initial peer synchronization.
# local
def acr_cluster__names_to_alist(names: dict[str, AcrCluster__RegTargetPid]) -> list[AcrCluster__RegAlistEntry]:
    return acr_cluster__names_to_alist_loop(map_keys(names), names, None)

# Broadcast a wire message to every connected peer registry actor in peers.
# local
# !caps: (!actors !try)
def acr_cluster__broadcast_peers_loop[M](ks: list[int], peers: dict[int, Pid[M]], msg: M) -> bool:
    if (ks is None):
        return True
    else:
        nid = head(ks)
        if (nid in peers):
            pp = peers.get(nid)
            xa_try((lambda : send(pp, msg)))
        return acr_cluster__broadcast_peers_loop(tail(ks), peers, msg)

# Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
# local
# !caps: (!actors !try)
def acr_cluster__broadcast_peers[M](peers: dict[int, Pid[M]], msg: M) -> bool:
    return acr_cluster__broadcast_peers_loop(map_keys(peers), peers, msg)

# Demonitor every remote monitor ref stored in a string->ref map.
# local
# !caps: !actors
def acr_cluster__demonitor_str_refs(ks: list[str], m: dict[str, int]) -> bool:
    if (ks is None):
        return True
    else:
        k = head(ks)
        if (k in m):
            acr_cluster__demonitor(m.get(k))
        return acr_cluster__demonitor_str_refs(tail(ks), m)

# Demonitor every remote monitor ref stored in an i64->ref map.
# local
# !caps: !actors
def acr_cluster__demonitor_i64_refs(ks: list[int], m: dict[int, int]) -> bool:
    if (ks is None):
        return True
    else:
        k = head(ks)
        if (k in m):
            acr_cluster__demonitor(m.get(k))
        return acr_cluster__demonitor_i64_refs(tail(ks), m)

# Collect all registered names currently bound to target-pid.
# local
def acr_cluster__find_names_for_pid(ks: list[str], names: dict[str, AcrCluster__RegTargetPid], target: AcrCluster__RegTargetPid, acc: list[str]) -> list[str]:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if ((k in names) and al_equal(names.get(k), target)):
            return acr_cluster__find_names_for_pid(tail(ks), names, target, cons(k, acc))
        else:
            return acr_cluster__find_names_for_pid(tail(ks), names, target, acc)

# Remove a list of names from names and broadcast peer-unreg notices for dead-pid.
# local
# !caps: (!actors !try)
def acr_cluster__evict_names_loop(ks: list[str], names: dict[str, AcrCluster__RegTargetPid], peers: dict[int, Pid[AcrCluster__ClusterRegMsg]], dead_pid: AcrCluster__RegTargetPid) -> dict[str, AcrCluster__RegTargetPid]:
    if (ks is None):
        return names
    else:
        k = head(ks)
        acr_cluster__broadcast_peers(peers, AcrCluster__RegPeerUnreg(k, dead_pid))
        return acr_cluster__evict_names_loop(tail(ks), map_del(names, k), peers, dead_pid)

# Install a monitor on target-pid (local or remote) and update name/monitor tracking maps.
# Returns (vec names2 rmon-names2 name-rmons2).
# local
# !caps: (!actors !dyn)
def acr_cluster__reg_bind_name(name: str, target: AcrCluster__RegTargetPid, names: dict[str, AcrCluster__RegTargetPid], rmon_names: dict[int, str], name_rmons: dict[str, int]) -> tuple[dict[str, AcrCluster__RegTargetPid], dict[int, str], dict[str, int]]:
    had_old = al_bool((name in name_rmons))
    old_ref = (name_rmons.get(name) if al_truthy(had_old) else 0)
    _dm = (acr_cluster__demonitor(old_ref) if al_truthy(had_old) else None)
    rmon_names1 = (map_del(rmon_names, old_ref) if al_truthy(had_old) else rmon_names)
    name_rmons1 = (map_del(name_rmons, name) if al_truthy(had_old) else name_rmons)
    mref = monitor(target)
    names2 = map_put(names, name, target)
    if numberp(mref):
        r: int = al_wrap((mref + 0))
        return [names2, map_put(rmon_names1, r, name), map_put(name_rmons1, name, r)]
    else:
        return [names2, rmon_names1, name_rmons1]

# Merge a synced (list (list name pid) ...) alist from a peer into local registry state.
# local
# !caps: (!actors !dyn)
def acr_cluster__reg_merge_alist(entries: list[AcrCluster__RegAlistEntry], names: dict[str, AcrCluster__RegTargetPid], rmon_names: dict[int, str], name_rmons: dict[str, int]) -> tuple[dict[str, AcrCluster__RegTargetPid], dict[int, str], dict[str, int]]:
    if (entries is None):
        return [names, rmon_names, name_rmons]
    else:
        ent = head(entries)
        if (pairp(ent) and stringp(head(ent)) and pairp(tail(ent)) and al_truthy(pidp(head(tail(ent))))):
            nm = head(ent)
            tp = head(tail(ent))
            upd = acr_cluster__reg_bind_name(nm, tp, names, rmon_names, name_rmons)
            return acr_cluster__reg_merge_alist(tail(entries), al_at(upd, 0), al_at(upd, 1), al_at(upd, 2))
        else:
            return acr_cluster__reg_merge_alist(tail(entries), names, rmon_names, name_rmons)

# Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
# Returns (vec peers2 peer-rmons2 node-rmons2).
# local
# !caps: (!actors !dyn)
def acr_cluster__reg_track_peer(peer_nid: int, peer_reg: Pid[AcrCluster__ClusterRegMsg], peers: dict[int, Pid[AcrCluster__ClusterRegMsg]], peer_rmons: dict[int, int], node_rmons: dict[int, int]) -> tuple[dict[int, Pid[AcrCluster__ClusterRegMsg]], dict[int, int], dict[int, int]]:
    had_old = al_bool((peer_nid in node_rmons))
    old_ref = (node_rmons.get(peer_nid) if al_truthy(had_old) else 0)
    _dm = (acr_cluster__demonitor(old_ref) if al_truthy(had_old) else None)
    peer_rmons1 = (map_del(peer_rmons, old_ref) if al_truthy(had_old) else peer_rmons)
    node_rmons1 = (map_del(node_rmons, peer_nid) if al_truthy(had_old) else node_rmons)
    peers1 = map_put(peers, peer_nid, peer_reg)
    mref = monitor(peer_reg)
    if numberp(mref):
        r: int = al_wrap((mref + 0))
        return [peers1, map_put(peer_rmons1, r, peer_nid), map_put(node_rmons1, peer_nid, r)]
    else:
        return [peers1, peer_rmons1, node_rmons1]

# Erase the message-type parameter of a pid for storage in the heterogeneous named registry.
# The registry never sends user messages to registered pids; it only monitors and returns them.
# local
def acr_cluster__reg_erase_pid[M](p: Pid[M]) -> AcrCluster__RegTargetPid:
    return nth(0, [p, sym("pid")])

# Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
# local
# !caps: (!net !actors !try !dyn)
def acr_cluster__reg_loop(my_nid: int, my_port: int, names: dict[str, AcrCluster__RegTargetPid], peers: dict[int, Pid[AcrCluster__ClusterRegMsg]], rmon_names: dict[int, str], name_rmons: dict[str, int], peer_rmons: dict[int, int], node_rmons: dict[int, int]) -> str:
    msg = recv()
    if pairp(msg):
        tag = head(msg)
        if al_eq(tag, sym("down")):
            dead_pid = nth(1, msg)
            victims = (
                acr_cluster__find_names_for_pid(map_keys(names), names, dead_pid, None)
                if al_truthy(pidp(dead_pid))
                else None
            )
            names2 = (names if (victims is None) else acr_cluster__evict_names_loop(victims, names, peers, dead_pid))
            return acr_cluster__reg_loop(my_nid, my_port, names2, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
        elif al_eq(tag, sym(":down")):
            ref = nth(1, msg)
            dead_pid = nth(2, msg)
            is_name = (numberp(ref) and al_bool((ref in rmon_names)))
            nm = (rmon_names.get(ref) if al_truthy(is_name) else "")
            rmon_names1 = (map_del(rmon_names, ref) if al_truthy(is_name) else rmon_names)
            evict_nm = ((al_bool((nm in names)) and al_equal(names.get(nm), dead_pid)) if al_truthy(is_name) else None)
            names1 = (map_del(names, nm) if al_truthy(evict_nm) else names)
            name_rmons1 = (map_del(name_rmons, nm) if al_truthy(evict_nm) else name_rmons)
            is_peer = (numberp(ref) and al_bool((ref in peer_rmons)))
            pnid = (peer_rmons.get(ref) if al_truthy(is_peer) else -1)
            peer_rmons1 = (map_del(peer_rmons, ref) if al_truthy(is_peer) else peer_rmons)
            peers1 = (
                map_del(peers, pnid)
                if (al_truthy(is_peer) and (pnid in peers) and al_equal(peers.get(pnid), dead_pid))
                else peers
            )
            node_rmons1 = (
                map_del(node_rmons, pnid)
                if (al_truthy(is_peer) and (pnid in node_rmons) and al_num_eq(node_rmons.get(pnid), ref))
                else node_rmons
            )
            return acr_cluster__reg_loop(my_nid, my_port, names1, peers1, rmon_names1, name_rmons1, peer_rmons1, node_rmons1)
        else:
            return acr_cluster__reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
    elif al_truthy(acr_cluster__clusterregmsg_p(msg)):
        match msg:
            case AcrCluster__RegCmdRegister(reply_to, nm, tp):
                upd = acr_cluster__reg_bind_name(nm, tp, names, rmon_names, name_rmons)
                names2 = al_at(upd, 0)
                rmon_names2 = al_at(upd, 1)
                name_rmons2 = al_at(upd, 2)
                acr_cluster__broadcast_peers(peers, AcrCluster__RegPeerReg(nm, tp))
                send(reply_to, [sym("reg-ok"), True])
                return acr_cluster__reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
            case AcrCluster__RegCmdWhereis(reply_to, nm):
                res = (names.get(nm) if (nm in names) else None)
                send(reply_to, [sym("whereis-reply"), res])
                return acr_cluster__reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
            case AcrCluster__RegCmdUnregister(reply_to, nm):
                had = al_bool((nm in names))
                old_pid = (names.get(nm) if al_truthy(had) else self())
                had_r = al_bool((nm in name_rmons))
                old_ref = (name_rmons.get(nm) if al_truthy(had_r) else 0)
                _dm = (acr_cluster__demonitor(old_ref) if al_truthy(had_r) else None)
                names2 = (map_del(names, nm) if al_truthy(had) else names)
                rmon_names2 = (map_del(rmon_names, old_ref) if al_truthy(had_r) else rmon_names)
                name_rmons2 = (map_del(name_rmons, nm) if al_truthy(had_r) else name_rmons)
                if al_truthy(had):
                    acr_cluster__broadcast_peers(peers, AcrCluster__RegPeerUnreg(nm, old_pid))
                send(reply_to, [sym("unreg-ok"), had])
                return acr_cluster__reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
            case AcrCluster__RegCmdNodes(reply_to):
                send(reply_to, [sym("nodes-reply"), cons(my_nid, map_keys(peers))])
                return acr_cluster__reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)
            case AcrCluster__RegCmdAddPeer(reply_to, peer_nid, peer_host, peer_reg):
                pupd = acr_cluster__reg_track_peer(peer_nid, peer_reg, peers, peer_rmons, node_rmons)
                peers2 = al_at(pupd, 0)
                peer_rmons2 = al_at(pupd, 1)
                node_rmons2 = al_at(pupd, 2)
                xa_try(
                    (lambda : send(
                        peer_reg,
                        AcrCluster__RegPeerHello(
                            my_nid,
                            peer_host,
                            my_port,
                            self(),
                            acr_cluster__names_to_alist(names),
                            reply_to
                        )
                    ))
                )
                return acr_cluster__reg_loop(my_nid, my_port, names, peers2, rmon_names, name_rmons, peer_rmons2, node_rmons2)
            case AcrCluster__RegPeerHello(from_nid, from_host, from_port, from_reg, from_alist, waiter):
                _conn = (
                    xa_try((lambda : node_connect(from_nid, from_host, from_port)))
                    if ((not (from_nid in peers)) and stringp(from_host) and numberp(from_port) and (from_port > 0))
                    else None
                )
                pupd = acr_cluster__reg_track_peer(from_nid, from_reg, peers, peer_rmons, node_rmons)
                peers2 = al_at(pupd, 0)
                peer_rmons2 = al_at(pupd, 1)
                node_rmons2 = al_at(pupd, 2)
                mupd = acr_cluster__reg_merge_alist(from_alist, names, rmon_names, name_rmons)
                names2 = al_at(mupd, 0)
                rmon_names2 = al_at(mupd, 1)
                name_rmons2 = al_at(mupd, 2)
                xa_try(
                    (lambda : send(
                        from_reg,
                        AcrCluster__RegPeerHelloAck(my_nid, self(), acr_cluster__names_to_alist(names), waiter)
                    ))
                )
                return acr_cluster__reg_loop(my_nid, my_port, names2, peers2, rmon_names2, name_rmons2, peer_rmons2, node_rmons2)
            case AcrCluster__RegPeerHelloAck(_from_nid, _from_reg, from_alist, waiter):
                mupd = acr_cluster__reg_merge_alist(from_alist, names, rmon_names, name_rmons)
                names2 = al_at(mupd, 0)
                rmon_names2 = al_at(mupd, 1)
                name_rmons2 = al_at(mupd, 2)
                if al_truthy(pidp(waiter)):
                    send(waiter, [sym("peer-connected"), True])
                return acr_cluster__reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
            case AcrCluster__RegPeerReg(nm, tp):
                upd = acr_cluster__reg_bind_name(nm, tp, names, rmon_names, name_rmons)
                return acr_cluster__reg_loop(my_nid, my_port, al_at(upd, 0), peers, al_at(upd, 1), al_at(upd, 2), peer_rmons, node_rmons)
            case AcrCluster__RegPeerUnreg(nm, tp):
                matches = (al_bool((nm in names)) and al_equal(names.get(nm), tp))
                had_r = (al_bool((nm in name_rmons)) if al_truthy(matches) else None)
                old_ref = (name_rmons.get(nm) if al_truthy(had_r) else 0)
                _dm = (acr_cluster__demonitor(old_ref) if al_truthy(had_r) else None)
                names2 = (map_del(names, nm) if al_truthy(matches) else names)
                rmon_names2 = (map_del(rmon_names, old_ref) if al_truthy(had_r) else rmon_names)
                name_rmons2 = (map_del(name_rmons, nm) if al_truthy(had_r) else name_rmons)
                return acr_cluster__reg_loop(my_nid, my_port, names2, peers, rmon_names2, name_rmons2, peer_rmons, node_rmons)
            case AcrCluster__RegCmdStop(reply_to):
                acr_cluster__demonitor_str_refs(map_keys(name_rmons), name_rmons)
                acr_cluster__demonitor_i64_refs(map_keys(node_rmons), node_rmons)
                send(reply_to, [sym("stopped"), True])
                return sym("stopped")
    else:
        return acr_cluster__reg_loop(my_nid, my_port, names, peers, rmon_names, name_rmons, peer_rmons, node_rmons)

# Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
# !caps: (!net !actors !try !dyn)
def acr_cluster__cluster_start(node_id: int, port: int) -> AcrCluster__ClusterNode:
    node_listen(node_id, port)
    parent = self()
    rpid = spawn(
        (lambda : (send(parent, [sym("reg-ready"), self()]), acr_cluster__reg_loop(node_id, port, {}, {}, {}, {}, {}, {}))[-1]),
        None
    )
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("cluster-start: registry startup timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p] if _xa_m0 == sym("reg-ready"):
                return acr_cluster__make_clusternode(node_id, port, p)

# Return the registry coordinator actor pid of a running ClusterNode.
def acr_cluster__cluster_reg_pid(cluster: AcrCluster__ClusterNode) -> Pid[AcrCluster__ClusterRegMsg]:
    return acr_cluster__clusternode_reg_pid(cluster)

# Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names.
# !caps: (!net !actors !dyn)
def acr_cluster__cluster_connect(cluster: AcrCluster__ClusterNode, peer_node_id: int, host: str, peer_port: int, peer_reg_pid: Pid[AcrCluster__ClusterRegMsg]) -> bool:
    node_connect(peer_node_id, host, peer_port)
    send(
        acr_cluster__clusternode_reg_pid(cluster),
        AcrCluster__RegCmdAddPeer(self(), peer_node_id, host, peer_reg_pid)
    )
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, ok] if _xa_m0 == sym("peer-connected"):
                return al_bool((not (ok is None)))

# Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
# !caps: (!actors !dyn)
def acr_cluster__cluster_register[M](cluster: AcrCluster__ClusterNode, name: str, target_pid: Pid[M]) -> bool:
    send(
        acr_cluster__clusternode_reg_pid(cluster),
        AcrCluster__RegCmdRegister(self(), name, acr_cluster__reg_erase_pid(target_pid))
    )
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, ok] if _xa_m0 == sym("reg-ok"):
                return al_bool((not (ok is None)))

# Look up the live pid (local or remote) registered under name across the cluster, or return nil.
# !caps: (!actors !dyn)
def acr_cluster__cluster_whereis[M](cluster: AcrCluster__ClusterNode, name: str) -> Pid[M] | None:
    send(acr_cluster__clusternode_reg_pid(cluster), AcrCluster__RegCmdWhereis(self(), name))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, res] if _xa_m0 == sym("whereis-reply"):
                if al_truthy(pidp(res)):
                    return res
                else:
                    return None

# Remove name from the cluster registry and propagate unregistration to connected peers.
# !caps: (!actors !dyn)
def acr_cluster__cluster_unregister(cluster: AcrCluster__ClusterNode, name: str) -> bool:
    send(acr_cluster__clusternode_reg_pid(cluster), AcrCluster__RegCmdUnregister(self(), name))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, ok] if _xa_m0 == sym("unreg-ok"):
                return al_bool((not (ok is None)))

# Return the list of currently connected live cluster node IDs (including this node).
# !caps: (!actors !dyn)
def acr_cluster__cluster_nodes(cluster: AcrCluster__ClusterNode) -> list[int]:
    send(acr_cluster__clusternode_reg_pid(cluster), AcrCluster__RegCmdNodes(self()))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return [acr_cluster__clusternode_node_id(cluster)]
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, ns] if _xa_m0 == sym("nodes-reply"):
                return ns

# Cleanly stop the local cluster registry actor and cancel its active remote monitors.
# !caps: (!actors !dyn)
def acr_cluster__cluster_stop(cluster: AcrCluster__ClusterNode) -> bool:
    send(acr_cluster__clusternode_reg_pid(cluster), AcrCluster__RegCmdStop(self()))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, ok] if _xa_m0 == sym("stopped"):
                return al_bool((not (ok is None)))

# Encode an unsigned 32-bit frame length in big-endian byte order.
# local
def acr_cluster__tls_encode_u32_be(n: int) -> str:
    return (bytes_byte(((n >> 24) & 255)) + bytes_byte(((n >> 16) & 255)) + bytes_byte(((n >> 8) & 255)) + bytes_byte((n & 255)))

# Decode a 4-byte big-endian unsigned integer from the front of s.
# local
def acr_cluster__tls_decode_u32_be(s: str) -> int:
    return (al_wrap((al_at(s, 0) << 24)) | (al_wrap((al_at(s, 1) << 16)) | (al_wrap((al_at(s, 2) << 8)) | al_at(s, 3))))

# Gather decrypted records in reverse order, then join once. Keep only the final record's suffix
# as the next frame's buffer. Bound consecutive empty records, which do not advance the frame.
# local
# !caps: !io
def acr_cluster__tls_read_chunks(conn: tls.Tlsconnection, want: int, timeout_ms: int, parts: list[str], empty_left: int) -> AcrCluster__TlsReadChunk | None:
    rd = tls.acr_tls_read(conn, timeout_ms)
    if (rd is None):
        return None
    elif al_eq(tail(rd), sym("eof")):
        return None
    else:
        chunk: str = tail(rd)
        n = al_len(chunk)
        next = head(rd)
        if al_num_eq(n, 0):
            if al_num_eq(empty_left, 0):
                return None
            else:
                return acr_cluster__tls_read_chunks(next, want, timeout_ms, parts, al_wrap((empty_left - 1)))
        elif (n < want):
            return acr_cluster__tls_read_chunks(next, al_wrap((want - n)), timeout_ms, cons(chunk, parts), 16)
        else:
            piece = (chunk if al_num_eq(want, n) else al_sub(chunk, 0, want))
            rest = ("" if al_num_eq(want, n) else al_sub(chunk, want, n))
            payload = (piece if (parts is None) else bytes_concat(reverse(cons(piece, parts))))
            return cons(next, cons(payload, rest))

# Consume an already-buffered frame without joining or copying bytes beyond its end.
# local
# !caps: !io
def acr_cluster__tls_read_exact(conn: tls.Tlsconnection, want: int, timeout_ms: int, acc: str) -> AcrCluster__TlsReadChunk | None:
    n = al_len(acc)
    if al_num_eq(want, n):
        return cons(conn, cons(acc, ""))
    elif al_num_eq(want, 0):
        return cons(conn, cons("", acc))
    elif (want < n):
        return cons(conn, cons(al_sub(acc, 0, want), al_sub(acc, want, n)))
    else:
        return acr_cluster__tls_read_chunks(conn, al_wrap((want - n)), timeout_ms, (None if al_num_eq(n, 0) else [acc]), 16)

# Read one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
# Caller retains ownership of conn on nil and must close it.
# local
# !caps: !io
def acr_cluster__tls_read_frame(conn: tls.Tlsconnection, timeout_ms: int, buf: str) -> AcrCluster__TlsReadChunk | None:
    hdr = acr_cluster__tls_read_exact(conn, 4, timeout_ms, buf)
    if (hdr is None):
        return None
    else:
        conn1 = head(hdr)
        hlen_str = head(tail(hdr))
        rest1 = tail(tail(hdr))
        plen = acr_cluster__tls_decode_u32_be(hlen_str)
        if ((plen < 0) or (plen > 4194304)):
            return None
        else:
            return acr_cluster__tls_read_exact(conn1, plen, timeout_ms, rest1)

# Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
# Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
# local
# !caps: !io
def acr_cluster__tls_write_frame(conn: tls.Tlsconnection, payload: str) -> tls.Tlsconnection | None:
    plen = al_len(payload)
    if (plen > 4194304):
        tls.acr_tls_close(conn)
        return None
    else:
        return tls.acr_tls_write(conn, (acr_cluster__tls_encode_u32_be(plen) + payload))

# Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
# Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
# local
# !caps: (!io !try !dyn)
def acr_cluster__tls_conn_loop(conn: tls.Tlsconnection, handler: Callable[[str], str], buf: str) -> bool:
    fr = acr_cluster__tls_read_frame(conn, 30000, buf)
    if (fr is None):
        return tls.acr_tls_close(conn)
    else:
        conn1 = head(fr)
        req = head(tail(fr))
        rest = tail(tail(fr))
        hr = xa_try((lambda : handler(req)))
        if (not (vecp(hr) and al_eq(al_at(hr, 0), sym("ok")) and stringp(al_at(hr, 1)))):
            tls.acr_tls_close(conn1)
            return None
        else:
            resp: str = al_at(hr, 1)
            conn2 = acr_cluster__tls_write_frame(conn1, resp)
            if (conn2 is None):
                return None
            else:
                return acr_cluster__tls_conn_loop(conn2, handler, rest)

# Accept TLS 1.3 peer connections in a green actor loop and spawn a handler actor per tunnel.
# Continues accepting after client handshake failures (e.g. bad pin) and exits cleanly on 'stop or closed lfd.
# local
# !caps: (!io !fs-ro !actors !try !dyn)
def acr_cluster__tls_accept_loop(lfd: int, cert_der: str, priv_seed: str, handler: Callable[[str], str], fast_errs: int) -> bool:
    stop_msg = recv_timeout(0)
    if (pairp(stop_msg) and al_eq(tail(stop_msg), sym("stop"))):
        return True
    else:
        t0 = sys_time_ns()
        conn = tls.acr_tls_accept(lfd, cert_der, priv_seed, 60000)
        if (not (conn is None)):
            spawn((lambda : acr_cluster__tls_conn_loop(conn, handler, "")), None)
            return acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, 0)
        else:
            stop2 = recv_timeout(0)
            elapsed = al_wrap((sys_time_ns() - t0))
            if (pairp(stop2) and al_eq(tail(stop2), sym("stop"))):
                return True
            elif ((elapsed < 5000000) and (fast_errs >= 8)):
                return None
            else:
                return acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, (al_wrap((fast_errs + 1)) if (elapsed < 5000000) else 0))

# Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
# handler maps each decrypted request payload string to its response payload string.
# !caps: (!io !fs-ro !actors !try !dyn)
def acr_cluster__cluster_tls_listen(port: int, cert_der: str, priv_seed: str, handler: Callable[[str], str]) -> AcrCluster__ClusterTlsListener:
    pub = tls.acr_tls_cert_pubkey(cert_der)
    if ((pub is None) or (not al_num_eq(al_len(pub), 32))):
        raise RuntimeError("cluster-tls-listen: invalid Ed25519 certificate")
    else:
        lr = net.acr_tcp_listen(port)
        lfd = head(lr)
        actual_port = tail(lr)
        parent = self()
        spid = spawn(
            (lambda : (send(parent, [sym("tls-ready"), actual_port]), acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, 0))[-1]),
            None
        )
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            net.acr_tcp_close(lfd)
            raise RuntimeError("cluster-tls-listen: startup timeout")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p] if _xa_m0 == sym("tls-ready"):
                    return acr_cluster__make_clustertlslistener(lfd, p, cert_der, pub, spid)

# Return the bound TCP port of a running ClusterTlsListener.
def acr_cluster__cluster_tls_port(listener: AcrCluster__ClusterTlsListener) -> int:
    return acr_cluster__clustertlslistener_port(listener)

# Stop a running ClusterTlsListener by signaling its accept actor and closing its listening socket.
# !caps: (!io !actors)
def acr_cluster__cluster_tls_stop(listener: AcrCluster__ClusterTlsListener) -> bool:
    send(acr_cluster__clustertlslistener_srv_pid(listener), sym("stop"))
    return net.acr_tcp_close(acr_cluster__clustertlslistener_lfd(listener))

# Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
# Rejects any non-32-byte pin or mismatched server certificate key.
# !caps: (!io !fs-ro)
def acr_cluster__cluster_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> tls.Tlsconnection | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return tls.acr_tls_connect_pinned(host, port, expected_pub, timeout_ms)

# Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
# Returns (cons updated-conn reply-str); nil is terminal and closes the socket cleanly on all errors/timeouts.
# !caps: !io
def acr_cluster__cluster_tls_send(conn: tls.Tlsconnection, payload: str, timeout_ms: int) -> P:
    conn1 = acr_cluster__tls_write_frame(conn, payload)
    if (conn1 is None):
        result = None
    else:
        fr = acr_cluster__tls_read_frame(conn1, timeout_ms, "")
        if (fr is None):
            tls.acr_tls_close(conn1)
            result = None
        else:
            result = cons(head(fr), head(tail(fr)))
    assert al_truthy(pair(tls.tlsconnection, str)), "ensures"
    return result

# Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket.
# !caps: !io
def acr_cluster__cluster_tls_close(conn: tls.Tlsconnection) -> bool:
    return tls.acr_tls_close(conn)

