// [Alien pure view (ts) | 115 fns, 14 structs | 56 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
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

export namespace acr_raft {
  // export: raftcommand, raftlogentry, raftnodestate, raftcluster, raftrole, make-raftlogentry, make-raftnodestate, raftlogentry-term, raftlogentry-index, raftlogentry-cmd, raftnodestate-id, raftnodestate-term, raftnodestate-role, raftnodestate-voted-for, raftnodestate-log, raftnodestate-last-index, raftnodestate-last-term, raftnodestate-commit-index, raftnodestate-last-applied, raftnodestate-snapshot-index, raftnodestate-snapshot-term, raftnodestate-snapshot-kv, raftnodestate-kv, raftnodestate-next-index, raftnodestate-match-index, raftnodestate-alive, raft-role-of, raft-majority, raft-log-up-to-date, raft-term-at, raft-log-length, raft-log-entries, raft-make-node, raft-request-vote, raft-handle-vote-reply, raft-become-leader, raft-client-append, raft-append-entries, raft-handle-append-reply, raft-advance-commit, raft-install-snapshot, raft-handle-snapshot-reply, raft-compact-log, raft-apply-committed, raft-read-ready, raft-cluster-start, raft-kv-put, raft-kv-get, raft-kv-del, raft-kv-cas, raft-kv-put-on, raft-kv-get-on, raft-kv-del-on, raft-kv-cas-on, raft-partition, raft-heal, raft-kill-node, raft-restart-node, raft-set-chaos, raft-chaos-stats, raft-leader, raft-await-leader, raft-node-state, raft-snapshot, raft-cluster-stop

  /** Raft server role (section 5.1); a closed union so role dispatch is exhaustive and typo-proof. */
  export type RaftRole = "follower" | "candidate" | "leader";

  /** Fixed-shape command tuple storing tag, key, expected/current value, and replacement value. */
  export type RaftCommand = [string, string, string, string];

  /** A Raft log record carrying its originating term, absolute index, and state-machine command. */
  export interface RaftLogEntry {
    readonly term: bigint;
    readonly index: bigint;
    readonly cmd: RaftCommand;
  }

  /**
   * Complete persistent and volatile state for one Raft replica. The log is an absolute-index
   * map holding entries in (snapshot-index, last-index], with the tail term cached for O(1) access.
   */
  export interface RaftNodeState {
    readonly id: bigint;
    readonly term: bigint;
    readonly role: RaftRole;
    readonly votedFor: bigint | null;
    readonly log: ReadonlyMap<bigint, RaftLogEntry>;
    readonly lastIndex: bigint;
    readonly lastTerm: bigint;
    readonly commitIndex: bigint;
    readonly lastApplied: bigint;
    readonly snapshotIndex: bigint;
    readonly snapshotTerm: bigint;
    readonly snapshotKv: ReadonlyMap<string, string>;
    readonly kv: ReadonlyMap<string, string>;
    readonly nextIndex: ReadonlyMap<bigint, bigint>;
    readonly matchIndex: ReadonlyMap<bigint, bigint>;
    readonly alive: boolean;
  }

  /** Typed result payload returned to a client for one correlated request reference. */
  export type RaftResult = { tag: "ResBool"; ok: boolean } | { tag: "ResVal"; val: string | null } | { tag: "ResNotLeader"; hint: bigint } | { tag: "ResLeader"; leaderId: bigint } | { tag: "ResState"; st: RaftNodeState | null } | { tag: "ResStats"; forwarded: bigint; dropped: bigint; duplicated: bigint; reordered: bigint };
  export function ResBool(ok: boolean): RaftResult { return { tag: "ResBool", ok }; }
  export function ResVal(val: string | null): RaftResult { return { tag: "ResVal", val }; }
  export function ResNotLeader(hint: bigint): RaftResult { return { tag: "ResNotLeader", hint }; }
  export function ResLeader(leaderId: bigint): RaftResult { return { tag: "ResLeader", leaderId }; }
  export function ResState(st: RaftNodeState | null): RaftResult { return { tag: "ResState", st }; }
  export function ResStats(forwarded: bigint, dropped: bigint, duplicated: bigint, reordered: bigint): RaftResult { return { tag: "ResStats", forwarded, dropped, duplicated, reordered }; }

  /** Reply messages delivered to client actors; every RaftReply carries its request reference. */
  export type RaftReplyMsg = { tag: "RaftRefReply"; ref: bigint } | { tag: "RaftReply"; ref: bigint; res: RaftResult };
  export function RaftRefReply(ref: bigint): RaftReplyMsg { return { tag: "RaftRefReply", ref }; }
  export function RaftReply(ref: bigint, res: RaftResult): RaftReplyMsg { return { tag: "RaftReply", ref, res }; }

  /** Raft peer-to-peer RPCs and replies; rounds let a leader confirm ReadIndex heartbeat quorums. */
  export type RaftRpc = { tag: "RpcVoteReq"; term: bigint; lastIndex: bigint; lastTerm: bigint } | { tag: "RpcVoteResp"; term: bigint; granted: boolean } | { tag: "RpcAppendReq"; term: bigint; prevIndex: bigint; prevTerm: bigint; entries: readonly RaftLogEntry[]; leaderCommit: bigint; round: bigint } | { tag: "RpcAppendResp"; term: bigint; success: boolean; matchIdx: bigint; round: bigint } | { tag: "RpcSnapReq"; term: bigint; lastIndex: bigint; lastTerm: bigint; kv: ReadonlyMap<string, string>; round: bigint } | { tag: "RpcSnapResp"; term: bigint; success: boolean; lastIndex: bigint; round: bigint };
  export function RpcVoteReq(term: bigint, lastIndex: bigint, lastTerm: bigint): RaftRpc { return { tag: "RpcVoteReq", term, lastIndex, lastTerm }; }
  export function RpcVoteResp(term: bigint, granted: boolean): RaftRpc { return { tag: "RpcVoteResp", term, granted }; }
  export function RpcAppendReq(term: bigint, prevIndex: bigint, prevTerm: bigint, entries: readonly RaftLogEntry[], leaderCommit: bigint, round: bigint): RaftRpc { return { tag: "RpcAppendReq", term, prevIndex, prevTerm, entries, leaderCommit, round }; }
  export function RpcAppendResp(term: bigint, success: boolean, matchIdx: bigint, round: bigint): RaftRpc { return { tag: "RpcAppendResp", term, success, matchIdx, round }; }
  export function RpcSnapReq(term: bigint, lastIndex: bigint, lastTerm: bigint, kv: ReadonlyMap<string, string>, round: bigint): RaftRpc { return { tag: "RpcSnapReq", term, lastIndex, lastTerm, kv, round }; }
  export function RpcSnapResp(term: bigint, success: boolean, lastIndex: bigint, round: bigint): RaftRpc { return { tag: "RpcSnapResp", term, success, lastIndex, round }; }

  /** Client commands accepted by a leader replica. */
  export type RaftClientReq = { tag: "ClientWrite"; cmd: RaftCommand } | { tag: "ClientRead"; key: string };
  export function ClientWrite(cmd: RaftCommand): RaftClientReq { return { tag: "ClientWrite", cmd }; }
  export function ClientRead(key: string): RaftClientReq { return { tag: "ClientRead", key }; }

