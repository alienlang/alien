# [Alien pure view (python) | 91 fns, 8 structs | 32 effectful]
# effects: spawn=1
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated
from typing import Literal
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_swim

# export: swimconfig, swimmember, swimrumor, swimmsg, swimreply, swimpid, swimstate, swimstatus, swimphase, swimping, swimack, swimpingreq, swimindirectping, swimindirectack, swimgossip, swimjoinhello, make-swimconfig, make-swimrumor, swimmember-id, swimmember-node-pid, swimmember-status, swimmember-incarnation, swimmember-since-ns, swim-default-config, swim-start, swim-start-opts, swim-join, swim-members, swim-alive-members, swim-gossip-state, swim-get-state, swim-inject-suspect, swim-crash-node, swim-stop, swim-incarnation-max, swim-dead-cap, swim-relay-cap, swim-dead-retention-ns, swim-state-new, swim-state-handle, swim-state-tick, swim-state-members, swim-state-member, swim-state-incarnation, swim-state-probe-phase, swim-state-probe-target, swim-state-probe-seq, swim-state-relay-count, swim-state-next-tick-ns

import acr_crdt as crdt

# Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof.
type AcrSwim__SwimStatus = Literal["alive", "suspect", "dead"]

# Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK.
type AcrSwim__SwimPhase = Literal["idle", "direct", "indirect"]

# Positive protocol timing in milliseconds (a zero period or timeout would spin the detector).
type AcrSwim__SwimMs = Annotated[int, "refine ms: (> ms 0)"]

# Non-negative peer count for indirect-probe helpers and gossip fanout.
type AcrSwim__SwimFanout = Annotated[int, "refine k: (>= k 0)"]

# Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max).
type AcrSwim__SwimInc = Annotated[int, "refine n: (and (>= n 0) (<= n 1152921504606846975))"]

# Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts).
@dataclass(frozen=True)
class AcrSwim__SwimConfig:
    period_ms: AcrSwim__SwimMs
    ack_timeout_ms: AcrSwim__SwimMs
    indirect_timeout_ms: AcrSwim__SwimMs
    suspect_timeout_ms: AcrSwim__SwimMs
    indirect_k: AcrSwim__SwimFanout
    gossip_fanout: AcrSwim__SwimFanout

# Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE).
@dataclass(frozen=True)
class AcrSwim__SwimMember:
    id: str
    node_pid: Pid[AcrSwim__SwimMsg]
    status: AcrSwim__SwimStatus
    incarnation: AcrSwim__SwimInc
    since_ns: int

# Compact membership rumor piggybacked on SWIM protocol messages.
@dataclass(frozen=True)
class AcrSwim__SwimRumor:
    id: str
    node_pid: Pid[AcrSwim__SwimMsg]
    status: str
    incarnation: int

# Active failure-detector probe tracking for the current probe phase.
@dataclass(frozen=True)
class AcrSwim__SwimProbe:
    phase: AcrSwim__SwimPhase
    seq: int
    target_id: str
    target_pid: Pid[AcrSwim__SwimMsg] | None
    deadline_ns: int

# Outstanding ping-req relay accepted by this node as an indirect-probe helper.
@dataclass(frozen=True)
class AcrSwim__SwimRelay:
    seq: int
    target_id: str
    target_pid: Pid[AcrSwim__SwimMsg]
    requester: Pid[AcrSwim__SwimMsg]
    deadline_ns: int

# Synchronous replies sent by a SWIM node actor back to API callers.
@dataclass(frozen=True)
class AcrSwim__SwimOk:
    from_: Pid[AcrSwim__SwimMsg]

@dataclass(frozen=True)
class AcrSwim__SwimRejected:
    from_: Pid[AcrSwim__SwimMsg]
    reason: str

@dataclass(frozen=True)
class AcrSwim__SwimMembersAns:
    from_: Pid[AcrSwim__SwimMsg]
    members: list[AcrSwim__SwimMember]

@dataclass(frozen=True)
class AcrSwim__SwimAliveAns:
    from_: Pid[AcrSwim__SwimMsg]
    alive: list[str]

@dataclass(frozen=True)
class AcrSwim__SwimStateAns:
    from_: Pid[AcrSwim__SwimMsg]
    val: crdt.Crdtval | None

@dataclass(frozen=True)
class AcrSwim__SwimStopped:
    from_: Pid[AcrSwim__SwimMsg]

AcrSwim__SwimReply = AcrSwim__SwimOk | AcrSwim__SwimRejected | AcrSwim__SwimMembersAns | AcrSwim__SwimAliveAns | AcrSwim__SwimStateAns | AcrSwim__SwimStopped

# Typed protocol and control messages handled by a SWIM node actor.
@dataclass(frozen=True)
class AcrSwim__SwimPing:
    seq: int
    from_id: str
    from_pid: Pid[AcrSwim__SwimMsg]
    rumors: list[AcrSwim__SwimRumor]
    crdt_wire: dict[str, str]

@dataclass(frozen=True)
class AcrSwim__SwimAck:
    seq: int
    from_id: str
    from_pid: Pid[AcrSwim__SwimMsg]
    rumors: list[AcrSwim__SwimRumor]
    crdt_wire: dict[str, str]

@dataclass(frozen=True)
class AcrSwim__SwimPingReq:
    seq: int
    target_id: str
    target_pid: Pid[AcrSwim__SwimMsg]
    requester: Pid[AcrSwim__SwimMsg]
    rumors: list[AcrSwim__SwimRumor]

@dataclass(frozen=True)
class AcrSwim__SwimIndirectPing:
    seq: int
    from_pid: Pid[AcrSwim__SwimMsg]
    requester: Pid[AcrSwim__SwimMsg]

@dataclass(frozen=True)
class AcrSwim__SwimIndirectAck:
    seq: int
    target_id: str
    target_pid: Pid[AcrSwim__SwimMsg]
    requester: Pid[AcrSwim__SwimMsg]

@dataclass(frozen=True)
class AcrSwim__SwimGossip:
    rumors: list[AcrSwim__SwimRumor]
    crdt_wire: dict[str, str]

@dataclass(frozen=True)
class AcrSwim__SwimJoinReq:
    seed: Pid[AcrSwim__SwimMsg]
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimJoinHello:
    from_id: str
    from_pid: Pid[AcrSwim__SwimMsg]
    incarnation: int
    rumors: list[AcrSwim__SwimRumor]
    crdt_wire: dict[str, str]

@dataclass(frozen=True)
class AcrSwim__SwimMembersReq:
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimAliveReq:
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimUpdateCrdt:
    key: str
    val: crdt.Crdtval
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimGetCrdt:
    key: str
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimInjectSuspect:
    target_id: str
    incarnation: int
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimCrash:
    reply_to: Pid[AcrSwim__SwimReply]

@dataclass(frozen=True)
class AcrSwim__SwimStop:
    reply_to: Pid[AcrSwim__SwimReply]

AcrSwim__SwimMsg = AcrSwim__SwimPing | AcrSwim__SwimAck | AcrSwim__SwimPingReq | AcrSwim__SwimIndirectPing | AcrSwim__SwimIndirectAck | AcrSwim__SwimGossip | AcrSwim__SwimJoinReq | AcrSwim__SwimJoinHello | AcrSwim__SwimMembersReq | AcrSwim__SwimAliveReq | AcrSwim__SwimUpdateCrdt | AcrSwim__SwimGetCrdt | AcrSwim__SwimInjectSuspect | AcrSwim__SwimCrash | AcrSwim__SwimStop

# Typed handle to a running SWIM node actor.
type AcrSwim__SwimPid = Pid[AcrSwim__SwimMsg]

# Full immutable state threaded through the tail-recursive SWIM actor loop.
@dataclass(frozen=True)
class AcrSwim__SwimState:
    id: str
    me: AcrSwim__SwimPid
    cfg: AcrSwim__SwimConfig
    incarnation: int
    members: dict[str, AcrSwim__SwimMember]
    crdts: dict[str, crdt.Crdtval]
    probe: AcrSwim__SwimProbe
    next_seq: int
    next_probe_ns: int
    rng: int
    relays: list[AcrSwim__SwimRelay]
    next_tick_ns: int
    probe_cursor: str

# Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped.
def acr_swim__swim_incarnation_max() -> int:
    return 1152921504606846975

# Maximum DEAD tombstones retained in the membership table (oldest retired first).
def acr_swim__swim_dead_cap() -> int:
    return 256

