// [Alien pure view (ts) | 50 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

import * as tls from "./acr_tls";

import * as w from "./acr_quic_wire";

export namespace acr_quic_crypto {
  // export: cipher-aes-128-gcm, cipher-chacha20-poly1305, aes128-ecb-block, aes128-hp-mask, quic-hp-mask, quic-aead-encrypt, quic-aead-decrypt, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, quic-ed25519-cert, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv

  /** RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301). */
  export function cipherAes128Gcm(): bigint {
    return 4865n;
  }

  /** RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303). */
  export function cipherChacha20Poly1305(): bigint {
    return 4867n;
  }

  /** Encode low 16 bits of v big-endian. */
  // local
  function u16be(v: bigint): string {
    return (w.b1((v >> 8n)) + w.b1(v));
  }

  /** Encode low 24 bits of v big-endian. */
  // local
  function u24be(v: bigint): string {
    return (w.b1((v >> 16n)) + w.b1((v >> 8n)) + w.b1(v));
  }

  /** Read big-endian 16-bit integer at offset i. */
  // local
  function rd16(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
  }

  /** Length-prefixed 16-bit TLS vector. */
  // local
  function vec16(s: string): string {
    return (u16be(al_len(s)) + s);
  }

  /** Length-prefixed 24-bit TLS vector. */
  // local
  function vec24(s: string): string {
    return (u24be(al_len(s)) + s);
  }

  /** Length-prefixed TLS extension (2-byte type, 2-byte length, body). */
  // local
  function tlsExt(etype: bigint, body: string): string {
    return (u16be(etype) + vec16(body));
  }

  /** Build a 16-byte string from 16 byte values using two 64-bit little-endian words (2 chunks, not 16). */
  // local
  function b16(a0: bigint, a1: bigint, a2: bigint, a3: bigint, a4: bigint, a5: bigint, a6: bigint, a7: bigint, a8: bigint, a9: bigint, a10: bigint, a11: bigint, a12: bigint, a13: bigint, a14: bigint, a15: bigint): string {
    const lo = (a0 | (al_wrap((a1 << 8n)) | (al_wrap((a2 << 16n)) | (al_wrap((a3 << 24n)) | (al_wrap((a4 << 32n)) | (al_wrap((a5 << 40n)) | al_wrap((a6 << 48n))))))));
    const hi = (a8 | (al_wrap((a9 << 8n)) | (al_wrap((a10 << 16n)) | (al_wrap((a11 << 24n)) | (al_wrap((a12 << 32n)) | (al_wrap((a13 << 40n)) | al_wrap((a14 << 48n))))))));
    return (al_sub(bytesU64(lo), 0n, 7n) + bytesByte(a7) + al_sub(bytesU64(hi), 0n, 7n) + bytesByte(a15));
  }

