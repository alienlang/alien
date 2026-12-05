// [Alien pure view (js) | 151 fns, 21 structs | 73 effectful]
// effects: spawn=9
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

// module acr_ws

// export: wsconn, wsmessage, wsserver, wsopts, make-wsopts, wsopts-max-frame-bytes, wsopts-read-timeout-ms, wsopts-write-timeout-ms, wsopts-accept-poll-ms, wsmessage-kind, wsmessage-data, wsmessage-code, wsconn-path, wsconn-headers, wsconn-is-client, wsconn-max-frame-bytes, acr-ws-sha1, acr-ws-base64-encode, acr-ws-accept-key, acr-ws-rand-bytes, acr-ws-default-opts, acr-ws-upgrade, acr-ws-serve-opts, acr-ws-serve, acr-ws-port, acr-ws-stop, acr-ws-connect-opts, acr-ws-connect, acr-ws-send-text, acr-ws-send-binary, acr-ws-send-fragment, acr-ws-ping, acr-ws-recv, acr-ws-recv-timeout, acr-ws-close, acr-wss-serve, acr-wss-serve-opts, acr-wss-connect-pinned, acr-wss-connect-ca

// import acr_net as net

// import acr_supervisor as sup

// import acr_tls as tls

/**
 * Configuration options for WebSocket servers, upgrades, and clients.
 * max-frame-bytes caps both single frames and reassembled fragmented messages (default 4 MiB).
 */
class AcrWs__WsOpts {
  constructor(maxFrameBytes, readTimeoutMs, writeTimeoutMs, acceptPollMs) {
    this.maxFrameBytes = maxFrameBytes;
    this.readTimeoutMs = readTimeoutMs;
    this.writeTimeoutMs = writeTimeoutMs;
    this.acceptPollMs = acceptPollMs;
    Object.freeze(this);
  }
}

/**
 * Full-duplex-safe actor-native WebSocket connection handle.
 * Dedicated writer and reader actors serialize concurrent sends and buffered reads across green actors.
 */
class AcrWs__WsConn {
  constructor(fd, isClient, maxFrameBytes, timeoutMs, writer, reader, path, headers) {
    this.fd = fd;
    this.isClient = isClient;
    this.maxFrameBytes = maxFrameBytes;
    this.timeoutMs = timeoutMs;
    this.writer = writer;
    this.reader = reader;
    this.path = path;
    this.headers = headers;
    Object.freeze(this);
  }
}

/**
 * Decoded WebSocket message returned by acr-ws-recv / acr-ws-recv-timeout.
 * kind is one of 'text, 'binary, 'pong, 'close, or 'error; code is status code (0 for data/pong).
 */
class AcrWs__WsMessage {
  constructor(kind, data, code) {
    this.kind = kind;
    this.data = data;
    this.code = code;
    Object.freeze(this);
  }
}

/** Running supervised WebSocket server handle. */
class AcrWs__WsServer {
  constructor(lfd, port, sup, reaper) {
    this.lfd = lfd;
    this.port = port;
    this.sup = sup;
    this.reaper = reaper;
    Object.freeze(this);
  }
}

/** Control messages accepted by a lib/acr_supervisor.aln supervisor handle. */
/** @typedef {sup.Supctl} AcrWs__WsSupCmd */

/** Notices a supervisor sends back to a reply-to handle, for example (list 'sup-stopped supervisor). */
/** @typedef {sup.Supnotice} AcrWs__WsSupNotice */

/** Replies an actor owning a WsConn receives from the connection's dedicated writer and reader actors. */
/** @typedef {(AcrWs__WsWriterReply | AcrWs__WsReaderReply)} AcrWs__WsConnReply */

/** Messages sent to a connection's dedicated writer actor. */
/** @typedef {{ tag: "AcrWs__WsWriteFrame", replyTo: Pid<AcrWs__WsWriterReply>, opcode: bigint, fin: boolean, payload: string } | { tag: "AcrWs__WsWriteClose", replyTo: Pid<AcrWs__WsWriterReply>, code: bigint, reason: string, shutdownFd: boolean } | { tag: "AcrWs__WsWriterStop", replyTo: Pid<AcrWs__WsWriterReply> } | { tag: "AcrWs__WsWriteKeyUpdate" }} AcrWs__WsWriterCmd */
/** @param {Pid<AcrWs__WsWriterReply>} replyTo @param {bigint} opcode @param {boolean} fin @param {string} payload @returns {AcrWs__WsWriterCmd} */
function AcrWs__WsWriteFrame(replyTo, opcode, fin, payload) { return { tag: "AcrWs__WsWriteFrame", replyTo, opcode, fin, payload }; }
/** @param {Pid<AcrWs__WsWriterReply>} replyTo @param {bigint} code @param {string} reason @param {boolean} shutdownFd @returns {AcrWs__WsWriterCmd} */
function AcrWs__WsWriteClose(replyTo, code, reason, shutdownFd) { return { tag: "AcrWs__WsWriteClose", replyTo, code, reason, shutdownFd }; }
/** @param {Pid<AcrWs__WsWriterReply>} replyTo @returns {AcrWs__WsWriterCmd} */
function AcrWs__WsWriterStop(replyTo) { return { tag: "AcrWs__WsWriterStop", replyTo }; }
/** @returns {AcrWs__WsWriterCmd} */
function AcrWs__WsWriteKeyUpdate() { return { tag: "AcrWs__WsWriteKeyUpdate" }; }

/** Reply from writer actor confirming whether the frame/close completed, tagged with writer pid. */
/** @typedef {{ tag: "AcrWs__WsWriteAck", from: Pid<AcrWs__WsWriterCmd>, ok: boolean, alreadyClosed: boolean }} AcrWs__WsWriterReply */
/** @param {Pid<AcrWs__WsWriterCmd>} from @param {boolean} ok @param {boolean} alreadyClosed @returns {AcrWs__WsWriterReply} */
function AcrWs__WsWriteAck(from, ok, alreadyClosed) { return { tag: "AcrWs__WsWriteAck", from, ok, alreadyClosed }; }

/**
 * Messages sent to a connection's dedicated reader actor.
 * WsReaderPumpData / WsReaderPumpEof carry decrypted plaintext from a WSS connection's TLS pump.
 */
/** @typedef {{ tag: "AcrWs__WsReadMsg", replyTo: Pid<AcrWs__WsReaderReply>, timeoutMs: bigint } | { tag: "AcrWs__WsReaderDrainClose", replyTo: Pid<AcrWs__WsReaderReply>, timeoutMs: bigint } | { tag: "AcrWs__WsReaderStop", replyTo: Pid<AcrWs__WsReaderReply> } | { tag: "AcrWs__WsReaderPumpData", chunk: string } | { tag: "AcrWs__WsReaderPumpEof" }} AcrWs__WsReaderCmd */
/** @param {Pid<AcrWs__WsReaderReply>} replyTo @param {bigint} timeoutMs @returns {AcrWs__WsReaderCmd} */
function AcrWs__WsReadMsg(replyTo, timeoutMs) { return { tag: "AcrWs__WsReadMsg", replyTo, timeoutMs }; }
/** @param {Pid<AcrWs__WsReaderReply>} replyTo @param {bigint} timeoutMs @returns {AcrWs__WsReaderCmd} */
function AcrWs__WsReaderDrainClose(replyTo, timeoutMs) { return { tag: "AcrWs__WsReaderDrainClose", replyTo, timeoutMs }; }
/** @param {Pid<AcrWs__WsReaderReply>} replyTo @returns {AcrWs__WsReaderCmd} */
function AcrWs__WsReaderStop(replyTo) { return { tag: "AcrWs__WsReaderStop", replyTo }; }
/** @param {string} chunk @returns {AcrWs__WsReaderCmd} */
function AcrWs__WsReaderPumpData(chunk) { return { tag: "AcrWs__WsReaderPumpData", chunk }; }
/** @returns {AcrWs__WsReaderCmd} */
function AcrWs__WsReaderPumpEof() { return { tag: "AcrWs__WsReaderPumpEof" }; }

/**
 * Reply from reader actor carrying decoded message or nil on timeout/EOF, tagged with reader pid.
 * Callers drain stale answers and kill a reader that misses its deadline, so tags never go stale.
 */
/** @typedef {{ tag: "AcrWs__WsReadAns", from: Pid<AcrWs__WsReaderCmd>, msg: (AcrWs__WsMessage | null) }} AcrWs__WsReaderReply */
/** @param {Pid<AcrWs__WsReaderCmd>} from @param {(AcrWs__WsMessage | null)} msg @returns {AcrWs__WsReaderReply} */
function AcrWs__WsReadAns(from, msg) { return { tag: "AcrWs__WsReadAns", from, msg }; }

/** Internal messages handled by the WebSocket server connection reaper actor. */
/** @typedef {{ tag: "AcrWs__WsReaperAccept", cfd: bigint } | { tag: "AcrWs__WsReaperTrack", cpid: Pid<AcrWs__WsConnReply>, writer: Pid<AcrWs__WsWriterCmd>, reader: Pid<AcrWs__WsReaderCmd> } | { tag: "AcrWs__WsReaperClosed", cpid: Pid<AcrWs__WsConnReply> } | { tag: "AcrWs__WsReaperStop", replyTo: Pid<AcrWs__WsReaperReply> }} AcrWs__WsReaperMsg */
/** @param {bigint} cfd @returns {AcrWs__WsReaperMsg} */
function AcrWs__WsReaperAccept(cfd) { return { tag: "AcrWs__WsReaperAccept", cfd }; }
/** @param {Pid<AcrWs__WsConnReply>} cpid @param {Pid<AcrWs__WsWriterCmd>} writer @param {Pid<AcrWs__WsReaderCmd>} reader @returns {AcrWs__WsReaperMsg} */
function AcrWs__WsReaperTrack(cpid, writer, reader) { return { tag: "AcrWs__WsReaperTrack", cpid, writer, reader }; }
/** @param {Pid<AcrWs__WsConnReply>} cpid @returns {AcrWs__WsReaperMsg} */
function AcrWs__WsReaperClosed(cpid) { return { tag: "AcrWs__WsReaperClosed", cpid }; }
/** @param {Pid<AcrWs__WsReaperReply>} replyTo @returns {AcrWs__WsReaperMsg} */
function AcrWs__WsReaperStop(replyTo) { return { tag: "AcrWs__WsReaperStop", replyTo }; }

/** Reply from the reaper actor confirming shutdown, tagged with the reaper pid. */
/** @typedef {{ tag: "AcrWs__WsReaperStopped", from: Pid<AcrWs__WsReaperMsg> }} AcrWs__WsReaperReply */
/** @param {Pid<AcrWs__WsReaperMsg>} from @returns {AcrWs__WsReaperReply} */
function AcrWs__WsReaperStopped(from) { return { tag: "AcrWs__WsReaperStopped", from }; }

/** Tracked resource record for one active server connection actor. */
class AcrWs__WsConnTrack {
  constructor(cfd, writer, reader) {
    this.cfd = cfd;
    this.writer = writer;
    this.reader = reader;
    Object.freeze(this);
  }
}

/**
 * Actors the reaper killed and still owes a 'down notice, kept one map per protocol so every
 * tracked handle keeps its own invariant message type.
 */
class AcrWs__WsPendingDowns {
  constructor(conns, writers, readers) {
    this.conns = conns;
    this.writers = writers;
    this.readers = readers;
    Object.freeze(this);
  }
}

/** Result of reading one raw WebSocket frame from the buffered TCP stream. */
/** @typedef {{ tag: "AcrWs__WsFrameOk", fin: boolean, rsv: bigint, opcode: bigint, masked: boolean, payload: string, nextBuf: string } | { tag: "AcrWs__WsFrameProtoErr", code: bigint, detail: string, nextBuf: string } | { tag: "AcrWs__WsFrameTimeout" } | { tag: "AcrWs__WsFrameEof" }} AcrWs__WsFrameRes */
/** @param {boolean} fin @param {bigint} rsv @param {bigint} opcode @param {boolean} masked @param {string} payload @param {string} nextBuf @returns {AcrWs__WsFrameRes} */
function AcrWs__WsFrameOk(fin, rsv, opcode, masked, payload, nextBuf) { return { tag: "AcrWs__WsFrameOk", fin, rsv, opcode, masked, payload, nextBuf }; }
/** @param {bigint} code @param {string} detail @param {string} nextBuf @returns {AcrWs__WsFrameRes} */
function AcrWs__WsFrameProtoErr(code, detail, nextBuf) { return { tag: "AcrWs__WsFrameProtoErr", code, detail, nextBuf }; }
/** @returns {AcrWs__WsFrameRes} */
function AcrWs__WsFrameTimeout() { return { tag: "AcrWs__WsFrameTimeout" }; }
/** @returns {AcrWs__WsFrameRes} */
function AcrWs__WsFrameEof() { return { tag: "AcrWs__WsFrameEof" }; }

/** Result of reading an HTTP Upgrade header block from a socket. */
/** @typedef {{ _tag: "AcrWs__WsHdrOk", block: string, rest: string } | { _tag: "AcrWs__WsHdrErr", tag: string, detail: string }} AcrWs__WsHdrReadRes */
/** @param {string} block @param {string} rest @returns {AcrWs__WsHdrReadRes} */
function AcrWs__WsHdrOk(block, rest) { return { _tag: "AcrWs__WsHdrOk", block, rest }; }
/** @param {string} tag @param {string} detail @returns {AcrWs__WsHdrReadRes} */
function AcrWs__WsHdrErr(tag, detail) { return { _tag: "AcrWs__WsHdrErr", tag, detail }; }

/** Result of reading exact byte count from buffered TCP stream. */
/** @typedef {{ tag: "AcrWs__WsExactOk", data: string, rest: string } | { tag: "AcrWs__WsExactTimeout" } | { tag: "AcrWs__WsExactErr" }} AcrWs__WsExactRes */
/** @param {string} data @param {string} rest @returns {AcrWs__WsExactRes} */
function AcrWs__WsExactOk(data, rest) { return { tag: "AcrWs__WsExactOk", data, rest }; }
/** @returns {AcrWs__WsExactRes} */
function AcrWs__WsExactTimeout() { return { tag: "AcrWs__WsExactTimeout" }; }
/** @returns {AcrWs__WsExactRes} */
function AcrWs__WsExactErr() { return { tag: "AcrWs__WsExactErr" }; }

/** Outcome of one ws-read-message-loop invocation: decoded message, leftover buf, and terminal flag. */
class AcrWs__WsReadStep {
  constructor(msg, nextBuf, terminal) {
    this.msg = msg;
    this.nextBuf = nextBuf;
    this.terminal = terminal;
    Object.freeze(this);
  }
}

/** Mask a fixnum to unsigned 32 bits. */
// local
/** @param {bigint} x @returns {bigint} */
function acr_ws__u32(x) {
  return (x & 4294967295n);
}

/** Add two 32-bit words modulo 2^32. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_ws__u32Plus(a, b) {
  return (al_wrap((a + b)) & 4294967295n);
}

/** Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums. */
// local
/** @param {bigint} v @param {bigint} n @returns {bigint} */
function acr_ws__u32Rotl(v, n) {
  const v32 = (v & 4294967295n);
  const rshift = al_wrap((32n - n));
  const loMask = al_wrap((al_wrap((1n << (rshift & 63n))) - 1n));
  return (al_wrap(((v32 & loMask) << (n & 63n))) | (v32 >> (rshift & 63n)));
}

/** Encode an unsigned 32-bit word as 4 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_ws__bytesU32Be(v) {
  return (bytesByte(((v >> 24n) & 255n)) + bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Encode an unsigned 16-bit word as 2 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_ws__bytesU16Be(v) {
  return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Read an unsigned 16-bit big-endian integer from s at byte offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_ws__u16BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
}

/** Read an unsigned 32-bit big-endian integer from s at byte offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_ws__u32BeAt(s, i) {
  return (al_wrap((acr_ws__u16BeAt(s, i) << 16n)) | acr_ws__u16BeAt(s, al_wrap((i + 2n))));
}

/** Build n zero bytes tail-recursively. */
// local
/** @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_ws__zeroBytesLoop(n, acc) {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 8n)) {
    return acr_ws__zeroBytesLoop(al_wrap((n - 8n)), cons(bytesU64(0n), acc));
  } else {
    return acr_ws__zeroBytesLoop(0n, cons(al_sub(bytesU64(0n), 0n, n), acc));
  }
}

/** Return a string of n zero bytes. */
// local
/** @param {bigint} n @returns {string} */
function acr_ws__zeroBytes(n) {
  return acr_ws__zeroBytesLoop(n, null);
}

/** Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length). */
// local
/** @param {string} msg @returns {string} */
function acr_ws__sha1Pad(msg) {
  const ml = al_len(msg);
  const mlBits = (ml * 8n);
  const rem = al_mod(al_wrap((ml + 1n)), 64n);
  const zerosNeeded = ((rem <= 56n) ? al_wrap((56n - rem)) : al_wrap((120n - rem)));
  const hiBits = al_int(al_div(mlBits, 4294967296n));
  const loBits = al_int(al_mod(mlBits, 4294967296n));
  return (msg + bytesByte(128n) + acr_ws__zeroBytes(zerosNeeded) + acr_ws__bytesU32Be(hiBits) + acr_ws__bytesU32Be(loBits));
}

/** Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec. */
// local
/** @param {string} msg @param {bigint} off @param {bigint} tIdx @param {bigint[]} w @returns {bigint[]} */
function acr_ws__sha1Schedule(msg, off, tIdx, w) {
  if ((tIdx >= 80n)) {
    return w;
  } else {
    const word = (
      (tIdx < 16n)
        ? acr_ws__u32BeAt(msg, al_wrap((off + al_wrap((tIdx * 4n)))))
        : acr_ws__u32Rotl(((al_vec_ref(w, al_wrap((tIdx - 3n))) ^ al_vec_ref(w, al_wrap((tIdx - 8n)))) ^ (al_vec_ref(w, al_wrap((tIdx - 14n))) ^ al_vec_ref(w, al_wrap((tIdx - 16n))))), 1n)
    );
    const w1 = i64VecSet(w, tIdx, word);
    return acr_ws__sha1Schedule(msg, off, al_wrap((tIdx + 1n)), w1);
  }
}

/** Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4). */
// local
/** @param {bigint[]} w @param {bigint} tIdx @param {bigint} a @param {bigint} b @param {bigint} c @param {bigint} d @param {bigint} e @param {bigint} h0 @param {bigint} h1 @param {bigint} h2 @param {bigint} h3 @param {bigint} h4 @returns {[bigint, bigint, bigint, bigint, bigint]} */
function acr_ws__sha1Rounds(w, tIdx, a, b, c, d, e, h0, h1, h2, h3, h4) {
  if ((tIdx >= 80n)) {
    return [
      acr_ws__u32Plus(h0, a),
      acr_ws__u32Plus(h1, b),
      acr_ws__u32Plus(h2, c),
      acr_ws__u32Plus(h3, d),
      acr_ws__u32Plus(h4, e)
    ];
  } else {
    const nb = (b ^ 4294967295n);
    const f = ((tIdx < 20n) ? ((b & c) | (nb & d)) : ((tIdx < 40n) ? ((b ^ c) ^ d) : ((tIdx < 60n) ? (((b & c) | (b & d)) | (c & d)) : ((b ^ c) ^ d))));
    const k = ((tIdx < 20n) ? 1518500249n : ((tIdx < 40n) ? 1859775393n : ((tIdx < 60n) ? 2400959708n : 3395469782n)));
    const temp = acr_ws__u32Plus(acr_ws__u32Plus(acr_ws__u32Plus(acr_ws__u32Rotl(a, 5n), f), acr_ws__u32Plus(e, k)), al_vec_ref(w, tIdx));
    return acr_ws__sha1Rounds(w, al_wrap((tIdx + 1n)), temp, a, acr_ws__u32Rotl(b, 30n), c, d, h0, h1, h2, h3, h4);
  }
}

/** Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest. */
// local
/** @param {string} padded @param {bigint} off @param {bigint} n @param {bigint} h0 @param {bigint} h1 @param {bigint} h2 @param {bigint} h3 @param {bigint} h4 @returns {string} */
function acr_ws__sha1Blocks(padded, off, n, h0, h1, h2, h3, h4) {
  if ((off >= n)) {
    return (acr_ws__bytesU32Be(h0) + acr_ws__bytesU32Be(h1) + acr_ws__bytesU32Be(h2) + acr_ws__bytesU32Be(h3) + acr_ws__bytesU32Be(h4));
  } else {
    const w = acr_ws__sha1Schedule(padded, off, 0n, new Array(al_idx(80n)).fill(0n));
    const nh = acr_ws__sha1Rounds(w, 0n, h0, h1, h2, h3, h4, h0, h1, h2, h3, h4);
    return acr_ws__sha1Blocks(padded, al_wrap((off + 64n)), n, al_at(nh, 0n), al_at(nh, 1n), al_at(nh, 2n), al_at(nh, 3n), al_at(nh, 4n));
  }
}

/** Compute the raw 20-byte SHA-1 digest of msg (RFC 3174). */
/** @param {string} msg @returns {string} */
function acr_ws__acrWsSha1(msg) {
  const padded = acr_ws__sha1Pad(msg);
  return acr_ws__sha1Blocks(padded, 0n, al_len(padded), 1732584193n, 4023233417n, 2562383102n, 271733878n, 3285377520n);
}

/** Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte. */
// local
/** @param {bigint} idx @returns {string} */
function acr_ws__b64CharByte(idx) {
  return bytesByte(((idx < 26n) ? al_wrap((65n + idx)) : ((idx < 52n) ? al_wrap((71n + idx)) : ((idx < 62n) ? al_wrap((idx - 4n)) : ((idx === 62n) ? 43n : 47n)))));
}

/** Encode 3-byte triplets from data[i..n) into reversed 4-char chunks. */
// local
/** @param {string} data @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_ws__b64EncLoop(data, i, n, acc) {
  const rem = al_wrap((n - i));
  if ((rem <= 0n)) {
    return bytesConcat(reverse(acc));
  } else if ((rem >= 3n)) {
    const b0 = al_at(data, i);
    const b1 = al_at(data, al_wrap((i + 1n)));
    const b2 = al_at(data, al_wrap((i + 2n)));
    const c0 = acr_ws__b64CharByte((b0 >> 2n));
    const c1 = acr_ws__b64CharByte((al_wrap(((b0 & 3n) << 4n)) | (b1 >> 4n)));
    const c2 = acr_ws__b64CharByte((al_wrap(((b1 & 15n) << 2n)) | (b2 >> 6n)));
    const c3 = acr_ws__b64CharByte((b2 & 63n));
    return acr_ws__b64EncLoop(data, al_wrap((i + 3n)), n, cons((c0 + c1 + c2 + c3), acc));
  } else if ((rem === 2n)) {
    const b0 = al_at(data, i);
    const b1 = al_at(data, al_wrap((i + 1n)));
    const c0 = acr_ws__b64CharByte((b0 >> 2n));
    const c1 = acr_ws__b64CharByte((al_wrap(((b0 & 3n) << 4n)) | (b1 >> 4n)));
    const c2 = acr_ws__b64CharByte(al_wrap(((b1 & 15n) << 2n)));
    return bytesConcat(reverse(cons((c0 + c1 + c2 + "="), acc)));
  } else {
    const b0 = al_at(data, i);
    const c0 = acr_ws__b64CharByte((b0 >> 2n));
    const c1 = acr_ws__b64CharByte(al_wrap(((b0 & 3n) << 4n)));
    return bytesConcat(reverse(cons((c0 + c1 + "=="), acc)));
  }
}

/** Encode raw byte string data using standard RFC 4648 Base64 with '=' padding. */
/** @param {string} data @returns {string} */
function acr_ws__acrWsBase64Encode(data) {
  return acr_ws__b64EncLoop(data, 0n, al_len(data), null);
}

/** Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)). */
/** @param {string} clientKey @returns {string} */
function acr_ws__acrWsAcceptKey(clientKey) {
  return acr_ws__acrWsBase64Encode(acr_ws__acrWsSha1((clientKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")));
}

/** Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /). */
// local
/** @param {bigint} c @returns {boolean} */
function acr_ws__b64DataCharP(c) {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    (
      (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || (al_bool((c === 43n)) || al_bool((c === 47n))))
    )
  );
}

/** Validate that s[i..end) contains only Base64 data characters. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_ws__b64CharsOkLoop(s, i, end) {
  if ((i >= end)) {
    return true;
  } else if (al_truthy(acr_ws__b64DataCharP(al_at(s, i)))) {
    return acr_ws__b64CharsOkLoop(s, al_wrap((i + 1n)), end);
  } else {
    return null;
  }
}

/** Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w). */
// local
/** @param {bigint} c @returns {boolean} */
function acr_ws__b64Pad4CharP(c) {
  return (
    al_bool((c === 65n)) ||
    (al_bool((c === 81n)) || (al_bool((c === 103n)) || al_bool((c === 119n))))
  );
}

/** Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]=="). */
// local
/** @param {string} key @returns {boolean} */
function acr_ws__wsValidClientKeyP(key) {
  return (
    (al_len(key) === 24n)
      ? (
        (al_at(key, 22n) === 61n)
          ? (
            (al_at(key, 23n) === 61n)
              ? (al_truthy(acr_ws__b64Pad4CharP(al_at(key, 21n))) ? acr_ws__b64CharsOkLoop(key, 0n, 21n) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Constant-time byte-string equality check for Sec-WebSocket-Accept verification. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {bigint} diff @returns {boolean} */
function acr_ws__bytesCtEqLoop(a, b, i, n, diff) {
  if ((i >= n)) {
    return al_bool((diff === 0n));
  } else {
    return acr_ws__bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time equality comparison for two byte strings. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_ws__bytesCtEq(a, b) {
  const na = al_len(a);
  const nb = al_len(b);
  if ((!(na === nb))) {
    return null;
  } else {
    return acr_ws__bytesCtEqLoop(a, b, 0n, na, 0n);
  }
}

/** Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error). */
// local
/** @caps !fs-ro @returns {string} */
function acr_ws__kernelRandomUuid() {
  const u = readFile("/proc/sys/kernel/random/uuid");
  if ((al_len(u) === 37n)) {
    return u;
  } else {
    throw new Error("acr_ws: could not read kernel CSPRNG UUID");
  }
}

/** Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs. */
// local
/** @param {bigint} rem @param {bigint} ctr @param {readonly string[]} acc @caps !fs-ro @returns {string} */
function acr_ws__randBytesLoop(rem, ctr, acc) {
  if ((rem <= 0n)) {
    return bytesConcat(reverse(acc));
  } else {
    const u0 = acr_ws__kernelRandomUuid();
    const u1 = ((rem > 16n) ? acr_ws__kernelRandomUuid() : "");
    const blk = sha256((u0 + ":" + u1 + ":" + al_str(ctr)));
    if ((rem <= 32n)) {
      return bytesConcat(reverse(cons(al_sub(blk, 0n, rem), acc)));
    } else {
      return acr_ws__randBytesLoop(al_wrap((rem - 32n)), al_wrap((ctr + 1n)), cons(blk, acc));
    }
  }
}

/** Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576). */
/** @param {bigint} n @caps !fs-ro @returns {string} */
function acr_ws__acrWsRandBytes(n) {
  if ((n <= 0n)) {
    return "";
  } else if ((n > 1048576n)) {
    throw new Error("acr_ws: acr-ws-rand-bytes n exceeds maximum");
  } else {
    return acr_ws__randBytesLoop(n, 0n, null);
  }
}

/** Return t if byte b is HTTP optional whitespace (SP or HTAB). */
// local
/** @param {bigint} b @returns {boolean} */
function acr_ws__owsByteP(b) {
  return (al_bool((b === 32n)) || al_bool((b === 9n)));
}

/** Advance index past leading HTTP optional whitespace. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function acr_ws__trimLeft(s, i, n) {
  if (((i >= n) || (!(al_truthy(acr_ws__owsByteP(al_at(s, i))))))) {
    return i;
  } else {
    return acr_ws__trimLeft(s, al_wrap((i + 1n)), n);
  }
}

/** Retreat index past trailing HTTP optional whitespace. */
// local
/** @param {string} s @param {bigint} lo @param {bigint} hi @returns {bigint} */
function acr_ws__trimRight(s, lo, hi) {
  if (((hi <= lo) || (!(al_truthy(acr_ws__owsByteP(al_at(s, al_wrap((hi - 1n))))))))) {
    return hi;
  } else {
    return acr_ws__trimRight(s, lo, al_wrap((hi - 1n)));
  }
}

/** Trim leading and trailing HTTP optional whitespace from s. */
// local
/** @param {string} s @returns {string} */
function acr_ws__trimOws(s) {
  const n = al_len(s);
  const lo = acr_ws__trimLeft(s, 0n, n);
  const hi = acr_ws__trimRight(s, lo, n);
  if (((lo === 0n) && (hi === n))) {
    return s;
  } else {
    return al_sub(s, lo, hi);
  }
}

/** Return t if byte b is an uppercase ASCII letter. */
// local
/** @param {bigint} b @returns {boolean} */
function acr_ws__asciiUpperP(b) {
  return (al_bool((b >= 65n)) && al_bool((b <= 90n)));
}

/** Convert ASCII uppercase letters in s[i..n) to lowercase. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {readonly string[]} acc @returns {string} */
function acr_ws__asciiLowerLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = al_at(s, i);
    return acr_ws__asciiLowerLoop(s, al_wrap((i + 1n)), n, cons(bytesByte((al_truthy(acr_ws__asciiUpperP(b)) ? al_wrap((b + 32n)) : b)), acc));
  }
}

/** Convert s to ASCII lowercase. */
// local
/** @param {string} s @returns {string} */
function acr_ws__asciiLower(s) {
  return acr_ws__asciiLowerLoop(s, 0n, al_len(s), null);
}

/** Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_ws__wireAtomLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const b = al_at(s, i);
    return (al_bool((b <= 32n)) || al_bool((b === 127n)));
  })())) {
    return null;
  } else {
    return acr_ws__wireAtomLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Validate that s is non-empty and contains no whitespace or control bytes. */
// local
/** @param {string} s @returns {boolean} */
function acr_ws__wireAtomP(s) {
  return ((al_len(s) > 0n) ? acr_ws__wireAtomLoop(s, 0n, al_len(s)) : null);
}

/** Check whether comma-separated token list val contains token needle-lc (case-insensitive). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @param {string} needleLc @returns {boolean} */
function acr_ws__hasTokenCiLoop(s, pos, n, needleLc) {
  if ((pos >= n)) {
    return null;
  } else {
    const comma = bytesFindByte(s, pos, 44n);
    const end = ((comma < 0n) ? n : comma);
    const tok = acr_ws__asciiLower(acr_ws__trimOws(al_sub(s, pos, end)));
    if (al_equal(tok, needleLc)) {
      return true;
    } else if ((comma < 0n)) {
      return null;
    } else {
      return acr_ws__hasTokenCiLoop(s, al_wrap((comma + 1n)), n, needleLc);
    }
  }
}

/** Return t if comma-separated header value val contains token needle-lc. */
// local
/** @param {string} val @param {string} needleLc @returns {boolean} */
function acr_ws__headerHasTokenCi(val, needleLc) {
  return acr_ws__hasTokenCiLoop(val, 0n, al_len(val), needleLc);
}

/** Return t if byte b is a control byte other than HTAB. */
// local
/** @param {bigint} b @returns {boolean} */
function acr_ws__ctlByteP(b) {
  return ((al_bool((b < 32n)) && al_bool((!(b === 9n)))) || al_bool((b === 127n)));
}

/** Return t if s[i..n) contains no control bytes other than HTAB. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_ws__noCtlLoop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(acr_ws__ctlByteP(al_at(s, i)))) {
    return null;
  } else {
    return acr_ws__noCtlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return t if every LF in s from pos onward is preceded by CR. */
// local
/** @param {string} s @param {bigint} pos @returns {boolean} */
function acr_ws__lfPairedLoop(s, pos) {
  const i = bytesFindByte(s, pos, 10n);
  if ((i < 0n)) {
    return true;
  } else if (((i === 0n) || (!(al_at(s, al_wrap((i - 1n))) === 13n)))) {
    return null;
  } else {
    return acr_ws__lfPairedLoop(s, al_wrap((i + 1n)));
  }
}

/** Return t if every CR in s[pos..n) is followed by LF. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} n @returns {boolean} */
function acr_ws__crPairedLoop(s, pos, n) {
  const i = bytesFindByte(s, pos, 13n);
  if ((i < 0n)) {
    return true;
  } else if (((al_wrap((i + 1n)) >= n) || (!(al_at(s, al_wrap((i + 1n))) === 10n)))) {
    return null;
  } else {
    return acr_ws__crPairedLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF. */
// local
/** @param {string} blk @returns {boolean} */
function acr_ws__headFramingOkP(blk) {
  return (
    (bytesFindByte(blk, 0n, 0n) < 0n)
      ? (al_truthy(acr_ws__crPairedLoop(blk, 0n, al_len(blk))) ? acr_ws__lfPairedLoop(blk, 0n) : null)
      : null
  );
}

/** Validate the field-name token directly in the source. No whitespace is allowed before the colon. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_ws__headerNameLoop(s, i, end) {
  if ((i === end)) {
    return true;
  } else {
    const b = al_at(s, i);
    return (
      al_truthy((
        ((b >= 48n) && (b <= 57n))
          ? true
          : al_or(
            acr_ws__asciiUpperP(b),
            () => (
              (al_bool((b >= 97n)) && al_bool((b <= 122n))) ||
              (
                al_bool((b === 33n)) ||
                (
                  (al_bool((b >= 35n)) && al_bool((b <= 39n))) ||
                  (
                    al_bool((b === 42n)) ||
                    (
                      al_bool((b === 43n)) ||
                      (
                        al_bool((b === 45n)) ||
                        (
                          al_bool((b === 46n)) ||
                          (
                            al_bool((b === 94n)) ||
                            (
                              al_bool((b === 95n)) ||
                              (al_bool((b === 96n)) || (al_bool((b === 124n)) || al_bool((b === 126n))))
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
      ))
        ? acr_ws__headerNameLoop(s, al_wrap((i + 1n)), end)
        : null
    );
  }
}

/**
 * Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
 * Reject obs-fold, invalid field names, and control bytes in values.
 */
// local
/** @param {string} raw @param {bigint} pos @param {bigint} n @param {ReadonlyMap<string, string>} acc @returns {(ReadonlyMap<string, string> | null)} */
function acr_ws__parseHeadersLoop(raw, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const crlf = stringFind(raw, "\r\n", pos);
    const eol = ((crlf >= 0n) ? crlf : n);
    const nextPos = ((crlf >= 0n) ? al_wrap((crlf + 2n)) : n);
    const colon = bytesFindByte(raw, pos, 58n);
    if (((colon <= pos) ||
      (colon >= eol) ||
      (!(al_truthy(acr_ws__headerNameLoop(raw, pos, colon)))) ||
      (!(al_truthy(acr_ws__noCtlLoop(raw, al_wrap((colon + 1n)), eol)))))) {
      return null;
    } else {
      const k = acr_ws__asciiLower(al_sub(raw, pos, colon));
      const v = acr_ws__trimOws(al_sub(raw, al_wrap((colon + 1n)), eol));
      const v1 = (acc.has(k) ? (acc.get(k) + ", " + v) : v);
      return acr_ws__parseHeadersLoop(raw, nextPos, n, mapPut(acc, k, v1));
    }
  }
}

/** Read HTTP headers until "\r\n\r\n" (bounded by max-bytes), returning WsHdrReadRes. */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} maxBytes @param {bigint} timeoutMs @param {bigint} scanFrom @caps !io @returns {AcrWs__WsHdrReadRes} */
function acr_ws__readHttpHdrBlock(fd, buf, maxBytes, timeoutMs, scanFrom) {
  const blen = al_len(buf);
  if ((blen === 0n)) {
    const want = ((maxBytes < 4096n) ? al_wrap((maxBytes + 4n)) : 4096n);
    const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
    if ((chunk === null)) {
      return AcrWs__WsHdrErr(sym("timeout"), "header read timeout");
    } else if ((al_len(chunk) === 0n)) {
      return AcrWs__WsHdrErr(sym("eof"), "unexpected eof");
    } else {
      return acr_ws__readHttpHdrBlock(fd, chunk, maxBytes, timeoutMs, 0n);
    }
  } else {
    const idx = stringFind(buf, "\r\n\r\n", scanFrom);
    if ((idx >= 0n)) {
      if ((idx > maxBytes)) {
        return AcrWs__WsHdrErr(sym("too-large"), "header too large");
      } else {
        const after = al_wrap((idx + 4n));
        return AcrWs__WsHdrOk(al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen)));
      }
    } else if ((blen >= al_wrap((maxBytes + 4n)))) {
      return AcrWs__WsHdrErr(sym("too-large"), "header too large");
    } else {
      const rem = al_wrap((al_wrap((maxBytes + 4n)) - blen));
      const want = ((rem < 4096n) ? rem : 4096n);
      const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
      if ((chunk === null)) {
        return AcrWs__WsHdrErr(sym("timeout"), "header read timeout");
      } else if ((al_len(chunk) === 0n)) {
        return AcrWs__WsHdrErr(sym("eof"), "unexpected eof in headers");
      } else {
        const nextBuf = (buf + chunk);
        const nextScan = ((blen > 3n) ? al_wrap((blen - 3n)) : 0n);
        return acr_ws__readHttpHdrBlock(fd, nextBuf, maxBytes, timeoutMs, nextScan);
      }
    }
  }
}

/** Read remaining bytes into reversed chunk list until at least want bytes have been gathered. */
// local
/** @param {bigint} fd @param {bigint} want @param {bigint} got @param {bigint} timeoutMs @param {readonly string[]} chunks @caps !io @returns {AcrWs__WsExactRes} */
function acr_ws__readExactMore(fd, want, got, timeoutMs, chunks) {
  if ((got >= want)) {
    const joined = bytesConcat(reverse(chunks));
    const jlen = al_len(joined);
    if ((jlen === want)) {
      return AcrWs__WsExactOk(joined, "");
    } else {
      return AcrWs__WsExactOk(al_sub(joined, 0n, want), al_sub(joined, want, jlen));
    }
  } else {
    const rem = al_wrap((want - got));
    const ask = ((rem < 4096n) ? 4096n : ((rem > 65536n) ? 65536n : rem));
    const chunk = net.acrTcpReadOpt(fd, ask, timeoutMs);
    if ((chunk === null)) {
      if ((got === 0n)) {
        return AcrWs__WsExactTimeout();
      } else {
        return AcrWs__WsExactErr();
      }
    } else if ((al_len(chunk) === 0n)) {
      return AcrWs__WsExactErr();
    } else {
      return acr_ws__readExactMore(fd, want, al_wrap((got + al_len(chunk))), timeoutMs, cons(chunk, chunks));
    }
  }
}

/** Read exact want bytes from buffered TCP stream (fd + buf), preserving excess bytes in rest. */
// local
/** @param {bigint} fd @param {string} buf @param {bigint} want @param {bigint} timeoutMs @caps !io @returns {AcrWs__WsExactRes} */
function acr_ws__readExactBuf(fd, buf, want, timeoutMs) {
  const blen = al_len(buf);
  if ((want <= 0n)) {
    return AcrWs__WsExactOk("", buf);
  } else if ((blen === want)) {
    return AcrWs__WsExactOk(buf, "");
  } else if ((blen > want)) {
    return AcrWs__WsExactOk(al_sub(buf, 0n, want), al_sub(buf, want, blen));
  } else if ((blen === 0n)) {
    return acr_ws__readExactMore(fd, want, 0n, timeoutMs, null);
  } else {
    return acr_ws__readExactMore(fd, want, blen, timeoutMs, [buf]);
  }
}

/** Write complete string data to fd within timeout-ms, returning t iff every byte was sent. */
// local
/** @param {bigint} fd @param {string} data @param {bigint} timeoutMs @caps !io @returns {boolean} */
function acr_ws__tcpWriteAll(fd, data, timeoutMs) {
  const nw = net.acrTcpWriteOpt(fd, data, timeoutMs);
  return (al_bool((!(nw === null))) && al_bool((nw === al_len(data))));
}

/** Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order. */
// local
/** @param {string} data @param {bigint} base @param {bigint} end @param {bigint} stop @param {bigint} maskU32 @param {readonly string[]} acc @returns {readonly string[]} */
function acr_ws__xorMaskTail(data, base, end, stop, maskU32, acc) {
  if ((end === stop)) {
    return acc;
  } else {
    const i = al_wrap((end - 1n));
    const k = ((maskU32 >> (al_wrap(((i & 3n) << 3n)) & 63n)) & 255n);
    return acr_ws__xorMaskTail(data, base, i, stop, maskU32, cons(bytesByte((al_at(data, al_wrap((base + i))) ^ k)), acc));
  }
}

/**
 * XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
 * without a reversal; returns the chunk list.
 */
// local
/** @param {string} data @param {bigint} base @param {bigint} end @param {bigint} maskU32 @param {readonly string[]} acc @returns {readonly string[]} */
function acr_ws__xorMaskWords(data, base, end, maskU32, acc) {
  if ((end === 0n)) {
    return acc;
  } else {
    const i = al_wrap((end - 8n));
    const lo = bytesU32((bytesU32At(data, al_wrap((base + i))) ^ maskU32));
    const hi = bytesU32((bytesU32At(data, al_wrap((base + al_wrap((i + 4n))))) ^ maskU32));
    return acr_ws__xorMaskWords(data, base, i, maskU32, cons(lo, cons(hi, acc)));
  }
}

/**
 * RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
 * list (masking is relative to the payload start, so base only selects where the payload lies).
 */
// local
/** @param {string} data @param {bigint} base @param {bigint} n @param {bigint} maskU32 @returns {readonly string[]} */
function acr_ws__wsXorMaskChunks(data, base, n, maskU32) {
  const aligned = (n & -8n);
  return acr_ws__xorMaskWords(data, base, aligned, maskU32, acr_ws__xorMaskTail(data, base, n, aligned, maskU32, null));
}

/** Unmask the payload directly from its enclosing buffer, with the key at mask-off. */
// local
/** @param {string} buf @param {bigint} base @param {bigint} n @param {bigint} maskOff @returns {string} */
function acr_ws__wsUnmask(buf, base, n, maskOff) {
  if ((n === 0n)) {
    return "";
  } else {
    return bytesConcat(acr_ws__wsXorMaskChunks(buf, base, n, bytesU32At(buf, maskOff)));
  }
}

/** Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit. */
// local
/** @param {bigint} plen @param {bigint} mbit @returns {string} */
function acr_ws__wsLenHdr(plen, mbit) {
  if ((plen <= 125n)) {
    return bytesByte((mbit | plen));
  } else if ((plen <= 65535n)) {
    return (bytesByte((mbit | 126n)) + acr_ws__bytesU16Be(plen));
  } else {
    return (bytesByte((mbit | 127n)) + acr_ws__bytesU32Be((plen >> 32n)) + acr_ws__bytesU32Be((plen & 4294967295n)));
  }
}

/**
 * Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
 * assembled in one concatenation of the header and the masked payload chunks.
 */
// local
/** @param {bigint} opcode @param {boolean} fin @param {boolean} maskedP @param {string} mask4 @param {string} payload @returns {string} */
function acr_ws__encodeWsFrame(opcode, fin, maskedP, mask4, payload) {
  const b0 = ((al_truthy(fin) ? 128n : 0n) | (opcode & 15n));
  const plen = al_len(payload);
  if (al_truthy(maskedP)) {
    return bytesConcat(
      cons(
        bytesByte(b0),
        cons(
          acr_ws__wsLenHdr(plen, 128n),
          cons(mask4, acr_ws__wsXorMaskChunks(payload, 0n, plen, bytesU32At(mask4, 0n)))
        )
      )
    );
  } else {
    return (bytesByte(b0) + acr_ws__wsLenHdr(plen, 0n) + payload);
  }
}

/** Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF). */
// local
/** @param {bigint} b @returns {boolean} */
function acr_ws__utf8ContP(b) {
  return (al_bool((b >= 128n)) && al_bool((b <= 191n)));
}

/** Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function acr_ws__wsValidUtf8Loop(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if (((al_wrap((n - i)) >= 4n) && ((bytesU32At(s, i) & 2155905152n) === 0n))) {
    return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
  } else {
    const b0 = al_at(s, i);
    if ((b0 <= 127n)) {
      return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 1n)), n);
    } else if (((b0 >= 194n) && (b0 <= 223n))) {
      if (((al_wrap((i + 1n)) < n) && al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 1n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 2n)), n);
      } else {
        return null;
      }
    } else if ((b0 === 224n)) {
      if (((al_wrap((i + 2n)) < n) &&
        al_truthy((() => {
          const b1 = al_at(s, al_wrap((i + 1n)));
          return (al_bool((b1 >= 160n)) && al_bool((b1 <= 191n)));
        })()) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 2n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 3n)), n);
      } else {
        return null;
      }
    } else if ((((b0 >= 225n) && (b0 <= 236n)) || ((b0 >= 238n) && (b0 <= 239n)))) {
      if (((al_wrap((i + 2n)) < n) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 1n))))) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 2n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 3n)), n);
      } else {
        return null;
      }
    } else if ((b0 === 237n)) {
      if (((al_wrap((i + 2n)) < n) &&
        al_truthy((() => {
          const b1 = al_at(s, al_wrap((i + 1n)));
          return (al_bool((b1 >= 128n)) && al_bool((b1 <= 159n)));
        })()) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 2n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 3n)), n);
      } else {
        return null;
      }
    } else if ((b0 === 240n)) {
      if (((al_wrap((i + 3n)) < n) &&
        al_truthy((() => {
          const b1 = al_at(s, al_wrap((i + 1n)));
          return (al_bool((b1 >= 144n)) && al_bool((b1 <= 191n)));
        })()) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 2n))))) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 3n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
      } else {
        return null;
      }
    } else if (((b0 >= 241n) && (b0 <= 243n))) {
      if (((al_wrap((i + 3n)) < n) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 1n))))) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 2n))))) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 3n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
      } else {
        return null;
      }
    } else if ((b0 === 244n)) {
      if (((al_wrap((i + 3n)) < n) &&
        al_truthy((() => {
          const b1 = al_at(s, al_wrap((i + 1n)));
          return (al_bool((b1 >= 128n)) && al_bool((b1 <= 143n)));
        })()) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 2n))))) &&
        al_truthy(acr_ws__utf8ContP(al_at(s, al_wrap((i + 3n))))))) {
        return acr_ws__wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Return t iff byte string s is valid RFC 3629 UTF-8. */
// local
/** @param {string} s @returns {boolean} */
function acr_ws__wsValidUtf8P(s) {
  return acr_ws__wsValidUtf8Loop(s, 0n, al_len(s));
}

/** Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8. */
// local
/** @param {string} s @param {bigint} cut @returns {bigint} */
function acr_ws__utf8TruncateLoop(s, cut) {
  if ((cut <= 0n)) {
    return 0n;
  } else if (al_truthy(acr_ws__utf8ContP(al_at(s, cut)))) {
    return acr_ws__utf8TruncateLoop(s, al_wrap((cut - 1n)));
  } else {
    return cut;
  }
}

/** Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary. */
// local
/** @param {string} s @param {bigint} maxBytes @returns {string} */
function acr_ws__utf8Truncate(s, maxBytes) {
  if ((al_len(s) <= maxBytes)) {
    return s;
  } else {
    return al_sub(s, 0n, acr_ws__utf8TruncateLoop(s, maxBytes));
  }
}

/** Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes). */
// local
/** @param {bigint} code @param {string} reason @returns {string} */
function acr_ws__encodeClosePayload(code, reason) {
  if ((code <= 0n)) {
    return "";
  } else {
    return (acr_ws__bytesU16Be(code) + acr_ws__utf8Truncate(reason, 123n));
  }
}

/** Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10). */
// local
/** @param {bigint} op @returns {boolean} */
function acr_ws__wsValidOpcodeP(op) {
  return (
    al_bool((op === 0n)) ||
    (
      al_bool((op === 1n)) ||
      (
        al_bool((op === 2n)) ||
        (al_bool((op === 8n)) || (al_bool((op === 9n)) || al_bool((op === 10n))))
      )
    )
  );
}

/**
 * Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
 * WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
 * Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
 */
// local
/** @param {bigint} code @returns {boolean} */
function acr_ws__wsValidCloseCodeP(code) {
  return (
    (al_bool((code >= 1000n)) && al_bool((code <= 1003n))) ||
    (
      (al_bool((code >= 1007n)) && al_bool((code <= 1014n))) ||
      (al_bool((code >= 3000n)) && al_bool((code <= 4999n)))
    )
  );
}

/** Read the payload (and optional 4-byte mask) of a validated frame header, returning WsFrameRes. */
// local
/** @param {bigint} fd @param {string} buf @param {boolean} fin @param {bigint} rsv @param {bigint} opcode @param {boolean} masked @param {bigint} plen @param {bigint} timeoutMs @caps !io @returns {AcrWs__WsFrameRes} */
function acr_ws__readFramePayload(fd, buf, fin, rsv, opcode, masked, plen, timeoutMs) {
  if (al_truthy(masked)) {
    if ((plen <= 1152921504606846971n)) {
      const __xar_m = acr_ws__readExactBuf(fd, buf, al_wrap((4n + plen)), timeoutMs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsExactOk")) {
        const wire = __xar_m.data;
        const rest = __xar_m.rest;
        return AcrWs__WsFrameOk(fin, rsv, opcode, true, acr_ws__wsUnmask(wire, 4n, plen, 0n), rest);
      }
      return AcrWs__WsFrameEof();
    } else {
      const __xar_m = acr_ws__readExactBuf(fd, buf, 4n, timeoutMs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsExactOk")) {
        const key = __xar_m.data;
        const rest = __xar_m.rest;
        const __xar_m_2 = acr_ws__readExactBuf(fd, rest, plen, timeoutMs);
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrWs__WsExactOk")) {
          const wire = __xar_m_2.data;
          const rest1 = __xar_m_2.rest;
          return AcrWs__WsFrameOk(
            fin,
            rsv,
            opcode,
            true,
            bytesConcat(acr_ws__wsXorMaskChunks(wire, 0n, plen, bytesU32At(key, 0n))),
            rest1
          );
        }
        return AcrWs__WsFrameEof();
      }
      return AcrWs__WsFrameEof();
    }
  } else {
    const __xar_m = acr_ws__readExactBuf(fd, buf, plen, timeoutMs);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsExactOk")) {
      const raw = __xar_m.data;
      const buf1 = __xar_m.rest;
      return AcrWs__WsFrameOk(fin, rsv, opcode, null, raw, buf1);
    }
    return AcrWs__WsFrameEof();
  }
}

/**
 * Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
 * 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
 * byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
 */
// local
/** @param {string} buf @param {bigint} len7 @param {bigint} ext @param {bigint} maxFrameBytes @returns {bigint} */
function acr_ws__wsFastPlen(buf, len7, ext, maxFrameBytes) {
  if ((ext === 0n)) {
    if ((len7 > maxFrameBytes)) {
      return -1n;
    } else {
      return len7;
    }
  } else if ((ext === 2n)) {
    const plen = acr_ws__u16BeAt(buf, 2n);
    if (((plen < 126n) || (plen > maxFrameBytes))) {
      return -1n;
    } else {
      return plen;
    }
  } else {
    const hi = acr_ws__u32BeAt(buf, 2n);
    const lo = acr_ws__u32BeAt(buf, 6n);
    const maxHi = (maxFrameBytes >> 32n);
    const maxLo = (maxFrameBytes & 4294967295n);
    if (((!((hi & 2147483648n) === 0n)) ||
      ((hi === 0n) && (lo < 65536n)) ||
      (hi > maxHi) ||
      ((hi === maxHi) && (lo > maxLo)))) {
      return -1n;
    } else {
      return (al_wrap((hi << 32n)) | lo);
    }
  }
}

/**
 * Decode a valid frame lying entirely in buf in place: the header fields, mask and payload are read at their
 * offsets, so only the payload and the leftover bytes are copied (the incremental path copies the remaining
 * buffer once per header field). Returns nil when a check fails or bytes are missing; read-one-frame then runs
 * the incremental path, which yields the canonical result (the same WsFrameOk for every frame accepted here).
 */
// local
/** @param {string} buf @param {boolean} isClient @param {bigint} maxFrameBytes @returns {(AcrWs__WsFrameRes | null)} */
function acr_ws__readFrameFast(buf, isClient, maxFrameBytes) {
  const blen = al_len(buf);
  if ((blen < 2n)) {
    return null;
  } else {
    const b0 = al_at(buf, 0n);
    const b1 = al_at(buf, 1n);
    const fin = al_bool((!((b0 & 128n) === 0n)));
    const opcode = (b0 & 15n);
    const masked = al_bool((!((b1 & 128n) === 0n)));
    const len7 = (b1 & 127n);
    const isCtrl = al_bool((opcode >= 8n));
    const ext = ((len7 <= 125n) ? 0n : ((len7 === 126n) ? 2n : 8n));
    const hdr = al_wrap((2n + ext));
    if (((!((b0 & 112n) === 0n)) ||
      (!al_truthy(acr_ws__wsValidOpcodeP(opcode))) ||
      (al_truthy(isCtrl) && (!al_truthy(fin))) ||
      (al_truthy(isCtrl) && (len7 > 125n)) ||
      (!(al_eq(masked, al_bool((!al_truthy(isClient)))))) ||
      (blen < hdr))) {
      return null;
    } else {
      const plen = acr_ws__wsFastPlen(buf, len7, ext, maxFrameBytes);
      const start = (al_truthy(masked) ? al_wrap((hdr + 4n)) : hdr);
      if (((plen < 0n) || (blen < start) || (plen > al_wrap((blen - start))))) {
        return null;
      } else {
        const end = al_wrap((start + plen));
        return AcrWs__WsFrameOk(
          fin,
          0n,
          opcode,
          masked,
          ((plen === 0n) ? "" : (al_truthy(masked) ? acr_ws__wsUnmask(buf, start, plen, hdr) : al_sub(buf, start, end))),
          ((end === blen) ? "" : al_sub(buf, end, blen))
        );
      }
    }
  }
}

/**
 * Read and strictly validate one RFC 6455 frame from buffered TCP stream (fd + buf).
 * Enforces RSV==0, valid opcodes, control frame <=125 & FIN==1, client/server masking rules,
 * minimal length encoding, 64-bit MSB==0, and max-frame-bytes fail-closed before reading payload bytes.
 * A complete valid frame already buffered is decoded in place by read-frame-fast.
 */
// local
/** @param {bigint} fd @param {string} buf @param {boolean} isClient @param {bigint} maxFrameBytes @param {bigint} timeoutMs @caps !io @returns {AcrWs__WsFrameRes} */
function acr_ws__readOneFrame(fd, buf, isClient, maxFrameBytes, timeoutMs) {
  const fast = acr_ws__readFrameFast(buf, isClient, maxFrameBytes);
  if ((!(fast === null))) {
    return fast;
  } else {
    return acr_ws__readOneFrameSlow(fd, buf, isClient, maxFrameBytes, timeoutMs);
  }
}

/**
 * Incremental frame reader behind read-one-frame: consumes the header fields one read-exact-buf at a time,
 * reading more bytes from fd as needed, and reports every protocol violation with its leftover buffer.
 */
// local
/** @param {bigint} fd @param {string} buf @param {boolean} isClient @param {bigint} maxFrameBytes @param {bigint} timeoutMs @caps !io @returns {AcrWs__WsFrameRes} */
function acr_ws__readOneFrameSlow(fd, buf, isClient, maxFrameBytes, timeoutMs) {
  const __xar_m = acr_ws__readExactBuf(fd, buf, 2n, timeoutMs);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsExactTimeout")) {
    return AcrWs__WsFrameTimeout();
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsExactErr")) {
    return AcrWs__WsFrameEof();
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsExactOk")) {
    const hdr2 = __xar_m.data;
    const buf1 = __xar_m.rest;
    const b0 = al_at(hdr2, 0n);
    const b1 = al_at(hdr2, 1n);
    const fin = al_bool((!((b0 & 128n) === 0n)));
    const rsv = (b0 & 112n);
    const opcode = (b0 & 15n);
    const masked = al_bool((!((b1 & 128n) === 0n)));
    const len7 = (b1 & 127n);
    const isCtrl = al_bool((opcode >= 8n));
    if ((!(rsv === 0n))) {
      return AcrWs__WsFrameProtoErr(1002n, "non-zero RSV bits", buf1);
    } else if ((!al_truthy(acr_ws__wsValidOpcodeP(opcode)))) {
      return AcrWs__WsFrameProtoErr(1002n, "unsupported opcode", buf1);
    } else if ((al_truthy(isCtrl) && (!al_truthy(fin)))) {
      return AcrWs__WsFrameProtoErr(1002n, "fragmented control frame", buf1);
    } else if ((al_truthy(isCtrl) && (len7 > 125n))) {
      return AcrWs__WsFrameProtoErr(1002n, "control frame payload > 125", buf1);
    } else if (((!al_truthy(isClient)) && (!al_truthy(masked)))) {
      return AcrWs__WsFrameProtoErr(1002n, "unmasked client frame", buf1);
    } else if ((al_truthy(isClient) && al_truthy(masked))) {
      return AcrWs__WsFrameProtoErr(1002n, "masked server frame", buf1);
    } else if ((len7 <= 125n)) {
      if ((len7 > maxFrameBytes)) {
        return AcrWs__WsFrameProtoErr(1009n, "frame exceeds max-frame-bytes", buf1);
      } else {
        return acr_ws__readFramePayload(fd, buf1, fin, rsv, opcode, masked, len7, timeoutMs);
      }
    } else if ((len7 === 126n)) {
      const __xar_m_2 = acr_ws__readExactBuf(fd, buf1, 2n, timeoutMs);
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrWs__WsExactOk")) {
        const ext2 = __xar_m_2.data;
        const buf2 = __xar_m_2.rest;
        const plen = acr_ws__u16BeAt(ext2, 0n);
        if ((plen < 126n)) {
          return AcrWs__WsFrameProtoErr(1002n, "non-minimal 16-bit payload length", buf2);
        } else if ((plen > maxFrameBytes)) {
          return AcrWs__WsFrameProtoErr(1009n, "frame exceeds max-frame-bytes", buf2);
        } else {
          return acr_ws__readFramePayload(fd, buf2, fin, rsv, opcode, masked, plen, timeoutMs);
        }
      }
      return AcrWs__WsFrameEof();
    } else {
      const __xar_m_2 = acr_ws__readExactBuf(fd, buf1, 8n, timeoutMs);
      if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrWs__WsExactOk")) {
        const ext8 = __xar_m_2.data;
        const buf2 = __xar_m_2.rest;
        const hi = acr_ws__u32BeAt(ext8, 0n);
        const lo = acr_ws__u32BeAt(ext8, 4n);
        const maxHi = (maxFrameBytes >> 32n);
        const maxLo = (maxFrameBytes & 4294967295n);
        if ((!((hi & 2147483648n) === 0n))) {
          return AcrWs__WsFrameProtoErr(1002n, "64-bit payload length has MSB set", buf2);
        } else if (((hi === 0n) && (lo < 65536n))) {
          return AcrWs__WsFrameProtoErr(1002n, "non-minimal 64-bit payload length", buf2);
        } else if (((hi > maxHi) || ((hi === maxHi) && (lo > maxLo)))) {
          return AcrWs__WsFrameProtoErr(1009n, "frame exceeds max-frame-bytes", buf2);
        } else {
          const plen = (al_wrap((hi << 32n)) | lo);
          return acr_ws__readFramePayload(fd, buf2, fin, rsv, opcode, masked, plen, timeoutMs);
        }
      }
      return AcrWs__WsFrameEof();
    }
  }
  return null;
}

/** Discard writer acknowledgements left over from an earlier timed-out request (requests are synchronous). */
// local
/** @caps !actors @returns {boolean} */
function acr_ws__wsFlushWriteAcks() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck")) {
      return acr_ws__wsFlushWriteAcks();
    }
    return null;
  }
}

/** Synchronously request writer actor to transmit one frame, returning t on success. */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} opcode @param {boolean} fin @param {string} payload @caps !actors @returns {boolean} */
function acr_ws__writerSendFrame(writer, opcode, fin, payload) {
  acr_ws__wsFlushWriteAcks();
  const me = self();
  send(writer, AcrWs__WsWriteFrame(me, opcode, fin, payload));
  const __xar_msg = recvTimeout(30000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck")) {
      const from = __xar_m.from;
      const ok = __xar_m.ok;
      if (al_equal(from, writer)) {
        return ok;
      }
    }
    return null;
  }
}

