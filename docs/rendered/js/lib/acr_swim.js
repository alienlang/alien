// [Alien pure view (js) | 91 fns, 8 structs | 32 effectful]
// effects: spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_swim

// export: swimconfig, swimmember, swimrumor, swimmsg, swimreply, swimpid, swimstate, swimstatus, swimphase, swimping, swimack, swimpingreq, swimindirectping, swimindirectack, swimgossip, swimjoinhello, make-swimconfig, make-swimrumor, swimmember-id, swimmember-node-pid, swimmember-status, swimmember-incarnation, swimmember-since-ns, swim-default-config, swim-start, swim-start-opts, swim-join, swim-members, swim-alive-members, swim-gossip-state, swim-get-state, swim-inject-suspect, swim-crash-node, swim-stop, swim-incarnation-max, swim-dead-cap, swim-relay-cap, swim-dead-retention-ns, swim-state-new, swim-state-handle, swim-state-tick, swim-state-members, swim-state-member, swim-state-incarnation, swim-state-probe-phase, swim-state-probe-target, swim-state-probe-seq, swim-state-relay-count, swim-state-next-tick-ns

// import acr_crdt as crdt

/** Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof. */
/** @typedef {("alive" | "suspect" | "dead")} AcrSwim__SwimStatus */

/** Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK. */
/** @typedef {("idle" | "direct" | "indirect")} AcrSwim__SwimPhase */

/** Positive protocol timing in milliseconds (a zero period or timeout would spin the detector). */
/** @typedef {bigint} AcrSwim__SwimMs */

/** Non-negative peer count for indirect-probe helpers and gossip fanout. */
/** @typedef {bigint} AcrSwim__SwimFanout */

/** Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max). */
/** @typedef {bigint} AcrSwim__SwimInc */

/** Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts). */
class AcrSwim__SwimConfig {
  constructor(periodMs, ackTimeoutMs, indirectTimeoutMs, suspectTimeoutMs, indirectK, gossipFanout) {
    this.periodMs = periodMs;
    this.ackTimeoutMs = ackTimeoutMs;
    this.indirectTimeoutMs = indirectTimeoutMs;
    this.suspectTimeoutMs = suspectTimeoutMs;
    this.indirectK = indirectK;
    this.gossipFanout = gossipFanout;
    Object.freeze(this);
  }
}

/** Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE). */
class AcrSwim__SwimMember {
  constructor(id, nodePid, status, incarnation, sinceNs) {
    this.id = id;
    this.nodePid = nodePid;
    this.status = status;
    this.incarnation = incarnation;
    this.sinceNs = sinceNs;
    Object.freeze(this);
  }
}

/** Compact membership rumor piggybacked on SWIM protocol messages. */
class AcrSwim__SwimRumor {
  constructor(id, nodePid, status, incarnation) {
    this.id = id;
    this.nodePid = nodePid;
    this.status = status;
    this.incarnation = incarnation;
    Object.freeze(this);
  }
}

/** Active failure-detector probe tracking for the current probe phase. */
class AcrSwim__SwimProbe {
  constructor(phase, seq, targetId, targetPid, deadlineNs) {
    this.phase = phase;
    this.seq = seq;
    this.targetId = targetId;
    this.targetPid = targetPid;
    this.deadlineNs = deadlineNs;
    Object.freeze(this);
  }
}

/** Outstanding ping-req relay accepted by this node as an indirect-probe helper. */
class AcrSwim__SwimRelay {
  constructor(seq, targetId, targetPid, requester, deadlineNs) {
    this.seq = seq;
    this.targetId = targetId;
    this.targetPid = targetPid;
    this.requester = requester;
    this.deadlineNs = deadlineNs;
    Object.freeze(this);
  }
}

/** Synchronous replies sent by a SWIM node actor back to API callers. */
/** @typedef {{ tag: "AcrSwim__SwimOk", from: Pid<AcrSwim__SwimMsg> } | { tag: "AcrSwim__SwimRejected", from: Pid<AcrSwim__SwimMsg>, reason: string } | { tag: "AcrSwim__SwimMembersAns", from: Pid<AcrSwim__SwimMsg>, members: readonly AcrSwim__SwimMember[] } | { tag: "AcrSwim__SwimAliveAns", from: Pid<AcrSwim__SwimMsg>, alive: readonly string[] } | { tag: "AcrSwim__SwimStateAns", from: Pid<AcrSwim__SwimMsg>, val: (crdt.Crdtval | null) } | { tag: "AcrSwim__SwimStopped", from: Pid<AcrSwim__SwimMsg> }} AcrSwim__SwimReply */
/** @param {Pid<AcrSwim__SwimMsg>} from @returns {AcrSwim__SwimReply} */
function AcrSwim__SwimOk(from) { return { tag: "AcrSwim__SwimOk", from }; }
/** @param {Pid<AcrSwim__SwimMsg>} from @param {string} reason @returns {AcrSwim__SwimReply} */
function AcrSwim__SwimRejected(from, reason) { return { tag: "AcrSwim__SwimRejected", from, reason }; }
/** @param {Pid<AcrSwim__SwimMsg>} from @param {readonly AcrSwim__SwimMember[]} members @returns {AcrSwim__SwimReply} */
function AcrSwim__SwimMembersAns(from, members) { return { tag: "AcrSwim__SwimMembersAns", from, members }; }
/** @param {Pid<AcrSwim__SwimMsg>} from @param {readonly string[]} alive @returns {AcrSwim__SwimReply} */
function AcrSwim__SwimAliveAns(from, alive) { return { tag: "AcrSwim__SwimAliveAns", from, alive }; }
/** @param {Pid<AcrSwim__SwimMsg>} from @param {(crdt.Crdtval | null)} val @returns {AcrSwim__SwimReply} */
function AcrSwim__SwimStateAns(from, val) { return { tag: "AcrSwim__SwimStateAns", from, val }; }
/** @param {Pid<AcrSwim__SwimMsg>} from @returns {AcrSwim__SwimReply} */
function AcrSwim__SwimStopped(from) { return { tag: "AcrSwim__SwimStopped", from }; }

/** Typed protocol and control messages handled by a SWIM node actor. */
/** @typedef {{ tag: "AcrSwim__SwimPing", seq: bigint, fromId: string, fromPid: Pid<AcrSwim__SwimMsg>, rumors: readonly AcrSwim__SwimRumor[], crdtWire: ReadonlyMap<string, string> } | { tag: "AcrSwim__SwimAck", seq: bigint, fromId: string, fromPid: Pid<AcrSwim__SwimMsg>, rumors: readonly AcrSwim__SwimRumor[], crdtWire: ReadonlyMap<string, string> } | { tag: "AcrSwim__SwimPingReq", seq: bigint, targetId: string, targetPid: Pid<AcrSwim__SwimMsg>, requester: Pid<AcrSwim__SwimMsg>, rumors: readonly AcrSwim__SwimRumor[] } | { tag: "AcrSwim__SwimIndirectPing", seq: bigint, fromPid: Pid<AcrSwim__SwimMsg>, requester: Pid<AcrSwim__SwimMsg> } | { tag: "AcrSwim__SwimIndirectAck", seq: bigint, targetId: string, targetPid: Pid<AcrSwim__SwimMsg>, requester: Pid<AcrSwim__SwimMsg> } | { tag: "AcrSwim__SwimGossip", rumors: readonly AcrSwim__SwimRumor[], crdtWire: ReadonlyMap<string, string> } | { tag: "AcrSwim__SwimJoinReq", seed: Pid<AcrSwim__SwimMsg>, replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimJoinHello", fromId: string, fromPid: Pid<AcrSwim__SwimMsg>, incarnation: bigint, rumors: readonly AcrSwim__SwimRumor[], crdtWire: ReadonlyMap<string, string> } | { tag: "AcrSwim__SwimMembersReq", replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimAliveReq", replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimUpdateCrdt", key: string, val: crdt.Crdtval, replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimGetCrdt", key: string, replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimInjectSuspect", targetId: string, incarnation: bigint, replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimCrash", replyTo: Pid<AcrSwim__SwimReply> } | { tag: "AcrSwim__SwimStop", replyTo: Pid<AcrSwim__SwimReply> }} AcrSwim__SwimMsg */
/** @param {bigint} seq @param {string} fromId @param {Pid<AcrSwim__SwimMsg>} fromPid @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} crdtWire @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimPing(seq, fromId, fromPid, rumors, crdtWire) { return { tag: "AcrSwim__SwimPing", seq, fromId, fromPid, rumors, crdtWire }; }
/** @param {bigint} seq @param {string} fromId @param {Pid<AcrSwim__SwimMsg>} fromPid @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} crdtWire @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimAck(seq, fromId, fromPid, rumors, crdtWire) { return { tag: "AcrSwim__SwimAck", seq, fromId, fromPid, rumors, crdtWire }; }
/** @param {bigint} seq @param {string} targetId @param {Pid<AcrSwim__SwimMsg>} targetPid @param {Pid<AcrSwim__SwimMsg>} requester @param {readonly AcrSwim__SwimRumor[]} rumors @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimPingReq(seq, targetId, targetPid, requester, rumors) { return { tag: "AcrSwim__SwimPingReq", seq, targetId, targetPid, requester, rumors }; }
/** @param {bigint} seq @param {Pid<AcrSwim__SwimMsg>} fromPid @param {Pid<AcrSwim__SwimMsg>} requester @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimIndirectPing(seq, fromPid, requester) { return { tag: "AcrSwim__SwimIndirectPing", seq, fromPid, requester }; }
/** @param {bigint} seq @param {string} targetId @param {Pid<AcrSwim__SwimMsg>} targetPid @param {Pid<AcrSwim__SwimMsg>} requester @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimIndirectAck(seq, targetId, targetPid, requester) { return { tag: "AcrSwim__SwimIndirectAck", seq, targetId, targetPid, requester }; }
/** @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} crdtWire @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimGossip(rumors, crdtWire) { return { tag: "AcrSwim__SwimGossip", rumors, crdtWire }; }
/** @param {Pid<AcrSwim__SwimMsg>} seed @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimJoinReq(seed, replyTo) { return { tag: "AcrSwim__SwimJoinReq", seed, replyTo }; }
/** @param {string} fromId @param {Pid<AcrSwim__SwimMsg>} fromPid @param {bigint} incarnation @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} crdtWire @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimJoinHello(fromId, fromPid, incarnation, rumors, crdtWire) { return { tag: "AcrSwim__SwimJoinHello", fromId, fromPid, incarnation, rumors, crdtWire }; }
/** @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimMembersReq(replyTo) { return { tag: "AcrSwim__SwimMembersReq", replyTo }; }
/** @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimAliveReq(replyTo) { return { tag: "AcrSwim__SwimAliveReq", replyTo }; }
/** @param {string} key @param {crdt.Crdtval} val @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimUpdateCrdt(key, val, replyTo) { return { tag: "AcrSwim__SwimUpdateCrdt", key, val, replyTo }; }
/** @param {string} key @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimGetCrdt(key, replyTo) { return { tag: "AcrSwim__SwimGetCrdt", key, replyTo }; }
/** @param {string} targetId @param {bigint} incarnation @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimInjectSuspect(targetId, incarnation, replyTo) { return { tag: "AcrSwim__SwimInjectSuspect", targetId, incarnation, replyTo }; }
/** @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimCrash(replyTo) { return { tag: "AcrSwim__SwimCrash", replyTo }; }
/** @param {Pid<AcrSwim__SwimReply>} replyTo @returns {AcrSwim__SwimMsg} */
function AcrSwim__SwimStop(replyTo) { return { tag: "AcrSwim__SwimStop", replyTo }; }

