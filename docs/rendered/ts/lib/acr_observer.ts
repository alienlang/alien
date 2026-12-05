// [Alien pure view (ts) | 121 fns, 17 structs | 52 effectful]
// effects: spawn=1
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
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

import * as http from "./acr_http";

import * as ws from "./acr_ws";

import * as sup from "./acr_supervisor";

export namespace acr_observer {
  // export: observer, obsopts, obsprocess, obsevent, obssummary, obssupnode, obsinternals, obscmd, obsreply, wssubcmd, obswsattach, obswsdetach, obsshutdown, obsack, obsidreply, make-obsopts, obsopts-event-cap, obsopts-allow-kill, obsopts-node-name, obsopts-ws-enabled, obsopts-read-timeout-ms, observer-default-opts, observer-port, observer-ws-port, observer-pid, observer-kill-token, obsprocess-id, obsprocess-pid, obsprocess-name, obsprocess-status, obsprocess-role, obsprocess-tags, obsprocess-msg-count, obsprocess-latency-us, obsprocess-registered-ms, obsprocess-exited-ms, obsprocess-exit-reason, obsevent-seq, obsevent-ts-ms, obsevent-kind, obsevent-pid-id, obsevent-name, obsevent-detail, obsevent-latency-us, obssummary-live, obssummary-dead, obssummary-crashes, obssummary-total-registered, obssummary-total-messages, obssummary-total-events, obssummary-event-count, obssummary-event-cap, obssummary-uptime-ms, obssummary-throughput-per-sec, obssummary-supervisors, obssummary-ws-clients, obssupnode-id, obssupnode-pid, obssupnode-name, obssupnode-strategy, obssupnode-parent-id, obssupnode-children, obssupnode-restarts, obssupnode-health, obsinternals-dead-queue-len, obsinternals-sup-dead-count, obsinternals-sup-dead-queue-len, obsinternals-monitored-count, observer-start, observer-start-opts, observer-start-opts-with-token, observer-stop, observer-register, observer-unregister, observer-record-metric, observer-record-event, observer-processes, observer-process-info, observer-summary, observer-internals, observer-register-supervisor, observer-unregister-supervisor, observer-record-restart, observer-tree, observer-events, obs-json-escape, obs-html-escape

  /**
   * Configuration options for an ACR observer instance.
   * allow-kill defaults to nil (fail-closed) so POST /api/kill is disabled unless explicitly opted in.
   */
  export interface ObsOpts {
    readonly eventCap: bigint;
    readonly allowKill: boolean;
    readonly nodeName: string;
    readonly wsEnabled: boolean;
    readonly readTimeoutMs: bigint;
  }

  /**
   * Opaque message marker for user-registered actors: the observer only monitors
   * and optionally sends exit signals to observed handles, never mailbox messages.
   */
  export type ObsTargetMsg = { tag: "ObsTargetOpaque" };
  export function ObsTargetOpaque(): ObsTargetMsg { return { tag: "ObsTargetOpaque" }; }

  /** Typed actor handle stored for observed actors and supervisors. */
  export type ObsTargetPid = Pid<ObsTargetMsg>;

  /** Snapshot record for a tracked actor in the observer registry. */
  export interface ObsProcess {
    readonly id: bigint;
    readonly pid: ObsTargetPid;
    readonly name: string;
    readonly status: string;
    readonly role: string;
    readonly tags: readonly string[];
    readonly msgCount: bigint;
    readonly latencyUs: bigint;
    readonly registeredMs: bigint;
    readonly exitedMs: bigint;
    readonly exitReason: string;
  }

  /** Single trace or lifecycle event stored in the bounded ring buffer. */
  export interface ObsEvent {
    readonly seq: bigint;
    readonly tsMs: bigint;
    readonly kind: string;
    readonly pidId: bigint;
    readonly name: string;
    readonly detail: string;
    readonly latencyUs: bigint;
  }

  /** Aggregate runtime telemetry returned by observer-summary and GET /api/summary. */
  export interface ObsSummary {
    readonly live: bigint;
    readonly dead: bigint;
    readonly crashes: bigint;
    readonly totalRegistered: bigint;
    readonly totalMessages: bigint;
    readonly totalEvents: bigint;
    readonly eventCount: bigint;
    readonly eventCap: bigint;
    readonly uptimeMs: bigint;
    readonly throughputPerSec: bigint;
    readonly supervisors: bigint;
    readonly wsClients: bigint;
  }

  /** Tracked supervisor node in the application topology tree. */
  export interface ObsSupNode {
    readonly id: bigint;
    readonly pid: ObsTargetPid;
    readonly name: string;
    readonly strategy: string;
    readonly parentId: bigint;
    readonly children: readonly bigint[];
    readonly restarts: bigint;
    readonly health: string;
  }

  /** Internal queue and monitor-table telemetry for verifying bounded memory invariants. */
  export interface ObsInternals {
    readonly deadQueueLen: bigint;
    readonly supDeadCount: bigint;
    readonly supDeadQueueLen: bigint;
    readonly monitoredCount: bigint;
  }

  /** Opaque HTTP server handle map returned by lib/acr_http.aln. */
  export type HttpSrvHandle = ReadonlyMap<string, bigint | ObsTargetPid>;

  /** Running observer instance handle returned by observer-start / observer-start-opts. */
  export interface Observer {
    readonly engine: Pid<ObsCmd>;
    readonly engineSup: Pid<sup.Supctl>;
    readonly httpPort: bigint;
    readonly wsPort: bigint;
    readonly httpSrv: HttpSrvHandle;
    readonly wsSrv: ws.Wsserver | null;
    readonly opts: ObsOpts;
    readonly killToken: string;
  }

  /** Fixed-capacity ring buffer storing at most cap latest events keyed by (seq - 1) mod cap. */
  export interface EventRing {
    readonly cap: bigint;
    readonly nextSeq: bigint;
    readonly slots: ReadonlyMap<bigint, ObsEvent>;
  }

  /** Result of evicting or compacting dead process records from the bounded dead-actor FIFO queue. */
  export interface DeadQueue {
    readonly procs: ReadonlyMap<bigint, ObsProcess>;
    readonly p2id: ReadonlyMap<ObsTargetPid, bigint>;
    readonly head: readonly bigint[];
    readonly tail: readonly bigint[];
    readonly count: bigint;
    readonly qLen: bigint;
  }

  /** Result of evicting or compacting dead supervisor records from the bounded supervisor FIFO queue. */
  export interface SupDeadQueue {
    readonly sups: ReadonlyMap<bigint, ObsSupNode>;
    readonly sp2id: ReadonlyMap<ObsTargetPid, bigint>;
    readonly head: readonly bigint[];
    readonly tail: readonly bigint[];
    readonly count: bigint;
    readonly qLen: bigint;
  }

  /** Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate). */
  export type QueryParamRes = { tag: "QpMissing" } | { tag: "QpFound"; val: string } | { tag: "QpDuplicate" };
  export function QpMissing(): QueryParamRes { return { tag: "QpMissing" }; }
  export function QpFound(val: string): QueryParamRes { return { tag: "QpFound", val }; }
  export function QpDuplicate(): QueryParamRes { return { tag: "QpDuplicate" }; }

  /** Internal mutable-by-recursion state owned exclusively by the observer engine actor. */
  export interface ObsState {
    readonly startNs: bigint;
    readonly opts: ObsOpts;
    readonly httpPort: bigint;
    readonly myNode: bigint;
    readonly nextId: bigint;
    readonly nextSupId: bigint;
    readonly procs: ReadonlyMap<bigint, ObsProcess>;
    readonly pidToId: ReadonlyMap<ObsTargetPid, bigint>;
    readonly monitored: ReadonlyMap<ObsTargetPid, bigint>;
    readonly deadHead: readonly bigint[];
    readonly deadTail: readonly bigint[];
    readonly deadCount: bigint;
    readonly deadQLen: bigint;
    readonly maxDead: bigint;
    readonly sups: ReadonlyMap<bigint, ObsSupNode>;
    readonly supPidToId: ReadonlyMap<ObsTargetPid, bigint>;
    readonly supDeadHead: readonly bigint[];
    readonly supDeadTail: readonly bigint[];
    readonly supDeadCount: bigint;
    readonly supDeadQLen: bigint;
    readonly maxDeadSups: bigint;
    readonly ring: EventRing;
    readonly totalMessages: bigint;
    readonly crashes: bigint;
    readonly wsSubs: ReadonlyMap<Pid<WsSubCmd>, bigint>;
  }

  /** Startup handshake message delivered from the supervised engine actor to observer-start-opts. */
  export type ObsReadyMsg = { tag: "ObsEngineReady"; engine: Pid<ObsCmd> };
  export function ObsEngineReady(engine: Pid<ObsCmd>): ObsReadyMsg { return { tag: "ObsEngineReady", engine }; }

  /** Messages sent from the observer engine to a per-client WebSocket pusher actor. */
  export type WsSubCmd = { tag: "WsPushJson"; payload: string } | { tag: "WsSubStop" };
  export function WsPushJson(payload: string): WsSubCmd { return { tag: "WsPushJson", payload }; }
  export function WsSubStop(): WsSubCmd { return { tag: "WsSubStop" }; }

