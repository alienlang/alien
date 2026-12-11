// [Alien pure view (js) | 28 fns, 3 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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

// module acr_tls_psk

// export: tlsclientticket, make-tlsclientticket, tlsclientticket-cipher, tlsclientticket-psk, tlsclientticket-peer-cert, tlsclientticket-alpn, tlsserverticket, make-tlsserverticket, tlsserverticket-psk, tlsserverticket-peer-cert, tlschpsk, tls-psk-max-lifetime, tls-psk-len, tls-psk-derive-hs-secrets, tls-psk-resumption-master, tls-psk-from-nonce, tls-psk-binder-key, tls-psk-compute-binder, tls-psk-kex-modes-ext, tls-psk-seal-server-ticket, tls-psk-open-server-ticket, tls-psk-build-nst, tls-psk-parse-nst, tls-psk-encode-client-ticket, tls-psk-decode-client-ticket, tls-psk-client-fresh-p, tls-psk-append-ch-ext, tls-psk-parse-ch-ext, tls-psk-check-last-ext, tls-psk-select-identity, tls-psk-ticket-key-32

// import acr_tls_crypto

/** RFC 8446 §4.6.1 maximum ticket_lifetime: 7 days (604800 seconds). */
/** @returns {bigint} */
function acr_tls_psk__tlsPskMaxLifetime() {
  return 604800n;
}

/** Client-side stored resumption ticket parsed from NewSessionTicket + handshake state. */
class AcrTlsPsk__TLSClientTicket {
  constructor(cipher, receivedAt, lifetime, ageAdd, psk, alpn, ticket, peerCert) {
    this.cipher = cipher;
    this.receivedAt = receivedAt;
    this.lifetime = lifetime;
    this.ageAdd = ageAdd;
    this.psk = psk;
    this.alpn = alpn;
    this.ticket = ticket;
    this.peerCert = peerCert;
    Object.freeze(this);
  }
}

/** Decrypted and authenticated server-side ticket payload. */
class AcrTlsPsk__TLSServerTicket {
  constructor(cipher, issuedAt, lifetime, ageAdd, psk, alpn, peerCert) {
    this.cipher = cipher;
    this.issuedAt = issuedAt;
    this.lifetime = lifetime;
    this.ageAdd = ageAdd;
    this.psk = psk;
    this.alpn = alpn;
    this.peerCert = peerCert;
    Object.freeze(this);
  }
}

/**
 * Parsed ClientHello pre_shared_key extension: identities (list of (identity . obfuscated-age)),
 * binders (list of binder strings), and truncated ClientHello byte length for binder HMAC.
 */
class AcrTlsPsk__TLSChPsk {
  constructor(identities, binders, truncLen) {
    this.identities = identities;
    this.binders = binders;
    this.truncLen = truncLen;
    Object.freeze(this);
  }
}

/** Encode an unsigned 64-bit non-negative integer as 8 big-endian bytes. */
// local
/** @param {bigint} v @returns {string} */
function acr_tls_psk__u64Be(v) {
  return (bytesU32Be((v >> 32n)) + bytesU32Be((v & 4294967295n)));
}

/** Decode 8 big-endian bytes at offset off as a fixnum (valid for epoch timestamps). */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_tls_psk__u64BeAt(s, off) {
  return (al_wrap((bytesU32beAt(s, off) << 32n)) | bytesU32beAt(s, al_wrap((off + 4n))));
}

/** Derive a 32-byte server ticket encryption key from a raw 32-byte key or arbitrary passphrase. */
/** @param {string} raw @returns {string} */
function acr_tls_psk__tlsPskTicketKey32(raw) {
  if ((al_len(raw) === 32n)) {
    return raw;
  } else {
    return sha256(("alien-tls13-ticket-key:" + raw));
  }
}

/** Resumption PSK length (the suite's Hash.length): 48 for TLS_AES_256_GCM_SHA384, else 32. */
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_psk__tlsPskLen(cipher) {
  return tlsCipherHashLen(cipher);
}

/** Hash length of a secret: 48 for a SHA-384 secret, 32 for any other. */
// local
/** @param {string} secret @returns {bigint} */
function acr_tls_psk__secretHl(secret) {
  if ((al_len(secret) === 48n)) {
    return 48n;
  } else {
    return 32n;
  }
}

