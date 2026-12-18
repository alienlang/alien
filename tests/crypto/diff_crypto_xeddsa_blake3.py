#!/usr/bin/env python3
"""Independent differential test for lib/crypto_xeddsa.aln and lib/crypto_blake3.aln.

Oracles:
  1. XEdDSA (Signal rev. 2016-10-20): live OpenSSL 3.5.9 EVP_PKEY_X25519 + EVP_DigestVerify(EVP_PKEY_ED25519)
     combined with an independent pure-Python Signal XEdDSA implementation across 60 trials (covering both
     Edwards sign-bit=0 and sign-bit=1 private keys, messages 0..4112 B, negative tamper checks, and a
     268,435,329-byte sparse mmap-file oversized-message non-trapping O(1) rejection check).
  2. BLAKE3 (Spec 2021-11-02): independent top-down recursive Merkle-tree implementation (Spec Section 2.1,
     structurally distinct from the bottom-up CV-stack algorithm in lib/crypto_blake3.aln), self-tested
     against official BLAKE3 test_vectors.json 131-byte outputs before driving 60 trials covering 0..16,500 B
     inputs, keyed MAC, keyed XOF, derive_key (32 B + 48 B incl. >2 KiB contexts), and high-offset XOF seeks
     including the 2^32 - 1 -> 2^32 block-counter carry and max 61-bit offset 2^60 - 1.
"""

import ctypes
import hashlib
import os
import random
import struct
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ALIEN = os.environ.get("ALIEN_BIN", os.path.join(REPO, "build", "alien"))


def require(cond: bool, msg: str) -> None:
    """Explicit runtime check that cannot be stripped by PYTHONOPTIMIZE=1."""
    if not cond:
        raise RuntimeError(f"diff_crypto_xeddsa_blake3 FAIL: {msg}")


# ---------------------------------------------------------------------------
# 1. OpenSSL 3.5.9 ctypes oracle for X25519 + RFC 8032 Ed25519 verification
# ---------------------------------------------------------------------------
LIB = None
EVP_PKEY_X25519 = 1034
EVP_PKEY_ED25519 = 1087


def init_openssl() -> bool:
    global LIB
    try:
        lib = ctypes.CDLL("libcrypto.so.3")
        lib.EVP_PKEY_new_raw_private_key.argtypes = [ctypes.c_int, ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t]
        lib.EVP_PKEY_new_raw_private_key.restype = ctypes.c_void_p
        lib.EVP_PKEY_new_raw_public_key.argtypes = [ctypes.c_int, ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t]
        lib.EVP_PKEY_new_raw_public_key.restype = ctypes.c_void_p
        lib.EVP_PKEY_get_raw_public_key.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.POINTER(ctypes.c_size_t)]
        lib.EVP_PKEY_get_raw_public_key.restype = ctypes.c_int
        lib.EVP_PKEY_free.argtypes = [ctypes.c_void_p]
        lib.EVP_MD_CTX_new.restype = ctypes.c_void_p
        lib.EVP_MD_CTX_free.argtypes = [ctypes.c_void_p]
        lib.EVP_DigestVerifyInit.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
        lib.EVP_DigestVerifyInit.restype = ctypes.c_int
        lib.EVP_DigestVerify.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p, ctypes.c_size_t]
        lib.EVP_DigestVerify.restype = ctypes.c_int
        LIB = lib
        return True
    except OSError as exc:
        print(f"[SKIP] XEdDSA OpenSSL cross-check: libcrypto.so.3 unavailable ({exc})")
        return False


def openssl_x25519_pub(priv32: bytes) -> bytes:
    pk = LIB.EVP_PKEY_new_raw_private_key(EVP_PKEY_X25519, None, priv32, 32)
    require(bool(pk), "EVP_PKEY_new_raw_private_key failed")
    buf = ctypes.create_string_buffer(32)
    n = ctypes.c_size_t(32)
    rc = LIB.EVP_PKEY_get_raw_public_key(pk, buf, ctypes.byref(n))
    LIB.EVP_PKEY_free(pk)
    require(rc == 1 and n.value == 32, f"EVP_PKEY_get_raw_public_key failed (rc={rc}, n={n.value})")
    return buf.raw


