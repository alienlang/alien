# [Alien pure view (python) | 114 fns, 2 structs | 3 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls_crypto

# export: bytes-ct-eq, ascii-lower-byte, random32, random32-pair, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, field, fp-small, fp-load, fp-to-bytes, fp-eq, fp-select-limb, scalar-bit, x25519-clamp-scalar, tls-cipher-key-len, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-d2, ed-d, ed-by, ed-sqrt-minus-one, ed-bx, ed-identity, ed-table-store, ed-table-entry, ed-comb-digits, ed-comb-entry, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

import acr_net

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

# Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
# local
# !caps: !fs-ro
def acr_tls_crypto__random_uuid() -> str:
    u = read_file("/proc/sys/kernel/random/uuid")
    if al_num_eq(al_len(u), 37):
        return u
    else:
        raise RuntimeError("Could not read kernel random UUID")

# Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
# !caps: !fs-ro
def acr_tls_crypto__random32() -> str:
    return sha256((acr_tls_crypto__random_uuid() + acr_tls_crypto__random_uuid() + acr_tls_crypto__random_uuid()))

# Two independent 32-byte secrets (an ephemeral X25519 key and a hello random) expanded with HKDF from one
# random32 seed, so a handshake reads the kernel UUID source three times instead of six.
# !caps: !fs-ro
def acr_tls_crypto__random32_pair() -> tuple[str, str]:
    seed = acr_tls_crypto__random32()
    return cons(
        acr_tls_crypto__hkdf_expand_label_impl(seed, "alien key share", "", 32),
        acr_tls_crypto__hkdf_expand_label_impl(seed, "alien hello random", "", 32)
    )

# XOR equal-length byte strings from end to front to produce a forward byte list.
# local
def acr_tls_crypto__bytes_xor_loop(a: str, b: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_tls_crypto__bytes_xor_loop(a, b, al_wrap((i - 1)), cons(bytes_byte((al_at(a, i) ^ al_at(b, i))), acc))

# XOR equal-length byte strings for the per-record nonce.
def acr_tls_crypto__bytes_xor(a: str, b: str) -> str:
    return acr_tls_crypto__bytes_xor_loop(a, b, al_wrap((al_len(a) - 1)), None)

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
    return (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))

# Read 24-bit big-endian from string.
def acr_tls_crypto__u24_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))

# Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
# local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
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

# Build n zero bytes eight at a time; private so its recursion skips the exported entry checks.
# local
def acr_tls_crypto__zero_bytes_run(n: int) -> str:
    if (n <= 8):
        return al_sub(bytes_u64(0), 0, n)
    else:
        return (bytes_u64(0) + acr_tls_crypto__zero_bytes_run(al_wrap((n - 8))))

# Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
def acr_tls_crypto__zero_bytes(n: int) -> str:
    return acr_tls_crypto__zero_bytes_run(n)

# Ten limbs in radix 2^25.5 (26 bits for even limbs, 25 for odd) span exactly 255 bits; 2^255 folds to 19
# modulo p. Limbs are kept nonnegative.
type AcrTlsCrypto__Field = Annotated[list[int], 10]

# Build the public field constants smaller than one limb.
def acr_tls_crypto__fp_small(x: int) -> AcrTlsCrypto__Field:
    return map_put(([0] * 10), 0, x)

# Bit width of limb i.
# local
def acr_tls_crypto__fp_width(i: int) -> int:
    if al_num_eq((i & 1), 0):
        return 26
    else:
        return 25

# Load little-endian bytes into limbs i.. through a bit accumulator (always under 34 bits), ignoring bit 255.
# local
def acr_tls_crypto__fp_load_bits(s: str, b: int, acc: int, nbits: int, i: int, v: Annotated[list[int], 10]) -> AcrTlsCrypto__Field:
    if al_num_eq(i, 10):
        return v
    elif (nbits >= acr_tls_crypto__fp_width(i)):
        v_2: Annotated[list[int], 10] = map_put(v, i, (acc & al_wrap((al_wrap((1 << (acr_tls_crypto__fp_width(i) & 63))) - 1))))
        return acr_tls_crypto__fp_load_bits(s, b, (acc >> (acr_tls_crypto__fp_width(i) & 63)), al_wrap((nbits - acr_tls_crypto__fp_width(i))), al_wrap((i + 1)), v_2)
    else:
        return acr_tls_crypto__fp_load_bits(s, al_wrap((b + 1)), (acc | al_wrap((al_at(s, b) << (nbits & 63)))), al_wrap((nbits + 8)), i, v)

# Load a 32-byte little-endian field element, ignoring bit 255.
def acr_tls_crypto__fp_load(s: str) -> AcrTlsCrypto__Field:
    return acr_tls_crypto__fp_load_bits(s, 0, 0, 0, 0, ([0] * 10))

# Copy limbs i.. of a into the unique vector v.
# local
def acr_tls_crypto__fp_copy(a: AcrTlsCrypto__Field, v: Annotated[list[int], 10], i: int) -> Annotated[list[int], 10]:
    if al_num_eq(i, 10):
        return v
    else:
        v_2: Annotated[list[int], 10] = map_put(v, i, al_vec_ref(a, i))
        return acr_tls_crypto__fp_copy(a, v_2, al_wrap((i + 1)))

# One carry pass from limb i with incoming carry c, masking each limb to its width; the carry out of limb 9 is
# added back to limb 0 times fold (19, or 0 to drop bit 255).
# local
def acr_tls_crypto__fp_norm_pass(v: Annotated[list[int], 10], i: int, c: int, fold: int) -> Annotated[list[int], 10]:
    if al_num_eq(i, 10):
        x = al_wrap((v[0] + al_wrap((c * fold))))
        v_2: Annotated[list[int], 10] = map_put(v, 0, x)
        return v_2
    else:
        x = al_wrap((al_vec_ref(v, i) + c))
        v_2: Annotated[list[int], 10] = map_put(v, i, (x & al_wrap((al_wrap((1 << (acr_tls_crypto__fp_width(i) & 63))) - 1))))
        return acr_tls_crypto__fp_norm_pass(v_2, al_wrap((i + 1)), (x >> (acr_tls_crypto__fp_width(i) & 63)), fold)

# Two carry passes bring a reduced element (every limb within its width except limb 1, below 2^25 + 2^13) into
# [0, 2^255) with every limb within its width.
# local
def acr_tls_crypto__fp_normalize(a: AcrTlsCrypto__Field) -> AcrTlsCrypto__Field:
    v: Annotated[list[int], 10] = acr_tls_crypto__fp_norm_pass(acr_tls_crypto__fp_copy(a, ([0] * 10), 0), 0, 0, 19)
    return acr_tls_crypto__fp_norm_pass(v, 0, 0, 19)

# Carry out of limb 9 when 19 is added to normalized limbs: 1 exactly when the value is at least p.
# local
def acr_tls_crypto__fp_ge_p(v: AcrTlsCrypto__Field, i: int, c: int) -> int:
    if al_num_eq(i, 10):
        return c
    else:
        return acr_tls_crypto__fp_ge_p(v, al_wrap((i + 1)), (al_wrap((al_vec_ref(v, i) + c)) >> (acr_tls_crypto__fp_width(i) & 63)))

