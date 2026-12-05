// [Alien pure view (ts) | 225 fns, 41 structs | 95 effectful]
// effects: spawn=12
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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

export namespace acr_h2 {
  // export: h2transport, h2tcptransport, h2actortransport, h2transportcmd, h2trread, h2trwrite, h2trclose, h2transportreply, h2trreadres, h2trwriteres, h2trcloseres, h2frame, h2framedecoderes, h2frameok, h2frameneedmore, h2frameerr, hpackintres, hpackintok, hpackinterr, hpackctx, hpackdecoderes, hpackok, hpackerr, h2val, h2vint, h2vstr, h2vhdrs, h2reqmap, h2respmap, h2result, h2ok, h2streamreset, h2goawayerr, h2err, h2client, h2streamhandle, h2server, make-h2frame, h2frame-ftype, h2frame-flags, h2frame-stream-id, h2frame-payload, h2streamhandle-stream-id, hpackctx-entries, hpackctx-size, hpackctx-max-size, acr-h2-preface, acr-h2-encode-frame, acr-h2-decode-frame, acr-h2-frame-settings, acr-h2-frame-settings-ack, acr-h2-frame-ping, acr-h2-frame-goaway, acr-h2-frame-rst-stream, acr-h2-frame-window-update, acr-h2-hpack-int-encode, acr-h2-hpack-int-decode, acr-h2-huffman-encode, acr-h2-huffman-decode, acr-h2-hpack-new, acr-h2-hpack-set-max-size, acr-h2-hpack-set-proto-max, acr-h2-hpack-encode, acr-h2-hpack-decode, acr-h2-tcp-transport, acr-h2-make-transport, acr-h2-response, acr-h2-req-method, acr-h2-req-path, acr-h2-req-scheme, acr-h2-req-authority, acr-h2-req-headers, acr-h2-req-body, acr-h2-req-trailers, acr-h2-default-max-body, acr-h2-max-header-list, acr-h2-max-conn-buffer, acr-h2-max-pending-ctl, acr-h2-max-ctl-frames, acr-h2-reader-window, acr-h2-resp-status, acr-h2-resp-headers, acr-h2-resp-body, acr-h2-serve-transport, acr-h2-serve-transport-opts, acr-h2-start, acr-h2-start-opts, acr-h2-serve, acr-h2-port, acr-h2-stop, acr-h2-connect-transport, acr-h2-connect-transport-opts, acr-h2-connect, acr-h2-connect-opts, acr-h2-request, acr-h2-request-timeout, acr-h2-request-async, acr-h2-await, acr-h2-reset-stream, acr-h2-ping, acr-h2-close

  /** Commands accepted by a pluggable custom transport actor (e.g. TLS 1.3 ALPN h2). */
  export type H2TransportCmd = { tag: "H2TrRead"; replyTo: Pid<H2TransportReply>; maxBytes: bigint; timeoutMs: bigint } | { tag: "H2TrWrite"; replyTo: Pid<H2TransportReply>; data: string; timeoutMs: bigint } | { tag: "H2TrClose"; replyTo: Pid<H2TransportReply> };
  export function H2TrRead(replyTo: Pid<H2TransportReply>, maxBytes: bigint, timeoutMs: bigint): H2TransportCmd { return { tag: "H2TrRead", replyTo, maxBytes, timeoutMs }; }
  export function H2TrWrite(replyTo: Pid<H2TransportReply>, data: string, timeoutMs: bigint): H2TransportCmd { return { tag: "H2TrWrite", replyTo, data, timeoutMs }; }
  export function H2TrClose(replyTo: Pid<H2TransportReply>): H2TransportCmd { return { tag: "H2TrClose", replyTo }; }

  /** Replies from a pluggable custom transport actor. */
  export type H2TransportReply = { tag: "H2TrReadRes"; from: Pid<H2TransportCmd>; data: string | null } | { tag: "H2TrWriteRes"; from: Pid<H2TransportCmd>; wrote: bigint | null } | { tag: "H2TrCloseRes"; from: Pid<H2TransportCmd>; ok: boolean };
  export function H2TrReadRes(from: Pid<H2TransportCmd>, data: string | null): H2TransportReply { return { tag: "H2TrReadRes", from, data }; }
  export function H2TrWriteRes(from: Pid<H2TransportCmd>, wrote: bigint | null): H2TransportReply { return { tag: "H2TrWriteRes", from, wrote }; }
  export function H2TrCloseRes(from: Pid<H2TransportCmd>, ok: boolean): H2TransportReply { return { tag: "H2TrCloseRes", from, ok }; }

  /** Pluggable byte-stream transport (cleartext TCP h2c or full-duplex actor-backed TLS 1.3 ALPN h2). */
  export type H2Transport = { tag: "H2TcpTransport"; fd: bigint } | { tag: "H2ActorTransport"; reader: Pid<H2TransportCmd>; writer: Pid<H2TransportCmd> };
  export function H2TcpTransport(fd: bigint): H2Transport { return { tag: "H2TcpTransport", fd }; }
  export function H2ActorTransport(reader: Pid<H2TransportCmd>, writer: Pid<H2TransportCmd>): H2Transport { return { tag: "H2ActorTransport", reader, writer }; }

  /** Decoded RFC 9113 HTTP/2 frame header and payload bytes. */
  export interface H2Frame {
    readonly ftype: bigint;
    readonly flags: bigint;
    readonly streamId: bigint;
    readonly payload: string;
  }

  /** Result of decoding and validating one RFC 9113 frame from a byte buffer. */
  export type H2FrameDecodeRes = { tag: "H2FrameOk"; frame: H2Frame; rest: string } | { tag: "H2FrameNeedMore" } | { tag: "H2FrameErr"; code: bigint; detail: string };
  export function H2FrameOk(frame: H2Frame, rest: string): H2FrameDecodeRes { return { tag: "H2FrameOk", frame, rest }; }
  export function H2FrameNeedMore(): H2FrameDecodeRes { return { tag: "H2FrameNeedMore" }; }
  export function H2FrameErr(code: bigint, detail: string): H2FrameDecodeRes { return { tag: "H2FrameErr", code, detail }; }

  /** Result of decoding an HPACK prefix-coded integer (value and next byte offset). */
  export type HpackIntRes = { tag: "HpackIntOk"; val: bigint; nextPos: bigint } | { tag: "HpackIntErr"; detail: string };
  export function HpackIntOk(val: bigint, nextPos: bigint): HpackIntRes { return { tag: "HpackIntOk", val, nextPos }; }
  export function HpackIntErr(detail: string): HpackIntRes { return { tag: "HpackIntErr", detail }; }

  /** Result of decoding an HPACK string literal (value and next byte offset). */
  export type HpackStrRes = { tag: "HpackStrOk"; val: string; nextPos: bigint } | { tag: "HpackStrErr"; detail: string };
  export function HpackStrOk(val: string, nextPos: bigint): HpackStrRes { return { tag: "HpackStrOk", val, nextPos }; }
  export function HpackStrErr(detail: string): HpackStrRes { return { tag: "HpackStrErr", detail }; }

  /** RFC 7541 HPACK dynamic table state (newest entry at head of entries list) with cached Huffman table. */
  export interface HpackCtx {
    readonly entries: readonly [string, string][];
    readonly size: bigint;
    readonly maxSize: bigint;
    readonly protoMaxSize: bigint;
    readonly huff: H2HuffTable;
    readonly pendingUpd: bigint;
  }

  /** Result of decoding an HPACK header block. */
  export type HpackDecodeRes = { tag: "HpackOk"; headers: readonly [string, string][]; ctx: HpackCtx } | { tag: "HpackErr"; detail: string };
  export function HpackOk(headers: readonly [string, string][], ctx: HpackCtx): HpackDecodeRes { return { tag: "HpackOk", headers, ctx }; }
  export function HpackErr(detail: string): HpackDecodeRes { return { tag: "HpackErr", detail }; }

  /** Tagged union of values stored in HTTP/2 request and response maps. */
  export type H2Val = { tag: "H2VInt"; v: bigint } | { tag: "H2VStr"; v: string } | { tag: "H2VHdrs"; v: ReadonlyMap<string, string> };
  export function H2VInt(v: bigint): H2Val { return { tag: "H2VInt", v }; }
  export function H2VStr(v: string): H2Val { return { tag: "H2VStr", v }; }
  export function H2VHdrs(v: ReadonlyMap<string, string>): H2Val { return { tag: "H2VHdrs", v }; }

  /** HTTP/2 request map containing :method, :path, :scheme, :authority, :headers, :trailers, :body. */
  export type H2ReqMap = ReadonlyMap<string, H2Val>;

  /** HTTP/2 response map containing :status, :headers, :body. */
  export type H2RespMap = ReadonlyMap<string, H2Val>;

  /** Outcome of an HTTP/2 client request; trailers are kept apart from the initial response headers. */
  export type H2Result = { tag: "H2Ok"; status: bigint; headers: ReadonlyMap<string, string>; body: string; streamId: bigint; trailers: ReadonlyMap<string, string> } | { tag: "H2StreamReset"; streamId: bigint; errCode: bigint } | { tag: "H2GoAwayErr"; lastStreamId: bigint; errCode: bigint; debug: string } | { tag: "H2Err"; detail: string };
  export function H2Ok(status: bigint, headers: ReadonlyMap<string, string>, body: string, streamId: bigint, trailers: ReadonlyMap<string, string>): H2Result { return { tag: "H2Ok", status, headers, body, streamId, trailers }; }
  export function H2StreamReset(streamId: bigint, errCode: bigint): H2Result { return { tag: "H2StreamReset", streamId, errCode }; }
  export function H2GoAwayErr(lastStreamId: bigint, errCode: bigint, debug: string): H2Result { return { tag: "H2GoAwayErr", lastStreamId, errCode, debug }; }
  export function H2Err(detail: string): H2Result { return { tag: "H2Err", detail }; }

  /** Pending outbound DATA buffer for one stream awaiting connection or stream flow-control window. */
  export interface H2PendingData {
    readonly sid: bigint;
    readonly data: string;
    readonly off: bigint;
    readonly endStream: boolean;
  }

  /** Commands accepted by a connection's dedicated writer actor. */
  export type H2WriterCmd = { tag: "H2WSendRaw"; wire: string } | { tag: "H2WSendCtl"; wire: string } | { tag: "H2WOpenStream"; sid: bigint } | { tag: "H2WSendReq"; sid: bigint; method: string; path: string; scheme: string; authority: string; headers: ReadonlyMap<string, string>; body: string } | { tag: "H2WSendResp"; sid: bigint; status: bigint; headers: ReadonlyMap<string, string>; body: string } | { tag: "H2WWindowUpdate"; sid: bigint; inc: bigint } | { tag: "H2WPeerSettings"; maxFrame: bigint; initWin: bigint; hdrTbl: bigint } | { tag: "H2WCancelStream"; sid: bigint } | { tag: "H2WCancelAndReset"; sid: bigint; errCode: bigint } | { tag: "H2WResetIfOpen"; sid: bigint; errCode: bigint } | { tag: "H2WGoAway"; lastSid: bigint; errCode: bigint; debug: string } | { tag: "H2WGoAwayAndClose"; lastSid: bigint; errCode: bigint; debug: string; replyTo: Pid<H2WriterAck> | null } | { tag: "H2WStop"; replyTo: Pid<H2WriterAck> | null };
  export function H2WSendRaw(wire: string): H2WriterCmd { return { tag: "H2WSendRaw", wire }; }
  export function H2WSendCtl(wire: string): H2WriterCmd { return { tag: "H2WSendCtl", wire }; }
  export function H2WOpenStream(sid: bigint): H2WriterCmd { return { tag: "H2WOpenStream", sid }; }
  export function H2WSendReq(sid: bigint, method: string, path: string, scheme: string, authority: string, headers: ReadonlyMap<string, string>, body: string): H2WriterCmd { return { tag: "H2WSendReq", sid, method, path, scheme, authority, headers, body }; }
  export function H2WSendResp(sid: bigint, status: bigint, headers: ReadonlyMap<string, string>, body: string): H2WriterCmd { return { tag: "H2WSendResp", sid, status, headers, body }; }
  export function H2WWindowUpdate(sid: bigint, inc: bigint): H2WriterCmd { return { tag: "H2WWindowUpdate", sid, inc }; }
  export function H2WPeerSettings(maxFrame: bigint, initWin: bigint, hdrTbl: bigint): H2WriterCmd { return { tag: "H2WPeerSettings", maxFrame, initWin, hdrTbl }; }
  export function H2WCancelStream(sid: bigint): H2WriterCmd { return { tag: "H2WCancelStream", sid }; }
  export function H2WCancelAndReset(sid: bigint, errCode: bigint): H2WriterCmd { return { tag: "H2WCancelAndReset", sid, errCode }; }
  export function H2WResetIfOpen(sid: bigint, errCode: bigint): H2WriterCmd { return { tag: "H2WResetIfOpen", sid, errCode }; }
  export function H2WGoAway(lastSid: bigint, errCode: bigint, debug: string): H2WriterCmd { return { tag: "H2WGoAway", lastSid, errCode, debug }; }
  export function H2WGoAwayAndClose(lastSid: bigint, errCode: bigint, debug: string, replyTo: Pid<H2WriterAck> | null): H2WriterCmd { return { tag: "H2WGoAwayAndClose", lastSid, errCode, debug, replyTo }; }
  export function H2WStop(replyTo: Pid<H2WriterAck> | null): H2WriterCmd { return { tag: "H2WStop", replyTo }; }

  /** Synchronous completion acknowledgement from the writer actor on shutdown. */
  export type H2WriterAck = { tag: "H2WDone"; from: Pid<H2WriterCmd> };
  export function H2WDone(from: Pid<H2WriterCmd>): H2WriterAck { return { tag: "H2WDone", from }; }

  /** Replies sent from the client coordinator actor to callers. */
  export type H2ClientReply = { tag: "H2StreamStarted"; from: Pid<H2ClientCmd>; sid: bigint } | { tag: "H2StreamDone"; from: Pid<H2ClientCmd>; sid: bigint; res: H2Result } | { tag: "H2PingStarted"; from: Pid<H2ClientCmd>; token: bigint } | { tag: "H2PingAns"; from: Pid<H2ClientCmd>; token: bigint; opaque: string | null } | { tag: "H2ResetAns"; from: Pid<H2ClientCmd>; ok: boolean } | { tag: "H2CloseAns"; from: Pid<H2ClientCmd>; ok: boolean };
  export function H2StreamStarted(from: Pid<H2ClientCmd>, sid: bigint): H2ClientReply { return { tag: "H2StreamStarted", from, sid }; }
  export function H2StreamDone(from: Pid<H2ClientCmd>, sid: bigint, res: H2Result): H2ClientReply { return { tag: "H2StreamDone", from, sid, res }; }
  export function H2PingStarted(from: Pid<H2ClientCmd>, token: bigint): H2ClientReply { return { tag: "H2PingStarted", from, token }; }
  export function H2PingAns(from: Pid<H2ClientCmd>, token: bigint, opaque: string | null): H2ClientReply { return { tag: "H2PingAns", from, token, opaque }; }
  export function H2ResetAns(from: Pid<H2ClientCmd>, ok: boolean): H2ClientReply { return { tag: "H2ResetAns", from, ok }; }
  export function H2CloseAns(from: Pid<H2ClientCmd>, ok: boolean): H2ClientReply { return { tag: "H2CloseAns", from, ok }; }

  /** Commands, writer events, and incoming frame events handled by the client coordinator actor. */
  export type H2ClientCmd = { tag: "H2CliReq"; replyTo: Pid<H2ClientReply>; method: string; path: string; headers: ReadonlyMap<string, string>; body: string } | { tag: "H2CliPing"; replyTo: Pid<H2ClientReply>; opaque8: string } | { tag: "H2CliPingCancel"; token: bigint } | { tag: "H2CliReset"; replyTo: Pid<H2ClientReply>; sid: bigint; errCode: bigint } | { tag: "H2CliCancel"; sid: bigint } | { tag: "H2CliClose"; replyTo: Pid<H2ClientReply> } | { tag: "H2CliWriterEv"; sid: bigint; kind: bigint } | { tag: "H2CliCtlAck" } | { tag: "H2CliInFrame"; frame: H2Frame } | { tag: "H2CliInErr"; code: bigint; detail: string } | { tag: "H2CliInEof" };
  export function H2CliReq(replyTo: Pid<H2ClientReply>, method: string, path: string, headers: ReadonlyMap<string, string>, body: string): H2ClientCmd { return { tag: "H2CliReq", replyTo, method, path, headers, body }; }
  export function H2CliPing(replyTo: Pid<H2ClientReply>, opaque8: string): H2ClientCmd { return { tag: "H2CliPing", replyTo, opaque8 }; }
  export function H2CliPingCancel(token: bigint): H2ClientCmd { return { tag: "H2CliPingCancel", token }; }
  export function H2CliReset(replyTo: Pid<H2ClientReply>, sid: bigint, errCode: bigint): H2ClientCmd { return { tag: "H2CliReset", replyTo, sid, errCode }; }
  export function H2CliCancel(sid: bigint): H2ClientCmd { return { tag: "H2CliCancel", sid }; }
  export function H2CliClose(replyTo: Pid<H2ClientReply>): H2ClientCmd { return { tag: "H2CliClose", replyTo }; }
  export function H2CliWriterEv(sid: bigint, kind: bigint): H2ClientCmd { return { tag: "H2CliWriterEv", sid, kind }; }
  export function H2CliCtlAck(): H2ClientCmd { return { tag: "H2CliCtlAck" }; }
  export function H2CliInFrame(frame: H2Frame): H2ClientCmd { return { tag: "H2CliInFrame", frame }; }
  export function H2CliInErr(code: bigint, detail: string): H2ClientCmd { return { tag: "H2CliInErr", code, detail }; }
  export function H2CliInEof(): H2ClientCmd { return { tag: "H2CliInEof" }; }

  /** Per-stream client receive assembly state (clen is -1 when no content-length was received). */
  export interface H2CliStream {
    readonly replyTo: Pid<H2ClientReply>;
    readonly method: string;
    readonly status: bigint;
    readonly headers: ReadonlyMap<string, string>;
    readonly bodyChunks: readonly string[];
    readonly recvBytes: bigint;
    readonly clen: bigint;
    readonly recvWin: bigint;
    readonly recvConsumed: bigint;
    readonly headersDone: boolean;
  }

  /** A client request with an assigned stream ID waiting for a peer MAX_CONCURRENT_STREAMS slot. */
  export interface H2CliQueued {
    readonly sid: bigint;
    readonly replyTo: Pid<H2ClientReply>;
    readonly method: string;
    readonly path: string;
    readonly headers: ReadonlyMap<string, string>;
    readonly body: string;
  }

  /** Outstanding client PING keyed by opaque payload; a nil reply-to marks a timed-out (stale) waiter. */
  export interface H2PingWait {
    readonly token: bigint;
    readonly replyTo: Pid<H2ClientReply> | null;
  }

  /**
   * Complete client coordinator state threaded through its actor loop; ctl-pending counts control
   * replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames received,
   * and rd-consumed counts frames awaiting a reader credit refill.
   */
  export interface H2CliState {
    readonly writer: Pid<H2WriterCmd>;
    readonly reader: Pid<H2ReaderMsg>;
    readonly authority: string;
    readonly scheme: string;
    readonly nextSid: bigint;
    readonly lastSent: bigint;
    readonly hpack: HpackCtx;
    readonly streams: ReadonlyMap<bigint, H2CliStream>;
    readonly queue: readonly H2CliQueued[];
    readonly pings: ReadonlyMap<string, H2PingWait>;
    readonly pingSeq: bigint;
    readonly contSid: bigint;
    readonly contChunks: readonly string[];
    readonly contEs: boolean;
    readonly connWin: bigint;
    readonly connConsumed: bigint;
    readonly peerInitWin: bigint;
    readonly peerMaxFrame: bigint;
    readonly peerHdrTbl: bigint;
    readonly peerMaxStreams: bigint;
    readonly gotSettings: boolean;
    readonly goawayRecvd: boolean;
    readonly maxBody: bigint;
    readonly ctlPending: bigint;
    readonly ctlRecv: bigint;
    readonly rdConsumed: bigint;
  }

  /** Handle to a multiplexed HTTP/2 client connection. */
  export interface H2Client {
    readonly coord: Pid<H2ClientCmd>;
    readonly authority: string;
    readonly scheme: string;
  }

  /** Handle to an in-flight asynchronous HTTP/2 client stream. */
  export interface H2StreamHandle {
    readonly streamId: bigint;
    readonly coord: Pid<H2ClientCmd>;
  }

  /** Per-stream server receive assembly state (clen is -1 when no content-length was received). */
  export interface H2SrvStream {
    readonly method: string;
    readonly path: string;
    readonly scheme: string;
    readonly authority: string;
    readonly headers: ReadonlyMap<string, string>;
    readonly bodyChunks: readonly string[];
    readonly recvBytes: bigint;
    readonly clen: bigint;
    readonly recvWin: bigint;
    readonly recvConsumed: bigint;
  }

  /** Incoming frame events, writer/handler lifecycle events, and control signals for a server connection. */
  export type H2SrvCoordMsg = { tag: "H2SrvInFrame"; frame: H2Frame } | { tag: "H2SrvInErr"; code: bigint; detail: string } | { tag: "H2SrvInEof" } | { tag: "H2SrvWriterEv"; sid: bigint; kind: bigint } | { tag: "H2SrvCtlAck" } | { tag: "H2SrvHandlerDone"; sid: bigint } | { tag: "H2SrvStopConn" };
  export function H2SrvInFrame(frame: H2Frame): H2SrvCoordMsg { return { tag: "H2SrvInFrame", frame }; }
  export function H2SrvInErr(code: bigint, detail: string): H2SrvCoordMsg { return { tag: "H2SrvInErr", code, detail }; }
  export function H2SrvInEof(): H2SrvCoordMsg { return { tag: "H2SrvInEof" }; }
  export function H2SrvWriterEv(sid: bigint, kind: bigint): H2SrvCoordMsg { return { tag: "H2SrvWriterEv", sid, kind }; }
  export function H2SrvCtlAck(): H2SrvCoordMsg { return { tag: "H2SrvCtlAck" }; }
  export function H2SrvHandlerDone(sid: bigint): H2SrvCoordMsg { return { tag: "H2SrvHandlerDone", sid }; }
  export function H2SrvStopConn(): H2SrvCoordMsg { return { tag: "H2SrvStopConn" }; }

  /**
   * Receive credit a coordinator grants its frame reader actor, bounding frames in flight between them
   * so a flood cannot grow the coordinator mailbox without limit.
   */
  export type H2ReaderMsg = { tag: "H2RdCredit"; n: bigint } | { tag: "H2RdStop" };
  export function H2RdCredit(n: bigint): H2ReaderMsg { return { tag: "H2RdCredit", n }; }
  export function H2RdStop(): H2ReaderMsg { return { tag: "H2RdStop" }; }

  /**
   * Complete server connection coordinator state; active maps a stream ID to a bit set
   * (1 = stream open until its response ends or it is reset, 2 = handler still running). buffered is
   * the total request-body bytes held across live streams (bounded by buf-max), ctl-pending counts
   * control replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames
   * received on this connection, and rd-consumed counts frames awaiting a reader credit refill.
   */
  export interface H2SrvState {
    readonly writer: Pid<H2WriterCmd>;
    readonly reader: Pid<H2ReaderMsg>;
    readonly hpack: HpackCtx;
    readonly streams: ReadonlyMap<bigint, H2SrvStream>;
    readonly active: ReadonlyMap<bigint, bigint>;
    readonly contSid: bigint;
    readonly contChunks: readonly string[];
    readonly contEs: boolean;
    readonly connWin: bigint;
    readonly connConsumed: bigint;
    readonly lastSid: bigint;
    readonly peerInitWin: bigint;
    readonly peerMaxFrame: bigint;
    readonly peerHdrTbl: bigint;
    readonly gotSettings: boolean;
    readonly maxBody: bigint;
    readonly maxStreams: bigint;
    readonly buffered: bigint;
    readonly bufMax: bigint;
    readonly ctlPending: bigint;
    readonly ctlRecv: bigint;
    readonly rdConsumed: bigint;
  }

  /** Signal from a handler actor to its watcher that the response was handed to the writer. */
  export type H2HandlerWatchMsg = { tag: "H2HandlerFin" };
  export function H2HandlerFin(): H2HandlerWatchMsg { return { tag: "H2HandlerFin" }; }

  /** Messages handled by the server manager / connection tracker actor. */
  export type H2SrvMgrMsg = { tag: "H2MgrAccept"; cfd: bigint } | { tag: "H2MgrAccepterDone" } | { tag: "H2MgrConnDone"; cpid: Pid<H2SrvCoordMsg> } | { tag: "H2MgrStop"; replyTo: Pid<H2SrvMgrReply> };
  export function H2MgrAccept(cfd: bigint): H2SrvMgrMsg { return { tag: "H2MgrAccept", cfd }; }
  export function H2MgrAccepterDone(): H2SrvMgrMsg { return { tag: "H2MgrAccepterDone" }; }
  export function H2MgrConnDone(cpid: Pid<H2SrvCoordMsg>): H2SrvMgrMsg { return { tag: "H2MgrConnDone", cpid }; }
  export function H2MgrStop(replyTo: Pid<H2SrvMgrReply>): H2SrvMgrMsg { return { tag: "H2MgrStop", replyTo }; }