/**
 * Derive cipher's TLS 1.3 handshake secrets and record keys from a Hash.length PSK ("" for a full handshake,
 * which uses the all-zero PSK) and the (EC)DHE shared secret (psk_dhe_ke forward secrecy).
 */
/** @param {string} psk @param {string} shared @param {string} chShHash @param {bigint} cipher @returns {ReadonlyMap<string, string>} */
function acr_tls_psk__tlsPskDeriveHsSecrets(psk, shared, chShHash, cipher) {
  const hl = tlsCipherHashLen(cipher);
  const early = hkdfExtractH(hl, zeroBytes(hl), (al_equal(psk, "") ? zeroBytes(hl) : psk));
  const derived = deriveSecretH(hl, early, "derived", "");
  const hs = hkdfExtractH(hl, derived, shared);
  const cHs = hkdfExpandLabelH(hl, hs, "c hs traffic", chShHash, hl);
  const sHs = hkdfExpandLabelH(hl, hs, "s hs traffic", chShHash, hl);
  return new Map([
    [sym("hs-secret"), hs],
    [sym("c-hs"), cHs],
    [sym("s-hs"), sHs],
    [sym("c-key"), tlsTrafficKey(cipher, cHs)],
    [sym("c-iv"), tlsTrafficIv(cipher, cHs)],
    [sym("s-key"), tlsTrafficKey(cipher, sHs)],
    [sym("s-iv"), tlsTrafficIv(cipher, sHs)]
  ]);
}

/** Derive resumption_master_secret from handshake_secret and transcript hash through client Finished. */
/** @param {string} hsSecret @param {string} fullTh @returns {string} */
function acr_tls_psk__tlsPskResumptionMaster(hsSecret, fullTh) {
  const hl = acr_tls_psk__secretHl(hsSecret);
  const derived = deriveSecretH(hl, hsSecret, "derived", "");
  const master = hkdfExtractH(hl, derived, zeroBytes(hl));
  return hkdfExpandLabelH(hl, master, "res master", fullTh, hl);
}

/** Derive per-ticket resumption PSK: HKDF-Expand-Label(resumption_master_secret, "resumption", nonce, Hash.length). */
/** @param {string} resMaster @param {string} nonce @returns {string} */
function acr_tls_psk__tlsPskFromNonce(resMaster, nonce) {
  const hl = acr_tls_psk__secretHl(resMaster);
  return hkdfExpandLabelH(hl, resMaster, "resumption", nonce, hl);
}

/** Derive the resumption PSK binder finished_key from a 32- or 48-byte PSK (RFC 8446 §4.2.11.2). */
/** @param {string} psk @returns {string} */
function acr_tls_psk__tlsPskBinderKey(psk) {
  const hl = acr_tls_psk__secretHl(psk);
  const early = hkdfExtractH(hl, zeroBytes(hl), psk);
  const bkey = deriveSecretH(hl, early, "res binder", "");
  return hkdfExpandLabelH(hl, bkey, "finished", "", hl);
}

/** Compute the Hash.length PSK binder HMAC over the truncated ClientHello transcript hash. */
/** @param {string} psk @param {string} truncTh @returns {string} */
function acr_tls_psk__tlsPskComputeBinder(psk, truncTh) {
  return tlsHmac(acr_tls_psk__secretHl(psk), acr_tls_psk__tlsPskBinderKey(psk), truncTh);
}

/** Seal a server ticket blob with ChaCha20-Poly1305 under ticket-key and a 12-byte random nonce. */
/** @param {string} ticketKey @param {string} nonce12 @param {AcrTlsPsk__TLSServerTicket} tkt @returns {string} */
function acr_tls_psk__tlsPskSealServerTicket(ticketKey, nonce12, tkt) {
  const alpn = acr_tls_psk__tlsserverticketAlpn(tkt);
  const peer = acr_tls_psk__tlsserverticketPeerCert(tkt);
  const pt = ("ATK1" + bytesU16Be(acr_tls_psk__tlsserverticketCipher(tkt)) + acr_tls_psk__u64Be(acr_tls_psk__tlsserverticketIssuedAt(tkt)) + bytesU32Be(acr_tls_psk__tlsserverticketLifetime(tkt)) + bytesU32Be(acr_tls_psk__tlsserverticketAgeAdd(tkt)) + acr_tls_psk__tlsserverticketPsk(tkt) + bytesU16Be(al_len(alpn)) + alpn + bytesU32Be(al_len(peer)) + peer);
  return (nonce12 + bytesChacha20Poly1305Seal(ticketKey, nonce12, "alien-tls13-ticket-v1", pt));
}

