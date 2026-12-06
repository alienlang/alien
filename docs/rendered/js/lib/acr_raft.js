// [Alien pure view (js) | 115 fns, 14 structs | 56 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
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

// module acr_raft

// export: raftcommand, raftlogentry, raftnodestate, raftcluster, raftrole, make-raftlogentry, make-raftnodestate, raftlogentry-term, raftlogentry-index, raftlogentry-cmd, raftnodestate-id, raftnodestate-term, raftnodestate-role, raftnodestate-voted-for, raftnodestate-log, raftnodestate-last-index, raftnodestate-last-term, raftnodestate-commit-index, raftnodestate-last-applied, raftnodestate-snapshot-index, raftnodestate-snapshot-term, raftnodestate-snapshot-kv, raftnodestate-kv, raftnodestate-next-index, raftnodestate-match-index, raftnodestate-alive, raft-role-of, raft-majority, raft-log-up-to-date, raft-term-at, raft-log-length, raft-log-entries, raft-make-node, raft-request-vote, raft-handle-vote-reply, raft-become-leader, raft-client-append, raft-append-entries, raft-handle-append-reply, raft-advance-commit, raft-install-snapshot, raft-handle-snapshot-reply, raft-compact-log, raft-apply-committed, raft-read-ready, raft-cluster-start, raft-kv-put, raft-kv-get, raft-kv-del, raft-kv-cas, raft-kv-put-on, raft-kv-get-on, raft-kv-del-on, raft-kv-cas-on, raft-partition, raft-heal, raft-kill-node, raft-restart-node, raft-set-chaos, raft-chaos-stats, raft-leader, raft-await-leader, raft-node-state, raft-snapshot, raft-cluster-stop

/** Raft server role (section 5.1); a closed union so role dispatch is exhaustive and typo-proof. */
/** @typedef {("follower" | "candidate" | "leader")} AcrRaft__RaftRole */

/** Fixed-shape command tuple storing tag, key, expected/current value, and replacement value. */
/** @typedef {[string, string, string, string]} AcrRaft__RaftCommand */

/** A Raft log record carrying its originating term, absolute index, and state-machine command. */
class AcrRaft__RaftLogEntry {
  constructor(term, index, cmd) {
    this.term = term;
    this.index = index;
    this.cmd = cmd;
    Object.freeze(this);
  }
}

/**
 * Complete persistent and volatile state for one Raft replica. The log is an absolute-index
 * map holding entries in (snapshot-index, last-index], with the tail term cached for O(1) access.
 */
class AcrRaft__RaftNodeState {
  constructor(id, term, role, votedFor, log, lastIndex, lastTerm, commitIndex, lastApplied, snapshotIndex, snapshotTerm, snapshotKv, kv, nextIndex, matchIndex, alive) {
    this.id = id;
    this.term = term;
    this.role = role;
    this.votedFor = votedFor;
    this.log = log;
    this.lastIndex = lastIndex;
    this.lastTerm = lastTerm;
    this.commitIndex = commitIndex;
    this.lastApplied = lastApplied;
    this.snapshotIndex = snapshotIndex;
    this.snapshotTerm = snapshotTerm;
    this.snapshotKv = snapshotKv;
    this.kv = kv;
    this.nextIndex = nextIndex;
    this.matchIndex = matchIndex;
    this.alive = alive;
    Object.freeze(this);
  }
}

/** Typed result payload returned to a client for one correlated request reference. */
/** @typedef {{ tag: "AcrRaft__ResBool", ok: boolean } | { tag: "AcrRaft__ResVal", val: (string | null) } | { tag: "AcrRaft__ResNotLeader", hint: bigint } | { tag: "AcrRaft__ResLeader", leaderId: bigint } | { tag: "AcrRaft__ResState", st: (AcrRaft__RaftNodeState | null) } | { tag: "AcrRaft__ResStats", forwarded: bigint, dropped: bigint, duplicated: bigint, reordered: bigint }} AcrRaft__RaftResult */
/** @param {boolean} ok @returns {AcrRaft__RaftResult} */
function AcrRaft__ResBool(ok) { return { tag: "AcrRaft__ResBool", ok }; }
/** @param {(string | null)} val @returns {AcrRaft__RaftResult} */
function AcrRaft__ResVal(val) { return { tag: "AcrRaft__ResVal", val }; }
/** @param {bigint} hint @returns {AcrRaft__RaftResult} */
function AcrRaft__ResNotLeader(hint) { return { tag: "AcrRaft__ResNotLeader", hint }; }
/** @param {bigint} leaderId @returns {AcrRaft__RaftResult} */
function AcrRaft__ResLeader(leaderId) { return { tag: "AcrRaft__ResLeader", leaderId }; }
/** @param {(AcrRaft__RaftNodeState | null)} st @returns {AcrRaft__RaftResult} */
function AcrRaft__ResState(st) { return { tag: "AcrRaft__ResState", st }; }
/** @param {bigint} forwarded @param {bigint} dropped @param {bigint} duplicated @param {bigint} reordered @returns {AcrRaft__RaftResult} */
function AcrRaft__ResStats(forwarded, dropped, duplicated, reordered) { return { tag: "AcrRaft__ResStats", forwarded, dropped, duplicated, reordered }; }

/** Reply messages delivered to client actors; every RaftReply carries its request reference. */
/** @typedef {{ tag: "AcrRaft__RaftRefReply", ref: bigint } | { tag: "AcrRaft__RaftReply", ref: bigint, res: AcrRaft__RaftResult }} AcrRaft__RaftReplyMsg */
/** @param {bigint} ref @returns {AcrRaft__RaftReplyMsg} */
function AcrRaft__RaftRefReply(ref) { return { tag: "AcrRaft__RaftRefReply", ref }; }
/** @param {bigint} ref @param {AcrRaft__RaftResult} res @returns {AcrRaft__RaftReplyMsg} */
function AcrRaft__RaftReply(ref, res) { return { tag: "AcrRaft__RaftReply", ref, res }; }

/** Raft peer-to-peer RPCs and replies; rounds let a leader confirm ReadIndex heartbeat quorums. */
/** @typedef {{ tag: "AcrRaft__RpcVoteReq", term: bigint, lastIndex: bigint, lastTerm: bigint } | { tag: "AcrRaft__RpcVoteResp", term: bigint, granted: boolean } | { tag: "AcrRaft__RpcAppendReq", term: bigint, prevIndex: bigint, prevTerm: bigint, entries: readonly AcrRaft__RaftLogEntry[], leaderCommit: bigint, round: bigint } | { tag: "AcrRaft__RpcAppendResp", term: bigint, success: boolean, matchIdx: bigint, round: bigint } | { tag: "AcrRaft__RpcSnapReq", term: bigint, lastIndex: bigint, lastTerm: bigint, kv: ReadonlyMap<string, string>, round: bigint } | { tag: "AcrRaft__RpcSnapResp", term: bigint, success: boolean, lastIndex: bigint, round: bigint }} AcrRaft__RaftRpc */
/** @param {bigint} term @param {bigint} lastIndex @param {bigint} lastTerm @returns {AcrRaft__RaftRpc} */
function AcrRaft__RpcVoteReq(term, lastIndex, lastTerm) { return { tag: "AcrRaft__RpcVoteReq", term, lastIndex, lastTerm }; }
/** @param {bigint} term @param {boolean} granted @returns {AcrRaft__RaftRpc} */
function AcrRaft__RpcVoteResp(term, granted) { return { tag: "AcrRaft__RpcVoteResp", term, granted }; }
/** @param {bigint} term @param {bigint} prevIndex @param {bigint} prevTerm @param {readonly AcrRaft__RaftLogEntry[]} entries @param {bigint} leaderCommit @param {bigint} round @returns {AcrRaft__RaftRpc} */
function AcrRaft__RpcAppendReq(term, prevIndex, prevTerm, entries, leaderCommit, round) { return { tag: "AcrRaft__RpcAppendReq", term, prevIndex, prevTerm, entries, leaderCommit, round }; }
/** @param {bigint} term @param {boolean} success @param {bigint} matchIdx @param {bigint} round @returns {AcrRaft__RaftRpc} */
function AcrRaft__RpcAppendResp(term, success, matchIdx, round) { return { tag: "AcrRaft__RpcAppendResp", term, success, matchIdx, round }; }
/** @param {bigint} term @param {bigint} lastIndex @param {bigint} lastTerm @param {ReadonlyMap<string, string>} kv @param {bigint} round @returns {AcrRaft__RaftRpc} */
function AcrRaft__RpcSnapReq(term, lastIndex, lastTerm, kv, round) { return { tag: "AcrRaft__RpcSnapReq", term, lastIndex, lastTerm, kv, round }; }
/** @param {bigint} term @param {boolean} success @param {bigint} lastIndex @param {bigint} round @returns {AcrRaft__RaftRpc} */
function AcrRaft__RpcSnapResp(term, success, lastIndex, round) { return { tag: "AcrRaft__RpcSnapResp", term, success, lastIndex, round }; }

/** Client commands accepted by a leader replica. */
/** @typedef {{ tag: "AcrRaft__ClientWrite", cmd: AcrRaft__RaftCommand } | { tag: "AcrRaft__ClientRead", key: string }} AcrRaft__RaftClientReq */
/** @param {AcrRaft__RaftCommand} cmd @returns {AcrRaft__RaftClientReq} */
function AcrRaft__ClientWrite(cmd) { return { tag: "AcrRaft__ClientWrite", cmd }; }
/** @param {string} key @returns {AcrRaft__RaftClientReq} */
function AcrRaft__ClientRead(key) { return { tag: "AcrRaft__ClientRead", key }; }

/** Messages accepted by each autonomous replica actor. */
/** @typedef {{ tag: "AcrRaft__NodeRpc", from: bigint, rpc: AcrRaft__RaftRpc } | { tag: "AcrRaft__NodeClient", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint, req: AcrRaft__RaftClientReq } | { tag: "AcrRaft__NodeInspect", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint } | { tag: "AcrRaft__NodeCompact", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint } | { tag: "AcrRaft__NodeTick" } | { tag: "AcrRaft__NodeCrash" } | { tag: "AcrRaft__NodeRestart" } | { tag: "AcrRaft__NodeStop" }} AcrRaft__RaftNodeMsg */
/** @param {bigint} from @param {AcrRaft__RaftRpc} rpc @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeRpc(from, rpc) { return { tag: "AcrRaft__NodeRpc", from, rpc }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {AcrRaft__RaftClientReq} req @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeClient(replyTo, ref, req) { return { tag: "AcrRaft__NodeClient", replyTo, ref, req }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeInspect(replyTo, ref) { return { tag: "AcrRaft__NodeInspect", replyTo, ref }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeCompact(replyTo, ref) { return { tag: "AcrRaft__NodeCompact", replyTo, ref }; }
/** @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeTick() { return { tag: "AcrRaft__NodeTick" }; }
/** @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeCrash() { return { tag: "AcrRaft__NodeCrash" }; }
/** @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeRestart() { return { tag: "AcrRaft__NodeRestart" }; }
/** @returns {AcrRaft__RaftNodeMsg} */
function AcrRaft__NodeStop() { return { tag: "AcrRaft__NodeStop" }; }

/** Messages accepted by a replica's private heartbeat ticker actor. */
/** @typedef {{ tag: "AcrRaft__TickStop" }} AcrRaft__RaftTickMsg */
/** @returns {AcrRaft__RaftTickMsg} */
function AcrRaft__TickStop() { return { tag: "AcrRaft__TickStop" }; }