  /** FIPS 197 AES forward S-box as a 256-byte string. */
  // local
  function aesSbox(): string {
    return bytesConcat(
      [
        b16(99n, 124n, 119n, 123n, 242n, 107n, 111n, 197n, 48n, 1n, 103n, 43n, 254n, 215n, 171n, 118n),
        b16(202n, 130n, 201n, 125n, 250n, 89n, 71n, 240n, 173n, 212n, 162n, 175n, 156n, 164n, 114n, 192n),
        b16(183n, 253n, 147n, 38n, 54n, 63n, 247n, 204n, 52n, 165n, 229n, 241n, 113n, 216n, 49n, 21n),
        b16(4n, 199n, 35n, 195n, 24n, 150n, 5n, 154n, 7n, 18n, 128n, 226n, 235n, 39n, 178n, 117n),
        b16(9n, 131n, 44n, 26n, 27n, 110n, 90n, 160n, 82n, 59n, 214n, 179n, 41n, 227n, 47n, 132n),
        b16(83n, 209n, 0n, 237n, 32n, 252n, 177n, 91n, 106n, 203n, 190n, 57n, 74n, 76n, 88n, 207n),
        b16(208n, 239n, 170n, 251n, 67n, 77n, 51n, 133n, 69n, 249n, 2n, 127n, 80n, 60n, 159n, 168n),
        b16(81n, 163n, 64n, 143n, 146n, 157n, 56n, 245n, 188n, 182n, 218n, 33n, 16n, 255n, 243n, 210n),
        b16(205n, 12n, 19n, 236n, 95n, 151n, 68n, 23n, 196n, 167n, 126n, 61n, 100n, 93n, 25n, 115n),
        b16(96n, 129n, 79n, 220n, 34n, 42n, 144n, 136n, 70n, 238n, 184n, 20n, 222n, 94n, 11n, 219n),
        b16(224n, 50n, 58n, 10n, 73n, 6n, 36n, 92n, 194n, 211n, 172n, 98n, 145n, 149n, 228n, 121n),
        b16(231n, 200n, 55n, 109n, 141n, 213n, 78n, 169n, 108n, 86n, 244n, 234n, 101n, 122n, 174n, 8n),
        b16(186n, 120n, 37n, 46n, 28n, 166n, 180n, 198n, 232n, 221n, 116n, 31n, 75n, 189n, 139n, 138n),
        b16(112n, 62n, 181n, 102n, 72n, 3n, 246n, 14n, 97n, 53n, 87n, 185n, 134n, 193n, 29n, 158n),
        b16(225n, 248n, 152n, 17n, 105n, 217n, 142n, 148n, 155n, 30n, 135n, 233n, 206n, 85n, 40n, 223n),
        b16(140n, 161n, 137n, 13n, 191n, 230n, 66n, 104n, 65n, 153n, 45n, 15n, 176n, 84n, 187n, 22n)
      ]
    );
  }

