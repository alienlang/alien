#!/usr/bin/python3
"""Alien-First exception: Python is used strictly as an independent RFC 9180 / X-Wing reference oracle backed by
OpenSSL 3.5+ (libcrypto via ctypes for the AEADs and X25519, the `openssl` CLI for ML-KEM-768) and hashlib / hmac.

Bidirectional differential test of lib/exp/crypto_hpke.aln:
  * RFC 9180 HPKE with DHKEM(X25519, HKDF-SHA256) in all 4 modes (Base, PSK, Auth, AuthPSK) x AES-128-GCM,
    AES-256-GCM and ChaCha20-Poly1305: DeriveKeyPair, Encap / AuthEncap, KeySchedule (key, base_nonce,
    exporter_secret), multi-message Seal / Open with sequence numbers, Export, and tampered ciphertext / AAD / tag /
    PSK / info / sender-key rejections.
  * X-Wing (0x647A, MLKEM768-X25519, draft-connolly-cfrg-xwing-kem): GenerateKeyPairDerand, DeriveKeyPair, Encap /
    Decap through HPKE Base and PSK across the 3 AEADs, Fujisaki-Okamoto implicit rejection of tampered ML-KEM
    ciphertexts (OpenSSL decapsulation), tampered X25519 shares, and the fail-closed policies (low-order X25519
    share, Auth modes on a non-DH KEM).
The oracle never calls Alien code: it re-derives every value from the specifications, Alien's outputs are compared bit
for bit (Alien seals -> oracle opens, oracle seals -> Alien opens). It first reproduces RFC 9180 A.1.1 / A.2.1 test
vectors to validate itself. Prints ALL_HPKE_XWING_DIFF_OK and exits 0 only with zero mismatches; missing tools print
[SKIP] lines and exit 0 without claiming a pass.

Usage: tests/crypto/diff_hpke_xwing.py [--jobs N]
"""

import argparse
import concurrent.futures
import ctypes
import hashlib
import hmac
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DRIVER = "tests/crypto/diff_hpke_xwing_driver.aln"
KEM_X25519, KEM_XWING = 0x0020, 0x647A
AEADS = {1: ("AES-128-GCM", 16), 2: ("AES-256-GCM", 32), 3: ("ChaCha20-Poly1305", 32)}
MODES = {0: "Base", 1: "PSK", 2: "Auth", 3: "AuthPSK"}
XWING_LABEL = bytes.fromhex("5c2e2f2f5e5c")


def pat(n, seed):
    return bytes(((i * 167 + seed) & 255) for i in range(n))


# ---------------------------------------------------------------------------
# OpenSSL libcrypto (ctypes): AEADs and X25519
# ---------------------------------------------------------------------------