/** Synchronously request writer actor to send a Close frame (at most once), returning WsWriterReply. */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} code @param {string} reason @param {boolean} shutdownFd @caps !actors @returns {AcrWs__WsWriterReply} */
function acr_ws__writerSendCloseAck(writer, code, reason, shutdownFd) {
  acr_ws__wsFlushWriteAcks();
  const me = self();
  send(writer, AcrWs__WsWriteClose(me, code, reason, shutdownFd));
  const __xar_msg = recvTimeout(15000n); // recv-match
  if (__xar_msg === null) {
    return AcrWs__WsWriteAck(writer, null, true);
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck")) {
      const from = __xar_m.from;
      const ok = __xar_m.ok;
      const already = __xar_m.alreadyClosed;
      if (al_equal(from, writer)) {
        return AcrWs__WsWriteAck(from, ok, already);
      }
    }
    return null;
  }
}

/** Synchronously request writer actor to send a Close frame (at most once), returning t on success. */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} code @param {string} reason @param {boolean} shutdownFd @caps !actors @returns {boolean} */
function acr_ws__writerSendClose(writer, code, reason, shutdownFd) {
  const __xar_m = acr_ws__writerSendCloseAck(writer, code, reason, shutdownFd);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck")) {
    const ok = __xar_m.ok;
    return ok;
  }
  return null;
}

/** Dedicated per-connection writer actor serializing all outgoing frames and close handshake on fd. */
// local
/** @param {bigint} fd @param {boolean} isClient @param {bigint} writeTmo @param {boolean} closeSent @param {boolean} fdClosed @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !fs-ro !actors) @returns {string} */
function acr_ws__wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner) {
  const wself = self();
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if (((!(owner === null)) && al_equal(p, owner))) {
      if ((al_eq(reason, sym("normal")) && (!al_truthy(fdClosed)))) {
        net.acrTcpClose(fd);
      }
      return sym("owner-down");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteFrame")) {
    const replyTo = __xar_msg.replyTo;
    const opcode = __xar_msg.opcode;
    const fin = __xar_msg.fin;
    const payload = __xar_msg.payload;
    if ((al_truthy(closeSent) || al_truthy(fdClosed))) {
      send(replyTo, AcrWs__WsWriteAck(wself, null, true));
      return acr_ws__wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner);
    } else {
      const mask4 = (al_truthy(isClient) ? acr_ws__acrWsRandBytes(4n) : "");
      const wire = acr_ws__encodeWsFrame(opcode, fin, isClient, mask4, payload);
      const ok = acr_ws__tcpWriteAll(fd, wire, writeTmo);
      send(replyTo, AcrWs__WsWriteAck(wself, ok, null));
      return acr_ws__wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteClose")) {
    const replyTo = __xar_msg.replyTo;
    const code = __xar_msg.code;
    const reason = __xar_msg.reason;
    const shutdownFd = __xar_msg.shutdownFd;
    const already = closeSent;
    const ok = (
      (al_truthy(closeSent) || al_truthy(fdClosed))
        ? true
        : (() => {
          const payload = acr_ws__encodeClosePayload(code, reason);
          const mask4 = (al_truthy(isClient) ? acr_ws__acrWsRandBytes(4n) : "");
          const wire = acr_ws__encodeWsFrame(8n, true, isClient, mask4, payload);
          return acr_ws__tcpWriteAll(fd, wire, writeTmo);
        })()
    );
    const _cl = ((al_truthy(shutdownFd) && (!al_truthy(fdClosed))) ? net.acrTcpClose(fd) : null);
    const nextClosed = (al_truthy(fdClosed) ? fdClosed : shutdownFd);
    send(replyTo, AcrWs__WsWriteAck(wself, ok, already));
    return acr_ws__wsWriterLoop(fd, isClient, writeTmo, true, nextClosed, owner);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriterStop")) {
    const replyTo = __xar_msg.replyTo;
    if ((!al_truthy(fdClosed))) {
      net.acrTcpClose(fd);
    }
    send(replyTo, AcrWs__WsWriteAck(wself, true, true));
    return sym("stopped");
  }
  return acr_ws__wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner);
}

/** Read one complete WebSocket message (handling fragmentation, auto-Pong on Ping, and Close reply). */
// local
/** @param {bigint} fd @param {string} buf @param {boolean} isClient @param {bigint} maxFrameBytes @param {bigint} timeoutMs @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} fragOp @param {bigint} fragLen @param {readonly string[]} fragParts @caps (!io !actors) @returns {AcrWs__WsReadStep} */
function acr_ws__wsReadMessageLoop(fd, buf, isClient, maxFrameBytes, timeoutMs, writer, fragOp, fragLen, fragParts) {
  const __xar_m = acr_ws__readOneFrame(fd, buf, isClient, maxFrameBytes, timeoutMs);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsFrameTimeout")) {
    if ((fragOp === 0n)) {
      return acr_ws__makeWsreadstep(null, buf, null);
    } else {
      return acr_ws__makeWsreadstep(null, "", true);
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsFrameEof")) {
    return acr_ws__makeWsreadstep(null, "", true);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsFrameProtoErr")) {
    const code = __xar_m.code;
    const detail = __xar_m.detail;
    const buf1 = __xar_m.nextBuf;
    acr_ws__writerSendClose(writer, code, detail, null);
    return acr_ws__makeWsreadstep(acr_ws__makeWsmessage(sym("error"), detail, code), buf1, true);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsFrameOk")) {
    const fin = __xar_m.fin;
    const _rsv = __xar_m.rsv;
    const opcode = __xar_m.opcode;
    const _masked = __xar_m.masked;
    const payload = __xar_m.payload;
    const buf1 = __xar_m.nextBuf;
    if ((opcode === 9n)) {
      acr_ws__writerSendFrame(writer, 10n, true, payload);
      return acr_ws__wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, fragOp, fragLen, fragParts);
    } else if ((opcode === 10n)) {
      if ((fragOp > 0n)) {
        return acr_ws__wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, fragOp, fragLen, fragParts);
      } else {
        return acr_ws__makeWsreadstep(acr_ws__makeWsmessage(sym("pong"), payload, 0n), buf1, null);
      }
    } else if ((opcode === 8n)) {
      const plen = al_len(payload);
      if ((plen === 0n)) {
        acr_ws__writerSendClose(writer, 0n, "", null);
        return acr_ws__makeWsreadstep(acr_ws__makeWsmessage(sym("close"), "", 1005n), buf1, true);
      } else if ((plen === 1n)) {
        acr_ws__writerSendClose(writer, 1002n, "invalid close payload length", null);
        return acr_ws__makeWsreadstep(
          acr_ws__makeWsmessage(sym("error"), "invalid close payload length", 1002n),
          buf1,
          true
        );
      } else {
        const code = acr_ws__u16BeAt(payload, 0n);
        const reason = ((plen > 2n) ? al_sub(payload, 2n, plen) : "");
        if ((!al_truthy(acr_ws__wsValidCloseCodeP(code)))) {
          acr_ws__writerSendClose(writer, 1002n, "invalid close status code", null);
          return acr_ws__makeWsreadstep(
            acr_ws__makeWsmessage(sym("error"), "invalid close status code", 1002n),
            buf1,
            true
          );
        } else if ((!al_truthy(acr_ws__wsValidUtf8P(reason)))) {
          acr_ws__writerSendClose(writer, 1007n, "invalid UTF-8 in close reason", null);
          return acr_ws__makeWsreadstep(
            acr_ws__makeWsmessage(sym("error"), "invalid UTF-8 in close reason", 1007n),
            buf1,
            true
          );
        } else {
          acr_ws__writerSendClose(writer, code, reason, null);
          return acr_ws__makeWsreadstep(acr_ws__makeWsmessage(sym("close"), reason, code), buf1, true);
        }
      }
    } else if ((opcode === 0n)) {
      if ((fragOp === 0n)) {
        acr_ws__writerSendClose(writer, 1002n, "unexpected continuation frame", null);
        return acr_ws__makeWsreadstep(
          acr_ws__makeWsmessage(sym("error"), "unexpected continuation frame", 1002n),
          buf1,
          true
        );
      } else if ((al_len(payload) > al_wrap((maxFrameBytes - fragLen)))) {
        acr_ws__writerSendClose(writer, 1009n, "fragmented message exceeds max-frame-bytes", null);
        return acr_ws__makeWsreadstep(
          acr_ws__makeWsmessage(sym("error"), "fragmented message exceeds max-frame-bytes", 1009n),
          buf1,
          true
        );
      } else {
        const parts1 = ((al_len(payload) === 0n) ? fragParts : cons(payload, fragParts));
        if (al_truthy(fin)) {
          const full = bytesConcat(reverse(parts1));
          if (((fragOp === 1n) && (!al_truthy(acr_ws__wsValidUtf8P(full))))) {
            acr_ws__writerSendClose(writer, 1007n, "invalid UTF-8 in text message", null);
            return acr_ws__makeWsreadstep(
              acr_ws__makeWsmessage(sym("error"), "invalid UTF-8 in text message", 1007n),
              buf1,
              true
            );
          } else {
            const kind = ((fragOp === 1n) ? sym("text") : sym("binary"));
            return acr_ws__makeWsreadstep(acr_ws__makeWsmessage(kind, full, 0n), buf1, null);
          }
        } else {
          return acr_ws__wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, fragOp, al_wrap((fragLen + al_len(payload))), parts1);
        }
      }
    } else {
      if ((fragOp > 0n)) {
        acr_ws__writerSendClose(writer, 1002n, "data frame interleaved in fragmented message", null);
        return acr_ws__makeWsreadstep(
          acr_ws__makeWsmessage(sym("error"), "data frame interleaved in fragmented message", 1002n),
          buf1,
          true
        );
      } else if (al_truthy(fin)) {
        if (((opcode === 1n) && (!al_truthy(acr_ws__wsValidUtf8P(payload))))) {
          acr_ws__writerSendClose(writer, 1007n, "invalid UTF-8 in text frame", null);
          return acr_ws__makeWsreadstep(
            acr_ws__makeWsmessage(sym("error"), "invalid UTF-8 in text frame", 1007n),
            buf1,
            true
          );
        } else {
          const kind = ((opcode === 1n) ? sym("text") : sym("binary"));
          return acr_ws__makeWsreadstep(acr_ws__makeWsmessage(kind, payload, 0n), buf1, null);
        }
      } else {
        return acr_ws__wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, opcode, al_len(payload), ((al_len(payload) === 0n) ? null : [payload]));
      }
    }
  }
  return null;
}

/**
 * After this side sent Close, keep reading (discarding in-flight data and Pong messages) until the
 * peer's Close, a protocol error, EOF, or the shared deadline; returns the terminating message or nil.
 */
// local
/** @param {bigint} fd @param {string} buf @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} deadlineNs @caps (!io !actors) @returns {(AcrWs__WsMessage | null)} */
function acr_ws__wsDrainCloseLoop(fd, buf, isClient, maxFrameBytes, writer, deadlineNs) {
  const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
  if ((remMs <= 0n)) {
    return null;
  } else {
    const step = acr_ws__wsReadMessageLoop(fd, buf, isClient, maxFrameBytes, remMs, writer, 0n, 0n, null);
    const msg = acr_ws__wsreadstepMsg(step);
    if (((msg === null) || al_truthy(acr_ws__wsreadstepTerminal(step)))) {
      return msg;
    } else if ((al_eq(acr_ws__wsmessageKind(msg), sym("close")) ||
      al_eq(acr_ws__wsmessageKind(msg), sym("error")))) {
      return msg;
    } else {
      return acr_ws__wsDrainCloseLoop(fd, acr_ws__wsreadstepNextBuf(step), isClient, maxFrameBytes, writer, deadlineNs);
    }
  }
}

/**
 * Dedicated per-connection reader actor owning the leftover byte buffer and reassembly state.
 * Also collects the writer acknowledgements for the auto-Pong and Close frames it drives.
 */
// local
/** @param {bigint} fd @param {string} buf @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {boolean} closed @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !actors) @returns {string} */
function acr_ws__wsReaderLoop(fd, buf, isClient, maxFrameBytes, writer, closed, owner) {
  const rself = self();
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    if (((!(owner === null)) && al_equal(p, owner))) {
      return sym("owner-down");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReadMsg")) {
    const replyTo = __xar_msg.replyTo;
    const timeoutMs = __xar_msg.timeoutMs;
    if (al_truthy(closed)) {
      send(replyTo, AcrWs__WsReadAns(rself, null));
      return acr_ws__wsReaderLoop(fd, "", isClient, maxFrameBytes, writer, true, owner);
    } else {
      const step = acr_ws__wsReadMessageLoop(fd, buf, isClient, maxFrameBytes, timeoutMs, writer, 0n, 0n, null);
      const msg = acr_ws__wsreadstepMsg(step);
      const buf1 = acr_ws__wsreadstepNextBuf(step);
      const isTerm = acr_ws__wsreadstepTerminal(step);
      send(replyTo, AcrWs__WsReadAns(rself, msg));
      return acr_ws__wsReaderLoop(fd, (al_truthy(isTerm) ? "" : buf1), isClient, maxFrameBytes, writer, isTerm, owner);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaderDrainClose")) {
    const replyTo = __xar_msg.replyTo;
    const timeoutMs = __xar_msg.timeoutMs;
    if (al_truthy(closed)) {
      send(replyTo, AcrWs__WsReadAns(rself, null));
      return sym("stopped");
    } else {
      const msg = acr_ws__wsDrainCloseLoop(fd, buf, isClient, maxFrameBytes, writer, (sysTimeNs() + (timeoutMs * 1000000n)));
      send(replyTo, AcrWs__WsReadAns(rself, msg));
      return sym("stopped");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaderStop")) {
    const replyTo = __xar_msg.replyTo;
    send(replyTo, AcrWs__WsReadAns(rself, null));
    return sym("stopped");
  }
  return acr_ws__wsReaderLoop(fd, buf, isClient, maxFrameBytes, writer, closed, owner);
}

/** Construct a WsConn spawning its dedicated writer and reader green actors (monitoring owner when set). */
// local
/** @param {bigint} fd @param {boolean} isClient @param {AcrWs__WsOpts} opts @param {string} leftover @param {string} path @param {ReadonlyMap<string, string>} headers @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !fs-ro !actors) @returns {AcrWs__WsConn} */
function acr_ws__wsMakeConn(fd, isClient, opts, leftover, path, headers, owner) {
  const maxFb = acr_ws__wsoptsMaxFrameBytes(opts);
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const wrTmo = acr_ws__wsoptsWriteTimeoutMs(opts);
  const writer = spawn(
    (() => {
      if ((!(owner === null))) {
        monitor(owner);
      }
      return acr_ws__wsWriterLoop(fd, isClient, wrTmo, null, null, owner);
    }),
    null
  );
  const reader = spawn(
    (() => {
      if ((!(owner === null))) {
        monitor(owner);
      }
      return acr_ws__wsReaderLoop(fd, leftover, isClient, maxFb, writer, null, owner);
    }),
    null
  );
  return acr_ws__makeWsconn(fd, isClient, maxFb, rdTmo, writer, reader, path, headers);
}

/** Return default WebSocket options (4 MiB max frame/message size, 30s read, 15s write, 200ms accept poll). */
/** @returns {AcrWs__WsOpts} */
function acr_ws__acrWsDefaultOpts() {
  return acr_ws__makeWsopts(4194304n, 30000n, 15000n, 200n);
}

/** Send an HTTP error response on a failed WebSocket Upgrade handshake. */
// local
/** @param {bigint} fd @param {string} statusLine @param {string} body @param {bigint} tmo @caps !io @returns {boolean} */
function acr_ws__sendUpgradeReject(fd, statusLine, body, tmo) {
  const wire = (statusLine + "Content-Type: text/plain\r\n" + "Content-Length: " + al_str(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
  return acr_ws__tcpWriteAll(fd, wire, tmo);
}

/** Validate an HTTP/1.1 Upgrade request line "GET <path> HTTP/1.1", returning (? path). */
// local
/** @param {string} line @returns {(string | null)} */
function acr_ws__parseWsReqLine(line) {
  const sp1 = bytesFindByte(line, 0n, 32n);
  if ((sp1 <= 0n)) {
    return null;
  } else {
    const sp2 = bytesFindByte(line, al_wrap((sp1 + 1n)), 32n);
    if (((sp2 <= al_wrap((sp1 + 1n))) || (al_wrap((sp2 + 1n)) >= al_len(line)))) {
      return null;
    } else {
      const method = al_sub(line, 0n, sp1);
      const target = al_sub(line, al_wrap((sp1 + 1n)), sp2);
      const ver = al_sub(line, al_wrap((sp2 + 1n)), al_len(line));
      if ((al_equal(method, "GET") && al_equal(ver, "HTTP/1.1") && al_truthy(acr_ws__wireAtomP(target)))) {
        return target;
      } else {
        return null;
      }
    }
  }
}

/** Return t if Host header value is non-empty, trimmed, and free of whitespace, CR, LF, or control bytes. */
// local
/** @param {string} host @returns {boolean} */
function acr_ws__wsValidHostP(host) {
  const trimmed = acr_ws__trimOws(host);
  return ((al_len(trimmed) > 0n) ? (al_equal(trimmed, host) ? acr_ws__wireAtomP(trimmed) : null) : null);
}

/** Internal HTTP/1.1 Upgrade handshake allowing server connections to bind reader/writer lifetime to owner. */
// local
/** @param {bigint} fd @param {AcrWs__WsOpts} opts @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__wsUpgradeImpl(fd, opts, owner) {
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const wrTmo = acr_ws__wsoptsWriteTimeoutMs(opts);
  const __xar_m = acr_ws__readHttpHdrBlock(fd, "", 16384n, rdTmo, 0n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WsHdrErr")) {
    return null;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WsHdrOk")) {
    const block = __xar_m.block;
    const rest = __xar_m.rest;
    const blen = al_len(block);
    const firstCrlf = stringFind(block, "\r\n", 0n);
    const rline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
    const path = (al_truthy(acr_ws__headFramingOkP(block)) ? acr_ws__parseWsReqLine(rline) : null);
    const hdrs = ((path === null) ? null : acr_ws__parseHeadersLoop(block, hdrStart, blen, new Map()));
    if (((path === null) || (hdrs === null))) {
      acr_ws__sendUpgradeReject(fd, "HTTP/1.1 400 Bad Request\r\n", "Bad WebSocket Upgrade Request", wrTmo);
      return null;
    } else if ((!(al_equal(al_map_get_or(hdrs, "sec-websocket-version", ""), "13")))) {
      acr_ws__sendUpgradeReject(fd, "HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n", "Unsupported WebSocket Version", wrTmo);
      return null;
    } else if ((!(al_truthy(acr_ws__wsValidHostP(al_map_get_or(hdrs, "host", ""))) &&
      al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
      al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
      al_truthy(acr_ws__wsValidClientKeyP(al_map_get_or(hdrs, "sec-websocket-key", "")))))) {
      acr_ws__sendUpgradeReject(fd, "HTTP/1.1 400 Bad Request\r\n", "Missing or Invalid WebSocket Headers", wrTmo);
      return null;
    } else {
      const accept = acr_ws__acrWsAcceptKey(hdrs.get("sec-websocket-key"));
      const resp = ("HTTP/1.1 101 Switching Protocols\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Accept: " + accept + "\r\n\r\n");
      if ((!(al_truthy(acr_ws__tcpWriteAll(fd, resp, wrTmo))))) {
        return null;
      } else {
        return acr_ws__wsMakeConn(fd, null, opts, rest, path, hdrs, owner);
      }
    }
  }
  return null;
}

/**
 * Upgrade an already-accepted TCP socket fd via RFC 6455 HTTP/1.1 Upgrade handshake.
 * Returns WsConn on success, or sends 400/426 and returns nil on invalid handshake.
 */
/** @param {bigint} fd @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__acrWsUpgrade(fd, opts) {
  return acr_ws__wsUpgradeImpl(fd, opts, null);
}

/** Validate HTTP/1.1 101 Switching Protocols response status line. */
// local
/** @param {string} line @returns {boolean} */
function acr_ws__wsStatus101P(line) {
  const sp1 = bytesFindByte(line, 0n, 32n);
  if ((sp1 <= 0n)) {
    return null;
  } else {
    const ver = al_sub(line, 0n, sp1);
    const sp2 = bytesFindByte(line, al_wrap((sp1 + 1n)), 32n);
    const code = (
      (sp2 >= 0n)
        ? al_sub(line, al_wrap((sp1 + 1n)), sp2)
        : al_sub(line, al_wrap((sp1 + 1n)), al_len(line))
    );
    return (al_equal(ver, "HTTP/1.1") && al_equal(code, "101"));
  }
}

/**
 * Connect as a WebSocket client to host:port at path with custom WsOpts.
 * Generates a cryptographic 16-byte Sec-WebSocket-Key and verifies 101 + Sec-WebSocket-Accept exact match.
 */
/** @param {string} host @param {bigint} port @param {string} path @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__acrWsConnectOpts(host, port, path, opts) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const wrTmo = acr_ws__wsoptsWriteTimeoutMs(opts);
  if ((!(al_truthy(acr_ws__wireAtomP(host)) && al_truthy(acr_ws__wireAtomP(reqPath))))) {
    return null;
  } else {
    const fd = net.acrTcpConnectOpt(host, port, rdTmo);
    if ((fd === null)) {
      return null;
    } else {
      const nonce16 = acr_ws__acrWsRandBytes(16n);
      const wsKey = acr_ws__acrWsBase64Encode(nonce16);
      const expectedAccept = acr_ws__acrWsAcceptKey(wsKey);
      const req = ("GET " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + ":" + al_str(port) + "\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Key: " + wsKey + "\r\n" + "Sec-WebSocket-Version: 13\r\n\r\n");
      if ((!(al_truthy(acr_ws__tcpWriteAll(fd, req, wrTmo))))) {
        net.acrTcpClose(fd);
        return null;
      } else {
        const __xar_m = acr_ws__readHttpHdrBlock(fd, "", 16384n, rdTmo, 0n);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WsHdrErr")) {
          net.acrTcpClose(fd);
          return null;
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WsHdrOk")) {
          const block = __xar_m.block;
          const rest = __xar_m.rest;
          const blen = al_len(block);
          const firstCrlf = stringFind(block, "\r\n", 0n);
          const sline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
          const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
          const hdrs = (
            (al_truthy(acr_ws__headFramingOkP(block)) && al_truthy(acr_ws__wsStatus101P(sline)))
              ? acr_ws__parseHeadersLoop(block, hdrStart, blen, new Map())
              : null
          );
          if (((!(hdrs === null)) &&
            al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
            al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
            (!hdrs.has("sec-websocket-protocol")) &&
            (!hdrs.has("sec-websocket-extensions")) &&
            al_truthy(acr_ws__bytesCtEq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expectedAccept)))) {
            return acr_ws__wsMakeConn(fd, true, opts, rest, reqPath, hdrs, null);
          } else {
            net.acrTcpClose(fd);
            return null;
          }
        }
        return null;
      }
    }
  }
}

/** Connect as a WebSocket client to host:port at path using default WsOpts. */
/** @param {string} host @param {bigint} port @param {string} path @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__acrWsConnect(host, port, path) {
  return acr_ws__acrWsConnectOpts(host, port, path, acr_ws__acrWsDefaultOpts());
}

/** Send a complete RFC 6455 text frame (opcode 0x1, FIN=1), rejecting invalid UTF-8 and returning t on success. */
/** @param {AcrWs__WsConn} conn @param {string} text @caps !actors @returns {boolean} */
function acr_ws__acrWsSendText(conn, text) {
  if ((!al_truthy(acr_ws__wsValidUtf8P(text)))) {
    return null;
  } else {
    return acr_ws__writerSendFrame(acr_ws__wsconnWriter(conn), 1n, true, text);
  }
}

/** Send a complete RFC 6455 binary frame (opcode 0x2, FIN=1), returning t on success. */
/** @param {AcrWs__WsConn} conn @param {string} data @caps !actors @returns {boolean} */
function acr_ws__acrWsSendBinary(conn, data) {
  return acr_ws__writerSendFrame(acr_ws__wsconnWriter(conn), 2n, true, data);
}

/** Send an individual data or continuation frame (opcode 0x0/0x1/0x2, explicit fin flag). */
/** @param {AcrWs__WsConn} conn @param {bigint} opcode @param {boolean} fin @param {string} payload @caps !actors @returns {boolean} */
function acr_ws__acrWsSendFragment(conn, opcode, fin, payload) {
  if ((!((opcode === 0n) || (opcode === 1n) || (opcode === 2n)))) {
    return null;
  } else if (((opcode === 1n) && al_truthy(fin) && (!al_truthy(acr_ws__wsValidUtf8P(payload))))) {
    return null;
  } else {
    return acr_ws__writerSendFrame(acr_ws__wsconnWriter(conn), opcode, fin, payload);
  }
}

/** Send an RFC 6455 Ping control frame (opcode 0x9, payload <= 125 bytes), returning t on success. */
/** @param {AcrWs__WsConn} conn @param {string} payload @caps !actors @returns {boolean} */
function acr_ws__acrWsPing(conn, payload) {
  if ((al_len(payload) > 125n)) {
    return null;
  } else {
    return acr_ws__writerSendFrame(acr_ws__wsconnWriter(conn), 9n, true, payload);
  }
}

/** Discard reader answers left over from an earlier call; receives are synchronous, so none are current. */
// local
/** @caps !actors @returns {boolean} */
function acr_ws__wsFlushReadAnswers() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReadAns")) {
      return acr_ws__wsFlushReadAnswers();
    }
    return null;
  }
}

/**
 * Retire a reader that missed its answer deadline: kill it, wait for its 'down so it can send nothing
 * more, then drop any answer it sent meanwhile, so a late answer can never satisfy a later receive.
 */
// local
/** @param {Pid<AcrWs__WsReaderCmd>} reader @caps !actors @returns {boolean} */
function acr_ws__wsAbandonReader(reader) {
  monitor(reader);
  sup.exitActor(reader, sym("kill"));
  {
    const __xar_msg = recvTimeout(1000n); // recv-match
    if (__xar_msg === null) {
      null;
    } else {
      const __xar_m = __xar_msg[1];
      if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
        ((p) => al_equal(p, reader))(head(tail(__xar_m))))) {
        const p = head(tail(__xar_m));
        true;
      }
    }
  }
  return acr_ws__wsFlushReadAnswers();
}