# Pack normalized limbs i.. into little-endian bytes through a bit accumulator (always under 34 bits).
# local
def acr_tls_crypto__fp_pack(v: AcrTlsCrypto__Field, i: int, acc: int, nbits: int, out: list[str]) -> str:
    if (nbits >= 8):
        return acr_tls_crypto__fp_pack(v, i, (acc >> 8), al_wrap((nbits - 8)), cons(bytes_byte((acc & 255)), out))
    elif al_num_eq(i, 10):
        return bytes_concat(reverse(cons(bytes_byte(acc), out)))
    else:
        return acr_tls_crypto__fp_pack(v, al_wrap((i + 1)), (acc | al_wrap((al_vec_ref(v, i) << (nbits & 63)))), al_wrap((nbits + acr_tls_crypto__fp_width(i))), out)

# Canonical 32-byte encoding without data-dependent branches: after normalizing into [0, 2^255), p is subtracted
# (add 19, drop bit 255) exactly when the value is at least p.
def acr_tls_crypto__fp_to_bytes(a: AcrTlsCrypto__Field) -> str:
    n = acr_tls_crypto__fp_normalize(a)
    x0 = al_wrap((n[0] + al_wrap((19 * acr_tls_crypto__fp_ge_p(n, 0, 19)))))
    v: Annotated[list[int], 10] = acr_tls_crypto__fp_copy(n, ([0] * 10), 0)
    v_2: Annotated[list[int], 10] = map_put(v, 0, x0)
    return acr_tls_crypto__fp_pack(acr_tls_crypto__fp_norm_pass(v_2, 0, 0, 0), 0, 0, 0, None)

# Public curve-point validation compares canonical field encodings.
def acr_tls_crypto__fp_eq(a: AcrTlsCrypto__Field, b: AcrTlsCrypto__Field) -> bool:
    return al_equal(acr_tls_crypto__fp_to_bytes(a), acr_tls_crypto__fp_to_bytes(b))

# One limb of a masked coordinate selection.
def acr_tls_crypto__fp_select_limb(a: AcrTlsCrypto__Field, b: AcrTlsCrypto__Field, mask: int, i: int) -> int:
    x = al_vec_ref(a, i)
    return (x ^ (mask & (x ^ al_vec_ref(b, i))))

# Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
def acr_tls_crypto__scalar_bit(s: str, i: int) -> int:
    return ((al_at(s, (i >> 3)) >> ((i & 7) & 63)) & 1)

# Clear the low three bits and top bit, then set bit 254 (RFC 7748).
def acr_tls_crypto__x25519_clamp_scalar(k: str) -> str:
    return (bytes_byte((al_at(k, 0) & 248)) + al_sub(k, 1, 31) + bytes_byte(((al_at(k, 31) & 127) | 64)))

# AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
def acr_tls_crypto__tls_cipher_key_len(cipher: int) -> int:
    if al_num_eq(cipher, 4865):
        return 16
    else:
        return 32

# HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
def acr_tls_crypto__hkdf_extract_impl(salt: str, ikm: str) -> str:
    return hmac_sha256(salt, ikm)

# Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
# local
def acr_tls_crypto__hkdf_expand_loop(prk: str, info: str, n: int, i: int, prev: str, acc: str) -> str:
    if (al_len(acc) >= n):
        return al_sub(acc, 0, n)
    else:
        block = hmac_sha256(prk, (prev + info + bytes_byte(i)))
        return acr_tls_crypto__hkdf_expand_loop(prk, info, n, al_wrap((i + 1)), block, (acc + block))

# Expand up to 255 SHA-256 blocks as required by RFC 5869.
def acr_tls_crypto__hkdf_expand_impl(prk: str, info: str, length: int) -> str:
    if ((length < 0) or (length > 8160)):
        raise RuntimeError("Invalid HKDF output length")
    else:
        return acr_tls_crypto__hkdf_expand_loop(prk, info, length, 1, "", "")

# Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
def acr_tls_crypto__hkdf_expand_label_impl(secret: str, label: str, context: str, length: int) -> str:
    tls_label = ("tls13 " + label)
    if (al_equal(label, "") or
        (al_len(tls_label) > 255) or
        (al_len(context) > 255) or
        (length < 0) or
        (length > 8160)):
        raise RuntimeError("Invalid TLS HKDF label or length")
    else:
        return acr_tls_crypto__hkdf_expand_impl(secret, (acr_tls_crypto__bytes_u16_be(length) + bytes_byte(al_len(tls_label)) + tls_label + bytes_byte(al_len(context)) + context), length)

# Derive-Secret for TLS 1.3 key schedule.
def acr_tls_crypto__derive_secret_impl(secret: str, label: str, messages: str) -> str:
    return acr_tls_crypto__hkdf_expand_label_impl(secret, label, sha256(messages), 32)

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

# Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
def acr_tls_crypto__tls13_derive_app_secrets(hs_secret: str, full_hash: str, key_len: int) -> dict[str, str]:
    derived = acr_tls_crypto__derive_secret_impl(hs_secret, "derived", "")
    master = acr_tls_crypto__hkdf_extract_impl(derived, acr_tls_crypto__zero_key())
    c_ap = acr_tls_crypto__hkdf_expand_label_impl(master, "c ap traffic", full_hash, 32)
    s_ap = acr_tls_crypto__hkdf_expand_label_impl(master, "s ap traffic", full_hash, 32)
    c_key = acr_tls_crypto__hkdf_expand_label_impl(c_ap, "key", "", key_len)
    c_iv = acr_tls_crypto__hkdf_expand_label_impl(c_ap, "iv", "", 12)
    s_key = acr_tls_crypto__hkdf_expand_label_impl(s_ap, "key", "", key_len)
    s_iv = acr_tls_crypto__hkdf_expand_label_impl(s_ap, "iv", "", 12)
    return {
        sym("c-key"): c_key,
        sym("c-iv"): c_iv,
        sym("s-key"): s_key,
        sym("s-iv"): s_iv,
        sym("c-ap"): c_ap,
        sym("s-ap"): s_ap
    }

# Compute finished verify data.
def acr_tls_crypto__tls13_finished_verify(base_key: str, th: str) -> str:
    fk = acr_tls_crypto__hkdf_expand_label_impl(base_key, "finished", "", 32)
    return hmac_sha256(fk, th)

# Add two SHA-512 words, propagating the low-lane carry before truncating.
def acr_tls_crypto__word64_add(a: AcrTlsCrypto__Word64, b: AcrTlsCrypto__Word64) -> AcrTlsCrypto__Word64:
    lo = al_wrap((acr_tls_crypto__word64_lo(a) + acr_tls_crypto__word64_lo(b)))
    return acr_tls_crypto__make_word64(
        acr_tls_crypto__u32(al_wrap((al_wrap((acr_tls_crypto__word64_hi(a) + acr_tls_crypto__word64_hi(b))) + (lo >> 32)))),
        acr_tls_crypto__u32(lo)
    )

# Select y or z bitwise with x as the per-lane mask.
# local
def acr_tls_crypto__choose32(x: int, y: int, z: int) -> int:
    return (z ^ (x & (y ^ z)))

