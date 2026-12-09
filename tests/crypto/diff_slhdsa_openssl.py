#!/usr/bin/python3
"""Live OpenSSL 3.5.9 differential oracle for FIPS 205 SLH-DSA (all 12 parameter sets).

Follows the narrow scripting exception of docs/ALIEN-SLHDSA-DESIGN.md Section 5.1:
Python drives only the compiled pure-Alien oracle binary and the host OpenSSL 3.5.9 CLI,
with zero Python cryptography dependencies.
"""

import argparse
import hashlib
import json
import pathlib
import random
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]

# (name, n, sig_bytes, oid_tail, fast_default)
ALL_SETS = (
    ("SLH-DSA-SHA2-128s",  16,  7856, 20, True),
    ("SLH-DSA-SHA2-128f",  16, 17088, 21, True),
    ("SLH-DSA-SHA2-192s",  24, 16224, 22, False),
    ("SLH-DSA-SHA2-192f",  24, 35664, 23, True),
    ("SLH-DSA-SHA2-256s",  32, 29792, 24, False),
    ("SLH-DSA-SHA2-256f",  32, 49856, 25, True),
    ("SLH-DSA-SHAKE-128s", 16,  7856, 26, False),
    ("SLH-DSA-SHAKE-128f", 16, 17088, 27, True),
    ("SLH-DSA-SHAKE-192s", 24, 16224, 28, False),
    ("SLH-DSA-SHAKE-192f", 24, 35664, 29, True),
    ("SLH-DSA-SHAKE-256s", 32, 29792, 30, False),
    ("SLH-DSA-SHAKE-256f", 32, 49856, 31, True),
)

ORACLE_SRC = r"""
(import crypto :as c)
(import crypto_slhdsa :as slh)
(import crypto_slhdsa_hash :as h)
(import crypto_slhdsa_internal :as core)
(import result :as res)

(def- parse-p ((name str)) -> slh/ParamSet
  (match (slh/slhdsa-param-from-name name)
    ((res/Ok p) p)
    ((res/Err e) (error e))))

(def- parse-ph ((name str)) -> slh/PreHash
  (cond
    ((equal name "SHA2-256") (slh/PhSha256))
    ((equal name "SHA2-384") (slh/PhSha384))
    ((equal name "SHA2-512") (slh/PhSha512))
    ((equal name "SHA3-256") (slh/PhSha3_256))
    ((equal name "SHA3-512") (slh/PhSha3_512))
    (t (error "unknown ph"))))

(def- unhex ((s str)) -> str
  (match (c/hex-decode s)
    ((res/Ok b) b)
    ((res/Err e) (error e))))

(def oracle-keygen ((name str) (seed-hex str)) -> str
  (let ((p (parse-p name)) (seed (unhex seed-hex)))
    (match (slh/slhdsa-keygen-from-seed p seed)
      ((res/Err e) (cat "ERR:" e))
      ((res/Ok kp)
       (cat (c/hex-encode (slh/slhdsa-export-pk (slh/slhdsa-keypair-vk kp)))
            ":"
            (c/hex-encode (slh/slhdsa-export-sk (slh/slhdsa-keypair-sk kp))))))))

(def oracle-sign-det ((name str) (sk-hex str) (msg-hex str) (ctx-hex str)) -> str
  (let ((p (parse-p name)) (sk (unhex sk-hex))
        (msg (unhex msg-hex)) (ctx (unhex ctx-hex)))
    (match (slh/slhdsa-expand-sk-unchecked p sk)
      ((res/Err e) (cat "ERR:" e))
      ((res/Ok esk)
       (match (slh/slhdsa-sign-expanded-deterministic esk msg ctx)
         ((res/Err e) (cat "ERR:" e))
         ((res/Ok sig) (c/hex-encode sig)))))))

(def oracle-sign-rnd ((name str) (sk-hex str) (msg-hex str) (ctx-hex str) (rnd-hex str)) -> str
  (let ((p (parse-p name)) (sk (unhex sk-hex))
        (msg (unhex msg-hex)) (ctx (unhex ctx-hex))
        (rnd (unhex rnd-hex)))
    (match (slh/slhdsa-expand-sk-unchecked p sk)
      ((res/Err e) (cat "ERR:" e))
      ((res/Ok esk)
       (match (slh/slhdsa-sign-expanded esk msg ctx rnd)
         ((res/Err e) (cat "ERR:" e))
         ((res/Ok sig) (c/hex-encode sig)))))))

(def oracle-verify ((name str) (pk-hex str) (msg-hex str) (ctx-hex str) (sig-hex str)) -> i64
  (let ((p (parse-p name)) (pk (unhex pk-hex))
        (msg (unhex msg-hex)) (ctx (unhex ctx-hex))
        (sig (unhex sig-hex)))
    (if (slh/slhdsa-verify p pk msg ctx sig) 1 0)))

(def oracle-hash-sign-det ((name str) (ph-name str) (sk-hex str) (msg-hex str) (ctx-hex str)) -> str
  (let ((p (parse-p name)) (ph (parse-ph ph-name)) (sk (unhex sk-hex))
        (msg (unhex msg-hex)) (ctx (unhex ctx-hex)))
    (match (slh/slhdsa-expand-sk-unchecked p sk)
      ((res/Err e) (cat "ERR:" e))
      ((res/Ok esk)
       (match (slh/slhdsa-hash-sign-expanded-deterministic esk ph msg ctx)
         ((res/Err e) (cat "ERR:" e))
         ((res/Ok sig) (c/hex-encode sig)))))))

(def oracle-hash-verify ((name str) (ph-name str) (pk-hex str) (msg-hex str) (ctx-hex str) (sig-hex str)) -> i64
  (let ((p (parse-p name)) (ph (parse-ph ph-name)) (pk (unhex pk-hex))
        (msg (unhex msg-hex)) (ctx (unhex ctx-hex))
        (sig (unhex sig-hex)))
    (if (slh/slhdsa-hash-verify p ph pk msg ctx sig) 1 0)))

(def oracle-internal-sign-det ((name str) (sk-hex str) (mp-hex str)) -> str
  (let* ((p (parse-p name)) (sk (unhex sk-hex)) (mp (unhex mp-hex))
         (n (slh/slhdsa-n p)) (pk-seed (sub sk (fx* 2 n) (fx* 3 n))))
    (match (core/slh-sign-internal p sk mp pk-seed)
      ((res/Err e) (cat "ERR:" e))
      ((res/Ok sig) (c/hex-encode sig)))))

(def main () -> str "SLHDSA_ORACLE_READY")
"""