/** Typed handle to a running SWIM node actor. */
/** @typedef {Pid<AcrSwim__SwimMsg>} AcrSwim__SwimPid */

/** Full immutable state threaded through the tail-recursive SWIM actor loop. */
class AcrSwim__SwimState {
  constructor(id, me, cfg, incarnation, members, crdts, probe, nextSeq, nextProbeNs, rng, relays, nextTickNs, probeCursor) {
    this.id = id;
    this.me = me;
    this.cfg = cfg;
    this.incarnation = incarnation;
    this.members = members;
    this.crdts = crdts;
    this.probe = probe;
    this.nextSeq = nextSeq;
    this.nextProbeNs = nextProbeNs;
    this.rng = rng;
    this.relays = relays;
    this.nextTickNs = nextTickNs;
    this.probeCursor = probeCursor;
    Object.freeze(this);
  }
}

/** Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped. */
/** @returns {bigint} */
function acr_swim__swimIncarnationMax() {
  return 1152921504606846975n;
}

/** Maximum DEAD tombstones retained in the membership table (oldest retired first). */
/** @returns {bigint} */
function acr_swim__swimDeadCap() {
  return 256n;
}

/** Maximum outstanding ping-req relays a helper tracks; further requests are dropped. */
/** @returns {bigint} */
function acr_swim__swimRelayCap() {
  return 64n;
}

/** DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow. */
/** @param {AcrSwim__SwimConfig} cfg @returns {bigint} */
function acr_swim__swimDeadRetentionNs(cfg) {
  const ms0 = acr_swim__swimconfigSuspectTimeoutMs(cfg);
  const ms = ((ms0 <= 0n) ? 0n : ((ms0 > 2882303761n) ? 2882303761n : ms0));
  return al_wrap((al_wrap((20n * ms)) * 1000000n));
}

/** Return default SWIM protocol timings suitable for local and emulated clusters. */
/** @returns {AcrSwim__SwimConfig} */
function acr_swim__swimDefaultConfig() {
  return acr_swim__makeSwimconfig(40n, 60n, 80n, 300n, 3n, 3n);
}

/** Construct an idle SwimProbe sentinel. */
// local
/** @returns {AcrSwim__SwimProbe} */
function acr_swim__idleProbe() {
  return acr_swim__makeSwimprobe(sym("idle"), 0n, "", null, 0n);
}

/** Emit one SwimState construction, copying all fields not explicitly replaced by an update. */
// macro
function acr_swim__swimCopyState(st, ...updates) {
  const fieldValue = ((self, field, xs) => {
    if ((xs === null)) {
      return tail(field);
    } else if (al_eq(head(field), head(head(xs)))) {
      return head(tail(head(xs)));
    } else {
      return self(self, field, tail(xs));
    }
  });
  const fields = ((self, xs, acc) => {
    if ((xs === null)) {
      return reverse(acc);
    } else {
      return self(self, tail(xs), cons(fieldValue(fieldValue, head(xs), updates), acc));
    }
  });
  return [sym("make-swimstate"), ...(fields(fields, [[sym("id"), sym("swimstate-id"), st], [sym("me"), sym("swimstate-me"), st], [sym("cfg"), sym("swimstate-cfg"), st], [sym("incarnation"), sym("swimstate-incarnation"), st], [sym("members"), sym("swimstate-members"), st], [sym("crdts"), sym("swimstate-crdts"), st], [sym("probe"), sym("swimstate-probe"), st], [sym("next-seq"), sym("swimstate-next-seq"), st], [sym("next-probe-ns"), sym("swimstate-next-probe-ns"), st], [sym("rng"), sym("swimstate-rng"), st], [sym("relays"), sym("swimstate-relays"), st], [sym("next-tick-ns"), sym("swimstate-next-tick-ns"), st], [sym("probe-cursor"), sym("swimstate-probe-cursor"), st]], null))];
}

/** Replace the membership map without changing other state. */
// local
/** @param {AcrSwim__SwimState} st @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @returns {AcrSwim__SwimState} */
function acr_swim__withMembers(st, m) {
  return acr_swim__swimCopyState(st, members(m));
}

/** Commit the new incarnation and membership map together during self-refutation. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} inc @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @returns {AcrSwim__SwimState} */
function acr_swim__withIncMembers(st, inc, m) {
  return acr_swim__swimCopyState(st, incarnation(inc), members(m));
}

/** Replace the local CRDT map after a gossip merge or update. */
// local
/** @param {AcrSwim__SwimState} st @param {ReadonlyMap<string, crdt.Crdtval>} cm @returns {AcrSwim__SwimState} */
function acr_swim__withCrdts(st, cm) {
  return acr_swim__swimCopyState(st, crdts(cm));
}

/** Replace the outstanding probe record. */
// local
/** @param {AcrSwim__SwimState} st @param {AcrSwim__SwimProbe} pr @returns {AcrSwim__SwimState} */
function acr_swim__withProbe(st, pr) {
  return acr_swim__swimCopyState(st, probe(pr));
}

/** Advance the stored PRNG state. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} rng @returns {AcrSwim__SwimState} */
function acr_swim__withRng(st, rng) {
  return acr_swim__swimCopyState(st, rng(rng));
}

/** Replace the outstanding ping-req relays. */
// local
/** @param {AcrSwim__SwimState} st @param {readonly AcrSwim__SwimRelay[]} rs @returns {AcrSwim__SwimState} */
function acr_swim__withRelays(st, rs) {
  return acr_swim__swimCopyState(st, relays(rs));
}

/** Record the probe, next sequence and deadline, and PRNG state for a new round. */
// local
/** @param {AcrSwim__SwimState} st @param {AcrSwim__SwimProbe} pr @param {bigint} seq @param {bigint} nextP @param {bigint} rng @returns {AcrSwim__SwimState} */
function acr_swim__withProbeRound(st, pr, seq, nextP, rng) {
  return acr_swim__swimCopyState(st, probe(pr), nextSeq(seq), nextProbeNs(nextP), rng(rng));
}

/** Advance the round-robin probe cursor to the last probed member. */
// local
/** @param {AcrSwim__SwimState} st @param {string} c @returns {AcrSwim__SwimState} */
function acr_swim__withCursor(st, c) {
  return acr_swim__swimCopyState(st, probeCursor(c));
}

/** Set the monotonic deadline for the next tick. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} tNs @returns {AcrSwim__SwimState} */
function acr_swim__withNextTick(st, tNs) {
  return acr_swim__swimCopyState(st, nextTickNs(tNs));
}

/**
 * Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
 * since the low bits of a power-of-two LCG have tiny periods).
 */
// local
/** @param {bigint} seed @returns {bigint} */
function acr_swim__nextRng(seed) {
  return (al_wrap((al_wrap((seed * 1103515245n)) + 12345n)) & 2147483647n);
}

/** Compute an initial non-zero PRNG seed from node id bytes. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function acr_swim__hashStrLoop(s, i, n, acc) {
  if ((i >= n)) {
    if ((acc === 0n)) {
      return 1n;
    } else {
      return acc;
    }
  } else {
    return acr_swim__hashStrLoop(s, al_wrap((i + 1n)), n, (al_wrap((al_wrap((acc * 33n)) + al_at(s, i))) & 2147483647n));
  }
}

/** Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored). */
// local
/** @param {string} st @returns {(AcrSwim__SwimStatus | null)} */
function acr_swim__rumorStatus(st) {
  switch (st) {
    case sym("alive"):
    {
      return sym("alive");
    }
    case sym("suspect"):
    {
      return sym("suspect");
    }
    case sym("dead"):
    {
      return sym("dead");
    }
    default:
    {
      return null;
    }
  }
}

