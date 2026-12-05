// [Alien pure view (js) | 19 fns, 2 structs | 11 effectful]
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_grpc_tls

// export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close

// import acr_net as net

// import acr_h2 as h2

// import acr_tls as tls

// import acr_grpc_codec as gc

/** Catch mailbox-full errors on control paths that must still release ownership. */
/** @template M @param {Pid<M>} to @param {M} msg @caps (!actors !try) @returns {boolean} */
function acr_grpc_tls__grpcSend(to, msg) {
  const r = xaTry(
    (() => {
      send(to, msg);
      return true;
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** A single TLS application direction; each actor owns only its own record keys and sequence. */
class AcrGrpcTls__GrpcTlsDir {
  constructor(secret, key, iv, seqHi, seqLo) {
    this.secret = secret;
    this.key = key;
    this.iv = iv;
    this.seqHi = seqHi;
    this.seqLo = seqLo;
    Object.freeze(this);
  }
}

/** Create an I/O deadline once, not once per record or TCP wait. */
/** @param {bigint} ms @caps !io @returns {bigint} */
function acr_grpc_tls__tlsUntil(ms) {
  if ((ms < 0n)) {
    return -1n;
  } else {
    return al_wrap((net.acrMonotonicNs() + al_wrap((gc.imin(ms, 86400000n) * 1000000n))));
  }
}

/** Get the remaining budget for a record-layer socket operation. */
/** @param {bigint} until @caps !io @returns {bigint} */
function acr_grpc_tls__tlsLeft(until) {
  if ((until < 0n)) {
    return -1n;
  } else {
    return gc.msUntil(until, net.acrMonotonicNs());
  }
}

/** Reserve the final record number to detect exhaustion before nonce reuse. */
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {boolean} */
function acr_grpc_tls__tlsDirLive(d) {
  return al_bool((!((acr_grpc_tls__grpctlsdirSeqHi(d) === 4294967295n) &&
    (acr_grpc_tls__grpctlsdirSeqLo(d) === 4294967295n))));
}

/** Advance after exactly one successfully authenticated or transmitted record. */
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {AcrGrpcTls__GrpcTlsDir} */
function acr_grpc_tls__tlsDirNext(d) {
  const lo = al_wrap((acr_grpc_tls__grpctlsdirSeqLo(d) + 1n));
  if ((lo > 4294967295n)) {
    return acr_grpc_tls__grpctlsdirWithSeqHi(
      acr_grpc_tls__grpctlsdirWithSeqLo(d, 0n),
      al_wrap((acr_grpc_tls__grpctlsdirSeqHi(d) + 1n))
    );
  } else {
    return acr_grpc_tls__grpctlsdirWithSeqLo(d, lo);
  }
}

/** KeyUpdate installs the next traffic secret and restarts this direction at sequence zero. */
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {AcrGrpcTls__GrpcTlsDir} */
function acr_grpc_tls__tlsDirRotate(d) {
  const sec = tls.hkdfExpandLabel(acr_grpc_tls__grpctlsdirSecret(d), "traffic upd", "", 32n);
  return acr_grpc_tls__makeGrpctlsdir(
    sec,
    tls.hkdfExpandLabel(sec, "key", "", al_len(acr_grpc_tls__grpctlsdirKey(d))),
    tls.hkdfExpandLabel(sec, "iv", "", 12n),
    0n,
    0n
  );
}

/** XOR the TLS static IV and padded sequence number, both exactly twelve bytes. */
// local
/** @param {string} iv @param {string} seq @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_grpc_tls__tlsNonceXor(iv, seq, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_grpc_tls__tlsNonceXor(iv, seq, al_wrap((i - 1n)), cons(bytesByte((al_at(iv, i) ^ al_at(seq, i))), acc));
  }
}

/** Derive the nonce from the current direction's record sequence. */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {string} */
function acr_grpc_tls__tlsDirNonce(d) {
  return acr_grpc_tls__tlsNonceXor(acr_grpc_tls__grpctlsdirIv(d), (gc.u32Be(0n) + gc.u32Be(acr_grpc_tls__grpctlsdirSeqHi(d)) + gc.u32Be(acr_grpc_tls__grpctlsdirSeqLo(d))), 11n, null);
}

/** Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD. */
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {bigint} typ @param {string} body @param {bigint} until @caps !io @returns {boolean} */
function acr_grpc_tls__tlsRecordWrite(fd, d, typ, body, until) {
  if ((!al_truthy(acr_grpc_tls__tlsDirLive(d)))) {
    return null;
  } else {
    const key = acr_grpc_tls__grpctlsdirKey(d);
    const nonce = acr_grpc_tls__tlsDirNonce(d);
    const header = (bytesByte(23n) + gc.u16Be(771n) + gc.u16Be(al_wrap((al_len(body) + 17n))));
    const inner = (body + bytesByte(typ));
    const wire = (header + (
      (al_len(key) === 16n)
        ? tls.aes128GcmEncrypt(key, nonce, header, inner)
        : tls.aeadEncrypt(key, nonce, header, inner)
    ));
    const left = acr_grpc_tls__tlsLeft(until);
    return (al_bool((!(left === 0n))) && al_equal(net.acrTcpWriteOpt(fd, wire, left), al_len(wire)));
  }
}

/** Emit one KeyUpdate under the old key; return the next write epoch only on success. */
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {boolean} request @param {bigint} until @caps !io @returns {(AcrGrpcTls__GrpcTlsDir | null)} */
function acr_grpc_tls__tlsWriteUpdate(fd, d, request, until) {
  if (al_truthy(acr_grpc_tls__tlsRecordWrite(fd, d, 22n, (bytesByte(24n) + gc.u32Be((al_truthy(request) ? 257n : 256n))), until))) {
    return acr_grpc_tls__tlsDirRotate(d);
  } else {
    return null;
  }
}

/** Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time. */
// local
/** @param {bigint} fd @param {bigint} n @param {bigint} until @param {readonly string[]} acc @caps !io @returns {(string | null)} */
function acr_grpc_tls__tlsReadExact(fd, n, until, acc) {
  if ((n === 0n)) {
    return bytesConcat(reverse(acc));
  } else {
    const left = acr_grpc_tls__tlsLeft(until);
    const c = ((left === 0n) ? null : net.acrTcpReadOpt(fd, n, left));
    if (((c === null) || (al_len(c) === 0n))) {
      return null;
    } else {
      return acr_grpc_tls__tlsReadExact(fd, al_wrap((n - al_len(c))), until, cons(c, acc));
    }
  }
}

/** Remove authenticated padding and reject invalid inner types or oversized content. */
// local
/** @param {string} s @param {bigint} i @returns {([bigint, string] | null)} */
function acr_grpc_tls__tlsInner(s, i) {
  if ((i < 0n)) {
    return null;
  } else {
    const typ = al_at(s, i);
    if ((typ === 0n)) {
      return acr_grpc_tls__tlsInner(s, al_wrap((i - 1n)));
    } else if (((i <= 16384n) && ((typ === 23n) || ((i > 0n) && ((typ === 21n) || (typ === 22n)))))) {
      return cons(typ, al_sub(s, 0n, i));
    } else {
      return null;
    }
  }
}

/** Authenticate exactly one encrypted application-epoch record, keeping its type visible. */
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {bigint} until @caps !io @returns {([bigint, string] | null)} */
function acr_grpc_tls__tlsRecordRead(fd, d, until) {
  const header = (
    al_truthy(acr_grpc_tls__tlsDirLive(d))
      ? acr_grpc_tls__tlsReadExact(fd, 5n, until, null)
      : null
  );
  if (((header === null) || (!(al_at(header, 0n) === 23n)) || (!(gc.rdU16(header, 1n) === 771n)))) {
    return null;
  } else {
    const n = gc.rdU16(header, 3n);
    const wire = (((n >= 17n) && (n <= 16640n)) ? acr_grpc_tls__tlsReadExact(fd, n, until, null) : null);
    const key = acr_grpc_tls__grpctlsdirKey(d);
    const nonce = acr_grpc_tls__tlsDirNonce(d);
    const inner = ((wire === null) ? null : ((al_len(key) === 16n) ? tls.aes128GcmDecrypt(key, nonce, header, wire) : tls.aeadDecrypt(key, nonce, header, wire)));
    if ((inner === null)) {
      return null;
    } else {
      return acr_grpc_tls__tlsInner(inner, al_wrap((al_len(inner) - 1n)));
    }
  }
}

/** Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension. */
// local
/** @param {string} msg @param {bigint} off @param {bigint} end @returns {boolean} */
function acr_grpc_tls__tlsTicketExtensions(msg, off, end) {
  if ((off === end)) {
    return true;
  } else if ((al_wrap((off + 4n)) > end)) {
    return null;
  } else {
    return acr_grpc_tls__tlsTicketExtensions(msg, al_wrap((al_wrap((off + 4n)) + gc.rdU16(msg, al_wrap((off + 2n))))), end);
  }
}

/** Tickets are deliberately not cached, but must still have well-formed vectors. */
/** @param {string} msg @returns {boolean} */
function acr_grpc_tls__tlsTicketOk(msg) {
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
                          ? acr_grpc_tls__tlsTicketExtensions(msg, al_wrap((ext + 2n)), end)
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
class AcrGrpcTls__GrpcTlsPost {
  constructor(parts, have, need) {
    this.parts = parts;
    this.have = have;
    this.need = need;
    Object.freeze(this);
  }
}

/** Monitor an actor-backed transport's reader so a blocked read wakes if it exits. */
/** @param {h2.H2transport} tr @caps !actors @returns {boolean} */
function acr_grpc_tls__trWatch(tr) {
  const __xar_m = tr;
  if (false) {
    monitor(reader);
    return true;
  }
  return null;
}

/** Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error. */
/** @param {h2.H2transport} tr @param {bigint} maxBytes @caps (!io !actors) @returns {(string | null)} */
function acr_grpc_tls__trRead(tr, maxBytes) {
  const __xar_m = tr;
  if (false) {
    return net.acrTcpReadOpt(fd, maxBytes, -1n);
  }
  if (false) {
    const me = self();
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
/** @param {h2.H2transport} tr @param {string} data @param {bigint} tmo @caps (!io !actors !try) @returns {boolean} */
function acr_grpc_tls__trWriteAll(tr, data, tmo) {
  const __xar_m = tr;
  if (false) {
    const w = net.acrTcpWriteOpt(fd, data, tmo);
    return (al_bool((!(w === null))) && al_bool((w >= al_len(data))));
  }
  if (false) {
    const me = self();
    return (
      al_truthy(acr_grpc_tls__grpcSend(writer, h2.h2trwrite(me, data, tmo)))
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
/** @param {h2.H2transport} tr @caps (!io !actors !try) @returns {boolean} */
function acr_grpc_tls__trClose(tr) {
  const __xar_m = tr;
  if (false) {
    return net.acrTcpClose(fd);
  }
  if (false) {
    const me = self();
    const ok = (
      al_truthy(acr_grpc_tls__grpcSend(writer, h2.h2trclose(me)))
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
    acr_grpc_tls__grpcSend(reader, h2.h2trclose(me));
    return ok;
  }
  return null;
}