  /** Messages accepted by each autonomous replica actor. */
  export type RaftNodeMsg = { tag: "NodeRpc"; from: bigint; rpc: RaftRpc } | { tag: "NodeClient"; replyTo: Pid<RaftReplyMsg>; ref: bigint; req: RaftClientReq } | { tag: "NodeInspect"; replyTo: Pid<RaftReplyMsg>; ref: bigint } | { tag: "NodeCompact"; replyTo: Pid<RaftReplyMsg>; ref: bigint } | { tag: "NodeTick" } | { tag: "NodeCrash" } | { tag: "NodeRestart" } | { tag: "NodeStop" };
  export function NodeRpc(from: bigint, rpc: RaftRpc): RaftNodeMsg { return { tag: "NodeRpc", from, rpc }; }
  export function NodeClient(replyTo: Pid<RaftReplyMsg>, ref: bigint, req: RaftClientReq): RaftNodeMsg { return { tag: "NodeClient", replyTo, ref, req }; }
  export function NodeInspect(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftNodeMsg { return { tag: "NodeInspect", replyTo, ref }; }
  export function NodeCompact(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftNodeMsg { return { tag: "NodeCompact", replyTo, ref }; }
  export function NodeTick(): RaftNodeMsg { return { tag: "NodeTick" }; }
  export function NodeCrash(): RaftNodeMsg { return { tag: "NodeCrash" }; }
  export function NodeRestart(): RaftNodeMsg { return { tag: "NodeRestart" }; }
  export function NodeStop(): RaftNodeMsg { return { tag: "NodeStop" }; }

  /** Messages accepted by a replica's private heartbeat ticker actor. */
  export type RaftTickMsg = { tag: "TickStop" };
  export function TickStop(): RaftTickMsg { return { tag: "TickStop" }; }

  /** Messages accepted by the transport router (peer RPC forwarding, discovery, and test controls). */
  export type RaftRouterMsg = { tag: "RouterAttach"; nodes: ReadonlyMap<bigint, Pid<RaftNodeMsg>> } | { tag: "RouterRpc"; from: bigint; to: bigint; rpc: RaftRpc } | { tag: "RouterRole"; id: bigint; term: bigint; role: RaftRole } | { tag: "RouterNewRef"; replyTo: Pid<RaftReplyMsg> } | { tag: "RouterClient"; replyTo: Pid<RaftReplyMsg>; ref: bigint; target: bigint; req: RaftClientReq } | { tag: "RouterInspect"; replyTo: Pid<RaftReplyMsg>; ref: bigint; id: bigint } | { tag: "RouterLeader"; replyTo: Pid<RaftReplyMsg>; ref: bigint } | { tag: "RouterPartition"; replyTo: Pid<RaftReplyMsg>; ref: bigint; groupA: readonly bigint[]; groupB: readonly bigint[] } | { tag: "RouterHeal"; replyTo: Pid<RaftReplyMsg>; ref: bigint } | { tag: "RouterAlive"; replyTo: Pid<RaftReplyMsg>; ref: bigint; id: bigint; alive: boolean } | { tag: "RouterSnapshot"; replyTo: Pid<RaftReplyMsg>; ref: bigint } | { tag: "RouterChaos"; replyTo: Pid<RaftReplyMsg>; ref: bigint; dropEvery: bigint; dupEvery: bigint; reorderEvery: bigint } | { tag: "RouterStats"; replyTo: Pid<RaftReplyMsg>; ref: bigint } | { tag: "RouterStop"; replyTo: Pid<RaftReplyMsg>; ref: bigint };
  export function RouterAttach(nodes: ReadonlyMap<bigint, Pid<RaftNodeMsg>>): RaftRouterMsg { return { tag: "RouterAttach", nodes }; }
  export function RouterRpc(from: bigint, to: bigint, rpc: RaftRpc): RaftRouterMsg { return { tag: "RouterRpc", from, to, rpc }; }
  export function RouterRole(id: bigint, term: bigint, role: RaftRole): RaftRouterMsg { return { tag: "RouterRole", id, term, role }; }
  export function RouterNewRef(replyTo: Pid<RaftReplyMsg>): RaftRouterMsg { return { tag: "RouterNewRef", replyTo }; }
  export function RouterClient(replyTo: Pid<RaftReplyMsg>, ref: bigint, target: bigint, req: RaftClientReq): RaftRouterMsg { return { tag: "RouterClient", replyTo, ref, target, req }; }
  export function RouterInspect(replyTo: Pid<RaftReplyMsg>, ref: bigint, id: bigint): RaftRouterMsg { return { tag: "RouterInspect", replyTo, ref, id }; }
  export function RouterLeader(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftRouterMsg { return { tag: "RouterLeader", replyTo, ref }; }
  export function RouterPartition(replyTo: Pid<RaftReplyMsg>, ref: bigint, groupA: readonly bigint[], groupB: readonly bigint[]): RaftRouterMsg { return { tag: "RouterPartition", replyTo, ref, groupA, groupB }; }
  export function RouterHeal(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftRouterMsg { return { tag: "RouterHeal", replyTo, ref }; }
  export function RouterAlive(replyTo: Pid<RaftReplyMsg>, ref: bigint, id: bigint, alive: boolean): RaftRouterMsg { return { tag: "RouterAlive", replyTo, ref, id, alive }; }
  export function RouterSnapshot(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftRouterMsg { return { tag: "RouterSnapshot", replyTo, ref }; }
  export function RouterChaos(replyTo: Pid<RaftReplyMsg>, ref: bigint, dropEvery: bigint, dupEvery: bigint, reorderEvery: bigint): RaftRouterMsg { return { tag: "RouterChaos", replyTo, ref, dropEvery, dupEvery, reorderEvery }; }
  export function RouterStats(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftRouterMsg { return { tag: "RouterStats", replyTo, ref }; }
  export function RouterStop(replyTo: Pid<RaftReplyMsg>, ref: bigint): RaftRouterMsg { return { tag: "RouterStop", replyTo, ref }; }

  /** Opaque handle to a running Raft transport router and its replica actors. */
  export interface RaftCluster {
    readonly size: bigint;
    readonly router: Pid<RaftRouterMsg>;
  }

  /** A leader-side client write waiting for its log index to commit in the recorded term. */
  export interface RaftPendWrite {
    readonly term: bigint;
    readonly replyTo: Pid<RaftReplyMsg>;
    readonly ref: bigint;
  }

  /** A leader-side ReadIndex read waiting for a heartbeat quorum acknowledging round or later. */
  export interface RaftPendRead {
    readonly round: bigint;
    readonly replyTo: Pid<RaftReplyMsg>;
    readonly ref: bigint;
    readonly key: string;
  }

  /** Actor-private runtime of one replica: Raft state plus votes, rounds, and pending client calls. */
  export interface RaftNodeRt {
    readonly st: RaftNodeState;
    readonly n: bigint;
    readonly router: Pid<RaftRouterMsg>;
    readonly votes: ReadonlyMap<bigint, boolean>;
    readonly leaderHint: bigint;
    readonly round: bigint;
    readonly acked: ReadonlyMap<bigint, bigint>;
    readonly pendW: ReadonlyMap<bigint, RaftPendWrite>;
    readonly pendR: readonly RaftPendRead[];
    readonly down: boolean;
    readonly idle: bigint;
    readonly ticker: Pid<RaftTickMsg> | null;
  }

  /** Transport router state: replica pids, partition labels, liveness, discovery table, cached leader, and chaos. */
  export interface RaftRouterSt {
    readonly n: bigint;
    readonly nodes: ReadonlyMap<bigint, Pid<RaftNodeMsg>>;
    readonly groups: ReadonlyMap<bigint, bigint>;
    readonly alive: ReadonlyMap<bigint, boolean>;
    readonly terms: ReadonlyMap<bigint, bigint>;
    readonly roles: ReadonlyMap<bigint, RaftRole>;
    readonly cachedLeader: bigint;
    readonly nextRef: bigint;
    readonly dropEvery: bigint;
    readonly dupEvery: bigint;
    readonly reorderEvery: bigint;
    readonly counter: bigint;
    readonly heldFrom: bigint;
    readonly heldTo: bigint;
    readonly held: RaftRpc | null;
    readonly statFwd: bigint;
    readonly statDrop: bigint;
    readonly statDup: bigint;
    readonly statReord: bigint;
  }

  /** Thread a struct through a sequence of (setter-fn value) updates in left-to-right order. */
  // macro
  export function setSt(st: unknown, ...updates: readonly unknown[]): unknown {
    const go = ((self, acc, us) => {
      if ((us === null)) {
        return acc;
      } else {
        return self(self, [head(head(us)), acc, head(tail(head(us)))], tail(us));
      }
    });
    return go(go, st, updates);
  }

  /** Emit a correlated router control RPC allocating ref via new-ref and awaiting reply up to 2000 ms. */
  // macro
  export function rcall(cluster: unknown, msgCtor: unknown, ...args: readonly unknown[]): unknown {
    return [
      sym("let"),
      [[sym("__ref"), [sym("new-ref"), cluster]]],
      [
        sym("router-call"),
        cluster,
        sym("__ref"),
        cons(msgCtor, cons([sym("self")], cons(sym("__ref"), args))),
        2000n
      ]
    ];
  }

  /** Emit a correlated router RPC and extract one RaftResult variant, returning default on nil or mismatch. */
  // macro
  export function rcallAs(cluster: unknown, msgCtor: unknown, args: unknown, default_: unknown, pat: unknown, expr: unknown): unknown {
    return [
      sym("let"),
      [[sym("__res"), cons(sym("rcall"), cons(cluster, cons(msgCtor, args)))]],
      [
        sym("if"),
        [sym("null"), sym("__res")],
        default_,
        [sym("match"), sym("__res"), [pat, expr], [sym("_"), default_]]
      ]
    ];
  }

  /** Logical clock period in milliseconds: one heartbeat per tick on leaders. */
  // local
  function tickMs(): bigint {
    return 25n;
  }

  /** Maximum number of entries shipped in one AppendEntries RPC. */
  // local
  function maxBatch(): bigint {
    return 128n;
  }

  /** Applied entries retained past the snapshot before automatic compaction triggers. */
  // local
  function compactThreshold(): bigint {
    return 256n;
  }

  /**
   * Staggered election timeout in ticks without leader contact (6..6+2(n-1)), varying per term
   * so replicas rarely split votes.
   */
  // local
  function electionTicks(st: RaftNodeState, n: bigint): bigint {
    const slots = ((n > 0n) ? n : 1n);
    return al_wrap((6n + al_wrap((2n * al_mod(al_wrap((raftnodestateId(st) + al_wrap((3n * raftnodestateTerm(st))))), slots)))));
  }

  /** Return true when votes form a strict majority of total replicas. */
  export function raftMajority(votes: bigint, total: bigint): boolean {
    return (al_bool((total > 0n)) && al_bool((al_wrap((votes * 2n)) > total)));
  }

  /** Compare candidate and voter log tails using Raft's term-first ordering. */
  export function raftLogUpToDate(candidateTerm: bigint, candidateIndex: bigint, voterTerm: bigint, voterIndex: bigint): boolean {
    return (
      al_bool((candidateTerm > voterTerm)) ||
      (al_bool((candidateTerm === voterTerm)) && al_bool((candidateIndex >= voterIndex)))
    );
  }

  /** Return the term at an absolute index honoring the snapshot boundary, or -1 when absent. */
  export function raftTermAt(st: RaftNodeState, index: bigint): bigint {
    const snap = raftnodestateSnapshotIndex(st);
    if ((index < snap)) {
      return -1n;
    } else if ((index === snap)) {
      return raftnodestateSnapshotTerm(st);
    } else if ((index > raftnodestateLastIndex(st))) {
      return -1n;
    } else if ((index === raftnodestateLastIndex(st))) {
      return raftnodestateLastTerm(st);
    } else {
      const m = raftnodestateLog(st);
      if (m.has(index)) {
        return raftlogentryTerm((m.get(index) ?? null));
      } else {
        return -1n;
      }
    }
  }

  /** Count entries retained after the snapshot boundary. */
  export function raftLogLength(st: RaftNodeState): bigint {
    return al_wrap((raftnodestateLastIndex(st) - raftnodestateSnapshotIndex(st)));
  }

  /** Collect retained entries with indices in [from, to] into a chronological list. */
  // local
  function logRange(m: ReadonlyMap<bigint, RaftLogEntry>, from: bigint, to: bigint, acc: readonly RaftLogEntry[]): readonly RaftLogEntry[] {
    if ((to < from)) {
      return acc;
    } else {
      return logRange(m, from, al_wrap((to - 1n)), (m.has(to) ? cons((m.get(to) ?? null), acc) : acc));
    }
  }

  /** Return every retained entry of a replica as a chronological list (tests and inspection). */
  export function raftLogEntries(st: RaftNodeState): readonly RaftLogEntry[] {
    return logRange(raftnodestateLog(st), al_wrap((raftnodestateSnapshotIndex(st) + 1n)), raftnodestateLastIndex(st), null);
  }

  /** Copy retained entries in [from, to] into a fresh indexed map (faster than dropping a large prefix). */
  // local
  function logCopyRange(src: ReadonlyMap<bigint, RaftLogEntry>, from: bigint, to: bigint, acc: ReadonlyMap<bigint, RaftLogEntry>): ReadonlyMap<bigint, RaftLogEntry> {
    if ((from > to)) {
      return acc;
    } else {
      return logCopyRange(src, al_wrap((from + 1n)), to, (src.has(from) ? mapPut(acc, from, (src.get(from) ?? null)) : acc));
    }
  }

  /** Remove every entry with index in [from, to] from the indexed log. */
  // local
  function logDropRange(m: ReadonlyMap<bigint, RaftLogEntry>, from: bigint, to: bigint): ReadonlyMap<bigint, RaftLogEntry> {
    if ((from > to)) {
      return m;
    } else {
      return logDropRange((m.has(from) ? mapDel(m, from) : m), al_wrap((from + 1n)), to);
    }
  }

  /** Append one entry at last-index + 1 in O(log n), updating the cached tail index and term. */
  // local
  function stAppend(st: RaftNodeState, e: RaftLogEntry): RaftNodeState {
    return setSt(st, raftnodestateWithLog(mapPut(raftnodestateLog(st), raftlogentryIndex(e), e)), raftnodestateWithLastIndex(raftlogentryIndex(e)), raftnodestateWithLastTerm(raftlogentryTerm(e)));
  }

  /** Drop every entry after keep-index (conflict truncation), recomputing the cached tail. */
  // local
  function stTruncateAfter(st: RaftNodeState, keepIndex: bigint): RaftNodeState {
    const keepTerm = raftTermAt(st, keepIndex);
    return setSt(st, raftnodestateWithLog(logDropRange(raftnodestateLog(st), al_wrap((keepIndex + 1n)), raftnodestateLastIndex(st))), raftnodestateWithLastIndex(keepIndex), raftnodestateWithLastTerm(keepTerm));
  }

  /** Insert chronological entries into an indexed log map. */
  // local
  function logIndexList(entries: readonly RaftLogEntry[], acc: ReadonlyMap<bigint, RaftLogEntry>): ReadonlyMap<bigint, RaftLogEntry> {
    if ((entries === null)) {
      return acc;
    } else {
      return logIndexList(tail(entries), mapPut(acc, raftlogentryIndex(head(entries)), head(entries)));
    }
  }

  /** Return the last entry of a chronological list, or nil when empty. */
  // local
  function listLastEntry(entries: readonly RaftLogEntry[]): RaftLogEntry | null {
    if ((entries === null)) {
      return null;
    } else if ((tail(entries) === null)) {
      return head(entries);
    } else {
      return listLastEntry(tail(entries));
    }
  }

  /**
   * Narrow a caller-supplied role symbol into RaftRole (e.g. before make-raftnodestate), aborting on an
   * unknown role.
   */
  export function raftRoleOf(role: string): RaftRole {
    switch (role) {
      case sym("follower"):
      {
        return sym("follower");
      }
      case sym("candidate"):
      {
        return sym("candidate");
      }
      case sym("leader"):
      {
        return sym("leader");
      }
      default:
      {
        throw new Error(("raft: unknown role: " + al_str(role)));
      }
    }
  }

  /**
   * Build a replica from a chronological entry list (unit tests); kv is rebuilt by applying commits.
   * role stays a plain sym for existing callers and is narrowed (unknown roles abort) here.
   */
  export function raftMakeNode(id: bigint, term: bigint, role0: string, votedFor: bigint | null, entries: readonly RaftLogEntry[], commitIndex: bigint, snapIdx: bigint, snapTerm: bigint): RaftNodeState {
    const role = raftRoleOf(role0);
    const last = listLastEntry(entries);
    const lastIndex = ((last === null) ? snapIdx : raftlogentryIndex(last));
    const lastTerm = ((last === null) ? snapTerm : raftlogentryTerm(last));
    return makeRaftnodestate(
      id,
      term,
      role,
      votedFor,
      logIndexList(entries, new Map()),
      lastIndex,
      lastTerm,
      commitIndex,
      snapIdx,
      snapIdx,
      snapTerm,
      new Map(),
      new Map(),
      new Map(),
      new Map(),
      true
    );
  }

  /** Update term, step down to follower, and clear voted-for when rpc-term exceeds current term. */
  // local
  function stepDownIfHigher(st: RaftNodeState, rpcTerm: bigint): RaftNodeState {
    if ((rpcTerm > raftnodestateTerm(st))) {
      return setSt(st, raftnodestateWithTerm(rpcTerm), raftnodestateWithRole(sym("follower")), raftnodestateWithVotedFor(null));
    } else {
      return st;
    }
  }

  /** Transition a replica to follower in its current term without clearing voted-for. */
  // local
  function becomeFollower(st: RaftNodeState): RaftNodeState {
    if (al_eq(raftnodestateRole(st), sym("follower"))) {
      return st;
    } else {
      return raftnodestateWithRole(st, sym("follower"));
    }
  }

  /** Apply one replicated key/value command atomically, returning updated map and CAS status. */
  // local
  function applyCommandRes(kv: ReadonlyMap<string, string>, cmd: RaftCommand): [ReadonlyMap<string, string>, boolean] {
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

  /** Apply entries in (last-applied, commit-index] one at a time, collecting (index . result) pairs. */
  // local
  function applyCollect(st: RaftNodeState, results: readonly [bigint, boolean][]): [RaftNodeState, readonly [bigint, boolean][]] {
    const idx = al_wrap((raftnodestateLastApplied(st) + 1n));
    const m = raftnodestateLog(st);
    if (((idx > raftnodestateCommitIndex(st)) || (!m.has(idx)))) {
      return cons(st, results);
    } else {
      const res = applyCommandRes(raftnodestateKv(st), raftlogentryCmd((m.get(idx) ?? null)));
      return applyCollect(raftnodestateWithLastApplied(raftnodestateWithKv(st, res[0]), idx), cons(cons(idx, res[1]), results));
    }
  }

  /** Advance last-applied up to commit-index, applying newly committed entries to kv. */
  export function raftApplyCommitted(st: RaftNodeState): RaftNodeState {
    return head(applyCollect(st, null));
  }

  /** Evaluate RequestVote without effects, enforcing term, single-vote, and log freshness rules. */
  export function raftRequestVote(st: RaftNodeState, candidate: bigint, term: bigint, lastTerm: bigint, lastIndex: bigint): [RaftNodeState, boolean] {
    if ((term < raftnodestateTerm(st))) {
      return cons(st, null);
    } else {
      const st1 = stepDownIfHigher(st, term);
      const vf = raftnodestateVotedFor(st1);
      const voteOk = (al_bool((vf === null)) || al_bool((vf === candidate)));
      const logOk = raftLogUpToDate(lastTerm, lastIndex, raftnodestateLastTerm(st1), raftnodestateLastIndex(st1));
      const grant = (al_truthy(voteOk) ? logOk : null);
      if (al_truthy(grant)) {
        const voted = raftnodestateWithVotedFor(st1, candidate);
        return cons(((candidate === raftnodestateId(st1)) ? voted : becomeFollower(voted)), true);
      } else {
        return cons(st1, null);
      }
    }
  }

  /** Process RequestVoteReply: step down on higher term, else report whether the vote counts now. */
  export function raftHandleVoteReply(st: RaftNodeState, replyTerm: bigint, granted: boolean): [RaftNodeState, boolean] {
    if ((replyTerm > raftnodestateTerm(st))) {
      return cons(stepDownIfHigher(st, replyTerm), null);
    } else {
      return cons(
        st,
        (
          al_truthy(granted)
            ? (
              al_eq(raftnodestateRole(st), sym("candidate")) &&
              al_bool((replyTerm === raftnodestateTerm(st)))
            )
            : null
        )
      );
    }
  }

  /** Initialize leader next-index and match-index maps for all peers. */
  // local
  function initLeaderMaps(id: bigint, n: bigint, nextVal: bigint, ni: ReadonlyMap<bigint, bigint>, mi: ReadonlyMap<bigint, bigint>): [ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>] {
    if ((id >= n)) {
      return cons(ni, mi);
    } else {
      return initLeaderMaps(al_wrap((id + 1n)), n, nextVal, mapPut(ni, id, nextVal), mapPut(mi, id, 0n));
    }
  }

  /** Append a client command at last-index + 1 in the leader's current term (O(log n)). */
  export function raftClientAppend(st: RaftNodeState, cmd: RaftCommand): RaftNodeState {
    const idx = al_wrap((raftnodestateLastIndex(st) + 1n));
    const id = raftnodestateId(st);
    const st1 = stAppend(st, makeRaftlogentry(raftnodestateTerm(st), idx, cmd));
    return raftnodestateWithMatchIndex(
      raftnodestateWithNextIndex(st1, mapPut(raftnodestateNextIndex(st1), id, al_wrap((idx + 1n)))),
      mapPut(raftnodestateMatchIndex(st1), id, idx)
    );
  }

  /**
   * Promote a candidate: reset peer progress and append the current-term no-op entry so the
   * new leader commits an entry of its own term (Raft section 8; required by ReadIndex).
   */
  export function raftBecomeLeader(st: RaftNodeState, n: bigint): RaftNodeState {
    const maps = initLeaderMaps(0n, n, al_wrap((raftnodestateLastIndex(st) + 1n)), new Map(), new Map());
    const st1 = raftnodestateWithMatchIndex(
      raftnodestateWithNextIndex(raftnodestateWithRole(st, sym("leader")), maps[0]),
      maps[1]
    );
    return raftClientAppend(st1, [sym("noop"), "", "", ""]);
  }

  /**
   * Single-pass contiguity check + conflict-only merge + entry count; returns (cons merged last-new)
   * or nil if entries are non-contiguous, open a gap, or conflict with a committed/snapshot index.
   */
  // local
  function mergeContiguous(st: RaftNodeState, entries: readonly RaftLogEntry[], expectedIndex: bigint): [RaftNodeState, bigint] | null {
    if ((entries === null)) {
      return cons(st, al_wrap((expectedIndex - 1n)));
    } else {
      const e = head(entries);
      const i = raftlogentryIndex(e);
      if ((!(i === expectedIndex))) {
        return null;
      } else {
        const snap = raftnodestateSnapshotIndex(st);
        const last = raftnodestateLastIndex(st);
        const nextExp = al_wrap((expectedIndex + 1n));
        if ((i < snap)) {
          return mergeContiguous(st, tail(entries), nextExp);
        } else if ((i === snap)) {
          if ((raftlogentryTerm(e) === raftnodestateSnapshotTerm(st))) {
            return mergeContiguous(st, tail(entries), nextExp);
          } else {
            return null;
          }
        } else if ((i > al_wrap((last + 1n)))) {
          return null;
        } else if ((i === al_wrap((last + 1n)))) {
          return mergeContiguous(stAppend(st, e), tail(entries), nextExp);
        } else if ((raftTermAt(st, i) === raftlogentryTerm(e))) {
          return mergeContiguous(st, tail(entries), nextExp);
        } else if ((i <= raftnodestateCommitIndex(st))) {
          return null;
        } else {
          return mergeContiguous(stAppend(stTruncateAfter(st, al_wrap((i - 1n))), e), tail(entries), nextExp);
        }
      }
    }
  }

  /**
   * Evaluate AppendEntries: term monotonicity, prev-index/prev-term match, conflict-only
   * truncation, and a monotonic commit-index bounded by the last new entry, then apply.
   */
  export function raftAppendEntries(st: RaftNodeState, term: bigint, prevIndex: bigint, prevTerm: bigint, entries: readonly RaftLogEntry[], leaderCommit: bigint): [RaftNodeState, boolean] {
    if ((term < raftnodestateTerm(st))) {
      return cons(st, null);
    } else {
      const st1 = becomeFollower(stepDownIfHigher(st, term));
      if ((prevIndex < 0n)) {
        return cons(st1, null);
      } else if (((prevIndex >= raftnodestateSnapshotIndex(st1)) && (!(raftTermAt(st1, prevIndex) === prevTerm)))) {
        return cons(st1, null);
      } else if ((entries === null)) {
        const oldCommit = raftnodestateCommitIndex(st1);
        const cand = ((leaderCommit < prevIndex) ? leaderCommit : prevIndex);
        const newCommit = ((cand > oldCommit) ? cand : oldCommit);
        if ((newCommit > oldCommit)) {
          return cons(raftApplyCommitted(raftnodestateWithCommitIndex(st1, newCommit)), true);
        } else {
          return cons(((oldCommit > raftnodestateLastApplied(st1)) ? raftApplyCommitted(st1) : st1), true);
        }
      } else {
        const res = mergeContiguous(st1, entries, al_wrap((prevIndex + 1n)));
        if ((res === null)) {
          return cons(st1, null);
        } else {
          const merged = head(res);
          const lastNew = tail(res);
          const oldCommit = raftnodestateCommitIndex(merged);
          const cand = ((leaderCommit < lastNew) ? leaderCommit : lastNew);
          const newCommit = ((cand > oldCommit) ? cand : oldCommit);
          const st2 = ((newCommit > oldCommit) ? raftnodestateWithCommitIndex(merged, newCommit) : merged);
          return cons(((newCommit > raftnodestateLastApplied(st2)) ? raftApplyCommitted(st2) : st2), true);
        }
      }
    }
  }

  /** Count replicas in [0, n) whose match-index is at least idx (the leader counts its tail). */
  // local
  function countReplicated(id: bigint, n: bigint, idx: bigint, leaderId: bigint, leaderLast: bigint, matchMap: ReadonlyMap<bigint, bigint>, acc: bigint): bigint {
    if ((id >= n)) {
      return acc;
    } else {
      const mi = ((id === leaderId) ? leaderLast : al_map_get_or(matchMap, id, 0n));
      return countReplicated(al_wrap((id + 1n)), n, idx, leaderId, leaderLast, matchMap, ((mi >= idx) ? al_wrap((acc + 1n)) : acc));
    }
  }

  /**
   * Scan current-term entries downward from start-idx for the highest majority-replicated index
   * (Figure 8); entries from older terms are never committed by counting replicas.
   */
  // local
  function findFigure8Commit(st: RaftNodeState, n: bigint, curTerm: bigint, curCommit: bigint, idx: bigint): bigint {
    if ((idx <= curCommit)) {
      return curCommit;
    } else if ((!(raftTermAt(st, idx) === curTerm))) {
      return curCommit;
    } else if (al_truthy(raftMajority(countReplicated(0n, n, idx, raftnodestateId(st), raftnodestateLastIndex(st), raftnodestateMatchIndex(st), 0n), n))) {
      return idx;
    } else {
      return findFigure8Commit(st, n, curTerm, curCommit, al_wrap((idx - 1n)));
    }
  }

  /** Raise a leader's commit-index under Figure 8 scanning downward from start-idx. */
  // local
  function advanceCommitFrom(st: RaftNodeState, n: bigint, startIdx: bigint): RaftNodeState {
    const curCommit = raftnodestateCommitIndex(st);
    if (((!(al_eq(raftnodestateRole(st), sym("leader")))) || (startIdx <= curCommit))) {
      return st;
    } else {
      const best = findFigure8Commit(st, n, raftnodestateTerm(st), curCommit, startIdx);
      if ((best > curCommit)) {
        return raftnodestateWithCommitIndex(st, best);
      } else {
        return st;
      }
    }
  }

  /** Raise a leader's commit-index under the Figure 8 rule without applying entries. */
  // local
  function advanceCommitIndex(st: RaftNodeState, n: bigint): RaftNodeState {
    return advanceCommitFrom(st, n, raftnodestateLastIndex(st));
  }

  /** Advance leader commit-index strictly under Raft's Figure 8 rule and apply committed entries. */
  export function raftAdvanceCommit(st: RaftNodeState, n: bigint): RaftNodeState {
    return raftApplyCommitted(advanceCommitIndex(st, n));
  }

  /**
   * AppendEntriesReply core: step down on higher term, raise match-index monotonically, back off
   * next-index on rejection (match-idx then carries the follower's last-index hint), commit.
   */
  // local
  function appendReplyCore(st: RaftNodeState, peer: bigint, replyTerm: bigint, success: boolean, matchIdx: bigint, n: bigint): RaftNodeState {
    if ((replyTerm > raftnodestateTerm(st))) {
      return stepDownIfHigher(st, replyTerm);
    } else if (((!(al_eq(raftnodestateRole(st), sym("leader")))) || (replyTerm < raftnodestateTerm(st)))) {
      return st;
    } else if (al_truthy(success)) {
      const oldMatch = al_map_get_or(raftnodestateMatchIndex(st), peer, 0n);
      const newMatch = ((matchIdx > oldMatch) ? matchIdx : oldMatch);
      const capped = ((newMatch > raftnodestateLastIndex(st)) ? raftnodestateLastIndex(st) : newMatch);
      const st1 = raftnodestateWithMatchIndex(
        raftnodestateWithNextIndex(st, mapPut(raftnodestateNextIndex(st), peer, al_wrap((capped + 1n)))),
        mapPut(raftnodestateMatchIndex(st), peer, capped)
      );
      if (((capped > oldMatch) && (capped > raftnodestateCommitIndex(st1)))) {
        return advanceCommitFrom(st1, n, capped);
      } else {
        return st1;
      }
    } else {
      const oldNext = al_map_get_or(raftnodestateNextIndex(st), peer, al_wrap((raftnodestateLastIndex(st) + 1n)));
      const floor = al_wrap((al_map_get_or(raftnodestateMatchIndex(st), peer, 0n) + 1n));
      const hinted = al_wrap((matchIdx + 1n));
      const dec = ((hinted < al_wrap((oldNext - 1n))) ? hinted : al_wrap((oldNext - 1n)));
      const next = ((dec > floor) ? dec : floor);
      return raftnodestateWithNextIndex(st, mapPut(raftnodestateNextIndex(st), peer, ((next > 1n) ? next : 1n)));
    }
  }

  /** Handle AppendEntriesReply on a leader and apply any newly committed entries. */
  export function raftHandleAppendReply(st: RaftNodeState, peer: bigint, replyTerm: bigint, success: boolean, matchIdx: bigint, clusterSize: bigint): RaftNodeState {
    return raftApplyCommitted(appendReplyCore(st, peer, replyTerm, success, matchIdx, clusterSize));
  }

  /**
   * Evaluate InstallSnapshot: enforce term monotonicity and bounds, ignore stale snapshots, and
   * retain the log suffix only when the snapshot's last entry matches the local log.
   */
  export function raftInstallSnapshot(st: RaftNodeState, term: bigint, lastIncludedIndex: bigint, lastIncludedTerm: bigint, snapKv: ReadonlyMap<string, string>): [RaftNodeState, boolean] {
    if (((term < raftnodestateTerm(st)) || (lastIncludedIndex <= 0n) || (lastIncludedTerm < 0n))) {
      return cons(st, null);
    } else {
      const st1 = becomeFollower(stepDownIfHigher(st, term));
      if (((lastIncludedIndex <= raftnodestateCommitIndex(st1)) ||
        (lastIncludedIndex <= raftnodestateSnapshotIndex(st1)))) {
        return cons(st1, true);
      } else {
        const sameEntry = al_bool((raftTermAt(st1, lastIncludedIndex) === lastIncludedTerm));
        const newLog = (
          al_truthy(sameEntry)
            ? (
              (lastIncludedIndex === raftnodestateLastIndex(st1))
                ? new Map()
                : logDropRange(raftnodestateLog(st1), al_wrap((raftnodestateSnapshotIndex(st1) + 1n)), lastIncludedIndex)
            )
            : new Map()
        );
        const lastIndex = (al_truthy(sameEntry) ? raftnodestateLastIndex(st1) : lastIncludedIndex);
        const lastTerm = (al_truthy(sameEntry) ? raftnodestateLastTerm(st1) : lastIncludedTerm);
        return cons(
          makeRaftnodestate(
            raftnodestateId(st1),
            raftnodestateTerm(st1),
            sym("follower"),
            raftnodestateVotedFor(st1),
            newLog,
            lastIndex,
            lastTerm,
            lastIncludedIndex,
            lastIncludedIndex,
            lastIncludedIndex,
            lastIncludedTerm,
            snapKv,
            snapKv,
            raftnodestateNextIndex(st1),
            raftnodestateMatchIndex(st1),
            raftnodestateAlive(st1)
          ),
          true
        );
      }
    }
  }

  /**
   * InstallSnapshotReply core: step down on higher term; only a successful install advances
   * the peer's match-index and next-index.
   */
  // local
  function snapshotReplyCore(st: RaftNodeState, peer: bigint, replyTerm: bigint, success: boolean, snapIndex: bigint, n: bigint): RaftNodeState {
    if ((replyTerm > raftnodestateTerm(st))) {
      return stepDownIfHigher(st, replyTerm);
    } else if (((!(al_eq(raftnodestateRole(st), sym("leader")))) ||
      (replyTerm < raftnodestateTerm(st)) ||
      (!al_truthy(success)))) {
      return st;
    } else {
      const oldMatch = al_map_get_or(raftnodestateMatchIndex(st), peer, 0n);
      const lastIdx = raftnodestateLastIndex(st);
      const rawMatch = ((snapIndex > oldMatch) ? snapIndex : oldMatch);
      const capped = ((rawMatch < lastIdx) ? rawMatch : lastIdx);
      const st1 = raftnodestateWithMatchIndex(
        raftnodestateWithNextIndex(st, mapPut(raftnodestateNextIndex(st), peer, al_wrap((capped + 1n)))),
        mapPut(raftnodestateMatchIndex(st), peer, capped)
      );
      if (((capped > oldMatch) && (capped > raftnodestateCommitIndex(st1)))) {
        return advanceCommitFrom(st1, n, capped);
      } else {
        return st1;
      }
    }
  }

  /** Handle InstallSnapshotReply on a leader, ignoring failed installs, and apply commits. */
  export function raftHandleSnapshotReply(st: RaftNodeState, peer: bigint, replyTerm: bigint, success: boolean, snapIndex: bigint, clusterSize: bigint): RaftNodeState {
    return raftApplyCommitted(snapshotReplyCore(st, peer, replyTerm, success, snapIndex, clusterSize));
  }

  /**
   * Compact applied entries up to last-applied into a snapshot, preserving the unapplied suffix.
   * O(1) when all retained entries are compacted, or O(min(prefix, suffix)) otherwise.
   */
  export function raftCompactLog(st: RaftNodeState): RaftNodeState {
    const st1 = ((raftnodestateCommitIndex(st) > raftnodestateLastApplied(st)) ? raftApplyCommitted(st) : st);
    const idx = raftnodestateLastApplied(st1);
    const snap = raftnodestateSnapshotIndex(st1);
    const tm = raftTermAt(st1, idx);
    if (((idx <= snap) || (tm < 0n))) {
      return st1;
    } else {
      const last = raftnodestateLastIndex(st1);
      const newLog = ((idx === last) ? new Map() : ((al_wrap((last - idx)) < al_wrap((idx - snap))) ? logCopyRange(raftnodestateLog(st1), al_wrap((idx + 1n)), last, new Map()) : logDropRange(raftnodestateLog(st1), al_wrap((snap + 1n)), idx)));
      return raftnodestateWithSnapshotKv(
        raftnodestateWithSnapshotTerm(
          raftnodestateWithSnapshotIndex(raftnodestateWithLog(st1, newLog), idx),
          tm
        ),
        raftnodestateKv(st1)
      );
    }
  }

  /**
   * ReadIndex gate (Raft section 6.4): a leader may serve reads only after committing an entry
   * from its current term, so its commit-index covers every previously committed write.
   */
  export function raftReadReady(st: RaftNodeState): boolean {
    return (
      al_eq(raftnodestateRole(st), sym("leader")) &&
      al_bool((raftTermAt(st, raftnodestateCommitIndex(st)) === raftnodestateTerm(st)))
    );
  }

  /** Build the initial follower state for one replica. */
  // local
  function initialState(id: bigint): RaftNodeState {
    return makeRaftnodestate(
      id,
      0n,
      sym("follower"),
      null,
      new Map(),
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      new Map(),
      new Map(),
      new Map(),
      new Map(),
      true
    );
  }

  /** Send one peer RPC through the transport router. */
  // local
  /** @caps !actors */
  function rtSend(rt: RaftNodeRt, to: bigint, rpc: RaftRpc): boolean {
    send(raftnodertRouter(rt), RouterRpc(raftnodestateId(raftnodertSt(rt)), to, rpc));
    return true;
  }

  /** Build the AppendEntries (or InstallSnapshot when behind the snapshot) a leader owes a peer. */
  // local
  function replicateRpc(st: RaftNodeState, peer: bigint, round: bigint): RaftRpc {
    const last = raftnodestateLastIndex(st);
    const rawNi = al_map_get_or(raftnodestateNextIndex(st), peer, al_wrap((last + 1n)));
    const ni = ((rawNi > al_wrap((last + 1n))) ? al_wrap((last + 1n)) : rawNi);
    const snap = raftnodestateSnapshotIndex(st);
    if ((ni <= snap)) {
      return RpcSnapReq(
        raftnodestateTerm(st),
        snap,
        raftnodestateSnapshotTerm(st),
        raftnodestateSnapshotKv(st),
        round
      );
    } else {
      const prev = al_wrap((ni - 1n));
      const cap = al_wrap((prev + maxBatch()));
      const hi = ((cap < last) ? cap : last);
      return RpcAppendReq(
        raftnodestateTerm(st),
        prev,
        raftTermAt(st, prev),
        logRange(raftnodestateLog(st), ni, hi, null),
        raftnodestateCommitIndex(st),
        round
      );
    }
  }

  /** Send every peer the replication RPC it is owed, sharing a prebuilt RPC for peers at fast-ni. */
  // local
  /** @caps !actors */
  function broadcastAppendFast(rt: RaftNodeRt, peer: bigint, fastNi: bigint, fastRpc: RaftRpc | null): boolean {
    const st = raftnodertSt(rt);
    if ((peer >= raftnodertN(rt))) {
      return true;
    } else if ((peer === raftnodestateId(st))) {
      return broadcastAppendFast(rt, al_wrap((peer + 1n)), fastNi, fastRpc);
    } else {
      const last = raftnodestateLastIndex(st);
      const rawNi = al_map_get_or(raftnodestateNextIndex(st), peer, al_wrap((last + 1n)));
      const ni = ((rawNi > al_wrap((last + 1n))) ? al_wrap((last + 1n)) : rawNi);
      const rpc = (
        ((!(fastRpc === null)) && (ni === fastNi))
          ? fastRpc
          : replicateRpc(st, peer, raftnodertRound(rt))
      );
      rtSend(rt, peer, rpc);
      return broadcastAppendFast(rt, al_wrap((peer + 1n)), fastNi, fastRpc);
    }
  }

  /**
   * Send every peer the replication RPC it is owed in the current round, prebuilding the common
   * caught-up RPC once (heartbeat or single new entry) to avoid per-peer log-range allocations.
   */
  // local
  /** @caps !actors */
  function broadcastAppend(rt: RaftNodeRt, peer: bigint): boolean {
    const st = raftnodertSt(rt);
    const last = raftnodestateLastIndex(st);
    const snap = raftnodestateSnapshotIndex(st);
    const round = raftnodertRound(rt);
    const fastNi = ((last > snap) ? last : al_wrap((last + 1n)));
    const fastRpc = (
      (last > snap)
        ? (() => {
          const prev = al_wrap((last - 1n));
          return RpcAppendReq(
            raftnodestateTerm(st),
            prev,
            raftTermAt(st, prev),
            (() => {
              const m = raftnodestateLog(st);
              if (m.has(last)) {
                return [(m.get(last) ?? null)];
              } else {
                return null;
              }
            })(),
            raftnodestateCommitIndex(st),
            round
          );
        })()
        : RpcAppendReq(
          raftnodestateTerm(st),
          last,
          raftnodestateLastTerm(st),
          null,
          raftnodestateCommitIndex(st),
          round
        )
    );
    return broadcastAppendFast(rt, peer, fastNi, fastRpc);
  }

  /** Send RequestVote for the candidate's current term to every peer. */
  // local
  /** @caps !actors */
  function broadcastVote(rt: RaftNodeRt, peer: bigint): boolean {
    const st = raftnodertSt(rt);
    if ((peer >= raftnodertN(rt))) {
      return true;
    } else if ((peer === raftnodestateId(st))) {
      return broadcastVote(rt, al_wrap((peer + 1n)));
    } else {
      rtSend(rt, peer, RpcVoteReq(raftnodestateTerm(st), raftnodestateLastIndex(st), raftnodestateLastTerm(st)));
      return broadcastVote(rt, al_wrap((peer + 1n)));
    }
  }

  /** Start a new heartbeat/replication round (used by ticks and ReadIndex confirmation). */
  // local
  /** @caps !actors */
  function leaderRound(rt: RaftNodeRt): RaftNodeRt {
    const rt1 = raftnodertWithRound(rt, al_wrap((raftnodertRound(rt) + 1n)));
    broadcastAppend(rt1, 0n);
    return rt1;
  }

  /** Become leader once a strict majority granted votes: append the no-op and replicate it. */
  // local
  /** @caps !actors */
  function maybeWin(rt: RaftNodeRt): RaftNodeRt {
    const st = raftnodertSt(rt);
    const n = raftnodertN(rt);
    if ((al_eq(raftnodestateRole(st), sym("candidate")) &&
      al_truthy(raftMajority(al_len(raftnodertVotes(rt)), n)))) {
      const rt1 = raftnodertWithAcked(
        raftnodertWithLeaderHint(raftnodertWithSt(rt, raftBecomeLeader(st, n)), raftnodestateId(st)),
        new Map()
      );
      return leaderRound(rt1);
    } else {
      return rt;
    }
  }

  /** Election timeout: increment term, vote for self, and request votes from every peer. */
  // local
  /** @caps !actors */
  function startElection(rt: RaftNodeRt): RaftNodeRt {
    const st = raftnodertSt(rt);
    const id = raftnodestateId(st);
    const st1 = raftnodestateWithVotedFor(
      raftnodestateWithRole(
        raftnodestateWithTerm(st, al_wrap((raftnodestateTerm(st) + 1n))),
        sym("candidate")
      ),
      id
    );
    const rt1 = raftnodertWithLeaderHint(
      raftnodertWithVotes(raftnodertWithSt(rt, st1), mapPut(new Map(), id, true)),
      -1n
    );
    broadcastVote(rt1, 0n);
    return maybeWin(rt1);
  }

  /** Record that a peer acknowledged leadership for a heartbeat round in the current term. */
  // local
  function noteAck(rt: RaftNodeRt, peer: bigint, round: bigint): RaftNodeRt {
    const old = al_map_get_or(raftnodertAcked(rt), peer, 0n);
    if ((round > old)) {
      return raftnodertWithAcked(rt, mapPut(raftnodertAcked(rt), peer, round));
    } else {
      return rt;
    }
  }

  /** Handle one peer RPC or reply asynchronously, replying through the router where required. */
  // local
  /** @caps !actors */
  function nodeHandleRpc(rt: RaftNodeRt, from: bigint, rpc: RaftRpc): RaftNodeRt {
    const st = raftnodertSt(rt);
    const cur = raftnodestateTerm(st);
    const n = raftnodertN(rt);
    const __xar_m = rpc;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RpcVoteReq")) {
      const term = __xar_m.term;
      const lastIndex = __xar_m.lastIndex;
      const lastTerm = __xar_m.lastTerm;
      const r = raftRequestVote(st, from, term, lastTerm, lastIndex);
      rtSend(rt, from, RpcVoteResp(raftnodestateTerm(r[0]), r[1]));
      const rt1 = raftnodertWithSt(rt, r[0]);
      if (al_truthy(r[1])) {
        return raftnodertWithIdle(rt1, 0n);
      } else {
        return rt1;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RpcVoteResp")) {
      const term = __xar_m.term;
      const granted = __xar_m.granted;
      const r = raftHandleVoteReply(st, term, granted);
      const rt1 = raftnodertWithSt(rt, r[0]);
      if (al_truthy(r[1])) {
        return maybeWin(raftnodertWithVotes(rt1, mapPut(raftnodertVotes(rt1), from, true)));
      } else {
        return rt1;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RpcAppendReq")) {
      const term = __xar_m.term;
      const prevIndex = __xar_m.prevIndex;
      const prevTerm = __xar_m.prevTerm;
      const entries = __xar_m.entries;
      const leaderCommit = __xar_m.leaderCommit;
      const round = __xar_m.round;
      const r = raftAppendEntries(st, term, prevIndex, prevTerm, entries, leaderCommit);
      const st1 = r[0];
      const ok = r[1];
      const matchIdx = (al_truthy(ok) ? al_wrap((prevIndex + al_len(entries))) : raftnodestateLastIndex(st1));
      const rt1 = raftnodertWithSt(rt, st1);
      rtSend(rt, from, RpcAppendResp(raftnodestateTerm(st1), ok, matchIdx, round));
      if ((term >= cur)) {
        return raftnodertWithIdle(raftnodertWithLeaderHint(rt1, from), 0n);
      } else {
        return rt1;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RpcAppendResp")) {
      const term = __xar_m.term;
      const success = __xar_m.success;
      const matchIdx = __xar_m.matchIdx;
      const round = __xar_m.round;
      const st1 = appendReplyCore(st, from, term, success, matchIdx, n);
      const rt1 = raftnodertWithSt(rt, st1);
      const current = (al_bool((term === cur)) && al_eq(raftnodestateRole(st1), sym("leader")));
      if ((!al_truthy(current))) {
        return rt1;
      } else {
        const rt2 = noteAck(rt1, from, round);
        if (((!al_truthy(success)) ||
          (al_map_get_or(raftnodestateMatchIndex(st1), from, 0n) < raftnodestateLastIndex(st1)))) {
          rtSend(rt2, from, replicateRpc(st1, from, raftnodertRound(rt2)));
        } else {
          true;
        }
        return rt2;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RpcSnapReq")) {
      const term = __xar_m.term;
      const lastIndex = __xar_m.lastIndex;
      const lastTerm = __xar_m.lastTerm;
      const kv = __xar_m.kv;
      const round = __xar_m.round;
      const r = raftInstallSnapshot(st, term, lastIndex, lastTerm, kv);
      const st1 = r[0];
      const rt1 = raftnodertWithSt(rt, st1);
      rtSend(rt, from, RpcSnapResp(raftnodestateTerm(st1), r[1], lastIndex, round));
      if ((term >= cur)) {
        return raftnodertWithIdle(raftnodertWithLeaderHint(rt1, from), 0n);
      } else {
        return rt1;
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RpcSnapResp")) {
      const term = __xar_m.term;
      const success = __xar_m.success;
      const lastIndex = __xar_m.lastIndex;
      const round = __xar_m.round;
      const st1 = snapshotReplyCore(st, from, term, success, lastIndex, n);
      const rt1 = raftnodertWithSt(rt, st1);
      const current = (al_bool((term === cur)) && al_eq(raftnodestateRole(st1), sym("leader")));
      if ((!al_truthy(current))) {
        return rt1;
      } else {
        const rt2 = noteAck(rt1, from, round);
        if ((al_map_get_or(raftnodestateMatchIndex(st1), from, 0n) < raftnodestateLastIndex(st1))) {
          rtSend(rt2, from, replicateRpc(st1, from, raftnodertRound(rt2)));
        } else {
          true;
        }
        return rt2;
      }
    }
    return null;
  }

  /** Accept a client write or ReadIndex read on the leader, or redirect with the leader hint. */
  // local
  /** @caps !actors */
  function nodeHandleClient(rt: RaftNodeRt, replyTo: Pid<RaftReplyMsg>, ref: bigint, req: RaftClientReq): RaftNodeRt {
    const st = raftnodertSt(rt);
    if ((!(al_eq(raftnodestateRole(st), sym("leader"))))) {
      send(replyTo, RaftReply(ref, ResNotLeader(raftnodertLeaderHint(rt))));
      return rt;
    } else {
      const __xar_m = req;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ClientWrite")) {
        const cmd = __xar_m.cmd;
        const st1 = raftClientAppend(st, cmd);
        const idx = raftnodestateLastIndex(st1);
        const pw = makeRaftpendwrite(raftnodestateTerm(st1), replyTo, ref);
        const rt1 = raftnodertWithPendW(raftnodertWithSt(rt, st1), mapPut(raftnodertPendW(rt), idx, pw));
        broadcastAppend(rt1, 0n);
        return rt1;
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ClientRead")) {
        const key = __xar_m.key;
        const round = al_wrap((raftnodertRound(rt) + 1n));
        const pr = makeRaftpendread(round, replyTo, ref, key);
        return leaderRound(raftnodertWithPendR(rt, cons(pr, raftnodertPendR(rt))));
      }
      return null;
    }
  }

  /**
   * Reply to pending writes whose indices were just applied, confirming only entries whose
   * committed term matches the term in which the client's command was appended.
   */
  // local
  /** @caps !actors */
  function answerWrites(rt: RaftNodeRt, results: readonly [bigint, boolean][]): RaftNodeRt {
    if ((results === null)) {
      return rt;
    } else {
      const idx = head(results)[0];
      const ok = head(results)[1];
      const pend = raftnodertPendW(rt);
      if ((!pend.has(idx))) {
        return answerWrites(rt, tail(results));
      } else {
        const pw = (pend.get(idx) ?? null);
        send(
          raftpendwriteReplyTo(pw),
          RaftReply(
            raftpendwriteRef(pw),
            ResBool((al_truthy(ok) ? al_bool((raftTermAt(raftnodertSt(rt), idx) === raftpendwriteTerm(pw))) : null))
          )
        );
        return answerWrites(raftnodertWithPendW(rt, mapDel(pend, idx)), tail(results));
      }
    }
  }

  /** Report every pending write in keys as not acknowledged (leadership lost or replica crashed). */
  // local
  /** @caps !actors */
  function failWrites(keys: readonly bigint[], pend: ReadonlyMap<bigint, RaftPendWrite>): boolean {
    if ((keys === null)) {
      return true;
    } else {
      const pw = (pend.get(head(keys)) ?? null);
      send(raftpendwriteReplyTo(pw), RaftReply(raftpendwriteRef(pw), ResBool(null)));
      return failWrites(tail(keys), pend);
    }
  }

  /** Report every pending read as unavailable after leadership loss. */
  // local
  /** @caps !actors */
  function failReads(reads: readonly RaftPendRead[]): boolean {
    if ((reads === null)) {
      return true;
    } else {
      const pr = head(reads);
      send(raftpendreadReplyTo(pr), RaftReply(raftpendreadRef(pr), ResVal(null)));
      return failReads(tail(reads));
    }
  }

  /** Count replicas (self included) that acknowledged a heartbeat round at least round. */
  // local
  function countAcked(id: bigint, n: bigint, selfId: bigint, acked: ReadonlyMap<bigint, bigint>, round: bigint, acc: bigint): bigint {
    if ((id >= n)) {
      return acc;
    } else {
      return countAcked(al_wrap((id + 1n)), n, selfId, acked, round, (((id === selfId) || (al_map_get_or(acked, id, 0n) >= round)) ? al_wrap((acc + 1n)) : acc));
    }
  }

  /** Serve every pending read whose heartbeat round reached a quorum once the ReadIndex gate holds. */
  // local
  /** @caps !actors */
  function answerReads(rt: RaftNodeRt, reads: readonly RaftPendRead[], keep: readonly RaftPendRead[]): RaftNodeRt {
    if ((reads === null)) {
      return raftnodertWithPendR(rt, keep);
    } else {
      const pr = head(reads);
      const st = raftnodertSt(rt);
      const ready = (
        al_truthy(raftReadReady(st))
          ? raftMajority(countAcked(0n, raftnodertN(rt), raftnodestateId(st), raftnodertAcked(rt), raftpendreadRound(pr), 0n), raftnodertN(rt))
          : null
      );
      if (al_truthy(ready)) {
        const kv = raftnodestateKv(st);
        const key = raftpendreadKey(pr);
        send(
          raftpendreadReplyTo(pr),
          RaftReply(raftpendreadRef(pr), ResVal((kv.has(key) ? (kv.get(key) ?? null) : null)))
        );
        return answerReads(rt, tail(reads), keep);
      } else {
        return answerReads(rt, tail(reads), cons(pr, keep));
      }
    }
  }

  /** Announce a term or role change to the router's discovery table. */
  // local
  /** @caps !actors */
  function announce(rt: RaftNodeRt): boolean {
    const st = raftnodertSt(rt);
    send(
      raftnodertRouter(rt),
      RouterRole(raftnodestateId(st), raftnodestateTerm(st), raftnodestateRole(st))
    );
    return true;
  }

  /**
   * After each event: commit (for 1-node clusters), apply newly committed entries, answer or fail
   * pending client calls, auto-compact, and announce term/role changes.
   */
  // local
  /** @caps !actors */
  function nodeProgress(old: RaftNodeState, rt: RaftNodeRt): RaftNodeRt {
    const st0 = raftnodertSt(rt);
    const st = ((raftnodertN(rt) === 1n) ? advanceCommitIndex(st0, 1n) : st0);
    const rt1 = ((raftnodestateCommitIndex(st) > raftnodestateLastApplied(st)) ? (() => {
      const ap = applyCollect(st, null);
      return answerWrites(raftnodertWithSt(rt, ap[0]), ap[1]);
    })() : (al_eq(st, st0) ? rt : raftnodertWithSt(rt, st)));
    const leader = al_eq(raftnodestateRole(raftnodertSt(rt1)), sym("leader"));
    const rt2 = (al_truthy(leader) ? ((raftnodertPendR(rt1) === null) ? rt1 : answerReads(rt1, raftnodertPendR(rt1), null)) : (((al_len(raftnodertPendW(rt1)) === 0n) && (raftnodertPendR(rt1) === null)) ? rt1 : (() => {
      failWrites(mapKeys(raftnodertPendW(rt1)), raftnodertPendW(rt1));
      failReads(raftnodertPendR(rt1));
      return raftnodertWithPendR(raftnodertWithPendW(rt1, new Map()), null);
    })()));
    const st2 = raftnodertSt(rt2);
    const rt3 = (
      (al_wrap((raftnodestateLastApplied(st2) - raftnodestateSnapshotIndex(st2))) >= compactThreshold())
        ? raftnodertWithSt(rt2, raftCompactLog(st2))
        : rt2
    );
    if (((!(raftnodestateTerm(old) === raftnodestateTerm(st2))) ||
      (!(al_eq(raftnodestateRole(old), raftnodestateRole(st2)))))) {
      announce(rt3);
    } else {
      true;
    }
    return rt3;
  }

  /** Crash: drop volatile leader/candidate state and pending calls while keeping persistent state. */
  // local
  /** @caps !actors */
  function nodeCrash(rt: RaftNodeRt): RaftNodeRt {
    const st = raftnodertSt(rt);
    const st1 = raftnodestateWithAlive(raftnodestateWithRole(st, sym("follower")), null);
    const rt1 = raftnodertWithDown(
      raftnodertWithPendR(
        raftnodertWithPendW(raftnodertWithVotes(raftnodertWithSt(rt, st1), new Map()), new Map()),
        null
      ),
      true
    );
    announce(rt1);
    return rt1;
  }

  /** Restart: recover term, vote, log and snapshot; rebuild kv from the snapshot and relearn commits. */
  // local
  /** @caps !actors */
  function nodeRestart(rt: RaftNodeRt): RaftNodeRt {
    const st = raftnodertSt(rt);
    const snap = raftnodestateSnapshotIndex(st);
    const st1 = makeRaftnodestate(
      raftnodestateId(st),
      raftnodestateTerm(st),
      sym("follower"),
      raftnodestateVotedFor(st),
      raftnodestateLog(st),
      raftnodestateLastIndex(st),
      raftnodestateLastTerm(st),
      snap,
      snap,
      snap,
      raftnodestateSnapshotTerm(st),
      raftnodestateSnapshotKv(st),
      raftnodestateSnapshotKv(st),
      new Map(),
      new Map(),
      true
    );
    const rt1 = raftnodertWithIdle(
      raftnodertWithLeaderHint(
        raftnodertWithAcked(raftnodertWithDown(raftnodertWithSt(rt, st1), null), new Map()),
        -1n
      ),
      0n
    );
    announce(rt1);
    return rt1;
  }

  /**
   * Logical clock tick: leaders heartbeat; followers and candidates count ticks without leader
   * contact and start an election once the staggered timeout elapses.
   */
  // local
  /** @caps !actors */
  function nodeTick(rt: RaftNodeRt): RaftNodeRt {
    const st = raftnodertSt(rt);
    const idle = al_wrap((raftnodertIdle(rt) + 1n));
    switch (raftnodestateRole(st)) {
      case sym("leader"):
      {
        return leaderRound(rt);
      }
      case sym("follower"):
      case sym("candidate"):
      {
        if ((idle >= electionTicks(st, raftnodertN(rt)))) {
          return startElection(raftnodertWithIdle(rt, 0n));
        } else {
          return raftnodertWithIdle(rt, idle);
        }
      }
      default: {
        return null;
      }
    }
  }

  /** Stop the private ticker actor, if one was started. */
  // local
  /** @caps !actors */
  function stopTicker(rt: RaftNodeRt): string {
    const tk = raftnodertTicker(rt);
    if ((tk === null)) {
      return sym("stopped");
    } else {
      send(tk, TickStop());
      return sym("stopped");
    }
  }

  /** Private ticker actor: sends one NodeTick per period until told to stop. */
  // local
  /** @caps !actors */
  function tickLoop(node: Pid<RaftNodeMsg>): string {
    const __xar_msg = recvTimeout(tickMs()); // recv-match
    if (__xar_msg === null) {
      send(node, NodeTick());
      return tickLoop(node);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TickStop")) {
        return sym("stopped");
      }
      return null;
    }
  }

  /** Crashed replica loop: no timers; drops RPCs and client calls until restarted or stopped. */
  // local
  /** @caps !actors */
  function nodeDownLoop(rt: RaftNodeRt): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeRestart")) {
      return nodeLoop(nodeRestart(rt));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeInspect")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      send(replyTo, RaftReply(ref, ResState(raftnodertSt(rt))));
      return nodeDownLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeCompact")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      send(replyTo, RaftReply(ref, ResBool(null)));
      return nodeDownLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeRpc")) {
      return nodeDownLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeClient")) {
      return nodeDownLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeTick")) {
      return nodeDownLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeCrash")) {
      return nodeDownLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeStop")) {
      return stopTicker(rt);
    }
    return null;
  }

  /** Autonomous replica actor loop handling RPCs, client calls, timers, and fault injection. */
  // local
  /** @caps !actors */
  function nodeLoop(rt: RaftNodeRt): string {
    const old = raftnodertSt(rt);
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeRpc")) {
      const from = __xar_msg.from;
      const rpc = __xar_msg.rpc;
      return nodeLoop(nodeProgress(old, nodeHandleRpc(rt, from, rpc)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeClient")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const req = __xar_msg.req;
      return nodeLoop(nodeProgress(old, nodeHandleClient(rt, replyTo, ref, req)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeInspect")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      send(replyTo, RaftReply(ref, ResState(raftnodertSt(rt))));
      return nodeLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeCompact")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const st1 = raftCompactLog(raftnodertSt(rt));
      send(replyTo, RaftReply(ref, ResBool(al_bool((raftnodestateSnapshotIndex(st1) > 0n)))));
      return nodeLoop(raftnodertWithSt(rt, st1));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeCrash")) {
      return nodeDownLoop(nodeCrash(rt));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeRestart")) {
      return nodeLoop(rt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeTick")) {
      return nodeLoop(nodeProgress(old, nodeTick(rt)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "NodeStop")) {
      return stopTicker(rt);
    }
    return null;
  }

  /** Replica actor entry: start the private ticker, then run the event loop (no idle :after timers). */
  // local
  /** @caps !actors */
  function nodeStart(rt: RaftNodeRt): string {
    return nodeLoop(raftnodertWithTicker(rt, spawn(tickLoop, [self()])));
  }

  /** Spawn every replica actor bound to the router and return the id -> pid map. */
  // local
  /** @caps !actors */
  function spawnNodes(id: bigint, n: bigint, router: Pid<RaftRouterMsg>, nodes: ReadonlyMap<bigint, Pid<RaftNodeMsg>>): ReadonlyMap<bigint, Pid<RaftNodeMsg>> {
    if ((id >= n)) {
      return nodes;
    } else {
      const rt = makeRaftnodert(
        initialState(id),
        n,
        router,
        new Map(),
        -1n,
        0n,
        new Map(),
        new Map(),
        null,
        null,
        0n,
        null
      );
      const p = spawn(nodeStart, [rt]);
      return spawnNodes(al_wrap((id + 1n)), n, router, mapPut(nodes, id, p));
    }
  }

  /** Return the partition label of one node id (default 0). */
  // local
  function nodeGroup(groups: ReadonlyMap<bigint, bigint>, id: bigint): bigint {
    return al_map_get_or(groups, id, 0n);
  }

  /** Return true when a node id is in range and currently alive. */
  // local
  function routerAliveP(rs: RaftRouterSt, id: bigint): boolean {
    return (
      (id >= 0n)
        ? ((id < raftrouterstN(rs)) ? al_map_get_or(raftrouterstAlive(rs), id, null) : null)
        : null
    );
  }

  /** Return true when two live nodes share a partition component. */
  // local
  function routerLinkP(rs: RaftRouterSt, a: bigint, b: bigint): boolean {
    return (
      al_truthy(routerAliveP(rs, a))
        ? (
          al_truthy(routerAliveP(rs, b))
            ? al_bool((nodeGroup(raftrouterstGroups(rs), a) === nodeGroup(raftrouterstGroups(rs), b)))
            : null
        )
        : null
    );
  }

  /** Count live nodes carrying one partition label. */
  // local
  function liveInGroup(rs: RaftRouterSt, id: bigint, group: bigint, acc: bigint): bigint {
    if ((id >= raftrouterstN(rs))) {
      return acc;
    } else {
      return liveInGroup(rs, al_wrap((id + 1n)), group, (
        (al_truthy(routerAliveP(rs, id)) && (nodeGroup(raftrouterstGroups(rs), id) === group))
          ? al_wrap((acc + 1n))
          : acc
      ));
    }
  }

  /** Discovery: the highest-term live self-announced leader whose component holds a majority. */
  // local
  function routerBestLeader(rs: RaftRouterSt, id: bigint, best: bigint, bestTerm: bigint): bigint {
    if ((id >= raftrouterstN(rs))) {
      return best;
    } else {
      const term = al_map_get_or(raftrouterstTerms(rs), id, 0n);
      if ((al_truthy(routerAliveP(rs, id)) &&
        al_eq(al_map_get_or(raftrouterstRoles(rs), id, sym("follower")), sym("leader")) &&
        al_truthy(raftMajority(liveInGroup(rs, 0n, nodeGroup(raftrouterstGroups(rs), id), 0n), raftrouterstN(rs))) &&
        (term > bestTerm))) {
        return routerBestLeader(rs, al_wrap((id + 1n)), id, term);
      } else {
        return routerBestLeader(rs, al_wrap((id + 1n)), best, bestTerm);
      }
    }
  }

  /** Recompute and cache the discovered majority-backed leader id after topology/role changes. */
  // local
  function routerRefreshLeader(rs: RaftRouterSt): RaftRouterSt {
    return raftrouterstWithCachedLeader(rs, routerBestLeader(rs, 0n, -1n, -1n));
  }

  /** Deliver one RPC to a node when the link is currently up. */
  // local
  /** @caps !actors */
  function routerDeliver(rs: RaftRouterSt, from: bigint, to: bigint, rpc: RaftRpc): boolean {
    if (al_truthy(routerLinkP(rs, from, to))) {
      send((raftrouterstNodes(rs).get(to) ?? null), NodeRpc(from, rpc));
      return true;
    } else {
      return null;
    }
  }

  /** Return true when a chaos period is enabled and divides the message counter. */
  // local
  function chaosHit(every: bigint, counter: bigint): boolean {
    return (al_bool((every > 0n)) && al_bool((al_mod(counter, every) === 0n)));
  }

  /** Release a message held back for reordering (it is now delivered after a later message). */
  // local
  /** @caps !actors */
  function releaseHeld(rs: RaftRouterSt): RaftRouterSt {
    const held = raftrouterstHeld(rs);
    if ((held === null)) {
      return rs;
    } else {
      routerDeliver(rs, raftrouterstHeldFrom(rs), raftrouterstHeldTo(rs), held);
      return raftrouterstWithHeld(rs, null);
    }
  }

  /**
   * Forward one peer RPC, applying partitions, liveness, and deterministic drop/dup/reorder chaos.
   * Fast-paths the common zero-chaos case without modulo arithmetic or HAMT stat updates.
   */
  // local
  /** @caps !actors */
  function routerForward(rs: RaftRouterSt, from: bigint, to: bigint, rpc: RaftRpc): RaftRouterSt {
    if ((!(al_truthy(routerLinkP(rs, from, to))))) {
      return raftrouterstWithStatDrop(rs, al_wrap((raftrouterstStatDrop(rs) + 1n)));
    } else if (((raftrouterstDropEvery(rs) === 0n) &&
      (raftrouterstDupEvery(rs) === 0n) &&
      (raftrouterstReorderEvery(rs) === 0n) &&
      (raftrouterstHeld(rs) === null))) {
      send((raftrouterstNodes(rs).get(to) ?? null), NodeRpc(from, rpc));
      return raftrouterstWithStatFwd(
        raftrouterstWithCounter(rs, al_wrap((raftrouterstCounter(rs) + 1n))),
        al_wrap((raftrouterstStatFwd(rs) + 1n))
      );
    } else {
      const c = al_wrap((raftrouterstCounter(rs) + 1n));
      const rs1 = raftrouterstWithCounter(rs, c);
      if (al_truthy(chaosHit(raftrouterstDropEvery(rs1), c))) {
        return raftrouterstWithStatDrop(rs1, al_wrap((raftrouterstStatDrop(rs1) + 1n)));
      } else if (al_truthy(chaosHit(raftrouterstDupEvery(rs1), c))) {
        routerDeliver(rs1, from, to, rpc);
        routerDeliver(rs1, from, to, rpc);
        return releaseHeld(raftrouterstWithStatDup(
          raftrouterstWithStatFwd(rs1, al_wrap((raftrouterstStatFwd(rs1) + 1n))),
          al_wrap((raftrouterstStatDup(rs1) + 1n))
        ));
      } else if ((al_truthy(chaosHit(raftrouterstReorderEvery(rs1), c)) && (raftrouterstHeld(rs1) === null))) {
        return setSt(rs1, raftrouterstWithStatReord(al_wrap((raftrouterstStatReord(rs1) + 1n))), raftrouterstWithHeldFrom(from), raftrouterstWithHeldTo(to), raftrouterstWithHeld(rpc));
      } else {
        routerDeliver(rs1, from, to, rpc);
        return releaseHeld(raftrouterstWithStatFwd(rs1, al_wrap((raftrouterstStatFwd(rs1) + 1n))));
      }
    }
  }

  /** Replace each listed in-range node's partition label. */
  // local
  function labelGroup(ids: readonly bigint[], label: bigint, groups: ReadonlyMap<bigint, bigint>, n: bigint): ReadonlyMap<bigint, bigint> {
    if ((ids === null)) {
      return groups;
    } else {
      const id = head(ids);
      return labelGroup(tail(ids), label, (((id >= 0n) && (id < n)) ? mapPut(groups, id, label) : groups), n);
    }
  }

  /** Set every node's partition label to one value. */
  // local
  function fillGroups(id: bigint, n: bigint, label: bigint, groups: ReadonlyMap<bigint, bigint>): ReadonlyMap<bigint, bigint> {
    if ((id >= n)) {
      return groups;
    } else {
      return fillGroups(al_wrap((id + 1n)), n, label, mapPut(groups, id, label));
    }
  }

  /** Stop every replica actor in an id list. */
  // local
  /** @caps !actors */
  function stopNodes(ids: readonly bigint[], nodes: ReadonlyMap<bigint, Pid<RaftNodeMsg>>): boolean {
    if ((ids === null)) {
      return true;
    } else {
      send((nodes.get(head(ids)) ?? null), NodeStop());
      return stopNodes(tail(ids), nodes);
    }
  }

  /** Forward a request to a node actor, or reply with the fallback result when it is absent. */
  // local
  /** @caps !actors */
  function routerToNode(rs: RaftRouterSt, id: bigint, msg: RaftNodeMsg, replyTo: Pid<RaftReplyMsg>, ref: bigint, fallback: RaftResult): boolean {
    if (((id >= 0n) && (id < raftrouterstN(rs)) && raftrouterstNodes(rs).has(id))) {
      send((raftrouterstNodes(rs).get(id) ?? null), msg);
    } else {
      send(replyTo, RaftReply(ref, fallback));
    }
    return true;
  }

  /** Transport router loop: blocks without timers, forwarding peer RPCs and serving controls. */
  // local
  /** @caps !actors */
  function routerLoop(rs: RaftRouterSt): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterRpc")) {
      const from = __xar_msg.from;
      const to = __xar_msg.to;
      const rpc = __xar_msg.rpc;
      return routerLoop(routerForward(rs, from, to, rpc));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterRole")) {
      const id = __xar_msg.id;
      const term = __xar_msg.term;
      const role = __xar_msg.role;
      return routerLoop(routerRefreshLeader(raftrouterstWithRoles(
        raftrouterstWithTerms(rs, mapPut(raftrouterstTerms(rs), id, term)),
        mapPut(raftrouterstRoles(rs), id, role)
      )));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterAttach")) {
      const nodes = __xar_msg.nodes;
      return routerLoop(raftrouterstWithNodes(rs, nodes));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterNewRef")) {
      const replyTo = __xar_msg.replyTo;
      send(replyTo, RaftRefReply(raftrouterstNextRef(rs)));
      return routerLoop(raftrouterstWithNextRef(rs, al_wrap((raftrouterstNextRef(rs) + 1n))));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterClient")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const target = __xar_msg.target;
      const req = __xar_msg.req;
      const tgt = ((target >= 0n) ? target : raftrouterstCachedLeader(rs));
      if (al_truthy(routerAliveP(rs, tgt))) {
        routerToNode(rs, tgt, NodeClient(replyTo, ref, req), replyTo, ref, ResNotLeader(-1n));
      } else {
        send(replyTo, RaftReply(ref, ResNotLeader(-1n)));
        true;
      }
      return routerLoop(rs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterInspect")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const id = __xar_msg.id;
      routerToNode(rs, id, NodeInspect(replyTo, ref), replyTo, ref, ResState(null));
      return routerLoop(rs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterLeader")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      send(replyTo, RaftReply(ref, ResLeader(raftrouterstCachedLeader(rs))));
      return routerLoop(rs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterPartition")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const a = __xar_msg.groupA;
      const b = __xar_msg.groupB;
      const n = raftrouterstN(rs);
      const g = labelGroup(b, 1n, labelGroup(a, 0n, fillGroups(0n, n, 2n, new Map()), n), n);
      send(replyTo, RaftReply(ref, ResBool(true)));
      return routerLoop(routerRefreshLeader(raftrouterstWithGroups(rs, g)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterHeal")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      send(replyTo, RaftReply(ref, ResBool(true)));
      return routerLoop(routerRefreshLeader(raftrouterstWithGroups(rs, fillGroups(0n, raftrouterstN(rs), 0n, new Map()))));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterAlive")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const id = __xar_msg.id;
      const alive = __xar_msg.alive;
      if (((id >= 0n) && (id < raftrouterstN(rs)) && raftrouterstNodes(rs).has(id))) {
        send((raftrouterstNodes(rs).get(id) ?? null), (al_truthy(alive) ? NodeRestart() : NodeCrash()));
        send(replyTo, RaftReply(ref, ResBool(true)));
        return routerLoop(routerRefreshLeader(raftrouterstWithAlive(rs, mapPut(raftrouterstAlive(rs), id, alive))));
      } else {
        send(replyTo, RaftReply(ref, ResBool(null)));
        return routerLoop(rs);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterSnapshot")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const lid = raftrouterstCachedLeader(rs);
      routerToNode(rs, lid, NodeCompact(replyTo, ref), replyTo, ref, ResBool(null));
      return routerLoop(rs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterChaos")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const dropEvery = __xar_msg.dropEvery;
      const dupEvery = __xar_msg.dupEvery;
      const reorderEvery = __xar_msg.reorderEvery;
      const rs1 = setSt(rs, raftrouterstWithDropEvery(dropEvery), raftrouterstWithDupEvery(dupEvery), raftrouterstWithReorderEvery(reorderEvery));
      const rs2 = ((reorderEvery > 0n) ? rs1 : releaseHeld(rs1));
      send(replyTo, RaftReply(ref, ResBool(true)));
      return routerLoop(rs2);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterStats")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      send(
        replyTo,
        RaftReply(
          ref,
          ResStats(
            raftrouterstStatFwd(rs),
            raftrouterstStatDrop(rs),
            raftrouterstStatDup(rs),
            raftrouterstStatReord(rs)
          )
        )
      );
      return routerLoop(rs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "RouterStop")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      stopNodes(mapKeys(raftrouterstNodes(rs)), raftrouterstNodes(rs));
      send(replyTo, RaftReply(ref, ResBool(true)));
      return sym("stopped");
    }
    return null;
  }

  /** Build the initial router state with every node alive in one component. */
  // local
  function initialRouterSt(n: bigint): RaftRouterSt {
    return makeRaftrouterst(
      n,
      new Map(),
      fillGroups(0n, n, 0n, new Map()),
      aliveAll(0n, n, new Map()),
      new Map(),
      new Map(),
      -1n,
      1n,
      0n,
      0n,
      0n,
      0n,
      -1n,
      -1n,
      null,
      0n,
      0n,
      0n,
      0n
    );
  }

  /** Mark node ids [id, n) alive. */
  // local
  function aliveAll(id: bigint, n: bigint, acc: ReadonlyMap<bigint, boolean>): ReadonlyMap<bigint, boolean> {
    if ((id >= n)) {
      return acc;
    } else {
      return aliveAll(al_wrap((id + 1n)), n, mapPut(acc, id, true));
    }
  }

  /**
   * Allocate a fresh cluster-unique request reference (-1 when the router is unreachable).
   * A late RaftRefReply from an earlier timed-out allocation is still unique, so it is safe to use.
   */
  // local
  /** @caps !actors */
  function newRef(cluster: RaftCluster): bigint {
    send(raftclusterRouter(cluster), RouterNewRef(self()));
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return -1n;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RaftRefReply")) {
        const r = __xar_m.ref;
        return r;
      }
      return null;
    }
  }

  /** Discard queued replies to older (timed-out) requests so they never answer a later call. */
  // local
  /** @caps !actors */
  function drainStale(ref: bigint): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RaftReply")) {
        const r = __xar_m.ref;
        if ((r < ref)) {
          return drainStale(ref);
        }
      }
      return null;
    }
  }

  /** Wait at most timeout-ms for the reply carrying exactly ref; nil on timeout. */
  // local
  /** @caps !actors */
  function awaitReply(ref: bigint, timeoutMs: bigint): RaftResult | null {
    const ms = ((timeoutMs > 0n) ? timeoutMs : 0n);
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RaftReply")) {
        const r = __xar_m.ref;
        const res = __xar_m.res;
        if ((r === ref)) {
          return res;
        }
      }
      return null;
    }
  }

  /** Send one correlated control request to the router and await its typed result. */
  // local
  /** @caps !actors */
  function routerCall(cluster: RaftCluster, ref: bigint, msg: RaftRouterMsg, timeoutMs: bigint): RaftResult | null {
    if ((ref < 0n)) {
      return null;
    } else {
      drainStale(ref);
      send(raftclusterRouter(cluster), msg);
      return awaitReply(ref, timeoutMs);
    }
  }

  /** Sleep for ms milliseconds without consuming any mailbox message. */
  // local
  /** @caps !actors */
  function sleepMs(ms: bigint): boolean {
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      return null;
    }
  }

  /**
   * Route one client request (target -1 = discovered leader) with a strict per-attempt deadline;
   * untargeted calls retry redirects while budget remains.
   */
  // local
  /** @caps !actors */
  function clientCall(cluster: RaftCluster, target: bigint, req: RaftClientReq, budget: bigint): RaftResult | null {
    const ref = newRef(cluster);
    if ((ref < 0n)) {
      return null;
    } else {
      drainStale(ref);
      send(raftclusterRouter(cluster), RouterClient(self(), ref, target, req));
      const res = awaitReply(ref, budget);
      if ((res === null)) {
        return null;
      } else if (((target < 0n) &&
        (budget > 20n) &&
        al_truthy((() => {
          const __xar_m = res;
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ResNotLeader")) {
            return true;
          }
          return null;
        })()))) {
        sleepMs(15n);
        return clientCall(cluster, target, req, al_wrap((budget - 20n)));
      } else {
        return res;
      }
    }
  }

  /** Extract a boolean outcome; any other result or a timeout is nil (not acknowledged). */
  // local
  function resultBool(res: RaftResult | null): boolean {
    if ((res === null)) {
      return null;
    } else {
      const __xar_m = res;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ResBool")) {
        const ok = __xar_m.ok;
        return ok;
      }
      return null;
    }
  }

  /** Extract a read value; redirects, timeouts and other results are nil. */
  // local
  function resultVal(res: RaftResult | null): string | null {
    if ((res === null)) {
      return null;
    } else {
      const __xar_m = res;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ResVal")) {
        const v = __xar_m.val;
        return v;
      }
      return null;
    }
  }

  /** Start n autonomous replicas plus the router and wait (up to 3 s) for an elected leader. */
  /** @caps !actors */
  export function raftClusterStart(n: bigint): RaftCluster {
    if ((n <= 0n)) {
      throw new Error("raft-cluster-start: n must be positive");
    } else {
      const router = spawn(routerLoop, [initialRouterSt(n)]);
      const nodes = spawnNodes(0n, n, router, new Map());
      const cluster = makeRaftcluster(n, router);
      send(router, RouterAttach(nodes));
      raftAwaitLeader(cluster, 3000n);
      return cluster;
    }
  }

  /** Linearizable put via the discovered leader; nil means not acknowledged within timeout-ms. */
  /** @caps !actors */
  export function raftKvPut(cluster: RaftCluster, key: string, val: string, timeoutMs: bigint): boolean {
    return resultBool(clientCall(cluster, -1n, ClientWrite([sym("put"), key, val, ""]), timeoutMs));
  }

  /** Put submitted directly to one replica (fails on followers, stale or minority leaders). */
  /** @caps !actors */
  export function raftKvPutOn(cluster: RaftCluster, nodeId: bigint, key: string, val: string, timeoutMs: bigint): boolean {
    return resultBool(clientCall(cluster, nodeId, ClientWrite([sym("put"), key, val, ""]), timeoutMs));
  }

  /** Linearizable ReadIndex get via the discovered leader (nil when absent or unavailable). */
  /** @caps !actors */
  export function raftKvGet(cluster: RaftCluster, key: string, timeoutMs: bigint): string | null {
    return resultVal(clientCall(cluster, -1n, ClientRead(key), timeoutMs));
  }

  /** ReadIndex get on one replica (nil on followers, partitioned or not-yet-ready leaders). */
  /** @caps !actors */
  export function raftKvGetOn(cluster: RaftCluster, nodeId: bigint, key: string, timeoutMs: bigint): string | null {
    return resultVal(clientCall(cluster, nodeId, ClientRead(key), timeoutMs));
  }

  /** Replicated delete via the discovered leader. */
  /** @caps !actors */
  export function raftKvDel(cluster: RaftCluster, key: string, timeoutMs: bigint): boolean {
    return resultBool(clientCall(cluster, -1n, ClientWrite([sym("del"), key, "", ""]), timeoutMs));
  }

  /** Replicated delete submitted directly to one replica. */
  /** @caps !actors */
  export function raftKvDelOn(cluster: RaftCluster, nodeId: bigint, key: string, timeoutMs: bigint): boolean {
    return resultBool(clientCall(cluster, nodeId, ClientWrite([sym("del"), key, "", ""]), timeoutMs));
  }

  /** Atomic compare-and-set through the replicated log (t only when committed and matched). */
  /** @caps !actors */
  export function raftKvCas(cluster: RaftCluster, key: string, expected: string, newVal: string, timeoutMs: bigint): boolean {
    return resultBool(clientCall(cluster, -1n, ClientWrite([sym("cas"), key, expected, newVal]), timeoutMs));
  }

  /** Atomic compare-and-set submitted directly to one replica. */
  /** @caps !actors */
  export function raftKvCasOn(cluster: RaftCluster, nodeId: bigint, key: string, expected: string, newVal: string, timeoutMs: bigint): boolean {
    return resultBool(clientCall(cluster, nodeId, ClientWrite([sym("cas"), key, expected, newVal]), timeoutMs));
  }

  /** Split the transport into group-a, group-b, and a third group of all unlisted nodes. */
  /** @caps !actors */
  export function raftPartition(cluster: RaftCluster, groupA: readonly bigint[], groupB: readonly bigint[]): boolean {
    return resultBool(rcall(cluster, routerpartition, groupA, groupB));
  }

  /** Restore full transport connectivity. */
  /** @caps !actors */
  export function raftHeal(cluster: RaftCluster): boolean {
    return resultBool(rcall(cluster, routerheal));
  }

  /** Crash one replica: it stops participating but keeps persistent state for restart. */
  /** @caps !actors */
  export function raftKillNode(cluster: RaftCluster, id: bigint): boolean {
    return resultBool(rcall(cluster, routeralive, id, null));
  }

  /** Restart one replica; it catches up from AppendEntries or an InstallSnapshot. */
  /** @caps !actors */
  export function raftRestartNode(cluster: RaftCluster, id: bigint): boolean {
    return resultBool(rcall(cluster, routeralive, id, true));
  }

  /** Enable deterministic transport chaos: drop, duplicate, or reorder every k-th peer RPC (0 = off). */
  /** @caps !actors */
  export function raftSetChaos(cluster: RaftCluster, dropEvery: bigint, dupEvery: bigint, reorderEvery: bigint): boolean {
    return resultBool(rcall(cluster, routerchaos, dropEvery, dupEvery, reorderEvery));
  }

  /** Return #(forwarded dropped duplicated reordered) peer RPC counters, or nil on timeout. */
  /** @caps !actors */
  export function raftChaosStats(cluster: RaftCluster): [bigint, bigint, bigint, bigint] | null {
    return rcallAs(cluster, routerstats, null, null, ResStats(f, d, u, r), [f, d, u, r]);
  }

  /** Return the discovered majority-backed leader id, or -1 while none is known. */
  /** @caps !actors */
  export function raftLeader(cluster: RaftCluster): bigint {
    return rcallAs(cluster, routerleader, null, -1n, ResLeader(id), id);
  }

  /** Poll for a majority-backed leader for up to timeout-ms, returning its id or -1. */
  /** @caps !actors */
  export function raftAwaitLeader(cluster: RaftCluster, timeoutMs: bigint): bigint {
    const lid = raftLeader(cluster);
    if (((lid >= 0n) || (timeoutMs <= 0n))) {
      return lid;
    } else {
      sleepMs(10n);
      return raftAwaitLeader(cluster, al_wrap((timeoutMs - 10n)));
    }
  }

  /** Return a snapshot of one replica's Raft state (alive is nil while crashed), or nil. */
  /** @caps !actors */
  export function raftNodeState(cluster: RaftCluster, id: bigint): RaftNodeState | null {
    return rcallAs(cluster, routerinspect, id(), null, ResState(st), st);
  }

  /** Compact the discovered leader at lastApplied; lagging peers then receive InstallSnapshot. */
  /** @caps !actors */
  export function raftSnapshot(cluster: RaftCluster): boolean {
    return resultBool(rcall(cluster, routersnapshot));
  }

  /** Stop the router and every replica actor. */
  /** @caps !actors */
  export function raftClusterStop(cluster: RaftCluster): boolean {
    return resultBool(rcall(cluster, routerstop));
  }

}