/** Messages accepted by the transport router (peer RPC forwarding, discovery, and test controls). */
/** @typedef {{ tag: "AcrRaft__RouterAttach", nodes: ReadonlyMap<bigint, Pid<AcrRaft__RaftNodeMsg>> } | { tag: "AcrRaft__RouterRpc", from: bigint, to: bigint, rpc: AcrRaft__RaftRpc } | { tag: "AcrRaft__RouterRole", id: bigint, term: bigint, role: AcrRaft__RaftRole } | { tag: "AcrRaft__RouterNewRef", replyTo: Pid<AcrRaft__RaftReplyMsg> } | { tag: "AcrRaft__RouterClient", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint, target: bigint, req: AcrRaft__RaftClientReq } | { tag: "AcrRaft__RouterInspect", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint, id: bigint } | { tag: "AcrRaft__RouterLeader", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint } | { tag: "AcrRaft__RouterPartition", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint, groupA: readonly bigint[], groupB: readonly bigint[] } | { tag: "AcrRaft__RouterHeal", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint } | { tag: "AcrRaft__RouterAlive", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint, id: bigint, alive: boolean } | { tag: "AcrRaft__RouterSnapshot", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint } | { tag: "AcrRaft__RouterChaos", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint, dropEvery: bigint, dupEvery: bigint, reorderEvery: bigint } | { tag: "AcrRaft__RouterStats", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint } | { tag: "AcrRaft__RouterStop", replyTo: Pid<AcrRaft__RaftReplyMsg>, ref: bigint }} AcrRaft__RaftRouterMsg */
/** @param {ReadonlyMap<bigint, Pid<AcrRaft__RaftNodeMsg>>} nodes @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterAttach(nodes) { return { tag: "AcrRaft__RouterAttach", nodes }; }
/** @param {bigint} from @param {bigint} to @param {AcrRaft__RaftRpc} rpc @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterRpc(from, to, rpc) { return { tag: "AcrRaft__RouterRpc", from, to, rpc }; }
/** @param {bigint} id @param {bigint} term @param {AcrRaft__RaftRole} role @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterRole(id, term, role) { return { tag: "AcrRaft__RouterRole", id, term, role }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterNewRef(replyTo) { return { tag: "AcrRaft__RouterNewRef", replyTo }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {bigint} target @param {AcrRaft__RaftClientReq} req @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterClient(replyTo, ref, target, req) { return { tag: "AcrRaft__RouterClient", replyTo, ref, target, req }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {bigint} id @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterInspect(replyTo, ref, id) { return { tag: "AcrRaft__RouterInspect", replyTo, ref, id }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterLeader(replyTo, ref) { return { tag: "AcrRaft__RouterLeader", replyTo, ref }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {readonly bigint[]} groupA @param {readonly bigint[]} groupB @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterPartition(replyTo, ref, groupA, groupB) { return { tag: "AcrRaft__RouterPartition", replyTo, ref, groupA, groupB }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterHeal(replyTo, ref) { return { tag: "AcrRaft__RouterHeal", replyTo, ref }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {bigint} id @param {boolean} alive @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterAlive(replyTo, ref, id, alive) { return { tag: "AcrRaft__RouterAlive", replyTo, ref, id, alive }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterSnapshot(replyTo, ref) { return { tag: "AcrRaft__RouterSnapshot", replyTo, ref }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {bigint} dropEvery @param {bigint} dupEvery @param {bigint} reorderEvery @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterChaos(replyTo, ref, dropEvery, dupEvery, reorderEvery) { return { tag: "AcrRaft__RouterChaos", replyTo, ref, dropEvery, dupEvery, reorderEvery }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterStats(replyTo, ref) { return { tag: "AcrRaft__RouterStats", replyTo, ref }; }
/** @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @returns {AcrRaft__RaftRouterMsg} */
function AcrRaft__RouterStop(replyTo, ref) { return { tag: "AcrRaft__RouterStop", replyTo, ref }; }

/** Opaque handle to a running Raft transport router and its replica actors. */
class AcrRaft__RaftCluster {
  constructor(size, router) {
    this.size = size;
    this.router = router;
    Object.freeze(this);
  }
}

/** A leader-side client write waiting for its log index to commit in the recorded term. */
class AcrRaft__RaftPendWrite {
  constructor(term, replyTo, ref) {
    this.term = term;
    this.replyTo = replyTo;
    this.ref = ref;
    Object.freeze(this);
  }
}

/** A leader-side ReadIndex read waiting for a heartbeat quorum acknowledging round or later. */
class AcrRaft__RaftPendRead {
  constructor(round, replyTo, ref, key) {
    this.round = round;
    this.replyTo = replyTo;
    this.ref = ref;
    this.key = key;
    Object.freeze(this);
  }
}

/** Actor-private runtime of one replica: Raft state plus votes, rounds, and pending client calls. */
class AcrRaft__RaftNodeRt {
  constructor(st, n, router, votes, leaderHint, round, acked, pendW, pendR, down, idle, ticker) {
    this.st = st;
    this.n = n;
    this.router = router;
    this.votes = votes;
    this.leaderHint = leaderHint;
    this.round = round;
    this.acked = acked;
    this.pendW = pendW;
    this.pendR = pendR;
    this.down = down;
    this.idle = idle;
    this.ticker = ticker;
    Object.freeze(this);
  }
}

/** Transport router state: replica pids, partition labels, liveness, discovery table, cached leader, and chaos. */
class AcrRaft__RaftRouterSt {
  constructor(n, nodes, groups, alive, terms, roles, cachedLeader, nextRef, dropEvery, dupEvery, reorderEvery, counter, heldFrom, heldTo, held, statFwd, statDrop, statDup, statReord) {
    this.n = n;
    this.nodes = nodes;
    this.groups = groups;
    this.alive = alive;
    this.terms = terms;
    this.roles = roles;
    this.cachedLeader = cachedLeader;
    this.nextRef = nextRef;
    this.dropEvery = dropEvery;
    this.dupEvery = dupEvery;
    this.reorderEvery = reorderEvery;
    this.counter = counter;
    this.heldFrom = heldFrom;
    this.heldTo = heldTo;
    this.held = held;
    this.statFwd = statFwd;
    this.statDrop = statDrop;
    this.statDup = statDup;
    this.statReord = statReord;
    Object.freeze(this);
  }
}

/** Thread a struct through a sequence of (setter-fn value) updates in left-to-right order. */
// macro
function acr_raft__setSt(st, ...updates) {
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
function acr_raft__rcall(cluster, msgCtor, ...args) {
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
function acr_raft__rcallAs(cluster, msgCtor, args, default_, pat, expr) {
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
/** @returns {bigint} */
function acr_raft__tickMs() {
  return 25n;
}

/** Maximum number of entries shipped in one AppendEntries RPC. */
// local
/** @returns {bigint} */
function acr_raft__maxBatch() {
  return 128n;
}

/** Applied entries retained past the snapshot before automatic compaction triggers. */
// local
/** @returns {bigint} */
function acr_raft__compactThreshold() {
  return 256n;
}

/**
 * Staggered election timeout in ticks without leader contact (6..6+2(n-1)), varying per term
 * so replicas rarely split votes.
 */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} n @returns {bigint} */
function acr_raft__electionTicks(st, n) {
  const slots = ((n > 0n) ? n : 1n);
  return al_wrap((6n + al_wrap((2n * al_mod(al_wrap((acr_raft__raftnodestateId(st) + al_wrap((3n * acr_raft__raftnodestateTerm(st))))), slots)))));
}

/** Return true when votes form a strict majority of total replicas. */
/** @param {bigint} votes @param {bigint} total @returns {boolean} */
function acr_raft__raftMajority(votes, total) {
  return (al_bool((total > 0n)) && al_bool((al_wrap((votes * 2n)) > total)));
}

/** Compare candidate and voter log tails using Raft's term-first ordering. */
/** @param {bigint} candidateTerm @param {bigint} candidateIndex @param {bigint} voterTerm @param {bigint} voterIndex @returns {boolean} */
function acr_raft__raftLogUpToDate(candidateTerm, candidateIndex, voterTerm, voterIndex) {
  return (
    al_bool((candidateTerm > voterTerm)) ||
    (al_bool((candidateTerm === voterTerm)) && al_bool((candidateIndex >= voterIndex)))
  );
}

/** Return the term at an absolute index honoring the snapshot boundary, or -1 when absent. */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} index @returns {bigint} */
function acr_raft__raftTermAt(st, index) {
  const snap = acr_raft__raftnodestateSnapshotIndex(st);
  if ((index < snap)) {
    return -1n;
  } else if ((index === snap)) {
    return acr_raft__raftnodestateSnapshotTerm(st);
  } else if ((index > acr_raft__raftnodestateLastIndex(st))) {
    return -1n;
  } else if ((index === acr_raft__raftnodestateLastIndex(st))) {
    return acr_raft__raftnodestateLastTerm(st);
  } else {
    const m = acr_raft__raftnodestateLog(st);
    if (m.has(index)) {
      return acr_raft__raftlogentryTerm((m.get(index) ?? null));
    } else {
      return -1n;
    }
  }
}

/** Count entries retained after the snapshot boundary. */
/** @param {AcrRaft__RaftNodeState} st @returns {bigint} */
function acr_raft__raftLogLength(st) {
  return al_wrap((acr_raft__raftnodestateLastIndex(st) - acr_raft__raftnodestateSnapshotIndex(st)));
}

/** Collect retained entries with indices in [from, to] into a chronological list. */
// local
/** @param {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} m @param {bigint} from @param {bigint} to @param {readonly AcrRaft__RaftLogEntry[]} acc @returns {readonly AcrRaft__RaftLogEntry[]} */
function acr_raft__logRange(m, from, to, acc) {
  if ((to < from)) {
    return acc;
  } else {
    return acr_raft__logRange(m, from, al_wrap((to - 1n)), (m.has(to) ? cons((m.get(to) ?? null), acc) : acc));
  }
}

/** Return every retained entry of a replica as a chronological list (tests and inspection). */
/** @param {AcrRaft__RaftNodeState} st @returns {readonly AcrRaft__RaftLogEntry[]} */
function acr_raft__raftLogEntries(st) {
  return acr_raft__logRange(acr_raft__raftnodestateLog(st), al_wrap((acr_raft__raftnodestateSnapshotIndex(st) + 1n)), acr_raft__raftnodestateLastIndex(st), null);
}

/** Copy retained entries in [from, to] into a fresh indexed map (faster than dropping a large prefix). */
// local
/** @param {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} src @param {bigint} from @param {bigint} to @param {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} acc @returns {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} */
function acr_raft__logCopyRange(src, from, to, acc) {
  if ((from > to)) {
    return acc;
  } else {
    return acr_raft__logCopyRange(src, al_wrap((from + 1n)), to, (src.has(from) ? mapPut(acc, from, (src.get(from) ?? null)) : acc));
  }
}

/** Remove every entry with index in [from, to] from the indexed log. */
// local
/** @param {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} m @param {bigint} from @param {bigint} to @returns {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} */
function acr_raft__logDropRange(m, from, to) {
  if ((from > to)) {
    return m;
  } else {
    return acr_raft__logDropRange((m.has(from) ? mapDel(m, from) : m), al_wrap((from + 1n)), to);
  }
}

/** Append one entry at last-index + 1 in O(log n), updating the cached tail index and term. */
// local
/** @param {AcrRaft__RaftNodeState} st @param {AcrRaft__RaftLogEntry} e @returns {AcrRaft__RaftNodeState} */
function acr_raft__stAppend(st, e) {
  return acr_raft__setSt(st, acr_raft__raftnodestateWithLog(mapPut(acr_raft__raftnodestateLog(st), acr_raft__raftlogentryIndex(e), e)), acr_raft__raftnodestateWithLastIndex(acr_raft__raftlogentryIndex(e)), acr_raft__raftnodestateWithLastTerm(acr_raft__raftlogentryTerm(e)));
}

/** Drop every entry after keep-index (conflict truncation), recomputing the cached tail. */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} keepIndex @returns {AcrRaft__RaftNodeState} */
function acr_raft__stTruncateAfter(st, keepIndex) {
  const keepTerm = acr_raft__raftTermAt(st, keepIndex);
  return acr_raft__setSt(st, acr_raft__raftnodestateWithLog(acr_raft__logDropRange(acr_raft__raftnodestateLog(st), al_wrap((keepIndex + 1n)), acr_raft__raftnodestateLastIndex(st))), acr_raft__raftnodestateWithLastIndex(keepIndex), acr_raft__raftnodestateWithLastTerm(keepTerm));
}

/** Insert chronological entries into an indexed log map. */
// local
/** @param {readonly AcrRaft__RaftLogEntry[]} entries @param {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} acc @returns {ReadonlyMap<bigint, AcrRaft__RaftLogEntry>} */
function acr_raft__logIndexList(entries, acc) {
  if ((entries === null)) {
    return acc;
  } else {
    return acr_raft__logIndexList(tail(entries), mapPut(acc, acr_raft__raftlogentryIndex(head(entries)), head(entries)));
  }
}

/** Return the last entry of a chronological list, or nil when empty. */
// local
/** @param {readonly AcrRaft__RaftLogEntry[]} entries @returns {(AcrRaft__RaftLogEntry | null)} */
function acr_raft__listLastEntry(entries) {
  if ((entries === null)) {
    return null;
  } else if ((tail(entries) === null)) {
    return head(entries);
  } else {
    return acr_raft__listLastEntry(tail(entries));
  }
}

/**
 * Narrow a caller-supplied role symbol into RaftRole (e.g. before make-raftnodestate), aborting on an
 * unknown role.
 */
