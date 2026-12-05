# [Alien pure view (python) | 62 fns, 3 structs | 47 effectful]
# effects: spawn=4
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_cluster

# export: clusternode, clustertlslistener, registrypid, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

import acr_net as net

import acr_tls as tls

import acr_supervisor as sup

# Opaque handles in registry snapshots are monitored, not sent service messages.
type AcrCluster__ServicePid = Pid[str]

# Wire snapshots carry rows of the form (name target-pid).
type AcrCluster__NameSnapshot = list[tuple[str, list[AcrCluster__ServicePid]]]

# Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
# Embedded handles are erased on the wire and recovered at the receiving boundary.
type AcrCluster__RegistryPid = Pid[list[str | int | AcrCluster__ServicePid | AcrCluster__NameSnapshot]]

# Handle to a running local ACR cluster registry node.
@dataclass(frozen=True)
class AcrCluster__ClusterNode:
    node_id: int
    port: int
    reg_pid: AcrCluster__RegistryPid

# Handle to a running TLS 1.3 encrypted inter-node RPC listener.
@dataclass(frozen=True)
class AcrCluster__ClusterTlsListener:
    lfd: int
    port: int
    cert_der: str
    pub_key: str
    srv_pid: Pid[str]

# Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix.
type AcrCluster__TlsCursor = tuple[str, int]

# Frame read result pairing updated TLS state and payload with the next record cursor.
type AcrCluster__TlsReadChunk = tuple[tls.Tlsconnection, tuple[str, AcrCluster__TlsCursor]]

# Keep bindings, the remote-monitor indexes, and the set of local watchers together.
type AcrCluster__RegistryNames = tuple[dict[str, AcrCluster__ServicePid], dict[int, str], dict[str, int], dict[str, bool]]

# Hold the expected registry and its optional acknowledged name snapshot until commit.
type AcrCluster__PendingPeer = tuple[int, AcrCluster__RegistryPid, bool, AcrCluster__NameSnapshot]

# Create an attempt that has not yet received an ACK, even if its eventual snapshot is empty.
# local
def acr_cluster__pending_peer(nid: int, reg: AcrCluster__RegistryPid) -> AcrCluster__PendingPeer:
    return [nid, reg, None, None]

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
def acr_cluster__names_to_alist_loop(ks: list[str], names: dict[str, AcrCluster__ServicePid], acc: AcrCluster__NameSnapshot) -> AcrCluster__NameSnapshot:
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
def acr_cluster__names_to_alist(names: dict[str, AcrCluster__ServicePid]) -> AcrCluster__NameSnapshot:
    return acr_cluster__names_to_alist_loop(map_keys(names), names, None)

# Preserve the existing heterogeneous wire lists at the gradual mailbox boundary.
# local
# !caps: (!actors !dyn)
def acr_cluster__send_wire[M, N](p: Pid[M], msg: N) -> bool:
    wire = (sym("wire") if al_num_eq(0, 1) else msg)
    send(p, wire)
    return True

# Keep a failed asynchronous reply or gossip send from taking down the registry.
# local
# !caps: (!actors !try !dyn)
def acr_cluster__reg_send[M, N](p: Pid[M], msg: N) -> bool:
    res = xa_try((lambda : acr_cluster__send_wire(p, msg)))
    return al_eq(al_at(res, 0), sym("ok"))

# Broadcast a wire message to every connected peer registry actor in peers.
# local
# !caps: (!actors !try !dyn)
def acr_cluster__broadcast_peers_loop[M](ks: list[int], peers: dict[int, AcrCluster__RegistryPid], msg: M) -> bool:
    if (ks is None):
        return True
    else:
        nid = head(ks)
        if (nid in peers):
            acr_cluster__reg_send(peers.get(nid), msg)
        return acr_cluster__broadcast_peers_loop(tail(ks), peers, msg)

# Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
# local
# !caps: (!actors !try !dyn)
def acr_cluster__broadcast_peers[M](peers: dict[int, AcrCluster__RegistryPid], msg: M) -> bool:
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

# Pre-listen PIDs use node 0 as a local alias, but exit notices use the current node ID.
# local
def acr_cluster__local_watch_key(p: AcrCluster__ServicePid, nid: int) -> str:
    key = format_sexp(p)
    if al_truthy(string_eq_at(key, 0, "#<pid:0.")):
        return ("#<pid:" + str(nid) + al_sub(key, 7, al_len(key)))
    else:
        return key

# Collect bindings for the exited local actor, including its pre-listen aliases.
# local
def acr_cluster__find_names_for_pid(ks: list[str], names: dict[str, AcrCluster__ServicePid], nid: int, target_key: str, acc: list[str]) -> list[str]:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if al_equal(acr_cluster__local_watch_key(names.get(k), nid), target_key):
            return acr_cluster__find_names_for_pid(tail(ks), names, nid, target_key, cons(k, acc))
        else:
            return acr_cluster__find_names_for_pid(tail(ks), names, nid, target_key, acc)

# Remove a binding and retire both sides of its remote-monitor index together.
# local
# !caps: !actors
def acr_cluster__reg_unbind_name(name: str, state: AcrCluster__RegistryNames) -> AcrCluster__RegistryNames:
    names = map_del(al_at(state, 0), name)
    rmon_names = al_at(state, 1)
    name_rmons = al_at(state, 2)
    ref = al_map_get_or(name_rmons, name, 0)
    if al_num_eq(ref, 0):
        return [names, rmon_names, name_rmons, al_at(state, 3)]
    else:
        acr_cluster__demonitor(ref)
        return [names, map_del(rmon_names, ref), map_del(name_rmons, name), al_at(state, 3)]

