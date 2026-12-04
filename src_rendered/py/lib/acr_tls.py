# [Alien pure view (python) | 150 fns, 0 structs | 34 effectful]
# effects: spawn=2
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls

# export: x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-request, acr-https-request-pinned

import acr_net

# Tail-recursive constant-time byte-string comparison helper.
# local
def acr_tls__bytes_ct_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    else:
        return acr_tls__bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time byte-string equality comparison for MAC/Finished verification.
# local
def acr_tls__bytes_ct_eq(a: str, b: str) -> bool:
    na = al_len(a)
    nb = al_len(b)
    if (not al_num_eq(na, nb)):
        return None
    else:
        return acr_tls__bytes_ct_eq_loop(a, b, 0, na, 0)

# Convert integer to decimal string.
# local
def acr_tls__number_to_string(n):
    return str(n)

# Tail-recursive binary exponentiation helper (BigInt-safe).
# local
def acr_tls__expt_loop(b, e, acc):
    if al_num_eq(e, 0):
        return acc
    else:
        return acr_tls__expt_loop((b * b), al_div(e, 2), ((acc * b) if al_num_eq((e % 2), 1) else acc))

# Compute integer power b^e (BigInt-safe).
# local
def acr_tls__expt(b, e):
    return acr_tls__expt_loop(b, e, 1)