/** @param {string} role @returns {AcrRaft__RaftRole} */
function acr_raft__raftRoleOf(role) {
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
/** @param {bigint} id @param {bigint} term @param {string} role0 @param {(bigint | null)} votedFor @param {readonly AcrRaft__RaftLogEntry[]} entries @param {bigint} commitIndex @param {bigint} snapIdx @param {bigint} snapTerm @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftMakeNode(id, term, role0, votedFor, entries, commitIndex, snapIdx, snapTerm) {
  const role = acr_raft__raftRoleOf(role0);
  const last = acr_raft__listLastEntry(entries);
  const lastIndex = ((last === null) ? snapIdx : acr_raft__raftlogentryIndex(last));
  const lastTerm = ((last === null) ? snapTerm : acr_raft__raftlogentryTerm(last));
  return acr_raft__makeRaftnodestate(
    id,
    term,
    role,
    votedFor,
    acr_raft__logIndexList(entries, new Map()),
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
/** @param {AcrRaft__RaftNodeState} st @param {bigint} rpcTerm @returns {AcrRaft__RaftNodeState} */
function acr_raft__stepDownIfHigher(st, rpcTerm) {
  if ((rpcTerm > acr_raft__raftnodestateTerm(st))) {
    return acr_raft__setSt(st, acr_raft__raftnodestateWithTerm(rpcTerm), acr_raft__raftnodestateWithRole(sym("follower")), acr_raft__raftnodestateWithVotedFor(null));
  } else {
    return st;
  }
}

/** Transition a replica to follower in its current term without clearing voted-for. */
// local
/** @param {AcrRaft__RaftNodeState} st @returns {AcrRaft__RaftNodeState} */
function acr_raft__becomeFollower(st) {
  if (al_eq(acr_raft__raftnodestateRole(st), sym("follower"))) {
    return st;
  } else {
    return acr_raft__raftnodestateWithRole(st, sym("follower"));
  }
}

/** Apply one replicated key/value command atomically, returning updated map and CAS status. */
// local
/** @param {ReadonlyMap<string, string>} kv @param {AcrRaft__RaftCommand} cmd @returns {[ReadonlyMap<string, string>, boolean]} */
function acr_raft__applyCommandRes(kv, cmd) {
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
/** @param {AcrRaft__RaftNodeState} st @param {readonly [bigint, boolean][]} results @returns {[AcrRaft__RaftNodeState, readonly [bigint, boolean][]]} */
function acr_raft__applyCollect(st, results) {
  const idx = al_wrap((acr_raft__raftnodestateLastApplied(st) + 1n));
  const m = acr_raft__raftnodestateLog(st);
  if (((idx > acr_raft__raftnodestateCommitIndex(st)) || (!m.has(idx)))) {
    return cons(st, results);
  } else {
    const res = acr_raft__applyCommandRes(acr_raft__raftnodestateKv(st), acr_raft__raftlogentryCmd((m.get(idx) ?? null)));
    return acr_raft__applyCollect(acr_raft__raftnodestateWithLastApplied(acr_raft__raftnodestateWithKv(st, head(res)), idx), cons(cons(idx, tail(res)), results));
  }
}

/** Advance last-applied up to commit-index, applying newly committed entries to kv. */
/** @param {AcrRaft__RaftNodeState} st @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftApplyCommitted(st) {
  return head(acr_raft__applyCollect(st, null));
}

/** Evaluate RequestVote without effects, enforcing term, single-vote, and log freshness rules. */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} candidate @param {bigint} term @param {bigint} lastTerm @param {bigint} lastIndex @returns {[AcrRaft__RaftNodeState, boolean]} */
function acr_raft__raftRequestVote(st, candidate, term, lastTerm, lastIndex) {
  if ((term < acr_raft__raftnodestateTerm(st))) {
    return cons(st, null);
  } else {
    const st1 = acr_raft__stepDownIfHigher(st, term);
    const vf = acr_raft__raftnodestateVotedFor(st1);
    const voteOk = (al_bool((vf === null)) || al_bool((vf === candidate)));
    const logOk = acr_raft__raftLogUpToDate(lastTerm, lastIndex, acr_raft__raftnodestateLastTerm(st1), acr_raft__raftnodestateLastIndex(st1));
    const grant = (al_truthy(voteOk) ? logOk : null);
    if (al_truthy(grant)) {
      const voted = acr_raft__raftnodestateWithVotedFor(st1, candidate);
      return cons(
        ((candidate === acr_raft__raftnodestateId(st1)) ? voted : acr_raft__becomeFollower(voted)),
        true
      );
    } else {
      return cons(st1, null);
    }
  }
}

/** Process RequestVoteReply: step down on higher term, else report whether the vote counts now. */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} replyTerm @param {boolean} granted @returns {[AcrRaft__RaftNodeState, boolean]} */
function acr_raft__raftHandleVoteReply(st, replyTerm, granted) {
  if ((replyTerm > acr_raft__raftnodestateTerm(st))) {
    return cons(acr_raft__stepDownIfHigher(st, replyTerm), null);
  } else {
    return cons(
      st,
      (
        al_truthy(granted)
          ? (
            al_eq(acr_raft__raftnodestateRole(st), sym("candidate")) &&
            al_bool((replyTerm === acr_raft__raftnodestateTerm(st)))
          )
          : null
      )
    );
  }
}

/** Initialize leader next-index and match-index maps for all peers. */
// local
/** @param {bigint} id @param {bigint} n @param {bigint} nextVal @param {ReadonlyMap<bigint, bigint>} ni @param {ReadonlyMap<bigint, bigint>} mi @returns {[ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>]} */
function acr_raft__initLeaderMaps(id, n, nextVal, ni, mi) {
  if ((id >= n)) {
    return cons(ni, mi);
  } else {
    return acr_raft__initLeaderMaps(al_wrap((id + 1n)), n, nextVal, mapPut(ni, id, nextVal), mapPut(mi, id, 0n));
  }
}

/** Append a client command at last-index + 1 in the leader's current term (O(log n)). */
/** @param {AcrRaft__RaftNodeState} st @param {AcrRaft__RaftCommand} cmd @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftClientAppend(st, cmd) {
  const idx = al_wrap((acr_raft__raftnodestateLastIndex(st) + 1n));
  const id = acr_raft__raftnodestateId(st);
  const st1 = acr_raft__stAppend(st, acr_raft__makeRaftlogentry(acr_raft__raftnodestateTerm(st), idx, cmd));
  return acr_raft__raftnodestateWithMatchIndex(
    acr_raft__raftnodestateWithNextIndex(
      st1,
      mapPut(acr_raft__raftnodestateNextIndex(st1), id, al_wrap((idx + 1n)))
    ),
    mapPut(acr_raft__raftnodestateMatchIndex(st1), id, idx)
  );
}

/**
 * Promote a candidate: reset peer progress and append the current-term no-op entry so the
 * new leader commits an entry of its own term (Raft section 8; required by ReadIndex).
 */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} n @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftBecomeLeader(st, n) {
  const maps = acr_raft__initLeaderMaps(0n, n, al_wrap((acr_raft__raftnodestateLastIndex(st) + 1n)), new Map(), new Map());
  const st1 = acr_raft__raftnodestateWithMatchIndex(
    acr_raft__raftnodestateWithNextIndex(acr_raft__raftnodestateWithRole(st, sym("leader")), head(maps)),
    tail(maps)
  );
  return acr_raft__raftClientAppend(st1, [sym("noop"), "", "", ""]);
}

/**
 * Single-pass contiguity check + conflict-only merge + entry count; returns (cons merged last-new)
 * or nil if entries are non-contiguous, open a gap, or conflict with a committed/snapshot index.
 */
// local
/** @param {AcrRaft__RaftNodeState} st @param {readonly AcrRaft__RaftLogEntry[]} entries @param {bigint} expectedIndex @returns {([AcrRaft__RaftNodeState, bigint] | null)} */
function acr_raft__mergeContiguous(st, entries, expectedIndex) {
  if ((entries === null)) {
    return cons(st, al_wrap((expectedIndex - 1n)));
  } else {
    const e = head(entries);
    const i = acr_raft__raftlogentryIndex(e);
    if ((!(i === expectedIndex))) {
      return null;
    } else {
      const snap = acr_raft__raftnodestateSnapshotIndex(st);
      const last = acr_raft__raftnodestateLastIndex(st);
      const nextExp = al_wrap((expectedIndex + 1n));
      if ((i < snap)) {
        return acr_raft__mergeContiguous(st, tail(entries), nextExp);
      } else if ((i === snap)) {
        if ((acr_raft__raftlogentryTerm(e) === acr_raft__raftnodestateSnapshotTerm(st))) {
          return acr_raft__mergeContiguous(st, tail(entries), nextExp);
        } else {
          return null;
        }
      } else if ((i > al_wrap((last + 1n)))) {
        return null;
      } else if ((i === al_wrap((last + 1n)))) {
        return acr_raft__mergeContiguous(acr_raft__stAppend(st, e), tail(entries), nextExp);
      } else if ((acr_raft__raftTermAt(st, i) === acr_raft__raftlogentryTerm(e))) {
        return acr_raft__mergeContiguous(st, tail(entries), nextExp);
      } else if ((i <= acr_raft__raftnodestateCommitIndex(st))) {
        return null;
      } else {
        return acr_raft__mergeContiguous(acr_raft__stAppend(acr_raft__stTruncateAfter(st, al_wrap((i - 1n))), e), tail(entries), nextExp);
      }
    }
  }
}

/**
 * Evaluate AppendEntries: term monotonicity, prev-index/prev-term match, conflict-only
 * truncation, and a monotonic commit-index bounded by the last new entry, then apply.
 */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} term @param {bigint} prevIndex @param {bigint} prevTerm @param {readonly AcrRaft__RaftLogEntry[]} entries @param {bigint} leaderCommit @returns {[AcrRaft__RaftNodeState, boolean]} */
function acr_raft__raftAppendEntries(st, term, prevIndex, prevTerm, entries, leaderCommit) {
  if ((term < acr_raft__raftnodestateTerm(st))) {
    return cons(st, null);
  } else {
    const st1 = acr_raft__becomeFollower(acr_raft__stepDownIfHigher(st, term));
    if ((prevIndex < 0n)) {
      return cons(st1, null);
    } else if (((prevIndex >= acr_raft__raftnodestateSnapshotIndex(st1)) &&
      (!(acr_raft__raftTermAt(st1, prevIndex) === prevTerm)))) {
      return cons(st1, null);
    } else if ((entries === null)) {
      const oldCommit = acr_raft__raftnodestateCommitIndex(st1);
      const cand = ((leaderCommit < prevIndex) ? leaderCommit : prevIndex);
      const newCommit = ((cand > oldCommit) ? cand : oldCommit);
      if ((newCommit > oldCommit)) {
        return cons(acr_raft__raftApplyCommitted(acr_raft__raftnodestateWithCommitIndex(st1, newCommit)), true);
      } else {
        return cons(
          (
            (oldCommit > acr_raft__raftnodestateLastApplied(st1))
              ? acr_raft__raftApplyCommitted(st1)
              : st1
          ),
          true
        );
      }
    } else {
      const res = acr_raft__mergeContiguous(st1, entries, al_wrap((prevIndex + 1n)));
      if ((res === null)) {
        return cons(st1, null);
      } else {
        const merged = head(res);
        const lastNew = tail(res);
        const oldCommit = acr_raft__raftnodestateCommitIndex(merged);
        const cand = ((leaderCommit < lastNew) ? leaderCommit : lastNew);
        const newCommit = ((cand > oldCommit) ? cand : oldCommit);
        const st2 = ((newCommit > oldCommit) ? acr_raft__raftnodestateWithCommitIndex(merged, newCommit) : merged);
        return cons(
          (
            (newCommit > acr_raft__raftnodestateLastApplied(st2))
              ? acr_raft__raftApplyCommitted(st2)
              : st2
          ),
          true
        );
      }
    }
  }
}

/** Count replicas in [0, n) whose match-index is at least idx (the leader counts its tail). */
// local
/** @param {bigint} id @param {bigint} n @param {bigint} idx @param {bigint} leaderId @param {bigint} leaderLast @param {ReadonlyMap<bigint, bigint>} matchMap @param {bigint} acc @returns {bigint} */
function acr_raft__countReplicated(id, n, idx, leaderId, leaderLast, matchMap, acc) {
  if ((id >= n)) {
    return acc;
  } else {
    const mi = ((id === leaderId) ? leaderLast : al_map_get_or(matchMap, id, 0n));
    return acr_raft__countReplicated(al_wrap((id + 1n)), n, idx, leaderId, leaderLast, matchMap, ((mi >= idx) ? al_wrap((acc + 1n)) : acc));
  }
}

/**
 * Scan current-term entries downward from start-idx for the highest majority-replicated index
 * (Figure 8); entries from older terms are never committed by counting replicas.
 */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} n @param {bigint} curTerm @param {bigint} curCommit @param {bigint} idx @returns {bigint} */
function acr_raft__findFigure8Commit(st, n, curTerm, curCommit, idx) {
  if ((idx <= curCommit)) {
    return curCommit;
  } else if ((!(acr_raft__raftTermAt(st, idx) === curTerm))) {
    return curCommit;
  } else if (al_truthy(acr_raft__raftMajority(acr_raft__countReplicated(0n, n, idx, acr_raft__raftnodestateId(st), acr_raft__raftnodestateLastIndex(st), acr_raft__raftnodestateMatchIndex(st), 0n), n))) {
    return idx;
  } else {
    return acr_raft__findFigure8Commit(st, n, curTerm, curCommit, al_wrap((idx - 1n)));
  }
}

/** Raise a leader's commit-index under Figure 8 scanning downward from start-idx. */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} n @param {bigint} startIdx @returns {AcrRaft__RaftNodeState} */
function acr_raft__advanceCommitFrom(st, n, startIdx) {
  const curCommit = acr_raft__raftnodestateCommitIndex(st);
  if (((!(al_eq(acr_raft__raftnodestateRole(st), sym("leader")))) || (startIdx <= curCommit))) {
    return st;
  } else {
    const best = acr_raft__findFigure8Commit(st, n, acr_raft__raftnodestateTerm(st), curCommit, startIdx);
    if ((best > curCommit)) {
      return acr_raft__raftnodestateWithCommitIndex(st, best);
    } else {
      return st;
    }
  }
}

/** Raise a leader's commit-index under the Figure 8 rule without applying entries. */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} n @returns {AcrRaft__RaftNodeState} */
function acr_raft__advanceCommitIndex(st, n) {
  return acr_raft__advanceCommitFrom(st, n, acr_raft__raftnodestateLastIndex(st));
}

/** Advance leader commit-index strictly under Raft's Figure 8 rule and apply committed entries. */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} n @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftAdvanceCommit(st, n) {
  return acr_raft__raftApplyCommitted(acr_raft__advanceCommitIndex(st, n));
}

