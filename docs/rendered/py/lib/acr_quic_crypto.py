# [Alien pure view (python) | 50 fns, 1 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_quic_crypto

# export: cipher-aes-128-gcm, cipher-chacha20-poly1305, aes128-ecb-block, aes128-hp-mask, quic-hp-mask, quic-aead-encrypt, quic-aead-decrypt, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, quic-ed25519-cert, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv

import acr_tls as tls

import acr_quic_wire as w

# RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
def acr_quic_crypto__cipher_aes_128_gcm() -> int:
    return 4865

# RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
def acr_quic_crypto__cipher_chacha20_poly1305() -> int:
    return 4867

# Encode low 16 bits of v big-endian.
# local
def acr_quic_crypto__u16be(v: int) -> str:
    return (w.b1((v >> 8)) + w.b1(v))

# Encode low 24 bits of v big-endian.
# local
def acr_quic_crypto__u24be(v: int) -> str:
    return (w.b1((v >> 16)) + w.b1((v >> 8)) + w.b1(v))

# Read big-endian 16-bit integer at offset i.
# local
def acr_quic_crypto__rd16(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))

# Length-prefixed 16-bit TLS vector.
# local
def acr_quic_crypto__vec16(s: str) -> str:
    return (acr_quic_crypto__u16be(al_len(s)) + s)

# Length-prefixed 24-bit TLS vector.
# local
def acr_quic_crypto__vec24(s: str) -> str:
    return (acr_quic_crypto__u24be(al_len(s)) + s)

# Length-prefixed TLS extension (2-byte type, 2-byte length, body).
# local
def acr_quic_crypto__tls_ext(etype: int, body: str) -> str:
    return (acr_quic_crypto__u16be(etype) + acr_quic_crypto__vec16(body))

# Build a 16-byte string from 16 byte values using two 64-bit little-endian words (2 chunks, not 16).
# local
def acr_quic_crypto__b16(a0: int, a1: int, a2: int, a3: int, a4: int, a5: int, a6: int, a7: int, a8: int, a9: int, a10: int, a11: int, a12: int, a13: int, a14: int, a15: int) -> str:
    lo = (a0 | (al_wrap((a1 << 8)) | (al_wrap((a2 << 16)) | (al_wrap((a3 << 24)) | (al_wrap((a4 << 32)) | (al_wrap((a5 << 40)) | al_wrap((a6 << 48))))))))
    hi = (a8 | (al_wrap((a9 << 8)) | (al_wrap((a10 << 16)) | (al_wrap((a11 << 24)) | (al_wrap((a12 << 32)) | (al_wrap((a13 << 40)) | al_wrap((a14 << 48))))))))
    return (al_sub(bytes_u64(lo), 0, 7) + bytes_byte(a7) + al_sub(bytes_u64(hi), 0, 7) + bytes_byte(a15))

# FIPS 197 AES forward S-box as a 256-byte string.
# local
def acr_quic_crypto__aes_sbox() -> str:
    return bytes_concat(
        [
            acr_quic_crypto__b16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
            acr_quic_crypto__b16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
            acr_quic_crypto__b16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
            acr_quic_crypto__b16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
            acr_quic_crypto__b16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
            acr_quic_crypto__b16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
            acr_quic_crypto__b16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
            acr_quic_crypto__b16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
            acr_quic_crypto__b16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
            acr_quic_crypto__b16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
            acr_quic_crypto__b16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
            acr_quic_crypto__b16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
            acr_quic_crypto__b16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
            acr_quic_crypto__b16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
            acr_quic_crypto__b16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
            acr_quic_crypto__b16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
        ]
    )

# AES round constant for rounds 1..10.
# local
def acr_quic_crypto__aes_rcon(r: int) -> int:
    if al_num_eq(r, 1):
        return 1
    elif al_num_eq(r, 2):
        return 2
    elif al_num_eq(r, 3):
        return 4
    elif al_num_eq(r, 4):
        return 8
    elif al_num_eq(r, 5):
        return 16
    elif al_num_eq(r, 6):
        return 32
    elif al_num_eq(r, 7):
        return 64
    elif al_num_eq(r, 8):
        return 128
    elif al_num_eq(r, 9):
        return 27
    else:
        return 54

# Multiply byte b by 2 in GF(2^8) modulo x^8 + x^4 + x^3 + x + 1 (0x11b), branch-free.
# local
def acr_quic_crypto__xtime(b: int) -> int:
    return ((al_wrap((b << 1)) & 255) ^ (27 & al_wrap((0 - (b >> 7)))))