/** Precedence rank of a member status (alive < suspect < dead) for equal-incarnation merges. */
// local
/** @param {AcrSwim__SwimStatus} st @returns {bigint} */
function acr_swim__statusRank(st) {
  switch (st) {
    case sym("alive"):
    {
      return 0n;
    }
    case sym("suspect"):
    {
      return 1n;
    }
    case sym("dead"):
    {
      return 2n;
    }
    default: {
      return null;
    }
  }
}

/** Convert non-negative milliseconds to nanoseconds, clamped against 61-bit fixnum overflow. */
// local
/** @param {bigint} ms @returns {bigint} */
function acr_swim__msToNs(ms) {
  if ((ms <= 0n)) {
    return 0n;
  } else if ((ms > 57646075230n)) {
    return 57646075230000000n;
  } else {
    return al_wrap((ms * 1000000n));
  }
}

/** Return the minimum of two fixnums. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_swim__fxMin(a, b) {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Collect all SwimMember records from map m over keys ks. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {readonly AcrSwim__SwimMember[]} acc @returns {readonly AcrSwim__SwimMember[]} */
function acr_swim__collectMembersLoop(ks, m, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return acr_swim__collectMembersLoop(tail(ks), m, cons((m.get(head(ks)) ?? null), acc));
  }
}

/** Collect ids of all members currently in 'alive status. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {readonly string[]} acc @returns {readonly string[]} */
function acr_swim__collectAliveIdsLoop(ks, m, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const mb = (m.get(head(ks)) ?? null);
    return acr_swim__collectAliveIdsLoop(tail(ks), m, (
      al_eq(acr_swim__swimmemberStatus(mb), sym("alive"))
        ? cons(acr_swim__swimmemberId(mb), acc)
        : acc
    ));
  }
}

/** Build a rumor list snapshot from the current membership map. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {readonly AcrSwim__SwimRumor[]} acc @returns {readonly AcrSwim__SwimRumor[]} */
function acr_swim__buildRumorsLoop(ks, m, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const mb = (m.get(head(ks)) ?? null);
    return acr_swim__buildRumorsLoop(tail(ks), m, cons(
      acr_swim__makeSwimrumor(
        acr_swim__swimmemberId(mb),
        acr_swim__swimmemberNodePid(mb),
        acr_swim__swimmemberStatus(mb),
        acr_swim__swimmemberIncarnation(mb)
      ),
      acc
    ));
  }
}

/** Build full membership rumor snapshot for piggybacking. */
// local
/** @param {AcrSwim__SwimState} st @returns {readonly AcrSwim__SwimRumor[]} */
function acr_swim__stateRumors(st) {
  const m = acr_swim__swimstateMembers(st);
  return acr_swim__buildRumorsLoop(mapKeys(m), m, null);
}

/** Encode all local CRDT states into a wire map (key -> encoded string). */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, crdt.Crdtval>} cm @param {ReadonlyMap<string, string>} acc @returns {ReadonlyMap<string, string>} */
function acr_swim__encodeCrdtsLoop(ks, cm, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return acr_swim__encodeCrdtsLoop(tail(ks), cm, mapPut(acc, k, crdt.crdtEncode((cm.get(k) ?? null))));
  }
}

/** Produce wire-encoded snapshot of all CRDT keys on this node. */
// local
/** @param {AcrSwim__SwimState} st @returns {ReadonlyMap<string, string>} */
function acr_swim__stateCrdtWire(st) {
  const cm = acr_swim__swimstateCrdts(st);
  return acr_swim__encodeCrdtsLoop(mapKeys(cm), cm, new Map());
}

/** Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped). */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, string>} wire @param {ReadonlyMap<string, crdt.Crdtval>} cm @returns {ReadonlyMap<string, crdt.Crdtval>} */
function acr_swim__mergeCrdtWireLoop(ks, wire, cm) {
  if ((ks === null)) {
    return cm;
  } else {
    const k = head(ks);
    const dec = crdt.crdtDecode((wire.get(k) ?? null));
    if ((dec === null)) {
      return acr_swim__mergeCrdtWireLoop(tail(ks), wire, cm);
    } else {
      const nv = (cm.has(k) ? crdt.crdtMerge((cm.get(k) ?? null), dec) : dec);
      return acr_swim__mergeCrdtWireLoop(tail(ks), wire, mapPut(cm, k, nv));
    }
  }
}

/** Merge an incoming CRDT wire map into SwimState. */
// local
/** @param {AcrSwim__SwimState} st @param {ReadonlyMap<string, string>} wire @returns {AcrSwim__SwimState} */
function acr_swim__mergeCrdtWire(st, wire) {
  const ks = mapKeys(wire);
  if ((ks === null)) {
    return st;
  } else {
    return acr_swim__withCrdts(st, acr_swim__mergeCrdtWireLoop(ks, wire, acr_swim__swimstateCrdts(st)));
  }
}

/** Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {string} skip1 @param {string} skip2 @param {boolean} onlyAlive @param {readonly AcrSwim__SwimMember[]} acc @returns {readonly AcrSwim__SwimMember[]} */
function acr_swim__collectPeersLoop(ks, m, skip1, skip2, onlyAlive, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const mb = (m.get(k) ?? null);
    const st = acr_swim__swimmemberStatus(mb);
    const ok = (
      (!(al_equal(k, skip1)))
        ? (
          (!(al_equal(k, skip2)))
            ? (al_truthy(onlyAlive) ? al_eq(st, sym("alive")) : al_bool((!(al_eq(st, sym("dead"))))))
            : null
        )
        : null
    );
    return acr_swim__collectPeersLoop(tail(ks), m, skip1, skip2, onlyAlive, (al_truthy(ok) ? cons(mb, acc) : acc));
  }
}

/** Return the nth element of a non-empty SwimMember list (0-indexed). */
// local
/** @param {readonly AcrSwim__SwimMember[]} xs @param {bigint} idx @returns {AcrSwim__SwimMember} */
function acr_swim__nthMember(xs, idx) {
  if (((idx <= 0n) || (tail(xs) === null))) {
    return head(xs);
  } else {
    return acr_swim__nthMember(tail(xs), al_wrap((idx - 1n)));
  }
}

/** Remove the element at idx from a SwimMember list. */
// local
/** @param {readonly AcrSwim__SwimMember[]} xs @param {bigint} idx @param {readonly AcrSwim__SwimMember[]} acc @returns {readonly AcrSwim__SwimMember[]} */
function acr_swim__removeNthMember(xs, idx, acc) {
  if ((xs === null)) {
    return acc;
  } else if ((idx === 0n)) {
    if ((acc === null)) {
      return tail(xs);
    } else {
      return acr_swim__removeNthMember(tail(xs), -1n, acc);
    }
  } else {
    return acr_swim__removeNthMember(tail(xs), al_wrap((idx - 1n)), cons(head(xs), acc));
  }
}

/** Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng). */
// local
/** @param {readonly AcrSwim__SwimMember[]} pool @param {bigint} k @param {bigint} rng @param {readonly AcrSwim__SwimMember[]} acc @returns {[readonly AcrSwim__SwimMember[], bigint]} */
function acr_swim__pickKMembers(pool, k, rng, acc) {
  const plen = al_len(pool);
  if (((k <= 0n) || (plen === 0n))) {
    return cons(acc, rng);
  } else {
    const r1 = acr_swim__nextRng(rng);
    const idx = al_mod(al_wrap(al_div(r1, 65536n)), plen);
    const chosen = acr_swim__nthMember(pool, idx);
    const rest = acr_swim__removeNthMember(pool, idx, null);
    return acr_swim__pickKMembers(rest, al_wrap((k - 1n)), r1, cons(chosen, acc));
  }
}

/** Send a SwimMsg to each member in xs. */
// local
/** @param {readonly AcrSwim__SwimMember[]} xs @param {AcrSwim__SwimMsg} msg @caps !actors @returns {boolean} */
function acr_swim__sendToMembers(xs, msg) {
  if ((xs === null)) {
    return true;
  } else {
    send(acr_swim__swimmemberNodePid(head(xs)), msg);
    return acr_swim__sendToMembers(tail(xs), msg);
  }
}

/** Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng. */
// local
/** @param {AcrSwim__SwimState} st @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} wire @param {bigint} fanout @caps !actors @returns {bigint} */
function acr_swim__gossipToPeers(st, rumors, wire, fanout) {
  const peers = acr_swim__collectPeersLoop(mapKeys(acr_swim__swimstateMembers(st)), acr_swim__swimstateMembers(st), acr_swim__swimstateId(st), "", null, null);
  const picked = acr_swim__pickKMembers(peers, fanout, acr_swim__swimstateRng(st), null);
  acr_swim__sendToMembers(head(picked), AcrSwim__SwimGossip(rumors, wire));
  return tail(picked);
}

/** Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} rinc @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__refuteSelf(st, rinc) {
  const myId = acr_swim__swimstateId(st);
  const newInc = al_wrap((rinc + 1n));
  const selfMb = acr_swim__makeSwimmember(myId, acr_swim__swimstateMe(st), sym("alive"), newInc, 0n);
  const m2 = mapPut(acr_swim__swimstateMembers(st), myId, selfMb);
  const st2 = acr_swim__withIncMembers(st, newInc, m2);
  const refuteRumor = acr_swim__makeSwimrumor(myId, acr_swim__swimstateMe(st), sym("alive"), newInc);
  const rng2 = acr_swim__gossipToPeers(st2, [refuteRumor], acr_swim__stateCrdtWire(st2), al_wrap((1n + al_len(mapKeys(m2)))));
  return acr_swim__withRng(st2, rng2);
}

/**
 * Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
 * ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
 * record starts a fresh since-ns timer.
 */