/**
 * AppendEntriesReply core: step down on higher term, raise match-index monotonically, back off
 * next-index on rejection (match-idx then carries the follower's last-index hint), commit.
 */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} peer @param {bigint} replyTerm @param {boolean} success @param {bigint} matchIdx @param {bigint} n @returns {AcrRaft__RaftNodeState} */
function acr_raft__appendReplyCore(st, peer, replyTerm, success, matchIdx, n) {
  if ((replyTerm > acr_raft__raftnodestateTerm(st))) {
    return acr_raft__stepDownIfHigher(st, replyTerm);
  } else if (((!(al_eq(acr_raft__raftnodestateRole(st), sym("leader")))) ||
    (replyTerm < acr_raft__raftnodestateTerm(st)))) {
    return st;
  } else if (al_truthy(success)) {
    const oldMatch = al_map_get_or(acr_raft__raftnodestateMatchIndex(st), peer, 0n);
    const newMatch = ((matchIdx > oldMatch) ? matchIdx : oldMatch);
    const capped = (
      (newMatch > acr_raft__raftnodestateLastIndex(st))
        ? acr_raft__raftnodestateLastIndex(st)
        : newMatch
    );
    const st1 = acr_raft__raftnodestateWithMatchIndex(
      acr_raft__raftnodestateWithNextIndex(
        st,
        mapPut(acr_raft__raftnodestateNextIndex(st), peer, al_wrap((capped + 1n)))
      ),
      mapPut(acr_raft__raftnodestateMatchIndex(st), peer, capped)
    );
    if (((capped > oldMatch) && (capped > acr_raft__raftnodestateCommitIndex(st1)))) {
      return acr_raft__advanceCommitFrom(st1, n, capped);
    } else {
      return st1;
    }
  } else {
    const oldNext = al_map_get_or(acr_raft__raftnodestateNextIndex(st), peer, al_wrap((acr_raft__raftnodestateLastIndex(st) + 1n)));
    const floor = al_wrap((al_map_get_or(acr_raft__raftnodestateMatchIndex(st), peer, 0n) + 1n));
    const hinted = al_wrap((matchIdx + 1n));
    const dec = ((hinted < al_wrap((oldNext - 1n))) ? hinted : al_wrap((oldNext - 1n)));
    const next = ((dec > floor) ? dec : floor);
    return acr_raft__raftnodestateWithNextIndex(
      st,
      mapPut(acr_raft__raftnodestateNextIndex(st), peer, ((next > 1n) ? next : 1n))
    );
  }
}

/** Handle AppendEntriesReply on a leader and apply any newly committed entries. */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} peer @param {bigint} replyTerm @param {boolean} success @param {bigint} matchIdx @param {bigint} clusterSize @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftHandleAppendReply(st, peer, replyTerm, success, matchIdx, clusterSize) {
  return acr_raft__raftApplyCommitted(acr_raft__appendReplyCore(st, peer, replyTerm, success, matchIdx, clusterSize));
}

/**
 * Evaluate InstallSnapshot: enforce term monotonicity and bounds, ignore stale snapshots, and
 * retain the log suffix only when the snapshot's last entry matches the local log.
 */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} term @param {bigint} lastIncludedIndex @param {bigint} lastIncludedTerm @param {ReadonlyMap<string, string>} snapKv @returns {[AcrRaft__RaftNodeState, boolean]} */
