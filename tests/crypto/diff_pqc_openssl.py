#!/usr/bin/env python3
"""Alien-First exception: Python is used strictly to call OpenSSL 3.5+ (libcrypto ctypes / CLI) and hashlib as external oracles.
Live differential interop of Alien SHA-3 / SHAKE / ML-KEM / X25519MLKEM768 against host OpenSSL (3.5+).

Compiles tests/crypto/pqc_mlkem_test.aln once at -O2 (pure, --strict-types --caps none) and drives its `rpc`
entry point, comparing every output bit for bit with Python hashlib (SHA-3 / SHAKE), the `openssl` CLI (ML-KEM-512,
ML-KEM-768 and ML-KEM-1024 keygen / deterministic encaps via hexikme / decaps, X25519) and libcrypto through ctypes (the TLS
X25519MLKEM768 hybrid KEM, NamedGroup 0x11EC). Exits 0 only with zero mismatches; checks that need a missing tool
print [SKIP] lines. Also reports ML-KEM-768 KeyGen / Encaps / Decaps throughput next to `openssl speed`.

Usage: tests/crypto/diff_pqc_openssl.py [--seed N] [--trials N] [--no-bench] [--jobs N]
"""

import argparse
import concurrent.futures
import ctypes
import hashlib
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TEST_SRC = "tests/crypto/pqc_mlkem_test.aln"
Q = 3329

PARAMS = {
    512: {"name": "ML-KEM-512", "k": 2, "oid": "2.16.840.1.101.3.4.4.1", "ek": 800, "dk": 1632, "ct": 768},
    768: {"name": "ML-KEM-768", "k": 3, "oid": "2.16.840.1.101.3.4.4.2", "ek": 1184, "dk": 2400, "ct": 1088},
    1024: {"name": "ML-KEM-1024", "k": 4, "oid": "2.16.840.1.101.3.4.4.3", "ek": 1568, "dk": 3168, "ct": 1568},
}


class Ctx:
    """Shared driver state: tool paths, the compiled Alien binary, a temp dir and the mismatch tally."""

    def __init__(self, args):
        self.args = args
        self.rng = random.Random(args.seed)
        self.tmp = tempfile.mkdtemp(prefix="alien_pqc_")
        self.alien = os.path.join(ROOT, "build", "alien")
        self.openssl = shutil.which("openssl", path="/usr/bin:/bin:/usr/local/bin") or shutil.which("openssl")
        self.bin = None
        self.checks = 0
        self.mismatches = []
        self.skips = []

    def check(self, label, ok, detail=""):
        self.checks += 1
        if not ok:
            self.mismatches.append(label + (": " + detail if detail else ""))
            print("[FAIL] " + label + (": " + detail[:300] if detail else ""))

    def skip(self, label, tool):
        line = "[SKIP] %s: %s not found" % (label, tool)
        self.skips.append(line)
        print(line)

    def path(self, name):
        return os.path.join(self.tmp, "%s_%s" % (uuid.uuid4().hex, name))


# ---------------------------------------------------------------------------
# Alien RPC
# ---------------------------------------------------------------------------


def build_alien(ctx):
    """Compile the pure test module once at -O2 into a standalone binary."""
    out = os.path.join(ctx.tmp, "pqc_rpc")
    cmd = [ctx.alien, "-O2", "--strict-types", "--caps", "none", "--lib-dir", "lib", "--file", TEST_SRC, "--bin", out]
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(out):
        print(r.stdout + r.stderr)
        raise SystemExit("[FAIL] could not build " + TEST_SRC)
    ctx.bin = out


def rpc(ctx, req):
    """Run one pure RPC request and return its string result (quotes stripped)."""
    r = subprocess.run([ctx.bin, "--call", "rpc", "--arg", req], capture_output=True, text=True)
    out = r.stdout.strip()
    if r.returncode != 0 or len(out) < 2 or out[0] != '"' or out[-1] != '"':
        return "ERR:process rc=%d %s" % (r.returncode, (r.stdout + r.stderr)[:200])
    return out[1:-1]


