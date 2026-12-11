# [Alien pure view (python) | 20 fns, 0 structs | 0 effectful]
from __future__ import annotations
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

# module acr_tls_pqc

# export: tls-record-seal, tls-record-open, tls-next-traffic, tls-mldsa-level, tls-mldsa-scheme-kind, tls-mldsa-sign, tls-mldsa-verify, tls-pqc-self-check, tls-slot-alg, tls-slot-klen-tag, tls-slot-from-key, tls-slot-seal, tls-slot-open, tls-slot-next-traffic, tls-slot-wipe-all!

import acr_tls_crypto

import result as r

import crypto_mldsa as mldsa

# AEAD inputs inside the RFC 8446 / SP 800-38D limits for a record key: 12-byte nonce, plaintext under 2^32-2 blocks.
# local
def acr_tls_pqc__record_inputs_ok(key: str, nonce: str, n: int) -> bool:
    kl = al_len(key)
    return (
        (
            al_bool(al_num_eq(kl, 16)) or
            (
                al_bool(al_num_eq(kl, 32)) or
                (al_bool(al_num_eq(kl, 33)) and al_bool(al_num_eq(al_at(key, 32), 2)))
            )
        ) and
        (al_bool(al_num_eq(al_len(nonce), 12)) and (al_bool((n >= 0)) and al_bool((n <= 68719476704))))
    )