def openssl_ed25519_verify(pub32: bytes, msg: bytes, sig64: bytes) -> bool:
    pk = LIB.EVP_PKEY_new_raw_public_key(EVP_PKEY_ED25519, None, pub32, 32)
    if not pk:
        return False
    ctx = LIB.EVP_MD_CTX_new()
    require(bool(ctx), "EVP_MD_CTX_new failed")
    ok = (
        LIB.EVP_DigestVerifyInit(ctx, None, None, None, pk) == 1
        and LIB.EVP_DigestVerify(ctx, sig64, 64, msg, len(msg)) == 1
    )
    LIB.EVP_MD_CTX_free(ctx)
    LIB.EVP_PKEY_free(pk)
    return ok


# ---------------------------------------------------------------------------
# 2. Pure-Python Signal XEdDSA (rev. 2016-10-20) reference oracle
# ---------------------------------------------------------------------------
P = (1 << 255) - 19
L = (1 << 252) + 27742317777372353535851937790883648493
D = (-121665 * pow(121666, P - 2, P)) % P
BY = (4 * pow(5, P - 2, P)) % P
BX = 15112221349535400772501151409588531511454012693041857206046113283949847762202


def ed_add(p1, p2):
    x1, y1, z1, t1 = p1
    x2, y2, z2, t2 = p2
    a = ((y1 - x1) * (y2 - x2)) % P
    b = ((y1 + x1) * (y2 + x2)) % P
    c = (2 * D * t1 * t2) % P
    d2 = (2 * z1 * z2) % P
    e = (b - a) % P
    f = (d2 - c) % P
    g = (d2 + c) % P
    h = (b + a) % P
    return ((e * f) % P, (g * h) % P, (f * g) % P, (e * h) % P)


def ed_mul(s: int):
    acc = (0, 1, 1, 0)
    cur = (BX, BY, 1, (BX * BY) % P)
    while s > 0:
        if s & 1:
            acc = ed_add(acc, cur)
        cur = ed_add(cur, cur)
        s >>= 1
    return acc


def ed_encode(pt) -> bytes:
    x, y, z, _ = pt
    zi = pow(z, P - 2, P)
    xp = (x * zi) % P
    yp = (y * zi) % P
    return (yp | ((xp & 1) << 255)).to_bytes(32, "little")


def xeddsa_ref(priv32: bytes, msg: bytes, z64: bytes, has_openssl: bool):
    kb = bytearray(priv32)
    kb[0] &= 248
    kb[31] &= 127
    kb[31] |= 64
    k = int.from_bytes(kb, "little")
    e = ed_encode(ed_mul(k))
    sbit = (e[31] >> 7) & 1
    a_pub = bytes(e[:31]) + bytes([e[31] & 0x7F])
    a_sc = ((-k) % L) if sbit else (k % L)
    a_bytes = a_sc.to_bytes(32, "little")
    prefix1 = bytes([0xFE]) + bytes([0xFF] * 31)
    r = int.from_bytes(hashlib.sha512(prefix1 + a_bytes + msg + z64).digest(), "little") % L
    r_enc = ed_encode(ed_mul(r))
    h = int.from_bytes(hashlib.sha512(r_enc + a_pub + msg).digest(), "little") % L
    s = (r + h * a_sc) % L
    sig = r_enc + s.to_bytes(32, "little")
    y_int = int.from_bytes(a_pub, "little") & ((1 << 255) - 1)
    u_int = ((1 + y_int) * pow((1 - y_int) % P, P - 2, P)) % P
    u = u_int.to_bytes(32, "little")
    if has_openssl:
        u_ossl = openssl_x25519_pub(priv32)
        require(u == u_ossl, "birational u does not match OpenSSL X25519")
        require(openssl_ed25519_verify(a_pub, msg, sig), "OpenSSL Ed25519 cross-check failed")
    return u, a_pub, sig, sbit


