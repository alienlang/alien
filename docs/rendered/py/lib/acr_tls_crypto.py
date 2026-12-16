# [Alien pure view (python) | 70 fns, 2 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls_crypto

# export: bytes-ct-eq, ascii-lower-byte, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, tls-cipher-key-len, tls-cipher-hash-len, tls-hash, tls-th, tls-hmac, tls-traffic-key, tls-traffic-iv, tls-key-cipher, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, hkdf-extract-h, hkdf-expand-label-h, derive-secret-h, sha384-impl, hmac-sha384-impl, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, mgf1-h, mgf1-sha256, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

import crypto_scalar25519

import result as r

import x509_crypto as x509c

# Accumulate differences in four lanes where possible; the trip count depends only on length.
# local
def acr_tls_crypto__bytes_ct_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    elif (al_wrap((i + 4)) <= n):
        return acr_tls_crypto__bytes_ct_eq_loop(a, b, al_wrap((i + 4)), n, (diff | (bytes_u32_at(a, i) ^ bytes_u32_at(b, i))))
    else:
        return acr_tls_crypto__bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time byte-string equality comparison for MAC/Finished verification.
def acr_tls_crypto__bytes_ct_eq(a: str, b: str) -> bool:
    na = al_len(a)
    nb = al_len(b)
    if (not al_num_eq(na, nb)):
        return None
    else:
        return acr_tls_crypto__bytes_ct_eq_loop(a, b, 0, na, 0)