// local
/** @param {AcrSwim__SwimState} st @param {AcrSwim__SwimRumor} r @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__applyRumor(st, r, now) {
  const rst = acr_swim__rumorStatus(acr_swim__swimrumorStatus(r));
  const rinc = acr_swim__swimrumorIncarnation(r);
  if (((rst === null) || (rinc < 0n) || (rinc > acr_swim__swimIncarnationMax()))) {
    return st;
  } else {
    return acr_swim__applyKnownRumor(st, r, rst, rinc, now);
  }
}

/** Merge a rumor whose status and incarnation were already validated by apply-rumor. */
// local
/** @param {AcrSwim__SwimState} st @param {AcrSwim__SwimRumor} r @param {AcrSwim__SwimStatus} rst @param {AcrSwim__SwimInc} rinc @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__applyKnownRumor(st, r, rst, rinc, now) {
  const myId = acr_swim__swimstateId(st);
  const rid = acr_swim__swimrumorId(r);
  const rpid = acr_swim__swimrumorNodePid(r);
  if (al_equal(rid, myId)) {
    if (((!(al_eq(rst, sym("alive")))) &&
      (rinc >= acr_swim__swimstateIncarnation(st)) &&
      (rinc < acr_swim__swimIncarnationMax()))) {
      return acr_swim__refuteSelf(st, rinc);
    } else {
      return st;
    }
  } else {
    const members = acr_swim__swimstateMembers(st);
    const since = (al_eq(rst, sym("alive")) ? 0n : now);
    if ((!members.has(rid))) {
      if (al_eq(rst, sym("dead"))) {
        return st;
      } else {
        return acr_swim__withMembers(st, mapPut(members, rid, acr_swim__makeSwimmember(rid, rpid, rst, rinc, since)));
      }
    } else {
      const cur = (members.get(rid) ?? null);
      const curInc = acr_swim__swimmemberIncarnation(cur);
      const wins = (
        al_bool((rinc > curInc)) ||
        (
          al_bool((rinc === curInc)) &&
          al_bool((acr_swim__statusRank(rst) > acr_swim__statusRank(acr_swim__swimmemberStatus(cur))))
        )
      );
      if (al_truthy(wins)) {
        return acr_swim__withMembers(st, mapPut(members, rid, acr_swim__makeSwimmember(rid, rpid, rst, rinc, since)));
      } else {
        return st;
      }
    }
  }
}

/** Apply a list of SwimRumors sequentially into SwimState. */
// local
/** @param {AcrSwim__SwimState} st @param {readonly AcrSwim__SwimRumor[]} rs @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__applyRumors(st, rs, now) {
  if ((rs === null)) {
    return st;
  } else {
    return acr_swim__applyRumors(acr_swim__applyRumor(st, head(rs), now), tail(rs), now);
  }
}

/** Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged. */
// local
/** @param {AcrSwim__SwimState} st @param {string} targetId @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__markSuspect(st, targetId, now) {
  const members = acr_swim__swimstateMembers(st);
  if ((!members.has(targetId))) {
    return st;
  } else {
    const cur = (members.get(targetId) ?? null);
    if ((!(al_eq(acr_swim__swimmemberStatus(cur), sym("alive"))))) {
      return st;
    } else {
      const inc = acr_swim__swimmemberIncarnation(cur);
      const tpid = acr_swim__swimmemberNodePid(cur);
      const st2 = acr_swim__withMembers(st, mapPut(members, targetId, acr_swim__makeSwimmember(targetId, tpid, sym("suspect"), inc, now)));
      const rumor = acr_swim__makeSwimrumor(targetId, tpid, sym("suspect"), inc);
      const rng2 = acr_swim__gossipToPeers(st2, [rumor], acr_swim__stateCrdtWire(st2), acr_swim__swimconfigGossipFanout(acr_swim__swimstateCfg(st2)));
      return acr_swim__withRng(st2, rng2);
    }
  }
}

/** Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {string} myId @param {bigint} now @param {bigint} susTmoNs @param {readonly AcrSwim__SwimRumor[]} promoted @returns {[ReadonlyMap<string, AcrSwim__SwimMember>, readonly AcrSwim__SwimRumor[]]} */
function acr_swim__promoteSuspectsLoop(ks, m, myId, now, susTmoNs, promoted) {
  if ((ks === null)) {
    return cons(m, promoted);
  } else {
    const k = head(ks);
    const mb = (m.get(k) ?? null);
    if (((!(al_equal(k, myId))) &&
      al_eq(acr_swim__swimmemberStatus(mb), sym("suspect")) &&
      (al_wrap((now - acr_swim__swimmemberSinceNs(mb))) >= susTmoNs))) {
      const mb2 = acr_swim__makeSwimmember(
        k,
        acr_swim__swimmemberNodePid(mb),
        sym("dead"),
        acr_swim__swimmemberIncarnation(mb),
        now
      );
      const r = acr_swim__makeSwimrumor(
        k,
        acr_swim__swimmemberNodePid(mb),
        sym("dead"),
        acr_swim__swimmemberIncarnation(mb)
      );
      return acr_swim__promoteSuspectsLoop(tail(ks), mapPut(m, k, mb2), myId, now, susTmoNs, cons(r, promoted));
    } else {
      return acr_swim__promoteSuspectsLoop(tail(ks), m, myId, now, susTmoNs, promoted);
    }
  }
}

/** Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__checkSuspectTimeouts(st, now) {
  const susNs = acr_swim__msToNs(acr_swim__swimconfigSuspectTimeoutMs(acr_swim__swimstateCfg(st)));
  const m = acr_swim__swimstateMembers(st);
  const res = acr_swim__promoteSuspectsLoop(mapKeys(m), m, acr_swim__swimstateId(st), now, susNs, null);
  const deadRs = tail(res);
  if ((deadRs === null)) {
    return st;
  } else {
    const st2 = acr_swim__withMembers(st, head(res));
    const rng2 = acr_swim__gossipToPeers(st2, deadRs, acr_swim__stateCrdtWire(st2), acr_swim__swimconfigGossipFanout(acr_swim__swimstateCfg(st2)));
    return acr_swim__withRng(st2, rng2);
  }
}

/** Remove DEAD records (other than self) that have been dead for at least retention-ns. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {string} myId @param {bigint} now @param {bigint} retentionNs @returns {ReadonlyMap<string, AcrSwim__SwimMember>} */
function acr_swim__dropExpiredDead(ks, m, myId, now, retentionNs) {
  if ((ks === null)) {
    return m;
  } else {
    const k = head(ks);
    const mb = (m.get(k) ?? null);
    return acr_swim__dropExpiredDead(tail(ks), (
      ((!(al_equal(k, myId))) &&
        al_eq(acr_swim__swimmemberStatus(mb), sym("dead")) &&
        (al_wrap((now - acr_swim__swimmemberSinceNs(mb))) >= retentionNs))
        ? mapDel(m, k)
        : m
    ), myId, now, retentionNs);
  }
}

/** Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id). */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @param {bigint} cnt @param {string} bestId @param {bigint} bestNs @returns {[bigint, string]} */
function acr_swim__oldestDeadLoop(ks, m, cnt, bestId, bestNs) {
  if ((ks === null)) {
    return cons(cnt, bestId);
  } else {
    const mb = (m.get(head(ks)) ?? null);
    if (al_eq(acr_swim__swimmemberStatus(mb), sym("dead"))) {
      if (((cnt === 0n) || (acr_swim__swimmemberSinceNs(mb) < bestNs))) {
        return acr_swim__oldestDeadLoop(tail(ks), m, al_wrap((cnt + 1n)), head(ks), acr_swim__swimmemberSinceNs(mb));
      } else {
        return acr_swim__oldestDeadLoop(tail(ks), m, al_wrap((cnt + 1n)), bestId, bestNs);
      }
    } else {
      return acr_swim__oldestDeadLoop(tail(ks), m, cnt, bestId, bestNs);
    }
  }
}

/** Retire the oldest DEAD records until at most swim-dead-cap tombstones remain. */
// local
/** @param {ReadonlyMap<string, AcrSwim__SwimMember>} m @returns {ReadonlyMap<string, AcrSwim__SwimMember>} */
function acr_swim__capDead(m) {
  const r = acr_swim__oldestDeadLoop(mapKeys(m), m, 0n, "", 0n);
  if ((head(r) <= acr_swim__swimDeadCap())) {
    return m;
  } else {
    return acr_swim__capDead(mapDel(m, tail(r)));
  }
}

/** Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} now @returns {AcrSwim__SwimState} */
function acr_swim__retireDead(st, now) {
  const m = acr_swim__swimstateMembers(st);
  const m2 = acr_swim__capDead(acr_swim__dropExpiredDead(mapKeys(m), m, acr_swim__swimstateId(st), now, acr_swim__swimDeadRetentionNs(acr_swim__swimstateCfg(st))));
  if ((al_len(mapKeys(m2)) === al_len(mapKeys(m)))) {
    return st;
  } else {
    return acr_swim__withMembers(st, m2);
  }
}

