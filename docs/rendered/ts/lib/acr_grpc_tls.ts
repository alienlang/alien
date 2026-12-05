// [Alien pure view (ts) | 19 fns, 2 structs | 11 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as net from "./acr_net";

import * as h2 from "./acr_h2";

import * as tls from "./acr_tls";

import * as gc from "./acr_grpc_codec";

export namespace acr_grpc_tls {
  // export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close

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

  /** A single TLS application direction; each actor owns only its own record keys and sequence. */
  export interface GrpcTlsDir {
    readonly secret: string;
    readonly key: string;
    readonly iv: string;
    readonly seqHi: bigint;
    readonly seqLo: bigint;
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

  /** Advance after exactly one successfully authenticated or transmitted record. */
  export function tlsDirNext(d: GrpcTlsDir): GrpcTlsDir {
    const lo = al_wrap((grpctlsdirSeqLo(d) + 1n));
    if ((lo > 4294967295n)) {
      return grpctlsdirWithSeqHi(grpctlsdirWithSeqLo(d, 0n), al_wrap((grpctlsdirSeqHi(d) + 1n)));
    } else {
      return grpctlsdirWithSeqLo(d, lo);
    }
  }

  /** KeyUpdate installs the next traffic secret and restarts this direction at sequence zero. */
  export function tlsDirRotate(d: GrpcTlsDir): GrpcTlsDir {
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
    return tlsNonceXor(grpctlsdirIv(d), (gc.u32Be(0n) + gc.u32Be(grpctlsdirSeqHi(d)) + gc.u32Be(grpctlsdirSeqLo(d))), 11n, null);
  }

  /** Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD. */
  /** @caps !io */
  export function tlsRecordWrite(fd: bigint, d: GrpcTlsDir, typ: bigint, body: string, until: bigint): boolean {
    if ((!al_truthy(tlsDirLive(d)))) {
      return null;
    } else {
      const key = grpctlsdirKey(d);
      const nonce = tlsDirNonce(d);
      const header = (bytesByte(23n) + gc.u16Be(771n) + gc.u16Be(al_wrap((al_len(body) + 17n))));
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
  /** @caps !io */
  export function tlsWriteUpdate(fd: bigint, d: GrpcTlsDir, request: boolean, until: bigint): GrpcTlsDir | null {
    if (al_truthy(tlsRecordWrite(fd, d, 22n, (bytesByte(24n) + gc.u32Be((al_truthy(request) ? 257n : 256n))), until))) {
      return tlsDirRotate(d);
    } else {
      return null;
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
  /** @caps !io */
  export function tlsRecordRead(fd: bigint, d: GrpcTlsDir, until: bigint): [bigint, string] | null {
    const header = (al_truthy(tlsDirLive(d)) ? tlsReadExact(fd, 5n, until, null) : null);
    if (((header === null) || (!(al_at(header, 0n) === 23n)) || (!(gc.rdU16(header, 1n) === 771n)))) {
      return null;
    } else {
      const n = gc.rdU16(header, 3n);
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

}

