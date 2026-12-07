// [Alien pure view (js) | 16 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_raft_wire

// export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, node-group, chaos-hit, fill-groups-ids

/** Two immediate fixnums use ACR's inline pair transport without a wire encode or decode. */
/** @typedef {[bigint, bigint]} AcrRaftWire__PackedAppend */

/**
 * Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
 * A field outside its unsigned range selects the regular, full-width RPC instead.
 */
/** @param {bigint} from @param {bigint} to @param {bigint} term @param {boolean} ok @param {bigint} idx @param {bigint} round @returns {(AcrRaftWire__PackedAppend | null)} */
function acr_raft_wire__packAppend(from, to, term, ok, idx, round) {
  if (((from >= 0n) &&
    (from < 1024n) &&
    (to >= 0n) &&
    (to < 1024n) &&
    (term >= 0n) &&
    (term < 549755813888n) &&
    (idx >= 0n) &&
    (idx < 536870912n) &&
    (round >= 0n) &&
    (round < 536870912n))) {
    return cons(
      (al_wrap((term << 21n)) | (al_wrap((to << 11n)) | (al_wrap((from << 1n)) | (al_truthy(ok) ? 1n : 0n)))),
      (al_wrap((idx << 29n)) | round)
    );
  } else {
    return null;
  }
}

/** Recover the original follower id for the leader's per-peer progress table. */
/** @param {bigint} word @returns {bigint} */
function acr_raft_wire__packedFrom(word) {
  return ((word >> 1n) & 1023n);
}

/** Recover the destination id so the router can enforce topology and chaos. */
/** @param {bigint} word @returns {bigint} */
function acr_raft_wire__packedTo(word) {
  return ((word >> 11n) & 1023n);
}

/** Recover the full packed term so stale replies cannot advance commit. */
/** @param {bigint} word @returns {bigint} */
function acr_raft_wire__packedTerm(word) {
  return (word >> 21n);
}

/** Recover the acceptance flag; failed replies drive replication backoff. */
/** @param {bigint} word @returns {boolean} */
function acr_raft_wire__packedOk(word) {
  return al_bool(((word & 1n) === 1n));
}

/** Recover the follower's acknowledged or hinted index. */
/** @param {bigint} word @returns {bigint} */
function acr_raft_wire__packedMatch(word) {
  return (word >> 29n);
}

/** Recover the round for quorum-confirmed leader contact and ReadIndex. */
/** @param {bigint} word @returns {bigint} */
function acr_raft_wire__packedRound(word) {
  return (word & 536870911n);
}

/** Logical clock period in milliseconds: one heartbeat per tick on leaders. */
/** @returns {bigint} */
function acr_raft_wire__tickMs() {
  return 25n;
}

/** Maximum number of entries shipped in one AppendEntries RPC. */
/** @returns {bigint} */
function acr_raft_wire__maxBatch() {
  return 128n;
}

/** Applied entries retained past the snapshot before automatic compaction triggers. */
/** @returns {bigint} */
function acr_raft_wire__compactThreshold() {
  return 256n;
}

/** Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers). */
/** @returns {bigint} */
function acr_raft_wire__minElectionTicks() {
  return 6n;
}

/**
 * Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
 * multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
 */
/** @param {boolean} hasStore @returns {bigint} */
function acr_raft_wire__minElectionTicksFor(hasStore) {
  if (al_truthy(hasStore)) {
    return 10n;
  } else {
    return 6n;
  }
}

/** Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory). */
/** @param {boolean} hasStore @returns {bigint} */
function acr_raft_wire__electionStaggerFor(hasStore) {
  if (al_truthy(hasStore)) {
    return 4n;
  } else {
    return 2n;
  }
}

/** Return the partition label of one node id (default 0). */
/** @param {ReadonlyMap<bigint, bigint>} groups @param {bigint} id @returns {bigint} */
function acr_raft_wire__nodeGroup(groups, id) {
  return al_map_get_or(groups, id, 0n);
}

/** Return true when a chaos period is enabled and divides the message counter. */
/** @param {bigint} every @param {bigint} counter @returns {boolean} */
function acr_raft_wire__chaosHit(every, counter) {
  return (al_bool((every > 0n)) && al_bool((al_mod(counter, every) === 0n)));
}

/** Set every node in ids to one partition label. */
/** @param {readonly bigint[]} ids @param {bigint} label @param {ReadonlyMap<bigint, bigint>} groups @returns {ReadonlyMap<bigint, bigint>} */
function acr_raft_wire__fillGroupsIds(ids, label, groups) {
  if ((ids === null)) {
    return groups;
  } else {
    return acr_raft_wire__fillGroupsIds(tail(ids), label, mapPut(groups, head(ids), label));
  }
}