def run(*argv, reject=False):
    result = subprocess.run(argv, cwd=ROOT, capture_output=True, timeout=300)
    if reject:
        if result.returncode == 0:
            raise RuntimeError(f"expected OpenSSL rejection but succeeded: {argv}")
    elif result.returncode:
        raise RuntimeError(f"{argv[0]} returned {result.returncode}: {result.stderr.decode(errors='replace')}")
    return result.stdout


def rpc(binary, entry, *args):
    encoded = "(" + " ".join(json.dumps(x.hex() if isinstance(x, (bytes, bytearray)) else x) for x in args) + ")"
    out = run(str(binary), "--call", entry, "--args", encoded)
    return json.loads(out)


def tlv(tag, data):
    size = len(data)
    if size < 128:
        length = bytes([size])
    else:
        digits = size.to_bytes((size.bit_length() + 7) // 8, "big")
        length = bytes([128 + len(digits)]) + digits
    return bytes([tag]) + length + data


def spki_der(oid_tail, pk):
    oid = bytes.fromhex("6086480165030403") + bytes([oid_tail])
    alg = tlv(0x30, tlv(6, oid))
    return tlv(0x30, alg + tlv(3, b"\0" + pk))


def check(cond, label):
    if not cond:
        raise RuntimeError(label)


def test_param_set(ossl, binary, work, name, n, sig_len, oid_tail, rng):
    checks = 0
    priv_pem = work / f"{name}.pem"
    pub_der = work / f"{name}.pub.der"
    msg_file = work / f"{name}.msg"
    sig_file = work / f"{name}.sig"

    seed = rng.randbytes(3 * n)
    run(ossl, "genpkey", "-algorithm", name, "-pkeyopt", f"hexseed:{seed.hex()}", "-out", str(priv_pem))
    ossl_spki = run(ossl, "pkey", "-in", str(priv_pem), "-pubout", "-outform", "DER")

    pk_hex, sk_hex = rpc(binary, "oracle-keygen", name, seed).split(":")
    pk, sk = bytes.fromhex(pk_hex), bytes.fromhex(sk_hex)
    check(len(pk) == 2 * n and len(sk) == 4 * n, f"{name}: key sizes")
    check(ossl_spki == spki_der(oid_tail, pk), f"{name}: PK SPKI mismatch vs OpenSSL 3.5.9")
    pub_der.write_bytes(ossl_spki)
    checks += 2

    # Test empty context and non-empty context (plus 255-byte context on 128f sets)
    ctxs = [b"", rng.randbytes(17)]
    if name in ("SLH-DSA-SHA2-128f", "SLH-DSA-SHAKE-128f"):
        ctxs.append(bytes([i & 0xFF for i in range(255)]))

    for idx, ctx in enumerate(ctxs):
        msg = rng.randbytes((1, 37, 257)[idx % 3])
        msg_file.write_bytes(msg)
        ctx_opts = ("-pkeyopt", f"hexcontext-string:{ctx.hex()}") if ctx else ()

        # 1. Deterministic sign parity
        ossl_sig_det = run(ossl, "pkeyutl", "-sign", "-inkey", str(priv_pem),
                           "-in", str(msg_file), "-pkeyopt", "deterministic:1", *ctx_opts)
        alien_sig_det = bytes.fromhex(rpc(binary, "oracle-sign-det", name, sk, msg, ctx))
        check(len(alien_sig_det) == sig_len, f"{name}: sig length")
        check(alien_sig_det == ossl_sig_det, f"{name}: deterministic sig mismatch (ctx_len={len(ctx)})")
        sig_file.write_bytes(alien_sig_det)
        run(ossl, "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-inkey", str(pub_der),
            "-in", str(msg_file), "-sigfile", str(sig_file), *ctx_opts)
        check(rpc(binary, "oracle-verify", name, pk, msg, ctx, ossl_sig_det) == 1,
              f"{name}: Alien rejected OpenSSL deterministic sig")
        checks += 4

        # 2. Hedged sign parity (test-entropy) + entropy-effect control test on first ctx
        if idx == 0:
            rnd1 = rng.randbytes(n)
            rnd2 = bytes([rnd1[0] ^ 0xFF]) + rnd1[1:]
            ossl_sig_r1 = run(ossl, "pkeyutl", "-sign", "-inkey", str(priv_pem),
                              "-in", str(msg_file), "-pkeyopt", f"hextest-entropy:{rnd1.hex()}", *ctx_opts)
            ossl_sig_r2 = run(ossl, "pkeyutl", "-sign", "-inkey", str(priv_pem),
                              "-in", str(msg_file), "-pkeyopt", f"hextest-entropy:{rnd2.hex()}", *ctx_opts)
            check(ossl_sig_r1[:n] != ossl_sig_r2[:n], f"{name}: control failed (test-entropy ignored by OpenSSL)")
            alien_sig_r1 = bytes.fromhex(rpc(binary, "oracle-sign-rnd", name, sk, msg, ctx, rnd1))
            check(alien_sig_r1 == ossl_sig_r1, f"{name}: hedged test-entropy sig mismatch")
            check(rpc(binary, "oracle-verify", name, pk, msg, ctx, ossl_sig_r1) == 1,
                  f"{name}: Alien rejected OpenSSL hedged sig")
            # Live OpenSSL DRBG signature verified by Alien
            ossl_sig_drbg = run(ossl, "pkeyutl", "-sign", "-inkey", str(priv_pem),
                                "-in", str(msg_file), *ctx_opts)
            check(rpc(binary, "oracle-verify", name, pk, msg, ctx, ossl_sig_drbg) == 1,
                  f"{name}: Alien rejected OpenSSL DRBG sig")
            checks += 4

            # 3. Pre-framed HashSLH-DSA (SHA2-512, 256-bit strength valid for all 12 sets) via message-encoding=0
            oid_sha512 = bytes.fromhex("0609608648016503040203")
            ph_digest = hashlib.sha512(msg).digest()
            m_prime = b"\x01" + bytes([len(ctx)]) + ctx + oid_sha512 + ph_digest
            mp_file = work / f"{name}.mprime"
            mp_file.write_bytes(m_prime)
            ossl_sig_ph = run(ossl, "pkeyutl", "-sign", "-inkey", str(priv_pem),
                              "-in", str(mp_file), "-pkeyopt", "deterministic:1",
                              "-pkeyopt", "message-encoding:0")
            alien_sig_ph = bytes.fromhex(rpc(binary, "oracle-hash-sign-det", name, "SHA2-512", sk, msg, ctx))
            check(alien_sig_ph == ossl_sig_ph, f"{name}: HashSLH-DSA SHA2-512 sig mismatch vs OpenSSL raw M'")
            check(alien_sig_ph != alien_sig_det, f"{name}: HashSLH-DSA negative control (matched Pure sig!)")
            check(rpc(binary, "oracle-hash-verify", name, "SHA2-512", pk, msg, ctx, ossl_sig_ph) == 1,
                  f"{name}: Alien rejected OpenSSL pre-framed HashSLH-DSA sig")
            checks += 3

            # 4. Hostile mutations: flip R, SIG_FORS, SIG_HT, msg, ctx, PK.root
            for label, bad_sig in (
                ("flip R", bytes([alien_sig_det[0] ^ 1]) + alien_sig_det[1:]),
                ("flip SIG_FORS", alien_sig_det[:n] + bytes([alien_sig_det[n] ^ 1]) + alien_sig_det[n + 1:]),
                ("flip SIG_HT", alien_sig_det[:-1] + bytes([alien_sig_det[-1] ^ 1])),
                ("truncated", alien_sig_det[:-1]),
            ):
                sig_file.write_bytes(bad_sig)
                run(ossl, "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-inkey", str(pub_der),
                    "-in", str(msg_file), "-sigfile", str(sig_file), *ctx_opts, reject=True)
                check(rpc(binary, "oracle-verify", name, pk, msg, ctx, bad_sig) == 0,
                      f"{name}: Alien accepted {label}")
                checks += 2
            bad_pk = pk[:-1] + bytes([pk[-1] ^ 1])
            check(rpc(binary, "oracle-verify", name, bad_pk, msg, ctx, alien_sig_det) == 0,
                  f"{name}: Alien accepted flipped PK.root")
            check(rpc(binary, "oracle-verify", name, pk, msg + b"\x00", ctx, alien_sig_det) == 0,
                  f"{name}: Alien accepted modified msg")
            check(rpc(binary, "oracle-verify", name, pk, msg, ctx + b"x", alien_sig_det) == 0,
                  f"{name}: Alien accepted modified ctx")
            checks += 3

    return checks


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--full", action="store_true", help="Test all 12 FIPS 205 parameter sets including slow s-variants")
    ap.add_argument("--seed", type=int, default=2052026)
    args = ap.parse_args()

    ossl = shutil.which("openssl")
    if not ossl:
        print("[SKIP] diff_slhdsa_openssl: openssl not found")
        return 0
    ver = run(ossl, "version").decode(errors="replace").strip()
    if "OpenSSL 3.5" not in ver and "OpenSSL 3.6" not in ver and "OpenSSL 4." not in ver:
        print(f"[SKIP] diff_slhdsa_openssl: OpenSSL >= 3.5 required (found {ver})")
        return 0

    alien = ROOT / "build" / "alien"
    if not alien.exists():
        print("[FAIL] build/alien not found", file=sys.stderr)
        return 1

    sets = ALL_SETS if args.full else tuple(s for s in ALL_SETS if s[4])
    rng = random.Random(args.seed)

    with tempfile.TemporaryDirectory(prefix="slhdsa-diff-") as td:
        work = pathlib.Path(td)
        src = work / "oracle.aln"
        binary = work / "oracle"
        src.write_text(ORACLE_SRC)
        run(str(alien), "--strict-types", "-O2", "--lib-dir", "lib", "--file", str(src), "--bin", str(binary))
        check(rpc(binary, "main") == "SLHDSA_ORACLE_READY", "oracle binary sanity check failed")

        total = 0
        for name, n, sig_len, oid_tail, _ in sets:
            c = test_param_set(ossl, binary, work, name, n, sig_len, oid_tail, rng)
            total += c
            print(f"[PASS] {name}: {c} OpenSSL 3.5.9 bit-exact differential checks", flush=True)

        print(f"ALL_SLHDSA_OPENSSL_DIFF_OK ({len(sets)} sets, {total} checks vs {ver})", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
