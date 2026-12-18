#!/usr/bin/python3
"""Independent OpenSSL 3.5.9 differential oracle for lib/noise_pq.aln.

Compiles tests/crypto/noise_pq_test.aln at -O2 (--strict-types --caps none) and compares all 36
Alien-defined hybrid X25519 + ML-KEM-{512,768,1024} Noise suites (XX/IK/NK x AESGCM/ChaChaPoly x
SHA256/BLAKE2b) over 1 deterministic KAT trial + 2 seeded random trials per suite (864 checks total,
including bidirectional i->r and r->i rekey) bit for bit against an independent Python reference of
the same schedule backed by live OpenSSL 3.5.9 (libcrypto EVP for X25519, AES-256-GCM,
ChaCha20-Poly1305, and openssl CLI for ML-KEM-512/768/1024 keygen, deterministic encaps via hexikme,
and decaps; hashlib/hmac for SHA-256 and BLAKE2b).
"""

import ctypes
import hashlib
import hmac
import os
import random
import shutil
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ALIEN = os.path.join(REPO, "build", "alien")
TEST_FILE = os.path.join(REPO, "tests", "crypto", "noise_pq_test.aln")


def load_libcrypto():
    for name in ("libcrypto.so.3", "/usr/lib64/libcrypto.so.3", "/lib64/libcrypto.so.3"):
        try:
            lib = ctypes.CDLL(name)
            break
        except OSError:
            lib = None
    if lib is None:
        raise RuntimeError("libcrypto.so.3 not found; run with /usr/bin/python3")

    c_vp = ctypes.c_void_p
    c_i = ctypes.c_int
    c_sz = ctypes.c_size_t
    c_cp = ctypes.c_char_p
    c_ip = ctypes.POINTER(ctypes.c_int)
    c_szp = ctypes.POINTER(ctypes.c_size_t)

    lib.EVP_CIPHER_CTX_new.restype = c_vp
    lib.EVP_CIPHER_CTX_free.argtypes = [c_vp]
    lib.EVP_aes_256_gcm.restype = c_vp
    lib.EVP_chacha20_poly1305.restype = c_vp
    lib.EVP_EncryptInit_ex.argtypes = [c_vp, c_vp, c_vp, c_cp, c_cp]
    lib.EVP_EncryptInit_ex.restype = c_i
    lib.EVP_EncryptUpdate.argtypes = [c_vp, c_vp, c_ip, c_cp, c_i]
    lib.EVP_EncryptUpdate.restype = c_i
    lib.EVP_EncryptFinal_ex.argtypes = [c_vp, c_vp, c_ip]
    lib.EVP_EncryptFinal_ex.restype = c_i
    lib.EVP_CIPHER_CTX_ctrl.argtypes = [c_vp, c_i, c_i, c_vp]
    lib.EVP_CIPHER_CTX_ctrl.restype = c_i

    lib.EVP_PKEY_new_raw_private_key.argtypes = [c_i, c_vp, c_cp, c_sz]
    lib.EVP_PKEY_new_raw_private_key.restype = c_vp
    lib.EVP_PKEY_new_raw_public_key.argtypes = [c_i, c_vp, c_cp, c_sz]
    lib.EVP_PKEY_new_raw_public_key.restype = c_vp
    lib.EVP_PKEY_get_raw_public_key.argtypes = [c_vp, c_vp, c_szp]
    lib.EVP_PKEY_get_raw_public_key.restype = c_i
    lib.EVP_PKEY_free.argtypes = [c_vp]
    lib.EVP_PKEY_CTX_new.argtypes = [c_vp, c_vp]
    lib.EVP_PKEY_CTX_new.restype = c_vp
    lib.EVP_PKEY_CTX_free.argtypes = [c_vp]
    lib.EVP_PKEY_derive_init.argtypes = [c_vp]
    lib.EVP_PKEY_derive_init.restype = c_i
    lib.EVP_PKEY_derive_set_peer.argtypes = [c_vp, c_vp]
    lib.EVP_PKEY_derive_set_peer.restype = c_i
    lib.EVP_PKEY_derive.argtypes = [c_vp, c_vp, c_szp]
    lib.EVP_PKEY_derive.restype = c_i
    return lib