/**
 * Receive the next WebSocket message with explicit timeout-ms (handling fragmentation and Ping->Pong).
 * Returns WsMessage on data/pong/close/protocol-error, or nil on EOF/timeout. A reader that does not
 * answer within timeout-ms + 5 s is killed, so the connection then reads as closed.
 */
/** @param {AcrWs__WsConn} conn @param {bigint} timeoutMs @caps !actors @returns {(AcrWs__WsMessage | null)} */
function acr_ws__acrWsRecvTimeout(conn, timeoutMs) {
  const me = self();
  const reader = acr_ws__wsconnReader(conn);
  acr_ws__wsFlushReadAnswers();
  send(reader, AcrWs__WsReadMsg(me, timeoutMs));
  if ((timeoutMs < 0n)) {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReadAns")) {
      const from = __xar_msg.from;
      const msg = __xar_msg.msg;
      if (al_equal(from, reader)) {
        return msg;
      }
    }
    return null;
  } else {
    const __xar_msg = recvTimeout(al_wrap((timeoutMs + 5000n))); // recv-match
    if (__xar_msg === null) {
      acr_ws__wsAbandonReader(reader);
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReadAns")) {
        const from = __xar_m.from;
        const msg = __xar_m.msg;
        if (al_equal(from, reader)) {
          return msg;
        }
      }
      return null;
    }
  }
}

/** Receive the next WebSocket message using the connection's configured read timeout. */
/** @param {AcrWs__WsConn} conn @caps !actors @returns {(AcrWs__WsMessage | null)} */
function acr_ws__acrWsRecv(conn) {
  return acr_ws__acrWsRecvTimeout(conn, acr_ws__wsconnTimeoutMs(conn));
}

/**
 * Abandon a wedged Close handshake: kill the reader (and with it any TLS pump) and queue WsWriterStop,
 * which the writer runs as soon as its bounded in-progress write returns, closing the socket exactly once.
 */
// local
/** @param {AcrWs__WsConn} conn @caps !actors @returns {boolean} */
function acr_ws__wsForceTeardown(conn) {
  const me = self();
  const writer = acr_ws__wsconnWriter(conn);
  const reader = acr_ws__wsconnReader(conn);
  sup.exitActor(reader, sym("kill"));
  send(writer, AcrWs__WsWriterStop(me));
  {
    const __xar_msg = recvTimeout(1000n); // recv-match
    if (__xar_msg === null) {
      null;
    } else {
      const __xar_m = __xar_msg[1];
      if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
        ((p) => al_equal(p, reader))(head(tail(__xar_m))))) {
        const p = head(tail(__xar_m));
        true;
      }
    }
  }
  return acr_ws__wsFlushReadAnswers();
}

/**
 * Perform a clean, idempotent RFC 6455 Close handshake (validating UTF-8 reason and wire close code),
 * stop helper actors, drain monitor notices, and close fd. Returns nil for an invalid code/reason or
 * when the writer could not finish within 5 s (the connection is then torn down forcibly).
 */
/** @param {AcrWs__WsConn} conn @param {bigint} code @param {string} reason @caps !actors @returns {boolean} */
function acr_ws__acrWsClose(conn, code, reason) {
  if (((!al_truthy(acr_ws__wsValidUtf8P(reason))) ||
    ((code <= 0n) && (al_len(reason) > 0n)) ||
    ((code > 0n) && (!al_truthy(acr_ws__wsValidCloseCodeP(code)))))) {
    return null;
  } else {
    const me = self();
    const writer = acr_ws__wsconnWriter(conn);
    const reader = acr_ws__wsconnReader(conn);
    acr_ws__wsFlushReadAnswers();
    acr_ws__wsFlushWriteAcks();
    monitor(writer);
    monitor(reader);
    send(writer, AcrWs__WsWriteClose(me, code, reason, null));
    const wState = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return sym("timeout");
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck")) {
          const from = __xar_m.from;
          const already = __xar_m.alreadyClosed;
          if (al_equal(from, writer)) {
            if (al_truthy(already)) {
              return sym("already");
            } else {
              return sym("sent");
            }
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, writer)) {
            return sym("dead");
          }
        }
        return null;
      }
    })();
    if (al_eq(wState, sym("dead"))) {
      {
        const __xar_msg = recvTimeout(50n); // recv-match
        if (__xar_msg === null) {
          true;
        } else {
          const __xar_m = __xar_msg[1];
          if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((p) => al_equal(p, reader))(head(tail(__xar_m))))) {
            const p = head(tail(__xar_m));
            true;
          }
        }
      }
      return true;
    } else if (al_eq(wState, sym("timeout"))) {
      acr_ws__wsForceTeardown(conn);
      return null;
    } else {
      if (al_eq(wState, sym("sent"))) {
        send(reader, AcrWs__WsReaderDrainClose(me, 500n));
      } else {
        send(reader, AcrWs__WsReaderStop(me));
      }
      {
        const answered = (() => {
          const __xar_msg = recvTimeout(1500n); // recv-match
          if (__xar_msg === null) {
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReadAns")) {
              const from = __xar_m.from;
              if (al_equal(from, reader)) {
                return true;
              }
            }
            if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
              const p = head(tail(__xar_m));
              if (al_equal(p, reader)) {
                return true;
              }
            }
            return null;
          }
        })();
        if (al_truthy(answered)) {
          null;
        } else {
          sup.exitActor(reader, sym("kill"));
        }
      }
      send(writer, AcrWs__WsWriterStop(me));
      {
        const __xar_msg = recvTimeout(2000n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
          const __xar_m = __xar_msg[1];
          if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck") &&
            ((from) => al_equal(from, writer))(__xar_m.from))) {
            const from = __xar_m.from;
            true;
          } else if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((p) => al_equal(p, writer))(head(tail(__xar_m))))) {
            const p = head(tail(__xar_m));
            true;
          }
        }
      }
      {
        const __xar_msg = recvTimeout(200n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
          const __xar_m = __xar_msg[1];
          if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((p) => al_equal(p, writer))(head(tail(__xar_m))))) {
            const p = head(tail(__xar_m));
            true;
          }
        }
      }
      {
        const __xar_msg = recvTimeout(200n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
          const __xar_m = __xar_msg[1];
          if (((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((p) => al_equal(p, reader))(head(tail(__xar_m))))) {
            const p = head(tail(__xar_m));
            true;
          }
        }
      }
      acr_ws__wsFlushReadAnswers();
      return true;
    }
  }
}

/** Per-connection green actor: performs Upgrade handshake, invokes user handler, and cleans up. */
// local
/** @template R @param {bigint} cfd @param {((a0: AcrWs__WsConn) => R)} handler @param {AcrWs__WsOpts} opts @param {Pid<AcrWs__WsReaperMsg>} reaper @caps (!io !fs-ro !actors !e) @returns {string} */
function acr_ws__wsConnActor(cfd, handler, opts, reaper) {
  const conn = acr_ws__wsUpgradeImpl(cfd, opts, self());
  if ((conn === null)) {
    net.acrTcpClose(cfd);
    send(reaper, AcrWs__WsReaperClosed(self()));
    return sym("bad-upgrade");
  } else {
    send(reaper, AcrWs__WsReaperTrack(self(), acr_ws__wsconnWriter(conn), acr_ws__wsconnReader(conn)));
    handler(conn);
    acr_ws__acrWsClose(conn, 1000n, "");
    send(reaper, AcrWs__WsReaperClosed(self()));
    return sym("ok");
  }
}

/** Cleanly close socket fd and terminate helper actors when a WebSocket connection actor crashes. */
// local
/** @param {AcrWs__WsConnTrack} tr @caps (!io !actors) @returns {boolean} */
function acr_ws__wsReaperCleanup(tr) {
  const w = acr_ws__wsconntrackWriter(tr);
  const r = acr_ws__wsconntrackReader(tr);
  net.acrTcpClose(acr_ws__wsconntrackCfd(tr));
  if ((!(r === null))) {
    sup.exitActor(r, sym("kill"));
  }
  if ((!(w === null))) {
    sup.exitActor(w, sym("kill"));
  }
  return true;
}

/**
 * Close every active connection socket, monitor helper actors, kill all active actors, and return the
 * grouped set of handles still owing a 'down notice.
 */
// local
/** @param {ReadonlyMap<Pid<AcrWs__WsConnReply>, AcrWs__WsConnTrack>} active @param {readonly Pid<AcrWs__WsConnReply>[]} pids @param {AcrWs__WsPendingDowns} pending @caps (!io !actors) @returns {AcrWs__WsPendingDowns} */
function acr_ws__wsReaperKillAll(active, pids, pending) {
  if ((pids === null)) {
    return pending;
  } else {
    const cpid = head(pids);
    const tr = active.get(cpid);
    const w = acr_ws__wsconntrackWriter(tr);
    const r = acr_ws__wsconntrackReader(tr);
    const p1 = acr_ws__makeWspendingdowns(
      mapPut(acr_ws__wspendingdownsConns(pending), cpid, true),
      acr_ws__wspendingdownsWriters(pending),
      acr_ws__wspendingdownsReaders(pending)
    );
    const p2 = (
      (!(r === null))
        ? (() => {
          monitor(r);
          return acr_ws__makeWspendingdowns(
            acr_ws__wspendingdownsConns(p1),
            acr_ws__wspendingdownsWriters(p1),
            mapPut(acr_ws__wspendingdownsReaders(p1), r, true)
          );
        })()
        : p1
    );
    const p3 = (
      (!(w === null))
        ? (() => {
          monitor(w);
          return acr_ws__makeWspendingdowns(
            acr_ws__wspendingdownsConns(p2),
            mapPut(acr_ws__wspendingdownsWriters(p2), w, true),
            acr_ws__wspendingdownsReaders(p2)
          );
        })()
        : p2
    );
    net.acrTcpClose(acr_ws__wsconntrackCfd(tr));
    sup.exitActor(cpid, sym("kill"));
    if ((!(r === null))) {
      sup.exitActor(r, sym("kill"));
    }
    if ((!(w === null))) {
      sup.exitActor(w, sym("kill"));
    }
    return acr_ws__wsReaperKillAll(active, tail(pids), p3);
  }
}

/** Count of killed actors still owing a 'down notice across all three protocol maps. */
// local
/** @param {AcrWs__WsPendingDowns} pending @returns {bigint} */
function acr_ws__wsPendingDownsCount(pending) {
  return al_wrap((al_len(acr_ws__wspendingdownsConns(pending)) + al_wrap((al_len(acr_ws__wspendingdownsWriters(pending)) + al_len(acr_ws__wspendingdownsReaders(pending))))));
}

/** Wait for 'down from every killed connection/reader/writer actor (or deadline), cleaning up late arrivals. */
// local
/** @param {AcrWs__WsPendingDowns} pending @param {bigint} deadlineNs @caps (!io !actors) @returns {boolean} */
function acr_ws__wsReaperAwaitDowns(pending, deadlineNs) {
  if ((acr_ws__wsPendingDownsCount(pending) === 0n)) {
    return true;
  } else {
    const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
    if ((remMs <= 0n)) {
      return null;
    } else {
      const __xar_msg = recvTimeout(remMs); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          return acr_ws__wsReaperAwaitDowns((
            al_truthy(pidp(p))
              ? (() => {
                const cm = acr_ws__wspendingdownsConns(pending);
                const wm = acr_ws__wspendingdownsWriters(pending);
                const rm = acr_ws__wspendingdownsReaders(pending);
                return acr_ws__makeWspendingdowns(
                  (cm.has(p) ? mapDel(cm, p) : cm),
                  (wm.has(p) ? mapDel(wm, p) : wm),
                  (rm.has(p) ? mapDel(rm, p) : rm)
                );
              })()
              : pending
          ), deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReaperTrack")) {
          const writer = __xar_m.writer;
          const reader = __xar_m.reader;
          monitor(reader);
          monitor(writer);
          sup.exitActor(reader, sym("kill"));
          sup.exitActor(writer, sym("kill"));
          return acr_ws__wsReaperAwaitDowns(acr_ws__makeWspendingdowns(
            acr_ws__wspendingdownsConns(pending),
            mapPut(acr_ws__wspendingdownsWriters(pending), writer, true),
            mapPut(acr_ws__wspendingdownsReaders(pending), reader, true)
          ), deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReaperAccept")) {
          const cfd = __xar_m.cfd;
          net.acrTcpClose(cfd);
          return acr_ws__wsReaperAwaitDowns(pending, deadlineNs);
        }
        return null;
      }
    }
  }
}

