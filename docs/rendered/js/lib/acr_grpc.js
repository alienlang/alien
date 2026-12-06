// [Alien pure view (js) | 189 fns, 28 structs | 113 effectful]
// effects: spawn=12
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_grpc

// export: grpc-ok, grpc-cancelled, grpc-unknown, grpc-invalid-argument, grpc-deadline-exceeded, grpc-not-found, grpc-already-exists, grpc-permission-denied, grpc-resource-exhausted, grpc-failed-precondition, grpc-aborted, grpc-out-of-range, grpc-unimplemented, grpc-internal, grpc-unavailable, grpc-data-loss, grpc-unauthenticated, grpc-status-name, grpc-code, grpctlsctl, grpctlskeyupdate, grpctlslink, make-grpctlslink, grpctlslink-transport, grpctlslink-ctl, grpctlslink-cipher, grpctlslink-alpn, grpctlslink-peer-cert, grpcreply, make-grpcreply, grpcreply-payload, grpcreply-status, grpcreply-message, grpcreply-trailers, grpcstatus, make-grpcstatus, grpcstatus-status, grpcstatus-message, grpcstatus-trailers, grpcunaryfn, grpcstreamfn, grpcemitter, grpc-emit, grpcroutes, make-grpcroutes, grpcroutes-unary, grpcroutes-stream, grpcunaryfnof, grpcstreamfnof, grpcroutesof, make-grpcroutesof, grpcroutesof-unary, grpcroutesof-stream, grpcunarym, make-grpcunarym, grpcunarym-f, grpcstreamm, make-grpcstreamm, grpcstreamm-f, grpcresponse, make-grpcresponse, grpcresponse-status, grpcresponse-message, grpcresponse-payload, grpcresponse-headers, grpcresponse-trailers, grpcstreamresponse, make-grpcstreamresponse, grpcstreamresponse-status, grpcstreamresponse-message, grpcstreamresponse-messages, grpcstreamresponse-headers, grpcstreamresponse-trailers, grpcserveropts, make-grpcserveropts, grpcserveropts-max-recv, grpcserveropts-max-send, grpcserveropts-max-streams, grpcserveropts-max-handler-ms, grpcserveropts-acceptors, grpcserveropts-handshake-ms, grpcserveropts-idle-ms, grpc-max-message, grpcclient, grpcclient-h2, grpcclient-transport, grpcclient-ctl, grpcclient-authority, grpcclient-cipher, grpcclient-alpn, grpcclient-peer-cert, grpcserver, grpcserver-port, grpc-reply-full, grpc-ok, grpc-error, grpc-status-ok, grpc-status-error, grpc-new-routes, grpc-route-unary, grpc-route-stream, grpc-default-server-opts, grpc-pct-encode, grpc-pct-decode, grpc-base64-encode, grpc-base64-decode, grpc-binary-metadata-values, grpc-parse-timeout, grpc-format-timeout, grpc-http-status-to-code, grpc-h2-tls-transport, grpc-h2-start-tls, grpc-h2-connect-tls, grpc-h2-tls-rekey, grpc-server-start, grpc-server-start-opts, grpc-server-start-tls, grpc-server-start-tls-opts, gsmsg, gsdispatchof, grpc-dispatch-unary, grpc-dispatch-stream, grpc-server-start-dispatch-opts, grpc-server-start-dispatch-tls-opts, grpc-server-port, grpc-server-stop, grpc-connect, grpc-connect-tls, grpc-call, grpc-call-stream, grpc-call-raw, grpc-rekey, grpc-close

// import acr_net as net

// import acr_h2 as h2

// import acr_tls as tls

// import acr_proto as pb

// import acr_supervisor as sup

// import result

// import acr_grpc_codec as gc

// import acr_grpc_tls as gt

/** gRPC status 0: the call completed successfully. */
/** @returns {bigint} */
function acr_grpc__grpcOk() {
  return 0n;
}

/** gRPC status 1: the call was cancelled (typically by the caller). */
/** @returns {bigint} */
function acr_grpc__grpcCancelled() {
  return 1n;
}

/** gRPC status 2: unknown error (also used for unmapped HTTP statuses and crashed handlers). */
/** @returns {bigint} */
function acr_grpc__grpcUnknown() {
  return 2n;
}

/** gRPC status 3: the client supplied an invalid argument. */
/** @returns {bigint} */
function acr_grpc__grpcInvalidArgument() {
  return 3n;
}

/** gRPC status 4: the deadline expired before the call completed. */
/** @returns {bigint} */
function acr_grpc__grpcDeadlineExceeded() {
  return 4n;
}

/** gRPC status 5: a requested entity was not found. */
/** @returns {bigint} */
function acr_grpc__grpcNotFound() {
  return 5n;
}

/** gRPC status 6: the entity the client tried to create already exists. */
/** @returns {bigint} */
function acr_grpc__grpcAlreadyExists() {
  return 6n;
}

/** gRPC status 7: the caller lacks permission for the operation. */
/** @returns {bigint} */
function acr_grpc__grpcPermissionDenied() {
  return 7n;
}

/** gRPC status 8: a resource (such as the message size bound) was exhausted. */
/** @returns {bigint} */
function acr_grpc__grpcResourceExhausted() {
  return 8n;
}

/** gRPC status 9: the system is not in a state required for the operation. */
/** @returns {bigint} */
function acr_grpc__grpcFailedPrecondition() {
  return 9n;
}

/** gRPC status 10: the operation was aborted (concurrency conflict). */
/** @returns {bigint} */
function acr_grpc__grpcAborted() {
  return 10n;
}

/** gRPC status 11: the operation was attempted past the valid range. */
/** @returns {bigint} */
function acr_grpc__grpcOutOfRange() {
  return 11n;
}

/** gRPC status 12: the method is not implemented or not registered. */
/** @returns {bigint} */
function acr_grpc__grpcUnimplemented() {
  return 12n;
}

/** gRPC status 13: an internal invariant (including wire framing) was broken. */
/** @returns {bigint} */
function acr_grpc__grpcInternal() {
  return 13n;
}

/** gRPC status 14: the service is unavailable (transport failure, refused stream, GOAWAY). */
/** @returns {bigint} */
function acr_grpc__grpcUnavailable() {
  return 14n;
}

/** gRPC status 15: unrecoverable data loss or corruption. */
/** @returns {bigint} */
function acr_grpc__grpcDataLoss() {
  return 15n;
}

/** gRPC status 16: the request lacks valid authentication credentials. */
/** @returns {bigint} */
function acr_grpc__grpcUnauthenticated() {
  return 16n;
}