# Apply SubWord(RotWord(w)) XOR (rcon << 24) for one AES-128 key schedule step.
# local
def acr_quic_crypto__aes_key_core(sb: str, w: int, r: int) -> int:
    b0 = al_at(sb, ((w >> 16) & 255))
    b1 = al_at(sb, ((w >> 8) & 255))
    b2 = al_at(sb, (w & 255))
    b3 = al_at(sb, ((w >> 24) & 255))
    return (al_wrap(((b0 ^ acr_quic_crypto__aes_rcon(r)) << 24)) | (al_wrap((b1 << 16)) | (al_wrap((b2 << 8)) | b3)))

# SubBytes + ShiftRows + MixColumns for one 32-bit state column (rounds 1..9).
# local
def acr_quic_crypto__aes_mix_col(sb: str, x0: int, x1: int, x2: int, x3: int) -> int:
    a0 = al_at(sb, ((x0 >> 24) & 255))
    a1 = al_at(sb, ((x1 >> 16) & 255))
    a2 = al_at(sb, ((x2 >> 8) & 255))
    a3 = al_at(sb, (x3 & 255))
    t0 = ((a0 ^ a1) ^ (a2 ^ a3))
    b0 = (a0 ^ (t0 ^ acr_quic_crypto__xtime((a0 ^ a1))))
    b1 = (a1 ^ (t0 ^ acr_quic_crypto__xtime((a1 ^ a2))))
    b2 = (a2 ^ (t0 ^ acr_quic_crypto__xtime((a2 ^ a3))))
    b3 = (a3 ^ (t0 ^ acr_quic_crypto__xtime((a3 ^ a0))))
    return (al_wrap((b0 << 24)) | (al_wrap((b1 << 16)) | (al_wrap((b2 << 8)) | b3)))

# SubBytes + ShiftRows without MixColumns for one 32-bit column (final round 10).
# local
def acr_quic_crypto__aes_fin_col(sb: str, x0: int, x1: int, x2: int, x3: int) -> int:
    a0 = al_at(sb, ((x0 >> 24) & 255))
    a1 = al_at(sb, ((x1 >> 16) & 255))
    a2 = al_at(sb, ((x2 >> 8) & 255))
    a3 = al_at(sb, (x3 & 255))
    return (al_wrap((a0 << 24)) | (al_wrap((a1 << 16)) | (al_wrap((a2 << 8)) | a3)))

# Tail-recursive 10-round AES-128 block encryption in register-sized 32-bit column words.
# local
def acr_quic_crypto__aes_rounds(sb: str, r: int, c0: int, c1: int, c2: int, c3: int, k0: int, k1: int, k2: int, k3: int) -> str:
    nk0 = (k0 ^ acr_quic_crypto__aes_key_core(sb, k3, r))
    nk1 = (k1 ^ nk0)
    nk2 = (k2 ^ nk1)
    nk3 = (k3 ^ nk2)
    if al_num_eq(r, 10):
        return (w.be32((acr_quic_crypto__aes_fin_col(sb, c0, c1, c2, c3) ^ nk0)) + w.be32((acr_quic_crypto__aes_fin_col(sb, c1, c2, c3, c0) ^ nk1)) + w.be32((acr_quic_crypto__aes_fin_col(sb, c2, c3, c0, c1) ^ nk2)) + w.be32((acr_quic_crypto__aes_fin_col(sb, c3, c0, c1, c2) ^ nk3)))
    else:
        return acr_quic_crypto__aes_rounds(sb, al_wrap((r + 1)), (acr_quic_crypto__aes_mix_col(sb, c0, c1, c2, c3) ^ nk0), (acr_quic_crypto__aes_mix_col(sb, c1, c2, c3, c0) ^ nk1), (acr_quic_crypto__aes_mix_col(sb, c2, c3, c0, c1) ^ nk2), (acr_quic_crypto__aes_mix_col(sb, c3, c0, c1, c2) ^ nk3), nk0, nk1, nk2, nk3)

# Encrypt one 16-byte block under a 16-byte key using FIPS 197 AES-128-ECB.
def acr_quic_crypto__aes128_ecb_block(key: str, block: str) -> str:
    if ((not al_num_eq(al_len(key), 16)) or (not al_num_eq(al_len(block), 16))):
        raise RuntimeError("acr_quic_crypto: AES-128-ECB requires 16-byte key and block")
    else:
        sb = acr_quic_crypto__aes_sbox()
        k0 = w.rd32(key, 0)
        k1 = w.rd32(key, 4)
        k2 = w.rd32(key, 8)
        k3 = w.rd32(key, 12)
        return acr_quic_crypto__aes_rounds(sb, 1, (w.rd32(block, 0) ^ k0), (w.rd32(block, 4) ^ k1), (w.rd32(block, 8) ^ k2), (w.rd32(block, 12) ^ k3), k0, k1, k2, k3)

# RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
def acr_quic_crypto__aes128_hp_mask(hp: str, sample: str) -> str:
    return al_sub((acr_quic_crypto__aes128_ecb_block(hp, sample)), 0, 5)

# Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
def acr_quic_crypto__quic_hp_mask(hp: str, sample: str) -> str:
    if al_num_eq(al_len(hp), 16):
        return acr_quic_crypto__aes128_hp_mask(hp, sample)
    else:
        return w.hp_mask(hp, sample)

# Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
def acr_quic_crypto__quic_aead_encrypt(key: str, nonce: str, aad: str, pt: str) -> str:
    if al_num_eq(al_len(key), 16):
        return tls.aes128_gcm_encrypt(key, nonce, aad, pt)
    else:
        return tls.aead_encrypt(key, nonce, aad, pt)

# Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
def acr_quic_crypto__quic_aead_decrypt(key: str, nonce: str, aad: str, ct: str) -> str | None:
    if al_num_eq(al_len(key), 16):
        return tls.aes128_gcm_decrypt(key, nonce, aad, ct)
    else:
        return tls.aead_decrypt(key, nonce, aad, ct)

# Encrypt payload under hdr and apply RFC 9001 header protection.
# local
def acr_quic_crypto__protect_raw(hdr: str, pnoff: int, pnlen: int, pn: int, payload: str, key: str, iv: str, hp: str, long: bool) -> str:
    ct = acr_quic_crypto__quic_aead_encrypt(key, w.pn_nonce(iv, pn), hdr, payload)
    soff = al_wrap((4 - pnlen))
    mask = acr_quic_crypto__quic_hp_mask(hp, al_sub(ct, soff, al_wrap((soff + 16))))
    b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & (15 if al_truthy(long) else 31)))
    pnm = w.xor_bytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
    return (w.b1(b0) + al_sub(hdr, 1, pnoff) + pnm + ct)

# Build a protected 1-RTT short header packet.
def acr_quic_crypto__protect_short_raw(dcid: str, pn: int, largest_acked: int, payload: str, key: str, iv: str, hp: str) -> str:
    pnlen = w.pn_encode_len(pn, largest_acked)
    hdr = (w.b1((64 | al_wrap((pnlen - 1)))) + dcid + w.pn_bytes(pn, pnlen))
    return acr_quic_crypto__protect_raw(hdr, al_wrap((1 + al_len(dcid))), pnlen, pn, w.pad_min(payload, al_wrap((4 - pnlen))), key, iv, hp, None)

# Build a protected long header packet (ptype 0 Initial, 2 Handshake).
def acr_quic_crypto__protect_long_raw(ptype: int, dcid: str, scid: str, token: str, pn: int, largest_acked: int, payload: str, key: str, iv: str, hp: str) -> str:
    pnlen = w.pn_encode_len(pn, largest_acked)
    pl = w.pad_min(payload, al_wrap((4 - pnlen)))
    h0 = (w.b1((192 | (al_wrap((ptype << 4)) | al_wrap((pnlen - 1))))) + w.be32(1) + w.b1(al_len(dcid)) + dcid + w.b1(al_len(scid)) + scid + ((w.vlq(al_len(token)) + token) if al_num_eq(ptype, 0) else ""))
    lenv = w.vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16)))))
    hdr = (h0 + lenv + w.pn_bytes(pn, pnlen))
    return acr_quic_crypto__protect_raw(hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, key, iv, hp, True)

# Remove header protection and authenticate pkt without rejecting reserved header bits (for
# RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
def acr_quic_crypto__unprotect_raw_any(pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int) -> tuple[int, tuple[str, int]] | None:
    if (((not al_num_eq(al_len(key), 16)) and (not al_num_eq(al_len(key), 32))) or
        (al_wrap((pnoff + 20)) > end) or
        (end > al_len(pkt))):
        return None
    else:
        mask = acr_quic_crypto__quic_hp_mask(hp, al_sub(pkt, al_wrap((pnoff + 4)), al_wrap((pnoff + 20))))
        b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & (15 if al_truthy(long) else 31)))
        pnlen = al_wrap(((b0 & 3) + 1))
        pnraw = w.xor_bytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
        pn = w.pn_decode(largest, w.be_int(pnraw, 0, al_len(pnraw), 0), al_wrap((8 * pnlen)))
        if ((not al_truthy(long)) and al_num_eq((b0 & 4), 4)):
            return None
        else:
            hdr = (w.b1(b0) + al_sub(pkt, 1, pnoff) + pnraw)
            pt = acr_quic_crypto__quic_aead_decrypt(key, w.pn_nonce(iv, pn), hdr, al_sub(pkt, al_wrap((pnoff + pnlen)), end))
            if (pt is None):
                return None
            else:
                return cons(pn, cons(pt, b0))

# Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
def acr_quic_crypto__unprotect_raw(pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int) -> tuple[int, tuple[str, int]] | None:
    r = acr_quic_crypto__unprotect_raw_any(pkt, pnoff, end, long, key, iv, hp, largest)
    if (r is None):
        return None
    else:
        b0 = tail(tail(r))
        if (not al_num_eq((b0 & 128), 0)):
            if (not al_num_eq((b0 & 12), 0)):
                return None
            else:
                return r
        elif (not al_num_eq((b0 & 28), 0)):
            return None
        else:
            return r

# Encode a DER length field (short form < 128, 1-byte or 2-byte long form).
# local
def acr_quic_crypto__der_len(n: int) -> str:
    if (n < 128):
        return bytes_byte(n)
    elif (n < 256):
        return (bytes_byte(129) + bytes_byte(n))
    else:
        return (bytes_byte(130) + acr_quic_crypto__u16be(n))

# Wrap DER content bytes with tag and DER length.
# local
def acr_quic_crypto__der_wrap(tag: int, body: str) -> str:
    return (bytes_byte(tag) + acr_quic_crypto__der_len(al_len(body)) + body)

# Wrap DER SEQUENCE (tag 0x30).
# local
def acr_quic_crypto__der_seq(body: str) -> str:
    return acr_quic_crypto__der_wrap(48, body)

# Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits.
# local
def acr_quic_crypto__der_bits(body: str) -> str:
    return acr_quic_crypto__der_wrap(3, (bytes_byte(0) + body))

# Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate.
def acr_quic_crypto__quic_ed25519_cert(seed: str, pub: str) -> str:
    ed_oid = w.hexc("06032b6570")
    sig_alg = acr_quic_crypto__der_seq(ed_oid)
    ver = acr_quic_crypto__der_wrap(160, acr_quic_crypto__der_wrap(2, bytes_byte(2)))
    ser = acr_quic_crypto__der_wrap(2, bytes_byte(1))
    cn_oid = w.hexc("550403")
    name = acr_quic_crypto__der_seq(acr_quic_crypto__der_wrap(49, acr_quic_crypto__der_seq((acr_quic_crypto__der_wrap(6, cn_oid) + acr_quic_crypto__der_wrap(12, "localhost")))))
    val = acr_quic_crypto__der_seq((acr_quic_crypto__der_wrap(23, "240101000000Z") + acr_quic_crypto__der_wrap(23, "340101000000Z")))
    spki = acr_quic_crypto__der_seq((sig_alg + acr_quic_crypto__der_bits(pub)))
    tbs = acr_quic_crypto__der_seq((ver + ser + sig_alg + name + val + name + spki))
    sig = tls.ed25519_sign(seed, tbs)
    return acr_quic_crypto__der_seq((tbs + sig_alg + acr_quic_crypto__der_bits(sig)))

# Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
@dataclass(frozen=True)
class AcrQuicCrypto__TlsChParsed:
    session_id: str
    cipher: int
    peer_pub: str
    alpn: str
    tp: str
    err: int

# Build a standard RFC 8446 TLS 1.3 ClientHello carrying ALPN and quic_transport_parameters (0x0039).
# cipher-pref 0 offers AES-128-GCM then ChaCha20-Poly1305; 0x1301 or 0x1303 offers only that suite.
def acr_quic_crypto__tls_build_ch(random: str, pub: str, alpn: str, tp: str, cipher_pref: int) -> str:
    suites = (acr_quic_crypto__u16be(acr_quic_crypto__cipher_aes_128_gcm()) if al_num_eq(cipher_pref, acr_quic_crypto__cipher_aes_128_gcm()) else (acr_quic_crypto__u16be(acr_quic_crypto__cipher_chacha20_poly1305()) if al_num_eq(cipher_pref, acr_quic_crypto__cipher_chacha20_poly1305()) else (acr_quic_crypto__u16be(acr_quic_crypto__cipher_aes_128_gcm()) + acr_quic_crypto__u16be(acr_quic_crypto__cipher_chacha20_poly1305()))))
    e_ver = acr_quic_crypto__tls_ext(43, (bytes_byte(2) + acr_quic_crypto__u16be(772)))
    e_grp = acr_quic_crypto__tls_ext(10, acr_quic_crypto__vec16(acr_quic_crypto__u16be(29)))
    e_sig = acr_quic_crypto__tls_ext(13, acr_quic_crypto__vec16(acr_quic_crypto__u16be(2055)))
    e_ks = acr_quic_crypto__tls_ext(51, acr_quic_crypto__vec16((acr_quic_crypto__u16be(29) + acr_quic_crypto__vec16(pub))))
    e_alpn = acr_quic_crypto__tls_ext(16, acr_quic_crypto__vec16(w.alpn_bytes(alpn)))
    e_tp = acr_quic_crypto__tls_ext(57, tp)
    body = (acr_quic_crypto__u16be(771) + random + bytes_byte(0) + acr_quic_crypto__vec16(suites) + bytes_byte(1) + bytes_byte(0) + acr_quic_crypto__vec16((e_ver + e_grp + e_sig + e_ks + e_alpn + e_tp)))
    return w.hs_wrap(1, body)

# Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list.
# local
def acr_quic_crypto__pick_cipher(s: str, p: int, end: int, pref: int, has_aes: bool, has_cc: bool) -> int:
    if (p >= end):
        if al_num_eq(pref, acr_quic_crypto__cipher_aes_128_gcm()):
            if al_truthy(has_aes):
                return acr_quic_crypto__cipher_aes_128_gcm()
            else:
                return 0
        elif al_num_eq(pref, acr_quic_crypto__cipher_chacha20_poly1305()):
            if al_truthy(has_cc):
                return acr_quic_crypto__cipher_chacha20_poly1305()
            else:
                return 0
        elif al_truthy(has_cc):
            return acr_quic_crypto__cipher_chacha20_poly1305()
        elif al_truthy(has_aes):
            return acr_quic_crypto__cipher_aes_128_gcm()
        else:
            return 0
    else:
        cs = acr_quic_crypto__rd16(s, p)
        return acr_quic_crypto__pick_cipher(s, al_wrap((p + 2)), end, pref, (
            has_aes
            if al_truthy(has_aes)
            else al_bool(al_num_eq(cs, acr_quic_crypto__cipher_aes_128_gcm()))
        ), (
            has_cc
            if al_truthy(has_cc)
            else al_bool(al_num_eq(cs, acr_quic_crypto__cipher_chacha20_poly1305()))
        ))

# Check whether a 2-byte big-endian list in s[p..end) contains want.
# local
def acr_quic_crypto__has_u16(s: str, p: int, end: int, want: int) -> bool:
    if (al_wrap((p + 2)) > end):
        return None
    elif al_num_eq(acr_quic_crypto__rd16(s, p), want):
        return True
    else:
        return acr_quic_crypto__has_u16(s, al_wrap((p + 2)), end, want)

# Scan client key_share entries for X25519 (group 0x001d, 32-byte key), returning the key or "".
# local
def acr_quic_crypto__find_x25519_share(s: str, p: int, end: int) -> str:
    if (al_wrap((p + 4)) > end):
        return ""
    else:
        grp = acr_quic_crypto__rd16(s, p)
        kl = acr_quic_crypto__rd16(s, al_wrap((p + 2)))
        nxt = al_wrap((al_wrap((p + 4)) + kl))
        if (nxt > end):
            return ""
        elif (al_num_eq(grp, 29) and al_num_eq(kl, 32)):
            return al_sub(s, al_wrap((p + 4)), nxt)
        else:
            return acr_quic_crypto__find_x25519_share(s, nxt, end)

# Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "".
# local
def acr_quic_crypto__find_alpn(s: str, p: int, end: int, want: str) -> str:
    if (p >= end):
        return ""
    else:
        n = al_at(s, p)
        nxt = al_wrap((al_wrap((p + 1)) + n))
        if (al_num_eq(n, 0) or (nxt > end)):
            return ""
        elif al_equal(al_sub(s, al_wrap((p + 1)), nxt), want):
            return want
        else:
            return acr_quic_crypto__find_alpn(s, nxt, end, want)

