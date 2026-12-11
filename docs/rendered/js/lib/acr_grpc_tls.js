// [Alien pure view (js) | 34 fns, 3 structs | 21 effectful]
// effects: spawn=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_grpc_tls

// export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close, grpctlsctl, grpctlskeyupdate, grpctlspeerupdated, tls-split

// import acr_net as net

// import acr_h2 as h2

// import acr_tls as tls

// import acr_tls_pqc as tpq

// import acr_grpc_codec as gc

// import acr_supervisor as sup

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

/** A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence. */
class AcrGrpcTls__GrpcTlsDir {
  constructor(secret, key, iv, seqHi, seqLo, cipher, keySlot, secSlot) {
    this.secret = secret;
    this.key = key;
    this.iv = iv;
    this.seqHi = seqHi;
    this.seqLo = seqLo;
    this.cipher = cipher;
    this.keySlot = keySlot;
    this.secSlot = secSlot;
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

/** Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum. */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @param {bigint} n @returns {boolean} */
function acr_grpc_tls__tlsDirCountGe(d, n) {
  const hi = (n >> 32n);
  return (
    al_bool((acr_grpc_tls__grpctlsdirSeqHi(d) > hi)) ||
    (
      al_bool((acr_grpc_tls__grpctlsdirSeqHi(d) === hi)) &&
      al_bool((acr_grpc_tls__grpctlsdirSeqLo(d) >= (n & 4294967295n)))
    )
  );
}

/** Effective key-length tag of a direction for RFC 8446 5.5 record budgets. */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {bigint} */
function acr_grpc_tls__tlsDirKlen(d) {
  if ((acr_grpc_tls__grpctlsdirKeySlot(d) > 0n)) {
    return tpq.tlsSlotKlenTag(acr_grpc_tls__grpctlsdirCipher(d));
  } else {
    return al_len(acr_grpc_tls__grpctlsdirKey(d));
  }
}

/** Wipe a direction's SecretSlots deterministically on actor exit/teardown. */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {boolean} */
function acr_grpc_tls__tlsDirWipeBang(d) {
  return tpq.tlsSlotWipeAllBang(
    acr_grpc_tls__grpctlsdirKeySlot(d),
    acr_grpc_tls__grpctlsdirSecSlot(d),
    0n,
    0n
  );
}

/** The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit). */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {boolean} */
function acr_grpc_tls__tlsDirTxFull(d) {
  return acr_grpc_tls__tlsDirCountGe(d, al_wrap((tls.acrTlsRecordLimit(acr_grpc_tls__tlsDirKlen(d), null) - 1n)));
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

/** KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0. */
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {AcrGrpcTls__GrpcTlsDir} */
function acr_grpc_tls__tlsDirRotate(d) {
  if ((acr_grpc_tls__grpctlsdirSecSlot(d) > 0n)) {
    const nx = tpq.tlsSlotNextTraffic(
      acr_grpc_tls__grpctlsdirCipher(d),
      acr_grpc_tls__grpctlsdirSecSlot(d),
      acr_grpc_tls__grpctlsdirKeySlot(d)
    );
    return acr_grpc_tls__makeGrpctlsdir(
      "",
      "",
      al_at(nx, 2n),
      0n,
      0n,
      acr_grpc_tls__grpctlsdirCipher(d),
      al_at(nx, 1n),
      al_at(nx, 0n)
    );
  } else {
    const nx = tpq.tlsNextTraffic(acr_grpc_tls__grpctlsdirSecret(d), acr_grpc_tls__grpctlsdirKey(d));
    return acr_grpc_tls__makeGrpctlsdir(
      al_at(nx, 0n),
      al_at(nx, 1n),
      al_at(nx, 2n),
      0n,
      0n,
      acr_grpc_tls__grpctlsdirCipher(d),
      0n,
      0n
    );
  }
}

/** XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups. */
// local
/** @param {string} iv @param {string} seq @param {bigint} i @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function acr_grpc_tls__tlsNonceXor(iv, seq, i, sb) {
  if ((i >= 12n)) {
    return strbufToStr(sb);
  } else {
    return acr_grpc_tls__tlsNonceXor(iv, seq, al_wrap((i + 1n)), strbufPushByteBang(sb, (al_at(iv, i) ^ al_at(seq, i))));
  }
}

/** Derive the nonce from the current direction's record sequence. */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @returns {string} */
function acr_grpc_tls__tlsDirNonce(d) {
  return acr_grpc_tls__tlsNonceXor(acr_grpc_tls__grpctlsdirIv(d), (gc.u32Be(0n) + gc.u32Be(acr_grpc_tls__grpctlsdirSeqHi(d)) + gc.u32Be(acr_grpc_tls__grpctlsdirSeqLo(d))), 0n, strbufNew(12n));
}

/** Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD. */
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {bigint} typ @param {string} body @param {bigint} until @caps !io @returns {boolean} */
function acr_grpc_tls__tlsRecordWrite(fd, d, typ, body, until) {
  if (((!al_truthy(acr_grpc_tls__tlsDirLive(d))) ||
    al_truthy(acr_grpc_tls__tlsDirCountGe(d, tls.acrTlsRecordLimit(acr_grpc_tls__tlsDirKlen(d), null))))) {
    return null;
  } else {
    const nonce = acr_grpc_tls__tlsDirNonce(d);
    const header = (bytesByte(23n) + gc.u16Be(771n) + gc.u16Be(al_wrap((al_len(body) + 17n))));
    const inner = (body + bytesByte(typ));
    const ct = (
      (acr_grpc_tls__grpctlsdirKeySlot(d) > 0n)
        ? tpq.tlsSlotSeal(
          acr_grpc_tls__grpctlsdirCipher(d),
          acr_grpc_tls__grpctlsdirKeySlot(d),
          nonce,
          header,
          inner
        )
        : tpq.tlsRecordSeal(acr_grpc_tls__grpctlsdirKey(d), nonce, header, inner)
    );
    const wire = (header + ct);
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

/**
 * Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
 * temporary buffer every call).
 */
// local
/** @returns {bigint} */
function acr_grpc_tls__tlsReadChunk() {
  return 4096n;
}

/**
 * Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
 * once; nil on EOF, error or deadline.
 */
// local
/** @param {bigint} fd @param {bigint} have @param {bigint} n @param {bigint} until @param {readonly string[]} acc @caps !io @returns {(string | null)} */
function acr_grpc_tls__tlsFillLoop(fd, have, n, until, acc) {
  if ((have >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const left = acr_grpc_tls__tlsLeft(until);
    const c = ((left === 0n) ? null : net.acrTcpReadOpt(fd, acr_grpc_tls__tlsReadChunk(), left));
    if (((c === null) || (al_len(c) === 0n))) {
      return null;
    } else {
      return acr_grpc_tls__tlsFillLoop(fd, al_wrap((have + al_len(c))), n, until, cons(c, acc));
    }
  }
}

/**
 * Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
 * (or several queued ones) costs one read instead of two.
 */
// local
/** @param {bigint} fd @param {string} raw @param {bigint} n @param {bigint} until @caps !io @returns {(string | null)} */
function acr_grpc_tls__tlsFill(fd, raw, n, until) {
  if ((al_len(raw) >= n)) {
    return raw;
  } else {
    return acr_grpc_tls__tlsFillLoop(fd, al_len(raw), n, until, [raw]);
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

/**
 * Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
 * needed), returning its (type . content) and the unconsumed input, or nil.
 */
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {string} raw @param {bigint} until @caps !io @returns {([[bigint, string], string] | null)} */
function acr_grpc_tls__tlsRecordRead(fd, d, raw, until) {
  const buf = (
    (al_truthy(acr_grpc_tls__tlsDirLive(d)) &&
      (!(al_truthy(acr_grpc_tls__tlsDirCountGe(d, tls.acrTlsRecordLimit(acr_grpc_tls__tlsDirKlen(d), true))))))
      ? acr_grpc_tls__tlsFill(fd, raw, 5n, until)
      : null
  );
  if (((buf === null) || (!(al_at(buf, 0n) === 23n)) || (!(gc.rdU16(buf, 1n) === 771n)))) {
    return null;
  } else {
    const n = gc.rdU16(buf, 3n);
    const all = (
      ((n >= 17n) && (n <= 16640n))
        ? acr_grpc_tls__tlsFill(fd, buf, al_wrap((5n + n)), until)
        : null
    );
    if ((all === null)) {
      return null;
    } else {
      const header = al_sub(all, 0n, 5n);
      const wire = al_sub(all, 5n, al_wrap((5n + n)));
      const nonce = acr_grpc_tls__tlsDirNonce(d);
      const inner = (
        (acr_grpc_tls__grpctlsdirKeySlot(d) > 0n)
          ? tpq.tlsSlotOpen(
            acr_grpc_tls__grpctlsdirCipher(d),
            acr_grpc_tls__grpctlsdirKeySlot(d),
            nonce,
            header,
            wire
          )
          : tpq.tlsRecordOpen(acr_grpc_tls__grpctlsdirKey(d), nonce, header, wire)
      );
      const rec = ((inner === null) ? null : acr_grpc_tls__tlsInner(inner, al_wrap((al_len(inner) - 1n))));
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

/**
 * Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
 * KeyUpdate, or the reader's report that the peer requested one.
 */
/** @typedef {{ tag: "AcrGrpcTls__GrpcTlsKeyUpdate", requestPeer: boolean } | { tag: "AcrGrpcTls__GrpcTlsPeerUpdated" }} AcrGrpcTls__GrpcTlsCtl */
/** @param {boolean} requestPeer @returns {AcrGrpcTls__GrpcTlsCtl} */
function AcrGrpcTls__GrpcTlsKeyUpdate(requestPeer) { return { tag: "AcrGrpcTls__GrpcTlsKeyUpdate", requestPeer }; }
/** @returns {AcrGrpcTls__GrpcTlsCtl} */
function AcrGrpcTls__GrpcTlsPeerUpdated() { return { tag: "AcrGrpcTls__GrpcTlsPeerUpdated" }; }

/** Give each authenticated requested KeyUpdate priority over the next application record. */
// local
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {bigint} until @caps (!io !actors) @returns {(AcrGrpcTls__GrpcTlsDir | null)} */
function acr_grpc_tls__tlsWriteOwed(fd, d, until) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return d;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrGrpcTls__GrpcTlsPeerUpdated")) {
      const next = acr_grpc_tls__tlsWriteUpdate(fd, d, null, until);
      const res = ((next === null) ? null : acr_grpc_tls__tlsWriteOwed(fd, next, until));
      if (((!(next === null)) && (res === null))) {
        acr_grpc_tls__tlsDirWipeBang(next);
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
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {string} data @param {bigint} off @param {bigint} until @caps (!io !actors) @returns {(AcrGrpcTls__GrpcTlsDir | null)} */
function acr_grpc_tls__tlsWriteData(fd, d, data, off, until) {
  if ((off === al_len(data))) {
    return d;
  } else {
    const end = gc.imin(al_len(data), al_wrap((off + 16384n)));
    const owed = acr_grpc_tls__tlsWriteOwed(fd, d, until);
    const ready = (
      ((owed === null) || (!al_truthy(acr_grpc_tls__tlsDirTxFull(owed))))
        ? owed
        : (() => {
          const r = acr_grpc_tls__tlsWriteUpdate(fd, owed, null, until);
          if ((r === null)) {
            acr_grpc_tls__tlsDirWipeBang(owed);
            return null;
          } else {
            return r;
          }
        })()
    );
    if ((ready === null)) {
      return null;
    } else if ((!(al_truthy(acr_grpc_tls__tlsRecordWrite(fd, ready, 23n, al_sub(data, off, end), until))))) {
      acr_grpc_tls__tlsDirWipeBang(ready);
      return null;
    } else {
      const res = acr_grpc_tls__tlsWriteData(fd, acr_grpc_tls__tlsDirNext(ready), data, end, until);
      if ((res === null)) {
        acr_grpc_tls__tlsDirWipeBang(ready);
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
/** @param {bigint} fd @param {(AcrGrpcTls__GrpcTlsDir | null)} d @param {boolean} closed @caps (!io !actors !try) @returns {string} */
function acr_grpc_tls__tlsWriterLoop(fd, d, closed) {
  const me = self();
  const __xar_msg = recv(); // recv-match
  if (false) {
    const next = ((d === null) ? null : acr_grpc_tls__tlsWriteData(fd, d, data, 0n, acr_grpc_tls__tlsUntil(ms)));
    const _w = (((!(d === null)) && (next === null)) ? acr_grpc_tls__tlsDirWipeBang(d) : null);
    const done = (((d === null) || (!(next === null))) ? closed : net.acrTcpClose(fd));
    if (al_truthy(acr_grpc_tls__grpcSend(reply, h2.h2trwriteres(me, ((next === null) ? null : al_len(data)))))) {
      return acr_grpc_tls__tlsWriterLoop(fd, next, done);
    } else {
      if ((next === null)) {
        null;
      } else {
        acr_grpc_tls__tlsDirWipeBang(next);
        net.acrTcpClose(fd);
      }
      return sym("reply-failed");
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpcTls__GrpcTlsKeyUpdate")) {
    const request = __xar_msg.requestPeer;
    return acr_grpc_tls__tlsWriterUpdate(fd, d, closed, request);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrGrpcTls__GrpcTlsPeerUpdated")) {
    return acr_grpc_tls__tlsWriterUpdate(fd, d, closed, null);
  }
  if (false) {
    acr_grpc_tls__grpcSend(reply, h2.h2trreadres(me, null));
    return acr_grpc_tls__tlsWriterLoop(fd, d, closed);
  }
  if (false) {
    const done = (
      (d === null)
        ? closed
        : (() => {
          acr_grpc_tls__tlsRecordWrite(fd, d, 21n, gc.u16Be(256n), acr_grpc_tls__tlsUntil(500n));
          acr_grpc_tls__tlsDirWipeBang(d);
          return net.acrTcpClose(fd);
        })()
    );
    acr_grpc_tls__grpcSend(reply, h2.h2trcloseres(me, done));
    if (al_truthy(done)) {
      return sym("closed");
    } else {
      throw new Error("TLS socket close unconfirmed");
    }
  }
  return acr_grpc_tls__tlsWriterLoop(fd, d, closed);
}

/** An explicit or peer-requested update follows the same failure-to-close rule as application writes. */
// local
/** @param {bigint} fd @param {(AcrGrpcTls__GrpcTlsDir | null)} d @param {boolean} closed @param {boolean} request @caps (!io !actors !try) @returns {string} */
function acr_grpc_tls__tlsWriterUpdate(fd, d, closed, request) {
  if ((d === null)) {
    return acr_grpc_tls__tlsWriterLoop(fd, null, closed);
  } else {
    const next = acr_grpc_tls__tlsWriteUpdate(fd, d, request, acr_grpc_tls__tlsUntil(1500n));
    if ((next === null)) {
      acr_grpc_tls__tlsDirWipeBang(d);
    }
    return acr_grpc_tls__tlsWriterLoop(fd, next, ((next === null) ? net.acrTcpClose(fd) : null));
  }
}

/**
 * Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
 * queues exactly one write notification for each update_requested, never for an unrequested update.
 */
// local
/** @param {AcrGrpcTls__GrpcTlsDir} d @param {string} body @param {bigint} off @param {AcrGrpcTls__GrpcTlsPost} p @param {boolean} client @param {Pid<AcrGrpcTls__GrpcTlsCtl>} writer @caps (!actors !try) @returns {([AcrGrpcTls__GrpcTlsDir, AcrGrpcTls__GrpcTlsPost] | null)} */
function acr_grpc_tls__tlsPostRead(d, body, off, p, client, writer) {
  if ((off === al_len(body))) {
    return cons(d, p);
  } else {
    const have = acr_grpc_tls__grpctlspostHave(p);
    const need = acr_grpc_tls__grpctlspostNeed(p);
    const n = gc.imin(al_wrap((need - have)), al_wrap((al_len(body) - off)));
    const end = al_wrap((off + n));
    const parts = cons(al_sub(body, off, end), acr_grpc_tls__grpctlspostParts(p));
    const total = al_wrap((have + n));
    if ((total < need)) {
      return cons(d, acr_grpc_tls__makeGrpctlspost(parts, total, need));
    } else if ((need === 4n)) {
      const hdr = bytesConcat(reverse(parts));
      const typ = al_at(hdr, 0n);
      const size = al_wrap((4n + (gc.rdU32(hdr, 0n) & 16777215n)));
      if (((al_truthy(client) && (typ === 4n) && (size >= 17n) && (size <= 131850n)) ||
        ((typ === 24n) && (size === 5n)))) {
        return acr_grpc_tls__tlsPostRead(d, body, end, acr_grpc_tls__makeGrpctlspost([hdr], 4n, size), client, writer);
      } else {
        return null;
      }
    } else {
      const msg = bytesConcat(reverse(parts));
      const empty = acr_grpc_tls__makeGrpctlspost(null, 0n, 4n);
      if ((al_at(msg, 0n) === 4n)) {
        if (al_truthy(acr_grpc_tls__tlsTicketOk(msg))) {
          return acr_grpc_tls__tlsPostRead(d, body, end, empty, client, writer);
        } else {
          return null;
        }
      } else {
        const request = al_at(msg, 4n);
        if (((end === al_len(body)) &&
          (request <= 1n) &&
          ((request === 0n) ||
            al_truthy(acr_grpc_tls__grpcSend(writer, AcrGrpcTls__GrpcTlsPeerUpdated()))))) {
          return cons(acr_grpc_tls__tlsDirRotate(d), empty);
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
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {string} raw @param {boolean} client @param {Pid<AcrGrpcTls__GrpcTlsCtl>} writer @param {bigint} until @param {AcrGrpcTls__GrpcTlsPost} p @param {bigint} budget @caps (!io !actors !try) @returns {([AcrGrpcTls__GrpcTlsDir, string, string] | null)} */
function acr_grpc_tls__tlsReadData(fd, d, raw, client, writer, until, p, budget) {
  const rr = ((budget > 0n) ? acr_grpc_tls__tlsRecordRead(fd, d, raw, until) : null);
  if ((rr === null)) {
    return null;
  } else {
    const next = acr_grpc_tls__tlsDirNext(d);
    const typ = head(head(rr));
    const body = tail(head(rr));
    const rest = tail(rr);
    if ((typ === 22n)) {
      const up = acr_grpc_tls__tlsPostRead(next, body, 0n, p, client, writer);
      if ((up === null)) {
        return null;
      } else {
        const r2 = acr_grpc_tls__tlsReadData(fd, head(up), rest, client, writer, until, tail(up), al_wrap((budget - 1n)));
        if ((r2 === null)) {
          acr_grpc_tls__tlsDirWipeBang(head(up));
          return null;
        } else {
          return r2;
        }
      }
    } else if ((!(acr_grpc_tls__grpctlspostHave(p) === 0n))) {
      return null;
    } else if (((typ === 23n) && (al_len(body) > 0n))) {
      return [next, body, rest];
    } else if ((typ === 23n)) {
      return acr_grpc_tls__tlsReadData(fd, next, rest, client, writer, until, p, al_wrap((budget - 1n)));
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
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} d @param {string} buf @param {string} raw @param {boolean} client @param {Pid<AcrGrpcTls__GrpcTlsCtl>} writer @caps (!io !actors !try) @returns {string} */
function acr_grpc_tls__tlsReaderLoop(fd, d, buf, raw, client, writer) {
  const me = self();
  const __xar_msg = recv(); // recv-match
  if (false) {
    const r = (
      (al_len(buf) > 0n)
        ? [d, buf, raw]
        : acr_grpc_tls__tlsReadData(fd, d, raw, client, writer, acr_grpc_tls__tlsUntil(ms), acr_grpc_tls__makeGrpctlspost(null, 0n, 4n), 32n)
    );
    if (((r === null) || (al_len(al_at(r, 1n)) === 0n))) {
      acr_grpc_tls__tlsDirWipeBang(d);
      if ((r === null)) {
        net.acrTcpClose(fd);
      }
      acr_grpc_tls__grpcSend(reply, h2.h2trreadres(me, ((r === null) ? null : "")));
      return sym("input-ended");
    } else {
      const data = al_at(r, 1n);
      const n = al_len(data);
      const take = ((maxBytes > 0n) ? gc.imin(n, maxBytes) : n);
      if (al_truthy(acr_grpc_tls__grpcSend(reply, h2.h2trreadres(me, al_sub(data, 0n, take))))) {
        return acr_grpc_tls__tlsReaderLoop(fd, al_at(r, 0n), al_sub(data, take, n), al_at(r, 2n), client, writer);
      } else {
        acr_grpc_tls__tlsDirWipeBang(al_at(r, 0n));
        return sym("reply-failed");
      }
    }
  }
  if (false) {
    acr_grpc_tls__tlsDirWipeBang(d);
    acr_grpc_tls__grpcSend(reply, h2.h2trcloseres(me, true));
    return sym("closed");
  }
  if (false) {
    acr_grpc_tls__grpcSend(reply, h2.h2trwriteres(me, null));
    return acr_grpc_tls__tlsReaderLoop(fd, d, buf, raw, client, writer);
  }
  return acr_grpc_tls__tlsReaderLoop(fd, d, buf, raw, client, writer);
}

/**
 * Publish a transport only after both actors have started. Partial startup closes the owned socket and
 * terminates the unpublished writer, which cannot have received a write request yet.
 */
// local
/** @param {bigint} fd @param {AcrGrpcTls__GrpcTlsDir} out @param {AcrGrpcTls__GrpcTlsDir} in_ @param {string} raw @param {boolean} client @caps (!io !actors !try) @ensures al_truthy(pair(h2.h2transport, pid(acr_grpc_tls__grpctlsctl))) @returns {P} */
function acr_grpc_tls__tlsStartSplit(fd, out, in_, raw, client) {
  const w = xaTry(
    (() => {
      return spawn(
        (() => {
          return acr_grpc_tls__tlsWriterLoop(fd, out, null);
        }),
        null
      );
    })
  );
  if ((!(vecp(w) && al_eq(al_at(w, 0n), sym("ok"))))) {
    acr_grpc_tls__tlsDirWipeBang(out);
    acr_grpc_tls__tlsDirWipeBang(in_);
    net.acrTcpClose(fd);
    return null;
  } else {
    const wCtl = al_at(w, 1n);
    const wCmd = al_at(w, 1n);
    const r = xaTry(
      (() => {
        return spawn(
          (() => {
            return acr_grpc_tls__tlsReaderLoop(fd, in_, "", raw, client, wCtl);
          }),
          null
        );
      })
    );
    if ((!(vecp(r) && al_eq(al_at(r, 0n), sym("ok"))))) {
      acr_grpc_tls__tlsDirWipeBang(out);
      acr_grpc_tls__tlsDirWipeBang(in_);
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
/** @param {tls.Tlsconnection} conn @caps (!io !actors !try) @ensures al_truthy(pair(h2.h2transport, pid(acr_grpc_tls__grpctlsctl))) @returns {P} */
function acr_grpc_tls__tlsSplit(conn) {
  const owned = tls.acrTlsHandoff(conn);
  if ((owned === null)) {
    return null;
  } else {
    const __xar_m = owned;
    if (false) {
      const sl = tls.acrTlsDirSlots(owned);
      const c = acr_grpc_tls__makeGrpctlsdir(
        cs,
        ck,
        ci,
        al_at(cq, 1n),
        al_at(cq, 2n),
        al_at(sl, 0n),
        al_at(sl, 1n),
        al_at(sl, 3n)
      );
      const s = acr_grpc_tls__makeGrpctlsdir(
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
      const ready = (
        al_truthy(tls.acrTlsUpdateOwed(owned))
          ? acr_grpc_tls__tlsWriteUpdate(fd, out, null, acr_grpc_tls__tlsUntil(1500n))
          : out
      );
      if ((ready === null)) {
        acr_grpc_tls__tlsDirWipeBang(out);
        acr_grpc_tls__tlsDirWipeBang(in_);
        net.acrTcpClose(fd);
        return null;
      } else {
        return acr_grpc_tls__tlsStartSplit(fd, ready, in_, raw, client);
      }
    }
    return null;
  }
}