/** Unseal and validate a server ticket blob; returns nil on tamper, wrong key, bad format, or expiry. */
/** @param {string} ticketKey @param {string} blob @param {bigint} nowSec @returns {(AcrTlsPsk__TLSServerTicket | null)} */
function acr_tls_psk__tlsPskOpenServerTicket(ticketKey, blob, nowSec) {
  if ((al_len(blob) < 88n)) {
    return null;
  } else {
    const nonce = al_sub(blob, 0n, 12n);
    const ct = al_sub(blob, 12n, al_len(blob));
    const pt = bytesChacha20Poly1305Open(ticketKey, nonce, "alien-tls13-ticket-v1", ct);
    const pl = (((pt === null) || (al_len(pt) < 6n)) ? 32n : acr_tls_psk__tlsPskLen(u16BeAt(pt, 4n)));
    if (((pt === null) ||
      (al_len(pt) < al_wrap((28n + pl))) ||
      (!(al_equal(al_sub(pt, 0n, 4n), "ATK1"))))) {
      return null;
    } else {
      const cipher = u16BeAt(pt, 4n);
      const issued = acr_tls_psk__u64BeAt(pt, 6n);
      const life = bytesU32beAt(pt, 14n);
      const ageAdd = bytesU32beAt(pt, 18n);
      const psk = al_sub(pt, 22n, al_wrap((22n + pl)));
      const alen = u16BeAt(pt, al_wrap((22n + pl)));
      const pOff = al_wrap((al_wrap((24n + pl)) + alen));
      if (((life > acr_tls_psk__tlsPskMaxLifetime()) ||
        (life <= 0n) ||
        (issued < 0n) ||
        (nowSec < issued) ||
        (al_wrap((nowSec - issued)) >= life) ||
        (al_wrap((pOff + 4n)) > al_len(pt)))) {
        return null;
      } else {
        const alpn = al_sub(pt, al_wrap((24n + pl)), pOff);
        const plen = bytesU32beAt(pt, pOff);
        const pEnd = al_wrap((al_wrap((pOff + 4n)) + plen));
        if ((!(pEnd === al_len(pt)))) {
          return null;
        } else {
          return acr_tls_psk__makeTlsserverticket(
            cipher,
            issued,
            life,
            ageAdd,
            psk,
            alpn,
            al_sub(pt, al_wrap((pOff + 4n)), pEnd)
          );
        }
      }
    }
  }
}

/** Build a RFC 8446 §4.6.1 NewSessionTicket handshake message (type 4). */
/** @param {bigint} lifetime @param {bigint} ageAdd @param {string} nonce @param {string} ticket @returns {string} */
function acr_tls_psk__tlsPskBuildNst(lifetime, ageAdd, nonce, ticket) {
  const life = ((lifetime > acr_tls_psk__tlsPskMaxLifetime()) ? acr_tls_psk__tlsPskMaxLifetime() : lifetime);
  const body = (bytesU32Be(life) + bytesU32Be(ageAdd) + bytesByte(al_len(nonce)) + nonce + bytesU16Be(al_len(ticket)) + ticket + bytesU16Be(0n));
  return (bytesByte(4n) + bytesU24Be(al_len(body)) + body);
}

/**
 * Parse a validated NewSessionTicket handshake message (type 4) into a TLSClientTicket.
 * Rejects lifetime == 0 or lifetime > 604800 (7 days, RFC 8446 §4.6.1).
 */