# Take the majority of three bits in parallel across a lane.
# local
def acr_tls_crypto__majority32(x: int, y: int, z: int) -> int:
    return ((x & y) | ((x | y) & z))

# Read a 32-bit word in SHA-512's big-endian wire order.
# local
def acr_tls_crypto__u32_be_at(s: str, i: int) -> int:
    return (al_wrap((acr_tls_crypto__u16_be_at(s, i) << 16)) | acr_tls_crypto__u16_be_at(s, al_wrap((i + 2))))

# Emit one 32-bit lane (half 0 high, 1 low) of the 64-bit word hi:lo rotated right by n (shift when shr is true).
# Bits shifted past bit 31 are masked off, so the fixnum's own upper bits never matter.
# macro
def acr_tls_crypto__w64_rot(hi, lo, n, half, shr):
    swap = al_bool((n >= 32))
    k = ((n - 32) if al_truthy(swap) else n)
    a = (lo if al_truthy(swap) else hi)
    b = (hi if al_truthy(swap) else lo)
    if (al_truthy(shr) and al_num_eq(half, 0)):
        return [sym("fxshr"), hi, n]
    elif al_truthy(shr):
        return [sym("fxand"), [sym("fxor"), [sym("fxshr"), lo, n], [sym("fxshl"), hi, (32 - n)]], 4294967295]
    elif al_num_eq(half, 0):
        return [sym("fxand"), [sym("fxor"), [sym("fxshr"), a, k], [sym("fxshl"), b, (32 - k)]], 4294967295]
    else:
        return [sym("fxand"), [sym("fxor"), [sym("fxshr"), b, k], [sym("fxshl"), a, (32 - k)]], 4294967295]

# Emit one lane of a SHA-512 sigma: the XOR of rotations r1 and r2 and a rotation (or, for the message schedule's
# lowercase sigmas, a shift) r3.
# macro
def acr_tls_crypto__w64_sigma(hi, lo, r1, r2, r3, half, shr):
    return [
        sym("fxxor"),
        [sym("fxxor"), [sym("w64-rot"), hi, lo, r1, half, None], [sym("w64-rot"), hi, lo, r2, half, None]],
        [sym("w64-rot"), hi, lo, r3, half, shr]
    ]

# Emit a static byte string of 32-bit words, four little-endian bytes each, for indexed bytes-u32-at reads.
# macro
def acr_tls_crypto__u32_table_lit(*words):
    go = (lambda self, ws, acc: (
        bytes_concat(reverse(acc))
        if (ws is None)
        else (
            lambda w:
                self(self, tail(ws), cons(
                    (bytes_byte((w % 256)) + bytes_byte((al_div(w, 256) % 256)) + bytes_byte((al_div(w, 65536) % 256)) + bytes_byte(al_div(w, 16777216))),
                    acc
                ))
        )(head(ws))
    ))
    return go(go, words, None)

# SHA-512 round constants as (high, low) 32-bit word pairs.
# local
def acr_tls_crypto__sha512_k() -> str:
    return acr_tls_crypto__u32_table_lit(1116352408, 3609767458, 1899447441, 602891725, 3049323471, 3964484399, 3921009573, 2173295548, 961987163, 4081628472, 1508970993, 3053834265, 2453635748, 2937671579, 2870763221, 3664609560, 3624381080, 2734883394, 310598401, 1164996542, 607225278, 1323610764, 1426881987, 3590304994, 1925078388, 4068182383, 2162078206, 991336113, 2614888103, 633803317, 3248222580, 3479774868, 3835390401, 2666613458, 4022224774, 944711139, 264347078, 2341262773, 604807628, 2007800933, 770255983, 1495990901, 1249150122, 1856431235, 1555081692, 3175218132, 1996064986, 2198950837, 2554220882, 3999719339, 2821834349, 766784016, 2952996808, 2566594879, 3210313671, 3203337956, 3336571891, 1034457026, 3584528711, 2466948901, 113926993, 3758326383, 338241895, 168717936, 666307205, 1188179964, 773529912, 1546045734, 1294757372, 1522805485, 1396182291, 2643833823, 1695183700, 2343527390, 1986661051, 1014477480, 2177026350, 1206759142, 2456956037, 344077627, 2730485921, 1290863460, 2820302411, 3158454273, 3259730800, 3505952657, 3345764771, 106217008, 3516065817, 3606008344, 3600352804, 1432725776, 4094571909, 1467031594, 275423344, 851169720, 430227734, 3100823752, 506948616, 1363258195, 659060556, 3750685593, 883997877, 3785050280, 958139571, 3318307427, 1322822218, 3812723403, 1537002063, 2003034995, 1747873779, 3602036899, 1955562222, 1575990012, 2024104815, 1125592928, 2227730452, 2716904306, 2361852424, 442776044, 2428436474, 593698344, 2756734187, 3733110249, 3204031479, 2999351573, 3329325298, 3815920427, 3391569614, 3928383900, 3515267271, 566280711, 3940187606, 3454069534, 4118630271, 4000239992, 116418474, 1914138554, 174292421, 2731055270, 289380356, 3203993006, 460393269, 320620315, 685471733, 587496836, 852142971, 1086792851, 1017036298, 365543100, 1126000580, 2618297676, 1288033470, 3409855158, 1501505948, 4234509866, 1607167915, 987167468, 1816402316, 1246189591)

# SHA-512 initial hash values as (high, low) 32-bit word pairs.
# local
def acr_tls_crypto__sha512_h0() -> str:
    return acr_tls_crypto__u32_table_lit(1779033703, 4089235720, 3144134277, 2227873595, 1013904242, 4271175723, 2773480762, 1595750129, 1359893119, 2917565137, 2600822924, 725511199, 528734635, 4215389547, 1541459225, 327033209)

# Pad message for SHA-512.
# local
def acr_tls_crypto__sha512_pad(msg: str) -> str:
    ml = al_len(msg)
    ml_bits = (ml * 8)
    padded = (msg + bytes_byte(128))
    pl = al_len(padded)
    rem = (pl % 128)
    zeros_needed = (al_wrap((240 - al_int(rem))) if (al_int(rem) > 112) else al_wrap((112 - al_int(rem))))
    padded_2 = (padded + acr_tls_crypto__zero_bytes(zeros_needed))
    padded_3 = (padded_2 + bytes_u64(0) + acr_tls_crypto__bytes_u32_be(al_div(ml_bits, 4294967296)) + acr_tls_crypto__bytes_u32_be((ml_bits % 4294967296)))
    return padded_3