# Maximum outstanding ping-req relays a helper tracks; further requests are dropped.
def acr_swim__swim_relay_cap() -> int:
    return 64

# DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow.
def acr_swim__swim_dead_retention_ns(cfg: AcrSwim__SwimConfig) -> int:
    ms0 = acr_swim__swimconfig_suspect_timeout_ms(cfg)
    ms = (0 if (ms0 <= 0) else (2882303761 if (ms0 > 2882303761) else ms0))
    return al_wrap((al_wrap((20 * ms)) * 1000000))

# Return default SWIM protocol timings suitable for local and emulated clusters.
def acr_swim__swim_default_config() -> AcrSwim__SwimConfig:
    return acr_swim__make_swimconfig(40, 60, 80, 300, 3, 3)

# Construct an idle SwimProbe sentinel.
# local
def acr_swim__idle_probe() -> AcrSwim__SwimProbe:
    return acr_swim__make_swimprobe(sym("idle"), 0, "", None, 0)

# Emit one SwimState construction, copying all fields not explicitly replaced by an update.
# macro
def acr_swim__swim_copy_state(st, *updates):
    field_value = (lambda self, field, xs: (tail(field) if (xs is None) else (head(tail(head(xs))) if al_eq(head(field), head(head(xs))) else self(self, field, tail(xs)))))
    fields = (lambda self, xs, acc: (
        reverse(acc)
        if (xs is None)
        else self(self, tail(xs), cons(field_value(field_value, head(xs), updates), acc))
    ))
    return [sym("make-swimstate"), *(fields(fields, [[sym("id"), sym("swimstate-id"), st], [sym("me"), sym("swimstate-me"), st], [sym("cfg"), sym("swimstate-cfg"), st], [sym("incarnation"), sym("swimstate-incarnation"), st], [sym("members"), sym("swimstate-members"), st], [sym("crdts"), sym("swimstate-crdts"), st], [sym("probe"), sym("swimstate-probe"), st], [sym("next-seq"), sym("swimstate-next-seq"), st], [sym("next-probe-ns"), sym("swimstate-next-probe-ns"), st], [sym("rng"), sym("swimstate-rng"), st], [sym("relays"), sym("swimstate-relays"), st], [sym("next-tick-ns"), sym("swimstate-next-tick-ns"), st], [sym("probe-cursor"), sym("swimstate-probe-cursor"), st]], None))]

# Replace the membership map without changing other state.
# local
def acr_swim__with_members(st: AcrSwim__SwimState, m: dict[str, AcrSwim__SwimMember]) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, members(m))

# Commit the new incarnation and membership map together during self-refutation.
# local
def acr_swim__with_inc_members(st: AcrSwim__SwimState, inc: int, m: dict[str, AcrSwim__SwimMember]) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, incarnation(inc), members(m))

# Replace the local CRDT map after a gossip merge or update.
# local
def acr_swim__with_crdts(st: AcrSwim__SwimState, cm: dict[str, crdt.Crdtval]) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, crdts(cm))

# Replace the outstanding probe record.
# local
def acr_swim__with_probe(st: AcrSwim__SwimState, pr: AcrSwim__SwimProbe) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, probe(pr))

# Advance the stored PRNG state.
# local
def acr_swim__with_rng(st: AcrSwim__SwimState, rng: int) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, rng(rng))

# Replace the outstanding ping-req relays.
# local
def acr_swim__with_relays(st: AcrSwim__SwimState, rs: list[AcrSwim__SwimRelay]) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, relays(rs))

# Record the probe, next sequence and deadline, and PRNG state for a new round.
# local
def acr_swim__with_probe_round(st: AcrSwim__SwimState, pr: AcrSwim__SwimProbe, seq: int, next_p: int, rng: int) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, probe(pr), next_seq(seq), next_probe_ns(next_p), rng(rng))

# Advance the round-robin probe cursor to the last probed member.
# local
def acr_swim__with_cursor(st: AcrSwim__SwimState, c: str) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, probe_cursor(c))

# Set the monotonic deadline for the next tick.
# local
def acr_swim__with_next_tick(st: AcrSwim__SwimState, t_ns: int) -> AcrSwim__SwimState:
    return acr_swim__swim_copy_state(st, next_tick_ns(t_ns))

# Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
# since the low bits of a power-of-two LCG have tiny periods).
# local
def acr_swim__next_rng(seed: int) -> int:
    return (al_wrap((al_wrap((seed * 1103515245)) + 12345)) & 2147483647)