/** @param {string} msg @param {string} resMaster @param {bigint} cipher @param {string} alpn @param {string} peerCert @param {bigint} nowSec @returns {(AcrTlsPsk__TLSClientTicket | null)} */
function acr_tls_psk__tlsPskParseNst(msg, resMaster, cipher, alpn, peerCert, nowSec) {
  const n = al_len(msg);
  if (((n < 17n) ||
    (!(al_at(msg, 0n) === 4n)) ||
    (!(al_len(resMaster) === acr_tls_psk__tlsPskLen(cipher))))) {
    return null;
  } else {
    const life = bytesU32beAt(msg, 4n);
    const ageAdd = bytesU32beAt(msg, 8n);
    const nlen = al_at(msg, 12n);
    const tOff = al_wrap((13n + nlen));
    if (((life <= 0n) || (life > acr_tls_psk__tlsPskMaxLifetime()) || (al_wrap((tOff + 2n)) > n))) {
      return null;
    } else {
      const nonce = al_sub(msg, 13n, tOff);
      const tlen = u16BeAt(msg, tOff);
      const eOff = al_wrap((al_wrap((tOff + 2n)) + tlen));
      if (((tlen === 0n) || (al_wrap((eOff + 2n)) > n))) {
        return null;
      } else {
        const psk = acr_tls_psk__tlsPskFromNonce(resMaster, nonce);
        const tkt = al_sub(msg, al_wrap((tOff + 2n)), eOff);
        return acr_tls_psk__makeTlsclientticket(cipher, nowSec, life, ageAdd, psk, alpn, tkt, peerCert);
      }
    }
  }
}

/** Serialize a TLSClientTicket to an opaque binary string for caller storage. */
/** @param {AcrTlsPsk__TLSClientTicket} tkt @returns {string} */
function acr_tls_psk__tlsPskEncodeClientTicket(tkt) {
  const alpn = acr_tls_psk__tlsclientticketAlpn(tkt);
  const blob = acr_tls_psk__tlsclientticketTicket(tkt);
  const peer = acr_tls_psk__tlsclientticketPeerCert(tkt);
  return ("ACT1" + bytesU16Be(acr_tls_psk__tlsclientticketCipher(tkt)) + acr_tls_psk__u64Be(acr_tls_psk__tlsclientticketReceivedAt(tkt)) + bytesU32Be(acr_tls_psk__tlsclientticketLifetime(tkt)) + bytesU32Be(acr_tls_psk__tlsclientticketAgeAdd(tkt)) + acr_tls_psk__tlsclientticketPsk(tkt) + bytesU16Be(al_len(alpn)) + alpn + bytesU16Be(al_len(blob)) + blob + bytesU32Be(al_len(peer)) + peer);
}

/** Keep cached tickets usable only inside their original wall-clock lifetime. */
/** @param {AcrTlsPsk__TLSClientTicket} tkt @param {bigint} nowSec @returns {boolean} */
function acr_tls_psk__tlsPskClientFreshP(tkt, nowSec) {
  const received = acr_tls_psk__tlsclientticketReceivedAt(tkt);
  return (
    al_bool((received >= 0n)) &&
    (
      al_bool((nowSec >= received)) &&
      al_bool((al_wrap((nowSec - received)) < acr_tls_psk__tlsclientticketLifetime(tkt)))
    )
  );
}

/** Deserialize a TLSClientTicket from a binary string; returns nil if malformed or expired. */
/** @param {string} s @param {bigint} nowSec @returns {(AcrTlsPsk__TLSClientTicket | null)} */
function acr_tls_psk__tlsPskDecodeClientTicket(s, nowSec) {
  if (((al_len(s) < 62n) ||
    (!(al_equal(al_sub(s, 0n, 4n), "ACT1"))) ||
    (al_len(s) < al_wrap((30n + acr_tls_psk__tlsPskLen(u16BeAt(s, 4n))))))) {
    return null;
  } else {
    const cipher = u16BeAt(s, 4n);
    const pl = acr_tls_psk__tlsPskLen(cipher);
    const recvAt = acr_tls_psk__u64BeAt(s, 6n);
    const life = bytesU32beAt(s, 14n);
    const ageAdd = bytesU32beAt(s, 18n);
    const psk = al_sub(s, 22n, al_wrap((22n + pl)));
    const alen = u16BeAt(s, al_wrap((22n + pl)));
    const bOff = al_wrap((al_wrap((24n + pl)) + alen));
    if (((life <= 0n) ||
      (life > acr_tls_psk__tlsPskMaxLifetime()) ||
      (recvAt < 0n) ||
      (nowSec < recvAt) ||
      (al_wrap((nowSec - recvAt)) >= life) ||
      (al_wrap((bOff + 2n)) > al_len(s)))) {
      return null;
    } else {
      const alpn = al_sub(s, al_wrap((24n + pl)), bOff);
      const blen = u16BeAt(s, bOff);
      const pOff = al_wrap((al_wrap((bOff + 2n)) + blen));
      if (((blen === 0n) || (al_wrap((pOff + 4n)) > al_len(s)))) {
        return null;
      } else {
        const blob = al_sub(s, al_wrap((bOff + 2n)), pOff);
        const plen = bytesU32beAt(s, pOff);
        const pEnd = al_wrap((al_wrap((pOff + 4n)) + plen));
        if ((!(pEnd === al_len(s)))) {
          return null;
        } else {
          return acr_tls_psk__makeTlsclientticket(
            cipher,
            recvAt,
            life,
            ageAdd,
            psk,
            alpn,
            blob,
            al_sub(s, al_wrap((pOff + 4n)), pEnd)
          );
        }
      }
    }
  }
}