/** Keep only relays whose deadline has not passed. */
// local
/** @param {readonly AcrSwim__SwimRelay[]} rs @param {bigint} now @param {readonly AcrSwim__SwimRelay[]} acc @returns {readonly AcrSwim__SwimRelay[]} */
function acr_swim__liveRelays(rs, now, acc) {
  if ((rs === null)) {
    return acc;
  } else if ((now < acr_swim__swimrelayDeadlineNs(head(rs)))) {
    return acr_swim__liveRelays(tail(rs), now, cons(head(rs), acc));
  } else {
    return acr_swim__liveRelays(tail(rs), now, acc);
  }
}

/** Drop expired ping-req relays. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} now @returns {AcrSwim__SwimState} */
function acr_swim__expireRelays(st, now) {
  if ((acr_swim__swimstateRelays(st) === null)) {
    return st;
  } else {
    return acr_swim__withRelays(st, acr_swim__liveRelays(acr_swim__swimstateRelays(st), now, null));
  }
}

/** Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1). */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_swim__nsAdd(a, b) {
  const mx = acr_swim__swimIncarnationMax();
  if ((b <= 0n)) {
    return a;
  } else if ((a >= al_wrap((mx - b)))) {
    return mx;
  } else {
    return al_wrap((a + b));
  }
}

/** Overflow-safe non-negative nanosecond difference deadline - now saturated at 2^60 - 1 (0 when deadline <= now). */
// local
/** @param {bigint} deadline @param {bigint} now @returns {bigint} */
function acr_swim__nsRem(deadline, now) {
  if ((deadline <= now)) {
    return 0n;
  } else if (((deadline >= 0n) && (now < 0n))) {
    const mx = acr_swim__swimIncarnationMax();
    const negNow = ((now === -1152921504606846976n) ? acr_swim__swimIncarnationMax() : al_wrap((0n - now)));
    if ((deadline >= al_wrap((mx - negNow)))) {
      return mx;
    } else {
      return al_wrap((deadline + negNow));
    }
  } else {
    return al_wrap((deadline - now));
  }
}

/**
 * Escalate an expired direct probe to ping-req via up to indirect-k alive helpers, or suspect the
 * target at once when no helper (or no target pid) is available.
 */
// local
/** @param {AcrSwim__SwimState} st @param {AcrSwim__SwimProbe} pr @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__escalateDirectProbe(st, pr, now) {
  const tid = acr_swim__swimprobeTargetId(pr);
  const tpid = acr_swim__swimprobeTargetPid(pr);
  const cfg = acr_swim__swimstateCfg(st);
  const helpers = acr_swim__collectPeersLoop(mapKeys(acr_swim__swimstateMembers(st)), acr_swim__swimstateMembers(st), acr_swim__swimstateId(st), tid, true, null);
  const picked = acr_swim__pickKMembers(helpers, acr_swim__swimconfigIndirectK(cfg), acr_swim__swimstateRng(st), null);
  const chosen = head(picked);
  if (((chosen === null) || (tpid === null))) {
    return acr_swim__withProbe(acr_swim__markSuspect(st, tid, now), acr_swim__idleProbe());
  } else {
    acr_swim__sendToMembers(chosen, AcrSwim__SwimPingReq(
      acr_swim__swimprobeSeq(pr),
      tid,
      tpid,
      acr_swim__swimstateMe(st),
      acr_swim__stateRumors(st)
    ));
    return acr_swim__withRng(acr_swim__withProbe(st, acr_swim__makeSwimprobe(
      sym("indirect"),
      acr_swim__swimprobeSeq(pr),
      tid,
      tpid,
      acr_swim__nsAdd(now, acr_swim__msToNs(acr_swim__swimconfigIndirectTimeoutMs(cfg)))
    )), tail(picked));
  }
}

/**
 * Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
 * target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
 */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__checkProbeTimeout(st, now) {
  const pr = acr_swim__swimstateProbe(st);
  const pending = al_bool((now < acr_swim__swimprobeDeadlineNs(pr)));
  switch (acr_swim__swimprobePhase(pr)) {
    case sym("idle"):
    {
      return st;
    }
    case sym("direct"):
    {
      if (al_truthy(pending)) {
        return st;
      } else {
        return acr_swim__escalateDirectProbe(st, pr, now);
      }
    }
    case sym("indirect"):
    {
      if (al_truthy(pending)) {
        return st;
      } else {
        return acr_swim__withProbe(acr_swim__markSuspect(st, acr_swim__swimprobeTargetId(pr), now), acr_swim__idleProbe());
      }
    }
    default: {
      return null;
    }
  }
}

/** Compare two strings bytewise starting at index i; returns t iff a < b. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} la @param {bigint} lb @returns {boolean} */
function acr_swim__strLtAt(a, b, i, la, lb) {
  if (((i === la) && (i === lb))) {
    return null;
  } else if ((i === la)) {
    return true;
  } else if ((i === lb)) {
    return null;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return acr_swim__strLtAt(a, b, al_wrap((i + 1n)), la, lb);
  }
}

/** Strict lexicographic bytewise less-than on strings. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_swim__strLt(a, b) {
  return acr_swim__strLtAt(a, b, 0n, al_len(a), al_len(b));
}

/**
 * Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
 * so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
 */
// local
/** @param {readonly AcrSwim__SwimMember[]} ms @param {string} cursor @param {string} succ @param {boolean} hasSucc @param {string} least @returns {string} */
function acr_swim__rrPick(ms, cursor, succ, hasSucc, least) {
  if ((ms === null)) {
    if (al_truthy(hasSucc)) {
      return succ;
    } else {
      return least;
    }
  } else {
    const id = acr_swim__swimmemberId(head(ms));
    if ((al_truthy(acr_swim__strLt(cursor, id)) &&
      ((!al_truthy(hasSucc)) || al_truthy(acr_swim__strLt(id, succ))))) {
      return acr_swim__rrPick(tail(ms), cursor, id, true, (al_truthy(acr_swim__strLt(id, least)) ? id : least));
    } else {
      return acr_swim__rrPick(tail(ms), cursor, succ, hasSucc, (al_truthy(acr_swim__strLt(id, least)) ? id : least));
    }
  }
}

/** Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__maybeStartProbe(st, now) {
  const pr = acr_swim__swimstateProbe(st);
  const cfg = acr_swim__swimstateCfg(st);
  if (((!(al_eq(acr_swim__swimprobePhase(pr), sym("idle")))) ||
    (now < acr_swim__swimstateNextProbeNs(st)))) {
    return st;
  } else {
    const nextP = acr_swim__nsAdd(now, acr_swim__msToNs(acr_swim__swimconfigPeriodMs(cfg)));
    const members = acr_swim__swimstateMembers(st);
    const peers = acr_swim__collectPeersLoop(mapKeys(members), members, acr_swim__swimstateId(st), "", null, null);
    if ((peers === null)) {
      return acr_swim__withProbeRound(st, pr, acr_swim__swimstateNextSeq(st), nextP, acr_swim__swimstateRng(st));
    } else {
      const tid = acr_swim__rrPick(peers, acr_swim__swimstateProbeCursor(st), "", null, acr_swim__swimmemberId(head(peers)));
      const tpid = acr_swim__swimmemberNodePid((members.get(tid) ?? null));
      const seq = acr_swim__swimstateNextSeq(st);
      const rumors = acr_swim__stateRumors(st);
      const wire = acr_swim__stateCrdtWire(st);
      const _ = send(
        tpid,
        AcrSwim__SwimPing(seq, acr_swim__swimstateId(st), acr_swim__swimstateMe(st), rumors, wire)
      );
      const st1 = acr_swim__withProbeRound(acr_swim__withCursor(st, tid), acr_swim__makeSwimprobe(
        sym("direct"),
        seq,
        tid,
        tpid,
        acr_swim__nsAdd(now, acr_swim__msToNs(acr_swim__swimconfigAckTimeoutMs(cfg)))
      ), ((seq >= acr_swim__swimIncarnationMax()) ? 1n : al_wrap((seq + 1n))), nextP, acr_swim__swimstateRng(st));
      const rng2 = acr_swim__gossipToPeers(st1, rumors, wire, acr_swim__swimconfigGossipFanout(cfg));
      return acr_swim__withRng(st1, rng2);
    }
  }
}

/** Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms]. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} now @returns {bigint} */
function acr_swim__nextWaitMs(st, now) {
  const cfg = acr_swim__swimstateCfg(st);
  const cap = acr_swim__swimconfigPeriodMs(cfg);
  const dProbe = acr_swim__nsRem(acr_swim__swimstateNextProbeNs(st), now);
  const pr = acr_swim__swimstateProbe(st);
  const dNs = (
    al_eq(acr_swim__swimprobePhase(pr), sym("idle"))
      ? dProbe
      : acr_swim__fxMin(dProbe, acr_swim__nsRem(acr_swim__swimprobeDeadlineNs(pr), now))
  );
  const ms = al_wrap(al_div(dNs, 1000000n));
  if ((ms <= 5n)) {
    return 5n;
  } else if ((ms > cap)) {
    return cap;
  } else {
    return ms;
  }
}

/**
 * Run one protocol tick at monotonic time now: promote suspects, retire DEAD records, expire relays,
 * check probe deadlines, start the next probe, and schedule the next tick deadline.
 */
