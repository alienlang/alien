#!/usr/bin/python3
"""Differential oracle: exp.crypto_safe RFC 8452 AES-256-GCM-SIV vs OpenSSL 3.5+ libcrypto (EVP AES-256-GCM-SIV).

Python only drives the pure Alien test binary (tests/crypto/crypto_safe_suite.aln, --caps none) and calls OpenSSL
libcrypto through ctypes as an independent external oracle; no Python crypto packages are used. Seeded random cases
cover empty / partial / multi-block plaintexts and AAD, deliberate nonce reuse, and tamper rejection (a flipped
ciphertext, tag or AAD byte must fail in both implementations), across -O1, -O2, GC64K and aarch64-linux
(qemu-aarch64, [SKIP] when absent).
"""

import argparse
import ctypes
import json
import pathlib
import random
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
MARKER = "ALL_GCM_SIV_OPENSSL_DIFF_OK"


def load_openssl():
    """Return (libcrypto, cipher) or None when libcrypto 3 or its AES-256-GCM-SIV implementation is unavailable."""
    try:
        lib = ctypes.CDLL("libcrypto.so.3")
    except OSError:
        return None
    vp, ci, cp = ctypes.c_void_p, ctypes.c_int, ctypes.c_char_p
    lib.EVP_CIPHER_fetch.restype = vp
    lib.EVP_CIPHER_fetch.argtypes = [vp, cp, cp]
    lib.EVP_CIPHER_CTX_new.restype = vp
    lib.EVP_CIPHER_CTX_free.argtypes = [vp]
    for name in ("EVP_EncryptInit_ex", "EVP_DecryptInit_ex"):
        getattr(lib, name).argtypes = [vp, vp, vp, cp, cp]
    for name in ("EVP_EncryptUpdate", "EVP_DecryptUpdate"):
        getattr(lib, name).argtypes = [vp, cp, ctypes.POINTER(ci), cp, ci]
    for name in ("EVP_EncryptFinal_ex", "EVP_DecryptFinal_ex"):
        getattr(lib, name).argtypes = [vp, cp, ctypes.POINTER(ci)]
    lib.EVP_CIPHER_CTX_ctrl.argtypes = [vp, ci, ci, vp]
    cipher = lib.EVP_CIPHER_fetch(None, b"AES-256-GCM-SIV", None)
    return (lib, cipher) if cipher else None


def ossl_seal(oss, key, nonce, aad, pt):
    lib, cipher = oss
    ctx, n = lib.EVP_CIPHER_CTX_new(), ctypes.c_int(0)
    try:
        assert lib.EVP_EncryptInit_ex(ctx, cipher, None, key, nonce) == 1
        if aad:
            assert lib.EVP_EncryptUpdate(ctx, None, ctypes.byref(n), aad, len(aad)) == 1
        buf = ctypes.create_string_buffer(len(pt) + 16)
        assert lib.EVP_EncryptUpdate(ctx, buf, ctypes.byref(n), pt, len(pt)) == 1
        ct = buf.raw[:n.value]
        assert lib.EVP_EncryptFinal_ex(ctx, buf, ctypes.byref(n)) == 1
        tag = ctypes.create_string_buffer(16)
        assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x10, 16, tag) == 1
        return ct + tag.raw
    finally:
        lib.EVP_CIPHER_CTX_free(ctx)


def ossl_open(oss, key, nonce, aad, ct_tag):
    """Plaintext, or None when OpenSSL rejects the tag."""
    lib, cipher = oss
    ctx, n = lib.EVP_CIPHER_CTX_new(), ctypes.c_int(0)
    try:
        ct, tag = ct_tag[:-16], ct_tag[-16:]
        assert lib.EVP_DecryptInit_ex(ctx, cipher, None, key, nonce) == 1
        assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x11, 16, ctypes.c_char_p(tag)) == 1
        if aad:
            assert lib.EVP_DecryptUpdate(ctx, None, ctypes.byref(n), aad, len(aad)) == 1
        buf = ctypes.create_string_buffer(len(ct) + 16)
        if lib.EVP_DecryptUpdate(ctx, buf, ctypes.byref(n), ct, len(ct)) != 1:
            return None
        pt = buf.raw[:n.value]
        return pt if lib.EVP_DecryptFinal_ex(ctx, buf, ctypes.byref(n)) == 1 else None
    finally:
        lib.EVP_CIPHER_CTX_free(ctx)


def run(*argv):
    result = subprocess.run(argv, cwd=ROOT, capture_output=True, timeout=300)
    if result.returncode:
        raise RuntimeError(f"{argv[0]} returned {result.returncode}: {result.stderr.decode(errors='replace')[:2000]}")
    return result.stdout