# Tail-recursive helper converting a list of byte ints into single-byte strings.
# local
def acr_tls__bytes_from_list_loop(lst, acc):
    if (lst is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__bytes_from_list_loop(tail(lst), cons(bytes_byte(head(lst)), acc))

# Build a byte string from a list of byte integers.
# local
def acr_tls__bytes_from_list(lst):
    return acr_tls__bytes_from_list_loop(lst, None)

# Tail-recursive helper gathering random bytes from kernel CSPRNG.
# local
# !caps: !fs-ro
def acr_tls__random_bytes_loop(n: int, ctr: int, acc: str):
    if (al_len(acc) >= n):
        return al_sub(acc, 0, n)
    else:
        u = read_file("/proc/sys/kernel/random/uuid")
        chunk = sha256((u + ":" + str(ctr)))
        return acr_tls__random_bytes_loop(n, al_wrap((ctr + 1)), (acc + chunk))

# Return n bytes of cryptographic randomness using kernel CSPRNG with zero forks.
# local
# !caps: !fs-ro
def acr_tls__random_bytes(n: int):
    return acr_tls__random_bytes_loop(n, 0, "")

# XOR two equal-length byte strings.
# local
def acr_tls__bytes_xor(a: str, b: str):
    n = al_len(a)
    return acr_tls__bytes_from_list((
        lambda __nl:
            __nl(__nl, 0, None)
    )((lambda __nl, i, acc: (
            reverse(acc)
            if (i >= n)
            else __nl(__nl, al_wrap((i + 1)), cons((al_at(a, i) ^ al_at(b, i)), acc))
        ))))

# Encode 16-bit big-endian.
# local
def acr_tls__bytes_u16_be(v: int):
    return (bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Encode 24-bit big-endian.
# local
def acr_tls__bytes_u24_be(v: int):
    return (bytes_byte(((v >> 16) & 255)) + bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Encode 64-bit big-endian.
# local
def acr_tls__bytes_u64_be(v: int):
    return (bytes_byte(((v >> 56) & 255)) + bytes_byte(((v >> 48) & 255)) + bytes_byte(((v >> 40) & 255)) + bytes_byte(((v >> 32) & 255)) + bytes_byte(((v >> 24) & 255)) + bytes_byte(((v >> 16) & 255)) + bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Read 16-bit big-endian from string.
# local
def acr_tls__u16_be_at(s: str, i: int):
    return (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))

# Read 24-bit big-endian from string.
# local
def acr_tls__u24_be_at(s: str, i: int):
    return (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))

# Encode BigInt as 32-byte little-endian string.
# local
def acr_tls__bigint_to_bytes32(n):
    return acr_tls__bytes_from_list((
        lambda __nl:
            __nl(__nl, 0, n, None)
    )((lambda __nl, i, v, acc: (
            reverse(acc)
            if (i >= 32)
            else __nl(__nl, al_wrap((i + 1)), al_div(v, 256), cons(al_int((v % 256)), acc))
        ))))

# Decode 32-byte little-endian string to BigInt.
# local
def acr_tls__bytes32_to_bigint(s: str):
    __nl = (lambda __nl, i, acc: (acc if (i < 0) else __nl(__nl, al_wrap((i - 1)), ((acc * 256) + al_at(s, i)))))
    return __nl(__nl, 31, 0)

# Mask to 32 bits.
# local
def acr_tls__u32(x):
    return (x & 4294967295)

# Wrapping 32-bit add.
# local
def acr_tls__u32_plus_(a, b):
    return acr_tls__u32(al_wrap((a + b)))

# 32-bit left rotate.
# local
def acr_tls__u32_rotl(v: int, n: int):
    return acr_tls__u32((al_wrap((v << (n & 63))) | ((v & 4294967295) >> (al_wrap((32 - n)) & 63))))

# Make n zero bytes.
# local
def acr_tls__zero_bytes(n: int):
    return acr_tls__bytes_from_list((
        lambda __nl:
            __nl(__nl, 0, None)
    )((lambda __nl, i, acc: (reverse(acc) if (i >= n) else __nl(__nl, al_wrap((i + 1)), cons(0, acc))))))

# Curve25519 prime p = 2^255 - 19.
# local
def acr_tls__x25519_p():
    return 57896044618658097711785492504343953926634992332820282019728792003956564819949

# Montgomery ladder constant a24 = 121665.
# local
def acr_tls__x25519_a24():
    return 121665

# Modular add mod p.
# local
def acr_tls__fp_add(a, b):
    return ((a + b) % acr_tls__x25519_p())

# Modular sub mod p.
# local
def acr_tls__fp_sub(a, b):
    return (((a - b) + acr_tls__x25519_p()) % acr_tls__x25519_p())

# Modular mul mod p.
# local
def acr_tls__fp_mul(a, b):
    return ((a * b) % acr_tls__x25519_p())

# Modular exponentiation (square-and-multiply).
# local
def acr_tls__fp_pow(base, exp_val):
    __nl = (lambda __nl, b, e, acc: (
        acc
        if al_num_eq(e, 0)
        else __nl(__nl, acr_tls__fp_mul(b, b), al_div(e, 2), (acr_tls__fp_mul(acc, b) if al_num_eq((e % 2), 1) else acc))
    ))
    return __nl(__nl, (base % acr_tls__x25519_p()), exp_val, 1)

# Modular inverse via Fermat (z^(p-2) mod p).
# local
def acr_tls__fp_inv(z):
    return acr_tls__fp_pow(z, (acr_tls__x25519_p() - 2))

# Clamp X25519 scalar per RFC 7748.
# local
def acr_tls__x25519_clamp_scalar(k: str):
    b0 = (al_at(k, 0) & 248)
    b31 = ((al_at(k, 31) & 127) | 64)
    clamped = (bytes_byte(b0) + al_sub(k, 1, 31) + bytes_byte(b31))
    return acr_tls__bytes32_to_bigint(clamped)

# X25519 Montgomery ladder scalar multiplication returning 32 bytes (RFC 7748 §5 masks bit 255 of u).
def acr_tls__x25519_scalarmult(k: str, u: str):
    scalar = acr_tls__x25519_clamp_scalar(k)
    u_masked = (al_sub(u, 0, 31) + bytes_byte((al_at(u, 31) & 127)))
    u_val = (acr_tls__bytes32_to_bigint(u_masked) % acr_tls__x25519_p())
    __nl = (lambda __nl, i, x2, z2, x3, z3, swap: (
        (
            lambda rx2:
                (
                    lambda rz2:
                        acr_tls__bigint_to_bytes32(acr_tls__fp_mul(rx2, acr_tls__fp_inv(rz2)))
                )((z3 if al_num_eq(swap, 1) else z2))
        )((x3 if al_num_eq(swap, 1) else x2))
        if (i < 0)
        else (
            lambda bit:
                (
                    lambda s:
                        (
                            lambda nx2:
                                (
                                    lambda nz2:
                                        (
                                            lambda nx3:
                                                (
                                                    lambda nz3:
                                                        (
                                                            lambda a:
                                                                (
                                                                    lambda aa:
                                                                        (
                                                                            lambda b:
                                                                                (
                                                                                    lambda bb:
                                                                                        (
                                                                                            lambda e:
                                                                                                (
                                                                                                    lambda c:
                                                                                                        (
                                                                                                            lambda d:
                                                                                                                (
                                                                                                                    lambda da:
                                                                                                                        (
                                                                                                                            lambda cb:
                                                                                                                                (
                                                                                                                                    lambda rx3:
                                                                                                                                        (
                                                                                                                                            lambda rz3:
                                                                                                                                                (
                                                                                                                                                    lambda rx2:
                                                                                                                                                        (
                                                                                                                                                            lambda rz2:
                                                                                                                                                                __nl(__nl, al_wrap((i - 1)), rx2, rz2, rx3, rz3, bit)
                                                                                                                                                        )(acr_tls__fp_mul(e, acr_tls__fp_add(aa, acr_tls__fp_mul(acr_tls__x25519_a24(), e))))
                                                                                                                                                )(acr_tls__fp_mul(aa, bb))
                                                                                                                                        )(acr_tls__fp_mul(u_val, acr_tls__fp_mul(acr_tls__fp_sub(da, cb), acr_tls__fp_sub(da, cb))))
                                                                                                                                )(acr_tls__fp_mul(acr_tls__fp_add(da, cb), acr_tls__fp_add(da, cb)))
                                                                                                                        )(acr_tls__fp_mul(c, b))
                                                                                                                )(acr_tls__fp_mul(d, a))
                                                                                                        )(acr_tls__fp_sub(nx3, nz3))
                                                                                                )(acr_tls__fp_add(nx3, nz3))
                                                                                        )(acr_tls__fp_sub(aa, bb))
                                                                                )(acr_tls__fp_mul(b, b))
                                                                        )(acr_tls__fp_sub(nx2, nz2))
                                                                )(acr_tls__fp_mul(a, a))
                                                        )(acr_tls__fp_add(nx2, nz2))
                                                )((z2 if al_num_eq(s, 1) else z3))
                                        )((x2 if al_num_eq(s, 1) else x3))
                                )((z3 if al_num_eq(s, 1) else z2))
                        )((x3 if al_num_eq(s, 1) else x2))
                )((swap ^ bit))
        )(al_int((al_div(scalar, acr_tls__expt(2, i)) % 2)))
    ))
    return __nl(__nl, 254, 1, 0, u_val, 1, 0)

# X25519 base-point multiplication (u = 9).
def acr_tls__x25519_base(k: str):
    base9 = (bytes_byte(9) + acr_tls__zero_bytes(31))
    return acr_tls__x25519_scalarmult(k, base9)

# ChaCha20 quarter-round on 4 state words.
# local
def acr_tls__qr(a: int, b: int, c: int, d: int):
    a_2 = acr_tls__u32_plus_(a, b)
    d_2 = acr_tls__u32_rotl((d ^ a_2), 16)
    c_2 = acr_tls__u32_plus_(c, d_2)
    b_2 = acr_tls__u32_rotl((b ^ c_2), 12)
    a_3 = acr_tls__u32_plus_(a_2, b_2)
    d_3 = acr_tls__u32_rotl((d_2 ^ a_3), 8)
    c_3 = acr_tls__u32_plus_(c_2, d_3)
    b_3 = acr_tls__u32_rotl((b_2 ^ c_3), 7)
    return [a_3, b_3, c_3, d_3]

# Initialize ChaCha20 state from key(32), nonce(12), counter.
# local
def acr_tls__chacha20_init_state(key: str, counter: int, nonce: str):
    return [
        1634760805,
        857760878,
        2036477234,
        1797285236,
        bytes_u32_at(key, 0),
        bytes_u32_at(key, 4),
        bytes_u32_at(key, 8),
        bytes_u32_at(key, 12),
        bytes_u32_at(key, 16),
        bytes_u32_at(key, 20),
        bytes_u32_at(key, 24),
        bytes_u32_at(key, 28),
        counter,
        bytes_u32_at(nonce, 0),
        bytes_u32_at(nonce, 4),
        bytes_u32_at(nonce, 8)
    ]

# Apply a quarter-round to 4 positions in a 16-word state vec.
# local
def acr_tls__qr_state(s: list[Any], a: int, b: int, c: int, d: int):
    q = acr_tls__qr(al_at(s, a), al_at(s, b), al_at(s, c), al_at(s, d))
    return map_put(map_put(map_put(map_put(s, a, nth(0, q)), b, nth(1, q)), c, nth(2, q)), d, nth(3, q))

# Apply 20 rounds (10 double-rounds) of ChaCha20.
# local
def acr_tls__chacha20_rounds(st: list[Any]):
    __nl = (lambda __nl, r, s: (
        s
        if (r >= 10)
        else (
            lambda s_2:
                (
                    lambda s_3:
                        (
                            lambda s_4:
                                (
                                    lambda s_5:
                                        (
                                            lambda s_6:
                                                (
                                                    lambda s_7:
                                                        (
                                                            lambda s_8:
                                                                (lambda s_9: __nl(__nl, al_wrap((r + 1)), s_9))(acr_tls__qr_state(s_8, 3, 4, 9, 14))
                                                        )(acr_tls__qr_state(s_7, 2, 7, 8, 13))
                                                )(acr_tls__qr_state(s_6, 1, 6, 11, 12))
                                        )(acr_tls__qr_state(s_5, 0, 5, 10, 15))
                                )(acr_tls__qr_state(s_4, 3, 7, 11, 15))
                        )(acr_tls__qr_state(s_3, 2, 6, 10, 14))
                )(acr_tls__qr_state(s_2, 1, 5, 9, 13))
        )(acr_tls__qr_state(s, 0, 4, 8, 12))
    ))
    return __nl(__nl, 0, st)

# Produce 64-byte ChaCha20 block.
def acr_tls__chacha20_block(key: str, counter: int, nonce: str):
    init = acr_tls__chacha20_init_state(key, counter, nonce)
    mixed = acr_tls__chacha20_rounds(init)
    return bytes_concat(
        (
            lambda __nl:
                __nl(__nl, 0, None)
        )((lambda __nl, i, acc: (
                reverse(acc)
                if (i >= 16)
                else __nl(__nl, al_wrap((i + 1)), cons(bytes_u32(acr_tls__u32_plus_(al_at(init, i), al_at(mixed, i))), acc))
            )))
    )

# Encrypt/decrypt with ChaCha20 stream cipher.
def acr_tls__chacha20_encrypt(key: str, counter: int, nonce: str, plaintext: str):
    n = al_len(plaintext)
    __nl = (lambda __nl, i, ctr, acc: (
        bytes_concat(reverse(acc))
        if (i >= n)
        else (
            lambda block:
                (
                    lambda remaining:
                        (
                            lambda chunk_len:
                                (
                                    lambda pt_chunk:
                                        (
                                            lambda ks_chunk:
                                                (
                                                    lambda ct_chunk:
                                                        __nl(__nl, al_wrap((i + 64)), al_wrap((ctr + 1)), cons(ct_chunk, acc))
                                                )(acr_tls__bytes_xor(pt_chunk, ks_chunk))
                                        )(al_sub(block, 0, chunk_len))
                                )(al_sub(plaintext, i, al_wrap((i + chunk_len))))
                        )((64 if (remaining > 64) else remaining))
                )(al_wrap((n - i)))
        )(acr_tls__chacha20_block(key, ctr, nonce))
    ))
    return __nl(__nl, 0, counter, None)

# Poly1305 prime p = 2^130 - 5.
# local
def acr_tls__poly1305_p():
    return 1361129467683753853853498429727072845819

# Clamp Poly1305 r value per RFC 8439.
# local
def acr_tls__poly1305_clamp(r_bytes: str):
    b0 = al_at(r_bytes, 0)
    b1 = al_at(r_bytes, 1)
    b2 = al_at(r_bytes, 2)
    b3 = (al_at(r_bytes, 3) & 15)
    b4 = (al_at(r_bytes, 4) & 252)
    b5 = al_at(r_bytes, 5)
    b6 = al_at(r_bytes, 6)
    b7 = (al_at(r_bytes, 7) & 15)
    b8 = (al_at(r_bytes, 8) & 252)
    b9 = al_at(r_bytes, 9)
    b10 = al_at(r_bytes, 10)
    b11 = (al_at(r_bytes, 11) & 15)
    b12 = (al_at(r_bytes, 12) & 252)
    b13 = al_at(r_bytes, 13)
    b14 = al_at(r_bytes, 14)
    b15 = (al_at(r_bytes, 15) & 15)
    clamped = (bytes_byte(b0) + bytes_byte(b1) + bytes_byte(b2) + bytes_byte(b3) + bytes_byte(b4) + bytes_byte(b5) + bytes_byte(b6) + bytes_byte(b7) + bytes_byte(b8) + bytes_byte(b9) + bytes_byte(b10) + bytes_byte(b11) + bytes_byte(b12) + bytes_byte(b13) + bytes_byte(b14) + bytes_byte(b15))
    return acr_tls__bytes32_to_bigint((clamped + acr_tls__zero_bytes(16)))

# Compute Poly1305 MAC (16 bytes) over msg with one-time key (32 bytes).
def acr_tls__poly1305_mac(key: str, msg: str):
    r = acr_tls__poly1305_clamp(al_sub(key, 0, 16))
    s = acr_tls__bytes32_to_bigint((al_sub(key, 16, 32) + acr_tls__zero_bytes(16)))
    n = al_len(msg)
    __nl = (lambda __nl, i, acc: (
        (
            lambda final:
                al_sub(acr_tls__bigint_to_bytes32(final), 0, 16)
        )(((acc + s) % acr_tls__expt(2, 128)))
        if (i >= n)
        else (
            lambda remaining:
                (
                    lambda chunk_len:
                        (
                            lambda chunk:
                                (
                                    lambda block_bytes:
                                        (
                                            lambda block_val:
                                                (
                                                    lambda acc_2:
                                                        __nl(__nl, al_wrap((i + 16)), acc_2)
                                                )((((acc + block_val) * r) % acr_tls__poly1305_p()))
                                        )(acr_tls__bytes32_to_bigint((block_bytes + acr_tls__zero_bytes(al_wrap((31 - chunk_len))))))
                                )((chunk + bytes_byte(1)))
                        )(al_sub(msg, i, al_wrap((i + chunk_len))))
                )((16 if (remaining > 16) else remaining))
        )(al_wrap((n - i)))
    ))
    return __nl(__nl, 0, 0)

# Pad to 16-byte boundary.
# local
def acr_tls__aead_pad16(data: str):
    rem = (al_len(data) % 16)
    if al_num_eq(rem, 0):
        return ""
    else:
        return acr_tls__zero_bytes(al_wrap((16 - al_int(rem))))

# Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
# local
def acr_tls__aead_construct(aad: str, ct: str):
    return (aad + acr_tls__aead_pad16(aad) + ct + acr_tls__aead_pad16(ct) + bytes_u64(al_len(aad)) + bytes_u64(al_len(ct)))

# AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
def acr_tls__aead_encrypt(key: str, nonce: str, aad: str, plaintext: str):
    poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
    ct = acr_tls__chacha20_encrypt(key, 1, nonce, plaintext)
    __th_1 = ct
    __th_2 = acr_tls__aead_construct(aad, __th_1)
    __th_3 = acr_tls__poly1305_mac(poly_key, __th_2)
    return (ct + __th_3)

# AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
def acr_tls__aead_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str):
    total = al_len(ciphertext_tag)
    if (total < 16):
        return None
    else:
        ct_len = al_wrap((total - 16))
        ct = al_sub(ciphertext_tag, 0, ct_len)
        tag = al_sub(ciphertext_tag, ct_len, total)
        poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
        mac_data = acr_tls__aead_construct(aad, ct)
        expected = acr_tls__poly1305_mac(poly_key, mac_data)
        if al_truthy(acr_tls__bytes_ct_eq(tag, expected)):
            return acr_tls__chacha20_encrypt(key, 1, nonce, ct)
        else:
            return None

# HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
def acr_tls__hkdf_extract(salt: str, ikm: str):
    return hmac_sha256(salt, ikm)

# HKDF-Expand(prk, info, length).
def acr_tls__hkdf_expand(prk: str, info: str, length: int):
    __nl = (lambda __nl, i, prev, acc: (
        al_sub(acc, 0, length)
        if (al_len(acc) >= length)
        else (
            lambda block:
                __nl(__nl, al_wrap((i + 1)), block, (acc + block))
        )(hmac_sha256(prk, (prev + info + bytes_byte(i))))
    ))
    return __nl(__nl, 1, "", "")

# TLS 1.3 HKDF-Expand-Label.
def acr_tls__hkdf_expand_label(secret: str, label: str, context: str, length: int):
    tls_label = ("tls13 " + label)
    hkdf_label = (acr_tls__bytes_u16_be(length) + bytes_byte(al_len(tls_label)) + tls_label + bytes_byte(al_len(context)) + context)
    return acr_tls__hkdf_expand(secret, hkdf_label, length)

# Derive-Secret for TLS 1.3 key schedule.
def acr_tls__derive_secret(secret: str, label: str, messages: str):
    return acr_tls__hkdf_expand_label(secret, label, sha256(messages), 32)

# 32 zero bytes for HKDF inputs.
# local
def acr_tls__zero_key():
    return acr_tls__zero_bytes(32)

# Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash.
# local
def acr_tls__tls13_derive_hs_secrets(shared_secret: str, hello_hash: str):
    early_secret = acr_tls__hkdf_extract(acr_tls__zero_key(), acr_tls__zero_key())
    derived = acr_tls__derive_secret(early_secret, "derived", "")
    hs_secret = acr_tls__hkdf_extract(derived, shared_secret)
    c_hs = acr_tls__hkdf_expand_label(hs_secret, "c hs traffic", hello_hash, 32)
    s_hs = acr_tls__hkdf_expand_label(hs_secret, "s hs traffic", hello_hash, 32)
    c_key = acr_tls__hkdf_expand_label(c_hs, "key", "", 32)
    c_iv = acr_tls__hkdf_expand_label(c_hs, "iv", "", 12)
    s_key = acr_tls__hkdf_expand_label(s_hs, "key", "", 32)
    s_iv = acr_tls__hkdf_expand_label(s_hs, "iv", "", 12)
    return {
        sym("hs-secret"): hs_secret,
        sym("c-hs"): c_hs,
        sym("s-hs"): s_hs,
        sym("c-key"): c_key,
        sym("c-iv"): c_iv,
        sym("s-key"): s_key,
        sym("s-iv"): s_iv
    }

# Derive TLS 1.3 application secrets.
# local
def acr_tls__tls13_derive_app_secrets(hs_secret: str, full_hash: str):
    derived = acr_tls__derive_secret(hs_secret, "derived", "")
    master = acr_tls__hkdf_extract(derived, acr_tls__zero_key())
    c_ap = acr_tls__hkdf_expand_label(master, "c ap traffic", full_hash, 32)
    s_ap = acr_tls__hkdf_expand_label(master, "s ap traffic", full_hash, 32)
    c_key = acr_tls__hkdf_expand_label(c_ap, "key", "", 32)
    c_iv = acr_tls__hkdf_expand_label(c_ap, "iv", "", 12)
    s_key = acr_tls__hkdf_expand_label(s_ap, "key", "", 32)
    s_iv = acr_tls__hkdf_expand_label(s_ap, "iv", "", 12)
    return {
        sym("c-key"): c_key,
        sym("c-iv"): c_iv,
        sym("s-key"): s_key,
        sym("s-iv"): s_iv,
        sym("c-ap"): c_ap,
        sym("s-ap"): s_ap
    }

# Compute finished verify data.
# local
def acr_tls__tls13_finished_verify(base_key: str, th: str):
    fk = acr_tls__hkdf_expand_label(base_key, "finished", "", 32)
    return hmac_sha256(fk, th)

# XOR two BigInts as 64-bit values.
# local
def acr_tls__big_xor64(a, b):
    a_2 = (a % acr_tls__expt(2, 64))
    b_2 = (b % acr_tls__expt(2, 64))
    __nl = (lambda __nl, i, acc: (
        acc
        if (i >= 64)
        else (
            lambda ba:
                (
                    lambda bb:
                        (
                            lambda bx:
                                __nl(__nl, al_wrap((i + 1)), ((acc + acr_tls__expt(2, i)) if al_num_eq(bx, 1) else acc))
                        )((ba ^ bb))
                )(al_int((al_div(b_2, acr_tls__expt(2, i)) % 2)))
        )(al_int((al_div(a_2, acr_tls__expt(2, i)) % 2)))
    ))
    return __nl(__nl, 0, 0)

# BigInt right-rotate for 64-bit values.
# local
def acr_tls__big_rotr64(v, n):
    return (al_div((v % acr_tls__expt(2, 64)), acr_tls__expt(2, n)) + ((v % acr_tls__expt(2, n)) * acr_tls__expt(2, (64 - n))))

# BigInt right-shift for 64-bit values.
# local
def acr_tls__big_shr64(v, n):
    return al_div((v % acr_tls__expt(2, 64)), acr_tls__expt(2, n))

# BigInt 64-bit mask.
# local
def acr_tls__big_mask64(v):
    return (v % acr_tls__expt(2, 64))

# XOR three 64-bit BigInts.
# local
def acr_tls__xor3_64(a, b, c):
    return acr_tls__big_xor64(acr_tls__big_xor64(a, b), c)

# SHA-512 Ch(x,y,z) bitwise.
# local
def acr_tls__sha512_ch(x, y, z):
    x_2 = (x % acr_tls__expt(2, 64))
    y_2 = (y % acr_tls__expt(2, 64))
    z_2 = (z % acr_tls__expt(2, 64))
    __nl = (lambda __nl, i, acc: (
        acc
        if (i >= 64)
        else (
            lambda bx:
                (
                    lambda by:
                        (
                            lambda bz:
                                (
                                    lambda bit:
                                        __nl(__nl, al_wrap((i + 1)), ((acc + acr_tls__expt(2, i)) if al_num_eq(bit, 1) else acc))
                                )(((bx & by) ^ ((bx ^ 1) & bz)))
                        )(al_int((al_div(z_2, acr_tls__expt(2, i)) % 2)))
                )(al_int((al_div(y_2, acr_tls__expt(2, i)) % 2)))
        )(al_int((al_div(x_2, acr_tls__expt(2, i)) % 2)))
    ))
    return __nl(__nl, 0, 0)

# SHA-512 Maj(x,y,z) bitwise.
# local
def acr_tls__sha512_maj(x, y, z):
    x_2 = (x % acr_tls__expt(2, 64))
    y_2 = (y % acr_tls__expt(2, 64))
    z_2 = (z % acr_tls__expt(2, 64))
    __nl = (lambda __nl, i, acc: (
        acc
        if (i >= 64)
        else (
            lambda bx:
                (
                    lambda by:
                        (
                            lambda bz:
                                (
                                    lambda bit:
                                        __nl(__nl, al_wrap((i + 1)), ((acc + acr_tls__expt(2, i)) if al_num_eq(bit, 1) else acc))
                                )((((bx & by) ^ (bx & bz)) ^ (by & bz)))
                        )(al_int((al_div(z_2, acr_tls__expt(2, i)) % 2)))
                )(al_int((al_div(y_2, acr_tls__expt(2, i)) % 2)))
        )(al_int((al_div(x_2, acr_tls__expt(2, i)) % 2)))
    ))
    return __nl(__nl, 0, 0)

# SHA-512 lowercase sigma0.
# local
def acr_tls__sha512_s0(x):
    return acr_tls__xor3_64(acr_tls__big_rotr64(x, 1), acr_tls__big_rotr64(x, 8), acr_tls__big_shr64(x, 7))

# SHA-512 lowercase sigma1.
# local
def acr_tls__sha512_s1(x):
    return acr_tls__xor3_64(acr_tls__big_rotr64(x, 19), acr_tls__big_rotr64(x, 61), acr_tls__big_shr64(x, 6))

# SHA-512 uppercase Sigma0.
# local
def acr_tls__sha512_cap_s0(x):
    return acr_tls__xor3_64(acr_tls__big_rotr64(x, 28), acr_tls__big_rotr64(x, 34), acr_tls__big_rotr64(x, 39))

# SHA-512 uppercase Sigma1.
# local
def acr_tls__sha512_cap_s1(x):
    return acr_tls__xor3_64(acr_tls__big_rotr64(x, 14), acr_tls__big_rotr64(x, 18), acr_tls__big_rotr64(x, 41))

# Read 64-bit big-endian from byte string.
# local
def acr_tls__get_u64_be(s: str, i: int):
    __nl = (lambda __nl, j, acc: (acc if (j >= 8) else __nl(__nl, al_wrap((j + 1)), ((acc * 256) + al_at(s, al_wrap((i + j)))))))
    return __nl(__nl, 0, 0)

# Encode 64-bit BigInt as 8 big-endian bytes.
# local
def acr_tls__put_u64_be(v):
    return acr_tls__bytes_from_list((
        lambda __nl:
            __nl(__nl, 0, None)
    )((lambda __nl, i, acc: (
            acc
            if (i >= 8)
            else __nl(__nl, al_wrap((i + 1)), cons(al_int((al_div(v, acr_tls__expt(2, al_wrap((i * 8)))) % 256)), acc))
        ))))

# SHA-512 round constants.
# local
def acr_tls__sha512_k():
    return [
        4794697086780616226,
        8158064640168781261,
        13096744586834688815,
        16840607885511220156,
        4131703408338449720,
        6480981068601479193,
        10538285296894168987,
        12329834152419229976,
        15566598209576043074,
        1334009975649890238,
        2608012711638119052,
        6128411473006802146,
        8268148722764581231,
        9286055187155687089,
        11230858885718282805,
        13951009754708518548,
        16472876342353939154,
        17275323862435702243,
        1135362057144423861,
        2597628984639134821,
        3308224258029322869,
        5365058923640841347,
        6679025012923562964,
        8573033837759648693,
        10970295158949994411,
        12119686244451234320,
        12683024718118986047,
        13788192230050041572,
        14330467153632333762,
        15395433587784984357,
        489312712824947311,
        1452737877330783856,
        2861767655752347644,
        3322285676063803686,
        5560940570517711597,
        5996557281743188959,
        7280758554555802590,
        8532644243296465576,
        9350256976987008742,
        10552545826968843579,
        11727347734174303076,
        12113106623233404929,
        14000437183269869457,
        14369950271660146224,
        15101387698204529176,
        15463397548674623760,
        17586052441742319658,
        1182934255886127544,
        1847814050463011016,
        2177327727835720531,
        2830643537854262169,
        3796741975233480872,
        4115178125766777443,
        5681478168544905931,
        6601373596472566643,
        7507060721942968483,
        8399075790359081724,
        8693463985226723168,
        9568029438360202098,
        10144078919501101548,
        10430055236837252648,
        11840083180663258601,
        13761210420658862357,
        14299343276471374635,
        14566680578165727644,
        15097957966210449927,
        16922976911328602910,
        17689382322260857208,
        500013540394364858,
        748580250866718886,
        1242879168328830382,
        1977374033974150939,
        2944078676154940804,
        3659926193048069267,
        4368137639120453308,
        4836135668995329356,
        5532061633213252278,
        6448918945643986474,
        6902733635092675308,
        7801388544844847127
    ]

# SHA-512 initial hash values.
# local
def acr_tls__sha512_h0():
    return [
        7640891576956012808,
        13503953896175478587,
        4354685564936845355,
        11912009170470909681,
        5840696475078001361,
        11170449401992604703,
        2270897969802886507,
        6620516959819538809
    ]

# Pad message for SHA-512.
# local
def acr_tls__sha512_pad(msg: str):
    ml = al_len(msg)
    ml_bits = (ml * 8)
    padded = (msg + bytes_byte(128))
    pl = al_len(padded)
    rem = (pl % 128)
    zeros_needed = (al_wrap((240 - al_int(rem))) if (al_int(rem) > 112) else al_wrap((112 - al_int(rem))))
    padded_2 = (padded + acr_tls__zero_bytes(zeros_needed))
    padded_3 = (padded_2 + acr_tls__put_u64_be(0) + acr_tls__put_u64_be(ml_bits))
    return padded_3

# Process one SHA-512 block (128 bytes).
# local
def acr_tls__sha512_block(blk: str, h: list[Any]):
    k = acr_tls__sha512_k()
    w = (
        lambda __nl:
            __nl(__nl, 0, [
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0
            ])
    )((lambda __nl, i, wv: (wv if (i >= 80) else (__nl(__nl, al_wrap((i + 1)), map_put(wv, i, acr_tls__get_u64_be(blk, al_wrap((i * 8))))) if (i < 16) else (
            lambda w2:
                (
                    lambda w7:
                        (
                            lambda w15:
                                (
                                    lambda w16:
                                        (
                                            lambda val:
                                                __nl(__nl, al_wrap((i + 1)), map_put(wv, i, val))
                                        )(acr_tls__big_mask64((acr_tls__sha512_s1(w2) + (w7 + (acr_tls__sha512_s0(w15) + w16)))))
                                )(al_at(wv, al_wrap((i - 16))))
                        )(al_at(wv, al_wrap((i - 15))))
                )(al_at(wv, al_wrap((i - 7))))
        )(al_at(wv, al_wrap((i - 2))))))))
    __nl = (lambda __nl, i, a, b, c, d, e, f, g, hh: (
        [
            acr_tls__big_mask64((al_at(h, 0) + a)),
            acr_tls__big_mask64((al_at(h, 1) + b)),
            acr_tls__big_mask64((al_at(h, 2) + c)),
            acr_tls__big_mask64((al_at(h, 3) + d)),
            acr_tls__big_mask64((al_at(h, 4) + e)),
            acr_tls__big_mask64((al_at(h, 5) + f)),
            acr_tls__big_mask64((al_at(h, 6) + g)),
            acr_tls__big_mask64((al_at(h, 7) + hh))
        ]
        if (i >= 80)
        else (
            lambda t1:
                (
                    lambda t2:
                        __nl(__nl, al_wrap((i + 1)), acr_tls__big_mask64((t1 + t2)), a, b, c, acr_tls__big_mask64((d + t1)), e, f, g)
                )(acr_tls__big_mask64((acr_tls__sha512_cap_s0(a) + acr_tls__sha512_maj(a, b, c))))
        )(acr_tls__big_mask64((hh + (acr_tls__sha512_cap_s1(e) + (acr_tls__sha512_ch(e, f, g) + (al_at(k, i) + al_at(w, i)))))))
    ))
    return __nl(__nl, 0, al_at(h, 0), al_at(h, 1), al_at(h, 2), al_at(h, 3), al_at(h, 4), al_at(h, 5), al_at(h, 6), al_at(h, 7))

# Compute SHA-512 hash (64-byte raw digest).
def acr_tls__sha512(msg: str):
    padded = acr_tls__sha512_pad(msg)
    nblocks = al_div(al_len(padded), 128)
    __nl = (lambda __nl, i, h: (
        bytes_concat(
            (
                lambda __nl_2:
                    __nl_2(__nl_2, 0, None)
            )((lambda __nl_2, j, acc: (
                    reverse(acc)
                    if (j >= 8)
                    else __nl_2(__nl_2, al_wrap((j + 1)), cons(acr_tls__put_u64_be(al_at(h, j)), acc))
                )))
        )
        if (i >= nblocks)
        else __nl(__nl, al_wrap((i + 1)), acr_tls__sha512_block(al_sub(padded, al_wrap((i * 128)), al_wrap((al_wrap((i + 1)) * 128))), h))
    ))
    return __nl(__nl, 0, acr_tls__sha512_h0())

# Ed25519 prime (same as X25519).
# local
def acr_tls__ed_p():
    return acr_tls__x25519_p()

# Ed25519 curve constant d = -121665 / 121666 mod p.
# local
def acr_tls__ed_d():
    return 37095705934669439343138083508754565189542113879843219016388785533085940283555

# Ed25519 group order L.
# local
def acr_tls__ed_l():
    return 7237005577332262213973186563042994240857116359379907606001950938285454250989

# Ed25519 base point y coordinate (4/5 mod p).
# local
def acr_tls__ed_by():
    return 46316835694926478169428394003475163141307993866256225615783033603165251855960

# Recover x from y for Ed25519.
# local
def acr_tls__ed_recover_x(y):
    y2 = acr_tls__fp_mul(y, y)
    num = acr_tls__fp_sub(y2, 1)
    den = acr_tls__fp_add(acr_tls__fp_mul(acr_tls__ed_d(), y2), 1)
    x2 = acr_tls__fp_mul(num, acr_tls__fp_inv(den))
    x = acr_tls__fp_pow(x2, al_div((acr_tls__ed_p() + 3), 8))
    x_2 = (
        acr_tls__fp_mul(x, acr_tls__fp_pow(2, al_div((acr_tls__ed_p() - 1), 4)))
        if (not al_num_eq(acr_tls__fp_mul(x, x), x2))
        else x
    )
    x_3 = (acr_tls__fp_sub(acr_tls__ed_p(), x_2) if al_num_eq((x_2 % 2), 1) else x_2)
    return x_3

# Ed25519 base point x coordinate.
# local
def acr_tls__ed_bx():
    return 15112221349535400772501151409588531511454012693041857206046113283949847762202

# Ed25519 base point in extended coordinates (x, y, z, t).
# local
def acr_tls__ed_b():
    return [acr_tls__ed_bx(), acr_tls__ed_by(), 1, acr_tls__fp_mul(acr_tls__ed_bx(), acr_tls__ed_by())]

# Ed25519 identity point.
# local
def acr_tls__ed_identity():
    return [0, 1, 1, 0]

# Ed25519 extended point addition.
# local
def acr_tls__ed_point_add(p1, p2):
    x1 = nth(0, p1)
    y1 = nth(1, p1)
    z1 = nth(2, p1)
    t1 = nth(3, p1)
    x2 = nth(0, p2)
    y2 = nth(1, p2)
    z2 = nth(2, p2)
    t2 = nth(3, p2)
    a = acr_tls__fp_mul(acr_tls__fp_sub(y1, x1), acr_tls__fp_sub(y2, x2))
    b = acr_tls__fp_mul(acr_tls__fp_add(y1, x1), acr_tls__fp_add(y2, x2))
    c = acr_tls__fp_mul(acr_tls__fp_mul(2, acr_tls__fp_mul(acr_tls__ed_d(), t1)), t2)
    dd = acr_tls__fp_mul(2, acr_tls__fp_mul(z1, z2))
    e = acr_tls__fp_sub(b, a)
    f = acr_tls__fp_sub(dd, c)
    g = acr_tls__fp_add(dd, c)
    hv = acr_tls__fp_add(b, a)
    x3 = acr_tls__fp_mul(e, f)
    y3 = acr_tls__fp_mul(g, hv)
    t3 = acr_tls__fp_mul(e, hv)
    z3 = acr_tls__fp_mul(f, g)
    return [x3, y3, z3, t3]

# Ed25519 scalar multiplication via double-and-add.
# local
def acr_tls__ed_scalarmult(scalar, point):
    __nl = (lambda __nl, i, acc: (
        acc
        if (i < 0)
        else (
            lambda acc2:
                (
                    lambda bit:
                        (
                            lambda acc2_2:
                                __nl(__nl, al_wrap((i - 1)), acc2_2)
                        )((acr_tls__ed_point_add(acc2, point) if al_num_eq(bit, 1) else acc2))
                )(al_int((al_div(scalar, acr_tls__expt(2, i)) % 2)))
        )(acr_tls__ed_point_add(acc, acc))
    ))
    return __nl(__nl, 255, acr_tls__ed_identity())

# Encode Ed25519 point to 32 bytes.
# local
def acr_tls__ed_encode_point(pt):
    x = nth(0, pt)
    y = nth(1, pt)
    z = nth(2, pt)
    zi = acr_tls__fp_inv(z)
    xn = acr_tls__fp_mul(x, zi)
    yn = acr_tls__fp_mul(y, zi)
    enc = acr_tls__bigint_to_bytes32(yn)
    if al_num_eq((xn % 2), 1):
        return (al_sub(enc, 0, 31) + bytes_byte((al_at(enc, 31) | 128)))
    else:
        return enc

# Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
# local
def acr_tls__ed_decode_point(s: str):
    y = acr_tls__bytes32_to_bigint((al_sub(s, 0, 31) + bytes_byte((al_at(s, 31) & 127))))
    x_sign = (al_at(s, 31) & 128)
    if (y >= acr_tls__ed_p()):
        return None
    else:
        y2 = acr_tls__fp_mul(y, y)
        num = acr_tls__fp_sub(y2, 1)
        den = acr_tls__fp_add(acr_tls__fp_mul(acr_tls__ed_d(), y2), 1)
        x2 = acr_tls__fp_mul(num, acr_tls__fp_inv(den))
        x = acr_tls__fp_pow(x2, al_div((acr_tls__ed_p() + 3), 8))
        x_2 = (
            acr_tls__fp_mul(x, acr_tls__fp_pow(2, al_div((acr_tls__ed_p() - 1), 4)))
            if (not al_num_eq(acr_tls__fp_mul(x, x), x2))
            else x
        )
        if (not al_num_eq(acr_tls__fp_mul(x_2, x_2), x2)):
            return None
        elif (al_num_eq(x_2, 0) and (not al_num_eq(x_sign, 0))):
            return None
        else:
            x_3 = (acr_tls__fp_sub(acr_tls__ed_p(), x_2) if (al_num_eq((x_2 % 2), 0) and (not al_num_eq(x_sign, 0))) else (acr_tls__fp_sub(acr_tls__ed_p(), x_2) if (al_num_eq((x_2 % 2), 1) and al_num_eq(x_sign, 0)) else x_2))
            return [x_3, y, 1, acr_tls__fp_mul(x_3, y)]

# Expand Ed25519 secret: returns (cons scalar prefix).
# local
def acr_tls__ed_expand_secret(seed: str):
    h = acr_tls__sha512(seed)
    a_bytes = al_sub(h, 0, 32)
    b0 = (al_at(a_bytes, 0) & 248)
    b31 = ((al_at(a_bytes, 31) & 63) | 64)
    a = acr_tls__bytes32_to_bigint((bytes_byte(b0) + al_sub(a_bytes, 1, 31) + bytes_byte(b31)))
    return cons(a, al_sub(h, 32, 64))

# Compute Ed25519 public key from seed.
# local
def acr_tls__ed25519_pubkey(seed: str):
    expanded = acr_tls__ed_expand_secret(seed)
    a = head(expanded)
    return acr_tls__ed_encode_point(acr_tls__ed_scalarmult(a, acr_tls__ed_b()))

# Reduce 64-byte hash mod L.
# local
def acr_tls__ed_hash_to_scalar(h: str):
    __nl = (lambda __nl, i, acc: (
        (acc % acr_tls__ed_l())
        if (i < 0)
        else __nl(__nl, al_wrap((i - 1)), ((acc * 256) + al_at(h, i)))
    ))
    return __nl(__nl, 63, 0)

# Sign a message with Ed25519 (returns 64-byte signature).
def acr_tls__ed25519_sign(seed: str, msg: str):
    expanded = acr_tls__ed_expand_secret(seed)
    a = head(expanded)
    prefix = tail(expanded)
    pub = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(a, acr_tls__ed_b()))
    r_hash = acr_tls__sha512((prefix + msg))
    r_sc = acr_tls__ed_hash_to_scalar(r_hash)
    r_enc = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(r_sc, acr_tls__ed_b()))
    k_hash = acr_tls__sha512((r_enc + pub + msg))
    k = acr_tls__ed_hash_to_scalar(k_hash)
    sv = ((r_sc + (k * a)) % acr_tls__ed_l())
    return (r_enc + acr_tls__bigint_to_bytes32(sv))