def pmap(ctx, fn, items):
    """Map fn over items on a thread pool (each item spawns its own processes)."""
    with concurrent.futures.ThreadPoolExecutor(max_workers=ctx.args.jobs) as ex:
        return list(ex.map(fn, items))


# ---------------------------------------------------------------------------
# SHA-3 / SHAKE versus hashlib
# ---------------------------------------------------------------------------


def pattern(n, seed):
    return bytes(((i * 167 + seed) & 255) for i in range(n))


def py_hash(alg, msg, outlen):
    if alg.startswith("shake"):
        return getattr(hashlib, alg.replace("shake", "shake_"))(msg).hexdigest(outlen) if outlen > 0 else ""
    return getattr(hashlib, alg.replace("-", "_"))(msg).hexdigest()


def diff_sha3(ctx):
    """Every prefix length 0..10000 of a pattern message for each SHA-3 / SHAKE function, plus random messages."""
    max_len = 10000
    msg = pattern(max_len, 11)
    jobs = []
    for alg, outlen in (("sha3-256", 0), ("sha3-512", 0), ("shake128", 200), ("shake256", 300)):
        for lo in range(0, max_len + 1, 500):
            jobs.append((alg, lo, min(lo + 499, max_len), outlen))
    for alg in ("sha3-224", "sha3-384"):
        jobs.append((alg, 0, 1000, 0))

    def run(job):
        alg, lo, hi, outlen = job
        got = rpc(ctx, "sweep %s %d %d %d" % (alg, lo, hi, outlen)).split(" ")
        bad = []
        if len(got) != hi - lo + 1:
            return [(alg, lo, "count %d" % len(got))]
        for i, n in enumerate(range(lo, hi + 1)):
            if got[i] != py_hash(alg, msg[:n], outlen):
                bad.append((alg, n, got[i][:32]))
        return bad

    results = pmap(ctx, run, jobs)
    total = sum(hi - lo + 1 for _, lo, hi, _ in jobs)
    bad = [b for r in results for b in r]
    ctx.checks += total - 1
    ctx.check("sha3/shake prefix sweep 0..%d (%d digests)" % (max_len, total), not bad, repr(bad[:5]))
    boundaries = [71, 72, 73, 103, 104, 105, 135, 136, 137, 143, 144, 145, 167, 168, 169]
    print("[INFO] SHA-3 / SHAKE sweep covered rate boundaries %s" % boundaries)

    # SHAKE output-length sweep across block boundaries and random messages of random lengths.
    outlens = [0, 1, 31, 32, 33, 135, 136, 137, 167, 168, 169, 271, 272, 273, 335, 336, 337, 503, 504, 505, 1000, 4097]
    cases = []
    for alg in ("shake128", "shake256"):
        for ol in outlens:
            cases.append((alg, ol, pattern(ctx.rng.randrange(0, 400), ctx.rng.randrange(256))))
    for _ in range(24):
        alg = ctx.rng.choice(["sha3-224", "sha3-256", "sha3-384", "sha3-512", "shake128", "shake256"])
        msg_len = ctx.rng.randrange(0, 3000)
        cases.append((alg, ctx.rng.randrange(1, 300), bytes(ctx.rng.randrange(256) for _ in range(msg_len))))

    def run2(case):
        alg, ol, m = case
        return rpc(ctx, "hash %s %d %s" % (alg, ol, m.hex())) == py_hash(alg, m, ol)

    for (alg, ol, m), ok in zip(cases, pmap(ctx, run2, cases)):
        ctx.check("%s outlen=%d msglen=%d" % (alg, ol, len(m)), ok)


# ---------------------------------------------------------------------------
# OpenSSL helpers (DER encodings and CLI wrappers)
# ---------------------------------------------------------------------------