function acr_raft__raftInstallSnapshot(st, term, lastIncludedIndex, lastIncludedTerm, snapKv) {
  if (((term < acr_raft__raftnodestateTerm(st)) ||
    (lastIncludedIndex <= 0n) ||
    (lastIncludedTerm < 0n))) {
    return cons(st, null);
  } else {
    const st1 = acr_raft__becomeFollower(acr_raft__stepDownIfHigher(st, term));
    if (((lastIncludedIndex <= acr_raft__raftnodestateCommitIndex(st1)) ||
      (lastIncludedIndex <= acr_raft__raftnodestateSnapshotIndex(st1)))) {
      return cons(st1, true);
    } else {
      const sameEntry = al_bool((acr_raft__raftTermAt(st1, lastIncludedIndex) === lastIncludedTerm));
      const newLog = (
        al_truthy(sameEntry)
          ? (
            (lastIncludedIndex === acr_raft__raftnodestateLastIndex(st1))
              ? new Map()
              : acr_raft__logDropRange(acr_raft__raftnodestateLog(st1), al_wrap((acr_raft__raftnodestateSnapshotIndex(st1) + 1n)), lastIncludedIndex)
          )
          : new Map()
      );
      const lastIndex = (al_truthy(sameEntry) ? acr_raft__raftnodestateLastIndex(st1) : lastIncludedIndex);
      const lastTerm = (al_truthy(sameEntry) ? acr_raft__raftnodestateLastTerm(st1) : lastIncludedTerm);
      return cons(
        acr_raft__makeRaftnodestate(
          acr_raft__raftnodestateId(st1),
          acr_raft__raftnodestateTerm(st1),
          sym("follower"),
          acr_raft__raftnodestateVotedFor(st1),
          newLog,
          lastIndex,
          lastTerm,
          lastIncludedIndex,
          lastIncludedIndex,
          lastIncludedIndex,
          lastIncludedTerm,
          snapKv,
          snapKv,
          acr_raft__raftnodestateNextIndex(st1),
          acr_raft__raftnodestateMatchIndex(st1),
          acr_raft__raftnodestateAlive(st1)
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
/** @param {AcrRaft__RaftNodeState} st @param {bigint} peer @param {bigint} replyTerm @param {boolean} success @param {bigint} snapIndex @param {bigint} n @returns {AcrRaft__RaftNodeState} */
function acr_raft__snapshotReplyCore(st, peer, replyTerm, success, snapIndex, n) {
  if ((replyTerm > acr_raft__raftnodestateTerm(st))) {
    return acr_raft__stepDownIfHigher(st, replyTerm);
  } else if (((!(al_eq(acr_raft__raftnodestateRole(st), sym("leader")))) ||
    (replyTerm < acr_raft__raftnodestateTerm(st)) ||
    (!al_truthy(success)))) {
    return st;
  } else {
    const oldMatch = al_map_get_or(acr_raft__raftnodestateMatchIndex(st), peer, 0n);
    const lastIdx = acr_raft__raftnodestateLastIndex(st);
    const rawMatch = ((snapIndex > oldMatch) ? snapIndex : oldMatch);
    const capped = ((rawMatch < lastIdx) ? rawMatch : lastIdx);
    const st1 = acr_raft__raftnodestateWithMatchIndex(
      acr_raft__raftnodestateWithNextIndex(
        st,
        mapPut(acr_raft__raftnodestateNextIndex(st), peer, al_wrap((capped + 1n)))
      ),
      mapPut(acr_raft__raftnodestateMatchIndex(st), peer, capped)
    );
    if (((capped > oldMatch) && (capped > acr_raft__raftnodestateCommitIndex(st1)))) {
      return acr_raft__advanceCommitFrom(st1, n, capped);
    } else {
      return st1;
    }
  }
}

/** Handle InstallSnapshotReply on a leader, ignoring failed installs, and apply commits. */
/** @param {AcrRaft__RaftNodeState} st @param {bigint} peer @param {bigint} replyTerm @param {boolean} success @param {bigint} snapIndex @param {bigint} clusterSize @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftHandleSnapshotReply(st, peer, replyTerm, success, snapIndex, clusterSize) {
  return acr_raft__raftApplyCommitted(acr_raft__snapshotReplyCore(st, peer, replyTerm, success, snapIndex, clusterSize));
}

/**
 * Compact applied entries up to last-applied into a snapshot, preserving the unapplied suffix.
 * O(1) when all retained entries are compacted, or O(min(prefix, suffix)) otherwise.
 */
/** @param {AcrRaft__RaftNodeState} st @returns {AcrRaft__RaftNodeState} */
function acr_raft__raftCompactLog(st) {
  const st1 = (
    (acr_raft__raftnodestateCommitIndex(st) > acr_raft__raftnodestateLastApplied(st))
      ? acr_raft__raftApplyCommitted(st)
      : st
  );
  const idx = acr_raft__raftnodestateLastApplied(st1);
  const snap = acr_raft__raftnodestateSnapshotIndex(st1);
  const tm = acr_raft__raftTermAt(st1, idx);
  if (((idx <= snap) || (tm < 0n))) {
    return st1;
  } else {
    const last = acr_raft__raftnodestateLastIndex(st1);
    const newLog = ((idx === last) ? new Map() : ((al_wrap((last - idx)) < al_wrap((idx - snap))) ? acr_raft__logCopyRange(acr_raft__raftnodestateLog(st1), al_wrap((idx + 1n)), last, new Map()) : acr_raft__logDropRange(acr_raft__raftnodestateLog(st1), al_wrap((snap + 1n)), idx)));
    return acr_raft__raftnodestateWithSnapshotKv(
      acr_raft__raftnodestateWithSnapshotTerm(
        acr_raft__raftnodestateWithSnapshotIndex(acr_raft__raftnodestateWithLog(st1, newLog), idx),
        tm
      ),
      acr_raft__raftnodestateKv(st1)
    );
  }
}

/**
 * ReadIndex gate (Raft section 6.4): a leader may serve reads only after committing an entry
 * from its current term, so its commit-index covers every previously committed write.
 */
/** @param {AcrRaft__RaftNodeState} st @returns {boolean} */
function acr_raft__raftReadReady(st) {
  return (
    al_eq(acr_raft__raftnodestateRole(st), sym("leader")) &&
    al_bool((acr_raft__raftTermAt(st, acr_raft__raftnodestateCommitIndex(st)) === acr_raft__raftnodestateTerm(st)))
  );
}

/** Build the initial follower state for one replica. */
// local
/** @param {bigint} id @returns {AcrRaft__RaftNodeState} */
function acr_raft__initialState(id) {
  return acr_raft__makeRaftnodestate(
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
/** @param {AcrRaft__RaftNodeRt} rt @param {bigint} to @param {AcrRaft__RaftRpc} rpc @caps !actors @returns {boolean} */
function acr_raft__rtSend(rt, to, rpc) {
  send(
    acr_raft__raftnodertRouter(rt),
    AcrRaft__RouterRpc(acr_raft__raftnodestateId(acr_raft__raftnodertSt(rt)), to, rpc)
  );
  return true;
}

/** Build the AppendEntries (or InstallSnapshot when behind the snapshot) a leader owes a peer. */
// local
/** @param {AcrRaft__RaftNodeState} st @param {bigint} peer @param {bigint} round @returns {AcrRaft__RaftRpc} */
function acr_raft__replicateRpc(st, peer, round) {
  const last = acr_raft__raftnodestateLastIndex(st);
  const rawNi = al_map_get_or(acr_raft__raftnodestateNextIndex(st), peer, al_wrap((last + 1n)));
  const ni = ((rawNi > al_wrap((last + 1n))) ? al_wrap((last + 1n)) : rawNi);
  const snap = acr_raft__raftnodestateSnapshotIndex(st);
  if ((ni <= snap)) {
    return AcrRaft__RpcSnapReq(
      acr_raft__raftnodestateTerm(st),
      snap,
      acr_raft__raftnodestateSnapshotTerm(st),
      acr_raft__raftnodestateSnapshotKv(st),
      round
    );
  } else {
    const prev = al_wrap((ni - 1n));
    const cap = al_wrap((prev + acr_raft__maxBatch()));
    const hi = ((cap < last) ? cap : last);
    return AcrRaft__RpcAppendReq(
      acr_raft__raftnodestateTerm(st),
      prev,
      acr_raft__raftTermAt(st, prev),
      acr_raft__logRange(acr_raft__raftnodestateLog(st), ni, hi, null),
      acr_raft__raftnodestateCommitIndex(st),
      round
    );
  }
}

/** Send every peer the replication RPC it is owed, sharing a prebuilt RPC for peers at fast-ni. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {bigint} peer @param {bigint} fastNi @param {(AcrRaft__RaftRpc | null)} fastRpc @caps !actors @returns {boolean} */
function acr_raft__broadcastAppendFast(rt, peer, fastNi, fastRpc) {
  const st = acr_raft__raftnodertSt(rt);
  if ((peer >= acr_raft__raftnodertN(rt))) {
    return true;
  } else if ((peer === acr_raft__raftnodestateId(st))) {
    return acr_raft__broadcastAppendFast(rt, al_wrap((peer + 1n)), fastNi, fastRpc);
  } else {
    const last = acr_raft__raftnodestateLastIndex(st);
    const rawNi = al_map_get_or(acr_raft__raftnodestateNextIndex(st), peer, al_wrap((last + 1n)));
    const ni = ((rawNi > al_wrap((last + 1n))) ? al_wrap((last + 1n)) : rawNi);
    const rpc = (
      ((!(fastRpc === null)) && (ni === fastNi))
        ? fastRpc
        : acr_raft__replicateRpc(st, peer, acr_raft__raftnodertRound(rt))
    );
    acr_raft__rtSend(rt, peer, rpc);
    return acr_raft__broadcastAppendFast(rt, al_wrap((peer + 1n)), fastNi, fastRpc);
  }
}

/**
 * Send every peer the replication RPC it is owed in the current round, prebuilding the common
 * caught-up RPC once (heartbeat or single new entry) to avoid per-peer log-range allocations.
 */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {bigint} peer @caps !actors @returns {boolean} */
function acr_raft__broadcastAppend(rt, peer) {
  const st = acr_raft__raftnodertSt(rt);
  const last = acr_raft__raftnodestateLastIndex(st);
  const snap = acr_raft__raftnodestateSnapshotIndex(st);
  const round = acr_raft__raftnodertRound(rt);
  const fastNi = ((last > snap) ? last : al_wrap((last + 1n)));
  const fastRpc = (
    (last > snap)
      ? (() => {
        const prev = al_wrap((last - 1n));
        return AcrRaft__RpcAppendReq(
          acr_raft__raftnodestateTerm(st),
          prev,
          acr_raft__raftTermAt(st, prev),
          (() => {
            const m = acr_raft__raftnodestateLog(st);
            if (m.has(last)) {
              return [(m.get(last) ?? null)];
            } else {
              return null;
            }
          })(),
          acr_raft__raftnodestateCommitIndex(st),
          round
        );
      })()
      : AcrRaft__RpcAppendReq(
        acr_raft__raftnodestateTerm(st),
        last,
        acr_raft__raftnodestateLastTerm(st),
        null,
        acr_raft__raftnodestateCommitIndex(st),
        round
      )
  );
  return acr_raft__broadcastAppendFast(rt, peer, fastNi, fastRpc);
}

/** Send RequestVote for the candidate's current term to every peer. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {bigint} peer @caps !actors @returns {boolean} */
function acr_raft__broadcastVote(rt, peer) {
  const st = acr_raft__raftnodertSt(rt);
  if ((peer >= acr_raft__raftnodertN(rt))) {
    return true;
  } else if ((peer === acr_raft__raftnodestateId(st))) {
    return acr_raft__broadcastVote(rt, al_wrap((peer + 1n)));
  } else {
    acr_raft__rtSend(rt, peer, AcrRaft__RpcVoteReq(
      acr_raft__raftnodestateTerm(st),
      acr_raft__raftnodestateLastIndex(st),
      acr_raft__raftnodestateLastTerm(st)
    ));
    return acr_raft__broadcastVote(rt, al_wrap((peer + 1n)));
  }
}

/** Start a new heartbeat/replication round (used by ticks and ReadIndex confirmation). */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__leaderRound(rt) {
  const rt1 = acr_raft__raftnodertWithRound(rt, al_wrap((acr_raft__raftnodertRound(rt) + 1n)));
  acr_raft__broadcastAppend(rt1, 0n);
  return rt1;
}

/** Become leader once a strict majority granted votes: append the no-op and replicate it. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__maybeWin(rt) {
  const st = acr_raft__raftnodertSt(rt);
  const n = acr_raft__raftnodertN(rt);
  if ((al_eq(acr_raft__raftnodestateRole(st), sym("candidate")) &&
    al_truthy(acr_raft__raftMajority(al_len(acr_raft__raftnodertVotes(rt)), n)))) {
    const rt1 = acr_raft__raftnodertWithAcked(
      acr_raft__raftnodertWithLeaderHint(
        acr_raft__raftnodertWithSt(rt, acr_raft__raftBecomeLeader(st, n)),
        acr_raft__raftnodestateId(st)
      ),
      new Map()
    );
    return acr_raft__leaderRound(rt1);
  } else {
    return rt;
  }
}

/** Election timeout: increment term, vote for self, and request votes from every peer. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__startElection(rt) {
  const st = acr_raft__raftnodertSt(rt);
  const id = acr_raft__raftnodestateId(st);
  const st1 = acr_raft__raftnodestateWithVotedFor(
    acr_raft__raftnodestateWithRole(
      acr_raft__raftnodestateWithTerm(st, al_wrap((acr_raft__raftnodestateTerm(st) + 1n))),
      sym("candidate")
    ),
    id
  );
  const rt1 = acr_raft__raftnodertWithLeaderHint(
    acr_raft__raftnodertWithVotes(acr_raft__raftnodertWithSt(rt, st1), mapPut(new Map(), id, true)),
    -1n
  );
  acr_raft__broadcastVote(rt1, 0n);
  return acr_raft__maybeWin(rt1);
}

/** Record that a peer acknowledged leadership for a heartbeat round in the current term. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {bigint} peer @param {bigint} round @returns {AcrRaft__RaftNodeRt} */
function acr_raft__noteAck(rt, peer, round) {
  const old = al_map_get_or(acr_raft__raftnodertAcked(rt), peer, 0n);
  if ((round > old)) {
    return acr_raft__raftnodertWithAcked(rt, mapPut(acr_raft__raftnodertAcked(rt), peer, round));
  } else {
    return rt;
  }
}

/** Handle one peer RPC or reply asynchronously, replying through the router where required. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {bigint} from @param {AcrRaft__RaftRpc} rpc @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__nodeHandleRpc(rt, from, rpc) {
  const st = acr_raft__raftnodertSt(rt);
  const cur = acr_raft__raftnodestateTerm(st);
  const n = acr_raft__raftnodertN(rt);
  const __xar_m = rpc;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RpcVoteReq")) {
    const term = __xar_m.term;
    const lastIndex = __xar_m.lastIndex;
    const lastTerm = __xar_m.lastTerm;
    const r = acr_raft__raftRequestVote(st, from, term, lastTerm, lastIndex);
    acr_raft__rtSend(rt, from, AcrRaft__RpcVoteResp(acr_raft__raftnodestateTerm(head(r)), tail(r)));
    const rt1 = acr_raft__raftnodertWithSt(rt, head(r));
    if (al_truthy(tail(r))) {
      return acr_raft__raftnodertWithIdle(rt1, 0n);
    } else {
      return rt1;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RpcVoteResp")) {
    const term = __xar_m.term;
    const granted = __xar_m.granted;
    const r = acr_raft__raftHandleVoteReply(st, term, granted);
    const rt1 = acr_raft__raftnodertWithSt(rt, head(r));
    if (al_truthy(tail(r))) {
      return acr_raft__maybeWin(acr_raft__raftnodertWithVotes(rt1, mapPut(acr_raft__raftnodertVotes(rt1), from, true)));
    } else {
      return rt1;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RpcAppendReq")) {
    const term = __xar_m.term;
    const prevIndex = __xar_m.prevIndex;
    const prevTerm = __xar_m.prevTerm;
    const entries = __xar_m.entries;
    const leaderCommit = __xar_m.leaderCommit;
    const round = __xar_m.round;
    const r = acr_raft__raftAppendEntries(st, term, prevIndex, prevTerm, entries, leaderCommit);
    const st1 = head(r);
    const ok = tail(r);
    const matchIdx = (al_truthy(ok) ? al_wrap((prevIndex + al_len(entries))) : acr_raft__raftnodestateLastIndex(st1));
    const rt1 = acr_raft__raftnodertWithSt(rt, st1);
    acr_raft__rtSend(rt, from, AcrRaft__RpcAppendResp(acr_raft__raftnodestateTerm(st1), ok, matchIdx, round));
    if ((term >= cur)) {
      return acr_raft__raftnodertWithIdle(acr_raft__raftnodertWithLeaderHint(rt1, from), 0n);
    } else {
      return rt1;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RpcAppendResp")) {
    const term = __xar_m.term;
    const success = __xar_m.success;
    const matchIdx = __xar_m.matchIdx;
    const round = __xar_m.round;
    const st1 = acr_raft__appendReplyCore(st, from, term, success, matchIdx, n);
    const rt1 = acr_raft__raftnodertWithSt(rt, st1);
    const current = (al_bool((term === cur)) && al_eq(acr_raft__raftnodestateRole(st1), sym("leader")));
    if ((!al_truthy(current))) {
      return rt1;
    } else {
      const rt2 = acr_raft__noteAck(rt1, from, round);
      if (((!al_truthy(success)) ||
        (al_map_get_or(acr_raft__raftnodestateMatchIndex(st1), from, 0n) < acr_raft__raftnodestateLastIndex(st1)))) {
        acr_raft__rtSend(rt2, from, acr_raft__replicateRpc(st1, from, acr_raft__raftnodertRound(rt2)));
      } else {
        true;
      }
      return rt2;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RpcSnapReq")) {
    const term = __xar_m.term;
    const lastIndex = __xar_m.lastIndex;
    const lastTerm = __xar_m.lastTerm;
    const kv = __xar_m.kv;
    const round = __xar_m.round;
    const r = acr_raft__raftInstallSnapshot(st, term, lastIndex, lastTerm, kv);
    const st1 = head(r);
    const rt1 = acr_raft__raftnodertWithSt(rt, st1);
    acr_raft__rtSend(rt, from, AcrRaft__RpcSnapResp(acr_raft__raftnodestateTerm(st1), tail(r), lastIndex, round));
    if ((term >= cur)) {
      return acr_raft__raftnodertWithIdle(acr_raft__raftnodertWithLeaderHint(rt1, from), 0n);
    } else {
      return rt1;
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RpcSnapResp")) {
    const term = __xar_m.term;
    const success = __xar_m.success;
    const lastIndex = __xar_m.lastIndex;
    const round = __xar_m.round;
    const st1 = acr_raft__snapshotReplyCore(st, from, term, success, lastIndex, n);
    const rt1 = acr_raft__raftnodertWithSt(rt, st1);
    const current = (al_bool((term === cur)) && al_eq(acr_raft__raftnodestateRole(st1), sym("leader")));
    if ((!al_truthy(current))) {
      return rt1;
    } else {
      const rt2 = acr_raft__noteAck(rt1, from, round);
      if ((al_map_get_or(acr_raft__raftnodestateMatchIndex(st1), from, 0n) < acr_raft__raftnodestateLastIndex(st1))) {
        acr_raft__rtSend(rt2, from, acr_raft__replicateRpc(st1, from, acr_raft__raftnodertRound(rt2)));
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
/** @param {AcrRaft__RaftNodeRt} rt @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {AcrRaft__RaftClientReq} req @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__nodeHandleClient(rt, replyTo, ref, req) {
  const st = acr_raft__raftnodertSt(rt);
  if ((!(al_eq(acr_raft__raftnodestateRole(st), sym("leader"))))) {
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResNotLeader(acr_raft__raftnodertLeaderHint(rt))));
    return rt;
  } else {
    const __xar_m = req;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__ClientWrite")) {
      const cmd = __xar_m.cmd;
      const st1 = acr_raft__raftClientAppend(st, cmd);
      const idx = acr_raft__raftnodestateLastIndex(st1);
      const pw = acr_raft__makeRaftpendwrite(acr_raft__raftnodestateTerm(st1), replyTo, ref);
      const rt1 = acr_raft__raftnodertWithPendW(
        acr_raft__raftnodertWithSt(rt, st1),
        mapPut(acr_raft__raftnodertPendW(rt), idx, pw)
      );
      acr_raft__broadcastAppend(rt1, 0n);
      return rt1;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__ClientRead")) {
      const key = __xar_m.key;
      const round = al_wrap((acr_raft__raftnodertRound(rt) + 1n));
      const pr = acr_raft__makeRaftpendread(round, replyTo, ref, key);
      return acr_raft__leaderRound(acr_raft__raftnodertWithPendR(rt, cons(pr, acr_raft__raftnodertPendR(rt))));
    }
    return null;
  }
}

/**
 * Reply to pending writes whose indices were just applied, confirming only entries whose
 * committed term matches the term in which the client's command was appended.
 */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {readonly [bigint, boolean][]} results @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__answerWrites(rt, results) {
  if ((results === null)) {
    return rt;
  } else {
    const idx = head(head(results));
    const ok = tail(head(results));
    const pend = acr_raft__raftnodertPendW(rt);
    if ((!pend.has(idx))) {
      return acr_raft__answerWrites(rt, tail(results));
    } else {
      const pw = (pend.get(idx) ?? null);
      send(
        acr_raft__raftpendwriteReplyTo(pw),
        AcrRaft__RaftReply(
          acr_raft__raftpendwriteRef(pw),
          AcrRaft__ResBool(
            (
              al_truthy(ok)
                ? al_bool((acr_raft__raftTermAt(acr_raft__raftnodertSt(rt), idx) === acr_raft__raftpendwriteTerm(pw)))
                : null
            )
          )
        )
      );
      return acr_raft__answerWrites(acr_raft__raftnodertWithPendW(rt, mapDel(pend, idx)), tail(results));
    }
  }
}

/** Report every pending write in keys as not acknowledged (leadership lost or replica crashed). */
// local
/** @param {readonly bigint[]} keys @param {ReadonlyMap<bigint, AcrRaft__RaftPendWrite>} pend @caps !actors @returns {boolean} */
function acr_raft__failWrites(keys, pend) {
  if ((keys === null)) {
    return true;
  } else {
    const pw = (pend.get(head(keys)) ?? null);
    send(
      acr_raft__raftpendwriteReplyTo(pw),
      AcrRaft__RaftReply(acr_raft__raftpendwriteRef(pw), AcrRaft__ResBool(null))
    );
    return acr_raft__failWrites(tail(keys), pend);
  }
}

/** Report every pending read as unavailable after leadership loss. */
// local
/** @param {readonly AcrRaft__RaftPendRead[]} reads @caps !actors @returns {boolean} */
function acr_raft__failReads(reads) {
  if ((reads === null)) {
    return true;
  } else {
    const pr = head(reads);
    send(
      acr_raft__raftpendreadReplyTo(pr),
      AcrRaft__RaftReply(acr_raft__raftpendreadRef(pr), AcrRaft__ResVal(null))
    );
    return acr_raft__failReads(tail(reads));
  }
}

/** Count replicas (self included) that acknowledged a heartbeat round at least round. */
// local
/** @param {bigint} id @param {bigint} n @param {bigint} selfId @param {ReadonlyMap<bigint, bigint>} acked @param {bigint} round @param {bigint} acc @returns {bigint} */
function acr_raft__countAcked(id, n, selfId, acked, round, acc) {
  if ((id >= n)) {
    return acc;
  } else {
    return acr_raft__countAcked(al_wrap((id + 1n)), n, selfId, acked, round, (((id === selfId) || (al_map_get_or(acked, id, 0n) >= round)) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Serve every pending read whose heartbeat round reached a quorum once the ReadIndex gate holds. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @param {readonly AcrRaft__RaftPendRead[]} reads @param {readonly AcrRaft__RaftPendRead[]} keep @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__answerReads(rt, reads, keep) {
  if ((reads === null)) {
    return acr_raft__raftnodertWithPendR(rt, keep);
  } else {
    const pr = head(reads);
    const st = acr_raft__raftnodertSt(rt);
    const ready = (
      al_truthy(acr_raft__raftReadReady(st))
        ? acr_raft__raftMajority(acr_raft__countAcked(0n, acr_raft__raftnodertN(rt), acr_raft__raftnodestateId(st), acr_raft__raftnodertAcked(rt), acr_raft__raftpendreadRound(pr), 0n), acr_raft__raftnodertN(rt))
        : null
    );
    if (al_truthy(ready)) {
      const kv = acr_raft__raftnodestateKv(st);
      const key = acr_raft__raftpendreadKey(pr);
      send(
        acr_raft__raftpendreadReplyTo(pr),
        AcrRaft__RaftReply(
          acr_raft__raftpendreadRef(pr),
          AcrRaft__ResVal((kv.has(key) ? (kv.get(key) ?? null) : null))
        )
      );
      return acr_raft__answerReads(rt, tail(reads), keep);
    } else {
      return acr_raft__answerReads(rt, tail(reads), cons(pr, keep));
    }
  }
}

/** Announce a term or role change to the router's discovery table. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {boolean} */
function acr_raft__announce(rt) {
  const st = acr_raft__raftnodertSt(rt);
  send(
    acr_raft__raftnodertRouter(rt),
    AcrRaft__RouterRole(
      acr_raft__raftnodestateId(st),
      acr_raft__raftnodestateTerm(st),
      acr_raft__raftnodestateRole(st)
    )
  );
  return true;
}

/**
 * After each event: commit (for 1-node clusters), apply newly committed entries, answer or fail
 * pending client calls, auto-compact, and announce term/role changes.
 */
// local
/** @param {AcrRaft__RaftNodeState} old @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__nodeProgress(old, rt) {
  const st0 = acr_raft__raftnodertSt(rt);
  const st = ((acr_raft__raftnodertN(rt) === 1n) ? acr_raft__advanceCommitIndex(st0, 1n) : st0);
  const rt1 = ((acr_raft__raftnodestateCommitIndex(st) > acr_raft__raftnodestateLastApplied(st)) ? (() => {
    const ap = acr_raft__applyCollect(st, null);
    return acr_raft__answerWrites(acr_raft__raftnodertWithSt(rt, head(ap)), tail(ap));
  })() : (al_eq(st, st0) ? rt : acr_raft__raftnodertWithSt(rt, st)));
  const leader = al_eq(acr_raft__raftnodestateRole(acr_raft__raftnodertSt(rt1)), sym("leader"));
  const rt2 = (al_truthy(leader) ? (
    (acr_raft__raftnodertPendR(rt1) === null)
      ? rt1
      : acr_raft__answerReads(rt1, acr_raft__raftnodertPendR(rt1), null)
  ) : (((al_len(acr_raft__raftnodertPendW(rt1)) === 0n) && (acr_raft__raftnodertPendR(rt1) === null)) ? rt1 : (() => {
    acr_raft__failWrites(mapKeys(acr_raft__raftnodertPendW(rt1)), acr_raft__raftnodertPendW(rt1));
    acr_raft__failReads(acr_raft__raftnodertPendR(rt1));
    return acr_raft__raftnodertWithPendR(acr_raft__raftnodertWithPendW(rt1, new Map()), null);
  })()));
  const st2 = acr_raft__raftnodertSt(rt2);
  const rt3 = (
    (al_wrap((acr_raft__raftnodestateLastApplied(st2) - acr_raft__raftnodestateSnapshotIndex(st2))) >= acr_raft__compactThreshold())
      ? acr_raft__raftnodertWithSt(rt2, acr_raft__raftCompactLog(st2))
      : rt2
  );
  if (((!(acr_raft__raftnodestateTerm(old) === acr_raft__raftnodestateTerm(st2))) ||
    (!(al_eq(acr_raft__raftnodestateRole(old), acr_raft__raftnodestateRole(st2)))))) {
    acr_raft__announce(rt3);
  } else {
    true;
  }
  return rt3;
}

/** Crash: drop volatile leader/candidate state and pending calls while keeping persistent state. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__nodeCrash(rt) {
  const st = acr_raft__raftnodertSt(rt);
  const st1 = acr_raft__raftnodestateWithAlive(acr_raft__raftnodestateWithRole(st, sym("follower")), null);
  const rt1 = acr_raft__raftnodertWithDown(
    acr_raft__raftnodertWithPendR(
      acr_raft__raftnodertWithPendW(
        acr_raft__raftnodertWithVotes(acr_raft__raftnodertWithSt(rt, st1), new Map()),
        new Map()
      ),
      null
    ),
    true
  );
  acr_raft__announce(rt1);
  return rt1;
}

/** Restart: recover term, vote, log and snapshot; rebuild kv from the snapshot and relearn commits. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__nodeRestart(rt) {
  const st = acr_raft__raftnodertSt(rt);
  const snap = acr_raft__raftnodestateSnapshotIndex(st);
  const st1 = acr_raft__makeRaftnodestate(
    acr_raft__raftnodestateId(st),
    acr_raft__raftnodestateTerm(st),
    sym("follower"),
    acr_raft__raftnodestateVotedFor(st),
    acr_raft__raftnodestateLog(st),
    acr_raft__raftnodestateLastIndex(st),
    acr_raft__raftnodestateLastTerm(st),
    snap,
    snap,
    snap,
    acr_raft__raftnodestateSnapshotTerm(st),
    acr_raft__raftnodestateSnapshotKv(st),
    acr_raft__raftnodestateSnapshotKv(st),
    new Map(),
    new Map(),
    true
  );
  const rt1 = acr_raft__raftnodertWithIdle(
    acr_raft__raftnodertWithLeaderHint(
      acr_raft__raftnodertWithAcked(
        acr_raft__raftnodertWithDown(acr_raft__raftnodertWithSt(rt, st1), null),
        new Map()
      ),
      -1n
    ),
    0n
  );
  acr_raft__announce(rt1);
  return rt1;
}

/**
 * Logical clock tick: leaders heartbeat; followers and candidates count ticks without leader
 * contact and start an election once the staggered timeout elapses.
 */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {AcrRaft__RaftNodeRt} */
function acr_raft__nodeTick(rt) {
  const st = acr_raft__raftnodertSt(rt);
  const idle = al_wrap((acr_raft__raftnodertIdle(rt) + 1n));
  switch (acr_raft__raftnodestateRole(st)) {
    case sym("leader"):
    {
      return acr_raft__leaderRound(rt);
    }
    case sym("follower"):
    case sym("candidate"):
    {
      if ((idle >= acr_raft__electionTicks(st, acr_raft__raftnodertN(rt)))) {
        return acr_raft__startElection(acr_raft__raftnodertWithIdle(rt, 0n));
      } else {
        return acr_raft__raftnodertWithIdle(rt, idle);
      }
    }
    default: {
      return null;
    }
  }
}

/** Stop the private ticker actor, if one was started. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {string} */
function acr_raft__stopTicker(rt) {
  const tk = acr_raft__raftnodertTicker(rt);
  if ((tk === null)) {
    return sym("stopped");
  } else {
    send(tk, AcrRaft__TickStop());
    return sym("stopped");
  }
}

/** Private ticker actor: sends one NodeTick per period until told to stop. */
// local
/** @param {Pid<AcrRaft__RaftNodeMsg>} node @caps !actors @returns {string} */
function acr_raft__tickLoop(node) {
  const __xar_msg = recvTimeout(acr_raft__tickMs()); // recv-match
  if (__xar_msg === null) {
    send(node, AcrRaft__NodeTick());
    return acr_raft__tickLoop(node);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__TickStop")) {
      return sym("stopped");
    }
    return null;
  }
}

/** Crashed replica loop: no timers; drops RPCs and client calls until restarted or stopped. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {string} */
function acr_raft__nodeDownLoop(rt) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeRestart")) {
    return acr_raft__nodeLoop(acr_raft__nodeRestart(rt));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeInspect")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResState(acr_raft__raftnodertSt(rt))));
    return acr_raft__nodeDownLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeCompact")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(null)));
    return acr_raft__nodeDownLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeRpc")) {
    return acr_raft__nodeDownLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeClient")) {
    return acr_raft__nodeDownLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeTick")) {
    return acr_raft__nodeDownLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeCrash")) {
    return acr_raft__nodeDownLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeStop")) {
    return acr_raft__stopTicker(rt);
  }
  return null;
}

/** Autonomous replica actor loop handling RPCs, client calls, timers, and fault injection. */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {string} */
function acr_raft__nodeLoop(rt) {
  const old = acr_raft__raftnodertSt(rt);
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeRpc")) {
    const from = __xar_msg.from;
    const rpc = __xar_msg.rpc;
    return acr_raft__nodeLoop(acr_raft__nodeProgress(old, acr_raft__nodeHandleRpc(rt, from, rpc)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeClient")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const req = __xar_msg.req;
    return acr_raft__nodeLoop(acr_raft__nodeProgress(old, acr_raft__nodeHandleClient(rt, replyTo, ref, req)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeInspect")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResState(acr_raft__raftnodertSt(rt))));
    return acr_raft__nodeLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeCompact")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const st1 = acr_raft__raftCompactLog(acr_raft__raftnodertSt(rt));
    send(
      replyTo,
      AcrRaft__RaftReply(ref, AcrRaft__ResBool(al_bool((acr_raft__raftnodestateSnapshotIndex(st1) > 0n))))
    );
    return acr_raft__nodeLoop(acr_raft__raftnodertWithSt(rt, st1));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeCrash")) {
    return acr_raft__nodeDownLoop(acr_raft__nodeCrash(rt));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeRestart")) {
    return acr_raft__nodeLoop(rt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeTick")) {
    return acr_raft__nodeLoop(acr_raft__nodeProgress(old, acr_raft__nodeTick(rt)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__NodeStop")) {
    return acr_raft__stopTicker(rt);
  }
  return null;
}

/** Replica actor entry: start the private ticker, then run the event loop (no idle :after timers). */
// local
/** @param {AcrRaft__RaftNodeRt} rt @caps !actors @returns {string} */
function acr_raft__nodeStart(rt) {
  return acr_raft__nodeLoop(acr_raft__raftnodertWithTicker(rt, spawn(acr_raft__tickLoop, [self()])));
}

/** Spawn every replica actor bound to the router and return the id -> pid map. */
// local
/** @param {bigint} id @param {bigint} n @param {Pid<AcrRaft__RaftRouterMsg>} router @param {ReadonlyMap<bigint, Pid<AcrRaft__RaftNodeMsg>>} nodes @caps !actors @returns {ReadonlyMap<bigint, Pid<AcrRaft__RaftNodeMsg>>} */
function acr_raft__spawnNodes(id, n, router, nodes) {
  if ((id >= n)) {
    return nodes;
  } else {
    const rt = acr_raft__makeRaftnodert(
      acr_raft__initialState(id),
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
    const p = spawn(acr_raft__nodeStart, [rt]);
    return acr_raft__spawnNodes(al_wrap((id + 1n)), n, router, mapPut(nodes, id, p));
  }
}

/** Return the partition label of one node id (default 0). */
// local
/** @param {ReadonlyMap<bigint, bigint>} groups @param {bigint} id @returns {bigint} */
function acr_raft__nodeGroup(groups, id) {
  return al_map_get_or(groups, id, 0n);
}

/** Return true when a node id is in range and currently alive. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} id @returns {boolean} */
function acr_raft__routerAliveP(rs, id) {
  return (
    (id >= 0n)
      ? (
        (id < acr_raft__raftrouterstN(rs))
          ? al_map_get_or(acr_raft__raftrouterstAlive(rs), id, null)
          : null
      )
      : null
  );
}

/** Return true when two live nodes share a partition component. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} a @param {bigint} b @returns {boolean} */
function acr_raft__routerLinkP(rs, a, b) {
  return (
    al_truthy(acr_raft__routerAliveP(rs, a))
      ? (
        al_truthy(acr_raft__routerAliveP(rs, b))
          ? al_bool((acr_raft__nodeGroup(acr_raft__raftrouterstGroups(rs), a) === acr_raft__nodeGroup(acr_raft__raftrouterstGroups(rs), b)))
          : null
      )
      : null
  );
}

/** Count live nodes carrying one partition label. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} id @param {bigint} group @param {bigint} acc @returns {bigint} */
function acr_raft__liveInGroup(rs, id, group, acc) {
  if ((id >= acr_raft__raftrouterstN(rs))) {
    return acc;
  } else {
    return acr_raft__liveInGroup(rs, al_wrap((id + 1n)), group, (
      (al_truthy(acr_raft__routerAliveP(rs, id)) &&
        (acr_raft__nodeGroup(acr_raft__raftrouterstGroups(rs), id) === group))
        ? al_wrap((acc + 1n))
        : acc
    ));
  }
}

/** Discovery: the highest-term live self-announced leader whose component holds a majority. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} id @param {bigint} best @param {bigint} bestTerm @returns {bigint} */
function acr_raft__routerBestLeader(rs, id, best, bestTerm) {
  if ((id >= acr_raft__raftrouterstN(rs))) {
    return best;
  } else {
    const term = al_map_get_or(acr_raft__raftrouterstTerms(rs), id, 0n);
    if ((al_truthy(acr_raft__routerAliveP(rs, id)) &&
      al_eq(al_map_get_or(acr_raft__raftrouterstRoles(rs), id, sym("follower")), sym("leader")) &&
      al_truthy(acr_raft__raftMajority(acr_raft__liveInGroup(rs, 0n, acr_raft__nodeGroup(acr_raft__raftrouterstGroups(rs), id), 0n), acr_raft__raftrouterstN(rs))) &&
      (term > bestTerm))) {
      return acr_raft__routerBestLeader(rs, al_wrap((id + 1n)), id, term);
    } else {
      return acr_raft__routerBestLeader(rs, al_wrap((id + 1n)), best, bestTerm);
    }
  }
}

/** Recompute and cache the discovered majority-backed leader id after topology/role changes. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @returns {AcrRaft__RaftRouterSt} */
function acr_raft__routerRefreshLeader(rs) {
  return acr_raft__raftrouterstWithCachedLeader(rs, acr_raft__routerBestLeader(rs, 0n, -1n, -1n));
}

/** Deliver one RPC to a node when the link is currently up. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} from @param {bigint} to @param {AcrRaft__RaftRpc} rpc @caps !actors @returns {boolean} */
function acr_raft__routerDeliver(rs, from, to, rpc) {
  if (al_truthy(acr_raft__routerLinkP(rs, from, to))) {
    send((acr_raft__raftrouterstNodes(rs).get(to) ?? null), AcrRaft__NodeRpc(from, rpc));
    return true;
  } else {
    return null;
  }
}

/** Return true when a chaos period is enabled and divides the message counter. */
// local
/** @param {bigint} every @param {bigint} counter @returns {boolean} */
function acr_raft__chaosHit(every, counter) {
  return (al_bool((every > 0n)) && al_bool((al_mod(counter, every) === 0n)));
}

/** Release a message held back for reordering (it is now delivered after a later message). */
// local
/** @param {AcrRaft__RaftRouterSt} rs @caps !actors @returns {AcrRaft__RaftRouterSt} */
function acr_raft__releaseHeld(rs) {
  const held = acr_raft__raftrouterstHeld(rs);
  if ((held === null)) {
    return rs;
  } else {
    acr_raft__routerDeliver(rs, acr_raft__raftrouterstHeldFrom(rs), acr_raft__raftrouterstHeldTo(rs), held);
    return acr_raft__raftrouterstWithHeld(rs, null);
  }
}

/**
 * Forward one peer RPC, applying partitions, liveness, and deterministic drop/dup/reorder chaos.
 * Fast-paths the common zero-chaos case without modulo arithmetic or HAMT stat updates.
 */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} from @param {bigint} to @param {AcrRaft__RaftRpc} rpc @caps !actors @returns {AcrRaft__RaftRouterSt} */
function acr_raft__routerForward(rs, from, to, rpc) {
  if ((!(al_truthy(acr_raft__routerLinkP(rs, from, to))))) {
    return acr_raft__raftrouterstWithStatDrop(rs, al_wrap((acr_raft__raftrouterstStatDrop(rs) + 1n)));
  } else if (((acr_raft__raftrouterstDropEvery(rs) === 0n) &&
    (acr_raft__raftrouterstDupEvery(rs) === 0n) &&
    (acr_raft__raftrouterstReorderEvery(rs) === 0n) &&
    (acr_raft__raftrouterstHeld(rs) === null))) {
    send((acr_raft__raftrouterstNodes(rs).get(to) ?? null), AcrRaft__NodeRpc(from, rpc));
    return acr_raft__raftrouterstWithStatFwd(
      acr_raft__raftrouterstWithCounter(rs, al_wrap((acr_raft__raftrouterstCounter(rs) + 1n))),
      al_wrap((acr_raft__raftrouterstStatFwd(rs) + 1n))
    );
  } else {
    const c = al_wrap((acr_raft__raftrouterstCounter(rs) + 1n));
    const rs1 = acr_raft__raftrouterstWithCounter(rs, c);
    if (al_truthy(acr_raft__chaosHit(acr_raft__raftrouterstDropEvery(rs1), c))) {
      return acr_raft__raftrouterstWithStatDrop(rs1, al_wrap((acr_raft__raftrouterstStatDrop(rs1) + 1n)));
    } else if (al_truthy(acr_raft__chaosHit(acr_raft__raftrouterstDupEvery(rs1), c))) {
      acr_raft__routerDeliver(rs1, from, to, rpc);
      acr_raft__routerDeliver(rs1, from, to, rpc);
      return acr_raft__releaseHeld(acr_raft__raftrouterstWithStatDup(
        acr_raft__raftrouterstWithStatFwd(rs1, al_wrap((acr_raft__raftrouterstStatFwd(rs1) + 1n))),
        al_wrap((acr_raft__raftrouterstStatDup(rs1) + 1n))
      ));
    } else if ((al_truthy(acr_raft__chaosHit(acr_raft__raftrouterstReorderEvery(rs1), c)) &&
      (acr_raft__raftrouterstHeld(rs1) === null))) {
      return acr_raft__setSt(rs1, acr_raft__raftrouterstWithStatReord(al_wrap((acr_raft__raftrouterstStatReord(rs1) + 1n))), acr_raft__raftrouterstWithHeldFrom(from), acr_raft__raftrouterstWithHeldTo(to), acr_raft__raftrouterstWithHeld(rpc));
    } else {
      acr_raft__routerDeliver(rs1, from, to, rpc);
      return acr_raft__releaseHeld(acr_raft__raftrouterstWithStatFwd(rs1, al_wrap((acr_raft__raftrouterstStatFwd(rs1) + 1n))));
    }
  }
}

/** Replace each listed in-range node's partition label. */
// local
/** @param {readonly bigint[]} ids @param {bigint} label @param {ReadonlyMap<bigint, bigint>} groups @param {bigint} n @returns {ReadonlyMap<bigint, bigint>} */
function acr_raft__labelGroup(ids, label, groups, n) {
  if ((ids === null)) {
    return groups;
  } else {
    const id = head(ids);
    return acr_raft__labelGroup(tail(ids), label, (((id >= 0n) && (id < n)) ? mapPut(groups, id, label) : groups), n);
  }
}

/** Set every node's partition label to one value. */
// local
/** @param {bigint} id @param {bigint} n @param {bigint} label @param {ReadonlyMap<bigint, bigint>} groups @returns {ReadonlyMap<bigint, bigint>} */
function acr_raft__fillGroups(id, n, label, groups) {
  if ((id >= n)) {
    return groups;
  } else {
    return acr_raft__fillGroups(al_wrap((id + 1n)), n, label, mapPut(groups, id, label));
  }
}

/** Stop every replica actor in an id list. */
// local
/** @param {readonly bigint[]} ids @param {ReadonlyMap<bigint, Pid<AcrRaft__RaftNodeMsg>>} nodes @caps !actors @returns {boolean} */
function acr_raft__stopNodes(ids, nodes) {
  if ((ids === null)) {
    return true;
  } else {
    send((nodes.get(head(ids)) ?? null), AcrRaft__NodeStop());
    return acr_raft__stopNodes(tail(ids), nodes);
  }
}

/** Forward a request to a node actor, or reply with the fallback result when it is absent. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @param {bigint} id @param {AcrRaft__RaftNodeMsg} msg @param {Pid<AcrRaft__RaftReplyMsg>} replyTo @param {bigint} ref @param {AcrRaft__RaftResult} fallback @caps !actors @returns {boolean} */
function acr_raft__routerToNode(rs, id, msg, replyTo, ref, fallback) {
  if (((id >= 0n) && (id < acr_raft__raftrouterstN(rs)) && acr_raft__raftrouterstNodes(rs).has(id))) {
    send((acr_raft__raftrouterstNodes(rs).get(id) ?? null), msg);
  } else {
    send(replyTo, AcrRaft__RaftReply(ref, fallback));
  }
  return true;
}

/** Transport router loop: blocks without timers, forwarding peer RPCs and serving controls. */
// local
/** @param {AcrRaft__RaftRouterSt} rs @caps !actors @returns {string} */
function acr_raft__routerLoop(rs) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterRpc")) {
    const from = __xar_msg.from;
    const to = __xar_msg.to;
    const rpc = __xar_msg.rpc;
    return acr_raft__routerLoop(acr_raft__routerForward(rs, from, to, rpc));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterRole")) {
    const id = __xar_msg.id;
    const term = __xar_msg.term;
    const role = __xar_msg.role;
    return acr_raft__routerLoop(acr_raft__routerRefreshLeader(acr_raft__raftrouterstWithRoles(
      acr_raft__raftrouterstWithTerms(rs, mapPut(acr_raft__raftrouterstTerms(rs), id, term)),
      mapPut(acr_raft__raftrouterstRoles(rs), id, role)
    )));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterAttach")) {
    const nodes = __xar_msg.nodes;
    return acr_raft__routerLoop(acr_raft__raftrouterstWithNodes(rs, nodes));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterNewRef")) {
    const replyTo = __xar_msg.replyTo;
    send(replyTo, AcrRaft__RaftRefReply(acr_raft__raftrouterstNextRef(rs)));
    return acr_raft__routerLoop(acr_raft__raftrouterstWithNextRef(rs, al_wrap((acr_raft__raftrouterstNextRef(rs) + 1n))));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterClient")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const target = __xar_msg.target;
    const req = __xar_msg.req;
    const tgt = ((target >= 0n) ? target : acr_raft__raftrouterstCachedLeader(rs));
    if (al_truthy(acr_raft__routerAliveP(rs, tgt))) {
      acr_raft__routerToNode(rs, tgt, AcrRaft__NodeClient(replyTo, ref, req), replyTo, ref, AcrRaft__ResNotLeader(-1n));
    } else {
      send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResNotLeader(-1n)));
      true;
    }
    return acr_raft__routerLoop(rs);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterInspect")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const id = __xar_msg.id;
    acr_raft__routerToNode(rs, id, AcrRaft__NodeInspect(replyTo, ref), replyTo, ref, AcrRaft__ResState(null));
    return acr_raft__routerLoop(rs);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterLeader")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResLeader(acr_raft__raftrouterstCachedLeader(rs))));
    return acr_raft__routerLoop(rs);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterPartition")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const a = __xar_msg.groupA;
    const b = __xar_msg.groupB;
    const n = acr_raft__raftrouterstN(rs);
    const g = acr_raft__labelGroup(b, 1n, acr_raft__labelGroup(a, 0n, acr_raft__fillGroups(0n, n, 2n, new Map()), n), n);
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(true)));
    return acr_raft__routerLoop(acr_raft__routerRefreshLeader(acr_raft__raftrouterstWithGroups(rs, g)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterHeal")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(true)));
    return acr_raft__routerLoop(acr_raft__routerRefreshLeader(acr_raft__raftrouterstWithGroups(
      rs,
      acr_raft__fillGroups(0n, acr_raft__raftrouterstN(rs), 0n, new Map())
    )));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterAlive")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const id = __xar_msg.id;
    const alive = __xar_msg.alive;
    if (((id >= 0n) && (id < acr_raft__raftrouterstN(rs)) && acr_raft__raftrouterstNodes(rs).has(id))) {
      send(
        (acr_raft__raftrouterstNodes(rs).get(id) ?? null),
        (al_truthy(alive) ? AcrRaft__NodeRestart() : AcrRaft__NodeCrash())
      );
      send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(true)));
      return acr_raft__routerLoop(acr_raft__routerRefreshLeader(acr_raft__raftrouterstWithAlive(rs, mapPut(acr_raft__raftrouterstAlive(rs), id, alive))));
    } else {
      send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(null)));
      return acr_raft__routerLoop(rs);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterSnapshot")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const lid = acr_raft__raftrouterstCachedLeader(rs);
    acr_raft__routerToNode(rs, lid, AcrRaft__NodeCompact(replyTo, ref), replyTo, ref, AcrRaft__ResBool(null));
    return acr_raft__routerLoop(rs);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterChaos")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const dropEvery = __xar_msg.dropEvery;
    const dupEvery = __xar_msg.dupEvery;
    const reorderEvery = __xar_msg.reorderEvery;
    const rs1 = acr_raft__setSt(rs, acr_raft__raftrouterstWithDropEvery(dropEvery), acr_raft__raftrouterstWithDupEvery(dupEvery), acr_raft__raftrouterstWithReorderEvery(reorderEvery));
    const rs2 = ((reorderEvery > 0n) ? rs1 : acr_raft__releaseHeld(rs1));
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(true)));
    return acr_raft__routerLoop(rs2);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterStats")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    send(
      replyTo,
      AcrRaft__RaftReply(
        ref,
        AcrRaft__ResStats(
          acr_raft__raftrouterstStatFwd(rs),
          acr_raft__raftrouterstStatDrop(rs),
          acr_raft__raftrouterstStatDup(rs),
          acr_raft__raftrouterstStatReord(rs)
        )
      )
    );
    return acr_raft__routerLoop(rs);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrRaft__RouterStop")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_raft__stopNodes(mapKeys(acr_raft__raftrouterstNodes(rs)), acr_raft__raftrouterstNodes(rs));
    send(replyTo, AcrRaft__RaftReply(ref, AcrRaft__ResBool(true)));
    return sym("stopped");
  }
  return null;
}

/** Build the initial router state with every node alive in one component. */
// local
/** @param {bigint} n @returns {AcrRaft__RaftRouterSt} */
function acr_raft__initialRouterSt(n) {
  return acr_raft__makeRaftrouterst(
    n,
    new Map(),
    acr_raft__fillGroups(0n, n, 0n, new Map()),
    acr_raft__aliveAll(0n, n, new Map()),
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
/** @param {bigint} id @param {bigint} n @param {ReadonlyMap<bigint, boolean>} acc @returns {ReadonlyMap<bigint, boolean>} */
function acr_raft__aliveAll(id, n, acc) {
  if ((id >= n)) {
    return acc;
  } else {
    return acr_raft__aliveAll(al_wrap((id + 1n)), n, mapPut(acc, id, true));
  }
}

/**
 * Allocate a fresh cluster-unique request reference (-1 when the router is unreachable).
 * A late RaftRefReply from an earlier timed-out allocation is still unique, so it is safe to use.
 */
// local
/** @param {AcrRaft__RaftCluster} cluster @caps !actors @returns {bigint} */
function acr_raft__newRef(cluster) {
  send(acr_raft__raftclusterRouter(cluster), AcrRaft__RouterNewRef(self()));
  const __xar_msg = recvTimeout(2000n); // recv-match
  if (__xar_msg === null) {
    return -1n;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RaftRefReply")) {
      const r = __xar_m.ref;
      return r;
    }
    return null;
  }
}

/** Discard queued replies to older (timed-out) requests so they never answer a later call. */
// local
/** @param {bigint} ref @caps !actors @returns {boolean} */
function acr_raft__drainStale(ref) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RaftReply")) {
      const r = __xar_m.ref;
      if ((r < ref)) {
        return acr_raft__drainStale(ref);
      }
    }
    return null;
  }
}

/** Wait at most timeout-ms for the reply carrying exactly ref; nil on timeout. */
// local
/** @param {bigint} ref @param {bigint} timeoutMs @caps !actors @returns {(AcrRaft__RaftResult | null)} */
function acr_raft__awaitReply(ref, timeoutMs) {
  const ms = ((timeoutMs > 0n) ? timeoutMs : 0n);
  const __xar_msg = recvTimeout(ms); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__RaftReply")) {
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
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} ref @param {AcrRaft__RaftRouterMsg} msg @param {bigint} timeoutMs @caps !actors @returns {(AcrRaft__RaftResult | null)} */
function acr_raft__routerCall(cluster, ref, msg, timeoutMs) {
  if ((ref < 0n)) {
    return null;
  } else {
    acr_raft__drainStale(ref);
    send(acr_raft__raftclusterRouter(cluster), msg);
    return acr_raft__awaitReply(ref, timeoutMs);
  }
}

/** Sleep for ms milliseconds without consuming any mailbox message. */
// local
/** @param {bigint} ms @caps !actors @returns {boolean} */
function acr_raft__sleepMs(ms) {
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
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} target @param {AcrRaft__RaftClientReq} req @param {bigint} budget @caps !actors @returns {(AcrRaft__RaftResult | null)} */
function acr_raft__clientCall(cluster, target, req, budget) {
  const ref = acr_raft__newRef(cluster);
  if ((ref < 0n)) {
    return null;
  } else {
    acr_raft__drainStale(ref);
    send(acr_raft__raftclusterRouter(cluster), AcrRaft__RouterClient(self(), ref, target, req));
    const res = acr_raft__awaitReply(ref, budget);
    if ((res === null)) {
      return null;
    } else if (((target < 0n) &&
      (budget > 20n) &&
      al_truthy((() => {
        const __xar_m = res;
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__ResNotLeader")) {
          return true;
        }
        return null;
      })()))) {
      acr_raft__sleepMs(15n);
      return acr_raft__clientCall(cluster, target, req, al_wrap((budget - 20n)));
    } else {
      return res;
    }
  }
}

/** Extract a boolean outcome; any other result or a timeout is nil (not acknowledged). */
// local
/** @param {(AcrRaft__RaftResult | null)} res @returns {boolean} */
function acr_raft__resultBool(res) {
  if ((res === null)) {
    return null;
  } else {
    const __xar_m = res;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__ResBool")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }
}

/** Extract a read value; redirects, timeouts and other results are nil. */
// local
/** @param {(AcrRaft__RaftResult | null)} res @returns {(string | null)} */
function acr_raft__resultVal(res) {
  if ((res === null)) {
    return null;
  } else {
    const __xar_m = res;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrRaft__ResVal")) {
      const v = __xar_m.val;
      return v;
    }
    return null;
  }
}

/** Start n autonomous replicas plus the router and wait (up to 3 s) for an elected leader. */
/** @param {bigint} n @caps !actors @returns {AcrRaft__RaftCluster} */
function acr_raft__raftClusterStart(n) {
  if ((n <= 0n)) {
    throw new Error("raft-cluster-start: n must be positive");
  } else {
    const router = spawn(acr_raft__routerLoop, [acr_raft__initialRouterSt(n)]);
    const nodes = acr_raft__spawnNodes(0n, n, router, new Map());
    const cluster = acr_raft__makeRaftcluster(n, router);
    send(router, AcrRaft__RouterAttach(nodes));
    acr_raft__raftAwaitLeader(cluster, 3000n);
    return cluster;
  }
}

/** Linearizable put via the discovered leader; nil means not acknowledged within timeout-ms. */
/** @param {AcrRaft__RaftCluster} cluster @param {string} key @param {string} val @param {bigint} timeoutMs @caps !actors @returns {boolean} */
function acr_raft__raftKvPut(cluster, key, val, timeoutMs) {
  return acr_raft__resultBool(acr_raft__clientCall(cluster, -1n, AcrRaft__ClientWrite([sym("put"), key, val, ""]), timeoutMs));
}

/** Put submitted directly to one replica (fails on followers, stale or minority leaders). */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} nodeId @param {string} key @param {string} val @param {bigint} timeoutMs @caps !actors @returns {boolean} */
function acr_raft__raftKvPutOn(cluster, nodeId, key, val, timeoutMs) {
  return acr_raft__resultBool(acr_raft__clientCall(cluster, nodeId, AcrRaft__ClientWrite([sym("put"), key, val, ""]), timeoutMs));
}

