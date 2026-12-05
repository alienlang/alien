// [Alien pure view (ts) | 151 fns, 21 structs | 73 effectful]
// effects: spawn=9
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

import * as sup from "./acr_supervisor";

import * as tls from "./acr_tls";

export namespace acr_ws {
  // export: wsconn, wsmessage, wsserver, wsopts, make-wsopts, wsopts-max-frame-bytes, wsopts-read-timeout-ms, wsopts-write-timeout-ms, wsopts-accept-poll-ms, wsmessage-kind, wsmessage-data, wsmessage-code, wsconn-path, wsconn-headers, wsconn-is-client, wsconn-max-frame-bytes, acr-ws-sha1, acr-ws-base64-encode, acr-ws-accept-key, acr-ws-rand-bytes, acr-ws-default-opts, acr-ws-upgrade, acr-ws-serve-opts, acr-ws-serve, acr-ws-port, acr-ws-stop, acr-ws-connect-opts, acr-ws-connect, acr-ws-send-text, acr-ws-send-binary, acr-ws-send-fragment, acr-ws-ping, acr-ws-recv, acr-ws-recv-timeout, acr-ws-close, acr-wss-serve, acr-wss-serve-opts, acr-wss-connect-pinned, acr-wss-connect-ca

  /**
   * Configuration options for WebSocket servers, upgrades, and clients.
   * max-frame-bytes caps both single frames and reassembled fragmented messages (default 4 MiB).
   */
  export interface WsOpts {
    readonly maxFrameBytes: bigint;
    readonly readTimeoutMs: bigint;
    readonly writeTimeoutMs: bigint;
    readonly acceptPollMs: bigint;
  }

  /**
   * Full-duplex-safe actor-native WebSocket connection handle.
   * Dedicated writer and reader actors serialize concurrent sends and buffered reads across green actors.
   */
  export interface WsConn {
    readonly fd: bigint;
    readonly isClient: boolean;
    readonly maxFrameBytes: bigint;
    readonly timeoutMs: bigint;
    readonly writer: Pid<WsWriterCmd>;
    readonly reader: Pid<WsReaderCmd>;
    readonly path: string;
    readonly headers: ReadonlyMap<string, string>;
  }

  /**
   * Decoded WebSocket message returned by acr-ws-recv / acr-ws-recv-timeout.
   * kind is one of 'text, 'binary, 'pong, 'close, or 'error; code is status code (0 for data/pong).
   */
  export interface WsMessage {
    readonly kind: string;
    readonly data: string;
    readonly code: bigint;
  }

  /** Running supervised WebSocket server handle. */
  export interface WsServer {
    readonly lfd: bigint;
    readonly port: bigint;
    readonly sup: Pid<WsSupCmd>;
    readonly reaper: Pid<WsReaperMsg>;
  }

  /** Control messages accepted by a lib/acr_supervisor.aln supervisor handle. */
  export type WsSupCmd = sup.Supctl;

  /** Notices a supervisor sends back to a reply-to handle, for example (list 'sup-stopped supervisor). */
  export type WsSupNotice = sup.Supnotice;

  /** Replies an actor owning a WsConn receives from the connection's dedicated writer and reader actors. */
  export type WsConnReply = WsWriterReply | WsReaderReply;

  /** Messages sent to a connection's dedicated writer actor. */
  export type WsWriterCmd = { tag: "WsWriteFrame"; replyTo: Pid<WsWriterReply>; opcode: bigint; fin: boolean; payload: string } | { tag: "WsWriteClose"; replyTo: Pid<WsWriterReply>; code: bigint; reason: string; shutdownFd: boolean } | { tag: "WsWriterStop"; replyTo: Pid<WsWriterReply> } | { tag: "WsWriteKeyUpdate" };
  export function WsWriteFrame(replyTo: Pid<WsWriterReply>, opcode: bigint, fin: boolean, payload: string): WsWriterCmd { return { tag: "WsWriteFrame", replyTo, opcode, fin, payload }; }
  export function WsWriteClose(replyTo: Pid<WsWriterReply>, code: bigint, reason: string, shutdownFd: boolean): WsWriterCmd { return { tag: "WsWriteClose", replyTo, code, reason, shutdownFd }; }
  export function WsWriterStop(replyTo: Pid<WsWriterReply>): WsWriterCmd { return { tag: "WsWriterStop", replyTo }; }
  export function WsWriteKeyUpdate(): WsWriterCmd { return { tag: "WsWriteKeyUpdate" }; }

  /** Reply from writer actor confirming whether the frame/close completed, tagged with writer pid. */
  export type WsWriterReply = { tag: "WsWriteAck"; from: Pid<WsWriterCmd>; ok: boolean; alreadyClosed: boolean };
  export function WsWriteAck(from: Pid<WsWriterCmd>, ok: boolean, alreadyClosed: boolean): WsWriterReply { return { tag: "WsWriteAck", from, ok, alreadyClosed }; }

  /**
   * Messages sent to a connection's dedicated reader actor.
   * WsReaderPumpData / WsReaderPumpEof carry decrypted plaintext from a WSS connection's TLS pump.
   */
  export type WsReaderCmd = { tag: "WsReadMsg"; replyTo: Pid<WsReaderReply>; timeoutMs: bigint } | { tag: "WsReaderDrainClose"; replyTo: Pid<WsReaderReply>; timeoutMs: bigint } | { tag: "WsReaderStop"; replyTo: Pid<WsReaderReply> } | { tag: "WsReaderPumpData"; chunk: string } | { tag: "WsReaderPumpEof" };
  export function WsReadMsg(replyTo: Pid<WsReaderReply>, timeoutMs: bigint): WsReaderCmd { return { tag: "WsReadMsg", replyTo, timeoutMs }; }
  export function WsReaderDrainClose(replyTo: Pid<WsReaderReply>, timeoutMs: bigint): WsReaderCmd { return { tag: "WsReaderDrainClose", replyTo, timeoutMs }; }
  export function WsReaderStop(replyTo: Pid<WsReaderReply>): WsReaderCmd { return { tag: "WsReaderStop", replyTo }; }
  export function WsReaderPumpData(chunk: string): WsReaderCmd { return { tag: "WsReaderPumpData", chunk }; }
  export function WsReaderPumpEof(): WsReaderCmd { return { tag: "WsReaderPumpEof" }; }

  /**
   * Reply from reader actor carrying decoded message or nil on timeout/EOF, tagged with reader pid.
   * Callers drain stale answers and kill a reader that misses its deadline, so tags never go stale.
   */
  export type WsReaderReply = { tag: "WsReadAns"; from: Pid<WsReaderCmd>; msg: WsMessage | null };
  export function WsReadAns(from: Pid<WsReaderCmd>, msg: WsMessage | null): WsReaderReply { return { tag: "WsReadAns", from, msg }; }

  /** Internal messages handled by the WebSocket server connection reaper actor. */
  export type WsReaperMsg = { tag: "WsReaperAccept"; cfd: bigint } | { tag: "WsReaperTrack"; cpid: Pid<WsConnReply>; writer: Pid<WsWriterCmd>; reader: Pid<WsReaderCmd> } | { tag: "WsReaperClosed"; cpid: Pid<WsConnReply> } | { tag: "WsReaperStop"; replyTo: Pid<WsReaperReply> };
  export function WsReaperAccept(cfd: bigint): WsReaperMsg { return { tag: "WsReaperAccept", cfd }; }
  export function WsReaperTrack(cpid: Pid<WsConnReply>, writer: Pid<WsWriterCmd>, reader: Pid<WsReaderCmd>): WsReaperMsg { return { tag: "WsReaperTrack", cpid, writer, reader }; }
  export function WsReaperClosed(cpid: Pid<WsConnReply>): WsReaperMsg { return { tag: "WsReaperClosed", cpid }; }
  export function WsReaperStop(replyTo: Pid<WsReaperReply>): WsReaperMsg { return { tag: "WsReaperStop", replyTo }; }

  /** Reply from the reaper actor confirming shutdown, tagged with the reaper pid. */
  export type WsReaperReply = { tag: "WsReaperStopped"; from: Pid<WsReaperMsg> };
  export function WsReaperStopped(from: Pid<WsReaperMsg>): WsReaperReply { return { tag: "WsReaperStopped", from }; }

  /** Tracked resource record for one active server connection actor. */
  export interface WsConnTrack {
    readonly cfd: bigint;
    readonly writer: Pid<WsWriterCmd> | null;
    readonly reader: Pid<WsReaderCmd> | null;
  }

  /**
   * Actors the reaper killed and still owes a 'down notice, kept one map per protocol so every
   * tracked handle keeps its own invariant message type.
   */
  export interface WsPendingDowns {
    readonly conns: ReadonlyMap<Pid<WsConnReply>, boolean>;
    readonly writers: ReadonlyMap<Pid<WsWriterCmd>, boolean>;
    readonly readers: ReadonlyMap<Pid<WsReaderCmd>, boolean>;
  }

  /** Result of reading one raw WebSocket frame from the buffered TCP stream. */
  export type WsFrameRes = { tag: "WsFrameOk"; fin: boolean; rsv: bigint; opcode: bigint; masked: boolean; payload: string; nextBuf: string } | { tag: "WsFrameProtoErr"; code: bigint; detail: string; nextBuf: string } | { tag: "WsFrameTimeout" } | { tag: "WsFrameEof" };
  export function WsFrameOk(fin: boolean, rsv: bigint, opcode: bigint, masked: boolean, payload: string, nextBuf: string): WsFrameRes { return { tag: "WsFrameOk", fin, rsv, opcode, masked, payload, nextBuf }; }
  export function WsFrameProtoErr(code: bigint, detail: string, nextBuf: string): WsFrameRes { return { tag: "WsFrameProtoErr", code, detail, nextBuf }; }
  export function WsFrameTimeout(): WsFrameRes { return { tag: "WsFrameTimeout" }; }
  export function WsFrameEof(): WsFrameRes { return { tag: "WsFrameEof" }; }

  /** Result of reading an HTTP Upgrade header block from a socket. */
  export type WsHdrReadRes = { _tag: "WsHdrOk"; block: string; rest: string } | { _tag: "WsHdrErr"; tag: string; detail: string };
  export function WsHdrOk(block: string, rest: string): WsHdrReadRes { return { _tag: "WsHdrOk", block, rest }; }
  export function WsHdrErr(tag: string, detail: string): WsHdrReadRes { return { _tag: "WsHdrErr", tag, detail }; }

  /** Result of reading exact byte count from buffered TCP stream. */
  export type WsExactRes = { tag: "WsExactOk"; data: string; rest: string } | { tag: "WsExactTimeout" } | { tag: "WsExactErr" };
  export function WsExactOk(data: string, rest: string): WsExactRes { return { tag: "WsExactOk", data, rest }; }
  export function WsExactTimeout(): WsExactRes { return { tag: "WsExactTimeout" }; }
  export function WsExactErr(): WsExactRes { return { tag: "WsExactErr" }; }

  /** Outcome of one ws-read-message-loop invocation: decoded message, leftover buf, and terminal flag. */
  export interface WsReadStep {
    readonly msg: WsMessage | null;
    readonly nextBuf: string;
    readonly terminal: boolean;
  }

  /** Mask a fixnum to unsigned 32 bits. */
  // local
  function u32(x: bigint): bigint {
    return (x & 4294967295n);
  }

  /** Add two 32-bit words modulo 2^32. */
  // local
  function u32Plus(a: bigint, b: bigint): bigint {
    return (al_wrap((a + b)) & 4294967295n);
  }

  /** Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums. */
  // local
  function u32Rotl(v: bigint, n: bigint): bigint {
    const v32 = (v & 4294967295n);
    const rshift = al_wrap((32n - n));
    const loMask = al_wrap((al_wrap((1n << (rshift & 63n))) - 1n));
    return (al_wrap(((v32 & loMask) << (n & 63n))) | (v32 >> (rshift & 63n)));
  }