# Fill the 80-word schedule in place as (high, low) lanes, the first 16 words loaded big-endian from the block.
# local
def acr_tls_crypto__sha512_schedule(msg: str, off: int, i: int, w: Annotated[list[int], 160]) -> Annotated[list[int], 160]:
    if al_num_eq(i, 80):
        return w
    elif (i < 16):
        p = al_wrap((off + al_wrap((i * 8))))
        w_2: Annotated[list[int], 160] = map_put(w, al_wrap((i * 2)), acr_tls_crypto__u32_be_at(msg, p))
        w_3: Annotated[list[int], 160] = map_put(w_2, al_wrap((al_wrap((i * 2)) + 1)), acr_tls_crypto__u32_be_at(msg, al_wrap((p + 4))))
        return acr_tls_crypto__sha512_schedule(msg, off, al_wrap((i + 1)), w_3)
    else:
        j = al_wrap((i * 2))
        ah = al_vec_ref(w, al_wrap((j - 4)))
        al = al_vec_ref(w, al_wrap((j - 3)))
        bh = al_vec_ref(w, al_wrap((j - 30)))
        bl = al_vec_ref(w, al_wrap((j - 29)))
        lo = al_wrap((al_wrap((acr_tls_crypto__w64_sigma(ah, al, 19, 61, 6, 1, True) + al_vec_ref(w, al_wrap((j - 13))))) + al_wrap((acr_tls_crypto__w64_sigma(bh, bl, 1, 8, 7, 1, True) + al_vec_ref(w, al_wrap((j - 31)))))))
        hi = al_wrap((al_wrap((acr_tls_crypto__w64_sigma(ah, al, 19, 61, 6, 0, True) + al_vec_ref(w, al_wrap((j - 14))))) + al_wrap((al_wrap((acr_tls_crypto__w64_sigma(bh, bl, 1, 8, 7, 0, True) + al_vec_ref(w, al_wrap((j - 32))))) + (lo >> 32)))))
        w_2: Annotated[list[int], 160] = map_put(w, j, acr_tls_crypto__u32(hi))
        w_3: Annotated[list[int], 160] = map_put(w_2, al_wrap((j + 1)), acr_tls_crypto__u32(lo))
        return acr_tls_crypto__sha512_schedule(msg, off, al_wrap((i + 1)), w_3)

# Run rounds i..79 on the working variables a..h held as (high, low) 32-bit lanes in locals, so a round allocates
# nothing; returns the final working variables.
# local
def acr_tls_crypto__sha512_rounds(k: str, w: Annotated[list[int], 160], i: int, ah: int, al: int, bh: int, bl: int, ch: int, cl: int, dh: int, dl: int, eh: int, el: int, fh: int, fl: int, gh: int, gl: int, hh: int, hl: int) -> Annotated[list[int], 16]:
    if al_num_eq(i, 80):
        return list([ah, al, bh, bl, ch, cl, dh, dl, eh, el, fh, fl, gh, gl, hh, hl])
    else:
        t1l = al_wrap((al_wrap((al_wrap((hl + acr_tls_crypto__w64_sigma(eh, el, 14, 18, 41, 1, None))) + acr_tls_crypto__choose32(el, fl, gl))) + al_wrap((bytes_u32_at(k, al_wrap((al_wrap((i * 8)) + 4))) + al_vec_ref(w, al_wrap((al_wrap((i * 2)) + 1)))))))
        t1h = al_wrap((al_wrap((al_wrap((hh + acr_tls_crypto__w64_sigma(eh, el, 14, 18, 41, 0, None))) + acr_tls_crypto__choose32(eh, fh, gh))) + al_wrap((al_wrap((bytes_u32_at(k, al_wrap((i * 8))) + al_vec_ref(w, al_wrap((i * 2))))) + (t1l >> 32)))))
        t2l = al_wrap((acr_tls_crypto__w64_sigma(ah, al, 28, 34, 39, 1, None) + acr_tls_crypto__majority32(al, bl, cl)))
        t2h = al_wrap((al_wrap((acr_tls_crypto__w64_sigma(ah, al, 28, 34, 39, 0, None) + acr_tls_crypto__majority32(ah, bh, ch))) + (t2l >> 32)))
        nel = al_wrap((dl + acr_tls_crypto__u32(t1l)))
        nal = al_wrap((acr_tls_crypto__u32(t1l) + acr_tls_crypto__u32(t2l)))
        return acr_tls_crypto__sha512_rounds(k, w, al_wrap((i + 1)), acr_tls_crypto__u32(al_wrap((al_wrap((t1h + t2h)) + (nal >> 32)))), acr_tls_crypto__u32(nal), ah, al, bh, bl, ch, cl, acr_tls_crypto__u32(al_wrap((al_wrap((dh + t1h)) + (nel >> 32)))), acr_tls_crypto__u32(nel), eh, el, fh, fl, gh, gl)

# Add the working variables to the chaining state lane pair by lane pair, modulo 2^64.
# local
def acr_tls_crypto__sha512_add(h: Annotated[list[int], 16], v: Annotated[list[int], 16], i: int, out: Annotated[list[int], 16]) -> Annotated[list[int], 16]:
    if al_num_eq(i, 16):
        return out
    else:
        lo = al_wrap((al_vec_ref(h, al_wrap((i + 1))) + al_vec_ref(v, al_wrap((i + 1)))))
        out_2: Annotated[list[int], 16] = map_put(out, i, acr_tls_crypto__u32(al_wrap((al_wrap((al_vec_ref(h, i) + al_vec_ref(v, i))) + (lo >> 32)))))
        out_3: Annotated[list[int], 16] = map_put(out_2, al_wrap((i + 1)), acr_tls_crypto__u32(lo))
        return acr_tls_crypto__sha512_add(h, v, al_wrap((i + 2)), out_3)

# Serialize the sixteen state lanes big-endian.
# local
def acr_tls_crypto__sha512_out(h: Annotated[list[int], 16], i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_tls_crypto__sha512_out(h, al_wrap((i - 1)), cons(acr_tls_crypto__bytes_u32_be(al_vec_ref(h, i)), acc))

# Compress each 128-byte block of the padded message into the state h.
# local
def acr_tls_crypto__sha512_loop(msg: str, off: int, k: str, h: Annotated[list[int], 16]) -> str:
    if (off >= al_len(msg)):
        return acr_tls_crypto__sha512_out(h, 15, None)
    else:
        w = acr_tls_crypto__sha512_schedule(msg, off, 0, ([0] * 160))
        return acr_tls_crypto__sha512_loop(msg, al_wrap((off + 128)), k, acr_tls_crypto__sha512_add(h, acr_tls_crypto__sha512_rounds(k, w, 0, h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7], h[8], h[9], h[10], h[11], h[12], h[13], h[14], h[15]), 0, ([0] * 16)))

# Initial state lanes read from the static table.
# local
def acr_tls_crypto__sha512_init(t0: str, i: int, v: Annotated[list[int], 16]) -> Annotated[list[int], 16]:
    if al_num_eq(i, 16):
        return v
    else:
        v_2: Annotated[list[int], 16] = map_put(v, i, bytes_u32_at(t0, al_wrap((i * 4))))
        return acr_tls_crypto__sha512_init(t0, al_wrap((i + 1)), v_2)

# Compute the raw, 64-byte SHA-512 digest.
def acr_tls_crypto__sha512_impl(msg: str) -> str:
    return acr_tls_crypto__sha512_loop(acr_tls_crypto__sha512_pad(msg), 0, acr_tls_crypto__sha512_k(), acr_tls_crypto__sha512_init(acr_tls_crypto__sha512_h0(), 0, ([0] * 16)))

# Twice the Edwards constant, used in the extended-coordinate addition formula.
def acr_tls_crypto__ed_d2() -> AcrTlsCrypto__Field:
    return list([45281625, 27714825, 36363642, 13898781, 229458, 15978800, 54557047, 27058993, 29715967, 9444199])