/** @param {AcrSwim__SwimState} st @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__swimStateTick(st, now) {
  const st1 = acr_swim__checkSuspectTimeouts(st, now);
  const st2 = acr_swim__retireDead(st1, now);
  const st3 = acr_swim__expireRelays(st2, now);
  const st4 = acr_swim__checkProbeTimeout(st3, now);
  const st5 = acr_swim__maybeStartProbe(st4, now);
  return acr_swim__withNextTick(st5, acr_swim__nsAdd(now, acr_swim__msToNs(acr_swim__nextWaitMs(st5, now))));
}

/** Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns. */
// local
/** @param {bigint} deadlineNs @param {bigint} now @returns {bigint} */
function acr_swim__waitUntilMs(deadlineNs, now) {
  const d = acr_swim__nsRem(deadlineNs, now);
  if ((d <= 0n)) {
    return 0n;
  } else {
    const q = al_wrap(al_div(d, 1000000n));
    if ((al_mod(d, 1000000n) === 0n)) {
      return q;
    } else {
      return al_wrap((q + 1n));
    }
  }
}

/** Handle a direct SwimPing: merge piggybacked state and reply with an ACK carrying our snapshot. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} seq @param {string} fromId @param {AcrSwim__SwimPid} fromPid @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} wire @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__onPing(st, seq, fromId, fromPid, rumors, wire, now) {
  const st1 = acr_swim__applyRumors(st, rumors, now);
  const st2 = acr_swim__applyRumor(st1, acr_swim__makeSwimrumor(fromId, fromPid, sym("alive"), 0n), now);
  const st3 = acr_swim__mergeCrdtWire(st2, wire);
  send(
    fromPid,
    AcrSwim__SwimAck(
      seq,
      acr_swim__swimstateId(st3),
      acr_swim__swimstateMe(st3),
      acr_swim__stateRumors(st3),
      acr_swim__stateCrdtWire(st3)
    )
  );
  return st3;
}

/** Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} seq @param {string} fromId @param {AcrSwim__SwimPid} fromPid @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} wire @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__onAck(st, seq, fromId, fromPid, rumors, wire, now) {
  const st1 = acr_swim__applyRumors(st, rumors, now);
  const st2 = acr_swim__applyRumor(st1, acr_swim__makeSwimrumor(fromId, fromPid, sym("alive"), 0n), now);
  const st3 = acr_swim__mergeCrdtWire(st2, wire);
  const pr = acr_swim__swimstateProbe(st3);
  if (((!(al_eq(acr_swim__swimprobePhase(pr), sym("idle")))) &&
    (acr_swim__swimprobeSeq(pr) === seq) &&
    al_equal(acr_swim__swimprobeTargetId(pr), fromId) &&
    al_equal(acr_swim__swimprobeTargetPid(pr), fromPid))) {
    return acr_swim__withProbe(st3, acr_swim__idleProbe());
  } else {
    return st3;
  }
}

/** Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} seq @param {string} targetId @param {AcrSwim__SwimPid} targetPid @param {AcrSwim__SwimPid} requester @param {readonly AcrSwim__SwimRumor[]} rumors @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__onPingReq(st, seq, targetId, targetPid, requester, rumors, now) {
  const st1 = acr_swim__applyRumors(st, rumors, now);
  if ((al_len(acr_swim__swimstateRelays(st1)) >= acr_swim__swimRelayCap())) {
    return st1;
  } else {
    const dl = acr_swim__nsAdd(now, acr_swim__msToNs(acr_swim__swimconfigIndirectTimeoutMs(acr_swim__swimstateCfg(st1))));
    send(targetPid, AcrSwim__SwimIndirectPing(seq, acr_swim__swimstateMe(st1), requester));
    return acr_swim__withRelays(st1, cons(
      acr_swim__makeSwimrelay(seq, targetId, targetPid, requester, dl),
      acr_swim__swimstateRelays(st1)
    ));
  }
}

/** Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester). */
// local
/** @param {AcrSwim__SwimRelay} r @param {bigint} seq @param {string} targetId @param {AcrSwim__SwimPid} targetPid @param {AcrSwim__SwimPid} requester @returns {boolean} */
function acr_swim__relayMatches(r, seq, targetId, targetPid, requester) {
  return (
    al_bool((acr_swim__swimrelaySeq(r) === seq)) &&
    (
      al_equal(acr_swim__swimrelayTargetId(r), targetId) &&
      (
        al_equal(acr_swim__swimrelayTargetPid(r), targetPid) &&
        al_equal(acr_swim__swimrelayRequester(r), requester)
      )
    )
  );
}

/** Reverse-append a relay list onto tail. */
// local
/** @param {readonly AcrSwim__SwimRelay[]} xs @param {readonly AcrSwim__SwimRelay[]} tail_2 @returns {readonly AcrSwim__SwimRelay[]} */
function acr_swim__revAppendRelays(xs, tail_2) {
  if ((xs === null)) {
    return tail_2;
  } else {
    return acr_swim__revAppendRelays(tail(xs), cons(head(xs), tail_2));
  }
}

/** Remove the first relay matching an indirect ACK, returning (found . remaining-relays). */
// local
/** @param {readonly AcrSwim__SwimRelay[]} rs @param {bigint} seq @param {string} targetId @param {AcrSwim__SwimPid} targetPid @param {AcrSwim__SwimPid} requester @param {readonly AcrSwim__SwimRelay[]} acc @returns {[boolean, readonly AcrSwim__SwimRelay[]]} */
function acr_swim__takeRelay(rs, seq, targetId, targetPid, requester, acc) {
  if ((rs === null)) {
    return cons(null, acc);
  } else if (al_truthy(acr_swim__relayMatches(head(rs), seq, targetId, targetPid, requester))) {
    return cons(true, acr_swim__revAppendRelays(acc, tail(rs)));
  } else {
    return acr_swim__takeRelay(tail(rs), seq, targetId, targetPid, requester, cons(head(rs), acc));
  }
}

/** Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay. */
// local
/** @param {AcrSwim__SwimState} st @param {bigint} seq @param {string} targetId @param {AcrSwim__SwimPid} targetPid @param {AcrSwim__SwimPid} requester @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__onIndirectAck(st, seq, targetId, targetPid, requester) {
  const r = acr_swim__takeRelay(acr_swim__swimstateRelays(st), seq, targetId, targetPid, requester, null);
  if ((!al_truthy(head(r)))) {
    return st;
  } else {
    const st1 = acr_swim__withRelays(st, tail(r));
    send(
      requester,
      AcrSwim__SwimAck(seq, targetId, targetPid, acr_swim__stateRumors(st1), acr_swim__stateCrdtWire(st1))
    );
    return st1;
  }
}

/** Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot. */
// local
/** @param {AcrSwim__SwimState} st @param {string} fromId @param {AcrSwim__SwimPid} fromPid @param {bigint} inc @param {readonly AcrSwim__SwimRumor[]} rumors @param {ReadonlyMap<string, string>} wire @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__onJoinHello(st, fromId, fromPid, inc, rumors, wire, now) {
  const st1 = acr_swim__applyRumors(st, rumors, now);
  const st2 = acr_swim__applyRumor(st1, acr_swim__makeSwimrumor(fromId, fromPid, sym("alive"), inc), now);
  const st3 = acr_swim__mergeCrdtWire(st2, wire);
  const allRumors = acr_swim__stateRumors(st3);
  const allWire = acr_swim__stateCrdtWire(st3);
  send(fromPid, AcrSwim__SwimGossip(allRumors, allWire));
  return acr_swim__withRng(st3, acr_swim__gossipToPeers(st3, allRumors, allWire, acr_swim__swimconfigGossipFanout(acr_swim__swimstateCfg(st3))));
}

/** Apply one peer protocol message to st at monotonic time now (control messages are ignored). */
/** @param {AcrSwim__SwimState} st @param {AcrSwim__SwimMsg} msg @param {bigint} now @caps !actors @returns {AcrSwim__SwimState} */
function acr_swim__swimStateHandle(st, msg, now) {
  const __xar_m = msg;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimPing")) {
    const seq = __xar_m.seq;
    const fromId = __xar_m.fromId;
    const fromPid = __xar_m.fromPid;
    const rumors = __xar_m.rumors;
    const wire = __xar_m.crdtWire;
    return acr_swim__onPing(st, seq, fromId, fromPid, rumors, wire, now);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimAck")) {
    const seq = __xar_m.seq;
    const fromId = __xar_m.fromId;
    const fromPid = __xar_m.fromPid;
    const rumors = __xar_m.rumors;
    const wire = __xar_m.crdtWire;
    return acr_swim__onAck(st, seq, fromId, fromPid, rumors, wire, now);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimPingReq")) {
    const seq = __xar_m.seq;
    const targetId = __xar_m.targetId;
    const targetPid = __xar_m.targetPid;
    const requester = __xar_m.requester;
    const rumors = __xar_m.rumors;
    return acr_swim__onPingReq(st, seq, targetId, targetPid, requester, rumors, now);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimIndirectPing")) {
    const seq = __xar_m.seq;
    const fromPid = __xar_m.fromPid;
    const requester = __xar_m.requester;
    send(
      fromPid,
      AcrSwim__SwimIndirectAck(seq, acr_swim__swimstateId(st), acr_swim__swimstateMe(st), requester)
    );
    return st;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimIndirectAck")) {
    const seq = __xar_m.seq;
    const targetId = __xar_m.targetId;
    const targetPid = __xar_m.targetPid;
    const requester = __xar_m.requester;
    return acr_swim__onIndirectAck(st, seq, targetId, targetPid, requester);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimGossip")) {
    const rumors = __xar_m.rumors;
    const wire = __xar_m.crdtWire;
    return acr_swim__mergeCrdtWire(acr_swim__applyRumors(st, rumors, now), wire);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimJoinHello")) {
    const fromId = __xar_m.fromId;
    const fromPid = __xar_m.fromPid;
    const inc = __xar_m.incarnation;
    const rumors = __xar_m.rumors;
    const wire = __xar_m.crdtWire;
    return acr_swim__onJoinHello(st, fromId, fromPid, inc, rumors, wire, now);
  }
  return st;
}

