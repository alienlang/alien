// [Alien pure view (js) | 50 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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

// module acr_quic_crypto

// export: cipher-aes-128-gcm, cipher-chacha20-poly1305, aes128-ecb-block, aes128-hp-mask, quic-hp-mask, quic-aead-encrypt, quic-aead-decrypt, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, quic-ed25519-cert, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv

// import acr_tls as tls

// import acr_quic_wire as w

/** RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301). */
/** @returns {bigint} */
function acr_quic_crypto__cipherAes128Gcm() {
  return 4865n;
}

/** RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303). */
/** @returns {bigint} */
function acr_quic_crypto__cipherChacha20Poly1305() {
  return 4867n;
}

/** Encode low 16 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_crypto__u16be(v) {
  return (w.b1((v >> 8n)) + w.b1(v));
}

/** Encode low 24 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_crypto__u24be(v) {
  return (w.b1((v >> 16n)) + w.b1((v >> 8n)) + w.b1(v));
}

/** Read big-endian 16-bit integer at offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_quic_crypto__rd16(s, i) {
  return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
}

/** Length-prefixed 16-bit TLS vector. */
// local
/** @param {string} s @returns {string} */
function acr_quic_crypto__vec16(s) {
  return (acr_quic_crypto__u16be(al_len(s)) + s);
}

/** Length-prefixed 24-bit TLS vector. */
// local
/** @param {string} s @returns {string} */
function acr_quic_crypto__vec24(s) {
  return (acr_quic_crypto__u24be(al_len(s)) + s);
}

/** Length-prefixed TLS extension (2-byte type, 2-byte length, body). */
// local
/** @param {bigint} etype @param {string} body @returns {string} */
function acr_quic_crypto__tlsExt(etype, body) {
  return (acr_quic_crypto__u16be(etype) + acr_quic_crypto__vec16(body));
}

/** Build a 16-byte string from 16 byte values using two 64-bit little-endian words (2 chunks, not 16). */
// local
/** @param {bigint} a0 @param {bigint} a1 @param {bigint} a2 @param {bigint} a3 @param {bigint} a4 @param {bigint} a5 @param {bigint} a6 @param {bigint} a7 @param {bigint} a8 @param {bigint} a9 @param {bigint} a10 @param {bigint} a11 @param {bigint} a12 @param {bigint} a13 @param {bigint} a14 @param {bigint} a15 @returns {string} */
function acr_quic_crypto__b16(a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12, a13, a14, a15) {
  const lo = (a0 | (al_wrap((a1 << 8n)) | (al_wrap((a2 << 16n)) | (al_wrap((a3 << 24n)) | (al_wrap((a4 << 32n)) | (al_wrap((a5 << 40n)) | al_wrap((a6 << 48n))))))));
  const hi = (a8 | (al_wrap((a9 << 8n)) | (al_wrap((a10 << 16n)) | (al_wrap((a11 << 24n)) | (al_wrap((a12 << 32n)) | (al_wrap((a13 << 40n)) | al_wrap((a14 << 48n))))))));
  return (al_sub(bytesU64(lo), 0n, 7n) + bytesByte(a7) + al_sub(bytesU64(hi), 0n, 7n) + bytesByte(a15));
}

/** FIPS 197 AES forward S-box as a 256-byte string. */
// local
/** @returns {string} */
function acr_quic_crypto__aesSbox() {
  return bytesConcat(
    [
      acr_quic_crypto__b16(99n, 124n, 119n, 123n, 242n, 107n, 111n, 197n, 48n, 1n, 103n, 43n, 254n, 215n, 171n, 118n),
      acr_quic_crypto__b16(202n, 130n, 201n, 125n, 250n, 89n, 71n, 240n, 173n, 212n, 162n, 175n, 156n, 164n, 114n, 192n),
      acr_quic_crypto__b16(183n, 253n, 147n, 38n, 54n, 63n, 247n, 204n, 52n, 165n, 229n, 241n, 113n, 216n, 49n, 21n),
      acr_quic_crypto__b16(4n, 199n, 35n, 195n, 24n, 150n, 5n, 154n, 7n, 18n, 128n, 226n, 235n, 39n, 178n, 117n),
      acr_quic_crypto__b16(9n, 131n, 44n, 26n, 27n, 110n, 90n, 160n, 82n, 59n, 214n, 179n, 41n, 227n, 47n, 132n),
      acr_quic_crypto__b16(83n, 209n, 0n, 237n, 32n, 252n, 177n, 91n, 106n, 203n, 190n, 57n, 74n, 76n, 88n, 207n),
      acr_quic_crypto__b16(208n, 239n, 170n, 251n, 67n, 77n, 51n, 133n, 69n, 249n, 2n, 127n, 80n, 60n, 159n, 168n),
      acr_quic_crypto__b16(81n, 163n, 64n, 143n, 146n, 157n, 56n, 245n, 188n, 182n, 218n, 33n, 16n, 255n, 243n, 210n),
      acr_quic_crypto__b16(205n, 12n, 19n, 236n, 95n, 151n, 68n, 23n, 196n, 167n, 126n, 61n, 100n, 93n, 25n, 115n),
      acr_quic_crypto__b16(96n, 129n, 79n, 220n, 34n, 42n, 144n, 136n, 70n, 238n, 184n, 20n, 222n, 94n, 11n, 219n),
      acr_quic_crypto__b16(224n, 50n, 58n, 10n, 73n, 6n, 36n, 92n, 194n, 211n, 172n, 98n, 145n, 149n, 228n, 121n),
      acr_quic_crypto__b16(231n, 200n, 55n, 109n, 141n, 213n, 78n, 169n, 108n, 86n, 244n, 234n, 101n, 122n, 174n, 8n),
      acr_quic_crypto__b16(186n, 120n, 37n, 46n, 28n, 166n, 180n, 198n, 232n, 221n, 116n, 31n, 75n, 189n, 139n, 138n),
      acr_quic_crypto__b16(112n, 62n, 181n, 102n, 72n, 3n, 246n, 14n, 97n, 53n, 87n, 185n, 134n, 193n, 29n, 158n),
      acr_quic_crypto__b16(225n, 248n, 152n, 17n, 105n, 217n, 142n, 148n, 155n, 30n, 135n, 233n, 206n, 85n, 40n, 223n),
      acr_quic_crypto__b16(140n, 161n, 137n, 13n, 191n, 230n, 66n, 104n, 65n, 153n, 45n, 15n, 176n, 84n, 187n, 22n)
    ]
  );
}