  /** Messages accepted by the observer engine actor (each RPC carries a unique correlation ref). */
  export type ObsCmd = { tag: "ObsSetHttpPort"; replyTo: Pid<ObsReply>; ref: bigint; port: bigint } | { tag: "ObsGetHttpPort"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsReg"; replyTo: Pid<ObsReply>; ref: bigint; target: ObsTargetPid; name: string; role: string; tags: readonly string[] } | { tag: "ObsUnreg"; replyTo: Pid<ObsReply>; ref: bigint; target: ObsTargetPid } | { tag: "ObsMetric"; replyTo: Pid<ObsReply>; ref: bigint; target: ObsTargetPid; msgDelta: bigint; latencyUs: bigint } | { tag: "ObsRecordEvent"; replyTo: Pid<ObsReply>; ref: bigint; kind: string; pidId: bigint; name: string; detail: string; latencyUs: bigint } | { tag: "ObsGetProcesses"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetProcessInfo"; replyTo: Pid<ObsReply>; ref: bigint; target: ObsTargetPid } | { tag: "ObsGetSummary"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetInternals"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsRegSup"; replyTo: Pid<ObsReply>; ref: bigint; supPid: ObsTargetPid; name: string; strategy: string; parentId: bigint; children: readonly bigint[]; restarts: bigint; health: string } | { tag: "ObsUnregSup"; replyTo: Pid<ObsReply>; ref: bigint; supPid: ObsTargetPid } | { tag: "ObsRecordRestart"; replyTo: Pid<ObsReply>; ref: bigint; supId: bigint; detail: string } | { tag: "ObsGetTree"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetEvents"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetSnapshotJson"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetSummaryJson"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetProcessesJson"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetTreeJson"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsGetEventsJson"; replyTo: Pid<ObsReply>; ref: bigint } | { tag: "ObsKillById"; replyTo: Pid<ObsReply>; ref: bigint; id: bigint; origin: string } | { tag: "ObsWsAttach"; replyTo: Pid<ObsReply>; ref: bigint; sub: Pid<WsSubCmd> } | { tag: "ObsWsAck"; sub: Pid<WsSubCmd> } | { tag: "ObsWsDetach"; sub: Pid<WsSubCmd> } | { tag: "ObsShutdown"; replyTo: Pid<ObsReply>; ref: bigint };
  export function ObsSetHttpPort(replyTo: Pid<ObsReply>, ref: bigint, port: bigint): ObsCmd { return { tag: "ObsSetHttpPort", replyTo, ref, port }; }
  export function ObsGetHttpPort(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetHttpPort", replyTo, ref }; }
  export function ObsReg(replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid, name: string, role: string, tags: readonly string[]): ObsCmd { return { tag: "ObsReg", replyTo, ref, target, name, role, tags }; }
  export function ObsUnreg(replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid): ObsCmd { return { tag: "ObsUnreg", replyTo, ref, target }; }
  export function ObsMetric(replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid, msgDelta: bigint, latencyUs: bigint): ObsCmd { return { tag: "ObsMetric", replyTo, ref, target, msgDelta, latencyUs }; }
  export function ObsRecordEvent(replyTo: Pid<ObsReply>, ref: bigint, kind: string, pidId: bigint, name: string, detail: string, latencyUs: bigint): ObsCmd { return { tag: "ObsRecordEvent", replyTo, ref, kind, pidId, name, detail, latencyUs }; }
  export function ObsGetProcesses(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetProcesses", replyTo, ref }; }
  export function ObsGetProcessInfo(replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid): ObsCmd { return { tag: "ObsGetProcessInfo", replyTo, ref, target }; }
  export function ObsGetSummary(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetSummary", replyTo, ref }; }
  export function ObsGetInternals(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetInternals", replyTo, ref }; }
  export function ObsRegSup(replyTo: Pid<ObsReply>, ref: bigint, supPid: ObsTargetPid, name: string, strategy: string, parentId: bigint, children: readonly bigint[], restarts: bigint, health: string): ObsCmd { return { tag: "ObsRegSup", replyTo, ref, supPid, name, strategy, parentId, children, restarts, health }; }
  export function ObsUnregSup(replyTo: Pid<ObsReply>, ref: bigint, supPid: ObsTargetPid): ObsCmd { return { tag: "ObsUnregSup", replyTo, ref, supPid }; }
  export function ObsRecordRestart(replyTo: Pid<ObsReply>, ref: bigint, supId: bigint, detail: string): ObsCmd { return { tag: "ObsRecordRestart", replyTo, ref, supId, detail }; }
  export function ObsGetTree(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetTree", replyTo, ref }; }
  export function ObsGetEvents(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetEvents", replyTo, ref }; }
  export function ObsGetSnapshotJson(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetSnapshotJson", replyTo, ref }; }
  export function ObsGetSummaryJson(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetSummaryJson", replyTo, ref }; }
  export function ObsGetProcessesJson(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetProcessesJson", replyTo, ref }; }
  export function ObsGetTreeJson(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetTreeJson", replyTo, ref }; }
  export function ObsGetEventsJson(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsGetEventsJson", replyTo, ref }; }
  export function ObsKillById(replyTo: Pid<ObsReply>, ref: bigint, id: bigint, origin: string): ObsCmd { return { tag: "ObsKillById", replyTo, ref, id, origin }; }
  export function ObsWsAttach(replyTo: Pid<ObsReply>, ref: bigint, sub: Pid<WsSubCmd>): ObsCmd { return { tag: "ObsWsAttach", replyTo, ref, sub }; }
  export function ObsWsAck(sub: Pid<WsSubCmd>): ObsCmd { return { tag: "ObsWsAck", sub }; }
  export function ObsWsDetach(sub: Pid<WsSubCmd>): ObsCmd { return { tag: "ObsWsDetach", sub }; }
  export function ObsShutdown(replyTo: Pid<ObsReply>, ref: bigint): ObsCmd { return { tag: "ObsShutdown", replyTo, ref }; }

  /** Correlated replies sent back from the observer engine actor to callers. */
  export type ObsReply = { tag: "ObsAck"; ref: bigint; ok: boolean } | { tag: "ObsIdReply"; ref: bigint; id: bigint } | { tag: "ObsProcessesReply"; ref: bigint; procs: readonly ObsProcess[] } | { tag: "ObsProcInfoReply"; ref: bigint; proc: ObsProcess | null } | { tag: "ObsSummaryReply"; ref: bigint; summary: ObsSummary } | { tag: "ObsInternalsReply"; ref: bigint; internals: ObsInternals } | { tag: "ObsTreeReply"; ref: bigint; nodes: readonly ObsSupNode[] } | { tag: "ObsEventsReply"; ref: bigint; events: readonly ObsEvent[] } | { tag: "ObsJsonReply"; ref: bigint; json: string } | { tag: "ObsKillReply"; ref: bigint; status: bigint; json: string };
  export function ObsAck(ref: bigint, ok: boolean): ObsReply { return { tag: "ObsAck", ref, ok }; }
  export function ObsIdReply(ref: bigint, id: bigint): ObsReply { return { tag: "ObsIdReply", ref, id }; }
  export function ObsProcessesReply(ref: bigint, procs: readonly ObsProcess[]): ObsReply { return { tag: "ObsProcessesReply", ref, procs }; }
  export function ObsProcInfoReply(ref: bigint, proc: ObsProcess | null): ObsReply { return { tag: "ObsProcInfoReply", ref, proc }; }
  export function ObsSummaryReply(ref: bigint, summary: ObsSummary): ObsReply { return { tag: "ObsSummaryReply", ref, summary }; }
  export function ObsInternalsReply(ref: bigint, internals: ObsInternals): ObsReply { return { tag: "ObsInternalsReply", ref, internals }; }
  export function ObsTreeReply(ref: bigint, nodes: readonly ObsSupNode[]): ObsReply { return { tag: "ObsTreeReply", ref, nodes }; }
  export function ObsEventsReply(ref: bigint, events: readonly ObsEvent[]): ObsReply { return { tag: "ObsEventsReply", ref, events }; }
  export function ObsJsonReply(ref: bigint, json: string): ObsReply { return { tag: "ObsJsonReply", ref, json }; }
  export function ObsKillReply(ref: bigint, status: bigint, json: string): ObsReply { return { tag: "ObsKillReply", ref, status, json }; }

  /** Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character. */
  // local
  function hexDigit(n: bigint): string {
    return bytesByte(((n < 10n) ? al_wrap((48n + n)) : al_wrap((87n + n))));
  }

  /** Escape a single byte according to RFC 8259 JSON string rules. */
  // local
  function jsonEscapeByte(b: bigint): string {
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
      return ("\\u00" + hexDigit((b >> 4n)) + hexDigit((b & 15n)));
    } else {
      return bytesByte(b);
    }
  }

  /** Tail-recursively escape bytes of s for RFC 8259 JSON string output. */
  // local
  function jsonEscapeLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      return jsonEscapeLoop(s, al_wrap((i + 1n)), n, cons(jsonEscapeByte(al_at(s, i)), acc));
    }
  }

  /** Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings. */
  export function obsJsonEscape(s: string): string {
    return jsonEscapeLoop(s, 0n, al_len(s), null);
  }

  /** Wrap string s in double quotes with full RFC 8259 JSON escaping. */
  // local
  function jsonStr(s: string): string {
    return ("\"" + obsJsonEscape(s) + "\"");
  }

  /** Escape a single byte for safe HTML text and attribute rendering (XSS prevention). */
  // local
  function htmlEscapeByte(b: bigint): string {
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
  function htmlEscapeLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      return htmlEscapeLoop(s, al_wrap((i + 1n)), n, cons(htmlEscapeByte(al_at(s, i)), acc));
    }
  }

  /** Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection. */
  export function obsHtmlEscape(s: string): string {
    return htmlEscapeLoop(s, 0n, al_len(s), null);
  }

  /** Join a list of strings with separator sep using O(n) tail recursion. */
  // local
  function joinStrLoop(xs: readonly string[], sep: string, first: boolean, acc: readonly string[]): string {
    if ((xs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      const nextAcc = (al_truthy(first) ? cons(head(xs), acc) : cons(head(xs), cons(sep, acc)));
      return joinStrLoop(tail(xs), sep, null, nextAcc);
    }
  }

  /** Join string list xs with separator sep. */
  // local
  function joinStr(xs: readonly string[], sep: string): string {
    return joinStrLoop(xs, sep, true, null);
  }

  /** Format a symbol or fallback exit reason as a lowercase string. */
  // local
  function reasonToStr(r: string): string {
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
  /** @caps !io */
  function elapsedMs(startNs: bigint): bigint {
    const d = al_div((sysTimeNs() - startNs), 1000000n);
    if ((d < 0n)) {
      return 0n;
    } else {
      return d;
    }
  }

  /** Encode raw binary bytes as a lowercase hexadecimal string. */
  // local
  function bytesToHexLoop(b: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const v = al_at(b, i);
      return bytesToHexLoop(b, al_wrap((i + 1n)), n, cons(hexDigit((v & 15n)), cons(hexDigit((v >> 4n)), acc)));
    }
  }

  /** Generate a 32-character lowercase hexadecimal CSPRNG token (128 bits of entropy). */
  // local
  /** @caps !fs-ro */
  function generateKillToken(): string {
    const raw = ws.acrWsRandBytes(16n);
    return bytesToHexLoop(raw, 0n, al_len(raw), null);
  }

  /** Constant-time byte comparison loop accumulating XOR differences across all bytes. */
  // local
  function constTimeEqLoop(a: string, b: string, i: bigint, n: bigint, diff: bigint): boolean {
    if ((i >= n)) {
      return al_bool((diff === 0n));
    } else {
      return constTimeEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs. */
  // local
  function constTimeEqP(a: string, b: string): boolean {
    const na = al_len(a);
    const nb = al_len(b);
    if (((na <= 0n) || (!(na === nb)))) {
      return null;
    } else {
      return constTimeEqLoop(a, b, 0n, na, 0n);
    }
  }

  /**
   * Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
   * Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
   */
  // local
  function parseNonnegI64Loop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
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
          return parseNonnegI64Loop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
        }
      }
    }
  }

  /** Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow. */
  // local
  function parseNonnegI64(s: string): bigint {
    if ((al_len(s) <= 0n)) {
      return -1n;
    } else {
      return parseNonnegI64Loop(s, 0n, al_len(s), 0n);
    }
  }

  /** Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow. */
  // local
  function parsePosI64(s: string): bigint {
    const v = parseNonnegI64(s);
    if ((v <= 0n)) {
      return -1n;
    } else {
      return v;
    }
  }

  /** Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535. */
  // local
  function originLoopbackSyntaxP(origin: string): boolean {
    const n = al_len(origin);
    if ((n === 0n)) {
      return true;
    } else {
      const portStr = (((n > 17n) && al_equal(al_sub(origin, 0n, 17n), "http://127.0.0.1:")) ? al_sub(origin, 17n, n) : (((n > 17n) && al_equal(al_sub(origin, 0n, 17n), "http://localhost:")) ? al_sub(origin, 17n, n) : (((n > 13n) && al_equal(al_sub(origin, 0n, 13n), "http://[::1]:")) ? al_sub(origin, 13n, n) : ((al_equal(origin, "http://127.0.0.1") ||
        al_equal(origin, "http://localhost") ||
        al_equal(origin, "http://[::1]")) ? "80" : ""))));
      const p = parsePosI64(portStr);
      return (al_bool((p >= 1n)) && al_bool((p <= 65535n)));
    }
  }

  /** Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin. */
  // local
  function allowedOriginP(origin: string, httpPort: bigint): boolean {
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
  function parsePidParts(p: ObsTargetPid): [bigint, bigint] {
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
        const nodeId = parseNonnegI64(al_sub(s, 6n, dot));
        const localId = parseNonnegI64(al_sub(s, al_wrap((dot + 1n)), al_wrap((n - 1n))));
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
  function findUniqueQueryParamLoop(q: string, pos: bigint, qlen: bigint, key: string, klen: bigint, prefix: string, plen: bigint, found: boolean, val: string): QueryParamRes {
    if ((pos >= qlen)) {
      if (al_truthy(found)) {
        return QpFound(val);
      } else {
        return QpMissing();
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
          return QpDuplicate();
        } else {
          return findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, true, (al_truthy(isKv) ? al_sub(q, al_wrap((pos + plen)), segEnd) : ""));
        }
      } else {
        return findUniqueQueryParamLoop(q, nextPos, qlen, key, klen, prefix, plen, found, val);
      }
    }
  }

  /** Extract a unique query parameter value for key, returning QpDuplicate if repeated. */
  // local
  function parseUniqueQueryParam(q: string, key: string): QueryParamRes {
    const prefix = (key + "=");
    return findUniqueQueryParamLoop(q, 0n, al_len(q), key, al_len(key), prefix, al_len(prefix), null, "");
  }

  /** Create an empty bounded EventRing with capacity clamped to at least 1. */
  // local
  function makeEmptyRing(cap: bigint): EventRing {
    return makeEventring(((cap < 1n) ? 1n : cap), 1n, new Map());
  }

  /** Push a new event into ring, overwriting the oldest slot once capacity is reached. */
  // local
  function ringPush(ring: EventRing, tsMs: bigint, kind: string, pidId: bigint, name: string, detail: string, latencyUs: bigint): [EventRing, ObsEvent] {
    const cap = eventringCap(ring);
    const seq = eventringNextSeq(ring);
    const slot = al_mod(al_wrap((seq - 1n)), cap);
    const ev = makeObsevent(seq, tsMs, kind, pidId, name, detail, latencyUs);
    const newSlots = mapPut(eventringSlots(ring), slot, ev);
    return cons(makeEventring(cap, al_wrap((seq + 1n)), newSlots), ev);
  }

  /** Collect retained ring events from seq cur up to end-seq in chronological order. */
  // local
  function ringCollectLoop(slots: ReadonlyMap<bigint, ObsEvent>, cap: bigint, cur: bigint, endSeq: bigint, acc: readonly ObsEvent[]): readonly ObsEvent[] {
    if ((cur > endSeq)) {
      return reverse(acc);
    } else {
      const slot = al_mod(al_wrap((cur - 1n)), cap);
      if (slots.has(slot)) {
        return ringCollectLoop(slots, cap, al_wrap((cur + 1n)), endSeq, cons(slots.get(slot), acc));
      } else {
        return ringCollectLoop(slots, cap, al_wrap((cur + 1n)), endSeq, acc);
      }
    }
  }

  /** Return all retained events in chronological order (oldest retained to newest). */
  // local
  function ringToList(ring: EventRing): readonly ObsEvent[] {
    const cap = eventringCap(ring);
    const total = al_wrap((eventringNextSeq(ring) - 1n));
    const cnt = ((total < cap) ? total : cap);
    const startSeq = al_wrap((al_wrap((total - cnt)) + 1n));
    if ((cnt <= 0n)) {
      return null;
    } else {
      return ringCollectLoop(eventringSlots(ring), cap, startSeq, total, null);
    }
  }

  /** Return the current number of events stored in ring (<= cap). */
  // local
  function ringCount(ring: EventRing): bigint {
    const total = al_wrap((eventringNextSeq(ring) - 1n));
    const cap = eventringCap(ring);
    if ((total < cap)) {
      return total;
    } else {
      return cap;
    }
  }

  /** Filter dead-queue IDs to only those still retained as non-alive in procs, preserving FIFO order. */
  // local
  function filterLiveDeadIds(procs: ReadonlyMap<bigint, ObsProcess>, xs: readonly bigint[], acc: readonly bigint[], cnt: bigint): [readonly bigint[], bigint] {
    if ((xs === null)) {
      return cons(reverse(acc), cnt);
    } else {
      const id = head(xs);
      if ((procs.has(id) && (!(al_eq(obsprocessStatus(procs.get(id)), sym("alive")))))) {
        return filterLiveDeadIds(procs, tail(xs), cons(id, acc), al_wrap((cnt + 1n)));
      } else {
        return filterLiveDeadIds(procs, tail(xs), acc, cnt);
      }
    }
  }

  /** Compact dead-queue FIFO lists when stale unregistered IDs exceed 2 * max-dead or dead-count reaches 0. */
  // local
  function compactDeadQueue(procs: ReadonlyMap<bigint, ObsProcess>, p2id: ReadonlyMap<ObsTargetPid, bigint>, head_2: readonly bigint[], tail_2: readonly bigint[], cnt: bigint, qLen: bigint, maxDead: bigint): DeadQueue {
    if ((cnt <= 0n)) {
      return makeDeadqueue(procs, p2id, null, null, 0n, 0n);
    } else if ((qLen <= al_wrap((2n * maxDead)))) {
      return makeDeadqueue(procs, p2id, head_2, tail_2, cnt, qLen);
    } else {
      const ordered = append(head_2, reverse(tail_2));
      const kept = filterLiveDeadIds(procs, ordered, null, 0n);
      return makeDeadqueue(procs, p2id, head(kept), null, tail(kept), tail(kept));
    }
  }

  /** Evict oldest dead process records from the FIFO dead queue until dead-count <= max-dead, then compact. */
  // local
  function evictDeadLoop(procs: ReadonlyMap<bigint, ObsProcess>, p2id: ReadonlyMap<ObsTargetPid, bigint>, head_2: readonly bigint[], tail_2: readonly bigint[], cnt: bigint, qLen: bigint, maxDead: bigint): DeadQueue {
    if ((cnt <= maxDead)) {
      return compactDeadQueue(procs, p2id, head_2, tail_2, cnt, qLen, maxDead);
    } else if ((!(head_2 === null))) {
      const id = head(head_2);
      const rest = tail(head_2);
      const q1 = ((qLen > 0n) ? al_wrap((qLen - 1n)) : 0n);
      if ((procs.has(id) && (!(al_eq(obsprocessStatus(procs.get(id)), sym("alive")))))) {
        const p = procs.get(id);
        const pid = obsprocessPid(p);
        const procs1 = mapDel(procs, id);
        const p2id1 = ((p2id.has(pid) && (p2id.get(pid) === id)) ? mapDel(p2id, pid) : p2id);
        return evictDeadLoop(procs1, p2id1, rest, tail_2, al_wrap((cnt - 1n)), q1, maxDead);
      } else {
        return evictDeadLoop(procs, p2id, rest, tail_2, cnt, q1, maxDead);
      }
    } else if ((!(tail_2 === null))) {
      return evictDeadLoop(procs, p2id, reverse(tail_2), null, cnt, qLen, maxDead);
    } else {
      return makeDeadqueue(procs, p2id, null, null, 0n, 0n);
    }
  }

  /** Filter supervisor dead-queue IDs to only those still retained as "dead" in sups, preserving FIFO order. */
  // local
  function filterLiveDeadSupIds(sups: ReadonlyMap<bigint, ObsSupNode>, xs: readonly bigint[], acc: readonly bigint[], cnt: bigint): [readonly bigint[], bigint] {
    if ((xs === null)) {
      return cons(reverse(acc), cnt);
    } else {
      const sid = head(xs);
      if ((sups.has(sid) && al_equal(obssupnodeHealth(sups.get(sid)), "dead"))) {
        return filterLiveDeadSupIds(sups, tail(xs), cons(sid, acc), al_wrap((cnt + 1n)));
      } else {
        return filterLiveDeadSupIds(sups, tail(xs), acc, cnt);
      }
    }
  }

  /** Compact dead-supervisor FIFO lists when stale unregistered IDs exceed 2 * max-dead-sups or count reaches 0. */
  // local
  function compactDeadSupQueue(sups: ReadonlyMap<bigint, ObsSupNode>, sp2id: ReadonlyMap<ObsTargetPid, bigint>, head_2: readonly bigint[], tail_2: readonly bigint[], cnt: bigint, qLen: bigint, maxDead: bigint): SupDeadQueue {
    if ((cnt <= 0n)) {
      return makeSupdeadqueue(sups, sp2id, null, null, 0n, 0n);
    } else if ((qLen <= al_wrap((2n * maxDead)))) {
      return makeSupdeadqueue(sups, sp2id, head_2, tail_2, cnt, qLen);
    } else {
      const ordered = append(head_2, reverse(tail_2));
      const kept = filterLiveDeadSupIds(sups, ordered, null, 0n);
      return makeSupdeadqueue(sups, sp2id, head(kept), null, tail(kept), tail(kept));
    }
  }

  /** Evict oldest dead supervisor records from the FIFO dead queue until sup-dead-count <= max-dead-sups. */
  // local
  function evictDeadSupsLoop(sups: ReadonlyMap<bigint, ObsSupNode>, sp2id: ReadonlyMap<ObsTargetPid, bigint>, head_2: readonly bigint[], tail_2: readonly bigint[], cnt: bigint, qLen: bigint, maxDead: bigint): SupDeadQueue {
    if ((cnt <= maxDead)) {
      return compactDeadSupQueue(sups, sp2id, head_2, tail_2, cnt, qLen, maxDead);
    } else if ((!(head_2 === null))) {
      const sid = head(head_2);
      const rest = tail(head_2);
      const q1 = ((qLen > 0n) ? al_wrap((qLen - 1n)) : 0n);
      if ((sups.has(sid) && al_equal(obssupnodeHealth(sups.get(sid)), "dead"))) {
        const sn = sups.get(sid);
        const spid = obssupnodePid(sn);
        const sups1 = mapDel(sups, sid);
        const sp2id1 = ((sp2id.has(spid) && (sp2id.get(spid) === sid)) ? mapDel(sp2id, spid) : sp2id);
        return evictDeadSupsLoop(sups1, sp2id1, rest, tail_2, al_wrap((cnt - 1n)), q1, maxDead);
      } else {
        return evictDeadSupsLoop(sups, sp2id, rest, tail_2, cnt, q1, maxDead);
      }
    } else if ((!(tail_2 === null))) {
      return evictDeadSupsLoop(sups, sp2id, reverse(tail_2), null, cnt, qLen, maxDead);
    } else {
      return makeSupdeadqueue(sups, sp2id, null, null, 0n, 0n);
    }
  }

  /** Split a list of i64 keys into two halves for tail-recursive merge sort. */
  // local
  function splitI64List(xs: readonly bigint[], a: readonly bigint[], b: readonly bigint[]): [readonly bigint[], readonly bigint[]] {
    if ((xs === null)) {
      return cons(a, b);
    } else {
      return splitI64List(tail(xs), b, cons(head(xs), a));
    }
  }

  /** Merge two ascending lists of i64 into ascending order using tail recursion. */
  // local
  function mergeI64Lists(a: readonly bigint[], b: readonly bigint[], acc: readonly bigint[]): readonly bigint[] {
    if ((a === null)) {
      return append(reverse(acc), b);
    } else if ((b === null)) {
      return append(reverse(acc), a);
    } else if ((head(a) <= head(b))) {
      return mergeI64Lists(tail(a), b, cons(head(a), acc));
    } else {
      return mergeI64Lists(a, tail(b), cons(head(b), acc));
    }
  }

  /** Sort a list of i64 IDs in ascending order in O(k log k) time independent of historical ID churn. */
  // local
  function sortI64List(xs: readonly bigint[]): readonly bigint[] {
    if (((xs === null) || (tail(xs) === null))) {
      return xs;
    } else {
      const halves = splitI64List(xs, null, null);
      return mergeI64Lists(sortI64List(head(halves)), sortI64List(tail(halves)), null);
    }
  }

  /** Collect processes for sorted ascending IDs from procs map. */
  // local
  function collectProcsByIds(procs: ReadonlyMap<bigint, ObsProcess>, ids: readonly bigint[], acc: readonly ObsProcess[]): readonly ObsProcess[] {
    if ((ids === null)) {
      return reverse(acc);
    } else if (procs.has(head(ids))) {
      return collectProcsByIds(procs, tail(ids), cons(procs.get(head(ids)), acc));
    } else {
      return collectProcsByIds(procs, tail(ids), acc);
    }
  }

  /** Return all tracked processes ordered by registration ID. */
  // local
  function stateProcesses(st: ObsState): readonly ObsProcess[] {
    const procs = obsstateProcs(st);
    return collectProcsByIds(procs, sortI64List(mapKeys(procs)), null);
  }

  /** Collect supervisor nodes for sorted ascending IDs from sups map. */
  // local
  function collectSupsByIds(sups: ReadonlyMap<bigint, ObsSupNode>, ids: readonly bigint[], acc: readonly ObsSupNode[]): readonly ObsSupNode[] {
    if ((ids === null)) {
      return reverse(acc);
    } else if (sups.has(head(ids))) {
      return collectSupsByIds(sups, tail(ids), cons(sups.get(head(ids)), acc));
    } else {
      return collectSupsByIds(sups, tail(ids), acc);
    }
  }

  /** Return all tracked supervisor nodes ordered by registration ID. */
  // local
  function stateSupervisors(st: ObsState): readonly ObsSupNode[] {
    const sups = obsstateSups(st);
    return collectSupsByIds(sups, sortI64List(mapKeys(sups)), null);
  }

  /** Count live and dead processes in procs list as (live . dead). */
  // local
  function countStatusLoop(ps: readonly ObsProcess[], live: bigint, dead: bigint): [bigint, bigint] {
    if ((ps === null)) {
      return cons(live, dead);
    } else if (al_eq(obsprocessStatus(head(ps)), sym("alive"))) {
      return countStatusLoop(tail(ps), al_wrap((live + 1n)), dead);
    } else {
      return countStatusLoop(tail(ps), live, al_wrap((dead + 1n)));
    }
  }

  /** Compute an ObsSummary snapshot from current engine state and monotonic elapsed time. */
  // local
  function computeSummary(st: ObsState, nowMs: bigint): ObsSummary {
    const ps = stateProcesses(st);
    const ld = countStatusLoop(ps, 0n, 0n);
    const live = head(ld);
    const dead = tail(ld);
    const ring = obsstateRing(st);
    const totalEv = al_wrap((eventringNextSeq(ring) - 1n));
    const evCnt = ringCount(ring);
    const evCap = eventringCap(ring);
    const totalMsgs = obsstateTotalMessages(st);
    const tput = ((nowMs > 0n) ? al_div((totalMsgs * 1000n), nowMs) : 0n);
    const supCnt = al_len(obsstateSups(st));
    const wsCnt = al_len(obsstateWsSubs(st));
    return makeObssummary(
      live,
      dead,
      obsstateCrashes(st),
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
  function jsonStrListLoop(xs: readonly string[], acc: readonly string[]): string {
    if ((xs === null)) {
      return ("[" + joinStr(reverse(acc), ",") + "]");
    } else {
      return jsonStrListLoop(tail(xs), cons(jsonStr(head(xs)), acc));
    }
  }

  /** Serialize an ObsSummary record into a JSON object string. */
  // local
  function summaryToJson(s: ObsSummary, nodeName: string, allowKill: boolean): string {
    return bytesConcat(
      [
        "{\"node\":",
        jsonStr(nodeName),
        ",\"live\":",
        al_str(obssummaryLive(s)),
        ",\"dead\":",
        al_str(obssummaryDead(s)),
        ",\"crashes\":",
        al_str(obssummaryCrashes(s)),
        ",\"total_registered\":",
        al_str(obssummaryTotalRegistered(s)),
        ",\"total_messages\":",
        al_str(obssummaryTotalMessages(s)),
        ",\"total_events\":",
        al_str(obssummaryTotalEvents(s)),
        ",\"event_count\":",
        al_str(obssummaryEventCount(s)),
        ",\"event_cap\":",
        al_str(obssummaryEventCap(s)),
        ",\"uptime_ms\":",
        al_str(obssummaryUptimeMs(s)),
        ",\"throughput_per_sec\":",
        al_str(obssummaryThroughputPerSec(s)),
        ",\"supervisors\":",
        al_str(obssummarySupervisors(s)),
        ",\"ws_clients\":",
        al_str(obssummaryWsClients(s)),
        ",\"allow_kill\":",
        (al_truthy(allowKill) ? "true" : "false"),
        "}"
      ]
    );
  }

  /** Serialize one ObsProcess record into a JSON object string with live uptime calculation. */
  // local
  function processToJson(p: ObsProcess, nowMs: bigint): string {
    const aliveP = al_eq(obsprocessStatus(p), sym("alive"));
    const endMs = (al_truthy(aliveP) ? nowMs : obsprocessExitedMs(p));
    const up0 = al_wrap((endMs - obsprocessRegisteredMs(p)));
    const upMs = ((up0 < 0n) ? 0n : up0);
    return bytesConcat(
      [
        "{\"id\":",
        al_str(obsprocessId(p)),
        ",\"pid\":",
        jsonStr(("pid#" + al_str(obsprocessId(p)))),
        ",\"name\":",
        jsonStr(obsprocessName(p)),
        ",\"status\":",
        jsonStr((al_truthy(aliveP) ? "alive" : "dead")),
        ",\"role\":",
        jsonStr(obsprocessRole(p)),
        ",\"tags\":",
        jsonStrListLoop(obsprocessTags(p), null),
        ",\"msg_count\":",
        al_str(obsprocessMsgCount(p)),
        ",\"latency_us\":",
        al_str(obsprocessLatencyUs(p)),
        ",\"uptime_ms\":",
        al_str(upMs),
        ",\"registered_ms\":",
        al_str(obsprocessRegisteredMs(p)),
        ",\"exited_ms\":",
        al_str(obsprocessExitedMs(p)),
        ",\"exit_reason\":",
        jsonStr(obsprocessExitReason(p)),
        "}"
      ]
    );
  }

  /** Serialize a list of ObsProcess records into a JSON array string. */
  // local
  function processesToJsonLoop(ps: readonly ObsProcess[], nowMs: bigint, acc: readonly string[]): string {
    if ((ps === null)) {
      return ("[" + joinStr(reverse(acc), ",") + "]");
    } else {
      return processesToJsonLoop(tail(ps), nowMs, cons(processToJson(head(ps), nowMs), acc));
    }
  }

  /** Serialize one ObsEvent record into a JSON object string. */
  // local
  function eventToJson(ev: ObsEvent): string {
    return bytesConcat(
      [
        "{\"seq\":",
        al_str(obseventSeq(ev)),
        ",\"ts_ms\":",
        al_str(obseventTsMs(ev)),
        ",\"kind\":",
        jsonStr(obseventKind(ev)),
        ",\"pid_id\":",
        al_str(obseventPidId(ev)),
        ",\"name\":",
        jsonStr(obseventName(ev)),
        ",\"detail\":",
        jsonStr(obseventDetail(ev)),
        ",\"latency_us\":",
        al_str(obseventLatencyUs(ev)),
        "}"
      ]
    );
  }

  /** Serialize a list of ObsEvent records into a JSON array string. */
  // local
  function eventsToJsonLoop(evs: readonly ObsEvent[], acc: readonly string[]): string {
    if ((evs === null)) {
      return ("[" + joinStr(reverse(acc), ",") + "]");
    } else {
      return eventsToJsonLoop(tail(evs), cons(eventToJson(head(evs)), acc));
    }
  }

  /** Serialize child process references for a supervisor node as JSON objects. */
  // local
  function supChildProcsJson(childIds: readonly bigint[], procs: ReadonlyMap<bigint, ObsProcess>, acc: readonly string[]): string {
    if ((childIds === null)) {
      return ("[" + joinStr(reverse(acc), ",") + "]");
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
                jsonStr(obsprocessName(p)),
                ",\"status\":",
                jsonStr((al_eq(obsprocessStatus(p), sym("alive")) ? "alive" : "dead")),
                ",\"role\":",
                jsonStr(obsprocessRole(p)),
                "}"
              ]
            );
          })()
          : bytesConcat(
            [
              "{\"id\":",
              al_str(cid),
              ",\"name\":",
              jsonStr(("actor#" + al_str(cid))),
              ",\"status\":\"unknown\",\"role\":\"actor\"}"
            ]
          )
      );
      return supChildProcsJson(tail(childIds), procs, cons(item, acc));
    }
  }

  /** Filter supervisor nodes whose parent-id equals target-parent. */
  // local
  function filterChildSups(nodes: readonly ObsSupNode[], targetParent: bigint, acc: readonly ObsSupNode[]): readonly ObsSupNode[] {
    if ((nodes === null)) {
      return reverse(acc);
    } else {
      const n = head(nodes);
      if ((obssupnodeParentId(n) === targetParent)) {
        return filterChildSups(tail(nodes), targetParent, cons(n, acc));
      } else {
        return filterChildSups(tail(nodes), targetParent, acc);
      }
    }
  }

  /** Serialize one supervisor node and its nested sub-supervisors (bounded depth for cycle safety). */
  // local
  function supNodeToJson(node: ObsSupNode, allSups: readonly ObsSupNode[], procs: ReadonlyMap<bigint, ObsProcess>, depth: bigint): string {
    const subSups = ((depth <= 0n) ? null : filterChildSups(allSups, obssupnodeId(node), null));
    const subJson = supListToJson(subSups, allSups, procs, al_wrap((depth - 1n)), null);
    return bytesConcat(
      [
        "{\"id\":",
        al_str(obssupnodeId(node)),
        ",\"pid\":",
        jsonStr(("sup#" + al_str(obssupnodeId(node)))),
        ",\"name\":",
        jsonStr(obssupnodeName(node)),
        ",\"strategy\":",
        jsonStr(obssupnodeStrategy(node)),
        ",\"parent_id\":",
        al_str(obssupnodeParentId(node)),
        ",\"restarts\":",
        al_str(obssupnodeRestarts(node)),
        ",\"health\":",
        jsonStr(obssupnodeHealth(node)),
        ",\"children\":",
        supChildProcsJson(obssupnodeChildren(node), procs, null),
        ",\"sub_supervisors\":",
        subJson,
        "}"
      ]
    );
  }

  /** Serialize a list of supervisor nodes into a JSON array string. */
  // local
  function supListToJson(nodes: readonly ObsSupNode[], allSups: readonly ObsSupNode[], procs: ReadonlyMap<bigint, ObsProcess>, depth: bigint, acc: readonly string[]): string {
    if ((nodes === null)) {
      return ("[" + joinStr(reverse(acc), ",") + "]");
    } else {
      return supListToJson(tail(nodes), allSups, procs, depth, cons(supNodeToJson(head(nodes), allSups, procs, depth), acc));
    }
  }

  /** Serialize the full supervisor topology starting from root supervisors (parent-id == 0). */
  // local
  function treeToJson(st: ObsState): string {
    const allSups = stateSupervisors(st);
    const roots = filterChildSups(allSups, 0n, null);
    return supListToJson(roots, allSups, obsstateProcs(st), 16n, null);
  }

  /** Serialize a full live snapshot JSON object for WebSocket initial sync and dashboard refresh. */
  // local
  function snapshotToJson(st: ObsState, nowMs: bigint): string {
    const opts = obsstateOpts(st);
    const sum_2 = computeSummary(st, nowMs);
    const ps = stateProcesses(st);
    const evs = ringToList(obsstateRing(st));
    return bytesConcat(
      [
        "{\"type\":\"snapshot\",\"summary\":",
        summaryToJson(sum_2, obsoptsNodeName(opts), obsoptsAllowKill(opts)),
        ",\"processes\":",
        processesToJsonLoop(ps, nowMs, null),
        ",\"tree\":",
        treeToJson(st),
        ",\"events\":",
        eventsToJsonLoop(evs, null),
        "}"
      ]
    );
  }

  /** Safely send a command to a WS pusher actor, catching mailbox-full errors without crashing engine. */
  // local
  /** @caps (!actors !try) */
  function trySendWs(sub: Pid<WsSubCmd>, msg: WsSubCmd): boolean {
    const r = xaTry(
      ((): boolean => {
        send(sub, msg);
        return true;
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Safely send a reply to an RPC caller without letting a full caller mailbox crash the engine. */
  // local
  /** @caps (!actors !try) */
  function trySendReply(replyTo: Pid<ObsReply>, rep: ObsReply): boolean {
    const r = xaTry(
      ((): boolean => {
        send(replyTo, rep);
        return true;
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Safely send a command to the observer engine actor, returning nil if send raises. */
  // local
  /** @caps (!actors !try) */
  function trySendEngine(engine: Pid<ObsCmd>, cmd: ObsCmd): boolean {
    const r = xaTry(
      ((): boolean => {
        send(engine, cmd);
        return true;
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Non-blocking bounded broadcast to WS subscribers: drops past 64 in-flight and auto-detaches failed sends. */
  // local
  /** @caps (!actors !try) */
  function wsBroadcastLoop(keys: readonly Pid<WsSubCmd>[], subs: ReadonlyMap<Pid<WsSubCmd>, bigint>, payload: string): ReadonlyMap<Pid<WsSubCmd>, bigint> {
    if ((keys === null)) {
      return subs;
    } else {
      const sub = head(keys);
      const inflight = al_map_get_or(subs, sub, 0n);
      if ((inflight >= 64n)) {
        return wsBroadcastLoop(tail(keys), subs, payload);
      } else if (al_truthy(trySendWs(sub, WsPushJson(payload)))) {
        return wsBroadcastLoop(tail(keys), mapPut(subs, sub, al_wrap((inflight + 1n))), payload);
      } else {
        return wsBroadcastLoop(tail(keys), mapDel(subs, sub), payload);
      }
    }
  }

  /** Broadcast a newly recorded event to all WS clients, returning the updated subscriber map. */
  // local
  /** @caps (!actors !try) */
  function broadcastEvent(st: ObsState, ev: ObsEvent): ObsState {
    const subs = obsstateWsSubs(st);
    if ((al_len(subs) === 0n)) {
      return st;
    } else {
      const subs1 = wsBroadcastLoop(mapKeys(subs), subs, ("{\"type\":\"event\",\"event\":" + eventToJson(ev) + "}"));
      return obsstateWithWsSubs(st, subs1);
    }
  }

  /** Send WsSubStop to all attached WebSocket subscriber actors during observer shutdown. */
  // local
  /** @caps (!actors !try) */
  function wsStopAllLoop(subs: readonly Pid<WsSubCmd>[]): boolean {
    if ((subs === null)) {
      return true;
    } else {
      trySendWs(head(subs), WsSubStop());
      return wsStopAllLoop(tail(subs));
    }
  }

  /** Erase a caller's actor protocol parameter into ObsTargetPid for monitor-only storage. */
  // local
  function asTargetPid<M>(p: Pid<M>): ObsTargetPid {
    const erased = ((0n === 1n) ? sym("p") : p);
    return erased;
  }

  /** Reinterpret an observed handle as a WsSubCmd key solely for map membership cleanup on DOWN. */
  // local
  function asWsSubKey(p: ObsTargetPid): Pid<WsSubCmd> {
    const erased = ((0n === 1n) ? sym("p") : p);
    return erased;
  }

  /**
   * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
   * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
   */
  // local
  /** @caps !actors */
  function __acr_rt_demonitor(ref: bigint): boolean {
    const _s = self();
    if (al_truthy(pidp(_s))) {
      return al_bool((ref >= 0n));
    } else {
      return null;
    }
  }

  /** Return t iff target belongs to a remote cluster node rather than my-node. */
  // local
  function isRemotePidP(target: ObsTargetPid, myNode: bigint): boolean {
    const parts = parsePidParts(target);
    const dstNode = head(parts);
    return (al_bool((dstNode > 0n)) && al_bool((!(dstNode === myNode))));
  }

  /** Return t iff target is still referenced by processes, supervisors, or active WS subscribers. */
  // local
  function targetStillTrackedP(st: ObsState, target: ObsTargetPid): boolean {
    return (
      al_bool(obsstatePidToId(st).has(target)) ||
      (
        al_bool(obsstateSupPidToId(st).has(target)) ||
        al_bool(obsstateWsSubs(st).has(asWsSubKey(target)))
      )
    );
  }

  /** Install at most one active watch for target: local link (ref 0) or remote monitor (ref > 0). */
  // local
  /** @caps !actors */
  function ensureMonitored(mon: ReadonlyMap<ObsTargetPid, bigint>, target: ObsTargetPid, myNode: bigint): ReadonlyMap<ObsTargetPid, bigint> {
    if (mon.has(target)) {
      return mon;
    } else if (al_truthy(isRemotePidP(target, myNode))) {
      const mref = monitor(target);
      return mapPut(mon, target, (numberp(mref) ? al_wrap((mref + 0n)) : 0n));
    } else {
      sup.link(target);
      return mapPut(mon, target, 0n);
    }
  }

  /** Remove runtime watch and monitored map entry for target (unlink for local, demonitor for remote). */
  // local
  /** @caps !actors */
  function unwatchTarget(mon: ReadonlyMap<ObsTargetPid, bigint>, target: ObsTargetPid): ReadonlyMap<ObsTargetPid, bigint> {
    if ((!mon.has(target))) {
      return mon;
    } else {
      const mref = mon.get(target);
      if ((mref > 0n)) {
        __acr_rt_demonitor(mref);
      } else {
        sup.unlink(target);
      }
      return mapDel(mon, target);
    }
  }

  /** Tear down all active runtime watches on observer engine shutdown so no linked target gets exit notices. */
  // local
  /** @caps !actors */
  function unwatchAllLoop(ks: readonly ObsTargetPid[], mon: ReadonlyMap<ObsTargetPid, bigint>): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const k = head(ks);
      if (mon.has(k)) {
        const mref = mon.get(k);
        if ((mref > 0n)) {
          __acr_rt_demonitor(mref);
        } else {
          sup.unlink(k);
        }
      }
      return unwatchAllLoop(tail(ks), mon);
    }
  }

  /** Handle a local (exit/down p reason) or remote (:DOWN ref p reason) notice for actors, supervisors, or WS subs. */
  // local
  /** @caps (!io !actors !try) */
  function handleDownNotice(st: ObsState, deadPid: ObsTargetPid, reason: string): ObsState {
    const nowMs = elapsedMs(obsstateStartNs(st));
    const rstr = reasonToStr(reason);
    const isCrash = (al_bool((!(al_eq(reason, sym("normal"))))) && al_bool((!(al_eq(reason, sym("shutdown"))))));
    const mon0 = obsstateMonitored(st);
    const mon1 = (mon0.has(deadPid) ? unwatchTarget(mon0, deadPid) : mon0);
    const subs0 = obsstateWsSubs(st);
    const subKey = asWsSubKey(deadPid);
    const subs1 = (subs0.has(subKey) ? mapDel(subs0, subKey) : subs0);
    const st0 = obsstateWithMonitored(obsstateWithWsSubs(st, subs1), mon1);
    const p2id = obsstatePidToId(st0);
    const procs0 = obsstateProcs(st0);
    const st1 = (
      p2id.has(deadPid)
        ? (() => {
          const id = p2id.get(deadPid);
          if (procs0.has(id)) {
            const p = procs0.get(id);
            const wasAlive = al_eq(obsprocessStatus(p), sym("alive"));
            if ((!al_truthy(wasAlive))) {
              return st0;
            } else {
              const p2 = makeObsprocess(
                obsprocessId(p),
                obsprocessPid(p),
                obsprocessName(p),
                sym("dead"),
                obsprocessRole(p),
                obsprocessTags(p),
                obsprocessMsgCount(p),
                obsprocessLatencyUs(p),
                obsprocessRegisteredMs(p),
                nowMs,
                rstr
              );
              const dq = evictDeadLoop(mapPut(procs0, id, p2), p2id, obsstateDeadHead(st0), cons(id, obsstateDeadTail(st0)), al_wrap((obsstateDeadCount(st0) + 1n)), al_wrap((obsstateDeadQLen(st0) + 1n)), obsstateMaxDead(st0));
              const evKind = (al_truthy(isCrash) ? "crash" : "exit");
              const pr = ringPush(obsstateRing(st0), nowMs, evKind, id, obsprocessName(p), rstr, 0n);
              const newCrashes = (al_truthy(isCrash) ? al_wrap((obsstateCrashes(st0) + 1n)) : obsstateCrashes(st0));
              const nextSt = makeObsstate(
                obsstateStartNs(st0),
                obsstateOpts(st0),
                obsstateHttpPort(st0),
                obsstateMyNode(st0),
                obsstateNextId(st0),
                obsstateNextSupId(st0),
                deadqueueProcs(dq),
                deadqueueP2id(dq),
                mon1,
                deadqueueHead(dq),
                deadqueueTail(dq),
                deadqueueCount(dq),
                deadqueueQLen(dq),
                obsstateMaxDead(st0),
                obsstateSups(st0),
                obsstateSupPidToId(st0),
                obsstateSupDeadHead(st0),
                obsstateSupDeadTail(st0),
                obsstateSupDeadCount(st0),
                obsstateSupDeadQLen(st0),
                obsstateMaxDeadSups(st0),
                head(pr),
                obsstateTotalMessages(st0),
                newCrashes,
                subs1
              );
              return broadcastEvent(nextSt, tail(pr));
            }
          } else {
            return st0;
          }
        })()
        : st0
    );
    const sp2id = obsstateSupPidToId(st1);
    const sups0 = obsstateSups(st1);
    if (sp2id.has(deadPid)) {
      const sid = sp2id.get(deadPid);
      if (sups0.has(sid)) {
        const sn = sups0.get(sid);
        if (al_equal(obssupnodeHealth(sn), "dead")) {
          return st1;
        } else {
          const sn2 = obssupnodeWithHealth(sn, "dead");
          const sdq = evictDeadSupsLoop(mapPut(sups0, sid, sn2), sp2id, obsstateSupDeadHead(st1), cons(sid, obsstateSupDeadTail(st1)), al_wrap((obsstateSupDeadCount(st1) + 1n)), al_wrap((obsstateSupDeadQLen(st1) + 1n)), obsstateMaxDeadSups(st1));
          const pr = ringPush(obsstateRing(st1), nowMs, (al_truthy(isCrash) ? "crash" : "exit"), sid, obssupnodeName(sn), ("supervisor:" + rstr), 0n);
          const nextSt = makeObsstate(
            obsstateStartNs(st1),
            obsstateOpts(st1),
            obsstateHttpPort(st1),
            obsstateMyNode(st1),
            obsstateNextId(st1),
            obsstateNextSupId(st1),
            obsstateProcs(st1),
            obsstatePidToId(st1),
            obsstateMonitored(st1),
            obsstateDeadHead(st1),
            obsstateDeadTail(st1),
            obsstateDeadCount(st1),
            obsstateDeadQLen(st1),
            obsstateMaxDead(st1),
            supdeadqueueSups(sdq),
            supdeadqueueSp2id(sdq),
            supdeadqueueHead(sdq),
            supdeadqueueTail(sdq),
            supdeadqueueCount(sdq),
            supdeadqueueQLen(sdq),
            obsstateMaxDeadSups(st1),
            head(pr),
            obsstateTotalMessages(st1),
            obsstateCrashes(st1),
            obsstateWsSubs(st1)
          );
          return broadcastEvent(nextSt, tail(pr));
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
  /** @caps (!io !actors !try) */
  function handleReg(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid, name: string, role: string, tags: readonly string[]): ObsState {
    const nowMs = elapsedMs(obsstateStartNs(st));
    const p2id = obsstatePidToId(st);
    const procs0 = obsstateProcs(st);
    const existing = al_bool(p2id.has(target));
    const id = (al_truthy(existing) ? p2id.get(target) : obsstateNextId(st));
    const nextId = (al_truthy(existing) ? obsstateNextId(st) : al_wrap((id + 1n)));
    const oldP = ((al_truthy(existing) && procs0.has(id)) ? procs0.get(id) : null);
    const wasDead = (al_bool((!(oldP === null))) && al_bool((!(al_eq(obsprocessStatus(oldP), sym("alive"))))));
    const proc = (
      al_truthy(wasDead)
        ? makeObsprocess(
          id,
          target,
          name,
          sym("dead"),
          role,
          tags,
          obsprocessMsgCount(oldP),
          obsprocessLatencyUs(oldP),
          obsprocessRegisteredMs(oldP),
          obsprocessExitedMs(oldP),
          obsprocessExitReason(oldP)
        )
        : makeObsprocess(id, target, name, sym("alive"), role, tags, 0n, 0n, nowMs, 0n, "")
    );
    const mon1 = (
      al_truthy(wasDead)
        ? obsstateMonitored(st)
        : ensureMonitored(obsstateMonitored(st), target, obsstateMyNode(st))
    );
    const pr = ringPush(obsstateRing(st), nowMs, "register", id, name, role, 0n);
    const st1 = makeObsstate(
      obsstateStartNs(st),
      obsstateOpts(st),
      obsstateHttpPort(st),
      obsstateMyNode(st),
      nextId,
      obsstateNextSupId(st),
      mapPut(procs0, id, proc),
      mapPut(p2id, target, id),
      mon1,
      obsstateDeadHead(st),
      obsstateDeadTail(st),
      obsstateDeadCount(st),
      obsstateDeadQLen(st),
      obsstateMaxDead(st),
      obsstateSups(st),
      obsstateSupPidToId(st),
      obsstateSupDeadHead(st),
      obsstateSupDeadTail(st),
      obsstateSupDeadCount(st),
      obsstateSupDeadQLen(st),
      obsstateMaxDeadSups(st),
      head(pr),
      obsstateTotalMessages(st),
      obsstateCrashes(st),
      obsstateWsSubs(st)
    );
    const nextSt = broadcastEvent(st1, tail(pr));
    trySendReply(replyTo, ObsIdReply(ref, id));
    return nextSt;
  }

  /** Handle ObsUnreg: remove target from registry, compact dead queue, and release runtime watch if unused. */
  // local
  /** @caps (!io !actors !try) */
  function handleUnreg(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid): ObsState {
    const p2id = obsstatePidToId(st);
    if ((!p2id.has(target))) {
      trySendReply(replyTo, ObsAck(ref, null));
      return st;
    } else {
      const nowMs = elapsedMs(obsstateStartNs(st));
      const id = p2id.get(target);
      const procs0 = obsstateProcs(st);
      const hasP = al_bool(procs0.has(id));
      const oldP = (al_truthy(hasP) ? procs0.get(id) : null);
      const pname = ((oldP === null) ? "" : obsprocessName(oldP));
      const wasDead = (al_bool((!(oldP === null))) && al_bool((!(al_eq(obsprocessStatus(oldP), sym("alive"))))));
      const dc1 = (
        (al_truthy(wasDead) && (obsstateDeadCount(st) > 0n))
          ? al_wrap((obsstateDeadCount(st) - 1n))
          : obsstateDeadCount(st)
      );
      const procs1 = (al_truthy(hasP) ? mapDel(procs0, id) : procs0);
      const p2id1 = mapDel(p2id, target);
      const dq = compactDeadQueue(procs1, p2id1, obsstateDeadHead(st), obsstateDeadTail(st), dc1, obsstateDeadQLen(st), obsstateMaxDead(st));
      const stillTracked = (
        al_bool(obsstateSupPidToId(st).has(target)) ||
        al_bool(obsstateWsSubs(st).has(asWsSubKey(target)))
      );
      const mon1 = (al_truthy(stillTracked) ? obsstateMonitored(st) : unwatchTarget(obsstateMonitored(st), target));
      const pr = ringPush(obsstateRing(st), nowMs, "unregister", id, pname, "unregistered", 0n);
      const st1 = makeObsstate(
        obsstateStartNs(st),
        obsstateOpts(st),
        obsstateHttpPort(st),
        obsstateMyNode(st),
        obsstateNextId(st),
        obsstateNextSupId(st),
        deadqueueProcs(dq),
        deadqueueP2id(dq),
        mon1,
        deadqueueHead(dq),
        deadqueueTail(dq),
        deadqueueCount(dq),
        deadqueueQLen(dq),
        obsstateMaxDead(st),
        obsstateSups(st),
        obsstateSupPidToId(st),
        obsstateSupDeadHead(st),
        obsstateSupDeadTail(st),
        obsstateSupDeadCount(st),
        obsstateSupDeadQLen(st),
        obsstateMaxDeadSups(st),
        head(pr),
        obsstateTotalMessages(st),
        obsstateCrashes(st),
        obsstateWsSubs(st)
      );
      const nextSt = broadcastEvent(st1, tail(pr));
      trySendReply(replyTo, ObsAck(ref, true));
      return nextSt;
    }
  }

  /** Handle ObsMetric: update message count and latency sample for target actor and global counter. */
  // local
  /** @caps (!io !actors !try) */
  function handleMetric(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, target: ObsTargetPid, msgDelta: bigint, latencyUs: bigint): ObsState {
    const p2id = obsstatePidToId(st);
    if ((!p2id.has(target))) {
      trySendReply(replyTo, ObsAck(ref, null));
      return st;
    } else {
      const id = p2id.get(target);
      const procs0 = obsstateProcs(st);
      if ((!procs0.has(id))) {
        trySendReply(replyTo, ObsAck(ref, null));
        return st;
      } else {
        const p = procs0.get(id);
        const delta = ((msgDelta < 0n) ? 0n : msgDelta);
        const lat = ((latencyUs < 0n) ? 0n : latencyUs);
        const p2 = makeObsprocess(
          obsprocessId(p),
          obsprocessPid(p),
          obsprocessName(p),
          obsprocessStatus(p),
          obsprocessRole(p),
          obsprocessTags(p),
          al_wrap((obsprocessMsgCount(p) + delta)),
          ((lat > 0n) ? lat : obsprocessLatencyUs(p)),
          obsprocessRegisteredMs(p),
          obsprocessExitedMs(p),
          obsprocessExitReason(p)
        );
        const nextSt = obsstateWithTotalMessages(
          obsstateWithProcs(st, mapPut(procs0, id, p2)),
          al_wrap((obsstateTotalMessages(st) + delta))
        );
        trySendReply(replyTo, ObsAck(ref, true));
        return nextSt;
      }
    }
  }

  /** Handle ObsRecordEvent: append a custom trace or latency event to the bounded ring buffer. */
  // local
  /** @caps (!io !actors !try) */
  function handleRecordEvent(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, kind: string, pidId: bigint, name: string, detail: string, latencyUs: bigint): ObsState {
    const nowMs = elapsedMs(obsstateStartNs(st));
    const pr = ringPush(obsstateRing(st), nowMs, kind, pidId, name, detail, latencyUs);
    const nextSt = broadcastEvent(obsstateWithRing(st, head(pr)), tail(pr));
    trySendReply(replyTo, ObsIdReply(ref, obseventSeq(tail(pr))));
    return nextSt;
  }

  /** Handle ObsRegSup: register or update a supervisor node, deduplicate watches, preserve dead status on re-reg. */
  // local
  /** @caps (!io !actors !try) */
  function handleRegSup(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, supPid: ObsTargetPid, name: string, strategy: string, parentId: bigint, children: readonly bigint[], restarts: bigint, health: string): ObsState {
    const nowMs = elapsedMs(obsstateStartNs(st));
    const sp2id = obsstateSupPidToId(st);
    const sups0 = obsstateSups(st);
    const existing = al_bool(sp2id.has(supPid));
    const sid = (al_truthy(existing) ? sp2id.get(supPid) : obsstateNextSupId(st));
    const nextSid = (al_truthy(existing) ? obsstateNextSupId(st) : al_wrap((sid + 1n)));
    const oldSn = ((al_truthy(existing) && sups0.has(sid)) ? sups0.get(sid) : null);
    const wasDead = (al_bool((!(oldSn === null))) && al_equal(obssupnodeHealth(oldSn), "dead"));
    const node = makeObssupnode(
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
        ? obsstateMonitored(st)
        : ensureMonitored(obsstateMonitored(st), supPid, obsstateMyNode(st))
    );
    const pr = ringPush(obsstateRing(st), nowMs, "supervisor", sid, name, strategy, 0n);
    const st1 = makeObsstate(
      obsstateStartNs(st),
      obsstateOpts(st),
      obsstateHttpPort(st),
      obsstateMyNode(st),
      obsstateNextId(st),
      nextSid,
      obsstateProcs(st),
      obsstatePidToId(st),
      mon1,
      obsstateDeadHead(st),
      obsstateDeadTail(st),
      obsstateDeadCount(st),
      obsstateDeadQLen(st),
      obsstateMaxDead(st),
      mapPut(sups0, sid, node),
      mapPut(sp2id, supPid, sid),
      obsstateSupDeadHead(st),
      obsstateSupDeadTail(st),
      obsstateSupDeadCount(st),
      obsstateSupDeadQLen(st),
      obsstateMaxDeadSups(st),
      head(pr),
      obsstateTotalMessages(st),
      obsstateCrashes(st),
      obsstateWsSubs(st)
    );
    const nextSt = broadcastEvent(st1, tail(pr));
    trySendReply(replyTo, ObsIdReply(ref, sid));
    return nextSt;
  }

  /** Handle ObsUnregSup: remove a supervisor node, compact dead-sup queue, and release runtime watch if unused. */
  // local
  /** @caps (!io !actors !try) */
  function handleUnregSup(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, supPid: ObsTargetPid): ObsState {
    const sp2id = obsstateSupPidToId(st);
    if ((!sp2id.has(supPid))) {
      trySendReply(replyTo, ObsAck(ref, null));
      return st;
    } else {
      const nowMs = elapsedMs(obsstateStartNs(st));
      const sid = sp2id.get(supPid);
      const sups0 = obsstateSups(st);
      const hasSn = al_bool(sups0.has(sid));
      const oldSn = (al_truthy(hasSn) ? sups0.get(sid) : null);
      const sname = ((oldSn === null) ? "" : obssupnodeName(oldSn));
      const wasDead = (al_bool((!(oldSn === null))) && al_equal(obssupnodeHealth(oldSn), "dead"));
      const sdc1 = (
        (al_truthy(wasDead) && (obsstateSupDeadCount(st) > 0n))
          ? al_wrap((obsstateSupDeadCount(st) - 1n))
          : obsstateSupDeadCount(st)
      );
      const sups1 = (al_truthy(hasSn) ? mapDel(sups0, sid) : sups0);
      const sp2id1 = mapDel(sp2id, supPid);
      const sdq = compactDeadSupQueue(sups1, sp2id1, obsstateSupDeadHead(st), obsstateSupDeadTail(st), sdc1, obsstateSupDeadQLen(st), obsstateMaxDeadSups(st));
      const stillTracked = (
        al_bool(obsstatePidToId(st).has(supPid)) ||
        al_bool(obsstateWsSubs(st).has(asWsSubKey(supPid)))
      );
      const mon1 = (al_truthy(stillTracked) ? obsstateMonitored(st) : unwatchTarget(obsstateMonitored(st), supPid));
      const pr = ringPush(obsstateRing(st), nowMs, "unregister-supervisor", sid, sname, "unregistered", 0n);
      const st1 = makeObsstate(
        obsstateStartNs(st),
        obsstateOpts(st),
        obsstateHttpPort(st),
        obsstateMyNode(st),
        obsstateNextId(st),
        obsstateNextSupId(st),
        obsstateProcs(st),
        obsstatePidToId(st),
        mon1,
        obsstateDeadHead(st),
        obsstateDeadTail(st),
        obsstateDeadCount(st),
        obsstateDeadQLen(st),
        obsstateMaxDead(st),
        supdeadqueueSups(sdq),
        supdeadqueueSp2id(sdq),
        supdeadqueueHead(sdq),
        supdeadqueueTail(sdq),
        supdeadqueueCount(sdq),
        supdeadqueueQLen(sdq),
        obsstateMaxDeadSups(st),
        head(pr),
        obsstateTotalMessages(st),
        obsstateCrashes(st),
        obsstateWsSubs(st)
      );
      const nextSt = broadcastEvent(st1, tail(pr));
      trySendReply(replyTo, ObsAck(ref, true));
      return nextSt;
    }
  }

  /** Handle ObsRecordRestart: increment supervisor restart counter and append a restart event. */
  // local
  /** @caps (!io !actors !try) */
  function handleRecordRestart(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, supId: bigint, detail: string): ObsState {
    const sups0 = obsstateSups(st);
    if ((!sups0.has(supId))) {
      trySendReply(replyTo, ObsAck(ref, null));
      return st;
    } else {
      const nowMs = elapsedMs(obsstateStartNs(st));
      const sn = sups0.get(supId);
      const sn2 = obssupnodeWithRestarts(sn, al_wrap((obssupnodeRestarts(sn) + 1n)));
      const pr = ringPush(obsstateRing(st), nowMs, "restart", supId, obssupnodeName(sn), detail, 0n);
      const st1 = obsstateWithRing(obsstateWithSups(st, mapPut(sups0, supId, sn2)), head(pr));
      const nextSt = broadcastEvent(st1, tail(pr));
      trySendReply(replyTo, ObsAck(ref, true));
      return nextSt;
    }
  }

  /** Handle ObsKillById: enforce allow-kill, Origin match, and forbid killing main/remote/engine PIDs. */
  // local
  /** @caps (!io !actors !try) */
  function handleKillById(st: ObsState, replyTo: Pid<ObsReply>, ref: bigint, id: bigint, origin: string): ObsState {
    if ((!al_truthy(obsoptsAllowKill(obsstateOpts(st))))) {
      trySendReply(replyTo, ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"kill_disabled\"}"));
      return st;
    } else if ((!(al_truthy(allowedOriginP(origin, obsstateHttpPort(st)))))) {
      trySendReply(replyTo, ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"forbidden_origin\"}"));
      return st;
    } else if ((!obsstateProcs(st).has(id))) {
      trySendReply(replyTo, ObsKillReply(ref, 404n, "{\"ok\":false,\"error\":\"not_found\"}"));
      return st;
    } else {
      const p = obsstateProcs(st).get(id);
      const target = obsprocessPid(p);
      const parts = parsePidParts(target);
      const dstNode = head(parts);
      const dstLocal = tail(parts);
      const myNode = obsstateMyNode(st);
      if ((!(al_eq(obsprocessStatus(p), sym("alive"))))) {
        trySendReply(replyTo, ObsKillReply(ref, 409n, "{\"ok\":false,\"error\":\"already_dead\"}"));
        return st;
      } else if (((dstNode > 0n) && (!(dstNode === myNode)))) {
        trySendReply(replyTo, ObsKillReply(ref, 400n, "{\"ok\":false,\"error\":\"cannot_kill_remote\"}"));
        return st;
      } else if ((dstLocal === 1n)) {
        trySendReply(replyTo, ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"cannot_kill_main\"}"));
        return st;
      } else if (al_equal(target, asTargetPid(self()))) {
        trySendReply(replyTo, ObsKillReply(ref, 403n, "{\"ok\":false,\"error\":\"cannot_kill_observer\"}"));
        return st;
      } else {
        const nowMs = elapsedMs(obsstateStartNs(st));
        const _k = sup.exitActor(target, sym("kill"));
        const pr = ringPush(obsstateRing(st), nowMs, "kill", id, obsprocessName(p), "api_kill", 0n);
        const nextSt = broadcastEvent(obsstateWithRing(st, head(pr)), tail(pr));
        trySendReply(replyTo, ObsKillReply(
          ref,
          200n,
          ("{\"ok\":true,\"killed_id\":" + al_str(id) + ",\"name\":" + jsonStr(obsprocessName(p)) + "}")
        ));
        return nextSt;
      }
    }
  }

  /** Main tail-recursive observer engine actor loop using recv-match TCO for O(1) stack. */
  // local
  /** @caps (!io !actors !try) */
  function obsEngineLoop(st: ObsState): string {
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      if ((al_truthy(pidp(p)) && symbolp(reason))) {
        return obsEngineLoop(handleDownNotice(st, p, reason));
      } else {
        return obsEngineLoop(st);
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      if ((al_truthy(pidp(p)) && symbolp(reason))) {
        return obsEngineLoop(handleDownNotice(st, p, reason));
      } else {
        return obsEngineLoop(st);
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym(":down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (isPair(tail(tail(tail(__xar_msg)))) && true && (tail(tail(tail(tail(__xar_msg)))) === null)))))) {
      const _ref = head(tail(__xar_msg));
      const p = head(tail(tail(__xar_msg)));
      const reason = head(tail(tail(tail(__xar_msg))));
      if ((al_truthy(pidp(p)) && symbolp(reason))) {
        return obsEngineLoop(handleDownNotice(st, p, reason));
      } else {
        return obsEngineLoop(st);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsSetHttpPort")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const port = __xar_msg.port;
      trySendReply(replyTo, ObsAck(ref, true));
      return obsEngineLoop(obsstateWithHttpPort(st, port));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetHttpPort")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsIdReply(ref, obsstateHttpPort(st)));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsReg")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const target = __xar_msg.target;
      const name = __xar_msg.name;
      const role = __xar_msg.role;
      const tags = __xar_msg.tags;
      return obsEngineLoop(handleReg(st, replyTo, ref, target, name, role, tags));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsUnreg")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const target = __xar_msg.target;
      return obsEngineLoop(handleUnreg(st, replyTo, ref, target));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsMetric")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const target = __xar_msg.target;
      const msgDelta = __xar_msg.msgDelta;
      const latencyUs = __xar_msg.latencyUs;
      return obsEngineLoop(handleMetric(st, replyTo, ref, target, msgDelta, latencyUs));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsRecordEvent")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const kind = __xar_msg.kind;
      const pidId = __xar_msg.pidId;
      const name = __xar_msg.name;
      const detail = __xar_msg.detail;
      const latencyUs = __xar_msg.latencyUs;
      return obsEngineLoop(handleRecordEvent(st, replyTo, ref, kind, pidId, name, detail, latencyUs));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetProcesses")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsProcessesReply(ref, stateProcesses(st)));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetProcessInfo")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const target = __xar_msg.target;
      {
        const p2id = obsstatePidToId(st);
        if (p2id.has(target)) {
          const id = p2id.get(target);
          trySendReply(replyTo, ObsProcInfoReply(ref, (obsstateProcs(st).has(id) ? obsstateProcs(st).get(id) : null)));
        } else {
          trySendReply(replyTo, ObsProcInfoReply(ref, null));
        }
      }
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetSummary")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      {
        const nowMs = elapsedMs(obsstateStartNs(st));
        trySendReply(replyTo, ObsSummaryReply(ref, computeSummary(st, nowMs)));
      }
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetInternals")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsInternalsReply(
        ref,
        makeObsinternals(
          obsstateDeadQLen(st),
          obsstateSupDeadCount(st),
          obsstateSupDeadQLen(st),
          al_len(obsstateMonitored(st))
        )
      ));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsRegSup")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const supPid = __xar_msg.supPid;
      const name = __xar_msg.name;
      const strategy = __xar_msg.strategy;
      const parentId = __xar_msg.parentId;
      const children = __xar_msg.children;
      const restarts = __xar_msg.restarts;
      const health = __xar_msg.health;
      return obsEngineLoop(handleRegSup(st, replyTo, ref, supPid, name, strategy, parentId, children, restarts, health));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsUnregSup")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const supPid = __xar_msg.supPid;
      return obsEngineLoop(handleUnregSup(st, replyTo, ref, supPid));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsRecordRestart")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const supId = __xar_msg.supId;
      const detail = __xar_msg.detail;
      return obsEngineLoop(handleRecordRestart(st, replyTo, ref, supId, detail));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetTree")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsTreeReply(ref, stateSupervisors(st)));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetEvents")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsEventsReply(ref, ringToList(obsstateRing(st))));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetSnapshotJson")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      {
        const nowMs = elapsedMs(obsstateStartNs(st));
        trySendReply(replyTo, ObsJsonReply(ref, snapshotToJson(st, nowMs)));
      }
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetSummaryJson")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      {
        const nowMs = elapsedMs(obsstateStartNs(st));
        const opts = obsstateOpts(st);
        trySendReply(replyTo, ObsJsonReply(
          ref,
          summaryToJson(computeSummary(st, nowMs), obsoptsNodeName(opts), obsoptsAllowKill(opts))
        ));
      }
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetProcessesJson")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      {
        const nowMs = elapsedMs(obsstateStartNs(st));
        trySendReply(replyTo, ObsJsonReply(ref, processesToJsonLoop(stateProcesses(st), nowMs, null)));
      }
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetTreeJson")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsJsonReply(ref, treeToJson(st)));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsGetEventsJson")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      trySendReply(replyTo, ObsJsonReply(ref, eventsToJsonLoop(ringToList(obsstateRing(st)), null)));
      return obsEngineLoop(st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsKillById")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const id = __xar_msg.id;
      const origin = __xar_msg.origin;
      return obsEngineLoop(handleKillById(st, replyTo, ref, id, origin));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsWsAttach")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      const sub = __xar_msg.sub;
      const subs0 = obsstateWsSubs(st);
      const already = al_bool(subs0.has(sub));
      const mon1 = (
        al_truthy(already)
          ? obsstateMonitored(st)
          : ensureMonitored(obsstateMonitored(st), asTargetPid(sub), obsstateMyNode(st))
      );
      const subs1 = (al_truthy(already) ? subs0 : mapPut(subs0, sub, 0n));
      const nextSt = obsstateWithMonitored(obsstateWithWsSubs(st, subs1), mon1);
      trySendReply(replyTo, ObsAck(ref, true));
      return obsEngineLoop(nextSt);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsWsAck")) {
      const sub = __xar_msg.sub;
      const subs0 = obsstateWsSubs(st);
      if (subs0.has(sub)) {
        const n = subs0.get(sub);
        return obsEngineLoop(obsstateWithWsSubs(st, mapPut(subs0, sub, ((n > 0n) ? al_wrap((n - 1n)) : 0n))));
      } else {
        return obsEngineLoop(st);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsWsDetach")) {
      const sub = __xar_msg.sub;
      const subs0 = obsstateWsSubs(st);
      const subs1 = (subs0.has(sub) ? mapDel(subs0, sub) : subs0);
      const st1 = obsstateWithWsSubs(st, subs1);
      const tpid = asTargetPid(sub);
      const mon1 = (
        al_truthy(targetStillTrackedP(st1, tpid))
          ? obsstateMonitored(st1)
          : unwatchTarget(obsstateMonitored(st1), tpid)
      );
      return obsEngineLoop(obsstateWithMonitored(st1, mon1));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "ObsShutdown")) {
      const replyTo = __xar_msg.replyTo;
      const ref = __xar_msg.ref;
      wsStopAllLoop(mapKeys(obsstateWsSubs(st)));
      unwatchAllLoop(mapKeys(obsstateMonitored(st)), obsstateMonitored(st));
      trySendReply(replyTo, ObsAck(ref, true));
      return sym("shutdown");
    }
    return null;
  }

  /** Supervised entry point for the observer engine actor; traps exits for link/unlink cleanup and signals ready. */
  // local
  /** @caps (!io !actors !try) */
  function obsEngineEntry(starter: Pid<ObsReadyMsg>, startNs: bigint, opts: ObsOpts): string {
    const _trap = sup.trapExit(true);
    const parts = parsePidParts(asTargetPid(self()));
    const myNode = ((head(parts) >= 0n) ? head(parts) : 0n);
    send(starter, ObsEngineReady(self()));
    return obsEngineLoop(makeObsstate(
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
      makeEmptyRing(obsoptsEventCap(opts)),
      0n,
      0n,
      new Map()
    ));
  }

  /** Generate a fresh positive 61-bit fixnum correlation reference for an engine RPC. */
  // local
  /** @caps !io */
  function nextRpcRef(): bigint {
    const ns = al_mod(sysTimeNs(), 1000000000000000n);
    return al_wrap((1n + ((ns < 0n) ? al_wrap((0n - ns)) : ns)));
  }

  /** Await the ObsReply matching correlation ref within timeout-ms, returning nil on timeout. */
  // local
  /** @caps !actors */
  function awaitObsReplyOpt(ref: bigint, timeoutMs: bigint): ObsReply | null {
    const __xar_msg = recvTimeout(timeoutMs); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsAck")) {
        const r = __xar_m.ref;
        const ok = __xar_m.ok;
        if ((r === ref)) {
          return ObsAck(r, ok);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsIdReply")) {
        const r = __xar_m.ref;
        const id = __xar_m.id;
        if ((r === ref)) {
          return ObsIdReply(r, id);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsProcessesReply")) {
        const r = __xar_m.ref;
        const ps = __xar_m.procs;
        if ((r === ref)) {
          return ObsProcessesReply(r, ps);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsProcInfoReply")) {
        const r = __xar_m.ref;
        const p = __xar_m.proc;
        if ((r === ref)) {
          return ObsProcInfoReply(r, p);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsSummaryReply")) {
        const r = __xar_m.ref;
        const s = __xar_m.summary;
        if ((r === ref)) {
          return ObsSummaryReply(r, s);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsInternalsReply")) {
        const r = __xar_m.ref;
        const iv = __xar_m.internals;
        if ((r === ref)) {
          return ObsInternalsReply(r, iv);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsTreeReply")) {
        const r = __xar_m.ref;
        const ns = __xar_m.nodes;
        if ((r === ref)) {
          return ObsTreeReply(r, ns);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsEventsReply")) {
        const r = __xar_m.ref;
        const evs = __xar_m.events;
        if ((r === ref)) {
          return ObsEventsReply(r, evs);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsJsonReply")) {
        const r = __xar_m.ref;
        const j = __xar_m.json;
        if ((r === ref)) {
          return ObsJsonReply(r, j);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsKillReply")) {
        const r = __xar_m.ref;
        const st = __xar_m.status;
        const j = __xar_m.json;
        if ((r === ref)) {
          return ObsKillReply(r, st, j);
        }
      }
      return null;
    }
  }

  /** Await the ObsReply matching correlation ref with a 5s safety timeout, raising on timeout. */
  // local
  /** @caps !actors */
  function awaitObsReply(ref: bigint): ObsReply {
    const rep = awaitObsReplyOpt(ref, 5000n);
    if ((rep === null)) {
      throw new Error("acr_observer: engine rpc timeout");
    } else {
      return rep;
    }
  }

  /** Fetch a JSON string reply from engine with correlated ref, returning nil if engine is unavailable. */
  // local
  /** @caps (!actors !try) */
  function rpcJsonOpt(engine: Pid<ObsCmd>, ref: bigint, cmd: ObsCmd, timeoutMs: bigint): string | null {
    if ((!(al_truthy(trySendEngine(engine, cmd))))) {
      return null;
    } else {
      const rep = awaitObsReplyOpt(ref, timeoutMs);
      if ((rep === null)) {
        return null;
      } else {
        const __xar_m = rep;
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsJsonReply")) {
          const j = __xar_m.json;
          return j;
        }
        return null;
      }
    }
  }

  /** Render the self-contained HTML+CSS+JS Erlang :observer-style dashboard with XSS-safe node name. */
  // local
  function renderDashboardHtml(opts: ObsOpts, wsPort: bigint, killToken: string): string {
    const safeNode = obsHtmlEscape(obsoptsNodeName(opts));
    const killFlag = (al_truthy(obsoptsAllowKill(opts)) ? "true" : "false");
    const jsToken = jsonStr((al_truthy(obsoptsAllowKill(opts)) ? killToken : ""));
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
  function httpJsonResp<W>(status: bigint, body: string): ReadonlyMap<string, W> {
    return http.acrHttpResponse(
      status,
      new Map([["content-type", "application/json; charset=utf-8"], ["cache-control", "no-store"]]),
      body
    );
  }

  /** Build an HTML HTTP response map with XSS-safe headers. */
  // local
  function httpHtmlResp<W>(status: bigint, body: string): ReadonlyMap<string, W> {
    return http.acrHttpResponse(
      status,
      new Map([["content-type", "text/html; charset=utf-8"], ["cache-control", "no-store"]]),
      body
    );
  }

  /** Extract string field k from an HTTP request map with "" fallback. */
  // local
  function reqStr<V>(req0: ReadonlyMap<string, V>, k: string): string {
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
  function reqHeader<V>(req0: ReadonlyMap<string, V>, hname: string): string {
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
  /** @caps (!actors !try) */
  function httpJsonRpcResp<W>(engine: Pid<ObsCmd>, ref: bigint, cmd: ObsCmd): ReadonlyMap<string, W> {
    const body = rpcJsonOpt(engine, ref, cmd, 1500n);
    if ((body === null)) {
      return httpJsonResp(503n, "{\"ok\":false,\"error\":\"engine_unavailable\"}");
    } else {
      return httpJsonResp(200n, body);
    }
  }

  /** Handle POST /api/kill?pid=<id> enforcing allow-kill, Origin check, constant-time token, and safe PID parsing. */
  // local
  /** @caps (!io !actors !try) */
  function handleHttpKill<W>(engine: Pid<ObsCmd>, opts: ObsOpts, killToken: string, query: string, origin: string, reqTok: string): ReadonlyMap<string, W> {
    if ((!al_truthy(obsoptsAllowKill(opts)))) {
      return httpJsonResp(403n, "{\"ok\":false,\"error\":\"kill_disabled\"}");
    } else if ((!al_truthy(originLoopbackSyntaxP(origin)))) {
      return httpJsonResp(403n, "{\"ok\":false,\"error\":\"forbidden_origin\"}");
    } else if ((!(al_truthy(constTimeEqP(reqTok, killToken))))) {
      return httpJsonResp(403n, "{\"ok\":false,\"error\":\"invalid_token\"}");
    } else {
      const __xar_m = parseUniqueQueryParam(query, "pid");
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QpMissing")) {
        return httpJsonResp(400n, "{\"ok\":false,\"error\":\"missing_pid\"}");
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QpDuplicate")) {
        return httpJsonResp(400n, "{\"ok\":false,\"error\":\"duplicate_pid\"}");
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "QpFound")) {
        const rawId = __xar_m.val;
        const id = parsePosI64(rawId);
        if ((id <= 0n)) {
          return httpJsonResp(400n, "{\"ok\":false,\"error\":\"invalid_pid\"}");
        } else {
          const ref = nextRpcRef();
          if ((!(al_truthy(trySendEngine(engine, ObsKillById(self(), ref, id, origin)))))) {
            return httpJsonResp(503n, "{\"ok\":false,\"error\":\"engine_unavailable\"}");
          } else {
            const rep = awaitObsReplyOpt(ref, 1500n);
            if ((rep === null)) {
              return httpJsonResp(503n, "{\"ok\":false,\"error\":\"engine_unavailable\"}");
            } else {
              const __xar_m_2 = rep;
              if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "ObsKillReply")) {
                const st = __xar_m_2.status;
                const body = __xar_m_2.json;
                return httpJsonResp(st, body);
              }
              return httpJsonResp(500n, "{\"ok\":false,\"error\":\"internal_error\"}");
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
  /** @caps (!io !actors !try) */
  function obsHttpDispatch<V, W>(engine: Pid<ObsCmd>, opts: ObsOpts, killToken: string, htmlBody: string, req: ReadonlyMap<string, V>): ReadonlyMap<string, W> {
    const method = reqStr(req, sym(":method"));
    const path = reqStr(req, sym(":path"));
    const query = reqStr(req, sym(":query"));
    if ((al_equal(method, "GET") && al_equal(path, "/"))) {
      return httpHtmlResp(200n, htmlBody);
    } else if ((al_equal(method, "GET") && al_equal(path, "/api/summary"))) {
      const ref = nextRpcRef();
      return httpJsonRpcResp(engine, ref, ObsGetSummaryJson(self(), ref));
    } else if ((al_equal(method, "GET") && al_equal(path, "/api/processes"))) {
      const ref = nextRpcRef();
      return httpJsonRpcResp(engine, ref, ObsGetProcessesJson(self(), ref));
    } else if ((al_equal(method, "GET") && al_equal(path, "/api/tree"))) {
      const ref = nextRpcRef();
      return httpJsonRpcResp(engine, ref, ObsGetTreeJson(self(), ref));
    } else if ((al_equal(method, "GET") && al_equal(path, "/api/events"))) {
      const ref = nextRpcRef();
      return httpJsonRpcResp(engine, ref, ObsGetEventsJson(self(), ref));
    } else if ((al_equal(method, "POST") && al_equal(path, "/api/kill"))) {
      return handleHttpKill(engine, opts, killToken, query, reqHeader(req, "origin"), reqHeader(req, "x-observer-token"));
    } else {
      return httpJsonResp(404n, "{\"error\":\"not_found\"}");
    }
  }

  /** Dedicated per-client WebSocket pusher actor receiving WsPushJson frames and acking backpressure. */
  // local
  /** @caps (!io !fs-ro !actors !try) */
  function wsPusherLoop(conn: ws.Wsconn, engine: Pid<ObsCmd>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsPushJson")) {
      const payload = __xar_msg.payload;
      if (al_truthy(ws.acrWsSendText(conn, payload))) {
        trySendEngine(engine, ObsWsAck(self()));
        return wsPusherLoop(conn, engine);
      } else {
        return sym("closed");
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsSubStop")) {
      return sym("stopped");
    }
    return null;
  }

  /** Handle one decoded incoming WebSocket message from a client, returning t to continue reading. */
  // local
  /** @caps (!io !fs-ro !actors !try) */
  function wsHandleIncoming(conn: ws.Wsconn, engine: Pid<ObsCmd>, msg: ws.Wsmessage): boolean {
    const k = ws.wsmessageKind(msg);
    if ((al_eq(k, sym("close")) || al_eq(k, sym("error")))) {
      return null;
    } else if (al_eq(k, sym("text"))) {
      if ((al_equal(ws.wsmessageData(msg), "snapshot") || al_equal(ws.wsmessageData(msg), "refresh"))) {
        const ref = nextRpcRef();
        const snap = rpcJsonOpt(engine, ref, ObsGetSnapshotJson(self(), ref), 1500n);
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
  /** @caps (!io !fs-ro !actors !try) */
  function wsRecvLoop(conn: ws.Wsconn, engine: Pid<ObsCmd>, pusher: Pid<WsSubCmd>): string {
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
        if (al_truthy(wsHandleIncoming(conn, engine, msg))) {
          return wsRecvLoop(conn, engine, pusher);
        } else {
          return sym("done");
        }
      } else {
        const t0 = sysTimeNs();
        const probe = ws.acrWsRecvTimeout(conn, 60n);
        const dtMs = al_div((sysTimeNs() - t0), 1000000n);
        if ((!(probe === null))) {
          if (al_truthy(wsHandleIncoming(conn, engine, probe))) {
            return wsRecvLoop(conn, engine, pusher);
          } else {
            return sym("done");
          }
        } else if ((dtMs < 25n)) {
          return sym("eof");
        } else {
          return wsRecvLoop(conn, engine, pusher);
        }
      }
    }
  }

  /** Query the observer engine for its bound HTTP port, returning -1 if the engine is unavailable. */
  // local
  /** @caps (!io !actors !try) */
  function queryEngineHttpPort(engine: Pid<ObsCmd>): bigint {
    const ref = nextRpcRef();
    if ((!(al_truthy(trySendEngine(engine, ObsGetHttpPort(self(), ref)))))) {
      return -1n;
    } else {
      const rep = awaitObsReplyOpt(ref, 1500n);
      if ((rep === null)) {
        return -1n;
      } else {
        const __xar_m = rep;
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsIdReply")) {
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
  /** @caps (!io !fs-ro !actors !try) */
  function obsWsDispatch(engine: Pid<ObsCmd>, conn: ws.Wsconn): string {
    const path = ws.wsconnPath(conn);
    const origin = al_map_get_or(ws.wsconnHeaders(conn), "origin", "");
    const httpPort = queryEngineHttpPort(engine);
    if ((httpPort < 0n)) {
      ws.acrWsClose(conn, 1011n, "engine unavailable");
      return sym("unavailable");
    } else if (((!(al_equal(path, "/ws"))) || (!(al_truthy(allowedOriginP(origin, httpPort)))))) {
      ws.acrWsClose(conn, 1008n, "forbidden origin or path");
      return sym("forbidden");
    } else {
      const pusher = spawn(
        (() => {
          return wsPusherLoop(conn, engine);
        }),
        null
      );
      const _mon = monitor(pusher);
      const aref = nextRpcRef();
      if ((al_truthy(trySendEngine(engine, ObsWsAttach(self(), aref, pusher))) &&
        (!(awaitObsReplyOpt(aref, 1500n) === null)))) {
        const sref = nextRpcRef();
        const snap = rpcJsonOpt(engine, sref, ObsGetSnapshotJson(self(), sref), 1500n);
        if (((!(snap === null)) && al_truthy(ws.acrWsSendText(conn, snap)))) {
          wsRecvLoop(conn, engine, pusher);
        }
      }
      trySendEngine(engine, ObsWsDetach(pusher));
      trySendWs(pusher, WsSubStop());
      ws.acrWsClose(conn, 1000n, "bye");
      return sym("ok");
    }
  }

  /** Return default observer options: 256-event ring buffer, kill disabled (fail-closed), WS enabled. */
  export function observerDefaultOpts(): ObsOpts {
    return makeObsopts(256n, null, "alien-acr", true, 5000n);
  }

  /** Return the bound HTTP TCP port of a running observer. */
  export function observerPort(o: Observer): bigint {
    return observerHttpPort(o);
  }

  /** Return the bound WebSocket TCP port of a running observer (0 if WebSocket stream is disabled). */
  export function observerWsPort(o: Observer): bigint {
    return observerWsPortRaw(o);
  }

  /** Internal accessor helper avoiding name clash with exported observer-ws-port. */
  // local
  function observerWsPortRaw(o: Observer): bigint {
    const __xar_m = o;
    if (isStruct(__xar_m, "Observer")) {
      const wp = __xar_m.wsPort;
      return wp;
    }
    return null;
  }

  /** Return the active X-Observer-Token secret (empty string when allow-kill is disabled). */
  export function observerKillToken(o: Observer): string {
    const __xar_m = o;
    if (isStruct(__xar_m, "Observer")) {
      const tok = __xar_m.killToken;
      return tok;
    }
    return null;
  }

  /** Return the typed actor handle of the observer engine. */
  export function observerPid(o: Observer): Pid<ObsCmd> {
    return observerEngine(o);
  }

  /** Start a supervised observer with explicit kill-token; fails closed on invalid port or empty token when allow-kill is t. */
  /** @caps (!io !fs-ro !actors !try) */
  export function observerStartOptsWithToken(port: bigint, opts: ObsOpts, killToken: string): Observer | null {
    if (((port < 0n) || (port > 65535n))) {
      return null;
    } else if ((al_truthy(obsoptsAllowKill(opts)) && (al_len(killToken) <= 0n))) {
      return null;
    } else {
      const activeToken = (al_truthy(obsoptsAllowKill(opts)) ? killToken : "");
      const startNs = sysTimeNs();
      const me = self();
      const specs = [
        sup.acrChildSpec(
          sym("obs-engine"),
          ((): string => {
            return obsEngineEntry(me, startNs, opts);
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
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsEngineReady")) {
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
          al_truthy(obsoptsWsEnabled(opts))
            ? ws.acrWsServeOpts(
              0n,
              ((conn: ws.Wsconn): string => {
                return obsWsDispatch(eng, conn);
              }),
              ws.acrWsDefaultOpts()
            )
            : null
        );
        const wport = ((wsSrv === null) ? 0n : ws.acrWsPort(wsSrv));
        const htmlBody = renderDashboardHtml(opts, wport, activeToken);
        const httpSrv = http.acrHttpStart(
          port,
          ((req) => {
            return obsHttpDispatch(eng, opts, activeToken, htmlBody, req);
          }),
          new Map([[sym(":read-timeout-ms"), obsoptsReadTimeoutMs(opts)]])
        );
        if ((httpSrv === null)) {
          const sref = nextRpcRef();
          if ((wsSrv === null)) {
            null;
          } else {
            ws.acrWsStop(wsSrv);
          }
          trySendEngine(eng, ObsShutdown(me, sref));
          awaitObsReplyOpt(sref, 1500n);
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
          const pref = nextRpcRef();
          send(eng, ObsSetHttpPort(me, pref, boundPort));
          awaitObsReplyOpt(pref, 2000n);
          return makeObserver(eng, engSup, boundPort, wport, httpSrv, wsSrv, opts, activeToken);
        }
      }
    }
  }

  /** Start a supervised observer on port (0 = ephemeral), auto-generating a CSPRNG kill-token when allow-kill is t. */
  /** @caps (!io !fs-ro !actors !try) */
  export function observerStartOpts(port: bigint, opts: ObsOpts): Observer | null {
    if (((port < 0n) || (port > 65535n))) {
      return null;
    } else {
      const tok = (al_truthy(obsoptsAllowKill(opts)) ? generateKillToken() : "");
      return observerStartOptsWithToken(port, opts, tok);
    }
  }

  /** Start a supervised observer on port (0 for ephemeral) with default fail-closed options. */
  /** @caps (!io !fs-ro !actors !try) */
  export function observerStart(port: bigint): Observer | null {
    return observerStartOpts(port, observerDefaultOpts());
  }

  /** Cleanly stop the observer HTTP server, WebSocket server, engine actor, and engine supervisor. */
  /** @caps (!io !actors !try) */
  export function observerStop(o: Observer): boolean {
    const me = self();
    const wsSrv = observerWsSrv(o);
    const engSup = observerEngineSup(o);
    const hs = ((0n === 1n) ? sym("hs") : observerHttpSrv(o));
    const sref = nextRpcRef();
    http.acrHttpStop(hs);
    if ((wsSrv === null)) {
      null;
    } else {
      ws.acrWsStop(wsSrv);
    }
    trySendEngine(observerEngine(o), ObsShutdown(me, sref));
    awaitObsReplyOpt(sref, 1500n);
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
  /** @caps (!io !actors) */
  export function observerRegister<M>(o: Observer, target: Pid<M>, name: string, role: string, tags: readonly string[]): bigint {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsReg(self(), ref, asTargetPid(target), name, role, tags));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsIdReply")) {
      const id = __xar_m.id;
      return id;
    }
    return 0n;
  }

  /** Remove actor target from the observer registry and log an unregister event. */
  /** @caps (!io !actors) */
  export function observerUnregister<M>(o: Observer, target: Pid<M>): boolean {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsUnreg(self(), ref, asTargetPid(target)));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsAck")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }

  /** Record message count delta and optional latency sample (microseconds) for target actor. */
  /** @caps (!io !actors) */
  export function observerRecordMetric<M>(o: Observer, target: Pid<M>, msgDelta: bigint, latencyUs: bigint): boolean {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsMetric(self(), ref, asTargetPid(target), msgDelta, latencyUs));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsAck")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }

  /** Append a custom trace or latency event to the bounded ring buffer, returning its sequence number. */
  /** @caps (!io !actors) */
  export function observerRecordEvent(o: Observer, kind: string, pidId: bigint, name: string, detail: string, latencyUs: bigint): bigint {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsRecordEvent(self(), ref, kind, pidId, name, detail, latencyUs));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsIdReply")) {
      const seq = __xar_m.id;
      return seq;
    }
    return 0n;
  }

  /** Return all currently tracked process records ordered by registration ID. */
  /** @caps (!io !actors) */
  export function observerProcesses(o: Observer): readonly ObsProcess[] {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsGetProcesses(self(), ref));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsProcessesReply")) {
      const ps = __xar_m.procs;
      return ps;
    }
    return null;
  }

  /** Return the tracked ObsProcess record for target actor, or nil if not registered. */
  /** @caps (!io !actors) */
  export function observerProcessInfo<M>(o: Observer, target: Pid<M>): ObsProcess | null {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsGetProcessInfo(self(), ref, asTargetPid(target)));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsProcInfoReply")) {
      const p = __xar_m.proc;
      return p;
    }
    return null;
  }

  /** Return aggregate live/dead/crash/throughput/ring-buffer summary metrics. */
  /** @caps (!io !actors) */
  export function observerSummary(o: Observer): ObsSummary {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsGetSummary(self(), ref));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsSummaryReply")) {
      const s = __xar_m.summary;
      return s;
    }
    return makeObssummary(0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n);
  }

  /** Return internal dead-queue and monitor-table telemetry for verifying bounded memory invariants. */
  /** @caps (!io !actors) */
  export function observerInternals(o: Observer): ObsInternals {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsGetInternals(self(), ref));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsInternalsReply")) {
      const iv = __xar_m.internals;
      return iv;
    }
    return makeObsinternals(0n, 0n, 0n, 0n);
  }

  /**
   * Register or update a supervisor node in the topology tree and monitor its pid.
   * Returns the assigned supervisor ID.
   */
  /** @caps (!io !actors) */
  export function observerRegisterSupervisor<M>(o: Observer, supPid: Pid<M>, name: string, strategy: string, parentId: bigint, children: readonly bigint[], restarts: bigint, health: string): bigint {
    const ref = nextRpcRef();
    send(
      observerEngine(o),
      ObsRegSup(self(), ref, asTargetPid(supPid), name, strategy, parentId, children, restarts, health)
    );
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsIdReply")) {
      const sid = __xar_m.id;
      return sid;
    }
    return 0n;
  }

  /** Remove supervisor node sup-pid from the observer topology registry. */
  /** @caps (!io !actors) */
  export function observerUnregisterSupervisor<M>(o: Observer, supPid: Pid<M>): boolean {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsUnregSup(self(), ref, asTargetPid(supPid)));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsAck")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }

  /** Increment the restart counter of supervisor sup-id and record a restart event in the ring buffer. */
  /** @caps (!io !actors) */
  export function observerRecordRestart(o: Observer, supId: bigint, detail: string): boolean {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsRecordRestart(self(), ref, supId, detail));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsAck")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }

  /** Return all registered supervisor nodes ordered by supervisor ID. */
  /** @caps (!io !actors) */
  export function observerTree(o: Observer): readonly ObsSupNode[] {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsGetTree(self(), ref));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsTreeReply")) {
      const ns = __xar_m.nodes;
      return ns;
    }
    return null;
  }

  /** Return the latest retained events from the bounded ring buffer in chronological order. */
  /** @caps (!io !actors) */
  export function observerEvents(o: Observer): readonly ObsEvent[] {
    const ref = nextRpcRef();
    send(observerEngine(o), ObsGetEvents(self(), ref));
    const __xar_m = awaitObsReply(ref);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ObsEventsReply")) {
      const evs = __xar_m.events;
      return evs;
    }
    return null;
  }

}