/** Build psk_key_exchange_modes extension (45) offering only psk_dhe_ke (1). */
/** @returns {string} */
function acr_tls_psk__tlsPskKexModesExt() {
  return (bytesU16Be(45n) + bytesU16Be(2n) + bytesByte(1n) + bytesByte(1n));
}

/**
 * Append psk_key_exchange_modes (45) + pre_shared_key (41, LAST extension!) to an existing ClientHello
 * message and fill the exact binder HMAC over the truncated transcript (prefix || truncated ClientHello),
 * hashed with the ticket suite's hash (binder length bl = Hash.length).
 */
/** @param {string} chBase @param {AcrTlsPsk__TLSClientTicket} tkt @param {bigint} nowSec @param {string} transcriptPfx @returns {string} */
function acr_tls_psk__tlsPskAppendChExt(chBase, tkt, nowSec, transcriptPfx) {
  const bl = acr_tls_psk__tlsPskLen(acr_tls_psk__tlsclientticketCipher(tkt));
  const ageS = al_wrap((nowSec - acr_tls_psk__tlsclientticketReceivedAt(tkt)));
  const ageMs = ((ageS < 0n) ? 0n : al_wrap((ageS * 1000n)));
  const obfAge = (al_wrap((ageMs + acr_tls_psk__tlsclientticketAgeAdd(tkt))) & 4294967295n);
  const ident = acr_tls_psk__tlsclientticketTicket(tkt);
  const idEntry = (bytesU16Be(al_len(ident)) + ident + bytesU32Be(obfAge));
  const pskExtLen = al_wrap((al_wrap((2n + al_len(idEntry))) + al_wrap((3n + bl))));
  const pskPrefix = (acr_tls_psk__tlsPskKexModesExt() + bytesU16Be(41n) + bytesU16Be(pskExtLen) + bytesU16Be(al_len(idEntry)) + idEntry);
  const addTotal = al_wrap((al_len(pskPrefix) + al_wrap((3n + bl))));
  const sidLen = al_at(chBase, 38n);
  const csOff = al_wrap((39n + sidLen));
  const csLen = u16BeAt(chBase, csOff);
  const compOff = al_wrap((al_wrap((csOff + 2n)) + csLen));
  const compLen = al_at(chBase, compOff);
  const extLenOff = al_wrap((al_wrap((compOff + 1n)) + compLen));
  const oldExtLen = u16BeAt(chBase, extLenOff);
  const newExtLen = al_wrap((oldExtLen + addTotal));
  const oldBodyLen = u24BeAt(chBase, 1n);
  const newBodyLen = al_wrap((oldBodyLen + addTotal));
  if ((newExtLen > 65535n)) {
    return chBase;
  } else {
    const truncCh = (bytesByte(1n) + bytesU24Be(newBodyLen) + al_sub(chBase, 4n, extLenOff) + bytesU16Be(newExtLen) + al_sub(chBase, al_wrap((extLenOff + 2n)), al_len(chBase)) + pskPrefix);
    const binder = acr_tls_psk__tlsPskComputeBinder(acr_tls_psk__tlsclientticketPsk(tkt), tlsHash(bl, (transcriptPfx + truncCh)));
    return (truncCh + bytesU16Be(al_wrap((1n + bl))) + bytesByte(bl) + binder);
  }
}

/** Walk ClientHello extensions to verify extension 41 (if present) is strictly the LAST extension. */
// local
/** @param {string} ch @param {bigint} off @param {bigint} end @param {boolean} seenPsk @returns {boolean} */
function acr_tls_psk__tlsPskLastExtLoop(ch, off, end, seenPsk) {
  if ((off === end)) {
    return true;
  } else if (al_truthy(seenPsk)) {
    return null;
  } else if ((al_wrap((off + 4n)) > end)) {
    return null;
  } else {
    const etype = u16BeAt(ch, off);
    const elen = u16BeAt(ch, al_wrap((off + 2n)));
    const nxt = al_wrap((al_wrap((off + 4n)) + elen));
    if ((nxt > end)) {
      return null;
    } else {
      return acr_tls_psk__tlsPskLastExtLoop(ch, nxt, end, al_bool((etype === 41n)));
    }
  }
}