/** Canonical upper-case name of a gRPC status code, or "CODE_<n>" for codes outside 0..16. */
/** @param {bigint} code @returns {string} */
function acr_grpc__grpcStatusName(code) {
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
/** @param {string} name @returns {bigint} */
function acr_grpc__grpcCode(name) {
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
  return acr_grpc__codeIndex(names, name, 0n);
}

/** Position of name in names from i, or -1. */
// local
/** @param {readonly string[]} names @param {string} name @param {bigint} i @returns {bigint} */
function acr_grpc__codeIndex(names, name, i) {
  if ((names === null)) {
    return -1n;
  } else if (al_eq(head(names), name)) {
    return i;
  } else {
    return acr_grpc__codeIndex(tail(names), name, al_wrap((i + 1n)));
  }
}

/** Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol. */
/** @typedef {{ tag: "AcrGrpc__GrpcTlsKeyUpdate", requestPeer: boolean } | { tag: "AcrGrpc__GrpcTlsPeerUpdated" }} AcrGrpc__GrpcTlsCtl */
/** @param {boolean} requestPeer @returns {AcrGrpc__GrpcTlsCtl} */
function AcrGrpc__GrpcTlsKeyUpdate(requestPeer) { return { tag: "AcrGrpc__GrpcTlsKeyUpdate", requestPeer }; }
/** @returns {AcrGrpc__GrpcTlsCtl} */
function AcrGrpc__GrpcTlsPeerUpdated() { return { tag: "AcrGrpc__GrpcTlsPeerUpdated" }; }

/**
 * An established TLS 1.3 ALPN h2 link: the actor-backed H2 transport, the writer's control handle,
 * and the negotiated cipher suite, ALPN protocol and peer certificate (DER, "" when none).
 */
class AcrGrpc__GrpcTlsLink {
  constructor(transport, ctl, cipher, alpn, peerCert) {
    this.transport = transport;
    this.ctl = ctl;
    this.cipher = cipher;
    this.alpn = alpn;
    this.peerCert = peerCert;
    Object.freeze(this);
  }
}

/**
 * Unary handler result: response message bytes (sent only when status is GRPC-OK), status code,
 * status message, and custom trailing metadata.
 */
class AcrGrpc__GrpcReply {
  constructor(payload, status, message, trailers) {
    this.payload = payload;
    this.status = status;
    this.message = message;
    this.trailers = trailers;
    Object.freeze(this);
  }
}

/** Final status of a server-streaming handler (its messages were already sent by emit). */
class AcrGrpc__GrpcStatus {
  constructor(status, message, trailers) {
    this.status = status;
    this.message = message;
    this.trailers = trailers;
    Object.freeze(this);
  }
}

/** Unary method implementation: (request bytes, metadata) -> GrpcReply, publishing its own effects !e. */
/** @typedef {((a0: string, a1: ReadonlyMap<string, string>) => AcrGrpc__GrpcReply)} AcrGrpc__GrpcUnaryFnOf */

/** Unary handler at the default ACR handler effects, for callers naming the type without an !e. */
/** @typedef {AcrGrpc__GrpcUnaryFnOf} AcrGrpc__GrpcUnaryFn */

/** One registered unary method; the nominal wrapper keeps route maps free of raw callback containers. */
class AcrGrpc__GrpcUnaryM {
  constructor(f) {
    this.f = f;
    Object.freeze(this);
  }
}

/** Handle given to a server-streaming handler for sending response messages with grpc-emit. */
class AcrGrpc__GrpcEmitter {
  constructor(coord, sid, me) {
    this.coord = coord;
    this.sid = sid;
    this.me = me;
    Object.freeze(this);
  }
}

/** Server-streaming method implementation: (request, metadata, emitter) -> GrpcStatus, effects !e. */
/** @typedef {((a0: string, a1: ReadonlyMap<string, string>, a2: AcrGrpc__GrpcEmitter) => AcrGrpc__GrpcStatus)} AcrGrpc__GrpcStreamFnOf */

/** Server-streaming handler at the default ACR handler effects. */
/** @typedef {AcrGrpc__GrpcStreamFnOf} AcrGrpc__GrpcStreamFn */

/** One registered server-streaming method, wrapped like GrpcUnaryM. */
class AcrGrpc__GrpcStreamM {
  constructor(f) {
    this.f = f;
    Object.freeze(this);
  }
}

/**
 * Route tables keyed by "/<service>/<method>"; the covariant !e publishes every handler's effects,
 * so one table may mix pure and effectful methods and the server dispatches them statically.
 */
class AcrGrpc__GrpcRoutesOf {
  constructor(unary, stream) {
    this.unary = unary;
    this.stream = stream;
    Object.freeze(this);
  }
}

/** Route table at the default ACR handler effects. */
/** @typedef {AcrGrpc__GrpcRoutesOf} AcrGrpc__GrpcRoutes */

/**
 * Outcome of a unary call: status code, decoded grpc-message, response message bytes ("" unless OK),
 * initial response headers, and trailers (empty for trailers-only responses).
 */
class AcrGrpc__GrpcResponse {
  constructor(status, message, payload, headers, trailers) {
    this.status = status;
    this.message = message;
    this.payload = payload;
    this.headers = headers;
    this.trailers = trailers;
    Object.freeze(this);
  }
}

/** Outcome of a server-streaming call: like GrpcResponse but with every received message in order. */
class AcrGrpc__GrpcStreamResponse {
  constructor(status, message, messages, headers, trailers) {
    this.status = status;
    this.message = message;
    this.messages = messages;
    this.headers = headers;
    this.trailers = trailers;
    Object.freeze(this);
  }
}

/**
 * Server bounds: message sizes (clamped to the 16 MiB framing limit), streams per connection, RPC
 * lifetime (0 = only grpc-timeout), acceptors (compatibility only), handshake timeout, and the idle
 * budget after which a connection with no progress is closed with GOAWAY. 256 connections per server.
 */
class AcrGrpc__GrpcServerOpts {
  constructor(maxRecv, maxSend, maxStreams, maxHandlerMs, acceptors, handshakeMs, idleMs) {
    this.maxRecv = maxRecv;
    this.maxSend = maxSend;
    this.maxStreams = maxStreams;
    this.maxHandlerMs = maxHandlerMs;
    this.acceptors = acceptors;
    this.handshakeMs = handshakeMs;
    this.idleMs = idleMs;
    Object.freeze(this);
  }
}

/**
 * A connected gRPC client: the multiplexed HTTP/2 client, its transport, the TLS control handle (nil
 * for h2c), and the negotiated TLS metadata (cipher 0 and "" fields for h2c).
 */
class AcrGrpc__GrpcClient {
  constructor(h2, transport, ctl, authority, cipher, alpn, peerCert) {
    this.h2 = h2;
    this.transport = transport;
    this.ctl = ctl;
    this.authority = authority;
    this.cipher = cipher;
    this.alpn = alpn;
    this.peerCert = peerCert;
    Object.freeze(this);
  }
}

/** Running gRPC server handle. */
class AcrGrpc__GrpcServer {
  constructor(lfd, port, mgr) {
    this.lfd = lfd;
    this.port = port;
    this.mgr = mgr;
    Object.freeze(this);
  }
}

/**
 * Messages handled by a server connection coordinator: frames and end-of-input from its reader,
 * streamed messages and final statuses from handler actors, and the stop signal.
 */
/** @typedef {{ tag: "AcrGrpc__GsInFrame", frame: h2.H2frame, atNs: bigint } | { tag: "AcrGrpc__GsInEnd", code: bigint, detail: string } | { tag: "AcrGrpc__GsEmit", sid: bigint, data: string, replyTo: Pid<AcrGrpc__GsAck>, token: bigint } | { tag: "AcrGrpc__GsEmitCancel", sid: bigint, token: bigint } | { tag: "AcrGrpc__GsFinish", sid: bigint, status: bigint, message: string, payload: string, unary: boolean, trailers: ReadonlyMap<string, string> } | { tag: "AcrGrpc__GsStop" }} AcrGrpc__GsMsg */
/** @param {h2.H2frame} frame @param {bigint} atNs @returns {AcrGrpc__GsMsg} */
function AcrGrpc__GsInFrame(frame, atNs) { return { tag: "AcrGrpc__GsInFrame", frame, atNs }; }
/** @param {bigint} code @param {string} detail @returns {AcrGrpc__GsMsg} */
function AcrGrpc__GsInEnd(code, detail) { return { tag: "AcrGrpc__GsInEnd", code, detail }; }
/** @param {bigint} sid @param {string} data @param {Pid<AcrGrpc__GsAck>} replyTo @param {bigint} token @returns {AcrGrpc__GsMsg} */
function AcrGrpc__GsEmit(sid, data, replyTo, token) { return { tag: "AcrGrpc__GsEmit", sid, data, replyTo, token }; }
/** @param {bigint} sid @param {bigint} token @returns {AcrGrpc__GsMsg} */
function AcrGrpc__GsEmitCancel(sid, token) { return { tag: "AcrGrpc__GsEmitCancel", sid, token }; }
/** @param {bigint} sid @param {bigint} status @param {string} message @param {string} payload @param {boolean} unary @param {ReadonlyMap<string, string>} trailers @returns {AcrGrpc__GsMsg} */
function AcrGrpc__GsFinish(sid, status, message, payload, unary, trailers) { return { tag: "AcrGrpc__GsFinish", sid, status, message, payload, unary, trailers }; }
/** @returns {AcrGrpc__GsMsg} */
function AcrGrpc__GsStop() { return { tag: "AcrGrpc__GsStop" }; }

/** Acknowledgement to a streaming handler's emit: t once the message is queued within the bound. */
/** @typedef {{ tag: "AcrGrpc__GsAckOk", token: bigint, ok: boolean }} AcrGrpc__GsAck */
/** @param {bigint} token @param {boolean} ok @returns {AcrGrpc__GsAck} */
function AcrGrpc__GsAckOk(token, ok) { return { tag: "AcrGrpc__GsAckOk", token, ok }; }

/** The coordinator admits just one frame at a time from the reader. */
/** @typedef {{ tag: "AcrGrpc__GsReadNext" }} AcrGrpc__GsReadAck */
/** @returns {AcrGrpc__GsReadAck} */
function AcrGrpc__GsReadNext() { return { tag: "AcrGrpc__GsReadNext" }; }

/** Messages to a handler watcher: the handler finished, or the stream was cancelled. */
/** @typedef {{ tag: "AcrGrpc__GsHandlerFin" } | { tag: "AcrGrpc__GsWatchCancel" }} AcrGrpc__GsWatchMsg */
/** @returns {AcrGrpc__GsWatchMsg} */
function AcrGrpc__GsHandlerFin() { return { tag: "AcrGrpc__GsHandlerFin" }; }
/** @returns {AcrGrpc__GsWatchMsg} */
function AcrGrpc__GsWatchCancel() { return { tag: "AcrGrpc__GsWatchCancel" }; }

/** Messages handled by the server manager actor that owns every live connection. */
/** @typedef {{ tag: "AcrGrpc__GsMgrAccept", tr: h2.H2transport, peerCert: string, acceptor: Pid<AcrGrpc__GsAcceptAck>, deadline: bigint } | { tag: "AcrGrpc__GsMgrAcceptorDone" } | { tag: "AcrGrpc__GsMgrStop", replyTo: Pid<AcrGrpc__GsMgrReply> }} AcrGrpc__GsMgrMsg */
/** @param {h2.H2transport} tr @param {string} peerCert @param {Pid<AcrGrpc__GsAcceptAck>} acceptor @param {bigint} deadline @returns {AcrGrpc__GsMgrMsg} */
function AcrGrpc__GsMgrAccept(tr, peerCert, acceptor, deadline) { return { tag: "AcrGrpc__GsMgrAccept", tr, peerCert, acceptor, deadline }; }
/** @returns {AcrGrpc__GsMgrMsg} */
function AcrGrpc__GsMgrAcceptorDone() { return { tag: "AcrGrpc__GsMgrAcceptorDone" }; }
/** @param {Pid<AcrGrpc__GsMgrReply>} replyTo @returns {AcrGrpc__GsMgrMsg} */
function AcrGrpc__GsMgrStop(replyTo) { return { tag: "AcrGrpc__GsMgrStop", replyTo }; }

/** Report from a TLS handshake actor to its accept loop: its socket is no longer the loop's to close. */
/** @typedef {{ tag: "AcrGrpc__GsHsDone", acceptor: Pid<AcrGrpc__GsAcceptAck> }} AcrGrpc__GsPoolMsg */
/** @param {Pid<AcrGrpc__GsAcceptAck>} acceptor @returns {AcrGrpc__GsPoolMsg} */
function AcrGrpc__GsHsDone(acceptor) { return { tag: "AcrGrpc__GsHsDone", acceptor }; }

/** Acknowledgement transfers transport ownership; the acceptor closes on refusal or timeout. */
/** @typedef {{ tag: "AcrGrpc__GsAcceptAcked", deadline: bigint, owned: boolean }} AcrGrpc__GsAcceptAck */
/** @param {bigint} deadline @param {boolean} owned @returns {AcrGrpc__GsAcceptAck} */
function AcrGrpc__GsAcceptAcked(deadline, owned) { return { tag: "AcrGrpc__GsAcceptAcked", deadline, owned }; }

/** Reply from the server manager once shutdown completed. */
/** @typedef {{ tag: "AcrGrpc__GsMgrStopped", ok: boolean }} AcrGrpc__GsMgrReply */
/** @param {boolean} ok @returns {AcrGrpc__GsMgrReply} */
function AcrGrpc__GsMgrStopped(ok) { return { tag: "AcrGrpc__GsMgrStopped", ok }; }

/**
 * Per-stream server state: path, headers and body chunks, receive and send window accounting, queued
 * response bytes, pending trailers, an emit waiter, the RPC deadline, and the last request-byte time.
 */
class AcrGrpc__GsStream {
  constructor(path, headers, chunks, recvBytes, recvWin, unacked, remoteClosed, watcher, sendWin, respStarted, out, outOff, outBytes, trailers, finished, waiter, deadline, rxAt) {
    this.path = path;
    this.headers = headers;
    this.chunks = chunks;
    this.recvBytes = recvBytes;
    this.recvWin = recvWin;
    this.unacked = unacked;
    this.remoteClosed = remoteClosed;
    this.watcher = watcher;
    this.sendWin = sendWin;
    this.respStarted = respStarted;
    this.out = out;
    this.outOff = outOff;
    this.outBytes = outBytes;
    this.trailers = trailers;
    this.finished = finished;
    this.waiter = waiter;
    this.deadline = deadline;
    this.rxAt = rxAt;
    Object.freeze(this);
  }
}

/**
 * Dispatch thunk of a running server: starts the method registered at path for one stream, in the
 * handler actor itself. Its !e publishes the handler capabilities, so no dispatch here is dynamic.
 */
/** @typedef {((a0: Pid<AcrGrpc__GsMsg>, a1: bigint, a2: string, a3: string, a4: ReadonlyMap<string, string>) => boolean)} AcrGrpc__GsDispatchOf */

/**
 * What a running server dispatches through: a caller-supplied thunk or a route table (use-routes
 * selects). Both publish their handlers' effects as the covariant !e, so no call here is dynamic.
 */
class AcrGrpc__GsDisp {
  constructor(thunk, routes, useRoutes) {
    this.thunk = thunk;
    this.routes = routes;
    this.useRoutes = useRoutes;
    Object.freeze(this);
  }
}

/**
 * Server connection coordinator state threaded through its actor loop; wbuf holds wire bytes (newest
 * first), progress-at the last progress event, activity its count, rx-progress the body bytes since
 * the last unit, and watchers every live handler watcher, cancelled ones included.
 */
class AcrGrpc__GsConn {
  constructor(tr, dec, enc, streams, lastSid, contSid, contChunks, contEs, connRecvWin, connUnacked, connSendWin, peerInitWin, peerMaxFrame, gotSettings, goawayIn, wbuf, routesDispatch, routesPaths, opts, peerCert, prefaceUntil, contAt, progressAt, activity, rxProgress, watchers) {
    this.tr = tr;
    this.dec = dec;
    this.enc = enc;
    this.streams = streams;
    this.lastSid = lastSid;
    this.contSid = contSid;
    this.contChunks = contChunks;
    this.contEs = contEs;
    this.connRecvWin = connRecvWin;
    this.connUnacked = connUnacked;
    this.connSendWin = connSendWin;
    this.peerInitWin = peerInitWin;
    this.peerMaxFrame = peerMaxFrame;
    this.gotSettings = gotSettings;
    this.goawayIn = goawayIn;
    this.wbuf = wbuf;
    this.routesDispatch = routesDispatch;
    this.routesPaths = routesPaths;
    this.opts = opts;
    this.peerCert = peerCert;
    this.prefaceUntil = prefaceUntil;
    this.contAt = contAt;
    this.progressAt = progressAt;
    this.activity = activity;
    this.rxProgress = rxProgress;
    this.watchers = watchers;
    Object.freeze(this);
  }
}

/** Result of applying a SETTINGS payload: err is 0 or an HTTP/2 error code. */
class AcrGrpc__GsSet {
  constructor(err, st) {
    this.err = err;
    this.st = st;
    Object.freeze(this);
  }
}

/** Result of one round-robin DATA drain pass. */
class AcrGrpc__GsPass {
  constructor(st, progressed) {
    this.st = st;
    this.progressed = progressed;
    Object.freeze(this);
  }
}

/** Percent-encode a status message for the grpc-message header. */
/** @param {string} s @returns {string} */
function acr_grpc__grpcPctEncode(s) {
  return gc.grpcPctEncode(s);
}

/** Decode a percent-encoded grpc-message value. */
/** @param {string} s @returns {string} */
function acr_grpc__grpcPctDecode(s) {
  return gc.grpcPctDecode(s);
}

/** Base64-encode binary metadata ("-bin" header values). */
/** @param {string} s @returns {string} */
function acr_grpc__grpcBase64Encode(s) {
  return gc.grpcBase64Encode(s);
}

/** Decode padded or unpadded Base64 (gRPC binary metadata); nil when malformed. */
/** @param {string} s @returns {(string | null)} */
function acr_grpc__grpcBase64Decode(s) {
  return gc.grpcBase64Decode(s);
}

/**
 * Read all decoded occurrences of a binary metadata key, in wire order.
 * The ordinary metadata lookup still returns the first occurrence for compatibility.
 */
/** @param {ReadonlyMap<string, string>} md @param {string} k @returns {readonly string[]} */
function acr_grpc__grpcBinaryMetadataValues(md, k) {
  return gc.grpcBinaryMetadataValues(md, k);
}

/**
 * Parse a grpc-timeout value (1..8 ASCII digits plus unit H, M, S, m, u or n) into milliseconds,
 * rounding sub-millisecond units up; -1 when malformed.
 */
/** @param {string} s @returns {bigint} */
function acr_grpc__grpcParseTimeout(s) {
  return gc.grpcParseTimeout(s);
}

/** Format a millisecond deadline as grpc-timeout ("250m", or whole seconds when too large). */
/** @param {bigint} ms @returns {string} */
function acr_grpc__grpcFormatTimeout(ms) {
  return gc.grpcFormatTimeout(ms);
}

/** Map a non-200 HTTP status to a gRPC code (gRPC HTTP-to-gRPC status mapping). */
/** @param {bigint} status @returns {bigint} */
function acr_grpc__grpcHttpStatusToCode(status) {
  return gc.grpcHttpStatusToCode(status);
}

/** Build a unary handler reply. */
/** @param {string} payload @param {bigint} status @param {string} message @param {ReadonlyMap<string, string>} trailers @returns {AcrGrpc__GrpcReply} */
function acr_grpc__grpcReplyFull(payload, status, message, trailers) {
  return acr_grpc__makeGrpcreply(payload, status, message, trailers);
}

/** Successful unary reply carrying payload and no custom trailers. */
/** @param {string} payload @returns {AcrGrpc__GrpcReply} */
function acr_grpc__grpcOk(payload) {
  return acr_grpc__makeGrpcreply(payload, 0n, "", new Map());
}

/** Failed unary reply (sent as a trailers-only response). */
/** @param {bigint} status @param {string} message @returns {AcrGrpc__GrpcReply} */
function acr_grpc__grpcError(status, message) {
  return acr_grpc__makeGrpcreply("", status, message, new Map());
}

/** Successful final status for a server-streaming handler. */
/** @returns {AcrGrpc__GrpcStatus} */
function acr_grpc__grpcStatusOk() {
  return acr_grpc__makeGrpcstatus(0n, "", new Map());
}

/** Failed final status for a server-streaming handler. */
/** @param {bigint} status @param {string} message @returns {AcrGrpc__GrpcStatus} */
function acr_grpc__grpcStatusError(status, message) {
  return acr_grpc__makeGrpcstatus(status, message, new Map());
}

/** An empty route table. It is pure, so covariance widens it into whatever effects its methods use. */
/** @returns {AcrGrpc__GrpcRoutesOf} */
function acr_grpc__grpcNewRoutes() {
  const u = new Map();
  const s = new Map();
  return acr_grpc__makeGrpcroutesof(u, s);
}

/** Build a route table from its unary and server-streaming method maps (back-compat constructor). */
/** @param {ReadonlyMap<string, AcrGrpc__GrpcUnaryM>} unary @param {ReadonlyMap<string, AcrGrpc__GrpcStreamM>} stream @caps !e @returns {AcrGrpc__GrpcRoutesOf} */
function acr_grpc__makeGrpcroutes(unary, stream) {
  return acr_grpc__makeGrpcroutesof(unary, stream);
}

/** Unary method map of a route table (back-compat accessor). */
/** @param {AcrGrpc__GrpcRoutesOf} routes @caps !e @returns {ReadonlyMap<string, AcrGrpc__GrpcUnaryM>} */
function acr_grpc__grpcroutesUnary(routes) {
  return acr_grpc__grpcroutesofUnary(routes);
}

/** Server-streaming method map of a route table (back-compat accessor). */
/** @param {AcrGrpc__GrpcRoutesOf} routes @caps !e @returns {ReadonlyMap<string, AcrGrpc__GrpcStreamM>} */
function acr_grpc__grpcroutesStream(routes) {
  return acr_grpc__grpcroutesofStream(routes);
}

/** Register a unary method under /<service>/<method> (replacing any method at that path). */
/** @param {AcrGrpc__GrpcRoutesOf} routes @param {string} service @param {string} method @param {AcrGrpc__GrpcUnaryFnOf} f @caps !e @returns {AcrGrpc__GrpcRoutesOf} */
function acr_grpc__grpcRouteUnary(routes, service, method, f) {
  const path = ("/" + service + "/" + method);
  return acr_grpc__makeGrpcroutesof(
    mapPut(acr_grpc__grpcroutesofUnary(routes), path, acr_grpc__makeGrpcunarym(f)),
    mapDel(acr_grpc__grpcroutesofStream(routes), path)
  );
}

/** Register a server-streaming method under /<service>/<method> (replacing any method at that path). */
/** @param {AcrGrpc__GrpcRoutesOf} routes @param {string} service @param {string} method @param {AcrGrpc__GrpcStreamFnOf} f @caps !e @returns {AcrGrpc__GrpcRoutesOf} */
function acr_grpc__grpcRouteStream(routes, service, method, f) {
  const path = ("/" + service + "/" + method);
  return acr_grpc__makeGrpcroutesof(
    mapDel(acr_grpc__grpcroutesofUnary(routes), path),
    mapPut(acr_grpc__grpcroutesofStream(routes), path, acr_grpc__makeGrpcstreamm(f))
  );
}

/** Add every key of a method map to a path set. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function acr_grpc__pathSetAdd(ks, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return acr_grpc__pathSetAdd(tail(ks), mapPut(acc, head(ks), true));
  }
}

/**
 * Registered method paths of a route table. The connection engine answers unknown methods from
 * this set, so it never has to hold the handlers themselves to know a path exists.
 */
// local
/** @param {AcrGrpc__GrpcRoutesOf} routes @caps !e @returns {ReadonlyMap<string, boolean>} */
function acr_grpc__routePaths(routes) {
  return acr_grpc__pathSetAdd(mapKeys(acr_grpc__grpcroutesofUnary(routes)), acr_grpc__pathSetAdd(mapKeys(acr_grpc__grpcroutesofStream(routes)), new Map()));
}

/**
 * Default server bounds: 4 MiB messages, 100 streams, no extra handler limit, acceptors 4 (unused),
 * 10 s TLS handshakes, 15 s idle budget.
 */
/** @returns {AcrGrpc__GrpcServerOpts} */
function acr_grpc__grpcDefaultServerOpts() {
  return acr_grpc__makeGrpcserveropts(4194304n, 4194304n, 100n, 0n, 4n, 10000n, 15000n);
}

/** Largest gRPC message the 5-byte framing carries (16 MiB); max-recv and max-send are clamped to it. */
/** @returns {bigint} */
function acr_grpc__grpcMaxMessage() {
  return 16777216n;
}

/** Clamp v into [lo, hi], replacing a non-positive value with dflt first. */
// local
/** @param {bigint} v @param {bigint} dflt @param {bigint} lo @param {bigint} hi @returns {bigint} */
function acr_grpc__clampOpt(v, dflt, lo, hi) {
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
/** @param {AcrGrpc__GrpcServerOpts} o @returns {AcrGrpc__GrpcServerOpts} */
function acr_grpc__gsNormOpts(o) {
  return acr_grpc__makeGrpcserveropts(
    acr_grpc__clampOpt(acr_grpc__grpcserveroptsMaxRecv(o), 4194304n, 1n, acr_grpc__grpcMaxMessage()),
    acr_grpc__clampOpt(acr_grpc__grpcserveroptsMaxSend(o), 4194304n, 1n, acr_grpc__grpcMaxMessage()),
    acr_grpc__clampOpt(acr_grpc__grpcserveroptsMaxStreams(o), 100n, 1n, 2147483647n),
    (
      (acr_grpc__grpcserveroptsMaxHandlerMs(o) > 0n)
        ? gc.imin(acr_grpc__grpcserveroptsMaxHandlerMs(o), 1000000000n)
        : 0n
    ),
    acr_grpc__clampOpt(acr_grpc__grpcserveroptsAcceptors(o), 4n, 1n, 256n),
    acr_grpc__clampOpt(acr_grpc__grpcserveroptsHandshakeMs(o), 10000n, 1n, 86400000n),
    acr_grpc__clampOpt(acr_grpc__grpcserveroptsIdleMs(o), 15000n, 1n, 86400000n)
  );
}

/** Give each authenticated requested KeyUpdate priority over the next application record. */
// local
/** @param {bigint} fd @param {gt.Grpctlsdir} d @param {bigint} until @caps (!io !actors) @returns {(gt.Grpctlsdir | null)} */
function acr_grpc__tlsWriteOwed(fd, d, until) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return d;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GrpcTlsPeerUpdated")) {
      const next = gt.tlsWriteUpdate(fd, d, null, until);
      if ((next === null)) {
        return null;
      } else {
        return acr_grpc__tlsWriteOwed(fd, next, until);
      }
    }
    return null;
  }
}

