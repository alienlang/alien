#!/usr/bin/python3
"""Differential oracle: NIST SP 800-38D §7.1 arbitrary-length IV AES-128/256-GCM vs OpenSSL 3.5+ libcrypto.

Drives the pure Alien test binary (tests/crypto/aes_gcm_any_iv_test.aln, --strict-types --caps none) across:
  - iv_len in {1, 7, 8, 11, 12, 13, 15, 16, 17, 20, 31, 32, 48, 60, 64, 128}
  - pt_len in {0, 1, 15, 16, 17, 32, 64, 100, 1024}
  - aad_len in {0, 1, 16, 33}
for both AES-128 and AES-256 (1,152 cells, seal + open + 4-way tamper rejection), comparing chained SHA-256
digests per iv_len against OpenSSL EVP_aes_{128,256}_gcm across:
  - x86-64 -O2 hardware (default AVX-512/VAES/AES-NI)
  - x86-64 -O2 ALIEN_NO_HW_AEAD=2 (4-block AES-NI)
  - x86-64 -O2 ALIEN_NO_HW_AEAD=1 (portable software fallback)
  - x86-64 -O1 hardware and -O2 --gc-size 65536
  - aarch64-linux under qemu-aarch64 -cpu max (hardware AESE/PMULL and ALIEN_NO_HW_AEAD=1; [SKIP] if absent)
Also checks fail-closed rejection of empty IVs on -iv entrypoints and non-12-byte IVs on strict entrypoints.
"""

import ctypes
import hashlib
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
MARKER = "ALL_AES_GCM_ANY_IV_OPENSSL_DIFF_OK"
IV_LENS = (1, 7, 8, 11, 12, 13, 15, 16, 17, 20, 31, 32, 48, 60, 64, 128)
PT_LENS = (0, 1, 15, 16, 17, 32, 64, 100, 1024)
AAD_LENS = (0, 1, 16, 33)


def load_openssl():
    """Return libcrypto CDLL configured for EVP AES-GCM, or None if unavailable."""
    try:
        lib = ctypes.CDLL("libcrypto.so.3")
    except OSError:
        return None
    vp, ci, cp = ctypes.c_void_p, ctypes.c_int, ctypes.c_char_p
    lib.EVP_aes_128_gcm.restype = vp
    lib.EVP_aes_256_gcm.restype = vp
    lib.EVP_CIPHER_CTX_new.restype = vp
    lib.EVP_CIPHER_CTX_free.argtypes = [vp]
    lib.EVP_EncryptInit_ex.argtypes = [vp, vp, vp, cp, cp]
    lib.EVP_EncryptUpdate.argtypes = [vp, vp, ctypes.POINTER(ci), cp, ci]
    lib.EVP_EncryptFinal_ex.argtypes = [vp, vp, ctypes.POINTER(ci)]
    lib.EVP_CIPHER_CTX_ctrl.argtypes = [vp, ci, ci, vp]
    return lib


def ossl_gcm_seal(lib, key, iv, aad, pt):
    """Encrypt and tag with OpenSSL EVP AES-128/256-GCM supporting arbitrary positive IV lengths."""
    ci = ctypes.c_int
    cipher = lib.EVP_aes_128_gcm() if len(key) == 16 else lib.EVP_aes_256_gcm()
    ctx = lib.EVP_CIPHER_CTX_new()
    try:
        assert lib.EVP_EncryptInit_ex(ctx, cipher, None, None, None) == 1
        assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x9, len(iv), None) == 1
        assert lib.EVP_EncryptInit_ex(ctx, None, None, key, iv) == 1
        n = ci(0)
        if aad:
            assert lib.EVP_EncryptUpdate(ctx, None, ctypes.byref(n), aad, len(aad)) == 1
        buf = ctypes.create_string_buffer(len(pt) + 16)
        n1 = ci(0)
        if pt:
            assert lib.EVP_EncryptUpdate(ctx, buf, ctypes.byref(n1), pt, len(pt)) == 1
        n2 = ci(0)
        assert lib.EVP_EncryptFinal_ex(ctx, ctypes.byref(buf, n1.value), ctypes.byref(n2)) == 1
        tag = ctypes.create_string_buffer(16)
        assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x10, 16, tag) == 1
        return buf.raw[: n1.value + n2.value] + tag.raw
    finally:
        lib.EVP_CIPHER_CTX_free(ctx)