LIB = None
NID_X25519 = 1034
EVP_CTRL_AEAD_SET_IVLEN = 0x9
EVP_CTRL_AEAD_GET_TAG = 0x10


def preflight():
    """Check build/alien, OpenSSL 3.5+ ML-KEM CLI, and libcrypto EVP before compiling fixtures."""
    global LIB
    if not (os.path.isfile(ALIEN) and os.access(ALIEN, os.X_OK)):
        print(f"[SKIP] diff_noise_pq_openssl.py: {ALIEN} not found or not executable")
        return False
    if shutil.which("openssl") is None:
        print("[SKIP] diff_noise_pq_openssl.py: openssl CLI not found on PATH")
        return False
    try:
        probe = subprocess.run(
            ["openssl", "genpkey", "-algorithm", "ML-KEM-512", "-outform", "DER"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError as exc:
        print(f"[SKIP] diff_noise_pq_openssl.py: openssl CLI unavailable ({exc})")
        return False
    if probe.returncode != 0:
        print("[SKIP] diff_noise_pq_openssl.py: openssl CLI lacks ML-KEM-512 support (requires OpenSSL 3.5+)")
        return False
    try:
        LIB = load_libcrypto()
    except (RuntimeError, OSError, AttributeError) as exc:
        print(f"[SKIP] diff_noise_pq_openssl.py: {exc}")
        return False
    return True


def ossl_x25519_pub(priv: bytes) -> bytes:
    pk = LIB.EVP_PKEY_new_raw_private_key(NID_X25519, None, priv, 32)
    assert pk
    try:
        buf = ctypes.create_string_buffer(32)
        n = ctypes.c_size_t(32)
        assert LIB.EVP_PKEY_get_raw_public_key(pk, buf, ctypes.byref(n)) == 1
        return buf.raw[: n.value]
    finally:
        LIB.EVP_PKEY_free(pk)


def ossl_x25519(priv: bytes, pub: bytes) -> bytes:
    sk = LIB.EVP_PKEY_new_raw_private_key(NID_X25519, None, priv, 32)
    pk = LIB.EVP_PKEY_new_raw_public_key(NID_X25519, None, pub, 32)
    ctx = LIB.EVP_PKEY_CTX_new(sk, None)
    assert sk and pk and ctx
    try:
        assert LIB.EVP_PKEY_derive_init(ctx) == 1
        assert LIB.EVP_PKEY_derive_set_peer(ctx, pk) == 1
        out = ctypes.create_string_buffer(32)
        n = ctypes.c_size_t(32)
        assert LIB.EVP_PKEY_derive(ctx, out, ctypes.byref(n)) == 1
        return out.raw[: n.value]
    finally:
        LIB.EVP_PKEY_CTX_free(ctx)
        LIB.EVP_PKEY_free(pk)
        LIB.EVP_PKEY_free(sk)


def ossl_aead_encrypt(cipher_name: str, key: bytes, nonce: bytes, ad: bytes, pt: bytes) -> bytes:
    ctx = LIB.EVP_CIPHER_CTX_new()
    assert ctx
    try:
        evp = LIB.EVP_aes_256_gcm() if cipher_name == "AESGCM" else LIB.EVP_chacha20_poly1305()
        assert LIB.EVP_EncryptInit_ex(ctx, evp, None, None, None) == 1
        assert LIB.EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_SET_IVLEN, 12, None) == 1
        assert LIB.EVP_EncryptInit_ex(ctx, None, None, key, nonce) == 1
        outlen = ctypes.c_int(0)
        if ad:
            assert LIB.EVP_EncryptUpdate(ctx, None, ctypes.byref(outlen), ad, len(ad)) == 1
        outlen = ctypes.c_int(0)
        ct_buf = ctypes.create_string_buffer(len(pt) + 16)
        if pt:
            assert LIB.EVP_EncryptUpdate(ctx, ct_buf, ctypes.byref(outlen), pt, len(pt)) == 1
        finlen = ctypes.c_int(0)
        assert LIB.EVP_EncryptFinal_ex(ctx, ctypes.byref(ct_buf, outlen.value), ctypes.byref(finlen)) == 1
        tag = ctypes.create_string_buffer(16)
        assert LIB.EVP_CIPHER_CTX_ctrl(ctx, EVP_CTRL_AEAD_GET_TAG, 16, tag) == 1
        return ct_buf.raw[: outlen.value + finlen.value] + tag.raw
    finally:
        LIB.EVP_CIPHER_CTX_free(ctx)


_KEM_KEY_CACHE = {}
_KEM_ENC_CACHE = {}


def ossl_mlkem_keygen(level: int, seed: bytes, tmpdir: str):
    key = (level, seed)
    if key in _KEM_KEY_CACHE:
        return _KEM_KEY_CACHE[key]
    alg = f"ML-KEM-{level}"
    tag = hashlib.sha256(seed).hexdigest()[:12]
    priv_pem = os.path.join(tmpdir, f"priv_{level}_{tag}.pem")
    pub_der = os.path.join(tmpdir, f"pub_{level}_{tag}.der")
    subprocess.run(
        ["openssl", "genpkey", "-algorithm", alg, "-pkeyopt", f"hexseed:{seed.hex()}", "-out", priv_pem],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    subprocess.run(
        ["openssl", "pkey", "-in", priv_pem, "-pubout", "-outform", "DER", "-out", pub_der],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    der = open(pub_der, "rb").read()
    ek_len = {512: 800, 768: 1184, 1024: 1568}[level]
    ek = der[-ek_len:]
    _KEM_KEY_CACHE[key] = (ek, priv_pem, pub_der)
    return _KEM_KEY_CACHE[key]


def ossl_mlkem_encaps(level: int, pub_der: str, coin: bytes, tmpdir: str):
    key = (level, pub_der, coin)
    if key in _KEM_ENC_CACHE:
        return _KEM_ENC_CACHE[key]
    tag = hashlib.sha256(pub_der.encode() + coin).hexdigest()[:12]
    ct_f = os.path.join(tmpdir, f"ct_{level}_{tag}.bin")
    ss_f = os.path.join(tmpdir, f"ss_{level}_{tag}.bin")
    subprocess.run(
        [
            "openssl", "pkeyutl", "-encap", "-pubin", "-inkey", pub_der, "-keyform", "DER",
            "-pkeyopt", f"hexikme:{coin.hex()}", "-out", ct_f, "-secret", ss_f,
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    ct = open(ct_f, "rb").read()
    ss = open(ss_f, "rb").read()
    _KEM_ENC_CACHE[key] = (ct, ss)
    return ct, ss


def ossl_mlkem_decaps(priv_pem: str, ct: bytes, tmpdir: str) -> bytes:
    ct_f = os.path.join(tmpdir, "dec_ct.bin")
    ss_f = os.path.join(tmpdir, "dec_ss.bin")
    open(ct_f, "wb").write(ct)
    subprocess.run(
        ["openssl", "pkeyutl", "-decap", "-inkey", priv_pem, "-in", ct_f, "-out", ss_f],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return open(ss_f, "rb").read()


class PyCipherState:
    def __init__(self, cipher_name: str, key=None):
        self.cipher_name = cipher_name
        self.key = key
        self.n = 0

    def _nonce(self, n: int) -> bytes:
        if self.cipher_name == "AESGCM":
            return b"\x00\x00\x00\x00" + n.to_bytes(8, "big")
        return b"\x00\x00\x00\x00" + n.to_bytes(8, "little")

    def encrypt_with_ad(self, ad: bytes, pt: bytes) -> bytes:
        if self.key is None:
            return pt
        ct = ossl_aead_encrypt(self.cipher_name, self.key, self._nonce(self.n), ad, pt)
        self.n += 1
        return ct

    def rekey(self):
        self.key = ossl_aead_encrypt(self.cipher_name, self.key, self._nonce((1 << 64) - 1), b"", b"\x00" * 32)[:32]


class PySymmetricState:
    def __init__(self, proto_name: str, cipher_name: str, hash_name: str):
        self.cipher_name = cipher_name
        self.hash_name = hash_name
        self.hashlen = 64 if hash_name == "BLAKE2b" else 32
        b = proto_name.encode("ascii")
        self.h = b + b"\x00" * (self.hashlen - len(b)) if len(b) <= self.hashlen else self._hash(b)
        self.ck = self.h
        self.cs = PyCipherState(cipher_name, None)

    def _hash(self, data: bytes) -> bytes:
        return hashlib.blake2b(data, digest_size=64).digest() if self.hash_name == "BLAKE2b" else hashlib.sha256(data).digest()

    def _hmac(self, key: bytes, data: bytes) -> bytes:
        d = hashlib.blake2b if self.hash_name == "BLAKE2b" else hashlib.sha256
        return hmac.new(key, data, d).digest()

    def _hkdf2(self, ck: bytes, ikm: bytes):
        tk = self._hmac(ck, ikm)
        o1 = self._hmac(tk, b"\x01")
        o2 = self._hmac(tk, o1 + b"\x02")
        return o1, o2

    def mix_hash(self, data: bytes):
        self.h = self._hash(self.h + data)

    def mix_key(self, ikm: bytes):
        self.ck, temp_k = self._hkdf2(self.ck, ikm)
        self.cs = PyCipherState(self.cipher_name, temp_k[:32])

    def encrypt_and_hash(self, pt: bytes) -> bytes:
        ct = self.cs.encrypt_with_ad(self.h, pt)
        self.mix_hash(ct)
        return ct

    def split(self):
        k1, k2 = self._hkdf2(self.ck, b"")
        return PyCipherState(self.cipher_name, k1[:32]), PyCipherState(self.cipher_name, k2[:32])


def run_oracle(proto_name, pat, lvl, cip, hsh, prol, si_priv, sr_priv, sr_pq_seed, ei_priv, er_priv, pqe_seed, skem_coin, ekem_coin, p0, p1, p2, tp_i, tp_r, tmpdir):
    si_pub = ossl_x25519_pub(si_priv)
    sr_pub = ossl_x25519_pub(sr_priv)
    ei_pub = ossl_x25519_pub(ei_priv)
    er_pub = ossl_x25519_pub(er_priv)
    sr_ek, sr_pem, sr_pub_der = ossl_mlkem_keygen(lvl, sr_pq_seed, tmpdir)
    pqe_ek, pqe_pem, pqe_pub_der = ossl_mlkem_keygen(lvl, pqe_seed, tmpdir)

    ss = PySymmetricState(proto_name, cip, hsh)
    ss.mix_hash(prol)
    if pat in ("IK", "NK"):
        ss.mix_hash(sr_pub)
        ss.mix_hash(sr_ek)

    if pat == "XX":
        # msg 0: -> e, pqe
        ss.mix_hash(ei_pub)
        wire_pqe = ss.encrypt_and_hash(pqe_ek)
        m0 = ei_pub + wire_pqe + ss.encrypt_and_hash(p0)
        # msg 1: <- e, ee, ekem, s, es
        ss.mix_hash(er_pub)
        ss.mix_key(ossl_x25519(er_priv, ei_pub))
        ct_e, ss_e = ossl_mlkem_encaps(lvl, pqe_pub_der, ekem_coin, tmpdir)
        assert ossl_mlkem_decaps(pqe_pem, ct_e, tmpdir) == ss_e
        wire_ekem = ss.encrypt_and_hash(ct_e)
        ss.mix_key(ss_e)
        wire_rs = ss.encrypt_and_hash(sr_pub)
        ss.mix_key(ossl_x25519(sr_priv, ei_pub))
        m1 = er_pub + wire_ekem + wire_rs + ss.encrypt_and_hash(p1)
        # msg 2: -> s, se
        wire_is = ss.encrypt_and_hash(si_pub)
        ss.mix_key(ossl_x25519(si_priv, er_pub))
        m2 = wire_is + ss.encrypt_and_hash(p2)
    else:
        # msg 0: -> e, es, skem, pqe [, s, ss]
        ss.mix_hash(ei_pub)
        ss.mix_key(ossl_x25519(ei_priv, sr_pub))
        ct_s, ss_s = ossl_mlkem_encaps(lvl, sr_pub_der, skem_coin, tmpdir)
        assert ossl_mlkem_decaps(sr_pem, ct_s, tmpdir) == ss_s
        wire_skem = ss.encrypt_and_hash(ct_s)
        ss.mix_key(ss_s)
        wire_pqe = ss.encrypt_and_hash(pqe_ek)
        if pat == "IK":
            wire_is = ss.encrypt_and_hash(si_pub)
            ss.mix_key(ossl_x25519(si_priv, sr_pub))
            m0 = ei_pub + wire_skem + wire_pqe + wire_is + ss.encrypt_and_hash(p0)
        else:
            m0 = ei_pub + wire_skem + wire_pqe + ss.encrypt_and_hash(p0)
        # msg 1: <- e, ee [, se], ekem
        ss.mix_hash(er_pub)
        ss.mix_key(ossl_x25519(er_priv, ei_pub))
        if pat == "IK":
            ss.mix_key(ossl_x25519(er_priv, si_pub))
        ct_e, ss_e = ossl_mlkem_encaps(lvl, pqe_pub_der, ekem_coin, tmpdir)
        assert ossl_mlkem_decaps(pqe_pem, ct_e, tmpdir) == ss_e
        wire_ekem = ss.encrypt_and_hash(ct_e)
        ss.mix_key(ss_e)
        m1 = er_pub + wire_ekem + ss.encrypt_and_hash(p1)
        m2 = b""

    cs_i2r, cs_r2i = ss.split()
    ct_i2r = cs_i2r.encrypt_with_ad(b"", tp_i)
    ct_r2i = cs_r2i.encrypt_with_ad(b"", tp_r)
    cs_i2r.rekey()
    ct_i2r_rk = cs_i2r.encrypt_with_ad(b"", tp_i)
    cs_r2i.rekey()
    ct_r2i_rk = cs_r2i.encrypt_with_ad(b"", tp_r)
    return [m0.hex(), m1.hex(), m2.hex(), ss.h.hex(), ct_i2r.hex(), ct_r2i.hex(), ct_i2r_rk.hex(), ct_r2i_rk.hex()]


def det_bytes(n: int, seed: int, step: int) -> bytes:
    return bytes((seed + i * step) & 0xFF for i in range(n))


def main():
    if not preflight():
        return
    with tempfile.TemporaryDirectory(prefix="diff_noise_pq_") as tmpdir:
        bin_path = os.path.join(tmpdir, "noise_pq_bin")
        subprocess.run(
            [ALIEN, "-O2", "--strict-types", "--caps", "none", "--lib-dir", os.path.join(REPO, "lib"),
             "--file", TEST_FILE, "--bin", bin_path],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        ver = subprocess.check_output(["openssl", "version"], text=True).strip()
        print(f"[INFO] {ver}")

        rng = random.Random(20261218)
        trials = [
            (
                b"alien-pq-noise-v1",
                det_bytes(32, 11, 13), det_bytes(32, 22, 13), det_bytes(64, 33, 17),
                det_bytes(32, 44, 19), det_bytes(32, 55, 23), det_bytes(64, 66, 29),
                det_bytes(32, 77, 31), det_bytes(32, 88, 37),
                b"hello-pq-0", b"reply-pq-1", b"final-pq-2",
                b"transport-initiator-to-responder", b"transport-responder-to-initiator",
            ),
            (
                b"",
                rng.randbytes(32), rng.randbytes(32), rng.randbytes(64),
                rng.randbytes(32), rng.randbytes(32), rng.randbytes(64),
                rng.randbytes(32), rng.randbytes(32),
                b"", b"", b"",
                b"", rng.randbytes(17),
            ),
            (
                rng.randbytes(97),
                rng.randbytes(32), rng.randbytes(32), rng.randbytes(64),
                rng.randbytes(32), rng.randbytes(32), rng.randbytes(64),
                rng.randbytes(32), rng.randbytes(32),
                rng.randbytes(257), rng.randbytes(63), rng.randbytes(129),
                rng.randbytes(513), rng.randbytes(384),
            ),
        ]

        checks = 0
        kats = {}
        for t_idx, (prol, si_priv, sr_priv, sr_pq_seed, ei_priv, er_priv, pqe_seed, skem_coin, ekem_coin, p0, p1, p2, tp_i, tp_r) in enumerate(trials):
            for pat in ("XX", "IK", "NK"):
                for lvl in (512, 768, 1024):
                    for cip in ("AESGCM", "ChaChaPoly"):
                        for hsh in ("SHA256", "BLAKE2b"):
                            name = f"Noise_{pat}_25519+MLKEM{lvl}_{cip}_{hsh}"
                            want = run_oracle(
                                name, pat, lvl, cip, hsh, prol,
                                si_priv, sr_priv, sr_pq_seed, ei_priv, er_priv,
                                pqe_seed, skem_coin, ekem_coin, p0, p1, p2, tp_i, tp_r, tmpdir,
                            )
                            req = "|".join([
                                name, pat, str(lvl), prol.hex(),
                                si_priv.hex(), sr_priv.hex(), sr_pq_seed.hex(),
                                ei_priv.hex(), er_priv.hex(), pqe_seed.hex(),
                                skem_coin.hex(), ekem_coin.hex(),
                                p0.hex(), p1.hex(), p2.hex(), tp_i.hex(), tp_r.hex(),
                            ])
                            out = subprocess.check_output(
                                [bin_path, "--call", "rpc", "--args", f'("{req}")'], text=True
                            ).strip()
                            if out.startswith('"') and out.endswith('"'):
                                out = out[1:-1]
                            got = out.split("|")
                            assert len(got) == 8, f"{name}: bad rpc reply len={len(got)}"
                            fields = ("m0", "m1", "m2", "h", "ct_i2r", "ct_r2i", "ct_i2r_rk", "ct_r2i_rk")
                            for fld, g, w in zip(fields, got, want):
                                if g != w:
                                    print(f"MISMATCH trial={t_idx} {name} {fld}:\n  got ={g[:80]}\n  want={w[:80]}", file=sys.stderr)
                                    sys.exit(1)
                                checks += 1
                            if t_idx == 0 and cip == "AESGCM" and hsh == "SHA256":
                                digest = hashlib.sha256(b"".join(bytes.fromhex(x) for x in want)).hexdigest()
                                kats[(pat, lvl)] = digest

        for k, v in sorted(kats.items()):
            print(f"[KAT] {k[0]}-{k[1]}: {v}")
        print(f"\n{checks} checks across 36 suites x {len(trials)} trials, 0 mismatches, 0 skips")
        print("NOISE_PQ_DIFF_OK")


if __name__ == "__main__":
    main()
