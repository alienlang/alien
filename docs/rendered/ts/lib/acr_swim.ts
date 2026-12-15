// [Alien pure view (ts) | 91 fns, 8 structs | 32 effectful]
// effects: spawn=1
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as crdt from "./acr_crdt";

export namespace acr_swim {
  // export: swimconfig, swimmember, swimrumor, swimmsg, swimreply, swimpid, swimstate, swimstatus, swimphase, swimping, swimack, swimpingreq, swimindirectping, swimindirectack, swimgossip, swimjoinhello, make-swimconfig, make-swimrumor, swimmember-id, swimmember-node-pid, swimmember-status, swimmember-incarnation, swimmember-since-ns, swim-default-config, swim-start, swim-start-opts, swim-join, swim-members, swim-alive-members, swim-gossip-state, swim-get-state, swim-inject-suspect, swim-crash-node, swim-stop, swim-incarnation-max, swim-dead-cap, swim-relay-cap, swim-dead-retention-ns, swim-state-new, swim-state-handle, swim-state-tick, swim-state-members, swim-state-member, swim-state-incarnation, swim-state-probe-phase, swim-state-probe-target, swim-state-probe-seq, swim-state-relay-count, swim-state-next-tick-ns

  /** Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof. */
  export type SwimStatus = "alive" | "suspect" | "dead";

  /** Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK. */
  export type SwimPhase = "idle" | "direct" | "indirect";

  /** Positive protocol timing in milliseconds (a zero period or timeout would spin the detector). */
  export type SwimMs = bigint /* refine ms: (> ms 0) */;

  /** Non-negative peer count for indirect-probe helpers and gossip fanout. */
  export type SwimFanout = bigint /* refine k: (>= k 0) */;

  /** Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max). */
  export type SwimInc = bigint /* refine n: (and (>= n 0) (<= n 1152921504606846975)) */;

  /** Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts). */
  export interface SwimConfig {
    readonly periodMs: SwimMs;
    readonly ackTimeoutMs: SwimMs;
    readonly indirectTimeoutMs: SwimMs;
    readonly suspectTimeoutMs: SwimMs;
    readonly indirectK: SwimFanout;
    readonly gossipFanout: SwimFanout;
  }

  /** Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE). */
  export interface SwimMember {
    readonly id: string;
    readonly nodePid: Pid<SwimMsg>;
    readonly status: SwimStatus;
    readonly incarnation: SwimInc;
    readonly sinceNs: bigint;
  }

  /** Compact membership rumor piggybacked on SWIM protocol messages. */
  export interface SwimRumor {
    readonly id: string;
    readonly nodePid: Pid<SwimMsg>;
    readonly status: string;
    readonly incarnation: bigint;
  }

  /** Active failure-detector probe tracking for the current probe phase. */
  export interface SwimProbe {
    readonly phase: SwimPhase;
    readonly seq: bigint;
    readonly targetId: string;
    readonly targetPid: Pid<SwimMsg> | null;
    readonly deadlineNs: bigint;
  }

  /** Outstanding ping-req relay accepted by this node as an indirect-probe helper. */
  export interface SwimRelay {
    readonly seq: bigint;
    readonly targetId: string;
    readonly targetPid: Pid<SwimMsg>;
    readonly requester: Pid<SwimMsg>;
    readonly deadlineNs: bigint;
  }

  /** Synchronous replies sent by a SWIM node actor back to API callers. */
  export type SwimReply = { tag: "SwimOk"; from: Pid<SwimMsg> } | { tag: "SwimRejected"; from: Pid<SwimMsg>; reason: string } | { tag: "SwimMembersAns"; from: Pid<SwimMsg>; members: readonly SwimMember[] } | { tag: "SwimAliveAns"; from: Pid<SwimMsg>; alive: readonly string[] } | { tag: "SwimStateAns"; from: Pid<SwimMsg>; val: crdt.Crdtval | null } | { tag: "SwimStopped"; from: Pid<SwimMsg> };
  export function SwimOk(from: Pid<SwimMsg>): SwimReply { return { tag: "SwimOk", from }; }
  export function SwimRejected(from: Pid<SwimMsg>, reason: string): SwimReply { return { tag: "SwimRejected", from, reason }; }
  export function SwimMembersAns(from: Pid<SwimMsg>, members: readonly SwimMember[]): SwimReply { return { tag: "SwimMembersAns", from, members }; }
  export function SwimAliveAns(from: Pid<SwimMsg>, alive: readonly string[]): SwimReply { return { tag: "SwimAliveAns", from, alive }; }
  export function SwimStateAns(from: Pid<SwimMsg>, val: crdt.Crdtval | null): SwimReply { return { tag: "SwimStateAns", from, val }; }
  export function SwimStopped(from: Pid<SwimMsg>): SwimReply { return { tag: "SwimStopped", from }; }

