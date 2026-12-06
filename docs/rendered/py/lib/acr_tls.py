# [Alien pure view (python) | 166 fns, 3 structs | 54 effectful]
# effects: spawn=3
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls

# export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

import acr_net

import acr_tls_crypto

import acr_tls_asn1

import acr_tls_msg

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

# Emit n carry passes over the ten radix-2^25.5 limbs v0..v9 (26 bits for even limbs, 25 for odd; the carry out
# of v9 folds into v0 as 2^255 = 19 mod p), then one more v0 -> v1 carry, and pack the limbs into a Field vector.
# macro
def acr_tls__fp_reduce_passes(n):
    limb = (lambda i: string_to_symbol(("v" + str(i))))
    width = (lambda i: (26 if al_num_eq((i % 2), 0) else 25))
    mask = (lambda i: (67108863 if al_num_eq((i % 2), 0) else 33554431))
    add_pass = (lambda self, i, acc: (
        cons([sym("v0"), [sym("fx+"), sym("v0"), [sym("fx*"), sym("c"), 19]]], acc)
        if (i >= 10)
        else (
            lambda v:
                (
                    lambda acc1:
                        (
                            lambda acc2:
                                (lambda acc3: self(self, (i + 1), acc3))(cons([v, [sym("fxand"), v, mask(i)]], acc2))
                        )(cons([sym("c"), [sym("fxshr"), v, width(i)]], acc1))
                )((acc if al_num_eq(i, 0) else cons([v, [sym("fx+"), v, sym("c")]], acc)))
        )(limb(i))
    ))
    passes = (lambda self, p, acc: (acc if (p >= n) else self(self, (p + 1), add_pass(add_pass, 0, acc))))
    tail_2 = [
        [sym("v0"), [sym("fxand"), sym("v0"), 67108863]],
        [sym("v1"), [sym("fx+"), sym("v1"), [sym("fxshr"), sym("v0"), 26]]]
    ]
    limbs = (lambda self, i, acc: (acc if (i < 0) else self(self, (i - 1), cons(limb(i), acc))))
    bnds = reverse(
        cons(
            [
                [sym("r"), [sym("!i64-vec"), 10]],
                [sym("i64-vec-from-list"), cons(sym("list"), limbs(limbs, 9, None))]
            ],
            append(tail_2, passes(passes, 0, None))
        )
    )
    return [sym("let*"), bnds, sym("r")]

# Emit a 10-limb fp-reduce call applying binary op to corresponding limbs of a and b.
# macro
def acr_tls__fp_binop_reduce(op, a, b):
    go = (lambda self, i, acc: (
        cons(sym("fp-reduce"), acc)
        if (i < 0)
        else self(self, (i - 1), cons([op, [sym("i64-vec-ref"), a, i], [sym("i64-vec-ref"), b, i]], acc))
    ))
    return go(go, 9, None)

# Emit a 10-limb fp-reduce call of a - b + 4p, whose limbs (each at least the matching limb of a reduced b)
# keep every intermediate limb nonnegative.
# macro
def acr_tls__fp_sub_reduce(a, b):
    go = (lambda self, i, acc: (
        cons(sym("fp-reduce"), acc)
        if (i < 0)
        else self(self, (i - 1), cons(
            [
                sym("fx+"),
                [sym("fx-"), [sym("i64-vec-ref"), a, i], [sym("i64-vec-ref"), b, i]],
                (268435380 if al_num_eq(i, 0) else (268435452 if al_num_eq((i % 2), 0) else 134217724))
            ],
            acc
        ))
    ))
    return go(go, 9, None)

# Emit a 10-limb fp-reduce call scaling each limb of a by constant or scalar k.
# macro
def acr_tls__fp_scale_reduce(a, k):
    go = (lambda self, i, acc: (
        cons(sym("fp-reduce"), acc)
        if (i < 0)
        else self(self, (i - 1), cons([sym("fx*"), k, [sym("i64-vec-ref"), a, i]], acc))
    ))
    return go(go, 9, None)

# Emit a 10-limb masked selection packed into a Field vector.
# macro
def acr_tls__fp_select_limbs(a, b, mask):
    go = (lambda self, i, acc: (
        [sym("i64-vec-from-list"), cons(sym("list"), acc)]
        if (i < 0)
        else self(self, (i - 1), cons([sym("fp-select-limb"), a, b, mask, i], acc))
    ))
    return go(go, 9, None)

# Emit the unrolled radix-2^25.5 product. Coefficient k sums a[i]*b[j] over i+j = k plus 19*a[i]*b[j] over
# i+j = k+10, doubling a[i] when i and j are both odd (two odd limb weights overshoot their sum by one bit);
# 19*b[j] and 2*a[i] are computed once.
# macro
def acr_tls__fp_mul_body(a, b):
    lsym = (lambda pfx, i: string_to_symbol((pfx + str(i))))
    sum_fold = (lambda self, acc, xs: (acc if (xs is None) else self(self, [sym("fx+"), acc, head(xs)], tail(xs))))
    sum_list = (lambda xs: sum_fold(sum_fold, head(xs), tail(xs)))
    term = (lambda i, j: [
        sym("fx*"),
        (lsym("a2_", i) if (al_num_eq((i % 2), 1) and al_num_eq((j % 2), 1)) else lsym("a", i)),
        (lsym("b19_", j) if ((i + j) >= 10) else lsym("b", j))
    ])
    terms = (lambda self, k, i, acc: (reverse(acc) if (i > 9) else self(self, k, (i + 1), cons(term(i, (((k - i) + 10) % 10)), acc))))
    coeffs = (lambda self, k, acc: (acc if (k < 0) else self(self, (k - 1), cons(sum_list(terms(terms, k, 0, None)), acc))))
    loads = (lambda self, i, acc: (
        acc
        if (i < 0)
        else self(self, (i - 1), cons(
            [lsym("a", i), [sym("i64-vec-ref"), a, i]],
            cons([lsym("b", i), [sym("i64-vec-ref"), b, i]], acc)
        ))
    ))
    scaled = (lambda self, i, acc: (
        acc
        if (i > 9)
        else self(self, (i + 1), append(
            acc,
            cons(
                [lsym("b19_", i), [sym("fx*"), 19, lsym("b", i)]],
                ([[lsym("a2_", i), [sym("fx*"), 2, lsym("a", i)]]] if al_num_eq((i % 2), 1) else None)
            )
        ))
    ))
    bnds = scaled(scaled, 1, loads(loads, 9, None))
    return [sym("let*"), bnds, cons(sym("fp-reduce"), coeffs(coeffs, 9, None))]

# Emit the unrolled radix-2^25.5 square: each pair i < j counts twice, odd-odd pairs double again and pairs with
# i+j >= 10 fold by 19 (so 55 limb products instead of 100).
# macro
def acr_tls__fp_square_body(a):
    asym = (lambda i: string_to_symbol(("a" + str(i))))
    sum_fold = (lambda self, acc, xs: (acc if (xs is None) else self(self, [sym("fx+"), acc, head(xs)], tail(xs))))
    sum_list = (lambda xs: sum_fold(sum_fold, head(xs), tail(xs)))
    loads = (lambda self, i, acc: (acc if (i < 0) else self(self, (i - 1), cons([asym(i), [sym("i64-vec-ref"), a, i]], acc))))
    term = (lambda i, j: (
        lambda f, prod:
            (prod if al_num_eq(f, 1) else [sym("fx*"), f, prod])
    )(((2 if (i < j) else 1) * (2 if (al_num_eq((i % 2), 1) and al_num_eq((j % 2), 1)) else 1) * (19 if ((i + j) >= 10) else 1)), [sym("fx*"), asym(i), asym(j)]))
    pairs = (lambda self, k, i, acc: (
        reverse(acc)
        if (i > 9)
        else (
            lambda j:
                self(self, k, (i + 1), (cons(term(i, j), acc) if (i <= j) else acc))
        )((((k - i) + 10) % 10))
    ))
    coeffs = (lambda self, k, acc: (acc if (k < 0) else self(self, (k - 1), cons(sum_list(pairs(pairs, k, 0, None)), acc))))
    return [sym("let*"), loads(loads, 9, None), cons(sym("fp-reduce"), coeffs(coeffs, 9, None))]

# Carry ten nonnegative limb sums once through every limb (folding 2^255 -> 19) and once more from limb 0 into
# limb 1, then materialize one Field vector. Each limb ends within its width except limb 1, which may exceed
# 2^25 by less than 2^13; with such inputs every product coefficient stays below 125*2^52 < 2^59, inside the
# signed 61-bit fixnum range.
# local
def acr_tls__fp_reduce(v0: int, v1: int, v2: int, v3: int, v4: int, v5: int, v6: int, v7: int, v8: int, v9: int) -> Field:
    return acr_tls__fp_reduce_passes(1)

# Add two field elements modulo p.
# local
def acr_tls__fp_add(a: Field, b: Field) -> Field:
    return acr_tls__fp_binop_reduce(fx_plus_, a, b)

# Subtract two field elements modulo p (adding 4p keeps every limb nonnegative).
# local
def acr_tls__fp_sub(a: Field, b: Field) -> Field:
    return acr_tls__fp_sub_reduce(a, b)

# Reduced schoolbook product of two reduced elements (see fp-reduce for the coefficient bound).
# local
def acr_tls__fp_mul(a: Field, b: Field) -> Field:
    return acr_tls__fp_mul_body(a, b)

# Multiply by the public Montgomery coefficient without a full convolution.
# local
def acr_tls__fp_scale(a: Field, k: int) -> Field:
    return acr_tls__fp_scale_reduce(a, k)

# Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
# an X25519 scalar bit.
# local
def acr_tls__fp_select(a: Field, b: Field, bit: int) -> Field:
    mask = al_wrap((-bit))
    r: Annotated[list[int], 10] = acr_tls__fp_select_limbs(a, b, mask)
    return r

# Square in radix 2^25.5 with a fixed access pattern; the coefficient bound matches fp-mul.
# local
def acr_tls__fp_square(a: Field) -> Field:
    return acr_tls__fp_square_body(a)

# Repeated squares over a fixed field exponent or addition-chain segment.
# local
def acr_tls__fp_squares(a: Field, count: int) -> Field:
    if al_num_eq(count, 0):
        return a
    else:
        return acr_tls__fp_squares(acr_tls__fp_square(a), al_wrap((count - 1)))

# Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
# local
def acr_tls__fp_chain250(z: Field) -> tuple[Field, Field]:
    z2 = acr_tls__fp_square(z)
    z8 = acr_tls__fp_squares(z2, 2)
    z9 = acr_tls__fp_mul(z, z8)
    z11 = acr_tls__fp_mul(z2, z9)
    p5 = acr_tls__fp_mul(acr_tls__fp_square(z11), z9)
    p10 = acr_tls__fp_mul(acr_tls__fp_squares(p5, 5), p5)
    p20 = acr_tls__fp_mul(acr_tls__fp_squares(p10, 10), p10)
    p40 = acr_tls__fp_mul(acr_tls__fp_squares(p20, 20), p20)
    p50 = acr_tls__fp_mul(acr_tls__fp_squares(p40, 10), p10)
    p100 = acr_tls__fp_mul(acr_tls__fp_squares(p50, 50), p50)
    p200 = acr_tls__fp_mul(acr_tls__fp_squares(p100, 100), p100)
    p250 = acr_tls__fp_mul(acr_tls__fp_squares(p200, 50), p50)
    return cons(p250, z11)

# Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
# local
def acr_tls__fp_inv(z: Field) -> Field:
    chain = acr_tls__fp_chain250(z)
    return acr_tls__fp_mul(acr_tls__fp_squares(head(chain), 5), tail(chain))