# Verify Ed25519 signature with strict validation.
def acr_tls__ed25519_verify(pub: str, msg: str, sig: str):
    if ((not al_num_eq(al_len(pub), 32)) or (not al_num_eq(al_len(sig), 64))):
        return None
    else:
        r_bytes = al_sub(sig, 0, 32)
        sv = acr_tls__bytes32_to_bigint(al_sub(sig, 32, 64))
        if ((sv < 0) or (sv >= acr_tls__ed_l())):
            return None
        else:
            r_pt = acr_tls__ed_decode_point(r_bytes)
            a_pt = acr_tls__ed_decode_point(pub)
            if ((r_pt is None) or (a_pt is None)):
                return None
            elif (al_num_eq(nth(0, a_pt), 0) and al_num_eq(nth(1, a_pt), 1)):
                return None
            else:
                cofactor_enc = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(8, a_pt))
                if al_equal(cofactor_enc, acr_tls__ed_encode_point(acr_tls__ed_identity())):
                    return None
                else:
                    k_hash = acr_tls__sha512((r_bytes + pub + msg))
                    k = acr_tls__ed_hash_to_scalar(k_hash)
                    sb = acr_tls__ed_scalarmult(sv, acr_tls__ed_b())
                    ka = acr_tls__ed_scalarmult(k, a_pt)
                    rka = acr_tls__ed_point_add(r_pt, ka)
                    lhs = acr_tls__ed_encode_point(sb)
                    rhs = acr_tls__ed_encode_point(rka)
                    return al_equal(lhs, rhs)

