#!/usr/bin/env python3
"""Alien-First exception: Python is used strictly to call host OpenSSL 3.5+ as an external oracle.
Live cross-sign / cross-verify interoperability of Alien FIPS 205 SLH-DSA against host OpenSSL 3.5.9.

Compiles tests/crypto/pqc_slhdsa_hpke_test.aln once at -O2 (`--strict-types --caps none`) and tests
SLH-DSA-SHAKE-128f, SLH-DSA-SHAKE-128s and SLH-DSA-SHA2-128f:
  1. Keygen parity: OpenSSL generates keypair -> Alien recomputes PK from SK seeds bit-for-bit.
  2. OpenSSL signs (deterministic & hedged, empty & non-empty context) -> Alien verifies; deterministic
     signatures are compared bit-for-bit against Alien's own deterministic signature!
  3. Alien generates keypair & signs -> OpenSSL verifies via `openssl pkeyutl -verify`.
  4. Tampered signature, tampered message, and wrong context string are rejected by BOTH sides.

Usage: tests/crypto/diff_slhdsa_openssl.py [--seed N]
"""

import argparse
import os
import random
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TEST_SRC = "tests/crypto/pqc_slhdsa_hpke_test.aln"

# FIPS 205 / RFC 9909 AlgorithmIdentifier OID bytes (06 09 ...)
ALG_OIDS = {
    "SLH-DSA-SHA2-128f": bytes.fromhex("0609608648016503040315"),
    "SLH-DSA-SHAKE-128s": bytes.fromhex("060960864801650304031a"),
    "SLH-DSA-SHAKE-128f": bytes.fromhex("060960864801650304031b"),
}

SIG_LENS = {
    "SLH-DSA-SHA2-128f": 17088,
    "SLH-DSA-SHAKE-128s": 7856,
    "SLH-DSA-SHAKE-128f": 17088,
}


def der_seq(body):
    assert len(body) < 128
    return bytes([0x30, len(body)]) + body


def spki_der(alg, pk_bytes):
    """Wrap raw 32-byte SLH-DSA public key in SubjectPublicKeyInfo DER."""
    alg_id = der_seq(ALG_OIDS[alg])
    bit_str = bytes([0x03, len(pk_bytes) + 1, 0x00]) + pk_bytes
    return der_seq(alg_id + bit_str)


def hex_or_dash(b):
    return b.hex() if len(b) > 0 else "-"


def parse_openssl_key_text(text):
    """Extract raw priv (64B) and pub (32B) hex bytes from `openssl pkey -text -noout`."""
    section = None
    priv_hex = []
    pub_hex = []
    for line in text.splitlines():
        s = line.strip()
        if s == "priv:":
            section = "priv"
        elif s == "pub:":
            section = "pub"
        elif section and ":" in s:
            cleaned = s.replace(":", "").strip()
            if section == "priv":
                priv_hex.append(cleaned)
            else:
                pub_hex.append(cleaned)
    return bytes.fromhex("".join(priv_hex)), bytes.fromhex("".join(pub_hex))


def flip_byte(b, idx, bit=0):
    arr = bytearray(b)
    arr[idx] ^= 1 << bit
    return bytes(arr)