# Walk ClientHello extensions extracting supported_versions, X25519 key_share, ALPN, sig_algs and QUIC TP.
# Rejects duplicate extension types (RFC 8446 Section 4.2), > 64 extensions (DoS cap), and missing Ed25519 sig_alg.
# local
def acr_quic_crypto__scan_ch_exts(s: str, p: int, end: int, want_alpn: str, seen: dict[int, bool], cnt: int, v13: bool, pub: str, alpn: str, tp: str, got_tp: bool) -> list[str]:
    if (p >= end):
        return [("1" if al_truthy(v13) else "0"), pub, alpn, tp, ("1" if al_truthy(got_tp) else "0")]
    elif ((al_wrap((p + 4)) > end) or (cnt >= 64)):
        return ["E", "", "", "", "0"]
    else:
        et = acr_quic_crypto__rd16(s, p)
        el = acr_quic_crypto__rd16(s, al_wrap((p + 2)))
        b0 = al_wrap((p + 4))
        nxt = al_wrap((b0 + el))
        if (nxt > end):
            return ["E", "", "", "", "0"]
        elif (et in seen):
            return ["I", "", "", "", "0"]
        elif al_num_eq(et, 43):
            ok = (
                (
                    acr_quic_crypto__has_u16(s, al_wrap((b0 + 1)), nxt, 772)
                    if al_num_eq(al_wrap((1 + al_at(s, b0))), el)
                    else None
                )
                if (el >= 3)
                else None
            )
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, True), al_wrap((cnt + 1)), (v13 if al_truthy(v13) else ok), pub, alpn, tp, got_tp)
        elif al_num_eq(et, 13):
            if ((el < 4) or
                (not al_num_eq((el & 1), 0)) or
                (not al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))):
                return ["E", "", "", "", "0"]
            elif (not al_truthy(acr_quic_crypto__has_u16(s, al_wrap((b0 + 2)), nxt, 2055))):
                return ["S", "", "", "", "0"]
            else:
                return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, True), al_wrap((cnt + 1)), v13, pub, alpn, tp, got_tp)
        elif al_num_eq(et, 51):
            k = (
                acr_quic_crypto__find_x25519_share(s, al_wrap((b0 + 2)), nxt)
                if ((el >= 2) and al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))
                else ""
            )
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, True), al_wrap((cnt + 1)), v13, (k if al_num_eq(al_len(k), 32) else pub), alpn, tp, got_tp)
        elif al_num_eq(et, 16):
            a = (
                acr_quic_crypto__find_alpn(s, al_wrap((b0 + 2)), nxt, want_alpn)
                if ((el >= 2) and al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))
                else ""
            )
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, True), al_wrap((cnt + 1)), v13, pub, (a if (al_len(a) > 0) else alpn), tp, got_tp)
        elif al_num_eq(et, 57):
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, True), al_wrap((cnt + 1)), v13, pub, alpn, al_sub(s, b0, nxt), True)
        else:
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, map_put(seen, et, True), al_wrap((cnt + 1)), v13, pub, alpn, tp, got_tp)

# Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
def acr_quic_crypto__tls_parse_ch(body: str, want_alpn: str, cipher_pref: int) -> AcrQuicCrypto__TlsChParsed:
    n = al_len(body)
    if ((n < 39) or (not al_num_eq(acr_quic_crypto__rd16(body, 0), 771))):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
    else:
        sidl = al_at(body, 34)
        p1 = al_wrap((35 + sidl))
        if ((sidl > 32) or (al_wrap((p1 + 2)) > n)):
            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
        else:
            sid = al_sub(body, 35, p1)
            csl = acr_quic_crypto__rd16(body, p1)
            p2 = al_wrap((al_wrap((p1 + 2)) + csl))
            if ((csl < 2) or (not al_num_eq((csl & 1), 0)) or (al_wrap((p2 + 1)) > n)):
                return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
            else:
                cipher = acr_quic_crypto__pick_cipher(body, al_wrap((p1 + 2)), p2, cipher_pref, None, None)
                cml = al_at(body, p2)
                p3 = al_wrap((al_wrap((p2 + 1)) + cml))
                if ((not al_num_eq(cml, 1)) or
                    (al_wrap((p3 + 2)) > n) or
                    (not al_num_eq(al_at(body, al_wrap((p2 + 1))), 0))):
                    return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
                else:
                    extl = acr_quic_crypto__rd16(body, p3)
                    e0 = al_wrap((p3 + 2))
                    if (not al_num_eq(al_wrap((e0 + extl)), n)):
                        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
                    else:
                        ex = acr_quic_crypto__scan_ch_exts(body, e0, n, want_alpn, {}, 0, None, "", "", "", None)
                        v13 = nth(0, ex)
                        pub = nth(1, ex)
                        alpn = nth(2, ex)
                        tp = nth(3, ex)
                        got_tp = al_equal(nth(4, ex), "1")
                        if al_equal(v13, "E"):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
                        elif al_equal(v13, "I"):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 303)
                        elif al_equal(v13, "S"):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 296)
                        elif (not al_equal(v13, "1")):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 326)
                        elif al_num_eq(cipher, 0):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 296)
                        elif (not al_num_eq(al_len(pub), 32)):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 296)
                        elif (not al_equal(alpn, want_alpn)):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 376)
                        elif (not al_truthy(got_tp)):
                            return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 365)
                        else:
                            return acr_quic_crypto__make_tlschparsed(sid, cipher, pub, alpn, tp, 0)

# Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and X25519 key_share.
def acr_quic_crypto__tls_build_sh(random: str, session_id: str, cipher: int, pub: str) -> str:
    e_ver = acr_quic_crypto__tls_ext(43, acr_quic_crypto__u16be(772))
    e_ks = acr_quic_crypto__tls_ext(51, (acr_quic_crypto__u16be(29) + acr_quic_crypto__vec16(pub)))
    body = (acr_quic_crypto__u16be(771) + random + bytes_byte(al_len(session_id)) + session_id + acr_quic_crypto__u16be(cipher) + bytes_byte(0) + acr_quic_crypto__vec16((e_ver + e_ks)))
    return w.hs_wrap(2, body)

# Walk ServerHello extensions extracting supported_versions (0x0304) and X25519 key_share; rejects duplicates and > 64 extensions.
# local
def acr_quic_crypto__scan_sh_exts(s: str, p: int, end: int, seen: dict[int, bool], cnt: int, v13: bool, pub: str) -> str | None:
    if (p >= end):
        if (al_truthy(v13) and al_num_eq(al_len(pub), 32)):
            return pub
        else:
            return None
    elif ((al_wrap((p + 4)) > end) or (cnt >= 64)):
        return None
    else:
        et = acr_quic_crypto__rd16(s, p)
        el = acr_quic_crypto__rd16(s, al_wrap((p + 2)))
        b0 = al_wrap((p + 4))
        nxt = al_wrap((b0 + el))
        if ((nxt > end) or (et in seen)):
            return None
        elif al_num_eq(et, 43):
            if (al_num_eq(el, 2) and al_num_eq(acr_quic_crypto__rd16(s, b0), 772)):
                return acr_quic_crypto__scan_sh_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), True, pub)
            else:
                return None
        elif al_num_eq(et, 51):
            if (al_num_eq(el, 36) and
                al_num_eq(acr_quic_crypto__rd16(s, b0), 29) and
                al_num_eq(acr_quic_crypto__rd16(s, al_wrap((b0 + 2))), 32)):
                return acr_quic_crypto__scan_sh_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), v13, al_sub(s, al_wrap((b0 + 4)), nxt))
            else:
                return None
        else:
            return acr_quic_crypto__scan_sh_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), v13, pub)

# RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
# local
def acr_quic_crypto__hrr_random() -> str:
    return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c")

# Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-x25519-pub), or nil.
# Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
def acr_quic_crypto__tls_parse_sh(body: str, cipher_pref: int) -> tuple[int, str] | None:
    n = al_len(body)
    if ((n < 40) or
        (not al_num_eq(acr_quic_crypto__rd16(body, 0), 771)) or
        al_equal(al_sub(body, 2, 34), acr_quic_crypto__hrr_random())):
        return None
    else:
        sidl = al_at(body, 34)
        p1 = al_wrap((35 + sidl))
        if ((not al_num_eq(sidl, 0)) or (al_wrap((p1 + 5)) > n)):
            return None
        else:
            cs = acr_quic_crypto__rd16(body, p1)
            comp = al_at(body, al_wrap((p1 + 2)))
            extl = acr_quic_crypto__rd16(body, al_wrap((p1 + 3)))
            e0 = al_wrap((p1 + 5))
            cs_ok = (
                (
                    al_bool(al_num_eq(cs, acr_quic_crypto__cipher_aes_128_gcm())) or
                    al_bool(al_num_eq(cs, acr_quic_crypto__cipher_chacha20_poly1305()))
                ) and
                (al_bool(al_num_eq(cipher_pref, 0)) or al_bool(al_num_eq(cs, cipher_pref)))
            )
            if ((not al_truthy(cs_ok)) or (not al_num_eq(comp, 0)) or (not al_num_eq(al_wrap((e0 + extl)), n))):
                return None
            else:
                pub = acr_quic_crypto__scan_sh_exts(body, e0, n, {}, 0, None, "")
                if (pub is None):
                    return None
                else:
                    return cons(cs, pub)

# Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039).
def acr_quic_crypto__tls_build_ee(alpn: str, tp: str) -> str:
    exts = (acr_quic_crypto__tls_ext(16, acr_quic_crypto__vec16(w.alpn_bytes(alpn))) + acr_quic_crypto__tls_ext(57, tp))
    return w.hs_wrap(8, acr_quic_crypto__vec16(exts))

# Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions.
# local
def acr_quic_crypto__scan_ee_exts(s: str, p: int, end: int, seen: dict[int, bool], cnt: int, alpn: str, tp: str, got_tp: bool) -> tuple[str, str] | None:
    if (p >= end):
        if al_truthy(got_tp):
            return cons(alpn, tp)
        else:
            return None
    elif ((al_wrap((p + 4)) > end) or (cnt >= 64)):
        return None
    else:
        et = acr_quic_crypto__rd16(s, p)
        el = acr_quic_crypto__rd16(s, al_wrap((p + 2)))
        b0 = al_wrap((p + 4))
        nxt = al_wrap((b0 + el))
        if ((nxt > end) or (et in seen)):
            return None
        elif al_num_eq(et, 16):
            if ((el < 4) or (not al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))):
                return None
            else:
                al = al_at(s, al_wrap((b0 + 2)))
                if (not al_num_eq(al_wrap((al_wrap((b0 + 3)) + al)), nxt)):
                    return None
                else:
                    return acr_quic_crypto__scan_ee_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), al_sub(s, al_wrap((b0 + 3)), nxt), tp, got_tp)
        elif al_num_eq(et, 57):
            return acr_quic_crypto__scan_ee_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), alpn, al_sub(s, b0, nxt), True)
        else:
            return acr_quic_crypto__scan_ee_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), alpn, tp, got_tp)

# Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil.
def acr_quic_crypto__tls_parse_ee(body: str) -> tuple[str, str] | None:
    n = al_len(body)
    if (n < 2):
        return None
    else:
        extl = acr_quic_crypto__rd16(body, 0)
        if (not al_num_eq(al_wrap((2 + extl)), n)):
            return None
        else:
            return acr_quic_crypto__scan_ee_exts(body, 2, n, {}, 0, "", "", None)

# Build a standard RFC 8446 Certificate message containing one X.509 DER certificate.
def acr_quic_crypto__tls_build_cert(cert_der: str) -> str:
    entry = (acr_quic_crypto__vec24(cert_der) + acr_quic_crypto__u16be(0))
    return w.hs_wrap(11, (bytes_byte(0) + acr_quic_crypto__vec24(entry)))

# Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation.
# local
def acr_quic_crypto__walk_cert_entries(body: str, p: int, end: int) -> bool:
    if al_num_eq(p, end):
        return True
    elif (al_wrap((p + 5)) > end):
        return None
    else:
        clen = w.rd24(body, p)
        c1 = al_wrap((al_wrap((p + 3)) + clen))
        if (al_num_eq(clen, 0) or (al_wrap((c1 + 2)) > end)):
            return None
        else:
            extl = acr_quic_crypto__rd16(body, c1)
            nxt = al_wrap((al_wrap((c1 + 2)) + extl))
            if (nxt > end):
                return None
            else:
                return acr_quic_crypto__walk_cert_entries(body, nxt, end)

# Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil.
def acr_quic_crypto__tls_parse_cert(body: str) -> str | None:
    n = al_len(body)
    if (n < 7):
        return None
    else:
        ctxl = al_at(body, 0)
        p1 = al_wrap((1 + ctxl))
        if ((not al_num_eq(ctxl, 0)) or (al_wrap((p1 + 6)) > n)):
            return None
        else:
            listl = w.rd24(body, p1)
            p2 = al_wrap((p1 + 3))
            if ((listl < 5) or (not al_num_eq(al_wrap((p2 + listl)), n))):
                return None
            else:
                clen = w.rd24(body, p2)
                c0 = al_wrap((p2 + 3))
                c1 = al_wrap((c0 + clen))
                if (al_num_eq(clen, 0) or (al_wrap((c1 + 2)) > n)):
                    return None
                else:
                    extl = acr_quic_crypto__rd16(body, c1)
                    nxt = al_wrap((al_wrap((c1 + 2)) + extl))
                    if ((nxt > n) or (not al_truthy(acr_quic_crypto__walk_cert_entries(body, nxt, n)))):
                        return None
                    else:
                        return tls.acr_tls_cert_pubkey(al_sub(body, c0, c1))

# Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
def acr_quic_crypto__tls_build_cv(sig: str) -> str:
    return w.hs_wrap(15, (acr_quic_crypto__u16be(2055) + acr_quic_crypto__vec16(sig)))

# Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil.
def acr_quic_crypto__tls_parse_cv(body: str) -> tuple[int, str] | None:
    n = al_len(body)
    if (n < 4):
        return None
    else:
        alg = acr_quic_crypto__rd16(body, 0)
        sl = acr_quic_crypto__rd16(body, 2)
        if (not al_num_eq(al_wrap((4 + sl)), n)):
            return None
        else:
            return cons(alg, al_sub(body, 4, n))

