# [Alien pure view (python) | 16 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_raft_wire

# export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, node-group, chaos-hit, fill-groups-ids

# Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
type AcrRaftWire__PackedAppend = tuple[int, int]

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

