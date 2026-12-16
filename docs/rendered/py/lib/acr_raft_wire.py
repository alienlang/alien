# [Alien pure view (python) | 36 fns, 1 structs | 0 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_raft_wire

# export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, fastputappend, make-fastputappend, fastputappend-a, fastputappend-b, fastputappend-c, fastputappend-key, fastputappend-val, pack-put-append, fpa-from, fpa-to, fpa-term, fpa-prev, fpa-round, fpa-commit, fpa-prev-term, alive-bit-p, alive-mask-all, alive-mask-set, alive-all, apply-command-res, config-cmd-p, apply-cfg-cmd, count-replicated-voters, init-leader-maps-voters, count-votes-voters, count-acked-voters, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, election-ticks-calc, node-group, chaos-hit, fill-groups-ids

import acr_raft_store as rs

# Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
type AcrRaftWire__PackedAppend = tuple[int, int]

# Flat single-entry 'put AppendEntries message shared unchanged across leader -> router -> follower hops.
@dataclass(frozen=True)
class AcrRaftWire__FastPutAppend:
    a: int
    b: int
    c: int
    key: str
    val: str

# Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
# A field outside its unsigned range selects the regular, full-width RPC instead.
def acr_raft_wire__pack_append(from_: int, to: int, term: int, ok: bool, idx: int, round: int) -> AcrRaftWire__PackedAppend | None:
    if ((from_ >= 0) and
        (from_ < 1024) and
        (to >= 0) and
        (to < 1024) and
        (term >= 0) and
        (term < 549755813888) and
        (idx >= 0) and
        (idx < 536870912) and
        (round >= 0) and
        (round < 536870912)):
        return cons(
            (al_wrap((term << 21)) | (al_wrap((to << 11)) | (al_wrap((from_ << 1)) | (1 if al_truthy(ok) else 0)))),
            (al_wrap((idx << 29)) | round)
        )
    else:
        return None

# Pack a single-entry current-term 'put AppendEntries (entry index = prev + 1, entry term = term), or nil if out of range.
def acr_raft_wire__pack_put_append(from_: int, to: int, term: int, prev: int, prev_term: int, leader_commit: int, round: int, key: str, val: str) -> AcrRaftWire__FastPutAppend | None:
    if ((from_ >= 0) and
        (from_ < 1024) and
        (to >= 0) and
        (to < 1024) and
        (term >= 0) and
        (term < 549755813888) and
        (prev >= 0) and
        (prev < 536870912) and
        (round >= 0) and
        (round < 536870912) and
        (leader_commit >= 0) and
        (leader_commit < 536870912) and
        (prev_term >= 0) and
        (prev_term < 536870912)):
        return acr_raft_wire__make_fastputappend(
            (al_wrap((term << 20)) | (al_wrap((to << 10)) | from_)),
            (al_wrap((prev << 29)) | round),
            (al_wrap((leader_commit << 29)) | prev_term),
            key,
            val
        )
    else:
        return None

# Recover source replica id from FastPutAppend word a.
def acr_raft_wire__fpa_from(a: int) -> int:
    return (a & 1023)

# Recover destination replica id from FastPutAppend word a.
def acr_raft_wire__fpa_to(a: int) -> int:
    return ((a >> 10) & 1023)

# Recover leader term (also the single entry's term) from FastPutAppend word a.
def acr_raft_wire__fpa_term(a: int) -> int:
    return (a >> 20)

# Recover prev-index (the single entry's index is prev + 1) from FastPutAppend word b.
def acr_raft_wire__fpa_prev(b: int) -> int:
    return (b >> 29)

# Recover leader heartbeat round from FastPutAppend word b.
def acr_raft_wire__fpa_round(b: int) -> int:
    return (b & 536870911)

# Recover leader commit-index from FastPutAppend word c.
def acr_raft_wire__fpa_commit(c: int) -> int:
    return (c >> 29)

# Recover prev-term from FastPutAppend word c.
def acr_raft_wire__fpa_prev_term(c: int) -> int:
    return (c & 536870911)