/** AES round constant for rounds 1..10. */
// local
/** @param {bigint} r @returns {bigint} */
function acr_quic_crypto__aesRcon(r) {
  if ((r === 1n)) {
    return 1n;
  } else if ((r === 2n)) {
    return 2n;
  } else if ((r === 3n)) {
    return 4n;
  } else if ((r === 4n)) {
    return 8n;
  } else if ((r === 5n)) {
    return 16n;
  } else if ((r === 6n)) {
    return 32n;
  } else if ((r === 7n)) {
    return 64n;
  } else if ((r === 8n)) {
    return 128n;
  } else if ((r === 9n)) {
    return 27n;
  } else {
    return 54n;
  }
}

/** Multiply byte b by 2 in GF(2^8) modulo x^8 + x^4 + x^3 + x + 1 (0x11b), branch-free. */
// local
/** @param {bigint} b @returns {bigint} */
function acr_quic_crypto__xtime(b) {
  return ((al_wrap((b << 1n)) & 255n) ^ (27n & al_wrap((0n - (b >> 7n)))));
}

/** Apply SubWord(RotWord(w)) XOR (rcon << 24) for one AES-128 key schedule step. */
// local
/** @param {string} sb @param {bigint} w @param {bigint} r @returns {bigint} */
function acr_quic_crypto__aesKeyCore(sb, w, r) {
  const b0 = al_at(sb, ((w >> 16n) & 255n));
  const b1 = al_at(sb, ((w >> 8n) & 255n));
  const b2 = al_at(sb, (w & 255n));
  const b3 = al_at(sb, ((w >> 24n) & 255n));
  return (al_wrap(((b0 ^ acr_quic_crypto__aesRcon(r)) << 24n)) | (al_wrap((b1 << 16n)) | (al_wrap((b2 << 8n)) | b3)));
}

/** SubBytes + ShiftRows + MixColumns for one 32-bit state column (rounds 1..9). */
// local
/** @param {string} sb @param {bigint} x0 @param {bigint} x1 @param {bigint} x2 @param {bigint} x3 @returns {bigint} */
function acr_quic_crypto__aesMixCol(sb, x0, x1, x2, x3) {
  const a0 = al_at(sb, ((x0 >> 24n) & 255n));
  const a1 = al_at(sb, ((x1 >> 16n) & 255n));
  const a2 = al_at(sb, ((x2 >> 8n) & 255n));
  const a3 = al_at(sb, (x3 & 255n));
  const t0 = ((a0 ^ a1) ^ (a2 ^ a3));
  const b0 = (a0 ^ (t0 ^ acr_quic_crypto__xtime((a0 ^ a1))));
  const b1 = (a1 ^ (t0 ^ acr_quic_crypto__xtime((a1 ^ a2))));
  const b2 = (a2 ^ (t0 ^ acr_quic_crypto__xtime((a2 ^ a3))));
  const b3 = (a3 ^ (t0 ^ acr_quic_crypto__xtime((a3 ^ a0))));
  return (al_wrap((b0 << 24n)) | (al_wrap((b1 << 16n)) | (al_wrap((b2 << 8n)) | b3)));
}

/** SubBytes + ShiftRows without MixColumns for one 32-bit column (final round 10). */
// local
/** @param {string} sb @param {bigint} x0 @param {bigint} x1 @param {bigint} x2 @param {bigint} x3 @returns {bigint} */
function acr_quic_crypto__aesFinCol(sb, x0, x1, x2, x3) {
  const a0 = al_at(sb, ((x0 >> 24n) & 255n));
  const a1 = al_at(sb, ((x1 >> 16n) & 255n));
  const a2 = al_at(sb, ((x2 >> 8n) & 255n));
  const a3 = al_at(sb, (x3 & 255n));
  return (al_wrap((a0 << 24n)) | (al_wrap((a1 << 16n)) | (al_wrap((a2 << 8n)) | a3)));
}