  /** Reply from the server manager confirming shutdown. */
  export type H2SrvMgrReply = { tag: "H2MgrStopped"; from: Pid<H2SrvMgrMsg> };
  export function H2MgrStopped(from: Pid<H2SrvMgrMsg>): H2SrvMgrReply { return { tag: "H2MgrStopped", from }; }

  /** Running multiplexed HTTP/2 server handle. */
  export interface H2Server {
    readonly lfd: bigint;
    readonly port: bigint;
    readonly mgr: Pid<H2SrvMgrMsg>;
  }

  /** Stop request for the server accept loop actor. */
  export type H2AcceptMsg = { tag: "H2AcceptStop" };
  export function H2AcceptStop(): H2AcceptMsg { return { tag: "H2AcceptStop" }; }

  /** Result of reading exact byte count from a transport with leftover buffer. */
  export type H2ExactRes = { tag: "H2ExactOk"; data: string; rest: string } | { tag: "H2ExactEof" };
  export function H2ExactOk(data: string, rest: string): H2ExactRes { return { tag: "H2ExactOk", data, rest }; }
  export function H2ExactEof(): H2ExactRes { return { tag: "H2ExactEof" }; }

  /**
   * Validated RFC 9113 header block: err is "" when well-formed, status is -1 when absent,
   * and clen is the declared content-length or -1.
   */
  export interface H2ParsedHeaders {
    readonly err: string;
    readonly method: string;
    readonly path: string;
    readonly scheme: string;
    readonly authority: string;
    readonly status: bigint;
    readonly headers: ReadonlyMap<string, string>;
    readonly clen: bigint;
  }

  /** Parsed SETTINGS frame values threaded across updates. */
  export interface H2SettingsVals {
    readonly ok: boolean;
    readonly errCode: bigint;
    readonly hdrTbl: bigint;
    readonly initWin: bigint;
    readonly maxFrame: bigint;
    readonly maxStreams: bigint;
  }

  /**
   * Writer actor state: open-stream send windows (swins doubles as the set of streams the writer
   * may still send on), pending DATA, and the coordinator to notify when a stream ends or resets.
   */
  export interface H2WState {
    readonly tr: H2Transport;
    readonly hpack: HpackCtx;
    readonly connWin: bigint;
    readonly peerInitWin: bigint;
    readonly maxFrame: bigint;
    readonly swins: ReadonlyMap<bigint, bigint>;
    readonly pending: readonly H2PendingData[];
    readonly closed: boolean;
    readonly srvOwner: Pid<H2SrvCoordMsg> | null;
    readonly cliOwner: Pid<H2ClientCmd> | null;
  }

  /** Precomputed RFC 7541 Appendix B Huffman encode/decode tables. */
  export interface H2HuffTable {
    readonly codes: bigint[];
    readonly lens: readonly bigint[];
    readonly trieLeft: bigint[];
    readonly trieRight: bigint[];
    readonly trieSym: bigint[];
  }

  /** State threaded while inserting symbols into the Huffman binary decode trie. */
  export interface HuffTrieAcc {
    readonly left: bigint[];
    readonly right: bigint[];
    readonly syms: bigint[];
    readonly alloc: bigint;
  }

  /** Result of flushing complete bytes from the Huffman bit accumulator. */
  export interface HuffFlushRes {
    readonly acc: bigint;
    readonly nbits: bigint;
    readonly out: readonly string[];
  }

  /** Result of decoding 8 bits of one Huffman input octet. */
  export interface HuffDecStep {
    readonly ok: boolean;
    readonly node: bigint;
    readonly bitsInSym: bigint;
    readonly allOnes: boolean;
    readonly out: readonly string[];
    readonly count: bigint;
  }

  /** Result of one round-robin pass draining pending outbound DATA frames. */
  export interface DrainPassRes {
    readonly ws: H2WState;
    readonly progressed: boolean;
  }

  /** Result of reading one full validated frame from a transport. */
  export interface ReadFrameRes {
    readonly tag: string;
    readonly frame: H2Frame | null;
    readonly errCode: bigint;
    readonly errDetail: string;
    readonly rest: string;
  }

  /** Return the 24-byte RFC 9113 client connection preface. */
  export function acrH2Preface(): string {
    return "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n";
  }

  /** Encode an unsigned 16-bit integer as 2 big-endian bytes. */
  // local
  function u16Be(v: bigint): string {
    return bytesConcat([bytesByte(((v >> 8n) & 255n)), bytesByte((v & 255n))]);
  }

  /** Encode an unsigned 24-bit integer as 3 big-endian bytes. */
  // local
  function u24Be(v: bigint): string {
    return bytesConcat([bytesByte(((v >> 16n) & 255n)), bytesByte(((v >> 8n) & 255n)), bytesByte((v & 255n))]);
  }

  /** Encode an unsigned 32-bit integer as 4 big-endian bytes. */
  // local
  function u32Be(v: bigint): string {
    return bytesConcat(
      [
        bytesByte(((v >> 24n) & 255n)),
        bytesByte(((v >> 16n) & 255n)),
        bytesByte(((v >> 8n) & 255n)),
        bytesByte((v & 255n))
      ]
    );
  }

  /** Read an unsigned 16-bit big-endian integer from s at offset off. */
  // local
  function readU16Be(s: string, off: bigint): bigint {
    return (al_wrap((al_at(s, off) << 8n)) | al_at(s, al_wrap((off + 1n))));
  }