# Advance the RFC 7748 Montgomery ladder in projective coordinates.
# The ladder uses fixed-width field operations and masked swaps on every scalar bit.
# local
def acr_tls__x25519_ladder(scalar: str, u: Field, i: int, x2: Field, z2: Field, x3: Field, z3: Field, swap: int) -> str:
    if (i < 0):
        x = acr_tls__fp_select(x2, x3, swap)
        z = acr_tls__fp_select(z2, z3, swap)
        return fp_to_bytes(acr_tls__fp_mul(x, acr_tls__fp_inv(z)))
    else:
        bit = scalar_bit(scalar, i)
        s = (swap ^ bit)
        nx2 = acr_tls__fp_select(x2, x3, s)
        nz2 = acr_tls__fp_select(z2, z3, s)
        nx3 = acr_tls__fp_select(x3, x2, s)
        nz3 = acr_tls__fp_select(z3, z2, s)
        a = acr_tls__fp_add(nx2, nz2)
        aa = acr_tls__fp_square(a)
        b = acr_tls__fp_sub(nx2, nz2)
        bb = acr_tls__fp_square(b)
        e = acr_tls__fp_sub(aa, bb)
        c = acr_tls__fp_add(nx3, nz3)
        d = acr_tls__fp_sub(nx3, nz3)
        da = acr_tls__fp_mul(d, a)
        cb = acr_tls__fp_mul(c, b)
        sum_2 = acr_tls__fp_add(da, cb)
        diff = acr_tls__fp_sub(da, cb)
        return acr_tls__x25519_ladder(scalar, u, al_wrap((i - 1)), acr_tls__fp_mul(aa, bb), acr_tls__fp_mul(e, acr_tls__fp_add(aa, acr_tls__fp_scale(e, 121665))), acr_tls__fp_square(sum_2), acr_tls__fp_mul(u, acr_tls__fp_square(diff)), bit)

# Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
def acr_tls__x25519_scalarmult(k: str, u: str) -> str:
    if ((not al_num_eq(al_len(k), 32)) or (not al_num_eq(al_len(u), 32))):
        raise RuntimeError("X25519 requires 32-byte inputs")
    else:
        coord = fp_load(u)
        return acr_tls__x25519_ladder(x25519_clamp_scalar(k), coord, 254, fp_small(1), fp_small(0), coord, fp_small(1), 0)

# X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the fixed-base
# comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
def acr_tls__x25519_base(k: str) -> str:
    if (not al_num_eq(al_len(k), 32)):
        raise RuntimeError("X25519 requires 32-byte inputs")
    else:
        pt = acr_tls__ed_scalarmult_base(x25519_clamp_scalar(k))
        y = nth(1, pt)
        z = nth(2, pt)
        return fp_to_bytes(acr_tls__fp_mul(acr_tls__fp_add(z, y), acr_tls__fp_inv(acr_tls__fp_sub(z, y))))

# Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers.
# macro
def acr_tls__chacha20_unrolled_xor64(key, ctr, nonce, data, off):
    xsym = (lambda i: string_to_symbol(("x" + str(i))))
    rot32 = (lambda v, l, r: [sym("fxand"), [sym("fxor"), [sym("fxshl"), v, l], [sym("fxshr"), v, r]], 4294967295])
    qr_step = (lambda a, b, d, l, r, acc: cons(
        [d, rot32(d, l, r)],
        cons([d, [sym("fxxor"), d, a]], cons([a, [sym("fxand"), [sym("fx+"), a, b], 4294967295]], acc))
    ))
    qr = (lambda ia, ib, ic, id, acc: (
        lambda a, b, c, d:
            qr_step(c, d, b, 7, 25, qr_step(a, b, d, 8, 24, qr_step(c, d, b, 12, 20, qr_step(a, b, d, 16, 16, acc))))
    )(xsym(ia), xsym(ib), xsym(ic), xsym(id)))
    dr = (lambda acc: qr(3, 4, 9, 14, qr(2, 7, 8, 13, qr(1, 6, 11, 12, qr(0, 5, 10, 15, qr(3, 7, 11, 15, qr(2, 6, 10, 14, qr(1, 5, 9, 13, qr(0, 4, 8, 12, acc)))))))))
    rounds = (lambda self, n, acc: (acc if (n <= 0) else self(self, (n - 1), dr(acc))))
    init_bnds = [
        [sym("k0"), [sym("bytes-u32-at"), key, 0]],
        [sym("k1"), [sym("bytes-u32-at"), key, 4]],
        [sym("k2"), [sym("bytes-u32-at"), key, 8]],
        [sym("k3"), [sym("bytes-u32-at"), key, 12]],
        [sym("k4"), [sym("bytes-u32-at"), key, 16]],
        [sym("k5"), [sym("bytes-u32-at"), key, 20]],
        [sym("k6"), [sym("bytes-u32-at"), key, 24]],
        [sym("k7"), [sym("bytes-u32-at"), key, 28]],
        [sym("n0"), [sym("bytes-u32-at"), nonce, 0]],
        [sym("n1"), [sym("bytes-u32-at"), nonce, 4]],
        [sym("n2"), [sym("bytes-u32-at"), nonce, 8]],
        [sym("x0"), 1634760805],
        [sym("x1"), 857760878],
        [sym("x2"), 2036477234],
        [sym("x3"), 1797285236],
        [sym("x4"), sym("k0")],
        [sym("x5"), sym("k1")],
        [sym("x6"), sym("k2")],
        [sym("x7"), sym("k3")],
        [sym("x8"), sym("k4")],
        [sym("x9"), sym("k5")],
        [sym("x10"), sym("k6")],
        [sym("x11"), sym("k7")],
        [sym("x12"), ctr],
        [sym("x13"), sym("n0")],
        [sym("x14"), sym("n1")],
        [sym("x15"), sym("n2")]
    ]
    inits = [
        1634760805,
        857760878,
        2036477234,
        1797285236,
        sym("k0"),
        sym("k1"),
        sym("k2"),
        sym("k3"),
        sym("k4"),
        sym("k5"),
        sym("k6"),
        sym("k7"),
        ctr,
        sym("n0"),
        sym("n1"),
        sym("n2")
    ]
    out_words = (lambda self, i, ys, acc: (
        cons(sym("cat"), reverse(acc))
        if (ys is None)
        else (
            lambda pos:
                self(self, (i + 1), tail(ys), cons(
                    [
                        sym("bytes-u32"),
                        [sym("fxxor"), [sym("fx+"), xsym(i), head(ys)], [sym("bytes-u32-at"), data, pos]]
                    ],
                    acc
                ))
        )((off if al_num_eq(i, 0) else [sym("fx+"), off, (i * 4)]))
    ))
    all_bnds = reverse(rounds(rounds, 10, reverse(init_bnds)))
    return [sym("let*"), all_bnds, out_words(out_words, 0, inits, None)]

# XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
# are unrolled at compile time into flat locals so the state stays in registers/frame.
# local
def acr_tls__chacha20_xor64(key: str, ctr: int, nonce: str, data: str, off: int) -> str:
    return acr_tls__chacha20_unrolled_xor64(key, ctr, nonce, data, off)

# Produce a block after the caller has checked key, nonce and counter bounds.
# local
def acr_tls__chacha20_block_core(key: str, counter: int, nonce: str) -> str:
    return acr_tls__chacha20_xor64(key, counter, nonce, zero_bytes(64), 0)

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

# Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
def acr_tls__chacha20_block(key: str, counter: int, nonce: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, 64)):
        return acr_tls__chacha20_block_core(key, counter, nonce)
    else:
        raise RuntimeError("Invalid ChaCha20 key, nonce or counter")

# Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
# Only a final partial block slices its input and keystream.
# local
def acr_tls__chacha20_stream(key: str, ctr: int, nonce: str, data: str, off: int, end: int, acc: list[str]) -> str:
    rem = al_wrap((end - off))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    elif (rem >= 64):
        return acr_tls__chacha20_stream(key, al_wrap((ctr + 1)), nonce, data, al_wrap((off + 64)), end, cons(acr_tls__chacha20_xor64(key, ctr, nonce, data, off), acc))
    else:
        return bytes_concat(
            reverse(
                cons(
                    bytes_xor(al_sub(data, off, end), al_sub((acr_tls__chacha20_block_core(key, ctr, nonce)), 0, rem)),
                    acc
                )
            )
        )

# Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
def acr_tls__chacha20_encrypt(key: str, counter: int, nonce: str, plaintext: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, al_len(plaintext))):
        return acr_tls__chacha20_stream(key, counter, nonce, plaintext, 0, al_len(plaintext), None)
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

# RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
# in place instead of first concatenating the whole construction.
# local
def acr_tls__aead_tag(poly_key: str, aad: str, ct: str, ct_len: int) -> str:
    return acr_tls__poly1305_run(poly_key, aad, al_len(aad), [cons(ct, ct_len), cons((bytes_u64(al_len(aad)) + bytes_u64(ct_len)), 16)], True)

# AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
def acr_tls__aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
    ct = acr_tls__chacha20_encrypt(key, 1, nonce, plaintext)
    return (ct + acr_tls__aead_tag(poly_key, aad, ct, al_len(ct)))

# AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
# time over the ciphertext prefix in place, before any plaintext is produced.
def acr_tls__aead_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or
        (not al_truthy(acr_tls__chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16)))))):
        return None
    else:
        ct_len = al_wrap((total - 16))
        poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
        expected = acr_tls__aead_tag(poly_key, aad, ciphertext_tag, ct_len)
        if al_truthy(bytes_ct_eq(al_sub(ciphertext_tag, ct_len, total), expected)):
            return acr_tls__chacha20_stream(key, 1, nonce, ciphertext_tag, 0, ct_len, None)
        else:
            return None

# Concatenate 16 byte values into one S-box row.
# local
def acr_tls__bytes16(a: int, b: int, c: int, d: int, e: int, f: int, g: int, h: int, i: int, j: int, k: int, l: int, m: int, n: int, o: int, p: int) -> str:
    return (bytes_byte(a) + bytes_byte(b) + bytes_byte(c) + bytes_byte(d) + bytes_byte(e) + bytes_byte(f) + bytes_byte(g) + bytes_byte(h) + bytes_byte(i) + bytes_byte(j) + bytes_byte(k) + bytes_byte(l) + bytes_byte(m) + bytes_byte(n) + bytes_byte(o) + bytes_byte(p))

# FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
# local
def acr_tls__aes_sbox() -> str:
    return bytes_concat(
        [
            acr_tls__bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
            acr_tls__bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
            acr_tls__bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
            acr_tls__bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
            acr_tls__bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
            acr_tls__bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
            acr_tls__bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
            acr_tls__bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
            acr_tls__bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
            acr_tls__bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
            acr_tls__bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
            acr_tls__bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
            acr_tls__bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
            acr_tls__bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
            acr_tls__bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
            acr_tls__bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
        ]
    )

# GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
# local
def acr_tls__aes_xtime(a: int) -> int:
    return ((al_wrap((a << 1)) & 255) ^ (27 & al_wrap((0 - (a >> 7)))))

# Eleven AES-128 round keys as 44 little-endian 32-bit words.
type AcrTls__AesKeys = list[int]

# S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table.
# local
def acr_tls__aes_sub_shift(sbox: str, a: int, b: int, c: int, d: int) -> int:
    return ((al_at(sbox, (a & 255)) | al_wrap((al_at(sbox, ((b >> 8) & 255)) << 8))) | (al_wrap((al_at(sbox, ((c >> 16) & 255)) << 16)) | al_wrap((al_at(sbox, (d >> 24)) << 24))))

# MixColumns of one little-endian packed column u, then AddRoundKey rk.
# local
def acr_tls__aes_mix_column(u: int, rk: int) -> int:
    r1 = (((u >> 8) | al_wrap((u << 24))) & 4294967295)
    t0 = (u ^ r1)
    xt = (al_wrap(((t0 & 2139062143) << 1)) ^ al_wrap((((t0 >> 7) & 16843009) * 27)))
    r2 = (((t0 >> 16) | al_wrap((t0 << 16))) & 4294967295)
    return ((xt ^ r1) ^ (r2 ^ rk))

# FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
# one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
# local
def acr_tls__aes128_expand(sbox: str, i: int, rcon: int, w0: int, w1: int, w2: int, w3: int, acc: list[int]) -> list[int]:
    if al_num_eq(i, 44):
        return reverse(acc)
    else:
        word0 = al_bool(al_num_eq((i & 3), 0))
        rot = ((w3 >> 8) | al_wrap(((w3 & 255) << 24)))
        w = (
            ((w0 ^ rcon) ^ acr_tls__aes_sub_shift(sbox, rot, rot, rot, rot))
            if al_truthy(word0)
            else (w0 ^ w3)
        )
        return acr_tls__aes128_expand(sbox, al_wrap((i + 1)), (acr_tls__aes_xtime(rcon) if al_truthy(word0) else rcon), w1, w2, w3, w, cons(w, acc))

# Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector.
# local
def acr_tls__aes128_key_schedule(sbox: str, key: str) -> AcrTls__AesKeys:
    k0 = bytes_u32_at(key, 0)
    k1 = bytes_u32_at(key, 4)
    k2 = bytes_u32_at(key, 8)
    k3 = bytes_u32_at(key, 12)
    ks = list(acr_tls__aes128_expand(sbox, 4, 1, k0, k1, k2, k3, [k3, k2, k1, k0]))
    return ks

# Emit 10-round unrolled AES-128 encryption and XOR with data[off..off+16) in flat let* locals.
# macro
def acr_tls__aes128_unrolled_xor(sbox, ks, w0, w1, w2, w3, data, off):
    add_round = (lambda r, acc: (
        lambda base:
            cons(
                [sym("s3"), sym("t3")],
                cons(
                    [sym("s2"), sym("t2")],
                    cons(
                        [sym("s1"), sym("t1")],
                        cons(
                            [sym("s0"), sym("t0")],
                            cons(
                                [
                                    sym("t3"),
                                    [
                                        sym("aes-mix-column"),
                                        [sym("aes-sub-shift"), sbox, sym("s3"), sym("s0"), sym("s1"), sym("s2")],
                                        [sym("i64-vec-ref"), ks, (base + 3)]
                                    ]
                                ],
                                cons(
                                    [
                                        sym("t2"),
                                        [
                                            sym("aes-mix-column"),
                                            [sym("aes-sub-shift"), sbox, sym("s2"), sym("s3"), sym("s0"), sym("s1")],
                                            [sym("i64-vec-ref"), ks, (base + 2)]
                                        ]
                                    ],
                                    cons(
                                        [
                                            sym("t1"),
                                            [
                                                sym("aes-mix-column"),
                                                [sym("aes-sub-shift"), sbox, sym("s1"), sym("s2"), sym("s3"), sym("s0")],
                                                [sym("i64-vec-ref"), ks, (base + 1)]
                                            ]
                                        ],
                                        cons(
                                            [
                                                sym("t0"),
                                                [
                                                    sym("aes-mix-column"),
                                                    [sym("aes-sub-shift"), sbox, sym("s0"), sym("s1"), sym("s2"), sym("s3")],
                                                    [sym("i64-vec-ref"), ks, base]
                                                ]
                                            ],
                                            acc
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
    )((r * 4)))
    rounds = (lambda self, r, acc: (acc if (r >= 10) else self(self, (r + 1), add_round(r, acc))))
    init = [
        [sym("s3"), [sym("fxxor"), w3, [sym("i64-vec-ref"), ks, 3]]],
        [sym("s2"), [sym("fxxor"), w2, [sym("i64-vec-ref"), ks, 2]]],
        [sym("s1"), [sym("fxxor"), w1, [sym("i64-vec-ref"), ks, 1]]],
        [sym("s0"), [sym("fxxor"), w0, [sym("i64-vec-ref"), ks, 0]]]
    ]
    final_word = (lambda a, b, c, d, ki, byte_off: (
        lambda pos:
            [
                sym("bytes-u32"),
                [
                    sym("fxxor"),
                    [sym("fxxor"), [sym("aes-sub-shift"), sbox, a, b, c, d], [sym("i64-vec-ref"), ks, ki]],
                    [sym("bytes-u32-at"), data, pos]
                ]
            ]
    )((off if al_num_eq(byte_off, 0) else [sym("fx+"), off, byte_off])))
    return [
        sym("let*"),
        reverse(rounds(rounds, 1, init)),
        [
            sym("cat"),
            final_word(sym("s0"), sym("s1"), sym("s2"), sym("s3"), 40, 0),
            final_word(sym("s1"), sym("s2"), sym("s3"), sym("s0"), 41, 4),
            final_word(sym("s2"), sym("s3"), sym("s0"), sym("s1"), 42, 8),
            final_word(sym("s3"), sym("s0"), sym("s1"), sym("s2"), 43, 12)
        ]
    ]

# Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
# All ten rounds are unrolled at compile time into flat locals so state stays in registers.
# local
def acr_tls__aes_xor_block(sbox: str, ks: AcrTls__AesKeys, w0: int, w1: int, w2: int, w3: int, data: str, off: int) -> str:
    return acr_tls__aes128_unrolled_xor(sbox, ks, w0, w1, w2, w3, data, off)

# Encrypt one 16-byte block.
# local
def acr_tls__aes128_block(sbox: str, ks: AcrTls__AesKeys, input: str) -> str:
    return acr_tls__aes_xor_block(sbox, ks, bytes_u32_at(input, 0), bytes_u32_at(input, 4), bytes_u32_at(input, 8), bytes_u32_at(input, 12), zero_bytes(16), 0)

# Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes.
# local
def acr_tls__bswap32(v: int) -> int:
    return ((al_wrap(((v & 255) << 24)) | al_wrap(((v & 65280) << 8))) | (((v >> 8) & 65280) | (v >> 24)))

# XOR two 16-byte blocks in four 32-bit lanes.
# local
def acr_tls__block16_xor(a: str, b: str) -> str:
    return (bytes_u32((bytes_u32_at(a, 0) ^ bytes_u32_at(b, 0))) + bytes_u32((bytes_u32_at(a, 4) ^ bytes_u32_at(b, 4))) + bytes_u32((bytes_u32_at(a, 8) ^ bytes_u32_at(b, 8))) + bytes_u32((bytes_u32_at(a, 12) ^ bytes_u32_at(b, 12))))

# Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free.
# local
def acr_tls__clmul_32x16(xa: int, xb: int, xc: int, y: int) -> int:
    ya = (y & 37449)
    yb = (y & 9362)
    yc = (y & 18724)
    return (((((al_wrap((xa * ya)) ^ al_wrap((xb * yc))) ^ al_wrap((xc * yb))) & 40210710958665) | (((al_wrap((xa * yb)) ^ al_wrap((xb * ya))) ^ al_wrap((xc * yc))) & 80421421917330)) | (((al_wrap((xa * yc)) ^ al_wrap((xb * yb))) ^ al_wrap((xc * ya))) & 160842843834660))

# Right shift of a 128-bit value by s, for the word whose next higher word is hi.
# local
def acr_tls__shr128_word(hi: int, lo: int, s: int) -> int:
    return (((lo >> (s & 63)) | al_wrap((hi << (al_wrap((32 - s)) & 63)))) & 4294967295)

# Emit branch-free Karatsuba GF(2^128) multiplication of (y xor block) * h into z0..z3, then evaluate body.
# macro
def acr_tls__ghash_karatsuba_step(data, off, y0, y1, y2, y3, h0, h1, h2, h3, body):
    psym = (lambda pfx, name: string_to_symbol((pfx + name)))
    clmul32 = (lambda pfx, x_expr, y_expr, out0, out1, acc: (
        lambda vx, vy, xa, xb, xc, rl, rh:
            cons(
                [out1, [sym("fxxor"), [sym("fxshr"), rh, 16], [sym("fxshr"), rl, 32]]],
                cons(
                    [out0, [sym("fxand"), [sym("fxxor"), rl, [sym("fxshl"), rh, 16]], 4294967295]],
                    cons(
                        [rh, [sym("clmul-32x16"), xa, xb, xc, [sym("fxshr"), vy, 16]]],
                        cons(
                            [rl, [sym("clmul-32x16"), xa, xb, xc, [sym("fxand"), vy, 65535]]],
                            cons(
                                [xc, [sym("fxand"), vx, 613566756]],
                                cons(
                                    [xb, [sym("fxand"), vx, 2454267026]],
                                    cons([xa, [sym("fxand"), vx, 1227133513]], cons([vy, y_expr], cons([vx, x_expr], acc)))
                                )
                            )
                        )
                    )
                )
            )
    )(psym(pfx, "_x"), psym(pfx, "_y"), psym(pfx, "_xa"), psym(pfx, "_xb"), psym(pfx, "_xc"), psym(pfx, "_rl"), psym(pfx, "_rh")))
    clmul64 = (lambda pfx, u1_e, u0_e, v1_e, v0_e, acc: (
        lambda u1:
            (
                lambda u0:
                    (
                        lambda v1:
                            (
                                lambda v0:
                                    (
                                        lambda l0:
                                            (
                                                lambda l1:
                                                    (
                                                        lambda hh0:
                                                            (
                                                                lambda hh1:
                                                                    (
                                                                        lambda m0:
                                                                            (
                                                                                lambda m1:
                                                                                    (
                                                                                        lambda acc0:
                                                                                            (
                                                                                                lambda acc1:
                                                                                                    (
                                                                                                        lambda acc2:
                                                                                                            (
                                                                                                                lambda acc3:
                                                                                                                    cons(
                                                                                                                        [psym(pfx, "0"), l0],
                                                                                                                        cons(
                                                                                                                            [psym(pfx, "1"), [sym("fxxor"), l1, [sym("fxxor"), m0, [sym("fxxor"), l0, hh0]]]],
                                                                                                                            cons(
                                                                                                                                [psym(pfx, "2"), [sym("fxxor"), hh0, [sym("fxxor"), m1, [sym("fxxor"), l1, hh1]]]],
                                                                                                                                cons([psym(pfx, "3"), hh1], acc3)
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                            )(clmul32((pfx + "_m"), [sym("fxxor"), u0, u1], [sym("fxxor"), v0, v1], m0, m1, acc2))
                                                                                                    )(clmul32((pfx + "_h"), u1, v1, hh0, hh1, acc1))
                                                                                            )(clmul32((pfx + "_l"), u0, v0, l0, l1, acc0))
                                                                                    )(cons([v0, v0_e], cons([v1, v1_e], cons([u0, u0_e], cons([u1, u1_e], acc)))))
                                                                            )(psym(pfx, "_m1"))
                                                                    )(psym(pfx, "_m0"))
                                                            )(psym(pfx, "_h1"))
                                                    )(psym(pfx, "_h0"))
                                            )(psym(pfx, "_l1"))
                                    )(psym(pfx, "_l0"))
                            )(psym(pfx, "_v0"))
                    )(psym(pfx, "_v1"))
            )(psym(pfx, "_u0"))
    )(psym(pfx, "_u1")))
    init = [
        [
            sym("a3"),
            [sym("fxxor"), y3, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 12]]]]
        ],
        [sym("a2"), [sym("fxxor"), y2, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 8]]]]],
        [sym("a1"), [sym("fxxor"), y1, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 4]]]]],
        [sym("a0"), [sym("fxxor"), y0, [sym("bswap32"), [sym("bytes-u32-at"), data, off]]]]
    ]
    after_muls = clmul64("pm", [sym("fxxor"), sym("a0"), sym("a2")], [sym("fxxor"), sym("a1"), sym("a3")], [sym("fxxor"), h0, h2], [sym("fxxor"), h1, h3], clmul64("ph", sym("a0"), sym("a1"), h0, h1, clmul64("pl", sym("a2"), sym("a3"), h2, h3, init)))
    shr_mix = (lambda hi, lo: [
        sym("fxxor"),
        [sym("fxxor"), lo, [sym("shr128-word"), hi, lo, 1]],
        [sym("fxxor"), [sym("shr128-word"), hi, lo, 2], [sym("shr128-word"), hi, lo, 7]]
    ])
    reduce_bnds = [
        [
            sym("p2"),
            [sym("fxxor"), sym("pl2"), [sym("fxxor"), sym("pm0"), [sym("fxxor"), sym("pl0"), sym("ph0")]]]
        ],
        [
            sym("p3"),
            [sym("fxxor"), sym("pl3"), [sym("fxxor"), sym("pm1"), [sym("fxxor"), sym("pl1"), sym("ph1")]]]
        ],
        [
            sym("p4"),
            [sym("fxxor"), sym("ph0"), [sym("fxxor"), sym("pm2"), [sym("fxxor"), sym("pl2"), sym("ph2")]]]
        ],
        [
            sym("p5"),
            [sym("fxxor"), sym("ph1"), [sym("fxxor"), sym("pm3"), [sym("fxxor"), sym("pl3"), sym("ph3")]]]
        ],
        [sym("d0"), [sym("fxand"), [sym("fxshl"), sym("pl0"), 1], 4294967295]],
        [
            sym("d1"),
            [
                sym("fxand"),
                [sym("fxor"), [sym("fxshl"), sym("pl1"), 1], [sym("fxshr"), sym("pl0"), 31]],
                4294967295
            ]
        ],
        [
            sym("d2"),
            [
                sym("fxand"),
                [sym("fxor"), [sym("fxshl"), sym("p2"), 1], [sym("fxshr"), sym("pl1"), 31]],
                4294967295
            ]
        ],
        [
            sym("d3"),
            [
                sym("fxand"),
                [sym("fxor"), [sym("fxshl"), sym("p3"), 1], [sym("fxshr"), sym("p2"), 31]],
                4294967295
            ]
        ],
        [
            sym("e3"),
            [
                sym("fxand"),
                [
                    sym("fxxor"),
                    [sym("fxxor"), [sym("fxshl"), sym("d0"), 31], [sym("fxshl"), sym("d0"), 30]],
                    [sym("fxshl"), sym("d0"), 25]
                ],
                4294967295
            ]
        ],
        [
            sym("f0"),
            [
                sym("fxxor"),
                [sym("fxxor"), sym("e3"), [sym("fxshr"), sym("e3"), 1]],
                [sym("fxxor"), [sym("fxshr"), sym("e3"), 2], [sym("fxshr"), sym("e3"), 7]]
            ]
        ],
        [
            sym("z0"),
            [
                sym("fxxor"),
                [
                    sym("fxxor"),
                    [
                        sym("fxand"),
                        [sym("fxor"), [sym("fxshl"), sym("ph3"), 1], [sym("fxshr"), sym("ph2"), 31]],
                        4294967295
                    ],
                    sym("f0")
                ],
                [
                    sym("fxxor"),
                    [sym("fxxor"), sym("d3"), [sym("fxshr"), sym("d3"), 1]],
                    [sym("fxxor"), [sym("fxshr"), sym("d3"), 2], [sym("fxshr"), sym("d3"), 7]]
                ]
            ]
        ],
        [
            sym("z1"),
            [
                sym("fxxor"),
                [
                    sym("fxand"),
                    [sym("fxor"), [sym("fxshl"), sym("ph2"), 1], [sym("fxshr"), sym("p5"), 31]],
                    4294967295
                ],
                shr_mix(sym("d3"), sym("d2"))
            ]
        ],
        [
            sym("z2"),
            [
                sym("fxxor"),
                [
                    sym("fxand"),
                    [sym("fxor"), [sym("fxshl"), sym("p5"), 1], [sym("fxshr"), sym("p4"), 31]],
                    4294967295
                ],
                shr_mix(sym("d2"), sym("d1"))
            ]
        ],
        [
            sym("z3"),
            [
                sym("fxxor"),
                [
                    sym("fxand"),
                    [sym("fxor"), [sym("fxshl"), sym("p4"), 1], [sym("fxshr"), sym("p3"), 31]],
                    4294967295
                ],
                shr_mix(sym("d1"), sym("d0"))
            ]
        ]
    ]
    return [sym("let*"), append(reverse(after_muls), reduce_bnds), body]

# Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
# h0..h3, using branch-free table-free Karatsuba carry-less multiplication unrolled at compile time.
# local
def acr_tls__ghash_loop(data: str, off: int, end: int, segs: list[tuple[str, int]], h0: int, h1: int, h2: int, h3: int, y0: int, y1: int, y2: int, y3: int) -> str:
    rem = al_wrap((end - off))
    if (rem >= 16):
        return acr_tls__ghash_karatsuba_step(data, off, y0, y1, y2, y3, h0, h1, h2, h3, acr_tls__ghash_loop(data, al_wrap((off + 16)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3))
    elif (rem > 0):
        return acr_tls__ghash_loop((al_sub(data, off, end) + zero_bytes(al_wrap((16 - rem)))), 0, 16, segs, h0, h1, h2, h3, y0, y1, y2, y3)
    elif (segs is None):
        return (bytes_u32(acr_tls__bswap32(y0)) + bytes_u32(acr_tls__bswap32(y1)) + bytes_u32(acr_tls__bswap32(y2)) + bytes_u32(acr_tls__bswap32(y3)))
    else:
        seg = head(segs)
        return acr_tls__ghash_loop(head(seg), 0, tail(seg), tail(segs), h0, h1, h2, h3, y0, y1, y2, y3)

# Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
# local
def acr_tls__ghash_bit_length(n: int) -> str:
    return (bytes_u32_be((n >> 29)) + bytes_u32_be((al_wrap((n << 3)) & 4294967295)))

# GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths.
# local
def acr_tls__ghash(h: str, aad: str, ct: str, ct_len: int) -> str:
    return acr_tls__ghash_loop(aad, 0, al_len(aad), [
        cons(ct, ct_len),
        cons((acr_tls__ghash_bit_length(al_len(aad)) + acr_tls__ghash_bit_length(ct_len)), 16)
    ], acr_tls__bswap32(bytes_u32_at(h, 0)), acr_tls__bswap32(bytes_u32_at(h, 4)), acr_tls__bswap32(bytes_u32_at(h, 8)), acr_tls__bswap32(bytes_u32_at(h, 12)), 0, 0, 0, 0)

# CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
# incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
# local
def acr_tls__aes_gcm_ctr(sbox: str, ks: AcrTls__AesKeys, n0: int, n1: int, n2: int, data: str, off: int, end: int, ctr: int, acc: list[str]) -> str:
    rem = al_wrap((end - off))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    elif (rem >= 16):
        return acr_tls__aes_gcm_ctr(sbox, ks, n0, n1, n2, data, al_wrap((off + 16)), end, (al_wrap((ctr + 1)) & 4294967295), cons(acr_tls__aes_xor_block(sbox, ks, n0, n1, n2, acr_tls__bswap32(ctr), data, off), acc))
    else:
        return bytes_concat(
            reverse(
                cons(
                    bytes_xor(
                        al_sub(data, off, end),
                        al_sub((acr_tls__aes_xor_block(sbox, ks, n0, n1, n2, acr_tls__bswap32(ctr), zero_bytes(16), 0)), 0, rem)
                    ),
                    acc
                )
            )
        )

# Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
# local
def acr_tls__aes_gcm_tag(sbox: str, ks: AcrTls__AesKeys, nonce: str, aad: str, ct: str, ct_len: int) -> str:
    return acr_tls__block16_xor(acr_tls__ghash(acr_tls__aes128_block(sbox, ks, zero_bytes(16)), aad, ct, ct_len), acr_tls__aes128_block(sbox, ks, (al_sub(nonce, 0, 12) + bytes_u32_be(1))))

# Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
# local
def acr_tls__aes_gcm_inputs_ok(key: str, nonce: str, n: int) -> bool:
    return (
        al_bool(al_num_eq(al_len(key), 16)) and
        (al_bool(al_num_eq(al_len(nonce), 12)) and (al_bool((n >= 0)) and al_bool((n <= 68719476704))))
    )

# AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
def acr_tls__aes128_gcm_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if (not al_truthy(acr_tls__aes_gcm_inputs_ok(key, nonce, al_len(plaintext)))):
        raise RuntimeError("AES-128-GCM requires a 16-byte key and a 12-byte nonce")
    else:
        sbox = acr_tls__aes_sbox()
        ks = acr_tls__aes128_key_schedule(sbox, key)
        ct = acr_tls__aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), plaintext, 0, al_len(plaintext), 2, None)
        return (ct + acr_tls__aes_gcm_tag(sbox, ks, nonce, aad, ct, al_len(ct)))

# AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
# constant time over the ciphertext prefix in place, before any plaintext is produced).
def acr_tls__aes128_gcm_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or (not al_truthy(acr_tls__aes_gcm_inputs_ok(key, nonce, al_wrap((total - 16)))))):
        return None
    else:
        ct_len = al_wrap((total - 16))
        sbox = acr_tls__aes_sbox()
        ks = acr_tls__aes128_key_schedule(sbox, key)
        if al_truthy(bytes_ct_eq(
            al_sub(ciphertext_tag, ct_len, total),
            acr_tls__aes_gcm_tag(sbox, ks, nonce, aad, ciphertext_tag, ct_len)
        )):
            return acr_tls__aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), ciphertext_tag, 0, ct_len, 2, None)
        else:
            return None

# Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
# local
def acr_tls__tls_aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if al_num_eq(al_len(key), 16):
        return acr_tls__aes128_gcm_encrypt(key, nonce, aad, plaintext)
    else:
        return acr_tls__aead_encrypt(key, nonce, aad, plaintext)

# Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
# local
def acr_tls__tls_aead_decrypt(key: str, nonce: str, aad: str, ct: str) -> str | None:
    if al_num_eq(al_len(key), 16):
        return acr_tls__aes128_gcm_decrypt(key, nonce, aad, ct)
    else:
        return acr_tls__aead_decrypt(key, nonce, aad, ct)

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

# Compute v^((p-5)/8) using 251 squares and 11 general products.
# local
def acr_tls__ed_pow22523(v: Field) -> Field:
    return acr_tls__fp_mul(acr_tls__fp_squares(head(acr_tls__fp_chain250(v)), 2), v)

# Ed25519 base point in extended coordinates (x, y, z, t).
# local
def acr_tls__ed_b() -> list[Field]:
    return [ed_bx(), ed_by(), fp_small(1), acr_tls__fp_mul(ed_bx(), ed_by())]

# Ed25519 extended point addition.
# local
def acr_tls__ed_point_add(p1: list[Field], p2: list[Field]) -> list[Field]:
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
    c = acr_tls__fp_mul(ed_d2(), acr_tls__fp_mul(t1, t2))
    zz = acr_tls__fp_mul(z1, z2)
    dd = acr_tls__fp_add(zz, zz)
    e = acr_tls__fp_sub(b, a)
    f = acr_tls__fp_sub(dd, c)
    g = acr_tls__fp_add(dd, c)
    hv = acr_tls__fp_add(b, a)
    x3 = acr_tls__fp_mul(e, f)
    y3 = acr_tls__fp_mul(g, hv)
    t3 = acr_tls__fp_mul(e, hv)
    z3 = acr_tls__fp_mul(f, g)
    return [x3, y3, z3, t3]

