// [Alien pure view (js) | 121 fns, 17 structs | 52 effectful]
// effects: spawn=1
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
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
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

// module acr_observer

// export: observer, obsopts, obsprocess, obsevent, obssummary, obssupnode, obsinternals, obscmd, obsreply, wssubcmd, obswsattach, obswsdetach, obsshutdown, obsack, obsidreply, make-obsopts, obsopts-event-cap, obsopts-allow-kill, obsopts-node-name, obsopts-ws-enabled, obsopts-read-timeout-ms, observer-default-opts, observer-port, observer-ws-port, observer-pid, observer-kill-token, obsprocess-id, obsprocess-pid, obsprocess-name, obsprocess-status, obsprocess-role, obsprocess-tags, obsprocess-msg-count, obsprocess-latency-us, obsprocess-registered-ms, obsprocess-exited-ms, obsprocess-exit-reason, obsevent-seq, obsevent-ts-ms, obsevent-kind, obsevent-pid-id, obsevent-name, obsevent-detail, obsevent-latency-us, obssummary-live, obssummary-dead, obssummary-crashes, obssummary-total-registered, obssummary-total-messages, obssummary-total-events, obssummary-event-count, obssummary-event-cap, obssummary-uptime-ms, obssummary-throughput-per-sec, obssummary-supervisors, obssummary-ws-clients, obssupnode-id, obssupnode-pid, obssupnode-name, obssupnode-strategy, obssupnode-parent-id, obssupnode-children, obssupnode-restarts, obssupnode-health, obsinternals-dead-queue-len, obsinternals-sup-dead-count, obsinternals-sup-dead-queue-len, obsinternals-monitored-count, observer-start, observer-start-opts, observer-start-opts-with-token, observer-stop, observer-register, observer-unregister, observer-record-metric, observer-record-event, observer-processes, observer-process-info, observer-summary, observer-internals, observer-register-supervisor, observer-unregister-supervisor, observer-record-restart, observer-tree, observer-events, obs-json-escape, obs-html-escape

// import acr_http as http

// import acr_ws as ws

// import acr_supervisor as sup

/**
 * Configuration options for an ACR observer instance.
 * allow-kill defaults to nil (fail-closed) so POST /api/kill is disabled unless explicitly opted in.
 */
class AcrObserver__ObsOpts {
  constructor(eventCap, allowKill, nodeName, wsEnabled, readTimeoutMs) {
    this.eventCap = eventCap;
    this.allowKill = allowKill;
    this.nodeName = nodeName;
    this.wsEnabled = wsEnabled;
    this.readTimeoutMs = readTimeoutMs;
    Object.freeze(this);
  }
}

/**
 * Opaque message marker for user-registered actors: the observer only monitors
 * and optionally sends exit signals to observed handles, never mailbox messages.
 */
/** @typedef {{ tag: "AcrObserver__ObsTargetOpaque" }} AcrObserver__ObsTargetMsg */
/** @returns {AcrObserver__ObsTargetMsg} */
function AcrObserver__ObsTargetOpaque() { return { tag: "AcrObserver__ObsTargetOpaque" }; }

/** Typed actor handle stored for observed actors and supervisors. */
/** @typedef {Pid<AcrObserver__ObsTargetMsg>} AcrObserver__ObsTargetPid */

/** Snapshot record for a tracked actor in the observer registry. */
class AcrObserver__ObsProcess {
  constructor(id, pid, name, status, role, tags, msgCount, latencyUs, registeredMs, exitedMs, exitReason) {
    this.id = id;
    this.pid = pid;
    this.name = name;
    this.status = status;
    this.role = role;
    this.tags = tags;
    this.msgCount = msgCount;
    this.latencyUs = latencyUs;
    this.registeredMs = registeredMs;
    this.exitedMs = exitedMs;
    this.exitReason = exitReason;
    Object.freeze(this);
  }
}

/** Single trace or lifecycle event stored in the bounded ring buffer. */
class AcrObserver__ObsEvent {
  constructor(seq, tsMs, kind, pidId, name, detail, latencyUs) {
    this.seq = seq;
    this.tsMs = tsMs;
    this.kind = kind;
    this.pidId = pidId;
    this.name = name;
    this.detail = detail;
    this.latencyUs = latencyUs;
    Object.freeze(this);
  }
}

/** Aggregate runtime telemetry returned by observer-summary and GET /api/summary. */
class AcrObserver__ObsSummary {
  constructor(live, dead, crashes, totalRegistered, totalMessages, totalEvents, eventCount, eventCap, uptimeMs, throughputPerSec, supervisors, wsClients) {
    this.live = live;
    this.dead = dead;
    this.crashes = crashes;
    this.totalRegistered = totalRegistered;
    this.totalMessages = totalMessages;
    this.totalEvents = totalEvents;
    this.eventCount = eventCount;
    this.eventCap = eventCap;
    this.uptimeMs = uptimeMs;
    this.throughputPerSec = throughputPerSec;
    this.supervisors = supervisors;
    this.wsClients = wsClients;
    Object.freeze(this);
  }
}

/** Tracked supervisor node in the application topology tree. */
class AcrObserver__ObsSupNode {
  constructor(id, pid, name, strategy, parentId, children, restarts, health) {
    this.id = id;
    this.pid = pid;
    this.name = name;
    this.strategy = strategy;
    this.parentId = parentId;
    this.children = children;
    this.restarts = restarts;
    this.health = health;
    Object.freeze(this);
  }
}

/** Internal queue and monitor-table telemetry for verifying bounded memory invariants. */
class AcrObserver__ObsInternals {
  constructor(deadQueueLen, supDeadCount, supDeadQueueLen, monitoredCount) {
    this.deadQueueLen = deadQueueLen;
    this.supDeadCount = supDeadCount;
    this.supDeadQueueLen = supDeadQueueLen;
    this.monitoredCount = monitoredCount;
    Object.freeze(this);
  }
}

/** Opaque HTTP server handle map returned by lib/acr_http.aln. */
/** @typedef {ReadonlyMap<string, (bigint | AcrObserver__ObsTargetPid)>} AcrObserver__HttpSrvHandle */

/** Running observer instance handle returned by observer-start / observer-start-opts. */
class AcrObserver__Observer {
  constructor(engine, engineSup, httpPort, wsPort, httpSrv, wsSrv, opts, killToken) {
    this.engine = engine;
    this.engineSup = engineSup;
    this.httpPort = httpPort;
    this.wsPort = wsPort;
    this.httpSrv = httpSrv;
    this.wsSrv = wsSrv;
    this.opts = opts;
    this.killToken = killToken;
    Object.freeze(this);
  }
}

/** Fixed-capacity ring buffer storing at most cap latest events keyed by (seq - 1) mod cap. */
class AcrObserver__EventRing {
  constructor(cap, nextSeq, slots) {
    this.cap = cap;
    this.nextSeq = nextSeq;
    this.slots = slots;
    Object.freeze(this);
  }
}

/** Result of evicting or compacting dead process records from the bounded dead-actor FIFO queue. */
class AcrObserver__DeadQueue {
  constructor(procs, p2id, head, tail, count, qLen) {
    this.procs = procs;
    this.p2id = p2id;
    this.head = head;
    this.tail = tail;
    this.count = count;
    this.qLen = qLen;
    Object.freeze(this);
  }
}

/** Result of evicting or compacting dead supervisor records from the bounded supervisor FIFO queue. */
class AcrObserver__SupDeadQueue {
  constructor(sups, sp2id, head, tail, count, qLen) {
    this.sups = sups;
    this.sp2id = sp2id;
    this.head = head;
    this.tail = tail;
    this.count = count;
    this.qLen = qLen;
    Object.freeze(this);
  }
}

/** Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate). */
/** @typedef {{ tag: "AcrObserver__QpMissing" } | { tag: "AcrObserver__QpFound", val: string } | { tag: "AcrObserver__QpDuplicate" }} AcrObserver__QueryParamRes */
/** @returns {AcrObserver__QueryParamRes} */
function AcrObserver__QpMissing() { return { tag: "AcrObserver__QpMissing" }; }
/** @param {string} val @returns {AcrObserver__QueryParamRes} */
function AcrObserver__QpFound(val) { return { tag: "AcrObserver__QpFound", val }; }
/** @returns {AcrObserver__QueryParamRes} */
function AcrObserver__QpDuplicate() { return { tag: "AcrObserver__QpDuplicate" }; }

/** Internal mutable-by-recursion state owned exclusively by the observer engine actor. */
class AcrObserver__ObsState {
  constructor(startNs, opts, httpPort, myNode, nextId, nextSupId, procs, pidToId, monitored, deadHead, deadTail, deadCount, deadQLen, maxDead, sups, supPidToId, supDeadHead, supDeadTail, supDeadCount, supDeadQLen, maxDeadSups, ring, totalMessages, crashes, wsSubs) {
    this.startNs = startNs;
    this.opts = opts;
    this.httpPort = httpPort;
    this.myNode = myNode;
    this.nextId = nextId;
    this.nextSupId = nextSupId;
    this.procs = procs;
    this.pidToId = pidToId;
    this.monitored = monitored;
    this.deadHead = deadHead;
    this.deadTail = deadTail;
    this.deadCount = deadCount;
    this.deadQLen = deadQLen;
    this.maxDead = maxDead;
    this.sups = sups;
    this.supPidToId = supPidToId;
    this.supDeadHead = supDeadHead;
    this.supDeadTail = supDeadTail;
    this.supDeadCount = supDeadCount;
    this.supDeadQLen = supDeadQLen;
    this.maxDeadSups = maxDeadSups;
    this.ring = ring;
    this.totalMessages = totalMessages;
    this.crashes = crashes;
    this.wsSubs = wsSubs;
    Object.freeze(this);
  }
}

/** Startup handshake message delivered from the supervised engine actor to observer-start-opts. */
/** @typedef {{ tag: "AcrObserver__ObsEngineReady", engine: Pid<AcrObserver__ObsCmd> }} AcrObserver__ObsReadyMsg */
/** @param {Pid<AcrObserver__ObsCmd>} engine @returns {AcrObserver__ObsReadyMsg} */
function AcrObserver__ObsEngineReady(engine) { return { tag: "AcrObserver__ObsEngineReady", engine }; }

/** Messages sent from the observer engine to a per-client WebSocket pusher actor. */
/** @typedef {{ tag: "AcrObserver__WsPushJson", payload: string } | { tag: "AcrObserver__WsSubStop" }} AcrObserver__WsSubCmd */
/** @param {string} payload @returns {AcrObserver__WsSubCmd} */
function AcrObserver__WsPushJson(payload) { return { tag: "AcrObserver__WsPushJson", payload }; }
/** @returns {AcrObserver__WsSubCmd} */
function AcrObserver__WsSubStop() { return { tag: "AcrObserver__WsSubStop" }; }