# Retire all bindings for an exited local actor, including any monitor index entries.
# local
# !caps: (!actors !try !dyn)
def acr_cluster__evict_names_loop(ks: list[str], state: AcrCluster__RegistryNames, peers: dict[int, AcrCluster__RegistryPid]) -> AcrCluster__RegistryNames:
    if (ks is None):
        return state
    else:
        k = head(ks)
        acr_cluster__broadcast_peers(peers, [sym("peer-unreg"), k, (al_at(state, 0)).get(k)])
        return acr_cluster__evict_names_loop(tail(ks), acr_cluster__reg_unbind_name(k, state), peers)

# Rearm remote monitors across reconnects, but reuse local watchers until their actors exit.
# local
# !caps: (!actors !dyn)
def acr_cluster__reg_bind_name(name: str, target: AcrCluster__ServicePid, nid: int, state: AcrCluster__RegistryNames) -> AcrCluster__RegistryNames:
    rmon_names = al_at(state, 1)
    name_rmons = al_at(state, 2)
    local_watchers = al_at(state, 3)
    old_ref = al_map_get_or(name_rmons, name, 0)
    _dm = (acr_cluster__demonitor(old_ref) if (old_ref > 0) else None)
    rmon_names1 = (map_del(rmon_names, old_ref) if (old_ref > 0) else rmon_names)
    name_rmons1 = (map_del(name_rmons, name) if (old_ref > 0) else name_rmons)
    names1 = map_put(al_at(state, 0), name, target)
    key = acr_cluster__local_watch_key(target, nid)
    if (key in local_watchers):
        return [names1, rmon_names1, name_rmons1, local_watchers]
    else:
        mref = monitor(target)
        if numberp(mref):
            r: int = al_wrap((mref + 0))
            return [names1, map_put(rmon_names1, r, name), map_put(name_rmons1, name, r), local_watchers]
        else:
            return [names1, rmon_names1, name_rmons1, map_put(local_watchers, key, True)]

# Merge the peer's snapshot through the same monitor bookkeeping as a local bind.
# local
# !caps: (!actors !dyn)
def acr_cluster__reg_merge_alist(entries: AcrCluster__NameSnapshot, nid: int, state: AcrCluster__RegistryNames) -> AcrCluster__RegistryNames:
    if (not pairp(entries)):
        return state
    else:
        ent = head(entries)
        if (pairp(ent) and
            stringp(head(ent)) and
            pairp(tail(ent)) and
            al_truthy(pidp(head(tail(ent)))) and
            (tail(tail(ent)) is None)):
            return acr_cluster__reg_merge_alist(tail(entries), nid, acr_cluster__reg_bind_name(head(ent), head(tail(ent)), nid, state))
        else:
            return acr_cluster__reg_merge_alist(tail(entries), nid, state)

# Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
# Returns (vec peers2 peer-rmons2 node-rmons2).
# local
# !caps: (!actors !dyn)
def acr_cluster__reg_track_peer(peer_nid: int, peer_reg: AcrCluster__RegistryPid, peers: dict[int, AcrCluster__RegistryPid], peer_rmons: dict[int, int], node_rmons: dict[int, int]) -> tuple[dict[int, AcrCluster__RegistryPid], dict[int, int], dict[int, int]]:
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

# Bound dynamic wire integers before passing them to fixnum operations.
# local
# !caps: !dyn
def acr_cluster__wire_id_ok[A](field: A, min_val: int, max_val: int) -> bool:
    n = (sym("wire") if al_num_eq(0, 1) else field)
    return (numberp(n) and (al_bool((n >= min_val)) and al_bool((n <= max_val))))

# Alien exposes no PID node accessor; the canonical #<pid:N.A> prefix gives the exact node.
# local
def acr_cluster__pid_on_node[M](p: Pid[M], nid: int) -> bool:
    return string_eq_at(format_sexp(p), 0, ("#<pid:" + str(nid) + "."))

# Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
# local
# !caps: (!net !actors !try !dyn)
def acr_cluster__reg_loop(my_nid: int, my_port: int, state: AcrCluster__RegistryNames, peers: dict[int, AcrCluster__RegistryPid], peer_rmons: dict[int, int], node_rmons: dict[int, int], pending: dict[str, AcrCluster__PendingPeer]) -> str:
    names = al_at(state, 0)
    match recv():
        case [_xa_m0, reply_to, nm, tp] if (_xa_m0 == sym("cmd-register") and
            (al_truthy(pidp(reply_to)) and stringp(nm) and al_truthy(pidp(tp)))):
            upd = acr_cluster__reg_bind_name(nm, tp, my_nid, state)
            acr_cluster__broadcast_peers(peers, [sym("peer-reg"), nm, tp])
            acr_cluster__reg_send(reply_to, [sym("reg-ok"), nm, True])
            return acr_cluster__reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, reply_to, nm] if (_xa_m0 == sym("cmd-whereis") and (al_truthy(pidp(reply_to)) and stringp(nm))):
            res = al_map_get_or(names, nm, None)
            acr_cluster__reg_send(reply_to, [sym("whereis-reply"), nm, res])
            return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, reply_to, nm] if (_xa_m0 == sym("cmd-unregister") and (al_truthy(pidp(reply_to)) and stringp(nm))):
            old_pid = al_map_get_or(names, nm, None)
            upd = acr_cluster__reg_unbind_name(nm, state)
            if al_truthy(pidp(old_pid)):
                acr_cluster__broadcast_peers(peers, [sym("peer-unreg"), nm, old_pid])
            acr_cluster__reg_send(reply_to, [sym("unreg-ok"), nm, pidp(old_pid)])
            return acr_cluster__reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, reply_to] if (_xa_m0 == sym("cmd-nodes") and al_truthy(pidp(reply_to))):
            acr_cluster__reg_send(reply_to, [sym("nodes-reply"), cons(my_nid, map_keys(peers))])
            return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, waiter, peer_nid, peer_host, peer_reg] if (_xa_m0 == sym("cmd-add-peer") and
            (al_truthy(pidp(waiter)) and al_truthy(acr_cluster__pid_on_node(waiter, my_nid)))):
            if (al_truthy(acr_cluster__wire_id_ok(peer_nid, 1, 4294967294)) and
                (not al_equal(peer_nid, my_nid)) and
                stringp(peer_host) and
                al_truthy(pidp(peer_reg)) and
                (not al_equal(peer_reg, self())) and
                al_truthy(acr_cluster__pid_on_node(peer_reg, peer_nid)) and
                al_truthy(acr_cluster__reg_send(peer_reg, [sym("peer-hello"), my_nid, peer_host, my_port, self(), acr_cluster__names_to_alist(names), waiter]))):
                return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, map_put(pending, format_sexp(waiter), acr_cluster__pending_peer(peer_nid, peer_reg)))
            else:
                acr_cluster__reg_send(waiter, [sym("peer-connected"), None])
                return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, waiter] if (_xa_m0 == sym("cmd-cancel-peer") and
            (al_truthy(pidp(waiter)) and al_truthy(acr_cluster__pid_on_node(waiter, my_nid)))):
            return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, map_del(pending, format_sexp(waiter)))
        case [_xa_m0, waiter] if (_xa_m0 == sym("cmd-confirm-peer") and
            (al_truthy(pidp(waiter)) and al_truthy(acr_cluster__pid_on_node(waiter, my_nid)))):
            key = format_sexp(waiter)
            attempt = al_map_get_or(pending, key, None)
            if (vecp(attempt) and al_truthy(al_at(attempt, 2))):
                pupd = acr_cluster__reg_track_peer(al_at(attempt, 0), al_at(attempt, 1), peers, peer_rmons, node_rmons)
                mupd = acr_cluster__reg_merge_alist(al_at(attempt, 3), my_nid, state)
                return acr_cluster__reg_loop(my_nid, my_port, mupd, al_at(pupd, 0), al_at(pupd, 1), al_at(pupd, 2), map_del(pending, key))
            else:
                return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, from_nid, from_host, from_port, from_reg, from_alist, waiter] if (_xa_m0 == sym("peer-hello") and
            (al_truthy(acr_cluster__wire_id_ok(from_nid, 1, 4294967294)) and
                (not al_equal(from_nid, my_nid)) and
                stringp(from_host) and
                al_truthy(acr_cluster__wire_id_ok(from_port, 0, 65535)) and
                al_truthy(pidp(from_reg)) and
                al_truthy(acr_cluster__pid_on_node(from_reg, from_nid)) and
                (pairp(from_alist) or (from_alist is None)) and
                al_truthy(pidp(waiter)) and
                al_truthy(acr_cluster__pid_on_node(waiter, from_nid)))):
            if ((not (from_nid in peers)) and (from_port > 0)):
                xa_try((lambda : node_connect(from_nid, from_host, from_port)))
            if al_truthy(acr_cluster__reg_send(from_reg, [sym("peer-hello-ack"), my_nid, self(), acr_cluster__names_to_alist(names), waiter])):
                pupd = acr_cluster__reg_track_peer(from_nid, from_reg, peers, peer_rmons, node_rmons)
                mupd = acr_cluster__reg_merge_alist(from_alist, my_nid, state)
                return acr_cluster__reg_loop(my_nid, my_port, mupd, al_at(pupd, 0), al_at(pupd, 1), al_at(pupd, 2), pending)
            else:
                return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, from_nid, from_reg, from_alist, waiter] if (_xa_m0 == sym("peer-hello-ack") and
            (al_truthy(acr_cluster__wire_id_ok(from_nid, 1, 4294967294)) and
                al_truthy(pidp(from_reg)) and
                (pairp(from_alist) or (from_alist is None)) and
                al_truthy(pidp(waiter)))):
            key = format_sexp(waiter)
            attempt = al_map_get_or(pending, key, None)
            if (vecp(attempt) and
                (not al_truthy(al_at(attempt, 2))) and
                al_equal(from_nid, al_at(attempt, 0)) and
                al_equal(from_reg, al_at(attempt, 1)) and
                al_truthy(acr_cluster__reg_send(waiter, [sym("peer-connected"), True]))):
                return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, map_put(pending, key, [from_nid, from_reg, True, from_alist]))
            else:
                return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, nm, tp] if (_xa_m0 == sym("peer-reg") and (stringp(nm) and al_truthy(pidp(tp)))):
            return acr_cluster__reg_loop(my_nid, my_port, acr_cluster__reg_bind_name(nm, tp, my_nid, state), peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, nm, tp] if (_xa_m0 == sym("peer-unreg") and (stringp(nm) and al_truthy(pidp(tp)))):
            return acr_cluster__reg_loop(my_nid, my_port, (
                acr_cluster__reg_unbind_name(nm, state)
                if al_equal(al_map_get_or(names, nm, None), tp)
                else state
            ), peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, dead_pid, _reason] if (_xa_m0 == sym("down") and al_truthy(pidp(dead_pid))):
            key = acr_cluster__local_watch_key(dead_pid, my_nid)
            victims = acr_cluster__find_names_for_pid(map_keys(names), names, my_nid, key, None)
            retired = [names, al_at(state, 1), al_at(state, 2), map_del(al_at(state, 3), key)]
            upd = acr_cluster__evict_names_loop(victims, retired, peers)
            return acr_cluster__reg_loop(my_nid, my_port, upd, peers, peer_rmons, node_rmons, pending)
        case [_xa_m0, ref, dead_pid, _reason] if (_xa_m0 == sym(":down") and (numberp(ref) and al_truthy(pidp(dead_pid)))):
            rmon_names = al_at(state, 1)
            name_rmons = al_at(state, 2)
            nm = al_map_get_or(rmon_names, ref, "")
            evict_nm = (
                al_bool((ref in rmon_names)) and
                (
                    al_equal(al_map_get_or(name_rmons, nm, None), ref) and
                    al_equal(al_map_get_or(names, nm, None), dead_pid)
                )
            )
            rmon_names1 = (map_del(rmon_names, ref) if al_truthy(evict_nm) else rmon_names)
            names1 = (map_del(names, nm) if al_truthy(evict_nm) else names)
            name_rmons1 = (map_del(name_rmons, nm) if al_truthy(evict_nm) else name_rmons)
            pnid = al_map_get_or(peer_rmons, ref, -1)
            evict_peer = (
                al_bool((pnid >= 0)) and
                (
                    al_equal(al_map_get_or(node_rmons, pnid, None), ref) and
                    al_equal(al_map_get_or(peers, pnid, None), dead_pid)
                )
            )
            peer_rmons1 = (map_del(peer_rmons, ref) if al_truthy(evict_peer) else peer_rmons)
            peers1 = (map_del(peers, pnid) if al_truthy(evict_peer) else peers)
            node_rmons1 = (map_del(node_rmons, pnid) if al_truthy(evict_peer) else node_rmons)
            return acr_cluster__reg_loop(my_nid, my_port, [names1, rmon_names1, name_rmons1, al_at(state, 3)], peers1, peer_rmons1, node_rmons1, pending)
        case [_xa_m0, reply_to] if (_xa_m0 == sym("cmd-stop") and al_truthy(pidp(reply_to))):
            acr_cluster__demonitor_str_refs(map_keys(al_at(state, 2)), al_at(state, 2))
            acr_cluster__demonitor_i64_refs(map_keys(node_rmons), node_rmons)
            acr_cluster__reg_send(reply_to, [sym("stopped"), True])
            return sym("stopped")
        case _:
            return acr_cluster__reg_loop(my_nid, my_port, state, peers, peer_rmons, node_rmons, pending)

# Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
# !caps: (!net !actors !try !dyn)
def acr_cluster__cluster_start(node_id: int, port: int) -> AcrCluster__ClusterNode:
    node_listen(node_id, port)
    names: dict[str, AcrCluster__ServicePid] = {}
    rmon_names: dict[int, str] = {}
    name_rmons: dict[str, int] = {}
    local_watchers: dict[str, bool] = {}
    parent = self()
    rpid = spawn(
        (lambda : (send(parent, [sym("reg-ready"), self()]), acr_cluster__reg_loop(node_id, port, [names, rmon_names, name_rmons, local_watchers], {}, {}, {}, {}))[-1]),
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
def acr_cluster__cluster_reg_pid(cluster: AcrCluster__ClusterNode) -> AcrCluster__RegistryPid:
    return acr_cluster__clusternode_reg_pid(cluster)

# A private wire waiter bounds ACK delivery and isolates responses from later attempts.
# local
# !caps: (!actors !dyn)
def acr_cluster__await_peer[M](caller: Pid[M]) -> bool:
    ok = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda success: al_bool((not (success is None))))(head(tail(__xar_m)))
                            if (is_pair(__xar_m) and al_equal(head(__xar_m), sym("peer-connected")) and (is_pair(tail(__xar_m)) and True and (tail(tail(__xar_m)) is None)))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(5000))
    return acr_cluster__send_wire(caller, [sym("connect-result"), self(), ok])

# Connect a remote registry, publishing it only after its matching handshake ack.
# !caps: (!net !actors !dyn)
def acr_cluster__cluster_connect(cluster: AcrCluster__ClusterNode, peer_node_id: int, host: str, peer_port: int, peer_reg_pid: AcrCluster__RegistryPid) -> bool:
    reg = acr_cluster__clusternode_reg_pid(cluster)
    if ((peer_node_id < 1) or
        (peer_node_id > 4294967294) or
        al_num_eq(peer_node_id, acr_cluster__clusternode_node_id(cluster)) or
        al_equal(peer_reg_pid, reg) or
        (not al_truthy(acr_cluster__pid_on_node(peer_reg_pid, peer_node_id)))):
        return None
    else:
        _dial = node_connect(peer_node_id, host, peer_port)
        caller = self()
        waiter = spawn((lambda : acr_cluster__await_peer(caller)), None)
        _request = acr_cluster__send_wire(reg, [sym("cmd-add-peer"), waiter, peer_node_id, host, peer_reg_pid])
        ok = (
            lambda __xar_msg:
                (
                    None
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda attempt, success: al_bool((not (success is None))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))
                                if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("connect-result")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda attempt, success: al_equal(attempt, waiter))(head(tail(__xar_m)), head(tail(tail(__xar_m)))))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(6000))
        acr_cluster__send_wire(reg, [(sym("cmd-confirm-peer") if al_truthy(ok) else sym("cmd-cancel-peer")), waiter])
        return ok

# Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
# !caps: (!actors !dyn)
def acr_cluster__cluster_register[M](cluster: AcrCluster__ClusterNode, name: str, target_pid: Pid[M]) -> bool:
    acr_cluster__send_wire(acr_cluster__clusternode_reg_pid(cluster), [sym("cmd-register"), self(), name, target_pid])
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, nm, ok] if (_xa_m0 == sym("reg-ok") and al_equal(nm, name)):
                return al_bool((not (ok is None)))