/** Create a fresh single-member SwimState for node id with handle me at monotonic time now. */
/** @param {string} id @param {AcrSwim__SwimPid} me @param {AcrSwim__SwimConfig} cfg @param {bigint} now @returns {AcrSwim__SwimState} */
function acr_swim__swimStateNew(id, me, cfg, now) {
  const p = acr_swim__nsAdd(now, acr_swim__msToNs(acr_swim__swimconfigPeriodMs(cfg)));
  return acr_swim__makeSwimstate(
    id,
    me,
    cfg,
    0n,
    mapPut(new Map(), id, acr_swim__makeSwimmember(id, me, sym("alive"), 0n, 0n)),
    new Map(),
    acr_swim__idleProbe(),
    1n,
    p,
    acr_swim__hashStrLoop(id, 0n, al_len(id), 5381n),
    null,
    p,
    ""
  );
}

/** Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st. */
/** @param {AcrSwim__SwimState} st @returns {readonly AcrSwim__SwimMember[]} */
function acr_swim__swimStateMembers(st) {
  const m = acr_swim__swimstateMembers(st);
  return acr_swim__collectMembersLoop(mapKeys(m), m, null);
}

/** Membership record for id in st, or nil when unknown or retired. */
/** @param {AcrSwim__SwimState} st @param {string} id @returns {(AcrSwim__SwimMember | null)} */
function acr_swim__swimStateMember(st, id) {
  const m = acr_swim__swimstateMembers(st);
  if (m.has(id)) {
    return (m.get(id) ?? null);
  } else {
    return null;
  }
}

/** Current self incarnation of st. */
/** @param {AcrSwim__SwimState} st @returns {bigint} */
function acr_swim__swimStateIncarnation(st) {
  return acr_swim__swimstateIncarnation(st);
}

/** Phase of the active probe in st ('idle, 'direct, or 'indirect). */
/** @param {AcrSwim__SwimState} st @returns {AcrSwim__SwimPhase} */
function acr_swim__swimStateProbePhase(st) {
  return acr_swim__swimprobePhase(acr_swim__swimstateProbe(st));
}

/** Target id of the active probe in st ("" when idle). */
/** @param {AcrSwim__SwimState} st @returns {string} */
function acr_swim__swimStateProbeTarget(st) {
  return acr_swim__swimprobeTargetId(acr_swim__swimstateProbe(st));
}

/** Sequence number of the active probe in st (0 when idle). */
/** @param {AcrSwim__SwimState} st @returns {bigint} */
function acr_swim__swimStateProbeSeq(st) {
  return acr_swim__swimprobeSeq(acr_swim__swimstateProbe(st));
}

/** Number of outstanding ping-req relays tracked by st. */
/** @param {AcrSwim__SwimState} st @returns {bigint} */
function acr_swim__swimStateRelayCount(st) {
  return al_len(acr_swim__swimstateRelays(st));
}

/** Monotonic deadline (ns) at which st's next protocol tick is due. */
/** @param {AcrSwim__SwimState} st @returns {bigint} */
function acr_swim__swimStateNextTickNs(st) {
  return acr_swim__swimstateNextTickNs(st);
}

/**
 * Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
 * the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
 */