class Crypto:
    """Thin ctypes wrapper over the OpenSSL 3 EVP AEAD and raw X25519 interfaces."""

    def __init__(self):
        lib = ctypes.CDLL("libcrypto.so.3")
        vp, ip, cp, sz = ctypes.c_void_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_size_t
        for name in ("EVP_aes_128_gcm", "EVP_aes_256_gcm", "EVP_chacha20_poly1305", "EVP_CIPHER_CTX_new"):
            getattr(lib, name).restype = vp
        lib.EVP_CIPHER_CTX_free.argtypes = [vp]
        lib.EVP_CipherInit_ex.argtypes = [vp, vp, vp, cp, cp, ip]
        lib.EVP_CipherUpdate.argtypes = [vp, cp, ctypes.POINTER(ip), cp, ip]
        lib.EVP_CipherFinal_ex.argtypes = [vp, cp, ctypes.POINTER(ip)]
        lib.EVP_CIPHER_CTX_ctrl.argtypes = [vp, ip, ip, vp]
        lib.EVP_PKEY_new_raw_private_key.argtypes = [ip, vp, cp, sz]
        lib.EVP_PKEY_new_raw_private_key.restype = vp
        lib.EVP_PKEY_new_raw_public_key.argtypes = [ip, vp, cp, sz]
        lib.EVP_PKEY_new_raw_public_key.restype = vp
        lib.EVP_PKEY_CTX_new.argtypes = [vp, vp]
        lib.EVP_PKEY_CTX_new.restype = vp
        lib.EVP_PKEY_derive_init.argtypes = [vp]
        lib.EVP_PKEY_derive_set_peer.argtypes = [vp, vp]
        lib.EVP_PKEY_derive.argtypes = [vp, cp, ctypes.POINTER(sz)]
        lib.EVP_PKEY_get_raw_public_key.argtypes = [vp, cp, ctypes.POINTER(sz)]
        lib.EVP_PKEY_free.argtypes = [vp]
        lib.EVP_PKEY_CTX_free.argtypes = [vp]
        self.lib = lib
        self.ciphers = {1: lib.EVP_aes_128_gcm, 2: lib.EVP_aes_256_gcm, 3: lib.EVP_chacha20_poly1305}

    def aead(self, aead_id, key, nonce, aad, data, enc):
        """Seal (enc=True) to ct || tag, or open to the plaintext / None on authentication failure."""
        lib = self.lib
        if not enc and len(data) < 16:
            return None
        body, tag = (data, None) if enc else (data[:-16], data[-16:])
        ctx = lib.EVP_CIPHER_CTX_new()
        try:
            n = ctypes.c_int(0)
            assert lib.EVP_CipherInit_ex(ctx, self.ciphers[aead_id](), None, None, None, 1 if enc else 0) == 1
            assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x9, len(nonce), None) == 1
            assert lib.EVP_CipherInit_ex(ctx, None, None, key, nonce, 1 if enc else 0) == 1
            if aad:
                assert lib.EVP_CipherUpdate(ctx, None, ctypes.byref(n), aad, len(aad)) == 1
            buf = ctypes.create_string_buffer(len(body) + 32)
            out = b""
            if body:
                assert lib.EVP_CipherUpdate(ctx, buf, ctypes.byref(n), body, len(body)) == 1
                out = buf.raw[:n.value]
            if not enc:
                tb = ctypes.create_string_buffer(tag, 16)
                assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x11, 16, ctypes.cast(tb, ctypes.c_void_p)) == 1
            if lib.EVP_CipherFinal_ex(ctx, buf, ctypes.byref(n)) != 1:
                return None
            out += buf.raw[:n.value]
            if enc:
                tb = ctypes.create_string_buffer(16)
                assert lib.EVP_CIPHER_CTX_ctrl(ctx, 0x10, 16, ctypes.cast(tb, ctypes.c_void_p)) == 1
                out += tb.raw
            return out
        finally:
            lib.EVP_CIPHER_CTX_free(ctx)

    def x25519(self, sk, u):
        """OpenSSL X25519(sk, u); None when OpenSSL refuses (all-zero output)."""
        lib = self.lib
        priv = lib.EVP_PKEY_new_raw_private_key(1034, None, sk, 32)
        peer = lib.EVP_PKEY_new_raw_public_key(1034, None, u, 32)
        ctx = lib.EVP_PKEY_CTX_new(priv, None)
        try:
            out, n = ctypes.create_string_buffer(32), ctypes.c_size_t(32)
            if (lib.EVP_PKEY_derive_init(ctx) != 1 or lib.EVP_PKEY_derive_set_peer(ctx, peer) != 1
                    or lib.EVP_PKEY_derive(ctx, out, ctypes.byref(n)) != 1):
                return None
            return out.raw[:32]
        finally:
            lib.EVP_PKEY_CTX_free(ctx)
            lib.EVP_PKEY_free(peer)
            lib.EVP_PKEY_free(priv)


# ---------------------------------------------------------------------------
# Reference X25519 (RFC 7748 ladder), cross-checked against OpenSSL on every call
# ---------------------------------------------------------------------------

P25519 = 2 ** 255 - 19


def x25519_ref(k, u):
    k = bytearray(k)
    k[0] &= 248
    k[31] = (k[31] & 127) | 64
    k = int.from_bytes(k, "little")
    x1 = (int.from_bytes(u, "little") & ((1 << 255) - 1)) % P25519
    x2, z2, x3, z3, swap = 1, 0, x1, 1, 0
    for t in range(254, -1, -1):
        bit = (k >> t) & 1
        if swap ^ bit:
            x2, x3, z2, z3 = x3, x2, z3, z2
        swap = bit
        a, b, c, d = x2 + z2, x2 - z2, x3 + z3, x3 - z3
        aa, bb, da, cb = a * a, b * b, d * a, c * b
        e = aa - bb
        x3, z3 = (da + cb) ** 2 % P25519, x1 * (da - cb) ** 2 % P25519
        x2, z2 = aa * bb % P25519, e * (aa + 121665 * e) % P25519
    if swap:
        x2, z2 = x3, z3
    return (x2 * pow(z2, P25519 - 2, P25519) % P25519).to_bytes(32, "little")