# Ed25519 curve constant d = -121665 / 121666 mod p.
def acr_tls_crypto__ed_d() -> AcrTlsCrypto__Field:
    return list([56195235, 13857412, 51736253, 6949390, 114729, 24766616, 60832955, 30306712, 48412415, 21499315])

# Ed25519 base point y coordinate (4/5 mod p).
def acr_tls_crypto__ed_by() -> AcrTlsCrypto__Field:
    return list([40265304, 26843545, 13421772, 20132659, 26843545, 6710886, 53687091, 13421772, 40265318, 26843545])

# RFC 8032 square root of -1, used when the first root candidate has the opposite square.
def acr_tls_crypto__ed_sqrt_minus_one() -> AcrTlsCrypto__Field:
    return list([34513072, 25610706, 9377949, 3500415, 12389472, 33281959, 41962654, 31548777, 326685, 11406482])

# Ed25519 base point x coordinate.
def acr_tls_crypto__ed_bx() -> AcrTlsCrypto__Field:
    return list([52811034, 25909283, 16144682, 17082669, 27570973, 30858332, 40966398, 8378388, 20764389, 8758491])

# Ed25519 identity point.
def acr_tls_crypto__ed_identity() -> list[AcrTlsCrypto__Field]:
    return [
        acr_tls_crypto__fp_small(0),
        acr_tls_crypto__fp_small(1),
        acr_tls_crypto__fp_small(1),
        acr_tls_crypto__fp_small(0)
    ]

