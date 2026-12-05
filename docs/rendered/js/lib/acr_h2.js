// [Alien pure view (js) | 225 fns, 41 structs | 95 effectful]
// effects: spawn=12
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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

// module acr_h2

// export: h2transport, h2tcptransport, h2actortransport, h2transportcmd, h2trread, h2trwrite, h2trclose, h2transportreply, h2trreadres, h2trwriteres, h2trcloseres, h2frame, h2framedecoderes, h2frameok, h2frameneedmore, h2frameerr, hpackintres, hpackintok, hpackinterr, hpackctx, hpackdecoderes, hpackok, hpackerr, h2val, h2vint, h2vstr, h2vhdrs, h2reqmap, h2respmap, h2result, h2ok, h2streamreset, h2goawayerr, h2err, h2client, h2streamhandle, h2server, make-h2frame, h2frame-ftype, h2frame-flags, h2frame-stream-id, h2frame-payload, h2streamhandle-stream-id, hpackctx-entries, hpackctx-size, hpackctx-max-size, acr-h2-preface, acr-h2-encode-frame, acr-h2-decode-frame, acr-h2-frame-settings, acr-h2-frame-settings-ack, acr-h2-frame-ping, acr-h2-frame-goaway, acr-h2-frame-rst-stream, acr-h2-frame-window-update, acr-h2-hpack-int-encode, acr-h2-hpack-int-decode, acr-h2-huffman-encode, acr-h2-huffman-decode, acr-h2-hpack-new, acr-h2-hpack-set-max-size, acr-h2-hpack-set-proto-max, acr-h2-hpack-encode, acr-h2-hpack-decode, acr-h2-tcp-transport, acr-h2-make-transport, acr-h2-response, acr-h2-req-method, acr-h2-req-path, acr-h2-req-scheme, acr-h2-req-authority, acr-h2-req-headers, acr-h2-req-body, acr-h2-req-trailers, acr-h2-default-max-body, acr-h2-max-header-list, acr-h2-max-conn-buffer, acr-h2-max-pending-ctl, acr-h2-max-ctl-frames, acr-h2-reader-window, acr-h2-resp-status, acr-h2-resp-headers, acr-h2-resp-body, acr-h2-serve-transport, acr-h2-serve-transport-opts, acr-h2-start, acr-h2-start-opts, acr-h2-serve, acr-h2-port, acr-h2-stop, acr-h2-connect-transport, acr-h2-connect-transport-opts, acr-h2-connect, acr-h2-connect-opts, acr-h2-request, acr-h2-request-timeout, acr-h2-request-async, acr-h2-await, acr-h2-reset-stream, acr-h2-ping, acr-h2-close

// import acr_net as net

/** Commands accepted by a pluggable custom transport actor (e.g. TLS 1.3 ALPN h2). */
/** @typedef {{ tag: "AcrH2__H2TrRead", replyTo: Pid<AcrH2__H2TransportReply>, maxBytes: bigint, timeoutMs: bigint } | { tag: "AcrH2__H2TrWrite", replyTo: Pid<AcrH2__H2TransportReply>, data: string, timeoutMs: bigint } | { tag: "AcrH2__H2TrClose", replyTo: Pid<AcrH2__H2TransportReply> }} AcrH2__H2TransportCmd */
/** @param {Pid<AcrH2__H2TransportReply>} replyTo @param {bigint} maxBytes @param {bigint} timeoutMs @returns {AcrH2__H2TransportCmd} */
function AcrH2__H2TrRead(replyTo, maxBytes, timeoutMs) { return { tag: "AcrH2__H2TrRead", replyTo, maxBytes, timeoutMs }; }
/** @param {Pid<AcrH2__H2TransportReply>} replyTo @param {string} data @param {bigint} timeoutMs @returns {AcrH2__H2TransportCmd} */
function AcrH2__H2TrWrite(replyTo, data, timeoutMs) { return { tag: "AcrH2__H2TrWrite", replyTo, data, timeoutMs }; }
/** @param {Pid<AcrH2__H2TransportReply>} replyTo @returns {AcrH2__H2TransportCmd} */
function AcrH2__H2TrClose(replyTo) { return { tag: "AcrH2__H2TrClose", replyTo }; }

/** Replies from a pluggable custom transport actor. */
/** @typedef {{ tag: "AcrH2__H2TrReadRes", from: Pid<AcrH2__H2TransportCmd>, data: (string | null) } | { tag: "AcrH2__H2TrWriteRes", from: Pid<AcrH2__H2TransportCmd>, wrote: (bigint | null) } | { tag: "AcrH2__H2TrCloseRes", from: Pid<AcrH2__H2TransportCmd>, ok: boolean }} AcrH2__H2TransportReply */
/** @param {Pid<AcrH2__H2TransportCmd>} from @param {(string | null)} data @returns {AcrH2__H2TransportReply} */
function AcrH2__H2TrReadRes(from, data) { return { tag: "AcrH2__H2TrReadRes", from, data }; }
/** @param {Pid<AcrH2__H2TransportCmd>} from @param {(bigint | null)} wrote @returns {AcrH2__H2TransportReply} */
function AcrH2__H2TrWriteRes(from, wrote) { return { tag: "AcrH2__H2TrWriteRes", from, wrote }; }
/** @param {Pid<AcrH2__H2TransportCmd>} from @param {boolean} ok @returns {AcrH2__H2TransportReply} */
function AcrH2__H2TrCloseRes(from, ok) { return { tag: "AcrH2__H2TrCloseRes", from, ok }; }

/** Pluggable byte-stream transport (cleartext TCP h2c or full-duplex actor-backed TLS 1.3 ALPN h2). */
/** @typedef {{ tag: "AcrH2__H2TcpTransport", fd: bigint } | { tag: "AcrH2__H2ActorTransport", reader: Pid<AcrH2__H2TransportCmd>, writer: Pid<AcrH2__H2TransportCmd> }} AcrH2__H2Transport */
/** @param {bigint} fd @returns {AcrH2__H2Transport} */
function AcrH2__H2TcpTransport(fd) { return { tag: "AcrH2__H2TcpTransport", fd }; }
/** @param {Pid<AcrH2__H2TransportCmd>} reader @param {Pid<AcrH2__H2TransportCmd>} writer @returns {AcrH2__H2Transport} */
function AcrH2__H2ActorTransport(reader, writer) { return { tag: "AcrH2__H2ActorTransport", reader, writer }; }