def xeddsa_ref_zero_msg(priv32: bytes, nzeros: int, z64: bytes) -> bytes:
    """Compute a genuine, mathematically valid 64-byte XEdDSA signature over `nzeros` zero bytes."""
    kb = bytearray(priv32)
    kb[0] &= 248
    kb[31] &= 127
    kb[31] |= 64
    k = int.from_bytes(kb, "little")
    e = ed_encode(ed_mul(k))
    sbit = (e[31] >> 7) & 1
    a_pub = bytes(e[:31]) + bytes([e[31] & 0x7F])
    a_sc = ((-k) % L) if sbit else (k % L)
    a_bytes = a_sc.to_bytes(32, "little")
    prefix1 = bytes([0xFE]) + bytes([0xFF] * 31)
    chunk = bytes(1024 * 1024)
    h1 = hashlib.sha512(prefix1 + a_bytes)
    rem = nzeros
    while rem >= len(chunk):
        h1.update(chunk)
        rem -= len(chunk)
    if rem:
        h1.update(chunk[:rem])
    h1.update(z64)
    r = int.from_bytes(h1.digest(), "little") % L
    r_enc = ed_encode(ed_mul(r))
    h2 = hashlib.sha512(r_enc + a_pub)
    rem = nzeros
    while rem >= len(chunk):
        h2.update(chunk)
        rem -= len(chunk)
    if rem:
        h2.update(chunk[:rem])
    h = int.from_bytes(h2.digest(), "little") % L
    s = (r + h * a_sc) % L
    return r_enc + s.to_bytes(32, "little")


# ---------------------------------------------------------------------------
# 3. Independent top-down recursive Merkle-tree BLAKE3 oracle (Spec Sec. 2.1)
# ---------------------------------------------------------------------------
B3_IV = [
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
]
B3_PERM = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8]
CHUNK_START, CHUNK_END, PARENT, ROOT = 1, 2, 4, 8
KEYED_HASH, DERIVE_KEY_CONTEXT, DERIVE_KEY_MATERIAL = 16, 32, 64

