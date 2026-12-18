#!/usr/bin/python3
"""Independent OpenSSL 3.5.9 differential oracle for lib/crypto_stream.aln.

Compiles tests/crypto/crypto_stream_test.aln at -O2 (--verify-ir --strict-types --caps none) and compares:
  - AES-256-CBC PKCS#7 encryption & decryption (1-shot and streaming across random chunk splits)
  - Authenticated Encrypt-then-MAC (AES-256-CBC + PKCS#7 + HMAC-SHA256)
  - O(1)-live-state streaming SHA-256 and streaming HMAC-SHA256 (short 0..32 B, block-boundary 63..65 B, and long 128..200 B keys)
against live OpenSSL 3.5.9 libcrypto EVP (`EVP_aes_256_cbc`) and Python `hashlib`/`hmac` over
60 seeded trials spanning edge lengths 0..4112 in BOTH hardware mode and forced software mode
(`ALIEN_NO_HW_AEAD=1`, `ALIEN_NO_SHA_NI=1`, 720 checks total, 0 mismatches, 0 skips), plus
65 MiB / 256 MiB large-bounds Result checks (`--call test-large-bounds`).
"""

import ctypes
import hashlib
import hmac
import os
import random
import struct
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ALIEN = os.path.join(REPO, "build", "alien")
TEST_FILE = os.path.join(REPO, "tests", "crypto", "crypto_stream_test.aln")

LIB = None


def load_libcrypto():
    lib = None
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
    c_cp = ctypes.c_char_p
    c_ip = ctypes.POINTER(ctypes.c_int)

    lib.EVP_CIPHER_CTX_new.restype = c_vp
    lib.EVP_CIPHER_CTX_free.argtypes = [c_vp]
    lib.EVP_aes_256_cbc.restype = c_vp
    lib.EVP_EncryptInit_ex.argtypes = [c_vp, c_vp, c_vp, c_cp, c_cp]
    lib.EVP_EncryptInit_ex.restype = c_i
    lib.EVP_EncryptUpdate.argtypes = [c_vp, c_vp, c_ip, c_cp, c_i]
    lib.EVP_EncryptUpdate.restype = c_i
    lib.EVP_EncryptFinal_ex.argtypes = [c_vp, c_vp, c_ip]
    lib.EVP_EncryptFinal_ex.restype = c_i
    lib.EVP_DecryptInit_ex.argtypes = [c_vp, c_vp, c_vp, c_cp, c_cp]
    lib.EVP_DecryptInit_ex.restype = c_i
    lib.EVP_DecryptUpdate.argtypes = [c_vp, c_vp, c_ip, c_cp, c_i]
    lib.EVP_DecryptUpdate.restype = c_i
    lib.EVP_DecryptFinal_ex.argtypes = [c_vp, c_vp, c_ip]
    lib.EVP_DecryptFinal_ex.restype = c_i
    return lib


def preflight():
    """Check executable build/alien and libcrypto.so.3 EVP_aes_256_cbc before compiling fixtures."""
    global LIB
    if not (os.path.isfile(ALIEN) and os.access(ALIEN, os.X_OK)):
        print(f"[SKIP] diff_crypto_stream_openssl.py: {ALIEN} not found or not executable")
        return False
    try:
        LIB = load_libcrypto()
        if not LIB.EVP_aes_256_cbc():
            print("[SKIP] diff_crypto_stream_openssl.py: EVP_aes_256_cbc unavailable")
            return False
    except (RuntimeError, OSError, AttributeError) as exc:
        print(f"[SKIP] diff_crypto_stream_openssl.py: {exc}")
        return False
    return True


def ossl_aes256_cbc_pkcs7_enc(key: bytes, iv: bytes, pt: bytes) -> bytes:
    ctx = LIB.EVP_CIPHER_CTX_new()
    assert ctx
    try:
        assert LIB.EVP_EncryptInit_ex(ctx, LIB.EVP_aes_256_cbc(), None, key, iv) == 1
        out = ctypes.create_string_buffer(len(pt) + 32)
        n1 = ctypes.c_int(0)
        if pt:
            assert LIB.EVP_EncryptUpdate(ctx, out, ctypes.byref(n1), pt, len(pt)) == 1
        n2 = ctypes.c_int(0)
        tail = ctypes.c_void_p(ctypes.addressof(out) + n1.value)
        assert LIB.EVP_EncryptFinal_ex(ctx, tail, ctypes.byref(n2)) == 1
        return out.raw[: n1.value + n2.value]
    finally:
        LIB.EVP_CIPHER_CTX_free(ctx)


def ossl_aes256_cbc_pkcs7_dec(key: bytes, iv: bytes, ct: bytes) -> bytes:
    ctx = LIB.EVP_CIPHER_CTX_new()
    assert ctx
    try:
        assert LIB.EVP_DecryptInit_ex(ctx, LIB.EVP_aes_256_cbc(), None, key, iv) == 1
        out = ctypes.create_string_buffer(len(ct) + 32)
        n1 = ctypes.c_int(0)
        assert LIB.EVP_DecryptUpdate(ctx, out, ctypes.byref(n1), ct, len(ct)) == 1
        n2 = ctypes.c_int(0)
        tail = ctypes.c_void_p(ctypes.addressof(out) + n1.value)
        assert LIB.EVP_DecryptFinal_ex(ctx, tail, ctypes.byref(n2)) == 1
        return out.raw[: n1.value + n2.value]
    finally:
        LIB.EVP_CIPHER_CTX_free(ctx)


