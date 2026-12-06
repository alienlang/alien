#!/usr/bin/env python3
"""Live OpenSSL 3.5+ differential oracle for exp.webauth / exp.webauth_jwks.

Generates fresh RSA-2048, RSA-3072, P-256, P-384, P-521, and Ed25519 keys via
OpenSSL, builds a live RFC 7517 JWKS document, signs compact JWTs across all 10
supported asymmetric JWS algorithms (RS256/384/512, PS256/384/512, ES256/384/512,
EdDSA) plus adversarial variants (tampered sig, wrong PSS salt, cross-alg key
pinning, DER ECDSA), and verifies BOTH directions:
  1. OpenSSL signs -> Alien `exp.webauth` verifies (x86-64 -O1/-O2/GC64K + AArch64 QEMU)
  2. Alien `jwt-sign-es256` signs -> OpenSSL verifies the DER-re-encoded signature
"""

import base64
import json
import os
import shutil
import subprocess
import sys
import tempfile


def b64u(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def b64u_decode(s: str) -> bytes:
    pad = "=" * ((4 - len(s) % 4) % 4)
    return base64.urlsafe_b64decode(s + pad)


def uint_b64u(val: int) -> str:
    blen = max(1, (val.bit_length() + 7) // 8)
    return b64u(val.to_bytes(blen, "big"))


def run(cmd, inp=None):
    return subprocess.check_output(cmd, input=inp, stderr=subprocess.DEVNULL)


def parse_der_len(buf: bytes, off: int):
    b = buf[off]
    if b < 128:
        return b, off + 1
    n = b & 0x7F
    return int.from_bytes(buf[off + 1 : off + 1 + n], "big"), off + 1 + n


def der_ecdsa_to_p1363(der: bytes, coord_len: int) -> bytes:
    assert der[0] == 0x30
    _, off = parse_der_len(der, 1)
    assert der[off] == 0x02
    rl, off = parse_der_len(der, off + 1)
    r = int.from_bytes(der[off : off + rl], "big")
    off += rl
    assert der[off] == 0x02
    sl, off = parse_der_len(der, off + 1)
    s = int.from_bytes(der[off : off + sl], "big")
    return r.to_bytes(coord_len, "big") + s.to_bytes(coord_len, "big")


def der_uint(val: int) -> bytes:
    raw = val.to_bytes(max(1, (val.bit_length() + 7) // 8), "big")
    if raw[0] >= 0x80:
        raw = b"\x00" + raw
    return bytes([0x02, len(raw)]) + raw


def p1363_to_der_ecdsa(sig64: bytes) -> bytes:
    assert len(sig64) == 64
    r = int.from_bytes(sig64[:32], "big")
    s = int.from_bytes(sig64[32:], "big")
    body = der_uint(r) + der_uint(s)
    return bytes([0x30, len(body)]) + body


def openssl_rsa_pub_ne(key_pem: str):
    mod_hex = run(["openssl", "rsa", "-in", key_pem, "-modulus", "-noout"]).decode().strip().split("=")[1]
    return int(mod_hex, 16), 65537


def openssl_ec_xy(key_pem: str, coord_len: int):
    der = run(["openssl", "ec", "-in", key_pem, "-pubout", "-outform", "DER"])
    idx = der.rfind(b"\x00\x04")
    raw = der[idx + 2 :]
    assert len(raw) == 2 * coord_len
    return raw[:coord_len], raw[coord_len:]


def openssl_ed_pub(key_pem: str) -> bytes:
    der = run(["openssl", "pkey", "-in", key_pem, "-pubout", "-outform", "DER"])
    return der[-32:]


def sign_jwt(hdr_obj: dict, payload_str: str, sign_fn) -> str:
    h = b64u(json.dumps(hdr_obj, separators=(",", ":")).encode("utf-8"))
    p = b64u(payload_str.encode("utf-8"))
    inp = f"{h}.{p}".encode("ascii")
    return f"{h}.{p}.{b64u(sign_fn(inp))}"


def flip_sig(tok: str) -> str:
    rep = "B" if tok[-2] == "A" else "A"
    return tok[:-2] + rep + tok[-1]


def build_p256_spki_pem(pub_sec1: bytes) -> bytes:
    # RFC 5480 SubjectPublicKeyInfo for P-256 uncompressed 65-byte point
    assert len(pub_sec1) == 65 and pub_sec1[0] == 0x04
    prefix = bytes.fromhex("3059301306072a8648ce3d020106082a8648ce3d030107034200")
    der = prefix + pub_sec1
    b64 = base64.encodebytes(der).decode("ascii")
    return f"-----BEGIN PUBLIC KEY-----\n{b64}-----END PUBLIC KEY-----\n".encode("ascii")


def main() -> int:
    repo = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    alien = os.path.join(repo, "build", "alien")
    if not os.path.exists(alien):
        print(f"[FAIL] missing {alien}", file=sys.stderr)
        return 1
    if not shutil.which("openssl"):
        print("[SKIP] openssl not found")
        return 0

    qemu = shutil.which("qemu-aarch64")

    with tempfile.TemporaryDirectory(prefix="alien_jwks_diff_") as tmp:
        rsa2k = os.path.join(tmp, "rsa2k.pem")
        rsa3k = os.path.join(tmp, "rsa3k.pem")
        p256 = os.path.join(tmp, "p256.pem")
        p384 = os.path.join(tmp, "p384.pem")
        p521 = os.path.join(tmp, "p521.pem")
        ed = os.path.join(tmp, "ed.pem")

        run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", rsa2k])
        run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:3072", "-out", rsa3k])
        run(["openssl", "ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", p256])
        run(["openssl", "ecparam", "-name", "secp384r1", "-genkey", "-noout", "-out", p384])
        run(["openssl", "ecparam", "-name", "secp521r1", "-genkey", "-noout", "-out", p521])
        run(["openssl", "genpkey", "-algorithm", "ED25519", "-out", ed])

        n2, e2 = openssl_rsa_pub_ne(rsa2k)
        n3, e3 = openssl_rsa_pub_ne(rsa3k)
        x256, y256 = openssl_ec_xy(p256, 32)
        x384, y384 = openssl_ec_xy(p384, 48)
        x521, y521 = openssl_ec_xy(p521, 66)
        ed_pub = openssl_ed_pub(ed)

        jwks = {
            "keys": [
                {"kty": "RSA", "kid": "r2-rs", "use": "sig", "alg": "RS256", "n": uint_b64u(n2), "e": uint_b64u(e2)},
                {"kty": "RSA", "kid": "r2-ps", "use": "sig", "alg": "PS256", "n": uint_b64u(n2), "e": uint_b64u(e2)},
                {"kty": "RSA", "kid": "r3-any", "use": "sig", "n": uint_b64u(n3), "e": uint_b64u(e3)},
                {"kty": "EC", "kid": "e256", "use": "sig", "alg": "ES256", "crv": "P-256", "x": b64u(x256), "y": b64u(y256)},
                {"kty": "EC", "kid": "e384", "use": "sig", "alg": "ES384", "crv": "P-384", "x": b64u(x384), "y": b64u(y384)},
                {"kty": "EC", "kid": "e521", "use": "sig", "alg": "ES512", "crv": "P-521", "x": b64u(x521), "y": b64u(y521)},
                {"kty": "OKP", "kid": "ed1", "use": "sig", "alg": "EdDSA", "crv": "Ed25519", "x": b64u(ed_pub)},
            ]
        }
        jwks_json = json.dumps(jwks, separators=(",", ":"))
        payload = '{"iss":"https://diff.example","sub":"u1","aud":"c1","iat":1000,"exp":9999}'

        def rsa_pkcs1(k, sha):
            return lambda inp: run(["openssl", "dgst", f"-{sha}", "-sign", k], inp)

        def rsa_pss(k, sha, slen):
            return lambda inp: run(
                [
                    "openssl", "dgst", f"-{sha}",
                    "-sigopt", "rsa_padding_mode:pss",
                    "-sigopt", f"rsa_pss_saltlen:{slen}",
                    "-sigopt", f"rsa_mgf1_md:{sha}",
                    "-sign", k,
                ],
                inp,
            )

        def ec_s(k, sha, clen):
            return lambda inp: der_ecdsa_to_p1363(run(["openssl", "dgst", f"-{sha}", "-sign", k], inp), clen)

        def ed_s(k):
            def _fn(inp):
                p = os.path.join(tmp, "ed_in.bin")
                with open(p, "wb") as f:
                    f.write(inp)
                return run(["openssl", "pkeyutl", "-sign", "-inkey", k, "-rawin", "-in", p])
            return _fn

        # (alg, token, expect_ok)
        cases = [
            ("RS256", sign_jwt({"alg": "RS256", "kid": "r2-rs", "typ": "JWT"}, payload, rsa_pkcs1(rsa2k, "sha256")), True),
            ("RS384", sign_jwt({"alg": "RS384", "kid": "r3-any", "typ": "JWT"}, payload, rsa_pkcs1(rsa3k, "sha384")), True),
            ("RS512", sign_jwt({"alg": "RS512", "kid": "r3-any", "typ": "JWT"}, payload, rsa_pkcs1(rsa3k, "sha512")), True),
            ("PS256", sign_jwt({"alg": "PS256", "kid": "r2-ps", "typ": "JWT"}, payload, rsa_pss(rsa2k, "sha256", 32)), True),
            ("PS384", sign_jwt({"alg": "PS384", "kid": "r3-any", "typ": "JWT"}, payload, rsa_pss(rsa3k, "sha384", 48)), True),
            ("PS512", sign_jwt({"alg": "PS512", "kid": "r3-any", "typ": "JWT"}, payload, rsa_pss(rsa3k, "sha512", 64)), True),
            ("ES256", sign_jwt({"alg": "ES256", "kid": "e256", "typ": "JWT"}, payload, ec_s(p256, "sha256", 32)), True),
            ("ES384", sign_jwt({"alg": "ES384", "kid": "e384", "typ": "JWT"}, payload, ec_s(p384, "sha384", 48)), True),
            ("ES512", sign_jwt({"alg": "ES512", "kid": "e521", "typ": "JWT"}, payload, ec_s(p521, "sha512", 66)), True),
            ("EdDSA", sign_jwt({"alg": "EdDSA", "kid": "ed1", "typ": "JWT"}, payload, ed_s(ed)), True),
        ]
        # Add tampered negatives + cross-alg pinning + wrong PSS salt + DER ECDSA
        neg = [(alg, flip_sig(tok), False) for (alg, tok, _) in cases]
        neg.append(("PS256", sign_jwt({"alg": "PS256", "kid": "r2-rs", "typ": "JWT"}, payload, rsa_pss(rsa2k, "sha256", 32)), False))
        neg.append(("PS256", sign_jwt({"alg": "PS256", "kid": "r2-ps", "typ": "JWT"}, payload, rsa_pss(rsa2k, "sha256", 20)), False))
        neg.append(("ES256", sign_jwt({"alg": "ES256", "kid": "e256", "typ": "JWT"}, payload, lambda inp: run(["openssl", "dgst", "-sha256", "-sign", p256], inp)), False))
        all_cases = cases + neg

        def aln_str(s: str) -> str:
            return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

        case_exprs = []
        for idx, (alg, tok, ok) in enumerate(all_cases):
            exp_ok = "t" if ok else "nil"
            case_exprs.append(f"(check-one ks {aln_str(alg)} {aln_str(tok)} {exp_ok} {idx})")

        # Also sign an ES256 JWT in Alien and print pubkey_hex + token for OpenSSL verification
        priv_hex = os.urandom(32).hex()
        driver_src = f"""(import exp.webauth :as w)
(import exp.crypto :as c)
(import exp.x509_crypto :as xc)
(import result :as r)

(def- jwks-doc () -> str {aln_str(jwks_json)})
(def- want-pay () -> str {aln_str(payload)})
(def- opts () -> w/JwtVerifyOpts (w/make-jwtverifyopts 2000 30 "https://diff.example" "u1" "c1" 3600 65536))

(def- check-one ((ks w/Jwks) (alg str) (tok str) (expect-ok bool) (idx i64)) -> bool
  (match (w/jwt-verify-jwks ks (list alg) tok (opts))
    ((r/Ok p) (if (and expect-ok (equal p (want-pay))) t (error (cat "UNEXPECTED_OK #" (str idx) " " alg))))
    ((r/Err e) (if (not expect-ok) t (error (cat "UNEXPECTED_ERR #" (str idx) " " alg ": " e))))))

(def main () -> i64 !io
  (match (w/jwks-parse (jwks-doc))
    ((r/Err e) (error (cat "PARSE_ERR: " e)))
    ((r/Ok ks)
     (let ((ok (and {" ".join(case_exprs)})))
       (if (not ok) 1
         (let* ((priv (match (c/hex-decode "{priv_hex}") ((r/Ok b) b) ((r/Err e) (error e))))
                (pub (match (xc/p256-public-key priv) ((r/Ok b) b) ((r/Err e) (error e))))
                (tok (match (w/jwt-sign-es256 priv (want-pay)) ((r/Ok s) s) ((r/Err e) (error e)))))
           (let* ((_1 (print (cat "ALIEN_ES256_PUB " (c/hex-encode pub) "\n")))
                  (_2 (print (cat "ALIEN_ES256_TOK " tok "\n")))
                  (_3 (print "DIFF_WEBAUTH_JWKS_OK\n")))
             0)))))))
"""
        drv = os.path.join(tmp, "driver.aln")
        with open(drv, "w") as f:
            f.write(driver_src)

        modes = [
            ("x86-64 -O1", ["-O1"], {}),
            ("x86-64 -O2", ["-O2"], {}),
            ("x86-64 -O2 GC64K", ["-O2"], {"ALIEN_GC_NURSERY": "65536"}),
        ]
        if qemu:
            modes.append(("aarch64 -O2", ["-O2", "--target", "aarch64-linux"], {}))
        else:
            print("[SKIP] diff_webauth_jwks_openssl: qemu-aarch64 not found (skipping aarch64 arm)")

        total_checks = 0
        for name, flags, env_extra in modes:
            bin_path = os.path.join(tmp, f"drv_{name.replace(' ', '_')}")
            subprocess.check_call(
                [alien, "--caps", "io", "--strict-types", "--lib-dir", os.path.join(repo, "lib")]
                + flags + ["--file", drv, "--bin", bin_path],
                stdout=subprocess.DEVNULL,
            )
            env = os.environ.copy()
            env.update(env_extra)
            cmd = [qemu, bin_path, "--call", "main"] if "aarch64" in name else [bin_path, "--call", "main"]
            out = subprocess.check_output(cmd, env=env).decode("utf-8")
            assert "DIFF_WEBAUTH_JWKS_OK" in out, f"failed in {name}: {out}"

            # Verify Alien's jwt-sign-es256 output with live OpenSSL 3.5+
            pub_hex = [ln.split()[1] for ln in out.splitlines() if ln.startswith("ALIEN_ES256_PUB ")][0]
            tok = [ln.split()[1] for ln in out.splitlines() if ln.startswith("ALIEN_ES256_TOK ")][0]
            h_b64, p_b64, s_b64 = tok.split(".")
            assert json.loads(b64u_decode(h_b64)) == {"alg": "ES256", "typ": "JWT"}
            assert b64u_decode(p_b64).decode("utf-8") == payload
            sig_der = p1363_to_der_ecdsa(b64u_decode(s_b64))
            pub_pem = os.path.join(tmp, "alien_es256_pub.pem")
            sig_file = os.path.join(tmp, "alien_es256.sig")
            msg_file = os.path.join(tmp, "alien_es256.msg")
            with open(pub_pem, "wb") as f:
                f.write(build_p256_spki_pem(bytes.fromhex(pub_hex)))
            with open(sig_file, "wb") as f:
                f.write(sig_der)
            with open(msg_file, "wb") as f:
                f.write(f"{h_b64}.{p_b64}".encode("ascii"))
            ver = subprocess.check_output(
                ["openssl", "dgst", "-sha256", "-verify", pub_pem, "-signature", sig_file, msg_file]
            ).decode("utf-8")
            assert "Verified OK" in ver, f"OpenSSL rejected Alien ES256 JWT in {name}: {ver}"

            mode_checks = len(all_cases) + 1
            total_checks += mode_checks
            print(f"[PASS] {name}: {mode_checks}/{mode_checks} checks (OpenSSL<->Alien JWKS 10 algs + ES256 sign)")

        print(f"ALL_WEBAUTH_JWKS_OPENSSL_DIFF_OK ({total_checks} checks, 0 mismatches)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