# Look up the live pid (local or remote) registered under name across the cluster, or return nil.
# !caps: (!actors !dyn)
def acr_cluster__cluster_whereis[M](cluster: AcrCluster__ClusterNode, name: str) -> Pid[M] | None:
    acr_cluster__send_wire(acr_cluster__clusternode_reg_pid(cluster), [sym("cmd-whereis"), self(), name])
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, nm, res] if (_xa_m0 == sym("whereis-reply") and al_equal(nm, name)):
                if al_truthy(pidp(res)):
                    return res
                else:
                    return None

# Remove name from the cluster registry and propagate unregistration to connected peers.
# !caps: (!actors !dyn)
def acr_cluster__cluster_unregister(cluster: AcrCluster__ClusterNode, name: str) -> bool:
    acr_cluster__send_wire(acr_cluster__clusternode_reg_pid(cluster), [sym("cmd-unregister"), self(), name])
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, nm, ok] if (_xa_m0 == sym("unreg-ok") and al_equal(nm, name)):
                return al_bool((not (ok is None)))

# Return the list of currently connected live cluster node IDs (including this node).
# !caps: (!actors !dyn)
def acr_cluster__cluster_nodes(cluster: AcrCluster__ClusterNode) -> list[int]:
    acr_cluster__send_wire(acr_cluster__clusternode_reg_pid(cluster), [sym("cmd-nodes"), self()])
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
    acr_cluster__send_wire(acr_cluster__clusternode_reg_pid(cluster), [sym("cmd-stop"), self()])
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, ok] if _xa_m0 == sym("stopped"):
                return al_bool((not (ok is None)))

# Reverse the low four bytes for big-endian frame lengths using one word read or write.
# local
def acr_cluster__tls_swap_u32(n: int) -> int:
    return (al_wrap(((n & 255) << 24)) | (al_wrap(((n & 65280) << 8)) | (((n >> 8) & 65280) | (n >> 24))))

# Share one monotonic budget across the header and all payload fragments.
# local
# !caps: !io
def acr_cluster__tls_frame_deadline(timeout_ms: int) -> int:
    if (timeout_ms <= 0):
        return timeout_ms
    else:
        return al_wrap((sys_time_ns() + al_wrap(((86400000 if (timeout_ms > 86400000) else timeout_ms) * 1000000))))