# Double an extended Edwards point (a = -1) using four squares and four products.
# local
def acr_tls__ed_point_double(p: list[Field]) -> list[Field]:
    x = nth(0, p)
    y = nth(1, p)
    z = nth(2, p)
    a = acr_tls__fp_square(x)
    b = acr_tls__fp_square(y)
    z2 = acr_tls__fp_square(z)
    c = acr_tls__fp_add(z2, z2)
    d = acr_tls__fp_sub(fp_small(0), a)
    e = acr_tls__fp_sub(acr_tls__fp_sub(acr_tls__fp_square(acr_tls__fp_add(x, y)), a), b)
    g = acr_tls__fp_add(d, b)
    f = acr_tls__fp_sub(g, c)
    h = acr_tls__fp_sub(d, b)
    return [acr_tls__fp_mul(e, f), acr_tls__fp_mul(g, h), acr_tls__fp_mul(f, g), acr_tls__fp_mul(e, h)]

# Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
# local
def acr_tls__ed_table_fill(tbl: Annotated[list[int], 640], p: list[Field], prev: list[Field], j: int) -> Annotated[list[int], 640]:
    if al_num_eq(j, 16):
        return tbl
    else:
        cur = (acr_tls__ed_point_double(p) if al_num_eq(j, 2) else acr_tls__ed_point_add(prev, p))
        tbl_2: Annotated[list[int], 640] = ed_table_store(tbl, cur, al_wrap((j * 40)), 0)
        return acr_tls__ed_table_fill(tbl_2, p, cur, al_wrap((j + 1)))

# Precompute [0]P..[15]P as one 640-limb table for the radix-16 fixed-window multiplication.
# local
def acr_tls__ed_table(p: list[Field]) -> Annotated[list[int], 640]:
    tbl: Annotated[list[int], 640] = ed_table_store(([0] * 640), ed_identity(), 0, 0)
    tbl_2: Annotated[list[int], 640] = ed_table_store(tbl, p, 40, 0)
    return acr_tls__ed_table_fill(tbl_2, p, p, 2)

# Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
# local
def acr_tls__ed_window_loop(scalar: str, tbl: Annotated[list[int], 640], secret: bool, w: int, acc: list[Field]) -> list[Field]:
    if (w < 0):
        return acc
    else:
        d = ((al_at(scalar, (w >> 1)) >> (al_wrap(((w & 1) << 2)) & 63)) & 15)
        acc_2 = acr_tls__ed_point_double(acr_tls__ed_point_double(acr_tls__ed_point_double(acr_tls__ed_point_double(acc))))
        return acr_tls__ed_window_loop(scalar, tbl, secret, al_wrap((w - 1)), acr_tls__ed_point_add(acc_2, ed_table_entry(tbl, d, secret)))

# Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
# local
def acr_tls__ed_scalarmult(scalar: str, tbl: Annotated[list[int], 640], secret: bool) -> list[Field]:
    return acr_tls__ed_window_loop(scalar, tbl, secret, 63, ed_identity())

# Add a comb entry (Niels y+x, y-x, 2dxy with z = 1) to an extended point in seven products. A negative digit
# swaps y+x with y-x and negates 2dxy under masks, so the sign never selects a branch.
# local
def acr_tls__ed_comb_madd(p: list[Field], entry: tuple[list[Field], int]) -> list[Field]:
    n = head(entry)
    neg = tail(entry)
    ypx = nth(0, n)
    ymx = nth(1, n)
    t2d = nth(2, n)
    qp = acr_tls__fp_select(ypx, ymx, neg)
    qm = acr_tls__fp_select(ymx, ypx, neg)
    qt = acr_tls__fp_select(t2d, acr_tls__fp_sub(fp_small(0), t2d), neg)
    x1 = nth(0, p)
    y1 = nth(1, p)
    z1 = nth(2, p)
    a = acr_tls__fp_mul(acr_tls__fp_sub(y1, x1), qm)
    b = acr_tls__fp_mul(acr_tls__fp_add(y1, x1), qp)
    c = acr_tls__fp_mul(nth(3, p), qt)
    dd = acr_tls__fp_add(z1, z1)
    e = acr_tls__fp_sub(b, a)
    f = acr_tls__fp_sub(dd, c)
    g = acr_tls__fp_add(dd, c)
    h = acr_tls__fp_add(b, a)
    return [acr_tls__fp_mul(e, f), acr_tls__fp_mul(g, h), acr_tls__fp_mul(f, g), acr_tls__fp_mul(e, h)]

# Add the comb entries of digits i, i+2, .. 63 (row i/2 each) to acc.
# local
def acr_tls__ed_comb_loop(e: Annotated[list[int], 64], i: int, acc: list[Field]) -> list[Field]:
    if (i > 63):
        return acc
    else:
        return acr_tls__ed_comb_loop(e, al_wrap((i + 2)), acr_tls__ed_comb_madd(acc, ed_comb_entry((i >> 1), al_vec_ref(e, i))))

# Fixed-base [s]B for a 32-byte scalar below 2^255 from the precomputed comb: the odd digits, four doublings,
# then the even digits (64 masked lookups and mixed additions, no secret-dependent branch or index).
# local
def acr_tls__ed_scalarmult_base(s: str) -> list[Field]:
    e = ed_comb_digits(s)
    odd = acr_tls__ed_comb_loop(e, 1, ed_identity())
    return acr_tls__ed_comb_loop(e, 0, acr_tls__ed_point_double(acr_tls__ed_point_double(acr_tls__ed_point_double(acr_tls__ed_point_double(odd)))))

# The masked and direct table walks and the fixed-base comb must agree, including the all-ones digit and
# [L]B = identity.
# local
def acr_tls__ed_window_self_check() -> bool:
    tbl = acr_tls__ed_table(acr_tls__ed_b())
    k = (bytes_u64(-1) + bytes_u64(81985529216486895) + zero_bytes(15) + bytes_byte(15))
    k2 = (bytes_u64(-1) + bytes_u64(-1) + bytes_u64(-1) + bytes_u64(9223372036854775807))
    lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989")
    kb = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(k, tbl, True))
    return (
        al_equal(kb, acr_tls__ed_encode_point(acr_tls__ed_scalarmult(k, tbl, None))) and
        (
            al_equal(kb, acr_tls__ed_encode_point(acr_tls__ed_scalarmult_base(k))) and
            (
                al_equal(acr_tls__ed_encode_point(acr_tls__ed_scalarmult(k2, tbl, None)), acr_tls__ed_encode_point(acr_tls__ed_scalarmult_base(k2))) and
                (
                    al_equal(acr_tls__ed_encode_point(acr_tls__ed_scalarmult(lb, tbl, True)), acr_tls__ed_encode_point(ed_identity())) and
                    al_equal(acr_tls__ed_encode_point(acr_tls__ed_scalarmult_base(lb)), acr_tls__ed_encode_point(ed_identity()))
                )
            )
        )
    )

# ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
# y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
# or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
# local
def acr_tls__ed_decode_self_check() -> bool:
    return (
        al_bool((not (acr_tls__ed_decode_point((bytes_byte(3) + zero_bytes(31))) is None))) and
        al_bool((acr_tls__ed_decode_point(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")) is None))
    )

# Encode Ed25519 point to 32 bytes.
# local
def acr_tls__ed_encode_point(pt: list[Field]) -> str:
    x = nth(0, pt)
    y = nth(1, pt)
    z = nth(2, pt)
    zi = acr_tls__fp_inv(z)
    xn = fp_to_bytes(acr_tls__fp_mul(x, zi))
    yn = acr_tls__fp_mul(y, zi)
    enc = fp_to_bytes(yn)
    if al_num_eq((al_at(xn, 0) & 1), 1):
        return (al_sub(enc, 0, 31) + bytes_byte((al_at(enc, 31) | 128)))
    else:
        return enc

# Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
# local
def acr_tls__ed_decode_point(s: str) -> P:
    raw_y = (al_sub(s, 0, 31) + bytes_byte((al_at(s, 31) & 127)))
    y = fp_load(raw_y)
    x_sign = (al_at(s, 31) & 128)
    if (not al_equal(raw_y, fp_to_bytes(y))):
        result = None
    else:
        y2 = acr_tls__fp_mul(y, y)
        num = acr_tls__fp_sub(y2, fp_small(1))
        den = acr_tls__fp_add(acr_tls__fp_mul(ed_d(), y2), fp_small(1))
        v2 = acr_tls__fp_mul(den, den)
        v3 = acr_tls__fp_mul(v2, den)
        v7 = acr_tls__fp_mul(acr_tls__fp_mul(v3, v3), den)
        x = acr_tls__fp_mul(acr_tls__fp_mul(num, v3), acr_tls__ed_pow22523(acr_tls__fp_mul(num, v7)))
        check = acr_tls__fp_mul(den, acr_tls__fp_mul(x, x))
        x_2 = (x if al_truthy(fp_eq(check, num)) else (acr_tls__fp_mul(x, ed_sqrt_minus_one()) if al_truthy(fp_eq(check, acr_tls__fp_sub(fp_small(0), num))) else None))
        if (x_2 is None):
            result = None
        elif (al_truthy(fp_eq(x_2, fp_small(0))) and (not al_num_eq(x_sign, 0))):
            result = None
        else:
            x_3 = (acr_tls__fp_sub(fp_small(0), x_2) if (al_num_eq((al_at(fp_to_bytes(x_2), 0) & 1), 0) and (not al_num_eq(x_sign, 0))) else (acr_tls__fp_sub(fp_small(0), x_2) if (al_num_eq((al_at(fp_to_bytes(x_2), 0) & 1), 1) and al_num_eq(x_sign, 0)) else x_2))
            result = [x_3, y, fp_small(1), acr_tls__fp_mul(x_3, y)]
    assert al_truthy([field]), "ensures"
    return result

# Compute Ed25519 public key from seed with the constant-time base-point multiplication.
# local
def acr_tls__ed25519_pubkey(seed: str) -> str:
    expanded = ed_expand_secret(seed)
    a = head(expanded)
    return acr_tls__ed_encode_point(acr_tls__ed_scalarmult_base(a))

# Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
def acr_tls__ed25519_sign(seed: str, msg: str) -> str:
    if (not al_num_eq(al_len(seed), 32)):
        raise RuntimeError("Ed25519 requires a 32-byte seed")
    else:
        return acr_tls__ed_sign_core(seed, None, msg)

# Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
# (pub given), which saves one of the two secret scalar multiplications per signature. Both use one base-point
# table and the masked fixed-window lookup, so no table read depends on a key bit.
# local
def acr_tls__ed_sign_core(seed: str, pub: str | None, msg: str) -> str:
    expanded = ed_expand_secret(seed)
    a = head(expanded)
    prefix = tail(expanded)
    pub_2 = (acr_tls__ed_encode_point(acr_tls__ed_scalarmult_base(a)) if (pub is None) else pub)
    r_hash = acr_tls__sha512((prefix + msg))
    r_sc = ed_hash_to_scalar(r_hash)
    r_enc = acr_tls__ed_encode_point(acr_tls__ed_scalarmult_base(r_sc))
    k_hash = acr_tls__sha512((r_enc + pub_2 + msg))
    k = ed_hash_to_scalar(k_hash)
    sv = decimal_to_le32(str(((al_int(le32_decimal(r_sc)) + (al_int(le32_decimal(k)) * al_int(le32_decimal(a)))) % 7237005577332262213973186563042994240857116359379907606001950938285454250989)))
    return (r_enc + sv)

# Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
# local
def acr_tls__ed_small_order(p: list[Field]) -> bool:
    q = acr_tls__ed_point_double(p)
    q_2 = acr_tls__ed_point_double(q)
    q_3 = acr_tls__ed_point_double(q_2)
    return (fp_eq(nth(1, q_3), nth(2, q_3)) if al_truthy(fp_eq(nth(0, q_3), fp_small(0))) else None)

# Compare two extended points projectively without computing two field inverses.
# local
def acr_tls__ed_point_eq(a: list[Field], b: list[Field]) -> bool:
    az = nth(2, a)
    bz = nth(2, b)
    return (
        fp_eq(acr_tls__fp_mul(nth(1, a), bz), acr_tls__fp_mul(nth(1, b), az))
        if al_truthy(fp_eq(acr_tls__fp_mul(nth(0, a), bz), acr_tls__fp_mul(nth(0, b), az)))
        else None
    )

# Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
def acr_tls__ed25519_verify(pub: str, msg: str, sig: str) -> bool:
    if ((not al_num_eq(al_len(pub), 32)) or (not al_num_eq(al_len(sig), 64))):
        return None
    else:
        sv = al_sub(sig, 32, 64)
        if (al_int(le32_decimal(sv)) >= 7237005577332262213973186563042994240857116359379907606001950938285454250989):
            return None
        else:
            r_bytes = al_sub(sig, 0, 32)
            r = acr_tls__ed_decode_point(r_bytes)
            a = acr_tls__ed_decode_point(pub)
            if ((r is None) or
                (a is None) or
                al_truthy(acr_tls__ed_small_order(r)) or
                al_truthy(acr_tls__ed_small_order(a))):
                return None
            else:
                k = ed_hash_to_scalar(acr_tls__sha512((r_bytes + pub + msg)))
                sb = acr_tls__ed_scalarmult_base(sv)
                ka = acr_tls__ed_scalarmult(k, acr_tls__ed_table(a), None)
                return acr_tls__ed_point_eq(sb, acr_tls__ed_point_add(r, ka))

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
    seed = random32()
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

# Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite, the ALPN protocol
# ("" for none), the authenticated peer leaf DER ("" when none), and ciphertext read ahead past the last record
# (unread bytes of rbuf from offset roff).
@dataclass(frozen=True)
class AcrTls__TLSConnMeta:
    update_owed: bool
    cipher: int
    alpn: str
    peer_cert: str
    rbuf: str
    roff: int

# Opaque application traffic state; use only the latest returned state for each socket. It keeps
# both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
# interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
# The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
# ahead in the metadata. lib/acr_grpc_tls.aln splits a connection without its metadata, which lib/acr_grpc.aln does
# right after the handshake; a split after acr-tls-read would drop read-ahead and fail closed on the next record.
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
# client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
@dataclass(frozen=True)
class AcrTls__TLSServerCfg:
    chain: list[str]
    key: str
    key_kind: str
    alpn: list[str]
    client_roots: list[X509certificate]
    require_client: bool
    cipher_pref: int

# Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
# local
# !caps: !io
def acr_tls__tls_write_enc(fd: int, key: str, iv: str, seq: Word64, ct: int, body: str) -> int | None:
    if ((not al_truthy(tls_seq_ok(seq))) or (al_len(body) > 16384)):
        return None
    else:
        inner = (body + bytes_byte(ct))
        aad = tls_header(23, al_wrap((al_len(inner) + 16)))
        encrypted = acr_tls__tls_aead_encrypt(key, tls_nonce(iv, seq), aad, inner)
        return acr_tcp_write(fd, (aad + encrypted), 10000)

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

# Read one handshake fragment under the current traffic keys (empty key means plaintext).
# When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
# local
# !caps: !io
def acr_tls__tls_read_hs_fragment(fd: int, deadline: int, key: str, iv: str, seq: Word64, allow_ccs: bool) -> P:
    rec = tls_read_record(fd, deadline)
    if (rec is None):
        result = None
    elif (al_truthy(allow_ccs) and al_truthy(tls_dummy_ccs(rec))):
        result = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, None)
    elif al_equal(key, ""):
        if al_num_eq(al_at(rec, 0), 22):
            result = cons(seq, al_at(rec, 2))
        else:
            result = None
    else:
        dec = acr_tls__tls_decrypt_record(rec, key, iv, seq)
        if ((not (dec is None)) and al_num_eq(head(dec), 22)):
            result = cons(tls_seq_next(seq), tail(dec))
        else:
            result = None
    assert al_truthy(pair(word64, str)), "ensures"
    return result

# Gather a known-length handshake body, copying all fragments only once at completion.
# Disallows interleaved CCS records mid-message.
# local
# !caps: !io
def acr_tls__tls_gather_hs(fd: int, deadline: int, key: str, iv: str, seq: Word64, want: int, acc: list[str]) -> Tlshandshake | None:
    part = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, None)
    if (part is None):
        return None
    else:
        seq_2 = head(part)
        body = tail(part)
        n = al_len(body)
        if (n < want):
            return acr_tls__tls_gather_hs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc))
        else:
            return [bytes_concat(reverse(cons(al_sub(body, 0, want), acc))), al_sub(body, want, n), seq_2]

# Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
# Only allows a single dummy CCS before the first byte of the expected message.
# local
# !caps: !io
def acr_tls__tls_read_hs(fd: int, deadline: int, key: str, iv: str, seq: Word64, buf: str, expected_type: int, allow_ccs: bool) -> Tlshandshake | None:
    n = al_len(buf)
    if ((n > 0) and (not al_truthy(tls_hs_type_ok(al_at(buf, 0), expected_type)))):
        return None
    elif (n < 4):
        part = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, (al_bool(al_num_eq(n, 0)) if al_truthy(allow_ccs) else None))
        if (part is None):
            return None
        else:
            return acr_tls__tls_read_hs(fd, deadline, key, iv, head(part), (buf + tail(part)), expected_type, None)
    else:
        end = al_wrap((4 + u24_be_at(buf, 1)))
        if (end > 262144):
            return None
        elif (n >= end):
            return [al_sub(buf, 0, end), al_sub(buf, end, n), seq]
        else:
            return acr_tls__tls_gather_hs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf])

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

# Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
# local
def acr_tls__tls_shared_secret(priv: str, peer: str) -> str | None:
    shared = acr_tls__x25519_scalarmult(priv, peer)
    if al_truthy(bytes_ct_eq(shared, zero_key())):
        return None
    else:
        return shared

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
                                                                                                        (x509_self_check() if al_truthy(acr_tls__tls_aes_alpn_self_check()) else None)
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

# Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
# ECDSA-P256-SHA256; nil when the signing key is unusable.
# local
def acr_tls__tls_build_cv(key: str, kind: str, th: str, client: bool) -> str | None:
    ctx = tls_cv_context(th, client)
    sig = (acr_tls__ecdsa_p256_sign(key, ctx) if al_eq(kind, sym("p256")) else (acr_tls__ed25519_sign(key, ctx) if al_num_eq(al_len(key), 32) else (acr_tls__ed_sign_core(al_sub(key, 0, 32), al_sub(key, 32, 64), ctx) if al_num_eq(al_len(key), 64) else None)))
    if (sig is None):
        return None
    else:
        body = (bytes_u16_be(tls_key_scheme(kind)) + bytes_u16_be(al_len(sig)) + sig)
        return (bytes_byte(15) + bytes_u24_be(al_len(body)) + body)

# Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
# Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
# timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_connect_impl(host: str, port: int, cfg: Tlsclientcfg, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (al_truthy(tlsclientcfg_require_ca(cfg)) and
        ((not al_truthy(https_wire_atom_p(tlsclientcfg_sni(cfg)))) or
            al_equal(tlsclientcfg_ca_pem(cfg), "") or
            (x509_parse_roots(acr_tls__acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None) is None))):
        return None
    else:
        deadline = tls_deadline(timeout_ms)
        fd = acr_tcp_connect(host, port, timeout_ms)
        if (fd is None):
            return None
        else:
            rnd = random32_pair()
            priv = head(rnd)
            pub = acr_tls__x25519_base(priv)
            ch = tls_build_client_hello(
                tail(rnd),
                pub,
                tlsclientcfg_sni(cfg),
                tlsclientcfg_ciphers(cfg),
                tlsclientcfg_alpn(cfg)
            )
            wr = tls_write_record(fd, 22, ch)
            rec = (
                None
                if (wr is None)
                else acr_tls__tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 2, None)
            )
            if ((rec is None) or (not al_equal(al_at(rec, 1), ""))):
                return tls_abort(fd)
            else:
                sh = al_at(rec, 0)
                parsed = tls_parse_server_hello(sh, tlsclientcfg_ciphers(cfg))
                if (parsed is None):
                    return tls_abort(fd)
                else:
                    shared = acr_tls__tls_shared_secret(priv, tail(parsed))
                    cipher = head(parsed)
                    if (shared is None):
                        return tls_abort(fd)
                    else:
                        tr = (ch + sh)
                        hk = tls13_derive_hs_secrets(shared, sha256(tr), tls_cipher_key_len(cipher))
                        return acr_tls__tls_client_process_hs(fd, hk, tr, cfg, deadline, cipher)

# Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
# Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__tls_connect_impl(host, port, tls_client_cfg(host, expected_pub, "", None), timeout_ms)

# Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
# Use acr-tls-connect-pinned when authenticating a specific server identity.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect(host: str, port: int, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_connect_impl(host, port, tls_client_cfg(host, "", "", None), timeout_ms)

# Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
# Always fails closed when the CA bundle is empty or contains no usable trust anchors.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_ca(host: str, port: int, sni: str, ca_pem_or_path: str) -> AcrTls__TLSConnection | None:
    if (not al_truthy(https_wire_atom_p(sni))):
        return None
    else:
        pem = x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, True), 15000)

# Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
# sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
# ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
# Invalid options return nil before connecting.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_opts(host: str, port: int, sni: str, opts: dict[str, str]) -> AcrTls__TLSConnection | None:
    ca_arg = al_map_get_or(opts, sym("ca-pem"), "")
    pin = al_map_get_or(opts, sym("pin"), "")
    alpn_s = al_map_get_or(opts, sym("alpn"), "")
    suites = tls_client_suites(al_map_get_or(opts, sym("cipher-pref"), ""))
    timeout = tls_opt_ms(opts, sym("timeout-ms"), 15000)
    ident = tls_client_identity(opts)
    if ((suites is None) or
        (ident is None) or
        (timeout < 0) or
        (not al_truthy(tls_alpn_csv_ok(alpn_s, 0))) or
        (not (al_equal(pin, "") or al_num_eq(al_len(pin), 32))) or
        ((not al_equal(ca_arg, "")) and (not al_truthy(https_wire_atom_p(sni))))):
        return None
    else:
        pem = ("" if al_equal(ca_arg, "") else x509_load_ca_argument(ca_arg))
        has_id = al_bool((not al_eq(head(head(ident)), sym("none"))))
        cfg = make_tlsclientcfg(
            sni,
            pin,
            pem,
            al_bool((not al_equal(ca_arg, ""))),
            suites,
            tls_alpn_csv(alpn_s, 0, None),
            (tail(ident) if al_truthy(has_id) else None),
            (tail(head(ident)) if al_truthy(has_id) else ""),
            (head(head(ident)) if al_truthy(has_id) else sym("none"))
        )
        return acr_tls__tls_connect_impl(host, port, cfg, timeout)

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
                                        x509pathres_ok(acr_tls__x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, None, x509_max_sig_checks()))
                                        if al_truthy(x509_endpoint_match(
                                            hostname,
                                            x509certificate_san_dns_names(leaf),
                                            x509certificate_san_ip_names(leaf),
                                            x509certificate_common_name(leaf),
                                            x509certificate_san_present(leaf)
                                        ))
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

# Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
# context when client is true (mTLS) and the server context otherwise.
# local
def acr_tls__tls_verify_cv(msg: str, cert_pub: X509publickey, transcript: str, client: bool) -> bool:
    if (al_len(msg) < 8):
        return None
    else:
        scheme = u16_be_at(msg, 4)
        sig_len = u16_be_at(msg, 6)
        if (not al_num_eq(al_len(msg), al_wrap((8 + sig_len)))):
            return None
        else:
            sig = al_sub(msg, 8, al_wrap((8 + sig_len)))
            ctx = tls_cv_context(sha256(transcript), client)
            if (al_num_eq(scheme, 2055) and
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
def acr_tls__tls_client_flight(fd: int, hk: dict[str, str], tr: str, cfg: Tlsclientcfg, deadline: int, expected: int, seq: Word64, buf: str, pub: X509publickey, cipher: int, alpn: str, creq: str, peer: str) -> AcrTls__TLSConnection | None:
    allow_ccs = (
        al_bool(al_num_eq(expected, 8)) and
        (
            al_bool(al_num_eq(word64_hi(seq), 0)) and
            (al_bool(al_num_eq(word64_lo(seq), 0)) and al_equal(buf, ""))
        )
    )
    part = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs)
    if (part is None):
        return tls_abort(fd)
    else:
        msg = al_at(part, 0)
        rest = al_at(part, 1)
        next = al_at(part, 2)
        if al_num_eq(expected, 8):
            ext = tls_ext_at(msg, 4)
            sel = (None if (ext is None) else tls_ee_alpn(ext, tlsclientcfg_alpn(cfg)))
            if (sel is None):
                return tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 1311, next, rest, pub, cipher, sel, creq, peer)
        elif al_num_eq(al_at(msg, 0), 13):
            algs = tls_parse_cert_request(msg)
            if (algs is None):
                return tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 11, next, rest, pub, cipher, alpn, algs, peer)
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
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 15, next, rest, key, cipher, alpn, creq, head(ders))
        elif al_num_eq(expected, 15):
            if al_truthy(acr_tls__tls_verify_cv(msg, pub, tr, None)):
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 20, next, rest, pub, cipher, alpn, creq, peer)
            else:
                return tls_abort(fd)
        elif al_num_eq(expected, 20):
            if (al_equal(rest, "") and al_truthy(tls_finished_ok(msg, hk.get(sym("s-hs")), sha256(tr)))):
                return acr_tls__tls_client_send_finished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer)
            else:
                return tls_abort(fd)
        else:
            return tls_abort(fd)

# Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_process_hs(fd: int, hk: dict[str, str], tr: str, cfg: Tlsclientcfg, deadline: int, cipher: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_client_flight(fd, hk, tr, cfg, deadline, 8, tls_seq_zero(), "", make_x509publickey(sym("none"), "", 0), cipher, "", "", "")

# Install application traffic keys and secrets only after the expected Finished is verified.
# local
def acr_tls__tls_app_connection(fd: int, ak: dict[str, str], client: bool, cipher: int, alpn: str, peer: str) -> AcrTls__TLSConnection:
    return acr_tls__make_tlsconnection(
        fd,
        client,
        ak.get(sym("c-key")),
        ak.get(sym("c-iv")),
        ak.get(sym("s-key")),
        ak.get(sym("s-iv")),
        tls_seq_zero(),
        tls_seq_zero(),
        ak.get(sym("c-ap")),
        ak.get(sym("s-ap")),
        acr_tls__make_tlsconnmeta(None, cipher, alpn, peer, "", 0)
    )

# Send the client's second flight, then install application keys derived from the transcript through
# server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
# configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
# local
# !caps: !io
def acr_tls__tls_client_send_finished(fd: int, hk: dict[str, str], cfg: Tlsclientcfg, tr: str, cipher: int, alpn: str, creq: str, peer: str) -> AcrTls__TLSConnection | None:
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
    tr2 = (tr + cert_msg)
    cv = (
        acr_tls__tls_build_cv(tlsclientcfg_key(cfg), kind, sha256(tr2), True)
        if al_truthy(use_cert)
        else ""
    )
    if (cv is None):
        return tls_abort(fd)
    else:
        ck = hk.get(sym("c-key"))
        civ = hk.get(sym("c-iv"))
        fin = tls_build_finished(hk.get(sym("c-hs")), sha256((tr2 + cv)))
        s1 = acr_tls__tls_write_hs(fd, ck, civ, tls_seq_zero(), cert_msg, 0)
        s2 = (None if (s1 is None) else acr_tls__tls_write_hs(fd, ck, civ, s1, cv, 0))
        s3 = (None if (s2 is None) else acr_tls__tls_write_hs(fd, ck, civ, s2, fin, 0))
        if (s3 is None):
            return tls_abort(fd)
        else:
            return acr_tls__tls_app_connection(fd, tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), tls_cipher_key_len(cipher)), True, cipher, alpn, peer)

# Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
# local
def acr_tls__tls_server_cfg(cert_der: str, seed: str) -> AcrTls__TLSServerCfg:
    return acr_tls__make_tlsservercfg([cert_der], seed, sym("ed25519"), None, None, None, 0)

# Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
# timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept(lfd: int, cert_der: str, priv_seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    fd = acr_tcp_accept(lfd, timeout_ms)
    if (fd is None):
        return None
    else:
        return acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))

# Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
# 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
# ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
# CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
# clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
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
# client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
# acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_server_cfg_opts(cert_der: str, key: str, opts: dict[str, str]) -> AcrTls__TLSServerCfg | None:
    kind_s = al_map_get_or(opts, sym("key-kind"), "ed25519")
    kind = (sym("p256") if al_equal(kind_s, "p256") else (sym("ed25519") if al_equal(kind_s, "ed25519") else sym("none")))
    alpn_s = al_map_get_or(opts, sym("alpn"), "")
    ca_arg = al_map_get_or(opts, sym("client-ca-pem"), "")
    roots = (
        None
        if al_equal(ca_arg, "")
        else x509_parse_roots(acr_tls__acr_tls_parse_pem(x509_load_ca_argument(ca_arg)), None)
    )
    required = tls_opt_flag(opts, sym("require-client-cert"))
    pref = tls_server_suite(al_map_get_or(opts, sym("cipher-pref"), ""))
    timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000)
    if (al_eq(kind, sym("none")) or
        (not al_num_eq(al_len(key), 32)) or
        (al_eq(kind, sym("p256")) and (not al_truthy(p256_scalar_ok(key)))) or
        al_equal(cert_der, "") or
        (not al_truthy(tls_alpn_csv_ok(alpn_s, 0))) or
        (pref < 0) or
        (timeout < 0) or
        ((not al_equal(ca_arg, "")) and (roots is None)) or
        (al_truthy(required) and (roots is None))):
        return None
    else:
        return acr_tls__make_tlsservercfg(
            [cert_der],
            ((key + acr_tls__ed25519_pubkey(key)) if al_eq(kind, sym("ed25519")) else key),
            kind,
            tls_alpn_csv(alpn_s, 0, None),
            roots,
            required,
            pref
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
# timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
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

# Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
# supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hs(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int) -> AcrTls__TLSConnection | None:
    rec = acr_tls__tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, None)
    if ((rec is None) or
        (not al_equal(al_at(rec, 1), "")) or
        (al_len(tls_build_cert(acr_tls__tlsservercfg_chain(cfg))) > 262144) or
        (not al_truthy(acr_tls__tls_server_key_ok(cfg)))):
        return tls_abort(fd)
    else:
        ch = al_at(rec, 0)
        hello = tls_parse_client_hello(ch)
        if (hello is None):
            return tls_abort(fd)
        else:
            cipher = acr_tls__tls_server_pick(hello, cfg)
            if al_num_eq(cipher, 0):
                return tls_abort(fd)
            elif al_equal(al_at(hello, 0), ""):
                return acr_tls__tls_server_retry(fd, cfg, deadline, ch, hello, cipher)
            else:
                return acr_tls__tls_server_hello(fd, cfg, deadline, ch, hello, cipher, None)

# Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
# X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_retry(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, ch1: str, hello1: Tlshello, cipher: int) -> AcrTls__TLSConnection | None:
    sid = al_at(hello1, 1)
    hrr = tls_build_hrr(sid, cipher)
    sent = (
        al_bool((not (tls_write_record(fd, 22, hrr) is None))) and
        (al_equal(sid, "") or al_bool((not (tls_write_record(fd, 20, bytes_byte(1)) is None))))
    )
    rec = (
        acr_tls__tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, True)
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
        elif (al_equal(al_at(hello, 0), "") or
            (not al_equal(al_at(hello, 1), sid)) or
            al_num_eq(acr_tls__tls_server_pick(hello, cfg), 0) or
            (not al_truthy(i64_member(cipher, al_at(hello, 2))))):
            return tls_abort(fd)
        else:
            return acr_tls__tls_server_hello(fd, cfg, deadline, (bytes_byte(254) + bytes_u24_be(32) + sha256(ch1) + hrr + ch2), hello, cipher, True)

# Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
# retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hello(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, prefix: str, hello: Tlshello, cipher: int, ccs_sent: bool) -> AcrTls__TLSConnection | None:
    rnd = random32_pair()
    priv = head(rnd)
    shared = acr_tls__tls_shared_secret(priv, al_at(hello, 0))
    sid = al_at(hello, 1)
    if (shared is None):
        return tls_abort(fd)
    else:
        sh = tls_build_server_hello(tail(rnd), acr_tls__x25519_base(priv), sid, cipher)
        tr = (prefix + sh)
        hk = tls13_derive_hs_secrets(shared, sha256(tr), tls_cipher_key_len(cipher))
        if ((tls_write_record(fd, 22, sh) is None) or
            ((not al_truthy(ccs_sent)) and
                (not al_equal(sid, "")) and
                (tls_write_record(fd, 20, bytes_byte(1)) is None))):
            return tls_abort(fd)
        else:
            return acr_tls__tls_server_send_flight(fd, cfg, hk, tr, deadline, cipher, tls_alpn_select(acr_tls__tlsservercfg_alpn(cfg), al_at(hello, 3)))

# Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
# CertificateVerify and Finished, splitting large messages without resetting their sequence number.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_send_flight(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
    sk = hk.get(sym("s-key"))
    iv = hk.get(sym("s-iv"))
    ee = tls_build_ee(alpn)
    cr = ("" if (acr_tls__tlsservercfg_client_roots(cfg) is None) else tls_build_cert_request())
    cert = tls_build_cert(acr_tls__tlsservercfg_chain(cfg))
    tr_2 = (tr + ee + cr + cert)
    cv = acr_tls__tls_build_cv(acr_tls__tlsservercfg_key(cfg), acr_tls__tlsservercfg_key_kind(cfg), sha256(tr_2), None)
    if (cv is None):
        return tls_abort(fd)
    else:
        tr_3 = (tr_2 + cv)
        fin = tls_build_finished(hk.get(sym("s-hs")), sha256(tr_3))
        seq = acr_tls__tls_write_hs(fd, sk, iv, tls_seq_zero(), ee, 0)
        seq_2 = (None if (seq is None) else acr_tls__tls_write_hs(fd, sk, iv, seq, cr, 0))
        seq_3 = (None if (seq_2 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_2, cert, 0))
        seq_4 = (None if (seq_3 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_3, cv, 0))
        seq_5 = (None if (seq_4 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_4, fin, 0))
        if (seq_5 is None):
            return tls_abort(fd)
        else:
            return acr_tls__tls_server_read_fin(fd, cfg, hk, (tr_3 + fin), deadline, cipher, alpn)