# DER encode length.
# local
def acr_tls__der_length(n: int):
    if (n < 128):
        return bytes_byte(n)
    elif (n < 256):
        return (bytes_byte(129) + bytes_byte(n))
    else:
        return (bytes_byte(130) + acr_tls__bytes_u16_be(n))

# DER wrap content with tag.
# local
def acr_tls__der_wrap(tag: int, content: str):
    return (bytes_byte(tag) + acr_tls__der_length(al_len(content)) + content)

# DER SEQUENCE.
# local
def acr_tls__der_seq(content):
    return acr_tls__der_wrap(48, content)

# DER BIT STRING with 0 unused bits.
# local
def acr_tls__der_bitstring(content: str):
    return acr_tls__der_wrap(3, (bytes_byte(0) + content))

# Ed25519 OID: 1.3.101.112.
# local
def acr_tls__ed25519_oid():
    return (bytes_byte(6) + bytes_byte(3) + bytes_byte(43) + bytes_byte(101) + bytes_byte(112))

# Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
# !caps: !fs-ro
def acr_tls__acr_tls_self_signed_cert():
    seed = acr_tls__random_bytes(32)
    pub = acr_tls__ed25519_pubkey(seed)
    version = acr_tls__der_wrap(160, acr_tls__der_wrap(2, bytes_byte(2)))
    serial = acr_tls__der_wrap(2, bytes_byte(1))
    sig_alg = acr_tls__der_seq(acr_tls__ed25519_oid())
    cn_oid = (bytes_byte(85) + bytes_byte(4) + bytes_byte(3))
    issuer = acr_tls__der_seq(acr_tls__der_wrap(49, acr_tls__der_seq((acr_tls__der_wrap(6, cn_oid) + acr_tls__der_wrap(12, "alien")))))
    validity = acr_tls__der_seq((acr_tls__der_wrap(23, "240101000000Z") + acr_tls__der_wrap(23, "340101000000Z")))
    spki = acr_tls__der_seq((acr_tls__der_seq(acr_tls__ed25519_oid()) + acr_tls__der_bitstring(pub)))
    tbs = acr_tls__der_seq((version + serial + sig_alg + issuer + validity + issuer + spki))
    sig = acr_tls__ed25519_sign(seed, tbs)
    cert = acr_tls__der_seq((tbs + sig_alg + acr_tls__der_bitstring(sig)))
    return cons(cert, seed)

# Write a TLS plaintext record to fd.
# local
# !caps: !io
def acr_tls__tls_write_record(fd: int, ct: int, body: str):
    hdr = (bytes_byte(ct) + bytes_byte(3) + bytes_byte(3) + acr_tls__bytes_u16_be(al_len(body)))
    return acr_tcp_write(fd, (hdr + body), 10000)

# Build nonce by XORing IV with sequence number.
# local
def acr_tls__tls_nonce(iv: str, seq: int):
    seq_bytes = (acr_tls__zero_bytes(4) + acr_tls__bytes_u64_be(seq))
    return acr_tls__bytes_xor(iv, seq_bytes)