  /** Encode an unsigned 32-bit word as 4 big-endian bytes. */
  // local
  function bytesU32Be(v: bigint): string {
    return (bytesByte(((v >> 24n) & 255n)) + bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Encode an unsigned 16-bit word as 2 big-endian bytes. */
  // local
  function bytesU16Be(v: bigint): string {
    return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Read an unsigned 16-bit big-endian integer from s at byte offset i. */
  // local
  function u16BeAt(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
  }

  /** Read an unsigned 32-bit big-endian integer from s at byte offset i. */
  // local
  function u32BeAt(s: string, i: bigint): bigint {
    return (al_wrap((u16BeAt(s, i) << 16n)) | u16BeAt(s, al_wrap((i + 2n))));
  }

  /** Build n zero bytes tail-recursively. */
  // local
  function zeroBytesLoop(n: bigint, acc: readonly string[]): string {
    if ((n <= 0n)) {
      return bytesConcat(acc);
    } else if ((n >= 8n)) {
      return zeroBytesLoop(al_wrap((n - 8n)), cons(bytesU64(0n), acc));
    } else {
      return zeroBytesLoop(0n, cons(al_sub(bytesU64(0n), 0n, n), acc));
    }
  }

  /** Return a string of n zero bytes. */
  // local
  function zeroBytes(n: bigint): string {
    return zeroBytesLoop(n, null);
  }

  /** Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length). */
  // local
  function sha1Pad(msg: string): string {
    const ml = al_len(msg);
    const mlBits = (ml * 8n);
    const rem = al_mod(al_wrap((ml + 1n)), 64n);
    const zerosNeeded = ((rem <= 56n) ? al_wrap((56n - rem)) : al_wrap((120n - rem)));
    const hiBits = al_int(al_div(mlBits, 4294967296n));
    const loBits = al_int(al_mod(mlBits, 4294967296n));
    return (msg + bytesByte(128n) + zeroBytes(zerosNeeded) + bytesU32Be(hiBits) + bytesU32Be(loBits));
  }

  /** Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec. */
  // local
  function sha1Schedule(msg: string, off: bigint, tIdx: bigint, w: bigint[] /* len=80 */): bigint[] /* len=80 */ {
    if ((tIdx >= 80n)) {
      return w;
    } else {
      const word = (
        (tIdx < 16n)
          ? u32BeAt(msg, al_wrap((off + al_wrap((tIdx * 4n)))))
          : u32Rotl(((al_vec_ref(w, al_wrap((tIdx - 3n))) ^ al_vec_ref(w, al_wrap((tIdx - 8n)))) ^ (al_vec_ref(w, al_wrap((tIdx - 14n))) ^ al_vec_ref(w, al_wrap((tIdx - 16n))))), 1n)
      );
      const w1: bigint[] /* len=80 */ = i64VecSet(w, tIdx, word);
      return sha1Schedule(msg, off, al_wrap((tIdx + 1n)), w1);
    }
  }

  /** Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4). */
  // local
  function sha1Rounds(w: bigint[] /* len=80 */, tIdx: bigint, a: bigint, b: bigint, c: bigint, d: bigint, e: bigint, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): [bigint, bigint, bigint, bigint, bigint] {
    if ((tIdx >= 80n)) {
      return [u32Plus(h0, a), u32Plus(h1, b), u32Plus(h2, c), u32Plus(h3, d), u32Plus(h4, e)];
    } else {
      const nb = (b ^ 4294967295n);
      const f = ((tIdx < 20n) ? ((b & c) | (nb & d)) : ((tIdx < 40n) ? ((b ^ c) ^ d) : ((tIdx < 60n) ? (((b & c) | (b & d)) | (c & d)) : ((b ^ c) ^ d))));
      const k = ((tIdx < 20n) ? 1518500249n : ((tIdx < 40n) ? 1859775393n : ((tIdx < 60n) ? 2400959708n : 3395469782n)));
      const temp = u32Plus(u32Plus(u32Plus(u32Rotl(a, 5n), f), u32Plus(e, k)), al_vec_ref(w, tIdx));
      return sha1Rounds(w, al_wrap((tIdx + 1n)), temp, a, u32Rotl(b, 30n), c, d, h0, h1, h2, h3, h4);
    }
  }

  /** Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest. */
  // local
  function sha1Blocks(padded: string, off: bigint, n: bigint, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): string {
    if ((off >= n)) {
      return (bytesU32Be(h0) + bytesU32Be(h1) + bytesU32Be(h2) + bytesU32Be(h3) + bytesU32Be(h4));
    } else {
      const w = sha1Schedule(padded, off, 0n, new Array(al_idx(80n)).fill(0n));
      const nh = sha1Rounds(w, 0n, h0, h1, h2, h3, h4, h0, h1, h2, h3, h4);
      return sha1Blocks(padded, al_wrap((off + 64n)), n, al_at(nh, 0n), al_at(nh, 1n), al_at(nh, 2n), al_at(nh, 3n), al_at(nh, 4n));
    }
  }

  /** Compute the raw 20-byte SHA-1 digest of msg (RFC 3174). */
  export function acrWsSha1(msg: string): string {
    const padded = sha1Pad(msg);
    return sha1Blocks(padded, 0n, al_len(padded), 1732584193n, 4023233417n, 2562383102n, 271733878n, 3285377520n);
  }

  /** Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte. */
  // local
  function b64CharByte(idx: bigint): string {
    return bytesByte(((idx < 26n) ? al_wrap((65n + idx)) : ((idx < 52n) ? al_wrap((71n + idx)) : ((idx < 62n) ? al_wrap((idx - 4n)) : ((idx === 62n) ? 43n : 47n)))));
  }

  /** Encode 3-byte triplets from data[i..n) into reversed 4-char chunks. */
  // local
  function b64EncLoop(data: string, i: bigint, n: bigint, acc: readonly string[]): string {
    const rem = al_wrap((n - i));
    if ((rem <= 0n)) {
      return bytesConcat(reverse(acc));
    } else if ((rem >= 3n)) {
      const b0 = al_at(data, i);
      const b1 = al_at(data, al_wrap((i + 1n)));
      const b2 = al_at(data, al_wrap((i + 2n)));
      const c0 = b64CharByte((b0 >> 2n));
      const c1 = b64CharByte((al_wrap(((b0 & 3n) << 4n)) | (b1 >> 4n)));
      const c2 = b64CharByte((al_wrap(((b1 & 15n) << 2n)) | (b2 >> 6n)));
      const c3 = b64CharByte((b2 & 63n));
      return b64EncLoop(data, al_wrap((i + 3n)), n, cons((c0 + c1 + c2 + c3), acc));
    } else if ((rem === 2n)) {
      const b0 = al_at(data, i);
      const b1 = al_at(data, al_wrap((i + 1n)));
      const c0 = b64CharByte((b0 >> 2n));
      const c1 = b64CharByte((al_wrap(((b0 & 3n) << 4n)) | (b1 >> 4n)));
      const c2 = b64CharByte(al_wrap(((b1 & 15n) << 2n)));
      return bytesConcat(reverse(cons((c0 + c1 + c2 + "="), acc)));
    } else {
      const b0 = al_at(data, i);
      const c0 = b64CharByte((b0 >> 2n));
      const c1 = b64CharByte(al_wrap(((b0 & 3n) << 4n)));
      return bytesConcat(reverse(cons((c0 + c1 + "=="), acc)));
    }
  }

  /** Encode raw byte string data using standard RFC 4648 Base64 with '=' padding. */
  export function acrWsBase64Encode(data: string): string {
    return b64EncLoop(data, 0n, al_len(data), null);
  }

  /** Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)). */
  export function acrWsAcceptKey(clientKey: string): string {
    return acrWsBase64Encode(acrWsSha1((clientKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")));
  }

  /** Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /). */
  // local
  function b64DataCharP(c: bigint): boolean {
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
  function b64CharsOkLoop(s: string, i: bigint, end: bigint): boolean {
    if ((i >= end)) {
      return true;
    } else if (al_truthy(b64DataCharP(al_at(s, i)))) {
      return b64CharsOkLoop(s, al_wrap((i + 1n)), end);
    } else {
      return null;
    }
  }

  /** Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w). */
  // local
  function b64Pad4CharP(c: bigint): boolean {
    return (
      al_bool((c === 65n)) ||
      (al_bool((c === 81n)) || (al_bool((c === 103n)) || al_bool((c === 119n))))
    );
  }

  /** Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]=="). */
  // local
  function wsValidClientKeyP(key: string): boolean {
    return (
      (al_len(key) === 24n)
        ? (
          (al_at(key, 22n) === 61n)
            ? (
              (al_at(key, 23n) === 61n)
                ? (al_truthy(b64Pad4CharP(al_at(key, 21n))) ? b64CharsOkLoop(key, 0n, 21n) : null)
                : null
            )
            : null
        )
        : null
    );
  }

  /** Constant-time byte-string equality check for Sec-WebSocket-Accept verification. */
  // local
  function bytesCtEqLoop(a: string, b: string, i: bigint, n: bigint, diff: bigint): boolean {
    if ((i >= n)) {
      return al_bool((diff === 0n));
    } else {
      return bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** Constant-time equality comparison for two byte strings. */
  // local
  function bytesCtEq(a: string, b: string): boolean {
    const na = al_len(a);
    const nb = al_len(b);
    if ((!(na === nb))) {
      return null;
    } else {
      return bytesCtEqLoop(a, b, 0n, na, 0n);
    }
  }

  /** Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error). */
  // local
  /** @caps !fs-ro */
  function kernelRandomUuid(): string {
    const u = readFile("/proc/sys/kernel/random/uuid");
    if ((al_len(u) === 37n)) {
      return u;
    } else {
      throw new Error("acr_ws: could not read kernel CSPRNG UUID");
    }
  }

  /** Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs. */
  // local
  /** @caps !fs-ro */
  function randBytesLoop(rem: bigint, ctr: bigint, acc: readonly string[]): string {
    if ((rem <= 0n)) {
      return bytesConcat(reverse(acc));
    } else {
      const u0 = kernelRandomUuid();
      const u1 = ((rem > 16n) ? kernelRandomUuid() : "");
      const blk = sha256((u0 + ":" + u1 + ":" + al_str(ctr)));
      if ((rem <= 32n)) {
        return bytesConcat(reverse(cons(al_sub(blk, 0n, rem), acc)));
      } else {
        return randBytesLoop(al_wrap((rem - 32n)), al_wrap((ctr + 1n)), cons(blk, acc));
      }
    }
  }

  /** Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576). */
  /** @caps !fs-ro */
  export function acrWsRandBytes(n: bigint): string {
    if ((n <= 0n)) {
      return "";
    } else if ((n > 1048576n)) {
      throw new Error("acr_ws: acr-ws-rand-bytes n exceeds maximum");
    } else {
      return randBytesLoop(n, 0n, null);
    }
  }

  /** Return t if byte b is HTTP optional whitespace (SP or HTAB). */
  // local
  function owsByteP(b: bigint): boolean {
    return (al_bool((b === 32n)) || al_bool((b === 9n)));
  }

  /** Advance index past leading HTTP optional whitespace. */
  // local
  function trimLeft(s: string, i: bigint, n: bigint): bigint {
    if (((i >= n) || (!(al_truthy(owsByteP(al_at(s, i))))))) {
      return i;
    } else {
      return trimLeft(s, al_wrap((i + 1n)), n);
    }
  }

  /** Retreat index past trailing HTTP optional whitespace. */
  // local
  function trimRight(s: string, lo: bigint, hi: bigint): bigint {
    if (((hi <= lo) || (!(al_truthy(owsByteP(al_at(s, al_wrap((hi - 1n))))))))) {
      return hi;
    } else {
      return trimRight(s, lo, al_wrap((hi - 1n)));
    }
  }

  /** Trim leading and trailing HTTP optional whitespace from s. */
  // local
  function trimOws(s: string): string {
    const n = al_len(s);
    const lo = trimLeft(s, 0n, n);
    const hi = trimRight(s, lo, n);
    if (((lo === 0n) && (hi === n))) {
      return s;
    } else {
      return al_sub(s, lo, hi);
    }
  }

  /** Return t if byte b is an uppercase ASCII letter. */
  // local
  function asciiUpperP(b: bigint): boolean {
    return (al_bool((b >= 65n)) && al_bool((b <= 90n)));
  }

  /** Convert ASCII uppercase letters in s[i..n) to lowercase. */
  // local
  function asciiLowerLoop(s: string, i: bigint, n: bigint, acc: readonly string[]): string {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const b = al_at(s, i);
      return asciiLowerLoop(s, al_wrap((i + 1n)), n, cons(bytesByte((al_truthy(asciiUpperP(b)) ? al_wrap((b + 32n)) : b)), acc));
    }
  }

  /** Convert s to ASCII lowercase. */
  // local
  function asciiLower(s: string): string {
    return asciiLowerLoop(s, 0n, al_len(s), null);
  }

  /** Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host). */
  // local
  function wireAtomLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy((() => {
      const b = al_at(s, i);
      return (al_bool((b <= 32n)) || al_bool((b === 127n)));
    })())) {
      return null;
    } else {
      return wireAtomLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Validate that s is non-empty and contains no whitespace or control bytes. */
  // local
  function wireAtomP(s: string): boolean {
    return ((al_len(s) > 0n) ? wireAtomLoop(s, 0n, al_len(s)) : null);
  }

  /** Check whether comma-separated token list val contains token needle-lc (case-insensitive). */
  // local
  function hasTokenCiLoop(s: string, pos: bigint, n: bigint, needleLc: string): boolean {
    if ((pos >= n)) {
      return null;
    } else {
      const comma = bytesFindByte(s, pos, 44n);
      const end = ((comma < 0n) ? n : comma);
      const tok = asciiLower(trimOws(al_sub(s, pos, end)));
      if (al_equal(tok, needleLc)) {
        return true;
      } else if ((comma < 0n)) {
        return null;
      } else {
        return hasTokenCiLoop(s, al_wrap((comma + 1n)), n, needleLc);
      }
    }
  }

  /** Return t if comma-separated header value val contains token needle-lc. */
  // local
  function headerHasTokenCi(val: string, needleLc: string): boolean {
    return hasTokenCiLoop(val, 0n, al_len(val), needleLc);
  }

  /** Return t if byte b is a control byte other than HTAB. */
  // local
  function ctlByteP(b: bigint): boolean {
    return ((al_bool((b < 32n)) && al_bool((!(b === 9n)))) || al_bool((b === 127n)));
  }

  /** Return t if s[i..n) contains no control bytes other than HTAB. */
  // local
  function noCtlLoop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (al_truthy(ctlByteP(al_at(s, i)))) {
      return null;
    } else {
      return noCtlLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Return t if every LF in s from pos onward is preceded by CR. */
  // local
  function lfPairedLoop(s: string, pos: bigint): boolean {
    const i = bytesFindByte(s, pos, 10n);
    if ((i < 0n)) {
      return true;
    } else if (((i === 0n) || (!(al_at(s, al_wrap((i - 1n))) === 13n)))) {
      return null;
    } else {
      return lfPairedLoop(s, al_wrap((i + 1n)));
    }
  }

  /** Return t if every CR in s[pos..n) is followed by LF. */
  // local
  function crPairedLoop(s: string, pos: bigint, n: bigint): boolean {
    const i = bytesFindByte(s, pos, 13n);
    if ((i < 0n)) {
      return true;
    } else if (((al_wrap((i + 1n)) >= n) || (!(al_at(s, al_wrap((i + 1n))) === 10n)))) {
      return null;
    } else {
      return crPairedLoop(s, al_wrap((i + 1n)), n);
    }
  }

  /** Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF. */
  // local
  function headFramingOkP(blk: string): boolean {
    return (
      (bytesFindByte(blk, 0n, 0n) < 0n)
        ? (al_truthy(crPairedLoop(blk, 0n, al_len(blk))) ? lfPairedLoop(blk, 0n) : null)
        : null
    );
  }

  /** Validate the field-name token directly in the source. No whitespace is allowed before the colon. */
  // local
  function headerNameLoop(s: string, i: bigint, end: bigint): boolean {
    if ((i === end)) {
      return true;
    } else {
      const b = al_at(s, i);
      return (
        al_truthy((
          ((b >= 48n) && (b <= 57n))
            ? true
            : al_or(
              asciiUpperP(b),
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
          ? headerNameLoop(s, al_wrap((i + 1n)), end)
          : null
      );
    }
  }

  /**
   * Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
   * Reject obs-fold, invalid field names, and control bytes in values.
   */
  // local
  function parseHeadersLoop(raw: string, pos: bigint, n: bigint, acc: ReadonlyMap<string, string>): ReadonlyMap<string, string> | null {
    if ((pos >= n)) {
      return acc;
    } else {
      const crlf = stringFind(raw, "\r\n", pos);
      const eol = ((crlf >= 0n) ? crlf : n);
      const nextPos = ((crlf >= 0n) ? al_wrap((crlf + 2n)) : n);
      const colon = bytesFindByte(raw, pos, 58n);
      if (((colon <= pos) ||
        (colon >= eol) ||
        (!(al_truthy(headerNameLoop(raw, pos, colon)))) ||
        (!(al_truthy(noCtlLoop(raw, al_wrap((colon + 1n)), eol)))))) {
        return null;
      } else {
        const k = asciiLower(al_sub(raw, pos, colon));
        const v = trimOws(al_sub(raw, al_wrap((colon + 1n)), eol));
        const v1 = (acc.has(k) ? (acc.get(k) + ", " + v) : v);
        return parseHeadersLoop(raw, nextPos, n, mapPut(acc, k, v1));
      }
    }
  }

  /** Read HTTP headers until "\r\n\r\n" (bounded by max-bytes), returning WsHdrReadRes. */
  // local
  /** @caps !io */
  function readHttpHdrBlock(fd: bigint, buf: string, maxBytes: bigint, timeoutMs: bigint, scanFrom: bigint): WsHdrReadRes {
    const blen = al_len(buf);
    if ((blen === 0n)) {
      const want = ((maxBytes < 4096n) ? al_wrap((maxBytes + 4n)) : 4096n);
      const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
      if ((chunk === null)) {
        return WsHdrErr(sym("timeout"), "header read timeout");
      } else if ((al_len(chunk) === 0n)) {
        return WsHdrErr(sym("eof"), "unexpected eof");
      } else {
        return readHttpHdrBlock(fd, chunk, maxBytes, timeoutMs, 0n);
      }
    } else {
      const idx = stringFind(buf, "\r\n\r\n", scanFrom);
      if ((idx >= 0n)) {
        if ((idx > maxBytes)) {
          return WsHdrErr(sym("too-large"), "header too large");
        } else {
          const after = al_wrap((idx + 4n));
          return WsHdrOk(al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen)));
        }
      } else if ((blen >= al_wrap((maxBytes + 4n)))) {
        return WsHdrErr(sym("too-large"), "header too large");
      } else {
        const rem = al_wrap((al_wrap((maxBytes + 4n)) - blen));
        const want = ((rem < 4096n) ? rem : 4096n);
        const chunk = net.acrTcpReadOpt(fd, want, timeoutMs);
        if ((chunk === null)) {
          return WsHdrErr(sym("timeout"), "header read timeout");
        } else if ((al_len(chunk) === 0n)) {
          return WsHdrErr(sym("eof"), "unexpected eof in headers");
        } else {
          const nextBuf = (buf + chunk);
          const nextScan = ((blen > 3n) ? al_wrap((blen - 3n)) : 0n);
          return readHttpHdrBlock(fd, nextBuf, maxBytes, timeoutMs, nextScan);
        }
      }
    }
  }

  /** Read remaining bytes into reversed chunk list until at least want bytes have been gathered. */
  // local
  /** @caps !io */
  function readExactMore(fd: bigint, want: bigint, got: bigint, timeoutMs: bigint, chunks: readonly string[]): WsExactRes {
    if ((got >= want)) {
      const joined = bytesConcat(reverse(chunks));
      const jlen = al_len(joined);
      if ((jlen === want)) {
        return WsExactOk(joined, "");
      } else {
        return WsExactOk(al_sub(joined, 0n, want), al_sub(joined, want, jlen));
      }
    } else {
      const rem = al_wrap((want - got));
      const ask = ((rem < 4096n) ? 4096n : ((rem > 65536n) ? 65536n : rem));
      const chunk = net.acrTcpReadOpt(fd, ask, timeoutMs);
      if ((chunk === null)) {
        if ((got === 0n)) {
          return WsExactTimeout();
        } else {
          return WsExactErr();
        }
      } else if ((al_len(chunk) === 0n)) {
        return WsExactErr();
      } else {
        return readExactMore(fd, want, al_wrap((got + al_len(chunk))), timeoutMs, cons(chunk, chunks));
      }
    }
  }

  /** Read exact want bytes from buffered TCP stream (fd + buf), preserving excess bytes in rest. */
  // local
  /** @caps !io */
  function readExactBuf(fd: bigint, buf: string, want: bigint, timeoutMs: bigint): WsExactRes {
    const blen = al_len(buf);
    if ((want <= 0n)) {
      return WsExactOk("", buf);
    } else if ((blen === want)) {
      return WsExactOk(buf, "");
    } else if ((blen > want)) {
      return WsExactOk(al_sub(buf, 0n, want), al_sub(buf, want, blen));
    } else if ((blen === 0n)) {
      return readExactMore(fd, want, 0n, timeoutMs, null);
    } else {
      return readExactMore(fd, want, blen, timeoutMs, [buf]);
    }
  }

  /** Write complete string data to fd within timeout-ms, returning t iff every byte was sent. */
  // local
  /** @caps !io */
  function tcpWriteAll(fd: bigint, data: string, timeoutMs: bigint): boolean {
    const nw = net.acrTcpWriteOpt(fd, data, timeoutMs);
    return (al_bool((!(nw === null))) && al_bool((nw === al_len(data))));
  }

  /** Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order. */
  // local
  function xorMaskTail(data: string, base: bigint, end: bigint, stop: bigint, maskU32: bigint, acc: readonly string[]): readonly string[] {
    if ((end === stop)) {
      return acc;
    } else {
      const i = al_wrap((end - 1n));
      const k = ((maskU32 >> (al_wrap(((i & 3n) << 3n)) & 63n)) & 255n);
      return xorMaskTail(data, base, i, stop, maskU32, cons(bytesByte((al_at(data, al_wrap((base + i))) ^ k)), acc));
    }
  }

  /**
   * XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
   * without a reversal; returns the chunk list.
   */
  // local
  function xorMaskWords(data: string, base: bigint, end: bigint, maskU32: bigint, acc: readonly string[]): readonly string[] {
    if ((end === 0n)) {
      return acc;
    } else {
      const i = al_wrap((end - 8n));
      const lo = bytesU32((bytesU32At(data, al_wrap((base + i))) ^ maskU32));
      const hi = bytesU32((bytesU32At(data, al_wrap((base + al_wrap((i + 4n))))) ^ maskU32));
      return xorMaskWords(data, base, i, maskU32, cons(lo, cons(hi, acc)));
    }
  }

  /**
   * RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
   * list (masking is relative to the payload start, so base only selects where the payload lies).
   */
  // local
  function wsXorMaskChunks(data: string, base: bigint, n: bigint, maskU32: bigint): readonly string[] {
    const aligned = (n & -8n);
    return xorMaskWords(data, base, aligned, maskU32, xorMaskTail(data, base, n, aligned, maskU32, null));
  }

  /** Unmask the payload directly from its enclosing buffer, with the key at mask-off. */
  // local
  function wsUnmask(buf: string, base: bigint, n: bigint, maskOff: bigint): string {
    if ((n === 0n)) {
      return "";
    } else {
      return bytesConcat(wsXorMaskChunks(buf, base, n, bytesU32At(buf, maskOff)));
    }
  }

  /** Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit. */
  // local
  function wsLenHdr(plen: bigint, mbit: bigint): string {
    if ((plen <= 125n)) {
      return bytesByte((mbit | plen));
    } else if ((plen <= 65535n)) {
      return (bytesByte((mbit | 126n)) + bytesU16Be(plen));
    } else {
      return (bytesByte((mbit | 127n)) + bytesU32Be((plen >> 32n)) + bytesU32Be((plen & 4294967295n)));
    }
  }

  /**
   * Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
   * assembled in one concatenation of the header and the masked payload chunks.
   */
  // local
  function encodeWsFrame(opcode: bigint, fin: boolean, maskedP: boolean, mask4: string, payload: string): string {
    const b0 = ((al_truthy(fin) ? 128n : 0n) | (opcode & 15n));
    const plen = al_len(payload);
    if (al_truthy(maskedP)) {
      return bytesConcat(
        cons(
          bytesByte(b0),
          cons(wsLenHdr(plen, 128n), cons(mask4, wsXorMaskChunks(payload, 0n, plen, bytesU32At(mask4, 0n))))
        )
      );
    } else {
      return (bytesByte(b0) + wsLenHdr(plen, 0n) + payload);
    }
  }

  /** Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF). */
  // local
  function utf8ContP(b: bigint): boolean {
    return (al_bool((b >= 128n)) && al_bool((b <= 191n)));
  }

  /** Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF). */
  // local
  function wsValidUtf8Loop(s: string, i: bigint, n: bigint): boolean {
    if ((i >= n)) {
      return true;
    } else if (((al_wrap((n - i)) >= 4n) && ((bytesU32At(s, i) & 2155905152n) === 0n))) {
      return wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
    } else {
      const b0 = al_at(s, i);
      if ((b0 <= 127n)) {
        return wsValidUtf8Loop(s, al_wrap((i + 1n)), n);
      } else if (((b0 >= 194n) && (b0 <= 223n))) {
        if (((al_wrap((i + 1n)) < n) && al_truthy(utf8ContP(al_at(s, al_wrap((i + 1n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 2n)), n);
        } else {
          return null;
        }
      } else if ((b0 === 224n)) {
        if (((al_wrap((i + 2n)) < n) &&
          al_truthy((() => {
            const b1 = al_at(s, al_wrap((i + 1n)));
            return (al_bool((b1 >= 160n)) && al_bool((b1 <= 191n)));
          })()) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 2n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 3n)), n);
        } else {
          return null;
        }
      } else if ((((b0 >= 225n) && (b0 <= 236n)) || ((b0 >= 238n) && (b0 <= 239n)))) {
        if (((al_wrap((i + 2n)) < n) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 1n))))) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 2n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 3n)), n);
        } else {
          return null;
        }
      } else if ((b0 === 237n)) {
        if (((al_wrap((i + 2n)) < n) &&
          al_truthy((() => {
            const b1 = al_at(s, al_wrap((i + 1n)));
            return (al_bool((b1 >= 128n)) && al_bool((b1 <= 159n)));
          })()) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 2n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 3n)), n);
        } else {
          return null;
        }
      } else if ((b0 === 240n)) {
        if (((al_wrap((i + 3n)) < n) &&
          al_truthy((() => {
            const b1 = al_at(s, al_wrap((i + 1n)));
            return (al_bool((b1 >= 144n)) && al_bool((b1 <= 191n)));
          })()) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 2n))))) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 3n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
        } else {
          return null;
        }
      } else if (((b0 >= 241n) && (b0 <= 243n))) {
        if (((al_wrap((i + 3n)) < n) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 1n))))) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 2n))))) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 3n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
        } else {
          return null;
        }
      } else if ((b0 === 244n)) {
        if (((al_wrap((i + 3n)) < n) &&
          al_truthy((() => {
            const b1 = al_at(s, al_wrap((i + 1n)));
            return (al_bool((b1 >= 128n)) && al_bool((b1 <= 143n)));
          })()) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 2n))))) &&
          al_truthy(utf8ContP(al_at(s, al_wrap((i + 3n))))))) {
          return wsValidUtf8Loop(s, al_wrap((i + 4n)), n);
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
  function wsValidUtf8P(s: string): boolean {
    return wsValidUtf8Loop(s, 0n, al_len(s));
  }

  /** Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8. */
  // local
  function utf8TruncateLoop(s: string, cut: bigint): bigint {
    if ((cut <= 0n)) {
      return 0n;
    } else if (al_truthy(utf8ContP(al_at(s, cut)))) {
      return utf8TruncateLoop(s, al_wrap((cut - 1n)));
    } else {
      return cut;
    }
  }

  /** Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary. */
  // local
  function utf8Truncate(s: string, maxBytes: bigint): string {
    if ((al_len(s) <= maxBytes)) {
      return s;
    } else {
      return al_sub(s, 0n, utf8TruncateLoop(s, maxBytes));
    }
  }

  /** Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes). */
  // local
  function encodeClosePayload(code: bigint, reason: string): string {
    if ((code <= 0n)) {
      return "";
    } else {
      return (bytesU16Be(code) + utf8Truncate(reason, 123n));
    }
  }

  /** Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10). */
  // local
  function wsValidOpcodeP(op: bigint): boolean {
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
  function wsValidCloseCodeP(code: bigint): boolean {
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
  /** @caps !io */
  function readFramePayload(fd: bigint, buf: string, fin: boolean, rsv: bigint, opcode: bigint, masked: boolean, plen: bigint, timeoutMs: bigint): WsFrameRes {
    if (al_truthy(masked)) {
      if ((plen <= 1152921504606846971n)) {
        const __xar_m = readExactBuf(fd, buf, al_wrap((4n + plen)), timeoutMs);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsExactOk")) {
          const wire = __xar_m.data;
          const rest = __xar_m.rest;
          return WsFrameOk(fin, rsv, opcode, true, wsUnmask(wire, 4n, plen, 0n), rest);
        }
        return WsFrameEof();
      } else {
        const __xar_m = readExactBuf(fd, buf, 4n, timeoutMs);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsExactOk")) {
          const key = __xar_m.data;
          const rest = __xar_m.rest;
          const __xar_m_2 = readExactBuf(fd, rest, plen, timeoutMs);
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "WsExactOk")) {
            const wire = __xar_m_2.data;
            const rest1 = __xar_m_2.rest;
            return WsFrameOk(
              fin,
              rsv,
              opcode,
              true,
              bytesConcat(wsXorMaskChunks(wire, 0n, plen, bytesU32At(key, 0n))),
              rest1
            );
          }
          return WsFrameEof();
        }
        return WsFrameEof();
      }
    } else {
      const __xar_m = readExactBuf(fd, buf, plen, timeoutMs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsExactOk")) {
        const raw = __xar_m.data;
        const buf1 = __xar_m.rest;
        return WsFrameOk(fin, rsv, opcode, null, raw, buf1);
      }
      return WsFrameEof();
    }
  }

  /**
   * Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
   * 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
   * byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
   */
  // local
  function wsFastPlen(buf: string, len7: bigint, ext: bigint, maxFrameBytes: bigint): bigint {
    if ((ext === 0n)) {
      if ((len7 > maxFrameBytes)) {
        return -1n;
      } else {
        return len7;
      }
    } else if ((ext === 2n)) {
      const plen = u16BeAt(buf, 2n);
      if (((plen < 126n) || (plen > maxFrameBytes))) {
        return -1n;
      } else {
        return plen;
      }
    } else {
      const hi = u32BeAt(buf, 2n);
      const lo = u32BeAt(buf, 6n);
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
  function readFrameFast(buf: string, isClient: boolean, maxFrameBytes: bigint): WsFrameRes | null {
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
        (!al_truthy(wsValidOpcodeP(opcode))) ||
        (al_truthy(isCtrl) && (!al_truthy(fin))) ||
        (al_truthy(isCtrl) && (len7 > 125n)) ||
        (!(al_eq(masked, al_bool((!al_truthy(isClient)))))) ||
        (blen < hdr))) {
        return null;
      } else {
        const plen = wsFastPlen(buf, len7, ext, maxFrameBytes);
        const start = (al_truthy(masked) ? al_wrap((hdr + 4n)) : hdr);
        if (((plen < 0n) || (blen < start) || (plen > al_wrap((blen - start))))) {
          return null;
        } else {
          const end = al_wrap((start + plen));
          return WsFrameOk(
            fin,
            0n,
            opcode,
            masked,
            ((plen === 0n) ? "" : (al_truthy(masked) ? wsUnmask(buf, start, plen, hdr) : al_sub(buf, start, end))),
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
  /** @caps !io */
  function readOneFrame(fd: bigint, buf: string, isClient: boolean, maxFrameBytes: bigint, timeoutMs: bigint): WsFrameRes {
    const fast = readFrameFast(buf, isClient, maxFrameBytes);
    if ((!(fast === null))) {
      return fast;
    } else {
      return readOneFrameSlow(fd, buf, isClient, maxFrameBytes, timeoutMs);
    }
  }

  /**
   * Incremental frame reader behind read-one-frame: consumes the header fields one read-exact-buf at a time,
   * reading more bytes from fd as needed, and reports every protocol violation with its leftover buffer.
   */
  // local
  /** @caps !io */
  function readOneFrameSlow(fd: bigint, buf: string, isClient: boolean, maxFrameBytes: bigint, timeoutMs: bigint): WsFrameRes {
    const __xar_m = readExactBuf(fd, buf, 2n, timeoutMs);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsExactTimeout")) {
      return WsFrameTimeout();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsExactErr")) {
      return WsFrameEof();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsExactOk")) {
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
        return WsFrameProtoErr(1002n, "non-zero RSV bits", buf1);
      } else if ((!al_truthy(wsValidOpcodeP(opcode)))) {
        return WsFrameProtoErr(1002n, "unsupported opcode", buf1);
      } else if ((al_truthy(isCtrl) && (!al_truthy(fin)))) {
        return WsFrameProtoErr(1002n, "fragmented control frame", buf1);
      } else if ((al_truthy(isCtrl) && (len7 > 125n))) {
        return WsFrameProtoErr(1002n, "control frame payload > 125", buf1);
      } else if (((!al_truthy(isClient)) && (!al_truthy(masked)))) {
        return WsFrameProtoErr(1002n, "unmasked client frame", buf1);
      } else if ((al_truthy(isClient) && al_truthy(masked))) {
        return WsFrameProtoErr(1002n, "masked server frame", buf1);
      } else if ((len7 <= 125n)) {
        if ((len7 > maxFrameBytes)) {
          return WsFrameProtoErr(1009n, "frame exceeds max-frame-bytes", buf1);
        } else {
          return readFramePayload(fd, buf1, fin, rsv, opcode, masked, len7, timeoutMs);
        }
      } else if ((len7 === 126n)) {
        const __xar_m_2 = readExactBuf(fd, buf1, 2n, timeoutMs);
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "WsExactOk")) {
          const ext2 = __xar_m_2.data;
          const buf2 = __xar_m_2.rest;
          const plen = u16BeAt(ext2, 0n);
          if ((plen < 126n)) {
            return WsFrameProtoErr(1002n, "non-minimal 16-bit payload length", buf2);
          } else if ((plen > maxFrameBytes)) {
            return WsFrameProtoErr(1009n, "frame exceeds max-frame-bytes", buf2);
          } else {
            return readFramePayload(fd, buf2, fin, rsv, opcode, masked, plen, timeoutMs);
          }
        }
        return WsFrameEof();
      } else {
        const __xar_m_2 = readExactBuf(fd, buf1, 8n, timeoutMs);
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "WsExactOk")) {
          const ext8 = __xar_m_2.data;
          const buf2 = __xar_m_2.rest;
          const hi = u32BeAt(ext8, 0n);
          const lo = u32BeAt(ext8, 4n);
          const maxHi = (maxFrameBytes >> 32n);
          const maxLo = (maxFrameBytes & 4294967295n);
          if ((!((hi & 2147483648n) === 0n))) {
            return WsFrameProtoErr(1002n, "64-bit payload length has MSB set", buf2);
          } else if (((hi === 0n) && (lo < 65536n))) {
            return WsFrameProtoErr(1002n, "non-minimal 64-bit payload length", buf2);
          } else if (((hi > maxHi) || ((hi === maxHi) && (lo > maxLo)))) {
            return WsFrameProtoErr(1009n, "frame exceeds max-frame-bytes", buf2);
          } else {
            const plen = (al_wrap((hi << 32n)) | lo);
            return readFramePayload(fd, buf2, fin, rsv, opcode, masked, plen, timeoutMs);
          }
        }
        return WsFrameEof();
      }
    }
    return null;
  }

  /** Discard writer acknowledgements left over from an earlier timed-out request (requests are synchronous). */
  // local
  /** @caps !actors */
  function wsFlushWriteAcks(): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck")) {
        return wsFlushWriteAcks();
      }
      return null;
    }
  }

  /** Synchronously request writer actor to transmit one frame, returning t on success. */
  // local
  /** @caps !actors */
  function writerSendFrame(writer: Pid<WsWriterCmd>, opcode: bigint, fin: boolean, payload: string): boolean {
    wsFlushWriteAcks();
    const me = self();
    send(writer, WsWriteFrame(me, opcode, fin, payload));
    const __xar_msg = recvTimeout(30000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck")) {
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
  /** @caps !actors */
  function writerSendCloseAck(writer: Pid<WsWriterCmd>, code: bigint, reason: string, shutdownFd: boolean): WsWriterReply {
    wsFlushWriteAcks();
    const me = self();
    send(writer, WsWriteClose(me, code, reason, shutdownFd));
    const __xar_msg = recvTimeout(15000n); // recv-match
    if (__xar_msg === null) {
      return WsWriteAck(writer, null, true);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck")) {
        const from = __xar_m.from;
        const ok = __xar_m.ok;
        const already = __xar_m.alreadyClosed;
        if (al_equal(from, writer)) {
          return WsWriteAck(from, ok, already);
        }
      }
      return null;
    }
  }

  /** Synchronously request writer actor to send a Close frame (at most once), returning t on success. */
  // local
  /** @caps !actors */
  function writerSendClose(writer: Pid<WsWriterCmd>, code: bigint, reason: string, shutdownFd: boolean): boolean {
    const __xar_m = writerSendCloseAck(writer, code, reason, shutdownFd);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck")) {
      const ok = __xar_m.ok;
      return ok;
    }
    return null;
  }

  /** Dedicated per-connection writer actor serializing all outgoing frames and close handshake on fd. */
  // local
  /** @caps (!io !fs-ro !actors) */
  function wsWriterLoop(fd: bigint, isClient: boolean, writeTmo: bigint, closeSent: boolean, fdClosed: boolean, owner: Pid<WsConnReply> | null): string {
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
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteFrame")) {
      const replyTo = __xar_msg.replyTo;
      const opcode = __xar_msg.opcode;
      const fin = __xar_msg.fin;
      const payload = __xar_msg.payload;
      if ((al_truthy(closeSent) || al_truthy(fdClosed))) {
        send(replyTo, WsWriteAck(wself, null, true));
        return wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner);
      } else {
        const mask4 = (al_truthy(isClient) ? acrWsRandBytes(4n) : "");
        const wire = encodeWsFrame(opcode, fin, isClient, mask4, payload);
        const ok = tcpWriteAll(fd, wire, writeTmo);
        send(replyTo, WsWriteAck(wself, ok, null));
        return wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteClose")) {
      const replyTo = __xar_msg.replyTo;
      const code = __xar_msg.code;
      const reason = __xar_msg.reason;
      const shutdownFd = __xar_msg.shutdownFd;
      const already = closeSent;
      const ok = (
        (al_truthy(closeSent) || al_truthy(fdClosed))
          ? true
          : (() => {
            const payload = encodeClosePayload(code, reason);
            const mask4 = (al_truthy(isClient) ? acrWsRandBytes(4n) : "");
            const wire = encodeWsFrame(8n, true, isClient, mask4, payload);
            return tcpWriteAll(fd, wire, writeTmo);
          })()
      );
      const _cl = ((al_truthy(shutdownFd) && (!al_truthy(fdClosed))) ? net.acrTcpClose(fd) : null);
      const nextClosed = (al_truthy(fdClosed) ? fdClosed : shutdownFd);
      send(replyTo, WsWriteAck(wself, ok, already));
      return wsWriterLoop(fd, isClient, writeTmo, true, nextClosed, owner);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriterStop")) {
      const replyTo = __xar_msg.replyTo;
      if ((!al_truthy(fdClosed))) {
        net.acrTcpClose(fd);
      }
      send(replyTo, WsWriteAck(wself, true, true));
      return sym("stopped");
    }
    return wsWriterLoop(fd, isClient, writeTmo, closeSent, fdClosed, owner);
  }

  /** Read one complete WebSocket message (handling fragmentation, auto-Pong on Ping, and Close reply). */
  // local
  /** @caps (!io !actors) */
  function wsReadMessageLoop(fd: bigint, buf: string, isClient: boolean, maxFrameBytes: bigint, timeoutMs: bigint, writer: Pid<WsWriterCmd>, fragOp: bigint, fragLen: bigint, fragParts: readonly string[]): WsReadStep {
    const __xar_m = readOneFrame(fd, buf, isClient, maxFrameBytes, timeoutMs);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsFrameTimeout")) {
      if ((fragOp === 0n)) {
        return makeWsreadstep(null, buf, null);
      } else {
        return makeWsreadstep(null, "", true);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsFrameEof")) {
      return makeWsreadstep(null, "", true);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsFrameProtoErr")) {
      const code = __xar_m.code;
      const detail = __xar_m.detail;
      const buf1 = __xar_m.nextBuf;
      writerSendClose(writer, code, detail, null);
      return makeWsreadstep(makeWsmessage(sym("error"), detail, code), buf1, true);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsFrameOk")) {
      const fin = __xar_m.fin;
      const _rsv = __xar_m.rsv;
      const opcode = __xar_m.opcode;
      const _masked = __xar_m.masked;
      const payload = __xar_m.payload;
      const buf1 = __xar_m.nextBuf;
      if ((opcode === 9n)) {
        writerSendFrame(writer, 10n, true, payload);
        return wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, fragOp, fragLen, fragParts);
      } else if ((opcode === 10n)) {
        if ((fragOp > 0n)) {
          return wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, fragOp, fragLen, fragParts);
        } else {
          return makeWsreadstep(makeWsmessage(sym("pong"), payload, 0n), buf1, null);
        }
      } else if ((opcode === 8n)) {
        const plen = al_len(payload);
        if ((plen === 0n)) {
          writerSendClose(writer, 0n, "", null);
          return makeWsreadstep(makeWsmessage(sym("close"), "", 1005n), buf1, true);
        } else if ((plen === 1n)) {
          writerSendClose(writer, 1002n, "invalid close payload length", null);
          return makeWsreadstep(makeWsmessage(sym("error"), "invalid close payload length", 1002n), buf1, true);
        } else {
          const code = u16BeAt(payload, 0n);
          const reason = ((plen > 2n) ? al_sub(payload, 2n, plen) : "");
          if ((!al_truthy(wsValidCloseCodeP(code)))) {
            writerSendClose(writer, 1002n, "invalid close status code", null);
            return makeWsreadstep(makeWsmessage(sym("error"), "invalid close status code", 1002n), buf1, true);
          } else if ((!al_truthy(wsValidUtf8P(reason)))) {
            writerSendClose(writer, 1007n, "invalid UTF-8 in close reason", null);
            return makeWsreadstep(makeWsmessage(sym("error"), "invalid UTF-8 in close reason", 1007n), buf1, true);
          } else {
            writerSendClose(writer, code, reason, null);
            return makeWsreadstep(makeWsmessage(sym("close"), reason, code), buf1, true);
          }
        }
      } else if ((opcode === 0n)) {
        if ((fragOp === 0n)) {
          writerSendClose(writer, 1002n, "unexpected continuation frame", null);
          return makeWsreadstep(makeWsmessage(sym("error"), "unexpected continuation frame", 1002n), buf1, true);
        } else if ((al_len(payload) > al_wrap((maxFrameBytes - fragLen)))) {
          writerSendClose(writer, 1009n, "fragmented message exceeds max-frame-bytes", null);
          return makeWsreadstep(
            makeWsmessage(sym("error"), "fragmented message exceeds max-frame-bytes", 1009n),
            buf1,
            true
          );
        } else {
          const parts1 = ((al_len(payload) === 0n) ? fragParts : cons(payload, fragParts));
          if (al_truthy(fin)) {
            const full = bytesConcat(reverse(parts1));
            if (((fragOp === 1n) && (!al_truthy(wsValidUtf8P(full))))) {
              writerSendClose(writer, 1007n, "invalid UTF-8 in text message", null);
              return makeWsreadstep(makeWsmessage(sym("error"), "invalid UTF-8 in text message", 1007n), buf1, true);
            } else {
              const kind = ((fragOp === 1n) ? sym("text") : sym("binary"));
              return makeWsreadstep(makeWsmessage(kind, full, 0n), buf1, null);
            }
          } else {
            return wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, fragOp, al_wrap((fragLen + al_len(payload))), parts1);
          }
        }
      } else {
        if ((fragOp > 0n)) {
          writerSendClose(writer, 1002n, "data frame interleaved in fragmented message", null);
          return makeWsreadstep(
            makeWsmessage(sym("error"), "data frame interleaved in fragmented message", 1002n),
            buf1,
            true
          );
        } else if (al_truthy(fin)) {
          if (((opcode === 1n) && (!al_truthy(wsValidUtf8P(payload))))) {
            writerSendClose(writer, 1007n, "invalid UTF-8 in text frame", null);
            return makeWsreadstep(makeWsmessage(sym("error"), "invalid UTF-8 in text frame", 1007n), buf1, true);
          } else {
            const kind = ((opcode === 1n) ? sym("text") : sym("binary"));
            return makeWsreadstep(makeWsmessage(kind, payload, 0n), buf1, null);
          }
        } else {
          return wsReadMessageLoop(fd, buf1, isClient, maxFrameBytes, timeoutMs, writer, opcode, al_len(payload), ((al_len(payload) === 0n) ? null : [payload]));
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
  /** @caps (!io !actors) */
  function wsDrainCloseLoop(fd: bigint, buf: string, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, deadlineNs: bigint): WsMessage | null {
    const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
    if ((remMs <= 0n)) {
      return null;
    } else {
      const step = wsReadMessageLoop(fd, buf, isClient, maxFrameBytes, remMs, writer, 0n, 0n, null);
      const msg = wsreadstepMsg(step);
      if (((msg === null) || al_truthy(wsreadstepTerminal(step)))) {
        return msg;
      } else if ((al_eq(wsmessageKind(msg), sym("close")) || al_eq(wsmessageKind(msg), sym("error")))) {
        return msg;
      } else {
        return wsDrainCloseLoop(fd, wsreadstepNextBuf(step), isClient, maxFrameBytes, writer, deadlineNs);
      }
    }
  }

  /**
   * Dedicated per-connection reader actor owning the leftover byte buffer and reassembly state.
   * Also collects the writer acknowledgements for the auto-Pong and Close frames it drives.
   */
  // local
  /** @caps (!io !actors) */
  function wsReaderLoop(fd: bigint, buf: string, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, closed: boolean, owner: Pid<WsConnReply> | null): string {
    const rself = self();
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      if (((!(owner === null)) && al_equal(p, owner))) {
        return sym("owner-down");
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReadMsg")) {
      const replyTo = __xar_msg.replyTo;
      const timeoutMs = __xar_msg.timeoutMs;
      if (al_truthy(closed)) {
        send(replyTo, WsReadAns(rself, null));
        return wsReaderLoop(fd, "", isClient, maxFrameBytes, writer, true, owner);
      } else {
        const step = wsReadMessageLoop(fd, buf, isClient, maxFrameBytes, timeoutMs, writer, 0n, 0n, null);
        const msg = wsreadstepMsg(step);
        const buf1 = wsreadstepNextBuf(step);
        const isTerm = wsreadstepTerminal(step);
        send(replyTo, WsReadAns(rself, msg));
        return wsReaderLoop(fd, (al_truthy(isTerm) ? "" : buf1), isClient, maxFrameBytes, writer, isTerm, owner);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaderDrainClose")) {
      const replyTo = __xar_msg.replyTo;
      const timeoutMs = __xar_msg.timeoutMs;
      if (al_truthy(closed)) {
        send(replyTo, WsReadAns(rself, null));
        return sym("stopped");
      } else {
        const msg = wsDrainCloseLoop(fd, buf, isClient, maxFrameBytes, writer, (sysTimeNs() + (timeoutMs * 1000000n)));
        send(replyTo, WsReadAns(rself, msg));
        return sym("stopped");
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaderStop")) {
      const replyTo = __xar_msg.replyTo;
      send(replyTo, WsReadAns(rself, null));
      return sym("stopped");
    }
    return wsReaderLoop(fd, buf, isClient, maxFrameBytes, writer, closed, owner);
  }

  /** Construct a WsConn spawning its dedicated writer and reader green actors (monitoring owner when set). */
  // local
  /** @caps (!io !fs-ro !actors) */
  function wsMakeConn(fd: bigint, isClient: boolean, opts: WsOpts, leftover: string, path: string, headers: ReadonlyMap<string, string>, owner: Pid<WsConnReply> | null): WsConn {
    const maxFb = wsoptsMaxFrameBytes(opts);
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const wrTmo = wsoptsWriteTimeoutMs(opts);
    const writer = spawn(
      (() => {
        if ((!(owner === null))) {
          monitor(owner);
        }
        return wsWriterLoop(fd, isClient, wrTmo, null, null, owner);
      }),
      null
    );
    const reader = spawn(
      (() => {
        if ((!(owner === null))) {
          monitor(owner);
        }
        return wsReaderLoop(fd, leftover, isClient, maxFb, writer, null, owner);
      }),
      null
    );
    return makeWsconn(fd, isClient, maxFb, rdTmo, writer, reader, path, headers);
  }

  /** Return default WebSocket options (4 MiB max frame/message size, 30s read, 15s write, 200ms accept poll). */
  export function acrWsDefaultOpts(): WsOpts {
    return makeWsopts(4194304n, 30000n, 15000n, 200n);
  }

  /** Send an HTTP error response on a failed WebSocket Upgrade handshake. */
  // local
  /** @caps !io */
  function sendUpgradeReject(fd: bigint, statusLine: string, body: string, tmo: bigint): boolean {
    const wire = (statusLine + "Content-Type: text/plain\r\n" + "Content-Length: " + al_str(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
    return tcpWriteAll(fd, wire, tmo);
  }

  /** Validate an HTTP/1.1 Upgrade request line "GET <path> HTTP/1.1", returning (? path). */
  // local
  function parseWsReqLine(line: string): string | null {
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
        if ((al_equal(method, "GET") && al_equal(ver, "HTTP/1.1") && al_truthy(wireAtomP(target)))) {
          return target;
        } else {
          return null;
        }
      }
    }
  }

  /** Return t if Host header value is non-empty, trimmed, and free of whitespace, CR, LF, or control bytes. */
  // local
  function wsValidHostP(host: string): boolean {
    const trimmed = trimOws(host);
    return ((al_len(trimmed) > 0n) ? (al_equal(trimmed, host) ? wireAtomP(trimmed) : null) : null);
  }

  /** Internal HTTP/1.1 Upgrade handshake allowing server connections to bind reader/writer lifetime to owner. */
  // local
  /** @caps (!io !fs-ro !actors) */
  function wsUpgradeImpl(fd: bigint, opts: WsOpts, owner: Pid<WsConnReply> | null): WsConn | null {
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const wrTmo = wsoptsWriteTimeoutMs(opts);
    const __xar_m = readHttpHdrBlock(fd, "", 16384n, rdTmo, 0n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WsHdrErr")) {
      return null;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WsHdrOk")) {
      const block = __xar_m.block;
      const rest = __xar_m.rest;
      const blen = al_len(block);
      const firstCrlf = stringFind(block, "\r\n", 0n);
      const rline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
      const path = (al_truthy(headFramingOkP(block)) ? parseWsReqLine(rline) : null);
      const hdrs = ((path === null) ? null : parseHeadersLoop(block, hdrStart, blen, new Map()));
      if (((path === null) || (hdrs === null))) {
        sendUpgradeReject(fd, "HTTP/1.1 400 Bad Request\r\n", "Bad WebSocket Upgrade Request", wrTmo);
        return null;
      } else if ((!(al_equal(al_map_get_or(hdrs, "sec-websocket-version", ""), "13")))) {
        sendUpgradeReject(fd, "HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n", "Unsupported WebSocket Version", wrTmo);
        return null;
      } else if ((!(al_truthy(wsValidHostP(al_map_get_or(hdrs, "host", ""))) &&
        al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
        al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
        al_truthy(wsValidClientKeyP(al_map_get_or(hdrs, "sec-websocket-key", "")))))) {
        sendUpgradeReject(fd, "HTTP/1.1 400 Bad Request\r\n", "Missing or Invalid WebSocket Headers", wrTmo);
        return null;
      } else {
        const accept = acrWsAcceptKey(hdrs.get("sec-websocket-key"));
        const resp = ("HTTP/1.1 101 Switching Protocols\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Accept: " + accept + "\r\n\r\n");
        if ((!(al_truthy(tcpWriteAll(fd, resp, wrTmo))))) {
          return null;
        } else {
          return wsMakeConn(fd, null, opts, rest, path, hdrs, owner);
        }
      }
    }
    return null;
  }

  /**
   * Upgrade an already-accepted TCP socket fd via RFC 6455 HTTP/1.1 Upgrade handshake.
   * Returns WsConn on success, or sends 400/426 and returns nil on invalid handshake.
   */
  /** @caps (!io !fs-ro !actors) */
  export function acrWsUpgrade(fd: bigint, opts: WsOpts): WsConn | null {
    return wsUpgradeImpl(fd, opts, null);
  }

  /** Validate HTTP/1.1 101 Switching Protocols response status line. */
  // local
  function wsStatus101P(line: string): boolean {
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
  /** @caps (!io !fs-ro !actors) */
  export function acrWsConnectOpts(host: string, port: bigint, path: string, opts: WsOpts): WsConn | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const wrTmo = wsoptsWriteTimeoutMs(opts);
    if ((!(al_truthy(wireAtomP(host)) && al_truthy(wireAtomP(reqPath))))) {
      return null;
    } else {
      const fd = net.acrTcpConnectOpt(host, port, rdTmo);
      if ((fd === null)) {
        return null;
      } else {
        const nonce16 = acrWsRandBytes(16n);
        const wsKey = acrWsBase64Encode(nonce16);
        const expectedAccept = acrWsAcceptKey(wsKey);
        const req = ("GET " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + ":" + al_str(port) + "\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Key: " + wsKey + "\r\n" + "Sec-WebSocket-Version: 13\r\n\r\n");
        if ((!(al_truthy(tcpWriteAll(fd, req, wrTmo))))) {
          net.acrTcpClose(fd);
          return null;
        } else {
          const __xar_m = readHttpHdrBlock(fd, "", 16384n, rdTmo, 0n);
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WsHdrErr")) {
            net.acrTcpClose(fd);
            return null;
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WsHdrOk")) {
            const block = __xar_m.block;
            const rest = __xar_m.rest;
            const blen = al_len(block);
            const firstCrlf = stringFind(block, "\r\n", 0n);
            const sline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
            const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
            const hdrs = (
              (al_truthy(headFramingOkP(block)) && al_truthy(wsStatus101P(sline)))
                ? parseHeadersLoop(block, hdrStart, blen, new Map())
                : null
            );
            if (((!(hdrs === null)) &&
              al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
              al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
              (!hdrs.has("sec-websocket-protocol")) &&
              (!hdrs.has("sec-websocket-extensions")) &&
              al_truthy(bytesCtEq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expectedAccept)))) {
              return wsMakeConn(fd, true, opts, rest, reqPath, hdrs, null);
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
  /** @caps (!io !fs-ro !actors) */
  export function acrWsConnect(host: string, port: bigint, path: string): WsConn | null {
    return acrWsConnectOpts(host, port, path, acrWsDefaultOpts());
  }

  /** Send a complete RFC 6455 text frame (opcode 0x1, FIN=1), rejecting invalid UTF-8 and returning t on success. */
  /** @caps !actors */
  export function acrWsSendText(conn: WsConn, text: string): boolean {
    if ((!al_truthy(wsValidUtf8P(text)))) {
      return null;
    } else {
      return writerSendFrame(wsconnWriter(conn), 1n, true, text);
    }
  }

  /** Send a complete RFC 6455 binary frame (opcode 0x2, FIN=1), returning t on success. */
  /** @caps !actors */
  export function acrWsSendBinary(conn: WsConn, data: string): boolean {
    return writerSendFrame(wsconnWriter(conn), 2n, true, data);
  }

  /** Send an individual data or continuation frame (opcode 0x0/0x1/0x2, explicit fin flag). */
  /** @caps !actors */
  export function acrWsSendFragment(conn: WsConn, opcode: bigint, fin: boolean, payload: string): boolean {
    if ((!((opcode === 0n) || (opcode === 1n) || (opcode === 2n)))) {
      return null;
    } else if (((opcode === 1n) && al_truthy(fin) && (!al_truthy(wsValidUtf8P(payload))))) {
      return null;
    } else {
      return writerSendFrame(wsconnWriter(conn), opcode, fin, payload);
    }
  }

  /** Send an RFC 6455 Ping control frame (opcode 0x9, payload <= 125 bytes), returning t on success. */
  /** @caps !actors */
  export function acrWsPing(conn: WsConn, payload: string): boolean {
    if ((al_len(payload) > 125n)) {
      return null;
    } else {
      return writerSendFrame(wsconnWriter(conn), 9n, true, payload);
    }
  }

  /** Discard reader answers left over from an earlier call; receives are synchronous, so none are current. */
  // local
  /** @caps !actors */
  function wsFlushReadAnswers(): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReadAns")) {
        return wsFlushReadAnswers();
      }
      return null;
    }
  }

  /**
   * Retire a reader that missed its answer deadline: kill it, wait for its 'down so it can send nothing
   * more, then drop any answer it sent meanwhile, so a late answer can never satisfy a later receive.
   */
  // local
  /** @caps !actors */
  function wsAbandonReader(reader: Pid<WsReaderCmd>): boolean {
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
    return wsFlushReadAnswers();
  }

  /**
   * Receive the next WebSocket message with explicit timeout-ms (handling fragmentation and Ping->Pong).
   * Returns WsMessage on data/pong/close/protocol-error, or nil on EOF/timeout. A reader that does not
   * answer within timeout-ms + 5 s is killed, so the connection then reads as closed.
   */
  /** @caps !actors */
  export function acrWsRecvTimeout(conn: WsConn, timeoutMs: bigint): WsMessage | null {
    const me = self();
    const reader = wsconnReader(conn);
    wsFlushReadAnswers();
    send(reader, WsReadMsg(me, timeoutMs));
    if ((timeoutMs < 0n)) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReadAns")) {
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
        wsAbandonReader(reader);
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReadAns")) {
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
  /** @caps !actors */
  export function acrWsRecv(conn: WsConn): WsMessage | null {
    return acrWsRecvTimeout(conn, wsconnTimeoutMs(conn));
  }

  /**
   * Abandon a wedged Close handshake: kill the reader (and with it any TLS pump) and queue WsWriterStop,
   * which the writer runs as soon as its bounded in-progress write returns, closing the socket exactly once.
   */
  // local
  /** @caps !actors */
  function wsForceTeardown(conn: WsConn): boolean {
    const me = self();
    const writer = wsconnWriter(conn);
    const reader = wsconnReader(conn);
    sup.exitActor(reader, sym("kill"));
    send(writer, WsWriterStop(me));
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
    return wsFlushReadAnswers();
  }

  /**
   * Perform a clean, idempotent RFC 6455 Close handshake (validating UTF-8 reason and wire close code),
   * stop helper actors, drain monitor notices, and close fd. Returns nil for an invalid code/reason or
   * when the writer could not finish within 5 s (the connection is then torn down forcibly).
   */
  /** @caps !actors */
  export function acrWsClose(conn: WsConn, code: bigint, reason: string): boolean {
    if (((!al_truthy(wsValidUtf8P(reason))) ||
      ((code <= 0n) && (al_len(reason) > 0n)) ||
      ((code > 0n) && (!al_truthy(wsValidCloseCodeP(code)))))) {
      return null;
    } else {
      const me = self();
      const writer = wsconnWriter(conn);
      const reader = wsconnReader(conn);
      wsFlushReadAnswers();
      wsFlushWriteAcks();
      monitor(writer);
      monitor(reader);
      send(writer, WsWriteClose(me, code, reason, null));
      const wState = (() => {
        const __xar_msg = recvTimeout(5000n); // recv-match
        if (__xar_msg === null) {
          return sym("timeout");
        } else {
          const __xar_m = __xar_msg[1];
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck")) {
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
        wsForceTeardown(conn);
        return null;
      } else {
        if (al_eq(wState, sym("sent"))) {
          send(reader, WsReaderDrainClose(me, 500n));
        } else {
          send(reader, WsReaderStop(me));
        }
        {
          const answered = (() => {
            const __xar_msg = recvTimeout(1500n); // recv-match
            if (__xar_msg === null) {
              return null;
            } else {
              const __xar_m = __xar_msg[1];
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReadAns")) {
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
        send(writer, WsWriterStop(me));
        {
          const __xar_msg = recvTimeout(2000n); // recv-match
          if (__xar_msg === null) {
            null;
          } else {
            const __xar_m = __xar_msg[1];
            if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck") &&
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
        wsFlushReadAnswers();
        return true;
      }
    }
  }

  /** Per-connection green actor: performs Upgrade handshake, invokes user handler, and cleans up. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function wsConnActor<R>(cfd: bigint, handler: ((a0: WsConn) => R), opts: WsOpts, reaper: Pid<WsReaperMsg>): string {
    const conn = wsUpgradeImpl(cfd, opts, self());
    if ((conn === null)) {
      net.acrTcpClose(cfd);
      send(reaper, WsReaperClosed(self()));
      return sym("bad-upgrade");
    } else {
      send(reaper, WsReaperTrack(self(), wsconnWriter(conn), wsconnReader(conn)));
      handler(conn);
      acrWsClose(conn, 1000n, "");
      send(reaper, WsReaperClosed(self()));
      return sym("ok");
    }
  }

  /** Cleanly close socket fd and terminate helper actors when a WebSocket connection actor crashes. */
  // local
  /** @caps (!io !actors) */
  function wsReaperCleanup(tr: WsConnTrack): boolean {
    const w = wsconntrackWriter(tr);
    const r = wsconntrackReader(tr);
    net.acrTcpClose(wsconntrackCfd(tr));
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
  /** @caps (!io !actors) */
  function wsReaperKillAll(active: ReadonlyMap<Pid<WsConnReply>, WsConnTrack>, pids: readonly Pid<WsConnReply>[], pending: WsPendingDowns): WsPendingDowns {
    if ((pids === null)) {
      return pending;
    } else {
      const cpid = head(pids);
      const tr = active.get(cpid);
      const w = wsconntrackWriter(tr);
      const r = wsconntrackReader(tr);
      const p1 = makeWspendingdowns(
        mapPut(wspendingdownsConns(pending), cpid, true),
        wspendingdownsWriters(pending),
        wspendingdownsReaders(pending)
      );
      const p2 = (
        (!(r === null))
          ? (() => {
            monitor(r);
            return makeWspendingdowns(
              wspendingdownsConns(p1),
              wspendingdownsWriters(p1),
              mapPut(wspendingdownsReaders(p1), r, true)
            );
          })()
          : p1
      );
      const p3 = (
        (!(w === null))
          ? (() => {
            monitor(w);
            return makeWspendingdowns(
              wspendingdownsConns(p2),
              mapPut(wspendingdownsWriters(p2), w, true),
              wspendingdownsReaders(p2)
            );
          })()
          : p2
      );
      net.acrTcpClose(wsconntrackCfd(tr));
      sup.exitActor(cpid, sym("kill"));
      if ((!(r === null))) {
        sup.exitActor(r, sym("kill"));
      }
      if ((!(w === null))) {
        sup.exitActor(w, sym("kill"));
      }
      return wsReaperKillAll(active, tail(pids), p3);
    }
  }

  /** Count of killed actors still owing a 'down notice across all three protocol maps. */
  // local
  function wsPendingDownsCount(pending: WsPendingDowns): bigint {
    return al_wrap((al_len(wspendingdownsConns(pending)) + al_wrap((al_len(wspendingdownsWriters(pending)) + al_len(wspendingdownsReaders(pending))))));
  }

  /** Wait for 'down from every killed connection/reader/writer actor (or deadline), cleaning up late arrivals. */
  // local
  /** @caps (!io !actors) */
  function wsReaperAwaitDowns(pending: WsPendingDowns, deadlineNs: bigint): boolean {
    if ((wsPendingDownsCount(pending) === 0n)) {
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
            return wsReaperAwaitDowns((
              al_truthy(pidp(p))
                ? (() => {
                  const cm = wspendingdownsConns(pending);
                  const wm = wspendingdownsWriters(pending);
                  const rm = wspendingdownsReaders(pending);
                  return makeWspendingdowns(
                    (cm.has(p) ? mapDel(cm, p) : cm),
                    (wm.has(p) ? mapDel(wm, p) : wm),
                    (rm.has(p) ? mapDel(rm, p) : rm)
                  );
                })()
                : pending
            ), deadlineNs);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReaperTrack")) {
            const writer = __xar_m.writer;
            const reader = __xar_m.reader;
            monitor(reader);
            monitor(writer);
            sup.exitActor(reader, sym("kill"));
            sup.exitActor(writer, sym("kill"));
            return wsReaperAwaitDowns(makeWspendingdowns(
              wspendingdownsConns(pending),
              mapPut(wspendingdownsWriters(pending), writer, true),
              mapPut(wspendingdownsReaders(pending), reader, true)
            ), deadlineNs);
          }
          if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReaperAccept")) {
            const cfd = __xar_m.cfd;
            net.acrTcpClose(cfd);
            return wsReaperAwaitDowns(pending, deadlineNs);
          }
          return null;
        }
      }
    }
  }

  /** Connection spawner & crash-cleanup reaper for supervised WebSocket servers. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function wsReaperLoop<R>(handler: ((a0: WsConn) => R), opts: WsOpts, reaperSelf: Pid<WsReaperMsg>, active: ReadonlyMap<Pid<WsConnReply>, WsConnTrack>): string {
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const cpid = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      if ((al_truthy(pidp(cpid)) && active.has(cpid))) {
        if ((!(al_eq(reason, sym("normal"))))) {
          wsReaperCleanup(active.get(cpid));
        }
        return wsReaperLoop(handler, opts, reaperSelf, mapDel(active, cpid));
      } else {
        return wsReaperLoop(handler, opts, reaperSelf, active);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperAccept")) {
      const cfd = __xar_msg.cfd;
      const cpid = spawn(
        (() => {
          return wsConnActor(cfd, handler, opts, reaperSelf);
        }),
        null
      );
      monitor(cpid);
      return wsReaperLoop(handler, opts, reaperSelf, mapPut(active, cpid, makeWsconntrack(cfd, null, null)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperTrack")) {
      const cpid = __xar_msg.cpid;
      const writer = __xar_msg.writer;
      const reader = __xar_msg.reader;
      if (active.has(cpid)) {
        const tr = active.get(cpid);
        return wsReaperLoop(handler, opts, reaperSelf, mapPut(active, cpid, makeWsconntrack(wsconntrackCfd(tr), writer, reader)));
      } else {
        return wsReaperLoop(handler, opts, reaperSelf, active);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperClosed")) {
      const cpid = __xar_msg.cpid;
      return wsReaperLoop(handler, opts, reaperSelf, (active.has(cpid) ? mapDel(active, cpid) : active));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperStop")) {
      const replyTo = __xar_msg.replyTo;
      {
        const pending = wsReaperKillAll(active, mapKeys(active), makeWspendingdowns(new Map(), new Map(), new Map()));
        wsReaperAwaitDowns(pending, (sysTimeNs() + 2000000000n));
      }
      send(replyTo, WsReaperStopped(reaperSelf));
      return sym("stopped");
    }
    return wsReaperLoop(handler, opts, reaperSelf, active);
  }

  /** Supervised TCP accept loop forwarding each accepted socket to the WebSocket reaper. */
  // local
  /** @caps (!io !actors) */
  function wsAcceptLoop(lfd: bigint, reaper: Pid<WsReaperMsg>, pollMs: bigint): string {
    const cfd = net.acrTcpAcceptOpt(lfd, pollMs);
    if ((!(cfd === null))) {
      send(reaper, WsReaperAccept(cfd));
    }
    return wsAcceptLoop(lfd, reaper, pollMs);
  }

  /** Start a supervised green-actor WebSocket server on port (0 = ephemeral) with custom WsOpts. */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrWsServeOpts<R>(port: bigint, handler: ((a0: WsConn) => R), opts: WsOpts): WsServer | null {
    const lp = net.acrTcpListenOpt(port);
    if ((lp === null)) {
      return null;
    } else {
      const lfd = head(lp);
      const boundPort = tail(lp);
      const pollMs = wsoptsAcceptPollMs(opts);
      const reaper = spawn(
        (() => {
          return wsReaperLoop(handler, opts, self(), new Map());
        }),
        null
      );
      const specs = [
        sup.acrChildSpec(
          sym("ws-listener"),
          (() => {
            return wsAcceptLoop(lfd, reaper, pollMs);
          })
        )
      ];
      const supPid: Pid<WsSupCmd> = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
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
      return makeWsserver(lfd, boundPort, supPid, reaper);
    }
  }

  /** Start a supervised green-actor WebSocket server on port (0 = ephemeral) with default WsOpts. */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrWsServe<R>(port: bigint, handler: ((a0: WsConn) => R)): WsServer | null {
    return acrWsServeOpts(port, handler, acrWsDefaultOpts());
  }

  /** Return the bound TCP port number of a running WebSocket server. */
  export function acrWsPort(srv: WsServer): bigint {
    return wsserverPort(srv);
  }

  /** Cleanly stop a running WebSocket server: stop supervisor, close listener socket, stop reaper. */
  /** @caps (!io !actors) */
  export function acrWsStop(srv: WsServer): boolean {
    const supPid = wsserverSup(srv);
    const lfd = wsserverLfd(srv);
    const reaper = wsserverReaper(srv);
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
    send(reaper, WsReaperStop(me));
    {
      const __xar_msg = recvTimeout(5000n); // recv-match
      if (__xar_msg === null) {
        sym("timeout");
      } else {
        const __xar_m = __xar_msg[1];
        if (((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReaperStopped") &&
          ((p) => al_equal(p, reaper))(__xar_m.from))) {
          const p = __xar_m.from;
          sym("ok");
        }
      }
    }
    return true;
  }

  /** Result of reading an HTTP Upgrade header block from a TLS stream; both carry the latest TLS state. */
  export type WssTlsHdr = { _tag: "WssTlsHdrOk"; tconn: tls.Tlsconnection; block: string; rest: string } | { _tag: "WssTlsHdrErr"; tconn: tls.Tlsconnection; tag: string; detail: string };
  export function WssTlsHdrOk(tconn: tls.Tlsconnection, block: string, rest: string): WssTlsHdr { return { _tag: "WssTlsHdrOk", tconn, block, rest }; }
  export function WssTlsHdrErr(tconn: tls.Tlsconnection, tag: string, detail: string): WssTlsHdr { return { _tag: "WssTlsHdrErr", tconn, tag, detail }; }

  /**
   * Result of parsing one WebSocket frame from buffered plaintext: bytes still needed past the offset,
   * a complete frame and the bytes it used, or a protocol error with its close code.
   */
  export type WssParse = { tag: "WssParseNeed"; need: bigint } | { tag: "WssParseFrame"; fin: boolean; opcode: bigint; payload: string; used: bigint } | { tag: "WssParseErr"; code: bigint; detail: string };
  export function WssParseNeed(need: bigint): WssParse { return { tag: "WssParseNeed", need }; }
  export function WssParseFrame(fin: boolean, opcode: bigint, payload: string, used: bigint): WssParse { return { tag: "WssParseFrame", fin, opcode, payload, used }; }
  export function WssParseErr(code: bigint, detail: string): WssParse { return { tag: "WssParseErr", code, detail }; }

  /** Messages accepted by a WSS TLS pump actor: credits returned by the reader as it consumes chunks. */
  export type WssPumpCmd = { tag: "WssPumpCredit"; n: bigint };
  export function WssPumpCredit(n: bigint): WssPumpCmd { return { tag: "WssPumpCredit", n }; }

  /**
   * WSS reader buffering state: plaintext buf from off, unjoined chunks (newest first) with their byte
   * count, bytes needed for progress, fragmented-message reassembly, pump EOF / terminal flags, and the
   * auto-Pong window: whether a Pong awaits the writer's acknowledgement, and the latest unanswered Ping.
   */
  export interface WssRd {
    readonly buf: string;
    readonly off: bigint;
    readonly pend: readonly string[];
    readonly pendLen: bigint;
    readonly need: bigint;
    readonly fragOp: bigint;
    readonly fragLen: bigint;
    readonly fragParts: readonly string[];
    readonly fragCount: bigint;
    readonly eof: boolean;
    readonly closed: boolean;
    readonly pongOut: boolean;
    readonly pongPend: string | null;
  }

  /** One reader step: the updated buffering state and the message to deliver (nil on timeout or EOF). */
  export interface WssRdOut {
    readonly st: WssRd;
    readonly msg: WsMessage | null;
  }

  /** Extract the underlying TCP socket descriptor from a TLSConnection. */
  // local
  function wssTlsFd(conn: tls.Tlsconnection): bigint {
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
  function wssPeerSecret(conn: tls.Tlsconnection): string {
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
  function wssUpdateOwedP(conn: tls.Tlsconnection): boolean {
    return tls.acrTlsUpdateOwed(conn);
  }

  /** Write complete plaintext data through TLS, returning the updated connection or nil (socket closed). */
  // local
  /** @caps !io */
  function wssTlsWriteAll(conn: tls.Tlsconnection, data: string): tls.Tlsconnection | null {
    return tls.acrTlsWrite(conn, data);
  }

  /** Milliseconds left before an absolute deadline (at least 1 while time remains, 0 once expired). */
  // local
  /** @caps !io */
  function wssMsLeft(deadlineNs: bigint): bigint {
    const left = (deadlineNs - sysTimeNs());
    if ((left <= 0n)) {
      return 0n;
    } else {
      return (al_div(left, 1000000n) + 1n);
    }
  }

  /** Absolute deadline for a relative timeout, or -1 for an infinite (negative) timeout. */
  // local
  /** @caps !io */
  function wssDeadline(timeoutMs: bigint): bigint {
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
  /** @caps !io */
  function wssTlsReadHttpHdr(conn: tls.Tlsconnection, buf: string, maxBytes: bigint, deadlineNs: bigint, scanFrom: bigint, emptyBudget: bigint): WssTlsHdr {
    const blen = al_len(buf);
    const idx = ((blen === 0n) ? -1n : stringFind(buf, "\r\n\r\n", scanFrom));
    if ((idx >= 0n)) {
      if ((idx > maxBytes)) {
        return WssTlsHdrErr(conn, sym("too-large"), "header too large");
      } else {
        const after = al_wrap((idx + 4n));
        return WssTlsHdrOk(conn, al_sub(buf, 0n, idx), ((after === blen) ? "" : al_sub(buf, after, blen)));
      }
    } else if ((blen >= al_wrap((maxBytes + 4n)))) {
      return WssTlsHdrErr(conn, sym("too-large"), "header too large");
    } else {
      const ms = wssMsLeft(deadlineNs);
      if ((ms <= 0n)) {
        return WssTlsHdrErr(conn, sym("timeout"), "header read timeout");
      } else {
        const rd = tls.acrTlsRead(conn, ms);
        if ((rd === null)) {
          return WssTlsHdrErr(conn, sym("eof"), "tls read failed");
        } else if ((!stringp(tail(rd)))) {
          return WssTlsHdrErr(head(rd), sym("eof"), "unexpected eof in headers");
        } else if ((al_len(tail(rd)) === 0n)) {
          if ((emptyBudget <= 0n)) {
            return WssTlsHdrErr(head(rd), sym("eof"), "empty record flood");
          } else {
            return wssTlsReadHttpHdr(head(rd), buf, maxBytes, deadlineNs, scanFrom, al_wrap((emptyBudget - 1n)));
          }
        } else {
          return wssTlsReadHttpHdr(head(rd), (buf + tail(rd)), maxBytes, deadlineNs, ((blen > 3n) ? al_wrap((blen - 3n)) : 0n), 32n);
        }
      }
    }
  }

  /** Finish parsing once header and payload length are known: wait for the whole frame, then unmask it. */
  // local
  function wssParseBody(buf: string, off: bigint, n: bigint, fin: boolean, opcode: bigint, masked: boolean, hlen: bigint, plen: bigint): WssParse {
    const mlen = (al_truthy(masked) ? 4n : 0n);
    const total = al_wrap((al_wrap((hlen + mlen)) + plen));
    if ((n < total)) {
      return WssParseNeed(total);
    } else {
      const pstart = al_wrap((off + al_wrap((hlen + mlen))));
      return WssParseFrame(
        fin,
        opcode,
        (
          al_truthy(masked)
            ? wsUnmask(buf, pstart, plen, al_wrap((off + hlen)))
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
  function wssParseFrame(buf: string, off: bigint, isClient: boolean, maxFrameBytes: bigint): WssParse {
    const n = al_wrap((al_len(buf) - off));
    if ((n < 2n)) {
      return WssParseNeed(2n);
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
        return WssParseErr(1002n, "non-zero RSV bits");
      } else if ((!al_truthy(wsValidOpcodeP(opcode)))) {
        return WssParseErr(1002n, "unsupported opcode");
      } else if ((al_truthy(isCtrl) && (!al_truthy(fin)))) {
        return WssParseErr(1002n, "fragmented control frame");
      } else if ((al_truthy(isCtrl) && (len7 > 125n))) {
        return WssParseErr(1002n, "control frame payload > 125");
      } else if (((!al_truthy(isClient)) && (!al_truthy(masked)))) {
        return WssParseErr(1002n, "unmasked client frame");
      } else if ((al_truthy(isClient) && al_truthy(masked))) {
        return WssParseErr(1002n, "masked server frame");
      } else if ((len7 <= 125n)) {
        if ((len7 > maxFrameBytes)) {
          return WssParseErr(1009n, "frame exceeds max-frame-bytes");
        } else {
          return wssParseBody(buf, off, n, fin, opcode, masked, 2n, len7);
        }
      } else if ((n < hlen)) {
        return WssParseNeed(hlen);
      } else if ((len7 === 126n)) {
        const plen = u16BeAt(buf, al_wrap((off + 2n)));
        if ((plen < 126n)) {
          return WssParseErr(1002n, "non-minimal 16-bit payload length");
        } else if ((plen > maxFrameBytes)) {
          return WssParseErr(1009n, "frame exceeds max-frame-bytes");
        } else {
          return wssParseBody(buf, off, n, fin, opcode, masked, 4n, plen);
        }
      } else {
        const hi = u32BeAt(buf, al_wrap((off + 2n)));
        const lo = u32BeAt(buf, al_wrap((off + 6n)));
        const maxHi = (maxFrameBytes >> 32n);
        const maxLo = (maxFrameBytes & 4294967295n);
        if ((!((hi & 2147483648n) === 0n))) {
          return WssParseErr(1002n, "64-bit payload length has MSB set");
        } else if (((hi === 0n) && (lo < 65536n))) {
          return WssParseErr(1002n, "non-minimal 64-bit payload length");
        } else if (((hi > maxHi) || ((hi === maxHi) && (lo > maxLo)))) {
          return WssParseErr(1009n, "frame exceeds max-frame-bytes");
        } else {
          return wssParseBody(buf, off, n, fin, opcode, masked, 10n, (al_wrap((hi << 32n)) | lo));
        }
      }
    }
  }

  /** Maximum frames (including empty continuations) in one fragmented message. */
  // local
  function wssMaxFragments(): bigint {
    return 65536n;
  }

  /** Plaintext chunks the pump may forward before it must wait for reader credit. */
  // local
  function wssPumpWindow(): bigint {
    return 16n;
  }

  /** Fresh reader state holding the plaintext left over from the HTTP upgrade. */
  // local
  function wssRdInit(leftover: string): WssRd {
    return makeWssrd(leftover, 0n, null, 0n, 2n, 0n, 0n, null, 0n, null, null, null, null);
  }

  /** Copy a reader state with new buffer position, need, and fragment state. */
  // local
  function wssRdWith(st: WssRd, buf: string, off: bigint, need: bigint, fragOp: bigint, fragLen: bigint, fragParts: readonly string[], fragCount: bigint): WssRd {
    return makeWssrd(
      buf,
      off,
      wssrdPend(st),
      wssrdPendLen(st),
      need,
      fragOp,
      fragLen,
      fragParts,
      fragCount,
      wssrdEof(st),
      wssrdClosed(st),
      wssrdPongOut(st),
      wssrdPongPend(st)
    );
  }

  /** Terminal reader state: every buffer released and further reads answered with nil. */
  // local
  function wssRdClosed(st: WssRd): WssRd {
    return makeWssrd("", 0n, null, 0n, 2n, 0n, 0n, null, 0n, true, true, null, null);
  }

  /** Join pending chunks onto the unread tail of buf in one copy. */
  // local
  function wssRdCompact(st: WssRd): WssRd {
    const buf = wssrdBuf(st);
    const tail_2 = al_sub(buf, wssrdOff(st), al_len(buf));
    return makeWssrd(
      bytesConcat(cons(tail_2, reverse(wssrdPend(st)))),
      0n,
      null,
      0n,
      wssrdNeed(st),
      wssrdFragOp(st),
      wssrdFragLen(st),
      wssrdFragParts(st),
      wssrdFragCount(st),
      wssrdEof(st),
      wssrdClosed(st),
      wssrdPongOut(st),
      wssrdPongPend(st)
    );
  }

  /** Queue one plaintext chunk from the pump without copying the buffer. */
  // local
  function wssRdAddChunk(st: WssRd, chunk: string): WssRd {
    return makeWssrd(
      wssrdBuf(st),
      wssrdOff(st),
      cons(chunk, wssrdPend(st)),
      al_wrap((wssrdPendLen(st) + al_len(chunk))),
      wssrdNeed(st),
      wssrdFragOp(st),
      wssrdFragLen(st),
      wssrdFragParts(st),
      wssrdFragCount(st),
      wssrdEof(st),
      wssrdClosed(st),
      wssrdPongOut(st),
      wssrdPongPend(st)
    );
  }

  /** Record that the pump finished (TLS EOF, close_notify, or a terminal TLS error). */
  // local
  function wssRdSetEof(st: WssRd): WssRd {
    return makeWssrd(
      wssrdBuf(st),
      wssrdOff(st),
      wssrdPend(st),
      wssrdPendLen(st),
      wssrdNeed(st),
      wssrdFragOp(st),
      wssrdFragLen(st),
      wssrdFragParts(st),
      wssrdFragCount(st),
      true,
      wssrdClosed(st),
      wssrdPongOut(st),
      wssrdPongPend(st)
    );
  }

  /** Copy a reader state with a new auto-Pong window (in-flight flag and pending Ping payload). */
  // local
  function wssRdPong(st: WssRd, out: boolean, pending: string | null): WssRd {
    return makeWssrd(
      wssrdBuf(st),
      wssrdOff(st),
      wssrdPend(st),
      wssrdPendLen(st),
      wssrdNeed(st),
      wssrdFragOp(st),
      wssrdFragLen(st),
      wssrdFragParts(st),
      wssrdFragCount(st),
      wssrdEof(st),
      wssrdClosed(st),
      out,
      pending
    );
  }

  /**
   * Queue a frame on the writer without waiting for its acknowledgement, so a backpressured writer cannot
   * stretch a receive past its deadline; the acknowledgement comes back to this reader.
   */
  // local
  /** @caps !actors */
  function wssPostFrame(writer: Pid<WsWriterCmd>, opcode: bigint, payload: string): boolean {
    const me: Pid<WsWriterReply> = self();
    return send(writer, WsWriteFrame(me, opcode, true, payload));
  }

  /**
   * Answer a Ping. At most one Pong is in flight: while the writer has not acknowledged it, only the
   * latest Ping payload is remembered (RFC 6455 5.5.3), so a Ping flood cannot queue unbounded Pong
   * records on the writer or acknowledgements on this reader.
   */
  // local
  /** @caps !actors */
  function wssRdQueuePong(st: WssRd, writer: Pid<WsWriterCmd>, payload: string): WssRd {
    if (al_truthy(wssrdPongOut(st))) {
      return wssRdPong(st, true, payload);
    } else {
      wssPostFrame(writer, 10n, payload);
      return wssRdPong(st, true, null);
    }
  }

  /**
   * A writer acknowledgement retires the in-flight Pong: send the latest pending Ping's Pong, if any,
   * or leave the window empty. Terminal states ignore it (only the Close acknowledgement remains).
   */
  // local
  /** @caps !actors */
  function wssRdPongAcked(st: WssRd, writer: Pid<WsWriterCmd>): WssRd {
    const pending = wssrdPongPend(st);
    if (al_truthy(wssrdClosed(st))) {
      return st;
    } else if ((pending === null)) {
      return wssRdPong(st, null, null);
    } else {
      wssPostFrame(writer, 10n, pending);
      return wssRdPong(st, true, null);
    }
  }

  /** Queue a Close frame (at most once per connection) on the writer, optionally closing the transport. */
  // local
  /** @caps !actors */
  function wssPostClose(writer: Pid<WsWriterCmd>, code: bigint, reason: string, shutdown: boolean): boolean {
    const me: Pid<WsWriterReply> = self();
    return send(writer, WsWriteClose(me, code, reason, shutdown));
  }

  /** Fail the connection with a protocol error: queue the Close and deliver a terminal 'error message. */
  // local
  /** @caps !actors */
  function wssRdFail(writer: Pid<WsWriterCmd>, code: bigint, detail: string): WssRdOut {
    wssPostClose(writer, code, detail, null);
    return makeWssrdout(wssRdClosed(wssRdInit("")), makeWsmessage(sym("error"), detail, code));
  }

  /** Handle a validated peer Close frame: check status code and UTF-8 reason, echo Close, and finish. */
  // local
  /** @caps !actors */
  function wssRdCloseFrame(writer: Pid<WsWriterCmd>, payload: string): WssRdOut {
    const plen = al_len(payload);
    const done = wssRdClosed(wssRdInit(""));
    if ((plen === 0n)) {
      wssPostClose(writer, 0n, "", null);
      return makeWssrdout(done, makeWsmessage(sym("close"), "", 1005n));
    } else if ((plen === 1n)) {
      return wssRdFail(writer, 1002n, "invalid close payload length");
    } else {
      const code = u16BeAt(payload, 0n);
      const reason = ((plen > 2n) ? al_sub(payload, 2n, plen) : "");
      if ((!al_truthy(wsValidCloseCodeP(code)))) {
        return wssRdFail(writer, 1002n, "invalid close status code");
      } else if ((!al_truthy(wsValidUtf8P(reason)))) {
        return wssRdFail(writer, 1007n, "invalid UTF-8 in close reason");
      } else {
        wssPostClose(writer, code, reason, null);
        return makeWssrdout(done, makeWsmessage(sym("close"), reason, code));
      }
    }
  }

  /**
   * Wait (until the deadline, -1 = forever) for the pump's next chunk or EOF, returning credit for each
   * chunk consumed and retiring the in-flight Pong on each writer acknowledgement; on timeout the state is
   * returned with a nil message.
   */
  // local
  /** @caps (!io !actors) */
  function wssRdWait(st: WssRd, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, pump: Pid<WssPumpCmd> | null, deadlineNs: bigint): WssRdOut {
    const ms = ((deadlineNs < 0n) ? -1n : wssMsLeft(deadlineNs));
    if ((ms === 0n)) {
      return makeWssrdout(st, null);
    } else if ((ms < 0n)) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaderPumpData")) {
        const chunk = __xar_msg.chunk;
        if ((pump === null)) {
          null;
        } else {
          send(pump, WssPumpCredit(1n));
        }
        return wssRdNext(wssRdAddChunk(st, chunk), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaderPumpEof")) {
        return wssRdNext(wssRdSetEof(st), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteAck")) {
        return wssRdWait(wssRdPongAcked(st, writer), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      return null;
    } else {
      const __xar_msg = recvTimeout(ms); // recv-match
      if (__xar_msg === null) {
        return makeWssrdout(st, null);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReaderPumpData")) {
          const chunk = __xar_m.chunk;
          if ((pump === null)) {
            null;
          } else {
            send(pump, WssPumpCredit(1n));
          }
          return wssRdNext(wssRdAddChunk(st, chunk), isClient, maxFrameBytes, writer, pump, deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsReaderPumpEof")) {
          return wssRdNext(wssRdSetEof(st), isClient, maxFrameBytes, writer, pump, deadlineNs);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WsWriteAck")) {
          return wssRdWait(wssRdPongAcked(st, writer), isClient, maxFrameBytes, writer, pump, deadlineNs);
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
  /** @caps (!io !actors) */
  function wssRdFrame(st: WssRd, fin: boolean, opcode: bigint, payload: string, used: bigint, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, pump: Pid<WssPumpCmd> | null, deadlineNs: bigint): WssRdOut {
    const fragOp = wssrdFragOp(st);
    const fragLen = wssrdFragLen(st);
    const parts = wssrdFragParts(st);
    const fcount = wssrdFragCount(st);
    const buf = wssrdBuf(st);
    const off1 = al_wrap((wssrdOff(st) + used));
    const plen = al_len(payload);
    if ((opcode === 9n)) {
      return wssRdNext(wssRdQueuePong(wssRdWith(st, buf, off1, 2n, fragOp, fragLen, parts, fcount), writer, payload), isClient, maxFrameBytes, writer, pump, deadlineNs);
    } else if ((opcode === 10n)) {
      const st1 = wssRdWith(st, buf, off1, 2n, fragOp, fragLen, parts, fcount);
      if ((fragOp > 0n)) {
        return wssRdNext(st1, isClient, maxFrameBytes, writer, pump, deadlineNs);
      } else {
        return makeWssrdout(st1, makeWsmessage(sym("pong"), payload, 0n));
      }
    } else if ((opcode === 8n)) {
      return wssRdCloseFrame(writer, payload);
    } else if ((opcode === 0n)) {
      if ((fragOp === 0n)) {
        return wssRdFail(writer, 1002n, "unexpected continuation frame");
      } else if ((plen > al_wrap((maxFrameBytes - fragLen)))) {
        return wssRdFail(writer, 1009n, "fragmented message exceeds max-frame-bytes");
      } else if ((fcount >= wssMaxFragments())) {
        return wssRdFail(writer, 1009n, "fragmented message has too many frames");
      } else if (al_truthy(fin)) {
        const full = bytesConcat(reverse(((plen === 0n) ? parts : cons(payload, parts))));
        if (((fragOp === 1n) && (!al_truthy(wsValidUtf8P(full))))) {
          return wssRdFail(writer, 1007n, "invalid UTF-8 in text message");
        } else {
          return makeWssrdout(
            wssRdWith(st, buf, off1, 2n, 0n, 0n, null, 0n),
            makeWsmessage(((fragOp === 1n) ? sym("text") : sym("binary")), full, 0n)
          );
        }
      } else {
        return wssRdNext(wssRdWith(st, buf, off1, 2n, fragOp, al_wrap((fragLen + plen)), ((plen === 0n) ? parts : cons(payload, parts)), al_wrap((fcount + 1n))), isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
    } else if ((fragOp > 0n)) {
      return wssRdFail(writer, 1002n, "data frame interleaved in fragmented message");
    } else if (al_truthy(fin)) {
      if (((opcode === 1n) && (!al_truthy(wsValidUtf8P(payload))))) {
        return wssRdFail(writer, 1007n, "invalid UTF-8 in text frame");
      } else {
        return makeWssrdout(
          wssRdWith(st, buf, off1, 2n, 0n, 0n, null, 0n),
          makeWsmessage(((opcode === 1n) ? sym("text") : sym("binary")), payload, 0n)
        );
      }
    } else {
      return wssRdNext(wssRdWith(st, buf, off1, 2n, opcode, plen, ((plen === 0n) ? null : [payload]), 1n), isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
  }

  /**
   * Produce the next complete message from buffered plaintext, pulling pump chunks until the deadline.
   * Pending chunks are joined only once enough bytes for the next parse step have arrived.
   */
  // local
  /** @caps (!io !actors) */
  function wssRdNext(st: WssRd, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, pump: Pid<WssPumpCmd> | null, deadlineNs: bigint): WssRdOut {
    const avail = al_wrap((al_wrap((al_len(wssrdBuf(st)) - wssrdOff(st))) + wssrdPendLen(st)));
    if (al_truthy(wssrdClosed(st))) {
      return makeWssrdout(st, null);
    } else if (((!(wssrdPend(st) === null)) && (avail >= wssrdNeed(st)))) {
      return wssRdNext(wssRdCompact(st), isClient, maxFrameBytes, writer, pump, deadlineNs);
    } else {
      const __xar_m = wssParseFrame(wssrdBuf(st), wssrdOff(st), isClient, maxFrameBytes);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WssParseErr")) {
        const code = __xar_m.code;
        const detail = __xar_m.detail;
        return wssRdFail(writer, code, detail);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WssParseFrame")) {
        const fin = __xar_m.fin;
        const opcode = __xar_m.opcode;
        const payload = __xar_m.payload;
        const used = __xar_m.used;
        return wssRdFrame(st, fin, opcode, payload, used, isClient, maxFrameBytes, writer, pump, deadlineNs);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WssParseNeed")) {
        const k = __xar_m.need;
        const st1 = wssRdWith(st, wssrdBuf(st), wssrdOff(st), k, wssrdFragOp(st), wssrdFragLen(st), wssrdFragParts(st), wssrdFragCount(st));
        if (((!(wssrdPend(st) === null)) && (avail >= k))) {
          return wssRdNext(wssRdCompact(st1), isClient, maxFrameBytes, writer, pump, deadlineNs);
        } else if (al_truthy(wssrdEof(st))) {
          return makeWssrdout(wssRdClosed(st), null);
        } else {
          return wssRdWait(st1, isClient, maxFrameBytes, writer, pump, deadlineNs);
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
  /** @caps (!io !actors) */
  function wssRdDrain(st: WssRd, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, pump: Pid<WssPumpCmd> | null, deadlineNs: bigint): WsMessage | null {
    const out = wssRdNext(st, isClient, maxFrameBytes, writer, pump, deadlineNs);
    const msg = wssrdoutMsg(out);
    const st1 = wssrdoutSt(out);
    if (((msg === null) || al_truthy(wssrdClosed(st1)))) {
      return msg;
    } else if ((al_eq(wsmessageKind(msg), sym("close")) || al_eq(wsmessageKind(msg), sym("error")))) {
      return msg;
    } else {
      return wssRdDrain(st1, isClient, maxFrameBytes, writer, pump, deadlineNs);
    }
  }

  /**
   * Collect returned credits without blocking, then block for credit while the window is full; a dead
   * reader never returns credit, but its link then kills the pump.
   */
  // local
  /** @caps !actors */
  function wssPumpCredits(inflight: bigint): bigint {
    if ((inflight >= wssPumpWindow())) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WssPumpCredit")) {
        const n = __xar_msg.n;
        return wssPumpCredits(al_wrap((inflight - n)));
      }
      return null;
    } else {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return inflight;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "WssPumpCredit")) {
          const n = __xar_m.n;
          return wssPumpCredits(al_wrap((inflight - n)));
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
  /** @caps (!io !actors) */
  function wssPumpLoop(conn: tls.Tlsconnection, reader: Pid<WsReaderCmd>, writer: Pid<WsWriterCmd>, peerSecret: string, inflight: bigint): string {
    const credit = wssPumpCredits(inflight);
    const rd = tls.acrTlsRead(conn, -1n);
    if ((rd === null)) {
      send(reader, WsReaderPumpEof());
      return sym("tls-error");
    } else if ((!stringp(tail(rd)))) {
      send(reader, WsReaderPumpEof());
      return sym("close-notify");
    } else {
      const c1 = head(rd);
      const chunk = tail(rd);
      const sec1 = wssPeerSecret(c1);
      if ((al_truthy(wssUpdateOwedP(c1)) && (!(al_equal(sec1, peerSecret))))) {
        send(writer, WsWriteKeyUpdate());
      }
      if ((al_len(chunk) === 0n)) {
        return wssPumpLoop(c1, reader, writer, sec1, credit);
      } else {
        send(reader, WsReaderPumpData(chunk));
        return wssPumpLoop(c1, reader, writer, sec1, al_wrap((credit + 1n)));
      }
    }
  }

  /**
   * Dedicated WSS writer actor serializing outgoing frames through TLS (never reuses AEAD nonces). It
   * also answers a KeyUpdate the peer requested and sends close_notify with its latest state.
   */
  // local
  /** @caps (!io !fs-ro !actors) */
  function wssWriterLoop(conn: tls.Tlsconnection | null, isClient: boolean, closeSent: boolean, connClosed: boolean, owner: Pid<WsConnReply> | null): string {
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
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteFrame")) {
      const replyTo = __xar_msg.replyTo;
      const opcode = __xar_msg.opcode;
      const fin = __xar_msg.fin;
      const payload = __xar_msg.payload;
      if ((al_truthy(closeSent) || al_truthy(connClosed) || (conn === null))) {
        send(replyTo, WsWriteAck(wself, null, true));
        return wssWriterLoop(conn, isClient, closeSent, connClosed, owner);
      } else {
        const mask4 = (al_truthy(isClient) ? acrWsRandBytes(4n) : "");
        const wire = encodeWsFrame(opcode, fin, isClient, mask4, payload);
        const c1 = wssTlsWriteAll(conn, wire);
        const ok = al_bool((!(c1 === null)));
        send(replyTo, WsWriteAck(wself, ok, null));
        return wssWriterLoop((al_truthy(ok) ? c1 : conn), isClient, closeSent, al_bool((!al_truthy(ok))), owner);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteKeyUpdate")) {
      if ((al_truthy(connClosed) || (conn === null))) {
        return wssWriterLoop(conn, isClient, closeSent, connClosed, owner);
      } else {
        const c1 = tls.acrTlsKeyUpdate(conn, null);
        return wssWriterLoop(((c1 === null) ? conn : c1), isClient, closeSent, al_bool((c1 === null)), owner);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteClose")) {
      const replyTo = __xar_msg.replyTo;
      const code = __xar_msg.code;
      const reason = __xar_msg.reason;
      const shutdownFd = __xar_msg.shutdownFd;
      const already = closeSent;
      const c1 = (
        (al_truthy(closeSent) || al_truthy(connClosed) || (conn === null))
          ? conn
          : (() => {
            const payload = encodeClosePayload(code, reason);
            const mask4 = (al_truthy(isClient) ? acrWsRandBytes(4n) : "");
            const wire = encodeWsFrame(8n, true, isClient, mask4, payload);
            return wssTlsWriteAll(conn, wire);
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
      send(replyTo, WsWriteAck(wself, ok, already));
      return wssWriterLoop(((c1 === null) ? conn : c1), isClient, true, nextClosed, owner);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriterStop")) {
      const replyTo = __xar_msg.replyTo;
      if (((!al_truthy(connClosed)) && (!(conn === null)))) {
        tls.acrTlsClose(conn);
      }
      send(replyTo, WsWriteAck(wself, true, true));
      return sym("stopped");
    }
    return wssWriterLoop(conn, isClient, closeSent, connClosed, owner);
  }

  /**
   * Unlink (so its death cannot propagate back to the reader), kill the pump if still running, and wait
   * briefly for its 'down so it is gone before the writer closes the socket.
   */
  // local
  /** @caps !actors */
  function wssStopPump(pump: Pid<WssPumpCmd> | null): boolean {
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
  /** @caps !actors */
  function wssRdTerminal(isClient: boolean, writer: Pid<WsWriterCmd>, pump: Pid<WssPumpCmd> | null, owner: Pid<WsConnReply> | null): boolean {
    wssStopPump(pump);
    if ((al_truthy(isClient) && (owner === null))) {
      return wssPostClose(writer, 0n, "", true);
    } else {
      return null;
    }
  }

  /**
   * Dedicated WSS reader actor: owns buffered plaintext and reassembly state, answers each request by its
   * deadline, and leaves pump chunks in its mailbox between requests (preserving TLS backpressure).
   */
  // local
  /** @caps (!io !actors) */
  function wssReaderLoop(st: WssRd, isClient: boolean, maxFrameBytes: bigint, writer: Pid<WsWriterCmd>, pump: Pid<WssPumpCmd> | null, owner: Pid<WsConnReply> | null): string {
    const rself = self();
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const p = head(tail(__xar_msg));
      if (((!(owner === null)) && al_equal(p, owner))) {
        wssStopPump(pump);
        return sym("owner-down");
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReadMsg")) {
      const replyTo = __xar_msg.replyTo;
      const timeoutMs = __xar_msg.timeoutMs;
      const out = wssRdNext(st, isClient, maxFrameBytes, writer, pump, wssDeadline(timeoutMs));
      const st1 = wssrdoutSt(out);
      const nowClosed = (al_truthy(wssrdClosed(st1)) ? al_bool((!al_truthy(wssrdClosed(st)))) : null);
      if (al_truthy(nowClosed)) {
        wssRdTerminal(isClient, writer, pump, owner);
      }
      send(replyTo, WsReadAns(rself, wssrdoutMsg(out)));
      return wssReaderLoop(st1, isClient, maxFrameBytes, writer, (al_truthy(wssrdClosed(st1)) ? null : pump), owner);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaderDrainClose")) {
      const replyTo = __xar_msg.replyTo;
      const timeoutMs = __xar_msg.timeoutMs;
      const msg = (
        al_truthy(wssrdClosed(st))
          ? null
          : wssRdDrain(st, isClient, maxFrameBytes, writer, pump, wssDeadline(timeoutMs))
      );
      wssStopPump(pump);
      send(replyTo, WsReadAns(rself, msg));
      return sym("stopped");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaderStop")) {
      const replyTo = __xar_msg.replyTo;
      wssStopPump(pump);
      send(replyTo, WsReadAns(rself, null));
      return sym("stopped");
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsWriteAck")) {
      return wssReaderLoop(wssRdPongAcked(st, writer), isClient, maxFrameBytes, writer, pump, owner);
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      return wssReaderLoop(st, isClient, maxFrameBytes, writer, pump, owner);
    }
    return null;
  }

  /**
   * Construct a WsConn for WSS: the writer gets the sending half of the TLS state and the reader spawns a
   * linked pump with the receiving half (so killing the reader also stops the pump).
   */
  // local
  /** @caps (!io !fs-ro !actors) */
  function wssMakeConn(conn: tls.Tlsconnection, isClient: boolean, opts: WsOpts, leftover: string, path: string, headers: ReadonlyMap<string, string>, owner: Pid<WsConnReply> | null): WsConn {
    const maxFb = wsoptsMaxFrameBytes(opts);
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const fd = wssTlsFd(conn);
    const writer: Pid<WsWriterCmd> = spawn(
      (() => {
        if ((!(owner === null))) {
          monitor(owner);
        }
        return wssWriterLoop(conn, isClient, null, null, owner);
      }),
      null
    );
    const reader: Pid<WsReaderCmd> = spawn(
      (() => {
        if ((!(owner === null))) {
          monitor(owner);
        }
        const rself: Pid<WsReaderCmd> = self();
        const pump: Pid<WssPumpCmd> = spawn(
          (() => {
            sup.link(rself);
            return wssPumpLoop(conn, rself, writer, wssPeerSecret(conn), 0n);
          }),
          null
        );
        return wssReaderLoop(wssRdInit(leftover), isClient, maxFb, writer, pump, owner);
      }),
      null
    );
    return makeWsconn(fd, isClient, maxFb, rdTmo, writer, reader, path, headers);
  }

  /**
   * Send an HTTP rejection over TLS, then close with the state returned by that write (never an older
   * one, so close_notify cannot reuse the response's AEAD nonce); a nil write already closed the socket.
   */
  // local
  /** @caps !io */
  function wssReject(conn: tls.Tlsconnection, wire: string): boolean {
    const c1 = wssTlsWriteAll(conn, wire);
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
  /** @caps (!io !fs-ro !actors) */
  function wssUpgradeImpl(tlsConn: tls.Tlsconnection, opts: WsOpts, owner: Pid<WsConnReply> | null): WsConn | null {
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const __xar_m = wssTlsReadHttpHdr(tlsConn, "", 16384n, wssDeadline(((rdTmo > 0n) ? rdTmo : 15000n)), 0n, 32n);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WssTlsHdrErr")) {
      const c1 = __xar_m.tconn;
      tls.acrTlsClose(c1);
      return null;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WssTlsHdrOk")) {
      const c1 = __xar_m.tconn;
      const block = __xar_m.block;
      const rest = __xar_m.rest;
      const blen = al_len(block);
      const firstCrlf = stringFind(block, "\r\n", 0n);
      const rline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
      const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
      const path = (al_truthy(headFramingOkP(block)) ? parseWsReqLine(rline) : null);
      const hdrs = ((path === null) ? null : parseHeadersLoop(block, hdrStart, blen, new Map()));
      if (((path === null) || (hdrs === null))) {
        wssReject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
        return null;
      } else if ((!(al_equal(al_map_get_or(hdrs, "sec-websocket-version", ""), "13")))) {
        wssReject(c1, ("HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n" + "Content-Length: 0\r\nConnection: close\r\n\r\n"));
        return null;
      } else if ((!(al_truthy(wsValidHostP(al_map_get_or(hdrs, "host", ""))) &&
        al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
        al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
        al_truthy(wsValidClientKeyP(al_map_get_or(hdrs, "sec-websocket-key", "")))))) {
        wssReject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
        return null;
      } else {
        const accept = acrWsAcceptKey(hdrs.get("sec-websocket-key"));
        const resp = ("HTTP/1.1 101 Switching Protocols\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Accept: " + accept + "\r\n\r\n");
        const c2 = wssTlsWriteAll(c1, resp);
        if ((c2 === null)) {
          return null;
        } else {
          return wssMakeConn(c2, null, opts, rest, path, hdrs, owner);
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
  /** @caps (!io !fs-ro !actors) */
  function wssClientUpgrade(tlsConn: tls.Tlsconnection, host: string, port: bigint, reqPath: string, opts: WsOpts): WsConn | null {
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const nonce16 = acrWsRandBytes(16n);
    const wsKey = acrWsBase64Encode(nonce16);
    const expectedAccept = acrWsAcceptKey(wsKey);
    const req = ("GET " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + ":" + al_str(port) + "\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Key: " + wsKey + "\r\n" + "Sec-WebSocket-Version: 13\r\n\r\n");
    const c1 = wssTlsWriteAll(tlsConn, req);
    if ((c1 === null)) {
      return null;
    } else {
      const __xar_m = wssTlsReadHttpHdr(c1, "", 16384n, wssDeadline(((rdTmo > 0n) ? rdTmo : 15000n)), 0n, 32n);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WssTlsHdrErr")) {
        const c2 = __xar_m.tconn;
        tls.acrTlsClose(c2);
        return null;
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "WssTlsHdrOk")) {
        const c2 = __xar_m.tconn;
        const block = __xar_m.block;
        const rest = __xar_m.rest;
        const blen = al_len(block);
        const firstCrlf = stringFind(block, "\r\n", 0n);
        const sline = ((firstCrlf >= 0n) ? al_sub(block, 0n, firstCrlf) : block);
        const hdrStart = ((firstCrlf >= 0n) ? al_wrap((firstCrlf + 2n)) : blen);
        const hdrs = (
          (al_truthy(headFramingOkP(block)) && al_truthy(wsStatus101P(sline)))
            ? parseHeadersLoop(block, hdrStart, blen, new Map())
            : null
        );
        if (((!(hdrs === null)) &&
          al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
          al_truthy(headerHasTokenCi(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
          (!hdrs.has("sec-websocket-protocol")) &&
          (!hdrs.has("sec-websocket-extensions")) &&
          al_truthy(bytesCtEq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expectedAccept)))) {
          return wssMakeConn(c2, true, opts, rest, reqPath, hdrs, null);
        } else {
          tls.acrTlsClose(c2);
          return null;
        }
      }
      return null;
    }
  }

  /** Connect as a WSS client with Ed25519 public key pinning. */
  /** @caps (!io !fs-ro !actors) */
  export function acrWssConnectPinned(host: string, port: bigint, path: string, expectedPub: string, opts: WsOpts): WsConn | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    const rdTmo = wsoptsReadTimeoutMs(opts);
    if ((!(al_truthy(wireAtomP(host)) && al_truthy(wireAtomP(reqPath))))) {
      return null;
    } else {
      const tlsConn = tls.acrTlsConnectPinned(host, port, expectedPub, rdTmo);
      if ((tlsConn === null)) {
        return null;
      } else {
        return wssClientUpgrade(tlsConn, host, port, reqPath, opts);
      }
    }
  }

  /** Connect as a WSS client with CA-based certificate validation. */
  /** @caps (!io !fs-ro !actors) */
  export function acrWssConnectCa(host: string, port: bigint, sni: string, path: string, caPemOrPath: string, opts: WsOpts): WsConn | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if ((!(al_truthy(wireAtomP(host)) && al_truthy(wireAtomP(reqPath))))) {
      return null;
    } else {
      const tlsConn = tls.acrTlsConnectCa(host, port, sni, caPemOrPath);
      if ((tlsConn === null)) {
        return null;
      } else {
        return wssClientUpgrade(tlsConn, host, port, reqPath, opts);
      }
    }
  }

  /**
   * Per-connection WSS green actor: runs the TLS handshake on the raw socket the reaper already tracks
   * (so a stalled client blocks only itself and is closed on stop), then upgrades and runs the handler.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function wssConnActor<R>(cfd: bigint, certDer: string, privSeed: string, handler: ((a0: WsConn) => R), opts: WsOpts, reaper: Pid<WsReaperMsg>): string {
    const rdTmo = wsoptsReadTimeoutMs(opts);
    const tlsConn = tls.acrTlsAcceptFd(cfd, certDer, privSeed, ((rdTmo > 0n) ? rdTmo : 15000n));
    if ((tlsConn === null)) {
      send(reaper, WsReaperClosed(self()));
      return sym("bad-handshake");
    } else {
      const wsConn = wssUpgradeImpl(tlsConn, opts, self());
      if ((wsConn === null)) {
        send(reaper, WsReaperClosed(self()));
        return sym("bad-upgrade");
      } else {
        send(reaper, WsReaperTrack(self(), wsconnWriter(wsConn), wsconnReader(wsConn)));
        handler(wsConn);
        acrWsClose(wsConn, 1000n, "");
        send(reaper, WsReaperClosed(self()));
        return sym("ok");
      }
    }
  }

  /**
   * WSS reaper: takes ownership of each accepted socket before its handshake, spawns its connection
   * actor, and closes sockets / kills helpers of crashed or (on stop) still-running connections.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function wssReaperLoop<R>(certDer: string, privSeed: string, handler: ((a0: WsConn) => R), opts: WsOpts, reaperSelf: Pid<WsReaperMsg>, active: ReadonlyMap<Pid<WsConnReply>, WsConnTrack>): string {
    const __xar_msg = recv(); // recv-match
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const cpid = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      if ((al_truthy(pidp(cpid)) && active.has(cpid))) {
        if ((!(al_eq(reason, sym("normal"))))) {
          wsReaperCleanup(active.get(cpid));
        }
        return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, mapDel(active, cpid));
      } else {
        return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperAccept")) {
      const cfd = __xar_msg.cfd;
      const cpid = spawn(
        (() => {
          return wssConnActor(cfd, certDer, privSeed, handler, opts, reaperSelf);
        }),
        null
      );
      monitor(cpid);
      return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, mapPut(active, cpid, makeWsconntrack(cfd, null, null)));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperTrack")) {
      const cpid = __xar_msg.cpid;
      const writer = __xar_msg.writer;
      const reader = __xar_msg.reader;
      if (active.has(cpid)) {
        const tr = active.get(cpid);
        return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, mapPut(active, cpid, makeWsconntrack(wsconntrackCfd(tr), writer, reader)));
      } else {
        return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperClosed")) {
      const cpid = __xar_msg.cpid;
      return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, (active.has(cpid) ? mapDel(active, cpid) : active));
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "WsReaperStop")) {
      const replyTo = __xar_msg.replyTo;
      {
        const pending = wsReaperKillAll(active, mapKeys(active), makeWspendingdowns(new Map(), new Map(), new Map()));
        wsReaperAwaitDowns(pending, (sysTimeNs() + 2000000000n));
      }
      send(replyTo, WsReaperStopped(reaperSelf));
      return sym("stopped");
    }
    return wssReaperLoop(certDer, privSeed, handler, opts, reaperSelf, active);
  }

  /**
   * Start a supervised green-actor WSS server on port (0 = ephemeral) with custom WsOpts. The accept loop
   * only accepts raw TCP (polling every accept-poll-ms); each TLS handshake runs in its own actor, bounded
   * by read-timeout-ms (15 s when <= 0). TLS record writes use acr_tls's fixed per-record write timeout.
   */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrWssServeOpts<R>(port: bigint, certDer: string, privSeed: string, handler: ((a0: WsConn) => R), opts: WsOpts): WsServer | null {
    const lp = net.acrTcpListenOpt(port);
    if ((lp === null)) {
      return null;
    } else {
      const lfd = head(lp);
      const boundPort = tail(lp);
      const pollMs = wsoptsAcceptPollMs(opts);
      const reaper = spawn(
        (() => {
          return wssReaperLoop(certDer, privSeed, handler, opts, self(), new Map());
        }),
        null
      );
      const specs = [
        sup.acrChildSpec(
          sym("wss-listener"),
          (() => {
            return wsAcceptLoop(lfd, reaper, pollMs);
          })
        )
      ];
      const supPid: Pid<WsSupCmd> = sup.startSupervisorTypedOpts(sym("one-for-one"), specs, 100n, 60n);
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
      return makeWsserver(lfd, boundPort, supPid, reaper);
    }
  }

  /** Start a supervised green-actor WSS server on port (0 = ephemeral) with default WsOpts. */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrWssServe<R>(port: bigint, certDer: string, privSeed: string, handler: ((a0: WsConn) => R)): WsServer | null {
    return acrWssServeOpts(port, certDer, privSeed, handler, acrWsDefaultOpts());
  }

}