/** Linearizable ReadIndex get via the discovered leader (nil when absent or unavailable). */
/** @param {AcrRaft__RaftCluster} cluster @param {string} key @param {bigint} timeoutMs @caps !actors @returns {(string | null)} */
function acr_raft__raftKvGet(cluster, key, timeoutMs) {
  return acr_raft__resultVal(acr_raft__clientCall(cluster, -1n, AcrRaft__ClientRead(key), timeoutMs));
}

/** ReadIndex get on one replica (nil on followers, partitioned or not-yet-ready leaders). */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} nodeId @param {string} key @param {bigint} timeoutMs @caps !actors @returns {(string | null)} */
function acr_raft__raftKvGetOn(cluster, nodeId, key, timeoutMs) {
  return acr_raft__resultVal(acr_raft__clientCall(cluster, nodeId, AcrRaft__ClientRead(key), timeoutMs));
}

/** Replicated delete via the discovered leader. */
/** @param {AcrRaft__RaftCluster} cluster @param {string} key @param {bigint} timeoutMs @caps !actors @returns {boolean} */
function acr_raft__raftKvDel(cluster, key, timeoutMs) {
  return acr_raft__resultBool(acr_raft__clientCall(cluster, -1n, AcrRaft__ClientWrite([sym("del"), key, "", ""]), timeoutMs));
}