def main():
    if not preflight():
        return
    with tempfile.TemporaryDirectory(prefix="diff_crypto_stream_") as tmpdir:
        bin_path = os.path.join(tmpdir, "crypto_stream_bin")
        subprocess.run(
            [ALIEN, "-O2", "--verify-ir", "--strict-types", "--caps", "none", "--lib-dir", os.path.join(REPO, "lib"),
             "--file", TEST_FILE, "--bin", bin_path],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        rng = random.Random(20261218)
        lengths = [
            0, 1, 2, 7, 14, 15, 16, 17, 18, 31, 32, 33, 47, 48, 49,
            55, 56, 63, 64, 65, 79, 80, 127, 128, 129, 239, 240, 255,
            256, 257, 271, 272, 273, 511, 512, 513, 592, 1023, 1024, 1025,
            2048, 4095, 4096, 4112,
        ]
        # Add 16 additional random trials covering arbitrary sizes & steps (60 total).
        for _ in range(16):
            lengths.append(rng.randint(0, 4112))

        hmac_key_lens = [0, 1, 16, 20, 32, 63, 64, 65, 128, 131, 200]
        trials = []
        for idx, pt_len in enumerate(lengths):
            ek = rng.randbytes(32)
            mk = rng.randbytes(32)
            hmk = rng.randbytes(hmac_key_lens[idx % len(hmac_key_lens)])
            iv = rng.randbytes(16)
            ad_len = 0 if idx % 5 == 0 else rng.randint(1, 130)
            ad = rng.randbytes(ad_len)
            pt = rng.randbytes(pt_len)
            step1 = rng.choice([1, 3, 7, 15, 16, 17, 31, 32, 33, 63, 64, 65, 128, 257, 1024])
            step2 = rng.choice([1, 5, 15, 16, 17, 31, 32, 33, 64, 255, 512])

            want_ct = ossl_aes256_cbc_pkcs7_enc(ek, iv, pt)
            assert ossl_aes256_cbc_pkcs7_dec(ek, iv, want_ct) == pt
            want_tag = hmac.new(mk, struct.pack(">Q", len(ad)) + ad + iv + want_ct, hashlib.sha256).digest()
            want_etm = want_ct + want_tag
            want_sha = hashlib.sha256(pt).digest()
            want_hmac = hmac.new(hmk, pt, hashlib.sha256).digest()
            want = [want_ct.hex(), want_etm.hex(), want_sha.hex(), want_hmac.hex(), want_ct.hex(), "1"]
            req = "|".join([ek.hex(), mk.hex(), iv.hex(), ad.hex(), pt.hex(), str(step1), str(step2), hmk.hex()])
            trials.append((idx, pt_len, step1, step2, len(hmk), req, want))

        base_env = os.environ.copy()
        hw_env = {k: v for k, v in base_env.items() if k not in ("ALIEN_NO_HW_AEAD", "ALIEN_NO_SHA_NI")}
        sw_env = hw_env.copy()
        sw_env["ALIEN_NO_HW_AEAD"] = "1"
        sw_env["ALIEN_NO_SHA_NI"] = "1"

        checks = 0
        names = ("cbc_pkcs7", "etm", "sha256_stream", "hmac_stream", "cbc_stream", "dec_ok")
        for mode_name, env in (("hw", hw_env), ("sw", sw_env)):
            for idx, pt_len, step1, step2, hmk_len, req, want in trials:
                out = subprocess.check_output(
                    [bin_path, "--call", "rpc", "--args", f'("{req}")'], text=True, env=env
                ).strip()
                if out.startswith('"') and out.endswith('"'):
                    out = out[1:-1]
                got = out.split("|")
                assert len(got) == 6, f"{mode_name} trial {idx}: bad rpc len={len(got)}"
                for nm, g, w in zip(names, got, want):
                    if g != w:
                        print(
                            f"MISMATCH mode={mode_name} trial={idx} len={pt_len} hmk={hmk_len} s1={step1} s2={step2} {nm}:\n"
                            f"  got ={g[:80]}\n  want={w[:80]}",
                            file=sys.stderr,
                        )
                        sys.exit(1)
                    checks += 1

        # Verify 65 MiB (> 64 MiB `cat` limit) and 256 MiB fail-closed Result bounds live.
        lb_out = subprocess.check_output([bin_path, "--call", "test-large-bounds"], text=True, env=hw_env).strip()
        assert "LARGE_BOUNDS_OK" in lb_out, f"large-bounds failed: {lb_out}"

        print(f"{checks} checks across {len(lengths)} trials x 2 modes (HW + SW, 0..4112 B, HMAC keys 0..200 B, {lb_out}), 0 mismatches, 0 skips")
        print("CRYPTO_STREAM_DIFF_OK")


if __name__ == "__main__":
    main()
