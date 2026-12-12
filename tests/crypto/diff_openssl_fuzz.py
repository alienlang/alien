#!/usr/bin/env python3
"""Differential fuzzer: Alien crypto + acr_tls vs OpenSSL 3.5.9 (libcrypto) & Python stdlib.

Python is used solely to call OpenSSL 3.x libcrypto via ctypes as an independent external oracle.
Generates 7,020 deterministic seeded test cases across 26 cryptographic operations and
verifies 0 mismatches across -O1, -O2, --gc-size 65536, and aarch64-linux (qemu-aarch64).
"""

import ctypes
import hashlib
import hmac
import mmap
import os
import random
import shutil
import struct
import subprocess
import sys
import tempfile
import time

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ALIEN_BIN = os.path.join(REPO_ROOT, "build", "alien")
DRIVER_SRC = os.path.join(REPO_ROOT, "tests", "crypto", "diff_crypto_driver.aln")
LIB_DIR = os.path.join(REPO_ROOT, "lib")

# ---------------------------------------------------------------------------
# OpenSSL 3.5.9 libcrypto ctypes oracle
# ---------------------------------------------------------------------------

try:
    libcrypto = ctypes.CDLL("libcrypto.so.3")
except OSError:
    print("[SKIP] diff_openssl_fuzz: libcrypto.so.3 not found")
    sys.exit(0)

c_void_p = ctypes.c_void_p
c_char_p = ctypes.c_char_p
c_int = ctypes.c_int
c_size_t = ctypes.c_size_t
c_uint = ctypes.c_uint

# EVP_CIPHER
libcrypto.EVP_CIPHER_CTX_new.restype = c_void_p
libcrypto.EVP_CIPHER_CTX_free.argtypes = [c_void_p]
libcrypto.EVP_aes_128_gcm.restype = c_void_p
libcrypto.EVP_aes_128_ecb.restype = c_void_p
libcrypto.EVP_aes_256_ecb.restype = c_void_p
libcrypto.EVP_chacha20.restype = c_void_p
libcrypto.EVP_chacha20_poly1305.restype = c_void_p
libcrypto.EVP_EncryptInit_ex.argtypes = [c_void_p, c_void_p, c_void_p, c_char_p, c_char_p]
libcrypto.EVP_EncryptInit_ex.restype = c_int
libcrypto.EVP_DecryptInit_ex.argtypes = [c_void_p, c_void_p, c_void_p, c_char_p, c_char_p]
libcrypto.EVP_DecryptInit_ex.restype = c_int
libcrypto.EVP_EncryptUpdate.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_int), c_char_p, c_int]
libcrypto.EVP_EncryptUpdate.restype = c_int
libcrypto.EVP_DecryptUpdate.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_int), c_char_p, c_int]
libcrypto.EVP_DecryptUpdate.restype = c_int
libcrypto.EVP_EncryptFinal_ex.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_int)]
libcrypto.EVP_EncryptFinal_ex.restype = c_int
libcrypto.EVP_DecryptFinal_ex.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_int)]
libcrypto.EVP_DecryptFinal_ex.restype = c_int
libcrypto.EVP_CIPHER_CTX_ctrl.argtypes = [c_void_p, c_int, c_int, c_void_p]
libcrypto.EVP_CIPHER_CTX_ctrl.restype = c_int

EVP_CTRL_AEAD_SET_IVLEN = 0x9
EVP_CTRL_AEAD_GET_TAG = 0x10
EVP_CTRL_AEAD_SET_TAG = 0x11

# EVP_MAC (Poly1305)
libcrypto.EVP_MAC_fetch.argtypes = [c_void_p, c_char_p, c_char_p]
libcrypto.EVP_MAC_fetch.restype = c_void_p
libcrypto.EVP_MAC_free.argtypes = [c_void_p]
libcrypto.EVP_MAC_CTX_new.argtypes = [c_void_p]
libcrypto.EVP_MAC_CTX_new.restype = c_void_p
libcrypto.EVP_MAC_CTX_free.argtypes = [c_void_p]
libcrypto.EVP_MAC_init.argtypes = [c_void_p, c_char_p, c_size_t, c_void_p]
libcrypto.EVP_MAC_init.restype = c_int
libcrypto.EVP_MAC_update.argtypes = [c_void_p, c_char_p, c_size_t]
libcrypto.EVP_MAC_update.restype = c_int
libcrypto.EVP_MAC_final.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_size_t), c_size_t]
libcrypto.EVP_MAC_final.restype = c_int

# EVP_PKEY (X25519, Ed25519)
EVP_PKEY_X25519 = 1034
EVP_PKEY_ED25519 = 1087

libcrypto.EVP_PKEY_new_raw_private_key.argtypes = [c_int, c_void_p, c_char_p, c_size_t]
libcrypto.EVP_PKEY_new_raw_private_key.restype = c_void_p
libcrypto.EVP_PKEY_new_raw_public_key.argtypes = [c_int, c_void_p, c_char_p, c_size_t]
libcrypto.EVP_PKEY_new_raw_public_key.restype = c_void_p
libcrypto.EVP_PKEY_get_raw_public_key.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_size_t)]
libcrypto.EVP_PKEY_get_raw_public_key.restype = c_int
libcrypto.EVP_PKEY_free.argtypes = [c_void_p]
libcrypto.EVP_PKEY_CTX_new.argtypes = [c_void_p, c_void_p]
libcrypto.EVP_PKEY_CTX_new.restype = c_void_p
libcrypto.EVP_PKEY_CTX_free.argtypes = [c_void_p]
libcrypto.EVP_PKEY_derive_init.argtypes = [c_void_p]
libcrypto.EVP_PKEY_derive_init.restype = c_int
libcrypto.EVP_PKEY_derive_set_peer.argtypes = [c_void_p, c_void_p]
libcrypto.EVP_PKEY_derive_set_peer.restype = c_int
libcrypto.EVP_PKEY_derive.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_size_t)]
libcrypto.EVP_PKEY_derive.restype = c_int

libcrypto.EVP_MD_CTX_new.restype = c_void_p
libcrypto.EVP_MD_CTX_free.argtypes = [c_void_p]
libcrypto.EVP_sha256.restype = c_void_p
libcrypto.EVP_DigestSignInit.argtypes = [c_void_p, ctypes.POINTER(c_void_p), c_void_p, c_void_p, c_void_p]
libcrypto.EVP_DigestSignInit.restype = c_int
libcrypto.EVP_DigestSign.argtypes = [c_void_p, c_char_p, ctypes.POINTER(c_size_t), c_char_p, c_size_t]
libcrypto.EVP_DigestSign.restype = c_int
libcrypto.EVP_DigestVerifyInit.argtypes = [c_void_p, ctypes.POINTER(c_void_p), c_void_p, c_void_p, c_void_p]
libcrypto.EVP_DigestVerifyInit.restype = c_int
libcrypto.EVP_DigestVerify.argtypes = [c_void_p, c_char_p, c_size_t, c_char_p, c_size_t]
libcrypto.EVP_DigestVerify.restype = c_int

# OSSL_PARAM_BLD + EVP_PKEY_fromdata for P-256
libcrypto.OSSL_PARAM_BLD_new.restype = c_void_p
libcrypto.OSSL_PARAM_BLD_free.argtypes = [c_void_p]
libcrypto.OSSL_PARAM_BLD_push_utf8_string.argtypes = [c_void_p, c_char_p, c_char_p, c_size_t]
libcrypto.OSSL_PARAM_BLD_push_utf8_string.restype = c_int
libcrypto.OSSL_PARAM_BLD_push_octet_string.argtypes = [c_void_p, c_char_p, c_char_p, c_size_t]
libcrypto.OSSL_PARAM_BLD_push_octet_string.restype = c_int
libcrypto.OSSL_PARAM_BLD_push_BN.argtypes = [c_void_p, c_char_p, c_void_p]
libcrypto.OSSL_PARAM_BLD_push_BN.restype = c_int
libcrypto.OSSL_PARAM_BLD_to_param.argtypes = [c_void_p]
libcrypto.OSSL_PARAM_BLD_to_param.restype = c_void_p
libcrypto.OSSL_PARAM_free.argtypes = [c_void_p]
libcrypto.BN_bin2bn.argtypes = [c_char_p, c_int, c_void_p]
libcrypto.BN_bin2bn.restype = c_void_p
libcrypto.BN_free.argtypes = [c_void_p]
libcrypto.EVP_PKEY_CTX_new_from_name.argtypes = [c_void_p, c_char_p, c_char_p]
libcrypto.EVP_PKEY_CTX_new_from_name.restype = c_void_p
libcrypto.EVP_PKEY_fromdata_init.argtypes = [c_void_p]
libcrypto.EVP_PKEY_fromdata_init.restype = c_int
libcrypto.EVP_PKEY_fromdata.argtypes = [c_void_p, ctypes.POINTER(c_void_p), c_int, c_void_p]
libcrypto.EVP_PKEY_fromdata.restype = c_int
libcrypto.EVP_PKEY_get_octet_string_param.argtypes = [c_void_p, c_char_p, c_char_p, c_size_t, ctypes.POINTER(c_size_t)]
libcrypto.EVP_PKEY_get_octet_string_param.restype = c_int