# Write an encrypted TLS 1.3 record.
# local
# !caps: !io
def acr_tls__tls_write_enc(fd: int, key: str, iv: str, seq: int, ct: int, body: str):
    inner = (body + bytes_byte(ct))
    nonce = acr_tls__tls_nonce(iv, seq)
    enc_len = al_wrap((al_len(inner) + 16))
    aad = (bytes_byte(23) + bytes_byte(3) + bytes_byte(3) + acr_tls__bytes_u16_be(enc_len))
    encrypted = acr_tls__aead_encrypt(key, nonce, aad, inner)
    return acr_tcp_write(fd, (aad + encrypted), 10000)

# Tail-recursive helper reading exact remaining bytes from fd.
# local
# !caps: !io
def acr_tls__tcp_read_exact_loop(fd: int, remaining: int, timeout_ms: int, acc: str):
    if (remaining <= 0):
        return acc
    else:
        chunk = acr_tcp_read(fd, remaining, timeout_ms)
        if ((chunk is None) or al_equal(chunk, "")):
            return None
        else:
            return acr_tls__tcp_read_exact_loop(fd, al_wrap((remaining - al_len(chunk))), timeout_ms, (acc + chunk))

# Read exactly n bytes from fd.
# local
# !caps: !io
def acr_tls__tcp_read_exact(fd: int, n: int, timeout_ms: int):
    return acr_tls__tcp_read_exact_loop(fd, n, timeout_ms, "")

# Read one TLS record. Returns (cons content-type body) or nil.
# local
# !caps: !io
def acr_tls__tls_read_record(fd: int, timeout_ms: int):
    hdr = acr_tls__tcp_read_exact(fd, 5, timeout_ms)
    if (hdr is None):
        return None
    else:
        ct = al_at(hdr, 0)
        rec_len = acr_tls__u16_be_at(hdr, 3)
        body = acr_tls__tcp_read_exact(fd, rec_len, timeout_ms)
        if (body is None):
            return None
        else:
            return cons(ct, body)

# Decrypt a TLS 1.3 encrypted record. Returns (cons inner-ct plaintext) or nil.
# local
def acr_tls__tls_decrypt_record(body: str, key: str, iv: str, seq: int):
    nonce = acr_tls__tls_nonce(iv, seq)
    aad = (bytes_byte(23) + bytes_byte(3) + bytes_byte(3) + acr_tls__bytes_u16_be(al_len(body)))
    inner = acr_tls__aead_decrypt(key, nonce, aad, body)
    if (inner is None):
        return None
    else:
        __nl = (lambda __nl, i: (
            None
            if (i < 0)
            else (
                lambda b:
                    (__nl(__nl, al_wrap((i - 1))) if al_num_eq(b, 0) else cons(b, al_sub(inner, 0, i)))
            )(al_at(inner, i))
        ))
        return __nl(__nl, al_wrap((al_len(inner) - 1)))

# Build ClientHello handshake message.
# local
def acr_tls__tls_build_client_hello(random: str, pub_key: str):
    ciphers = (acr_tls__bytes_u16_be(2) + bytes_byte(19) + bytes_byte(3))
    comp = (bytes_byte(1) + bytes_byte(0))
    ext_ver = (acr_tls__bytes_u16_be(43) + acr_tls__bytes_u16_be(3) + bytes_byte(2) + bytes_byte(3) + bytes_byte(4))
    ext_grp = (acr_tls__bytes_u16_be(10) + acr_tls__bytes_u16_be(4) + acr_tls__bytes_u16_be(2) + acr_tls__bytes_u16_be(29))
    ext_sig = (acr_tls__bytes_u16_be(13) + acr_tls__bytes_u16_be(4) + acr_tls__bytes_u16_be(2) + bytes_byte(8) + bytes_byte(7))
    ke = (acr_tls__bytes_u16_be(29) + acr_tls__bytes_u16_be(32) + pub_key)
    ext_ks = (acr_tls__bytes_u16_be(51) + acr_tls__bytes_u16_be(al_wrap((2 + al_len(ke)))) + acr_tls__bytes_u16_be(al_len(ke)) + ke)
    sni_host = "localhost"
    sni_e = (bytes_byte(0) + acr_tls__bytes_u16_be(al_len(sni_host)) + sni_host)
    ext_sni = (acr_tls__bytes_u16_be(0) + acr_tls__bytes_u16_be(al_wrap((2 + al_len(sni_e)))) + acr_tls__bytes_u16_be(al_len(sni_e)) + sni_e)
    exts = (ext_sni + ext_ver + ext_grp + ext_sig + ext_ks)
    ch_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(0) + ciphers + comp + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(1) + acr_tls__bytes_u24_be(al_len(ch_body)) + ch_body)

# Build ServerHello handshake message.
# local
def acr_tls__tls_build_server_hello(random: str, pub_key: str, session_id: str):
    ext_ver = (acr_tls__bytes_u16_be(43) + acr_tls__bytes_u16_be(2) + bytes_byte(3) + bytes_byte(4))
    ext_ks = (acr_tls__bytes_u16_be(51) + acr_tls__bytes_u16_be(36) + acr_tls__bytes_u16_be(29) + acr_tls__bytes_u16_be(32) + pub_key)
    exts = (ext_ver + ext_ks)
    sh_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(al_len(session_id)) + session_id + bytes_byte(19) + bytes_byte(3) + bytes_byte(0) + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(2) + acr_tls__bytes_u24_be(al_len(sh_body)) + sh_body)

# Parse ServerHello to extract X25519 public key (fully bounds-checked).
# local
def acr_tls__tls_parse_server_hello(sh: str):
    slen = al_len(sh)
    if ((slen < 4) or (not al_num_eq(al_at(sh, 0), 2))):
        return None
    else:
        blen = acr_tls__u24_be_at(sh, 1)
        if (al_wrap((4 + blen)) > slen):
            return None
        else:
            b = al_sub(sh, 4, al_wrap((4 + blen)))
            bn = al_len(b)
            if (bn < 40):
                return None
            else:
                sid_len = al_at(b, 34)
                off = al_wrap((38 + sid_len))
                if (al_wrap((off + 2)) > bn):
                    return None
                else:
                    ext_len = acr_tls__u16_be_at(b, off)
                    estart = al_wrap((off + 2))
                    eend = al_wrap((estart + ext_len))
                    if (eend > bn):
                        return None
                    else:
                        __nl = (lambda __nl, i: (None if (i >= eend) else (None if (al_wrap((i + 4)) > eend) else (
                            lambda etype:
                                (
                                    lambda elen:
                                        (
                                            lambda eoff:
                                                (None if (al_wrap((eoff + elen)) > eend) else ((
                                                    None
                                                    if (elen < 4)
                                                    else (
                                                        lambda klen:
                                                            (
                                                                None
                                                                if (al_wrap((al_wrap((eoff + 4)) + klen)) > al_wrap((eoff + elen)))
                                                                else al_sub(b, al_wrap((eoff + 4)), al_wrap((al_wrap((eoff + 4)) + klen)))
                                                            )
                                                    )(acr_tls__u16_be_at(b, al_wrap((eoff + 2))))
                                                ) if al_num_eq(etype, 51) else __nl(__nl, al_wrap((eoff + elen)))))
                                        )(al_wrap((i + 4)))
                                )(acr_tls__u16_be_at(b, al_wrap((i + 2))))
                        )(acr_tls__u16_be_at(b, i)))))
                        return __nl(__nl, estart)

# Parse ClientHello to extract X25519 public key (bounds-checked).
# local
def acr_tls__tls_parse_client_hello(ch: str):
    clen = al_len(ch)
    if ((clen < 4) or (not al_num_eq(al_at(ch, 0), 1))):
        return None
    else:
        blen = acr_tls__u24_be_at(ch, 1)
        if (al_wrap((4 + blen)) > clen):
            return None
        else:
            b = al_sub(ch, 4, al_wrap((4 + blen)))
            bn = al_len(b)
            if (bn < 38):
                return None
            else:
                sid_len = al_at(b, 34)
                off = al_wrap((35 + sid_len))
                if (al_wrap((off + 2)) > bn):
                    return None
                else:
                    cs_len = acr_tls__u16_be_at(b, off)
                    off_2 = al_wrap((al_wrap((off + 2)) + cs_len))
                    if (al_wrap((off_2 + 1)) > bn):
                        return None
                    else:
                        cm_len = al_at(b, off_2)
                        off_3 = al_wrap((al_wrap((off_2 + 1)) + cm_len))
                        if (al_wrap((off_3 + 2)) > bn):
                            return None
                        else:
                            ext_len = acr_tls__u16_be_at(b, off_3)
                            estart = al_wrap((off_3 + 2))
                            eend = al_wrap((estart + ext_len))
                            if (eend > bn):
                                return None
                            else:
                                __nl = (lambda __nl, i: (None if (i >= eend) else (None if (al_wrap((i + 4)) > eend) else (
                                    lambda etype:
                                        (
                                            lambda elen:
                                                (
                                                    lambda eoff:
                                                        (None if (al_wrap((eoff + elen)) > eend) else ((
                                                            lambda si:
                                                                (
                                                                    lambda __nl_2:
                                                                        __nl_2(__nl_2, si)
                                                                )((lambda __nl_2, j: (None if (j >= al_wrap((eoff + elen))) else (None if (al_wrap((j + 4)) > eend) else (
                                                                        lambda grp:
                                                                            (
                                                                                lambda klen:
                                                                                    (None if (al_wrap((al_wrap((j + 4)) + klen)) > eend) else (al_sub(b, al_wrap((j + 4)), al_wrap((al_wrap((j + 4)) + klen))) if al_num_eq(grp, 29) else __nl_2(__nl_2, al_wrap((al_wrap((j + 4)) + klen)))))
                                                                            )(acr_tls__u16_be_at(b, al_wrap((j + 2))))
                                                                    )(acr_tls__u16_be_at(b, j))))))
                                                        )(al_wrap((eoff + 2))) if al_num_eq(etype, 51) else __nl(__nl, al_wrap((eoff + elen)))))
                                                )(al_wrap((i + 4)))
                                        )(acr_tls__u16_be_at(b, al_wrap((i + 2))))
                                )(acr_tls__u16_be_at(b, i)))))
                                return __nl(__nl, estart)

# Extract session ID from ClientHello (bounds-checked).
# local
def acr_tls__tls_parse_ch_session_id(ch: str):
    if (al_len(ch) < 39):
        return ""
    else:
        b = al_sub(ch, 4, al_len(ch))
        sid_len = al_at(b, 34)
        if (al_num_eq(sid_len, 0) or (al_wrap((35 + sid_len)) > al_len(b))):
            return ""
        else:
            return al_sub(b, 35, al_wrap((35 + sid_len)))

# Build EncryptedExtensions (empty).
# local
def acr_tls__tls_build_ee():
    body = acr_tls__bytes_u16_be(0)
    return (bytes_byte(8) + acr_tls__bytes_u24_be(al_len(body)) + body)

# Build Certificate message.
# local
def acr_tls__tls_build_cert(cert_der: str):
    entry = (acr_tls__bytes_u24_be(al_len(cert_der)) + cert_der + acr_tls__bytes_u16_be(0))
    clist = (bytes_byte(0) + acr_tls__bytes_u24_be(al_len(entry)) + entry)
    return (bytes_byte(11) + acr_tls__bytes_u24_be(al_len(clist)) + clist)

# Build CertificateVerify message.
# local
def acr_tls__tls_build_cv(seed: str, th: str):
    ctx = (acr_tls__bytes_from_list((
        lambda __nl:
            __nl(__nl, 0, None)
    )((lambda __nl, i, acc: (reverse(acc) if (i >= 64) else __nl(__nl, al_wrap((i + 1)), cons(32, acc)))))) + "TLS 1.3, server CertificateVerify" + bytes_byte(0) + th)
    sig = acr_tls__ed25519_sign(seed, ctx)
    body = (bytes_byte(8) + bytes_byte(7) + acr_tls__bytes_u16_be(al_len(sig)) + sig)
    return (bytes_byte(15) + acr_tls__bytes_u24_be(al_len(body)) + body)

# Build Finished message.
# local
def acr_tls__tls_build_finished(base_key: str, th: str):
    verify = acr_tls__tls13_finished_verify(base_key, th)
    return (bytes_byte(20) + acr_tls__bytes_u24_be(al_len(verify)) + verify)

