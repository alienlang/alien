// [Alien pure view (ts) | 36 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as rs from "./acr_raft_store";

export namespace acr_raft_wire {
  // export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, fastputappend, make-fastputappend, fastputappend-a, fastputappend-b, fastputappend-c, fastputappend-key, fastputappend-val, pack-put-append, fpa-from, fpa-to, fpa-term, fpa-prev, fpa-round, fpa-commit, fpa-prev-term, alive-bit-p, alive-mask-all, alive-mask-set, alive-all, apply-command-res, config-cmd-p, apply-cfg-cmd, count-replicated-voters, init-leader-maps-voters, count-votes-voters, count-acked-voters, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, election-ticks-calc, node-group, chaos-hit, fill-groups-ids

  /** Two immediate fixnums use ACR's inline pair transport without a wire encode or decode. */
  export type PackedAppend = [bigint, bigint];

  /** Flat single-entry 'put AppendEntries message shared unchanged across leader -> router -> follower hops. */
  export interface FastPutAppend {
    readonly a: bigint;
    readonly b: bigint;
    readonly c: bigint;
    readonly key: string;
    readonly val: string;
  }

  /**
   * Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
   * A field outside its unsigned range selects the regular, full-width RPC instead.
   */
  export function packAppend(from: bigint, to: bigint, term: bigint, ok: boolean, idx: bigint, round: bigint): PackedAppend | null {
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

  /** Pack a single-entry current-term 'put AppendEntries (entry index = prev + 1, entry term = term), or nil if out of range. */
  export function packPutAppend(from: bigint, to: bigint, term: bigint, prev: bigint, prevTerm: bigint, leaderCommit: bigint, round: bigint, key: string, val: string): FastPutAppend | null {
    if (((from >= 0n) &&
      (from < 1024n) &&
      (to >= 0n) &&
      (to < 1024n) &&
      (term >= 0n) &&
      (term < 549755813888n) &&
      (prev >= 0n) &&
      (prev < 536870912n) &&
      (round >= 0n) &&
      (round < 536870912n) &&
      (leaderCommit >= 0n) &&
      (leaderCommit < 536870912n) &&
      (prevTerm >= 0n) &&
      (prevTerm < 536870912n))) {
      return makeFastputappend(
        (al_wrap((term << 20n)) | (al_wrap((to << 10n)) | from)),
        (al_wrap((prev << 29n)) | round),
        (al_wrap((leaderCommit << 29n)) | prevTerm),
        key,
        val
      );
    } else {
      return null;
    }
  }

  /** Recover source replica id from FastPutAppend word a. */
  export function fpaFrom(a: bigint): bigint {
    return (a & 1023n);
  }

  /** Recover destination replica id from FastPutAppend word a. */
  export function fpaTo(a: bigint): bigint {
    return ((a >> 10n) & 1023n);
  }

  /** Recover leader term (also the single entry's term) from FastPutAppend word a. */
  export function fpaTerm(a: bigint): bigint {
    return (a >> 20n);
  }

  /** Recover prev-index (the single entry's index is prev + 1) from FastPutAppend word b. */
  export function fpaPrev(b: bigint): bigint {
    return (b >> 29n);
  }

  /** Recover leader heartbeat round from FastPutAppend word b. */
  export function fpaRound(b: bigint): bigint {
    return (b & 536870911n);
  }

  /** Recover leader commit-index from FastPutAppend word c. */
  export function fpaCommit(c: bigint): bigint {
    return (c >> 29n);
  }

  /** Recover prev-term from FastPutAppend word c. */
  export function fpaPrevTerm(c: bigint): bigint {
    return (c & 536870911n);
  }

  /** True when node id is in [0, 59] and its bit is set in alive-mask. */
  export function aliveBitP(mask: bigint, id: bigint): boolean {
    return (
      al_bool((id >= 0n)) &&
      (al_bool((id < 59n)) && al_bool((!((mask & al_wrap((1n << (id & 63n)))) === 0n))))
    );
  }

  /** Build a bitmask with bits [0, min(n, 59)) set for initial live dense node ids. */
  export function aliveMaskAll(n: bigint): bigint {
    const k = ((n > 59n) ? 59n : ((n < 0n) ? 0n : n));
    return al_wrap((al_wrap((1n << (k & 63n))) - 1n));
  }

  /** Update bit id in alive-mask when id is in [0, 59]. */
  export function aliveMaskSet(mask: bigint, id: bigint, alive: boolean): bigint {
    if (((id < 0n) || (id >= 59n))) {
      return mask;
    } else {
      const bit = al_wrap((1n << (id & 63n)));
      if (al_truthy(alive)) {
        return (mask | bit);
      } else {
        return (mask & (bit ^ -1n));
      }
    }
  }

  /** Recover the original follower id for the leader's per-peer progress table. */
  export function packedFrom(word: bigint): bigint {
    return ((word >> 1n) & 1023n);
  }

  /** Recover the destination id so the router can enforce topology and chaos. */
  export function packedTo(word: bigint): bigint {
    return ((word >> 11n) & 1023n);
  }

  /** Recover the full packed term so stale replies cannot advance commit. */
  export function packedTerm(word: bigint): bigint {
    return (word >> 21n);
  }

  /** Recover the acceptance flag; failed replies drive replication backoff. */
  export function packedOk(word: bigint): boolean {
    return al_bool(((word & 1n) === 1n));
  }

  /** Recover the follower's acknowledged or hinted index. */
  export function packedMatch(word: bigint): bigint {
    return (word >> 29n);
  }

  /** Recover the round for quorum-confirmed leader contact and ReadIndex. */
  export function packedRound(word: bigint): bigint {
    return (word & 536870911n);
  }

  /** Logical clock period in milliseconds: one heartbeat per tick on leaders. */
  export function tickMs(): bigint {
    return 25n;
  }

  /** Maximum number of entries shipped in one AppendEntries RPC. */
  export function maxBatch(): bigint {
    return 128n;
  }

  /** Applied entries retained past the snapshot before automatic compaction triggers. */
  export function compactThreshold(): bigint {
    return 256n;
  }

  /** Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers). */
  export function minElectionTicks(): bigint {
    return 6n;
  }

  /**
   * Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
   * multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
   */
  export function minElectionTicksFor(hasStore: boolean): bigint {
    if (al_truthy(hasStore)) {
      return 10n;
    } else {
      return 6n;
    }
  }

  /** Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory). */
  export function electionStaggerFor(hasStore: boolean): bigint {
    if (al_truthy(hasStore)) {
      return 4n;
    } else {
      return 2n;
    }
  }

  /** Return the partition label of one node id (default 0). */
  export function nodeGroup(groups: ReadonlyMap<bigint, bigint>, id: bigint): bigint {
    return al_map_get_or(groups, id, 0n);
  }

  /** Return true when a chaos period is enabled and divides the message counter. */
  export function chaosHit(every: bigint, counter: bigint): boolean {
    return (al_bool((every > 0n)) && al_bool((al_mod(counter, every) === 0n)));
  }

  /** Set every node in ids to one partition label. */
  export function fillGroupsIds(ids: readonly bigint[], label: bigint, groups: ReadonlyMap<bigint, bigint>): ReadonlyMap<bigint, bigint> {
    if ((ids === null)) {
      return groups;
    } else {
      return fillGroupsIds(tail(ids), label, mapPut(groups, head(ids), label));
    }
  }

  /** Mark node ids [id, n) alive in a liveness map. */
  export function aliveAll(id: bigint, n: bigint, acc: ReadonlyMap<bigint, boolean>): ReadonlyMap<bigint, boolean> {
    if ((id >= n)) {
      return acc;
    } else {
      return aliveAll(al_wrap((id + 1n)), n, mapPut(acc, id, true));
    }
  }

  /** Deterministic, staggered election timeout in ticks that shifts order across terms (wrap-safe). */
  export function electionTicksCalc(id: bigint, term: bigint, n: bigint, hasStore: boolean): bigint {
    const slots = ((n > 0n) ? n : 1n);
    const r0 = al_mod((id & 1152921504606846975n), slots);
    const r1 = al_mod((term & 1152921504606846975n), slots);
    return al_wrap((minElectionTicksFor(hasStore) + al_wrap((electionStaggerFor(hasStore) * al_mod(al_wrap((r0 + al_wrap((3n * r1)))), slots)))));
  }

  /** Apply one replicated key/value command atomically, returning updated map and CAS status. */
  export function applyCommandRes(kv: ReadonlyMap<string, string>, cmd: [string, string, string, string]): [ReadonlyMap<string, string>, boolean] {
    const tag = al_at(cmd, 0n);
    const key = al_at(cmd, 1n);
    if (al_eq(tag, sym("put"))) {
      return cons(mapPut(kv, key, al_at(cmd, 2n)), true);
    } else if (al_eq(tag, sym("del"))) {
      return cons((kv.has(key) ? mapDel(kv, key) : kv), true);
    } else if (al_eq(tag, sym("cas"))) {
      if ((kv.has(key) && al_equal((kv.get(key) ?? null), al_at(cmd, 2n)))) {
        return cons(mapPut(kv, key, al_at(cmd, 3n)), true);
      } else {
        return cons(kv, null);
      }
    } else {
      return cons(kv, true);
    }
  }

  /** True when command cmd is a Raft §6 membership configuration entry. */
  export function configCmdP(cmd: [string, string, string, string]): boolean {
    const tag = al_at(cmd, 0n);
    return (al_eq(tag, sym("cfg-add")) || al_eq(tag, sym("cfg-rem")));
  }

  /** Apply one config entry to voter list vs. */
  export function applyCfgCmd(vs: readonly bigint[], cmd: [string, string, string, string]): readonly bigint[] {
    const tag = al_at(cmd, 0n);
    const nid = rs.parseNodeId(al_at(cmd, 1n));
    if ((nid < 0n)) {
      return vs;
    } else if (al_eq(tag, sym("cfg-add"))) {
      return rs.votersAdd(vs, nid);
    } else if (al_eq(tag, sym("cfg-rem"))) {
      return rs.votersRem(vs, nid);
    } else {
      return vs;
    }
  }

  /** Count voters in vs whose match-index is at least idx (leader counts itself only if in vs). */
  export function countReplicatedVoters(vs: readonly bigint[], idx: bigint, leaderId: bigint, leaderLast: bigint, matchMap: ReadonlyMap<bigint, bigint>, acc: bigint): bigint {
    if ((vs === null)) {
      return acc;
    } else {
      const id = head(vs);
      const mi = ((id === leaderId) ? leaderLast : al_map_get_or(matchMap, id, 0n));
      return countReplicatedVoters(tail(vs), idx, leaderId, leaderLast, matchMap, ((mi >= idx) ? al_wrap((acc + 1n)) : acc));
    }
  }

  /** Initialize leader next-index and match-index maps for every voter in vs. */
  export function initLeaderMapsVoters(vs: readonly bigint[], nextVal: bigint, ni: ReadonlyMap<bigint, bigint>, mi: ReadonlyMap<bigint, bigint>): [ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>] {
    if ((vs === null)) {
      return cons(ni, mi);
    } else {
      return initLeaderMapsVoters(tail(vs), nextVal, mapPut(ni, head(vs), nextVal), mapPut(mi, head(vs), 0n));
    }
  }

  /** Count votes granted by members of vs. */
  export function countVotesVoters(vs: readonly bigint[], votes: ReadonlyMap<bigint, boolean>, acc: bigint): bigint {
    if ((vs === null)) {
      return acc;
    } else {
      return countVotesVoters(tail(vs), votes, (al_truthy(al_map_get_or(votes, head(vs), null)) ? al_wrap((acc + 1n)) : acc));
    }
  }

  /** Count voters in vs (self included if in vs) that acknowledged a heartbeat round >= round. */
  export function countAckedVoters(vs: readonly bigint[], selfId: bigint, acked: ReadonlyMap<bigint, bigint>, round: bigint, acc: bigint): bigint {
    if ((vs === null)) {
      return acc;
    } else {
      const id = head(vs);
      return countAckedVoters(tail(vs), selfId, acked, round, (((id === selfId) || (al_map_get_or(acked, id, 0n) >= round)) ? al_wrap((acc + 1n)) : acc));
    }
  }

}