EVP_PKEY_PUBLIC_KEY = 0x86
EVP_PKEY_KEYPAIR = 0x87

POLY1305_MAC = libcrypto.EVP_MAC_fetch(None, b"POLY1305", None)
assert POLY1305_MAC, "Failed to fetch POLY1305 from libcrypto"


def ossl_aead_seal(cipher_fn, key: bytes, nonce: bytes, aad: bytes, pt: bytes) -> bytes:
    ctx = libcrypto.EVP_CIPHER_CTX_new()
    try:
        assert libcrypto.EVP_EncryptInit_ex(ctx, cipher_fn(), None, None, None) == 1
        assert libcrypto.EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_SET_IVLEN, len(nonce), None) == 1
        assert libcrypto.EVP_EncryptInit_ex(ctx, None, None, key, nonce) == 1
        outlen = c_int(0)
        if aad:
            assert libcrypto.EVP_EncryptUpdate(ctx, None, ctypes.byref(outlen), aad, len(aad)) == 1
        outbuf = ctypes.create_string_buffer(len(pt) + 32)
        if pt:
            assert libcrypto.EVP_EncryptUpdate(ctx, outbuf, ctypes.byref(outlen), pt, len(pt)) == 1
            ct = outbuf.raw[:outlen.value]
        else:
            ct = b""
        flen = c_int(0)
        assert libcrypto.EVP_EncryptFinal_ex(ctx, outbuf, ctypes.byref(flen)) == 1
        ct += outbuf.raw[:flen.value]
        tag = ctypes.create_string_buffer(16)
        assert libcrypto.EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_GET_TAG, 16, tag) == 1
        return ct + tag.raw
    finally:
        libcrypto.EVP_CIPHER_CTX_free(ctx)


def ossl_aes_ecb(key: bytes, block: bytes) -> bytes:
    cipher = libcrypto.EVP_aes_128_ecb() if len(key) == 16 else libcrypto.EVP_aes_256_ecb()
    ctx = libcrypto.EVP_CIPHER_CTX_new()
    try:
        assert libcrypto.EVP_EncryptInit_ex(ctx, cipher, None, key, None) == 1
        outbuf = ctypes.create_string_buffer(len(block) + 32)
        outlen = c_int(0)
        assert libcrypto.EVP_EncryptUpdate(ctx, outbuf, ctypes.byref(outlen), block, len(block)) == 1
        return outbuf.raw[:outlen.value]
    finally:
        libcrypto.EVP_CIPHER_CTX_free(ctx)


def ossl_aes_ctr32(key: bytes, nonce: bytes, ctr: int, data: bytes) -> bytes:
    """GCM-style GCTR keystream (inc32 on the low counter word) built from OpenSSL AES-ECB blocks."""
    out = bytearray()
    for off in range(0, len(data), 16):
        ks = ossl_aes_ecb(key, nonce + ctr.to_bytes(4, "big"))
        chunk = data[off:off + 16]
        out += bytes(a ^ b for a, b in zip(chunk, ks))
        ctr = (ctr + 1) & 0xFFFFFFFF
    return bytes(out)


def ossl_aead_open(cipher_fn, key: bytes, nonce: bytes, aad: bytes, ct_tag: bytes):
    if len(ct_tag) < 16:
        return None
    ct, tag = ct_tag[:-16], ct_tag[-16:]
    ctx = libcrypto.EVP_CIPHER_CTX_new()
    try:
        assert libcrypto.EVP_DecryptInit_ex(ctx, cipher_fn(), None, None, None) == 1
        assert libcrypto.EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_SET_IVLEN, len(nonce), None) == 1
        assert libcrypto.EVP_DecryptInit_ex(ctx, None, None, key, nonce) == 1
        outlen = c_int(0)
        if aad:
            assert libcrypto.EVP_DecryptUpdate(ctx, None, ctypes.byref(outlen), aad, len(aad)) == 1
        outbuf = ctypes.create_string_buffer(len(ct) + 32)
        if ct:
            if libcrypto.EVP_DecryptUpdate(ctx, outbuf, ctypes.byref(outlen), ct, len(ct)) != 1:
                return None
            pt = outbuf.raw[:outlen.value]
        else:
            pt = b""
        tagbuf = ctypes.create_string_buffer(tag, 16)
        assert libcrypto.EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_SET_TAG, 16, tagbuf) == 1
        flen = c_int(0)
        if libcrypto.EVP_DecryptFinal_ex(ctx, outbuf, ctypes.byref(flen)) != 1:
            return None
        return pt + outbuf.raw[:flen.value]
    finally:
        libcrypto.EVP_CIPHER_CTX_free(ctx)


def ossl_chacha20_xor(key: bytes, ctr: int, nonce: bytes, data: bytes) -> bytes:
    iv = ctr.to_bytes(4, "little") + nonce
    ctx = libcrypto.EVP_CIPHER_CTX_new()
    try:
        assert libcrypto.EVP_EncryptInit_ex(ctx, libcrypto.EVP_chacha20(), None, key, iv) == 1
        outbuf = ctypes.create_string_buffer(len(data) + 64)
        outlen = c_int(0)
        if data:
            assert libcrypto.EVP_EncryptUpdate(ctx, outbuf, ctypes.byref(outlen), data, len(data)) == 1
        return outbuf.raw[:outlen.value]
    finally:
        libcrypto.EVP_CIPHER_CTX_free(ctx)


def ossl_poly1305(key: bytes, msg: bytes) -> bytes:
    ctx = libcrypto.EVP_MAC_CTX_new(POLY1305_MAC)
    try:
        assert libcrypto.EVP_MAC_init(ctx, key, len(key), None) == 1
        if msg:
            assert libcrypto.EVP_MAC_update(ctx, msg, len(msg)) == 1
        out = ctypes.create_string_buffer(16)
        outlen = c_size_t(16)
        assert libcrypto.EVP_MAC_final(ctx, out, ctypes.byref(outlen), 16) == 1
        return out.raw[:outlen.value]
    finally:
        libcrypto.EVP_MAC_CTX_free(ctx)


def ossl_x25519_base(scalar: bytes) -> bytes:
    pk = libcrypto.EVP_PKEY_new_raw_private_key(EVP_PKEY_X25519, None, scalar, 32)
    assert pk
    try:
        out = ctypes.create_string_buffer(32)
        outlen = c_size_t(32)
        assert libcrypto.EVP_PKEY_get_raw_public_key(pk, out, ctypes.byref(outlen)) == 1
        return out.raw[:32]
    finally:
        libcrypto.EVP_PKEY_free(pk)


def ossl_x25519(scalar: bytes, u: bytes):
    pk = libcrypto.EVP_PKEY_new_raw_private_key(EVP_PKEY_X25519, None, scalar, 32)
    peer = libcrypto.EVP_PKEY_new_raw_public_key(EVP_PKEY_X25519, None, u, 32)
    ctx = libcrypto.EVP_PKEY_CTX_new(pk, None)
    try:
        if libcrypto.EVP_PKEY_derive_init(ctx) != 1:
            return None
        if libcrypto.EVP_PKEY_derive_set_peer(ctx, peer) != 1:
            return None
        out = ctypes.create_string_buffer(32)
        outlen = c_size_t(32)
        if libcrypto.EVP_PKEY_derive(ctx, out, ctypes.byref(outlen)) != 1:
            return None
        res = out.raw[:32]
        if res == b"\x00" * 32:
            return None
        return res
    finally:
        libcrypto.EVP_PKEY_CTX_free(ctx)
        libcrypto.EVP_PKEY_free(peer)
        libcrypto.EVP_PKEY_free(pk)