def pat(n, seed):
    """Deterministic byte generator matching pat(n, seed) in aes_gcm_any_iv_test.aln."""
    return bytes(((i * 13 + seed + (i >> 8)) & 255) for i in range(n))


def compute_oracle_rows(lib):
    """Compute expected ivl:hex128:hex256 lines from live OpenSSL."""
    rows = []
    for ivl in IV_LENS:
        acc128 = b""
        acc256 = b""
        for ptl in PT_LENS:
            for aadl in AAD_LENS:
                seed = ivl * 17 + ptl * 3 + aadl
                k128 = pat(16, seed + 1)
                k256 = pat(32, seed + 2)
                iv = pat(ivl, seed + 3)
                aad = pat(aadl, seed + 4)
                pt = pat(ptl, seed + 5)
                c128 = ossl_gcm_seal(lib, k128, iv, aad, pt)
                c256 = ossl_gcm_seal(lib, k256, iv, aad, pt)
                acc128 = hashlib.sha256(acc128 + c128).digest()
                acc256 = hashlib.sha256(acc256 + c256).digest()
        rows.append(f"{ivl}:{acc128.hex()}:{acc256.hex()}")
    return rows


def find_qemu():
    """Discover qemu-aarch64 via PATH or $HOME/{bin,.local/bin}."""
    p = shutil.which("qemu-aarch64")
    if p:
        return p
    home = os.environ.get("HOME", "")
    if home:
        for rel in ("bin/qemu-aarch64", ".local/bin/qemu-aarch64"):
            cand = os.path.join(home, rel)
            if os.path.isfile(cand) and os.access(cand, os.X_OK):
                return cand
    return None


def parse_alien_str_output(raw):
    """Unwrap Alien's printed quoted string (with \\n escapes) from --call output."""
    s = raw.strip()
    if len(s) >= 2 and s[0] == '"' and s[-1] == '"':
        s = s[1:-1]
    return s.replace("\\n", "\n").splitlines()


def run_main_check(label, argv, env_extra=None):
    """Run compiled binary --call main (NIST KATs, 3 wraparound positions, 257B IV) and assert ALL_TESTS_PASSED."""
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    res = subprocess.run(argv, cwd=ROOT, env=env, capture_output=True, text=True, timeout=300)
    if res.returncode != 0 or "ALL_TESTS_PASSED" not in res.stdout:
        raise RuntimeError(f"{label} main: rc={res.returncode} out={res.stdout!r} err={res.stderr[:500]!r}")


def run_check(label, argv, expected_rows, env_extra=None):
    """Run compiled binary --call main and --call matrix-digest, comparing per-ivlen digests with OpenSSL."""
    base = argv[:-2] if len(argv) >= 2 and argv[-2] == "--call" else argv
    run_main_check(label, base + ["--call", "main"], env_extra)
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    res = subprocess.run(argv, cwd=ROOT, env=env, capture_output=True, text=True, timeout=300)
    if res.returncode != 0:
        raise RuntimeError(f"{label}: exited {res.returncode}: {res.stderr[:1000]}")
    got = parse_alien_str_output(res.stdout)
    if got != expected_rows:
        for e, g in zip(expected_rows, got):
            if e != g:
                raise RuntimeError(f"{label}: mismatch:\n  want: {e}\n  got : {g}")
        raise RuntimeError(f"{label}: row count mismatch want={len(expected_rows)} got={len(got)}")
    print(f"[PASS] {label} (main + 1152 OpenSSL cells)")


