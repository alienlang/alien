# [Alien pure view (python) | 178 fns, 3 structs | 74 effectful]
# effects: spawn=3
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls

# export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, aes128-gcm-slot-seal, aes128-gcm-slot-open, aes256-gcm-slot-seal, aes256-gcm-slot-open, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-write-deadline, acr-tls-write-and-close-notify, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, acr-tls-dir-slots, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

import acr_net

import acr_tls_crypto

import crypto_field25519

import crypto_scalar25519

import acr_tls_asn1

import acr_tls_msg

import acr_tls_psk

import acr_tls_pqc

# Match a host against SAN identities, falling back to CN only when SAN is absent.
def acr_tls__acr_tls_hostname_match(host: str, san_names: list[str], common_name: str, san_present: bool) -> bool:
    return x509_hostname_match(host, san_names, common_name, san_present)

# Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
def acr_tls__acr_tls_parse_pem(pem: str) -> list[str]:
    return pem_parse_certs(pem)

# Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
# !caps: (!fs-ro !try)
def acr_tls__acr_tls_load_system_ca() -> str:
    return pem_load_system_ca()

# 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
# with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
# local
# !caps: !fs-ro
def acr_tls__random32() -> str:
    r = sys_random_bytes(32)
    if al_num_eq(al_len(r), 32):
        return r
    else:
        raise RuntimeError("acr_tls: OS CSPRNG returned short output")

# Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
# 32-byte single-use acr_tls_vault seed): key share, hello random, and 64-byte ML-KEM seed only when hybrid is used.
# local
# !caps: !fs-ro
def acr_tls__tls_rand_set(eseed: str, need_kem: bool) -> tuple[str, str, str]:
    seed = (eseed if al_num_eq(al_len(eseed), 32) else acr_tls__random32())
    return [
        hkdf_expand_label_impl(seed, "alien key share", "", 32),
        hkdf_expand_label_impl(seed, "alien hello random", "", 32),
        (hkdf_expand_label_impl(seed, "alien mlkem seed", "", 64) if al_truthy(need_kem) else "")
    ]

# Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
def acr_tls__x25519_scalarmult(k: str, u: str) -> str:
    if ((not al_num_eq(al_len(k), 32)) or (not al_num_eq(al_len(u), 32))):
        raise RuntimeError("X25519 requires 32-byte inputs")
    else:
        return x25519_raw(k, u)

# X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the flat-limb
# fixed-base comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
def acr_tls__x25519_base(k: str) -> str:
    if (not al_num_eq(al_len(k), 32)):
        raise RuntimeError("X25519 requires 32-byte inputs")
    else:
        return x25519_base_raw(k)

# Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
# local
def acr_tls__chacha20_inputs_ok(key: str, ctr: int, nonce: str, n: int) -> bool:
    return (
        al_bool(al_num_eq(al_len(key), 32)) and
        (
            al_bool(al_num_eq(al_len(nonce), 12)) and
            (
                al_bool((ctr >= 0)) and
                (al_bool((ctr <= 4294967295)) and al_bool((n <= ((4294967296 - ctr) * 64))))
            )
        )
    )

# Produce one 64-byte ChaCha20 block (`bytes-chacha20-block` SIMD fast path); reject invalid inputs before dispatch.
def acr_tls__chacha20_block(key: str, counter: int, nonce: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, 64)):
        return bytes_chacha20_block(key, counter, nonce)
    else:
        raise RuntimeError("Invalid ChaCha20 key, nonce or counter")

# Encrypt/decrypt a stream without ever reusing block counter zero on overflow (`bytes-chacha20-xor` SIMD fast path).
def acr_tls__chacha20_encrypt(key: str, counter: int, nonce: str, plaintext: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, al_len(plaintext))):
        return bytes_chacha20_xor(key, counter, nonce, plaintext)
    else:
        raise RuntimeError("Invalid ChaCha20 key, nonce or counter range")

# Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
# local
def acr_tls__poly1305_finish(key: str, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    mask = 67108863
    h2_2 = al_wrap((h2 + (h1 >> 26)))
    h1_2 = (h1 & mask)
    h3_2 = al_wrap((h3 + (h2_2 >> 26)))
    h2_3 = (h2_2 & mask)
    h4_2 = al_wrap((h4 + (h3_2 >> 26)))
    h3_3 = (h3_2 & mask)
    h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26) * 5))))
    h4_3 = (h4_2 & mask)
    h1_3 = al_wrap((h1_2 + (h0_2 >> 26)))
    h0_3 = (h0_2 & mask)
    g0 = al_wrap((h0_3 + 5))
    g1 = al_wrap((h1_3 + (g0 >> 26)))
    g2 = al_wrap((h2_3 + (g1 >> 26)))
    g3 = al_wrap((h3_3 + (g2 >> 26)))
    g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26))) - 67108864))
    keep = (g4 >> 26)
    reduce = (keep ^ -1)
    h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce))
    h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce))
    h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce))
    h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce))
    h4_4 = ((h4_3 & keep) | (g4 & reduce))
    f0 = al_wrap((u32((h0_4 | al_wrap((h1_4 << 26)))) + bytes_u32_at(key, 16)))
    f1 = al_wrap((al_wrap((u32(((h1_4 >> 6) | al_wrap((h2_4 << 20)))) + bytes_u32_at(key, 20))) + (f0 >> 32)))
    f2 = al_wrap((al_wrap((u32(((h2_4 >> 12) | al_wrap((h3_4 << 14)))) + bytes_u32_at(key, 24))) + (f1 >> 32)))
    f3 = al_wrap((al_wrap((u32(((h3_4 >> 18) | al_wrap((h4_4 << 8)))) + bytes_u32_at(key, 28))) + (f2 >> 32)))
    return (bytes_u32(f0) + bytes_u32(f1) + bytes_u32(f2) + bytes_u32(f3))

# Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
# then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
# terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
# local
def acr_tls__poly1305_loop(key: str, msg: str, i: int, n: int, segs: list[tuple[str, int]], padded: bool, r0: int, r1: int, r2: int, r3: int, r4: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    remaining = al_wrap((n - i))
    if (remaining > 0):
        mask = 67108863
        full = (padded if al_truthy(padded) else al_bool((remaining >= 16)))
        block = (msg if (remaining >= 16) else ((al_sub(msg, i, n) + zero_bytes(16)) if al_truthy(padded) else (al_sub(msg, i, n) + bytes_u64(1) + bytes_u64(0))))
        off = (i if (remaining >= 16) else 0)
        hibit = (16777216 if al_truthy(full) else 0)
        h0_2 = al_wrap((h0 + (bytes_u32_at(block, off) & mask)))
        h1_2 = al_wrap((h1 + ((bytes_u32_at(block, al_wrap((off + 3))) >> 2) & mask)))
        h2_2 = al_wrap((h2 + ((bytes_u32_at(block, al_wrap((off + 6))) >> 4) & mask)))
        h3_2 = al_wrap((h3 + ((bytes_u32_at(block, al_wrap((off + 9))) >> 6) & mask)))
        h4_2 = al_wrap((h4 + al_wrap(((bytes_u32_at(block, al_wrap((off + 12))) >> 8) + hibit))))
        s1 = al_wrap((r1 * 5))
        s2 = al_wrap((r2 * 5))
        s3 = al_wrap((r3 * 5))
        s4 = al_wrap((r4 * 5))
        d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))))
        d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))))
        d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))))
        d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))))
        d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))))
        d1_2 = al_wrap((d1 + (d0 >> 26)))
        d2_2 = al_wrap((d2 + (d1_2 >> 26)))
        d3_2 = al_wrap((d3 + (d2_2 >> 26)))
        d4_2 = al_wrap((d4 + (d3_2 >> 26)))
        a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26) * 5))))
        return acr_tls__poly1305_loop(key, msg, al_wrap((i + 16)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask))
    elif (segs is None):
        return acr_tls__poly1305_finish(key, h0, h1, h2, h3, h4)
    else:
        seg = head(segs)
        return acr_tls__poly1305_loop(key, head(seg), 0, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4)

# Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
# local
def acr_tls__poly1305_run(key: str, msg: str, n: int, segs: list[tuple[str, int]], padded: bool) -> str:
    return acr_tls__poly1305_loop(key, msg, 0, n, segs, padded, (bytes_u32_at(key, 0) & 67108863), ((bytes_u32_at(key, 3) >> 2) & 67108611), ((bytes_u32_at(key, 6) >> 4) & 67092735), ((bytes_u32_at(key, 9) >> 6) & 66076671), ((bytes_u32_at(key, 12) >> 8) & 1048575), 0, 0, 0, 0, 0)

# Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
def acr_tls__poly1305_mac(key: str, msg: str) -> str:
    if (not al_num_eq(al_len(key), 32)):
        raise RuntimeError("Poly1305 requires a 32-byte key")
    else:
        return acr_tls__poly1305_run(key, msg, al_len(msg), None, None)

# AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305).
def acr_tls__aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if (not al_truthy(acr_tls__chacha20_inputs_ok(key, 1, nonce, al_len(plaintext)))):
        raise RuntimeError("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce")
    else:
        return bytes_chacha20_poly1305_seal(key, nonce, aad, plaintext)

# AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch.
def acr_tls__aead_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or
        (not al_truthy(acr_tls__chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16)))))):
        return None
    else:
        return bytes_chacha20_poly1305_open(key, nonce, aad, ciphertext_tag)

# Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
# local
def acr_tls__aes_gcm_inputs_ok(key: str, nonce: str, n: int) -> bool:
    return (
        al_bool(al_num_eq(al_len(key), 16)) and
        (al_bool(al_num_eq(al_len(nonce), 12)) and (al_bool((n >= 0)) and al_bool((n <= 68719476704))))
    )

# FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection).
def acr_tls__aes128_ecb_block(key: str, block: str) -> str:
    if ((not al_num_eq(al_len(key), 16)) or (not al_num_eq(al_len(block), 16))):
        raise RuntimeError("AES-128-ECB requires 16-byte key and block")
    else:
        return bytes_aes128_ecb_block(key, block)

# AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available).
def acr_tls__aes128_gcm_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if (not al_truthy(acr_tls__aes_gcm_inputs_ok(key, nonce, al_len(plaintext)))):
        raise RuntimeError("AES-128-GCM requires a 16-byte key and a 12-byte nonce")
    else:
        return bytes_aes128_gcm_seal(key, nonce, aad, plaintext)

# AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch.
def acr_tls__aes128_gcm_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or (not al_truthy(acr_tls__aes_gcm_inputs_ok(key, nonce, al_wrap((total - 16)))))):
        return None
    else:
        return bytes_aes128_gcm_open(key, nonce, aad, ciphertext_tag)

# Pre-expanded SecretSlot AES-128-GCM seal returning `ct || tag(16)` with zero GC key copy.
def acr_tls__aes128_gcm_slot_seal(key_slot: int, nonce: str, aad: str, plaintext: str) -> str:
    return secret_slot_aead_seal(1, key_slot, nonce, aad, plaintext)

# Pre-expanded SecretSlot AES-128-GCM open returning plaintext or nil on auth failure.
def acr_tls__aes128_gcm_slot_open(key_slot: int, nonce: str, aad: str, ct_tag: str) -> str | None:
    return secret_slot_aead_open(1, key_slot, nonce, aad, ct_tag)

# Pre-expanded SecretSlot AES-256-GCM seal returning `ct || tag(16)` with zero GC key copy.
def acr_tls__aes256_gcm_slot_seal(key_slot: int, nonce: str, aad: str, plaintext: str) -> str:
    return secret_slot_aead_seal(2, key_slot, nonce, aad, plaintext)

# Pre-expanded SecretSlot AES-256-GCM open returning plaintext or nil on auth failure.
def acr_tls__aes256_gcm_slot_open(key_slot: int, nonce: str, aad: str, ct_tag: str) -> str | None:
    return secret_slot_aead_open(2, key_slot, nonce, aad, ct_tag)

# Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
# 33-byte (suite-tagged) keys AES-256-GCM.
# local
def acr_tls__tls_aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    return tls_record_seal(key, nonce, aad, plaintext)

# Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
# local
def acr_tls__tls_aead_decrypt(key: str, nonce: str, aad: str, ct: str) -> str | None:
    return tls_record_open(key, nonce, aad, ct)

# HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
def acr_tls__hkdf_extract(salt: str, ikm: str) -> str:
    return hkdf_extract_impl(salt, ikm)

# Expand up to 255 SHA-256 blocks as required by RFC 5869.
def acr_tls__hkdf_expand(prk: str, info: str, length: int) -> str:
    return hkdf_expand_impl(prk, info, length)

# Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
def acr_tls__hkdf_expand_label(secret: str, label: str, context: str, length: int) -> str:
    return hkdf_expand_label_impl(secret, label, context, length)

# Derive-Secret for TLS 1.3 key schedule.
def acr_tls__derive_secret(secret: str, label: str, messages: str) -> str:
    return derive_secret_impl(secret, label, messages)

# Compute the raw, 64-byte SHA-512 digest.
def acr_tls__sha512(msg: str) -> str:
    return sha512_impl(msg)

# The fixed-base comb and flat-limb Straus verifier must agree, including [L]B = identity and non-zero k.
# local
def acr_tls__ed_window_self_check() -> bool:
    k = (bytes_u64(-1) + bytes_u64(81985529216486895) + zero_bytes(15) + bytes_byte(15))
    lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989")
    id_enc = (bytes_byte(1) + zero_bytes(31))
    one = (bytes_byte(1) + zero_bytes(31))
    b_enc = ed_base_encode5(one)
    kb_enc = ed_base_encode5(k)
    b_pt = ed_decode_valid5(b_enc)
    kb_pt = ed_decode_valid5(kb_enc)
    return (
        (
            (
                (
                    ed_verify_flat5(b_pt, kb_pt, (bytes_byte(1) + zero_bytes(31)), zero_bytes(32))
                    if al_truthy(ed_verify_flat5(kb_pt, b_pt, k, zero_bytes(32)))
                    else None
                )
                if al_equal(ed_base_encode5(lb), id_enc)
                else None
            )
            if (not (kb_pt is None))
            else None
        )
        if (not (b_pt is None))
        else None
    )