def ossl_ed25519_pub(seed: bytes) -> bytes:
    pk = libcrypto.EVP_PKEY_new_raw_private_key(EVP_PKEY_ED25519, None, seed, 32)
    assert pk
    try:
        out = ctypes.create_string_buffer(32)
        outlen = c_size_t(32)
        assert libcrypto.EVP_PKEY_get_raw_public_key(pk, out, ctypes.byref(outlen)) == 1
        return out.raw[:32]
    finally:
        libcrypto.EVP_PKEY_free(pk)


def ossl_ed25519_sign(seed: bytes, msg: bytes) -> bytes:
    pk = libcrypto.EVP_PKEY_new_raw_private_key(EVP_PKEY_ED25519, None, seed, 32)
    md = libcrypto.EVP_MD_CTX_new()
    try:
        assert libcrypto.EVP_DigestSignInit(md, None, None, None, pk) == 1
        sig = ctypes.create_string_buffer(64)
        siglen = c_size_t(64)
        assert libcrypto.EVP_DigestSign(md, sig, ctypes.byref(siglen), msg, len(msg)) == 1
        return sig.raw[:siglen.value]
    finally:
        libcrypto.EVP_MD_CTX_free(md)
        libcrypto.EVP_PKEY_free(pk)


def ossl_ed25519_verify(pub: bytes, msg: bytes, sig: bytes) -> bool:
    if len(pub) != 32 or len(sig) != 64:
        return False
    pk = libcrypto.EVP_PKEY_new_raw_public_key(EVP_PKEY_ED25519, None, pub, 32)
    if not pk:
        return False
    md = libcrypto.EVP_MD_CTX_new()
    try:
        if libcrypto.EVP_DigestVerifyInit(md, None, None, None, pk) != 1:
            return False
        return libcrypto.EVP_DigestVerify(md, sig, len(sig), msg, len(msg)) == 1
    finally:
        libcrypto.EVP_MD_CTX_free(md)
        libcrypto.EVP_PKEY_free(pk)


def hkdf_sha256_ref(salt: bytes, ikm: bytes, info: bytes, length: int):
    if length < 0 or length > 255 * 32:
        return None
    actual_salt = salt if salt else b"\x00" * 32
    prk = hmac.new(actual_salt, ikm, hashlib.sha256).digest()
    okm = bytearray()
    t = b""
    counter = 1
    while len(okm) < length:
        t = hmac.new(prk, t + info + bytes([counter]), hashlib.sha256).digest()
        okm.extend(t)
        counter += 1
    return bytes(okm[:length])


# Pure-Python P-256 curve arithmetic for computing pubkey from private scalar d
P256_P = 0xFFFFFFFF00000001000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFF
P256_A = (P256_P - 3) % P256_P
P256_N = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551
P256_GX = 0x6B17D1F2E12C4247F8BCE6E563A440F277037D812DEB33A0F4A13945D898C296
P256_GY = 0x4FE342E2FE1A7F9B8EE7EB4A7C0F9E162BCE33576B315ECECBB6406837BF51F5


def p256_add(p1, p2):
    if p1 is None:
        return p2
    if p2 is None:
        return p1
    x1, y1 = p1
    x2, y2 = p2
    if x1 == x2:
        if (y1 + y2) % P256_P == 0:
            return None
        lam = (3 * x1 * x1 + P256_A) * pow(2 * y1, P256_P - 2, P256_P) % P256_P
    else:
        lam = (y2 - y1) * pow(x2 - x1, P256_P - 2, P256_P) % P256_P
    x3 = (lam * lam - x1 - x2) % P256_P
    y3 = (lam * (x1 - x3) - y1) % P256_P
    return (x3, y3)


def p256_mul(k: int):
    res = None
    addend = (P256_GX, P256_GY)
    while k > 0:
        if k & 1:
            res = p256_add(res, addend)
        addend = p256_add(addend, addend)
        k >>= 1
    return res


def p256_pub_from_priv(priv: bytes):
    if len(priv) != 32:
        return None
    d = int.from_bytes(priv, "big")
    if d <= 0 or d >= P256_N:
        return None
    x, y = p256_mul(d)
    return b"\x04" + x.to_bytes(32, "big") + y.to_bytes(32, "big")


def ossl_p256_keypair(priv: bytes, pub: bytes):
    bld = libcrypto.OSSL_PARAM_BLD_new()
    bn = libcrypto.BN_bin2bn(priv, len(priv), None)
    pctx = libcrypto.EVP_PKEY_CTX_new_from_name(None, b"EC", None)
    try:
        assert libcrypto.OSSL_PARAM_BLD_push_utf8_string(bld, b"group", b"prime256v1", 0) == 1
        assert libcrypto.OSSL_PARAM_BLD_push_BN(bld, b"priv", bn) == 1
        assert libcrypto.OSSL_PARAM_BLD_push_octet_string(bld, b"pub", pub, len(pub)) == 1
        params = libcrypto.OSSL_PARAM_BLD_to_param(bld)
        try:
            assert libcrypto.EVP_PKEY_fromdata_init(pctx) == 1
            pkey = c_void_p(0)
            assert libcrypto.EVP_PKEY_fromdata(pctx, ctypes.byref(pkey), EVP_PKEY_KEYPAIR, params) == 1
            return pkey
        finally:
            libcrypto.OSSL_PARAM_free(params)
    finally:
        libcrypto.EVP_PKEY_CTX_free(pctx)
        libcrypto.BN_free(bn)
        libcrypto.OSSL_PARAM_BLD_free(bld)


def ossl_p256_pubkey(pub: bytes):
    bld = libcrypto.OSSL_PARAM_BLD_new()
    pctx = libcrypto.EVP_PKEY_CTX_new_from_name(None, b"EC", None)
    try:
        assert libcrypto.OSSL_PARAM_BLD_push_utf8_string(bld, b"group", b"prime256v1", 0) == 1
        assert libcrypto.OSSL_PARAM_BLD_push_octet_string(bld, b"pub", pub, len(pub)) == 1
        params = libcrypto.OSSL_PARAM_BLD_to_param(bld)
        try:
            assert libcrypto.EVP_PKEY_fromdata_init(pctx) == 1
            pkey = c_void_p(0)
            if libcrypto.EVP_PKEY_fromdata(pctx, ctypes.byref(pkey), EVP_PKEY_PUBLIC_KEY, params) != 1:
                return None
            return pkey
        finally:
            libcrypto.OSSL_PARAM_free(params)
    finally:
        libcrypto.EVP_PKEY_CTX_free(pctx)
        libcrypto.OSSL_PARAM_BLD_free(bld)


def ossl_p256_sign(priv: bytes, pub: bytes, msg: bytes) -> bytes:
    pkey = ossl_p256_keypair(priv, pub)
    md = libcrypto.EVP_MD_CTX_new()
    try:
        assert libcrypto.EVP_DigestSignInit(md, None, libcrypto.EVP_sha256(), None, pkey) == 1
        sig = ctypes.create_string_buffer(128)
        siglen = c_size_t(128)
        assert libcrypto.EVP_DigestSign(md, sig, ctypes.byref(siglen), msg, len(msg)) == 1
        return sig.raw[:siglen.value]
    finally:
        libcrypto.EVP_MD_CTX_free(md)
        libcrypto.EVP_PKEY_free(pkey)


def ossl_p256_verify(pub: bytes, msg: bytes, sig: bytes) -> bool:
    pkey = ossl_p256_pubkey(pub)
    if not pkey:
        return False
    md = libcrypto.EVP_MD_CTX_new()
    try:
        if libcrypto.EVP_DigestVerifyInit(md, None, libcrypto.EVP_sha256(), None, pkey) != 1:
            return False
        return libcrypto.EVP_DigestVerify(md, sig, len(sig), msg, len(msg)) == 1
    finally:
        libcrypto.EVP_MD_CTX_free(md)
        libcrypto.EVP_PKEY_free(pkey)


# ---------------------------------------------------------------------------
# Helpers & Test Case Generation (5,500+ deterministic seeded cases)
# ---------------------------------------------------------------------------

BOUNDARY_LENS = [0, 1, 15, 16, 17, 31, 32, 33, 55, 56, 63, 64, 65, 111, 112, 127, 128, 129, 256, 1024, 4096]
CURVE25519_P = (1 << 255) - 19
ED25519_L = (1 << 252) + 27742317777372353535851937790883648493