OFFICIAL_KEY = b"whats the Elvish word for friend"
OFFICIAL_CTX = b"BLAKE3 2019-12-27 16:29:52 test vectors context"
# Anchored official BLAKE3 test_vectors.json (CC0) 131-byte outputs for hash / keyed_hash / derive_key.
OFFICIAL_B3_131 = [
    (
        0,
        "af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262e00f03e7b69af26b7faaf09fcd333050338ddfe085b8cc869ca98b206c08243a26f5487789e8f660afe6c99ef9e0c52b92e7393024a80459cf91f476f9ffdbda7001c22e159b402631f277ca96f2defdf1078282314e763699a31c5363165421cce14d",
        "92b2b75604ed3c761f9d6f62392c8a9227ad0ea3f09573e783f1498a4ed60d26b18171a2f22a4b94822c701f107153dba24918c4bae4d2945c20ece13387627d3b73cbf97b797d5e59948c7ef788f54372df45e45e4293c7dc18c1d41144a9758be58960856be1eabbe22c2653190de560ca3b2ac4aa692a9210694254c371e851bc8f",
        "2cc39783c223154fea8dfb7c1b1660f2ac2dcbd1c1de8277b0b0dd39b7e50d7d905630c8be290dfcf3e6842f13bddd573c098c3f17361f1f206b8cad9d088aa4a3f746752c6b0ce6a83b0da81d59649257cdf8eb3e9f7d4998e41021fac119deefb896224ac99f860011f73609e6e0e4540f93b273e56547dfd3aa1a035ba6689d89a0",
    ),
    (
        1025,
        "d00278ae47eb27b34faecf67b4fe263f82d5412916c1ffd97c8cb7fb814b8444f4c4a22b4b399155358a994e52bf255de60035742ec71bd08ac275a1b51cc6bfe332b0ef84b409108cda080e6269ed4b3e2c3f7d722aa4cdc98d16deb554e5627be8f955c98e1d5f9565a9194cad0c4285f93700062d9595adb992ae68ff12800ab67a",
        "357dc55de0c7e382c900fd6e320acc04146be01db6a8ce7210b7189bd664ea69362396b77fdc0d2634a552970843722066c3c15902ae5097e00ff53f1e116f1cd5352720113a837ab2452cafbde4d54085d9cf5d21ca613071551b25d52e69d6c81123872b6f19cd3bc1333edf0c52b94de23ba772cf82636cff4542540a7738d5b930",
        "effaa245f065fbf82ac186839a249707c3bddf6d3fdda22d1b95a3c970379bcb5d31013a167509e9066273ab6e2123bc835b408b067d88f96addb550d96b6852dad38e320b9d940f86db74d398c770f462118b35d2724efa13da97194491d96dd37c3c09cbef665953f2ee85ec83d88b88d11547a6f911c8217cca46defa2751e7f3ad",
    ),
    (
        2049,
        "5f4d72f40d7a5f82b15ca2b2e44b1de3c2ef86c426c95c1af0b687952256303096de31d71d74103403822a2e0bc1eb193e7aecc9643a76b7bbc0c9f9c52e8783aae98764ca468962b5c2ec92f0c74eb5448d519713e09413719431c802f948dd5d90425a4ecdadece9eb178d80f26efccae630734dff63340285adec2aed3b51073ad3",
        "9f29700902f7c86e514ddc4df1e3049f258b2472b6dd5267f61bf13983b78dd5f9a88abfefdfa1e00b418971f2b39c64ca621e8eb37fceac57fd0c8fc8e117d43b81447be22d5d8186f8f5919ba6bcc6846bd7d50726c06d245672c2ad4f61702c646499ee1173daa061ffe15bf45a631e2946d616a4c345822f1151284712f76b2b0e",
        "2ea477c5515cc3dd606512ee72bb3e0e758cfae7232826f35fb98ca1bcbdf27316d8e9e79081a80b046b60f6a263616f33ca464bd78d79fa18200d06c7fc9bffd808cc4755277a7d5e09da0f29ed150f6537ea9bed946227ff184cc66a72a5f8c1e4bd8b04e81cf40fe6dc4427ad5678311a61f4ffc39d195589bdbc670f63ae70f4b6",
    ),
]


def rotr32(x: int, n: int) -> int:
    return ((x >> n) | (x << (32 - n))) & 0xFFFFFFFF


def b3_compress(cv, bw, ctr: int, blen: int, flags: int):
    st = list(cv) + B3_IV[:4] + [ctr & 0xFFFFFFFF, (ctr >> 32) & 0xFFFFFFFF, blen, flags]
    m = list(bw)
    for r in range(7):
        for a, b, c, d, mx, my in (
            (0, 4, 8, 12, m[0], m[1]), (1, 5, 9, 13, m[2], m[3]),
            (2, 6, 10, 14, m[4], m[5]), (3, 7, 11, 15, m[6], m[7]),
            (0, 5, 10, 15, m[8], m[9]), (1, 6, 11, 12, m[10], m[11]),
            (2, 7, 8, 13, m[12], m[13]), (3, 4, 9, 14, m[14], m[15]),
        ):
            st[a] = (st[a] + st[b] + mx) & 0xFFFFFFFF
            st[d] = rotr32(st[d] ^ st[a], 16)
            st[c] = (st[c] + st[d]) & 0xFFFFFFFF
            st[b] = rotr32(st[b] ^ st[c], 12)
            st[a] = (st[a] + st[b] + my) & 0xFFFFFFFF
            st[d] = rotr32(st[d] ^ st[a], 8)
            st[c] = (st[c] + st[d]) & 0xFFFFFFFF
            st[b] = rotr32(st[b] ^ st[c], 7)
        if r < 6:
            m = [m[i] for i in B3_PERM]
    return [(st[i] ^ st[i + 8]) for i in range(8)] + [(st[i + 8] ^ cv[i]) for i in range(8)]