/** Messages accepted by the observer engine actor (each RPC carries a unique correlation ref). */
/** @typedef {{ tag: "AcrObserver__ObsSetHttpPort", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, port: bigint } | { tag: "AcrObserver__ObsGetHttpPort", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsReg", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, target: AcrObserver__ObsTargetPid, name: string, role: string, tags: readonly string[] } | { tag: "AcrObserver__ObsUnreg", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, target: AcrObserver__ObsTargetPid } | { tag: "AcrObserver__ObsMetric", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, target: AcrObserver__ObsTargetPid, msgDelta: bigint, latencyUs: bigint } | { tag: "AcrObserver__ObsRecordEvent", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, kind: string, pidId: bigint, name: string, detail: string, latencyUs: bigint } | { tag: "AcrObserver__ObsGetProcesses", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetProcessInfo", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, target: AcrObserver__ObsTargetPid } | { tag: "AcrObserver__ObsGetSummary", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetInternals", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsRegSup", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, supPid: AcrObserver__ObsTargetPid, name: string, strategy: string, parentId: bigint, children: readonly bigint[], restarts: bigint, health: string } | { tag: "AcrObserver__ObsUnregSup", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, supPid: AcrObserver__ObsTargetPid } | { tag: "AcrObserver__ObsRecordRestart", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, supId: bigint, detail: string } | { tag: "AcrObserver__ObsGetTree", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetEvents", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetSnapshotJson", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetSummaryJson", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetProcessesJson", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetTreeJson", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsGetEventsJson", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint } | { tag: "AcrObserver__ObsKillById", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, id: bigint, origin: string } | { tag: "AcrObserver__ObsWsAttach", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint, sub: Pid<AcrObserver__WsSubCmd> } | { tag: "AcrObserver__ObsWsAck", sub: Pid<AcrObserver__WsSubCmd> } | { tag: "AcrObserver__ObsWsDetach", sub: Pid<AcrObserver__WsSubCmd> } | { tag: "AcrObserver__ObsShutdown", replyTo: Pid<AcrObserver__ObsReply>, ref: bigint }} AcrObserver__ObsCmd */
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {bigint} port @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsSetHttpPort(replyTo, ref, port) { return { tag: "AcrObserver__ObsSetHttpPort", replyTo, ref, port }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetHttpPort(replyTo, ref) { return { tag: "AcrObserver__ObsGetHttpPort", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @param {string} name @param {string} role @param {readonly string[]} tags @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsReg(replyTo, ref, target, name, role, tags) { return { tag: "AcrObserver__ObsReg", replyTo, ref, target, name, role, tags }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsUnreg(replyTo, ref, target) { return { tag: "AcrObserver__ObsUnreg", replyTo, ref, target }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @param {bigint} msgDelta @param {bigint} latencyUs @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsMetric(replyTo, ref, target, msgDelta, latencyUs) { return { tag: "AcrObserver__ObsMetric", replyTo, ref, target, msgDelta, latencyUs }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {string} kind @param {bigint} pidId @param {string} name @param {string} detail @param {bigint} latencyUs @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsRecordEvent(replyTo, ref, kind, pidId, name, detail, latencyUs) { return { tag: "AcrObserver__ObsRecordEvent", replyTo, ref, kind, pidId, name, detail, latencyUs }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetProcesses(replyTo, ref) { return { tag: "AcrObserver__ObsGetProcesses", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetProcessInfo(replyTo, ref, target) { return { tag: "AcrObserver__ObsGetProcessInfo", replyTo, ref, target }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetSummary(replyTo, ref) { return { tag: "AcrObserver__ObsGetSummary", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetInternals(replyTo, ref) { return { tag: "AcrObserver__ObsGetInternals", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} supPid @param {string} name @param {string} strategy @param {bigint} parentId @param {readonly bigint[]} children @param {bigint} restarts @param {string} health @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsRegSup(replyTo, ref, supPid, name, strategy, parentId, children, restarts, health) { return { tag: "AcrObserver__ObsRegSup", replyTo, ref, supPid, name, strategy, parentId, children, restarts, health }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} supPid @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsUnregSup(replyTo, ref, supPid) { return { tag: "AcrObserver__ObsUnregSup", replyTo, ref, supPid }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {bigint} supId @param {string} detail @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsRecordRestart(replyTo, ref, supId, detail) { return { tag: "AcrObserver__ObsRecordRestart", replyTo, ref, supId, detail }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetTree(replyTo, ref) { return { tag: "AcrObserver__ObsGetTree", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetEvents(replyTo, ref) { return { tag: "AcrObserver__ObsGetEvents", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetSnapshotJson(replyTo, ref) { return { tag: "AcrObserver__ObsGetSnapshotJson", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetSummaryJson(replyTo, ref) { return { tag: "AcrObserver__ObsGetSummaryJson", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetProcessesJson(replyTo, ref) { return { tag: "AcrObserver__ObsGetProcessesJson", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetTreeJson(replyTo, ref) { return { tag: "AcrObserver__ObsGetTreeJson", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsGetEventsJson(replyTo, ref) { return { tag: "AcrObserver__ObsGetEventsJson", replyTo, ref }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {bigint} id @param {string} origin @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsKillById(replyTo, ref, id, origin) { return { tag: "AcrObserver__ObsKillById", replyTo, ref, id, origin }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {Pid<AcrObserver__WsSubCmd>} sub @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsWsAttach(replyTo, ref, sub) { return { tag: "AcrObserver__ObsWsAttach", replyTo, ref, sub }; }
/** @param {Pid<AcrObserver__WsSubCmd>} sub @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsWsAck(sub) { return { tag: "AcrObserver__ObsWsAck", sub }; }
/** @param {Pid<AcrObserver__WsSubCmd>} sub @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsWsDetach(sub) { return { tag: "AcrObserver__ObsWsDetach", sub }; }
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @returns {AcrObserver__ObsCmd} */
function AcrObserver__ObsShutdown(replyTo, ref) { return { tag: "AcrObserver__ObsShutdown", replyTo, ref }; }

/** Correlated replies sent back from the observer engine actor to callers. */
/** @typedef {{ tag: "AcrObserver__ObsAck", ref: bigint, ok: boolean } | { tag: "AcrObserver__ObsIdReply", ref: bigint, id: bigint } | { tag: "AcrObserver__ObsProcessesReply", ref: bigint, procs: readonly AcrObserver__ObsProcess[] } | { tag: "AcrObserver__ObsProcInfoReply", ref: bigint, proc: (AcrObserver__ObsProcess | null) } | { tag: "AcrObserver__ObsSummaryReply", ref: bigint, summary: AcrObserver__ObsSummary } | { tag: "AcrObserver__ObsInternalsReply", ref: bigint, internals: AcrObserver__ObsInternals } | { tag: "AcrObserver__ObsTreeReply", ref: bigint, nodes: readonly AcrObserver__ObsSupNode[] } | { tag: "AcrObserver__ObsEventsReply", ref: bigint, events: readonly AcrObserver__ObsEvent[] } | { tag: "AcrObserver__ObsJsonReply", ref: bigint, json: string } | { tag: "AcrObserver__ObsKillReply", ref: bigint, status: bigint, json: string }} AcrObserver__ObsReply */
/** @param {bigint} ref @param {boolean} ok @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsAck(ref, ok) { return { tag: "AcrObserver__ObsAck", ref, ok }; }
/** @param {bigint} ref @param {bigint} id @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsIdReply(ref, id) { return { tag: "AcrObserver__ObsIdReply", ref, id }; }
/** @param {bigint} ref @param {readonly AcrObserver__ObsProcess[]} procs @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsProcessesReply(ref, procs) { return { tag: "AcrObserver__ObsProcessesReply", ref, procs }; }
/** @param {bigint} ref @param {(AcrObserver__ObsProcess | null)} proc @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsProcInfoReply(ref, proc) { return { tag: "AcrObserver__ObsProcInfoReply", ref, proc }; }
/** @param {bigint} ref @param {AcrObserver__ObsSummary} summary @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsSummaryReply(ref, summary) { return { tag: "AcrObserver__ObsSummaryReply", ref, summary }; }
/** @param {bigint} ref @param {AcrObserver__ObsInternals} internals @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsInternalsReply(ref, internals) { return { tag: "AcrObserver__ObsInternalsReply", ref, internals }; }
/** @param {bigint} ref @param {readonly AcrObserver__ObsSupNode[]} nodes @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsTreeReply(ref, nodes) { return { tag: "AcrObserver__ObsTreeReply", ref, nodes }; }
/** @param {bigint} ref @param {readonly AcrObserver__ObsEvent[]} events @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsEventsReply(ref, events) { return { tag: "AcrObserver__ObsEventsReply", ref, events }; }
/** @param {bigint} ref @param {string} json @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsJsonReply(ref, json) { return { tag: "AcrObserver__ObsJsonReply", ref, json }; }
/** @param {bigint} ref @param {bigint} status @param {string} json @returns {AcrObserver__ObsReply} */
function AcrObserver__ObsKillReply(ref, status, json) { return { tag: "AcrObserver__ObsKillReply", ref, status, json }; }

/** Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character. */
// local
/** @param {bigint} n @returns {string} */
function acr_observer__hexDigit(n) {
  return bytesByte(((n < 10n) ? al_wrap((48n + n)) : al_wrap((87n + n))));
}

/** Escape a single byte according to RFC 8259 JSON string rules. */
// local
/** @param {bigint} b @returns {string} */
function acr_observer__jsonEscapeByte(b) {
  if ((b === 34n)) {
    return "\\\"";
  } else if ((b === 92n)) {
    return "\\\\";
  } else if ((b === 8n)) {
    return "\\b";
  } else if ((b === 12n)) {
    return "\\f";
  } else if ((b === 10n)) {
    return "\\n";
  } else if ((b === 13n)) {
    return "\\r";
  } else if ((b === 9n)) {
    return "\\t";
  } else if ((b < 32n)) {
    return ("\\u00" + acr_observer__hexDigit((b >> 4n)) + acr_observer__hexDigit((b & 15n)));
  } else {
    return bytesByte(b);
  }
}

/** Tail-recursively escape bytes of s for RFC 8259 JSON string output. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_observer__jsonEscapeLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_observer__jsonEscapeLoop(s, al_wrap((i + 1n)), n, cons(acr_observer__jsonEscapeByte(al_at(s, i)), acc));
  }
}

/** Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings. */
/** @param {string} s @returns {string} */
function acr_observer__obsJsonEscape(s) {
  return acr_observer__jsonEscapeLoop(s, 0n, al_len(s), null);
}

/** Wrap string s in double quotes with full RFC 8259 JSON escaping. */
// local
/** @param {string} s @returns {string} */
function acr_observer__jsonStr(s) {
  return ("\"" + acr_observer__obsJsonEscape(s) + "\"");
}

/** Escape a single byte for safe HTML text and attribute rendering (XSS prevention). */
// local
/** @param {bigint} b @returns {string} */
function acr_observer__htmlEscapeByte(b) {
  if ((b === 38n)) {
    return "&amp;";
  } else if ((b === 60n)) {
    return "&lt;";
  } else if ((b === 62n)) {
    return "&gt;";
  } else if ((b === 34n)) {
    return "&quot;";
  } else if ((b === 39n)) {
    return "&#39;";
  } else {
    return bytesByte(b);
  }
}

/** Tail-recursively escape bytes of s for HTML XSS safety. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_observer__htmlEscapeLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_observer__htmlEscapeLoop(s, al_wrap((i + 1n)), n, cons(acr_observer__htmlEscapeByte(al_at(s, i)), acc));
  }
}

/** Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection. */
/** @param {string} s @returns {string} */
function acr_observer__obsHtmlEscape(s) {
  return acr_observer__htmlEscapeLoop(s, 0n, al_len(s), null);
}

/** Join a list of strings with separator sep using O(n) tail recursion. */
// local
/** @param {readonly string[]} xs @param {string} sep @param {boolean} first @param {readonly string[]} acc @returns {string} */
function acr_observer__joinStrLoop(xs, sep, first, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const nextAcc = (al_truthy(first) ? cons(head(xs), acc) : cons(head(xs), cons(sep, acc)));
    return acr_observer__joinStrLoop(tail(xs), sep, null, nextAcc);
  }
}

/** Join string list xs with separator sep. */
// local
/** @param {readonly string[]} xs @param {string} sep @returns {string} */
function acr_observer__joinStr(xs, sep) {
  return acr_observer__joinStrLoop(xs, sep, true, null);
}

/** Format a symbol or fallback exit reason as a lowercase string. */
// local
/** @param {string} r @returns {string} */
function acr_observer__reasonToStr(r) {
  if (al_eq(r, sym("normal"))) {
    return "normal";
  } else if (al_eq(r, sym("error"))) {
    return "error";
  } else if (al_eq(r, sym("noproc"))) {
    return "noproc";
  } else if (al_eq(r, sym("kill"))) {
    return "kill";
  } else if (al_eq(r, sym("killed"))) {
    return "killed";
  } else if (al_eq(r, sym("shutdown"))) {
    return "shutdown";
  } else {
    return al_str(r);
  }
}

/** Return non-negative elapsed milliseconds since start-ns using monotonic clock. */
// local
/** @param {bigint} startNs @caps !io @returns {bigint} */
function acr_observer__elapsedMs(startNs) {
  const d = al_div((sysTimeNs() - startNs), 1000000n);
  if ((d < 0n)) {
    return 0n;
  } else {
    return d;
  }
}

/** Encode raw binary bytes as a lowercase hexadecimal string. */
// local
/** @param {string} b @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_observer__bytesToHexLoop(b, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = al_at(b, i);
    return acr_observer__bytesToHexLoop(b, al_wrap((i + 1n)), n, cons(acr_observer__hexDigit((v & 15n)), cons(acr_observer__hexDigit((v >> 4n)), acc)));
  }
}

/** Generate a 32-character lowercase hexadecimal CSPRNG token (128 bits of entropy). */
// local
/** @caps !fs-ro @returns {string} */
function acr_observer__generateKillToken() {
  const raw = ws.acrWsRandBytes(16n);
  return acr_observer__bytesToHexLoop(raw, 0n, al_len(raw), null);
}

/** Constant-time byte comparison loop accumulating XOR differences across all bytes. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {bigint} diff @returns {boolean} */
function acr_observer__constTimeEqLoop(a, b, i, n, diff) {
  if ((i >= n)) {
    return al_bool((diff === 0n));
  } else {
    return acr_observer__constTimeEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_observer__constTimeEqP(a, b) {
  const na = al_len(a);
  const nb = al_len(b);
  if (((na <= 0n) || (!(na === nb)))) {
    return null;
  } else {
    return acr_observer__constTimeEqLoop(a, b, 0n, na, 0n);
  }
}

/**
 * Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
 * Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
 */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function acr_observer__parseNonnegI64Loop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c < 48n) || (c > 57n))) {
      return -1n;
    } else {
      const d = al_wrap((c - 48n));
      if (((acc > 115292150460684697n) || ((acc === 115292150460684697n) && (d > 5n)))) {
        return -1n;
      } else {
        return acr_observer__parseNonnegI64Loop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
      }
    }
  }
}

/** Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow. */
// local
/** @param {string} s @returns {bigint} */
function acr_observer__parseNonnegI64(s) {
  if ((al_len(s) <= 0n)) {
    return -1n;
  } else {
    return acr_observer__parseNonnegI64Loop(s, 0n, al_len(s), 0n);
  }
}

/** Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow. */
// local
/** @param {string} s @returns {bigint} */
function acr_observer__parsePosI64(s) {
  const v = acr_observer__parseNonnegI64(s);
  if ((v <= 0n)) {
    return -1n;
  } else {
    return v;
  }
}

/** Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535. */
// local
/** @param {string} origin @returns {boolean} */
function acr_observer__originLoopbackSyntaxP(origin) {
  const n = al_len(origin);
  if ((n === 0n)) {
    return true;
  } else {
    const portStr = (((n > 17n) && al_equal(al_sub(origin, 0n, 17n), "http://127.0.0.1:")) ? al_sub(origin, 17n, n) : (((n > 17n) && al_equal(al_sub(origin, 0n, 17n), "http://localhost:")) ? al_sub(origin, 17n, n) : (((n > 13n) && al_equal(al_sub(origin, 0n, 13n), "http://[::1]:")) ? al_sub(origin, 13n, n) : ((al_equal(origin, "http://127.0.0.1") ||
      al_equal(origin, "http://localhost") ||
      al_equal(origin, "http://[::1]")) ? "80" : ""))));
    const p = acr_observer__parsePosI64(portStr);
    return (al_bool((p >= 1n)) && al_bool((p <= 65535n)));
  }
}

/** Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin. */
// local
/** @param {string} origin @param {bigint} httpPort @returns {boolean} */
function acr_observer__allowedOriginP(origin, httpPort) {
  if ((al_len(origin) === 0n)) {
    return true;
  } else if (((httpPort <= 0n) || (httpPort > 65535n))) {
    return null;
  } else {
    const pstr = al_str(httpPort);
    return (
      al_equal(origin, ("http://127.0.0.1:" + pstr)) ||
      (
        al_equal(origin, ("http://localhost:" + pstr)) ||
        (
          al_equal(origin, ("http://[::1]:" + pstr)) ||
          (
            al_bool((httpPort === 80n)) &&
            (
              al_equal(origin, "http://127.0.0.1") ||
              (al_equal(origin, "http://localhost") || al_equal(origin, "http://[::1]"))
            )
          )
        )
      )
    );
  }
}

/** Parse "#<pid:<node>.<local>>" into (node . local), or (-1 . -1) on unexpected format. */
// local
/** @param {AcrObserver__ObsTargetPid} p @returns {[bigint, bigint]} */
function acr_observer__parsePidParts(p) {
  const s = al_str(p);
  const n = al_len(s);
  if (((n < 10n) ||
    (!(al_equal(al_sub(s, 0n, 6n), "#<pid:"))) ||
    (!(al_at(s, al_wrap((n - 1n))) === 62n)))) {
    return cons(-1n, -1n);
  } else {
    const dot = stringFind(s, ".", 6n);
    if (((dot <= 6n) || (dot >= al_wrap((n - 1n))))) {
      return cons(-1n, -1n);
    } else {
      const nodeId = acr_observer__parseNonnegI64(al_sub(s, 6n, dot));
      const localId = acr_observer__parseNonnegI64(al_sub(s, al_wrap((dot + 1n)), al_wrap((n - 1n))));
      if (((nodeId < 0n) || (localId < 0n))) {
        return cons(-1n, -1n);
      } else {
        return cons(nodeId, localId);
      }
    }
  }
}

/** Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences. */
// local
/** @param {string} q @param {bigint} pos @param {bigint} qlen @param {string} key @param {bigint} klen @param {string} prefix @param {bigint} plen @param {boolean} found @param {string} val @returns {AcrObserver__QueryParamRes} */
function acr_observer__findUniqueQueryParamLoop(q, pos, qlen, key, klen, prefix, plen, found, val) {
  if ((pos >= qlen)) {
    if (al_truthy(found)) {
      return AcrObserver__QpFound(val);
    } else {
      return AcrObserver__QpMissing();
    }
  } else {
    const amp = stringFind(q, "&", pos);
    const segEnd = ((amp >= 0n) ? amp : qlen);
    const segLen = al_wrap((segEnd - pos));
    const nextPos = ((amp >= 0n) ? al_wrap((amp + 1n)) : qlen);
    const isKv = (al_bool((segLen >= plen)) && al_equal(al_sub(q, pos, al_wrap((pos + plen))), prefix));
    const isBare = (al_bool((segLen === klen)) && al_equal(al_sub(q, pos, segEnd), key));
    if ((al_truthy(isKv) || al_truthy(isBare))) {
      if (al_truthy(found)) {
        return AcrObserver__QpDuplicate();
      } else {
        return acr_observer__findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, true, (al_truthy(isKv) ? al_sub(q, al_wrap((pos + plen)), segEnd) : ""));
      }
    } else {
      return acr_observer__findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, found, val);
    }
  }
}

/** Extract a unique query parameter value for key, returning QpDuplicate if repeated. */
// local
/** @param {string} q @param {string} key @returns {AcrObserver__QueryParamRes} */
function acr_observer__parseUniqueQueryParam(q, key) {
  const prefix = (key + "=");
  return acr_observer__findUniqueQueryParamLoop(q, 0n, al_len(q), key, al_len(key), prefix, al_len(prefix), null, "");
}

/** Create an empty bounded EventRing with capacity clamped to at least 1. */
// local
/** @param {bigint} cap @returns {AcrObserver__EventRing} */
function acr_observer__makeEmptyRing(cap) {
  return acr_observer__makeEventring(((cap < 1n) ? 1n : cap), 1n, new Map());
}

/** Push a new event into ring, overwriting the oldest slot once capacity is reached. */
// local
/** @param {AcrObserver__EventRing} ring @param {bigint} tsMs @param {string} kind @param {bigint} pidId @param {string} name @param {string} detail @param {bigint} latencyUs @returns {[AcrObserver__EventRing, AcrObserver__ObsEvent]} */
function acr_observer__ringPush(ring, tsMs, kind, pidId, name, detail, latencyUs) {
  const cap = acr_observer__eventringCap(ring);
  const seq = acr_observer__eventringNextSeq(ring);
  const slot = al_mod(al_wrap((seq - 1n)), cap);
  const ev = acr_observer__makeObsevent(seq, tsMs, kind, pidId, name, detail, latencyUs);
  const newSlots = mapPut(acr_observer__eventringSlots(ring), slot, ev);
  return cons(acr_observer__makeEventring(cap, al_wrap((seq + 1n)), newSlots), ev);
}

/** Collect retained ring events from seq cur up to end-seq in chronological order. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsEvent>} slots @param {bigint} cap @param {bigint} cur @param {bigint} endSeq @param {readonly AcrObserver__ObsEvent[]} acc @returns {readonly AcrObserver__ObsEvent[]} */
function acr_observer__ringCollectLoop(slots, cap, cur, endSeq, acc) {
  if ((cur > endSeq)) {
    return reverse(acc);
  } else {
    const slot = al_mod(al_wrap((cur - 1n)), cap);
    if (slots.has(slot)) {
      return acr_observer__ringCollectLoop(slots, cap, al_wrap((cur + 1n)), endSeq, cons(slots.get(slot), acc));
    } else {
      return acr_observer__ringCollectLoop(slots, cap, al_wrap((cur + 1n)), endSeq, acc);
    }
  }
}

/** Return all retained events in chronological order (oldest retained to newest). */
// local
/** @param {AcrObserver__EventRing} ring @returns {readonly AcrObserver__ObsEvent[]} */
function acr_observer__ringToList(ring) {
  const cap = acr_observer__eventringCap(ring);
  const total = al_wrap((acr_observer__eventringNextSeq(ring) - 1n));
  const cnt = ((total < cap) ? total : cap);
  const startSeq = al_wrap((al_wrap((total - cnt)) + 1n));
  if ((cnt <= 0n)) {
    return null;
  } else {
    return acr_observer__ringCollectLoop(acr_observer__eventringSlots(ring), cap, startSeq, total, null);
  }
}

/** Return the current number of events stored in ring (<= cap). */
// local
/** @param {AcrObserver__EventRing} ring @returns {bigint} */
function acr_observer__ringCount(ring) {
  const total = al_wrap((acr_observer__eventringNextSeq(ring) - 1n));
  const cap = acr_observer__eventringCap(ring);
  if ((total < cap)) {
    return total;
  } else {
    return cap;
  }
}

/** Filter dead-queue IDs to only those still retained as non-alive in procs, preserving FIFO order. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {readonly bigint[]} xs @param {readonly bigint[]} acc @param {bigint} cnt @returns {[readonly bigint[], bigint]} */
function acr_observer__filterLiveDeadIds(procs, xs, acc, cnt) {
  if ((xs === null)) {
    return cons(reverse(acc), cnt);
  } else {
    const id = head(xs);
    if ((procs.has(id) && (!(al_eq(acr_observer__obsprocessStatus(procs.get(id)), sym("alive")))))) {
      return acr_observer__filterLiveDeadIds(procs, tail(xs), cons(id, acc), al_wrap((cnt + 1n)));
    } else {
      return acr_observer__filterLiveDeadIds(procs, tail(xs), acc, cnt);
    }
  }
}

/** Compact dead-queue FIFO lists when stale unregistered IDs exceed 2 * max-dead or dead-count reaches 0. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} p2id @param {readonly bigint[]} head_2 @param {readonly bigint[]} tail_2 @param {bigint} cnt @param {bigint} qLen @param {bigint} maxDead @returns {AcrObserver__DeadQueue} */
function acr_observer__compactDeadQueue(procs, p2id, head_2, tail_2, cnt, qLen, maxDead) {
  if ((cnt <= 0n)) {
    return acr_observer__makeDeadqueue(procs, p2id, null, null, 0n, 0n);
  } else if ((qLen <= al_wrap((2n * maxDead)))) {
    return acr_observer__makeDeadqueue(procs, p2id, head_2, tail_2, cnt, qLen);
  } else {
    const ordered = append(head_2, reverse(tail_2));
    const kept = acr_observer__filterLiveDeadIds(procs, ordered, null, 0n);
    return acr_observer__makeDeadqueue(procs, p2id, head(kept), null, tail(kept), tail(kept));
  }
}

/** Evict oldest dead process records from the FIFO dead queue until dead-count <= max-dead, then compact. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} p2id @param {readonly bigint[]} head_2 @param {readonly bigint[]} tail_2 @param {bigint} cnt @param {bigint} qLen @param {bigint} maxDead @returns {AcrObserver__DeadQueue} */
function acr_observer__evictDeadLoop(procs, p2id, head_2, tail_2, cnt, qLen, maxDead) {
  if ((cnt <= maxDead)) {
    return acr_observer__compactDeadQueue(procs, p2id, head_2, tail_2, cnt, qLen, maxDead);
  } else if ((!(head_2 === null))) {
    const id = head(head_2);
    const rest = tail(head_2);
    const q1 = ((qLen > 0n) ? al_wrap((qLen - 1n)) : 0n);
    if ((procs.has(id) && (!(al_eq(acr_observer__obsprocessStatus(procs.get(id)), sym("alive")))))) {
      const p = procs.get(id);
      const pid = acr_observer__obsprocessPid(p);
      const procs1 = mapDel(procs, id);
      const p2id1 = ((p2id.has(pid) && (p2id.get(pid) === id)) ? mapDel(p2id, pid) : p2id);
      return acr_observer__evictDeadLoop(procs1, p2id1, rest, tail_2, al_wrap((cnt - 1n)), q1, maxDead);
    } else {
      return acr_observer__evictDeadLoop(procs, p2id, rest, tail_2, cnt, q1, maxDead);
    }
  } else if ((!(tail_2 === null))) {
    return acr_observer__evictDeadLoop(procs, p2id, reverse(tail_2), null, cnt, qLen, maxDead);
  } else {
    return acr_observer__makeDeadqueue(procs, p2id, null, null, 0n, 0n);
  }
}

/** Filter supervisor dead-queue IDs to only those still retained as "dead" in sups, preserving FIFO order. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsSupNode>} sups @param {readonly bigint[]} xs @param {readonly bigint[]} acc @param {bigint} cnt @returns {[readonly bigint[], bigint]} */
function acr_observer__filterLiveDeadSupIds(sups, xs, acc, cnt) {
  if ((xs === null)) {
    return cons(reverse(acc), cnt);
  } else {
    const sid = head(xs);
    if ((sups.has(sid) && al_equal(acr_observer__obssupnodeHealth(sups.get(sid)), "dead"))) {
      return acr_observer__filterLiveDeadSupIds(sups, tail(xs), cons(sid, acc), al_wrap((cnt + 1n)));
    } else {
      return acr_observer__filterLiveDeadSupIds(sups, tail(xs), acc, cnt);
    }
  }
}

/** Compact dead-supervisor FIFO lists when stale unregistered IDs exceed 2 * max-dead-sups or count reaches 0. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsSupNode>} sups @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} sp2id @param {readonly bigint[]} head_2 @param {readonly bigint[]} tail_2 @param {bigint} cnt @param {bigint} qLen @param {bigint} maxDead @returns {AcrObserver__SupDeadQueue} */
function acr_observer__compactDeadSupQueue(sups, sp2id, head_2, tail_2, cnt, qLen, maxDead) {
  if ((cnt <= 0n)) {
    return acr_observer__makeSupdeadqueue(sups, sp2id, null, null, 0n, 0n);
  } else if ((qLen <= al_wrap((2n * maxDead)))) {
    return acr_observer__makeSupdeadqueue(sups, sp2id, head_2, tail_2, cnt, qLen);
  } else {
    const ordered = append(head_2, reverse(tail_2));
    const kept = acr_observer__filterLiveDeadSupIds(sups, ordered, null, 0n);
    return acr_observer__makeSupdeadqueue(sups, sp2id, head(kept), null, tail(kept), tail(kept));
  }
}

/** Evict oldest dead supervisor records from the FIFO dead queue until sup-dead-count <= max-dead-sups. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsSupNode>} sups @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} sp2id @param {readonly bigint[]} head_2 @param {readonly bigint[]} tail_2 @param {bigint} cnt @param {bigint} qLen @param {bigint} maxDead @returns {AcrObserver__SupDeadQueue} */
function acr_observer__evictDeadSupsLoop(sups, sp2id, head_2, tail_2, cnt, qLen, maxDead) {
  if ((cnt <= maxDead)) {
    return acr_observer__compactDeadSupQueue(sups, sp2id, head_2, tail_2, cnt, qLen, maxDead);
  } else if ((!(head_2 === null))) {
    const sid = head(head_2);
    const rest = tail(head_2);
    const q1 = ((qLen > 0n) ? al_wrap((qLen - 1n)) : 0n);
    if ((sups.has(sid) && al_equal(acr_observer__obssupnodeHealth(sups.get(sid)), "dead"))) {
      const sn = sups.get(sid);
      const spid = acr_observer__obssupnodePid(sn);
      const sups1 = mapDel(sups, sid);
      const sp2id1 = ((sp2id.has(spid) && (sp2id.get(spid) === sid)) ? mapDel(sp2id, spid) : sp2id);
      return acr_observer__evictDeadSupsLoop(sups1, sp2id1, rest, tail_2, al_wrap((cnt - 1n)), q1, maxDead);
    } else {
      return acr_observer__evictDeadSupsLoop(sups, sp2id, rest, tail_2, cnt, q1, maxDead);
    }
  } else if ((!(tail_2 === null))) {
    return acr_observer__evictDeadSupsLoop(sups, sp2id, reverse(tail_2), null, cnt, qLen, maxDead);
  } else {
    return acr_observer__makeSupdeadqueue(sups, sp2id, null, null, 0n, 0n);
  }
}

/** Split a list of i64 keys into two halves for tail-recursive merge sort. */
// local
/** @param {readonly bigint[]} xs @param {readonly bigint[]} a @param {readonly bigint[]} b @returns {[readonly bigint[], readonly bigint[]]} */
function acr_observer__splitI64List(xs, a, b) {
  if ((xs === null)) {
    return cons(a, b);
  } else {
    return acr_observer__splitI64List(tail(xs), b, cons(head(xs), a));
  }
}

/** Merge two ascending lists of i64 into ascending order using tail recursion. */
// local
/** @param {readonly bigint[]} a @param {readonly bigint[]} b @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_observer__mergeI64Lists(a, b, acc) {
  if ((a === null)) {
    return append(reverse(acc), b);
  } else if ((b === null)) {
    return append(reverse(acc), a);
  } else if ((head(a) <= head(b))) {
    return acr_observer__mergeI64Lists(tail(a), b, cons(head(a), acc));
  } else {
    return acr_observer__mergeI64Lists(a, tail(b), cons(head(b), acc));
  }
}

/** Sort a list of i64 IDs in ascending order in O(k log k) time independent of historical ID churn. */
// local
/** @param {readonly bigint[]} xs @returns {readonly bigint[]} */
function acr_observer__sortI64List(xs) {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    const halves = acr_observer__splitI64List(xs, null, null);
    return acr_observer__mergeI64Lists(acr_observer__sortI64List(head(halves)), acr_observer__sortI64List(tail(halves)), null);
  }
}

/** Collect processes for sorted ascending IDs from procs map. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {readonly bigint[]} ids @param {readonly AcrObserver__ObsProcess[]} acc @returns {readonly AcrObserver__ObsProcess[]} */
function acr_observer__collectProcsByIds(procs, ids, acc) {
  if ((ids === null)) {
    return reverse(acc);
  } else if (procs.has(head(ids))) {
    return acr_observer__collectProcsByIds(procs, tail(ids), cons(procs.get(head(ids)), acc));
  } else {
    return acr_observer__collectProcsByIds(procs, tail(ids), acc);
  }
}

/** Return all tracked processes ordered by registration ID. */
// local
/** @param {AcrObserver__ObsState} st @returns {readonly AcrObserver__ObsProcess[]} */
function acr_observer__stateProcesses(st) {
  const procs = acr_observer__obsstateProcs(st);
  return acr_observer__collectProcsByIds(procs, acr_observer__sortI64List(mapKeys(procs)), null);
}

/** Collect supervisor nodes for sorted ascending IDs from sups map. */
// local
/** @param {ReadonlyMap<bigint, AcrObserver__ObsSupNode>} sups @param {readonly bigint[]} ids @param {readonly AcrObserver__ObsSupNode[]} acc @returns {readonly AcrObserver__ObsSupNode[]} */
function acr_observer__collectSupsByIds(sups, ids, acc) {
  if ((ids === null)) {
    return reverse(acc);
  } else if (sups.has(head(ids))) {
    return acr_observer__collectSupsByIds(sups, tail(ids), cons(sups.get(head(ids)), acc));
  } else {
    return acr_observer__collectSupsByIds(sups, tail(ids), acc);
  }
}

/** Return all tracked supervisor nodes ordered by registration ID. */
// local
/** @param {AcrObserver__ObsState} st @returns {readonly AcrObserver__ObsSupNode[]} */
function acr_observer__stateSupervisors(st) {
  const sups = acr_observer__obsstateSups(st);
  return acr_observer__collectSupsByIds(sups, acr_observer__sortI64List(mapKeys(sups)), null);
}

/** Count live and dead processes in procs list as (live . dead). */
// local
/** @param {readonly AcrObserver__ObsProcess[]} ps @param {bigint} live @param {bigint} dead @returns {[bigint, bigint]} */
function acr_observer__countStatusLoop(ps, live, dead) {
  if ((ps === null)) {
    return cons(live, dead);
  } else if (al_eq(acr_observer__obsprocessStatus(head(ps)), sym("alive"))) {
    return acr_observer__countStatusLoop(tail(ps), al_wrap((live + 1n)), dead);
  } else {
    return acr_observer__countStatusLoop(tail(ps), live, al_wrap((dead + 1n)));
  }
}

/** Compute an ObsSummary snapshot from current engine state and monotonic elapsed time. */
// local
/** @param {AcrObserver__ObsState} st @param {bigint} nowMs @returns {AcrObserver__ObsSummary} */
function acr_observer__computeSummary(st, nowMs) {
  const ps = acr_observer__stateProcesses(st);
  const ld = acr_observer__countStatusLoop(ps, 0n, 0n);
  const live = head(ld);
  const dead = tail(ld);
  const ring = acr_observer__obsstateRing(st);
  const totalEv = al_wrap((acr_observer__eventringNextSeq(ring) - 1n));
  const evCnt = acr_observer__ringCount(ring);
  const evCap = acr_observer__eventringCap(ring);
  const totalMsgs = acr_observer__obsstateTotalMessages(st);
  const tput = ((nowMs > 0n) ? al_div((totalMsgs * 1000n), nowMs) : 0n);
  const supCnt = al_len(acr_observer__obsstateSups(st));
  const wsCnt = al_len(acr_observer__obsstateWsSubs(st));
  return acr_observer__makeObssummary(
    live,
    dead,
    acr_observer__obsstateCrashes(st),
    al_wrap((live + dead)),
    totalMsgs,
    totalEv,
    evCnt,
    evCap,
    nowMs,
    tput,
    supCnt,
    wsCnt
  );
}

/** Serialize a list of strings as a JSON string array. */
// local
/** @param {readonly string[]} xs @param {readonly string[]} acc @returns {string} */
function acr_observer__jsonStrListLoop(xs, acc) {
  if ((xs === null)) {
    return ("[" + acr_observer__joinStr(reverse(acc), ",") + "]");
  } else {
    return acr_observer__jsonStrListLoop(tail(xs), cons(acr_observer__jsonStr(head(xs)), acc));
  }
}

/** Serialize an ObsSummary record into a JSON object string. */
// local
/** @param {AcrObserver__ObsSummary} s @param {string} nodeName @param {boolean} allowKill @returns {string} */
function acr_observer__summaryToJson(s, nodeName, allowKill) {
  return bytesConcat(
    [
      "{\"node\":",
      acr_observer__jsonStr(nodeName),
      ",\"live\":",
      al_str(acr_observer__obssummaryLive(s)),
      ",\"dead\":",
      al_str(acr_observer__obssummaryDead(s)),
      ",\"crashes\":",
      al_str(acr_observer__obssummaryCrashes(s)),
      ",\"total_registered\":",
      al_str(acr_observer__obssummaryTotalRegistered(s)),
      ",\"total_messages\":",
      al_str(acr_observer__obssummaryTotalMessages(s)),
      ",\"total_events\":",
      al_str(acr_observer__obssummaryTotalEvents(s)),
      ",\"event_count\":",
      al_str(acr_observer__obssummaryEventCount(s)),
      ",\"event_cap\":",
      al_str(acr_observer__obssummaryEventCap(s)),
      ",\"uptime_ms\":",
      al_str(acr_observer__obssummaryUptimeMs(s)),
      ",\"throughput_per_sec\":",
      al_str(acr_observer__obssummaryThroughputPerSec(s)),
      ",\"supervisors\":",
      al_str(acr_observer__obssummarySupervisors(s)),
      ",\"ws_clients\":",
      al_str(acr_observer__obssummaryWsClients(s)),
      ",\"allow_kill\":",
      (al_truthy(allowKill) ? "true" : "false"),
      "}"
    ]
  );
}

/** Serialize one ObsProcess record into a JSON object string with live uptime calculation. */
// local
/** @param {AcrObserver__ObsProcess} p @param {bigint} nowMs @returns {string} */
function acr_observer__processToJson(p, nowMs) {
  const aliveP = al_eq(acr_observer__obsprocessStatus(p), sym("alive"));
  const endMs = (al_truthy(aliveP) ? nowMs : acr_observer__obsprocessExitedMs(p));
  const up0 = al_wrap((endMs - acr_observer__obsprocessRegisteredMs(p)));
  const upMs = ((up0 < 0n) ? 0n : up0);
  return bytesConcat(
    [
      "{\"id\":",
      al_str(acr_observer__obsprocessId(p)),
      ",\"pid\":",
      acr_observer__jsonStr(("pid#" + al_str(acr_observer__obsprocessId(p)))),
      ",\"name\":",
      acr_observer__jsonStr(acr_observer__obsprocessName(p)),
      ",\"status\":",
      acr_observer__jsonStr((al_truthy(aliveP) ? "alive" : "dead")),
      ",\"role\":",
      acr_observer__jsonStr(acr_observer__obsprocessRole(p)),
      ",\"tags\":",
      acr_observer__jsonStrListLoop(acr_observer__obsprocessTags(p), null),
      ",\"msg_count\":",
      al_str(acr_observer__obsprocessMsgCount(p)),
      ",\"latency_us\":",
      al_str(acr_observer__obsprocessLatencyUs(p)),
      ",\"uptime_ms\":",
      al_str(upMs),
      ",\"registered_ms\":",
      al_str(acr_observer__obsprocessRegisteredMs(p)),
      ",\"exited_ms\":",
      al_str(acr_observer__obsprocessExitedMs(p)),
      ",\"exit_reason\":",
      acr_observer__jsonStr(acr_observer__obsprocessExitReason(p)),
      "}"
    ]
  );
}

/** Serialize a list of ObsProcess records into a JSON array string. */
// local
/** @param {readonly AcrObserver__ObsProcess[]} ps @param {bigint} nowMs @param {readonly string[]} acc @returns {string} */
function acr_observer__processesToJsonLoop(ps, nowMs, acc) {
  if ((ps === null)) {
    return ("[" + acr_observer__joinStr(reverse(acc), ",") + "]");
  } else {
    return acr_observer__processesToJsonLoop(tail(ps), nowMs, cons(acr_observer__processToJson(head(ps), nowMs), acc));
  }
}

/** Serialize one ObsEvent record into a JSON object string. */
// local
/** @param {AcrObserver__ObsEvent} ev @returns {string} */
function acr_observer__eventToJson(ev) {
  return bytesConcat(
    [
      "{\"seq\":",
      al_str(acr_observer__obseventSeq(ev)),
      ",\"ts_ms\":",
      al_str(acr_observer__obseventTsMs(ev)),
      ",\"kind\":",
      acr_observer__jsonStr(acr_observer__obseventKind(ev)),
      ",\"pid_id\":",
      al_str(acr_observer__obseventPidId(ev)),
      ",\"name\":",
      acr_observer__jsonStr(acr_observer__obseventName(ev)),
      ",\"detail\":",
      acr_observer__jsonStr(acr_observer__obseventDetail(ev)),
      ",\"latency_us\":",
      al_str(acr_observer__obseventLatencyUs(ev)),
      "}"
    ]
  );
}

/** Serialize a list of ObsEvent records into a JSON array string. */
// local
/** @param {readonly AcrObserver__ObsEvent[]} evs @param {readonly string[]} acc @returns {string} */
function acr_observer__eventsToJsonLoop(evs, acc) {
  if ((evs === null)) {
    return ("[" + acr_observer__joinStr(reverse(acc), ",") + "]");
  } else {
    return acr_observer__eventsToJsonLoop(tail(evs), cons(acr_observer__eventToJson(head(evs)), acc));
  }
}

/** Serialize child process references for a supervisor node as JSON objects. */
// local
/** @param {readonly bigint[]} childIds @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {readonly string[]} acc @returns {string} */
function acr_observer__supChildProcsJson(childIds, procs, acc) {
  if ((childIds === null)) {
    return ("[" + acr_observer__joinStr(reverse(acc), ",") + "]");
  } else {
    const cid = head(childIds);
    const item = (
      procs.has(cid)
        ? (() => {
          const p = procs.get(cid);
          return bytesConcat(
            [
              "{\"id\":",
              al_str(cid),
              ",\"name\":",
              acr_observer__jsonStr(acr_observer__obsprocessName(p)),
              ",\"status\":",
              acr_observer__jsonStr((al_eq(acr_observer__obsprocessStatus(p), sym("alive")) ? "alive" : "dead")),
              ",\"role\":",
              acr_observer__jsonStr(acr_observer__obsprocessRole(p)),
              "}"
            ]
          );
        })()
        : bytesConcat(
          [
            "{\"id\":",
            al_str(cid),
            ",\"name\":",
            acr_observer__jsonStr(("actor#" + al_str(cid))),
            ",\"status\":\"unknown\",\"role\":\"actor\"}"
          ]
        )
    );
    return acr_observer__supChildProcsJson(tail(childIds), procs, cons(item, acc));
  }
}

/** Filter supervisor nodes whose parent-id equals target-parent. */
// local
/** @param {readonly AcrObserver__ObsSupNode[]} nodes @param {bigint} targetParent @param {readonly AcrObserver__ObsSupNode[]} acc @returns {readonly AcrObserver__ObsSupNode[]} */
function acr_observer__filterChildSups(nodes, targetParent, acc) {
  if ((nodes === null)) {
    return reverse(acc);
  } else {
    const n = head(nodes);
    if ((acr_observer__obssupnodeParentId(n) === targetParent)) {
      return acr_observer__filterChildSups(tail(nodes), targetParent, cons(n, acc));
    } else {
      return acr_observer__filterChildSups(tail(nodes), targetParent, acc);
    }
  }
}

/** Serialize one supervisor node and its nested sub-supervisors (bounded depth for cycle safety). */
// local
/** @param {AcrObserver__ObsSupNode} node @param {readonly AcrObserver__ObsSupNode[]} allSups @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {bigint} depth @returns {string} */
function acr_observer__supNodeToJson(node, allSups, procs, depth) {
  const subSups = (
    (depth <= 0n)
      ? null
      : acr_observer__filterChildSups(allSups, acr_observer__obssupnodeId(node), null)
  );
  const subJson = acr_observer__supListToJson(subSups, allSups, procs, al_wrap((depth - 1n)), null);
  return bytesConcat(
    [
      "{\"id\":",
      al_str(acr_observer__obssupnodeId(node)),
      ",\"pid\":",
      acr_observer__jsonStr(("sup#" + al_str(acr_observer__obssupnodeId(node)))),
      ",\"name\":",
      acr_observer__jsonStr(acr_observer__obssupnodeName(node)),
      ",\"strategy\":",
      acr_observer__jsonStr(acr_observer__obssupnodeStrategy(node)),
      ",\"parent_id\":",
      al_str(acr_observer__obssupnodeParentId(node)),
      ",\"restarts\":",
      al_str(acr_observer__obssupnodeRestarts(node)),
      ",\"health\":",
      acr_observer__jsonStr(acr_observer__obssupnodeHealth(node)),
      ",\"children\":",
      acr_observer__supChildProcsJson(acr_observer__obssupnodeChildren(node), procs, null),
      ",\"sub_supervisors\":",
      subJson,
      "}"
    ]
  );
}

/** Serialize a list of supervisor nodes into a JSON array string. */
// local
/** @param {readonly AcrObserver__ObsSupNode[]} nodes @param {readonly AcrObserver__ObsSupNode[]} allSups @param {ReadonlyMap<bigint, AcrObserver__ObsProcess>} procs @param {bigint} depth @param {readonly string[]} acc @returns {string} */
function acr_observer__supListToJson(nodes, allSups, procs, depth, acc) {
  if ((nodes === null)) {
    return ("[" + acr_observer__joinStr(reverse(acc), ",") + "]");
  } else {
    return acr_observer__supListToJson(tail(nodes), allSups, procs, depth, cons(acr_observer__supNodeToJson(head(nodes), allSups, procs, depth), acc));
  }
}

/** Serialize the full supervisor topology starting from root supervisors (parent-id == 0). */
// local
/** @param {AcrObserver__ObsState} st @returns {string} */
function acr_observer__treeToJson(st) {
  const allSups = acr_observer__stateSupervisors(st);
  const roots = acr_observer__filterChildSups(allSups, 0n, null);
  return acr_observer__supListToJson(roots, allSups, acr_observer__obsstateProcs(st), 16n, null);
}

/** Serialize a full live snapshot JSON object for WebSocket initial sync and dashboard refresh. */
// local
/** @param {AcrObserver__ObsState} st @param {bigint} nowMs @returns {string} */
function acr_observer__snapshotToJson(st, nowMs) {
  const opts = acr_observer__obsstateOpts(st);
  const sum_2 = acr_observer__computeSummary(st, nowMs);
  const ps = acr_observer__stateProcesses(st);
  const evs = acr_observer__ringToList(acr_observer__obsstateRing(st));
  return bytesConcat(
    [
      "{\"type\":\"snapshot\",\"summary\":",
      acr_observer__summaryToJson(sum_2, acr_observer__obsoptsNodeName(opts), acr_observer__obsoptsAllowKill(opts)),
      ",\"processes\":",
      acr_observer__processesToJsonLoop(ps, nowMs, null),
      ",\"tree\":",
      acr_observer__treeToJson(st),
      ",\"events\":",
      acr_observer__eventsToJsonLoop(evs, null),
      "}"
    ]
  );
}

/** Safely send a command to a WS pusher actor, catching mailbox-full errors without crashing engine. */
// local
/** @param {Pid<AcrObserver__WsSubCmd>} sub @param {AcrObserver__WsSubCmd} msg @caps (!actors !try) @returns {boolean} */
function acr_observer__trySendWs(sub, msg) {
  const r = xaTry(
    (() => {
      send(sub, msg);
      return true;
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Safely send a reply to an RPC caller without letting a full caller mailbox crash the engine. */
// local
/** @param {Pid<AcrObserver__ObsReply>} replyTo @param {AcrObserver__ObsReply} rep @caps (!actors !try) @returns {boolean} */
function acr_observer__trySendReply(replyTo, rep) {
  const r = xaTry(
    (() => {
      send(replyTo, rep);
      return true;
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Safely send a command to the observer engine actor, returning nil if send raises. */
// local
/** @param {Pid<AcrObserver__ObsCmd>} engine @param {AcrObserver__ObsCmd} cmd @caps (!actors !try) @returns {boolean} */
function acr_observer__trySendEngine(engine, cmd) {
  const r = xaTry(
    (() => {
      send(engine, cmd);
      return true;
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Non-blocking bounded broadcast to WS subscribers: drops past 64 in-flight and auto-detaches failed sends. */
// local
/** @param {readonly Pid<AcrObserver__WsSubCmd>[]} keys @param {ReadonlyMap<Pid<AcrObserver__WsSubCmd>, bigint>} subs @param {string} payload @caps (!actors !try) @returns {ReadonlyMap<Pid<AcrObserver__WsSubCmd>, bigint>} */
function acr_observer__wsBroadcastLoop(keys, subs, payload) {
  if ((keys === null)) {
    return subs;
  } else {
    const sub = head(keys);
    const inflight = al_map_get_or(subs, sub, 0n);
    if ((inflight >= 64n)) {
      return acr_observer__wsBroadcastLoop(tail(keys), subs, payload);
    } else if (al_truthy(acr_observer__trySendWs(sub, AcrObserver__WsPushJson(payload)))) {
      return acr_observer__wsBroadcastLoop(tail(keys), mapPut(subs, sub, al_wrap((inflight + 1n))), payload);
    } else {
      return acr_observer__wsBroadcastLoop(tail(keys), mapDel(subs, sub), payload);
    }
  }
}

/** Broadcast a newly recorded event to all WS clients, returning the updated subscriber map. */
// local
/** @param {AcrObserver__ObsState} st @param {AcrObserver__ObsEvent} ev @caps (!actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__broadcastEvent(st, ev) {
  const subs = acr_observer__obsstateWsSubs(st);
  if ((al_len(subs) === 0n)) {
    return st;
  } else {
    const subs1 = acr_observer__wsBroadcastLoop(mapKeys(subs), subs, ("{\"type\":\"event\",\"event\":" + acr_observer__eventToJson(ev) + "}"));
    return acr_observer__obsstateWithWsSubs(st, subs1);
  }
}

/** Send WsSubStop to all attached WebSocket subscriber actors during observer shutdown. */
// local
/** @param {readonly Pid<AcrObserver__WsSubCmd>[]} subs @caps (!actors !try) @returns {boolean} */
function acr_observer__wsStopAllLoop(subs) {
  if ((subs === null)) {
    return true;
  } else {
    acr_observer__trySendWs(head(subs), AcrObserver__WsSubStop());
    return acr_observer__wsStopAllLoop(tail(subs));
  }
}

/** Erase a caller's actor protocol parameter into ObsTargetPid for monitor-only storage. */
// local
/** @template M @param {Pid<M>} p @returns {AcrObserver__ObsTargetPid} */
function acr_observer__asTargetPid(p) {
  const erased = ((0n === 1n) ? sym("p") : p);
  return erased;
}

/** Reinterpret an observed handle as a WsSubCmd key solely for map membership cleanup on DOWN. */
// local
/** @param {AcrObserver__ObsTargetPid} p @returns {Pid<AcrObserver__WsSubCmd>} */
function acr_observer__asWsSubKey(p) {
  const erased = ((0n === 1n) ? sym("p") : p);
  return erased;
}

/**
 * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
 * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} ref @caps !actors @returns {boolean} */
function acr_observer____acr_rt_demonitor(ref) {
  const _s = self();
  if (al_truthy(pidp(_s))) {
    return al_bool((ref >= 0n));
  } else {
    return null;
  }
}

/** Return t iff target belongs to a remote cluster node rather than my-node. */
// local
/** @param {AcrObserver__ObsTargetPid} target @param {bigint} myNode @returns {boolean} */
function acr_observer__isRemotePidP(target, myNode) {
  const parts = acr_observer__parsePidParts(target);
  const dstNode = head(parts);
  return (al_bool((dstNode > 0n)) && al_bool((!(dstNode === myNode))));
}

/** Return t iff target is still referenced by processes, supervisors, or active WS subscribers. */
// local
/** @param {AcrObserver__ObsState} st @param {AcrObserver__ObsTargetPid} target @returns {boolean} */
function acr_observer__targetStillTrackedP(st, target) {
  return (
    al_bool(acr_observer__obsstatePidToId(st).has(target)) ||
    (
      al_bool(acr_observer__obsstateSupPidToId(st).has(target)) ||
      al_bool(acr_observer__obsstateWsSubs(st).has(acr_observer__asWsSubKey(target)))
    )
  );
}

/** Install at most one active watch for target: local link (ref 0) or remote monitor (ref > 0). */
// local
/** @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} mon @param {AcrObserver__ObsTargetPid} target @param {bigint} myNode @caps !actors @returns {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} */
function acr_observer__ensureMonitored(mon, target, myNode) {
  if (mon.has(target)) {
    return mon;
  } else if (al_truthy(acr_observer__isRemotePidP(target, myNode))) {
    const mref = monitor(target);
    return mapPut(mon, target, (numberp(mref) ? al_wrap((mref + 0n)) : 0n));
  } else {
    sup.link(target);
    return mapPut(mon, target, 0n);
  }
}

/** Remove runtime watch and monitored map entry for target (unlink for local, demonitor for remote). */
// local
/** @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} mon @param {AcrObserver__ObsTargetPid} target @caps !actors @returns {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} */
function acr_observer__unwatchTarget(mon, target) {
  if ((!mon.has(target))) {
    return mon;
  } else {
    const mref = mon.get(target);
    if ((mref > 0n)) {
      acr_observer____acr_rt_demonitor(mref);
    } else {
      sup.unlink(target);
    }
    return mapDel(mon, target);
  }
}

/** Tear down all active runtime watches on observer engine shutdown so no linked target gets exit notices. */
// local
/** @param {readonly AcrObserver__ObsTargetPid[]} ks @param {ReadonlyMap<AcrObserver__ObsTargetPid, bigint>} mon @caps !actors @returns {boolean} */
function acr_observer__unwatchAllLoop(ks, mon) {
  if ((ks === null)) {
    return true;
  } else {
    const k = head(ks);
    if (mon.has(k)) {
      const mref = mon.get(k);
      if ((mref > 0n)) {
        acr_observer____acr_rt_demonitor(mref);
      } else {
        sup.unlink(k);
      }
    }
    return acr_observer__unwatchAllLoop(tail(ks), mon);
  }
}

/** Handle a local (exit/down p reason) or remote (:DOWN ref p reason) notice for actors, supervisors, or WS subs. */
// local
/** @param {AcrObserver__ObsState} st @param {AcrObserver__ObsTargetPid} deadPid @param {string} reason @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleDownNotice(st, deadPid, reason) {
  const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
  const rstr = acr_observer__reasonToStr(reason);
  const isCrash = (al_bool((!(al_eq(reason, sym("normal"))))) && al_bool((!(al_eq(reason, sym("shutdown"))))));
  const mon0 = acr_observer__obsstateMonitored(st);
  const mon1 = (mon0.has(deadPid) ? acr_observer__unwatchTarget(mon0, deadPid) : mon0);
  const subs0 = acr_observer__obsstateWsSubs(st);
  const subKey = acr_observer__asWsSubKey(deadPid);
  const subs1 = (subs0.has(subKey) ? mapDel(subs0, subKey) : subs0);
  const st0 = acr_observer__obsstateWithMonitored(acr_observer__obsstateWithWsSubs(st, subs1), mon1);
  const p2id = acr_observer__obsstatePidToId(st0);
  const procs0 = acr_observer__obsstateProcs(st0);
  const st1 = (
    p2id.has(deadPid)
      ? (() => {
        const id = p2id.get(deadPid);
        if (procs0.has(id)) {
          const p = procs0.get(id);
          const wasAlive = al_eq(acr_observer__obsprocessStatus(p), sym("alive"));
          if ((!al_truthy(wasAlive))) {
            return st0;
          } else {
            const p2 = acr_observer__makeObsprocess(
              acr_observer__obsprocessId(p),
              acr_observer__obsprocessPid(p),
              acr_observer__obsprocessName(p),
              sym("dead"),
              acr_observer__obsprocessRole(p),
              acr_observer__obsprocessTags(p),
              acr_observer__obsprocessMsgCount(p),
              acr_observer__obsprocessLatencyUs(p),
              acr_observer__obsprocessRegisteredMs(p),
              nowMs,
              rstr
            );
            const dq = acr_observer__evictDeadLoop(mapPut(procs0, id, p2), p2id, acr_observer__obsstateDeadHead(st0), cons(id, acr_observer__obsstateDeadTail(st0)), al_wrap((acr_observer__obsstateDeadCount(st0) + 1n)), al_wrap((acr_observer__obsstateDeadQLen(st0) + 1n)), acr_observer__obsstateMaxDead(st0));
            const evKind = (al_truthy(isCrash) ? "crash" : "exit");
            const pr = acr_observer__ringPush(acr_observer__obsstateRing(st0), nowMs, evKind, id, acr_observer__obsprocessName(p), rstr, 0n);
            const newCrashes = (
              al_truthy(isCrash)
                ? al_wrap((acr_observer__obsstateCrashes(st0) + 1n))
                : acr_observer__obsstateCrashes(st0)
            );
            const nextSt = acr_observer__makeObsstate(
              acr_observer__obsstateStartNs(st0),
              acr_observer__obsstateOpts(st0),
              acr_observer__obsstateHttpPort(st0),
              acr_observer__obsstateMyNode(st0),
              acr_observer__obsstateNextId(st0),
              acr_observer__obsstateNextSupId(st0),
              acr_observer__deadqueueProcs(dq),
              acr_observer__deadqueueP2id(dq),
              mon1,
              acr_observer__deadqueueHead(dq),
              acr_observer__deadqueueTail(dq),
              acr_observer__deadqueueCount(dq),
              acr_observer__deadqueueQLen(dq),
              acr_observer__obsstateMaxDead(st0),
              acr_observer__obsstateSups(st0),
              acr_observer__obsstateSupPidToId(st0),
              acr_observer__obsstateSupDeadHead(st0),
              acr_observer__obsstateSupDeadTail(st0),
              acr_observer__obsstateSupDeadCount(st0),
              acr_observer__obsstateSupDeadQLen(st0),
              acr_observer__obsstateMaxDeadSups(st0),
              head(pr),
              acr_observer__obsstateTotalMessages(st0),
              newCrashes,
              subs1
            );
            return acr_observer__broadcastEvent(nextSt, tail(pr));
          }
        } else {
          return st0;
        }
      })()
      : st0
  );
  const sp2id = acr_observer__obsstateSupPidToId(st1);
  const sups0 = acr_observer__obsstateSups(st1);
  if (sp2id.has(deadPid)) {
    const sid = sp2id.get(deadPid);
    if (sups0.has(sid)) {
      const sn = sups0.get(sid);
      if (al_equal(acr_observer__obssupnodeHealth(sn), "dead")) {
        return st1;
      } else {
        const sn2 = acr_observer__obssupnodeWithHealth(sn, "dead");
        const sdq = acr_observer__evictDeadSupsLoop(mapPut(sups0, sid, sn2), sp2id, acr_observer__obsstateSupDeadHead(st1), cons(sid, acr_observer__obsstateSupDeadTail(st1)), al_wrap((acr_observer__obsstateSupDeadCount(st1) + 1n)), al_wrap((acr_observer__obsstateSupDeadQLen(st1) + 1n)), acr_observer__obsstateMaxDeadSups(st1));
        const pr = acr_observer__ringPush(acr_observer__obsstateRing(st1), nowMs, (al_truthy(isCrash) ? "crash" : "exit"), sid, acr_observer__obssupnodeName(sn), ("supervisor:" + rstr), 0n);
        const nextSt = acr_observer__makeObsstate(
          acr_observer__obsstateStartNs(st1),
          acr_observer__obsstateOpts(st1),
          acr_observer__obsstateHttpPort(st1),
          acr_observer__obsstateMyNode(st1),
          acr_observer__obsstateNextId(st1),
          acr_observer__obsstateNextSupId(st1),
          acr_observer__obsstateProcs(st1),
          acr_observer__obsstatePidToId(st1),
          acr_observer__obsstateMonitored(st1),
          acr_observer__obsstateDeadHead(st1),
          acr_observer__obsstateDeadTail(st1),
          acr_observer__obsstateDeadCount(st1),
          acr_observer__obsstateDeadQLen(st1),
          acr_observer__obsstateMaxDead(st1),
          acr_observer__supdeadqueueSups(sdq),
          acr_observer__supdeadqueueSp2id(sdq),
          acr_observer__supdeadqueueHead(sdq),
          acr_observer__supdeadqueueTail(sdq),
          acr_observer__supdeadqueueCount(sdq),
          acr_observer__supdeadqueueQLen(sdq),
          acr_observer__obsstateMaxDeadSups(st1),
          head(pr),
          acr_observer__obsstateTotalMessages(st1),
          acr_observer__obsstateCrashes(st1),
          acr_observer__obsstateWsSubs(st1)
        );
        return acr_observer__broadcastEvent(nextSt, tail(pr));
      }
    } else {
      return st1;
    }
  } else {
    return st1;
  }
}

/** Handle ObsReg: assign/update process entry, deduplicate watches, preserve dead status on re-reg. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @param {string} name @param {string} role @param {readonly string[]} tags @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleReg(st, replyTo, ref, target, name, role, tags) {
  const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
  const p2id = acr_observer__obsstatePidToId(st);
  const procs0 = acr_observer__obsstateProcs(st);
  const existing = al_bool(p2id.has(target));
  const id = (al_truthy(existing) ? p2id.get(target) : acr_observer__obsstateNextId(st));
  const nextId = (al_truthy(existing) ? acr_observer__obsstateNextId(st) : al_wrap((id + 1n)));
  const oldP = ((al_truthy(existing) && procs0.has(id)) ? procs0.get(id) : null);
  const wasDead = (
    al_bool((!(oldP === null))) &&
    al_bool((!(al_eq(acr_observer__obsprocessStatus(oldP), sym("alive")))))
  );
  const proc = (
    al_truthy(wasDead)
      ? acr_observer__makeObsprocess(
        id,
        target,
        name,
        sym("dead"),
        role,
        tags,
        acr_observer__obsprocessMsgCount(oldP),
        acr_observer__obsprocessLatencyUs(oldP),
        acr_observer__obsprocessRegisteredMs(oldP),
        acr_observer__obsprocessExitedMs(oldP),
        acr_observer__obsprocessExitReason(oldP)
      )
      : acr_observer__makeObsprocess(id, target, name, sym("alive"), role, tags, 0n, 0n, nowMs, 0n, "")
  );
  const mon1 = (
    al_truthy(wasDead)
      ? acr_observer__obsstateMonitored(st)
      : acr_observer__ensureMonitored(acr_observer__obsstateMonitored(st), target, acr_observer__obsstateMyNode(st))
  );
  const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, "register", id, name, role, 0n);
  const st1 = acr_observer__makeObsstate(
    acr_observer__obsstateStartNs(st),
    acr_observer__obsstateOpts(st),
    acr_observer__obsstateHttpPort(st),
    acr_observer__obsstateMyNode(st),
    nextId,
    acr_observer__obsstateNextSupId(st),
    mapPut(procs0, id, proc),
    mapPut(p2id, target, id),
    mon1,
    acr_observer__obsstateDeadHead(st),
    acr_observer__obsstateDeadTail(st),
    acr_observer__obsstateDeadCount(st),
    acr_observer__obsstateDeadQLen(st),
    acr_observer__obsstateMaxDead(st),
    acr_observer__obsstateSups(st),
    acr_observer__obsstateSupPidToId(st),
    acr_observer__obsstateSupDeadHead(st),
    acr_observer__obsstateSupDeadTail(st),
    acr_observer__obsstateSupDeadCount(st),
    acr_observer__obsstateSupDeadQLen(st),
    acr_observer__obsstateMaxDeadSups(st),
    head(pr),
    acr_observer__obsstateTotalMessages(st),
    acr_observer__obsstateCrashes(st),
    acr_observer__obsstateWsSubs(st)
  );
  const nextSt = acr_observer__broadcastEvent(st1, tail(pr));
  acr_observer__trySendReply(replyTo, AcrObserver__ObsIdReply(ref, id));
  return nextSt;
}

/** Handle ObsUnreg: remove target from registry, compact dead queue, and release runtime watch if unused. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleUnreg(st, replyTo, ref, target) {
  const p2id = acr_observer__obsstatePidToId(st);
  if ((!p2id.has(target))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, null));
    return st;
  } else {
    const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
    const id = p2id.get(target);
    const procs0 = acr_observer__obsstateProcs(st);
    const hasP = al_bool(procs0.has(id));
    const oldP = (al_truthy(hasP) ? procs0.get(id) : null);
    const pname = ((oldP === null) ? "" : acr_observer__obsprocessName(oldP));
    const wasDead = (
      al_bool((!(oldP === null))) &&
      al_bool((!(al_eq(acr_observer__obsprocessStatus(oldP), sym("alive")))))
    );
    const dc1 = (
      (al_truthy(wasDead) && (acr_observer__obsstateDeadCount(st) > 0n))
        ? al_wrap((acr_observer__obsstateDeadCount(st) - 1n))
        : acr_observer__obsstateDeadCount(st)
    );
    const procs1 = (al_truthy(hasP) ? mapDel(procs0, id) : procs0);
    const p2id1 = mapDel(p2id, target);
    const dq = acr_observer__compactDeadQueue(procs1, p2id1, acr_observer__obsstateDeadHead(st), acr_observer__obsstateDeadTail(st), dc1, acr_observer__obsstateDeadQLen(st), acr_observer__obsstateMaxDead(st));
    const stillTracked = (
      al_bool(acr_observer__obsstateSupPidToId(st).has(target)) ||
      al_bool(acr_observer__obsstateWsSubs(st).has(acr_observer__asWsSubKey(target)))
    );
    const mon1 = (
      al_truthy(stillTracked)
        ? acr_observer__obsstateMonitored(st)
        : acr_observer__unwatchTarget(acr_observer__obsstateMonitored(st), target)
    );
    const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, "unregister", id, pname, "unregistered", 0n);
    const st1 = acr_observer__makeObsstate(
      acr_observer__obsstateStartNs(st),
      acr_observer__obsstateOpts(st),
      acr_observer__obsstateHttpPort(st),
      acr_observer__obsstateMyNode(st),
      acr_observer__obsstateNextId(st),
      acr_observer__obsstateNextSupId(st),
      acr_observer__deadqueueProcs(dq),
      acr_observer__deadqueueP2id(dq),
      mon1,
      acr_observer__deadqueueHead(dq),
      acr_observer__deadqueueTail(dq),
      acr_observer__deadqueueCount(dq),
      acr_observer__deadqueueQLen(dq),
      acr_observer__obsstateMaxDead(st),
      acr_observer__obsstateSups(st),
      acr_observer__obsstateSupPidToId(st),
      acr_observer__obsstateSupDeadHead(st),
      acr_observer__obsstateSupDeadTail(st),
      acr_observer__obsstateSupDeadCount(st),
      acr_observer__obsstateSupDeadQLen(st),
      acr_observer__obsstateMaxDeadSups(st),
      head(pr),
      acr_observer__obsstateTotalMessages(st),
      acr_observer__obsstateCrashes(st),
      acr_observer__obsstateWsSubs(st)
    );
    const nextSt = acr_observer__broadcastEvent(st1, tail(pr));
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
    return nextSt;
  }
}

/** Handle ObsMetric: update message count and latency sample for target actor and global counter. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} target @param {bigint} msgDelta @param {bigint} latencyUs @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleMetric(st, replyTo, ref, target, msgDelta, latencyUs) {
  const p2id = acr_observer__obsstatePidToId(st);
  if ((!p2id.has(target))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, null));
    return st;
  } else {
    const id = p2id.get(target);
    const procs0 = acr_observer__obsstateProcs(st);
    if ((!procs0.has(id))) {
      acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, null));
      return st;
    } else {
      const p = procs0.get(id);
      const delta = ((msgDelta < 0n) ? 0n : msgDelta);
      const lat = ((latencyUs < 0n) ? 0n : latencyUs);
      const p2 = acr_observer__makeObsprocess(
        acr_observer__obsprocessId(p),
        acr_observer__obsprocessPid(p),
        acr_observer__obsprocessName(p),
        acr_observer__obsprocessStatus(p),
        acr_observer__obsprocessRole(p),
        acr_observer__obsprocessTags(p),
        al_wrap((acr_observer__obsprocessMsgCount(p) + delta)),
        ((lat > 0n) ? lat : acr_observer__obsprocessLatencyUs(p)),
        acr_observer__obsprocessRegisteredMs(p),
        acr_observer__obsprocessExitedMs(p),
        acr_observer__obsprocessExitReason(p)
      );
      const nextSt = acr_observer__obsstateWithTotalMessages(
        acr_observer__obsstateWithProcs(st, mapPut(procs0, id, p2)),
        al_wrap((acr_observer__obsstateTotalMessages(st) + delta))
      );
      acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
      return nextSt;
    }
  }
}

/** Handle ObsRecordEvent: append a custom trace or latency event to the bounded ring buffer. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {string} kind @param {bigint} pidId @param {string} name @param {string} detail @param {bigint} latencyUs @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleRecordEvent(st, replyTo, ref, kind, pidId, name, detail, latencyUs) {
  const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
  const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, kind, pidId, name, detail, latencyUs);
  const nextSt = acr_observer__broadcastEvent(acr_observer__obsstateWithRing(st, head(pr)), tail(pr));
  acr_observer__trySendReply(replyTo, AcrObserver__ObsIdReply(ref, acr_observer__obseventSeq(tail(pr))));
  return nextSt;
}

/** Handle ObsRegSup: register or update a supervisor node, deduplicate watches, preserve dead status on re-reg. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} supPid @param {string} name @param {string} strategy @param {bigint} parentId @param {readonly bigint[]} children @param {bigint} restarts @param {string} health @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleRegSup(st, replyTo, ref, supPid, name, strategy, parentId, children, restarts, health) {
  const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
  const sp2id = acr_observer__obsstateSupPidToId(st);
  const sups0 = acr_observer__obsstateSups(st);
  const existing = al_bool(sp2id.has(supPid));
  const sid = (al_truthy(existing) ? sp2id.get(supPid) : acr_observer__obsstateNextSupId(st));
  const nextSid = (al_truthy(existing) ? acr_observer__obsstateNextSupId(st) : al_wrap((sid + 1n)));
  const oldSn = ((al_truthy(existing) && sups0.has(sid)) ? sups0.get(sid) : null);
  const wasDead = (al_bool((!(oldSn === null))) && al_equal(acr_observer__obssupnodeHealth(oldSn), "dead"));
  const node = acr_observer__makeObssupnode(
    sid,
    supPid,
    name,
    strategy,
    parentId,
    children,
    restarts,
    (al_truthy(wasDead) ? "dead" : health)
  );
  const mon1 = (
    al_truthy(wasDead)
      ? acr_observer__obsstateMonitored(st)
      : acr_observer__ensureMonitored(acr_observer__obsstateMonitored(st), supPid, acr_observer__obsstateMyNode(st))
  );
  const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, "supervisor", sid, name, strategy, 0n);
  const st1 = acr_observer__makeObsstate(
    acr_observer__obsstateStartNs(st),
    acr_observer__obsstateOpts(st),
    acr_observer__obsstateHttpPort(st),
    acr_observer__obsstateMyNode(st),
    acr_observer__obsstateNextId(st),
    nextSid,
    acr_observer__obsstateProcs(st),
    acr_observer__obsstatePidToId(st),
    mon1,
    acr_observer__obsstateDeadHead(st),
    acr_observer__obsstateDeadTail(st),
    acr_observer__obsstateDeadCount(st),
    acr_observer__obsstateDeadQLen(st),
    acr_observer__obsstateMaxDead(st),
    mapPut(sups0, sid, node),
    mapPut(sp2id, supPid, sid),
    acr_observer__obsstateSupDeadHead(st),
    acr_observer__obsstateSupDeadTail(st),
    acr_observer__obsstateSupDeadCount(st),
    acr_observer__obsstateSupDeadQLen(st),
    acr_observer__obsstateMaxDeadSups(st),
    head(pr),
    acr_observer__obsstateTotalMessages(st),
    acr_observer__obsstateCrashes(st),
    acr_observer__obsstateWsSubs(st)
  );
  const nextSt = acr_observer__broadcastEvent(st1, tail(pr));
  acr_observer__trySendReply(replyTo, AcrObserver__ObsIdReply(ref, sid));
  return nextSt;
}

/** Handle ObsUnregSup: remove a supervisor node, compact dead-sup queue, and release runtime watch if unused. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {AcrObserver__ObsTargetPid} supPid @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleUnregSup(st, replyTo, ref, supPid) {
  const sp2id = acr_observer__obsstateSupPidToId(st);
  if ((!sp2id.has(supPid))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, null));
    return st;
  } else {
    const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
    const sid = sp2id.get(supPid);
    const sups0 = acr_observer__obsstateSups(st);
    const hasSn = al_bool(sups0.has(sid));
    const oldSn = (al_truthy(hasSn) ? sups0.get(sid) : null);
    const sname = ((oldSn === null) ? "" : acr_observer__obssupnodeName(oldSn));
    const wasDead = (al_bool((!(oldSn === null))) && al_equal(acr_observer__obssupnodeHealth(oldSn), "dead"));
    const sdc1 = (
      (al_truthy(wasDead) && (acr_observer__obsstateSupDeadCount(st) > 0n))
        ? al_wrap((acr_observer__obsstateSupDeadCount(st) - 1n))
        : acr_observer__obsstateSupDeadCount(st)
    );
    const sups1 = (al_truthy(hasSn) ? mapDel(sups0, sid) : sups0);
    const sp2id1 = mapDel(sp2id, supPid);
    const sdq = acr_observer__compactDeadSupQueue(sups1, sp2id1, acr_observer__obsstateSupDeadHead(st), acr_observer__obsstateSupDeadTail(st), sdc1, acr_observer__obsstateSupDeadQLen(st), acr_observer__obsstateMaxDeadSups(st));
    const stillTracked = (
      al_bool(acr_observer__obsstatePidToId(st).has(supPid)) ||
      al_bool(acr_observer__obsstateWsSubs(st).has(acr_observer__asWsSubKey(supPid)))
    );
    const mon1 = (
      al_truthy(stillTracked)
        ? acr_observer__obsstateMonitored(st)
        : acr_observer__unwatchTarget(acr_observer__obsstateMonitored(st), supPid)
    );
    const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, "unregister-supervisor", sid, sname, "unregistered", 0n);
    const st1 = acr_observer__makeObsstate(
      acr_observer__obsstateStartNs(st),
      acr_observer__obsstateOpts(st),
      acr_observer__obsstateHttpPort(st),
      acr_observer__obsstateMyNode(st),
      acr_observer__obsstateNextId(st),
      acr_observer__obsstateNextSupId(st),
      acr_observer__obsstateProcs(st),
      acr_observer__obsstatePidToId(st),
      mon1,
      acr_observer__obsstateDeadHead(st),
      acr_observer__obsstateDeadTail(st),
      acr_observer__obsstateDeadCount(st),
      acr_observer__obsstateDeadQLen(st),
      acr_observer__obsstateMaxDead(st),
      acr_observer__supdeadqueueSups(sdq),
      acr_observer__supdeadqueueSp2id(sdq),
      acr_observer__supdeadqueueHead(sdq),
      acr_observer__supdeadqueueTail(sdq),
      acr_observer__supdeadqueueCount(sdq),
      acr_observer__supdeadqueueQLen(sdq),
      acr_observer__obsstateMaxDeadSups(st),
      head(pr),
      acr_observer__obsstateTotalMessages(st),
      acr_observer__obsstateCrashes(st),
      acr_observer__obsstateWsSubs(st)
    );
    const nextSt = acr_observer__broadcastEvent(st1, tail(pr));
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
    return nextSt;
  }
}

/** Handle ObsRecordRestart: increment supervisor restart counter and append a restart event. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {bigint} supId @param {string} detail @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleRecordRestart(st, replyTo, ref, supId, detail) {
  const sups0 = acr_observer__obsstateSups(st);
  if ((!sups0.has(supId))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, null));
    return st;
  } else {
    const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
    const sn = sups0.get(supId);
    const sn2 = acr_observer__obssupnodeWithRestarts(sn, al_wrap((acr_observer__obssupnodeRestarts(sn) + 1n)));
    const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, "restart", supId, acr_observer__obssupnodeName(sn), detail, 0n);
    const st1 = acr_observer__obsstateWithRing(
      acr_observer__obsstateWithSups(st, mapPut(sups0, supId, sn2)),
      head(pr)
    );
    const nextSt = acr_observer__broadcastEvent(st1, tail(pr));
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
    return nextSt;
  }
}

/** Handle ObsKillById: enforce allow-kill, Origin match, and forbid killing main/remote/engine PIDs. */
// local
/** @param {AcrObserver__ObsState} st @param {Pid<AcrObserver__ObsReply>} replyTo @param {bigint} ref @param {bigint} id @param {string} origin @caps (!io !actors !try) @returns {AcrObserver__ObsState} */
function acr_observer__handleKillById(st, replyTo, ref, id, origin) {
  if ((!al_truthy(acr_observer__obsoptsAllowKill(acr_observer__obsstateOpts(st))))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"kill_disabled\"}"));
    return st;
  } else if ((!(al_truthy(acr_observer__allowedOriginP(origin, acr_observer__obsstateHttpPort(st)))))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"forbidden_origin\"}"));
    return st;
  } else if ((!acr_observer__obsstateProcs(st).has(id))) {
    acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 404n, "{\"ok\":false,\"error\":\"not_found\"}"));
    return st;
  } else {
    const p = acr_observer__obsstateProcs(st).get(id);
    const target = acr_observer__obsprocessPid(p);
    const parts = acr_observer__parsePidParts(target);
    const dstNode = head(parts);
    const dstLocal = tail(parts);
    const myNode = acr_observer__obsstateMyNode(st);
    if ((!(al_eq(acr_observer__obsprocessStatus(p), sym("alive"))))) {
      acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 409n, "{\"ok\":false,\"error\":\"already_dead\"}"));
      return st;
    } else if (((dstNode > 0n) && (!(dstNode === myNode)))) {
      acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 400n, "{\"ok\":false,\"error\":\"cannot_kill_remote\"}"));
      return st;
    } else if ((dstLocal === 1n)) {
      acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"cannot_kill_main\"}"));
      return st;
    } else if (al_equal(target, acr_observer__asTargetPid(self()))) {
      acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"cannot_kill_observer\"}"));
      return st;
    } else {
      const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
      const _k = sup.exitActor(target, sym("kill"));
      const pr = acr_observer__ringPush(acr_observer__obsstateRing(st), nowMs, "kill", id, acr_observer__obsprocessName(p), "api_kill", 0n);
      const nextSt = acr_observer__broadcastEvent(acr_observer__obsstateWithRing(st, head(pr)), tail(pr));
      acr_observer__trySendReply(replyTo, AcrObserver__ObsKillReply(
        ref,
        200n,
        ("{\"ok\":true,\"killed_id\":" + al_str(id) + ",\"name\":" + acr_observer__jsonStr(acr_observer__obsprocessName(p)) + "}")
      ));
      return nextSt;
    }
  }
}

/** Main tail-recursive observer engine actor loop using recv-match TCO for O(1) stack. */
// local
/** @param {AcrObserver__ObsState} st @caps (!io !actors !try) @returns {string} */
function acr_observer__obsEngineLoop(st) {
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if ((al_truthy(pidp(p)) && symbolp(reason))) {
      return acr_observer__obsEngineLoop(acr_observer__handleDownNotice(st, p, reason));
    } else {
      return acr_observer__obsEngineLoop(st);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if ((al_truthy(pidp(p)) && symbolp(reason))) {
      return acr_observer__obsEngineLoop(acr_observer__handleDownNotice(st, p, reason));
    } else {
      return acr_observer__obsEngineLoop(st);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym(":down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (isPair(tail(tail(tail(__xar_msg)))) && true && (tail(tail(tail(tail(__xar_msg)))) === null)))))) {
    const _ref = head(tail(__xar_msg));
    const p = head(tail(tail(__xar_msg)));
    const reason = head(tail(tail(tail(__xar_msg))));
    if ((al_truthy(pidp(p)) && symbolp(reason))) {
      return acr_observer__obsEngineLoop(acr_observer__handleDownNotice(st, p, reason));
    } else {
      return acr_observer__obsEngineLoop(st);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsSetHttpPort")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const port = __xar_msg.port;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
    return acr_observer__obsEngineLoop(acr_observer__obsstateWithHttpPort(st, port));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetHttpPort")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsIdReply(ref, acr_observer__obsstateHttpPort(st)));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsReg")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const target = __xar_msg.target;
    const name = __xar_msg.name;
    const role = __xar_msg.role;
    const tags = __xar_msg.tags;
    return acr_observer__obsEngineLoop(acr_observer__handleReg(st, replyTo, ref, target, name, role, tags));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsUnreg")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const target = __xar_msg.target;
    return acr_observer__obsEngineLoop(acr_observer__handleUnreg(st, replyTo, ref, target));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsMetric")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const target = __xar_msg.target;
    const msgDelta = __xar_msg.msgDelta;
    const latencyUs = __xar_msg.latencyUs;
    return acr_observer__obsEngineLoop(acr_observer__handleMetric(st, replyTo, ref, target, msgDelta, latencyUs));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsRecordEvent")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const kind = __xar_msg.kind;
    const pidId = __xar_msg.pidId;
    const name = __xar_msg.name;
    const detail = __xar_msg.detail;
    const latencyUs = __xar_msg.latencyUs;
    return acr_observer__obsEngineLoop(acr_observer__handleRecordEvent(st, replyTo, ref, kind, pidId, name, detail, latencyUs));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetProcesses")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsProcessesReply(ref, acr_observer__stateProcesses(st)));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetProcessInfo")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const target = __xar_msg.target;
    {
      const p2id = acr_observer__obsstatePidToId(st);
      if (p2id.has(target)) {
        const id = p2id.get(target);
        acr_observer__trySendReply(replyTo, AcrObserver__ObsProcInfoReply(
          ref,
          (acr_observer__obsstateProcs(st).has(id) ? acr_observer__obsstateProcs(st).get(id) : null)
        ));
      } else {
        acr_observer__trySendReply(replyTo, AcrObserver__ObsProcInfoReply(ref, null));
      }
    }
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetSummary")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    {
      const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
      acr_observer__trySendReply(replyTo, AcrObserver__ObsSummaryReply(ref, acr_observer__computeSummary(st, nowMs)));
    }
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetInternals")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsInternalsReply(
      ref,
      acr_observer__makeObsinternals(
        acr_observer__obsstateDeadQLen(st),
        acr_observer__obsstateSupDeadCount(st),
        acr_observer__obsstateSupDeadQLen(st),
        al_len(acr_observer__obsstateMonitored(st))
      )
    ));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsRegSup")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const supPid = __xar_msg.supPid;
    const name = __xar_msg.name;
    const strategy = __xar_msg.strategy;
    const parentId = __xar_msg.parentId;
    const children = __xar_msg.children;
    const restarts = __xar_msg.restarts;
    const health = __xar_msg.health;
    return acr_observer__obsEngineLoop(acr_observer__handleRegSup(st, replyTo, ref, supPid, name, strategy, parentId, children, restarts, health));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsUnregSup")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const supPid = __xar_msg.supPid;
    return acr_observer__obsEngineLoop(acr_observer__handleUnregSup(st, replyTo, ref, supPid));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsRecordRestart")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const supId = __xar_msg.supId;
    const detail = __xar_msg.detail;
    return acr_observer__obsEngineLoop(acr_observer__handleRecordRestart(st, replyTo, ref, supId, detail));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetTree")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsTreeReply(ref, acr_observer__stateSupervisors(st)));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetEvents")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsEventsReply(ref, acr_observer__ringToList(acr_observer__obsstateRing(st))));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetSnapshotJson")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    {
      const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
      acr_observer__trySendReply(replyTo, AcrObserver__ObsJsonReply(ref, acr_observer__snapshotToJson(st, nowMs)));
    }
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetSummaryJson")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    {
      const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
      const opts = acr_observer__obsstateOpts(st);
      acr_observer__trySendReply(replyTo, AcrObserver__ObsJsonReply(
        ref,
        acr_observer__summaryToJson(acr_observer__computeSummary(st, nowMs), acr_observer__obsoptsNodeName(opts), acr_observer__obsoptsAllowKill(opts))
      ));
    }
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetProcessesJson")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    {
      const nowMs = acr_observer__elapsedMs(acr_observer__obsstateStartNs(st));
      acr_observer__trySendReply(replyTo, AcrObserver__ObsJsonReply(
        ref,
        acr_observer__processesToJsonLoop(acr_observer__stateProcesses(st), nowMs, null)
      ));
    }
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetTreeJson")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsJsonReply(ref, acr_observer__treeToJson(st)));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsGetEventsJson")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__trySendReply(replyTo, AcrObserver__ObsJsonReply(
      ref,
      acr_observer__eventsToJsonLoop(acr_observer__ringToList(acr_observer__obsstateRing(st)), null)
    ));
    return acr_observer__obsEngineLoop(st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsKillById")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const id = __xar_msg.id;
    const origin = __xar_msg.origin;
    return acr_observer__obsEngineLoop(acr_observer__handleKillById(st, replyTo, ref, id, origin));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsWsAttach")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    const sub = __xar_msg.sub;
    const subs0 = acr_observer__obsstateWsSubs(st);
    const already = al_bool(subs0.has(sub));
    const mon1 = (
      al_truthy(already)
        ? acr_observer__obsstateMonitored(st)
        : acr_observer__ensureMonitored(acr_observer__obsstateMonitored(st), acr_observer__asTargetPid(sub), acr_observer__obsstateMyNode(st))
    );
    const subs1 = (al_truthy(already) ? subs0 : mapPut(subs0, sub, 0n));
    const nextSt = acr_observer__obsstateWithMonitored(acr_observer__obsstateWithWsSubs(st, subs1), mon1);
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
    return acr_observer__obsEngineLoop(nextSt);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsWsAck")) {
    const sub = __xar_msg.sub;
    const subs0 = acr_observer__obsstateWsSubs(st);
    if (subs0.has(sub)) {
      const n = subs0.get(sub);
      return acr_observer__obsEngineLoop(acr_observer__obsstateWithWsSubs(st, mapPut(subs0, sub, ((n > 0n) ? al_wrap((n - 1n)) : 0n))));
    } else {
      return acr_observer__obsEngineLoop(st);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsWsDetach")) {
    const sub = __xar_msg.sub;
    const subs0 = acr_observer__obsstateWsSubs(st);
    const subs1 = (subs0.has(sub) ? mapDel(subs0, sub) : subs0);
    const st1 = acr_observer__obsstateWithWsSubs(st, subs1);
    const tpid = acr_observer__asTargetPid(sub);
    const mon1 = (
      al_truthy(acr_observer__targetStillTrackedP(st1, tpid))
        ? acr_observer__obsstateMonitored(st1)
        : acr_observer__unwatchTarget(acr_observer__obsstateMonitored(st1), tpid)
    );
    return acr_observer__obsEngineLoop(acr_observer__obsstateWithMonitored(st1, mon1));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__ObsShutdown")) {
    const replyTo = __xar_msg.replyTo;
    const ref = __xar_msg.ref;
    acr_observer__wsStopAllLoop(mapKeys(acr_observer__obsstateWsSubs(st)));
    acr_observer__unwatchAllLoop(mapKeys(acr_observer__obsstateMonitored(st)), acr_observer__obsstateMonitored(st));
    acr_observer__trySendReply(replyTo, AcrObserver__ObsAck(ref, true));
    return sym("shutdown");
  }
  return null;
}

/** Supervised entry point for the observer engine actor; traps exits for link/unlink cleanup and signals ready. */
// local
/** @param {Pid<AcrObserver__ObsReadyMsg>} starter @param {bigint} startNs @param {AcrObserver__ObsOpts} opts @caps (!io !actors !try) @returns {string} */
function acr_observer__obsEngineEntry(starter, startNs, opts) {
  const _trap = sup.trapExit(true);
  const parts = acr_observer__parsePidParts(acr_observer__asTargetPid(self()));
  const myNode = ((head(parts) >= 0n) ? head(parts) : 0n);
  send(starter, AcrObserver__ObsEngineReady(self()));
  return acr_observer__obsEngineLoop(acr_observer__makeObsstate(
    startNs,
    opts,
    0n,
    myNode,
    1n,
    1n,
    new Map(),
    new Map(),
    new Map(),
    null,
    null,
    0n,
    0n,
    512n,
    new Map(),
    new Map(),
    null,
    null,
    0n,
    0n,
    256n,
    acr_observer__makeEmptyRing(acr_observer__obsoptsEventCap(opts)),
    0n,
    0n,
    new Map()
  ));
}

/** Generate a fresh positive 61-bit fixnum correlation reference for an engine RPC. */
// local
/** @caps !io @returns {bigint} */
function acr_observer__nextRpcRef() {
  const ns = al_mod(sysTimeNs(), 1000000000000000n);
  return al_wrap((1n + ((ns < 0n) ? al_wrap((0n - ns)) : ns)));
}

/** Await the ObsReply matching correlation ref within timeout-ms, returning nil on timeout. */
// local
/** @param {bigint} ref @param {bigint} timeoutMs @caps !actors @returns {(AcrObserver__ObsReply | null)} */
function acr_observer__awaitObsReplyOpt(ref, timeoutMs) {
  const __xar_msg = recvTimeout(timeoutMs); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsAck")) {
      const r = __xar_m.ref;
      const ok = __xar_m.ok;
      if ((r === ref)) {
        return AcrObserver__ObsAck(r, ok);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsIdReply")) {
      const r = __xar_m.ref;
      const id = __xar_m.id;
      if ((r === ref)) {
        return AcrObserver__ObsIdReply(r, id);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsProcessesReply")) {
      const r = __xar_m.ref;
      const ps = __xar_m.procs;
      if ((r === ref)) {
        return AcrObserver__ObsProcessesReply(r, ps);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsProcInfoReply")) {
      const r = __xar_m.ref;
      const p = __xar_m.proc;
      if ((r === ref)) {
        return AcrObserver__ObsProcInfoReply(r, p);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsSummaryReply")) {
      const r = __xar_m.ref;
      const s = __xar_m.summary;
      if ((r === ref)) {
        return AcrObserver__ObsSummaryReply(r, s);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsInternalsReply")) {
      const r = __xar_m.ref;
      const iv = __xar_m.internals;
      if ((r === ref)) {
        return AcrObserver__ObsInternalsReply(r, iv);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsTreeReply")) {
      const r = __xar_m.ref;
      const ns = __xar_m.nodes;
      if ((r === ref)) {
        return AcrObserver__ObsTreeReply(r, ns);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsEventsReply")) {
      const r = __xar_m.ref;
      const evs = __xar_m.events;
      if ((r === ref)) {
        return AcrObserver__ObsEventsReply(r, evs);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsJsonReply")) {
      const r = __xar_m.ref;
      const j = __xar_m.json;
      if ((r === ref)) {
        return AcrObserver__ObsJsonReply(r, j);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsKillReply")) {
      const r = __xar_m.ref;
      const st = __xar_m.status;
      const j = __xar_m.json;
      if ((r === ref)) {
        return AcrObserver__ObsKillReply(r, st, j);
      }
    }
    return null;
  }
}

/** Await the ObsReply matching correlation ref with a 5s safety timeout, raising on timeout. */
// local
/** @param {bigint} ref @caps !actors @returns {AcrObserver__ObsReply} */
function acr_observer__awaitObsReply(ref) {
  const rep = acr_observer__awaitObsReplyOpt(ref, 5000n);
  if ((rep === null)) {
    throw new Error("acr_observer: engine rpc timeout");
  } else {
    return rep;
  }
}

/** Fetch a JSON string reply from engine with correlated ref, returning nil if engine is unavailable. */
// local
/** @param {Pid<AcrObserver__ObsCmd>} engine @param {bigint} ref @param {AcrObserver__ObsCmd} cmd @param {bigint} timeoutMs @caps (!actors !try) @returns {(string | null)} */
function acr_observer__rpcJsonOpt(engine, ref, cmd, timeoutMs) {
  if ((!(al_truthy(acr_observer__trySendEngine(engine, cmd))))) {
    return null;
  } else {
    const rep = acr_observer__awaitObsReplyOpt(ref, timeoutMs);
    if ((rep === null)) {
      return null;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsJsonReply")) {
        const j = __xar_m.json;
        return j;
      }
      return null;
    }
  }
}

/** Render the self-contained HTML+CSS+JS Erlang :observer-style dashboard with XSS-safe node name. */
// local
/** @param {AcrObserver__ObsOpts} opts @param {bigint} wsPort @param {string} killToken @returns {string} */
function acr_observer__renderDashboardHtml(opts, wsPort, killToken) {
  const safeNode = acr_observer__obsHtmlEscape(acr_observer__obsoptsNodeName(opts));
  const killFlag = (al_truthy(acr_observer__obsoptsAllowKill(opts)) ? "true" : "false");
  const jsToken = acr_observer__jsonStr((al_truthy(acr_observer__obsoptsAllowKill(opts)) ? killToken : ""));
  return bytesConcat(
    [
      "<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\">",
      "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">",
      "<title>Alien ACR Observer - ",
      safeNode,
      "</title>",
      "<style>",
      "body{margin:0;font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;",
      "background:#0f172a;color:#e2e8f0;padding:18px;}",
      "h1{margin:0 0 6px;font-size:20px;color:#38bdf8;}",
      "h2{margin:20px 0 8px;font-size:15px;color:#94a3b8;text-transform:uppercase;letter-spacing:.06em;}",
      ".bar{display:flex;justify-content:space-between;align-items:center;margin-bottom:14px;}",
      ".badge{padding:3px 9px;border-radius:999px;font-size:12px;background:#1e293b;border:1px solid #334155;}",
      ".ok{color:#4ade80;border-color:#166534;background:#052e16;}",
      ".bad{color:#f87171;border-color:#991b1b;background:#450a0a;}",
      ".cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(145px,1fr));gap:10px;}",
      ".card{background:#1e293b;border:1px solid #334155;border-radius:8px;padding:10px 12px;}",
      ".card .k{font-size:11px;color:#94a3b8;text-transform:uppercase;}",
      ".card .v{font-size:22px;font-weight:700;margin-top:4px;color:#f8fafc;}",
      "table{width:100%;border-collapse:collapse;background:#1e293b;border-radius:8px;overflow:hidden;font-size:13px;}",
      "th,td{text-align:left;padding:7px 10px;border-bottom:1px solid #334155;}",
      "th{background:#0b1220;color:#94a3b8;font-weight:600;}",
      ".tree{background:#1e293b;border:1px solid #334155;border-radius:8px;padding:10px 14px;font-size:13px;}",
      ".node{margin:4px 0 4px 14px;padding-left:8px;border-left:2px solid #334155;}",
      "button{background:#0284c7;color:#fff;border:0;border-radius:6px;padding:5px 10px;cursor:pointer;font-family:inherit;}",
      "button.kill{background:#dc2626;padding:3px 8px;font-size:12px;}",
      "</style></head><body>",
      "<div class=\"bar\"><div><h1>Alien ACR Observer: ",
      safeNode,
      "</h1></div>",
      "<div><span id=\"conn\" class=\"badge\">Polling</span> ",
      "<button onclick=\"refreshAll()\">Refresh</button></div></div>",
      "<div class=\"cards\" id=\"cards\"></div>",
      "<h2>Processes / Actors</h2>",
      "<table><thead><tr><th>ID</th><th>Name</th><th>Role</th><th>Status</th><th>Tags</th>",
      "<th>Msgs</th><th>Lat(us)</th><th>Uptime(ms)</th><th>Exit</th><th>Action</th></tr></thead>",
      "<tbody id=\"procs\"></tbody></table>",
      "<h2>Supervisor Tree</h2><div class=\"tree\" id=\"tree\"></div>",
      "<h2>Recent Events</h2>",
      "<table><thead><tr><th>Seq</th><th>Time(ms)</th><th>Kind</th><th>Actor</th><th>Detail</th><th>Lat(us)</th></tr></thead>",
      "<tbody id=\"events\"></tbody></table>",
      "<script>",
      "const WS_PORT=",
      al_str(wsPort),
      ";const ALLOW_KILL=",
      killFlag,
      ";const KILL_TOKEN=",
      jsToken,
      ";",
      "function escHtml(s){return String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;')",
      ".replace(/>/g,'&gt;').replace(/\"/g,'&quot;').replace(/'/g,'&#39;');}",
      "function renderSummary(s){",
      "const items=[['Live',s.live],['Dead',s.dead],['Crashes',s.crashes],['Messages',s.total_messages],",
      "['Throughput/s',s.throughput_per_sec],['Uptime(ms)',s.uptime_ms],['Supervisors',s.supervisors],",
      "['Events',s.event_count+'/'+s.event_cap]];",
      "document.getElementById('cards').innerHTML=items.map(([k,v])=>",
      "'<div class=\"card\"><div class=\"k\">'+escHtml(k)+'</div><div class=\"v\">'+escHtml(v)+'</div></div>').join('');}",
      "function renderProcs(ps){",
      "document.getElementById('procs').innerHTML=ps.map(p=>{",
      "const st=p.status==='alive'?'<span class=\"badge ok\">alive</span>':'<span class=\"badge bad\">dead</span>';",
      "const act=(ALLOW_KILL&&p.status==='alive')?",
      "'<button class=\"kill\" onclick=\"killPid('+Number(p.id)+')\">Kill</button>':'-';",
      "return '<tr><td>'+escHtml(p.pid)+'</td><td>'+escHtml(p.name)+'</td><td>'+escHtml(p.role)+'</td>'",
      "+'<td>'+st+'</td><td>'+escHtml((p.tags||[]).join(', '))+'</td><td>'+escHtml(p.msg_count)+'</td>'",
      "+'<td>'+escHtml(p.latency_us)+'</td><td>'+escHtml(p.uptime_ms)+'</td><td>'+escHtml(p.exit_reason)+'</td>'",
      "+'<td>'+act+'</td></tr>';}).join('');}",
      "function renderNode(n){",
      "const kids=(n.children||[]).map(c=>'<div class=\"node\">['+escHtml(c.status)+'] '+escHtml(c.name)",
      "+' ('+escHtml(c.role)+', #'+escHtml(c.id)+')</div>').join('');",
      "const subs=(n.sub_supervisors||[]).map(renderNode).join('');",
      "return '<div class=\"node\"><b>'+escHtml(n.name)+'</b> ('+escHtml(n.strategy)+', restarts='",
      "+escHtml(n.restarts)+', health='+escHtml(n.health)+')'+kids+subs+'</div>';}",
      "function renderTree(t){document.getElementById('tree').innerHTML=t.length?t.map(renderNode).join(''):'<i>No supervisors registered</i>';}",
      "function renderEvents(evs){",
      "document.getElementById('events').innerHTML=evs.slice().reverse().map(e=>",
      "'<tr><td>'+escHtml(e.seq)+'</td><td>'+escHtml(e.ts_ms)+'</td><td>'+escHtml(e.kind)+'</td>'",
      "+'<td>'+escHtml(e.name)+'</td><td>'+escHtml(e.detail)+'</td><td>'+escHtml(e.latency_us)+'</td></tr>').join('');}",
      "async function killPid(id){await fetch('/api/kill?pid='+encodeURIComponent(id),{method:'POST',headers:{'X-Observer-Token':KILL_TOKEN}});refreshAll();}",
      "async function refreshAll(){",
      "const [s,p,t,e]=await Promise.all(['/api/summary','/api/processes','/api/tree','/api/events'].map(u=>fetch(u).then(r=>r.json())));",
      "renderSummary(s);renderProcs(p);renderTree(t);renderEvents(e);}",
      "function connectWs(){if(!WS_PORT)return;try{",
      "const ws=new WebSocket('ws://'+location.hostname+':'+WS_PORT+'/ws');",
      "ws.onopen=()=>{const b=document.getElementById('conn');b.textContent='Live WS';b.className='badge ok';};",
      "ws.onmessage=(m)=>{try{const d=JSON.parse(m.data);if(d.type==='snapshot'){",
      "renderSummary(d.summary);renderProcs(d.processes);renderTree(d.tree);renderEvents(d.events);",
      "}else{refreshAll();}}catch(_){}};",
      "ws.onclose=()=>{const b=document.getElementById('conn');b.textContent='Polling';b.className='badge';};",
      "}catch(_){}}",
      "refreshAll();connectWs();setInterval(refreshAll,2000);",
      "</script></body></html>"
    ]
  );
}

/** Build an HTTP response map with standard security headers and JSON content-type. */
// local
/** @template W @param {bigint} status @param {string} body @returns {ReadonlyMap<string, W>} */
function acr_observer__httpJsonResp(status, body) {
  return http.acrHttpResponse(
    status,
    new Map([["content-type", "application/json; charset=utf-8"], ["cache-control", "no-store"]]),
    body
  );
}

/** Build an HTML HTTP response map with XSS-safe headers. */
// local
/** @template W @param {bigint} status @param {string} body @returns {ReadonlyMap<string, W>} */
function acr_observer__httpHtmlResp(status, body) {
  return http.acrHttpResponse(
    status,
    new Map([["content-type", "text/html; charset=utf-8"], ["cache-control", "no-store"]]),
    body
  );
}

/** Extract string field k from an HTTP request map with "" fallback. */
// local
/** @template V @param {ReadonlyMap<string, V>} req0 @param {string} k @returns {string} */
function acr_observer__reqStr(req0, k) {
  const req = ((0n === 1n) ? sym("req") : req0);
  if (req.has(k)) {
    const val = req.get(k);
    if (stringp(val)) {
      return val;
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Extract lowercase HTTP header hname from request map req0, returning "" if absent. */
// local
/** @template V @param {ReadonlyMap<string, V>} req0 @param {string} hname @returns {string} */
function acr_observer__reqHeader(req0, hname) {
  const req = ((0n === 1n) ? sym("req") : req0);
  if (req.has(sym(":headers"))) {
    const hdrs = req.get(sym(":headers"));
    if ((mapp(hdrs) && hdrs.has(hname))) {
      const val = hdrs.get(hname);
      if (stringp(val)) {
        return val;
      } else {
        return "";
      }
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Dispatch a read-only JSON RPC to engine, returning 503 cleanly if the engine is stopped/unavailable. */
// local
/** @template W @param {Pid<AcrObserver__ObsCmd>} engine @param {bigint} ref @param {AcrObserver__ObsCmd} cmd @caps (!actors !try) @returns {ReadonlyMap<string, W>} */
function acr_observer__httpJsonRpcResp(engine, ref, cmd) {
  const body = acr_observer__rpcJsonOpt(engine, ref, cmd, 1500n);
  if ((body === null)) {
    return acr_observer__httpJsonResp(503n, "{\"ok\":false,\"error\":\"engine_unavailable\"}");
  } else {
    return acr_observer__httpJsonResp(200n, body);
  }
}

/** Handle POST /api/kill?pid=<id> enforcing allow-kill, Origin check, constant-time token, and safe PID parsing. */
// local
/** @template W @param {Pid<AcrObserver__ObsCmd>} engine @param {AcrObserver__ObsOpts} opts @param {string} killToken @param {string} query @param {string} origin @param {string} reqTok @caps (!io !actors !try) @returns {ReadonlyMap<string, W>} */
function acr_observer__handleHttpKill(engine, opts, killToken, query, origin, reqTok) {
  if ((!al_truthy(acr_observer__obsoptsAllowKill(opts)))) {
    return acr_observer__httpJsonResp(403n, "{\"ok\":false,\"error\":\"kill_disabled\"}");
  } else if ((!al_truthy(acr_observer__originLoopbackSyntaxP(origin)))) {
    return acr_observer__httpJsonResp(403n, "{\"ok\":false,\"error\":\"forbidden_origin\"}");
  } else if ((!(al_truthy(acr_observer__constTimeEqP(reqTok, killToken))))) {
    return acr_observer__httpJsonResp(403n, "{\"ok\":false,\"error\":\"invalid_token\"}");
  } else {
    const __xar_m = acr_observer__parseUniqueQueryParam(query, "pid");
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__QpMissing")) {
      return acr_observer__httpJsonResp(400n, "{\"ok\":false,\"error\":\"missing_pid\"}");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__QpDuplicate")) {
      return acr_observer__httpJsonResp(400n, "{\"ok\":false,\"error\":\"duplicate_pid\"}");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__QpFound")) {
      const rawId = __xar_m.val;
      const id = acr_observer__parsePosI64(rawId);
      if ((id <= 0n)) {
        return acr_observer__httpJsonResp(400n, "{\"ok\":false,\"error\":\"invalid_pid\"}");
      } else {
        const ref = acr_observer__nextRpcRef();
        if ((!(al_truthy(acr_observer__trySendEngine(engine, AcrObserver__ObsKillById(self(), ref, id, origin)))))) {
          return acr_observer__httpJsonResp(503n, "{\"ok\":false,\"error\":\"engine_unavailable\"}");
        } else {
          const rep = acr_observer__awaitObsReplyOpt(ref, 1500n);
          if ((rep === null)) {
            return acr_observer__httpJsonResp(503n, "{\"ok\":false,\"error\":\"engine_unavailable\"}");
          } else {
            const __xar_m_2 = rep;
            if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrObserver__ObsKillReply")) {
              const st = __xar_m_2.status;
              const body = __xar_m_2.json;
              return acr_observer__httpJsonResp(st, body);
            }
            return acr_observer__httpJsonResp(500n, "{\"ok\":false,\"error\":\"internal_error\"}");
          }
        }
      }
    }
    return null;
  }
}

/**
 * Dispatch one observer HTTP request to the dashboard HTML, a JSON API, or the opt-in /api/kill.
 * A top-level dispatcher keeps the server's handler a statically effect-checked call, not a dynamic one.
 */
// local
/** @template V, W @param {Pid<AcrObserver__ObsCmd>} engine @param {AcrObserver__ObsOpts} opts @param {string} killToken @param {string} htmlBody @param {ReadonlyMap<string, V>} req @caps (!io !actors !try) @returns {ReadonlyMap<string, W>} */
function acr_observer__obsHttpDispatch(engine, opts, killToken, htmlBody, req) {
  const method = acr_observer__reqStr(req, sym(":method"));
  const path = acr_observer__reqStr(req, sym(":path"));
  const query = acr_observer__reqStr(req, sym(":query"));
  if ((al_equal(method, "GET") && al_equal(path, "/"))) {
    return acr_observer__httpHtmlResp(200n, htmlBody);
  } else if ((al_equal(method, "GET") && al_equal(path, "/api/summary"))) {
    const ref = acr_observer__nextRpcRef();
    return acr_observer__httpJsonRpcResp(engine, ref, AcrObserver__ObsGetSummaryJson(self(), ref));
  } else if ((al_equal(method, "GET") && al_equal(path, "/api/processes"))) {
    const ref = acr_observer__nextRpcRef();
    return acr_observer__httpJsonRpcResp(engine, ref, AcrObserver__ObsGetProcessesJson(self(), ref));
  } else if ((al_equal(method, "GET") && al_equal(path, "/api/tree"))) {
    const ref = acr_observer__nextRpcRef();
    return acr_observer__httpJsonRpcResp(engine, ref, AcrObserver__ObsGetTreeJson(self(), ref));
  } else if ((al_equal(method, "GET") && al_equal(path, "/api/events"))) {
    const ref = acr_observer__nextRpcRef();
    return acr_observer__httpJsonRpcResp(engine, ref, AcrObserver__ObsGetEventsJson(self(), ref));
  } else if ((al_equal(method, "POST") && al_equal(path, "/api/kill"))) {
    return acr_observer__handleHttpKill(engine, opts, killToken, query, acr_observer__reqHeader(req, "origin"), acr_observer__reqHeader(req, "x-observer-token"));
  } else {
    return acr_observer__httpJsonResp(404n, "{\"error\":\"not_found\"}");
  }
}

/** Dedicated per-client WebSocket pusher actor receiving WsPushJson frames and acking backpressure. */
// local
/** @param {ws.Wsconn} conn @param {Pid<AcrObserver__ObsCmd>} engine @caps (!io !fs-ro !actors !try) @returns {string} */
function acr_observer__wsPusherLoop(conn, engine) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__WsPushJson")) {
    const payload = __xar_msg.payload;
    if (al_truthy(ws.acrWsSendText(conn, payload))) {
      acr_observer__trySendEngine(engine, AcrObserver__ObsWsAck(self()));
      return acr_observer__wsPusherLoop(conn, engine);
    } else {
      return sym("closed");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrObserver__WsSubStop")) {
    return sym("stopped");
  }
  return null;
}

/** Handle one decoded incoming WebSocket message from a client, returning t to continue reading. */
// local
/** @param {ws.Wsconn} conn @param {Pid<AcrObserver__ObsCmd>} engine @param {ws.Wsmessage} msg @caps (!io !fs-ro !actors !try) @returns {boolean} */
function acr_observer__wsHandleIncoming(conn, engine, msg) {
  const k = ws.wsmessageKind(msg);
  if ((al_eq(k, sym("close")) || al_eq(k, sym("error")))) {
    return null;
  } else if (al_eq(k, sym("text"))) {
    if ((al_equal(ws.wsmessageData(msg), "snapshot") || al_equal(ws.wsmessageData(msg), "refresh"))) {
      const ref = acr_observer__nextRpcRef();
      const snap = acr_observer__rpcJsonOpt(engine, ref, AcrObserver__ObsGetSnapshotJson(self(), ref), 1500n);
      if ((snap === null)) {
        return null;
      } else {
        return ws.acrWsSendText(conn, snap);
      }
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/** Tail-recursive WebSocket client read loop detecting abrupt TCP EOF and pusher exit without spinning. */
// local
/** @param {ws.Wsconn} conn @param {Pid<AcrObserver__ObsCmd>} engine @param {Pid<AcrObserver__WsSubCmd>} pusher @caps (!io !fs-ro !actors !try) @returns {string} */
function acr_observer__wsRecvLoop(conn, engine, pusher) {
  const pusherDead = (() => {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, pusher)) {
          return true;
        }
      }
      return null;
    }
  })();
  if (al_truthy(pusherDead)) {
    return sym("pusher-dead");
  } else {
    const msg = ws.acrWsRecvTimeout(conn, 2000n);
    if ((!(msg === null))) {
      if (al_truthy(acr_observer__wsHandleIncoming(conn, engine, msg))) {
        return acr_observer__wsRecvLoop(conn, engine, pusher);
      } else {
        return sym("done");
      }
    } else {
      const t0 = sysTimeNs();
      const probe = ws.acrWsRecvTimeout(conn, 60n);
      const dtMs = al_div((sysTimeNs() - t0), 1000000n);
      if ((!(probe === null))) {
        if (al_truthy(acr_observer__wsHandleIncoming(conn, engine, probe))) {
          return acr_observer__wsRecvLoop(conn, engine, pusher);
        } else {
          return sym("done");
        }
      } else if ((dtMs < 25n)) {
        return sym("eof");
      } else {
        return acr_observer__wsRecvLoop(conn, engine, pusher);
      }
    }
  }
}

/** Query the observer engine for its bound HTTP port, returning -1 if the engine is unavailable. */
// local
/** @param {Pid<AcrObserver__ObsCmd>} engine @caps (!io !actors !try) @returns {bigint} */
function acr_observer__queryEngineHttpPort(engine) {
  const ref = acr_observer__nextRpcRef();
  if ((!(al_truthy(acr_observer__trySendEngine(engine, AcrObserver__ObsGetHttpPort(self(), ref)))))) {
    return -1n;
  } else {
    const rep = acr_observer__awaitObsReplyOpt(ref, 1500n);
    if ((rep === null)) {
      return -1n;
    } else {
      const __xar_m = rep;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsIdReply")) {
        const p = __xar_m.id;
        return p;
      }
      return -1n;
    }
  }
}

/**
 * Serve one WebSocket connection, validating path & Origin before attaching and streaming.
 * A top-level handler keeps the server's callback a statically effect-checked call, not a dynamic one.
 */
// local
/** @param {Pid<AcrObserver__ObsCmd>} engine @param {ws.Wsconn} conn @caps (!io !fs-ro !actors !try) @returns {string} */
function acr_observer__obsWsDispatch(engine, conn) {
  const path = ws.wsconnPath(conn);
  const origin = al_map_get_or(ws.wsconnHeaders(conn), "origin", "");
  const httpPort = acr_observer__queryEngineHttpPort(engine);
  if ((httpPort < 0n)) {
    ws.acrWsClose(conn, 1011n, "engine unavailable");
    return sym("unavailable");
  } else if (((!(al_equal(path, "/ws"))) || (!(al_truthy(acr_observer__allowedOriginP(origin, httpPort)))))) {
    ws.acrWsClose(conn, 1008n, "forbidden origin or path");
    return sym("forbidden");
  } else {
    const pusher = spawn(
      (() => {
        return acr_observer__wsPusherLoop(conn, engine);
      }),
      null
    );
    const _mon = monitor(pusher);
    const aref = acr_observer__nextRpcRef();
    if ((al_truthy(acr_observer__trySendEngine(engine, AcrObserver__ObsWsAttach(self(), aref, pusher))) &&
      (!(acr_observer__awaitObsReplyOpt(aref, 1500n) === null)))) {
      const sref = acr_observer__nextRpcRef();
      const snap = acr_observer__rpcJsonOpt(engine, sref, AcrObserver__ObsGetSnapshotJson(self(), sref), 1500n);
      if (((!(snap === null)) && al_truthy(ws.acrWsSendText(conn, snap)))) {
        acr_observer__wsRecvLoop(conn, engine, pusher);
      }
    }
    acr_observer__trySendEngine(engine, AcrObserver__ObsWsDetach(pusher));
    acr_observer__trySendWs(pusher, AcrObserver__WsSubStop());
    ws.acrWsClose(conn, 1000n, "bye");
    return sym("ok");
  }
}

/** Return default observer options: 256-event ring buffer, kill disabled (fail-closed), WS enabled. */
/** @returns {AcrObserver__ObsOpts} */
function acr_observer__observerDefaultOpts() {
  return acr_observer__makeObsopts(256n, null, "alien-acr", true, 5000n);
}

/** Return the bound HTTP TCP port of a running observer. */
/** @param {AcrObserver__Observer} o @returns {bigint} */
function acr_observer__observerPort(o) {
  return acr_observer__observerHttpPort(o);
}

/** Return the bound WebSocket TCP port of a running observer (0 if WebSocket stream is disabled). */
/** @param {AcrObserver__Observer} o @returns {bigint} */
function acr_observer__observerWsPort(o) {
  return acr_observer__observerWsPortRaw(o);
}

/** Internal accessor helper avoiding name clash with exported observer-ws-port. */
// local
/** @param {AcrObserver__Observer} o @returns {bigint} */
function acr_observer__observerWsPortRaw(o) {
  const __xar_m = o;
  if (isStruct(__xar_m, "AcrObserver__Observer")) {
    const wp = __xar_m.wsPort;
    return wp;
  }
  return null;
}

/** Return the active X-Observer-Token secret (empty string when allow-kill is disabled). */
/** @param {AcrObserver__Observer} o @returns {string} */
function acr_observer__observerKillToken(o) {
  const __xar_m = o;
  if (isStruct(__xar_m, "AcrObserver__Observer")) {
    const tok = __xar_m.killToken;
    return tok;
  }
  return null;
}

/** Return the typed actor handle of the observer engine. */
/** @param {AcrObserver__Observer} o @returns {Pid<AcrObserver__ObsCmd>} */
function acr_observer__observerPid(o) {
  return acr_observer__observerEngine(o);
}

/** Start a supervised observer with explicit kill-token; fails closed on invalid port or empty token when allow-kill is t. */
/** @param {bigint} port @param {AcrObserver__ObsOpts} opts @param {string} killToken @caps (!io !fs-ro !actors !try) @returns {(AcrObserver__Observer | null)} */
function acr_observer__observerStartOptsWithToken(port, opts, killToken) {
  if (((port < 0n) || (port > 65535n))) {
    return null;
  } else if ((al_truthy(acr_observer__obsoptsAllowKill(opts)) && (al_len(killToken) <= 0n))) {
    return null;
  } else {
    const activeToken = (al_truthy(acr_observer__obsoptsAllowKill(opts)) ? killToken : "");
    const startNs = sysTimeNs();
    const me = self();
    const specs = [
      sup.acrChildSpec(
        sym("obs-engine"),
        (() => {
          return acr_observer__obsEngineEntry(me, startNs, opts);
        })
      )
    ];
    const engSup = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 5n, 60n);
    const eng = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsEngineReady")) {
          const p = __xar_m.engine;
          return p;
        }
        return null;
      }
    })();
    if ((eng === null)) {
      send(engSup, cons(sym("stop"), cons(me, null)));
      return null;
    } else {
      const _supReady = (() => {
        const __xar_msg = recvTimeout(2000n); // recv-match
        if (__xar_msg === null) {
          return sym("ok");
        } else {
          const __xar_m = __xar_msg[1];
          if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-ready")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            if (al_equal(p, engSup)) {
              return sym("ok");
            }
          }
          return null;
        }
      })();
      const wsSrv = (
        al_truthy(acr_observer__obsoptsWsEnabled(opts))
          ? ws.acrWsServeOpts(
            0n,
            ((conn) => {
              return acr_observer__obsWsDispatch(eng, conn);
            }),
            ws.acrWsDefaultOpts()
          )
          : null
      );
      const wport = ((wsSrv === null) ? 0n : ws.acrWsPort(wsSrv));
      const htmlBody = acr_observer__renderDashboardHtml(opts, wport, activeToken);
      const httpSrv = http.acrHttpStart(
        port,
        ((req) => {
          return acr_observer__obsHttpDispatch(eng, opts, activeToken, htmlBody, req);
        }),
        new Map([[sym(":read-timeout-ms"), acr_observer__obsoptsReadTimeoutMs(opts)]])
      );
      if ((httpSrv === null)) {
        const sref = acr_observer__nextRpcRef();
        if ((wsSrv === null)) {
          null;
        } else {
          ws.acrWsStop(wsSrv);
        }
        acr_observer__trySendEngine(eng, AcrObserver__ObsShutdown(me, sref));
        acr_observer__awaitObsReplyOpt(sref, 1500n);
        send(engSup, cons(sym("stop"), cons(me, null)));
        {
          const __xar_msg = recvTimeout(5000n); // recv-match
          if (__xar_msg === null) {
            sym("timeout");
          } else {
            const __xar_m = __xar_msg[1];
            if (((isPair(__xar_m) && (head(__xar_m) === sym("sup-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null))) &&
              ((p) => al_equal(p, engSup))(head(tail(__xar_m))))) {
              const p = head(tail(__xar_m));
              sym("ok");
            }
          }
        }
        return null;
      } else {
        const boundPort = http.acrHttpPort(httpSrv);
        const pref = acr_observer__nextRpcRef();
        send(eng, AcrObserver__ObsSetHttpPort(me, pref, boundPort));
        acr_observer__awaitObsReplyOpt(pref, 2000n);
        return acr_observer__makeObserver(eng, engSup, boundPort, wport, httpSrv, wsSrv, opts, activeToken);
      }
    }
  }
}

/** Start a supervised observer on port (0 = ephemeral), auto-generating a CSPRNG kill-token when allow-kill is t. */
/** @param {bigint} port @param {AcrObserver__ObsOpts} opts @caps (!io !fs-ro !actors !try) @returns {(AcrObserver__Observer | null)} */
function acr_observer__observerStartOpts(port, opts) {
  if (((port < 0n) || (port > 65535n))) {
    return null;
  } else {
    const tok = (al_truthy(acr_observer__obsoptsAllowKill(opts)) ? acr_observer__generateKillToken() : "");
    return acr_observer__observerStartOptsWithToken(port, opts, tok);
  }
}

/** Start a supervised observer on port (0 for ephemeral) with default fail-closed options. */
/** @param {bigint} port @caps (!io !fs-ro !actors !try) @returns {(AcrObserver__Observer | null)} */
function acr_observer__observerStart(port) {
  return acr_observer__observerStartOpts(port, acr_observer__observerDefaultOpts());
}

/** Cleanly stop the observer HTTP server, WebSocket server, engine actor, and engine supervisor. */
/** @param {AcrObserver__Observer} o @caps (!io !actors !try) @returns {boolean} */
function acr_observer__observerStop(o) {
  const me = self();
  const wsSrv = acr_observer__observerWsSrv(o);
  const engSup = acr_observer__observerEngineSup(o);
  const hs = ((0n === 1n) ? sym("hs") : acr_observer__observerHttpSrv(o));
  const sref = acr_observer__nextRpcRef();
  http.acrHttpStop(hs);
  if ((wsSrv === null)) {
    null;
  } else {
    ws.acrWsStop(wsSrv);
  }
  acr_observer__trySendEngine(acr_observer__observerEngine(o), AcrObserver__ObsShutdown(me, sref));
  acr_observer__awaitObsReplyOpt(sref, 1500n);
  send(engSup, cons(sym("stop"), cons(me, null)));
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const p = head(tail(__xar_m));
      if (al_equal(p, engSup)) {
        return true;
      }
    }
    return null;
  }
}

/**
 * Register actor target with name, role, and tags; automatically monitors target for DOWN notices.
 * Returns the assigned stable integer process ID.
 */
/** @template M @param {AcrObserver__Observer} o @param {Pid<M>} target @param {string} name @param {string} role @param {readonly string[]} tags @caps (!io !actors) @returns {bigint} */
function acr_observer__observerRegister(o, target, name, role, tags) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsReg(self(), ref, acr_observer__asTargetPid(target), name, role, tags)
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsIdReply")) {
    const id = __xar_m.id;
    return id;
  }
  return 0n;
}

/** Remove actor target from the observer registry and log an unregister event. */
/** @template M @param {AcrObserver__Observer} o @param {Pid<M>} target @caps (!io !actors) @returns {boolean} */
function acr_observer__observerUnregister(o, target) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsUnreg(self(), ref, acr_observer__asTargetPid(target))
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsAck")) {
    const ok = __xar_m.ok;
    return ok;
  }
  return null;
}

/** Record message count delta and optional latency sample (microseconds) for target actor. */
/** @template M @param {AcrObserver__Observer} o @param {Pid<M>} target @param {bigint} msgDelta @param {bigint} latencyUs @caps (!io !actors) @returns {boolean} */
function acr_observer__observerRecordMetric(o, target, msgDelta, latencyUs) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsMetric(self(), ref, acr_observer__asTargetPid(target), msgDelta, latencyUs)
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsAck")) {
    const ok = __xar_m.ok;
    return ok;
  }
  return null;
}

/** Append a custom trace or latency event to the bounded ring buffer, returning its sequence number. */
/** @param {AcrObserver__Observer} o @param {string} kind @param {bigint} pidId @param {string} name @param {string} detail @param {bigint} latencyUs @caps (!io !actors) @returns {bigint} */
function acr_observer__observerRecordEvent(o, kind, pidId, name, detail, latencyUs) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsRecordEvent(self(), ref, kind, pidId, name, detail, latencyUs)
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsIdReply")) {
    const seq = __xar_m.id;
    return seq;
  }
  return 0n;
}

/** Return all currently tracked process records ordered by registration ID. */
/** @param {AcrObserver__Observer} o @caps (!io !actors) @returns {readonly AcrObserver__ObsProcess[]} */
function acr_observer__observerProcesses(o) {
  const ref = acr_observer__nextRpcRef();
  send(acr_observer__observerEngine(o), AcrObserver__ObsGetProcesses(self(), ref));
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsProcessesReply")) {
    const ps = __xar_m.procs;
    return ps;
  }
  return null;
}

/** Return the tracked ObsProcess record for target actor, or nil if not registered. */
/** @template M @param {AcrObserver__Observer} o @param {Pid<M>} target @caps (!io !actors) @returns {(AcrObserver__ObsProcess | null)} */
function acr_observer__observerProcessInfo(o, target) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsGetProcessInfo(self(), ref, acr_observer__asTargetPid(target))
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsProcInfoReply")) {
    const p = __xar_m.proc;
    return p;
  }
  return null;
}

/** Return aggregate live/dead/crash/throughput/ring-buffer summary metrics. */
/** @param {AcrObserver__Observer} o @caps (!io !actors) @returns {AcrObserver__ObsSummary} */
function acr_observer__observerSummary(o) {
  const ref = acr_observer__nextRpcRef();
  send(acr_observer__observerEngine(o), AcrObserver__ObsGetSummary(self(), ref));
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsSummaryReply")) {
    const s = __xar_m.summary;
    return s;
  }
  return acr_observer__makeObssummary(0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n);
}

/** Return internal dead-queue and monitor-table telemetry for verifying bounded memory invariants. */
/** @param {AcrObserver__Observer} o @caps (!io !actors) @returns {AcrObserver__ObsInternals} */
function acr_observer__observerInternals(o) {
  const ref = acr_observer__nextRpcRef();
  send(acr_observer__observerEngine(o), AcrObserver__ObsGetInternals(self(), ref));
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsInternalsReply")) {
    const iv = __xar_m.internals;
    return iv;
  }
  return acr_observer__makeObsinternals(0n, 0n, 0n, 0n);
}

/**
 * Register or update a supervisor node in the topology tree and monitor its pid.
 * Returns the assigned supervisor ID.
 */
/** @template M @param {AcrObserver__Observer} o @param {Pid<M>} supPid @param {string} name @param {string} strategy @param {bigint} parentId @param {readonly bigint[]} children @param {bigint} restarts @param {string} health @caps (!io !actors) @returns {bigint} */
function acr_observer__observerRegisterSupervisor(o, supPid, name, strategy, parentId, children, restarts, health) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsRegSup(
      self(),
      ref,
      acr_observer__asTargetPid(supPid),
      name,
      strategy,
      parentId,
      children,
      restarts,
      health
    )
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsIdReply")) {
    const sid = __xar_m.id;
    return sid;
  }
  return 0n;
}