# ed-point-status5 accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
# y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
# or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
# local
def acr_tls__ed_decode_self_check() -> bool:
    return (
        al_bool((not al_eq(ed_point_status5((bytes_byte(3) + zero_bytes(31))), sym("invalid")))) and
        al_eq(ed_point_status5(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")), sym("invalid"))
    )

# Compute Ed25519 public key from seed with the constant-time flat-limb base-point multiplication.
# local
def acr_tls__ed25519_pubkey(seed: str) -> str:
    expanded = ed_expand_secret(seed)
    a = head(expanded)
    return ed_base_encode5(a)

# Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
def acr_tls__ed25519_sign(seed: str, msg: str) -> str:
    if (not al_num_eq(al_len(seed), 32)):
        raise RuntimeError("Ed25519 requires a 32-byte seed")
    else:
        return acr_tls__ed_sign_core(seed, None, msg)

# Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
# (pub given), which saves one of the two secret scalar multiplications per signature. Both use the flat-limb
# masked radix-16 comb, so no table read depends on a key bit; S = r + k*a mod L uses the
# constant-time fixed-limb crypto_scalar25519 arithmetic (no BigInt, no secret branches).
# local
def acr_tls__ed_sign_core(seed: str, pub: str | None, msg: str) -> str:
    expanded = ed_expand_secret(seed)
    a = head(expanded)
    prefix = tail(expanded)
    pub_2 = (ed_base_encode5(a) if (pub is None) else pub)
    r_hash = acr_tls__sha512((prefix + msg))
    r_sc = ed_hash_to_scalar(r_hash)
    r_enc = ed_base_encode5(r_sc)
    k_hash = acr_tls__sha512((r_enc + pub_2 + msg))
    k = ed_hash_to_scalar(k_hash)
    sv = ed_scalar_muladd_ct(r_sc, k, a)
    return (r_enc + sv)

# Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
def acr_tls__ed25519_verify(pub: str, msg: str, sig: str) -> bool:
    if ((not al_num_eq(al_len(pub), 32)) or (not al_num_eq(al_len(sig), 64))):
        return None
    else:
        sv = al_sub(sig, 32, 64)
        if (not al_truthy(ed_scalar_lt_l_ct(sv))):
            return None
        else:
            r_bytes = al_sub(sig, 0, 32)
            r = ed_decode_valid5(r_bytes)
            a = ed_decode_valid5(pub)
            if ((r is None) or (a is None)):
                return None
            else:
                k = ed_hash_to_scalar(acr_tls__sha512((r_bytes + pub + msg)))
                return ed_verify_flat5(r, a, sv, k)

# Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
def acr_tls__ecdsa_p256_verify(public_key: str, msg: str, signature: str) -> bool:
    return ecdsa_p256_verify_impl(public_key, msg, signature)

# Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
def acr_tls__ecdsa_p256_public_key(private_key: str) -> str | None:
    return ecdsa_p256_public_key_impl(private_key)

# Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
# outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
def acr_tls__ecdsa_p256_sign(private_key: str, msg: str) -> str | None:
    return ecdsa_p256_sign_impl(private_key, msg)

# Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
# (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
def acr_tls__acr_tls_parse_ec_key(pem: str) -> tuple[str, str] | None:
    return pem_parse_ec_key(pem)

# Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
def acr_tls__rsa_pss_sha256_verify(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    return rsa_pss_sha256_verify_impl(modulus, exponent, msg, signature)

# Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
def acr_tls__rsa_pkcs1_sha256_verify(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    return rsa_pkcs1_sha256_verify_impl(modulus, exponent, msg, signature)

# Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
# !caps: !fs-ro
def acr_tls__acr_tls_self_signed_cert() -> tuple[str, str]:
    seed = acr_tls__random32()
    pub = acr_tls__ed25519_pubkey(seed)
    version = der_wrap(160, der_wrap(2, bytes_byte(2)))
    serial = der_wrap(2, bytes_byte(1))
    sig_alg = der_seq(ed25519_oid())
    cn_oid = (bytes_byte(85) + bytes_byte(4) + bytes_byte(3))
    issuer = der_seq(der_wrap(49, der_seq((der_wrap(6, cn_oid) + der_wrap(12, "alien")))))
    validity = der_seq((der_wrap(23, "240101000000Z") + der_wrap(23, "340101000000Z")))
    spki = der_seq((der_seq(ed25519_oid()) + der_bitstring(pub)))
    tbs = der_seq((version + serial + sig_alg + issuer + validity + issuer + spki))
    sig = acr_tls__ed25519_sign(seed, tbs)
    cert = der_seq((tbs + sig_alg + der_bitstring(sig)))
    return cons(cert, seed)

# Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
# single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
# scope, and anchored wall-clock second + monotonic nanosecond base).
@dataclass(frozen=True)
class AcrTls__TLSConnMeta:
    update_owed: bool
    cipher: int
    alpn: str
    peer_cert: str
    rbuf: str
    roff: int
    epoch: int
    lane: int
    resumed: bool
    res_secret: str
    ticket: str
    ticket_scope: str
    ticket_epoch: int
    ticket_base_ns: int
    c_key_slot: int
    s_key_slot: int
    c_sec_slot: int
    s_sec_slot: int

# Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
# both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
# interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
# The handshake reads through the same 4 KiB read-ahead buffer as acr-tls-read and carries any unread ciphertext
# into the connection metadata (rbuf, roff). lib/acr_grpc_tls.aln splits a connection only through the one-shot
# acr-tls-handoff and carries acr-tls-read-ahead into its reader.
@dataclass(frozen=True)
class AcrTls__TLSConnection:
    fd: int
    client: bool
    c_key: str
    c_iv: str
    s_key: str
    s_iv: str
    c_seq: Word64
    s_seq: Word64
    c_secret: str
    s_secret: str
    meta: AcrTls__TLSConnMeta

# Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
# server preference order, client trust anchors (non-empty requests a client certificate), whether a
# client certificate is mandatory, optional single permitted suite, enabled key exchange groups
# (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
# The private constructor pre-encodes the Certificate (the only stored chain representation)
# and ALPN messages. Callers cannot install or mutate individual cache entries.
@dataclass(frozen=True)
class AcrTls__TLSServerCfg:
    cert_msg: str
    key: str
    key_kind: str
    alpn: list[str]
    client_roots: list[X509certificate]
    require_client: bool
    cipher_pref: int
    groups: list[int]
    ticket_key: str
    ticket_lifetime: int
    cert_request_msg: str
    ee_cache: list[tuple[str, str]]

# Seal one bounded TLSInnerPlaintext using a non-moving SecretSlot (zero GC-heap key copy).
# local
def acr_tls__tls_seal_slot(cipher: int, slot: int, iv: str, seq: Word64, ct: int, body: str) -> str | None:
    if ((not al_truthy(tls_seq_ok(seq))) or (al_len(body) > 16384)):
        return None
    else:
        inner = (body + bytes_byte(ct))
        aad = tls_header(23, al_wrap((al_len(inner) + 16)))
        return (aad + tls_slot_seal(cipher, slot, tls_nonce(iv, seq), aad, inner))

# Authenticate and decode one encrypted record using a non-moving SecretSlot (zero GC-heap key copy).
# local
def acr_tls__tls_decrypt_record_slot(rec: Tlsrecord, cipher: int, slot: int, iv: str, seq: Word64) -> tuple[int, str] | None:
    if ((not al_num_eq(al_at(rec, 0), 23)) or (not al_truthy(tls_seq_ok(seq)))):
        return None
    else:
        inner = tls_slot_open(cipher, slot, tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2))
        if ((inner is None) or (al_len(inner) > 16624)):
            return None
        else:
            return tls_strip_inner(inner, al_wrap((al_len(inner) - 1)))

# Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
# is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
# local
def acr_tls__tls_seal(key: str, iv: str, seq: Word64, ct: int, body: str) -> str | None:
    if ((not al_truthy(tls_seq_ok(seq))) or (al_len(body) > 16384)):
        return None
    else:
        inner = (body + bytes_byte(ct))
        aad = tls_header(23, al_wrap((al_len(inner) + 16)))
        return (aad + acr_tls__tls_aead_encrypt(key, tls_nonce(iv, seq), aad, inner))

# Seal and write one handshake-epoch record.
# local
# !caps: !io
def acr_tls__tls_write_enc(fd: int, key: str, iv: str, seq: Word64, ct: int, body: str) -> int | None:
    rec = acr_tls__tls_seal(key, iv, seq, ct, body)
    if (rec is None):
        return None
    else:
        return acr_tcp_write(fd, rec, 10000)

# Authenticate and decode one encrypted record, including its exact wire header.
# Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
# tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
# local
def acr_tls__tls_decrypt_record(rec: Tlsrecord, key: str, iv: str, seq: Word64) -> tuple[int, str] | None:
    if ((not al_num_eq(al_at(rec, 0), 23)) or (not al_truthy(tls_seq_ok(seq)))):
        return None
    else:
        inner = acr_tls__tls_aead_decrypt(key, tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2))
        if ((inner is None) or (al_len(inner) > 16624)):
            return None
        else:
            return tls_strip_inner(inner, al_wrap((al_len(inner) - 1)))

# Reassembled handshake message with trailing handshake fragment, next sequence, and buffered socket read-ahead.
type AcrTls__TLSBufHs = tuple[str, str, Word64, str, int]

# Read one handshake fragment through the 4 KiB read-ahead buffer under the current traffic keys (empty key means
# plaintext). When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
# local
# !caps: !io
def acr_tls__tls_read_hs_fragment(fd: int, deadline: int, key: str, iv: str, seq: Word64, allow_ccs: bool, rbuf: str, roff: int) -> P:
    rr = acr_tls__tls_buf_record(fd, rbuf, roff, deadline)
    if (rr is None):
        result = None
    else:
        rec = al_at(rr, 0)
        nb = al_at(rr, 1)
        no = al_at(rr, 2)
        if (al_truthy(allow_ccs) and al_truthy(tls_dummy_ccs(rec))):
            result = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, None, nb, no)
        elif al_equal(key, ""):
            if al_num_eq(al_at(rec, 0), 22):
                result = [seq, al_at(rec, 2), nb, no]
            else:
                result = None
        else:
            dec = acr_tls__tls_decrypt_record(rec, key, iv, seq)
            if ((not (dec is None)) and al_num_eq(head(dec), 22)):
                result = [tls_seq_next(seq), tail(dec), nb, no]
            else:
                result = None
    assert al_truthy(tuple(word64, str, str, i64)), "ensures"
    return result

# Gather a known-length handshake body, copying all fragments only once at completion (no interleaved CCS).
# local
# !caps: !io
def acr_tls__tls_gather_hs(fd: int, deadline: int, key: str, iv: str, seq: Word64, want: int, acc: list[str], rbuf: str, roff: int) -> AcrTls__TLSBufHs | None:
    part = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, None, rbuf, roff)
    if (part is None):
        return None
    else:
        seq_2 = al_at(part, 0)
        body = al_at(part, 1)
        nb = al_at(part, 2)
        no = al_at(part, 3)
        n = al_len(body)
        if (n < want):
            return acr_tls__tls_gather_hs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc), nb, no)
        else:
            return [bytes_concat(reverse(cons(al_sub(body, 0, want), acc))), al_sub(body, want, n), seq_2, nb, no]

# Reassemble one expected message across record boundaries before deadline (256 KiB cap; optional leading CCS).
# local
# !caps: !io
def acr_tls__tls_read_hs(fd: int, deadline: int, key: str, iv: str, seq: Word64, buf: str, expected_type: int, allow_ccs: bool, rbuf: str, roff: int) -> AcrTls__TLSBufHs | None:
    n = al_len(buf)
    if ((n > 0) and (not al_truthy(tls_hs_type_ok(al_at(buf, 0), expected_type)))):
        return None
    elif (n < 4):
        part = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, (al_bool(al_num_eq(n, 0)) if al_truthy(allow_ccs) else None), rbuf, roff)
        if (part is None):
            return None
        else:
            return acr_tls__tls_read_hs(fd, deadline, key, iv, al_at(part, 0), (buf + al_at(part, 1)), expected_type, None, al_at(part, 2), al_at(part, 3))
    else:
        end = al_wrap((4 + u24_be_at(buf, 1)))
        if (end > 262144):
            return None
        elif (n >= end):
            return [al_sub(buf, 0, end), al_sub(buf, end, n), seq, rbuf, roff]
        else:
            return acr_tls__tls_gather_hs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf], rbuf, roff)

# Send a handshake message in one or more encrypted TLS records, returning the next sequence.
# local
# !caps: !io
def acr_tls__tls_write_hs(fd: int, key: str, iv: str, seq: Word64, msg: str, off: int) -> Word64 | None:
    if al_num_eq(off, al_len(msg)):
        return seq
    else:
        end = tls_chunk_end(msg, off)
        if (acr_tls__tls_write_enc(fd, key, iv, seq, 22, al_sub(msg, off, end)) is None):
            return None
        else:
            return acr_tls__tls_write_hs(fd, key, iv, tls_seq_next(seq), msg, end)

# Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
# Start before transcript end so nil means sealing failed, never an empty flight.
# local
def acr_tls__tls_seal_hs_chunks(key: str, iv: str, seq: Word64, tr: str, off: int, acc: list[str]) -> list[str]:
    end = tls_chunk_end(tr, off)
    rec = acr_tls__tls_seal(key, iv, seq, 22, al_sub(tr, off, end))
    if (rec is None):
        return None
    elif al_num_eq(end, al_len(tr)):
        return cons(rec, acc)
    else:
        return acr_tls__tls_seal_hs_chunks(key, iv, tls_seq_next(seq), tr, end, cons(rec, acc))

# RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
# Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
# Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
# local
def acr_tls__tls_seal_server_flight(hk: dict[str, str], tr: str, start: int) -> str | None:
    if (start >= al_len(tr)):
        return None
    else:
        rev = acr_tls__tls_seal_hs_chunks(hk.get(sym("s-key")), hk.get(sym("s-iv")), tls_seq_zero(), tr, start, None)
        if (rev is None):
            return None
        elif (tail(rev) is None):
            return head(rev)
        else:
            return bytes_concat(reverse(rev))

# Send preframed handshake bytes within the remaining deadline (10 s if none is set).
# A short write must abort; resending an already transmitted prefix corrupts the stream.
# local
# !caps: !io
def acr_tls__tls_write_server_flight(fd: int, deadline: int, wire: str) -> bool:
    left = tls_ms_left(deadline)
    return (
        al_bool((not al_num_eq(left, 0))) and
        al_equal(acr_tcp_write_opt(fd, wire, (10000 if (left < 0) else left)), al_len(wire))
    )

# Build a checked ServerHello or HelloRetryRequest record with the optional compatibility CCS.
# local
def acr_tls__tls_frame_server_plain(hello: str, send_ccs: bool) -> str | None:
    sh = tls_plain_record(22, hello)
    if (sh is None):
        return None
    elif al_truthy(send_ccs):
        return (sh + tls_header(20, 1) + bytes_byte(1))
    else:
        return sh

# Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write.
# local
# !caps: !io
def acr_tls__tls_write_server_plain(fd: int, deadline: int, hello: str, send_ccs: bool) -> bool:
    wire = acr_tls__tls_frame_server_plain(hello, send_ccs)
    return (acr_tls__tls_write_server_flight(fd, deadline, wire) if (not (wire is None)) else None)

# Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
# local
def acr_tls__tls_shared_secret(priv: str, peer: str) -> str | None:
    shared = acr_tls__x25519_scalarmult(priv, peer)
    if al_truthy(bytes_ct_eq(shared, zero_key())):
        return None
    else:
        return shared

# Check coalescing across a record boundary: exclude the prefix and use consecutive nonces.
# local
def acr_tls__tls_server_flight_self_check() -> bool:
    key = zero_key()
    iv = zero_bytes(12)
    hk = {sym("s-key"): key, sym("s-iv"): iv}
    first = zero_bytes(16384)
    tr = ("prefix" + first + "end")
    wire = acr_tls__tls_seal_server_flight(hk, tr, 6)
    split = 16406
    seq = tls_seq_zero()
    return (
        al_bool((tls_plain_record(22, "") is None)) and
        (
            al_bool((tls_plain_record(22, (first + "x")) is None)) and
            (
                al_equal(tls_plain_record(22, first), (tls_header(22, 16384) + first)) and
                (
                    al_bool((acr_tls__tls_seal_server_flight(hk, tr, al_len(tr)) is None)) and
                    (
                        al_bool((not (wire is None))) and
                        (
                            al_bool(al_num_eq(al_len(wire), al_wrap((split + 25)))) and
                            (
                                al_equal(acr_tls__tls_decrypt_record([23, al_sub(wire, 0, 5), al_sub(wire, 5, split)], key, iv, seq), cons(22, first)) and
                                al_equal(acr_tls__tls_decrypt_record([23, al_sub(wire, split, al_wrap((split + 5))), al_sub(wire, al_wrap((split + 5)), al_len(wire))], key, iv, tls_seq_next(seq)), cons(22, "end"))
                            )
                        )
                    )
                )
            )
        )
    )

# Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
# Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
# post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
# X.509 extension DER, identity matching and the certificate validity window.
def acr_tls__acr_tls_self_check() -> bool:
    last = make_word64(4294967295, 4294967294)
    spent = tls_seq_next(last)
    carry = tls_seq_next(make_word64(0, 4294967295))
    pad = (bytes_byte(0) + "abc" + bytes_byte(23) + zero_bytes(5))
    inner = tls_strip_inner(pad, al_wrap((al_len(pad) - 1)))
    full = tls_strip_inner((zero_bytes(16384) + bytes_byte(23) + zero_bytes(239)), 16623)
    priv = ("abcd" + zero_bytes(28))
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (tls_pqc_self_check() if al_truthy(acr_tls__tls_server_flight_self_check()) else None)
                                                                                                                                    if al_truthy(acr_tls__tls_limit_self_check())
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_equal(acr_tls__tls_groups_sha256([4588, 29]), sha256("(4588 29)"))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_equal(acr_tls__tls_groups_sha256([29]), sha256("(29)"))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_equal(acr_tls__sha256_empty(), sha256(""))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(tls_kex_self_check())
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(x509_self_check())
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(acr_tls__tls_aes_alpn_self_check())
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(tls_cert_msg_self_check())
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(https_self_check())
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(acr_tls__tls_post_hs_self_check())
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(acr_tls__ed_decode_self_check())
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(acr_tls__ed_window_self_check())
                                                                                        else None
                                                                                    )
                                                                                    if al_equal(tls_hrr_random(), sha256("HelloRetryRequest"))
                                                                                    else None
                                                                                )
                                                                                if (acr_tls__tls_shared_secret(priv, (bytes_byte(1) + zero_bytes(31))) is None)
                                                                                else None
                                                                            )
                                                                            if (acr_tls__tls_shared_secret(priv, zero_key()) is None)
                                                                            else None
                                                                        )
                                                                        if (tls_strip_inner((zero_bytes(16385) + bytes_byte(23)), 16385) is None)
                                                                        else None
                                                                    )
                                                                    if al_num_eq(al_len(tail(full)), 16384)
                                                                    else None
                                                                )
                                                                if al_num_eq(head(full), 23)
                                                                else None
                                                            )
                                                            if (not (full is None))
                                                            else None
                                                        )
                                                        if (tls_strip_inner(bytes_byte(20), 0) is None)
                                                        else None
                                                    )
                                                    if (tls_strip_inner(zero_bytes(16), 15) is None)
                                                    else None
                                                )
                                                if al_equal(tail(inner), (bytes_byte(0) + "abc"))
                                                else None
                                            )
                                            if al_num_eq(head(inner), 23)
                                            else None
                                        )
                                        if (not (inner is None))
                                        else None
                                    )
                                    if al_equal(word64_be(carry), (bytes_u32_be(1) + bytes_u32_be(0)))
                                    else None
                                )
                                if (not al_truthy(tls_seq_ok(spent)))
                                else None
                            )
                            if al_truthy(tls_seq_ok(last))
                            else None
                        )
                        if (not al_truthy(tls_record_header_ok(tls_header(23, 16))))
                        else None
                    )
                    if (not al_truthy(tls_record_header_ok(tls_header(23, 16641))))
                    else None
                )
                if al_truthy(tls_record_header_ok(tls_header(23, 16640)))
                else None
            )
            if (not al_truthy(tls_record_header_ok(tls_header(22, 16385))))
            else None
        )
        if al_truthy(tls_record_header_ok(tls_header(22, 16384)))
        else None
    )

# NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
# local
def acr_tls__tls_aes_alpn_self_check() -> bool:
    k = zero_bytes(16)
    iv = zero_bytes(12)
    tc1 = acr_tls__aes128_gcm_encrypt(k, iv, "", "")
    tc2 = acr_tls__aes128_gcm_encrypt(k, iv, "", zero_bytes(16))
    bad = (al_sub(tc2, 0, 31) + bytes_byte((al_at(tc2, 31) ^ 1)))
    wire = tls_alpn_wire(["h2", "http/1.1"], None)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (tls_negotiation_self_check() if al_equal(tls_alpn_select(["h2"], ["http/1.1"]), "") else None)
                                                                    if al_equal(tls_alpn_select(["h2", "http/1.1"], ["http/1.1", "h2"]), "h2")
                                                                    else None
                                                                )
                                                                if (tls_alpn_parse(bytes_u16_be(0)) is None)
                                                                else None
                                                            )
                                                            if (tls_alpn_parse((bytes_u16_be(3) + bytes_byte(3) + "h2")) is None)
                                                            else None
                                                        )
                                                        if (tls_alpn_parse((bytes_u16_be(3) + bytes_byte(0) + "h2")) is None)
                                                        else None
                                                    )
                                                    if al_equal(tls_alpn_parse((bytes_u16_be(al_len(wire)) + wire)), ["h2", "http/1.1"])
                                                    else None
                                                )
                                                if al_equal(tls_alpn_csv("h2,http/1.1", 0, None), ["h2", "http/1.1"])
                                                else None
                                            )
                                            if (not al_truthy(tls_alpn_csv_ok("a,,b", 0)))
                                            else None
                                        )
                                        if (not al_truthy(tls_alpn_csv_ok("h2,", 0)))
                                        else None
                                    )
                                    if (not al_truthy(tls_alpn_csv_ok(",h2", 0)))
                                    else None
                                )
                                if al_truthy(tls_alpn_csv_ok("h2,http/1.1", 0))
                                else None
                            )
                            if al_truthy(tls_alpn_csv_ok("", 0))
                            else None
                        )
                        if (acr_tls__aes128_gcm_decrypt(k, iv, "x", tc2) is None)
                        else None
                    )
                    if (acr_tls__aes128_gcm_decrypt(k, iv, "", bad) is None)
                    else None
                )
                if al_equal(acr_tls__aes128_gcm_decrypt(k, iv, "", tc2), zero_bytes(16))
                else None
            )
            if al_equal(tc2, (be_words(59300558, 1622582162, 4079534777, 1907555960) + be_words(2876131284, 753669053, 4114245554, 307740127)))
            else None
        )
        if al_equal(tc1, be_words(1491270862, 4202573921, 914300247, 2766619994))
        else None
    )

# Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
# or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
# local
def acr_tls__tls_build_cv(key: str, kind: str, th: str, client: bool, rnd: str) -> str | None:
    ctx = tls_cv_context(th, client)
    sig = (acr_tls__ecdsa_p256_sign(key, ctx) if al_eq(kind, sym("p256")) else (tls_mldsa_sign(kind, key, ctx, rnd) if (tls_mldsa_level(kind) > 0) else (acr_tls__ed25519_sign(key, ctx) if al_num_eq(al_len(key), 32) else (acr_tls__ed_sign_core(al_sub(key, 0, 32), al_sub(key, 32, 64), ctx) if al_num_eq(al_len(key), 64) else None))))
    if (sig is None):
        return None
    else:
        body = (bytes_u16_be(tls_key_scheme(kind)) + bytes_u16_be(al_len(sig)) + sig)
        return (bytes_byte(15) + bytes_u24_be(al_len(body)) + body)

# Precomputed SHA-256 of "" (avoiding redundant empty-field hashes in tls-client-ticket-scope).
# local
def acr_tls__sha256_empty() -> str:
    return (be_words(3820012610, 2566659092, 2600203464, 2574235940) + be_words(665731556, 1687917388, 2761267483, 2018687061))

# Hash s with SHA-256, returning the precomputed digest directly when s is empty.
# local
def acr_tls__sha256_opt(s: str) -> str:
    if al_num_eq(al_len(s), 0):
        return acr_tls__sha256_empty()
    else:
        return sha256(s)

# Precomputed SHA-256 for common group lists, empty Certificate, and http/1.1 ALPN wire bytes.
# local
def acr_tls__tls_groups_sha256(gs: list[int]) -> str:
    if ((not (gs is None)) and al_num_eq(head(gs), 29) and (tail(gs) is None)):
        return (be_words(2820446952, 3338239987, 3334830544, 3058523977) + be_words(3266737940, 30045977, 3633815009, 607328057))
    elif ((not (gs is None)) and
        al_num_eq(head(gs), 4588) and
        (not (tail(gs) is None)) and
        al_num_eq(head(tail(gs)), 29) and
        (tail(tail(gs)) is None)):
        return (be_words(446172575, 3322722340, 3649674263, 1771018011) + be_words(3706215358, 4264442888, 3269774010, 330700410))
    else:
        return sha256(format_sexp(gs))

# Bind cached tickets to the endpoint, reference identity, groups, and credentials.
# local
def acr_tls__tls_client_ticket_scope(host: str, port: int, cfg: Tlsclientcfg) -> str:
    sni = tlsclientcfg_sni(cfg)
    h_host = acr_tls__sha256_opt(host)
    alpn = tlsclientcfg_alpn(cfg)
    h_alpn = (acr_tls__sha256_empty() if (alpn is None) else ((be_words(495643369, 3992681254, 3858476197, 406955127) + be_words(2039264337, 2467217574, 1943359659, 21589699)) if (al_equal(head(alpn), "http/1.1") and (tail(alpn) is None)) else sha256(tls_alpn_wire(alpn, None))))
    h_cert = (
        (be_words(3760840687, 254815751, 1291246213, 710397459) + be_words(2317027767, 4183239369, 393377298, 816458675))
        if (tlsclientcfg_cert_chain(cfg) is None)
        else sha256(tls_build_cert(tlsclientcfg_cert_chain(cfg)))
    )
    h_insec = (
        (be_words(1803989619, 4281662689, 2641068110, 4284104535) + be_words(1202562282, 2720996681, 3223212765, 3079101259))
        if al_truthy(tlsclientcfg_insecure(cfg))
        else (be_words(1609362278, 4291325752, 3646060652, 1835625593) + be_words(3269182009, 3712913844, 1730795322, 670783465))
    )
    return sha256(("alien-tls13-client-scope-v1" + h_host + sha256(str(port)) + (h_host if al_equal(sni, host) else acr_tls__sha256_opt(sni)) + acr_tls__sha256_opt(tlsclientcfg_pin(cfg)) + acr_tls__sha256_opt(tlsclientcfg_ca_pem(cfg)) + acr_tls__sha256_opt(tlsclientcfg_key(cfg)) + h_alpn + h_cert + h_insec + acr_tls__tls_groups_sha256(tlsclientcfg_groups(cfg))))

# Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
# floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
# local
def acr_tls__tls_anchored_now_sec(base_sec: int, base_ns: int, now_ns: int) -> int:
    if (base_sec <= 0):
        return 0
    else:
        dt = al_wrap((now_ns - base_ns))
        return al_wrap((base_sec + (0 if (dt < 0) else al_wrap((dt // 1000000000)))))

# Install the wall-clock anchor once, leaving application reads in the !io capability.
# local
def acr_tls__tls_client_install_ticket_context(c: AcrTls__TLSConnection, scope: str, base_sec: int, base_ns: int) -> AcrTls__TLSConnection:
    m1 = acr_tls__tlsconnmeta_with_ticket_scope(acr_tls__tlsconnection_meta(c), scope)
    m2 = acr_tls__tlsconnmeta_with_ticket_epoch(m1, base_sec)
    return acr_tls__tlsconnection_with_meta(c, acr_tls__tlsconnmeta_with_ticket_base_ns(m2, base_ns))

# One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails.
# local
def acr_tls__tls_client_shares(groups: list[int], priv: str, kseed: str, acc: list[tuple[int, str]]) -> list[tuple[int, str]] | None:
    if (groups is None):
        return reverse(acc)
    else:
        share = (
            tls_kem_client_share(kseed, priv)
            if al_num_eq(head(groups), tls_group_hybrid())
            else acr_tls__x25519_base(priv)
        )
        if (share is None):
            return None
        else:
            return acr_tls__tls_client_shares(tail(groups), priv, kseed, cons(cons(head(groups), share), acc))

# Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct).
# local
def acr_tls__tls_client_shared(group: int, priv: str, kseed: str, share: str) -> str | None:
    if al_num_eq(group, tls_group_hybrid()):
        return tls_kem_client_decaps(kseed, priv, share)
    else:
        return acr_tls__tls_shared_secret(priv, share)

# Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
# Fails closed before connecting unless tls-client-trust-ok holds.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_connect_psk_impl(host: str, port: int, cfg: Tlsclientcfg, timeout_ms: int, tkt: Tlsclientticket | None, scope: str, base_sec: int, base_ns: int, eseed: str) -> AcrTls__TLSConnection | None:
    if (not al_truthy(tls_client_trust_ok(cfg))):
        return None
    else:
        deadline = tls_deadline(timeout_ms)
        fd = acr_tcp_connect(host, port, timeout_ms)
        if (fd is None):
            return None
        else:
            groups = tlsclientcfg_groups(cfg)
            rnd = acr_tls__tls_rand_set(eseed, i64_member(tls_group_hybrid(), groups))
            priv = al_at(rnd, 0)
            kseed = al_at(rnd, 2)
            shares = acr_tls__tls_client_shares(groups, priv, kseed, None)
            ch0 = (
                ""
                if (shares is None)
                else tls_build_client_hello(
                    al_at(rnd, 1),
                    shares,
                    tlsclientcfg_sni(cfg),
                    tlsclientcfg_ciphers(cfg),
                    tlsclientcfg_alpn(cfg)
                )
            )
            now = acr_tls__tls_anchored_now_sec(base_sec, base_ns, sys_time_ns())
            ch = (
                tls_psk_append_ch_ext(ch0, tkt, now, "")
                if ((not (shares is None)) and
                    (not (tkt is None)) and
                    (now > 0) and
                    al_truthy(tls_psk_client_fresh_p(tkt, now)) and
                    al_truthy(i64_member(tlsclientticket_cipher(tkt), tlsclientcfg_ciphers(cfg))))
                else ch0
            )
            use_tkt = al_bool((al_len(ch) > al_len(ch0)))
            wr = (None if (shares is None) else tls_write_record(fd, 22, ch))
            rec = (
                None
                if (wr is None)
                else acr_tls__tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 2, None, "", 0)
            )
            if ((rec is None) or (not al_equal(al_at(rec, 1), ""))):
                return tls_abort(fd)
            else:
                sh = al_at(rec, 0)
                parsed = tls_parse_server_hello_psk(sh, tlsclientcfg_ciphers(cfg), groups, use_tkt)
                shared = (
                    None
                    if (parsed is None)
                    else acr_tls__tls_client_shared(al_at(parsed, 1), priv, kseed, al_at(parsed, 2))
                )
                if ((parsed is None) or (shared is None)):
                    return tls_abort(fd)
                else:
                    cipher = al_at(parsed, 0)
                    resumed = (al_bool((not (tkt is None))) if al_truthy(al_at(parsed, 3)) else None)
                    tkt_cipher = (0 if (tkt is None) else tlsclientticket_cipher(tkt))
                    tkt_psk = ("" if (tkt is None) else tlsclientticket_psk(tkt))
                    tkt_peer = ("" if (tkt is None) else tlsclientticket_peer_cert(tkt))
                    tkt_alpn = ("" if (tkt is None) else tlsclientticket_alpn(tkt))
                    if (al_truthy(resumed) and (not al_num_eq(cipher, tkt_cipher))):
                        return tls_abort(fd)
                    else:
                        tr = (ch + sh)
                        psk = (tkt_psk if al_truthy(resumed) else "")
                        hk = tls_psk_derive_hs_secrets(psk, shared, tls_th(cipher, tr), cipher)
                        peer0 = (tkt_peer if al_truthy(resumed) else "")
                        conn = acr_tls__tls_client_process_hs(fd, hk, tr, cfg, deadline, cipher, resumed, peer0, tkt_alpn, al_at(rec, 3), al_at(rec, 4))
                        if (conn is None):
                            return None
                        else:
                            return acr_tls__tls_client_install_ticket_context(conn, scope, base_sec, base_ns)

# Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_connect_impl(host: str, port: int, cfg: Tlsclientcfg, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_connect_psk_impl(host, port, cfg, timeout_ms, None, "", 0, 0, "")

# Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
# Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__tls_connect_impl(host, port, tls_client_cfg(host, expected_pub, "", None), timeout_ms)

# Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
# identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect(host: str, port: int, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (not al_truthy(https_wire_atom_p(host))):
        return None
    else:
        return acr_tls__tls_connect_impl(host, port, tls_client_cfg(host, "", tls_system_ca_pem(), True), timeout_ms)

# Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
# presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_insecure(host: str, port: int, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_connect_impl(host, port, tlsclientcfg_with_insecure(tls_client_cfg(host, "", "", None), True), timeout_ms)

# Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
# Always fails closed when the CA bundle is empty or contains no usable trust anchors.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_ca(host: str, port: int, sni: str, ca_pem_or_path: str) -> AcrTls__TLSConnection | None:
    if (not al_truthy(https_wire_atom_p(sni))):
        return None
    else:
        pem = x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, True), 15000)

# Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
# and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
# ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
# default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
# 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
# 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
# Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_opts(host: str, port: int, sni: str, opts: dict[str, str]) -> AcrTls__TLSConnection | None:
    ca_arg = al_map_get_or(opts, sym("ca-pem"), "")
    pin = al_map_get_or(opts, sym("pin"), "")
    alpn_s = al_map_get_or(opts, sym("alpn"), "")
    suites = tls_client_suites(al_map_get_or(opts, sym("cipher-pref"), ""))
    groups = tls_groups_opt(al_map_get_or(opts, sym("groups"), ""), tls_client_groups_default())
    timeout = tls_opt_ms(opts, sym("timeout-ms"), 15000)
    verify_opt = al_map_get_or(opts, sym("insecure-skip-verify"), "false")
    insecure = al_equal(verify_opt, "true")
    ident = tls_client_identity(opts)
    id_name = (sni if (not al_equal(sni, "")) else (host if al_truthy(https_wire_atom_p(host)) else ""))
    if ((suites is None) or
        (groups is None) or
        (ident is None) or
        (timeout < 0) or
        (not al_truthy(tls_alpn_csv_ok(alpn_s, 0))) or
        (not (al_equal(pin, "") or al_num_eq(al_len(pin), 32))) or
        (not al_truthy(member(al_len(al_map_get_or(opts, sym("ephemeral-seed"), "")), [0, 32]))) or
        (not (al_truthy(insecure) or al_equal(verify_opt, "false"))) or
        (al_equal(ca_arg, "") and al_equal(pin, "") and (not al_truthy(insecure))) or
        ((not al_equal(ca_arg, "")) and (not al_truthy(https_wire_atom_p(id_name))))):
        return None
    else:
        pem = ("" if al_equal(ca_arg, "") else x509_load_ca_argument(ca_arg))
        has_id = al_bool((not al_eq(head(head(ident)), sym("none"))))
        tkt_raw = al_map_get_or(opts, sym("session-ticket"), "")
        cfg = make_tlsclientcfg(
            id_name,
            pin,
            pem,
            al_bool((not al_equal(ca_arg, ""))),
            suites,
            tls_alpn_csv(alpn_s, 0, None),
            (tail(ident) if al_truthy(has_id) else None),
            (tail(head(ident)) if al_truthy(has_id) else ""),
            (head(head(ident)) if al_truthy(has_id) else sym("none")),
            groups,
            insecure
        )
        scope = acr_tls__tls_client_ticket_scope(host, port, cfg)
        now = x509_now_seconds()
        base_ns = sys_time_ns()
        base_sec = (now if (now > 0) else 0)
        tkt = (
            tls_psk_decode_client_ticket(al_sub(tkt_raw, 32, al_len(tkt_raw)), base_sec)
            if ((base_sec > 0) and
                (al_len(tkt_raw) > 32) and
                al_truthy(bytes_ct_eq(al_sub(tkt_raw, 0, 32), scope)))
            else None
        )
        return acr_tls__tls_connect_psk_impl(host, port, cfg, timeout, tkt, scope, base_sec, base_ns, al_map_get_or(opts, sym("ephemeral-seed"), ""))

# Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
def acr_tls__acr_tls_cert_pubkey(cert_der: str) -> str | None:
    return x509_cert_pubkey(cert_der)

# Verify one certificate signature with the issuer public key.
# local
def acr_tls__x509_verify_signature(cert: X509certificate, issuer: X509certificate) -> bool:
    key = x509certificate_public_key(issuer)
    kind = x509certificate_sig_alg(cert)
    msg = x509certificate_tbs(cert)
    sig = x509certificate_signature(cert)
    if (al_eq(kind, sym("ed25519")) and al_eq(x509publickey_kind(key), sym("ed25519"))):
        return acr_tls__ed25519_verify(x509publickey_key(key), msg, sig)
    elif (al_eq(kind, sym("ecdsa-sha256")) and al_eq(x509publickey_kind(key), sym("p256"))):
        return acr_tls__ecdsa_p256_verify(x509publickey_key(key), msg, sig)
    elif (al_eq(kind, sym("rsa-sha256")) and al_eq(x509publickey_kind(key), sym("rsa"))):
        return acr_tls__rsa_pkcs1_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
    elif (al_eq(kind, sym("rsa-pss-sha256")) and al_eq(x509publickey_kind(key), sym("rsa"))):
        return acr_tls__rsa_pss_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
    elif ((tls_mldsa_level(kind) > 0) and al_eq(x509publickey_kind(key), kind)):
        return tls_mldsa_verify(kind, x509publickey_key(key), msg, sig)
    else:
        return None

# Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
# enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
# local
def acr_tls__x509_try_roots(cert: X509certificate, roots: list[X509certificate], now: int, ca_below: int, client_auth: bool, budget: int) -> X509pathres:
    if (roots is None):
        return make_x509pathres(None, budget)
    elif (budget <= 0):
        return make_x509pathres(None, 0)
    elif ((not al_truthy(x509_eku_permits(head(roots), client_auth))) or
        (not al_truthy(x509_issuer_eligible(cert, head(roots), now, ca_below)))):
        return acr_tls__x509_try_roots(cert, tail(roots), now, ca_below, client_auth, budget)
    elif al_truthy(acr_tls__x509_verify_signature(cert, head(roots))):
        return make_x509pathres(True, al_wrap((budget - 1)))
    else:
        return acr_tls__x509_try_roots(cert, tail(roots), now, ca_below, client_auth, al_wrap((budget - 1)))

# Try every matching intermediate candidate in cands and continue path building toward roots; each
# intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
# from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
# is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
# rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
# or renewed intermediate sharing a subject and key with a rejected one is still tried.
# local
def acr_tls__x509_try_intermediates(cert: X509certificate, cands: list[X509certificate], all_inter: list[X509certificate], roots: list[X509certificate], now: int, ca_below: int, depth: int, client_auth: bool, budget: int) -> X509pathres:
    if (cands is None):
        return make_x509pathres(None, budget)
    elif (budget <= 0):
        return make_x509pathres(None, 0)
    else:
        cand = head(cands)
        if ((not al_truthy(x509_eku_permits(cand, client_auth))) or
            (not al_truthy(x509_issuer_eligible(cert, cand, now, ca_below)))):
            return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, budget)
        elif (not al_truthy(acr_tls__x509_verify_signature(cert, cand))):
            return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, al_wrap((budget - 1)))
        else:
            deeper = acr_tls__x509_validate_path_loop(cand, x509_without(all_inter, cand, None), roots, now, al_wrap((ca_below + 1)), al_wrap((depth + 1)), client_auth, al_wrap((budget - 1)))
            if al_truthy(x509pathres_ok(deeper)):
                return deeper
            else:
                return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, x509pathres_budget(deeper))

# Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
# constraints, bounded by the depth limit and the shared signature-verification budget.
# local
def acr_tls__x509_validate_path_loop(cert: X509certificate, intermediates: list[X509certificate], roots: list[X509certificate], now: int, ca_below: int, depth: int, client_auth: bool, budget: int) -> X509pathres:
    if ((depth > 16) or (budget <= 0)):
        return make_x509pathres(None, (0 if (budget <= 0) else budget))
    else:
        r = acr_tls__x509_try_roots(cert, roots, now, ca_below, client_auth, budget)
        if al_truthy(x509pathres_ok(r)):
            return r
        else:
            return acr_tls__x509_try_intermediates(cert, intermediates, intermediates, roots, now, ca_below, depth, client_auth, x509pathres_budget(r))

# Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
# spending at most x509-max-sig-checks signature verifications on the whole search.
# local
def acr_tls__x509_validate_chain(chain: list[X509certificate], roots: list[X509certificate], hostname: str, now: int) -> bool:
    return (
        (
            (
                (
                    (
                        lambda leaf:
                            (
                                (
                                    (
                                        (
                                            x509pathres_ok(acr_tls__x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, None, x509_max_sig_checks()))
                                            if al_truthy(x509_endpoint_match(
                                                hostname,
                                                x509certificate_san_dns_names(leaf),
                                                x509certificate_san_ip_names(leaf),
                                                "",
                                                True
                                            ))
                                            else None
                                        )
                                        if al_truthy(x509certificate_san_present(leaf))
                                        else None
                                    )
                                    if al_truthy(x509_leaf_usage_ok(leaf, None))
                                    else None
                                )
                                if al_truthy(x509_time_valid(leaf, now))
                                else None
                            )
                    )(head(chain))
                    if (al_len(chain) <= tls_max_peer_chain())
                    else None
                )
                if (now >= 0)
                else None
            )
            if (not (roots is None))
            else None
        )
        if (not (chain is None))
        else None
    )

# Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
# and a path to one client trust anchor whose intermediates also permit clientAuth.
# local
def acr_tls__x509_validate_client_chain(chain: list[X509certificate], roots: list[X509certificate], now: int) -> bool:
    return (
        (
            (
                (
                    (
                        lambda leaf:
                            (
                                (
                                    x509pathres_ok(acr_tls__x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, True, x509_max_sig_checks()))
                                    if al_truthy(x509_leaf_usage_ok(leaf, True))
                                    else None
                                )
                                if al_truthy(x509_time_valid(leaf, now))
                                else None
                            )
                    )(head(chain))
                    if (al_len(chain) <= tls_max_peer_chain())
                    else None
                )
                if (now >= 0)
                else None
            )
            if (not (roots is None))
            else None
        )
        if (not (chain is None))
        else None
    )

# Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
# the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
# the certificate's parameter set exactly.
# local
def acr_tls__tls_verify_cv(msg: str, cert_pub: X509publickey, transcript: str, client: bool, cipher: int) -> bool:
    if (al_len(msg) < 8):
        return None
    else:
        scheme = u16_be_at(msg, 4)
        sig_len = u16_be_at(msg, 6)
        if (not al_num_eq(al_len(msg), al_wrap((8 + sig_len)))):
            return None
        else:
            sig = al_sub(msg, 8, al_wrap((8 + sig_len)))
            ctx = tls_cv_context(tls_th(cipher, transcript), client)
            mk = tls_mldsa_scheme_kind(scheme)
            if (not al_eq(mk, sym("none"))):
                return (
                    tls_mldsa_verify(mk, x509publickey_key(cert_pub), ctx, sig)
                    if al_eq(x509publickey_kind(cert_pub), mk)
                    else None
                )
            elif (al_num_eq(scheme, 2055) and
                al_eq(x509publickey_kind(cert_pub), sym("ed25519")) and
                al_num_eq(sig_len, 64)):
                return acr_tls__ed25519_verify(x509publickey_key(cert_pub), ctx, sig)
            elif (al_num_eq(scheme, 1027) and al_eq(x509publickey_kind(cert_pub), sym("p256"))):
                return acr_tls__ecdsa_p256_verify(x509publickey_key(cert_pub), ctx, sig)
            elif (al_num_eq(scheme, 2052) and al_eq(x509publickey_kind(cert_pub), sym("rsa"))):
                return acr_tls__rsa_pss_sha256_verify(x509publickey_key(cert_pub), x509publickey_exponent(cert_pub), ctx, sig)
            else:
                return None

# Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
# in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
# Each complete message is hashed once, regardless of where records split or coalesce it.
# Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
# alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
# and peer the server leaf DER.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_flight(fd: int, hk: dict[str, str], tr: str, cfg: Tlsclientcfg, deadline: int, expected: int, seq: Word64, buf: str, pub: X509publickey, cipher: int, alpn: str, creq: str, peer: str, resumed: bool, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    allow_ccs = (
        al_bool(al_num_eq(expected, 8)) and
        (
            al_bool(al_num_eq(word64_hi(seq), 0)) and
            (al_bool(al_num_eq(word64_lo(seq), 0)) and al_equal(buf, ""))
        )
    )
    part = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs, rbuf, roff)
    if (part is None):
        return tls_abort(fd)
    else:
        msg = al_at(part, 0)
        rest = al_at(part, 1)
        next = al_at(part, 2)
        nb = al_at(part, 3)
        no = al_at(part, 4)
        if al_num_eq(expected, 8):
            ext = tls_ext_at(msg, 4)
            sel = (None if (ext is None) else tls_ee_alpn(ext, tlsclientcfg_alpn(cfg)))
            if ((sel is None) or (al_truthy(resumed) and (not al_equal(sel, alpn)))):
                return tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, (20 if al_truthy(resumed) else 1311), next, rest, pub, cipher, sel, creq, peer, resumed, nb, no)
        elif al_num_eq(al_at(msg, 0), 13):
            algs = tls_parse_cert_request(msg)
            if (algs is None):
                return tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 11, next, rest, pub, cipher, alpn, algs, peer, resumed, nb, no)
        elif al_num_eq(al_at(msg, 0), 11):
            require_ca = tlsclientcfg_require_ca(cfg)
            pin = tlsclientcfg_pin(cfg)
            ders0 = tls_extract_cert_chain(msg)
            ders = (None if ((ders0 is None) or (al_len(ders0) > tls_max_peer_chain())) else ders0)
            ed_key = (None if (ders is None) else tls_extract_cert_ed25519_pub(head(ders)))
            fast_key = (None if (ed_key is None) else make_x509publickey(sym("ed25519"), ed_key, 0))
            chain = (
                (None if (ders is None) else x509_parse_list(ders, None))
                if (al_truthy(require_ca) or (fast_key is None))
                else None
            )
            leaf = (None if (chain is None) else head(chain))
            key = (
                (None if (leaf is None) else x509certificate_public_key(leaf))
                if (fast_key is None)
                else fast_key
            )
            roots = (
                None
                if (not al_truthy(require_ca))
                else x509_parse_roots(acr_tls__acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None)
            )
            trusted = (
                True
                if (not al_truthy(require_ca))
                else (
                    acr_tls__x509_validate_chain(chain, roots, tlsclientcfg_sni(cfg), x509_now_seconds())
                    if (not (roots is None))
                    else None
                )
            )
            pinned = (
                True
                if al_equal(pin, "")
                else (
                    (
                        bytes_ct_eq(x509publickey_key(key), pin)
                        if al_eq(x509publickey_kind(key), sym("ed25519"))
                        else None
                    )
                    if (not (key is None))
                    else None
                )
            )
            if ((key is None) or (not al_truthy(trusted)) or (not al_truthy(pinned))):
                return tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 15, next, rest, key, cipher, alpn, creq, head(ders), resumed, nb, no)
        elif al_num_eq(expected, 15):
            if al_truthy(acr_tls__tls_verify_cv(msg, pub, tr, None, cipher)):
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 20, next, rest, pub, cipher, alpn, creq, peer, resumed, nb, no)
            else:
                return tls_abort(fd)
        elif al_num_eq(expected, 20):
            if (al_equal(rest, "") and
                al_truthy(tls_finished_ok(msg, hk.get(sym("s-hs")), tls_th(cipher, tr)))):
                return acr_tls__tls_client_send_finished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer, resumed, nb, no)
            else:
                return tls_abort(fd)
        else:
            return tls_abort(fd)

# Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_process_hs(fd: int, hk: dict[str, str], tr: str, cfg: Tlsclientcfg, deadline: int, cipher: int, resumed: bool, peer: str, ticket_alpn: str, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_client_flight(fd, hk, tr, cfg, deadline, 8, tls_seq_zero(), "", make_x509publickey(sym("none"), "", 0), cipher, ticket_alpn, "", peer, resumed, rbuf, roff)

# Install application traffic keys and secrets in non-moving SecretSlots only after expected Finished is verified.
# Live traffic keys (c-key, s-key) are cleared to "" on TLSConnection so zero GC copies of active AEAD keys persist.
# local
def acr_tls__tls_app_connection(fd: int, ak: dict[str, str], client: bool, cipher: int, alpn: str, peer: str, resumed: bool, res_secret: str, rbuf: str, roff: int) -> AcrTls__TLSConnection:
    cks = tls_slot_from_key(ak.get(sym("c-key")))
    sks = tls_slot_from_key(ak.get(sym("s-key")))
    css = secret_slot_from_bytes(ak.get(sym("c-ap")))
    sss = secret_slot_from_bytes(ak.get(sym("s-ap")))
    return acr_tls__make_tlsconnection(
        fd,
        client,
        "",
        ak.get(sym("c-iv")),
        "",
        ak.get(sym("s-iv")),
        tls_seq_zero(),
        tls_seq_zero(),
        ak.get(sym("c-ap")),
        ak.get(sym("s-ap")),
        acr_tls__make_tlsconnmeta(
            None,
            cipher,
            alpn,
            peer,
            rbuf,
            roff,
            0,
            0,
            resumed,
            res_secret,
            "",
            "",
            0,
            0,
            cks,
            sks,
            css,
            sss
        )
    )

# Send the client's second flight, then install application keys derived from the transcript through
# server Finished (tr) and resumption_master_secret through client Finished.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_send_finished(fd: int, hk: dict[str, str], cfg: Tlsclientcfg, tr: str, cipher: int, alpn: str, creq: str, peer: str, resumed: bool, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    kind = tlsclientcfg_key_kind(cfg)
    asked = al_bool((not al_equal(creq, "")))
    use_cert = (
        (
            tls_id_offered(creq, 2, tls_key_scheme(kind))
            if (not (tlsclientcfg_cert_chain(cfg) is None))
            else None
        )
        if al_truthy(asked)
        else None
    )
    cert_msg = ("" if (not al_truthy(asked)) else (tls_build_cert(tlsclientcfg_cert_chain(cfg)) if al_truthy(use_cert) else tls_build_cert(None)))
    tr2 = ((tr + cert_msg) if al_truthy(asked) else tr)
    tr_hash = tls_th(cipher, tr)
    cv = (
        acr_tls__tls_build_cv(tlsclientcfg_key(cfg), kind, tls_th(cipher, tr2), True, sys_random_bytes(32))
        if al_truthy(use_cert)
        else ""
    )
    if (cv is None):
        return tls_abort(fd)
    else:
        ck = hk.get(sym("c-key"))
        civ = hk.get(sym("c-iv"))
        fin_tr = ((tr2 + cv) if al_truthy(use_cert) else tr2)
        fin_hash = (tls_th(cipher, fin_tr) if al_truthy(asked) else tr_hash)
        fin = tls_build_finished(hk.get(sym("c-hs")), fin_hash)
        s1 = acr_tls__tls_write_hs(fd, ck, civ, tls_seq_zero(), cert_msg, 0)
        s2 = (None if (s1 is None) else acr_tls__tls_write_hs(fd, ck, civ, s1, cv, 0))
        s3 = (None if (s2 is None) else acr_tls__tls_write_hs(fd, ck, civ, s2, fin, 0))
        if (s3 is None):
            return tls_abort(fd)
        else:
            hs = hk.get(sym("hs-secret"))
            ak = tls13_derive_app_secrets(hs, tr_hash, cipher)
            rms = tls_psk_resumption_master(hs, tls_th(cipher, (fin_tr + fin)))
            return acr_tls__tls_app_connection(fd, ak, True, cipher, alpn, peer, resumed, rms, rbuf, roff)

# Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
# local
def acr_tls__tls_server_cfg(cert_der: str, seed: str) -> AcrTls__TLSServerCfg:
    return acr_tls__make_tlsservercfg(
        tls_build_cert([cert_der]),
        seed,
        sym("ed25519"),
        None,
        None,
        None,
        0,
        acr_tls__tls_server_groups_default(),
        "",
        0,
        "",
        tls_ee_cache(None)
    )

# Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519.
# local
def acr_tls__tls_server_groups_default() -> list[int]:
    return [tls_group_hybrid(), tls_group_x25519()]

# Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
# timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept(lfd: int, cert_der: str, priv_seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    fd = acr_tcp_accept(lfd, timeout_ms)
    if (fd is None):
        return None
    else:
        return acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))

# Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
# scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
# 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
# only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
# CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
# clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
# order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept_opts(lfd: int, cert_der: str, key: str, opts: dict[str, str]) -> AcrTls__TLSConnection | None:
    cfg = acr_tls__acr_tls_server_cfg_opts(cert_der, key, opts)
    timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000)
    if ((cfg is None) or (timeout < 0)):
        return None
    else:
        fd = acr_tcp_accept(lfd, timeout)
        if (fd is None):
            return None
        else:
            return acr_tls__tls_server_hs(fd, cfg, tls_deadline(timeout))

# Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
# client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
# for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_server_cfg_opts(cert_der: str, key: str, opts: dict[str, str]) -> AcrTls__TLSServerCfg | None:
    kind = tls_key_kind_opt(al_map_get_or(opts, sym("key-kind"), "ed25519"))
    alpn_s = al_map_get_or(opts, sym("alpn"), "")
    ca_arg = al_map_get_or(opts, sym("client-ca-pem"), "")
    roots = (
        None
        if al_equal(ca_arg, "")
        else x509_parse_roots(acr_tls__acr_tls_parse_pem(x509_load_ca_argument(ca_arg)), None)
    )
    required = tls_opt_flag(opts, sym("require-client-cert"))
    pref = tls_server_suite(al_map_get_or(opts, sym("cipher-pref"), ""))
    groups = tls_groups_opt(al_map_get_or(opts, sym("groups"), ""), acr_tls__tls_server_groups_default())
    timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000)
    tk_raw = al_map_get_or(opts, sym("ticket-key"), "")
    tk_on = (True if (not al_equal(tk_raw, "")) else tls_opt_flag(opts, sym("session-tickets")))
    tlife = tls_opt_ms(opts, sym("ticket-lifetime"), 3600)
    if (al_eq(kind, sym("none")) or
        (not al_num_eq(al_len(key), 32)) or
        (al_eq(kind, sym("p256")) and (not al_truthy(p256_scalar_ok(key)))) or
        al_equal(cert_der, "") or
        (not al_truthy(tls_alpn_csv_ok(alpn_s, 0))) or
        (pref < 0) or
        (timeout < 0) or
        (groups is None) or
        ((not al_equal(ca_arg, "")) and (roots is None)) or
        (al_truthy(required) and (roots is None)) or
        (al_truthy(tk_on) and ((tlife <= 0) or (tlife > 604800)))):
        return None
    else:
        tkey = ("" if ((not al_truthy(tk_on)) or (not (roots is None))) else (hmac_sha256(
            tls_psk_ticket_key_32(tk_raw),
            ("alien-tls13-server-scope-v2" + bytes_u32_be(tlife) + cert_der)
        ) if (not al_equal(tk_raw, "")) else sys_random_bytes(32)))
        alpn_list = tls_alpn_csv(alpn_s, 0, None)
        return acr_tls__make_tlsservercfg(
            tls_build_cert([cert_der]),
            ((key + acr_tls__ed25519_pubkey(key)) if al_eq(kind, sym("ed25519")) else key),
            kind,
            alpn_list,
            roots,
            required,
            pref,
            groups,
            tkey,
            tlife,
            ("" if (roots is None) else tls_build_cert_request()),
            tls_ee_cache(alpn_list)
        )