# Read the client's second flight. Without client authentication only Finished is expected; otherwise
# Certificate comes first, and an empty one is accepted only when a client certificate is optional.
# tr runs through server Finished and keys the application secrets.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_read_fin(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
    if (acr_tls__tlsservercfg_client_roots(cfg) is None):
        return acr_tls__tls_server_client_fin(fd, hk, tr, tr, deadline, tls_seq_zero(), "", True, cipher, alpn, "")
    else:
        cm = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tls_seq_zero(), "", 11, True)
        if (cm is None):
            return tls_abort(fd)
        elif al_truthy(tls_empty_cert_msg(al_at(cm, 0))):
            if al_truthy(acr_tls__tlsservercfg_require_client(cfg)):
                return tls_abort(fd)
            else:
                return acr_tls__tls_server_client_fin(fd, hk, tr, (tr + al_at(cm, 0)), deadline, al_at(cm, 2), al_at(cm, 1), None, cipher, alpn, "")
        else:
            return acr_tls__tls_server_client_cert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)

# Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
# CertificateVerify must sign the transcript through that Certificate with the client context.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_client_cert(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cm: Tlshandshake, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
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
        cv = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2), al_at(cm, 1), 15, None)
        if ((cv is None) or
            (not al_truthy(acr_tls__tls_verify_cv(al_at(cv, 0), x509certificate_public_key(head(chain)), tr2, True)))):
            return tls_abort(fd)
        else:
            return acr_tls__tls_server_client_fin(fd, hk, tr, (tr2 + al_at(cv, 0)), deadline, al_at(cv, 2), al_at(cv, 1), None, cipher, alpn, head(ders))

# Verify the reassembled client Finished over ftr (the transcript through the client's last message),
# then derive application keys from tr (through server Finished).
# local
# !caps: !io
def acr_tls__tls_server_client_fin(fd: int, hk: dict[str, str], tr: str, ftr: str, deadline: int, seq: Word64, buf: str, allow_ccs: bool, cipher: int, alpn: str, peer: str) -> AcrTls__TLSConnection | None:
    fin = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20, allow_ccs)
    if ((not (fin is None)) and
        al_equal(al_at(fin, 1), "") and
        al_truthy(tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), sha256(ftr)))):
        return acr_tls__tls_app_connection(fd, tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), tls_cipher_key_len(cipher)), None, cipher, alpn, peer)
    else:
        return tls_abort(fd)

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

# RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
# sequence at zero, and record whether this side now owes the peer a KeyUpdate.
# local
def acr_tls__tls_rotate(c: AcrTls__TLSConnection, client_dir: bool, owed: bool) -> AcrTls__TLSConnection:
    next = acr_tls__hkdf_expand_label((
        acr_tls__tlsconnection_c_secret(c)
        if al_truthy(client_dir)
        else acr_tls__tlsconnection_s_secret(c)
    ), "traffic upd", "", 32)
    return acr_tls__tls_set_dir(c, client_dir, next, acr_tls__hkdf_expand_label(next, "key", "", tls_cipher_key_len(acr_tls__acr_tls_cipher(c))), acr_tls__hkdf_expand_label(next, "iv", "", 12), tls_seq_zero(), owed)

# This endpoint's write sequence (the client direction for a client).
# local
def acr_tls__tls_write_seq(c: AcrTls__TLSConnection) -> Word64:
    if al_truthy(acr_tls__tlsconnection_client(c)):
        return acr_tls__tlsconnection_c_seq(c)
    else:
        return acr_tls__tlsconnection_s_seq(c)

# Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
# local
# !caps: !io
def acr_tls__tls_send_key_update(c: AcrTls__TLSConnection, request: bool) -> AcrTls__TLSConnection | None:
    client = acr_tls__tlsconnection_client(c)
    seq = acr_tls__tls_write_seq(c)
    if ((not al_truthy(tls_seq_ok(seq))) or
        (acr_tls__tls_write_enc(acr_tls__tlsconnection_fd(c), (acr_tls__tlsconnection_c_key(c) if al_truthy(client) else acr_tls__tlsconnection_s_key(c)), (acr_tls__tlsconnection_c_iv(c) if al_truthy(client) else acr_tls__tlsconnection_s_iv(c)), seq, 22, (bytes_byte(24) + bytes_u24_be(1) + bytes_byte((1 if al_truthy(request) else 0)))) is None)):
        return None
    else:
        return acr_tls__tls_rotate(c, client, None)

# Write application records without wrapping or resetting the current key's sequence.
# local
# !caps: !io
def acr_tls__tls_write_loop(conn: AcrTls__TLSConnection, key: str, iv: str, data: str, off: int, seq: Word64) -> AcrTls__TLSConnection | None:
    if (off >= al_len(data)):
        return acr_tls__tls_update_seq(conn, acr_tls__tlsconnection_client(conn), seq)
    else:
        fd = acr_tls__tlsconnection_fd(conn)
        end = tls_chunk_end(data, off)
        wr = acr_tls__tls_write_enc(fd, key, iv, seq, 23, al_sub(data, off, end))
        if (wr is None):
            return tls_abort(fd)
        else:
            return acr_tls__tls_write_loop(conn, key, iv, data, end, tls_seq_next(seq))

# Write application data, first sending any KeyUpdate the peer requested.
# Use only the returned state; nil is terminal and already closes the socket.
# !caps: !io
def acr_tls__acr_tls_write(conn: AcrTls__TLSConnection, data: str) -> AcrTls__TLSConnection | None:
    c = (
        acr_tls__tls_send_key_update(conn, None)
        if al_truthy(acr_tls__tls_update_owed(conn))
        else conn
    )
    if ((c is None) or (not al_truthy(tls_seq_ok(acr_tls__tls_write_seq(c))))):
        return tls_abort(acr_tls__tlsconnection_fd(conn))
    else:
        client = acr_tls__tlsconnection_client(c)
        return acr_tls__tls_write_loop(c, (acr_tls__tlsconnection_c_key(c) if al_truthy(client) else acr_tls__tlsconnection_s_key(c)), (acr_tls__tlsconnection_c_iv(c) if al_truthy(client) else acr_tls__tlsconnection_s_iv(c)), data, 0, acr_tls__tls_write_seq(c))

# Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
# Use only the returned state; nil is terminal and already closes the socket.
# !caps: !io
def acr_tls__acr_tls_key_update(conn: AcrTls__TLSConnection, request_peer: bool) -> AcrTls__TLSConnection | None:
    c = acr_tls__tls_send_key_update(conn, request_peer)
    if (c is None):
        return tls_abort(acr_tls__tlsconnection_fd(conn))
    else:
        return c

# Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
# with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
# this side owe its own KeyUpdate before its next application data.
# local
def acr_tls__tls_ph_apply(c: AcrTls__TLSConnection, msgs: list[str], aligned: bool) -> AcrTls__TLSConnection | None:
    if (msgs is None):
        return c
    else:
        m = head(msgs)
        if al_num_eq(al_at(m, 0), 4):
            if al_truthy(tls_ticket_ok(m)):
                return acr_tls__tls_ph_apply(c, tail(msgs), aligned)
            else:
                return None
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
# !caps: !io
def acr_tls__tls_read_loop[R](conn: AcrTls__TLSConnection, deadline: int, pend: list[str], have: int, want: int, budget: int) -> tuple[AcrTls__TLSConnection, R] | None:
    client = acr_tls__tlsconnection_client(conn)
    seq = (
        acr_tls__tlsconnection_s_seq(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_c_seq(conn)
    )
    if ((budget <= 0) or (not al_truthy(tls_seq_ok(seq)))):
        return None
    else:
        m = acr_tls__tlsconnection_meta(conn)
        rr = acr_tls__tls_buf_record(acr_tls__tlsconnection_fd(conn), acr_tls__tlsconnmeta_rbuf(m), acr_tls__tlsconnmeta_roff(m), deadline)
        rec = (None if (rr is None) else al_at(rr, 0))
        dec = (
            None
            if (rec is None)
            else acr_tls__tls_decrypt_record(rec, (
                acr_tls__tlsconnection_s_key(conn)
                if al_truthy(client)
                else acr_tls__tlsconnection_c_key(conn)
            ), (acr_tls__tlsconnection_s_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_c_iv(conn)), seq)
        )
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
                    c2 = acr_tls__tls_ph_apply(next, al_at(sp, 0), al_bool(al_num_eq(al_at(sp, 2), 0)))
                    if (c2 is None):
                        return None
                    else:
                        return acr_tls__tls_read_loop(c2, deadline, al_at(sp, 1), al_at(sp, 2), al_at(sp, 3), al_wrap((budget - 1)))
            elif (not al_num_eq(have, 0)):
                return None
            elif (al_num_eq(ct, 23) or
                (al_num_eq(ct, 21) and
                    al_num_eq(al_len(body), 2) and
                    al_num_eq(al_at(body, 0), 1) and
                    al_num_eq(al_at(body, 1), 0))):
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
        acr_tls__make_tlsconnmeta(None, 4867, "", "", "", 0)
    )
    ku = (bytes_byte(24) + bytes_u24_be(1) + bytes_byte(1))
    nst = (bytes_byte(4) + bytes_u24_be(15) + bytes_u32_be(3600) + bytes_u32_be(0) + bytes_byte(1) + "a" + bytes_u16_be(1) + "b" + bytes_u16_be(0))
    both = tls_ph_split((nst + ku), 0, None, 0, -1, None, True)
    rot = (
        None
        if (both is None)
        else acr_tls__tls_ph_apply(conn, al_at(both, 0), al_bool(al_num_eq(al_at(both, 2), 0)))
    )
    half = tls_ph_split(al_sub(ku, 0, 2), 0, None, 0, -1, None, True)
    rest = (
        None
        if (half is None)
        else tls_ph_split(al_sub(ku, 2, 5), 0, al_at(half, 1), al_at(half, 2), al_at(half, 3), None, True)
    )
    late = tls_ph_split((ku + nst), 0, None, 0, -1, None, True)
    return (
        (
            (
                al_equal(acr_tls__tlsconnection_s_secret(rot), acr_tls__hkdf_expand_label(sec, "traffic upd", "", 32)) and
                (
                    al_equal(word64_be(acr_tls__tlsconnection_s_seq(rot)), word64_be(tls_seq_zero())) and
                    (
                        al_equal(acr_tls__tlsconnection_c_secret(rot), sec) and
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
                                                        al_bool((acr_tls__tls_ph_apply(conn, al_at(late, 0), True) is None)) and
                                                        (
                                                            al_bool((acr_tls__tls_ph_apply(conn, [(bytes_byte(24) + bytes_u24_be(1) + bytes_byte(2))], True) is None)) and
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
            if al_truthy(acr_tls__tls_update_owed(rot))
            else None
        )
        if (not (rot is None))
        else None
    )

# Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
# timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
# !caps: !io
def acr_tls__acr_tls_read[R](conn: AcrTls__TLSConnection, timeout_ms: int) -> tuple[AcrTls__TLSConnection, R] | None:
    return acr_tls__tls_read_loop(conn, tls_deadline(timeout_ms), None, 0, -1, 32)

# Send close_notify when the write sequence is still usable but keep the socket open, so a server can drain
# pipelined input before closing (RFC 9112 9.6). Returns whether the alert was written; conn is spent either way.
# !caps: !io
def acr_tls__acr_tls_close_notify(conn: AcrTls__TLSConnection) -> bool:
    client = acr_tls__tlsconnection_client(conn)
    return al_bool((not (acr_tls__tls_write_enc(acr_tls__tlsconnection_fd(conn), (
        acr_tls__tlsconnection_c_key(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_s_key(conn)
    ), (acr_tls__tlsconnection_c_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_s_iv(conn)), acr_tls__tls_write_seq(conn), 21, bytes_u16_be(256)) is None)))

# Send close_notify when the write sequence is still usable, then release the socket once.
# !caps: !io
def acr_tls__acr_tls_close(conn: AcrTls__TLSConnection) -> bool:
    fd = acr_tls__tlsconnection_fd(conn)
    acr_tls__acr_tls_close_notify(conn)
    return acr_tcp_close(fd)

# Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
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

# Make HTTPS GET request (unpinned).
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

# Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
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

# Make HTTPS request (unpinned). Returns verified response body or nil.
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