# Internal TLS 1.3 client connector with optional 32-byte pinned Ed25519 public key ("" disables pin).
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_connect_impl(host: str, port: int, pin_pub: str, timeout_ms: int):
    fd = acr_tcp_connect(host, port, timeout_ms)
    if (fd is None):
        return None
    else:
        priv = acr_tls__random_bytes(32)
        pub = acr_tls__x25519_base(priv)
        cr = acr_tls__random_bytes(32)
        ch = acr_tls__tls_build_client_hello(cr, pub)
        wr = acr_tls__tls_write_record(fd, 22, ch)
        rec = acr_tls__tls_read_record(fd, timeout_ms)
        if (rec is None):
            _ = acr_tcp_close(fd)
            return None
        else:
            sh = tail(rec)
            spub = acr_tls__tls_parse_server_hello(sh)
            if ((spub is None) or (not al_num_eq(al_len(spub), 32))):
                _ = acr_tcp_close(fd)
                return None
            else:
                shared = acr_tls__x25519_scalarmult(priv, spub)
                if al_truthy(acr_tls__bytes_ct_eq(shared, acr_tls__zero_bytes(32))):
                    _ = acr_tcp_close(fd)
                    return None
                else:
                    hh = sha256((ch + sh))
                    hk = acr_tls__tls13_derive_hs_secrets(shared, hh)
                    return acr_tls__tls_client_process_hs(fd, hk, ch, sh, pin_pub, timeout_ms)

# Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
# Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int):
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__tls_connect_impl(host, port, expected_pub, timeout_ms)

# Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
# Use acr-tls-connect-pinned when authenticating a specific server identity.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect(host: str, port: int, timeout_ms: int):
    return acr_tls__tls_connect_impl(host, port, "", timeout_ms)

# Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
# local
def acr_tls__der_read_tlv(buf: str, off: int, end: int):
    if (al_wrap((off + 2)) > end):
        return None
    else:
        tag = al_at(buf, off)
        l0 = al_at(buf, al_wrap((off + 1)))
        if (l0 < 128):
            vstart = al_wrap((off + 2))
            vend = al_wrap((al_wrap((off + 2)) + l0))
            if (vend > end):
                return None
            else:
                return [tag, vstart, vend, vend]
        elif al_num_eq(l0, 129):
            if (al_wrap((off + 3)) > end):
                return None
            else:
                vlen = al_at(buf, al_wrap((off + 2)))
                vstart = al_wrap((off + 3))
                vend = al_wrap((vstart + vlen))
                if (vend > end):
                    return None
                else:
                    return [tag, vstart, vend, vend]
        elif al_num_eq(l0, 130):
            if (al_wrap((off + 4)) > end):
                return None
            else:
                vlen = (al_wrap((al_at(buf, al_wrap((off + 2))) << 8)) | al_at(buf, al_wrap((off + 3))))
                vstart = al_wrap((off + 4))
                vend = al_wrap((vstart + vlen))
                if (vend > end):
                    return None
                else:
                    return [tag, vstart, vend, vend]
        else:
            return None

# Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
# local
def acr_tls__der_skip_n(buf: str, off: int, end: int, n: int) -> int:
    if (n <= 0):
        return off
    else:
        tlv = acr_tls__der_read_tlv(buf, off, end)
        if (tlv is None):
            return -1
        else:
            return acr_tls__der_skip_n(buf, nth(3, tlv), end, al_wrap((n - 1)))

# Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
# local
def acr_tls__tls_extract_cert_ed25519_pub(cert_der: str):
    n = al_len(cert_der)
    c_tlv = acr_tls__der_read_tlv(cert_der, 0, n)
    if ((c_tlv is None) or (not al_num_eq(nth(0, c_tlv), 48))):
        return None
    else:
        tbs = acr_tls__der_read_tlv(cert_der, nth(1, c_tlv), nth(2, c_tlv))
        if ((tbs is None) or (not al_num_eq(nth(0, tbs), 48))):
            return None
        else:
            tstart = nth(1, tbs)
            tend = nth(2, tbs)
            first = acr_tls__der_read_tlv(cert_der, tstart, tend)
            if (first is None):
                return None
            else:
                after_ver = (nth(3, first) if al_num_eq(nth(0, first), 160) else tstart)
                spki_off = acr_tls__der_skip_n(cert_der, after_ver, tend, 5)
                if (spki_off < 0):
                    return None
                else:
                    spki = acr_tls__der_read_tlv(cert_der, spki_off, tend)
                    if ((spki is None) or (not al_num_eq(nth(0, spki), 48))):
                        return None
                    else:
                        alg = acr_tls__der_read_tlv(cert_der, nth(1, spki), nth(2, spki))
                        bs = (None if (alg is None) else acr_tls__der_read_tlv(cert_der, nth(3, alg), nth(2, spki)))
                        if ((alg is None) or
                            (not al_num_eq(nth(0, alg), 48)) or
                            (bs is None) or
                            (not al_num_eq(nth(0, bs), 3))):
                            return None
                        else:
                            oid_tlv = acr_tls__der_read_tlv(cert_der, nth(1, alg), nth(2, alg))
                            bs_start = nth(1, bs)
                            bs_end = nth(2, bs)
                            if ((oid_tlv is None) or
                                (not al_num_eq(nth(0, oid_tlv), 6)) or
                                (not al_equal(al_sub(cert_der, nth(1, oid_tlv), nth(2, oid_tlv)), bytes_concat([bytes_byte(43), bytes_byte(101), bytes_byte(112)]))) or
                                (not al_num_eq(al_wrap((bs_end - bs_start)), 33)) or
                                (not al_num_eq(al_at(cert_der, bs_start), 0))):
                                return None
                            else:
                                return al_sub(cert_der, al_wrap((bs_start + 1)), bs_end)

# Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
def acr_tls__acr_tls_cert_pubkey(cert_der: str):
    return acr_tls__tls_extract_cert_ed25519_pub(cert_der)

# Extract leaf certificate DER bytes from a TLS Certificate handshake message.
# local
def acr_tls__tls_extract_leaf_cert(msg: str):
    n = al_len(msg)
    if (n < 11):
        return None
    else:
        cert_len = acr_tls__u24_be_at(msg, 8)
        if (al_wrap((11 + cert_len)) > n):
            return None
        else:
            return al_sub(msg, 11, al_wrap((11 + cert_len)))

# Build CertificateVerify context bytes for signature verification.
# local
def acr_tls__tls_cv_context(th_hash: str):
    return (acr_tls__bytes_from_list((
        lambda __nl:
            __nl(__nl, 0, None)
    )((lambda __nl, i, acc: (reverse(acc) if (i >= 64) else __nl(__nl, al_wrap((i + 1)), cons(32, acc)))))) + "TLS 1.3, server CertificateVerify" + bytes_byte(0) + th_hash)

# Parse and verify CertificateVerify message; returns t if valid, nil otherwise.
# local
def acr_tls__tls_verify_cv(msg: str, cert_pub: str, transcript: str):
    if (al_len(msg) < 8):
        return None
    else:
        scheme_hi = al_at(msg, 4)
        scheme_lo = al_at(msg, 5)
        sig_len = acr_tls__u16_be_at(msg, 6)
        if ((not al_num_eq(scheme_hi, 8)) or (not al_num_eq(scheme_lo, 7))):
            return None
        elif (not al_num_eq(sig_len, 64)):
            return None
        elif (al_len(msg) < al_wrap((8 + sig_len))):
            return None
        else:
            sig = al_sub(msg, 8, al_wrap((8 + sig_len)))
            ctx = acr_tls__tls_cv_context(sha256(transcript))
            return acr_tls__ed25519_verify(cert_pub, ctx, sig)

# Parse handshake messages, authenticating Certificate (plus optional pubkey pin), CertificateVerify, and Finished.
# Returns (list 'done full-tr) | (list 'more tr remaining seen-cert seen-cv cert-pub) | 'err.
# local
def acr_tls__tls_client_consume_hs(buf: str, off: int, tr: str, s_hs: str, pin_pub: str, seen_cert: bool, seen_cv: bool, cert_pub: str):
    n = al_len(buf)
    if (off >= n):
        return [sym("more"), tr, "", seen_cert, seen_cv, cert_pub]
    elif (al_wrap((off + 4)) > n):
        return [sym("more"), tr, al_sub(buf, off, n), seen_cert, seen_cv, cert_pub]
    else:
        ht = al_at(buf, off)
        mlen = al_wrap((al_wrap((al_at(buf, al_wrap((off + 1))) << 16)) + al_wrap((al_wrap((al_at(buf, al_wrap((off + 2))) << 8)) + al_at(buf, al_wrap((off + 3)))))))
        end = al_wrap((al_wrap((off + 4)) + mlen))
        if (end > n):
            return [sym("more"), tr, al_sub(buf, off, n), seen_cert, seen_cv, cert_pub]
        else:
            msg = al_sub(buf, off, end)
            if al_num_eq(ht, 11):
                leaf = acr_tls__tls_extract_leaf_cert(msg)
                pub = (None if (leaf is None) else acr_tls__tls_extract_cert_ed25519_pub(leaf))
                if ((pub is None) or
                    ((al_len(pin_pub) > 0) and (not al_truthy(acr_tls__bytes_ct_eq(pub, pin_pub))))):
                    return sym("err")
                else:
                    return acr_tls__tls_client_consume_hs(buf, end, (tr + msg), s_hs, pin_pub, True, seen_cv, pub)
            elif al_num_eq(ht, 15):
                if (not al_truthy(seen_cert)):
                    return sym("err")
                elif (not al_truthy(acr_tls__tls_verify_cv(msg, cert_pub, tr))):
                    return sym("err")
                else:
                    return acr_tls__tls_client_consume_hs(buf, end, (tr + msg), s_hs, pin_pub, seen_cert, True, cert_pub)
            elif al_num_eq(ht, 20):
                if ((not al_truthy(seen_cert)) or (not al_truthy(seen_cv))):
                    return sym("err")
                else:
                    expected = acr_tls__tls13_finished_verify(s_hs, sha256(tr))
                    got = al_sub(msg, 4, al_len(msg))
                    if al_truthy(acr_tls__bytes_ct_eq(got, expected)):
                        return [sym("done"), (tr + msg)]
                    else:
                        return sym("err")
            else:
                return acr_tls__tls_client_consume_hs(buf, end, (tr + msg), s_hs, pin_pub, seen_cert, seen_cv, cert_pub)

# Tail-recursive client handshake record reader with server authentication state.
# local
# !caps: !io
def acr_tls__tls_client_hs_loop(fd: int, hk: dict[Any, Any], sk: str, siv: str, s_hs: str, pin_pub: str, seq: int, tr: str, hs_buf: str, timeout_ms: int, seen_cert: bool, seen_cv: bool, cert_pub: str):
    rec = acr_tls__tls_read_record(fd, timeout_ms)
    if (rec is None):
        _ = acr_tcp_close(fd)
        return None
    else:
        ct = head(rec)
        body = tail(rec)
        if al_num_eq(ct, 20):
            return acr_tls__tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, seq, tr, hs_buf, timeout_ms, seen_cert, seen_cv, cert_pub)
        elif al_num_eq(ct, 23):
            dec = acr_tls__tls_decrypt_record(body, sk, siv, seq)
            if (dec is None):
                _ = acr_tcp_close(fd)
                return None
            else:
                ict = head(dec)
                ibody = tail(dec)
                if (not al_num_eq(ict, 22)):
                    return acr_tls__tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, al_wrap((seq + 1)), tr, hs_buf, timeout_ms, seen_cert, seen_cv, cert_pub)
                else:
                    combined = (hs_buf + ibody)
                    st = acr_tls__tls_client_consume_hs(combined, 0, tr, s_hs, pin_pub, seen_cert, seen_cv, cert_pub)
                    if al_eq(st, sym("err")):
                        _ = acr_tcp_close(fd)
                        return None
                    elif al_eq(head(st), sym("done")):
                        return acr_tls__tls_client_send_finished(fd, hk, nth(1, st), timeout_ms)
                    else:
                        return acr_tls__tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, al_wrap((seq + 1)), nth(1, st), nth(2, st), timeout_ms, nth(3, st), nth(4, st), nth(5, st))
        else:
            _ = acr_tcp_close(fd)
            return None

# Process server handshake (EncryptedExtensions, Certificate, CertVerify, Finished).
# local
# !caps: !io
def acr_tls__tls_client_process_hs(fd: int, hk: dict[Any, Any], ch: str, sh: str, pin_pub: str, timeout_ms: int):
    sk = hk.get(sym("s-key"))
    siv = hk.get(sym("s-iv"))
    s_hs = hk.get(sym("s-hs"))
    return acr_tls__tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, 0, (ch + sh), "", timeout_ms, None, None, "")

