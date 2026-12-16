# [Alien pure view (python) | 119 fns, 3 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_quic_crypto

# export: cipher-aes-128-gcm, cipher-aes-256-gcm, cipher-chacha20-poly1305, group-x25519, group-x25519-mlkem768, kex-pq-flag, kex-pq-only-flag, kex-classic-flag, aes128-ecb-block, aes256-ecb-block, aes128-hp-mask, aes256-hp-mask, quic-hp-mask, quic-hp-mask-for, quic-aead-encrypt, quic-aead-decrypt, quic-aead-seal, quic-aead-open, quic-key-len, quic-packet-keys, quic-ku-secret, quic-next-app-secret, quic-aead-conf-limit, quic-aead-integ-limit, quic-hkdf-label, quic-suite-for-key, quic-secret-len-ok, quic-transcript-hash, unprotect-raw-any-for, qslotkeys, make-qslotkeys, qslotkeys-cipher, qslotkeys-sec-slot, qslotkeys-key-slot, qslotkeys-iv, qslotkeys-hp-slot, quic-slot-keys-from-secret, quic-slot-ku-next!, quic-slot-aead-seal, quic-slot-aead-open, quic-slot-aes128-hp, quic-slot-aes256-hp, quic-slot-aes128-hp-into, quic-slot-aes256-hp-into, quic-slot-aes128-hp-mask5, quic-slot-keys-wipe!, unmaskedshort, make-unmaskedshort, unmaskedshort-pn, unmaskedshort-hdr, unmaskedshort-ct-off, unmaskedshort-b0, unmask-short-cipher, open-short-unmasked, unmask-short-slot-cipher, open-short-slot-unmasked, protect-short-slot-cipher, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, protect-short-cipher, protect-long-cipher, unprotect-cipher, quic-hybrid-client-share, quic-srv-kex, quic-cli-kex, quic-build-ch, quic-ed25519-cert, quic-mldsa-cert, quic-mldsa-id-blob, quic-id-mldsa-level, quic-server-cert, quic-server-scheme, quic-server-cv, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv, sig-ed25519, sig-mldsa-for-key, tls-parse-cert-key, tls-build-cv-scheme, tls-ch-sig-offered, quic-cv-verify

import acr_tls as tls

import acr_tls_crypto as tc

import acr_tls_asn1 as asn1

import acr_tls_pqc as tpq

import acr_quic_wire as w

import result as res

import crypto_mlkem as kem

import crypto_aes_ct as aesct

import x509_pqc as pqc

# RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
def acr_quic_crypto__cipher_aes_128_gcm() -> int:
    return 4865

# RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets).
def acr_quic_crypto__cipher_aes_256_gcm() -> int:
    return 4866

# RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
def acr_quic_crypto__cipher_chacha20_poly1305() -> int:
    return 4867

# TLS 1.3 NamedGroup x25519 (0x001d).
def acr_quic_crypto__group_x25519() -> int:
    return 29

# TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519.
def acr_quic_crypto__group_x25519_mlkem768() -> int:
    return 4588

# Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares.
def acr_quic_crypto__kex_pq_flag() -> int:
    return 65536

# Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768.
def acr_quic_crypto__kex_pq_only_flag() -> int:
    return 262144

# Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares).
def acr_quic_crypto__kex_classic_flag() -> int:
    return 131072

# Cipher suite part of a combined cipher/key-exchange preference (0 = any).
# local
def acr_quic_crypto__pref_cipher(pref: int) -> int:
    return (pref & 65535)

# True when the preference is restricted to X25519.
# local
def acr_quic_crypto__pref_classic(pref: int) -> bool:
    return al_bool(al_num_eq((pref & 131072), 131072))

# True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit).
# local
def acr_quic_crypto__pref_pq_only(pref: int) -> bool:
    return (
        al_bool((not al_truthy(acr_quic_crypto__pref_classic(pref)))) and
        al_bool(al_num_eq((pref & 262144), 262144))
    )

# True when a client with this preference offers an X25519MLKEM768 key share.
# local
def acr_quic_crypto__pref_offer_pq(pref: int) -> bool:
    return (
        al_or(acr_quic_crypto__pref_pq_only(pref), lambda: al_bool(al_num_eq((pref & 65536), 65536)))
        if (not al_truthy(acr_quic_crypto__pref_classic(pref)))
        else None
    )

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

# AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
# fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
def acr_quic_crypto__aes128_ecb_block(key: str, block: str) -> str:
    if ((not al_num_eq(al_len(key), 16)) or (not al_num_eq(al_len(block), 16))):
        raise RuntimeError("acr_quic_crypto: AES-128-ECB requires 16-byte key and block")
    else:
        return bytes_aes128_ecb_block(key, block)

# AES-256 single block on the constant-time bitsliced crypto_aes_ct (no table lookups, no secret
# branches); other key or block lengths are fatal.
def acr_quic_crypto__aes256_ecb_block(key: str, block: str) -> str:
    if ((not al_num_eq(al_len(key), 32)) or (not al_num_eq(al_len(block), 16))):
        raise RuntimeError("acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block")
    else:
        return aesct.aes256_ct_block(key, block)

# RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
def acr_quic_crypto__aes128_hp_mask(hp: str, sample: str) -> str:
    return al_sub((acr_quic_crypto__aes128_ecb_block(hp, sample)), 0, 5)

# RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes).
def acr_quic_crypto__aes256_hp_mask(hp: str, sample: str) -> str:
    return al_sub((acr_quic_crypto__aes256_ecb_block(hp, sample)), 0, 5)

# Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
# anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
# local
def acr_quic_crypto__cipher_for_key(key: str) -> int:
    if al_num_eq(al_len(key), 16):
        return acr_quic_crypto__cipher_aes_128_gcm()
    else:
        return acr_quic_crypto__cipher_chacha20_poly1305()

# Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20.
def acr_quic_crypto__quic_key_len(cipher: int) -> int:
    if al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()):
        return 16
    else:
        return 32

# Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
# ChaCha20 block; an unknown suite is fatal.
def acr_quic_crypto__quic_hp_mask_for(cipher: int, hp: str, sample: str) -> str:
    if al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()):
        return acr_quic_crypto__aes128_hp_mask(hp, sample)
    elif al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()):
        return acr_quic_crypto__aes256_hp_mask(hp, sample)
    elif al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()):
        return w.hp_mask(hp, sample)
    else:
        raise RuntimeError("acr_quic_crypto: unsupported header protection suite")

# AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
# nonce lengths and unknown suites are fatal.
def acr_quic_crypto__quic_aead_seal(cipher: int, key: str, nonce: str, aad: str, pt: str) -> str:
    if al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()):
        return tls.aes128_gcm_encrypt(key, nonce, aad, pt)
    elif al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()):
        return tls.aead_encrypt(key, nonce, aad, pt)
    elif (al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()) and
        al_num_eq(al_len(key), 32) and
        al_num_eq(al_len(nonce), 12)):
        return bytes_aes256_gcm_seal(key, nonce, aad, pt)
    else:
        raise RuntimeError("acr_quic_crypto: unsupported AEAD suite or bad key/nonce length")

# AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
# unknown suite (the full tag is checked before any plaintext is released).
def acr_quic_crypto__quic_aead_open(cipher: int, key: str, nonce: str, aad: str, ct: str) -> str | None:
    if al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()):
        return tls.aes128_gcm_decrypt(key, nonce, aad, ct)
    elif al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()):
        return tls.aead_decrypt(key, nonce, aad, ct)
    elif (al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()) and
        al_num_eq(al_len(key), 32) and
        al_num_eq(al_len(nonce), 12) and
        (al_len(ct) >= 16)):
        return bytes_aes256_gcm_open(key, nonce, aad, ct)
    else:
        return None

# Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
def acr_quic_crypto__quic_hp_mask(hp: str, sample: str) -> str:
    return acr_quic_crypto__quic_hp_mask_for(acr_quic_crypto__cipher_for_key(hp), hp, sample)

# Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
def acr_quic_crypto__quic_aead_encrypt(key: str, nonce: str, aad: str, pt: str) -> str:
    return acr_quic_crypto__quic_aead_seal(acr_quic_crypto__cipher_for_key(key), key, nonce, aad, pt)

# Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
def acr_quic_crypto__quic_aead_decrypt(key: str, nonce: str, aad: str, ct: str) -> str | None:
    return acr_quic_crypto__quic_aead_open(acr_quic_crypto__cipher_for_key(key), key, nonce, aad, ct)

# HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
# TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
def acr_quic_crypto__quic_hkdf_label(secret: str, label: str, n: int) -> str:
    return tc.hkdf_expand_label_h((48 if al_num_eq(al_len(secret), 48) else 32), secret, label, "", n)

# True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384).
def acr_quic_crypto__quic_secret_len_ok(secret: str) -> bool:
    return (al_bool(al_num_eq(al_len(secret), 32)) or al_bool(al_num_eq(al_len(secret), 48)))

# TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256).
def acr_quic_crypto__quic_transcript_hash(cipher: int, msgs: str) -> str:
    return tc.tls_th(cipher, msgs)

# Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed).
@dataclass(frozen=True)
class AcrQuicCrypto__QSlotKeys:
    cipher: int
    sec_slot: int
    key_slot: int
    iv: str
    hp_slot: int

# RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12.
# local
def acr_quic_crypto__quic_slot_hkdf_info(out_len: int, label: str) -> str:
    full = ("tls13 " + label)
    return (bytes_byte(((out_len >> 8) & 255)) + bytes_byte((out_len & 255)) + bytes_byte(al_len(full)) + full + bytes_byte(0))

# SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite.
# local
def acr_quic_crypto__quic_slot_alg(cipher: int) -> int:
    if al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()):
        return 1
    elif al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()):
        return 2
    else:
        return 3

# Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots.
def acr_quic_crypto__quic_slot_keys_from_secret(cipher: int, secret: str) -> AcrQuicCrypto__QSlotKeys:
    halg = (2 if al_num_eq(al_len(secret), 48) else 1)
    kl = acr_quic_crypto__quic_key_len(cipher)
    ss = secret_slot_from_bytes(secret)
    ks = secret_slot_hkdf_expand(halg, ss, acr_quic_crypto__quic_slot_hkdf_info(kl, "quic key"), kl)
    iv = secret_slot_hkdf_iv12(halg, ss, acr_quic_crypto__quic_slot_hkdf_info(12, "quic iv"))
    hs = secret_slot_hkdf_expand(halg, ss, acr_quic_crypto__quic_slot_hkdf_info(kl, "quic hp"), kl)
    return acr_quic_crypto__make_qslotkeys(cipher, ss, ks, iv, hs)

# RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot.
def acr_quic_crypto__quic_slot_ku_next_bang(sk: AcrQuicCrypto__QSlotKeys) -> AcrQuicCrypto__QSlotKeys:
    cipher = acr_quic_crypto__qslotkeys_cipher(sk)
    old_ss = acr_quic_crypto__qslotkeys_sec_slot(sk)
    old_ks = acr_quic_crypto__qslotkeys_key_slot(sk)
    hl = (48 if al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()) else 32)
    halg = (2 if al_num_eq(hl, 48) else 1)
    kl = acr_quic_crypto__quic_key_len(cipher)
    nss = secret_slot_hkdf_expand(halg, old_ss, acr_quic_crypto__quic_slot_hkdf_info(hl, "quic ku"), hl)
    nks = secret_slot_hkdf_expand(halg, nss, acr_quic_crypto__quic_slot_hkdf_info(kl, "quic key"), kl)
    niv = secret_slot_hkdf_iv12(halg, nss, acr_quic_crypto__quic_slot_hkdf_info(12, "quic iv"))
    _w1 = (secret_slot_wipe_bang(old_ks) if (old_ks > 0) else None)
    _w2 = (secret_slot_wipe_bang(old_ss) if (old_ss > 0) else None)
    return acr_quic_crypto__make_qslotkeys(cipher, nss, nks, niv, acr_quic_crypto__qslotkeys_hp_slot(sk))

# Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy).
def acr_quic_crypto__quic_slot_aead_seal(sk: AcrQuicCrypto__QSlotKeys, nonce: str, aad: str, pt: str) -> str:
    return secret_slot_aead_seal(
        acr_quic_crypto__quic_slot_alg(acr_quic_crypto__qslotkeys_cipher(sk)),
        acr_quic_crypto__qslotkeys_key_slot(sk),
        nonce,
        aad,
        pt
    )

# Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure.
def acr_quic_crypto__quic_slot_aead_open(sk: AcrQuicCrypto__QSlotKeys, nonce: str, aad: str, ct: str) -> str | None:
    return secret_slot_aead_open(
        acr_quic_crypto__quic_slot_alg(acr_quic_crypto__qslotkeys_cipher(sk)),
        acr_quic_crypto__qslotkeys_key_slot(sk),
        nonce,
        aad,
        ct
    )

# Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
def acr_quic_crypto__quic_slot_aes128_hp(sk: AcrQuicCrypto__QSlotKeys, sample: str) -> str:
    return al_sub((secret_slot_aes128_ecb(acr_quic_crypto__qslotkeys_hp_slot(sk), sample)), 0, 5)

# Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
def acr_quic_crypto__quic_slot_aes256_hp(sk: AcrQuicCrypto__QSlotKeys, sample: str) -> str:
    return al_sub((secret_slot_aes256_ecb(acr_quic_crypto__qslotkeys_hp_slot(sk), sample)), 0, 5)

# Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot.
def acr_quic_crypto__quic_slot_aes128_hp_mask5(sk: AcrQuicCrypto__QSlotKeys, pkt: str, off: int) -> int:
    return secret_slot_aes128_hp_mask5(acr_quic_crypto__qslotkeys_hp_slot(sk), pkt, off)

# Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`.
# !unique: dst: !u8-vec, -> !u8-vec
def acr_quic_crypto__quic_slot_aes128_hp_into(sk: AcrQuicCrypto__QSlotKeys, dst: list[int], sample: list[int]) -> list[int]:
    return secret_slot_aes128_ecb_into(dst, acr_quic_crypto__qslotkeys_hp_slot(sk), sample, 5)

# Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`.
# !unique: dst: !u8-vec, -> !u8-vec
def acr_quic_crypto__quic_slot_aes256_hp_into(sk: AcrQuicCrypto__QSlotKeys, dst: list[int], sample: list[int]) -> list[int]:
    return secret_slot_aes256_ecb_into(dst, acr_quic_crypto__qslotkeys_hp_slot(sk), sample, 5)

# Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys.
def acr_quic_crypto__quic_slot_keys_wipe_bang(sk: AcrQuicCrypto__QSlotKeys) -> bool:
    _1 = (
        secret_slot_wipe_bang(acr_quic_crypto__qslotkeys_key_slot(sk))
        if (acr_quic_crypto__qslotkeys_key_slot(sk) > 0)
        else None
    )
    _2 = (
        secret_slot_wipe_bang(acr_quic_crypto__qslotkeys_sec_slot(sk))
        if (acr_quic_crypto__qslotkeys_sec_slot(sk) > 0)
        else None
    )
    _3 = (
        secret_slot_wipe_bang(acr_quic_crypto__qslotkeys_hp_slot(sk))
        if (acr_quic_crypto__qslotkeys_hp_slot(sk) > 0)
        else None
    )
    return True

# Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
# keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
def acr_quic_crypto__quic_suite_for_key(cipher: int, key: str) -> int:
    if al_num_eq(al_len(key), 16):
        return acr_quic_crypto__cipher_aes_128_gcm()
    elif al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()):
        return acr_quic_crypto__cipher_aes_256_gcm()
    else:
        return acr_quic_crypto__cipher_chacha20_poly1305()

# RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
# (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
def acr_quic_crypto__quic_packet_keys(cipher: int, secret: str) -> list[str]:
    n = acr_quic_crypto__quic_key_len(cipher)
    return [
        acr_quic_crypto__quic_hkdf_label(secret, "quic key", n),
        acr_quic_crypto__quic_hkdf_label(secret, "quic iv", 12),
        acr_quic_crypto__quic_hkdf_label(secret, "quic hp", n)
    ]

# RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
# 48-byte SHA-384); the header protection key is never updated.
def acr_quic_crypto__quic_ku_secret(secret: str) -> str:
    return acr_quic_crypto__quic_hkdf_label(secret, "quic ku", (48 if al_num_eq(al_len(secret), 48) else 32))

# Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret.
def acr_quic_crypto__quic_next_app_secret(secret: str) -> str:
    return acr_quic_crypto__quic_ku_secret(secret)

# RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20).
def acr_quic_crypto__quic_aead_conf_limit(cipher: int) -> int:
    if al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()):
        return 9007199254740991
    else:
        return 8388608

# RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20).
def acr_quic_crypto__quic_aead_integ_limit(cipher: int) -> int:
    if al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()):
        return 68719476736
    else:
        return 4503599627370496

# Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys.
@dataclass(frozen=True)
class AcrQuicCrypto__UnmaskedShort:
    pn: int
    hdr: str
    ct_off: int
    b0: int

# Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates).
def acr_quic_crypto__unmask_short_cipher(cipher: int, pkt: str, pnoff: int, end: int, hp: str, largest: int) -> AcrQuicCrypto__UnmaskedShort | None:
    klen = acr_quic_crypto__quic_key_len(cipher)
    if ((not (al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()) or
            al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()) or
            al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()))) or
        (not al_num_eq(al_len(hp), klen)) or
        (pnoff < 1) or
        (end > al_len(pkt)) or
        (end < 20) or
        (pnoff > al_wrap((end - 20))) or
        (not al_num_eq((al_at(pkt, 0) & 128), 0))):
        return None
    else:
        mask = acr_quic_crypto__quic_hp_mask_for(cipher, hp, al_sub(pkt, al_wrap((pnoff + 4)), al_wrap((pnoff + 20))))
        b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & 31))
        pnlen = al_wrap(((b0 & 3) + 1))
        pnraw = w.xor_bytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
        pn = w.pn_decode(largest, w.be_int(pnraw, 0, al_len(pnraw), 0), al_wrap((8 * pnlen)))
        hdr = (w.b1(b0) + al_sub(pkt, 1, pnoff) + pnraw)
        return acr_quic_crypto__make_unmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0)

# Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv).
def acr_quic_crypto__open_short_unmasked(cipher: int, pkt: str, u: AcrQuicCrypto__UnmaskedShort, end: int, key: str, iv: str) -> str | None:
    klen = acr_quic_crypto__quic_key_len(cipher)
    if ((not al_num_eq(al_len(key), klen)) or (not al_num_eq(al_len(iv), 12))):
        return None
    else:
        return acr_quic_crypto__quic_aead_open(cipher, key, w.pn_nonce(iv, acr_quic_crypto__unmaskedshort_pn(u)), acr_quic_crypto__unmaskedshort_hdr(u), al_sub(pkt, acr_quic_crypto__unmaskedshort_ct_off(u), end))

# Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes.
# local
def acr_quic_crypto__hp_mask_slot_or_bytes(cipher: int, hp_slot: int, hp: str, sample: str) -> str | None:
    if (al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()) and
        (hp_slot > 0) and
        al_truthy(secret_slot_live_p(hp_slot))):
        return al_sub((secret_slot_aes128_ecb(hp_slot, sample)), 0, 5)
    elif (al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()) and
        (hp_slot > 0) and
        al_truthy(secret_slot_live_p(hp_slot))):
        return al_sub((secret_slot_aes256_ecb(hp_slot, sample)), 0, 5)
    elif al_num_eq(al_len(hp), acr_quic_crypto__quic_key_len(cipher)):
        return acr_quic_crypto__quic_hp_mask_for(cipher, hp, sample)
    else:
        return None

# Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes.
def acr_quic_crypto__unmask_short_slot_cipher(cipher: int, pkt: str, pnoff: int, end: int, hp_slot: int, hp: str, largest: int) -> AcrQuicCrypto__UnmaskedShort | None:
    if ((not (al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()) or
            al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm()) or
            al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()))) or
        (pnoff < 1) or
        (end > al_len(pkt)) or
        (end < 20) or
        (pnoff > al_wrap((end - 20))) or
        (not al_num_eq((al_at(pkt, 0) & 128), 0))):
        return None
    elif (al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm()) and
        (hp_slot > 0) and
        al_truthy(secret_slot_live_p(hp_slot))):
        m5 = secret_slot_aes128_hp_mask5(hp_slot, pkt, al_wrap((pnoff + 4)))
        b0 = (al_at(pkt, 0) ^ (m5 & 31))
        pnlen = al_wrap(((b0 & 3) + 1))
        p0 = (al_at(pkt, pnoff) ^ ((m5 >> 8) & 255))
        p1 = ((al_at(pkt, al_wrap((pnoff + 1))) ^ ((m5 >> 16) & 255)) if (pnlen >= 2) else 0)
        p2 = ((al_at(pkt, al_wrap((pnoff + 2))) ^ ((m5 >> 24) & 255)) if (pnlen >= 3) else 0)
        p3 = ((al_at(pkt, al_wrap((pnoff + 3))) ^ ((m5 >> 32) & 255)) if (pnlen >= 4) else 0)
        pnraw = (w.b1(p0) if al_num_eq(pnlen, 1) else ((w.b1(p0) + w.b1(p1)) if al_num_eq(pnlen, 2) else ((w.b1(p0) + w.b1(p1) + w.b1(p2)) if al_num_eq(pnlen, 3) else (w.b1(p0) + w.b1(p1) + w.b1(p2) + w.b1(p3)))))
        pn_be = (p0 if al_num_eq(pnlen, 1) else ((al_wrap((p0 << 8)) | p1) if al_num_eq(pnlen, 2) else ((al_wrap((p0 << 16)) | (al_wrap((p1 << 8)) | p2)) if al_num_eq(pnlen, 3) else (al_wrap((p0 << 24)) | (al_wrap((p1 << 16)) | (al_wrap((p2 << 8)) | p3))))))
        pn = w.pn_decode(largest, pn_be, al_wrap((8 * pnlen)))
        hdr = (w.b1(b0) + al_sub(pkt, 1, pnoff) + pnraw)
        return acr_quic_crypto__make_unmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0)
    else:
        mask = acr_quic_crypto__hp_mask_slot_or_bytes(cipher, hp_slot, hp, al_sub(pkt, al_wrap((pnoff + 4)), al_wrap((pnoff + 20))))
        if (mask is None):
            return None
        else:
            b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & 31))
            pnlen = al_wrap(((b0 & 3) + 1))
            pnraw = w.xor_bytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
            pn = w.pn_decode(largest, w.be_int(pnraw, 0, al_len(pnraw), 0), al_wrap((8 * pnlen)))
            hdr = (w.b1(b0) + al_sub(pkt, 1, pnoff) + pnraw)
            return acr_quic_crypto__make_unmaskedshort(pn, hdr, al_wrap((pnoff + pnlen)), b0)

# Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot.
def acr_quic_crypto__open_short_slot_unmasked(cipher: int, pkt: str, u: AcrQuicCrypto__UnmaskedShort, end: int, key_slot: int, iv: str) -> str | None:
    if ((key_slot <= 0) or
        (not al_truthy(secret_slot_live_p(key_slot))) or
        (not al_num_eq(al_len(iv), 12))):
        return None
    else:
        return secret_slot_aead_open(
            acr_quic_crypto__quic_slot_alg(cipher),
            key_slot,
            w.pn_nonce(iv, acr_quic_crypto__unmaskedshort_pn(u)),
            acr_quic_crypto__unmaskedshort_hdr(u),
            al_sub(pkt, acr_quic_crypto__unmaskedshort_ct_off(u), end)
        )

# Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
# from hp-slot when > 0), with zero GC-heap AEAD key copy.
def acr_quic_crypto__protect_short_slot_cipher(cipher: int, phase: int, dcid: str, pn: int, largest_acked: int, payload: str, key_slot: int, iv: str, hp_slot: int, hp: str) -> str:
    pnlen = w.pn_encode_len(pn, largest_acked)
    hdr = (w.b1((64 | (al_wrap(((phase & 1) << 2)) | al_wrap((pnlen - 1))))) + dcid + w.pn_bytes(pn, pnlen))
    pnoff = al_wrap((1 + al_len(dcid)))
    pl = w.pad_min(payload, al_wrap((4 - pnlen)))
    ct = secret_slot_aead_seal(acr_quic_crypto__quic_slot_alg(cipher), key_slot, w.pn_nonce(iv, pn), hdr, pl)
    soff = al_wrap((4 - pnlen))
    mask = acr_quic_crypto__hp_mask_slot_or_bytes(cipher, hp_slot, hp, al_sub(ct, soff, al_wrap((soff + 16))))
    if (mask is None):
        return ""
    else:
        b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & 31))
        pnm = w.xor_bytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
        return (w.b1(b0) + al_sub(hdr, 1, pnoff) + pnm + ct)

# Encrypt payload under hdr and apply RFC 9001 header protection with an explicit suite.
# local
def acr_quic_crypto__protect_raw(cipher: int, hdr: str, pnoff: int, pnlen: int, pn: int, payload: str, key: str, iv: str, hp: str, long: bool) -> str:
    ct = acr_quic_crypto__quic_aead_seal(cipher, key, w.pn_nonce(iv, pn), hdr, payload)
    soff = al_wrap((4 - pnlen))
    mask = acr_quic_crypto__quic_hp_mask_for(cipher, hp, al_sub(ct, soff, al_wrap((soff + 16))))
    b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & (15 if al_truthy(long) else 31)))
    pnm = w.xor_bytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
    return (w.b1(b0) + al_sub(hdr, 1, pnoff) + pnm + ct)

# Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
# Key Phase bit (0 or 1).
def acr_quic_crypto__protect_short_cipher(cipher: int, phase: int, dcid: str, pn: int, largest_acked: int, payload: str, key: str, iv: str, hp: str) -> str:
    pnlen = w.pn_encode_len(pn, largest_acked)
    hdr = (w.b1((64 | (al_wrap(((phase & 1) << 2)) | al_wrap((pnlen - 1))))) + dcid + w.pn_bytes(pn, pnlen))
    return acr_quic_crypto__protect_raw(cipher, hdr, al_wrap((1 + al_len(dcid))), pnlen, pn, w.pad_min(payload, al_wrap((4 - pnlen))), key, iv, hp, None)

# Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length).
def acr_quic_crypto__protect_short_raw(dcid: str, pn: int, largest_acked: int, payload: str, key: str, iv: str, hp: str) -> str:
    return acr_quic_crypto__protect_short_cipher(acr_quic_crypto__cipher_for_key(key), 0, dcid, pn, largest_acked, payload, key, iv, hp)

# Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite.
def acr_quic_crypto__protect_long_cipher(cipher: int, ptype: int, dcid: str, scid: str, token: str, pn: int, largest_acked: int, payload: str, key: str, iv: str, hp: str) -> str:
    pnlen = w.pn_encode_len(pn, largest_acked)
    pl = w.pad_min(payload, al_wrap((4 - pnlen)))
    h0 = (w.b1((192 | (al_wrap((ptype << 4)) | al_wrap((pnlen - 1))))) + w.be32(1) + w.b1(al_len(dcid)) + dcid + w.b1(al_len(scid)) + scid + ((w.vlq(al_len(token)) + token) if al_num_eq(ptype, 0) else ""))
    lenv = w.vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16)))))
    hdr = (h0 + lenv + w.pn_bytes(pn, pnlen))
    return acr_quic_crypto__protect_raw(cipher, hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, key, iv, hp, True)

# Build a protected long header packet (suite inferred from the key length).
def acr_quic_crypto__protect_long_raw(ptype: int, dcid: str, scid: str, token: str, pn: int, largest_acked: int, payload: str, key: str, iv: str, hp: str) -> str:
    return acr_quic_crypto__protect_long_cipher(acr_quic_crypto__cipher_for_key(key), ptype, dcid, scid, token, pn, largest_acked, payload, key, iv, hp)