/** Replicated delete submitted directly to one replica. */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} nodeId @param {string} key @param {bigint} timeoutMs @caps !actors @returns {boolean} */
function acr_raft__raftKvDelOn(cluster, nodeId, key, timeoutMs) {
  return acr_raft__resultBool(acr_raft__clientCall(cluster, nodeId, AcrRaft__ClientWrite([sym("del"), key, "", ""]), timeoutMs));
}

/** Atomic compare-and-set through the replicated log (t only when committed and matched). */
/** @param {AcrRaft__RaftCluster} cluster @param {string} key @param {string} expected @param {string} newVal @param {bigint} timeoutMs @caps !actors @returns {boolean} */
function acr_raft__raftKvCas(cluster, key, expected, newVal, timeoutMs) {
  return acr_raft__resultBool(acr_raft__clientCall(cluster, -1n, AcrRaft__ClientWrite([sym("cas"), key, expected, newVal]), timeoutMs));
}

/** Atomic compare-and-set submitted directly to one replica. */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} nodeId @param {string} key @param {string} expected @param {string} newVal @param {bigint} timeoutMs @caps !actors @returns {boolean} */
function acr_raft__raftKvCasOn(cluster, nodeId, key, expected, newVal, timeoutMs) {
  return acr_raft__resultBool(acr_raft__clientCall(cluster, nodeId, AcrRaft__ClientWrite([sym("cas"), key, expected, newVal]), timeoutMs));
}