# Send client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
# local
# !caps: !io
def acr_tls__tls_client_send_finished(fd: int, hk: dict[Any, Any], transcript: str, timeout_ms: int):
    c_hs = hk.get(sym("c-hs"))
    c_key = hk.get(sym("c-key"))
    c_iv = hk.get(sym("c-iv"))
    hs_secret = hk.get(sym("hs-secret"))
    wr1 = acr_tls__tls_write_record(fd, 20, bytes_byte(1))
    fh = sha256(transcript)
    c_fin = acr_tls__tls_build_finished(c_hs, fh)
    wr2 = acr_tls__tls_write_enc(fd, c_key, c_iv, 0, 22, c_fin)
    ak = acr_tls__tls13_derive_app_secrets(hs_secret, fh)
    return {
        sym("fd"): fd,
        sym("c-key"): ak.get(sym("c-key")),
        sym("c-iv"): ak.get(sym("c-iv")),
        sym("s-key"): ak.get(sym("s-key")),
        sym("s-iv"): ak.get(sym("s-iv")),
        sym("c-seq"): 0,
        sym("s-seq"): 0,
        sym("role"): sym("client")
    }

# Accept TLS 1.3 connection as server. Returns conn map or nil.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept(lfd: int, cert_der: str, priv_seed: str, timeout_ms: int):
    fd = acr_tcp_accept(lfd, timeout_ms)
    if (fd is None):
        return None
    else:
        return acr_tls__tls_server_hs(fd, cert_der, priv_seed, timeout_ms)

# Perform server-side TLS 1.3 handshake on accepted fd.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hs(fd: int, cert_der: str, priv_seed: str, timeout_ms: int):
    rec = acr_tls__tls_read_record(fd, timeout_ms)
    if (rec is None):
        _ = acr_tcp_close(fd)
        return None
    else:
        ch = tail(rec)
        cpub = acr_tls__tls_parse_client_hello(ch)
        if ((cpub is None) or (not al_num_eq(al_len(cpub), 32))):
            _ = acr_tcp_close(fd)
            return None
        else:
            sid = acr_tls__tls_parse_ch_session_id(ch)
            priv = acr_tls__random_bytes(32)
            pub = acr_tls__x25519_base(priv)
            sr = acr_tls__random_bytes(32)
            sh = acr_tls__tls_build_server_hello(sr, pub, sid)
            wr1 = acr_tls__tls_write_record(fd, 22, sh)
            wr2 = acr_tls__tls_write_record(fd, 20, bytes_byte(1))
            shared = acr_tls__x25519_scalarmult(priv, cpub)
            if al_truthy(acr_tls__bytes_ct_eq(shared, acr_tls__zero_bytes(32))):
                _ = acr_tcp_close(fd)
                return None
            else:
                hh = sha256((ch + sh))
                hk = acr_tls__tls13_derive_hs_secrets(shared, hh)
                sk = hk.get(sym("s-key"))
                siv = hk.get(sym("s-iv"))
                s_hs = hk.get(sym("s-hs"))
                c_hs = hk.get(sym("c-hs"))
                ck = hk.get(sym("c-key"))
                civ = hk.get(sym("c-iv"))
                hs_secret = hk.get(sym("hs-secret"))
                tr = (ch + sh)
                ee = acr_tls__tls_build_ee()
                wr3 = acr_tls__tls_write_enc(fd, sk, siv, 0, 22, ee)
                tr_2 = (tr + ee)
                cert_msg = acr_tls__tls_build_cert(cert_der)
                wr4 = acr_tls__tls_write_enc(fd, sk, siv, 1, 22, cert_msg)
                tr_3 = (tr_2 + cert_msg)
                cv = acr_tls__tls_build_cv(priv_seed, sha256(tr_3))
                wr5 = acr_tls__tls_write_enc(fd, sk, siv, 2, 22, cv)
                tr_4 = (tr_3 + cv)
                fh = sha256(tr_4)
                s_fin = acr_tls__tls_build_finished(s_hs, fh)
                wr6 = acr_tls__tls_write_enc(fd, sk, siv, 3, 22, s_fin)
                tr_5 = (tr_4 + s_fin)
                return acr_tls__tls_server_read_fin(fd, ck, civ, c_hs, hs_secret, tr_5, timeout_ms)

# Tail-recursive helper reading client Finished record.
# local
# !caps: !io
def acr_tls__tls_server_read_fin_loop(fd: int, ck: str, civ: str, c_hs: str, hs_secret: str, tr: str, timeout_ms: int, seq: int):
    rec = acr_tls__tls_read_record(fd, timeout_ms)
    if (rec is None):
        _ = acr_tcp_close(fd)
        return None
    else:
        ct = head(rec)
        body = tail(rec)
        if al_num_eq(ct, 20):
            return acr_tls__tls_server_read_fin_loop(fd, ck, civ, c_hs, hs_secret, tr, timeout_ms, seq)
        elif al_num_eq(ct, 23):
            dec = acr_tls__tls_decrypt_record(body, ck, civ, seq)
            if (dec is None):
                _ = acr_tcp_close(fd)
                return None
            else:
                ict = head(dec)
                ibody = tail(dec)
                if (al_num_eq(ict, 22) and al_num_eq(al_at(ibody, 0), 20)):
                    fh = sha256(tr)
                    expected = acr_tls__tls13_finished_verify(c_hs, fh)
                    got = al_sub(ibody, 4, al_len(ibody))
                    if al_truthy(acr_tls__bytes_ct_eq(got, expected)):
                        ak = acr_tls__tls13_derive_app_secrets(hs_secret, fh)
                        return {
                            sym("fd"): fd,
                            sym("c-key"): ak.get(sym("c-key")),
                            sym("c-iv"): ak.get(sym("c-iv")),
                            sym("s-key"): ak.get(sym("s-key")),
                            sym("s-iv"): ak.get(sym("s-iv")),
                            sym("c-seq"): 0,
                            sym("s-seq"): 0,
                            sym("role"): sym("server")
                        }
                    else:
                        _ = acr_tcp_close(fd)
                        return None
                else:
                    return acr_tls__tls_server_read_fin_loop(fd, ck, civ, c_hs, hs_secret, tr, timeout_ms, al_wrap((seq + 1)))
        else:
            _ = acr_tcp_close(fd)
            return None

# Read client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
# local
# !caps: !io
def acr_tls__tls_server_read_fin(fd: int, ck: str, civ: str, c_hs: str, hs_secret: str, tr: str, timeout_ms: int):
    return acr_tls__tls_server_read_fin_loop(fd, ck, civ, c_hs, hs_secret, tr, timeout_ms, 0)

# Tail-recursive chunked TLS record writer (seq capped at 2^50; closes fd on error to prevent AEAD nonce reuse).
# local
# !caps: !io
def acr_tls__tls_write_loop(fd: int, role: str, key: str, iv: str, data: str, off: int, s: int, conn: dict[Any, Any]):
    if (off >= al_len(data)):
        if al_eq(role, sym("client")):
            return map_put(conn, sym("c-seq"), s)
        else:
            return map_put(conn, sym("s-seq"), s)
    elif (s >= 1125899906842624):
        acr_tcp_close(fd)
        return None
    else:
        rem = al_wrap((al_len(data) - off))
        chunk_len = (16384 if (rem > 16384) else rem)
        chunk = al_sub(data, off, al_wrap((off + chunk_len)))
        wr = acr_tls__tls_write_enc(fd, key, iv, s, 23, chunk)
        if (wr is None):
            acr_tcp_close(fd)
            return None
        else:
            return acr_tls__tls_write_loop(fd, role, key, iv, data, al_wrap((off + chunk_len)), al_wrap((s + 1)), conn)

# Write application data over TLS.
# !caps: !io
def acr_tls__acr_tls_write(conn: dict[Any, Any], data: str):
    role = conn.get(sym("role"))
    key = (conn.get(sym("c-key")) if al_eq(role, sym("client")) else conn.get(sym("s-key")))
    iv = (conn.get(sym("c-iv")) if al_eq(role, sym("client")) else conn.get(sym("s-iv")))
    seq = (conn.get(sym("c-seq")) if al_eq(role, sym("client")) else conn.get(sym("s-seq")))
    fd = conn.get(sym("fd"))
    return acr_tls__tls_write_loop(fd, role, key, iv, data, 0, seq, conn)

# Tail-recursive TLS application record reader.
# local
# !caps: !io
def acr_tls__tls_read_loop(fd: int, role: str, key: str, iv: str, conn: dict[Any, Any], timeout_ms: int, s: int):
    rec = acr_tls__tls_read_record(fd, timeout_ms)
    if (rec is None):
        return None
    else:
        ct = head(rec)
        body = tail(rec)
        if al_num_eq(ct, 20):
            return acr_tls__tls_read_loop(fd, role, key, iv, conn, timeout_ms, s)
        elif al_num_eq(ct, 23):
            dec = acr_tls__tls_decrypt_record(body, key, iv, s)
            if (dec is None):
                return None
            else:
                ict = head(dec)
                ibody = tail(dec)
                if al_num_eq(ict, 23):
                    c = (
                        map_put(conn, sym("s-seq"), al_wrap((s + 1)))
                        if al_eq(role, sym("client"))
                        else map_put(conn, sym("c-seq"), al_wrap((s + 1)))
                    )
                    return cons(c, ibody)
                elif al_num_eq(ict, 22):
                    return acr_tls__tls_read_loop(fd, role, key, iv, conn, timeout_ms, al_wrap((s + 1)))
                elif al_num_eq(ict, 21):
                    if ((al_len(ibody) >= 2) and al_num_eq(al_at(ibody, 1), 0)):
                        c = (
                            map_put(conn, sym("s-seq"), al_wrap((s + 1)))
                            if al_eq(role, sym("client"))
                            else map_put(conn, sym("c-seq"), al_wrap((s + 1)))
                        )
                        return cons(c, sym("eof"))
                    else:
                        return None
                else:
                    return acr_tls__tls_read_loop(fd, role, key, iv, conn, timeout_ms, al_wrap((s + 1)))
        else:
            return None

# Read application data from TLS. Returns (cons updated-conn str), (cons updated-conn 'eof) on
# authenticated close_notify, or nil on transport/timeout/AEAD error.
# !caps: !io
def acr_tls__acr_tls_read(conn: dict[Any, Any], timeout_ms: int):
    role = conn.get(sym("role"))
    key = (conn.get(sym("s-key")) if al_eq(role, sym("client")) else conn.get(sym("c-key")))
    iv = (conn.get(sym("s-iv")) if al_eq(role, sym("client")) else conn.get(sym("c-iv")))
    seq = (conn.get(sym("s-seq")) if al_eq(role, sym("client")) else conn.get(sym("c-seq")))
    fd = conn.get(sym("fd"))
    return acr_tls__tls_read_loop(fd, role, key, iv, conn, timeout_ms, seq)

# Close TLS connection with close_notify.
# !caps: !io
def acr_tls__acr_tls_close(conn: dict[Any, Any]):
    fd = conn.get(sym("fd"))
    role = conn.get(sym("role"))
    key = (conn.get(sym("c-key")) if al_eq(role, sym("client")) else conn.get(sym("s-key")))
    iv = (conn.get(sym("c-iv")) if al_eq(role, sym("client")) else conn.get(sym("s-iv")))
    seq = (conn.get(sym("c-seq")) if al_eq(role, sym("client")) else conn.get(sym("s-seq")))
    acr_tls__tls_write_enc(fd, key, iv, seq, 21, (bytes_byte(1) + bytes_byte(0)))
    return acr_tcp_close(fd)

# Tail-recursive HTTPS accept loop.
# local
# !caps: (!io !fs-ro !actors !dyn)
def acr_tls__acr_https_accept_loop(lfd: int, cert_der: str, priv_seed: str, handler):
    fd = acr_tcp_accept(lfd, 60000)
    if (not (fd is None)):
        spawn((lambda : acr_tls__acr_https_handle_conn(fd, cert_der, priv_seed, handler)), None)
        return acr_tls__acr_https_accept_loop(lfd, cert_der, priv_seed, handler)
    else:
        return None