def der(tag, body):
    n = len(body)
    if n < 128:
        ln = bytes([n])
    else:
        b = n.to_bytes((n.bit_length() + 7) // 8, "big")
        ln = bytes([0x80 | len(b)]) + b
    return bytes([tag]) + ln + body


def oid_der(oid):
    parts = [int(x) for x in oid.split(".")]
    out = bytearray([40 * parts[0] + parts[1]])
    for p in parts[2:]:
        enc = [p & 0x7F]
        p >>= 7
        while p:
            enc.append(0x80 | (p & 0x7F))
            p >>= 7
        out += bytes(reversed(enc))
    return der(0x06, bytes(out))


def mlkem_spki(level, ek):
    return der(0x30, der(0x30, oid_der(PARAMS[level]["oid"])) + der(0x03, b"\x00" + ek))


def mlkem_pkcs8_expanded(level, dk):
    alg = der(0x30, oid_der(PARAMS[level]["oid"]))
    return der(0x30, der(0x02, b"\x00") + alg + der(0x04, der(0x04, dk)))


def x25519_pkcs8(sk):
    return bytes.fromhex("302e020100300506032b656e04220420") + sk


def x25519_spki(pk):
    return bytes.fromhex("302a300506032b656e032100") + pk


def ossl(ctx, *args, check=True):
    r = subprocess.run([ctx.openssl] + list(args), capture_output=True)
    if check and r.returncode != 0:
        raise RuntimeError("openssl %s failed: %s" % (" ".join(args[:2]), r.stderr.decode()[:300]))
    return r


def write(ctx, name, data):
    p = ctx.path(name)
    with open(p, "wb") as f:
        f.write(data)
    return p


def read(p):
    with open(p, "rb") as f:
        return f.read()


def text_section(text, name):
    m = re.search(name + r":\n((?:\s+[0-9a-f:]+\n)+)", text)
    return bytes.fromhex(re.sub(r"[\s:]", "", m.group(1))) if m else b""


def ossl_keygen(ctx, level, seed=None):
    """OpenSSL genpkey (optionally from a 64-byte seed); returns (pem path, ek, dk)."""
    pem = ctx.path("k.pem")
    args = ["genpkey", "-algorithm", PARAMS[level]["name"], "-out", pem]
    if seed is not None:
        args[3:3] = ["-pkeyopt", "hexseed:" + seed.hex()]
    ossl(ctx, *args)
    t = ossl(ctx, "pkey", "-in", pem, "-text", "-noout").stdout.decode()
    return pem, text_section(t, "ek"), text_section(t, "dk")


def ossl_encaps(ctx, level, ek, m=None):
    """OpenSSL encapsulation to a raw ek (DER SPKI import); returns (ct, ss) or None on rejection."""
    pub = write(ctx, "pub.der", mlkem_spki(level, ek))
    ct, ss = ctx.path("ct"), ctx.path("ss")
    args = ["pkeyutl", "-encap", "-inkey", pub, "-keyform", "DER", "-pubin", "-out", ct, "-secret", ss]
    if m is not None:
        args += ["-pkeyopt", "hexikme:" + m.hex()]
    r = ossl(ctx, *args, check=False)
    if r.returncode != 0:
        return None
    return read(ct), read(ss)


def ossl_decaps(ctx, key, ct, keyform="PEM"):
    ctp, ss = write(ctx, "ct", ct), ctx.path("ss")
    r = ossl(ctx, "pkeyutl", "-decap", "-inkey", key, "-keyform", keyform, "-in", ctp, "-out", ss, check=False)
    return read(ss) if r.returncode == 0 else None


def noncanonical_ek(rng, ek, k):
    """Overwrite one random 12-bit coefficient of ek with a value in [q, 4095]."""
    b = bytearray(ek)
    idx = rng.randrange(256 * k)
    val = rng.randrange(Q, 4096)
    off = (idx // 2) * 3
    if idx % 2 == 0:
        b[off] = val & 255
        b[off + 1] = (b[off + 1] & 0xF0) | (val >> 8)
    else:
        b[off + 1] = (b[off + 1] & 0x0F) | ((val & 15) << 4)
        b[off + 2] = val >> 4
    return bytes(b)


# ---------------------------------------------------------------------------
# ML-KEM differential cases
# ---------------------------------------------------------------------------


def mlkem_trial(ctx, level, i):
    """One randomized cross-implementation trial; returns a list of (label, ok, detail)."""
    rng = random.Random("%d-%d-%d" % (ctx.args.seed, level, i))
    p = PARAMS[level]
    tag = "%s#%d" % (p["name"], i)
    res = []
    seed = bytes(rng.randrange(256) for _ in range(64))
    m = bytes(rng.randrange(256) for _ in range(32))
    pem, oek, odk = ossl_keygen(ctx, level, seed)
    got = rpc(ctx, "kg%d %s" % (level, seed.hex())).split(" ")
    aek, adk = bytes.fromhex(got[0]), bytes.fromhex(got[1]) if len(got) == 2 else b""
    res.append((tag + " keygen ek == openssl", aek == oek, ""))
    res.append((tag + " keygen dk == openssl", adk == odk, ""))
    # Alien keygen -> OpenSSL encaps (deterministic m) -> Alien decaps; Alien encaps must produce the same ct.
    oenc = ossl_encaps(ctx, level, aek, m)
    aenc = rpc(ctx, "enc%d %s %s" % (level, aek.hex(), m.hex())).split(" ")
    if oenc is None or len(aenc) != 2:
        res.append((tag + " encaps", False, "openssl=%r alien=%r" % (oenc is not None, aenc[0][:80])))
        return res
    oct_, oss = oenc
    res.append((tag + " encaps ct == openssl", bytes.fromhex(aenc[0]) == oct_, ""))
    res.append((tag + " encaps ss == openssl", bytes.fromhex(aenc[1]) == oss, ""))
    res.append((tag + " alien decaps(openssl ct)", rpc(ctx, "dec%d %s %s" % (level, adk.hex(), oct_.hex())) == oss.hex(), ""))
    res.append((tag + " alien seed decaps", rpc(ctx, "decseed%d %s %s" % (level, seed.hex(), oct_.hex())) == oss.hex(), ""))
    # Alien expanded dk imported into OpenSSL (PKCS#8 expandedKey) decapsulates the Alien ciphertext.
    dkder = write(ctx, "dk.der", mlkem_pkcs8_expanded(level, adk))
    res.append((tag + " openssl decaps with alien expanded dk", ossl_decaps(ctx, dkder, oct_, "DER") == oss, ""))
    # Tampered ciphertexts: identical implicit rejection keys J(z || c').
    for t in range(3):
        bad = bytearray(oct_)
        pos = rng.randrange(len(bad))
        bad[pos] ^= 1 << rng.randrange(8)
        bad = bytes(bad)
        orej = ossl_decaps(ctx, pem, bad)
        arej = rpc(ctx, "dec%d %s %s" % (level, adk.hex(), bad.hex()))
        ok = orej is not None and arej == orej.hex() and orej != oss
        res.append((tag + " implicit rejection tamper %d (byte %d)" % (t, pos), ok, arej[:64]))
    # Non-canonical ek (coefficient >= q): both implementations must refuse to encapsulate.
    nek = noncanonical_ek(rng, aek, p["k"])
    arej = rpc(ctx, "enc%d %s %s" % (level, nek.hex(), m.hex()))
    res.append((tag + " alien rejects ek coeff >= q", arej.startswith("ERR:"), arej[:60]))
    res.append((tag + " openssl rejects ek coeff >= q", ossl_encaps(ctx, level, nek, m) is None, ""))
    return res


def mlkem_ossl_keygen_trial(ctx, level, i):
    """OpenSSL random keygen -> Alien encaps (random m) -> OpenSSL decaps."""
    rng = random.Random("ok-%d-%d-%d" % (ctx.args.seed, level, i))
    tag = "%s ossl-keygen#%d" % (PARAMS[level]["name"], i)
    pem, oek, _ = ossl_keygen(ctx, level)
    m = bytes(rng.randrange(256) for _ in range(32))
    aenc = rpc(ctx, "enc%d %s %s" % (level, oek.hex(), m.hex())).split(" ")
    if len(aenc) != 2:
        return [(tag + " alien encaps", False, aenc[0][:80])]
    oss = ossl_decaps(ctx, pem, bytes.fromhex(aenc[0]))
    return [(tag + " openssl decaps(alien ct) == alien ss", oss is not None and oss.hex() == aenc[1], "")]


def diff_mlkem(ctx):
    if ctx.openssl is None:
        ctx.skip("ML-KEM OpenSSL differential", "openssl")
        return
    ver = ossl(ctx, "version").stdout.decode().strip()
    print("[INFO] " + ver)
    jobs = []
    for level in (512, 768, 1024):
        for i in range(ctx.args.trials):
            jobs.append(("main", level, i))
            jobs.append(("ossl", level, i))

    def run(job):
        kind, level, i = job
        try:
            return mlkem_trial(ctx, level, i) if kind == "main" else mlkem_ossl_keygen_trial(ctx, level, i)
        except Exception as e:  # noqa: BLE001 - any harness failure is a mismatch
            return [("%s %s#%d harness" % (kind, level, i), False, str(e))]

    for results in pmap(ctx, run, jobs):
        for label, ok, detail in results:
            ctx.check(label, ok, detail)
    print("[INFO] ML-KEM: %d trials per parameter set" % ctx.args.trials)


# ---------------------------------------------------------------------------
# X25519MLKEM768 hybrid versus libcrypto (TLS group 0x11EC)
# ---------------------------------------------------------------------------


def load_libcrypto():
    try:
        lib = ctypes.CDLL("libcrypto.so.3")
    except OSError:
        return None
    vp, sz = ctypes.c_void_p, ctypes.c_size_t
    lib.EVP_PKEY_CTX_new_from_name.restype = vp
    lib.EVP_PKEY_CTX_new_from_name.argtypes = [vp, ctypes.c_char_p, vp]
    lib.EVP_PKEY_CTX_new_from_pkey.restype = vp
    lib.EVP_PKEY_CTX_new_from_pkey.argtypes = [vp, vp, vp]
    lib.EVP_PKEY_CTX_free.argtypes = [vp]
    lib.EVP_PKEY_free.argtypes = [vp]
    lib.EVP_PKEY_keygen_init.argtypes = [vp]
    lib.EVP_PKEY_generate.argtypes = [vp, ctypes.POINTER(vp)]
    lib.EVP_PKEY_encapsulate_init.argtypes = [vp, vp]
    lib.EVP_PKEY_decapsulate_init.argtypes = [vp, vp]
    lib.EVP_PKEY_get1_encoded_public_key.restype = sz
    lib.EVP_PKEY_get1_encoded_public_key.argtypes = [vp, ctypes.POINTER(ctypes.POINTER(ctypes.c_ubyte))]
    lib.EVP_PKEY_fromdata_init.argtypes = [vp]
    lib.EVP_PKEY_fromdata.argtypes = [vp, ctypes.POINTER(vp), ctypes.c_int, vp]
    lib.EVP_PKEY_encapsulate.argtypes = [vp, ctypes.c_char_p, ctypes.POINTER(sz), ctypes.c_char_p, ctypes.POINTER(sz)]
    lib.EVP_PKEY_decapsulate.argtypes = [vp, ctypes.c_char_p, ctypes.POINTER(sz), ctypes.c_char_p, sz]
    lib.CRYPTO_free.argtypes = [vp, ctypes.c_char_p, ctypes.c_int]
    return lib


def hy_keygen(lib):
    """Generate an OpenSSL X25519MLKEM768 key; returns (pkey, 1216-byte client share)."""
    ctx = lib.EVP_PKEY_CTX_new_from_name(None, b"X25519MLKEM768", None)
    pk = ctypes.c_void_p()
    if not ctx or lib.EVP_PKEY_keygen_init(ctx) != 1 or lib.EVP_PKEY_generate(ctx, ctypes.byref(pk)) != 1:
        raise RuntimeError("X25519MLKEM768 keygen failed")
    lib.EVP_PKEY_CTX_free(ctx)
    buf = ctypes.POINTER(ctypes.c_ubyte)()
    n = lib.EVP_PKEY_get1_encoded_public_key(pk, ctypes.byref(buf))
    share = bytes(buf[:n])
    lib.CRYPTO_free(ctypes.cast(buf, ctypes.c_void_p), None, 0)
    return pk, share


class OsslParam(ctypes.Structure):
    """struct ossl_param_st (key, data_type, data, data_size, return_size)."""

    _fields_ = [("key", ctypes.c_char_p), ("data_type", ctypes.c_uint), ("data", ctypes.c_void_p),
                ("data_size", ctypes.c_size_t), ("return_size", ctypes.c_size_t)]


def hy_import_public(lib, share):
    """Import a raw 1216-byte X25519MLKEM768 client share as a public-only key via EVP_PKEY_fromdata."""
    buf = ctypes.create_string_buffer(share, len(share))
    params = (OsslParam * 2)()
    params[0].key = b"pub"
    params[0].data_type = 5  # OSSL_PARAM_OCTET_STRING
    params[0].data = ctypes.cast(buf, ctypes.c_void_p)
    params[0].data_size = len(share)
    params[0].return_size = ctypes.c_size_t(-1).value  # OSSL_PARAM_UNMODIFIED
    ctx = lib.EVP_PKEY_CTX_new_from_name(None, b"X25519MLKEM768", None)
    pk = ctypes.c_void_p()
    ok = lib.EVP_PKEY_fromdata_init(ctx) == 1 and \
        lib.EVP_PKEY_fromdata(ctx, ctypes.byref(pk), 0x86, ctypes.cast(params, ctypes.c_void_p)) == 1
    lib.EVP_PKEY_CTX_free(ctx)
    return pk if ok and pk.value else None


def hy_encaps(lib, share):
    """OpenSSL hybrid encapsulation to a peer share; returns (server share, secret) or None if rejected."""
    pk = hy_import_public(lib, share)
    if pk is None:
        return None
    try:
        ctx = lib.EVP_PKEY_CTX_new_from_pkey(None, pk, None)
        wl, sl = ctypes.c_size_t(0), ctypes.c_size_t(0)
        ok = lib.EVP_PKEY_encapsulate_init(ctx, None) == 1 and \
            lib.EVP_PKEY_encapsulate(ctx, None, ctypes.byref(wl), None, ctypes.byref(sl)) == 1
        w, s = ctypes.create_string_buffer(max(wl.value, 1)), ctypes.create_string_buffer(max(sl.value, 1))
        ok = ok and lib.EVP_PKEY_encapsulate(ctx, w, ctypes.byref(wl), s, ctypes.byref(sl)) == 1
        lib.EVP_PKEY_CTX_free(ctx)
        return (w.raw[:wl.value], s.raw[:sl.value]) if ok else None
    finally:
        lib.EVP_PKEY_free(pk)


def hy_decaps(lib, pk, sshare):
    ctx = lib.EVP_PKEY_CTX_new_from_pkey(None, pk, None)
    out, ol = ctypes.create_string_buffer(64), ctypes.c_size_t(64)
    ok = lib.EVP_PKEY_decapsulate_init(ctx, None) == 1 and \
        lib.EVP_PKEY_decapsulate(ctx, out, ctypes.byref(ol), sshare, len(sshare)) == 1
    lib.EVP_PKEY_CTX_free(ctx)
    return out.raw[:ol.value] if ok else None


def x25519_pub(ctx, sk):
    der_path = write(ctx, "x.der", x25519_pkcs8(sk))
    out = ossl(ctx, "pkey", "-in", der_path, "-inform", "DER", "-pubout", "-outform", "DER").stdout
    return out[-32:]


def x25519_derive(ctx, sk, peer):
    a = write(ctx, "xa.der", x25519_pkcs8(sk))
    b = write(ctx, "xb.der", x25519_spki(peer))
    out = ctx.path("xss")
    ossl(ctx, "pkeyutl", "-derive", "-inkey", a, "-keyform", "DER", "-peerkey", b, "-peerform", "DER", "-out", out)
    return read(out)


def hybrid_trial(ctx, lib, i):
    rng = random.Random("hy-%d-%d" % (ctx.args.seed, i))
    rb = lambda n: bytes(rng.randrange(256) for _ in range(n))  # noqa: E731
    res = []
    seed, csk, ssk, m = rb(64), rb(32), rb(32), rb(32)
    tag = "X25519MLKEM768#%d" % i
    # Alien client share: ek || X25519 pk, cross-checked component-wise with the openssl CLI.
    share = bytes.fromhex(rpc(ctx, "hyb-client %s %s" % (seed.hex(), csk.hex())))
    _, oek, _ = ossl_keygen(ctx, 768, seed)
    res.append((tag + " client share = ek || x25519 pk", share == oek + x25519_pub(ctx, csk), ""))
    # OpenSSL (TLS hybrid KEM) server encapsulates to the Alien client; the Alien client derives the same 64 B.
    enc = hy_encaps(lib, share) if lib else None
    if lib is not None:
        ok = enc is not None and len(enc[0]) == 1120 and len(enc[1]) == 64
        got = rpc(ctx, "hyb-decaps %s %s %s" % (seed.hex(), csk.hex(), enc[0].hex())) if ok else ""
        res.append((tag + " openssl server -> alien client secret", ok and got == enc[1].hex(), got[:64]))
        # OpenSSL client key -> Alien server -> OpenSSL client decapsulation.
        pk, oshare = hy_keygen(lib)
        srv = rpc(ctx, "hyb-server %s %s %s" % (oshare.hex(), m.hex(), ssk.hex())).split(" ")
        osec = hy_decaps(lib, pk, bytes.fromhex(srv[0])) if len(srv) == 2 else None
        lib.EVP_PKEY_free(pk)
        res.append((tag + " alien server -> openssl client secret", osec is not None and osec.hex() == srv[1], ""))
        # OpenSSL must reject a client share whose ML-KEM ek has a coefficient >= q, like Alien does.
        bad = noncanonical_ek(rng, share[:1184], 3) + share[1184:]
        res.append((tag + " openssl rejects non-canonical share", hy_encaps(lib, bad) is None, ""))
        arej = rpc(ctx, "hyb-server %s %s %s" % (bad.hex(), m.hex(), ssk.hex()))
        res.append((tag + " alien rejects non-canonical share", arej.startswith("ERR:"), arej[:60]))
    # Alien server on the Alien share: component parity with openssl ML-KEM encaps and X25519 derive.
    srv = rpc(ctx, "hyb-server %s %s %s" % (share.hex(), m.hex(), ssk.hex())).split(" ")
    oenc = ossl_encaps(ctx, 768, oek, m)
    sss = x25519_derive(ctx, ssk, share[1184:])
    want_share = oenc[0] + x25519_pub(ctx, ssk) if oenc else b""
    want_ss = oenc[1] + sss if oenc else b""
    res.append((tag + " server share = ct || x25519 pk", len(srv) == 2 and srv[0] == want_share.hex(), ""))
    res.append((tag + " server secret = ss_mlkem || ss_x25519", len(srv) == 2 and srv[1] == want_ss.hex(), ""))
    cli = rpc(ctx, "hyb-decaps %s %s %s" % (seed.hex(), csk.hex(), want_share.hex()))
    res.append((tag + " client secret", cli == want_ss.hex(), ""))
    # SSH mlkem768x25519-sha256: K = SHA-256(K_PQ || K_CL).
    ssh = rpc(ctx, "ssh-server %s %s %s" % (share.hex(), m.hex(), ssk.hex())).split(" ")
    want_k = hashlib.sha256(want_ss).hexdigest()
    res.append((tag + " ssh K = sha256(K_PQ || K_CL)", len(ssh) == 2 and ssh[1] == want_k, ""))
    sshc = rpc(ctx, "ssh-decaps %s %s %s" % (seed.hex(), csk.hex(), want_share.hex()))
    res.append((tag + " ssh client K", sshc == want_k, ""))
    # All-zero X25519 shared secret (u = 0 peer key) must fail closed.
    zero = rpc(ctx, "hyb-server %s %s %s" % ((share[:1184] + bytes(32)).hex(), m.hex(), ssk.hex()))
    res.append((tag + " rejects all-zero x25519", zero.startswith("ERR:"), zero[:60]))
    return res


def diff_hybrid(ctx):
    if ctx.openssl is None:
        ctx.skip("X25519MLKEM768 hybrid differential", "openssl")
        return
    lib = load_libcrypto()
    if lib is None:
        ctx.skip("X25519MLKEM768 libcrypto hybrid KEM", "libcrypto.so.3")
    trials = max(2, ctx.args.trials // 2)

    def run(i):
        try:
            return hybrid_trial(ctx, lib, i)
        except Exception as e:  # noqa: BLE001
            return [("hybrid#%d harness" % i, False, str(e))]

    for results in pmap(ctx, run, range(trials)):
        for label, ok, detail in results:
            ctx.check(label, ok, detail)
    print("[INFO] X25519MLKEM768 / mlkem768x25519-sha256: %d trials" % trials)


# ---------------------------------------------------------------------------
# Benchmark
# ---------------------------------------------------------------------------


def time_rpc(ctx, req, reps=3):
    best = None
    for _ in range(reps):
        t0 = time.perf_counter()
        rpc(ctx, req)
        dt = time.perf_counter() - t0
        best = dt if best is None or dt < best else best
    return best


def bench(ctx):
    n = 200
    rows = []
    for op in ("keygen", "encaps", "decaps"):
        base = time_rpc(ctx, "benchop %s 0" % op)
        full = time_rpc(ctx, "benchop %s %d" % (op, n))
        per = max(full - base, 1e-9) / n
        rows.append((op, per))
    ossl_ops = None
    if ctx.openssl is not None:
        r = ossl(ctx, "speed", "-seconds", "1", "-kem-algorithms", "ML-KEM-768", check=False)
        for line in r.stdout.decode().splitlines():
            parts = line.split()
            if len(parts) >= 7 and parts[0] == "ML-KEM-768":
                ossl_ops = [float(x) for x in parts[-3:]]
    else:
        ctx.skip("openssl speed ML-KEM-768", "openssl")
    print("\nML-KEM-768 throughput (Alien -O2 pure vs OpenSSL)")
    print("  %-8s %14s %14s %10s" % ("op", "alien ops/s", "openssl ops/s", "ratio"))
    for i, (op, per) in enumerate(rows):
        a = 1.0 / per
        o = ossl_ops[i] if ossl_ops else float("nan")
        print("  %-8s %14.1f %14.1f %9.2fx" % (op, a, o, o / a if ossl_ops else float("nan")))


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--seed", type=int, default=20261206, help="PRNG seed for reproducible trials")
    ap.add_argument("--trials", type=int, default=12, help="randomized trials per ML-KEM parameter set")
    ap.add_argument("--jobs", type=int, default=min(32, (os.cpu_count() or 4)), help="parallel workers")
    ap.add_argument("--no-bench", action="store_true", help="skip the throughput benchmark")
    args = ap.parse_args()
    ctx = Ctx(args)
    try:
        if not os.path.exists(ctx.alien):
            print("[SKIP] all: build/alien not found (run make first)")
            return 0
        if ctx.openssl is None:
            ctx.skip("OpenSSL differential checks", "openssl")
        t0 = time.time()
        build_alien(ctx)
        diff_sha3(ctx)
        diff_mlkem(ctx)
        diff_hybrid(ctx)
        if not args.no_bench:
            bench(ctx)
        print("\n%d checks, %d mismatches, %d skips (%.1fs)" % (ctx.checks, len(ctx.mismatches), len(ctx.skips),
                                                                time.time() - t0))
        if ctx.mismatches:
            for m in ctx.mismatches[:20]:
                print("  MISMATCH " + m)
            return 1
        print("PQC_DIFF_OK")
        return 0
    finally:
        shutil.rmtree(ctx.tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
