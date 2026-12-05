// [Alien pure view (ts) | 252 fns, 28 structs | 121 effectful]
// effects: spawn=12
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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

import * as net from "./acr_net";

import * as h2 from "./acr_h2";

import * as tls from "./acr_tls";

import * as pb from "./acr_proto";

import * as sup from "./acr_supervisor";

import * as result from "./result";

export namespace acr_grpc {
  // export: grpc-ok, grpc-cancelled, grpc-unknown, grpc-invalid-argument, grpc-deadline-exceeded, grpc-not-found, grpc-already-exists, grpc-permission-denied, grpc-resource-exhausted, grpc-failed-precondition, grpc-aborted, grpc-out-of-range, grpc-unimplemented, grpc-internal, grpc-unavailable, grpc-data-loss, grpc-unauthenticated, grpc-status-name, grpc-code, grpctlsctl, grpctlskeyupdate, grpctlslink, make-grpctlslink, grpctlslink-transport, grpctlslink-ctl, grpctlslink-cipher, grpctlslink-alpn, grpctlslink-peer-cert, grpcreply, make-grpcreply, grpcreply-payload, grpcreply-status, grpcreply-message, grpcreply-trailers, grpcstatus, make-grpcstatus, grpcstatus-status, grpcstatus-message, grpcstatus-trailers, grpcunaryfn, grpcstreamfn, grpcemitter, grpc-emit, grpcroutes, make-grpcroutes, grpcroutes-unary, grpcroutes-stream, grpcresponse, make-grpcresponse, grpcresponse-status, grpcresponse-message, grpcresponse-payload, grpcresponse-headers, grpcresponse-trailers, grpcstreamresponse, make-grpcstreamresponse, grpcstreamresponse-status, grpcstreamresponse-message, grpcstreamresponse-messages, grpcstreamresponse-headers, grpcstreamresponse-trailers, grpcserveropts, make-grpcserveropts, grpcserveropts-max-recv, grpcserveropts-max-send, grpcserveropts-max-streams, grpcserveropts-max-handler-ms, grpcserveropts-acceptors, grpcserveropts-handshake-ms, grpcserveropts-idle-ms, grpc-max-message, grpcclient, grpcclient-h2, grpcclient-transport, grpcclient-ctl, grpcclient-authority, grpcclient-cipher, grpcclient-alpn, grpcclient-peer-cert, grpcserver, grpcserver-port, grpc-reply-full, grpc-ok, grpc-error, grpc-status-ok, grpc-status-error, grpc-new-routes, grpc-route-unary, grpc-route-stream, grpc-default-server-opts, grpc-pct-encode, grpc-pct-decode, grpc-base64-encode, grpc-base64-decode, grpc-binary-metadata-values, grpc-parse-timeout, grpc-format-timeout, grpc-http-status-to-code, grpc-h2-tls-transport, grpc-h2-start-tls, grpc-h2-connect-tls, grpc-h2-tls-rekey, grpc-server-start, grpc-server-start-opts, grpc-server-start-tls, grpc-server-start-tls-opts, gsmsg, gsdispatchof, grpc-dispatch-unary, grpc-dispatch-stream, grpc-server-start-dispatch-opts, grpc-server-start-dispatch-tls-opts, grpc-server-port, grpc-server-stop, grpc-connect, grpc-connect-tls, grpc-call, grpc-call-stream, grpc-call-raw, grpc-rekey, grpc-close

  /** gRPC status 0: the call completed successfully. */
  export function grpcOk(): bigint {
    return 0n;
  }

  /** gRPC status 1: the call was cancelled (typically by the caller). */
  export function grpcCancelled(): bigint {
    return 1n;
  }

  /** gRPC status 2: unknown error (also used for unmapped HTTP statuses and crashed handlers). */
  export function grpcUnknown(): bigint {
    return 2n;
  }

  /** gRPC status 3: the client supplied an invalid argument. */
  export function grpcInvalidArgument(): bigint {
    return 3n;
  }

  /** gRPC status 4: the deadline expired before the call completed. */
  export function grpcDeadlineExceeded(): bigint {
    return 4n;
  }

  /** gRPC status 5: a requested entity was not found. */
  export function grpcNotFound(): bigint {
    return 5n;
  }

  /** gRPC status 6: the entity the client tried to create already exists. */
  export function grpcAlreadyExists(): bigint {
    return 6n;
  }

  /** gRPC status 7: the caller lacks permission for the operation. */
  export function grpcPermissionDenied(): bigint {
    return 7n;
  }

  /** gRPC status 8: a resource (such as the message size bound) was exhausted. */
  export function grpcResourceExhausted(): bigint {
    return 8n;
  }

  /** gRPC status 9: the system is not in a state required for the operation. */
  export function grpcFailedPrecondition(): bigint {
    return 9n;
  }

  /** gRPC status 10: the operation was aborted (concurrency conflict). */
  export function grpcAborted(): bigint {
    return 10n;
  }

  /** gRPC status 11: the operation was attempted past the valid range. */
  export function grpcOutOfRange(): bigint {
    return 11n;
  }

  /** gRPC status 12: the method is not implemented or not registered. */
  export function grpcUnimplemented(): bigint {
    return 12n;
  }

  /** gRPC status 13: an internal invariant (including wire framing) was broken. */
  export function grpcInternal(): bigint {
    return 13n;
  }

  /** gRPC status 14: the service is unavailable (transport failure, refused stream, GOAWAY). */
  export function grpcUnavailable(): bigint {
    return 14n;
  }

  /** gRPC status 15: unrecoverable data loss or corruption. */
  export function grpcDataLoss(): bigint {
    return 15n;
  }

  /** gRPC status 16: the request lacks valid authentication credentials. */
  export function grpcUnauthenticated(): bigint {
    return 16n;
  }

  /** Canonical upper-case name of a gRPC status code, or "CODE_<n>" for codes outside 0..16. */
  export function grpcStatusName(code: bigint): string {
    const names = [
      "OK",
      "CANCELLED",
      "UNKNOWN",
      "INVALID_ARGUMENT",
      "DEADLINE_EXCEEDED",
      "NOT_FOUND",
      "ALREADY_EXISTS",
      "PERMISSION_DENIED",
      "RESOURCE_EXHAUSTED",
      "FAILED_PRECONDITION",
      "ABORTED",
      "OUT_OF_RANGE",
      "UNIMPLEMENTED",
      "INTERNAL",
      "UNAVAILABLE",
      "DATA_LOSS",
      "UNAUTHENTICATED"
    ];
    if (((code >= 0n) && (code <= 16n))) {
      return nth(code, names);
    } else {
      return ("CODE_" + al_str(code));
    }
  }

  /**
   * Status code for a lowercase symbol name ('ok, 'cancelled, 'unknown, 'invalid-argument,
   * 'deadline-exceeded, 'not-found, ..., 'unauthenticated), or -1 for an unknown name.
   */
  export function grpcCode(name: string): bigint {
    const names = [
      sym("ok"),
      sym("cancelled"),
      sym("unknown"),
      sym("invalid-argument"),
      sym("deadline-exceeded"),
      sym("not-found"),
      sym("already-exists"),
      sym("permission-denied"),
      sym("resource-exhausted"),
      sym("failed-precondition"),
      sym("aborted"),
      sym("out-of-range"),
      sym("unimplemented"),
      sym("internal"),
      sym("unavailable"),
      sym("data-loss"),
      sym("unauthenticated")
    ];
    return codeIndex(names, name, 0n);
  }

  /** Position of name in names from i, or -1. */
  // local
  function codeIndex(names: readonly string[], name: string, i: bigint): bigint {
    if ((names === null)) {
      return -1n;
    } else if (al_eq(head(names), name)) {
      return i;
    } else {
      return codeIndex(tail(names), name, al_wrap((i + 1n)));
    }
  }

  /** Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol. */
  export type GrpcTlsCtl = { tag: "GrpcTlsKeyUpdate"; requestPeer: boolean } | { tag: "GrpcTlsPeerUpdated" };
  export function GrpcTlsKeyUpdate(requestPeer: boolean): GrpcTlsCtl { return { tag: "GrpcTlsKeyUpdate", requestPeer }; }
  export function GrpcTlsPeerUpdated(): GrpcTlsCtl { return { tag: "GrpcTlsPeerUpdated" }; }

  /**
   * An established TLS 1.3 ALPN h2 link: the actor-backed H2 transport, the writer's control handle,
   * and the negotiated cipher suite, ALPN protocol and peer certificate (DER, "" when none).
   */
  export interface GrpcTlsLink {
    readonly transport: h2.H2transport;
    readonly ctl: Pid<GrpcTlsCtl>;
    readonly cipher: bigint;
    readonly alpn: string;
    readonly peerCert: string;
  }

  /**
   * Unary handler result: response message bytes (sent only when status is GRPC-OK), status code,
   * status message, and custom trailing metadata.
   */
  export interface GrpcReply {
    readonly payload: string;
    readonly status: bigint;
    readonly message: string;
    readonly trailers: ReadonlyMap<string, string>;
  }

  /** Final status of a server-streaming handler (its messages were already sent by emit). */
  export interface GrpcStatus {
    readonly status: bigint;
    readonly message: string;
    readonly trailers: ReadonlyMap<string, string>;
  }

  /** Unary method implementation: (request bytes, metadata) -> GrpcReply. */
  export type GrpcUnaryFn = ((a0: string, a1: ReadonlyMap<string, string>) => GrpcReply);

  /** Handle given to a server-streaming handler for sending response messages with grpc-emit. */
  export interface GrpcEmitter {
    readonly coord: Pid<GsMsg>;
    readonly sid: bigint;
    readonly me: Pid<GsAck>;
  }

  /** Server-streaming method implementation: (request bytes, metadata, emitter) -> GrpcStatus. */
  export type GrpcStreamFn = ((a0: string, a1: ReadonlyMap<string, string>, a2: GrpcEmitter) => GrpcStatus);

  /** Route tables keyed by "/<service>/<method>" for unary and server-streaming methods. */
  export interface GrpcRoutes {
    readonly unary: ReadonlyMap<string, GrpcUnaryFn>;
    readonly stream: ReadonlyMap<string, GrpcStreamFn>;
  }

  /**
   * Outcome of a unary call: status code, decoded grpc-message, response message bytes ("" unless OK),
   * initial response headers, and trailers (empty for trailers-only responses).
   */
  export interface GrpcResponse {
    readonly status: bigint;
    readonly message: string;
    readonly payload: string;
    readonly headers: ReadonlyMap<string, string>;
    readonly trailers: ReadonlyMap<string, string>;
  }

  /** Outcome of a server-streaming call: like GrpcResponse but with every received message in order. */
  export interface GrpcStreamResponse {
    readonly status: bigint;
    readonly message: string;
    readonly messages: readonly string[];
    readonly headers: ReadonlyMap<string, string>;
    readonly trailers: ReadonlyMap<string, string>;
  }

  /**
   * Server bounds: message sizes (clamped to the 16 MiB framing limit), streams per connection, RPC
   * lifetime (0 = only grpc-timeout), acceptors (kept for compatibility; TLS servers now run one accept
   * loop with a handshake actor per socket, at most 256 at once), handshake timeout, and the idle budget:
   * a connection with no running handler that makes no request or response progress for idle-ms is
   * closed with GOAWAY, and a stalled incomplete request is cancelled. 256 live connections per server.
   */
  export interface GrpcServerOpts {
    readonly maxRecv: bigint;
    readonly maxSend: bigint;
    readonly maxStreams: bigint;
    readonly maxHandlerMs: bigint;
    readonly acceptors: bigint;
    readonly handshakeMs: bigint;
    readonly idleMs: bigint;
  }

  /**
   * A connected gRPC client: the multiplexed HTTP/2 client, its transport, the TLS control handle (nil
   * for h2c), and the negotiated TLS metadata (cipher 0 and "" fields for h2c).
   */
  export interface GrpcClient {
    readonly h2: h2.H2client;
    readonly transport: h2.H2transport;
    readonly ctl: Pid<GrpcTlsCtl> | null;
    readonly authority: string;
    readonly cipher: bigint;
    readonly alpn: string;
    readonly peerCert: string;
  }

  /** Running gRPC server handle. */
  export interface GrpcServer {
    readonly lfd: bigint;
    readonly port: bigint;
    readonly mgr: Pid<GsMgrMsg>;
  }

  /**
   * Messages handled by a server connection coordinator: frames and end-of-input from its reader,
   * streamed messages and final statuses from handler actors, and the stop signal.
   */
  export type GsMsg = { tag: "GsInFrame"; frame: h2.H2frame; atNs: bigint } | { tag: "GsInEnd"; code: bigint; detail: string } | { tag: "GsEmit"; sid: bigint; data: string; replyTo: Pid<GsAck>; token: bigint } | { tag: "GsEmitCancel"; sid: bigint; token: bigint } | { tag: "GsFinish"; sid: bigint; status: bigint; message: string; payload: string; unary: boolean; trailers: ReadonlyMap<string, string> } | { tag: "GsStop" };
  export function GsInFrame(frame: h2.H2frame, atNs: bigint): GsMsg { return { tag: "GsInFrame", frame, atNs }; }
  export function GsInEnd(code: bigint, detail: string): GsMsg { return { tag: "GsInEnd", code, detail }; }
  export function GsEmit(sid: bigint, data: string, replyTo: Pid<GsAck>, token: bigint): GsMsg { return { tag: "GsEmit", sid, data, replyTo, token }; }
  export function GsEmitCancel(sid: bigint, token: bigint): GsMsg { return { tag: "GsEmitCancel", sid, token }; }
  export function GsFinish(sid: bigint, status: bigint, message: string, payload: string, unary: boolean, trailers: ReadonlyMap<string, string>): GsMsg { return { tag: "GsFinish", sid, status, message, payload, unary, trailers }; }
  export function GsStop(): GsMsg { return { tag: "GsStop" }; }

  /** Acknowledgement to a streaming handler's emit: t once the message is queued within the bound. */
  export type GsAck = { tag: "GsAckOk"; token: bigint; ok: boolean };
  export function GsAckOk(token: bigint, ok: boolean): GsAck { return { tag: "GsAckOk", token, ok }; }

  /** The coordinator admits just one frame at a time from the reader. */
  export type GsReadAck = { tag: "GsReadNext" };
  export function GsReadNext(): GsReadAck { return { tag: "GsReadNext" }; }

  /** Messages to a handler watcher: the handler finished, or the stream was cancelled. */
  export type GsWatchMsg = { tag: "GsHandlerFin" } | { tag: "GsWatchCancel" };
  export function GsHandlerFin(): GsWatchMsg { return { tag: "GsHandlerFin" }; }
  export function GsWatchCancel(): GsWatchMsg { return { tag: "GsWatchCancel" }; }

  /** Messages handled by the server manager actor that owns every live connection. */
  export type GsMgrMsg = { tag: "GsMgrAccept"; tr: h2.H2transport; peerCert: string; acceptor: Pid<GsAcceptAck>; deadline: bigint } | { tag: "GsMgrAcceptorDone" } | { tag: "GsMgrStop"; replyTo: Pid<GsMgrReply> };
  export function GsMgrAccept(tr: h2.H2transport, peerCert: string, acceptor: Pid<GsAcceptAck>, deadline: bigint): GsMgrMsg { return { tag: "GsMgrAccept", tr, peerCert, acceptor, deadline }; }
  export function GsMgrAcceptorDone(): GsMgrMsg { return { tag: "GsMgrAcceptorDone" }; }
  export function GsMgrStop(replyTo: Pid<GsMgrReply>): GsMgrMsg { return { tag: "GsMgrStop", replyTo }; }

  /** Report from a TLS handshake actor to its accept loop: its socket is no longer the loop's to close. */
  export type GsPoolMsg = { tag: "GsHsDone"; acceptor: Pid<GsAcceptAck> };
  export function GsHsDone(acceptor: Pid<GsAcceptAck>): GsPoolMsg { return { tag: "GsHsDone", acceptor }; }

  /** Acknowledgement transfers transport ownership; the acceptor closes on refusal or timeout. */
  export type GsAcceptAck = { tag: "GsAcceptAcked"; deadline: bigint; owned: boolean };
  export function GsAcceptAcked(deadline: bigint, owned: boolean): GsAcceptAck { return { tag: "GsAcceptAcked", deadline, owned }; }

  /** Reply from the server manager once shutdown completed. */
  export type GsMgrReply = { tag: "GsMgrStopped"; ok: boolean };
  export function GsMgrStopped(ok: boolean): GsMgrReply { return { tag: "GsMgrStopped", ok }; }

  /**
   * Per-stream server state: request path, headers and body chunks, receive window accounting,
   * dispatch and watcher, send window, queued response bytes, pending trailers, an emit waiter, the
   * RPC deadline, and when the stream last received request bytes (for stalled-request cancellation).
   */
  export interface GsStream {
    readonly path: string;
    readonly headers: ReadonlyMap<string, string>;
    readonly chunks: readonly string[];
    readonly recvBytes: bigint;
    readonly recvWin: bigint;
    readonly unacked: bigint;
    readonly remoteClosed: boolean;
    readonly watcher: Pid<GsWatchMsg> | null;
    readonly sendWin: bigint;
    readonly respStarted: boolean;
    readonly out: readonly string[];
    readonly outOff: bigint;
    readonly outBytes: bigint;
    readonly trailers: readonly [string, string][] | null;
    readonly finished: boolean;
    readonly waiter: [Pid<GsAck>, bigint] | null;
    readonly deadline: bigint;
    readonly rxAt: bigint;
  }

  /**
   * Dispatch thunk of a running server: starts the method registered at path for one stream, in the
   * handler actor itself. The !e parameter publishes the route table's handler capabilities, so the
   * whole connection engine starts handlers statically instead of through a dynamic call.
   */
  export type GsDispatchOf = ((a0: Pid<GsMsg>, a1: bigint, a2: string, a3: string, a4: ReadonlyMap<string, string>) => boolean);

  /**
   * Server connection coordinator state threaded through its actor loop; wbuf holds wire bytes
   * (newest first) written once per handled message. progress-at is the last progress event (first
   * SETTINGS, handler start or finish, response DATA, or gs-rx-unit request body bytes); activity counts
   * those events and rx-progress the body bytes since the last unit. watchers holds every live handler
   * watcher, including cancelled ones.
   */
  export interface GsConn {
    readonly tr: h2.H2transport;
    readonly dec: h2.Hpackctx;
    readonly enc: h2.Hpackctx;
    readonly streams: ReadonlyMap<bigint, GsStream>;
    readonly lastSid: bigint;
    readonly contSid: bigint;
    readonly contChunks: readonly string[];
    readonly contEs: boolean;
    readonly connRecvWin: bigint;
    readonly connUnacked: bigint;
    readonly connSendWin: bigint;
    readonly peerInitWin: bigint;
    readonly peerMaxFrame: bigint;
    readonly gotSettings: boolean;
    readonly goawayIn: boolean;
    readonly wbuf: readonly string[];
    readonly routesDispatch: GsDispatchOf;
    readonly routesPaths: ReadonlyMap<string, boolean>;
    readonly opts: GrpcServerOpts;
    readonly peerCert: string;
    readonly prefaceUntil: bigint;
    readonly contAt: bigint;
    readonly progressAt: bigint;
    readonly activity: bigint;
    readonly rxProgress: bigint;
    readonly watchers: ReadonlyMap<Pid<GsWatchMsg>, boolean>;
  }

  /** Validated request header block: err is "" when well-formed. */
  export interface GsReqHdrs {
    readonly err: string;
    readonly pseudo: ReadonlyMap<string, string>;
    readonly headers: ReadonlyMap<string, string>;
  }

  /** Result of applying a SETTINGS payload: err is 0 or an HTTP/2 error code. */
  export interface GsSet {
    readonly err: bigint;
    readonly st: GsConn;
  }

  /** Result of one round-robin DATA drain pass. */
  export interface GsPass {
    readonly st: GsConn;
    readonly progressed: boolean;
  }