# Start HTTPS server. Returns handle map.
# !caps: (!io !fs-ro !actors !dyn)
def acr_tls__acr_https_start(port: int, handler, cert_der: str, priv_seed: str):
    lr = acr_tcp_listen(port)
    lfd = head(lr)
    actual_port = tail(lr)
    parent = self()
    srv_pid = spawn(
        (lambda : (send(parent, [sym("ready"), actual_port]), acr_tls__acr_https_accept_loop(lfd, cert_der, priv_seed, handler))[-1]),
        None
    )
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("acr-https-start timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p] if _xa_m0 == sym("ready"):
                return {sym("lfd"): lfd, sym("port"): p, sym("pid"): srv_pid}

# Get HTTPS server port.
def acr_tls__acr_https_port(handle: dict[Any, Any]) -> int:
    return handle.get(sym("port"))

# Stop HTTPS server.
# !caps: (!io !actors)
def acr_tls__acr_https_stop(handle: dict[Any, Any]):
    acr_tcp_close(handle.get(sym("lfd")))
    return True

# Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch.
# local
# !caps: !io
def acr_tls__acr_https_read_req_loop(conn: dict[Any, Any], timeout_ms: int, acc: str, max_len: int):
    if (al_len(acc) >= max_len):
        return None
    else:
        bs = acr_tls__find_http_body_start(acc, 0)
        if (bs >= 0):
            cl = acr_tls__parse_http_content_length(acc, 0, bs, -2)
            if al_num_eq(cl, -1):
                return None
            elif al_num_eq(cl, -2):
                return cons(conn, acc)
            elif (al_wrap((al_len(acc) - bs)) >= cl):
                return cons(conn, al_sub(acc, 0, al_wrap((bs + cl))))
            else:
                rd = acr_tls__acr_tls_read(conn, timeout_ms)
                if ((rd is None) or al_eq(tail(rd), sym("eof"))):
                    return None
                else:
                    return acr_tls__acr_https_read_req_loop(head(rd), timeout_ms, (acc + tail(rd)), max_len)
        else:
            rd = acr_tls__acr_tls_read(conn, timeout_ms)
            if ((rd is None) or al_eq(tail(rd), sym("eof"))):
                return None
            else:
                return acr_tls__acr_https_read_req_loop(head(rd), timeout_ms, (acc + tail(rd)), max_len)

# Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces).
# local
# !caps: (!io !fs-ro !actors !dyn)
def acr_tls__acr_https_handle_conn(fd: int, cert_der: str, priv_seed: str, handler):
    conn = acr_tls__tls_server_hs(fd, cert_der, priv_seed, 10000)
    if (conn is None):
        return acr_tcp_close(fd)
    else:
        rd = acr_tls__acr_https_read_req_loop(conn, 10000, "", 4194304)
        if (rd is None):
            return acr_tcp_close(conn.get(sym("fd")))
        else:
            conn2 = head(rd)
            resp_wire = acr_tls__build_http_resp(handler(acr_tls__parse_http_req(tail(rd))))
            conn3 = acr_tls__acr_tls_write(conn2, resp_wire)
            if (conn3 is None):
                return None
            else:
                return acr_tls__acr_tls_close(conn3)

# Parse simple HTTP request.
# local
def acr_tls__parse_http_req(data: str):
    nl = (
        lambda __nl:
            __nl(__nl, 0)
    )((lambda __nl, i: (al_len(data) if (i >= al_len(data)) else (i if (al_num_eq(al_at(data, i), 13) and
            (al_wrap((i + 1)) < al_len(data)) and
            al_num_eq(al_at(data, al_wrap((i + 1))), 10)) else __nl(__nl, al_wrap((i + 1)))))))
    rl = al_sub(data, 0, nl)
    sp1 = (
        lambda __nl:
            __nl(__nl, 0)
    )((lambda __nl, i: (0 if (i >= al_len(rl)) else (i if al_num_eq(al_at(rl, i), 32) else __nl(__nl, al_wrap((i + 1)))))))
    method = al_sub(rl, 0, sp1)
    rest = al_sub(rl, al_wrap((sp1 + 1)), al_len(rl))
    sp2 = (
        lambda __nl:
            __nl(__nl, 0)
    )((lambda __nl, i: (al_len(rest) if (i >= al_len(rest)) else (i if al_num_eq(al_at(rest, i), 32) else __nl(__nl, al_wrap((i + 1)))))))
    fpath = al_sub(rest, 0, sp2)
    qpos = (
        lambda __nl:
            __nl(__nl, 0)
    )((lambda __nl, i: (al_len(fpath) if (i >= al_len(fpath)) else (i if al_num_eq(al_at(fpath, i), 63) else __nl(__nl, al_wrap((i + 1)))))))
    path = al_sub(fpath, 0, qpos)
    query = (al_sub(fpath, al_wrap((qpos + 1)), al_len(fpath)) if (qpos < al_len(fpath)) else "")
    bstart = (
        lambda __nl:
            __nl(__nl, 0)
    )((lambda __nl, i: (al_len(data) if (al_wrap((i + 3)) >= al_len(data)) else (al_wrap((i + 4)) if (al_num_eq(al_at(data, i), 13) and
            al_num_eq(al_at(data, al_wrap((i + 1))), 10) and
            al_num_eq(al_at(data, al_wrap((i + 2))), 13) and
            al_num_eq(al_at(data, al_wrap((i + 3))), 10)) else __nl(__nl, al_wrap((i + 1)))))))
    body = (al_sub(data, bstart, al_len(data)) if (bstart < al_len(data)) else "")
    return {
        sym(":method"): method,
        sym(":path"): path,
        sym(":query"): query,
        sym(":body"): body,
        sym(":headers"): {}
    }

# Build simple HTTP response.
# local
def acr_tls__build_http_resp(resp: dict[Any, Any]):
    status = (resp.get(sym(":status")) if (sym(":status") in resp) else 200)
    body = (resp.get(sym(":body")) if (sym(":body") in resp) else "")
    ct = (resp.get(sym(":content-type")) if (sym(":content-type") in resp) else "text/plain")
    return ("HTTP/1.1 " + acr_tls__number_to_string(status) + " OK\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + acr_tls__number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)

# Make HTTPS GET request (unpinned).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get(host: str, port: int, path: str):
    return acr_tls__acr_https_request(host, port, "GET", path, "", 10000)

# Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get_pinned(host: str, port: int, path: str, expected_pub: str):
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)

# Find the byte offset right after "\r\n\r\n" in an HTTP response (or -1 if incomplete).
# local
def acr_tls__find_http_body_start(resp: str, i: int) -> int:
    if (al_wrap((i + 3)) >= al_len(resp)):
        return -1
    elif (al_num_eq(al_at(resp, i), 13) and
        al_num_eq(al_at(resp, al_wrap((i + 1))), 10) and
        al_num_eq(al_at(resp, al_wrap((i + 2))), 13) and
        al_num_eq(al_at(resp, al_wrap((i + 3))), 10)):
        return al_wrap((i + 4))
    else:
        return acr_tls__find_http_body_start(resp, al_wrap((i + 1)))

# Parse decimal digits starting at s[i..end) after optional spaces/tabs, returning -1 on invalid.
# local
def acr_tls__parse_cl_digits(s: str, i: int, end: int, acc: int, nd: int) -> int:
    if (i >= end):
        if (nd > 0):
            return acc
        else:
            return -1
    else:
        c = al_at(s, i)
        if (al_num_eq(nd, 0) and (al_num_eq(c, 32) or al_num_eq(c, 9))):
            return acr_tls__parse_cl_digits(s, al_wrap((i + 1)), end, acc, 0)
        elif ((c >= 48) and (c <= 57)):
            return acr_tls__parse_cl_digits(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))), al_wrap((nd + 1)))
        elif (al_num_eq(c, 13) or al_num_eq(c, 10) or al_num_eq(c, 32) or al_num_eq(c, 9)):
            if (nd > 0):
                return acc
            else:
                return -1
        else:
            return -1

# Case-insensitive prefix check for "content-length:" at s[i..end).
# local
def acr_tls__is_cl_header_at(s: str, i: int, end: int, pat: str, j: int) -> bool:
    if (j >= al_len(pat)):
        return True
    elif (al_wrap((i + j)) >= end):
        return None
    else:
        c = al_at(s, al_wrap((i + j)))
        lc = (al_wrap((c + 32)) if ((c >= 65) and (c <= 90)) else c)
        if al_num_eq(lc, al_at(pat, j)):
            return acr_tls__is_cl_header_at(s, i, end, pat, al_wrap((j + 1)))
        else:
            return None

# Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
# Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
# local
def acr_tls__parse_http_content_length(hdrs: str, i: int, end: int, found: int) -> int:
    if (i >= end):
        return found
    else:
        nl0 = bytes_find_byte(hdrs, i, 10)
        next_i = (end if ((nl0 < 0) or (nl0 >= end)) else al_wrap((nl0 + 1)))
        if al_truthy(acr_tls__is_cl_header_at(hdrs, i, end, "transfer-encoding:", 0)):
            return -1
        elif al_truthy(acr_tls__is_cl_header_at(hdrs, i, end, "content-length:", 0)):
            if (not al_num_eq(found, -2)):
                return -1
            else:
                v = acr_tls__parse_cl_digits(hdrs, al_wrap((i + 15)), end, 0, 0)
                if (v < 0):
                    return -1
                else:
                    return acr_tls__parse_http_content_length(hdrs, next_i, end, v)
        else:
            return acr_tls__parse_http_content_length(hdrs, next_i, end, found)

# Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads.
# local
# !caps: !io
def acr_tls__acr_https_read_loop(conn: dict[Any, Any], timeout_ms: int, acc: str, max_len: int):
    if (al_len(acc) >= max_len):
        return None
    else:
        rd = acr_tls__acr_tls_read(conn, timeout_ms)
        if (rd is None):
            return None
        elif al_eq(tail(rd), sym("eof")):
            return cons(head(rd), acc)
        else:
            conn2 = head(rd)
            data = tail(rd)
            acc2 = (acc + data)
            bs = acr_tls__find_http_body_start(acc2, 0)
            if (bs >= 0):
                cl = acr_tls__parse_http_content_length(acc2, 0, bs, -2)
                if al_num_eq(cl, -1):
                    return None
                elif ((cl >= 0) and (al_wrap((al_len(acc2) - bs)) >= cl)):
                    return cons(conn2, acc2)
                else:
                    return acr_tls__acr_https_read_loop(conn2, timeout_ms, acc2, max_len)
            else:
                return acr_tls__acr_https_read_loop(conn2, timeout_ms, acc2, max_len)

# Internal HTTPS request implementation with optional Ed25519 pubkey pinning.
# local
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_impl(host: str, port: int, method: str, path: str, body: str, pin_pub: str, timeout_ms: int):
    conn = (
        acr_tls__acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
        if (al_len(pin_pub) > 0)
        else acr_tls__acr_tls_connect(host, port, timeout_ms)
    )
    if (conn is None):
        return None
    else:
        req = (method + " " + path + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + acr_tls__number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)
        conn2 = acr_tls__acr_tls_write(conn, req)
        if (conn2 is None):
            return None
        else:
            rd_result = acr_tls__acr_https_read_loop(conn2, timeout_ms, "", 4194304)
            if (rd_result is None):
                _ = acr_tcp_close(conn2.get(sym("fd")))
                return None
            else:
                conn3 = head(rd_result)
                resp = tail(rd_result)
                acr_tls__acr_tls_close(conn3)
                bs = acr_tls__find_http_body_start(resp, 0)
                if (bs < 0):
                    return None
                else:
                    cl = acr_tls__parse_http_content_length(resp, 0, bs, -2)
                    got_body = al_sub(resp, bs, al_len(resp))
                    if al_num_eq(cl, -1):
                        return None
                    elif ((cl >= 0) and (not al_num_eq(al_len(got_body), cl))):
                        return None
                    else:
                        return got_body

# Make HTTPS request (unpinned). Returns verified response body or nil.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request(host: str, port: int, method: str, path: str, body: str, timeout_ms: int):
    return acr_tls__acr_https_request_impl(host, port, method, path, body, "", timeout_ms)

# Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_pinned(host: str, port: int, method: str, path: str, body: str, expected_pub: str, timeout_ms: int):
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)