/** Remove supervisor node sup-pid from the observer topology registry. */
/** @template M @param {AcrObserver__Observer} o @param {Pid<M>} supPid @caps (!io !actors) @returns {boolean} */
function acr_observer__observerUnregisterSupervisor(o, supPid) {
  const ref = acr_observer__nextRpcRef();
  send(
    acr_observer__observerEngine(o),
    AcrObserver__ObsUnregSup(self(), ref, acr_observer__asTargetPid(supPid))
  );
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsAck")) {
    const ok = __xar_m.ok;
    return ok;
  }
  return null;
}

/** Increment the restart counter of supervisor sup-id and record a restart event in the ring buffer. */
/** @param {AcrObserver__Observer} o @param {bigint} supId @param {string} detail @caps (!io !actors) @returns {boolean} */
function acr_observer__observerRecordRestart(o, supId, detail) {
  const ref = acr_observer__nextRpcRef();
  send(acr_observer__observerEngine(o), AcrObserver__ObsRecordRestart(self(), ref, supId, detail));
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsAck")) {
    const ok = __xar_m.ok;
    return ok;
  }
  return null;
}

/** Return all registered supervisor nodes ordered by supervisor ID. */
/** @param {AcrObserver__Observer} o @caps (!io !actors) @returns {readonly AcrObserver__ObsSupNode[]} */
function acr_observer__observerTree(o) {
  const ref = acr_observer__nextRpcRef();
  send(acr_observer__observerEngine(o), AcrObserver__ObsGetTree(self(), ref));
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsTreeReply")) {
    const ns = __xar_m.nodes;
    return ns;
  }
  return null;
}

/** Return the latest retained events from the bounded ring buffer in chronological order. */
/** @param {AcrObserver__Observer} o @caps (!io !actors) @returns {readonly AcrObserver__ObsEvent[]} */
function acr_observer__observerEvents(o) {
  const ref = acr_observer__nextRpcRef();
  send(acr_observer__observerEngine(o), AcrObserver__ObsGetEvents(self(), ref));
  const __xar_m = acr_observer__awaitObsReply(ref);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrObserver__ObsEventsReply")) {
    const evs = __xar_m.events;
    return evs;
  }
  return null;
}