/** Return true iff ClientHello extensions are well-formed and pre_shared_key (41), if present, is last. */
/** @param {string} ch @returns {boolean} */
function acr_tls_psk__tlsPskCheckLastExt(ch) {
  if ((al_len(ch) < 44n)) {
    return null;
  } else {
    const sidLen = al_at(ch, 38n);
    const csOff = al_wrap((39n + sidLen));
    if ((al_wrap((csOff + 2n)) > al_len(ch))) {
      return null;
    } else {
      const csLen = u16BeAt(ch, csOff);
      const compOff = al_wrap((al_wrap((csOff + 2n)) + csLen));
      if ((al_wrap((compOff + 1n)) > al_len(ch))) {
        return null;
      } else {
        const extOff = al_wrap((al_wrap((compOff + 1n)) + al_at(ch, compOff)));
        if ((al_wrap((extOff + 2n)) > al_len(ch))) {
          return null;
        } else {
          const extEnd = al_wrap((al_wrap((extOff + 2n)) + u16BeAt(ch, extOff)));
          if ((!(extEnd === al_len(ch)))) {
            return null;
          } else {
            return acr_tls_psk__tlsPskLastExtLoop(ch, al_wrap((extOff + 2n)), extEnd, null);
          }
        }
      }
    }
  }
}

/** Parse PskIdentity list inside pre_shared_key extension body. */
// local
/** @param {string} body @param {bigint} off @param {bigint} end @param {readonly [string, bigint][]} acc @returns {(readonly [string, bigint][] | null)} */
function acr_tls_psk__tlsPskParseIds(body, off, end, acc) {
  if ((off === end)) {
    return reverse(acc);
  } else if ((al_wrap((off + 6n)) > end)) {
    return null;
  } else {
    const ilen = u16BeAt(body, off);
    const aOff = al_wrap((al_wrap((off + 2n)) + ilen));
    const nxt = al_wrap((aOff + 4n));
    if (((ilen === 0n) || (nxt > end))) {
      return null;
    } else {
      return acr_tls_psk__tlsPskParseIds(body, nxt, end, cons(cons(al_sub(body, al_wrap((off + 2n)), aOff), bytesU32beAt(body, aOff)), acc));
    }
  }
}

/** Parse PskBinderEntry list inside pre_shared_key extension body. */
// local
/** @param {string} body @param {bigint} off @param {bigint} end @param {readonly string[]} acc @returns {(readonly string[] | null)} */
function acr_tls_psk__tlsPskParseBinders(body, off, end, acc) {
  if ((off === end)) {
    return reverse(acc);
  } else if ((off >= end)) {
    return null;
  } else {
    const blen = al_at(body, off);
    const nxt = al_wrap((al_wrap((off + 1n)) + blen));
    if (((blen < 32n) || (nxt > end))) {
      return null;
    } else {
      return acr_tls_psk__tlsPskParseBinders(body, nxt, end, cons(al_sub(body, al_wrap((off + 1n)), nxt), acc));
    }
  }
}

/** Parse ClientHello pre_shared_key extension body (verified to be the last extension in ch). */
/** @param {string} ch @param {string} body @returns {(AcrTlsPsk__TLSChPsk | null)} */
function acr_tls_psk__tlsPskParseChExt(ch, body) {
  const n = al_len(body);
  if ((n < 6n)) {
    return null;
  } else {
    const idsLen = u16BeAt(body, 0n);
    const bOff = al_wrap((2n + idsLen));
    if ((al_wrap((bOff + 2n)) > n)) {
      return null;
    } else {
      const bLen = u16BeAt(body, bOff);
      const bEnd = al_wrap((al_wrap((bOff + 2n)) + bLen));
      if ((!(bEnd === n))) {
        return null;
      } else {
        const ids = acr_tls_psk__tlsPskParseIds(body, 2n, bOff, null);
        const binders = acr_tls_psk__tlsPskParseBinders(body, al_wrap((bOff + 2n)), bEnd, null);
        if (((ids === null) || (binders === null) || (!(al_len(ids) === al_len(binders))))) {
          return null;
        } else {
          return acr_tls_psk__makeTlschpsk(ids, binders, al_wrap((al_len(ch) - al_wrap((2n + bLen)))));
        }
      }
    }
  }
}