# Seal plaintext as ciphertext || 16-byte tag under the record key's suite: AES-128-GCM (16 bytes),
# ChaCha20-Poly1305 (32 bytes) or AES-256-GCM (32 key bytes plus the 0x02 suite byte); errors on invalid inputs.
def acr_tls_pqc__tls_record_seal(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if (not al_truthy(acr_tls_pqc__record_inputs_ok(key, nonce, al_len(plaintext)))):
        raise RuntimeError("TLS record AEAD: invalid key or nonce")
    elif al_num_eq(al_len(key), 16):
        return bytes_aes128_gcm_seal(key, nonce, aad, plaintext)
    elif al_num_eq(al_len(key), 33):
        return bytes_aes256_gcm_seal(al_sub(key, 0, 32), nonce, aad, plaintext)
    else:
        return bytes_chacha20_poly1305_seal(key, nonce, aad, plaintext)

# Open ciphertext || tag under the record key's suite; nil on malformed input or authentication failure.
def acr_tls_pqc__tls_record_open(key: str, nonce: str, aad: str, ct: str) -> str | None:
    if ((al_len(ct) < 16) or
        (not al_truthy(acr_tls_pqc__record_inputs_ok(key, nonce, al_wrap((al_len(ct) - 16)))))):
        return None
    elif al_num_eq(al_len(key), 16):
        return bytes_aes128_gcm_open(key, nonce, aad, ct)
    elif al_num_eq(al_len(key), 33):
        return bytes_aes256_gcm_open(al_sub(key, 0, 32), nonce, aad, ct)
    else:
        return bytes_chacha20_poly1305_open(key, nonce, aad, ct)

# RFC 8446 7.2 KeyUpdate for the suite of record key key: the "traffic upd" successor of secret (Hash.length
# bytes) with its record key and IV, as #(secret key iv).
def acr_tls_pqc__tls_next_traffic(secret: str, key: str) -> tuple[str, str, str]:
    cipher = tls_key_cipher(key)
    hl = tls_cipher_hash_len(cipher)
    next = hkdf_expand_label_h(hl, secret, "traffic upd", "", hl)
    return [next, tls_traffic_key(cipher, next), tls_traffic_iv(cipher, next)]

# SecretSlot AEAD alg ID for a TLS 1.3 cipher suite: 4865->1 (AES-128-GCM), 4866->2 (AES-256-GCM), 4867->3 (ChaCha20).
def acr_tls_pqc__tls_slot_alg(cipher: int) -> int:
    if al_num_eq(cipher, 4865):
        return 1
    elif al_num_eq(cipher, 4866):
        return 2
    else:
        return 3

# Tagged key length matching tls-record-limit: 16 (AES-128-GCM), 33 (AES-256-GCM), 32 (ChaCha20-Poly1305).
def acr_tls_pqc__tls_slot_klen_tag(cipher: int) -> int:
    if al_num_eq(cipher, 4865):
        return 16
    elif al_num_eq(cipher, 4866):
        return 33
    else:
        return 32

# Build an RFC 8446 Section 7.1 HkdfLabel info string for secret-slot-hkdf-expand / -iv12.
# local
def acr_tls_pqc__tls_hkdf_label_info(out_len: int, label: str) -> str:
    full = ("tls13 " + label)
    return (bytes_byte(((out_len >> 8) & 255)) + bytes_byte((out_len & 255)) + bytes_byte(al_len(full)) + full + bytes_byte(0))

# Move a TLS traffic key (16 B, 32 B, or 33 B tagged AES-256) into a non-moving SecretSlot (0 if empty).
def acr_tls_pqc__tls_slot_from_key(k: str) -> int:
    n = al_len(k)
    if al_num_eq(n, 0):
        return 0
    elif al_num_eq(n, 33):
        return secret_slot_from_bytes(al_sub(k, 0, 32))
    else:
        return secret_slot_from_bytes(k)

# Seal a TLS record reading the key directly from non-moving SecretSlot (zero GC-heap key copy).
def acr_tls_pqc__tls_slot_seal(cipher: int, slot: int, nonce: str, aad: str, plaintext: str) -> str:
    if ((slot <= 0) or (not al_num_eq(al_len(nonce), 12)) or (al_len(plaintext) > 68719476704)):
        raise RuntimeError("TLS slot AEAD: invalid slot or nonce")
    else:
        return secret_slot_aead_seal(acr_tls_pqc__tls_slot_alg(cipher), slot, nonce, aad, plaintext)

# Open a TLS record reading the key directly from non-moving SecretSlot; nil on auth failure.
def acr_tls_pqc__tls_slot_open(cipher: int, slot: int, nonce: str, aad: str, ct: str) -> str | None:
    if ((slot <= 0) or (al_len(ct) < 16) or (not al_num_eq(al_len(nonce), 12))):
        return None
    else:
        return secret_slot_aead_open(acr_tls_pqc__tls_slot_alg(cipher), slot, nonce, aad, ct)

# RFC 8446 Section 7.2 KeyUpdate directly SecretSlot -> SecretSlot: derives next traffic secret, key, and 12-B IV
# without materializing any secret or key on the GC heap, then deterministically wipes old sec-slot and key-slot.
def acr_tls_pqc__tls_slot_next_traffic(cipher: int, sec_slot: int, key_slot: int) -> tuple[int, int, str]:
    halg = (2 if al_num_eq(cipher, 4866) else 1)
    hl = (48 if al_num_eq(cipher, 4866) else 32)
    kl = (16 if al_num_eq(cipher, 4865) else 32)
    nsec = secret_slot_hkdf_expand(halg, sec_slot, acr_tls_pqc__tls_hkdf_label_info(hl, "traffic upd"), hl)
    nkey = secret_slot_hkdf_expand(halg, nsec, acr_tls_pqc__tls_hkdf_label_info(kl, "key"), kl)
    niv = secret_slot_hkdf_iv12(halg, nsec, acr_tls_pqc__tls_hkdf_label_info(12, "iv"))
    _w1 = (secret_slot_wipe_bang(key_slot) if (key_slot > 0) else None)
    _w2 = (secret_slot_wipe_bang(sec_slot) if (sec_slot > 0) else None)
    return [nsec, nkey, niv]

# Deterministically wipe up to four SecretSlots (0 entries are no-ops).
def acr_tls_pqc__tls_slot_wipe_all_bang(s1: int, s2: int, s3: int, s4: int) -> bool:
    _1 = (secret_slot_wipe_bang(s1) if (s1 > 0) else None)
    _2 = (secret_slot_wipe_bang(s2) if (s2 > 0) else None)
    _3 = (secret_slot_wipe_bang(s3) if (s3 > 0) else None)
    _4 = (secret_slot_wipe_bang(s4) if (s4 > 0) else None)
    return True

# FIPS 204 parameter set of an ML-DSA key kind ('mldsa44, 'mldsa65, 'mldsa87), else 0.
def acr_tls_pqc__tls_mldsa_level(kind: str) -> int:
    if al_eq(kind, sym("mldsa44")):
        return 44
    elif al_eq(kind, sym("mldsa65")):
        return 65
    elif al_eq(kind, sym("mldsa87")):
        return 87
    else:
        return 0

# Key kind of an ML-DSA SignatureScheme (0x0904, 0x0905, 0x0906), else 'none.
def acr_tls_pqc__tls_mldsa_scheme_kind(scheme: int) -> str:
    if al_num_eq(scheme, 2308):
        return sym("mldsa44")
    elif al_num_eq(scheme, 2309):
        return sym("mldsa65")
    elif al_num_eq(scheme, 2310):
        return sym("mldsa87")
    else:
        return sym("none")

# Hedged pure ML-DSA signature (empty context) over the RFC 8446 4.4.3 CertificateVerify content msg with the
# 32-byte seed xi and a fresh 32-byte rnd; nil for a non-ML-DSA kind or malformed key.
def acr_tls_pqc__tls_mldsa_sign(kind: str, xi: str, msg: str, rnd: str) -> str | None:
    lvl = acr_tls_pqc__tls_mldsa_level(kind)
    if (al_num_eq(lvl, 0) or (not al_num_eq(al_len(xi), 32)) or (not al_num_eq(al_len(rnd), 32))):
        return None
    else:
        __xar_m = mldsa.mldsa_sign(lvl, xi, msg, "", rnd)
        if False:
            return sig
        elif False:
            return None
        else:
            return None

# Verify a pure ML-DSA signature (empty context) of kind over msg with public key pk (strict FIPS 204 lengths).
def acr_tls_pqc__tls_mldsa_verify(kind: str, pk: str, msg: str, sig: str) -> bool:
    lvl = acr_tls_pqc__tls_mldsa_level(kind)
    return (mldsa.mldsa_verify(lvl, pk, msg, "", sig) if (lvl > 0) else None)

# Value of one ASCII hex digit.
# local
def acr_tls_pqc__hex_val(c: int) -> int:
    if (c <= 57):
        return al_wrap((c - 48))
    else:
        return al_wrap((c - 87))

# Decode a lowercase hex fixture.
# local
def acr_tls_pqc__unhex(s: str, i: int, acc: list[str]) -> str:
    if (i >= al_len(s)):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls_pqc__unhex(s, al_wrap((i + 2)), cons(
            bytes_byte((al_wrap((acr_tls_pqc__hex_val(al_at(s, i)) << 4)) | acr_tls_pqc__hex_val(al_at(s, al_wrap((i + 1)))))),
            acc
        ))

# n copies of byte b.
# local
def acr_tls_pqc__bytes_repeat_byte(b: int, n: int) -> str:
    if (n <= 0):
        return ""
    else:
        return (bytes_byte(b) + acr_tls_pqc__bytes_repeat_byte(b, al_wrap((n - 1))))

# FIPS 180-4 SHA-384 "abc", RFC 4231 HMAC-SHA384 test cases 1 and 6, NIST GCM test cases 13 and 14 (AES-256),
# tagged-key tamper and untagged 33-byte key rejection, and the SHA-384 KeyUpdate successor lengths.
def acr_tls_pqc__tls_pqc_self_check() -> bool:
    k = (zero_bytes(32) + bytes_byte(2))
    iv = zero_bytes(12)
    tc13 = acr_tls_pqc__tls_record_seal(k, iv, "", "")
    tc14 = acr_tls_pqc__tls_record_seal(k, iv, "", zero_bytes(16))
    bad = (al_sub(tc14, 0, 31) + bytes_byte((al_at(tc14, 31) ^ 1)))
    sec = zero_bytes(48)
    nx = acr_tls_pqc__tls_next_traffic(sec, k)
    return (
        al_equal(sha384_impl("abc"), acr_tls_pqc__unhex(("cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed" + "8086072ba1e7cc2358baeca134c825a7"), 0, None)) and
        (
            al_equal(hmac_sha384_impl(
                acr_tls_pqc__unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", 0, None),
                "Hi There"
            ), acr_tls_pqc__unhex(("afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59c" + "faea9ea9076ede7f4af152e8b2fa9cb6"), 0, None)) and
            (
                al_equal(hmac_sha384_impl(
                    acr_tls_pqc__bytes_repeat_byte(170, 131),
                    "Test Using Larger Than Block-Size Key - Hash Key First"
                ), acr_tls_pqc__unhex(("4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c6" + "0c2ef6ab4030fe8296248df163f44952"), 0, None)) and
                (
                    al_equal(tc13, acr_tls_pqc__unhex("530f8afbc74536b9a963b4f1c4cb738b", 0, None)) and
                    (
                        al_equal(tc14, acr_tls_pqc__unhex("cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919", 0, None)) and
                        (
                            al_equal(acr_tls_pqc__tls_record_open(k, iv, "", tc14), zero_bytes(16)) and
                            (
                                al_bool((acr_tls_pqc__tls_record_open(k, iv, "", bad) is None)) and
                                (
                                    al_bool((acr_tls_pqc__tls_record_open(k, iv, "x", tc14) is None)) and
                                    (
                                        al_bool((acr_tls_pqc__tls_record_open((zero_bytes(32) + bytes_byte(1)), iv, "", tc14) is None)) and
                                        (
                                            al_bool(al_num_eq(tls_key_cipher(k), 4866)) and
                                            (
                                                al_bool(al_num_eq(al_len(al_at(nx, 0)), 48)) and
                                                (
                                                    al_bool(al_num_eq(al_len(al_at(nx, 1)), 33)) and
                                                    (
                                                        al_bool(al_num_eq(al_len(al_at(nx, 2)), 12)) and
                                                        (
                                                            al_equal(al_at(nx, 0), hkdf_expand_label_h(48, sec, "traffic upd", "", 48)) and
                                                            (
                                                                al_bool(al_num_eq(acr_tls_pqc__tls_mldsa_level(acr_tls_pqc__tls_mldsa_scheme_kind(2309)), 65)) and
                                                                al_eq(acr_tls_pqc__tls_mldsa_scheme_kind(2055), sym("none"))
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