def alien_rpc(bin_path, req):
    """Invoke pure Alien `rpc` entry point and strip Lisp string quotes."""
    arg = '("' + req + '")'
    r = subprocess.run([bin_path, "--call", "rpc", "--args", arg], capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError("alien rpc failed: " + r.stdout + r.stderr)
    out = r.stdout.strip()
    if len(out) >= 2 and out[0] == '"' and out[-1] == '"':
        out = out[1:-1]
    return out


def run_suite(bin_path, openssl, tmp, alg, rng, checks):
    def check(label, ok, detail=""):
        checks[0] += 1
        if not ok:
            checks[1].append(label + (": " + detail if detail else ""))
            print("[FAIL] " + label + (": " + detail[:200] if detail else ""))
        else:
            print("[PASS] " + label)

    priv_pem = os.path.join(tmp, alg + "_ossl_priv.pem")
    pub_pem = os.path.join(tmp, alg + "_ossl_pub.pem")
    subprocess.run([openssl, "genpkey", "-algorithm", alg, "-out", priv_pem], check=True, capture_output=True)
    subprocess.run([openssl, "pkey", "-in", priv_pem, "-pubout", "-out", pub_pem], check=True, capture_output=True)
    txt = subprocess.check_output([openssl, "pkey", "-in", priv_pem, "-text", "-noout"], text=True)
    sk_ossl, pk_ossl = parse_openssl_key_text(txt)
    check(f"{alg}: OpenSSL key sizes", len(sk_ossl) == 64 and len(pk_ossl) == 32)

    # 1. Alien keygen from OpenSSL's (SK.seed, SK.prf, PK.seed) must match PK.root bit-for-bit!
    kg_out = alien_rpc(
        bin_path,
        f"keygen {alg} {sk_ossl[0:16].hex()} {sk_ossl[16:32].hex()} {sk_ossl[32:48].hex()}",
    )
    pk_aln_hex, sk_aln_hex = kg_out.split()
    check(f"{alg}: keygen PK bit-exact match with OpenSSL", pk_aln_hex == pk_ossl.hex())
    check(f"{alg}: keygen SK bit-exact match with OpenSSL", sk_aln_hex == sk_ossl.hex())

    # 2. OpenSSL signs -> Alien verifies (+ bit-exact deterministic signature equality!)
    cases = [
        ("empty-ctx", b"Alien FIPS 205 interoperability payload", b"", True),
        ("with-ctx", b"Signed package manifest v2026", b"alien-pkg-v1", True),
        ("hedged-ctx", b"Hedged randomized signature payload", b"hedged-ctx", False),
    ]
    # Keep 128s fast: run 2 cases (deterministic with context + hedged without context)
    if alg == "SLH-DSA-SHAKE-128s":
        cases = [cases[1], cases[2]]

    for tag, msg, ctx_bytes, deterministic in cases:
        msg_path = os.path.join(tmp, f"{alg}_{tag}.msg")
        sig_path = os.path.join(tmp, f"{alg}_{tag}.sig")
        with open(msg_path, "wb") as f:
            f.write(msg)
        cmd = [openssl, "pkeyutl", "-sign", "-inkey", priv_pem, "-rawin", "-in", msg_path, "-out", sig_path]
        if ctx_bytes:
            cmd += ["-pkeyopt", "context-string:" + ctx_bytes.decode("ascii")]
        if deterministic:
            cmd += ["-pkeyopt", "deterministic:1"]
        subprocess.run(cmd, check=True, capture_output=True)
        ossl_sig = open(sig_path, "rb").read()
        check(f"{alg} [{tag}]: OpenSSL sig length", len(ossl_sig) == SIG_LENS[alg])

        # Alien verifies OpenSSL signature
        v = alien_rpc(
            bin_path,
            f"verify {alg} {hex_or_dash(msg)} {ossl_sig.hex()} {hex_or_dash(ctx_bytes)} {pk_ossl.hex()}",
        )
        check(f"{alg} [{tag}]: OpenSSL sign -> Alien verify", v == "OK", f"got {v}")

        # Negative checks on Alien verify
        v_bad_sig = alien_rpc(
            bin_path,
            f"verify {alg} {hex_or_dash(msg)} {flip_byte(ossl_sig, 0, 0).hex()} {hex_or_dash(ctx_bytes)} {pk_ossl.hex()}",
        )
        v_bad_msg = alien_rpc(
            bin_path,
            f"verify {alg} {hex_or_dash(msg + b'X')} {ossl_sig.hex()} {hex_or_dash(ctx_bytes)} {pk_ossl.hex()}",
        )
        v_bad_ctx = alien_rpc(
            bin_path,
            f"verify {alg} {hex_or_dash(msg)} {ossl_sig.hex()} {hex_or_dash(ctx_bytes + b'!') } {pk_ossl.hex()}",
        )
        check(
            f"{alg} [{tag}]: Alien rejects tampered sig/msg/ctx",
            v_bad_sig == "FAIL" and v_bad_msg == "FAIL" and v_bad_ctx == "FAIL",
        )

        # Bit-exact deterministic signature parity with OpenSSL!
        if deterministic:
            aln_sig_hex = alien_rpc(
                bin_path,
                f"sign {alg} {hex_or_dash(msg)} {hex_or_dash(ctx_bytes)} {sk_ossl.hex()} -",
            )
            check(f"{alg} [{tag}]: deterministic sig bit-exact match with OpenSSL", aln_sig_hex == ossl_sig.hex())

    # 3. Alien generates fresh keypair & signs (hedged with fresh addrnd) -> OpenSSL verifies!
    sk_seed = rng.randbytes(16)
    sk_prf = rng.randbytes(16)
    pk_seed = rng.randbytes(16)
    addrnd = rng.randbytes(16)
    kg2 = alien_rpc(bin_path, f"keygen {alg} {sk_seed.hex()} {sk_prf.hex()} {pk_seed.hex()}")
    pk2_hex, sk2_hex = kg2.split()
    pk2 = bytes.fromhex(pk2_hex)
    msg2 = b"Alien-authored SLH-DSA signature verified by OpenSSL 3.5.9"
    ctx2 = b"alien-cross-verify"
    aln_sig2_hex = alien_rpc(
        bin_path,
        f"sign {alg} {msg2.hex()} {ctx2.hex()} {sk2_hex} {addrnd.hex()}",
    )
    aln_sig2 = bytes.fromhex(aln_sig2_hex)

    pub2_der = os.path.join(tmp, f"{alg}_aln_pub.der")
    msg2_path = os.path.join(tmp, f"{alg}_aln.msg")
    sig2_path = os.path.join(tmp, f"{alg}_aln.sig")
    bad_sig2_path = os.path.join(tmp, f"{alg}_aln_bad.sig")
    bad_msg2_path = os.path.join(tmp, f"{alg}_aln_bad.msg")
    open(pub2_der, "wb").write(spki_der(alg, pk2))
    open(msg2_path, "wb").write(msg2)
    open(sig2_path, "wb").write(aln_sig2)
    open(bad_sig2_path, "wb").write(flip_byte(aln_sig2, len(aln_sig2) - 1, 7))
    open(bad_msg2_path, "wb").write(msg2 + b"!")

    def ossl_verify(mpath, spath, cstr):
        cmd = [
            openssl, "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-inkey", pub2_der,
            "-rawin", "-in", mpath, "-sigfile", spath,
        ]
        if cstr:
            cmd += ["-pkeyopt", "context-string:" + cstr]
        return subprocess.run(cmd, capture_output=True, text=True).returncode == 0

    check(f"{alg}: Alien sign -> OpenSSL verify", ossl_verify(msg2_path, sig2_path, "alien-cross-verify"))
    check(f"{alg}: OpenSSL rejects tampered Alien sig", not ossl_verify(msg2_path, bad_sig2_path, "alien-cross-verify"))
    check(f"{alg}: OpenSSL rejects tampered msg", not ossl_verify(bad_msg2_path, sig2_path, "alien-cross-verify"))
    check(f"{alg}: OpenSSL rejects wrong ctx", not ossl_verify(msg2_path, sig2_path, "wrong-ctx"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=202604)
    args = ap.parse_args()

    openssl = shutil.which("openssl", path="/usr/bin:/bin:/usr/local/bin") or shutil.which("openssl")
    if not openssl:
        print("[SKIP] diff_slhdsa_openssl: openssl not found")
        return 0
    ver = subprocess.check_output([openssl, "version"], text=True).strip()
    algs = subprocess.check_output([openssl, "list", "-signature-algorithms"], text=True)
    if "SLH-DSA-SHAKE-128f" not in algs:
        print(f"[SKIP] diff_slhdsa_openssl: {ver} lacks SLH-DSA support")
        return 0
    print(f"Using {ver}")

    alien = os.path.join(ROOT, "build", "alien")
    with tempfile.TemporaryDirectory(prefix="alien_slhdsa_") as tmp:
        bin_path = os.path.join(tmp, "slhdsa_rpc")
        r = subprocess.run(
            [alien, "-O2", "--strict-types", "--caps", "none", "--lib-dir", "lib", "--file", TEST_SRC, "--bin", bin_path],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        if r.returncode != 0:
            print(r.stdout + r.stderr)
            return 1

        rng = random.Random(args.seed)
        checks = [0, []]
        for alg in ("SLH-DSA-SHAKE-128f", "SLH-DSA-SHA2-128f", "SLH-DSA-SHAKE-128s"):
            run_suite(bin_path, openssl, tmp, alg, rng, checks)

        print(f"\nSummary: {checks[0] - len(checks[1])}/{checks[0]} passed, {len(checks[1])} failed")
        return 0 if not checks[1] else 1


if __name__ == "__main__":
    sys.exit(main())