/** Split the transport into group-a, group-b, and a third group of all unlisted nodes. */
/** @param {AcrRaft__RaftCluster} cluster @param {readonly bigint[]} groupA @param {readonly bigint[]} groupB @caps !actors @returns {boolean} */
function acr_raft__raftPartition(cluster, groupA, groupB) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routerpartition, groupA, groupB));
}

/** Restore full transport connectivity. */
/** @param {AcrRaft__RaftCluster} cluster @caps !actors @returns {boolean} */
function acr_raft__raftHeal(cluster) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routerheal));
}

/** Crash one replica: it stops participating but keeps persistent state for restart. */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} id @caps !actors @returns {boolean} */
function acr_raft__raftKillNode(cluster, id) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routeralive, id, null));
}

/** Restart one replica; it catches up from AppendEntries or an InstallSnapshot. */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} id @caps !actors @returns {boolean} */
function acr_raft__raftRestartNode(cluster, id) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routeralive, id, true));
}

/** Enable deterministic transport chaos: drop, duplicate, or reorder every k-th peer RPC (0 = off). */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} dropEvery @param {bigint} dupEvery @param {bigint} reorderEvery @caps !actors @returns {boolean} */
function acr_raft__raftSetChaos(cluster, dropEvery, dupEvery, reorderEvery) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routerchaos, dropEvery, dupEvery, reorderEvery));
}

/** Return #(forwarded dropped duplicated reordered) peer RPC counters, or nil on timeout. */
/** @param {AcrRaft__RaftCluster} cluster @caps !actors @returns {([bigint, bigint, bigint, bigint] | null)} */
function acr_raft__raftChaosStats(cluster) {
  return acr_raft__rcallAs(cluster, acr_raft__routerstats, null, null, AcrRaft__ResStats(f, d, u, r), [f, d, u, r]);
}

/** Return the discovered majority-backed leader id, or -1 while none is known. */
/** @param {AcrRaft__RaftCluster} cluster @caps !actors @returns {bigint} */
function acr_raft__raftLeader(cluster) {
  return acr_raft__rcallAs(cluster, acr_raft__routerleader, null, -1n, AcrRaft__ResLeader(id), id);
}

/** Poll for a majority-backed leader for up to timeout-ms, returning its id or -1. */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} timeoutMs @caps !actors @returns {bigint} */
function acr_raft__raftAwaitLeader(cluster, timeoutMs) {
  const lid = acr_raft__raftLeader(cluster);
  if (((lid >= 0n) || (timeoutMs <= 0n))) {
    return lid;
  } else {
    acr_raft__sleepMs(10n);
    return acr_raft__raftAwaitLeader(cluster, al_wrap((timeoutMs - 10n)));
  }
}

/** Return a snapshot of one replica's Raft state (alive is nil while crashed), or nil. */
/** @param {AcrRaft__RaftCluster} cluster @param {bigint} id @caps !actors @returns {(AcrRaft__RaftNodeState | null)} */
function acr_raft__raftNodeState(cluster, id) {
  return acr_raft__rcallAs(cluster, acr_raft__routerinspect, id(), null, AcrRaft__ResState(st), st);
}

/** Compact the discovered leader at lastApplied; lagging peers then receive InstallSnapshot. */
/** @param {AcrRaft__RaftCluster} cluster @caps !actors @returns {boolean} */
function acr_raft__raftSnapshot(cluster) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routersnapshot));
}

/** Stop the router and every replica actor. */
/** @param {AcrRaft__RaftCluster} cluster @caps !actors @returns {boolean} */
function acr_raft__raftClusterStop(cluster) {
  return acr_raft__resultBool(acr_raft__rcall(cluster, acr_raft__routerstop));
}