/** Connection spawner & crash-cleanup reaper for supervised WebSocket servers. */
// local
/** @template R @param {((a0: AcrWs__WsConn) => R)} handler @param {AcrWs__WsOpts} opts @param {Pid<AcrWs__WsReaperMsg>} reaperSelf @param {ReadonlyMap<Pid<AcrWs__WsConnReply>, AcrWs__WsConnTrack>} active @caps (!io !fs-ro !actors !e) @returns {string} */
function acr_ws__wsReaperLoop(handler, opts, reaperSelf, active) {
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const cpid = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if ((al_truthy(pidp(cpid)) && active.has(cpid))) {
      if ((!(al_eq(reason, sym("normal"))))) {
        acr_ws__wsReaperCleanup(active.get(cpid));
      }
      return acr_ws__wsReaperLoop(handler, opts, reaperSelf, mapDel(active, cpid));
    } else {
      return acr_ws__wsReaperLoop(handler, opts, reaperSelf, active);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperAccept")) {
    const cfd = __xar_msg.cfd;
    const cpid = spawn(
      (() => {
        return acr_ws__wsConnActor(cfd, handler, opts, reaperSelf);
      }),
      null
    );
    monitor(cpid);
    return acr_ws__wsReaperLoop(handler, opts, reaperSelf, mapPut(active, cpid, acr_ws__makeWsconntrack(cfd, null, null)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperTrack")) {
    const cpid = __xar_msg.cpid;
    const writer = __xar_msg.writer;
    const reader = __xar_msg.reader;
    if (active.has(cpid)) {
      const tr = active.get(cpid);
      return acr_ws__wsReaperLoop(handler, opts, reaperSelf, mapPut(active, cpid, acr_ws__makeWsconntrack(acr_ws__wsconntrackCfd(tr), writer, reader)));
    } else {
      return acr_ws__wsReaperLoop(handler, opts, reaperSelf, active);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperClosed")) {
    const cpid = __xar_msg.cpid;
    return acr_ws__wsReaperLoop(handler, opts, reaperSelf, (active.has(cpid) ? mapDel(active, cpid) : active));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperStop")) {
    const replyTo = __xar_msg.replyTo;
    {
      const pending = acr_ws__wsReaperKillAll(active, mapKeys(active), acr_ws__makeWspendingdowns(new Map(), new Map(), new Map()));
      acr_ws__wsReaperAwaitDowns(pending, (sysTimeNs() + 2000000000n));
    }
    send(replyTo, AcrWs__WsReaperStopped(reaperSelf));
    return sym("stopped");
  }
  return acr_ws__wsReaperLoop(handler, opts, reaperSelf, active);
}

/** Supervised TCP accept loop forwarding each accepted socket to the WebSocket reaper. */
// local
/** @param {bigint} lfd @param {Pid<AcrWs__WsReaperMsg>} reaper @param {bigint} pollMs @caps (!io !actors) @returns {string} */
function acr_ws__wsAcceptLoop(lfd, reaper, pollMs) {
  const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
  if ((!(cfd === null))) {
    send(reaper, AcrWs__WsReaperAccept(cfd));
  }
  return acr_ws__wsAcceptLoop(lfd, reaper, pollMs);
}

/** Start a supervised green-actor WebSocket server on port (0 = ephemeral) with custom WsOpts. */
/** @template R @param {bigint} port @param {((a0: AcrWs__WsConn) => R)} handler @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors !e) @returns {(AcrWs__WsServer | null)} */
function acr_ws__acrWsServeOpts(port, handler, opts) {
  const lp = net.acrTcpListenOpt(port);
  if ((lp === null)) {
    return null;
  } else {
    const lfd = head(lp);
    const boundPort = tail(lp);
    const pollMs = acr_ws__wsoptsAcceptPollMs(opts);
    const reaper = spawn(
      (() => {
        return acr_ws__wsReaperLoop(handler, opts, self(), new Map());
      }),
      null
    );
    const specs = [
      sup.acrChildSpec(
        sym("ws-listener"),
        (() => {
          return acr_ws__wsAcceptLoop(lfd, reaper, pollMs);
        })
      )
    ];
    const supPid = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
    const _ready = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return sym("timeout");
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-ready")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, supPid)) {
            return sym("ok");
          }
        }
        return null;
      }
    })();
    return acr_ws__makeWsserver(lfd, boundPort, supPid, reaper);
  }
}

/** Start a supervised green-actor WebSocket server on port (0 = ephemeral) with default WsOpts. */
/** @template R @param {bigint} port @param {((a0: AcrWs__WsConn) => R)} handler @caps (!io !fs-ro !actors !e) @returns {(AcrWs__WsServer | null)} */
function acr_ws__acrWsServe(port, handler) {
  return acr_ws__acrWsServeOpts(port, handler, acr_ws__acrWsDefaultOpts());
}

/** Return the bound TCP port number of a running WebSocket server. */
/** @param {AcrWs__WsServer} srv @returns {bigint} */
function acr_ws__acrWsPort(srv) {
  return acr_ws__wsserverPort(srv);
}

/** Cleanly stop a running WebSocket server: stop supervisor, close listener socket, stop reaper. */
/** @param {AcrWs__WsServer} srv @caps (!io !actors) @returns {boolean} */
function acr_ws__acrWsStop(srv) {
  const supPid = acr_ws__wsserverSup(srv);
  const lfd = acr_ws__wsserverLfd(srv);
  const reaper = acr_ws__wsserverReaper(srv);
  const me = self();
  send(supPid, cons(sym("stop"), cons(me, null)));
  net.acrTcpClose(lfd);
  {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      sym("timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if (((isPair(__xar_m) && (head(__xar_m) === sym("sup-stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null))) &&
        ((p) => al_equal(p, supPid))(head(tail(__xar_m))))) {
        const p = head(tail(__xar_m));
        sym("ok");
      }
    }
  }
  send(reaper, AcrWs__WsReaperStop(me));
  {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      sym("timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReaperStopped") &&
        ((p) => al_equal(p, reaper))(__xar_m.from))) {
        const p = __xar_m.from;
        sym("ok");
      }
    }
  }
  return true;
}

/** Result of reading an HTTP Upgrade header block from a TLS stream; both carry the latest TLS state. */
/** @typedef {{ _tag: "AcrWs__WssTlsHdrOk", tconn: tls.Tlsconnection, block: string, rest: string } | { _tag: "AcrWs__WssTlsHdrErr", tconn: tls.Tlsconnection, tag: string, detail: string }} AcrWs__WssTlsHdr */
/** @param {tls.Tlsconnection} tconn @param {string} block @param {string} rest @returns {AcrWs__WssTlsHdr} */
function AcrWs__WssTlsHdrOk(tconn, block, rest) { return { _tag: "AcrWs__WssTlsHdrOk", tconn, block, rest }; }
/** @param {tls.Tlsconnection} tconn @param {string} tag @param {string} detail @returns {AcrWs__WssTlsHdr} */
function AcrWs__WssTlsHdrErr(tconn, tag, detail) { return { _tag: "AcrWs__WssTlsHdrErr", tconn, tag, detail }; }

/**
 * Result of parsing one WebSocket frame from buffered plaintext: bytes still needed past the offset,
 * a complete frame and the bytes it used, or a protocol error with its close code.
 */
/** @typedef {{ tag: "AcrWs__WssParseNeed", need: bigint } | { tag: "AcrWs__WssParseFrame", fin: boolean, opcode: bigint, payload: string, used: bigint } | { tag: "AcrWs__WssParseErr", code: bigint, detail: string }} AcrWs__WssParse */
/** @param {bigint} need @returns {AcrWs__WssParse} */
function AcrWs__WssParseNeed(need) { return { tag: "AcrWs__WssParseNeed", need }; }
/** @param {boolean} fin @param {bigint} opcode @param {string} payload @param {bigint} used @returns {AcrWs__WssParse} */
function AcrWs__WssParseFrame(fin, opcode, payload, used) { return { tag: "AcrWs__WssParseFrame", fin, opcode, payload, used }; }
/** @param {bigint} code @param {string} detail @returns {AcrWs__WssParse} */
function AcrWs__WssParseErr(code, detail) { return { tag: "AcrWs__WssParseErr", code, detail }; }

/** Messages accepted by a WSS TLS pump actor: credits returned by the reader as it consumes chunks. */
/** @typedef {{ tag: "AcrWs__WssPumpCredit", n: bigint }} AcrWs__WssPumpCmd */
/** @param {bigint} n @returns {AcrWs__WssPumpCmd} */
function AcrWs__WssPumpCredit(n) { return { tag: "AcrWs__WssPumpCredit", n }; }

/**
 * WSS reader buffering state: plaintext buf from off, unjoined chunks (newest first) with their byte
 * count, bytes needed for progress, fragmented-message reassembly, pump EOF / terminal flags, and the
 * auto-Pong window: whether a Pong awaits the writer's acknowledgement, and the latest unanswered Ping.
 */
class AcrWs__WssRd {
  constructor(buf, off, pend, pendLen, need, fragOp, fragLen, fragParts, fragCount, eof, closed, pongOut, pongPend) {
    this.buf = buf;
    this.off = off;
    this.pend = pend;
    this.pendLen = pendLen;
    this.need = need;
    this.fragOp = fragOp;
    this.fragLen = fragLen;
    this.fragParts = fragParts;
    this.fragCount = fragCount;
    this.eof = eof;
    this.closed = closed;
    this.pongOut = pongOut;
    this.pongPend = pongPend;
    Object.freeze(this);
  }
}

/** One reader step: the updated buffering state and the message to deliver (nil on timeout or EOF). */
class AcrWs__WssRdOut {
  constructor(st, msg) {
    this.st = st;
    this.msg = msg;
    Object.freeze(this);
  }
}

/** Extract the underlying TCP socket descriptor from a TLSConnection. */
// local
/** @param {tls.Tlsconnection} conn @returns {bigint} */
function acr_ws__wssTlsFd(conn) {
  const __xar_m = conn;
  if (false) {
    return f;
  }
  return null;
}

/**
 * Traffic secret protecting records this endpoint receives; it changes whenever the peer's KeyUpdate
 * is applied, which lets the pump notice an update the writer may owe.
 */
// local
/** @param {tls.Tlsconnection} conn @returns {string} */
function acr_ws__wssPeerSecret(conn) {
  const __xar_m = conn;
  if (false) {
    if (al_truthy(client)) {
      return sSecret;
    } else {
      return cSecret;
    }
  }
  return null;
}

/** True when the TLS state records that this endpoint owes the peer a KeyUpdate. */
// local
/** @param {tls.Tlsconnection} conn @returns {boolean} */
function acr_ws__wssUpdateOwedP(conn) {
  return tls.acrTlsUpdateOwed(conn);
}

/** Write complete plaintext data through TLS, returning the updated connection or nil (socket closed). */
// local
/** @param {tls.Tlsconnection} conn @param {string} data @caps !io @returns {(tls.Tlsconnection | null)} */
function acr_ws__wssTlsWriteAll(conn, data) {
  return tls.acrTlsWrite(conn, data);
}

/** Milliseconds left before an absolute deadline (at least 1 while time remains, 0 once expired). */
// local
/** @param {bigint} deadlineNs @caps !io @returns {bigint} */
function acr_ws__wssMsLeft(deadlineNs) {
  const left = (deadlineNs - sysTimeNs());
  if ((left <= 0n)) {
    return 0n;
  } else {
    return (al_div(left, 1000000n) + 1n);
  }
}

/** Absolute deadline for a relative timeout, or -1 for an infinite (negative) timeout. */
// local
/** @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_ws__wssDeadline(timeoutMs) {
  if ((timeoutMs < 0n)) {
    return -1n;
  } else {
    return (sysTimeNs() + (timeoutMs * 1000000n));
  }
}

/**
 * Read HTTP headers from TLS until "\r\n\r\n" (bounded by max-bytes and one absolute deadline). A nil
 * TLS read is terminal, so every error returns the latest state for the caller to close.
 */
// local
/** @param {tls.Tlsconnection} conn @param {string} buf @param {bigint} maxBytes @param {bigint} deadlineNs @param {bigint} scanFrom @param {bigint} emptyBudget @caps !io @returns {AcrWs__WssTlsHdr} */
function acr_ws__wssTlsReadHttpHdr(conn, buf, maxBytes, deadlineNs, scanFrom, emptyBudget) {
  const blen = al_len(buf);
  const idx = ((blen === 0n) ? -1n : stringFind(buf, "\r\n\r\n", scanFrom));
  if ((idx >= 0n)) {
    if ((idx > maxBytes)) {
      return AcrWs__WssTlsHdrErr(conn, sym("too-large"), "header too large");
    } else {
      const after = al_wrap((idx + 4n));
      return AcrWs__WssTlsHdrOk(conn, al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen)));
    }
  } else if ((blen >= al_wrap((maxBytes + 4n)))) {
    return AcrWs__WssTlsHdrErr(conn, sym("too-large"), "header too large");
  } else {
    const ms = acr_ws__wssMsLeft(deadlineNs);
    if ((ms <= 0n)) {
      return AcrWs__WssTlsHdrErr(conn, sym("timeout"), "header read timeout");
    } else {
      const rd = tls.acrTlsRead(conn, ms);
      if ((rd === null)) {
        return AcrWs__WssTlsHdrErr(conn, sym("eof"), "tls read failed");
      } else if ((!stringp(tail(rd)))) {
        return AcrWs__WssTlsHdrErr(head(rd), sym("eof"), "unexpected eof in headers");
      } else if ((al_len(tail(rd)) === 0n)) {
        if ((emptyBudget <= 0n)) {
          return AcrWs__WssTlsHdrErr(head(rd), sym("eof"), "empty record flood");
        } else {
          return acr_ws__wssTlsReadHttpHdr(head(rd), buf, maxBytes, deadlineNs, scanFrom, al_wrap((emptyBudget - 1n)));
        }
      } else {
        return acr_ws__wssTlsReadHttpHdr(head(rd), (buf + tail(rd)), maxBytes, deadlineNs, ((blen > 3n) ? al_wrap((blen - 3n)) : 0n), 32n);
      }
    }
  }
}

/** Finish parsing once header and payload length are known: wait for the whole frame, then unmask it. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} n @param {boolean} fin @param {bigint} opcode @param {boolean} masked @param {bigint} hlen @param {bigint} plen @returns {AcrWs__WssParse} */
function acr_ws__wssParseBody(buf, off, n, fin, opcode, masked, hlen, plen) {
  const mlen = (al_truthy(masked) ? 4n : 0n);
  const total = al_wrap((al_wrap((hlen + mlen)) + plen));
  if ((n < total)) {
    return AcrWs__WssParseNeed(total);
  } else {
    const pstart = al_wrap((off + al_wrap((hlen + mlen))));
    return AcrWs__WssParseFrame(
      fin,
      opcode,
      (
        al_truthy(masked)
          ? acr_ws__wsUnmask(buf, pstart, plen, al_wrap((off + hlen)))
          : al_sub(buf, pstart, al_wrap((pstart + plen)))
      ),
      total
    );
  }
}

/**
 * Parse and validate one RFC 6455 frame at buf[off..]: RSV, opcode, control-frame FIN and length,
 * mask direction, minimal length encoding, and max-frame-bytes, reporting errors as soon as known.
 */
// local
/** @param {string} buf @param {bigint} off @param {boolean} isClient @param {bigint} maxFrameBytes @returns {AcrWs__WssParse} */
function acr_ws__wssParseFrame(buf, off, isClient, maxFrameBytes) {
  const n = al_wrap((al_len(buf) - off));
  if ((n < 2n)) {
    return AcrWs__WssParseNeed(2n);
  } else {
    const b0 = al_at(buf, off);
    const b1 = al_at(buf, al_wrap((off + 1n)));
    const fin = al_bool((!((b0 & 128n) === 0n)));
    const rsv = (b0 & 112n);
    const opcode = (b0 & 15n);
    const masked = al_bool((!((b1 & 128n) === 0n)));
    const len7 = (b1 & 127n);
    const isCtrl = al_bool((opcode >= 8n));
    const hlen = ((len7 === 126n) ? 4n : ((len7 === 127n) ? 10n : 2n));
    if ((!(rsv === 0n))) {
      return AcrWs__WssParseErr(1002n, "non-zero RSV bits");
    } else if ((!al_truthy(acr_ws__wsValidOpcodeP(opcode)))) {
      return AcrWs__WssParseErr(1002n, "unsupported opcode");
    } else if ((al_truthy(isCtrl) && (!al_truthy(fin)))) {
      return AcrWs__WssParseErr(1002n, "fragmented control frame");
    } else if ((al_truthy(isCtrl) && (len7 > 125n))) {
      return AcrWs__WssParseErr(1002n, "control frame payload > 125");
    } else if (((!al_truthy(isClient)) && (!al_truthy(masked)))) {
      return AcrWs__WssParseErr(1002n, "unmasked client frame");
    } else if ((al_truthy(isClient) && al_truthy(masked))) {
      return AcrWs__WssParseErr(1002n, "masked server frame");
    } else if ((len7 <= 125n)) {
      if ((len7 > maxFrameBytes)) {
        return AcrWs__WssParseErr(1009n, "frame exceeds max-frame-bytes");
      } else {
        return acr_ws__wssParseBody(buf, off, n, fin, opcode, masked, 2n, len7);
      }
    } else if ((n < hlen)) {
      return AcrWs__WssParseNeed(hlen);
    } else if ((len7 === 126n)) {
      const plen = acr_ws__u16BeAt(buf, al_wrap((off + 2n)));
      if ((plen < 126n)) {
        return AcrWs__WssParseErr(1002n, "non-minimal 16-bit payload length");
      } else if ((plen > maxFrameBytes)) {
        return AcrWs__WssParseErr(1009n, "frame exceeds max-frame-bytes");
      } else {
        return acr_ws__wssParseBody(buf, off, n, fin, opcode, masked, 4n, plen);
      }
    } else {
      const hi = acr_ws__u32BeAt(buf, al_wrap((off + 2n)));
      const lo = acr_ws__u32BeAt(buf, al_wrap((off + 6n)));
      const maxHi = (maxFrameBytes >> 32n);
      const maxLo = (maxFrameBytes & 4294967295n);
      if ((!((hi & 2147483648n) === 0n))) {
        return AcrWs__WssParseErr(1002n, "64-bit payload length has MSB set");
      } else if (((hi === 0n) && (lo < 65536n))) {
        return AcrWs__WssParseErr(1002n, "non-minimal 64-bit payload length");
      } else if (((hi > maxHi) || ((hi === maxHi) && (lo > maxLo)))) {
        return AcrWs__WssParseErr(1009n, "frame exceeds max-frame-bytes");
      } else {
        return acr_ws__wssParseBody(buf, off, n, fin, opcode, masked, 10n, (al_wrap((hi << 32n)) | lo));
      }
    }
  }
}

/** Maximum frames (including empty continuations) in one fragmented message. */
// local
/** @returns {bigint} */
function acr_ws__wssMaxFragments() {
  return 65536n;
}

/** Plaintext chunks the pump may forward before it must wait for reader credit. */
// local
/** @returns {bigint} */
function acr_ws__wssPumpWindow() {
  return 16n;
}

/** Fresh reader state holding the plaintext left over from the HTTP upgrade. */
// local
/** @param {string} leftover @returns {AcrWs__WssRd} */
function acr_ws__wssRdInit(leftover) {
  return acr_ws__makeWssrd(leftover, 0n, null, 0n, 2n, 0n, 0n, null, 0n, null, null, null, null);
}

/** Copy a reader state with new buffer position, need, and fragment state. */
// local
/** @param {AcrWs__WssRd} st @param {string} buf @param {bigint} off @param {bigint} need @param {bigint} fragOp @param {bigint} fragLen @param {readonly string[]} fragParts @param {bigint} fragCount @returns {AcrWs__WssRd} */
function acr_ws__wssRdWith(st, buf, off, need, fragOp, fragLen, fragParts, fragCount) {
  return acr_ws__makeWssrd(
    buf,
    off,
    acr_ws__wssrdPend(st),
    acr_ws__wssrdPendLen(st),
    need,
    fragOp,
    fragLen,
    fragParts,
    fragCount,
    acr_ws__wssrdEof(st),
    acr_ws__wssrdClosed(st),
    acr_ws__wssrdPongOut(st),
    acr_ws__wssrdPongPend(st)
  );
}

/** Terminal reader state: every buffer released and further reads answered with nil. */
// local
/** @param {AcrWs__WssRd} st @returns {AcrWs__WssRd} */
function acr_ws__wssRdClosed(st) {
  return acr_ws__makeWssrd("", 0n, null, 0n, 2n, 0n, 0n, null, 0n, true, true, null, null);
}

/** Join pending chunks onto the unread tail of buf in one copy. */
// local
/** @param {AcrWs__WssRd} st @returns {AcrWs__WssRd} */
function acr_ws__wssRdCompact(st) {
  const buf = acr_ws__wssrdBuf(st);
  const tail_2 = al_sub(buf, acr_ws__wssrdOff(st), al_len(buf));
  return acr_ws__makeWssrd(
    bytesConcat(cons(tail_2, reverse(acr_ws__wssrdPend(st)))),
    0n,
    null,
    0n,
    acr_ws__wssrdNeed(st),
    acr_ws__wssrdFragOp(st),
    acr_ws__wssrdFragLen(st),
    acr_ws__wssrdFragParts(st),
    acr_ws__wssrdFragCount(st),
    acr_ws__wssrdEof(st),
    acr_ws__wssrdClosed(st),
    acr_ws__wssrdPongOut(st),
    acr_ws__wssrdPongPend(st)
  );
}

