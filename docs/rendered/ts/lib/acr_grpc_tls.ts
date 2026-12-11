// [Alien pure view (ts) | 34 fns, 3 structs | 21 effectful]
// effects: spawn=2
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as net from "./acr_net";

import * as h2 from "./acr_h2";

import * as tls from "./acr_tls";

import * as tpq from "./acr_tls_pqc";

import * as gc from "./acr_grpc_codec";

import * as sup from "./acr_supervisor";

export namespace acr_grpc_tls {
  // export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close, grpctlsctl, grpctlskeyupdate, grpctlspeerupdated, tls-split

  /** Catch mailbox-full errors on control paths that must still release ownership. */
  /** @caps (!actors !try) */
  export function grpcSend<M>(to: Pid<M>, msg: M): boolean {
    const r = xaTry(
      ((): boolean => {
        send(to, msg);
        return true;
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence. */
  export interface GrpcTlsDir {
    readonly secret: string;
    readonly key: string;
    readonly iv: string;
    readonly seqHi: bigint;
    readonly seqLo: bigint;
    readonly cipher: bigint;
    readonly keySlot: bigint;
    readonly secSlot: bigint;
  }

  /** Create an I/O deadline once, not once per record or TCP wait. */
  /** @caps !io */
  export function tlsUntil(ms: bigint): bigint {
    if ((ms < 0n)) {
      return -1n;
    } else {
      return al_wrap((net.acrMonotonicNs() + al_wrap((gc.imin(ms, 86400000n) * 1000000n))));
    }
  }

  /** Get the remaining budget for a record-layer socket operation. */
  /** @caps !io */
  export function tlsLeft(until: bigint): bigint {
    if ((until < 0n)) {
      return -1n;
    } else {
      return gc.msUntil(until, net.acrMonotonicNs());
    }
  }

  /** Reserve the final record number to detect exhaustion before nonce reuse. */
  export function tlsDirLive(d: GrpcTlsDir): boolean {
    return al_bool((!((grpctlsdirSeqHi(d) === 4294967295n) && (grpctlsdirSeqLo(d) === 4294967295n))));
  }

  /** Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum. */
  // local
  function tlsDirCountGe(d: GrpcTlsDir, n: bigint): boolean {
    const hi = (n >> 32n);
    return (
      al_bool((grpctlsdirSeqHi(d) > hi)) ||
      (al_bool((grpctlsdirSeqHi(d) === hi)) && al_bool((grpctlsdirSeqLo(d) >= (n & 4294967295n))))
    );
  }

  /** Effective key-length tag of a direction for RFC 8446 5.5 record budgets. */
  // local
  function tlsDirKlen(d: GrpcTlsDir): bigint {
    if ((grpctlsdirKeySlot(d) > 0n)) {
      return tpq.tlsSlotKlenTag(grpctlsdirCipher(d));
    } else {
      return al_len(grpctlsdirKey(d));
    }
  }

  /** Wipe a direction's SecretSlots deterministically on actor exit/teardown. */
  // local
  function tlsDirWipeBang(d: GrpcTlsDir): boolean {
    return tpq.tlsSlotWipeAllBang(grpctlsdirKeySlot(d), grpctlsdirSecSlot(d), 0n, 0n);
  }

  /** The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit). */
  // local
  function tlsDirTxFull(d: GrpcTlsDir): boolean {
    return tlsDirCountGe(d, al_wrap((tls.acrTlsRecordLimit(tlsDirKlen(d), null) - 1n)));
  }

  /** Advance after exactly one successfully authenticated or transmitted record. */
  export function tlsDirNext(d: GrpcTlsDir): GrpcTlsDir {
    const lo = al_wrap((grpctlsdirSeqLo(d) + 1n));
    if ((lo > 4294967295n)) {
      return grpctlsdirWithSeqHi(grpctlsdirWithSeqLo(d, 0n), al_wrap((grpctlsdirSeqHi(d) + 1n)));
    } else {
      return grpctlsdirWithSeqLo(d, lo);
    }
  }

  /** KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0. */
  export function tlsDirRotate(d: GrpcTlsDir): GrpcTlsDir {
    if ((grpctlsdirSecSlot(d) > 0n)) {
      const nx = tpq.tlsSlotNextTraffic(grpctlsdirCipher(d), grpctlsdirSecSlot(d), grpctlsdirKeySlot(d));
      return makeGrpctlsdir("", "", al_at(nx, 2n), 0n, 0n, grpctlsdirCipher(d), al_at(nx, 1n), al_at(nx, 0n));
    } else {
      const nx = tpq.tlsNextTraffic(grpctlsdirSecret(d), grpctlsdirKey(d));
      return makeGrpctlsdir(al_at(nx, 0n), al_at(nx, 1n), al_at(nx, 2n), 0n, 0n, grpctlsdirCipher(d), 0n, 0n);
    }
  }

  /** XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups. */
  // local
  /** @unique sb: !strbuf */
  function tlsNonceXor(iv: string, seq: string, i: bigint, sb: Strbuf): string {
    if ((i >= 12n)) {
      return strbufToStr(sb);
    } else {
      return tlsNonceXor(iv, seq, al_wrap((i + 1n)), strbufPushByteBang(sb, (al_at(iv, i) ^ al_at(seq, i))));
    }
  }

  /** Derive the nonce from the current direction's record sequence. */
  // local
  function tlsDirNonce(d: GrpcTlsDir): string {
    return tlsNonceXor(grpctlsdirIv(d), (gc.u32Be(0n) + gc.u32Be(grpctlsdirSeqHi(d)) + gc.u32Be(grpctlsdirSeqLo(d))), 0n, strbufNew(12n));
  }

  /** Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD. */
  /** @caps !io */
  export function tlsRecordWrite(fd: bigint, d: GrpcTlsDir, typ: bigint, body: string, until: bigint): boolean {
    if (((!al_truthy(tlsDirLive(d))) ||
      al_truthy(tlsDirCountGe(d, tls.acrTlsRecordLimit(tlsDirKlen(d), null))))) {
      return null;
    } else {
      const nonce = tlsDirNonce(d);
      const header = (bytesByte(23n) + gc.u16Be(771n) + gc.u16Be(al_wrap((al_len(body) + 17n))));
      const inner = (body + bytesByte(typ));
      const ct = (
        (grpctlsdirKeySlot(d) > 0n)
          ? tpq.tlsSlotSeal(grpctlsdirCipher(d), grpctlsdirKeySlot(d), nonce, header, inner)
          : tpq.tlsRecordSeal(grpctlsdirKey(d), nonce, header, inner)
      );
      const wire = (header + ct);
      const left = tlsLeft(until);
      return (al_bool((!(left === 0n))) && al_equal(net.acrTcpWriteOpt(fd, wire, left), al_len(wire)));
    }
  }

  /** Emit one KeyUpdate under the old key; return the next write epoch only on success. */
  /** @caps !io */
  export function tlsWriteUpdate(fd: bigint, d: GrpcTlsDir, request: boolean, until: bigint): GrpcTlsDir | null {
    if (al_truthy(tlsRecordWrite(fd, d, 22n, (bytesByte(24n) + gc.u32Be((al_truthy(request) ? 257n : 256n))), until))) {
      return tlsDirRotate(d);
    } else {
      return null;
    }
  }

  /**
   * Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
   * temporary buffer every call).
   */
  // local
  function tlsReadChunk(): bigint {
    return 4096n;
  }

  /**
   * Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
   * once; nil on EOF, error or deadline.
   */
  // local
  /** @caps !io */
  function tlsFillLoop(fd: bigint, have: bigint, n: bigint, until: bigint, acc: readonly string[]): string | null {
    if ((have >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const left = tlsLeft(until);
      const c = ((left === 0n) ? null : net.acrTcpReadOpt(fd, tlsReadChunk(), left));
      if (((c === null) || (al_len(c) === 0n))) {
        return null;
      } else {
        return tlsFillLoop(fd, al_wrap((have + al_len(c))), n, until, cons(c, acc));
      }
    }
  }

  /**
   * Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
   * (or several queued ones) costs one read instead of two.
   */
  // local
  /** @caps !io */
  function tlsFill(fd: bigint, raw: string, n: bigint, until: bigint): string | null {
    if ((al_len(raw) >= n)) {
      return raw;
    } else {
      return tlsFillLoop(fd, al_len(raw), n, until, [raw]);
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

  /**
   * Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
   * needed), returning its (type . content) and the unconsumed input, or nil.
   */
  /** @caps !io */
  export function tlsRecordRead(fd: bigint, d: GrpcTlsDir, raw: string, until: bigint): [[bigint, string], string] | null {
    const buf = (
      (al_truthy(tlsDirLive(d)) &&
        (!(al_truthy(tlsDirCountGe(d, tls.acrTlsRecordLimit(tlsDirKlen(d), true))))))
        ? tlsFill(fd, raw, 5n, until)
        : null
    );
    if (((buf === null) || (!(al_at(buf, 0n) === 23n)) || (!(gc.rdU16(buf, 1n) === 771n)))) {
      return null;
    } else {
      const n = gc.rdU16(buf, 3n);
      const all = (((n >= 17n) && (n <= 16640n)) ? tlsFill(fd, buf, al_wrap((5n + n)), until) : null);
      if ((all === null)) {
        return null;
      } else {
        const header = al_sub(all, 0n, 5n);
        const wire = al_sub(all, 5n, al_wrap((5n + n)));
        const nonce = tlsDirNonce(d);
        const inner = (
          (grpctlsdirKeySlot(d) > 0n)
            ? tpq.tlsSlotOpen(grpctlsdirCipher(d), grpctlsdirKeySlot(d), nonce, header, wire)
            : tpq.tlsRecordOpen(grpctlsdirKey(d), nonce, header, wire)
        );
        const rec = ((inner === null) ? null : tlsInner(inner, al_wrap((al_len(inner) - 1n))));
        if ((rec === null)) {
          return null;
        } else {
          return cons(rec, al_sub(all, al_wrap((5n + n)), al_len(all)));
        }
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
      return tlsTicketExtensions(msg, al_wrap((al_wrap((off + 4n)) + gc.rdU16(msg, al_wrap((off + 2n))))), end);
    }
  }

  /** Tickets are deliberately not cached, but must still have well-formed vectors. */
  export function tlsTicketOk(msg: string): boolean {
    const end = al_len(msg);
    return (
      (end >= 17n)
        ? (() => {
          const ticket = al_wrap((13n + al_at(msg, 12n)));
          return (
            (al_wrap((ticket + 2n)) <= end)
              ? (() => {
                const n = gc.rdU16(msg, ticket);
                const ext = al_wrap((al_wrap((ticket + 2n)) + n));
                return (
                  (n > 0n)
                    ? (
                      (al_wrap((ext + 2n)) <= end)
                        ? (
                          (al_wrap((al_wrap((ext + 2n)) + gc.rdU16(msg, ext))) === end)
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

  /** Monitor an actor-backed transport's reader so a blocked read wakes if it exits. */
  /** @caps !actors */
  export function trWatch(tr: h2.H2transport): boolean {
    const __xar_m = tr;
    if (false) {
      monitor(reader);
      return true;
    }
    return null;
  }

  /** Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error. */
  /** @caps (!io !actors) */
  export function trRead(tr: h2.H2transport, maxBytes: bigint): string | null {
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
  /** @caps (!io !actors !try) */
  export function trWriteAll(tr: h2.H2transport, data: string, tmo: bigint): boolean {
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
  /** @caps (!io !actors !try) */
  export function trClose(tr: h2.H2transport): boolean {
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

  /**
   * Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
   * KeyUpdate, or the reader's report that the peer requested one.
   */
  export type GrpcTlsCtl = { tag: "GrpcTlsKeyUpdate"; requestPeer: boolean } | { tag: "GrpcTlsPeerUpdated" };
  export function GrpcTlsKeyUpdate(requestPeer: boolean): GrpcTlsCtl { return { tag: "GrpcTlsKeyUpdate", requestPeer }; }
  export function GrpcTlsPeerUpdated(): GrpcTlsCtl { return { tag: "GrpcTlsPeerUpdated" }; }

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
        const res = ((next === null) ? null : tlsWriteOwed(fd, next, until));
        if (((!(next === null)) && (res === null))) {
          tlsDirWipeBang(next);
        }
        return res;
      }
      return null;
    }
  }

  /**
   * Chunk a transport write into TLS records, sharing the same deadline throughout, and rotate with an unrequested
   * KeyUpdate before a key reaches its record budget; wipe any rotated slots before returning nil on failure.
   */
  // local
  /** @caps (!io !actors) */
  function tlsWriteData(fd: bigint, d: GrpcTlsDir, data: string, off: bigint, until: bigint): GrpcTlsDir | null {
    if ((off === al_len(data))) {
      return d;
    } else {
      const end = gc.imin(al_len(data), al_wrap((off + 16384n)));
      const owed = tlsWriteOwed(fd, d, until);
      const ready = (
        ((owed === null) || (!al_truthy(tlsDirTxFull(owed))))
          ? owed
          : (() => {
            const r = tlsWriteUpdate(fd, owed, null, until);
            if ((r === null)) {
              tlsDirWipeBang(owed);
              return null;
            } else {
              return r;
            }
          })()
      );
      if ((ready === null)) {
        return null;
      } else if ((!(al_truthy(tlsRecordWrite(fd, ready, 23n, al_sub(data, off, end), until))))) {
        tlsDirWipeBang(ready);
        return null;
      } else {
        const res = tlsWriteData(fd, tlsDirNext(ready), data, end, until);
        if ((res === null)) {
          tlsDirWipeBang(ready);
          return null;
        } else {
          return res;
        }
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
      const _w = (((!(d === null)) && (next === null)) ? tlsDirWipeBang(d) : null);
      const done = (((d === null) || (!(next === null))) ? closed : net.acrTcpClose(fd));
      if (al_truthy(grpcSend(reply, h2.h2trwriteres(me, ((next === null) ? null : al_len(data)))))) {
        return tlsWriterLoop(fd, next, done);
      } else {
        if ((next === null)) {
          null;
        } else {
          tlsDirWipeBang(next);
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
            tlsRecordWrite(fd, d, 21n, gc.u16Be(256n), tlsUntil(500n));
            tlsDirWipeBang(d);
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
      if ((next === null)) {
        tlsDirWipeBang(d);
      }
      return tlsWriterLoop(fd, next, ((next === null) ? net.acrTcpClose(fd) : null));
    }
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
      const n = gc.imin(al_wrap((need - have)), al_wrap((al_len(body) - off)));
      const end = al_wrap((off + n));
      const parts = cons(al_sub(body, off, end), grpctlspostParts(p));
      const total = al_wrap((have + n));
      if ((total < need)) {
        return cons(d, makeGrpctlspost(parts, total, need));
      } else if ((need === 4n)) {
        const hdr = bytesConcat(reverse(parts));
        const typ = al_at(hdr, 0n);
        const size = al_wrap((4n + (gc.rdU32(hdr, 0n) & 16777215n)));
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

  /**
   * Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
   * Returns the next read epoch, the application data and the input read ahead past it.
   */
  // local
  /** @caps (!io !actors !try) */
  function tlsReadData(fd: bigint, d: GrpcTlsDir, raw: string, client: boolean, writer: Pid<GrpcTlsCtl>, until: bigint, p: GrpcTlsPost, budget: bigint): [GrpcTlsDir, string, string] | null {
    const rr = ((budget > 0n) ? tlsRecordRead(fd, d, raw, until) : null);
    if ((rr === null)) {
      return null;
    } else {
      const next = tlsDirNext(d);
      const typ = head(head(rr));
      const body = tail(head(rr));
      const rest = tail(rr);
      if ((typ === 22n)) {
        const up = tlsPostRead(next, body, 0n, p, client, writer);
        if ((up === null)) {
          return null;
        } else {
          const r2 = tlsReadData(fd, head(up), rest, client, writer, until, tail(up), al_wrap((budget - 1n)));
          if ((r2 === null)) {
            tlsDirWipeBang(head(up));
            return null;
          } else {
            return r2;
          }
        }
      } else if ((!(grpctlspostHave(p) === 0n))) {
        return null;
      } else if (((typ === 23n) && (al_len(body) > 0n))) {
        return [next, body, rest];
      } else if ((typ === 23n)) {
        return tlsReadData(fd, next, rest, client, writer, until, p, al_wrap((budget - 1n)));
      } else if (al_equal(body, gc.u16Be(256n))) {
        return [next, "", rest];
      } else {
        return null;
      }
    }
  }

  /**
   * Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. buf holds
   * decrypted bytes not yet delivered, raw the ciphertext read ahead.
   */
  // local
  /** @caps (!io !actors !try) */
  function tlsReaderLoop(fd: bigint, d: GrpcTlsDir, buf: string, raw: string, client: boolean, writer: Pid<GrpcTlsCtl>): string {
    const me = self();
    const __xar_msg = recv(); // recv-match
    if (false) {
      const r = (
        (al_len(buf) > 0n)
          ? [d, buf, raw]
          : tlsReadData(fd, d, raw, client, writer, tlsUntil(ms), makeGrpctlspost(null, 0n, 4n), 32n)
      );
      if (((r === null) || (al_len(al_at(r, 1n)) === 0n))) {
        tlsDirWipeBang(d);
        if ((r === null)) {
          net.acrTcpClose(fd);
        }
        grpcSend(reply, h2.h2trreadres(me, ((r === null) ? null : "")));
        return sym("input-ended");
      } else {
        const data = al_at(r, 1n);
        const n = al_len(data);
        const take = ((maxBytes > 0n) ? gc.imin(n, maxBytes) : n);
        if (al_truthy(grpcSend(reply, h2.h2trreadres(me, al_sub(data, 0n, take))))) {
          return tlsReaderLoop(fd, al_at(r, 0n), al_sub(data, take, n), al_at(r, 2n), client, writer);
        } else {
          tlsDirWipeBang(al_at(r, 0n));
          return sym("reply-failed");
        }
      }
    }
    if (false) {
      tlsDirWipeBang(d);
      grpcSend(reply, h2.h2trcloseres(me, true));
      return sym("closed");
    }
    if (false) {
      grpcSend(reply, h2.h2trwriteres(me, null));
      return tlsReaderLoop(fd, d, buf, raw, client, writer);
    }
    return tlsReaderLoop(fd, d, buf, raw, client, writer);
  }

  /**
   * Publish a transport only after both actors have started. Partial startup closes the owned socket and
   * terminates the unpublished writer, which cannot have received a write request yet.
   */
  // local
  /** @caps (!io !actors !try) @ensures al_truthy(pair(h2.h2transport, pid(grpctlsctl))) */
  function tlsStartSplit(fd: bigint, out: GrpcTlsDir, in_: GrpcTlsDir, raw: string, client: boolean): P {
    const w = xaTry(
      (() => {
        return spawn(
          (() => {
            return tlsWriterLoop(fd, out, null);
          }),
          null
        );
      })
    );
    if ((!(vecp(w) && al_eq(al_at(w, 0n), sym("ok"))))) {
      tlsDirWipeBang(out);
      tlsDirWipeBang(in_);
      net.acrTcpClose(fd);
      return null;
    } else {
      const wCtl: Pid<GrpcTlsCtl> = al_at(w, 1n);
      const wCmd: Pid<h2.H2transportcmd> = al_at(w, 1n);
      const r = xaTry(
        (() => {
          return spawn(
            (() => {
              return tlsReaderLoop(fd, in_, "", raw, client, wCtl);
            }),
            null
          );
        })
      );
      if ((!(vecp(r) && al_eq(al_at(r, 0n), sym("ok"))))) {
        tlsDirWipeBang(out);
        tlsDirWipeBang(in_);
        net.acrTcpClose(fd);
        sup.exitActor(wCmd, sym("kill"));
        return null;
      } else {
        return cons(h2.h2actortransport(al_at(r, 1n), wCmd), wCtl);
      }
    }
  }

  /**
   * Split a handshaken connection into disjoint read/write state, consuming it through the one-shot
   * acr-tls-handoff: afterwards neither conn nor any copy of it can read or write, and a second split of the same
   * connection returns nil. The reader starts with the ciphertext conn had already read ahead. TLSConnection carries
   * two Word64 structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
   */
  /** @caps (!io !actors !try) @ensures al_truthy(pair(h2.h2transport, pid(grpctlsctl))) */
  export function tlsSplit(conn: tls.Tlsconnection): P {
    const owned = tls.acrTlsHandoff(conn);
    if ((owned === null)) {
      return null;
    } else {
      const __xar_m = owned;
      if (false) {
        const sl = tls.acrTlsDirSlots(owned);
        const c = makeGrpctlsdir(
          cs,
          ck,
          ci,
          al_at(cq, 1n),
          al_at(cq, 2n),
          al_at(sl, 0n),
          al_at(sl, 1n),
          al_at(sl, 3n)
        );
        const s = makeGrpctlsdir(
          ss,
          sk,
          si,
          al_at(sq, 1n),
          al_at(sq, 2n),
          al_at(sl, 0n),
          al_at(sl, 2n),
          al_at(sl, 4n)
        );
        const raw = tls.acrTlsReadAhead(owned);
        const out = (al_truthy(client) ? c : s);
        const in_ = (al_truthy(client) ? s : c);
        const ready = (al_truthy(tls.acrTlsUpdateOwed(owned)) ? tlsWriteUpdate(fd, out, null, tlsUntil(1500n)) : out);
        if ((ready === null)) {
          tlsDirWipeBang(out);
          tlsDirWipeBang(in_);
          net.acrTcpClose(fd);
          return null;
        } else {
          return tlsStartSplit(fd, ready, in_, raw, client);
        }
      }
      return null;
    }
  }

}