  /** AES round constant for rounds 1..10. */
  // local
  function aesRcon(r: bigint): bigint {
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
  function xtime(b: bigint): bigint {
    return ((al_wrap((b << 1n)) & 255n) ^ (27n & al_wrap((0n - (b >> 7n)))));
  }

  /** Apply SubWord(RotWord(w)) XOR (rcon << 24) for one AES-128 key schedule step. */
  // local
  function aesKeyCore(sb: string, w: bigint, r: bigint): bigint {
    const b0 = al_at(sb, ((w >> 16n) & 255n));
    const b1 = al_at(sb, ((w >> 8n) & 255n));
    const b2 = al_at(sb, (w & 255n));
    const b3 = al_at(sb, ((w >> 24n) & 255n));
    return (al_wrap(((b0 ^ aesRcon(r)) << 24n)) | (al_wrap((b1 << 16n)) | (al_wrap((b2 << 8n)) | b3)));
  }

  /** SubBytes + ShiftRows + MixColumns for one 32-bit state column (rounds 1..9). */
  // local
  function aesMixCol(sb: string, x0: bigint, x1: bigint, x2: bigint, x3: bigint): bigint {
    const a0 = al_at(sb, ((x0 >> 24n) & 255n));
    const a1 = al_at(sb, ((x1 >> 16n) & 255n));
    const a2 = al_at(sb, ((x2 >> 8n) & 255n));
    const a3 = al_at(sb, (x3 & 255n));
    const t0 = ((a0 ^ a1) ^ (a2 ^ a3));
    const b0 = (a0 ^ (t0 ^ xtime((a0 ^ a1))));
    const b1 = (a1 ^ (t0 ^ xtime((a1 ^ a2))));
    const b2 = (a2 ^ (t0 ^ xtime((a2 ^ a3))));
    const b3 = (a3 ^ (t0 ^ xtime((a3 ^ a0))));
    return (al_wrap((b0 << 24n)) | (al_wrap((b1 << 16n)) | (al_wrap((b2 << 8n)) | b3)));
  }

  /** SubBytes + ShiftRows without MixColumns for one 32-bit column (final round 10). */
  // local
  function aesFinCol(sb: string, x0: bigint, x1: bigint, x2: bigint, x3: bigint): bigint {
    const a0 = al_at(sb, ((x0 >> 24n) & 255n));
    const a1 = al_at(sb, ((x1 >> 16n) & 255n));
    const a2 = al_at(sb, ((x2 >> 8n) & 255n));
    const a3 = al_at(sb, (x3 & 255n));
    return (al_wrap((a0 << 24n)) | (al_wrap((a1 << 16n)) | (al_wrap((a2 << 8n)) | a3)));
  }

  /** Tail-recursive 10-round AES-128 block encryption in register-sized 32-bit column words. */
  // local
  function aesRounds(sb: string, r: bigint, c0: bigint, c1: bigint, c2: bigint, c3: bigint, k0: bigint, k1: bigint, k2: bigint, k3: bigint): string {
    const nk0 = (k0 ^ aesKeyCore(sb, k3, r));
    const nk1 = (k1 ^ nk0);
    const nk2 = (k2 ^ nk1);
    const nk3 = (k3 ^ nk2);
    if ((r === 10n)) {
      return (w.be32((aesFinCol(sb, c0, c1, c2, c3) ^ nk0)) + w.be32((aesFinCol(sb, c1, c2, c3, c0) ^ nk1)) + w.be32((aesFinCol(sb, c2, c3, c0, c1) ^ nk2)) + w.be32((aesFinCol(sb, c3, c0, c1, c2) ^ nk3)));
    } else {
      return aesRounds(sb, al_wrap((r + 1n)), (aesMixCol(sb, c0, c1, c2, c3) ^ nk0), (aesMixCol(sb, c1, c2, c3, c0) ^ nk1), (aesMixCol(sb, c2, c3, c0, c1) ^ nk2), (aesMixCol(sb, c3, c0, c1, c2) ^ nk3), nk0, nk1, nk2, nk3);
    }
  }

  /** Encrypt one 16-byte block under a 16-byte key using FIPS 197 AES-128-ECB. */
  export function aes128EcbBlock(key: string, block: string): string {
    if (((!(al_len(key) === 16n)) || (!(al_len(block) === 16n)))) {
      throw new Error("acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
    } else {
      const sb = aesSbox();
      const k0 = w.rd32(key, 0n);
      const k1 = w.rd32(key, 4n);
      const k2 = w.rd32(key, 8n);
      const k3 = w.rd32(key, 12n);
      return aesRounds(sb, 1n, (w.rd32(block, 0n) ^ k0), (w.rd32(block, 4n) ^ k1), (w.rd32(block, 8n) ^ k2), (w.rd32(block, 12n) ^ k3), k0, k1, k2, k3);
    }
  }

  /** RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes). */
  export function aes128HpMask(hp: string, sample: string): string {
    return al_sub((aes128EcbBlock(hp, sample)), 0n, 5n);
  }

  /** Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20. */
  export function quicHpMask(hp: string, sample: string): string {
    if ((al_len(hp) === 16n)) {
      return aes128HpMask(hp, sample);
    } else {
      return w.hpMask(hp, sample);
    }
  }

  /** Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
  export function quicAeadEncrypt(key: string, nonce: string, aad: string, pt: string): string {
    if ((al_len(key) === 16n)) {
      return tls.aes128GcmEncrypt(key, nonce, aad, pt);
    } else {
      return tls.aeadEncrypt(key, nonce, aad, pt);
    }
  }

  /** Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305. */
  export function quicAeadDecrypt(key: string, nonce: string, aad: string, ct: string): string | null {
    if ((al_len(key) === 16n)) {
      return tls.aes128GcmDecrypt(key, nonce, aad, ct);
    } else {
      return tls.aeadDecrypt(key, nonce, aad, ct);
    }
  }

  /** Encrypt payload under hdr and apply RFC 9001 header protection. */
  // local
  function protectRaw(hdr: string, pnoff: bigint, pnlen: bigint, pn: bigint, payload: string, key: string, iv: string, hp: string, long: boolean): string {
    const ct = quicAeadEncrypt(key, w.pnNonce(iv, pn), hdr, payload);
    const soff = al_wrap((4n - pnlen));
    const mask = quicHpMask(hp, al_sub(ct, soff, al_wrap((soff + 16n))));
    const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
    const pnm = w.xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    return (w.b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
  }

  /** Build a protected 1-RTT short header packet. */
  export function protectShortRaw(dcid: string, pn: bigint, largestAcked: bigint, payload: string, key: string, iv: string, hp: string): string {
    const pnlen = w.pnEncodeLen(pn, largestAcked);
    const hdr = (w.b1((64n | al_wrap((pnlen - 1n)))) + dcid + w.pnBytes(pn, pnlen));
    return protectRaw(hdr, al_wrap((1n + al_len(dcid))), pnlen, pn, w.padMin(payload, al_wrap((4n - pnlen))), key, iv, hp, null);
  }

  /** Build a protected long header packet (ptype 0 Initial, 2 Handshake). */
  export function protectLongRaw(ptype: bigint, dcid: string, scid: string, token: string, pn: bigint, largestAcked: bigint, payload: string, key: string, iv: string, hp: string): string {
    const pnlen = w.pnEncodeLen(pn, largestAcked);
    const pl = w.padMin(payload, al_wrap((4n - pnlen)));
    const h0 = (w.b1((192n | (al_wrap((ptype << 4n)) | al_wrap((pnlen - 1n))))) + w.be32(1n) + w.b1(al_len(dcid)) + dcid + w.b1(al_len(scid)) + scid + ((ptype === 0n) ? (w.vlq(al_len(token)) + token) : ""));
    const lenv = w.vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16n)))));
    const hdr = (h0 + lenv + w.pnBytes(pn, pnlen));
    return protectRaw(hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, key, iv, hp, true);
  }

  /**
   * Remove header protection and authenticate pkt without rejecting reserved header bits (for
   * RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
   */
  export function unprotectRawAny(pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint): [bigint, [string, bigint]] | null {
    if ((((!(al_len(key) === 16n)) && (!(al_len(key) === 32n))) ||
      (al_wrap((pnoff + 20n)) > end) ||
      (end > al_len(pkt)))) {
      return null;
    } else {
      const mask = quicHpMask(hp, al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
      const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
      const pnlen = al_wrap(((b0 & 3n) + 1n));
      const pnraw = w.xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
      const pn = w.pnDecode(largest, w.beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
      if (((!al_truthy(long)) && ((b0 & 4n) === 4n))) {
        return null;
      } else {
        const hdr = (w.b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
        const pt = quicAeadDecrypt(key, w.pnNonce(iv, pn), hdr, al_sub(pkt, al_wrap((pnoff + pnlen)), end));
        if ((pt === null)) {
          return null;
        } else {
          return cons(pn, cons(pt, b0));
        }
      }
    }
  }

  /** Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt. */
  export function unprotectRaw(pkt: string, pnoff: bigint, end: bigint, long: boolean, key: string, iv: string, hp: string, largest: bigint): [bigint, [string, bigint]] | null {
    const r = unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest);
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
  function derLen(n: bigint): string {
    if ((n < 128n)) {
      return bytesByte(n);
    } else if ((n < 256n)) {
      return (bytesByte(129n) + bytesByte(n));
    } else {
      return (bytesByte(130n) + u16be(n));
    }
  }

  /** Wrap DER content bytes with tag and DER length. */
  // local
  function derWrap(tag: bigint, body: string): string {
    return (bytesByte(tag) + derLen(al_len(body)) + body);
  }

  /** Wrap DER SEQUENCE (tag 0x30). */
  // local
  function derSeq(body: string): string {
    return derWrap(48n, body);
  }

  /** Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits. */
  // local
  function derBits(body: string): string {
    return derWrap(3n, (bytesByte(0n) + body));
  }

  /** Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate. */
  export function quicEd25519Cert(seed: string, pub: string): string {
    const edOid = w.hexc("06032b6570");
    const sigAlg = derSeq(edOid);
    const ver = derWrap(160n, derWrap(2n, bytesByte(2n)));
    const ser = derWrap(2n, bytesByte(1n));
    const cnOid = w.hexc("550403");
    const name = derSeq(derWrap(49n, derSeq((derWrap(6n, cnOid) + derWrap(12n, "localhost")))));
    const val = derSeq((derWrap(23n, "240101000000Z") + derWrap(23n, "340101000000Z")));
    const spki = derSeq((sigAlg + derBits(pub)));
    const tbs = derSeq((ver + ser + sigAlg + name + val + name + spki));
    const sig = tls.ed25519Sign(seed, tbs);
    return derSeq((tbs + sigAlg + derBits(sig)));
  }

  /** Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert). */
  export interface TlsChParsed {
    readonly sessionId: string;
    readonly cipher: bigint;
    readonly peerPub: string;
    readonly alpn: string;
    readonly tp: string;
    readonly err: bigint;
  }

  /**
   * Build a standard RFC 8446 TLS 1.3 ClientHello carrying ALPN and quic_transport_parameters (0x0039).
   * cipher-pref 0 offers AES-128-GCM then ChaCha20-Poly1305; 0x1301 or 0x1303 offers only that suite.
   */
  export function tlsBuildCh(random: string, pub: string, alpn: string, tp: string, cipherPref: bigint): string {
    const suites = ((cipherPref === cipherAes128Gcm()) ? u16be(cipherAes128Gcm()) : ((cipherPref === cipherChacha20Poly1305()) ? u16be(cipherChacha20Poly1305()) : (u16be(cipherAes128Gcm()) + u16be(cipherChacha20Poly1305()))));
    const eVer = tlsExt(43n, (bytesByte(2n) + u16be(772n)));
    const eGrp = tlsExt(10n, vec16(u16be(29n)));
    const eSig = tlsExt(13n, vec16(u16be(2055n)));
    const eKs = tlsExt(51n, vec16((u16be(29n) + vec16(pub))));
    const eAlpn = tlsExt(16n, vec16(w.alpnBytes(alpn)));
    const eTp = tlsExt(57n, tp);
    const body = (u16be(771n) + random + bytesByte(0n) + vec16(suites) + bytesByte(1n) + bytesByte(0n) + vec16((eVer + eGrp + eSig + eKs + eAlpn + eTp)));
    return w.hsWrap(1n, body);
  }

  /** Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list. */
  // local
  function pickCipher(s: string, p: bigint, end: bigint, pref: bigint, hasAes: boolean, hasCc: boolean): bigint {
    if ((p >= end)) {
      if ((pref === cipherAes128Gcm())) {
        if (al_truthy(hasAes)) {
          return cipherAes128Gcm();
        } else {
          return 0n;
        }
      } else if ((pref === cipherChacha20Poly1305())) {
        if (al_truthy(hasCc)) {
          return cipherChacha20Poly1305();
        } else {
          return 0n;
        }
      } else if (al_truthy(hasCc)) {
        return cipherChacha20Poly1305();
      } else if (al_truthy(hasAes)) {
        return cipherAes128Gcm();
      } else {
        return 0n;
      }
    } else {
      const cs = rd16(s, p);
      return pickCipher(s, al_wrap((p + 2n)), end, pref, (al_truthy(hasAes) ? hasAes : al_bool((cs === cipherAes128Gcm()))), (al_truthy(hasCc) ? hasCc : al_bool((cs === cipherChacha20Poly1305()))));
    }
  }

  /** Check whether a 2-byte big-endian list in s[p..end) contains want. */
  // local
  function hasU16(s: string, p: bigint, end: bigint, want: bigint): boolean {
    if ((al_wrap((p + 2n)) > end)) {
      return null;
    } else if ((rd16(s, p) === want)) {
      return true;
    } else {
      return hasU16(s, al_wrap((p + 2n)), end, want);
    }
  }

  /** Scan client key_share entries for X25519 (group 0x001d, 32-byte key), returning the key or "". */
  // local
  function findX25519Share(s: string, p: bigint, end: bigint): string {
    if ((al_wrap((p + 4n)) > end)) {
      return "";
    } else {
      const grp = rd16(s, p);
      const kl = rd16(s, al_wrap((p + 2n)));
      const nxt = al_wrap((al_wrap((p + 4n)) + kl));
      if ((nxt > end)) {
        return "";
      } else if (((grp === 29n) && (kl === 32n))) {
        return al_sub(s, al_wrap((p + 4n)), nxt);
      } else {
        return findX25519Share(s, nxt, end);
      }
    }
  }

  /** Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "". */
  // local
  function findAlpn(s: string, p: bigint, end: bigint, want: string): string {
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
        return findAlpn(s, nxt, end, want);
      }
    }
  }

  /**
   * Walk ClientHello extensions extracting supported_versions, X25519 key_share, ALPN, sig_algs and QUIC TP.
   * Rejects duplicate extension types (RFC 8446 Section 4.2), > 64 extensions (DoS cap), and missing Ed25519 sig_alg.
   */
  // local
  function scanChExts(s: string, p: bigint, end: bigint, wantAlpn: string, seen: ReadonlyMap<bigint, boolean>, cnt: bigint, v13: boolean, pub: string, alpn: string, tp: string, gotTp: boolean): readonly string[] {
    if ((p >= end)) {
      return [(al_truthy(v13) ? "1" : "0"), pub, alpn, tp, (al_truthy(gotTp) ? "1" : "0")];
    } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
      return ["E", "", "", "", "0"];
    } else {
      const et = rd16(s, p);
      const el = rd16(s, al_wrap((p + 2n)));
      const b0 = al_wrap((p + 4n));
      const nxt = al_wrap((b0 + el));
      if ((nxt > end)) {
        return ["E", "", "", "", "0"];
      } else if (seen.has(et)) {
        return ["I", "", "", "", "0"];
      } else if ((et === 43n)) {
        const ok = (
          (el >= 3n)
            ? ((al_wrap((1n + al_at(s, b0))) === el) ? hasU16(s, al_wrap((b0 + 1n)), nxt, 772n) : null)
            : null
        );
        return scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), (al_truthy(v13) ? v13 : ok), pub, alpn, tp, gotTp);
      } else if ((et === 13n)) {
        if (((el < 4n) || (!((el & 1n) === 0n)) || (!(al_wrap((2n + rd16(s, b0))) === el)))) {
          return ["E", "", "", "", "0"];
        } else if ((!(al_truthy(hasU16(s, al_wrap((b0 + 2n)), nxt, 2055n))))) {
          return ["S", "", "", "", "0"];
        } else {
          return scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, alpn, tp, gotTp);
        }
      } else if ((et === 51n)) {
        const k = (
          ((el >= 2n) && (al_wrap((2n + rd16(s, b0))) === el))
            ? findX25519Share(s, al_wrap((b0 + 2n)), nxt)
            : ""
        );
        return scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, ((al_len(k) === 32n) ? k : pub), alpn, tp, gotTp);
      } else if ((et === 16n)) {
        const a = (
          ((el >= 2n) && (al_wrap((2n + rd16(s, b0))) === el))
            ? findAlpn(s, al_wrap((b0 + 2n)), nxt, wantAlpn)
            : ""
        );
        return scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, ((al_len(a) > 0n) ? a : alpn), tp, gotTp);
      } else if ((et === 57n)) {
        return scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, alpn, al_sub(s, b0, nxt), true);
      } else {
        return scanChExts(s, nxt, end, wantAlpn, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub, alpn, tp, gotTp);
      }
    }
  }

  /** Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code. */
  export function tlsParseCh(body: string, wantAlpn: string, cipherPref: bigint): TlsChParsed {
    const n = al_len(body);
    if (((n < 39n) || (!(rd16(body, 0n) === 771n)))) {
      return makeTlschparsed("", 0n, "", "", "", 306n);
    } else {
      const sidl = al_at(body, 34n);
      const p1 = al_wrap((35n + sidl));
      if (((sidl > 32n) || (al_wrap((p1 + 2n)) > n))) {
        return makeTlschparsed("", 0n, "", "", "", 306n);
      } else {
        const sid = al_sub(body, 35n, p1);
        const csl = rd16(body, p1);
        const p2 = al_wrap((al_wrap((p1 + 2n)) + csl));
        if (((csl < 2n) || (!((csl & 1n) === 0n)) || (al_wrap((p2 + 1n)) > n))) {
          return makeTlschparsed("", 0n, "", "", "", 306n);
        } else {
          const cipher = pickCipher(body, al_wrap((p1 + 2n)), p2, cipherPref, null, null);
          const cml = al_at(body, p2);
          const p3 = al_wrap((al_wrap((p2 + 1n)) + cml));
          if (((!(cml === 1n)) || (al_wrap((p3 + 2n)) > n) || (!(al_at(body, al_wrap((p2 + 1n))) === 0n)))) {
            return makeTlschparsed("", 0n, "", "", "", 306n);
          } else {
            const extl = rd16(body, p3);
            const e0 = al_wrap((p3 + 2n));
            if ((!(al_wrap((e0 + extl)) === n))) {
              return makeTlschparsed("", 0n, "", "", "", 306n);
            } else {
              const ex = scanChExts(body, e0, n, wantAlpn, new Map(), 0n, null, "", "", "", null);
              const v13 = nth(0n, ex);
              const pub = nth(1n, ex);
              const alpn = nth(2n, ex);
              const tp = nth(3n, ex);
              const gotTp = al_equal(nth(4n, ex), "1");
              if (al_equal(v13, "E")) {
                return makeTlschparsed("", 0n, "", "", "", 306n);
              } else if (al_equal(v13, "I")) {
                return makeTlschparsed("", 0n, "", "", "", 303n);
              } else if (al_equal(v13, "S")) {
                return makeTlschparsed("", 0n, "", "", "", 296n);
              } else if ((!(al_equal(v13, "1")))) {
                return makeTlschparsed("", 0n, "", "", "", 326n);
              } else if ((cipher === 0n)) {
                return makeTlschparsed("", 0n, "", "", "", 296n);
              } else if ((!(al_len(pub) === 32n))) {
                return makeTlschparsed("", 0n, "", "", "", 296n);
              } else if ((!(al_equal(alpn, wantAlpn)))) {
                return makeTlschparsed("", 0n, "", "", "", 376n);
              } else if ((!al_truthy(gotTp))) {
                return makeTlschparsed("", 0n, "", "", "", 365n);
              } else {
                return makeTlschparsed(sid, cipher, pub, alpn, tp, 0n);
              }
            }
          }
        }
      }
    }
  }

  /** Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and X25519 key_share. */
  export function tlsBuildSh(random: string, sessionId: string, cipher: bigint, pub: string): string {
    const eVer = tlsExt(43n, u16be(772n));
    const eKs = tlsExt(51n, (u16be(29n) + vec16(pub)));
    const body = (u16be(771n) + random + bytesByte(al_len(sessionId)) + sessionId + u16be(cipher) + bytesByte(0n) + vec16((eVer + eKs)));
    return w.hsWrap(2n, body);
  }

  /** Walk ServerHello extensions extracting supported_versions (0x0304) and X25519 key_share; rejects duplicates and > 64 extensions. */
  // local
  function scanShExts(s: string, p: bigint, end: bigint, seen: ReadonlyMap<bigint, boolean>, cnt: bigint, v13: boolean, pub: string): string | null {
    if ((p >= end)) {
      if ((al_truthy(v13) && (al_len(pub) === 32n))) {
        return pub;
      } else {
        return null;
      }
    } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
      return null;
    } else {
      const et = rd16(s, p);
      const el = rd16(s, al_wrap((p + 2n)));
      const b0 = al_wrap((p + 4n));
      const nxt = al_wrap((b0 + el));
      if (((nxt > end) || seen.has(et))) {
        return null;
      } else if ((et === 43n)) {
        if (((el === 2n) && (rd16(s, b0) === 772n))) {
          return scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), true, pub);
        } else {
          return null;
        }
      } else if ((et === 51n)) {
        if (((el === 36n) && (rd16(s, b0) === 29n) && (rd16(s, al_wrap((b0 + 2n))) === 32n))) {
          return scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, al_sub(s, al_wrap((b0 + 4n)), nxt));
        } else {
          return null;
        }
      } else {
        return scanShExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), v13, pub);
      }
    }
  }

  /** RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")). */
  // local
  function hrrRandom(): string {
    return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c");
  }

  /**
   * Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-x25519-pub), or nil.
   * Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
   */
  export function tlsParseSh(body: string, cipherPref: bigint): [bigint, string] | null {
    const n = al_len(body);
    if (((n < 40n) || (!(rd16(body, 0n) === 771n)) || al_equal(al_sub(body, 2n, 34n), hrrRandom()))) {
      return null;
    } else {
      const sidl = al_at(body, 34n);
      const p1 = al_wrap((35n + sidl));
      if (((!(sidl === 0n)) || (al_wrap((p1 + 5n)) > n))) {
        return null;
      } else {
        const cs = rd16(body, p1);
        const comp = al_at(body, al_wrap((p1 + 2n)));
        const extl = rd16(body, al_wrap((p1 + 3n)));
        const e0 = al_wrap((p1 + 5n));
        const csOk = (
          (al_bool((cs === cipherAes128Gcm())) || al_bool((cs === cipherChacha20Poly1305()))) &&
          (al_bool((cipherPref === 0n)) || al_bool((cs === cipherPref)))
        );
        if (((!al_truthy(csOk)) || (!(comp === 0n)) || (!(al_wrap((e0 + extl)) === n)))) {
          return null;
        } else {
          const pub = scanShExts(body, e0, n, new Map(), 0n, null, "");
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
  export function tlsBuildEe(alpn: string, tp: string): string {
    const exts = (tlsExt(16n, vec16(w.alpnBytes(alpn))) + tlsExt(57n, tp));
    return w.hsWrap(8n, vec16(exts));
  }

  /** Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions. */
  // local
  function scanEeExts(s: string, p: bigint, end: bigint, seen: ReadonlyMap<bigint, boolean>, cnt: bigint, alpn: string, tp: string, gotTp: boolean): [string, string] | null {
    if ((p >= end)) {
      if (al_truthy(gotTp)) {
        return cons(alpn, tp);
      } else {
        return null;
      }
    } else if (((al_wrap((p + 4n)) > end) || (cnt >= 64n))) {
      return null;
    } else {
      const et = rd16(s, p);
      const el = rd16(s, al_wrap((p + 2n)));
      const b0 = al_wrap((p + 4n));
      const nxt = al_wrap((b0 + el));
      if (((nxt > end) || seen.has(et))) {
        return null;
      } else if ((et === 16n)) {
        if (((el < 4n) || (!(al_wrap((2n + rd16(s, b0))) === el)))) {
          return null;
        } else {
          const al = al_at(s, al_wrap((b0 + 2n)));
          if ((!(al_wrap((al_wrap((b0 + 3n)) + al)) === nxt))) {
            return null;
          } else {
            return scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), al_sub(s, al_wrap((b0 + 3n)), nxt), tp, gotTp);
          }
        }
      } else if ((et === 57n)) {
        return scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, al_sub(s, b0, nxt), true);
      } else {
        return scanEeExts(s, nxt, end, mapPut(seen, et, true), al_wrap((cnt + 1n)), alpn, tp, gotTp);
      }
    }
  }

  /** Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil. */
  export function tlsParseEe(body: string): [string, string] | null {
    const n = al_len(body);
    if ((n < 2n)) {
      return null;
    } else {
      const extl = rd16(body, 0n);
      if ((!(al_wrap((2n + extl)) === n))) {
        return null;
      } else {
        return scanEeExts(body, 2n, n, new Map(), 0n, "", "", null);
      }
    }
  }

  /** Build a standard RFC 8446 Certificate message containing one X.509 DER certificate. */
  export function tlsBuildCert(certDer: string): string {
    const entry = (vec24(certDer) + u16be(0n));
    return w.hsWrap(11n, (bytesByte(0n) + vec24(entry)));
  }

  /** Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation. */
  // local
  function walkCertEntries(body: string, p: bigint, end: bigint): boolean {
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
        const extl = rd16(body, c1);
        const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
        if ((nxt > end)) {
          return null;
        } else {
          return walkCertEntries(body, nxt, end);
        }
      }
    }
  }

  /** Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil. */
  export function tlsParseCert(body: string): string | null {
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
            const extl = rd16(body, c1);
            const nxt = al_wrap((al_wrap((c1 + 2n)) + extl));
            if (((nxt > n) || (!(al_truthy(walkCertEntries(body, nxt, n)))))) {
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
  export function tlsBuildCv(sig: string): string {
    return w.hsWrap(15n, (u16be(2055n) + vec16(sig)));
  }

  /** Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil. */
  export function tlsParseCv(body: string): [bigint, string] | null {
    const n = al_len(body);
    if ((n < 4n)) {
      return null;
    } else {
      const alg = rd16(body, 0n);
      const sl = rd16(body, 2n);
      if ((!(al_wrap((4n + sl)) === n))) {
        return null;
      } else {
        return cons(alg, al_sub(body, 4n, n));
      }
    }
  }

}