# ---------------------------------------------------------------------------
# Test context: tallies, tools and the Alien RPC
# ---------------------------------------------------------------------------


class Ctx:
    def __init__(self, args):
        self.args = args
        self.tmp = tempfile.mkdtemp(prefix="alien_hpke_")
        self.openssl = shutil.which("openssl", path="/usr/bin:/bin:/usr/local/bin") or shutil.which("openssl")
        self.alien = os.path.join(ROOT, "build", "alien")
        self.crypto = Crypto()
        self.bin = None
        self.checks = 0
        self.oracle_checks = 0
        self.mismatches = []
        self.mlkem_cache = {}
        self.lock = threading.Lock()

    def check(self, label, ok, detail=""):
        """One bidirectional Alien-versus-oracle comparison."""
        with self.lock:
            self.checks += 1
            if not ok:
                self.mismatches.append(label)
                print("[FAIL] " + label + (": " + str(detail)[:400] if detail else ""))

    def oracle(self, label, ok):
        """One oracle self-consistency check (RFC vectors, pure-Python versus OpenSSL X25519)."""
        with self.lock:
            self.oracle_checks += 1
            if not ok:
                self.mismatches.append("oracle: " + label)
                print("[FAIL] oracle: " + label)

    def path(self, name):
        return os.path.join(self.tmp, uuid.uuid4().hex + "_" + name)

    def x25519(self, sk, u):
        ref = x25519_ref(sk, u)
        ossl = self.crypto.x25519(sk, u)
        self.oracle("X25519 ladder agrees with OpenSSL", ossl == ref or (ossl is None and ref == bytes(32)))
        return ref

    def ossl(self, *args, check=True):
        r = subprocess.run([self.openssl] + list(args), capture_output=True)
        if check and r.returncode != 0:
            raise RuntimeError("openssl %s failed: %s" % (" ".join(args[:2]), r.stderr.decode()[:300]))
        return r


def build_driver(ctx):
    out = os.path.join(ctx.tmp, "hpke_rpc")
    cmd = [ctx.alien, "-O2", "--strict-types", "--caps", "none", "--lib-dir", "lib", "--file", DRIVER, "--bin", out]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(out):
        print(r.stdout + r.stderr)
        raise SystemExit("[FAIL] could not build " + DRIVER)
    ctx.bin = out


def hexf(b):
    return b.hex() if b else "-"


def hexl(xs):
    return ",".join(hexf(x) for x in xs) if xs else "-"


def rpc(ctx, *fields):
    req = " ".join(str(f) for f in fields)
    r = subprocess.run([ctx.bin, "--call", "rpc", "--arg", req], capture_output=True, text=True)
    out = r.stdout.strip()
    if r.returncode != 0 or len(out) < 2 or out[0] != '"' or out[-1] != '"':
        return "ERR:process rc=%d %s" % (r.returncode, (r.stdout + r.stderr)[:200])
    return out[1:-1]


# ---------------------------------------------------------------------------
# ML-KEM-768 through the OpenSSL CLI (FIPS 203 KeyGen_internal / Encaps_internal / Decaps)
# ---------------------------------------------------------------------------

MLKEM768_OID = bytes.fromhex("0609608648016503040402")