/** Chunk a transport write into TLS records, sharing the same deadline throughout. */
// local
/** @param {bigint} fd @param {gt.Grpctlsdir} d @param {string} data @param {bigint} off @param {bigint} until @caps (!io !actors) @returns {(gt.Grpctlsdir | null)} */
function acr_grpc__tlsWriteData(fd, d, data, off, until) {
  if ((off === al_len(data))) {
    return d;
  } else {
    const end = gc.imin(al_len(data), al_wrap((off + 16384n)));
    const ready = acr_grpc__tlsWriteOwed(fd, d, until);
    if (((!(ready === null)) &&
      al_truthy(gt.tlsRecordWrite(fd, ready, 23n, al_sub(data, off, end), until)))) {
      return acr_grpc__tlsWriteData(fd, gt.tlsDirNext(ready), data, end, until);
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
/** @param {bigint} fd @param {(gt.Grpctlsdir | null)} d @param {boolean} closed @caps (!io !actors !try) @returns {string} */
function acr_grpc__tlsWriterLoop(fd, d, closed) {
  const me = self();
  const __xar_msg = recv(); // recv-match
  if (false) {
    const next = ((d === null) ? null : acr_grpc__tlsWriteData(fd, d, data, 0n, gt.tlsUntil(ms)));
    const done = (((d === null) || (!(next === null))) ? closed : net.acrTcpClose(fd));
    if (al_truthy(gt.grpcSend(reply, h2.h2trwriteres(me, ((next === null) ? null : al_len(data)))))) {
      return acr_grpc__tlsWriterLoop(fd, next, done);
    } else {
      if ((next === null)) {
        null;
      } else {
        net.acrTcpClose(fd);
      }
      return sym("reply-failed");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GrpcTlsKeyUpdate")) {
    const request = __xar_msg.requestPeer;
    return acr_grpc__tlsWriterUpdate(fd, d, closed, request);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GrpcTlsPeerUpdated")) {
    return acr_grpc__tlsWriterUpdate(fd, d, closed, null);
  }
  if (false) {
    gt.grpcSend(reply, h2.h2trreadres(me, null));
    return acr_grpc__tlsWriterLoop(fd, d, closed);
  }
  if (false) {
    const done = (
      (d === null)
        ? closed
        : (() => {
          gt.tlsRecordWrite(fd, d, 21n, gc.u16Be(256n), gt.tlsUntil(500n));
          return net.acrTcpClose(fd);
        })()
    );
    gt.grpcSend(reply, h2.h2trcloseres(me, done));
    if (al_truthy(done)) {
      return sym("closed");
    } else {
      throw new Error("TLS socket close unconfirmed");
    }
  }
  return acr_grpc__tlsWriterLoop(fd, d, closed);
}

/** An explicit or peer-requested update follows the same failure-to-close rule as application writes. */
// local
/** @param {bigint} fd @param {(gt.Grpctlsdir | null)} d @param {boolean} closed @param {boolean} request @caps (!io !actors !try) @returns {string} */
function acr_grpc__tlsWriterUpdate(fd, d, closed, request) {
  if ((d === null)) {
    return acr_grpc__tlsWriterLoop(fd, null, closed);
  } else {
    const next = gt.tlsWriteUpdate(fd, d, request, gt.tlsUntil(1500n));
    return acr_grpc__tlsWriterLoop(fd, next, ((next === null) ? net.acrTcpClose(fd) : null));
  }
}

/**
 * Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
 * queues exactly one write notification for each update_requested, never for an unrequested update.
 */
// local
/** @param {gt.Grpctlsdir} d @param {string} body @param {bigint} off @param {gt.Grpctlspost} p @param {boolean} client @param {Pid<AcrGrpc__GrpcTlsCtl>} writer @caps (!actors !try) @ensures al_truthy(pair(gt.grpctlsdir, gt.grpctlspost)) @returns {P} */
function acr_grpc__tlsPostRead(d, body, off, p, client, writer) {
  if ((off === al_len(body))) {
    return cons(d, p);
  } else {
    const have = gt.grpctlspostHave(p);
    const need = gt.grpctlspostNeed(p);
    const n = gc.imin(al_wrap((need - have)), al_wrap((al_len(body) - off)));
    const end = al_wrap((off + n));
    const parts = cons(al_sub(body, off, end), gt.grpctlspostParts(p));
    const total = al_wrap((have + n));
    if ((total < need)) {
      return cons(d, gt.makeGrpctlspost(parts, total, need));
    } else if ((need === 4n)) {
      const hdr = bytesConcat(reverse(parts));
      const typ = al_at(hdr, 0n);
      const size = al_wrap((4n + (gc.rdU32(hdr, 0n) & 16777215n)));
      if (((al_truthy(client) && (typ === 4n) && (size >= 17n) && (size <= 131850n)) ||
        ((typ === 24n) && (size === 5n)))) {
        return acr_grpc__tlsPostRead(d, body, end, gt.makeGrpctlspost([hdr], 4n, size), client, writer);
      } else {
        return null;
      }
    } else {
      const msg = bytesConcat(reverse(parts));
      const empty = gt.makeGrpctlspost(null, 0n, 4n);
      if ((al_at(msg, 0n) === 4n)) {
        if (al_truthy(gt.tlsTicketOk(msg))) {
          return acr_grpc__tlsPostRead(d, body, end, empty, client, writer);
        } else {
          return null;
        }
      } else {
        const request = al_at(msg, 4n);
        if (((end === al_len(body)) &&
          (request <= 1n) &&
          ((request === 0n) || al_truthy(gt.grpcSend(writer, AcrGrpc__GrpcTlsPeerUpdated()))))) {
          return cons(gt.tlsDirRotate(d), empty);
        } else {
          return null;
        }
      }
    }
  }
}

/** Read through post-handshake records while reporting updates immediately, even without HTTP/2 data. */
// local
/** @param {bigint} fd @param {gt.Grpctlsdir} d @param {boolean} client @param {Pid<AcrGrpc__GrpcTlsCtl>} writer @param {bigint} until @param {gt.Grpctlspost} p @param {bigint} budget @caps (!io !actors !try) @ensures al_truthy(pair(gt.grpctlsdir, str)) @returns {P} */
function acr_grpc__tlsReadData(fd, d, client, writer, until, p, budget) {
  const r = ((budget > 0n) ? gt.tlsRecordRead(fd, d, until) : null);
  if ((r === null)) {
    return null;
  } else {
    const next = gt.tlsDirNext(d);
    const typ = head(r);
    const body = tail(r);
    if ((typ === 22n)) {
      const up = acr_grpc__tlsPostRead(next, body, 0n, p, client, writer);
      if ((up === null)) {
        return null;
      } else {
        return acr_grpc__tlsReadData(fd, head(up), client, writer, until, tail(up), al_wrap((budget - 1n)));
      }
    } else if ((!(gt.grpctlspostHave(p) === 0n))) {
      return null;
    } else if (((typ === 23n) && (al_len(body) > 0n))) {
      return cons(next, body);
    } else if ((typ === 23n)) {
      return acr_grpc__tlsReadData(fd, next, client, writer, until, p, al_wrap((budget - 1n)));
    } else if (al_equal(body, gc.u16Be(256n))) {
      return cons(next, "");
    } else {
      return null;
    }
  }
}

/** Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. */
// local
/** @param {bigint} fd @param {gt.Grpctlsdir} d @param {string} buf @param {boolean} client @param {Pid<AcrGrpc__GrpcTlsCtl>} writer @caps (!io !actors !try) @returns {string} */
function acr_grpc__tlsReaderLoop(fd, d, buf, client, writer) {
  const me = self();
  const __xar_msg = recv(); // recv-match
  if (false) {
    const r = (
      (al_len(buf) > 0n)
        ? cons(d, buf)
        : acr_grpc__tlsReadData(fd, d, client, writer, gt.tlsUntil(ms), gt.makeGrpctlspost(null, 0n, 4n), 32n)
    );
    if (((r === null) || (al_len(tail(r)) === 0n))) {
      gt.grpcSend(reply, h2.h2trreadres(me, ((r === null) ? null : "")));
      return sym("input-ended");
    } else {
      const data = tail(r);
      const n = al_len(data);
      const take = ((maxBytes > 0n) ? gc.imin(n, maxBytes) : n);
      if (al_truthy(gt.grpcSend(reply, h2.h2trreadres(me, al_sub(data, 0n, take))))) {
        return acr_grpc__tlsReaderLoop(fd, head(r), al_sub(data, take, n), client, writer);
      } else {
        return sym("reply-failed");
      }
    }
  }
  if (false) {
    gt.grpcSend(reply, h2.h2trcloseres(me, true));
    return sym("closed");
  }
  if (false) {
    gt.grpcSend(reply, h2.h2trwriteres(me, null));
    return acr_grpc__tlsReaderLoop(fd, d, buf, client, writer);
  }
  return acr_grpc__tlsReaderLoop(fd, d, buf, client, writer);
}

/**
 * Split a handshaken connection into disjoint read/write state. TLSConnection carries two Word64
 * structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
 */
// local
/** @param {tls.Tlsconnection} conn @caps (!io !actors !try) @returns {[h2.H2transport, Pid<AcrGrpc__GrpcTlsCtl>]} */
function acr_grpc__tlsSplit(conn) {
  const __xar_m = conn;
  if (false) {
    const c = gt.makeGrpctlsdir(cs, ck, ci, al_at(cq, 1n), al_at(cq, 2n));
    const s = gt.makeGrpctlsdir(ss, sk, si, al_at(sq, 1n), al_at(sq, 2n));
    const out = (al_truthy(client) ? c : s);
    const in_ = (al_truthy(client) ? s : c);
    const wp = spawn(
      (() => {
        return acr_grpc__tlsWriterLoop(fd, out, null);
      }),
      null
    );
    const wCmd = wp;
    const wCtl = wp;
    const rCmd = spawn(
      (() => {
        return acr_grpc__tlsReaderLoop(fd, in_, "", client, wCtl);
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
/** @param {tls.Tlsconnection} conn @caps (!io !actors !try) @returns {(h2.H2transport | null)} */
function acr_grpc__grpcH2TlsTransport(conn) {
  if ((al_equal(tls.acrTlsAlpn(conn), "h2") && (!al_truthy(tls.acrTlsUpdateOwed(conn))))) {
    return head(acr_grpc__tlsSplit(conn));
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
/** @param {(tls.Tlsconnection | null)} conn @caps (!io !actors !try) @returns {(AcrGrpc__GrpcTlsLink | null)} */
function acr_grpc__tlsLink(conn) {
  if ((conn === null)) {
    return null;
  } else if ((!(al_equal(tls.acrTlsAlpn(conn), "h2")))) {
    tls.acrTlsClose(conn);
    return null;
  } else {
    const sp = acr_grpc__tlsSplit(conn);
    return acr_grpc__makeGrpctlslink(
      head(sp),
      tail(sp),
      tls.acrTlsCipher(conn),
      tls.acrTlsAlpn(conn),
      tls.acrTlsPeerCert(conn)
    );
  }
}

/**
 * Accept one TLS 1.3 connection on listener lfd with ALPN forced to "h2" (every other
 * acr-tls-accept-opts option applies); nil on timeout, handshake failure, or no negotiated ALPN.
 */
/** @param {bigint} lfd @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro !actors !try) @returns {(AcrGrpc__GrpcTlsLink | null)} */
function acr_grpc__grpcH2StartTls(lfd, certDer, key, opts) {
  return acr_grpc__tlsLink(tls.acrTlsAcceptOpts(lfd, certDer, key, mapPut(opts, sym("alpn"), "h2")));
}

/**
 * Connect TLS 1.3 to host:port offering only ALPN "h2" (other acr-tls-connect-opts options such as
 * 'ca-pem, 'pin, 'cipher-pref and the mTLS client identity apply); nil unless "h2" was negotiated.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro !actors !try) @returns {(AcrGrpc__GrpcTlsLink | null)} */
function acr_grpc__grpcH2ConnectTls(host, port, sni, opts) {
  return acr_grpc__tlsLink(tls.acrTlsConnectOpts(host, port, sni, mapPut(opts, sym("alpn"), "h2")));
}

/** Ask a TLS link's writer to send a KeyUpdate (request-peer also asks the peer to rotate its keys). */
/** @param {Pid<AcrGrpc__GrpcTlsCtl>} ctl @param {boolean} requestPeer @caps !actors @returns {boolean} */
function acr_grpc__grpcH2TlsRekey(ctl, requestPeer) {
  send(ctl, AcrGrpc__GrpcTlsKeyUpdate(requestPeer));
  return true;
}

/** Decode frames, preserving the stream ID of a zero WINDOW_UPDATE for scoped validation. */
// local
/** @param {string} buf @returns {h2.H2framedecoderes} */
function acr_grpc__gsDecodeFrame(buf) {
  if (((al_len(buf) >= 13n) &&
    (al_at(buf, 0n) === 0n) &&
    (gc.rdU16(buf, 1n) === 4n) &&
    (al_at(buf, 3n) === 8n) &&
    ((gc.rdU32(buf, 9n) & 2147483647n) === 0n))) {
    return h2.h2frameok(
      h2.makeH2frame(8n, al_at(buf, 4n), (gc.rdU32(buf, 5n) & 2147483647n), al_sub(buf, 9n, 13n)),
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
/** @param {Pid<AcrGrpc__GsMsg>} coord @caps (!actors !try) @returns {string} */
function acr_grpc__gsReaderAbort(coord) {
  sup.exitActor(coord, sym("kill"));
  return sym("coord-unavailable");
}

/** Forward EOF or a protocol error, with an out-of-band teardown on mailbox failure. */
// local
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} code @param {string} detail @caps (!actors !try) @returns {string} */
function acr_grpc__gsReaderEnd(coord, code, detail) {
  if (al_truthy(gt.grpcSend(coord, AcrGrpc__GsInEnd(code, detail)))) {
    return sym("input-ended");
  } else {
    return acr_grpc__gsReaderAbort(coord);
  }
}

/** Deliver one frame at a time, aborting when the coordinator cannot keep up. */
// local
/** @param {h2.H2transport} tr @param {string} buf @param {Pid<AcrGrpc__GsMsg>} coord @caps (!io !actors !try) @returns {string} */
function acr_grpc__gsReaderLoop(tr, buf, coord) {
  const __xar_m = acr_grpc__gsDecodeFrame(buf);
  if (false) {
    if ((!(al_truthy(gt.grpcSend(coord, AcrGrpc__GsInFrame(frame, net.acrMonotonicNs())))))) {
      return acr_grpc__gsReaderAbort(coord);
    } else {
      const __xar_msg = recvTimeout(20000n); // recv-match
      if (__xar_msg === null) {
        return acr_grpc__gsReaderAbort(coord);
      } else {
        const __xar_m_2 = __xar_msg[1];
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrGrpc__GsReadNext")) {
          return acr_grpc__gsReaderLoop(tr, rest, coord);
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
    return acr_grpc__gsReaderEnd(coord, code, detail);
  }
  if (false) {
    const chunk = gt.trRead(tr, 65536n);
    if (((chunk === null) || (al_len(chunk) === 0n))) {
      return acr_grpc__gsReaderEnd(coord, 0n, "eof");
    } else {
      return acr_grpc__gsReaderLoop(tr, (buf + chunk), coord);
    }
  }
  return null;
}

/** Read and verify the 24-byte client connection preface, failing fast on the first mismatching byte. */
// local
/** @param {h2.H2transport} tr @param {string} buf @param {Pid<AcrGrpc__GsMsg>} coord @caps (!io !actors !try) @returns {string} */
function acr_grpc__gsReaderPreface(tr, buf, coord) {
  const pre = h2.acrH2Preface();
  const n = gc.imin(al_len(buf), 24n);
  if ((!(al_equal(al_sub(buf, 0n, n), al_sub(pre, 0n, n))))) {
    return acr_grpc__gsReaderEnd(coord, 1n, "invalid connection preface");
  } else if ((al_len(buf) >= 24n)) {
    return acr_grpc__gsReaderLoop(tr, al_sub(buf, 24n, al_len(buf)), coord);
  } else {
    const chunk = gt.trRead(tr, 65536n);
    if (((chunk === null) || (al_len(chunk) === 0n))) {
      return acr_grpc__gsReaderEnd(coord, 0n, "eof");
    } else {
      return acr_grpc__gsReaderPreface(tr, (buf + chunk), coord);
    }
  }
}

/** Per-stream initial receive window advertised in our SETTINGS. */
// local
/** @returns {bigint} */
function acr_grpc__gsStreamWindow() {
  return 1048576n;
}

/** Connection receive window after our initial WINDOW_UPDATE. */
// local
/** @returns {bigint} */
function acr_grpc__gsConnWindow() {
  return 16777216n;
}

/** Queued response bytes above which a streaming handler's emit waits for the peer. */
// local
/** @returns {bigint} */
function acr_grpc__gsEmitBound() {
  return 1048576n;
}

/** Append wire bytes to the connection's output buffer. */
// local
/** @param {AcrGrpc__GsConn} st @param {string} wire @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsPush(st, wire) {
  return acr_grpc__gsconnWithWbuf(st, cons(wire, acr_grpc__gsconnWbuf(st)));
}

/** Split an HPACK block into HEADERS + CONTINUATION frames no larger than max-frame. */
// local
/** @param {bigint} sid @param {string} block @param {bigint} off @param {bigint} maxFrame @param {boolean} es @param {boolean} first @param {readonly string[]} acc @returns {string} */
function acr_grpc__gsHeaderFrames(sid, block, off, maxFrame, es, first, acc) {
  const n = al_len(block);
  const take = gc.imin(al_wrap((n - off)), maxFrame);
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
    return acr_grpc__gsHeaderFrames(sid, block, al_wrap((off + take)), maxFrame, es, null, acc1);
  }
}

/** HPACK-encode pairs (advancing the encoder state in wire order) and queue the header frames. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {readonly [string, string][]} pairs @param {boolean} es @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsEmitHeaders(st, sid, pairs, es) {
  const enc = h2.acrH2HpackEncode(acr_grpc__gsconnEnc(st), pairs, true);
  return acr_grpc__gsPush(acr_grpc__gsconnWithEnc(st, tail(enc)), acr_grpc__gsHeaderFrames(sid, head(enc), 0n, acr_grpc__gsconnPeerMaxFrame(st), es, true, null));
}

/** Validated custom trailer pairs from handler metadata (same rules as client metadata). */
// local
/** @param {ReadonlyMap<string, string>} md @returns {readonly [string, string][]} */
function acr_grpc__gsCustomPairs(md) {
  return gc.mdToWire(md, mapKeys(md), null);
}

/** Trailer pairs carrying grpc-status, an optional percent-encoded grpc-message, and custom metadata. */
// local
/** @param {bigint} status @param {string} message @param {ReadonlyMap<string, string>} md @returns {readonly [string, string][]} */
function acr_grpc__gsStatusPairs(status, message, md) {
  const base = (
    (al_len(message) === 0n)
      ? [cons("grpc-status", al_str(status))]
      : [cons("grpc-status", al_str(status)), cons("grpc-message", acr_grpc__grpcPctEncode(message))]
  );
  return append(base, acr_grpc__gsCustomPairs(md));
}

/** Initial response header pairs for a gRPC response. */
// local
/** @returns {readonly [string, string][]} */
function acr_grpc__gsRespPairs() {
  return [
    cons(":status", "200"),
    cons("content-type", "application/grpc"),
    cons("grpc-accept-encoding", "identity")
  ];
}

/** Tell a waiting streaming handler whether its emit succeeded. */
// local
/** @param {([Pid<AcrGrpc__GsAck>, bigint] | null)} w @param {boolean} ok @caps !actors @returns {boolean} */
function acr_grpc__gsAck(w, ok) {
  if ((w === null)) {
    null;
  } else {
    send(head(w), AcrGrpc__GsAckOk(tail(w), ok));
  }
  return true;
}

/** Forget stream sid: cancel its handler watcher and release any waiting emit. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsDrop(st, sid) {
  const ss = acr_grpc__gsconnStreams(st);
  if ((!ss.has(sid))) {
    return st;
  } else {
    const s = ss.get(sid);
    const w = acr_grpc__gsstreamWatcher(s);
    if ((w === null)) {
      null;
    } else {
      send(w, AcrGrpc__GsWatchCancel());
    }
    acr_grpc__gsAck(acr_grpc__gsstreamWaiter(s), null);
    return acr_grpc__gsconnWithStreams(st, mapDel(ss, sid));
  }
}

/** Reset stream sid with err-code and forget it. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {bigint} errCode @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsReset(st, sid, errCode) {
  return acr_grpc__gsDrop(acr_grpc__gsPush(st, h2.acrH2FrameRstStream(sid, errCode)), sid);
}

/** Send an HTTP-level error response (no gRPC status) and end the stream. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {bigint} status @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsHttpError(st, sid, status) {
  return acr_grpc__gsEmitHeaders(st, sid, [cons(":status", al_str(status)), cons("content-type", "text/plain")], true);
}

/** Send a trailers-only gRPC response (HEADERS with :status 200, grpc-status and END_STREAM). */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {bigint} status @param {string} message @param {ReadonlyMap<string, string>} md @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsTrailersOnly(st, sid, status, message, md) {
  return acr_grpc__gsEmitHeaders(st, sid, append(acr_grpc__gsRespPairs(), acr_grpc__gsStatusPairs(status, message, md)), true);
}

/**
 * Reject a new stream before its body: answer with a trailers-only status, and when the client is
 * still sending, reset with NO_ERROR so it stops (the stream is then forgotten).
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {boolean} es @param {bigint} status @param {string} message @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsReject(st, sid, es, status, message) {
  const st1 = acr_grpc__gsTrailersOnly(st, sid, status, message, new Map());
  return acr_grpc__gsDrop((al_truthy(es) ? st1 : acr_grpc__gsPush(st1, h2.acrH2FrameRstStream(sid, 0n))), sid);
}

/** Reject with an HTTP status (405, 415) in the same way. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {boolean} es @param {bigint} status @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsRejectHttp(st, sid, es, status) {
  const st1 = acr_grpc__gsHttpError(st, sid, status);
  return acr_grpc__gsDrop((al_truthy(es) ? st1 : acr_grpc__gsPush(st1, h2.acrH2FrameRstStream(sid, 0n))), sid);
}

/** Store an updated stream record. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {AcrGrpc__GsStream} s @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsPut(st, sid, s) {
  return acr_grpc__gsconnWithStreams(st, mapPut(acr_grpc__gsconnStreams(st), sid, s));
}

/**
 * Largest DATA payload sent per frame, whatever SETTINGS_MAX_FRAME_SIZE the peer allows, so one frame
 * can never overshoot the per-iteration drain cap.
 */
// local
/** @returns {bigint} */
function acr_grpc__gsDataFrameMax() {
  return 16384n;
}

/** Send one DATA frame for stream s when windows allow, returning the updated connection and stream. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {AcrGrpc__GsStream} s @caps !e @returns {AcrGrpc__GsPass} */
function acr_grpc__gsSendOne(st, sid, s) {
  const out = acr_grpc__gsstreamOut(s);
  if ((out === null)) {
    return acr_grpc__makeGspass(st, null);
  } else {
    const head_2 = head(out);
    const off = acr_grpc__gsstreamOutOff(s);
    const rem = al_wrap((al_len(head_2) - off));
    const avail = gc.imin(
      gc.imin(acr_grpc__gsconnConnSendWin(st), acr_grpc__gsstreamSendWin(s)),
      gc.imin(gc.imin(acr_grpc__gsconnPeerMaxFrame(st), acr_grpc__gsDataFrameMax()), rem)
    );
    if ((avail <= 0n)) {
      return acr_grpc__makeGspass(st, null);
    } else {
      const noff = al_wrap((off + avail));
      const done = al_bool((noff >= al_len(head_2)));
      const s1 = acr_grpc__makeGsstream(
        acr_grpc__gsstreamPath(s),
        acr_grpc__gsstreamHeaders(s),
        acr_grpc__gsstreamChunks(s),
        acr_grpc__gsstreamRecvBytes(s),
        acr_grpc__gsstreamRecvWin(s),
        acr_grpc__gsstreamUnacked(s),
        acr_grpc__gsstreamRemoteClosed(s),
        acr_grpc__gsstreamWatcher(s),
        al_wrap((acr_grpc__gsstreamSendWin(s) - avail)),
        acr_grpc__gsstreamRespStarted(s),
        (al_truthy(done) ? tail(out) : out),
        (al_truthy(done) ? 0n : noff),
        al_wrap((acr_grpc__gsstreamOutBytes(s) - avail)),
        acr_grpc__gsstreamTrailers(s),
        acr_grpc__gsstreamFinished(s),
        acr_grpc__gsstreamWaiter(s),
        acr_grpc__gsstreamDeadline(s),
        acr_grpc__gsstreamRxAt(s)
      );
      const st1 = acr_grpc__gsPush(acr_grpc__gsBump(acr_grpc__gsconnWithConnSendWin(st, al_wrap((acr_grpc__gsconnConnSendWin(st) - avail)))), h2.acrH2EncodeFrame(0n, 0n, sid, al_sub(head_2, off, noff)));
      return acr_grpc__makeGspass(acr_grpc__gsPut(st1, sid, s1), true);
    }
  }
}

/**
 * After DATA progress: release an emit waiter below the bound, and once all bytes are out send
 * the pending trailers with END_STREAM and forget the (now closed) stream.
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsStreamTail(st, sid) {
  const ss = acr_grpc__gsconnStreams(st);
  if ((!ss.has(sid))) {
    return st;
  } else {
    const s = ss.get(sid);
    const w = acr_grpc__gsstreamWaiter(s);
    const s1 = (
      ((!(w === null)) && (acr_grpc__gsstreamOutBytes(s) < acr_grpc__gsEmitBound()))
        ? (() => {
          acr_grpc__gsAck(w, true);
          return acr_grpc__gsstreamWithWaiter(s, null);
        })()
        : s
    );
    const st1 = acr_grpc__gsPut(st, sid, s1);
    const trl = acr_grpc__gsstreamTrailers(s1);
    if (((acr_grpc__gsstreamOut(s1) === null) && (!(trl === null)))) {
      return acr_grpc__gsDrop(acr_grpc__gsEmitHeaders(st1, sid, trl, true), sid);
    } else {
      return st1;
    }
  }
}

/** One round-robin pass sending at most one DATA frame per stream in sids. */
// local
/** @param {AcrGrpc__GsConn} st @param {readonly bigint[]} sids @param {boolean} progressed @caps (!actors !e) @returns {AcrGrpc__GsPass} */
function acr_grpc__gsDrainPass(st, sids, progressed) {
  if ((sids === null)) {
    return acr_grpc__makeGspass(st, progressed);
  } else {
    const sid = head(sids);
    const ss = acr_grpc__gsconnStreams(st);
    if ((!ss.has(sid))) {
      return acr_grpc__gsDrainPass(st, tail(sids), progressed);
    } else {
      const r = acr_grpc__gsSendOne(st, sid, ss.get(sid));
      const st1 = acr_grpc__gsStreamTail(acr_grpc__gspassSt(r), sid);
      return acr_grpc__gsDrainPass(st1, tail(sids), (al_truthy(progressed) ? progressed : acr_grpc__gspassProgressed(r)));
    }
  }
}

/**
 * Most response DATA bytes queued by one drain, so the coordinator returns to its loop (deadlines,
 * resets, window updates) between socket writes to a slow reader.
 */
// local
/** @returns {bigint} */
function acr_grpc__gsDrainCap() {
  return 1048576n;
}

/** Drain passes until nothing progresses or gs-drain-cap bytes left the connection window since win0. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} win0 @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsDrainFrom(st, win0) {
  const r = acr_grpc__gsDrainPass(st, mapKeys(acr_grpc__gsconnStreams(st)), null);
  if ((al_truthy(acr_grpc__gspassProgressed(r)) &&
    (al_wrap((win0 - acr_grpc__gsconnConnSendWin(acr_grpc__gspassSt(r)))) < acr_grpc__gsDrainCap()))) {
    return acr_grpc__gsDrainFrom(acr_grpc__gspassSt(r), win0);
  } else {
    return acr_grpc__gspassSt(r);
  }
}

/** Send queued DATA round-robin until everything is out, the windows block, or the drain cap is hit. */
// local
/** @param {AcrGrpc__GsConn} st @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsDrain(st) {
  return acr_grpc__gsDrainFrom(st, acr_grpc__gsconnConnSendWin(st));
}

/** True when some stream still has queued DATA the current windows allow sending. */
// local
/** @param {AcrGrpc__GsConn} st @param {readonly bigint[]} ks @caps !e @returns {boolean} */
function acr_grpc__gsSendableP(st, ks) {
  if (((ks === null) || (acr_grpc__gsconnConnSendWin(st) <= 0n))) {
    return null;
  } else if (al_truthy((() => {
    const s = acr_grpc__gsconnStreams(st).get(head(ks));
    return (
      al_bool((!(acr_grpc__gsstreamOut(s) === null))) &&
      al_bool((acr_grpc__gsstreamSendWin(s) > 0n))
    );
  })())) {
    return true;
  } else {
    return acr_grpc__gsSendableP(st, tail(ks));
  }
}

/** Queue one encoded gRPC message on stream sid, sending the response HEADERS first if needed. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {AcrGrpc__GsStream} s @param {string} wire @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsQueueMsg(st, sid, s, wire) {
  const st1 = (
    al_truthy(acr_grpc__gsstreamRespStarted(s))
      ? st
      : acr_grpc__gsEmitHeaders(st, sid, acr_grpc__gsRespPairs(), null)
  );
  const s1 = acr_grpc__makeGsstream(
    acr_grpc__gsstreamPath(s),
    acr_grpc__gsstreamHeaders(s),
    acr_grpc__gsstreamChunks(s),
    acr_grpc__gsstreamRecvBytes(s),
    acr_grpc__gsstreamRecvWin(s),
    acr_grpc__gsstreamUnacked(s),
    acr_grpc__gsstreamRemoteClosed(s),
    acr_grpc__gsstreamWatcher(s),
    acr_grpc__gsstreamSendWin(s),
    true,
    append(acr_grpc__gsstreamOut(s), [wire]),
    acr_grpc__gsstreamOutOff(s),
    al_wrap((acr_grpc__gsstreamOutBytes(s) + al_len(wire))),
    acr_grpc__gsstreamTrailers(s),
    acr_grpc__gsstreamFinished(s),
    acr_grpc__gsstreamWaiter(s),
    acr_grpc__gsstreamDeadline(s),
    acr_grpc__gsstreamRxAt(s)
  );
  return acr_grpc__gsPut(st1, sid, s1);
}

/** Handle a streamed message from a server-streaming handler. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {string} data @param {Pid<AcrGrpc__GsAck>} replyTo @param {bigint} token @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsOnEmit(st, sid, data, replyTo, token) {
  const ss = acr_grpc__gsconnStreams(st);
  const waiter = cons(replyTo, token);
  if (((!ss.has(sid)) ||
    al_truthy(acr_grpc__gsstreamFinished(ss.get(sid))) ||
    (!(acr_grpc__gsstreamWaiter(ss.get(sid)) === null)))) {
    acr_grpc__gsAck(waiter, null);
    return st;
  } else if ((al_len(data) > acr_grpc__grpcserveroptsMaxSend(acr_grpc__gsconnOpts(st)))) {
    acr_grpc__gsAck(waiter, null);
    return acr_grpc__gsOnFinish(st, sid, 8n, "response message exceeds max send message size", "", null, new Map());
  } else {
    const __xar_m = pb.grpcEncodeFrame(null, data);
    if (false) {
      acr_grpc__gsAck(waiter, null);
      return acr_grpc__gsOnFinish(st, sid, 8n, "response message exceeds gRPC framing limit", "", null, new Map());
    }
    if (false) {
      const st1 = acr_grpc__gsQueueMsg(st, sid, ss.get(sid), wire);
      const s1 = acr_grpc__gsconnStreams(st1).get(sid);
      const st2 = acr_grpc__gsPut(st1, sid, acr_grpc__gsstreamWithWaiter(s1, waiter));
      return acr_grpc__gsDrain(st2);
    }
    return null;
  }
}

/**
 * Handle a handler's final status: the first one wins; unary success sends HEADERS + DATA + trailers,
 * and any status before response headers becomes a trailers-only response.
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {bigint} status @param {string} message @param {string} payload @param {boolean} unary @param {ReadonlyMap<string, string>} md @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsOnFinish(st, sid, status, message, payload, unary, md) {
  const ss = acr_grpc__gsconnStreams(st);
  if (((!ss.has(sid)) || al_truthy(acr_grpc__gsstreamFinished(ss.get(sid))))) {
    return st;
  } else {
    const tooBig = (
      al_truthy(unary)
        ? (
          al_bool((status === 0n)) &&
          al_bool((al_len(payload) > acr_grpc__grpcserveroptsMaxSend(acr_grpc__gsconnOpts(st))))
        )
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
    const st1 = acr_grpc__gsBump(((al_len(wire) > 0n) ? acr_grpc__gsQueueMsg(st, sid, ss.get(sid), wire) : st));
    const s1 = acr_grpc__gsconnStreams(st1).get(sid);
    if (((!al_truthy(acr_grpc__gsstreamRespStarted(s1))) && (acr_grpc__gsstreamOut(s1) === null))) {
      return acr_grpc__gsDrop(acr_grpc__gsTrailersOnly(st1, sid, status1, message1, md), sid);
    } else {
      return acr_grpc__gsDrain(acr_grpc__gsPut(st1, sid, acr_grpc__gsstreamWithFinished(
        acr_grpc__gsstreamWithTrailers(s1, acr_grpc__gsStatusPairs(status1, message1, md)),
        true
      )));
    }
  }
}

/** Run a unary handler in its actor and report its final status and payload. */
// local
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {((a0: string, a1: ReadonlyMap<string, string>) => AcrGrpc__GrpcReply)} f @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e) @returns {boolean} */
function acr_grpc__gsRunUnary(coord, sid, f, req, md) {
  const r = f(req, md);
  send(
    coord,
    AcrGrpc__GsFinish(
      sid,
      acr_grpc__grpcreplyStatus(r),
      acr_grpc__grpcreplyMessage(r),
      acr_grpc__grpcreplyPayload(r),
      true,
      acr_grpc__grpcreplyTrailers(r)
    )
  );
  return true;
}

/** Run a server-streaming handler in its actor with a synchronous emit, then report its final status. */
// local
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {((a0: string, a1: ReadonlyMap<string, string>, a2: AcrGrpc__GrpcEmitter) => AcrGrpc__GrpcStatus)} f @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e) @returns {boolean} */
function acr_grpc__gsRunStream(coord, sid, f, req, md) {
  const me = self();
  const r = f(req, md, acr_grpc__makeGrpcemitter(coord, sid, me));
  send(
    coord,
    AcrGrpc__GsFinish(
      sid,
      acr_grpc__grpcstatusStatus(r),
      acr_grpc__grpcstatusMessage(r),
      "",
      null,
      acr_grpc__grpcstatusTrailers(r)
    )
  );
  return true;
}

/**
 * Run a typed unary handler for stream sid, for a GsDispatchOf thunk: !e publishes the handler's
 * capabilities, so a typed server dispatches its methods with no dynamic call at all.
 */
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {((a0: string, a1: ReadonlyMap<string, string>) => AcrGrpc__GrpcReply)} f @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e) @returns {boolean} */
function acr_grpc__grpcDispatchUnary(coord, sid, f, req, md) {
  return acr_grpc__gsRunUnary(coord, sid, f, req, md);
}

/** Run a typed server-streaming handler for stream sid, for a GsDispatchOf thunk. */
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {((a0: string, a1: ReadonlyMap<string, string>, a2: AcrGrpc__GrpcEmitter) => AcrGrpc__GrpcStatus)} f @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e) @returns {boolean} */
function acr_grpc__grpcDispatchStream(coord, sid, f, req, md) {
  return acr_grpc__gsRunStream(coord, sid, f, req, md);
}

/** Discard acknowledgements from earlier emits without extending the current wait. */
// local
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {bigint} token @param {bigint} until @caps (!io !actors) @returns {boolean} */
function acr_grpc__gsAwaitEmit(coord, sid, token, until) {
  const left = gc.msUntil(until, net.acrMonotonicNs());
  if ((left === 0n)) {
    send(coord, AcrGrpc__GsEmitCancel(sid, token));
    return null;
  } else {
    const __xar_msg = recvTimeout(left); // recv-match
    if (__xar_msg === null) {
      send(coord, AcrGrpc__GsEmitCancel(sid, token));
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsAckOk")) {
        const tok = __xar_m.token;
        const ok = __xar_m.ok;
        if ((tok === token)) {
          return ok;
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsAckOk")) {
        return acr_grpc__gsAwaitEmit(coord, sid, token, until);
      }
      return null;
    }
  }
}

/** Wait for this emit only. Timeout retracts its waiter by terminating the stream if still pending. */
/** @param {AcrGrpc__GrpcEmitter} em @param {string} msg @caps (!io !actors) @returns {boolean} */
function acr_grpc__grpcEmit(em, msg) {
  const coord = acr_grpc__grpcemitterCoord(em);
  const sid = acr_grpc__grpcemitterSid(em);
  const token = net.acrMonotonicNs();
  send(coord, AcrGrpc__GsEmit(sid, msg, acr_grpc__grpcemitterMe(em), token));
  return acr_grpc__gsAwaitEmit(coord, sid, token, al_wrap((token + 60000000000n)));
}

/**
 * Run the method registered at path (unary or server-streaming) for stream sid. The route table
 * publishes its handlers' effects through !e, so the call is statically checked and never dynamic.
 */
// local
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {AcrGrpc__GrpcRoutesOf} routes @param {string} path @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e) @returns {boolean} */
function acr_grpc__gsRunHandler(coord, sid, routes, path, req, md) {
  if (acr_grpc__grpcroutesofUnary(routes).has(path)) {
    return acr_grpc__gsRunUnary(coord, sid, acr_grpc__grpcunarymF(acr_grpc__grpcroutesofUnary(routes).get(path)), req, md);
  } else {
    return acr_grpc__gsRunStream(coord, sid, acr_grpc__grpcstreammF(acr_grpc__grpcroutesofStream(routes).get(path)), req, md);
  }
}

/** Placeholder thunk stored by a route-table dispatch source; it is never called. */
// local
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {string} path @param {string} req @param {ReadonlyMap<string, string>} md @caps !e @returns {boolean} */
function acr_grpc__gsNoDispatch(coord, sid, path, req, md) {
  return null;
}

/** Start the method a dispatch source names for stream sid, in the handler actor itself. */
// local
/** @param {AcrGrpc__GsDisp} disp @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {string} path @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e) @returns {boolean} */
function acr_grpc__gsRunDisp(disp, coord, sid, path, req, md) {
  if (al_truthy(acr_grpc__gsdispUseRoutes(disp))) {
    return acr_grpc__gsRunHandler(coord, sid, acr_grpc__gsdispRoutes(disp), path, req, md);
  } else {
    return acr_grpc__gsdispThunk(disp)(coord, sid, path, req, md);
  }
}

/**
 * Kill the handler and exit only once it is really gone (a handler in dirty I/O dies late), so the
 * watcher's exit, which frees the coordinator's in-flight slot, never precedes the handler's.
 */
// local
/** @param {Pid<AcrGrpc__GsAck>} hp @caps (!actors !try) @returns {string} */
function acr_grpc__gsKillHandler(hp) {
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
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {Pid<AcrGrpc__GsAck>} hp @caps (!actors !try) @returns {string} */
function acr_grpc__gsWatch(coord, sid, hp) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GsHandlerFin")) {
    return sym("done");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GsWatchCancel")) {
    return acr_grpc__gsKillHandler(hp);
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    if (al_equal(p, coord)) {
      return acr_grpc__gsKillHandler(hp);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    if (al_equal(p, hp)) {
      if (al_truthy(gt.grpcSend(coord, AcrGrpc__GsFinish(sid, 2n, "handler crashed", "", null, new Map())))) {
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
/** @param {Pid<AcrGrpc__GsMsg>} coord @param {bigint} sid @param {AcrGrpc__GsDisp} dispatch @param {string} path @param {string} req @param {ReadonlyMap<string, string>} md @caps (!io !actors !e !try) @returns {Pid<AcrGrpc__GsWatchMsg>} */
function acr_grpc__gsSpawnHandler(coord, sid, dispatch, path, req, md) {
  return spawn(
    (() => {
      const wme = self();
      const hp = spawn(
        (() => {
          acr_grpc__gsRunDisp(dispatch, coord, sid, path, req, md);
          send(wme, AcrGrpc__GsHandlerFin());
          return sym("done");
        }),
        null
      );
      monitor(hp);
      monitor(coord);
      return acr_grpc__gsWatch(coord, sid, hp);
    }),
    null
  );
}

/**
 * Handler metadata: request headers with "-bin" values decoded, client-sent grpc-peer-cert-bin
 * removed, and the verified mTLS client certificate (DER) added under grpc-peer-cert-bin.
 */
// local
/** @param {AcrGrpc__GsConn} st @param {ReadonlyMap<string, string>} hdrs @caps !e @returns {ReadonlyMap<string, string>} */
function acr_grpc__gsHandlerMd(st, hdrs) {
  const md = gc.mdDecode(mapDel(mapDel(hdrs, "grpc-peer-cert-bin"), "grpc-peer-cert"));
  if ((al_len(acr_grpc__gsconnPeerCert(st)) === 0n)) {
    return md;
  } else {
    return mapPut(md, "grpc-peer-cert-bin", acr_grpc__gsconnPeerCert(st));
  }
}

/**
 * Calculate one RPC deadline from the first HEADERS, including the configured server cap.
 * Clamps effective duration to 1_000_000_000 ms (~11.5 days) so ns conversion never wraps i64.
 */
// local
/** @param {AcrGrpc__GsConn} st @param {ReadonlyMap<string, string>} hdrs @param {bigint} atNs @caps !e @returns {bigint} */
function acr_grpc__gsDeadline(st, hdrs, atNs) {
  const cap = acr_grpc__grpcserveroptsMaxHandlerMs(acr_grpc__gsconnOpts(st));
  const tmo = (hdrs.has("grpc-timeout") ? acr_grpc__grpcParseTimeout(hdrs.get("grpc-timeout")) : -1n);
  const eff0 = ((tmo < 0n) ? ((cap > 0n) ? cap : -1n) : ((cap > 0n) ? gc.imin(cap, tmo) : tmo));
  const eff = ((eff0 > 1000000000n) ? 1000000000n : eff0);
  if ((eff < 0n)) {
    return 0n;
  } else {
    return al_wrap((atNs + al_wrap((eff * 1000000n))));
  }
}

/** Detect expiration without treating the zero sentinel as an elapsed deadline. */
// local
/** @param {AcrGrpc__GsStream} s @param {bigint} now @returns {boolean} */
function acr_grpc__gsExpiredP(s, now) {
  return (
    al_bool((acr_grpc__gsstreamDeadline(s) > 0n)) &&
    al_bool((acr_grpc__gsstreamDeadline(s) <= now))
  );
}

/** Drop unsent DATA at expiration. Reset if sending trailers would leave a partial gRPC message. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {AcrGrpc__GsStream} s @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsExpire(st, sid, s) {
  if ((!al_truthy(acr_grpc__gsstreamRespStarted(s)))) {
    return acr_grpc__gsReject(st, sid, acr_grpc__gsstreamRemoteClosed(s), 4n, "deadline exceeded");
  } else if ((acr_grpc__gsstreamOutOff(s) > 0n)) {
    return acr_grpc__gsReset(st, sid, 8n);
  } else {
    return acr_grpc__gsDrop(acr_grpc__gsEmitHeaders(st, sid, acr_grpc__gsStatusPairs(4n, "deadline exceeded", new Map()), true), sid);
  }
}

/**
 * Validate a complete request body (exactly one uncompressed message within max-recv, else INTERNAL or
 * RESOURCE_EXHAUSTED), then start the handler actor unless max-streams handlers are already live.
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {AcrGrpc__GsStream} s0 @param {string} body @caps (!io !actors !e !try) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsDispatchBody(st, sid, s0, body) {
  const __xar_m = pb.grpcDecodeStream(body);
  if (false) {
    return acr_grpc__gsDrop(acr_grpc__gsTrailersOnly(st, sid, 13n, ("malformed grpc request frame: " + e), new Map()), sid);
  }
  if (false) {
    if ((!(al_len(frames) === 1n))) {
      return acr_grpc__gsDrop(acr_grpc__gsTrailersOnly(st, sid, 13n, ("unary request must carry exactly one message, got " + al_str(al_len(frames))), new Map()), sid);
    } else if (al_truthy(pb.grpcframeCompressed(head(frames)))) {
      return acr_grpc__gsDrop(acr_grpc__gsTrailersOnly(st, sid, 13n, "compressed message without grpc-encoding", new Map()), sid);
    } else if ((al_len(pb.grpcframePayload(head(frames))) > acr_grpc__grpcserveroptsMaxRecv(acr_grpc__gsconnOpts(st)))) {
      return acr_grpc__gsDrop(acr_grpc__gsTrailersOnly(st, sid, 8n, "request exceeds max receive message size", new Map()), sid);
    } else if ((al_len(acr_grpc__gsconnWatchers(st)) >= acr_grpc__grpcserveroptsMaxStreams(acr_grpc__gsconnOpts(st)))) {
      return acr_grpc__gsDrop(acr_grpc__gsTrailersOnly(st, sid, 14n, "too many in-flight handlers", new Map()), sid);
    } else {
      const md = acr_grpc__gsHandlerMd(st, acr_grpc__gsstreamHeaders(s0));
      if (al_truthy(acr_grpc__gsExpiredP(s0, net.acrMonotonicNs()))) {
        return acr_grpc__gsExpire(st, sid, s0);
      } else {
        const w = acr_grpc__gsSpawnHandler(self(), sid, acr_grpc__gsconnRoutesDispatch(st), acr_grpc__gsstreamPath(s0), pb.grpcframePayload(head(frames)), md);
        monitor(w);
        return acr_grpc__gsPut(acr_grpc__gsBump(acr_grpc__gsconnWithWatchers(st, mapPut(acr_grpc__gsconnWatchers(st), w, true))), sid, acr_grpc__gsstreamWithWatcher(s0, w));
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
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {AcrGrpc__GsStream} s @caps (!io !actors !e !try) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsDispatch(st, sid, s) {
  if (al_truthy(acr_grpc__gsExpiredP(s, net.acrMonotonicNs()))) {
    return acr_grpc__gsExpire(st, sid, s);
  } else {
    return acr_grpc__gsDispatchBody(st, sid, acr_grpc__gsstreamWithChunks(s, null), bytesConcat(reverse(acr_grpc__gsstreamChunks(s))));
  }
}

/**
 * Open a validated new stream: answer HTTP and gRPC protocol errors at once, otherwise record it
 * (dispatching immediately when the HEADERS already ended the stream).
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {readonly [string, string][]} pairs @param {boolean} es @param {bigint} atNs @caps (!io !actors !e !try) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsOpenStream(st, sid, pairs, es, atNs) {
  const r = gc.gsReqHdrs(pairs);
  const ps = gc.gsreqhdrsPseudo(r);
  const hs = gc.gsreqhdrsHeaders(r);
  const path = al_map_get_or(ps, ":path", "");
  const tmoS = al_map_get_or(hs, "grpc-timeout", "");
  const enc = al_map_get_or(hs, "grpc-encoding", "identity");
  if ((!(al_equal(gc.gsreqhdrsErr(r), "")))) {
    return acr_grpc__gsPush(st, h2.acrH2FrameRstStream(sid, 1n));
  } else if ((!(al_equal(ps.get(":method"), "POST")))) {
    return acr_grpc__gsRejectHttp(st, sid, es, 405n);
  } else if ((!(al_truthy(gc.grpcContentTypeP(al_map_get_or(hs, "content-type", "")))))) {
    return acr_grpc__gsRejectHttp(st, sid, es, 415n);
  } else if ((!(al_equal(al_map_get_or(hs, "te", ""), "trailers")))) {
    return acr_grpc__gsReject(st, sid, es, 13n, "te: trailers required");
  } else if ((!(al_equal(enc, "identity")))) {
    return acr_grpc__gsReject(st, sid, es, 12n, ("unsupported grpc-encoding " + enc));
  } else if ((hs.has("grpc-timeout") && (acr_grpc__grpcParseTimeout(tmoS) < 0n))) {
    return acr_grpc__gsReject(st, sid, es, 13n, "malformed grpc-timeout");
  } else if ((!acr_grpc__gsconnRoutesPaths(st).has(path))) {
    return acr_grpc__gsReject(st, sid, es, 12n, ("unknown method " + path));
  } else {
    const s = acr_grpc__makeGsstream(
      path,
      hs,
      null,
      0n,
      acr_grpc__gsStreamWindow(),
      0n,
      es,
      null,
      acr_grpc__gsconnPeerInitWin(st),
      null,
      null,
      0n,
      0n,
      null,
      null,
      null,
      acr_grpc__gsDeadline(st, hs, atNs),
      atNs
    );
    const st1 = acr_grpc__gsPut(st, sid, s);
    if (al_truthy(acr_grpc__gsExpiredP(s, net.acrMonotonicNs()))) {
      return acr_grpc__gsExpire(st1, sid, s);
    } else if (al_truthy(es)) {
      return acr_grpc__gsDispatch(st1, sid, s);
    } else {
      return st1;
    }
  }
}

/** Decode before admitting the stream, since all header blocks share a dynamic table. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {string} block @param {boolean} es @param {bigint} atNs @caps (!io !actors !e !try) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsFinishHeaders(st, sid, block, es, atNs) {
  const __xar_m = gc.gsHpackDecode(acr_grpc__gsconnDec(st), block, 0n, 0n, 0n, 0n, null);
  if (false) {
    return acr_grpc__gsFatal(st, 9n, detail);
  }
  if (false) {
    const st1 = acr_grpc__gsconnWithDec(st, dec1);
    const ss = acr_grpc__gsconnStreams(st1);
    if (ss.has(sid)) {
      const s = ss.get(sid);
      if (al_truthy(acr_grpc__gsstreamRemoteClosed(s))) {
        return acr_grpc__gsReset(st1, sid, 5n);
      } else if ((!al_truthy(es))) {
        return acr_grpc__gsReset(st1, sid, 1n);
      } else if ((!(al_equal(gc.gsreqhdrsErr(gc.gsParseHdrs(pairs, true, null, gc.makeGsreqhdrs("", new Map(), new Map()), new Map())), "")))) {
        return acr_grpc__gsReset(st1, sid, 1n);
      } else {
        const s1 = acr_grpc__gsstreamWithRemoteClosed(s, true);
        return acr_grpc__gsDispatch(acr_grpc__gsPut(st1, sid, s1), sid, s1);
      }
    } else if (((sid & 1n) === 0n)) {
      return acr_grpc__gsFatal(st1, 1n, "even stream id from client");
    } else if ((sid <= acr_grpc__gsconnLastSid(st1))) {
      return acr_grpc__gsPush(st1, h2.acrH2FrameRstStream(sid, 5n));
    } else {
      const st2 = acr_grpc__gsconnWithLastSid(st1, sid);
      if (al_truthy(acr_grpc__gsconnGoawayIn(st2))) {
        return acr_grpc__gsPush(st2, h2.acrH2FrameRstStream(sid, 7n));
      } else if (((al_len(acr_grpc__gsconnStreams(st2)) >= acr_grpc__grpcserveroptsMaxStreams(acr_grpc__gsconnOpts(st2))) ||
        (al_len(acr_grpc__gsconnWatchers(st2)) >= acr_grpc__grpcserveroptsMaxStreams(acr_grpc__gsconnOpts(st2))))) {
        return acr_grpc__gsPush(st2, h2.acrH2FrameRstStream(sid, 7n));
      } else {
        return acr_grpc__gsOpenStream(st2, sid, pairs, es, atNs);
      }
    }
  }
  return null;
}

/** Handle HEADERS: start a CONTINUATION sequence or finish the block now. */
// local
/** @param {AcrGrpc__GsConn} st @param {h2.H2frame} frame @param {bigint} atNs @caps (!io !actors !e !try) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsOnHeaders(st, frame, atNs) {
  const flags = h2.h2frameFlags(frame);
  const sid = h2.h2frameStreamId(frame);
  const es = al_bool((!((flags & 1n) === 0n)));
  const block = gc.stripHeaders(flags, h2.h2framePayload(frame));
  if (((flags & 4n) === 0n)) {
    return acr_grpc__gsconnWithContAt(
      acr_grpc__gsconnWithContEs(
        acr_grpc__gsconnWithContChunks(acr_grpc__gsconnWithContSid(st, sid), [block]),
        es
      ),
      atNs
    );
  } else {
    return acr_grpc__gsFinishHeaders(st, sid, block, es, atNs);
  }
}

/**
 * Handle a frame while a header block is open: only CONTINUATION on the same stream is legal, and
 * blocks over 64 frames or 256 KiB are refused (ENHANCE_YOUR_CALM).
 */
// local
/** @param {AcrGrpc__GsConn} st @param {h2.H2frame} frame @caps (!io !actors !e !try) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsOnContinuation(st, frame) {
  const sid = acr_grpc__gsconnContSid(st);
  if (((!(h2.h2frameFtype(frame) === 9n)) || (!(h2.h2frameStreamId(frame) === sid)))) {
    return acr_grpc__gsFatal(st, 1n, "expected CONTINUATION");
  } else {
    const chunks = cons(h2.h2framePayload(frame), acr_grpc__gsconnContChunks(st));
    if (((al_len(chunks) > 64n) || (gc.chunksLen(chunks, 0n) > 262144n))) {
      return acr_grpc__gsFatal(st, 11n, "header block too large");
    } else if (((h2.h2frameFlags(frame) & 4n) === 0n)) {
      return acr_grpc__gsconnWithContChunks(st, chunks);
    } else {
      const es = acr_grpc__gsconnContEs(st);
      return acr_grpc__gsFinishHeaders(acr_grpc__gsconnWithContEs(
        acr_grpc__gsconnWithContChunks(acr_grpc__gsconnWithContSid(st, 0n), null),
        null
      ), sid, bytesConcat(reverse(chunks)), es, acr_grpc__gsconnContAt(st));
    }
  }
}

/** Credit the connection receive window once a quarter of it has been consumed. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} n @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsCreditConn(st, n) {
  const un = al_wrap((acr_grpc__gsconnConnUnacked(st) + n));
  if ((un >= al_wrap(al_div(acr_grpc__gsConnWindow(), 4n)))) {
    return acr_grpc__gsPush(acr_grpc__gsconnWithConnUnacked(
      acr_grpc__gsconnWithConnRecvWin(st, al_wrap((acr_grpc__gsconnConnRecvWin(st) + un))),
      0n
    ), h2.acrH2FrameWindowUpdate(0n, un));
  } else {
    return acr_grpc__gsconnWithConnUnacked(st, un);
  }
}

/**
 * Request body bytes that count as one unit of idle-budget progress, so a 1-byte trickle cannot
 * keep an otherwise idle connection alive.
 */
// local
/** @returns {bigint} */
function acr_grpc__gsRxUnit() {
  return 16384n;
}

/** Record one progress event (first SETTINGS, handler start or finish, response DATA, request body). */
// local
/** @param {AcrGrpc__GsConn} st @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsBump(st) {
  return acr_grpc__gsconnWithActivity(st, al_wrap((acr_grpc__gsconnActivity(st) + 1n)));
}

/** Count accepted request body bytes, recording progress once per gs-rx-unit bytes. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} n @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsRxCredit(st, n) {
  const total = al_wrap((acr_grpc__gsconnRxProgress(st) + n));
  if ((total >= acr_grpc__gsRxUnit())) {
    return acr_grpc__gsBump(acr_grpc__gsconnWithRxProgress(st, 0n));
  } else {
    return acr_grpc__gsconnWithRxProgress(st, total);
  }
}

/**
 * Handle DATA: enforce connection and stream receive windows, the request size bound and stream
 * state, buffer the body, return window credit, and dispatch on END_STREAM.
 */
// local
/** @param {AcrGrpc__GsConn} st @param {h2.H2frame} frame @param {bigint} atNs @caps (!io !actors !e !try) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsOnData(st, frame, atNs) {
  const sid = h2.h2frameStreamId(frame);
  const flags = h2.h2frameFlags(frame);
  const payload = h2.h2framePayload(frame);
  const n = al_len(payload);
  const es = al_bool((!((flags & 1n) === 0n)));
  const cwin = al_wrap((acr_grpc__gsconnConnRecvWin(st) - n));
  if ((cwin < 0n)) {
    return acr_grpc__gsFatal(st, 3n, "connection receive window exceeded");
  } else {
    const st0 = acr_grpc__gsCreditConn(acr_grpc__gsconnWithConnRecvWin(st, cwin), n);
    const ss = acr_grpc__gsconnStreams(st0);
    if (((!ss.has(sid)) && al_truthy(acr_grpc__gsIdleSidP(st0, sid)))) {
      return acr_grpc__gsFatal(st0, 1n, "DATA on idle stream");
    } else if ((!ss.has(sid))) {
      return st0;
    } else if (al_truthy(acr_grpc__gsstreamRemoteClosed(ss.get(sid)))) {
      return acr_grpc__gsReset(st0, sid, 5n);
    } else if ((al_wrap((acr_grpc__gsstreamRecvWin(ss.get(sid)) - n)) < 0n)) {
      return acr_grpc__gsReset(st0, sid, 3n);
    } else {
      const s = ss.get(sid);
      const data = gc.stripData(flags, payload);
      const total = al_wrap((acr_grpc__gsstreamRecvBytes(s) + al_len(data)));
      if ((total > al_wrap((acr_grpc__grpcserveroptsMaxRecv(acr_grpc__gsconnOpts(st0)) + 5n)))) {
        return acr_grpc__gsReject(st0, sid, es, 8n, "request exceeds max receive message size");
      } else {
        const un = al_wrap((acr_grpc__gsstreamUnacked(s) + n));
        const credit = (al_bool((!al_truthy(es))) && al_bool((un >= al_wrap(al_div(acr_grpc__gsStreamWindow(), 4n)))));
        const s1 = acr_grpc__makeGsstream(
          acr_grpc__gsstreamPath(s),
          acr_grpc__gsstreamHeaders(s),
          ((al_len(data) > 0n) ? cons(data, acr_grpc__gsstreamChunks(s)) : acr_grpc__gsstreamChunks(s)),
          total,
          al_wrap((al_wrap((acr_grpc__gsstreamRecvWin(s) - n)) + (al_truthy(credit) ? un : 0n))),
          (al_truthy(credit) ? 0n : un),
          es,
          acr_grpc__gsstreamWatcher(s),
          acr_grpc__gsstreamSendWin(s),
          acr_grpc__gsstreamRespStarted(s),
          acr_grpc__gsstreamOut(s),
          acr_grpc__gsstreamOutOff(s),
          acr_grpc__gsstreamOutBytes(s),
          acr_grpc__gsstreamTrailers(s),
          acr_grpc__gsstreamFinished(s),
          acr_grpc__gsstreamWaiter(s),
          acr_grpc__gsstreamDeadline(s),
          ((al_len(data) > 0n) ? atNs : acr_grpc__gsstreamRxAt(s))
        );
        const st1 = acr_grpc__gsPut(acr_grpc__gsRxCredit((al_truthy(credit) ? acr_grpc__gsPush(st0, h2.acrH2FrameWindowUpdate(sid, un)) : st0), al_len(data)), sid, s1);
        if (al_truthy(es)) {
          return acr_grpc__gsDispatch(st1, sid, s1);
        } else {
          return st1;
        }
      }
    }
  }
}

/** Add delta to every stream send window, reporting whether any exceeds 2^31 - 1. */
// local
/** @param {ReadonlyMap<bigint, AcrGrpc__GsStream>} ss @param {readonly bigint[]} ks @param {bigint} delta @param {boolean} over @returns {[ReadonlyMap<bigint, AcrGrpc__GsStream>, boolean]} */
function acr_grpc__gsAdjustWins(ss, ks, delta, over) {
  if ((ks === null)) {
    return cons(ss, over);
  } else {
    const s = ss.get(head(ks));
    const nw = al_wrap((acr_grpc__gsstreamSendWin(s) + delta));
    return acr_grpc__gsAdjustWins(mapPut(ss, head(ks), acr_grpc__gsstreamWithSendWin(s, nw)), tail(ks), delta, (al_truthy(over) ? over : al_bool((nw > 2147483647n))));
  }
}

/** Apply SETTINGS entries from off (RFC 9113 Section 6.5.2), returning the first error code or 0. */
// local
/** @param {AcrGrpc__GsConn} st @param {string} p @param {bigint} off @caps !e @returns {AcrGrpc__GsSet} */
function acr_grpc__gsSettingsLoop(st, p, off) {
  if ((off >= al_len(p))) {
    return acr_grpc__makeGsset(0n, st);
  } else {
    const id = gc.rdU16(p, off);
    const v = gc.rdU32(p, al_wrap((off + 2n)));
    const next = al_wrap((off + 6n));
    if ((id === 1n)) {
      return acr_grpc__gsSettingsLoop(acr_grpc__gsconnWithEnc(st, h2.acrH2HpackSetProtoMax(acr_grpc__gsconnEnc(st), v)), p, next);
    } else if (((id === 2n) && (v > 1n))) {
      return acr_grpc__makeGsset(1n, st);
    } else if ((id === 4n)) {
      if ((v > 2147483647n)) {
        return acr_grpc__makeGsset(3n, st);
      } else {
        const delta = al_wrap((v - acr_grpc__gsconnPeerInitWin(st)));
        const ss = acr_grpc__gsconnStreams(st);
        const adj = acr_grpc__gsAdjustWins(ss, mapKeys(ss), delta, null);
        if (al_truthy(tail(adj))) {
          return acr_grpc__makeGsset(3n, st);
        } else {
          return acr_grpc__gsSettingsLoop(acr_grpc__gsconnWithPeerInitWin(acr_grpc__gsconnWithStreams(st, head(adj)), v), p, next);
        }
      }
    } else if ((id === 5n)) {
      if (((v < 16384n) || (v > 16777215n))) {
        return acr_grpc__makeGsset(1n, st);
      } else {
        return acr_grpc__gsSettingsLoop(acr_grpc__gsconnWithPeerMaxFrame(st, v), p, next);
      }
    } else {
      return acr_grpc__gsSettingsLoop(st, p, next);
    }
  }
}

/**
 * True for a stream ID that is still idle: every even ID (the server never pushes) and every odd ID
 * above the highest one the client opened (RFC 9113 Sections 5.1 and 5.1.1).
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @caps !e @returns {boolean} */
function acr_grpc__gsIdleSidP(st, sid) {
  return (al_bool(((sid & 1n) === 0n)) || al_bool((sid > acr_grpc__gsconnLastSid(st))));
}

/** Handle WINDOW_UPDATE for the connection or one stream, then send any DATA it unblocked. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {bigint} inc @caps (!io !actors !try !e) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsOnWindowUpdate(st, sid, inc) {
  const ss = acr_grpc__gsconnStreams(st);
  if (((inc === 0n) && (sid === 0n))) {
    return acr_grpc__gsFatal(st, 1n, "zero connection WINDOW_UPDATE");
  } else if (((inc === 0n) && (!ss.has(sid)) && al_truthy(acr_grpc__gsIdleSidP(st, sid)))) {
    return acr_grpc__gsFatal(st, 1n, "WINDOW_UPDATE on idle stream");
  } else if ((inc === 0n)) {
    return acr_grpc__gsReset(st, sid, 1n);
  } else if ((sid === 0n)) {
    const nw = al_wrap((acr_grpc__gsconnConnSendWin(st) + inc));
    if ((nw > 2147483647n)) {
      return acr_grpc__gsFatal(st, 3n, "connection window overflow");
    } else {
      return acr_grpc__gsDrain(acr_grpc__gsconnWithConnSendWin(st, nw));
    }
  } else if (ss.has(sid)) {
    const nw = al_wrap((acr_grpc__gsstreamSendWin(ss.get(sid)) + inc));
    if ((nw > 2147483647n)) {
      return acr_grpc__gsReset(st, sid, 3n);
    } else {
      return acr_grpc__gsDrain(acr_grpc__gsPut(st, sid, acr_grpc__gsstreamWithSendWin(ss.get(sid), nw)));
    }
  } else if (al_truthy(acr_grpc__gsIdleSidP(st, sid))) {
    return acr_grpc__gsFatal(st, 1n, "WINDOW_UPDATE on idle stream");
  } else {
    return st;
  }
}

/** Dispatch one validated frame by type; nil means the connection was torn down. */
// local
/** @param {AcrGrpc__GsConn} st @param {h2.H2frame} frame @param {bigint} atNs @caps (!io !actors !e !try) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsOnFrame(st, frame, atNs) {
  const ftype = h2.h2frameFtype(frame);
  const flags = h2.h2frameFlags(frame);
  const sid = h2.h2frameStreamId(frame);
  const payload = h2.h2framePayload(frame);
  if ((!(acr_grpc__gsconnContSid(st) === 0n))) {
    return acr_grpc__gsOnContinuation(st, frame);
  } else if (((!al_truthy(acr_grpc__gsconnGotSettings(st))) && (!((ftype === 4n) && ((flags & 1n) === 0n))))) {
    return acr_grpc__gsFatal(st, 1n, "first frame must be SETTINGS");
  } else if ((ftype === 0n)) {
    return acr_grpc__gsOnData(st, frame, atNs);
  } else if ((ftype === 1n)) {
    return acr_grpc__gsOnHeaders(st, frame, atNs);
  } else if ((ftype === 3n)) {
    if (((!acr_grpc__gsconnStreams(st).has(sid)) && al_truthy(acr_grpc__gsIdleSidP(st, sid)))) {
      return acr_grpc__gsFatal(st, 1n, "RST_STREAM on idle stream");
    } else {
      return acr_grpc__gsDrop(st, sid);
    }
  } else if ((ftype === 4n)) {
    if ((!((flags & 1n) === 0n))) {
      return st;
    } else {
      const r = acr_grpc__gsSettingsLoop((
        al_truthy(acr_grpc__gsconnGotSettings(st))
          ? st
          : acr_grpc__gsBump(acr_grpc__gsconnWithGotSettings(st, true))
      ), payload, 0n);
      if ((acr_grpc__gssetErr(r) === 0n)) {
        return acr_grpc__gsDrain(acr_grpc__gsPush(acr_grpc__gssetSt(r), h2.acrH2FrameSettingsAck()));
      } else {
        return acr_grpc__gsFatal(st, acr_grpc__gssetErr(r), "invalid SETTINGS");
      }
    }
  } else if ((ftype === 5n)) {
    return acr_grpc__gsFatal(st, 1n, "PUSH_PROMISE from client");
  } else if ((ftype === 6n)) {
    if (((flags & 1n) === 0n)) {
      return acr_grpc__gsPush(st, h2.acrH2FramePing(payload, true));
    } else {
      return st;
    }
  } else if ((ftype === 7n)) {
    return acr_grpc__gsconnWithGoawayIn(st, true);
  } else if ((ftype === 8n)) {
    return acr_grpc__gsOnWindowUpdate(st, sid, (gc.rdU32(payload, 0n) & 2147483647n));
  } else if ((ftype === 9n)) {
    return acr_grpc__gsFatal(st, 1n, "unexpected CONTINUATION");
  } else {
    return st;
  }
}

/** Cancel every live handler watcher and release every waiting emit. */
// local
/** @param {AcrGrpc__GsConn} st @param {readonly bigint[]} ks @caps (!actors !e) @returns {boolean} */
function acr_grpc__gsCancelAll(st, ks) {
  if ((ks === null)) {
    return true;
  } else {
    acr_grpc__gsDrop(st, head(ks));
    return acr_grpc__gsCancelAll(st, tail(ks));
  }
}

/** Socket writes are split into chunks of this size so the write budget bounds progress, not volume. */
// local
/** @returns {bigint} */
function acr_grpc__gsWriteChunk() {
  return 262144n;
}

/**
 * Connection write budget per chunk once SETTINGS arrived: a peer that accepts no bytes for 10 s is
 * dead. It never depends on any stream's RPC deadline; expired RPCs are ended per stream instead.
 */
// local
/** @returns {bigint} */
function acr_grpc__gsWriteMs() {
  return 10000n;
}

/** Write data from off in gs-write-chunk pieces, each under its own ms budget. */
// local
/** @param {h2.H2transport} tr @param {string} data @param {bigint} off @param {bigint} ms @caps (!io !actors !try) @returns {boolean} */
function acr_grpc__gsWriteLoop(tr, data, off, ms) {
  if ((off >= al_len(data))) {
    return true;
  } else {
    const end = gc.imin(al_len(data), al_wrap((off + acr_grpc__gsWriteChunk())));
    return (
      al_truthy(gt.trWriteAll(tr, al_sub(data, off, end), ms))
        ? acr_grpc__gsWriteLoop(tr, data, end, ms)
        : null
    );
  }
}

/** Flush the output buffer under budget ms (at least 1). */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} ms @caps (!io !actors !try !e) @returns {boolean} */
function acr_grpc__gsWriteOutMs(st, ms) {
  const wb = acr_grpc__gsconnWbuf(st);
  if ((wb === null)) {
    return true;
  } else {
    return acr_grpc__gsWriteLoop(acr_grpc__gsconnTr(st), bytesConcat(reverse(wb)), 0n, ((ms < 1n) ? 1n : ms));
  }
}

/**
 * Flush the output buffer: bounded by the preface deadline until SETTINGS arrived, then by the
 * per-chunk connection write budget.
 */
// local
/** @param {AcrGrpc__GsConn} st @caps (!io !actors !try !e) @returns {boolean} */
function acr_grpc__gsWriteOut(st) {
  return acr_grpc__gsWriteOutMs(st, (
    al_truthy(acr_grpc__gsconnGotSettings(st))
      ? acr_grpc__gsWriteMs()
      : gc.msUntil(acr_grpc__gsconnPrefaceUntil(st), net.acrMonotonicNs())
  ));
}

/** Tear the connection down: cancel handlers and close the transport exactly once. */
// local
/** @param {AcrGrpc__GsConn} st @caps (!io !actors !try !e) @returns {boolean} */
function acr_grpc__gsShutdown(st) {
  acr_grpc__gsCancelAll(st, mapKeys(acr_grpc__gsconnStreams(st)));
  return gt.trClose(acr_grpc__gsconnTr(st));
}

/**
 * Connection error: queue GOAWAY with code and detail, write it (1 s budget: the peer may be the
 * reason the connection is going away), and tear down (always nil).
 */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} code @param {string} detail @caps (!io !actors !try !e) @returns {(AcrGrpc__GsConn | null)} */
function acr_grpc__gsFatal(st, code, detail) {
  const st1 = acr_grpc__gsPush(st, h2.acrH2FrameGoaway(acr_grpc__gsconnLastSid(st), code, detail));
  acr_grpc__gsWriteOutMs(st1, 1000n);
  acr_grpc__gsShutdown(st1);
  return null;
}

/** Idle budget of a connection in nanoseconds. */
// local
/** @param {AcrGrpc__GsConn} st @caps !e @returns {bigint} */
function acr_grpc__gsIdleNs(st) {
  return al_wrap((acr_grpc__grpcserveroptsIdleMs(acr_grpc__gsconnOpts(st)) * 1000000n));
}

/** True for a stream still waiting for its request (no END_STREAM yet, so no handler). */
// local
/** @param {AcrGrpc__GsStream} s @returns {boolean} */
function acr_grpc__gsAwaitingP(s) {
  return (
    al_bool((!al_truthy(acr_grpc__gsstreamRemoteClosed(s)))) &&
    al_bool((acr_grpc__gsstreamWatcher(s) === null))
  );
}

/** True for an incomplete request that received no bytes for the idle budget. */
// local
/** @param {AcrGrpc__GsStream} s @param {bigint} now @param {bigint} idleNs @returns {boolean} */
function acr_grpc__gsStalledP(s, now, idleNs) {
  return (
    al_truthy(acr_grpc__gsAwaitingP(s))
      ? al_bool((al_wrap((acr_grpc__gsstreamRxAt(s) + idleNs)) <= now))
      : null
  );
}

/** Expire all due RPCs and cancel stalled requests before processing another frame or handler output. */
// local
/** @param {AcrGrpc__GsConn} st @param {readonly bigint[]} keys @param {bigint} now @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsExpireDue(st, keys, now) {
  if ((keys === null)) {
    return st;
  } else {
    const sid = head(keys);
    const s = acr_grpc__gsconnStreams(st).get(sid);
    return acr_grpc__gsExpireDue((al_truthy(acr_grpc__gsExpiredP(s, now)) ? acr_grpc__gsExpire(st, sid, s) : (al_truthy(acr_grpc__gsStalledP(s, now, acr_grpc__gsIdleNs(st))) ? acr_grpc__gsReject(st, sid, null, 1n, "request idle timeout") : st)), tail(keys), now);
  }
}

/** Recheck expiry after a blocking receive, before accepting new work for any stream. */
// local
/** @param {AcrGrpc__GsConn} st @caps (!io !actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsCheckDeadlines(st) {
  return acr_grpc__gsExpireDue(st, mapKeys(acr_grpc__gsconnStreams(st)), net.acrMonotonicNs());
}

/** Bound the next blocking operation by the earliest RPC deadline or stalled-request cutoff. */
// local
/** @param {ReadonlyMap<bigint, AcrGrpc__GsStream>} streams @param {readonly bigint[]} keys @param {bigint} until @param {bigint} idleNs @returns {bigint} */
function acr_grpc__gsNextDeadline(streams, keys, until, idleNs) {
  if ((keys === null)) {
    return until;
  } else {
    const s = streams.get(head(keys));
    const d = acr_grpc__gsstreamDeadline(s);
    const u1 = ((d > 0n) ? gc.imin(until, d) : until);
    const u2 = (
      al_truthy(acr_grpc__gsAwaitingP(s))
        ? gc.imin(u1, al_wrap((acr_grpc__gsstreamRxAt(s) + idleNs)))
        : u1
    );
    return acr_grpc__gsNextDeadline(streams, tail(keys), u2, idleNs);
  }
}

/** True when some stream's handler is still running: the connection then never counts as idle. */
// local
/** @param {ReadonlyMap<bigint, AcrGrpc__GsStream>} streams @param {readonly bigint[]} keys @returns {boolean} */
function acr_grpc__gsBusyP(streams, keys) {
  if ((keys === null)) {
    return null;
  } else if (al_truthy((() => {
    const s = streams.get(head(keys));
    return (
      al_bool((!(acr_grpc__gsstreamWatcher(s) === null))) &&
      al_bool((!al_truthy(acr_grpc__gsstreamFinished(s))))
    );
  })())) {
    return true;
  } else {
    return acr_grpc__gsBusyP(streams, tail(keys));
  }
}

/** Retract a timed-out emit, leaving a later emit's waiter untouched. */
// local
/** @param {AcrGrpc__GsConn} st @param {bigint} sid @param {bigint} token @caps (!actors !e) @returns {AcrGrpc__GsConn} */
function acr_grpc__gsCancelEmit(st, sid, token) {
  const s = al_map_get_or(acr_grpc__gsconnStreams(st), sid, null);
  if ((s === null)) {
    return st;
  } else {
    const w = acr_grpc__gsstreamWaiter(s);
    if (((!(w === null)) && (tail(w) === token))) {
      return acr_grpc__gsReset(st, sid, 8n);
    } else {
      return st;
    }
  }
}

/** Forget a handler watcher that exited, freeing its in-flight handler slot. */
// local
/** @param {AcrGrpc__GsConn} st @param {Pid<AcrGrpc__GsWatchMsg>} w @caps !e @returns {AcrGrpc__GsConn} */
function acr_grpc__gsWatcherDown(st, w) {
  return acr_grpc__gsconnWithWatchers(st, mapDel(acr_grpc__gsconnWatchers(st), w));
}

/**
 * Handle protocol input, actor exits and timers while the coordinator owns the transport. seen is the
 * activity count at the last progress mark; an idle connection is closed with GOAWAY(NO_ERROR), and a
 * header block left unfinished (CONTINUATION pending) for 2 s is GOAWAY(PROTOCOL_ERROR).
 */
// local
/** @param {AcrGrpc__GsConn} st @param {Pid<AcrGrpc__GsReadAck>} reader @param {bigint} seen @caps (!io !actors !e !try) @returns {string} */
function acr_grpc__gsLoop(st, reader, seen) {
  const now = net.acrMonotonicNs();
  const init = al_bool((!al_truthy(acr_grpc__gsconnGotSettings(st))));
  const inCont = al_bool((!(acr_grpc__gsconnContSid(st) === 0n)));
  const contUntil = (al_truthy(inCont) ? al_wrap((acr_grpc__gsconnContAt(st) + 2000000000n)) : 0n);
  const s0 = acr_grpc__gsDrain(acr_grpc__gsExpireDue(st, mapKeys(acr_grpc__gsconnStreams(st)), now));
  const busy = acr_grpc__gsBusyP(acr_grpc__gsconnStreams(s0), mapKeys(acr_grpc__gsconnStreams(s0)));
  const s = (
    (al_truthy(busy) || (!(acr_grpc__gsconnActivity(s0) === seen)))
      ? acr_grpc__gsconnWithProgressAt(s0, now)
      : s0
  );
  const ss = acr_grpc__gsconnStreams(s);
  const idleNs = acr_grpc__gsIdleNs(s);
  const idleAt = al_wrap((acr_grpc__gsconnProgressAt(s) + idleNs));
  const baseUntil = (al_truthy(init) ? acr_grpc__gsconnPrefaceUntil(s) : idleAt);
  const until = (
    al_truthy(acr_grpc__gsSendableP(s, mapKeys(ss)))
      ? now
      : acr_grpc__gsNextDeadline(ss, mapKeys(ss), (al_truthy(inCont) ? gc.imin(baseUntil, contUntil) : baseUntil), idleNs)
  );
  if ((al_truthy(init) && (now >= acr_grpc__gsconnPrefaceUntil(s)))) {
    acr_grpc__gsShutdown(s);
    return sym("preface-timeout");
  } else if ((al_truthy(inCont) && (now >= contUntil))) {
    acr_grpc__gsFatal(s, 1n, "header block timeout");
    return sym("header-timeout");
  } else if (((!al_truthy(init)) && (!al_truthy(busy)) && (now >= idleAt))) {
    acr_grpc__gsFatal(s, 0n, "idle timeout");
    return sym("idle-timeout");
  } else if ((!al_truthy(acr_grpc__gsWriteOut(s)))) {
    acr_grpc__gsShutdown(s);
    return sym("write-failed");
  } else {
    const s1 = acr_grpc__gsconnWithWbuf(s, null);
    const r = (() => {
      const __xar_msg = recvTimeout(gc.msUntil(until, net.acrMonotonicNs())); // recv-match
      if (__xar_msg === null) {
        return s1;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsInFrame")) {
          const frame = __xar_m.frame;
          const atNs = __xar_m.atNs;
          if (al_truthy(gt.grpcSend(reader, AcrGrpc__GsReadNext()))) {
            return acr_grpc__gsOnFrame(acr_grpc__gsCheckDeadlines(s1), frame, atNs);
          } else {
            acr_grpc__gsShutdown(s1);
            return null;
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsInEnd")) {
          const code = __xar_m.code;
          const detail = __xar_m.detail;
          if ((code === 0n)) {
            acr_grpc__gsShutdown(s1);
            return null;
          } else {
            return acr_grpc__gsFatal(s1, code, detail);
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, reader)) {
            acr_grpc__gsShutdown(s1);
            return null;
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          return acr_grpc__gsWatcherDown(s1, p);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsEmit")) {
          const sid = __xar_m.sid;
          const data = __xar_m.data;
          const replyTo = __xar_m.replyTo;
          const token = __xar_m.token;
          return acr_grpc__gsOnEmit(acr_grpc__gsCheckDeadlines(s1), sid, data, replyTo, token);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsEmitCancel")) {
          const sid = __xar_m.sid;
          const token = __xar_m.token;
          return acr_grpc__gsCancelEmit(s1, sid, token);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsFinish")) {
          const sid = __xar_m.sid;
          const status = __xar_m.status;
          const message = __xar_m.message;
          const payload = __xar_m.payload;
          const unary = __xar_m.unary;
          const md = __xar_m.trailers;
          return acr_grpc__gsOnFinish(acr_grpc__gsCheckDeadlines(s1), sid, status, message, payload, unary, md);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsStop")) {
          return acr_grpc__gsFatal(s1, 0n, "server shutdown");
        }
        return null;
      }
    })();
    if ((r === null)) {
      return sym("closed");
    } else if ((al_truthy(acr_grpc__gsconnGoawayIn(r)) && (al_len(acr_grpc__gsconnStreams(r)) === 0n))) {
      acr_grpc__gsWriteOutMs(r, 1000n);
      acr_grpc__gsShutdown(r);
      return sym("goaway");
    } else {
      return acr_grpc__gsLoop(r, reader, acr_grpc__gsconnActivity(s));
    }
  }
}

/**
 * Run one server connection: spawn its frame reader, send SETTINGS and the connection window
 * increment, then enter the coordinator loop.
 */
// local
/** @param {h2.H2transport} tr @param {AcrGrpc__GsDisp} dispatch @param {ReadonlyMap<string, boolean>} paths @param {AcrGrpc__GrpcServerOpts} opts @param {string} peerCert @caps (!io !actors !e !try) @returns {string} */
function acr_grpc__gsConnRun(tr, dispatch, paths, opts, peerCert) {
  const me = self();
  const now = net.acrMonotonicNs();
  const until = al_wrap((now + 2000000000n));
  const reader = spawn(
    (() => {
      monitor(me);
      gt.trWatch(tr);
      return acr_grpc__gsReaderPreface(tr, "", me);
    }),
    null
  );
  const init = (h2.acrH2FrameSettings(
    [
      cons(3n, acr_grpc__grpcserveroptsMaxStreams(opts)),
      cons(4n, acr_grpc__gsStreamWindow()),
      cons(6n, 65536n)
    ]
  ) + h2.acrH2FrameWindowUpdate(0n, al_wrap((acr_grpc__gsConnWindow() - 65535n))));
  const st = acr_grpc__makeGsconn(
    tr,
    h2.acrH2HpackNew(4096n),
    h2.acrH2HpackNew(4096n),
    new Map(),
    0n,
    0n,
    null,
    null,
    acr_grpc__gsConnWindow(),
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
  return acr_grpc__gsLoop(st, reader, 0n);
}

/** Live connections: coordinator pid to its transport (closed by the manager if the coordinator crashes). */
/** @typedef {ReadonlyMap<Pid<AcrGrpc__GsMsg>, h2.H2transport>} AcrGrpc__GsConns */

/**
 * Server manager state: routes, bounds, live connections, and the count of acceptor loops (the h2c
 * accept loop or the TLS handshake pool) that have not reported done.
 */
class AcrGrpc__GsMgr {
  constructor(routesDispatch, routesPaths, opts, conns, loops) {
    this.routesDispatch = routesDispatch;
    this.routesPaths = routesPaths;
    this.opts = opts;
    this.conns = conns;
    this.loops = loops;
    Object.freeze(this);
  }
}

/** Live connections per server. */
// local
/** @returns {bigint} */
function acr_grpc__gsConnCap() {
  return 256n;
}

/** Ask every connection coordinator to stop. */
// local
/** @param {readonly Pid<AcrGrpc__GsMsg>[]} ks @caps (!actors !try) @returns {boolean} */
function acr_grpc__gsStopConns(ks) {
  if ((ks === null)) {
    return true;
  } else {
    if (al_truthy(gt.grpcSend(head(ks), AcrGrpc__GsStop()))) {
      null;
    } else {
      sup.exitActor(head(ks), sym("kill"));
    }
    return acr_grpc__gsStopConns(tail(ks));
  }
}

/**
 * Forget a coordinator that went down; one that did not exit normally may not have closed its
 * transport, so a helper actor closes it (without blocking the manager on an unresponsive transport).
 */
// local
/** @param {AcrGrpc__GsConns} conns @param {Pid<AcrGrpc__GsMsg>} p @param {string} reason @caps (!io !actors !try) @returns {AcrGrpc__GsConns} */
function acr_grpc__gsConnDown(conns, p, reason) {
  if ((!conns.has(p))) {
    return conns;
  } else {
    const tr = conns.get(p);
    if (al_eq(reason, sym("normal"))) {
      null;
    } else {
      spawn(
        (() => {
          return gt.trClose(tr);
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
/** @param {AcrGrpc__GsMgr} m @param {bigint} deadlineNs @caps (!io !actors !try !e) @returns {boolean} */
function acr_grpc__gsMgrDrain(m, deadlineNs) {
  const left = al_wrap(al_div(al_wrap((deadlineNs - net.acrMonotonicNs())), 1000000n));
  const done = (al_bool((al_len(acr_grpc__gsmgrConns(m)) === 0n)) && al_bool((acr_grpc__gsmgrLoops(m) <= 0n)));
  if ((al_truthy(done) || (left <= 0n))) {
    return done;
  } else {
    const __xar_msg = recvTimeout(left); // recv-match
    if (__xar_msg === null) {
      return acr_grpc__gsMgrDrain(m, deadlineNs);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsMgrAccept")) {
        const acceptor = __xar_m.acceptor;
        const deadline = __xar_m.deadline;
        gt.grpcSend(acceptor, AcrGrpc__GsAcceptAcked(deadline, null));
        return acr_grpc__gsMgrDrain(m, deadlineNs);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsMgrAcceptorDone")) {
        return acr_grpc__gsMgrDrain(acr_grpc__gsmgrWithLoops(m, al_wrap((acr_grpc__gsmgrLoops(m) - 1n))), deadlineNs);
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        const reason = head(tail(tail(__xar_m)));
        return acr_grpc__gsMgrDrain(acr_grpc__gsmgrWithConns(m, acr_grpc__gsConnDown(acr_grpc__gsmgrConns(m), p, reason)), deadlineNs);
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
/** @param {AcrGrpc__GsMgr} m @param {h2.H2transport} tr @param {string} pc @param {Pid<AcrGrpc__GsAcceptAck>} acceptor @param {bigint} deadline @caps (!io !actors !e !try) @returns {AcrGrpc__GsMgr} */
function acr_grpc__gsMgrAdmit(m, tr, pc, acceptor, deadline) {
  if (((!(net.acrMonotonicNs() < deadline)) ||
    (al_len(acr_grpc__gsmgrConns(m)) >= acr_grpc__gsConnCap()))) {
    gt.grpcSend(acceptor, AcrGrpc__GsAcceptAcked(deadline, null));
    return m;
  } else {
    const dispatch = acr_grpc__gsmgrRoutesDispatch(m);
    const paths = acr_grpc__gsmgrRoutesPaths(m);
    const opts = acr_grpc__gsmgrOpts(m);
    const c = spawn(
      (() => {
        return acr_grpc__gsConnRun(tr, dispatch, paths, opts, pc);
      }),
      null
    );
    monitor(c);
    if (al_truthy(gt.grpcSend(acceptor, AcrGrpc__GsAcceptAcked(deadline, true)))) {
      null;
    } else if (al_truthy(gt.grpcSend(c, AcrGrpc__GsStop()))) {
      null;
    } else {
      sup.exitActor(c, sym("kill"));
    }
    return acr_grpc__gsmgrWithConns(m, mapPut(acr_grpc__gsmgrConns(m), c, tr));
  }
}

/**
 * Manager loop: spawns and monitors one coordinator per accepted transport and stops them all on
 * GsMgrStop, replying once draining completes.
 */
// local
/** @param {AcrGrpc__GsMgr} m @caps (!io !actors !e !try) @returns {string} */
function acr_grpc__gsMgrLoop(m) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GsMgrAccept")) {
    const tr = __xar_msg.tr;
    const pc = __xar_msg.peerCert;
    const acceptor = __xar_msg.acceptor;
    const deadline = __xar_msg.deadline;
    return acr_grpc__gsMgrLoop(acr_grpc__gsMgrAdmit(m, tr, pc, acceptor, deadline));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GsMgrAcceptorDone")) {
    return acr_grpc__gsMgrLoop(acr_grpc__gsmgrWithLoops(m, al_wrap((acr_grpc__gsmgrLoops(m) - 1n))));
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    return acr_grpc__gsMgrLoop(acr_grpc__gsmgrWithConns(m, acr_grpc__gsConnDown(acr_grpc__gsmgrConns(m), p, reason)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GsMgrStop")) {
    const replyTo = __xar_msg.replyTo;
    acr_grpc__gsStopConns(mapKeys(acr_grpc__gsmgrConns(m)));
    const ok = acr_grpc__gsMgrDrain(m, al_wrap((net.acrMonotonicNs() + al_wrap((al_wrap((acr_grpc__grpcserveroptsHandshakeMs(acr_grpc__gsmgrOpts(m)) + 3000n)) * 1000000n)))));
    gt.grpcSend(replyTo, AcrGrpc__GsMgrStopped(ok));
    return sym("stopped");
  }
  return null;
}

/**
 * Most TLS handshakes in flight at once, matching the live-connection cap; sockets accepted beyond
 * it are closed at once.
 */
// local
/** @returns {bigint} */
function acr_grpc__gsHsCap() {
  return 256n;
}

/** In-flight TLS handshakes: handshake actor to the accepted socket the loop still owns. */
/** @typedef {ReadonlyMap<Pid<AcrGrpc__GsAcceptAck>, bigint>} AcrGrpc__GsHs */

/**
 * One TLS handshake actor: run the parsed server profile (ALPN h2 enforced) on one accepted socket,
 * release it from the accept loop, then hand the link to the manager.
 */
// local
/** @param {bigint} fd @param {tls.Tlsservercfg} cfg @param {bigint} tmo @param {Pid<AcrGrpc__GsMgrMsg>} mgr @param {Pid<AcrGrpc__GsPoolMsg>} lp @caps (!io !fs-ro !actors !try) @returns {string} */
function acr_grpc__gsTlsHsOne(fd, cfg, tmo, mgr, lp) {
  const link = acr_grpc__tlsLink(tls.acrTlsAcceptFdOpts(fd, cfg, tmo));
  const me = self();
  gt.grpcSend(lp, AcrGrpc__GsHsDone(me));
  if ((link === null)) {
    return sym("failed");
  } else {
    acr_grpc__gsHandoff(mgr, acr_grpc__grpctlslinkTransport(link), acr_grpc__grpctlslinkPeerCert(link));
    return sym("accepted");
  }
}

/**
 * Forget finished handshakes whose reports already arrived, without blocking. A handshake actor that
 * died without reporting may still own its socket, which is closed here.
 */
// local
/** @param {AcrGrpc__GsHs} hs @caps (!io !actors) @returns {AcrGrpc__GsHs} */
function acr_grpc__gsHsReap(hs) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return hs;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsHsDone")) {
      const a = __xar_m.acceptor;
      return acr_grpc__gsHsReap(mapDel(hs, a));
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const a = head(tail(__xar_m));
      if (hs.has(a)) {
        net.acrTcpClose(hs.get(a));
      }
      return acr_grpc__gsHsReap(mapDel(hs, a));
    }
    return null;
  }
}

/** Close every in-flight handshake socket so a stopping server never waits for slow clients. */
// local
/** @param {AcrGrpc__GsHs} hs @param {readonly Pid<AcrGrpc__GsAcceptAck>[]} ks @caps !io @returns {boolean} */
function acr_grpc__gsHsCancel(hs, ks) {
  if ((ks === null)) {
    return true;
  } else {
    net.acrTcpClose(hs.get(head(ks)));
    return acr_grpc__gsHsCancel(hs, tail(ks));
  }
}

/** Wait (bounded by until) for cancelled handshake actors to report or exit. */
// local
/** @param {AcrGrpc__GsHs} hs @param {bigint} until @caps (!io !actors) @returns {boolean} */
function acr_grpc__gsHsDrain(hs, until) {
  const left = gc.msUntil(until, net.acrMonotonicNs());
  if (((al_len(hs) === 0n) || (left === 0n))) {
    return al_bool((al_len(hs) === 0n));
  } else {
    const __xar_msg = recvTimeout(left); // recv-match
    if (__xar_msg === null) {
      return acr_grpc__gsHsDrain(hs, until);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsHsDone")) {
        const a = __xar_m.acceptor;
        return acr_grpc__gsHsDrain(mapDel(hs, a), until);
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const a = head(tail(__xar_m));
        return acr_grpc__gsHsDrain(mapDel(hs, a), until);
      }
      return null;
    }
  }
}

/**
 * TLS accept loop: accept raw TCP sockets like h2c and give each its own handshake actor, at most
 * gs-hs-cap at once (excess and, once the listener closes, in-flight handshake sockets are closed).
 */
// local
/** @param {bigint} lfd @param {tls.Tlsservercfg} cfg @param {bigint} tmo @param {Pid<AcrGrpc__GsMgrMsg>} mgr @param {AcrGrpc__GsHs} hs @caps (!io !fs-ro !actors !try) @returns {string} */
function acr_grpc__gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs) {
  const fd = net.acrTcpAcceptOpt(lfd, -1n);
  const hs1 = acr_grpc__gsHsReap(hs);
  if ((!(fd === null))) {
    if ((al_len(hs1) >= acr_grpc__gsHsCap())) {
      net.acrTcpClose(fd);
      return acr_grpc__gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs1);
    } else {
      const lp = self();
      const a = spawn(
        (() => {
          monitor(mgr);
          return acr_grpc__gsTlsHsOne(fd, cfg, tmo, mgr, lp);
        }),
        null
      );
      monitor(a);
      return acr_grpc__gsTlsAcceptLoop(lfd, cfg, tmo, mgr, mapPut(hs1, a, fd));
    }
  } else if ((net.acrTcpReadOpt(lfd, 0n, 0n) === null)) {
    acr_grpc__gsHsCancel(hs1, mapKeys(hs1));
    acr_grpc__gsHsDrain(hs1, al_wrap((net.acrMonotonicNs() + 2000000000n)));
    gt.grpcSend(mgr, AcrGrpc__GsMgrAcceptorDone());
    return sym("stopped");
  } else {
    {
      const __xar_msg = recvTimeout(20n); // recv-match
      if (__xar_msg === null) {
        null;
      } else {
      }
    }
    return acr_grpc__gsTlsAcceptLoop(lfd, cfg, tmo, mgr, hs1);
  }
}

/**
 * Transfer a transport only after acknowledged admission. The manager answers every offer, so waiting for
 * that answer or its down notice keeps one owner: either a coordinator owns tr, or this acceptor closes it.
 */
// local
/** @param {Pid<AcrGrpc__GsMgrMsg>} mgr @param {h2.H2transport} tr @param {string} pc @caps (!io !actors !try) @returns {boolean} */
function acr_grpc__gsHandoff(mgr, tr, pc) {
  const deadline = al_wrap((net.acrMonotonicNs() + 1000000000n));
  if ((al_truthy(gt.grpcSend(mgr, AcrGrpc__GsMgrAccept(tr, pc, self(), deadline))) &&
    al_truthy((() => {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpc__GsAcceptAcked")) {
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
    gt.trClose(tr);
    return null;
  }
}

/** Cleartext h2c accept loop: hand each accepted socket to the manager until the listener closes. */
// local
/** @param {bigint} lfd @param {Pid<AcrGrpc__GsMgrMsg>} mgr @caps (!io !actors !try) @returns {string} */
function acr_grpc__gsTcpAcceptLoop(lfd, mgr) {
  const fd = net.acrTcpAcceptOpt(lfd, -1n);
  if ((!(fd === null))) {
    acr_grpc__gsHandoff(mgr, h2.h2tcptransport(fd), "");
    return acr_grpc__gsTcpAcceptLoop(lfd, mgr);
  } else if ((net.acrTcpReadOpt(lfd, 0n, 0n) === null)) {
    gt.grpcSend(mgr, AcrGrpc__GsMgrAcceptorDone());
    return sym("stopped");
  } else {
    {
      const __xar_msg = recvTimeout(20n); // recv-match
      if (__xar_msg === null) {
        null;
      } else {
      }
    }
    return acr_grpc__gsTcpAcceptLoop(lfd, mgr);
  }
}

/** Spawn the server manager actor expecting loops acceptor-loop done reports. */
// local
/** @param {AcrGrpc__GsDisp} dispatch @param {ReadonlyMap<string, boolean>} paths @param {AcrGrpc__GrpcServerOpts} opts @param {bigint} loops @caps (!io !actors !e !try) @returns {Pid<AcrGrpc__GsMgrMsg>} */
function acr_grpc__gsSpawnMgr(dispatch, paths, opts, loops) {
  return spawn(
    (() => {
      return acr_grpc__gsMgrLoop(acr_grpc__makeGsmgr(dispatch, paths, opts, new Map(), loops));
    }),
    null
  );
}

/**
 * Bind port (0 picks an ephemeral one) and run an h2c server over a dispatch source; nil when the
 * port cannot be bound.
 */
// local
/** @param {bigint} port @param {AcrGrpc__GsDisp} disp @param {ReadonlyMap<string, boolean>} paths @param {AcrGrpc__GrpcServerOpts} opts @caps (!io !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__gsStartH2c(port, disp, paths, opts) {
  const lr = net.acrTcpListenOpt(port);
  if ((lr === null)) {
    return null;
  } else {
    const lfd = head(lr);
    const mgr = acr_grpc__gsSpawnMgr(disp, paths, acr_grpc__gsNormOpts(opts), 1n);
    spawn(
      (() => {
        monitor(mgr);
        return acr_grpc__gsTcpAcceptLoop(lfd, mgr);
      }),
      null
    );
    return acr_grpc__makeGrpcserver(lfd, tail(lr), mgr);
  }
}

/**
 * Start a cleartext h2c gRPC server dispatching through a statically effect-checked thunk: paths
 * names every method the server answers (anything else is UNIMPLEMENTED) and dispatch starts the
 * method at path in its handler actor. No dynamic dispatch, whatever capabilities the handlers use.
 */
/** @param {bigint} port @param {AcrGrpc__GsDispatchOf} dispatch @param {ReadonlyMap<string, boolean>} paths @param {AcrGrpc__GrpcServerOpts} opts @caps (!io !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__grpcServerStartDispatchOpts(port, dispatch, paths, opts) {
  return acr_grpc__gsStartH2c(port, acr_grpc__makeGsdisp(dispatch, acr_grpc__grpcNewRoutes(), null), paths, opts);
}

/** Start a cleartext h2c gRPC server on port (0 picks an ephemeral port) with explicit bounds. */
/** @param {bigint} port @param {AcrGrpc__GrpcRoutesOf} routes @param {AcrGrpc__GrpcServerOpts} opts @caps (!io !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__grpcServerStartOpts(port, routes, opts) {
  return acr_grpc__gsStartH2c(port, acr_grpc__makeGsdisp(acr_grpc__gsNoDispatch, routes, true), acr_grpc__routePaths(routes), opts);
}

/** Start a cleartext h2c gRPC server with default bounds. */
/** @param {bigint} port @param {AcrGrpc__GrpcRoutesOf} routes @caps (!io !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__grpcServerStart(port, routes) {
  return acr_grpc__grpcServerStartOpts(port, routes, acr_grpc__grpcDefaultServerOpts());
}

/** True for a TLS option value naming a supported key kind and cipher preference. */
// local
/** @param {string} key @param {string} certDer @param {ReadonlyMap<string, string>} topts @returns {boolean} */
function acr_grpc__tlsOptsOk(key, certDer, topts) {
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
/** @param {ReadonlyMap<string, string>} topts @param {bigint} dflt @returns {bigint} */
function acr_grpc__gsHsMs(topts, dflt) {
  const s = al_map_get_or(topts, sym("timeout-ms"), "");
  if ((!topts.has(sym("timeout-ms")))) {
    return dflt;
  } else if (((al_len(s) === 0n) || (al_len(s) > 9n))) {
    return -1n;
  } else {
    return gc.parseDigits(s, 0n, al_len(s), 0n);
  }
}

/**
 * Bind port and run a TLS 1.3 ALPN h2 server over a dispatch source: the options are parsed once and
 * one accept loop hands every socket to its own handshake actor. nil on invalid options or bind failure.
 */
// local
/** @param {bigint} port @param {AcrGrpc__GsDisp} disp @param {ReadonlyMap<string, boolean>} paths @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} topts @param {AcrGrpc__GrpcServerOpts} opts @caps (!io !fs-ro !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__gsStartTls(port, disp, paths, certDer, key, topts, opts) {
  const o = acr_grpc__gsNormOpts(opts);
  const tmo = acr_grpc__gsHsMs(topts, acr_grpc__grpcserveroptsHandshakeMs(o));
  const cfg = (
    (al_truthy(acr_grpc__tlsOptsOk(key, certDer, topts)) && (tmo > 0n))
      ? (() => {
        const r = xaTry(
          (() => {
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
      const mgr = acr_grpc__gsSpawnMgr(disp, paths, o, 1n);
      spawn(
        (() => {
          monitor(mgr);
          return acr_grpc__gsTlsAcceptLoop(lfd, cfg, tmo, mgr, new Map());
        }),
        null
      );
      return acr_grpc__makeGrpcserver(lfd, tail(lr), mgr);
    }
  }
}

/**
 * Start a TLS 1.3 ALPN h2 gRPC server dispatching through a statically effect-checked thunk: cert-der
 * and key (32-byte Ed25519 seed or P-256 scalar per 'key-kind) plus acr-tls-accept-opts options
 * ('cipher-pref, 'client-ca-pem, 'require-client-cert for mTLS, 'timeout-ms); ALPN is always "h2".
 */
/** @param {bigint} port @param {AcrGrpc__GsDispatchOf} dispatch @param {ReadonlyMap<string, boolean>} paths @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} topts @param {AcrGrpc__GrpcServerOpts} opts @caps (!io !fs-ro !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__grpcServerStartDispatchTlsOpts(port, dispatch, paths, certDer, key, topts, opts) {
  return acr_grpc__gsStartTls(port, acr_grpc__makeGsdisp(dispatch, acr_grpc__grpcNewRoutes(), null), paths, certDer, key, topts, opts);
}

/** Start a TLS 1.3 ALPN h2 gRPC server from a route table, with explicit bounds. */
/** @param {bigint} port @param {AcrGrpc__GrpcRoutesOf} routes @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} topts @param {AcrGrpc__GrpcServerOpts} opts @caps (!io !fs-ro !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__grpcServerStartTlsOpts(port, routes, certDer, key, topts, opts) {
  return acr_grpc__gsStartTls(port, acr_grpc__makeGsdisp(acr_grpc__gsNoDispatch, routes, true), acr_grpc__routePaths(routes), certDer, key, topts, opts);
}

/** Start a TLS 1.3 ALPN h2 gRPC server with default bounds. */
/** @param {bigint} port @param {AcrGrpc__GrpcRoutesOf} routes @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} topts @caps (!io !fs-ro !actors !e !try) @returns {(AcrGrpc__GrpcServer | null)} */
function acr_grpc__grpcServerStartTls(port, routes, certDer, key, topts) {
  return acr_grpc__grpcServerStartTlsOpts(port, routes, certDer, key, topts, acr_grpc__grpcDefaultServerOpts());
}

/** Bound port of a running server. */
/** @param {AcrGrpc__GrpcServer} srv @returns {bigint} */
function acr_grpc__grpcServerPort(srv) {
  return acr_grpc__grpcserverPort(srv);
}

/**
 * Stop a server: close the listener, GOAWAY and close every connection, and wait until acceptors and
 * connections are gone; t on a timely shutdown. The caller's mailbox is left exactly as it was.
 */
/** @param {AcrGrpc__GrpcServer} srv @caps (!io !actors) @returns {boolean} */
function acr_grpc__grpcServerStop(srv) {
  const me = self();
  const mgr = acr_grpc__grpcserverMgr(srv);
  net.acrTcpClose(acr_grpc__grpcserverLfd(srv));
  monitor(mgr);
  send(mgr, AcrGrpc__GsMgrStop(me));
  const __xar_msg = recvTimeout(30000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GsMgrStopped")) {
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
/** @returns {bigint} */
function acr_grpc__grpcClientMaxBody() {
  return 16777221n;
}

/** Connect a cleartext h2c gRPC client to host:port; nil on failure. */
/** @param {string} host @param {bigint} port @caps (!io !actors) @returns {(AcrGrpc__GrpcClient | null)} */
function acr_grpc__grpcConnect(host, port) {
  const fd = net.acrTcpConnectOpt(host, port, 10000n);
  if ((fd === null)) {
    return null;
  } else {
    const tr = h2.h2tcptransport(fd);
    const auth = (host + ":" + al_str(port));
    const c = h2.acrH2ConnectTransportOpts(tr, auth, "http", acr_grpc__grpcClientMaxBody());
    if ((c === null)) {
      return null;
    } else {
      return acr_grpc__makeGrpcclient(c, tr, null, auth, 0n, "", "");
    }
  }
}

/**
 * Connect a gRPC client over TLS 1.3 offering only ALPN "h2" (failing closed otherwise); opts are
 * acr-tls-connect-opts options ('ca-pem or 'pin, 'cipher-pref, and the mTLS client identity).
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {ReadonlyMap<string, string>} opts @caps (!io !fs-ro !actors !try) @returns {(AcrGrpc__GrpcClient | null)} */
function acr_grpc__grpcConnectTls(host, port, sni, opts) {
  const link = acr_grpc__grpcH2ConnectTls(host, port, sni, opts);
  if ((link === null)) {
    return null;
  } else {
    const tr = acr_grpc__grpctlslinkTransport(link);
    const auth = (((al_len(sni) > 0n) ? sni : host) + ":" + al_str(port));
    const c = h2.acrH2ConnectTransportOpts(tr, auth, "https", acr_grpc__grpcClientMaxBody());
    if ((c === null)) {
      return null;
    } else {
      return acr_grpc__makeGrpcclient(
        c,
        tr,
        acr_grpc__grpctlslinkCtl(link),
        auth,
        acr_grpc__grpctlslinkCipher(link),
        acr_grpc__grpctlslinkAlpn(link),
        acr_grpc__grpctlslinkPeerCert(link)
      );
    }
  }
}

/**
 * Request headers for a call: gRPC content-type, te: trailers, optional grpc-timeout, user agent,
 * and validated custom metadata.
 */
// local
/** @param {ReadonlyMap<string, string>} md @param {bigint} timeoutMs @returns {ReadonlyMap<string, string>} */
function acr_grpc__callHeaders(md, timeoutMs) {
  const base = new Map([
    ["content-type", "application/grpc"],
    ["te", "trailers"],
    ["user-agent", "alien-grpc/1.0"]
  ]);
  const b1 = ((timeoutMs > 0n) ? mapPut(base, "grpc-timeout", acr_grpc__grpcFormatTimeout(timeoutMs)) : base);
  return gc.pairsToMap(gc.mdToWire(md, mapKeys(md), null), b1);
}

/** Parse a grpc-status value: a decimal code, or -1 when malformed. */
// local
/** @param {string} s @returns {bigint} */
function acr_grpc__parseStatus(s) {
  if (((al_len(s) === 0n) || (al_len(s) > 2n))) {
    return -1n;
  } else {
    const v = gc.parseDigits(s, 0n, al_len(s), 0n);
    if ((v > 16n)) {
      return -1n;
    } else {
      return v;
    }
  }
}

/** Build a failed response for paths that have neither messages nor response metadata. */
// macro
function acr_grpc__grpcStreamError(code, detail) {
  return [sym("make-grpcstreamresponse"), code, detail, null, [sym("map")], [sym("map")]];
}

/**
 * Interpret gRPC status and message framing. A valid terminal status takes precedence over HTTP
 * fallback. H2Ok does not distinguish empty END_STREAM DATA from END_STREAM on initial headers.
 */
// local
/** @param {h2.H2result} res @returns {AcrGrpc__GrpcStreamResponse} */
function acr_grpc__interpret(res) {
  const __xar_m = res;
  if (false) {
    const headers = gc.mdDecode(hdrs);
    const trailers = gc.mdDecode(trl);
    const src = (((al_len(trl) === 0n) && (al_len(body) === 0n)) ? hdrs : trl);
    const code = acr_grpc__parseStatus(al_map_get_or(src, "grpc-status", ""));
    const msg = acr_grpc__grpcPctDecode(al_map_get_or(src, "grpc-message", ""));
    if (((!(status === 200n)) && ((code < 0n) || (code === 0n)))) {
      return acr_grpc__makeGrpcstreamresponse(
        acr_grpc__grpcHttpStatusToCode(status),
        ("HTTP status " + al_str(status)),
        null,
        headers,
        trailers
      );
    } else if (((!(al_truthy(gc.grpcContentTypeP(al_map_get_or(hdrs, "content-type", ""))))) &&
      ((code < 0n) || (code === 0n)))) {
      return acr_grpc__makeGrpcstreamresponse(2n, "invalid response content-type", null, headers, trailers);
    } else if ((code < 0n)) {
      return acr_grpc__makeGrpcstreamresponse(13n, "missing or malformed grpc-status", null, headers, trailers);
    } else {
      const __xar_m_2 = pb.grpcDecodeStream(body);
      if (false) {
        return acr_grpc__makeGrpcstreamresponse(
          13n,
          ("malformed grpc response frame: " + e),
          null,
          headers,
          trailers
        );
      }
      if (false) {
        if (al_truthy(acr_grpc__framesCompressed(frames))) {
          return acr_grpc__makeGrpcstreamresponse(
            13n,
            "compressed message without grpc-encoding",
            null,
            headers,
            trailers
          );
        } else {
          return acr_grpc__makeGrpcstreamresponse(
            code,
            msg,
            acr_grpc__framePayloads(frames, null),
            headers,
            trailers
          );
        }
      }
      return null;
    }
  }
  if (false) {
    return acr_grpc__grpcStreamError(((code === 8n) ? 1n : ((code === 7n) ? 14n : 13n)), ("stream reset (HTTP/2 error " + al_str(code) + ")"));
  }
  if (false) {
    return acr_grpc__grpcStreamError(14n, ("connection GOAWAY (HTTP/2 error " + al_str(code) + ")"));
  }
  if (false) {
    if (al_equal(detail, "request timeout")) {
      return acr_grpc__grpcStreamError(4n, "deadline exceeded");
    } else {
      return acr_grpc__grpcStreamError(14n, detail);
    }
  }
  return null;
}

/** True when any decoded frame sets the compressed flag. */
// local
/** @param {readonly pb.Grpcframe[]} fs @returns {boolean} */
function acr_grpc__framesCompressed(fs) {
  if ((fs === null)) {
    return null;
  } else if (al_truthy(pb.grpcframeCompressed(head(fs)))) {
    return true;
  } else {
    return acr_grpc__framesCompressed(tail(fs));
  }
}

/** Payloads of decoded frames in order. */
// local
/** @param {readonly pb.Grpcframe[]} fs @param {readonly string[]} acc @returns {readonly string[]} */
function acr_grpc__framePayloads(fs, acc) {
  if ((fs === null)) {
    return reverse(acc);
  } else {
    return acr_grpc__framePayloads(tail(fs), cons(pb.grpcframePayload(head(fs)), acc));
  }
}

/** One-shot replies isolate late admission, completion and reset messages from the next call. */
/** @typedef {{ tag: "AcrGrpc__GrpcCallDone", from: Pid<AcrGrpc__GrpcCallReply>, res: h2.H2result }} AcrGrpc__GrpcCallReply */
/** @param {Pid<AcrGrpc__GrpcCallReply>} from @param {h2.H2result} res @returns {AcrGrpc__GrpcCallReply} */
function AcrGrpc__GrpcCallDone(from, res) { return { tag: "AcrGrpc__GrpcCallDone", from, res }; }

/**
 * Use only the time left after H2 admission; every wait here ends by the deadline and a timed-out request
 * is cancelled at once, so the proxy exits right after the deadline and its exit is always collectable.
 */
// local
/** @param {h2.H2client} client @param {string} path @param {string} body @param {ReadonlyMap<string, string>} md @param {boolean} timeoutP @param {bigint} until @caps (!io !actors) @returns {h2.H2result} */
function acr_grpc__callH2(client, path, body, md, timeoutP, until) {
  const left = gc.msUntil(until, net.acrMonotonicNs());
  if ((left === 0n)) {
    return h2.h2err("request timeout");
  } else {
    const handle = h2.acrH2RequestAsyncWithin(
      client,
      "POST",
      path,
      acr_grpc__callHeaders(md, (al_truthy(timeoutP) ? left : 0n)),
      body,
      left
    );
    const remaining = gc.msUntil(until, net.acrMonotonicNs());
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
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_grpc__pathOkLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return (al_bool((c >= 33n)) && al_bool((c <= 126n)));
  })())) {
    return acr_grpc__pathOkLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** True for a non-empty HTTP/2 :path beginning with '/' and holding only visible ASCII bytes. */
// local
/** @param {string} path @returns {boolean} */
function acr_grpc__grpcPathOk(path) {
  return (
    (al_len(path) > 0n)
      ? ((al_at(path, 0n) === 47n) ? acr_grpc__pathOkLoop(path, 0n, al_len(path)) : null)
      : null
  );
}

/**
 * Upper bound on how long a call waits for its proxy's down notice after the reply or the deadline; the
 * proxy exits right after replying, so this is reached only when the scheduler cannot run it for that long.
 */
// local
/** @returns {bigint} */
function acr_grpc__callReapMs() {
  return 2000n;
}

/** Consume the down notice of a proxy that is exiting, so no monitor message outlives the call. */
// local
/** @param {Pid<AcrGrpc__GrpcCallReply>} proxy @caps !actors @returns {boolean} */
function acr_grpc__callReap(proxy) {
  const __xar_msg = recvTimeout(acr_grpc__callReapMs()); // recv-match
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
/** @param {Pid<AcrGrpc__GrpcCallReply>} proxy @caps !actors @returns {h2.H2result} */
function acr_grpc__callWindDown(proxy) {
  const __xar_msg = recvTimeout(acr_grpc__callReapMs()); // recv-match
  if (__xar_msg === null) {
    return h2.h2err("request timeout");
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GrpcCallDone")) {
      const from = __xar_m.from;
      const r = __xar_m.res;
      if (al_equal(from, proxy)) {
        acr_grpc__callReap(proxy);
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
 * Wait for the proxy's reply until the deadline, consuming its down notice on every path. A normal exit with
 * no reply means the proxy saw the deadline first, so that is DEADLINE_EXCEEDED rather than a failure.
 */
// local
/** @param {Pid<AcrGrpc__GrpcCallReply>} proxy @param {bigint} until @caps (!io !actors) @returns {h2.H2result} */
function acr_grpc__callAwait(proxy, until) {
  const __xar_msg = recvTimeout(gc.msUntil(until, net.acrMonotonicNs())); // recv-match
  if (__xar_msg === null) {
    return acr_grpc__callWindDown(proxy);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpc__GrpcCallDone")) {
      const from = __xar_m.from;
      const r = __xar_m.res;
      if (al_equal(from, proxy)) {
        acr_grpc__callReap(proxy);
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
 * reply and down notice are both consumed.
 */
/** @param {AcrGrpc__GrpcClient} c @param {string} path @param {string} body @param {ReadonlyMap<string, string>} md @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrGrpc__GrpcStreamResponse} */
function acr_grpc__grpcCallRaw(c, path, body, md, timeoutMs) {
  if ((!al_truthy(acr_grpc__grpcPathOk(path)))) {
    return acr_grpc__grpcStreamError(3n, "invalid grpc request path");
  } else {
    const wait = ((timeoutMs > 0n) ? gc.imin(timeoutMs, 86400000n) : 3600000n);
    const until = al_wrap((net.acrMonotonicNs() + al_wrap((wait * 1000000n))));
    const me = self();
    const proxy = spawn(
      (() => {
        const r = acr_grpc__callH2(acr_grpc__grpcclientH2(c), path, body, md, al_bool((timeoutMs > 0n)), until);
        if ((gc.msUntil(until, net.acrMonotonicNs()) > 0n)) {
          send(me, AcrGrpc__GrpcCallDone(self(), r));
        }
        return sym("done");
      }),
      null
    );
    monitor(proxy);
    return acr_grpc__interpret(acr_grpc__callAwait(proxy, until));
  }
}

/** Perform a server-streaming call returning every response message. */
/** @param {AcrGrpc__GrpcClient} c @param {string} service @param {string} method @param {string} req @param {ReadonlyMap<string, string>} md @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrGrpc__GrpcStreamResponse} */
function acr_grpc__grpcCallStream(c, service, method, req, md, timeoutMs) {
  const __xar_m = pb.grpcEncodeFrame(null, req);
  if (false) {
    return acr_grpc__grpcStreamError(8n, e);
  }
  if (false) {
    return acr_grpc__grpcCallRaw(c, ("/" + service + "/" + method), wire, md, timeoutMs);
  }
  return null;
}

/** Perform a unary call: a successful response must carry exactly one message. */
/** @param {AcrGrpc__GrpcClient} c @param {string} service @param {string} method @param {string} req @param {ReadonlyMap<string, string>} md @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrGrpc__GrpcResponse} */
function acr_grpc__grpcCall(c, service, method, req, md, timeoutMs) {
  const r = acr_grpc__grpcCallStream(c, service, method, req, md, timeoutMs);
  const msgs = acr_grpc__grpcstreamresponseMessages(r);
  const hs = acr_grpc__grpcstreamresponseHeaders(r);
  const ts = acr_grpc__grpcstreamresponseTrailers(r);
  if ((!(acr_grpc__grpcstreamresponseStatus(r) === 0n))) {
    return acr_grpc__makeGrpcresponse(
      acr_grpc__grpcstreamresponseStatus(r),
      acr_grpc__grpcstreamresponseMessage(r),
      "",
      hs,
      ts
    );
  } else if ((!(al_len(msgs) === 1n))) {
    return acr_grpc__makeGrpcresponse(
      13n,
      ("unary response must carry exactly one message, got " + al_str(al_len(msgs))),
      "",
      hs,
      ts
    );
  } else {
    return acr_grpc__makeGrpcresponse(0n, acr_grpc__grpcstreamresponseMessage(r), head(msgs), hs, ts);
  }
}

/** Rotate the client's TLS sending keys (asking the server to rotate too when request-peer); nil on h2c. */
/** @param {AcrGrpc__GrpcClient} c @param {boolean} requestPeer @caps !actors @returns {boolean} */
function acr_grpc__grpcRekey(c, requestPeer) {
  const ctl = acr_grpc__grpcclientCtl(c);
  if ((ctl === null)) {
    return null;
  } else {
    return acr_grpc__grpcH2TlsRekey(ctl, requestPeer);
  }
}

/** Close a client, returning nil unless the transport has actually closed within the close budget. */
/** @param {AcrGrpc__GrpcClient} c @caps (!io !actors) @returns {boolean} */
function acr_grpc__grpcClose(c) {
  const __xar_m = acr_grpc__grpcclientTransport(c);
  if (false) {
    return h2.acrH2Close(acr_grpc__grpcclientH2(c));
  }
  if (false) {
    const until = gt.tlsUntil(5000n);
    monitor(writer);
    const ok = h2.acrH2Close(acr_grpc__grpcclientH2(c));
    const __xar_msg = recvTimeout(gt.tlsLeft(until)); // recv-match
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