# Compute an initial non-zero PRNG seed from node id bytes.
# local
def acr_swim__hash_str_loop(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        if al_num_eq(acc, 0):
            return 1
        else:
            return acc
    else:
        return acr_swim__hash_str_loop(s, al_wrap((i + 1)), n, (al_wrap((al_wrap((acc * 33)) + al_at(s, i))) & 2147483647))

# Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored).
# local
def acr_swim__rumor_status(st: str) -> AcrSwim__SwimStatus | None:
    __xar_case_k = st
    if al_equal(__xar_case_k, sym("alive")):
        return sym("alive")
    elif al_equal(__xar_case_k, sym("suspect")):
        return sym("suspect")
    elif al_equal(__xar_case_k, sym("dead")):
        return sym("dead")
    else:
        return None

# Precedence rank of a member status (alive < suspect < dead) for equal-incarnation merges.
# local
def acr_swim__status_rank(st: AcrSwim__SwimStatus) -> int:
    __xar_case_k = st
    if al_equal(__xar_case_k, sym("alive")):
        return 0
    elif al_equal(__xar_case_k, sym("suspect")):
        return 1
    elif al_equal(__xar_case_k, sym("dead")):
        return 2
    else:
        return None

# Convert non-negative milliseconds to nanoseconds, clamped against 61-bit fixnum overflow.
# local
def acr_swim__ms_to_ns(ms: int) -> int:
    if (ms <= 0):
        return 0
    elif (ms > 57646075230):
        return 57646075230000000
    else:
        return al_wrap((ms * 1000000))

# Return the minimum of two fixnums.
# local
def acr_swim__fx_min(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Collect all SwimMember records from map m over keys ks.
# local
def acr_swim__collect_members_loop(ks: list[str], m: dict[str, AcrSwim__SwimMember], acc: list[AcrSwim__SwimMember]) -> list[AcrSwim__SwimMember]:
    if (ks is None):
        return acc
    else:
        return acr_swim__collect_members_loop(tail(ks), m, cons(m.get(head(ks)), acc))

# Collect ids of all members currently in 'alive status.
# local
def acr_swim__collect_alive_ids_loop(ks: list[str], m: dict[str, AcrSwim__SwimMember], acc: list[str]) -> list[str]:
    if (ks is None):
        return acc
    else:
        mb = m.get(head(ks))
        return acr_swim__collect_alive_ids_loop(tail(ks), m, (
            cons(acr_swim__swimmember_id(mb), acc)
            if al_eq(acr_swim__swimmember_status(mb), sym("alive"))
            else acc
        ))

# Build a rumor list snapshot from the current membership map.
# local
def acr_swim__build_rumors_loop(ks: list[str], m: dict[str, AcrSwim__SwimMember], acc: list[AcrSwim__SwimRumor]) -> list[AcrSwim__SwimRumor]:
    if (ks is None):
        return acc
    else:
        mb = m.get(head(ks))
        return acr_swim__build_rumors_loop(tail(ks), m, cons(
            acr_swim__make_swimrumor(
                acr_swim__swimmember_id(mb),
                acr_swim__swimmember_node_pid(mb),
                acr_swim__swimmember_status(mb),
                acr_swim__swimmember_incarnation(mb)
            ),
            acc
        ))

# Build full membership rumor snapshot for piggybacking.
# local
def acr_swim__state_rumors(st: AcrSwim__SwimState) -> list[AcrSwim__SwimRumor]:
    m = acr_swim__swimstate_members(st)
    return acr_swim__build_rumors_loop(map_keys(m), m, None)

# Encode all local CRDT states into a wire map (key -> encoded string).
# local
def acr_swim__encode_crdts_loop(ks: list[str], cm: dict[str, crdt.Crdtval], acc: dict[str, str]) -> dict[str, str]:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return acr_swim__encode_crdts_loop(tail(ks), cm, map_put(acc, k, crdt.crdt_encode(cm.get(k))))

# Produce wire-encoded snapshot of all CRDT keys on this node.
# local
def acr_swim__state_crdt_wire(st: AcrSwim__SwimState) -> dict[str, str]:
    cm = acr_swim__swimstate_crdts(st)
    return acr_swim__encode_crdts_loop(map_keys(cm), cm, {})

# Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped).
# local
def acr_swim__merge_crdt_wire_loop(ks: list[str], wire: dict[str, str], cm: dict[str, crdt.Crdtval]) -> dict[str, crdt.Crdtval]:
    if (ks is None):
        return cm
    else:
        k = head(ks)
        dec = crdt.crdt_decode(wire.get(k))
        if (dec is None):
            return acr_swim__merge_crdt_wire_loop(tail(ks), wire, cm)
        else:
            nv = (crdt.crdt_merge(cm.get(k), dec) if (k in cm) else dec)
            return acr_swim__merge_crdt_wire_loop(tail(ks), wire, map_put(cm, k, nv))

# Merge an incoming CRDT wire map into SwimState.
# local
def acr_swim__merge_crdt_wire(st: AcrSwim__SwimState, wire: dict[str, str]) -> AcrSwim__SwimState:
    ks = map_keys(wire)
    if (ks is None):
        return st
    else:
        return acr_swim__with_crdts(st, acr_swim__merge_crdt_wire_loop(ks, wire, acr_swim__swimstate_crdts(st)))

# Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2.
# local
def acr_swim__collect_peers_loop(ks: list[str], m: dict[str, AcrSwim__SwimMember], skip1: str, skip2: str, only_alive: bool, acc: list[AcrSwim__SwimMember]) -> list[AcrSwim__SwimMember]:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        mb = m.get(k)
        st = acr_swim__swimmember_status(mb)
        ok = (
            (
                (al_eq(st, sym("alive")) if al_truthy(only_alive) else al_bool((not al_eq(st, sym("dead")))))
                if (not al_equal(k, skip2))
                else None
            )
            if (not al_equal(k, skip1))
            else None
        )
        return acr_swim__collect_peers_loop(tail(ks), m, skip1, skip2, only_alive, (cons(mb, acc) if al_truthy(ok) else acc))

# Return the nth element of a non-empty SwimMember list (0-indexed).
# local
def acr_swim__nth_member(xs: list[AcrSwim__SwimMember], idx: int) -> AcrSwim__SwimMember:
    if ((idx <= 0) or (tail(xs) is None)):
        return head(xs)
    else:
        return acr_swim__nth_member(tail(xs), al_wrap((idx - 1)))

# Remove the element at idx from a SwimMember list.
# local
def acr_swim__remove_nth_member(xs: list[AcrSwim__SwimMember], idx: int, acc: list[AcrSwim__SwimMember]) -> list[AcrSwim__SwimMember]:
    if (xs is None):
        return acc
    elif al_num_eq(idx, 0):
        if (acc is None):
            return tail(xs)
        else:
            return acr_swim__remove_nth_member(tail(xs), -1, acc)
    else:
        return acr_swim__remove_nth_member(tail(xs), al_wrap((idx - 1)), cons(head(xs), acc))

# Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng).
# local
def acr_swim__pick_k_members(pool: list[AcrSwim__SwimMember], k: int, rng: int, acc: list[AcrSwim__SwimMember]) -> tuple[list[AcrSwim__SwimMember], int]:
    plen = al_len(pool)
    if ((k <= 0) or al_num_eq(plen, 0)):
        return cons(acc, rng)
    else:
        r1 = acr_swim__next_rng(rng)
        idx = (al_wrap((r1 // 65536)) % plen)
        chosen = acr_swim__nth_member(pool, idx)
        rest = acr_swim__remove_nth_member(pool, idx, None)
        return acr_swim__pick_k_members(rest, al_wrap((k - 1)), r1, cons(chosen, acc))

# Send a SwimMsg to each member in xs.
# local
# !caps: !actors
def acr_swim__send_to_members(xs: list[AcrSwim__SwimMember], msg: AcrSwim__SwimMsg) -> bool:
    if (xs is None):
        return True
    else:
        send(acr_swim__swimmember_node_pid(head(xs)), msg)
        return acr_swim__send_to_members(tail(xs), msg)

# Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng.
# local
# !caps: !actors
def acr_swim__gossip_to_peers(st: AcrSwim__SwimState, rumors: list[AcrSwim__SwimRumor], wire: dict[str, str], fanout: int) -> int:
    peers = acr_swim__collect_peers_loop(map_keys(acr_swim__swimstate_members(st)), acr_swim__swimstate_members(st), acr_swim__swimstate_id(st), "", None, None)
    picked = acr_swim__pick_k_members(peers, fanout, acr_swim__swimstate_rng(st), None)
    acr_swim__send_to_members(head(picked), AcrSwim__SwimGossip(rumors, wire))
    return tail(picked)

# Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE.
# local
# !caps: !actors
def acr_swim__refute_self(st: AcrSwim__SwimState, rinc: int) -> AcrSwim__SwimState:
    my_id = acr_swim__swimstate_id(st)
    new_inc = al_wrap((rinc + 1))
    self_mb = acr_swim__make_swimmember(my_id, acr_swim__swimstate_me(st), sym("alive"), new_inc, 0)
    m2 = map_put(acr_swim__swimstate_members(st), my_id, self_mb)
    st2 = acr_swim__with_inc_members(st, new_inc, m2)
    refute_rumor = acr_swim__make_swimrumor(my_id, acr_swim__swimstate_me(st), sym("alive"), new_inc)
    rng2 = acr_swim__gossip_to_peers(st2, [refute_rumor], acr_swim__state_crdt_wire(st2), al_wrap((1 + al_len(map_keys(m2)))))
    return acr_swim__with_rng(st2, rng2)

# Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
# ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
# record starts a fresh since-ns timer.
# local
# !caps: !actors
def acr_swim__apply_rumor(st: AcrSwim__SwimState, r: AcrSwim__SwimRumor, now: int) -> AcrSwim__SwimState:
    rst = acr_swim__rumor_status(acr_swim__swimrumor_status(r))
    rinc = acr_swim__swimrumor_incarnation(r)
    if ((rst is None) or (rinc < 0) or (rinc > acr_swim__swim_incarnation_max())):
        return st
    else:
        return acr_swim__apply_known_rumor(st, r, rst, rinc, now)

# Merge a rumor whose status and incarnation were already validated by apply-rumor.
# local
# !caps: !actors
def acr_swim__apply_known_rumor(st: AcrSwim__SwimState, r: AcrSwim__SwimRumor, rst: AcrSwim__SwimStatus, rinc: AcrSwim__SwimInc, now: int) -> AcrSwim__SwimState:
    my_id = acr_swim__swimstate_id(st)
    rid = acr_swim__swimrumor_id(r)
    rpid = acr_swim__swimrumor_node_pid(r)
    if al_equal(rid, my_id):
        if ((not al_eq(rst, sym("alive"))) and
            (rinc >= acr_swim__swimstate_incarnation(st)) and
            (rinc < acr_swim__swim_incarnation_max())):
            return acr_swim__refute_self(st, rinc)
        else:
            return st
    else:
        members = acr_swim__swimstate_members(st)
        since = (0 if al_eq(rst, sym("alive")) else now)
        if (not (rid in members)):
            if al_eq(rst, sym("dead")):
                return st
            else:
                return acr_swim__with_members(st, map_put(members, rid, acr_swim__make_swimmember(rid, rpid, rst, rinc, since)))
        else:
            cur = members.get(rid)
            cur_inc = acr_swim__swimmember_incarnation(cur)
            wins = (
                al_bool((rinc > cur_inc)) or
                (
                    al_bool(al_num_eq(rinc, cur_inc)) and
                    al_bool((acr_swim__status_rank(rst) > acr_swim__status_rank(acr_swim__swimmember_status(cur))))
                )
            )
            if al_truthy(wins):
                return acr_swim__with_members(st, map_put(members, rid, acr_swim__make_swimmember(rid, rpid, rst, rinc, since)))
            else:
                return st

# Apply a list of SwimRumors sequentially into SwimState.
# local
# !caps: !actors
def acr_swim__apply_rumors(st: AcrSwim__SwimState, rs: list[AcrSwim__SwimRumor], now: int) -> AcrSwim__SwimState:
    if (rs is None):
        return st
    else:
        return acr_swim__apply_rumors(acr_swim__apply_rumor(st, head(rs), now), tail(rs), now)

# Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged.
# local
# !caps: !actors
def acr_swim__mark_suspect(st: AcrSwim__SwimState, target_id: str, now: int) -> AcrSwim__SwimState:
    members = acr_swim__swimstate_members(st)
    if (not (target_id in members)):
        return st
    else:
        cur = members.get(target_id)
        if (not al_eq(acr_swim__swimmember_status(cur), sym("alive"))):
            return st
        else:
            inc = acr_swim__swimmember_incarnation(cur)
            tpid = acr_swim__swimmember_node_pid(cur)
            st2 = acr_swim__with_members(st, map_put(members, target_id, acr_swim__make_swimmember(target_id, tpid, sym("suspect"), inc, now)))
            rumor = acr_swim__make_swimrumor(target_id, tpid, sym("suspect"), inc)
            rng2 = acr_swim__gossip_to_peers(st2, [rumor], acr_swim__state_crdt_wire(st2), acr_swim__swimconfig_gossip_fanout(acr_swim__swimstate_cfg(st2)))
            return acr_swim__with_rng(st2, rng2)

# Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors.
# local
def acr_swim__promote_suspects_loop(ks: list[str], m: dict[str, AcrSwim__SwimMember], my_id: str, now: int, sus_tmo_ns: int, promoted: list[AcrSwim__SwimRumor]) -> tuple[dict[str, AcrSwim__SwimMember], list[AcrSwim__SwimRumor]]:
    if (ks is None):
        return cons(m, promoted)
    else:
        k = head(ks)
        mb = m.get(k)
        if ((not al_equal(k, my_id)) and
            al_eq(acr_swim__swimmember_status(mb), sym("suspect")) and
            (al_wrap((now - acr_swim__swimmember_since_ns(mb))) >= sus_tmo_ns)):
            mb2 = acr_swim__make_swimmember(
                k,
                acr_swim__swimmember_node_pid(mb),
                sym("dead"),
                acr_swim__swimmember_incarnation(mb),
                now
            )
            r = acr_swim__make_swimrumor(
                k,
                acr_swim__swimmember_node_pid(mb),
                sym("dead"),
                acr_swim__swimmember_incarnation(mb)
            )
            return acr_swim__promote_suspects_loop(tail(ks), map_put(m, k, mb2), my_id, now, sus_tmo_ns, cons(r, promoted))
        else:
            return acr_swim__promote_suspects_loop(tail(ks), m, my_id, now, sus_tmo_ns, promoted)

# Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors.
# local
# !caps: !actors
def acr_swim__check_suspect_timeouts(st: AcrSwim__SwimState, now: int) -> AcrSwim__SwimState:
    sus_ns = acr_swim__ms_to_ns(acr_swim__swimconfig_suspect_timeout_ms(acr_swim__swimstate_cfg(st)))
    m = acr_swim__swimstate_members(st)
    res = acr_swim__promote_suspects_loop(map_keys(m), m, acr_swim__swimstate_id(st), now, sus_ns, None)
    dead_rs = tail(res)
    if (dead_rs is None):
        return st
    else:
        st2 = acr_swim__with_members(st, head(res))
        rng2 = acr_swim__gossip_to_peers(st2, dead_rs, acr_swim__state_crdt_wire(st2), acr_swim__swimconfig_gossip_fanout(acr_swim__swimstate_cfg(st2)))
        return acr_swim__with_rng(st2, rng2)

# Remove DEAD records (other than self) that have been dead for at least retention-ns.
# local
def acr_swim__drop_expired_dead(ks: list[str], m: dict[str, AcrSwim__SwimMember], my_id: str, now: int, retention_ns: int) -> dict[str, AcrSwim__SwimMember]:
    if (ks is None):
        return m
    else:
        k = head(ks)
        mb = m.get(k)
        return acr_swim__drop_expired_dead(tail(ks), (
            map_del(m, k)
            if ((not al_equal(k, my_id)) and
                al_eq(acr_swim__swimmember_status(mb), sym("dead")) and
                (al_wrap((now - acr_swim__swimmember_since_ns(mb))) >= retention_ns))
            else m
        ), my_id, now, retention_ns)

# Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id).
# local
def acr_swim__oldest_dead_loop(ks: list[str], m: dict[str, AcrSwim__SwimMember], cnt: int, best_id: str, best_ns: int) -> tuple[int, str]:
    if (ks is None):
        return cons(cnt, best_id)
    else:
        mb = m.get(head(ks))
        if al_eq(acr_swim__swimmember_status(mb), sym("dead")):
            if (al_num_eq(cnt, 0) or (acr_swim__swimmember_since_ns(mb) < best_ns)):
                return acr_swim__oldest_dead_loop(tail(ks), m, al_wrap((cnt + 1)), head(ks), acr_swim__swimmember_since_ns(mb))
            else:
                return acr_swim__oldest_dead_loop(tail(ks), m, al_wrap((cnt + 1)), best_id, best_ns)
        else:
            return acr_swim__oldest_dead_loop(tail(ks), m, cnt, best_id, best_ns)

# Retire the oldest DEAD records until at most swim-dead-cap tombstones remain.
# local
def acr_swim__cap_dead(m: dict[str, AcrSwim__SwimMember]) -> dict[str, AcrSwim__SwimMember]:
    r = acr_swim__oldest_dead_loop(map_keys(m), m, 0, "", 0)
    if (head(r) <= acr_swim__swim_dead_cap()):
        return m
    else:
        return acr_swim__cap_dead(map_del(m, tail(r)))

# Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded.
# local
def acr_swim__retire_dead(st: AcrSwim__SwimState, now: int) -> AcrSwim__SwimState:
    m = acr_swim__swimstate_members(st)
    m2 = acr_swim__cap_dead(acr_swim__drop_expired_dead(map_keys(m), m, acr_swim__swimstate_id(st), now, acr_swim__swim_dead_retention_ns(acr_swim__swimstate_cfg(st))))
    if al_num_eq(al_len(map_keys(m2)), al_len(map_keys(m))):
        return st
    else:
        return acr_swim__with_members(st, m2)

# Keep only relays whose deadline has not passed.
# local
def acr_swim__live_relays(rs: list[AcrSwim__SwimRelay], now: int, acc: list[AcrSwim__SwimRelay]) -> list[AcrSwim__SwimRelay]:
    if (rs is None):
        return acc
    elif (now < acr_swim__swimrelay_deadline_ns(head(rs))):
        return acr_swim__live_relays(tail(rs), now, cons(head(rs), acc))
    else:
        return acr_swim__live_relays(tail(rs), now, acc)

# Drop expired ping-req relays.
# local
def acr_swim__expire_relays(st: AcrSwim__SwimState, now: int) -> AcrSwim__SwimState:
    if (acr_swim__swimstate_relays(st) is None):
        return st
    else:
        return acr_swim__with_relays(st, acr_swim__live_relays(acr_swim__swimstate_relays(st), now, None))

# Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1).
# local
def acr_swim__ns_add(a: int, b: int) -> int:
    mx = acr_swim__swim_incarnation_max()
    if (b <= 0):
        return a
    elif (a >= al_wrap((mx - b))):
        return mx
    else:
        return al_wrap((a + b))

# Overflow-safe non-negative nanosecond difference deadline - now saturated at 2^60 - 1 (0 when deadline <= now).
# local
def acr_swim__ns_rem(deadline: int, now: int) -> int:
    if (deadline <= now):
        return 0
    elif ((deadline >= 0) and (now < 0)):
        mx = acr_swim__swim_incarnation_max()
        neg_now = (
            acr_swim__swim_incarnation_max()
            if al_num_eq(now, -1152921504606846976)
            else al_wrap((0 - now))
        )
        if (deadline >= al_wrap((mx - neg_now))):
            return mx
        else:
            return al_wrap((deadline + neg_now))
    else:
        return al_wrap((deadline - now))

# Escalate an expired direct probe to ping-req via up to indirect-k alive helpers, or suspect the
# target at once when no helper (or no target pid) is available.
# local
# !caps: !actors
def acr_swim__escalate_direct_probe(st: AcrSwim__SwimState, pr: AcrSwim__SwimProbe, now: int) -> AcrSwim__SwimState:
    tid = acr_swim__swimprobe_target_id(pr)
    tpid = acr_swim__swimprobe_target_pid(pr)
    cfg = acr_swim__swimstate_cfg(st)
    helpers = acr_swim__collect_peers_loop(map_keys(acr_swim__swimstate_members(st)), acr_swim__swimstate_members(st), acr_swim__swimstate_id(st), tid, True, None)
    picked = acr_swim__pick_k_members(helpers, acr_swim__swimconfig_indirect_k(cfg), acr_swim__swimstate_rng(st), None)
    chosen = head(picked)
    if ((chosen is None) or (tpid is None)):
        return acr_swim__with_probe(acr_swim__mark_suspect(st, tid, now), acr_swim__idle_probe())
    else:
        acr_swim__send_to_members(chosen, AcrSwim__SwimPingReq(
            acr_swim__swimprobe_seq(pr),
            tid,
            tpid,
            acr_swim__swimstate_me(st),
            acr_swim__state_rumors(st)
        ))
        return acr_swim__with_rng(acr_swim__with_probe(st, acr_swim__make_swimprobe(
            sym("indirect"),
            acr_swim__swimprobe_seq(pr),
            tid,
            tpid,
            acr_swim__ns_add(now, acr_swim__ms_to_ns(acr_swim__swimconfig_indirect_timeout_ms(cfg)))
        )), tail(picked))

# Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
# target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
# local
# !caps: !actors
def acr_swim__check_probe_timeout(st: AcrSwim__SwimState, now: int) -> AcrSwim__SwimState:
    pr = acr_swim__swimstate_probe(st)
    pending = al_bool((now < acr_swim__swimprobe_deadline_ns(pr)))
    __xar_case_k = acr_swim__swimprobe_phase(pr)
    if al_equal(__xar_case_k, sym("idle")):
        return st
    elif al_equal(__xar_case_k, sym("direct")):
        if al_truthy(pending):
            return st
        else:
            return acr_swim__escalate_direct_probe(st, pr, now)
    elif al_equal(__xar_case_k, sym("indirect")):
        if al_truthy(pending):
            return st
        else:
            return acr_swim__with_probe(acr_swim__mark_suspect(st, acr_swim__swimprobe_target_id(pr), now), acr_swim__idle_probe())
    else:
        return None

# Compare two strings bytewise starting at index i; returns t iff a < b.
# local
def acr_swim__str_lt_at(a: str, b: str, i: int, la: int, lb: int) -> bool:
    if (al_num_eq(i, la) and al_num_eq(i, lb)):
        return None
    elif al_num_eq(i, la):
        return True
    elif al_num_eq(i, lb):
        return None
    elif (al_at(a, i) < al_at(b, i)):
        return True
    elif (al_at(a, i) > al_at(b, i)):
        return None
    else:
        return acr_swim__str_lt_at(a, b, al_wrap((i + 1)), la, lb)

# Strict lexicographic bytewise less-than on strings.
# local
def acr_swim__str_lt(a: str, b: str) -> bool:
    return acr_swim__str_lt_at(a, b, 0, al_len(a), al_len(b))

# Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
# so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
# local
def acr_swim__rr_pick(ms: list[AcrSwim__SwimMember], cursor: str, succ: str, has_succ: bool, least: str) -> str:
    if (ms is None):
        if al_truthy(has_succ):
            return succ
        else:
            return least
    else:
        id = acr_swim__swimmember_id(head(ms))
        if (al_truthy(acr_swim__str_lt(cursor, id)) and
            ((not al_truthy(has_succ)) or al_truthy(acr_swim__str_lt(id, succ)))):
            return acr_swim__rr_pick(tail(ms), cursor, id, True, (id if al_truthy(acr_swim__str_lt(id, least)) else least))
        else:
            return acr_swim__rr_pick(tail(ms), cursor, succ, has_succ, (id if al_truthy(acr_swim__str_lt(id, least)) else least))

# Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due.
# local
# !caps: !actors
def acr_swim__maybe_start_probe(st: AcrSwim__SwimState, now: int) -> AcrSwim__SwimState:
    pr = acr_swim__swimstate_probe(st)
    cfg = acr_swim__swimstate_cfg(st)
    if ((not al_eq(acr_swim__swimprobe_phase(pr), sym("idle"))) or
        (now < acr_swim__swimstate_next_probe_ns(st))):
        return st
    else:
        next_p = acr_swim__ns_add(now, acr_swim__ms_to_ns(acr_swim__swimconfig_period_ms(cfg)))
        members = acr_swim__swimstate_members(st)
        peers = acr_swim__collect_peers_loop(map_keys(members), members, acr_swim__swimstate_id(st), "", None, None)
        if (peers is None):
            return acr_swim__with_probe_round(st, pr, acr_swim__swimstate_next_seq(st), next_p, acr_swim__swimstate_rng(st))
        else:
            tid = acr_swim__rr_pick(peers, acr_swim__swimstate_probe_cursor(st), "", None, acr_swim__swimmember_id(head(peers)))
            tpid = acr_swim__swimmember_node_pid(members.get(tid))
            seq = acr_swim__swimstate_next_seq(st)
            rumors = acr_swim__state_rumors(st)
            wire = acr_swim__state_crdt_wire(st)
            _ = send(
                tpid,
                AcrSwim__SwimPing(seq, acr_swim__swimstate_id(st), acr_swim__swimstate_me(st), rumors, wire)
            )
            st1 = acr_swim__with_probe_round(acr_swim__with_cursor(st, tid), acr_swim__make_swimprobe(
                sym("direct"),
                seq,
                tid,
                tpid,
                acr_swim__ns_add(now, acr_swim__ms_to_ns(acr_swim__swimconfig_ack_timeout_ms(cfg)))
            ), (1 if (seq >= acr_swim__swim_incarnation_max()) else al_wrap((seq + 1))), next_p, acr_swim__swimstate_rng(st))
            rng2 = acr_swim__gossip_to_peers(st1, rumors, wire, acr_swim__swimconfig_gossip_fanout(cfg))
            return acr_swim__with_rng(st1, rng2)

# Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms].
# local
def acr_swim__next_wait_ms(st: AcrSwim__SwimState, now: int) -> int:
    cfg = acr_swim__swimstate_cfg(st)
    cap = acr_swim__swimconfig_period_ms(cfg)
    d_probe = acr_swim__ns_rem(acr_swim__swimstate_next_probe_ns(st), now)
    pr = acr_swim__swimstate_probe(st)
    d_ns = (
        d_probe
        if al_eq(acr_swim__swimprobe_phase(pr), sym("idle"))
        else acr_swim__fx_min(d_probe, acr_swim__ns_rem(acr_swim__swimprobe_deadline_ns(pr), now))
    )
    ms = al_wrap((d_ns // 1000000))
    if (ms <= 5):
        return 5
    elif (ms > cap):
        return cap
    else:
        return ms

# Run one protocol tick at monotonic time now: promote suspects, retire DEAD records, expire relays,
# check probe deadlines, start the next probe, and schedule the next tick deadline.
# !caps: !actors
def acr_swim__swim_state_tick(st: AcrSwim__SwimState, now: int) -> AcrSwim__SwimState:
    st1 = acr_swim__check_suspect_timeouts(st, now)
    st2 = acr_swim__retire_dead(st1, now)
    st3 = acr_swim__expire_relays(st2, now)
    st4 = acr_swim__check_probe_timeout(st3, now)
    st5 = acr_swim__maybe_start_probe(st4, now)
    return acr_swim__with_next_tick(st5, acr_swim__ns_add(now, acr_swim__ms_to_ns(acr_swim__next_wait_ms(st5, now))))

# Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns.
# local
def acr_swim__wait_until_ms(deadline_ns: int, now: int) -> int:
    d = acr_swim__ns_rem(deadline_ns, now)
    if (d <= 0):
        return 0
    else:
        q = al_wrap((d // 1000000))
        if al_num_eq((d % 1000000), 0):
            return q
        else:
            return al_wrap((q + 1))

# Handle a direct SwimPing: merge piggybacked state and reply with an ACK carrying our snapshot.
# local
# !caps: !actors
def acr_swim__on_ping(st: AcrSwim__SwimState, seq: int, from_id: str, from_pid: AcrSwim__SwimPid, rumors: list[AcrSwim__SwimRumor], wire: dict[str, str], now: int) -> AcrSwim__SwimState:
    st1 = acr_swim__apply_rumors(st, rumors, now)
    st2 = acr_swim__apply_rumor(st1, acr_swim__make_swimrumor(from_id, from_pid, sym("alive"), 0), now)
    st3 = acr_swim__merge_crdt_wire(st2, wire)
    send(
        from_pid,
        AcrSwim__SwimAck(
            seq,
            acr_swim__swimstate_id(st3),
            acr_swim__swimstate_me(st3),
            acr_swim__state_rumors(st3),
            acr_swim__state_crdt_wire(st3)
        )
    )
    return st3

# Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target.
# local
# !caps: !actors
def acr_swim__on_ack(st: AcrSwim__SwimState, seq: int, from_id: str, from_pid: AcrSwim__SwimPid, rumors: list[AcrSwim__SwimRumor], wire: dict[str, str], now: int) -> AcrSwim__SwimState:
    st1 = acr_swim__apply_rumors(st, rumors, now)
    st2 = acr_swim__apply_rumor(st1, acr_swim__make_swimrumor(from_id, from_pid, sym("alive"), 0), now)
    st3 = acr_swim__merge_crdt_wire(st2, wire)
    pr = acr_swim__swimstate_probe(st3)
    if ((not al_eq(acr_swim__swimprobe_phase(pr), sym("idle"))) and
        al_num_eq(acr_swim__swimprobe_seq(pr), seq) and
        al_equal(acr_swim__swimprobe_target_id(pr), from_id) and
        al_equal(acr_swim__swimprobe_target_pid(pr), from_pid)):
        return acr_swim__with_probe(st3, acr_swim__idle_probe())
    else:
        return st3

# Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf.
# local
# !caps: !actors
def acr_swim__on_ping_req(st: AcrSwim__SwimState, seq: int, target_id: str, target_pid: AcrSwim__SwimPid, requester: AcrSwim__SwimPid, rumors: list[AcrSwim__SwimRumor], now: int) -> AcrSwim__SwimState:
    st1 = acr_swim__apply_rumors(st, rumors, now)
    if (al_len(acr_swim__swimstate_relays(st1)) >= acr_swim__swim_relay_cap()):
        return st1
    else:
        dl = acr_swim__ns_add(now, acr_swim__ms_to_ns(acr_swim__swimconfig_indirect_timeout_ms(acr_swim__swimstate_cfg(st1))))
        send(target_pid, AcrSwim__SwimIndirectPing(seq, acr_swim__swimstate_me(st1), requester))
        return acr_swim__with_relays(st1, cons(
            acr_swim__make_swimrelay(seq, target_id, target_pid, requester, dl),
            acr_swim__swimstate_relays(st1)
        ))

# Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester).
# local
def acr_swim__relay_matches(r: AcrSwim__SwimRelay, seq: int, target_id: str, target_pid: AcrSwim__SwimPid, requester: AcrSwim__SwimPid) -> bool:
    return (
        al_bool(al_num_eq(acr_swim__swimrelay_seq(r), seq)) and
        (
            al_equal(acr_swim__swimrelay_target_id(r), target_id) and
            (
                al_equal(acr_swim__swimrelay_target_pid(r), target_pid) and
                al_equal(acr_swim__swimrelay_requester(r), requester)
            )
        )
    )

# Reverse-append a relay list onto tail.
# local
def acr_swim__rev_append_relays(xs: list[AcrSwim__SwimRelay], tail_2: list[AcrSwim__SwimRelay]) -> list[AcrSwim__SwimRelay]:
    if (xs is None):
        return tail_2
    else:
        return acr_swim__rev_append_relays(tail(xs), cons(head(xs), tail_2))

# Remove the first relay matching an indirect ACK, returning (found . remaining-relays).
# local
def acr_swim__take_relay(rs: list[AcrSwim__SwimRelay], seq: int, target_id: str, target_pid: AcrSwim__SwimPid, requester: AcrSwim__SwimPid, acc: list[AcrSwim__SwimRelay]) -> tuple[bool, list[AcrSwim__SwimRelay]]:
    if (rs is None):
        return cons(None, acc)
    elif al_truthy(acr_swim__relay_matches(head(rs), seq, target_id, target_pid, requester)):
        return cons(True, acr_swim__rev_append_relays(acc, tail(rs)))
    else:
        return acr_swim__take_relay(tail(rs), seq, target_id, target_pid, requester, cons(head(rs), acc))

# Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay.
# local
# !caps: !actors
def acr_swim__on_indirect_ack(st: AcrSwim__SwimState, seq: int, target_id: str, target_pid: AcrSwim__SwimPid, requester: AcrSwim__SwimPid) -> AcrSwim__SwimState:
    r = acr_swim__take_relay(acr_swim__swimstate_relays(st), seq, target_id, target_pid, requester, None)
    if (not al_truthy(head(r))):
        return st
    else:
        st1 = acr_swim__with_relays(st, tail(r))
        send(
            requester,
            AcrSwim__SwimAck(
                seq,
                target_id,
                target_pid,
                acr_swim__state_rumors(st1),
                acr_swim__state_crdt_wire(st1)
            )
        )
        return st1

# Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot.
# local
# !caps: !actors
def acr_swim__on_join_hello(st: AcrSwim__SwimState, from_id: str, from_pid: AcrSwim__SwimPid, inc: int, rumors: list[AcrSwim__SwimRumor], wire: dict[str, str], now: int) -> AcrSwim__SwimState:
    st1 = acr_swim__apply_rumors(st, rumors, now)
    st2 = acr_swim__apply_rumor(st1, acr_swim__make_swimrumor(from_id, from_pid, sym("alive"), inc), now)
    st3 = acr_swim__merge_crdt_wire(st2, wire)
    all_rumors = acr_swim__state_rumors(st3)
    all_wire = acr_swim__state_crdt_wire(st3)
    send(from_pid, AcrSwim__SwimGossip(all_rumors, all_wire))
    return acr_swim__with_rng(st3, acr_swim__gossip_to_peers(st3, all_rumors, all_wire, acr_swim__swimconfig_gossip_fanout(acr_swim__swimstate_cfg(st3))))

# Apply one peer protocol message to st at monotonic time now (control messages are ignored).
# !caps: !actors
def acr_swim__swim_state_handle(st: AcrSwim__SwimState, msg: AcrSwim__SwimMsg, now: int) -> AcrSwim__SwimState:
    match msg:
        case AcrSwim__SwimPing(seq, from_id, from_pid, rumors, wire):
            return acr_swim__on_ping(st, seq, from_id, from_pid, rumors, wire, now)
        case AcrSwim__SwimAck(seq, from_id, from_pid, rumors, wire):
            return acr_swim__on_ack(st, seq, from_id, from_pid, rumors, wire, now)
        case AcrSwim__SwimPingReq(seq, target_id, target_pid, requester, rumors):
            return acr_swim__on_ping_req(st, seq, target_id, target_pid, requester, rumors, now)
        case AcrSwim__SwimIndirectPing(seq, from_pid, requester):
            send(
                from_pid,
                AcrSwim__SwimIndirectAck(seq, acr_swim__swimstate_id(st), acr_swim__swimstate_me(st), requester)
            )
            return st
        case AcrSwim__SwimIndirectAck(seq, target_id, target_pid, requester):
            return acr_swim__on_indirect_ack(st, seq, target_id, target_pid, requester)
        case AcrSwim__SwimGossip(rumors, wire):
            return acr_swim__merge_crdt_wire(acr_swim__apply_rumors(st, rumors, now), wire)
        case AcrSwim__SwimJoinHello(from_id, from_pid, inc, rumors, wire):
            return acr_swim__on_join_hello(st, from_id, from_pid, inc, rumors, wire, now)
        case _:
            return st

# Create a fresh single-member SwimState for node id with handle me at monotonic time now.
def acr_swim__swim_state_new(id: str, me: AcrSwim__SwimPid, cfg: AcrSwim__SwimConfig, now: int) -> AcrSwim__SwimState:
    p = acr_swim__ns_add(now, acr_swim__ms_to_ns(acr_swim__swimconfig_period_ms(cfg)))
    return acr_swim__make_swimstate(
        id,
        me,
        cfg,
        0,
        map_put({}, id, acr_swim__make_swimmember(id, me, sym("alive"), 0, 0)),
        {},
        acr_swim__idle_probe(),
        1,
        p,
        acr_swim__hash_str_loop(id, 0, al_len(id), 5381),
        None,
        p,
        ""
    )

# Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st.
def acr_swim__swim_state_members(st: AcrSwim__SwimState) -> list[AcrSwim__SwimMember]:
    m = acr_swim__swimstate_members(st)
    return acr_swim__collect_members_loop(map_keys(m), m, None)

# Membership record for id in st, or nil when unknown or retired.
def acr_swim__swim_state_member(st: AcrSwim__SwimState, id: str) -> AcrSwim__SwimMember | None:
    m = acr_swim__swimstate_members(st)
    if (id in m):
        return m.get(id)
    else:
        return None

# Current self incarnation of st.
def acr_swim__swim_state_incarnation(st: AcrSwim__SwimState) -> int:
    return acr_swim__swimstate_incarnation(st)

# Phase of the active probe in st ('idle, 'direct, or 'indirect).
def acr_swim__swim_state_probe_phase(st: AcrSwim__SwimState) -> AcrSwim__SwimPhase:
    return acr_swim__swimprobe_phase(acr_swim__swimstate_probe(st))

# Target id of the active probe in st ("" when idle).
def acr_swim__swim_state_probe_target(st: AcrSwim__SwimState) -> str:
    return acr_swim__swimprobe_target_id(acr_swim__swimstate_probe(st))

# Sequence number of the active probe in st (0 when idle).
def acr_swim__swim_state_probe_seq(st: AcrSwim__SwimState) -> int:
    return acr_swim__swimprobe_seq(acr_swim__swimstate_probe(st))

# Number of outstanding ping-req relays tracked by st.
def acr_swim__swim_state_relay_count(st: AcrSwim__SwimState) -> int:
    return al_len(acr_swim__swimstate_relays(st))

# Monotonic deadline (ns) at which st's next protocol tick is due.
def acr_swim__swim_state_next_tick_ns(st: AcrSwim__SwimState) -> int:
    return acr_swim__swimstate_next_tick_ns(st)

# Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
# the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
# local
# !caps: (!io !actors)
def acr_swim__swim_loop(st: AcrSwim__SwimState) -> str:
    now = sys_time_ns()
    st0 = (acr_swim__swim_state_tick(st, now) if (now >= acr_swim__swimstate_next_tick_ns(st)) else st)
    wait_ms = acr_swim__wait_until_ms(acr_swim__swimstate_next_tick_ns(st0), now)
    __xar_msg = recv_timeout(wait_ms)  # recv-match
    if __xar_msg is None:
        return acr_swim__swim_loop(st0)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrSwim__SwimPing(seq, from_id, from_pid, rumors, wire):
                return acr_swim__swim_loop(acr_swim__on_ping(st0, seq, from_id, from_pid, rumors, wire, sys_time_ns()))
            case AcrSwim__SwimAck(seq, from_id, from_pid, rumors, wire):
                return acr_swim__swim_loop(acr_swim__on_ack(st0, seq, from_id, from_pid, rumors, wire, sys_time_ns()))
            case AcrSwim__SwimPingReq(seq, target_id, target_pid, requester, rumors):
                return acr_swim__swim_loop(acr_swim__on_ping_req(st0, seq, target_id, target_pid, requester, rumors, sys_time_ns()))
            case AcrSwim__SwimIndirectPing(seq, from_pid, requester):
                send(
                    from_pid,
                    AcrSwim__SwimIndirectAck(seq, acr_swim__swimstate_id(st0), acr_swim__swimstate_me(st0), requester)
                )
                return acr_swim__swim_loop(st0)
            case AcrSwim__SwimIndirectAck(seq, target_id, target_pid, requester):
                return acr_swim__swim_loop(acr_swim__on_indirect_ack(st0, seq, target_id, target_pid, requester))
            case AcrSwim__SwimGossip(rumors, wire):
                return acr_swim__swim_loop(acr_swim__merge_crdt_wire(acr_swim__apply_rumors(st0, rumors, sys_time_ns()), wire))
            case AcrSwim__SwimJoinReq(seed, reply_to):
                send(
                    seed,
                    AcrSwim__SwimJoinHello(
                        acr_swim__swimstate_id(st0),
                        acr_swim__swimstate_me(st0),
                        acr_swim__swimstate_incarnation(st0),
                        acr_swim__state_rumors(st0),
                        acr_swim__state_crdt_wire(st0)
                    )
                )
                send(reply_to, AcrSwim__SwimOk(acr_swim__swimstate_me(st0)))
                return acr_swim__swim_loop(st0)
            case AcrSwim__SwimJoinHello(from_id, from_pid, inc, rumors, wire):
                return acr_swim__swim_loop(acr_swim__on_join_hello(st0, from_id, from_pid, inc, rumors, wire, sys_time_ns()))
            case AcrSwim__SwimMembersReq(reply_to):
                send(
                    reply_to,
                    AcrSwim__SwimMembersAns(acr_swim__swimstate_me(st0), acr_swim__swim_state_members(st0))
                )
                return acr_swim__swim_loop(st0)
            case AcrSwim__SwimAliveReq(reply_to):
                m = acr_swim__swimstate_members(st0)
                send(
                    reply_to,
                    AcrSwim__SwimAliveAns(
                        acr_swim__swimstate_me(st0),
                        acr_swim__collect_alive_ids_loop(map_keys(m), m, None)
                    )
                )
                return acr_swim__swim_loop(st0)
            case AcrSwim__SwimUpdateCrdt(key, val, reply_to):
                cm = acr_swim__swimstate_crdts(st0)
                if ((key in cm) and (not al_truthy(crdt.crdt_same_variant(cm.get(key), val)))):
                    send(
                        reply_to,
                        AcrSwim__SwimRejected(acr_swim__swimstate_me(st0), "incompatible CRDT variant for key")
                    )
                    return acr_swim__swim_loop(st0)
                else:
                    nv = (crdt.crdt_merge(cm.get(key), val) if (key in cm) else val)
                    st1 = acr_swim__with_crdts(st0, map_put(cm, key, nv))
                    rng2 = acr_swim__gossip_to_peers(st1, acr_swim__state_rumors(st1), acr_swim__state_crdt_wire(st1), acr_swim__swimconfig_gossip_fanout(acr_swim__swimstate_cfg(st1)))
                    send(reply_to, AcrSwim__SwimOk(acr_swim__swimstate_me(st1)))
                    return acr_swim__swim_loop(acr_swim__with_rng(st1, rng2))
            case AcrSwim__SwimGetCrdt(key, reply_to):
                cm = acr_swim__swimstate_crdts(st0)
                v = (cm.get(key) if (key in cm) else None)
                send(reply_to, AcrSwim__SwimStateAns(acr_swim__swimstate_me(st0), v))
                return acr_swim__swim_loop(st0)
            case AcrSwim__SwimInjectSuspect(target_id, inc, reply_to):
                m = acr_swim__swimstate_members(st0)
                if (target_id in m):
                    tpid = acr_swim__swimmember_node_pid(m.get(target_id))
                    rumor = acr_swim__make_swimrumor(target_id, tpid, sym("suspect"), inc)
                    st1 = acr_swim__apply_rumor(st0, rumor, sys_time_ns())
                    all_peers = acr_swim__collect_peers_loop(map_keys(acr_swim__swimstate_members(st1)), acr_swim__swimstate_members(st1), acr_swim__swimstate_id(st1), "", None, None)
                    acr_swim__send_to_members(all_peers, AcrSwim__SwimGossip([rumor], {}))
                    send(reply_to, AcrSwim__SwimOk(acr_swim__swimstate_me(st1)))
                    return acr_swim__swim_loop(st1)
                else:
                    send(reply_to, AcrSwim__SwimOk(acr_swim__swimstate_me(st0)))
                    return acr_swim__swim_loop(st0)
            case AcrSwim__SwimCrash(reply_to):
                send(reply_to, AcrSwim__SwimOk(acr_swim__swimstate_me(st0)))
                return sym("crashed")
            case AcrSwim__SwimStop(reply_to):
                send(reply_to, AcrSwim__SwimStopped(acr_swim__swimstate_me(st0)))
                return sym("stopped")

# Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
# local
# !caps: !actors
def acr_swim____acr_rt_pid_alive[M](p: Pid[M]) -> bool:
    _s = self()
    if al_eq(p, _s):
        return True
    else:
        return pidp(p)

# Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors).
# local
# !caps: !actors
def acr_swim__swim_await_reply(node: AcrSwim__SwimPid, slice: int, rem: int) -> AcrSwim__SwimReply | None:
    w = (rem if (rem < slice) else slice)
    got = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda from_: AcrSwim__SwimOk(from_))(__xar_m.from_)
                            if (isinstance(__xar_m, AcrSwim__SwimOk) and (lambda from_: al_equal(from_, node))(__xar_m.from_))
                            else (
                                (lambda from_, why: AcrSwim__SwimRejected(from_, why))(__xar_m.from_, __xar_m.reason)
                                if (isinstance(__xar_m, AcrSwim__SwimRejected) and (lambda from_, why: al_equal(from_, node))(__xar_m.from_, __xar_m.reason))
                                else (
                                    (lambda from_, ms: AcrSwim__SwimMembersAns(from_, ms))(__xar_m.from_, __xar_m.members)
                                    if (isinstance(__xar_m, AcrSwim__SwimMembersAns) and (lambda from_, ms: al_equal(from_, node))(__xar_m.from_, __xar_m.members))
                                    else (
                                        (lambda from_, ids: AcrSwim__SwimAliveAns(from_, ids))(__xar_m.from_, __xar_m.alive)
                                        if (isinstance(__xar_m, AcrSwim__SwimAliveAns) and (lambda from_, ids: al_equal(from_, node))(__xar_m.from_, __xar_m.alive))
                                        else (
                                            (lambda from_, v: AcrSwim__SwimStateAns(from_, v))(__xar_m.from_, __xar_m.val)
                                            if (isinstance(__xar_m, AcrSwim__SwimStateAns) and (lambda from_, v: al_equal(from_, node))(__xar_m.from_, __xar_m.val))
                                            else (
                                                (lambda from_: AcrSwim__SwimStopped(from_))(__xar_m.from_)
                                                if (isinstance(__xar_m, AcrSwim__SwimStopped) and (lambda from_: al_equal(from_, node))(__xar_m.from_))
                                                else None
                                            )
                                        )
                                    )
                                )
                            )
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(w))
    if (not (got is None)):
        return got
    elif (al_wrap((rem - w)) <= 0):
        return None
    elif al_truthy(acr_swim____acr_rt_pid_alive(node)):
        return acr_swim__swim_await_reply(node, (al_wrap((slice * 2)) if (slice < 250) else 500), al_wrap((rem - w)))
    else:
        __xar_msg = recv_timeout(0)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrSwim__SwimOk(from_) if al_equal(from_, node):
                    return AcrSwim__SwimOk(from_)
                case AcrSwim__SwimRejected(from_, why) if al_equal(from_, node):
                    return AcrSwim__SwimRejected(from_, why)
                case AcrSwim__SwimMembersAns(from_, ms) if al_equal(from_, node):
                    return AcrSwim__SwimMembersAns(from_, ms)
                case AcrSwim__SwimAliveAns(from_, ids) if al_equal(from_, node):
                    return AcrSwim__SwimAliveAns(from_, ids)
                case AcrSwim__SwimStateAns(from_, v) if al_equal(from_, node):
                    return AcrSwim__SwimStateAns(from_, v)
                case AcrSwim__SwimStopped(from_) if al_equal(from_, node):
                    return AcrSwim__SwimStopped(from_)

# Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node).
# local
# !caps: !actors
def acr_swim__swim_rpc(node: AcrSwim__SwimPid, msg: AcrSwim__SwimMsg) -> AcrSwim__SwimReply | None:
    if (not al_truthy(acr_swim____acr_rt_pid_alive(node))):
        return None
    else:
        send(node, msg)
        return acr_swim__swim_await_reply(node, 25, 5000)

# Start a new SWIM node actor with custom SwimConfig timings.
# !caps: (!io !actors)
def acr_swim__swim_start_opts(id: str, cfg: AcrSwim__SwimConfig) -> AcrSwim__SwimPid:
    return spawn(
        (lambda : acr_swim__swim_loop(acr_swim__swim_state_new(id, self(), cfg, sys_time_ns()))),
        None
    )

# Start a new SWIM node actor using default protocol timings.
# !caps: (!io !actors)
def acr_swim__swim_start(id: str) -> AcrSwim__SwimPid:
    return acr_swim__swim_start_opts(id, acr_swim__swim_default_config())

# Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement).
# !caps: !actors
def acr_swim__swim_join(node: AcrSwim__SwimPid, seed: AcrSwim__SwimPid) -> bool:
    rep = acr_swim__swim_rpc(node, AcrSwim__SwimJoinReq(seed, self()))
    if (rep is None):
        return None
    else:
        match rep:
            case AcrSwim__SwimOk(_):
                return True
            case _:
                return None

# Query all known membership records (ALIVE, SUSPECT, DEAD) on node.
# !caps: !actors
def acr_swim__swim_members(node: AcrSwim__SwimPid) -> list[AcrSwim__SwimMember]:
    rep = acr_swim__swim_rpc(node, AcrSwim__SwimMembersReq(self()))
    if (rep is None):
        return None
    else:
        match rep:
            case AcrSwim__SwimMembersAns(_, ms):
                return ms
            case _:
                return None

# Query the ids of all members currently considered ALIVE by node.
# !caps: !actors
def acr_swim__swim_alive_members(node: AcrSwim__SwimPid) -> list[str]:
    rep = acr_swim__swim_rpc(node, AcrSwim__SwimAliveReq(self()))
    if (rep is None):
        return None
    else:
        match rep:
            case AcrSwim__SwimAliveAns(_, ids):
                return ids
            case _:
                return None

# Merge a local CRDT update under key on node and disseminate it; nil when the key already holds a
# different CRDT variant (the update is rejected) or the node does not answer.
# !caps: !actors
def acr_swim__swim_gossip_state(node: AcrSwim__SwimPid, key: str, val: crdt.Crdtval) -> bool:
    rep = acr_swim__swim_rpc(node, AcrSwim__SwimUpdateCrdt(key, val, self()))
    if (rep is None):
        return None
    else:
        match rep:
            case AcrSwim__SwimOk(_):
                return True
            case _:
                return None

# Retrieve the current merged CRDT value for key on node, or nil if absent.
# !caps: !actors
def acr_swim__swim_get_state(node: AcrSwim__SwimPid, key: str) -> crdt.Crdtval | None:
    rep = acr_swim__swim_rpc(node, AcrSwim__SwimGetCrdt(key, self()))
    if (rep is None):
        return None
    else:
        match rep:
            case AcrSwim__SwimStateAns(_, v):
                return v
            case _:
                return None

# Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation.
# !caps: !actors
def acr_swim__swim_inject_suspect(node: AcrSwim__SwimPid, target_id: str, incarnation: int) -> bool:
    rep = acr_swim__swim_rpc(node, AcrSwim__SwimInjectSuspect(target_id, incarnation, self()))
    if (rep is None):
        return None
    else:
        match rep:
            case AcrSwim__SwimOk(_):
                return True
            case _:
                return None

# Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice.
# !caps: !actors
def acr_swim__swim_crash_node(node: AcrSwim__SwimPid) -> bool:
    if (not al_truthy(acr_swim____acr_rt_pid_alive(node))):
        return None
    else:
        me = self()
        monitor(node)
        send(node, AcrSwim__SwimCrash(me))
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrSwim__SwimOk(from_) if al_equal(from_, node):
                    __xar_msg_2 = recv_timeout(2000)  # recv-match
                    if __xar_msg_2 is None:
                        None
                    else:
                        __xar_m_2 = __xar_msg_2[1]
                        match __xar_m_2:
                            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, node)):
                                True
                    return True
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, node)):
                    return None

# Gracefully shut down a SWIM node actor, waiting for confirmation and its DOWN notice (zero stale mail).
# !caps: !actors
def acr_swim__swim_stop(node: AcrSwim__SwimPid) -> bool:
    if (not al_truthy(acr_swim____acr_rt_pid_alive(node))):
        return None
    else:
        me = self()
        monitor(node)
        send(node, AcrSwim__SwimStop(me))
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrSwim__SwimStopped(from_) if al_equal(from_, node):
                    __xar_msg_2 = recv_timeout(2000)  # recv-match
                    if __xar_msg_2 is None:
                        None
                    else:
                        __xar_m_2 = __xar_msg_2[1]
                        match __xar_m_2:
                            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, node)):
                                True
                    return True
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, node)):
                    return None