# A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
# acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
# local
def acr_tls__tls_server_key_ok(cfg: AcrTls__TLSServerCfg) -> bool:
    n = al_len(acr_tls__tlsservercfg_key(cfg))
    return (
        al_bool(al_num_eq(n, 32)) or
        (al_bool(al_num_eq(n, 64)) and al_eq(acr_tls__tlsservercfg_key_kind(cfg), sym("ed25519")))
    )

# Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
# accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
# A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
# With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
# On failure the socket is closed and nil returned.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept_fd_opts(fd: int, cfg: AcrTls__TLSServerCfg, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_server_hs(fd, cfg, tls_deadline(timeout_ms))

# Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
# configured one if offered), provided it offers this key's signature scheme and, when both sides list
# ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
# local
def acr_tls__tls_server_pick(hello: Tlshello, cfg: AcrTls__TLSServerCfg) -> int:
    suites = al_at(hello, 2)
    pref = acr_tls__tlsservercfg_cipher_pref(cfg)
    cipher = (head(suites) if al_num_eq(pref, 0) else (pref if al_truthy(i64_member(pref, suites)) else 0))
    salpn = acr_tls__tlsservercfg_alpn(cfg)
    calpn = al_at(hello, 3)
    if (al_num_eq(cipher, 0) or
        (not al_truthy(tls_id_offered(al_at(hello, 4), 2, tls_key_scheme(acr_tls__tlsservercfg_key_kind(cfg)))))):
        return 0
    elif ((not (salpn is None)) and
        (not (calpn is None)) and
        al_equal(tls_alpn_select(salpn, calpn), "")):
        return 0
    else:
        return cipher

# Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
# so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
# the socket is closed and nil returned.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept_fd(fd: int, cert_der: str, priv_seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))

# Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
# enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hs(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int) -> AcrTls__TLSConnection | None:
    rec = acr_tls__tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, None, "", 0)
    if ((rec is None) or
        (not al_equal(al_at(rec, 1), "")) or
        (al_len(acr_tls__tlsservercfg_cert_msg(cfg)) > 262144) or
        (not al_truthy(acr_tls__tls_server_key_ok(cfg)))):
        return tls_abort(fd)
    else:
        ch = al_at(rec, 0)
        nb = al_at(rec, 3)
        no = al_at(rec, 4)
        hello = tls_parse_client_hello(ch)
        if (hello is None):
            return tls_abort(fd)
        else:
            cipher = acr_tls__tls_server_pick(hello, cfg)
            kx = tls_group_with_share(hello, acr_tls__tlsservercfg_groups(cfg))
            retry = (tls_group_supported(hello, acr_tls__tlsservercfg_groups(cfg)) if (kx is None) else None)
            rgroup = (0 if (retry is None) else head(retry))
            if (al_num_eq(cipher, 0) or ((kx is None) and al_num_eq(rgroup, 0))):
                return tls_abort(fd)
            elif (kx is None):
                return acr_tls__tls_server_retry(fd, cfg, deadline, ch, hello, cipher, rgroup, nb, no)
            else:
                return acr_tls__tls_server_hello(fd, cfg, deadline, "", ch, hello, cipher, None, kx, nb, no)

# Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_retry(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, ch1: str, hello1: Tlshello, cipher: int, group: int, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    sid = al_at(hello1, 1)
    hrr = tls_build_hrr(sid, cipher, group)
    sent = acr_tls__tls_write_server_plain(fd, deadline, hrr, al_bool((not al_equal(sid, ""))))
    rec = (
        acr_tls__tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, True, rbuf, roff)
        if al_truthy(sent)
        else None
    )
    if ((rec is None) or (not al_equal(al_at(rec, 1), ""))):
        return tls_abort(fd)
    else:
        ch2 = al_at(rec, 0)
        hello = tls_parse_client_hello(ch2)
        if (hello is None):
            return tls_abort(fd)
        elif (al_equal(tls_hello_share(hello, group), "") or
            (not al_equal(al_at(hello, 1), sid)) or
            al_num_eq(acr_tls__tls_server_pick(hello, cfg), 0) or
            (not al_truthy(i64_member(cipher, al_at(hello, 2))))):
            return tls_abort(fd)
        else:
            return acr_tls__tls_server_hello(fd, cfg, deadline, (bytes_byte(254) + bytes_u24_be(tls_cipher_hash_len(cipher)) + tls_th(cipher, ch1) + hrr), ch2, hello, cipher, True, cons(group, tls_hello_share(hello, group)), al_at(rec, 3), al_at(rec, 4))

# Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share.
# local
def acr_tls__tls_server_kex(kx: tuple[int, str], priv: str, kem_rnd: str) -> tuple[str, str] | None:
    if al_num_eq(kx[0], tls_group_hybrid()):
        return tls_kem_server_encaps(kx[1], al_sub(kem_rnd, 0, 32), priv)
    else:
        shared = acr_tls__tls_shared_secret(priv, kx[1])
        if (shared is None):
            return None
        else:
            return cons(acr_tls__x25519_base(priv), shared)

# Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder.
# local
# !caps: !io
def acr_tls__tls_server_try_psk(cfg: AcrTls__TLSServerCfg, hrr_pfx: str, ch: str, cipher: int, alpn: str) -> P:
    tkey = acr_tls__tlsservercfg_ticket_key(cfg)
    if al_equal(tkey, ""):
        result = None
    else:
        info = tls_ch_psk_info(ch)
        if ((not al_truthy(head(info))) or al_equal(tail(info), "")):
            result = None
        else:
            ch_psk = tls_psk_parse_ch_ext(ch, tail(info))
            if (ch_psk is None):
                result = None
            else:
                result = tls_psk_select_identity(
                    ch_psk,
                    ch,
                    hrr_pfx,
                    tkey,
                    cipher,
                    alpn,
                    acr_tls__tlsservercfg_require_client(cfg),
                    x509_now_seconds()
                )
    assert al_truthy(pair(i64, tlsserverticket)), "ensures"
    return result

# Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
# Certificate and other static messages are cached in the profile. Nil when signing fails.
# local
# !caps: !fs-ro
def acr_tls__tls_server_auth_transcript(cfg: AcrTls__TLSServerCfg, tr: str, cipher: int, alpn: str, resumed: bool) -> str | None:
    ee = tls_ee_cache_get(acr_tls__tlsservercfg_ee_cache(cfg), alpn)
    if al_truthy(resumed):
        return (tr + ee)
    else:
        tr1 = (tr + ee + acr_tls__tlsservercfg_cert_request_msg(cfg) + acr_tls__tlsservercfg_cert_msg(cfg))
        cv = acr_tls__tls_build_cv(acr_tls__tlsservercfg_key(cfg), acr_tls__tlsservercfg_key_kind(cfg), tls_th(cipher, tr1), None, sys_random_bytes(32))
        if (cv is None):
            return None
        else:
            return (tr1 + cv)

# Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
# On full handshakes, write ServerHello before signing so client key exchange overlaps server signing;
# on PSK resumptions (no signing), coalesce ServerHello + EncryptedExtensions + Finished into one socket write.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hello(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, hrr_pfx: str, ch: str, hello: Tlshello, cipher: int, ccs_sent: bool, kx: tuple[int, str], rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    rnd = acr_tls__tls_rand_set("", al_bool(al_num_eq(kx[0], tls_group_hybrid())))
    ks = acr_tls__tls_server_kex(kx, al_at(rnd, 0), al_at(rnd, 2))
    sid = al_at(hello, 1)
    if (ks is None):
        return tls_abort(fd)
    else:
        alpn = tls_alpn_select(acr_tls__tlsservercfg_alpn(cfg), al_at(hello, 3))
        psk_sel = acr_tls__tls_server_try_psk(cfg, hrr_pfx, ch, cipher, alpn)
        psk_idx = (-1 if (psk_sel is None) else head(psk_sel))
        if ((not (psk_sel is None)) and (psk_idx < 0)):
            return tls_abort(fd)
        else:
            sh = tls_build_server_hello_psk(al_at(rnd, 1), kx[0], head(ks), sid, cipher, psk_idx)
            sh_wire = acr_tls__tls_frame_server_plain(sh, (al_bool((not al_truthy(ccs_sent))) and al_bool((not al_equal(sid, "")))))
            if (sh_wire is None):
                return tls_abort(fd)
            elif (not (psk_sel is None)):
                return acr_tls__tls_server_encrypted_flight(fd, cfg, deadline, (hrr_pfx + ch + sh), tail(ks), cipher, alpn, psk_sel, sh_wire, rbuf, roff)
            elif (not al_truthy(acr_tls__tls_write_server_flight(fd, deadline, sh_wire))):
                return tls_abort(fd)
            else:
                return acr_tls__tls_server_encrypted_flight(fd, cfg, deadline, (hrr_pfx + ch + sh), tail(ks), cipher, alpn, None, "", rbuf, roff)

# Seal the full or resumed flight before writing (coalescing sh-pfx on PSK resumption), then read the peer's flight.
# Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_encrypted_flight(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, tr: str, shared: str, cipher: int, alpn: str, psk_sel: tuple[int, Tlsserverticket] | None, sh_pfx: str, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    psk = ("" if (psk_sel is None) else tlsserverticket_psk(tail(psk_sel)))
    hk = tls_psk_derive_hs_secrets(psk, shared, tls_th(cipher, tr), cipher)
    auth = acr_tls__tls_server_auth_transcript(cfg, tr, cipher, alpn, al_bool((not (psk_sel is None))))
    if (auth is None):
        return tls_abort(fd)
    else:
        tr_fin = (auth + tls_build_finished(hk.get(sym("s-hs")), tls_th(cipher, auth)))
        wire0 = acr_tls__tls_seal_server_flight(hk, tr_fin, al_len(tr))
        wire = (None if (wire0 is None) else (wire0 if al_num_eq(al_len(sh_pfx), 0) else (sh_pfx + wire0)))
        if ((wire is None) or (not al_truthy(acr_tls__tls_write_server_flight(fd, deadline, wire)))):
            return tls_abort(fd)
        elif (psk_sel is None):
            return acr_tls__tls_server_read_fin(fd, cfg, hk, tr_fin, deadline, cipher, alpn, rbuf, roff)
        else:
            return acr_tls__tls_server_client_fin(fd, cfg, hk, tr_fin, tr_fin, deadline, tls_seq_zero(), "", True, cipher, alpn, tlsserverticket_peer_cert(tail(psk_sel)), True, rbuf, roff)

# Read the client's second flight. Without client authentication only Finished is expected; otherwise
# Certificate comes first, and an empty one is accepted only when a client certificate is optional.
# tr runs through server Finished and keys the application secrets.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_read_fin(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cipher: int, alpn: str, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    if (acr_tls__tlsservercfg_client_roots(cfg) is None):
        return acr_tls__tls_server_client_fin(fd, cfg, hk, tr, tr, deadline, tls_seq_zero(), "", True, cipher, alpn, "", None, rbuf, roff)
    else:
        cm = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tls_seq_zero(), "", 11, True, rbuf, roff)
        if (cm is None):
            return tls_abort(fd)
        elif al_truthy(tls_empty_cert_msg(al_at(cm, 0))):
            if al_truthy(acr_tls__tlsservercfg_require_client(cfg)):
                return tls_abort(fd)
            else:
                return acr_tls__tls_server_client_fin(fd, cfg, hk, tr, (tr + al_at(cm, 0)), deadline, al_at(cm, 2), al_at(cm, 1), None, cipher, alpn, "", None, al_at(cm, 3), al_at(cm, 4))
        else:
            return acr_tls__tls_server_client_cert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)

# Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
# CertificateVerify must sign the transcript through that Certificate with the client context.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_client_cert(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cm: AcrTls__TLSBufHs, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
    msg = al_at(cm, 0)
    ders = tls_extract_cert_chain(msg)
    chain = (
        None
        if ((ders is None) or (al_len(ders) > tls_max_client_chain()))
        else x509_parse_list(ders, None)
    )
    trusted = (
        acr_tls__x509_validate_client_chain(chain, acr_tls__tlsservercfg_client_roots(cfg), x509_now_seconds())
        if (not (chain is None))
        else None
    )
    if (not al_truthy(trusted)):
        return tls_abort(fd)
    else:
        tr2 = (tr + msg)
        cv = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2), al_at(cm, 1), 15, None, al_at(cm, 3), al_at(cm, 4))
        if ((cv is None) or
            (not al_truthy(acr_tls__tls_verify_cv(al_at(cv, 0), x509certificate_public_key(head(chain)), tr2, True, cipher)))):
            return tls_abort(fd)
        else:
            return acr_tls__tls_server_client_fin(fd, cfg, hk, tr, (tr2 + al_at(cv, 0)), deadline, al_at(cv, 2), al_at(cv, 1), None, cipher, alpn, head(ders), None, al_at(cv, 3), al_at(cv, 4))

# Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_emit_ticket(conn: AcrTls__TLSConnection, cfg: AcrTls__TLSServerCfg, rms: str, cipher: int, alpn: str, peer: str) -> AcrTls__TLSConnection | None:
    tkey = acr_tls__tlsservercfg_ticket_key(cfg)
    if al_equal(tkey, ""):
        return conn
    else:
        rnd = sys_random_bytes(24)
        tnonce = al_sub(rnd, 0, 8)
        age_add = bytes_u32be_at(rnd, 8)
        nonce12 = al_sub(rnd, 12, 24)
        life = acr_tls__tlsservercfg_ticket_lifetime(cfg)
        psk = tls_psk_from_nonce(rms, tnonce)
        stkt = make_tlsserverticket(cipher, x509_now_seconds(), life, age_add, psk, alpn, peer)
        blob = tls_psk_seal_server_ticket(tkey, nonce12, stkt)
        nst = tls_psk_build_nst(life, age_add, tnonce, blob)
        rec = acr_tls__tls_seal_tx(conn, 22, nst)
        ok = (None if (rec is None) else acr_tcp_write(acr_tls__tlsconnection_fd(conn), rec, 10000))
        if (ok is None):
            return acr_tls__tls_abort_conn_bang(conn)
        else:
            return acr_tls__tls_update_seq(conn, None, tls_seq_next(acr_tls__tlsconnection_s_seq(conn)))

# Verify the reassembled client Finished over ftr (the transcript through the client's last message),
# then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_client_fin(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, ftr: str, deadline: int, seq: Word64, buf: str, allow_ccs: bool, cipher: int, alpn: str, peer: str, resumed: bool, rbuf: str, roff: int) -> AcrTls__TLSConnection | None:
    fin = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20, allow_ccs, rbuf, roff)
    if ((fin is None) or (not al_equal(al_at(fin, 1), ""))):
        return tls_abort(fd)
    else:
        fin_hash = tls_th(cipher, ftr)
        if (not al_truthy(tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), fin_hash))):
            return tls_abort(fd)
        else:
            hs = hk.get(sym("hs-secret"))
            app_hash = (fin_hash if al_eq(tr, ftr) else tls_th(cipher, tr))
            ak = tls13_derive_app_secrets(hs, app_hash, cipher)
            rms = tls_psk_resumption_master(hs, tls_th(cipher, (ftr + al_at(fin, 0))))
            conn = acr_tls__tls_app_connection(fd, ak, None, cipher, alpn, peer, resumed, rms, al_at(fin, 3), al_at(fin, 4))
            return acr_tls__tls_server_emit_ticket(conn, cfg, rms, cipher, alpn, peer)

# Whether this side still owes the peer its own KeyUpdate.
# local
def acr_tls__tls_update_owed(c: AcrTls__TLSConnection) -> bool:
    return acr_tls__tlsconnmeta_update_owed(acr_tls__tlsconnection_meta(c))

# Copy the state with one direction's traffic secret, key, IV and sequence replaced.
# local
def acr_tls__tls_set_dir(c: AcrTls__TLSConnection, client_dir: bool, secret: str, key: str, iv: str, seq: Word64, owed: bool) -> AcrTls__TLSConnection:
    return acr_tls__make_tlsconnection(
        acr_tls__tlsconnection_fd(c),
        acr_tls__tlsconnection_client(c),
        (key if al_truthy(client_dir) else acr_tls__tlsconnection_c_key(c)),
        (iv if al_truthy(client_dir) else acr_tls__tlsconnection_c_iv(c)),
        (acr_tls__tlsconnection_s_key(c) if al_truthy(client_dir) else key),
        (acr_tls__tlsconnection_s_iv(c) if al_truthy(client_dir) else iv),
        (seq if al_truthy(client_dir) else acr_tls__tlsconnection_c_seq(c)),
        (acr_tls__tlsconnection_s_seq(c) if al_truthy(client_dir) else seq),
        (secret if al_truthy(client_dir) else acr_tls__tlsconnection_c_secret(c)),
        (acr_tls__tlsconnection_s_secret(c) if al_truthy(client_dir) else secret),
        acr_tls__tlsconnmeta_with_update_owed(acr_tls__tlsconnection_meta(c), owed)
    )

# Copy the state with one current direction's record sequence advanced.
# local
def acr_tls__tls_update_seq(c: AcrTls__TLSConnection, client_dir: bool, seq: Word64) -> AcrTls__TLSConnection:
    return acr_tls__tls_set_dir(c, client_dir, (
        acr_tls__tlsconnection_c_secret(c)
        if al_truthy(client_dir)
        else acr_tls__tlsconnection_s_secret(c)
    ), (acr_tls__tlsconnection_c_key(c) if al_truthy(client_dir) else acr_tls__tlsconnection_s_key(c)), (acr_tls__tlsconnection_c_iv(c) if al_truthy(client_dir) else acr_tls__tlsconnection_s_iv(c)), seq, acr_tls__tls_update_owed(c))

# RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
# restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
# When live SecretSlots are installed, derives next secret/key/IV SecretSlot -> SecretSlot and wipes old slots.
# local
def acr_tls__tls_rotate(c: AcrTls__TLSConnection, client_dir: bool, owed: bool) -> AcrTls__TLSConnection:
    m = acr_tls__tlsconnection_meta(c)
    ks = (
        acr_tls__tlsconnmeta_c_key_slot(m)
        if al_truthy(client_dir)
        else acr_tls__tlsconnmeta_s_key_slot(m)
    )
    ss = (
        acr_tls__tlsconnmeta_c_sec_slot(m)
        if al_truthy(client_dir)
        else acr_tls__tlsconnmeta_s_sec_slot(m)
    )
    if (ss > 0):
        nx = tls_slot_next_traffic(acr_tls__tlsconnmeta_cipher(m), ss, ks)
        m1 = acr_tls__tlsconnmeta_with_update_owed(m, owed)
        m2 = (
            acr_tls__tlsconnmeta_with_c_sec_slot(
                acr_tls__tlsconnmeta_with_c_key_slot(m1, al_at(nx, 1)),
                al_at(nx, 0)
            )
            if al_truthy(client_dir)
            else acr_tls__tlsconnmeta_with_s_sec_slot(
                acr_tls__tlsconnmeta_with_s_key_slot(m1, al_at(nx, 1)),
                al_at(nx, 0)
            )
        )
        return acr_tls__make_tlsconnection(
            acr_tls__tlsconnection_fd(c),
            acr_tls__tlsconnection_client(c),
            ("" if al_truthy(client_dir) else acr_tls__tlsconnection_c_key(c)),
            (al_at(nx, 2) if al_truthy(client_dir) else acr_tls__tlsconnection_c_iv(c)),
            (acr_tls__tlsconnection_s_key(c) if al_truthy(client_dir) else ""),
            (acr_tls__tlsconnection_s_iv(c) if al_truthy(client_dir) else al_at(nx, 2)),
            (tls_seq_zero() if al_truthy(client_dir) else acr_tls__tlsconnection_c_seq(c)),
            (acr_tls__tlsconnection_s_seq(c) if al_truthy(client_dir) else tls_seq_zero()),
            ("" if al_truthy(client_dir) else acr_tls__tlsconnection_c_secret(c)),
            (acr_tls__tlsconnection_s_secret(c) if al_truthy(client_dir) else ""),
            m2
        )
    else:
        nx = tls_next_traffic(
            (
                acr_tls__tlsconnection_c_secret(c)
                if al_truthy(client_dir)
                else acr_tls__tlsconnection_s_secret(c)
            ),
            (acr_tls__tlsconnection_c_key(c) if al_truthy(client_dir) else acr_tls__tlsconnection_s_key(c))
        )
        return acr_tls__tls_set_dir(c, client_dir, al_at(nx, 0), al_at(nx, 1), al_at(nx, 2), tls_seq_zero(), owed)

# This endpoint's write sequence (the client direction for a client).
# local
def acr_tls__tls_write_seq(c: AcrTls__TLSConnection) -> Word64:
    if al_truthy(acr_tls__tlsconnection_client(c)):
        return acr_tls__tlsconnection_c_seq(c)
    else:
        return acr_tls__tlsconnection_s_seq(c)

# Spend the complete original state before any key use, or the matching direction after duplex handoff.
# No consumed epoch is rolled back, even if the operation does not return to its caller.
# local
# !caps: !io
def acr_tls__tls_claim(c: AcrTls__TLSConnection, dir: int, retire: bool) -> AcrTls__TLSConnection | None:
    m = acr_tls__tlsconnection_meta(c)
    e = acr_tls__tlsconnmeta_epoch(m)
    lane = acr_tls__tlsconnmeta_lane(m)
    next = (-1 if (al_truthy(retire) or al_num_eq(e, 1152921504606846975) or al_num_eq(e, -1152921504606846976)) else (al_wrap((e - 1)) if al_num_eq(lane, 1) else al_wrap((e + 1))))
    if (((not al_num_eq(lane, 0)) and (not al_num_eq(lane, dir))) or
        (not al_truthy(acr_tcp_owner_cas(acr_tls__tlsconnection_fd(c), lane, e, next)))):
        return None
    elif ((not al_truthy(retire)) and al_num_eq(next, -1)):
        return acr_tls__tls_abort_conn_bang(c)
    else:
        return acr_tls__tlsconnection_with_meta(c, acr_tls__tlsconnmeta_with_epoch(m, next))

# Effective key-length tag for record budget checks (16 AES-128, 33 AES-256, 32 ChaCha20).
# local
def acr_tls__tls_dir_klen(c: AcrTls__TLSConnection, client_dir: bool) -> int:
    m = acr_tls__tlsconnection_meta(c)
    sl = (
        acr_tls__tlsconnmeta_c_key_slot(m)
        if al_truthy(client_dir)
        else acr_tls__tlsconnmeta_s_key_slot(m)
    )
    if (sl > 0):
        return tls_slot_klen_tag(acr_tls__tlsconnmeta_cipher(m))
    else:
        return al_len((acr_tls__tlsconnection_c_key(c) if al_truthy(client_dir) else acr_tls__tlsconnection_s_key(c)))

# Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted).
# local
def acr_tls__tls_seal_tx(c: AcrTls__TLSConnection, ct: int, body: str) -> str | None:
    client = acr_tls__tlsconnection_client(c)
    m = acr_tls__tlsconnection_meta(c)
    sl = (
        acr_tls__tlsconnmeta_c_key_slot(m)
        if al_truthy(client)
        else acr_tls__tlsconnmeta_s_key_slot(m)
    )
    seq = acr_tls__tls_write_seq(c)
    iv = (acr_tls__tlsconnection_c_iv(c) if al_truthy(client) else acr_tls__tlsconnection_s_iv(c))
    if (tls_seq_count(seq) >= tls_record_limit(acr_tls__tls_dir_klen(c, client), None)):
        return None
    elif (sl > 0):
        return acr_tls__tls_seal_slot(acr_tls__tlsconnmeta_cipher(m), sl, iv, seq, ct, body)
    else:
        return acr_tls__tls_seal((acr_tls__tlsconnection_c_key(c) if al_truthy(client) else acr_tls__tlsconnection_s_key(c)), iv, seq, ct, body)

# True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget.
# local
def acr_tls__tls_tx_at_limit(c: AcrTls__TLSConnection) -> bool:
    return al_bool((tls_seq_count(acr_tls__tls_write_seq(c)) >= al_wrap((tls_record_limit(acr_tls__tls_dir_klen(c, acr_tls__tlsconnection_client(c)), None) - 1))))

# Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
# returning (next state . sealed record); sending it settles any owed update.
# local
def acr_tls__tls_seal_ku(c: AcrTls__TLSConnection, request: bool) -> tuple[AcrTls__TLSConnection, str] | None:
    rec = acr_tls__tls_seal_tx(c, 22, (bytes_byte(24) + bytes_u24_be(1) + bytes_byte((1 if al_truthy(request) else 0))))
    if (rec is None):
        return None
    else:
        return cons(acr_tls__tls_rotate(c, acr_tls__tlsconnection_client(c), None), rec)

# Flush the already sealed pending batch before deadline (absolute monotonic ns, or < 0 for the default
# 10 s per-batch budget). ACR resumes short sends from the exact offset in this string; nil means the
# offset is no longer available to TLS and this batch must never be retried.
# local
# !caps: !io
def acr_tls__tls_flush(c: AcrTls__TLSConnection, acc: list[str], deadline: int) -> bool:
    return (
        True
        if (acc is None)
        else (
            lambda left:
                (
                    (
                        lambda pending:
                            al_equal(acr_tcp_write_opt(acr_tls__tlsconnection_fd(c), pending, (10000 if (left < 0) else left)), al_len(pending))
                    )((head(acc) if (tail(acc) is None) else bytes_concat(reverse(acc))))
                    if (not al_num_eq(left, 0))
                    else None
                )
        )(tls_ms_left(deadline))
    )

# Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
# most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
# exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
# local
def acr_tls__tls_seal_batch(c: AcrTls__TLSConnection, data: str, off: int, acc: list[str], n: int) -> tuple[AcrTls__TLSConnection, int, list[str]] | None:
    if (n >= 4):
        return [c, off, acc]
    elif (al_truthy(acr_tls__tls_update_owed(c)) or
        ((off < al_len(data)) and al_truthy(acr_tls__tls_tx_at_limit(c)))):
        ku = acr_tls__tls_seal_ku(c, None)
        if (ku is None):
            return None
        else:
            return acr_tls__tls_seal_batch(head(ku), data, off, cons(tail(ku), acc), al_wrap((n + 1)))
    elif (off < al_len(data)):
        end = tls_chunk_end(data, off)
        rec = acr_tls__tls_seal_tx(c, 23, al_sub(data, off, end))
        if (rec is None):
            return None
        else:
            return acr_tls__tls_seal_batch(acr_tls__tls_update_seq(c, acr_tls__tlsconnection_client(c), tls_seq_next(acr_tls__tls_write_seq(c))), data, end, cons(rec, acc), al_wrap((n + 1)))
    else:
        return [c, off, acc]

# Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
# these sequence numbers; a failed write is terminal (wiping all slots on c and any rotated successor before closing).
# local
# !caps: !io
def acr_tls__tls_write_loop(c: AcrTls__TLSConnection, data: str, off: int, deadline: int) -> AcrTls__TLSConnection | None:
    b = acr_tls__tls_seal_batch(c, data, off, None, 0)
    if (b is None):
        return acr_tls__tls_abort_conn_bang(c)
    elif (not al_truthy(acr_tls__tls_flush(c, al_at(b, 2), deadline))):
        acr_tls__tls_wipe_conn_slots_bang(al_at(b, 0))
        return acr_tls__tls_abort_conn_bang(c)
    elif (al_at(b, 1) >= al_len(data)):
        return al_at(b, 0)
    else:
        return acr_tls__tls_write_loop(al_at(b, 0), data, al_at(b, 1), deadline)

# Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
# record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
# handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
# !caps: !io
def acr_tls__acr_tls_write(conn: AcrTls__TLSConnection, data: str) -> AcrTls__TLSConnection | None:
    c = acr_tls__tls_claim(conn, 1, None)
    if (c is None):
        return None
    else:
        return acr_tls__tls_write_loop(c, data, 0, -1)

# Write application data bounded by one absolute monotonic deadline (sys-time-ns / acr-monotonic-ns); a
# deadline <= 0 or already reached fails closed instead of waiting indefinitely. Use only the returned state:
# nil for a stale or handed-off state leaves the socket alone, otherwise nil is terminal and closes the socket.
# !caps: !io
def acr_tls__acr_tls_write_deadline(conn: AcrTls__TLSConnection, data: str, deadline_ns: int) -> AcrTls__TLSConnection | None:
    c = acr_tls__tls_claim(conn, 1, None)
    if (c is None):
        return None
    elif ((deadline_ns <= 0) or al_num_eq(tls_ms_left(deadline_ns), 0)):
        return acr_tls__tls_abort_conn_bang(c)
    else:
        return acr_tls__tls_write_loop(c, data, 0, deadline_ns)

# Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
# Use only the returned state; nil as for acr-tls-write.
# !caps: !io
def acr_tls__acr_tls_key_update(conn: AcrTls__TLSConnection, request_peer: bool) -> AcrTls__TLSConnection | None:
    c = acr_tls__tls_claim(conn, 1, None)
    if (c is None):
        return None
    else:
        ku = acr_tls__tls_seal_ku(c, request_peer)
        if (ku is None):
            return acr_tls__tls_abort_conn_bang(c)
        elif al_truthy(acr_tls__tls_flush(c, [tail(ku)], -1)):
            return head(ku)
        else:
            acr_tls__tls_wipe_conn_slots_bang(head(ku))
            return acr_tls__tls_abort_conn_bang(c)

# Atomically retire both directions of the original socket owner. A stale handoff has no side effects.
# !caps: !io
def acr_tls__acr_tls_handoff(conn: AcrTls__TLSConnection) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_claim(conn, 0, True)

# Consume the original state and create write-only and read-only owners for the WSS actor pair.
# One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
# Each lane receives strictly its own direction's SecretSlots (zeroing the peer lane's slots) so wipes never race.
# !caps: !io
def acr_tls__acr_tls_handoff_duplex(conn: AcrTls__TLSConnection) -> tuple[AcrTls__TLSConnection, AcrTls__TLSConnection] | None:
    m = acr_tls__tlsconnection_meta(conn)
    if (al_num_eq(acr_tls__tlsconnmeta_lane(m), 0) and
        al_truthy(acr_tcp_owner_cas(acr_tls__tlsconnection_fd(conn), 0, acr_tls__tlsconnmeta_epoch(m), -2))):
        cli = acr_tls__tlsconnection_client(conn)
        m_tx0 = (
            acr_tls__tlsconnmeta_with_s_sec_slot(acr_tls__tlsconnmeta_with_s_key_slot(m, 0), 0)
            if al_truthy(cli)
            else acr_tls__tlsconnmeta_with_c_sec_slot(acr_tls__tlsconnmeta_with_c_key_slot(m, 0), 0)
        )
        m_rx0 = (
            acr_tls__tlsconnmeta_with_c_sec_slot(acr_tls__tlsconnmeta_with_c_key_slot(m, 0), 0)
            if al_truthy(cli)
            else acr_tls__tlsconnmeta_with_s_sec_slot(acr_tls__tlsconnmeta_with_s_key_slot(m, 0), 0)
        )
        return cons(
            acr_tls__tlsconnection_with_meta(
                conn,
                acr_tls__tlsconnmeta_with_epoch(acr_tls__tlsconnmeta_with_lane(m_tx0, 1), -2)
            ),
            acr_tls__tlsconnection_with_meta(
                conn,
                acr_tls__tlsconnmeta_with_update_owed(
                    acr_tls__tlsconnmeta_with_epoch(acr_tls__tlsconnmeta_with_lane(m_rx0, 2), 0),
                    None
                )
            )
        )
    else:
        return None

# Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget).
# local
def acr_tls__tls_rx_budget_ok(seq: Word64, rkey: str) -> bool:
    return (
        al_bool((tls_seq_count(seq) < tls_record_limit(al_len(rkey), True)))
        if al_truthy(tls_seq_ok(seq))
        else None
    )

# One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
# data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
# and a receive sequence at its budget is refused.
# local
def acr_tls__tls_limit_self_check() -> bool:
    k = zero_bytes(16)
    iv = zero_bytes(12)
    sec = zero_bytes(32)
    lim = tls_record_limit(16, None)
    seq = make_word64(0, al_wrap((lim - 1)))
    conn = acr_tls__make_tlsconnection(
        -1,
        True,
        k,
        iv,
        k,
        iv,
        seq,
        tls_seq_zero(),
        sec,
        sec,
        acr_tls__make_tlsconnmeta(None, 4865, "", "", "", 0, 0, 0, None, "", "", "", 0, 0, 0, 0, 0, 0)
    )
    b = acr_tls__tls_seal_batch(conn, "hi", 0, None, 0)
    recs = (None if (b is None) else reverse(al_at(b, 2)))
    ku = (
        None
        if (recs is None)
        else acr_tls__tls_aead_decrypt(k, tls_nonce(iv, seq), al_sub(head(recs), 0, 5), al_sub(head(recs), 5, al_len(head(recs))))
    )
    b2 = acr_tls__tls_seal_batch(acr_tls__tls_update_seq(conn, True, make_word64(0, al_wrap((lim - 2)))), "hi", 0, None, 0)
    ck = zero_bytes(32)
    cc = acr_tls__make_tlsconnection(
        -1,
        True,
        ck,
        iv,
        ck,
        iv,
        make_word64(15, 4294967294),
        tls_seq_zero(),
        sec,
        sec,
        acr_tls__make_tlsconnmeta(None, 4867, "", "", "", 0, 0, 0, None, "", "", "", 0, 0, 0, 0, 0, 0)
    )
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    al_bool((not al_truthy(acr_tls__tls_rx_budget_ok(make_word64(0, tls_record_limit(16, True)), k)))) and
                                                    al_bool((not al_truthy(acr_tls__tls_rx_budget_ok(make_word64(16, 0), ck))))
                                                )
                                                if al_truthy(acr_tls__tls_rx_budget_ok(make_word64(0, al_wrap((tls_record_limit(16, True) - 1))), k))
                                                else None
                                            )
                                            if al_truthy(acr_tls__tls_tx_at_limit(acr_tls__tls_update_seq(cc, True, make_word64(15, 4294967295))))
                                            else None
                                        )
                                        if (not al_truthy(acr_tls__tls_tx_at_limit(cc)))
                                        else None
                                    )
                                    if al_truthy(acr_tls__tls_scrubbed_p(acr_tls__acr_tls_scrub(conn)))
                                    else None
                                )
                                if al_num_eq(al_len(al_at(b2, 2)), 1)
                                else None
                            )
                            if (not (b2 is None))
                            else None
                        )
                        if al_equal(word64_be(acr_tls__tlsconnection_c_seq(al_at(b, 0))), word64_be(make_word64(0, 1)))
                        else None
                    )
                    if al_equal(acr_tls__tlsconnection_c_secret(al_at(b, 0)), acr_tls__hkdf_expand_label(sec, "traffic upd", "", 32))
                    else None
                )
                if al_equal(ku, (bytes_byte(24) + bytes_u24_be(1) + bytes_byte(0) + bytes_byte(22)))
                else None
            )
            if al_num_eq(al_len(recs), 2)
            else None
        )
        if (not (b is None))
        else None
    )

# Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff).
def acr_tls__acr_tls_read_ahead(conn: AcrTls__TLSConnection) -> str:
    m = acr_tls__tlsconnection_meta(conn)
    b = acr_tls__tlsconnmeta_rbuf(m)
    return al_sub(b, acr_tls__tlsconnmeta_roff(m), al_len(b))

# RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
# receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
def acr_tls__acr_tls_record_limit(key_len: int, rx: bool) -> int:
    return tls_record_limit(key_len, rx)

# Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800).
# local
def acr_tls__tls_ph_capture_ticket(c: AcrTls__TLSConnection, m: str, now_ns: int) -> AcrTls__TLSConnection | None:
    if (not al_truthy(tls_ticket_ok(m))):
        return None
    else:
        life = bytes_u32be_at(m, 4)
        if (life > tls_psk_max_lifetime()):
            return None
        else:
            meta = acr_tls__tlsconnection_meta(c)
            rms = acr_tls__tlsconnmeta_res_secret(meta)
            recv_sec = acr_tls__tls_anchored_now_sec(acr_tls__tlsconnmeta_ticket_epoch(meta), acr_tls__tlsconnmeta_ticket_base_ns(meta), now_ns)
            if (al_equal(rms, "") or (recv_sec <= 0)):
                return c
            else:
                tkt = tls_psk_parse_nst(
                    m,
                    rms,
                    acr_tls__tlsconnmeta_cipher(meta),
                    acr_tls__tlsconnmeta_alpn(meta),
                    acr_tls__tlsconnmeta_peer_cert(meta),
                    recv_sec
                )
                if (tkt is None):
                    return c
                else:
                    return acr_tls__tlsconnection_with_meta(
                        c,
                        acr_tls__tlsconnmeta_with_ticket(
                            meta,
                            (acr_tls__tlsconnmeta_ticket_scope(meta) + tls_psk_encode_client_ticket(tkt))
                        )
                    )

# Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
# with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
# local
def acr_tls__tls_ph_apply(c: AcrTls__TLSConnection, msgs: list[str], aligned: bool, now_ns: int) -> AcrTls__TLSConnection | None:
    if (msgs is None):
        return c
    else:
        m = head(msgs)
        if al_num_eq(al_at(m, 0), 4):
            c1 = acr_tls__tls_ph_capture_ticket(c, m, now_ns)
            if (c1 is None):
                return None
            else:
                return acr_tls__tls_ph_apply(c1, tail(msgs), aligned, now_ns)
        elif (al_num_eq(al_at(m, 0), 24) and
            al_truthy(aligned) and
            (tail(msgs) is None) and
            (al_at(m, 4) <= 1)):
            return acr_tls__tls_rotate(c, al_bool((not al_truthy(acr_tls__tlsconnection_client(c)))), al_or(acr_tls__tls_update_owed(c), lambda: al_bool(al_num_eq(al_at(m, 4), 1))))
        else:
            return None

# Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
# reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
# budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
# local
# !caps: (!io !e)
def acr_tls__tls_read_loop[R](conn: AcrTls__TLSConnection, deadline: int, pend: list[str], have: int, want: int, budget: int, notify: Callable[[], bool]) -> tuple[AcrTls__TLSConnection, R] | None:
    client = acr_tls__tlsconnection_client(conn)
    m = acr_tls__tlsconnection_meta(conn)
    seq = (
        acr_tls__tlsconnection_s_seq(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_c_seq(conn)
    )
    rslot = (
        acr_tls__tlsconnmeta_s_key_slot(m)
        if al_truthy(client)
        else acr_tls__tlsconnmeta_c_key_slot(m)
    )
    rkey = (
        acr_tls__tlsconnection_s_key(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_c_key(conn)
    )
    rklen = acr_tls__tls_dir_klen(conn, al_bool((not al_truthy(client))))
    if ((budget <= 0) or
        (not (al_truthy(tls_seq_ok(seq)) and (tls_seq_count(seq) < tls_record_limit(rklen, True))))):
        return None
    else:
        rr = acr_tls__tls_buf_record(acr_tls__tlsconnection_fd(conn), acr_tls__tlsconnmeta_rbuf(m), acr_tls__tlsconnmeta_roff(m), deadline)
        rec = (None if (rr is None) else al_at(rr, 0))
        riv = (acr_tls__tlsconnection_s_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_c_iv(conn))
        dec = (None if (rec is None) else (acr_tls__tls_decrypt_record_slot(rec, acr_tls__tlsconnmeta_cipher(m), rslot, riv, seq) if (rslot > 0) else acr_tls__tls_decrypt_record(rec, rkey, riv, seq)))
        if (dec is None):
            return None
        else:
            ct = head(dec)
            body = tail(dec)
            c1 = acr_tls__tls_update_seq(conn, al_bool((not al_truthy(client))), tls_seq_next(seq))
            m1 = acr_tls__tlsconnmeta_with_rbuf(
                acr_tls__tlsconnection_meta(c1),
                ("" if (rr is None) else al_at(rr, 1))
            )
            next = acr_tls__tlsconnection_with_meta(
                c1,
                acr_tls__tlsconnmeta_with_roff(m1, (0 if (rr is None) else al_at(rr, 2)))
            )
            if al_num_eq(ct, 22):
                sp = tls_ph_split(body, 0, pend, have, want, None, client)
                if (sp is None):
                    return None
                else:
                    c2 = acr_tls__tls_ph_apply(next, al_at(sp, 0), al_bool(al_num_eq(al_at(sp, 2), 0)), sys_time_ns())
                    if (c2 is None):
                        return None
                    else:
                        m2 = acr_tls__tlsconnection_meta(c2)
                        signal = (acr_tls__tlsconnmeta_update_owed(m2) if al_num_eq(acr_tls__tlsconnmeta_lane(m2), 2) else None)
                        ready = (
                            acr_tls__tlsconnection_with_meta(c2, acr_tls__tlsconnmeta_with_update_owed(m2, None))
                            if al_truthy(signal)
                            else c2
                        )
                        if (al_truthy(signal) and (not al_truthy(notify()))):
                            acr_tls__tls_wipe_conn_slots_bang(ready)
                            return None
                        else:
                            res = acr_tls__tls_read_loop(ready, deadline, al_at(sp, 1), al_at(sp, 2), al_at(sp, 3), al_wrap((budget - 1)), notify)
                            if (res is None):
                                acr_tls__tls_wipe_conn_slots_bang(ready)
                                return None
                            else:
                                return res
            elif (not al_num_eq(have, 0)):
                return None
            elif (al_num_eq(ct, 23) or
                (al_num_eq(ct, 21) and
                    al_num_eq(al_len(body), 2) and
                    al_num_eq(al_at(body, 0), 1) and
                    al_num_eq(al_at(body, 1), 0))):
                if ((not al_num_eq(ct, 23)) and
                    al_num_eq(acr_tls__tlsconnmeta_lane(acr_tls__tlsconnection_meta(next)), 2)):
                    acr_tls__tls_wipe_conn_slots_bang(next)
                return cons(next, (body if al_num_eq(ct, 23) else sym("eof")))
            else:
                return None

# Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
# timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
# A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
# local
# !caps: !io
def acr_tls__tls_fill_loop(fd: int, have: int, need: int, deadline: int, acc: list[str]) -> str | None:
    if (have >= need):
        if (tail(acc) is None):
            return head(acc)
        else:
            return bytes_concat(reverse(acc))
    else:
        miss = al_wrap((need - have))
        c = acr_tcp_read_opt(fd, (al_wrap((miss + 4096)) if (miss > 4096) else 4096), tls_ms_left(deadline))
        if ((c is None) or al_num_eq(al_len(c), 0)):
            return None
        else:
            return acr_tls__tls_fill_loop(fd, al_wrap((have + al_len(c))), need, deadline, cons(c, acc))

# Read-ahead buffer buf extended to at least need bytes.
# local
# !caps: !io
def acr_tls__tls_fill(fd: int, buf: str, need: int, deadline: int) -> str | None:
    if (al_len(buf) >= need):
        return buf
    elif al_num_eq(al_len(buf), 0):
        return acr_tls__tls_fill_loop(fd, 0, need, deadline, None)
    else:
        return acr_tls__tls_fill_loop(fd, al_len(buf), need, deadline, [buf])

# The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
# local
# !caps: !io
def acr_tls__tls_fill_at(fd: int, buf: str, off: int, need: int, deadline: int) -> str | None:
    return acr_tls__tls_fill(fd, (buf if al_num_eq(off, 0) else al_sub(buf, off, al_len(buf))), need, deadline)

# Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
# the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
# two per record, and slicing never copies the unread tail.
# local
# !caps: !io
def acr_tls__tls_buf_record(fd: int, buf: str, off: int, deadline: int) -> P:
    ok5 = al_bool((al_wrap((al_len(buf) - off)) >= 5))
    b0 = (buf if al_truthy(ok5) else acr_tls__tls_fill_at(fd, buf, off, 5, deadline))
    b: str = ("" if (b0 is None) else b0)
    o = (off if al_truthy(ok5) else 0)
    hdr = ("" if (b0 is None) else al_sub(b, o, al_wrap((o + 5))))
    if (not al_truthy(tls_record_header_ok(hdr))):
        result = None
    else:
        n = al_wrap((5 + u16_be_at(hdr, 3)))
        okb = al_bool((al_wrap((al_len(b) - o)) >= n))
        all = (b if al_truthy(okb) else acr_tls__tls_fill_at(fd, b, o, n, deadline))
        o2 = (o if al_truthy(okb) else 0)
        end = al_wrap((o2 + n))
        if (all is None):
            result = None
        elif al_num_eq(end, al_len(all)):
            result = [[al_at(hdr, 0), hdr, al_sub(all, al_wrap((o2 + 5)), end)], "", 0]
        else:
            result = [[al_at(hdr, 0), hdr, al_sub(all, al_wrap((o2 + 5)), end)], all, end]
    assert al_truthy(tuple(tlsrecord, str, i64)), "ensures"
    return result

# Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
# its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
# local
def acr_tls__tls_post_hs_self_check() -> bool:
    sec = zero_bytes(32)
    iv = zero_bytes(12)
    conn = acr_tls__make_tlsconnection(
        -1,
        True,
        sec,
        iv,
        sec,
        iv,
        tls_seq_zero(),
        make_word64(0, 7),
        sec,
        sec,
        acr_tls__make_tlsconnmeta(None, 4867, "", "", "", 0, 0, 0, None, "", "", "", 0, 0, 0, 0, 0, 0)
    )
    ku = (bytes_byte(24) + bytes_u24_be(1) + bytes_byte(1))
    nst = (bytes_byte(4) + bytes_u24_be(15) + bytes_u32_be(3600) + bytes_u32_be(0) + bytes_byte(1) + "a" + bytes_u16_be(1) + "b" + bytes_u16_be(0))
    both = tls_ph_split((nst + ku), 0, None, 0, -1, None, True)
    rot = (
        None
        if (both is None)
        else acr_tls__tls_ph_apply(conn, al_at(both, 0), al_bool(al_num_eq(al_at(both, 2), 0)), 0)
    )
    half = tls_ph_split(al_sub(ku, 0, 2), 0, None, 0, -1, None, True)
    rest = (
        None
        if (half is None)
        else tls_ph_split(al_sub(ku, 2, 5), 0, al_at(half, 1), al_at(half, 2), al_at(half, 3), None, True)
    )
    late = tls_ph_split((ku + nst), 0, None, 0, -1, None, True)
    anc = acr_tls__tls_client_install_ticket_context(acr_tls__make_tlsconnection(
        -1,
        True,
        sec,
        iv,
        sec,
        iv,
        tls_seq_zero(),
        tls_seq_zero(),
        sec,
        sec,
        acr_tls__make_tlsconnmeta(None, 4867, "", "", "", 0, 0, 0, None, sec, "", "", 0, 0, 0, 0, 0, 0)
    ), sec, 1796577727, 27842997000000)
    cap0 = acr_tls__tls_ph_apply(anc, [nst], True, 27843017000000)
    tkt0 = ("" if (cap0 is None) else acr_tls__acr_tls_take_ticket(cap0))
    cap1 = acr_tls__tls_ph_apply(anc, [nst], True, 27844017000000)
    tkt1 = ("" if (cap1 is None) else acr_tls__acr_tls_take_ticket(cap1))
    return (
        (
            (
                al_equal(acr_tls__tlsconnection_s_secret(rot), acr_tls__hkdf_expand_label(sec, "traffic upd", "", 32)) and
                (
                    al_equal(word64_be(acr_tls__tlsconnection_s_seq(rot)), word64_be(tls_seq_zero())) and
                    (
                        al_equal(acr_tls__tlsconnection_c_secret(rot), sec) and
                        (
                            al_bool((al_len(tkt0) > 32)) and
                            (
                                al_bool((not (tls_psk_decode_client_ticket(al_sub(tkt0, 32, al_len(tkt0)), 1796577727) is None))) and
                                (
                                    al_bool((al_len(tkt1) > 32)) and
                                    (
                                        al_bool((tls_psk_decode_client_ticket(al_sub(tkt1, 32, al_len(tkt1)), 1796577727) is None)) and
                                        (
                                            al_bool((not (tls_psk_decode_client_ticket(al_sub(tkt1, 32, al_len(tkt1)), 1796577728) is None))) and
                                            (
                                                al_bool((not (half is None))) and
                                                (
                                                    al_bool((al_at(half, 0) is None)) and
                                                    (
                                                        al_bool(al_num_eq(al_at(half, 2), 2)) and
                                                        (
                                                            al_bool((not (rest is None))) and
                                                            (
                                                                al_bool(al_num_eq(al_len(al_at(rest, 0)), 1)) and
                                                                (
                                                                    al_bool(al_num_eq(al_at(rest, 2), 0)) and
                                                                    (
                                                                        al_bool((not (late is None))) and
                                                                        (
                                                                            al_bool((acr_tls__tls_ph_apply(conn, al_at(late, 0), True, 0) is None)) and
                                                                            (
                                                                                al_bool((acr_tls__tls_ph_apply(conn, [(bytes_byte(24) + bytes_u24_be(1) + bytes_byte(2))], True, 0) is None)) and
                                                                                (
                                                                                    al_bool((tls_ph_split(nst, 0, None, 0, -1, None, None) is None)) and
                                                                                    (
                                                                                        al_bool((tls_ph_split((bytes_byte(13) + bytes_u24_be(1) + bytes_byte(0)), 0, None, 0, -1, None, True) is None)) and
                                                                                        al_bool((tls_ph_split((bytes_byte(24) + bytes_u24_be(2) + bytes_u16_be(0)), 0, None, 0, -1, None, True) is None))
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
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(acr_tls__tls_update_owed(rot))
            else None
        )
        if (not (rot is None))
        else None
    )

# Spend the RX state before opening records. Failed claimed reads wipe slots & close; rejected claims leave socket alone.
# local
# !caps: (!io !e)
def acr_tls__tls_read_owned[R](conn: AcrTls__TLSConnection, timeout_ms: int, notify: Callable[[], bool]) -> tuple[AcrTls__TLSConnection, R] | None:
    c = acr_tls__tls_claim(conn, 2, None)
    if (c is None):
        return None
    else:
        result = acr_tls__tls_read_loop(c, tls_deadline(timeout_ms), None, 0, -1, 32, notify)
        if (result is None):
            return acr_tls__tls_abort_conn_bang(c)
        else:
            return result

# Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
# Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
# !caps: !io
def acr_tls__acr_tls_read[R](conn: AcrTls__TLSConnection, timeout_ms: int) -> tuple[AcrTls__TLSConnection, R] | None:
    if al_num_eq(acr_tls__tlsconnmeta_lane(acr_tls__tlsconnection_meta(conn)), 0):
        return acr_tls__tls_read_owned(conn, timeout_ms, (lambda : True))
    else:
        return None

# Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested.
# !caps: (!io !e)
def acr_tls__acr_tls_read_duplex[R](conn: AcrTls__TLSConnection, timeout_ms: int, notify: Callable[[], bool]) -> tuple[AcrTls__TLSConnection, R] | None:
    if al_num_eq(acr_tls__tlsconnmeta_lane(acr_tls__tlsconnection_meta(conn)), 2):
        return acr_tls__tls_read_owned(conn, timeout_ms, notify)
    else:
        return None

# Seal and flush the terminal alert from a state whose epoch has already been retired.
# local
# !caps: !io
def acr_tls__tls_send_close(c: AcrTls__TLSConnection) -> bool:
    rec = acr_tls__tls_seal_tx(c, 21, bytes_u16_be(256))
    return (acr_tls__tls_flush(c, [rec], -1) if (not (rec is None)) else None)

# Wipe all live SecretSlots on conn (idempotent no-op for already-wiped or 0 slots).
# local
def acr_tls__tls_wipe_conn_slots_bang(c: AcrTls__TLSConnection) -> bool:
    m = acr_tls__tlsconnection_meta(c)
    return tls_slot_wipe_all_bang(
        acr_tls__tlsconnmeta_c_key_slot(m),
        acr_tls__tlsconnmeta_s_key_slot(m),
        acr_tls__tlsconnmeta_c_sec_slot(m),
        acr_tls__tlsconnmeta_s_sec_slot(m)
    )

# Wipe all live SecretSlots on conn and abort the underlying socket, returning nil.
# local
# !caps: !io
def acr_tls__tls_abort_conn_bang[A](c: AcrTls__TLSConnection) -> A | None:
    acr_tls__tls_wipe_conn_slots_bang(c)
    return tls_abort(acr_tls__tlsconnection_fd(c))

# Export cipher and live SecretSlot handles #(cipher c-key-slot s-key-slot c-sec-slot s-sec-slot) for acr_grpc_tls.
def acr_tls__acr_tls_dir_slots(conn: AcrTls__TLSConnection) -> tuple[int, int, int, int, int]:
    m = acr_tls__tlsconnection_meta(conn)
    return [
        acr_tls__tlsconnmeta_cipher(m),
        acr_tls__tlsconnmeta_c_key_slot(m),
        acr_tls__tlsconnmeta_s_key_slot(m),
        acr_tls__tlsconnmeta_c_sec_slot(m),
        acr_tls__tlsconnmeta_s_sec_slot(m)
    ]

# Wipe all live SecretSlots on c1 only when a rotation allocated distinct slot handles from c0.
# local
def acr_tls__tls_wipe_if_rotated_bang(c1: AcrTls__TLSConnection, c0: AcrTls__TLSConnection) -> bool:
    m1 = acr_tls__tlsconnection_meta(c1)
    m0 = acr_tls__tlsconnection_meta(c0)
    if (al_num_eq(acr_tls__tlsconnmeta_c_key_slot(m1), acr_tls__tlsconnmeta_c_key_slot(m0)) and
        al_num_eq(acr_tls__tlsconnmeta_s_key_slot(m1), acr_tls__tlsconnmeta_s_key_slot(m0)) and
        al_num_eq(acr_tls__tlsconnmeta_c_sec_slot(m1), acr_tls__tlsconnmeta_c_sec_slot(m0)) and
        al_num_eq(acr_tls__tlsconnmeta_s_sec_slot(m1), acr_tls__tlsconnmeta_s_sec_slot(m0))):
        return True
    else:
        return acr_tls__tls_wipe_conn_slots_bang(c1)

# Seal and write data batches, coalescing close_notify into the final socket write, then wipe all live SecretSlots.
# local
# !caps: !io
def acr_tls__tls_write_close_loop(c: AcrTls__TLSConnection, data: str, off: int) -> bool:
    b = acr_tls__tls_seal_batch(c, data, off, None, 0)
    if (b is None):
        acr_tls__tls_abort_conn_bang(c)
        return None
    else:
        c1 = al_at(b, 0)
        next_off = al_at(b, 1)
        recs = al_at(b, 2)
        if (next_off < al_len(data)):
            if al_truthy(acr_tls__tls_flush(c, recs, -1)):
                return acr_tls__tls_write_close_loop(c1, data, next_off)
            else:
                acr_tls__tls_wipe_if_rotated_bang(c1, c)
                acr_tls__tls_abort_conn_bang(c)
                return None
        else:
            rot = acr_tls__tls_tx_at_limit(c1)
            ku = (acr_tls__tls_seal_ku(c1, None) if al_truthy(rot) else None)
            c3 = ((None if (ku is None) else head(ku)) if al_truthy(rot) else c1)
            recs1 = ((None if (ku is None) else cons(tail(ku), recs)) if al_truthy(rot) else recs)
            cn = (None if (c3 is None) else acr_tls__tls_seal_tx(c3, 21, bytes_u16_be(256)))
            ok = (acr_tls__tls_flush(c, cons(cn, recs1), -1) if (not (cn is None)) else None)
            acr_tls__tls_wipe_conn_slots_bang(c)
            acr_tls__tls_wipe_if_rotated_bang(c1, c)
            if (al_truthy(rot) and (not (c3 is None))):
                acr_tls__tls_wipe_if_rotated_bang(c3, c1)
            if al_truthy(ok):
                return True
            else:
                tls_abort(acr_tls__tlsconnection_fd(c))
                return None

# Atomically retire TLS state, write data and close_notify in one flush, and deterministically wipe all SecretSlots.
# Returns nil without touching the socket if conn was already spent by a stream or handoff.
# !caps: !io
def acr_tls__acr_tls_write_and_close_notify(conn: AcrTls__TLSConnection, data: str) -> bool:
    c = acr_tls__tls_claim(conn, 1, True)
    if (c is None):
        return None
    else:
        return acr_tls__tls_write_close_loop(c, data, 0)

# Consume TLS state, send close_notify, and deterministically wipe all live SecretSlots.
# !caps: !io
def acr_tls__acr_tls_close_notify(conn: AcrTls__TLSConnection) -> bool:
    c = acr_tls__tls_claim(conn, 1, True)
    if (c is None):
        return None
    else:
        ok = acr_tls__tls_send_close(c)
        acr_tls__tls_wipe_conn_slots_bang(c)
        if al_truthy(ok):
            return True
        else:
            tls_abort(acr_tls__tlsconnection_fd(c))
            return None

# Consume the live state, send close_notify when possible, wipe all live SecretSlots, and release the socket once.
# !caps: !io
def acr_tls__acr_tls_close(conn: AcrTls__TLSConnection) -> bool:
    c = acr_tls__tls_claim(conn, 1, True)
    if (c is None):
        return None
    else:
        acr_tls__tls_send_close(c)
        acr_tls__tls_wipe_conn_slots_bang(c)
        return acr_tcp_close(acr_tls__tlsconnection_fd(c))

# Deterministically wipe all SecretSlots and return a scrubbed handle with empty strings and retired fd/epoch.
def acr_tls__acr_tls_scrub(conn: AcrTls__TLSConnection) -> AcrTls__TLSConnection:
    _w = acr_tls__tls_wipe_conn_slots_bang(conn)
    m = acr_tls__tlsconnection_meta(conn)
    return acr_tls__make_tlsconnection(
        -1,
        acr_tls__tlsconnection_client(conn),
        "",
        "",
        "",
        "",
        tls_seq_zero(),
        tls_seq_zero(),
        "",
        "",
        acr_tls__make_tlsconnmeta(
            None,
            acr_tls__tlsconnmeta_cipher(m),
            acr_tls__tlsconnmeta_alpn(m),
            acr_tls__tlsconnmeta_peer_cert(m),
            "",
            0,
            -1,
            0,
            acr_tls__tlsconnmeta_resumed(m),
            "",
            "",
            "",
            0,
            0,
            0,
            0,
            0,
            0
        )
    )

# True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch.
# local
def acr_tls__tls_scrubbed_p(c: AcrTls__TLSConnection) -> bool:
    m = acr_tls__tlsconnection_meta(c)
    return (
        al_bool(al_num_eq(acr_tls__tlsconnection_fd(c), -1)) and
        (
            al_bool(al_num_eq(acr_tls__tlsconnmeta_epoch(m), -1)) and
            al_equal((acr_tls__tlsconnection_c_key(c) + acr_tls__tlsconnection_c_iv(c) + acr_tls__tlsconnection_s_key(c) + acr_tls__tlsconnection_s_iv(c) + acr_tls__tlsconnection_c_secret(c) + acr_tls__tlsconnection_s_secret(c) + acr_tls__tlsconnmeta_res_secret(m) + acr_tls__tlsconnmeta_ticket(m) + acr_tls__tlsconnmeta_rbuf(m)), "")
        )
    )

# Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults).
def acr_tls__acr_tls_session_secrets(conn: AcrTls__TLSConnection) -> str:
    return (acr_tls__tlsconnection_c_secret(conn) + acr_tls__tlsconnection_s_secret(conn) + acr_tls__tlsconnmeta_res_secret(acr_tls__tlsconnection_meta(conn)))

# acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept).
# !caps: !io
def acr_tls__acr_tls_close_scrub(conn: AcrTls__TLSConnection) -> AcrTls__TLSConnection:
    _c = acr_tls__acr_tls_close(conn)
    return acr_tls__acr_tls_scrub(conn)

# Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
# 4867 (TLS_CHACHA20_POLY1305_SHA256).
def acr_tls__acr_tls_cipher(conn: AcrTls__TLSConnection) -> int:
    return acr_tls__tlsconnmeta_cipher(acr_tls__tlsconnection_meta(conn))

# Negotiated ALPN protocol, or "" when none was agreed.
def acr_tls__acr_tls_alpn(conn: AcrTls__TLSConnection) -> str:
    return acr_tls__tlsconnmeta_alpn(acr_tls__tlsconnection_meta(conn))

# Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
def acr_tls__acr_tls_update_owed(conn: AcrTls__TLSConnection) -> bool:
    return acr_tls__tls_update_owed(conn)

# DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
# verified client certificate on an mTLS server connection, or "" when the peer sent none.
def acr_tls__acr_tls_peer_cert(conn: AcrTls__TLSConnection) -> str:
    return acr_tls__tlsconnmeta_peer_cert(acr_tls__tlsconnection_meta(conn))

# Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke).
def acr_tls__acr_tls_resumed(conn: AcrTls__TLSConnection) -> bool:
    return acr_tls__tlsconnmeta_resumed(acr_tls__tlsconnection_meta(conn))

# Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
# Keep it in trusted confidential storage and reuse only via 'session-ticket.
def acr_tls__acr_tls_take_ticket(conn: AcrTls__TLSConnection) -> str:
    return acr_tls__tlsconnmeta_ticket(acr_tls__tlsconnection_meta(conn))

# Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_tls__https_conn_actor[R](fd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]], reaper: Pid[Tlshttpsreapermsg]) -> bool:
    acr_tls__acr_https_handle_conn(fd, cert_der, priv_seed, handler)
    me: Pid[Httpsworkermsg] = self()
    send(reaper, cons(sym("closed"), cons(me, None)))
    return True

# Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
# killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
# After 'stop it exits once every worker has finished.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_tls__https_reaper[R](cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]], active: dict[Pid[Httpsworkermsg], int], stopping: bool) -> bool:
    if (al_truthy(stopping) and al_num_eq(al_len(active), 0)):
        return True
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("accept"))):
            fd = nth(1, msg)
            me: Pid[Tlshttpsreapermsg] = self()
            w: Pid[Httpsworkermsg] = spawn((lambda : acr_tls__https_conn_actor(fd, cert_der, priv_seed, handler, me)), None)
            monitor(w)
            return acr_tls__https_reaper(cert_der, priv_seed, handler, map_put(active, w, fd), stopping)
        elif (pairp(msg) and
            (al_eq(head(msg), sym("closed")) or al_eq(head(msg), sym("down"))) and
            (nth(1, msg) in active)):
            if al_eq(head(msg), sym("down")):
                acr_tcp_close(active.get(nth(1, msg)))
            return acr_tls__https_reaper(cert_der, priv_seed, handler, map_del(active, nth(1, msg)), stopping)
        elif al_eq(msg, sym("stop")):
            return acr_tls__https_reaper(cert_der, priv_seed, handler, active, True)
        else:
            return acr_tls__https_reaper(cert_der, priv_seed, handler, active, stopping)

# Start HTTPS with a handler receiving :method, :path, :query and :body strings.
# The returned listener handle supplies the bound port and supports stop.
# !caps: (!io !fs-ro !actors !e)
def acr_tls__acr_https_start[R](port: int, handler: Callable[[dict[str, str]], dict[str, R]], cert_der: str, priv_seed: str) -> dict[str, int]:
    lr = acr_tcp_listen(port)
    if (lr is None):
        raise RuntimeError("acr-https-start: cannot listen")
    else:
        lfd = head(lr)
        actual_port = tail(lr)
        parent = self()
        reaper = spawn((lambda : acr_tls__https_reaper(cert_der, priv_seed, handler, {}, None)), None)
        srv_pid = spawn(
            (lambda : (send(parent, [sym("ready"), actual_port]), acr_https_accept_loop(lfd, reaper))[-1]),
            None
        )
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            raise RuntimeError("acr-https-start timeout")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p] if _xa_m0 == sym("ready"):
                    return {sym("lfd"): lfd, sym("port"): p}

# Get HTTPS server port.
def acr_tls__acr_https_port(handle: dict[str, int]) -> int:
    return handle.get(sym("port"))

# Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
# !caps: (!io !actors)
def acr_tls__acr_https_stop(handle: dict[str, int]) -> bool:
    acr_tcp_close(handle.get(sym("lfd")))
    return True

# Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
# Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
# Application Data records are tolerated, so an empty-record peer fails fast.
# local
# !caps: !io
def acr_tls__acr_https_read_req_loop(conn: AcrTls__TLSConnection, deadline: int, acc: Httpacc, max_len: int, rem_empty: int) -> tuple[AcrTls__TLSConnection, str] | None:
    if al_num_eq(httpacc_want(acc), -2):
        return cons(conn, http_acc_bytes(acc))
    elif ((httpacc_want(acc) >= 0) and (httpacc_total(acc) >= httpacc_want(acc))):
        return cons(conn, al_sub(http_acc_bytes(acc), 0, httpacc_want(acc)))
    else:
        rd = acr_tls__acr_tls_read(conn, tls_ms_left(deadline))
        if ((rd is None) or al_eq(tail(rd), sym("eof"))):
            return None
        elif al_num_eq(al_len(tail(rd)), 0):
            if (rem_empty <= 0):
                return None
            else:
                return acr_tls__acr_https_read_req_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
        else:
            next = http_acc_push(acc, tail(rd), max_len)
            if (next is None):
                return None
            else:
                return acr_tls__acr_https_read_req_loop(head(rd), deadline, next, max_len, 16)

# Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_tls__acr_https_handle_conn[R](fd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]]) -> bool:
    conn = acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), tls_deadline(10000))
    if (conn is None):
        return None
    else:
        rd = acr_tls__acr_https_read_req_loop(conn, tls_deadline(30000), http_acc_new(), 4194304, 16)
        if (rd is None):
            return acr_tcp_close(acr_tls__tlsconnection_fd(conn))
        else:
            conn2 = head(rd)
            resp_wire = build_http_resp(call_http_handler(handler, tail(rd)))
            conn3 = acr_tls__acr_tls_write(conn2, resp_wire)
            if (conn3 is None):
                return None
            else:
                return acr_tls__acr_tls_close(conn3)

# Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get(host: str, port: int, path: str) -> str | None:
    return acr_tls__acr_https_request(host, port, "GET", path, "", 10000)

# Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get_pinned(host: str, port: int, path: str, expected_pub: str) -> str | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)

# Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get_ca(host: str, port: int, path: str, ca_pem_or_path: str) -> str | None:
    return acr_tls__acr_https_request_ca(host, port, host, "GET", path, "", ca_pem_or_path, 10000)

# Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
# linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
# local
# !caps: !io
def acr_tls__acr_https_read_loop(conn: AcrTls__TLSConnection, deadline: int, acc: Httpacc, max_len: int, rem_empty: int) -> tuple[AcrTls__TLSConnection, str] | None:
    if ((httpacc_want(acc) >= 0) and (httpacc_total(acc) >= httpacc_want(acc))):
        return cons(conn, http_acc_bytes(acc))
    else:
        rd = acr_tls__acr_tls_read(conn, tls_ms_left(deadline))
        if (rd is None):
            return None
        elif al_eq(tail(rd), sym("eof")):
            return cons(head(rd), http_acc_bytes(acc))
        elif al_num_eq(al_len(tail(rd)), 0):
            if (rem_empty <= 0):
                return None
            else:
                return acr_tls__acr_https_read_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
        else:
            next = http_acc_push(acc, tail(rd), max_len)
            if (next is None):
                return None
            else:
                return acr_tls__acr_https_read_loop(head(rd), deadline, next, max_len, 16)

# Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
# whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
# local
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_impl(host: str, port: int, method: str, path: str, body: str, pin_pub: str, timeout_ms: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(https_wire_atom_p(host)) and
        al_truthy(https_wire_atom_p(method)) and
        al_truthy(https_wire_atom_p(req_path)))):
        return None
    else:
        deadline = tls_deadline(timeout_ms)
        conn = (
            acr_tls__acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
            if (al_len(pin_pub) > 0)
            else acr_tls__acr_tls_connect(host, port, timeout_ms)
        )
        return acr_tls__acr_https_request_connection(conn, host, method, req_path, body, deadline)

# Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
# local
# !caps: !io
def acr_tls__acr_https_request_connection(conn: AcrTls__TLSConnection | None, host: str, method: str, path: str, body: str, deadline: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if ((conn is None) or
        (not (al_truthy(https_wire_atom_p(host)) and
            al_truthy(https_wire_atom_p(method)) and
            al_truthy(https_wire_atom_p(req_path))))):
        if (conn is None):
            return None
        else:
            _ = acr_tcp_close(acr_tls__tlsconnection_fd(conn))
            return None
    else:
        req = (method + " " + req_path + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)
        conn2 = acr_tls__acr_tls_write(conn, req)
        if (conn2 is None):
            return None
        else:
            rd_result = acr_tls__acr_https_read_loop(conn2, deadline, http_acc_new(), 4194304, 16)
            if (rd_result is None):
                _ = acr_tcp_close(acr_tls__tlsconnection_fd(conn2))
                return None
            else:
                conn3 = head(rd_result)
                resp = tail(rd_result)
                acr_tls__acr_tls_close(conn3)
                bs = find_http_body_start(resp, 0)
                if (bs < 0):
                    return None
                else:
                    cl = parse_http_content_length(resp, 0, bs, -2)
                    got_body = al_sub(resp, bs, al_len(resp))
                    if al_num_eq(cl, -1):
                        return None
                    elif ((cl >= 0) and (not al_num_eq(al_len(got_body), cl))):
                        return None
                    else:
                        return got_body

# Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
# Returns the verified response body or nil.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request(host: str, port: int, method: str, path: str, body: str, timeout_ms: int) -> str | None:
    return acr_tls__acr_https_request_impl(host, port, method, path, body, "", timeout_ms)

# Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_pinned(host: str, port: int, method: str, path: str, body: str, expected_pub: str, timeout_ms: int) -> str | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)

# Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
# Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_ca(host: str, port: int, sni: str, method: str, path: str, body: str, ca_pem_or_path: str, timeout_ms: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(https_wire_atom_p(host)) and
        al_truthy(https_wire_atom_p(sni)) and
        al_truthy(https_wire_atom_p(method)) and
        al_truthy(https_wire_atom_p(req_path)))):
        return None
    else:
        deadline = tls_deadline(timeout_ms)
        pem = x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__acr_https_request_connection(acr_tls__tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, True), timeout_ms), https_host_header(sni), method, req_path, body, deadline)