/** Queue one plaintext chunk from the pump without copying the buffer. */
// local
/** @param {AcrWs__WssRd} st @param {string} chunk @returns {AcrWs__WssRd} */
function acr_ws__wssRdAddChunk(st, chunk) {
  return acr_ws__makeWssrd(
    acr_ws__wssrdBuf(st),
    acr_ws__wssrdOff(st),
    cons(chunk, acr_ws__wssrdPend(st)),
    al_wrap((acr_ws__wssrdPendLen(st) + al_len(chunk))),
    acr_ws__wssrdNeed(st),
    acr_ws__wssrdFragOp(st),
    acr_ws__wssrdFragLen(st),
    acr_ws__wssrdFragParts(st),
    acr_ws__wssrdFragCount(st),
    acr_ws__wssrdEof(st),
    acr_ws__wssrdClosed(st),
    acr_ws__wssrdPongOut(st),
    acr_ws__wssrdPongPend(st)
  );
}

/** Record that the pump finished (TLS EOF, close_notify, or a terminal TLS error). */
// local
/** @param {AcrWs__WssRd} st @returns {AcrWs__WssRd} */
function acr_ws__wssRdSetEof(st) {
  return acr_ws__makeWssrd(
    acr_ws__wssrdBuf(st),
    acr_ws__wssrdOff(st),
    acr_ws__wssrdPend(st),
    acr_ws__wssrdPendLen(st),
    acr_ws__wssrdNeed(st),
    acr_ws__wssrdFragOp(st),
    acr_ws__wssrdFragLen(st),
    acr_ws__wssrdFragParts(st),
    acr_ws__wssrdFragCount(st),
    true,
    acr_ws__wssrdClosed(st),
    acr_ws__wssrdPongOut(st),
    acr_ws__wssrdPongPend(st)
  );
}

/** Copy a reader state with a new auto-Pong window (in-flight flag and pending Ping payload). */
// local
/** @param {AcrWs__WssRd} st @param {boolean} out @param {(string | null)} pending @returns {AcrWs__WssRd} */
function acr_ws__wssRdPong(st, out, pending) {
  return acr_ws__makeWssrd(
    acr_ws__wssrdBuf(st),
    acr_ws__wssrdOff(st),
    acr_ws__wssrdPend(st),
    acr_ws__wssrdPendLen(st),
    acr_ws__wssrdNeed(st),
    acr_ws__wssrdFragOp(st),
    acr_ws__wssrdFragLen(st),
    acr_ws__wssrdFragParts(st),
    acr_ws__wssrdFragCount(st),
    acr_ws__wssrdEof(st),
    acr_ws__wssrdClosed(st),
    out,
    pending
  );
}

/**
 * Queue a frame on the writer without waiting for its acknowledgement, so a backpressured writer cannot
 * stretch a receive past its deadline; the acknowledgement comes back to this reader.
 */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} opcode @param {string} payload @caps !actors @returns {boolean} */
function acr_ws__wssPostFrame(writer, opcode, payload) {
  const me = self();
  return send(writer, AcrWs__WsWriteFrame(me, opcode, true, payload));
}

/**
 * Answer a Ping. At most one Pong is in flight: while the writer has not acknowledged it, only the
 * latest Ping payload is remembered (RFC 6455 5.5.3), so a Ping flood cannot queue unbounded Pong
 * records on the writer or acknowledgements on this reader.
 */
// local
/** @param {AcrWs__WssRd} st @param {Pid<AcrWs__WsWriterCmd>} writer @param {string} payload @caps !actors @returns {AcrWs__WssRd} */
function acr_ws__wssRdQueuePong(st, writer, payload) {
  if (al_truthy(acr_ws__wssrdPongOut(st))) {
    return acr_ws__wssRdPong(st, true, payload);
  } else {
    acr_ws__wssPostFrame(writer, 10n, payload);
    return acr_ws__wssRdPong(st, true, null);
  }
}

/**
 * A writer acknowledgement retires the in-flight Pong: send the latest pending Ping's Pong, if any,
 * or leave the window empty. Terminal states ignore it (only the Close acknowledgement remains).
 */
// local
/** @param {AcrWs__WssRd} st @param {Pid<AcrWs__WsWriterCmd>} writer @caps !actors @returns {AcrWs__WssRd} */
function acr_ws__wssRdPongAcked(st, writer) {
  const pending = acr_ws__wssrdPongPend(st);
  if (al_truthy(acr_ws__wssrdClosed(st))) {
    return st;
  } else if ((pending === null)) {
    return acr_ws__wssRdPong(st, null, null);
  } else {
    acr_ws__wssPostFrame(writer, 10n, pending);
    return acr_ws__wssRdPong(st, true, null);
  }
}

/** Queue a Close frame (at most once per connection) on the writer, optionally closing the transport. */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} code @param {string} reason @param {boolean} shutdown @caps !actors @returns {boolean} */
function acr_ws__wssPostClose(writer, code, reason, shutdown) {
  const me = self();
  return send(writer, AcrWs__WsWriteClose(me, code, reason, shutdown));
}

/** Fail the connection with a protocol error: queue the Close and deliver a terminal 'error message. */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {bigint} code @param {string} detail @caps !actors @returns {AcrWs__WssRdOut} */
function acr_ws__wssRdFail(writer, code, detail) {
  acr_ws__wssPostClose(writer, code, detail, null);
  return acr_ws__makeWssrdout(
    acr_ws__wssRdClosed(acr_ws__wssRdInit("")),
    acr_ws__makeWsmessage(sym("error"), detail, code)
  );
}

/** Handle a validated peer Close frame: check status code and UTF-8 reason, echo Close, and finish. */
// local
/** @param {Pid<AcrWs__WsWriterCmd>} writer @param {string} payload @caps !actors @returns {AcrWs__WssRdOut} */
function acr_ws__wssRdCloseFrame(writer, payload) {
  const plen = al_len(payload);
  const done = acr_ws__wssRdClosed(acr_ws__wssRdInit(""));
  if ((plen === 0n)) {
    acr_ws__wssPostClose(writer, 0n, "", null);
    return acr_ws__makeWssrdout(done, acr_ws__makeWsmessage(sym("close"), "", 1005n));
  } else if ((plen === 1n)) {
    return acr_ws__wssRdFail(writer, 1002n, "invalid close payload length");
  } else {
    const code = acr_ws__u16BeAt(payload, 0n);
    const reason = ((plen > 2n) ? al_sub(payload, 2n, plen) : "");
    if ((!al_truthy(acr_ws__wsValidCloseCodeP(code)))) {
      return acr_ws__wssRdFail(writer, 1002n, "invalid close status code");
    } else if ((!al_truthy(acr_ws__wsValidUtf8P(reason)))) {
      return acr_ws__wssRdFail(writer, 1007n, "invalid UTF-8 in close reason");
    } else {
      acr_ws__wssPostClose(writer, code, reason, null);
      return acr_ws__makeWssrdout(done, acr_ws__makeWsmessage(sym("close"), reason, code));
    }
  }
}

/**
 * Wait (until the deadline, -1 = forever) for the pump's next chunk or EOF, returning credit for each
 * chunk consumed and retiring the in-flight Pong on each writer acknowledgement; on timeout the state is
 * returned with a nil message.
 */