/** Tail-recursive 10-round AES-128 block encryption in register-sized 32-bit column words. */
// local
/** @param {string} sb @param {bigint} r @param {bigint} c0 @param {bigint} c1 @param {bigint} c2 @param {bigint} c3 @param {bigint} k0 @param {bigint} k1 @param {bigint} k2 @param {bigint} k3 @returns {string} */
function acr_quic_crypto__aesRounds(sb, r, c0, c1, c2, c3, k0, k1, k2, k3) {
  const nk0 = (k0 ^ acr_quic_crypto__aesKeyCore(sb, k3, r));
  const nk1 = (k1 ^ nk0);
  const nk2 = (k2 ^ nk1);
  const nk3 = (k3 ^ nk2);
  if ((r === 10n)) {
    return (w.be32((acr_quic_crypto__aesFinCol(sb, c0, c1, c2, c3) ^ nk0)) + w.be32((acr_quic_crypto__aesFinCol(sb, c1, c2, c3, c0) ^ nk1)) + w.be32((acr_quic_crypto__aesFinCol(sb, c2, c3, c0, c1) ^ nk2)) + w.be32((acr_quic_crypto__aesFinCol(sb, c3, c0, c1, c2) ^ nk3)));
  } else {
    return acr_quic_crypto__aesRounds(sb, al_wrap((r + 1n)), (acr_quic_crypto__aesMixCol(sb, c0, c1, c2, c3) ^ nk0), (acr_quic_crypto__aesMixCol(sb, c1, c2, c3, c0) ^ nk1), (acr_quic_crypto__aesMixCol(sb, c2, c3, c0, c1) ^ nk2), (acr_quic_crypto__aesMixCol(sb, c3, c0, c1, c2) ^ nk3), nk0, nk1, nk2, nk3);
  }
}

/** Encrypt one 16-byte block under a 16-byte key using FIPS 197 AES-128-ECB. */
/** @param {string} key @param {string} block @returns {string} */
function acr_quic_crypto__aes128EcbBlock(key, block) {
  if (((!(al_len(key) === 16n)) || (!(al_len(block) === 16n)))) {
    throw new Error("acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
  } else {
    const sb = acr_quic_crypto__aesSbox();
    const k0 = w.rd32(key, 0n);
    const k1 = w.rd32(key, 4n);
    const k2 = w.rd32(key, 8n);
    const k3 = w.rd32(key, 12n);
    return acr_quic_crypto__aesRounds(sb, 1n, (w.rd32(block, 0n) ^ k0), (w.rd32(block, 4n) ^ k1), (w.rd32(block, 8n) ^ k2), (w.rd32(block, 12n) ^ k3), k0, k1, k2, k3);
  }
}

/** RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes). */
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic_crypto__aes128HpMask(hp, sample) {
  return al_sub((acr_quic_crypto__aes128EcbBlock(hp, sample)), 0n, 5n);
}

/** Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20. */
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic_crypto__quicHpMask(hp, sample) {
  if ((al_len(hp) === 16n)) {
    return acr_quic_crypto__aes128HpMask(hp, sample);
  } else {
    return w.hpMask(hp, sample);
  }
}

/** Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} pt @returns {string} */
function acr_quic_crypto__quicAeadEncrypt(key, nonce, aad, pt) {
  if ((al_len(key) === 16n)) {
    return tls.aes128GcmEncrypt(key, nonce, aad, pt);
  } else {
    return tls.aeadEncrypt(key, nonce, aad, pt);
  }
}

/** Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ct @returns {(string | null)} */
function acr_quic_crypto__quicAeadDecrypt(key, nonce, aad, ct) {
  if ((al_len(key) === 16n)) {
    return tls.aes128GcmDecrypt(key, nonce, aad, ct);
  } else {
    return tls.aeadDecrypt(key, nonce, aad, ct);
  }
}

/** Encrypt payload under hdr and apply RFC 9001 header protection. */
// local
/** @param {string} hdr @param {bigint} pnoff @param {bigint} pnlen @param {bigint} pn @param {string} payload @param {string} key @param {string} iv @param {string} hp @param {boolean} long @returns {string} */
function acr_quic_crypto__protectRaw(hdr, pnoff, pnlen, pn, payload, key, iv, hp, long) {
  const ct = acr_quic_crypto__quicAeadEncrypt(key, w.pnNonce(iv, pn), hdr, payload);
  const soff = al_wrap((4n - pnlen));
  const mask = acr_quic_crypto__quicHpMask(hp, al_sub(ct, soff, al_wrap((soff + 16n))));
  const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
  const pnm = w.xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
  return (w.b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
}

/** Build a protected 1-RTT short header packet. */
/** @param {string} dcid @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {string} key @param {string} iv @param {string} hp @returns {string} */
function acr_quic_crypto__protectShortRaw(dcid, pn, largestAcked, payload, key, iv, hp) {
  const pnlen = w.pnEncodeLen(pn, largestAcked);
  const hdr = (w.b1((64n | al_wrap((pnlen - 1n)))) + dcid + w.pnBytes(pn, pnlen));
  return acr_quic_crypto__protectRaw(hdr, al_wrap((1n + al_len(dcid))), pnlen, pn, w.padMin(payload, al_wrap((4n - pnlen))), key, iv, hp, null);
}

/** Build a protected long header packet (ptype 0 Initial, 2 Handshake). */
/** @param {bigint} ptype @param {string} dcid @param {string} scid @param {string} token @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {string} key @param {string} iv @param {string} hp @returns {string} */
function acr_quic_crypto__protectLongRaw(ptype, dcid, scid, token, pn, largestAcked, payload, key, iv, hp) {
  const pnlen = w.pnEncodeLen(pn, largestAcked);
  const pl = w.padMin(payload, al_wrap((4n - pnlen)));
  const h0 = (w.b1((192n | (al_wrap((ptype << 4n)) | al_wrap((pnlen - 1n))))) + w.be32(1n) + w.b1(al_len(dcid)) + dcid + w.b1(al_len(scid)) + scid + ((ptype === 0n) ? (w.vlq(al_len(token)) + token) : ""));
  const lenv = w.vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16n)))));
  const hdr = (h0 + lenv + w.pnBytes(pn, pnlen));
  return acr_quic_crypto__protectRaw(hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, key, iv, hp, true);
}