def b3_chunk_node(chunk: bytes, ctr: int, kw, flags: int):
    cv = list(kw)
    if len(chunk) == 0:
        return (cv, [0] * 16, ctr, 0, flags | CHUNK_START | CHUNK_END)
    nblks = (len(chunk) + 63) // 64
    for b in range(nblks):
        blk = chunk[b * 64 : (b + 1) * 64]
        blen = len(blk)
        bw = list(struct.unpack("<16I", blk + b"\x00" * (64 - blen)))
        fl = flags | (CHUNK_START if b == 0 else 0) | (CHUNK_END if b == nblks - 1 else 0)
        if b == nblks - 1:
            return (cv, bw, ctr, blen, fl)
        cv = b3_compress(cv, bw, ctr, 64, fl)[:8]
    raise RuntimeError("unreachable in b3_chunk_node")


def b3_tree_root(data: bytes, kw, flags: int):
    # Top-down recursive left-subtree-largest-power-of-2 Merkle tree (BLAKE3 Spec Sec. 2.1).
    chunks = [data[i : i + 1024] for i in range(0, len(data), 1024)] or [b""]

    def build_cv(lo: int, hi: int):
        cnt = hi - lo
        if cnt == 1:
            cv, bw, ctr, blen, fl = b3_chunk_node(chunks[lo], lo, kw, flags)
            return b3_compress(cv, bw, ctr, blen, fl)[:8]
        left = 1 << ((cnt - 1).bit_length() - 1)
        lcv = build_cv(lo, lo + left)
        rcv = build_cv(lo + left, hi)
        return b3_compress(kw, lcv + rcv, 0, 64, flags | PARENT)[:8]

    if len(chunks) == 1:
        return b3_chunk_node(chunks[0], 0, kw, flags)
    left = 1 << ((len(chunks) - 1).bit_length() - 1)
    lcv = build_cv(0, left)
    rcv = build_cv(left, len(chunks))
    return (kw, lcv + rcv, 0, 64, flags | PARENT)


def b3_xof_seek_ref(data: bytes, kw, flags: int, offset: int, outlen: int) -> bytes:
    cv, bw, _, blen, fl = b3_tree_root(data, kw, flags)
    out = bytearray()
    ctr = offset // 64
    skip = offset % 64
    while len(out) < outlen:
        blk = struct.pack("<16I", *b3_compress(cv, bw, ctr, blen, fl | ROOT))
        take = min(64 - skip, outlen - len(out))
        out.extend(blk[skip : skip + take])
        skip = 0
        ctr += 1
    return bytes(out)


def b3_derive_key_ref(ctx: bytes, km: bytes, outlen: int) -> bytes:
    ck = list(struct.unpack("<8I", b3_xof_seek_ref(ctx, B3_IV, DERIVE_KEY_CONTEXT, 0, 32)))
    return b3_xof_seek_ref(km, ck, DERIVE_KEY_MATERIAL, 0, outlen)


def verify_python_blake3_oracle() -> None:
    """Anchor the independent Python BLAKE3 oracle to official BLAKE3 test_vectors.json 131-byte outputs."""
    kw = list(struct.unpack("<8I", OFFICIAL_KEY))
    for n, exp_h, exp_k, exp_d in OFFICIAL_B3_131:
        msg = bytes(i % 251 for i in range(n))
        require(b3_xof_seek_ref(msg, B3_IV, 0, 0, 131).hex() == exp_h, f"oracle hash131 len={n}")
        require(b3_xof_seek_ref(msg, kw, KEYED_HASH, 0, 131).hex() == exp_k, f"oracle keyed131 len={n}")
        require(b3_derive_key_ref(OFFICIAL_CTX, msg, 131).hex() == exp_d, f"oracle derive131 len={n}")