  /** Smaller of two integers. */
  // local
  function imin(a: bigint, b: bigint): bigint {
    if ((a < b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Convert a monotonic deadline to a receive timeout without expiring early. */
  // local
  function msUntil(deadline: bigint, now: bigint): bigint {
    if ((deadline <= now)) {
      return 0n;
    } else {
      return ceilDiv(al_wrap((deadline - now)), 1000000n);
    }
  }

  /** Emit a flat concatenation of octets, most significant first, for fixed-width wire fields. */
  // macro
  export function grpcBeBytes(value: unknown, width: unknown): unknown {
    const octets = ((self, i, acc) => {
      if ((i === width)) {
        return acc;
      } else {
        const v = ((i === 0n) ? value : [sym("fxshr"), value, (i * 8n)]);
        return self(self, (i + 1n), cons([sym("bytes-byte"), [sym("fxand"), v, 255n]], acc));
      }
    });
    return cons(sym("cat"), octets(octets, 0n, null));
  }

  /** Encode v as 4 big-endian bytes. */
  // local
  function u32Be(v: bigint): string {
    return grpcBeBytes(v, 4n);
  }

  /** Encode v as 2 big-endian bytes. */
  // local
  function u16Be(v: bigint): string {
    return grpcBeBytes(v, 2n);
  }

  /** Read a big-endian 16-bit integer at off. */
  // local
  function rdU16(s: string, off: bigint): bigint {
    return (al_wrap((al_at(s, off) << 8n)) | al_at(s, al_wrap((off + 1n))));
  }

  /** Read a big-endian 32-bit integer at off. */
  // local
  function rdU32(s: string, off: bigint): bigint {
    return (al_wrap((al_at(s, off) << 24n)) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((off + 2n))) << 8n)) | al_at(s, al_wrap((off + 3n))))));
  }

  /** True when s begins with prefix. */
  // local
  function startsWith(s: string, prefix: string): boolean {
    return (al_bool((al_len(s) >= al_len(prefix))) && al_equal(al_sub(s, 0n, al_len(prefix)), prefix));
  }

  /** True when s ends with suffix. */
  // local
  function endsWith(s: string, suffix: string): boolean {
    const n = al_len(s);
    const k = al_len(suffix);
    return (al_bool((n >= k)) && al_equal(al_sub(s, al_wrap((n - k)), n), suffix));
  }

  /** Upper-case hexadecimal digit for a nibble. */
  // local
  function hexChar(n: bigint): string {
    return al_sub("0123456789ABCDEF", n, al_wrap((n + 1n)));
  }

  /** Value of an ASCII hexadecimal digit, or -1. */
  // local
  function hexVal(c: bigint): bigint {
    if (((c >= 48n) && (c <= 57n))) {
      return al_wrap((c - 48n));
    } else if (((c >= 65n) && (c <= 70n))) {
      return al_wrap((c - 55n));
    } else if (((c >= 97n) && (c <= 102n))) {
      return al_wrap((c - 87n));
    } else {
      return -1n;
    }
  }

  /**
   * Percent-encode bytes outside printable ASCII and '%' (gRPC grpc-message encoding), plus a leading
   * or trailing space, which RFC 9113 Section 8.2.1 forbids at the edges of a field value.
   */
  // local
  function pctEncLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const c = al_at(s, i);
      return pctEncLoop(s, al_wrap((i + 1n)), n, cons(
        (
          ((c < 32n) ||
            (c > 126n) ||
            (c === 37n) ||
            ((c === 32n) && ((i === 0n) || (i === al_wrap((n - 1n))))))
            ? ("%" + hexChar((c >> 4n)) + hexChar((c & 15n)))
            : al_sub(s, i, al_wrap((i + 1n)))
        ),
        acc
      ));
    }
  }

  /** Percent-encode a status message for the grpc-message header. */
  export function grpcPctEncode(s: string): string {
    return pctEncLoop(s, 0n, al_len(s), null);
  }

  /** Decode %XX escapes; malformed escapes are kept verbatim as the gRPC spec requires. */
  // local
  function pctDecLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const c = al_at(s, i);
      if (((c === 37n) &&
        (al_wrap((i + 2n)) < n) &&
        (hexVal(al_at(s, al_wrap((i + 1n)))) >= 0n) &&
        (hexVal(al_at(s, al_wrap((i + 2n)))) >= 0n))) {
        return pctDecLoop(s, al_wrap((i + 3n)), n, cons(
          bytesByte((al_wrap((hexVal(al_at(s, al_wrap((i + 1n)))) << 4n)) | hexVal(al_at(s, al_wrap((i + 2n)))))),
          acc
        ));
      } else {
        return pctDecLoop(s, al_wrap((i + 1n)), n, cons(al_sub(s, i, al_wrap((i + 1n))), acc));
      }
    }
  }

  /** Decode a percent-encoded grpc-message value. */
  export function grpcPctDecode(s: string): string {
    return pctDecLoop(s, 0n, al_len(s), null);
  }

  /** The standard Base64 alphabet. */
  // local
  function b64Alpha(): string {
    return "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  }

  /** One Base64 output character for a 6-bit value. */
  // local
  function b64Char(v: bigint): string {
    return al_sub(b64Alpha(), v, al_wrap((v + 1n)));
  }

  /** Padded Base64 encoding, three input bytes per step. */
  // local
  function b64EncLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const r = al_wrap((n - i));
      const b0 = al_at(s, i);
      const b1 = ((r > 1n) ? al_at(s, al_wrap((i + 1n))) : 0n);
      const b2 = ((r > 2n) ? al_at(s, al_wrap((i + 2n))) : 0n);
      const chunk = (b64Char((b0 >> 2n)) + b64Char((al_wrap(((b0 & 3n) << 4n)) | (b1 >> 4n))) + ((r > 1n) ? b64Char((al_wrap(((b1 & 15n) << 2n)) | (b2 >> 6n))) : "=") + ((r > 2n) ? b64Char((b2 & 63n)) : "="));
      return b64EncLoop(s, al_wrap((i + 3n)), n, cons(chunk, acc));
    }
  }

  /** Base64-encode binary metadata ("-bin" header values). */
  export function grpcBase64Encode(s: string): string {
    return b64EncLoop(s, 0n, al_len(s), null);
  }

  /** Value of a standard RFC 4648 Base64 character, or -1. */
  // local
  function b64Val(c: bigint): bigint {
    if (((c >= 65n) && (c <= 90n))) {
      return al_wrap((c - 65n));
    } else if (((c >= 97n) && (c <= 122n))) {
      return al_wrap((c - 71n));
    } else if (((c >= 48n) && (c <= 57n))) {
      return al_wrap((c + 4n));
    } else if ((c === 43n)) {
      return 62n;
    } else if ((c === 47n)) {
      return 63n;
    } else {
      return -1n;
    }
  }

  /** Decode Base64 sextets from i, accumulating bits; nil on any invalid character. */
  // local
  function b64DecLoop(s: string, i: bigint, n: bigint, bits: bigint, nbits: bigint, acc: readonly string[]): string | null {
    if ((i >= n)) {
      if (((nbits >= 6n) || (!((bits & al_wrap((al_wrap((1n << (nbits & 63n))) - 1n))) === 0n)))) {
        return null;
      } else {
        return bytesConcat(reverse(acc));
      }
    } else {
      const v = b64Val(al_at(s, i));
      if ((v < 0n)) {
        return null;
      } else {
        const b = ((al_wrap((bits << 6n)) | v) & 4095n);
        const nb = al_wrap((nbits + 6n));
        if ((nb >= 8n)) {
          return b64DecLoop(s, al_wrap((i + 1n)), n, b, al_wrap((nb - 8n)), cons(bytesByte(((b >> (al_wrap((nb - 8n)) & 63n)) & 255n)), acc));
        } else {
          return b64DecLoop(s, al_wrap((i + 1n)), n, b, nb, acc);
        }
      }
    }
  }

  /** Strip trailing '=' padding (at most two) before decoding. */
  // local
  function b64UnpaddedLen(s: string, n: bigint, k: bigint): bigint {
    if (((n > 0n) && (k < 2n) && (al_at(s, al_wrap((n - 1n))) === 61n))) {
      return b64UnpaddedLen(s, al_wrap((n - 1n)), al_wrap((k + 1n)));
    } else {
      return n;
    }
  }

  /** Decode padded or unpadded Base64 (gRPC binary metadata); nil when malformed. */
  export function grpcBase64Decode(s: string): string | null {
    const n = b64UnpaddedLen(s, al_len(s), 0n);
    const r = al_mod(n, 4n);
    const pad = al_wrap((al_len(s) - n));
    if (((r === 1n) || ((pad > 0n) && ((r < 2n) || (!(pad === al_wrap((4n - r)))))))) {
      return null;
    } else {
      return b64DecLoop(s, 0n, n, 0n, 0n, null);
    }
  }

  /** Parse decimal digits s[i..n) into an integer; -1 when any byte is not a digit. */
  // local
  function parseDigits(s: string, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      return acc;
    } else {
      const c = al_at(s, i);
      if (((c >= 48n) && (c <= 57n))) {
        return parseDigits(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
      } else {
        return -1n;
      }
    }
  }

  /** Ceiling division for non-negative operands. */
  // local
  function ceilDiv(a: bigint, b: bigint): bigint {
    return al_wrap(al_div(al_wrap((a + al_wrap((b - 1n)))), b));
  }

  /**
   * Parse a grpc-timeout value (1..8 ASCII digits plus unit H, M, S, m, u or n) into milliseconds,
   * rounding sub-millisecond units up; -1 when malformed.
   */
  export function grpcParseTimeout(s: string): bigint {
    const n = al_len(s);
    if (((n < 2n) || (n > 9n))) {
      return -1n;
    } else {
      const v = parseDigits(s, 0n, al_wrap((n - 1n)), 0n);
      const unit = al_at(s, al_wrap((n - 1n)));
      if ((v < 0n)) {
        return -1n;
      } else if ((unit === 72n)) {
        return al_wrap((v * 3600000n));
      } else if ((unit === 77n)) {
        return al_wrap((v * 60000n));
      } else if ((unit === 83n)) {
        return al_wrap((v * 1000n));
      } else if ((unit === 109n)) {
        return v;
      } else if ((unit === 117n)) {
        return ceilDiv(v, 1000n);
      } else if ((unit === 110n)) {
        return ceilDiv(v, 1000000n);
      } else {
        return -1n;
      }
    }
  }

  /**
   * Format a millisecond deadline as grpc-timeout ("250m", or whole seconds when too large); a non-positive
   * one is "0m" and seconds round up without overflowing, so the value is always 1..8 digits plus a unit.
   */
  export function grpcFormatTimeout(ms: bigint): string {
    if ((ms <= 0n)) {
      return "0m";
    } else if ((ms <= 99999999n)) {
      return (al_str(ms) + "m");
    } else {
      return (al_str(imin(al_wrap((al_wrap(al_div(ms, 1000n)) + ((al_mod(ms, 1000n) === 0n) ? 0n : 1n))), 99999999n)) + "S");
    }
  }

  /** Map a non-200 HTTP status to a gRPC code (gRPC HTTP-to-gRPC status mapping). */
  export function grpcHttpStatusToCode(status: bigint): bigint {
    if ((status === 400n)) {
      return 13n;
    } else if ((status === 401n)) {
      return 16n;
    } else if ((status === 403n)) {
      return 7n;
    } else if ((status === 404n)) {
      return 12n;
    } else if (((status === 429n) || (status === 502n) || (status === 503n) || (status === 504n))) {
      return 14n;
    } else {
      return 2n;
    }
  }

  /** True for a valid lowercase metadata name byte: a-z, 0-9, '-', '_', '.'. */
  // local
  function mdNameByteOk(c: bigint): boolean {
    return (
      (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
      (
        (al_bool((c >= 48n)) && al_bool((c <= 57n))) ||
        (al_bool((c === 45n)) || (al_bool((c === 95n)) || al_bool((c === 46n))))
      )
    );
  }

  /** Check every byte of a metadata name from i. */
  // local
  function mdNameLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy(mdNameByteOk(al_at(s, i)))) {
      return mdNameLoop(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }

  /** True for a non-empty, lowercase gRPC metadata name. */
  // local
  function mdNameOk(s: string): boolean {
    return ((al_len(s) > 0n) ? mdNameLoop(s, 0n, al_len(s)) : null);
  }

  /** Check every byte of an ASCII metadata value from i (printable ASCII and space only). */
  // local
  function mdValueLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (((al_at(s, i) >= 32n) && (al_at(s, i) <= 126n))) {
      return mdValueLoop(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }

  /** True for a printable-ASCII metadata value. */
  // local
  function mdValueOk(s: string): boolean {
    return mdValueLoop(s, 0n, al_len(s));
  }

  /** Names an application may never set as custom metadata (transport and gRPC-reserved headers). */
  // local
  function mdReserved(k: string): boolean {
    return al_or(
      startsWith(k, "grpc-"),
      () => (
        al_equal(k, "content-type") ||
        (
          al_equal(k, "te") ||
          (
            al_equal(k, "user-agent") ||
            (
              al_equal(k, "host") ||
              (
                al_equal(k, "connection") ||
                (
                  al_equal(k, "keep-alive") ||
                  (
                    al_equal(k, "proxy-connection") ||
                    (al_equal(k, "transfer-encoding") || (al_equal(k, "upgrade") || al_equal(k, "content-length")))
                  )
                )
              )
            )
          )
        )
      )
    );
  }

  /**
   * Encode custom metadata into wire header pairs: names are lowercased, reserved or invalid names
   * are dropped, "-bin" values are Base64-encoded, and other values have surrounding SP/HTAB trimmed
   * (RFC 9113 Section 8.2.1 forbids them on the wire) and must be printable ASCII.
   */
  // local
  function mdToWire(md: ReadonlyMap<string, string>, keys: readonly string[], acc: readonly [string, string][]): readonly [string, string][] {
    if ((keys === null)) {
      return reverse(acc);
    } else {
      const k0 = head(keys);
      const k = stringDowncase(k0);
      const v0 = md.get(k0);
      const start = mdLeft(v0, 0n, al_len(v0));
      const v = (al_truthy(endsWith(k, "-bin")) ? v0 : al_sub(v0, start, mdRight(v0, start, al_len(v0))));
      if (((!al_truthy(mdNameOk(k))) || al_truthy(mdReserved(k)))) {
        return mdToWire(md, tail(keys), acc);
      } else if (al_truthy(endsWith(k, "-bin"))) {
        return mdToWire(md, tail(keys), cons(cons(k, grpcBase64Encode(v)), acc));
      } else if (al_truthy(mdValueOk(v))) {
        return mdToWire(md, tail(keys), cons(cons(k, v), acc));
      } else {
        return mdToWire(md, tail(keys), acc);
      }
    }
  }

  /** Trim HTTP optional whitespace from the left of one metadata value. */
  // local
  function mdLeft(s: string, i: bigint, end: bigint): bigint {
    if (((i < end) && ((al_at(s, i) === 32n) || (al_at(s, i) === 9n)))) {
      return mdLeft(s, al_wrap((i + 1n)), end);
    } else {
      return i;
    }
  }

  /** Trim HTTP optional whitespace from the right of one metadata value. */
  // local
  function mdRight(s: string, start: bigint, end: bigint): bigint {
    if (((start < end) &&
      ((al_at(s, al_wrap((end - 1n))) === 32n) || (al_at(s, al_wrap((end - 1n))) === 9n)))) {
      return mdRight(s, start, al_wrap((end - 1n)));
    } else {
      return end;
    }
  }

  /** Decode each comma-separated binary metadata occurrence; nil if any occurrence is malformed. */
  // local
  function mdBinDecode(s: string, i: bigint, acc: readonly string[]): readonly string[] {
    const comma = bytesFindByte(s, i, 44n);
    const end = ((comma < 0n) ? al_len(s) : comma);
    const start = mdLeft(s, i, end);
    const v = grpcBase64Decode(al_sub(s, start, mdRight(s, start, end)));
    if ((v === null)) {
      return null;
    } else if ((comma < 0n)) {
      return reverse(cons(v, acc));
    } else {
      return mdBinDecode(s, al_wrap((comma + 1n)), cons(v, acc));
    }
  }

  /** Use a key that cannot occur on the wire to retain repeated binary values alongside the first. */
  // local
  function mdBinKey(k: string): string {
    return (":grpc-bin:" + k);
  }

  /**
   * Read all decoded occurrences of a binary metadata key, in wire order.
   * The ordinary metadata lookup still returns the first occurrence for compatibility.
   */
  export function grpcBinaryMetadataValues(md: ReadonlyMap<string, string>, k: string): readonly string[] {
    const multi = mdBinKey(k);
    if (md.has(multi)) {
      return mdBinDecode(md.get(multi), 0n, null);
    } else if ((al_truthy(endsWith(k, "-bin")) && md.has(k))) {
      return [md.get(k)];
    } else {
      return null;
    }
  }

  /** Decode binary metadata, retaining repeated occurrences and dropping malformed values. */
  // local
  function mdFromWire(hdrs: ReadonlyMap<string, string>, keys: readonly string[], acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    if ((keys === null)) {
      return acc;
    } else {
      const k = head(keys);
      const v = hdrs.get(k);
      if (al_truthy(endsWith(k, "-bin"))) {
        const ds = mdBinDecode(v, 0n, null);
        return mdFromWire(hdrs, tail(keys), ((ds === null) ? acc : ((tail(ds) === null) ? mapPut(acc, k, head(ds)) : mapPut(mapPut(acc, k, head(ds)), mdBinKey(k), v))));
      } else {
        return mdFromWire(hdrs, tail(keys), mapPut(acc, k, v));
      }
    }
  }

  /** Decode all "-bin" values of a header map. */
  // local
  function mdDecode(hdrs: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    return mdFromWire(hdrs, mapKeys(hdrs), new Map());
  }

  /** Convert a list of header pairs into a map (later duplicates overwrite earlier ones). */
  // local
  function pairsToMap(ps: readonly [string, string][], acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    if ((ps === null)) {
      return acc;
    } else {
      return pairsToMap(tail(ps), mapPut(acc, head(head(ps)), tail(head(ps))));
    }
  }

  /** True when a content-type names the gRPC protocol ("application/grpc", "+proto", ";params"). */
  // local
  function grpcContentTypeP(ct: string): boolean {
    const c = stringDowncase(ct);
    return (
      al_equal(c, "application/grpc")
        ? true
        : al_or(startsWith(c, "application/grpc+"), () => startsWith(c, "application/grpc;"))
    );
  }

  /** Build a unary handler reply. */
  export function grpcReplyFull(payload: string, status: bigint, message: string, trailers: ReadonlyMap<string, string>): GrpcReply {
    return makeGrpcreply(payload, status, message, trailers);
  }

  /** Successful unary reply carrying payload and no custom trailers. */
  export function grpcOk(payload: string): GrpcReply {
    return makeGrpcreply(payload, 0n, "", new Map());
  }

  /** Failed unary reply (sent as a trailers-only response). */
  export function grpcError(status: bigint, message: string): GrpcReply {
    return makeGrpcreply("", status, message, new Map());
  }

  /** Successful final status for a server-streaming handler. */
  export function grpcStatusOk(): GrpcStatus {
    return makeGrpcstatus(0n, "", new Map());
  }

  /** Failed final status for a server-streaming handler. */
  export function grpcStatusError(status: bigint, message: string): GrpcStatus {
    return makeGrpcstatus(status, message, new Map());
  }

  /** An empty route table. */
  export function grpcNewRoutes(): GrpcRoutes {
    return makeGrpcroutes(new Map(), new Map());
  }

  /** Register a unary method under /<service>/<method> (replacing any method at that path). */
  /** @caps (!io !actors !dyn) */
  export function grpcRouteUnary(routes: GrpcRoutes, service: string, method: string, f: GrpcUnaryFn): GrpcRoutes {
    const path = ("/" + service + "/" + method);
    return makeGrpcroutes(mapPut(grpcroutesUnary(routes), path, f), mapDel(grpcroutesStream(routes), path));
  }

  /** Register a server-streaming method under /<service>/<method> (replacing any method at that path). */
  /** @caps (!io !actors !dyn) */
  export function grpcRouteStream(routes: GrpcRoutes, service: string, method: string, f: GrpcStreamFn): GrpcRoutes {
    const path = ("/" + service + "/" + method);
    return makeGrpcroutes(mapDel(grpcroutesUnary(routes), path), mapPut(grpcroutesStream(routes), path, f));
  }

  /** Add every key of a method map to a path set. */
  // local
  function pathSetAdd(ks: readonly string[], acc: ReadonlyMap<string, boolean>): ReadonlyMap<string, boolean> {
    if ((ks === null)) {
      return acc;
    } else {
      return pathSetAdd(tail(ks), mapPut(acc, head(ks), true));
    }
  }

  /**
   * Registered method paths of a route table. The connection engine answers unknown methods from
   * this set, so it never has to hold the handlers themselves to know a path exists.
   */
  // local
  function routePaths(routes: GrpcRoutes): ReadonlyMap<string, boolean> {
    return pathSetAdd(mapKeys(grpcroutesUnary(routes)), pathSetAdd(mapKeys(grpcroutesStream(routes)), new Map()));
  }

  /**
   * Default server bounds: 4 MiB messages, 100 streams, no extra handler limit, acceptors 4 (unused),
   * 10 s TLS handshakes, 15 s idle budget.
   */
  export function grpcDefaultServerOpts(): GrpcServerOpts {
    return makeGrpcserveropts(4194304n, 4194304n, 100n, 0n, 4n, 10000n, 15000n);
  }

  /** Largest gRPC message the 5-byte framing carries (16 MiB); max-recv and max-send are clamped to it. */
  export function grpcMaxMessage(): bigint {
    return 16777216n;
  }

  /** Clamp v into [lo, hi], replacing a non-positive value with dflt first. */
  // local
  function clampOpt(v: bigint, dflt: bigint, lo: bigint, hi: bigint): bigint {
    const x = ((v > 0n) ? v : dflt);
    if ((x < lo)) {
      return lo;
    } else if ((x > hi)) {
      return hi;
    } else {
      return x;
    }
  }

  /**
   * Normalize server bounds once at start: message limits within the framing limit, at least one
   * stream, acceptors within 1..256, and positive handshake and idle budgets.
   */
  // local
  function gsNormOpts(o: GrpcServerOpts): GrpcServerOpts {
    return makeGrpcserveropts(
      clampOpt(grpcserveroptsMaxRecv(o), 4194304n, 1n, grpcMaxMessage()),
      clampOpt(grpcserveroptsMaxSend(o), 4194304n, 1n, grpcMaxMessage()),
      clampOpt(grpcserveroptsMaxStreams(o), 100n, 1n, 2147483647n),
      ((grpcserveroptsMaxHandlerMs(o) > 0n) ? imin(grpcserveroptsMaxHandlerMs(o), 1000000000n) : 0n),
      clampOpt(grpcserveroptsAcceptors(o), 4n, 1n, 256n),
      clampOpt(grpcserveroptsHandshakeMs(o), 10000n, 1n, 86400000n),
      clampOpt(grpcserveroptsIdleMs(o), 15000n, 1n, 86400000n)
    );
  }

  /** A single TLS application direction; each actor owns only its own record keys and sequence. */
  export interface GrpcTlsDir {
    readonly secret: string;
    readonly key: string;
    readonly iv: string;
    readonly seqHi: bigint;
    readonly seqLo: bigint;
  }

  /** Create an I/O deadline once, not once per record or TCP wait. */
  // local
  /** @caps !io */
  function tlsUntil(ms: bigint): bigint {
    if ((ms < 0n)) {
      return -1n;
    } else {
      return al_wrap((net.acrMonotonicNs() + al_wrap((imin(ms, 86400000n) * 1000000n))));
    }
  }

  /** Get the remaining budget for a record-layer socket operation. */
  // local
  /** @caps !io */
  function tlsLeft(until: bigint): bigint {
    if ((until < 0n)) {
      return -1n;
    } else {
      return msUntil(until, net.acrMonotonicNs());
    }
  }

  /** Reserve the final record number to detect exhaustion before nonce reuse. */
  // local
  function tlsDirLive(d: GrpcTlsDir): boolean {
    return al_bool((!((grpctlsdirSeqHi(d) === 4294967295n) && (grpctlsdirSeqLo(d) === 4294967295n))));
  }

  /** Advance after exactly one successfully authenticated or transmitted record. */
  // local
  function tlsDirNext(d: GrpcTlsDir): GrpcTlsDir {
    const lo = al_wrap((grpctlsdirSeqLo(d) + 1n));
    if ((lo > 4294967295n)) {
      return grpctlsdirWithSeqHi(grpctlsdirWithSeqLo(d, 0n), al_wrap((grpctlsdirSeqHi(d) + 1n)));
    } else {
      return grpctlsdirWithSeqLo(d, lo);
    }
  }

  /** KeyUpdate installs the next traffic secret and restarts this direction at sequence zero. */
  // local
  function tlsDirRotate(d: GrpcTlsDir): GrpcTlsDir {
    const sec = tls.hkdfExpandLabel(grpctlsdirSecret(d), "traffic upd", "", 32n);
    return makeGrpctlsdir(
      sec,
      tls.hkdfExpandLabel(sec, "key", "", al_len(grpctlsdirKey(d))),
      tls.hkdfExpandLabel(sec, "iv", "", 12n),
      0n,
      0n
    );
  }

  /** XOR the TLS static IV and padded sequence number, both exactly twelve bytes. */
  // local
  function tlsNonceXor(iv: string, seq: string, i: bigint, acc: readonly string[]): string {
    if ((i < 0n)) {
      return bytesConcat(acc);
    } else {
      return tlsNonceXor(iv, seq, al_wrap((i - 1n)), cons(bytesByte((al_at(iv, i) ^ al_at(seq, i))), acc));
    }
  }

  /** Derive the nonce from the current direction's record sequence. */
  // local
  function tlsDirNonce(d: GrpcTlsDir): string {
    return tlsNonceXor(grpctlsdirIv(d), (u32Be(0n) + u32Be(grpctlsdirSeqHi(d)) + u32Be(grpctlsdirSeqLo(d))), 11n, null);
  }

  /** Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD. */
  // local
  /** @caps !io */
  function tlsRecordWrite(fd: bigint, d: GrpcTlsDir, typ: bigint, body: string, until: bigint): boolean {
    if ((!al_truthy(tlsDirLive(d)))) {
      return null;
    } else {
      const key = grpctlsdirKey(d);
      const nonce = tlsDirNonce(d);
      const header = (bytesByte(23n) + u16Be(771n) + u16Be(al_wrap((al_len(body) + 17n))));
      const inner = (body + bytesByte(typ));
      const wire = (header + (
        (al_len(key) === 16n)
          ? tls.aes128GcmEncrypt(key, nonce, header, inner)
          : tls.aeadEncrypt(key, nonce, header, inner)
      ));
      const left = tlsLeft(until);
      return (al_bool((!(left === 0n))) && al_equal(net.acrTcpWriteOpt(fd, wire, left), al_len(wire)));
    }
  }

  /** Emit one KeyUpdate under the old key; return the next write epoch only on success. */
  // local
  /** @caps !io */
  function tlsWriteUpdate(fd: bigint, d: GrpcTlsDir, request: boolean, until: bigint): GrpcTlsDir | null {
    if (al_truthy(tlsRecordWrite(fd, d, 22n, (bytesByte(24n) + u32Be((al_truthy(request) ? 257n : 256n))), until))) {
      return tlsDirRotate(d);
    } else {
      return null;
    }
  }

  /** Give each authenticated requested KeyUpdate priority over the next application record. */
  // local
  /** @caps (!io !actors) */
  function tlsWriteOwed(fd: bigint, d: GrpcTlsDir, until: bigint): GrpcTlsDir | null {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return d;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GrpcTlsPeerUpdated")) {
        const next = tlsWriteUpdate(fd, d, null, until);
        if ((next === null)) {
          return null;
        } else {
          return tlsWriteOwed(fd, next, until);
        }
      }
      return null;
    }
  }

  /** Chunk a transport write into TLS records, sharing the same deadline throughout. */
  // local
  /** @caps (!io !actors) */
  function tlsWriteData(fd: bigint, d: GrpcTlsDir, data: string, off: bigint, until: bigint): GrpcTlsDir | null {
    if ((off === al_len(data))) {
      return d;
    } else {
      const end = imin(al_len(data), al_wrap((off + 16384n)));
      const ready = tlsWriteOwed(fd, d, until);
      if (((!(ready === null)) &&
        al_truthy(tlsRecordWrite(fd, ready, 23n, al_sub(data, off, end), until)))) {
        return tlsWriteData(fd, tlsDirNext(ready), data, end, until);
      } else {
        return null;
      }
    }
  }

  /**
   * Serialize all writes and close_notify. A failed or partial record write closes the socket
   * without attempting another encrypted record at that record number.
   */
  // local
  /** @caps (!io !actors !try) */
  function tlsWriterLoop(fd: bigint, d: GrpcTlsDir | null, closed: boolean): string {
    const me = self();
    const __xar_msg = recv(); // recv-match
    if (false) {
      const next = ((d === null) ? null : tlsWriteData(fd, d, data, 0n, tlsUntil(ms)));
      const done = (((d === null) || (!(next === null))) ? closed : net.acrTcpClose(fd));
      if (al_truthy(grpcSend(reply, h2.h2trwriteres(me, ((next === null) ? null : al_len(data)))))) {
        return tlsWriterLoop(fd, next, done);
      } else {
        if ((next === null)) {
          null;
        } else {
          net.acrTcpClose(fd);
        }
        return sym("reply-failed");
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GrpcTlsKeyUpdate")) {
      const request = __xar_msg.requestPeer;
      return tlsWriterUpdate(fd, d, closed, request);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GrpcTlsPeerUpdated")) {
      return tlsWriterUpdate(fd, d, closed, null);
    }
    if (false) {
      grpcSend(reply, h2.h2trreadres(me, null));
      return tlsWriterLoop(fd, d, closed);
    }
    if (false) {
      const done = (
        (d === null)
          ? closed
          : (() => {
            tlsRecordWrite(fd, d, 21n, u16Be(256n), tlsUntil(500n));
            return net.acrTcpClose(fd);
          })()
      );
      grpcSend(reply, h2.h2trcloseres(me, done));
      if (al_truthy(done)) {
        return sym("closed");
      } else {
        throw new Error("TLS socket close unconfirmed");
      }
    }
    return tlsWriterLoop(fd, d, closed);
  }

  /** An explicit or peer-requested update follows the same failure-to-close rule as application writes. */
  // local
  /** @caps (!io !actors !try) */
  function tlsWriterUpdate(fd: bigint, d: GrpcTlsDir | null, closed: boolean, request: boolean): string {
    if ((d === null)) {
      return tlsWriterLoop(fd, null, closed);
    } else {
      const next = tlsWriteUpdate(fd, d, request, tlsUntil(1500n));
      return tlsWriterLoop(fd, next, ((next === null) ? net.acrTcpClose(fd) : null));
    }
  }

  /** Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time. */
  // local
  /** @caps !io */
  function tlsReadExact(fd: bigint, n: bigint, until: bigint, acc: readonly string[]): string | null {
    if ((n === 0n)) {
      return bytesConcat(reverse(acc));
    } else {
      const left = tlsLeft(until);
      const c = ((left === 0n) ? null : net.acrTcpReadOpt(fd, n, left));
      if (((c === null) || (al_len(c) === 0n))) {
        return null;
      } else {
        return tlsReadExact(fd, al_wrap((n - al_len(c))), until, cons(c, acc));
      }
    }
  }

  /** Remove authenticated padding and reject invalid inner types or oversized content. */
  // local
  function tlsInner(s: string, i: bigint): [bigint, string] | null {
    if ((i < 0n)) {
      return null;
    } else {
      const typ = al_at(s, i);
      if ((typ === 0n)) {
        return tlsInner(s, al_wrap((i - 1n)));
      } else if (((i <= 16384n) && ((typ === 23n) || ((i > 0n) && ((typ === 21n) || (typ === 22n)))))) {
        return cons(typ, al_sub(s, 0n, i));
      } else {
        return null;
      }
    }
  }

  /** Authenticate exactly one encrypted application-epoch record, keeping its type visible. */
  // local
  /** @caps !io */
  function tlsRecordRead(fd: bigint, d: GrpcTlsDir, until: bigint): [bigint, string] | null {
    const header = (al_truthy(tlsDirLive(d)) ? tlsReadExact(fd, 5n, until, null) : null);
    if (((header === null) || (!(al_at(header, 0n) === 23n)) || (!(rdU16(header, 1n) === 771n)))) {
      return null;
    } else {
      const n = rdU16(header, 3n);
      const wire = (((n >= 17n) && (n <= 16640n)) ? tlsReadExact(fd, n, until, null) : null);
      const key = grpctlsdirKey(d);
      const nonce = tlsDirNonce(d);
      const inner = ((wire === null) ? null : ((al_len(key) === 16n) ? tls.aes128GcmDecrypt(key, nonce, header, wire) : tls.aeadDecrypt(key, nonce, header, wire)));
      if ((inner === null)) {
        return null;
      } else {
        return tlsInner(inner, al_wrap((al_len(inner) - 1n)));
      }
    }
  }

  /** Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension. */
  // local
  function tlsTicketExtensions(msg: string, off: bigint, end: bigint): boolean {
    if ((off === end)) {
      return true;
    } else if ((al_wrap((off + 4n)) > end)) {
      return null;
    } else {
      return tlsTicketExtensions(msg, al_wrap((al_wrap((off + 4n)) + rdU16(msg, al_wrap((off + 2n))))), end);
    }
  }

  /** Tickets are deliberately not cached, but must still have well-formed vectors. */
  // local
  function tlsTicketOk(msg: string): boolean {
    const end = al_len(msg);
    return (
      (end >= 17n)
        ? (() => {
          const ticket = al_wrap((13n + al_at(msg, 12n)));
          return (
            (al_wrap((ticket + 2n)) <= end)
              ? (() => {
                const n = rdU16(msg, ticket);
                const ext = al_wrap((al_wrap((ticket + 2n)) + n));
                return (
                  (n > 0n)
                    ? (
                      (al_wrap((ext + 2n)) <= end)
                        ? (
                          (al_wrap((al_wrap((ext + 2n)) + rdU16(msg, ext))) === end)
                            ? tlsTicketExtensions(msg, al_wrap((ext + 2n)), end)
                            : null
                        )
                        : null
                    )
                    : null
                );
              })()
              : null
          );
        })()
        : null
    );
  }

  /** A bounded in-progress post-handshake message, with fragments held newest first. */
  export interface GrpcTlsPost {
    readonly parts: readonly string[];
    readonly have: bigint;
    readonly need: bigint;
  }

  /**
   * Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
   * queues exactly one write notification for each update_requested, never for an unrequested update.
   */
  // local
  /** @caps (!actors !try) */
  function tlsPostRead(d: GrpcTlsDir, body: string, off: bigint, p: GrpcTlsPost, client: boolean, writer: Pid<GrpcTlsCtl>): [GrpcTlsDir, GrpcTlsPost] | null {
    if ((off === al_len(body))) {
      return cons(d, p);
    } else {
      const have = grpctlspostHave(p);
      const need = grpctlspostNeed(p);
      const n = imin(al_wrap((need - have)), al_wrap((al_len(body) - off)));
      const end = al_wrap((off + n));
      const parts = cons(al_sub(body, off, end), grpctlspostParts(p));
      const total = al_wrap((have + n));
      if ((total < need)) {
        return cons(d, makeGrpctlspost(parts, total, need));
      } else if ((need === 4n)) {
        const hdr = bytesConcat(reverse(parts));
        const typ = al_at(hdr, 0n);
        const size = al_wrap((4n + (rdU32(hdr, 0n) & 16777215n)));
        if (((al_truthy(client) && (typ === 4n) && (size >= 17n) && (size <= 131850n)) ||
          ((typ === 24n) && (size === 5n)))) {
          return tlsPostRead(d, body, end, makeGrpctlspost([hdr], 4n, size), client, writer);
        } else {
          return null;
        }
      } else {
        const msg = bytesConcat(reverse(parts));
        const empty = makeGrpctlspost(null, 0n, 4n);
        if ((al_at(msg, 0n) === 4n)) {
          if (al_truthy(tlsTicketOk(msg))) {
            return tlsPostRead(d, body, end, empty, client, writer);
          } else {
            return null;
          }
        } else {
          const request = al_at(msg, 4n);
          if (((end === al_len(body)) &&
            (request <= 1n) &&
            ((request === 0n) || al_truthy(grpcSend(writer, GrpcTlsPeerUpdated()))))) {
            return cons(tlsDirRotate(d), empty);
          } else {
            return null;
          }
        }
      }
    }
  }

  /** Read through post-handshake records while reporting updates immediately, even without HTTP/2 data. */
  // local
  /** @caps (!io !actors !try) */
  function tlsReadData(fd: bigint, d: GrpcTlsDir, client: boolean, writer: Pid<GrpcTlsCtl>, until: bigint, p: GrpcTlsPost, budget: bigint): [GrpcTlsDir, string] | null {
    const r = ((budget > 0n) ? tlsRecordRead(fd, d, until) : null);
    if ((r === null)) {
      return null;
    } else {
      const next = tlsDirNext(d);
      const typ = head(r);
      const body = tail(r);
      if ((typ === 22n)) {
        const up = tlsPostRead(next, body, 0n, p, client, writer);
        if ((up === null)) {
          return null;
        } else {
          return tlsReadData(fd, head(up), client, writer, until, tail(up), al_wrap((budget - 1n)));
        }
      } else if ((!(grpctlspostHave(p) === 0n))) {
        return null;
      } else if (((typ === 23n) && (al_len(body) > 0n))) {
        return cons(next, body);
      } else if ((typ === 23n)) {
        return tlsReadData(fd, next, client, writer, until, p, al_wrap((budget - 1n)));
      } else if (al_equal(body, u16Be(256n))) {
        return cons(next, "");
      } else {
        return null;
      }
    }
  }

  /** Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. */
  // local
  /** @caps (!io !actors !try) */
  function tlsReaderLoop(fd: bigint, d: GrpcTlsDir, buf: string, client: boolean, writer: Pid<GrpcTlsCtl>): string {
    const me = self();
    const __xar_msg = recv(); // recv-match
    if (false) {
      const r = (
        (al_len(buf) > 0n)
          ? cons(d, buf)
          : tlsReadData(fd, d, client, writer, tlsUntil(ms), makeGrpctlspost(null, 0n, 4n), 32n)
      );
      if (((r === null) || (al_len(tail(r)) === 0n))) {
        grpcSend(reply, h2.h2trreadres(me, ((r === null) ? null : "")));
        return sym("input-ended");
      } else {
        const data = tail(r);
        const n = al_len(data);
        const take = ((maxBytes > 0n) ? imin(n, maxBytes) : n);
        if (al_truthy(grpcSend(reply, h2.h2trreadres(me, al_sub(data, 0n, take))))) {
          return tlsReaderLoop(fd, head(r), al_sub(data, take, n), client, writer);
        } else {
          return sym("reply-failed");
        }
      }
    }
    if (false) {
      grpcSend(reply, h2.h2trcloseres(me, true));
      return sym("closed");
    }
    if (false) {
      grpcSend(reply, h2.h2trwriteres(me, null));
      return tlsReaderLoop(fd, d, buf, client, writer);
    }
    return tlsReaderLoop(fd, d, buf, client, writer);
  }

  /**
   * Split a handshaken connection into disjoint read/write state. TLSConnection carries two Word64
   * structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
   */
  // local
  /** @caps (!io !actors !try) */
  function tlsSplit(conn: tls.Tlsconnection): [h2.H2transport, Pid<GrpcTlsCtl>] {
    const __xar_m = conn;
    if (false) {
      const c = makeGrpctlsdir(cs, ck, ci, al_at(cq, 1n), al_at(cq, 2n));
      const s = makeGrpctlsdir(ss, sk, si, al_at(sq, 1n), al_at(sq, 2n));
      const out = (al_truthy(client) ? c : s);
      const in_ = (al_truthy(client) ? s : c);
      const wp = spawn(
        (() => {
          return tlsWriterLoop(fd, out, null);
        }),
        null
      );
      const wCmd: Pid<h2.H2transportcmd> = wp;
      const wCtl: Pid<GrpcTlsCtl> = wp;
      const rCmd: Pid<h2.H2transportcmd> = spawn(
        (() => {
          return tlsReaderLoop(fd, in_, "", client, wCtl);
        }),
        null
      );
      return cons(h2.h2actortransport(rCmd, wCmd), wCtl);
    }
    return null;
  }

  /**
   * Consume an h2 TLS state with no outstanding write obligation. The immutable TLSConnection
   * cannot enforce affine ownership: never reuse it for TLS I/O or call this function twice on it.
   */
  /** @caps (!io !actors !try) */
  export function grpcH2TlsTransport(conn: tls.Tlsconnection): h2.H2transport | null {
    if ((al_equal(tls.acrTlsAlpn(conn), "h2") && (!al_truthy(tls.acrTlsUpdateOwed(conn))))) {
      return head(tlsSplit(conn));
    } else {
      const __xar_m = conn;
      if (false) {
        net.acrTcpClose(fd);
        return null;
      }
      return null;
    }
  }

  /**
   * Build a GrpcTlsLink from a handshaken connection, failing closed (closing the socket) unless the
   * negotiated ALPN protocol is exactly "h2".
   */
  // local
  /** @caps (!io !actors !try) */
  function tlsLink(conn: tls.Tlsconnection | null): GrpcTlsLink | null {
    if ((conn === null)) {
      return null;
    } else if ((!(al_equal(tls.acrTlsAlpn(conn), "h2")))) {
      tls.acrTlsClose(conn);
      return null;
    } else {
      const sp = tlsSplit(conn);
      return makeGrpctlslink(
        head(sp),
        tail(sp),
        tls.acrTlsCipher(conn),
        tls.acrTlsAlpn(conn),
        tls.acrTlsPeerCert(conn)
      );
    }
  }

  /**
   * Accept one TLS 1.3 connection on listener lfd with ALPN forced to "h2" (other acr-tls-accept-opts
   * options such as 'key-kind, 'cipher-pref, 'client-ca-pem, 'require-client-cert, 'timeout-ms apply);
   * nil on timeout, handshake failure, or a client that negotiated no ALPN.
   */
  /** @caps (!io !fs-ro !actors !try) */
  export function grpcH2StartTls(lfd: bigint, certDer: string, key: string, opts: ReadonlyMap<string, string>): GrpcTlsLink | null {
    return tlsLink(tls.acrTlsAcceptOpts(lfd, certDer, key, mapPut(opts, sym("alpn"), "h2")));
  }

  /**
   * Connect TLS 1.3 to host:port offering only ALPN "h2" (other acr-tls-connect-opts options such as
   * 'ca-pem, 'pin, 'cipher-pref and the mTLS client identity apply); nil unless "h2" was negotiated.
   */
  /** @caps (!io !fs-ro !actors !try) */
  export function grpcH2ConnectTls(host: string, port: bigint, sni: string, opts: ReadonlyMap<string, string>): GrpcTlsLink | null {
    return tlsLink(tls.acrTlsConnectOpts(host, port, sni, mapPut(opts, sym("alpn"), "h2")));
  }

  /** Ask a TLS link's writer to send a KeyUpdate (request-peer also asks the peer to rotate its keys). */
  /** @caps !actors */
  export function grpcH2TlsRekey(ctl: Pid<GrpcTlsCtl>, requestPeer: boolean): boolean {
    send(ctl, GrpcTlsKeyUpdate(requestPeer));
    return true;
  }

  /** Monitor an actor-backed transport's reader so a blocked read wakes if it exits. */
  // local
  /** @caps !actors */
  function trWatch(tr: h2.H2transport): boolean {
    const __xar_m = tr;
    if (false) {
      monitor(reader);
      return true;
    }
    return null;
  }

  /** Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error. */
  // local
  /** @caps (!io !actors) */
  function trRead(tr: h2.H2transport, maxBytes: bigint): string | null {
    const __xar_m = tr;
    if (false) {
      return net.acrTcpReadOpt(fd, maxBytes, -1n);
    }
    if (false) {
      const me: Pid<h2.H2transportreply> = self();
      send(reader, h2.h2trread(me, maxBytes, -1n));
      const __xar_msg = recv(); // recv-match
      if (false) {
        if (al_equal(from, reader)) {
          return data;
        }
      }
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        const p = head(tail(__xar_msg));
        if (al_equal(p, reader)) {
          return null;
        }
      }
      return null;
    }
    return null;
  }

  /** Write all bytes under one budget, treating a full writer mailbox as a transport failure. */
  // local
  /** @caps (!io !actors !try) */
  function trWriteAll(tr: h2.H2transport, data: string, tmo: bigint): boolean {
    const __xar_m = tr;
    if (false) {
      const w = net.acrTcpWriteOpt(fd, data, tmo);
      return (al_bool((!(w === null))) && al_bool((w >= al_len(data))));
    }
    if (false) {
      const me: Pid<h2.H2transportreply> = self();
      return (
        al_truthy(grpcSend(writer, h2.h2trwrite(me, data, tmo)))
          ? (() => {
            const w = (() => {
              const __xar_msg = recvTimeout(tmo); // recv-match
              if (__xar_msg === null) {
                return null;
              } else {
                const __xar_m_2 = __xar_msg[1];
                if (false) {
                  if (al_equal(from, writer)) {
                    return wrote;
                  }
                }
                return null;
              }
            })();
            return (al_bool((!(w === null))) && al_bool((w >= al_len(data))));
          })()
          : null
      );
    }
    return null;
  }

  /** Close the transport and report success only when its socket closure is confirmed. */
  // local
  /** @caps (!io !actors !try) */
  function trClose(tr: h2.H2transport): boolean {
    const __xar_m = tr;
    if (false) {
      return net.acrTcpClose(fd);
    }
    if (false) {
      const me: Pid<h2.H2transportreply> = self();
      const ok = (
        al_truthy(grpcSend(writer, h2.h2trclose(me)))
          ? (() => {
            const __xar_msg = recvTimeout(5000n); // recv-match
            if (__xar_msg === null) {
              return null;
            } else {
              const __xar_m_2 = __xar_msg[1];
              if (false) {
                if (al_equal(from, writer)) {
                  return res;
                }
              }
              return null;
            }
          })()
          : null
      );
      grpcSend(reader, h2.h2trclose(me));
      return ok;
    }
    return null;
  }

  /** Catch mailbox-full errors on control paths that must still release ownership. */
  // local
  /** @caps (!actors !try) */
  function grpcSend<M>(to_2: Pid<M>, msg: M): boolean {
    const r = xaTry(
      ((): boolean => {
        send(to_2, msg);
        return true;
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Decode frames, preserving the stream ID of a zero WINDOW_UPDATE for scoped validation. */
  // local
  function gsDecodeFrame(buf: string): h2.H2framedecoderes {
    if (((al_len(buf) >= 13n) &&
      (al_at(buf, 0n) === 0n) &&
      (rdU16(buf, 1n) === 4n) &&
      (al_at(buf, 3n) === 8n) &&
      ((rdU32(buf, 9n) & 2147483647n) === 0n))) {
      return h2.h2frameok(
        h2.makeH2frame(8n, al_at(buf, 4n), (rdU32(buf, 5n) & 2147483647n), al_sub(buf, 9n, 13n)),
        al_sub(buf, 13n, al_len(buf))
      );
    } else {
      return h2.acrH2DecodeFrame(buf, 16384n);
    }
  }

  /**
   * If a mailbox cannot take the terminal message, kill the coordinator so the manager's monitor closes
   * the transport exactly once (avoiding double-close on raw TCP fds).
   */
  // local
  /** @caps (!actors !try) */
  function gsReaderAbort(coord: Pid<GsMsg>): string {
    sup.exitActor(coord, sym("kill"));
    return sym("coord-unavailable");
  }

  /** Forward EOF or a protocol error, with an out-of-band teardown on mailbox failure. */
  // local
  /** @caps (!actors !try) */
  function gsReaderEnd(coord: Pid<GsMsg>, code: bigint, detail: string): string {
    if (al_truthy(grpcSend(coord, GsInEnd(code, detail)))) {
      return sym("input-ended");
    } else {
      return gsReaderAbort(coord);
    }
  }

  /** Deliver one frame at a time, aborting when the coordinator cannot keep up. */
  // local
  /** @caps (!io !actors !try) */
  function gsReaderLoop(tr: h2.H2transport, buf: string, coord: Pid<GsMsg>): string {
    const __xar_m = gsDecodeFrame(buf);
    if (false) {
      if ((!(al_truthy(grpcSend(coord, GsInFrame(frame, net.acrMonotonicNs())))))) {
        return gsReaderAbort(coord);
      } else {
        const __xar_msg = recvTimeout(20000n); // recv-match
        if (__xar_msg === null) {
          return gsReaderAbort(coord);
        } else {
          const __xar_m_2 = __xar_msg[1];
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "GsReadNext")) {
            return gsReaderLoop(tr, rest, coord);
          }
          if ((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null))))) {
            const p = head(tail(__xar_m_2));
            if (al_equal(p, coord)) {
              return sym("coord-down");
            }
          }
          return null;
        }
      }
    }
    if (false) {
      return gsReaderEnd(coord, code, detail);
    }
    if (false) {
      const chunk = trRead(tr, 65536n);
      if (((chunk === null) || (al_len(chunk) === 0n))) {
        return gsReaderEnd(coord, 0n, "eof");
      } else {
        return gsReaderLoop(tr, (buf + chunk), coord);
      }
    }
    return null;
  }

  /** Read and verify the 24-byte client connection preface, failing fast on the first mismatching byte. */
  // local
  /** @caps (!io !actors !try) */
  function gsReaderPreface(tr: h2.H2transport, buf: string, coord: Pid<GsMsg>): string {
    const pre = h2.acrH2Preface();
    const n = imin(al_len(buf), 24n);
    if ((!(al_equal(al_sub(buf, 0n, n), al_sub(pre, 0n, n))))) {
      return gsReaderEnd(coord, 1n, "invalid connection preface");
    } else if ((al_len(buf) >= 24n)) {
      return gsReaderLoop(tr, al_sub(buf, 24n, al_len(buf)), coord);
    } else {
      const chunk = trRead(tr, 65536n);
      if (((chunk === null) || (al_len(chunk) === 0n))) {
        return gsReaderEnd(coord, 0n, "eof");
      } else {
        return gsReaderPreface(tr, (buf + chunk), coord);
      }
    }
  }

  /** Per-stream initial receive window advertised in our SETTINGS. */
  // local
  function gsStreamWindow(): bigint {
    return 1048576n;
  }

  /** Connection receive window after our initial WINDOW_UPDATE. */
  // local
  function gsConnWindow(): bigint {
    return 16777216n;
  }

  /** Queued response bytes above which a streaming handler's emit waits for the peer. */
  // local
  function gsEmitBound(): bigint {
    return 1048576n;
  }

  /** Append wire bytes to the connection's output buffer. */
  // local
  /** @caps !e */
  function gsPush(st: GsConn, wire: string): GsConn {
    return gsconnWithWbuf(st, cons(wire, gsconnWbuf(st)));
  }

  /** Split an HPACK block into HEADERS + CONTINUATION frames no larger than max-frame. */
  // local
  function gsHeaderFrames(sid: bigint, block: string, off: bigint, maxFrame: bigint, es: boolean, first: boolean, acc: readonly string[]): string {
    const n = al_len(block);
    const take = imin(al_wrap((n - off)), maxFrame);
    const last = al_bool((al_wrap((off + take)) >= n));
    const flags = (((al_truthy(first) && al_truthy(es)) ? 1n : 0n) | (al_truthy(last) ? 4n : 0n));
    const frame = h2.acrH2EncodeFrame(
      (al_truthy(first) ? 1n : 9n),
      flags,
      sid,
      al_sub(block, off, al_wrap((off + take)))
    );
    const acc1 = cons(frame, acc);
    if (al_truthy(last)) {
      return bytesConcat(reverse(acc1));
    } else {
      return gsHeaderFrames(sid, block, al_wrap((off + take)), maxFrame, es, null, acc1);
    }
  }

  /** HPACK-encode pairs (advancing the encoder state in wire order) and queue the header frames. */
  // local
  /** @caps !e */
  function gsEmitHeaders(st: GsConn, sid: bigint, pairs: readonly [string, string][], es: boolean): GsConn {
    const enc = h2.acrH2HpackEncode(gsconnEnc(st), pairs, true);
    return gsPush(gsconnWithEnc(st, tail(enc)), gsHeaderFrames(sid, head(enc), 0n, gsconnPeerMaxFrame(st), es, true, null));
  }

  /** Validated custom trailer pairs from handler metadata (same rules as client metadata). */
  // local
  function gsCustomPairs(md: ReadonlyMap<string, string>): readonly [string, string][] {
    return mdToWire(md, mapKeys(md), null);
  }

  /** Trailer pairs carrying grpc-status, an optional percent-encoded grpc-message, and custom metadata. */
  // local
  function gsStatusPairs(status: bigint, message: string, md: ReadonlyMap<string, string>): readonly [string, string][] {
    const base = (
      (al_len(message) === 0n)
        ? [cons("grpc-status", al_str(status))]
        : [cons("grpc-status", al_str(status)), cons("grpc-message", grpcPctEncode(message))]
    );
    return append(base, gsCustomPairs(md));
  }

  /** Initial response header pairs for a gRPC response. */
  // local
  function gsRespPairs(): readonly [string, string][] {
    return [
      cons(":status", "200"),
      cons("content-type", "application/grpc"),
      cons("grpc-accept-encoding", "identity")
    ];
  }

  /** Tell a waiting streaming handler whether its emit succeeded. */
  // local
  /** @caps !actors */
  function gsAck(w: [Pid<GsAck>, bigint] | null, ok: boolean): boolean {
    if ((w === null)) {
      null;
    } else {
      send(head(w), GsAckOk(tail(w), ok));
    }
    return true;
  }

  /** Forget stream sid: cancel its handler watcher and release any waiting emit. */
  // local
  /** @caps (!actors !e) */
  function gsDrop(st: GsConn, sid: bigint): GsConn {
    const ss = gsconnStreams(st);
    if ((!ss.has(sid))) {
      return st;
    } else {
      const s = ss.get(sid);
      const w = gsstreamWatcher(s);
      if ((w === null)) {
        null;
      } else {
        send(w, GsWatchCancel());
      }
      gsAck(gsstreamWaiter(s), null);
      return gsconnWithStreams(st, mapDel(ss, sid));
    }
  }

  /** Reset stream sid with err-code and forget it. */
  // local
  /** @caps (!actors !e) */
  function gsReset(st: GsConn, sid: bigint, errCode: bigint): GsConn {
    return gsDrop(gsPush(st, h2.acrH2FrameRstStream(sid, errCode)), sid);
  }

  /** Send an HTTP-level error response (no gRPC status) and end the stream. */
  // local
  /** @caps !e */
  function gsHttpError(st: GsConn, sid: bigint, status: bigint): GsConn {
    return gsEmitHeaders(st, sid, [cons(":status", al_str(status)), cons("content-type", "text/plain")], true);
  }

  /** Send a trailers-only gRPC response (HEADERS with :status 200, grpc-status and END_STREAM). */
  // local
  /** @caps !e */
  function gsTrailersOnly(st: GsConn, sid: bigint, status: bigint, message: string, md: ReadonlyMap<string, string>): GsConn {
    return gsEmitHeaders(st, sid, append(gsRespPairs(), gsStatusPairs(status, message, md)), true);
  }

  /**
   * Reject a new stream before its body: answer with a trailers-only status, and when the client is
   * still sending, reset with NO_ERROR so it stops (the stream is then forgotten).
   */
  // local
  /** @caps (!actors !e) */
  function gsReject(st: GsConn, sid: bigint, es: boolean, status: bigint, message: string): GsConn {
    const st1 = gsTrailersOnly(st, sid, status, message, new Map());
    return gsDrop((al_truthy(es) ? st1 : gsPush(st1, h2.acrH2FrameRstStream(sid, 0n))), sid);
  }

  /** Reject with an HTTP status (405, 415) in the same way. */
  // local
  /** @caps (!actors !e) */
  function gsRejectHttp(st: GsConn, sid: bigint, es: boolean, status: bigint): GsConn {
    const st1 = gsHttpError(st, sid, status);
    return gsDrop((al_truthy(es) ? st1 : gsPush(st1, h2.acrH2FrameRstStream(sid, 0n))), sid);
  }

  /** Store an updated stream record. */
  // local
  /** @caps !e */
  function gsPut(st: GsConn, sid: bigint, s: GsStream): GsConn {
    return gsconnWithStreams(st, mapPut(gsconnStreams(st), sid, s));
  }

  /**
   * Largest DATA payload sent per frame, whatever SETTINGS_MAX_FRAME_SIZE the peer allows, so one frame
   * can never overshoot the per-iteration drain cap.
   */
  // local
  function gsDataFrameMax(): bigint {
    return 16384n;
  }

  /** Send one DATA frame for stream s when windows allow, returning the updated connection and stream. */
  // local
  /** @caps !e */
  function gsSendOne(st: GsConn, sid: bigint, s: GsStream): GsPass {
    const out = gsstreamOut(s);
    if ((out === null)) {
      return makeGspass(st, null);
    } else {
      const head_2 = head(out);
      const off = gsstreamOutOff(s);
      const rem = al_wrap((al_len(head_2) - off));
      const avail = imin(imin(gsconnConnSendWin(st), gsstreamSendWin(s)), imin(imin(gsconnPeerMaxFrame(st), gsDataFrameMax()), rem));
      if ((avail <= 0n)) {
        return makeGspass(st, null);
      } else {
        const noff = al_wrap((off + avail));
        const done = al_bool((noff >= al_len(head_2)));
        const s1 = makeGsstream(
          gsstreamPath(s),
          gsstreamHeaders(s),
          gsstreamChunks(s),
          gsstreamRecvBytes(s),
          gsstreamRecvWin(s),
          gsstreamUnacked(s),
          gsstreamRemoteClosed(s),
          gsstreamWatcher(s),
          al_wrap((gsstreamSendWin(s) - avail)),
          gsstreamRespStarted(s),
          (al_truthy(done) ? tail(out) : out),
          (al_truthy(done) ? 0n : noff),
          al_wrap((gsstreamOutBytes(s) - avail)),
          gsstreamTrailers(s),
          gsstreamFinished(s),
          gsstreamWaiter(s),
          gsstreamDeadline(s),
          gsstreamRxAt(s)
        );
        const st1 = gsPush(gsBump(gsconnWithConnSendWin(st, al_wrap((gsconnConnSendWin(st) - avail)))), h2.acrH2EncodeFrame(0n, 0n, sid, al_sub(head_2, off, noff)));
        return makeGspass(gsPut(st1, sid, s1), true);
      }
    }
  }

  /**
   * After DATA progress: release an emit waiter below the bound, and once all bytes are out send
   * the pending trailers with END_STREAM and forget the (now closed) stream.
   */
  // local
  /** @caps (!actors !e) */
  function gsStreamTail(st: GsConn, sid: bigint): GsConn {
    const ss = gsconnStreams(st);
    if ((!ss.has(sid))) {
      return st;
    } else {
      const s = ss.get(sid);
      const w = gsstreamWaiter(s);
      const s1 = (
        ((!(w === null)) && (gsstreamOutBytes(s) < gsEmitBound()))
          ? (() => {
            gsAck(w, true);
            return gsstreamWithWaiter(s, null);
          })()
          : s
      );
      const st1 = gsPut(st, sid, s1);
      const trl = gsstreamTrailers(s1);
      if (((gsstreamOut(s1) === null) && (!(trl === null)))) {
        return gsDrop(gsEmitHeaders(st1, sid, trl, true), sid);
      } else {
        return st1;
      }
    }
  }

  /** One round-robin pass sending at most one DATA frame per stream in sids. */
  // local
  /** @caps (!actors !e) */
  function gsDrainPass(st: GsConn, sids: readonly bigint[], progressed: boolean): GsPass {
    if ((sids === null)) {
      return makeGspass(st, progressed);
    } else {
      const sid = head(sids);
      const ss = gsconnStreams(st);
      if ((!ss.has(sid))) {
        return gsDrainPass(st, tail(sids), progressed);
      } else {
        const r = gsSendOne(st, sid, ss.get(sid));
        const st1 = gsStreamTail(gspassSt(r), sid);
        return gsDrainPass(st1, tail(sids), (al_truthy(progressed) ? progressed : gspassProgressed(r)));
      }
    }
  }

  /**
   * Most response DATA bytes queued by one drain, so the coordinator returns to its loop (deadlines,
   * resets, window updates) between socket writes to a slow reader.
   */
  // local
  function gsDrainCap(): bigint {
    return 1048576n;
  }

  /** Drain passes until nothing progresses or gs-drain-cap bytes left the connection window since win0. */
  // local
  /** @caps (!actors !e) */
  function gsDrainFrom(st: GsConn, win0: bigint): GsConn {
    const r = gsDrainPass(st, mapKeys(gsconnStreams(st)), null);
    if ((al_truthy(gspassProgressed(r)) &&
      (al_wrap((win0 - gsconnConnSendWin(gspassSt(r)))) < gsDrainCap()))) {
      return gsDrainFrom(gspassSt(r), win0);
    } else {
      return gspassSt(r);
    }
  }

  /** Send queued DATA round-robin until everything is out, the windows block, or the drain cap is hit. */
  // local
  /** @caps (!actors !e) */
  function gsDrain(st: GsConn): GsConn {
    return gsDrainFrom(st, gsconnConnSendWin(st));
  }

  /** True when some stream still has queued DATA the current windows allow sending. */
  // local
  /** @caps !e */
  function gsSendableP(st: GsConn, ks: readonly bigint[]): boolean {
    if (((ks === null) || (gsconnConnSendWin(st) <= 0n))) {
      return null;
    } else if (al_truthy((() => {
      const s = gsconnStreams(st).get(head(ks));
      return (al_bool((!(gsstreamOut(s) === null))) && al_bool((gsstreamSendWin(s) > 0n)));
    })())) {
      return true;
    } else {
      return gsSendableP(st, tail(ks));
    }
  }

  /** Queue one encoded gRPC message on stream sid, sending the response HEADERS first if needed. */
  // local
  /** @caps !e */
  function gsQueueMsg(st: GsConn, sid: bigint, s: GsStream, wire: string): GsConn {
    const st1 = (al_truthy(gsstreamRespStarted(s)) ? st : gsEmitHeaders(st, sid, gsRespPairs(), null));
    const s1 = makeGsstream(
      gsstreamPath(s),
      gsstreamHeaders(s),
      gsstreamChunks(s),
      gsstreamRecvBytes(s),
      gsstreamRecvWin(s),
      gsstreamUnacked(s),
      gsstreamRemoteClosed(s),
      gsstreamWatcher(s),
      gsstreamSendWin(s),
      true,
      append(gsstreamOut(s), [wire]),
      gsstreamOutOff(s),
      al_wrap((gsstreamOutBytes(s) + al_len(wire))),
      gsstreamTrailers(s),
      gsstreamFinished(s),
      gsstreamWaiter(s),
      gsstreamDeadline(s),
      gsstreamRxAt(s)
    );
    return gsPut(st1, sid, s1);
  }

  /** Handle a streamed message from a server-streaming handler. */
  // local
  /** @caps (!actors !e) */
  function gsOnEmit(st: GsConn, sid: bigint, data: string, replyTo: Pid<GsAck>, token: bigint): GsConn {
    const ss = gsconnStreams(st);
    const waiter = cons(replyTo, token);
    if (((!ss.has(sid)) ||
      al_truthy(gsstreamFinished(ss.get(sid))) ||
      (!(gsstreamWaiter(ss.get(sid)) === null)))) {
      gsAck(waiter, null);
      return st;
    } else if ((al_len(data) > grpcserveroptsMaxSend(gsconnOpts(st)))) {
      gsAck(waiter, null);
      return gsOnFinish(st, sid, 8n, "response message exceeds max send message size", "", null, new Map());
    } else {
      const __xar_m = pb.grpcEncodeFrame(null, data);
      if (false) {
        gsAck(waiter, null);
        return gsOnFinish(st, sid, 8n, "response message exceeds gRPC framing limit", "", null, new Map());
      }
      if (false) {
        const st1 = gsQueueMsg(st, sid, ss.get(sid), wire);
        const s1 = gsconnStreams(st1).get(sid);
        const st2 = gsPut(st1, sid, gsstreamWithWaiter(s1, waiter));
        return gsDrain(st2);
      }
      return null;
    }
  }

  /**
   * Handle a handler's final status: the first one wins; unary success sends HEADERS + DATA + trailers,
   * and any status before response headers becomes a trailers-only response.
   */
  // local
  /** @caps (!actors !e) */
  function gsOnFinish(st: GsConn, sid: bigint, status: bigint, message: string, payload: string, unary: boolean, md: ReadonlyMap<string, string>): GsConn {
    const ss = gsconnStreams(st);
    if (((!ss.has(sid)) || al_truthy(gsstreamFinished(ss.get(sid))))) {
      return st;
    } else {
      const tooBig = (
        al_truthy(unary)
          ? (al_bool((status === 0n)) && al_bool((al_len(payload) > grpcserveroptsMaxSend(gsconnOpts(st)))))
          : null
      );
      const framed = (
        (al_truthy(unary) && (status === 0n) && (!al_truthy(tooBig)))
          ? (() => {
            const __xar_m = pb.grpcEncodeFrame(null, payload);
            if (false) {
              return w;
            }
            if (false) {
              return null;
            }
            return null;
          })()
          : ""
      );
      const status1 = ((al_truthy(tooBig) || (framed === null)) ? 8n : status);
      const message1 = (al_truthy(tooBig) ? "response exceeds max send message size" : ((framed === null) ? "response exceeds gRPC framing limit" : message));
      const wire = ((framed === null) ? "" : framed);
      const st1 = gsBump(((al_len(wire) > 0n) ? gsQueueMsg(st, sid, ss.get(sid), wire) : st));
      const s1 = gsconnStreams(st1).get(sid);
      if (((!al_truthy(gsstreamRespStarted(s1))) && (gsstreamOut(s1) === null))) {
        return gsDrop(gsTrailersOnly(st1, sid, status1, message1, md), sid);
      } else {
        return gsDrain(gsPut(st1, sid, gsstreamWithFinished(gsstreamWithTrailers(s1, gsStatusPairs(status1, message1, md)), true)));
      }
    }
  }

  /** Run a unary handler in its actor and report its final status and payload. */
  // local
  /** @caps (!io !actors !e) */
  function gsRunUnary(coord: Pid<GsMsg>, sid: bigint, f: ((a0: string, a1: ReadonlyMap<string, string>) => GrpcReply), req: string, md: ReadonlyMap<string, string>): boolean {
    const r = f(req, md);
    send(
      coord,
      GsFinish(
        sid,
        grpcreplyStatus(r),
        grpcreplyMessage(r),
        grpcreplyPayload(r),
        true,
        grpcreplyTrailers(r)
      )
    );
    return true;
  }

  /** Run a server-streaming handler in its actor with a synchronous emit, then report its final status. */
  // local
  /** @caps (!io !actors !e) */
  function gsRunStream(coord: Pid<GsMsg>, sid: bigint, f: ((a0: string, a1: ReadonlyMap<string, string>, a2: GrpcEmitter) => GrpcStatus), req: string, md: ReadonlyMap<string, string>): boolean {
    const me: Pid<GsAck> = self();
    const r = f(req, md, makeGrpcemitter(coord, sid, me));
    send(
      coord,
      GsFinish(sid, grpcstatusStatus(r), grpcstatusMessage(r), "", null, grpcstatusTrailers(r))
    );
    return true;
  }

  /**
   * Run a typed unary handler for stream sid, for a GsDispatchOf thunk: !e publishes the handler's
   * capabilities, so a typed server dispatches its methods with no dynamic call at all.
   */
  /** @caps (!io !actors !e) */
  export function grpcDispatchUnary(coord: Pid<GsMsg>, sid: bigint, f: ((a0: string, a1: ReadonlyMap<string, string>) => GrpcReply), req: string, md: ReadonlyMap<string, string>): boolean {
    return gsRunUnary(coord, sid, f, req, md);
  }

  /** Run a typed server-streaming handler for stream sid, for a GsDispatchOf thunk. */
  /** @caps (!io !actors !e) */
  export function grpcDispatchStream(coord: Pid<GsMsg>, sid: bigint, f: ((a0: string, a1: ReadonlyMap<string, string>, a2: GrpcEmitter) => GrpcStatus), req: string, md: ReadonlyMap<string, string>): boolean {
    return gsRunStream(coord, sid, f, req, md);
  }

  /** Discard acknowledgements from earlier emits without extending the current wait. */
  // local
  /** @caps (!io !actors) */
  function gsAwaitEmit(coord: Pid<GsMsg>, sid: bigint, token: bigint, until: bigint): boolean {
    const left = msUntil(until, net.acrMonotonicNs());
    if ((left === 0n)) {
      send(coord, GsEmitCancel(sid, token));
      return null;
    } else {
      const __xar_msg = recvTimeout(left); // recv-match
      if (__xar_msg === null) {
        send(coord, GsEmitCancel(sid, token));
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsAckOk")) {
          const tok = __xar_m.token;
          const ok = __xar_m.ok;
          if ((tok === token)) {
            return ok;
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsAckOk")) {
          return gsAwaitEmit(coord, sid, token, until);
        }
        return null;
      }
    }
  }

  /** Wait for this emit only. Timeout retracts its waiter by terminating the stream if still pending. */
  /** @caps (!io !actors) */
  export function grpcEmit(em: GrpcEmitter, msg: string): boolean {
    const coord = grpcemitterCoord(em);
    const sid = grpcemitterSid(em);
    const token = net.acrMonotonicNs();
    send(coord, GsEmit(sid, msg, grpcemitterMe(em), token));
    return gsAwaitEmit(coord, sid, token, al_wrap((token + 60000000000n)));
  }

  /**
   * Run the method registered at path (unary or server-streaming) for stream sid.
   * A legacy untyped route table publishes no handler effects, so this adapter, and only this
   * adapter, pays for the dynamic call; grpc-server-dispatch wraps it into a GsDispatchOf thunk.
   */
  // local
  /** @caps (!io !actors !dyn) */
  function gsRunHandler(coord: Pid<GsMsg>, sid: bigint, routes: GrpcRoutes, path: string, req: string, md: ReadonlyMap<string, string>): boolean {
    if (grpcroutesUnary(routes).has(path)) {
      return gsRunUnary(coord, sid, grpcroutesUnary(routes).get(path), req, md);
    } else {
      return gsRunStream(coord, sid, grpcroutesStream(routes).get(path), req, md);
    }
  }

  /**
   * Dispatch thunk of a legacy untyped route table, instantiated at !e = !dyn: the connection engine
   * itself stays free of dynamic calls, and only this closure carries the untyped handlers.
   */
  // local
  /** @caps (!io !actors !dyn) */
  function gsLegacyDispatch(routes: GrpcRoutes): GsDispatchOf {
    return ((coord: Pid<GsMsg>, sid: bigint, path: string, req: string, md: ReadonlyMap<string, string>): boolean => {
      return gsRunHandler(coord, sid, routes, path, req, md);
    });
  }

  /**
   * Kill the handler and exit only once it is really gone (a handler in dirty I/O dies late), so the
   * watcher's exit, which frees the coordinator's in-flight slot, never precedes the handler's.
   */
  // local
  /** @caps (!actors !try) */
  function gsKillHandler(hp: Pid<GsAck>): string {
    sup.exitActor(hp, sym("kill"));
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      if (al_equal(p, hp)) {
        return sym("cancelled");
      }
    }
    return null;
  }

  /** Translate handler crashes and cancel the handler if its stream or coordinator goes away. */
  // local
  /** @caps (!actors !try) */
  function gsWatch(coord: Pid<GsMsg>, sid: bigint, hp: Pid<GsAck>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GsHandlerFin")) {
      return sym("done");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GsWatchCancel")) {
      return gsKillHandler(hp);
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      if (al_equal(p, coord)) {
        return gsKillHandler(hp);
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      if (al_equal(p, hp)) {
        if (al_truthy(grpcSend(coord, GsFinish(sid, 2n, "handler crashed", "", null, new Map())))) {
          null;
        } else {
          sup.exitActor(coord, sym("kill"));
        }
        return sym("crashed");
      }
    }
    return null;
  }

  /** Spawn a watcher that spawns, monitors and supervises the handler actor for stream sid. */
  // local
  /** @caps (!io !actors !e !try) */
  function gsSpawnHandler(coord: Pid<GsMsg>, sid: bigint, dispatch: GsDispatchOf, path: string, req: string, md: ReadonlyMap<string, string>): Pid<GsWatchMsg> {
    return spawn(
      (() => {
        const wme: Pid<GsWatchMsg> = self();
        const hp: Pid<GsAck> = spawn(
          (() => {
            dispatch(coord, sid, path, req, md);
            send(wme, GsHandlerFin());
            return sym("done");
          }),
          null
        );
        monitor(hp);
        monitor(coord);
        return gsWatch(coord, sid, hp);
      }),
      null
    );
  }

  /**
   * Handler metadata: request headers with "-bin" values decoded, client-sent grpc-peer-cert-bin
   * removed, and the verified mTLS client certificate (DER) added under grpc-peer-cert-bin.
   */
  // local
  /** @caps !e */
  function gsHandlerMd(st: GsConn, hdrs: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    const md = mdDecode(mapDel(mapDel(hdrs, "grpc-peer-cert-bin"), "grpc-peer-cert"));
    if ((al_len(gsconnPeerCert(st)) === 0n)) {
      return md;
    } else {
      return mapPut(md, "grpc-peer-cert-bin", gsconnPeerCert(st));
    }
  }

  /**
   * Calculate one RPC deadline from the first HEADERS, including the configured server cap.
   * Clamps effective duration to 1_000_000_000 ms (~11.5 days) so ns conversion never wraps i64.
   */
  // local
  /** @caps !e */
  function gsDeadline(st: GsConn, hdrs: ReadonlyMap<string, string>, atNs: bigint): bigint {
    const cap = grpcserveroptsMaxHandlerMs(gsconnOpts(st));
    const tmo = (hdrs.has("grpc-timeout") ? grpcParseTimeout(hdrs.get("grpc-timeout")) : -1n);
    const eff0 = ((tmo < 0n) ? ((cap > 0n) ? cap : -1n) : ((cap > 0n) ? imin(cap, tmo) : tmo));
    const eff = ((eff0 > 1000000000n) ? 1000000000n : eff0);
    if ((eff < 0n)) {
      return 0n;
    } else {
      return al_wrap((atNs + al_wrap((eff * 1000000n))));
    }
  }

  /** Detect expiration without treating the zero sentinel as an elapsed deadline. */
  // local
  function gsExpiredP(s: GsStream, now: bigint): boolean {
    return (al_bool((gsstreamDeadline(s) > 0n)) && al_bool((gsstreamDeadline(s) <= now)));
  }

  /** Drop unsent DATA at expiration. Reset if sending trailers would leave a partial gRPC message. */
  // local
  /** @caps (!actors !e) */
  function gsExpire(st: GsConn, sid: bigint, s: GsStream): GsConn {
    if ((!al_truthy(gsstreamRespStarted(s)))) {
      return gsReject(st, sid, gsstreamRemoteClosed(s), 4n, "deadline exceeded");
    } else if ((gsstreamOutOff(s) > 0n)) {
      return gsReset(st, sid, 8n);
    } else {
      return gsDrop(gsEmitHeaders(st, sid, gsStatusPairs(4n, "deadline exceeded", new Map()), true), sid);
    }
  }

  /**
   * Validate a complete request body: exactly one uncompressed message within max-recv is required
   * (anything else is INTERNAL or RESOURCE_EXHAUSTED), then the handler actor starts unless max-streams
   * handlers (cancelled ones included) are still live, which keeps rapid resets bounded.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsDispatchBody(st: GsConn, sid: bigint, s0: GsStream, body: string): GsConn {
    const __xar_m = pb.grpcDecodeStream(body);
    if (false) {
      return gsDrop(gsTrailersOnly(st, sid, 13n, ("malformed grpc request frame: " + e), new Map()), sid);
    }
    if (false) {
      if ((!(al_len(frames) === 1n))) {
        return gsDrop(gsTrailersOnly(st, sid, 13n, ("unary request must carry exactly one message, got " + al_str(al_len(frames))), new Map()), sid);
      } else if (al_truthy(pb.grpcframeCompressed(head(frames)))) {
        return gsDrop(gsTrailersOnly(st, sid, 13n, "compressed message without grpc-encoding", new Map()), sid);
      } else if ((al_len(pb.grpcframePayload(head(frames))) > grpcserveroptsMaxRecv(gsconnOpts(st)))) {
        return gsDrop(gsTrailersOnly(st, sid, 8n, "request exceeds max receive message size", new Map()), sid);
      } else if ((al_len(gsconnWatchers(st)) >= grpcserveroptsMaxStreams(gsconnOpts(st)))) {
        return gsDrop(gsTrailersOnly(st, sid, 14n, "too many in-flight handlers", new Map()), sid);
      } else {
        const md = gsHandlerMd(st, gsstreamHeaders(s0));
        if (al_truthy(gsExpiredP(s0, net.acrMonotonicNs()))) {
          return gsExpire(st, sid, s0);
        } else {
          const w = gsSpawnHandler(self(), sid, gsconnRoutesDispatch(st), gsstreamPath(s0), pb.grpcframePayload(head(frames)), md);
          monitor(w);
          return gsPut(gsBump(gsconnWithWatchers(st, mapPut(gsconnWatchers(st), w, true))), sid, gsstreamWithWatcher(s0, w));
        }
      }
    }
    return null;
  }

  /**
   * Dispatch a stream whose request is complete; only a started handler counts as idle-budget progress,
   * so malformed or empty requests cannot keep a connection alive.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsDispatch(st: GsConn, sid: bigint, s: GsStream): GsConn {
    if (al_truthy(gsExpiredP(s, net.acrMonotonicNs()))) {
      return gsExpire(st, sid, s);
    } else {
      return gsDispatchBody(st, sid, gsstreamWithChunks(s, null), bytesConcat(reverse(gsstreamChunks(s))));
    }
  }

  /** Connection-specific header names forbidden in HTTP/2 (RFC 9113 Section 8.2.2). */
  // local
  function connSpecificP(k: string): boolean {
    return (
      al_equal(k, "connection") ||
      (
        al_equal(k, "keep-alive") ||
        (
          al_equal(k, "proxy-connection") ||
          (al_equal(k, "transfer-encoding") || al_equal(k, "upgrade"))
        )
      )
    );
  }

  /** True when a header value holds no NUL, CR or LF byte. */
  // local
  function hvOkLoop(v: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const c = al_at(v, i);
      return (al_bool((c === 0n)) || (al_bool((c === 10n)) || al_bool((c === 13n))));
    })())) {
      return null;
    } else {
      return hvOkLoop(v, al_wrap((i + 1n)), n);
    }
  }

  /** True for ASCII SP or HTAB. */
  // local
  function wsByteP(c: bigint): boolean {
    return (al_bool((c === 32n)) || al_bool((c === 9n)));
  }

  /**
   * RFC 9113 Section 8.2.1 field value check: no NUL, CR or LF anywhere and no leading or trailing
   * SP or HTAB.
   */
  // local
  function hvOk(v: string): boolean {
    const n = al_len(v);
    return (
      al_truthy(hvOkLoop(v, 0n, n))
        ? (
          al_bool((n === 0n)) ||
          al_bool((!(al_truthy(wsByteP(al_at(v, 0n))) || al_truthy(wsByteP(al_at(v, al_wrap((n - 1n))))))))
        )
        : null
    );
  }

  /** True when a header name holds no uppercase, control, space, DEL, non-ASCII or colon byte. */
  // local
  function hnOkLoop(k: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const c = al_at(k, i);
      return (
        al_bool((c <= 32n)) ||
        (al_bool((c >= 127n)) || ((al_bool((c >= 65n)) && al_bool((c <= 90n))) || al_bool((c === 58n))))
      );
    })())) {
      return null;
    } else {
      return hnOkLoop(k, al_wrap((i + 1n)), n);
    }
  }

  /** A failed header validation result carrying detail d. */
  // local
  function makeGsreqhdrsErr(ps: ReadonlyMap<string, string>, hs: ReadonlyMap<string, string>, d: string): GsReqHdrs {
    return makeGsreqhdrs(d, ps, hs);
  }

  /** Join each field once, in wire order, keeping cookies' distinct HTTP/2 separator. */
  // local
  function gsJoinHdrs(frags: ReadonlyMap<string, readonly string[]>, ks: readonly string[], out: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    if ((ks === null)) {
      return out;
    } else {
      const k = head(ks);
      const parts = frags.get(k);
      return gsJoinHdrs(frags, tail(ks), mapPut(out, k, bytesConcat(reverse(parts))));
    }
  }

  /** Validate decoded fields in wire order; hold duplicates as fragments until the entire list is valid. */
  // local
  function gsParseHdrs(pairs: readonly [string, string][], trailersP: boolean, seenReg: boolean, r: GsReqHdrs, frags: ReadonlyMap<string, readonly string[]>): GsReqHdrs {
    if ((pairs === null)) {
      return gsreqhdrsWithHeaders(
        r,
        (al_truthy(trailersP) ? new Map() : gsJoinHdrs(frags, mapKeys(frags), new Map()))
      );
    } else {
      const k = head(head(pairs));
      const v = tail(head(pairs));
      const ps = gsreqhdrsPseudo(r);
      const hs = gsreqhdrsHeaders(r);
      if ((al_len(k) === 0n)) {
        return makeGsreqhdrsErr(ps, hs, "empty header name");
      } else if ((!al_truthy(hvOk(v)))) {
        return makeGsreqhdrsErr(ps, hs, "invalid header value");
      } else if ((al_at(k, 0n) === 58n)) {
        if (al_truthy(trailersP)) {
          return makeGsreqhdrsErr(ps, hs, "pseudo-header in trailers");
        } else if (al_truthy(seenReg)) {
          return makeGsreqhdrsErr(ps, hs, "pseudo-header after regular header");
        } else if ((!(al_equal(k, ":method") ||
          al_equal(k, ":scheme") ||
          al_equal(k, ":path") ||
          al_equal(k, ":authority")))) {
          return makeGsreqhdrsErr(ps, hs, ("unknown pseudo-header " + k));
        } else if (ps.has(k)) {
          return makeGsreqhdrsErr(ps, hs, ("duplicate pseudo-header " + k));
        } else {
          return gsParseHdrs(tail(pairs), trailersP, null, gsreqhdrsWithPseudo(r, mapPut(ps, k, v)), frags);
        }
      } else if ((!(al_truthy(hnOkLoop(k, 0n, al_len(k)))))) {
        return makeGsreqhdrsErr(ps, hs, "invalid header name");
      } else if (al_truthy(connSpecificP(k))) {
        return makeGsreqhdrsErr(ps, hs, ("connection-specific header " + k));
      } else if ((al_equal(k, "te") && (!(al_equal(v, "trailers"))))) {
        return makeGsreqhdrsErr(ps, hs, "te other than trailers");
      } else {
        const prev = al_map_get_or(frags, k, null);
        const parts = ((prev === null) ? [v] : cons(v, cons((al_equal(k, "cookie") ? "; " : ", "), prev)));
        return gsParseHdrs(tail(pairs), trailersP, true, r, (al_truthy(trailersP) ? frags : mapPut(frags, k, parts)));
      }
    }
  }

  /** Check required request pseudo-headers after parsing (RFC 9113 Section 8.3.1). */
  // local
  function gsReqHdrs(pairs: readonly [string, string][]): GsReqHdrs {
    const r = gsParseHdrs(pairs, null, null, makeGsreqhdrs("", new Map(), new Map()), new Map());
    const ps = gsreqhdrsPseudo(r);
    if ((!(al_equal(gsreqhdrsErr(r), "")))) {
      return r;
    } else if ((!(ps.has(":method") && ps.has(":scheme") && ps.has(":path")))) {
      return gsreqhdrsWithErr(r, "missing required pseudo-header");
    } else if (((al_len(ps.get(":method")) === 0n) ||
      (al_len(ps.get(":scheme")) === 0n) ||
      (al_len(ps.get(":path")) === 0n))) {
      return gsreqhdrsWithErr(r, "empty required pseudo-header");
    } else {
      return r;
    }
  }

  /**
   * Open a validated new stream: answer HTTP and gRPC protocol errors at once, otherwise record it
   * (dispatching immediately when the HEADERS already ended the stream).
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsOpenStream(st: GsConn, sid: bigint, pairs: readonly [string, string][], es: boolean, atNs: bigint): GsConn {
    const r = gsReqHdrs(pairs);
    const ps = gsreqhdrsPseudo(r);
    const hs = gsreqhdrsHeaders(r);
    const path = al_map_get_or(ps, ":path", "");
    const tmoS = al_map_get_or(hs, "grpc-timeout", "");
    const enc = al_map_get_or(hs, "grpc-encoding", "identity");
    if ((!(al_equal(gsreqhdrsErr(r), "")))) {
      return gsPush(st, h2.acrH2FrameRstStream(sid, 1n));
    } else if ((!(al_equal(ps.get(":method"), "POST")))) {
      return gsRejectHttp(st, sid, es, 405n);
    } else if ((!(al_truthy(grpcContentTypeP(al_map_get_or(hs, "content-type", "")))))) {
      return gsRejectHttp(st, sid, es, 415n);
    } else if ((!(al_equal(al_map_get_or(hs, "te", ""), "trailers")))) {
      return gsReject(st, sid, es, 13n, "te: trailers required");
    } else if ((!(al_equal(enc, "identity")))) {
      return gsReject(st, sid, es, 12n, ("unsupported grpc-encoding " + enc));
    } else if ((hs.has("grpc-timeout") && (grpcParseTimeout(tmoS) < 0n))) {
      return gsReject(st, sid, es, 13n, "malformed grpc-timeout");
    } else if ((!gsconnRoutesPaths(st).has(path))) {
      return gsReject(st, sid, es, 12n, ("unknown method " + path));
    } else {
      const s = makeGsstream(
        path,
        hs,
        null,
        0n,
        gsStreamWindow(),
        0n,
        es,
        null,
        gsconnPeerInitWin(st),
        null,
        null,
        0n,
        0n,
        null,
        null,
        null,
        gsDeadline(st, hs, atNs),
        atNs
      );
      const st1 = gsPut(st, sid, s);
      if (al_truthy(gsExpiredP(s, net.acrMonotonicNs()))) {
        return gsExpire(st1, sid, s);
      } else if (al_truthy(es)) {
        return gsDispatch(st1, sid, s);
      } else {
        return st1;
      }
    }
  }

  /** Skip a length-prefixed HPACK literal without decoding its string bytes. */
  // local
  function gsHpackSkipStr(block: string, pos: bigint): bigint {
    const __xar_m = h2.acrH2HpackIntDecode(block, pos, 7n);
    if (false) {
      return -1n;
    }
    if (false) {
      if ((size > al_wrap((al_len(block) - start)))) {
        return -1n;
      } else {
        return al_wrap((start + size));
      }
    }
    return null;
  }

  /** Locate the end of a literal field; indexed fields and size updates end at the prefix integer. */
  // local
  function gsHpackFieldEnd(block: string, pos: bigint, prefix: bigint): bigint {
    const __xar_m = h2.acrH2HpackIntDecode(block, pos, prefix);
    if (false) {
      return -1n;
    }
    if (false) {
      if (((prefix === 7n) || (prefix === 5n))) {
        return next;
      } else {
        const val = ((idx === 0n) ? gsHpackSkipStr(block, next) : next);
        if ((val < 0n)) {
          return -1n;
        } else {
          return gsHpackSkipStr(block, val);
        }
      }
    }
    return null;
  }

  /**
   * Decode one representation at a time, charging RFC 7541 field sizes and bounding leading dynamic
   * table size updates before retaining any pair. On overflow close the connection.
   */
  // local
  function gsHpackDecode(ctx: h2.Hpackctx, block: string, pos: bigint, size: bigint, count: bigint, upds: bigint, acc: readonly [string, string][]): h2.Hpackdecoderes {
    if ((pos === al_len(block))) {
      return h2.hpackok(reverse(acc), ctx);
    } else {
      const b = al_at(block, pos);
      const prefix = ((b >= 128n) ? 7n : ((b >= 64n) ? 6n : ((b >= 32n) ? 5n : 4n)));
      const next = gsHpackFieldEnd(block, pos, prefix);
      if ((next < 0n)) {
        return h2.hpackerr("truncated HPACK representation");
      } else if (((prefix === 5n) && (count > 0n))) {
        return h2.hpackerr("HPACK size update after header field");
      } else if (((prefix === 5n) && (upds >= 32n))) {
        return h2.hpackerr("too many HPACK dynamic table size updates");
      } else if (((!(prefix === 5n)) && (count >= 128n))) {
        return h2.hpackerr("too many decoded header fields");
      } else {
        const __xar_m = h2.acrH2HpackDecode(ctx, al_sub(block, pos, next));
        if (false) {
          return h2.hpackerr(detail);
        }
        if (false) {
          if ((fields === null)) {
            return gsHpackDecode(ctx1, block, next, size, count, al_wrap((upds + 1n)), acc);
          } else {
            const p = head(fields);
            const total = al_wrap((size + al_wrap((32n + al_wrap((al_len(head(p)) + al_len(tail(p))))))));
            if ((total > 65536n)) {
              return h2.hpackerr("decoded header list exceeds 64 KiB");
            } else {
              return gsHpackDecode(ctx1, block, next, total, al_wrap((count + 1n)), upds, cons(p, acc));
            }
          }
        }
        return null;
      }
    }
  }

  /** Decode before admitting the stream, since all header blocks share a dynamic table. */
  // local
  /** @caps (!io !actors !e !try) */
  function gsFinishHeaders(st: GsConn, sid: bigint, block: string, es: boolean, atNs: bigint): GsConn | null {
    const __xar_m = gsHpackDecode(gsconnDec(st), block, 0n, 0n, 0n, 0n, null);
    if (false) {
      return gsFatal(st, 9n, detail);
    }
    if (false) {
      const st1 = gsconnWithDec(st, dec1);
      const ss = gsconnStreams(st1);
      if (ss.has(sid)) {
        const s = ss.get(sid);
        if (al_truthy(gsstreamRemoteClosed(s))) {
          return gsReset(st1, sid, 5n);
        } else if ((!al_truthy(es))) {
          return gsReset(st1, sid, 1n);
        } else if ((!(al_equal(gsreqhdrsErr(gsParseHdrs(pairs, true, null, makeGsreqhdrs("", new Map(), new Map()), new Map())), "")))) {
          return gsReset(st1, sid, 1n);
        } else {
          const s1 = gsstreamWithRemoteClosed(s, true);
          return gsDispatch(gsPut(st1, sid, s1), sid, s1);
        }
      } else if (((sid & 1n) === 0n)) {
        return gsFatal(st1, 1n, "even stream id from client");
      } else if ((sid <= gsconnLastSid(st1))) {
        return gsPush(st1, h2.acrH2FrameRstStream(sid, 5n));
      } else {
        const st2 = gsconnWithLastSid(st1, sid);
        if (al_truthy(gsconnGoawayIn(st2))) {
          return gsPush(st2, h2.acrH2FrameRstStream(sid, 7n));
        } else if (((al_len(gsconnStreams(st2)) >= grpcserveroptsMaxStreams(gsconnOpts(st2))) ||
          (al_len(gsconnWatchers(st2)) >= grpcserveroptsMaxStreams(gsconnOpts(st2))))) {
          return gsPush(st2, h2.acrH2FrameRstStream(sid, 7n));
        } else {
          return gsOpenStream(st2, sid, pairs, es, atNs);
        }
      }
    }
    return null;
  }

  /** Strip PADDED and PRIORITY fields from a validated HEADERS payload. */
  // local
  function stripHeaders(flags: bigint, payload: string): string {
    const padded = al_bool((!((flags & 8n) === 0n)));
    const prio = al_bool((!((flags & 32n) === 0n)));
    const pad = (al_truthy(padded) ? al_at(payload, 0n) : 0n);
    const start = al_wrap(((al_truthy(padded) ? 1n : 0n) + (al_truthy(prio) ? 5n : 0n)));
    return al_sub(payload, start, al_wrap((al_len(payload) - pad)));
  }

  /** Strip PADDED bytes from a validated DATA payload. */
  // local
  function stripData(flags: bigint, payload: string): string {
    if (((flags & 8n) === 0n)) {
      return payload;
    } else {
      return al_sub(payload, 1n, al_wrap((al_len(payload) - al_at(payload, 0n))));
    }
  }

  /** Handle HEADERS: start a CONTINUATION sequence or finish the block now. */
  // local
  /** @caps (!io !actors !e !try) */
  function gsOnHeaders(st: GsConn, frame: h2.H2frame, atNs: bigint): GsConn | null {
    const flags = h2.h2frameFlags(frame);
    const sid = h2.h2frameStreamId(frame);
    const es = al_bool((!((flags & 1n) === 0n)));
    const block = stripHeaders(flags, h2.h2framePayload(frame));
    if (((flags & 4n) === 0n)) {
      return gsconnWithContAt(
        gsconnWithContEs(gsconnWithContChunks(gsconnWithContSid(st, sid), [block]), es),
        atNs
      );
    } else {
      return gsFinishHeaders(st, sid, block, es, atNs);
    }
  }

  /** Sum of fragment lengths. */
  // local
  function chunksLen(xs: readonly string[], acc: bigint): bigint {
    if ((xs === null)) {
      return acc;
    } else {
      return chunksLen(tail(xs), al_wrap((acc + al_len(head(xs)))));
    }
  }

  /**
   * Handle a frame while a header block is open: only CONTINUATION on the same stream is legal, and
   * blocks over 64 frames or 256 KiB are refused (ENHANCE_YOUR_CALM).
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsOnContinuation(st: GsConn, frame: h2.H2frame): GsConn | null {
    const sid = gsconnContSid(st);
    if (((!(h2.h2frameFtype(frame) === 9n)) || (!(h2.h2frameStreamId(frame) === sid)))) {
      return gsFatal(st, 1n, "expected CONTINUATION");
    } else {
      const chunks = cons(h2.h2framePayload(frame), gsconnContChunks(st));
      if (((al_len(chunks) > 64n) || (chunksLen(chunks, 0n) > 262144n))) {
        return gsFatal(st, 11n, "header block too large");
      } else if (((h2.h2frameFlags(frame) & 4n) === 0n)) {
        return gsconnWithContChunks(st, chunks);
      } else {
        const es = gsconnContEs(st);
        return gsFinishHeaders(gsconnWithContEs(gsconnWithContChunks(gsconnWithContSid(st, 0n), null), null), sid, bytesConcat(reverse(chunks)), es, gsconnContAt(st));
      }
    }
  }

  /** Credit the connection receive window once a quarter of it has been consumed. */
  // local
  /** @caps !e */
  function gsCreditConn(st: GsConn, n: bigint): GsConn {
    const un = al_wrap((gsconnConnUnacked(st) + n));
    if ((un >= al_wrap(al_div(gsConnWindow(), 4n)))) {
      return gsPush(gsconnWithConnUnacked(gsconnWithConnRecvWin(st, al_wrap((gsconnConnRecvWin(st) + un))), 0n), h2.acrH2FrameWindowUpdate(0n, un));
    } else {
      return gsconnWithConnUnacked(st, un);
    }
  }

  /**
   * Request body bytes that count as one unit of idle-budget progress, so a 1-byte trickle cannot
   * keep an otherwise idle connection alive.
   */
  // local
  function gsRxUnit(): bigint {
    return 16384n;
  }

  /** Record one progress event (first SETTINGS, handler start or finish, response DATA, request body). */
  // local
  /** @caps !e */
  function gsBump(st: GsConn): GsConn {
    return gsconnWithActivity(st, al_wrap((gsconnActivity(st) + 1n)));
  }

  /** Count accepted request body bytes, recording progress once per gs-rx-unit bytes. */
  // local
  /** @caps !e */
  function gsRxCredit(st: GsConn, n: bigint): GsConn {
    const total = al_wrap((gsconnRxProgress(st) + n));
    if ((total >= gsRxUnit())) {
      return gsBump(gsconnWithRxProgress(st, 0n));
    } else {
      return gsconnWithRxProgress(st, total);
    }
  }

  /**
   * Handle DATA: enforce connection and stream receive windows, the request size bound and stream
   * state, buffer the body, return window credit, and dispatch on END_STREAM.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsOnData(st: GsConn, frame: h2.H2frame, atNs: bigint): GsConn | null {
    const sid = h2.h2frameStreamId(frame);
    const flags = h2.h2frameFlags(frame);
    const payload = h2.h2framePayload(frame);
    const n = al_len(payload);
    const es = al_bool((!((flags & 1n) === 0n)));
    const cwin = al_wrap((gsconnConnRecvWin(st) - n));
    if ((cwin < 0n)) {
      return gsFatal(st, 3n, "connection receive window exceeded");
    } else {
      const st0 = gsCreditConn(gsconnWithConnRecvWin(st, cwin), n);
      const ss = gsconnStreams(st0);
      if (((!ss.has(sid)) && al_truthy(gsIdleSidP(st0, sid)))) {
        return gsFatal(st0, 1n, "DATA on idle stream");
      } else if ((!ss.has(sid))) {
        return st0;
      } else if (al_truthy(gsstreamRemoteClosed(ss.get(sid)))) {
        return gsReset(st0, sid, 5n);
      } else if ((al_wrap((gsstreamRecvWin(ss.get(sid)) - n)) < 0n)) {
        return gsReset(st0, sid, 3n);
      } else {
        const s = ss.get(sid);
        const data = stripData(flags, payload);
        const total = al_wrap((gsstreamRecvBytes(s) + al_len(data)));
        if ((total > al_wrap((grpcserveroptsMaxRecv(gsconnOpts(st0)) + 5n)))) {
          return gsReject(st0, sid, es, 8n, "request exceeds max receive message size");
        } else {
          const un = al_wrap((gsstreamUnacked(s) + n));
          const credit = (al_bool((!al_truthy(es))) && al_bool((un >= al_wrap(al_div(gsStreamWindow(), 4n)))));
          const s1 = makeGsstream(
            gsstreamPath(s),
            gsstreamHeaders(s),
            ((al_len(data) > 0n) ? cons(data, gsstreamChunks(s)) : gsstreamChunks(s)),
            total,
            al_wrap((al_wrap((gsstreamRecvWin(s) - n)) + (al_truthy(credit) ? un : 0n))),
            (al_truthy(credit) ? 0n : un),
            es,
            gsstreamWatcher(s),
            gsstreamSendWin(s),
            gsstreamRespStarted(s),
            gsstreamOut(s),
            gsstreamOutOff(s),
            gsstreamOutBytes(s),
            gsstreamTrailers(s),
            gsstreamFinished(s),
            gsstreamWaiter(s),
            gsstreamDeadline(s),
            ((al_len(data) > 0n) ? atNs : gsstreamRxAt(s))
          );
          const st1 = gsPut(gsRxCredit((al_truthy(credit) ? gsPush(st0, h2.acrH2FrameWindowUpdate(sid, un)) : st0), al_len(data)), sid, s1);
          if (al_truthy(es)) {
            return gsDispatch(st1, sid, s1);
          } else {
            return st1;
          }
        }
      }
    }
  }

  /** Add delta to every stream send window, reporting whether any exceeds 2^31 - 1. */
  // local
  function gsAdjustWins(ss: ReadonlyMap<bigint, GsStream>, ks: readonly bigint[], delta: bigint, over: boolean): [ReadonlyMap<bigint, GsStream>, boolean] {
    if ((ks === null)) {
      return cons(ss, over);
    } else {
      const s = ss.get(head(ks));
      const nw = al_wrap((gsstreamSendWin(s) + delta));
      return gsAdjustWins(mapPut(ss, head(ks), gsstreamWithSendWin(s, nw)), tail(ks), delta, (al_truthy(over) ? over : al_bool((nw > 2147483647n))));
    }
  }

  /** Apply SETTINGS entries from off (RFC 9113 Section 6.5.2), returning the first error code or 0. */
  // local
  /** @caps !e */
  function gsSettingsLoop(st: GsConn, p: string, off: bigint): GsSet {
    if ((off >= al_len(p))) {
      return makeGsset(0n, st);
    } else {
      const id = rdU16(p, off);
      const v = rdU32(p, al_wrap((off + 2n)));
      const next = al_wrap((off + 6n));
      if ((id === 1n)) {
        return gsSettingsLoop(gsconnWithEnc(st, h2.acrH2HpackSetProtoMax(gsconnEnc(st), v)), p, next);
      } else if (((id === 2n) && (v > 1n))) {
        return makeGsset(1n, st);
      } else if ((id === 4n)) {
        if ((v > 2147483647n)) {
          return makeGsset(3n, st);
        } else {
          const delta = al_wrap((v - gsconnPeerInitWin(st)));
          const ss = gsconnStreams(st);
          const adj = gsAdjustWins(ss, mapKeys(ss), delta, null);
          if (al_truthy(tail(adj))) {
            return makeGsset(3n, st);
          } else {
            return gsSettingsLoop(gsconnWithPeerInitWin(gsconnWithStreams(st, head(adj)), v), p, next);
          }
        }
      } else if ((id === 5n)) {
        if (((v < 16384n) || (v > 16777215n))) {
          return makeGsset(1n, st);
        } else {
          return gsSettingsLoop(gsconnWithPeerMaxFrame(st, v), p, next);
        }
      } else {
        return gsSettingsLoop(st, p, next);
      }
    }
  }

  /**
   * True for a stream ID that is still idle: every even ID (the server never pushes) and every odd ID
   * above the highest one the client opened (RFC 9113 Sections 5.1 and 5.1.1).
   */
  // local
  /** @caps !e */
  function gsIdleSidP(st: GsConn, sid: bigint): boolean {
    return (al_bool(((sid & 1n) === 0n)) || al_bool((sid > gsconnLastSid(st))));
  }

  /** Handle WINDOW_UPDATE for the connection or one stream, then send any DATA it unblocked. */
  // local
  /** @caps (!io !actors !try !e) */
  function gsOnWindowUpdate(st: GsConn, sid: bigint, inc: bigint): GsConn | null {
    const ss = gsconnStreams(st);
    if (((inc === 0n) && (sid === 0n))) {
      return gsFatal(st, 1n, "zero connection WINDOW_UPDATE");
    } else if (((inc === 0n) && (!ss.has(sid)) && al_truthy(gsIdleSidP(st, sid)))) {
      return gsFatal(st, 1n, "WINDOW_UPDATE on idle stream");
    } else if ((inc === 0n)) {
      return gsReset(st, sid, 1n);
    } else if ((sid === 0n)) {
      const nw = al_wrap((gsconnConnSendWin(st) + inc));
      if ((nw > 2147483647n)) {
        return gsFatal(st, 3n, "connection window overflow");
      } else {
        return gsDrain(gsconnWithConnSendWin(st, nw));
      }
    } else if (ss.has(sid)) {
      const nw = al_wrap((gsstreamSendWin(ss.get(sid)) + inc));
      if ((nw > 2147483647n)) {
        return gsReset(st, sid, 3n);
      } else {
        return gsDrain(gsPut(st, sid, gsstreamWithSendWin(ss.get(sid), nw)));
      }
    } else if (al_truthy(gsIdleSidP(st, sid))) {
      return gsFatal(st, 1n, "WINDOW_UPDATE on idle stream");
    } else {
      return st;
    }
  }

  /** Dispatch one validated frame by type; nil means the connection was torn down. */
  // local
  /** @caps (!io !actors !e !try) */
  function gsOnFrame(st: GsConn, frame: h2.H2frame, atNs: bigint): GsConn | null {
    const ftype = h2.h2frameFtype(frame);
    const flags = h2.h2frameFlags(frame);
    const sid = h2.h2frameStreamId(frame);
    const payload = h2.h2framePayload(frame);
    if ((!(gsconnContSid(st) === 0n))) {
      return gsOnContinuation(st, frame);
    } else if (((!al_truthy(gsconnGotSettings(st))) && (!((ftype === 4n) && ((flags & 1n) === 0n))))) {
      return gsFatal(st, 1n, "first frame must be SETTINGS");
    } else if ((ftype === 0n)) {
      return gsOnData(st, frame, atNs);
    } else if ((ftype === 1n)) {
      return gsOnHeaders(st, frame, atNs);
    } else if ((ftype === 3n)) {
      if (((!gsconnStreams(st).has(sid)) && al_truthy(gsIdleSidP(st, sid)))) {
        return gsFatal(st, 1n, "RST_STREAM on idle stream");
      } else {
        return gsDrop(st, sid);
      }
    } else if ((ftype === 4n)) {
      if ((!((flags & 1n) === 0n))) {
        return st;
      } else {
        const r = gsSettingsLoop((al_truthy(gsconnGotSettings(st)) ? st : gsBump(gsconnWithGotSettings(st, true))), payload, 0n);
        if ((gssetErr(r) === 0n)) {
          return gsDrain(gsPush(gssetSt(r), h2.acrH2FrameSettingsAck()));
        } else {
          return gsFatal(st, gssetErr(r), "invalid SETTINGS");
        }
      }
    } else if ((ftype === 5n)) {
      return gsFatal(st, 1n, "PUSH_PROMISE from client");
    } else if ((ftype === 6n)) {
      if (((flags & 1n) === 0n)) {
        return gsPush(st, h2.acrH2FramePing(payload, true));
      } else {
        return st;
      }
    } else if ((ftype === 7n)) {
      return gsconnWithGoawayIn(st, true);
    } else if ((ftype === 8n)) {
      return gsOnWindowUpdate(st, sid, (rdU32(payload, 0n) & 2147483647n));
    } else if ((ftype === 9n)) {
      return gsFatal(st, 1n, "unexpected CONTINUATION");
    } else {
      return st;
    }
  }

  /** Cancel every live handler watcher and release every waiting emit. */
  // local
  /** @caps (!actors !e) */
  function gsCancelAll(st: GsConn, ks: readonly bigint[]): boolean {
    if ((ks === null)) {
      return true;
    } else {
      gsDrop(st, head(ks));
      return gsCancelAll(st, tail(ks));
    }
  }

  /** Socket writes are split into chunks of this size so the write budget bounds progress, not volume. */
  // local
  function gsWriteChunk(): bigint {
    return 262144n;
  }

  /**
   * Connection write budget per chunk once SETTINGS arrived: a peer that accepts no bytes for 10 s is
   * dead. It never depends on any stream's RPC deadline; expired RPCs are ended per stream instead.
   */
  // local
  function gsWriteMs(): bigint {
    return 10000n;
  }

  /** Write data from off in gs-write-chunk pieces, each under its own ms budget. */
  // local
  /** @caps (!io !actors !try) */
  function gsWriteLoop(tr: h2.H2transport, data: string, off: bigint, ms: bigint): boolean {
    if ((off >= al_len(data))) {
      return true;
    } else {
      const end = imin(al_len(data), al_wrap((off + gsWriteChunk())));
      return (al_truthy(trWriteAll(tr, al_sub(data, off, end), ms)) ? gsWriteLoop(tr, data, end, ms) : null);
    }
  }

  /** Flush the output buffer under budget ms (at least 1). */
  // local
  /** @caps (!io !actors !try !e) */
  function gsWriteOutMs(st: GsConn, ms: bigint): boolean {
    const wb = gsconnWbuf(st);
    if ((wb === null)) {
      return true;
    } else {
      return gsWriteLoop(gsconnTr(st), bytesConcat(reverse(wb)), 0n, ((ms < 1n) ? 1n : ms));
    }
  }

  /**
   * Flush the output buffer: bounded by the preface deadline until SETTINGS arrived, then by the
   * per-chunk connection write budget.
   */
  // local
  /** @caps (!io !actors !try !e) */
  function gsWriteOut(st: GsConn): boolean {
    return gsWriteOutMs(st, (
      al_truthy(gsconnGotSettings(st))
        ? gsWriteMs()
        : msUntil(gsconnPrefaceUntil(st), net.acrMonotonicNs())
    ));
  }

  /** Tear the connection down: cancel handlers and close the transport exactly once. */
  // local
  /** @caps (!io !actors !try !e) */
  function gsShutdown(st: GsConn): boolean {
    gsCancelAll(st, mapKeys(gsconnStreams(st)));
    return trClose(gsconnTr(st));
  }

  /**
   * Connection error: queue GOAWAY with code and detail, write it (1 s budget: the peer may be the
   * reason the connection is going away), and tear down (always nil).
   */
  // local
  /** @caps (!io !actors !try !e) */
  function gsFatal(st: GsConn, code: bigint, detail: string): GsConn | null {
    const st1 = gsPush(st, h2.acrH2FrameGoaway(gsconnLastSid(st), code, detail));
    gsWriteOutMs(st1, 1000n);
    gsShutdown(st1);
    return null;
  }

  /** Idle budget of a connection in nanoseconds. */
  // local
  /** @caps !e */
  function gsIdleNs(st: GsConn): bigint {
    return al_wrap((grpcserveroptsIdleMs(gsconnOpts(st)) * 1000000n));
  }

  /** True for a stream still waiting for its request (no END_STREAM yet, so no handler). */
  // local
  function gsAwaitingP(s: GsStream): boolean {
    return (al_bool((!al_truthy(gsstreamRemoteClosed(s)))) && al_bool((gsstreamWatcher(s) === null)));
  }

  /** True for an incomplete request that received no bytes for the idle budget. */
  // local
  function gsStalledP(s: GsStream, now: bigint, idleNs: bigint): boolean {
    return (al_truthy(gsAwaitingP(s)) ? al_bool((al_wrap((gsstreamRxAt(s) + idleNs)) <= now)) : null);
  }

  /** Expire all due RPCs and cancel stalled requests before processing another frame or handler output. */
  // local
  /** @caps (!actors !e) */
  function gsExpireDue(st: GsConn, keys: readonly bigint[], now: bigint): GsConn {
    if ((keys === null)) {
      return st;
    } else {
      const sid = head(keys);
      const s = gsconnStreams(st).get(sid);
      return gsExpireDue((al_truthy(gsExpiredP(s, now)) ? gsExpire(st, sid, s) : (al_truthy(gsStalledP(s, now, gsIdleNs(st))) ? gsReject(st, sid, null, 1n, "request idle timeout") : st)), tail(keys), now);
    }
  }

  /** Recheck expiry after a blocking receive, before accepting new work for any stream. */
  // local
  /** @caps (!io !actors !e) */
  function gsCheckDeadlines(st: GsConn): GsConn {
    return gsExpireDue(st, mapKeys(gsconnStreams(st)), net.acrMonotonicNs());
  }

  /** Bound the next blocking operation by the earliest RPC deadline or stalled-request cutoff. */
  // local
  function gsNextDeadline(streams: ReadonlyMap<bigint, GsStream>, keys: readonly bigint[], until: bigint, idleNs: bigint): bigint {
    if ((keys === null)) {
      return until;
    } else {
      const s = streams.get(head(keys));
      const d = gsstreamDeadline(s);
      const u1 = ((d > 0n) ? imin(until, d) : until);
      const u2 = (al_truthy(gsAwaitingP(s)) ? imin(u1, al_wrap((gsstreamRxAt(s) + idleNs))) : u1);
      return gsNextDeadline(streams, tail(keys), u2, idleNs);
    }
  }

  /** True when some stream's handler is still running: the connection then never counts as idle. */
  // local
  function gsBusyP(streams: ReadonlyMap<bigint, GsStream>, keys: readonly bigint[]): boolean {
    if ((keys === null)) {
      return null;
    } else if (al_truthy((() => {
      const s = streams.get(head(keys));
      return (al_bool((!(gsstreamWatcher(s) === null))) && al_bool((!al_truthy(gsstreamFinished(s)))));
    })())) {
      return true;
    } else {
      return gsBusyP(streams, tail(keys));
    }
  }

  /** Retract a timed-out emit, leaving a later emit's waiter untouched. */
  // local
  /** @caps (!actors !e) */
  function gsCancelEmit(st: GsConn, sid: bigint, token: bigint): GsConn {
    const s = al_map_get_or(gsconnStreams(st), sid, null);
    if ((s === null)) {
      return st;
    } else {
      const w = gsstreamWaiter(s);
      if (((!(w === null)) && (tail(w) === token))) {
        return gsReset(st, sid, 8n);
      } else {
        return st;
      }
    }
  }

  /** Forget a handler watcher that exited, freeing its in-flight handler slot. */
  // local
  /** @caps !e */
  function gsWatcherDown(st: GsConn, w: Pid<GsWatchMsg>): GsConn {
    return gsconnWithWatchers(st, mapDel(gsconnWatchers(st), w));
  }

  /**
   * Handle protocol input, actor exits and timers while the coordinator owns the transport. seen is
   * the activity count at the last progress mark. A connection with no running handler whose
   * progress-at is older than the idle budget is closed cleanly with GOAWAY(NO_ERROR), whatever
   * half-open streams, PINGs or other control frames it carries. A header block left unfinished
   * (CONTINUATION pending) for 2 s is a connection error, GOAWAY(PROTOCOL_ERROR), busy or not.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsLoop(st: GsConn, reader: Pid<GsReadAck>, seen: bigint): string {
    const now = net.acrMonotonicNs();
    const init = al_bool((!al_truthy(gsconnGotSettings(st))));
    const inCont = al_bool((!(gsconnContSid(st) === 0n)));
    const contUntil = (al_truthy(inCont) ? al_wrap((gsconnContAt(st) + 2000000000n)) : 0n);
    const s0 = gsDrain(gsExpireDue(st, mapKeys(gsconnStreams(st)), now));
    const busy = gsBusyP(gsconnStreams(s0), mapKeys(gsconnStreams(s0)));
    const s = ((al_truthy(busy) || (!(gsconnActivity(s0) === seen))) ? gsconnWithProgressAt(s0, now) : s0);
    const ss = gsconnStreams(s);
    const idleNs = gsIdleNs(s);
    const idleAt = al_wrap((gsconnProgressAt(s) + idleNs));
    const baseUntil = (al_truthy(init) ? gsconnPrefaceUntil(s) : idleAt);
    const until = (
      al_truthy(gsSendableP(s, mapKeys(ss)))
        ? now
        : gsNextDeadline(ss, mapKeys(ss), (al_truthy(inCont) ? imin(baseUntil, contUntil) : baseUntil), idleNs)
    );
    if ((al_truthy(init) && (now >= gsconnPrefaceUntil(s)))) {
      gsShutdown(s);
      return sym("preface-timeout");
    } else if ((al_truthy(inCont) && (now >= contUntil))) {
      gsFatal(s, 1n, "header block timeout");
      return sym("header-timeout");
    } else if (((!al_truthy(init)) && (!al_truthy(busy)) && (now >= idleAt))) {
      gsFatal(s, 0n, "idle timeout");
      return sym("idle-timeout");
    } else if ((!al_truthy(gsWriteOut(s)))) {
      gsShutdown(s);
      return sym("write-failed");
    } else {
      const s1 = gsconnWithWbuf(s, null);
      const r = (() => {
        const __xar_msg = recvTimeout(msUntil(until, net.acrMonotonicNs())); // recv-match
        if (__xar_msg === null) {
          return s1;
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsInFrame")) {
            const frame = __xar_m.frame;
            const atNs = __xar_m.atNs;
            if (al_truthy(grpcSend(reader, GsReadNext()))) {
              return gsOnFrame(gsCheckDeadlines(s1), frame, atNs);
            } else {
              gsShutdown(s1);
              return null;
            }
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsInEnd")) {
            const code = __xar_m.code;
            const detail = __xar_m.detail;
            if ((code === 0n)) {
              gsShutdown(s1);
              return null;
            } else {
              return gsFatal(s1, code, detail);
            }
          }
          if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            if (al_equal(p, reader)) {
              gsShutdown(s1);
              return null;
            }
          }
          if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            return gsWatcherDown(s1, p);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsEmit")) {
            const sid = __xar_m.sid;
            const data = __xar_m.data;
            const replyTo = __xar_m.replyTo;
            const token = __xar_m.token;
            return gsOnEmit(gsCheckDeadlines(s1), sid, data, replyTo, token);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsEmitCancel")) {
            const sid = __xar_m.sid;
            const token = __xar_m.token;
            return gsCancelEmit(s1, sid, token);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsFinish")) {
            const sid = __xar_m.sid;
            const status = __xar_m.status;
            const message = __xar_m.message;
            const payload = __xar_m.payload;
            const unary = __xar_m.unary;
            const md = __xar_m.trailers;
            return gsOnFinish(gsCheckDeadlines(s1), sid, status, message, payload, unary, md);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsStop")) {
            return gsFatal(s1, 0n, "server shutdown");
          }
          return null;
        }
      })();
      if ((r === null)) {
        return sym("closed");
      } else if ((al_truthy(gsconnGoawayIn(r)) && (al_len(gsconnStreams(r)) === 0n))) {
        gsWriteOutMs(r, 1000n);
        gsShutdown(r);
        return sym("goaway");
      } else {
        return gsLoop(r, reader, gsconnActivity(s));
      }
    }
  }

  /**
   * Run one server connection: spawn its frame reader, send SETTINGS and the connection window
   * increment, then enter the coordinator loop.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsConnRun(tr: h2.H2transport, dispatch: GsDispatchOf, paths: ReadonlyMap<string, boolean>, opts: GrpcServerOpts, peerCert: string): string {
    const me: Pid<GsMsg> = self();
    const now = net.acrMonotonicNs();
    const until = al_wrap((now + 2000000000n));
    const reader: Pid<GsReadAck> = spawn(
      (() => {
        monitor(me);
        trWatch(tr);
        return gsReaderPreface(tr, "", me);
      }),
      null
    );
    const init = (h2.acrH2FrameSettings([cons(3n, grpcserveroptsMaxStreams(opts)), cons(4n, gsStreamWindow()), cons(6n, 65536n)]) + h2.acrH2FrameWindowUpdate(0n, al_wrap((gsConnWindow() - 65535n))));
    const st = makeGsconn(
      tr,
      h2.acrH2HpackNew(4096n),
      h2.acrH2HpackNew(4096n),
      new Map(),
      0n,
      0n,
      null,
      null,
      gsConnWindow(),
      0n,
      65535n,
      65535n,
      16384n,
      null,
      null,
      [init],
      dispatch,
      paths,
      opts,
      peerCert,
      until,
      0n,
      now,
      0n,
      0n,
      new Map()
    );
    monitor(reader);
    return gsLoop(st, reader, 0n);
  }

  /** Live connections: coordinator pid to its transport (closed by the manager if the coordinator crashes). */
  export type GsConns = ReadonlyMap<Pid<GsMsg>, h2.H2transport>;

  /**
   * Server manager state: routes, bounds, live connections, and the count of acceptor loops (the h2c
   * accept loop or the TLS handshake pool) that have not reported done.
   */
  export interface GsMgr {
    readonly routesDispatch: GsDispatchOf;
    readonly routesPaths: ReadonlyMap<string, boolean>;
    readonly opts: GrpcServerOpts;
    readonly conns: GsConns;
    readonly loops: bigint;
  }

  /** Live connections per server. */
  // local
  function gsConnCap(): bigint {
    return 256n;
  }

  /** Ask every connection coordinator to stop. */
  // local
  /** @caps (!actors !try) */
  function gsStopConns(ks: readonly Pid<GsMsg>[]): boolean {
    if ((ks === null)) {
      return true;
    } else {
      if (al_truthy(grpcSend(head(ks), GsStop()))) {
        null;
      } else {
        sup.exitActor(head(ks), sym("kill"));
      }
      return gsStopConns(tail(ks));
    }
  }

  /**
   * Forget a coordinator that went down; one that did not exit normally may not have closed its
   * transport, so a helper actor closes it (without blocking the manager on an unresponsive transport).
   */
  // local
  /** @caps (!io !actors !try) */
  function gsConnDown(conns: GsConns, p: Pid<GsMsg>, reason: string): GsConns {
    if ((!conns.has(p))) {
      return conns;
    } else {
      const tr = conns.get(p);
      if (al_eq(reason, sym("normal"))) {
        null;
      } else {
        spawn(
          (() => {
            return trClose(tr);
          }),
          null
        );
      }
      return mapDel(conns, p);
    }
  }

  /**
   * Drain after stop: refuse late-accepted transports and wait (bounded by deadline-ns) until every
   * acceptor loop reported done and every connection is down.
   */
  // local
  /** @caps (!io !actors !try !e) */
  function gsMgrDrain(m: GsMgr, deadlineNs: bigint): boolean {
    const left = al_wrap(al_div(al_wrap((deadlineNs - net.acrMonotonicNs())), 1000000n));
    const done = (al_bool((al_len(gsmgrConns(m)) === 0n)) && al_bool((gsmgrLoops(m) <= 0n)));
    if ((al_truthy(done) || (left <= 0n))) {
      return done;
    } else {
      const __xar_msg = recvTimeout(left); // recv-match
      if (__xar_msg === null) {
        return gsMgrDrain(m, deadlineNs);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsMgrAccept")) {
          const acceptor = __xar_m.acceptor;
          const deadline = __xar_m.deadline;
          grpcSend(acceptor, GsAcceptAcked(deadline, null));
          return gsMgrDrain(m, deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsMgrAcceptorDone")) {
          return gsMgrDrain(gsmgrWithLoops(m, al_wrap((gsmgrLoops(m) - 1n))), deadlineNs);
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          const reason = head(tail(tail(__xar_m)));
          return gsMgrDrain(gsmgrWithConns(m, gsConnDown(gsmgrConns(m), p, reason)), deadlineNs);
        }
        return null;
      }
    }
  }

  /**
   * Admit one handed-off transport: spawn and monitor its coordinator unless the server is at its
   * connection cap or the offer already expired; the acceptor closes the transport when not owned.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsMgrAdmit(m: GsMgr, tr: h2.H2transport, pc: string, acceptor: Pid<GsAcceptAck>, deadline: bigint): GsMgr {
    if (((!(net.acrMonotonicNs() < deadline)) || (al_len(gsmgrConns(m)) >= gsConnCap()))) {
      grpcSend(acceptor, GsAcceptAcked(deadline, null));
      return m;
    } else {
      const dispatch = gsmgrRoutesDispatch(m);
      const paths = gsmgrRoutesPaths(m);
      const opts = gsmgrOpts(m);
      const c: Pid<GsMsg> = spawn(
        (() => {
          return gsConnRun(tr, dispatch, paths, opts, pc);
        }),
        null
      );
      monitor(c);
      if (al_truthy(grpcSend(acceptor, GsAcceptAcked(deadline, true)))) {
        null;
      } else if (al_truthy(grpcSend(c, GsStop()))) {
        null;
      } else {
        sup.exitActor(c, sym("kill"));
      }
      return gsmgrWithConns(m, mapPut(gsmgrConns(m), c, tr));
    }
  }

  /**
   * Manager loop: spawns and monitors one coordinator per accepted transport and stops them all on
   * GsMgrStop, replying once draining completes.
   */
  // local
  /** @caps (!io !actors !e !try) */
  function gsMgrLoop(m: GsMgr): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GsMgrAccept")) {
      const tr = __xar_msg.tr;
      const pc = __xar_msg.peerCert;
      const acceptor = __xar_msg.acceptor;
      const deadline = __xar_msg.deadline;
      return gsMgrLoop(gsMgrAdmit(m, tr, pc, acceptor, deadline));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GsMgrAcceptorDone")) {
      return gsMgrLoop(gsmgrWithLoops(m, al_wrap((gsmgrLoops(m) - 1n))));
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      return gsMgrLoop(gsmgrWithConns(m, gsConnDown(gsmgrConns(m), p, reason)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GsMgrStop")) {
      const replyTo = __xar_msg.replyTo;
      gsStopConns(mapKeys(gsmgrConns(m)));
      const ok = gsMgrDrain(m, al_wrap((net.acrMonotonicNs() + al_wrap((al_wrap((grpcserveroptsHandshakeMs(gsmgrOpts(m)) + 3000n)) * 1000000n)))));
      grpcSend(replyTo, GsMgrStopped(ok));
      return sym("stopped");
    }
    return null;
  }

  /**
   * Most TLS handshakes in flight at once, matching the live-connection cap; sockets accepted beyond
   * it are closed at once.
   */
  // local
  function gsHsCap(): bigint {
    return 256n;
  }

  /** In-flight TLS handshakes: handshake actor to the accepted socket the loop still owns. */
  export type GsHs = ReadonlyMap<Pid<GsAcceptAck>, bigint>;

  /**
   * One TLS handshake actor: run the parsed server profile (ALPN h2 enforced) on one accepted socket,
   * release it from the accept loop, then hand the link to the manager.
   */
  // local
  /** @caps (!io !fs-ro !actors !try) */
  function gsTlsHsOne(fd: bigint, cfg: tls.Tlsservercfg, tmo: bigint, mgr: Pid<GsMgrMsg>, lp: Pid<GsPoolMsg>): string {
    const link = tlsLink(tls.acrTlsAcceptFdOpts(fd, cfg, tmo));
    const me: Pid<GsAcceptAck> = self();
    grpcSend(lp, GsHsDone(me));
    if ((link === null)) {
      return sym("failed");
    } else {
      gsHandoff(mgr, grpctlslinkTransport(link), grpctlslinkPeerCert(link));
      return sym("accepted");
    }
  }

  /**
   * Forget finished handshakes whose reports already arrived, without blocking. A handshake actor that
   * died without reporting may still own its socket, which is closed here.
   */
  // local
  /** @caps (!io !actors) */
  function gsHsReap(hs: GsHs): GsHs {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return hs;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsHsDone")) {
        const a = __xar_m.acceptor;
        return gsHsReap(mapDel(hs, a));
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const a = head(tail(__xar_m));
        if (hs.has(a)) {
          net.acrTcpClose(hs.get(a));
        }
        return gsHsReap(mapDel(hs, a));
      }
      return null;
    }
  }

  /** Close every in-flight handshake socket so a stopping server never waits for slow clients. */
  // local
  /** @caps !io */
  function gsHsCancel(hs: GsHs, ks: readonly Pid<GsAcceptAck>[]): boolean {
    if ((ks === null)) {
      return true;
    } else {
      net.acrTcpClose(hs.get(head(ks)));
      return gsHsCancel(hs, tail(ks));
    }
  }

  /** Wait (bounded by until) for cancelled handshake actors to report or exit. */
  // local
  /** @caps (!io !actors) */
  function gsHsDrain(hs: GsHs, until: bigint): boolean {
    const left = msUntil(until, net.acrMonotonicNs());
    if (((al_len(hs) === 0n) || (left === 0n))) {
      return al_bool((al_len(hs) === 0n));
    } else {
      const __xar_msg = recvTimeout(left); // recv-match
      if (__xar_msg === null) {
        return gsHsDrain(hs, until);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsHsDone")) {
          const a = __xar_m.acceptor;
          return gsHsDrain(mapDel(hs, a), until);
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const a = head(tail(__xar_m));
          return gsHsDrain(mapDel(hs, a), until);
        }
        return null;
      }
    }
  }

  /**
   * TLS accept loop: accept raw TCP sockets like h2c and give each its own handshake actor, so silent
   * or slow clients never delay the next accept. At most gs-hs-cap handshakes run at once (excess
   * sockets are closed); once the listener closes, in-flight handshake sockets are closed too.
   */
  // local
  /** @caps (!io !fs-ro !actors !try) */
  function gsTlsAcceptLoop(lfd: bigint, cfg: tls.Tlsservercfg, tmo: bigint, mgr: Pid<GsMgrMsg>, hs: GsHs): string {
    const fd = net.acrTcpAcceptOpt(lfd, -1n);
    const hs1 = gsHsReap(hs);
    if ((!(fd === null))) {
      if ((al_len(hs1) >= gsHsCap())) {
        net.acrTcpClose(fd);
        return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs1);
      } else {
        const lp: Pid<GsPoolMsg> = self();
        const a: Pid<GsAcceptAck> = spawn(
          (() => {
            monitor(mgr);
            return gsTlsHsOne(fd, cfg, tmo, mgr, lp);
          }),
          null
        );
        monitor(a);
        return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, mapPut(hs1, a, fd));
      }
    } else if ((net.acrTcpReadOpt(lfd, 0n, 0n) === null)) {
      gsHsCancel(hs1, mapKeys(hs1));
      gsHsDrain(hs1, al_wrap((net.acrMonotonicNs() + 2000000000n)));
      grpcSend(mgr, GsMgrAcceptorDone());
      return sym("stopped");
    } else {
      {
        const __xar_msg = recvTimeout(20n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
        }
      }
      return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs1);
    }
  }

  /**
   * Transfer a transport only after acknowledged admission. The manager answers every offer (a stale one, past
   * deadline, with owned nil), so waiting for that answer or its down notice with no racing timeout keeps a single
   * owner: either a coordinator owns tr, or this acceptor closes it.
   */
  // local
  /** @caps (!io !actors !try) */
  function gsHandoff(mgr: Pid<GsMgrMsg>, tr: h2.H2transport, pc: string): boolean {
    const deadline = al_wrap((net.acrMonotonicNs() + 1000000000n));
    if ((al_truthy(grpcSend(mgr, GsMgrAccept(tr, pc, self(), deadline))) &&
      al_truthy((() => {
        const __xar_msg = recv(); // recv-match
        if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GsAcceptAcked")) {
          const d = __xar_msg.deadline;
          const owned = __xar_msg.owned;
          if ((d === deadline)) {
            return owned;
          }
        }
        if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
          const p = head(tail(__xar_msg));
          if (al_equal(p, mgr)) {
            return null;
          }
        }
        return null;
      })()))) {
      return true;
    } else {
      trClose(tr);
      return null;
    }
  }

  /** Cleartext h2c accept loop: hand each accepted socket to the manager until the listener closes. */
  // local
  /** @caps (!io !actors !try) */
  function gsTcpAcceptLoop(lfd: bigint, mgr: Pid<GsMgrMsg>): string {
    const fd = net.acrTcpAcceptOpt(lfd, -1n);
    if ((!(fd === null))) {
      gsHandoff(mgr, h2.h2tcptransport(fd), "");
      return gsTcpAcceptLoop(lfd, mgr);
    } else if ((net.acrTcpReadOpt(lfd, 0n, 0n) === null)) {
      grpcSend(mgr, GsMgrAcceptorDone());
      return sym("stopped");
    } else {
      {
        const __xar_msg = recvTimeout(20n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
        }
      }
      return gsTcpAcceptLoop(lfd, mgr);
    }
  }

  /** Spawn the server manager actor expecting loops acceptor-loop done reports. */
  // local
  /** @caps (!io !actors !e !try) */
  function gsSpawnMgr(dispatch: GsDispatchOf, paths: ReadonlyMap<string, boolean>, opts: GrpcServerOpts, loops: bigint): Pid<GsMgrMsg> {
    return spawn(
      (() => {
        return gsMgrLoop(makeGsmgr(dispatch, paths, opts, new Map(), loops));
      }),
      null
    );
  }

  /**
   * Start a cleartext h2c gRPC server dispatching through a statically effect-checked thunk: paths
   * names every method the server answers (anything else is UNIMPLEMENTED) and dispatch starts the
   * method at path in its handler actor. Needs no !dyn, whatever capabilities the handlers use.
   */
  /** @caps (!io !actors !e !try) */
  export function grpcServerStartDispatchOpts(port: bigint, dispatch: GsDispatchOf, paths: ReadonlyMap<string, boolean>, opts: GrpcServerOpts): GrpcServer | null {
    const lr = net.acrTcpListenOpt(port);
    if ((lr === null)) {
      return null;
    } else {
      const lfd = head(lr);
      const mgr = gsSpawnMgr(dispatch, paths, gsNormOpts(opts), 1n);
      spawn(
        (() => {
          monitor(mgr);
          return gsTcpAcceptLoop(lfd, mgr);
        }),
        null
      );
      return makeGrpcserver(lfd, tail(lr), mgr);
    }
  }

  /** Start a cleartext h2c gRPC server on port (0 picks an ephemeral port) with explicit bounds. */
  /** @caps (!io !actors !dyn !try) */
  export function grpcServerStartOpts(port: bigint, routes: GrpcRoutes, opts: GrpcServerOpts): GrpcServer | null {
    return grpcServerStartDispatchOpts(port, gsLegacyDispatch(routes), routePaths(routes), opts);
  }

  /** Start a cleartext h2c gRPC server with default bounds. */
  /** @caps (!io !actors !dyn !try) */
  export function grpcServerStart(port: bigint, routes: GrpcRoutes): GrpcServer | null {
    return grpcServerStartOpts(port, routes, grpcDefaultServerOpts());
  }

  /** True for a TLS option value naming a supported key kind and cipher preference. */
  // local
  function tlsOptsOk(key: string, certDer: string, topts: ReadonlyMap<string, string>): boolean {
    const kk = al_map_get_or(topts, sym("key-kind"), "ed25519");
    const cp = al_map_get_or(topts, sym("cipher-pref"), "");
    return (
      al_bool((al_len(key) === 32n)) &&
      (
        al_bool((al_len(certDer) > 0n)) &&
        (
          (al_equal(kk, "ed25519") || al_equal(kk, "p256")) &&
          (al_equal(cp, "") || (al_equal(cp, "aes128gcm") || al_equal(cp, "chacha20")))
        )
      )
    );
  }

  /**
   * Handshake budget: a well-formed 'timeout-ms option (1..9 digits) or the server's handshake-ms;
   * -1 when the option is malformed.
   */
  // local
  function gsHsMs(topts: ReadonlyMap<string, string>, dflt: bigint): bigint {
    const s = al_map_get_or(topts, sym("timeout-ms"), "");
    if ((!topts.has(sym("timeout-ms")))) {
      return dflt;
    } else if (((al_len(s) === 0n) || (al_len(s) > 9n))) {
      return -1n;
    } else {
      return parseDigits(s, 0n, al_len(s), 0n);
    }
  }

  /**
   * Start a TLS 1.3 ALPN h2 gRPC server: cert-der and key (32-byte Ed25519 seed or P-256 scalar per
   * 'key-kind) plus acr-tls-accept-opts options ('cipher-pref, 'client-ca-pem, 'require-client-cert for
   * mTLS, 'timeout-ms); ALPN is always "h2". The options are parsed once; one accept loop hands every
   * socket to its own handshake actor, so silent sockets cannot block new clients. nil when the options
   * are invalid (an unreadable 'client-ca-pem path included) or the port cannot be bound. Methods are
   * dispatched through the statically effect-checked thunk, exactly as for h2c.
   */
  /** @caps (!io !fs-ro !actors !e !try) */
  export function grpcServerStartDispatchTlsOpts(port: bigint, dispatch: GsDispatchOf, paths: ReadonlyMap<string, boolean>, certDer: string, key: string, topts: ReadonlyMap<string, string>, opts: GrpcServerOpts): GrpcServer | null {
    const o = gsNormOpts(opts);
    const tmo = gsHsMs(topts, grpcserveroptsHandshakeMs(o));
    const cfg = (
      (al_truthy(tlsOptsOk(key, certDer, topts)) && (tmo > 0n))
        ? (() => {
          const r = xaTry(
            ((): tls.Tlsservercfg | null => {
              return tls.acrTlsServerCfgOpts(certDer, key, mapPut(topts, sym("alpn"), "h2"));
            })
          );
          if ((vecp(r) && al_eq(al_at(r, 0n), sym("ok")))) {
            return al_at(r, 1n);
          } else {
            return null;
          }
        })()
        : null
    );
    if ((cfg === null)) {
      return null;
    } else {
      const lr = net.acrTcpListenOpt(port);
      if ((lr === null)) {
        return null;
      } else {
        const lfd = head(lr);
        const mgr = gsSpawnMgr(dispatch, paths, o, 1n);
        spawn(
          (() => {
            monitor(mgr);
            return gsTlsAcceptLoop(lfd, cfg, tmo, mgr, new Map());
          }),
          null
        );
        return makeGrpcserver(lfd, tail(lr), mgr);
      }
    }
  }

  /** Start a TLS 1.3 ALPN h2 gRPC server from a legacy untyped route table, with explicit bounds. */
  /** @caps (!io !fs-ro !actors !dyn !try) */
  export function grpcServerStartTlsOpts(port: bigint, routes: GrpcRoutes, certDer: string, key: string, topts: ReadonlyMap<string, string>, opts: GrpcServerOpts): GrpcServer | null {
    return grpcServerStartDispatchTlsOpts(port, gsLegacyDispatch(routes), routePaths(routes), certDer, key, topts, opts);
  }

  /** Start a TLS 1.3 ALPN h2 gRPC server with default bounds. */
  /** @caps (!io !fs-ro !actors !dyn !try) */
  export function grpcServerStartTls(port: bigint, routes: GrpcRoutes, certDer: string, key: string, topts: ReadonlyMap<string, string>): GrpcServer | null {
    return grpcServerStartTlsOpts(port, routes, certDer, key, topts, grpcDefaultServerOpts());
  }

  /** Bound port of a running server. */
  export function grpcServerPort(srv: GrpcServer): bigint {
    return grpcserverPort(srv);
  }

  /**
   * Stop a server: close the listener (waking every acceptor), GOAWAY and close every connection, and
   * wait until acceptors and connections are gone; t when shutdown completed in time. The manager exits right
   * after replying and its down notice is consumed, so the caller's mailbox is left as it was.
   */
  /** @caps (!io !actors) */
  export function grpcServerStop(srv: GrpcServer): boolean {
    const me: Pid<GsMgrReply> = self();
    const mgr = grpcserverMgr(srv);
    net.acrTcpClose(grpcserverLfd(srv));
    monitor(mgr);
    send(mgr, GsMgrStop(me));
    const __xar_msg = recvTimeout(30000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GsMgrStopped")) {
        const ok = __xar_m.ok;
        {
          const __xar_msg_2 = recvTimeout(5000n); // recv-match
          if (__xar_msg_2 === null) {
            null;
          } else {
            const __xar_m_2 = __xar_msg_2[1];
            if (((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null)))) &&
              ((p) => al_equal(p, mgr))(head(tail(__xar_m_2))))) {
              const p = head(tail(__xar_m_2));
              true;
            }
          }
        }
        return ok;
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, mgr)) {
          return null;
        }
      }
      return null;
    }
  }

  /** Client response body bound (16 MiB plus framing). */
  // local
  function grpcClientMaxBody(): bigint {
    return 16777221n;
  }

  /** Connect a cleartext h2c gRPC client to host:port; nil on failure. */
  /** @caps (!io !actors) */
  export function grpcConnect(host: string, port: bigint): GrpcClient | null {
    const fd = net.acrTcpConnectOpt(host, port, 10000n);
    if ((fd === null)) {
      return null;
    } else {
      const tr = h2.h2tcptransport(fd);
      const auth = (host + ":" + al_str(port));
      const c = h2.acrH2ConnectTransportOpts(tr, auth, "http", grpcClientMaxBody());
      if ((c === null)) {
        return null;
      } else {
        return makeGrpcclient(c, tr, null, auth, 0n, "", "");
      }
    }
  }

  /**
   * Connect a gRPC client over TLS 1.3 offering only ALPN "h2" (failing closed otherwise); opts are
   * acr-tls-connect-opts options ('ca-pem or 'pin, 'cipher-pref, and the mTLS client identity).
   */
  /** @caps (!io !fs-ro !actors !try) */
  export function grpcConnectTls(host: string, port: bigint, sni: string, opts: ReadonlyMap<string, string>): GrpcClient | null {
    const link = grpcH2ConnectTls(host, port, sni, opts);
    if ((link === null)) {
      return null;
    } else {
      const tr = grpctlslinkTransport(link);
      const auth = (((al_len(sni) > 0n) ? sni : host) + ":" + al_str(port));
      const c = h2.acrH2ConnectTransportOpts(tr, auth, "https", grpcClientMaxBody());
      if ((c === null)) {
        return null;
      } else {
        return makeGrpcclient(
          c,
          tr,
          grpctlslinkCtl(link),
          auth,
          grpctlslinkCipher(link),
          grpctlslinkAlpn(link),
          grpctlslinkPeerCert(link)
        );
      }
    }
  }

  /**
   * Request headers for a call: gRPC content-type, te: trailers, optional grpc-timeout, user agent,
   * and validated custom metadata.
   */
  // local
  function callHeaders(md: ReadonlyMap<string, string>, timeoutMs: bigint): ReadonlyMap<string, string> {
    const base = new Map([
      ["content-type", "application/grpc"],
      ["te", "trailers"],
      ["user-agent", "alien-grpc/1.0"]
    ]);
    const b1 = ((timeoutMs > 0n) ? mapPut(base, "grpc-timeout", grpcFormatTimeout(timeoutMs)) : base);
    return pairsToMap(mdToWire(md, mapKeys(md), null), b1);
  }

  /** Parse a grpc-status value: a decimal code, or -1 when malformed. */
  // local
  function parseStatus(s: string): bigint {
    if (((al_len(s) === 0n) || (al_len(s) > 2n))) {
      return -1n;
    } else {
      const v = parseDigits(s, 0n, al_len(s), 0n);
      if ((v > 16n)) {
        return -1n;
      } else {
        return v;
      }
    }
  }

  /** Build a failed response for paths that have neither messages nor response metadata. */
  // macro
  export function grpcStreamError(code: unknown, detail: unknown): unknown {
    return [sym("make-grpcstreamresponse"), code, detail, null, [sym("map")], [sym("map")]];
  }

  /**
   * Interpret gRPC status and message framing. A valid terminal status takes precedence over HTTP
   * fallback. H2Ok does not distinguish empty END_STREAM DATA from END_STREAM on initial headers.
   */
  // local
  function interpret(res: h2.H2result): GrpcStreamResponse {
    const __xar_m = res;
    if (false) {
      const headers = mdDecode(hdrs);
      const trailers = mdDecode(trl);
      const src = (((al_len(trl) === 0n) && (al_len(body) === 0n)) ? hdrs : trl);
      const code = parseStatus(al_map_get_or(src, "grpc-status", ""));
      const msg = grpcPctDecode(al_map_get_or(src, "grpc-message", ""));
      if (((!(status === 200n)) && ((code < 0n) || (code === 0n)))) {
        return makeGrpcstreamresponse(
          grpcHttpStatusToCode(status),
          ("HTTP status " + al_str(status)),
          null,
          headers,
          trailers
        );
      } else if (((!(al_truthy(grpcContentTypeP(al_map_get_or(hdrs, "content-type", ""))))) &&
        ((code < 0n) || (code === 0n)))) {
        return makeGrpcstreamresponse(2n, "invalid response content-type", null, headers, trailers);
      } else if ((code < 0n)) {
        return makeGrpcstreamresponse(13n, "missing or malformed grpc-status", null, headers, trailers);
      } else {
        const __xar_m_2 = pb.grpcDecodeStream(body);
        if (false) {
          return makeGrpcstreamresponse(13n, ("malformed grpc response frame: " + e), null, headers, trailers);
        }
        if (false) {
          if (al_truthy(framesCompressed(frames))) {
            return makeGrpcstreamresponse(13n, "compressed message without grpc-encoding", null, headers, trailers);
          } else {
            return makeGrpcstreamresponse(code, msg, framePayloads(frames, null), headers, trailers);
          }
        }
        return null;
      }
    }
    if (false) {
      return grpcStreamError(((code === 8n) ? 1n : ((code === 7n) ? 14n : 13n)), ("stream reset (HTTP/2 error " + al_str(code) + ")"));
    }
    if (false) {
      return grpcStreamError(14n, ("connection GOAWAY (HTTP/2 error " + al_str(code) + ")"));
    }
    if (false) {
      if (al_equal(detail, "request timeout")) {
        return grpcStreamError(4n, "deadline exceeded");
      } else {
        return grpcStreamError(14n, detail);
      }
    }
    return null;
  }

  /** True when any decoded frame sets the compressed flag. */
  // local
  function framesCompressed(fs: readonly pb.Grpcframe[]): boolean {
    if ((fs === null)) {
      return null;
    } else if (al_truthy(pb.grpcframeCompressed(head(fs)))) {
      return true;
    } else {
      return framesCompressed(tail(fs));
    }
  }

  /** Payloads of decoded frames in order. */
  // local
  function framePayloads(fs: readonly pb.Grpcframe[], acc: readonly string[]): readonly string[] {
    if ((fs === null)) {
      return reverse(acc);
    } else {
      return framePayloads(tail(fs), cons(pb.grpcframePayload(head(fs)), acc));
    }
  }

  /** One-shot replies isolate late admission, completion and reset messages from the next call. */
  export type GrpcCallReply = { tag: "GrpcCallDone"; from: Pid<GrpcCallReply>; res: h2.H2result };
  export function GrpcCallDone(from: Pid<GrpcCallReply>, res: h2.H2result): GrpcCallReply { return { tag: "GrpcCallDone", from, res }; }

  /**
   * Use only the time left after H2 admission. Every wait here (admission, response) ends by the deadline and a
   * timed-out request is cancelled without waiting for an answer, so the proxy running this exits right after the
   * deadline and grpc-call-raw can always collect its exit.
   */
  // local
  /** @caps (!io !actors) */
  function callH2(client: h2.H2client, path: string, body: string, md: ReadonlyMap<string, string>, timeoutP: boolean, until: bigint): h2.H2result {
    const left = msUntil(until, net.acrMonotonicNs());
    if ((left === 0n)) {
      return h2.h2err("request timeout");
    } else {
      const handle = h2.acrH2RequestAsyncWithin(
        client,
        "POST",
        path,
        callHeaders(md, (al_truthy(timeoutP) ? left : 0n)),
        body,
        left
      );
      const remaining = msUntil(until, net.acrMonotonicNs());
      const r = ((remaining === 0n) ? h2.h2err("request timeout") : h2.acrH2Await(handle, remaining));
      const sid = h2.h2streamhandleStreamId(handle);
      {
        const __xar_m = r;
        if (false) {
          if ((al_equal(detail, "request timeout") && (sid >= 0n))) {
            h2.acrH2CancelStream(client, sid);
          }
        } else {
          null;
        }
      }
      return r;
    }
  }

  /** Check every byte of a request :path from i (visible non-space ASCII only, preventing header injection). */
  // local
  function pathOkLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const c = al_at(s, i);
      return (al_bool((c >= 33n)) && al_bool((c <= 126n)));
    })())) {
      return pathOkLoop(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }

  /** True for a non-empty HTTP/2 :path beginning with '/' and holding only visible ASCII bytes. */
  // local
  function grpcPathOk(path: string): boolean {
    return (
      (al_len(path) > 0n)
        ? ((al_at(path, 0n) === 47n) ? pathOkLoop(path, 0n, al_len(path)) : null)
        : null
    );
  }

  /**
   * Upper bound on how long a call waits for its proxy's down notice once the proxy has replied or the deadline
   * passed. The proxy exits right after replying and every wait it makes ends by the deadline, so this is only
   * reached when the scheduler cannot run it for that long.
   */
  // local
  function callReapMs(): bigint {
    return 2000n;
  }

  /** Consume the down notice of a proxy that is exiting, so no monitor message outlives the call. */
  // local
  /** @caps !actors */
  function callReap(proxy: Pid<GrpcCallReply>): boolean {
    const __xar_msg = recvTimeout(callReapMs()); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, proxy)) {
          return true;
        }
      }
      return null;
    }
  }

  /**
   * After the caller's deadline: the proxy's own waits share it, so it now replies (a response that made the deadline
   * by the proxy's clock is still returned) or exits without replying. Either way its down notice is consumed.
   */
  // local
  /** @caps !actors */
  function callWindDown(proxy: Pid<GrpcCallReply>): h2.H2result {
    const __xar_msg = recvTimeout(callReapMs()); // recv-match
    if (__xar_msg === null) {
      return h2.h2err("request timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GrpcCallDone")) {
        const from = __xar_m.from;
        const r = __xar_m.res;
        if (al_equal(from, proxy)) {
          callReap(proxy);
          return r;
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, proxy)) {
          return h2.h2err("request timeout");
        }
      }
      return null;
    }
  }

  /**
   * Wait for the proxy's reply until the deadline, consuming its down notice on every path (reply, crash, deadline).
   * A normal exit without a reply means the proxy saw the deadline pass first, so it is DEADLINE_EXCEEDED rather than
   * a failure, whichever of that notice and this actor's own timer arrives first.
   */
  // local
  /** @caps (!io !actors) */
  function callAwait(proxy: Pid<GrpcCallReply>, until: bigint): h2.H2result {
    const __xar_msg = recvTimeout(msUntil(until, net.acrMonotonicNs())); // recv-match
    if (__xar_msg === null) {
      return callWindDown(proxy);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GrpcCallDone")) {
        const from = __xar_m.from;
        const r = __xar_m.res;
        if (al_equal(from, proxy)) {
          callReap(proxy);
          return r;
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        const reason = head(tail(tail(__xar_m)));
        if (al_equal(p, proxy)) {
          if (al_eq(reason, sym("normal"))) {
            return h2.h2err("request timeout");
          } else {
            return h2.h2err("request proxy failed");
          }
        }
      }
      return null;
    }
  }

  /**
   * Count admission and response time against one deadline in a monitored proxy actor, which absorbs every late H2
   * reply and replies at most once, before the deadline. The caller's mailbox is left exactly as it was: the proxy's
   * reply and down notice are both consumed. H2 owns uploads; it must discard queued outbound DATA if trailers-only
   * finishes a call early.
   */
  /** @caps (!io !actors) */
  export function grpcCallRaw(c: GrpcClient, path: string, body: string, md: ReadonlyMap<string, string>, timeoutMs: bigint): GrpcStreamResponse {
    if ((!al_truthy(grpcPathOk(path)))) {
      return grpcStreamError(3n, "invalid grpc request path");
    } else {
      const wait = ((timeoutMs > 0n) ? imin(timeoutMs, 86400000n) : 3600000n);
      const until = al_wrap((net.acrMonotonicNs() + al_wrap((wait * 1000000n))));
      const me: Pid<GrpcCallReply> = self();
      const proxy: Pid<GrpcCallReply> = spawn(
        (() => {
          const r = callH2(grpcclientH2(c), path, body, md, al_bool((timeoutMs > 0n)), until);
          if ((msUntil(until, net.acrMonotonicNs()) > 0n)) {
            send(me, GrpcCallDone(self(), r));
          }
          return sym("done");
        }),
        null
      );
      monitor(proxy);
      return interpret(callAwait(proxy, until));
    }
  }

  /** Perform a server-streaming call returning every response message. */
  /** @caps (!io !actors) */
  export function grpcCallStream(c: GrpcClient, service: string, method: string, req: string, md: ReadonlyMap<string, string>, timeoutMs: bigint): GrpcStreamResponse {
    const __xar_m = pb.grpcEncodeFrame(null, req);
    if (false) {
      return grpcStreamError(8n, e);
    }
    if (false) {
      return grpcCallRaw(c, ("/" + service + "/" + method), wire, md, timeoutMs);
    }
    return null;
  }

  /** Perform a unary call: a successful response must carry exactly one message. */
  /** @caps (!io !actors) */
  export function grpcCall(c: GrpcClient, service: string, method: string, req: string, md: ReadonlyMap<string, string>, timeoutMs: bigint): GrpcResponse {
    const r = grpcCallStream(c, service, method, req, md, timeoutMs);
    const msgs = grpcstreamresponseMessages(r);
    const hs = grpcstreamresponseHeaders(r);
    const ts = grpcstreamresponseTrailers(r);
    if ((!(grpcstreamresponseStatus(r) === 0n))) {
      return makeGrpcresponse(grpcstreamresponseStatus(r), grpcstreamresponseMessage(r), "", hs, ts);
    } else if ((!(al_len(msgs) === 1n))) {
      return makeGrpcresponse(
        13n,
        ("unary response must carry exactly one message, got " + al_str(al_len(msgs))),
        "",
        hs,
        ts
      );
    } else {
      return makeGrpcresponse(0n, grpcstreamresponseMessage(r), head(msgs), hs, ts);
    }
  }

  /** Rotate the client's TLS sending keys (asking the server to rotate too when request-peer); nil on h2c. */
  /** @caps !actors */
  export function grpcRekey(c: GrpcClient, requestPeer: boolean): boolean {
    const ctl = grpcclientCtl(c);
    if ((ctl === null)) {
      return null;
    } else {
      return grpcH2TlsRekey(ctl, requestPeer);
    }
  }

  /** Close a client, returning nil unless the transport has actually closed within the close budget. */
  /** @caps (!io !actors) */
  export function grpcClose(c: GrpcClient): boolean {
    const __xar_m = grpcclientTransport(c);
    if (false) {
      return h2.acrH2Close(grpcclientH2(c));
    }
    if (false) {
      const until = tlsUntil(5000n);
      monitor(writer);
      const ok = h2.acrH2Close(grpcclientH2(c));
      const __xar_msg = recvTimeout(tlsLeft(until)); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m_2 = __xar_msg[1];
        if ((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null))))) {
          const p = head(tail(__xar_m_2));
          const reason = head(tail(tail(__xar_m_2)));
          if (al_equal(p, writer)) {
            return (al_truthy(ok) ? al_eq(reason, sym("normal")) : null);
          }
        }
        return null;
      }
    }
    return null;
  }

}