# True when node id is in [0, 59] and its bit is set in alive-mask.
def acr_raft_wire__alive_bit_p(mask: int, id: int) -> bool:
    return (
        al_bool((id >= 0)) and
        (al_bool((id < 59)) and al_bool((not al_num_eq((mask & al_wrap((1 << (id & 63)))), 0))))
    )

# Build a bitmask with bits [0, min(n, 59)) set for initial live dense node ids.
def acr_raft_wire__alive_mask_all(n: int) -> int:
    k = (59 if (n > 59) else (0 if (n < 0) else n))
    return al_wrap((al_wrap((1 << (k & 63))) - 1))

# Update bit id in alive-mask when id is in [0, 59].
def acr_raft_wire__alive_mask_set(mask: int, id: int, alive: bool) -> int:
    if ((id < 0) or (id >= 59)):
        return mask
    else:
        bit = al_wrap((1 << (id & 63)))
        if al_truthy(alive):
            return (mask | bit)
        else:
            return (mask & (bit ^ -1))

# Recover the original follower id for the leader's per-peer progress table.
def acr_raft_wire__packed_from(word: int) -> int:
    return ((word >> 1) & 1023)

# Recover the destination id so the router can enforce topology and chaos.
def acr_raft_wire__packed_to(word: int) -> int:
    return ((word >> 11) & 1023)

# Recover the full packed term so stale replies cannot advance commit.
def acr_raft_wire__packed_term(word: int) -> int:
    return (word >> 21)

# Recover the acceptance flag; failed replies drive replication backoff.
def acr_raft_wire__packed_ok(word: int) -> bool:
    return al_bool(al_num_eq((word & 1), 1))

# Recover the follower's acknowledged or hinted index.
def acr_raft_wire__packed_match(word: int) -> int:
    return (word >> 29)

# Recover the round for quorum-confirmed leader contact and ReadIndex.
def acr_raft_wire__packed_round(word: int) -> int:
    return (word & 536870911)

# Logical clock period in milliseconds: one heartbeat per tick on leaders.
def acr_raft_wire__tick_ms() -> int:
    return 25

# Maximum number of entries shipped in one AppendEntries RPC.
def acr_raft_wire__max_batch() -> int:
    return 128

# Applied entries retained past the snapshot before automatic compaction triggers.
def acr_raft_wire__compact_threshold() -> int:
    return 256

# Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers).
def acr_raft_wire__min_election_ticks() -> int:
    return 6

# Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
# multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
def acr_raft_wire__min_election_ticks_for(has_store: bool) -> int:
    if al_truthy(has_store):
        return 10
    else:
        return 6

# Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory).
def acr_raft_wire__election_stagger_for(has_store: bool) -> int:
    if al_truthy(has_store):
        return 4
    else:
        return 2

# Return the partition label of one node id (default 0).
def acr_raft_wire__node_group(groups: dict[int, int], id: int) -> int:
    return al_map_get_or(groups, id, 0)

# Return true when a chaos period is enabled and divides the message counter.
def acr_raft_wire__chaos_hit(every: int, counter: int) -> bool:
    return (al_bool((every > 0)) and al_bool(al_num_eq((counter % every), 0)))

# Set every node in ids to one partition label.
def acr_raft_wire__fill_groups_ids(ids: list[int], label: int, groups: dict[int, int]) -> dict[int, int]:
    if (ids is None):
        return groups
    else:
        return acr_raft_wire__fill_groups_ids(tail(ids), label, map_put(groups, head(ids), label))

# Mark node ids [id, n) alive in a liveness map.
def acr_raft_wire__alive_all(id: int, n: int, acc: dict[int, bool]) -> dict[int, bool]:
    if (id >= n):
        return acc
    else:
        return acr_raft_wire__alive_all(al_wrap((id + 1)), n, map_put(acc, id, True))