# ---------------------------------------------------------------------------
# 4. Alien batch driver compiled once, driven over hex-encoded stdin/stdout
# ---------------------------------------------------------------------------
DRIVER_ALN = r'''
(import crypto :as c)
(import crypto_xeddsa :as x)
(import crypto_blake3 :as b3)
(import result :as res)

(def- hd ((h str)) -> str
  (match (c/hex-decode h) ((res/Ok v) v) ((res/Err e) (error e))))

(def- uw ((r (res/Result str str))) -> str
  (match r ((res/Ok v) v) ((res/Err e) (error e))))

(def- is-err ((r (res/Result str str))) -> str
  (match r ((res/Ok _) "0") ((res/Err _) "1")))

(def- dec-loop ((s str) (i i64) (n i64) (acc i64)) -> i64
  (if (fx>= i n) acc
    (dec-loop s (fx+ i 1) n (fx+ (fx* acc 10) (fx- (byte s i) 48)))))

(def- dec->int ((s str)) -> i64
  (dec-loop s 0 (len s) 0))

(def- split-loop ((s str) (sep str) (pos i64) (n i64) (acc (list str))) -> (list str)
  (let ((idx (string-find s sep pos)))
    (if (fx< idx 0)
      (reverse (cons (sub s pos n) acc))
      (split-loop s sep (fx+ idx 1) n (cons (sub s pos idx) acc)))))

(def- split-ch ((s str) (sep str)) -> (list str)
  (split-loop s sep 0 (len s) nil))

(def- handle-line ((ln str)) -> str (!io !fs-ro)
  (let* ((ps (split-ch ln "|"))
         (op (car ps)))
    (cond
      ((equal op "X")
       (let* ((k (hd (nth 1 ps)))
              (z (hd (nth 2 ps)))
              (m (hd (nth 3 ps)))
              (u (uw (x/xeddsa-public-key k)))
              (a (uw (x/xeddsa-edwards-public-key k)))
              (sig (uw (x/xeddsa-sign k m z)))
              (ok (if (x/xeddsa-verify u m sig) "1" "0"))
              (bad (if (x/xeddsa-verify u (cat m "!") sig) "1" "0")))
         (cat (c/hex-encode u) "|" (c/hex-encode a) "|" (c/hex-encode sig) "|" ok "|" bad)))
      ((equal op "XL")
       (let* ((k (hd (nth 1 ps)))
              (z (hd (nth 2 ps)))
              (valid-big-sig (hd (nth 3 ps)))
              (big-path (nth 4 ps))
              (big-msg (mmap-file big-path))
              (u (uw (x/xeddsa-public-key k)))
              (sk (match (x/xed25519-sign-key k) ((res/Ok v) v) ((res/Err e) (error e))))
              (vk (x/xed25519-verify-key-of sk))
              (t0 (sys-time-ns))
              (r1 (is-err (x/xeddsa-sign k big-msg z)))
              (r2 (is-err (x/xed25519-sign sk big-msg z)))
              (r3 (if (x/xeddsa-verify u big-msg valid-big-sig) "0" "1"))
              (r4 (if (x/xed25519-verify vk big-msg valid-big-sig) "0" "1"))
              (dt (fx- (sys-time-ns) t0))
              (fast (if (fx< dt 100000000) "1" "0")))
         (cat r1 "|" r2 "|" r3 "|" r4 "|" fast)))
      ((equal op "B")
       (let* ((m (hd (nth 1 ps)))
              (k (hd (nth 2 ps)))
              (ctx (hd (nth 3 ps)))
              (off (dec->int (nth 4 ps)))
              (olen (dec->int (nth 5 ps)))
              (h (b3/blake3 m))
              (km (uw (b3/blake3-keyed k m)))
              (kx (uw (b3/blake3-keyed-xof k m 48)))
              (dk32 (uw (b3/blake3-derive-key ctx m 32)))
              (dk48 (uw (b3/blake3-derive-key ctx m 48)))
              (st (b3/blake3-update (b3/blake3-init) m))
              (xs (uw (b3/blake3-finalize-xof-seek st off olen)))
              (kv (if (b3/blake3-keyed-verify k m km) "1" "0")))
         (cat (c/hex-encode h) "|" (c/hex-encode km) "|" (c/hex-encode kx) "|"
              (c/hex-encode dk32) "|" (c/hex-encode dk48) "|" (c/hex-encode xs) "|" kv)))
      (t (error (cat "unknown op: " op))))))

(def- loop-lines ((lns (list str))) -> i64 (!io !fs-ro)
  (if (null lns) 0
    (let ((ln (car lns)))
      (if (fx> (len ln) 0)
        (print (handle-line ln))
        nil)
      (loop-lines (cdr lns)))))

(def main () (!io !fs-ro)
  (let* ((args (cdr (sys-argv)))
         (path (if (and (not (null args)) (equal (car args) "--"))
                 (car (cdr args))
                 (car args)))
         (raw (read-file path)))
    (loop-lines (split-ch raw "\n"))))
(main)
'''