def rpc(binary, entry, *args):
    encoded = "(" + " ".join(json.dumps(x.hex()) for x in args) + ")"
    return json.loads(run(*binary, "--call", entry, "--args", encoded))


def cases(seed, count):
    rng = random.Random(seed)
    lengths = (0, 1, 15, 16, 17, 31, 32, 33, 47, 48, 49, 64, 95, 96, 97, 255, 1000)
    for i in range(count):
        key, nonce = rng.randbytes(32), rng.randbytes(12)
        pt = rng.randbytes(lengths[i % len(lengths)] if i < len(lengths) else rng.randrange(0, 300))
        aad = rng.randbytes((0, 1, 16, 33)[i % 4] if i < 8 else rng.randrange(0, 80))
        yield key, nonce, aad, pt


def check_mode(oss, binary, args, mode):
    checks = 0
    for key, nonce, aad, pt in cases(args.seed, args.cases):
        want = ossl_seal(oss, key, nonce, aad, pt)
        got = rpc(binary, "oracle-siv-seal", key, nonce, aad, pt)
        if got != want.hex():
            raise RuntimeError(f"{mode}: seal mismatch len(pt)={len(pt)} len(aad)={len(aad)}: {got} != {want.hex()}")
        if rpc(binary, "oracle-siv-open", key, nonce, aad, want) != pt.hex():
            raise RuntimeError(f"{mode}: Alien failed to open an OpenSSL ciphertext (len(pt)={len(pt)})")
        # Nonce reuse: a different message under the same (key, nonce) still matches OpenSSL and differs.
        other = pt + b"\x01"
        want2 = ossl_seal(oss, key, nonce, aad, other)
        if rpc(binary, "oracle-siv-seal", key, nonce, aad, other) != want2.hex() or want2[-16:] == want[-16:]:
            raise RuntimeError(f"{mode}: nonce-reuse case mismatch")
        pos = len(want) - 1 if not pt else len(pt) // 2
        for label, (n, a, c) in (("ct/tag byte", (nonce, aad, want[:pos] + bytes([want[pos] ^ 1]) + want[pos + 1:])),
                                 ("aad", (nonce, aad + b"x", want)),
                                 ("nonce", (bytes([nonce[0] ^ 1]) + nonce[1:], aad, want))):
            if ossl_open(oss, key, n, a, c) is not None:
                raise RuntimeError(f"{mode}: OpenSSL accepted tampered {label}")
            if not rpc(binary, "oracle-siv-open", key, n, a, c).startswith("ERR "):
                raise RuntimeError(f"{mode}: Alien accepted tampered {label}")
        checks += 7
    print(f"[PASS] {mode}: {checks} AES-256-GCM-SIV OpenSSL checks", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cases", type=int, default=24, help="random cases per build mode")
    parser.add_argument("--seed", type=int, default=8452, help="reproducible fixture seed")
    parser.add_argument("--require", action="store_true", help="fail instead of skipping without OpenSSL GCM-SIV")
    args = parser.parse_args()
    oss = load_openssl()
    if oss is None:
        print(f"[{'FAIL' if args.require else 'SKIP'}] diff_gcm_siv_openssl: libcrypto.so.3 with AES-256-GCM-SIV not found")
        return int(args.require)
    alien = ROOT / "build" / "alien"
    if not alien.exists():
        print("[FAIL] diff_gcm_siv_openssl: build/alien not found")
        return 1
    qemu = shutil.which("qemu-aarch64")
    with tempfile.TemporaryDirectory(prefix="alien-gcm-siv-") as directory:
        binary = pathlib.Path(directory) / "siv"
        for opt, target in (("-O1", "x86-64-linux"), ("-O2", "x86-64-linux"),
                            ("-O1", "aarch64-linux"), ("-O2", "aarch64-linux")):
            emulated = target == "aarch64-linux"
            if emulated and not qemu:
                print(f"[SKIP] diff_gcm_siv_openssl {target} {opt}: qemu-aarch64 not found")
                continue
            run(str(alien), opt, "--target", target, "--strict-types", "--caps", "none", "--lib-dir", "lib",
                "--file", "tests/crypto/crypto_safe_suite.aln", "--bin", str(binary))
            prefix = (qemu, str(binary)) if emulated else (str(binary),)
            check_mode(oss, prefix, args, f"{target} {opt}")
            if not emulated and opt == "-O2":
                check_mode(oss, (*prefix, "--gc-size", "65536"), args, f"{target} -O2 GC64K")
    print(MARKER)
    return 0


if __name__ == "__main__":
    sys.exit(main())