def der(tag, body):
    n = len(body)
    ln = bytes([n]) if n < 128 else bytes([0x80 | ((n.bit_length() + 7) // 8)]) + n.to_bytes((n.bit_length() + 7) // 8, "big")
    return bytes([tag]) + ln + body


def mlkem_keygen(ctx, dz):
    """KeyGen_internal(d, z) via `genpkey -pkeyopt hexseed:`; returns (pem path, ek)."""
    if dz in ctx.mlkem_cache:
        return ctx.mlkem_cache[dz]
    pem = ctx.path("k.pem")
    ctx.ossl("genpkey", "-algorithm", "ML-KEM-768", "-pkeyopt", "hexseed:" + dz.hex(), "-out", pem)
    text = ctx.ossl("pkey", "-in", pem, "-text", "-noout").stdout.decode()
    m = re.search(r"ek:\n((?:\s+[0-9a-f:]+\n)+)", text)
    ek = bytes.fromhex(re.sub(r"[\s:]", "", m.group(1)))
    ctx.mlkem_cache[dz] = (pem, ek)
    return pem, ek


def mlkem_encap(ctx, ek, m):
    """Encaps_internal(ek, m) via `pkeyutl -encap -pkeyopt hexikme:`; returns (ct, ss)."""
    pub = ctx.path("pub.der")
    with open(pub, "wb") as f:
        f.write(der(0x30, der(0x30, MLKEM768_OID) + der(0x03, b"\x00" + ek)))
    ct, ss = ctx.path("ct"), ctx.path("ss")
    ctx.ossl("pkeyutl", "-encap", "-inkey", pub, "-keyform", "DER", "-pubin", "-out", ct, "-secret", ss,
             "-pkeyopt", "hexikme:" + m.hex())
    with open(ct, "rb") as a, open(ss, "rb") as b:
        return a.read(), b.read()


def mlkem_decap(ctx, pem, ct):
    """Decaps(dk, ct) via `pkeyutl -decap` (implicit rejection for corrupted ciphertexts)."""
    cp, ss = ctx.path("ct"), ctx.path("ss")
    with open(cp, "wb") as f:
        f.write(ct)
    ctx.ossl("pkeyutl", "-decap", "-inkey", pem, "-in", cp, "-out", ss)
    with open(ss, "rb") as f:
        return f.read()


# ---------------------------------------------------------------------------
# RFC 9180 reference: KEMs, KeySchedule, contexts
# ---------------------------------------------------------------------------


def i2osp(n, w):
    return n.to_bytes(w, "big")


def labeled_extract(sid, salt, label, ikm):
    return hmac.new(salt or bytes(32), b"HPKE-v1" + sid + label + ikm, hashlib.sha256).digest()


def labeled_expand(sid, prk, label, info, n):
    info = i2osp(n, 2) + b"HPKE-v1" + sid + label + info
    out, t, i = b"", b"", 1
    while len(out) < n:
        t = hmac.new(prk, t + info + bytes([i]), hashlib.sha256).digest()
        out, i = out + t, i + 1
    return out[:n]


def kem_sid(kem):
    return b"KEM" + i2osp(kem, 2)


def dh_derive(ctx, ikm):
    sid = kem_sid(KEM_X25519)
    sk = labeled_expand(sid, labeled_extract(sid, b"", b"dkp_prk", ikm), b"sk", b"", 32)
    return sk, ctx.x25519(sk, bytes([9]) + bytes(31))


def dh_ss(dh, kem_context):
    sid = kem_sid(KEM_X25519)
    return labeled_expand(sid, labeled_extract(sid, b"", b"eae_prk", dh), b"shared_secret", kem_context, 32)


def xw_keygen(ctx, seed):
    """X-Wing GenerateKeyPairDerand(seed): (sk = seed, pk = ek_M || pk_X); also returns the ML-KEM key path."""
    e = hashlib.shake_256(seed).digest(96)
    pem, ek = mlkem_keygen(ctx, e[:64])
    return seed, ek + ctx.x25519(e[64:96], bytes([9]) + bytes(31)), pem, e[64:96]


def xw_combine(ss_m, ss_x, ct_x, pk_x):
    return hashlib.sha3_256(ss_m + ss_x + ct_x + pk_x + XWING_LABEL).digest()


def derive_keypair(ctx, kem, ikm):
    if kem == KEM_X25519:
        return dh_derive(ctx, ikm)
    sk, pk, _, _ = xw_keygen(ctx, hashlib.shake_256(ikm).digest(32))
    return sk, pk


def encap(ctx, kem, mode, pk_r, sk_s, ikm_e):
    """Encap / AuthEncap -> (shared_secret, enc)."""
    if kem == KEM_X25519:
        sk_e, pk_e = dh_derive(ctx, ikm_e)
        dh = ctx.x25519(sk_e, pk_r)
        kc = pk_e + pk_r
        if mode in (2, 3):
            dh += ctx.x25519(sk_s, pk_r)
            kc += ctx.x25519(sk_s, bytes([9]) + bytes(31))
        return dh_ss(dh, kc), pk_e
    ct_m, ss_m = mlkem_encap(ctx, pk_r[:1184], ikm_e[:32])
    ct_x = ctx.x25519(ikm_e[32:64], bytes([9]) + bytes(31))
    ss_x = ctx.x25519(ikm_e[32:64], pk_r[1184:])
    return xw_combine(ss_m, ss_x, ct_x, pk_r[1184:]), ct_m + ct_x


def decap(ctx, kem, mode, enc, sk_r, pk_s):
    """Decap / AuthDecap -> shared_secret."""
    if kem == KEM_X25519:
        pk_r = ctx.x25519(sk_r, bytes([9]) + bytes(31))
        dh = ctx.x25519(sk_r, enc)
        kc = enc + pk_r
        if mode in (2, 3):
            dh += ctx.x25519(sk_r, pk_s)
            kc += pk_s
        return dh_ss(dh, kc)
    _, pk, pem, sk_x = xw_keygen(ctx, sk_r)
    ss_m = mlkem_decap(ctx, pem, enc[:1088])
    return xw_combine(ss_m, ctx.x25519(sk_x, enc[1088:]), enc[1088:], pk[1184:])


def key_schedule(kem, aead, mode, ss, info, psk, psk_id):
    sid = b"HPKE" + i2osp(kem, 2) + i2osp(1, 2) + i2osp(aead, 2)
    kc = bytes([mode]) + labeled_extract(sid, b"", b"psk_id_hash", psk_id) + labeled_extract(sid, b"", b"info_hash", info)
    secret = labeled_extract(sid, ss, b"secret", psk)
    nk = AEADS[aead][1]
    return (labeled_expand(sid, secret, b"key", kc, nk), labeled_expand(sid, secret, b"base_nonce", kc, 12),
            labeled_expand(sid, secret, b"exp", kc, 32), sid)


class Context:
    """RFC 9180 Section 5.2 encryption context with a sequence number (a failed Open does not advance it)."""

    def __init__(self, ctx, aead, key, nonce, exp, sid):
        self.c, self.aead, self.key, self.nonce, self.exp, self.sid, self.seq = ctx, aead, key, nonce, exp, sid, 0

    def _nonce(self):
        return bytes(a ^ b for a, b in zip(self.nonce, i2osp(self.seq, 12)))

    def seal(self, aad, pt):
        ct = self.c.crypto.aead(self.aead, self.key, self._nonce(), aad, pt, True)
        self.seq += 1
        return ct

    def open(self, aad, ct):
        pt = self.c.crypto.aead(self.aead, self.key, self._nonce(), aad, ct, False)
        if pt is not None:
            self.seq += 1
        return pt

    def export(self, ectx, n):
        return labeled_expand(self.sid, self.exp, b"sec", ectx, n)


def setup(ctx, s):
    """Reference sender: enc, Context."""
    ss, enc = encap(ctx, s["kem"], s["mode"], s["pkR"], s["skS"], s["ikmE"])
    key, nonce, exp, sid = key_schedule(s["kem"], s["aead"], s["mode"], ss, s["info"], s["psk"], s["psk_id"])
    return enc, Context(ctx, s["aead"], key, nonce, exp, sid)


def setup_r(ctx, s, enc):
    ss = decap(ctx, s["kem"], s["mode"], enc, s["skR"], s["pkS"])
    key, nonce, exp, sid = key_schedule(s["kem"], s["aead"], s["mode"], ss, s["info"], s["psk"], s["psk_id"])
    return Context(ctx, s["aead"], key, nonce, exp, sid)


# ---------------------------------------------------------------------------
# Differential scenarios
# ---------------------------------------------------------------------------


def tokens(field):
    """Comma-separated hex tokens from the driver; "ERR" (a refused Seal / Open / Export) becomes None."""
    return [None if x == "ERR" else bytes.fromhex(x) for x in field.split(",")] if field else []


def alien_seal(ctx, s):
    out = rpc(ctx, "seal", s["mode"], s["kem"], s["aead"], hexf(s["pkR"]), hexf(s["info"]), hexf(s["psk"]),
              hexf(s["psk_id"]), hexf(s["skS"]), hexf(s["ikmE"]), hexl(s["aads"]), hexl(s["pts"]),
              hexl(s["ectx"]), s["elen"])
    if out.startswith("ERR"):
        return None
    enc, key, nonce, exp, cts, exports = out.split(":")
    return (bytes.fromhex(enc), bytes.fromhex(key), bytes.fromhex(nonce), bytes.fromhex(exp), tokens(cts), tokens(exports))


def alien_open(ctx, s, enc, aads, cts):
    out = rpc(ctx, "open", s["mode"], s["kem"], s["aead"], hexf(enc), hexf(s["skR"]), hexf(s["info"]), hexf(s["psk"]),
              hexf(s["psk_id"]), hexf(s["pkS"]), hexl(aads), hexl(cts), hexl(s["ectx"]), s["elen"])
    if out.startswith("ERR"):
        return None
    key, nonce, exp, pts, exports = out.split(":")
    return bytes.fromhex(key), bytes.fromhex(nonce), bytes.fromhex(exp), tokens(pts), tokens(exports)


def ref_open_all(ctx, s, enc, aads, cts):
    rc = setup_r(ctx, s, enc)
    return rc, [rc.open(a, c) for a, c in zip(aads, cts)]


def scenario(ctx, s):
    """Full bidirectional comparison for one (mode, KEM, AEAD) configuration."""
    tag = "%s %s %s" % (MODES[s["mode"]], "X-Wing" if s["kem"] == KEM_XWING else "X25519", AEADS[s["aead"]][0])
    enc, sc = setup(ctx, s)
    ref_cts = [sc.seal(a, p) for a, p in zip(s["aads"], s["pts"])]
    ref_exp = [sc.export(e, s["elen"]) for e in s["ectx"]]
    got = alien_seal(ctx, s)
    if got is None:
        ctx.check(tag + ": Alien sender setup", False, "ERR")
        return
    a_enc, a_key, a_nonce, a_exp, a_cts, a_exports = got
    ctx.check(tag + ": enc bit-exact", a_enc == enc)
    ctx.check(tag + ": key bit-exact", a_key == sc.key)
    ctx.check(tag + ": base_nonce bit-exact", a_nonce == sc.nonce)
    ctx.check(tag + ": exporter_secret bit-exact", a_exp == sc.exp)
    for i, (x, y) in enumerate(zip(ref_cts, a_cts + [None] * len(ref_cts))):
        ctx.check(tag + ": Seal seq %d bit-exact" % i, x == y)
    for i, (x, y) in enumerate(zip(ref_exp, a_exports + [None] * len(ref_exp))):
        ctx.check(tag + ": Export #%d bit-exact" % i, x == y)
    # Oracle opens what Alien sealed.
    rc, pts = ref_open_all(ctx, s, a_enc, s["aads"], a_cts)
    for i, (p, want) in enumerate(zip(pts, s["pts"])):
        ctx.check(tag + ": oracle opens Alien seq %d" % i, p == want)
    # Alien opens what the oracle sealed.
    got = alien_open(ctx, s, enc, s["aads"], ref_cts)
    if got is None:
        ctx.check(tag + ": Alien receiver setup", False, "ERR")
        return
    r_key, r_nonce, r_exp, r_pts, r_exports = got
    ctx.check(tag + ": receiver key schedule bit-exact", (r_key, r_nonce, r_exp) == (sc.key, sc.nonce, sc.exp))
    for i, (p, want) in enumerate(zip(r_pts + [b"?"] * len(s["pts"]), s["pts"])):
        ctx.check(tag + ": Alien opens oracle seq %d" % i, p == want)
    ctx.check(tag + ": receiver Export bit-exact", r_exports == ref_exp)
    tamper(ctx, s, tag, enc, ref_cts)


def flip(b, i, m=1):
    b = bytearray(b)
    b[i] ^= m
    return bytes(b)


def compare_opens(ctx, label, s, enc, aads, cts):
    """Alien and the oracle must accept / reject exactly the same messages, with identical plaintexts."""
    _, want = ref_open_all(ctx, s, enc, aads, cts)
    got = alien_open(ctx, s, enc, aads, cts)
    ctx.check(label, got is not None and got[3] == want, (got[3] if got else None, want))


def tamper(ctx, s, tag, enc, cts):
    aads = s["aads"]
    compare_opens(ctx, tag + ": tag bit flip at seq 1 rejected (seq 2 then fails too)", s, enc, aads,
                  [cts[0], flip(cts[1], len(cts[1]) - 1), cts[2]])
    compare_opens(ctx, tag + ": ciphertext bit flip at seq 0 rejected", s, enc, aads, [flip(cts[0], 0)] + cts[1:])
    compare_opens(ctx, tag + ": modified AAD at seq 2 rejected", s, enc, [aads[0], aads[1], aads[2] + b"!"], cts)
    compare_opens(ctx, tag + ": reordered messages rejected", s, enc, aads, [cts[1], cts[0], cts[2]])
    compare_opens(ctx, tag + ": truncated tag rejected", s, enc, aads, [cts[0][:-1]] + cts[1:])
    bad = dict(s, info=s["info"] + b"x")
    compare_opens(ctx, tag + ": wrong info rejected", bad, enc, aads, cts)
    if s["psk"]:
        compare_opens(ctx, tag + ": wrong PSK rejected", dict(s, psk=flip(s["psk"], 0)), enc, aads, cts)
    if s["mode"] in (2, 3):
        other = dh_derive(ctx, pat(32, 99))[1]
        compare_opens(ctx, tag + ": wrong sender public key rejected", dict(s, pkS=other), enc, aads, cts)


def make_scenario(ctx, mode, kem, aead, salt):
    sk_r, pk_r = derive_keypair(ctx, kem, pat(32, 40 + salt))
    sk_s, pk_s = dh_derive(ctx, pat(32, 60 + salt)) if mode in (2, 3) else (b"", b"")
    psk, psk_id = (pat(32, 80 + salt), b"psk-id-%d" % salt) if mode in (1, 3) else (b"", b"")
    return {"mode": mode, "kem": kem, "aead": aead, "skR": sk_r, "pkR": pk_r, "skS": sk_s, "pkS": pk_s,
            "psk": psk, "psk_id": psk_id, "info": b"Alien HPKE diff " + bytes([salt]),
            "ikmE": pat(64 if kem == KEM_XWING else 32, 20 + salt),
            "aads": [b"", pat(13, salt), pat(64, salt + 1)], "pts": [pat(1, salt), b"", pat(257, salt + 2)],
            "ectx": [b"", b"TestContext", pat(40, salt)], "elen": 32 + salt}


def check_keypairs(ctx):
    """DeriveKeyPair (both KEMs) and X-Wing GenerateKeyPairDerand versus the oracle."""
    for i, ikm in enumerate([pat(32, 1), pat(32, 2), pat(64, 3), bytes(32), b"\xff" * 48]):
        sk, pk = dh_derive(ctx, ikm)
        ctx.check("DHKEM(X25519) DeriveKeyPair #%d" % i, rpc(ctx, "kp", KEM_X25519, ikm.hex()) == sk.hex() + ":" + pk.hex())
    for i, seed in enumerate([bytes(32), b"\xff" * 32, pat(32, 5), pat(32, 6)]):
        sk, pk, _, _ = xw_keygen(ctx, seed)
        ctx.check("X-Wing GenerateKeyPairDerand #%d" % i, rpc(ctx, "xwkg", seed.hex()) == sk.hex() + ":" + pk.hex())
    for i, ikm in enumerate([pat(32, 7), pat(48, 8)]):
        sk, pk = derive_keypair(ctx, KEM_XWING, ikm)
        ctx.check("X-Wing DeriveKeyPair #%d" % i, rpc(ctx, "kp", KEM_XWING, ikm.hex()) == sk.hex() + ":" + pk.hex())
    ctx.check("DHKEM(X25519) DeriveKeyPair rejects 31-byte ikm", rpc(ctx, "kp", KEM_X25519, pat(31, 1).hex()).startswith("ERR"))
    ctx.check("X-Wing keygen rejects 31-byte seed", rpc(ctx, "xwkg", pat(31, 1).hex()).startswith("ERR"))


def xwing_adversarial(ctx):
    """FO implicit rejection, tampered X25519 share and the fail-closed policies for X-Wing."""
    for aead in (1, 3):
        s = make_scenario(ctx, 0, KEM_XWING, aead, 9)
        enc, sc = setup(ctx, s)
        cts = [sc.seal(a, p) for a, p in zip(s["aads"], s["pts"])]
        for pos in (0, 544, 1087):
            bad = flip(enc, pos)
            rc = setup_r(ctx, s, bad)
            got = alien_open(ctx, s, bad, s["aads"], cts)
            lab = "X-Wing %s implicit rejection at ct_M byte %d" % (AEADS[aead][0], pos)
            ctx.check(lab + ": key schedule bit-exact", got is not None and got[:3] == (rc.key, rc.nonce, rc.exp))
            ctx.check(lab + ": derived key differs from the real one", got is not None and got[0] != sc.key)
            ctx.check(lab + ": every message rejected", got is not None and got[3] == [None, None, None])
        bad = flip(enc, 1088 + 5, 0x10)
        rc = setup_r(ctx, s, bad)
        got = alien_open(ctx, s, bad, s["aads"], cts)
        ctx.check("X-Wing %s tampered ct_X key schedule bit-exact" % AEADS[aead][0],
                  got is not None and got[:3] == (rc.key, rc.nonce, rc.exp) and got[3] == [None, None, None])
    s = make_scenario(ctx, 0, KEM_XWING, 1, 9)
    enc, _ = setup(ctx, s)
    # Policy: X-Wing itself does not reject a low-order ct_X; Alien's X25519 fails closed on the all-zero share.
    ctx.check("X-Wing low-order ct_X fails closed (policy)", alien_open(ctx, s, enc[:1088] + bytes(32), [b""], [b"x" * 16]) is None)
    ctx.check("X-Wing 1119-byte enc rejected", alien_open(ctx, s, enc[:-1], [b""], [b"x" * 16]) is None)
    for mode in (2, 3):
        a = make_scenario(ctx, mode, KEM_XWING, 1, 9)
        ctx.check("X-Wing %s mode fails closed (no DH-based authentication)" % MODES[mode], alien_seal(ctx, a) is None)
    b = make_scenario(ctx, 0, KEM_XWING, 1, 9)
    ctx.check("X-Wing 63-byte ikmE rejected", alien_seal(ctx, dict(b, ikmE=pat(63, 1))) is None)


def rfc_vectors(ctx):
    """Validate the oracle itself on RFC 9180 A.1.1 (AES-128-GCM) and A.2.1 (ChaCha20-Poly1305) Base vectors."""
    info = bytes.fromhex("4f6465206f6e2061204772656369616e2055726e")
    pt = bytes.fromhex("4265617574792069732074727574682c20747275746820626561757479")
    for aead, ikm_e, ikm_r, key, ct0 in (
            (1, "7268600d403fce431561aef583ee1613527cff655c1343f29812e66706df3234",
             "6db9df30aa07dd42ee5e8181afdb977e538f5e1fec8a06223f33f7013e525037", "4531685d41d65f03dc48f6b8302c05b0",
             "f938558b5d72f1a23810b4be2ab4f84331acc02fc97babc53a52ae8218a355a96d8770ac83d07bea87e13c512a"),
            (3, "700b69593b89a31932e8d769b61a1e044d3808729d8d4a969f8c268548375074",
             "b2f9909b798c5b6e840c02b922666e11653598f6d247f18b5f9e026e2704e0f0", None,
             "739cc0e885fc0d4eece5db1cf1829fb264445faa62d0c4ba3a1b8b25e7489e39dd18a3f97ff6038ed5f76d708b")):
        sk_r, pk_r = dh_derive(ctx, bytes.fromhex(ikm_r))
        s = {"mode": 0, "kem": KEM_X25519, "aead": aead, "pkR": pk_r, "skR": sk_r, "skS": b"", "pkS": b"",
             "psk": b"", "psk_id": b"", "info": info, "ikmE": bytes.fromhex(ikm_e)}
        _, sc = setup(ctx, s)
        if key:
            ctx.oracle("RFC 9180 A.1.1 key", sc.key.hex() == key)
        ctx.oracle("RFC 9180 A.%d.1 ct0" % (1 if aead == 1 else 2),
                   sc.seal(bytes.fromhex("436f756e742d30"), pt).hex() == ct0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--jobs", type=int, default=max(1, min(8, os.cpu_count() or 1)))
    args = ap.parse_args()
    missing = [t for t, ok in (("openssl", shutil.which("openssl")), ("build/alien", os.path.exists(os.path.join(ROOT, "build", "alien"))))
               if not ok]
    if missing:
        for t in missing:
            print("[SKIP] diff_hpke_xwing: %s not found" % t)
        return 0
    try:
        ctx = Ctx(args)
    except OSError:
        print("[SKIP] diff_hpke_xwing: libcrypto.so.3 not found")
        return 0
    if b"ML-KEM-768" not in ctx.ossl("list", "-kem-algorithms").stdout:
        print("[SKIP] diff_hpke_xwing: openssl without ML-KEM-768 (need OpenSSL 3.5+)")
        return 0
    build_driver(ctx)
    rfc_vectors(ctx)
    check_keypairs(ctx)
    scenarios = [make_scenario(ctx, mode, KEM_X25519, aead, 3 * mode + aead) for mode in MODES for aead in AEADS]
    scenarios += [make_scenario(ctx, mode, KEM_XWING, aead, 20 + 3 * mode + aead) for mode in (0, 1) for aead in AEADS]
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        list(ex.map(lambda s: scenario(ctx, s), scenarios))
    xwing_adversarial(ctx)
    shutil.rmtree(ctx.tmp, ignore_errors=True)
    print("HPKE / X-Wing differential: %d Alien-vs-oracle checks, %d oracle self-checks, %d mismatches"
          % (ctx.checks, ctx.oracle_checks, len(ctx.mismatches)))
    if ctx.mismatches or ctx.checks < 150:
        print("FAIL")
        return 1
    print("ALL_HPKE_XWING_DIFF_OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