// local
/** @param {AcrWs__WssRd} st @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @param {bigint} deadlineNs @caps (!io !actors) @returns {AcrWs__WssRdOut} */
function acr_ws__wssRdWait(st, isClient, maxFrameBytes, writer, pump, deadlineNs) {
  const ms = ((deadlineNs < 0n) ? -1n : acr_ws__wssMsLeft(deadlineNs));
  if ((ms === 0n)) {
    return acr_ws__makeWssrdout(st, null);
  } else if ((ms < 0n)) {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaderPumpData")) {
      const chunk = __xar_msg.chunk;
      if ((pump === null)) {
        null;
      } else {
        send(pump, AcrWs__WssPumpCredit(1n));
      }
      return acr_ws__wssRdNext(acr_ws__wssRdAddChunk(st, chunk), isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaderPumpEof")) {
      return acr_ws__wssRdNext(acr_ws__wssRdSetEof(st), isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteAck")) {
      return acr_ws__wssRdWait(acr_ws__wssRdPongAcked(st, writer), isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
    return null;
  } else {
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return acr_ws__makeWssrdout(st, null);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReaderPumpData")) {
        const chunk = __xar_m.chunk;
        if ((pump === null)) {
          null;
        } else {
          send(pump, AcrWs__WssPumpCredit(1n));
        }
        return acr_ws__wssRdNext(acr_ws__wssRdAddChunk(st, chunk), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsReaderPumpEof")) {
        return acr_ws__wssRdNext(acr_ws__wssRdSetEof(st), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WsWriteAck")) {
        return acr_ws__wssRdWait(acr_ws__wssRdPongAcked(st, writer), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      return null;
    }
  }
}

/**
 * Apply one parsed frame: answer Pings through the one-Pong window, deliver Pongs outside fragmentation,
 * finish on Close, and reassemble data/continuation frames with size, fragment-count, and UTF-8 checks.
 */
// local
/** @param {AcrWs__WssRd} st @param {boolean} fin @param {bigint} opcode @param {string} payload @param {bigint} used @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @param {bigint} deadlineNs @caps (!io !actors) @returns {AcrWs__WssRdOut} */
function acr_ws__wssRdFrame(st, fin, opcode, payload, used, isClient, maxFrameBytes, writer, pump, deadlineNs) {
  const fragOp = acr_ws__wssrdFragOp(st);
  const fragLen = acr_ws__wssrdFragLen(st);
  const parts = acr_ws__wssrdFragParts(st);
  const fcount = acr_ws__wssrdFragCount(st);
  const buf = acr_ws__wssrdBuf(st);
  const off1 = al_wrap((acr_ws__wssrdOff(st) + used));
  const plen = al_len(payload);
  if ((opcode === 9n)) {
    return acr_ws__wssRdNext(acr_ws__wssRdQueuePong(acr_ws__wssRdWith(st, buf, off1, 2n, fragOp, fragLen, parts, fcount), writer, payload), isClient, maxFrameBytes, writer, pump, deadlineNs);
  } else if ((opcode === 10n)) {
    const st1 = acr_ws__wssRdWith(st, buf, off1, 2n, fragOp, fragLen, parts, fcount);
    if ((fragOp > 0n)) {
      return acr_ws__wssRdNext(st1, isClient, maxFrameBytes, writer, pump, deadlineNs);
    } else {
      return acr_ws__makeWssrdout(st1, acr_ws__makeWsmessage(sym("pong"), payload, 0n));
    }
  } else if ((opcode === 8n)) {
    return acr_ws__wssRdCloseFrame(writer, payload);
  } else if ((opcode === 0n)) {
    if ((fragOp === 0n)) {
      return acr_ws__wssRdFail(writer, 1002n, "unexpected continuation frame");
    } else if ((plen > al_wrap((maxFrameBytes - fragLen)))) {
      return acr_ws__wssRdFail(writer, 1009n, "fragmented message exceeds max-frame-bytes");
    } else if ((fcount >= acr_ws__wssMaxFragments())) {
      return acr_ws__wssRdFail(writer, 1009n, "fragmented message has too many frames");
    } else if (al_truthy(fin)) {
      const full = bytesConcat(reverse(((plen === 0n) ? parts : cons(payload, parts))));
      if (((fragOp === 1n) && (!al_truthy(acr_ws__wsValidUtf8P(full))))) {
        return acr_ws__wssRdFail(writer, 1007n, "invalid UTF-8 in text message");
      } else {
        return acr_ws__makeWssrdout(
          acr_ws__wssRdWith(st, buf, off1, 2n, 0n, 0n, null, 0n),
          acr_ws__makeWsmessage(((fragOp === 1n) ? sym("text") : sym("binary")), full, 0n)
        );
      }
    } else {
      return acr_ws__wssRdNext(acr_ws__wssRdWith(st, buf, off1, 2n, fragOp, al_wrap((fragLen + plen)), ((plen === 0n) ? parts : cons(payload, parts)), al_wrap((fcount + 1n))), isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
  } else if ((fragOp > 0n)) {
    return acr_ws__wssRdFail(writer, 1002n, "data frame interleaved in fragmented message");
  } else if (al_truthy(fin)) {
    if (((opcode === 1n) && (!al_truthy(acr_ws__wsValidUtf8P(payload))))) {
      return acr_ws__wssRdFail(writer, 1007n, "invalid UTF-8 in text frame");
    } else {
      return acr_ws__makeWssrdout(
        acr_ws__wssRdWith(st, buf, off1, 2n, 0n, 0n, null, 0n),
        acr_ws__makeWsmessage(((opcode === 1n) ? sym("text") : sym("binary")), payload, 0n)
      );
    }
  } else {
    return acr_ws__wssRdNext(acr_ws__wssRdWith(st, buf, off1, 2n, opcode, plen, ((plen === 0n) ? null : [payload]), 1n), isClient, maxFrameBytes, writer, pump, deadlineNs);
  }
}

/**
 * Produce the next complete message from buffered plaintext, pulling pump chunks until the deadline.
 * Pending chunks are joined only once enough bytes for the next parse step have arrived.
 */
// local
/** @param {AcrWs__WssRd} st @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @param {bigint} deadlineNs @caps (!io !actors) @returns {AcrWs__WssRdOut} */
function acr_ws__wssRdNext(st, isClient, maxFrameBytes, writer, pump, deadlineNs) {
  const avail = al_wrap((al_wrap((al_len(acr_ws__wssrdBuf(st)) - acr_ws__wssrdOff(st))) + acr_ws__wssrdPendLen(st)));
  if (al_truthy(acr_ws__wssrdClosed(st))) {
    return acr_ws__makeWssrdout(st, null);
  } else if (((!(acr_ws__wssrdPend(st) === null)) && (avail >= acr_ws__wssrdNeed(st)))) {
    return acr_ws__wssRdNext(acr_ws__wssRdCompact(st), isClient, maxFrameBytes, writer, pump, deadlineNs);
  } else {
    const __xar_m = acr_ws__wssParseFrame(acr_ws__wssrdBuf(st), acr_ws__wssrdOff(st), isClient, maxFrameBytes);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WssParseErr")) {
      const code = __xar_m.code;
      const detail = __xar_m.detail;
      return acr_ws__wssRdFail(writer, code, detail);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WssParseFrame")) {
      const fin = __xar_m.fin;
      const opcode = __xar_m.opcode;
      const payload = __xar_m.payload;
      const used = __xar_m.used;
      return acr_ws__wssRdFrame(st, fin, opcode, payload, used, isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WssParseNeed")) {
      const k = __xar_m.need;
      const st1 = acr_ws__wssRdWith(st, acr_ws__wssrdBuf(st), acr_ws__wssrdOff(st), k, acr_ws__wssrdFragOp(st), acr_ws__wssrdFragLen(st), acr_ws__wssrdFragParts(st), acr_ws__wssrdFragCount(st));
      if (((!(acr_ws__wssrdPend(st) === null)) && (avail >= k))) {
        return acr_ws__wssRdNext(acr_ws__wssRdCompact(st1), isClient, maxFrameBytes, writer, pump, deadlineNs);
      } else if (al_truthy(acr_ws__wssrdEof(st))) {
        return acr_ws__makeWssrdout(acr_ws__wssRdClosed(st), null);
      } else {
        return acr_ws__wssRdWait(st1, isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
    }
    return null;
  }
}

/**
 * After the peer's Close was requested, keep reading (discarding in-flight data and Pongs) until the
 * peer's Close, a protocol error, EOF, or the shared deadline.
 */
// local
/** @param {AcrWs__WssRd} st @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @param {bigint} deadlineNs @caps (!io !actors) @returns {(AcrWs__WsMessage | null)} */
function acr_ws__wssRdDrain(st, isClient, maxFrameBytes, writer, pump, deadlineNs) {
  const out = acr_ws__wssRdNext(st, isClient, maxFrameBytes, writer, pump, deadlineNs);
  const msg = acr_ws__wssrdoutMsg(out);
  const st1 = acr_ws__wssrdoutSt(out);
  if (((msg === null) || al_truthy(acr_ws__wssrdClosed(st1)))) {
    return msg;
  } else if ((al_eq(acr_ws__wsmessageKind(msg), sym("close")) ||
    al_eq(acr_ws__wsmessageKind(msg), sym("error")))) {
    return msg;
  } else {
    return acr_ws__wssRdDrain(st1, isClient, maxFrameBytes, writer, pump, deadlineNs);
  }
}

/**
 * Collect returned credits without blocking, then block for credit while the window is full; a dead
 * reader never returns credit, but its link then kills the pump.
 */
// local
/** @param {bigint} inflight @caps !actors @returns {bigint} */
function acr_ws__wssPumpCredits(inflight) {
  if ((inflight >= acr_ws__wssPumpWindow())) {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WssPumpCredit")) {
      const n = __xar_msg.n;
      return acr_ws__wssPumpCredits(al_wrap((inflight - n)));
    }
    return null;
  } else {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return inflight;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrWs__WssPumpCredit")) {
        const n = __xar_m.n;
        return acr_ws__wssPumpCredits(al_wrap((inflight - n)));
      }
      return null;
    }
  }
}

/**
 * TLS receive pump: reads with no timeout and forwards plaintext to the reader. It never retries a nil
 * read (terminal), and when a peer KeyUpdate leaves this side owing one it tells the writer before
 * forwarding the data that followed, so replies to that data go out under the updated keys.
 */
// local
/** @param {tls.Tlsconnection} conn @param {Pid<AcrWs__WsReaderCmd>} reader @param {Pid<AcrWs__WsWriterCmd>} writer @param {string} peerSecret @param {bigint} inflight @caps (!io !actors) @returns {string} */
function acr_ws__wssPumpLoop(conn, reader, writer, peerSecret, inflight) {
  const credit = acr_ws__wssPumpCredits(inflight);
  const rd = tls.acrTlsRead(conn, -1n);
  if ((rd === null)) {
    send(reader, AcrWs__WsReaderPumpEof());
    return sym("tls-error");
  } else if ((!stringp(tail(rd)))) {
    send(reader, AcrWs__WsReaderPumpEof());
    return sym("close-notify");
  } else {
    const c1 = head(rd);
    const chunk = tail(rd);
    const sec1 = acr_ws__wssPeerSecret(c1);
    if ((al_truthy(acr_ws__wssUpdateOwedP(c1)) && (!(al_equal(sec1, peerSecret))))) {
      send(writer, AcrWs__WsWriteKeyUpdate());
    }
    if ((al_len(chunk) === 0n)) {
      return acr_ws__wssPumpLoop(c1, reader, writer, sec1, credit);
    } else {
      send(reader, AcrWs__WsReaderPumpData(chunk));
      return acr_ws__wssPumpLoop(c1, reader, writer, sec1, al_wrap((credit + 1n)));
    }
  }
}

/**
 * Dedicated WSS writer actor serializing outgoing frames through TLS (never reuses AEAD nonces). It
 * also answers a KeyUpdate the peer requested and sends close_notify with its latest state.
 */
// local
/** @param {(tls.Tlsconnection | null)} conn @param {boolean} isClient @param {boolean} closeSent @param {boolean} connClosed @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !fs-ro !actors) @returns {string} */
function acr_ws__wssWriterLoop(conn, isClient, closeSent, connClosed, owner) {
  const wself = self();
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if (((!(owner === null)) && al_equal(p, owner))) {
      if ((al_eq(reason, sym("normal")) && (!al_truthy(connClosed)) && (!(conn === null)))) {
        tls.acrTlsClose(conn);
      }
      return sym("owner-down");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteFrame")) {
    const replyTo = __xar_msg.replyTo;
    const opcode = __xar_msg.opcode;
    const fin = __xar_msg.fin;
    const payload = __xar_msg.payload;
    if ((al_truthy(closeSent) || al_truthy(connClosed) || (conn === null))) {
      send(replyTo, AcrWs__WsWriteAck(wself, null, true));
      return acr_ws__wssWriterLoop(conn, isClient, closeSent, connClosed, owner);
    } else {
      const mask4 = (al_truthy(isClient) ? acr_ws__acrWsRandBytes(4n) : "");
      const wire = acr_ws__encodeWsFrame(opcode, fin, isClient, mask4, payload);
      const c1 = acr_ws__wssTlsWriteAll(conn, wire);
      const ok = al_bool((!(c1 === null)));
      send(replyTo, AcrWs__WsWriteAck(wself, ok, null));
      return acr_ws__wssWriterLoop((al_truthy(ok) ? c1 : conn), isClient, closeSent, al_bool((!al_truthy(ok))), owner);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteKeyUpdate")) {
    if ((al_truthy(connClosed) || (conn === null))) {
      return acr_ws__wssWriterLoop(conn, isClient, closeSent, connClosed, owner);
    } else {
      const c1 = tls.acrTlsKeyUpdate(conn, null);
      return acr_ws__wssWriterLoop(((c1 === null) ? conn : c1), isClient, closeSent, al_bool((c1 === null)), owner);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteClose")) {
    const replyTo = __xar_msg.replyTo;
    const code = __xar_msg.code;
    const reason = __xar_msg.reason;
    const shutdownFd = __xar_msg.shutdownFd;
    const already = closeSent;
    const c1 = (
      (al_truthy(closeSent) || al_truthy(connClosed) || (conn === null))
        ? conn
        : (() => {
          const payload = acr_ws__encodeClosePayload(code, reason);
          const mask4 = (al_truthy(isClient) ? acr_ws__acrWsRandBytes(4n) : "");
          const wire = acr_ws__encodeWsFrame(8n, true, isClient, mask4, payload);
          return acr_ws__wssTlsWriteAll(conn, wire);
        })()
    );
    const ok = (
      al_truthy(closeSent)
        ? closeSent
        : (al_truthy(connClosed) ? connClosed : (al_bool((conn === null)) || al_bool((!(c1 === null)))))
    );
    const writeFailed = (
      al_bool((!al_truthy(closeSent))) &&
      (al_bool((!al_truthy(connClosed))) && (al_bool((!(conn === null))) && al_bool((c1 === null))))
    );
    const alreadyClosed = (al_truthy(connClosed) ? connClosed : writeFailed);
    const _cl = (
      (al_truthy(shutdownFd) && (!al_truthy(alreadyClosed)) && (!(c1 === null)))
        ? tls.acrTlsClose(c1)
        : null
    );
    const nextClosed = (al_truthy(alreadyClosed) ? alreadyClosed : shutdownFd);
    send(replyTo, AcrWs__WsWriteAck(wself, ok, already));
    return acr_ws__wssWriterLoop(((c1 === null) ? conn : c1), isClient, true, nextClosed, owner);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriterStop")) {
    const replyTo = __xar_msg.replyTo;
    if (((!al_truthy(connClosed)) && (!(conn === null)))) {
      tls.acrTlsClose(conn);
    }
    send(replyTo, AcrWs__WsWriteAck(wself, true, true));
    return sym("stopped");
  }
  return acr_ws__wssWriterLoop(conn, isClient, closeSent, connClosed, owner);
}

/**
 * Unlink (so its death cannot propagate back to the reader), kill the pump if still running, and wait
 * briefly for its 'down so it is gone before the writer closes the socket.
 */
// local
/** @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @caps !actors @returns {boolean} */
function acr_ws__wssStopPump(pump) {
  if ((pump === null)) {
    return true;
  } else {
    sup.unlink(pump);
    monitor(pump);
    sup.exitActor(pump, sym("kill"));
    const __xar_msg = recvTimeout(1000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        if (al_equal(p, pump)) {
          return true;
        }
      }
      return null;
    }
  }
}

/**
 * React to the reader reaching a terminal state: stop the pump, and on a client (which has no owning
 * connection actor) ask the writer to close the transport so a dropped handle leaks nothing.
 */
// local
/** @param {boolean} isClient @param {Pid<AcrWs__WsWriterCmd>} writer @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps !actors @returns {boolean} */
function acr_ws__wssRdTerminal(isClient, writer, pump, owner) {
  acr_ws__wssStopPump(pump);
  if ((al_truthy(isClient) && (owner === null))) {
    return acr_ws__wssPostClose(writer, 0n, "", true);
  } else {
    return null;
  }
}

/**
 * Dedicated WSS reader actor: owns buffered plaintext and reassembly state, answers each request by its
 * deadline, and leaves pump chunks in its mailbox between requests (preserving TLS backpressure).
 */
// local
/** @param {AcrWs__WssRd} st @param {boolean} isClient @param {bigint} maxFrameBytes @param {Pid<AcrWs__WsWriterCmd>} writer @param {(Pid<AcrWs__WssPumpCmd> | null)} pump @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !actors) @returns {string} */
function acr_ws__wssReaderLoop(st, isClient, maxFrameBytes, writer, pump, owner) {
  const rself = self();
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const p = head(tail(__xar_msg));
    if (((!(owner === null)) && al_equal(p, owner))) {
      acr_ws__wssStopPump(pump);
      return sym("owner-down");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReadMsg")) {
    const replyTo = __xar_msg.replyTo;
    const timeoutMs = __xar_msg.timeoutMs;
    const out = acr_ws__wssRdNext(st, isClient, maxFrameBytes, writer, pump, acr_ws__wssDeadline(timeoutMs));
    const st1 = acr_ws__wssrdoutSt(out);
    const nowClosed = (al_truthy(acr_ws__wssrdClosed(st1)) ? al_bool((!al_truthy(acr_ws__wssrdClosed(st)))) : null);
    if (al_truthy(nowClosed)) {
      acr_ws__wssRdTerminal(isClient, writer, pump, owner);
    }
    send(replyTo, AcrWs__WsReadAns(rself, acr_ws__wssrdoutMsg(out)));
    return acr_ws__wssReaderLoop(st1, isClient, maxFrameBytes, writer, (al_truthy(acr_ws__wssrdClosed(st1)) ? null : pump), owner);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaderDrainClose")) {
    const replyTo = __xar_msg.replyTo;
    const timeoutMs = __xar_msg.timeoutMs;
    const msg = (
      al_truthy(acr_ws__wssrdClosed(st))
        ? null
        : acr_ws__wssRdDrain(st, isClient, maxFrameBytes, writer, pump, acr_ws__wssDeadline(timeoutMs))
    );
    acr_ws__wssStopPump(pump);
    send(replyTo, AcrWs__WsReadAns(rself, msg));
    return sym("stopped");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaderStop")) {
    const replyTo = __xar_msg.replyTo;
    acr_ws__wssStopPump(pump);
    send(replyTo, AcrWs__WsReadAns(rself, null));
    return sym("stopped");
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsWriteAck")) {
    return acr_ws__wssReaderLoop(acr_ws__wssRdPongAcked(st, writer), isClient, maxFrameBytes, writer, pump, owner);
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    return acr_ws__wssReaderLoop(st, isClient, maxFrameBytes, writer, pump, owner);
  }
  return null;
}

/**
 * Construct a WsConn for WSS: the writer gets the sending half of the TLS state and the reader spawns a
 * linked pump with the receiving half (so killing the reader also stops the pump).
 */
// local
/** @param {tls.Tlsconnection} conn @param {boolean} isClient @param {AcrWs__WsOpts} opts @param {string} leftover @param {string} path @param {ReadonlyMap<string, string>} headers @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !fs-ro !actors) @returns {AcrWs__WsConn} */
function acr_ws__wssMakeConn(conn, isClient, opts, leftover, path, headers, owner) {
  const maxFb = acr_ws__wsoptsMaxFrameBytes(opts);
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const fd = acr_ws__wssTlsFd(conn);
  const writer = spawn(
    (() => {
      if ((!(owner === null))) {
        monitor(owner);
      }
      return acr_ws__wssWriterLoop(conn, isClient, null, null, owner);
    }),
    null
  );
  const reader = spawn(
    (() => {
      if ((!(owner === null))) {
        monitor(owner);
      }
      const rself = self();
      const pump = spawn(
        (() => {
          sup.link(rself);
          return acr_ws__wssPumpLoop(conn, rself, writer, acr_ws__wssPeerSecret(conn), 0n);
        }),
        null
      );
      return acr_ws__wssReaderLoop(acr_ws__wssRdInit(leftover), isClient, maxFb, writer, pump, owner);
    }),
    null
  );
  return acr_ws__makeWsconn(fd, isClient, maxFb, rdTmo, writer, reader, path, headers);
}

/**
 * Send an HTTP rejection over TLS, then close with the state returned by that write (never an older
 * one, so close_notify cannot reuse the response's AEAD nonce); a nil write already closed the socket.
 */
// local
/** @param {tls.Tlsconnection} conn @param {string} wire @caps !io @returns {boolean} */
function acr_ws__wssReject(conn, wire) {
  const c1 = acr_ws__wssTlsWriteAll(conn, wire);
  if ((c1 === null)) {
    return null;
  } else {
    return tls.acrTlsClose(c1);
  }
}

/**
 * Perform HTTP/1.1 WebSocket Upgrade over an accepted TLS 1.3 connection. On any failure the TLS
 * connection is closed here with its latest state and nil returned; the caller must not close it again.
 */
// local
/** @param {tls.Tlsconnection} tlsConn @param {AcrWs__WsOpts} opts @param {(Pid<AcrWs__WsConnReply> | null)} owner @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__wssUpgradeImpl(tlsConn, opts, owner) {
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const __xar_m = acr_ws__wssTlsReadHttpHdr(tlsConn, "", 16384n, acr_ws__wssDeadline(((rdTmo > 0n) ? rdTmo : 15000n)), 0n, 32n);
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WssTlsHdrErr")) {
    const c1 = __xar_m.tconn;
    tls.acrTlsClose(c1);
    return null;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WssTlsHdrOk")) {
    const c1 = __xar_m.tconn;
    const block = __xar_m.block;
    const rest = __xar_m.rest;
    const blen = al_len(block);
    const firstCrlf = stringFind(block, "\r\n", 0n);
    const rline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
    const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
    const path = (al_truthy(acr_ws__headFramingOkP(block)) ? acr_ws__parseWsReqLine(rline) : null);
    const hdrs = ((path === null) ? null : acr_ws__parseHeadersLoop(block, hdrStart, blen, new Map()));
    if (((path === null) || (hdrs === null))) {
      acr_ws__wssReject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
      return null;
    } else if ((!(al_equal(al_map_get_or(hdrs, "sec-websocket-version", ""), "13")))) {
      acr_ws__wssReject(c1, ("HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n" + "Content-Length: 0\r\nConnection: close\r\n\r\n"));
      return null;
    } else if ((!(al_truthy(acr_ws__wsValidHostP(al_map_get_or(hdrs, "host", ""))) &&
      al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
      al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
      al_truthy(acr_ws__wsValidClientKeyP(al_map_get_or(hdrs, "sec-websocket-key", "")))))) {
      acr_ws__wssReject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
      return null;
    } else {
      const accept = acr_ws__acrWsAcceptKey(hdrs.get("sec-websocket-key"));
      const resp = ("HTTP/1.1 101 Switching Protocols\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Accept: " + accept + "\r\n\r\n");
      const c2 = acr_ws__wssTlsWriteAll(c1, resp);
      if ((c2 === null)) {
        return null;
      } else {
        return acr_ws__wssMakeConn(c2, null, opts, rest, path, hdrs, owner);
      }
    }
  }
  return null;
}

/**
 * Complete client-side HTTP/1.1 WebSocket Upgrade over an established TLS 1.3 connection, closing the
 * TLS connection with its latest state on any failure.
 */
// local
/** @param {tls.Tlsconnection} tlsConn @param {string} host @param {bigint} port @param {string} reqPath @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__wssClientUpgrade(tlsConn, host, port, reqPath, opts) {
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const nonce16 = acr_ws__acrWsRandBytes(16n);
  const wsKey = acr_ws__acrWsBase64Encode(nonce16);
  const expectedAccept = acr_ws__acrWsAcceptKey(wsKey);
  const req = ("GET " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + ":" + al_str(port) + "\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Key: " + wsKey + "\r\n" + "Sec-WebSocket-Version: 13\r\n\r\n");
  const c1 = acr_ws__wssTlsWriteAll(tlsConn, req);
  if ((c1 === null)) {
    return null;
  } else {
    const __xar_m = acr_ws__wssTlsReadHttpHdr(c1, "", 16384n, acr_ws__wssDeadline(((rdTmo > 0n) ? rdTmo : 15000n)), 0n, 32n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WssTlsHdrErr")) {
      const c2 = __xar_m.tconn;
      tls.acrTlsClose(c2);
      return null;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrWs__WssTlsHdrOk")) {
      const c2 = __xar_m.tconn;
      const block = __xar_m.block;
      const rest = __xar_m.rest;
      const blen = al_len(block);
      const firstCrlf = stringFind(block, "\r\n", 0n);
      const sline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
      const hdrs = (
        (al_truthy(acr_ws__headFramingOkP(block)) && al_truthy(acr_ws__wsStatus101P(sline)))
          ? acr_ws__parseHeadersLoop(block, hdrStart, blen, new Map())
          : null
      );
      if (((!(hdrs === null)) &&
        al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
        al_truthy(acr_ws__headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
        (!hdrs.has("sec-websocket-protocol")) &&
        (!hdrs.has("sec-websocket-extensions")) &&
        al_truthy(acr_ws__bytesCtEq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expectedAccept)))) {
        return acr_ws__wssMakeConn(c2, true, opts, rest, reqPath, hdrs, null);
      } else {
        tls.acrTlsClose(c2);
        return null;
      }
    }
    return null;
  }
}

/** Connect as a WSS client with Ed25519 public key pinning. */
/** @param {string} host @param {bigint} port @param {string} path @param {string} expectedPub @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__acrWssConnectPinned(host, port, path, expectedPub, opts) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  if ((!(al_truthy(acr_ws__wireAtomP(host)) && al_truthy(acr_ws__wireAtomP(reqPath))))) {
    return null;
  } else {
    const tlsConn = tls.acrTlsConnectPinned(host, port, expectedPub, rdTmo);
    if ((tlsConn === null)) {
      return null;
    } else {
      return acr_ws__wssClientUpgrade(tlsConn, host, port, reqPath, opts);
    }
  }
}

/** Connect as a WSS client with CA-based certificate validation. */
/** @param {string} host @param {bigint} port @param {string} sni @param {string} path @param {string} caPemOrPath @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors) @returns {(AcrWs__WsConn | null)} */
function acr_ws__acrWssConnectCa(host, port, sni, path, caPemOrPath, opts) {
  const reqPath = ((al_len(path) > 0n) ? path : "/");
  if ((!(al_truthy(acr_ws__wireAtomP(host)) && al_truthy(acr_ws__wireAtomP(reqPath))))) {
    return null;
  } else {
    const tlsConn = tls.acrTlsConnectCa(host, port, sni, caPemOrPath);
    if ((tlsConn === null)) {
      return null;
    } else {
      return acr_ws__wssClientUpgrade(tlsConn, host, port, reqPath, opts);
    }
  }
}

/**
 * Per-connection WSS green actor: runs the TLS handshake on the raw socket the reaper already tracks
 * (so a stalled client blocks only itself and is closed on stop), then upgrades and runs the handler.
 */
// local
/** @template R @param {bigint} cfd @param {string} certDer @param {string} privSeed @param {((a0: AcrWs__WsConn) => R)} handler @param {AcrWs__WsOpts} opts @param {Pid<AcrWs__WsReaperMsg>} reaper @caps (!io !fs-ro !actors !e) @returns {string} */
function acr_ws__wssConnActor(cfd, certDer, privSeed, handler, opts, reaper) {
  const rdTmo = acr_ws__wsoptsReadTimeoutMs(opts);
  const tlsConn = tls.acrTlsAcceptFd(cfd, certDer, privSeed, ((rdTmo > 0n) ? rdTmo : 15000n));
  if ((tlsConn === null)) {
    send(reaper, AcrWs__WsReaperClosed(self()));
    return sym("bad-handshake");
  } else {
    const wsConn = acr_ws__wssUpgradeImpl(tlsConn, opts, self());
    if ((wsConn === null)) {
      send(reaper, AcrWs__WsReaperClosed(self()));
      return sym("bad-upgrade");
    } else {
      send(
        reaper,
        AcrWs__WsReaperTrack(self(), acr_ws__wsconnWriter(wsConn), acr_ws__wsconnReader(wsConn))
      );
      handler(wsConn);
      acr_ws__acrWsClose(wsConn, 1000n, "");
      send(reaper, AcrWs__WsReaperClosed(self()));
      return sym("ok");
    }
  }
}

/**
 * WSS reaper: takes ownership of each accepted socket before its handshake, spawns its connection
 * actor, and closes sockets / kills helpers of crashed or (on stop) still-running connections.
 */
// local
/** @template R @param {string} certDer @param {string} privSeed @param {((a0: AcrWs__WsConn) => R)} handler @param {AcrWs__WsOpts} opts @param {Pid<AcrWs__WsReaperMsg>} reaperSelf @param {ReadonlyMap<Pid<AcrWs__WsConnReply>, AcrWs__WsConnTrack>} active @caps (!io !fs-ro !actors !e) @returns {string} */
function acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active) {
  const __xar_msg = recv(); // recv-match
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const cpid = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    if ((al_truthy(pidp(cpid)) && active.has(cpid))) {
      if ((!(al_eq(reason, sym("normal"))))) {
        acr_ws__wsReaperCleanup(active.get(cpid));
      }
      return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, mapDel(active, cpid));
    } else {
      return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperAccept")) {
    const cfd = __xar_msg.cfd;
    const cpid = spawn(
      (() => {
        return acr_ws__wssConnActor(cfd, certDer, privSeed, handler, opts, reaperSelf);
      }),
      null
    );
    monitor(cpid);
    return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, mapPut(active, cpid, acr_ws__makeWsconntrack(cfd, null, null)));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperTrack")) {
    const cpid = __xar_msg.cpid;
    const writer = __xar_msg.writer;
    const reader = __xar_msg.reader;
    if (active.has(cpid)) {
      const tr = active.get(cpid);
      return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, mapPut(active, cpid, acr_ws__makeWsconntrack(acr_ws__wsconntrackCfd(tr), writer, reader)));
    } else {
      return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperClosed")) {
    const cpid = __xar_msg.cpid;
    return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, (active.has(cpid) ? mapDel(active, cpid) : active));
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrWs__WsReaperStop")) {
    const replyTo = __xar_msg.replyTo;
    {
      const pending = acr_ws__wsReaperKillAll(active, mapKeys(active), acr_ws__makeWspendingdowns(new Map(), new Map(), new Map()));
      acr_ws__wsReaperAwaitDowns(pending, (sysTimeNs() + 2000000000n));
    }
    send(replyTo, AcrWs__WsReaperStopped(reaperSelf));
    return sym("stopped");
  }
  return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active);
}

/**
 * Start a supervised green-actor WSS server on port (0 = ephemeral) with custom WsOpts. The accept loop
 * only accepts raw TCP (polling every accept-poll-ms); each TLS handshake runs in its own actor, bounded
 * by read-timeout-ms (15 s when <= 0). TLS record writes use acr_tls's fixed per-record write timeout.
 */
/** @template R @param {bigint} port @param {string} certDer @param {string} privSeed @param {((a0: AcrWs__WsConn) => R)} handler @param {AcrWs__WsOpts} opts @caps (!io !fs-ro !actors !e) @returns {(AcrWs__WsServer | null)} */
function acr_ws__acrWssServeOpts(port, certDer, privSeed, handler, opts) {
  const lp = net.acrTcpListenOpt(port);
  if ((lp === null)) {
    return null;
  } else {
    const lfd = head(lp);
    const boundPort = tail(lp);
    const pollMs = acr_ws__wsoptsAcceptPollMs(opts);
    const reaper = spawn(
      (() => {
        return acr_ws__wssReaperLoop(certDer, privSeed, handler, opts, self(), new Map());
      }),
      null
    );
    const specs = [
      sup.acrChildSpec(
        sym("wss-listener"),
        (() => {
          return acr_ws__wsAcceptLoop(lfd, reaper, pollMs);
        })
      )
    ];
    const supPid = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
    const _ready = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        return sym("timeout");
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("sup-ready")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, supPid)) {
            return sym("ok");
          }
        }
        return null;
      }
    })();
    return acr_ws__makeWsserver(lfd, boundPort, supPid, reaper);
  }
}

/** Start a supervised green-actor WSS server on port (0 = ephemeral) with default WsOpts. */
/** @template R @param {bigint} port @param {string} certDer @param {string} privSeed @param {((a0: AcrWs__WsConn) => R)} handler @caps (!io !fs-ro !actors !e) @returns {(AcrWs__WsServer | null)} */
function acr_ws__acrWssServe(port, certDer, privSeed, handler) {
  return acr_ws__acrWssServeOpts(port, certDer, privSeed, handler, acr_ws__acrWsDefaultOpts());
}