# True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
# matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
# local
def acr_quic_crypto__unprotect_args_ok(cipher: int, pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str) -> bool:
    klen = acr_quic_crypto__quic_key_len(cipher)
    return (
        (
            al_bool(al_num_eq(cipher, acr_quic_crypto__cipher_aes_128_gcm())) or
            (
                al_bool(al_num_eq(cipher, acr_quic_crypto__cipher_aes_256_gcm())) or
                al_bool(al_num_eq(cipher, acr_quic_crypto__cipher_chacha20_poly1305()))
            )
        ) and
        (
            al_bool(al_num_eq(al_len(key), klen)) and
            (
                al_bool(al_num_eq(al_len(hp), klen)) and
                (
                    al_bool(al_num_eq(al_len(iv), 12)) and
                    (
                        al_bool((pnoff >= 1)) and
                        (
                            al_bool((end <= al_len(pkt))) and
                            (
                                al_bool((end >= 20)) and
                                (
                                    al_bool((pnoff <= al_wrap((end - 20)))) and
                                    al_eq(long, al_bool((not al_num_eq((al_at(pkt, 0) & 128), 0))))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Remove header protection and authenticate pkt for an explicit suite as (pn . (plaintext . first-byte)), or
# nil; a short header Key Phase of 1 is accepted only when kp-ok, reserved bits are left to the caller.
# local
def acr_quic_crypto__unprotect_core(cipher: int, pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int, kp_ok: bool) -> tuple[int, tuple[str, int]] | None:
    if (not al_truthy(acr_quic_crypto__unprotect_args_ok(cipher, pkt, pnoff, end, long, key, iv, hp))):
        return None
    else:
        mask = acr_quic_crypto__quic_hp_mask_for(cipher, hp, al_sub(pkt, al_wrap((pnoff + 4)), al_wrap((pnoff + 20))))
        b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & (15 if al_truthy(long) else 31)))
        pnlen = al_wrap(((b0 & 3) + 1))
        pnraw = w.xor_bytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
        pn = w.pn_decode(largest, w.be_int(pnraw, 0, al_len(pnraw), 0), al_wrap((8 * pnlen)))
        if ((not al_truthy(long)) and (not al_truthy(kp_ok)) and al_num_eq((b0 & 4), 4)):
            return None
        else:
            hdr = (w.b1(b0) + al_sub(pkt, 1, pnoff) + pnraw)
            pt = acr_quic_crypto__quic_aead_open(cipher, key, w.pn_nonce(iv, pn), hdr, al_sub(pkt, al_wrap((pnoff + pnlen)), end))
            if (pt is None):
                return None
            else:
                return cons(pn, cons(pt, b0))

# True when the unmasked first byte has zero RFC 9001 Section 5.4.1 reserved bits (long 0x0c, short 0x18);
# strict additionally rejects a short header Key Phase of 1.
# local
def acr_quic_crypto__reserved_ok(b0: int, long: bool, strict: bool) -> bool:
    if al_truthy(long):
        return al_bool(al_num_eq((b0 & 12), 0))
    else:
        return al_bool(al_num_eq((b0 & (28 if al_truthy(strict) else 24)), 0))

# Remove header protection and authenticate pkt without rejecting reserved header bits (for
# RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
def acr_quic_crypto__unprotect_raw_any(pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int) -> tuple[int, tuple[str, int]] | None:
    if ((not al_num_eq(al_len(key), 16)) and (not al_num_eq(al_len(key), 32))):
        return None
    else:
        return acr_quic_crypto__unprotect_core(acr_quic_crypto__cipher_for_key(key), pkt, pnoff, end, long, key, iv, hp, largest, None)

# unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
# spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
def acr_quic_crypto__unprotect_raw_any_for(cipher: int, pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int) -> tuple[int, tuple[str, int]] | None:
    if ((not al_num_eq(al_len(key), 16)) and (not al_num_eq(al_len(key), 32))):
        return None
    else:
        return acr_quic_crypto__unprotect_core(acr_quic_crypto__quic_suite_for_key(cipher, key), pkt, pnoff, end, long, key, iv, hp, largest, None)

# Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
def acr_quic_crypto__unprotect_raw(pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int) -> tuple[int, tuple[str, int]] | None:
    r = acr_quic_crypto__unprotect_raw_any(pkt, pnoff, end, long, key, iv, hp, largest)
    if ((r is None) or (not al_truthy(acr_quic_crypto__reserved_ok(tail(tail(r)), long, True)))):
        return None
    else:
        return r

# Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
# Section 6) and rejects non-zero reserved bits; nil on any failure.
def acr_quic_crypto__unprotect_cipher(cipher: int, pkt: str, pnoff: int, end: int, long: bool, key: str, iv: str, hp: str, largest: int) -> tuple[int, tuple[str, int]] | None:
    r = acr_quic_crypto__unprotect_core(cipher, pkt, pnoff, end, long, key, iv, hp, largest, True)
    if ((r is None) or (not al_truthy(acr_quic_crypto__reserved_ok(tail(tail(r)), long, None)))):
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

# Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
# ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
def acr_quic_crypto__quic_mldsa_cert(level: int, xi: str) -> tuple[str, str] | None:
    __xar_m = pqc.mldsa_key_from_seed(level, xi)
    if False:
        return None
    elif False:
        __xar_m_2 = pqc.mldsa_spki_encode(level, pqc.mldsaprivkey_pk(k))
        if False:
            return None
        elif False:
            alg = pqc.mldsa_alg_id_der(level)
            name = acr_quic_crypto__der_seq(acr_quic_crypto__der_wrap(49, acr_quic_crypto__der_seq((acr_quic_crypto__der_wrap(6, w.hexc("550403")) + acr_quic_crypto__der_wrap(12, "localhost")))))
            val = acr_quic_crypto__der_seq((acr_quic_crypto__der_wrap(23, "240101000000Z") + acr_quic_crypto__der_wrap(23, "340101000000Z")))
            tbs = acr_quic_crypto__der_seq((acr_quic_crypto__der_wrap(160, acr_quic_crypto__der_wrap(2, bytes_byte(2))) + acr_quic_crypto__der_wrap(2, bytes_byte(level)) + alg + name + val + name + spki))
            __xar_m_3 = pqc.mldsa_sign_tbs(k, tbs, "")
            if False:
                return cons(acr_quic_crypto__der_seq((tbs + alg + acr_quic_crypto__der_bits(sig))), pqc.mldsaprivkey_pk(k))
            elif False:
                return None
            else:
                return None
        else:
            return None
    else:
        return None

# QuicConfig seed of an ML-DSA server identity: "mldsa:", the level byte, the 32-byte seed xi, then the DER
# certificate (a plain 32-byte seed stays an Ed25519 identity).
def acr_quic_crypto__quic_mldsa_id_blob(level: int, xi: str, cert: str) -> str:
    return ("mldsa:" + bytes_byte(level) + xi + cert)

# ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519).
def acr_quic_crypto__quic_id_mldsa_level(seed: str) -> int:
    if ((al_len(seed) < 40) or (not al_equal(al_sub(seed, 0, 6), "mldsa:"))):
        return 0
    else:
        l = al_at(seed, 6)
        if (al_num_eq(l, 44) or al_num_eq(l, 65) or al_num_eq(l, 87)):
            return l
        else:
            return 0

# Leaf certificate DER a server identity presents: the ML-DSA blob's certificate or the Ed25519 self-signed one.
def acr_quic_crypto__quic_server_cert(seed: str, pub: str) -> str:
    if (acr_quic_crypto__quic_id_mldsa_level(seed) > 0):
        return al_sub(seed, 39, al_len(seed))
    else:
        return acr_quic_crypto__quic_ed25519_cert(seed, pub)

# SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519.
def acr_quic_crypto__quic_server_scheme(seed: str, pub: str) -> int:
    if (acr_quic_crypto__quic_id_mldsa_level(seed) > 0):
        return acr_quic_crypto__sig_mldsa_for_key(pub)
    else:
        return acr_quic_crypto__sig_ed25519()

# Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
# the 32-byte rnd; "" when signing fails.
def acr_quic_crypto__quic_server_cv(seed: str, pub: str, th: str, rnd: str) -> str:
    msg = w.cv_content(th)
    scheme = acr_quic_crypto__quic_server_scheme(seed, pub)
    if al_num_eq(scheme, acr_quic_crypto__sig_ed25519()):
        return acr_quic_crypto__tls_build_cv(tls.ed25519_sign(seed, msg))
    else:
        sig = tpq.tls_mldsa_sign(tpq.tls_mldsa_scheme_kind(scheme), al_sub(seed, 7, 39), msg, rnd)
        if (sig is None):
            return ""
        else:
            return acr_quic_crypto__tls_build_cv_scheme(scheme, sig)

# Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
# peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
@dataclass(frozen=True)
class AcrQuicCrypto__TlsChParsed:
    session_id: str
    cipher: int
    peer_pub: str
    alpn: str
    tp: str
    err: int

# Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups.
# local
def acr_quic_crypto__build_ch(random: str, ks: str, groups: str, alpn: str, tp: str, cipher_pref: int) -> str:
    cp = acr_quic_crypto__pref_cipher(cipher_pref)
    suites = (acr_quic_crypto__u16be(acr_quic_crypto__cipher_aes_128_gcm()) if al_num_eq(cp, acr_quic_crypto__cipher_aes_128_gcm()) else (acr_quic_crypto__u16be(acr_quic_crypto__cipher_aes_256_gcm()) if al_num_eq(cp, acr_quic_crypto__cipher_aes_256_gcm()) else (acr_quic_crypto__u16be(acr_quic_crypto__cipher_chacha20_poly1305()) if al_num_eq(cp, acr_quic_crypto__cipher_chacha20_poly1305()) else (acr_quic_crypto__u16be(acr_quic_crypto__cipher_aes_128_gcm()) + acr_quic_crypto__u16be(acr_quic_crypto__cipher_aes_256_gcm()) + acr_quic_crypto__u16be(acr_quic_crypto__cipher_chacha20_poly1305())))))
    e_ver = acr_quic_crypto__tls_ext(43, (bytes_byte(2) + acr_quic_crypto__u16be(772)))
    e_grp = acr_quic_crypto__tls_ext(10, acr_quic_crypto__vec16(groups))
    e_sig = acr_quic_crypto__tls_ext(13, acr_quic_crypto__vec16((acr_quic_crypto__u16be(2055) + acr_quic_crypto__u16be(2308) + acr_quic_crypto__u16be(2309) + acr_quic_crypto__u16be(2310))))
    e_ks = acr_quic_crypto__tls_ext(51, acr_quic_crypto__vec16(ks))
    e_alpn = acr_quic_crypto__tls_ext(16, acr_quic_crypto__vec16(w.alpn_bytes(alpn)))
    e_tp = acr_quic_crypto__tls_ext(57, tp)
    body = (acr_quic_crypto__u16be(771) + random + bytes_byte(0) + acr_quic_crypto__vec16(suites) + bytes_byte(1) + bytes_byte(0) + acr_quic_crypto__vec16((e_ver + e_grp + e_sig + e_ks + e_alpn + e_tp)))
    return w.hs_wrap(1, body)

# Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
# offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
# ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
def acr_quic_crypto__tls_build_ch(random: str, pub: str, alpn: str, tp: str, cipher_pref: int) -> str:
    return acr_quic_crypto__build_ch(random, (acr_quic_crypto__u16be(29) + acr_quic_crypto__vec16(pub)), acr_quic_crypto__u16be(29), alpn, tp, cipher_pref)

# Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
# a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
# local
def acr_quic_crypto__pick_cipher(s: str, p: int, end: int, pref: int, has_aes: bool, has_cc: bool, has_256: bool) -> int:
    if (p >= end):
        if al_num_eq(pref, acr_quic_crypto__cipher_aes_128_gcm()):
            if al_truthy(has_aes):
                return acr_quic_crypto__cipher_aes_128_gcm()
            else:
                return 0
        elif al_num_eq(pref, acr_quic_crypto__cipher_aes_256_gcm()):
            if al_truthy(has_256):
                return acr_quic_crypto__cipher_aes_256_gcm()
            else:
                return 0
        elif al_num_eq(pref, acr_quic_crypto__cipher_chacha20_poly1305()):
            if al_truthy(has_cc):
                return acr_quic_crypto__cipher_chacha20_poly1305()
            else:
                return 0
        elif al_truthy(has_aes):
            return acr_quic_crypto__cipher_aes_128_gcm()
        elif al_truthy(has_256):
            return acr_quic_crypto__cipher_aes_256_gcm()
        elif al_truthy(has_cc):
            return acr_quic_crypto__cipher_chacha20_poly1305()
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
        ), (
            has_256
            if al_truthy(has_256)
            else al_bool(al_num_eq(cs, acr_quic_crypto__cipher_aes_256_gcm()))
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

# Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
# ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
# local
def acr_quic_crypto__find_shares(s: str, p: int, end: int, x: str, h: str) -> list[str]:
    if al_num_eq(p, end):
        return [x, h, "1"]
    elif (al_wrap((p + 4)) > end):
        return ["", "", "0"]
    else:
        grp = acr_quic_crypto__rd16(s, p)
        kl = acr_quic_crypto__rd16(s, al_wrap((p + 2)))
        nxt = al_wrap((al_wrap((p + 4)) + kl))
        if (nxt > end):
            return ["", "", "0"]
        elif al_num_eq(grp, 29):
            if ((not al_num_eq(kl, 32)) or (al_len(x) > 0)):
                return ["", "", "0"]
            else:
                return acr_quic_crypto__find_shares(s, nxt, end, al_sub(s, al_wrap((p + 4)), nxt), h)
        elif al_num_eq(grp, 4588):
            if ((not al_num_eq(kl, 1216)) or (al_len(h) > 0)):
                return ["", "", "0"]
            else:
                return acr_quic_crypto__find_shares(s, nxt, end, x, al_sub(s, al_wrap((p + 4)), nxt))
        else:
            return acr_quic_crypto__find_shares(s, nxt, end, x, h)

# True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with.
# local
def acr_quic_crypto__sig_any(s: str, p: int, end: int) -> bool:
    return al_or(
        acr_quic_crypto__has_u16(s, p, end, acr_quic_crypto__sig_ed25519()),
        lambda: al_or(
            acr_quic_crypto__has_u16(s, p, end, 2308),
            lambda: al_or(
                acr_quic_crypto__has_u16(s, p, end, 2309),
                lambda: acr_quic_crypto__has_u16(s, p, end, 2310)
            )
        )
    )

# Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share).
# local
def acr_quic_crypto__ch_err(m: str) -> list[str]:
    return [m, "", "", "", "0", "", "0"]

# Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
# QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
# Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
# neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
# local
def acr_quic_crypto__scan_ch_exts(s: str, p: int, end: int, want_alpn: str, seen: dict[int, bool], cnt: int, v13: bool, pub: str, alpn: str, tp: str, got_tp: bool, hyb: str, ghyb: bool) -> list[str]:
    if (p >= end):
        return [
            ("1" if al_truthy(v13) else "0"),
            pub,
            alpn,
            tp,
            ("1" if al_truthy(got_tp) else "0"),
            hyb,
            ("1" if al_truthy(ghyb) else "0")
        ]
    elif ((al_wrap((p + 4)) > end) or (cnt >= 64)):
        return acr_quic_crypto__ch_err("E")
    else:
        et = acr_quic_crypto__rd16(s, p)
        el = acr_quic_crypto__rd16(s, al_wrap((p + 2)))
        b0 = al_wrap((p + 4))
        nxt = al_wrap((b0 + el))
        sn = map_put(seen, et, True)
        c1 = al_wrap((cnt + 1))
        if (nxt > end):
            return acr_quic_crypto__ch_err("E")
        elif (et in seen):
            return acr_quic_crypto__ch_err("I")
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
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, (v13 if al_truthy(v13) else ok), pub, alpn, tp, got_tp, hyb, ghyb)
        elif al_num_eq(et, 13):
            if ((el < 4) or
                (not al_num_eq((el & 1), 0)) or
                (not al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))):
                return acr_quic_crypto__ch_err("E")
            elif (not al_truthy(acr_quic_crypto__sig_any(s, al_wrap((b0 + 2)), nxt))):
                return acr_quic_crypto__ch_err("S")
            else:
                return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, alpn, tp, got_tp, hyb, ghyb)
        elif al_num_eq(et, 10):
            if ((el < 4) or
                (not al_num_eq((el & 1), 0)) or
                (not al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))):
                return acr_quic_crypto__ch_err("E")
            else:
                return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, alpn, tp, got_tp, hyb, acr_quic_crypto__has_u16(s, al_wrap((b0 + 2)), nxt, 4588))
        elif al_num_eq(et, 51):
            k = (
                acr_quic_crypto__find_shares(s, al_wrap((b0 + 2)), nxt, "", "")
                if ((el >= 2) and al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))
                else ["", "", "0"]
            )
            if (not al_equal(nth(2, k), "1")):
                return acr_quic_crypto__ch_err("P")
            else:
                return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, nth(0, k), alpn, tp, got_tp, nth(1, k), ghyb)
        elif al_num_eq(et, 16):
            a = (
                acr_quic_crypto__find_alpn(s, al_wrap((b0 + 2)), nxt, want_alpn)
                if ((el >= 2) and al_num_eq(al_wrap((2 + acr_quic_crypto__rd16(s, b0))), el))
                else ""
            )
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, (a if (al_len(a) > 0) else alpn), tp, got_tp, hyb, ghyb)
        elif al_num_eq(et, 57):
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, alpn, al_sub(s, b0, nxt), True, hyb, ghyb)
        else:
            return acr_quic_crypto__scan_ch_exts(s, nxt, end, want_alpn, sn, c1, v13, pub, alpn, tp, got_tp, hyb, ghyb)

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

# Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
# (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
# local
def acr_quic_crypto__select_share(xpub: str, hyb: str, pref: int) -> str:
    if (al_num_eq(al_len(hyb), 1216) and (not al_truthy(acr_quic_crypto__pref_classic(pref)))):
        return hyb
    elif al_truthy(acr_quic_crypto__pref_pq_only(pref)):
        return ""
    else:
        return xpub

# Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP.
# local
def acr_quic_crypto__ch_from_scan(ex: list[str], sid: str, cipher: int, want_alpn: str, pref: int) -> AcrQuicCrypto__TlsChParsed:
    v13 = nth(0, ex)
    hyb = nth(5, ex)
    share = acr_quic_crypto__select_share(nth(1, ex), hyb, pref)
    alpn = nth(2, ex)
    if al_equal(v13, "E"):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 306)
    elif al_equal(v13, "I"):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 303)
    elif al_equal(v13, "P"):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 303)
    elif al_equal(v13, "S"):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 296)
    elif (not al_equal(v13, "1")):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 326)
    elif ((al_len(hyb) > 0) and (not al_equal(nth(6, ex), "1"))):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 303)
    elif al_num_eq(cipher, 0):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 296)
    elif al_num_eq(al_len(share), 0):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 296)
    elif (not al_equal(alpn, want_alpn)):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 376)
    elif (not al_equal(nth(4, ex), "1")):
        return acr_quic_crypto__make_tlschparsed("", 0, "", "", "", 365)
    else:
        return acr_quic_crypto__make_tlschparsed(sid, cipher, share, alpn, nth(3, ex), 0)

# Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
# cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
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
                cipher = acr_quic_crypto__pick_cipher(body, al_wrap((p1 + 2)), p2, acr_quic_crypto__pref_cipher(cipher_pref), None, None, None)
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
                        return acr_quic_crypto__ch_from_scan(acr_quic_crypto__scan_ch_exts(body, e0, n, want_alpn, {}, 0, None, "", "", "", None, "", None), sid, cipher, want_alpn, cipher_pref)

# Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and the selected key share: a
# 32-byte X25519 key or a 1120-byte X25519MLKEM768 share (ML-KEM-768 ciphertext || X25519 key).
def acr_quic_crypto__tls_build_sh(random: str, session_id: str, cipher: int, pub: str) -> str:
    e_ver = acr_quic_crypto__tls_ext(43, acr_quic_crypto__u16be(772))
    e_ks = acr_quic_crypto__tls_ext(51, (acr_quic_crypto__u16be((4588 if al_num_eq(al_len(pub), 1120) else 29)) + acr_quic_crypto__vec16(pub)))
    body = (acr_quic_crypto__u16be(771) + random + bytes_byte(al_len(session_id)) + session_id + acr_quic_crypto__u16be(cipher) + bytes_byte(0) + acr_quic_crypto__vec16((e_ver + e_ks)))
    return w.hs_wrap(2, body)

# True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size.
# local
def acr_quic_crypto__sh_share_ok(s: str, b0: int, el: int, pref: int) -> bool:
    grp = acr_quic_crypto__rd16(s, b0)
    kl = acr_quic_crypto__rd16(s, al_wrap((b0 + 2)))
    if (al_num_eq(el, 36) and al_num_eq(grp, 29) and al_num_eq(kl, 32)):
        return al_bool((not al_truthy(acr_quic_crypto__pref_pq_only(pref))))
    elif (al_num_eq(el, 1124) and al_num_eq(grp, 4588) and al_num_eq(kl, 1120)):
        return acr_quic_crypto__pref_offer_pq(pref)
    else:
        return None

# Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
# > 64 extensions and a group the client did not offer.
# local
def acr_quic_crypto__scan_sh_exts(s: str, p: int, end: int, seen: dict[int, bool], cnt: int, v13: bool, pub: str, pref: int) -> str | None:
    if (p >= end):
        if (al_truthy(v13) and (al_len(pub) > 0)):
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
                return acr_quic_crypto__scan_sh_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), True, pub, pref)
            else:
                return None
        elif al_num_eq(et, 51):
            if ((el >= 4) and al_truthy(acr_quic_crypto__sh_share_ok(s, b0, el, pref))):
                return acr_quic_crypto__scan_sh_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), v13, al_sub(s, al_wrap((b0 + 4)), nxt), pref)
            else:
                return None
        else:
            return acr_quic_crypto__scan_sh_exts(s, nxt, end, map_put(seen, et, True), al_wrap((cnt + 1)), v13, pub, pref)

# RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
# local
def acr_quic_crypto__hrr_random() -> str:
    return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c")

# Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
# X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
# Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
def acr_quic_crypto__tls_parse_sh(body: str, cipher_pref: int) -> tuple[int, str] | None:
    n = al_len(body)
    cp = acr_quic_crypto__pref_cipher(cipher_pref)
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
                    (
                        al_bool(al_num_eq(cs, acr_quic_crypto__cipher_aes_256_gcm())) or
                        al_bool(al_num_eq(cs, acr_quic_crypto__cipher_chacha20_poly1305()))
                    )
                ) and
                (al_bool(al_num_eq(cp, 0)) or al_bool(al_num_eq(cs, cp)))
            )
            if ((not al_truthy(cs_ok)) or (not al_num_eq(comp, 0)) or (not al_num_eq(al_wrap((e0 + extl)), n))):
                return None
            else:
                pub = acr_quic_crypto__scan_sh_exts(body, e0, n, {}, 0, None, "", cipher_pref)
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
    leaf = acr_quic_crypto__cert_leaf(body)
    if (leaf is None):
        return None
    else:
        return tls.acr_tls_cert_pubkey(leaf)

# Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil.
# local
def acr_quic_crypto__cert_leaf(body: str) -> str | None:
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
                        return al_sub(body, c0, c1)

# Leaf public key of a Certificate body as (kind . key): ('ed25519 . 32-byte key) for an Ed25519 leaf, or
# ('mldsa44 / 'mldsa65 / 'mldsa87 . FIPS 204 key) for an ML-DSA leaf parsed by lib/acr_tls_asn1.aln; nil otherwise.
def acr_quic_crypto__tls_parse_cert_key(body: str) -> tuple[str, str] | None:
    leaf = acr_quic_crypto__cert_leaf(body)
    if (leaf is None):
        return None
    else:
        ed = tls.acr_tls_cert_pubkey(leaf)
        if ((not (ed is None)) and al_num_eq(al_len(ed), 32)):
            return cons(sym("ed25519"), ed)
        else:
            cs = asn1.x509_parse_list([leaf], None)
            if ((cs is None) or (head(cs) is None)):
                return None
            else:
                pk = asn1.x509certificate_public_key(head(cs))
                kind = asn1.x509publickey_kind(pk)
                if (tpq.tls_mldsa_level(kind) > 0):
                    return cons(kind, asn1.x509publickey_key(pk))
                else:
                    return None

# Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
def acr_quic_crypto__tls_build_cv(sig: str) -> str:
    return acr_quic_crypto__tls_build_cv_scheme(acr_quic_crypto__sig_ed25519(), sig)

# Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme.
def acr_quic_crypto__tls_build_cv_scheme(scheme: int, sig: str) -> str:
    return w.hs_wrap(15, (acr_quic_crypto__u16be(scheme) + acr_quic_crypto__vec16(sig)))

# RFC 8032 Ed25519 SignatureScheme (0x0807).
def acr_quic_crypto__sig_ed25519() -> int:
    return 2055

# ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0.
def acr_quic_crypto__sig_mldsa_for_key(pk: str) -> int:
    if al_num_eq(al_len(pk), 1312):
        return 2308
    elif al_num_eq(al_len(pk), 1952):
        return 2309
    elif al_num_eq(al_len(pk), 2592):
        return 2310
    else:
        return 0

# Verify a server CertificateVerify (scheme . sig) over the content for transcript hash th against the
# certificate key pk: Ed25519 (32-byte key, 0x0807) or the pure ML-DSA level matching pk's length (empty context).
def acr_quic_crypto__quic_cv_verify(pk: str, scheme: int, sig: str, th: str) -> bool:
    msg = w.cv_content(th)
    if (al_num_eq(scheme, acr_quic_crypto__sig_ed25519()) and
        al_num_eq(al_len(pk), 32) and
        al_num_eq(al_len(sig), 64)):
        return tls.ed25519_verify(pk, msg, sig)
    elif ((scheme > 0) and al_num_eq(scheme, acr_quic_crypto__sig_mldsa_for_key(pk))):
        return tpq.tls_mldsa_verify(tpq.tls_mldsa_scheme_kind(scheme), pk, msg, sig)
    else:
        return None

# True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms.
def acr_quic_crypto__tls_ch_sig_offered(body: str, scheme: int) -> bool:
    p1 = al_wrap((35 + al_at(body, 34)))
    p2 = al_wrap((al_wrap((p1 + 2)) + acr_quic_crypto__rd16(body, p1)))
    p3 = al_wrap((al_wrap((p2 + 1)) + al_at(body, p2)))
    return acr_quic_crypto__ch_sig_scan(body, al_wrap((p3 + 2)), al_len(body), scheme)

# Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme.
# local
def acr_quic_crypto__ch_sig_scan(s: str, p: int, end: int, scheme: int) -> bool:
    if (al_wrap((p + 4)) > end):
        return None
    else:
        nxt = al_wrap((al_wrap((p + 4)) + acr_quic_crypto__rd16(s, al_wrap((p + 2)))))
        if (nxt > end):
            return None
        elif (al_num_eq(acr_quic_crypto__rd16(s, p), 13) and (al_wrap((nxt - p)) >= 6)):
            return acr_quic_crypto__has_u16(s, al_wrap((p + 6)), nxt, scheme)
        else:
            return acr_quic_crypto__ch_sig_scan(s, nxt, end, scheme)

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

# Per-connection key material from the CSPRNG-derived X25519 private scalar under a distinct label, so
# the hybrid's ML-KEM seed, encapsulation message and X25519 scalar are independent of the classic share.
# local
def acr_quic_crypto__kex_derive(priv: str, label: str, n: int) -> str:
    return tls.hkdf_expand_label(priv, label, "", n)

# True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
# constant time; crypto already rejects low-order points, this guards the combined value too).
# local
def acr_quic_crypto__hybrid_ss_ok(ss: str) -> bool:
    return (
        al_bool(al_num_eq(al_len(ss), 64)) and
        (
            al_bool((not al_truthy(w.ct_eq(al_sub(ss, 32, 64), w.zeros(32))))) and
            al_bool((not al_truthy(w.ct_eq(al_sub(ss, 0, 32), w.zeros(32)))))
        )
    )

# Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "".
def acr_quic_crypto__quic_hybrid_client_share(priv: str) -> str:
    __xar_m = kem.x25519_mlkem768_client_share(
    acr_quic_crypto__kex_derive(priv, "quic mlkem seed", 64),
    acr_quic_crypto__kex_derive(priv, "quic hybrid x25519", 32)
)
    if False:
        return s
    elif False:
        return ""
    else:
        return None

# Server key agreement on the selected client share as (server-share . shared-secret): a 32-byte X25519 key
# gives the classic share and secret, a 1216-byte hybrid share is validated (FIPS 203 Section 7.2 length and
# modulus check, non-zero X25519 output) and encapsulated into a 1120-byte share and 64-byte secret.
# Any failure returns ("" . "").
def acr_quic_crypto__quic_srv_kex(priv: str, peer: str) -> tuple[str, str]:
    if al_num_eq(al_len(peer), 32):
        ss = tls.x25519_scalarmult(priv, peer)
        if al_truthy(w.ct_eq(ss, w.zeros(32))):
            return cons("", "")
        else:
            return cons(tls.x25519_base(priv), ss)
    elif al_num_eq(al_len(peer), 1216):
        __xar_m = kem.x25519_mlkem768_server_encaps(
    peer,
    acr_quic_crypto__kex_derive(priv, "quic mlkem m", 32),
    acr_quic_crypto__kex_derive(priv, "quic hybrid x25519", 32)
)
        if False:
            if al_truthy(acr_quic_crypto__hybrid_ss_ok(kem.kemenc_ss(enc))):
                return cons(kem.kemenc_ct(enc), kem.kemenc_ss(enc))
            else:
                return cons("", "")
        elif False:
            return cons("", "")
        else:
            return None
    else:
        return cons("", "")

# Client shared secret from the ServerHello share (32-byte X25519 or 1120-byte hybrid), or "" for a
# degenerate X25519 output or a malformed share; a tampered ML-KEM ciphertext yields the FIPS 203 implicit
# rejection secret, which then fails the server Finished check.
def acr_quic_crypto__quic_cli_kex(priv: str, peer: str) -> str:
    if al_num_eq(al_len(peer), 32):
        ss = tls.x25519_scalarmult(priv, peer)
        if al_truthy(w.ct_eq(ss, w.zeros(32))):
            return ""
        else:
            return ss
    elif al_num_eq(al_len(peer), 1120):
        __xar_m = kem.x25519_mlkem768_client_decaps(
    acr_quic_crypto__kex_derive(priv, "quic mlkem seed", 64),
    acr_quic_crypto__kex_derive(priv, "quic hybrid x25519", 32),
    peer
)
        if False:
            if al_truthy(acr_quic_crypto__hybrid_ss_ok(ss)):
                return ss
            else:
                return ""
        elif False:
            return ""
        else:
            return None
    else:
        return ""

# Build the QUIC ClientHello for the X25519 scalar priv under cipher-pref: X25519 alone by default, the
# X25519MLKEM768 share followed by X25519 with kex-pq-flag, or the hybrid share alone with kex-pq-only-flag.
# The hybrid ClientHello exceeds one 1200-byte Initial and is carried in several CRYPTO frames.
def acr_quic_crypto__quic_build_ch(random: str, priv: str, alpn: str, tp: str, cipher_pref: int) -> str:
    xks = (acr_quic_crypto__u16be(29) + acr_quic_crypto__vec16(tls.x25519_base(priv)))
    hyb = (
        acr_quic_crypto__quic_hybrid_client_share(priv)
        if al_truthy(acr_quic_crypto__pref_offer_pq(cipher_pref))
        else ""
    )
    hks = (
        (acr_quic_crypto__u16be(4588) + acr_quic_crypto__vec16(hyb))
        if al_num_eq(al_len(hyb), 1216)
        else ""
    )
    if al_num_eq(al_len(hks), 0):
        return acr_quic_crypto__build_ch(random, xks, acr_quic_crypto__u16be(29), alpn, tp, cipher_pref)
    elif al_truthy(acr_quic_crypto__pref_pq_only(cipher_pref)):
        return acr_quic_crypto__build_ch(random, hks, acr_quic_crypto__u16be(4588), alpn, tp, cipher_pref)
    else:
        return acr_quic_crypto__build_ch(random, (hks + xks), (acr_quic_crypto__u16be(4588) + acr_quic_crypto__u16be(29)), alpn, tp, cipher_pref)