/** Decoded RFC 9113 HTTP/2 frame header and payload bytes. */
class AcrH2__H2Frame {
  constructor(ftype, flags, streamId, payload) {
    this.ftype = ftype;
    this.flags = flags;
    this.streamId = streamId;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Result of decoding and validating one RFC 9113 frame from a byte buffer. */
/** @typedef {{ tag: "AcrH2__H2FrameOk", frame: AcrH2__H2Frame, rest: string } | { tag: "AcrH2__H2FrameNeedMore" } | { tag: "AcrH2__H2FrameErr", code: bigint, detail: string }} AcrH2__H2FrameDecodeRes */
/** @param {AcrH2__H2Frame} frame @param {string} rest @returns {AcrH2__H2FrameDecodeRes} */
function AcrH2__H2FrameOk(frame, rest) { return { tag: "AcrH2__H2FrameOk", frame, rest }; }
/** @returns {AcrH2__H2FrameDecodeRes} */
function AcrH2__H2FrameNeedMore() { return { tag: "AcrH2__H2FrameNeedMore" }; }
/** @param {bigint} code @param {string} detail @returns {AcrH2__H2FrameDecodeRes} */
function AcrH2__H2FrameErr(code, detail) { return { tag: "AcrH2__H2FrameErr", code, detail }; }

/** Result of decoding an HPACK prefix-coded integer (value and next byte offset). */
/** @typedef {{ tag: "AcrH2__HpackIntOk", val: bigint, nextPos: bigint } | { tag: "AcrH2__HpackIntErr", detail: string }} AcrH2__HpackIntRes */
/** @param {bigint} val @param {bigint} nextPos @returns {AcrH2__HpackIntRes} */
function AcrH2__HpackIntOk(val, nextPos) { return { tag: "AcrH2__HpackIntOk", val, nextPos }; }
/** @param {string} detail @returns {AcrH2__HpackIntRes} */
function AcrH2__HpackIntErr(detail) { return { tag: "AcrH2__HpackIntErr", detail }; }

/** Result of decoding an HPACK string literal (value and next byte offset). */
/** @typedef {{ tag: "AcrH2__HpackStrOk", val: string, nextPos: bigint } | { tag: "AcrH2__HpackStrErr", detail: string }} AcrH2__HpackStrRes */
/** @param {string} val @param {bigint} nextPos @returns {AcrH2__HpackStrRes} */
function AcrH2__HpackStrOk(val, nextPos) { return { tag: "AcrH2__HpackStrOk", val, nextPos }; }
/** @param {string} detail @returns {AcrH2__HpackStrRes} */
function AcrH2__HpackStrErr(detail) { return { tag: "AcrH2__HpackStrErr", detail }; }

/** RFC 7541 HPACK dynamic table state (newest entry at head of entries list) with cached Huffman table. */
class AcrH2__HpackCtx {
  constructor(entries, size, maxSize, protoMaxSize, huff, pendingUpd) {
    this.entries = entries;
    this.size = size;
    this.maxSize = maxSize;
    this.protoMaxSize = protoMaxSize;
    this.huff = huff;
    this.pendingUpd = pendingUpd;
    Object.freeze(this);
  }
}

/** Result of decoding an HPACK header block. */
/** @typedef {{ tag: "AcrH2__HpackOk", headers: readonly [string, string][], ctx: AcrH2__HpackCtx } | { tag: "AcrH2__HpackErr", detail: string }} AcrH2__HpackDecodeRes */
/** @param {readonly [string, string][]} headers @param {AcrH2__HpackCtx} ctx @returns {AcrH2__HpackDecodeRes} */
function AcrH2__HpackOk(headers, ctx) { return { tag: "AcrH2__HpackOk", headers, ctx }; }
/** @param {string} detail @returns {AcrH2__HpackDecodeRes} */
function AcrH2__HpackErr(detail) { return { tag: "AcrH2__HpackErr", detail }; }

/** Tagged union of values stored in HTTP/2 request and response maps. */
/** @typedef {{ tag: "AcrH2__H2VInt", v: bigint } | { tag: "AcrH2__H2VStr", v: string } | { tag: "AcrH2__H2VHdrs", v: ReadonlyMap<string, string> }} AcrH2__H2Val */
/** @param {bigint} v @returns {AcrH2__H2Val} */
function AcrH2__H2VInt(v) { return { tag: "AcrH2__H2VInt", v }; }
/** @param {string} v @returns {AcrH2__H2Val} */
function AcrH2__H2VStr(v) { return { tag: "AcrH2__H2VStr", v }; }
/** @param {ReadonlyMap<string, string>} v @returns {AcrH2__H2Val} */
function AcrH2__H2VHdrs(v) { return { tag: "AcrH2__H2VHdrs", v }; }

/** HTTP/2 request map containing :method, :path, :scheme, :authority, :headers, :trailers, :body. */
/** @typedef {ReadonlyMap<string, AcrH2__H2Val>} AcrH2__H2ReqMap */

/** HTTP/2 response map containing :status, :headers, :body. */
/** @typedef {ReadonlyMap<string, AcrH2__H2Val>} AcrH2__H2RespMap */

/** Outcome of an HTTP/2 client request; trailers are kept apart from the initial response headers. */
/** @typedef {{ tag: "AcrH2__H2Ok", status: bigint, headers: ReadonlyMap<string, string>, body: string, streamId: bigint, trailers: ReadonlyMap<string, string> } | { tag: "AcrH2__H2StreamReset", streamId: bigint, errCode: bigint } | { tag: "AcrH2__H2GoAwayErr", lastStreamId: bigint, errCode: bigint, debug: string } | { tag: "AcrH2__H2Err", detail: string }} AcrH2__H2Result */
/** @param {bigint} status @param {ReadonlyMap<string, string>} headers @param {string} body @param {bigint} streamId @param {ReadonlyMap<string, string>} trailers @returns {AcrH2__H2Result} */
function AcrH2__H2Ok(status, headers, body, streamId, trailers) { return { tag: "AcrH2__H2Ok", status, headers, body, streamId, trailers }; }
/** @param {bigint} streamId @param {bigint} errCode @returns {AcrH2__H2Result} */
function AcrH2__H2StreamReset(streamId, errCode) { return { tag: "AcrH2__H2StreamReset", streamId, errCode }; }
/** @param {bigint} lastStreamId @param {bigint} errCode @param {string} debug @returns {AcrH2__H2Result} */
function AcrH2__H2GoAwayErr(lastStreamId, errCode, debug) { return { tag: "AcrH2__H2GoAwayErr", lastStreamId, errCode, debug }; }
/** @param {string} detail @returns {AcrH2__H2Result} */
function AcrH2__H2Err(detail) { return { tag: "AcrH2__H2Err", detail }; }

/** Pending outbound DATA buffer for one stream awaiting connection or stream flow-control window. */
class AcrH2__H2PendingData {
  constructor(sid, data, off, endStream) {
    this.sid = sid;
    this.data = data;
    this.off = off;
    this.endStream = endStream;
    Object.freeze(this);
  }
}

/** Commands accepted by a connection's dedicated writer actor. */
/** @typedef {{ tag: "AcrH2__H2WSendRaw", wire: string } | { tag: "AcrH2__H2WSendCtl", wire: string } | { tag: "AcrH2__H2WOpenStream", sid: bigint } | { tag: "AcrH2__H2WSendReq", sid: bigint, method: string, path: string, scheme: string, authority: string, headers: ReadonlyMap<string, string>, body: string } | { tag: "AcrH2__H2WSendResp", sid: bigint, status: bigint, headers: ReadonlyMap<string, string>, body: string } | { tag: "AcrH2__H2WWindowUpdate", sid: bigint, inc: bigint } | { tag: "AcrH2__H2WPeerSettings", maxFrame: bigint, initWin: bigint, hdrTbl: bigint } | { tag: "AcrH2__H2WCancelStream", sid: bigint } | { tag: "AcrH2__H2WCancelAndReset", sid: bigint, errCode: bigint } | { tag: "AcrH2__H2WResetIfOpen", sid: bigint, errCode: bigint } | { tag: "AcrH2__H2WGoAway", lastSid: bigint, errCode: bigint, debug: string } | { tag: "AcrH2__H2WGoAwayAndClose", lastSid: bigint, errCode: bigint, debug: string, replyTo: (Pid<AcrH2__H2WriterAck> | null) } | { tag: "AcrH2__H2WStop", replyTo: (Pid<AcrH2__H2WriterAck> | null) }} AcrH2__H2WriterCmd */
/** @param {string} wire @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WSendRaw(wire) { return { tag: "AcrH2__H2WSendRaw", wire }; }
/** @param {string} wire @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WSendCtl(wire) { return { tag: "AcrH2__H2WSendCtl", wire }; }
/** @param {bigint} sid @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WOpenStream(sid) { return { tag: "AcrH2__H2WOpenStream", sid }; }
/** @param {bigint} sid @param {string} method @param {string} path @param {string} scheme @param {string} authority @param {ReadonlyMap<string, string>} headers @param {string} body @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WSendReq(sid, method, path, scheme, authority, headers, body) { return { tag: "AcrH2__H2WSendReq", sid, method, path, scheme, authority, headers, body }; }
/** @param {bigint} sid @param {bigint} status @param {ReadonlyMap<string, string>} headers @param {string} body @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WSendResp(sid, status, headers, body) { return { tag: "AcrH2__H2WSendResp", sid, status, headers, body }; }
/** @param {bigint} sid @param {bigint} inc @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WWindowUpdate(sid, inc) { return { tag: "AcrH2__H2WWindowUpdate", sid, inc }; }
/** @param {bigint} maxFrame @param {bigint} initWin @param {bigint} hdrTbl @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WPeerSettings(maxFrame, initWin, hdrTbl) { return { tag: "AcrH2__H2WPeerSettings", maxFrame, initWin, hdrTbl }; }
/** @param {bigint} sid @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WCancelStream(sid) { return { tag: "AcrH2__H2WCancelStream", sid }; }
/** @param {bigint} sid @param {bigint} errCode @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WCancelAndReset(sid, errCode) { return { tag: "AcrH2__H2WCancelAndReset", sid, errCode }; }
/** @param {bigint} sid @param {bigint} errCode @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WResetIfOpen(sid, errCode) { return { tag: "AcrH2__H2WResetIfOpen", sid, errCode }; }
/** @param {bigint} lastSid @param {bigint} errCode @param {string} debug @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WGoAway(lastSid, errCode, debug) { return { tag: "AcrH2__H2WGoAway", lastSid, errCode, debug }; }
/** @param {bigint} lastSid @param {bigint} errCode @param {string} debug @param {(Pid<AcrH2__H2WriterAck> | null)} replyTo @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WGoAwayAndClose(lastSid, errCode, debug, replyTo) { return { tag: "AcrH2__H2WGoAwayAndClose", lastSid, errCode, debug, replyTo }; }
/** @param {(Pid<AcrH2__H2WriterAck> | null)} replyTo @returns {AcrH2__H2WriterCmd} */
function AcrH2__H2WStop(replyTo) { return { tag: "AcrH2__H2WStop", replyTo }; }

/** Synchronous completion acknowledgement from the writer actor on shutdown. */
/** @typedef {{ tag: "AcrH2__H2WDone", from: Pid<AcrH2__H2WriterCmd> }} AcrH2__H2WriterAck */
/** @param {Pid<AcrH2__H2WriterCmd>} from @returns {AcrH2__H2WriterAck} */
function AcrH2__H2WDone(from) { return { tag: "AcrH2__H2WDone", from }; }

/** Replies sent from the client coordinator actor to callers. */
/** @typedef {{ tag: "AcrH2__H2StreamStarted", from: Pid<AcrH2__H2ClientCmd>, sid: bigint } | { tag: "AcrH2__H2StreamDone", from: Pid<AcrH2__H2ClientCmd>, sid: bigint, res: AcrH2__H2Result } | { tag: "AcrH2__H2PingStarted", from: Pid<AcrH2__H2ClientCmd>, token: bigint } | { tag: "AcrH2__H2PingAns", from: Pid<AcrH2__H2ClientCmd>, token: bigint, opaque: (string | null) } | { tag: "AcrH2__H2ResetAns", from: Pid<AcrH2__H2ClientCmd>, ok: boolean } | { tag: "AcrH2__H2CloseAns", from: Pid<AcrH2__H2ClientCmd>, ok: boolean }} AcrH2__H2ClientReply */
/** @param {Pid<AcrH2__H2ClientCmd>} from @param {bigint} sid @returns {AcrH2__H2ClientReply} */
function AcrH2__H2StreamStarted(from, sid) { return { tag: "AcrH2__H2StreamStarted", from, sid }; }
/** @param {Pid<AcrH2__H2ClientCmd>} from @param {bigint} sid @param {AcrH2__H2Result} res @returns {AcrH2__H2ClientReply} */
function AcrH2__H2StreamDone(from, sid, res) { return { tag: "AcrH2__H2StreamDone", from, sid, res }; }
/** @param {Pid<AcrH2__H2ClientCmd>} from @param {bigint} token @returns {AcrH2__H2ClientReply} */
function AcrH2__H2PingStarted(from, token) { return { tag: "AcrH2__H2PingStarted", from, token }; }
/** @param {Pid<AcrH2__H2ClientCmd>} from @param {bigint} token @param {(string | null)} opaque @returns {AcrH2__H2ClientReply} */
function AcrH2__H2PingAns(from, token, opaque) { return { tag: "AcrH2__H2PingAns", from, token, opaque }; }
/** @param {Pid<AcrH2__H2ClientCmd>} from @param {boolean} ok @returns {AcrH2__H2ClientReply} */
function AcrH2__H2ResetAns(from, ok) { return { tag: "AcrH2__H2ResetAns", from, ok }; }
/** @param {Pid<AcrH2__H2ClientCmd>} from @param {boolean} ok @returns {AcrH2__H2ClientReply} */
function AcrH2__H2CloseAns(from, ok) { return { tag: "AcrH2__H2CloseAns", from, ok }; }

/** Commands, writer events, and incoming frame events handled by the client coordinator actor. */
/** @typedef {{ tag: "AcrH2__H2CliReq", replyTo: Pid<AcrH2__H2ClientReply>, method: string, path: string, headers: ReadonlyMap<string, string>, body: string } | { tag: "AcrH2__H2CliPing", replyTo: Pid<AcrH2__H2ClientReply>, opaque8: string } | { tag: "AcrH2__H2CliPingCancel", token: bigint } | { tag: "AcrH2__H2CliReset", replyTo: Pid<AcrH2__H2ClientReply>, sid: bigint, errCode: bigint } | { tag: "AcrH2__H2CliCancel", sid: bigint } | { tag: "AcrH2__H2CliClose", replyTo: Pid<AcrH2__H2ClientReply> } | { tag: "AcrH2__H2CliWriterEv", sid: bigint, kind: bigint } | { tag: "AcrH2__H2CliCtlAck" } | { tag: "AcrH2__H2CliInFrame", frame: AcrH2__H2Frame } | { tag: "AcrH2__H2CliInErr", code: bigint, detail: string } | { tag: "AcrH2__H2CliInEof" }} AcrH2__H2ClientCmd */
/** @param {Pid<AcrH2__H2ClientReply>} replyTo @param {string} method @param {string} path @param {ReadonlyMap<string, string>} headers @param {string} body @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliReq(replyTo, method, path, headers, body) { return { tag: "AcrH2__H2CliReq", replyTo, method, path, headers, body }; }
/** @param {Pid<AcrH2__H2ClientReply>} replyTo @param {string} opaque8 @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliPing(replyTo, opaque8) { return { tag: "AcrH2__H2CliPing", replyTo, opaque8 }; }
/** @param {bigint} token @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliPingCancel(token) { return { tag: "AcrH2__H2CliPingCancel", token }; }
/** @param {Pid<AcrH2__H2ClientReply>} replyTo @param {bigint} sid @param {bigint} errCode @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliReset(replyTo, sid, errCode) { return { tag: "AcrH2__H2CliReset", replyTo, sid, errCode }; }
/** @param {bigint} sid @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliCancel(sid) { return { tag: "AcrH2__H2CliCancel", sid }; }
/** @param {Pid<AcrH2__H2ClientReply>} replyTo @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliClose(replyTo) { return { tag: "AcrH2__H2CliClose", replyTo }; }
/** @param {bigint} sid @param {bigint} kind @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliWriterEv(sid, kind) { return { tag: "AcrH2__H2CliWriterEv", sid, kind }; }
/** @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliCtlAck() { return { tag: "AcrH2__H2CliCtlAck" }; }
/** @param {AcrH2__H2Frame} frame @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliInFrame(frame) { return { tag: "AcrH2__H2CliInFrame", frame }; }
/** @param {bigint} code @param {string} detail @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliInErr(code, detail) { return { tag: "AcrH2__H2CliInErr", code, detail }; }
/** @returns {AcrH2__H2ClientCmd} */
function AcrH2__H2CliInEof() { return { tag: "AcrH2__H2CliInEof" }; }

/** Per-stream client receive assembly state (clen is -1 when no content-length was received). */
class AcrH2__H2CliStream {
  constructor(replyTo, method, status, headers, bodyChunks, recvBytes, clen, recvWin, recvConsumed, headersDone) {
    this.replyTo = replyTo;
    this.method = method;
    this.status = status;
    this.headers = headers;
    this.bodyChunks = bodyChunks;
    this.recvBytes = recvBytes;
    this.clen = clen;
    this.recvWin = recvWin;
    this.recvConsumed = recvConsumed;
    this.headersDone = headersDone;
    Object.freeze(this);
  }
}

/** A client request with an assigned stream ID waiting for a peer MAX_CONCURRENT_STREAMS slot. */
class AcrH2__H2CliQueued {
  constructor(sid, replyTo, method, path, headers, body) {
    this.sid = sid;
    this.replyTo = replyTo;
    this.method = method;
    this.path = path;
    this.headers = headers;
    this.body = body;
    Object.freeze(this);
  }
}

/** Outstanding client PING keyed by opaque payload; a nil reply-to marks a timed-out (stale) waiter. */
class AcrH2__H2PingWait {
  constructor(token, replyTo) {
    this.token = token;
    this.replyTo = replyTo;
    Object.freeze(this);
  }
}

/**
 * Complete client coordinator state threaded through its actor loop; ctl-pending counts control
 * replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames received,
 * and rd-consumed counts frames awaiting a reader credit refill.
 */
class AcrH2__H2CliState {
  constructor(writer, reader, authority, scheme, nextSid, lastSent, hpack, streams, queue, pings, pingSeq, contSid, contChunks, contEs, connWin, connConsumed, peerInitWin, peerMaxFrame, peerHdrTbl, peerMaxStreams, gotSettings, goawayRecvd, maxBody, ctlPending, ctlRecv, rdConsumed) {
    this.writer = writer;
    this.reader = reader;
    this.authority = authority;
    this.scheme = scheme;
    this.nextSid = nextSid;
    this.lastSent = lastSent;
    this.hpack = hpack;
    this.streams = streams;
    this.queue = queue;
    this.pings = pings;
    this.pingSeq = pingSeq;
    this.contSid = contSid;
    this.contChunks = contChunks;
    this.contEs = contEs;
    this.connWin = connWin;
    this.connConsumed = connConsumed;
    this.peerInitWin = peerInitWin;
    this.peerMaxFrame = peerMaxFrame;
    this.peerHdrTbl = peerHdrTbl;
    this.peerMaxStreams = peerMaxStreams;
    this.gotSettings = gotSettings;
    this.goawayRecvd = goawayRecvd;
    this.maxBody = maxBody;
    this.ctlPending = ctlPending;
    this.ctlRecv = ctlRecv;
    this.rdConsumed = rdConsumed;
    Object.freeze(this);
  }
}

/** Handle to a multiplexed HTTP/2 client connection. */
class AcrH2__H2Client {
  constructor(coord, authority, scheme) {
    this.coord = coord;
    this.authority = authority;
    this.scheme = scheme;
    Object.freeze(this);
  }
}

/** Handle to an in-flight asynchronous HTTP/2 client stream. */
class AcrH2__H2StreamHandle {
  constructor(streamId, coord) {
    this.streamId = streamId;
    this.coord = coord;
    Object.freeze(this);
  }
}

/** Per-stream server receive assembly state (clen is -1 when no content-length was received). */
class AcrH2__H2SrvStream {
  constructor(method, path, scheme, authority, headers, bodyChunks, recvBytes, clen, recvWin, recvConsumed) {
    this.method = method;
    this.path = path;
    this.scheme = scheme;
    this.authority = authority;
    this.headers = headers;
    this.bodyChunks = bodyChunks;
    this.recvBytes = recvBytes;
    this.clen = clen;
    this.recvWin = recvWin;
    this.recvConsumed = recvConsumed;
    Object.freeze(this);
  }
}

/** Incoming frame events, writer/handler lifecycle events, and control signals for a server connection. */
/** @typedef {{ tag: "AcrH2__H2SrvInFrame", frame: AcrH2__H2Frame } | { tag: "AcrH2__H2SrvInErr", code: bigint, detail: string } | { tag: "AcrH2__H2SrvInEof" } | { tag: "AcrH2__H2SrvWriterEv", sid: bigint, kind: bigint } | { tag: "AcrH2__H2SrvCtlAck" } | { tag: "AcrH2__H2SrvHandlerDone", sid: bigint } | { tag: "AcrH2__H2SrvStopConn" }} AcrH2__H2SrvCoordMsg */
/** @param {AcrH2__H2Frame} frame @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvInFrame(frame) { return { tag: "AcrH2__H2SrvInFrame", frame }; }
/** @param {bigint} code @param {string} detail @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvInErr(code, detail) { return { tag: "AcrH2__H2SrvInErr", code, detail }; }
/** @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvInEof() { return { tag: "AcrH2__H2SrvInEof" }; }
/** @param {bigint} sid @param {bigint} kind @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvWriterEv(sid, kind) { return { tag: "AcrH2__H2SrvWriterEv", sid, kind }; }
/** @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvCtlAck() { return { tag: "AcrH2__H2SrvCtlAck" }; }
/** @param {bigint} sid @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvHandlerDone(sid) { return { tag: "AcrH2__H2SrvHandlerDone", sid }; }
/** @returns {AcrH2__H2SrvCoordMsg} */
function AcrH2__H2SrvStopConn() { return { tag: "AcrH2__H2SrvStopConn" }; }

/**
 * Receive credit a coordinator grants its frame reader actor, bounding frames in flight between them
 * so a flood cannot grow the coordinator mailbox without limit.
 */
/** @typedef {{ tag: "AcrH2__H2RdCredit", n: bigint } | { tag: "AcrH2__H2RdStop" }} AcrH2__H2ReaderMsg */
/** @param {bigint} n @returns {AcrH2__H2ReaderMsg} */
function AcrH2__H2RdCredit(n) { return { tag: "AcrH2__H2RdCredit", n }; }
/** @returns {AcrH2__H2ReaderMsg} */
function AcrH2__H2RdStop() { return { tag: "AcrH2__H2RdStop" }; }

/**
 * Complete server connection coordinator state; active maps a stream ID to a bit set
 * (1 = stream open until its response ends or it is reset, 2 = handler still running). buffered is
 * the total request-body bytes held across live streams (bounded by buf-max), ctl-pending counts
 * control replies handed to the writer but not yet flushed, ctl-recv counts PING/SETTINGS frames
 * received on this connection, and rd-consumed counts frames awaiting a reader credit refill.
 */
class AcrH2__H2SrvState {
  constructor(writer, reader, hpack, streams, active, contSid, contChunks, contEs, connWin, connConsumed, lastSid, peerInitWin, peerMaxFrame, peerHdrTbl, gotSettings, maxBody, maxStreams, buffered, bufMax, ctlPending, ctlRecv, rdConsumed) {
    this.writer = writer;
    this.reader = reader;
    this.hpack = hpack;
    this.streams = streams;
    this.active = active;
    this.contSid = contSid;
    this.contChunks = contChunks;
    this.contEs = contEs;
    this.connWin = connWin;
    this.connConsumed = connConsumed;
    this.lastSid = lastSid;
    this.peerInitWin = peerInitWin;
    this.peerMaxFrame = peerMaxFrame;
    this.peerHdrTbl = peerHdrTbl;
    this.gotSettings = gotSettings;
    this.maxBody = maxBody;
    this.maxStreams = maxStreams;
    this.buffered = buffered;
    this.bufMax = bufMax;
    this.ctlPending = ctlPending;
    this.ctlRecv = ctlRecv;
    this.rdConsumed = rdConsumed;
    Object.freeze(this);
  }
}

/** Signal from a handler actor to its watcher that the response was handed to the writer. */
/** @typedef {{ tag: "AcrH2__H2HandlerFin" }} AcrH2__H2HandlerWatchMsg */
/** @returns {AcrH2__H2HandlerWatchMsg} */
function AcrH2__H2HandlerFin() { return { tag: "AcrH2__H2HandlerFin" }; }

/** Messages handled by the server manager / connection tracker actor. */
/** @typedef {{ tag: "AcrH2__H2MgrAccept", cfd: bigint } | { tag: "AcrH2__H2MgrAccepterDone" } | { tag: "AcrH2__H2MgrConnDone", cpid: Pid<AcrH2__H2SrvCoordMsg> } | { tag: "AcrH2__H2MgrStop", replyTo: Pid<AcrH2__H2SrvMgrReply> }} AcrH2__H2SrvMgrMsg */
/** @param {bigint} cfd @returns {AcrH2__H2SrvMgrMsg} */
function AcrH2__H2MgrAccept(cfd) { return { tag: "AcrH2__H2MgrAccept", cfd }; }
/** @returns {AcrH2__H2SrvMgrMsg} */
function AcrH2__H2MgrAccepterDone() { return { tag: "AcrH2__H2MgrAccepterDone" }; }
/** @param {Pid<AcrH2__H2SrvCoordMsg>} cpid @returns {AcrH2__H2SrvMgrMsg} */
function AcrH2__H2MgrConnDone(cpid) { return { tag: "AcrH2__H2MgrConnDone", cpid }; }
/** @param {Pid<AcrH2__H2SrvMgrReply>} replyTo @returns {AcrH2__H2SrvMgrMsg} */
function AcrH2__H2MgrStop(replyTo) { return { tag: "AcrH2__H2MgrStop", replyTo }; }

/** Reply from the server manager confirming shutdown. */
/** @typedef {{ tag: "AcrH2__H2MgrStopped", from: Pid<AcrH2__H2SrvMgrMsg> }} AcrH2__H2SrvMgrReply */
/** @param {Pid<AcrH2__H2SrvMgrMsg>} from @returns {AcrH2__H2SrvMgrReply} */
function AcrH2__H2MgrStopped(from) { return { tag: "AcrH2__H2MgrStopped", from }; }

/** Running multiplexed HTTP/2 server handle. */
class AcrH2__H2Server {
  constructor(lfd, port, mgr) {
    this.lfd = lfd;
    this.port = port;
    this.mgr = mgr;
    Object.freeze(this);
  }
}

/** Stop request for the server accept loop actor. */
/** @typedef {{ tag: "AcrH2__H2AcceptStop" }} AcrH2__H2AcceptMsg */
/** @returns {AcrH2__H2AcceptMsg} */
function AcrH2__H2AcceptStop() { return { tag: "AcrH2__H2AcceptStop" }; }

/** Result of reading exact byte count from a transport with leftover buffer. */
/** @typedef {{ tag: "AcrH2__H2ExactOk", data: string, rest: string } | { tag: "AcrH2__H2ExactEof" }} AcrH2__H2ExactRes */
/** @param {string} data @param {string} rest @returns {AcrH2__H2ExactRes} */
function AcrH2__H2ExactOk(data, rest) { return { tag: "AcrH2__H2ExactOk", data, rest }; }
/** @returns {AcrH2__H2ExactRes} */
function AcrH2__H2ExactEof() { return { tag: "AcrH2__H2ExactEof" }; }

/**
 * Validated RFC 9113 header block: err is "" when well-formed, status is -1 when absent,
 * and clen is the declared content-length or -1.
 */
class AcrH2__H2ParsedHeaders {
  constructor(err, method, path, scheme, authority, status, headers, clen) {
    this.err = err;
    this.method = method;
    this.path = path;
    this.scheme = scheme;
    this.authority = authority;
    this.status = status;
    this.headers = headers;
    this.clen = clen;
    Object.freeze(this);
  }
}

/** Parsed SETTINGS frame values threaded across updates. */
class AcrH2__H2SettingsVals {
  constructor(ok, errCode, hdrTbl, initWin, maxFrame, maxStreams) {
    this.ok = ok;
    this.errCode = errCode;
    this.hdrTbl = hdrTbl;
    this.initWin = initWin;
    this.maxFrame = maxFrame;
    this.maxStreams = maxStreams;
    Object.freeze(this);
  }
}

/**
 * Writer actor state: open-stream send windows (swins doubles as the set of streams the writer
 * may still send on), pending DATA, and the coordinator to notify when a stream ends or resets.
 */
class AcrH2__H2WState {
  constructor(tr, hpack, connWin, peerInitWin, maxFrame, swins, pending, closed, srvOwner, cliOwner) {
    this.tr = tr;
    this.hpack = hpack;
    this.connWin = connWin;
    this.peerInitWin = peerInitWin;
    this.maxFrame = maxFrame;
    this.swins = swins;
    this.pending = pending;
    this.closed = closed;
    this.srvOwner = srvOwner;
    this.cliOwner = cliOwner;
    Object.freeze(this);
  }
}

/** Precomputed RFC 7541 Appendix B Huffman encode/decode tables. */
class AcrH2__H2HuffTable {
  constructor(codes, lens, trieLeft, trieRight, trieSym) {
    this.codes = codes;
    this.lens = lens;
    this.trieLeft = trieLeft;
    this.trieRight = trieRight;
    this.trieSym = trieSym;
    Object.freeze(this);
  }
}

/** State threaded while inserting symbols into the Huffman binary decode trie. */
class AcrH2__HuffTrieAcc {
  constructor(left, right, syms, alloc) {
    this.left = left;
    this.right = right;
    this.syms = syms;
    this.alloc = alloc;
    Object.freeze(this);
  }
}

/** Result of flushing complete bytes from the Huffman bit accumulator. */
class AcrH2__HuffFlushRes {
  constructor(acc, nbits, out) {
    this.acc = acc;
    this.nbits = nbits;
    this.out = out;
    Object.freeze(this);
  }
}

/** Result of decoding 8 bits of one Huffman input octet. */
class AcrH2__HuffDecStep {
  constructor(ok, node, bitsInSym, allOnes, out, count) {
    this.ok = ok;
    this.node = node;
    this.bitsInSym = bitsInSym;
    this.allOnes = allOnes;
    this.out = out;
    this.count = count;
    Object.freeze(this);
  }
}

/** Result of one round-robin pass draining pending outbound DATA frames. */
class AcrH2__DrainPassRes {
  constructor(ws, progressed) {
    this.ws = ws;
    this.progressed = progressed;
    Object.freeze(this);
  }
}

/** Result of reading one full validated frame from a transport. */
class AcrH2__ReadFrameRes {
  constructor(tag, frame, errCode, errDetail, rest) {
    this.tag = tag;
    this.frame = frame;
    this.errCode = errCode;
    this.errDetail = errDetail;
    this.rest = rest;
    Object.freeze(this);
  }
}

/** Return the 24-byte RFC 9113 client connection preface. */
/** @returns {string} */
function acr_h2__acrH2Preface() {
  return "PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n";
}

/** Encode an unsigned 16-bit integer as 2 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_h2__u16Be(v) {
  return bytesConcat([bytesByte(((v >> 8n) & 255n)), bytesByte((v & 255n))]);
}

/** Encode an unsigned 24-bit integer as 3 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_h2__u24Be(v) {
  return bytesConcat([bytesByte(((v >> 16n) & 255n)), bytesByte(((v >> 8n) & 255n)), bytesByte((v & 255n))]);
}

/** Encode an unsigned 32-bit integer as 4 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_h2__u32Be(v) {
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
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_h2__readU16Be(s, off) {
  return (al_wrap((al_at(s, off) << 8n)) | al_at(s, al_wrap((off + 1n))));
}

/** Read an unsigned 24-bit big-endian integer from s at offset off. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_h2__readU24Be(s, off) {
  return (al_wrap((al_at(s, off) << 16n)) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 8n)) | al_at(s, al_wrap((off + 2n)))));
}

/** Read an unsigned 32-bit big-endian integer from s at offset off. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_h2__readU32Be(s, off) {
  return (al_wrap((al_at(s, off) << 24n)) | (al_wrap((al_at(s, al_wrap((off + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((off + 2n))) << 8n)) | al_at(s, al_wrap((off + 3n))))));
}

/** Read a 31-bit big-endian integer (masking the reserved MSB) from s at offset off. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_h2__readU31Be(s, off) {
  return (acr_h2__readU32Be(s, off) & 2147483647n);
}

/** Parse a non-negative ASCII decimal integer string, returning -1 on invalid input. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function acr_h2__parseDecLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c < 48n) || (c > 57n))) {
      return -1n;
    } else {
      return acr_h2__parseDecLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
    }
  }
}

/** Parse a non-empty ASCII decimal string into an integer, or -1 if malformed. */
// local
/** @param {string} s @returns {bigint} */
function acr_h2__parseDec(s) {
  const n = al_len(s);
  if (((n <= 0n) || (n > 12n))) {
    return -1n;
  } else {
    return acr_h2__parseDecLoop(s, 0n, n, 0n);
  }
}

/** Return the smaller of two fixnums. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_h2__fxMin(a, b) {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Return the larger of two fixnums. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_h2__fxMax(a, b) {
  if ((a > b)) {
    return a;
  } else {
    return b;
  }
}

/** Encode one RFC 9113 frame with 9-byte header (24-bit len, 8-bit type, 8-bit flags, 31-bit stream ID). */
/** @param {bigint} ftype @param {bigint} flags @param {bigint} streamId @param {string} payload @returns {string} */
function acr_h2__acrH2EncodeFrame(ftype, flags, streamId, payload) {
  const plen = al_len(payload);
  const sid = (streamId & 2147483647n);
  return bytesConcat(
    [
      acr_h2__u24Be(plen),
      bytesByte((ftype & 255n)),
      bytesByte((flags & 255n)),
      acr_h2__u32Be(sid),
      payload
    ]
  );
}

/** Validate padding length inside a PADDED DATA or HEADERS payload, returning t if valid. */
// local
/** @param {bigint} ftype @param {bigint} flags @param {string} payload @returns {boolean} */
function acr_h2__validatePaddedPayload(ftype, flags, payload) {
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
/** @param {AcrH2__H2Frame} frame @returns {([bigint, string] | null)} */
function acr_h2__validateH2Frame(frame) {
  const ftype = acr_h2__h2frameFtype(frame);
  const flags = acr_h2__h2frameFlags(frame);
  const sid = acr_h2__h2frameStreamId(frame);
  const payload = acr_h2__h2framePayload(frame);
  const plen = al_len(acr_h2__h2framePayload(frame));
  if ((ftype === 0n)) {
    if ((sid === 0n)) {
      return cons(1n, "DATA frame on stream 0");
    } else if ((!(al_truthy(acr_h2__validatePaddedPayload(0n, flags, payload))))) {
      return cons(1n, "DATA pad length exceeds payload");
    } else {
      return null;
    }
  } else if ((ftype === 1n)) {
    if ((sid === 0n)) {
      return cons(1n, "HEADERS frame on stream 0");
    } else if ((!(al_truthy(acr_h2__validatePaddedPayload(1n, flags, payload))))) {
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
    } else if ((acr_h2__readU31Be(payload, 0n) === 0n)) {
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
/** @param {string} buf @param {bigint} maxFrameSize @returns {AcrH2__H2FrameDecodeRes} */
function acr_h2__acrH2DecodeFrame(buf, maxFrameSize) {
  const blen = al_len(buf);
  if ((blen < 9n)) {
    return AcrH2__H2FrameNeedMore();
  } else {
    const plen = acr_h2__readU24Be(buf, 0n);
    const ftype = al_at(buf, 3n);
    const flags = al_at(buf, 4n);
    const sid = acr_h2__readU31Be(buf, 5n);
    if ((plen > maxFrameSize)) {
      return AcrH2__H2FrameErr(6n, "frame length exceeds SETTINGS_MAX_FRAME_SIZE");
    } else if ((blen < al_wrap((9n + plen)))) {
      return AcrH2__H2FrameNeedMore();
    } else {
      const payload = al_sub(buf, 9n, al_wrap((9n + plen)));
      const rest = ((blen === al_wrap((9n + plen))) ? "" : al_sub(buf, al_wrap((9n + plen)), blen));
      const frame = acr_h2__makeH2frame(ftype, flags, sid, payload);
      const verr = acr_h2__validateH2Frame(frame);
      if ((verr === null)) {
        return AcrH2__H2FrameOk(frame, rest);
      } else {
        return AcrH2__H2FrameErr(head(verr), tail(verr));
      }
    }
  }
}

/** Encode a list of (id . value) settings pairs into a SETTINGS frame payload. */
// local
/** @param {readonly [bigint, bigint][]} pairs @param {readonly string[]} acc @returns {string} */
function acr_h2__encodeSettingsLoop(pairs, acc) {
  if ((pairs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const p = head(pairs);
    const chunk = (acr_h2__u16Be(head(p)) + acr_h2__u32Be(tail(p)));
    return acr_h2__encodeSettingsLoop(tail(pairs), cons(chunk, acc));
  }
}

/** Build a SETTINGS frame from a list of (setting-id . value) pairs. */
/** @param {readonly [bigint, bigint][]} pairs @returns {string} */
function acr_h2__acrH2FrameSettings(pairs) {
  return acr_h2__acrH2EncodeFrame(4n, 0n, 0n, acr_h2__encodeSettingsLoop(pairs, null));
}

/** Build an empty SETTINGS ACK frame. */
/** @returns {string} */
function acr_h2__acrH2FrameSettingsAck() {
  return acr_h2__acrH2EncodeFrame(4n, 1n, 0n, "");
}

/** Build a PING (ack=nil) or PING ACK (ack=t) frame with an 8-byte opaque payload. */
/** @param {string} opaque8 @param {boolean} ack @returns {string} */
function acr_h2__acrH2FramePing(opaque8, ack) {
  const n = al_len(opaque8);
  const p8 = ((n === 8n) ? opaque8 : ((n > 8n) ? al_sub(opaque8, 0n, 8n) : (opaque8 + al_sub("x00x00x00x00x00x00x00x00", 0n, al_wrap((8n - n))))));
  return acr_h2__acrH2EncodeFrame(6n, (al_truthy(ack) ? 1n : 0n), 0n, p8);
}

/** Build a GOAWAY frame carrying last-stream-id, error-code, and optional debug bytes. */
/** @param {bigint} lastSid @param {bigint} errCode @param {string} debug @returns {string} */
function acr_h2__acrH2FrameGoaway(lastSid, errCode, debug) {
  const payload = (acr_h2__u32Be((lastSid & 2147483647n)) + acr_h2__u32Be(errCode) + debug);
  return acr_h2__acrH2EncodeFrame(7n, 0n, 0n, payload);
}

/** Build a RST_STREAM frame for stream-id with a 32-bit error code. */
/** @param {bigint} sid @param {bigint} errCode @returns {string} */
function acr_h2__acrH2FrameRstStream(sid, errCode) {
  return acr_h2__acrH2EncodeFrame(3n, 0n, sid, acr_h2__u32Be(errCode));
}

/** Build a WINDOW_UPDATE frame for stream-id (0 for connection) with a 31-bit increment. */
/** @param {bigint} sid @param {bigint} inc @returns {string} */
function acr_h2__acrH2FrameWindowUpdate(sid, inc) {
  return acr_h2__acrH2EncodeFrame(8n, 0n, sid, acr_h2__u32Be((inc & 2147483647n)));
}

/** Strip optional PADDED bytes from a validated DATA frame payload. */
// local
/** @param {bigint} flags @param {string} payload @returns {string} */
function acr_h2__stripDataPadding(flags, payload) {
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
/** @param {bigint} flags @param {string} payload @returns {string} */
function acr_h2__stripHeadersEnvelope(flags, payload) {
  const isPadded = al_bool((!((flags & 8n) === 0n)));
  const isPrio = al_bool((!((flags & 32n) === 0n)));
  const padLen = (al_truthy(isPadded) ? al_at(payload, 0n) : 0n);
  const start = al_wrap(((al_truthy(isPadded) ? 1n : 0n) + (al_truthy(isPrio) ? 5n : 0n)));
  const end = al_wrap((al_len(payload) - padLen));
  return al_sub(payload, start, end);
}

/** Parse and validate a SETTINGS payload into H2SettingsVals (RFC 9113 Section 6.5.2). */
// local
/** @param {string} payload @param {bigint} off @param {bigint} plen @param {AcrH2__H2SettingsVals} st @returns {AcrH2__H2SettingsVals} */
function acr_h2__parseSettingsLoop(payload, off, plen, st) {
  if ((off >= plen)) {
    return st;
  } else {
    const id = acr_h2__readU16Be(payload, off);
    const val = acr_h2__readU32Be(payload, al_wrap((off + 2n)));
    const next = al_wrap((off + 6n));
    if ((id === 1n)) {
      return acr_h2__parseSettingsLoop(payload, next, plen, acr_h2__h2settingsvalsWithHdrTbl(st, val));
    } else if ((id === 2n)) {
      if (((val === 0n) || (val === 1n))) {
        return acr_h2__parseSettingsLoop(payload, next, plen, st);
      } else {
        return acr_h2__makeH2settingsvals(null, 1n, 0n, 0n, 0n, 0n);
      }
    } else if ((id === 3n)) {
      return acr_h2__parseSettingsLoop(payload, next, plen, acr_h2__h2settingsvalsWithMaxStreams(st, val));
    } else if ((id === 4n)) {
      if ((val > 2147483647n)) {
        return acr_h2__makeH2settingsvals(null, 3n, 0n, 0n, 0n, 0n);
      } else {
        return acr_h2__parseSettingsLoop(payload, next, plen, acr_h2__h2settingsvalsWithInitWin(st, val));
      }
    } else if ((id === 5n)) {
      if (((val < 16384n) || (val > 16777215n))) {
        return acr_h2__makeH2settingsvals(null, 1n, 0n, 0n, 0n, 0n);
      } else {
        return acr_h2__parseSettingsLoop(payload, next, plen, acr_h2__h2settingsvalsWithMaxFrame(st, val));
      }
    } else {
      return acr_h2__parseSettingsLoop(payload, next, plen, st);
    }
  }
}

/** Encode continuation octets of a multi-byte HPACK integer after the prefix byte. */
// local
/** @param {bigint} rem @param {readonly string[]} acc @returns {string} */
function acr_h2__hpackIntContLoop(rem, acc) {
  if ((rem < 128n)) {
    return bytesConcat(reverse(cons(bytesByte(rem), acc)));
  } else {
    return acr_h2__hpackIntContLoop((rem >> 7n), cons(bytesByte(((rem & 127n) | 128n)), acc));
  }
}

/** Encode non-negative integer val using RFC 7541 N-bit prefix coding ORed with prefix-bits. */
/** @param {bigint} val @param {bigint} prefixBits @param {bigint} n @returns {string} */
function acr_h2__acrH2HpackIntEncode(val, prefixBits, n) {
  const maxP = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
  if ((val < maxP)) {
    return bytesByte((prefixBits | val));
  } else {
    return acr_h2__hpackIntContLoop(al_wrap((val - maxP)), [bytesByte((prefixBits | maxP))]);
  }
}

/** Decode continuation octets of a multi-byte HPACK integer with 31-bit overflow protection. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {bigint} acc @param {bigint} shift @returns {AcrH2__HpackIntRes} */
function acr_h2__hpackIntDecLoop(s, pos, end, acc, shift) {
  if ((pos >= end)) {
    return AcrH2__HpackIntErr("truncated HPACK integer");
  } else {
    const b = al_at(s, pos);
    const low7 = (b & 127n);
    if (((shift > 28n) || ((shift === 28n) && (low7 > 7n)))) {
      return AcrH2__HpackIntErr("HPACK integer overflow");
    } else {
      const nacc = al_wrap((acc + al_wrap((low7 << (shift & 63n)))));
      if ((nacc > 2147483647n)) {
        return AcrH2__HpackIntErr("HPACK integer exceeds 31-bit limit");
      } else if (((b & 128n) === 0n)) {
        return AcrH2__HpackIntOk(nacc, al_wrap((pos + 1n)));
      } else {
        return acr_h2__hpackIntDecLoop(s, al_wrap((pos + 1n)), end, nacc, al_wrap((shift + 7n)));
      }
    }
  }
}

/** Decode an RFC 7541 N-bit prefix-coded integer from s starting at pos. */
/** @param {string} s @param {bigint} pos @param {bigint} n @returns {AcrH2__HpackIntRes} */
function acr_h2__acrH2HpackIntDecode(s, pos, n) {
  const end = al_len(s);
  if ((pos >= end)) {
    return AcrH2__HpackIntErr("empty input for HPACK integer");
  } else {
    const maxP = al_wrap((al_wrap((1n << (n & 63n))) - 1n));
    const val = (al_at(s, pos) & maxP);
    if ((val < maxP)) {
      return AcrH2__HpackIntOk(val, al_wrap((pos + 1n)));
    } else {
      return acr_h2__hpackIntDecLoop(s, al_wrap((pos + 1n)), end, val, 0n);
    }
  }
}

/** Return the 257-element RFC 7541 Appendix B Huffman code bit-length vector (0..255 + EOS=256). */
// local
/** @returns {readonly bigint[]} */
function acr_h2__huffBitlensVec() {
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
/** @param {readonly bigint[]} lens @param {bigint} i @param {bigint[]} counts @returns {bigint[]} */
function acr_h2__huffCountLens(lens, i, counts) {
  if ((i >= 257n)) {
    return counts;
  } else {
    const bl = al_at(lens, i);
    const c1 = i64VecSet(counts, bl, al_wrap((al_vec_ref(counts, bl) + 1n)));
    return acr_h2__huffCountLens(lens, al_wrap((i + 1n)), c1);
  }
}

/** Compute the starting canonical Huffman code for each bit length 1..30. */
// local
/** @param {bigint[]} counts @param {bigint} bl @param {bigint} code @param {bigint[]} nextC @returns {bigint[]} */
function acr_h2__huffNextCodes(counts, bl, code, nextC) {
  if ((bl > 30n)) {
    return nextC;
  } else {
    const nc = al_wrap((al_wrap((code + al_vec_ref(counts, al_wrap((bl - 1n))))) << 1n));
    const nextC1 = i64VecSet(nextC, bl, nc);
    return acr_h2__huffNextCodes(counts, al_wrap((bl + 1n)), nc, nextC1);
  }
}

/** Assign canonical Huffman codewords for symbols 0..256 in ascending symbol order. */
// local
/** @param {readonly bigint[]} lens @param {bigint[]} nextC @param {bigint} i @param {bigint[]} codes @returns {bigint[]} */
function acr_h2__huffAssignCodes(lens, nextC, i, codes) {
  if ((i >= 257n)) {
    return codes;
  } else {
    const bl = al_at(lens, i);
    const c = al_vec_ref(nextC, bl);
    const codes1 = i64VecSet(codes, i, c);
    const nextC1 = i64VecSet(nextC, bl, al_wrap((c + 1n)));
    return acr_h2__huffAssignCodes(lens, nextC1, al_wrap((i + 1n)), codes1);
  }
}

/** Insert one Huffman symbol codeword into the binary decode trie, returning updated HuffTrieAcc. */
// local
/** @param {bigint[]} left @param {bigint[]} right @param {bigint[]} syms @param {bigint} node @param {bigint} code @param {bigint} bitIdx @param {bigint} sym_2 @param {bigint} alloc @returns {AcrH2__HuffTrieAcc} */
function acr_h2__huffTrieInsertBits(left, right, syms, node, code, bitIdx, sym_2, alloc) {
  if ((bitIdx < 0n)) {
    return acr_h2__makeHufftrieacc(left, right, i64VecSet(syms, node, sym_2), alloc);
  } else {
    const b = ((code >> (bitIdx & 63n)) & 1n);
    const child = ((b === 0n) ? al_vec_ref(left, node) : al_vec_ref(right, node));
    if ((child >= 0n)) {
      return acr_h2__huffTrieInsertBits(left, right, syms, child, code, al_wrap((bitIdx - 1n)), sym_2, alloc);
    } else {
      const nn = alloc;
      if ((b === 0n)) {
        return acr_h2__huffTrieInsertBits(i64VecSet(left, node, nn), right, syms, nn, code, al_wrap((bitIdx - 1n)), sym_2, al_wrap((alloc + 1n)));
      } else {
        return acr_h2__huffTrieInsertBits(left, i64VecSet(right, node, nn), syms, nn, code, al_wrap((bitIdx - 1n)), sym_2, al_wrap((alloc + 1n)));
      }
    }
  }
}

/** Populate the Huffman decode trie for all 257 symbols (0..255 + EOS=256). */
// local
/** @param {bigint[]} codes @param {readonly bigint[]} lens @param {bigint[]} left @param {bigint[]} right @param {bigint[]} syms @param {bigint} i @param {bigint} alloc @returns {AcrH2__HuffTrieAcc} */
function acr_h2__huffTrieBuild(codes, lens, left, right, syms, i, alloc) {
  if ((i >= 257n)) {
    return acr_h2__makeHufftrieacc(left, right, syms, alloc);
  } else {
    const acc1 = acr_h2__huffTrieInsertBits(left, right, syms, 0n, al_vec_ref(codes, i), al_wrap((al_at(lens, i) - 1n)), i, alloc);
    return acr_h2__huffTrieBuild(codes, lens, acr_h2__hufftrieaccLeft(acc1), acr_h2__hufftrieaccRight(acc1), acr_h2__hufftrieaccSyms(acc1), al_wrap((i + 1n)), acr_h2__hufftrieaccAlloc(acc1));
  }
}

/** Construct the complete RFC 7541 Appendix B Huffman encode and decode tables. */
// local
/** @returns {AcrH2__H2HuffTable} */
function acr_h2__buildHuffTable() {
  const lens = acr_h2__huffBitlensVec();
  const counts = acr_h2__huffCountLens(lens, 0n, new Array(al_idx(32n)).fill(0n));
  const nextC = acr_h2__huffNextCodes(counts, 1n, 0n, new Array(al_idx(32n)).fill(0n));
  const codes = acr_h2__huffAssignCodes(lens, nextC, 0n, new Array(al_idx(257n)).fill(0n));
  const tacc = acr_h2__huffTrieBuild(codes, lens, new Array(al_idx(520n)).fill(-1n), new Array(al_idx(520n)).fill(-1n), new Array(al_idx(520n)).fill(-1n), 0n, 1n);
  return acr_h2__makeH2hufftable(
    codes,
    lens,
    acr_h2__hufftrieaccLeft(tacc),
    acr_h2__hufftrieaccRight(tacc),
    acr_h2__hufftrieaccSyms(tacc)
  );
}

/** Flush all complete 8-bit octets from bit accumulator acc (nbits high-to-low) into out. */
// local
/** @param {bigint} acc @param {bigint} nbits @param {readonly string[]} out @returns {AcrH2__HuffFlushRes} */
function acr_h2__huffFlushBytes(acc, nbits, out) {
  if ((nbits < 8n)) {
    return acr_h2__makeHuffflushres(acc, nbits, out);
  } else {
    const rem = al_wrap((nbits - 8n));
    const oct = ((acc >> (rem & 63n)) & 255n);
    const mask = al_wrap((al_wrap((1n << (rem & 63n))) - 1n));
    return acr_h2__huffFlushBytes((acc & mask), rem, cons(bytesByte(oct), out));
  }
}

/** Encode bytes s[i..n) using the RFC 7541 Huffman table, padding final partial octet with 1-bits. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint[]} codes @param {readonly bigint[]} lens @param {bigint} acc @param {bigint} nbits @param {readonly string[]} out @returns {string} */
function acr_h2__huffEncodeLoop(s, i, n, codes, lens, acc, nbits, out) {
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
    const fl = acr_h2__huffFlushBytes(acc1, nb1, out);
    return acr_h2__huffEncodeLoop(s, al_wrap((i + 1n)), n, codes, lens, acr_h2__huffflushresAcc(fl), acr_h2__huffflushresNbits(fl), acr_h2__huffflushresOut(fl));
  }
}

/** Encode s using a prebuilt RFC 7541 Appendix B Huffman table. */
// local
/** @param {AcrH2__H2HuffTable} ht @param {string} s @returns {string} */
function acr_h2__huffEncodeWithTable(ht, s) {
  return acr_h2__huffEncodeLoop(s, 0n, al_len(s), acr_h2__h2hufftableCodes(ht), acr_h2__h2hufftableLens(ht), 0n, 0n, null);
}

/** Encode s using RFC 7541 Appendix B Huffman coding. */
/** @param {string} s @returns {string} */
function acr_h2__acrH2HuffmanEncode(s) {
  return acr_h2__huffEncodeWithTable(acr_h2__buildHuffTable(), s);
}

/**
 * Decode 8 bits of one input octet through the Huffman trie, enforcing EOS rejection and failing
 * as soon as more than limit symbols have been emitted (count tracks the symbols emitted so far).
 */
// local
/** @param {bigint} oct @param {bigint} bitIdx @param {bigint} node @param {bigint} bitsInSym @param {boolean} allOnes @param {bigint[]} left @param {bigint[]} right @param {bigint[]} syms @param {readonly string[]} out @param {bigint} count @param {bigint} limit @returns {AcrH2__HuffDecStep} */
function acr_h2__huffDecByteBits(oct, bitIdx, node, bitsInSym, allOnes, left, right, syms, out, count, limit) {
  if ((bitIdx < 0n)) {
    return acr_h2__makeHuffdecstep(true, node, bitsInSym, allOnes, out, count);
  } else {
    const b = ((oct >> (bitIdx & 63n)) & 1n);
    const next = ((b === 0n) ? al_vec_ref(left, node) : al_vec_ref(right, node));
    if ((next < 0n)) {
      return acr_h2__makeHuffdecstep(null, 0n, 0n, null, null, 0n);
    } else {
      const sym_2 = al_vec_ref(syms, next);
      const ao1 = (al_truthy(allOnes) ? al_bool((b === 1n)) : null);
      if ((sym_2 === 256n)) {
        return acr_h2__makeHuffdecstep(null, 0n, 0n, null, null, 0n);
      } else if ((sym_2 >= 0n)) {
        if ((count >= limit)) {
          return acr_h2__makeHuffdecstep(null, 0n, 0n, null, null, -1n);
        } else {
          return acr_h2__huffDecByteBits(oct, al_wrap((bitIdx - 1n)), 0n, 0n, true, left, right, syms, cons(bytesByte(sym_2), out), al_wrap((count + 1n)), limit);
        }
      } else {
        return acr_h2__huffDecByteBits(oct, al_wrap((bitIdx - 1n)), next, al_wrap((bitsInSym + 1n)), ao1, left, right, syms, out, count, limit);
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
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} node @param {bigint} bitsInSym @param {boolean} allOnes @param {bigint[]} left @param {bigint[]} right @param {bigint[]} syms @param {readonly string[]} out @param {bigint} count @param {bigint} limit @returns {AcrH2__HpackStrRes} */
function acr_h2__huffDecodeLoop(s, i, n, node, bitsInSym, allOnes, left, right, syms, out, count, limit) {
  if ((i >= n)) {
    if (((bitsInSym <= 7n) && ((bitsInSym === 0n) || al_truthy(allOnes)))) {
      return AcrH2__HpackStrOk(bytesConcat(reverse(out)), n);
    } else {
      return AcrH2__HpackStrErr("invalid HPACK Huffman string");
    }
  } else {
    const st = acr_h2__huffDecByteBits(al_at(s, i), 7n, node, bitsInSym, allOnes, left, right, syms, out, count, limit);
    if (al_truthy(acr_h2__huffdecstepOk(st))) {
      return acr_h2__huffDecodeLoop(s, al_wrap((i + 1n)), n, acr_h2__huffdecstepNode(st), acr_h2__huffdecstepBitsInSym(st), acr_h2__huffdecstepAllOnes(st), left, right, syms, acr_h2__huffdecstepOut(st), acr_h2__huffdecstepCount(st), limit);
    } else if ((acr_h2__huffdecstepCount(st) < 0n)) {
      return AcrH2__HpackStrErr(acr_h2__hpackListErr());
    } else {
      return AcrH2__HpackStrErr("invalid HPACK Huffman string");
    }
  }
}

/** Decode directly from a checked input range, allowing at most limit decoded bytes. */
// local
/** @param {AcrH2__H2HuffTable} ht @param {string} s @param {bigint} start @param {bigint} end @param {bigint} limit @returns {AcrH2__HpackStrRes} */
function acr_h2__huffDecodeBounded(ht, s, start, end, limit) {
  return acr_h2__huffDecodeLoop(s, start, end, 0n, 0n, true, acr_h2__h2hufftableTrieLeft(ht), acr_h2__h2hufftableTrieRight(ht), acr_h2__h2hufftableTrieSym(ht), null, 0n, limit);
}

/** Decode a Huffman-encoded string using a prebuilt RFC 7541 Appendix B Huffman table. */
// local
/** @param {AcrH2__H2HuffTable} ht @param {string} s @returns {(string | null)} */
function acr_h2__huffDecodeWithTable(ht, s) {
  const __xar_m = acr_h2__huffDecodeBounded(ht, s, 0n, al_len(s), al_wrap((al_len(s) * 2n)));
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackStrOk")) {
    const v = __xar_m.val;
    const np = __xar_m.nextPos;
    return v;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackStrErr")) {
    const detail = __xar_m.detail;
    return null;
  }
  return null;
}

/** Decode an RFC 7541 Appendix B Huffman-encoded byte string, returning nil on invalid code or padding. */
/** @param {string} s @returns {(string | null)} */
function acr_h2__acrH2HuffmanDecode(s) {
  return acr_h2__huffDecodeWithTable(acr_h2__buildHuffTable(), s);
}

/** Look up 1-based index idx (1..61) in the RFC 7541 Appendix A static table. */
// local
/** @param {bigint} idx @returns {([string, string] | null)} */
function acr_h2__hpackStaticGet(idx) {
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
/** @param {string} name @param {string} val @returns {bigint} */
function acr_h2__hpackEntrySize(name, val) {
  return al_wrap((al_wrap((al_len(name) + al_len(val))) + 32n));
}

/** Construct a fresh HPACK context with the given initial and protocol max dynamic table size. */
/** @param {bigint} maxTableSize @returns {AcrH2__HpackCtx} */
function acr_h2__acrH2HpackNew(maxTableSize) {
  return acr_h2__makeHpackctx(null, 0n, maxTableSize, maxTableSize, acr_h2__buildHuffTable(), -1n);
}

/** Drop the oldest (last) entry from a non-empty dynamic table entry list. */
// local
/** @param {readonly [string, string][]} xs @param {readonly [string, string][]} acc @returns {[readonly [string, string][], [string, string]]} */
function acr_h2__dropLastEntry(xs, acc) {
  if ((tail(xs) === null)) {
    return cons(reverse(acc), head(xs));
  } else {
    return acr_h2__dropLastEntry(tail(xs), cons(head(xs), acc));
  }
}

/** Evict oldest entries until dynamic table size fits within target-max. */
// local
/** @param {readonly [string, string][]} entries @param {bigint} sz @param {bigint} targetMax @returns {[readonly [string, string][], bigint]} */
function acr_h2__hpackEvict(entries, sz, targetMax) {
  if (((sz <= targetMax) || (entries === null))) {
    return cons(entries, sz);
  } else {
    const dropped = acr_h2__dropLastEntry(entries, null);
    const rest = head(dropped);
    const lastE = tail(dropped);
    const esz = acr_h2__hpackEntrySize(head(lastE), tail(lastE));
    return acr_h2__hpackEvict(rest, al_wrap((sz - esz)), targetMax);
  }
}

/** Update the HPACK context's active max dynamic table size, evicting entries as needed. */
/** @param {AcrH2__HpackCtx} ctx @param {bigint} newMax @returns {AcrH2__HpackCtx} */
function acr_h2__acrH2HpackSetMaxSize(ctx, newMax) {
  const ev = acr_h2__hpackEvict(acr_h2__hpackctxEntries(ctx), acr_h2__hpackctxSize(ctx), newMax);
  return acr_h2__makeHpackctx(
    head(ev),
    tail(ev),
    newMax,
    acr_h2__hpackctxProtoMaxSize(ctx),
    acr_h2__hpackctxHuff(ctx),
    acr_h2__hpackctxPendingUpd(ctx)
  );
}

/**
 * Apply a peer SETTINGS_HEADER_TABLE_SIZE to an encoder context; a shrink evicts entries and
 * queues the RFC 7541 Section 4.2 dynamic table size update for the next header block.
 */
/** @param {AcrH2__HpackCtx} ctx @param {bigint} protoMax @returns {AcrH2__HpackCtx} */
function acr_h2__acrH2HpackSetProtoMax(ctx, protoMax) {
  const oldMax = acr_h2__hpackctxMaxSize(ctx);
  const effMax = acr_h2__fxMin(oldMax, protoMax);
  const ev = acr_h2__hpackEvict(acr_h2__hpackctxEntries(ctx), acr_h2__hpackctxSize(ctx), effMax);
  const pend = ((effMax === oldMax) ? acr_h2__hpackctxPendingUpd(ctx) : effMax);
  return acr_h2__makeHpackctx(head(ev), tail(ev), effMax, protoMax, acr_h2__hpackctxHuff(ctx), pend);
}

/** Insert (name . val) at the front of the HPACK dynamic table per RFC 7541 Section 4.4. */
// local
/** @param {AcrH2__HpackCtx} ctx @param {string} name @param {string} val @returns {AcrH2__HpackCtx} */
function acr_h2__hpackInsert(ctx, name, val) {
  const esz = acr_h2__hpackEntrySize(name, val);
  const msz = acr_h2__hpackctxMaxSize(ctx);
  const pmsz = acr_h2__hpackctxProtoMaxSize(ctx);
  const ht = acr_h2__hpackctxHuff(ctx);
  if ((esz > msz)) {
    return acr_h2__makeHpackctx(null, 0n, msz, pmsz, ht, acr_h2__hpackctxPendingUpd(ctx));
  } else {
    const ev = acr_h2__hpackEvict(acr_h2__hpackctxEntries(ctx), acr_h2__hpackctxSize(ctx), al_wrap((msz - esz)));
    return acr_h2__makeHpackctx(
      cons(cons(name, val), head(ev)),
      al_wrap((tail(ev) + esz)),
      msz,
      pmsz,
      ht,
      acr_h2__hpackctxPendingUpd(ctx)
    );
  }
}

/** Fetch entry at 0-based offset k in a list of (name . val) pairs, or nil if out of range. */
// local
/** @param {readonly [string, string][]} xs @param {bigint} k @returns {([string, string] | null)} */
function acr_h2__listNthEntry(xs, k) {
  if ((xs === null)) {
    return null;
  } else if ((k === 0n)) {
    return head(xs);
  } else {
    return acr_h2__listNthEntry(tail(xs), al_wrap((k - 1n)));
  }
}

/** Look up 1-based HPACK index across static (1..61) and dynamic (62..) tables. */
// local
/** @param {AcrH2__HpackCtx} ctx @param {bigint} idx @returns {([string, string] | null)} */
function acr_h2__hpackTableGet(ctx, idx) {
  if ((idx <= 0n)) {
    return null;
  } else if ((idx <= 61n)) {
    return acr_h2__hpackStaticGet(idx);
  } else {
    return acr_h2__listNthEntry(acr_h2__hpackctxEntries(ctx), al_wrap((idx - 62n)));
  }
}

/** Search static table 1..61 for exact (name, val) match or first name-only match. */
// local
/** @param {string} name @param {string} val @param {bigint} idx @param {bigint} nameIdx @returns {[bigint, boolean]} */
function acr_h2__hpackFindStatic(name, val, idx, nameIdx) {
  if ((idx > 61n)) {
    return cons(nameIdx, null);
  } else {
    const e = acr_h2__hpackStaticGet(idx);
    if (((!(e === null)) && al_equal(head(e), name))) {
      if (al_equal(tail(e), val)) {
        return cons(idx, true);
      } else {
        return acr_h2__hpackFindStatic(name, val, al_wrap((idx + 1n)), ((nameIdx === 0n) ? idx : nameIdx));
      }
    } else {
      return acr_h2__hpackFindStatic(name, val, al_wrap((idx + 1n)), nameIdx);
    }
  }
}

/** Search dynamic table entries starting at index idx for exact or name-only match. */
// local
/** @param {readonly [string, string][]} xs @param {string} name @param {string} val @param {bigint} idx @param {bigint} nameIdx @returns {[bigint, boolean]} */
function acr_h2__hpackFindDynamic(xs, name, val, idx, nameIdx) {
  if ((xs === null)) {
    return cons(nameIdx, null);
  } else {
    const e = head(xs);
    if (al_equal(head(e), name)) {
      if (al_equal(tail(e), val)) {
        return cons(idx, true);
      } else {
        return acr_h2__hpackFindDynamic(tail(xs), name, val, al_wrap((idx + 1n)), ((nameIdx === 0n) ? idx : nameIdx));
      }
    } else {
      return acr_h2__hpackFindDynamic(tail(xs), name, val, al_wrap((idx + 1n)), nameIdx);
    }
  }
}

/** Search static then dynamic table for (name . val), returning (cons index exact-match-p). */
// local
/** @param {AcrH2__HpackCtx} ctx @param {string} name @param {string} val @returns {[bigint, boolean]} */
function acr_h2__hpackFind(ctx, name, val) {
  const st = acr_h2__hpackFindStatic(name, val, 1n, 0n);
  if (al_truthy(tail(st))) {
    return st;
  } else {
    const dy = acr_h2__hpackFindDynamic(acr_h2__hpackctxEntries(ctx), name, val, 62n, head(st));
    return dy;
  }
}

/** Encode an HPACK string literal (raw or Huffman-coded when use-huffman is true and shorter). */
// local
/** @param {AcrH2__H2HuffTable} ht @param {string} s @param {boolean} useHuffman @returns {string} */
function acr_h2__hpackEncodeStr(ht, s, useHuffman) {
  if ((!al_truthy(useHuffman))) {
    return (acr_h2__acrH2HpackIntEncode(al_len(s), 0n, 7n) + s);
  } else {
    const hs = acr_h2__huffEncodeWithTable(ht, s);
    if ((al_len(hs) < al_len(s))) {
      return (acr_h2__acrH2HpackIntEncode(al_len(hs), 128n, 7n) + hs);
    } else {
      return (acr_h2__acrH2HpackIntEncode(al_len(s), 0n, 7n) + s);
    }
  }
}

/** Encode header list sequentially, threading updated HpackCtx. */
// local
/** @param {AcrH2__HpackCtx} ctx @param {readonly [string, string][]} hdrs @param {boolean} useHuffman @param {readonly string[]} acc @returns {[string, AcrH2__HpackCtx]} */
function acr_h2__hpackEncodeLoop(ctx, hdrs, useHuffman, acc) {
  if ((hdrs === null)) {
    return cons(bytesConcat(reverse(acc)), ctx);
  } else {
    const h = head(hdrs);
    const name = head(h);
    const val = tail(h);
    const found = acr_h2__hpackFind(ctx, name, val);
    const idx = head(found);
    const exact = tail(found);
    const ht = acr_h2__hpackctxHuff(ctx);
    if (al_truthy(exact)) {
      const wire = acr_h2__acrH2HpackIntEncode(idx, 128n, 7n);
      return acr_h2__hpackEncodeLoop(ctx, tail(hdrs), useHuffman, cons(wire, acc));
    } else if ((idx > 0n)) {
      const wire = (acr_h2__acrH2HpackIntEncode(idx, 64n, 6n) + acr_h2__hpackEncodeStr(ht, val, useHuffman));
      const ctx1 = acr_h2__hpackInsert(ctx, name, val);
      return acr_h2__hpackEncodeLoop(ctx1, tail(hdrs), useHuffman, cons(wire, acc));
    } else {
      const wire = (bytesByte(64n) + acr_h2__hpackEncodeStr(ht, name, useHuffman) + acr_h2__hpackEncodeStr(ht, val, useHuffman));
      const ctx1 = acr_h2__hpackInsert(ctx, name, val);
      return acr_h2__hpackEncodeLoop(ctx1, tail(hdrs), useHuffman, cons(wire, acc));
    }
  }
}

/** Encode a list of (name . value) header pairs into an HPACK header block, returning (cons wire ctx). */
/** @param {AcrH2__HpackCtx} ctx @param {readonly [string, string][]} headers @param {boolean} useHuffman @returns {[string, AcrH2__HpackCtx]} */
function acr_h2__acrH2HpackEncode(ctx, headers, useHuffman) {
  const pend = acr_h2__hpackctxPendingUpd(ctx);
  if ((pend < 0n)) {
    return acr_h2__hpackEncodeLoop(ctx, headers, useHuffman, null);
  } else {
    const ctx1 = acr_h2__makeHpackctx(
      acr_h2__hpackctxEntries(ctx),
      acr_h2__hpackctxSize(ctx),
      acr_h2__hpackctxMaxSize(ctx),
      acr_h2__hpackctxProtoMaxSize(ctx),
      acr_h2__hpackctxHuff(ctx),
      -1n
    );
    return acr_h2__hpackEncodeLoop(ctx1, headers, useHuffman, [acr_h2__acrH2HpackIntEncode(pend, 32n, 5n)]);
  }
}

/** Error detail for a decoded header list past acr-h2-max-header-list. */
// local
/** @returns {string} */
function acr_h2__hpackListErr() {
  return "HPACK decoded header list exceeds acr-h2-max-header-list";
}

/**
 * Decode an HPACK string literal (raw or Huffman-coded) starting at pos in block, failing closed
 * before slicing or decoding once its decoded length would exceed budget bytes.
 */
// local
/** @param {AcrH2__H2HuffTable} ht @param {string} block @param {bigint} pos @param {bigint} budget @returns {AcrH2__HpackStrRes} */
function acr_h2__hpackDecodeStr(ht, block, pos, budget) {
  const blen = al_len(block);
  if ((pos >= blen)) {
    return AcrH2__HpackStrErr("truncated HPACK string");
  } else if ((budget < 0n)) {
    return AcrH2__HpackStrErr(acr_h2__hpackListErr());
  } else {
    const isHuff = al_bool((!((al_at(block, pos) & 128n) === 0n)));
    const __xar_m = acr_h2__acrH2HpackIntDecode(block, pos, 7n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntErr")) {
      const detail = __xar_m.detail;
      return AcrH2__HpackStrErr(detail);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntOk")) {
      const slen = __xar_m.val;
      const p1 = __xar_m.nextPos;
      if ((al_wrap((p1 + slen)) > blen)) {
        return AcrH2__HpackStrErr("HPACK string exceeds header block");
      } else if ((!al_truthy(isHuff))) {
        if ((slen > budget)) {
          return AcrH2__HpackStrErr(acr_h2__hpackListErr());
        } else {
          return AcrH2__HpackStrOk(al_sub(block, p1, al_wrap((p1 + slen))), al_wrap((p1 + slen)));
        }
      } else if ((al_wrap((slen * 8n)) > al_wrap((al_wrap((budget * 30n)) + 7n)))) {
        return AcrH2__HpackStrErr(acr_h2__hpackListErr());
      } else {
        return acr_h2__huffDecodeBounded(ht, block, p1, al_wrap((p1 + slen)), budget);
      }
    }
    return null;
  }
}

/** Remaining decoded bytes available to the next field's name and value under the list bound. */
// local
/** @param {bigint} used @returns {bigint} */
function acr_h2__hpackFieldBudget(used) {
  return al_wrap((al_wrap((acr_h2__acrH2MaxHeaderList() - used)) - 32n));
}

/** Decode literal header field name+value (incremental, without-indexing, or never-indexed). */
// local
/** @param {AcrH2__HpackCtx} ctx @param {string} block @param {bigint} pos @param {bigint} prefixBits @param {boolean} doIndex @param {readonly [string, string][]} acc @param {bigint} used @returns {AcrH2__HpackDecodeRes} */
function acr_h2__hpackDecodeLiteral(ctx, block, pos, prefixBits, doIndex, acc, used) {
  const ht = acr_h2__hpackctxHuff(ctx);
  const __xar_m = acr_h2__acrH2HpackIntDecode(block, pos, prefixBits);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntErr")) {
    const detail = __xar_m.detail;
    return AcrH2__HpackErr(detail);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntOk")) {
    const nameIdx = __xar_m.val;
    const p1 = __xar_m.nextPos;
    if ((nameIdx > 0n)) {
      const entry = acr_h2__hpackTableGet(ctx, nameIdx);
      if ((entry === null)) {
        return AcrH2__HpackErr("HPACK literal name index out of bounds");
      } else {
        const __xar_m_2 = acr_h2__hpackDecodeStr(ht, block, p1, al_wrap((acr_h2__hpackFieldBudget(used) - al_len(head(entry)))));
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__HpackStrErr")) {
          const detail = __xar_m_2.detail;
          return AcrH2__HpackErr(detail);
        }
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__HpackStrOk")) {
          const val = __xar_m_2.val;
          const p2 = __xar_m_2.nextPos;
          return acr_h2__hpackDecodeInsertEmit(ctx, block, p2, head(entry), val, doIndex, acc, used);
        }
        return null;
      }
    } else {
      const __xar_m_2 = acr_h2__hpackDecodeStr(ht, block, p1, acr_h2__hpackFieldBudget(used));
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__HpackStrErr")) {
        const detail = __xar_m_2.detail;
        return AcrH2__HpackErr(detail);
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__HpackStrOk")) {
        const name = __xar_m_2.val;
        const p2 = __xar_m_2.nextPos;
        const __xar_m_3 = acr_h2__hpackDecodeStr(ht, block, p2, al_wrap((acr_h2__hpackFieldBudget(used) - al_len(name))));
        if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "AcrH2__HpackStrErr")) {
          const detail = __xar_m_3.detail;
          return AcrH2__HpackErr(detail);
        }
        if ((__xar_m_3 !== null && typeof __xar_m_3 === "object" && __xar_m_3.tag === "AcrH2__HpackStrOk")) {
          const val = __xar_m_3.val;
          const p3 = __xar_m_3.nextPos;
          return acr_h2__hpackDecodeInsertEmit(ctx, block, p3, name, val, doIndex, acc, used);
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
/** @param {AcrH2__HpackCtx} ctx @param {string} block @param {bigint} pos @param {string} name @param {string} val @param {boolean} doIndex @param {readonly [string, string][]} acc @param {bigint} used @returns {AcrH2__HpackDecodeRes} */
function acr_h2__hpackDecodeInsertEmit(ctx, block, pos, name, val, doIndex, acc, used) {
  if ((al_wrap((used + acr_h2__hpackEntrySize(name, val))) > acr_h2__acrH2MaxHeaderList())) {
    return AcrH2__HpackErr(acr_h2__hpackListErr());
  } else {
    return acr_h2__hpackDecodeEmit((al_truthy(doIndex) ? acr_h2__hpackInsert(ctx, name, val) : ctx), block, pos, al_len(block), name, val, acc, used);
  }
}

/**
 * Decoded header list bound (RFC 7541 Section 4.1 sizes: name + value + 32 per field). Indexed
 * references to one large dynamic entry would otherwise expand a 256 KiB block into gigabytes of
 * repeated fields (an HPACK bomb), so decoding fails closed past this many bytes.
 */
/** @returns {bigint} */
function acr_h2__acrH2MaxHeaderList() {
  return 65536n;
}

/** Append one decoded field, failing closed once the decoded header list exceeds its bound. */
// local
/** @param {AcrH2__HpackCtx} ctx @param {string} block @param {bigint} pos @param {bigint} blen @param {string} name @param {string} val @param {readonly [string, string][]} acc @param {bigint} used @returns {AcrH2__HpackDecodeRes} */
function acr_h2__hpackDecodeEmit(ctx, block, pos, blen, name, val, acc, used) {
  const used1 = al_wrap((used + acr_h2__hpackEntrySize(name, val)));
  if ((used1 > acr_h2__acrH2MaxHeaderList())) {
    return AcrH2__HpackErr(acr_h2__hpackListErr());
  } else {
    return acr_h2__hpackDecodeLoop(ctx, block, pos, blen, null, cons(cons(name, val), acc), used1);
  }
}

/**
 * Decode an HPACK header block byte-by-byte, enforcing RFC 7541 rules, size update placement, and
 * the acr-h2-max-header-list budget (used) that bounds dynamic-table bombs before they allocate.
 */
// local
/** @param {AcrH2__HpackCtx} ctx @param {string} block @param {bigint} pos @param {bigint} blen @param {boolean} allowSizeUpd @param {readonly [string, string][]} acc @param {bigint} used @returns {AcrH2__HpackDecodeRes} */
function acr_h2__hpackDecodeLoop(ctx, block, pos, blen, allowSizeUpd, acc, used) {
  if ((pos >= blen)) {
    return AcrH2__HpackOk(reverse(acc), ctx);
  } else {
    const b = al_at(block, pos);
    if ((!((b & 128n) === 0n))) {
      const __xar_m = acr_h2__acrH2HpackIntDecode(block, pos, 7n);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntErr")) {
        const detail = __xar_m.detail;
        return AcrH2__HpackErr(detail);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntOk")) {
        const idx = __xar_m.val;
        const p1 = __xar_m.nextPos;
        const entry = acr_h2__hpackTableGet(ctx, idx);
        if ((entry === null)) {
          return AcrH2__HpackErr("HPACK indexed field out of bounds");
        } else {
          return acr_h2__hpackDecodeEmit(ctx, block, p1, blen, head(entry), tail(entry), acc, used);
        }
      }
      return null;
    } else if ((!((b & 64n) === 0n))) {
      return acr_h2__hpackDecodeLiteral(ctx, block, pos, 6n, true, acc, used);
    } else if ((!((b & 32n) === 0n))) {
      if ((!al_truthy(allowSizeUpd))) {
        return AcrH2__HpackErr("HPACK dynamic table size update after header field");
      } else {
        const __xar_m = acr_h2__acrH2HpackIntDecode(block, pos, 5n);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntErr")) {
          const detail = __xar_m.detail;
          return AcrH2__HpackErr(detail);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackIntOk")) {
          const nsz = __xar_m.val;
          const p1 = __xar_m.nextPos;
          if ((nsz > acr_h2__hpackctxProtoMaxSize(ctx))) {
            return AcrH2__HpackErr("HPACK dynamic table size update exceeds protocol max");
          } else {
            return acr_h2__hpackDecodeLoop(acr_h2__acrH2HpackSetMaxSize(ctx, nsz), block, p1, blen, true, acc, used);
          }
        }
        return null;
      }
    } else {
      return acr_h2__hpackDecodeLiteral(ctx, block, pos, 4n, null, acc, used);
    }
  }
}

/** Decode an RFC 7541 HPACK header block, returning HpackOk(headers, updated-ctx) or HpackErr. */
/** @param {AcrH2__HpackCtx} ctx @param {string} block @returns {AcrH2__HpackDecodeRes} */
function acr_h2__acrH2HpackDecode(ctx, block) {
  return acr_h2__hpackDecodeLoop(ctx, block, 0n, al_len(block), true, null, 0n);
}

/** Wrap a lib/acr_net.aln TCP socket descriptor in a pluggable H2Transport. */
/** @param {bigint} fd @returns {AcrH2__H2Transport} */
function acr_h2__acrH2TcpTransport(fd) {
  return AcrH2__H2TcpTransport(fd);
}

/**
 * Actor loop backing a closure-based pluggable H2Transport; only the owns-close actor invokes cfn
 * so the underlying descriptor is closed exactly once.
 */
// local
/** @param {((a0: bigint, a1: bigint) => (string | null))} rfn @param {((a0: string, a1: bigint) => (bigint | null))} wfn @param {(() => boolean)} cfn @param {boolean} ownsClose @caps (!io !actors !dyn) @returns {string} */
function acr_h2__h2ClosureTrLoop(rfn, wfn, cfn, ownsClose) {
  const tself = self();
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2TrRead")) {
    const replyTo = __xar_msg.replyTo;
    const maxBytes = __xar_msg.maxBytes;
    const timeoutMs = __xar_msg.timeoutMs;
    send(replyTo, AcrH2__H2TrReadRes(tself, rfn(maxBytes, timeoutMs)));
    return acr_h2__h2ClosureTrLoop(rfn, wfn, cfn, ownsClose);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2TrWrite")) {
    const replyTo = __xar_msg.replyTo;
    const data = __xar_msg.data;
    const timeoutMs = __xar_msg.timeoutMs;
    send(replyTo, AcrH2__H2TrWriteRes(tself, wfn(data, timeoutMs)));
    return acr_h2__h2ClosureTrLoop(rfn, wfn, cfn, ownsClose);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2TrClose")) {
    const replyTo = __xar_msg.replyTo;
    send(replyTo, AcrH2__H2TrCloseRes(tself, (al_truthy(ownsClose) ? cfn() : true)));
    return sym("closed");
  }
  return null;
}

/** Construct a full-duplex pluggable H2Transport from read, write, and close closures (e.g. TLS 1.3 ALPN h2). */
/** @param {((a0: bigint, a1: bigint) => (string | null))} rfn @param {((a0: string, a1: bigint) => (bigint | null))} wfn @param {(() => boolean)} cfn @caps (!io !actors !dyn) @returns {AcrH2__H2Transport} */
function acr_h2__acrH2MakeTransport(rfn, wfn, cfn) {
  const rActor = spawn(
    (() => {
      return acr_h2__h2ClosureTrLoop(rfn, wfn, cfn, null);
    }),
    null
  );
  const wActor = spawn(
    (() => {
      return acr_h2__h2ClosureTrLoop(rfn, wfn, cfn, true);
    }),
    null
  );
  return AcrH2__H2ActorTransport(rActor, wActor);
}

/** Perform one read on H2Transport tr; a negative timeout-ms waits indefinitely (idle connections). */
// local
/** @param {AcrH2__H2Transport} tr @param {bigint} maxBytes @param {bigint} timeoutMs @caps (!io !actors) @returns {(string | null)} */
function acr_h2__transportRead(tr, maxBytes, timeoutMs) {
  const __xar_m = tr;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2TcpTransport")) {
    const fd = __xar_m.fd;
    return net.acrTcpReadOpt(fd, maxBytes, timeoutMs);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ActorTransport")) {
    const reader = __xar_m.reader;
    const _writer = __xar_m.writer;
    const me = self();
    send(reader, AcrH2__H2TrRead(me, maxBytes, timeoutMs));
    if ((timeoutMs < 0n)) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2TrReadRes")) {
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
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__H2TrReadRes")) {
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
/** @param {AcrH2__H2Transport} tr @caps !actors @returns {boolean} */
function acr_h2__transportWatch(tr) {
  const __xar_m = tr;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ActorTransport")) {
    const reader = __xar_m.reader;
    const _writer = __xar_m.writer;
    monitor(reader);
    return true;
  }
  return null;
}

/** Perform one write on H2Transport tr. */
// local
/** @param {AcrH2__H2Transport} tr @param {string} data @param {bigint} timeoutMs @caps (!io !actors) @returns {(bigint | null)} */
function acr_h2__transportWrite(tr, data, timeoutMs) {
  const __xar_m = tr;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2TcpTransport")) {
    const fd = __xar_m.fd;
    return net.acrTcpWriteOpt(fd, data, timeoutMs);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ActorTransport")) {
    const _reader = __xar_m.reader;
    const writer = __xar_m.writer;
    const me = self();
    send(writer, AcrH2__H2TrWrite(me, data, timeoutMs));
    const __xar_msg = recvTimeout(al_wrap((acr_h2__fxMax(timeoutMs, 0n) + 5000n))); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m_2 = __xar_msg[1];
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__H2TrWriteRes")) {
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
/** @param {AcrH2__H2Transport} tr @caps (!io !actors) @returns {boolean} */
function acr_h2__transportClose(tr) {
  const __xar_m = tr;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2TcpTransport")) {
    const fd = __xar_m.fd;
    return net.acrTcpClose(fd);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ActorTransport")) {
    const reader = __xar_m.reader;
    const writer = __xar_m.writer;
    const me = self();
    send(writer, AcrH2__H2TrClose(me));
    const ok = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m_2 = __xar_msg[1];
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__H2TrCloseRes")) {
          const from = __xar_m_2.from;
          const res = __xar_m_2.ok;
          if (al_equal(from, writer)) {
            return res;
          }
        }
        return null;
      }
    })();
    send(reader, AcrH2__H2TrClose(me));
    return ok;
  }
  return null;
}

/** Write all bytes of data to tr, returning t on full write or nil on error/EOF. */
// local
/** @param {AcrH2__H2Transport} tr @param {string} data @param {bigint} timeoutMs @caps (!io !actors) @returns {boolean} */
function acr_h2__transportWriteAll(tr, data, timeoutMs) {
  const n = al_len(data);
  if ((n === 0n)) {
    return true;
  } else {
    const wrote = acr_h2__transportWrite(tr, data, timeoutMs);
    if ((wrote === null)) {
      return null;
    } else if ((wrote <= 0n)) {
      return null;
    } else if ((wrote >= n)) {
      return true;
    } else {
      return acr_h2__transportWriteAll(tr, al_sub(data, wrote, n), timeoutMs);
    }
  }
}

/** Read exact byte count need from tr starting with buffered bytes buf. */
// local
/** @param {AcrH2__H2Transport} tr @param {string} buf @param {bigint} need @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrH2__H2ExactRes} */
function acr_h2__transportReadExact(tr, buf, need, timeoutMs) {
  const blen = al_len(buf);
  if ((blen >= need)) {
    return AcrH2__H2ExactOk(al_sub(buf, 0n, need), ((blen === need) ? "" : al_sub(buf, need, blen)));
  } else {
    const ask = acr_h2__fxMax(4096n, al_wrap((need - blen)));
    const chunk = acr_h2__transportRead(tr, ask, timeoutMs);
    if (((chunk === null) || (al_len(chunk) === 0n))) {
      return AcrH2__H2ExactEof();
    } else {
      return acr_h2__transportReadExact(tr, (buf + chunk), need, timeoutMs);
    }
  }
}

/** Build a typed HTTP/2 response map with :status, :headers, and :body. */
/** @param {bigint} status @param {ReadonlyMap<string, string>} headers @param {string} body @returns {AcrH2__H2RespMap} */
function acr_h2__acrH2Response(status, headers, body) {
  const m0 = new Map([[sym(":status"), AcrH2__H2VInt(status)]]);
  const m1 = mapPut(m0, sym(":headers"), AcrH2__H2VHdrs(headers));
  const m2 = mapPut(m1, sym(":body"), AcrH2__H2VStr(body));
  return m2;
}

/** Extract a string field from an H2Val map, returning fallback if missing or wrong tag. */
// local
/** @param {ReadonlyMap<string, AcrH2__H2Val>} m @param {string} k @param {string} fallback @returns {string} */
function acr_h2__h2MapStr(m, k, fallback) {
  if (m.has(k)) {
    const __xar_m = m.get(k);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2VStr")) {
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
/** @param {ReadonlyMap<string, AcrH2__H2Val>} m @param {string} k @param {bigint} fallback @returns {bigint} */
function acr_h2__h2MapI64(m, k, fallback) {
  if (m.has(k)) {
    const __xar_m = m.get(k);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2VInt")) {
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
/** @param {ReadonlyMap<string, AcrH2__H2Val>} m @param {string} k @returns {ReadonlyMap<string, string>} */
function acr_h2__h2MapHdrs(m, k) {
  if (m.has(k)) {
    const __xar_m = m.get(k);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2VHdrs")) {
      const v = __xar_m.v;
      return v;
    }
    return new Map();
  } else {
    return new Map();
  }
}

/** Return the :method string from an HTTP/2 request map. */
/** @param {AcrH2__H2ReqMap} req @returns {string} */
function acr_h2__acrH2ReqMethod(req) {
  return acr_h2__h2MapStr(req, sym(":method"), "");
}

/** Return the :path string from an HTTP/2 request map. */
/** @param {AcrH2__H2ReqMap} req @returns {string} */
function acr_h2__acrH2ReqPath(req) {
  return acr_h2__h2MapStr(req, sym(":path"), "/");
}

/** Return the :scheme string from an HTTP/2 request map. */
/** @param {AcrH2__H2ReqMap} req @returns {string} */
function acr_h2__acrH2ReqScheme(req) {
  return acr_h2__h2MapStr(req, sym(":scheme"), "http");
}

/** Return the :authority string from an HTTP/2 request map. */
/** @param {AcrH2__H2ReqMap} req @returns {string} */
function acr_h2__acrH2ReqAuthority(req) {
  return acr_h2__h2MapStr(req, sym(":authority"), "");
}

/** Return the :headers map from an HTTP/2 request map. */
/** @param {AcrH2__H2ReqMap} req @returns {ReadonlyMap<string, string>} */
function acr_h2__acrH2ReqHeaders(req) {
  return acr_h2__h2MapHdrs(req, sym(":headers"));
}

/** Return the :body string from an HTTP/2 request map. */
/** @param {AcrH2__H2ReqMap} req @returns {string} */
function acr_h2__acrH2ReqBody(req) {
  return acr_h2__h2MapStr(req, sym(":body"), "");
}

/** Return the :status code from an HTTP/2 response map. */
/** @param {AcrH2__H2RespMap} resp @returns {bigint} */
function acr_h2__acrH2RespStatus(resp) {
  return acr_h2__h2MapI64(resp, sym(":status"), 200n);
}

/** Return the :headers map from an HTTP/2 response map. */
/** @param {AcrH2__H2RespMap} resp @returns {ReadonlyMap<string, string>} */
function acr_h2__acrH2RespHeaders(resp) {
  return acr_h2__h2MapHdrs(resp, sym(":headers"));
}

/** Return the :body string from an HTTP/2 response map. */
/** @param {AcrH2__H2RespMap} resp @returns {string} */
function acr_h2__acrH2RespBody(resp) {
  return acr_h2__h2MapStr(resp, sym(":body"), "");
}

/** Return the request trailer fields (kept apart from :headers so trailers never override them). */
/** @param {AcrH2__H2ReqMap} req @returns {ReadonlyMap<string, string>} */
function acr_h2__acrH2ReqTrailers(req) {
  return acr_h2__h2MapHdrs(req, sym(":trailers"));
}

/** Build an HTTP/2 request map from decoded pseudo-headers, regular headers, trailers, and body. */
// local
/** @param {string} method @param {string} path @param {string} scheme @param {string} authority @param {ReadonlyMap<string, string>} headers @param {ReadonlyMap<string, string>} trailers @param {string} body @returns {AcrH2__H2ReqMap} */
function acr_h2__makeReqMap(method, path, scheme, authority, headers, trailers, body) {
  const m0 = new Map([[sym(":method"), AcrH2__H2VStr(method)]]);
  const m1 = mapPut(m0, sym(":path"), AcrH2__H2VStr(path));
  const m2 = mapPut(m1, sym(":scheme"), AcrH2__H2VStr(scheme));
  const m3 = mapPut(m2, sym(":authority"), AcrH2__H2VStr(authority));
  const m4 = mapPut(m3, sym(":headers"), AcrH2__H2VHdrs(headers));
  const m5 = mapPut(m4, sym(":trailers"), AcrH2__H2VHdrs(trailers));
  const m6 = mapPut(m5, sym(":body"), AcrH2__H2VStr(body));
  return m6;
}

/** Return the default receive body bound (16 MiB) applied by servers and clients. */
/** @returns {bigint} */
function acr_h2__acrH2DefaultMaxBody() {
  return 16777216n;
}

/**
 * Aggregate request-body bytes one connection may buffer across all of its streams before the server
 * withholds connection-level WINDOW_UPDATE credit (16 MiB), so unread uploads cannot grow unbounded.
 */
/** @returns {bigint} */
function acr_h2__acrH2MaxConnBuffer() {
  return 16777216n;
}

/**
 * Control replies (PING ACK / SETTINGS ACK) a coordinator may hand to its writer before the writer
 * has flushed them. Past this the peer is flooding faster than the socket drains: GOAWAY
 * ENHANCE_YOUR_CALM (0x0b) and close instead of queueing without bound.
 */
/** @returns {bigint} */
function acr_h2__acrH2MaxPendingCtl() {
  return 128n;
}

/**
 * PING and SETTINGS frames one connection may send in total; a keep-alive peer needs a handful, so a
 * flood past this earns GOAWAY ENHANCE_YOUR_CALM even when it drains every answer.
 */
/** @returns {bigint} */
function acr_h2__acrH2MaxCtlFrames() {
  return 1024n;
}

/**
 * Frames a reader actor may push to its coordinator before waiting for credit, and the batch size the
 * coordinator refills after consuming. The window bounds the coordinator's mailbox under any flood.
 */
/** @returns {bigint} */
function acr_h2__acrH2ReaderWindow() {
  return 64n;
}

/** Frames a coordinator consumes before granting the reader another batch of credit. */
// local
/** @returns {bigint} */
function acr_h2__readerRefill() {
  return 32n;
}

/** Check field-name bytes from i: no control/space/DEL/non-ASCII, uppercase, or colon. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_h2__hdrNameOkLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c <= 32n) || (c >= 127n) || ((c >= 65n) && (c <= 90n)) || (c === 58n))) {
      return null;
    } else {
      return acr_h2__hdrNameOkLoop(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Return t when name is a valid lowercase field name, or a pseudo-header with a valid suffix. */
// local
/** @param {string} name @returns {boolean} */
function acr_h2__hdrNameOk(name) {
  const n = al_len(name);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(name, 0n) === 58n)) {
    return ((n > 1n) ? acr_h2__hdrNameOkLoop(name, 1n, n) : null);
  } else {
    return acr_h2__hdrNameOkLoop(name, 0n, n);
  }
}

/** Check field-value bytes from i for NUL, CR, or LF. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_h2__hdrValueOkLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c === 0n) || (c === 10n) || (c === 13n))) {
      return null;
    } else {
      return acr_h2__hdrValueOkLoop(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Return t for space or horizontal tab. */
// local
/** @param {bigint} c @returns {boolean} */
function acr_h2__hdrWsP(c) {
  return (al_bool((c === 32n)) || al_bool((c === 9n)));
}

/** Return t when a field value has no NUL/CR/LF and no leading or trailing whitespace. */
// local
/** @param {string} v @returns {boolean} */
function acr_h2__hdrValueOk(v) {
  const n = al_len(v);
  if ((n === 0n)) {
    return true;
  } else {
    return (
      (!(al_truthy(acr_h2__hdrWsP(al_at(v, 0n)))))
        ? (
          (!(al_truthy(acr_h2__hdrWsP(al_at(v, al_wrap((n - 1n)))))))
            ? acr_h2__hdrValueOkLoop(v, 0n, n)
            : null
        )
        : null
    );
  }
}

/** Return t for connection-specific fields that RFC 9113 Section 8.2.2 forbids in HTTP/2. */
// local
/** @param {string} k @returns {boolean} */
function acr_h2__connSpecificHdrP(k) {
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
/** @param {string} v @returns {bigint} */
function acr_h2__parseStatus(v) {
  if ((!(al_len(v) === 3n))) {
    return -1n;
  } else {
    const n = acr_h2__parseDec(v);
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
/** @param {string} k @returns {string} */
function acr_h2__hdrJoinSep(k) {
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
/** @param {ReadonlyMap<string, readonly string[]>} frags @param {string} k @param {string} v @returns {ReadonlyMap<string, readonly string[]>} */
function acr_h2__hdrFragAdd(frags, k, v) {
  return mapPut(frags, k, cons(v, (frags.has(k) ? frags.get(k) : null)));
}

/** Join each field's collected values once with its separator into the regular header map. */
// local
/** @param {ReadonlyMap<string, readonly string[]>} frags @param {readonly string[]} keys @param {ReadonlyMap<string, string>} hdrs @returns {ReadonlyMap<string, string>} */
function acr_h2__hdrJoinFrags(frags, keys, hdrs) {
  if ((keys === null)) {
    return hdrs;
  } else {
    const k = head(keys);
    return acr_h2__hdrJoinFrags(frags, tail(keys), mapPut(hdrs, k, stringJoin(reverse(frags.get(k)), acr_h2__hdrJoinSep(k))));
  }
}

/** Return ph marked malformed with detail. */
// local
/** @param {AcrH2__H2ParsedHeaders} ph @param {string} detail @returns {AcrH2__H2ParsedHeaders} */
function acr_h2__phFail(ph, detail) {
  return acr_h2__h2parsedheadersWithErr(ph, detail);
}

/** Record one request pseudo-header, rejecting unknown names (mode 0 only). */
// local
/** @param {AcrH2__H2ParsedHeaders} ph @param {string} k @param {string} v @returns {AcrH2__H2ParsedHeaders} */
function acr_h2__phSetReqPseudo(ph, k, v) {
  if (al_equal(k, ":method")) {
    return acr_h2__h2parsedheadersWithMethod(ph, v);
  } else if (al_equal(k, ":path")) {
    return acr_h2__h2parsedheadersWithPath(ph, v);
  } else if (al_equal(k, ":scheme")) {
    return acr_h2__h2parsedheadersWithScheme(ph, v);
  } else if (al_equal(k, ":authority")) {
    return acr_h2__h2parsedheadersWithAuthority(ph, v);
  } else {
    return acr_h2__phFail(ph, ("unknown request pseudo-header " + k));
  }
}

/** Record one content-length field, rejecting malformed or conflicting duplicates. */
// local
/** @param {AcrH2__H2ParsedHeaders} ph @param {string} v @returns {AcrH2__H2ParsedHeaders} */
function acr_h2__phAddClen(ph, v) {
  const n = acr_h2__parseDec(v);
  const old = acr_h2__h2parsedheadersClen(ph);
  if ((n < 0n)) {
    return acr_h2__phFail(ph, "invalid content-length");
  } else if (((old >= 0n) && (!(old === n)))) {
    return acr_h2__phFail(ph, "conflicting content-length");
  } else if ((old >= 0n)) {
    return ph;
  } else {
    return acr_h2__h2parsedheadersWithHeaders(
      acr_h2__h2parsedheadersWithClen(ph, n),
      mapPut(acr_h2__h2parsedheadersHeaders(ph), "content-length", v)
    );
  }
}

/** Validate header pairs in order for mode 0 (request), 1 (response), or 2 (trailers). */
// local
/** @param {readonly [string, string][]} pairs @param {bigint} mode @param {boolean} seenReg @param {ReadonlyMap<string, boolean>} seen @param {AcrH2__H2ParsedHeaders} ph @param {ReadonlyMap<string, readonly string[]>} frags @returns {AcrH2__H2ParsedHeaders} */
function acr_h2__parseHdrLoop(pairs, mode, seenReg, seen, ph, frags) {
  if ((!(al_equal(acr_h2__h2parsedheadersErr(ph), "")))) {
    return ph;
  } else if ((pairs === null)) {
    return acr_h2__finishParsedHeaders(acr_h2__h2parsedheadersWithHeaders(
      ph,
      acr_h2__hdrJoinFrags(frags, mapKeys(frags), acr_h2__h2parsedheadersHeaders(ph))
    ), mode, seen);
  } else {
    const k = head(head(pairs));
    const v = tail(head(pairs));
    const rest = tail(pairs);
    if ((!al_truthy(acr_h2__hdrNameOk(k)))) {
      return acr_h2__phFail(ph, "invalid header field name");
    } else if ((!al_truthy(acr_h2__hdrValueOk(v)))) {
      return acr_h2__phFail(ph, ("invalid header field value for " + k));
    } else if ((al_at(k, 0n) === 58n)) {
      if (al_truthy(seenReg)) {
        return acr_h2__phFail(ph, "pseudo-header after regular header");
      } else if ((mode === 2n)) {
        return acr_h2__phFail(ph, "pseudo-header in trailers");
      } else if (seen.has(k)) {
        return acr_h2__phFail(ph, ("duplicate pseudo-header " + k));
      } else if ((mode === 1n)) {
        if (al_equal(k, ":status")) {
          return acr_h2__parseHdrLoop(rest, mode, null, mapPut(seen, k, true), acr_h2__h2parsedheadersWithStatus(ph, acr_h2__parseStatus(v)), frags);
        } else {
          return acr_h2__phFail(ph, ("unknown response pseudo-header " + k));
        }
      } else {
        return acr_h2__parseHdrLoop(rest, mode, null, mapPut(seen, k, true), acr_h2__phSetReqPseudo(ph, k, v), frags);
      }
    } else if (al_truthy(acr_h2__connSpecificHdrP(k))) {
      return acr_h2__phFail(ph, ("connection-specific header " + k));
    } else if ((al_equal(k, "te") && (!(al_equal(v, "trailers"))))) {
      return acr_h2__phFail(ph, "TE other than trailers");
    } else if (al_equal(k, "content-length")) {
      return acr_h2__parseHdrLoop(rest, mode, true, seen, acr_h2__phAddClen(ph, v), frags);
    } else {
      return acr_h2__parseHdrLoop(rest, mode, true, seen, ph, acr_h2__hdrFragAdd(frags, k, v));
    }
  }
}

/**
 * Apply the required pseudo-header rules once all fields of a block were validated, joining any
 * repeated field exactly once.
 */
// local
/** @param {AcrH2__H2ParsedHeaders} ph @param {bigint} mode @param {ReadonlyMap<string, boolean>} seen @returns {AcrH2__H2ParsedHeaders} */
function acr_h2__finishParsedHeaders(ph, mode, seen) {
  const method = acr_h2__h2parsedheadersMethod(ph);
  if ((mode === 1n)) {
    if ((acr_h2__h2parsedheadersStatus(ph) < 100n)) {
      return acr_h2__phFail(ph, "missing or invalid :status");
    } else {
      return ph;
    }
  } else if ((mode === 2n)) {
    return ph;
  } else if (((!seen.has(":method")) || (al_len(method) === 0n))) {
    return acr_h2__phFail(ph, "missing :method");
  } else if (al_equal(method, "CONNECT")) {
    if ((seen.has(":scheme") ||
      seen.has(":path") ||
      (al_len(acr_h2__h2parsedheadersAuthority(ph)) === 0n))) {
      return acr_h2__phFail(ph, "malformed CONNECT request");
    } else {
      return ph;
    }
  } else if (((!seen.has(":scheme")) || (!seen.has(":path")))) {
    return acr_h2__phFail(ph, "missing :scheme or :path");
  } else if (((al_len(acr_h2__h2parsedheadersPath(ph)) === 0n) ||
    (al_len(acr_h2__h2parsedheadersScheme(ph)) === 0n))) {
    return acr_h2__phFail(ph, "empty :path or :scheme");
  } else {
    return ph;
  }
}

/** Validate a decoded header block for mode 0 (request), 1 (response), or 2 (trailers). */
// local
/** @param {readonly [string, string][]} pairs @param {bigint} mode @returns {AcrH2__H2ParsedHeaders} */
function acr_h2__parseHeaderBlock(pairs, mode) {
  return acr_h2__parseHdrLoop(pairs, mode, null, new Map(), acr_h2__makeH2parsedheaders("", "", "", "", "", -1n, new Map(), -1n), new Map());
}

/** Split s on LF bytes from i into a reversed list of pieces. */
// local
/** @param {string} s @param {bigint} i @param {bigint} start @param {bigint} n @param {readonly string[]} acc @returns {readonly string[]} */
function acr_h2__splitLfLoop(s, i, start, n, acc) {
  if ((i >= n)) {
    return cons(al_sub(s, start, n), acc);
  } else if ((al_at(s, i) === 10n)) {
    return acr_h2__splitLfLoop(s, al_wrap((i + 1n)), al_wrap((i + 1n)), n, cons(al_sub(s, start, i), acc));
  } else {
    return acr_h2__splitLfLoop(s, al_wrap((i + 1n)), start, n, acc);
  }
}

/** Append (name . value) pairs for each valid value piece onto acc (reversed order). */
// local
/** @param {string} name @param {readonly string[]} vals @param {readonly [string, string][]} acc @returns {readonly [string, string][]} */
function acr_h2__pushHdrValues(name, vals, acc) {
  if ((vals === null)) {
    return acc;
  } else {
    return acr_h2__pushHdrValues(name, tail(vals), (al_truthy(acr_h2__hdrValueOk(head(vals))) ? cons(cons(name, head(vals)), acc) : acc));
  }
}

/**
 * Convert a regular header map into lowercased HPACK (name . value) pairs: connection-specific,
 * pseudo, and malformed names are dropped, set-cookie is split on LF into separate fields, and
 * values containing NUL/CR/LF are dropped so handlers can never inject header lines.
 */
// local
/** @param {ReadonlyMap<string, string>} m @param {readonly string[]} keys @param {readonly [string, string][]} acc @returns {readonly [string, string][]} */
function acr_h2__mapToHeaderPairs(m, keys, acc) {
  if ((keys === null)) {
    return reverse(acc);
  } else {
    const k = head(keys);
    const kl = stringDowncase(k);
    const v = m.get(k);
    if (((!al_truthy(acr_h2__hdrNameOk(kl))) ||
      (al_at(kl, 0n) === 58n) ||
      al_truthy(acr_h2__connSpecificHdrP(kl)) ||
      (al_equal(kl, "te") && (!(al_equal(v, "trailers")))))) {
      return acr_h2__mapToHeaderPairs(m, tail(keys), acc);
    } else if (al_equal(kl, "set-cookie")) {
      return acr_h2__mapToHeaderPairs(m, tail(keys), acr_h2__pushHdrValues(kl, reverse(acr_h2__splitLfLoop(v, 0n, 0n, al_len(v), null)), acc));
    } else {
      return acr_h2__mapToHeaderPairs(m, tail(keys), acr_h2__pushHdrValues(kl, [v], acc));
    }
  }
}

/** Emit an HPACK header block split across HEADERS and CONTINUATION frames per peer-max-frame. */
// local
/** @param {AcrH2__H2Transport} tr @param {bigint} sid @param {string} hblock @param {bigint} off @param {bigint} maxFrame @param {boolean} endStream @param {boolean} first @caps (!io !actors) @returns {boolean} */
function acr_h2__writeHeaderBlock(tr, sid, hblock, off, maxFrame, endStream, first) {
  const hlen = al_len(hblock);
  const rem = al_wrap((hlen - off));
  const take = acr_h2__fxMin(rem, maxFrame);
  const isLast = al_bool((al_wrap((off + take)) >= hlen));
  const chunk = al_sub(hblock, off, al_wrap((off + take)));
  const ftype = (al_truthy(first) ? 1n : 9n);
  const fEs = ((al_truthy(first) && al_truthy(endStream)) ? 1n : 0n);
  const fEh = (al_truthy(isLast) ? 4n : 0n);
  const wire = acr_h2__acrH2EncodeFrame(ftype, (fEs | fEh), sid, chunk);
  if ((!(al_truthy(acr_h2__transportWriteAll(tr, wire, 15000n))))) {
    return null;
  } else if (al_truthy(isLast)) {
    return true;
  } else {
    return acr_h2__writeHeaderBlock(tr, sid, hblock, al_wrap((off + take)), maxFrame, endStream, null);
  }
}

/** Remove all pending outbound DATA entries belonging to stream sid. */
// local
/** @param {readonly AcrH2__H2PendingData[]} xs @param {bigint} sid @param {readonly AcrH2__H2PendingData[]} acc @returns {readonly AcrH2__H2PendingData[]} */
function acr_h2__dropPendingStream(xs, sid, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const p = head(xs);
    if ((acr_h2__h2pendingdataSid(p) === sid)) {
      return acr_h2__dropPendingStream(tail(xs), sid, acc);
    } else {
      return acr_h2__dropPendingStream(tail(xs), sid, cons(p, acc));
    }
  }
}

/** Adjust every open per-stream send window by delta when peer SETTINGS_INITIAL_WINDOW_SIZE changes. */
// local
/** @param {ReadonlyMap<bigint, bigint>} swins @param {readonly bigint[]} ks @param {bigint} delta @returns {ReadonlyMap<bigint, bigint>} */
function acr_h2__adjustStreamWins(swins, ks, delta) {
  if ((ks === null)) {
    return swins;
  } else {
    const sid = head(ks);
    return acr_h2__adjustStreamWins(mapPut(swins, sid, al_wrap((swins.get(sid) + delta))), tail(ks), delta);
  }
}

/** Return t when any stream send window exceeds the 2^31 - 1 maximum (RFC 9113 Section 6.9.2). */
// local
/** @param {ReadonlyMap<bigint, bigint>} swins @param {readonly bigint[]} ks @returns {boolean} */
function acr_h2__streamWinsOverflowP(swins, ks) {
  if ((ks === null)) {
    return null;
  } else if ((swins.get(head(ks)) > 2147483647n)) {
    return true;
  } else {
    return acr_h2__streamWinsOverflowP(swins, tail(ks));
  }
}

/** Notify the owning coordinator that the writer finished sending (kind 0) or reset (kind 1) sid. */
// local
/** @param {AcrH2__H2WState} ws @param {bigint} sid @param {bigint} kind @caps !actors @returns {boolean} */
function acr_h2__writerNotify(ws, sid, kind) {
  const so = acr_h2__h2wstateSrvOwner(ws);
  const co = acr_h2__h2wstateCliOwner(ws);
  if ((!(so === null))) {
    send(so, AcrH2__H2SrvWriterEv(sid, kind));
  }
  if ((!(co === null))) {
    send(co, AcrH2__H2CliWriterEv(sid, kind));
  }
  return true;
}

/** Tell the owning coordinator that one control reply left the writer, returning its credit. */
// local
/** @param {AcrH2__H2WState} ws @caps !actors @returns {boolean} */
function acr_h2__writerCtlAck(ws) {
  const so = acr_h2__h2wstateSrvOwner(ws);
  const co = acr_h2__h2wstateCliOwner(ws);
  if ((!(so === null))) {
    send(so, AcrH2__H2SrvCtlAck());
  }
  if ((!(co === null))) {
    send(co, AcrH2__H2CliCtlAck());
  }
  return true;
}

/** Close the transport exactly once (waking the reader) and drop all send state. */
// local
/** @param {AcrH2__H2WState} ws @caps (!io !actors) @returns {AcrH2__H2WState} */
function acr_h2__writerFail(ws) {
  if (al_truthy(acr_h2__h2wstateClosed(ws))) {
    return ws;
  } else {
    acr_h2__transportClose(acr_h2__h2wstateTr(ws));
    return acr_h2__makeH2wstate(
      acr_h2__h2wstateTr(ws),
      acr_h2__h2wstateHpack(ws),
      acr_h2__h2wstateConnWin(ws),
      acr_h2__h2wstatePeerInitWin(ws),
      acr_h2__h2wstateMaxFrame(ws),
      new Map(),
      null,
      true,
      acr_h2__h2wstateSrvOwner(ws),
      acr_h2__h2wstateCliOwner(ws)
    );
  }
}

/** Write wire bytes unless already closed; a failed write closes the transport via writer-fail. */
// local
/** @param {AcrH2__H2WState} ws @param {string} wire @param {bigint} tmo @caps (!io !actors) @returns {AcrH2__H2WState} */
function acr_h2__writerWrite(ws, wire, tmo) {
  if (al_truthy(acr_h2__h2wstateClosed(ws))) {
    return ws;
  } else if (al_truthy(acr_h2__transportWriteAll(acr_h2__h2wstateTr(ws), wire, tmo))) {
    return ws;
  } else {
    return acr_h2__writerFail(ws);
  }
}

/** Forget stream sid: drop its send window (so late responses are discarded) and pending DATA. */
// local
/** @param {AcrH2__H2WState} ws @param {bigint} sid @returns {AcrH2__H2WState} */
function acr_h2__writerDropStream(ws, sid) {
  return acr_h2__h2wstateWithPending(
    acr_h2__h2wstateWithSwins(ws, mapDel(acr_h2__h2wstateSwins(ws), sid)),
    acr_h2__dropPendingStream(acr_h2__h2wstatePending(ws), sid, null)
  );
}

/** Run one round-robin pass over pending DATA, sending up to one frame per unblocked open stream. */
// local
/** @param {AcrH2__H2WState} ws @param {readonly AcrH2__H2PendingData[]} items @param {readonly AcrH2__H2PendingData[]} kept @param {boolean} progressed @caps (!io !actors) @returns {AcrH2__DrainPassRes} */
function acr_h2__drainPendingPass(ws, items, kept, progressed) {
  if (al_truthy(acr_h2__h2wstateClosed(ws))) {
    return acr_h2__makeDrainpassres(ws, null);
  } else if ((items === null)) {
    return acr_h2__makeDrainpassres(acr_h2__h2wstateWithPending(ws, reverse(kept)), progressed);
  } else {
    const item = head(items);
    const sid = acr_h2__h2pendingdataSid(item);
    const swins = acr_h2__h2wstateSwins(ws);
    if ((!swins.has(sid))) {
      return acr_h2__drainPendingPass(ws, tail(items), kept, progressed);
    } else {
      const data = acr_h2__h2pendingdataData(item);
      const off = acr_h2__h2pendingdataOff(item);
      const es = acr_h2__h2pendingdataEndStream(item);
      const rem = al_wrap((al_len(data) - off));
      const swin = swins.get(sid);
      const cwin = acr_h2__h2wstateConnWin(ws);
      const avail = acr_h2__fxMin(acr_h2__fxMin(cwin, swin), acr_h2__fxMin(acr_h2__h2wstateMaxFrame(ws), rem));
      if ((avail <= 0n)) {
        return acr_h2__drainPendingPass(ws, tail(items), cons(item, kept), progressed);
      } else {
        const noff = al_wrap((off + avail));
        const done = al_bool((noff >= al_len(data)));
        const fin = (al_truthy(done) ? es : null);
        const wire = acr_h2__acrH2EncodeFrame(0n, (al_truthy(fin) ? 1n : 0n), sid, al_sub(data, off, noff));
        const ws1 = acr_h2__writerWrite(ws, wire, 15000n);
        if (al_truthy(acr_h2__h2wstateClosed(ws1))) {
          return acr_h2__makeDrainpassres(ws1, null);
        } else {
          const ws2 = acr_h2__h2wstateWithConnWin(ws1, al_wrap((cwin - avail)));
          const ws3 = acr_h2__h2wstateWithSwins(
            ws2,
            (al_truthy(fin) ? mapDel(swins, sid) : mapPut(swins, sid, al_wrap((swin - avail))))
          );
          const kept1 = (al_truthy(done) ? kept : cons(acr_h2__makeH2pendingdata(sid, data, noff, es), kept));
          if (al_truthy(fin)) {
            acr_h2__writerNotify(ws3, sid, 0n);
          }
          return acr_h2__drainPendingPass(ws3, tail(items), kept1, true);
        }
      }
    }
  }
}

/** Repeatedly drain pending outbound DATA until all is sent or flow-control windows block. */
// local
/** @param {AcrH2__H2WState} ws @caps (!io !actors) @returns {AcrH2__H2WState} */
function acr_h2__drainPendingAll(ws) {
  if ((al_truthy(acr_h2__h2wstateClosed(ws)) ||
    (acr_h2__h2wstatePending(ws) === null) ||
    (acr_h2__h2wstateConnWin(ws) <= 0n))) {
    return ws;
  } else {
    const r = acr_h2__drainPendingPass(ws, acr_h2__h2wstatePending(ws), null, null);
    if (al_truthy(acr_h2__drainpassresProgressed(r))) {
      return acr_h2__drainPendingAll(acr_h2__drainpassresWs(r));
    } else {
      return acr_h2__drainpassresWs(r);
    }
  }
}

/**
 * HPACK-encode and emit a header block for sid; an empty body ends the stream, otherwise the body
 * is queued behind the stream's existing send window (kept from pre-response WINDOW_UPDATEs).
 */
// local
/** @param {AcrH2__H2WState} ws @param {bigint} sid @param {readonly [string, string][]} pseudo @param {ReadonlyMap<string, string>} headers @param {string} body @caps (!io !actors) @returns {AcrH2__H2WState} */
function acr_h2__writerSendHeaders(ws, sid, pseudo, headers, body) {
  const reg = acr_h2__mapToHeaderPairs(headers, mapKeys(headers), null);
  const enc = acr_h2__acrH2HpackEncode(acr_h2__h2wstateHpack(ws), append(pseudo, reg), true);
  const ws1 = acr_h2__h2wstateWithHpack(ws, tail(enc));
  const noBody = al_bool((al_len(body) === 0n));
  const ok = acr_h2__writeHeaderBlock(acr_h2__h2wstateTr(ws1), sid, head(enc), 0n, acr_h2__h2wstateMaxFrame(ws1), noBody, true);
  if ((!al_truthy(ok))) {
    return acr_h2__writerFail(ws1);
  } else if (al_truthy(noBody)) {
    acr_h2__writerNotify(ws1, sid, 0n);
    return acr_h2__h2wstateWithSwins(ws1, mapDel(acr_h2__h2wstateSwins(ws1), sid));
  } else {
    const sw = acr_h2__h2wstateSwins(ws1);
    const sw1 = (sw.has(sid) ? sw : mapPut(sw, sid, acr_h2__h2wstatePeerInitWin(ws1)));
    const pend = append(acr_h2__h2wstatePending(ws1), [acr_h2__makeH2pendingdata(sid, body, 0n, true)]);
    return acr_h2__drainPendingAll(acr_h2__h2wstateWithPending(acr_h2__h2wstateWithSwins(ws1, sw1), pend));
  }
}

/**
 * Apply a peer WINDOW_UPDATE: connection overflow is a GOAWAY, stream overflow resets only that
 * stream (notifying the coordinator), and updates for streams the writer no longer tracks are ignored.
 */
// local
/** @param {AcrH2__H2WState} ws @param {bigint} sid @param {bigint} inc @caps (!io !actors) @returns {AcrH2__H2WState} */
function acr_h2__writerWindowUpdate(ws, sid, inc) {
  const swins = acr_h2__h2wstateSwins(ws);
  if (al_truthy(acr_h2__h2wstateClosed(ws))) {
    return ws;
  } else if ((sid === 0n)) {
    const nw = al_wrap((acr_h2__h2wstateConnWin(ws) + inc));
    if ((nw > 2147483647n)) {
      return acr_h2__writerFail(acr_h2__writerWrite(ws, acr_h2__acrH2FrameGoaway(0n, 3n, "connection window overflow"), 5000n));
    } else {
      return acr_h2__drainPendingAll(acr_h2__h2wstateWithConnWin(ws, nw));
    }
  } else if ((!swins.has(sid))) {
    return ws;
  } else {
    const nw = al_wrap((swins.get(sid) + inc));
    if ((nw > 2147483647n)) {
      const ws1 = acr_h2__writerDropStream(acr_h2__writerWrite(ws, acr_h2__acrH2FrameRstStream(sid, 3n), 5000n), sid);
      acr_h2__writerNotify(ws1, sid, 1n);
      return ws1;
    } else {
      return acr_h2__drainPendingAll(acr_h2__h2wstateWithSwins(ws, mapPut(swins, sid, nw)));
    }
  }
}

/**
 * Apply peer SETTINGS to the writer, failing closed with GOAWAY(FLOW_CONTROL_ERROR) when the
 * INITIAL_WINDOW_SIZE delta pushes any open stream window above 2^31 - 1.
 */
// local
/** @param {AcrH2__H2WState} ws @param {bigint} mf @param {bigint} iw @param {bigint} ht @caps (!io !actors) @returns {AcrH2__H2WState} */
function acr_h2__writerPeerSettings(ws, mf, iw, ht) {
  if (al_truthy(acr_h2__h2wstateClosed(ws))) {
    return ws;
  } else {
    const delta = al_wrap((iw - acr_h2__h2wstatePeerInitWin(ws)));
    const sw0 = acr_h2__h2wstateSwins(ws);
    const sw1 = ((delta === 0n) ? sw0 : acr_h2__adjustStreamWins(sw0, mapKeys(sw0), delta));
    const ws1 = acr_h2__makeH2wstate(
      acr_h2__h2wstateTr(ws),
      acr_h2__acrH2HpackSetProtoMax(acr_h2__h2wstateHpack(ws), ht),
      acr_h2__h2wstateConnWin(ws),
      iw,
      mf,
      sw1,
      acr_h2__h2wstatePending(ws),
      null,
      acr_h2__h2wstateSrvOwner(ws),
      acr_h2__h2wstateCliOwner(ws)
    );
    if (al_truthy(acr_h2__streamWinsOverflowP(sw1, mapKeys(sw1)))) {
      return acr_h2__writerFail(acr_h2__writerWrite(ws1, acr_h2__acrH2FrameGoaway(0n, 3n, "initial window size overflow"), 5000n));
    } else {
      return acr_h2__drainPendingAll(ws1);
    }
  }
}

/** Reply to an optional shutdown waiter. */
// local
/** @param {(Pid<AcrH2__H2WriterAck> | null)} replyTo @caps !actors @returns {boolean} */
function acr_h2__writerAck(replyTo) {
  if ((!(replyTo === null))) {
    send(replyTo, AcrH2__H2WDone(self()));
  }
  return true;
}

/**
 * Dedicated per-connection writer actor owning HPACK encoder, wire writes, and send flow control;
 * any write failure closes the transport exactly once so descriptors never leak.
 */
// local
/** @param {AcrH2__H2WState} ws @caps (!io !actors) @returns {string} */
function acr_h2__h2WriterLoop(ws) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WSendRaw")) {
    const wire = __xar_msg.wire;
    return acr_h2__h2WriterLoop(acr_h2__writerWrite(ws, wire, 15000n));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WSendCtl")) {
    const wire = __xar_msg.wire;
    const ws1 = acr_h2__writerWrite(ws, wire, 15000n);
    acr_h2__writerCtlAck(ws1);
    return acr_h2__h2WriterLoop(ws1);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WOpenStream")) {
    const sid = __xar_msg.sid;
    if (al_truthy(acr_h2__h2wstateClosed(ws))) {
      return acr_h2__h2WriterLoop(ws);
    } else {
      return acr_h2__h2WriterLoop(acr_h2__h2wstateWithSwins(
        ws,
        mapPut(acr_h2__h2wstateSwins(ws), sid, acr_h2__h2wstatePeerInitWin(ws))
      ));
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WSendReq")) {
    const sid = __xar_msg.sid;
    const method = __xar_msg.method;
    const path = __xar_msg.path;
    const scheme = __xar_msg.scheme;
    const authority = __xar_msg.authority;
    const headers = __xar_msg.headers;
    const body = __xar_msg.body;
    if (al_truthy(acr_h2__h2wstateClosed(ws))) {
      return acr_h2__h2WriterLoop(ws);
    } else {
      return acr_h2__h2WriterLoop(acr_h2__writerSendHeaders(ws, sid, (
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
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WSendResp")) {
    const sid = __xar_msg.sid;
    const status = __xar_msg.status;
    const headers = __xar_msg.headers;
    const body = __xar_msg.body;
    if ((al_truthy(acr_h2__h2wstateClosed(ws)) || (!acr_h2__h2wstateSwins(ws).has(sid)))) {
      return acr_h2__h2WriterLoop(ws);
    } else {
      const st = (((status >= 200n) && (status <= 599n)) ? status : 500n);
      return acr_h2__h2WriterLoop(acr_h2__writerSendHeaders(ws, sid, [cons(":status", String(st))], headers, body));
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WWindowUpdate")) {
    const sid = __xar_msg.sid;
    const inc = __xar_msg.inc;
    return acr_h2__h2WriterLoop(acr_h2__writerWindowUpdate(ws, sid, inc));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WPeerSettings")) {
    const newMaxFrame = __xar_msg.maxFrame;
    const newInitWin = __xar_msg.initWin;
    const newHdrTbl = __xar_msg.hdrTbl;
    return acr_h2__h2WriterLoop(acr_h2__writerPeerSettings(ws, newMaxFrame, newInitWin, newHdrTbl));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WCancelStream")) {
    const sid = __xar_msg.sid;
    return acr_h2__h2WriterLoop(acr_h2__writerDropStream(ws, sid));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WCancelAndReset")) {
    const sid = __xar_msg.sid;
    const errCode = __xar_msg.errCode;
    return acr_h2__h2WriterLoop(acr_h2__writerDropStream(acr_h2__writerWrite(ws, acr_h2__acrH2FrameRstStream(sid, errCode), 5000n), sid));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WResetIfOpen")) {
    const sid = __xar_msg.sid;
    const errCode = __xar_msg.errCode;
    if (acr_h2__h2wstateSwins(ws).has(sid)) {
      return acr_h2__h2WriterLoop(acr_h2__writerDropStream(acr_h2__writerWrite(ws, acr_h2__acrH2FrameRstStream(sid, errCode), 5000n), sid));
    } else {
      return acr_h2__h2WriterLoop(ws);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WGoAway")) {
    const lastSid = __xar_msg.lastSid;
    const errCode = __xar_msg.errCode;
    const debug = __xar_msg.debug;
    return acr_h2__h2WriterLoop(acr_h2__writerWrite(ws, acr_h2__acrH2FrameGoaway(lastSid, errCode, debug), 3000n));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WGoAwayAndClose")) {
    const lastSid = __xar_msg.lastSid;
    const errCode = __xar_msg.errCode;
    const debug = __xar_msg.debug;
    const replyTo = __xar_msg.replyTo;
    const ws1 = acr_h2__writerWrite(ws, acr_h2__acrH2FrameGoaway(lastSid, errCode, debug), 3000n);
    acr_h2__writerFail(ws1);
    acr_h2__writerAck(replyTo);
    return sym("closed");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2WStop")) {
    const replyTo = __xar_msg.replyTo;
    acr_h2__writerFail(ws);
    acr_h2__writerAck(replyTo);
    return sym("stopped");
  }
  return null;
}

/** Read one full validated RFC 9113 frame from tr + buf into a ReadFrameRes record. */
// local
/** @param {AcrH2__H2Transport} tr @param {string} buf @param {bigint} maxFrame @caps (!io !actors) @returns {AcrH2__ReadFrameRes} */
function acr_h2__readFrameFromTransport(tr, buf, maxFrame) {
  const __xar_m = acr_h2__transportReadExact(tr, buf, 9n, -1n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ExactEof")) {
    return acr_h2__makeReadframeres(sym("eof"), null, 0n, "", "");
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ExactOk")) {
    const hdr9 = __xar_m.data;
    const buf1 = __xar_m.rest;
    const plen = acr_h2__readU24Be(hdr9, 0n);
    const ftype = al_at(hdr9, 3n);
    const flags = al_at(hdr9, 4n);
    const sid = acr_h2__readU31Be(hdr9, 5n);
    if ((plen > maxFrame)) {
      return acr_h2__makeReadframeres(sym("err"), null, 6n, "frame exceeds SETTINGS_MAX_FRAME_SIZE", "");
    } else {
      const __xar_m_2 = acr_h2__transportReadExact(tr, buf1, plen, -1n);
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__H2ExactEof")) {
        return acr_h2__makeReadframeres(sym("eof"), null, 0n, "", "");
      }
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrH2__H2ExactOk")) {
        const payload = __xar_m_2.data;
        const buf2 = __xar_m_2.rest;
        const frame = acr_h2__makeH2frame(ftype, flags, sid, payload);
        const verr = acr_h2__validateH2Frame(frame);
        if ((verr === null)) {
          return acr_h2__makeReadframeres(sym("ok"), frame, 0n, "", buf2);
        } else {
          return acr_h2__makeReadframeres(sym("err"), null, head(verr), tail(verr), "");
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
/** @param {bigint} credits @caps !actors @returns {bigint} */
function acr_h2__readerAwaitCredit(credits) {
  if ((credits > 0n)) {
    return credits;
  } else {
    const __xar_msg = recvTimeout(30000n); // recv-match
    if (__xar_msg === null) {
      return 1n;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2RdCredit")) {
        const n = __xar_m.n;
        return al_wrap((credits + n));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2RdStop")) {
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
/** @param {AcrH2__H2Transport} tr @param {string} buf @param {bigint} maxFrame @param {Pid<AcrH2__H2ClientCmd>} coord @param {bigint} credits @caps (!io !actors) @returns {string} */
function acr_h2__h2CliReaderLoop(tr, buf, maxFrame, coord, credits) {
  const cr = acr_h2__readerAwaitCredit(credits);
  if ((cr < 0n)) {
    return sym("stopped");
  } else {
    const r = acr_h2__readFrameFromTransport(tr, buf, maxFrame);
    const tag = acr_h2__readframeresTag(r);
    const mframe = acr_h2__readframeresFrame(r);
    if ((al_eq(tag, sym("ok")) && (!(mframe === null)))) {
      send(coord, AcrH2__H2CliInFrame(mframe));
      return acr_h2__h2CliReaderLoop(tr, acr_h2__readframeresRest(r), maxFrame, coord, al_wrap((cr - 1n)));
    } else if (al_eq(tag, sym("err"))) {
      send(coord, AcrH2__H2CliInErr(acr_h2__readframeresErrCode(r), acr_h2__readframeresErrDetail(r)));
      return sym("err");
    } else {
      send(coord, AcrH2__H2CliInEof());
      return sym("eof");
    }
  }
}

/**
 * Reader actor for a server connection: pushes decoded frames to the server coordinator, never more
 * than acr-h2-reader-window ahead of it.
 */
// local
/** @param {AcrH2__H2Transport} tr @param {string} buf @param {bigint} maxFrame @param {Pid<AcrH2__H2SrvCoordMsg>} coord @param {bigint} credits @caps (!io !actors) @returns {string} */
function acr_h2__h2SrvReaderLoop(tr, buf, maxFrame, coord, credits) {
  const cr = acr_h2__readerAwaitCredit(credits);
  if ((cr < 0n)) {
    return sym("stopped");
  } else {
    const r = acr_h2__readFrameFromTransport(tr, buf, maxFrame);
    const tag = acr_h2__readframeresTag(r);
    const mframe = acr_h2__readframeresFrame(r);
    if ((al_eq(tag, sym("ok")) && (!(mframe === null)))) {
      send(coord, AcrH2__H2SrvInFrame(mframe));
      return acr_h2__h2SrvReaderLoop(tr, acr_h2__readframeresRest(r), maxFrame, coord, al_wrap((cr - 1n)));
    } else if (al_eq(tag, sym("err"))) {
      send(coord, AcrH2__H2SrvInErr(acr_h2__readframeresErrCode(r), acr_h2__readframeresErrDetail(r)));
      return sym("err");
    } else {
      send(coord, AcrH2__H2SrvInEof());
      return sym("eof");
    }
  }
}

/** Sum the byte lengths of a list of header block fragments. */
// local
/** @param {readonly string[]} xs @param {bigint} acc @returns {bigint} */
function acr_h2__chunksTotalLen(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return acr_h2__chunksTotalLen(tail(xs), al_wrap((acc + al_len(head(xs)))));
  }
}

/**
 * Return t when an accumulating HEADERS+CONTINUATION block exceeds 64 frames or 256 KiB, the
 * bound that stops CONTINUATION floods from growing memory without limit.
 */
// local
/** @param {readonly string[]} chunks @returns {boolean} */
function acr_h2__headerBlockTooBig(chunks) {
  return (al_bool((al_len(chunks) > 64n)) || al_bool((acr_h2__chunksTotalLen(chunks, 0n) > 262144n)));
}

/** Set bit in the active-stream bit set for sid. */
// local
/** @param {ReadonlyMap<bigint, bigint>} act @param {bigint} sid @param {bigint} bit @returns {ReadonlyMap<bigint, bigint>} */
function acr_h2__activeSet(act, sid, bit) {
  return mapPut(act, sid, (al_map_get_or(act, sid, 0n) | bit));
}

/** Clear bit for sid, dropping the entry once neither the stream nor its handler is live. */
// local
/** @param {ReadonlyMap<bigint, bigint>} act @param {bigint} sid @param {bigint} bit @returns {ReadonlyMap<bigint, bigint>} */
function acr_h2__activeClear(act, sid, bit) {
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
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @returns {boolean} */
function acr_h2__srvIdleP(ss, sid) {
  return (al_bool(((sid & 1n) === 0n)) || al_bool((sid > acr_h2__h2srvstateLastSid(ss))));
}

/**
 * Tell this connection's reader to exit, so a reader parked on credit never outlives its
 * coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
 */
// local
/** @param {AcrH2__H2SrvState} ss @caps !actors @returns {boolean} */
function acr_h2__srvWakeReader(ss) {
  send(acr_h2__h2srvstateReader(ss), AcrH2__H2RdStop());
  return true;
}

/** Send a connection error GOAWAY and end the coordinator (nil result). */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} code @param {string} detail @caps !actors @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvGoaway(ss, code, detail) {
  send(
    acr_h2__h2srvstateWriter(ss),
    AcrH2__H2WGoAwayAndClose(acr_h2__h2srvstateLastSid(ss), code, detail, null)
  );
  acr_h2__srvWakeReader(ss);
  return null;
}

/** Drop stream sid's receive state, returning its buffered request-body bytes to the connection budget. */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @returns {AcrH2__H2SrvState} */
function acr_h2__srvDropStream(ss, sid) {
  const streams = acr_h2__h2srvstateStreams(ss);
  if ((!streams.has(sid))) {
    return ss;
  } else {
    return acr_h2__h2srvstateWithStreams(
      acr_h2__h2srvstateWithBuffered(
        ss,
        acr_h2__fxMax(0n, al_wrap((acr_h2__h2srvstateBuffered(ss) - acr_h2__h2srvstreamRecvBytes(streams.get(sid)))))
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
/** @param {AcrH2__H2SrvState} ss @param {bigint} deadlineNs @caps (!io !actors) @returns {boolean} */
function acr_h2__srvLingerDrain(ss, deadlineNs) {
  const rem = al_wrap(al_div(al_wrap((deadlineNs - sysTimeNs())), 1000000n));
  if ((rem <= 0n)) {
    return true;
  } else {
    const __xar_msg = recvTimeout(rem); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2SrvInFrame")) {
        const _f = __xar_m.frame;
        send(acr_h2__h2srvstateReader(ss), AcrH2__H2RdCredit(1n));
        return acr_h2__srvLingerDrain(ss, deadlineNs);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2SrvInEof")) {
        return true;
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2SrvInErr")) {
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
/** @param {AcrH2__H2SrvState} ss @param {string} detail @caps (!io !actors) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvGoawayCalm(ss, detail) {
  send(acr_h2__h2srvstateWriter(ss), AcrH2__H2WGoAway(acr_h2__h2srvstateLastSid(ss), 11n, detail));
  acr_h2__srvLingerDrain(ss, al_wrap((sysTimeNs() + 300000000n)));
  send(acr_h2__h2srvstateWriter(ss), AcrH2__H2WStop(null));
  acr_h2__srvWakeReader(ss);
  return null;
}

/**
 * Reserve credit for one control reply (PING ACK / SETTINGS ACK): past acr-h2-max-pending-ctl
 * replies the writer has not flushed, or acr-h2-max-ctl-frames control frames on this connection,
 * the peer is generating excessive load, so answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the
 * connection instead of queueing replies without bound.
 */
// local
/** @param {AcrH2__H2SrvState} ss @caps (!io !actors) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvCtlReserve(ss) {
  const nrecv = al_wrap((acr_h2__h2srvstateCtlRecv(ss) + 1n));
  if (((acr_h2__h2srvstateCtlPending(ss) >= acr_h2__acrH2MaxPendingCtl()) ||
    (nrecv > acr_h2__acrH2MaxCtlFrames()))) {
    return acr_h2__srvGoawayCalm(ss, "control frame flood");
  } else {
    return acr_h2__h2srvstateWithCtlRecv(
      acr_h2__h2srvstateWithCtlPending(ss, al_wrap((acr_h2__h2srvstateCtlPending(ss) + 1n))),
      nrecv
    );
  }
}

/** Queue one reserved control reply for the writer. */
// local
/** @param {AcrH2__H2SrvState} ss @param {string} wire @caps !actors @returns {AcrH2__H2SrvState} */
function acr_h2__srvCtlEmit(ss, wire) {
  send(acr_h2__h2srvstateWriter(ss), AcrH2__H2WSendCtl(wire));
  return ss;
}

/** Reserve credit for one control reply and queue it. */
// local
/** @param {AcrH2__H2SrvState} ss @param {string} wire @caps (!io !actors) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvSendCtl(ss, wire) {
  const res = acr_h2__srvCtlReserve(ss);
  if ((res === null)) {
    return null;
  } else {
    return acr_h2__srvCtlEmit(res, wire);
  }
}

/**
 * Count one consumed frame and refill the reader's credit window in batches, bounding how far the
 * reader may run ahead of this coordinator.
 */
// local
/** @param {AcrH2__H2SrvState} ss @caps !actors @returns {AcrH2__H2SrvState} */
function acr_h2__srvGrantCredit(ss) {
  const n = al_wrap((acr_h2__h2srvstateRdConsumed(ss) + 1n));
  if ((n < acr_h2__readerRefill())) {
    return acr_h2__h2srvstateWithRdConsumed(ss, n);
  } else {
    send(acr_h2__h2srvstateReader(ss), AcrH2__H2RdCredit(n));
    return acr_h2__h2srvstateWithRdConsumed(ss, 0n);
  }
}

/** Reset stream sid with err-code and drop its receive state and open bit. */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @param {bigint} errCode @caps !actors @returns {AcrH2__H2SrvState} */
function acr_h2__srvResetStream(ss, sid, errCode) {
  send(acr_h2__h2srvstateWriter(ss), AcrH2__H2WCancelAndReset(sid, errCode));
  return acr_h2__h2srvstateWithActive(
    acr_h2__srvDropStream(ss, sid),
    acr_h2__activeClear(acr_h2__h2srvstateActive(ss), sid, 1n)
  );
}

/**
 * Spawn a watched green actor running handler on req; the watcher resets the stream if the handler
 * crashes and always reports H2SrvHandlerDone so concurrency slots are released exactly when it ends.
 */
// local
/** @param {bigint} sid @param {AcrH2__H2ReqMap} req @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @param {Pid<AcrH2__H2WriterCmd>} writer @param {Pid<AcrH2__H2SrvCoordMsg>} coord @caps (!io !actors !e) @returns {boolean} */
function acr_h2__spawnSrvHandler(sid, req, handler, writer, coord) {
  spawn(
    (() => {
      const wme = self();
      const hp = spawn(
        (() => {
          const resp = handler(req);
          const status = acr_h2__acrH2RespStatus(resp);
          const hdrs = acr_h2__acrH2RespHeaders(resp);
          const body = acr_h2__acrH2RespBody(resp);
          send(writer, AcrH2__H2WSendResp(sid, status, hdrs, body));
          send(wme, AcrH2__H2HandlerFin());
          return sym("done");
        }),
        null
      );
      monitor(hp);
      {
        const __xar_msg = recv(); // recv-match
        if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2HandlerFin")) {
          null;
        } else if (((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null)))) &&
          ((p) => al_equal(p, hp))(head(tail(__xar_msg))))) {
          const p = head(tail(__xar_msg));
          send(writer, AcrH2__H2WResetIfOpen(sid, 2n));
        }
      }
      send(coord, AcrH2__H2SrvHandlerDone(sid));
      return sym("watched");
    }),
    null
  );
  return true;
}

/** Dispatch a complete request on sid to a watched handler and mark the handler live. */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @param {string} method @param {string} path @param {string} scheme @param {string} authority @param {ReadonlyMap<string, string>} headers @param {ReadonlyMap<string, string>} trailers @param {string} body @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {AcrH2__H2SrvState} */
function acr_h2__srvDispatch(ss, sid, method, path, scheme, authority, headers, trailers, body, handler) {
  const req = acr_h2__makeReqMap(method, path, scheme, authority, headers, trailers, body);
  acr_h2__spawnSrvHandler(sid, req, handler, acr_h2__h2srvstateWriter(ss), self());
  return acr_h2__h2srvstateWithActive(
    acr_h2__srvDropStream(ss, sid),
    acr_h2__activeSet(acr_h2__h2srvstateActive(ss), sid, 2n)
  );
}

/** Apply a writer lifecycle event: the stream is no longer open (kind 1 also drops receive state). */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @param {bigint} kind @caps !actors @returns {AcrH2__H2SrvState} */
function acr_h2__srvApplyWriterEv(ss, sid, kind) {
  const ss1 = acr_h2__h2srvstateWithActive(ss, acr_h2__activeClear(acr_h2__h2srvstateActive(ss), sid, 1n));
  if ((kind === 1n)) {
    return acr_h2__srvDropStream(ss1, sid);
  } else {
    return ss1;
  }
}

/**
 * At the concurrency limit, absorb already-sent writer/handler completion events for up to ms so
 * a stream whose END_STREAM was just written is not miscounted (the peer may legally reuse its slot).
 */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} ms @caps !actors @returns {AcrH2__H2SrvState} */
function acr_h2__srvAwaitSlot(ss, ms) {
  if (((al_len(acr_h2__h2srvstateActive(ss)) < acr_h2__h2srvstateMaxStreams(ss)) || (ms <= 0n))) {
    return ss;
  } else {
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return ss;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2SrvWriterEv")) {
        const sid = __xar_m.sid;
        const kind = __xar_m.kind;
        return acr_h2__srvAwaitSlot(acr_h2__srvApplyWriterEv(ss, sid, kind), ms);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2SrvHandlerDone")) {
        const sid = __xar_m.sid;
        return acr_h2__srvAwaitSlot(acr_h2__h2srvstateWithActive(ss, acr_h2__activeClear(acr_h2__h2srvstateActive(ss), sid, 2n)), ms);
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
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @param {readonly [string, string][]} pairs @param {boolean} es @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {AcrH2__H2SrvState} */
function acr_h2__srvOnNewStream(ss, sid, pairs, es, handler) {
  const ss_2 = acr_h2__srvAwaitSlot(ss, 100n);
  const ph = acr_h2__parseHeaderBlock(pairs, 0n);
  const writer = acr_h2__h2srvstateWriter(ss_2);
  if ((al_len(acr_h2__h2srvstateActive(ss_2)) >= acr_h2__h2srvstateMaxStreams(ss_2))) {
    send(writer, AcrH2__H2WCancelAndReset(sid, 7n));
    return ss_2;
  } else if ((!(al_equal(acr_h2__h2parsedheadersErr(ph), "")))) {
    send(writer, AcrH2__H2WCancelAndReset(sid, 1n));
    return ss_2;
  } else if ((acr_h2__h2parsedheadersClen(ph) > acr_h2__h2srvstateMaxBody(ss_2))) {
    send(writer, AcrH2__H2WCancelAndReset(sid, 8n));
    return ss_2;
  } else {
    send(writer, AcrH2__H2WOpenStream(sid));
    const ss1 = acr_h2__h2srvstateWithActive(ss_2, acr_h2__activeSet(acr_h2__h2srvstateActive(ss_2), sid, 1n));
    if ((al_truthy(es) && (acr_h2__h2parsedheadersClen(ph) > 0n))) {
      return acr_h2__srvResetStream(ss1, sid, 1n);
    } else if (al_truthy(es)) {
      return acr_h2__srvDispatch(ss1, sid, acr_h2__h2parsedheadersMethod(ph), acr_h2__h2parsedheadersPath(ph), acr_h2__h2parsedheadersScheme(ph), acr_h2__h2parsedheadersAuthority(ph), acr_h2__h2parsedheadersHeaders(ph), new Map(), "", handler);
    } else {
      return acr_h2__h2srvstateWithStreams(
        ss1,
        mapPut(acr_h2__h2srvstateStreams(ss1), sid, acr_h2__makeH2srvstream(
          acr_h2__h2parsedheadersMethod(ph),
          acr_h2__h2parsedheadersPath(ph),
          acr_h2__h2parsedheadersScheme(ph),
          acr_h2__h2parsedheadersAuthority(ph),
          acr_h2__h2parsedheadersHeaders(ph),
          null,
          0n,
          acr_h2__h2parsedheadersClen(ph),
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
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @param {readonly [string, string][]} pairs @param {boolean} es @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {AcrH2__H2SrvState} */
function acr_h2__srvOnTrailers(ss, sid, pairs, es, handler) {
  const st = acr_h2__h2srvstateStreams(ss).get(sid);
  const ph = acr_h2__parseHeaderBlock(pairs, 2n);
  if (((!al_truthy(es)) || (!(al_equal(acr_h2__h2parsedheadersErr(ph), ""))))) {
    return acr_h2__srvResetStream(ss, sid, 1n);
  } else if (((acr_h2__h2srvstreamClen(st) >= 0n) &&
    (!(acr_h2__h2srvstreamClen(st) === acr_h2__h2srvstreamRecvBytes(st))))) {
    return acr_h2__srvResetStream(ss, sid, 1n);
  } else {
    return acr_h2__srvDispatch(ss, sid, acr_h2__h2srvstreamMethod(st), acr_h2__h2srvstreamPath(st), acr_h2__h2srvstreamScheme(st), acr_h2__h2srvstreamAuthority(st), acr_h2__h2srvstreamHeaders(st), acr_h2__h2parsedheadersHeaders(ph), bytesConcat(reverse(acr_h2__h2srvstreamBodyChunks(st))), handler);
  }
}

/** Decode a complete server header block (keeping HPACK state in sync even for refused streams). */
// local
/** @param {AcrH2__H2SrvState} ss @param {bigint} sid @param {string} hblock @param {boolean} es @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvFinishHeaders(ss, sid, hblock, es, handler) {
  const __xar_m = acr_h2__acrH2HpackDecode(acr_h2__h2srvstateHpack(ss), hblock);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackErr")) {
    const detail = __xar_m.detail;
    return acr_h2__srvGoaway(ss, 9n, detail);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackOk")) {
    const pairs = __xar_m.headers;
    const hpack1 = __xar_m.ctx;
    const ss1 = acr_h2__h2srvstateWithHpack(ss, hpack1);
    if (acr_h2__h2srvstateStreams(ss1).has(sid)) {
      return acr_h2__srvOnTrailers(ss1, sid, pairs, es, handler);
    } else {
      return acr_h2__srvOnNewStream(ss1, sid, pairs, es, handler);
    }
  }
  return null;
}

/** Clear any pending CONTINUATION accumulation. */
// local
/** @param {AcrH2__H2SrvState} ss @returns {AcrH2__H2SrvState} */
function acr_h2__srvClearCont(ss) {
  return acr_h2__h2srvstateWithContEs(
    acr_h2__h2srvstateWithContChunks(acr_h2__h2srvstateWithContSid(ss, 0n), null),
    null
  );
}

/** Handle a CONTINUATION frame while a header block is open on cont-sid. */
// local
/** @param {AcrH2__H2SrvState} ss @param {AcrH2__H2Frame} frame @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvOnContinuation(ss, frame, handler) {
  const contSid = acr_h2__h2srvstateContSid(ss);
  if (((!(acr_h2__h2frameFtype(frame) === 9n)) || (!(acr_h2__h2frameStreamId(frame) === contSid)))) {
    return acr_h2__srvGoaway(ss, 1n, "expected CONTINUATION frame");
  } else {
    const chunks1 = cons(acr_h2__h2framePayload(frame), acr_h2__h2srvstateContChunks(ss));
    const eh = al_bool((!((acr_h2__h2frameFlags(frame) & 4n) === 0n)));
    if (al_truthy(acr_h2__headerBlockTooBig(chunks1))) {
      return acr_h2__srvGoaway(ss, 11n, "header block too large");
    } else if ((!al_truthy(eh))) {
      return acr_h2__h2srvstateWithContChunks(ss, chunks1);
    } else {
      return acr_h2__srvFinishHeaders(acr_h2__srvClearCont(ss), contSid, bytesConcat(reverse(chunks1)), acr_h2__h2srvstateContEs(ss), handler);
    }
  }
}

/** Handle a HEADERS frame: open a new stream (odd, increasing ID) or deliver trailers. */
// local
/** @param {AcrH2__H2SrvState} ss @param {AcrH2__H2Frame} frame @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvOnHeaders(ss, frame, handler) {
  const sid = acr_h2__h2frameStreamId(frame);
  const flags = acr_h2__h2frameFlags(frame);
  if (((!acr_h2__h2srvstateStreams(ss).has(sid)) &&
    (((sid & 1n) === 0n) || (sid <= acr_h2__h2srvstateLastSid(ss))))) {
    return acr_h2__srvGoaway(ss, 1n, "invalid client stream ID");
  } else {
    const frag = acr_h2__stripHeadersEnvelope(flags, acr_h2__h2framePayload(frame));
    const es = al_bool((!((flags & 1n) === 0n)));
    const eh = al_bool((!((flags & 4n) === 0n)));
    const ss1 = acr_h2__h2srvstateWithLastSid(ss, acr_h2__fxMax(sid, acr_h2__h2srvstateLastSid(ss)));
    if ((!al_truthy(eh))) {
      return acr_h2__h2srvstateWithContEs(
        acr_h2__h2srvstateWithContChunks(acr_h2__h2srvstateWithContSid(ss1, sid), [frag]),
        es
      );
    } else {
      return acr_h2__srvFinishHeaders(ss1, sid, frag, es, handler);
    }
  }
}

/**
 * Handle a DATA frame: connection flow control, idle/closed checks, stream window, max-body,
 * content-length enforcement, the per-connection buffered-body budget, and dispatch on END_STREAM.
 */
// local
/** @param {AcrH2__H2SrvState} ss @param {AcrH2__H2Frame} frame @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvOnData(ss, frame, handler) {
  const sid = acr_h2__h2frameStreamId(frame);
  const flags = acr_h2__h2frameFlags(frame);
  const payload = acr_h2__h2framePayload(frame);
  const flen = al_len(payload);
  const writer = acr_h2__h2srvstateWriter(ss);
  const connWin = acr_h2__h2srvstateConnWin(ss);
  if ((flen > connWin)) {
    return acr_h2__srvGoaway(ss, 3n, "connection receive window exceeded");
  } else {
    const cwin1 = al_wrap((connWin - flen));
    const ccons1 = al_wrap((acr_h2__h2srvstateConnConsumed(ss) + flen));
    const updC = al_bool((ccons1 >= 16384n));
    const ss1 = acr_h2__h2srvstateWithConnConsumed(
      acr_h2__h2srvstateWithConnWin(ss, (al_truthy(updC) ? al_wrap((cwin1 + ccons1)) : cwin1)),
      (al_truthy(updC) ? 0n : ccons1)
    );
    if (al_truthy(updC)) {
      send(writer, AcrH2__H2WSendRaw(acr_h2__acrH2FrameWindowUpdate(0n, ccons1)));
    }
    if (al_truthy(acr_h2__srvIdleP(ss1, sid))) {
      return acr_h2__srvGoaway(ss1, 1n, "DATA on idle stream");
    } else if ((!acr_h2__h2srvstateStreams(ss1).has(sid))) {
      return acr_h2__srvResetStream(ss1, sid, 5n);
    } else {
      const st = acr_h2__h2srvstateStreams(ss1).get(sid);
      const data = acr_h2__stripDataPadding(flags, payload);
      const dlen = al_len(data);
      const nbytes = al_wrap((acr_h2__h2srvstreamRecvBytes(st) + dlen));
      const nbuffered = al_wrap((acr_h2__h2srvstateBuffered(ss1) + dlen));
      const clen = acr_h2__h2srvstreamClen(st);
      const es = al_bool((!((flags & 1n) === 0n)));
      const chunks1 = (
        (dlen === 0n)
          ? acr_h2__h2srvstreamBodyChunks(st)
          : cons(data, acr_h2__h2srvstreamBodyChunks(st))
      );
      if ((flen > acr_h2__h2srvstreamRecvWin(st))) {
        return acr_h2__srvResetStream(ss1, sid, 3n);
      } else if ((nbytes > acr_h2__h2srvstateMaxBody(ss1))) {
        return acr_h2__srvResetStream(ss1, sid, 8n);
      } else if (((clen >= 0n) && (nbytes > clen))) {
        return acr_h2__srvResetStream(ss1, sid, 1n);
      } else if ((al_truthy(es) && (clen >= 0n) && (!(nbytes === clen)))) {
        return acr_h2__srvResetStream(ss1, sid, 1n);
      } else if (al_truthy(es)) {
        return acr_h2__srvDispatch(ss1, sid, acr_h2__h2srvstreamMethod(st), acr_h2__h2srvstreamPath(st), acr_h2__h2srvstreamScheme(st), acr_h2__h2srvstreamAuthority(st), acr_h2__h2srvstreamHeaders(st), new Map(), bytesConcat(reverse(chunks1)), handler);
      } else if ((nbuffered > acr_h2__h2srvstateBufMax(ss1))) {
        return acr_h2__srvResetStream(ss1, sid, 11n);
      } else {
        const swin1 = al_wrap((acr_h2__h2srvstreamRecvWin(st) - flen));
        const scons1 = al_wrap((acr_h2__h2srvstreamRecvConsumed(st) + flen));
        const updS = al_bool((scons1 >= 16384n));
        const st1 = acr_h2__makeH2srvstream(
          acr_h2__h2srvstreamMethod(st),
          acr_h2__h2srvstreamPath(st),
          acr_h2__h2srvstreamScheme(st),
          acr_h2__h2srvstreamAuthority(st),
          acr_h2__h2srvstreamHeaders(st),
          chunks1,
          nbytes,
          clen,
          (al_truthy(updS) ? al_wrap((swin1 + scons1)) : swin1),
          (al_truthy(updS) ? 0n : scons1)
        );
        if (al_truthy(updS)) {
          send(writer, AcrH2__H2WSendRaw(acr_h2__acrH2FrameWindowUpdate(sid, scons1)));
        }
        return acr_h2__h2srvstateWithBuffered(
          acr_h2__h2srvstateWithStreams(ss1, mapPut(acr_h2__h2srvstateStreams(ss1), sid, st1)),
          nbuffered
        );
      }
    }
  }
}

/** Handle a non-ACK SETTINGS frame from the client. */
// local
/** @param {AcrH2__H2SrvState} ss @param {string} payload @caps (!io !actors) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvOnSettings(ss, payload) {
  const sv = acr_h2__parseSettingsLoop(payload, 0n, al_len(payload), acr_h2__makeH2settingsvals(
    true,
    0n,
    acr_h2__h2srvstatePeerHdrTbl(ss),
    acr_h2__h2srvstatePeerInitWin(ss),
    acr_h2__h2srvstatePeerMaxFrame(ss),
    0n
  ));
  if ((!al_truthy(acr_h2__h2settingsvalsOk(sv)))) {
    return acr_h2__srvGoaway(ss, acr_h2__h2settingsvalsErrCode(sv), "invalid SETTINGS");
  } else {
    const acked = acr_h2__srvCtlReserve(ss);
    if ((acked === null)) {
      return null;
    } else {
      const writer = acr_h2__h2srvstateWriter(acked);
      send(
        writer,
        AcrH2__H2WPeerSettings(
          acr_h2__h2settingsvalsMaxFrame(sv),
          acr_h2__h2settingsvalsInitWin(sv),
          acr_h2__h2settingsvalsHdrTbl(sv)
        )
      );
      acr_h2__srvCtlEmit(acked, acr_h2__acrH2FrameSettingsAck());
      return acr_h2__h2srvstateWithGotSettings(
        acr_h2__h2srvstateWithPeerHdrTbl(
          acr_h2__h2srvstateWithPeerInitWin(
            acr_h2__h2srvstateWithPeerMaxFrame(acked, acr_h2__h2settingsvalsMaxFrame(sv)),
            acr_h2__h2settingsvalsInitWin(sv)
          ),
          acr_h2__h2settingsvalsHdrTbl(sv)
        ),
        true
      );
    }
  }
}

/** Dispatch one validated incoming frame on a server connection; nil ends the connection. */
// local
/** @param {AcrH2__H2SrvState} ss @param {AcrH2__H2Frame} frame @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2SrvState | null)} */
function acr_h2__srvOnFrame(ss, frame, handler) {
  const ftype = acr_h2__h2frameFtype(frame);
  const flags = acr_h2__h2frameFlags(frame);
  const sid = acr_h2__h2frameStreamId(frame);
  const payload = acr_h2__h2framePayload(frame);
  const writer = acr_h2__h2srvstateWriter(ss);
  if ((acr_h2__h2srvstateContSid(ss) > 0n)) {
    return acr_h2__srvOnContinuation(ss, frame, handler);
  } else if (((!al_truthy(acr_h2__h2srvstateGotSettings(ss))) &&
    (!((ftype === 4n) && ((flags & 1n) === 0n))))) {
    return acr_h2__srvGoaway(ss, 1n, "first frame must be SETTINGS");
  } else if ((ftype === 9n)) {
    return acr_h2__srvGoaway(ss, 1n, "unexpected CONTINUATION frame");
  } else if ((ftype === 4n)) {
    if ((!((flags & 1n) === 0n))) {
      return ss;
    } else {
      return acr_h2__srvOnSettings(ss, payload);
    }
  } else if ((ftype === 6n)) {
    if (((flags & 1n) === 0n)) {
      return acr_h2__srvSendCtl(ss, acr_h2__acrH2FramePing(payload, true));
    } else {
      return ss;
    }
  } else if ((ftype === 8n)) {
    if ((sid === 0n)) {
      send(writer, AcrH2__H2WWindowUpdate(0n, acr_h2__readU31Be(payload, 0n)));
      return ss;
    } else if (al_truthy(acr_h2__srvIdleP(ss, sid))) {
      return acr_h2__srvGoaway(ss, 1n, "WINDOW_UPDATE on idle stream");
    } else if (acr_h2__h2srvstateActive(ss).has(sid)) {
      send(writer, AcrH2__H2WWindowUpdate(sid, acr_h2__readU31Be(payload, 0n)));
      return ss;
    } else {
      return ss;
    }
  } else if ((ftype === 3n)) {
    if (al_truthy(acr_h2__srvIdleP(ss, sid))) {
      return acr_h2__srvGoaway(ss, 1n, "RST_STREAM on idle stream");
    } else {
      send(writer, AcrH2__H2WCancelStream(sid));
      return acr_h2__h2srvstateWithActive(
        acr_h2__srvDropStream(ss, sid),
        acr_h2__activeClear(acr_h2__h2srvstateActive(ss), sid, 1n)
      );
    }
  } else if ((ftype === 7n)) {
    send(writer, AcrH2__H2WStop(null));
    acr_h2__srvWakeReader(ss);
    return null;
  } else if ((ftype === 5n)) {
    return acr_h2__srvGoaway(ss, 1n, "PUSH_PROMISE from client");
  } else if ((ftype === 1n)) {
    return acr_h2__srvOnHeaders(ss, frame, handler);
  } else if ((ftype === 0n)) {
    return acr_h2__srvOnData(ss, frame, handler);
  } else {
    return ss;
  }
}

/** Server connection coordinator loop: processes frames and lifecycle events without blocking on handlers. */
// local
/** @param {AcrH2__H2SrvState} ss @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {string} */
function acr_h2__h2SrvCoordLoop(ss, handler) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvStopConn")) {
    send(
      acr_h2__h2srvstateWriter(ss),
      AcrH2__H2WGoAwayAndClose(acr_h2__h2srvstateLastSid(ss), 0n, "server stopping", null)
    );
    acr_h2__srvWakeReader(ss);
    return sym("stopped");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvInEof")) {
    send(acr_h2__h2srvstateWriter(ss), AcrH2__H2WStop(null));
    acr_h2__srvWakeReader(ss);
    return sym("eof");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvInErr")) {
    const code = __xar_msg.code;
    const detail = __xar_msg.detail;
    send(
      acr_h2__h2srvstateWriter(ss),
      AcrH2__H2WGoAwayAndClose(acr_h2__h2srvstateLastSid(ss), code, detail, null)
    );
    acr_h2__srvWakeReader(ss);
    return sym("proto-err");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvWriterEv")) {
    const sid = __xar_msg.sid;
    const kind = __xar_msg.kind;
    return acr_h2__h2SrvCoordLoop(acr_h2__srvApplyWriterEv(ss, sid, kind), handler);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvCtlAck")) {
    return acr_h2__h2SrvCoordLoop(acr_h2__h2srvstateWithCtlPending(
      ss,
      acr_h2__fxMax(0n, al_wrap((acr_h2__h2srvstateCtlPending(ss) - 1n)))
    ), handler);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvHandlerDone")) {
    const sid = __xar_msg.sid;
    return acr_h2__h2SrvCoordLoop(acr_h2__h2srvstateWithActive(ss, acr_h2__activeClear(acr_h2__h2srvstateActive(ss), sid, 2n)), handler);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2SrvInFrame")) {
    const frame = __xar_msg.frame;
    const r = acr_h2__srvOnFrame(ss, frame, handler);
    if ((r === null)) {
      return sym("closed");
    } else {
      return acr_h2__h2SrvCoordLoop(acr_h2__srvGrantCredit(r), handler);
    }
  }
  return null;
}

/**
 * Run the HTTP/2 server protocol over a connected transport with explicit receive body and
 * concurrent-stream bounds (advertised as SETTINGS_MAX_CONCURRENT_STREAMS).
 */
/** @param {AcrH2__H2Transport} tr @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @param {bigint} maxBody @param {bigint} maxStreams @caps (!io !actors !e) @returns {string} */
function acr_h2__acrH2ServeTransportOpts(tr, handler, maxBody, maxStreams) {
  const __xar_m = acr_h2__transportReadExact(tr, "", 24n, 10000n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ExactEof")) {
    acr_h2__transportClose(tr);
    return sym("bad-preface");
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ExactOk")) {
    const pref = __xar_m.data;
    const rest = __xar_m.rest;
    if ((!(al_equal(pref, acr_h2__acrH2Preface())))) {
      acr_h2__transportClose(tr);
      return sym("bad-preface");
    } else {
      const initSettings = acr_h2__acrH2FrameSettings([cons(3n, maxStreams), cons(4n, 65535n), cons(5n, 16384n), cons(6n, acr_h2__acrH2MaxHeaderList())]);
      const okW = acr_h2__transportWriteAll(tr, initSettings, 10000n);
      if ((!al_truthy(okW))) {
        acr_h2__transportClose(tr);
        return sym("write-err");
      } else {
        const coord = self();
        const writer = spawn(
          (() => {
            return acr_h2__h2WriterLoop(acr_h2__makeH2wstate(
              tr,
              acr_h2__acrH2HpackNew(4096n),
              65535n,
              65535n,
              16384n,
              new Map(),
              null,
              null,
              coord,
              null
            ));
          }),
          null
        );
        const reader = spawn(
          (() => {
            acr_h2__transportWatch(tr);
            return acr_h2__h2SrvReaderLoop(tr, rest, 16384n, coord, acr_h2__acrH2ReaderWindow());
          }),
          null
        );
        return acr_h2__h2SrvCoordLoop(acr_h2__makeH2srvstate(
          writer,
          reader,
          acr_h2__acrH2HpackNew(4096n),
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
          acr_h2__fxMax(acr_h2__acrH2MaxConnBuffer(), maxBody),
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
/** @param {AcrH2__H2Transport} tr @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {string} */
function acr_h2__acrH2ServeTransport(tr, handler) {
  return acr_h2__acrH2ServeTransportOpts(tr, handler, acr_h2__acrH2DefaultMaxBody(), 128n);
}

/** Notify all active server connection coordinators to stop gracefully. */
// local
/** @param {readonly Pid<AcrH2__H2SrvCoordMsg>[]} conns @caps !actors @returns {boolean} */
function acr_h2__stopAllSrvConns(conns) {
  if ((conns === null)) {
    return true;
  } else {
    send(head(conns), AcrH2__H2SrvStopConn());
    return acr_h2__stopAllSrvConns(tail(conns));
  }
}

/** After asking the accepter to stop, close every descriptor it still hands over until it confirms exit. */
// local
/** @caps (!io !actors) @returns {boolean} */
function acr_h2__h2SrvMgrDrain() {
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2MgrAccept")) {
      const cfd = __xar_m.cfd;
      net.acrTcpClose(cfd);
      return acr_h2__h2SrvMgrDrain();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2MgrAccepterDone")) {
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
/** @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @param {bigint} lfd @param {bigint} maxBody @param {bigint} maxStreams @param {Pid<AcrH2__H2AcceptMsg>} acc @param {ReadonlyMap<Pid<AcrH2__H2SrvCoordMsg>, boolean>} conns @caps (!io !actors !e) @returns {string} */
function acr_h2__h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, conns) {
  const mself = self();
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2MgrAccept")) {
    const cfd = __xar_msg.cfd;
    const cpid = spawn(
      (() => {
        acr_h2__acrH2ServeTransportOpts(acr_h2__acrH2TcpTransport(cfd), handler, maxBody, maxStreams);
        send(mself, AcrH2__H2MgrConnDone(self()));
        return sym("done");
      }),
      null
    );
    return acr_h2__h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, mapPut(conns, cpid, true));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2MgrConnDone")) {
    const cpid = __xar_msg.cpid;
    return acr_h2__h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, mapDel(conns, cpid));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2MgrAccepterDone")) {
    return acr_h2__h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, conns);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2MgrStop")) {
    const replyTo = __xar_msg.replyTo;
    send(acc, AcrH2__H2AcceptStop());
    acr_h2__h2SrvMgrDrain();
    net.acrTcpClose(lfd);
    acr_h2__stopAllSrvConns(mapKeys(conns));
    send(replyTo, AcrH2__H2MgrStopped(mself));
    return sym("stopped");
  }
  return null;
}

/**
 * TCP accept loop forwarding accepted fds to the manager; the stop request is checked before every
 * accept, and the manager is told when the loop has exited.
 */
// local
/** @param {bigint} lfd @param {Pid<AcrH2__H2SrvMgrMsg>} mgr @caps (!io !actors) @returns {string} */
function acr_h2__h2AcceptLoop(lfd, mgr) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    const cfd = net.acrTcpAcceptOpt(lfd, 200n);
    if ((!(cfd === null))) {
      send(mgr, AcrH2__H2MgrAccept(cfd));
    }
    return acr_h2__h2AcceptLoop(lfd, mgr);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2AcceptStop")) {
      send(mgr, AcrH2__H2MgrAccepterDone());
      return sym("stopped");
    }
    return null;
  }
}

/** Start a multiplexed HTTP/2 (h2c) server with explicit max request body and max concurrent streams. */
/** @param {bigint} port @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @param {bigint} maxBody @param {bigint} maxStreams @caps (!io !actors !e) @returns {(AcrH2__H2Server | null)} */
function acr_h2__acrH2StartOpts(port, handler, maxBody, maxStreams) {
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
            return acr_h2__h2AcceptLoop(lfd, mself);
          }),
          null
        );
        return acr_h2__h2SrvMgrLoop(handler, lfd, maxBody, maxStreams, acc, new Map());
      }),
      null
    );
    return acr_h2__makeH2server(lfd, bport, mgr);
  }
}

/** Start a multiplexed HTTP/2 (h2c) server on port (0 for ephemeral) with handler and default bounds. */
/** @param {bigint} port @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2Server | null)} */
function acr_h2__acrH2Start(port, handler) {
  return acr_h2__acrH2StartOpts(port, handler, acr_h2__acrH2DefaultMaxBody(), 128n);
}

/** Alias for acr-h2-start matching acr_http/acr_ws naming conventions. */
/** @param {bigint} port @param {((a0: AcrH2__H2ReqMap) => AcrH2__H2RespMap)} handler @caps (!io !actors !e) @returns {(AcrH2__H2Server | null)} */
function acr_h2__acrH2Serve(port, handler) {
  return acr_h2__acrH2Start(port, handler);
}

/** Return the bound TCP port of a running H2Server. */
/** @param {AcrH2__H2Server} srv @returns {bigint} */
function acr_h2__acrH2Port(srv) {
  return acr_h2__h2serverPort(srv);
}

/**
 * Stop a running H2Server: the manager stops the accepter, closes late descriptors and the
 * listener, and notifies active connections before confirming.
 */
/** @param {AcrH2__H2Server} srv @caps (!io !actors) @returns {boolean} */
function acr_h2__acrH2Stop(srv) {
  const me = self();
  const mgr = acr_h2__h2serverMgr(srv);
  send(mgr, AcrH2__H2MgrStop(me));
  const __xar_msg = recvTimeout(10000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2MgrStopped")) {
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
/** @param {ReadonlyMap<bigint, AcrH2__H2CliStream>} streams @param {readonly bigint[]} ks @param {Pid<AcrH2__H2ClientCmd>} cself @param {AcrH2__H2Result} res @caps !actors @returns {boolean} */
function acr_h2__failAllCliStreams(streams, ks, cself, res) {
  if ((ks === null)) {
    return true;
  } else {
    const sid = head(ks);
    const st = streams.get(sid);
    send(acr_h2__h2clistreamReplyTo(st), AcrH2__H2StreamDone(cself, sid, res));
    return acr_h2__failAllCliStreams(streams, tail(ks), cself, res);
  }
}

/** Fail all queued (never sent) client requests with res. */
// local
/** @param {readonly AcrH2__H2CliQueued[]} q @param {Pid<AcrH2__H2ClientCmd>} cself @param {AcrH2__H2Result} res @caps !actors @returns {boolean} */
function acr_h2__failCliQueue(q, cself, res) {
  if ((q === null)) {
    return true;
  } else {
    const item = head(q);
    send(
      acr_h2__h2cliqueuedReplyTo(item),
      AcrH2__H2StreamDone(cself, acr_h2__h2cliqueuedSid(item), res)
    );
    return acr_h2__failCliQueue(tail(q), cself, res);
  }
}

/** Fail every live PING waiter with a nil answer. */
// local
/** @param {ReadonlyMap<string, AcrH2__H2PingWait>} waiters @param {readonly string[]} ks @param {Pid<AcrH2__H2ClientCmd>} cself @caps !actors @returns {boolean} */
function acr_h2__failAllPingWaiters(waiters, ks, cself) {
  if ((ks === null)) {
    return true;
  } else {
    const w = waiters.get(head(ks));
    const rt = acr_h2__h2pingwaitReplyTo(w);
    if ((!(rt === null))) {
      send(rt, AcrH2__H2PingAns(cself, acr_h2__h2pingwaitToken(w), null));
    }
    return acr_h2__failAllPingWaiters(waiters, tail(ks), cself);
  }
}

/** Fail every stream, queued request, and PING waiter of a client connection. */
// local
/** @param {AcrH2__H2CliState} cs @param {AcrH2__H2Result} res @caps !actors @returns {boolean} */
function acr_h2__cliFailEverything(cs, res) {
  const cself = self();
  const streams = acr_h2__h2clistateStreams(cs);
  const pings = acr_h2__h2clistatePings(cs);
  acr_h2__failAllCliStreams(streams, mapKeys(streams), cself, res);
  acr_h2__failCliQueue(acr_h2__h2clistateQueue(cs), cself, res);
  return acr_h2__failAllPingWaiters(pings, mapKeys(pings), cself);
}

/**
 * Tell this connection's reader to exit, so a reader parked on credit never outlives its
 * coordinator. Harmless when the reader already exited: a send to a dead actor is dropped.
 */
// local
/** @param {AcrH2__H2CliState} cs @caps !actors @returns {boolean} */
function acr_h2__cliWakeReader(cs) {
  send(acr_h2__h2clistateReader(cs), AcrH2__H2RdStop());
  return true;
}

/** Send a connection error GOAWAY, fail everything, and end the coordinator (nil result). */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} code @param {string} detail @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliFatal(cs, code, detail) {
  send(acr_h2__h2clistateWriter(cs), AcrH2__H2WGoAwayAndClose(0n, code, detail, null));
  acr_h2__cliWakeReader(cs);
  acr_h2__cliFailEverything(cs, AcrH2__H2Err(detail));
  return null;
}

/**
 * Hand one control reply (PING ACK / SETTINGS ACK) to the writer under bounded credit; past
 * acr-h2-max-pending-ctl unflushed replies or acr-h2-max-ctl-frames control frames from this server,
 * answer GOAWAY ENHANCE_YOUR_CALM (0x0b) and end the connection rather than queueing without bound.
 */
// local
/** @param {AcrH2__H2CliState} cs @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliCtlReserve(cs) {
  const nrecv = al_wrap((acr_h2__h2clistateCtlRecv(cs) + 1n));
  if (((acr_h2__h2clistateCtlPending(cs) >= acr_h2__acrH2MaxPendingCtl()) ||
    (nrecv > acr_h2__acrH2MaxCtlFrames()))) {
    return acr_h2__cliFatal(cs, 11n, "control frame flood");
  } else {
    return acr_h2__h2clistateWithCtlRecv(
      acr_h2__h2clistateWithCtlPending(cs, al_wrap((acr_h2__h2clistateCtlPending(cs) + 1n))),
      nrecv
    );
  }
}

/** Queue one reserved control reply for the writer. */
// local
/** @param {AcrH2__H2CliState} cs @param {string} wire @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliCtlEmit(cs, wire) {
  send(acr_h2__h2clistateWriter(cs), AcrH2__H2WSendCtl(wire));
  return cs;
}

/** Reserve credit for one control reply and queue it. */
// local
/** @param {AcrH2__H2CliState} cs @param {string} wire @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliSendCtl(cs, wire) {
  const res = acr_h2__cliCtlReserve(cs);
  if ((res === null)) {
    return null;
  } else {
    return acr_h2__cliCtlEmit(res, wire);
  }
}

/** Count one consumed frame and refill the reader's credit window in batches. */
// local
/** @param {AcrH2__H2CliState} cs @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliGrantCredit(cs) {
  const n = al_wrap((acr_h2__h2clistateRdConsumed(cs) + 1n));
  if ((n < acr_h2__readerRefill())) {
    return acr_h2__h2clistateWithRdConsumed(cs, n);
  } else {
    send(acr_h2__h2clistateReader(cs), AcrH2__H2RdCredit(n));
    return acr_h2__h2clistateWithRdConsumed(cs, 0n);
  }
}

/** Send queued requests while the peer's MAX_CONCURRENT_STREAMS allows more open streams. */
// local
/** @param {AcrH2__H2CliState} cs @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliDispatch(cs) {
  const q = acr_h2__h2clistateQueue(cs);
  const streams = acr_h2__h2clistateStreams(cs);
  if (((q === null) ||
    al_truthy(acr_h2__h2clistateGoawayRecvd(cs)) ||
    (al_len(streams) >= acr_h2__h2clistatePeerMaxStreams(cs)))) {
    return cs;
  } else {
    const item = head(q);
    const sid = acr_h2__h2cliqueuedSid(item);
    const st = acr_h2__makeH2clistream(
      acr_h2__h2cliqueuedReplyTo(item),
      acr_h2__h2cliqueuedMethod(item),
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
      acr_h2__h2clistateWriter(cs),
      AcrH2__H2WSendReq(
        sid,
        acr_h2__h2cliqueuedMethod(item),
        acr_h2__h2cliqueuedPath(item),
        acr_h2__h2clistateScheme(cs),
        acr_h2__h2clistateAuthority(cs),
        acr_h2__h2cliqueuedHeaders(item),
        acr_h2__h2cliqueuedBody(item)
      )
    );
    return acr_h2__cliDispatch(acr_h2__h2clistateWithLastSent(
      acr_h2__h2clistateWithStreams(acr_h2__h2clistateWithQueue(cs, tail(q)), mapPut(streams, sid, st)),
      sid
    ));
  }
}

/** Complete stream sid with res, dropping any unsent upload body in the writer and freeing its slot. */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {AcrH2__H2Result} res @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliStreamDone(cs, sid, res) {
  const st = acr_h2__h2clistateStreams(cs).get(sid);
  send(acr_h2__h2clistateWriter(cs), AcrH2__H2WCancelStream(sid));
  send(acr_h2__h2clistreamReplyTo(st), AcrH2__H2StreamDone(self(), sid, res));
  return acr_h2__cliDispatch(acr_h2__h2clistateWithStreams(cs, mapDel(acr_h2__h2clistateStreams(cs), sid)));
}

/** Reset stream sid with err-code and fail its caller with an H2Err detail. */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {bigint} errCode @param {string} detail @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliStreamError(cs, sid, errCode, detail) {
  send(acr_h2__h2clistateWriter(cs), AcrH2__H2WCancelAndReset(sid, errCode));
  return acr_h2__cliStreamDone(cs, sid, AcrH2__H2Err(detail));
}

/** Return t when sid is a stream this client never sent (or an even server-initiated ID). */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @returns {boolean} */
function acr_h2__cliIdleP(cs, sid) {
  return (al_bool(((sid & 1n) === 0n)) || al_bool((sid > acr_h2__h2clistateLastSent(cs))));
}

/** Return t when a response body must match content-length (not HEAD, 204, or 304). */
// local
/** @param {AcrH2__H2CliStream} st @returns {boolean} */
function acr_h2__cliClenEnforced(st) {
  return (
    al_bool((acr_h2__h2clistreamClen(st) >= 0n)) &&
    (
      al_bool((!(al_equal(acr_h2__h2clistreamMethod(st), "HEAD")))) &&
      (
        al_bool((!(acr_h2__h2clistreamStatus(st) === 204n))) &&
        al_bool((!(acr_h2__h2clistreamStatus(st) === 304n)))
      )
    )
  );
}

/**
 * Finish stream sid with H2Ok after verifying the received body against content-length.
 * Cancel any still-open upload on sid (e.g. early trailers-only rejection) so the writer drops it.
 */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {AcrH2__H2CliStream} st @param {ReadonlyMap<string, string>} trailers @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliComplete(cs, sid, st, trailers) {
  if ((al_truthy(acr_h2__cliClenEnforced(st)) &&
    (!(acr_h2__h2clistreamClen(st) === acr_h2__h2clistreamRecvBytes(st))))) {
    return acr_h2__cliStreamError(cs, sid, 1n, "content-length mismatch");
  } else {
    send(acr_h2__h2clistateWriter(cs), AcrH2__H2WResetIfOpen(sid, 8n));
    return acr_h2__cliStreamDone(cs, sid, AcrH2__H2Ok(
      acr_h2__h2clistreamStatus(st),
      acr_h2__h2clistreamHeaders(st),
      bytesConcat(reverse(acr_h2__h2clistreamBodyChunks(st))),
      sid,
      trailers
    ));
  }
}

/** Handle the response HEADERS block: validate pseudo-headers, skip interim 1xx, and complete or record it. */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {AcrH2__H2CliStream} st @param {readonly [string, string][]} pairs @param {boolean} es @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliOnResponseHeaders(cs, sid, st, pairs, es) {
  const ph = acr_h2__parseHeaderBlock(pairs, 1n);
  const status = acr_h2__h2parsedheadersStatus(ph);
  if ((!(al_equal(acr_h2__h2parsedheadersErr(ph), "")))) {
    return acr_h2__cliStreamError(cs, sid, 1n, ("malformed response headers: " + acr_h2__h2parsedheadersErr(ph)));
  } else if ((status < 200n)) {
    if ((al_truthy(es) || (status === 101n))) {
      return acr_h2__cliStreamError(cs, sid, 1n, "invalid interim response");
    } else {
      return cs;
    }
  } else {
    const st1 = acr_h2__makeH2clistream(
      acr_h2__h2clistreamReplyTo(st),
      acr_h2__h2clistreamMethod(st),
      status,
      acr_h2__h2parsedheadersHeaders(ph),
      acr_h2__h2clistreamBodyChunks(st),
      acr_h2__h2clistreamRecvBytes(st),
      acr_h2__h2parsedheadersClen(ph),
      acr_h2__h2clistreamRecvWin(st),
      acr_h2__h2clistreamRecvConsumed(st),
      true
    );
    if (al_truthy(es)) {
      return acr_h2__cliComplete(cs, sid, st1, new Map());
    } else {
      return acr_h2__h2clistateWithStreams(cs, mapPut(acr_h2__h2clistateStreams(cs), sid, st1));
    }
  }
}

/** Handle trailing HEADERS: they must end the stream and hold no pseudo-headers. */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {AcrH2__H2CliStream} st @param {readonly [string, string][]} pairs @param {boolean} es @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliOnTrailers(cs, sid, st, pairs, es) {
  const ph = acr_h2__parseHeaderBlock(pairs, 2n);
  if ((!al_truthy(es))) {
    return acr_h2__cliStreamError(cs, sid, 1n, "trailers without END_STREAM");
  } else if ((!(al_equal(acr_h2__h2parsedheadersErr(ph), "")))) {
    return acr_h2__cliStreamError(cs, sid, 1n, ("malformed trailers: " + acr_h2__h2parsedheadersErr(ph)));
  } else {
    return acr_h2__cliComplete(cs, sid, st, acr_h2__h2parsedheadersHeaders(ph));
  }
}

/** Decode a complete client header block (HPACK state stays in sync for closed streams too). */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {string} hblock @param {boolean} es @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliFinishHeaders(cs, sid, hblock, es) {
  const __xar_m = acr_h2__acrH2HpackDecode(acr_h2__h2clistateHpack(cs), hblock);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackErr")) {
    const detail = __xar_m.detail;
    return acr_h2__cliFatal(cs, 9n, detail);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__HpackOk")) {
    const pairs = __xar_m.headers;
    const hpack1 = __xar_m.ctx;
    const cs1 = acr_h2__h2clistateWithHpack(cs, hpack1);
    if ((!acr_h2__h2clistateStreams(cs1).has(sid))) {
      return cs1;
    } else {
      const st = acr_h2__h2clistateStreams(cs1).get(sid);
      if (al_truthy(acr_h2__h2clistreamHeadersDone(st))) {
        return acr_h2__cliOnTrailers(cs1, sid, st, pairs, es);
      } else {
        return acr_h2__cliOnResponseHeaders(cs1, sid, st, pairs, es);
      }
    }
  }
  return null;
}

/** Clear any pending CONTINUATION accumulation. */
// local
/** @param {AcrH2__H2CliState} cs @returns {AcrH2__H2CliState} */
function acr_h2__cliClearCont(cs) {
  return acr_h2__h2clistateWithContEs(
    acr_h2__h2clistateWithContChunks(acr_h2__h2clistateWithContSid(cs, 0n), null),
    null
  );
}

/** Handle a CONTINUATION frame while a header block is open on cont-sid. */
// local
/** @param {AcrH2__H2CliState} cs @param {AcrH2__H2Frame} frame @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliOnContinuation(cs, frame) {
  const contSid = acr_h2__h2clistateContSid(cs);
  if (((!(acr_h2__h2frameFtype(frame) === 9n)) || (!(acr_h2__h2frameStreamId(frame) === contSid)))) {
    return acr_h2__cliFatal(cs, 1n, "expected CONTINUATION frame");
  } else {
    const chunks1 = cons(acr_h2__h2framePayload(frame), acr_h2__h2clistateContChunks(cs));
    const eh = al_bool((!((acr_h2__h2frameFlags(frame) & 4n) === 0n)));
    if (al_truthy(acr_h2__headerBlockTooBig(chunks1))) {
      return acr_h2__cliFatal(cs, 11n, "header block too large");
    } else if ((!al_truthy(eh))) {
      return acr_h2__h2clistateWithContChunks(cs, chunks1);
    } else {
      return acr_h2__cliFinishHeaders(acr_h2__cliClearCont(cs), contSid, bytesConcat(reverse(chunks1)), acr_h2__h2clistateContEs(cs));
    }
  }
}

/**
 * Handle a DATA frame: connection flow control, idle/order checks, stream window, max-body and
 * content-length enforcement, and completion on END_STREAM.
 */
// local
/** @param {AcrH2__H2CliState} cs @param {AcrH2__H2Frame} frame @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliOnData(cs, frame) {
  const sid = acr_h2__h2frameStreamId(frame);
  const flags = acr_h2__h2frameFlags(frame);
  const payload = acr_h2__h2framePayload(frame);
  const flen = al_len(payload);
  const writer = acr_h2__h2clistateWriter(cs);
  const connWin = acr_h2__h2clistateConnWin(cs);
  if ((flen > connWin)) {
    return acr_h2__cliFatal(cs, 3n, "connection receive window exceeded");
  } else {
    const cwin1 = al_wrap((connWin - flen));
    const ccons1 = al_wrap((acr_h2__h2clistateConnConsumed(cs) + flen));
    const updC = al_bool((ccons1 >= 16384n));
    const cs1 = acr_h2__h2clistateWithConnConsumed(
      acr_h2__h2clistateWithConnWin(cs, (al_truthy(updC) ? al_wrap((cwin1 + ccons1)) : cwin1)),
      (al_truthy(updC) ? 0n : ccons1)
    );
    if (al_truthy(updC)) {
      send(writer, AcrH2__H2WSendRaw(acr_h2__acrH2FrameWindowUpdate(0n, ccons1)));
    }
    if (al_truthy(acr_h2__cliIdleP(cs1, sid))) {
      return acr_h2__cliFatal(cs1, 1n, "DATA on idle stream");
    } else if ((!acr_h2__h2clistateStreams(cs1).has(sid))) {
      return cs1;
    } else {
      const st = acr_h2__h2clistateStreams(cs1).get(sid);
      const data = acr_h2__stripDataPadding(flags, payload);
      const nbytes = al_wrap((acr_h2__h2clistreamRecvBytes(st) + al_len(data)));
      const es = al_bool((!((flags & 1n) === 0n)));
      const chunks1 = (
        (al_len(data) === 0n)
          ? acr_h2__h2clistreamBodyChunks(st)
          : cons(data, acr_h2__h2clistreamBodyChunks(st))
      );
      const swin1 = al_wrap((acr_h2__h2clistreamRecvWin(st) - flen));
      const scons1 = al_wrap((acr_h2__h2clistreamRecvConsumed(st) + flen));
      const updS = (al_bool((!al_truthy(es))) && al_bool((scons1 >= 16384n)));
      const st1 = acr_h2__makeH2clistream(
        acr_h2__h2clistreamReplyTo(st),
        acr_h2__h2clistreamMethod(st),
        acr_h2__h2clistreamStatus(st),
        acr_h2__h2clistreamHeaders(st),
        chunks1,
        nbytes,
        acr_h2__h2clistreamClen(st),
        (al_truthy(updS) ? al_wrap((swin1 + scons1)) : swin1),
        (al_truthy(updS) ? 0n : scons1),
        true
      );
      if ((!al_truthy(acr_h2__h2clistreamHeadersDone(st)))) {
        return acr_h2__cliStreamError(cs1, sid, 1n, "DATA before response HEADERS");
      } else if ((flen > acr_h2__h2clistreamRecvWin(st))) {
        return acr_h2__cliStreamError(cs1, sid, 3n, "stream flow control error");
      } else if ((nbytes > acr_h2__h2clistateMaxBody(cs1))) {
        return acr_h2__cliStreamError(cs1, sid, 8n, "response body exceeds max-body");
      } else if ((al_truthy(acr_h2__cliClenEnforced(st)) && (nbytes > acr_h2__h2clistreamClen(st)))) {
        return acr_h2__cliStreamError(cs1, sid, 1n, "content-length mismatch");
      } else if (al_truthy(es)) {
        return acr_h2__cliComplete(cs1, sid, st1, new Map());
      } else {
        if (al_truthy(updS)) {
          send(writer, AcrH2__H2WSendRaw(acr_h2__acrH2FrameWindowUpdate(sid, scons1)));
        }
        return acr_h2__h2clistateWithStreams(cs1, mapPut(acr_h2__h2clistateStreams(cs1), sid, st1));
      }
    }
  }
}

/** Handle a non-ACK SETTINGS frame from the server, including SETTINGS_MAX_CONCURRENT_STREAMS. */
// local
/** @param {AcrH2__H2CliState} cs @param {string} payload @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliOnSettings(cs, payload) {
  const sv = acr_h2__parseSettingsLoop(payload, 0n, al_len(payload), acr_h2__makeH2settingsvals(
    true,
    0n,
    acr_h2__h2clistatePeerHdrTbl(cs),
    acr_h2__h2clistatePeerInitWin(cs),
    acr_h2__h2clistatePeerMaxFrame(cs),
    acr_h2__h2clistatePeerMaxStreams(cs)
  ));
  if ((!al_truthy(acr_h2__h2settingsvalsOk(sv)))) {
    return acr_h2__cliFatal(cs, acr_h2__h2settingsvalsErrCode(sv), "invalid peer SETTINGS");
  } else {
    const acked = acr_h2__cliCtlReserve(cs);
    if ((acked === null)) {
      return null;
    } else {
      const writer = acr_h2__h2clistateWriter(acked);
      send(
        writer,
        AcrH2__H2WPeerSettings(
          acr_h2__h2settingsvalsMaxFrame(sv),
          acr_h2__h2settingsvalsInitWin(sv),
          acr_h2__h2settingsvalsHdrTbl(sv)
        )
      );
      acr_h2__cliCtlEmit(acked, acr_h2__acrH2FrameSettingsAck());
      return acr_h2__cliDispatch(acr_h2__h2clistateWithGotSettings(
        acr_h2__h2clistateWithPeerMaxStreams(
          acr_h2__h2clistateWithPeerHdrTbl(
            acr_h2__h2clistateWithPeerInitWin(
              acr_h2__h2clistateWithPeerMaxFrame(acked, acr_h2__h2settingsvalsMaxFrame(sv)),
              acr_h2__h2settingsvalsInitWin(sv)
            ),
            acr_h2__h2settingsvalsHdrTbl(sv)
          ),
          acr_h2__h2settingsvalsMaxStreams(sv)
        ),
        true
      ));
    }
  }
}

/** Fail streams above last-sid on GOAWAY, cancelling their outbound uploads in the writer. */
// local
/** @param {AcrH2__H2CliState} cs @param {readonly bigint[]} ks @param {bigint} lastSid @param {AcrH2__H2Result} res @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__failStreamsAfterGoaway(cs, ks, lastSid, res) {
  if ((ks === null)) {
    return cs;
  } else {
    const sid = head(ks);
    if ((sid > lastSid)) {
      const st = acr_h2__h2clistateStreams(cs).get(sid);
      send(acr_h2__h2clistateWriter(cs), AcrH2__H2WCancelStream(sid));
      send(acr_h2__h2clistreamReplyTo(st), AcrH2__H2StreamDone(self(), sid, res));
      return acr_h2__failStreamsAfterGoaway(acr_h2__h2clistateWithStreams(cs, mapDel(acr_h2__h2clistateStreams(cs), sid)), tail(ks), lastSid, res);
    } else {
      return acr_h2__failStreamsAfterGoaway(cs, tail(ks), lastSid, res);
    }
  }
}

/** Handle a GOAWAY frame: unprocessed streams and every queued request fail; no new streams open. */
// local
/** @param {AcrH2__H2CliState} cs @param {string} payload @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliOnGoaway(cs, payload) {
  const lsid = acr_h2__readU31Be(payload, 0n);
  const ecode = acr_h2__readU32Be(payload, 4n);
  const dbg = ((al_len(payload) > 8n) ? al_sub(payload, 8n, al_len(payload)) : "");
  const res = AcrH2__H2GoAwayErr(lsid, ecode, dbg);
  const cs1 = acr_h2__failStreamsAfterGoaway(cs, mapKeys(acr_h2__h2clistateStreams(cs)), lsid, res);
  acr_h2__failCliQueue(acr_h2__h2clistateQueue(cs1), self(), res);
  return acr_h2__h2clistateWithGoawayRecvd(acr_h2__h2clistateWithQueue(cs1, null), true);
}

/**
 * Handle a PING frame: answer pings under bounded control credit and resolve the matching waiter of
 * a PING ACK.
 */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} flags @param {string} payload @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliOnPing(cs, flags, payload) {
  const pings = acr_h2__h2clistatePings(cs);
  if (((flags & 1n) === 0n)) {
    return acr_h2__cliSendCtl(cs, acr_h2__acrH2FramePing(payload, true));
  } else if ((!pings.has(payload))) {
    return cs;
  } else {
    const w = pings.get(payload);
    const rt = acr_h2__h2pingwaitReplyTo(w);
    if ((!(rt === null))) {
      send(rt, AcrH2__H2PingAns(self(), acr_h2__h2pingwaitToken(w), payload));
    }
    return acr_h2__h2clistateWithPings(cs, mapDel(pings, payload));
  }
}

/** Dispatch one validated incoming frame on a client connection; nil ends the connection. */
// local
/** @param {AcrH2__H2CliState} cs @param {AcrH2__H2Frame} frame @caps !actors @returns {(AcrH2__H2CliState | null)} */
function acr_h2__cliOnFrame(cs, frame) {
  const ftype = acr_h2__h2frameFtype(frame);
  const flags = acr_h2__h2frameFlags(frame);
  const sid = acr_h2__h2frameStreamId(frame);
  const payload = acr_h2__h2framePayload(frame);
  const writer = acr_h2__h2clistateWriter(cs);
  if ((acr_h2__h2clistateContSid(cs) > 0n)) {
    return acr_h2__cliOnContinuation(cs, frame);
  } else if (((!al_truthy(acr_h2__h2clistateGotSettings(cs))) &&
    (!((ftype === 4n) && ((flags & 1n) === 0n))))) {
    return acr_h2__cliFatal(cs, 1n, "first server frame must be SETTINGS");
  } else if ((ftype === 9n)) {
    return acr_h2__cliFatal(cs, 1n, "unexpected CONTINUATION frame");
  } else if ((ftype === 4n)) {
    if ((!((flags & 1n) === 0n))) {
      return cs;
    } else {
      return acr_h2__cliOnSettings(cs, payload);
    }
  } else if ((ftype === 6n)) {
    return acr_h2__cliOnPing(cs, flags, payload);
  } else if ((ftype === 8n)) {
    if (((!(sid === 0n)) && al_truthy(acr_h2__cliIdleP(cs, sid)))) {
      return acr_h2__cliFatal(cs, 1n, "WINDOW_UPDATE on idle stream");
    } else {
      send(writer, AcrH2__H2WWindowUpdate(sid, acr_h2__readU31Be(payload, 0n)));
      return cs;
    }
  } else if ((ftype === 3n)) {
    if (al_truthy(acr_h2__cliIdleP(cs, sid))) {
      return acr_h2__cliFatal(cs, 1n, "RST_STREAM on idle stream");
    } else if (acr_h2__h2clistateStreams(cs).has(sid)) {
      send(writer, AcrH2__H2WCancelStream(sid));
      return acr_h2__cliStreamDone(cs, sid, AcrH2__H2StreamReset(sid, acr_h2__readU32Be(payload, 0n)));
    } else {
      return cs;
    }
  } else if ((ftype === 7n)) {
    return acr_h2__cliOnGoaway(cs, payload);
  } else if ((ftype === 5n)) {
    return acr_h2__cliFatal(cs, 1n, "PUSH_PROMISE received with ENABLE_PUSH=0");
  } else if ((ftype === 1n)) {
    if (al_truthy(acr_h2__cliIdleP(cs, sid))) {
      return acr_h2__cliFatal(cs, 1n, "HEADERS on idle stream");
    } else {
      const frag = acr_h2__stripHeadersEnvelope(flags, payload);
      const es = al_bool((!((flags & 1n) === 0n)));
      const eh = al_bool((!((flags & 4n) === 0n)));
      if ((!al_truthy(eh))) {
        return acr_h2__h2clistateWithContEs(
          acr_h2__h2clistateWithContChunks(acr_h2__h2clistateWithContSid(cs, sid), [frag]),
          es
        );
      } else {
        return acr_h2__cliFinishHeaders(cs, sid, frag, es);
      }
    }
  } else if ((ftype === 0n)) {
    return acr_h2__cliOnData(cs, frame);
  } else {
    return cs;
  }
}

/** Queue a new request with the next stream ID (sent as soon as a concurrency slot is free). */
// local
/** @param {AcrH2__H2CliState} cs @param {Pid<AcrH2__H2ClientReply>} replyTo @param {string} method @param {string} path @param {ReadonlyMap<string, string>} headers @param {string} body @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliOnReq(cs, replyTo, method, path, headers, body) {
  const sid = acr_h2__h2clistateNextSid(cs);
  const cself = self();
  if ((al_truthy(acr_h2__h2clistateGoawayRecvd(cs)) ||
    (sid > 2147483647n) ||
    (al_len(acr_h2__h2clistateQueue(cs)) >= 4096n))) {
    send(replyTo, AcrH2__H2StreamStarted(cself, -1n));
    return cs;
  } else {
    send(replyTo, AcrH2__H2StreamStarted(cself, sid));
    return acr_h2__cliDispatch(acr_h2__h2clistateWithNextSid(
      acr_h2__h2clistateWithQueue(
        cs,
        append(
          acr_h2__h2clistateQueue(cs),
          [acr_h2__makeH2cliqueued(sid, replyTo, method, path, headers, body)]
        )
      ),
      al_wrap((sid + 2n))
    ));
  }
}

/** Return t when q holds a queued request for sid. */
// local
/** @param {readonly AcrH2__H2CliQueued[]} q @param {bigint} sid @returns {boolean} */
function acr_h2__cliQueueHas(q, sid) {
  if ((q === null)) {
    return null;
  } else if ((acr_h2__h2cliqueuedSid(head(q)) === sid)) {
    return true;
  } else {
    return acr_h2__cliQueueHas(tail(q), sid);
  }
}

/** Remove the queued request for sid from q. */
// local
/** @param {readonly AcrH2__H2CliQueued[]} q @param {bigint} sid @param {readonly AcrH2__H2CliQueued[]} acc @returns {readonly AcrH2__H2CliQueued[]} */
function acr_h2__cliQueueRemove(q, sid, acc) {
  if ((q === null)) {
    return reverse(acc);
  } else if ((acr_h2__h2cliqueuedSid(head(q)) === sid)) {
    return acr_h2__cliQueueRemove(tail(q), sid, acc);
  } else {
    return acr_h2__cliQueueRemove(tail(q), sid, cons(head(q), acc));
  }
}

/** Cancel stream sid locally: RST_STREAM an open stream, or drop a queued (never sent) request. */
// local
/** @param {AcrH2__H2CliState} cs @param {bigint} sid @param {bigint} errCode @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliCancelStream(cs, sid, errCode) {
  if (acr_h2__h2clistateStreams(cs).has(sid)) {
    send(acr_h2__h2clistateWriter(cs), AcrH2__H2WCancelAndReset(sid, errCode));
    return acr_h2__cliDispatch(acr_h2__h2clistateWithStreams(cs, mapDel(acr_h2__h2clistateStreams(cs), sid)));
  } else {
    return acr_h2__h2clistateWithQueue(cs, acr_h2__cliQueueRemove(acr_h2__h2clistateQueue(cs), sid, null));
  }
}

/**
 * Register a PING waiter; a payload already outstanding (live or stale) or more than 64
 * outstanding pings are refused so ACKs always correlate with exactly one waiter.
 */
// local
/** @param {AcrH2__H2CliState} cs @param {Pid<AcrH2__H2ClientReply>} replyTo @param {string} opaque8 @caps !actors @returns {AcrH2__H2CliState} */
function acr_h2__cliOnPingReq(cs, replyTo, opaque8) {
  const pings = acr_h2__h2clistatePings(cs);
  const cself = self();
  const tok = acr_h2__h2clistatePingSeq(cs);
  if ((pings.has(opaque8) || (al_len(pings) >= 64n))) {
    send(replyTo, AcrH2__H2PingStarted(cself, -1n));
    return cs;
  } else {
    send(acr_h2__h2clistateWriter(cs), AcrH2__H2WSendRaw(acr_h2__acrH2FramePing(opaque8, null)));
    send(replyTo, AcrH2__H2PingStarted(cself, tok));
    return acr_h2__h2clistateWithPingSeq(
      acr_h2__h2clistateWithPings(cs, mapPut(pings, opaque8, acr_h2__makeH2pingwait(tok, replyTo))),
      al_wrap((tok + 1n))
    );
  }
}

/** Mark the waiter holding token as stale so its late ACK is absorbed without answering anyone. */
// local
/** @param {ReadonlyMap<string, AcrH2__H2PingWait>} pings @param {readonly string[]} ks @param {bigint} tok @returns {ReadonlyMap<string, AcrH2__H2PingWait>} */
function acr_h2__cliPingCancelLoop(pings, ks, tok) {
  if ((ks === null)) {
    return pings;
  } else {
    const w = pings.get(head(ks));
    if ((acr_h2__h2pingwaitToken(w) === tok)) {
      return mapPut(pings, head(ks), acr_h2__makeH2pingwait(tok, null));
    } else {
      return acr_h2__cliPingCancelLoop(pings, tail(ks), tok);
    }
  }
}

/** Client connection coordinator loop: multiplexes streams, flow control, PING, RST_STREAM, and GOAWAY. */
// local
/** @param {AcrH2__H2CliState} cs @caps !actors @returns {string} */
function acr_h2__h2CliCoordLoop(cs) {
  const cself = self();
  const writer = acr_h2__h2clistateWriter(cs);
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliReq")) {
    const replyTo = __xar_msg.replyTo;
    const method = __xar_msg.method;
    const path = __xar_msg.path;
    const headers = __xar_msg.headers;
    const body = __xar_msg.body;
    return acr_h2__h2CliCoordLoop(acr_h2__cliOnReq(cs, replyTo, method, path, headers, body));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliPing")) {
    const replyTo = __xar_msg.replyTo;
    const opaque8 = __xar_msg.opaque8;
    return acr_h2__h2CliCoordLoop(acr_h2__cliOnPingReq(cs, replyTo, opaque8));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliPingCancel")) {
    const tok = __xar_msg.token;
    const pings = acr_h2__h2clistatePings(cs);
    return acr_h2__h2CliCoordLoop(acr_h2__h2clistateWithPings(cs, acr_h2__cliPingCancelLoop(pings, mapKeys(pings), tok)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliReset")) {
    const replyTo = __xar_msg.replyTo;
    const sid = __xar_msg.sid;
    const errCode = __xar_msg.errCode;
    const known = (
      acr_h2__h2clistateStreams(cs).has(sid)
        ? true
        : acr_h2__cliQueueHas(acr_h2__h2clistateQueue(cs), sid)
    );
    send(replyTo, AcrH2__H2ResetAns(cself, known));
    return acr_h2__h2CliCoordLoop(acr_h2__cliCancelStream(cs, sid, errCode));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliCancel")) {
    const sid = __xar_msg.sid;
    return acr_h2__h2CliCoordLoop(acr_h2__cliCancelStream(cs, sid, 8n));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliWriterEv")) {
    const sid = __xar_msg.sid;
    const kind = __xar_msg.kind;
    if (((kind === 1n) && acr_h2__h2clistateStreams(cs).has(sid))) {
      return acr_h2__h2CliCoordLoop(acr_h2__cliStreamDone(cs, sid, AcrH2__H2StreamReset(sid, 3n)));
    } else {
      return acr_h2__h2CliCoordLoop(cs);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliCtlAck")) {
    return acr_h2__h2CliCoordLoop(acr_h2__h2clistateWithCtlPending(
      cs,
      acr_h2__fxMax(0n, al_wrap((acr_h2__h2clistateCtlPending(cs) - 1n)))
    ));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliClose")) {
    const replyTo = __xar_msg.replyTo;
    monitor(writer);
    send(writer, AcrH2__H2WGoAwayAndClose(0n, 0n, "client close", null));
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
    acr_h2__cliWakeReader(cs);
    acr_h2__cliFailEverything(cs, AcrH2__H2Err("client closed"));
    send(replyTo, AcrH2__H2CloseAns(cself, true));
    return sym("closed");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliInEof")) {
    send(writer, AcrH2__H2WStop(null));
    acr_h2__cliWakeReader(cs);
    acr_h2__cliFailEverything(cs, AcrH2__H2Err("connection closed"));
    return sym("eof");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliInErr")) {
    const code = __xar_msg.code;
    const detail = __xar_msg.detail;
    send(writer, AcrH2__H2WGoAwayAndClose(0n, code, detail, null));
    acr_h2__cliWakeReader(cs);
    acr_h2__cliFailEverything(cs, AcrH2__H2Err(detail));
    return sym("proto-err");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrH2__H2CliInFrame")) {
    const frame = __xar_msg.frame;
    const r = acr_h2__cliOnFrame(cs, frame);
    if ((r === null)) {
      return sym("closed");
    } else {
      return acr_h2__h2CliCoordLoop(acr_h2__cliGrantCredit(r));
    }
  }
  return null;
}

/**
 * Establish an HTTP/2 client connection over a transport with an explicit response body bound;
 * the coordinator owns its writer (to receive stream lifecycle events) and reader.
 */
/** @param {AcrH2__H2Transport} tr @param {string} authority @param {string} scheme @param {bigint} maxBody @caps (!io !actors) @returns {(AcrH2__H2Client | null)} */
function acr_h2__acrH2ConnectTransportOpts(tr, authority, scheme, maxBody) {
  const initWire = (acr_h2__acrH2Preface() + acr_h2__acrH2FrameSettings([cons(2n, 0n), cons(4n, 65535n), cons(5n, 16384n), cons(6n, acr_h2__acrH2MaxHeaderList())]));
  const ok = acr_h2__transportWriteAll(tr, initWire, 10000n);
  if ((!al_truthy(ok))) {
    acr_h2__transportClose(tr);
    return null;
  } else {
    const coord = spawn(
      (() => {
        const cself = self();
        const writer = spawn(
          (() => {
            return acr_h2__h2WriterLoop(acr_h2__makeH2wstate(
              tr,
              acr_h2__acrH2HpackNew(4096n),
              65535n,
              65535n,
              16384n,
              new Map(),
              null,
              null,
              null,
              cself
            ));
          }),
          null
        );
        const reader = spawn(
          (() => {
            acr_h2__transportWatch(tr);
            return acr_h2__h2CliReaderLoop(tr, "", 16384n, cself, acr_h2__acrH2ReaderWindow());
          }),
          null
        );
        return acr_h2__h2CliCoordLoop(acr_h2__makeH2clistate(
          writer,
          reader,
          authority,
          scheme,
          1n,
          0n,
          acr_h2__acrH2HpackNew(4096n),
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
    return acr_h2__makeH2client(coord, authority, scheme);
  }
}

/** Establish an HTTP/2 client connection over an existing pluggable H2Transport (h2c or TLS ALPN h2). */
/** @param {AcrH2__H2Transport} tr @param {string} authority @param {string} scheme @caps (!io !actors) @returns {(AcrH2__H2Client | null)} */
function acr_h2__acrH2ConnectTransport(tr, authority, scheme) {
  return acr_h2__acrH2ConnectTransportOpts(tr, authority, scheme, acr_h2__acrH2DefaultMaxBody());
}

/** Connect a cleartext HTTP/2 (h2c) client to host:port with an explicit response body bound. */
/** @param {string} host @param {bigint} port @param {bigint} maxBody @caps (!io !actors) @returns {(AcrH2__H2Client | null)} */
function acr_h2__acrH2ConnectOpts(host, port, maxBody) {
  const fd = net.acrTcpConnectOpt(host, port, 10000n);
  if ((fd === null)) {
    return null;
  } else {
    return acr_h2__acrH2ConnectTransportOpts(acr_h2__acrH2TcpTransport(fd), (host + ":" + String(port)), "http", maxBody);
  }
}

/** Connect a cleartext HTTP/2 (h2c) client to host:port over ACR non-blocking TCP. */
/** @param {string} host @param {bigint} port @caps (!io !actors) @returns {(AcrH2__H2Client | null)} */
function acr_h2__acrH2Connect(host, port) {
  return acr_h2__acrH2ConnectOpts(host, port, acr_h2__acrH2DefaultMaxBody());
}

/** Start an asynchronous HTTP/2 request on client, returning an H2StreamHandle immediately. */
/** @param {AcrH2__H2Client} client @param {string} method @param {string} path @param {ReadonlyMap<string, string>} headers @param {string} body @caps !actors @returns {AcrH2__H2StreamHandle} */
function acr_h2__acrH2RequestAsync(client, method, path, headers, body) {
  const me = self();
  const coord = acr_h2__h2clientCoord(client);
  send(coord, AcrH2__H2CliReq(me, method, path, headers, body));
  const sid = (() => {
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      return -1n;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2StreamStarted")) {
        const from = __xar_m.from;
        const s = __xar_m.sid;
        if (al_equal(from, coord)) {
          return s;
        }
      }
      return null;
    }
  })();
  return acr_h2__makeH2streamhandle(sid, coord);
}

/** Wait up to timeout-ms for an asynchronous HTTP/2 stream handle to complete (the handle stays usable). */
/** @param {AcrH2__H2StreamHandle} handle @param {bigint} timeoutMs @caps !actors @returns {AcrH2__H2Result} */
function acr_h2__acrH2Await(handle, timeoutMs) {
  const sid = acr_h2__h2streamhandleStreamId(handle);
  const coord = acr_h2__h2streamhandleCoord(handle);
  if ((sid < 0n)) {
    return AcrH2__H2Err("stream failed to start");
  } else {
    const __xar_msg = recvTimeout(timeoutMs); // recv-match
    if (__xar_msg === null) {
      return AcrH2__H2Err("request timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2StreamDone")) {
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
/** @param {AcrH2__H2Client} client @param {string} method @param {string} path @param {ReadonlyMap<string, string>} headers @param {string} body @param {bigint} timeoutMs @caps !actors @returns {AcrH2__H2Result} */
function acr_h2__acrH2RequestTimeout(client, method, path, headers, body, timeoutMs) {
  const h = acr_h2__acrH2RequestAsync(client, method, path, headers, body);
  const r = acr_h2__acrH2Await(h, timeoutMs);
  const __xar_m = r;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2Err")) {
    const d = __xar_m.detail;
    if ((al_equal(d, "request timeout") && (acr_h2__h2streamhandleStreamId(h) >= 0n))) {
      send(acr_h2__h2streamhandleCoord(h), AcrH2__H2CliCancel(acr_h2__h2streamhandleStreamId(h)));
    }
    return r;
  }
  return r;
}

/** Perform a synchronous HTTP/2 request on client (30 s deadline) and return its H2Result. */
/** @param {AcrH2__H2Client} client @param {string} method @param {string} path @param {ReadonlyMap<string, string>} headers @param {string} body @caps !actors @returns {AcrH2__H2Result} */
function acr_h2__acrH2Request(client, method, path, headers, body) {
  return acr_h2__acrH2RequestTimeout(client, method, path, headers, body, 30000n);
}

/**
 * Cancel an active or queued client stream (RST_STREAM err-code, e.g. 8 for CANCEL, when open);
 * returns nil for unknown or already finished streams.
 */
/** @param {AcrH2__H2Client} client @param {bigint} streamId @param {bigint} errCode @caps !actors @returns {boolean} */
function acr_h2__acrH2ResetStream(client, streamId, errCode) {
  const me = self();
  const coord = acr_h2__h2clientCoord(client);
  send(coord, AcrH2__H2CliReset(me, streamId, errCode));
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2ResetAns")) {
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
/** @param {AcrH2__H2Client} client @param {string} opaque8 @param {bigint} timeoutMs @caps !actors @returns {(string | null)} */
function acr_h2__acrH2Ping(client, opaque8, timeoutMs) {
  if ((!(al_len(opaque8) === 8n))) {
    return null;
  } else {
    const me = self();
    const coord = acr_h2__h2clientCoord(client);
    send(coord, AcrH2__H2CliPing(me, opaque8));
    const tok = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return -1n;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2PingStarted")) {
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
        send(coord, AcrH2__H2CliPingCancel(tok));
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2PingAns")) {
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
/** @param {AcrH2__H2Client} client @caps !actors @returns {boolean} */
function acr_h2__acrH2Close(client) {
  const me = self();
  const coord = acr_h2__h2clientCoord(client);
  monitor(coord);
  send(coord, AcrH2__H2CliClose(me));
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrH2__H2CloseAns")) {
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