  /** Read an unsigned 24-bit big-endian integer from s at offset off. */
  // local
  function readU24Be(s: string, off: bigint): bigint {
    return (al_wrap((al_at(s, off) << 16n)) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 8n)) | al_at(s, al_wrap((off + 2n)))));
  }

  /** Read an unsigned 32-bit big-endian integer from s at offset off. */
  // local
  function readU32Be(s: string, off: bigint): bigint {
    return (al_wrap((al_at(s, off) << 24n)) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((off + 2n))) << 8n)) | al_at(s, al_wrap((off + 3n))))));
  }

  /** Read a 31-bit big-endian integer (masking the reserved MSB) from s at offset off. */
  // local
  function readU31Be(s: string, off: bigint): bigint {
    return (readU32Be(s, off) & 2147483647n);
  }

  /** Parse a non-negative ASCII decimal integer string, returning -1 on invalid input. */
  // local
  function parseDecLoop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
    if ((i >= n)) {
      return acc;
    } else {
      const c = al_at(s, i);
      if (((c < 48n) || (c > 57n))) {
        return -1n;
      } else {
        return parseDecLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
      }
    }
  }

  /** Parse a non-empty ASCII decimal string into an integer, or -1 if malformed. */
  // local
  function parseDec(s: string): bigint {
    const n = al_len(s);
    if (((n <= 0n) || (n > 12n))) {
      return -1n;
    } else {
      return parseDecLoop(s, 0n, n, 0n);
    }
  }

  /** Return the smaller of two fixnums. */
  // local
  function fxMin(a: bigint, b: bigint): bigint {
    if ((a < b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Return the larger of two fixnums. */
  // local
  function fxMax(a: bigint, b: bigint): bigint {
    if ((a > b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Encode one RFC 9113 frame with 9-byte header (24-bit len, 8-bit type, 8-bit flags, 31-bit stream ID). */
  export function acrH2EncodeFrame(ftype: bigint, flags: bigint, streamId: bigint, payload: string): string {
    const plen = al_len(payload);
    const sid = (streamId & 2147483647n);
    return bytesConcat([u24Be(plen), bytesByte((ftype & 255n)), bytesByte((flags & 255n)), u32Be(sid), payload]);
  }

  /** Validate padding length inside a PADDED DATA or HEADERS payload, returning t if valid. */
  // local
  function validatePaddedPayload(ftype: bigint, flags: bigint, payload: string): boolean {
    const plen = al_len(payload);
    const isPadded = al_bool((!((flags & 8n) === 0n)));
    const isPrio = (al_bool((ftype === 1n)) && al_bool((!((flags & 32n) === 0n))));
    const prioBytes = (al_truthy(isPrio) ? 5n : 0n);
    if ((!al_truthy(isPadded))) {
      return al_bool((plen >= prioBytes));
    } else if ((plen < al_wrap((1n + prioBytes)))) {
      return null;
    } else {
      const padLen = al_at(payload, 0n);
      return al_bool((al_wrap((1n + al_wrap((prioBytes + padLen)))) <= plen));
    }
  }

  /** Validate RFC 9113 stream ID, length, and flag constraints for one decoded frame. */
  // local
  function validateH2Frame(frame: H2Frame): [bigint, string] | null {
    const ftype = h2frameFtype(frame);
    const flags = h2frameFlags(frame);
    const sid = h2frameStreamId(frame);
    const payload = h2framePayload(frame);
    const plen = al_len(h2framePayload(frame));
    if ((ftype === 0n)) {
      if ((sid === 0n)) {
        return cons(1n, "DATA frame on stream 0");
      } else if ((!(al_truthy(validatePaddedPayload(0n, flags, payload))))) {
        return cons(1n, "DATA pad length exceeds payload");
      } else {
        return null;
      }
    } else if ((ftype === 1n)) {
      if ((sid === 0n)) {
        return cons(1n, "HEADERS frame on stream 0");
      } else if ((!(al_truthy(validatePaddedPayload(1n, flags, payload))))) {
        return cons(1n, "HEADERS pad/priority exceeds payload");
      } else {
        return null;
      }
    } else if ((ftype === 2n)) {
      if ((sid === 0n)) {
        return cons(1n, "PRIORITY frame on stream 0");
      } else if ((!(plen === 5n))) {
        return cons(6n, "PRIORITY frame length must be 5");
      } else {
        return null;
      }
    } else if ((ftype === 3n)) {
      if ((sid === 0n)) {
        return cons(1n, "RST_STREAM frame on stream 0");
      } else if ((!(plen === 4n))) {
        return cons(6n, "RST_STREAM frame length must be 4");
      } else {
        return null;
      }
    } else if ((ftype === 4n)) {
      const ack = al_bool((!((flags & 1n) === 0n)));
      if ((!(sid === 0n))) {
        return cons(1n, "SETTINGS frame on non-zero stream");
      } else if ((al_truthy(ack) && (!(plen === 0n)))) {
        return cons(6n, "SETTINGS ACK must have zero length");
      } else if ((!(al_mod(plen, 6n) === 0n))) {
        return cons(6n, "SETTINGS length must be a multiple of 6");
      } else {
        return null;
      }
    } else if ((ftype === 5n)) {
      if ((sid === 0n)) {
        return cons(1n, "PUSH_PROMISE frame on stream 0");
      } else {
        return null;
      }
    } else if ((ftype === 6n)) {
      if ((!(sid === 0n))) {
        return cons(1n, "PING frame on non-zero stream");
      } else if ((!(plen === 8n))) {
        return cons(6n, "PING frame length must be 8");
      } else {
        return null;
      }
    } else if ((ftype === 7n)) {
      if ((!(sid === 0n))) {
        return cons(1n, "GOAWAY frame on non-zero stream");
      } else if ((plen < 8n)) {
        return cons(6n, "GOAWAY frame length must be >= 8");
      } else {
        return null;
      }
    } else if ((ftype === 8n)) {
      if ((!(plen === 4n))) {
        return cons(6n, "WINDOW_UPDATE frame length must be 4");
      } else if ((readU31Be(payload, 0n) === 0n)) {
        return cons(1n, "WINDOW_UPDATE increment must be > 0");
      } else {
        return null;
      }
    } else if ((ftype === 9n)) {
      if ((sid === 0n)) {
        return cons(1n, "CONTINUATION frame on stream 0");
      } else {
        return null;
      }
    } else {
      return null;
    }
  }

  /** Decode and validate one RFC 9113 frame from buf, enforcing max-frame-size. */
  export function acrH2DecodeFrame(buf: string, maxFrameSize: bigint): H2FrameDecodeRes {
    const blen = al_len(buf);
    if ((blen < 9n)) {
      return H2FrameNeedMore();
    } else {
      const plen = readU24Be(buf, 0n);
      const ftype = al_at(buf, 3n);
      const flags = al_at(buf, 4n);
      const sid = readU31Be(buf, 5n);
      if ((plen > maxFrameSize)) {
        return H2FrameErr(6n, "frame length exceeds SETTINGS_MAX_FRAME_SIZE");
      } else if ((blen < al_wrap((9n + plen)))) {
        return H2FrameNeedMore();
      } else {
        const payload = al_sub(buf, 9n, al_wrap((9n + plen)));
        const rest = ((blen === al_wrap((9n + plen))) ? "" : al_sub(buf, al_wrap((9n + plen)), blen));
        const frame = makeH2frame(ftype, flags, sid, payload);
        const verr = validateH2Frame(frame);
        if ((verr === null)) {
          return H2FrameOk(frame, rest);
        } else {
          return H2FrameErr(head(verr), tail(verr));
        }
      }
    }
  }

  /** Encode a list of (id . value) settings pairs into a SETTINGS frame payload. */
  // local
  function encodeSettingsLoop(pairs: readonly [bigint, bigint][], acc: readonly string[]): string {
    if ((pairs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      const p = head(pairs);
      const chunk = (u16Be(head(p)) + u32Be(tail(p)));
      return encodeSettingsLoop(tail(pairs), cons(chunk, acc));
    }
  }

  /** Build a SETTINGS frame from a list of (setting-id . value) pairs. */
  export function acrH2FrameSettings(pairs: readonly [bigint, bigint][]): string {
    return acrH2EncodeFrame(4n, 0n, 0n, encodeSettingsLoop(pairs, null));
  }

  /** Build an empty SETTINGS ACK frame. */
  export function acrH2FrameSettingsAck(): string {
    return acrH2EncodeFrame(4n, 1n, 0n, "");
  }

  /** Build a PING (ack=nil) or PING ACK (ack=t) frame with an 8-byte opaque payload. */
  export function acrH2FramePing(opaque8: string, ack: boolean): string {
    const n = al_len(opaque8);
    const p8 = ((n === 8n) ? opaque8 : ((n > 8n) ? al_sub(opaque8, 0n, 8n) : (opaque8 + al_sub("x00x00x00x00x00x00x00x00", 0n, al_wrap((8n - n))))));
    return acrH2EncodeFrame(6n, (al_truthy(ack) ? 1n : 0n), 0n, p8);
  }

  /** Build a GOAWAY frame carrying last-stream-id, error-code, and optional debug bytes. */
  export function acrH2FrameGoaway(lastSid: bigint, errCode: bigint, debug: string): string {
    const payload = (u32Be((lastSid & 2147483647n)) + u32Be(errCode) + debug);
    return acrH2EncodeFrame(7n, 0n, 0n, payload);
  }

  /** Build a RST_STREAM frame for stream-id with a 32-bit error code. */
  export function acrH2FrameRstStream(sid: bigint, errCode: bigint): string {
    return acrH2EncodeFrame(3n, 0n, sid, u32Be(errCode));
  }

  /** Build a WINDOW_UPDATE frame for stream-id (0 for connection) with a 31-bit increment. */
  export function acrH2FrameWindowUpdate(sid: bigint, inc: bigint): string {
    return acrH2EncodeFrame(8n, 0n, sid, u32Be((inc & 2147483647n)));
  }

  /** Strip optional PADDED bytes from a validated DATA frame payload. */
  // local
  function stripDataPadding(flags: bigint, payload: string): string {
    if (((flags & 8n) === 0n)) {
      return payload;
    } else {
      const padLen = al_at(payload, 0n);
      const plen = al_len(payload);
      return al_sub(payload, 1n, al_wrap((plen - padLen)));
    }
  }

  /** Strip optional PADDED and PRIORITY fields from a validated HEADERS frame payload. */
  // local
  function stripHeadersEnvelope(flags: bigint, payload: string): string {
    const isPadded = al_bool((!((flags & 8n) === 0n)));
    const isPrio = al_bool((!((flags & 32n) === 0n)));
    const padLen = (al_truthy(isPadded) ? al_at(payload, 0n) : 0n);
    const start = al_wrap(((al_truthy(isPadded) ? 1n : 0n) + (al_truthy(isPrio) ? 5n : 0n)));
    const end = al_wrap((al_len(payload) - padLen));
    return al_sub(payload, start, end);
  }

  /** Parse and validate a SETTINGS payload into H2SettingsVals (RFC 9113 Section 6.5.2). */
  // local
  function parseSettingsLoop(payload: string, off: bigint, plen: bigint, st: H2SettingsVals): H2SettingsVals {
    if ((off >= plen)) {
      return st;
    } else {
      const id = readU16Be(payload, off);
      const val = readU32Be(payload, al_wrap((off + 2n)));
      const next = al_wrap((off + 6n));
      if ((id === 1n)) {
        return parseSettingsLoop(payload, next, plen, h2settingsvalsWithHdrTbl(st, val));
      } else if ((id === 2n)) {
        if (((val === 0n) || (val === 1n))) {
          return parseSettingsLoop(payload, next, plen, st);
        } else {
          return makeH2settingsvals(null, 1n, 0n, 0n, 0n, 0n);
        }
      } else if ((id === 3n)) {
        return parseSettingsLoop(payload, next, plen, h2settingsvalsWithMaxStreams(st, val));
      } else if ((id === 4n)) {
        if ((val > 2147483647n)) {
          return makeH2settingsvals(null, 3n, 0n, 0n, 0n, 0n);
        } else {
          return parseSettingsLoop(payload, next, plen, h2settingsvalsWithInitWin(st, val));
        }
      } else if ((id === 5n)) {
        if (((val < 16384n) || (val > 16777215n))) {
          return makeH2settingsvals(null, 1n, 0n, 0n, 0n, 0n);
        } else {
          return parseSettingsLoop(payload, next, plen, h2settingsvalsWithMaxFrame(st, val));
        }
      } else {
        return parseSettingsLoop(payload, next, plen, st);
      }
    }
  }

  /** Encode continuation octets of a multi-byte HPACK integer after the prefix byte. */
  // local
  function hpackIntContLoop(rem: bigint, acc: readonly string[]): string {
    if ((rem < 128n)) {
      return bytesConcat(reverse(cons(bytesByte(rem), acc)));
    } else {
      return hpackIntContLoop((rem >> 7n), cons(bytesByte(((rem & 127n) | 128n)), acc));
    }
  }

  /** Encode non-negative integer val using RFC 7541 N-bit prefix coding ORed with prefix-bits. */
  export function acrH2HpackIntEncode(val: bigint, prefixBits: bigint, n: bigint): string {
    const maxP = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
    if ((val < maxP)) {
      return bytesByte((prefixBits | val));
    } else {
      return hpackIntContLoop(al_wrap((val - maxP)), [bytesByte((prefixBits | maxP))]);
    }
  }

  /** Decode continuation octets of a multi-byte HPACK integer with 31-bit overflow protection. */
  // local
  function hpackIntDecLoop(s: string, pos: bigint, end: bigint, acc: bigint, shift: bigint): HpackIntRes {
    if ((pos >= end)) {
      return HpackIntErr("truncated HPACK integer");
    } else {
      const b = al_at(s, pos);
      const low7 = (b & 127n);
      if (((shift > 28n) || ((shift === 28n) && (low7 > 7n)))) {
        return HpackIntErr("HPACK integer overflow");
      } else {
        const nacc = al_wrap((acc + al_wrap((low7 << (shift & 63n)))));
        if ((nacc > 2147483647n)) {
          return HpackIntErr("HPACK integer exceeds 31-bit limit");
        } else if (((b & 128n) === 0n)) {
          return HpackIntOk(nacc, al_wrap((pos + 1n)));
        } else {
          return hpackIntDecLoop(s, al_wrap((pos + 1n)), end, nacc, al_wrap((shift + 7n)));
        }
      }
    }
  }

  /** Decode an RFC 7541 N-bit prefix-coded integer from s starting at pos. */
  export function acrH2HpackIntDecode(s: string, pos: bigint, n: bigint): HpackIntRes {
    const end = al_len(s);
    if ((pos >= end)) {
      return HpackIntErr("empty input for HPACK integer");
    } else {
      const maxP = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
      const val = (al_at(s, pos) & maxP);
      if ((val < maxP)) {
        return HpackIntOk(val, al_wrap((pos + 1n)));
      } else {
        return hpackIntDecLoop(s, al_wrap((pos + 1n)), end, val, 0n);
      }
    }
  }

  /** Return the 257-element RFC 7541 Appendix B Huffman code bit-length vector (0..255 + EOS=256). */
  // local
  function huffBitlensVec(): readonly bigint[] {
    return [
      13n,
      23n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      24n,
      30n,
      28n,
      28n,
      30n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      30n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      28n,
      6n,
      10n,
      10n,
      12n,
      13n,
      6n,
      8n,
      11n,
      10n,
      10n,
      8n,
      11n,
      8n,
      6n,
      6n,
      6n,
      5n,
      5n,
      5n,
      6n,
      6n,
      6n,
      6n,
      6n,
      6n,
      6n,
      7n,
      8n,
      15n,
      6n,
      12n,
      10n,
      13n,
      6n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      7n,
      8n,
      7n,
      8n,
      13n,
      19n,
      13n,
      14n,
      6n,
      15n,
      5n,
      6n,
      5n,
      6n,
      5n,
      6n,
      6n,
      6n,
      5n,
      7n,
      7n,
      6n,
      6n,
      6n,
      5n,
      6n,
      7n,
      6n,
      5n,
      5n,
      6n,
      7n,
      7n,
      7n,
      7n,
      7n,
      15n,
      11n,
      14n,
      13n,
      28n,
      20n,
      22n,
      20n,
      20n,
      22n,
      22n,
      22n,
      23n,
      22n,
      23n,
      23n,
      23n,
      23n,
      23n,
      24n,
      23n,
      24n,
      24n,
      22n,
      23n,
      24n,
      23n,
      23n,
      23n,
      23n,
      21n,
      22n,
      23n,
      22n,
      23n,
      23n,
      24n,
      22n,
      21n,
      20n,
      22n,
      22n,
      23n,
      23n,
      21n,
      23n,
      22n,
      22n,
      24n,
      21n,
      22n,
      23n,
      23n,
      21n,
      21n,
      22n,
      21n,
      23n,
      22n,
      23n,
      23n,
      20n,
      22n,
      22n,
      22n,
      23n,
      22n,
      22n,
      23n,
      26n,
      26n,
      20n,
      19n,
      22n,
      23n,
      22n,
      25n,
      26n,
      26n,
      26n,
      27n,
      27n,
      26n,
      24n,
      25n,
      19n,
      21n,
      26n,
      27n,
      27n,
      26n,
      27n,
      24n,
      21n,
      21n,
      26n,
      26n,
      28n,
      27n,
      27n,
      27n,
      20n,
      24n,
      20n,
      21n,
      22n,
      21n,
      21n,
      23n,
      22n,
      22n,
      25n,
      25n,
      24n,
      24n,
      26n,
      23n,
      26n,
      27n,
      26n,
      26n,
      27n,
      27n,
      27n,
      27n,
      27n,
      28n,
      27n,
      27n,
      27n,
      27n,
      27n,
      26n,
      30n
    ];
  }

  /** Count how many Huffman symbols have each bit length 1..30. */
  // local
  function huffCountLens(lens: readonly bigint[], i: bigint, counts: bigint[]): bigint[] {
    if ((i >= 257n)) {
      return counts;
    } else {
      const bl = al_at(lens, i);
      const c1 = i64VecSet(counts, bl, al_wrap((al_vec_ref(counts, bl) + 1n)));
      return huffCountLens(lens, al_wrap((i + 1n)), c1);
    }
  }

  /** Compute the starting canonical Huffman code for each bit length 1..30. */
  // local
  function huffNextCodes(counts: bigint[], bl: bigint, code: bigint, nextC: bigint[]): bigint[] {
    if ((bl > 30n)) {
      return nextC;
    } else {
      const nc = al_wrap((al_wrap((code + al_vec_ref(counts, al_wrap((bl - 1n))))) << 1n));
      const nextC1 = i64VecSet(nextC, bl, nc);
      return huffNextCodes(counts, al_wrap((bl + 1n)), nc, nextC1);
    }
  }

  /** Assign canonical Huffman codewords for symbols 0..256 in ascending symbol order. */
  // local
  function huffAssignCodes(lens: readonly bigint[], nextC: bigint[], i: bigint, codes: bigint[]): bigint[] {
    if ((i >= 257n)) {
      return codes;
    } else {
      const bl = al_at(lens, i);
      const c = al_vec_ref(nextC, bl);
      const codes1 = i64VecSet(codes, i, c);
      const nextC1 = i64VecSet(nextC, bl, al_wrap((c + 1n)));
      return huffAssignCodes(lens, nextC1, al_wrap((i + 1n)), codes1);
    }
  }

  /** Insert one Huffman symbol codeword into the binary decode trie, returning updated HuffTrieAcc. */
  // local
  function huffTrieInsertBits(left: bigint[], right: bigint[], syms: bigint[], node: bigint, code: bigint, bitIdx: bigint, sym_2: bigint, alloc: bigint): HuffTrieAcc {
    if ((bitIdx < 0n)) {
      return makeHufftrieacc(left, right, i64VecSet(syms, node, sym_2), alloc);
    } else {
      const b = ((code >> (bitIdx & 63n)) & 1n);
      const child = ((b === 0n) ? al_vec_ref(left, node) : al_vec_ref(right, node));
      if ((child >= 0n)) {
        return huffTrieInsertBits(left, right, syms, child, code, al_wrap((bitIdx - 1n)), sym_2, alloc);
      } else {
        const nn = alloc;
        if ((b === 0n)) {
          return huffTrieInsertBits(i64VecSet(left, node, nn), right, syms, nn, code, al_wrap((bitIdx - 1n)), sym_2, al_wrap((alloc + 1n)));
        } else {
          return huffTrieInsertBits(left, i64VecSet(right, node, nn), syms, nn, code, al_wrap((bitIdx - 1n)), sym_2, al_wrap((alloc + 1n)));
        }
      }
    }
  }

  /** Populate the Huffman decode trie for all 257 symbols (0..255 + EOS=256). */
  // local
  function huffTrieBuild(codes: bigint[], lens: readonly bigint[], left: bigint[], right: bigint[], syms: bigint[], i: bigint, alloc: bigint): HuffTrieAcc {
    if ((i >= 257n)) {
      return makeHufftrieacc(left, right, syms, alloc);
    } else {
      const acc1 = huffTrieInsertBits(left, right, syms, 0n, al_vec_ref(codes, i), al_wrap((al_at(lens, i) - 1n)), i, alloc);
      return huffTrieBuild(codes, lens, hufftrieaccLeft(acc1), hufftrieaccRight(acc1), hufftrieaccSyms(acc1), al_wrap((i + 1n)), hufftrieaccAlloc(acc1));
    }
  }

  /** Construct the complete RFC 7541 Appendix B Huffman encode and decode tables. */
  // local
  function buildHuffTable(): H2HuffTable {
    const lens = huffBitlensVec();
    const counts = huffCountLens(lens, 0n, new Array(al_idx(32n)).fill(0n));
    const nextC = huffNextCodes(counts, 1n, 0n, new Array(al_idx(32n)).fill(0n));
    const codes = huffAssignCodes(lens, nextC, 0n, new Array(al_idx(257n)).fill(0n));
    const tacc = huffTrieBuild(codes, lens, new Array(al_idx(520n)).fill(-1n), new Array(al_idx(520n)).fill(-1n), new Array(al_idx(520n)).fill(-1n), 0n, 1n);
    return makeH2hufftable(codes, lens, hufftrieaccLeft(tacc), hufftrieaccRight(tacc), hufftrieaccSyms(tacc));
  }

  /** Flush all complete 8-bit octets from bit accumulator acc (nbits high-to-low) into out. */
  // local
  function huffFlushBytes(acc: bigint, nbits: bigint, out: readonly string[]): HuffFlushRes {
    if ((nbits < 8n)) {
      return makeHuffflushres(acc, nbits, out);
    } else {
      const rem = al_wrap((nbits - 8n));
      const oct = ((acc >> (rem & 63n)) & 255n);
      const mask = al_wrap((al_wrap((1n << (rem & 63n))) - 1n));
      return huffFlushBytes((acc & mask), rem, cons(bytesByte(oct), out));
    }
  }

  /** Encode bytes s[i..n) using the RFC 7541 Huffman table, padding final partial octet with 1-bits. */
  // local
  function huffEncodeLoop(s: string, i: bigint, n: bigint, codes: bigint[], lens: readonly bigint[], acc: bigint, nbits: bigint, out: readonly string[]): string {
    if ((i >= n)) {
      if ((nbits === 0n)) {
        return bytesConcat(reverse(out));
      } else {
        const pad = al_wrap((8n - nbits));
        const finalOct = (al_wrap((acc << (pad & 63n))) | al_wrap((al_wrap((1n << (pad & 63n))) - 1n)));
        return bytesConcat(reverse(cons(bytesByte(finalOct), out)));
      }
    } else {
      const b = al_at(s, i);
      const c = al_vec_ref(codes, b);
      const bl = al_at(lens, b);
      const acc1 = (al_wrap((acc << (bl & 63n))) | c);
      const nb1 = al_wrap((nbits + bl));
      const fl = huffFlushBytes(acc1, nb1, out);
      return huffEncodeLoop(s, al_wrap((i + 1n)), n, codes, lens, huffflushresAcc(fl), huffflushresNbits(fl), huffflushresOut(fl));
    }
  }

  /** Encode s using a prebuilt RFC 7541 Appendix B Huffman table. */
  // local
  function huffEncodeWithTable(ht: H2HuffTable, s: string): string {
    return huffEncodeLoop(s, 0n, al_len(s), h2hufftableCodes(ht), h2hufftableLens(ht), 0n, 0n, null);
  }

  /** Encode s using RFC 7541 Appendix B Huffman coding. */
  export function acrH2HuffmanEncode(s: string): string {
    return huffEncodeWithTable(buildHuffTable(), s);
  }

  /**
   * Decode 8 bits of one input octet through the Huffman trie, enforcing EOS rejection and failing
   * as soon as more than limit symbols have been emitted (count tracks the symbols emitted so far).
   */
  // local
  function huffDecByteBits(oct: bigint, bitIdx: bigint, node: bigint, bitsInSym: bigint, allOnes: boolean, left: bigint[], right: bigint[], syms: bigint[], out: readonly string[], count: bigint, limit: bigint): HuffDecStep {
    if ((bitIdx < 0n)) {
      return makeHuffdecstep(true, node, bitsInSym, allOnes, out, count);
    } else {
      const b = ((oct >> (bitIdx & 63n)) & 1n);
      const next = ((b === 0n) ? al_vec_ref(left, node) : al_vec_ref(right, node));
      if ((next < 0n)) {
        return makeHuffdecstep(null, 0n, 0n, null, null, 0n);
      } else {
        const sym_2 = al_vec_ref(syms, next);
        const ao1 = (al_truthy(allOnes) ? al_bool((b === 1n)) : null);
        if ((sym_2 === 256n)) {
          return makeHuffdecstep(null, 0n, 0n, null, null, 0n);
        } else if ((sym_2 >= 0n)) {
          if ((count >= limit)) {
            return makeHuffdecstep(null, 0n, 0n, null, null, -1n);
          } else {
            return huffDecByteBits(oct, al_wrap((bitIdx - 1n)), 0n, 0n, true, left, right, syms, cons(bytesByte(sym_2), out), al_wrap((count + 1n)), limit);
          }
        } else {
          return huffDecByteBits(oct, al_wrap((bitIdx - 1n)), next, al_wrap((bitsInSym + 1n)), ao1, left, right, syms, out, count, limit);
        }
      }
    }
  }

  /**
   * Decode Huffman-coded bytes s[i..n), validating padding <= 7 bits and all padding bits == 1.
   * Fails with the header-list error once the output would exceed limit bytes (checked per symbol,
   * so an oversized literal is never fully decoded) and with a Huffman error on bad codes or padding.
   */
  // local
  function huffDecodeLoop(s: string, i: bigint, n: bigint, node: bigint, bitsInSym: bigint, allOnes: boolean, left: bigint[], right: bigint[], syms: bigint[], out: readonly string[], count: bigint, limit: bigint): HpackStrRes {
    if ((i >= n)) {
      if (((bitsInSym <= 7n) && ((bitsInSym === 0n) || al_truthy(allOnes)))) {
        return HpackStrOk(bytesConcat(reverse(out)), n);
      } else {
        return HpackStrErr("invalid HPACK Huffman string");
      }
    } else {
      const st = huffDecByteBits(al_at(s, i), 7n, node, bitsInSym, allOnes, left, right, syms, out, count, limit);
      if (al_truthy(huffdecstepOk(st))) {
        return huffDecodeLoop(s, al_wrap((i + 1n)), n, huffdecstepNode(st), huffdecstepBitsInSym(st), huffdecstepAllOnes(st), left, right, syms, huffdecstepOut(st), huffdecstepCount(st), limit);
      } else if ((huffdecstepCount(st) < 0n)) {
        return HpackStrErr(hpackListErr());
      } else {
        return HpackStrErr("invalid HPACK Huffman string");
      }
    }
  }

  /** Decode directly from a checked input range, allowing at most limit decoded bytes. */
  // local
  function huffDecodeBounded(ht: H2HuffTable, s: string, start: bigint, end: bigint, limit: bigint): HpackStrRes {
    return huffDecodeLoop(s, start, end, 0n, 0n, true, h2hufftableTrieLeft(ht), h2hufftableTrieRight(ht), h2hufftableTrieSym(ht), null, 0n, limit);
  }

  /** Decode a Huffman-encoded string using a prebuilt RFC 7541 Appendix B Huffman table. */
  // local
  function huffDecodeWithTable(ht: H2HuffTable, s: string): string | null {
    const __xar_m = huffDecodeBounded(ht, s, 0n, al_len(s), al_wrap((al_len(s) * 2n)));
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackStrOk")) {
      const v = __xar_m.val;
      const np = __xar_m.nextPos;
      return v;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackStrErr")) {
      const detail = __xar_m.detail;
      return null;
    }
    return null;
  }

  /** Decode an RFC 7541 Appendix B Huffman-encoded byte string, returning nil on invalid code or padding. */
  export function acrH2HuffmanDecode(s: string): string | null {
    return huffDecodeWithTable(buildHuffTable(), s);
  }

  /** Look up 1-based index idx (1..61) in the RFC 7541 Appendix A static table. */
  // local
  function hpackStaticGet(idx: bigint): [string, string] | null {
    if ((idx === 1n)) {
      return cons(":authority", "");
    } else if ((idx === 2n)) {
      return cons(":method", "GET");
    } else if ((idx === 3n)) {
      return cons(":method", "POST");
    } else if ((idx === 4n)) {
      return cons(":path", "/");
    } else if ((idx === 5n)) {
      return cons(":path", "/index.html");
    } else if ((idx === 6n)) {
      return cons(":scheme", "http");
    } else if ((idx === 7n)) {
      return cons(":scheme", "https");
    } else if ((idx === 8n)) {
      return cons(":status", "200");
    } else if ((idx === 9n)) {
      return cons(":status", "204");
    } else if ((idx === 10n)) {
      return cons(":status", "206");
    } else if ((idx === 11n)) {
      return cons(":status", "304");
    } else if ((idx === 12n)) {
      return cons(":status", "400");
    } else if ((idx === 13n)) {
      return cons(":status", "404");
    } else if ((idx === 14n)) {
      return cons(":status", "500");
    } else if ((idx === 15n)) {
      return cons("accept-charset", "");
    } else if ((idx === 16n)) {
      return cons("accept-encoding", "gzip, deflate");
    } else if ((idx === 17n)) {
      return cons("accept-language", "");
    } else if ((idx === 18n)) {
      return cons("accept-ranges", "");
    } else if ((idx === 19n)) {
      return cons("accept", "");
    } else if ((idx === 20n)) {
      return cons("access-control-allow-origin", "");
    } else if ((idx === 21n)) {
      return cons("age", "");
    } else if ((idx === 22n)) {
      return cons("allow", "");
    } else if ((idx === 23n)) {
      return cons("authorization", "");
    } else if ((idx === 24n)) {
      return cons("cache-control", "");
    } else if ((idx === 25n)) {
      return cons("content-disposition", "");
    } else if ((idx === 26n)) {
      return cons("content-encoding", "");
    } else if ((idx === 27n)) {
      return cons("content-language", "");
    } else if ((idx === 28n)) {
      return cons("content-length", "");
    } else if ((idx === 29n)) {
      return cons("content-location", "");
    } else if ((idx === 30n)) {
      return cons("content-range", "");
    } else if ((idx === 31n)) {
      return cons("content-type", "");
    } else if ((idx === 32n)) {
      return cons("cookie", "");
    } else if ((idx === 33n)) {
      return cons("date", "");
    } else if ((idx === 34n)) {
      return cons("etag", "");
    } else if ((idx === 35n)) {
      return cons("expect", "");
    } else if ((idx === 36n)) {
      return cons("expires", "");
    } else if ((idx === 37n)) {
      return cons("from", "");
    } else if ((idx === 38n)) {
      return cons("host", "");
    } else if ((idx === 39n)) {
      return cons("if-match", "");
    } else if ((idx === 40n)) {
      return cons("if-modified-since", "");
    } else if ((idx === 41n)) {
      return cons("if-none-match", "");
    } else if ((idx === 42n)) {
      return cons("if-range", "");
    } else if ((idx === 43n)) {
      return cons("if-unmodified-since", "");
    } else if ((idx === 44n)) {
      return cons("last-modified", "");
    } else if ((idx === 45n)) {
      return cons("link", "");
    } else if ((idx === 46n)) {
      return cons("location", "");
    } else if ((idx === 47n)) {
      return cons("max-forwards", "");
    } else if ((idx === 48n)) {
      return cons("proxy-authenticate", "");
    } else if ((idx === 49n)) {
      return cons("proxy-authorization", "");
    } else if ((idx === 50n)) {
      return cons("range", "");
    } else if ((idx === 51n)) {
      return cons("referer", "");
    } else if ((idx === 52n)) {
      return cons("refresh", "");
    } else if ((idx === 53n)) {
      return cons("retry-after", "");
    } else if ((idx === 54n)) {
      return cons("server", "");
    } else if ((idx === 55n)) {
      return cons("set-cookie", "");
    } else if ((idx === 56n)) {
      return cons("strict-transport-security", "");
    } else if ((idx === 57n)) {
      return cons("transfer-encoding", "");
    } else if ((idx === 58n)) {
      return cons("user-agent", "");
    } else if ((idx === 59n)) {
      return cons("vary", "");
    } else if ((idx === 60n)) {
      return cons("via", "");
    } else if ((idx === 61n)) {
      return cons("www-authenticate", "");
    } else {
      return null;
    }
  }

  /** Compute the RFC 7541 Section 4.1 size of a dynamic table entry (name + value + 32). */
  // local
  function hpackEntrySize(name: string, val: string): bigint {
    return al_wrap((al_wrap((al_len(name) + al_len(val))) + 32n));
  }

  /** Construct a fresh HPACK context with the given initial and protocol max dynamic table size. */
  export function acrH2HpackNew(maxTableSize: bigint): HpackCtx {
    return makeHpackctx(null, 0n, maxTableSize, maxTableSize, buildHuffTable(), -1n);
  }

  /** Drop the oldest (last) entry from a non-empty dynamic table entry list. */
  // local
  function dropLastEntry(xs: readonly [string, string][], acc: readonly [string, string][]): [readonly [string, string][], [string, string]] {
    if ((tail(xs) === null)) {
      return cons(reverse(acc), head(xs));
    } else {
      return dropLastEntry(tail(xs), cons(head(xs), acc));
    }
  }

  /** Evict oldest entries until dynamic table size fits within target-max. */
  // local
  function hpackEvict(entries: readonly [string, string][], sz: bigint, targetMax: bigint): [readonly [string, string][], bigint] {
    if (((sz <= targetMax) || (entries === null))) {
      return cons(entries, sz);
    } else {
      const dropped = dropLastEntry(entries, null);
      const rest = head(dropped);
      const lastE = tail(dropped);
      const esz = hpackEntrySize(head(lastE), tail(lastE));
      return hpackEvict(rest, al_wrap((sz - esz)), targetMax);
    }
  }

  /** Update the HPACK context's active max dynamic table size, evicting entries as needed. */
  export function acrH2HpackSetMaxSize(ctx: HpackCtx, newMax: bigint): HpackCtx {
    const ev = hpackEvict(hpackctxEntries(ctx), hpackctxSize(ctx), newMax);
    return makeHpackctx(
      head(ev),
      tail(ev),
      newMax,
      hpackctxProtoMaxSize(ctx),
      hpackctxHuff(ctx),
      hpackctxPendingUpd(ctx)
    );
  }

  /**
   * Apply a peer SETTINGS_HEADER_TABLE_SIZE to an encoder context; a shrink evicts entries and
   * queues the RFC 7541 Section 4.2 dynamic table size update for the next header block.
   */
  export function acrH2HpackSetProtoMax(ctx: HpackCtx, protoMax: bigint): HpackCtx {
    const oldMax = hpackctxMaxSize(ctx);
    const effMax = fxMin(oldMax, protoMax);
    const ev = hpackEvict(hpackctxEntries(ctx), hpackctxSize(ctx), effMax);
    const pend = ((effMax === oldMax) ? hpackctxPendingUpd(ctx) : effMax);
    return makeHpackctx(head(ev), tail(ev), effMax, protoMax, hpackctxHuff(ctx), pend);
  }

  /** Insert (name . val) at the front of the HPACK dynamic table per RFC 7541 Section 4.4. */
  // local
  function hpackInsert(ctx: HpackCtx, name: string, val: string): HpackCtx {
    const esz = hpackEntrySize(name, val);
    const msz = hpackctxMaxSize(ctx);
    const pmsz = hpackctxProtoMaxSize(ctx);
    const ht = hpackctxHuff(ctx);
    if ((esz > msz)) {
      return makeHpackctx(null, 0n, msz, pmsz, ht, hpackctxPendingUpd(ctx));
    } else {
      const ev = hpackEvict(hpackctxEntries(ctx), hpackctxSize(ctx), al_wrap((msz - esz)));
      return makeHpackctx(
        cons(cons(name, val), head(ev)),
        al_wrap((tail(ev) + esz)),
        msz,
        pmsz,
        ht,
        hpackctxPendingUpd(ctx)
      );
    }
  }

  /** Fetch entry at 0-based offset k in a list of (name . val) pairs, or nil if out of range. */
  // local
  function listNthEntry(xs: readonly [string, string][], k: bigint): [string, string] | null {
    if ((xs === null)) {
      return null;
    } else if ((k === 0n)) {
      return head(xs);
    } else {
      return listNthEntry(tail(xs), al_wrap((k - 1n)));
    }
  }

  /** Look up 1-based HPACK index across static (1..61) and dynamic (62..) tables. */
  // local
  function hpackTableGet(ctx: HpackCtx, idx: bigint): [string, string] | null {
    if ((idx <= 0n)) {
      return null;
    } else if ((idx <= 61n)) {
      return hpackStaticGet(idx);
    } else {
      return listNthEntry(hpackctxEntries(ctx), al_wrap((idx - 62n)));
    }
  }

  /** Search static table 1..61 for exact (name, val) match or first name-only match. */
  // local
  function hpackFindStatic(name: string, val: string, idx: bigint, nameIdx: bigint): [bigint, boolean] {
    if ((idx > 61n)) {
      return cons(nameIdx, null);
    } else {
      const e = hpackStaticGet(idx);
      if (((!(e === null)) && al_equal(head(e), name))) {
        if (al_equal(tail(e), val)) {
          return cons(idx, true);
        } else {
          return hpackFindStatic(name, val, al_wrap((idx + 1n)), ((nameIdx === 0n) ? idx : nameIdx));
        }
      } else {
        return hpackFindStatic(name, val, al_wrap((idx + 1n)), nameIdx);
      }
    }
  }

  /** Search dynamic table entries starting at index idx for exact or name-only match. */
  // local
  function hpackFindDynamic(xs: readonly [string, string][], name: string, val: string, idx: bigint, nameIdx: bigint): [bigint, boolean] {
    if ((xs === null)) {
      return cons(nameIdx, null);
    } else {
      const e = head(xs);
      if (al_equal(head(e), name)) {
        if (al_equal(tail(e), val)) {
          return cons(idx, true);
        } else {
          return hpackFindDynamic(tail(xs), name, val, al_wrap((idx + 1n)), ((nameIdx === 0n) ? idx : nameIdx));
        }
      } else {
        return hpackFindDynamic(tail(xs), name, val, al_wrap((idx + 1n)), nameIdx);
      }
    }
  }

  /** Search static then dynamic table for (name . val), returning (cons index exact-match-p). */
  // local
  function hpackFind(ctx: HpackCtx, name: string, val: string): [bigint, boolean] {
    const st = hpackFindStatic(name, val, 1n, 0n);
    if (al_truthy(tail(st))) {
      return st;
    } else {
      const dy = hpackFindDynamic(hpackctxEntries(ctx), name, val, 62n, head(st));
      return dy;
    }
  }

  /** Encode an HPACK string literal (raw or Huffman-coded when use-huffman is true and shorter). */
  // local
  function hpackEncodeStr(ht: H2HuffTable, s: string, useHuffman: boolean): string {
    if ((!al_truthy(useHuffman))) {
      return (acrH2HpackIntEncode(al_len(s), 0n, 7n) + s);
    } else {
      const hs = huffEncodeWithTable(ht, s);
      if ((al_len(hs) < al_len(s))) {
        return (acrH2HpackIntEncode(al_len(hs), 128n, 7n) + hs);
      } else {
        return (acrH2HpackIntEncode(al_len(s), 0n, 7n) + s);
      }
    }
  }

  /** Encode header list sequentially, threading updated HpackCtx. */
  // local
  function hpackEncodeLoop(ctx: HpackCtx, hdrs: readonly [string, string][], useHuffman: boolean, acc: readonly string[]): [string, HpackCtx] {
    if ((hdrs === null)) {
      return cons(bytesConcat(reverse(acc)), ctx);
    } else {
      const h = head(hdrs);
      const name = head(h);
      const val = tail(h);
      const found = hpackFind(ctx, name, val);
      const idx = head(found);
      const exact = tail(found);
      const ht = hpackctxHuff(ctx);
      if (al_truthy(exact)) {
        const wire = acrH2HpackIntEncode(idx, 128n, 7n);
        return hpackEncodeLoop(ctx, tail(hdrs), useHuffman, cons(wire, acc));
      } else if ((idx > 0n)) {
        const wire = (acrH2HpackIntEncode(idx, 64n, 6n) + hpackEncodeStr(ht, val, useHuffman));
        const ctx1 = hpackInsert(ctx, name, val);
        return hpackEncodeLoop(ctx1, tail(hdrs), useHuffman, cons(wire, acc));
      } else {
        const wire = (bytesByte(64n) + hpackEncodeStr(ht, name, useHuffman) + hpackEncodeStr(ht, val, useHuffman));
        const ctx1 = hpackInsert(ctx, name, val);
        return hpackEncodeLoop(ctx1, tail(hdrs), useHuffman, cons(wire, acc));
      }
    }
  }

  /** Encode a list of (name . value) header pairs into an HPACK header block, returning (cons wire ctx). */
  export function acrH2HpackEncode(ctx: HpackCtx, headers: readonly [string, string][], useHuffman: boolean): [string, HpackCtx] {
    const pend = hpackctxPendingUpd(ctx);
    if ((pend < 0n)) {
      return hpackEncodeLoop(ctx, headers, useHuffman, null);
    } else {
      const ctx1 = makeHpackctx(
        hpackctxEntries(ctx),
        hpackctxSize(ctx),
        hpackctxMaxSize(ctx),
        hpackctxProtoMaxSize(ctx),
        hpackctxHuff(ctx),
        -1n
      );
      return hpackEncodeLoop(ctx1, headers, useHuffman, [acrH2HpackIntEncode(pend, 32n, 5n)]);
    }
  }

  /** Error detail for a decoded header list past acr-h2-max-header-list. */
  // local
  function hpackListErr(): string {
    return "HPACK decoded header list exceeds acr-h2-max-header-list";
  }

  /**
   * Decode an HPACK string literal (raw or Huffman-coded) starting at pos in block, failing closed
   * before slicing or decoding once its decoded length would exceed budget bytes.
   */
  // local
  function hpackDecodeStr(ht: H2HuffTable, block: string, pos: bigint, budget: bigint): HpackStrRes {
    const blen = al_len(block);
    if ((pos >= blen)) {
      return HpackStrErr("truncated HPACK string");
    } else if ((budget < 0n)) {
      return HpackStrErr(hpackListErr());
    } else {
      const isHuff = al_bool((!((al_at(block, pos) & 128n) === 0n)));
      const __xar_m = acrH2HpackIntDecode(block, pos, 7n);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntErr")) {
        const detail = __xar_m.detail;
        return HpackStrErr(detail);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntOk")) {
        const slen = __xar_m.val;
        const p1 = __xar_m.nextPos;
        if ((al_wrap((p1 + slen)) > blen)) {
          return HpackStrErr("HPACK string exceeds header block");
        } else if ((!al_truthy(isHuff))) {
          if ((slen > budget)) {
            return HpackStrErr(hpackListErr());
          } else {
            return HpackStrOk(al_sub(block, p1, al_wrap((p1 + slen))), al_wrap((p1 + slen)));
          }
        } else if ((al_wrap((slen * 8n)) > al_wrap((al_wrap((budget * 30n)) + 7n)))) {
          return HpackStrErr(hpackListErr());
        } else {
          return huffDecodeBounded(ht, block, p1, al_wrap((p1 + slen)), budget);
        }
      }
      return null;
    }
  }

  /** Remaining decoded bytes available to the next field's name and value under the list bound. */
  // local
  function hpackFieldBudget(used: bigint): bigint {
    return al_wrap((al_wrap((acrH2MaxHeaderList() - used)) - 32n));
  }

  /** Decode literal header field name+value (incremental, without-indexing, or never-indexed). */
  // local
  function hpackDecodeLiteral(ctx: HpackCtx, block: string, pos: bigint, prefixBits: bigint, doIndex: boolean, acc: readonly [string, string][], used: bigint): HpackDecodeRes {
    const ht = hpackctxHuff(ctx);
    const __xar_m = acrH2HpackIntDecode(block, pos, prefixBits);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntErr")) {
      const detail = __xar_m.detail;
      return HpackErr(detail);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntOk")) {
      const nameIdx = __xar_m.val;
      const p1 = __xar_m.nextPos;
      if ((nameIdx > 0n)) {
        const entry = hpackTableGet(ctx, nameIdx);
        if ((entry === null)) {
          return HpackErr("HPACK literal name index out of bounds");
        } else {
          const __xar_m_2 = hpackDecodeStr(ht, block, p1, al_wrap((hpackFieldBudget(used) - al_len(head(entry)))));
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "HpackStrErr")) {
            const detail = __xar_m_2.detail;
            return HpackErr(detail);
          }
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "HpackStrOk")) {
            const val = __xar_m_2.val;
            const p2 = __xar_m_2.nextPos;
            return hpackDecodeInsertEmit(ctx, block, p2, head(entry), val, doIndex, acc, used);
          }
          return null;
        }
      } else {
        const __xar_m_2 = hpackDecodeStr(ht, block, p1, hpackFieldBudget(used));
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "HpackStrErr")) {
          const detail = __xar_m_2.detail;
          return HpackErr(detail);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "HpackStrOk")) {
          const name = __xar_m_2.val;
          const p2 = __xar_m_2.nextPos;
          const __xar_m_3 = hpackDecodeStr(ht, block, p2, al_wrap((hpackFieldBudget(used) - al_len(name))));
          if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "HpackStrErr")) {
            const detail = __xar_m_3.detail;
            return HpackErr(detail);
          }
          if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "HpackStrOk")) {
            const val = __xar_m_3.val;
            const p3 = __xar_m_3.nextPos;
            return hpackDecodeInsertEmit(ctx, block, p3, name, val, doIndex, acc, used);
          }
          return null;
        }
        return null;
      }
    }
    return null;
  }

  /**
   * Check one decoded literal against the header list bound before any dynamic table insertion,
   * then index it (when do-index) and append it.
   */
  // local
  function hpackDecodeInsertEmit(ctx: HpackCtx, block: string, pos: bigint, name: string, val: string, doIndex: boolean, acc: readonly [string, string][], used: bigint): HpackDecodeRes {
    if ((al_wrap((used + hpackEntrySize(name, val))) > acrH2MaxHeaderList())) {
      return HpackErr(hpackListErr());
    } else {
      return hpackDecodeEmit((al_truthy(doIndex) ? hpackInsert(ctx, name, val) : ctx), block, pos, al_len(block), name, val, acc, used);
    }
  }

  /**
   * Decoded header list bound (RFC 7541 Section 4.1 sizes: name + value + 32 per field). Indexed
   * references to one large dynamic entry would otherwise expand a 256 KiB block into gigabytes of
   * repeated fields (an HPACK bomb), so decoding fails closed past this many bytes.
   */
  export function acrH2MaxHeaderList(): bigint {
    return 65536n;
  }

  /** Append one decoded field, failing closed once the decoded header list exceeds its bound. */
  // local
  function hpackDecodeEmit(ctx: HpackCtx, block: string, pos: bigint, blen: bigint, name: string, val: string, acc: readonly [string, string][], used: bigint): HpackDecodeRes {
    const used1 = al_wrap((used + hpackEntrySize(name, val)));
    if ((used1 > acrH2MaxHeaderList())) {
      return HpackErr(hpackListErr());
    } else {
      return hpackDecodeLoop(ctx, block, pos, blen, null, cons(cons(name, val), acc), used1);
    }
  }

  /**
   * Decode an HPACK header block byte-by-byte, enforcing RFC 7541 rules, size update placement, and
   * the acr-h2-max-header-list budget (used) that bounds dynamic-table bombs before they allocate.
   */
  // local
  function hpackDecodeLoop(ctx: HpackCtx, block: string, pos: bigint, blen: bigint, allowSizeUpd: boolean, acc: readonly [string, string][], used: bigint): HpackDecodeRes {
    if ((pos >= blen)) {
      return HpackOk(reverse(acc), ctx);
    } else {
      const b = al_at(block, pos);
      if ((!((b & 128n) === 0n))) {
        const __xar_m = acrH2HpackIntDecode(block, pos, 7n);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntErr")) {
          const detail = __xar_m.detail;
          return HpackErr(detail);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntOk")) {
          const idx = __xar_m.val;
          const p1 = __xar_m.nextPos;
          const entry = hpackTableGet(ctx, idx);
          if ((entry === null)) {
            return HpackErr("HPACK indexed field out of bounds");
          } else {
            return hpackDecodeEmit(ctx, block, p1, blen, head(entry), tail(entry), acc, used);
          }
        }
        return null;
      } else if ((!((b & 64n) === 0n))) {
        return hpackDecodeLiteral(ctx, block, pos, 6n, true, acc, used);
      } else if ((!((b & 32n) === 0n))) {
        if ((!al_truthy(allowSizeUpd))) {
          return HpackErr("HPACK dynamic table size update after header field");
        } else {
          const __xar_m = acrH2HpackIntDecode(block, pos, 5n);
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntErr")) {
            const detail = __xar_m.detail;
            return HpackErr(detail);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackIntOk")) {
            const nsz = __xar_m.val;
            const p1 = __xar_m.nextPos;
            if ((nsz > hpackctxProtoMaxSize(ctx))) {
              return HpackErr("HPACK dynamic table size update exceeds protocol max");
            } else {
              return hpackDecodeLoop(acrH2HpackSetMaxSize(ctx, nsz), block, p1, blen, true, acc, used);
            }
          }
          return null;
        }
      } else {
        return hpackDecodeLiteral(ctx, block, pos, 4n, null, acc, used);
      }
    }
  }

  /** Decode an RFC 7541 HPACK header block, returning HpackOk(headers, updated-ctx) or HpackErr. */
  export function acrH2HpackDecode(ctx: HpackCtx, block: string): HpackDecodeRes {
    return hpackDecodeLoop(ctx, block, 0n, al_len(block), true, null, 0n);
  }

  /** Wrap a lib/acr_net.aln TCP socket descriptor in a pluggable H2Transport. */
  export function acrH2TcpTransport(fd: bigint): H2Transport {
    return H2TcpTransport(fd);
  }

  /**
   * Actor loop backing a closure-based pluggable H2Transport; only the owns-close actor invokes cfn
   * so the underlying descriptor is closed exactly once.
   */
  // local
  /** @caps (!io !actors !dyn) */
  function h2ClosureTrLoop(rfn: ((a0: bigint, a1: bigint) => string | null), wfn: ((a0: string, a1: bigint) => bigint | null), cfn: (() => boolean), ownsClose: boolean): string {
    const tself = self();
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2TrRead")) {
      const replyTo = __xar_msg.replyTo;
      const maxBytes = __xar_msg.maxBytes;
      const timeoutMs = __xar_msg.timeoutMs;
      send(replyTo, H2TrReadRes(tself, rfn(maxBytes, timeoutMs)));
      return h2ClosureTrLoop(rfn, wfn, cfn, ownsClose);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2TrWrite")) {
      const replyTo = __xar_msg.replyTo;
      const data = __xar_msg.data;
      const timeoutMs = __xar_msg.timeoutMs;
      send(replyTo, H2TrWriteRes(tself, wfn(data, timeoutMs)));
      return h2ClosureTrLoop(rfn, wfn, cfn, ownsClose);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2TrClose")) {
      const replyTo = __xar_msg.replyTo;
      send(replyTo, H2TrCloseRes(tself, (al_truthy(ownsClose) ? cfn() : true)));
      return sym("closed");
    }
    return null;
  }

  /** Construct a full-duplex pluggable H2Transport from read, write, and close closures (e.g. TLS 1.3 ALPN h2). */
  /** @caps (!io !actors !dyn) */
  export function acrH2MakeTransport(rfn: ((a0: bigint, a1: bigint) => string | null), wfn: ((a0: string, a1: bigint) => bigint | null), cfn: (() => boolean)): H2Transport {
    const rActor = spawn(
      (() => {
        return h2ClosureTrLoop(rfn, wfn, cfn, null);
      }),
      null
    );
    const wActor = spawn(
      (() => {
        return h2ClosureTrLoop(rfn, wfn, cfn, true);
      }),
      null
    );
    return H2ActorTransport(rActor, wActor);
  }

  /** Perform one read on H2Transport tr; a negative timeout-ms waits indefinitely (idle connections). */
  // local
  /** @caps (!io !actors) */
  function transportRead(tr: H2Transport, maxBytes: bigint, timeoutMs: bigint): string | null {
    const __xar_m = tr;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2TcpTransport")) {
      const fd = __xar_m.fd;
      return net.acrTcpReadOpt(fd, maxBytes, timeoutMs);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ActorTransport")) {
      const reader = __xar_m.reader;
      const _writer = __xar_m.writer;
      const me = self();
      send(reader, H2TrRead(me, maxBytes, timeoutMs));
      if ((timeoutMs < 0n)) {
        const __xar_msg = recv(); // recv-match
        if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2TrReadRes")) {
          const from = __xar_msg.from;
          const data = __xar_msg.data;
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
      } else {
        const __xar_msg = recvTimeout(al_wrap((timeoutMs + 5000n))); // recv-match
        if (__xar_msg === null) {
          return null;
        } else {
          const __xar_m_2 = __xar_msg[1];
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "H2TrReadRes")) {
            const from = __xar_m_2.from;
            const data = __xar_m_2.data;
            if (al_equal(from, reader)) {
              return data;
            }
          }
          if ((isPair(__xar_m_2) && (head(__xar_m_2) === sym("down")) && (isPair(tail(__xar_m_2)) && true && (isPair(tail(tail(__xar_m_2))) && true && (tail(tail(tail(__xar_m_2))) === null))))) {
            const p = head(tail(__xar_m_2));
            if (al_equal(p, reader)) {
              return null;
            }
          }
          return null;
        }
      }
    }
    return null;
  }

  /**
   * Monitor an actor-backed transport's read actor once per frame-reader actor, so a read actor that
   * exits on close (before answering a pending read) wakes the indefinitely blocked reader.
   */
  // local
  /** @caps !actors */
  function transportWatch(tr: H2Transport): boolean {
    const __xar_m = tr;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ActorTransport")) {
      const reader = __xar_m.reader;
      const _writer = __xar_m.writer;
      monitor(reader);
      return true;
    }
    return null;
  }

  /** Perform one write on H2Transport tr. */
  // local
  /** @caps (!io !actors) */
  function transportWrite(tr: H2Transport, data: string, timeoutMs: bigint): bigint | null {
    const __xar_m = tr;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2TcpTransport")) {
      const fd = __xar_m.fd;
      return net.acrTcpWriteOpt(fd, data, timeoutMs);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ActorTransport")) {
      const _reader = __xar_m.reader;
      const writer = __xar_m.writer;
      const me = self();
      send(writer, H2TrWrite(me, data, timeoutMs));
      const __xar_msg = recvTimeout(al_wrap((fxMax(timeoutMs, 0n) + 5000n))); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m_2 = __xar_msg[1];
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "H2TrWriteRes")) {
          const from = __xar_m_2.from;
          const wrote = __xar_m_2.wrote;
          if (al_equal(from, writer)) {
            return wrote;
          }
        }
        return null;
      }
    }
    return null;
  }

  /** Close H2Transport tr: the writer actor closes the descriptor, then the reader is told to exit. */
  // local
  /** @caps (!io !actors) */
  function transportClose(tr: H2Transport): boolean {
    const __xar_m = tr;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2TcpTransport")) {
      const fd = __xar_m.fd;
      return net.acrTcpClose(fd);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ActorTransport")) {
      const reader = __xar_m.reader;
      const writer = __xar_m.writer;
      const me = self();
      send(writer, H2TrClose(me));
      const ok = (() => {
        const __xar_msg = recvTimeout(5000n); // recv-match
        if (__xar_msg === null) {
          return null;
        } else {
          const __xar_m_2 = __xar_msg[1];
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "H2TrCloseRes")) {
            const from = __xar_m_2.from;
            const res = __xar_m_2.ok;
            if (al_equal(from, writer)) {
              return res;
            }
          }
          return null;
        }
      })();
      send(reader, H2TrClose(me));
      return ok;
    }
    return null;
  }

  /** Write all bytes of data to tr, returning t on full write or nil on error/EOF. */
  // local
  /** @caps (!io !actors) */
  function transportWriteAll(tr: H2Transport, data: string, timeoutMs: bigint): boolean {
    const n = al_len(data);
    if ((n === 0n)) {
      return true;
    } else {
      const wrote = transportWrite(tr, data, timeoutMs);
      if ((wrote === null)) {
        return null;
      } else if ((wrote <= 0n)) {
        return null;
      } else if ((wrote >= n)) {
        return true;
      } else {
        return transportWriteAll(tr, al_sub(data, wrote, n), timeoutMs);
      }
    }
  }

  /** Read exact byte count need from tr starting with buffered bytes buf. */
  // local
  /** @caps (!io !actors) */
  function transportReadExact(tr: H2Transport, buf: string, need: bigint, timeoutMs: bigint): H2ExactRes {
    const blen = al_len(buf);
    if ((blen >= need)) {
      return H2ExactOk(al_sub(buf, 0n, need), ((blen === need) ? "" : al_sub(buf, need, blen)));
    } else {
      const ask = fxMax(4096n, al_wrap((need - blen)));
      const chunk = transportRead(tr, ask, timeoutMs);
      if (((chunk === null) || (al_len(chunk) === 0n))) {
        return H2ExactEof();
      } else {
        return transportReadExact(tr, (buf + chunk), need, timeoutMs);
      }
    }
  }

  /** Build a typed HTTP/2 response map with :status, :headers, and :body. */
  export function acrH2Response(status: bigint, headers: ReadonlyMap<string, string>, body: string): H2RespMap {
    const m0 = new Map([[sym(":status"), H2VInt(status)]]);
    const m1 = mapPut(m0, sym(":headers"), H2VHdrs(headers));
    const m2 = mapPut(m1, sym(":body"), H2VStr(body));
    return m2;
  }

  /** Extract a string field from an H2Val map, returning fallback if missing or wrong tag. */
  // local
  function h2MapStr(m: ReadonlyMap<string, H2Val>, k: string, fallback: string): string {
    if (m.has(k)) {
      const __xar_m = m.get(k);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2VStr")) {
        const v = __xar_m.v;
        return v;
      }
      return fallback;
    } else {
      return fallback;
    }
  }

  /** Extract an integer field from an H2Val map, returning fallback if missing or wrong tag. */
  // local
  function h2MapI64(m: ReadonlyMap<string, H2Val>, k: string, fallback: bigint): bigint {
    if (m.has(k)) {
      const __xar_m = m.get(k);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2VInt")) {
        const v = __xar_m.v;
        return v;
      }
      return fallback;
    } else {
      return fallback;
    }
  }

  /** Extract a string-to-string header map from an H2Val map, returning empty map if missing. */
  // local
  function h2MapHdrs(m: ReadonlyMap<string, H2Val>, k: string): ReadonlyMap<string, string> {
    if (m.has(k)) {
      const __xar_m = m.get(k);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2VHdrs")) {
        const v = __xar_m.v;
        return v;
      }
      return new Map();
    } else {
      return new Map();
    }
  }

  /** Return the :method string from an HTTP/2 request map. */
  export function acrH2ReqMethod(req: H2ReqMap): string {
    return h2MapStr(req, sym(":method"), "");
  }

  /** Return the :path string from an HTTP/2 request map. */
  export function acrH2ReqPath(req: H2ReqMap): string {
    return h2MapStr(req, sym(":path"), "/");
  }

  /** Return the :scheme string from an HTTP/2 request map. */
  export function acrH2ReqScheme(req: H2ReqMap): string {
    return h2MapStr(req, sym(":scheme"), "http");
  }

  /** Return the :authority string from an HTTP/2 request map. */
  export function acrH2ReqAuthority(req: H2ReqMap): string {
    return h2MapStr(req, sym(":authority"), "");
  }

  /** Return the :headers map from an HTTP/2 request map. */
  export function acrH2ReqHeaders(req: H2ReqMap): ReadonlyMap<string, string> {
    return h2MapHdrs(req, sym(":headers"));
  }

  /** Return the :body string from an HTTP/2 request map. */
  export function acrH2ReqBody(req: H2ReqMap): string {
    return h2MapStr(req, sym(":body"), "");
  }

  /** Return the :status code from an HTTP/2 response map. */
  export function acrH2RespStatus(resp: H2RespMap): bigint {
    return h2MapI64(resp, sym(":status"), 200n);
  }

  /** Return the :headers map from an HTTP/2 response map. */
  export function acrH2RespHeaders(resp: H2RespMap): ReadonlyMap<string, string> {
    return h2MapHdrs(resp, sym(":headers"));
  }

  /** Return the :body string from an HTTP/2 response map. */
  export function acrH2RespBody(resp: H2RespMap): string {
    return h2MapStr(resp, sym(":body"), "");
  }

  /** Return the request trailer fields (kept apart from :headers so trailers never override them). */
  export function acrH2ReqTrailers(req: H2ReqMap): ReadonlyMap<string, string> {
    return h2MapHdrs(req, sym(":trailers"));
  }

  /** Build an HTTP/2 request map from decoded pseudo-headers, regular headers, trailers, and body. */
  // local
  function makeReqMap(method: string, path: string, scheme: string, authority: string, headers: ReadonlyMap<string, string>, trailers: ReadonlyMap<string, string>, body: string): H2ReqMap {
    const m0 = new Map([[sym(":method"), H2VStr(method)]]);
    const m1 = mapPut(m0, sym(":path"), H2VStr(path));
    const m2 = mapPut(m1, sym(":scheme"), H2VStr(scheme));
    const m3 = mapPut(m2, sym(":authority"), H2VStr(authority));
    const m4 = mapPut(m3, sym(":headers"), H2VHdrs(headers));
    const m5 = mapPut(m4, sym(":trailers"), H2VHdrs(trailers));
    const m6 = mapPut(m5, sym(":body"), H2VStr(body));
    return m6;
  }

  /** Return the default receive body bound (16 MiB) applied by servers and clients. */
  export function acrH2DefaultMaxBody(): bigint {
    return 16777216n;
  }

  /**
   * Aggregate request-body bytes one connection may buffer across all of its streams before the server
   * withholds connection-level WINDOW_UPDATE credit (16 MiB), so unread uploads cannot grow unbounded.
   */
  export function acrH2MaxConnBuffer(): bigint {
    return 16777216n;
  }

  /**
   * Control replies (PING ACK / SETTINGS ACK) a coordinator may hand to its writer before the writer
   * has flushed them. Past this the peer is flooding faster than the socket drains: GOAWAY
   * ENHANCE_YOUR_CALM (0x0b) and close instead of queueing without bound.
   */
  export function acrH2MaxPendingCtl(): bigint {
    return 128n;
  }

  /**
   * PING and SETTINGS frames one connection may send in total; a keep-alive peer needs a handful, so a
   * flood past this earns GOAWAY ENHANCE_YOUR_CALM even when it drains every answer.
   */
  export function acrH2MaxCtlFrames(): bigint {
    return 1024n;
  }

  /**
   * Frames a reader actor may push to its coordinator before waiting for credit, and the batch size the
   * coordinator refills after consuming. The window bounds the coordinator's mailbox under any flood.
   */
  export function acrH2ReaderWindow(): bigint {
    return 64n;
  }

  /** Frames a coordinator consumes before granting the reader another batch of credit. */
  // local
  function readerRefill(): bigint {
    return 32n;
  }

  /** Check field-name bytes from i: no control/space/DEL/non-ASCII, uppercase, or colon. */
  // local
  function hdrNameOkLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else {
      const c = al_at(s, i);
      if (((c <= 32n) || (c >= 127n) || ((c >= 65n) && (c <= 90n)) || (c === 58n))) {
        return null;
      } else {
        return hdrNameOkLoop(s, al_wrap((i + 1n)), n);
      }
    }
  }

  /** Return t when name is a valid lowercase field name, or a pseudo-header with a valid suffix. */
  // local
  function hdrNameOk(name: string): boolean {
    const n = al_len(name);
    if ((n === 0n)) {
      return null;
    } else if ((al_at(name, 0n) === 58n)) {
      return ((n > 1n) ? hdrNameOkLoop(name, 1n, n) : null);
    } else {
      return hdrNameOkLoop(name, 0n, n);
    }
  }

  /** Check field-value bytes from i for NUL, CR, or LF. */
  // local
  function hdrValueOkLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else {
      const c = al_at(s, i);
      if (((c === 0n) || (c === 10n) || (c === 13n))) {
        return null;
      } else {
        return hdrValueOkLoop(s, al_wrap((i + 1n)), n);
      }
    }
  }

  /** Return t for space or horizontal tab. */
  // local
  function hdrWsP(c: bigint): boolean {
    return (al_bool((c === 32n)) || al_bool((c === 9n)));
  }

  /** Return t when a field value has no NUL/CR/LF and no leading or trailing whitespace. */
  // local
  function hdrValueOk(v: string): boolean {
    const n = al_len(v);
    if ((n === 0n)) {
      return true;
    } else {
      return (
        (!(al_truthy(hdrWsP(al_at(v, 0n)))))
          ? ((!(al_truthy(hdrWsP(al_at(v, al_wrap((n - 1n))))))) ? hdrValueOkLoop(v, 0n, n) : null)
          : null
      );
    }
  }

  /** Return t for connection-specific fields that RFC 9113 Section 8.2.2 forbids in HTTP/2. */
  // local
  function connSpecificHdrP(k: string): boolean {
    return (
      al_equal(k, "connection") ||
      (
        al_equal(k, "transfer-encoding") ||
        (al_equal(k, "keep-alive") || (al_equal(k, "proxy-connection") || al_equal(k, "upgrade")))
      )
    );
  }

  /** Parse a 3-digit :status value into 100..599, or -1 when malformed. */
  // local
  function parseStatus(v: string): bigint {
    if ((!(al_len(v) === 3n))) {
      return -1n;
    } else {
      const n = parseDec(v);
      if (((n >= 100n) && (n <= 599n))) {
        return n;
      } else {
        return -1n;
      }
    }
  }

  /**
   * Separator for a repeated regular field: cookie joins with "; " (RFC 9113 Section 8.2.3), set-cookie
   * joins with LF (never valid inside a value, so the split is lossless), and others join with ", ".
   */
  // local
  function hdrJoinSep(k: string): string {
    if (al_equal(k, "cookie")) {
      return "; ";
    } else if (al_equal(k, "set-cookie")) {
      return "\n";
    } else {
      return ", ";
    }
  }

  /** Record one regular field value, newest first, so repeated fields are joined once (linear time). */
  // local
  function hdrFragAdd(frags: ReadonlyMap<string, readonly string[]>, k: string, v: string): ReadonlyMap<string, readonly string[]> {
    return mapPut(frags, k, cons(v, (frags.has(k) ? frags.get(k) : null)));
  }

  /** Join each field's collected values once with its separator into the regular header map. */
  // local
  function hdrJoinFrags(frags: ReadonlyMap<string, readonly string[]>, keys: readonly string[], hdrs: ReadonlyMap<string, string>): ReadonlyMap<string, string> {
    if ((keys === null)) {
      return hdrs;
    } else {
      const k = head(keys);
      return hdrJoinFrags(frags, tail(keys), mapPut(hdrs, k, stringJoin(reverse(frags.get(k)), hdrJoinSep(k))));
    }
  }

  /** Return ph marked malformed with detail. */
  // local
  function phFail(ph: H2ParsedHeaders, detail: string): H2ParsedHeaders {
    return h2parsedheadersWithErr(ph, detail);
  }

  /** Record one request pseudo-header, rejecting unknown names (mode 0 only). */
  // local
  function phSetReqPseudo(ph: H2ParsedHeaders, k: string, v: string): H2ParsedHeaders {
    if (al_equal(k, ":method")) {
      return h2parsedheadersWithMethod(ph, v);
    } else if (al_equal(k, ":path")) {
      return h2parsedheadersWithPath(ph, v);
    } else if (al_equal(k, ":scheme")) {
      return h2parsedheadersWithScheme(ph, v);
    } else if (al_equal(k, ":authority")) {
      return h2parsedheadersWithAuthority(ph, v);
    } else {
      return phFail(ph, ("unknown request pseudo-header " + k));
    }
  }

  /** Record one content-length field, rejecting malformed or conflicting duplicates. */
  // local
  function phAddClen(ph: H2ParsedHeaders, v: string): H2ParsedHeaders {
    const n = parseDec(v);
    const old = h2parsedheadersClen(ph);
    if ((n < 0n)) {
      return phFail(ph, "invalid content-length");
    } else if (((old >= 0n) && (!(old === n)))) {
      return phFail(ph, "conflicting content-length");
    } else if ((old >= 0n)) {
      return ph;
    } else {
      return h2parsedheadersWithHeaders(
        h2parsedheadersWithClen(ph, n),
        mapPut(h2parsedheadersHeaders(ph), "content-length", v)
      );
    }
  }

  /** Validate header pairs in order for mode 0 (request), 1 (response), or 2 (trailers). */
  // local
  function parseHdrLoop(pairs: readonly [string, string][], mode: bigint, seenReg: boolean, seen: ReadonlyMap<string, boolean>, ph: H2ParsedHeaders, frags: ReadonlyMap<string, readonly string[]>): H2ParsedHeaders {
    if ((!(al_equal(h2parsedheadersErr(ph), "")))) {
      return ph;
    } else if ((pairs === null)) {
      return finishParsedHeaders(h2parsedheadersWithHeaders(ph, hdrJoinFrags(frags, mapKeys(frags), h2parsedheadersHeaders(ph))), mode, seen);
    } else {
      const k = head(head(pairs));
      const v = tail(head(pairs));
      const rest = tail(pairs);
      if ((!al_truthy(hdrNameOk(k)))) {
        return phFail(ph, "invalid header field name");
      } else if ((!al_truthy(hdrValueOk(v)))) {
        return phFail(ph, ("invalid header field value for " + k));
      } else if ((al_at(k, 0n) === 58n)) {
        if (al_truthy(seenReg)) {
          return phFail(ph, "pseudo-header after regular header");
        } else if ((mode === 2n)) {
          return phFail(ph, "pseudo-header in trailers");
        } else if (seen.has(k)) {
          return phFail(ph, ("duplicate pseudo-header " + k));
        } else if ((mode === 1n)) {
          if (al_equal(k, ":status")) {
            return parseHdrLoop(rest, mode, null, mapPut(seen, k, true), h2parsedheadersWithStatus(ph, parseStatus(v)), frags);
          } else {
            return phFail(ph, ("unknown response pseudo-header " + k));
          }
        } else {
          return parseHdrLoop(rest, mode, null, mapPut(seen, k, true), phSetReqPseudo(ph, k, v), frags);
        }
      } else if (al_truthy(connSpecificHdrP(k))) {
        return phFail(ph, ("connection-specific header " + k));
      } else if ((al_equal(k, "te") && (!(al_equal(v, "trailers"))))) {
        return phFail(ph, "TE other than trailers");
      } else if (al_equal(k, "content-length")) {
        return parseHdrLoop(rest, mode, true, seen, phAddClen(ph, v), frags);
      } else {
        return parseHdrLoop(rest, mode, true, seen, ph, hdrFragAdd(frags, k, v));
      }
    }
  }

  /**
   * Apply the required pseudo-header rules once all fields of a block were validated, joining any
   * repeated field exactly once.
   */
  // local
  function finishParsedHeaders(ph: H2ParsedHeaders, mode: bigint, seen: ReadonlyMap<string, boolean>): H2ParsedHeaders {
    const method = h2parsedheadersMethod(ph);
    if ((mode === 1n)) {
      if ((h2parsedheadersStatus(ph) < 100n)) {
        return phFail(ph, "missing or invalid :status");
      } else {
        return ph;
      }
    } else if ((mode === 2n)) {
      return ph;
    } else if (((!seen.has(":method")) || (al_len(method) === 0n))) {
      return phFail(ph, "missing :method");
    } else if (al_equal(method, "CONNECT")) {
      if ((seen.has(":scheme") || seen.has(":path") || (al_len(h2parsedheadersAuthority(ph)) === 0n))) {
        return phFail(ph, "malformed CONNECT request");
      } else {
        return ph;
      }
    } else if (((!seen.has(":scheme")) || (!seen.has(":path")))) {
      return phFail(ph, "missing :scheme or :path");
    } else if (((al_len(h2parsedheadersPath(ph)) === 0n) || (al_len(h2parsedheadersScheme(ph)) === 0n))) {
      return phFail(ph, "empty :path or :scheme");
    } else {
      return ph;
    }
  }

  /** Validate a decoded header block for mode 0 (request), 1 (response), or 2 (trailers). */
  // local
  function parseHeaderBlock(pairs: readonly [string, string][], mode: bigint): H2ParsedHeaders {
    return parseHdrLoop(pairs, mode, null, new Map(), makeH2parsedheaders("", "", "", "", "", -1n, new Map(), -1n), new Map());
  }

  /** Split s on LF bytes from i into a reversed list of pieces. */
  // local
  function splitLfLoop(s: string, i: bigint, start: bigint, n: bigint, acc: readonly string[]): readonly string[] {
    if ((i >= n)) {
      return cons(al_sub(s, start, n), acc);
    } else if ((al_at(s, i) === 10n)) {
      return splitLfLoop(s, al_wrap((i + 1n)), al_wrap((i + 1n)), n, cons(al_sub(s, start, i), acc));
    } else {
      return splitLfLoop(s, al_wrap((i + 1n)), start, n, acc);
    }
  }

  /** Append (name . value) pairs for each valid value piece onto acc (reversed order). */
  // local
  function pushHdrValues(name: string, vals: readonly string[], acc: readonly [string, string][]): readonly [string, string][] {
    if ((vals === null)) {
      return acc;
    } else {
      return pushHdrValues(name, tail(vals), (al_truthy(hdrValueOk(head(vals))) ? cons(cons(name, head(vals)), acc) : acc));
    }
  }

  /**
   * Convert a regular header map into lowercased HPACK (name . value) pairs: connection-specific,
   * pseudo, and malformed names are dropped, set-cookie is split on LF into separate fields, and
   * values containing NUL/CR/LF are dropped so handlers can never inject header lines.
   */
  // local
  function mapToHeaderPairs(m: ReadonlyMap<string, string>, keys: readonly string[], acc: readonly [string, string][]): readonly [string, string][] {
    if ((keys === null)) {
      return reverse(acc);
    } else {
      const k = head(keys);
      const kl = stringDowncase(k);
      const v = m.get(k);
      if (((!al_truthy(hdrNameOk(kl))) ||
        (al_at(kl, 0n) === 58n) ||
        al_truthy(connSpecificHdrP(kl)) ||
        (al_equal(kl, "te") && (!(al_equal(v, "trailers")))))) {
        return mapToHeaderPairs(m, tail(keys), acc);
      } else if (al_equal(kl, "set-cookie")) {
        return mapToHeaderPairs(m, tail(keys), pushHdrValues(kl, reverse(splitLfLoop(v, 0n, 0n, al_len(v), null)), acc));
      } else {
        return mapToHeaderPairs(m, tail(keys), pushHdrValues(kl, [v], acc));
      }
    }
  }

  /** Emit an HPACK header block split across HEADERS and CONTINUATION frames per peer-max-frame. */
  // local
  /** @caps (!io !actors) */
  function writeHeaderBlock(tr: H2Transport, sid: bigint, hblock: string, off: bigint, maxFrame: bigint, endStream: boolean, first: boolean): boolean {
    const hlen = al_len(hblock);
    const rem = al_wrap((hlen - off));
    const take = fxMin(rem, maxFrame);
    const isLast = al_bool((al_wrap((off + take)) >= hlen));
    const chunk = al_sub(hblock, off, al_wrap((off + take)));
    const ftype = (al_truthy(first) ? 1n : 9n);
    const fEs = ((al_truthy(first) && al_truthy(endStream)) ? 1n : 0n);
    const fEh = (al_truthy(isLast) ? 4n : 0n);
    const wire = acrH2EncodeFrame(ftype, (fEs | fEh), sid, chunk);
    if ((!(al_truthy(transportWriteAll(tr, wire, 15000n))))) {
      return null;
    } else if (al_truthy(isLast)) {
      return true;
    } else {
      return writeHeaderBlock(tr, sid, hblock, al_wrap((off + take)), maxFrame, endStream, null);
    }
  }

  /** Remove all pending outbound DATA entries belonging to stream sid. */
  // local
  function dropPendingStream(xs: readonly H2PendingData[], sid: bigint, acc: readonly H2PendingData[]): readonly H2PendingData[] {
    if ((xs === null)) {
      return reverse(acc);
    } else {
      const p = head(xs);
      if ((h2pendingdataSid(p) === sid)) {
        return dropPendingStream(tail(xs), sid, acc);
      } else {
        return dropPendingStream(tail(xs), sid, cons(p, acc));
      }
    }
  }

  /** Adjust every open per-stream send window by delta when peer SETTINGS_INITIAL_WINDOW_SIZE changes. */
  // local
  function adjustStreamWins(swins: ReadonlyMap<bigint, bigint>, ks: readonly bigint[], delta: bigint): ReadonlyMap<bigint, bigint> {
    if ((ks === null)) {
      return swins;
    } else {
      const sid = head(ks);
      return adjustStreamWins(mapPut(swins, sid, al_wrap((swins.get(sid) + delta))), tail(ks), delta);
    }
  }

  /** Return t when any stream send window exceeds the 2^31 - 1 maximum (RFC 9113 Section 6.9.2). */
  // local
  function streamWinsOverflowP(swins: ReadonlyMap<bigint, bigint>, ks: readonly bigint[]): boolean {
    if ((ks === null)) {
      return null;
    } else if ((swins.get(head(ks)) > 2147483647n)) {
      return true;
    } else {
      return streamWinsOverflowP(swins, tail(ks));
    }
  }

  /** Notify the owning coordinator that the writer finished sending (kind 0) or reset (kind 1) sid. */
  // local
  /** @caps !actors */
  function writerNotify(ws: H2WState, sid: bigint, kind: bigint): boolean {
    const so = h2wstateSrvOwner(ws);
    const co = h2wstateCliOwner(ws);
    if ((!(so === null))) {
      send(so, H2SrvWriterEv(sid, kind));
    }
    if ((!(co === null))) {
      send(co, H2CliWriterEv(sid, kind));
    }
    return true;
  }

  /** Tell the owning coordinator that one control reply left the writer, returning its credit. */
  // local
  /** @caps !actors */
  function writerCtlAck(ws: H2WState): boolean {
    const so = h2wstateSrvOwner(ws);
    const co = h2wstateCliOwner(ws);
    if ((!(so === null))) {
      send(so, H2SrvCtlAck());
    }
    if ((!(co === null))) {
      send(co, H2CliCtlAck());
    }
    return true;
  }

  /** Close the transport exactly once (waking the reader) and drop all send state. */
  // local
  /** @caps (!io !actors) */
  function writerFail(ws: H2WState): H2WState {
    if (al_truthy(h2wstateClosed(ws))) {
      return ws;
    } else {
      transportClose(h2wstateTr(ws));
      return makeH2wstate(
        h2wstateTr(ws),
        h2wstateHpack(ws),
        h2wstateConnWin(ws),
        h2wstatePeerInitWin(ws),
        h2wstateMaxFrame(ws),
        new Map(),
        null,
        true,
        h2wstateSrvOwner(ws),
        h2wstateCliOwner(ws)
      );
    }
  }

  /** Write wire bytes unless already closed; a failed write closes the transport via writer-fail. */
  // local
  /** @caps (!io !actors) */
  function writerWrite(ws: H2WState, wire: string, tmo: bigint): H2WState {
    if (al_truthy(h2wstateClosed(ws))) {
      return ws;
    } else if (al_truthy(transportWriteAll(h2wstateTr(ws), wire, tmo))) {
      return ws;
    } else {
      return writerFail(ws);
    }
  }

  /** Forget stream sid: drop its send window (so late responses are discarded) and pending DATA. */
  // local
  function writerDropStream(ws: H2WState, sid: bigint): H2WState {
    return h2wstateWithPending(
      h2wstateWithSwins(ws, mapDel(h2wstateSwins(ws), sid)),
      dropPendingStream(h2wstatePending(ws), sid, null)
    );
  }

  /** Run one round-robin pass over pending DATA, sending up to one frame per unblocked open stream. */
  // local
  /** @caps (!io !actors) */
  function drainPendingPass(ws: H2WState, items: readonly H2PendingData[], kept: readonly H2PendingData[], progressed: boolean): DrainPassRes {
    if (al_truthy(h2wstateClosed(ws))) {
      return makeDrainpassres(ws, null);
    } else if ((items === null)) {
      return makeDrainpassres(h2wstateWithPending(ws, reverse(kept)), progressed);
    } else {
      const item = head(items);
      const sid = h2pendingdataSid(item);
      const swins = h2wstateSwins(ws);
      if ((!swins.has(sid))) {
        return drainPendingPass(ws, tail(items), kept, progressed);
      } else {
        const data = h2pendingdataData(item);
        const off = h2pendingdataOff(item);
        const es = h2pendingdataEndStream(item);
        const rem = al_wrap((al_len(data) - off));
        const swin = swins.get(sid);
        const cwin = h2wstateConnWin(ws);
        const avail = fxMin(fxMin(cwin, swin), fxMin(h2wstateMaxFrame(ws), rem));
        if ((avail <= 0n)) {
          return drainPendingPass(ws, tail(items), cons(item, kept), progressed);
        } else {
          const noff = al_wrap((off + avail));
          const done = al_bool((noff >= al_len(data)));
          const fin = (al_truthy(done) ? es : null);
          const wire = acrH2EncodeFrame(0n, (al_truthy(fin) ? 1n : 0n), sid, al_sub(data, off, noff));
          const ws1 = writerWrite(ws, wire, 15000n);
          if (al_truthy(h2wstateClosed(ws1))) {
            return makeDrainpassres(ws1, null);
          } else {
            const ws2 = h2wstateWithConnWin(ws1, al_wrap((cwin - avail)));
            const ws3 = h2wstateWithSwins(
              ws2,
              (al_truthy(fin) ? mapDel(swins, sid) : mapPut(swins, sid, al_wrap((swin - avail))))
            );
            const kept1 = (al_truthy(done) ? kept : cons(makeH2pendingdata(sid, data, noff, es), kept));
            if (al_truthy(fin)) {
              writerNotify(ws3, sid, 0n);
            }
            return drainPendingPass(ws3, tail(items), kept1, true);
          }
        }
      }
    }
  }

  /** Repeatedly drain pending outbound DATA until all is sent or flow-control windows block. */
  // local
  /** @caps (!io !actors) */
  function drainPendingAll(ws: H2WState): H2WState {
    if ((al_truthy(h2wstateClosed(ws)) || (h2wstatePending(ws) === null) || (h2wstateConnWin(ws) <= 0n))) {
      return ws;
    } else {
      const r = drainPendingPass(ws, h2wstatePending(ws), null, null);
      if (al_truthy(drainpassresProgressed(r))) {
        return drainPendingAll(drainpassresWs(r));
      } else {
        return drainpassresWs(r);
      }
    }
  }

  /**
   * HPACK-encode and emit a header block for sid; an empty body ends the stream, otherwise the body
   * is queued behind the stream's existing send window (kept from pre-response WINDOW_UPDATEs).
   */
  // local
  /** @caps (!io !actors) */
  function writerSendHeaders(ws: H2WState, sid: bigint, pseudo: readonly [string, string][], headers: ReadonlyMap<string, string>, body: string): H2WState {
    const reg = mapToHeaderPairs(headers, mapKeys(headers), null);
    const enc = acrH2HpackEncode(h2wstateHpack(ws), append(pseudo, reg), true);
    const ws1 = h2wstateWithHpack(ws, tail(enc));
    const noBody = al_bool((al_len(body) === 0n));
    const ok = writeHeaderBlock(h2wstateTr(ws1), sid, head(enc), 0n, h2wstateMaxFrame(ws1), noBody, true);
    if ((!al_truthy(ok))) {
      return writerFail(ws1);
    } else if (al_truthy(noBody)) {
      writerNotify(ws1, sid, 0n);
      return h2wstateWithSwins(ws1, mapDel(h2wstateSwins(ws1), sid));
    } else {
      const sw = h2wstateSwins(ws1);
      const sw1 = (sw.has(sid) ? sw : mapPut(sw, sid, h2wstatePeerInitWin(ws1)));
      const pend = append(h2wstatePending(ws1), [makeH2pendingdata(sid, body, 0n, true)]);
      return drainPendingAll(h2wstateWithPending(h2wstateWithSwins(ws1, sw1), pend));
    }
  }

  /**
   * Apply a peer WINDOW_UPDATE: connection overflow is a GOAWAY, stream overflow resets only that
   * stream (notifying the coordinator), and updates for streams the writer no longer tracks are ignored.
   */
  // local
  /** @caps (!io !actors) */
  function writerWindowUpdate(ws: H2WState, sid: bigint, inc: bigint): H2WState {
    const swins = h2wstateSwins(ws);
    if (al_truthy(h2wstateClosed(ws))) {
      return ws;
    } else if ((sid === 0n)) {
      const nw = al_wrap((h2wstateConnWin(ws) + inc));
      if ((nw > 2147483647n)) {
        return writerFail(writerWrite(ws, acrH2FrameGoaway(0n, 3n, "connection window overflow"), 5000n));
      } else {
        return drainPendingAll(h2wstateWithConnWin(ws, nw));
      }
    } else if ((!swins.has(sid))) {
      return ws;
    } else {
      const nw = al_wrap((swins.get(sid) + inc));
      if ((nw > 2147483647n)) {
        const ws1 = writerDropStream(writerWrite(ws, acrH2FrameRstStream(sid, 3n), 5000n), sid);
        writerNotify(ws1, sid, 1n);
        return ws1;
      } else {
        return drainPendingAll(h2wstateWithSwins(ws, mapPut(swins, sid, nw)));
      }
    }
  }

  /**
   * Apply peer SETTINGS to the writer, failing closed with GOAWAY(FLOW_CONTROL_ERROR) when the
   * INITIAL_WINDOW_SIZE delta pushes any open stream window above 2^31 - 1.
   */
  // local
  /** @caps (!io !actors) */
  function writerPeerSettings(ws: H2WState, mf: bigint, iw: bigint, ht: bigint): H2WState {
    if (al_truthy(h2wstateClosed(ws))) {
      return ws;
    } else {
      const delta = al_wrap((iw - h2wstatePeerInitWin(ws)));
      const sw0 = h2wstateSwins(ws);
      const sw1 = ((delta === 0n) ? sw0 : adjustStreamWins(sw0, mapKeys(sw0), delta));
      const ws1 = makeH2wstate(
        h2wstateTr(ws),
        acrH2HpackSetProtoMax(h2wstateHpack(ws), ht),
        h2wstateConnWin(ws),
        iw,
        mf,
        sw1,
        h2wstatePending(ws),
        null,
        h2wstateSrvOwner(ws),
        h2wstateCliOwner(ws)
      );
      if (al_truthy(streamWinsOverflowP(sw1, mapKeys(sw1)))) {
        return writerFail(writerWrite(ws1, acrH2FrameGoaway(0n, 3n, "initial window size overflow"), 5000n));
      } else {
        return drainPendingAll(ws1);
      }
    }
  }

  /** Reply to an optional shutdown waiter. */
  // local
  /** @caps !actors */
  function writerAck(replyTo: Pid<H2WriterAck> | null): boolean {
    if ((!(replyTo === null))) {
      send(replyTo, H2WDone(self()));
    }
    return true;
  }

  /**
   * Dedicated per-connection writer actor owning HPACK encoder, wire writes, and send flow control;
   * any write failure closes the transport exactly once so descriptors never leak.
   */
  // local
  /** @caps (!io !actors) */
  function h2WriterLoop(ws: H2WState): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WSendRaw")) {
      const wire = __xar_msg.wire;
      return h2WriterLoop(writerWrite(ws, wire, 15000n));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WSendCtl")) {
      const wire = __xar_msg.wire;
      const ws1 = writerWrite(ws, wire, 15000n);
      writerCtlAck(ws1);
      return h2WriterLoop(ws1);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WOpenStream")) {
      const sid = __xar_msg.sid;
      if (al_truthy(h2wstateClosed(ws))) {
        return h2WriterLoop(ws);
      } else {
        return h2WriterLoop(h2wstateWithSwins(ws, mapPut(h2wstateSwins(ws), sid, h2wstatePeerInitWin(ws))));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WSendReq")) {
      const sid = __xar_msg.sid;
      const method = __xar_msg.method;
      const path = __xar_msg.path;
      const scheme = __xar_msg.scheme;
      const authority = __xar_msg.authority;
      const headers = __xar_msg.headers;
      const body = __xar_msg.body;
      if (al_truthy(h2wstateClosed(ws))) {
        return h2WriterLoop(ws);
      } else {
        return h2WriterLoop(writerSendHeaders(ws, sid, (
          al_equal(method, "CONNECT")
            ? [cons(":method", method), cons(":authority", authority)]
            : [
              cons(":method", method),
              cons(":scheme", scheme),
              cons(":authority", authority),
              cons(":path", path)
            ]
        ), headers, body));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WSendResp")) {
      const sid = __xar_msg.sid;
      const status = __xar_msg.status;
      const headers = __xar_msg.headers;
      const body = __xar_msg.body;
      if ((al_truthy(h2wstateClosed(ws)) || (!h2wstateSwins(ws).has(sid)))) {
        return h2WriterLoop(ws);
      } else {
        const st = (((status >= 200n) && (status <= 599n)) ? status : 500n);
        return h2WriterLoop(writerSendHeaders(ws, sid, [cons(":status", String(st))], headers, body));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WWindowUpdate")) {
      const sid = __xar_msg.sid;
      const inc = __xar_msg.inc;
      return h2WriterLoop(writerWindowUpdate(ws, sid, inc));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WPeerSettings")) {
      const newMaxFrame = __xar_msg.maxFrame;
      const newInitWin = __xar_msg.initWin;
      const newHdrTbl = __xar_msg.hdrTbl;
      return h2WriterLoop(writerPeerSettings(ws, newMaxFrame, newInitWin, newHdrTbl));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WCancelStream")) {
      const sid = __xar_msg.sid;
      return h2WriterLoop(writerDropStream(ws, sid));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WCancelAndReset")) {
      const sid = __xar_msg.sid;
      const errCode = __xar_msg.errCode;
      return h2WriterLoop(writerDropStream(writerWrite(ws, acrH2FrameRstStream(sid, errCode), 5000n), sid));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WResetIfOpen")) {
      const sid = __xar_msg.sid;
      const errCode = __xar_msg.errCode;
      if (h2wstateSwins(ws).has(sid)) {
        return h2WriterLoop(writerDropStream(writerWrite(ws, acrH2FrameRstStream(sid, errCode), 5000n), sid));
      } else {
        return h2WriterLoop(ws);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WGoAway")) {
      const lastSid = __xar_msg.lastSid;
      const errCode = __xar_msg.errCode;
      const debug = __xar_msg.debug;
      return h2WriterLoop(writerWrite(ws, acrH2FrameGoaway(lastSid, errCode, debug), 3000n));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WGoAwayAndClose")) {
      const lastSid = __xar_msg.lastSid;
      const errCode = __xar_msg.errCode;
      const debug = __xar_msg.debug;
      const replyTo = __xar_msg.replyTo;
      const ws1 = writerWrite(ws, acrH2FrameGoaway(lastSid, errCode, debug), 3000n);
      writerFail(ws1);
      writerAck(replyTo);
      return sym("closed");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2WStop")) {
      const replyTo = __xar_msg.replyTo;
      writerFail(ws);
      writerAck(replyTo);
      return sym("stopped");
    }
    return null;
  }

  /** Read one full validated RFC 9113 frame from tr + buf into a ReadFrameRes record. */
  // local
  /** @caps (!io !actors) */
  function readFrameFromTransport(tr: H2Transport, buf: string, maxFrame: bigint): ReadFrameRes {
    const __xar_m = transportReadExact(tr, buf, 9n, -1n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ExactEof")) {
      return makeReadframeres(sym("eof"), null, 0n, "", "");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ExactOk")) {
      const hdr9 = __xar_m.data;
      const buf1 = __xar_m.rest;
      const plen = readU24Be(hdr9, 0n);
      const ftype = al_at(hdr9, 3n);
      const flags = al_at(hdr9, 4n);
      const sid = readU31Be(hdr9, 5n);
      if ((plen > maxFrame)) {
        return makeReadframeres(sym("err"), null, 6n, "frame exceeds SETTINGS_MAX_FRAME_SIZE", "");
      } else {
        const __xar_m_2 = transportReadExact(tr, buf1, plen, -1n);
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "H2ExactEof")) {
          return makeReadframeres(sym("eof"), null, 0n, "", "");
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "H2ExactOk")) {
          const payload = __xar_m_2.data;
          const buf2 = __xar_m_2.rest;
          const frame = makeH2frame(ftype, flags, sid, payload);
          const verr = validateH2Frame(frame);
          if ((verr === null)) {
            return makeReadframeres(sym("ok"), frame, 0n, "", buf2);
          } else {
            return makeReadframeres(sym("err"), null, head(verr), tail(verr), "");
          }
        }
        return null;
      }
    }
    return null;
  }

  /**
   * Block until the coordinator grants more read credit, returning -1 once it tells this reader to
   * stop. Every coordinator exit path sends that stop, so a parked reader never outlives its
   * connection; the timeout is only a last resort for a coordinator that died without one.
   */
  // local
  /** @caps !actors */
  function readerAwaitCredit(credits: bigint): bigint {
    if ((credits > 0n)) {
      return credits;
    } else {
      const __xar_msg = recvTimeout(30000n); // recv-match
      if (__xar_msg === null) {
        return 1n;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2RdCredit")) {
          const n = __xar_m.n;
          return al_wrap((credits + n));
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2RdStop")) {
          return -1n;
        }
        return null;
      }
    }
  }

  /**
   * Reader actor for a client connection: pushes decoded frames to the client coordinator, never more
   * than acr-h2-reader-window ahead of it.
   */
  // local
  /** @caps (!io !actors) */
  function h2CliReaderLoop(tr: H2Transport, buf: string, maxFrame: bigint, coord: Pid<H2ClientCmd>, credits: bigint): string {
    const cr = readerAwaitCredit(credits);
    if ((cr < 0n)) {
      return sym("stopped");
    } else {
      const r = readFrameFromTransport(tr, buf, maxFrame);
      const tag = readframeresTag(r);
      const mframe = readframeresFrame(r);
      if ((al_eq(tag, sym("ok")) && (!(mframe === null)))) {
        send(coord, H2CliInFrame(mframe));
        return h2CliReaderLoop(tr, readframeresRest(r), maxFrame, coord, al_wrap((cr - 1n)));
      } else if (al_eq(tag, sym("err"))) {
        send(coord, H2CliInErr(readframeresErrCode(r), readframeresErrDetail(r)));
        return sym("err");
      } else {
        send(coord, H2CliInEof());
        return sym("eof");
      }
    }
  }

  /**
   * Reader actor for a server connection: pushes decoded frames to the server coordinator, never more
   * than acr-h2-reader-window ahead of it.
   */
  // local
  /** @caps (!io !actors) */
  function h2SrvReaderLoop(tr: H2Transport, buf: string, maxFrame: bigint, coord: Pid<H2SrvCoordMsg>, credits: bigint): string {
    const cr = readerAwaitCredit(credits);
    if ((cr < 0n)) {
      return sym("stopped");
    } else {
      const r = readFrameFromTransport(tr, buf, maxFrame);
      const tag = readframeresTag(r);
      const mframe = readframeresFrame(r);
      if ((al_eq(tag, sym("ok")) && (!(mframe === null)))) {
        send(coord, H2SrvInFrame(mframe));
        return h2SrvReaderLoop(tr, readframeresRest(r), maxFrame, coord, al_wrap((cr - 1n)));
      } else if (al_eq(tag, sym("err"))) {
        send(coord, H2SrvInErr(readframeresErrCode(r), readframeresErrDetail(r)));
        return sym("err");
      } else {
        send(coord, H2SrvInEof());
        return sym("eof");
      }
    }
  }

  /** Sum the byte lengths of a list of header block fragments. */
  // local
  function chunksTotalLen(xs: readonly string[], acc: bigint): bigint {
    if ((xs === null)) {
      return acc;
    } else {
      return chunksTotalLen(tail(xs), al_wrap((acc + al_len(head(xs)))));
    }
  }

  /**
   * Return t when an accumulating HEADERS+CONTINUATION block exceeds 64 frames or 256 KiB, the
   * bound that stops CONTINUATION floods from growing memory without limit.
   */
  // local
  function headerBlockTooBig(chunks: readonly string[]): boolean {
    return (al_bool((al_len(chunks) > 64n)) || al_bool((chunksTotalLen(chunks, 0n) > 262144n)));
  }

  /** Set bit in the active-stream bit set for sid. */
  // local
  function activeSet(act: ReadonlyMap<bigint, bigint>, sid: bigint, bit: bigint): ReadonlyMap<bigint, bigint> {
    return mapPut(act, sid, (al_map_get_or(act, sid, 0n) | bit));
  }

  /** Clear bit for sid, dropping the entry once neither the stream nor its handler is live. */
  // local
  function activeClear(act: ReadonlyMap<bigint, bigint>, sid: bigint, bit: bigint): ReadonlyMap<bigint, bigint> {
    if ((!act.has(sid))) {
      return act;
    } else {
      const nv = (act.get(sid) & al_wrap((3n - bit)));
      if ((nv === 0n)) {
        return mapDel(act, sid);
      } else {
        return mapPut(act, sid, nv);
      }
    }
  }

  /** Return t when sid names a stream the client has not opened yet (or an even server-push ID). */
  // local
  function srvIdleP(ss: H2SrvState, sid: bigint): boolean {
    return (al_bool(((sid & 1n) === 0n)) || al_bool((sid > h2srvstateLastSid(ss))));
  }

  /**
   * Tell this connection's reader to exit, so a reader parked on credit never outlives its
   * coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
   */
  // local
  /** @caps !actors */
  function srvWakeReader(ss: H2SrvState): boolean {
    send(h2srvstateReader(ss), H2RdStop());
    return true;
  }

  /** Send a connection error GOAWAY and end the coordinator (nil result). */
  // local
  /** @caps !actors */
  function srvGoaway(ss: H2SrvState, code: bigint, detail: string): H2SrvState | null {
    send(h2srvstateWriter(ss), H2WGoAwayAndClose(h2srvstateLastSid(ss), code, detail, null));
    srvWakeReader(ss);
    return null;
  }

  /** Drop stream sid's receive state, returning its buffered request-body bytes to the connection budget. */
  // local
  function srvDropStream(ss: H2SrvState, sid: bigint): H2SrvState {
    const streams = h2srvstateStreams(ss);
    if ((!streams.has(sid))) {
      return ss;
    } else {
      return h2srvstateWithStreams(
        h2srvstateWithBuffered(
          ss,
          fxMax(0n, al_wrap((h2srvstateBuffered(ss) - h2srvstreamRecvBytes(streams.get(sid)))))
        ),
        mapDel(streams, sid)
      );
    }
  }

  /**
   * Discard incoming frames, keeping the reader credited, until deadline-ns. A socket closed while the
   * peer still has frames in flight is reset, which would discard the GOAWAY the peer must read, so a
   * flooding peer is drained briefly (and its frames thrown away) before the connection goes down.
   */
  // local
  /** @caps (!io !actors) */
  function srvLingerDrain(ss: H2SrvState, deadlineNs: bigint): boolean {
    const rem = al_wrap(al_div(al_wrap((deadlineNs - sysTimeNs())), 1000000n));
    if ((rem <= 0n)) {
      return true;
    } else {
      const __xar_msg = recvTimeout(rem); // recv-match
      if (__xar_msg === null) {
        return true;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2SrvInFrame")) {
          const _f = __xar_m.frame;
          send(h2srvstateReader(ss), H2RdCredit(1n));
          return srvLingerDrain(ss, deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2SrvInEof")) {
          return true;
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2SrvInErr")) {
          const _code = __xar_m.code;
          const _detail = __xar_m.detail;
          return true;
        }
        return null;
      }
    }
  }

  /**
   * Answer an excessive-load peer with GOAWAY ENHANCE_YOUR_CALM, let it drain for a grace period so it
   * actually receives that frame, then close. Ends the coordinator (nil result).
   */
  // local
  /** @caps (!io !actors) */
  function srvGoawayCalm(ss: H2SrvState, detail: string): H2SrvState | null {
    send(h2srvstateWriter(ss), H2WGoAway(h2srvstateLastSid(ss), 11n, detail));
    srvLingerDrain(ss, al_wrap((sysTimeNs() + 300000000n)));
    send(h2srvstateWriter(ss), H2WStop(null));
    srvWakeReader(ss);
    return null;
  }

  /**
   * Reserve credit for one control reply (PING ACK / SETTINGS ACK): past acr-h2-max-pending-ctl
   * replies the writer has not flushed, or acr-h2-max-ctl-frames control frames on this connection,
   * the peer is generating excessive load, so answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the
   * connection instead of queueing replies without bound.
   */
  // local
  /** @caps (!io !actors) */
  function srvCtlReserve(ss: H2SrvState): H2SrvState | null {
    const nrecv = al_wrap((h2srvstateCtlRecv(ss) + 1n));
    if (((h2srvstateCtlPending(ss) >= acrH2MaxPendingCtl()) || (nrecv > acrH2MaxCtlFrames()))) {
      return srvGoawayCalm(ss, "control frame flood");
    } else {
      return h2srvstateWithCtlRecv(h2srvstateWithCtlPending(ss, al_wrap((h2srvstateCtlPending(ss) + 1n))), nrecv);
    }
  }

  /** Queue one reserved control reply for the writer. */
  // local
  /** @caps !actors */
  function srvCtlEmit(ss: H2SrvState, wire: string): H2SrvState {
    send(h2srvstateWriter(ss), H2WSendCtl(wire));
    return ss;
  }

  /** Reserve credit for one control reply and queue it. */
  // local
  /** @caps (!io !actors) */
  function srvSendCtl(ss: H2SrvState, wire: string): H2SrvState | null {
    const res = srvCtlReserve(ss);
    if ((res === null)) {
      return null;
    } else {
      return srvCtlEmit(res, wire);
    }
  }

  /**
   * Count one consumed frame and refill the reader's credit window in batches, bounding how far the
   * reader may run ahead of this coordinator.
   */
  // local
  /** @caps !actors */
  function srvGrantCredit(ss: H2SrvState): H2SrvState {
    const n = al_wrap((h2srvstateRdConsumed(ss) + 1n));
    if ((n < readerRefill())) {
      return h2srvstateWithRdConsumed(ss, n);
    } else {
      send(h2srvstateReader(ss), H2RdCredit(n));
      return h2srvstateWithRdConsumed(ss, 0n);
    }
  }

  /** Reset stream sid with err-code and drop its receive state and open bit. */
  // local
  /** @caps !actors */
  function srvResetStream(ss: H2SrvState, sid: bigint, errCode: bigint): H2SrvState {
    send(h2srvstateWriter(ss), H2WCancelAndReset(sid, errCode));
    return h2srvstateWithActive(srvDropStream(ss, sid), activeClear(h2srvstateActive(ss), sid, 1n));
  }

  /**
   * Spawn a watched green actor running handler on req; the watcher resets the stream if the handler
   * crashes and always reports H2SrvHandlerDone so concurrency slots are released exactly when it ends.
   */
  // local
  /** @caps (!io !actors !e) */
  function spawnSrvHandler(sid: bigint, req: H2ReqMap, handler: ((a0: H2ReqMap) => H2RespMap), writer: Pid<H2WriterCmd>, coord: Pid<H2SrvCoordMsg>): boolean {
    spawn(
      (() => {
        const wme = self();
        const hp = spawn(
          (() => {
            const resp = handler(req);
            const status = acrH2RespStatus(resp);
            const hdrs = acrH2RespHeaders(resp);
            const body = acrH2RespBody(resp);
            send(writer, H2WSendResp(sid, status, hdrs, body));
            send(wme, H2HandlerFin());
            return sym("done");
          }),
          null
        );
        monitor(hp);
        {
          const __xar_msg = recv(); // recv-match
          if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2HandlerFin")) {
            null;
          } else if (((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null)))) &&
            ((p) => al_equal(p, hp))(head(tail(__xar_msg))))) {
            const p = head(tail(__xar_msg));
            send(writer, H2WResetIfOpen(sid, 2n));
          }
        }
        send(coord, H2SrvHandlerDone(sid));
        return sym("watched");
      }),
      null
    );
    return true;
  }

  /** Dispatch a complete request on sid to a watched handler and mark the handler live. */
  // local
  /** @caps (!io !actors !e) */
  function srvDispatch(ss: H2SrvState, sid: bigint, method: string, path: string, scheme: string, authority: string, headers: ReadonlyMap<string, string>, trailers: ReadonlyMap<string, string>, body: string, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState {
    const req = makeReqMap(method, path, scheme, authority, headers, trailers, body);
    spawnSrvHandler(sid, req, handler, h2srvstateWriter(ss), self());
    return h2srvstateWithActive(srvDropStream(ss, sid), activeSet(h2srvstateActive(ss), sid, 2n));
  }

  /** Apply a writer lifecycle event: the stream is no longer open (kind 1 also drops receive state). */
  // local
  /** @caps !actors */
  function srvApplyWriterEv(ss: H2SrvState, sid: bigint, kind: bigint): H2SrvState {
    const ss1 = h2srvstateWithActive(ss, activeClear(h2srvstateActive(ss), sid, 1n));
    if ((kind === 1n)) {
      return srvDropStream(ss1, sid);
    } else {
      return ss1;
    }
  }

  /**
   * At the concurrency limit, absorb already-sent writer/handler completion events for up to ms so
   * a stream whose END_STREAM was just written is not miscounted (the peer may legally reuse its slot).
   */
  // local
  /** @caps !actors */
  function srvAwaitSlot(ss: H2SrvState, ms: bigint): H2SrvState {
    if (((al_len(h2srvstateActive(ss)) < h2srvstateMaxStreams(ss)) || (ms <= 0n))) {
      return ss;
    } else {
      const __xar_msg = recvTimeout(ms); // recv-match
      if (__xar_msg === null) {
        return ss;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2SrvWriterEv")) {
          const sid = __xar_m.sid;
          const kind = __xar_m.kind;
          return srvAwaitSlot(srvApplyWriterEv(ss, sid, kind), ms);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2SrvHandlerDone")) {
          const sid = __xar_m.sid;
          return srvAwaitSlot(h2srvstateWithActive(ss, activeClear(h2srvstateActive(ss), sid, 2n)), ms);
        }
        return null;
      }
    }
  }

  /**
   * Open a new client stream: refuse past max-streams (counting reset streams whose handlers still
   * run), reject malformed headers, and dispatch at once when the request carries no body.
   */
  // local
  /** @caps (!io !actors !e) */
  function srvOnNewStream(ss: H2SrvState, sid: bigint, pairs: readonly [string, string][], es: boolean, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState {
    const ss_2 = srvAwaitSlot(ss, 100n);
    const ph = parseHeaderBlock(pairs, 0n);
    const writer = h2srvstateWriter(ss_2);
    if ((al_len(h2srvstateActive(ss_2)) >= h2srvstateMaxStreams(ss_2))) {
      send(writer, H2WCancelAndReset(sid, 7n));
      return ss_2;
    } else if ((!(al_equal(h2parsedheadersErr(ph), "")))) {
      send(writer, H2WCancelAndReset(sid, 1n));
      return ss_2;
    } else if ((h2parsedheadersClen(ph) > h2srvstateMaxBody(ss_2))) {
      send(writer, H2WCancelAndReset(sid, 8n));
      return ss_2;
    } else {
      send(writer, H2WOpenStream(sid));
      const ss1 = h2srvstateWithActive(ss_2, activeSet(h2srvstateActive(ss_2), sid, 1n));
      if ((al_truthy(es) && (h2parsedheadersClen(ph) > 0n))) {
        return srvResetStream(ss1, sid, 1n);
      } else if (al_truthy(es)) {
        return srvDispatch(ss1, sid, h2parsedheadersMethod(ph), h2parsedheadersPath(ph), h2parsedheadersScheme(ph), h2parsedheadersAuthority(ph), h2parsedheadersHeaders(ph), new Map(), "", handler);
      } else {
        return h2srvstateWithStreams(
          ss1,
          mapPut(h2srvstateStreams(ss1), sid, makeH2srvstream(
            h2parsedheadersMethod(ph),
            h2parsedheadersPath(ph),
            h2parsedheadersScheme(ph),
            h2parsedheadersAuthority(ph),
            h2parsedheadersHeaders(ph),
            null,
            0n,
            h2parsedheadersClen(ph),
            65535n,
            0n
          ))
        );
      }
    }
  }

  /**
   * Handle trailing HEADERS on an open server stream: it must carry END_STREAM, hold no
   * pseudo-headers, and satisfy content-length; trailers are delivered apart from the headers.
   */
  // local
  /** @caps (!io !actors !e) */
  function srvOnTrailers(ss: H2SrvState, sid: bigint, pairs: readonly [string, string][], es: boolean, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState {
    const st = h2srvstateStreams(ss).get(sid);
    const ph = parseHeaderBlock(pairs, 2n);
    if (((!al_truthy(es)) || (!(al_equal(h2parsedheadersErr(ph), ""))))) {
      return srvResetStream(ss, sid, 1n);
    } else if (((h2srvstreamClen(st) >= 0n) && (!(h2srvstreamClen(st) === h2srvstreamRecvBytes(st))))) {
      return srvResetStream(ss, sid, 1n);
    } else {
      return srvDispatch(ss, sid, h2srvstreamMethod(st), h2srvstreamPath(st), h2srvstreamScheme(st), h2srvstreamAuthority(st), h2srvstreamHeaders(st), h2parsedheadersHeaders(ph), bytesConcat(reverse(h2srvstreamBodyChunks(st))), handler);
    }
  }

  /** Decode a complete server header block (keeping HPACK state in sync even for refused streams). */
  // local
  /** @caps (!io !actors !e) */
  function srvFinishHeaders(ss: H2SrvState, sid: bigint, hblock: string, es: boolean, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState | null {
    const __xar_m = acrH2HpackDecode(h2srvstateHpack(ss), hblock);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackErr")) {
      const detail = __xar_m.detail;
      return srvGoaway(ss, 9n, detail);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackOk")) {
      const pairs = __xar_m.headers;
      const hpack1 = __xar_m.ctx;
      const ss1 = h2srvstateWithHpack(ss, hpack1);
      if (h2srvstateStreams(ss1).has(sid)) {
        return srvOnTrailers(ss1, sid, pairs, es, handler);
      } else {
        return srvOnNewStream(ss1, sid, pairs, es, handler);
      }
    }
    return null;
  }

  /** Clear any pending CONTINUATION accumulation. */
  // local
  function srvClearCont(ss: H2SrvState): H2SrvState {
    return h2srvstateWithContEs(h2srvstateWithContChunks(h2srvstateWithContSid(ss, 0n), null), null);
  }

  /** Handle a CONTINUATION frame while a header block is open on cont-sid. */
  // local
  /** @caps (!io !actors !e) */
  function srvOnContinuation(ss: H2SrvState, frame: H2Frame, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState | null {
    const contSid = h2srvstateContSid(ss);
    if (((!(h2frameFtype(frame) === 9n)) || (!(h2frameStreamId(frame) === contSid)))) {
      return srvGoaway(ss, 1n, "expected CONTINUATION frame");
    } else {
      const chunks1 = cons(h2framePayload(frame), h2srvstateContChunks(ss));
      const eh = al_bool((!((h2frameFlags(frame) & 4n) === 0n)));
      if (al_truthy(headerBlockTooBig(chunks1))) {
        return srvGoaway(ss, 11n, "header block too large");
      } else if ((!al_truthy(eh))) {
        return h2srvstateWithContChunks(ss, chunks1);
      } else {
        return srvFinishHeaders(srvClearCont(ss), contSid, bytesConcat(reverse(chunks1)), h2srvstateContEs(ss), handler);
      }
    }
  }

  /** Handle a HEADERS frame: open a new stream (odd, increasing ID) or deliver trailers. */
  // local
  /** @caps (!io !actors !e) */
  function srvOnHeaders(ss: H2SrvState, frame: H2Frame, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState | null {
    const sid = h2frameStreamId(frame);
    const flags = h2frameFlags(frame);
    if (((!h2srvstateStreams(ss).has(sid)) && (((sid & 1n) === 0n) || (sid <= h2srvstateLastSid(ss))))) {
      return srvGoaway(ss, 1n, "invalid client stream ID");
    } else {
      const frag = stripHeadersEnvelope(flags, h2framePayload(frame));
      const es = al_bool((!((flags & 1n) === 0n)));
      const eh = al_bool((!((flags & 4n) === 0n)));
      const ss1 = h2srvstateWithLastSid(ss, fxMax(sid, h2srvstateLastSid(ss)));
      if ((!al_truthy(eh))) {
        return h2srvstateWithContEs(h2srvstateWithContChunks(h2srvstateWithContSid(ss1, sid), [frag]), es);
      } else {
        return srvFinishHeaders(ss1, sid, frag, es, handler);
      }
    }
  }

  /**
   * Handle a DATA frame: connection flow control, idle/closed checks, stream window, max-body,
   * content-length enforcement, the per-connection buffered-body budget, and dispatch on END_STREAM.
   */
  // local
  /** @caps (!io !actors !e) */
  function srvOnData(ss: H2SrvState, frame: H2Frame, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState | null {
    const sid = h2frameStreamId(frame);
    const flags = h2frameFlags(frame);
    const payload = h2framePayload(frame);
    const flen = al_len(payload);
    const writer = h2srvstateWriter(ss);
    const connWin = h2srvstateConnWin(ss);
    if ((flen > connWin)) {
      return srvGoaway(ss, 3n, "connection receive window exceeded");
    } else {
      const cwin1 = al_wrap((connWin - flen));
      const ccons1 = al_wrap((h2srvstateConnConsumed(ss) + flen));
      const updC = al_bool((ccons1 >= 16384n));
      const ss1 = h2srvstateWithConnConsumed(
        h2srvstateWithConnWin(ss, (al_truthy(updC) ? al_wrap((cwin1 + ccons1)) : cwin1)),
        (al_truthy(updC) ? 0n : ccons1)
      );
      if (al_truthy(updC)) {
        send(writer, H2WSendRaw(acrH2FrameWindowUpdate(0n, ccons1)));
      }
      if (al_truthy(srvIdleP(ss1, sid))) {
        return srvGoaway(ss1, 1n, "DATA on idle stream");
      } else if ((!h2srvstateStreams(ss1).has(sid))) {
        return srvResetStream(ss1, sid, 5n);
      } else {
        const st = h2srvstateStreams(ss1).get(sid);
        const data = stripDataPadding(flags, payload);
        const dlen = al_len(data);
        const nbytes = al_wrap((h2srvstreamRecvBytes(st) + dlen));
        const nbuffered = al_wrap((h2srvstateBuffered(ss1) + dlen));
        const clen = h2srvstreamClen(st);
        const es = al_bool((!((flags & 1n) === 0n)));
        const chunks1 = ((dlen === 0n) ? h2srvstreamBodyChunks(st) : cons(data, h2srvstreamBodyChunks(st)));
        if ((flen > h2srvstreamRecvWin(st))) {
          return srvResetStream(ss1, sid, 3n);
        } else if ((nbytes > h2srvstateMaxBody(ss1))) {
          return srvResetStream(ss1, sid, 8n);
        } else if (((clen >= 0n) && (nbytes > clen))) {
          return srvResetStream(ss1, sid, 1n);
        } else if ((al_truthy(es) && (clen >= 0n) && (!(nbytes === clen)))) {
          return srvResetStream(ss1, sid, 1n);
        } else if (al_truthy(es)) {
          return srvDispatch(ss1, sid, h2srvstreamMethod(st), h2srvstreamPath(st), h2srvstreamScheme(st), h2srvstreamAuthority(st), h2srvstreamHeaders(st), new Map(), bytesConcat(reverse(chunks1)), handler);
        } else if ((nbuffered > h2srvstateBufMax(ss1))) {
          return srvResetStream(ss1, sid, 11n);
        } else {
          const swin1 = al_wrap((h2srvstreamRecvWin(st) - flen));
          const scons1 = al_wrap((h2srvstreamRecvConsumed(st) + flen));
          const updS = al_bool((scons1 >= 16384n));
          const st1 = makeH2srvstream(
            h2srvstreamMethod(st),
            h2srvstreamPath(st),
            h2srvstreamScheme(st),
            h2srvstreamAuthority(st),
            h2srvstreamHeaders(st),
            chunks1,
            nbytes,
            clen,
            (al_truthy(updS) ? al_wrap((swin1 + scons1)) : swin1),
            (al_truthy(updS) ? 0n : scons1)
          );
          if (al_truthy(updS)) {
            send(writer, H2WSendRaw(acrH2FrameWindowUpdate(sid, scons1)));
          }
          return h2srvstateWithBuffered(
            h2srvstateWithStreams(ss1, mapPut(h2srvstateStreams(ss1), sid, st1)),
            nbuffered
          );
        }
      }
    }
  }

  /** Handle a non-ACK SETTINGS frame from the client. */
  // local
  /** @caps (!io !actors) */
  function srvOnSettings(ss: H2SrvState, payload: string): H2SrvState | null {
    const sv = parseSettingsLoop(payload, 0n, al_len(payload), makeH2settingsvals(
      true,
      0n,
      h2srvstatePeerHdrTbl(ss),
      h2srvstatePeerInitWin(ss),
      h2srvstatePeerMaxFrame(ss),
      0n
    ));
    if ((!al_truthy(h2settingsvalsOk(sv)))) {
      return srvGoaway(ss, h2settingsvalsErrCode(sv), "invalid SETTINGS");
    } else {
      const acked = srvCtlReserve(ss);
      if ((acked === null)) {
        return null;
      } else {
        const writer = h2srvstateWriter(acked);
        send(
          writer,
          H2WPeerSettings(h2settingsvalsMaxFrame(sv), h2settingsvalsInitWin(sv), h2settingsvalsHdrTbl(sv))
        );
        srvCtlEmit(acked, acrH2FrameSettingsAck());
        return h2srvstateWithGotSettings(
          h2srvstateWithPeerHdrTbl(
            h2srvstateWithPeerInitWin(
              h2srvstateWithPeerMaxFrame(acked, h2settingsvalsMaxFrame(sv)),
              h2settingsvalsInitWin(sv)
            ),
            h2settingsvalsHdrTbl(sv)
          ),
          true
        );
      }
    }
  }

  /** Dispatch one validated incoming frame on a server connection; nil ends the connection. */
  // local
  /** @caps (!io !actors !e) */
  function srvOnFrame(ss: H2SrvState, frame: H2Frame, handler: ((a0: H2ReqMap) => H2RespMap)): H2SrvState | null {
    const ftype = h2frameFtype(frame);
    const flags = h2frameFlags(frame);
    const sid = h2frameStreamId(frame);
    const payload = h2framePayload(frame);
    const writer = h2srvstateWriter(ss);
    if ((h2srvstateContSid(ss) > 0n)) {
      return srvOnContinuation(ss, frame, handler);
    } else if (((!al_truthy(h2srvstateGotSettings(ss))) && (!((ftype === 4n) && ((flags & 1n) === 0n))))) {
      return srvGoaway(ss, 1n, "first frame must be SETTINGS");
    } else if ((ftype === 9n)) {
      return srvGoaway(ss, 1n, "unexpected CONTINUATION frame");
    } else if ((ftype === 4n)) {
      if ((!((flags & 1n) === 0n))) {
        return ss;
      } else {
        return srvOnSettings(ss, payload);
      }
    } else if ((ftype === 6n)) {
      if (((flags & 1n) === 0n)) {
        return srvSendCtl(ss, acrH2FramePing(payload, true));
      } else {
        return ss;
      }
    } else if ((ftype === 8n)) {
      if ((sid === 0n)) {
        send(writer, H2WWindowUpdate(0n, readU31Be(payload, 0n)));
        return ss;
      } else if (al_truthy(srvIdleP(ss, sid))) {
        return srvGoaway(ss, 1n, "WINDOW_UPDATE on idle stream");
      } else if (h2srvstateActive(ss).has(sid)) {
        send(writer, H2WWindowUpdate(sid, readU31Be(payload, 0n)));
        return ss;
      } else {
        return ss;
      }
    } else if ((ftype === 3n)) {
      if (al_truthy(srvIdleP(ss, sid))) {
        return srvGoaway(ss, 1n, "RST_STREAM on idle stream");
      } else {
        send(writer, H2WCancelStream(sid));
        return h2srvstateWithActive(srvDropStream(ss, sid), activeClear(h2srvstateActive(ss), sid, 1n));
      }
    } else if ((ftype === 7n)) {
      send(writer, H2WStop(null));
      srvWakeReader(ss);
      return null;
    } else if ((ftype === 5n)) {
      return srvGoaway(ss, 1n, "PUSH_PROMISE from client");
    } else if ((ftype === 1n)) {
      return srvOnHeaders(ss, frame, handler);
    } else if ((ftype === 0n)) {
      return srvOnData(ss, frame, handler);
    } else {
      return ss;
    }
  }

  /** Server connection coordinator loop: processes frames and lifecycle events without blocking on handlers. */
  // local
  /** @caps (!io !actors !e) */
  function h2SrvCoordLoop(ss: H2SrvState, handler: ((a0: H2ReqMap) => H2RespMap)): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvStopConn")) {
      send(h2srvstateWriter(ss), H2WGoAwayAndClose(h2srvstateLastSid(ss), 0n, "server stopping", null));
      srvWakeReader(ss);
      return sym("stopped");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvInEof")) {
      send(h2srvstateWriter(ss), H2WStop(null));
      srvWakeReader(ss);
      return sym("eof");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvInErr")) {
      const code = __xar_msg.code;
      const detail = __xar_msg.detail;
      send(h2srvstateWriter(ss), H2WGoAwayAndClose(h2srvstateLastSid(ss), code, detail, null));
      srvWakeReader(ss);
      return sym("proto-err");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvWriterEv")) {
      const sid = __xar_msg.sid;
      const kind = __xar_msg.kind;
      return h2SrvCoordLoop(srvApplyWriterEv(ss, sid, kind), handler);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvCtlAck")) {
      return h2SrvCoordLoop(h2srvstateWithCtlPending(ss, fxMax(0n, al_wrap((h2srvstateCtlPending(ss) - 1n)))), handler);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvHandlerDone")) {
      const sid = __xar_msg.sid;
      return h2SrvCoordLoop(h2srvstateWithActive(ss, activeClear(h2srvstateActive(ss), sid, 2n)), handler);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2SrvInFrame")) {
      const frame = __xar_msg.frame;
      const r = srvOnFrame(ss, frame, handler);
      if ((r === null)) {
        return sym("closed");
      } else {
        return h2SrvCoordLoop(srvGrantCredit(r), handler);
      }
    }
    return null;
  }

  /**
   * Run the HTTP/2 server protocol over a connected transport with explicit receive body and
   * concurrent-stream bounds (advertised as SETTINGS_MAX_CONCURRENT_STREAMS).
   */
  /** @caps (!io !actors !e) */
  export function acrH2ServeTransportOpts(tr: H2Transport, handler: ((a0: H2ReqMap) => H2RespMap), maxBody: bigint, maxStreams: bigint): string {
    const __xar_m = transportReadExact(tr, "", 24n, 10000n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ExactEof")) {
      transportClose(tr);
      return sym("bad-preface");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ExactOk")) {
      const pref = __xar_m.data;
      const rest = __xar_m.rest;
      if ((!(al_equal(pref, acrH2Preface())))) {
        transportClose(tr);
        return sym("bad-preface");
      } else {
        const initSettings = acrH2FrameSettings([cons(3n, maxStreams), cons(4n, 65535n), cons(5n, 16384n), cons(6n, acrH2MaxHeaderList())]);
        const okW = transportWriteAll(tr, initSettings, 10000n);
        if ((!al_truthy(okW))) {
          transportClose(tr);
          return sym("write-err");
        } else {
          const coord = self();
          const writer = spawn(
            (() => {
              return h2WriterLoop(makeH2wstate(tr, acrH2HpackNew(4096n), 65535n, 65535n, 16384n, new Map(), null, null, coord, null));
            }),
            null
          );
          const reader: Pid<H2ReaderMsg> = spawn(
            (() => {
              transportWatch(tr);
              return h2SrvReaderLoop(tr, rest, 16384n, coord, acrH2ReaderWindow());
            }),
            null
          );
          return h2SrvCoordLoop(makeH2srvstate(
            writer,
            reader,
            acrH2HpackNew(4096n),
            new Map(),
            new Map(),
            0n,
            null,
            null,
            65535n,
            0n,
            0n,
            65535n,
            16384n,
            4096n,
            null,
            maxBody,
            maxStreams,
            0n,
            fxMax(acrH2MaxConnBuffer(), maxBody),
            0n,
            0n,
            0n
          ), handler);
        }
      }
    }
    return null;
  }

  /** Run the HTTP/2 server protocol over an already-connected pluggable H2Transport (h2c or TLS ALPN h2). */
  /** @caps (!io !actors !e) */
  export function acrH2ServeTransport(tr: H2Transport, handler: ((a0: H2ReqMap) => H2RespMap)): string {
    return acrH2ServeTransportOpts(tr, handler, acrH2DefaultMaxBody(), 128n);
  }

  /** Notify all active server connection coordinators to stop gracefully. */
  // local
  /** @caps !actors */
  function stopAllSrvConns(conns: readonly Pid<H2SrvCoordMsg>[]): boolean {
    if ((conns === null)) {
      return true;
    } else {
      send(head(conns), H2SrvStopConn());
      return stopAllSrvConns(tail(conns));
    }
  }

  /** After asking the accepter to stop, close every descriptor it still hands over until it confirms exit. */
  // local
  /** @caps (!io !actors) */
  function h2SrvMgrDrain(): boolean {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2MgrAccept")) {
        const cfd = __xar_m.cfd;
        net.acrTcpClose(cfd);
        return h2SrvMgrDrain();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2MgrAccepterDone")) {
        return true;
      }
      return null;
    }
  }

  /**
   * Server manager actor tracking accepted connections; on stop it drains the accepter before
   * closing the listener so no accepted descriptor is ever orphaned.
   */
  // local
  /** @caps (!io !actors !e) */
  function h2SrvMgrLoop(handler: ((a0: H2ReqMap) => H2RespMap), lfd: bigint, maxBody: bigint, maxStreams: bigint, acc: Pid<H2AcceptMsg>, conns: ReadonlyMap<Pid<H2SrvCoordMsg>, boolean>): string {
    const mself = self();
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2MgrAccept")) {
      const cfd = __xar_msg.cfd;
      const cpid = spawn(
        (() => {
          acrH2ServeTransportOpts(acrH2TcpTransport(cfd), handler, maxBody, maxStreams);
          send(mself, H2MgrConnDone(self()));
          return sym("done");
        }),
        null
      );
      return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, mapPut(conns, cpid, true));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2MgrConnDone")) {
      const cpid = __xar_msg.cpid;
      return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, mapDel(conns, cpid));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2MgrAccepterDone")) {
      return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, conns);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2MgrStop")) {
      const replyTo = __xar_msg.replyTo;
      send(acc, H2AcceptStop());
      h2SrvMgrDrain();
      net.acrTcpClose(lfd);
      stopAllSrvConns(mapKeys(conns));
      send(replyTo, H2MgrStopped(mself));
      return sym("stopped");
    }
    return null;
  }

  /**
   * TCP accept loop forwarding accepted fds to the manager; the stop request is checked before every
   * accept, and the manager is told when the loop has exited.
   */
  // local
  /** @caps (!io !actors) */
  function h2AcceptLoop(lfd: bigint, mgr: Pid<H2SrvMgrMsg>): string {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      const cfd = net.acrTcpAcceptOpt(lfd, 200n);
      if ((!(cfd === null))) {
        send(mgr, H2MgrAccept(cfd));
      }
      return h2AcceptLoop(lfd, mgr);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2AcceptStop")) {
        send(mgr, H2MgrAccepterDone());
        return sym("stopped");
      }
      return null;
    }
  }

  /** Start a multiplexed HTTP/2 (h2c) server with explicit max request body and max concurrent streams. */
  /** @caps (!io !actors !e) */
  export function acrH2StartOpts(port: bigint, handler: ((a0: H2ReqMap) => H2RespMap), maxBody: bigint, maxStreams: bigint): H2Server | null {
    const lp = net.acrTcpListenOpt(port);
    if ((lp === null)) {
      return null;
    } else {
      const lfd = head(lp);
      const bport = tail(lp);
      const mgr = spawn(
        (() => {
          const mself = self();
          const acc = spawn(
            (() => {
              return h2AcceptLoop(lfd, mself);
            }),
            null
          );
          return h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, new Map());
        }),
        null
      );
      return makeH2server(lfd, bport, mgr);
    }
  }

  /** Start a multiplexed HTTP/2 (h2c) server on port (0 for ephemeral) with handler and default bounds. */
  /** @caps (!io !actors !e) */
  export function acrH2Start(port: bigint, handler: ((a0: H2ReqMap) => H2RespMap)): H2Server | null {
    return acrH2StartOpts(port, handler, acrH2DefaultMaxBody(), 128n);
  }

  /** Alias for acr-h2-start matching acr_http/acr_ws naming conventions. */
  /** @caps (!io !actors !e) */
  export function acrH2Serve(port: bigint, handler: ((a0: H2ReqMap) => H2RespMap)): H2Server | null {
    return acrH2Start(port, handler);
  }

  /** Return the bound TCP port of a running H2Server. */
  export function acrH2Port(srv: H2Server): bigint {
    return h2serverPort(srv);
  }

  /**
   * Stop a running H2Server: the manager stops the accepter, closes late descriptors and the
   * listener, and notifies active connections before confirming.
   */
  /** @caps (!io !actors) */
  export function acrH2Stop(srv: H2Server): boolean {
    const me = self();
    const mgr = h2serverMgr(srv);
    send(mgr, H2MgrStop(me));
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2MgrStopped")) {
        const from = __xar_m.from;
        if (al_equal(from, mgr)) {
          return true;
        }
      }
      return null;
    }
  }

  /** Fail all pending client streams with res. */
  // local
  /** @caps !actors */
  function failAllCliStreams(streams: ReadonlyMap<bigint, H2CliStream>, ks: readonly bigint[], cself: Pid<H2ClientCmd>, res: H2Result): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const sid = head(ks);
      const st = streams.get(sid);
      send(h2clistreamReplyTo(st), H2StreamDone(cself, sid, res));
      return failAllCliStreams(streams, tail(ks), cself, res);
    }
  }

  /** Fail all queued (never sent) client requests with res. */
  // local
  /** @caps !actors */
  function failCliQueue(q: readonly H2CliQueued[], cself: Pid<H2ClientCmd>, res: H2Result): boolean {
    if ((q === null)) {
      return true;
    } else {
      const item = head(q);
      send(h2cliqueuedReplyTo(item), H2StreamDone(cself, h2cliqueuedSid(item), res));
      return failCliQueue(tail(q), cself, res);
    }
  }

  /** Fail every live PING waiter with a nil answer. */
  // local
  /** @caps !actors */
  function failAllPingWaiters(waiters: ReadonlyMap<string, H2PingWait>, ks: readonly string[], cself: Pid<H2ClientCmd>): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const w = waiters.get(head(ks));
      const rt = h2pingwaitReplyTo(w);
      if ((!(rt === null))) {
        send(rt, H2PingAns(cself, h2pingwaitToken(w), null));
      }
      return failAllPingWaiters(waiters, tail(ks), cself);
    }
  }

  /** Fail every stream, queued request, and PING waiter of a client connection. */
  // local
  /** @caps !actors */
  function cliFailEverything(cs: H2CliState, res: H2Result): boolean {
    const cself = self();
    const streams = h2clistateStreams(cs);
    const pings = h2clistatePings(cs);
    failAllCliStreams(streams, mapKeys(streams), cself, res);
    failCliQueue(h2clistateQueue(cs), cself, res);
    return failAllPingWaiters(pings, mapKeys(pings), cself);
  }

  /**
   * Tell this connection's reader to exit, so a reader parked on credit never outlives its
   * coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
   */
  // local
  /** @caps !actors */
  function cliWakeReader(cs: H2CliState): boolean {
    send(h2clistateReader(cs), H2RdStop());
    return true;
  }

  /** Send a connection error GOAWAY, fail everything, and end the coordinator (nil result). */
  // local
  /** @caps !actors */
  function cliFatal(cs: H2CliState, code: bigint, detail: string): H2CliState | null {
    send(h2clistateWriter(cs), H2WGoAwayAndClose(0n, code, detail, null));
    cliWakeReader(cs);
    cliFailEverything(cs, H2Err(detail));
    return null;
  }

  /**
   * Hand one control reply (PING ACK / SETTINGS ACK) to the writer under bounded credit; past
   * acr-h2-max-pending-ctl unflushed replies or acr-h2-max-ctl-frames control frames from this server,
   * answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the connection rather than queueing without bound.
   */
  // local
  /** @caps !actors */
  function cliCtlReserve(cs: H2CliState): H2CliState | null {
    const nrecv = al_wrap((h2clistateCtlRecv(cs) + 1n));
    if (((h2clistateCtlPending(cs) >= acrH2MaxPendingCtl()) || (nrecv > acrH2MaxCtlFrames()))) {
      return cliFatal(cs, 11n, "control frame flood");
    } else {
      return h2clistateWithCtlRecv(h2clistateWithCtlPending(cs, al_wrap((h2clistateCtlPending(cs) + 1n))), nrecv);
    }
  }

  /** Queue one reserved control reply for the writer. */
  // local
  /** @caps !actors */
  function cliCtlEmit(cs: H2CliState, wire: string): H2CliState {
    send(h2clistateWriter(cs), H2WSendCtl(wire));
    return cs;
  }

  /** Reserve credit for one control reply and queue it. */
  // local
  /** @caps !actors */
  function cliSendCtl(cs: H2CliState, wire: string): H2CliState | null {
    const res = cliCtlReserve(cs);
    if ((res === null)) {
      return null;
    } else {
      return cliCtlEmit(res, wire);
    }
  }

  /** Count one consumed frame and refill the reader's credit window in batches. */
  // local
  /** @caps !actors */
  function cliGrantCredit(cs: H2CliState): H2CliState {
    const n = al_wrap((h2clistateRdConsumed(cs) + 1n));
    if ((n < readerRefill())) {
      return h2clistateWithRdConsumed(cs, n);
    } else {
      send(h2clistateReader(cs), H2RdCredit(n));
      return h2clistateWithRdConsumed(cs, 0n);
    }
  }

  /** Send queued requests while the peer's MAX_CONCURRENT_STREAMS allows more open streams. */
  // local
  /** @caps !actors */
  function cliDispatch(cs: H2CliState): H2CliState {
    const q = h2clistateQueue(cs);
    const streams = h2clistateStreams(cs);
    if (((q === null) ||
      al_truthy(h2clistateGoawayRecvd(cs)) ||
      (al_len(streams) >= h2clistatePeerMaxStreams(cs)))) {
      return cs;
    } else {
      const item = head(q);
      const sid = h2cliqueuedSid(item);
      const st = makeH2clistream(
        h2cliqueuedReplyTo(item),
        h2cliqueuedMethod(item),
        0n,
        new Map(),
        null,
        0n,
        -1n,
        65535n,
        0n,
        null
      );
      send(
        h2clistateWriter(cs),
        H2WSendReq(
          sid,
          h2cliqueuedMethod(item),
          h2cliqueuedPath(item),
          h2clistateScheme(cs),
          h2clistateAuthority(cs),
          h2cliqueuedHeaders(item),
          h2cliqueuedBody(item)
        )
      );
      return cliDispatch(h2clistateWithLastSent(
        h2clistateWithStreams(h2clistateWithQueue(cs, tail(q)), mapPut(streams, sid, st)),
        sid
      ));
    }
  }

  /** Complete stream sid with res, dropping any unsent upload body in the writer and freeing its slot. */
  // local
  /** @caps !actors */
  function cliStreamDone(cs: H2CliState, sid: bigint, res: H2Result): H2CliState {
    const st = h2clistateStreams(cs).get(sid);
    send(h2clistateWriter(cs), H2WCancelStream(sid));
    send(h2clistreamReplyTo(st), H2StreamDone(self(), sid, res));
    return cliDispatch(h2clistateWithStreams(cs, mapDel(h2clistateStreams(cs), sid)));
  }

  /** Reset stream sid with err-code and fail its caller with an H2Err detail. */
  // local
  /** @caps !actors */
  function cliStreamError(cs: H2CliState, sid: bigint, errCode: bigint, detail: string): H2CliState {
    send(h2clistateWriter(cs), H2WCancelAndReset(sid, errCode));
    return cliStreamDone(cs, sid, H2Err(detail));
  }

  /** Return t when sid is a stream this client never sent (or an even server-initiated ID). */
  // local
  function cliIdleP(cs: H2CliState, sid: bigint): boolean {
    return (al_bool(((sid & 1n) === 0n)) || al_bool((sid > h2clistateLastSent(cs))));
  }

  /** Return t when a response body must match content-length (not HEAD, 204, or 304). */
  // local
  function cliClenEnforced(st: H2CliStream): boolean {
    return (
      al_bool((h2clistreamClen(st) >= 0n)) &&
      (
        al_bool((!(al_equal(h2clistreamMethod(st), "HEAD")))) &&
        (al_bool((!(h2clistreamStatus(st) === 204n))) && al_bool((!(h2clistreamStatus(st) === 304n))))
      )
    );
  }

  /**
   * Finish stream sid with H2Ok after verifying the received body against content-length.
   * Cancel any still-open upload on sid (e.g. early trailers-only rejection) so the writer drops it.
   */
  // local
  /** @caps !actors */
  function cliComplete(cs: H2CliState, sid: bigint, st: H2CliStream, trailers: ReadonlyMap<string, string>): H2CliState {
    if ((al_truthy(cliClenEnforced(st)) && (!(h2clistreamClen(st) === h2clistreamRecvBytes(st))))) {
      return cliStreamError(cs, sid, 1n, "content-length mismatch");
    } else {
      send(h2clistateWriter(cs), H2WResetIfOpen(sid, 8n));
      return cliStreamDone(cs, sid, H2Ok(
        h2clistreamStatus(st),
        h2clistreamHeaders(st),
        bytesConcat(reverse(h2clistreamBodyChunks(st))),
        sid,
        trailers
      ));
    }
  }

  /** Handle the response HEADERS block: validate pseudo-headers, skip interim 1xx, and complete or record it. */
  // local
  /** @caps !actors */
  function cliOnResponseHeaders(cs: H2CliState, sid: bigint, st: H2CliStream, pairs: readonly [string, string][], es: boolean): H2CliState {
    const ph = parseHeaderBlock(pairs, 1n);
    const status = h2parsedheadersStatus(ph);
    if ((!(al_equal(h2parsedheadersErr(ph), "")))) {
      return cliStreamError(cs, sid, 1n, ("malformed response headers: " + h2parsedheadersErr(ph)));
    } else if ((status < 200n)) {
      if ((al_truthy(es) || (status === 101n))) {
        return cliStreamError(cs, sid, 1n, "invalid interim response");
      } else {
        return cs;
      }
    } else {
      const st1 = makeH2clistream(
        h2clistreamReplyTo(st),
        h2clistreamMethod(st),
        status,
        h2parsedheadersHeaders(ph),
        h2clistreamBodyChunks(st),
        h2clistreamRecvBytes(st),
        h2parsedheadersClen(ph),
        h2clistreamRecvWin(st),
        h2clistreamRecvConsumed(st),
        true
      );
      if (al_truthy(es)) {
        return cliComplete(cs, sid, st1, new Map());
      } else {
        return h2clistateWithStreams(cs, mapPut(h2clistateStreams(cs), sid, st1));
      }
    }
  }

  /** Handle trailing HEADERS: they must end the stream and hold no pseudo-headers. */
  // local
  /** @caps !actors */
  function cliOnTrailers(cs: H2CliState, sid: bigint, st: H2CliStream, pairs: readonly [string, string][], es: boolean): H2CliState {
    const ph = parseHeaderBlock(pairs, 2n);
    if ((!al_truthy(es))) {
      return cliStreamError(cs, sid, 1n, "trailers without END_STREAM");
    } else if ((!(al_equal(h2parsedheadersErr(ph), "")))) {
      return cliStreamError(cs, sid, 1n, ("malformed trailers: " + h2parsedheadersErr(ph)));
    } else {
      return cliComplete(cs, sid, st, h2parsedheadersHeaders(ph));
    }
  }

  /** Decode a complete client header block (HPACK state stays in sync for closed streams too). */
  // local
  /** @caps !actors */
  function cliFinishHeaders(cs: H2CliState, sid: bigint, hblock: string, es: boolean): H2CliState | null {
    const __xar_m = acrH2HpackDecode(h2clistateHpack(cs), hblock);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackErr")) {
      const detail = __xar_m.detail;
      return cliFatal(cs, 9n, detail);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "HpackOk")) {
      const pairs = __xar_m.headers;
      const hpack1 = __xar_m.ctx;
      const cs1 = h2clistateWithHpack(cs, hpack1);
      if ((!h2clistateStreams(cs1).has(sid))) {
        return cs1;
      } else {
        const st = h2clistateStreams(cs1).get(sid);
        if (al_truthy(h2clistreamHeadersDone(st))) {
          return cliOnTrailers(cs1, sid, st, pairs, es);
        } else {
          return cliOnResponseHeaders(cs1, sid, st, pairs, es);
        }
      }
    }
    return null;
  }

  /** Clear any pending CONTINUATION accumulation. */
  // local
  function cliClearCont(cs: H2CliState): H2CliState {
    return h2clistateWithContEs(h2clistateWithContChunks(h2clistateWithContSid(cs, 0n), null), null);
  }

  /** Handle a CONTINUATION frame while a header block is open on cont-sid. */
  // local
  /** @caps !actors */
  function cliOnContinuation(cs: H2CliState, frame: H2Frame): H2CliState | null {
    const contSid = h2clistateContSid(cs);
    if (((!(h2frameFtype(frame) === 9n)) || (!(h2frameStreamId(frame) === contSid)))) {
      return cliFatal(cs, 1n, "expected CONTINUATION frame");
    } else {
      const chunks1 = cons(h2framePayload(frame), h2clistateContChunks(cs));
      const eh = al_bool((!((h2frameFlags(frame) & 4n) === 0n)));
      if (al_truthy(headerBlockTooBig(chunks1))) {
        return cliFatal(cs, 11n, "header block too large");
      } else if ((!al_truthy(eh))) {
        return h2clistateWithContChunks(cs, chunks1);
      } else {
        return cliFinishHeaders(cliClearCont(cs), contSid, bytesConcat(reverse(chunks1)), h2clistateContEs(cs));
      }
    }
  }

  /**
   * Handle a DATA frame: connection flow control, idle/order checks, stream window, max-body and
   * content-length enforcement, and completion on END_STREAM.
   */
  // local
  /** @caps !actors */
  function cliOnData(cs: H2CliState, frame: H2Frame): H2CliState | null {
    const sid = h2frameStreamId(frame);
    const flags = h2frameFlags(frame);
    const payload = h2framePayload(frame);
    const flen = al_len(payload);
    const writer = h2clistateWriter(cs);
    const connWin = h2clistateConnWin(cs);
    if ((flen > connWin)) {
      return cliFatal(cs, 3n, "connection receive window exceeded");
    } else {
      const cwin1 = al_wrap((connWin - flen));
      const ccons1 = al_wrap((h2clistateConnConsumed(cs) + flen));
      const updC = al_bool((ccons1 >= 16384n));
      const cs1 = h2clistateWithConnConsumed(
        h2clistateWithConnWin(cs, (al_truthy(updC) ? al_wrap((cwin1 + ccons1)) : cwin1)),
        (al_truthy(updC) ? 0n : ccons1)
      );
      if (al_truthy(updC)) {
        send(writer, H2WSendRaw(acrH2FrameWindowUpdate(0n, ccons1)));
      }
      if (al_truthy(cliIdleP(cs1, sid))) {
        return cliFatal(cs1, 1n, "DATA on idle stream");
      } else if ((!h2clistateStreams(cs1).has(sid))) {
        return cs1;
      } else {
        const st = h2clistateStreams(cs1).get(sid);
        const data = stripDataPadding(flags, payload);
        const nbytes = al_wrap((h2clistreamRecvBytes(st) + al_len(data)));
        const es = al_bool((!((flags & 1n) === 0n)));
        const chunks1 = ((al_len(data) === 0n) ? h2clistreamBodyChunks(st) : cons(data, h2clistreamBodyChunks(st)));
        const swin1 = al_wrap((h2clistreamRecvWin(st) - flen));
        const scons1 = al_wrap((h2clistreamRecvConsumed(st) + flen));
        const updS = (al_bool((!al_truthy(es))) && al_bool((scons1 >= 16384n)));
        const st1 = makeH2clistream(
          h2clistreamReplyTo(st),
          h2clistreamMethod(st),
          h2clistreamStatus(st),
          h2clistreamHeaders(st),
          chunks1,
          nbytes,
          h2clistreamClen(st),
          (al_truthy(updS) ? al_wrap((swin1 + scons1)) : swin1),
          (al_truthy(updS) ? 0n : scons1),
          true
        );
        if ((!al_truthy(h2clistreamHeadersDone(st)))) {
          return cliStreamError(cs1, sid, 1n, "DATA before response HEADERS");
        } else if ((flen > h2clistreamRecvWin(st))) {
          return cliStreamError(cs1, sid, 3n, "stream flow control error");
        } else if ((nbytes > h2clistateMaxBody(cs1))) {
          return cliStreamError(cs1, sid, 8n, "response body exceeds max-body");
        } else if ((al_truthy(cliClenEnforced(st)) && (nbytes > h2clistreamClen(st)))) {
          return cliStreamError(cs1, sid, 1n, "content-length mismatch");
        } else if (al_truthy(es)) {
          return cliComplete(cs1, sid, st1, new Map());
        } else {
          if (al_truthy(updS)) {
            send(writer, H2WSendRaw(acrH2FrameWindowUpdate(sid, scons1)));
          }
          return h2clistateWithStreams(cs1, mapPut(h2clistateStreams(cs1), sid, st1));
        }
      }
    }
  }

  /** Handle a non-ACK SETTINGS frame from the server, including SETTINGS_MAX_CONCURRENT_STREAMS. */
  // local
  /** @caps !actors */
  function cliOnSettings(cs: H2CliState, payload: string): H2CliState | null {
    const sv = parseSettingsLoop(payload, 0n, al_len(payload), makeH2settingsvals(
      true,
      0n,
      h2clistatePeerHdrTbl(cs),
      h2clistatePeerInitWin(cs),
      h2clistatePeerMaxFrame(cs),
      h2clistatePeerMaxStreams(cs)
    ));
    if ((!al_truthy(h2settingsvalsOk(sv)))) {
      return cliFatal(cs, h2settingsvalsErrCode(sv), "invalid peer SETTINGS");
    } else {
      const acked = cliCtlReserve(cs);
      if ((acked === null)) {
        return null;
      } else {
        const writer = h2clistateWriter(acked);
        send(
          writer,
          H2WPeerSettings(h2settingsvalsMaxFrame(sv), h2settingsvalsInitWin(sv), h2settingsvalsHdrTbl(sv))
        );
        cliCtlEmit(acked, acrH2FrameSettingsAck());
        return cliDispatch(h2clistateWithGotSettings(
          h2clistateWithPeerMaxStreams(
            h2clistateWithPeerHdrTbl(
              h2clistateWithPeerInitWin(
                h2clistateWithPeerMaxFrame(acked, h2settingsvalsMaxFrame(sv)),
                h2settingsvalsInitWin(sv)
              ),
              h2settingsvalsHdrTbl(sv)
            ),
            h2settingsvalsMaxStreams(sv)
          ),
          true
        ));
      }
    }
  }

  /** Fail streams above last-sid on GOAWAY, cancelling their outbound uploads in the writer. */
  // local
  /** @caps !actors */
  function failStreamsAfterGoaway(cs: H2CliState, ks: readonly bigint[], lastSid: bigint, res: H2Result): H2CliState {
    if ((ks === null)) {
      return cs;
    } else {
      const sid = head(ks);
      if ((sid > lastSid)) {
        const st = h2clistateStreams(cs).get(sid);
        send(h2clistateWriter(cs), H2WCancelStream(sid));
        send(h2clistreamReplyTo(st), H2StreamDone(self(), sid, res));
        return failStreamsAfterGoaway(h2clistateWithStreams(cs, mapDel(h2clistateStreams(cs), sid)), tail(ks), lastSid, res);
      } else {
        return failStreamsAfterGoaway(cs, tail(ks), lastSid, res);
      }
    }
  }

  /** Handle a GOAWAY frame: unprocessed streams and every queued request fail; no new streams open. */
  // local
  /** @caps !actors */
  function cliOnGoaway(cs: H2CliState, payload: string): H2CliState {
    const lsid = readU31Be(payload, 0n);
    const ecode = readU32Be(payload, 4n);
    const dbg = ((al_len(payload) > 8n) ? al_sub(payload, 8n, al_len(payload)) : "");
    const res = H2GoAwayErr(lsid, ecode, dbg);
    const cs1 = failStreamsAfterGoaway(cs, mapKeys(h2clistateStreams(cs)), lsid, res);
    failCliQueue(h2clistateQueue(cs1), self(), res);
    return h2clistateWithGoawayRecvd(h2clistateWithQueue(cs1, null), true);
  }

  /**
   * Handle a PING frame: answer pings under bounded control credit and resolve the matching waiter of
   * a PING ACK.
   */
  // local
  /** @caps !actors */
  function cliOnPing(cs: H2CliState, flags: bigint, payload: string): H2CliState | null {
    const pings = h2clistatePings(cs);
    if (((flags & 1n) === 0n)) {
      return cliSendCtl(cs, acrH2FramePing(payload, true));
    } else if ((!pings.has(payload))) {
      return cs;
    } else {
      const w = pings.get(payload);
      const rt = h2pingwaitReplyTo(w);
      if ((!(rt === null))) {
        send(rt, H2PingAns(self(), h2pingwaitToken(w), payload));
      }
      return h2clistateWithPings(cs, mapDel(pings, payload));
    }
  }

  /** Dispatch one validated incoming frame on a client connection; nil ends the connection. */
  // local
  /** @caps !actors */
  function cliOnFrame(cs: H2CliState, frame: H2Frame): H2CliState | null {
    const ftype = h2frameFtype(frame);
    const flags = h2frameFlags(frame);
    const sid = h2frameStreamId(frame);
    const payload = h2framePayload(frame);
    const writer = h2clistateWriter(cs);
    if ((h2clistateContSid(cs) > 0n)) {
      return cliOnContinuation(cs, frame);
    } else if (((!al_truthy(h2clistateGotSettings(cs))) && (!((ftype === 4n) && ((flags & 1n) === 0n))))) {
      return cliFatal(cs, 1n, "first server frame must be SETTINGS");
    } else if ((ftype === 9n)) {
      return cliFatal(cs, 1n, "unexpected CONTINUATION frame");
    } else if ((ftype === 4n)) {
      if ((!((flags & 1n) === 0n))) {
        return cs;
      } else {
        return cliOnSettings(cs, payload);
      }
    } else if ((ftype === 6n)) {
      return cliOnPing(cs, flags, payload);
    } else if ((ftype === 8n)) {
      if (((!(sid === 0n)) && al_truthy(cliIdleP(cs, sid)))) {
        return cliFatal(cs, 1n, "WINDOW_UPDATE on idle stream");
      } else {
        send(writer, H2WWindowUpdate(sid, readU31Be(payload, 0n)));
        return cs;
      }
    } else if ((ftype === 3n)) {
      if (al_truthy(cliIdleP(cs, sid))) {
        return cliFatal(cs, 1n, "RST_STREAM on idle stream");
      } else if (h2clistateStreams(cs).has(sid)) {
        send(writer, H2WCancelStream(sid));
        return cliStreamDone(cs, sid, H2StreamReset(sid, readU32Be(payload, 0n)));
      } else {
        return cs;
      }
    } else if ((ftype === 7n)) {
      return cliOnGoaway(cs, payload);
    } else if ((ftype === 5n)) {
      return cliFatal(cs, 1n, "PUSH_PROMISE received with ENABLE_PUSH=0");
    } else if ((ftype === 1n)) {
      if (al_truthy(cliIdleP(cs, sid))) {
        return cliFatal(cs, 1n, "HEADERS on idle stream");
      } else {
        const frag = stripHeadersEnvelope(flags, payload);
        const es = al_bool((!((flags & 1n) === 0n)));
        const eh = al_bool((!((flags & 4n) === 0n)));
        if ((!al_truthy(eh))) {
          return h2clistateWithContEs(h2clistateWithContChunks(h2clistateWithContSid(cs, sid), [frag]), es);
        } else {
          return cliFinishHeaders(cs, sid, frag, es);
        }
      }
    } else if ((ftype === 0n)) {
      return cliOnData(cs, frame);
    } else {
      return cs;
    }
  }

  /** Queue a new request with the next stream ID (sent as soon as a concurrency slot is free). */
  // local
  /** @caps !actors */
  function cliOnReq(cs: H2CliState, replyTo: Pid<H2ClientReply>, method: string, path: string, headers: ReadonlyMap<string, string>, body: string): H2CliState {
    const sid = h2clistateNextSid(cs);
    const cself = self();
    if ((al_truthy(h2clistateGoawayRecvd(cs)) ||
      (sid > 2147483647n) ||
      (al_len(h2clistateQueue(cs)) >= 4096n))) {
      send(replyTo, H2StreamStarted(cself, -1n));
      return cs;
    } else {
      send(replyTo, H2StreamStarted(cself, sid));
      return cliDispatch(h2clistateWithNextSid(
        h2clistateWithQueue(
          cs,
          append(h2clistateQueue(cs), [makeH2cliqueued(sid, replyTo, method, path, headers, body)])
        ),
        al_wrap((sid + 2n))
      ));
    }
  }

  /** Return t when q holds a queued request for sid. */
  // local
  function cliQueueHas(q: readonly H2CliQueued[], sid: bigint): boolean {
    if ((q === null)) {
      return null;
    } else if ((h2cliqueuedSid(head(q)) === sid)) {
      return true;
    } else {
      return cliQueueHas(tail(q), sid);
    }
  }

  /** Remove the queued request for sid from q. */
  // local
  function cliQueueRemove(q: readonly H2CliQueued[], sid: bigint, acc: readonly H2CliQueued[]): readonly H2CliQueued[] {
    if ((q === null)) {
      return reverse(acc);
    } else if ((h2cliqueuedSid(head(q)) === sid)) {
      return cliQueueRemove(tail(q), sid, acc);
    } else {
      return cliQueueRemove(tail(q), sid, cons(head(q), acc));
    }
  }

  /** Cancel stream sid locally: RST_STREAM an open stream, or drop a queued (never sent) request. */
  // local
  /** @caps !actors */
  function cliCancelStream(cs: H2CliState, sid: bigint, errCode: bigint): H2CliState {
    if (h2clistateStreams(cs).has(sid)) {
      send(h2clistateWriter(cs), H2WCancelAndReset(sid, errCode));
      return cliDispatch(h2clistateWithStreams(cs, mapDel(h2clistateStreams(cs), sid)));
    } else {
      return h2clistateWithQueue(cs, cliQueueRemove(h2clistateQueue(cs), sid, null));
    }
  }

  /**
   * Register a PING waiter; a payload already outstanding (live or stale) or more than 64
   * outstanding pings are refused so ACKs always correlate with exactly one waiter.
   */
  // local
  /** @caps !actors */
  function cliOnPingReq(cs: H2CliState, replyTo: Pid<H2ClientReply>, opaque8: string): H2CliState {
    const pings = h2clistatePings(cs);
    const cself = self();
    const tok = h2clistatePingSeq(cs);
    if ((pings.has(opaque8) || (al_len(pings) >= 64n))) {
      send(replyTo, H2PingStarted(cself, -1n));
      return cs;
    } else {
      send(h2clistateWriter(cs), H2WSendRaw(acrH2FramePing(opaque8, null)));
      send(replyTo, H2PingStarted(cself, tok));
      return h2clistateWithPingSeq(
        h2clistateWithPings(cs, mapPut(pings, opaque8, makeH2pingwait(tok, replyTo))),
        al_wrap((tok + 1n))
      );
    }
  }

  /** Mark the waiter holding token as stale so its late ACK is absorbed without answering anyone. */
  // local
  function cliPingCancelLoop(pings: ReadonlyMap<string, H2PingWait>, ks: readonly string[], tok: bigint): ReadonlyMap<string, H2PingWait> {
    if ((ks === null)) {
      return pings;
    } else {
      const w = pings.get(head(ks));
      if ((h2pingwaitToken(w) === tok)) {
        return mapPut(pings, head(ks), makeH2pingwait(tok, null));
      } else {
        return cliPingCancelLoop(pings, tail(ks), tok);
      }
    }
  }

  /** Client connection coordinator loop: multiplexes streams, flow control, PING, RST_STREAM, and GOAWAY. */
  // local
  /** @caps !actors */
  function h2CliCoordLoop(cs: H2CliState): string {
    const cself = self();
    const writer = h2clistateWriter(cs);
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliReq")) {
      const replyTo = __xar_msg.replyTo;
      const method = __xar_msg.method;
      const path = __xar_msg.path;
      const headers = __xar_msg.headers;
      const body = __xar_msg.body;
      return h2CliCoordLoop(cliOnReq(cs, replyTo, method, path, headers, body));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliPing")) {
      const replyTo = __xar_msg.replyTo;
      const opaque8 = __xar_msg.opaque8;
      return h2CliCoordLoop(cliOnPingReq(cs, replyTo, opaque8));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliPingCancel")) {
      const tok = __xar_msg.token;
      const pings = h2clistatePings(cs);
      return h2CliCoordLoop(h2clistateWithPings(cs, cliPingCancelLoop(pings, mapKeys(pings), tok)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliReset")) {
      const replyTo = __xar_msg.replyTo;
      const sid = __xar_msg.sid;
      const errCode = __xar_msg.errCode;
      const known = (h2clistateStreams(cs).has(sid) ? true : cliQueueHas(h2clistateQueue(cs), sid));
      send(replyTo, H2ResetAns(cself, known));
      return h2CliCoordLoop(cliCancelStream(cs, sid, errCode));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliCancel")) {
      const sid = __xar_msg.sid;
      return h2CliCoordLoop(cliCancelStream(cs, sid, 8n));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliWriterEv")) {
      const sid = __xar_msg.sid;
      const kind = __xar_msg.kind;
      if (((kind === 1n) && h2clistateStreams(cs).has(sid))) {
        return h2CliCoordLoop(cliStreamDone(cs, sid, H2StreamReset(sid, 3n)));
      } else {
        return h2CliCoordLoop(cs);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliCtlAck")) {
      return h2CliCoordLoop(h2clistateWithCtlPending(cs, fxMax(0n, al_wrap((h2clistateCtlPending(cs) - 1n)))));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliClose")) {
      const replyTo = __xar_msg.replyTo;
      monitor(writer);
      send(writer, H2WGoAwayAndClose(0n, 0n, "client close", null));
      {
        const __xar_msg_2 = recvTimeout(2000n); // recv-match
        if (__xar_msg_2 === null) {
          null;
        } else {
          const __xar_m = __xar_msg_2[1];
          if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((p) => al_equal(p, writer))(head(tail(__xar_m))))) {
            const p = head(tail(__xar_m));
            true;
          }
        }
      }
      cliWakeReader(cs);
      cliFailEverything(cs, H2Err("client closed"));
      send(replyTo, H2CloseAns(cself, true));
      return sym("closed");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliInEof")) {
      send(writer, H2WStop(null));
      cliWakeReader(cs);
      cliFailEverything(cs, H2Err("connection closed"));
      return sym("eof");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliInErr")) {
      const code = __xar_msg.code;
      const detail = __xar_msg.detail;
      send(writer, H2WGoAwayAndClose(0n, code, detail, null));
      cliWakeReader(cs);
      cliFailEverything(cs, H2Err(detail));
      return sym("proto-err");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "H2CliInFrame")) {
      const frame = __xar_msg.frame;
      const r = cliOnFrame(cs, frame);
      if ((r === null)) {
        return sym("closed");
      } else {
        return h2CliCoordLoop(cliGrantCredit(r));
      }
    }
    return null;
  }

  /**
   * Establish an HTTP/2 client connection over a transport with an explicit response body bound;
   * the coordinator owns its writer (to receive stream lifecycle events) and reader.
   */
  /** @caps (!io !actors) */
  export function acrH2ConnectTransportOpts(tr: H2Transport, authority: string, scheme: string, maxBody: bigint): H2Client | null {
    const initWire = (acrH2Preface() + acrH2FrameSettings([cons(2n, 0n), cons(4n, 65535n), cons(5n, 16384n), cons(6n, acrH2MaxHeaderList())]));
    const ok = transportWriteAll(tr, initWire, 10000n);
    if ((!al_truthy(ok))) {
      transportClose(tr);
      return null;
    } else {
      const coord = spawn(
        (() => {
          const cself = self();
          const writer = spawn(
            (() => {
              return h2WriterLoop(makeH2wstate(tr, acrH2HpackNew(4096n), 65535n, 65535n, 16384n, new Map(), null, null, null, cself));
            }),
            null
          );
          const reader: Pid<H2ReaderMsg> = spawn(
            (() => {
              transportWatch(tr);
              return h2CliReaderLoop(tr, "", 16384n, cself, acrH2ReaderWindow());
            }),
            null
          );
          return h2CliCoordLoop(makeH2clistate(
            writer,
            reader,
            authority,
            scheme,
            1n,
            0n,
            acrH2HpackNew(4096n),
            new Map(),
            null,
            new Map(),
            0n,
            0n,
            null,
            null,
            65535n,
            0n,
            65535n,
            16384n,
            4096n,
            2147483647n,
            null,
            null,
            maxBody,
            0n,
            0n,
            0n
          ));
        }),
        null
      );
      return makeH2client(coord, authority, scheme);
    }
  }

  /** Establish an HTTP/2 client connection over an existing pluggable H2Transport (h2c or TLS ALPN h2). */
  /** @caps (!io !actors) */
  export function acrH2ConnectTransport(tr: H2Transport, authority: string, scheme: string): H2Client | null {
    return acrH2ConnectTransportOpts(tr, authority, scheme, acrH2DefaultMaxBody());
  }

  /** Connect a cleartext HTTP/2 (h2c) client to host:port with an explicit response body bound. */
  /** @caps (!io !actors) */
  export function acrH2ConnectOpts(host: string, port: bigint, maxBody: bigint): H2Client | null {
    const fd = net.acrTcpConnectOpt(host, port, 10000n);
    if ((fd === null)) {
      return null;
    } else {
      return acrH2ConnectTransportOpts(acrH2TcpTransport(fd), (host + ":" + String(port)), "http", maxBody);
    }
  }

  /** Connect a cleartext HTTP/2 (h2c) client to host:port over ACR non-blocking TCP. */
  /** @caps (!io !actors) */
  export function acrH2Connect(host: string, port: bigint): H2Client | null {
    return acrH2ConnectOpts(host, port, acrH2DefaultMaxBody());
  }

  /** Start an asynchronous HTTP/2 request on client, returning an H2StreamHandle immediately. */
  /** @caps !actors */
  export function acrH2RequestAsync(client: H2Client, method: string, path: string, headers: ReadonlyMap<string, string>, body: string): H2StreamHandle {
    const me = self();
    const coord = h2clientCoord(client);
    send(coord, H2CliReq(me, method, path, headers, body));
    const sid = (() => {
      const __xar_msg = recvTimeout(10000n); // recv-match
      if (__xar_msg === null) {
        return -1n;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2StreamStarted")) {
          const from = __xar_m.from;
          const s = __xar_m.sid;
          if (al_equal(from, coord)) {
            return s;
          }
        }
        return null;
      }
    })();
    return makeH2streamhandle(sid, coord);
  }

  /** Wait up to timeout-ms for an asynchronous HTTP/2 stream handle to complete (the handle stays usable). */
  /** @caps !actors */
  export function acrH2Await(handle: H2StreamHandle, timeoutMs: bigint): H2Result {
    const sid = h2streamhandleStreamId(handle);
    const coord = h2streamhandleCoord(handle);
    if ((sid < 0n)) {
      return H2Err("stream failed to start");
    } else {
      const __xar_msg = recvTimeout(timeoutMs); // recv-match
      if (__xar_msg === null) {
        return H2Err("request timeout");
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2StreamDone")) {
          const from = __xar_m.from;
          const rsid = __xar_m.sid;
          const res = __xar_m.res;
          if ((al_equal(from, coord) && (rsid === sid))) {
            return res;
          }
        }
        return null;
      }
    }
  }

  /**
   * Perform a synchronous request with a deadline; on timeout the stream is cancelled (RST_STREAM
   * CANCEL or dequeued) so no orphaned stream state remains.
   */
  /** @caps !actors */
  export function acrH2RequestTimeout(client: H2Client, method: string, path: string, headers: ReadonlyMap<string, string>, body: string, timeoutMs: bigint): H2Result {
    const h = acrH2RequestAsync(client, method, path, headers, body);
    const r = acrH2Await(h, timeoutMs);
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2Err")) {
      const d = __xar_m.detail;
      if ((al_equal(d, "request timeout") && (h2streamhandleStreamId(h) >= 0n))) {
        send(h2streamhandleCoord(h), H2CliCancel(h2streamhandleStreamId(h)));
      }
      return r;
    }
    return r;
  }

  /** Perform a synchronous HTTP/2 request on client (30 s deadline) and return its H2Result. */
  /** @caps !actors */
  export function acrH2Request(client: H2Client, method: string, path: string, headers: ReadonlyMap<string, string>, body: string): H2Result {
    return acrH2RequestTimeout(client, method, path, headers, body, 30000n);
  }

  /**
   * Cancel an active or queued client stream (RST_STREAM err-code, e.g. 8 for CANCEL, when open);
   * returns nil for unknown or already finished streams.
   */
  /** @caps !actors */
  export function acrH2ResetStream(client: H2Client, streamId: bigint, errCode: bigint): boolean {
    const me = self();
    const coord = h2clientCoord(client);
    send(coord, H2CliReset(me, streamId, errCode));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2ResetAns")) {
        const from = __xar_m.from;
        const ok = __xar_m.ok;
        if (al_equal(from, coord)) {
          return ok;
        }
      }
      return null;
    }
  }

  /**
   * Send an HTTP/2 PING with an 8-byte opaque payload and wait up to timeout-ms for its ACK; returns
   * nil on timeout (the waiter is then marked stale), when the same payload is still outstanding, or
   * when 64 pings are already outstanding.
   */
  /** @caps !actors */
  export function acrH2Ping(client: H2Client, opaque8: string, timeoutMs: bigint): string | null {
    if ((!(al_len(opaque8) === 8n))) {
      return null;
    } else {
      const me = self();
      const coord = h2clientCoord(client);
      send(coord, H2CliPing(me, opaque8));
      const tok = (() => {
        const __xar_msg = recvTimeout(5000n); // recv-match
        if (__xar_msg === null) {
          return -1n;
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2PingStarted")) {
            const from = __xar_m.from;
            const tk = __xar_m.token;
            if (al_equal(from, coord)) {
              return tk;
            }
          }
          return null;
        }
      })();
      if ((tok < 0n)) {
        return null;
      } else {
        const __xar_msg = recvTimeout(timeoutMs); // recv-match
        if (__xar_msg === null) {
          send(coord, H2CliPingCancel(tok));
          return null;
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2PingAns")) {
            const from = __xar_m.from;
            const tk = __xar_m.token;
            const ans = __xar_m.opaque;
            if ((al_equal(from, coord) && (tk === tok))) {
              return ans;
            }
          }
          return null;
        }
      }
    }
  }

  /**
   * Gracefully close an HTTP/2 client connection by sending GOAWAY(NO_ERROR) and closing transport;
   * returns nil at once when the connection already ended (coordinator down).
   */
  /** @caps !actors */
  export function acrH2Close(client: H2Client): boolean {
    const me = self();
    const coord = h2clientCoord(client);
    monitor(coord);
    send(coord, H2CliClose(me));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "H2CloseAns")) {
        const from = __xar_m.from;
        const ok = __xar_m.ok;
        if (al_equal(from, coord)) {
          return ok;
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, coord)) {
          return null;
        }
      }
      return null;
    }
  }

}