// local
/** @param {AcrSwim__SwimState} st @caps (!io !actors) @returns {string} */
function acr_swim__swimLoop(st) {
  const now = sysTimeNs();
  const st0 = ((now >= acr_swim__swimstateNextTickNs(st)) ? acr_swim__swimStateTick(st, now) : st);
  const waitMs = acr_swim__waitUntilMs(acr_swim__swimstateNextTickNs(st0), now);
  const __xar_msg = recvTimeout(waitMs); // recv-match
  if (__xar_msg === null) {
    return acr_swim__swimLoop(st0);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimPing")) {
      const seq = __xar_m.seq;
      const fromId = __xar_m.fromId;
      const fromPid = __xar_m.fromPid;
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return acr_swim__swimLoop(acr_swim__onPing(st0, seq, fromId, fromPid, rumors, wire, sysTimeNs()));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimAck")) {
      const seq = __xar_m.seq;
      const fromId = __xar_m.fromId;
      const fromPid = __xar_m.fromPid;
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return acr_swim__swimLoop(acr_swim__onAck(st0, seq, fromId, fromPid, rumors, wire, sysTimeNs()));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimPingReq")) {
      const seq = __xar_m.seq;
      const targetId = __xar_m.targetId;
      const targetPid = __xar_m.targetPid;
      const requester = __xar_m.requester;
      const rumors = __xar_m.rumors;
      return acr_swim__swimLoop(acr_swim__onPingReq(st0, seq, targetId, targetPid, requester, rumors, sysTimeNs()));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimIndirectPing")) {
      const seq = __xar_m.seq;
      const fromPid = __xar_m.fromPid;
      const requester = __xar_m.requester;
      send(
        fromPid,
        AcrSwim__SwimIndirectAck(seq, acr_swim__swimstateId(st0), acr_swim__swimstateMe(st0), requester)
      );
      return acr_swim__swimLoop(st0);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimIndirectAck")) {
      const seq = __xar_m.seq;
      const targetId = __xar_m.targetId;
      const targetPid = __xar_m.targetPid;
      const requester = __xar_m.requester;
      return acr_swim__swimLoop(acr_swim__onIndirectAck(st0, seq, targetId, targetPid, requester));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimGossip")) {
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return acr_swim__swimLoop(acr_swim__mergeCrdtWire(acr_swim__applyRumors(st0, rumors, sysTimeNs()), wire));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimJoinReq")) {
      const seed = __xar_m.seed;
      const replyTo = __xar_m.replyTo;
      send(
        seed,
        AcrSwim__SwimJoinHello(
          acr_swim__swimstateId(st0),
          acr_swim__swimstateMe(st0),
          acr_swim__swimstateIncarnation(st0),
          acr_swim__stateRumors(st0),
          acr_swim__stateCrdtWire(st0)
        )
      );
      send(replyTo, AcrSwim__SwimOk(acr_swim__swimstateMe(st0)));
      return acr_swim__swimLoop(st0);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimJoinHello")) {
      const fromId = __xar_m.fromId;
      const fromPid = __xar_m.fromPid;
      const inc = __xar_m.incarnation;
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return acr_swim__swimLoop(acr_swim__onJoinHello(st0, fromId, fromPid, inc, rumors, wire, sysTimeNs()));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimMembersReq")) {
      const replyTo = __xar_m.replyTo;
      send(replyTo, AcrSwim__SwimMembersAns(acr_swim__swimstateMe(st0), acr_swim__swimStateMembers(st0)));
      return acr_swim__swimLoop(st0);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimAliveReq")) {
      const replyTo = __xar_m.replyTo;
      const m = acr_swim__swimstateMembers(st0);
      send(
        replyTo,
        AcrSwim__SwimAliveAns(
          acr_swim__swimstateMe(st0),
          acr_swim__collectAliveIdsLoop(mapKeys(m), m, null)
        )
      );
      return acr_swim__swimLoop(st0);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimUpdateCrdt")) {
      const key = __xar_m.key;
      const val = __xar_m.val;
      const replyTo = __xar_m.replyTo;
      const cm = acr_swim__swimstateCrdts(st0);
      if ((cm.has(key) && (!(al_truthy(crdt.crdtSameVariant((cm.get(key) ?? null), val)))))) {
        send(
          replyTo,
          AcrSwim__SwimRejected(acr_swim__swimstateMe(st0), "incompatible CRDT variant for key")
        );
        return acr_swim__swimLoop(st0);
      } else {
        const nv = (cm.has(key) ? crdt.crdtMerge((cm.get(key) ?? null), val) : val);
        const st1 = acr_swim__withCrdts(st0, mapPut(cm, key, nv));
        const rng2 = acr_swim__gossipToPeers(st1, acr_swim__stateRumors(st1), acr_swim__stateCrdtWire(st1), acr_swim__swimconfigGossipFanout(acr_swim__swimstateCfg(st1)));
        send(replyTo, AcrSwim__SwimOk(acr_swim__swimstateMe(st1)));
        return acr_swim__swimLoop(acr_swim__withRng(st1, rng2));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimGetCrdt")) {
      const key = __xar_m.key;
      const replyTo = __xar_m.replyTo;
      const cm = acr_swim__swimstateCrdts(st0);
      const v = (cm.has(key) ? (cm.get(key) ?? null) : null);
      send(replyTo, AcrSwim__SwimStateAns(acr_swim__swimstateMe(st0), v));
      return acr_swim__swimLoop(st0);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimInjectSuspect")) {
      const targetId = __xar_m.targetId;
      const inc = __xar_m.incarnation;
      const replyTo = __xar_m.replyTo;
      const m = acr_swim__swimstateMembers(st0);
      if (m.has(targetId)) {
        const tpid = acr_swim__swimmemberNodePid((m.get(targetId) ?? null));
        const rumor = acr_swim__makeSwimrumor(targetId, tpid, sym("suspect"), inc);
        const st1 = acr_swim__applyRumor(st0, rumor, sysTimeNs());
        const allPeers = acr_swim__collectPeersLoop(mapKeys(acr_swim__swimstateMembers(st1)), acr_swim__swimstateMembers(st1), acr_swim__swimstateId(st1), "", null, null);
        acr_swim__sendToMembers(allPeers, AcrSwim__SwimGossip([rumor], new Map()));
        send(replyTo, AcrSwim__SwimOk(acr_swim__swimstateMe(st1)));
        return acr_swim__swimLoop(st1);
      } else {
        send(replyTo, AcrSwim__SwimOk(acr_swim__swimstateMe(st0)));
        return acr_swim__swimLoop(st0);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimCrash")) {
      const replyTo = __xar_m.replyTo;
      send(replyTo, AcrSwim__SwimOk(acr_swim__swimstateMe(st0)));
      return sym("crashed");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStop")) {
      const replyTo = __xar_m.replyTo;
      send(replyTo, AcrSwim__SwimStopped(acr_swim__swimstateMe(st0)));
      return sym("stopped");
    }
    return null;
  }
}

/** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p). */
// local
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_swim____acr_rt_pid_alive(p) {
  const _s = self();
  if (al_eq(p, _s)) {
    return true;
  } else {
    return pidp(p);
  }
}

/** Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors). */
// local
/** @param {AcrSwim__SwimPid} node @param {bigint} slice @param {bigint} rem @caps !actors @returns {(AcrSwim__SwimReply | null)} */
function acr_swim__swimAwaitReply(node, slice, rem) {
  const w = ((rem < slice) ? rem : slice);
  const got = (() => {
    const __xar_msg = recvTimeout(w); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimOk")) {
        const from = __xar_m.from;
        if (al_equal(from, node)) {
          return AcrSwim__SwimOk(from);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimRejected")) {
        const from = __xar_m.from;
        const why = __xar_m.reason;
        if (al_equal(from, node)) {
          return AcrSwim__SwimRejected(from, why);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimMembersAns")) {
        const from = __xar_m.from;
        const ms = __xar_m.members;
        if (al_equal(from, node)) {
          return AcrSwim__SwimMembersAns(from, ms);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimAliveAns")) {
        const from = __xar_m.from;
        const ids = __xar_m.alive;
        if (al_equal(from, node)) {
          return AcrSwim__SwimAliveAns(from, ids);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStateAns")) {
        const from = __xar_m.from;
        const v = __xar_m.val;
        if (al_equal(from, node)) {
          return AcrSwim__SwimStateAns(from, v);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStopped")) {
        const from = __xar_m.from;
        if (al_equal(from, node)) {
          return AcrSwim__SwimStopped(from);
        }
      }
      return null;
    }
  })();
  if ((!(got === null))) {
    return got;
  } else if ((al_wrap((rem - w)) <= 0n)) {
    return null;
  } else if (al_truthy(acr_swim____acr_rt_pid_alive(node))) {
    return acr_swim__swimAwaitReply(node, ((slice < 250n) ? al_wrap((slice * 2n)) : 500n), al_wrap((rem - w)));
  } else {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimOk")) {
        const from = __xar_m.from;
        if (al_equal(from, node)) {
          return AcrSwim__SwimOk(from);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimRejected")) {
        const from = __xar_m.from;
        const why = __xar_m.reason;
        if (al_equal(from, node)) {
          return AcrSwim__SwimRejected(from, why);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimMembersAns")) {
        const from = __xar_m.from;
        const ms = __xar_m.members;
        if (al_equal(from, node)) {
          return AcrSwim__SwimMembersAns(from, ms);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimAliveAns")) {
        const from = __xar_m.from;
        const ids = __xar_m.alive;
        if (al_equal(from, node)) {
          return AcrSwim__SwimAliveAns(from, ids);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStateAns")) {
        const from = __xar_m.from;
        const v = __xar_m.val;
        if (al_equal(from, node)) {
          return AcrSwim__SwimStateAns(from, v);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStopped")) {
        const from = __xar_m.from;
        if (al_equal(from, node)) {
          return AcrSwim__SwimStopped(from);
        }
      }
      return null;
    }
  }
}

/** Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node). */
// local
/** @param {AcrSwim__SwimPid} node @param {AcrSwim__SwimMsg} msg @caps !actors @returns {(AcrSwim__SwimReply | null)} */
function acr_swim__swimRpc(node, msg) {
  if ((!al_truthy(acr_swim____acr_rt_pid_alive(node)))) {
    return null;
  } else {
    send(node, msg);
    return acr_swim__swimAwaitReply(node, 25n, 5000n);
  }
}

/** Start a new SWIM node actor with custom SwimConfig timings. */
/** @param {string} id @param {AcrSwim__SwimConfig} cfg @caps (!io !actors) @returns {AcrSwim__SwimPid} */
function acr_swim__swimStartOpts(id, cfg) {
  return spawn(
    (() => {
      return acr_swim__swimLoop(acr_swim__swimStateNew(id, self(), cfg, sysTimeNs()));
    }),
    null
  );
}

/** Start a new SWIM node actor using default protocol timings. */
/** @param {string} id @caps (!io !actors) @returns {AcrSwim__SwimPid} */
function acr_swim__swimStart(id) {
  return acr_swim__swimStartOpts(id, acr_swim__swimDefaultConfig());
}

/** Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement). */
/** @param {AcrSwim__SwimPid} node @param {AcrSwim__SwimPid} seed @caps !actors @returns {boolean} */
function acr_swim__swimJoin(node, seed) {
  const rep = acr_swim__swimRpc(node, AcrSwim__SwimJoinReq(seed, self()));
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimOk")) {
      return true;
    }
    return null;
  }
}

/** Query all known membership records (ALIVE, SUSPECT, DEAD) on node. */
/** @param {AcrSwim__SwimPid} node @caps !actors @returns {readonly AcrSwim__SwimMember[]} */
function acr_swim__swimMembers(node) {
  const rep = acr_swim__swimRpc(node, AcrSwim__SwimMembersReq(self()));
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimMembersAns")) {
      const ms = __xar_m.members;
      return ms;
    }
    return null;
  }
}

/** Query the ids of all members currently considered ALIVE by node. */
/** @param {AcrSwim__SwimPid} node @caps !actors @returns {readonly string[]} */
function acr_swim__swimAliveMembers(node) {
  const rep = acr_swim__swimRpc(node, AcrSwim__SwimAliveReq(self()));
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimAliveAns")) {
      const ids = __xar_m.alive;
      return ids;
    }
    return null;
  }
}

/**
 * Merge a local CRDT update under key on node and disseminate it; nil when the key already holds a
 * different CRDT variant (the update is rejected) or the node does not answer.
 */
/** @param {AcrSwim__SwimPid} node @param {string} key @param {crdt.Crdtval} val @caps !actors @returns {boolean} */
function acr_swim__swimGossipState(node, key, val) {
  const rep = acr_swim__swimRpc(node, AcrSwim__SwimUpdateCrdt(key, val, self()));
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimOk")) {
      return true;
    }
    return null;
  }
}

/** Retrieve the current merged CRDT value for key on node, or nil if absent. */
/** @param {AcrSwim__SwimPid} node @param {string} key @caps !actors @returns {(crdt.Crdtval | null)} */
function acr_swim__swimGetState(node, key) {
  const rep = acr_swim__swimRpc(node, AcrSwim__SwimGetCrdt(key, self()));
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStateAns")) {
      const v = __xar_m.val;
      return v;
    }
    return null;
  }
}

/** Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation. */
/** @param {AcrSwim__SwimPid} node @param {string} targetId @param {bigint} incarnation @caps !actors @returns {boolean} */
function acr_swim__swimInjectSuspect(node, targetId, incarnation) {
  const rep = acr_swim__swimRpc(node, AcrSwim__SwimInjectSuspect(targetId, incarnation, self()));
  if ((rep === null)) {
    return null;
  } else {
    const __xar_m = rep;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimOk")) {
      return true;
    }
    return null;
  }
}

/** Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice. */
/** @param {AcrSwim__SwimPid} node @caps !actors @returns {boolean} */
function acr_swim__swimCrashNode(node) {
  if ((!al_truthy(acr_swim____acr_rt_pid_alive(node)))) {
    return null;
  } else {
    const me = self();
    monitor(node);
    send(node, AcrSwim__SwimCrash(me));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimOk")) {
        const from = __xar_m.from;
        if (al_equal(from, node)) {
          {
            const __xar_msg_2 = recvTimeout(2000n); // recv-match
            if (__xar_msg_2 === null) {
              null;
            } else {
              const __xar_m_2 = __xar_msg_2[1];
              if (((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null)))) &&
                ((p) => al_equal(p, node))(head(tail(__xar_m_2))))) {
                const p = head(tail(__xar_m_2));
                true;
              }
            }
          }
          return true;
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, node)) {
          return null;
        }
      }
      return null;
    }
  }
}

/** Gracefully shut down a SWIM node actor, waiting for confirmation and its DOWN notice (zero stale mail). */
/** @param {AcrSwim__SwimPid} node @caps !actors @returns {boolean} */
function acr_swim__swimStop(node) {
  if ((!al_truthy(acr_swim____acr_rt_pid_alive(node)))) {
    return null;
  } else {
    const me = self();
    monitor(node);
    send(node, AcrSwim__SwimStop(me));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrSwim__SwimStopped")) {
        const from = __xar_m.from;
        if (al_equal(from, node)) {
          {
            const __xar_msg_2 = recvTimeout(2000n); // recv-match
            if (__xar_msg_2 === null) {
              null;
            } else {
              const __xar_m_2 = __xar_msg_2[1];
              if (((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null)))) &&
                ((p) => al_equal(p, node))(head(tail(__xar_m_2))))) {
                const p = head(tail(__xar_m_2));
                true;
              }
            }
          }
          return true;
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, node)) {
          return null;
        }
      }
      return null;
    }
  }
}