# Lowercase one ASCII byte while leaving nonletters unchanged.
def acr_tls_crypto__ascii_lower_byte(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# XOR equal-length byte strings into sb without secret-indexed table lookups.
# local
# !unique: sb: !strbuf
def acr_tls_crypto__bytes_xor_loop(a: str, b: str, i: int, n: int, sb: Strbuf) -> str:
    if (i >= n):
        return strbuf_to_str(sb)
    else:
        return acr_tls_crypto__bytes_xor_loop(a, b, al_wrap((i + 1)), n, strbuf_push_byte_bang(sb, (al_at(a, i) ^ al_at(b, i))))

# XOR equal-length byte strings for the per-record nonce.
def acr_tls_crypto__bytes_xor(a: str, b: str) -> str:
    n = al_len(a)
    return acr_tls_crypto__bytes_xor_loop(a, b, 0, n, strbuf_new(n))

# Encode 16-bit big-endian.
def acr_tls_crypto__bytes_u16_be(v: int) -> str:
    return (bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Encode 24-bit big-endian.
def acr_tls_crypto__bytes_u24_be(v: int) -> str:
    return (bytes_byte(((v >> 16) & 255)) + bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Serialize an unsigned 32-bit word without shifting BigInts.
def acr_tls_crypto__bytes_u32_be(v: int) -> str:
    return (bytes_byte((v >> 24)) + bytes_byte((v >> 16)) + bytes_byte((v >> 8)) + bytes_byte(v))

# Represent an unsigned 64-bit word as two independent fixnum lanes.
@dataclass(frozen=True)
class AcrTlsCrypto__Word64:
    hi: int
    lo: int

# Serialize the two lanes most-significant first, including values beyond the fixnum range.
def acr_tls_crypto__word64_be(v: AcrTlsCrypto__Word64) -> str:
    return (acr_tls_crypto__bytes_u32_be(acr_tls_crypto__word64_hi(v)) + acr_tls_crypto__bytes_u32_be(acr_tls_crypto__word64_lo(v)))

# Read 16-bit big-endian from string.
def acr_tls_crypto__u16_be_at(s: str, i: int) -> int:
    return bytes_u16be_at(s, i)

# Read 24-bit big-endian from string.
def acr_tls_crypto__u24_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))

# Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
# (strict typing has no BigInt type; secret Ed25519 scalars use crypto_scalar25519 instead).
def acr_tls_crypto__decimal_to_le32(dec: str) -> str:
    number = al_int(dec)
    radix = 18446744073709551616
    hi = al_div(number, radix)
    hi2 = al_div(hi, radix)
    return (bytes_u64((number % radix)) + bytes_u64((hi % radix)) + bytes_u64((hi2 % radix)) + bytes_u64(al_div(hi2, radix)))

# Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
def acr_tls_crypto__le32_decimal(input: str) -> str:
    radix = 18446744073709551616
    return str((bytes_u64_at(input, 0) + (radix * (bytes_u64_at(input, 8) + (radix * (bytes_u64_at(input, 16) + (radix * bytes_u64_at(input, 24))))))))

# Mask a fixnum to the low 32 bits.
def acr_tls_crypto__u32(x: int) -> int:
    return (x & 4294967295)

# Fill n zero bytes into an exact-sized affine strbuf (CT-clean, zero bytes-u64 or sub calls).
# local
# !unique: sb: !strbuf
def acr_tls_crypto__zero_bytes_loop(n: int, sb: Strbuf) -> str:
    if (n <= 0):
        return strbuf_to_str(sb)
    elif (n >= 4):
        return acr_tls_crypto__zero_bytes_loop(al_wrap((n - 4)), strbuf_push_u32_bang(sb, 0))
    else:
        return acr_tls_crypto__zero_bytes_loop(al_wrap((n - 1)), strbuf_push_byte_bang(sb, 0))

# Build the zero padding bytes needed by HKDF, SHA-512 and AEAD.
def acr_tls_crypto__zero_bytes(n: int) -> str:
    if (n <= 0):
        return ""
    else:
        return acr_tls_crypto__zero_bytes_loop(n, strbuf_new(n))

# AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
# (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
def acr_tls_crypto__tls_cipher_key_len(cipher: int) -> int:
    if al_num_eq(cipher, 4865):
        return 16
    else:
        return 32

# Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32.
def acr_tls_crypto__tls_cipher_hash_len(cipher: int) -> int:
    if al_num_eq(cipher, 4866):
        return 48
    else:
        return 32

# Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise.
def acr_tls_crypto__tls_hash(hl: int, msg: str) -> str:
    if al_num_eq(hl, 48):
        return acr_tls_crypto__sha384_impl(msg)
    else:
        return sha256(msg)

# Transcript-Hash(msgs) under the negotiated suite's hash.
def acr_tls_crypto__tls_th(cipher: int, msgs: str) -> str:
    return acr_tls_crypto__tls_hash(acr_tls_crypto__tls_cipher_hash_len(cipher), msgs)

# HMAC with SHA-384 when hl is 48 and SHA-256 otherwise.
def acr_tls_crypto__tls_hmac(hl: int, key: str, msg: str) -> str:
    if al_num_eq(hl, 48):
        return acr_tls_crypto__hmac_sha384_impl(key, msg)
    else:
        return hmac_sha256(key, msg)

# Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
# (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
# 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
def acr_tls_crypto__tls_traffic_key(cipher: int, secret: str) -> str:
    k = acr_tls_crypto__hkdf_expand_label_h(acr_tls_crypto__tls_cipher_hash_len(cipher), secret, "key", "", acr_tls_crypto__tls_cipher_key_len(cipher))
    if al_num_eq(cipher, 4866):
        return (k + bytes_byte(2))
    else:
        return k

# Record protection IV (12 bytes) from a traffic secret under the suite's hash.
def acr_tls_crypto__tls_traffic_iv(cipher: int, secret: str) -> str:
    return acr_tls_crypto__hkdf_expand_label_h(acr_tls_crypto__tls_cipher_hash_len(cipher), secret, "iv", "", 12)

# Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303.
def acr_tls_crypto__tls_key_cipher(key: str) -> int:
    if al_num_eq(al_len(key), 16):
        return 4865
    elif al_num_eq(al_len(key), 33):
        return 4866
    else:
        return 4867

# HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash.
def acr_tls_crypto__hkdf_extract_h(hl: int, salt: str, ikm: str) -> str:
    return acr_tls_crypto__tls_hmac(hl, salt, ikm)

# HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
def acr_tls_crypto__hkdf_extract_impl(salt: str, ikm: str) -> str:
    return hmac_sha256(salt, ikm)

# Derive HKDF blocks with a one-byte counter into an exact-sized affine strbuf (zero 1-byte sub interning).
# local
# !unique: sb: !strbuf
def acr_tls_crypto__hkdf_expand_loop(hl: int, bsz: int, prk: str, info: str, n: int, done: int, i: int, prev: str, sb: Strbuf) -> str:
    if (done >= n):
        return strbuf_to_str(sb)
    else:
        mb: Strbuf = strbuf_new(al_wrap((al_wrap((al_len(prev) + al_len(info))) + 1)))  # !unique
        mb_2: Strbuf = strbuf_push_str_bang(mb, prev)  # !unique
        mb_3: Strbuf = strbuf_push_str_bang(mb_2, info)  # !unique
        mb_4: Strbuf = strbuf_push_byte_bang(mb_3, i)  # !unique
        block = acr_tls_crypto__tls_hmac(hl, prk, strbuf_to_str(mb_4))
        rem = al_wrap((n - done))
        if (rem >= bsz):
            sb1: Strbuf = strbuf_push_str_bang(sb, block)  # !unique
            return acr_tls_crypto__hkdf_expand_loop(hl, bsz, prk, info, n, al_wrap((done + bsz)), al_wrap((i + 1)), block, sb1)
        else:
            sb1: Strbuf = strbuf_push_slice_bang(sb, block, 0, rem)  # !unique
            return strbuf_to_str(sb1)

# Expand up to 255 hash blocks as required by RFC 5869 (stack-only native path for SHA-256, CT strbuf for SHA-384).
# local
def acr_tls_crypto__hkdf_expand_h(hl: int, prk: str, info: str, length: int) -> str:
    if (not (al_num_eq(hl, 32) or al_num_eq(hl, 48))):
        raise RuntimeError("Invalid HKDF hash length")
    elif ((length < 0) or (length > al_wrap((255 * hl)))):
        raise RuntimeError("Invalid HKDF output length")
    elif al_num_eq(hl, 32):
        return bytes_hkdf_sha256_expand(prk, info, length)
    else:
        return acr_tls_crypto__hkdf_expand_loop(hl, hl, prk, info, length, 0, 1, "", strbuf_new(length))

# Expand up to 255 SHA-256 blocks as required by RFC 5869 (stack-only native kernel).
def acr_tls_crypto__hkdf_expand_impl(prk: str, info: str, length: int) -> str:
    if ((length < 0) or (length > 8160)):
        raise RuntimeError("Invalid HKDF output length")
    else:
        return bytes_hkdf_sha256_expand(prk, info, length)

# Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash.
def acr_tls_crypto__hkdf_expand_label_h(hl: int, secret: str, label: str, context: str, length: int) -> str:
    if (not (al_num_eq(hl, 32) or al_num_eq(hl, 48))):
        raise RuntimeError("Invalid HKDF hash length")
    elif (al_equal(label, "") or
        (al_len(label) > 249) or
        (al_len(context) > 255) or
        (length < 0) or
        (length > al_wrap((255 * hl)))):
        raise RuntimeError("Invalid TLS HKDF label or length")
    elif al_num_eq(hl, 32):
        return bytes_hkdf_sha256_expand_label(secret, label, context, length)
    else:
        tls_label = ("tls13 " + label)
        ib: Strbuf = strbuf_new(al_wrap((4 + al_wrap((al_len(tls_label) + al_len(context))))))  # !unique
        ib_2: Strbuf = strbuf_push_byte_bang(ib, ((length >> 8) & 255))  # !unique
        ib_3: Strbuf = strbuf_push_byte_bang(ib_2, (length & 255))  # !unique
        ib_4: Strbuf = strbuf_push_byte_bang(ib_3, al_len(tls_label))  # !unique
        ib_5: Strbuf = strbuf_push_str_bang(ib_4, tls_label)  # !unique
        ib_6: Strbuf = strbuf_push_byte_bang(ib_5, al_len(context))  # !unique
        ib_7: Strbuf = strbuf_push_str_bang(ib_6, context)  # !unique
        return acr_tls_crypto__hkdf_expand_h(hl, secret, strbuf_to_str(ib_7), length)

# Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256, zero intermediate allocs).
def acr_tls_crypto__hkdf_expand_label_impl(secret: str, label: str, context: str, length: int) -> str:
    if (al_equal(label, "") or
        (al_len(label) > 249) or
        (al_len(context) > 255) or
        (length < 0) or
        (length > 8160)):
        raise RuntimeError("Invalid TLS HKDF label or length")
    else:
        return bytes_hkdf_sha256_expand_label(secret, label, context, length)

# Derive-Secret(secret, label, messages) for the hl-byte hash.
def acr_tls_crypto__derive_secret_h(hl: int, secret: str, label: str, messages: str) -> str:
    return acr_tls_crypto__hkdf_expand_label_h(hl, secret, label, acr_tls_crypto__tls_hash(hl, messages), hl)

# Derive-Secret for TLS 1.3 key schedule.
def acr_tls_crypto__derive_secret_impl(secret: str, label: str, messages: str) -> str:
    return acr_tls_crypto__derive_secret_h(32, secret, label, messages)

# 32 zero bytes for HKDF inputs.
def acr_tls_crypto__zero_key() -> str:
    return acr_tls_crypto__zero_bytes(32)

# Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
def acr_tls_crypto__tls13_derive_hs_secrets(shared_secret: str, hello_hash: str, key_len: int) -> dict[str, str]:
    early_secret = acr_tls_crypto__hkdf_extract_impl(acr_tls_crypto__zero_key(), acr_tls_crypto__zero_key())
    derived = acr_tls_crypto__derive_secret_impl(early_secret, "derived", "")
    hs_secret = acr_tls_crypto__hkdf_extract_impl(derived, shared_secret)
    c_hs = acr_tls_crypto__hkdf_expand_label_impl(hs_secret, "c hs traffic", hello_hash, 32)
    s_hs = acr_tls_crypto__hkdf_expand_label_impl(hs_secret, "s hs traffic", hello_hash, 32)
    c_key = acr_tls_crypto__hkdf_expand_label_impl(c_hs, "key", "", key_len)
    c_iv = acr_tls_crypto__hkdf_expand_label_impl(c_hs, "iv", "", 12)
    s_key = acr_tls_crypto__hkdf_expand_label_impl(s_hs, "key", "", key_len)
    s_iv = acr_tls_crypto__hkdf_expand_label_impl(s_hs, "iv", "", 12)
    return {
        sym("hs-secret"): hs_secret,
        sym("c-hs"): c_hs,
        sym("s-hs"): s_hs,
        sym("c-key"): c_key,
        sym("c-iv"): c_iv,
        sym("s-key"): s_key,
        sym("s-iv"): s_iv
    }

# Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished.
def acr_tls_crypto__tls13_derive_app_secrets(hs_secret: str, full_hash: str, cipher: int) -> dict[str, str]:
    hl = acr_tls_crypto__tls_cipher_hash_len(cipher)
    derived = acr_tls_crypto__derive_secret_h(hl, hs_secret, "derived", "")
    master = acr_tls_crypto__hkdf_extract_h(hl, derived, acr_tls_crypto__zero_bytes(hl))
    c_ap = acr_tls_crypto__hkdf_expand_label_h(hl, master, "c ap traffic", full_hash, hl)
    s_ap = acr_tls_crypto__hkdf_expand_label_h(hl, master, "s ap traffic", full_hash, hl)
    return {
        sym("c-key"): acr_tls_crypto__tls_traffic_key(cipher, c_ap),
        sym("c-iv"): acr_tls_crypto__tls_traffic_iv(cipher, c_ap),
        sym("s-key"): acr_tls_crypto__tls_traffic_key(cipher, s_ap),
        sym("s-iv"): acr_tls_crypto__tls_traffic_iv(cipher, s_ap),
        sym("c-ap"): c_ap,
        sym("s-ap"): s_ap
    }

# Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one.
def acr_tls_crypto__tls13_finished_verify(base_key: str, th: str) -> str:
    hl = (48 if al_num_eq(al_len(base_key), 48) else 32)
    fk = acr_tls_crypto__hkdf_expand_label_h(hl, base_key, "finished", "", hl)
    return acr_tls_crypto__tls_hmac(hl, fk, th)

# Add two SHA-512 words, propagating the low-lane carry before truncating.
def acr_tls_crypto__word64_add(a: AcrTlsCrypto__Word64, b: AcrTlsCrypto__Word64) -> AcrTlsCrypto__Word64:
    lo = al_wrap((acr_tls_crypto__word64_lo(a) + acr_tls_crypto__word64_lo(b)))
    return acr_tls_crypto__make_word64(
        acr_tls_crypto__u32(al_wrap((al_wrap((acr_tls_crypto__word64_hi(a) + acr_tls_crypto__word64_hi(b))) + (lo >> 32)))),
        acr_tls_crypto__u32(lo)
    )

# Compute the raw, 64-byte SHA-512 digest (`bytes-sha512` runtime builtin).
def acr_tls_crypto__sha512_impl(msg: str) -> str:
    return bytes_sha512(msg)

# Compute the raw, 48-byte SHA-384 digest (`bytes-sha384` runtime builtin).
def acr_tls_crypto__sha384_impl(msg: str) -> str:
    return bytes_sha384(msg)

# XOR every byte of s[0..n) with the constant c without secret-indexed table lookups.
# local
# !unique: sb: !strbuf
def acr_tls_crypto__xor_const_bytes(s: str, c: int, i: int, n: int, sb: Strbuf) -> str:
    if (i >= n):
        return strbuf_to_str(sb)
    else:
        return acr_tls_crypto__xor_const_bytes(s, c, al_wrap((i + 1)), n, strbuf_push_byte_bang(sb, (al_at(s, i) ^ c)))

# RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first).
def acr_tls_crypto__hmac_sha384_impl(key: str, msg: str) -> str:
    k = (acr_tls_crypto__sha384_impl(key) if (al_len(key) > 128) else key)
    kb = (k + acr_tls_crypto__zero_bytes(al_wrap((128 - al_len(k)))))
    return acr_tls_crypto__sha384_impl((acr_tls_crypto__xor_const_bytes(kb, 92, 0, 128, strbuf_new(128)) + acr_tls_crypto__sha384_impl((acr_tls_crypto__xor_const_bytes(kb, 54, 0, 128, strbuf_new(128)) + msg))))

# Expand Ed25519 secret: returns (cons scalar prefix).
def acr_tls_crypto__ed_expand_secret(seed: str) -> tuple[str, str]:
    h = acr_tls_crypto__sha512_impl(seed)
    a_bytes = al_sub(h, 0, 32)
    b0 = (al_at(a_bytes, 0) & 248)
    b31 = ((al_at(a_bytes, 31) & 63) | 64)
    a = (bytes_byte(b0) + al_sub(a_bytes, 1, 31) + bytes_byte(b31))
    return cons(a, al_sub(h, 32, 64))

# Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
# crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
def acr_tls_crypto__ed_hash_to_scalar(h: str) -> str:
    return ed_reduce64_ct(h)

# Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
# it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
@dataclass(frozen=True)
class AcrTlsCrypto__P256Point:
    x: str
    y: str
    z: str

# Return the P-256 identity point.
# local
def acr_tls_crypto__p256_infinity() -> AcrTlsCrypto__P256Point:
    return acr_tls_crypto__make_p256point("0", "1", "0")

# Double a Jacobian point using the a=-3 formulas from SEC 1.
# local
def acr_tls_crypto__p256_double(p: AcrTlsCrypto__P256Point) -> AcrTlsCrypto__P256Point:
    y = al_int(acr_tls_crypto__p256point_y(p))
    z = al_int(acr_tls_crypto__p256point_z(p))
    if (al_num_eq(z, 0) or al_num_eq(y, 0)):
        return acr_tls_crypto__p256_infinity()
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        x = al_int(acr_tls_crypto__p256point_x(p))
        yy = ((y * y) % pp)
        yyyy = ((yy * yy) % pp)
        zz = ((z * z) % pp)
        s = ((4 * (x * yy)) % pp)
        m = ((3 * (((x - zz) % pp) * ((x + zz) % pp))) % pp)
        nx = (((m * m) - (2 * s)) % pp)
        ny = (((m * ((s - nx) % pp)) - (8 * yyyy)) % pp)
        nz = ((2 * (y * z)) % pp)
        return acr_tls_crypto__make_p256point(str(nx), str(ny), str(nz))

# Add two Jacobian points, handling identity, equality and opposite points explicitly.
# local
def acr_tls_crypto__p256_add(p: AcrTlsCrypto__P256Point, q: AcrTlsCrypto__P256Point) -> AcrTlsCrypto__P256Point:
    pz = al_int(acr_tls_crypto__p256point_z(p))
    qz = al_int(acr_tls_crypto__p256point_z(q))
    if al_num_eq(pz, 0):
        return q
    elif al_num_eq(qz, 0):
        return p
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        z1z1 = ((pz * pz) % pp)
        z2z2 = ((qz * qz) % pp)
        u1 = ((al_int(acr_tls_crypto__p256point_x(p)) * z2z2) % pp)
        u2 = ((al_int(acr_tls_crypto__p256point_x(q)) * z1z1) % pp)
        s1 = ((al_int(acr_tls_crypto__p256point_y(p)) * (qz * z2z2)) % pp)
        s2 = ((al_int(acr_tls_crypto__p256point_y(q)) * (pz * z1z1)) % pp)
        if al_num_eq(u1, u2):
            if al_num_eq(s1, s2):
                return acr_tls_crypto__p256_double(p)
            else:
                return acr_tls_crypto__p256_infinity()
        else:
            h = ((u2 - u1) % pp)
            r_2 = ((s2 - s1) % pp)
            hh = ((h * h) % pp)
            hhh = ((h * hh) % pp)
            v = ((u1 * hh) % pp)
            nx = ((((r_2 * r_2) - hhh) - (2 * v)) % pp)
            ny = (((r_2 * ((v - nx) % pp)) - (s1 * hhh)) % pp)
            nz = ((h * (pz * qz)) % pp)
            return acr_tls_crypto__make_p256point(str(nx), str(ny), str(nz))

# Multiply a public P-256 point with double-and-add using a serialized scalar.
# local
def acr_tls_crypto__p256_mul_loop(k_str: str, p: AcrTlsCrypto__P256Point, acc: AcrTlsCrypto__P256Point) -> AcrTlsCrypto__P256Point:
    k = al_int(k_str)
    if al_num_eq(k, 0):
        return acc
    else:
        return acr_tls_crypto__p256_mul_loop(str(al_div(k, 2)), acr_tls_crypto__p256_double(p), (acr_tls_crypto__p256_add(acc, p) if al_num_eq((k % 2), 1) else acc))

# Convert a non-infinity Jacobian x coordinate to serialized affine form.
# local
def acr_tls_crypto__p256_affine_x(p: AcrTlsCrypto__P256Point) -> str:
    pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
    zi = x509c.mod_pow((al_int(acr_tls_crypto__p256point_z(p)) % pp), (pp - 2), pp)
    zi2 = ((zi * zi) % pp)
    return str(((al_int(acr_tls_crypto__p256point_x(p)) * zi2) % pp))

# Validate and decode an uncompressed SEC1 P-256 public point.
def acr_tls_crypto__p256_decode_public(wire: str) -> AcrTlsCrypto__P256Point | None:
    if ((not al_num_eq(al_len(wire), 65)) or (not al_num_eq(al_at(wire, 0), 4))):
        return None
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        x = x509c.bytes_to_uint(al_sub(wire, 1, 33))
        y = x509c.bytes_to_uint(al_sub(wire, 33, 65))
        if ((x >= pp) or
            (y >= pp) or
            (not al_num_eq(((y * y) % pp), (((((x * x) * x) - (3 * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291) % pp)))):
            return None
        else:
            return acr_tls_crypto__make_p256point(str(x), str(y), "1")

# Parse one canonical positive DER INTEGER and return its value and next offset.
# local
def acr_tls_crypto__der_positive_integer(s: str, off: int, end: int) -> tuple[str, int] | None:
    if ((al_wrap((off + 2)) > end) or (not al_num_eq(al_at(s, off), 2))):
        return None
    else:
        n = al_at(s, al_wrap((off + 1)))
        start = al_wrap((off + 2))
        next = al_wrap((start + n))
        if (al_num_eq(n, 0) or
            (n >= 128) or
            (next > end) or
            (not al_num_eq((al_at(s, start) & 128), 0)) or
            ((n > 1) and
                al_num_eq(al_at(s, start), 0) and
                al_num_eq((al_at(s, al_wrap((start + 1))) & 128), 0))):
            return None
        else:
            return cons(str(x509c.bytes_to_uint(al_sub(s, start, next))), next)

# Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
# local
def acr_tls_crypto__ecdsa_der_rs(sig: str) -> tuple[str, str] | None:
    if ((al_len(sig) < 6) or
        (not al_num_eq(al_at(sig, 0), 48)) or
        (not al_num_eq(al_at(sig, 1), al_wrap((al_len(sig) - 2)))) or
        (al_len(sig) >= 128)):
        return None
    else:
        r_2 = acr_tls_crypto__der_positive_integer(sig, 2, al_len(sig))
        if (r_2 is None):
            return None
        else:
            s = acr_tls_crypto__der_positive_integer(sig, tail(r_2), al_len(sig))
            if ((s is None) or (not al_num_eq(tail(s), al_len(sig)))):
                return None
            else:
                return cons(head(r_2), head(s))

# Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
def acr_tls_crypto__ecdsa_p256_verify_impl(public_key: str, msg: str, signature: str) -> bool:
    q = acr_tls_crypto__p256_decode_public(public_key)
    rs = acr_tls_crypto__ecdsa_der_rs(signature)
    if ((q is None) or (rs is None)):
        return None
    else:
        pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
        r_2 = al_int(head(rs))
        s = al_int(tail(rs))
        if ((r_2 <= 0) or (r_2 >= pn) or (s <= 0) or (s >= pn)):
            return None
        else:
            w = x509c.mod_pow((s % pn), (pn - 2), pn)
            z = x509c.bytes_to_uint(sha256(msg))
            u1 = ((z * w) % pn)
            u2 = ((r_2 * w) % pn)
            g = acr_tls_crypto__make_p256point(
                "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                "1"
            )
            rpoint = acr_tls_crypto__p256_add(acr_tls_crypto__p256_mul_loop(str(u1), g, acr_tls_crypto__p256_infinity()), acr_tls_crypto__p256_mul_loop(str(u2), q, acr_tls_crypto__p256_infinity()))
            return (
                al_bool((not al_num_eq(al_int(acr_tls_crypto__p256point_z(rpoint)), 0))) and
                al_bool(al_num_eq((al_int(acr_tls_crypto__p256_affine_x(rpoint)) % pn), r_2))
            )

# A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
# radix-2^52 limbs by x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
def acr_tls_crypto__p256_scalar_ok(d: str) -> bool:
    return x509c.p256_scalar_ok_p(d)

# Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
# with the constant-time fixed-window Montgomery ladder of x509_crypto.
def acr_tls_crypto__ecdsa_p256_public_key_impl(private_key: str) -> str | None:
    __xar_m = x509c.p256_public_key(private_key)
    if False:
        return pub
    elif False:
        return None
    else:
        return None

# Minimal positive DER INTEGER for a 32-byte unsigned big-endian public value (zero bytes stripped from i).
# local
def acr_tls_crypto__der_uint32_bytes(v: str, i: int) -> str:
    if ((i < 31) and al_num_eq(al_at(v, i), 0)):
        return acr_tls_crypto__der_uint32_bytes(v, al_wrap((i + 1)))
    elif (al_at(v, i) >= 128):
        return acr_tls_crypto__der_wrap(2, (bytes_byte(0) + al_sub(v, i, 32)))
    else:
        return acr_tls_crypto__der_wrap(2, al_sub(v, i, 32))

# Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
# 1 <= d < n. The secret scalars d, k, k^-1 and s stay in x509_crypto fixed-limb Montgomery arithmetic.
def acr_tls_crypto__ecdsa_p256_sign_impl(private_key: str, msg: str) -> str | None:
    __xar_m = x509c.p256_sign(private_key, msg)
    if False:
        return acr_tls_crypto__der_seq((acr_tls_crypto__der_uint32_bytes(head(rs), 0) + acr_tls_crypto__der_uint32_bytes(tail(rs), 0)))
    elif False:
        return None
    else:
        return None

# Expand RFC 8017 MGF1 blocks (hl=32 SHA-256 or hl=48 SHA-384) into an exact-sized affine strbuf (zero sub interning).
# local
# !unique: sb: !strbuf
def acr_tls_crypto__mgf1_loop(hl: int, seed: str, mask_len: int, done: int, counter: int, sb: Strbuf) -> str:
    if (done >= mask_len):
        return strbuf_to_str(sb)
    else:
        mb: Strbuf = strbuf_new(al_wrap((al_len(seed) + 4)))  # !unique
        mb_2: Strbuf = strbuf_push_str_bang(mb, seed)  # !unique
        mb_3: Strbuf = strbuf_push_byte_bang(mb_2, ((counter >> 24) & 255))  # !unique
        mb_4: Strbuf = strbuf_push_byte_bang(mb_3, ((counter >> 16) & 255))  # !unique
        mb_5: Strbuf = strbuf_push_byte_bang(mb_4, ((counter >> 8) & 255))  # !unique
        mb_6: Strbuf = strbuf_push_byte_bang(mb_5, (counter & 255))  # !unique
        block = acr_tls_crypto__tls_hash(hl, strbuf_to_str(mb_6))
        rem = al_wrap((mask_len - done))
        if (rem >= hl):
            sb1: Strbuf = strbuf_push_str_bang(sb, block)  # !unique
            return acr_tls_crypto__mgf1_loop(hl, seed, mask_len, al_wrap((done + hl)), al_wrap((counter + 1)), sb1)
        else:
            sb1: Strbuf = strbuf_push_slice_bang(sb, block, 0, rem)  # !unique
            return strbuf_to_str(sb1)

# RFC 8017 MGF1 using SHA-256 (hl=32) or SHA-384 (hl=48) with exact pre-sized strbuf output.
def acr_tls_crypto__mgf1_h(hl: int, seed: str, mask_len: int) -> str:
    if (not (al_num_eq(hl, 32) or al_num_eq(hl, 48))):
        raise RuntimeError("Invalid MGF1 hash length")
    elif ((mask_len < 0) or (mask_len > al_wrap((4294967296 * hl)))):
        raise RuntimeError("Invalid MGF1 mask length")
    elif al_num_eq(mask_len, 0):
        return ""
    else:
        return acr_tls_crypto__mgf1_loop(hl, seed, mask_len, 0, 0, strbuf_new(mask_len))

# MGF1 with SHA-256.
def acr_tls_crypto__mgf1_sha256(seed: str, mask_len: int) -> str:
    return acr_tls_crypto__mgf1_h(32, seed, mask_len)

# Require a run of zero bytes followed by the PSS 0x01 delimiter.
# local
def acr_tls_crypto__pss_db_prefix_ok(db: str, i: int, one: int) -> bool:
    if al_num_eq(i, one):
        return al_bool(al_num_eq(al_at(db, i), 1))
    elif (not al_num_eq(al_at(db, i), 0)):
        return None
    else:
        return acr_tls_crypto__pss_db_prefix_ok(db, al_wrap((i + 1)), one)

# Recover a fixed-width RSA encoded message using binary BigInt arithmetic after checking lengths up front.
# local
def acr_tls_crypto__rsa_recover(modulus: str, exponent: int, signature: str) -> str | None:
    k = al_len(modulus)
    if ((k < 256) or
        (k > 512) or
        (not al_num_eq(al_len(signature), k)) or
        (exponent <= 1) or
        al_num_eq((exponent & 1), 0) or
        (not al_num_eq((al_at(modulus, 0) & 128), 128)) or
        al_num_eq((al_at(modulus, al_wrap((k - 1))) & 1), 0)):
        return None
    else:
        n = x509c.bytes_to_uint(modulus)
        s = x509c.bytes_to_uint(signature)
        if ((s >= n) or al_num_eq(n, 0)):
            return None
        else:
            __xar_m = x509c.uint_to_bytes_be(x509c.mod_pow(s, exponent, n), k)
            if False:
                return b
            elif False:
                return None
            else:
                return None

# Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
def acr_tls_crypto__rsa_pss_sha256_verify_impl(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    em = acr_tls_crypto__rsa_recover(modulus, exponent, signature)
    if (em is None):
        return None
    else:
        em_len = al_len(em)
        em_bits = al_wrap((al_wrap((em_len * 8)) - 1))
        unused = al_wrap((al_wrap((em_len * 8)) - em_bits))
        db_len = al_wrap((em_len - 33))
        if ((db_len <= 32) or
            (unused < 1) or
            (unused > 8) or
            (not al_num_eq(al_at(em, al_wrap((em_len - 1))), 188))):
            return None
        else:
            masked = al_sub(em, 0, db_len)
            h = al_sub(em, db_len, al_wrap((em_len - 1)))
            mask = acr_tls_crypto__mgf1_sha256(h, db_len)
            db0 = acr_tls_crypto__bytes_xor(masked, mask)
            top_mask = (255 >> (unused & 63))
            db = (bytes_byte((al_at(db0, 0) & top_mask)) + al_sub(db0, 1, db_len))
            one = al_wrap((db_len - 33))
            salt = al_sub(db, al_wrap((db_len - 32)), db_len)
            hp = sha256((acr_tls_crypto__zero_bytes(8) + sha256(msg) + salt))
            return (
                (
                    acr_tls_crypto__bytes_ct_eq(h, hp)
                    if al_truthy(acr_tls_crypto__pss_db_prefix_ok(db, 0, one))
                    else None
                )
                if al_num_eq((al_at(masked, 0) & (top_mask ^ 255)), 0)
                else None
            )

# Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
def acr_tls_crypto__rsa_pkcs1_sha256_verify_impl(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    em = acr_tls_crypto__rsa_recover(modulus, exponent, signature)
    prefix = (bytes_byte(48) + bytes_byte(49) + bytes_byte(48) + bytes_byte(13) + bytes_byte(6) + bytes_byte(9) + bytes_byte(96) + bytes_byte(134) + bytes_byte(72) + bytes_byte(1) + bytes_byte(101) + bytes_byte(3) + bytes_byte(4) + bytes_byte(2) + bytes_byte(1) + bytes_byte(5) + bytes_byte(0) + bytes_byte(4) + bytes_byte(32))
    if (em is None):
        return None
    else:
        tail_2 = (prefix + sha256(msg))
        sep = al_wrap((al_len(em) - al_len(tail_2)))
        ps_end = al_wrap((sep - 1))
        return (
            (
                (
                    (
                        (
                            acr_tls_crypto__bytes_ct_eq(al_sub(em, sep, al_len(em)), tail_2)
                            if al_num_eq(al_at(em, ps_end), 0)
                            else None
                        )
                        if al_truthy(acr_tls_crypto__rsa_pkcs_padding_ok(em, 2, ps_end))
                        else None
                    )
                    if al_num_eq(al_at(em, 1), 1)
                    else None
                )
                if al_num_eq(al_at(em, 0), 0)
                else None
            )
            if (ps_end >= 10)
            else None
        )

# Check every PKCS1 v1.5 padding byte is 0xff.
# local
def acr_tls_crypto__rsa_pkcs_padding_ok(em: str, i: int, end: int) -> bool:
    return (
        True
        if (i >= end)
        else (
            acr_tls_crypto__rsa_pkcs_padding_ok(em, al_wrap((i + 1)), end)
            if al_num_eq(al_at(em, i), 255)
            else None
        )
    )

# DER encode length.
# local
def acr_tls_crypto__der_length(n: int) -> str:
    if (n < 128):
        return bytes_byte(n)
    elif (n < 256):
        return (bytes_byte(129) + bytes_byte(n))
    else:
        return (bytes_byte(130) + acr_tls_crypto__bytes_u16_be(n))

# DER wrap content with tag.
def acr_tls_crypto__der_wrap(tag: int, content: str) -> str:
    return (bytes_byte(tag) + acr_tls_crypto__der_length(al_len(content)) + content)

# DER SEQUENCE.
def acr_tls_crypto__der_seq(content: str) -> str:
    return acr_tls_crypto__der_wrap(48, content)

# DER BIT STRING with 0 unused bits.
def acr_tls_crypto__der_bitstring(content: str) -> str:
    return acr_tls_crypto__der_wrap(3, (bytes_byte(0) + content))

# Ed25519 OID: 1.3.101.112.
def acr_tls_crypto__ed25519_oid() -> str:
    return (bytes_byte(6) + bytes_byte(3) + bytes_byte(43) + bytes_byte(101) + bytes_byte(112))