def run_fatal_checks(binary):
    """Confirm fail-closed rejection on empty IVs and non-12-byte strict-API IVs."""
    cases = [
        "fatal-empty-iv-128-seal",
        "fatal-empty-iv-128-open",
        "fatal-empty-iv-256-seal",
        "fatal-empty-iv-256-open",
        "fatal-strict12-128",
        "fatal-strict12-256",
    ]
    for fn in cases:
        res = subprocess.run([binary, "--call", fn], cwd=ROOT, capture_output=True, text=True, timeout=30)
        if res.returncode == 0 or "AEAD: invalid nonce length" not in res.stderr:
            raise RuntimeError(
                f"fatal check {fn}: expected non-zero + 'AEAD: invalid nonce length', "
                f"got rc={res.returncode} stderr={res.stderr!r}"
            )
    print(f"[PASS] fatal nonce-length checks ({len(cases)} negative cases)")


def main():
    lib = load_openssl()
    if lib is None:
        print("[SKIP] diff_aes_gcm_any_iv_openssl: libcrypto.so.3 not found")
        return 0
    alien = ROOT / "build" / "alien"
    if not alien.is_file():
        raise RuntimeError(f"missing {alien}")
    src = ROOT / "tests" / "crypto" / "aes_gcm_any_iv_test.aln"
    expected_rows = compute_oracle_rows(lib)

    with tempfile.TemporaryDirectory(prefix="diff_aesgcm_iv_") as td:
        bin_o2 = os.path.join(td, "gcm_iv_o2")
        bin_o1 = os.path.join(td, "gcm_iv_o1")
        bin_a64 = os.path.join(td, "gcm_iv_a64")

        for opt, out in (("-O2", bin_o2), ("-O1", bin_o1)):
            r = subprocess.run(
                [str(alien), "--strict-types", "--caps", "none", "--lib-dir", "lib", opt, "--file", str(src), "--bin", out],
                cwd=ROOT,
                capture_output=True,
                text=True,
                timeout=300,
            )
            if r.returncode != 0:
                raise RuntimeError(f"compile {opt} failed: {r.stderr[:1000]}")

        run_check("x86-64 -O2 HW (default)", [bin_o2, "--call", "matrix-digest"], expected_rows)
        run_check("x86-64 -O2 HW (ALIEN_NO_HW_AEAD=3 VAES-256)", [bin_o2, "--call", "matrix-digest"], expected_rows, {"ALIEN_NO_HW_AEAD": "3"})
        run_check("x86-64 -O2 HW (ALIEN_NO_HW_AEAD=2 4-blk)", [bin_o2, "--call", "matrix-digest"], expected_rows, {"ALIEN_NO_HW_AEAD": "2"})
        run_check("x86-64 -O2 SW (ALIEN_NO_HW_AEAD=1)", [bin_o2, "--call", "matrix-digest"], expected_rows, {"ALIEN_NO_HW_AEAD": "1"})
        run_check("x86-64 -O1 HW", [bin_o1, "--call", "matrix-digest"], expected_rows)
        run_check("x86-64 -O2 GC64K HW", [bin_o2, "--gc-size", "65536", "--call", "matrix-digest"], expected_rows)
        run_fatal_checks(bin_o2)

        qemu = find_qemu()
        if qemu is None:
            print("[SKIP] diff_aes_gcm_any_iv_openssl aarch64: qemu-aarch64 not found")
        else:
            r = subprocess.run(
                [
                    str(alien),
                    "--strict-types",
                    "--caps",
                    "none",
                    "--lib-dir",
                    "lib",
                    "-O2",
                    "--target",
                    "aarch64-linux",
                    "--file",
                    str(src),
                    "--bin",
                    bin_a64,
                ],
                cwd=ROOT,
                capture_output=True,
                text=True,
                timeout=300,
            )
            if r.returncode != 0:
                raise RuntimeError(f"compile aarch64-linux failed: {r.stderr[:1000]}")
            run_check("aarch64 -O2 HW (qemu -cpu max)", [qemu, "-cpu", "max", bin_a64, "--call", "matrix-digest"], expected_rows)
            run_check(
                "aarch64 -O2 SW (ALIEN_NO_HW_AEAD=1)",
                [qemu, "-cpu", "max", bin_a64, "--call", "matrix-digest"],
                expected_rows,
                {"ALIEN_NO_HW_AEAD": "1"},
            )

    print(MARKER)
    return 0


if __name__ == "__main__":
    sys.exit(main())