# Known X25519 low-order points (RFC 7748)
X25519_SMALL_ORDER = [
    b"\x00" * 32,
    b"\x01" + b"\x00" * 31,
    bytes.fromhex("e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b800"),
    bytes.fromhex("5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f1157"),
    bytes.fromhex("ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f"),
    bytes.fromhex("edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f"),
    bytes.fromhex("eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f"),
]

# Known Ed25519 torsion points (orders 1, 2, 4, 8)
ED25519_TORSION = [
    bytes.fromhex("0100000000000000000000000000000000000000000000000000000000000000"),
    bytes.fromhex("ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f"),
    bytes.fromhex("0000000000000000000000000000000000000000000000000000000000000000"),
    bytes.fromhex("c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a"),
]


def hex_tok(b: bytes) -> str:
    return b.hex() if b else "-"


def flip_bit(b: bytes, rng: random.Random) -> bytes:
    if not b:
        return b"\x01"
    arr = bytearray(b)
    pos = rng.randrange(len(arr))
    arr[pos] ^= 1 << rng.randrange(8)
    return bytes(arr)


def rand_bytes(rng: random.Random, n: int) -> bytes:
    return rng.getrandbits(n * 8).to_bytes(n, "little") if n > 0 else b""


def gen_rsa_fixtures(tmpdir: str, rng: random.Random):
    """Generate 2 real RSA-2048 keys + valid PSS-SHA256 & PKCS1-SHA256 signatures via openssl CLI."""
    fixtures = []
    for idx in range(2):
        key_pem = os.path.join(tmpdir, f"rsa_{idx}.pem")
        subprocess.run(
            [(shutil.which("openssl") or "/usr/bin/openssl"), "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", key_pem],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        mod_out = subprocess.check_output(
            [(shutil.which("openssl") or "/usr/bin/openssl"), "pkey", "-in", key_pem, "-text", "-noout"],
            stderr=subprocess.DEVNULL,
        ).decode("ascii")
        # Extract modulus hex bytes from openssl text output
        lines = mod_out.splitlines()
        mod_hex_parts = []
        in_mod = False
        for ln in lines:
            if ln.startswith("modulus:"):
                in_mod = True
                continue
            if in_mod:
                if ln.startswith(" ") or ln.startswith("\t"):
                    mod_hex_parts.append(ln.strip().replace(":", ""))
                else:
                    break
        mod_bytes = bytes.fromhex("".join(mod_hex_parts))
        if mod_bytes[0] == 0:
            mod_bytes = mod_bytes[1:]
        exp = 65537
        pss_sigs = []
        pkcs1_sigs = []
        for m_i in range(6):
            msg = rand_bytes(rng, [0, 1, 32, 64, 128, 500][m_i])
            msg_path = os.path.join(tmpdir, f"msg_{idx}_{m_i}.bin")
            sig_pss_path = os.path.join(tmpdir, f"sig_pss_{idx}_{m_i}.bin")
            sig_pk1_path = os.path.join(tmpdir, f"sig_pk1_{idx}_{m_i}.bin")
            with open(msg_path, "wb") as f:
                f.write(msg)
            subprocess.run(
                [
                    (shutil.which("openssl") or "/usr/bin/openssl"), "dgst", "-sha256", "-sign", key_pem,
                    "-sigopt", "rsa_padding_mode:pss", "-sigopt", "rsa_pss_saltlen:32",
                    "-out", sig_pss_path, msg_path,
                ],
                check=True,
                stderr=subprocess.DEVNULL,
            )
            subprocess.run(
                [(shutil.which("openssl") or "/usr/bin/openssl"), "dgst", "-sha256", "-sign", key_pem, "-out", sig_pk1_path, msg_path],
                check=True,
                stderr=subprocess.DEVNULL,
            )
            with open(sig_pss_path, "rb") as f:
                pss_sigs.append((msg, f.read()))
            with open(sig_pk1_path, "rb") as f:
                pkcs1_sigs.append((msg, f.read()))
        fixtures.append((mod_bytes, exp, pss_sigs, pkcs1_sigs))
    return fixtures


def build_corpus(tmpdir: str):
    """Build 5,500+ deterministic seeded test cases and their independent expected outputs."""
    rng = random.Random(0xA11E4C2026)
    lines = []
    # expected entries: ("EXACT", str) or ("P256_VERIFY", pub_bytes, msg_bytes)
    expected = []
    counts = {}

    def add(op: str, toks, exp):
        lines.append(" ".join([op] + toks))
        expected.append(exp)
        counts[op] = counts.get(op, 0) + 1

    # 1. sha256 (450 cases)
    for n in BOUNDARY_LENS:
        for pat in (b"\x00" * n, b"\xff" * n, rand_bytes(rng, n)):
            add("sha256", [hex_tok(pat)], ("EXACT", "OK " + hashlib.sha256(pat).hexdigest()))
    for _ in range(387):
        msg = rand_bytes(rng, rng.randint(0, 300))
        add("sha256", [hex_tok(msg)], ("EXACT", "OK " + hashlib.sha256(msg).hexdigest()))

    # 2. sha512 (450 cases)
    for n in BOUNDARY_LENS:
        for pat in (b"\x00" * n, b"\xff" * n, rand_bytes(rng, n)):
            add("sha512", [hex_tok(pat)], ("EXACT", "OK " + hashlib.sha512(pat).hexdigest()))
    for _ in range(387):
        msg = rand_bytes(rng, rng.randint(0, 300))
        add("sha512", [hex_tok(msg)], ("EXACT", "OK " + hashlib.sha512(msg).hexdigest()))

    # 3. hmac_sha256 (400 cases)
    for kl in [0, 1, 16, 31, 32, 33, 63, 64, 65, 128, 200]:
        for ml in [0, 1, 32, 55, 64, 128]:
            k = rand_bytes(rng, kl)
            m = rand_bytes(rng, ml)
            add("hmac_sha256", [hex_tok(k), hex_tok(m)], ("EXACT", "OK " + hmac.new(k, m, hashlib.sha256).hexdigest()))
    for _ in range(334):
        k = rand_bytes(rng, rng.randint(0, 140))
        m = rand_bytes(rng, rng.randint(0, 256))
        add("hmac_sha256", [hex_tok(k), hex_tok(m)], ("EXACT", "OK " + hmac.new(k, m, hashlib.sha256).hexdigest()))

    # 4. hmac_sha512 (400 cases)
    for kl in [0, 1, 32, 64, 127, 128, 129, 256]:
        for ml in [0, 1, 64, 111, 128, 256]:
            k = rand_bytes(rng, kl)
            m = rand_bytes(rng, ml)
            add("hmac_sha512", [hex_tok(k), hex_tok(m)], ("EXACT", "OK " + hmac.new(k, m, hashlib.sha512).hexdigest()))
    for _ in range(352):
        k = rand_bytes(rng, rng.randint(0, 200))
        m = rand_bytes(rng, rng.randint(0, 256))
        add("hmac_sha512", [hex_tok(k), hex_tok(m)], ("EXACT", "OK " + hmac.new(k, m, hashlib.sha512).hexdigest()))

    # 5. hkdf_sha256 (300 cases)
    for outlen in [0, 1, 16, 31, 32, 33, 64, 128, 255]:
        for sl in [0, 16, 32, 65]:
            salt = rand_bytes(rng, sl)
            ikm = rand_bytes(rng, rng.choice([0, 16, 32, 64]))
            info = rand_bytes(rng, rng.choice([0, 1, 32, 100]))
            ref = hkdf_sha256_ref(salt, ikm, info, outlen)
            add("hkdf_sha256", [hex_tok(salt), hex_tok(ikm), hex_tok(info), str(outlen)], ("EXACT", "OK " + hex_tok(ref)))
    for _ in range(260):
        salt = rand_bytes(rng, rng.randint(0, 64))
        ikm = rand_bytes(rng, rng.randint(0, 64))
        info = rand_bytes(rng, rng.randint(0, 64))
        outlen = rng.randint(0, 160)
        ref = hkdf_sha256_ref(salt, ikm, info, outlen)
        add("hkdf_sha256", [hex_tok(salt), hex_tok(ikm), hex_tok(info), str(outlen)], ("EXACT", "OK " + hex_tok(ref)))
    for bad_len in [-1, 255 * 32 + 1, 10000]:
        add("hkdf_sha256", [hex_tok(b"s"), hex_tok(b"i"), hex_tok(b"x"), str(bad_len)], ("EXACT", "ERR"))
    add("hkdf_sha256", ["-", "-", "-", "0"], ("EXACT", "OK -"))

    # 6. pbkdf2_sha256 (150 cases)
    for iters in [1, 2, 5, 16, 50]:
        for dklen in [1, 16, 31, 32, 33, 64]:
            pwd = rand_bytes(rng, rng.choice([0, 1, 16, 64, 80]))
            salt = rand_bytes(rng, rng.choice([0, 1, 16, 32, 64]))
            dk = hashlib.pbkdf2_hmac("sha256", pwd, salt, iters, dklen)
            add("pbkdf2_sha256", [hex_tok(pwd), hex_tok(salt), str(iters), str(dklen)], ("EXACT", "OK " + dk.hex()))
    for _ in range(116):
        pwd = rand_bytes(rng, rng.randint(0, 80))
        salt = rand_bytes(rng, rng.randint(0, 64))
        iters = rng.randint(1, 25)
        dklen = rng.randint(1, 64)
        dk = hashlib.pbkdf2_hmac("sha256", pwd, salt, iters, dklen)
        add("pbkdf2_sha256", [hex_tok(pwd), hex_tok(salt), str(iters), str(dklen)], ("EXACT", "OK " + dk.hex()))
    for bad_it, bad_dk in [(0, 32), (-1, 32), (1, 0), (1, -5)]:
        add("pbkdf2_sha256", ["61", "62", str(bad_it), str(bad_dk)], ("EXACT", "ERR"))

    # 7. chacha20_xor (400 cases)
    for n in BOUNDARY_LENS:
        for pat in (b"\x00" * n, b"\xff" * n, rand_bytes(rng, n)):
            key = rand_bytes(rng, 32)
            nonce = rand_bytes(rng, 12)
            ctr = rng.choice([0, 1, 2, 42, 0xFFFFFFF0])
            out = ossl_chacha20_xor(key, ctr, nonce, pat)
            add("chacha20_xor", [hex_tok(key), str(ctr), hex_tok(nonce), hex_tok(pat)], ("EXACT", "OK " + hex_tok(out)))
    for _ in range(337):
        key = rand_bytes(rng, 32)
        nonce = rand_bytes(rng, 12)
        ctr = rng.randint(0, 100000)
        data = rand_bytes(rng, rng.randint(0, 300))
        out = ossl_chacha20_xor(key, ctr, nonce, data)
        add("chacha20_xor", [hex_tok(key), str(ctr), hex_tok(nonce), hex_tok(data)], ("EXACT", "OK " + hex_tok(out)))

    # 8. poly1305 (400 cases)
    for n in BOUNDARY_LENS:
        for pat in (b"\x00" * n, b"\xff" * n, rand_bytes(rng, n)):
            key = rand_bytes(rng, 32)
            tag = ossl_poly1305(key, pat)
            add("poly1305", [hex_tok(key), hex_tok(pat)], ("EXACT", "OK " + tag.hex()))
    for _ in range(337):
        key = rng.choice([b"\x00" * 32, b"\xff" * 32, rand_bytes(rng, 32)])
        msg = rand_bytes(rng, rng.randint(0, 300))
        tag = ossl_poly1305(key, msg)
        add("poly1305", [hex_tok(key), hex_tok(msg)], ("EXACT", "OK " + tag.hex()))

    # 9 & 10. chacha20_poly1305_seal (400) & open (500)
    for n in BOUNDARY_LENS:
        key = rand_bytes(rng, 32)
        nonce = rand_bytes(rng, 12)
        aad = rand_bytes(rng, rng.choice([0, 1, 15, 16, 17, 64]))
        pt = rand_bytes(rng, n)
        ct_tag = ossl_aead_seal(libcrypto.EVP_chacha20_poly1305, key, nonce, aad, pt)
        add("chacha20_poly1305_seal", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(pt)], ("EXACT", "OK " + ct_tag.hex()))
        add("chacha20_poly1305_open", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(ct_tag)], ("EXACT", "OK " + hex_tok(pt)))
    for _ in range(379):
        key = rand_bytes(rng, 32)
        nonce = rand_bytes(rng, 12)
        aad = rand_bytes(rng, rng.randint(0, 100))
        pt = rand_bytes(rng, rng.randint(0, 260))
        ct_tag = ossl_aead_seal(libcrypto.EVP_chacha20_poly1305, key, nonce, aad, pt)
        add("chacha20_poly1305_seal", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(pt)], ("EXACT", "OK " + ct_tag.hex()))
        add("chacha20_poly1305_open", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(ct_tag)], ("EXACT", "OK " + hex_tok(pt)))
    # 100 tampered ChaCha20-Poly1305 open cases
    for i in range(100):
        key = rand_bytes(rng, 32)
        nonce = rand_bytes(rng, 12)
        aad = rand_bytes(rng, rng.randint(1, 64))
        pt = rand_bytes(rng, rng.randint(1, 128))
        ct_tag = ossl_aead_seal(libcrypto.EVP_chacha20_poly1305, key, nonce, aad, pt)
        mode = i % 5
        if mode == 0:
            ct_tag = ct_tag[:-16] + flip_bit(ct_tag[-16:], rng)
        elif mode == 1:
            ct_tag = flip_bit(ct_tag[:-16], rng) + ct_tag[-16:]
        elif mode == 2:
            aad = flip_bit(aad, rng)
        elif mode == 3:
            nonce = flip_bit(nonce, rng)
        else:
            ct_tag = ct_tag[:rng.randint(0, 15)]
        assert ossl_aead_open(libcrypto.EVP_chacha20_poly1305, key, nonce, aad, ct_tag) is None
        add("chacha20_poly1305_open", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(ct_tag)], ("EXACT", "ERR"))

    # 11 & 12. aes128_gcm_encrypt (400) & decrypt (500)
    for n in BOUNDARY_LENS:
        key = rand_bytes(rng, 16)
        nonce = rand_bytes(rng, 12)
        aad = rand_bytes(rng, rng.choice([0, 1, 15, 16, 17, 64]))
        pt = rand_bytes(rng, n)
        ct_tag = ossl_aead_seal(libcrypto.EVP_aes_128_gcm, key, nonce, aad, pt)
        add("aes128_gcm_encrypt", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(pt)], ("EXACT", "OK " + ct_tag.hex()))
        add("aes128_gcm_decrypt", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(ct_tag)], ("EXACT", "OK " + hex_tok(pt)))
    for _ in range(379):
        key = rand_bytes(rng, 16)
        nonce = rand_bytes(rng, 12)
        aad = rand_bytes(rng, rng.randint(0, 100))
        pt = rand_bytes(rng, rng.randint(0, 260))
        ct_tag = ossl_aead_seal(libcrypto.EVP_aes_128_gcm, key, nonce, aad, pt)
        add("aes128_gcm_encrypt", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(pt)], ("EXACT", "OK " + ct_tag.hex()))
        add("aes128_gcm_decrypt", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(ct_tag)], ("EXACT", "OK " + hex_tok(pt)))
    for i in range(100):
        key = rand_bytes(rng, 16)
        nonce = rand_bytes(rng, 12)
        aad = rand_bytes(rng, rng.randint(1, 64))
        pt = rand_bytes(rng, rng.randint(1, 128))
        ct_tag = ossl_aead_seal(libcrypto.EVP_aes_128_gcm, key, nonce, aad, pt)
        mode = i % 5
        if mode == 0:
            ct_tag = ct_tag[:-16] + flip_bit(ct_tag[-16:], rng)
        elif mode == 1:
            ct_tag = flip_bit(ct_tag[:-16], rng) + ct_tag[-16:]
        elif mode == 2:
            aad = flip_bit(aad, rng)
        elif mode == 3:
            nonce = flip_bit(nonce, rng)
        else:
            ct_tag = ct_tag[:rng.randint(0, 15)]
        assert ossl_aead_open(libcrypto.EVP_aes_128_gcm, key, nonce, aad, ct_tag) is None
        add("aes128_gcm_decrypt", [hex_tok(key), hex_tok(nonce), hex_tok(aad), hex_tok(ct_tag)], ("EXACT", "ERR"))

    # 13 & 14. x25519 (300) & x25519_base (150)
    stress_u = [
        b"\x00" * 32,
        b"\xff" * 32,
        (CURVE25519_P - 1).to_bytes(32, "little"),
        CURVE25519_P.to_bytes(32, "little"),
        (CURVE25519_P + 1).to_bytes(32, "little"),
        (ED25519_L - 1).to_bytes(32, "little"),
        ED25519_L.to_bytes(32, "little"),
        (ED25519_L + 1).to_bytes(32, "little"),
    ] + X25519_SMALL_ORDER
    for u in stress_u:
        for sc in [b"\x00" * 32, b"\xff" * 32, rand_bytes(rng, 32)]:
            res = ossl_x25519(sc, u)
            add("x25519", [hex_tok(sc), hex_tok(u)], ("EXACT", "ERR" if res is None else "OK " + res.hex()))
    for _ in range(300 - len(stress_u) * 3):
        sc = rand_bytes(rng, 32)
        u = rand_bytes(rng, 32)
        res = ossl_x25519(sc, u)
        add("x25519", [hex_tok(sc), hex_tok(u)], ("EXACT", "ERR" if res is None else "OK " + res.hex()))

    for sc in stress_u[:10]:
        res = ossl_x25519_base(sc)
        add("x25519_base", [hex_tok(sc)], ("EXACT", "OK " + res.hex()))
    for _ in range(140):
        sc = rand_bytes(rng, 32)
        res = ossl_x25519_base(sc)
        add("x25519_base", [hex_tok(sc)], ("EXACT", "OK " + res.hex()))

    # 15, 16, 17. ed25519_pub (150), ed25519_sign (150), ed25519_verify (250)
    stress_seeds = [
        b"\x00" * 32,
        b"\xff" * 32,
        (ED25519_L - 1).to_bytes(32, "little"),
        ED25519_L.to_bytes(32, "little"),
        (ED25519_L + 1).to_bytes(32, "little"),
    ]
    for i in range(150):
        seed = stress_seeds[i] if i < len(stress_seeds) else rand_bytes(rng, 32)
        pub = ossl_ed25519_pub(seed)
        add("ed25519_pub", [hex_tok(seed)], ("EXACT", "OK " + pub.hex()))
        msg = rand_bytes(rng, BOUNDARY_LENS[i % len(BOUNDARY_LENS)] if i < 21 else rng.randint(0, 200))
        sig = ossl_ed25519_sign(seed, msg)
        add("ed25519_sign", [hex_tok(seed), hex_tok(msg)], ("EXACT", "OK " + sig.hex()))
        add("ed25519_verify", [hex_tok(pub), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 1"))
    # 100 negative Ed25519 verify cases (flipped msg/sig/pub, S >= L, torsion A & R)
    for i in range(60):
        seed = rand_bytes(rng, 32)
        pub = ossl_ed25519_pub(seed)
        msg = rand_bytes(rng, rng.randint(1, 100))
        sig = ossl_ed25519_sign(seed, msg)
        mode = i % 4
        if mode == 0:
            msg = flip_bit(msg, rng)
        elif mode == 1:
            sig = flip_bit(sig, rng)
        elif mode == 2:
            pub = flip_bit(pub, rng)
        else:
            # Non-canonical S >= L (malleated S + L or L itself)
            s_val = int.from_bytes(sig[32:], "little") + ED25519_L
            if s_val >= (1 << 256):
                s_val = ED25519_L
            sig = sig[:32] + s_val.to_bytes(32, "little")
        assert not ossl_ed25519_verify(pub, msg, sig)
        add("ed25519_verify", [hex_tok(pub), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 0"))
    # Torsion A & R rejections (strict RFC 8032 + small-order rejection)
    for tp in ED25519_TORSION:
        for s_bad in [b"\x00" * 32, ED25519_L.to_bytes(32, "little"), (ED25519_L + 1).to_bytes(32, "little"), b"\xff" * 32]:
            add("ed25519_verify", [hex_tok(tp), hex_tok(b""), hex_tok(tp + s_bad)], ("EXACT", "BOOL 0"))
        pub_ok = ossl_ed25519_pub(rand_bytes(rng, 32))
        add("ed25519_verify", [hex_tok(pub_ok), hex_tok(b"test"), hex_tok(tp + b"\x00" * 32)], ("EXACT", "BOOL 0"))
        add("ed25519_verify", [hex_tok(tp), hex_tok(b"test"), hex_tok(pub_ok + b"\x00" * 32)], ("EXACT", "BOOL 0"))
    # Fill remaining to 250
    for _ in range(16):
        seed = rand_bytes(rng, 32)
        pub = ossl_ed25519_pub(seed)
        msg = rand_bytes(rng, rng.randint(0, 64))
        sig = ossl_ed25519_sign(seed, msg)
        add("ed25519_verify", [hex_tok(pub), hex_tok(msg), hex_tok(sig[:63])], ("EXACT", "BOOL 0"))

    # 18, 19, 20. ecdsa_p256_pub (60), ecdsa_p256_sign (40), ecdsa_p256_verify (100)
    bad_p256_privs = [
        b"\x00" * 32,
        P256_N.to_bytes(32, "big"),
        (P256_N + 1).to_bytes(32, "big"),
        b"\xff" * 32,
        b"\x01" * 31,
    ]
    for bp in bad_p256_privs:
        add("ecdsa_p256_pub", [hex_tok(bp)], ("EXACT", "ERR"))
        add("ecdsa_p256_sign", [hex_tok(bp), hex_tok(b"hello")], ("EXACT", "ERR"))
    for i in range(55):
        d = rng.randint(1, P256_N - 1) if i > 1 else (1 if i == 0 else P256_N - 1)
        priv = d.to_bytes(32, "big")
        pub = p256_pub_from_priv(priv)
        add("ecdsa_p256_pub", [hex_tok(priv)], ("EXACT", "OK " + pub.hex()))
        if i < 35:
            msg = rand_bytes(rng, rng.choice([0, 1, 32, 64, 128]))
            add("ecdsa_p256_sign", [hex_tok(priv), hex_tok(msg)], ("P256_VERIFY", pub, msg))
        if i < 50:
            msg = rand_bytes(rng, rng.choice([0, 1, 32, 64, 128]))
            sig = ossl_p256_sign(priv, pub, msg)
            add("ecdsa_p256_verify", [hex_tok(pub), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 1"))
    # 50 negative ECDSA P-256 verify cases (tampered + malformed DER)
    for i in range(50):
        d = rng.randint(1, P256_N - 1)
        priv = d.to_bytes(32, "big")
        pub = p256_pub_from_priv(priv)
        msg = rand_bytes(rng, rng.randint(1, 64))
        sig = ossl_p256_sign(priv, pub, msg)
        mode = i % 7
        if mode == 0:
            msg = flip_bit(msg, rng)
        elif mode == 1:
            sig = flip_bit(sig, rng)
        elif mode == 2:
            # Trailing garbage after valid DER
            sig = sig + b"\x00"
        elif mode == 3:
            # Truncated DER
            sig = sig[:-2]
        elif mode == 4:
            # r = 0, s = 1
            sig = bytes.fromhex("3006020100020101")
        elif mode == 5:
            # Negative integer tag (high bit set without leading 0x00)
            sig = bytes.fromhex("3006020180020101")
        else:
            # Non-minimal length encoding
            sig = bytes.fromhex("308106020101020101")
        add("ecdsa_p256_verify", [hex_tok(pub), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 0"))

    # 21 & 22. rsa_pss_verify (60) & rsa_pkcs1_verify (60)
    rsa_fixtures = gen_rsa_fixtures(tmpdir, rng)
    for mod_bytes, exp, pss_sigs, pkcs1_sigs in rsa_fixtures:
        for msg, sig in pss_sigs:
            add("rsa_pss_verify", [hex_tok(mod_bytes), str(exp), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 1"))
            add("rsa_pss_verify", [hex_tok(mod_bytes), str(exp), hex_tok(flip_bit(msg, rng)), hex_tok(sig)], ("EXACT", "BOOL 0"))
            add("rsa_pss_verify", [hex_tok(mod_bytes), str(exp), hex_tok(msg), hex_tok(flip_bit(sig, rng))], ("EXACT", "BOOL 0"))
            add("rsa_pss_verify", [hex_tok(mod_bytes), str(exp), hex_tok(msg), hex_tok(sig[:-1])], ("EXACT", "BOOL 0"))
            add("rsa_pss_verify", [hex_tok(mod_bytes), "3", hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 0"))
        for msg, sig in pkcs1_sigs:
            add("rsa_pkcs1_verify", [hex_tok(mod_bytes), str(exp), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 1"))
            add("rsa_pkcs1_verify", [hex_tok(mod_bytes), str(exp), hex_tok(flip_bit(msg, rng)), hex_tok(sig)], ("EXACT", "BOOL 0"))
            add("rsa_pkcs1_verify", [hex_tok(mod_bytes), str(exp), hex_tok(msg), hex_tok(flip_bit(sig, rng))], ("EXACT", "BOOL 0"))
            add("rsa_pkcs1_verify", [hex_tok(mod_bytes), str(exp), hex_tok(msg), hex_tok(sig[:-1])], ("EXACT", "BOOL 0"))
            add("rsa_pkcs1_verify", [hex_tok(mod_bytes), "3", hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 0"))

    # 23, 24, 25, 26. Bitsliced AES (crypto_aes_ct) ECB & inc32 CTR, acr_tls Ed25519 sign/verify (CT scalar
    # mod L). A separate RNG keeps the earlier corpus byte-identical.
    rng2 = random.Random(0xAE5C7)
    for i in range(400):
        key = rand_bytes(rng2, 16 if i % 2 == 0 else 32)
        blk = rng2.choice([b"\x00" * 16, b"\xff" * 16]) if i < 8 else rand_bytes(rng2, 16)
        add("aes_ct_ecb", [hex_tok(key), hex_tok(blk)], ("EXACT", "OK " + ossl_aes_ecb(key, blk).hex()))
    for i in range(200):
        key = rand_bytes(rng2, 16 if i % 2 == 0 else 32)
        nonce = rand_bytes(rng2, 12)
        ctr = rng2.choice([0, 1, 2, 0xFFFFFFFE, 0xFFFFFFFF]) if i % 4 == 3 else rng2.randint(0, 1 << 20)
        data = rand_bytes(rng2, BOUNDARY_LENS[i % len(BOUNDARY_LENS)] if i < 42 else rng2.randint(0, 300))
        add("aes_ct_ctr", [hex_tok(key), hex_tok(nonce), str(ctr), hex_tok(data)],
            ("EXACT", "OK " + hex_tok(ossl_aes_ctr32(key, nonce, ctr, data))))
    for i in range(150):
        seed = stress_seeds[i] if i < len(stress_seeds) else rand_bytes(rng2, 32)
        msg = rand_bytes(rng2, BOUNDARY_LENS[i % len(BOUNDARY_LENS)] if i < 21 else rng2.randint(0, 200))
        sig = ossl_ed25519_sign(seed, msg)
        pub = ossl_ed25519_pub(seed)
        add("tls_ed25519_sign", [hex_tok(seed), hex_tok(msg)], ("EXACT", "OK " + sig.hex()))
        add("tls_ed25519_verify", [hex_tok(pub), hex_tok(msg), hex_tok(sig)], ("EXACT", "BOOL 1"))
        if i % 3 == 0:
            s_val = int.from_bytes(sig[32:], "little") + ED25519_L
            bad = sig[:32] + (s_val if s_val < (1 << 256) else ED25519_L).to_bytes(32, "little")
            add("tls_ed25519_verify", [hex_tok(pub), hex_tok(msg), hex_tok(bad)], ("EXACT", "BOOL 0"))

    return lines, expected, counts


def compile_driver(opt_flag: str, target_args, out_bin: str):
    cmd = [
        ALIEN_BIN, "--file", DRIVER_SRC, "--lib-dir", LIB_DIR,
        "--strict-types", opt_flag, "--bin", out_bin,
    ] + target_args
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)


def run_driver(cmd_prefix, in_path: str, out_path: str, env=None):
    cmd = cmd_prefix + ["--call", "run-io", "--args", f'("{in_path}" "{out_path}")']
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, env=env)
    with open(out_path, "r", encoding="ascii") as f:
        return f.read().splitlines()


def verify_outputs(mode_name: str, lines, expected, got_lines):
    if len(got_lines) != len(expected):
        print(f"FAIL [{mode_name}]: line count mismatch: got {len(got_lines)}, expected {len(expected)}")
        return 1
    mismatches = 0
    for idx, (req, exp, got) in enumerate(zip(lines, expected, got_lines)):
        kind = exp[0]
        if kind == "EXACT":
            if got != exp[1]:
                mismatches += 1
                if mismatches <= 10:
                    print(f"MISMATCH [{mode_name}] case #{idx} ({req[:60]}): want {exp[1][:60]} got {got[:60]}")
        elif kind == "P256_VERIFY":
            _, pub, msg = exp
            if not got.startswith("OK "):
                mismatches += 1
                if mismatches <= 10:
                    print(f"MISMATCH [{mode_name}] case #{idx} (ecdsa_p256_sign): got {got}")
            else:
                sig = bytes.fromhex(got[3:])
                if not ossl_p256_verify(pub, msg, sig):
                    mismatches += 1
                    if mismatches <= 10:
                        print(f"MISMATCH [{mode_name}] case #{idx} (ecdsa_p256_sign): OpenSSL rejected Alien sig {got[3:]}")
    return mismatches


def runtime_aead_corpus():
    """Cover the independent AAD and plaintext boundaries, plus vector-to-scalar tails."""
    edges = (0, 1, 15, 16, 17, 31, 32, 33, 47, 48, 63, 64, 65, 127, 128, 129, 1024, 16384, 65536)
    rng = random.Random(0x10B)
    lines, expected = [], []

    def add(op, args, result):
        lines.append(" ".join([op, *args]))
        expected.append(("EXACT", "ERR" if result is None else "OK " + hex_tok(result)))

    for name, cipher, key_len in (
        ("rt_aes", libcrypto.EVP_aes_128_gcm, 16),
        ("rt_chacha", libcrypto.EVP_chacha20_poly1305, 32),
    ):
        pairs = [(a, p) for a in edges for p in edges]
        pairs.extend((17, p) for p in (255, 256, 257, 511, 512, 513))
        for a, p in pairs:
            key, nonce, aad, pt = (rand_bytes(rng, n) for n in (key_len, 12, a, p))
            ct = ossl_aead_seal(cipher, key, nonce, aad, pt)
            prefix = [hex_tok(key), hex_tok(nonce), hex_tok(aad)]
            add(name + "_seal", prefix + [hex_tok(pt)], ct)
            add(name + "_open", prefix + [hex_tok(ct)], pt)
            tampered = ct[:-1] + bytes([ct[-1] ^ 1])
            assert ossl_aead_open(cipher, key, nonce, aad, tampered) is None
            add(name + "_open", prefix + [hex_tok(tampered)], None)

    # The public raw stream accepts an explicit counter; AEAD always starts at counter 1.
    key, nonce = rand_bytes(rng, 32), rand_bytes(rng, 12)
    for ctr in range(2**32 - 3, 2**32):
        available = (2**32 - ctr) * 64
        for n in (0, available - 1, available, available + 1, 256):
            msg = rand_bytes(rng, n)
            args = [hex_tok(key), str(ctr), hex_tok(nonce), hex_tok(msg)]
            add("chacha20_xor", args, ossl_chacha20_xor(key, ctr, nonce, msg) if n <= available else None)
    return lines, expected


def verify_runtime_aead(tmpdir, modes, bin_o2):
    lines, expected = runtime_aead_corpus()
    manifest = os.path.join(tmpdir, "hw-aead-cases.txt")
    out_path = os.path.join(tmpdir, "hw-aead-output.txt")
    with open(manifest, "w", encoding="ascii") as f:
        f.write("\n".join(lines) + "\n")
    all_modes = [(*mode, dict(os.environ, ALIEN_NO_HW_AEAD="0")) for mode in modes]
    all_modes.append(("-O2 narrow HW (4-block AES-NI, AVX2)", [bin_o2], dict(os.environ, ALIEN_NO_HW_AEAD="2")))
    all_modes.append(("-O2 forced portable", [bin_o2], dict(os.environ, ALIEN_NO_HW_AEAD="1")))
    mismatches = 0
    for name, cmd, env in all_modes:
        got = run_driver(cmd, manifest, out_path, env=env)
        mm = verify_outputs(name, lines, expected, got)
        print(f"  [runtime AEAD: {name}] {len(lines)} cases, {mm} mismatches")
        mismatches += mm
    return mismatches


def verify_chacha_aead_leaf(tmpdir):
    """Call the fused x86-64 ChaCha20-Poly1305 leaves directly: the 8-block leaf on its AVX2 and AVX-512VL + BMI2 paths
    and, when the host has AVX-512 (and IFMA), the 16-block leaf. A tampered open must return 0 and leave the 0xA5
    output untouched, and an open in place (in == out) must decrypt."""
    nm = shutil.which("nm")
    if not nm:
        print("[SKIP] direct ChaCha20-Poly1305 leaf gate: nm not found")
        return
    if os.uname().machine != "x86_64" or not os.path.isfile("/proc/cpuinfo"):
        print("[SKIP] direct ChaCha20-Poly1305 leaf gate: requires native Linux x86-64")
        return
    with open("/proc/cpuinfo", encoding="ascii") as cpuinfo:
        flags = [line.split()[2:] for line in cpuinfo if line.startswith("flags\t")]
    if not flags or not all("avx2" in cpu and "avx" in cpu for cpu in flags):
        print("[SKIP] direct ChaCha20-Poly1305 leaf gate: AVX2 unavailable")
        return
    wide = all("avx512f" in cpu and "avx512vl" in cpu and "bmi2" in cpu for cpu in flags)
    ifma = wide and all("avx512ifma" in cpu for cpu in flags)

    path = os.path.join(tmpdir, "driver-with-symbols")
    compile_driver("-O2", ["-g"], path)
    names = subprocess.check_output([nm, "--defined-only", path], text=True)
    syms = {line.split()[2]: int(line.split()[0], 16) for line in names.splitlines()
            if line.endswith((" rt_aead_chacha20_avx2", " rt_aead_chacha20_avx512"))}
    sym = syms["rt_aead_chacha20_avx2"]
    with open(path, "rb") as f:
        elf = f.read()
    assert elf[:6] == b"\x7fELF\x02\x01"
    phoff, = struct.unpack_from("<Q", elf, 32)
    phsize, phnum = struct.unpack_from("<HH", elf, 54)
    for index in range(phnum):
        kind, perms, file_off, vaddr, _, size = struct.unpack_from("<IIQQQQ", elf, phoff + index * phsize)
        if kind == 1 and perms & 1 and vaddr <= sym < vaddr + size:
            break
    else:
        raise AssertionError("ChaCha20-Poly1305 leaf not in an executable LOAD segment")
    assert all(vaddr <= a < vaddr + size for a in syms.values()), "ChaCha20-Poly1305 leaves span LOAD segments"
    # The leaf is self-contained: it reads only its ctx and the buffers it points to.
    rng = random.Random(0xCC20)
    cases = 0
    with mmap.mmap(-1, size, prot=mmap.PROT_READ | mmap.PROT_WRITE) as image:
        image.write(elf[file_off:file_off + size])
        base = ctypes.addressof(ctypes.c_char.from_buffer(image))
        mprotect = ctypes.CDLL(None, use_errno=True).mprotect
        mprotect.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_int]
        if mprotect(base, size, mmap.PROT_READ | mmap.PROT_EXEC):
            raise OSError(ctypes.get_errno(), "mprotect of native test image failed")
        proto = ctypes.CFUNCTYPE(ctypes.c_uint64, ctypes.POINTER(ctypes.c_uint64))
        leaves = [("rt_aead_chacha20_avx2", 5)]
        if wide:
            leaves += [("rt_aead_chacha20_avx2", 21), ("rt_aead_chacha20_avx512", 21)]
        if ifma:
            leaves.append(("rt_aead_chacha20_avx512", 149))
        for name, hw in leaves:
            fn = proto(base + syms[name] - vaddr)
            for n in (0, 1, 15, 16, 63, 64, 255, 256, 511, 512, 513, 960, 1023, 1024, 1536, 2048, 4095, 4096, 4097, 16384):
                key, nonce = rand_bytes(rng, 32), rand_bytes(rng, 12)
                aad, pt = rand_bytes(rng, n % 37), rand_bytes(rng, n)
                want = ossl_aead_seal(libcrypto.EVP_chacha20_poly1305, key, nonce, aad, pt)
                kb, nb, ab = (ctypes.create_string_buffer(x, max(1, len(x))) for x in (key, nonce, aad))
                for is_dec, src, tag_ok, alias in ((0, pt, True, False), (1, want[:n], True, False),
                                                   (1, want[:n], False, False), (1, want[:n], True, True),
                                                   (1, want[:n], False, True)):
                    sb = ctypes.create_string_buffer(src, max(1, n))
                    out = sb if alias else ctypes.create_string_buffer(b"\xa5" * max(1, n), max(1, n))
                    tag = ctypes.create_string_buffer(want[n:] if is_dec else bytes(16), 16)
                    if not tag_ok:
                        tag.raw = bytes([want[n] ^ 1]) + want[n + 1:]
                    ctx = (ctypes.c_uint64 * 11)(
                        ctypes.addressof(kb), ctypes.addressof(nb), ctypes.addressof(ab), len(aad),
                        ctypes.addressof(sb), n, ctypes.addressof(out), ctypes.addressof(tag), is_dec, 0, hw)
                    rc = fn(ctx)
                    if is_dec == 0:
                        assert rc == 1 and out.raw[:n] + tag.raw == want, (name, hw, n, "seal")
                    elif tag_ok:
                        assert rc == 1 and out.raw[:n] == pt, (name, hw, n, alias, "open")
                    else:
                        untouched = want[:n] if alias else b"\xa5" * n
                        assert rc == 0 and out.raw[:n] == untouched, (name, hw, n, alias, "tampered open wrote")
                    cases += 1
    print(f"  [direct ChaCha20-Poly1305 leaf] {cases} cases, 0 mismatches")


def main():
    t0 = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="alien_crypto_diff_") as tmpdir:
        print("Generating 5,500+ deterministic OpenSSL 3.5.9 differential test cases...")
        lines, expected, counts = build_corpus(tmpdir)
        total = len(lines)
        print(f"Generated {total} test cases across {len(counts)} operations in {time.monotonic() - t0:.2f}s:")
        for op in sorted(counts):
            print(f"  {op:24s}: {counts[op]}")
        assert total >= 5000, f"Expected >= 5000 test cases, got {total}"

        manifest_path = os.path.join(tmpdir, "manifest.txt")
        with open(manifest_path, "w", encoding="ascii") as f:
            f.write("\n".join(lines) + "\n")

        bin_o1 = os.path.join(tmpdir, "drv_o1")
        bin_o2 = os.path.join(tmpdir, "drv_o2")
        bin_a64 = os.path.join(tmpdir, "drv_a64")

        print("Compiling diff_crypto_driver.aln (-O1, -O2, aarch64-linux)...")
        compile_driver("-O1", [], bin_o1)
        compile_driver("-O2", [], bin_o2)
        qemu = shutil.which("qemu-aarch64")
        if qemu:
            compile_driver("-O2", ["--target", "aarch64-linux"], bin_a64)

        modes = [
            ("-O1", [bin_o1]),
            ("-O2", [bin_o2]),
            ("-O2 --gc-size 65536", [bin_o2, "--gc-size", "65536"]),
        ]
        if qemu:
            modes.append(("aarch64 (qemu-aarch64)", [qemu, bin_a64]))
        else:
            print("[SKIP] aarch64 differential run: qemu-aarch64 not found")

        baseline_outputs = None
        total_mismatches = 0
        for name, cmd_prefix in modes:
            t_run = time.monotonic()
            out_path = os.path.join(tmpdir, f"out_{len(name)}.txt")
            got = run_driver(cmd_prefix, manifest_path, out_path)
            dt = time.monotonic() - t_run
            mm = verify_outputs(name, lines, expected, got)
            parity_mm = 0
            if baseline_outputs is None:
                baseline_outputs = got
            else:
                for idx, (a, b) in enumerate(zip(baseline_outputs, got)):
                    if a != b:
                        parity_mm += 1
                        if parity_mm <= 5:
                            print(f"PARITY MISMATCH [{name} vs -O1] case #{idx}: {a[:50]} vs {b[:50]}")
            print(f"  [{name:22s}] {total} cases in {dt:.2f}s | oracle_mismatches={mm} | parity_mismatches={parity_mm}")
            total_mismatches += mm + parity_mm

        if total_mismatches > 0:
            print(f"FAILED: {total_mismatches} total mismatches!")
            sys.exit(1)
        if verify_runtime_aead(tmpdir, modes, bin_o2):
            sys.exit(1)
        verify_chacha_aead_leaf(tmpdir)
        print(f"ALL_DIFF_FUZZ_PASSED: {total} cases x {len(modes)} modes = {total * len(modes)} executions, 0 mismatches! ({time.monotonic() - t0:.2f}s)")


if __name__ == "__main__":
    main()