/**
 * Unmask the uint32 wire age and compare with elapsed server time. Allow 10 seconds
 * for ticket delivery, client/server clock granularity, and handshake transit.
 */
// local
/** @param {AcrTlsPsk__TLSServerTicket} tkt @param {bigint} wireAge @param {bigint} nowSec @returns {boolean} */
function acr_tls_psk__tlsPskAgeOk(tkt, wireAge, nowSec) {
  const ageMs = (al_wrap((wireAge - acr_tls_psk__tlsserverticketAgeAdd(tkt))) & 4294967295n);
  const elapsedMs = al_wrap((al_wrap((nowSec - acr_tls_psk__tlsserverticketIssuedAt(tkt))) * 1000n));
  const delta = al_wrap((ageMs - elapsedMs));
  return (al_bool((delta >= -10000n)) && al_bool((delta <= 10000n)));
}

/**
 * Walk offered PSK identities/binders to select the first valid, unexpired, suite/ALPN-matching ticket and
 * verify its binder in constant time. Returns (cons index TLSServerTicket), (cons -1 ticket) when the selected
 * ticket's binder fails (RFC 8446 4.2.11: the server MUST abort), or nil when no ticket is usable.
 */
// local
/** @param {readonly [string, bigint][]} ids @param {readonly string[]} binders @param {bigint} idx @param {string} ticketKey @param {string} truncTh @param {bigint} cipher @param {string} alpn @param {boolean} requireClient @param {bigint} nowSec @returns {([bigint, AcrTlsPsk__TLSServerTicket] | null)} */
function acr_tls_psk__tlsPskSelectLoop(ids, binders, idx, ticketKey, truncTh, cipher, alpn, requireClient, nowSec) {
  if (((ids === null) || (binders === null))) {
    return null;
  } else {
    const blob = head(head(ids));
    const binder = head(binders);
    const tkt = acr_tls_psk__tlsPskOpenServerTicket(ticketKey, blob, nowSec);
    if (((!(tkt === null)) &&
      al_truthy(acr_tls_psk__tlsPskAgeOk(tkt, tail(head(ids)), nowSec)) &&
      (acr_tls_psk__tlsserverticketCipher(tkt) === cipher) &&
      al_equal(acr_tls_psk__tlsserverticketAlpn(tkt), alpn) &&
      ((!al_truthy(requireClient)) || (!(al_equal(acr_tls_psk__tlsserverticketPeerCert(tkt), "")))))) {
      if (al_truthy(bytesCtEq(binder, acr_tls_psk__tlsPskComputeBinder(acr_tls_psk__tlsserverticketPsk(tkt), truncTh)))) {
        return cons(idx, tkt);
      } else {
        return cons(-1n, tkt);
      }
    } else {
      return acr_tls_psk__tlsPskSelectLoop(tail(ids), tail(binders), al_wrap((idx + 1n)), ticketKey, truncTh, cipher, alpn, requireClient, nowSec);
    }
  }
}

/**
 * Select a matching PSK identity from ClientHello pre_shared_key extension; nil falls back to full handshake
 * and a negative index means the selected ticket's binder failed (abort the handshake).
 */
/** @param {AcrTlsPsk__TLSChPsk} chPsk @param {string} ch @param {string} transcriptPfx @param {string} ticketKey @param {bigint} cipher @param {string} alpn @param {boolean} requireClient @param {bigint} nowSec @returns {([bigint, AcrTlsPsk__TLSServerTicket] | null)} */
function acr_tls_psk__tlsPskSelectIdentity(chPsk, ch, transcriptPfx, ticketKey, cipher, alpn, requireClient, nowSec) {
  const truncTh = tlsTh(cipher, (transcriptPfx + al_sub(ch, 0n, acr_tls_psk__tlschpskTruncLen(chPsk))));
  return acr_tls_psk__tlsPskSelectLoop(acr_tls_psk__tlschpskIdentities(chPsk), acr_tls_psk__tlschpskBinders(chPsk), 0n, ticketKey, truncTh, cipher, alpn, requireClient, nowSec);
}