def main() -> int:
    if not (os.path.isfile(ALIEN) and os.access(ALIEN, os.X_OK)):
        print(f"[SKIP] diff_crypto_xeddsa_blake3.py: {ALIEN} not found or not executable")
        return 0
    verify_python_blake3_oracle()
    has_openssl = init_openssl()
    rng = random.Random(20261218)
    with tempfile.TemporaryDirectory(prefix="diff_xb3_") as td:
        drv_src = os.path.join(td, "drv.aln")
        drv_bin = os.path.join(td, "drv_bin")
        req_file = os.path.join(td, "reqs.txt")
        big_file = os.path.join(td, "xeddsa_over_max_msg.bin")
        with open(drv_src, "w", encoding="utf-8") as f:
            f.write(DRIVER_ALN)
        subprocess.run(
            [ALIEN, "-O2", "--lib-dir", os.path.join(REPO, "lib"), "--file", drv_src, "--bin", drv_bin],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        # Create sparse 268,435,329-byte (max-msg-bytes + 1 = 256 MiB - 127 B) file via pure Python truncate (0 disk blocks).
        with open(big_file, "wb") as fp:
            fp.truncate(268_435_329)

        lines = []
        expected = []

        # 60 XEdDSA trials
        x_lens = [0, 1, 15, 16, 31, 32, 63, 64, 65, 128, 257, 1024, 4112]
        seen_sbits = set()
        for t in range(60):
            priv = rng.randbytes(32)
            z64 = rng.randbytes(64)
            mlen = x_lens[t] if t < len(x_lens) else rng.randint(0, 2048)
            msg = rng.randbytes(mlen)
            u, a_pub, sig, sbit = xeddsa_ref(priv, msg, z64, has_openssl)
            seen_sbits.add(sbit)
            lines.append(f"X|{priv.hex()}|{z64.hex()}|{msg.hex()}")
            expected.append(("X", t, f"{u.hex()}|{a_pub.hex()}|{sig.hex()}|1|0"))
        require(seen_sbits == {0, 1}, f"expected both sign bits, got {seen_sbits}")

        # Oversized XEdDSA message (268,435,329 B = max-msg-bytes + 1) paired with a genuine mathematically valid
        # signature: all 4 APIs must reject in O(1) (< 100 ms total) so removing any single guard fails this check.
        big_priv = rng.randbytes(32)
        big_z64 = rng.randbytes(64)
        valid_big_sig = xeddsa_ref_zero_msg(big_priv, 268_435_329, big_z64)
        lines.append(f"XL|{big_priv.hex()}|{big_z64.hex()}|{valid_big_sig.hex()}|{big_file}")
        expected.append(("XL", 0, "1|1|1|1|1"))

        # 60 BLAKE3 trials across all chunk/block/tree boundaries + high-offset seeks (incl. 2^32 carry & max 2^60 - 1)
        b_lens = [
            0, 1, 2, 3, 63, 64, 65, 127, 128, 129, 1023, 1024, 1025,
            2047, 2048, 2049, 3071, 3072, 3073, 4096, 5120, 6144, 7168, 8192, 8193, 16384, 16500,
        ]
        pinned_offsets = [
            0,
            1,
            63,
            64,
            ((1 << 32) - 1) * 64 + 37,  # exact 32-bit block-counter carry boundary
            (1 << 40) + 17,
            (1 << 60) - 65,
            (1 << 60) - 1,              # max 61-bit fixnum seek offset
        ]
        for t in range(60):
            mlen = b_lens[t] if t < len(b_lens) else rng.randint(0, 12000)
            msg = rng.randbytes(mlen)
            key = rng.randbytes(32)
            ctx_len = 2500 if t in (5, 15, 25) else rng.randint(0, 140)
            ctx = rng.randbytes(ctx_len)
            off = pinned_offsets[t] if t < len(pinned_offsets) else rng.choice([0, 1, 31, 63, 64, 65, 127, 255, 512, ((1 << 32) - 1) * 64 + 37, (1 << 60) - 1])
            olen = rng.choice([1, 16, 32, 48, 64, 65, 129, 192])
            h = b3_xof_seek_ref(msg, B3_IV, 0, 0, 32)
            kw = list(struct.unpack("<8I", key))
            km = b3_xof_seek_ref(msg, kw, KEYED_HASH, 0, 32)
            kx = b3_xof_seek_ref(msg, kw, KEYED_HASH, 0, 48)
            dk32 = b3_derive_key_ref(ctx, msg, 32)
            dk48 = b3_derive_key_ref(ctx, msg, 48)
            xs = b3_xof_seek_ref(msg, B3_IV, 0, off, olen)
            lines.append(f"B|{msg.hex()}|{key.hex()}|{ctx.hex()}|{off}|{olen}")
            expected.append(("B", t, f"{h.hex()}|{km.hex()}|{kx.hex()}|{dk32.hex()}|{dk48.hex()}|{xs.hex()}|1"))

        with open(req_file, "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")

        out = subprocess.check_output([drv_bin, "--", req_file], text=True).splitlines()
        require(len(out) == len(expected), f"line count mismatch: {len(out)} vs {len(expected)}")
        mismatches = 0
        for (kind, idx, exp), got in zip(expected, out):
            if got != exp:
                print(f"MISMATCH {kind}[{idx}]:\n  exp={exp}\n  got={got}", file=sys.stderr)
                mismatches += 1
        require(mismatches == 0, f"{mismatches} differential mismatches")
        # 60 XEdDSA * 5 + 4 oversized-message API guards (+ O(1) timing gate) + 60 BLAKE3 * 7 = 724 independent checks
        ossl_note = "OpenSSL X25519+Ed25519" if has_openssl else "pure-Python oracle (no libcrypto.so.3)"
        print(
            f"724 checks across 60 XEdDSA trials + 4 oversized-message (268,435,329 B) O(1) bounds checks ({ossl_note}, sign bits {sorted(seen_sbits)}) "
            f"+ 60 BLAKE3 trials (official-anchored recursive Merkle oracle, 0..16500 B, keyed/keyed-XOF/derive_key/high-offset seek up to 2^60-1), 0 mismatches"
        )
        print("CRYPTO_XEDDSA_BLAKE3_DIFF_OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