  /** Typed protocol and control messages handled by a SWIM node actor. */
  export type SwimMsg = { tag: "SwimPing"; seq: bigint; fromId: string; fromPid: Pid<SwimMsg>; rumors: readonly SwimRumor[]; crdtWire: ReadonlyMap<string, string> } | { tag: "SwimAck"; seq: bigint; fromId: string; fromPid: Pid<SwimMsg>; rumors: readonly SwimRumor[]; crdtWire: ReadonlyMap<string, string> } | { tag: "SwimPingReq"; seq: bigint; targetId: string; targetPid: Pid<SwimMsg>; requester: Pid<SwimMsg>; rumors: readonly SwimRumor[] } | { tag: "SwimIndirectPing"; seq: bigint; fromPid: Pid<SwimMsg>; requester: Pid<SwimMsg> } | { tag: "SwimIndirectAck"; seq: bigint; targetId: string; targetPid: Pid<SwimMsg>; requester: Pid<SwimMsg> } | { tag: "SwimGossip"; rumors: readonly SwimRumor[]; crdtWire: ReadonlyMap<string, string> } | { tag: "SwimJoinReq"; seed: Pid<SwimMsg>; replyTo: Pid<SwimReply> } | { tag: "SwimJoinHello"; fromId: string; fromPid: Pid<SwimMsg>; incarnation: bigint; rumors: readonly SwimRumor[]; crdtWire: ReadonlyMap<string, string> } | { tag: "SwimMembersReq"; replyTo: Pid<SwimReply> } | { tag: "SwimAliveReq"; replyTo: Pid<SwimReply> } | { tag: "SwimUpdateCrdt"; key: string; val: crdt.Crdtval; replyTo: Pid<SwimReply> } | { tag: "SwimGetCrdt"; key: string; replyTo: Pid<SwimReply> } | { tag: "SwimInjectSuspect"; targetId: string; incarnation: bigint; replyTo: Pid<SwimReply> } | { tag: "SwimCrash"; replyTo: Pid<SwimReply> } | { tag: "SwimStop"; replyTo: Pid<SwimReply> };
  export function SwimPing(seq: bigint, fromId: string, fromPid: Pid<SwimMsg>, rumors: readonly SwimRumor[], crdtWire: ReadonlyMap<string, string>): SwimMsg { return { tag: "SwimPing", seq, fromId, fromPid, rumors, crdtWire }; }
  export function SwimAck(seq: bigint, fromId: string, fromPid: Pid<SwimMsg>, rumors: readonly SwimRumor[], crdtWire: ReadonlyMap<string, string>): SwimMsg { return { tag: "SwimAck", seq, fromId, fromPid, rumors, crdtWire }; }
  export function SwimPingReq(seq: bigint, targetId: string, targetPid: Pid<SwimMsg>, requester: Pid<SwimMsg>, rumors: readonly SwimRumor[]): SwimMsg { return { tag: "SwimPingReq", seq, targetId, targetPid, requester, rumors }; }
  export function SwimIndirectPing(seq: bigint, fromPid: Pid<SwimMsg>, requester: Pid<SwimMsg>): SwimMsg { return { tag: "SwimIndirectPing", seq, fromPid, requester }; }
  export function SwimIndirectAck(seq: bigint, targetId: string, targetPid: Pid<SwimMsg>, requester: Pid<SwimMsg>): SwimMsg { return { tag: "SwimIndirectAck", seq, targetId, targetPid, requester }; }
  export function SwimGossip(rumors: readonly SwimRumor[], crdtWire: ReadonlyMap<string, string>): SwimMsg { return { tag: "SwimGossip", rumors, crdtWire }; }
  export function SwimJoinReq(seed: Pid<SwimMsg>, replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimJoinReq", seed, replyTo }; }
  export function SwimJoinHello(fromId: string, fromPid: Pid<SwimMsg>, incarnation: bigint, rumors: readonly SwimRumor[], crdtWire: ReadonlyMap<string, string>): SwimMsg { return { tag: "SwimJoinHello", fromId, fromPid, incarnation, rumors, crdtWire }; }
  export function SwimMembersReq(replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimMembersReq", replyTo }; }
  export function SwimAliveReq(replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimAliveReq", replyTo }; }
  export function SwimUpdateCrdt(key: string, val: crdt.Crdtval, replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimUpdateCrdt", key, val, replyTo }; }
  export function SwimGetCrdt(key: string, replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimGetCrdt", key, replyTo }; }
  export function SwimInjectSuspect(targetId: string, incarnation: bigint, replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimInjectSuspect", targetId, incarnation, replyTo }; }
  export function SwimCrash(replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimCrash", replyTo }; }
  export function SwimStop(replyTo: Pid<SwimReply>): SwimMsg { return { tag: "SwimStop", replyTo }; }

  /** Typed handle to a running SWIM node actor. */
  export type SwimPid = Pid<SwimMsg>;

  /** Full immutable state threaded through the tail-recursive SWIM actor loop. */
  export interface SwimState {
    readonly id: string;
    readonly me: SwimPid;
    readonly cfg: SwimConfig;
    readonly incarnation: bigint;
    readonly members: ReadonlyMap<string, SwimMember>;
    readonly crdts: ReadonlyMap<string, crdt.Crdtval>;
    readonly probe: SwimProbe;
    readonly nextSeq: bigint;
    readonly nextProbeNs: bigint;
    readonly rng: bigint;
    readonly relays: readonly SwimRelay[];
    readonly nextTickNs: bigint;
    readonly probeCursor: string;
  }

  /** Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped. */
  export function swimIncarnationMax(): bigint {
    return 1152921504606846975n;
  }

  /** Maximum DEAD tombstones retained in the membership table (oldest retired first). */
  export function swimDeadCap(): bigint {
    return 256n;
  }

  /** Maximum outstanding ping-req relays a helper tracks; further requests are dropped. */
  export function swimRelayCap(): bigint {
    return 64n;
  }

  /** DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow. */
  export function swimDeadRetentionNs(cfg: SwimConfig): bigint {
    const ms0 = swimconfigSuspectTimeoutMs(cfg);
    const ms = ((ms0 <= 0n) ? 0n : ((ms0 > 2882303761n) ? 2882303761n : ms0));
    return al_wrap((al_wrap((20n * ms)) * 1000000n));
  }

  /** Return default SWIM protocol timings suitable for local and emulated clusters. */
  export function swimDefaultConfig(): SwimConfig {
    return makeSwimconfig(40n, 60n, 80n, 300n, 3n, 3n);
  }

  /** Construct an idle SwimProbe sentinel. */
  // local
  function idleProbe(): SwimProbe {
    return makeSwimprobe(sym("idle"), 0n, "", null, 0n);
  }

  /** Emit one SwimState construction, copying all fields not explicitly replaced by an update. */
  // macro
  export function swimCopyState(st: unknown, ...updates: readonly unknown[]): unknown {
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
  function withMembers(st: SwimState, m: ReadonlyMap<string, SwimMember>): SwimState {
    return swimCopyState(st, members(m));
  }

  /** Commit the new incarnation and membership map together during self-refutation. */
  // local
  function withIncMembers(st: SwimState, inc: bigint, m: ReadonlyMap<string, SwimMember>): SwimState {
    return swimCopyState(st, incarnation(inc), members(m));
  }

  /** Replace the local CRDT map after a gossip merge or update. */
  // local
  function withCrdts(st: SwimState, cm: ReadonlyMap<string, crdt.Crdtval>): SwimState {
    return swimCopyState(st, crdts(cm));
  }

  /** Replace the outstanding probe record. */
  // local
  function withProbe(st: SwimState, pr: SwimProbe): SwimState {
    return swimCopyState(st, probe(pr));
  }

  /** Advance the stored PRNG state. */
  // local
  function withRng(st: SwimState, rng: bigint): SwimState {
    return swimCopyState(st, rng(rng));
  }

  /** Replace the outstanding ping-req relays. */
  // local
  function withRelays(st: SwimState, rs: readonly SwimRelay[]): SwimState {
    return swimCopyState(st, relays(rs));
  }

  /** Record the probe, next sequence and deadline, and PRNG state for a new round. */
  // local
  function withProbeRound(st: SwimState, pr: SwimProbe, seq: bigint, nextP: bigint, rng: bigint): SwimState {
    return swimCopyState(st, probe(pr), nextSeq(seq), nextProbeNs(nextP), rng(rng));
  }

  /** Advance the round-robin probe cursor to the last probed member. */
  // local
  function withCursor(st: SwimState, c: string): SwimState {
    return swimCopyState(st, probeCursor(c));
  }

  /** Set the monotonic deadline for the next tick. */
  // local
  function withNextTick(st: SwimState, tNs: bigint): SwimState {
    return swimCopyState(st, nextTickNs(tNs));
  }

  /**
   * Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
   * since the low bits of a power-of-two LCG have tiny periods).
   */
  // local
  function nextRng(seed: bigint): bigint {
    return (al_wrap((al_wrap((seed * 1103515245n)) + 12345n)) & 2147483647n);
  }

  /** Compute an initial non-zero PRNG seed from node id bytes. */
  // local
  function hashStrLoop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      if ((acc === 0n)) {
        return 1n;
      } else {
        return acc;
      }
    } else {
      return hashStrLoop(s, al_wrap((i + 1n)), n, (al_wrap((al_wrap((acc * 33n)) + al_at(s, i))) & 2147483647n));
    }
  }

  /** Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored). */
  // local
  function rumorStatus(st: string): SwimStatus | null {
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
  function statusRank(st: SwimStatus): bigint {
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
  function msToNs(ms: bigint): bigint {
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
  function fxMin(a: bigint, b: bigint): bigint {
    if ((a < b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Collect all SwimMember records from map m over keys ks. */
  // local
  function collectMembersLoop(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, acc: readonly SwimMember[]): readonly SwimMember[] {
    if ((ks === null)) {
      return acc;
    } else {
      return collectMembersLoop(tail(ks), m, cons((m.get(head(ks)) ?? null), acc));
    }
  }

  /** Collect ids of all members currently in 'alive status. */
  // local
  function collectAliveIdsLoop(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, acc: readonly string[]): readonly string[] {
    if ((ks === null)) {
      return acc;
    } else {
      const mb = (m.get(head(ks)) ?? null);
      return collectAliveIdsLoop(tail(ks), m, (al_eq(swimmemberStatus(mb), sym("alive")) ? cons(swimmemberId(mb), acc) : acc));
    }
  }

  /** Build a rumor list snapshot from the current membership map. */
  // local
  function buildRumorsLoop(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, acc: readonly SwimRumor[]): readonly SwimRumor[] {
    if ((ks === null)) {
      return acc;
    } else {
      const mb = (m.get(head(ks)) ?? null);
      return buildRumorsLoop(tail(ks), m, cons(
        makeSwimrumor(
          swimmemberId(mb),
          swimmemberNodePid(mb),
          swimmemberStatus(mb),
          swimmemberIncarnation(mb)
        ),
        acc
      ));
    }
  }

  /** Build full membership rumor snapshot for piggybacking. */
  // local
  function stateRumors(st: SwimState): readonly SwimRumor[] {
    const m = swimstateMembers(st);
    return buildRumorsLoop(mapKeys(m), m, null);
  }

  /** Encode all local CRDT states into a wire map (key -> encoded string). */
  // local
  function encodeCrdtsLoop(ks: readonly string[], cm: ReadonlyMap<string, crdt.Crdtval>, acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    if ((ks === null)) {
      return acc;
    } else {
      const k = head(ks);
      return encodeCrdtsLoop(tail(ks), cm, mapPut(acc, k, crdt.crdtEncode((cm.get(k) ?? null))));
    }
  }

  /** Produce wire-encoded snapshot of all CRDT keys on this node. */
  // local
  function stateCrdtWire(st: SwimState): ReadonlyMap<string, string> {
    const cm = swimstateCrdts(st);
    return encodeCrdtsLoop(mapKeys(cm), cm, new Map());
  }

  /** Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped). */
  // local
  function mergeCrdtWireLoop(ks: readonly string[], wire: ReadonlyMap<string, string>, cm: ReadonlyMap<string, crdt.Crdtval>): ReadonlyMap<string, crdt.Crdtval> {
    if ((ks === null)) {
      return cm;
    } else {
      const k = head(ks);
      const dec = crdt.crdtDecode((wire.get(k) ?? null));
      if ((dec === null)) {
        return mergeCrdtWireLoop(tail(ks), wire, cm);
      } else {
        const nv = (cm.has(k) ? crdt.crdtMerge((cm.get(k) ?? null), dec) : dec);
        return mergeCrdtWireLoop(tail(ks), wire, mapPut(cm, k, nv));
      }
    }
  }

  /** Merge an incoming CRDT wire map into SwimState. */
  // local
  function mergeCrdtWire(st: SwimState, wire: ReadonlyMap<string, string>): SwimState {
    const ks = mapKeys(wire);
    if ((ks === null)) {
      return st;
    } else {
      return withCrdts(st, mergeCrdtWireLoop(ks, wire, swimstateCrdts(st)));
    }
  }

  /** Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2. */
  // local
  function collectPeersLoop(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, skip1: string, skip2: string, onlyAlive: boolean, acc: readonly SwimMember[]): readonly SwimMember[] {
    if ((ks === null)) {
      return acc;
    } else {
      const k = head(ks);
      const mb = (m.get(k) ?? null);
      const st = swimmemberStatus(mb);
      const ok = (
        (!(al_equal(k, skip1)))
          ? (
            (!(al_equal(k, skip2)))
              ? (al_truthy(onlyAlive) ? al_eq(st, sym("alive")) : al_bool((!(al_eq(st, sym("dead"))))))
              : null
          )
          : null
      );
      return collectPeersLoop(tail(ks), m, skip1, skip2, onlyAlive, (al_truthy(ok) ? cons(mb, acc) : acc));
    }
  }

  /** Return the nth element of a non-empty SwimMember list (0-indexed). */
  // local
  function nthMember(xs: readonly SwimMember[], idx: bigint): SwimMember {
    if (((idx <= 0n) || (tail(xs) === null))) {
      return head(xs);
    } else {
      return nthMember(tail(xs), al_wrap((idx - 1n)));
    }
  }

  /** Remove the element at idx from a SwimMember list. */
  // local
  function removeNthMember(xs: readonly SwimMember[], idx: bigint, acc: readonly SwimMember[]): readonly SwimMember[] {
    if ((xs === null)) {
      return acc;
    } else if ((idx === 0n)) {
      if ((acc === null)) {
        return tail(xs);
      } else {
        return removeNthMember(tail(xs), -1n, acc);
      }
    } else {
      return removeNthMember(tail(xs), al_wrap((idx - 1n)), cons(head(xs), acc));
    }
  }

  /** Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng). */
  // local
  function pickKMembers(pool: readonly SwimMember[], k: bigint, rng: bigint, acc: readonly SwimMember[]): [readonly SwimMember[], bigint] {
    const plen = al_len(pool);
    if (((k <= 0n) || (plen === 0n))) {
      return cons(acc, rng);
    } else {
      const r1 = nextRng(rng);
      const idx = al_mod(al_wrap(al_div(r1, 65536n)), plen);
      const chosen = nthMember(pool, idx);
      const rest = removeNthMember(pool, idx, null);
      return pickKMembers(rest, al_wrap((k - 1n)), r1, cons(chosen, acc));
    }
  }

  /** Send a SwimMsg to each member in xs. */
  // local
  /** @caps !actors */
  function sendToMembers(xs: readonly SwimMember[], msg: SwimMsg): boolean {
    if ((xs === null)) {
      return true;
    } else {
      send(swimmemberNodePid(head(xs)), msg);
      return sendToMembers(tail(xs), msg);
    }
  }

  /** Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng. */
  // local
  /** @caps !actors */
  function gossipToPeers(st: SwimState, rumors: readonly SwimRumor[], wire: ReadonlyMap<string, string>, fanout: bigint): bigint {
    const peers = collectPeersLoop(mapKeys(swimstateMembers(st)), swimstateMembers(st), swimstateId(st), "", null, null);
    const picked = pickKMembers(peers, fanout, swimstateRng(st), null);
    sendToMembers(picked[0], SwimGossip(rumors, wire));
    return picked[1];
  }

  /** Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE. */
  // local
  /** @caps !actors */
  function refuteSelf(st: SwimState, rinc: bigint): SwimState {
    const myId = swimstateId(st);
    const newInc = al_wrap((rinc + 1n));
    const selfMb = makeSwimmember(myId, swimstateMe(st), sym("alive"), newInc, 0n);
    const m2 = mapPut(swimstateMembers(st), myId, selfMb);
    const st2 = withIncMembers(st, newInc, m2);
    const refuteRumor = makeSwimrumor(myId, swimstateMe(st), sym("alive"), newInc);
    const rng2 = gossipToPeers(st2, [refuteRumor], stateCrdtWire(st2), al_wrap((1n + al_len(mapKeys(m2)))));
    return withRng(st2, rng2);
  }

  /**
   * Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
   * ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
   * record starts a fresh since-ns timer.
   */
  // local
  /** @caps !actors */
  function applyRumor(st: SwimState, r: SwimRumor, now: bigint): SwimState {
    const rst = rumorStatus(swimrumorStatus(r));
    const rinc = swimrumorIncarnation(r);
    if (((rst === null) || (rinc < 0n) || (rinc > swimIncarnationMax()))) {
      return st;
    } else {
      return applyKnownRumor(st, r, rst, rinc, now);
    }
  }

  /** Merge a rumor whose status and incarnation were already validated by apply-rumor. */
  // local
  /** @caps !actors */
  function applyKnownRumor(st: SwimState, r: SwimRumor, rst: SwimStatus, rinc: SwimInc, now: bigint): SwimState {
    const myId = swimstateId(st);
    const rid = swimrumorId(r);
    const rpid = swimrumorNodePid(r);
    if (al_equal(rid, myId)) {
      if (((!(al_eq(rst, sym("alive")))) &&
        (rinc >= swimstateIncarnation(st)) &&
        (rinc < swimIncarnationMax()))) {
        return refuteSelf(st, rinc);
      } else {
        return st;
      }
    } else {
      const members = swimstateMembers(st);
      const since = (al_eq(rst, sym("alive")) ? 0n : now);
      if ((!members.has(rid))) {
        if (al_eq(rst, sym("dead"))) {
          return st;
        } else {
          return withMembers(st, mapPut(members, rid, makeSwimmember(rid, rpid, rst, rinc, since)));
        }
      } else {
        const cur = (members.get(rid) ?? null);
        const curInc = swimmemberIncarnation(cur);
        const wins = (
          al_bool((rinc > curInc)) ||
          (al_bool((rinc === curInc)) && al_bool((statusRank(rst) > statusRank(swimmemberStatus(cur)))))
        );
        if (al_truthy(wins)) {
          return withMembers(st, mapPut(members, rid, makeSwimmember(rid, rpid, rst, rinc, since)));
        } else {
          return st;
        }
      }
    }
  }

  /** Apply a list of SwimRumors sequentially into SwimState. */
  // local
  /** @caps !actors */
  function applyRumors(st: SwimState, rs: readonly SwimRumor[], now: bigint): SwimState {
    if ((rs === null)) {
      return st;
    } else {
      return applyRumors(applyRumor(st, head(rs), now), tail(rs), now);
    }
  }

  /** Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged. */
  // local
  /** @caps !actors */
  function markSuspect(st: SwimState, targetId: string, now: bigint): SwimState {
    const members = swimstateMembers(st);
    if ((!members.has(targetId))) {
      return st;
    } else {
      const cur = (members.get(targetId) ?? null);
      if ((!(al_eq(swimmemberStatus(cur), sym("alive"))))) {
        return st;
      } else {
        const inc = swimmemberIncarnation(cur);
        const tpid = swimmemberNodePid(cur);
        const st2 = withMembers(st, mapPut(members, targetId, makeSwimmember(targetId, tpid, sym("suspect"), inc, now)));
        const rumor = makeSwimrumor(targetId, tpid, sym("suspect"), inc);
        const rng2 = gossipToPeers(st2, [rumor], stateCrdtWire(st2), swimconfigGossipFanout(swimstateCfg(st2)));
        return withRng(st2, rng2);
      }
    }
  }

  /** Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors. */
  // local
  function promoteSuspectsLoop(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, myId: string, now: bigint, susTmoNs: bigint, promoted: readonly SwimRumor[]): [ReadonlyMap<string, SwimMember>, readonly SwimRumor[]] {
    if ((ks === null)) {
      return cons(m, promoted);
    } else {
      const k = head(ks);
      const mb = (m.get(k) ?? null);
      if (((!(al_equal(k, myId))) &&
        al_eq(swimmemberStatus(mb), sym("suspect")) &&
        (al_wrap((now - swimmemberSinceNs(mb))) >= susTmoNs))) {
        const mb2 = makeSwimmember(k, swimmemberNodePid(mb), sym("dead"), swimmemberIncarnation(mb), now);
        const r = makeSwimrumor(k, swimmemberNodePid(mb), sym("dead"), swimmemberIncarnation(mb));
        return promoteSuspectsLoop(tail(ks), mapPut(m, k, mb2), myId, now, susTmoNs, cons(r, promoted));
      } else {
        return promoteSuspectsLoop(tail(ks), m, myId, now, susTmoNs, promoted);
      }
    }
  }

  /** Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors. */
  // local
  /** @caps !actors */
  function checkSuspectTimeouts(st: SwimState, now: bigint): SwimState {
    const susNs = msToNs(swimconfigSuspectTimeoutMs(swimstateCfg(st)));
    const m = swimstateMembers(st);
    const res = promoteSuspectsLoop(mapKeys(m), m, swimstateId(st), now, susNs, null);
    const deadRs = res[1];
    if ((deadRs === null)) {
      return st;
    } else {
      const st2 = withMembers(st, res[0]);
      const rng2 = gossipToPeers(st2, deadRs, stateCrdtWire(st2), swimconfigGossipFanout(swimstateCfg(st2)));
      return withRng(st2, rng2);
    }
  }

  /** Remove DEAD records (other than self) that have been dead for at least retention-ns. */
  // local
  function dropExpiredDead(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, myId: string, now: bigint, retentionNs: bigint): ReadonlyMap<string, SwimMember> {
    if ((ks === null)) {
      return m;
    } else {
      const k = head(ks);
      const mb = (m.get(k) ?? null);
      return dropExpiredDead(tail(ks), (
        ((!(al_equal(k, myId))) &&
          al_eq(swimmemberStatus(mb), sym("dead")) &&
          (al_wrap((now - swimmemberSinceNs(mb))) >= retentionNs))
          ? mapDel(m, k)
          : m
      ), myId, now, retentionNs);
    }
  }

  /** Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id). */
  // local
  function oldestDeadLoop(ks: readonly string[], m: ReadonlyMap<string, SwimMember>, cnt: bigint, bestId: string, bestNs: bigint): [bigint, string] {
    if ((ks === null)) {
      return cons(cnt, bestId);
    } else {
      const mb = (m.get(head(ks)) ?? null);
      if (al_eq(swimmemberStatus(mb), sym("dead"))) {
        if (((cnt === 0n) || (swimmemberSinceNs(mb) < bestNs))) {
          return oldestDeadLoop(tail(ks), m, al_wrap((cnt + 1n)), head(ks), swimmemberSinceNs(mb));
        } else {
          return oldestDeadLoop(tail(ks), m, al_wrap((cnt + 1n)), bestId, bestNs);
        }
      } else {
        return oldestDeadLoop(tail(ks), m, cnt, bestId, bestNs);
      }
    }
  }

  /** Retire the oldest DEAD records until at most swim-dead-cap tombstones remain. */
  // local
  function capDead(m: ReadonlyMap<string, SwimMember>): ReadonlyMap<string, SwimMember> {
    const r = oldestDeadLoop(mapKeys(m), m, 0n, "", 0n);
    if ((r[0] <= swimDeadCap())) {
      return m;
    } else {
      return capDead(mapDel(m, r[1]));
    }
  }

  /** Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded. */
  // local
  function retireDead(st: SwimState, now: bigint): SwimState {
    const m = swimstateMembers(st);
    const m2 = capDead(dropExpiredDead(mapKeys(m), m, swimstateId(st), now, swimDeadRetentionNs(swimstateCfg(st))));
    if ((al_len(mapKeys(m2)) === al_len(mapKeys(m)))) {
      return st;
    } else {
      return withMembers(st, m2);
    }
  }

  /** Keep only relays whose deadline has not passed. */
  // local
  function liveRelays(rs: readonly SwimRelay[], now: bigint, acc: readonly SwimRelay[]): readonly SwimRelay[] {
    if ((rs === null)) {
      return acc;
    } else if ((now < swimrelayDeadlineNs(head(rs)))) {
      return liveRelays(tail(rs), now, cons(head(rs), acc));
    } else {
      return liveRelays(tail(rs), now, acc);
    }
  }

  /** Drop expired ping-req relays. */
  // local
  function expireRelays(st: SwimState, now: bigint): SwimState {
    if ((swimstateRelays(st) === null)) {
      return st;
    } else {
      return withRelays(st, liveRelays(swimstateRelays(st), now, null));
    }
  }

  /** Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1). */
  // local
  function nsAdd(a: bigint, b: bigint): bigint {
    const mx = swimIncarnationMax();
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
  function nsRem(deadline: bigint, now: bigint): bigint {
    if ((deadline <= now)) {
      return 0n;
    } else if (((deadline >= 0n) && (now < 0n))) {
      const mx = swimIncarnationMax();
      const negNow = ((now === -1152921504606846976n) ? swimIncarnationMax() : al_wrap((0n - now)));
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
  /** @caps !actors */
  function escalateDirectProbe(st: SwimState, pr: SwimProbe, now: bigint): SwimState {
    const tid = swimprobeTargetId(pr);
    const tpid = swimprobeTargetPid(pr);
    const cfg = swimstateCfg(st);
    const helpers = collectPeersLoop(mapKeys(swimstateMembers(st)), swimstateMembers(st), swimstateId(st), tid, true, null);
    const picked = pickKMembers(helpers, swimconfigIndirectK(cfg), swimstateRng(st), null);
    const chosen = picked[0];
    if (((chosen === null) || (tpid === null))) {
      return withProbe(markSuspect(st, tid, now), idleProbe());
    } else {
      sendToMembers(chosen, SwimPingReq(swimprobeSeq(pr), tid, tpid, swimstateMe(st), stateRumors(st)));
      return withRng(withProbe(st, makeSwimprobe(
        sym("indirect"),
        swimprobeSeq(pr),
        tid,
        tpid,
        nsAdd(now, msToNs(swimconfigIndirectTimeoutMs(cfg)))
      )), picked[1]);
    }
  }

  /**
   * Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
   * target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
   */
  // local
  /** @caps !actors */
  function checkProbeTimeout(st: SwimState, now: bigint): SwimState {
    const pr = swimstateProbe(st);
    const pending = al_bool((now < swimprobeDeadlineNs(pr)));
    switch (swimprobePhase(pr)) {
      case sym("idle"):
      {
        return st;
      }
      case sym("direct"):
      {
        if (al_truthy(pending)) {
          return st;
        } else {
          return escalateDirectProbe(st, pr, now);
        }
      }
      case sym("indirect"):
      {
        if (al_truthy(pending)) {
          return st;
        } else {
          return withProbe(markSuspect(st, swimprobeTargetId(pr), now), idleProbe());
        }
      }
      default: {
        return null;
      }
    }
  }

  /** Compare two strings bytewise starting at index i; returns t iff a < b. */
  // local
  function strLtAt(a: string, b: string, i: bigint, la: bigint, lb: bigint): boolean {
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
      return strLtAt(a, b, al_wrap((i + 1n)), la, lb);
    }
  }

  /** Strict lexicographic bytewise less-than on strings. */
  // local
  function strLt(a: string, b: string): boolean {
    return strLtAt(a, b, 0n, al_len(a), al_len(b));
  }

  /**
   * Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
   * so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
   */
  // local
  function rrPick(ms: readonly SwimMember[], cursor: string, succ: string, hasSucc: boolean, least: string): string {
    if ((ms === null)) {
      if (al_truthy(hasSucc)) {
        return succ;
      } else {
        return least;
      }
    } else {
      const id = swimmemberId(head(ms));
      if ((al_truthy(strLt(cursor, id)) && ((!al_truthy(hasSucc)) || al_truthy(strLt(id, succ))))) {
        return rrPick(tail(ms), cursor, id, true, (al_truthy(strLt(id, least)) ? id : least));
      } else {
        return rrPick(tail(ms), cursor, succ, hasSucc, (al_truthy(strLt(id, least)) ? id : least));
      }
    }
  }

  /** Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due. */
  // local
  /** @caps !actors */
  function maybeStartProbe(st: SwimState, now: bigint): SwimState {
    const pr = swimstateProbe(st);
    const cfg = swimstateCfg(st);
    if (((!(al_eq(swimprobePhase(pr), sym("idle")))) || (now < swimstateNextProbeNs(st)))) {
      return st;
    } else {
      const nextP = nsAdd(now, msToNs(swimconfigPeriodMs(cfg)));
      const members = swimstateMembers(st);
      const peers = collectPeersLoop(mapKeys(members), members, swimstateId(st), "", null, null);
      if ((peers === null)) {
        return withProbeRound(st, pr, swimstateNextSeq(st), nextP, swimstateRng(st));
      } else {
        const tid = rrPick(peers, swimstateProbeCursor(st), "", null, swimmemberId(head(peers)));
        const tpid = swimmemberNodePid((members.get(tid) ?? null));
        const seq = swimstateNextSeq(st);
        const rumors = stateRumors(st);
        const wire = stateCrdtWire(st);
        const _ = send(tpid, SwimPing(seq, swimstateId(st), swimstateMe(st), rumors, wire));
        const st1 = withProbeRound(withCursor(st, tid), makeSwimprobe(sym("direct"), seq, tid, tpid, nsAdd(now, msToNs(swimconfigAckTimeoutMs(cfg)))), ((seq >= swimIncarnationMax()) ? 1n : al_wrap((seq + 1n))), nextP, swimstateRng(st));
        const rng2 = gossipToPeers(st1, rumors, wire, swimconfigGossipFanout(cfg));
        return withRng(st1, rng2);
      }
    }
  }

  /** Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms]. */
  // local
  function nextWaitMs(st: SwimState, now: bigint): bigint {
    const cfg = swimstateCfg(st);
    const cap = swimconfigPeriodMs(cfg);
    const dProbe = nsRem(swimstateNextProbeNs(st), now);
    const pr = swimstateProbe(st);
    const dNs = (
      al_eq(swimprobePhase(pr), sym("idle"))
        ? dProbe
        : fxMin(dProbe, nsRem(swimprobeDeadlineNs(pr), now))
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
  /** @caps !actors */
  export function swimStateTick(st: SwimState, now: bigint): SwimState {
    const st1 = checkSuspectTimeouts(st, now);
    const st2 = retireDead(st1, now);
    const st3 = expireRelays(st2, now);
    const st4 = checkProbeTimeout(st3, now);
    const st5 = maybeStartProbe(st4, now);
    return withNextTick(st5, nsAdd(now, msToNs(nextWaitMs(st5, now))));
  }

  /** Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns. */
  // local
  function waitUntilMs(deadlineNs: bigint, now: bigint): bigint {
    const d = nsRem(deadlineNs, now);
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
  /** @caps !actors */
  function onPing(st: SwimState, seq: bigint, fromId: string, fromPid: SwimPid, rumors: readonly SwimRumor[], wire: ReadonlyMap<string, string>, now: bigint): SwimState {
    const st1 = applyRumors(st, rumors, now);
    const st2 = applyRumor(st1, makeSwimrumor(fromId, fromPid, sym("alive"), 0n), now);
    const st3 = mergeCrdtWire(st2, wire);
    send(
      fromPid,
      SwimAck(seq, swimstateId(st3), swimstateMe(st3), stateRumors(st3), stateCrdtWire(st3))
    );
    return st3;
  }

  /** Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target. */
  // local
  /** @caps !actors */
  function onAck(st: SwimState, seq: bigint, fromId: string, fromPid: SwimPid, rumors: readonly SwimRumor[], wire: ReadonlyMap<string, string>, now: bigint): SwimState {
    const st1 = applyRumors(st, rumors, now);
    const st2 = applyRumor(st1, makeSwimrumor(fromId, fromPid, sym("alive"), 0n), now);
    const st3 = mergeCrdtWire(st2, wire);
    const pr = swimstateProbe(st3);
    if (((!(al_eq(swimprobePhase(pr), sym("idle")))) &&
      (swimprobeSeq(pr) === seq) &&
      al_equal(swimprobeTargetId(pr), fromId) &&
      al_equal(swimprobeTargetPid(pr), fromPid))) {
      return withProbe(st3, idleProbe());
    } else {
      return st3;
    }
  }

  /** Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf. */
  // local
  /** @caps !actors */
  function onPingReq(st: SwimState, seq: bigint, targetId: string, targetPid: SwimPid, requester: SwimPid, rumors: readonly SwimRumor[], now: bigint): SwimState {
    const st1 = applyRumors(st, rumors, now);
    if ((al_len(swimstateRelays(st1)) >= swimRelayCap())) {
      return st1;
    } else {
      const dl = nsAdd(now, msToNs(swimconfigIndirectTimeoutMs(swimstateCfg(st1))));
      send(targetPid, SwimIndirectPing(seq, swimstateMe(st1), requester));
      return withRelays(st1, cons(makeSwimrelay(seq, targetId, targetPid, requester, dl), swimstateRelays(st1)));
    }
  }

  /** Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester). */
  // local
  function relayMatches(r: SwimRelay, seq: bigint, targetId: string, targetPid: SwimPid, requester: SwimPid): boolean {
    return (
      al_bool((swimrelaySeq(r) === seq)) &&
      (
        al_equal(swimrelayTargetId(r), targetId) &&
        (al_equal(swimrelayTargetPid(r), targetPid) && al_equal(swimrelayRequester(r), requester))
      )
    );
  }

  /** Reverse-append a relay list onto tail. */
  // local
  function revAppendRelays(xs: readonly SwimRelay[], tail_2: readonly SwimRelay[]): readonly SwimRelay[] {
    if ((xs === null)) {
      return tail_2;
    } else {
      return revAppendRelays(tail(xs), cons(head(xs), tail_2));
    }
  }

  /** Remove the first relay matching an indirect ACK, returning (found . remaining-relays). */
  // local
  function takeRelay(rs: readonly SwimRelay[], seq: bigint, targetId: string, targetPid: SwimPid, requester: SwimPid, acc: readonly SwimRelay[]): [boolean, readonly SwimRelay[]] {
    if ((rs === null)) {
      return cons(null, acc);
    } else if (al_truthy(relayMatches(head(rs), seq, targetId, targetPid, requester))) {
      return cons(true, revAppendRelays(acc, tail(rs)));
    } else {
      return takeRelay(tail(rs), seq, targetId, targetPid, requester, cons(head(rs), acc));
    }
  }

  /** Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay. */
  // local
  /** @caps !actors */
  function onIndirectAck(st: SwimState, seq: bigint, targetId: string, targetPid: SwimPid, requester: SwimPid): SwimState {
    const r = takeRelay(swimstateRelays(st), seq, targetId, targetPid, requester, null);
    if ((!al_truthy(r[0]))) {
      return st;
    } else {
      const st1 = withRelays(st, r[1]);
      send(requester, SwimAck(seq, targetId, targetPid, stateRumors(st1), stateCrdtWire(st1)));
      return st1;
    }
  }

  /** Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot. */
  // local
  /** @caps !actors */
  function onJoinHello(st: SwimState, fromId: string, fromPid: SwimPid, inc: bigint, rumors: readonly SwimRumor[], wire: ReadonlyMap<string, string>, now: bigint): SwimState {
    const st1 = applyRumors(st, rumors, now);
    const st2 = applyRumor(st1, makeSwimrumor(fromId, fromPid, sym("alive"), inc), now);
    const st3 = mergeCrdtWire(st2, wire);
    const allRumors = stateRumors(st3);
    const allWire = stateCrdtWire(st3);
    send(fromPid, SwimGossip(allRumors, allWire));
    return withRng(st3, gossipToPeers(st3, allRumors, allWire, swimconfigGossipFanout(swimstateCfg(st3))));
  }

  /** Apply one peer protocol message to st at monotonic time now (control messages are ignored). */
  /** @caps !actors */
  export function swimStateHandle(st: SwimState, msg: SwimMsg, now: bigint): SwimState {
    const __xar_m = msg;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimPing")) {
      const seq = __xar_m.seq;
      const fromId = __xar_m.fromId;
      const fromPid = __xar_m.fromPid;
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return onPing(st, seq, fromId, fromPid, rumors, wire, now);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimAck")) {
      const seq = __xar_m.seq;
      const fromId = __xar_m.fromId;
      const fromPid = __xar_m.fromPid;
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return onAck(st, seq, fromId, fromPid, rumors, wire, now);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimPingReq")) {
      const seq = __xar_m.seq;
      const targetId = __xar_m.targetId;
      const targetPid = __xar_m.targetPid;
      const requester = __xar_m.requester;
      const rumors = __xar_m.rumors;
      return onPingReq(st, seq, targetId, targetPid, requester, rumors, now);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimIndirectPing")) {
      const seq = __xar_m.seq;
      const fromPid = __xar_m.fromPid;
      const requester = __xar_m.requester;
      send(fromPid, SwimIndirectAck(seq, swimstateId(st), swimstateMe(st), requester));
      return st;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimIndirectAck")) {
      const seq = __xar_m.seq;
      const targetId = __xar_m.targetId;
      const targetPid = __xar_m.targetPid;
      const requester = __xar_m.requester;
      return onIndirectAck(st, seq, targetId, targetPid, requester);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimGossip")) {
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return mergeCrdtWire(applyRumors(st, rumors, now), wire);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimJoinHello")) {
      const fromId = __xar_m.fromId;
      const fromPid = __xar_m.fromPid;
      const inc = __xar_m.incarnation;
      const rumors = __xar_m.rumors;
      const wire = __xar_m.crdtWire;
      return onJoinHello(st, fromId, fromPid, inc, rumors, wire, now);
    }
    return st;
  }

  /** Create a fresh single-member SwimState for node id with handle me at monotonic time now. */
  export function swimStateNew(id: string, me: SwimPid, cfg: SwimConfig, now: bigint): SwimState {
    const p = nsAdd(now, msToNs(swimconfigPeriodMs(cfg)));
    return makeSwimstate(
      id,
      me,
      cfg,
      0n,
      mapPut(new Map(), id, makeSwimmember(id, me, sym("alive"), 0n, 0n)),
      new Map(),
      idleProbe(),
      1n,
      p,
      hashStrLoop(id, 0n, al_len(id), 5381n),
      null,
      p,
      ""
    );
  }

  /** Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st. */
  export function swimStateMembers(st: SwimState): readonly SwimMember[] {
    const m = swimstateMembers(st);
    return collectMembersLoop(mapKeys(m), m, null);
  }

  /** Membership record for id in st, or nil when unknown or retired. */
  export function swimStateMember(st: SwimState, id: string): SwimMember | null {
    const m = swimstateMembers(st);
    if (m.has(id)) {
      return (m.get(id) ?? null);
    } else {
      return null;
    }
  }

  /** Current self incarnation of st. */
  export function swimStateIncarnation(st: SwimState): bigint {
    return swimstateIncarnation(st);
  }

  /** Phase of the active probe in st ('idle, 'direct, or 'indirect). */
  export function swimStateProbePhase(st: SwimState): SwimPhase {
    return swimprobePhase(swimstateProbe(st));
  }

  /** Target id of the active probe in st ("" when idle). */
  export function swimStateProbeTarget(st: SwimState): string {
    return swimprobeTargetId(swimstateProbe(st));
  }

  /** Sequence number of the active probe in st (0 when idle). */
  export function swimStateProbeSeq(st: SwimState): bigint {
    return swimprobeSeq(swimstateProbe(st));
  }

  /** Number of outstanding ping-req relays tracked by st. */
  export function swimStateRelayCount(st: SwimState): bigint {
    return al_len(swimstateRelays(st));
  }

  /** Monotonic deadline (ns) at which st's next protocol tick is due. */
  export function swimStateNextTickNs(st: SwimState): bigint {
    return swimstateNextTickNs(st);
  }

  /**
   * Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
   * the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
   */
  // local
  /** @caps (!io !actors) */
  function swimLoop(st: SwimState): string {
    const now = sysTimeNs();
    const st0 = ((now >= swimstateNextTickNs(st)) ? swimStateTick(st, now) : st);
    const waitMs = waitUntilMs(swimstateNextTickNs(st0), now);
    const __xar_msg = recvTimeout(waitMs); // recv-match
    if (__xar_msg === null) {
      return swimLoop(st0);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimPing")) {
        const seq = __xar_m.seq;
        const fromId = __xar_m.fromId;
        const fromPid = __xar_m.fromPid;
        const rumors = __xar_m.rumors;
        const wire = __xar_m.crdtWire;
        return swimLoop(onPing(st0, seq, fromId, fromPid, rumors, wire, sysTimeNs()));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimAck")) {
        const seq = __xar_m.seq;
        const fromId = __xar_m.fromId;
        const fromPid = __xar_m.fromPid;
        const rumors = __xar_m.rumors;
        const wire = __xar_m.crdtWire;
        return swimLoop(onAck(st0, seq, fromId, fromPid, rumors, wire, sysTimeNs()));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimPingReq")) {
        const seq = __xar_m.seq;
        const targetId = __xar_m.targetId;
        const targetPid = __xar_m.targetPid;
        const requester = __xar_m.requester;
        const rumors = __xar_m.rumors;
        return swimLoop(onPingReq(st0, seq, targetId, targetPid, requester, rumors, sysTimeNs()));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimIndirectPing")) {
        const seq = __xar_m.seq;
        const fromPid = __xar_m.fromPid;
        const requester = __xar_m.requester;
        send(fromPid, SwimIndirectAck(seq, swimstateId(st0), swimstateMe(st0), requester));
        return swimLoop(st0);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimIndirectAck")) {
        const seq = __xar_m.seq;
        const targetId = __xar_m.targetId;
        const targetPid = __xar_m.targetPid;
        const requester = __xar_m.requester;
        return swimLoop(onIndirectAck(st0, seq, targetId, targetPid, requester));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimGossip")) {
        const rumors = __xar_m.rumors;
        const wire = __xar_m.crdtWire;
        return swimLoop(mergeCrdtWire(applyRumors(st0, rumors, sysTimeNs()), wire));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimJoinReq")) {
        const seed = __xar_m.seed;
        const replyTo = __xar_m.replyTo;
        send(
          seed,
          SwimJoinHello(
            swimstateId(st0),
            swimstateMe(st0),
            swimstateIncarnation(st0),
            stateRumors(st0),
            stateCrdtWire(st0)
          )
        );
        send(replyTo, SwimOk(swimstateMe(st0)));
        return swimLoop(st0);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimJoinHello")) {
        const fromId = __xar_m.fromId;
        const fromPid = __xar_m.fromPid;
        const inc = __xar_m.incarnation;
        const rumors = __xar_m.rumors;
        const wire = __xar_m.crdtWire;
        return swimLoop(onJoinHello(st0, fromId, fromPid, inc, rumors, wire, sysTimeNs()));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimMembersReq")) {
        const replyTo = __xar_m.replyTo;
        send(replyTo, SwimMembersAns(swimstateMe(st0), swimStateMembers(st0)));
        return swimLoop(st0);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimAliveReq")) {
        const replyTo = __xar_m.replyTo;
        const m = swimstateMembers(st0);
        send(replyTo, SwimAliveAns(swimstateMe(st0), collectAliveIdsLoop(mapKeys(m), m, null)));
        return swimLoop(st0);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimUpdateCrdt")) {
        const key = __xar_m.key;
        const val = __xar_m.val;
        const replyTo = __xar_m.replyTo;
        const cm = swimstateCrdts(st0);
        if ((cm.has(key) && (!(al_truthy(crdt.crdtSameVariant((cm.get(key) ?? null), val)))))) {
          send(replyTo, SwimRejected(swimstateMe(st0), "incompatible CRDT variant for key"));
          return swimLoop(st0);
        } else {
          const nv = (cm.has(key) ? crdt.crdtMerge((cm.get(key) ?? null), val) : val);
          const st1 = withCrdts(st0, mapPut(cm, key, nv));
          const rng2 = gossipToPeers(st1, stateRumors(st1), stateCrdtWire(st1), swimconfigGossipFanout(swimstateCfg(st1)));
          send(replyTo, SwimOk(swimstateMe(st1)));
          return swimLoop(withRng(st1, rng2));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimGetCrdt")) {
        const key = __xar_m.key;
        const replyTo = __xar_m.replyTo;
        const cm = swimstateCrdts(st0);
        const v = (cm.has(key) ? (cm.get(key) ?? null) : null);
        send(replyTo, SwimStateAns(swimstateMe(st0), v));
        return swimLoop(st0);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimInjectSuspect")) {
        const targetId = __xar_m.targetId;
        const inc = __xar_m.incarnation;
        const replyTo = __xar_m.replyTo;
        const m = swimstateMembers(st0);
        if (m.has(targetId)) {
          const tpid = swimmemberNodePid((m.get(targetId) ?? null));
          const rumor = makeSwimrumor(targetId, tpid, sym("suspect"), inc);
          const st1 = applyRumor(st0, rumor, sysTimeNs());
          const allPeers = collectPeersLoop(mapKeys(swimstateMembers(st1)), swimstateMembers(st1), swimstateId(st1), "", null, null);
          sendToMembers(allPeers, SwimGossip([rumor], new Map()));
          send(replyTo, SwimOk(swimstateMe(st1)));
          return swimLoop(st1);
        } else {
          send(replyTo, SwimOk(swimstateMe(st0)));
          return swimLoop(st0);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimCrash")) {
        const replyTo = __xar_m.replyTo;
        send(replyTo, SwimOk(swimstateMe(st0)));
        return sym("crashed");
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStop")) {
        const replyTo = __xar_m.replyTo;
        send(replyTo, SwimStopped(swimstateMe(st0)));
        return sym("stopped");
      }
      return null;
    }
  }

  /** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p). */
  // local
  /** @caps !actors */
  function __acr_rt_pid_alive<M>(p: Pid<M>): boolean {
    const _s = self();
    if (al_eq(p, _s)) {
      return true;
    } else {
      return pidp(p);
    }
  }

  /** Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors). */
  // local
  /** @caps !actors */
  function swimAwaitReply(node: SwimPid, slice: bigint, rem: bigint): SwimReply | null {
    const w = ((rem < slice) ? rem : slice);
    const got = (() => {
      const __xar_msg = recvTimeout(w); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimOk")) {
          const from = __xar_m.from;
          if (al_equal(from, node)) {
            return SwimOk(from);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimRejected")) {
          const from = __xar_m.from;
          const why = __xar_m.reason;
          if (al_equal(from, node)) {
            return SwimRejected(from, why);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimMembersAns")) {
          const from = __xar_m.from;
          const ms = __xar_m.members;
          if (al_equal(from, node)) {
            return SwimMembersAns(from, ms);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimAliveAns")) {
          const from = __xar_m.from;
          const ids = __xar_m.alive;
          if (al_equal(from, node)) {
            return SwimAliveAns(from, ids);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStateAns")) {
          const from = __xar_m.from;
          const v = __xar_m.val;
          if (al_equal(from, node)) {
            return SwimStateAns(from, v);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStopped")) {
          const from = __xar_m.from;
          if (al_equal(from, node)) {
            return SwimStopped(from);
          }
        }
        return null;
      }
    })();
    if ((!(got === null))) {
      return got;
    } else if ((al_wrap((rem - w)) <= 0n)) {
      return null;
    } else if (al_truthy(__acr_rt_pid_alive(node))) {
      return swimAwaitReply(node, ((slice < 250n) ? al_wrap((slice * 2n)) : 500n), al_wrap((rem - w)));
    } else {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimOk")) {
          const from = __xar_m.from;
          if (al_equal(from, node)) {
            return SwimOk(from);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimRejected")) {
          const from = __xar_m.from;
          const why = __xar_m.reason;
          if (al_equal(from, node)) {
            return SwimRejected(from, why);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimMembersAns")) {
          const from = __xar_m.from;
          const ms = __xar_m.members;
          if (al_equal(from, node)) {
            return SwimMembersAns(from, ms);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimAliveAns")) {
          const from = __xar_m.from;
          const ids = __xar_m.alive;
          if (al_equal(from, node)) {
            return SwimAliveAns(from, ids);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStateAns")) {
          const from = __xar_m.from;
          const v = __xar_m.val;
          if (al_equal(from, node)) {
            return SwimStateAns(from, v);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStopped")) {
          const from = __xar_m.from;
          if (al_equal(from, node)) {
            return SwimStopped(from);
          }
        }
        return null;
      }
    }
  }

  /** Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node). */
  // local
  /** @caps !actors */
  function swimRpc(node: SwimPid, msg: SwimMsg): SwimReply | null {
    if ((!al_truthy(__acr_rt_pid_alive(node)))) {
      return null;
    } else {
      send(node, msg);
      return swimAwaitReply(node, 25n, 5000n);
    }
  }

  /** Start a new SWIM node actor with custom SwimConfig timings. */
  /** @caps (!io !actors) */
  export function swimStartOpts(id: string, cfg: SwimConfig): SwimPid {
    return spawn(
      (() => {
        return swimLoop(swimStateNew(id, self(), cfg, sysTimeNs()));
      }),
      null
    );
  }

  /** Start a new SWIM node actor using default protocol timings. */
  /** @caps (!io !actors) */
  export function swimStart(id: string): SwimPid {
    return swimStartOpts(id, swimDefaultConfig());
  }

  /** Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement). */
  /** @caps !actors */
  export function swimJoin(node: SwimPid, seed: SwimPid): boolean {
    const rep = swimRpc(node, SwimJoinReq(seed, self()));
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimOk")) {
        return true;
      }
      return null;
    }
  }

  /** Query all known membership records (ALIVE, SUSPECT, DEAD) on node. */
  /** @caps !actors */
  export function swimMembers(node: SwimPid): readonly SwimMember[] {
    const rep = swimRpc(node, SwimMembersReq(self()));
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimMembersAns")) {
        const ms = __xar_m.members;
        return ms;
      }
      return null;
    }
  }

  /** Query the ids of all members currently considered ALIVE by node. */
  /** @caps !actors */
  export function swimAliveMembers(node: SwimPid): readonly string[] {
    const rep = swimRpc(node, SwimAliveReq(self()));
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimAliveAns")) {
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
  /** @caps !actors */
  export function swimGossipState(node: SwimPid, key: string, val: crdt.Crdtval): boolean {
    const rep = swimRpc(node, SwimUpdateCrdt(key, val, self()));
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimOk")) {
        return true;
      }
      return null;
    }
  }

  /** Retrieve the current merged CRDT value for key on node, or nil if absent. */
  /** @caps !actors */
  export function swimGetState(node: SwimPid, key: string): crdt.Crdtval | null {
    const rep = swimRpc(node, SwimGetCrdt(key, self()));
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStateAns")) {
        const v = __xar_m.val;
        return v;
      }
      return null;
    }
  }

  /** Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation. */
  /** @caps !actors */
  export function swimInjectSuspect(node: SwimPid, targetId: string, incarnation: bigint): boolean {
    const rep = swimRpc(node, SwimInjectSuspect(targetId, incarnation, self()));
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimOk")) {
        return true;
      }
      return null;
    }
  }

  /** Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice. */
  /** @caps !actors */
  export function swimCrashNode(node: SwimPid): boolean {
    if ((!al_truthy(__acr_rt_pid_alive(node)))) {
      return null;
    } else {
      const me = self();
      monitor(node);
      send(node, SwimCrash(me));
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimOk")) {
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
  /** @caps !actors */
  export function swimStop(node: SwimPid): boolean {
    if ((!al_truthy(__acr_rt_pid_alive(node)))) {
      return null;
    } else {
      const me = self();
      monitor(node);
      send(node, SwimStop(me));
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SwimStopped")) {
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

}