# Deterministic, staggered election timeout in ticks that shifts order across terms (wrap-safe).
def acr_raft_wire__election_ticks_calc(id: int, term: int, n: int, has_store: bool) -> int:
    slots = (n if (n > 0) else 1)
    r0 = ((id & 1152921504606846975) % slots)
    r1 = ((term & 1152921504606846975) % slots)
    return al_wrap((acr_raft_wire__min_election_ticks_for(has_store) + al_wrap((acr_raft_wire__election_stagger_for(has_store) * (al_wrap((r0 + al_wrap((3 * r1)))) % slots)))))

# Apply one replicated key/value command atomically, returning updated map and CAS status.
def acr_raft_wire__apply_command_res(kv: dict[str, str], cmd: tuple[str, str, str, str]) -> tuple[dict[str, str], bool]:
    tag = al_at(cmd, 0)
    key = al_at(cmd, 1)
    if al_eq(tag, sym("put")):
        return cons(map_put(kv, key, al_at(cmd, 2)), True)
    elif al_eq(tag, sym("del")):
        return cons((map_del(kv, key) if (key in kv) else kv), True)
    elif al_eq(tag, sym("cas")):
        if ((key in kv) and al_equal(kv.get(key), al_at(cmd, 2))):
            return cons(map_put(kv, key, al_at(cmd, 3)), True)
        else:
            return cons(kv, None)
    else:
        return cons(kv, True)

# True when command cmd is a Raft §6 membership configuration entry.
def acr_raft_wire__config_cmd_p(cmd: tuple[str, str, str, str]) -> bool:
    tag = al_at(cmd, 0)
    return (al_eq(tag, sym("cfg-add")) or al_eq(tag, sym("cfg-rem")))

# Apply one config entry to voter list vs.
def acr_raft_wire__apply_cfg_cmd(vs: list[int], cmd: tuple[str, str, str, str]) -> list[int]:
    tag = al_at(cmd, 0)
    nid = rs.parse_node_id(al_at(cmd, 1))
    if (nid < 0):
        return vs
    elif al_eq(tag, sym("cfg-add")):
        return rs.voters_add(vs, nid)
    elif al_eq(tag, sym("cfg-rem")):
        return rs.voters_rem(vs, nid)
    else:
        return vs

# Count voters in vs whose match-index is at least idx (leader counts itself only if in vs).
def acr_raft_wire__count_replicated_voters(vs: list[int], idx: int, leader_id: int, leader_last: int, match_map: dict[int, int], acc: int) -> int:
    if (vs is None):
        return acc
    else:
        id = head(vs)
        mi = (leader_last if al_num_eq(id, leader_id) else al_map_get_or(match_map, id, 0))
        return acr_raft_wire__count_replicated_voters(tail(vs), idx, leader_id, leader_last, match_map, (al_wrap((acc + 1)) if (mi >= idx) else acc))

# Initialize leader next-index and match-index maps for every voter in vs.
def acr_raft_wire__init_leader_maps_voters(vs: list[int], next_val: int, ni: dict[int, int], mi: dict[int, int]) -> tuple[dict[int, int], dict[int, int]]:
    if (vs is None):
        return cons(ni, mi)
    else:
        return acr_raft_wire__init_leader_maps_voters(tail(vs), next_val, map_put(ni, head(vs), next_val), map_put(mi, head(vs), 0))

# Count votes granted by members of vs.
def acr_raft_wire__count_votes_voters(vs: list[int], votes: dict[int, bool], acc: int) -> int:
    if (vs is None):
        return acc
    else:
        return acr_raft_wire__count_votes_voters(tail(vs), votes, (al_wrap((acc + 1)) if al_truthy(al_map_get_or(votes, head(vs), None)) else acc))

# Count voters in vs (self included if in vs) that acknowledged a heartbeat round >= round.
def acr_raft_wire__count_acked_voters(vs: list[int], self_id: int, acked: dict[int, int], round: int, acc: int) -> int:
    if (vs is None):
        return acc
    else:
        id = head(vs)
        return acr_raft_wire__count_acked_voters(tail(vs), self_id, acked, round, (
            al_wrap((acc + 1))
            if (al_num_eq(id, self_id) or (al_map_get_or(acked, id, 0) >= round))
            else acc
        ))