# Round positive remaining time up for TLS reads, preserving poll and unlimited modes.
# local
# !caps: !io
def acr_cluster__tls_frame_ms_left(deadline: int) -> int:
    if (deadline <= 0):
        return deadline
    else:
        left = al_wrap((deadline - sys_time_ns()))
        if (left <= 0):
            return 0
        else:
            return al_wrap((al_wrap((al_wrap((left - 1)) // 1000000)) + 1))

# Read one application record without restarting the frame's timeout budget.
# local
# !caps: !io
def acr_cluster__tls_read_before[R](conn: tls.Tlsconnection, deadline: int) -> P:
    ms = acr_cluster__tls_frame_ms_left(deadline)
    if ((deadline > 0) and al_num_eq(ms, 0)):
        result = None
    else:
        result = tls.acr_tls_read(conn, ms)
    assert al_truthy(pair(tls.tlsconnection, r)), "ensures"
    return result

# Keep the last decrypted record only if it contains unread bytes.
# local
def acr_cluster__tls_cursor(buf: str, off: int, n: int) -> AcrCluster__TlsCursor:
    if al_num_eq(off, n):
        return cons("", 0)
    else:
        return cons(buf, off)

# Gather decrypted records in reverse order, then join once. Bound consecutive empty records,
# which do not advance the frame.
# local
# !caps: !io
def acr_cluster__tls_read_chunks(conn: tls.Tlsconnection, want: int, deadline: int, parts: list[str], empty_left: int) -> AcrCluster__TlsReadChunk | None:
    rd = acr_cluster__tls_read_before(conn, deadline)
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
                return acr_cluster__tls_read_chunks(next, want, deadline, parts, al_wrap((empty_left - 1)))
        elif (n < want):
            return acr_cluster__tls_read_chunks(next, al_wrap((want - n)), deadline, cons(chunk, parts), 16)
        else:
            piece = (chunk if al_num_eq(want, n) else al_sub(chunk, 0, want))
            payload = (piece if (parts is None) else bytes_concat(reverse(cons(piece, parts))))
            return cons(next, cons(payload, acr_cluster__tls_cursor(chunk, want, n)))

# Validate the decoded length before accumulating any payload. Consume buffered data in place.
# local
# !caps: !io
def acr_cluster__tls_frame_payload(conn: tls.Tlsconnection, deadline: int, want: int, buf: str, off: int) -> AcrCluster__TlsReadChunk | None:
    n = al_len(buf)
    end = al_wrap((off + want))
    if (want > 4194304):
        return None
    elif (end <= n):
        return cons(
            conn,
            cons(("" if al_num_eq(want, 0) else al_sub(buf, off, end)), acr_cluster__tls_cursor(buf, end, n))
        )
    else:
        return acr_cluster__tls_read_chunks(conn, al_wrap((end - n)), deadline, (None if al_num_eq(off, n) else [al_sub(buf, off, n)]), 16)

# Read the length at the cursor, assembling a separate header only if split across records.
# local
# !caps: !io
def acr_cluster__tls_frame_in_buffer(conn: tls.Tlsconnection, deadline: int, buf: str, off: int, empty_left: int) -> AcrCluster__TlsReadChunk | None:
    n = al_len(buf)
    have = al_wrap((n - off))
    if (have >= 4):
        return acr_cluster__tls_frame_payload(conn, deadline, acr_cluster__tls_swap_u32(bytes_u32_at(buf, off)), buf, al_wrap((off + 4)))
    elif (have > 0):
        header = acr_cluster__tls_read_chunks(conn, al_wrap((4 - have)), deadline, [al_sub(buf, off, n)], 16)
        if (header is None):
            return None
        else:
            data = tail(header)
            cursor = tail(data)
            return acr_cluster__tls_frame_payload(head(header), deadline, acr_cluster__tls_swap_u32(bytes_u32_at(head(data), 0)), head(cursor), tail(cursor))
    elif al_num_eq(empty_left, 0):
        return None
    else:
        rd = acr_cluster__tls_read_before(conn, deadline)
        if ((rd is None) or al_eq(tail(rd), sym("eof"))):
            return None
        else:
            return acr_cluster__tls_frame_in_buffer(head(rd), deadline, tail(rd), 0, al_wrap((empty_left - 1)))

# Bound the entire frame read; nil is terminal and the caller must release the socket.
# local
# !caps: !io
def acr_cluster__tls_read_frame(conn: tls.Tlsconnection, timeout_ms: int, cursor: AcrCluster__TlsCursor) -> AcrCluster__TlsReadChunk | None:
    return acr_cluster__tls_frame_in_buffer(conn, acr_cluster__tls_frame_deadline(timeout_ms), head(cursor), tail(cursor), 16)

# Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
# Packs header and payload into minimum TLS records so each frame avoids extra record crypto/syscalls.
# Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
# local
# !caps: !io
def acr_cluster__tls_write_frame(conn: tls.Tlsconnection, payload: str) -> tls.Tlsconnection | None:
    plen = al_len(payload)
    if ((plen < 0) or (plen > 4194304)):
        tls.acr_tls_close(conn)
        return None
    else:
        return tls.acr_tls_write(conn, (bytes_u32(acr_cluster__tls_swap_u32(plen)) + payload))

# Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
# Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
# local
# !caps: (!io !try !dyn)
def acr_cluster__tls_conn_loop(conn: tls.Tlsconnection, handler: Callable[[str], str], cursor: AcrCluster__TlsCursor) -> bool:
    fr = acr_cluster__tls_read_frame(conn, 30000, cursor)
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

# Bound on one accepted tunnel's TLS 1.3 server handshake, run in its own actor.
# local
def acr_cluster__tls_handshake_ms() -> int:
    return 10000

# End-to-end handshake deadline checked on each acceptor sweep, including stalled handshake writes.
# local
def acr_cluster__tls_handshake_deadline_ns() -> int:
    return 15000000000

# Maximum concurrent in-flight TLS handshakes per listener; further accepts are closed at once so a
# burst of stalled peers cannot exhaust the shared socket table or actor budget.
# local
def acr_cluster__tls_max_handshakes() -> int:
    return 64

# Accept poll interval so handshake completions, deadlines, and 'stop are serviced while idle.
# local
def acr_cluster__tls_accept_poll_ms() -> int:
    return 1000

# One field of an accept-actor list message: a tag, a socket handle, a worker pid, or a 'down reason.
type AcrCluster__TlsAccField = str | int | Pid[str]

# Accept-actor mailbox protocol: 'stop, a completed handshake's fd, or a runtime (down pid reason) notice.
type AcrCluster__TlsAccMsg = str | int | list[AcrCluster__TlsAccField]

# Track in-flight handshakes by fd and start time; index all worker connections in both directions.
@dataclass(frozen=True)
class AcrCluster__TlsAccState:
    stop: bool
    hs: dict[int, int]
    conns: dict[int, Pid[str]]
    fds: dict[Pid[str], int]
    next_sweep: int

# Complete one accepted socket's TLS 1.3 handshake off the accept loop, report completion to the
# accept actor, then serve its frames (a failed handshake or an unreportable completion closes the fd).
# local
# !caps: (!io !fs-ro !actors !try !dyn)
def acr_cluster__tls_handshake_conn(fd: int, cert_der: str, priv_seed: str, handler: Callable[[str], str], acceptor: Pid[AcrCluster__TlsAccMsg]) -> bool:
    xa_try(
        (lambda : (
            lambda conn:
                (
                    None
                    if (conn is None)
                    else (send(acceptor, fd), acr_cluster__tls_conn_loop(conn, handler, cons("", 0)))[-1]
                )
        )(tls.acr_tls_accept_fd(fd, cert_der, priv_seed, acr_cluster__tls_handshake_ms())))
    )
    return net.acr_tcp_close(fd)

# Forget a worker after its socket was closed, including any occupied handshake slot.
# local
def acr_cluster__tls_acc_remove(st: AcrCluster__TlsAccState, fd: int) -> AcrCluster__TlsAccState:
    conns = acr_cluster__tlsaccstate_conns(st)
    return acr_cluster__make_tlsaccstate(
        acr_cluster__tlsaccstate_stop(st),
        map_del(acr_cluster__tlsaccstate_hs(st), fd),
        map_del(conns, fd),
        map_del(acr_cluster__tlsaccstate_fds(st), conns.get(fd)),
        acr_cluster__tlsaccstate_next_sweep(st)
    )

# Apply a stop, handshake completion, or worker exit; close the fd even on an abnormal exit.
# local
# !caps: !io
def acr_cluster__tls_acc_apply(st: AcrCluster__TlsAccState, msg: AcrCluster__TlsAccMsg) -> AcrCluster__TlsAccState:
    match msg:
        case _xa_m0 if _xa_m0 == sym("stop"):
            return acr_cluster__tlsaccstate_with_stop(st, True)
        case [_xa_m0, p, _] if _xa_m0 == sym("down"):
            fds = acr_cluster__tlsaccstate_fds(st)
            if (al_truthy(pidp(p)) and (p in fds)):
                fd = fds.get(p)
                net.acr_tcp_close(fd)
                return acr_cluster__tls_acc_remove(st, fd)
            else:
                return st
        case _:
            if numberp(msg):
                return acr_cluster__tlsaccstate_with_hs(st, map_del(acr_cluster__tlsaccstate_hs(st), msg))
            else:
                return st

# Process messages until the mailbox empties or a stop arrives, including during accept backoff.
# local
# !caps: (!io !actors)
def acr_cluster__tls_acc_drain(st: AcrCluster__TlsAccState, wait_ms: int) -> AcrCluster__TlsAccState:
    if al_truthy(acr_cluster__tlsaccstate_stop(st)):
        return st
    else:
        m = recv_timeout(wait_ms)
        if pairp(m):
            return acr_cluster__tls_acc_drain(acr_cluster__tls_acc_apply(st, tail(m)), 0)
        else:
            return st

# Cancel a worker and close its generation-checked socket to wake any pending I/O.
# local
# !caps: (!io !actors)
def acr_cluster__tls_close_worker(p: Pid[str], fd: int) -> bool:
    sup.exit_actor(p, sym("kill"))
    return net.acr_tcp_close(fd)

# Drop closed sockets even if a down notice was lost; cancel handshakes past the cutoff.
# local
# !caps: (!io !actors)
def acr_cluster__tls_reap_conns(st: AcrCluster__TlsAccState, ks: list[int], cutoff_ns: int) -> AcrCluster__TlsAccState:
    if (ks is None):
        return st
    else:
        fd = head(ks)
        hs = acr_cluster__tlsaccstate_hs(st)
        st1 = (acr_cluster__tls_acc_remove(st, fd) if (net.acr_tcp_read_opt(fd, 0, 0) is None) else ((acr_cluster__tls_close_worker(acr_cluster__tlsaccstate_conns(st).get(fd), fd), acr_cluster__tls_acc_remove(st, fd))[-1] if ((fd in hs) and (hs.get(fd) <= cutoff_ns)) else st))
        return acr_cluster__tls_reap_conns(st1, tail(ks), cutoff_ns)

# Sweep at most once per poll interval, even while accepts are continuously ready.
# local
# !caps: (!io !actors)
def acr_cluster__tls_reap_expired(st: AcrCluster__TlsAccState) -> AcrCluster__TlsAccState:
    now = sys_time_ns()
    if (now < acr_cluster__tlsaccstate_next_sweep(st)):
        return st
    else:
        return acr_cluster__tls_reap_conns(acr_cluster__tlsaccstate_with_next_sweep(
            st,
            al_wrap((now + al_wrap((acr_cluster__tls_accept_poll_ms() * 1000000))))
        ), map_keys(acr_cluster__tlsaccstate_conns(st)), al_wrap((now - acr_cluster__tls_handshake_deadline_ns())))

# Release all accepted sockets before the accept actor exits and notifies its stopper.
# local
# !caps: (!io !actors)
def acr_cluster__tls_acc_shutdown(conns: dict[int, Pid[str]], ks: list[int]) -> bool:
    if (ks is None):
        return True
    else:
        fd = head(ks)
        acr_cluster__tls_close_worker(conns.get(fd), fd)
        return acr_cluster__tls_acc_shutdown(conns, tail(ks))

# Admit one accepted socket: close it when at the handshake cap or when spawning or monitoring its
# worker fails, otherwise start a gated, monitored handshake actor and record it.
# local
# !caps: (!io !fs-ro !actors !try !dyn)
def acr_cluster__tls_admit(st: AcrCluster__TlsAccState, fd: int, cert_der: str, priv_seed: str, handler: Callable[[str], str]) -> AcrCluster__TlsAccState:
    if (al_len(acr_cluster__tlsaccstate_hs(st)) >= acr_cluster__tls_max_handshakes()):
        net.acr_tcp_close(fd)
        return st
    else:
        me: Pid[AcrCluster__TlsAccMsg] = self()
        sr = xa_try(
            (lambda : spawn(
                (lambda : (recv(), acr_cluster__tls_handshake_conn(fd, cert_der, priv_seed, handler, me))[-1]),
                None
            ))
        )
        if (not (vecp(sr) and al_eq(al_at(sr, 0), sym("ok")))):
            net.acr_tcp_close(fd)
            return st
        else:
            w: Pid[str] = al_at(sr, 1)
            mr = xa_try((lambda : (monitor(w), send(w, sym("go")), True)[-1]))
            if (not (vecp(mr) and al_eq(al_at(mr, 0), sym("ok")))):
                sup.exit_actor(w, sym("kill"))
                net.acr_tcp_close(fd)
                return st
            else:
                return acr_cluster__make_tlsaccstate(
                    None,
                    map_put(acr_cluster__tlsaccstate_hs(st), fd, sys_time_ns()),
                    map_put(acr_cluster__tlsaccstate_conns(st), fd, w),
                    map_put(acr_cluster__tlsaccstate_fds(st), w, fd),
                    acr_cluster__tlsaccstate_next_sweep(st)
                )

# Stop accepting first, then signal cancellation and close all admitted connections.
# local
# !caps: (!io !actors)
def acr_cluster__tls_stop_acceptor(lfd: int, st: AcrCluster__TlsAccState) -> bool:
    net.acr_tcp_close(lfd)
    conns = acr_cluster__tlsaccstate_conns(st)
    return acr_cluster__tls_acc_shutdown(conns, map_keys(conns))

# Accept TCP peer connections in a green actor loop and admit one handshake + handler actor per tunnel
# (at most tls-max-handshakes handshaking at once). Continues after handshake failures and exits on
# 'stop or a closed lfd after killing every connection; transient accept failures (EMFILE) back off
# after 8 fast errors, and a 'stop arriving during that backoff is never lost.
# local
# !caps: (!io !fs-ro !actors !try !dyn)
def acr_cluster__tls_accept_loop(lfd: int, cert_der: str, priv_seed: str, handler: Callable[[str], str], fast_errs: int, st0: AcrCluster__TlsAccState) -> bool:
    st = acr_cluster__tls_acc_drain(st0, 0)
    if al_truthy(acr_cluster__tlsaccstate_stop(st)):
        return acr_cluster__tls_stop_acceptor(lfd, st)
    else:
        live = acr_cluster__tls_reap_expired(st)
        t0 = sys_time_ns()
        fd = net.acr_tcp_accept_opt(lfd, acr_cluster__tls_accept_poll_ms())
        st2 = acr_cluster__tls_acc_drain(live, 0)
        elapsed = al_wrap((sys_time_ns() - t0))
        if al_truthy(acr_cluster__tlsaccstate_stop(st2)):
            if (not (fd is None)):
                net.acr_tcp_close(fd)
            return acr_cluster__tls_stop_acceptor(lfd, st2)
        elif (net.acr_tcp_read_opt(lfd, 0, 0) is None):
            if (not (fd is None)):
                net.acr_tcp_close(fd)
            return acr_cluster__tls_stop_acceptor(lfd, st2)
        elif (not (fd is None)):
            return acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, 0, acr_cluster__tls_admit(st2, fd, cert_der, priv_seed, handler))
        elif ((elapsed < 5000000) and (fast_errs >= 8)):
            return acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, 0, acr_cluster__tls_acc_drain(st2, 20))
        else:
            return acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, (al_wrap((fast_errs + 1)) if (elapsed < 5000000) else 0), st2)

# Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
# Validates certificate, 32-byte Ed25519 private seed, and listener bind synchronously before spawning.
# !caps: (!io !fs-ro !actors !try !dyn)
def acr_cluster__cluster_tls_listen(port: int, cert_der: str, priv_seed: str, handler: Callable[[str], str]) -> AcrCluster__ClusterTlsListener:
    pub = tls.acr_tls_cert_pubkey(cert_der)
    if ((al_len(cert_der) > 262131) or (pub is None) or (not al_num_eq(al_len(pub), 32))):
        raise RuntimeError("cluster-tls-listen: invalid Ed25519 certificate")
    elif (not al_num_eq(al_len(priv_seed), 32)):
        raise RuntimeError("cluster-tls-listen: invalid Ed25519 private seed")
    else:
        lr = net.acr_tcp_listen_opt(port)
        if (lr is None):
            raise RuntimeError(("cluster-tls-listen: failed to listen on port " + str(port)))
        else:
            lfd = head(lr)
            actual_port = tail(lr)
            sr = xa_try(
                (lambda : spawn(
                    (lambda : acr_cluster__tls_accept_loop(lfd, cert_der, priv_seed, handler, 0, acr_cluster__make_tlsaccstate(None, {}, {}, {}, 0))),
                    None
                ))
            )
            if al_eq(al_at(sr, 0), sym("ok")):
                return acr_cluster__make_clustertlslistener(lfd, actual_port, cert_der, pub, al_at(sr, 1))
            else:
                net.acr_tcp_close(lfd)
                raise RuntimeError("cluster-tls-listen: could not spawn acceptor")

# Return the bound TCP port of a running ClusterTlsListener.
def acr_cluster__cluster_tls_port(listener: AcrCluster__ClusterTlsListener) -> int:
    return acr_cluster__clustertlslistener_port(listener)

# Stop the acceptor and close its sockets. Return nil if its exit is not confirmed within 5 s.
# !caps: (!io !actors !try)
def acr_cluster__cluster_tls_stop(listener: AcrCluster__ClusterTlsListener) -> bool:
    spid = acr_cluster__clustertlslistener_srv_pid(listener)
    monitor(spid)
    xa_try((lambda : send(spid, sym("stop"))))
    net.acr_tcp_close(acr_cluster__clustertlslistener_lfd(listener))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, why] if (_xa_m0 == sym("down") and al_equal(p, spid)):
                return al_bool((not al_eq(why, sym("error"))))

# Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
# Rejects any non-32-byte pin or mismatched server certificate key.
# !caps: (!io !fs-ro)
def acr_cluster__cluster_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> tls.Tlsconnection | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return tls.acr_tls_connect_pinned(host, port, expected_pub, timeout_ms)

# Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
# Rejects unexpected trailing bytes after the reply frame; nil is terminal and closes the socket cleanly.
# !caps: !io
def acr_cluster__cluster_tls_send(conn: tls.Tlsconnection, payload: str, timeout_ms: int) -> P:
    conn1 = acr_cluster__tls_write_frame(conn, payload)
    if (conn1 is None):
        result = None
    else:
        fr = acr_cluster__tls_read_frame(conn1, timeout_ms, cons("", 0))
        if (fr is None):
            tls.acr_tls_close(conn1)
            result = None
        else:
            data = tail(fr)
            cursor = tail(data)
            if al_equal(head(cursor), ""):
                result = cons(head(fr), head(data))
            else:
                tls.acr_tls_close(head(fr))
                result = None
    assert al_truthy(pair(tls.tlsconnection, str)), "ensures"
    return result

# Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket.
# !caps: !io
def acr_cluster__cluster_tls_close(conn: tls.Tlsconnection) -> bool:
    return tls.acr_tls_close(conn)