# Copy the four 10-limb coordinates of one point into its 40-limb slot of a flat table.
def acr_tls_crypto__ed_table_store(tbl: Annotated[list[int], 640], pt: list[AcrTlsCrypto__Field], base: int, i: int) -> Annotated[list[int], 640]:
    if al_num_eq(i, 40):
        return tbl
    else:
        tbl_2: Annotated[list[int], 640] = map_put(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap((i // 10)), pt), (i % 10)))
        return acr_tls_crypto__ed_table_store(tbl_2, pt, base, al_wrap((i + 1)))

# Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
# local
def acr_tls_crypto__ed_digit_masks(digit: int, m: Annotated[list[int], 16], j: int) -> Annotated[list[int], 16]:
    if al_num_eq(j, 16):
        return m
    else:
        m_2: Annotated[list[int], 16] = map_put(m, j, al_wrap((0 - ((al_wrap(((j ^ digit) - 1)) >> 8) & 1))))
        return acr_tls_crypto__ed_digit_masks(digit, m_2, al_wrap((j + 1)))

# OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
# local
def acr_tls_crypto__ed_table_limb(tbl: Annotated[list[int], 640], masks: Annotated[list[int], 16], off: int, j: int, acc: int) -> int:
    if al_num_eq(j, 16):
        return acc
    else:
        return acr_tls_crypto__ed_table_limb(tbl, masks, al_wrap((off + 40)), al_wrap((j + 1)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))))

# Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
# local
def acr_tls_crypto__ed_table_coord(tbl: Annotated[list[int], 640], masks: Annotated[list[int], 16] | None, digit: int, c: int, v: Annotated[list[int], 10], i: int) -> AcrTlsCrypto__Field:
    if al_num_eq(i, 10):
        return v
    else:
        off = al_wrap((al_wrap((c * 10)) + i))
        x = (
            al_vec_ref(tbl, al_wrap((al_wrap((digit * 40)) + off)))
            if (masks is None)
            else acr_tls_crypto__ed_table_limb(tbl, masks, off, 0, 0)
        )
        v_2: Annotated[list[int], 10] = map_put(v, i, x)
        return acr_tls_crypto__ed_table_coord(tbl, masks, digit, c, v_2, al_wrap((i + 1)))

# Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
def acr_tls_crypto__ed_table_entry(tbl: Annotated[list[int], 640], digit: int, secret: bool) -> list[AcrTlsCrypto__Field]:
    masks = (acr_tls_crypto__ed_digit_masks(digit, ([0] * 16), 0) if al_truthy(secret) else None)
    return [
        acr_tls_crypto__ed_table_coord(tbl, masks, digit, 0, ([0] * 10), 0),
        acr_tls_crypto__ed_table_coord(tbl, masks, digit, 1, ([0] * 10), 0),
        acr_tls_crypto__ed_table_coord(tbl, masks, digit, 2, ([0] * 10), 0),
        acr_tls_crypto__ed_table_coord(tbl, masks, digit, 3, ([0] * 10), 0)
    ]

# Emit, at compile time with exact integers, the radix-16 comb table for the Ed25519 base point B as one byte
# string: for j = 0..31 and k = 1..8 the affine Niels form (y+x, y-x, 2dxy) of [k * 256^j]B, each coordinate as
# ten radix-2^25.5 limbs of four little-endian bytes (120 bytes per entry, 30,720 bytes in all).
# macro
def acr_tls_crypto__ed_comb_table_lit():
    p = 57896044618658097711785492504343953926634992332820282019728792003956564819949
    pow = (lambda self, b, e, acc: (
        acc
        if al_num_eq(e, 0)
        else self(self, ((b * b) % p), al_div(e, 2), (((acc * b) % p) if al_num_eq((e % 2), 1) else acc))
    ))
    inv = (lambda x: pow(pow, (x % p), (p - 2), 1))
    d = ((-121665 * inv(121666)) % p)
    add = (lambda a, b: (
        lambda x1:
            (
                lambda y1:
                    (
                        lambda x2:
                            (
                                lambda y2:
                                    (
                                        lambda k:
                                            (
                                                lambda q:
                                                    cons(((((x1 * y2) + (y1 * x2)) * (1 - k) * q) % p), ((((y1 * y2) + (x1 * x2)) * (1 + k) * q) % p))
                                            )(inv(((1 + k) * (1 - k))))
                                    )(((d * x1 * x2 * y1 * y2) % p))
                            )(tail(b))
                    )(head(b))
            )(tail(a))
    )(head(a)))
    limbs = (lambda self, v, i, acc: (
        acc
        if al_num_eq(i, 10)
        else (
            lambda w:
                (
                    lambda l:
                        self(self, al_div(v, w), (i + 1), cons(
                            bytes_byte(al_div(l, 16777216)),
                            cons(
                                bytes_byte((al_div(l, 65536) % 256)),
                                cons(bytes_byte((al_div(l, 256) % 256)), cons(bytes_byte((l % 256)), acc))
                            )
                        ))
                )((v % w))
        )((67108864 if al_num_eq((i % 2), 0) else 33554432))
    ))
    niels = (lambda pt, acc: (
        lambda x, y:
            limbs(limbs, ((2 * d * x * y) % p), 0, limbs(limbs, ((y - x) % p), 0, limbs(limbs, ((y + x) % p), 0, acc)))
    )(head(pt), tail(pt)))
    dbl = (lambda self, pt, n: (pt if al_num_eq(n, 0) else self(self, add(pt, pt), (n - 1))))
    entries = (lambda self, base, cur, k, acc: (
        lambda acc_2:
            (
                cons(dbl(dbl, cur, 5), acc_2)
                if al_num_eq(k, 8)
                else self(self, base, add(cur, base), (k + 1), acc_2)
            )
    )(niels(cur, acc)))
    tables = (lambda self, base, j, acc: (
        acc
        if al_num_eq(j, 32)
        else (lambda r: self(self, head(r), (j + 1), tail(r)))(entries(entries, base, base, 1, acc))
    ))
    b = cons(
        15112221349535400772501151409588531511454012693041857206046113283949847762202,
        46316835694926478169428394003475163141307993866256225615783033603165251855960
    )
    return bytes_concat(reverse(tables(tables, b, 0, None)))

# The comb table above as a static constant string.
# local
def acr_tls_crypto__ed_comb_table() -> str:
    return acr_tls_crypto__ed_comb_table_lit()

# Recode a scalar below 2^255 into 64 signed radix-16 digits in [-8, 8) (the top digit in [0, 8]) with
# arithmetic carries only, so no step branches on a secret nibble.
# local
def acr_tls_crypto__ed_comb_recode(s: str, i: int, carry: int, e: Annotated[list[int], 64]) -> Annotated[list[int], 64]:
    if al_num_eq(i, 64):
        return e
    else:
        v = al_wrap((((al_at(s, (i >> 1)) >> (al_wrap(((i & 1) << 2)) & 63)) & 15) + carry))
        c = (0 if al_num_eq(i, 63) else (al_wrap((v + 8)) >> 4))
        e_2: Annotated[list[int], 64] = map_put(e, i, al_wrap((v - al_wrap((c << 4)))))
        return acr_tls_crypto__ed_comb_recode(s, al_wrap((i + 1)), c, e_2)

# Signed radix-16 digits of a 32-byte little-endian scalar below 2^255; every caller passes a clamped or reduced
# scalar, so the range check never depends on secret data.
def acr_tls_crypto__ed_comb_digits(s: str) -> Annotated[list[int], 64]:
    if ((not al_num_eq(al_len(s), 32)) or (al_at(s, 31) >= 128)):
        raise RuntimeError("Ed25519 comb scalar must be below 2^255")
    else:
        return acr_tls_crypto__ed_comb_recode(s, 0, 0, ([0] * 64))

# All-ones when a equals b (both in 0..15), else zero, without a branch.
# local
def acr_tls_crypto__ct_eq_mask(a: int, b: int) -> int:
    return al_wrap((0 - ((al_wrap(((a ^ b) - 1)) >> 8) & 1)))

# One limb at byte offset off of every entry of a comb row, each under its mask; all eight are always read.
# local
def acr_tls_crypto__ed_comb_limb(tbl: str, off: int, m: Annotated[list[int], 9]) -> int:
    return ((((m[1] & bytes_u32_at(tbl, off)) | (m[2] & bytes_u32_at(tbl, al_wrap((off + 120))))) | ((m[3] & bytes_u32_at(tbl, al_wrap((off + 240)))) | (m[4] & bytes_u32_at(tbl, al_wrap((off + 360)))))) | (((m[5] & bytes_u32_at(tbl, al_wrap((off + 480)))) | (m[6] & bytes_u32_at(tbl, al_wrap((off + 600))))) | ((m[7] & bytes_u32_at(tbl, al_wrap((off + 720)))) | (m[8] & bytes_u32_at(tbl, al_wrap((off + 840)))))))

# Coordinate limbs i.. read from byte offset off; the identity's (1, 1, 0) is or-ed in under mask m[0].
# local
def acr_tls_crypto__ed_comb_coord(tbl: str, off: int, m: Annotated[list[int], 9], one: int, v: Annotated[list[int], 10], i: int) -> AcrTlsCrypto__Field:
    if al_num_eq(i, 10):
        return v
    else:
        v_2: Annotated[list[int], 10] = map_put(v, i, (acr_tls_crypto__ed_comb_limb(tbl, al_wrap((off + al_wrap((i * 4)))), m) | ((one & m[0]) if al_num_eq(i, 0) else 0)))
        return acr_tls_crypto__ed_comb_coord(tbl, off, m, one, v_2, al_wrap((i + 1)))

# Masks selecting entry |digit| (0 meaning the identity) of a comb row.
# local
def acr_tls_crypto__ed_comb_masks(a: int, m: Annotated[list[int], 9], j: int) -> Annotated[list[int], 9]:
    if al_num_eq(j, 9):
        return m
    else:
        m_2: Annotated[list[int], 9] = map_put(m, j, acr_tls_crypto__ct_eq_mask(a, j))
        return acr_tls_crypto__ed_comb_masks(a, m_2, al_wrap((j + 1)))

# Niels coordinates (y+x, y-x, 2dxy) of [|digit| * 256^row]B and the digit's sign bit (1 when negative), read
# with a full masked scan of the row; the caller applies the sign with masked selection.
def acr_tls_crypto__ed_comb_entry(row: int, digit: int) -> tuple[list[AcrTlsCrypto__Field], int]:
    neg = ((al_wrap((digit + 16)) >> 4) ^ 1)
    a = al_wrap((digit - al_wrap((al_wrap((2 * neg)) * digit))))
    m = acr_tls_crypto__ed_comb_masks(a, ([0] * 9), 0)
    tbl = acr_tls_crypto__ed_comb_table()
    base = al_wrap((row * 960))
    return cons(
        [
            acr_tls_crypto__ed_comb_coord(tbl, base, m, 1, ([0] * 10), 0),
            acr_tls_crypto__ed_comb_coord(tbl, al_wrap((base + 40)), m, 1, ([0] * 10), 0),
            acr_tls_crypto__ed_comb_coord(tbl, al_wrap((base + 80)), m, 0, ([0] * 10), 0)
        ],
        neg
    )

# Expand Ed25519 secret: returns (cons scalar prefix).
def acr_tls_crypto__ed_expand_secret(seed: str) -> tuple[str, str]:
    h = acr_tls_crypto__sha512_impl(seed)
    a_bytes = al_sub(h, 0, 32)
    b0 = (al_at(a_bytes, 0) & 248)
    b31 = ((al_at(a_bytes, 31) & 63) | 64)
    a = (bytes_byte(b0) + al_sub(a_bytes, 1, 31) + bytes_byte(b31))
    return cons(a, al_sub(h, 32, 64))

# Reduce the 64-byte little-endian hash modulo the group order.
def acr_tls_crypto__ed_hash_to_scalar(h: str) -> str:
    return acr_tls_crypto__decimal_to_le32(str(((al_int(acr_tls_crypto__le32_decimal(al_sub(h, 0, 32))) + (115792089237316195423570985008687907853269984665640564039457584007913129639936 * al_int(acr_tls_crypto__le32_decimal(al_sub(h, 32, 64))))) % 7237005577332262213973186563042994240857116359379907606001950938285454250989)))

# Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
# local
def acr_tls_crypto__decimal_mul_byte_loop(s: str, i: int, carry: int, acc: str) -> str:
    if (i < 0):
        if al_num_eq(carry, 0):
            return acc
        else:
            return (str(carry) + acc)
    else:
        v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48)) * 256)) + carry))
        digit = (v % 10)
        return acr_tls_crypto__decimal_mul_byte_loop(s, al_wrap((i - 1)), al_wrap((v // 10)), (bytes_byte(al_wrap((48 + digit))) + acc))

# Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
# local
def acr_tls_crypto__be_to_decimal_loop(s: str, i: int, v: str) -> str:
    if (i >= al_len(s)):
        return v
    else:
        return acr_tls_crypto__be_to_decimal_loop(s, al_wrap((i + 1)), acr_tls_crypto__decimal_mul_byte_loop(v, al_wrap((al_len(v) - 1)), al_at(s, i), ""))

# Emit fixed-width bytes while carrying the exact value as a decimal string.
# local
def acr_tls_crypto__int_string_to_be_loop(v: str, n: int, acc: list[str]) -> str:
    if al_num_eq(n, 0):
        return bytes_concat(acc)
    else:
        number = al_int(v)
        return acr_tls_crypto__int_string_to_be_loop(str(al_div(number, 256)), al_wrap((n - 1)), cons(bytes_byte(al_int((number % 256))), acc))

# Count significant bits while carrying the exact value as decimal text.
# local
def acr_tls_crypto__int_bit_length(v: str, n: int) -> int:
    number = al_int(v)
    if al_num_eq(number, 0):
        return n
    else:
        return acr_tls_crypto__int_bit_length(str(al_div(number, 2)), al_wrap((n + 1)))

# Binary modular exponentiation with exact state serialized across recursive calls.
# local
def acr_tls_crypto__mod_pow_loop(base_str: str, exp_str: str, m_str: str, acc_str: str) -> str:
    base = al_int(base_str)
    exp = al_int(exp_str)
    m = al_int(m_str)
    acc = al_int(acc_str)
    if al_num_eq(exp, 0):
        return acc_str
    else:
        return acr_tls_crypto__mod_pow_loop(str(((base * base) % m)), str(al_div(exp, 2)), m_str, str((((acc * base) % m) if al_num_eq((exp % 2), 1) else acc)))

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
            r = ((s2 - s1) % pp)
            hh = ((h * h) % pp)
            hhh = ((h * hh) % pp)
            v = ((u1 * hh) % pp)
            nx = ((((r * r) - hhh) - (2 * v)) % pp)
            ny = (((r * ((v - nx) % pp)) - (s1 * hhh)) % pp)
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
    zi = al_int(acr_tls_crypto__mod_pow_loop(str((al_int(acr_tls_crypto__p256point_z(p)) % pp)), str((pp - 2)), str(pp), "1"))
    zi2 = ((zi * zi) % pp)
    return str(((al_int(acr_tls_crypto__p256point_x(p)) * zi2) % pp))

# Validate and decode an uncompressed SEC1 P-256 public point.
def acr_tls_crypto__p256_decode_public(wire: str) -> AcrTlsCrypto__P256Point | None:
    if ((not al_num_eq(al_len(wire), 65)) or (not al_num_eq(al_at(wire, 0), 4))):
        return None
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        x = al_int(acr_tls_crypto__be_to_decimal_loop(al_sub(wire, 1, 33), 0, "0"))
        y = al_int(acr_tls_crypto__be_to_decimal_loop(al_sub(wire, 33, 65), 0, "0"))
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
            return cons(str(al_int(acr_tls_crypto__be_to_decimal_loop(al_sub(s, start, next), 0, "0"))), next)

# Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
# local
def acr_tls_crypto__ecdsa_der_rs(sig: str) -> tuple[str, str] | None:
    if ((al_len(sig) < 6) or
        (not al_num_eq(al_at(sig, 0), 48)) or
        (not al_num_eq(al_at(sig, 1), al_wrap((al_len(sig) - 2)))) or
        (al_len(sig) >= 128)):
        return None
    else:
        r = acr_tls_crypto__der_positive_integer(sig, 2, al_len(sig))
        if (r is None):
            return None
        else:
            s = acr_tls_crypto__der_positive_integer(sig, tail(r), al_len(sig))
            if ((s is None) or (not al_num_eq(tail(s), al_len(sig)))):
                return None
            else:
                return cons(head(r), head(s))

# Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
def acr_tls_crypto__ecdsa_p256_verify_impl(public_key: str, msg: str, signature: str) -> bool:
    q = acr_tls_crypto__p256_decode_public(public_key)
    rs = acr_tls_crypto__ecdsa_der_rs(signature)
    if ((q is None) or (rs is None)):
        return None
    else:
        pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
        r = al_int(head(rs))
        s = al_int(tail(rs))
        if ((r <= 0) or (r >= pn) or (s <= 0) or (s >= pn)):
            return None
        else:
            w = al_int(acr_tls_crypto__mod_pow_loop(str((s % pn)), str((pn - 2)), str(pn), "1"))
            z = al_int(acr_tls_crypto__be_to_decimal_loop(sha256(msg), 0, "0"))
            u1 = ((z * w) % pn)
            u2 = ((r * w) % pn)
            g = acr_tls_crypto__make_p256point(
                "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                "1"
            )
            rpoint = acr_tls_crypto__p256_add(acr_tls_crypto__p256_mul_loop(str(u1), g, acr_tls_crypto__p256_infinity()), acr_tls_crypto__p256_mul_loop(str(u2), q, acr_tls_crypto__p256_infinity()))
            return (
                al_bool((not al_num_eq(al_int(acr_tls_crypto__p256point_z(rpoint)), 0))) and
                al_bool(al_num_eq((al_int(acr_tls_crypto__p256_affine_x(rpoint)) % pn), r))
            )

# The NIST P-256 base point G in Jacobian form.
# local
def acr_tls_crypto__p256_generator() -> AcrTlsCrypto__P256Point:
    return acr_tls_crypto__make_p256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
    )

# Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
# Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
# local
def acr_tls_crypto__p256_ladder(kb: str, i: int, r0: AcrTlsCrypto__P256Point, r1: AcrTlsCrypto__P256Point) -> AcrTlsCrypto__P256Point:
    if (i < 0):
        return r0
    else:
        bit = ((al_at(kb, al_wrap((32 - (i >> 3)))) >> ((i & 7) & 63)) & 1)
        sum_2 = acr_tls_crypto__p256_add(r0, r1)
        dbl = acr_tls_crypto__p256_double((r1 if al_num_eq(bit, 1) else r0))
        if al_num_eq(bit, 1):
            return acr_tls_crypto__p256_ladder(kb, al_wrap((i - 1)), sum_2, dbl)
        else:
            return acr_tls_crypto__p256_ladder(kb, al_wrap((i - 1)), dbl, sum_2)

# Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
# congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
# local
def acr_tls_crypto__p256_mul_base_secret(kb: str) -> AcrTlsCrypto__P256Point:
    pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
    k1 = (al_int(acr_tls_crypto__be_to_decimal_loop(kb, 0, "0")) + pn)
    k2 = (
        (k1 + pn)
        if (k1 < 115792089237316195423570985008687907853269984665640564039457584007913129639936)
        else k1
    )
    return acr_tls_crypto__p256_ladder(acr_tls_crypto__int_string_to_be_loop(str(k2), 33, None), 255, acr_tls_crypto__p256_generator(), acr_tls_crypto__p256_double(acr_tls_crypto__p256_generator()))

# Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
# local
def acr_tls_crypto__p256_encode_affine(p: AcrTlsCrypto__P256Point) -> str:
    pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
    zi = al_int(acr_tls_crypto__mod_pow_loop(str((al_int(acr_tls_crypto__p256point_z(p)) % pp)), str((pp - 2)), str(pp), "1"))
    zi2 = ((zi * zi) % pp)
    zi3 = ((zi2 * zi) % pp)
    return (bytes_byte(4) + acr_tls_crypto__int_string_to_be_loop(str(((al_int(acr_tls_crypto__p256point_x(p)) * zi2) % pp)), 32, None) + acr_tls_crypto__int_string_to_be_loop(str(((al_int(acr_tls_crypto__p256point_y(p)) * zi3) % pp)), 32, None))

# A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
def acr_tls_crypto__p256_scalar_ok(d: str) -> bool:
    return (
        (
            lambda v:
                (
                    al_bool((v > 0)) and
                    al_bool((v < 115792089210356248762697446949407573529996955224135760342422259061068512044369))
                )
        )(al_int(acr_tls_crypto__be_to_decimal_loop(d, 0, "0")))
        if al_num_eq(al_len(d), 32)
        else None
    )

# Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
def acr_tls_crypto__ecdsa_p256_public_key_impl(private_key: str) -> str | None:
    if (not al_truthy(acr_tls_crypto__p256_scalar_ok(private_key))):
        return None
    else:
        return acr_tls_crypto__p256_encode_affine(acr_tls_crypto__p256_mul_base_secret(private_key))

# Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
# local
def acr_tls_crypto__der_uint32_bytes(v: str, i: int) -> str:
    if ((i < 31) and al_num_eq(al_at(v, i), 0)):
        return acr_tls_crypto__der_uint32_bytes(v, al_wrap((i + 1)))
    elif (al_at(v, i) >= 128):
        return acr_tls_crypto__der_wrap(2, (bytes_byte(0) + al_sub(v, i, 32)))
    else:
        return acr_tls_crypto__der_wrap(2, al_sub(v, i, 32))

# One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
# local
def acr_tls_crypto__ecdsa_p256_sign_with(d_bytes: str, z_bytes: str, kb: str) -> str | None:
    pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
    d = al_int(acr_tls_crypto__be_to_decimal_loop(d_bytes, 0, "0"))
    z = al_int(acr_tls_crypto__be_to_decimal_loop(z_bytes, 0, "0"))
    k = al_int(acr_tls_crypto__be_to_decimal_loop(kb, 0, "0"))
    r = (al_int(acr_tls_crypto__p256_affine_x(acr_tls_crypto__p256_mul_base_secret(kb))) % pn)
    s = ((al_int(acr_tls_crypto__mod_pow_loop(str((k % pn)), str((pn - 2)), str(pn), "1")) * (z + (r * d))) % pn)
    if (al_num_eq(r, 0) or al_num_eq(s, 0)):
        return None
    else:
        return acr_tls_crypto__der_seq((acr_tls_crypto__der_uint32_bytes(acr_tls_crypto__int_string_to_be_loop(str(r), 32, None), 0) + acr_tls_crypto__der_uint32_bytes(acr_tls_crypto__int_string_to_be_loop(str(s), 32, None), 0)))

# RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
# nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
# local
def acr_tls_crypto__ecdsa_rfc6979_loop(d: str, z: str, kk: str, v0: str, tries: int) -> str | None:
    if (tries <= 0):
        return None
    else:
        v = hmac_sha256(kk, v0)
        sig = (
            acr_tls_crypto__ecdsa_p256_sign_with(d, z, v)
            if al_truthy(acr_tls_crypto__p256_scalar_ok(v))
            else None
        )
        if (not (sig is None)):
            return sig
        else:
            kk2 = hmac_sha256(kk, (v + bytes_byte(0)))
            return acr_tls_crypto__ecdsa_rfc6979_loop(d, z, kk2, hmac_sha256(kk2, v), al_wrap((tries - 1)))

# Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
# outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
def acr_tls_crypto__ecdsa_p256_sign_impl(private_key: str, msg: str) -> str | None:
    if (not al_truthy(acr_tls_crypto__p256_scalar_ok(private_key))):
        return None
    else:
        h1 = acr_tls_crypto__int_string_to_be_loop(str((al_int(acr_tls_crypto__be_to_decimal_loop(sha256(msg), 0, "0")) % 115792089210356248762697446949407573529996955224135760342422259061068512044369)), 32, None)
        one = bytes_u64(72340172838076673)
        v0 = (one + one + one + one)
        k1 = hmac_sha256(acr_tls_crypto__zero_bytes(32), (v0 + bytes_byte(0) + private_key + h1))
        v1 = hmac_sha256(k1, v0)
        k2 = hmac_sha256(k1, (v1 + bytes_byte(1) + private_key + h1))
        return acr_tls_crypto__ecdsa_rfc6979_loop(private_key, h1, k2, hmac_sha256(k2, v1), 64)

# Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
# local
def acr_tls_crypto__mgf1_loop(seed: str, mask_len: int, counter: int, acc: str) -> str:
    if (al_len(acc) >= mask_len):
        return al_sub(acc, 0, mask_len)
    else:
        return acr_tls_crypto__mgf1_loop(seed, mask_len, al_wrap((counter + 1)), (acc + sha256((seed + acr_tls_crypto__bytes_u32_be(counter)))))

# MGF1 with SHA-256.
# local
def acr_tls_crypto__mgf1_sha256(seed: str, mask_len: int) -> str:
    return acr_tls_crypto__mgf1_loop(seed, mask_len, 0, "")

# Require a run of zero bytes followed by the PSS 0x01 delimiter.
# local
def acr_tls_crypto__pss_db_prefix_ok(db: str, i: int, one: int) -> bool:
    if al_num_eq(i, one):
        return al_bool(al_num_eq(al_at(db, i), 1))
    elif (not al_num_eq(al_at(db, i), 0)):
        return None
    else:
        return acr_tls_crypto__pss_db_prefix_ok(db, al_wrap((i + 1)), one)

# Recover a fixed-width RSA encoded message after checking signature range.
# local
def acr_tls_crypto__rsa_recover(modulus: str, exponent: int, signature: str) -> str | None:
    n = al_int(acr_tls_crypto__be_to_decimal_loop(modulus, 0, "0"))
    s = al_int(acr_tls_crypto__be_to_decimal_loop(signature, 0, "0"))
    k = al_len(modulus)
    if ((k < 256) or
        (k > 512) or
        (not al_num_eq(al_len(signature), k)) or
        (exponent <= 1) or
        al_num_eq((exponent & 1), 0) or
        (s >= n) or
        al_num_eq(n, 0) or
        al_num_eq((n % 2), 0) or
        (not al_num_eq((al_at(modulus, 0) & 128), 128))):
        return None
    else:
        return acr_tls_crypto__int_string_to_be_loop(acr_tls_crypto__mod_pow_loop(str((s % n)), str(exponent), str(n), "1"), k, None)

# Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
def acr_tls_crypto__rsa_pss_sha256_verify_impl(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    em = acr_tls_crypto__rsa_recover(modulus, exponent, signature)
    if (em is None):
        return None
    else:
        em_len = al_len(em)
        em_bits = al_wrap((acr_tls_crypto__int_bit_length(acr_tls_crypto__be_to_decimal_loop(modulus, 0, "0"), 0) - 1))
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