/**
 * Remove header protection and authenticate pkt without rejecting reserved header bits (for
 * RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
 */
/** @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest) {
  if ((((!(al_len(key) === 16n)) && (!(al_len(key) === 32n))) ||
    (al_wrap((pnoff + 20n)) > end) ||
    (end > al_len(pkt)))) {
    return null;
  } else {
    const mask = acr_quic_crypto__quicHpMask(hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
    const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
    const pnlen = al_wrap(((b0 & 3n) + 1n));
    const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
    if (((!al_truthy(long)) && ((b0 & 4n) === 4n))) {
      return null;
    } else {
      const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
      const pt = acr_quic_crypto__quicAeadDecrypt(key, w.pnNonce(iv, pn), hdr, al_sub(pkt, al_wrap((pnoff + pnlen)), end));
      if ((pt === null)) {
        return null;
      } else {
        return cons(pn, cons(pt, b0));
      }
    }
  }
}

/** Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt. */
/** @param {string} pkt @param {bigint} pnoff @param {bigint} end @param {boolean} long @param {string} key @param {string} iv @param {string} hp @param {bigint} largest @returns {([bigint, [string, bigint]] | null)} */
function acr_quic_crypto__unprotectRaw(pkt, pnoff, end, long, key, iv, hp, largest) {
  const r = acr_quic_crypto__unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest);
  if ((r === null)) {
    return null;
  } else {
    const b0 = tail(tail(r));
    if ((!((b0 & 128n) === 0n))) {
      if ((!((b0 & 12n) === 0n))) {
        return null;
      } else {
        return r;
      }
    } else if ((!((b0 & 28n) === 0n))) {
      return null;
    } else {
      return r;
    }
  }
}

/** Encode a DER length field (short form < 128, 1-byte or 2-byte long form). */
// local
/** @param {bigint} n @returns {string} */
function acr_quic_crypto__derLen(n) {
  if ((n < 128n)) {
    return bytesByte(n);
  } else if ((n < 256n)) {
    return (bytesByte(129n) + bytesByte(n));
  } else {
    return (bytesByte(130n) + acr_quic_crypto__u16be(n));
  }
}

/** Wrap DER content bytes with tag and DER length. */
// local
/** @param {bigint} tag @param {string} body @returns {string} */
function acr_quic_crypto__derWrap(tag, body) {
  return (bytesByte(tag) + acr_quic_crypto__derLen(al_len(body)) + body);
}

/** Wrap DER SEQUENCE (tag 0x30). */
// local
/** @param {string} body @returns {string} */
function acr_quic_crypto__derSeq(body) {
  return acr_quic_crypto__derWrap(48n, body);
}

/** Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits. */
// local
/** @param {string} body @returns {string} */
function acr_quic_crypto__derBits(body) {
  return acr_quic_crypto__derWrap(3n, (bytesByte(0n) + body));
}

/** Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate. */
/** @param {string} seed @param {string} pub @returns {string} */
function acr_quic_crypto__quicEd25519Cert(seed, pub) {
  const edOid = w.hexc("06032b6570");
  const sigAlg = acr_quic_crypto__derSeq(edOid);
  const ver = acr_quic_crypto__derWrap(160n, acr_quic_crypto__derWrap(2n, bytesByte(2n)));
  const ser = acr_quic_crypto__derWrap(2n, bytesByte(1n));
  const cnOid = w.hexc("550403");
  const name = acr_quic_crypto__derSeq(acr_quic_crypto__derWrap(49n, acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(6n, cnOid) + acr_quic_crypto__derWrap(12n, "localhost")))));
  const val = acr_quic_crypto__derSeq((acr_quic_crypto__derWrap(23n, "240101000000Z") + acr_quic_crypto__derWrap(23n, "340101000000Z")));
  const spki = acr_quic_crypto__derSeq((sigAlg + acr_quic_crypto__derBits(pub)));
  const tbs = acr_quic_crypto__derSeq((ver + ser + sigAlg + name + val + name + spki));
  const sig = tls.ed25519Sign(seed, tbs);
  return acr_quic_crypto__derSeq((tbs + sigAlg + acr_quic_crypto__derBits(sig)));
}

/** Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert). */
class AcrQuicCrypto__TlsChParsed {
  constructor(sessionId, cipher, peerPub, alpn, tp, err) {
    this.sessionId = sessionId;
    this.cipher = cipher;
    this.peerPub = peerPub;
    this.alpn = alpn;
    this.tp = tp;
    this.err = err;
    Object.freeze(this);
  }
}

/**
 * Build a standard RFC 8446 TLS 1.3 ClientHello carrying ALPN and quic_transport_parameters (0x0039).
 * cipher-pref 0 offers AES-128-GCM then ChaCha20-Poly1305; 0x1301 or 0x1303 offers only that suite.
 */
/** @param {string} random @param {string} pub @param {string} alpn @param {string} tp @param {bigint} cipherPref @returns {string} */
function acr_quic_crypto__tlsBuildCh(random, pub, alpn, tp, cipherPref) {
  const suites = ((cipherPref === acr_quic_crypto__cipherAes128Gcm()) ? acr_quic_crypto__u16be(acr_quic_crypto__cipherAes128Gcm()) : ((cipherPref === acr_quic_crypto__cipherChacha20Poly1305()) ? acr_quic_crypto__u16be(acr_quic_crypto__cipherChacha20Poly1305()) : (acr_quic_crypto__u16be(acr_quic_crypto__cipherAes128Gcm()) + acr_quic_crypto__u16be(acr_quic_crypto__cipherChacha20Poly1305()))));
  const eVer = acr_quic_crypto__tlsExt(43n, (bytesByte(2n) + acr_quic_crypto__u16be(772n)));
  const eGrp = acr_quic_crypto__tlsExt(10n, acr_quic_crypto__vec16(acr_quic_crypto__u16be(29n)));
  const eSig = acr_quic_crypto__tlsExt(13n, acr_quic_crypto__vec16(acr_quic_crypto__u16be(2055n)));
  const eKs = acr_quic_crypto__tlsExt(51n, acr_quic_crypto__vec16((acr_quic_crypto__u16be(29n) + acr_quic_crypto__vec16(pub))));
  const eAlpn = acr_quic_crypto__tlsExt(16n, acr_quic_crypto__vec16(w.alpnBytes(alpn)));
  const eTp = acr_quic_crypto__tlsExt(57n, tp);
  const body = (acr_quic_crypto__u16be(771n) + random + bytesByte(0n) + acr_quic_crypto__vec16(suites) + bytesByte(1n) + bytesByte(0n) + acr_quic_crypto__vec16((eVer + eGrp + eSig + eKs + eAlpn + eTp)));
  return w.hsWrap(1n, body);
}

/** Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} pref @param {boolean} hasAes @param {boolean} hasCc @returns {bigint} */
function acr_quic_crypto__pickCipher(s, p, end, pref, hasAes, hasCc) {
  if ((p >= end)) {
    if ((pref === acr_quic_crypto__cipherAes128Gcm())) {
      if (al_truthy(hasAes)) {
        return acr_quic_crypto__cipherAes128Gcm();
      } else {
        return 0n;
      }
    } else if ((pref === acr_quic_crypto__cipherChacha20Poly1305())) {
      if (al_truthy(hasCc)) {
        return acr_quic_crypto__cipherChacha20Poly1305();
      } else {
        return 0n;
      }
    } else if (al_truthy(hasCc)) {
      return acr_quic_crypto__cipherChacha20Poly1305();
    } else if (al_truthy(hasAes)) {
      return acr_quic_crypto__cipherAes128Gcm();
    } else {
      return 0n;
    }
  } else {
    const cs = acr_quic_crypto__rd16(s, p);
    return acr_quic_crypto__pickCipher(s, al_wrap((p + 2n)), end, pref, (al_truthy(hasAes) ? hasAes : al_bool((cs === acr_quic_crypto__cipherAes128Gcm()))), (al_truthy(hasCc) ? hasCc : al_bool((cs === acr_quic_crypto__cipherChacha20Poly1305()))));
  }
}

/** Check whether a 2-byte big-endian list in s[p..end) contains want. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} want @returns {boolean} */
function acr_quic_crypto__hasU16(s, p, end, want) {
  if ((al_wrap((p + 2n)) > end)) {
    return null;
  } else if ((acr_quic_crypto__rd16(s, p) === want)) {
    return true;
  } else {
    return acr_quic_crypto__hasU16(s, al_wrap((p + 2n)), end, want);
  }
}

/** Scan client key_share entries for X25519 (group 0x001d, 32-byte key), returning the key or "". */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @returns {string} */
function acr_quic_crypto__findX25519Share(s, p, end) {
  if ((al_wrap((p + 4n)) > end)) {
    return "";
  } else {
    const grp = acr_quic_crypto__rd16(s, p);
    const kl = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const nxt = al_wrap((al_wrap((p + 4n)) + kl));
    if ((nxt > end)) {
      return "";
    } else if (((grp === 29n) && (kl === 32n))) {
      return al_sub(s, al_wrap((p + 4n)), nxt);
    } else {
      return acr_quic_crypto__findX25519Share(s, nxt, end);
    }
  }
}

/** Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "". */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {string} want @returns {string} */
function acr_quic_crypto__findAlpn(s, p, end, want) {
  if ((p >= end)) {
    return "";
  } else {
    const n = al_at(s, p);
    const nxt = al_wrap((al_wrap((p + 1n)) + n));
    if (((n === 0n) || (nxt > end))) {
      return "";
    } else if (al_equal(al_sub(s, al_wrap((p + 1n)), nxt), want)) {
      return want;
    } else {
      return acr_quic_crypto__findAlpn(s, nxt, end, want);
    }
  }
}

/**
 * Walk ClientHello extensions extracting supported_versions, X25519 key_share, ALPN, sig_algs and QUIC TP.
 * Rejects duplicate extension types (RFC 8446 Section 4.2), > 64 extensions (DoS cap), and missing Ed25519 sig_alg.
 */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {string} wantAlpn @param {ReadonlyMap<bigint, boolean>} seen @param {bigint} cnt @param {boolean} v13 @param {string} pub @param {string} alpn @param {string} tp @param {boolean} gotTp @returns {readonly string[]} */
function acr_quic_crypto__scanChExts(s, p, end, wantAlpn, seen, cnt, v13, pub, alpn, tp, gotTp) {
  if ((p >= end)) {
    return [(al_truthy(v13) ? "1" : "0"), pub, alpn, tp, (al_truthy(gotTp) ? "1" : "0")];
  } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
    return ["E", "", "", "", "0"];
  } else {
    const et = acr_quic_crypto__rd16(s, p);
    const el = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const b0 = al_wrap((p + 4n));
    const nxt = al_wrap((b0 + el));
    if ((nxt > end)) {
      return ["E", "", "", "", "0"];
    } else if (seen.has(et)) {
      return ["I", "", "", "", "0"];
    } else if ((et === 43n)) {
      const ok = (
        (el >= 3n)
          ? (
            (al_wrap((1n + al_at(s, b0))) === el)
              ? acr_quic_crypto__hasU16(s, al_wrap((b0 + 1n)), nxt, 772n)
              : null
          )
          : null
      );
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), (al_truthy(v13) ? v13 : ok), pub, alpn, tp, gotTp);
    } else if ((et === 13n)) {
      if (((el < 4n) || (!((el & 1n) === 0n)) || (!(al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el)))) {
        return ["E", "", "", "", "0"];
      } else if ((!(al_truthy(acr_quic_crypto__hasU16(s, al_wrap((b0 + 2n)), nxt, 2055n))))) {
        return ["S", "", "", "", "0"];
      } else {
        return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, alpn, tp, gotTp);
      }
    } else if ((et === 51n)) {
      const k = (
        ((el >= 2n) && (al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el))
          ? acr_quic_crypto__findX25519Share(s, al_wrap((b0 + 2n)), nxt)
          : ""
      );
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, ((al_len(k) === 32n) ? k : pub), alpn, tp, gotTp);
    } else if ((et === 16n)) {
      const a = (
        ((el >= 2n) && (al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el))
          ? acr_quic_crypto__findAlpn(s, al_wrap((b0 + 2n)), nxt, wantAlpn)
          : ""
      );
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, ((al_len(a) > 0n) ? a : alpn), tp, gotTp);
    } else if ((et === 57n)) {
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, alpn, al_sub(s, b0, nxt), true);
    } else {
      return acr_quic_crypto__scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, alpn, tp, gotTp);
    }
  }
}

/** Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code. */
/** @param {string} body @param {string} wantAlpn @param {bigint} cipherPref @returns {AcrQuicCrypto__TlsChParsed} */
function acr_quic_crypto__tlsParseCh(body, wantAlpn, cipherPref) {
  const n = al_len(body);
  if (((n < 39n) || (!(acr_quic_crypto__rd16(body, 0n) === 771n)))) {
    return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
  } else {
    const sidl = al_at(body, 34n);
    const p1 = al_wrap((35n + sidl));
    if (((sidl > 32n) || (al_wrap((p1 + 2n)) > n))) {
      return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
    } else {
      const sid = al_sub(body, 35n, p1);
      const csl = acr_quic_crypto__rd16(body, p1);
      const p2 = al_wrap((al_wrap((p1 + 2n)) + csl));
      if (((csl < 2n) || (!((csl & 1n) === 0n)) || (al_wrap((p2 + 1n)) > n))) {
        return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
      } else {
        const cipher = acr_quic_crypto__pickCipher(body, al_wrap((p1 + 2n)), p2, cipherPref, null, null);
        const cml = al_at(body, p2);
        const p3 = al_wrap((al_wrap((p2 + 1n)) + cml));
        if (((!(cml === 1n)) || (al_wrap((p3 + 2n)) > n) || (!(al_at(body, al_wrap((p2 + 1n))) === 0n)))) {
          return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
        } else {
          const extl = acr_quic_crypto__rd16(body, p3);
          const e0 = al_wrap((p3 + 2n));
          if ((!(al_wrap((e0 + extl)) === n))) {
            return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
          } else {
            const ex = acr_quic_crypto__scanChExts(body, e0, n, wantAlpn, new Map(), 0n, null, "", "", "", null);
            const v13 = nth(0n, ex);
            const pub = nth(1n, ex);
            const alpn = nth(2n, ex);
            const tp = nth(3n, ex);
            const gotTp = al_equal(nth(4n, ex), "1");
            if (al_equal(v13, "E")) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 306n);
            } else if (al_equal(v13, "I")) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 303n);
            } else if (al_equal(v13, "S")) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 296n);
            } else if ((!(al_equal(v13, "1")))) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 326n);
            } else if ((cipher === 0n)) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 296n);
            } else if ((!(al_len(pub) === 32n))) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 296n);
            } else if ((!(al_equal(alpn, wantAlpn)))) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 376n);
            } else if ((!al_truthy(gotTp))) {
              return acr_quic_crypto__makeTlschparsed("", 0n, "", "", "", 365n);
            } else {
              return acr_quic_crypto__makeTlschparsed(sid, cipher, pub, alpn, tp, 0n);
            }
          }
        }
      }
    }
  }
}

/** Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and X25519 key_share. */
/** @param {string} random @param {string} sessionId @param {bigint} cipher @param {string} pub @returns {string} */
function acr_quic_crypto__tlsBuildSh(random, sessionId, cipher, pub) {
  const eVer = acr_quic_crypto__tlsExt(43n, acr_quic_crypto__u16be(772n));
  const eKs = acr_quic_crypto__tlsExt(51n, (acr_quic_crypto__u16be(29n) + acr_quic_crypto__vec16(pub)));
  const body = (acr_quic_crypto__u16be(771n) + random + bytesByte(al_len(sessionId)) + sessionId + acr_quic_crypto__u16be(cipher) + bytesByte(0n) + acr_quic_crypto__vec16((eVer + eKs)));
  return w.hsWrap(2n, body);
}

/** Walk ServerHello extensions extracting supported_versions (0x0304) and X25519 key_share; rejects duplicates and > 64 extensions. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {ReadonlyMap<bigint, boolean>} seen @param {bigint} cnt @param {boolean} v13 @param {string} pub @returns {(string | null)} */
function acr_quic_crypto__scanShExts(s, p, end, seen, cnt, v13, pub) {
  if ((p >= end)) {
    if ((al_truthy(v13) && (al_len(pub) === 32n))) {
      return pub;
    } else {
      return null;
    }
  } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
    return null;
  } else {
    const et = acr_quic_crypto__rd16(s, p);
    const el = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const b0 = al_wrap((p + 4n));
    const nxt = al_wrap((b0 + el));
    if (((nxt > end) || seen.has(et))) {
      return null;
    } else if ((et === 43n)) {
      if (((el === 2n) && (acr_quic_crypto__rd16(s, b0) === 772n))) {
        return acr_quic_crypto__scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), true, pub);
      } else {
        return null;
      }
    } else if ((et === 51n)) {
      if (((el === 36n) &&
        (acr_quic_crypto__rd16(s, b0) === 29n) &&
        (acr_quic_crypto__rd16(s, al_wrap((b0 + 2n))) === 32n))) {
        return acr_quic_crypto__scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, al_sub(s, al_wrap((b0 + 4n)), nxt));
      } else {
        return null;
      }
    } else {
      return acr_quic_crypto__scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub);
    }
  }
}

/** RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")). */
// local
/** @returns {string} */
function acr_quic_crypto__hrrRandom() {
  return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c");
}

/**
 * Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-x25519-pub), or nil.
 * Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
 */
/** @param {string} body @param {bigint} cipherPref @returns {([bigint, string] | null)} */
function acr_quic_crypto__tlsParseSh(body, cipherPref) {
  const n = al_len(body);
  if (((n < 40n) ||
    (!(acr_quic_crypto__rd16(body, 0n) === 771n)) ||
    al_equal(al_sub(body, 2n, 34n), acr_quic_crypto__hrrRandom()))) {
    return null;
  } else {
    const sidl = al_at(body, 34n);
    const p1 = al_wrap((35n + sidl));
    if (((!(sidl === 0n)) || (al_wrap((p1 + 5n)) > n))) {
      return null;
    } else {
      const cs = acr_quic_crypto__rd16(body, p1);
      const comp = al_at(body, al_wrap((p1 + 2n)));
      const extl = acr_quic_crypto__rd16(body, al_wrap((p1 + 3n)));
      const e0 = al_wrap((p1 + 5n));
      const csOk = (
        (
          al_bool((cs === acr_quic_crypto__cipherAes128Gcm())) ||
          al_bool((cs === acr_quic_crypto__cipherChacha20Poly1305()))
        ) &&
        (al_bool((cipherPref === 0n)) || al_bool((cs === cipherPref)))
      );
      if (((!al_truthy(csOk)) || (!(comp === 0n)) || (!(al_wrap((e0 + extl)) === n)))) {
        return null;
      } else {
        const pub = acr_quic_crypto__scanShExts(body, e0, n, new Map(), 0n, null, "");
        if ((pub === null)) {
          return null;
        } else {
          return cons(cs, pub);
        }
      }
    }
  }
}

/** Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039). */
/** @param {string} alpn @param {string} tp @returns {string} */
function acr_quic_crypto__tlsBuildEe(alpn, tp) {
  const exts = (acr_quic_crypto__tlsExt(16n, acr_quic_crypto__vec16(w.alpnBytes(alpn))) + acr_quic_crypto__tlsExt(57n, tp));
  return w.hsWrap(8n, acr_quic_crypto__vec16(exts));
}

/** Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {ReadonlyMap<bigint, boolean>} seen @param {bigint} cnt @param {string} alpn @param {string} tp @param {boolean} gotTp @returns {([string, string] | null)} */
function acr_quic_crypto__scanEeExts(s, p, end, seen, cnt, alpn, tp, gotTp) {
  if ((p >= end)) {
    if (al_truthy(gotTp)) {
      return cons(alpn, tp);
    } else {
      return null;
    }
  } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
    return null;
  } else {
    const et = acr_quic_crypto__rd16(s, p);
    const el = acr_quic_crypto__rd16(s, al_wrap((p + 2n)));
    const b0 = al_wrap((p + 4n));
    const nxt = al_wrap((b0 + el));
    if (((nxt > end) || seen.has(et))) {
      return null;
    } else if ((et === 16n)) {
      if (((el < 4n) || (!(al_wrap((2n + acr_quic_crypto__rd16(s, b0))) === el)))) {
        return null;
      } else {
        const al = al_at(s, al_wrap((b0 + 2n)));
        if ((!(al_wrap((al_wrap((b0 + 3n)) + al)) === nxt))) {
          return null;
        } else {
          return acr_quic_crypto__scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), al_sub(s, al_wrap((b0 + 3n)), nxt), tp, gotTp);
        }
      }
    } else if ((et === 57n)) {
      return acr_quic_crypto__scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, al_sub(s, b0, nxt), true);
    } else {
      return acr_quic_crypto__scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, tp, gotTp);
    }
  }
}

/** Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil. */
/** @param {string} body @returns {([string, string] | null)} */
function acr_quic_crypto__tlsParseEe(body) {
  const n = al_len(body);
  if ((n < 2n)) {
    return null;
  } else {
    const extl = acr_quic_crypto__rd16(body, 0n);
    if ((!(al_wrap((2n + extl)) === n))) {
      return null;
    } else {
      return acr_quic_crypto__scanEeExts(body, 2n, n, new Map(), 0n, "", "", null);
    }
  }
}

/** Build a standard RFC 8446 Certificate message containing one X.509 DER certificate. */
/** @param {string} certDer @returns {string} */
function acr_quic_crypto__tlsBuildCert(certDer) {
  const entry = (acr_quic_crypto__vec24(certDer) + acr_quic_crypto__u16be(0n));
  return w.hsWrap(11n, (bytesByte(0n) + acr_quic_crypto__vec24(entry)));
}

/** Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation. */
// local
/** @param {string} body @param {bigint} p @param {bigint} end @returns {boolean} */
function acr_quic_crypto__walkCertEntries(body, p, end) {
  if ((p === end)) {
    return true;
  } else if ((al_wrap((p + 5n)) > end)) {
    return null;
  } else {
    const clen = w.rd24(body, p);
    const c1 = al_wrap((al_wrap((p + 3n)) + clen));
    if (((clen === 0n) || (al_wrap((c1 + 2n)) > end))) {
      return null;
    } else {
      const extl = acr_quic_crypto__rd16(body, c1);
      const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
      if ((nxt > end)) {
        return null;
      } else {
        return acr_quic_crypto__walkCertEntries(body, nxt, end);
      }
    }
  }
}

/** Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil. */
/** @param {string} body @returns {(string | null)} */
function acr_quic_crypto__tlsParseCert(body) {
  const n = al_len(body);
  if ((n < 7n)) {
    return null;
  } else {
    const ctxl = al_at(body, 0n);
    const p1 = al_wrap((1n + ctxl));
    if (((!(ctxl === 0n)) || (al_wrap((p1 + 6n)) > n))) {
      return null;
    } else {
      const listl = w.rd24(body, p1);
      const p2 = al_wrap((p1 + 3n));
      if (((listl < 5n) || (!(al_wrap((p2 + listl)) === n)))) {
        return null;
      } else {
        const clen = w.rd24(body, p2);
        const c0 = al_wrap((p2 + 3n));
        const c1 = al_wrap((c0 + clen));
        if (((clen === 0n) || (al_wrap((c1 + 2n)) > n))) {
          return null;
        } else {
          const extl = acr_quic_crypto__rd16(body, c1);
          const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
          if (((nxt > n) || (!(al_truthy(acr_quic_crypto__walkCertEntries(body, nxt, n)))))) {
            return null;
          } else {
            return tls.acrTlsCertPubkey(al_sub(body, c0, c1));
          }
        }
      }
    }
  }
}

/** Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807). */
/** @param {string} sig @returns {string} */
function acr_quic_crypto__tlsBuildCv(sig) {
  return w.hsWrap(15n, (acr_quic_crypto__u16be(2055n) + acr_quic_crypto__vec16(sig)));
}

/** Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil. */
/** @param {string} body @returns {([bigint, string] | null)} */
function acr_quic_crypto__tlsParseCv(body) {
  const n = al_len(body);
  if ((n < 4n)) {
    return null;
  } else {
    const alg = acr_quic_crypto__rd16(body, 0n);
    const sl = acr_quic_crypto__rd16(body, 2n);
    if ((!(al_wrap((4n + sl)) === n))) {
      return null;
    } else {
      return cons(alg, al_sub(body, 4n, n));
    }
  }
}

